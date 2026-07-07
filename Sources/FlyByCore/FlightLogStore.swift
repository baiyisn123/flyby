import Foundation

public struct FlightLogStore {
    public enum Keys {
        public static let entries = "app.flyby.logs.today.entries"
    }

    public static let defaultRetentionDays = 7
    public static let defaultLimit = 200

    private let defaults: UserDefaults
    private let calendar: Calendar
    private let retentionDays: Int
    private let limit: Int

    public init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        retentionDays: Int = FlightLogStore.defaultRetentionDays,
        limit: Int = FlightLogStore.defaultLimit
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.retentionDays = max(1, retentionDays)
        self.limit = max(1, limit)
    }

    public func load(now: Date = Date()) -> [FlightLogEntry] {
        guard let data = defaults.data(forKey: Keys.entries),
              let entries = Self.decodeEntries(from: data) else {
            return []
        }

        return retainedEntries(entries, now: now)
    }

    public func save(_ entries: [FlightLogEntry], now: Date = Date()) {
        let entries = retainedEntries(entries, now: now)
        guard let data = try? JSONEncoder().encode(entries) else {
            return
        }
        defaults.set(data, forKey: Keys.entries)
    }

    public func clear() {
        defaults.removeObject(forKey: Keys.entries)
    }

    /// Keeps entries from the trailing `retentionDays`-day window (today
    /// included), sorted newest first, capped at `limit`.
    private func retainedEntries(_ entries: [FlightLogEntry], now: Date) -> [FlightLogEntry] {
        let cutoff = calendar.date(
            byAdding: .day,
            value: -(retentionDays - 1),
            to: calendar.startOfDay(for: now)
        ) ?? .distantPast

        return Array(entries
            .filter { $0.date >= cutoff }
            .sorted { $0.date > $1.date }
            .prefix(limit))
    }

    private static func decodeEntries(from data: Data) -> [FlightLogEntry]? {
        let decoder = JSONDecoder()
        if let entries = try? decoder.decode([FlightLogEntry].self, from: data) {
            return entries
        }

        return try? decoder.decode([LossyFlightLogEntry].self, from: data).compactMap(\.entry)
    }
}

private struct LossyFlightLogEntry: Decodable {
    let entry: FlightLogEntry?

    init(from decoder: Decoder) throws {
        entry = try? FlightLogEntry(from: decoder)
    }
}
