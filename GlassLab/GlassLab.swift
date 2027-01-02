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
    case optical = "Optics", crystal = "Crystal", clear = "Clear", regular = "Regular", plain = "No glass"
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
            case .optical, .clear: Color.clear.glassEffect(.clear, in: shape)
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

// Simulated light from above the display. No sampling of desktop colors.
@MainActor final class Highlights: NSView {
    var round = true
    var light = CGPoint.zero
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let box = round ? bounds : bounds.insetBy(dx: 6, dy: 6)
        let path = round ? CGPath(ellipseIn: box, transform: nil) : DropArrow().path(in: box).cgPath
        let space = CGColorSpaceCreateDeviceRGB()
        func shine(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ alpha: CGFloat,
                   tangent: CGFloat = 0, aspect: CGFloat = 1) {
            let colors = [CGColor(red: 1, green: 0.99, blue: 0.97, alpha: alpha),
                          CGColor(red: 0.98, green: 0.99, blue: 1, alpha: alpha * 0.60),
                          CGColor(red: 0.9, green: 0.95, blue: 1, alpha: alpha * 0.13),
                          CGColor(red: 0.8, green: 0.93, blue: 1, alpha: 0)]
            guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil) else { return }
            let point = CGPoint(x: box.minX+x*box.width, y: box.minY+y*box.height)
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: point.x, y: point.y)
            c.rotate(by: tangent)
            c.scaleBy(x: 1, y: aspect)
            c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero,
                                 endRadius: radius*box.width, options: [])
        }
        let angle: CGFloat = -2.15 + light.x * 0.95 + light.y * 0.42
        let x = round ? 0.5+0.48*cos(angle) : 0.14+0.11*light.x
        let y = round ? 0.5+0.48*sin(angle) : 0.10+0.06*light.y
        c.saveGState()
        c.addPath(path)
        c.clip()
        let tangent: CGFloat = round ? angle + .pi / 2 : -0.78 + 0.24 * light.x
        shine(x,y,0.40,0.28,tangent: tangent,aspect: 0.47)
        c.addPath(path)
        c.setLineWidth(max(2,box.width*0.075))
        c.replacePathWithStrokedPath()
        c.clip()
        shine(x,y,0.34,0.68,tangent: tangent,aspect: 0.36)
        if round {
            shine(1-x,1-y,0.38,0.75)
        } else {
            shine(0.58-0.18*light.x,0.76+0.06*light.x,0.36,0.88)
            shine(0.61+0.14*light.y,0.33+0.11*light.y,0.24,0.74)
        }
        c.restoreGState()
    }
}

struct Target: View {
    let checker: Bool
    let solid: Bool
    let phase: CGFloat?
    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            if solid {
                context.fill(Path(bounds), with: .color(Color(white: 0.42)))
            } else if checker {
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
            if let phase = phase {
                // A fresh stripe should cross every portion of a stationary lens.
                let x = phase * (size.width + 48) - 48
                context.fill(Path(CGRect(x: x, y: 0, width: 48, height: size.height)), with: .color(.cyan))
                context.fill(Path(CGRect(x: x + 22, y: 0, width: 4, height: size.height)), with: .color(.black))
            }
        }.clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

@MainActor final class Options: ObservableObject {
    @Published var mode = MaterialTest.optical
    @Published var blur = 0.0
    @Published var inner = 12.0
    @Published var outer = 3.0
    @Published var reach = 100.0
    @Published var dome = true
    @Published var flatten = true
    @Published var tuned = true
    @Published var shadow = 0.15
    @Published var diagnostic = "Waiting for material"
    func inputs(radius: Double) -> [String:NSNumber] {
        // Scale the inner falloff independently of the narrow outer rim.
        let depth = dome ? radius * reach / 100 : 10
        let strength: Double
        if !dome {
            strength = inner
        } else if legacy {
            strength = min(120, max(-120, inner * radius / (round ? 14 : 21)))
        } else {
            // Keep the response monotone even at the largest lens size.
            let limit = min(120.0, min(radius, depth) * (round ? 0.75 : 0.5))
            strength = limit * inner / (12 + abs(inner))
        }
        var v: [String:NSNumber] = [
            "inputBlurRadius": NSNumber(value: blur),
            "inputInnerRefractionAmount": NSNumber(value: strength),
            "inputOuterRefractionAmount": NSNumber(value: outer),
            "inputInnerRefractionHeight": NSNumber(value: depth),
            "inputOuterRefractionHeight": NSNumber(value: 5.0),
            "inputRefractionOpacity": 1,
            "inputShadowOpacity": NSNumber(value: shadow)
        ]
        if flatten {
            v["inputBleedOpacity"] = 0
            v["inputBleedBlurRadius"] = 0
            for i in 0..<5 { v["inputBlurOpacity\(i)"] = 0 } }
        return v
    }
    @Published var round = true
    @Published var tint = false
    @Published var glints = true
    @Published var checker = false
    @Published var extraMargin = true
    @Published var nativeScale = false
    @Published var grid = false
    @Published var legacy = true
    @Published var oversize = true
    var magnification: CGFloat { mode == .optical && oversize ? 1.42 : 1 }
    @Published var fixedPanel = true
    @Published var sweep = false
    @Published var solid = false
    @Published var systemSize = true
    @Published var height = 68.0
    @Published var enabled = true
    @Published var offset = true
}

@MainActor struct Controls: View {
    @ObservedObject var settings: Options
    private func knob(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(name).frame(width: 80, alignment: .leading)
            Slider(value: value, in: range, step: 0.5)
            Text(String(format: "%.1f", value.wrappedValue)).monospacedDigit().frame(width: 50)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Glass Lab").font(.title.bold())
                Button("Bright grid  ⌘G") { settings.grid.toggle() }.keyboardShortcut("g")
                if settings.mode == .optical {
                    Toggle("Strong bend", isOn: $settings.legacy).keyboardShortcut("d")
                }
                Spacer()
                Toggle("Show lens", isOn: $settings.enabled).toggleStyle(.switch)
            }
            Text(settings.mode == .crystal ? "Crystal previews clarity and highlights only. It does not bend the background." : "Compare straight lines inside and outside the shape. Try Finder too.")
                .foregroundStyle(.secondary)
            Group {
                if settings.sweep {
                    TimelineView(.animation(minimumInterval: 1.0/30)) { tick in
                        let seconds = tick.date.timeIntervalSinceReferenceDate
                        Target(checker: settings.checker, solid: settings.solid,
                               phase: CGFloat(seconds.truncatingRemainder(dividingBy: 4) / 4))
                    }
                } else {
                    Target(checker: settings.checker, solid: settings.solid, phase: nil)
                }
            }.frame(height: 200)
            HStack {
                Toggle("Fixed panel", isOn: $settings.fixedPanel).keyboardShortcut("p")
                Toggle("Sweep", isOn: $settings.sweep).keyboardShortcut("s")
                Toggle("Solid", isOn: $settings.solid)
                Spacer()
                if settings.mode == .optical {
                    Toggle("Extra margin", isOn: $settings.extraMargin).keyboardShortcut("m", modifiers: [.command, .shift])
                    Toggle("Native scale", isOn: $settings.nativeScale).keyboardShortcut("n")
                }
            }
            HStack {
                Picker("Material", selection: $settings.mode) {
                    ForEach(MaterialTest.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                Toggle("Circle", isOn: $settings.round)
                Toggle("Checkerboard", isOn: $settings.checker).disabled(settings.solid)
            }
            HStack {
                Toggle("System size", isOn: $settings.systemSize)
                Slider(value: $settings.height, in: 16...320, step: 1).disabled(settings.systemSize)
                Text(settings.systemSize ? "Auto" : "\(Int(settings.height)) pt")
                    .monospacedDigit().frame(width: 55, alignment: .trailing)
            }
            if settings.mode == .optical {
                HStack {
                    Toggle("Tune material", isOn: $settings.tuned)
                    Toggle("Remove progressive blur", isOn: $settings.flatten)
                    Toggle("Light", isOn: $settings.glints).keyboardShortcut("l")
                    Button("Zero bend") { settings.inner = 0; settings.outer = 0 }
                    Button("Reset") {
                        settings.inner = 12; settings.outer = 3; settings.oversize = true; settings.blur = 0
                        settings.legacy = true; settings.reach = 100; settings.dome = true; settings.flatten = true; settings.tuned = true
                        settings.shadow = 0.15; settings.glints = true
                    }
                }
                HStack { knob("Inner", $settings.inner, 0...60); knob("Outer", $settings.outer, 0...30) }
                HStack { Toggle("Dome", isOn: $settings.dome); knob("Reach %", $settings.reach, 10...150).disabled(!settings.dome); knob("Blur", $settings.blur, 0...12) }
                HStack {
                    Text("Shadow")
                    Slider(value: $settings.shadow, in: 0...1).frame(width: 90)
                    Spacer()
                    Text(settings.diagnostic).font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                if settings.mode != .optical {
                Toggle("Rainbow tint", isOn: $settings.tint).disabled(settings.mode == .plain)
                Toggle("Glints", isOn: $settings.glints).disabled(settings.mode == .plain)
                }
                Toggle("Offset from pointer", isOn: $settings.offset)
                Spacer()
                if settings.mode == .optical {
                    Toggle("Oversize glass", isOn: $settings.oversize).keyboardShortcut("k")
                }
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(22).frame(width: 710)
        .overlay {
            if settings.grid {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)),
                                 with: .color(Color(red: 1, green: 0.97, blue: 0.78)))
                    for x in stride(from: 0, to: Int(size.width), by: 24) {
                        context.fill(Path(CGRect(x: CGFloat(x), y: 0, width: 2, height: size.height)),
                                     with: .color(.orange))
                    }
                    for y in stride(from: 0, to: Int(size.height), by: 24) {
                        context.fill(Path(CGRect(x: 0, y: CGFloat(y), width: size.width, height: 2)),
                                     with: .color(.cyan))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { settings.grid = false }
                .overlay(alignment: .top) {
                    Text(settings.oversize ? "Oversized glass   •   ⌘K compare   •   Click to exit" : "Original glass   •   ⌘K compare   •   Click to exit")
                        .foregroundStyle(.black).padding(8).allowsHitTesting(false)
                }
            }
        }
    }
}

final class LensCrop: NSView {
    override var isFlipped: Bool { true }
}

final class LensPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

@main @MainActor final class GlassLab: NSObject, NSApplicationDelegate {
    private let settings = Options()
    private var controls: NSWindow!
    private var lens: NSPanel!
    private var timer: Timer?
    private weak var carrier: NSView?
    private weak var highlights: Highlights?
    private var last: Appearance?

    private var nextCheck = 0.0
    private let sampler = PointerSampler()
    private let cover = CursorCover()
    private var systemHeight: CGFloat = 17
    private var lastBacking: CGFloat = 0

    struct Appearance: Equatable {
        let mode: MaterialTest
        let tuned, flatten, extraMargin, nativeScale: Bool
        let round, tint, glints, fixed, oversize: Bool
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
        controls.title = "PrismPointer • Glass Lab 4.1"
        controls.styleMask = [.titled, .closable, .miniaturizable]
        controls.isReleasedWhenClosed = false
        controls.center()
        NotificationCenter.default.addObserver(self, selector: #selector(closeLab(_:)),
            name: NSWindow.willCloseNotification, object: controls)
        controls.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // The chart is in a different window. No target image is passed to Lens.
        lens = LensPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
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
        let appearance = Appearance(mode: settings.mode, tuned: settings.tuned, flatten: settings.flatten,
                                    extraMargin: settings.extraMargin, nativeScale: settings.nativeScale, round: settings.round, tint: settings.tint,
                                    glints: settings.glints, fixed: settings.fixedPanel, oversize: settings.oversize, height: h)
        // Point on the first cubic at t = 0.35. Keep its location fixed as size changes.
        var x = mouse.x - w * (settings.round ? 0.5 : 3.8455 / 100)
        var top = mouse.y + h * (settings.round ? 0.5 : 3.821875 / 124)
        if settings.offset {
            let screen = display?.frame ?? .zero
            x = mouse.x + w + 30 > screen.maxX ? mouse.x - w - 24 : mouse.x + 24
            top = min(screen.maxY - 6, max(screen.minY + h + 6, mouse.y + h * 0.5))
        }
        let pad: CGFloat = settings.mode == .optical && settings.round ? ceil(h * 0.6) : (settings.magnification > 1 ? ceil(h * 0.3) + 6 : 6)
        let frame = CGRect(x: x - pad, y: top - h - pad, width: w + 2*pad, height: h + 2*pad)
        // Move the material inside a stationary panel so the compositor sees
        // a new sampling region even when only the pointer position changes.
        let margin = max(80, ceil(h * 0.65))
        let region = frame.insetBy(dx: -margin, dy: -margin)
        if settings.fixedPanel, let screen = display {
            // Keep a stable coordinate system across the display. The root is
            // transparent and click-through. Only the small lens has material.
            if lens.frame != screen.frame { lens.setFrame(screen.frame, display: false) }
        } else if last != appearance || !lens.frame.contains(region) {
            lens.setFrame(region.insetBy(dx: -140, dy: -140), display: false)
        }
        let local = lens.convertFromScreen(frame)
        if last != appearance {
            let host: NSView
            if settings.magnification > 1 {
                // Give the material its own larger boundary. A separate parent
                // masks the output, leaving the on-screen tip and size unchanged.
                let container = LensCrop(frame: CGRect(origin: .zero, size: frame.size))
                container.wantsLayer = true
                let box = container.bounds.insetBy(dx: pad, dy: pad)
                let extra = settings.magnification - 1
                let large = CGRect(x: box.minX - w * extra * (settings.round ? 0.5 : 0.32),
                                   y: box.minY - h * extra * 0.5,
                                   width: w * settings.magnification, height: h * settings.magnification)
                if settings.round {
                    let glass = NSGlassEffectView(frame: large)
                    glass.style = .clear
                    glass.cornerRadius = large.height / 2
                    glass.wantsLayer = true
                    container.addSubview(glass)
                } else {
                    let swift = NSHostingView(rootView: Lens(mode: .optical, round: false, tint: false, glints: false))
                    swift.sizingOptions = []
                    swift.frame = large.insetBy(dx: -6, dy: -6)
                    container.addSubview(swift)
                }
                let mask = CAShapeLayer()
                mask.frame = container.bounds
                mask.path = settings.round ? CGPath(ellipseIn: box, transform: nil) : DropArrow().path(in: box).cgPath
                container.layer?.mask = mask
                host = container
            } else if settings.mode == .optical && settings.round {
                let container = NSView(frame: CGRect(origin: .zero, size: frame.size))
                container.wantsLayer = true
                let glass = NSGlassEffectView(frame: CGRect(x: pad, y: pad, width: w, height: h))
                glass.style = .clear
                glass.cornerRadius = h / 2
                glass.wantsLayer = true
                container.addSubview(glass)
                host = container
            } else {
                let swift = NSHostingView(rootView: Lens(mode: settings.mode, round: settings.round,
                    tint: settings.mode != .optical && settings.tint, glints: settings.mode != .optical && settings.glints))
                swift.sizingOptions = []
                host = swift
            }
            host.frame = CGRect(origin: .zero, size: frame.size)
            let root = NSView(frame: CGRect(origin: .zero, size: lens.frame.size))
            root.wantsLayer = true
            host.autoresizingMask = []
            host.frame = local
            root.addSubview(host)
            lens.contentView = root
            carrier = host
            highlights = nil
            if settings.mode == .optical && settings.glints {
                let shine = Highlights(frame: settings.round ? host.bounds.insetBy(dx: pad, dy: pad) : host.bounds.insetBy(dx: pad - 6, dy: pad - 6))
                shine.round = settings.round
                shine.autoresizingMask = settings.round ? [] : [.width, .height]
                host.addSubview(shine)
                highlights = shine
            }
            last = appearance
        }
        if let host = carrier, host.frame != local {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let previous = host.frame
            host.frame = local
            if settings.fixedPanel {
                host.superview?.setNeedsDisplay(previous)
                host.superview?.setNeedsDisplay(local)
            }
            host.needsDisplay = true
            CATransaction.commit()
        }
        if let shine = highlights, let screen = display?.frame {
            let light = CGPoint(x: 2*(mouse.x-screen.midX)/screen.width,
                                y: 2*(mouse.y-screen.midY)/screen.height)
            if shine.light != light {
                shine.light = light
                shine.needsDisplay = true
            }
        }
        if !lens.isVisible { lens.orderFrontRegardless() }
        if settings.mode == .optical, let view = lens.contentView {
            let radius = Double(min(w,h)) / 2
            let inputs = settings.inputs(radius: radius * Double(settings.magnification))
            // Keep padding stable as strength changes. Bound temporary surface size.
            let overscan = settings.extraMargin ? min(128.0, ceil(radius) + 8.0) : 0.0
            do {
                let status = settings.tuned ? PPAdjust(view, inputs, overscan, settings.nativeScale) : "Stock material"
                if settings.diagnostic != status { settings.diagnostic = status }
            }
        }
        // Keep the real pointer for comparison modes without a reliable visible edge.
        if !settings.offset && settings.mode == .crystal && display != nil &&
            lens.occlusionState.contains(.visible) && frame.contains(mouse) {
            if !cover.acquire() { cover.releaseCursor() }
        } else {
            cover.releaseCursor()
        }
    }
}
