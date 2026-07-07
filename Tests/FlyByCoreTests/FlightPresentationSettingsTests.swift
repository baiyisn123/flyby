import XCTest
@testable import FlyByCore

final class FlightPresentationSettingsTests: XCTestCase {
    func testDefaultSettingsMatchPrototypePreferences() {
        let settings = FlightPresentationSettings()

        XCTAssertEqual(settings.speed, 50)
        XCTAssertEqual(settings.scale, .medium)
        XCTAssertEqual(settings.speedLabelKey, "speed.standard")
        XCTAssertEqual(settings.speedMultiplier, 1.0, accuracy: 0.001)
        XCTAssertEqual(settings.scaleMultiplier, 1.0, accuracy: 0.001)
    }

    func testSpeedLabelsMatchPrototypeThresholds() {
        XCTAssertEqual(FlightPresentationSettings(speed: 20).speedLabelKey, "speed.relaxed")
        XCTAssertEqual(FlightPresentationSettings(speed: 50).speedLabelKey, "speed.standard")
        XCTAssertEqual(FlightPresentationSettings(speed: 90).speedLabelKey, "speed.supersonic")
    }

    func testScaleMultiplierFollowsPreferenceSegment() {
        XCTAssertEqual(FlightPresentationSettings(scale: .small).scaleMultiplier, 0.82, accuracy: 0.001)
        XCTAssertEqual(FlightPresentationSettings(scale: .medium).scaleMultiplier, 1.0, accuracy: 0.001)
        XCTAssertEqual(FlightPresentationSettings(scale: .large).scaleMultiplier, 1.5, accuracy: 0.001)
    }

    func testNonFiniteSpeedFallsBackToDefaultBeforeReachingAnimationPayloads() {
        let payload = FlightPayload(
            message: "Done",
            skin: .rocket,
            source: .menuBar,
            lane: 2,
            speedFactor: 1.1,
            scale: 1.0,
            createdAt: Date(timeIntervalSince1970: 10)
        )

        for rawSpeed in [Double.nan, Double.infinity, -Double.infinity] {
            let settings = FlightPresentationSettings(speed: rawSpeed)
            let adjusted = settings.apply(to: payload)

            XCTAssertEqual(settings.speed, 50)
            XCTAssertEqual(settings.speedMultiplier, 1.0, accuracy: 0.001)
            XCTAssertTrue(adjusted.speedFactor.isFinite)
            XCTAssertEqual(adjusted.speedFactor, 1.1, accuracy: 0.001)
        }
    }

    func testAppliesSpeedAndScaleToPayload() {
        let payload = FlightPayload(
            message: "Done",
            skin: .rocket,
            source: .menuBar,
            lane: 2,
            speedFactor: 1.1,
            scale: 1.0,
            createdAt: Date(timeIntervalSince1970: 10)
        )
        let settings = FlightPresentationSettings(speed: 100, scale: .large)

        let adjusted = settings.apply(to: payload)

        XCTAssertEqual(adjusted.speedFactor, 1.65, accuracy: 0.001)
        XCTAssertEqual(adjusted.scale, 1.5, accuracy: 0.001)
        XCTAssertEqual(adjusted.message, payload.message)
        XCTAssertEqual(adjusted.id, payload.id)
    }

    func testRandomScaleMapsSeedAcrossBoundedRange() {
        // Endpoints map to the tuned small/large bounds so a random flight is
        // never invisible or screen-hogging.
        XCTAssertEqual(FlightScalePreference.random.multiplier(seed: 0), 0.82, accuracy: 0.001)
        XCTAssertEqual(FlightScalePreference.random.multiplier(seed: 255), 1.5, accuracy: 0.001)

        // Every seed stays within [small, large].
        for seed in stride(from: 0, through: 255, by: 17) {
            let multiplier = FlightScalePreference.random.multiplier(seed: UInt8(seed))
            XCTAssertGreaterThanOrEqual(multiplier, 0.82 - 0.001)
            XCTAssertLessThanOrEqual(multiplier, 1.5 + 0.001)
        }

        // Nominal (seedless) multiplier is a representative midpoint for previews.
        XCTAssertEqual(FlightScalePreference.random.multiplier, 1.0, accuracy: 0.001)
    }

    func testFixedScalePresetsIgnoreSeed() {
        for seed in [UInt8(0), 73, 200, 255] {
            XCTAssertEqual(FlightScalePreference.small.multiplier(seed: seed), 0.82, accuracy: 0.001)
            XCTAssertEqual(FlightScalePreference.medium.multiplier(seed: seed), 1.0, accuracy: 0.001)
            XCTAssertEqual(FlightScalePreference.large.multiplier(seed: seed), 1.5, accuracy: 0.001)
        }
    }

    func testRandomScaleAppliesWithinBoundsToPayload() {
        let settings = FlightPresentationSettings(scale: .random)
        for _ in 0..<50 {
            let payload = FlightPayload(
                message: "Done",
                skin: .airplane,
                source: .menuBar,
                lane: 0,
                speedFactor: 1.0,
                scale: 1.0,
                createdAt: Date(timeIntervalSince1970: 10)
            )
            let adjusted = settings.apply(to: payload)
            XCTAssertGreaterThanOrEqual(adjusted.scale, 0.82 - 0.001)
            XCTAssertLessThanOrEqual(adjusted.scale, 1.5 + 0.001)
        }
    }
}
