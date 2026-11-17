import CoreGraphics
import Foundation

/// Minimal reader for the potrace-style SVGs in `assets/gloves/`: one viewBox,
/// `<g transform="translate(..) scale(..)" fill="#rrggbb">` colour layers, and
/// `<path d>` children using only M/L/C/Z (absolute or relative). Anything else
/// is rejected; this is deliberately not a general SVG parser.
///
/// Paths come out in SVG user space (y grows downward). Potrace encodes holes
/// as reverse-wound subpaths, so fill them with the non-zero winding rule.
enum SVGPath {
    struct Layer {
        let fill: CGColor
        let path: CGPath
    }

    struct Document {
        let viewBox: CGRect
        let layers: [Layer]
    }

    static func parse(_ svg: String) -> Document? {
        guard let viewBoxText = firstCapture(#"<svg\b[^>]*\bviewBox="([^"]+)""#, in: svg) else { return nil }
        let vb = numbers(in: viewBoxText)
        guard vb.count == 4, vb[2] > 0, vb[3] > 0 else { return nil }

        var layers: [Layer] = []
        for group in captures(#"<g\b([^>]*)>(.*?)</g>"#, in: svg) {
            let attributes = group[0], body = group[1]
            guard let hex = firstCapture(##"\bfill="#([0-9a-fA-F]{6})""##, in: attributes),
                  let fill = color(hex: hex) else { return nil }
            guard let transform = groupTransform(attributes) else { return nil }

            let combined = CGMutablePath()
            for match in captures(#"<path\b[^>]*\bd="([^"]*)""#, in: body) {
                guard let path = path(fromData: match[0], transform: transform) else { return nil }
                combined.addPath(path)
            }
            guard !combined.isEmpty else { return nil }
            layers.append(Layer(fill: fill, path: combined))
        }
        guard !layers.isEmpty else { return nil }
        return Document(viewBox: CGRect(x: vb[0], y: vb[1], width: vb[2], height: vb[3]), layers: layers)
    }

    /// Builds a path from SVG path data using M/m, L/l, C/c and Z/z, including
    /// implicit command repetition (extra coordinates repeat the last command,
    /// and extra pairs after a moveto become linetos).
    static func path(fromData data: String, transform: CGAffineTransform = .identity) -> CGPath? {
        let path = CGMutablePath()
        var current = CGPoint.zero, start = CGPoint.zero
        var command: Character?
        var args: [CGFloat] = []

        func point(_ p: CGPoint) -> CGPoint { p.applying(transform) }

        // Consumes complete argument groups for `command`; returns false on bad input.
        func flush() -> Bool {
            guard let cmd = command else { return args.isEmpty }
            let relative = cmd.isLowercase
            switch cmd {
            case "M", "m", "L", "l":
                guard !args.isEmpty, args.count % 2 == 0 else { return false }
                var i = 0
                var isMove = cmd == "M" || cmd == "m"
                while i < args.count {
                    var p = CGPoint(x: args[i], y: args[i + 1])
                    if relative { p.x += current.x; p.y += current.y }
                    if isMove {
                        path.move(to: point(p))
                        start = p
                        isMove = false
                    } else {
                        guard !path.isEmpty else { return false }
                        path.addLine(to: point(p))
                    }
                    current = p
                    i += 2
                }
            case "C", "c":
                guard !args.isEmpty, args.count % 6 == 0, !path.isEmpty else { return false }
                var i = 0
                while i < args.count {
                    let o = relative ? current : .zero
                    let c1 = CGPoint(x: o.x + args[i], y: o.y + args[i + 1])
                    let c2 = CGPoint(x: o.x + args[i + 2], y: o.y + args[i + 3])
                    let end = CGPoint(x: o.x + args[i + 4], y: o.y + args[i + 5])
                    path.addCurve(to: point(end), control1: point(c1), control2: point(c2))
                    current = end
                    i += 6
                }
            case "Z", "z":
                guard args.isEmpty, !path.isEmpty else { return false }
                path.closeSubpath()
                current = start
            default:
                return false
            }
            args.removeAll(keepingCapacity: true)
            return true
        }

        let scalars = Array(data.unicodeScalars)
        var i = 0
        while i < scalars.count {
            let c = scalars[i]
            if CharacterSet.letters.contains(c) {
                guard flush() else { return nil }
                command = Character(c)
                i += 1
            } else if c == "-" || c == "+" || c == "." || CharacterSet.decimalDigits.contains(c) {
                var j = i + 1
                var seenDot = c == ".", seenExp = false
                while j < scalars.count {
                    let d = scalars[j]
                    if CharacterSet.decimalDigits.contains(d) {
                        j += 1
                    } else if d == ".", !seenDot, !seenExp {
                        seenDot = true; j += 1
                    } else if (d == "e" || d == "E"), !seenExp {
                        seenExp = true; j += 1
                        if j < scalars.count, scalars[j] == "-" || scalars[j] == "+" { j += 1 }
                    } else {
                        break
                    }
                }
                guard command != nil, let value = Double(String(String.UnicodeScalarView(scalars[i..<j]))) else { return nil }
                args.append(CGFloat(value))
                i = j
            } else if c == " " || c == "," || c == "\n" || c == "\t" || c == "\r" {
                i += 1
            } else {
                return nil
            }
        }
        guard flush(), !path.isEmpty else { return nil }
        return path
    }

    // MARK: Helpers

    /// The group's `translate(..) scale(..)` transform; nil if it uses anything else.
    private static func groupTransform(_ attributes: String) -> CGAffineTransform? {
        guard let text = firstCapture(#"\btransform="([^"]*)""#, in: attributes) else { return .identity }
        let leftover = text.replacingOccurrences(of: #"(translate|scale)\([^)]*\)"#, with: "", options: .regularExpression)
        guard leftover.allSatisfy({ $0 == " " || $0 == "," }) else { return nil }
        var t = CGAffineTransform.identity
        if let translate = firstCapture(#"translate\(([^)]*)\)"#, in: text) {
            let n = numbers(in: translate)
            t = t.translatedBy(x: n.first ?? 0, y: n.count > 1 ? n[1] : 0)
        }
        if let scale = firstCapture(#"scale\(([^)]*)\)"#, in: text) {
            let n = numbers(in: scale)
            let sx = n.first ?? 1
            t = t.scaledBy(x: sx, y: n.count > 1 ? n[1] : sx)
        }
        return t
    }

    private static func color(hex: String) -> CGColor? {
        guard let value = UInt32(hex, radix: 16) else { return nil }
        let r = CGFloat((value >> 16) & 0xff) / 255
        let g = CGFloat((value >> 8) & 0xff) / 255
        let b = CGFloat(value & 0xff) / 255
        return CGColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    private static func numbers(in text: String) -> [CGFloat] {
        text.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0).map { CGFloat($0) } }
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        captures(pattern, in: text).first?.first
    }

    /// All matches of `pattern`, each as its capture groups.
    private static func captures(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            (1..<match.numberOfRanges).map { i in
                let r = match.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
        }
    }
}
