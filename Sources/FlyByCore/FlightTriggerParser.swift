import Foundation

public enum FlightTriggerParserError: LocalizedError, Equatable {
    case malformedURLString
    case unsupportedScheme(String?)
    case unsupportedEndpoint(String)
    case unsafeURLComponents
    case unsupportedSkin(String)
    case unsupportedSource(String)
    case duplicateQueryItem(String)
    case unsupportedWebhookPort(Int?, expected: UInt16)

    public var errorDescription: String? {
        switch self {
        case .malformedURLString:
            return "Malformed trigger URL."
        case .unsupportedScheme(let scheme):
            if let scheme, !scheme.isEmpty {
                return "Unsupported trigger scheme: \(scheme)."
            }
            return "Unsupported trigger scheme."
        case .unsupportedEndpoint(let endpoint):
            return "Unsupported trigger endpoint: \(endpoint)."
        case .unsafeURLComponents:
            return "Unsupported trigger URL contains userinfo or fragment."
        case .unsupportedSkin(let skin):
            return "Unsupported skin: \(skin)."
        case .unsupportedSource(let source):
            return "Unsupported source: \(source)."
        case .duplicateQueryItem(let name):
            return "Duplicate trigger query item: \(name)."
        case .unsupportedWebhookPort(let port, let expected):
            if let port {
                return "Unsupported webhook port: \(port). Expected \(expected)."
            }
            return "Unsupported webhook port. Expected \(expected)."
        }
    }
}

public enum FlightTriggerRejectionDiagnostic {
    public static func message(urlString: String, error: Error) -> String {
        let summary: String?
        if let parserError = error as? FlightTriggerParserError,
           parserError == .malformedURLString {
            summary = nil
        } else {
            summary = sanitizedURLSummary(urlString)
        }

        let parts = [
            "Rejected malformed trigger:",
            error.localizedDescription,
            summary
        ].compactMap { part -> String? in
            guard let part, !part.isEmpty else { return nil }
            return part
        }

        return parts.joined(separator: " ")
    }

    private static func sanitizedURLSummary(_ urlString: String) -> String? {
        guard let components = URLComponents(string: urlString) else {
            return nil
        }

        let scheme = components.scheme?.lowercased()
        let path = components.path.isEmpty ? "/" : components.path

        if let scheme, !scheme.isEmpty {
            return "\(scheme) \(path)"
        }

        return path.isEmpty ? nil : path
    }
}

public enum FlightTriggerParser {
    public static func parse(url: URL, expectedWebhookPort: UInt16? = nil) throws -> FlightRequest {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let scheme = url.scheme?.lowercased()

        guard components?.user == nil,
              components?.password == nil,
              components?.fragment == nil else {
            throw FlightTriggerParserError.unsafeURLComponents
        }

        let transportSource: FlightSource
        switch scheme {
        case "http":
            let host = url.host?.lowercased()
            guard host == "localhost" || host == "127.0.0.1" || host == "::1" else {
                throw FlightTriggerParserError.unsupportedEndpoint(url.path.isEmpty ? "non-loopback host" : url.path)
            }
            guard url.path == "/fly" else {
                throw FlightTriggerParserError.unsupportedEndpoint(url.path)
            }
            if let expectedWebhookPort,
               url.port != Int(expectedWebhookPort) {
                throw FlightTriggerParserError.unsupportedWebhookPort(url.port, expected: expectedWebhookPort)
            }
            transportSource = .webhook
        case "flyby":
            let target = Self.urlSchemeEndpoint(for: url)
            guard target.isEmpty || target == "fly" else {
                throw FlightTriggerParserError.unsupportedEndpoint(target)
            }
            transportSource = .urlScheme
        default:
            throw FlightTriggerParserError.unsupportedScheme(scheme)
        }

        let queryItems = queryItems(from: components)
        try queryItems.throwIfDuplicateSemanticTriggerItems()
        let message = queryItems.value(for: "msg")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let skinValue = queryItems.nonEmptyValue(for: "skin")?.lowercased()
        let skin: AircraftSkin
        if let skinValue {
            guard let parsedSkin = AircraftSkin(rawValue: skinValue) else {
                throw FlightTriggerParserError.unsupportedSkin(skinValue)
            }
            skin = parsedSkin
        } else {
            skin = .airplane
        }
        let source = try queryItems.sourceOverride(defaultSource: transportSource)

        return FlightRequest(
            message: message?.isEmpty == false ? message! : FlightRequest.defaultMessage,
            skin: skin,
            source: source
        )
    }

    public static func diagnosticSource(for url: URL) -> FlightSource {
        let transportSource = transportSource(for: url.scheme)
        let queryItems = queryItems(from: URLComponents(url: url, resolvingAgainstBaseURL: false))
        return queryItems.diagnosticSource(defaultSource: transportSource)
    }

    private static func transportSource(for scheme: String?) -> FlightSource {
        switch scheme?.lowercased() {
        case "http":
            .webhook
        case "flyby":
            .urlScheme
        default:
            .unknown
        }
    }

    private static func urlSchemeEndpoint(for url: URL) -> String {
        let host = url.host?.lowercased()
        let pathComponents = url.path
            .split(separator: "/")
            .map { String($0).lowercased() }

        if let host, !host.isEmpty {
            return ([host] + pathComponents).joined(separator: "/")
        }

        return pathComponents.joined(separator: "/")
    }

    private static func queryItems(from components: URLComponents?) -> [URLQueryItem] {
        guard var components else { return [] }
        if let percentEncodedQuery = components.percentEncodedQuery {
            components.percentEncodedQuery = percentEncodedQuery.replacingOccurrences(of: "+", with: "%20")
        }
        return components.queryItems ?? []
    }
}

private extension Array where Element == URLQueryItem {
    func throwIfDuplicateSemanticTriggerItems() throws {
        for name in ["msg", "skin", "source"] {
            let matches = filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
            if matches.count > 1 {
                throw FlightTriggerParserError.duplicateQueryItem(name)
            }
        }
    }

    func value(for name: String) -> String? {
        first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    func nonEmptyValue(for name: String) -> String? {
        guard let value = value(for: name)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }
        return value
    }

    func sourceOverride(defaultSource: FlightSource) throws -> FlightSource {
        guard let value = nonEmptyValue(for: "source") else {
            return defaultSource
        }

        guard let externalSource = FlightSource.externalTriggerSource(rawValue: value) else {
            throw FlightTriggerParserError.unsupportedSource(value)
        }

        return externalSource
    }

    func diagnosticSource(defaultSource: FlightSource) -> FlightSource {
        let sourceItems = filter { $0.name.caseInsensitiveCompare("source") == .orderedSame }
        guard sourceItems.count == 1,
              let value = sourceItems[0].value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty,
              let source = FlightSource.externalTriggerSource(rawValue: value) else {
            return defaultSource
        }

        return source
    }
}
