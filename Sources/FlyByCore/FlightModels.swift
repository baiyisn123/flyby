import Foundation

public typealias FlightID = UUID

public struct FlightVisualColor: Equatable, Codable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public var isDisplaySafe: Bool {
        [red, green, blue].allSatisfy { component in
            component.isFinite && component >= 0 && component <= 1
        }
    }

    public static let paperPlaneGreen = FlightVisualColor(red: 0.18, green: 0.82, blue: 0.42)
    public static let rocketOrange = FlightVisualColor(red: 1.00, green: 0.58, blue: 0.18)
    public static let ufoCyan = FlightVisualColor(red: 0.24, green: 0.88, blue: 1.00)

    public static let codexBlue = FlightVisualColor(red: 0.35, green: 0.68, blue: 1.00)
    public static let cursorAmber = FlightVisualColor(red: 1.00, green: 0.76, blue: 0.25)
    public static let vscodeBlue = FlightVisualColor(red: 0.00, green: 0.48, blue: 1.00)
    public static let claudeViolet = FlightVisualColor(red: 0.71, green: 0.55, blue: 1.00)
    /// Claude Code's brand coral — shared by the log accent, the Settings
    /// "Source Colors" swatch, and the Connect card tile so the source reads
    /// one color everywhere (previously a divergent pink/magenta).
    public static let claudeCodeCoral = FlightVisualColor(red: 0.96, green: 0.43, blue: 0.25)
    public static let cliGreen = FlightVisualColor(red: 0.28, green: 0.92, blue: 0.52)
    /// Webhook integration brand violet — used by the Connect card tile.
    public static let webhookViolet = FlightVisualColor(red: 0.54, green: 0.31, blue: 0.78)
}

public struct FlightSourceVisualProfile: Equatable, Sendable {
    public let source: FlightSource
    public let accentColor: FlightVisualColor?

    public init(source: FlightSource, accentColor: FlightVisualColor?) {
        self.source = source
        self.accentColor = accentColor
    }
}

public enum AircraftSkin: String, CaseIterable, Codable, Equatable, Sendable {
    case airplane
    case rocket
    case ufo

    public var localizationKey: String {
        switch self {
        case .airplane: "aircraft.skin.plane"
        case .rocket: "aircraft.skin.rocket"
        case .ufo: "aircraft.skin.ufo"
        }
    }

    public var defaultAccentColor: FlightVisualColor {
        switch self {
        case .airplane:
            .paperPlaneGreen
        case .rocket:
            .rocketOrange
        case .ufo:
            .ufoCyan
        }
    }

    /// The skins FlyBy V1 actually flies. `ufo` stays in the enum for
    /// compatibility but is never randomly chosen.
    public static let flyableSkins: [AircraftSkin] = [.airplane, .rocket]

    /// Deterministically pick a flyable skin from a stable byte seed. In
    /// production the seed is a random flight UUID byte, so the skin is
    /// effectively random; tests can pin the seed for predictable output.
    public static func derived(seed: UInt8) -> AircraftSkin {
        flyableSkins[Int(seed) % flyableSkins.count]
    }
}

/// A randomly-assigned visual style within an `AircraftSkin`. Each skin has
/// several variants that appear at random so repeated flights feel fresh.
public enum AircraftVariant: String, CaseIterable, Codable, Equatable, Sendable {
    // airplane
    case origami
    case jet
    case stealth
    case glider
    // rocket
    case apollo
    case titan
    case falcon
    case shuttle
    // ufo
    case saucer
    case orb
    case pyramid
    case cube

    public var skin: AircraftSkin {
        switch self {
        case .origami, .jet, .stealth, .glider:
            .airplane
        case .apollo, .titan, .falcon, .shuttle:
            .rocket
        case .saucer, .orb, .pyramid, .cube:
            .ufo
        }
    }

    /// All variants belonging to a skin, in declaration order.
    public static func variants(for skin: AircraftSkin) -> [AircraftVariant] {
        AircraftVariant.allCases.filter { $0.skin == skin }
    }

    /// The canonical variant for a skin (used as a stable fallback).
    public static func `default`(for skin: AircraftSkin) -> AircraftVariant {
        switch skin {
        case .airplane: .origami
        case .rocket: .apollo
        case .ufo: .saucer
        }
    }

    /// Deterministically pick a variant for a skin from a stable byte seed.
    /// In production the seed is a random flight UUID byte, so the variant is
    /// effectively random; tests can pin the seed for predictable output.
    public static func derived(for skin: AircraftSkin, seed: UInt8) -> AircraftVariant {
        let options = variants(for: skin)
        guard !options.isEmpty else { return .default(for: skin) }
        return options[Int(seed) % options.count]
    }
}

/// Where the message banner attaches to the aircraft, matching the prototype:
/// `tail` trails the banner behind the craft on a wavy ribbon + dashed rope;
/// `belly` hangs it underneath on a swinging string. Chosen at random per flight.
public enum FlightAttachment: String, CaseIterable, Codable, Equatable, Sendable {
    case tail
    case belly

    /// Deterministic ~50/50 pick from a stable byte seed (a flight UUID byte in
    /// production → effectively random; pinned in tests).
    public static func derived(seed: UInt8) -> FlightAttachment {
        seed % 2 == 0 ? .tail : .belly
    }
}

public enum FlightSource: String, Codable, Equatable, Sendable {
    case webhook
    case cli
    case cursor
    case vscode
    case claude
    case codex
    case claudeCode = "claude-code"
    case urlScheme
    case menuBar
    case unknown

    public var displayName: String {
        switch self {
        case .webhook:
            "Webhook"
        case .cli:
            "CLI"
        case .cursor:
            "Cursor"
        case .vscode:
            "VS Code"
        case .claude:
            "Claude"
        case .codex:
            "Codex"
        case .claudeCode:
            "Claude Code"
        case .urlScheme:
            "URL Scheme"
        case .menuBar:
            "Menu"
        case .unknown:
            "Unknown"
        }
    }

    public static func externalTriggerSource(rawValue: String) -> FlightSource? {
        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case FlightSource.cli.rawValue:
            .cli
        case FlightSource.cursor.rawValue:
            .cursor
        case FlightSource.vscode.rawValue, "vs code", "vs-code", "vs_code":
            .vscode
        case FlightSource.claude.rawValue:
            .claude
        case FlightSource.codex.rawValue:
            .codex
        case FlightSource.claudeCode.rawValue, "claudecode", "claude_code", "claude code":
            .claudeCode
        default:
            nil
        }
    }

    public static func externalWebhookSource(rawValue: String) -> FlightSource? {
        externalTriggerSource(rawValue: rawValue)
    }

    // Only the tools FlyBy's Watch mode actually monitors (Codex ~/.codex,
    // Claude Code ~/.claude/projects) get a customizable accent. The other
    // FlightSource cases stay in the enum for compatibility but aren't surfaced
    // in Settings.
    public static let customizableAccentSources: [FlightSource] = [
        .codex,
        .claudeCode
    ]

    public var supportsCustomAccentColor: Bool {
        Self.customizableAccentSources.contains(self)
    }

    public var visualProfile: FlightSourceVisualProfile {
        switch self {
        case .codex:
            FlightSourceVisualProfile(source: self, accentColor: .codexBlue)
        case .cursor:
            FlightSourceVisualProfile(source: self, accentColor: .cursorAmber)
        case .vscode:
            FlightSourceVisualProfile(source: self, accentColor: .vscodeBlue)
        case .claude:
            FlightSourceVisualProfile(source: self, accentColor: .claudeViolet)
        case .claudeCode:
            FlightSourceVisualProfile(source: self, accentColor: .claudeCodeCoral)
        case .cli:
            FlightSourceVisualProfile(source: self, accentColor: .cliGreen)
        case .webhook, .urlScheme, .menuBar, .unknown:
            FlightSourceVisualProfile(source: self, accentColor: nil)
        }
    }
}

public struct FlightRequest: Equatable, Sendable {
    public static let defaultMessage = "Task completed"
    public static let maximumMessageLength = 42

    public let message: String
    public let skin: AircraftSkin
    public let source: FlightSource
    /// Optional catalog key overriding the skin's default banner badge (the timer
    /// uses "完成 / DONE" instead of the airplane's "通过 / PASS"). nil = skin default.
    public let badgeKey: String?
    /// When true, the launched flight's skin is derived at random per-flight so
    /// repeated completions vary; `skin` then acts only as a fallback. When false
    /// (default) `skin` is used verbatim — preview flights pick a specific craft.
    public let randomizeSkin: Bool

    public init(message: String, skin: AircraftSkin, source: FlightSource, badgeKey: String? = nil, randomizeSkin: Bool = false) {
        self.message = Self.normalizedMessage(message)
        self.skin = skin
        self.source = source
        self.badgeKey = badgeKey
        self.randomizeSkin = randomizeSkin
    }

    private static func normalizedMessage(_ message: String) -> String {
        let singleLine = message.flybySingleLineMessage
        guard !singleLine.isEmpty else { return defaultMessage }
        return String(singleLine.prefix(maximumMessageLength))
    }
}

public struct FlightPayload: Identifiable, Equatable, Sendable {
    public let id: FlightID
    public let message: String
    public let skin: AircraftSkin
    public let variant: AircraftVariant
    public let attachmentStyle: FlightAttachment
    public let source: FlightSource
    public let lane: Int
    public let speedFactor: Double
    public let scale: Double
    public let createdAt: Date
    public let sourceAccentColorOverride: FlightVisualColor?
    public let badgeKey: String?

    public init(
        id: FlightID = FlightID(),
        message: String,
        skin: AircraftSkin,
        variant: AircraftVariant? = nil,
        attachmentStyle: FlightAttachment? = nil,
        source: FlightSource,
        lane: Int,
        speedFactor: Double,
        scale: Double,
        createdAt: Date,
        sourceAccentColorOverride: FlightVisualColor? = nil,
        badgeKey: String? = nil
    ) {
        self.id = id
        self.message = message
        self.skin = skin
        self.variant = variant ?? AircraftVariant.derived(for: skin, seed: id.uuid.0)
        self.attachmentStyle = attachmentStyle ?? FlightAttachment.derived(seed: id.uuid.1)
        self.source = source
        self.lane = lane
        self.speedFactor = speedFactor
        self.scale = scale
        self.createdAt = createdAt
        self.badgeKey = badgeKey
        if source.supportsCustomAccentColor,
           let sourceAccentColorOverride,
           sourceAccentColorOverride.isDisplaySafe {
            self.sourceAccentColorOverride = sourceAccentColorOverride
        } else {
            self.sourceAccentColorOverride = nil
        }
    }

    public var bannerAccentColor: FlightVisualColor {
        sourceAccentColorOverride ?? source.visualProfile.accentColor ?? skin.defaultAccentColor
    }

    public var aircraftAccentColor: FlightVisualColor {
        sourceAccentColorOverride ?? source.visualProfile.accentColor ?? skin.defaultAccentColor
    }

    public func applyingSourceAccentColor(_ color: FlightVisualColor?) -> FlightPayload {
        FlightPayload(
            id: id,
            message: message,
            skin: skin,
            variant: variant,
            attachmentStyle: attachmentStyle,
            source: source,
            lane: lane,
            speedFactor: speedFactor,
            scale: scale,
            createdAt: createdAt,
            sourceAccentColorOverride: color,
            badgeKey: badgeKey
        )
    }
}

public enum ScheduleResult: Equatable, Sendable {
    case launch(FlightPayload)
    case queued(position: Int)
    case overload(FlightPayload)
    case suppressed
    case queueFull(limit: Int)

    /// Whether presenting this result should count toward lifetime pilot stats
    /// (`totalFlights`) and the day-over-day streak. Only a real launch is a
    /// task-completion event; a `.overload` warning is shown to the user but is
    /// system-generated noise, so it must not inflate the stats or streak.
    public var countsAsPilotFlight: Bool {
        switch self {
        case .launch:
            true
        case .overload, .queued, .suppressed, .queueFull:
            false
        }
    }
}

public struct FlightLogEntry: Identifiable, Codable, Equatable, Sendable {
    public static let maximumMessageLength = 160

    public enum Status: String, Codable, Equatable, Sendable {
        case success
        case queued
        case warn
        case blocked

        public var localizationKey: String {
            switch self {
            case .success:
                "flight.status.success"
            case .queued:
                "flight.status.queued"
            case .warn:
                "flight.status.warn"
            case .blocked:
                "flight.status.blocked"
            }
        }
    }

    public let id: UUID
    public let date: Date
    public let message: String
    public let skin: AircraftSkin
    public let status: Status
    public let source: FlightSource

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case message
        case skin
        case status
        case source
    }

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        message: String,
        skin: AircraftSkin,
        status: Status,
        source: FlightSource = .unknown
    ) {
        self.id = id
        self.date = date
        self.message = Self.normalizedMessage(message)
        self.skin = skin
        self.status = status
        self.source = source
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            date: try container.decode(Date.self, forKey: .date),
            message: try container.decode(String.self, forKey: .message),
            skin: try container.decode(AircraftSkin.self, forKey: .skin),
            status: try container.decode(Status.self, forKey: .status),
            source: try container.decodeIfPresent(FlightSource.self, forKey: .source) ?? .unknown
        )
    }

    private static func normalizedMessage(_ message: String) -> String {
        let singleLine = message.flybySingleLineMessage
        guard !singleLine.isEmpty else { return "Log event" }
        guard singleLine.count > maximumMessageLength else { return singleLine }
        return String(singleLine.prefix(maximumMessageLength - 3)) + "..."
    }

    public static func displayTime(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    public var sourceAccentColor: FlightVisualColor? {
        source.visualProfile.accentColor
    }
}

private extension String {
    var flybySingleLineMessage: String {
        split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}
