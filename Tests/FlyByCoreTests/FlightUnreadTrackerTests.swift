import XCTest
@testable import FlyByCore

final class FlightUnreadTrackerTests: XCTestCase {
    func testTracksUnreadFlightsUntilTheyAreAcknowledgedOrConsoleIsOpened() {
        var tracker = FlightUnreadTracker()
        let first = FlightID()
        let second = FlightID()

        XCTAssertFalse(tracker.hasUnread)

        tracker.markUnread(first)
        tracker.markUnread(second)
        XCTAssertTrue(tracker.hasUnread)

        tracker.markAcknowledged(first)
        XCTAssertTrue(tracker.hasUnread)

        tracker.markAcknowledged(second)
        XCTAssertFalse(tracker.hasUnread)

        tracker.markUnread(first)
        tracker.markAllRead()
        XCTAssertFalse(tracker.hasUnread)
    }
}
