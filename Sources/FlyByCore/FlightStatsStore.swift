import Foundation

/// Persists ``FlightStats`` across launches so the console Stats tab and pilot
/// achievements survive app restarts instead of resetting every session.
public struct FlightStatsStore {
    public enum Keys {
        public static let stats = "app.flyby.stats.v1"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> FlightStats {
        guard let data = defaults.data(forKey: Keys.stats),
              let stats = try? JSONDecoder().decode(FlightStats.self, from: data) else {
            return FlightStats()
        }
        return stats
    }

    public func save(_ stats: FlightStats) {
        guard let data = try? JSONEncoder().encode(stats) else { return }
        defaults.set(data, forKey: Keys.stats)
    }

    public func clear() {
        defaults.removeObject(forKey: Keys.stats)
    }
}
