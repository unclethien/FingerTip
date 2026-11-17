import CoreGraphics
import Testing
@testable import Fingertip

@MainActor
struct GloveTests {
    @Test func vintageIsTheDefaultAndNamesAreDistinct() {
        #expect(Glove.default == .vintage)
        #expect(Glove.vintage.displayName == "Vintage")
        #expect(Glove.sketch.displayName == "Sketch")
        #expect(Set(Glove.allCases.map(\.displayName)).count == Glove.allCases.count)
    }

    @Test func rawValuesRoundTripAndUnknownValuesAreNil() {
        for glove in Glove.allCases {
            #expect(Glove(rawValue: glove.rawValue) == glove)
        }
        #expect(Glove(rawValue: "chrome") == nil)
    }

    @Test(arguments: Glove.allCases)
    func metricsSitInsideTheArt(glove: Glove) throws {
        let art = try #require(glove.art)
        #expect(art.bounds.contains(art.tip))
        #expect(art.bounds.contains(art.armOrigin))
    }

    /// The arm must leave the cuff pointing away from the fingertip, otherwise the hand would be drawn backwards.
    @Test(arguments: Glove.allCases)
    func armRunsAwayFromTheFingertip(glove: Glove) throws {
        let art = try #require(glove.art)
        let origin = CGPoint.zero.applying(art.armTransform)
        #expect(abs(origin.x - art.armOrigin.x) < 1e-6 && abs(origin.y - art.armOrigin.y) < 1e-6)

        let along = CGPoint(x: 0, y: 1).applying(art.armTransform)
        let armDir = normalised(CGVector(dx: along.x - origin.x, dy: along.y - origin.y))
        let awayFromTip = normalised(CGVector(dx: art.armOrigin.x - art.tip.x, dy: art.armOrigin.y - art.tip.y))
        let dot = armDir.dx * awayFromTip.dx + armDir.dy * awayFromTip.dy
        #expect(dot > 0.9)
    }

    /// The palette is black, white and two greys only. Every fill must have equal R, G and B.
    @Test(arguments: Glove.allCases)
    func gloveFillsAreGreyscale(glove: Glove) throws {
        let art = try #require(glove.art)
        for layer in art.layers {
            let c = layer.fill.components ?? []
            #expect(c.count == 2 || (c.count >= 3 && c[0] == c[1] && c[1] == c[2]))
        }
    }

    private func normalised(_ v: CGVector) -> CGVector {
        let length = (v.dx * v.dx + v.dy * v.dy).squareRoot()
        return CGVector(dx: v.dx / length, dy: v.dy / length)
    }
}
