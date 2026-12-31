import AppKit

// Original seven-vertex silhouette in a unit square, measured from the
// bottom left. The same path is used for the bundle, panel and menu bar.
@MainActor
enum AppIcon {
    private static func arrow(in tile: CGRect) -> CGPath {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: tile.minX + x * tile.width, y: tile.minY + y * tile.height)
        }
        let path = CGMutablePath()
        path.move(to: point(0.245, 0.855))
        path.addLine(to: point(0.785, 0.405))
        path.addLine(to: point(0.553, 0.387))
        path.addLine(to: point(0.664, 0.166))
        path.addLine(to: point(0.541, 0.105))
        path.addLine(to: point(0.430, 0.329))
        path.addLine(to: point(0.261, 0.181))
        path.closeSubpath()
        return path
    }

    static let panel = image(points: 34)
    static let status = image(points: 18)

    private static func image(points: Int) -> NSImage {
        let size = NSSize(width: CGFloat(points), height: CGFloat(points))
        guard let raster = render(points * 3, inset: 0) else { return NSImage(size: size) }
        let result = NSImage(cgImage: raster, size: size)
        result.isTemplate = false
        return result
    }

    static func render(_ pixels: Int, inset: CGFloat = 0.085) -> CGImage? {
        guard pixels > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let side = CGFloat(pixels)
        let tile = CGRect(x: 0, y: 0, width: side, height: side)
            .insetBy(dx: inset * side, dy: inset * side)
        let radius = tile.width * 0.224
        let path = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(path)
        ctx.clip()
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fill(tile)
        ctx.addPath(arrow(in: tile))
        ctx.setLineJoin(.round)
        ctx.setLineWidth(tile.width * (pixels <= 64 ? 0.066 : 0.044))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let samples = Ramp(Style()).samples(cycles: 1)
        let positions = samples.locations.map { CGFloat($0.doubleValue) }
        guard let gradient = CGGradient(colorsSpace: space, colors: samples.colors as CFArray,
                                        locations: positions) else { return nil }
        let tip = CGPoint(x: tile.minX + tile.width * 0.245, y: tile.minY + tile.height * 0.855)
        let end = CGPoint(x: tile.minX + tile.width * 0.60, y: tile.minY + tile.height * 0.135)
        ctx.drawLinearGradient(gradient, start: tip, end: end,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return ctx.makeImage()
    }

    static func writeSet(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                guard let cg = render(points * factor),
                      let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                let suffix = factor == 2 ? "@2x" : ""
                let file = "icon_\(points)x\(points)\(suffix).png"
                try data.write(to: folder.appendingPathComponent(file), options: .atomic)
            }
        }
    }
}
