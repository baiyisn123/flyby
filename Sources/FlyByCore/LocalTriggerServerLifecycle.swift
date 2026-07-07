import Foundation

public enum LocalTriggerServerLifecycle: Equatable, Sendable {
    case starting(port: UInt16)
    case restarting(port: UInt16)
    case listening(port: UInt16)
    case unavailable(port: UInt16, reason: String)
    case stopped(port: UInt16)

    public var port: UInt16 {
        switch self {
        case .starting(let port),
             .restarting(let port),
             .listening(let port),
             .unavailable(let port, _),
             .stopped(let port):
            return port
        }
    }

    public var reason: String? {
        switch self {
        case .unavailable(_, let reason):
            return reason
        case .starting, .restarting, .listening, .stopped:
            return nil
        }
    }

    public var isListening: Bool {
        if case .listening = self {
            return true
        }
        return false
    }

    public func displayText(for language: ResolvedLanguage) -> String {
        switch self {
        case .starting(let port):
            return LocalizationCatalog.format("server.lifecycle.starting", for: language, Int(port))
        case .restarting(let port):
            return LocalizationCatalog.format("server.lifecycle.restarting", for: language, Int(port))
        case .listening(let port):
            return LocalizationCatalog.format("server.lifecycle.listening", for: language, Int(port))
        case .unavailable(let port, _):
            return LocalizationCatalog.format("server.lifecycle.unavailable", for: language, Int(port))
        case .stopped(let port):
            return LocalizationCatalog.format("server.lifecycle.stopped", for: language, Int(port))
        }
    }
}
