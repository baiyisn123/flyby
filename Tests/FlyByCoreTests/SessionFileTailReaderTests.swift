import XCTest
@testable import FlyByCore

final class SessionFileTailReaderTests: XCTestCase {
    private var directory: URL!
    private var file: URL!

    override func setUpWithError() throws {
        directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appendingPathComponent("rollout.jsonl")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func write(_ text: String) throws {
        try Data(text.utf8).write(to: file)
    }

    private func append(_ bytes: [UInt8]) throws {
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(bytes))
    }

    private func append(_ text: String) throws {
        try append(Array(text.utf8))
    }

    func testReturnsCompletedLinesAndAdvancesPastThem() throws {
        try write("first\nsecond\n")
        var reader = SessionFileTailReader()

        XCTAssertEqual(reader.readNewLines(at: file), ["first", "second"])

        try append("third\n")
        XCTAssertEqual(reader.readNewLines(at: file), ["third"])
        XCTAssertEqual(reader.readNewLines(at: file), [], "no growth should yield no lines")
    }

    func testBuffersTrailingPartialLineUntilNewlineArrives() throws {
        try write("{\"partial\":")
        var reader = SessionFileTailReader()

        XCTAssertEqual(reader.readNewLines(at: file), [], "a line without a newline is incomplete")

        try append("true}\n")
        XCTAssertEqual(reader.readNewLines(at: file), ["{\"partial\":true}"])
    }

    func testReassemblesMultiByteUTF8CharacterSplitAcrossReads() throws {
        // "x完\n" = 0x78, then 完 = E5 AE 8C, then 0x0A. Split the 完 sequence.
        try write("")
        var reader = SessionFileTailReader()
        _ = reader.readNewLines(at: file)

        try append([0x78, 0xE5])
        XCTAssertEqual(reader.readNewLines(at: file), [], "mid-character bytes must not decode yet")

        try append([0xAE, 0x8C, 0x0A])
        XCTAssertEqual(reader.readNewLines(at: file), ["x完"])
    }

    func testTruncationOrInPlaceReplacementRestartsFromTheTop() throws {
        try write("alpha\nbeta\n")
        var reader = SessionFileTailReader()
        XCTAssertEqual(reader.readNewLines(at: file), ["alpha", "beta"])

        try write("gamma\n") // shorter than the previous offset
        XCTAssertEqual(reader.readNewLines(at: file), ["gamma"])
    }

    func testStartAtOffsetSkipsPreAuthorizationHistory() throws {
        try write("old-one\nold-two\n")
        let size = try XCTUnwrap(SessionFileTailReader.size(of: file))
        var reader = SessionFileTailReader(startAtOffset: size)

        XCTAssertEqual(reader.readNewLines(at: file), [], "existing content must not be backfilled")

        try append("brand-new\n")
        XCTAssertEqual(reader.readNewLines(at: file), ["brand-new"])
    }

    func testMissingFileYieldsNoLinesWithoutThrowing() {
        var reader = SessionFileTailReader()
        let missing = directory.appendingPathComponent("does-not-exist.jsonl")
        XCTAssertEqual(reader.readNewLines(at: missing), [])
    }

    func testSkipsUndecodableLineButKeepsValidNeighbours() throws {
        try write("")
        var reader = SessionFileTailReader()
        _ = reader.readNewLines(at: file)

        try append([0xFF, 0x0A])        // invalid UTF-8 line
        try append("ok\n")               // valid line
        XCTAssertEqual(reader.readNewLines(at: file), ["ok"])
    }

    func testHandlesCRLFLineEndings() throws {
        try write("one\r\ntwo\r\n")
        var reader = SessionFileTailReader()
        XCTAssertEqual(reader.readNewLines(at: file), ["one", "two"])
    }
}
