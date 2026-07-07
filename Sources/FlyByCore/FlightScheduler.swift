import Foundation

public struct FlightScheduler: Sendable {
    public let maxActiveFlights: Int
    public let maxQueuedFlights: Int
    public let burstLimit: Int
    public let burstWindow: TimeInterval

    private var activeLanes: [FlightID: Int] = [:]
    private var queue: [QueuedFlight] = []
    private var recentRequestDates: [Date] = []
    private var overloadSuppressionUntil: Date?

    public init(
        maxActiveFlights: Int = 10,
        maxQueuedFlights: Int = 50,
        burstLimit: Int = 20,
        burstWindow: TimeInterval = 1.0
    ) {
        self.maxActiveFlights = max(1, maxActiveFlights)
        self.maxQueuedFlights = max(1, maxQueuedFlights)
        self.burstLimit = max(1, burstLimit)
        self.burstWindow = Self.normalizedBurstWindow(burstWindow)
    }

    public mutating func submit(_ request: FlightRequest, now: Date = Date(), laneOverride: Int? = nil) -> ScheduleResult {
        if let overloadSuppressionUntil,
           now < overloadSuppressionUntil {
            return .suppressed
        }

        if let overloadSuppressionUntil,
           now >= overloadSuppressionUntil {
            self.overloadSuppressionUntil = nil
        }

        recentRequestDates = recentRequestDates.filter { now.timeIntervalSince($0) <= burstWindow }
        recentRequestDates.append(now)

        if recentRequestDates.count > burstLimit {
            let mergedCount = recentRequestDates.count
            overloadSuppressionUntil = now.addingTimeInterval(burstWindow)
            recentRequestDates.removeAll(keepingCapacity: true)
            let warning = QueuedFlight(
                request: FlightRequest(
                    message: "Overload warning: \(mergedCount) requests merged",
                    skin: .rocket,
                    source: request.source
                ),
                submittedAt: now,
                resultKind: .overload
            )
            let overloadID = FlightID()
            guard activeLanes.count < maxActiveFlights,
                  let lane = availableLane(preferredLane: preferredLane(for: overloadID, override: nil)) else {
                let window = burstWindow
                queue.removeAll { now.timeIntervalSince($0.submittedAt) <= window }
                return enqueue(warning)
            }

            let payload = makePayload(id: overloadID, request: warning.request, now: now, preferredLane: lane)
            activeLanes[payload.id] = payload.lane
            return .overload(payload)
        }

        let launchID = FlightID()
        guard activeLanes.count < maxActiveFlights,
              let lane = availableLane(preferredLane: preferredLane(for: launchID, override: laneOverride)) else {
            return enqueue(QueuedFlight(request: request, submittedAt: now, resultKind: .launch))
        }

        let payload = makePayload(id: launchID, request: request, now: now, preferredLane: lane)
        activeLanes[payload.id] = payload.lane
        return .launch(payload)
    }

    public mutating func complete(id: FlightID, now: Date = Date()) -> ScheduleResult? {
        activeLanes[id] = nil
        let nextID = FlightID()
        guard activeLanes.count < maxActiveFlights, !queue.isEmpty,
              let lane = availableLane(preferredLane: preferredLane(for: nextID, override: nil)) else {
            return nil
        }

        let queued = queue.removeFirst()
        let payload = makePayload(id: nextID, request: queued.request, now: now, preferredLane: lane)
        activeLanes[payload.id] = payload.lane
        switch queued.resultKind {
        case .launch:
            return .launch(payload)
        case .overload:
            return .overload(payload)
        }
    }

    private func firstAvailableLane() -> Int? {
        let occupied = Set(activeLanes.values)
        return (0..<maxActiveFlights).first { !occupied.contains($0) }
    }

    private func availableLane(preferredLane: Int?) -> Int? {
        let occupied = Set(activeLanes.values)
        if let preferredLane,
           (0..<maxActiveFlights).contains(preferredLane),
           !occupied.contains(preferredLane) {
            return preferredLane
        }
        return firstAvailableLane()
    }

    private mutating func enqueue(_ queuedFlight: QueuedFlight) -> ScheduleResult {
        guard queue.count < maxQueuedFlights else {
            return .queueFull(limit: maxQueuedFlights)
        }
        queue.append(queuedFlight)
        return .queued(position: queue.count)
    }

    private func makePayload(id: FlightID, request: FlightRequest, now: Date, preferredLane lane: Int) -> FlightPayload {
        let laneJitter = Double((lane % 4)) * 0.03
        let skin = request.randomizeSkin ? AircraftSkin.derived(seed: id.uuid.3) : request.skin
        return FlightPayload(
            id: id,
            message: request.message,
            skin: skin,
            source: request.source,
            lane: lane,
            speedFactor: 1.0 + laneJitter,
            scale: 0.96 + Double((lane % 3)) * 0.04,
            createdAt: now,
            badgeKey: request.badgeKey
        )
    }

    /// A per-flight preferred lane derived from its own id, so a lone flight lands
    /// on a random lane instead of always lane 0. `availableLane` falls back to any
    /// free lane when the preferred one is taken, keeping concurrent flights
    /// non-overlapping; an explicit override (frenzy's tidy row) wins outright.
    private func preferredLane(for id: FlightID, override: Int?) -> Int {
        override ?? Int(id.uuid.2) % maxActiveFlights
    }

    fileprivate static func normalizedBurstWindow(_ burstWindow: TimeInterval) -> TimeInterval {
        burstWindow.isFinite && burstWindow > 0 ? burstWindow : 1.0
    }
}

public struct FlightScheduleCompletion: Equatable, Sendable {
    public let screenID: String
    public let result: ScheduleResult?

    public init(screenID: String, result: ScheduleResult?) {
        self.screenID = screenID
        self.result = result
    }
}

public struct FlightScheduleBoard: Sendable {
    public let maxActiveFlightsPerScreen: Int
    public let maxQueuedFlightsPerScreen: Int
    public let burstLimitPerScreen: Int
    public let burstWindow: TimeInterval

    private var schedulersByScreen: [String: FlightScheduler] = [:]
    private var flightScreens: [FlightID: String] = [:]

    public init(
        maxActiveFlightsPerScreen: Int = 10,
        maxQueuedFlightsPerScreen: Int = 50,
        burstLimitPerScreen: Int = 20,
        burstWindow: TimeInterval = 1.0
    ) {
        self.maxActiveFlightsPerScreen = max(1, maxActiveFlightsPerScreen)
        self.maxQueuedFlightsPerScreen = max(1, maxQueuedFlightsPerScreen)
        self.burstLimitPerScreen = max(1, burstLimitPerScreen)
        self.burstWindow = FlightScheduler.normalizedBurstWindow(burstWindow)
    }

    public mutating func submit(
        _ request: FlightRequest,
        on screenID: String,
        now: Date = Date(),
        laneOverride: Int? = nil
    ) -> ScheduleResult {
        let screenID = normalizedScreenID(screenID)
        var scheduler = scheduler(for: screenID)
        let result = scheduler.submit(request, now: now, laneOverride: laneOverride)
        schedulersByScreen[screenID] = scheduler
        recordPresentedFlights(in: result, on: screenID)
        return result
    }

    public mutating func complete(id: FlightID, now: Date = Date()) -> FlightScheduleCompletion? {
        guard let screenID = flightScreens.removeValue(forKey: id) else {
            return nil
        }

        var scheduler = scheduler(for: screenID)
        let result = scheduler.complete(id: id, now: now)
        schedulersByScreen[screenID] = scheduler

        if let result {
            recordPresentedFlights(in: result, on: screenID)
        }

        return FlightScheduleCompletion(screenID: screenID, result: result)
    }

    public func screenID(for flightID: FlightID) -> String? {
        flightScreens[flightID]
    }

    private func scheduler(for screenID: String) -> FlightScheduler {
        schedulersByScreen[screenID] ?? FlightScheduler(
            maxActiveFlights: maxActiveFlightsPerScreen,
            maxQueuedFlights: maxQueuedFlightsPerScreen,
            burstLimit: burstLimitPerScreen,
            burstWindow: burstWindow
        )
    }

    private mutating func recordPresentedFlights(in result: ScheduleResult, on screenID: String) {
        switch result {
        case .launch(let payload), .overload(let payload):
            flightScreens[payload.id] = screenID
        case .queued, .suppressed, .queueFull:
            break
        }
    }

    private func normalizedScreenID(_ screenID: String) -> String {
        screenID.isEmpty ? "main" : screenID
    }
}

private struct QueuedFlight: Sendable {
    enum ResultKind: Sendable {
        case launch
        case overload
    }

    let request: FlightRequest
    let submittedAt: Date
    let resultKind: ResultKind
}
