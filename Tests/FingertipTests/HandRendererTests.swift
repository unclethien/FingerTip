import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import Fingertip

@MainActor
struct HandRendererTests {
    nonisolated static let cases: [(Glove, Bool, Int)] = Glove.allCases.flatMap { glove in
        [false, true].flatMap { arm in (1...5).map { (glove, arm, $0) } }
    }

    @Test(arguments: cases)
    func anchorLandsOnTheFingertip(glove: Glove, showArm: Bool, level: Int) throws {
        let style = TapStyle.forLevel(level)
        let sprite = HandRenderer.make(glove: glove, showArm: showArm, height: style.gloveHeight, scale: 2)
        #expect(sprite.size.width > 0 && sprite.size.height > 0)
        #expect((0...1).contains(sprite.anchor.x) && (0...1).contains(sprite.anchor.y))
        #expect(sprite.image.width == Int(sprite.size.width * 2) && sprite.image.height == Int(sprite.size.height * 2))

        let alpha = try alphaPlane(sprite.image)
        let w = sprite.image.width, h = sprite.image.height
        let ax = Int(sprite.anchor.x * CGFloat(w)), ay = Int((1 - sprite.anchor.y) * CGFloat(h))
        var opaqueNearby = false
        for dy in -4...4 {
            for dx in -4...4 {
                let x = ax + dx, y = ay + dy
                if x >= 0, y >= 0, x < w, y < h, alpha[y * w + x] > 128 { opaqueNearby = true }
            }
        }
        #expect(opaqueNearby, "no opaque pixel within 2 pt of the hotspot")
        try dumpIfRequested(sprite, name: "\(glove.rawValue)-arm\(showArm)-level\(level)")
    }

    @Test(arguments: Glove.allCases)
    func armGrowsTheCanvas(glove: Glove) {
        let bare = HandRenderer.make(glove: glove, showArm: false, height: 44, scale: 1)
        let armed = HandRenderer.make(glove: glove, showArm: true, height: 44, scale: 1)
        #expect(armed.size.width > bare.size.width)
        #expect(armed.size.height > bare.size.height)
    }

    @Test func gloveHeightTracksTheLevel() {
        let small = HandRenderer.make(glove: .vintage, showArm: false, height: TapStyle.forLevel(1).gloveHeight, scale: 1)
        let large = HandRenderer.make(glove: .vintage, showArm: false, height: TapStyle.forLevel(5).gloveHeight, scale: 1)
        #expect(large.size.height > small.size.height)
    }

    /// With the arm off, the hotspot is the tip mapped from glove units to points, with y flipped to the
    /// sprite's bottom-left origin. This pins the coordinate flip and the scale, not just "some opaque pixel".
    @Test(arguments: Glove.allCases)
    func gloveOnlyAnchorMatchesTheTipMetrics(glove: Glove) throws {
        let art = try #require(glove.art)
        let height: CGFloat = 44
        let pad: CGFloat = 6   // HandRenderer's drop-shadow padding, in points
        let sprite = HandRenderer.make(glove: glove, showArm: false, height: height, scale: 2)
        let k = height / art.bounds.height
        let tipX = pad + (art.tip.x - art.bounds.minX) * k          // top-down, points
        let tipY = pad + (art.tip.y - art.bounds.minY) * k          // top-down, points
        #expect(abs(sprite.anchor.x * sprite.size.width - tipX) < 0.01)
        #expect(abs((1 - sprite.anchor.y) * sprite.size.height - tipY) < 0.01)
    }

    /// The SF Symbol fallback is used only when glove art fails to parse, so test it directly.
    @Test @MainActor func legacySymbolFallbackStillProducesASprite() {
        let sprite = HandRenderer.legacySymbolSprite(pointSize: 44, scale: 2)
        #expect(sprite.size.width > 0 && sprite.size.height > 0)
        #expect((0...1).contains(sprite.anchor.x) && (0...1).contains(sprite.anchor.y))
        #expect(sprite.anchor.y > 0.5, "the pointing finger is in the top half of the symbol")
        #expect(sprite.image.width == Int(sprite.size.width * 2))
    }

    // MARK: Helpers

    /// Alpha channel, row 0 at the top.
    private func alphaPlane(_ image: CGImage) throws -> [UInt8] {
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h)
        let ctx = try #require(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return data
    }

    /// Set FINGERTIP_DUMP_DIR to write each sprite as a PNG with the hotspot marked, for eyeballing.
    private func dumpIfRequested(_ sprite: HandSprite, name: String) throws {
        guard let dir = ProcessInfo.processInfo.environment["FINGERTIP_DUMP_DIR"] else { return }
        let rep = NSBitmapImageRep(cgImage: sprite.image)
        let marked = NSImage(size: NSSize(width: rep.pixelsWide, height: rep.pixelsHigh), flipped: false) { rect in
            NSColor(white: 0.55, alpha: 1).setFill(); rect.fill()
            rep.draw(in: rect)
            NSColor.red.setFill()
            let p = CGPoint(x: sprite.anchor.x * rect.width, y: sprite.anchor.y * rect.height)
            NSBezierPath(ovalIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)).fill()
            return true
        }
        let tiff = try #require(marked.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}
