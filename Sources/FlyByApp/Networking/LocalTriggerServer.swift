import Foundation
import FlyByCore
import Network

final class LocalTriggerServer {
    private let port: UInt16
    private let onTrigger: @Sendable (URL) -> Void
    private let onRejected: @Sendable (String) -> Void
    private let onStateChange: @Sendable (LocalTriggerServerLifecycle) -> Void
    private let queue = DispatchQueue(label: "app.flyby.local-trigger-server")
    private var listener: NWListener?

    init(
        port: UInt16,
        onTrigger: @escaping @Sendable (URL) -> Void,
        onRejected: @escaping @Sendable (String) -> Void = { _ in },
        onStateChange: @escaping @Sendable (LocalTriggerServerLifecycle) -> Void = { _ in }
    ) {
        self.port = port
        self.onTrigger = onTrigger
        self.onRejected = onRejected
        self.onStateChange = onStateChange
    }

    func start() throws {
        guard let endpointPort = NWEndpoint.Port(rawValue: port) else {
            throw LocalTriggerServerError.invalidPort
        }

        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredInterfaceType = .loopback

        let listener = try NWListener(using: parameters, on: endpointPort)
        listener.stateUpdateHandler = { [weak self] state in
            self?.handle(state)
        }
        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        onStateChange(.starting(port: port))
        listener.start(queue: queue)
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(_ state: NWListener.State) {
        switch state {
        case .setup:
            onStateChange(.starting(port: port))
        case .waiting(let error):
            onStateChange(LocalTriggerServerLifecycle.unavailable(port: port, reason: error.localizedDescription))
        case .ready:
            onStateChange(LocalTriggerServerLifecycle.listening(port: port))
        case .failed(let error):
            onStateChange(LocalTriggerServerLifecycle.unavailable(port: port, reason: error.localizedDescription))
        case .cancelled:
            onStateChange(.stopped(port: port))
        @unknown default:
            onStateChange(LocalTriggerServerLifecycle.unavailable(port: port, reason: "Unknown listener state"))
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        let buffer = LocalTriggerHTTPRequestBuffer()
        receiveRequest(from: connection, buffer: buffer)
    }

    private func receiveRequest(from connection: NWConnection, buffer: LocalTriggerHTTPRequestBuffer) {
        var buffer = buffer
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { [weak self] data, _, isComplete, _ in
            guard let self else { return }

            guard let data, !data.isEmpty else {
                self.reject("Unreadable localhost request", on: connection)
                return
            }

            switch buffer.append(data) {
            case .awaitingMoreData:
                guard !isComplete else {
                    self.reject("Incomplete localhost request", on: connection)
                    return
                }
                self.receiveRequest(from: connection, buffer: buffer)
            case .ready(let request):
                self.sendResponse(for: self.route(request), on: connection)
            case .unreadable:
                self.reject("Unreadable localhost request", on: connection)
            case .tooLarge:
                self.reject("Oversized localhost request", on: connection)
            }
        }
    }

    private func route(_ request: String) -> LocalTriggerHTTPRoute {
        let route = LocalTriggerHTTPRequestParser.parse(request, port: port)
        switch route {
        case .trigger(let url):
            onTrigger(url)
        case .unsupported:
            onRejected(LocalTriggerHTTPRejectionDiagnostic.summary(for: request))
        case .preflight:
            break
        }
        return route
    }

    private func reject(_ reason: String, on connection: NWConnection) {
        onRejected(reason)
        sendResponse(for: .unsupported, on: connection)
    }

    private func sendResponse(for route: LocalTriggerHTTPRoute, on connection: NWConnection) {
        connection.send(content: Data(response(for: route).utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func response(for route: LocalTriggerHTTPRoute) -> String {
        let statusLine: String
        switch route {
        case .trigger, .preflight:
            statusLine = "HTTP/1.1 204 No Content"
        case .unsupported:
            statusLine = "HTTP/1.1 404 Not Found"
        }

        return """
        \(statusLine)\r
        Access-Control-Allow-Origin: *\r
        Access-Control-Allow-Methods: GET, OPTIONS\r
        Access-Control-Allow-Headers: Content-Type\r
        Access-Control-Allow-Private-Network: true\r
        Content-Length: 0\r
        \r

        """
    }
}

private enum LocalTriggerServerError: LocalizedError {
    case invalidPort

    var errorDescription: String? {
        switch self {
        case .invalidPort: "Invalid localhost port."
        }
    }
}
