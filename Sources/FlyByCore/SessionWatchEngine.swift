import Foundation

/// Watches one tool's session directory for completed turns.
///
/// Each transcript file is one session, so each gets its own
/// ``SessionFileTailReader`` (byte offset) and ``SessionCompletionAdapter``
/// (Codex's light cross-line state). `scan()` enumerates the directory
/// recursively — Codex nests sessions under `YYYY/MM/DD/` — reads each file's
/// newly appended lines, feeds them to that file's adapter, and returns any
/// completions found.
///
/// Pure mechanism with no FSEvents or security-scope concerns: the app-layer
/// watcher owns those and calls `scan()` on each change, so this engine is
/// unit-testable against a temporary directory. Not thread-safe — call it from a
/// single queue.
public final class SessionWatchEngine {
    public let source: FlightSource
    private let directory: URL
    private let fileFilter: (URL) -> Bool
    private let makeAdapter: () -> SessionCompletionAdapter
    private var files: [String: FileState] = [:]

    private struct FileState {
        var reader: SessionFileTailReader
        var adapter: SessionCompletionAdapter
    }

    /// - Parameters:
    ///   - source: the tool whose completions this engine reports.
    ///   - directory: the authorized folder to watch (recursively).
    ///   - fileFilter: which files count as transcripts. Defaults to any `.jsonl`.
    ///   - makeAdapter: factory for a fresh per-file adapter
    ///     (e.g. `{ CodexSessionAdapter() }`).
    public init(
        source: FlightSource,
        directory: URL,
        fileFilter: @escaping (URL) -> Bool = { $0.pathExtension == "jsonl" },
        makeAdapter: @escaping () -> SessionCompletionAdapter
    ) {
        self.source = source
        self.directory = directory
        self.fileFilter = fileFilter
        self.makeAdapter = makeAdapter
    }

    /// Records every existing transcript at its current end so pre-authorization
    /// history is never replayed as flights. Call once after access is granted,
    /// before the first `scan()`.
    public func primeToEnd() {
        for url in transcriptFiles() {
            let size = SessionFileTailReader.size(of: url) ?? 0
            files[url.path] = FileState(
                reader: SessionFileTailReader(startAtOffset: size),
                adapter: makeAdapter()
            )
        }
    }

    /// Baselines a single not-yet-tracked file at its current end. The app-layer
    /// watcher calls this the first time its probe targets a file (e.g. migrating
    /// onto an already-busy transcript), so switching onto a file that has been
    /// written for a while does not replay its whole history as a flight storm —
    /// only completions appended afterward fly. A file that is already tracked
    /// keeps its offset (never rewound).
    public func primeFile(_ url: URL) {
        guard files[url.path] == nil else { return }
        let size = SessionFileTailReader.size(of: url) ?? 0
        files[url.path] = FileState(
            reader: SessionFileTailReader(startAtOffset: size),
            adapter: makeAdapter()
        )
    }

    /// Reads everything appended since the previous call across all transcripts
    /// (including files that appeared since) and returns the completions found,
    /// in file-path order.
    public func scan() -> [SessionCompletion] {
        var completions: [SessionCompletion] = []
        for url in transcriptFiles() {
            completions.append(contentsOf: scan(file: url))
        }
        return completions
    }

    /// Reads everything appended to a single transcript since the previous call
    /// and returns the completions found. Shares the same per-file byte offset
    /// and adapter state as `scan()`, so following one active file (kqueue /
    /// polling) never re-reports a completion an earlier scan already consumed.
    public func scan(file url: URL) -> [SessionCompletion] {
        var state = files[url.path]
            ?? FileState(reader: SessionFileTailReader(), adapter: makeAdapter())
        var completions: [SessionCompletion] = []
        for line in state.reader.readNewLines(at: url) {
            if let completion = state.adapter.ingest(line: line) {
                completions.append(completion)
            }
        }
        files[url.path] = state
        return completions
    }

    /// The transcript with the most recent modification time — the "active"
    /// session an in-progress turn is being appended to — or `nil` when the
    /// directory holds none. Lets the watcher follow one file instead of
    /// rescanning every historical transcript on each change.
    public func activeTranscript() -> URL? {
        transcriptFiles().max { modificationDate(of: $0) < modificationDate(of: $1) }
    }

    private func modificationDate(of url: URL) -> Date {
        // FileManager, not URL.resourceValues (which caches) — same reason as
        // SessionFileTailReader's size lookup.
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes?[.modificationDate] as? Date) ?? .distantPast
    }

    private func transcriptFiles() -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return enumerator
            .compactMap { $0 as? URL }
            .filter(fileFilter)
            .sorted { $0.path < $1.path }
    }
}
