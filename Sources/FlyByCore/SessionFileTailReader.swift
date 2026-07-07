import Foundation

/// Reads only the newly appended lines of a growing transcript file, one read at
/// a time.
///
/// Tracks a byte offset so each call returns just the lines added since the
/// previous call, buffering any trailing partial line until its terminating
/// newline arrives. Detects truncation/rotation (file shorter than the offset)
/// and restarts from the beginning.
///
/// This is a pure mechanism with no notion of *when* to read — the watcher drives
/// it on each file-change event, so the same reader works whether the trigger is
/// FSEvents or polling. Fail-silent: an unreadable or missing file yields no
/// lines rather than throwing, so a transient IO error can never disrupt FlyBy.
public struct SessionFileTailReader {
    private var offset: UInt64
    private var partial = Data()

    /// - Parameter startAtOffset: byte offset to begin reading from. Pass a
    ///   file's current size to skip existing content (no backfill of history
    ///   that predates folder authorization); defaults to 0 to read from the
    ///   start.
    public init(startAtOffset: UInt64 = 0) {
        self.offset = startAtOffset
    }

    /// The current byte size of a file, or `nil` if it can't be read.
    ///
    /// Uses `FileManager.attributesOfItem` rather than `URL.resourceValues`: the
    /// latter caches the size on the URL, so a tight read-after-append loop would
    /// keep seeing the stale pre-append size and never notice growth.
    public static func size(of url: URL) -> UInt64? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attributes[.size] as? NSNumber)?.uint64Value else {
            return nil
        }
        return size
    }

    /// Returns the lines completed since the previous call. A line is "completed"
    /// once its terminating `\n` has been read; a trailing fragment is held back
    /// until then.
    public mutating func readNewLines(at url: URL) -> [String] {
        guard let size = Self.size(of: url) else { return [] }

        if size < offset {
            // File was truncated or replaced in place — start over from the top.
            offset = 0
            partial = Data()
        }
        guard size > offset else { return [] }

        guard let handle = try? FileHandle(forReadingFrom: url) else { return [] }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: offset)) != nil,
              let chunk = try? handle.readToEnd(), !chunk.isEmpty else {
            return []
        }
        offset = size

        return extractLines(from: chunk)
    }

    /// Appends `chunk` to the buffered fragment and splits off complete lines,
    /// keeping any trailing partial line for the next read. A `\n` byte never
    /// appears inside a multi-byte UTF-8 sequence, so each complete line decodes
    /// independently; an undecodable line is skipped rather than failing the batch.
    private mutating func extractLines(from chunk: Data) -> [String] {
        partial.append(chunk)

        let newline = UInt8(0x0A)
        let carriageReturn = UInt8(0x0D)
        var lines: [String] = []
        var lineStart = partial.startIndex

        for index in partial.indices where partial[index] == newline {
            var lineEnd = index
            // Tolerate CRLF line endings by dropping a trailing CR.
            if lineEnd > lineStart, partial[partial.index(before: lineEnd)] == carriageReturn {
                lineEnd = partial.index(before: lineEnd)
            }
            if let line = String(data: partial[lineStart..<lineEnd], encoding: .utf8) {
                lines.append(line)
            }
            lineStart = partial.index(after: index)
        }

        partial = Data(partial[lineStart...])
        return lines
    }
}
