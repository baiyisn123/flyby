import XCTest
@testable import FlyByCore

final class TriggerParserTests: XCTestCase {
    func testParsesLocalFlyURLWithMessageAndSkin() throws {
        let url = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=%E6%89%93%E5%8C%85%E6%88%90%E5%8A%9F&skin=rocket"))

        let request = try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)

        XCTAssertEqual(request.message, "打包成功")
        XCTAssertEqual(request.skin, .rocket)
        XCTAssertEqual(request.source, .webhook)
    }

    func testRejectsHTTPSWebhookURLsBecauseFlyByLocalhostTriggersArePlainHTTPOnly() throws {
        let url = try XCTUnwrap(URL(string: "https://localhost:9999/fly?msg=Done&skin=rocket"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)) { error in
            XCTAssertEqual(error as? FlightTriggerParserError, .unsupportedScheme("https"))
        }
    }

    func testDefaultsMissingMessageAndSkin() throws {
        let url = try XCTUnwrap(URL(string: "flyby://fly"))

        let request = try FlightTriggerParser.parse(url: url)

        XCTAssertEqual(request.message, "Task completed")
        XCTAssertEqual(request.skin, .airplane)
        XCTAssertEqual(request.source, .urlScheme)
    }

    func testParsesMinimalQueryOnlyURLSchemeTrigger() throws {
        let url = try XCTUnwrap(URL(string: "flyby:?msg=Done&skin=rocket"))

        let request = try FlightTriggerParser.parse(url: url)

        XCTAssertEqual(request.message, "Done")
        XCTAssertEqual(request.skin, .rocket)
        XCTAssertEqual(request.source, .urlScheme)
    }

    func testParsesFormStylePlusAsSpaceWhilePreservingEncodedPlusSigns() throws {
        let webhookURL = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Build+Success&skin=rocket"))
        let urlSchemeURL = try XCTUnwrap(URL(string: "flyby://fly?msg=C%2B%2B+Build&skin=airplane"))

        let webhookRequest = try FlightTriggerParser.parse(url: webhookURL, expectedWebhookPort: 9999)
        let urlSchemeRequest = try FlightTriggerParser.parse(url: urlSchemeURL)

        XCTAssertEqual(webhookRequest.message, "Build Success")
        XCTAssertEqual(webhookRequest.skin, .rocket)
        XCTAssertEqual(urlSchemeRequest.message, "C++ Build")
        XCTAssertEqual(urlSchemeRequest.skin, .airplane)
    }

    func testParsesExternalWebhookSourceLabelsForToolDiagnostics() throws {
        let cases: [(String, FlightSource)] = [
            ("cli", .cli),
            ("cursor", .cursor),
            ("vscode", .vscode),
            ("claude", .claude),
            ("codex", .codex),
            ("claude-code", .claudeCode),
            ("claudecode", .claudeCode),
            ("claude_code", .claudeCode)
        ]

        for (sourceValue, expectedSource) in cases {
            let url = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=rocket&source=\(sourceValue)"))

            let request = try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)

            XCTAssertEqual(request.source, expectedSource)
        }
    }

    func testParsesExternalURLSchemeSourceLabelsForToolDiagnostics() throws {
        let cases: [(String, FlightSource)] = [
            ("codex", .codex),
            ("claudecode", .claudeCode),
            ("cursor", .cursor)
        ]

        for (sourceValue, expectedSource) in cases {
            let url = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin=rocket&source=\(sourceValue)"))

            let request = try FlightTriggerParser.parse(url: url)

            XCTAssertEqual(request.source, expectedSource)
        }
    }

    func testParsesHumanReadableExternalSourceAliasesForToolDiagnostics() throws {
        let cases: [(String, FlightSource)] = [
            ("Claude+Code", .claudeCode),
            ("VS+Code", .vscode)
        ]

        for (sourceValue, expectedSource) in cases {
            let url = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=rocket&source=\(sourceValue)"))

            let request = try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)

            XCTAssertEqual(request.source, expectedSource)
        }
    }

    func testRejectsInvalidExternalSourceLabelsInsteadOfSilentlyFallingBack() throws {
        let webhookURL = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=rocket&source=slack"))
        let urlSchemeURL = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin=rocket&source=slack"))

        for url in [webhookURL, urlSchemeURL] {
            XCTAssertThrowsError(try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)) { error in
                XCTAssertEqual(error.localizedDescription, "Unsupported source: slack.")
            }
        }
    }

    func testDiagnosticSourcePreservesValidToolLabelsEvenWhenTriggerIsRejected() throws {
        let invalidSkinWebhook = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=dragon&source=codex"))
        let invalidPathURLScheme = try XCTUnwrap(URL(string: "flyby://fly/extra?msg=Done&skin=rocket&source=claude-code"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: invalidSkinWebhook, expectedWebhookPort: 9999))
        XCTAssertThrowsError(try FlightTriggerParser.parse(url: invalidPathURLScheme))

        XCTAssertEqual(FlightTriggerParser.diagnosticSource(for: invalidSkinWebhook), .codex)
        XCTAssertEqual(FlightTriggerParser.diagnosticSource(for: invalidPathURLScheme), .claudeCode)
    }

    func testDiagnosticSourceFallsBackToTransportWhenRejectedTriggerSourceIsMissingOrUnsafe() throws {
        let invalidSourceWebhook = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=rocket&source=slack"))
        let duplicateSourceURLScheme = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin=rocket&source=codex&source=claude"))
        let noSourceURLScheme = try XCTUnwrap(URL(string: "flyby://fly/extra?msg=Done&skin=rocket"))

        XCTAssertEqual(FlightTriggerParser.diagnosticSource(for: invalidSourceWebhook), .webhook)
        XCTAssertEqual(FlightTriggerParser.diagnosticSource(for: duplicateSourceURLScheme), .urlScheme)
        XCTAssertEqual(FlightTriggerParser.diagnosticSource(for: noSourceURLScheme), .urlScheme)
    }

    func testDefaultsEmptySkinQueryValueInsteadOfRejectingTrigger() throws {
        let urlSchemeURL = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin="))
        let webhookURL = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=%20%20"))

        let urlSchemeRequest = try FlightTriggerParser.parse(url: urlSchemeURL)
        let webhookRequest = try FlightTriggerParser.parse(url: webhookURL)

        XCTAssertEqual(urlSchemeRequest.skin, .airplane)
        XCTAssertEqual(urlSchemeRequest.source, .urlScheme)
        XCTAssertEqual(webhookRequest.skin, .airplane)
        XCTAssertEqual(webhookRequest.source, .webhook)
    }

    func testRejectsInvalidSkinInsteadOfSilentlyLaunchingDefaultAircraft() throws {
        let urlSchemeURL = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin=dragon"))
        let webhookURL = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=confetti"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: urlSchemeURL)) { error in
            XCTAssertEqual(error as? FlightTriggerParserError, .unsupportedSkin("dragon"))
        }
        XCTAssertThrowsError(try FlightTriggerParser.parse(url: webhookURL)) { error in
            XCTAssertEqual(error as? FlightTriggerParserError, .unsupportedSkin("confetti"))
        }
    }

    func testRejectsDuplicateSemanticQueryItemsInsteadOfChoosingFirstValue() throws {
        let duplicateSkin = try XCTUnwrap(URL(string: "flyby://fly?msg=Done&skin=rocket&skin=dragon"))
        let duplicateMessage = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&MSG=Again&skin=rocket"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: duplicateSkin)) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate trigger query item: skin.")
        }
        XCTAssertThrowsError(try FlightTriggerParser.parse(url: duplicateMessage)) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate trigger query item: msg.")
        }
    }

    func testRejectsWebhookURLsWithMissingOrMismatchedPortsWhenExpectedPortIsProvided() throws {
        let missingPort = try XCTUnwrap(URL(string: "http://localhost/fly?msg=Nope&skin=rocket"))
        let mismatchedPort = try XCTUnwrap(URL(string: "http://localhost:7878/fly?msg=Nope&skin=rocket"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: missingPort, expectedWebhookPort: 9999)) { error in
            XCTAssertEqual(error.localizedDescription, "Unsupported webhook port. Expected 9999.")
        }
        XCTAssertThrowsError(try FlightTriggerParser.parse(url: mismatchedPort, expectedWebhookPort: 9999)) { error in
            XCTAssertEqual(error.localizedDescription, "Unsupported webhook port: 7878. Expected 9999.")
        }
    }

    func testParserErrorsProvideReadableDiagnosticMessagesForBlockedLogs() {
        XCTAssertEqual(
            FlightTriggerParserError.malformedURLString.localizedDescription,
            "Malformed trigger URL."
        )
        XCTAssertEqual(
            FlightTriggerParserError.unsupportedSkin("dragon").localizedDescription,
            "Unsupported skin: dragon."
        )
        XCTAssertEqual(
            FlightTriggerParserError.unsupportedSource("slack").localizedDescription,
            "Unsupported source: slack."
        )
        XCTAssertEqual(
            FlightTriggerParserError.unsupportedEndpoint("fly/extra").localizedDescription,
            "Unsupported trigger endpoint: fly/extra."
        )
        XCTAssertEqual(
            FlightTriggerParserError.unsupportedScheme("ftp").localizedDescription,
            "Unsupported trigger scheme: ftp."
        )
        XCTAssertEqual(
            FlightTriggerParserError.duplicateQueryItem("skin").localizedDescription,
            "Duplicate trigger query item: skin."
        )
        XCTAssertEqual(
            FlightTriggerParserError.unsupportedWebhookPort(7878, expected: 9999).localizedDescription,
            "Unsupported webhook port: 7878. Expected 9999."
        )
    }

    func testTriggerRejectionDiagnosticSanitizesRejectedURLBeforeLogging() throws {
        let urls = [
            try XCTUnwrap(URL(string: "http://example.com/fly?msg=Secret&skin=rocket#frag")),
            try XCTUnwrap(URL(string: "flyby://fly/extra?msg=Secret&skin=rocket")),
            try XCTUnwrap(URL(string: "http://token@localhost:9999/fly?msg=Secret&skin=rocket"))
        ]

        for url in urls {
            XCTAssertThrowsError(try FlightTriggerParser.parse(url: url, expectedWebhookPort: 9999)) { error in
                let message = FlightTriggerRejectionDiagnostic.message(
                    urlString: url.absoluteString,
                    error: error
                )

                XCTAssertTrue(message.hasPrefix("Rejected malformed trigger:"))
                XCTAssertFalse(message.contains("Secret"))
                XCTAssertFalse(message.contains("token"))
                XCTAssertFalse(message.contains("skin=rocket"))
                XCTAssertFalse(message.contains("#frag"))
            }
        }
    }

    func testTriggerRejectionDiagnosticSanitizesInvalidURLStringsBeforeLogging() {
        let message = FlightTriggerRejectionDiagnostic.message(
            urlString: "http://localhost:9999/fly?msg=Secret token&skin=rocket\nbad",
            error: FlightTriggerParserError.malformedURLString
        )

        XCTAssertEqual(message, "Rejected malformed trigger: Malformed trigger URL.")
        XCTAssertFalse(message.contains("Secret"))
        XCTAssertFalse(message.contains("token"))
        XCTAssertFalse(message.contains("skin=rocket"))
        XCTAssertFalse(message.contains("bad"))
    }

    func testRejectsUnsupportedURLSchemeEndpointsAndExtraPaths() throws {
        let extraPath = try XCTUnwrap(URL(string: "flyby://fly/extra?msg=Nope&skin=rocket"))
        let unsupportedPath = try XCTUnwrap(URL(string: "flyby:///launch?msg=Nope&skin=rocket"))

        XCTAssertThrowsError(try FlightTriggerParser.parse(url: extraPath)) { error in
            XCTAssertEqual(error as? FlightTriggerParserError, .unsupportedEndpoint("fly/extra"))
        }
        XCTAssertThrowsError(try FlightTriggerParser.parse(url: unsupportedPath)) { error in
            XCTAssertEqual(error as? FlightTriggerParserError, .unsupportedEndpoint("launch"))
        }
    }

    func testRejectsTriggerURLsWithUserInfoOrFragmentsUsingSanitizedDiagnostics() throws {
        let urlSchemeWithUserInfo = try XCTUnwrap(URL(string: "flyby://token@fly?msg=Nope&skin=rocket"))
        let urlSchemeWithFragment = try XCTUnwrap(URL(string: "flyby://fly?msg=Nope&skin=rocket#ignored"))
        let webhookWithUserInfo = try XCTUnwrap(URL(string: "http://token@localhost:9999/fly?msg=Nope&skin=rocket"))
        let webhookWithFragment = try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Nope&skin=rocket#ignored"))

        for url in [urlSchemeWithUserInfo, urlSchemeWithFragment, webhookWithUserInfo, webhookWithFragment] {
            XCTAssertThrowsError(try FlightTriggerParser.parse(url: url)) { error in
                XCTAssertEqual(error.localizedDescription, "Unsupported trigger URL contains userinfo or fragment.")
                XCTAssertFalse(error.localizedDescription.contains("token"))
                XCTAssertFalse(error.localizedDescription.contains("ignored"))
            }
        }
    }
}
