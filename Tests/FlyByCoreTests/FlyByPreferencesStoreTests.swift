import XCTest
@testable import FlyByCore

final class FlyByPreferencesStoreTests: XCTestCase {
    func testLoadsProductDefaultsWhenNoPreferencesWereSaved() {
        let store = makeStore()

        XCTAssertEqual(store.load(), FlyByPreferences())
        XCTAssertEqual(boolPreference(named: "isMonitoring", in: store.load()), true)
    }

    func testLoadsPersistedMonitoringPauseState() {
        let defaults = makeDefaults()
        defaults.set(false, forKey: "app.flyby.preferences.isMonitoring")

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(boolPreference(named: "isMonitoring", in: preferences), false)
    }

    func testSavesPreferencesAcrossStoreInstances() {
        let defaults = makeDefaults()
        let firstStore = FlyByPreferencesStore(defaults: defaults)
        let saved = FlyByPreferences(
            port: 7878,
            isMonitoring: false,
            presentationSettings: FlightPresentationSettings(speed: 88, scale: .large),
            strictSystemSafety: true,
            sourceAccentColors: [
                .codex: FlightVisualColor(red: 0.12, green: 0.95, blue: 0.62),
                .claudeCode: FlightVisualColor(red: 0.95, green: 0.35, blue: 0.76)
            ],
            timerSettings: FlightTimerSettings(focusMinutes: 50, breakMinutes: 10, pomodoro: true)
        )

        firstStore.save(saved)
        let secondStore = FlyByPreferencesStore(defaults: defaults)

        XCTAssertEqual(secondStore.load(), saved)
    }

    func testSourceAccentColorPreferencesIgnoreUnsupportedOrMalformedStoredEntries() {
        let defaults = makeDefaults()
        let validColor = FlightVisualColor(red: 0.2, green: 0.4, blue: 0.9)
        let encoded = try! JSONEncoder().encode([
            "codex": validColor,
            "menuBar": FlightVisualColor(red: 1, green: 0, blue: 0),
            "unknown-tool": FlightVisualColor(red: 0, green: 1, blue: 0)
        ])
        defaults.set(encoded, forKey: FlyByPreferencesStore.Keys.sourceAccentColors)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.sourceAccentColors, [.codex: validColor])
    }

    func testSourceAccentColorPreferencesKeepValidEntriesWhenOneStoredColorIsMalformed() throws {
        let defaults = makeDefaults()
        let validColor = FlightVisualColor(red: 0.15, green: 0.35, blue: 0.9)
        let stored = """
        {
          "codex": { "red": "not-a-number", "green": 0.4, "blue": 0.9 },
          "claude-code": { "red": 0.15, "green": 0.35, "blue": 0.9 },
          "webhook": { "red": 1.0, "green": 0.0, "blue": 0.0 }
        }
        """
        defaults.set(try XCTUnwrap(stored.data(using: .utf8)), forKey: FlyByPreferencesStore.Keys.sourceAccentColors)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.sourceAccentColors, [.claudeCode: validColor])
    }

    func testSourceAccentColorPreferencesIgnoreOutOfRangeDisplayUnsafeColors() throws {
        let defaults = makeDefaults()
        let validCLIColor = FlightVisualColor(red: 0.28, green: 0.92, blue: 0.52)
        let stored = """
        {
          "codex": { "red": -0.1, "green": 0.4, "blue": 0.9 },
          "cursor": { "red": 0.15, "green": 0.35, "blue": 1.4 },
          "claude-code": { "red": 0.28, "green": 0.92, "blue": 0.52 }
        }
        """
        defaults.set(try XCTUnwrap(stored.data(using: .utf8)), forKey: FlyByPreferencesStore.Keys.sourceAccentColors)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.sourceAccentColors, [.claudeCode: validCLIColor])
    }

    func testPreferencesInitializerFiltersDisplayUnsafeSourceAccentColors() {
        let safeColor = FlightVisualColor(red: 0.2, green: 0.4, blue: 0.8)
        let preferences = FlyByPreferences(
            sourceAccentColors: [
                .codex: FlightVisualColor(red: -0.2, green: 0.4, blue: 0.8),
                .cursor: FlightVisualColor(red: 0.2, green: 0.4, blue: 1.2),
                .claudeCode: safeColor,
                .menuBar: FlightVisualColor(red: 1, green: 0, blue: 0)
            ]
        )

        XCTAssertEqual(preferences.sourceAccentColors, [.claudeCode: safeColor])
    }

    func testClearingSourceAccentColorsPreservesOtherPreferences() {
        let preferences = FlyByPreferences(
            port: 7878,
            isMonitoring: false,
            presentationSettings: FlightPresentationSettings(speed: 72, scale: .large),
            strictSystemSafety: true,
            sourceAccentColors: [
                .codex: FlightVisualColor(red: 0.12, green: 0.95, blue: 0.62),
                .cli: FlightVisualColor(red: 0.28, green: 0.92, blue: 0.52)
            ],
            language: .english,
            timerSettings: FlightTimerSettings(focusMinutes: 50, breakMinutes: 10, pomodoro: true)
        )

        let cleared = preferences.clearingSourceAccentColors()

        XCTAssertEqual(cleared.port, preferences.port)
        XCTAssertEqual(cleared.isMonitoring, preferences.isMonitoring)
        XCTAssertEqual(cleared.presentationSettings, preferences.presentationSettings)
        XCTAssertEqual(cleared.strictSystemSafety, preferences.strictSystemSafety)
        XCTAssertEqual(cleared.sourceAccentColors, [:])
        XCTAssertEqual(cleared.language, preferences.language)
        XCTAssertEqual(cleared.timerSettings, preferences.timerSettings)
    }

    func testInvalidStoredValuesFallBackToSafeDefaults() {
        let defaults = makeDefaults()
        defaults.set(0, forKey: FlyByPreferencesStore.Keys.port)
        defaults.set("Huge", forKey: FlyByPreferencesStore.Keys.scale)
        defaults.set(140, forKey: FlyByPreferencesStore.Keys.speed)
        defaults.set(true, forKey: FlyByPreferencesStore.Keys.strictSystemSafety)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.port, 9999)
        XCTAssertEqual(preferences.presentationSettings.speed, 100)
        XCTAssertEqual(preferences.presentationSettings.scale, .medium)
        XCTAssertTrue(preferences.strictSystemSafety)
    }

    func testStoredPrivilegedPortsFallBackToDefaultUnprivilegedPort() {
        XCTAssertFalse(FlyByPortPolicy.isAllowed(1023))
        XCTAssertTrue(FlyByPortPolicy.isAllowed(1024))
        XCTAssertTrue(FlyByPortPolicy.isAllowed(9999))

        let defaults = makeDefaults()
        defaults.set(1023, forKey: FlyByPreferencesStore.Keys.port)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.port, FlyByPortPolicy.defaultPort)
    }

    func testStoredNegativePortsFallBackToDefaultInsteadOfCrashingOnLaunch() {
        let defaults = makeDefaults()
        defaults.set(-1, forKey: FlyByPreferencesStore.Keys.port)

        let preferences = FlyByPreferencesStore(defaults: defaults).load()

        XCTAssertEqual(preferences.port, FlyByPortPolicy.defaultPort)
    }

    func testSavesAndLoadsLanguagePreferenceWithSafeDefaults() {
        let defaults = makeDefaults()
        let store = FlyByPreferencesStore(defaults: defaults)

        // Absent preference follows the system language.
        XCTAssertEqual(store.load().language, .system)

        // An explicit override round-trips across store instances.
        store.save(FlyByPreferences(language: .chinese))
        XCTAssertEqual(FlyByPreferencesStore(defaults: defaults).load().language, .chinese)

        // An unrecognized stored value falls back to system instead of crashing.
        defaults.set("klingon", forKey: FlyByPreferencesStore.Keys.language)
        XCTAssertEqual(FlyByPreferencesStore(defaults: defaults).load().language, .system)
    }

    func testSavesAndLoadsTimerSettingsWithSafeDefaults() {
        let defaults = makeDefaults()
        let store = FlyByPreferencesStore(defaults: defaults)

        // Absent preference uses the product defaults (25/5, one-shot).
        XCTAssertEqual(store.load().timerSettings, FlightTimerSettings())

        // An explicit choice round-trips across store instances.
        store.save(FlyByPreferences(timerSettings: FlightTimerSettings(focusMinutes: 50, breakMinutes: 10, pomodoro: true)))
        XCTAssertEqual(
            FlyByPreferencesStore(defaults: defaults).load().timerSettings,
            FlightTimerSettings(focusMinutes: 50, breakMinutes: 10, pomodoro: true)
        )

        // A non-positive stored duration clamps to a safe minimum, never a zero-length timer.
        defaults.set(0, forKey: FlyByPreferencesStore.Keys.timerFocusMinutes)
        XCTAssertEqual(FlyByPreferencesStore(defaults: defaults).load().timerSettings.focusMinutes, 1)
    }

    func testSavesAndLoadsTimerCustomLabel() {
        let defaults = makeDefaults()
        let store = FlyByPreferencesStore(defaults: defaults)

        // Absent label = nil (old users have no key).
        XCTAssertNil(store.load().timerSettings.customLabel)

        // A non-empty label round-trips across store instances.
        store.save(FlyByPreferences(timerSettings: FlightTimerSettings(customLabel: "学习 3 小时")))
        XCTAssertEqual(FlyByPreferencesStore(defaults: defaults).load().timerSettings.customLabel, "学习 3 小时")

        // A blank stored label loads as nil (falls back to the default banner copy).
        defaults.set("   ", forKey: FlyByPreferencesStore.Keys.timerCustomLabel)
        XCTAssertNil(FlyByPreferencesStore(defaults: defaults).load().timerSettings.customLabel)

        // Clearing the label removes the key so it no longer round-trips.
        store.save(FlyByPreferences(timerSettings: FlightTimerSettings(customLabel: nil)))
        XCTAssertNil(FlyByPreferencesStore(defaults: defaults).load().timerSettings.customLabel)
    }

    private func makeStore() -> FlyByPreferencesStore {
        FlyByPreferencesStore(defaults: makeDefaults())
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "app.flyby.tests.preferences.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private func boolPreference(named name: String, in preferences: FlyByPreferences) -> Bool? {
        Mirror(reflecting: preferences).children.first { $0.label == name }?.value as? Bool
    }
}
