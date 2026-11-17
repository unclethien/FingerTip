import AppKit
import QuartzCore
import Testing
@testable import Fingertip

@MainActor
struct TapEffectsMotionTests {
    @Test @MainActor func shakeEnvelopeDecaysWithinAmplitudeAndEndsAtRest() throws {
        let layer = CALayer()
        TapEffects.shake(layer, amplitude: 4)
        let anim = try #require(layer.animation(forKey: "shake") as? CAKeyframeAnimation)
        let values = try #require(anim.values as? [NSValue])

        #expect(anim.keyPath == "transform.translation")
        #expect(anim.isAdditive)
        #expect(anim.duration == 0.16)
        #expect(values.count == 9)
        for (i, value) in values.enumerated() {
            let size = value.sizeValue
            let bound = 4 * (1 - CGFloat(i) / 8)
            #expect(abs(size.width) <= bound + 1e-6 && abs(size.height) <= bound + 1e-6, "frame \(i)")
        }
        #expect(values.last?.sizeValue == .zero)
    }

    /// A speed line sits behind the hand: along a rightward move it must lie to the left of the tip.
    @Test @MainActor func speedLineTrailsTheDirectionOfTravel() throws {
        let host = CALayer()
        let tip = CGPoint(x: 100, y: 100)
        for _ in 0..<40 {
            TapEffects.speedLine(in: host, at: tip, direction: CGVector(dx: 1, dy: 0), scale: 1)
        }
        let containers = host.sublayers ?? []
        #expect(containers.count == 40)
        for container in containers {
            let strokes = (container.sublayers ?? []).compactMap { $0 as? CAShapeLayer }
            #expect(strokes.map(\.lineWidth) == [4.2, 2.2], "white under-stroke, then black")
            for stroke in strokes {
                let box = try #require(stroke.path).boundingBoxOfPath
                #expect(box.maxX <= tip.x - 18 + 1e-6, "starts at least 18 pt behind the tip")
                #expect(box.minX >= tip.x - 34 - 30 - 1e-6, "no further back than 34 + 30 pt")
                #expect(abs(box.midY - tip.y) <= 14 + 1e-6, "sideways offset within 14 pt")
            }
        }
    }

    /// Every effect's shapes must be black or white, so nothing on screen is coloured.
    @Test @MainActor func everyEffectUsesOnlyGreys() {
        let host = CALayer()
        let p = CGPoint(x: 50, y: 50)
        TapEffects.impactStar(in: host, at: p, radius: 20)
        TapEffects.focusLines(in: host, at: p, radius: 20, count: 12)
        TapEffects.sparkle(in: host, at: p, radius: 20)
        TapEffects.word(in: host, at: p, scale: 1.1)
        TapEffects.speedLine(in: host, at: p, direction: CGVector(dx: 0, dy: 1), scale: 1)
        #expect(host.sublayers?.count == 5)
        #expect(greyOnly(host))
    }

    @MainActor private func greyOnly(_ layer: CALayer) -> Bool {
        if let shape = layer as? CAShapeLayer {
            for color in [shape.fillColor, shape.strokeColor].compactMap({ $0 }) {
                let c = color.components ?? []
                guard c.count == 2 || (c.count >= 3 && c[0] == c[1] && c[1] == c[2]) else { return false }
            }
        }
        return (layer.sublayers ?? []).allSatisfy { greyOnly($0) }
    }
}
