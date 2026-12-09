import CoreText
import UIKit

extension ChatterinoEffect {
    var moves: Bool {
        switch self {
        case .growX, .flipX, .flipY, .cursed: false
        default: true
        }
    }
}

extension ChatterinoPaint {
    var moves: Bool {
        movingImage || ["slide", "pulse", "spin"].contains(animation?.kind ?? "")
    }

    func makeGradient() -> CGGradient? {
        guard let stops, stops.count >= 2 else { return nil }
        let count = min(max(tiles ?? 1, 1), 6)
        var colors: [CGColor] = []
        var locations: [CGFloat] = []
        for tile in 0 ..< count {
            let mirror = count > 1 || animation?.kind == "slide"
            for stop in stops {
                guard let color = RgbColor.fromHex(string: stop.color) else { return nil }
                colors.append(color.uiColor().cgColor)
                locations.append((CGFloat(tile) + stop.position / (mirror ? 2 : 1)) / CGFloat(count))
            }
            if mirror {
                for stop in stops.reversed() {
                    guard let color = RgbColor.fromHex(string: stop.color) else { return nil }
                    colors.append(color.uiColor().cgColor)
                    locations.append((CGFloat(tile + 1) - stop.position / 2) / CGFloat(count))
                }
            }
        }
        return CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: colors as CFArray,
            locations: locations
        )
    }

    func draw(path: CGPath, fontSize: CGFloat, gradient: CGGradient?, context: CGContext, motion: Bool,
              first: CGImage?, source: AnimatedImageSource?)
    {
        let rect = path.boundingBoxOfPath
        guard rect.width > 0, rect.height > 0 else { return }
        context.saveGState()
        defer { context.restoreGState() }
        if type == "image", first == nil {
            return
        }
        for shadow in (shadows ?? []).prefix(3) {
            guard let color = RgbColor.fromHex(string: shadow.color) else { continue }
            context.saveGState()
            let scale = fontSize / 14
            context.setShadow(
                offset: CGSize(width: shadow.x * scale, height: shadow.y * scale),
                blur: shadow.blur * scale,
                color: color.uiColor().cgColor
            )
            context.setFillColor(color.uiColor().cgColor)
            context.addPath(path)
            context.fillPath()
            context.restoreGState()
        }
        context.addPath(path)
        context.clip()
        let time = Date().timeIntervalSince1970
        if type == "image" {
            var frame = first
            if motion, movingImage, let source, source.frameCount > 1 {
                let duration = source.durations.reduce(0, +)
                var t = time.truncatingRemainder(dividingBy: duration)
                for (i, delay) in source.durations.enumerated() {
                    if t < delay {
                        frame = source.frame(at: i) ?? first
                        break
                    }
                    t -= delay
                }
            }
            guard let frame else { return }
            let aspect = CGFloat(frame.width) / CGFloat(max(frame.height, 1))
            var size = rect.size
            if fit == "cover" || fit == "tile" {
                size.width = size.height * aspect
                if fit == "cover",
                   size.width < rect.width
                {
                    size.width = rect.width
                    size.height = size.width / aspect
                }
            }
            if fit == "tile" {
                context.draw(frame, in: CGRect(origin: rect.origin, size: size), byTiling: true)
            } else {
                context.draw(
                    frame,
                    in: CGRect(
                        x: rect.midX - size.width / 2,
                        y: rect.midY - size.height / 2,
                        width: size.width,
                        height: size.height
                    )
                )
            }
            return
        }
        let kind = animation?.kind
        let speed = animation?.speed ?? 6
        let period = speed >= 0.5 ? speed : 6
        let phase = motion ? time.truncatingRemainder(dividingBy: period) / period : 0
        guard let gradient else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let pulse = kind == "pulse" ? 1 + 0.25 * sin(phase * 2 * .pi) : 1
        let offset = kind == "slide" ? phase / CGFloat(max(tiles ?? 1, 1)) : 0
        if type == "radial" {
            let radius = max(rect.width, rect.height) / 2 * pulse
            let inner = radius * offset
            if inner > 0 {
                context.drawRadialGradient(
                    gradient,
                    startCenter: center,
                    startRadius: 0,
                    endCenter: center,
                    endRadius: inner,
                    options: []
                )
            }
            context.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: inner,
                endCenter: center,
                endRadius: inner + radius,
                options: [.drawsAfterEndLocation]
            )
        } else {
            let radians = (angle ?? 0) * .pi / 180 + (kind == "spin" ? phase * 2 * .pi : 0)
            let x = sin(radians), y = cos(radians)
            let length = (abs(x) * rect.width + abs(y) * rect.height) * pulse
            func point(_ amount: CGFloat) -> CGPoint {
                CGPoint(x: center.x + x * length * amount, y: center.y + y * length * amount)
            }
            if offset > 0 {
                context.drawLinearGradient(
                    gradient,
                    start: point(offset - 1.5),
                    end: point(offset - 0.5),
                    options: []
                )
            }
            context.drawLinearGradient(
                gradient,
                start: point(offset - 0.5),
                end: point(offset + 0.5),
                options: offset > 0 ? [.drawsAfterEndLocation] : [
                    .drawsBeforeStartLocation,
                    .drawsAfterEndLocation,
                ]
            )
        }
    }
}

extension CGMutablePath {
    func addChatterinoGlyphs(_ run: CTRun, font: UIFont) {
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(), &glyphs)
        CTRunGetPositions(run, CFRange(), &positions)
        for i in glyphs.indices {
            if let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                addPath(
                    glyph,
                    transform: CGAffineTransform(
                        translationX: positions[i].x,
                        y: positions[i].y
                    )
                )
            }
        }
    }
}
