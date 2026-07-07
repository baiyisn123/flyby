import Foundation

public struct CubicTimingCurve: Equatable, Sendable {
    public let x1: Double
    public let y1: Double
    public let x2: Double
    public let y2: Double

    public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }

    public func easedProgress(at progress: Double) -> Double {
        let progress = min(max(progress, 0), 1)
        guard progress > 0, progress < 1 else { return progress }

        var t = progress
        for _ in 0..<8 {
            let x = Self.cubicValue(t, control1: x1, control2: x2)
            let derivative = Self.cubicDerivative(t, control1: x1, control2: x2)
            guard abs(derivative) > 0.000_001 else { break }

            let next = t - (x - progress) / derivative
            guard next.isFinite else { break }
            t = min(max(next, 0), 1)
        }

        return Self.cubicValue(t, control1: y1, control2: y2)
    }

    private static func cubicValue(_ t: Double, control1: Double, control2: Double) -> Double {
        let inverse = 1 - t
        return 3 * inverse * inverse * t * control1
            + 3 * inverse * t * t * control2
            + t * t * t
    }

    private static func cubicDerivative(_ t: Double, control1: Double, control2: Double) -> Double {
        let inverse = 1 - t
        return 3 * inverse * inverse * control1
            + 6 * inverse * t * (control2 - control1)
            + 3 * t * t * (1 - control2)
    }
}

public enum FlightAnimationSpec {
    public static let airplaneBaseDuration: TimeInterval = 7.0
    public static let airplaneHoverBobDuration: TimeInterval = 1.5
    public static let airplaneHoverReturnDuration: TimeInterval = 0.5
    public static let airplaneWarpDuration: TimeInterval = 0.3
    public static let airplaneHoverBobAmplitudeRatio = 0.025
    public static let airplaneRibbonWaveDuration: TimeInterval = 3.0
    public static let airplaneRibbonWaveAmplitude = 4.0
    public static let airplaneRibbonWaveRotationDegrees = 1.5
    public static let rocketBaseDuration: TimeInterval = 5.0
    public static let ufoDuration: TimeInterval = 4.8
    public static let ufoLightPulseDuration: TimeInterval = 0.4
    public static let frenzySuccessDelay: TimeInterval = 2.8
    // Snappy ease-out (rises fast, settles at the top) so the rocket enters the
    // screen promptly instead of creeping up — replaces the old slow ease-in.
    public static let rocketYTimingCurve = CubicTimingCurve(0.25, 0.5, 0.45, 1.0)
    public static let ufoMotionKeyframes = [0.0, 0.2, 0.5, 0.8, 1.0]
    public static let ufoBeamKeyframes = [0.0, 0.25, 0.35, 0.75, 0.9]
    public static let ufoExitXViewportRatio = 1.50

    public static func ufoBaseXRatio(forLane lane: Int) -> Double {
        0.20 + Double(lane) * 0.065
    }

    public static func ufoExitXOffsetRatio(fromBaseXRatio baseXRatio: Double) -> Double {
        ufoExitXViewportRatio - baseXRatio
    }

    public static func aircraftHoverBobOffset(elapsed: TimeInterval, canvasHeight: Double) -> Double {
        guard elapsed.isFinite,
              canvasHeight.isFinite,
              canvasHeight > 0,
              airplaneHoverBobDuration > 0 else {
            return 0
        }

        let phase = max(0, elapsed)
            .truncatingRemainder(dividingBy: airplaneHoverBobDuration) / airplaneHoverBobDuration
        return -canvasHeight * airplaneHoverBobAmplitudeRatio * sin(.pi * phase)
    }

    public static func airplaneHoverBobOffset(elapsed: TimeInterval, canvasHeight: Double) -> Double {
        aircraftHoverBobOffset(elapsed: elapsed, canvasHeight: canvasHeight)
    }

    public static func airplaneRibbonWave(elapsed: TimeInterval) -> (yOffset: Double, rotationDegrees: Double) {
        guard elapsed.isFinite,
              airplaneRibbonWaveDuration > 0 else {
            return (0, 0)
        }

        let phase = max(0, elapsed)
            .truncatingRemainder(dividingBy: airplaneRibbonWaveDuration) / airplaneRibbonWaveDuration
        let amount = sin(.pi * phase)
        return (
            yOffset: -airplaneRibbonWaveAmplitude * amount,
            rotationDegrees: airplaneRibbonWaveRotationDegrees * amount
        )
    }

    public static func ufoLightOpacity(elapsed: TimeInterval) -> Double {
        guard elapsed.isFinite,
              ufoLightPulseDuration > 0 else {
            return 0.15
        }

        let phase = max(0, elapsed)
            .truncatingRemainder(dividingBy: ufoLightPulseDuration) / ufoLightPulseDuration
        return 0.15 + 0.60 * sin(.pi * phase)
    }
}

public struct FrenzyFlightRequest: Equatable, Sendable {
    public let request: FlightRequest
    public let laneOverride: Int

    public var skin: AircraftSkin {
        request.skin
    }
}

public enum FrenzyFlightFactory {
    public static func makeRequests(from request: FlightRequest) -> [FrenzyFlightRequest] {
        let skins: [AircraftSkin] = [.airplane, .rocket, .airplane, .rocket, .rocket, .airplane]

        return skins.enumerated().map { index, skin in
            let message = "\(request.message) [engine #\(index + 1)]"

            return FrenzyFlightRequest(
                request: FlightRequest(message: message, skin: skin, source: request.source),
                laneOverride: index
            )
        }
    }
}
