import Combine
import SwiftUI

// A session belongs to one visit to the editor. Its snapshot never changes
// as the live preview updates. Partial hex input stays out of preferences.
@MainActor
final class GradientSession: ObservableObject {
    let original: Style
    @Published var selected = 0
    @Published var draft: String? = nil

    init(_ style: Style) {
        original = style
    }

    func select(_ i: Int) {
        draft = nil
        selected = i
    }

    func editHex(_ text: String, for swatch: Swatch) -> Swatch? {
        draft = text
        var value = swatch
        return value.applyHex(text) ? value : nil
    }
}

@MainActor
struct PaletteEditor: View {
    @ObservedObject var prefs: Preferences
    @ObservedObject var session: GradientSession

    private var palette: Palette { prefs.style.palette }
    private var index: Int { min(session.selected, palette.stops.count - 1) }
    private var swatch: Swatch { palette.stops[index] }
    private var invalid: Bool {
        guard let text = session.draft else { return false }
        var sample = swatch
        return !sample.applyHex(text)
    }

    private var hexText: Binding<String> {
        Binding(
            get: { session.draft ?? swatch.hex },
            set: { text in
                if let value = session.editHex(text, for: swatch) {
                    change(value)
                }
            }
        )
    }

    private func change(_ value: Swatch) {
        let i = index
        prefs.style.palette.stops[i] = value
    }

    private func choose(_ i: Int) {
        session.select(i)
    }

    private func add() {
        var stops = palette.stops
        guard stops.count < 8 else { return }
        let next = index + 1
        let a = stops[index]
        let b = stops[next % stops.count]
        var delta = b.h - a.h
        if delta < -0.5 { delta += 1 }
        if delta > 0.5 { delta -= 1 }
        let hue = (a.h + delta/2 + 1).truncatingRemainder(dividingBy: 1)
        stops.insert(Swatch(hue, (a.s+b.s)/2, (a.v+b.v)/2), at: next)
        prefs.style.palette.stops = stops
        choose(next)
    }

    private var header: some View {
        HStack {
            Text("Gradients").font(.title3.bold())
            Spacer()
            Button("Cancel") {
                prefs.closeEditor(cancel: true)
            }.buttonStyle(.plain).foregroundStyle(.secondary)
            Button("Done") { prefs.closeEditor(cancel: false) }.buttonStyle(.borderedProminent).disabled(invalid)
        }
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                ForEach(0..<5, id: \.self) { i in
                    let item = prefs.style.palettes[i]
                    Button {
                        prefs.style.slot = i
                        choose(0)
                    } label: {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(item.preview).frame(height: 32)
                            .overlay {
                                if prefs.style.slot == i {
                                    Image(systemName: "checkmark").font(.caption.bold())
                                        .foregroundStyle(.white).padding(4)
                                        .background(.black.opacity(0.55), in: Circle())
                                }
                            }
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 11)
                                .stroke(prefs.style.slot == i ? Color.primary : Color.clear, lineWidth: 1.5))
                    }.buttonStyle(.plain).help(item.name)
                        .accessibilityLabel("Preset \(i+1), \(item.name)")
                }
            }
            HStack {
                TextField("Preset name", text: Binding(
                    get: { palette.name },
                    set: { prefs.style.palette.name = String($0.prefix(22)) }
                )).textFieldStyle(.plain).font(.headline)
                Button("Restore preset") {
                    let slot = prefs.style.slot
                    prefs.style.palette = Palette.defaults[slot]
                    choose(0)
                }.buttonStyle(.link).font(.caption)
            }
        }
    }

    private var stops: some View {
        VStack(spacing: 11) {
            palette.preview.frame(height: 14).clipShape(Capsule())
            HStack(spacing: 8) {
                ForEach(0..<palette.stops.count, id: \.self) { i in
                    Button { choose(i) } label: {
                        Circle().fill(palette.stops[i].color)
                            .overlay(Circle().stroke(.primary.opacity(0.14)))
                            .padding(3)
                            .overlay(Circle().stroke(i == index ? Color.primary : Color.clear, lineWidth: 1.5))
                            .frame(width: 30, height: 30)
                    }.buttonStyle(.plain).accessibilityLabel("Color \(i+1)")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 9) {
                Text("Color \(index+1) of \(palette.stops.count)").font(.callout.weight(.medium))
                Spacer()
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0).help("Move left")
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(index+1 == palette.stops.count).help("Move right")
                Divider().frame(height: 14)
                Button {
                    let pos = index
                    prefs.style.palette.stops.remove(at: pos)
                    choose(min(pos, palette.stops.count - 1))
                } label: { Image(systemName: "minus") }
                    .disabled(palette.stops.count <= 2).help("Remove color")
                Button(action: add) { Image(systemName: "plus") }
                    .disabled(palette.stops.count >= 8).help("Insert color")
            }.controlSize(.small)
        }
    }

    private func shift(_ delta: Int) {
        let next = index + delta
        guard palette.stops.indices.contains(next) else { return }
        let i = index
        prefs.style.palette.stops.swapAt(i, next)
        choose(next)
    }

    private func adjust(_ update: (inout Swatch) -> Void) {
        var value = swatch
        update(&value)
        session.draft = nil
        change(value)
    }

    private var colorPad: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                ZStack {
                    LinearGradient(colors: [.white, Color(hue: swatch.h, saturation: 1, brightness: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                }
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(alignment: .topLeading) {
                    Circle().stroke(.white, lineWidth: 2).frame(width: 13, height: 13)
                        .shadow(color: .black.opacity(0.7), radius: 1)
                        .position(x: geo.size.width * CGFloat(swatch.s),
                                  y: geo.size.height * CGFloat(1-swatch.v))
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    adjust {
                        $0.s = Double(min(1, max(0, drag.location.x / geo.size.width)))
                        $0.v = 1 - Double(min(1, max(0, drag.location.y / geo.size.height)))
                    }
                })
            }.frame(height: 108)
            GeometryReader { geo in
                Palette.defaults[0].preview.clipShape(Capsule())
                    .overlay(alignment: .topLeading) {
                        Circle().fill(Color(hue: swatch.h, saturation: 1, brightness: 1))
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .frame(width: 15, height: 15).shadow(radius: 1)
                            .position(x: geo.size.width * CGFloat(swatch.h), y: geo.size.height / 2)
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                        adjust { $0.h = Double(min(1, max(0, drag.location.x / geo.size.width))) }
                    })
            }.frame(height: 12)
        }
    }

    private var values: some View {
        HStack(spacing: 9) {
            TextField("Hex", text: hexText)
                .monospaced().frame(width: 85)
                .foregroundStyle(invalid ? Color.red : Color.primary)
                .help("Six hex digits, for example FF3366")
                .onSubmit { session.draft = nil }
            Text("Span").font(.callout)
            Slider(value: Binding(get: { swatch.span }, set: { span in
                adjust { $0.span = span }
            }), in: 0.25...3).help("Distance to the next color")
            Text(String(format: "%.2f×", swatch.span)).font(.caption.monospacedDigit())
                .frame(width: 42, alignment: .trailing)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            header
            presets
            Divider()
            stops
            colorPad
            values
        }
    }
}
