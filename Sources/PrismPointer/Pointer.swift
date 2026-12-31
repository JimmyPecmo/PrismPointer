import AppKit
import Contour
import Darwin

struct Outline {
    let image: CGImage
    let body: CGImage?
    let solid: CGImage?
    let size: CGSize
    let ink: CGRect
    // Offset from the bottom left of the padded bitmap to the click point.
    let anchor: CGPoint

    func rect(at point: CGPoint, scale: CGFloat) -> CGRect {
        let x = ((point.x - anchor.x) * scale).rounded() / scale
        let y = ((point.y - anchor.y) * scale).rounded() / scale
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}

// Both paths use the same raster and hotspot. Build the emergency mask
// lazily, so ordinary movement and cursor changes pay only for the real rim.
final class CursorArt {
    let actual: Outline?
    private let makeOuter: () -> Outline?
    lazy var emergency: Outline? = makeOuter()

    init(actual: Outline?, makeOuter: @escaping () -> Outline?) {
        self.actual = actual
        self.makeOuter = makeOuter
    }
}

enum CursorVisibility {
    // CGCursorIsVisible is an old CoreGraphics export, unavailable to Swift
    // directly. Treat it as optional and never require it at link time.
    private typealias Query = @convention(c) () -> Int32
    private static let query: Query? = {
        guard let handle = dlopen(nil, RTLD_LAZY),
              let symbol = dlsym(handle, "CGCursorIsVisible") else { return nil }
        return unsafeBitCast(symbol, to: Query.self)
    }()
    static var canVerify: Bool { query != nil }
    static var visible: Bool { (query?() ?? 1) != 0 }
}

@MainActor
final class PointerSampler {
    private struct Geometry: Equatable {
        let size: CGSize
        let hotspot: CGPoint
        let backing: CGFloat
        let factor: CGFloat
        let estimated: Bool
    }

    // Some systems supply a bitmap and hotspot that already include the
    // user's zoom. Compare both measurements before multiplying again.
    private lazy var nominal: [(CGSize, CGPoint)] = [
        NSCursor.arrow, NSCursor.iBeam, NSCursor.pointingHand, NSCursor.crosshair,
        NSCursor.closedHand, NSCursor.openHand, NSCursor.operationNotAllowed,
        NSCursor.dragCopy, NSCursor.dragLink, NSCursor.contextualMenu
    ].map { ($0.image.size, $0.hotSpot) }

    private func automaticZoom(_ cursor: NSCursor) -> CGFloat {
        guard factor > 1, !usingFallback else { return factor }
        let size = cursor.image.size
        let point = cursor.hotSpot
        func matches(_ zoom: CGFloat, tolerance: CGFloat) -> Bool {
            nominal.contains { pair in
                let (base, hot) = pair
                return abs(size.width - base.width * zoom) <= tolerance &&
                    abs(size.height - base.height * zoom) <= tolerance &&
                    abs(point.x - hot.x * zoom) <= tolerance &&
                    abs(point.y - hot.y * zoom) <= tolerance
            }
        }
        if matches(1, tolerance: 0.01) { return factor }
        return matches(factor, tolerance: 0.75) ? 1 : factor
    }

    private var lastGeometry: Geometry?
    private var lastPixels: [UInt8] = []
    private var lastImage: NSImage?
    private var lastArt: CursorArt?
    private var lastScaleCheck = -Double.infinity
    private var factor: CGFloat = 1
    private var lastProbe = -Double.infinity
    private var lastBacking: CGFloat = 0
    private var current: CursorArt?
    private var lastRealTime = -Double.infinity
    private var usingFallback = false

    func reset() {
        current = nil
        lastRealTime = -Double.infinity
        lastProbe = -Double.infinity
    }

    func sample(at time: Double, backing: CGFloat, hiding: Bool) -> CursorArt? {
        guard hiding || CursorVisibility.visible else {
            reset()
            return nil
        }
        // Only shape inspection is rate limited. Position is read on every tick.
        let sameDisplayScale = backing == lastBacking
        if !usingFallback, sameDisplayScale, time >= lastProbe, time - lastProbe < 1.0 / 65.0 {
            return current
        }
        lastProbe = time
        lastBacking = backing
        if time - lastScaleCheck >= 0.4 {
            lastScaleCheck = time
            // Read-only preference. Never modify the system pointer settings.
            let number = CFPreferencesCopyAppValue(
                "mouseDriverCursorSize" as CFString, "com.apple.universalaccess" as CFString
            ) as? NSNumber
            let value = number?.doubleValue ?? 1
            factor = value.isFinite ? CGFloat(min(max(value, 1), 8)) : 1
        }
        var system = NSCursor.currentSystem
        if system == nil && hiding && CursorVisibility.visible {
            system = NSCursor.currentSystem
        }
        // System UI transitions can briefly return no image. Bridge at most
        // 120 ms with the last real shape while we still own a verified hide.
        if system == nil, hiding, !CursorVisibility.visible, sameDisplayScale,
           time >= lastRealTime, time - lastRealTime <= 0.12, current?.actual != nil {
            return current
        }
        usingFallback = system == nil
        let cursor = system ?? NSCursor.arrow
        let zoom = automaticZoom(cursor)
        current = artwork(for: cursor, backing: backing, zoom: zoom, estimated: usingFallback)
        if system != nil && current?.actual != nil { lastRealTime = time }
        return current
    }

    func artwork(for cursor: NSCursor, backing: CGFloat, zoom: CGFloat,
                 estimated: Bool = false) -> CursorArt? {
        let source = cursor.image
        let size = source.size
        let hotspot = cursor.hotSpot
        guard size.width > 1, size.height > 1, hotspot.x.isFinite, hotspot.y.isFinite,
              backing > 0, zoom > 0 else { return nil }
        let geometry = Geometry(size: size, hotspot: hotspot, backing: backing,
                                factor: zoom, estimated: estimated)
        if lastImage === source, lastGeometry == geometry, max(size.width, size.height) < 48 { return lastArt }

        let resolution = backing * zoom
        let pad = ceil(13 * backing)
        let w = ceil(size.width * resolution) + 2 * pad
        let h = ceil(size.height * resolution) + 2 * pad
        guard w <= 1024, h <= 1024, w > 0, h > 0 else { return nil }
        let width = Int(w), height = Int(h)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        // Draw in an unflipped context. Keep fractional rounding at the bottom
        // of the bitmap, so that the top-left hotspot remains anchored.
        let drawn = pixels.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width,
                                          height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: info) else { return false }
            context.translateBy(x: pad, y: h - pad - size.height * resolution)
            context.scaleBy(x: resolution, y: resolution)
            context.interpolationQuality = .high
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            source.draw(in: CGRect(origin: .zero, size: size), from: .zero,
                        operation: .copy, fraction: 1)
            return true
        }
        guard drawn else { return nil }
        // AppKit may wrap identical pixels in a new NSImage every time.
        lastImage = source
        if lastGeometry == geometry, lastPixels == pixels { return lastArt }
        lastGeometry = geometry
        lastPixels = pixels
        lastArt = nil
        func makeImage(_ rgba: [UInt8]) -> CGImage? {
            guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
            return CGImage(width: width, height: height, bitsPerComponent: 8,
                           bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                           bitmapInfo: CGBitmapInfo(rawValue: info), provider: provider,
                           decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
        let anchor = CGPoint(x: pad / backing + hotspot.x * zoom,
                             y: (h - pad) / backing - hotspot.y * zoom)
        let extent = CGSize(width: w / backing, height: h / backing)
        let original = pixels
        let stats = original.withUnsafeBufferPointer { input in
            prism_ink(input.baseAddress, Int32(width), Int32(height), Float(resolution))
        }
        guard stats.width > 0, stats.height > 0 else { return nil }
        // Bitmap scan lines start at the top. The layer's local origin is
        // bottom-left. Ignore transparent canvas, padding and faint shadow.
        let ink = CGRect(x: CGFloat(stats.x) / backing,
                         y: (h - CGFloat(stats.y + stats.height)) / backing,
                         width: CGFloat(stats.width) / backing,
                         height: CGFloat(stats.height) / backing)
        var actual: Outline?
        if !estimated {
            var edge = [UInt8](repeating: 0, count: pixels.count)
            let ok = pixels.withUnsafeMutableBufferPointer { base in
                edge.withUnsafeMutableBufferPointer { output in
                    prism_rim(base.baseAddress, output.baseAddress, Int32(width), Int32(height),
                              Float(resolution))
                }
            }
            if ok != 0 && stats.fine != 0 {
                original.withUnsafeBufferPointer { sourceBytes in
                    edge.withUnsafeMutableBufferPointer { maskBytes in
                        _ = prism_fine_edge(sourceBytes.baseAddress, maskBytes.baseAddress,
                                            Int32(width), Int32(height), Float(backing))
                    }
                }
            }
            if ok != 0, let mask = makeImage(edge), let body = makeImage(pixels) {
                original.withUnsafeBufferPointer { input in
                    edge.withUnsafeMutableBufferPointer { output in
                        prism_fill(input.baseAddress, output.baseAddress, Int32(width), Int32(height))
                    }
                }
                actual = Outline(image: mask, body: body, solid: makeImage(edge),
                                 size: extent, ink: ink, anchor: anchor)
            }
        }
        // Only correct the backing below the native arrow and pointing hand.
        // Centered cursors (especially crosshairs) retain their own hotspot.
        let pointerLike = estimated || [NSCursor.arrow, NSCursor.pointingHand].contains { ref in
            let base = ref.image.size
            let ratio = size.width / max(1, base.width)
            return abs(base.height * ratio - size.height) <= 0.75 &&
                abs(ref.hotSpot.x * ratio - hotspot.x) <= 0.75 &&
                abs(ref.hotSpot.y * ratio - hotspot.y) <= 0.75
        }
        // App switcher arrows may have different canvas metrics. Include
        // tip-hotspot arrows, even when AppKit supplies a custom size.
        let tip = anchor.x <= ink.minX + ink.width * 0.30 &&
            anchor.y >= ink.maxY - ink.height * 0.30
        let correction: CGFloat = (pointerLike || tip) ? min(1, 2 / backing) : 0
        let fallbackAnchor = CGPoint(x: anchor.x + correction, y: anchor.y - correction)
        let art = CursorArt(actual: actual) {
            var outer = original
            let ok = outer.withUnsafeMutableBufferPointer { buffer in
                prism_underlay(buffer.baseAddress, Int32(width), Int32(height),
                               Float(backing), stats.fine)
            }
            guard ok != 0, let mask = makeImage(outer) else { return nil }
            return Outline(image: mask, body: nil, solid: nil, size: extent, ink: ink, anchor: fallbackAnchor)
        }
        // A transparent cursor should remain invisible in both paths.
        if actual != nil || art.emergency != nil { lastArt = art }
        return lastArt
    }
}
