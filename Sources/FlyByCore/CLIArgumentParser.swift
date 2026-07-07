import Foundation

public struct CLITriggerCommand: Equatable, Sendable {
    public let request: FlightRequest
    public let port: UInt16

    public init(request: FlightRequest, port: UInt16) {
        self.request = request
        self.port = port
    }
}

public enum CodexNotifyParser {
    /// Builds a trigger command from an OpenAI Codex CLI `notify` event payload.
    /// Codex passes the event as a single JSON string argument; it only emits
    /// `agent-turn-complete` today. Returns a command only for that event, and
    /// nil for any other event or an unparseable payload — so a failure here
    /// never disrupts the Codex session.
    public static func command(fromEventJSON json: String, port: UInt16 = FlyByPortPolicy.defaultPort) -> CLITriggerCommand? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "agent-turn-complete" else {
            return nil
        }
        let assistantMessage = ((object["last-assistant-message"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let message = assistantMessage.isEmpty ? "Codex task complete" : assistantMessage
        return CLITriggerCommand(
            request: FlightRequest(message: message, skin: .rocket, source: .codex),
            port: port
        )
    }
}

public enum CLIArgumentParserError: Error, Equatable, LocalizedError {
    case helpRequested
    case missingValue(String)
    case invalidPort(String)
    case invalidSkin(String)
    case invalidSource(String)
    case duplicateOption(String)
    case unknownArgument(String)

    public var errorDescription: String? {
        switch self {
        case .helpRequested:
            return nil
        case .missingValue(let option):
            return "Missing value for \(option)."
        case .invalidPort(let value):
            return "Invalid port: \(value)."
        case .invalidSkin(let value):
            return "Invalid skin: \(value). Use airplane, rocket, or ufo."
        case .invalidSource(let value):
            return "Invalid source: \(value). Use cli, codex, cursor, vscode, claude, or claude-code."
        case .duplicateOption(let value):
            return "Duplicate option: \(value)."
        case .unknownArgument(let value):
            return "Unknown argument: \(value)."
        }
    }
}

public enum CLIArgumentParser {
    public static let usage = """
    Usage: flyby [--msg "Build Success"] [--skin rocket] [--source codex] [--port 9999]

    Options:
      -m, --msg, --message        Message to show on the flight banner.
      --msg=Build, --message=Done Equals-style message for scripts.
      --skin airplane|rocket|ufo  Aircraft skin.
      --skin=rocket               Equals-style skin option.
      -p, --port                  Local FlyBy webhook port.
      --port=9999                 Equals-style port option.
      --source cli|codex|cursor|vscode|claude|claude-code
                                  External tool source label.
      --source=codex              Equals-style source option.
      -h, --help                  Show this help text.
    """

    public static func parse(_ arguments: [String]) throws -> CLITriggerCommand {
        var message: String?
        var skin = AircraftSkin.airplane
        var source = FlightSource.cli
        var port: UInt16 = FlyByPortPolicy.defaultPort
        var seenValueOptions: Set<String> = []

        var index = Self.isExecutableArgument(arguments.first) ? 1 : 0

        while index < arguments.count {
            let argument = arguments[index]

            switch argument {
            case "-h", "--help", "help":
                throw CLIArgumentParserError.helpRequested
            case "-m", "--msg", "--message":
                try markValueOption("--msg", seen: &seenValueOptions)
                let value = try value(after: argument, in: arguments, at: index)
                message = value
                index += 2
            case "--skin":
                try markValueOption("--skin", seen: &seenValueOptions)
                let value = try requiredValue(after: argument, in: arguments, at: index).lowercased()
                guard let parsedSkin = AircraftSkin(rawValue: value) else {
                    throw CLIArgumentParserError.invalidSkin(value)
                }
                skin = parsedSkin
                index += 2
            case "--port", "-p":
                try markValueOption("--port", seen: &seenValueOptions)
                let value = try requiredValue(after: argument, in: arguments, at: index)
                guard let parsedPort = UInt16(value), FlyByPortPolicy.isAllowed(parsedPort) else {
                    throw CLIArgumentParserError.invalidPort(value)
                }
                port = parsedPort
                index += 2
            case "--source":
                try markValueOption("--source", seen: &seenValueOptions)
                let value = try requiredValue(after: argument, in: arguments, at: index)
                guard let parsedSource = FlightSource.externalTriggerSource(rawValue: value) else {
                    throw CLIArgumentParserError.invalidSource(value)
                }
                source = parsedSource
                index += 2
            default:
                if let option = LongEqualsOption(argument) {
                    switch option.name {
                    case "--msg", "--message":
                        try markValueOption("--msg", seen: &seenValueOptions)
                        message = option.value
                    case "--skin":
                        try markValueOption("--skin", seen: &seenValueOptions)
                        let value = try requiredEqualsValue(option).lowercased()
                        guard let parsedSkin = AircraftSkin(rawValue: value) else {
                            throw CLIArgumentParserError.invalidSkin(value)
                        }
                        skin = parsedSkin
                    case "--port":
                        try markValueOption("--port", seen: &seenValueOptions)
                        let value = try requiredEqualsValue(option)
                        guard let parsedPort = UInt16(value), FlyByPortPolicy.isAllowed(parsedPort) else {
                            throw CLIArgumentParserError.invalidPort(value)
                        }
                        port = parsedPort
                    case "--source":
                        try markValueOption("--source", seen: &seenValueOptions)
                        let value = try requiredEqualsValue(option)
                        guard let parsedSource = FlightSource.externalTriggerSource(rawValue: value) else {
                            throw CLIArgumentParserError.invalidSource(value)
                        }
                        source = parsedSource
                    default:
                        throw CLIArgumentParserError.unknownArgument(argument)
                    }
                } else {
                    throw CLIArgumentParserError.unknownArgument(argument)
                }
                index += 1
            }
        }

        let request = FlightRequest(
            message: message?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? message! : FlightRequest.defaultMessage,
            skin: skin,
            source: source
        )

        return CLITriggerCommand(request: request, port: port)
    }

    private static func markValueOption(_ canonicalName: String, seen: inout Set<String>) throws {
        guard seen.insert(canonicalName).inserted else {
            throw CLIArgumentParserError.duplicateOption(canonicalName)
        }
    }

    private static func value(after option: String, in arguments: [String], at index: Int) throws -> String {
        let valueIndex = index + 1
        guard arguments.indices.contains(valueIndex) else {
            throw CLIArgumentParserError.missingValue(option)
        }
        let value = arguments[valueIndex]
        guard !isOptionArgument(value) else {
            throw CLIArgumentParserError.missingValue(option)
        }
        return value
    }

    private static func requiredValue(after option: String, in arguments: [String], at index: Int) throws -> String {
        let value = try value(after: option, in: arguments, at: index)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            throw CLIArgumentParserError.missingValue(option)
        }
        guard !isOptionArgument(value) else {
            throw CLIArgumentParserError.missingValue(option)
        }
        return value
    }

    private static func isExecutableArgument(_ argument: String?) -> Bool {
        guard let argument else { return false }
        let executableName = URL(fileURLWithPath: argument).lastPathComponent
        return executableName == "flyby" || executableName == "FlyByCLI"
    }

    private static func isOptionArgument(_ argument: String) -> Bool {
        if isKnownOptionName(argument) {
            return true
        }
        if let option = LongEqualsOption(argument) {
            return isKnownOptionName(option.name)
        }
        return false
    }

    private static func requiredEqualsValue(_ option: LongEqualsOption) throws -> String {
        let value = option.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            throw CLIArgumentParserError.missingValue(option.name)
        }
        return value
    }

    private static func isKnownOptionName(_ argument: String) -> Bool {
        argument == "-m" ||
            argument == "--msg" ||
            argument == "--message" ||
            argument == "--skin" ||
            argument == "-p" ||
            argument == "--port" ||
            argument == "--source" ||
            argument == "-h" ||
            argument == "--help"
    }
}

private struct LongEqualsOption {
    let name: String
    let value: String

    init?(_ argument: String) {
        guard argument.hasPrefix("--"),
              let separator = argument.firstIndex(of: "=") else {
            return nil
        }

        name = String(argument[..<separator])
        value = String(argument[argument.index(after: separator)...])
    }
}
