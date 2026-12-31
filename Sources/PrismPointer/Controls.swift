import AppKit
import Combine
import ServiceManagement
import SwiftUI

enum Rainbow: String, Codable, Hashable {
    case move, spin, fade
}

// Angles follow the unflipped AppKit coordinate system.
enum Travel: String, Codable, CaseIterable, Hashable {
    case right, upRight, up, upLeft, left, downLeft, down, downRight

    var angle: CGFloat {
        switch self {
        case .right: return 0
        case .upRight: return .pi / 4
        case .up: return .pi / 2
        case .upLeft: return 3 * .pi / 4
        case .left: return .pi
        case .downLeft: return -3 * .pi / 4
        case .down: return -.pi / 2
        case .downRight: return -.pi / 4
        }
    }

    var title: String {
        switch self {
        case .right: return "→  Right"
        case .upRight: return "↗  Up right"
        case .up: return "↑  Up"
        case .upLeft: return "↖  Up left"
        case .left: return "←  Left"
        case .downLeft: return "↙  Down left"
        case .down: return "↓  Down"
        case .downRight: return "↘  Down right"
        }
    }
}

// No cursor-placement preference. Old beta placement fields are ignored.
struct Style: Codable, Equatable {
    var enabled = true
    var speed = 0.25
    var saturation = 0.95
    var brightness = 1.0
    var rainbow = Rainbow.move
    var travel = Travel.downLeft
    var clockwise = true
    var palettes = Palette.defaults
    var slot = 0
    var fills: Set<Rainbow> = []
    var palette: Palette {
        get { palettes[slot] }
        set { palettes[slot] = newValue }
    }
    var fill: Bool {
        get { fills.contains(rainbow) }
        set {
            if newValue { fills.insert(rainbow) }
            else { fills.remove(rainbow) }
        }
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case enabled, speed, saturation, brightness, rainbow, travel, clockwise, palettes, slot, fills
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try fields.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        speed = min(2, max(0, try fields.decodeIfPresent(Double.self, forKey: .speed) ?? 0.25))
        saturation = min(1, max(0, try fields.decodeIfPresent(Double.self, forKey: .saturation) ?? 0.95))
        brightness = min(1, max(0, try fields.decodeIfPresent(Double.self, forKey: .brightness) ?? 1))
        rainbow = try fields.decodeIfPresent(Rainbow.self, forKey: .rainbow) ?? .move
        travel = try fields.decodeIfPresent(Travel.self, forKey: .travel) ?? .downLeft
        clockwise = try fields.decodeIfPresent(Bool.self, forKey: .clockwise) ?? true
        if let saved = try fields.decodeIfPresent([Palette].self, forKey: .palettes),
           saved.count == 5, saved.allSatisfy({ $0.valid }) { palettes = saved }
        slot = min(4, max(0, try fields.decodeIfPresent(Int.self, forKey: .slot) ?? 0))
        fills = try fields.decodeIfPresent(Set<Rainbow>.self, forKey: .fills) ?? []
    }
}

@MainActor
final class Preferences: ObservableObject {
    private static let defaults = UserDefaults(suiteName: "local.prismpointer.app") ?? .standard
    @Published var style: Style {
        didSet {
            if let data = try? JSONEncoder().encode(style) {
                Self.defaults.set(data, forKey: "appearance")
            }
            onChange?(style)
        }
    }
    // Only the style is persisted. Keep the editor alive across view refreshes.
    @Published private(set) var editor: GradientSession? = nil

    func openEditor() {
        guard editor == nil else { return }
        editor = GradientSession(style)
    }

    func closeEditor(cancel: Bool) {
        guard let session = editor else { return }
        if cancel { style = session.original }
        editor = nil
    }

    @Published private(set) var launchAtLogin = false
    @Published private(set) var loginNote = ""
    var onChange: ((Style) -> Void)?
    let bundled = Bundle.main.bundleURL.pathExtension == "app"

    init() {
        let saved = Self.defaults.data(forKey: "appearance")
        style = saved.flatMap { try? JSONDecoder().decode(Style.self, from: $0) } ?? Style()
    }

    func refreshLogin() {
        guard bundled else { return }
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        switch status {
        case .requiresApproval:
            loginNote = "Pending approval in System Settings → General → Login Items."
        case .notFound:
            loginNote = "Move the app to Applications and reopen it."
        default:
            loginNote = ""
        }
    }

    func setLogin(_ enabled: Bool) {
        guard bundled else { return }
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            refreshLogin()
        } catch {
            refreshLogin()
            loginNote = error.localizedDescription
        }
    }
}

private struct Dial: View {
    let title: String
    @Binding var value: Double
    let limits: ClosedRange<Double>
    let label: String

    var body: some View {
        HStack(spacing: 10) {
            Text(title).frame(width: 74, alignment: .leading)
            Slider(value: $value, in: limits)
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text(label))
            Text(label).monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 43, alignment: .trailing)
        }
    }
}

@MainActor
struct Controls: View {
    @ObservedObject var prefs: Preferences
    let resize: (CGSize) -> Void

    private func percent(_ value: Double) -> String { "\(Int((100 * value).rounded()))%" }

    var body: some View {
        Group {
            if let editor = prefs.editor {
                PaletteEditor(prefs: prefs, session: editor)
            } else {
                main
            }
        }
        .padding(16)
        .frame(width: 344)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            GeometryReader { geometry in
                Color.clear.onChange(of: geometry.size, initial: true) { _, size in resize(size) }
            }
        }
    }

    private var main: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(nsImage: AppIcon.panel).resizable().frame(width: 34, height: 34)
                    .accessibilityHidden(true)
                Text("PrismPointer").font(.headline)
                Text("1.0.1").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { prefs.openEditor() } label: {
                    Image(systemName: "gearshape").font(.system(size: 16))
                        .frame(width: 26, height: 26).contentShape(Rectangle())
                }.buttonStyle(.plain).help("Edit gradients").accessibilityLabel("Edit gradients")
                Toggle("Rainbow outline", isOn: $prefs.style.enabled)
                    .labelsHidden().toggleStyle(.switch)
            }
            Button { prefs.openEditor() } label: {
                HStack(spacing: 10) {
                    prefs.style.palette.preview.frame(height: 10).clipShape(Capsule())
                    Text(prefs.style.palette.name).lineLimit(1).font(.callout)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help("Choose or edit a gradient")
            Picker("Rainbow animation", selection: $prefs.style.rainbow) {
                Text("Move").tag(Rainbow.move)
                Text("Spin").tag(Rainbow.spin)
                Text("Fade").tag(Rainbow.fade)
            }
            .labelsHidden().pickerStyle(.segmented)
            if prefs.style.rainbow == .move {
                Picker("Direction", selection: $prefs.style.travel) {
                    ForEach(Travel.allCases, id: \.self) { direction in
                        Text(direction.title).tag(direction)
                    }
                }.pickerStyle(.menu)
            } else if prefs.style.rainbow == .spin {
                Picker("Direction", selection: $prefs.style.clockwise) {
                    Text("↻ CW").tag(true).help("Clockwise")
                    Text("↺ CCW").tag(false).help("Counterclockwise")
                }.pickerStyle(.segmented)
            }
            Toggle("Fill cursor", isOn: $prefs.style.fill)
                .help("Remembered separately for Move, Spin and Fade")
            VStack(spacing: 8) {
                Dial(title: "Speed", value: $prefs.style.speed, limits: 0...2,
                     label: String(format: "%.1f×", prefs.style.speed * 4))
                Dial(title: "Saturation", value: $prefs.style.saturation, limits: 0...1,
                     label: percent(prefs.style.saturation))
                Dial(title: "Brightness", value: $prefs.style.brightness, limits: 0...1,
                     label: percent(prefs.style.brightness))
            }
            Divider()
            HStack {
                if prefs.bundled {
                    Toggle("Launch at login", isOn: Binding(get: { prefs.launchAtLogin },
                                                           set: { prefs.setLogin($0) }))
                }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            }
            if !prefs.loginNote.isEmpty {
                Text(prefs.loginNote).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
