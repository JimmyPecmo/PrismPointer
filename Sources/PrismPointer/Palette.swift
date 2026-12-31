import AppKit
import SwiftUI

struct Swatch: Codable, Equatable {
    var h: Double
    var s: Double
    var v: Double
    var span: Double = 1

    init(_ h: Double, _ s: Double = 1, _ v: Double = 1) {
        self.h = h
        self.s = s
        self.v = v
    }

    var valid: Bool {
        [h,s,v].allSatisfy { (0...1).contains($0) } && (0.25...3).contains(span)
    }

    func rgb(saturation: Double = 1, brightness: Double = 1) -> [Double] {
        let t = (h == 1 ? 0 : h) * 6
        let f = t - floor(t)
        let top = v * brightness
        let low = top * (1 - s * saturation)
        let up = low + (top - low) * f
        let down = top - (top - low) * f
        switch Int(t) {
        case 0: return [top,up,low]
        case 1: return [down,top,low]
        case 2: return [low,top,up]
        case 3: return [low,down,top]
        case 4: return [up,low,top]
        default: return [top,low,down]
        }
    }

    var color: Color {
        let c = rgb()
        return Color(.sRGB, red: c[0], green: c[1], blue: c[2])
    }

    var hex: String {
        rgb().map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }

    mutating func applyHex(_ text: String) -> Bool {
        var raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.first == "#" { raw.removeFirst() }
        guard raw.count == 6, raw.allSatisfy({ $0.isHexDigit }),
              let value = Int(raw, radix: 16) else { return false }
        let r = Double(value >> 16) / 255
        let g = Double((value >> 8) & 255) / 255
        let b = Double(value & 255) / 255
        v = max(r, max(g,b))
        let d = v - min(r, min(g,b))
        s = v == 0 ? 0 : d / v
        if d > 0 {
            if v == r { h = ((g-b) / d + 6).truncatingRemainder(dividingBy: 6) / 6 }
            else if v == g { h = ((b-r) / d + 2) / 6 }
            else { h = ((r-g) / d + 4) / 6 }
        }
        return true
    }
}

struct Palette: Codable, Equatable {
    var name: String
    var stops: [Swatch]

    static let defaults: [Palette] = [
        Palette(name: "Spectrum", stops: (0..<6).map { Swatch(Double($0)/6) }),
        Palette(name: "Aurora", stops: [Swatch(0.43,0.84), Swatch(0.52), Swatch(0.67), Swatch(0.78,0.78)]),
        Palette(name: "Sunset", stops: [Swatch(0.105), Swatch(0.03), Swatch(0.95,0.9), Swatch(0.77,0.8)]),
        Palette(name: "Orchid", stops: [Swatch(0.74,0.88), Swatch(0.91,0.76), Swatch(0.96,0.2), Swatch(0.63,0.62)]),
        Palette(name: "Glacier", stops: [Swatch(0.58), Swatch(0.5,0.78), Swatch(0.53,0.08), Swatch(0.64,0.8)])
    ]
    var valid: Bool { (2...8).contains(stops.count) && stops.allSatisfy { $0.valid } }

    // Each stop controls the distance to the next. The final transition closes the loop.
    var positions: [Double] {
        let total = stops.reduce(0.0) { $0 + $1.span }
        var x = 0.0
        return stops.map { stop in
            defer { x += stop.span }
            return x / total
        }
    }
    var preview: LinearGradient {
        let pairs = zip(stops, positions)
        var values = pairs.map { Gradient.Stop(color: $0.0.color, location: CGFloat($0.1)) }
        values.append(Gradient.Stop(color: stops[0].color, location: 1))
        return LinearGradient(gradient: Gradient(stops: values), startPoint: .leading, endPoint: .trailing)
    }
}

// All three effects use the same closed sRGB ramp.
struct Ramp {
    let positions: [Double]
    let colors: [[Double]]
    init(_ style: Style) {
        let palette = style.palette
        positions = palette.positions + [1]
        let c = palette.stops.map { $0.rgb(saturation: style.saturation, brightness: style.brightness) }
        colors = c + [c[0]]
    }
    func color(at phase: Double) -> CGColor {
        let x = phase - floor(phase)
        let end = positions.firstIndex(where: { $0 > x }) ?? (positions.count - 1)
        let start = end - 1
        let k = (x - positions[start]) / (positions[end] - positions[start])
        func mix(_ channel: Int) -> CGFloat {
            CGFloat(colors[start][channel] * (1-k) + colors[end][channel] * k)
        }
        return CGColor(srgbRed: mix(0), green: mix(1), blue: mix(2), alpha: 1)
    }
    func samples(cycles: Int) -> (colors: [CGColor], locations: [NSNumber]) {
        var result: [CGColor] = []
        var locations: [NSNumber] = []
        for loop in 0..<cycles {
            for i in 0..<(positions.count - 1) {
                // Midpoints preserve the original rainbow's 12-segment sampling.
                for p in [positions[i], (positions[i]+positions[i+1])/2] {
                    result.append(color(at: p))
                    locations.append(NSNumber(value: (Double(loop)+p)/Double(cycles)))
                }
            }
        }
        result.append(color(at: 0))
        locations.append(NSNumber(value: 1))
        return (result, locations)
    }
}
