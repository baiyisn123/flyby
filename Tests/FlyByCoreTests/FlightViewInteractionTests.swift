import XCTest

final class FlightViewInteractionTests: XCTestCase {
    func testAllAircraftViewsSupportHoverPauseAndClickWarpDismissal() throws {
        for view in try aircraftViewSources() {
            XCTAssertTrue(view.content.contains("@State private var pausedAt"), "\(view.name) should track hover pause start")
            XCTAssertTrue(view.content.contains("@State private var accumulatedPause"), "\(view.name) should preserve progress across hover pauses")
            XCTAssertTrue(view.content.contains("@State private var warpStartedAt"), "\(view.name) should track click warp start")
            XCTAssertTrue(view.content.contains("@State private var warpBaseProgress"), "\(view.name) should accelerate from the current progress")
            XCTAssertTrue(view.content.contains("let isPointerHovering: Bool"), "\(view.name) should accept AppKit-derived hover state")
            XCTAssertTrue(view.content.contains("let hitRegion = flightHitRegion("), "\(view.name) should report an explicit bounded hit region")
            XCTAssertTrue(view.content.contains(".reportsFlightHitRegion(id: flight.id, region: hitRegion)"), "\(view.name) should not derive hit regions from positioned SwiftUI layout")
            XCTAssertTrue(view.content.contains(".onChange(of: isPointerHovering)"), "\(view.name) should pause via the pointer-move-gated hover state")
            XCTAssertFalse(view.content.contains(".onHover"), "\(view.name) must not use frame-based .onHover — it false-pauses a flight that flies under a stationary cursor")
            XCTAssertTrue(view.content.contains("handleHover(isInside: isInside, now: Date())"), "\(view.name) should route hover into shared pause logic")
            XCTAssertTrue(view.content.contains("warp(now: Date())"), "\(view.name) should route click into accelerated dismissal")
            XCTAssertTrue(view.content.contains("private func progress(at now: Date) -> Double"), "\(view.name) should compute timeline progress through pause/warp state")
        }
    }

    func testOverlayOnlyStartsHoverPauseWhenPointerMovesIntoAircraftRegion() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let canvas = try sourceContent("Sources/FlyByApp/Overlay/FlightCanvasView.swift")

        XCTAssertTrue(overlay.contains("private var lastMouseSample: NSPoint?"))
        XCTAssertTrue(overlay.contains("let pointerDidMove = Self.pointerDidMove(from: lastMouseSample, to: screenPoint)"))
        XCTAssertTrue(overlay.contains("pointerHoverStateUpdater(windowPoint, boundsHeight, pointerDidMove)"))
        XCTAssertTrue(overlay.contains("private static func pointerDidMove(from previousPoint: NSPoint?, to currentPoint: NSPoint) -> Bool"))
        XCTAssertTrue(canvas.contains("allowsNewHover: Bool"))
        XCTAssertTrue(canvas.contains("hoveredOnScreen.intersection(currentHoveredOnScreen)"))
    }

    func testAllAircraftViewsHonorPresentationSpeedFactor() throws {
        for view in try aircraftViewSources() {
            XCTAssertTrue(view.content.contains("/ flight.speedFactor"), "\(view.name) should apply the Appearance speed slider")
        }
    }

    private func aircraftViewSources() throws -> [(name: String, content: String)] {
        try [
            ("Airplane", sourceContent("Sources/FlyByApp/Flights/AirplaneFlightView.swift")),
            ("Rocket", sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")),
            ("UFO", sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift"))
        ]
    }

    private func packageRoot() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.lastPathComponent != "Tests" {
            url.deleteLastPathComponent()
        }
        url.deleteLastPathComponent()
        return url
    }

    private func sourceContent(_ relativePath: String) throws -> String {
        try String(contentsOf: packageRoot().appendingPathComponent(relativePath), encoding: .utf8)
    }
}
