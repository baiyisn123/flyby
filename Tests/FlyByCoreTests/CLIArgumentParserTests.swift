import XCTest
@testable import FlyByCore

final class CLIArgumentParserTests: XCTestCase {
    func testCodexNotifyParserBuildsRocketTriggerForAgentTurnComplete() {
        let json = #"{"type":"agent-turn-complete","last-assistant-message":"Refactored the auth module","turn-id":"t1"}"#
        let command = CodexNotifyParser.command(fromEventJSON: json, port: 7878)

        XCTAssertEqual(command?.request.skin, .rocket)
        XCTAssertEqual(command?.request.source, .codex)
        XCTAssertEqual(command?.request.message, "Refactored the auth module")
        XCTAssertEqual(command?.port, 7878)
    }

    func testCodexNotifySkipsNonCompletionAndUnparseableEvents() {
        XCTAssertNil(CodexNotifyParser.command(fromEventJSON: #"{"type":"session-start"}"#))
        XCTAssertNil(CodexNotifyParser.command(fromEventJSON: "not json at all"))
        XCTAssertNil(CodexNotifyParser.command(fromEventJSON: ""))
    }

    func testCodexNotifyUsesFallbackBannerWhenNoAssistantMessage() {
        let command = CodexNotifyParser.command(fromEventJSON: #"{"type":"agent-turn-complete"}"#)

        XCTAssertEqual(command?.request.source, .codex)
        XCTAssertEqual(command?.request.skin, .rocket)
        XCTAssertFalse(command?.request.message.isEmpty ?? true)
    }

    func testParsesShortMessageAndSkin() throws {
        let command = try CLIArgumentParser.parse(["flyby", "-m", "Build Success", "--skin", "rocket"])

        XCTAssertEqual(command.request.message, "Build Success")
        XCTAssertEqual(command.request.skin, .rocket)
        XCTAssertEqual(command.request.source, .cli)
        XCTAssertEqual(command.port, 9999)
    }

    func testTrimsWhitespaceAroundMessageValuesForBannerParityWithWebhookTriggers() throws {
        let separatedCommand = try CLIArgumentParser.parse(["flyby", "--msg", "  Build Success  "])
        let equalsCommand = try CLIArgumentParser.parse(["flyby", "--message=  Model Ready  "])

        XCTAssertEqual(separatedCommand.request.message, "Build Success")
        XCTAssertEqual(equalsCommand.request.message, "Model Ready")
    }

    func testParsesLongMessageSkinAndPort() throws {
        let command = try CLIArgumentParser.parse(["flyby", "--msg", "Done", "--skin", "ufo", "--port", "7878"])

        XCTAssertEqual(command.request.message, "Done")
        XCTAssertEqual(command.request.skin, .ufo)
        XCTAssertEqual(command.port, 7878)
    }

    func testTrimsWhitespaceAroundSeparatedSkinAndPortValuesForShellErgonomics() throws {
        let command = try CLIArgumentParser.parse(["flyby", "--skin", " rocket ", "--port", " 7878 "])

        XCTAssertEqual(command.request.skin, .rocket)
        XCTAssertEqual(command.port, 7878)
    }

    func testParsesEqualsStyleLongOptionsForShellAndScriptErgonomics() throws {
        let command = try CLIArgumentParser.parse([
            "flyby",
            "--msg=Build Success",
            "--skin=rocket",
            "--port=7878"
        ])

        XCTAssertEqual(command.request.message, "Build Success")
        XCTAssertEqual(command.request.skin, .rocket)
        XCTAssertEqual(command.request.source, .cli)
        XCTAssertEqual(command.port, 7878)
    }

    func testParsesSourceForToolSpecificIntegrations() throws {
        let command = try CLIArgumentParser.parse([
            "flyby",
            "--msg",
            "Codex finished",
            "--skin",
            "rocket",
            "--source",
            "codex"
        ])

        XCTAssertEqual(command.request.message, "Codex finished")
        XCTAssertEqual(command.request.skin, .rocket)
        XCTAssertEqual(command.request.source, .codex)
        XCTAssertEqual(command.port, 9999)
    }

    func testParsesEqualsStyleSourceAliasesForClaudeCode() throws {
        let compact = try CLIArgumentParser.parse(["flyby", "--source=claudecode"])
        let underscored = try CLIArgumentParser.parse(["flyby", "--source=claude_code"])

        XCTAssertEqual(compact.request.source, .claudeCode)
        XCTAssertEqual(underscored.request.source, .claudeCode)
    }

    func testParsesHumanReadableSourceAliasesForToolSpecificIntegrations() throws {
        let claudeCode = try CLIArgumentParser.parse(["flyby", "--source", "Claude Code"])
        let vsCode = try CLIArgumentParser.parse(["flyby", "--source=VS Code"])

        XCTAssertEqual(claudeCode.request.source, .claudeCode)
        XCTAssertEqual(vsCode.request.source, .vscode)
    }

    func testDefaultsMessageAndSkin() throws {
        let command = try CLIArgumentParser.parse(["flyby"])

        XCTAssertEqual(command.request.message, "Task completed")
        XCTAssertEqual(command.request.skin, .airplane)
        XCTAssertEqual(command.port, 9999)
    }

    func testIgnoresExecutablePathAsFirstArgument() throws {
        let command = try CLIArgumentParser.parse([
            "/Applications/FlyBy.app/Contents/MacOS/flyby",
            "--msg",
            "Build Success",
            "--skin",
            "rocket"
        ])

        XCTAssertEqual(command.request.message, "Build Success")
        XCTAssertEqual(command.request.skin, .rocket)
        XCTAssertEqual(command.port, 9999)
    }

    func testRejectsInvalidPort() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "nope"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidPort("nope"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "0"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidPort("0"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "1023"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidPort("1023"))
        }
    }

    func testRejectsOptionLookingTokensAsMissingValuesForValueOptions() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--msg", "--skin", "rocket"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--msg"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--msg", "--skin=rocket"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--msg"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin", "--port", "9999"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--skin"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin", "--port=9999"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--skin"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "--msg", "Done"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--port"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "--msg=Done"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--port"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source", "--skin", "rocket"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--source"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source", "--skin=rocket"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--source"))
        }
    }

    func testRejectsEmptyEqualsStyleValuesAsMissingValuesForRequiredOptions() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin="])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--skin"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port="])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--port"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source="])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--source"))
        }
    }

    func testRejectsBlankSeparatedValuesAsMissingValuesForRequiredOptions() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin", "  "])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--skin"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "  "])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--port"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source", "  "])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .missingValue("--source"))
        }
    }

    func testRejectsInvalidSkinInsteadOfSilentlyLaunchingDefaultAircraft() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin", "dragon"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidSkin("dragon"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin=confetti"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidSkin("confetti"))
        }
    }

    func testRejectsInvalidSourceInsteadOfSilentlyStampingCLI() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source", "terminal"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidSource("terminal"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source=slack"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .invalidSource("slack"))
        }
    }

    func testRejectsDuplicateSemanticOptionsInsteadOfLettingLaterValuesWin() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--msg", "First", "--message", "Second"])) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate option: --msg.")
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--skin", "rocket", "--skin=ufo"])) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate option: --skin.")
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--port", "9999", "-p", "7878"])) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate option: --port.")
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--source", "codex", "--source=claude-code"])) { error in
            XCTAssertEqual(error.localizedDescription, "Duplicate option: --source.")
        }
    }

    func testRejectsUnknownOptionsAndUnexpectedArguments() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--mssg", "Done"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .unknownArgument("--mssg"))
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "Build Success"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .unknownArgument("Build Success"))
        }
    }

    func testHelpRequestStopsBeforeCreatingTriggerCommand() {
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "--help"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .helpRequested)
        }
        XCTAssertThrowsError(try CLIArgumentParser.parse(["flyby", "-h"])) { error in
            XCTAssertEqual(error as? CLIArgumentParserError, .helpRequested)
        }
        XCTAssertTrue(CLIArgumentParser.usage.contains("Usage: flyby"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("--skin airplane|rocket|ufo"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("[--source codex]"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("--skin=rocket"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("--port=9999"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("--source cli|codex|cursor|vscode|claude|claude-code"))
        XCTAssertTrue(CLIArgumentParser.usage.contains("--source=codex"))
    }

    func testTriggerURLUsesNumericLoopbackAddressAndPreservesPayloadQuery() throws {
        let command = try CLIArgumentParser.parse(["flyby", "--msg", "Build Success", "--skin", "rocket", "--port", "9999", "--source", "codex"])
        let url = try CLITriggerURLFactory.url(for: command)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        XCTAssertEqual(components.scheme, "http")
        XCTAssertEqual(components.host, "127.0.0.1")
        XCTAssertEqual(components.port, 9999)
        XCTAssertEqual(components.path, "/fly")
        XCTAssertEqual(components.queryItems?.first { $0.name == "msg" }?.value, "Build Success")
        XCTAssertEqual(components.queryItems?.first { $0.name == "skin" }?.value, "rocket")
        XCTAssertEqual(components.queryItems?.first { $0.name == "source" }?.value, "codex")
    }

    func testTriggerURLRoundTripsThroughAppParserAsCLISource() throws {
        let command = try CLIArgumentParser.parse(["flyby", "--msg", "Build Success", "--skin", "rocket", "--port", "9999", "--source=claude-code"])
        let url = try CLITriggerURLFactory.url(for: command)

        let request = try FlightTriggerParser.parse(url: url, expectedWebhookPort: command.port)

        XCTAssertEqual(request.message, "Build Success")
        XCTAssertEqual(request.skin, .rocket)
        XCTAssertEqual(request.source, .claudeCode)
    }
}
