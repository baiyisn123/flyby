import XCTest
@testable import FlyByCore

final class FlightSchedulerTests: XCTestCase {
    func testQueuesWhenTenFlightsAreAlreadyActiveThenLaunchesQueuedFlightOnCompletion() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)
        let baseDate = Date(timeIntervalSince1970: 1_000)
        var launchedIDs: [FlightID] = []
        var lanes: [Int] = []

        for index in 0..<10 {
            let result = scheduler.submit(makeRequest(message: "Flight \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.05))
            guard case let .launch(payload) = result else {
                return XCTFail("Expected first ten requests to launch")
            }
            launchedIDs.append(payload.id)
            lanes.append(payload.lane)
        }
        // Lanes are assigned randomly per-flight but must stay unique (no overlap)
        // and in range while all ten slots are occupied.
        XCTAssertEqual(Set(lanes).count, 10, "ten concurrent flights occupy ten distinct lanes")
        XCTAssertTrue(lanes.allSatisfy { (0..<10).contains($0) })

        let queuedResult = scheduler.submit(makeRequest(message: "Queued"), now: baseDate.addingTimeInterval(0.6))
        XCTAssertEqual(queuedResult, .queued(position: 1))

        let nextResult = scheduler.complete(id: launchedIDs[0])
        guard case let .launch(nextPayload) = nextResult else {
            return XCTFail("Expected queued request to launch after a lane opens")
        }
        XCTAssertEqual(nextPayload.message, "Queued")
        XCTAssertTrue((0..<10).contains(nextPayload.lane), "queued flight reuses a freed lane")
    }

    func testDropsQueueOverflowInsteadOfGrowingQueueWithoutBound() {
        var scheduler = FlightScheduler(maxActiveFlights: 1, maxQueuedFlights: 2, burstLimit: 100)
        let baseDate = Date(timeIntervalSince1970: 1_500)

        let firstResult = scheduler.submit(makeRequest(message: "Active"), now: baseDate)
        guard case let .launch(activePayload) = firstResult else {
            return XCTFail("Expected first request to occupy the only active lane")
        }

        XCTAssertEqual(
            scheduler.submit(makeRequest(message: "Queued 1"), now: baseDate.addingTimeInterval(0.1)),
            .queued(position: 1)
        )
        XCTAssertEqual(
            scheduler.submit(makeRequest(message: "Queued 2"), now: baseDate.addingTimeInterval(0.2)),
            .queued(position: 2)
        )
        XCTAssertEqual(
            scheduler.submit(makeRequest(message: "Dropped"), now: baseDate.addingTimeInterval(0.3)),
            .queueFull(limit: 2)
        )

        let firstCompletion = scheduler.complete(id: activePayload.id, now: baseDate.addingTimeInterval(1.0))
        guard case let .launch(firstQueuedPayload) = firstCompletion else {
            return XCTFail("Expected first queued request to launch")
        }
        XCTAssertEqual(firstQueuedPayload.message, "Queued 1")

        let secondCompletion = scheduler.complete(id: firstQueuedPayload.id, now: baseDate.addingTimeInterval(2.0))
        guard case let .launch(secondQueuedPayload) = secondCompletion else {
            return XCTFail("Expected second queued request to launch")
        }
        XCTAssertEqual(secondQueuedPayload.message, "Queued 2")

        XCTAssertNil(scheduler.complete(id: secondQueuedPayload.id, now: baseDate.addingTimeInterval(3.0)))
    }

    func testCompactsBurstAboveLimitIntoSingleOverloadFlight() {
        var scheduler = FlightScheduler(maxActiveFlights: 30, burstLimit: 20)
        let baseDate = Date(timeIntervalSince1970: 2_000)
        var overload: FlightPayload?

        for index in 0..<21 {
            let result = scheduler.submit(makeRequest(message: "Burst \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.01))
            if case let .overload(payload) = result {
                overload = payload
            }
        }

        XCTAssertEqual(overload?.skin, .rocket)
        XCTAssertEqual(overload?.message, "Overload warning: 21 requests merged")
    }

    func testSuppressesAdditionalRequestsAfterBurstCompactionWithinSameWindow() {
        var scheduler = FlightScheduler(maxActiveFlights: 100, burstLimit: 20, burstWindow: 1.0)
        let baseDate = Date(timeIntervalSince1970: 2_200)
        var overloadCount = 0
        var suppressedCount = 0

        for index in 0..<45 {
            let result = scheduler.submit(makeRequest(message: "Burst \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.01))
            switch result {
            case .overload:
                overloadCount += 1
            case .suppressed:
                suppressedCount += 1
            case .launch, .queued:
                break
            case .queueFull:
                XCTFail("Queue should not fill while burst suppression is the behavior under test")
            }
        }

        XCTAssertEqual(overloadCount, 1)
        XCTAssertEqual(suppressedCount, 24)
    }

    func testInvalidBurstWindowsFallBackToOneSecondRateLimitWindow() {
        let invalidWindows = [Double.nan, Double.infinity, -Double.infinity, 0, -1]
        let baseDate = Date(timeIntervalSince1970: 2_300)

        for invalidWindow in invalidWindows {
            var scheduler = FlightScheduler(maxActiveFlights: 100, burstLimit: 2, burstWindow: invalidWindow)

            XCTAssertEqual(scheduler.burstWindow, 1.0)
            _ = scheduler.submit(makeRequest(message: "Burst 0"), now: baseDate)
            _ = scheduler.submit(makeRequest(message: "Burst 1"), now: baseDate.addingTimeInterval(0.01))

            guard case let .overload(payload) = scheduler.submit(
                makeRequest(message: "Burst 2"),
                now: baseDate.addingTimeInterval(0.02)
            ) else {
                return XCTFail("Expected invalid burstWindow \(invalidWindow) to fall back and compact rapid requests")
            }
            XCTAssertEqual(payload.message, "Overload warning: 3 requests merged")
        }
    }

    func testBurstCompactionQueuesSingleOverloadFlightWhenAllLanesAreFull() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)
        let baseDate = Date(timeIntervalSince1970: 2_500)
        var launchedIDs: [FlightID] = []
        var lastResult: ScheduleResult?

        for index in 0..<21 {
            let result = scheduler.submit(makeRequest(message: "Burst \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.01))
            lastResult = result
            if case let .launch(payload) = result {
                launchedIDs.append(payload.id)
            }
        }

        XCTAssertEqual(launchedIDs.count, 10)
        XCTAssertEqual(lastResult, .queued(position: 1))

        let nextResult = scheduler.complete(id: launchedIDs[0], now: baseDate.addingTimeInterval(1.1))
        guard case let .overload(payload) = nextResult else {
            return XCTFail("Expected a single queued overload warning to launch after a lane opens")
        }
        XCTAssertEqual(payload.skin, .rocket)
        XCTAssertEqual(payload.message, "Overload warning: 21 requests merged")
        XCTAssertTrue((0..<10).contains(payload.lane))
    }

    func testBurstCompactionPreservesQueuedFlightsSubmittedBeforeBurstWindow() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20, burstWindow: 1.0)
        let baseDate = Date(timeIntervalSince1970: 2_700)
        var launchedIDs: [FlightID] = []

        for index in 0..<10 {
            let result = scheduler.submit(makeRequest(message: "Active \(index)"), now: baseDate.addingTimeInterval(-3.0 + Double(index) * 0.01))
            guard case let .launch(payload) = result else {
                return XCTFail("Expected active lane setup request to launch")
            }
            launchedIDs.append(payload.id)
        }

        XCTAssertEqual(
            scheduler.submit(makeRequest(message: "Pre-burst queued"), now: baseDate.addingTimeInterval(-2.0)),
            .queued(position: 1)
        )

        for index in 0..<21 {
            _ = scheduler.submit(makeRequest(message: "Burst \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.01))
        }

        let firstCompletion = scheduler.complete(id: launchedIDs[0], now: baseDate.addingTimeInterval(1.2))
        guard case let .launch(firstPayload) = firstCompletion else {
            return XCTFail("Expected the pre-burst queued request to survive overload compaction")
        }
        XCTAssertEqual(firstPayload.message, "Pre-burst queued")

        let secondCompletion = scheduler.complete(id: launchedIDs[1], now: baseDate.addingTimeInterval(1.3))
        guard case let .overload(secondPayload) = secondCompletion else {
            return XCTFail("Expected overload warning to remain queued behind the earlier request")
        }
        XCTAssertEqual(secondPayload.message, "Overload warning: 21 requests merged")
    }

    func testLaunchesOnLaneOverrideWhenLaneIsAvailable() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)

        let result = scheduler.submit(makeRequest(message: "Frenzy"), laneOverride: 5)

        guard case let .launch(payload) = result else {
            return XCTFail("Expected lane override request to launch")
        }
        XCTAssertEqual(payload.lane, 5)
    }

    func testScheduleBoardQueuesPerScreenInsteadOfGlobally() {
        var board = FlightScheduleBoard(maxActiveFlightsPerScreen: 10, burstLimitPerScreen: 20)
        let baseDate = Date(timeIntervalSince1970: 3_000)
        var screenAIDs: [FlightID] = []
        var screenALanes: [Int] = []

        for index in 0..<10 {
            let result = board.submit(
                makeRequest(message: "Screen A \(index)"),
                on: "screen-a",
                now: baseDate.addingTimeInterval(Double(index) * 0.05)
            )
            guard case let .launch(payload) = result else {
                return XCTFail("Expected first ten requests on screen A to launch")
            }
            screenAIDs.append(payload.id)
            screenALanes.append(payload.lane)
            XCTAssertEqual(board.screenID(for: payload.id), "screen-a")
        }
        XCTAssertEqual(Set(screenALanes).count, 10, "ten flights on screen A occupy ten distinct lanes")

        XCTAssertEqual(
            board.submit(makeRequest(message: "Queued A"), on: "screen-a", now: baseDate.addingTimeInterval(0.6)),
            .queued(position: 1)
        )

        let screenBResult = board.submit(
            makeRequest(message: "Screen B"),
            on: "screen-b",
            now: baseDate.addingTimeInterval(0.65)
        )
        guard case let .launch(screenBPayload) = screenBResult else {
            return XCTFail("Expected another screen to launch without waiting for screen A")
        }
        XCTAssertTrue((0..<10).contains(screenBPayload.lane), "a fresh screen's flight lands on some lane")
        XCTAssertEqual(board.screenID(for: screenBPayload.id), "screen-b")

        let completion = board.complete(id: screenAIDs[0], now: baseDate.addingTimeInterval(1.2))
        XCTAssertEqual(completion?.screenID, "screen-a")
        guard case let .launch(queuedPayload) = completion?.result else {
            return XCTFail("Expected queued screen A request to launch when a screen A lane opens")
        }
        XCTAssertEqual(queuedPayload.message, "Queued A")
        XCTAssertTrue((0..<10).contains(queuedPayload.lane), "queued flight reuses a freed lane")
        XCTAssertEqual(board.screenID(for: queuedPayload.id), "screen-a")
    }

    func testOnlyRealLaunchesCountAsPilotFlightsSoOverloadWarningsDoNotInflateStats() {
        // Direct classification of every result kind.
        let payload = FlightPayload(
            message: "Launched",
            skin: .airplane,
            source: .webhook,
            lane: 0,
            speedFactor: 1.0,
            scale: 1.0,
            createdAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertTrue(ScheduleResult.launch(payload).countsAsPilotFlight)
        XCTAssertFalse(ScheduleResult.overload(payload).countsAsPilotFlight)
        XCTAssertFalse(ScheduleResult.queued(position: 1).countsAsPilotFlight)
        XCTAssertFalse(ScheduleResult.suppressed.countsAsPilotFlight)
        XCTAssertFalse(ScheduleResult.queueFull(limit: 50).countsAsPilotFlight)

        // Cross-check against real scheduler output: a normal submit counts, but
        // the overload warning produced by a burst must not.
        var scheduler = FlightScheduler(maxActiveFlights: 100, burstLimit: 20, burstWindow: 1.0)
        let baseDate = Date(timeIntervalSince1970: 4_000)
        XCTAssertTrue(scheduler.submit(makeRequest(message: "Real"), now: baseDate).countsAsPilotFlight)

        var overload: ScheduleResult?
        for index in 0..<25 {
            let result = scheduler.submit(makeRequest(message: "Burst \(index)"), now: baseDate.addingTimeInterval(Double(index) * 0.01))
            if case .overload = result { overload = result }
        }
        guard let overload else {
            return XCTFail("Expected a burst to produce an overload warning")
        }
        XCTAssertFalse(overload.countsAsPilotFlight)
    }

    func testPropagatesBadgeKeyOverrideFromRequestToLaunchedPayload() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)
        let request = FlightRequest(message: "Time's up", skin: .airplane, source: .menuBar, badgeKey: "banner.badge.timer")

        guard case let .launch(payload) = scheduler.submit(request, now: Date(timeIntervalSince1970: 2_000)) else {
            return XCTFail("Expected the request to launch")
        }
        XCTAssertEqual(payload.badgeKey, "banner.badge.timer")
    }

    func testOrdinaryFlightsCarryNoBadgeKeyOverride() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)

        guard case let .launch(payload) = scheduler.submit(makeRequest(message: "Plain"), now: Date(timeIntervalSince1970: 2_100)) else {
            return XCTFail("Expected the request to launch")
        }
        XCTAssertNil(payload.badgeKey)
    }

    func testRandomizeSkinFliesAFlyableSkinNotTheRequestPlaceholder() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)
        // Completion flights ask for a random skin; the request's skin is only a
        // placeholder. The launched skin must be one FlyBy actually flies.
        let request = FlightRequest(message: "Done", skin: .airplane, source: .codex, randomizeSkin: true)

        guard case let .launch(payload) = scheduler.submit(request, now: Date(timeIntervalSince1970: 5_000)) else {
            return XCTFail("Expected the request to launch")
        }
        XCTAssertTrue(AircraftSkin.flyableSkins.contains(payload.skin))
    }

    func testWithoutRandomizeSkinTheRequestSkinIsUsedVerbatim() {
        var scheduler = FlightScheduler(maxActiveFlights: 10, burstLimit: 20)
        // Preview flights pick a specific craft and must keep it.
        let request = FlightRequest(message: "Preview", skin: .rocket, source: .menuBar)

        guard case let .launch(payload) = scheduler.submit(request, now: Date(timeIntervalSince1970: 5_100)) else {
            return XCTFail("Expected the request to launch")
        }
        XCTAssertEqual(payload.skin, .rocket)
    }

    private func makeRequest(message: String) -> FlightRequest {
        FlightRequest(message: message, skin: .airplane, source: .webhook)
    }
}
