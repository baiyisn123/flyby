import Foundation

/// A detected "session completed" event from an AI coding tool's transcript.
///
/// Emitted by a ``SessionCompletionAdapter`` when it recognizes a completion in
/// the lines it ingests. Transient by design (privacy plan P1=A): the assistant
/// text lives only long enough to drive one flight banner and is never persisted
/// to the flight log.
public struct SessionCompletion: Equatable, Sendable {
    /// Which tool produced the completion. Reused from the existing flight model
    /// so the watch path lands on the same source styling as every other trigger.
    public let source: FlightSource
    /// The turn's final assistant text. May be empty (e.g. a turn that ends on
    /// thinking-only content); downstream the banner falls back to a generic
    /// label in that case.
    public let lastAssistantText: String
    /// A short project label (e.g. "flyby") the banner prepends so a flight is
    /// identifiable at a glance when several projects are watched at once. The
    /// app layer fills it in from the transcript's location — Claude Code's slug
    /// directory, or Codex's `session_meta` cwd — so it defaults to "".
    public let project: String

    public init(source: FlightSource, lastAssistantText: String, project: String = "") {
        self.source = source
        self.lastAssistantText = lastAssistantText
        self.project = project
    }

    /// Derives the short project label from a Claude Code transcript's parent
    /// "slug" directory — the project's working-directory path with "/" turned
    /// into "-" (`-Users-me-Projects-flyby` → "flyby"). Returns "" if the slug
    /// yields no segment. Codex has no such slug, so it passes "" (no prefix).
    public static func projectLabel(fromSlugDirectory slug: String) -> String {
        let segments = slug.split(separator: "-").filter { !$0.isEmpty }
        return segments.last.map(String.init) ?? ""
    }
}

/// Parses one AI tool's session transcript, a single appended line at a time,
/// and reports when a turn completes.
///
/// Pure logic with no file or network access, so it is fully unit-testable with
/// synthetic sample lines; the app layer feeds it real lines tailed from a
/// watched JSONL file.
///
/// `ingest(line:)` is `mutating` because some formats spread the final assistant
/// message and the completion marker across separate lines, so an adapter may
/// need to remember earlier context.
///
/// Fail-silent contract: malformed JSON, an unknown schema, or a missing field
/// returns `nil`. An adapter must never throw or crash, so a transcript-format
/// drift can never disrupt FlyBy or the tool being watched.
public protocol SessionCompletionAdapter {
    mutating func ingest(line: String) -> SessionCompletion?
}

/// Adapter for OpenAI Codex rollout transcripts
/// (`~/.codex/sessions/**/rollout-*.jsonl`).
///
/// Each line is a JSON object `{type, payload, timestamp}`. A turn finishes with
/// `type == "event_msg"` and `payload.type == "task_complete"`, whose
/// `payload.last_agent_message` carries the final assistant text. As a fallback
/// for payloads that omit it, the most recent `agent_message` (`payload.message`)
/// is remembered and used instead.
public struct CodexSessionAdapter: SessionCompletionAdapter {
    private var lastAgentMessage = ""

    public init() {}

    public mutating func ingest(line: String) -> SessionCompletion? {
        guard let payload = Self.eventPayload(in: line),
              let payloadType = payload["type"] as? String else {
            return nil
        }

        switch payloadType {
        case "agent_message":
            if let message = (payload["message"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                lastAgentMessage = message
            }
            return nil
        case "task_complete":
            let completionText = ((payload["last_agent_message"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let text = completionText.isEmpty ? lastAgentMessage : completionText
            return SessionCompletion(source: .codex, lastAssistantText: text)
        default:
            return nil
        }
    }

    /// Derives the short project label from a Codex `session_meta` line, whose
    /// `payload.cwd` is the session's working directory (`…/flyby` → "flyby").
    /// Returns "" for any other line or a missing/blank field. Codex nests its
    /// session files by date, not project, so the app reads this from the
    /// transcript's first line rather than the path.
    public static func projectLabel(fromSessionMetaLine line: String) -> String {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "session_meta",
              let payload = object["payload"] as? [String: Any],
              let cwd = (payload["cwd"] as? String)?
                  .trimmingCharacters(in: .whitespacesAndNewlines),
              !cwd.isEmpty else {
            return ""
        }
        return URL(fileURLWithPath: cwd).lastPathComponent
    }

    /// Returns the `payload` object of an `event_msg` line, or `nil` for any
    /// other line or unparseable input.
    private static func eventPayload(in line: String) -> [String: Any]? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "event_msg",
              let payload = object["payload"] as? [String: Any] else {
            return nil
        }
        return payload
    }
}

/// Adapter for Claude Code transcripts (`~/.claude/projects/**/*.jsonl`).
///
/// Each line is a JSON object; an assistant turn finishes on a line with
/// `type == "assistant"` and `message.stop_reason == "end_turn"`. The banner
/// text is the concatenation of the message's `text` content blocks. Claude
/// writes two `end_turn` lines per turn — a thinking-only one (no text block) and
/// the real reply — so a turn whose text is empty is skipped (not a completion);
/// only the reply flies, otherwise every turn would fly twice. Mid-turn lines
/// (`stop_reason == "tool_use"`) are not completions.
public struct ClaudeSessionAdapter: SessionCompletionAdapter {
    public init() {}

    public mutating func ingest(line: String) -> SessionCompletion? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "assistant",
              let message = object["message"] as? [String: Any],
              message["stop_reason"] as? String == "end_turn" else {
            return nil
        }

        let text = Self.assistantText(in: message["content"])
        // Skip the per-turn thinking-only end_turn (empty text); only the real
        // reply is a completion, else each turn would fly a second bogus banner.
        guard !text.isEmpty else { return nil }
        return SessionCompletion(source: .claudeCode, lastAssistantText: text)
    }

    /// Concatenates the `text` of every `text`-type content block, trimmed.
    private static func assistantText(in content: Any?) -> String {
        guard let blocks = content as? [[String: Any]] else { return "" }
        let texts = blocks.compactMap { block -> String? in
            guard block["type"] as? String == "text" else { return nil }
            return block["text"] as? String
        }
        return texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
