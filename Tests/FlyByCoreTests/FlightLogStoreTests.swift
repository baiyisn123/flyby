import XCTest
@testable import FlyByCore

final class FlightLogStoreTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    func testSavesAndLoadsLogsAcrossStoreInstances() {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let entries = [
            FlightLogEntry(
                id: UUID(),
                date: date(year: 2026, month: 6, day: 4, hour: 11),
                message: "Build passed",
                skin: .rocket,
                status: .success,
                source: .cli
            ),
            FlightLogEntry(
                id: UUID(),
                date: date(year: 2026, month: 6, day: 4, hour: 10),
                message: "Queued task",
                skin: .airplane,
                status: .queued,
                source: .webhook
            )
        ]

        FlightLogStore(defaults: defaults, calendar: calendar).save(entries, now: now)
        let loaded = FlightLogStore(defaults: defaults, calendar: calendar).load(now: now)

        XCTAssertEqual(loaded, entries)
        XCTAssertEqual(loaded.map(\.source), [.cli, .webhook])
    }

    func testLoadsLegacyLogsWithoutSourceAsUnknown() throws {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let rawEntry: [String: Any] = [
            "id": UUID().uuidString,
            "date": now.timeIntervalSinceReferenceDate,
            "message": "Legacy log",
            "skin": "rocket",
            "status": "success"
        ]
        let data = try JSONSerialization.data(withJSONObject: [rawEntry])
        defaults.set(data, forKey: FlightLogStore.Keys.entries)

        let loaded = FlightLogStore(defaults: defaults, calendar: calendar).load(now: now)

        XCTAssertEqual(loaded.first?.message, "Legacy log")
        XCTAssertEqual(loaded.first?.source, .unknown)
    }

    func testLoadRetainsRecentDaysAndDropsOlderEntries() {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 8, hour: 12)
        let todays = FlightLogEntry(date: date(year: 2026, month: 6, day: 8, hour: 9), message: "Today", skin: .ufo, status: .success)
        let yesterday = FlightLogEntry(date: date(year: 2026, month: 6, day: 7, hour: 23), message: "Yesterday", skin: .airplane, status: .success)
        let withinWindow = FlightLogEntry(date: date(year: 2026, month: 6, day: 2, hour: 1), message: "Six days ago", skin: .rocket, status: .warn)
        let tooOld = FlightLogEntry(date: date(year: 2026, month: 6, day: 1, hour: 23), message: "Seven days ago", skin: .airplane, status: .success)

        let store = FlightLogStore(defaults: defaults, calendar: calendar)
        store.save([tooOld, withinWindow, yesterday, todays], now: now)

        XCTAssertEqual(store.load(now: now).map(\.message), ["Today", "Yesterday", "Six days ago"])
    }

    func testSaveKeepsOnlyNewestEntriesUpToLimit() {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 8, hour: 12)
        let entries = (0..<250).map { index in
            FlightLogEntry(
                date: date(year: 2026, month: 6, day: 8, hour: 11, minute: 59 - index),
                message: "Entry \(index)",
                skin: .airplane,
                status: .success
            )
        }

        let store = FlightLogStore(defaults: defaults, calendar: calendar)
        store.save(entries, now: now)

        XCTAssertEqual(store.load(now: now), Array(entries.prefix(FlightLogStore.defaultLimit)))
    }

    func testLoadSortsLogsNewestFirstWithinWindow() {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let entries = (0..<60).map { index in
            FlightLogEntry(
                date: date(year: 2026, month: 6, day: 4, hour: 9, minute: index),
                message: "Entry \(index)",
                skin: .airplane,
                status: .success
            )
        }

        let store = FlightLogStore(defaults: defaults, calendar: calendar)
        store.save(entries, now: now)

        let expectedMessages = (0..<60).reversed().map { "Entry \($0)" }
        XCTAssertEqual(store.load(now: now).map(\.message), expectedMessages)
    }

    func testLoadNormalizesOversizedPersistedDiagnosticMessages() throws {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let oversizedMessage = "Rejected malformed trigger: flyby://fly?msg="
            + String(repeating: "x", count: 600)
        let rawEntry: [String: Any] = [
            "id": UUID().uuidString,
            "date": now.timeIntervalSinceReferenceDate,
            "message": oversizedMessage,
            "skin": "airplane",
            "status": "blocked"
        ]
        let data = try JSONSerialization.data(withJSONObject: [rawEntry])
        defaults.set(data, forKey: FlightLogStore.Keys.entries)

        let loaded = FlightLogStore(defaults: defaults, calendar: calendar).load(now: now)

        XCTAssertEqual(loaded.first?.message.count, FlightLogEntry.maximumMessageLength)
        XCTAssertTrue(loaded.first?.message.hasPrefix("Rejected malformed trigger:") == true)
        XCTAssertTrue(loaded.first?.message.hasSuffix("...") == true)
    }

    func testLoadSkipsMalformedPersistedEntriesWhileKeepingValidLogs() throws {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let newestValidID = UUID()
        let olderValidID = UUID()
        let rawEntries: [[String: Any]] = [
            [
                "id": olderValidID.uuidString,
                "date": date(year: 2026, month: 6, day: 4, hour: 9).timeIntervalSinceReferenceDate,
                "message": "Older valid log",
                "skin": "airplane",
                "status": "success",
                "source": "codex"
            ],
            [
                "id": UUID().uuidString,
                "date": now.timeIntervalSinceReferenceDate,
                "message": "Malformed skin should be skipped",
                "skin": "paper-plane",
                "status": "success",
                "source": "cursor"
            ],
            [
                "id": newestValidID.uuidString,
                "date": date(year: 2026, month: 6, day: 4, hour: 11).timeIntervalSinceReferenceDate,
                "message": "Newest valid log",
                "skin": "rocket",
                "status": "warn",
                "source": "claude-code"
            ]
        ]
        defaults.set(try JSONSerialization.data(withJSONObject: rawEntries), forKey: FlightLogStore.Keys.entries)

        let loaded = FlightLogStore(defaults: defaults, calendar: calendar).load(now: now)

        XCTAssertEqual(loaded.map(\.id), [newestValidID, olderValidID])
        XCTAssertEqual(loaded.map(\.message), ["Newest valid log", "Older valid log"])
        XCTAssertEqual(loaded.map(\.source), [.claudeCode, .codex])
    }

    func testClearRemovesPersistedLogsAndInvalidDataLoadsEmpty() {
        let defaults = makeDefaults()
        let now = date(year: 2026, month: 6, day: 4, hour: 12)
        let store = FlightLogStore(defaults: defaults, calendar: calendar)
        store.save([
            FlightLogEntry(date: now, message: "Clear me", skin: .rocket, status: .success)
        ], now: now)

        store.clear()
        XCTAssertEqual(store.load(now: now), [])

        defaults.set(Data("not json".utf8), forKey: FlightLogStore.Keys.entries)
        XCTAssertEqual(store.load(now: now), [])
    }

    private func date(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        ))!
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "app.flyby.tests.logs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
