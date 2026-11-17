import AppKit
import CoreText
import QuartzCore

/// Anime-style tap effects drawn with Core Animation: impact star, focus lines,
/// sparkles, the "ツン!" word, speed lines and a shake. Shapes are black with a
/// white outline (or the reverse) so they read on any background. Every effect
/// removes its layers when its animation ends. Coordinates are y-up.
/// Main thread only, like the rest of the overlay (the word-path cache is unsynchronised).
enum TapEffects {
    static let ink = CGColor(srgbRed: 0x11 / 255, green: 0x11 / 255, blue: 0x11 / 255, alpha: 1)
    static let paper = CGColor(gray: 1, alpha: 1)

    /// Once this many effect layers are live on an overlay, new speed lines are skipped.
    /// Taps always play; they're bounded by how fast anyone can click.
    static let layerBudget = 60
    /// Layers one speed line adds: its container plus a white and a black stroke.
    static let speedLineLayers = 3

    // MARK: Effects

    static func impactStar(in host: CALayer, at point: CGPoint, radius r: CGFloat) {
        let container = effectLayer(at: point)
        container.addSublayer(shape(starPath(radius: r, jitter: 0.35), fill: paper, stroke: ink, width: 3, join: .miter))
        container.addSublayer(shape(starPath(radius: r * 0.62, jitter: 0.25), fill: nil, stroke: ink, width: 1.5, join: .miter))

        let scale = keyframes("transform.scale") { p in
            p < 0.25 ? 0.3 + 0.9 * easeOut(p / 0.25) : 1.2 - 0.15 * (p - 0.25)
        }
        let fade = keyframes("opacity") { p in p < 0.6 ? 1 : 1 - (p - 0.6) / 0.4 }
        run(container, in: host, group([scale, fade], duration: 0.3))
    }

    static func focusLines(in host: CALayer, at point: CGPoint, radius r: CGFloat, count: Int) {
        let lines = (0..<count).map { i -> (angle: CGFloat, length: CGFloat, width: CGFloat) in
            (CGFloat(i) / CGFloat(count) * 2 * .pi + .random(in: -0.12...0.12),
             .random(in: (r * 0.9)...(r * 1.7)),
             .random(in: 2.5...5.5))
        }
        let container = effectLayer(at: point)
        let under = shape(wedges(lines, radius: r, progress: 0), fill: paper, stroke: paper, width: 2.8, join: .round)
        let over = shape(wedges(lines, radius: r, progress: 0), fill: ink, stroke: nil, width: 0, join: .round)
        container.addSublayer(under)
        container.addSublayer(over)

        let duration = 0.34
        let morph = keyframes("path") { p in wedges(lines, radius: r, progress: p) }
        morph.duration = duration
        under.add(morph, forKey: "morph")
        over.add(morph, forKey: "morph")
        let fade = keyframes("opacity") { p in p < 0.5 ? 1 : 1 - (p - 0.5) / 0.5 }
        run(container, in: host, group([fade], duration: duration))
    }

    static func sparkle(in host: CALayer, at point: CGPoint, radius r: CGFloat) {
        let angle = CGFloat.random(in: -.pi ... .pi)
        let distance = CGFloat.random(in: (r * 1.3)...(r * 2.1))
        let spin = CGFloat.random(in: -60...60) * .pi / 180
        let delay = Double.random(in: 0...0.25)
        let duration = 0.52 * (1 - delay)

        let container = effectLayer(at: point)
        container.addSublayer(shape(sparklePath(size: .random(in: 5...9)), fill: paper, stroke: ink, width: 1.6, join: .round))

        let move = keyframes("position") { q in
            let d = distance * (0.7 + 0.5 * easeOut(q))
            return NSValue(point: CGPoint(x: point.x + cos(angle) * d, y: point.y + sin(angle) * d))
        }
        let rotate = keyframes("transform.rotation.z") { q in spin * q }
        let scale = keyframes("transform.scale") { q in
            q < 0.35 ? easeOut(q / 0.35) * 1.15 : max(0, 1.15 * (1 - (q - 0.35) / 0.65))
        }
        let visible = keyframes("opacity") { _ in 1 }
        let all = group([move, rotate, scale, visible], duration: duration)
        all.beginTime = CACurrentMediaTime() + 0.52 * delay
        all.fillMode = .backwards
        run(container, in: host, all)
    }

    /// The "ツン!" sound word, popping out above and to the right of the tap.
    static func word(in host: CALayer, at point: CGPoint, scale f: CGFloat) {
        let origin = CGPoint(x: point.x + 36 * f, y: point.y + 38 * f)
        let container = effectLayer(at: origin)
        let tilt = CALayer()
        tilt.setAffineTransform(CGAffineTransform(rotationAngle: 12 * .pi / 180))
        let pop = CALayer()
        let path = wordPath(size: 24 * f)
        pop.addSublayer(shape(path, fill: ink, stroke: ink, width: 5, join: .round))
        pop.addSublayer(shape(path, fill: paper, stroke: nil, width: 0, join: .round))
        tilt.addSublayer(pop)
        container.addSublayer(tilt)

        let duration = 0.7
        let scale = keyframes("transform.scale") { p in
            p < 0.2 ? easeOut(p / 0.2) * 1.25 : p < 0.35 ? 1.25 - (p - 0.2) / 0.15 * 0.25 : 1
        }
        scale.duration = duration
        pop.add(scale, forKey: "pop")
        let rise = keyframes("position") { p in
            NSValue(point: CGPoint(x: origin.x, y: origin.y + (p > 0.6 ? (p - 0.6) * 20 : 0)))
        }
        let fade = keyframes("opacity") { p in p < 0.7 ? 1 : 1 - (p - 0.7) / 0.3 }
        run(container, in: host, group([rise, fade], duration: duration))
    }

    /// One short motion line behind the hand, along `direction` (a unit vector of travel).
    static func speedLine(in host: CALayer, at point: CGPoint, direction u: CGVector, scale: CGFloat) {
        let offset = CGFloat.random(in: -14...14) * scale
        let back = CGFloat.random(in: 18...34) * scale
        let length = CGFloat.random(in: 14...30) * scale
        let start = CGPoint(x: point.x - u.dx * back - u.dy * offset, y: point.y - u.dy * back + u.dx * offset)
        let line = CGMutablePath()
        line.move(to: start)
        line.addLine(to: CGPoint(x: start.x - u.dx * length, y: start.y - u.dy * length))

        let container = effectLayer(at: .zero)
        for (color, width) in [(paper, 4.2), (ink, 2.2)] as [(CGColor, CGFloat)] {
            let stroke = shape(line, fill: nil, stroke: color, width: width, join: .round)
            stroke.lineCap = .round
            container.addSublayer(stroke)
        }
        let fade = keyframes("opacity") { p in 1 - p }
        run(container, in: host, group([fade], duration: 0.2))
    }

    /// Jitters `layer` by up to `amplitude` points, decaying to rest over 0.16 s.
    static func shake(_ layer: CALayer, amplitude a: CGFloat) {
        let steps = 8
        let anim = CAKeyframeAnimation(keyPath: "transform.translation")
        anim.values = (0...steps).map { i -> NSValue in
            let k = a * (1 - CGFloat(i) / CGFloat(steps))
            return NSValue(size: CGSize(width: .random(in: -k...k), height: .random(in: -k...k)))
        }
        anim.duration = 0.16
        anim.isAdditive = true
        layer.add(anim, forKey: "shake")
    }

    /// All layers below `hosts`, counted recursively.
    static func liveLayerCount(_ hosts: [CALayer]) -> Int {
        hosts.reduce(0) { total, host in
            let children = host.sublayers ?? []
            return total + children.count + liveLayerCount(children)
        }
    }

    // MARK: Shapes

    /// An n-pointed star centred on the origin; outer points are shortened by up to `jitter`.
    static func starPath(radius r: CGFloat, points n: Int = 11, jitter: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<(n * 2) {
            let a = CGFloat(i) / CGFloat(n * 2) * 2 * .pi + .pi / 2
            let radius = i % 2 == 0 ? r * (1 - jitter * .random(in: 0...1)) : r * 0.52
            let p = CGPoint(x: cos(a) * radius, y: sin(a) * radius)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    /// A four-pointed twinkle with curved sides, `size` wide and 1.6× as tall.
    static func sparklePath(size s: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let o = CGPoint.zero
        path.move(to: CGPoint(x: 0, y: s * 1.6))
        path.addQuadCurve(to: CGPoint(x: s, y: 0), control: o)
        path.addQuadCurve(to: CGPoint(x: 0, y: -s * 1.6), control: o)
        path.addQuadCurve(to: CGPoint(x: -s, y: 0), control: o)
        path.addQuadCurve(to: CGPoint(x: 0, y: s * 1.6), control: o)
        path.closeSubpath()
        return path
    }

    /// Tapered wedges radiating from the origin; `progress` 0...1 pushes them out and thins them.
    static func wedges(_ lines: [(angle: CGFloat, length: CGFloat, width: CGFloat)], radius r: CGFloat, progress p: CGFloat) -> CGPath {
        let e = easeOut(p)
        let inner = r * 1.05 + e * r * 0.9
        let path = CGMutablePath()
        for line in lines {
            let outer = inner + line.length * (1 - 0.5 * e)
            let c = cos(line.angle), s = sin(line.angle)
            let w = line.width * (1 - 0.6 * e)
            path.move(to: CGPoint(x: c * inner, y: s * inner))
            path.addLine(to: CGPoint(x: c * outer - s * w, y: s * outer + c * w))
            path.addLine(to: CGPoint(x: c * outer + s * w, y: s * outer - c * w))
            path.closeSubpath()
        }
        return path
    }

    private static var wordCache: [CGFloat: CGPath] = [:]

    /// "ツン!" as glyph outlines, horizontally centred on the origin with the baseline at y = 0.
    /// Uses Hiragino Sans W8 when present; otherwise the system font's cascade supplies the katakana.
    static func wordPath(size: CGFloat) -> CGPath {
        if let cached = wordCache[size] { return cached }
        let preferred = CTFontCreateWithName("HiraginoSans-W8" as CFString, size, nil)
        let font: CTFont = (CTFontCopyPostScriptName(preferred) as String) == "HiraginoSans-W8"
            ? preferred
            : NSFont.systemFont(ofSize: size, weight: .black) as CTFont
        let text = NSAttributedString(string: "ツン!", attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(text)

        let glyphs = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName], CFGetTypeID(value as CFTypeRef) == CTFontGetTypeID() else { continue }
            let runFont = value as! CTFont
            let count = CTRunGetGlyphCount(run)
            var ids = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &ids)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for (glyph, position) in zip(ids, positions) {
                guard let outline = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
                glyphs.addPath(outline, transform: CGAffineTransform(translationX: position.x, y: position.y))
            }
        }
        let bounds = glyphs.boundingBoxOfPath
        let centred = CGMutablePath()
        centred.addPath(glyphs, transform: CGAffineTransform(translationX: bounds.isNull ? 0 : -bounds.midX, y: 0))
        wordCache[size] = centred
        return centred
    }

    // MARK: Plumbing

    static func easeOut(_ p: CGFloat) -> CGFloat { 1 - pow(1 - p, 3) }

    /// A zero-size container positioned at `point`, invisible once its animation ends.
    private static func effectLayer(at point: CGPoint) -> CALayer {
        let layer = CALayer()
        layer.position = point
        layer.opacity = 0
        return layer
    }

    private static func shape(_ path: CGPath, fill: CGColor?, stroke: CGColor?, width: CGFloat,
                              join: CAShapeLayerLineJoin) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.path = path
        layer.fillColor = fill
        layer.strokeColor = stroke
        layer.lineWidth = width
        layer.lineJoin = join
        return layer
    }

    /// A linear key-frame animation sampled from `value(progress)` at 13 evenly spaced points.
    private static func keyframes(_ keyPath: String, _ value: (CGFloat) -> Any) -> CAKeyframeAnimation {
        let samples = 12
        let anim = CAKeyframeAnimation(keyPath: keyPath)
        let times = (0...samples).map { CGFloat($0) / CGFloat(samples) }
        anim.values = times.map(value)
        anim.keyTimes = times.map { NSNumber(value: Double($0)) }
        return anim
    }

    private static func group(_ animations: [CAAnimation], duration: CFTimeInterval) -> CAAnimationGroup {
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        return group
    }

    /// Adds `layer` to `host`, plays `animation`, then removes the layer.
    private static func run(_ layer: CALayer, in host: CALayer, _ animation: CAAnimation) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { layer.removeFromSuperlayer() }
        host.addSublayer(layer)
        layer.add(animation, forKey: "effect")
        CATransaction.commit()
    }
}
