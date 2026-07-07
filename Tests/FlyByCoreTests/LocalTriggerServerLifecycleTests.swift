import XCTest
@testable import FlyByCore

final class LocalTriggerServerLifecycleTests: XCTestCase {
    func testDisplayTextMatchesMenuAndSettingsStatusCopy() {
        XCTAssertEqual(
            LocalTriggerServerLifecycle.starting(port: 9999).displayText(for: .english),
            "Starting :9999"
        )
        XCTAssertEqual(
            LocalTriggerServerLifecycle.restarting(port: 9999).displayText(for: .english),
            "Restarting :9999"
        )
        XCTAssertEqual(
            LocalTriggerServerLifecycle.listening(port: 9999).displayText(for: .english),
            "Listening :9999"
        )
        XCTAssertEqual(
            LocalTriggerServerLifecycle.unavailable(port: 9999, reason: "Address already in use").displayText(for: .english),
            "Port 9999 unavailable"
        )
        XCTAssertEqual(
            LocalTriggerServerLifecycle.stopped(port: 9999).displayText(for: .english),
            "Stopped :9999"
        )
    }

    func testDisplayTextLocalizesIntoChinese() {
        XCTAssertEqual(
            LocalTriggerServerLifecycle.listening(port: 9999).displayText(for: .chinese),
            "待命中 · 端口 9999"
        )
        XCTAssertEqual(
            LocalTriggerServerLifecycle.unavailable(port: 4242, reason: "Permission denied").displayText(for: .chinese),
            "端口 4242 不可用"
        )
    }

    func testUnavailableReasonIsKeptForLogsButNotStatusChrome() {
        let lifecycle = LocalTriggerServerLifecycle.unavailable(
            port: 4242,
            reason: "Permission denied"
        )

        XCTAssertEqual(lifecycle.reason, "Permission denied")
        XCTAssertEqual(lifecycle.displayText(for: .english), "Port 4242 unavailable")
        XCTAssertFalse(lifecycle.isListening)
    }

    func testListeningStateIsActive() {
        XCTAssertTrue(LocalTriggerServerLifecycle.listening(port: 9999).isListening)
        XCTAssertFalse(LocalTriggerServerLifecycle.starting(port: 9999).isListening)
    }
}
