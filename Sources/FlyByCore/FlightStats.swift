import Foundation

/// Lifetime flight metrics that power the console Stats tab and pilot achievements.
///
/// `streak` is a real day-over-day streak: launching a flight on consecutive
/// calendar days increments it, additional launches on the same day leave it
/// untouched, and a gap of two or more calendar days resets it to 1.
public struct FlightStats: Codable, Equatable, Sendable {
    public var totalFlights: Int
    public var streak: Int
    public var lastFlightDate: Date?

    public init(
        totalFlights: Int = 0,
        streak: Int = 0,
        lastFlightDate: Date? = nil
    ) {
        self.totalFlights = max(0, totalFlights)
        self.streak = max(0, streak)
        self.lastFlightDate = lastFlightDate
    }

    /// Returns a new value reflecting one additional flight launched at `date`.
    public func recording(at date: Date = Date(), calendar: Calendar = .current) -> FlightStats {
        let newTotal = totalFlights + 1

        guard let last = lastFlightDate else {
            return FlightStats(totalFlights: newTotal, streak: 1, lastFlightDate: date)
        }

        if calendar.isDate(last, inSameDayAs: date) {
            return FlightStats(totalFlights: newTotal, streak: max(streak, 1), lastFlightDate: last)
        }

        // Out-of-order timestamps (clock skew, restored backups): count the flight
        // but never let an older event corrupt the streak or the latest date.
        if date < last {
            return FlightStats(totalFlights: newTotal, streak: max(streak, 1), lastFlightDate: last)
        }

        let startOfLast = calendar.startOfDay(for: last)
        if let nextDay = calendar.date(byAdding: .day, value: 1, to: startOfLast),
           calendar.isDate(nextDay, inSameDayAs: date) {
            return FlightStats(totalFlights: newTotal, streak: streak + 1, lastFlightDate: date)
        }

        // Gap of two or more calendar days breaks the streak.
        return FlightStats(totalFlights: newTotal, streak: 1, lastFlightDate: date)
    }
}
