import CoreGraphics
import Foundation
import XCTest
@testable import FlyByCore

final class FlightHitTestingTests: XCTestCase {
    func testTransparentAreasPassThroughAndInteractiveRegionsCaptureEvents() {
        let regions = [
            CGRect(x: 100, y: 40, width: 80, height: 36)
        ]

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 20, y: 20),
                boundsHeight: 200,
                interactiveRegions: regions
            )
        )

        XCTAssertTrue(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 120, y: 145),
                boundsHeight: 200,
                interactiveRegions: regions
            )
        )
    }

    func testHitSlopKeepsFastAircraftClickableNearEdges() {
        let regions = [
            CGRect(x: 100, y: 40, width: 80, height: 36)
        ]

        XCTAssertTrue(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 95, y: 160),
                boundsHeight: 200,
                interactiveRegions: regions,
                hitSlop: 10
            )
        )

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 88, y: 160),
                boundsHeight: 200,
                interactiveRegions: regions,
                hitSlop: 10
            )
        )
    }

    func testZeroSizedHitRegionsDoNotCreatePhantomCaptureAreas() {
        let regions = [
            CGRect(x: 100, y: 40, width: 0, height: 0),
            CGRect.null
        ]

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 100, y: 160),
                boundsHeight: 200,
                interactiveRegions: regions,
                hitSlop: 10
            )
        )
    }

    func testZeroOrNegativeCanvasBoundsDoNotCaptureStaleHitRegions() {
        let topRegion = CGRect(x: 20, y: 0, width: 60, height: 30)

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 40, y: 0),
                boundsHeight: 0,
                interactiveRegions: [topRegion]
            )
        )

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 40, y: -100),
                boundsHeight: -100,
                interactiveRegions: [topRegion]
            )
        )
    }

    func testNonFiniteGeometryInputsDoNotCaptureTransparentAreas() {
        let regions = [
            CGRect(x: 100, y: 40, width: 80, height: 36)
        ]

        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 120, y: 145),
                boundsHeight: .nan,
                interactiveRegions: regions
            )
        )
        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: CGFloat.nan, y: 145),
                boundsHeight: 200,
                interactiveRegions: regions
            )
        )
        XCTAssertFalse(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 500, y: 500),
                boundsHeight: 200,
                interactiveRegions: regions,
                hitSlop: .infinity
            )
        )
    }

    func testAppKitPointIsConvertedToSwiftUICanvasCoordinates() {
        let topRegion = CGRect(x: 20, y: 0, width: 60, height: 30)
        let bottomRegion = CGRect(x: 20, y: 170, width: 60, height: 30)

        XCTAssertTrue(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 40, y: 200),
                boundsHeight: 200,
                interactiveRegions: [topRegion]
            )
        )

        XCTAssertTrue(
            FlightHitTesting.shouldCapture(
                appKitPoint: CGPoint(x: 40, y: 0),
                boundsHeight: 200,
                interactiveRegions: [bottomRegion]
            )
        )
    }

    func testCapturedRegionIDsReturnsOnlyHoveredAircraftRegions() {
        let firstID = UUID()
        let secondID = UUID()

        let capturedIDs = FlightHitTesting.capturedRegionIDs(
            appKitPoint: CGPoint(x: 120, y: 145),
            boundsHeight: 200,
            interactiveRegions: [
                firstID: CGRect(x: 100, y: 40, width: 80, height: 36),
                secondID: CGRect(x: 20, y: 170, width: 40, height: 20)
            ]
        )

        XCTAssertEqual(capturedIDs, [firstID])
    }
}
