import FlyByCore
import Foundation

@main
enum FlyByCLI {
    static func main() async {
        let arguments = CommandLine.arguments
        if arguments.dropFirst().first == "codex-notify" {
            await handleCodexNotify(arguments)
            return
        }
        do {
            let command = try CLIArgumentParser.parse(arguments)
            try await send(command)
            print("FlyBy launch request sent.")
        } catch CLIArgumentParserError.helpRequested {
            print(CLIArgumentParser.usage)
            Foundation.exit(0)
        } catch {
            fputs("flyby: \(error.localizedDescription)\n", stderr)
            Foundation.exit(1)
        }
    }

    /// Codex CLI `notify` target: `flyby codex-notify [--port N] <event-json>`.
    /// Codex appends the event payload as the final argument and only emits
    /// `agent-turn-complete` today. Stays silent and never exits non-zero, so a
    /// failure (e.g. FlyBy not running) can never disrupt the Codex session.
    private static func handleCodexNotify(_ arguments: [String]) async {
        let rest = Array(arguments.dropFirst(2))
        guard let eventJSON = rest.last else { return }
        let port = portOption(in: rest) ?? FlyByPortPolicy.defaultPort
        guard let command = CodexNotifyParser.command(fromEventJSON: eventJSON, port: port) else { return }
        try? await send(command)
    }

    private static func portOption(in arguments: [String]) -> UInt16? {
        for (index, argument) in arguments.enumerated() {
            if (argument == "--port" || argument == "-p"), index + 1 < arguments.count {
                return UInt16(arguments[index + 1])
            }
            if argument.hasPrefix("--port=") {
                return UInt16(argument.dropFirst("--port=".count))
            }
        }
        return nil
    }

    private static func send(_ command: CLITriggerCommand) async throws {
        let url = try CLITriggerURLFactory.url(for: command)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2.0
        configuration.timeoutIntervalForResource = 2.0
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw CLIError.serverRejected
        }
    }
}

private enum CLIError: LocalizedError {
    case serverRejected

    var errorDescription: String? {
        switch self {
        case .serverRejected: "FlyBy local server rejected the trigger request."
        }
    }
}
