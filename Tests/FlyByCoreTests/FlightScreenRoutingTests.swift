import CoreGraphics
import XCTest
@testable import FlyByCore

final class FlightScreenRoutingTests: XCTestCase {
    private let screens = [
        CGRect(x: 0, y: 0, width: 1440, height: 900),
        CGRect(x: 1440, y: 0, width: 1280, height: 720)
    ]

    func testMouseLocationScreenWinsOverActiveWindow() {
        let index = FlightScreenRouting.selectScreenIndex(
            mouseLocation: CGPoint(x: 1500, y: 200),
            activeWindowFrame: CGRect(x: 100, y: 100, width: 600, height: 400),
            screens: screens,
            mainScreenIndex: 0
        )

        XCTAssertEqual(index, 1)
    }

    func testActiveWindowScreenIsUsedWhenMouseIsOutsideKnownScreens() {
        let index = FlightScreenRouting.selectScreenIndex(
            mouseLocation: CGPoint(x: -400, y: -400),
            activeWindowFrame: CGRect(x: 1600, y: 80, width: 500, height: 400),
            screens: screens,
            mainScreenIndex: 0
        )

        XCTAssertEqual(index, 1)
    }

    func testActiveWindowUsesLargestScreenIntersection() {
        let index = FlightScreenRouting.selectScreenIndex(
            mouseLocation: CGPoint(x: -400, y: -400),
            activeWindowFrame: CGRect(x: 1300, y: 120, width: 500, height: 320),
            screens: screens,
            mainScreenIndex: 0
        )

        XCTAssertEqual(index, 1)
    }

    func testMainScreenFallbackThenFirstScreenFallback() {
        XCTAssertEqual(
            FlightScreenRouting.selectScreenIndex(
                mouseLocation: CGPoint(x: -400, y: -400),
                activeWindowFrame: nil,
                screens: screens,
                mainScreenIndex: 1
            ),
            1
        )

        XCTAssertEqual(
            FlightScreenRouting.selectScreenIndex(
                mouseLocation: CGPoint(x: -400, y: -400),
                activeWindowFrame: nil,
                screens: screens,
                mainScreenIndex: nil
            ),
            0
        )
    }

    func testReturnsNilWhenNoScreensExist() {
        let index = FlightScreenRouting.selectScreenIndex(
            mouseLocation: CGPoint(x: 10, y: 10),
            activeWindowFrame: nil,
            screens: [],
            mainScreenIndex: nil
        )

        XCTAssertNil(index)
    }
}
