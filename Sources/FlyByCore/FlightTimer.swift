import Foundation

/// A delightful timer: when the configured time is up, FlyBy flies the signature
/// flight to celebrate the completion — exactly like any other trigger, only this
/// one the user sets themselves. In pomodoro mode it cycles focus → break → focus,
/// flying on every transition. This is the testable state machine; the app layer
/// owns the per-second tick and reuses the normal flight path to actually fly.
public enum FlightTimerPhase: String, Equatable, Sendable {
    case idle
    case focus
    case rest
}

public struct FlightTimerSettings: Equatable, Sendable {
    public var focusMinutes: Int
    public var breakMinutes: Int
    /// false = a single one-shot timer; true = repeating focus/break cycles.
    public var pomodoro: Bool
    /// Optional user label flown on the banner when a focus block ends
    /// (e.g. "学习 3 小时"). nil/empty falls back to the localized default copy.
    public var customLabel: String?

    public init(focusMinutes: Int = 25, breakMinutes: Int = 5, pomodoro: Bool = false, customLabel: String? = nil) {
        self.focusMinutes = max(1, focusMinutes)
        self.breakMinutes = max(1, breakMinutes)
        self.pomodoro = pomodoro
        self.customLabel = customLabel
    }
}

/// Emitted when a phase finishes — the app fires a flight using `messageKey`,
/// or the user's custom label when `allowsCustomLabel` is true.
public struct FlightTimerCompletion: Equatable, Sendable {
    public let messageKey: String
    /// True when a focus block just ended (one-shot or pomodoro focus) — the only
    /// completion a custom label may override. Break completions keep fixed copy.
    public let allowsCustomLabel: Bool

    public init(messageKey: String, allowsCustomLabel: Bool) {
        self.messageKey = messageKey
        self.allowsCustomLabel = allowsCustomLabel
    }
}

public struct FlightTimerState: Equatable, Sendable {
    public private(set) var phase: FlightTimerPhase
    public private(set) var endsAt: Date?
    public var settings: FlightTimerSettings

    public init(settings: FlightTimerSettings = FlightTimerSettings()) {
        self.settings = settings
        self.phase = .idle
        self.endsAt = nil
    }

    public var isRunning: Bool { phase != .idle }

    /// Start a focus countdown. `focusMinutes` overrides the configured duration
    /// (used by the simple-timer presets); omit it for pomodoro.
    public mutating func start(focusMinutes: Int? = nil, now: Date) {
        if let focusMinutes {
            settings.focusMinutes = max(1, focusMinutes)
        }
        phase = .focus
        var seconds = Double(settings.focusMinutes) * 60
        #if DEBUG
        // Debug/demo hook: FLYBY_FAST_TIMER_SECONDS=10 makes any focus timer fire in
        // that many seconds (for screen recordings). Unset in tests and excluded from
        // release, so it never changes real behavior.
        if let raw = ProcessInfo.processInfo.environment["FLYBY_FAST_TIMER_SECONDS"],
           let override = TimeInterval(raw), override > 0 {
            seconds = override
        }
        #endif
        endsAt = now.addingTimeInterval(seconds)
    }

    public mutating func stop() {
        phase = .idle
        endsAt = nil
    }

    /// Seconds left in the current phase (0 when idle or already elapsed).
    public func remaining(at now: Date) -> TimeInterval {
        guard let endsAt else { return 0 }
        return max(0, endsAt.timeIntervalSince(now))
    }

    /// Call on each tick. If the current phase just elapsed, advances to the next
    /// phase and returns the completion (fly now); otherwise returns nil.
    public mutating func advance(to now: Date) -> FlightTimerCompletion? {
        guard let endsAt, phase != .idle, now >= endsAt else { return nil }

        switch phase {
        case .idle:
            return nil
        case .focus:
            if settings.pomodoro {
                phase = .rest
                self.endsAt = now.addingTimeInterval(Double(settings.breakMinutes) * 60)
                return FlightTimerCompletion(messageKey: "timer.focus.done", allowsCustomLabel: true)
            } else {
                phase = .idle
                self.endsAt = nil
                return FlightTimerCompletion(messageKey: "timer.done", allowsCustomLabel: true)
            }
        case .rest:
            phase = .focus
            self.endsAt = now.addingTimeInterval(Double(settings.focusMinutes) * 60)
            return FlightTimerCompletion(messageKey: "timer.rest.done", allowsCustomLabel: false)
        }
    }
}
