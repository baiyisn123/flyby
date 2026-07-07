import Foundation

public struct FlyByPreferences: Equatable, Sendable {
    public var port: UInt16
    public var isMonitoring: Bool
    public var presentationSettings: FlightPresentationSettings
    public var strictSystemSafety: Bool
    public var sourceAccentColors: [FlightSource: FlightVisualColor]
    public var language: AppLanguage
    public var timerSettings: FlightTimerSettings

    public init(
        port: UInt16 = FlyByPortPolicy.defaultPort,
        isMonitoring: Bool = true,
        presentationSettings: FlightPresentationSettings = FlightPresentationSettings(),
        strictSystemSafety: Bool = false,
        sourceAccentColors: [FlightSource: FlightVisualColor] = [:],
        language: AppLanguage = .system,
        timerSettings: FlightTimerSettings = FlightTimerSettings()
    ) {
        self.port = port
        self.isMonitoring = isMonitoring
        self.presentationSettings = presentationSettings
        self.strictSystemSafety = strictSystemSafety
        self.sourceAccentColors = Self.normalizedSourceAccentColors(sourceAccentColors)
        self.language = language
        self.timerSettings = timerSettings
    }

    private static func normalizedSourceAccentColors(_ colors: [FlightSource: FlightVisualColor]) -> [FlightSource: FlightVisualColor] {
        colors.filter { source, color in
            source.supportsCustomAccentColor && color.isDisplaySafe
        }
    }

    public func clearingSourceAccentColors() -> FlyByPreferences {
        FlyByPreferences(
            port: port,
            isMonitoring: isMonitoring,
            presentationSettings: presentationSettings,
            strictSystemSafety: strictSystemSafety,
            sourceAccentColors: [:],
            language: language,
            timerSettings: timerSettings
        )
    }
}

public struct FlyByPreferencesStore {
    public enum Keys {
        public static let port = "app.flyby.preferences.port"
        public static let isMonitoring = "app.flyby.preferences.isMonitoring"
        public static let speed = "app.flyby.preferences.speed"
        public static let scale = "app.flyby.preferences.scale"
        public static let strictSystemSafety = "app.flyby.preferences.strictSystemSafety"
        public static let sourceAccentColors = "app.flyby.preferences.sourceAccentColors"
        public static let language = "app.flyby.preferences.language"
        public static let timerFocusMinutes = "app.flyby.preferences.timerFocusMinutes"
        public static let timerBreakMinutes = "app.flyby.preferences.timerBreakMinutes"
        public static let timerPomodoro = "app.flyby.preferences.timerPomodoro"
        public static let timerCustomLabel = "app.flyby.preferences.timerCustomLabel"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> FlyByPreferences {
        FlyByPreferences(
            port: storedPort(),
            isMonitoring: storedIsMonitoring(),
            presentationSettings: FlightPresentationSettings(
                speed: storedSpeed(),
                scale: storedScale()
            ),
            strictSystemSafety: storedStrictSystemSafety(),
            sourceAccentColors: storedSourceAccentColors(),
            language: storedLanguage(),
            timerSettings: storedTimerSettings()
        )
    }

    public func save(_ preferences: FlyByPreferences) {
        defaults.set(Int(preferences.port), forKey: Keys.port)
        defaults.set(preferences.isMonitoring, forKey: Keys.isMonitoring)
        defaults.set(preferences.presentationSettings.speed, forKey: Keys.speed)
        defaults.set(preferences.presentationSettings.scale.rawValue, forKey: Keys.scale)
        defaults.set(preferences.strictSystemSafety, forKey: Keys.strictSystemSafety)
        defaults.set(try? JSONEncoder().encode(Self.encodedSourceAccentColors(preferences.sourceAccentColors)), forKey: Keys.sourceAccentColors)
        defaults.set(preferences.language.rawValue, forKey: Keys.language)
        defaults.set(preferences.timerSettings.focusMinutes, forKey: Keys.timerFocusMinutes)
        defaults.set(preferences.timerSettings.breakMinutes, forKey: Keys.timerBreakMinutes)
        defaults.set(preferences.timerSettings.pomodoro, forKey: Keys.timerPomodoro)
        if let customLabel = preferences.timerSettings.customLabel {
            defaults.set(customLabel, forKey: Keys.timerCustomLabel)
        } else {
            defaults.removeObject(forKey: Keys.timerCustomLabel)
        }
    }

    private func storedPort() -> UInt16 {
        guard let value = defaults.object(forKey: Keys.port) as? Int,
              value >= Int(FlyByPortPolicy.minimumAllowedPort),
              value <= Int(FlyByPortPolicy.maximumAllowedPort),
              FlyByPortPolicy.isAllowed(UInt16(value)) else {
            return FlyByPortPolicy.defaultPort
        }
        return UInt16(value)
    }

    private func storedIsMonitoring() -> Bool {
        guard defaults.object(forKey: Keys.isMonitoring) != nil else {
            return true
        }
        return defaults.bool(forKey: Keys.isMonitoring)
    }

    private func storedSpeed() -> Double {
        guard let value = defaults.object(forKey: Keys.speed) as? Double else {
            return FlightPresentationSettings().speed
        }
        return value
    }

    private func storedScale() -> FlightScalePreference {
        guard let value = defaults.string(forKey: Keys.scale),
              let scale = FlightScalePreference(rawValue: value) else {
            return .medium
        }
        return scale
    }

    private func storedStrictSystemSafety() -> Bool {
        defaults.bool(forKey: Keys.strictSystemSafety)
    }

    private func storedLanguage() -> AppLanguage {
        guard let value = defaults.string(forKey: Keys.language),
              let language = AppLanguage(rawValue: value) else {
            return .system
        }
        return language
    }

    private func storedTimerSettings() -> FlightTimerSettings {
        let fallback = FlightTimerSettings()
        let focusMinutes = (defaults.object(forKey: Keys.timerFocusMinutes) as? Int) ?? fallback.focusMinutes
        let breakMinutes = (defaults.object(forKey: Keys.timerBreakMinutes) as? Int) ?? fallback.breakMinutes
        let pomodoro = defaults.object(forKey: Keys.timerPomodoro) != nil
            ? defaults.bool(forKey: Keys.timerPomodoro)
            : fallback.pomodoro
        let customLabel = storedTimerCustomLabel()
        // FlightTimerSettings clamps non-positive durations, so malformed stored
        // values become a safe minimum instead of a zero-length timer.
        return FlightTimerSettings(focusMinutes: focusMinutes, breakMinutes: breakMinutes, pomodoro: pomodoro, customLabel: customLabel)
    }

    /// Trimmed stored label, or nil when absent/blank (old users have no key).
    private func storedTimerCustomLabel() -> String? {
        guard let raw = defaults.string(forKey: Keys.timerCustomLabel) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func storedSourceAccentColors() -> [FlightSource: FlightVisualColor] {
        guard let data = defaults.data(forKey: Keys.sourceAccentColors),
              let stored = try? JSONDecoder().decode(StoredSourceAccentColors.self, from: data).colors else {
            return [:]
        }

        return stored.reduce(into: [FlightSource: FlightVisualColor]()) { result, entry in
            guard let source = FlightSource(rawValue: entry.key),
                  source.supportsCustomAccentColor,
                  entry.value.isDisplaySafe else {
                return
            }
            result[source] = entry.value
        }
    }

    private static func encodedSourceAccentColors(_ colors: [FlightSource: FlightVisualColor]) -> [String: FlightVisualColor] {
        colors.reduce(into: [String: FlightVisualColor]()) { result, entry in
            guard entry.key.supportsCustomAccentColor, entry.value.isDisplaySafe else { return }
            result[entry.key.rawValue] = entry.value
        }
    }
}

private struct StoredSourceAccentColors: Decodable {
    let colors: [String: FlightVisualColor]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        colors = container.allKeys.reduce(into: [String: FlightVisualColor]()) { result, key in
            guard let color = try? container.decode(FlightVisualColor.self, forKey: key) else {
                return
            }
            result[key.stringValue] = color
        }
    }
}

private struct DynamicCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        intValue = nil
    }

    init?(intValue: Int) {
        stringValue = "\(intValue)"
        self.intValue = intValue
    }
}
