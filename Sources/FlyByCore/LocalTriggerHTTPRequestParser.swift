import Foundation

public enum LocalTriggerHTTPRoute: Equatable, Sendable {
    case trigger(URL)
    case preflight
    case unsupported
}

public enum LocalTriggerHTTPRequestBufferResult: Equatable, Sendable {
    case awaitingMoreData
    case ready(String)
    case unreadable
    case tooLarge
}

public enum LocalTriggerHTTPRejectionDiagnostic {
    public static func summary(for request: String) -> String {
        let firstLine = request.components(separatedBy: "\r\n").first ?? request
        let parts = firstLine.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 3,
              !parts[0].isEmpty,
              !parts[1].isEmpty,
              let method = sanitizedMethod(String(parts[0])) else {
            return "unsupported localhost request"
        }

        return "\(method) \(safePath(from: String(parts[1])))"
    }

    private static func safePath(from target: String) -> String {
        if let components = URLComponents(string: target),
           !components.path.isEmpty {
            return components.path
        }

        return "unsupported target"
    }

    private static func sanitizedMethod(_ method: String) -> String? {
        let scalars = method.unicodeScalars
        guard !scalars.isEmpty,
              scalars.allSatisfy(isAllowedMethodCharacter) else {
            return nil
        }
        return method.uppercased()
    }

    private static func isAllowedMethodCharacter(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.value {
        case 0x30...0x39, 0x41...0x5A, 0x61...0x7A:
            return true
        case 0x21, 0x23...0x27, 0x2A, 0x2B, 0x2D, 0x2E, 0x5E, 0x5F, 0x60, 0x7C, 0x7E:
            return true
        default:
            return false
        }
    }
}

public struct LocalTriggerHTTPRequestBuffer: Sendable {
    public static let defaultMaximumHeaderBytes = 8192

    private let maximumHeaderBytes: Int
    private var data = Data()

    public init(maximumHeaderBytes: Int = Self.defaultMaximumHeaderBytes) {
        self.maximumHeaderBytes = max(1, maximumHeaderBytes)
    }

    public mutating func append(_ chunk: Data) -> LocalTriggerHTTPRequestBufferResult {
        data.append(chunk)

        guard data.count <= maximumHeaderBytes else {
            return .tooLarge
        }

        let headerTerminator = Data("\r\n\r\n".utf8)
        guard let range = data.range(of: headerTerminator) else {
            return .awaitingMoreData
        }

        let headerData = data.prefix(upTo: range.upperBound)
        guard let request = String(data: headerData, encoding: .utf8) else {
            return .unreadable
        }

        return .ready(request)
    }
}

public enum LocalTriggerHTTPRequestParser {
    public static func parse(_ request: String, port: UInt16) -> LocalTriggerHTTPRoute {
        let lines = request.components(separatedBy: "\r\n")
        guard let firstLine = lines.first else {
            return .unsupported
        }

        guard let requestLine = parseRequestLine(firstLine),
              isAllowedHTTPVersion(requestLine.version) else {
            return .unsupported
        }

        let method = requestLine.method.uppercased()
        let target = requestLine.target
        let httpVersion = requestLine.version.uppercased()
        let headerLines = Array(lines.dropFirst())

        guard areAllowedHeaderLines(headerLines) else {
            return .unsupported
        }
        guard let targetComponents = URLComponents(string: target),
              targetComponents.path == "/fly" else {
            return .unsupported
        }
        guard isAllowedRequestTargetForm(targetComponents) else {
            return .unsupported
        }
        guard isAllowedTargetScheme(targetComponents.scheme) else {
            return .unsupported
        }
        guard isAllowedTargetHost(targetComponents.host) else {
            return .unsupported
        }
        guard isAllowedTargetPort(
            targetComponents.port,
            listenerPort: port,
            requiresExplicitPort: targetComponents.host != nil
        ) else {
            return .unsupported
        }
        guard isAllowedHostHeaders(
            headerLines,
            listenerPort: port,
            requiresHost: httpVersion == "HTTP/1.1"
        ) else {
            return .unsupported
        }

        switch method {
        case "OPTIONS":
            guard isAllowedPreflightHeaders(headerLines) else {
                return .unsupported
            }
            return .preflight
        case "GET":
            var components = URLComponents()
            components.scheme = "http"
            components.host = "localhost"
            components.port = Int(port)
            components.path = "/fly"
            components.percentEncodedQuery = targetComponents.percentEncodedQuery

            guard let url = components.url else {
                return .unsupported
            }
            return .trigger(url)
        default:
            return .unsupported
        }
    }

    private static func isAllowedRequestTargetForm(_ components: URLComponents) -> Bool {
        guard components.user == nil,
              components.password == nil,
              components.fragment == nil else {
            return false
        }

        if components.scheme != nil {
            return components.host != nil
        }

        return components.host == nil
            && components.port == nil
    }

    private static func isAllowedTargetHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else {
            return true
        }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }

    private static func isAllowedTargetPort(
        _ targetPort: Int?,
        listenerPort: UInt16,
        requiresExplicitPort: Bool = false
    ) -> Bool {
        guard let targetPort else {
            return !requiresExplicitPort
        }
        return targetPort == Int(listenerPort)
    }

    private static func isAllowedTargetScheme(_ scheme: String?) -> Bool {
        guard let scheme = scheme?.lowercased() else {
            return true
        }
        return scheme == "http"
    }

    private static func isAllowedHTTPVersion(_ version: String) -> Bool {
        let normalizedVersion = version.uppercased()
        return normalizedVersion == "HTTP/1.0" || normalizedVersion == "HTTP/1.1"
    }

    private static func parseRequestLine(_ line: String) -> (method: String, target: String, version: String)? {
        let parts = line.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts.allSatisfy({ !$0.isEmpty }) else {
            return nil
        }

        return (String(parts[0]), String(parts[1]), String(parts[2]))
    }

    private static func isAllowedPreflightHeaders(_ headerLines: [String]) -> Bool {
        let origins = headerLines.compactMap {
            headerValue(named: "Origin", from: $0)
        }
        let requestedMethods = headerLines.compactMap {
            headerValue(named: "Access-Control-Request-Method", from: $0)
        }
        guard origins.count == 1,
              isAllowedOriginHeaderValue(origins[0]) else {
            return false
        }
        guard requestedMethods.count == 1 else {
            return false
        }
        return requestedMethods[0].caseInsensitiveCompare("GET") == .orderedSame
    }

    private static func isAllowedHostHeaders(
        _ headerLines: [String],
        listenerPort: UInt16,
        requiresHost: Bool
    ) -> Bool {
        let hostValues = headerLines.compactMap { headerValue(named: "Host", from: $0) }
        guard hostValues.count <= 1 else {
            return false
        }
        guard let hostValue = hostValues.first else {
            return !requiresHost
        }
        return isAllowedHostHeaderValue(hostValue, listenerPort: listenerPort)
    }

    private static func headerValue(named headerName: String, from line: String) -> String? {
        let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return nil
        }

        let name = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.caseInsensitiveCompare(headerName) == .orderedSame else {
            return nil
        }

        return parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func areAllowedHeaderLines(_ headerLines: [String]) -> Bool {
        for line in headerLines {
            guard !line.isEmpty else {
                continue
            }
            guard let separator = line.firstIndex(of: ":") else {
                return false
            }

            let name = String(line[..<separator])
            guard !name.isEmpty,
                  name.allSatisfy(isAllowedHeaderNameCharacter) else {
                return false
            }
        }

        return true
    }

    private static func isAllowedHeaderNameCharacter(_ character: Character) -> Bool {
        guard character.unicodeScalars.count == 1,
              let scalar = character.unicodeScalars.first else {
            return false
        }

        switch scalar.value {
        case 0x30...0x39, 0x41...0x5A, 0x61...0x7A:
            return true
        case 0x21, 0x23...0x27, 0x2A, 0x2B, 0x2D, 0x2E, 0x5E, 0x5F, 0x60, 0x7C, 0x7E:
            return true
        default:
            return false
        }
    }

    private static func isAllowedHostHeaderValue(_ value: String, listenerPort: UInt16) -> Bool {
        guard !value.isEmpty,
              let components = URLComponents(string: "http://\(value)"),
              components.user == nil,
              components.password == nil,
              components.path.isEmpty,
              components.query == nil,
              components.fragment == nil,
              isAllowedTargetHost(components.host),
              isAllowedTargetPort(
                  components.port,
                  listenerPort: listenerPort,
                  requiresExplicitPort: true
              ) else {
            return false
        }
        return true
    }

    private static func isAllowedOriginHeaderValue(_ value: String) -> Bool {
        guard !value.isEmpty,
              let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              components.user == nil,
              components.password == nil,
              components.host?.isEmpty == false,
              components.query == nil,
              components.fragment == nil else {
            return false
        }

        return components.path.isEmpty || components.path == "/"
    }
}
