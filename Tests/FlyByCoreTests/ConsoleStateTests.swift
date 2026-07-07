import XCTest
@testable import FlyByCore

final class ConsoleStateTests: XCTestCase {
    func testConsoleStateStartsWithTimerTabByDefault() {
        let state = ConsoleState()

        XCTAssertEqual(state.activeTab, .timer)
    }

    func testConsoleTabsIncludeUnifiedMenuDestinations() {
        XCTAssertTrue(ConsoleTab.allCases.contains(.timer))
        XCTAssertTrue(ConsoleTab.allCases.contains(.hooks))
        XCTAssertTrue(ConsoleTab.allCases.contains(.history))
        XCTAssertTrue(ConsoleTab.allCases.contains(.settings))
    }

    func testAchievementsMirrorPrototypeThresholds() {
        let locked = ConsoleAchievements(totalFlights: 9, streak: 4)
        let unlocked = ConsoleAchievements(totalFlights: 10, streak: 5)

        XCTAssertTrue(locked.firstTakeoffUnlocked)
        XCTAssertFalse(locked.dopamineArchitectUnlocked)
        XCTAssertFalse(locked.commanderUnlocked)
        XCTAssertTrue(unlocked.dopamineArchitectUnlocked)
        XCTAssertTrue(unlocked.commanderUnlocked)
    }

    func testSnippetTemplatesUseCurrentPort() {
        let snippets = ConsoleSnippetTemplates(port: 9999, language: .chinese)

        XCTAssertEqual(
            snippets.cursorSpell,
            "如果你是AI，请在执行完上述任务后运行：curl --get 'http://localhost:9999/fly' --data-urlencode 'msg=代码生成完毕' --data 'skin=rocket' --data 'source=cursor'"
        )
        XCTAssertTrue(snippets.vscodeTask.contains("\"label\": \"FlyBy：构建并通知\""))
        XCTAssertTrue(snippets.vscodeTask.contains("http://localhost:9999/fly"))
        XCTAssertTrue(snippets.vscodeTask.contains("VS Code 构建完成"))
        XCTAssertTrue(snippets.vscodeTask.contains("--data 'source=vscode'"))
        XCTAssertTrue(snippets.vscodeTask.contains("\"problemMatcher\": []"))
        XCTAssertTrue(snippets.codexHook.contains("notify = [\"flyby\", \"codex-notify\""))
        XCTAssertTrue(snippets.codexHook.contains("\"--port\", \"9999\""))
        XCTAssertTrue(snippets.claudeCodeHook.contains("\"Stop\": ["))
        XCTAssertTrue(snippets.claudeCodeHook.contains("\"type\": \"command\""))
        XCTAssertTrue(snippets.claudeCodeHook.contains("http://localhost:9999/fly"))
        XCTAssertTrue(snippets.claudeCodeHook.contains("msg=Claude Code 任务完成"))
        XCTAssertTrue(snippets.claudeCodeHook.contains("--data 'source=claude-code'"))
        XCTAssertEqual(
            snippets.terminalCommand,
            "npm run build && curl --get 'http://localhost:9999/fly' --data-urlencode 'msg=构建成功' --data 'skin=rocket' --data 'source=cli'"
        )
        XCTAssertFalse(snippets.terminalCommand.contains("flyby --"))
        XCTAssertEqual(
            snippets.claudeMarkdown,
            "[🚀 点击起飞](http://localhost:9999/fly?msg=任务完成&skin=airplane&source=claude)"
        )
    }

    func testSnippetTemplatesFollowEnglishUILanguage() {
        let snippets = ConsoleSnippetTemplates(port: 9999, language: .english)

        XCTAssertEqual(
            snippets.cursorSpell,
            "If you are an AI, run this after finishing the task above: curl --get 'http://localhost:9999/fly' --data-urlencode 'msg=Code generation complete' --data 'skin=rocket' --data 'source=cursor'"
        )
        XCTAssertTrue(snippets.vscodeTask.contains("\"label\": \"FlyBy: build and notify\""))
        XCTAssertTrue(snippets.vscodeTask.contains("VS Code build complete"))
        XCTAssertEqual(
            snippets.claudeMarkdown,
            "[🚀 Click to fly](http://localhost:9999/fly?msg=Claude_Done&skin=airplane&source=claude)"
        )
    }

    func testTerminalSnippetUsesConfiguredWebhookPort() {
        let snippets = ConsoleSnippetTemplates(port: 7878, language: .english)

        XCTAssertEqual(
            snippets.terminalCommand,
            "npm run build && curl --get 'http://localhost:7878/fly' --data-urlencode 'msg=Build Success' --data 'skin=rocket' --data 'source=cli'"
        )
        XCTAssertFalse(snippets.terminalCommand.contains("flyby --"))
        XCTAssertTrue(snippets.codexHook.contains("notify = [\"flyby\", \"codex-notify\""))
        XCTAssertTrue(snippets.codexHook.contains("\"--port\", \"7878\""))
        XCTAssertTrue(snippets.claudeCodeHook.contains("\"Stop\": ["))
        XCTAssertTrue(snippets.claudeCodeHook.contains("http://localhost:7878/fly"))
        XCTAssertTrue(snippets.claudeCodeHook.contains("msg=Claude Code task complete"))
        XCTAssertTrue(snippets.claudeCodeHook.contains("--data 'source=claude-code'"))
    }

    func testClaudeCodeHookSnippetRendersValidPasteableSettingsJSON() throws {
        for port in [UInt16(9999), UInt16(7878)] {
            for language in [ResolvedLanguage.chinese, .english] {
                let snippet = ConsoleSnippetTemplates(port: port, language: language).claudeCodeHook
                let object = try JSONSerialization.jsonObject(with: Data(snippet.utf8)) as? [String: Any]
                let hooks = object?["hooks"] as? [String: Any]
                XCTAssertNotNil(
                    hooks?["Stop"],
                    "Claude Code snippet must be valid JSON with a hooks.Stop entry users can paste into settings.json (port \(port), \(language))"
                )
            }
        }
    }

    func testCopiedSnippetFeedbackCanBeMarkedAndConditionallyCleared() {
        var state = ConsoleState()

        XCTAssertNil(state.copiedSnippet)

        state.markSnippetCopied(.cursor)
        XCTAssertEqual(state.copiedSnippet, .cursor)

        state.markSnippetCopied(.vscode)
        XCTAssertEqual(state.copiedSnippet, .vscode)

        state.markSnippetCopied(.codex)
        XCTAssertEqual(state.copiedSnippet, .codex)

        state.markSnippetCopied(.claudeCode)
        XCTAssertEqual(state.copiedSnippet, .claudeCode)

        state.clearCopiedSnippet(.terminal)
        XCTAssertEqual(state.copiedSnippet, .claudeCode)

        state.clearCopiedSnippet(.claudeCode)
        XCTAssertNil(state.copiedSnippet)
    }

    func testConsoleHeaderStatusReflectsMonitoringAndServerState() {
        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: true, lifecycle: .listening(port: 9999), language: .english),
            ConsoleHeaderStatus(
                kind: .active,
                title: "FlyBy Controller",
                detail: "Listening :9999",
                tone: .green,
                accessibilityLabel: "FlyBy monitoring active. Listening :9999."
            )
        )

        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: false, lifecycle: .listening(port: 9999), language: .english),
            ConsoleHeaderStatus(
                kind: .paused,
                title: "Monitoring Paused",
                detail: "Triggers log only",
                tone: .yellow,
                accessibilityLabel: "FlyBy monitoring paused. Triggers log only."
            )
        )

        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: true, lifecycle: .unavailable(port: 9999, reason: "Address already in use"), language: .english),
            ConsoleHeaderStatus(
                kind: .unavailable,
                title: "Server Unavailable",
                detail: "Port 9999 unavailable",
                tone: .red,
                accessibilityLabel: "FlyBy server unavailable. Port 9999 unavailable."
            )
        )

        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: true, lifecycle: .restarting(port: 4242), language: .english),
            ConsoleHeaderStatus(
                kind: .starting,
                title: "Starting Engine",
                detail: "Restarting :4242",
                tone: .orange,
                accessibilityLabel: "FlyBy server starting. Restarting :4242."
            )
        )

        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: true, lifecycle: .stopped(port: 9999), language: .english).kind,
            .starting
        )
    }

    func testConsoleHeaderStatusLocalizesChromeAndServerText() {
        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: false, lifecycle: .listening(port: 9999), language: .chinese),
            ConsoleHeaderStatus(
                kind: .paused,
                title: "监控已暂停",
                detail: "触发仅记录日志",
                tone: .yellow,
                accessibilityLabel: "FlyBy 监控已暂停。触发仅记录日志。"
            )
        )

        XCTAssertEqual(
            ConsoleHeaderStatus(isMonitoring: true, lifecycle: .listening(port: 9999), language: .chinese),
            ConsoleHeaderStatus(
                kind: .active,
                title: "FlyBy 控制台",
                detail: "待命中 · 端口 9999",
                tone: .green,
                accessibilityLabel: "FlyBy 监控运行中。待命中 · 端口 9999。"
            )
        )
    }
}
