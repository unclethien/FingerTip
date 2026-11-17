import AppKit

/// A pre-rendered hand bitmap plus the fingertip hotspot, expressed as a
/// CALayer anchor point (unit coordinates, bottom-left origin).
struct HandSprite {
    let image: CGImage
    let size: CGSize      // points
    let anchor: CGPoint   // unit coords, fingertip
    let scale: CGFloat
}

enum HandRenderer {
    /// Space left around the art for the drop shadow, in points.
    private static let pad: CGFloat = 6
    /// Visible arm length relative to the glove's height.
    private static let armLengthRatio: CGFloat = 1.5

    /// Renders the glove (and optionally the fading arm behind it) so the
    /// sprite's anchor sits exactly on the fingertip. Falls back to the SF
    /// Symbol hand if the glove art can't be parsed.
    static func make(glove: Glove, showArm: Bool, height: CGFloat, scale: CGFloat) -> HandSprite {
        guard let art = glove.art else {
            return legacySymbolSprite(pointSize: height * 0.75, scale: scale)
        }

        let k = height / art.bounds.height          // points per glove unit
        let armLength = art.bounds.height * armLengthRatio
        let rim = art.armWidth * 0.07
        let armRect = CGRect(x: -art.armWidth / 2 - rim, y: -20, width: art.armWidth + rim * 2, height: armLength)
        let content = showArm ? art.bounds.union(armRect.applying(art.armTransform)) : art.bounds

        let canvas = CGSize(width: ceil(content.width * k + pad * 2), height: ceil(content.height * k + pad * 2))
        let w = Int(canvas.width * scale), h = Int(canvas.height * scale)
        let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        // Glove space is y-down (SVG); flip once here so everything below uses it directly.
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: 0, y: canvas.height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: pad, y: pad)
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: -content.minX, y: -content.minY)

        // Shadow offsets ignore the CTM, so (1, -2) is right and down on screen.
        ctx.setShadow(offset: CGSize(width: 1, height: -2), blur: 4,
                      color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        if showArm {
            drawArm(in: ctx, art: art, length: armLength, rim: rim)
        }
        for layer in art.layers {
            ctx.addPath(layer.path)
            ctx.setFillColor(layer.fill)
            ctx.fillPath(using: .winding)
        }
        ctx.endTransparencyLayer()

        let tip = CGPoint(x: (art.tip.x - content.minX) * k + pad, y: (art.tip.y - content.minY) * k + pad)
        let anchor = CGPoint(x: tip.x / canvas.width, y: 1 - tip.y / canvas.height)
        return HandSprite(image: ctx.makeImage()!, size: canvas, anchor: anchor, scale: scale)
    }

    /// A black arm with a thin white rim, leaving the cuff and fading out in alpha.
    private static func drawArm(in ctx: CGContext, art: Glove.Art, length: CGFloat, rim: CGFloat) {
        let w = art.armWidth
        ctx.saveGState()
        ctx.concatenate(art.armTransform)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(CGRect(x: -w / 2 - rim, y: -20, width: w + rim * 2, height: length))
        ctx.setFillColor(CGColor(srgbRed: 0x11 / 255, green: 0x11 / 255, blue: 0x11 / 255, alpha: 1))
        ctx.fill(CGRect(x: -w / 2, y: -20, width: w, height: length))

        // Keep what's drawn, scaled by the gradient's alpha: opaque, then fading to nothing.
        let fade = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray,
            locations: [0, 0.3, 1]
        )!
        ctx.setBlendMode(.destinationIn)
        ctx.drawLinearGradient(fade, start: CGPoint(x: 0, y: length * 0.04), end: CGPoint(x: 0, y: length * 0.85),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    // MARK: SF Symbol fallback

    /// The original hand: an SF Symbol with a dark outline, used only if the glove art fails to parse.
    static func legacySymbolSprite(pointSize: CGFloat, scale: CGFloat) -> HandSprite {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        let base = NSImage(systemSymbolName: "hand.point.up.left.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(config) ?? NSImage(size: NSSize(width: pointSize, height: pointSize))

        let symbolSize = base.size
        let outline = max(1.5, pointSize / 16)
        let pad = outline + 6
        let canvas = CGSize(width: ceil(symbolSize.width + pad * 2), height: ceil(symbolSize.height + pad * 2))
        let w = Int(canvas.width * scale), h = Int(canvas.height * scale)

        let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.scaleBy(x: scale, y: scale)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let dark = tinted(base, NSColor(white: 0.08, alpha: 1))
        let light = tinted(base, .white)
        let rect = CGRect(x: pad, y: pad, width: symbolSize.width, height: symbolSize.height)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 1, height: -2), blur: 4,
                      color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        for k in 0..<16 {
            let a = CGFloat(k) / 16 * 2 * .pi
            dark.draw(in: rect.offsetBy(dx: cos(a) * outline, dy: sin(a) * outline))
        }
        light.draw(in: rect)
        ctx.endTransparencyLayer()
        ctx.restoreGState()

        NSGraphicsContext.restoreGraphicsState()

        let anchor = fingertip(in: ctx, width: w, height: h, inset: outline * scale)
        return HandSprite(image: ctx.makeImage()!, size: canvas, anchor: anchor, scale: scale)
    }

    private static func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
        NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    /// The pointing finger is the topmost opaque region of the bitmap.
    /// Bitmap memory row 0 is the top of the image.
    private static func fingertip(in ctx: CGContext, width w: Int, height h: Int, inset: CGFloat) -> CGPoint {
        guard let data = ctx.data?.bindMemory(to: UInt8.self, capacity: w * h * 4) else {
            return CGPoint(x: 0.3, y: 0.95)
        }
        for y in 0..<h {
            var sum = 0, count = 0
            for x in 0..<w where data[(y * w + x) * 4 + 3] > 160 {
                sum += x; count += 1
            }
            if count > 0 {
                let tipX = CGFloat(sum) / CGFloat(count)
                let tipY = CGFloat(y) + inset
                return CGPoint(x: tipX / CGFloat(w), y: 1 - tipY / CGFloat(h))
            }
        }
        return CGPoint(x: 0.3, y: 0.95)
    }
}
