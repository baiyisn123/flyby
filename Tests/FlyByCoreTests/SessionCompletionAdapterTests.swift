import XCTest
@testable import FlyByCore

final class SessionCompletionAdapterTests: XCTestCase {

    // MARK: Codex

    func testCodexUsesLastAgentMessageFromTaskCompleteLine() {
        var adapter = CodexSessionAdapter()
        let line = #"{"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"Refactored the auth module","turn_id":"t1"},"timestamp":"2026-06-24T00:00:00Z"}"#

        let completion = adapter.ingest(line: line)

        XCTAssertEqual(completion?.source, .codex)
        XCTAssertEqual(completion?.lastAssistantText, "Refactored the auth module")
    }

    func testCodexFallsBackToRememberedAgentMessageWhenTaskCompleteHasNoText() {
        var adapter = CodexSessionAdapter()

        XCTAssertNil(adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"agent_message","message":"Ran the tests, all green"}}"#))
        let completion = adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"task_complete"}}"#)

        XCTAssertEqual(completion?.source, .codex)
        XCTAssertEqual(completion?.lastAssistantText, "Ran the tests, all green")
    }

    func testCodexPrefersTaskCompleteTextOverRememberedAgentMessage() {
        var adapter = CodexSessionAdapter()

        _ = adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"agent_message","message":"intermediate progress note"}}"#)
        let completion = adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"Final answer ready"}}"#)

        XCTAssertEqual(completion?.lastAssistantText, "Final answer ready")
    }

    func testCodexIgnoresNonCompletionEvents() {
        var adapter = CodexSessionAdapter()

        XCTAssertNil(adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"task_started"}}"#))
        XCTAssertNil(adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"token_count","info":{}}}"#))
        XCTAssertNil(adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"user_message","message":"do the thing"}}"#))
        XCTAssertNil(adapter.ingest(line: #"{"type":"response_item","payload":{}}"#))
    }

    func testCodexCompletionWithNoTextAnywhereStillCompletesWithEmptyBanner() {
        var adapter = CodexSessionAdapter()

        let completion = adapter.ingest(line: #"{"type":"event_msg","payload":{"type":"task_complete"}}"#)

        XCTAssertEqual(completion?.source, .codex)
        XCTAssertEqual(completion?.lastAssistantText, "")
    }

    // MARK: Claude

    func testClaudeCompletesOnEndTurnWithTextBlock() {
        var adapter = ClaudeSessionAdapter()
        let line = #"{"type":"assistant","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":"Build succeeded."}]}}"#

        let completion = adapter.ingest(line: line)

        XCTAssertEqual(completion?.source, .claudeCode)
        XCTAssertEqual(completion?.lastAssistantText, "Build succeeded.")
    }

    func testClaudeDoesNotCompleteMidTurnOnToolUse() {
        var adapter = ClaudeSessionAdapter()
        let line = #"{"type":"assistant","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"x","name":"Bash","input":{}}]}}"#

        XCTAssertNil(adapter.ingest(line: line))
    }

    func testClaudeSkipsThinkingOnlyEndTurnSoTurnsDoNotFlyTwice() {
        var adapter = ClaudeSessionAdapter()
        // Claude writes a thinking-only end_turn (no text block) alongside the real
        // reply each turn; the empty one is not a completion, else every turn flew twice.
        let line = #"{"type":"assistant","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"thinking","thinking":"deliberating"}]}}"#

        XCTAssertNil(adapter.ingest(line: line))
    }

    func testClaudeJoinsMultipleTextBlocksSkippingNonText() {
        var adapter = ClaudeSessionAdapter()
        let line = #"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"Part one."},{"type":"thinking","thinking":"x"},{"type":"text","text":"Part two."}]}}"#

        let completion = adapter.ingest(line: line)

        XCTAssertEqual(completion?.lastAssistantText, "Part one.\nPart two.")
    }

    func testClaudeIgnoresUserAndNonAssistantLines() {
        var adapter = ClaudeSessionAdapter()

        XCTAssertNil(adapter.ingest(line: #"{"type":"user","message":{"role":"user","content":"hello"}}"#))
        XCTAssertNil(adapter.ingest(line: #"{"type":"system","subtype":"init"}"#))
    }

    // MARK: Fail-silent (both adapters)

    func testAdaptersReturnNilForMalformedOrEmptyLinesWithoutCrashing() {
        var codex = CodexSessionAdapter()
        var claude = ClaudeSessionAdapter()
        let badLines = ["", "   ", "not json at all", "{", #"{"type":"event_msg"}"#, #"{"type":"assistant"}"#, #"{"partial":true}"#, "[]", "42"]

        for line in badLines {
            XCTAssertNil(codex.ingest(line: line), "Codex should fail-silent on: \(line)")
            XCTAssertNil(claude.ingest(line: line), "Claude should fail-silent on: \(line)")
        }
    }

    // MARK: Project label (banner prefix)

    func testProjectLabelTakesLastSegmentOfClaudeSlugDirectory() {
        XCTAssertEqual(SessionCompletion.projectLabel(fromSlugDirectory: "-Users-me-Projects-SoftWareProjects-flyby"), "flyby")
        XCTAssertEqual(SessionCompletion.projectLabel(fromSlugDirectory: "-Users-me-Projects-GameProjects-Xiyou"), "Xiyou")
    }

    func testProjectLabelIsEmptyWhenSlugYieldsNoSegment() {
        XCTAssertEqual(SessionCompletion.projectLabel(fromSlugDirectory: ""), "")
        XCTAssertEqual(SessionCompletion.projectLabel(fromSlugDirectory: "-"), "")
    }

    func testProjectLabelReadsCwdFromCodexSessionMetaLine() {
        let line = #"{"type":"session_meta","payload":{"cwd":"/Users/me/Projects/SoftWareProjects/flyby"}}"#
        XCTAssertEqual(CodexSessionAdapter.projectLabel(fromSessionMetaLine: line), "flyby")
    }

    func testProjectLabelIsEmptyForCodexLineWithoutMetaCwd() {
        // An event_msg completion line is not the meta line.
        XCTAssertEqual(CodexSessionAdapter.projectLabel(
            fromSessionMetaLine: #"{"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"done"}}"#), "")
        // session_meta with no cwd field.
        XCTAssertEqual(CodexSessionAdapter.projectLabel(
            fromSessionMetaLine: #"{"type":"session_meta","payload":{"id":"abc"}}"#), "")
        // Blank cwd.
        XCTAssertEqual(CodexSessionAdapter.projectLabel(
            fromSessionMetaLine: #"{"type":"session_meta","payload":{"cwd":"  "}}"#), "")
        // Malformed / non-JSON.
        XCTAssertEqual(CodexSessionAdapter.projectLabel(fromSessionMetaLine: "not json"), "")
    }
}
