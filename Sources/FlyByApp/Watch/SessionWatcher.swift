import FlyByCore
import Foundation

/// Watches an authorized session directory for completed turns while scanning as
/// few files as possible.
///
/// Both triggers drive the unit-tested ``SessionWatchEngine`` through one seam —
/// `scanActiveFile(_:trigger:)`, which reads only the *active* transcript (the
/// one with the most recent mtime), never the full history:
///
/// - **kqueue probe (fast path, under test):** a `DispatchSource` on an fd we
///   `open` for the active file. The kernel notifies us of writes to our own
///   descriptor, which — unlike FSEvents' cross-process delivery — should
///   survive the sandbox even for a security-scoped folder outside the
///   container. Whether the sandbox actually permits this is the open question
///   this build exists to answer: look for `kqueue.fire` in the diagnostics.
/// - **polling fallback:** a low-frequency timer that re-targets the probe to a
///   newly active file and scans the active file directly. This is the safety
///   net if the sandbox blocks kqueue too, and already avoids the full-directory
///   scan the previous build did.
///
/// FSEvents was removed: it was diagnosed to silently deliver zero callbacks for
/// this security-scoped dir in the sandbox.
///
/// All engine access happens on `queue`; completions are delivered on the main
/// queue for the UI/flight path.
final class SessionWatcher {
    private let engine: SessionWatchEngine
    private let onCompletions: ([SessionCompletion]) -> Void
    private let queue = DispatchQueue(label: "app.flyby.session-watch")
    private var pollTimer: DispatchSourceTimer?
    private let pollInterval: TimeInterval = 1.5
    private var started = false

    /// kqueue probe on the active transcript's fd (the fast path under test).
    private var probeSource: DispatchSourceFileSystemObject?
    private var probedPath: String?

    init(
        source: FlightSource,
        directory: URL,
        makeAdapter: @escaping () -> SessionCompletionAdapter,
        onCompletions: @escaping ([SessionCompletion]) -> Void
    ) {
        self.engine = SessionWatchEngine(source: source, directory: directory, makeAdapter: makeAdapter)
        self.onCompletions = onCompletions
    }

    func start() {
        queue.async { [weak self] in
            guard let self, !self.started else { return }
            self.started = true
            self.engine.primeToEnd() // never backfill pre-authorization history
            if let active = self.engine.activeTranscript() {
                self.retargetProbe(to: active)
            }
            self.startPolling()
            #if DEBUG
            Self.diag("watcher.start source=\(self.engine.source.rawValue) active=\(self.probedPath ?? "nil")")
            #endif
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.started = false
            self.stopProbe()
            self.pollTimer?.cancel()
            self.pollTimer = nil
        }
    }

    // MARK: - kqueue probe (active file, fast path under test)

    /// Points the probe at `url` unless it's already there. Watches the fd we
    /// open (a legitimate security-scoped read), so the kernel — not FSEvents —
    /// reports appends. `open`/`close` are paired via the cancel handler.
    private func retargetProbe(to url: URL) {
        if url.path == probedPath { return }
        stopProbe()
        // Baseline a newly-probed file at its end so migrating onto an already-busy
        // transcript doesn't replay its history (W1 flight storm). No-op if tracked.
        engine.primeFile(url)
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            #if DEBUG
            Self.diag("probe.open FAILED file=\(url.lastPathComponent) errno=\(errno)")
            #endif
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .extend], queue: queue
        )
        source.setEventHandler { [weak self] in
            #if DEBUG
            Self.diag("kqueue.fire file=\(url.lastPathComponent)")
            #endif
            self?.scanActiveFile(url, trigger: "kqueue")
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        probeSource = source
        probedPath = url.path
        #if DEBUG
        Self.diag("probe.open OK file=\(url.lastPathComponent) fd=\(fd)")
        #endif
    }

    private func stopProbe() {
        probeSource?.cancel() // cancel handler closes the fd
        probeSource = nil
        probedPath = nil
    }

    // MARK: - Polling fallback (active file only — never the full history)

    private func startPolling() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + pollInterval, repeating: pollInterval)
        timer.setEventHandler { [weak self] in
            guard let self, let active = self.engine.activeTranscript() else { return }
            self.retargetProbe(to: active) // follow the active file if a new session started
            self.scanActiveFile(active, trigger: "poll")
        }
        timer.resume()
        pollTimer = timer
    }

    /// Scans only `url` and forwards any completions to the main queue. Both the
    /// kqueue probe and the poll timer drive this; the per-file byte offset makes
    /// it idempotent, so the two triggers never double-report a completion.
    private func scanActiveFile(_ url: URL, trigger: String) {
        let scanned = engine.scan(file: url)
        #if DEBUG
        if !scanned.isEmpty {
            Self.diag("\(trigger).scan file=\(url.lastPathComponent) completions=\(scanned.count)")
        }
        #endif
        guard !scanned.isEmpty else { return }
        let completions = stampProject(scanned, from: url)
        let deliver = onCompletions
        DispatchQueue.main.async { deliver(completions) }
    }

    /// Tags each completion with a short project label so the banner can say which
    /// watched project finished (`flyby · …`). Claude Code nests each project
    /// under a slug directory we read from the path; Codex nests by date, so we
    /// read the project from the `cwd` in the transcript's `session_meta` first
    /// line instead.
    private func stampProject(_ completions: [SessionCompletion], from url: URL) -> [SessionCompletion] {
        let label: String
        switch engine.source {
        case .claudeCode:
            label = SessionCompletion.projectLabel(
                fromSlugDirectory: url.deletingLastPathComponent().lastPathComponent
            )
        case .codex:
            label = Self.codexProjectLabel(fromSessionFileAt: url)
        default:
            return completions
        }
        guard !label.isEmpty else { return completions }
        return completions.map {
            SessionCompletion(source: $0.source, lastAssistantText: $0.lastAssistantText, project: label)
        }
    }

    /// Reads the Codex `session_meta` first line (which carries `cwd`) and derives
    /// the project label from it. A bounded read keeps huge transcripts cheap; any
    /// read/parse failure yields "" (no prefix), never a throw.
    private static func codexProjectLabel(fromSessionFileAt url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        guard let chunk = try? handle.read(upToCount: 262_144), !chunk.isEmpty else { return "" }
        let firstLine = String(decoding: chunk, as: UTF8.self)
            .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            .first.map(String.init) ?? ""
        return CodexSessionAdapter.projectLabel(fromSessionMetaLine: firstLine)
    }

    #if DEBUG
    // TEMP diagnostic: append to a file (NSLog doesn't reach the unified log on
    // this debug build). Remove once the watch trigger is confirmed.
    nonisolated static func diag(_ message: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("flyby_watch_diag.txt")
        guard let data = "\(Date()) \(message)\n".data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
    #endif
}
