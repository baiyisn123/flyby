import XCTest
@testable import FlyByCore

final class SystemSafetyPolicyTests: XCTestCase {
    func testAllowsAnimationWhenMonitoringAndSignalsAreInactive() {
        let context = SystemSafetyContext(
            isMonitoring: true,
            focusMode: .inactive,
            screenSharing: .inactive,
            fullscreen: .inactive
        )

        XCTAssertEqual(SystemSafetyPolicy.evaluate(context), .allowAnimation)
    }

    func testBlocksWhenMonitoringIsPaused() {
        let context = SystemSafetyContext(
            isMonitoring: false,
            focusMode: .inactive,
            screenSharing: .inactive,
            fullscreen: .inactive
        )

        XCTAssertEqual(SystemSafetyPolicy.evaluate(context), .logOnly(.monitoringPaused))
    }

    func testBlocksKnownSensitiveSystemStates() {
        XCTAssertEqual(
            SystemSafetyPolicy.evaluate(SystemSafetyContext(focusMode: .active)),
            .logOnly(.focusMode)
        )
        XCTAssertEqual(
            SystemSafetyPolicy.evaluate(SystemSafetyContext(screenSharing: .active)),
            .logOnly(.screenSharing)
        )
        XCTAssertEqual(
            SystemSafetyPolicy.evaluate(SystemSafetyContext(fullscreen: .active)),
            .logOnly(.fullscreen)
        )
    }

    func testUnknownSignalsDoNotBlockUnlessStrictModeIsEnabled() {
        XCTAssertEqual(
            SystemSafetyPolicy.evaluate(SystemSafetyContext(focusMode: .unknown)),
            .allowAnimation
        )
        XCTAssertEqual(
            SystemSafetyPolicy.evaluate(SystemSafetyContext(focusMode: .unknown, strictUnknownSystemSignals: true)),
            .logOnly(.systemContextUnknown)
        )
    }

    func testPresentationModeBlocksEvenWhileMonitoringWithInactiveSignals() {
        let context = SystemSafetyContext(
            isMonitoring: true,
            presentationMode: true,
            focusMode: .inactive,
            screenSharing: .inactive,
            fullscreen: .inactive
        )

        XCTAssertEqual(SystemSafetyPolicy.evaluate(context), .logOnly(.presentationMode))
    }

    func testMonitoringPausedTakesPrecedenceOverPresentationMode() {
        let context = SystemSafetyContext(isMonitoring: false, presentationMode: true)

        XCTAssertEqual(SystemSafetyPolicy.evaluate(context), .logOnly(.monitoringPaused))
    }
}
