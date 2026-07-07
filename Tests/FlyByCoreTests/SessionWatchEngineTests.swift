import XCTest
@testable import FlyByCore

final class SessionWatchEngineTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeEngine() -> SessionWatchEngine {
        SessionWatchEngine(source: .codex, directory: directory) { CodexSessionAdapter() }
    }

    private func write(_ text: String, to relativePath: String) throws {
        let url = directory.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func append(_ text: String, to relativePath: String) throws {
        let url = directory.appendingPathComponent(relativePath)
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
    }

    private func taskComplete(_ text: String) -> String {
        #"{"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"\#(text)"}}"# + "\n"
    }

    func testPrimeToEndSuppressesHistoryThenReportsNewCompletions() throws {
        try write(taskComplete("old run"), to: "rollout-a.jsonl")
        let engine = makeEngine()
        engine.primeToEnd()

        XCTAssertEqual(engine.scan().map(\.lastAssistantText), [], "pre-authorization history must not fly")

        try append(taskComplete("fresh run"), to: "rollout-a.jsonl")
        XCTAssertEqual(engine.scan().map(\.lastAssistantText), ["fresh run"])
    }

    func testDetectsCompletionInFileCreatedAfterPriming() throws {
        let engine = makeEngine()
        engine.primeToEnd() // no files yet

        try write(taskComplete("brand new session"), to: "rollout-new.jsonl")
        XCTAssertEqual(engine.scan().map(\.lastAssistantText), ["brand new session"])
    }

    func testRecursesIntoDateNestedSubdirectories() throws {
        let engine = makeEngine()
        engine.primeToEnd()

        try write(taskComplete("nested done"), to: "2026/06/24/rollout-deep.jsonl")
        XCTAssertEqual(engine.scan().map(\.lastAssistantText), ["nested done"])
    }

    func testKeepsPerFileAdapterStateIsolated() throws {
        let engine = makeEngine()
        engine.primeToEnd()

        // Each file's agent_message must only feed its own task_complete fallback.
        try write(#"{"type":"event_msg","payload":{"type":"agent_message","message":"from A"}}"# + "\n", to: "rollout-A.jsonl")
        try write(#"{"type":"event_msg","payload":{"type":"agent_message","message":"from B"}}"# + "\n", to: "rollout-B.jsonl")
        XCTAssertEqual(engine.scan(), [], "agent_message alone is not a completion")

        try append(#"{"type":"event_msg","payload":{"type":"task_complete"}}"# + "\n", to: "rollout-A.jsonl")
        try append(#"{"type":"event_msg","payload":{"type":"task_complete"}}"# + "\n", to: "rollout-B.jsonl")

        let texts = engine.scan().map(\.lastAssistantText)
        XCTAssertEqual(texts, ["from A", "from B"], "each completion uses only its own file's remembered text")
    }

    func testDoesNotReemitCompletionsOnAnUnchangedScan() throws {
        let engine = makeEngine()
        engine.primeToEnd()
        try write(taskComplete("once"), to: "rollout-x.jsonl")

        XCTAssertEqual(engine.scan().map(\.lastAssistantText), ["once"])
        XCTAssertEqual(engine.scan(), [], "a second scan with no growth yields nothing")
    }

    func testReportsCompletionsFromMultipleFilesInOneScan() throws {
        let engine = makeEngine()
        engine.primeToEnd()
        try write(taskComplete("first"), to: "rollout-1.jsonl")
        try write(taskComplete("second"), to: "rollout-2.jsonl")

        XCTAssertEqual(Set(engine.scan().map(\.lastAssistantText)), ["first", "second"])
    }

    func testStampsConfiguredSourceOnCompletions() throws {
        let claudeEngine = SessionWatchEngine(source: .claudeCode, directory: directory) { ClaudeSessionAdapter() }
        claudeEngine.primeToEnd()
        try write(#"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"hi"}]}}"# + "\n", to: "session.jsonl")

        let completions = claudeEngine.scan()
        XCTAssertEqual(completions.map(\.source), [.claudeCode])
        XCTAssertEqual(completions.map(\.lastAssistantText), ["hi"])
    }

    func testScanFileReadsOnlyTheNamedTranscript() throws {
        let engine = makeEngine()
        engine.primeToEnd()
        try write(taskComplete("target"), to: "rollout-target.jsonl")
        try write(taskComplete("other"), to: "rollout-other.jsonl")

        let target = directory.appendingPathComponent("rollout-target.jsonl")
        XCTAssertEqual(engine.scan(file: target).map(\.lastAssistantText), ["target"],
                       "scan(file:) reads only the named transcript, not the whole directory")
    }

    func testScanFileSharesOffsetWithFullScan() throws {
        let engine = makeEngine()
        engine.primeToEnd()
        try write(taskComplete("once"), to: "rollout-x.jsonl")
        // Same URL source the watcher uses (activeTranscript → enumerator), so
        // the offset key matches what a full scan() derives.
        let url = try XCTUnwrap(engine.activeTranscript())

        XCTAssertEqual(engine.scan(file: url).map(\.lastAssistantText), ["once"])
        XCTAssertEqual(engine.scan(), [], "a full scan must not re-report what scan(file:) already consumed")
    }

    func testActiveTranscriptReturnsMostRecentlyModifiedFileRecursively() throws {
        let engine = makeEngine()
        try write(taskComplete("old"), to: "rollout-old.jsonl")
        try write(taskComplete("new"), to: "2026/06/24/rollout-new.jsonl")

        // Pin mtimes so the result is independent of write order / fs timestamp resolution.
        let newURL = directory.appendingPathComponent("2026/06/24/rollout-new.jsonl")
        let oldURL = directory.appendingPathComponent("rollout-old.jsonl")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000)], ofItemAtPath: newURL.path)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: oldURL.path)

        XCTAssertEqual(engine.activeTranscript()?.lastPathComponent, "rollout-new.jsonl",
                       "active = most recently modified transcript, found recursively")
    }

    func testActiveTranscriptIsNilForEmptyDirectory() throws {
        XCTAssertNil(makeEngine().activeTranscript(), "no transcripts → no active file")
    }

    func testPrimeFileBaselinesAnUntrackedBusyFileWithoutReplayingHistory() throws {
        let engine = makeEngine()
        engine.primeToEnd() // empty
        try write(taskComplete("history before the probe arrived"), to: "rollout-busy.jsonl")
        let url = try XCTUnwrap(engine.activeTranscript())

        engine.primeFile(url) // probe migrates onto it → baseline at its current end
        XCTAssertEqual(engine.scan(file: url), [], "pre-probe history is not replayed as a storm")

        try append(taskComplete("after the probe arrived"), to: "rollout-busy.jsonl")
        XCTAssertEqual(engine.scan(file: url).map(\.lastAssistantText), ["after the probe arrived"])
    }

    func testPrimeFileLeavesAnAlreadyTrackedFileUntouched() throws {
        let engine = makeEngine()
        engine.primeToEnd()
        try write(taskComplete("first"), to: "rollout-x.jsonl")
        let url = try XCTUnwrap(engine.activeTranscript())
        XCTAssertEqual(engine.scan(file: url).map(\.lastAssistantText), ["first"]) // now tracked

        engine.primeFile(url) // must NOT rewind a tracked file
        try append(taskComplete("second"), to: "rollout-x.jsonl")
        XCTAssertEqual(engine.scan(file: url).map(\.lastAssistantText), ["second"], "tracked file keeps its offset")
    }
}
