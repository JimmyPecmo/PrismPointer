import AppKit
import QuartzCore

@MainActor
func runChecks() {
    checkAppearance()
    checkPalettes()
    checkGradientSession()
    if let icon = AppIcon.render(256), let data = icon.dataProvider?.data {
        let bytes = data as Data
        var painted = 0
        for i in stride(from: 0, to: bytes.count, by: 4) {
            if max(bytes[i],max(bytes[i+1],bytes[i+2])) > 100 { painted += 1 }
        }
        precondition(painted > 100 && painted < 256*256/2)
    } else { fatalError("Icon rendering failed") }
    let sampler = PointerSampler()
    let point = CGPoint(x: -317, y: 720)
    for cursor in [NSCursor.arrow, NSCursor.iBeam, NSCursor.pointingHand, NSCursor.crosshair,
                   NSCursor.openHand, NSCursor.closedHand] {
        for scale: CGFloat in [1, 2] {
            for zoom: CGFloat in [1, 1.75, 3] {
                guard let art = sampler.artwork(for: cursor, backing: scale, zoom: zoom),
                      let actual = art.actual, let outer = art.emergency else {
                    fatalError("Missing artwork for \(cursor)")
                }
                precondition(actual.body != nil && actual.solid != nil && outer.body == nil)
                for shape in [actual, outer] {
                    let rect = shape.rect(at: point, scale: scale)
                    let pad = ceil(13 * scale) / scale
                    let x = rect.minX + pad + cursor.hotSpot.x * zoom
                    let y = rect.maxY - pad - cursor.hotSpot.y * zoom
                    let dx = shape.anchor.x - actual.anchor.x
                    let dy = shape.anchor.y - actual.anchor.y
                    if shape.body == nil && (cursor === NSCursor.arrow || cursor === NSCursor.pointingHand) {
                        precondition(abs(dx - 1) < 0.001 && abs(dy + 1) < 0.001)
                    }
                    precondition(abs(x + dx - point.x) <= 0.501 / scale)
                    precondition(abs(y + dy - point.y) <= 0.501 / scale)
                    precondition(shape.ink.width > 0 && shape.ink.height > 0)
                    precondition(CGRect(origin: .zero, size: shape.size).contains(shape.ink))
                    precondition(CGFloat(shape.image.width) == scale * rect.width)
                    precondition(CGFloat(shape.image.height) == scale * rect.height)
                    guard let data = shape.image.dataProvider?.data else { fatalError("Missing mask data") }
                    let bytes = data as Data
                    var nonzero = 0
                    for offset in stride(from: 3, to: bytes.count, by: 4) {
                        if bytes[offset] != 0 { nonzero += 1 }
                    }
                    precondition(nonzero > 0 && nonzero < shape.image.width * shape.image.height)
                }
            }
        }
    }
    let blank = NSImage(size: NSSize(width: 8, height: 8), flipped: false) { _ in true }
    let invisible = NSCursor(image: blank, hotSpot: .zero)
    precondition(sampler.artwork(for: invisible, backing: 2, zoom: 1) == nil)
    guard let real = sampler.artwork(for: .arrow, backing: 2, zoom: 1),
          let estimated = sampler.artwork(for: .arrow, backing: 2, zoom: 1, estimated: true)
    else { fatalError("Missing arrow") }
    precondition(estimated.actual == nil && estimated.emergency != nil)
    checkCover(real: real, estimated: estimated)
    print("Passed 72 mask cases, transparent cursor, animation and Dock recovery checks.")
}

@MainActor
private func checkAppearance() {
    // A sticky fallback saved by the beta must have no effect on this release.
    let beta = #"{"enabled":true,"existingEdge":false,"outerCover":false,"speed":0.5}"#
    var style = try! JSONDecoder().decode(Style.self, from: Data(beta.utf8))
    precondition(style.rainbow == .move && style.speed == 0.5 && style.travel == .downLeft)
    let paint = RainbowPaint()
    let ink = CGRect(x: 11, y: 32, width: 17, height: 28)
    let center = CGPoint(x: ink.midX, y: ink.midY)
    for travel in Travel.allCases {
        style.travel = travel
        paint.update(phase: 0.25, style: style, ink: ink)
        let p = paint.gradient.position
        paint.update(phase: 0.75, style: style, ink: ink)
        let q = paint.gradient.position
        let forward = (q.x - p.x) * cos(travel.angle) + (q.y - p.y) * sin(travel.angle)
        precondition(forward > 0 && paint.gradient.type == .axial)
        precondition(paint.gradient.colors?.count == 37)
    }
    style.rainbow = .spin
    for cw in [true,false] {
        style.clockwise = cw
        paint.update(phase: 0.25, style: style, ink: ink)
        precondition(paint.gradient.type == .conic && paint.gradient.position == center)
        precondition(!paint.gradient.isHidden && paint.gradient.colors?.count == 13)
        precondition((paint.gradient.affineTransform().b < 0) == cw)
    }
    style.rainbow = .fade
    paint.update(phase: 0, style: style, ink: ink)
    let red = paint.ring.backgroundColor?.components
    paint.update(phase: 0.5, style: style, ink: ink)
    precondition(paint.gradient.isHidden && red != nil && paint.ring.backgroundColor?.components != red)
    let encoded = try! JSONEncoder().encode(style)
    let restored = try! JSONDecoder().decode(Style.self, from: encoded)
    precondition(restored == style && !String(decoding: encoded, as: UTF8.self).contains("outerCover"))
    style.rainbow = .spin
    paint.update(phase: 0.5, style: style, ink: ink)
    precondition(!paint.gradient.isHidden && paint.ring.backgroundColor == nil)
}

@MainActor
private func checkCover(real: CursorArt, estimated: CursorArt) {
    var visible = true
    var count = 0
    var configured = false
    var time = 1.0
    var simulateFailure = false
    var rejectOnce = false
    let operations = CursorOperations(
        supported: { true }, visible: { visible },
        configure: { configured = $0; return true },
        hide: {
            if rejectOnce { rejectOnce = false; return false }
            count += 1
            if !simulateFailure { visible = false }
            return true
        },
        show: {
            count -= 1
            visible = true
            return true
        },
        now: { time }
    )
    let cover = CursorCover(api: operations)
    let selection = OutlineSelection(cover: cover)
    for _ in 0..<120 {
        visible = true
        time += 1.0 / 120
        let drawn = selection.select(real, now: time, atEdge: true)
        precondition(drawn?.body != nil && configured && count == 1 && !visible)
    }
    visible = true
    rejectOnce = true
    precondition(selection.select(real, now: time, atEdge: true)?.body != nil)
    precondition(!visible && count == 1 && !rejectOnce)
    simulateFailure = true
    visible = true
    for _ in 0..<90 {
        time += 1.0 / 120
        let drawn = selection.select(real, now: time, atEdge: true)
        precondition(drawn != nil && drawn?.body == nil && visible && count == 0)
    }
    simulateFailure = false
    precondition(selection.select(real, now: time, atEdge: false)?.body != nil)
    precondition(selection.select(estimated, now: time, atEdge: false)?.body == nil)
    precondition(visible && count == 0 && !configured)
    precondition(selection.select(real, now: time, atEdge: false)?.body != nil)
    time += 1
    cover.expireIfNeeded()
    precondition(count == 0 && visible)
    _ = selection.select(real, now: time, atEdge: false)
    time += 0.02
    precondition(selection.select(real, now: time, atEdge: false)?.body != nil)
    selection.reset()
    selection.reset()
    precondition(visible && count == 0 && !configured)
}


@MainActor
private func checkPalettes() {
    var style = Style()
    precondition(style.palettes.count == 5 && !style.fill)
    style.fill = true
    style.rainbow = .spin
    precondition(!style.fill)
    style.rainbow = .fade
    precondition(!style.fill)
    style.fill = true
    style.rainbow = .move
    precondition(style.fill)
    for slot in 0..<5 {
        style.slot = slot
        let samples = Ramp(style).samples(cycles: 3)
        precondition(samples.colors.count == samples.locations.count)
        precondition(samples.locations.first?.doubleValue == 0 && samples.locations.last?.doubleValue == 1)
        for i in 1..<samples.locations.count {
            precondition(samples.locations[i-1].doubleValue < samples.locations[i].doubleValue)
        }
    }
    var color = Swatch(0)
    precondition(color.applyHex("#E34CA5") && color.hex == "E34CA5")
    precondition(!color.applyHex("XYZ") && color.hex == "E34CA5")
    color.span = 2.5
    style.palette.stops[0] = color
    precondition(style.palettes[0] == Palette.defaults[0])
    let data = try! JSONEncoder().encode(style)
    let decoded = try! JSONDecoder().decode(Style.self, from: data)
    precondition(decoded == style && decoded.fills == [.move, .fade])
    let ramp = Ramp(style)
    precondition(ramp.color(at: 0).components == ramp.color(at: 1).components)
    print("Five preset, color, fill and persistence checks passed.")
}

@MainActor
private func checkGradientSession() {
    var style = Style()
    style.slot = 2
    style.fill = true
    let start = style
    let session = GradientSession(style)
    let first = style.palette.stops[0]
    precondition(session.selected == 0 && session.draft == nil)
    precondition(session.editHex("#23", for: first) == nil && session.draft == "#23")
    guard let edited = session.editHex("#2386FE", for: first) else {
        fatalError("Valid hex was rejected")
    }
    style.palette.stops[0] = edited
    precondition(style.palette.stops[0].hex == "2386FE")
    session.select(1)
    precondition(session.selected == 1 && session.draft == nil)
    style.slot = 3
    style.palette.name = "Custom"
    precondition(session.original == start)
    let reopened = GradientSession(style)
    precondition(reopened.original == style && reopened.selected == 0 && reopened.draft == nil)
    print("Editor snapshot, draft, selection and reopen checks passed.")
}
