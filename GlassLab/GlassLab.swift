import AppKit
import SwiftUI

// Geometry in a 100 x 124 box. The inner sweep replaces the usual arrow stem.
struct DropArrow: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width / 100, y: rect.minY + y * rect.height / 124)
        }
        var a = Path()
        a.move(to: p(1, 15))
        a.addCurve(to: p(22, 5), control1: p(0, 1), control2: p(11, -4))
        a.addCurve(to: p(95, 74), control1: p(46, 26), control2: p(77, 54))
        a.addCurve(to: p(85, 90), control1: p(104, 84), control2: p(98, 92))
        a.addCurve(to: p(31, 116), control1: p(56, 86), control2: p(49, 96))
        a.addCurve(to: p(7, 107), control1: p(19, 130), control2: p(8, 123))
        a.addCurve(to: p(1, 15), control1: p(5, 80), control2: p(2, 41))
        a.closeSubpath()
        return a
    }
}

enum MaterialTest: String, CaseIterable {
    case crystal = "Crystal", clear = "Clear", regular = "Regular", plain = "No glass"
}

struct Lens: View {
    let mode: MaterialTest
    let round: Bool
    let tint: Bool
    let glints: Bool

    @ViewBuilder func render<S: Shape>(_ shape: S) -> some View {
        ZStack {
            switch mode {
            case .crystal:
                // Transparent optical styling only. Do not blur the underlying window.
                shape.fill(LinearGradient(stops: [
                    .init(color: .white.opacity(0.24), location: 0),
                    .init(color: .black.opacity(0.12), location: 0.22),
                    .init(color: .clear, location: 0.56),
                    .init(color: .white.opacity(0.19), location: 0.83),
                    .init(color: .black.opacity(0.17), location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.stroke(AngularGradient(colors: [.black.opacity(0.5), .white, .white.opacity(0.18),
                    .black.opacity(0.65), .white, .black.opacity(0.45), .white.opacity(0.75),
                    .clear, .black.opacity(0.5)], center: .center), lineWidth: 1.6)
                    .shadow(color: .black.opacity(0.55), radius: 1.5, y: 1)
            case .clear: Color.clear.glassEffect(.clear, in: shape)
            case .regular: Color.clear.glassEffect(.regular, in: shape)
            case .plain: shape.fill(Color.white.opacity(0.09))
            }
            if tint && mode != .plain {
                shape.fill(LinearGradient(colors: [.pink, .orange, .yellow, .mint, .cyan, .indigo, .pink],
                                          startPoint: .topLeading, endPoint: .bottomTrailing)).opacity(0.17)
            }
            if glints && mode != .plain {
                shape.stroke(AngularGradient(colors: [.clear, .cyan.opacity(0.45), .white, .pink,
                    .clear, .clear, .orange.opacity(0.55), .white, .clear, .clear], center: .center),
                    lineWidth: 1.25)
            }
        }
    }

    var body: some View {
        Group {
            if round { render(Circle()) } else { render(DropArrow()) }
        }.padding(6)
    }
}

struct Target: View {
    let checker: Bool
    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            if checker {
                context.fill(Path(bounds), with: .color(.white))
                for row in 0...Int(size.height / 24) {
                    for col in 0...Int(size.width / 24) where (row + col).isMultiple(of: 2) {
                        context.fill(Path(CGRect(x: col * 24, y: row * 24, width: 24, height: 24)),
                                     with: .color(Color(white: 0.13)))
                    }
                }
            } else {
                context.fill(Path(bounds), with: .linearGradient(Gradient(colors: [
                    Color(red: 0.08, green: 0.12, blue: 0.27), .indigo, .pink, .orange
                ]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                for i in stride(from: 12, to: Int(size.height), by: 18) {
                    context.fill(Path(CGRect(x: 0, y: i, width: Int(size.width), height: 2)), with: .color(.white))
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

@MainActor final class Options: ObservableObject {
    @Published var mode = MaterialTest.crystal
    @Published var round = false
    @Published var tint = false
    @Published var glints = true
    @Published var checker = false
    @Published var systemSize = true
    @Published var height = 68.0
    @Published var enabled = true
    @Published var offset = false
}

@MainActor struct Controls: View {
    @ObservedObject var settings: Options
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Glass Lab").font(.title.bold())
                Spacer()
                Toggle("Show lens", isOn: $settings.enabled).toggleStyle(.switch)
            }
            Text(settings.mode == .crystal ? "Crystal previews clarity and highlights only. It does not bend the background." : "Compare straight lines inside and outside the shape. Try Finder too.")
                .foregroundStyle(.secondary)
            Target(checker: settings.checker).frame(height: 230)
            HStack {
                Picker("Material", selection: $settings.mode) {
                    ForEach(MaterialTest.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                Toggle("Circle", isOn: $settings.round)
                Toggle("Checkerboard", isOn: $settings.checker)
            }
            HStack {
                Toggle("System size", isOn: $settings.systemSize)
                Slider(value: $settings.height, in: 16...320, step: 1).disabled(settings.systemSize)
                Text(settings.systemSize ? "Auto" : "\(Int(settings.height)) pt")
                    .monospacedDigit().frame(width: 55, alignment: .trailing)
            }
            HStack {
                Toggle("Rainbow tint", isOn: $settings.tint).disabled(settings.mode == .plain)
                Toggle("Glints", isOn: $settings.glints).disabled(settings.mode == .plain)
                Toggle("Offset from pointer", isOn: $settings.offset)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(22).frame(width: 710)
    }
}

@main @MainActor final class GlassLab: NSObject, NSApplicationDelegate {
    private let settings = Options()
    private var controls: NSWindow!
    private var lens: NSPanel!
    private var timer: Timer?
    private var last: Appearance?
    private var nextCheck = 0.0
    private let sampler = PointerSampler()
    private let cover = CursorCover()
    private var systemHeight: CGFloat = 17
    private var lastBacking: CGFloat = 0

    struct Appearance: Equatable {
        let mode: MaterialTest
        let round, tint, glints: Bool
        let height: CGFloat
    }

    static func main() {
        let app = NSApplication.shared
        let delegate = GlassLab()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        let bar = NSMenu()
        let appItem = NSMenuItem()
        bar.addItem(appItem)
        let menu = NSMenu()
        menu.addItem(withTitle: "Quit Glass Lab", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = menu
        NSApp.mainMenu = bar
        controls = NSWindow(contentViewController: NSHostingController(rootView: Controls(settings: settings)))
        controls.title = "PrismPointer • Glass Lab"
        controls.styleMask = [.titled, .closable, .miniaturizable]
        controls.isReleasedWhenClosed = false
        controls.center()
        NotificationCenter.default.addObserver(self, selector: #selector(closeLab(_:)),
            name: NSWindow.willCloseNotification, object: controls)
        controls.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // The chart is in a different window. No target image is passed to Lens.
        lens = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                       backing: .buffered, defer: false)
        lens.isOpaque = false
        lens.backgroundColor = .clear
        lens.hasShadow = false
        lens.ignoresMouseEvents = true
        lens.hidesOnDeactivate = false
        lens.level = .floating
        lens.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        lens.animationBehavior = .none
        tick()
        let t = Timer(timeInterval: 1.0/60, target: self, selector: #selector(step(_:)), userInfo: nil, repeats: true)
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        cover.releaseCursor()
    }
    @objc private func closeLab(_ note: Notification) {
        timer?.invalidate()
        cover.releaseCursor()
        lens?.orderOut(nil)
        NSApp.terminate(nil)
    }
    @objc private func step(_ sender: Timer) { tick() }

    private func tick() {
        guard settings.enabled else {
            cover.releaseCursor()
            if lens.isVisible { lens.orderOut(nil) }
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let mouse = NSEvent.mouseLocation
        let display = NSScreen.screens.first { $0.frame.contains(mouse) }
        let backing = display?.backingScaleFactor ?? 1
        if settings.systemSize && (now >= nextCheck || lastBacking != backing) {
            lastBacking = backing
            let pref = CFPreferencesCopyAppValue("mouseDriverCursorSize" as CFString,
                                                 "com.apple.universalaccess" as CFString) as? NSNumber
            let scale = min(8, max(1, pref?.doubleValue ?? 1))
            // Measure arrow ink, not the transparent canvas and shadow.
            let art = sampler.artwork(for: NSCursor.arrow, backing: backing, zoom: CGFloat(scale))
            systemHeight = art?.actual?.ink.height ?? art?.emergency?.ink.height ?? (17 * CGFloat(scale))
            nextCheck = now + 0.5
        }
        let h = settings.systemSize ? systemHeight : CGFloat(settings.height)
        let w = settings.round ? h : h * 100 / 124
        let appearance = Appearance(mode: settings.mode, round: settings.round, tint: settings.tint,
                                    glints: settings.glints, height: h)
        // Point on the first cubic at t = 0.35. Keep its location fixed as size changes.
        var x = mouse.x - w * (settings.round ? 0.5 : 3.8455 / 100)
        var top = mouse.y + h * (settings.round ? 0.5 : 3.821875 / 124)
        if settings.offset {
            let screen = display?.frame ?? .zero
            x = mouse.x + w + 30 > screen.maxX ? mouse.x - w - 24 : mouse.x + 24
            top = min(screen.maxY - 6, max(screen.minY + h + 6, mouse.y + h * 0.5))
        }
        let frame = CGRect(x: x - 6, y: top - h - 6, width: w + 12, height: h + 12)
        if last != appearance {
            let host = NSHostingView(rootView: Lens(mode: settings.mode, round: settings.round,
                                                   tint: settings.tint, glints: settings.glints))
            host.sizingOptions = []
            host.frame = CGRect(origin: .zero, size: frame.size)
            host.autoresizingMask = [.width, .height]
            lens.contentView = host
            last = appearance
        }
        if lens.frame != frame { lens.setFrame(frame, display: true) }
        if !lens.isVisible { lens.orderFrontRegardless() }
        // Keep the real pointer for comparison modes without a reliable visible edge.
        if !settings.offset && settings.mode == .crystal && display != nil &&
            lens.occlusionState.contains(.visible) && lens.frame.contains(mouse) {
            if !cover.acquire() { cover.releaseCursor() }
        } else {
            cover.releaseCursor()
        }
    }
}
