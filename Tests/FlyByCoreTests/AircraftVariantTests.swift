import XCTest
@testable import FlyByCore

final class AircraftVariantTests: XCTestCase {
    func testVariantsAreGroupedBySkinInDeclarationOrder() {
        XCTAssertEqual(AircraftVariant.variants(for: .airplane), [.origami, .jet, .stealth, .glider])
        XCTAssertEqual(AircraftVariant.variants(for: .rocket), [.apollo, .titan, .falcon, .shuttle])
        XCTAssertEqual(AircraftVariant.variants(for: .ufo), [.saucer, .orb, .pyramid, .cube])
    }

    func testEveryVariantReportsItsOwningSkin() {
        for variant in AircraftVariant.allCases {
            XCTAssertTrue(
                AircraftVariant.variants(for: variant.skin).contains(variant),
                "\(variant) should belong to \(variant.skin)"
            )
        }
    }

    func testDefaultVariantPerSkin() {
        XCTAssertEqual(AircraftVariant.default(for: .airplane), .origami)
        XCTAssertEqual(AircraftVariant.default(for: .rocket), .apollo)
        XCTAssertEqual(AircraftVariant.default(for: .ufo), .saucer)
    }

    func testDerivedVariantIsStableAndWrapsBySeed() {
        XCTAssertEqual(AircraftVariant.derived(for: .airplane, seed: 0), .origami)
        XCTAssertEqual(AircraftVariant.derived(for: .airplane, seed: 1), .jet)
        XCTAssertEqual(AircraftVariant.derived(for: .airplane, seed: 3), .glider)
        XCTAssertEqual(AircraftVariant.derived(for: .airplane, seed: 4), .origami)
        XCTAssertEqual(AircraftVariant.derived(for: .rocket, seed: 1), .titan)
        XCTAssertEqual(AircraftVariant.derived(for: .ufo, seed: 2), .pyramid)
    }

    func testDerivedSkinIsStableAndAlternatesBySeed() {
        XCTAssertEqual(AircraftSkin.derived(seed: 0), .airplane)
        XCTAssertEqual(AircraftSkin.derived(seed: 1), .rocket)
        XCTAssertEqual(AircraftSkin.derived(seed: 2), .airplane)
        XCTAssertEqual(AircraftSkin.derived(seed: 3), .rocket)
    }

    func testDerivedSkinNeverPicksLegacyUfo() {
        XCTAssertFalse(AircraftSkin.flyableSkins.contains(.ufo), "ufo is legacy, never randomly flown")
        for seed in UInt8(0)...UInt8(255) {
            XCTAssertNotEqual(AircraftSkin.derived(seed: seed), .ufo)
        }
    }

    func testDerivedAlwaysMatchesRequestedSkin() {
        for seed in UInt8(0)...UInt8(255) {
            for skin in AircraftSkin.allCases {
                XCTAssertEqual(AircraftVariant.derived(for: skin, seed: seed).skin, skin)
            }
        }
    }

    func testFlightPayloadAssignsVariantMatchingItsSkin() {
        for skin in AircraftSkin.allCases {
            let payload = FlightPayload(
                message: "Hi",
                skin: skin,
                source: .menuBar,
                lane: 0,
                speedFactor: 1,
                scale: 1,
                createdAt: Date()
            )
            XCTAssertEqual(payload.variant.skin, skin)
        }
    }

    func testFlightPayloadHonoursExplicitVariant() {
        let payload = FlightPayload(
            message: "Hi",
            skin: .rocket,
            variant: .falcon,
            source: .menuBar,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date()
        )
        XCTAssertEqual(payload.variant, .falcon)
        XCTAssertEqual(payload.applyingSourceAccentColor(nil).variant, .falcon)
    }

    func testFlightAttachmentDerivationIsStableAndBalanced() {
        XCTAssertEqual(FlightAttachment.derived(seed: 0), .tail)
        XCTAssertEqual(FlightAttachment.derived(seed: 1), .belly)
        XCTAssertEqual(FlightAttachment.derived(seed: 2), .tail)
        XCTAssertEqual(FlightAttachment.derived(seed: 3), .belly)
    }

    func testFlightPayloadAssignsAndHonoursAttachmentStyle() {
        let auto = FlightPayload(
            message: "Hi",
            skin: .airplane,
            source: .menuBar,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date()
        )
        XCTAssertTrue([.tail, .belly].contains(auto.attachmentStyle))

        let pinned = FlightPayload(
            message: "Hi",
            skin: .airplane,
            attachmentStyle: .belly,
            source: .menuBar,
            lane: 0,
            speedFactor: 1,
            scale: 1,
            createdAt: Date()
        )
        XCTAssertEqual(pinned.attachmentStyle, .belly)
        XCTAssertEqual(pinned.applyingSourceAccentColor(nil).attachmentStyle, .belly)
    }
}
