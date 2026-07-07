import Foundation

public enum FlightScalePreference: String, CaseIterable, Codable, Equatable, Sendable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"
    case random = "Random"

    public var localizationKey: String {
        switch self {
        case .small: "scale.small"
        case .medium: "scale.medium"
        case .large: "scale.large"
        case .random: "scale.random"
        }
    }

    /// Nominal size multiplier. Fixed presets return their tuned value; `.random`
    /// returns a representative midpoint for seedless contexts (e.g. previews) —
    /// the actual per-flight size is resolved by `multiplier(seed:)`.
    public var multiplier: Double {
        switch self {
        case .small: 0.82
        case .medium: 1.0
        case .large: 1.5
        case .random: 1.0
        }
    }

    /// The size multiplier for one flight. Fixed presets ignore the seed; `.random`
    /// maps the seed byte across the [small, large] range so a random flight stays
    /// clearly visible yet never screen-hogging. The seed is a flight UUID byte in
    /// production (effectively random) and pinned in tests.
    public func multiplier(seed: UInt8) -> Double {
        guard self == .random else { return multiplier }
        let lower = FlightScalePreference.small.multiplier
        let upper = FlightScalePreference.large.multiplier
        return lower + (Double(seed) / 255.0) * (upper - lower)
    }
}

public struct FlightPresentationSettings: Equatable, Sendable {
    public var speed: Double
    public var scale: FlightScalePreference

    public init(
        speed: Double = 50,
        scale: FlightScalePreference = .medium
    ) {
        let finiteSpeed = speed.isFinite ? speed : 50
        self.speed = min(max(finiteSpeed, 1), 100)
        self.scale = scale
    }

    public var speedLabelKey: String {
        switch speed {
        case ..<33:
            "speed.relaxed"
        case ..<66:
            "speed.standard"
        default:
            "speed.supersonic"
        }
    }

    public var speedMultiplier: Double {
        0.5 + speed / 100
    }

    public var scaleMultiplier: Double {
        scale.multiplier
    }

    public func apply(to payload: FlightPayload) -> FlightPayload {
        FlightPayload(
            id: payload.id,
            message: payload.message,
            skin: payload.skin,
            source: payload.source,
            lane: payload.lane,
            speedFactor: payload.speedFactor * speedMultiplier,
            scale: payload.scale * scale.multiplier(seed: payload.id.uuid.2),
            createdAt: payload.createdAt,
            sourceAccentColorOverride: payload.sourceAccentColorOverride,
            badgeKey: payload.badgeKey
        )
    }
}
