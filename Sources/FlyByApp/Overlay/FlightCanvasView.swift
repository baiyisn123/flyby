import CoreVideo
import FlyByCore
import SwiftUI

@MainActor
final class FlightCanvasStore: ObservableObject {
    @Published var flights: [FlightPayload] = []
    @Published private var assignments: [FlightID: String] = [:]
    @Published private var hitRegionsByScreen: [String: [FlightID: CGRect]] = [:]
    @Published private var hoveredFlightIDs: Set<FlightID> = []

    var onFlightComplete: ((FlightID) -> Void)?
    var onFlightAcknowledged: ((FlightID) -> Void)?

    // Frame clock for in-flight animation, advanced by a CADisplayLink rather than
    // a RunLoop timer: an inactive app's runloop isn't serviced at 60fps when idle
    // (the flight would freeze until a mouse move woke the loop), whereas a display
    // link is driven by the screen's refresh regardless. Flight views read this.
    @Published private(set) var animationTick = Date()

    // Held while any flight is on screen so macOS App Nap doesn't suspend the
    // background process — flights are usually webhook-triggered with the app
    // inactive.
    private var flightActivity: NSObjectProtocol?
    private var displayLink: CVDisplayLink?
    // Fallback frame clock for the rare case where the display link can't be
    // created (e.g. a display-reconfiguration race leaving no active display at the
    // launch instant). Without it, `animationTick` would never advance, so a flight
    // would freeze on screen and the App Nap assertion would be held indefinitely.
    private var fallbackTimer: DispatchSourceTimer?

    func launch(_ payload: FlightPayload, on screenID: String) {
        guard !flights.contains(where: { $0.id == payload.id }) else { return }
        assignments[payload.id] = screenID
        flights.append(payload)
        updateFlightDriver()
    }

    func finishFlight(id: FlightID) {
        let screenID = assignments[id]
        flights.removeAll { $0.id == id }
        assignments[id] = nil
        if let screenID {
            hitRegionsByScreen[screenID]?[id] = nil
        }
        hoveredFlightIDs.remove(id)
        updateFlightDriver()
        onFlightComplete?(id)
    }

    private func updateFlightDriver() {
        if flights.isEmpty {
            if let flightActivity {
                ProcessInfo.processInfo.endActivity(flightActivity)
                self.flightActivity = nil
            }
            if let displayLink {
                CVDisplayLinkStop(displayLink)
                self.displayLink = nil
            }
            if let fallbackTimer {
                fallbackTimer.cancel()
                self.fallbackTimer = nil
            }
        } else {
            if flightActivity == nil {
                flightActivity = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiated, .latencyCritical],
                    reason: "FlyBy flight animation"
                )
            }
            if displayLink == nil && fallbackTimer == nil {
                var link: CVDisplayLink?
                if CVDisplayLinkCreateWithActiveCGDisplays(&link) == kCVReturnSuccess, let link {
                    // Runs on the display link's own thread; hop to the main actor
                    // to publish the tick. The store outlives the link (stopped when
                    // no flights remain), so passUnretained is safe.
                    CVDisplayLinkSetOutputCallback(link, { (_, _, _, _, _, userInfo) -> CVReturn in
                        guard let userInfo else { return kCVReturnSuccess }
                        let store = Unmanaged<FlightCanvasStore>.fromOpaque(userInfo).takeUnretainedValue()
                        Task { @MainActor in store.animationTick = Date() }
                        return kCVReturnSuccess
                    }, Unmanaged.passUnretained(self).toOpaque())
                    CVDisplayLinkStart(link)
                    displayLink = link
                } else {
                    // Display link unavailable (rare display-reconfig race) — drive the
                    // frame clock from a main-queue timer instead so flights still
                    // animate and complete rather than freezing with App Nap held.
                    startFallbackFrameClock()
                }
            }
        }
    }

    // Fallback for `updateFlightDriver` when the display link can't be created.
    // Fires on the main queue (App Nap is held while flights are on screen, so it
    // keeps ticking even with the app inactive) and is torn down when no flights
    // remain, alongside the display link.
    private func startFallbackFrameClock() {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: 1.0 / 60.0)
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.animationTick = Date()
            }
        }
        timer.resume()
        fallbackTimer = timer
    }

    func acknowledgeFlight(id: FlightID) {
        onFlightAcknowledged?(id)
    }

    func flights(for screenID: String) -> [FlightPayload] {
        flights.filter { assignments[$0.id] == screenID }
    }

    func hitRegions(for screenID: String) -> [CGRect] {
        Array((hitRegionsByScreen[screenID] ?? [:]).values)
    }

    func isHovered(_ id: FlightID) -> Bool {
        hoveredFlightIDs.contains(id)
    }

    func activeScreenIDs() -> Set<String> {
        Set(flights.compactMap { assignments[$0.id] })
    }

    func updateHitRegions(_ regions: [FlightID: CGRect], for screenID: String) {
        let filteredRegions = regions.filter { assignments[$0.key] == screenID }
        hitRegionsByScreen[screenID] = filteredRegions
        hoveredFlightIDs = hoveredFlightIDs.filter { id in
            assignments[id] != screenID || filteredRegions[id] != nil
        }
    }

    func updateHoveredFlightIDs(
        for screenID: String,
        appKitPoint: CGPoint,
        boundsHeight: CGFloat,
        allowsNewHover: Bool
    ) {
        let hoveredOnScreen = FlightHitTesting.capturedRegionIDs(
            appKitPoint: appKitPoint,
            boundsHeight: boundsHeight,
            interactiveRegions: hitRegionsByScreen[screenID] ?? [:]
        )
        let hoveredOnOtherScreens = hoveredFlightIDs.filter { assignments[$0] != screenID }
        let currentHoveredOnScreen = hoveredFlightIDs.filter { assignments[$0] == screenID }
        let nextHoveredOnScreen = allowsNewHover
            ? hoveredOnScreen
            : hoveredOnScreen.intersection(currentHoveredOnScreen)
        let nextHoveredFlightIDs = hoveredOnOtherScreens.union(nextHoveredOnScreen)

        guard nextHoveredFlightIDs != hoveredFlightIDs else { return }
        hoveredFlightIDs = nextHoveredFlightIDs
    }

    func clearHitRegions(for screenID: String) {
        hitRegionsByScreen[screenID] = nil
        hoveredFlightIDs = hoveredFlightIDs.filter { assignments[$0] != screenID }
    }
}

struct FlightCanvasView: View {
    @ObservedObject var store: FlightCanvasStore
    let screenID: String

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.clear

                ForEach(store.flights(for: screenID)) { flight in
                    switch flight.skin {
                    case .airplane:
                        AirplaneFlightView(
                            flight: flight,
                            now: store.animationTick,
                            canvasSize: proxy.size,
                            isPointerHovering: store.isHovered(flight.id),
                            onComplete: { store.finishFlight(id: flight.id) },
                            onAcknowledged: { store.acknowledgeFlight(id: flight.id) }
                        )
                    case .rocket:
                        RocketFlightView(
                            flight: flight,
                            now: store.animationTick,
                            canvasSize: proxy.size,
                            isPointerHovering: store.isHovered(flight.id),
                            onComplete: { store.finishFlight(id: flight.id) },
                            onAcknowledged: { store.acknowledgeFlight(id: flight.id) }
                        )
                    case .ufo:
                        UFOFlightView(
                            flight: flight,
                            now: store.animationTick,
                            canvasSize: proxy.size,
                            isPointerHovering: store.isHovered(flight.id),
                            onComplete: { store.finishFlight(id: flight.id) },
                            onAcknowledged: { store.acknowledgeFlight(id: flight.id) }
                        )
                    }
                }
            }
            .coordinateSpace(name: FlightCanvasCoordinateSpace.name)
            .background(Color.clear)
            .onPreferenceChange(FlightHitRegionPreferenceKey.self) { regions in
                store.updateHitRegions(regions, for: screenID)
            }
        }
        .ignoresSafeArea()
        .background(Color.clear)
    }
}

enum FlightCanvasCoordinateSpace {
    static let name = "FlightCanvas"
}

func flightHitRegion(center: CGPoint, size: CGSize) -> CGRect {
    CGRect(
        x: center.x - size.width / 2,
        y: center.y - size.height / 2,
        width: size.width,
        height: size.height
    )
}

struct FlightHitRegionPreferenceKey: PreferenceKey {
    static var defaultValue: [FlightID: CGRect] = [:]

    static func reduce(value: inout [FlightID: CGRect], nextValue: () -> [FlightID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func reportsFlightHitRegion(id: FlightID, region: CGRect) -> some View {
        background(
            Color.clear.preference(
                key: FlightHitRegionPreferenceKey.self,
                value: [id: region]
            )
        )
    }
}
