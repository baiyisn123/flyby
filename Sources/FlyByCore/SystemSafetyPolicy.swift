import Foundation

public enum SystemSignalState: Equatable, Sendable {
    case active
    case inactive
    case unknown
}

public enum SafetyBlockReason: Equatable, Sendable {
    case monitoringPaused
    case presentationMode
    case focusMode
    case screenSharing
    case fullscreen
    case systemContextUnknown

    public var localizationKey: String {
        switch self {
        case .monitoringPaused:
            "safety.reason.monitoringPaused"
        case .presentationMode:
            "safety.reason.presentationMode"
        case .focusMode:
            "safety.reason.focusMode"
        case .screenSharing:
            "safety.reason.screenSharing"
        case .fullscreen:
            "safety.reason.fullscreen"
        case .systemContextUnknown:
            "safety.reason.contextUnknown"
        }
    }
}

public enum SafetyDecision: Equatable, Sendable {
    case allowAnimation
    case logOnly(SafetyBlockReason)
}

public struct SystemSafetyContext: Equatable, Sendable {
    public var isMonitoring: Bool
    public var presentationMode: Bool
    public var focusMode: SystemSignalState
    public var screenSharing: SystemSignalState
    public var fullscreen: SystemSignalState
    public var strictUnknownSystemSignals: Bool

    public init(
        isMonitoring: Bool = true,
        presentationMode: Bool = false,
        focusMode: SystemSignalState = .unknown,
        screenSharing: SystemSignalState = .unknown,
        fullscreen: SystemSignalState = .unknown,
        strictUnknownSystemSignals: Bool = false
    ) {
        self.isMonitoring = isMonitoring
        self.presentationMode = presentationMode
        self.focusMode = focusMode
        self.screenSharing = screenSharing
        self.fullscreen = fullscreen
        self.strictUnknownSystemSignals = strictUnknownSystemSignals
    }
}

public enum SystemSafetyPolicy {
    public static func evaluate(_ context: SystemSafetyContext) -> SafetyDecision {
        guard context.isMonitoring else {
            return .logOnly(.monitoringPaused)
        }

        if context.presentationMode {
            return .logOnly(.presentationMode)
        }
        if context.focusMode == .active {
            return .logOnly(.focusMode)
        }
        if context.screenSharing == .active {
            return .logOnly(.screenSharing)
        }
        if context.fullscreen == .active {
            return .logOnly(.fullscreen)
        }

        if context.strictUnknownSystemSignals,
           context.focusMode == .unknown || context.screenSharing == .unknown || context.fullscreen == .unknown {
            return .logOnly(.systemContextUnknown)
        }

        return .allowAnimation
    }
}
