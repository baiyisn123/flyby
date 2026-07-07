import XCTest
@testable import FlyByCore

final class SVGPathTests: XCTestCase {
    func testGliderPathLinesAndRelativeRepeat() {
        // glider variant: absolute + relative linetos with a repeated relative set.
        let segments = SVGPath("M12 2L2 22l10-4 10 4L12 2z").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 12, y: 2)),
            .line(CGPoint(x: 2, y: 22)),
            .line(CGPoint(x: 12, y: 18)),   // l10 -4 from (2,22)
            .line(CGPoint(x: 22, y: 22)),   // repeated relative l: 10 4 from (12,18)
            .line(CGPoint(x: 12, y: 2)),
            .close
        ])
    }

    func testOrigamiPathImplicitLineAfterMoveAndSecondSubpath() {
        // origami "send" icon: a stray line subpath, then a closed quad.
        let segments = SVGPath("M22 2 11 13M22 2l-7 20-4-9-9-4Z").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 22, y: 2)),
            .line(CGPoint(x: 11, y: 13)),   // implicit L after M
            .move(CGPoint(x: 22, y: 2)),
            .line(CGPoint(x: 15, y: 22)),   // l-7 20
            .line(CGPoint(x: 11, y: 13)),   // -4 -9 (repeated relative)
            .line(CGPoint(x: 2, y: 9)),     // -9 -4
            .close
        ])
    }

    func testDecimalAndNegativeWithoutSeparator() {
        // "l3.5-3.5" — a negative number butted against the previous decimal.
        let segments = SVGPath("M16 11l3.5-3.5").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 16, y: 11)),
            .line(CGPoint(x: 19.5, y: 7.5))
        ])
    }

    func testCubicAbsolute() {
        let segments = SVGPath("M0 0C1 2 3 4 5 6").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 0, y: 0)),
            .cubic(control1: CGPoint(x: 1, y: 2), control2: CGPoint(x: 3, y: 4), end: CGPoint(x: 5, y: 6))
        ])
    }

    func testVerticalAndHorizontalLines() {
        let segments = SVGPath("M9 21V23H11").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 9, y: 21)),
            .line(CGPoint(x: 9, y: 23)),    // V23
            .line(CGPoint(x: 11, y: 23))    // H11
        ])
    }

    func testScalingIntoRect() {
        // A 24×24 viewBox path scaled into a 48×48 rect doubles coordinates.
        let segments = SVGPath("M12 0L24 24").segments(in: CGRect(x: 0, y: 0, width: 48, height: 48))
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 24, y: 0)),
            .line(CGPoint(x: 48, y: 48))
        ])
    }

    func testSmoothCubicReflectsPreviousControlPoint() {
        // S's first control point = reflection of the previous cubic's second
        // control (2,2) about the current point (3,3) → (4,4).
        let segments = SVGPath("M0 0C1 1 2 2 3 3S5 5 6 6").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 0, y: 0)),
            .cubic(control1: CGPoint(x: 1, y: 1), control2: CGPoint(x: 2, y: 2), end: CGPoint(x: 3, y: 3)),
            .cubic(control1: CGPoint(x: 4, y: 4), control2: CGPoint(x: 5, y: 5), end: CGPoint(x: 6, y: 6))
        ])
    }

    func testArcConvertsToCubicsEndingAtTheEndpoint() {
        let segments = SVGPath("M0 0A5 5 0 0 1 10 0").rawSegments()
        XCTAssertGreaterThanOrEqual(segments.count, 2)
        XCTAssertEqual(segments.first, .move(CGPoint(x: 0, y: 0)))
        guard case .cubic(_, _, let end) = segments.last else {
            return XCTFail("an arc should produce cubic segments")
        }
        XCTAssertEqual(end.x, 10, accuracy: 0.001)
        XCTAssertEqual(end.y, 0, accuracy: 0.001)
    }

    func testZeroRadiusArcFallsBackToLine() {
        let segments = SVGPath("M0 0A0 0 0 0 1 10 10").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 0, y: 0)),
            .line(CGPoint(x: 10, y: 10))
        ])
    }

    func testCloseResetsCurrentPointForRelativeFollowup() {
        // After Z, a relative move is relative to the subpath start.
        let segments = SVGPath("M10 10L20 20Zm5 0").rawSegments()
        XCTAssertEqual(segments, [
            .move(CGPoint(x: 10, y: 10)),
            .line(CGPoint(x: 20, y: 20)),
            .close,
            .move(CGPoint(x: 15, y: 10))    // m5 0 relative to (10,10) after close
        ])
    }
}
