import XCTest
@testable import FlyByCore

final class FlightAnimationSpecTests: XCTestCase {
    func testAnimationConstantsMatchReactPrototype() {
        XCTAssertEqual(FlightAnimationSpec.airplaneBaseDuration, 7.0)
        XCTAssertEqual(FlightAnimationSpec.airplaneHoverBobDuration, 1.5)
        XCTAssertEqual(FlightAnimationSpec.airplaneHoverReturnDuration, 0.5)
        XCTAssertEqual(FlightAnimationSpec.airplaneWarpDuration, 0.3)
        XCTAssertEqual(FlightAnimationSpec.airplaneHoverBobAmplitudeRatio, 0.025)
        XCTAssertEqual(FlightAnimationSpec.airplaneRibbonWaveDuration, 3.0)
        XCTAssertEqual(FlightAnimationSpec.airplaneRibbonWaveAmplitude, 4.0)
        XCTAssertEqual(FlightAnimationSpec.airplaneRibbonWaveRotationDegrees, 1.5)
        // Intentionally slower than the prototype's 3.0 to narrow the rocket-vs-airplane
        // speed gap so the flight-speed setting reads consistently across both craft.
        XCTAssertEqual(FlightAnimationSpec.rocketBaseDuration, 5.0)
        XCTAssertEqual(FlightAnimationSpec.ufoDuration, 4.8)
        XCTAssertEqual(FlightAnimationSpec.ufoLightPulseDuration, 0.4)
        XCTAssertEqual(FlightAnimationSpec.frenzySuccessDelay, 2.8)
        XCTAssertEqual(FlightAnimationSpec.rocketYTimingCurve, CubicTimingCurve(0.25, 0.5, 0.45, 1.0))
        XCTAssertEqual(FlightAnimationSpec.ufoMotionKeyframes, [0, 0.2, 0.5, 0.8, 1])
        XCTAssertEqual(FlightAnimationSpec.ufoBeamKeyframes, [0, 0.25, 0.35, 0.75, 0.9])
    }

    func testCubicTimingCurveEasesRocketProgressInsteadOfRemainingLinear() {
        let curve = FlightAnimationSpec.rocketYTimingCurve

        XCTAssertEqual(curve.easedProgress(at: -1), 0, accuracy: 0.0001)
        XCTAssertEqual(curve.easedProgress(at: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(curve.easedProgress(at: 1), 1, accuracy: 0.0001)
        XCTAssertEqual(curve.easedProgress(at: 2), 1, accuracy: 0.0001)

        // Snappy ease-out: by the time-midpoint the rocket has already risen well
        // past halfway (fast entry), so the value is high — not the old ease-in dip.
        let midpoint = curve.easedProgress(at: 0.5)
        XCTAssertGreaterThan(midpoint, 0.5)
        XCTAssertLessThan(midpoint, 0.98)
        XCTAssertNotEqual(midpoint, 0.5, accuracy: 0.0001)
    }

    func testAirplaneHoverBobMatchesPrototypeUpwardTwoPointFiveViewportBounce() {
        let canvasHeight = 1_000.0

        XCTAssertEqual(
            FlightAnimationSpec.airplaneHoverBobOffset(elapsed: 0, canvasHeight: canvasHeight),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.airplaneHoverBobOffset(
                elapsed: FlightAnimationSpec.airplaneHoverBobDuration / 2,
                canvasHeight: canvasHeight
            ),
            -25,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.airplaneHoverBobOffset(
                elapsed: FlightAnimationSpec.airplaneHoverBobDuration,
                canvasHeight: canvasHeight
            ),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.airplaneHoverBobOffset(elapsed: .nan, canvasHeight: canvasHeight),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.airplaneHoverBobOffset(elapsed: 0.2, canvasHeight: -.infinity),
            0,
            accuracy: 0.0001
        )
    }

    func testAircraftHoverBobSharesPauseRelativeViewportBounceAcrossSkins() {
        let canvasHeight = 1_000.0

        XCTAssertEqual(
            FlightAnimationSpec.aircraftHoverBobOffset(elapsed: 0, canvasHeight: canvasHeight),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.aircraftHoverBobOffset(
                elapsed: FlightAnimationSpec.airplaneHoverBobDuration / 2,
                canvasHeight: canvasHeight
            ),
            -25,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.aircraftHoverBobOffset(
                elapsed: FlightAnimationSpec.airplaneHoverBobDuration,
                canvasHeight: canvasHeight
            ),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.aircraftHoverBobOffset(elapsed: .infinity, canvasHeight: canvasHeight),
            0,
            accuracy: 0.0001
        )
    }

    func testAirplaneRibbonWaveMatchesPrototypeThreeSecondWavyRibbon() {
        let start = FlightAnimationSpec.airplaneRibbonWave(elapsed: 0)
        XCTAssertEqual(start.yOffset, 0, accuracy: 0.0001)
        XCTAssertEqual(start.rotationDegrees, 0, accuracy: 0.0001)

        let midpoint = FlightAnimationSpec.airplaneRibbonWave(
            elapsed: FlightAnimationSpec.airplaneRibbonWaveDuration / 2
        )
        XCTAssertEqual(midpoint.yOffset, -4, accuracy: 0.0001)
        XCTAssertEqual(midpoint.rotationDegrees, 1.5, accuracy: 0.0001)

        let end = FlightAnimationSpec.airplaneRibbonWave(
            elapsed: FlightAnimationSpec.airplaneRibbonWaveDuration
        )
        XCTAssertEqual(end.yOffset, 0, accuracy: 0.0001)
        XCTAssertEqual(end.rotationDegrees, 0, accuracy: 0.0001)

        let invalid = FlightAnimationSpec.airplaneRibbonWave(elapsed: .nan)
        XCTAssertEqual(invalid.yOffset, 0, accuracy: 0.0001)
        XCTAssertEqual(invalid.rotationDegrees, 0, accuracy: 0.0001)
    }

    func testUFOLightPulseMatchesPrototypeFourTenthsSecondBlink() {
        XCTAssertEqual(
            FlightAnimationSpec.ufoLightOpacity(elapsed: 0),
            0.15,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.ufoLightOpacity(elapsed: FlightAnimationSpec.ufoLightPulseDuration / 2),
            0.75,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.ufoLightOpacity(elapsed: FlightAnimationSpec.ufoLightPulseDuration),
            0.15,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FlightAnimationSpec.ufoLightOpacity(elapsed: .nan),
            0.15,
            accuracy: 0.0001
        )
    }

    func testFrenzyFactoryMatchesReactSequenceAndTextRules() {
        let request = FlightRequest(message: "Build Success", skin: .airplane, source: .menuBar)
        let flights = FrenzyFlightFactory.makeRequests(from: request)

        XCTAssertEqual(flights.map(\.skin), [.airplane, .rocket, .airplane, .rocket, .rocket, .airplane])
        XCTAssertEqual(flights.map(\.laneOverride), [0, 1, 2, 3, 4, 5])
        XCTAssertEqual(flights[0].request.message, "Build Success [engine #1]")
        XCTAssertEqual(flights[3].request.message, "Build Success [engine #4]")
        XCTAssertEqual(flights[5].request.message, "Build Success [engine #6]")
    }

    func testUFOExitXMatchesReactAbsoluteViewportTargetForEveryLane() {
        let lane0Base = FlightAnimationSpec.ufoBaseXRatio(forLane: 0)
        let lane5Base = FlightAnimationSpec.ufoBaseXRatio(forLane: 5)

        XCTAssertEqual(
            lane0Base + FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: lane0Base),
            1.50,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            lane5Base + FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: lane5Base),
            1.50,
            accuracy: 0.0001
        )
        XCTAssertLessThan(
            FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: lane5Base),
            FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: lane0Base)
        )
    }
}
