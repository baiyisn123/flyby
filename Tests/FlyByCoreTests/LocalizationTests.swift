import XCTest
@testable import FlyByCore

final class LocalizationTests: XCTestCase {
    // MARK: LanguageResolver

    func testExplicitPreferenceOverridesSystemLanguage() {
        XCTAssertEqual(LanguageResolver.resolve(.chinese, systemLanguageCode: "en"), .chinese)
        XCTAssertEqual(LanguageResolver.resolve(.english, systemLanguageCode: "zh-Hans"), .english)
    }

    func testSystemPreferenceFollowsSystemLanguageCode() {
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "zh"), .chinese)
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "zh-Hans"), .chinese)
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "zh-Hant-TW"), .chinese)
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "ZH"), .chinese, "should be case-insensitive")
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "en"), .english)
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "en-US"), .english)
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: "fr"), .english, "non-zh falls back to English")
        XCTAssertEqual(LanguageResolver.resolve(.system, systemLanguageCode: ""), .english, "empty falls back to English")
    }

    func testAppLanguageRoundTripsThroughCodableForEveryCase() throws {
        for language in AppLanguage.allCases {
            let data = try JSONEncoder().encode(language)
            XCTAssertEqual(try JSONDecoder().decode(AppLanguage.self, from: data), language)
        }
    }

    // MARK: LocalizationCatalog

    func testEveryCatalogEntryHasNonEmptyCopyInBothLanguages() {
        for (key, entry) in LocalizationCatalog.entries {
            XCTAssertFalse(
                entry.zh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                "zh copy is empty for \(key)"
            )
            XCTAssertFalse(
                entry.en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                "en copy is empty for \(key)"
            )
        }
    }

    func testCatalogFormatPlaceholderCountsMatchAcrossLanguages() {
        func placeholderCount(_ value: String) -> Int {
            ["%@", "%d", "%lld", "%ld", "%f"].reduce(0) { count, token in
                count + value.components(separatedBy: token).count - 1
            }
        }
        for (key, entry) in LocalizationCatalog.entries {
            XCTAssertEqual(
                placeholderCount(entry.zh),
                placeholderCount(entry.en),
                "format placeholder mismatch for \(key)"
            )
        }
    }

    func testFormatFillsArgumentsAndResolvesByLanguage() {
        XCTAssertEqual(
            LocalizationCatalog.format("settings.sourceColors.item.a11yLabel", for: .english, "Cursor"),
            "Cursor source color"
        )
        XCTAssertEqual(
            LocalizationCatalog.format("settings.sourceColors.item.a11yLabel", for: .chinese, "Cursor"),
            "Cursor 来源配色"
        )
        XCTAssertEqual(
            LocalizationCatalog.format("settings.sourceColors.resetAll.value.count", for: .english, 3),
            "3 custom colors"
        )
        XCTAssertEqual(
            LocalizationCatalog.format("console.history.totalFlights", for: .english, 12),
            "12 flights"
        )
        XCTAssertEqual(
            LocalizationCatalog.format("console.history.streak", for: .english, 3),
            "3 day streak"
        )
    }

    func testTextResolvesByLanguageAndFallsBackToKey() {
        XCTAssertEqual(LocalizationCatalog.text("flight.status.success", for: .chinese), "成功")
        XCTAssertEqual(LocalizationCatalog.text("flight.status.success", for: .english), "Success")
        XCTAssertEqual(LocalizationCatalog.text("palette.launch.title", for: .chinese), "发射航班")
        XCTAssertEqual(LocalizationCatalog.text("console.history.today", for: .english), "Today")
        XCTAssertEqual(LocalizationCatalog.text("console.history.empty.title", for: .english), "No flights yet")
        XCTAssertEqual(LocalizationCatalog.text("console.history.empty.subtitle", for: .english), "Send a test flight to see one here.")
        XCTAssertEqual(LocalizationCatalog.text("console.history.milestones", for: .english), "Milestones")
        XCTAssertEqual(LocalizationCatalog.text("console.history.clear", for: .english), "Clear History")
        XCTAssertEqual(LocalizationCatalog.text("console.settings.general", for: .english), "General")
        XCTAssertEqual(LocalizationCatalog.text("console.settings.appearance", for: .english), "Appearance")
        XCTAssertEqual(LocalizationCatalog.text("console.settings.advanced", for: .english), "Advanced")
        XCTAssertEqual(LocalizationCatalog.text("console.settings.fullSettings", for: .english), "Open Full Settings")
        XCTAssertEqual(LocalizationCatalog.text("nonexistent.key", for: .english), "nonexistent.key")
    }

    /// Guards the recurring regression where a redesign rewrites catalog entries
    /// with the English concept copy for BOTH languages, leaving Chinese mode
    /// showing English. Any content key whose zh == en must be deliberately
    /// allow-listed (brand / proper noun / technical token / language endonym /
    /// short nav or screen-title label intentionally kept in English).
    func testContentCopyIsTranslatedUnlessIntentionallyShared() {
        let allowedSame: Set<String> = [
            "settings.language.option.chinese",
            "settings.language.option.english",
            "menu.more.tools", "menu.more.launch", "menu.more.stats",
            "menu.statusItem.idle",
            "console.connect.source.claudeCode.title",
            "console.connect.source.cli.title",
            "console.connect.source.webhook.title",
            "console.connect.source.webhook.detail",
            "console.connect.source.shortcuts.title",
            "snippet.template.codex",
            "aircraft.skin.ufo",
            "timer.preset.short"
        ]
        for (key, entry) in LocalizationCatalog.entries where !allowedSame.contains(key) {
            XCTAssertNotEqual(
                entry.zh, entry.en,
                "zh and en are identical for '\(key)' — Chinese copy looks like an untranslated English placeholder. Translate the zh value, or add the key to allowedSame if sharing is intentional (brand / proper noun / technical token)."
            )
        }
    }
}
