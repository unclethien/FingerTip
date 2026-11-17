import AppKit
import QuartzCore
import Testing
@testable import Fingertip

@MainActor
struct TapEffectsTests {
    @Test func starHasTwentyTwoVertices() {
        var vertices = 0
        TapEffects.starPath(radius: 20, jitter: 0.35).applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint, .addLineToPoint: vertices += 1
            default: break
            }
        }
        #expect(vertices == 22)
    }

    @Test func starStaysWithinItsRadius() {
        let box = TapEffects.starPath(radius: 20, jitter: 0.35).boundingBoxOfPath
        #expect(box.maxX <= 20.001 && box.minX >= -20.001 && box.maxY <= 20.001 && box.minY >= -20.001)
        // The top point is never jittered below the inner radius.
        #expect(box.maxY >= 20 * 0.65 - 0.001)
    }

    @Test func wordHasGlyphsAndIsCentred() {
        let box = TapEffects.wordPath(size: 24).boundingBoxOfPath
        #expect(!box.isNull && box.width > 20 && box.height > 10)
        #expect(abs(box.midX) < 0.5)
    }

    @Test func sparkleIsTallerThanWide() {
        let box = TapEffects.sparklePath(size: 6).boundingBoxOfPath
        #expect(box.height > box.width)
    }

    @Test func focusLinesThinAsTheyFly() {
        let lines: [(angle: CGFloat, length: CGFloat, width: CGFloat)] = [(0, 20, 4)]
        let start = TapEffects.wedges(lines, radius: 10, progress: 0).boundingBoxOfPath
        let end = TapEffects.wedges(lines, radius: 10, progress: 1).boundingBoxOfPath
        #expect(end.minX > start.minX)        // pushed outward
        #expect(end.height < start.height)    // thinner
    }

    @Test @MainActor func eachEffectAddsOneLayer() {
        let host = CALayer()
        TapEffects.impactStar(in: host, at: .zero, radius: 20)
        #expect(host.sublayers?.count == 1)
        TapEffects.focusLines(in: host, at: .zero, radius: 20, count: 8)
        #expect(host.sublayers?.count == 2)
        TapEffects.sparkle(in: host, at: .zero, radius: 20)
        #expect(host.sublayers?.count == 3)
        TapEffects.word(in: host, at: .zero, scale: 1)
        #expect(host.sublayers?.count == 4)
        TapEffects.speedLine(in: host, at: .zero, direction: CGVector(dx: 1, dy: 0), scale: 1)
        #expect(host.sublayers?.count == 5)
    }

    @Test func layerCountIncludesNestedLayers() {
        let host = CALayer()
        TapEffects.speedLine(in: host, at: .zero, direction: CGVector(dx: 1, dy: 0), scale: 1)
        #expect(TapEffects.liveLayerCount([host]) == TapEffects.speedLineLayers)
    }

    @Test(arguments: 1...5)
    func onlyBoldAndWildShowTheWord(level: Int) {
        let style = TapStyle.forLevel(level)
        #expect((style.wordScale > 0) == (level >= 4))
        #expect((style.shake > 0) == (level == 5))
    }
}
