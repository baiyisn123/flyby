import XCTest
@testable import FlyByCore

final class FlightRequestTests: XCTestCase {
    func testNormalizesMessageWhitespaceAndEmptyFallback() {
        XCTAssertEqual(
            FlightRequest(message: "  Build Success  ", skin: .rocket, source: .cli).message,
            "Build Success"
        )
        XCTAssertEqual(
            FlightRequest(message: " \n\t ", skin: .airplane, source: .webhook).message,
            "Task completed"
        )
    }

    func testCollapsesInternalWhitespaceForSingleLineBannersAndLogs() {
        let request = FlightRequest(
            message: "  Build\n\tSuccess   Now  ",
            skin: .rocket,
            source: .webhook
        )
        let entry = FlightLogEntry(
            message: "  Rejected malformed trigger:\n\tflyby://fly?msg=Bad   Value  ",
            skin: .airplane,
            status: .blocked
        )

        XCTAssertEqual(request.message, "Build Success Now")
        XCTAssertEqual(entry.message, "Rejected malformed trigger: flyby://fly?msg=Bad Value")
    }

    func testLimitsMessagesToConsoleBannerLength() {
        let request = FlightRequest(
            message: String(repeating: "A", count: 60),
            skin: .ufo,
            source: .urlScheme
        )

        XCTAssertEqual(request.message.count, 42)
        XCTAssertEqual(request.message, String(repeating: "A", count: 42))
    }

    func testFlightLogPresentationMatchesConsolePRD() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(
            timeZone: calendar.timeZone,
            year: 2026,
            month: 6,
            day: 5,
            hour: 16,
            minute: 42,
            second: 31
        ))!

        XCTAssertEqual(FlightLogEntry.displayTime(for: date, timeZone: calendar.timeZone), "16:42")
        XCTAssertEqual(FlightLogEntry.Status.success.localizationKey, "flight.status.success")
        XCTAssertEqual(FlightLogEntry.Status.queued.localizationKey, "flight.status.queued")
        XCTAssertEqual(FlightLogEntry.Status.warn.localizationKey, "flight.status.warn")
        XCTAssertEqual(FlightLogEntry.Status.blocked.localizationKey, "flight.status.blocked")
    }

    func testFlightLogEntryLimitsExternalDiagnosticMessagesForConsoleAndPersistence() {
        let longRejectedTrigger = "Rejected malformed trigger: flyby://fly?msg="
            + String(repeating: "x", count: 600)

        let entry = FlightLogEntry(
            message: longRejectedTrigger,
            skin: .airplane,
            status: .blocked
        )

        XCTAssertEqual(entry.message.count, FlightLogEntry.maximumMessageLength)
        XCTAssertTrue(entry.message.hasPrefix("Rejected malformed trigger:"))
        XCTAssertTrue(entry.message.hasSuffix("..."))
    }

    func testFlightLogEntryUsesReadableFallbackForBlankMessages() {
        let entry = FlightLogEntry(
            message: " \n\t ",
            skin: .airplane,
            status: .blocked
        )

        XCTAssertEqual(entry.message, "Log event")
    }
}
