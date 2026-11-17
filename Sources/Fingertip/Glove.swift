import CoreGraphics

/// The cartoon gloves the hand can wear. Art lives in `assets/gloves/` and is
/// embedded by `scripts/embed-gloves.sh`; the metrics below are measured in the
/// same SVG units (y grows downward, angles clockwise from +y).
enum Glove: String, CaseIterable {
    case vintage
    case sketch

    static let `default` = Glove.vintage

    var displayName: String {
        switch self {
        case .vintage: return "Vintage"
        case .sketch: return "Sketch"
        }
    }

    struct Art {
        /// Colour layers in paint order, in SVG user space.
        let layers: [SVGPath.Layer]
        /// Union of the layer bounds.
        let bounds: CGRect
        /// The pointing fingertip: the click hotspot.
        let tip: CGPoint
        /// Where the arm leaves the cuff, and which way it runs.
        let armOrigin: CGPoint
        let armAngle: CGFloat   // radians
        let armWidth: CGFloat

        /// Maps arm space (x across the arm, y along it, away from the cuff) into glove space.
        var armTransform: CGAffineTransform {
            CGAffineTransform(translationX: armOrigin.x, y: armOrigin.y).rotated(by: armAngle)
        }
    }

    private struct Metrics {
        let tip: CGPoint
        let armOrigin: CGPoint
        let armDegrees: CGFloat
        let armWidth: CGFloat
    }

    private var source: String {
        switch self {
        case .vintage: return GloveArt.vintage
        case .sketch: return GloveArt.sketch
        }
    }

    private var metrics: Metrics {
        switch self {
        case .vintage:
            return Metrics(tip: CGPoint(x: 108, y: 76), armOrigin: CGPoint(x: 800, y: 815), armDegrees: -38, armWidth: 230)
        case .sketch:
            return Metrics(tip: CGPoint(x: 228, y: 202), armOrigin: CGPoint(x: 740, y: 751), armDegrees: -40, armWidth: 160)
        }
    }

    /// Main thread only, like the rest of the overlay.
    private static var cache: [Glove: Art?] = [:]

    /// Parsed art, cached after first use. Nil only if the embedded SVG is malformed.
    var art: Art? {
        if let cached = Glove.cache[self] { return cached }
        let art = SVGPath.parse(source).map { doc -> Art in
            let m = metrics
            let bounds = doc.layers.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) }
            return Art(layers: doc.layers, bounds: bounds, tip: m.tip, armOrigin: m.armOrigin,
                       armAngle: m.armDegrees * .pi / 180, armWidth: m.armWidth)
        }
        Glove.cache[self] = art
        return art
    }
}
