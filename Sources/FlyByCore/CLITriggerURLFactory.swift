import Foundation

public enum CLITriggerURLFactoryError: Error, Equatable, LocalizedError {
    case invalidURL

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Could not construct localhost trigger URL."
        }
    }
}

public enum CLITriggerURLFactory {
    public static func url(for command: CLITriggerCommand) throws -> URL {
        var components = URLComponents()
        components.scheme = "http"
        components.host = "127.0.0.1"
        components.port = Int(command.port)
        components.path = "/fly"
        components.queryItems = [
            URLQueryItem(name: "msg", value: command.request.message),
            URLQueryItem(name: "skin", value: command.request.skin.rawValue),
            URLQueryItem(name: "source", value: command.request.source.rawValue)
        ]

        guard let url = components.url else {
            throw CLITriggerURLFactoryError.invalidURL
        }
        return url
    }
}
