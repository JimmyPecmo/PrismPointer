import AppKit
import QuartzCore
import Contour

private final class GlassWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

@MainActor
final class RainbowPaint {
    let ring = CALayer()
    let gradient = CAGradientLayer()
    private var ramp = Ramp(Style())
    private var previous: Style?
    private var previousInk = CGRect.null
    private var center = CGPoint.zero
    private var vector = CGPoint.zero

    init() { ring.addSublayer(gradient) }

    func update(phase: Double, style: Style, ink: CGRect) {
        let recolor = previous?.saturation != style.saturation ||
            previous?.brightness != style.brightness || previous?.palette.stops != style.palette.stops
        if recolor { ramp = Ramp(style) }
        let changed = previous?.rainbow != style.rainbow
        if changed || previous?.travel != style.travel || ink != previousInk {
            center = CGPoint(x: ink.midX, y: ink.midY)
            gradient.isHidden = style.rainbow == .fade
            gradient.setAffineTransform(.identity)
            gradient.position = center
            ring.backgroundColor = nil
            let diagonal = ceil(hypot(ink.width, ink.height)) + 12
            if style.rainbow == .move {
                let angle = style.travel.angle
                let dx = cos(angle), dy = sin(angle)
                let span = abs(dx) * ink.width + abs(dy) * ink.height
                let period = max(12, span * 1.15 + 4)
                vector = CGPoint(x: dx * period, y: dy * period)
                gradient.type = .axial
                gradient.startPoint = CGPoint(x: 0, y: 0.5)
                gradient.endPoint = CGPoint(x: 1, y: 0.5)
                // Three identical periods keep both ends beyond the ink
                // during a complete sweep. Wrapping the phase is seamless.
                gradient.bounds = CGRect(x: 0, y: 0, width: 3 * period, height: diagonal)
                gradient.setAffineTransform(CGAffineTransform(rotationAngle: angle))
            } else if style.rainbow == .spin {
                gradient.type = .conic
                gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
                gradient.endPoint = CGPoint(x: 0.5, y: 1)
                gradient.bounds = CGRect(x: 0, y: 0, width: diagonal, height: diagonal)
            }
            previousInk = ink
        }
        if style.rainbow != .fade && (changed || recolor) {
            let samples = ramp.samples(cycles: style.rainbow == .move ? 3 : 1)
            gradient.locations = nil
            gradient.colors = samples.colors
            gradient.locations = samples.locations
        }
        switch style.rainbow {
        case .move:
            let shift = CGFloat(phase - 0.5)
            gradient.position = CGPoint(x: center.x + shift * vector.x,
                                        y: center.y + shift * vector.y)
        case .spin:
            let angle = CGFloat(phase) * 2 * CGFloat.pi
            gradient.setAffineTransform(CGAffineTransform(rotationAngle: style.clockwise ? -angle : angle))
        case .fade:
            ring.backgroundColor = ramp.color(at: phase)
        }
        previous = style
    }
}

@MainActor
private final class Surface {
    let screen: NSScreen
    let frame: CGRect
    let workArea: CGRect
    private let window: GlassWindow
    private let group = CALayer()
    private let body = CALayer()
    private let paint = RainbowPaint()
    var drawable: Bool { window.isVisible && window.occlusionState.contains(.visible) }
    private let stencil = CALayer()
    private var image: CGImage?

    init(screen: NSScreen) {
        self.screen = screen
        frame = screen.frame
        workArea = screen.visibleFrame
        window = GlassWindow(contentRect: screen.frame, styleMask: [.borderless],
                             backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = true
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.animationBehavior = .none
        let host = NSView(frame: CGRect(origin: .zero, size: frame.size))
        let root = CALayer()
        root.contentsScale = screen.backingScaleFactor
        root.masksToBounds = true
        host.layer = root
        host.wantsLayer = true
        window.contentView = host

        group.isHidden = true
        group.anchorPoint = .zero
        group.addSublayer(body)
        group.addSublayer(paint.ring)
        paint.ring.mask = stencil
        paint.gradient.contentsScale = screen.backingScaleFactor
        root.addSublayer(group)
        window.orderFrontRegardless()
    }

    func close() { window.close() }
    func hide() { if !group.isHidden { group.isHidden = true } }

    func show(_ outline: Outline, rect: CGRect, phase: Double, style: Style) {
        guard rect.intersects(frame) else { hide(); return }
        let pixels = style.fill ? (outline.solid ?? outline.image) : outline.image
        if image !== pixels {
            image = pixels
            group.bounds = CGRect(origin: .zero, size: outline.size)
            paint.ring.frame = group.bounds
            body.frame = group.bounds
            body.contentsScale = CGFloat(outline.image.width) / outline.size.width
            body.contents = outline.body
            body.isHidden = outline.body == nil || (style.fill && outline.solid != nil)
            stencil.frame = paint.ring.bounds
            stencil.contentsScale = CGFloat(outline.image.width) / outline.size.width
            stencil.contents = pixels
        }
        group.position = CGPoint(x: rect.minX - frame.minX, y: rect.minY - frame.minY)
        paint.update(phase: phase, style: style, ink: outline.ink)
        group.isHidden = false
    }
}

@MainActor
final class OutlineSelection {
    let cover: CursorCover
    private var retry = PrismRecovery()
    private let diagnose = CommandLine.arguments.contains("--diagnostics")
    private var lastPath: String?

    // Optional path changes only. Never log cursor coordinates or image data.
    private func report(_ message: String) {
        guard diagnose, message != lastPath else { return }
        lastPath = message
        print("PrismPointer · " + message)
    }

    init(cover: CursorCover = CursorCover()) { self.cover = cover }
    func resetRetry() { retry = PrismRecovery() }
    func reset() {
        cover.releaseCursor()
        lastPath = nil
        resetRetry()
    }

    // Fallback belongs to this frame only. It cannot update the user's
    // settings, switch animation styles, or stop subsequent recovery.
    func select(_ art: CursorArt, now: Double, atEdge: Bool) -> Outline? {
        if let actual = art.actual {
            if prism_should_try(&retry, now, atEdge ? 1 : 0) != 0 {
                let verified = cover.acquire()
                prism_did_try(&retry, now, verified ? 1 : 0)
                if verified {
                    report("Actual outline")
                    return actual
                }
            }
        } else {
            retry = PrismRecovery()
        }
        cover.releaseCursor()
        guard cover.nativeVisible else { return nil }
        report(art.actual == nil ? "Fallback · no usable cursor image" :
                                   "Fallback · system cursor still visible")
        return art.emergency
    }
}

@MainActor
final class Overlay: NSObject {
    private var surfaces: [Surface] = []
    private var active: Surface?
    private var link: CADisplayLink?
    private var style = Style()
    private let sampler = PointerSampler()
    private let selection = OutlineSelection()
    private var motion = PrismMotion()
    private var phase = 0.0
    private var previousTime: Double?

    func apply(_ newStyle: Style) {
        style = newStyle
        if !style.enabled { stop() }
        else if link == nil { rebuild() }
    }

    func stop() {
        selection.reset()
        sampler.reset()
        motion = PrismMotion()
        link?.invalidate()
        link = nil
        previousTime = nil
        active = nil
        for surface in surfaces { surface.close() }
        surfaces.removeAll()
    }

    func rebuild() {
        stop()
        guard style.enabled else { return }
        surfaces = NSScreen.screens.map { Surface(screen: $0) }
        let point = NSEvent.mouseLocation
        if let initial = surface(at: point) ?? surfaces.first { follow(initial) }
    }

    private func surface(at point: CGPoint) -> Surface? {
        // AppKit positions are bottom-up. Include the very top screen edge.
        surfaces.first {
            point.x >= $0.frame.minX && point.x < $0.frame.maxX &&
            point.y > $0.frame.minY && point.y <= $0.frame.maxY
        } ?? surfaces.first { $0.frame.contains(point) }
    }

    private func follow(_ surface: Surface) {
        link?.invalidate()
        active = surface
        let next = surface.screen.displayLink(target: self, selector: #selector(tick(_:)))
        let hz = Float(surface.screen.maximumFramesPerSecond)
        if hz > 0 {
            next.preferredFrameRateRange = CAFrameRateRange(minimum: hz, maximum: hz, preferred: hz)
        }
        link = next
        next.add(to: .main, forMode: .common)
    }

    private func pauseDrawing() {
        selection.reset()
        motion = PrismMotion()
        for surface in surfaces { surface.hide() }
    }

    @objc private func tick(_ sender: CADisplayLink) {
        guard sender === link, let current = active else { return }
        let t = sender.targetTimestamp
        let interval = max(0, t - sender.timestamp)
        if let last = previousTime {
            phase = (phase + max(0, t - last) * style.speed).truncatingRemainder(dividingBy: 1)
        }
        previousTime = t
        let backing = current.screen.backingScaleFactor
        let hiding = selection.cover.hiding
        var artwork = sampler.sample(at: t, backing: backing, hiding: hiding)
        // Poll late, after the cursor image work.
        let point = NSEvent.mouseLocation
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let destination = surface(at: point) else {
            pauseDrawing()
            return
        }
        let scale = destination.screen.backingScaleFactor
        if destination !== current {
            follow(destination)
            selection.resetRetry()
            motion = PrismMotion()
            if scale != backing {
                artwork = sampler.sample(at: t, backing: scale, hiding: hiding)
            }
        }
        guard destination.drawable, let art = artwork else {
            pauseDrawing()
            return
        }
        let now = CACurrentMediaTime()
        let atEdge = !destination.workArea.contains(point)
        guard let shape = selection.select(art, now: now, atEdge: atEdge) else {
            pauseDrawing()
            return
        }
        let offset = prism_offset(&motion, Double(point.x), Double(point.y),
                                  now, interval, 0.60)
        let predicted = CGPoint(x: point.x + CGFloat(offset.x), y: point.y + CGFloat(offset.y))
        let displayPoint = destination.frame.contains(predicted) ? predicted : point
        let rect = shape.rect(at: displayPoint, scale: scale)
        for s in surfaces { s.show(shape, rect: rect, phase: phase, style: style) }
    }
}
