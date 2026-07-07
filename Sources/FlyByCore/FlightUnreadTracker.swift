import Foundation

public struct FlightUnreadTracker: Equatable, Sendable {
    private var unreadFlightIDs: Set<FlightID> = []

    public init() {}

    public var hasUnread: Bool {
        !unreadFlightIDs.isEmpty
    }

    public mutating func markUnread(_ id: FlightID) {
        unreadFlightIDs.insert(id)
    }

    public mutating func markAcknowledged(_ id: FlightID) {
        unreadFlightIDs.remove(id)
    }

    public mutating func markAllRead() {
        unreadFlightIDs.removeAll(keepingCapacity: true)
    }
}
