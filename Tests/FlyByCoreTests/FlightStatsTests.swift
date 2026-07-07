import XCTest
@testable import FlyByCore

final class FlightStatsTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        return utcCalendar.date(from: components)!
    }

    func testDefaultsAreZero() {
        let stats = FlightStats()
        XCTAssertEqual(stats.totalFlights, 0)
        XCTAssertEqual(stats.streak, 0)
        XCTAssertNil(stats.lastFlightDate)
    }

    func testFirstFlightStartsStreakAtOne() {
        let stats = FlightStats().recording(at: date(2026, 6, 8), calendar: utcCalendar)
        XCTAssertEqual(stats.totalFlights, 1)
        XCTAssertEqual(stats.streak, 1)
        XCTAssertEqual(stats.lastFlightDate, date(2026, 6, 8))
    }

    func testSameDayFlightsKeepStreakButCountTotals() {
        var stats = FlightStats().recording(at: date(2026, 6, 8, hour: 9), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 8, hour: 18), calendar: utcCalendar)
        XCTAssertEqual(stats.totalFlights, 2)
        XCTAssertEqual(stats.streak, 1)
    }

    func testConsecutiveDaysIncrementStreak() {
        var stats = FlightStats().recording(at: date(2026, 6, 8), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 9), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 10), calendar: utcCalendar)
        XCTAssertEqual(stats.totalFlights, 3)
        XCTAssertEqual(stats.streak, 3)
    }

    func testGapOfTwoOrMoreDaysResetsStreak() {
        var stats = FlightStats().recording(at: date(2026, 6, 8), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 9), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 12), calendar: utcCalendar)
        XCTAssertEqual(stats.totalFlights, 3)
        XCTAssertEqual(stats.streak, 1)
    }

    func testOutOfOrderTimestampDoesNotBreakStreakOrLatestDate() {
        var stats = FlightStats().recording(at: date(2026, 6, 9), calendar: utcCalendar)
        stats = stats.recording(at: date(2026, 6, 8), calendar: utcCalendar)
        XCTAssertEqual(stats.totalFlights, 2)
        XCTAssertEqual(stats.streak, 1)
        XCTAssertEqual(stats.lastFlightDate, date(2026, 6, 9))
    }

    func testStoreRoundTrip() {
        let defaults = UserDefaults(suiteName: "FlightStatsTests-\(UUID().uuidString)")!
        let store = FlightStatsStore(defaults: defaults)

        XCTAssertEqual(store.load(), FlightStats())

        let stats = FlightStats(totalFlights: 7, streak: 3, lastFlightDate: date(2026, 6, 8))
        store.save(stats)
        XCTAssertEqual(store.load(), stats)

        store.clear()
        XCTAssertEqual(store.load(), FlightStats())
    }
}
