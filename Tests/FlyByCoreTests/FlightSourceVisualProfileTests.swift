import XCTest
@testable import FlyByCore

final class FlightSourceVisualProfileTests: XCTestCase {
    func testGenericSourcesKeepPrototypeSkinAccentColors() {
        XCTAssertEqual(AircraftSkin.airplane.defaultAccentColor, .paperPlaneGreen)
        XCTAssertEqual(AircraftSkin.rocket.defaultAccentColor, .rocketOrange)
        XCTAssertEqual(AircraftSkin.ufo.defaultAccentColor, .ufoCyan)

        let menuPayload = FlightPayload(
            message: "Menu launch",
            skin: .rocket,
            source: .menuBar,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        XCTAssertEqual(menuPayload.bannerAccentColor, .rocketOrange)
    }

    func testExternalToolSourcesExposeStableAccentProfilesForFutureToolColors() {
        let expectedCLIGreen = FlightVisualColor(red: 0.28, green: 0.92, blue: 0.52)

        XCTAssertEqual(FlightSource.codex.visualProfile.accentColor, .codexBlue)
        XCTAssertEqual(FlightSource.cursor.visualProfile.accentColor, .cursorAmber)
        XCTAssertEqual(FlightSource.vscode.visualProfile.accentColor, .vscodeBlue)
        XCTAssertEqual(FlightSource.claude.visualProfile.accentColor, .claudeViolet)
        XCTAssertEqual(FlightSource.claudeCode.visualProfile.accentColor, .claudeCodeCoral)
        XCTAssertEqual(FlightSource.cli.visualProfile.accentColor, expectedCLIGreen)

        let codexPayload = FlightPayload(
            message: "Codex finished",
            skin: .rocket,
            source: .codex,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        XCTAssertEqual(codexPayload.bannerAccentColor, .codexBlue)

        let cliPayload = FlightPayload(
            message: "Terminal finished",
            skin: .rocket,
            source: .cli,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        XCTAssertEqual(cliPayload.bannerAccentColor, expectedCLIGreen)
    }

    func testPayloadAircraftAccentColorMatchesSourceProfileWithoutChangingGenericSkins() {
        let codexPayload = FlightPayload(
            message: "Codex finished",
            skin: .rocket,
            source: .codex,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        let menuPayload = FlightPayload(
            message: "Menu launch",
            skin: .rocket,
            source: .menuBar,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        XCTAssertEqual(codexPayload.aircraftAccentColor, .codexBlue)
        XCTAssertEqual(menuPayload.aircraftAccentColor, .rocketOrange)
    }

    func testCustomSourceAccentOverridesStableToolProfileForPayloadAndBanner() {
        let customCodexGreen = FlightVisualColor(red: 0.12, green: 0.95, blue: 0.62)
        let codexPayload = FlightPayload(
            message: "Codex finished",
            skin: .rocket,
            source: .codex,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0),
            sourceAccentColorOverride: customCodexGreen
        )

        XCTAssertEqual(codexPayload.bannerAccentColor, customCodexGreen)
        XCTAssertEqual(codexPayload.aircraftAccentColor, customCodexGreen)
    }

    func testDisplayUnsafeSourceAccentOverridesFallBackToStableToolProfile() {
        let displayUnsafeColor = FlightVisualColor(red: -0.2, green: 0.95, blue: 0.62)
        let codexPayload = FlightPayload(
            message: "Codex finished",
            skin: .rocket,
            source: .codex,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date(timeIntervalSince1970: 0),
            sourceAccentColorOverride: displayUnsafeColor
        )

        XCTAssertNil(codexPayload.sourceAccentColorOverride)
        XCTAssertEqual(codexPayload.bannerAccentColor, .codexBlue)
        XCTAssertEqual(codexPayload.aircraftAccentColor, .codexBlue)
    }

    func testTransportSourcesDoNotOverridePrototypeSkinAccentColors() {
        for source in [FlightSource.webhook, .urlScheme, .menuBar, .unknown] {
            XCTAssertNil(source.visualProfile.accentColor)
        }
    }

    func testLogEntriesExposeSourceAccentForConsoleBadges() {
        let expectedCLIGreen = FlightVisualColor(red: 0.28, green: 0.92, blue: 0.52)
        let codexLog = FlightLogEntry(
            message: "Codex finished",
            skin: .rocket,
            status: .success,
            source: .codex
        )

        let webhookLog = FlightLogEntry(
            message: "Webhook received",
            skin: .airplane,
            status: .success,
            source: .webhook
        )
        let cliLog = FlightLogEntry(
            message: "Terminal finished",
            skin: .rocket,
            status: .success,
            source: .cli
        )

        XCTAssertEqual(codexLog.sourceAccentColor, .codexBlue)
        XCTAssertEqual(cliLog.sourceAccentColor, expectedCLIGreen)
        XCTAssertNil(webhookLog.sourceAccentColor)
    }
}
