import CoreGraphics
import Testing
@testable import Fingertip

@MainActor
struct SVGPathTests {
    @Test func bothGlovesParse() throws {
        let vintage = try #require(Glove.vintage.art)
        let sketch = try #require(Glove.sketch.art)
        #expect(vintage.layers.count == 4)
        #expect(sketch.layers.count == 3)
    }

    @Test(arguments: Glove.allCases)
    func layersStayInsideTheCanvas(glove: Glove) throws {
        let art = try #require(glove.art)
        let canvas = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        for layer in art.layers {
            let box = layer.path.boundingBoxOfPath
            #expect(!box.isEmpty)
            #expect(canvas.contains(box))
        }
    }

    @Test(arguments: Glove.allCases)
    func tipSitsOnTheGlove(glove: Glove) throws {
        let art = try #require(glove.art)
        let silhouette = try #require(art.layers.first).path
        var hit = false
        for dx in stride(from: -12.0, through: 12.0, by: 2) {
            for dy in stride(from: -12.0, through: 12.0, by: 2) where dx * dx + dy * dy <= 144 {
                let p = CGPoint(x: art.tip.x + dx, y: art.tip.y + dy)
                if silhouette.contains(p, using: .winding) { hit = true }
            }
        }
        #expect(hit)
    }

    @Test func holesStayOpenWithWindingFill() throws {
        let art = try #require(Glove.vintage.art)
        let white = art.layers[0].path, black = art.layers[3].path
        let backOfHand = CGPoint(x: 512, y: 512)
        #expect(white.contains(backOfHand, using: .winding))
        #expect(!black.contains(backOfHand, using: .winding))
        // The cuff opening is inked black.
        #expect(black.contains(CGPoint(x: 802, y: 819), using: .winding))
    }

    @Test func implicitRepetitionAddsCurves() throws {
        let path = try #require(SVGPath.path(fromData: "M 0 0 c 1 1 2 2 3 3 4 4 5 5 6 6 z"))
        var curves = 0
        path.applyWithBlock { if $0.pointee.type == .addCurveToPoint { curves += 1 } }
        #expect(curves == 2)
        // The second curve is relative to the end of the first.
        #expect(path.currentPoint == CGPoint(x: 0, y: 0))
        #expect(path.boundingBoxOfPath.maxX == 9)
    }

    @Test func packedNegativeNumbersSplit() throws {
        let path = try #require(SVGPath.path(fromData: "M10 10l20-3-20 9z"))
        #expect(path.boundingBoxOfPath == CGRect(x: 10, y: 7, width: 20, height: 9))
    }

    @Test func lowercaseMoveIsRelativeAndExtraPairsBecomeRelativeLinetos() throws {
        let path = try #require(SVGPath.path(fromData: "M 10 10 l 5 0 m 20 20 l 1 1"))
        #expect(path.currentPoint == CGPoint(x: 36, y: 31))
        let relative = try #require(SVGPath.path(fromData: "M 0 0 m 1 1 2 2"))
        #expect(relative.currentPoint == CGPoint(x: 3, y: 3))
    }

    @Test func exponentNotationIsParsed() throws {
        let path = try #require(SVGPath.path(fromData: "M 1e1 2.5E-1 L 2 2"))
        #expect(path.boundingBoxOfPath.maxX == 10)
        #expect(path.currentPoint == CGPoint(x: 2, y: 2))
    }

    @Test func absoluteCurveUsesAbsoluteControlPoints() throws {
        let path = try #require(SVGPath.path(fromData: "M 0 0 C 1 2 3 4 5 6"))
        #expect(path.currentPoint == CGPoint(x: 5, y: 6))
        #expect(path.boundingBoxOfPath.maxX == 5 && path.boundingBoxOfPath.maxY == 6)
    }

    @Test func groupTransformIsAppliedToEveryPoint() throws {
        // SVG semantics: scale first, then translate. (1000,1000) -> (100, 924), (2000,1000) -> (200, 924), (1000,2000) -> (100, 824).
        let svg = ##"<svg viewBox="0 0 1024 1024"><g transform="translate(0,1024) scale(0.1,-0.1)" fill="#000000"><path d="M 1000 1000 L 2000 1000 L 1000 2000 Z"/></g></svg>"##
        let doc = try #require(SVGPath.parse(svg))
        #expect(doc.layers[0].path.boundingBoxOfPath == CGRect(x: 100, y: 824, width: 100, height: 100))
    }

    @Test func pathRejectsMisplacedOrMissingArguments() {
        #expect(SVGPath.path(fromData: "1 2 L 3 4") == nil)          // numbers before any command
        #expect(SVGPath.path(fromData: "L 3 4") == nil)              // lineto before moveto
        #expect(SVGPath.path(fromData: "M 0 0 L 1") == nil)          // odd coordinate count
        #expect(SVGPath.path(fromData: "M 0 0 C 1 2 3 4 5 6 7") == nil) // partial curve
        #expect(SVGPath.path(fromData: "M 0 0 z 1 1") == nil)        // arguments after closepath
        #expect(SVGPath.path(fromData: "M 0 0 H 5") == nil)          // unsupported command
        #expect(SVGPath.path(fromData: "M 0 0 L 1 1 #") == nil)      // stray character
    }

    @Test func documentRejectsStructuralProblems() {
        let body = ##"<g fill="#000000"><path d="M0 0 L1 1 L1 0 Z"/></g>"##
        #expect(SVGPath.parse(##"<svg><g fill="#000000"><path d="M0 0 L1 1 L1 0 Z"/></g></svg>"##) == nil)   // no viewBox
        #expect(SVGPath.parse(##"<svg viewBox="0 0 0 10">\##(body)</svg>"##) == nil)                         // empty viewBox
        #expect(SVGPath.parse(##"<svg viewBox="0 0 10 10"><g fill="#000000"></g></svg>"##) == nil)          // group without paths
        #expect(SVGPath.parse(##"<svg viewBox="0 0 10 10"><g fill="black"><path d="M0 0 L1 1 L1 0 Z"/></g></svg>"##) == nil) // named colour
        #expect(SVGPath.parse(##"<svg viewBox="0 0 10 10"></svg>"##) == nil)                                 // no colour layers
    }

    @Test func malformedInputIsRejected() {
        #expect(SVGPath.path(fromData: "M 0 0 c 1 2 3") == nil)
        #expect(SVGPath.path(fromData: "Q 0 0 1 1") == nil)
        #expect(SVGPath.path(fromData: "") == nil)
        #expect(SVGPath.parse("<svg></svg>") == nil)
        #expect(SVGPath.parse(##"<svg viewBox="0 0 10 10"><g fill="#fff"><path d="M0 0 L 1 1"/></g></svg>"##) == nil)
    }

    @Test func unsupportedGroupTransformIsRejected() {
        let svg = ##"<svg viewBox="0 0 10 10"><g transform="rotate(45)" fill="#ffffff"><path d="M0 0 L 1 1 z"/></g></svg>"##
        #expect(SVGPath.parse(svg) == nil)
        let ok = ##"<svg viewBox="0 0 10 10"><g transform="translate(1,2) scale(2,-2)" fill="#ffffff"><path d="M0 0 L 1 1 z"/></g></svg>"##
        #expect(SVGPath.parse(ok) != nil)
    }
}
