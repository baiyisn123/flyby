import FlyByCore
import SwiftUI

struct UFOFlightView: View {
    let flight: FlightPayload
    let now: Date
    let canvasSize: CGSize
    let isPointerHovering: Bool
    let onComplete: () -> Void
    let onAcknowledged: () -> Void

    @State private var startedAt = Date()
    @State private var pausedAt: Date?
    @State private var accumulatedPause: TimeInterval = 0
    @State private var warpStartedAt: Date?
    @State private var warpBaseProgress: Double = 0
    @State private var didComplete = false

    private var duration: TimeInterval {
        FlightAnimationSpec.ufoDuration / flight.speedFactor
    }

    var body: some View {
        let progress = progress(at: now)
        let baseXRatio = FlightAnimationSpec.ufoBaseXRatio(forLane: flight.lane)
        let baseX = canvasSize.width * baseXRatio
        let baseY = canvasSize.height * (0.22 + Double(flight.lane) * 0.04)
        let hoverBob = if let pausedAt {
            FlightAnimationSpec.aircraftHoverBobOffset(
                elapsed: now.timeIntervalSince(pausedAt),
                canvasHeight: canvasSize.height
            )
        } else {
            0.0
        }
        let isWarping = warpStartedAt != nil
        let exitXOffset = canvasSize.width * FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: baseXRatio)
        let x = baseX + keyframed(progress, points: FlightAnimationSpec.ufoMotionKeyframes, values: [0, 30, -20, 0, exitXOffset])
        let y = baseY + keyframed(progress, points: FlightAnimationSpec.ufoMotionKeyframes, values: [-canvasSize.height * 0.55, 15, -10, 0, -canvasSize.height * 0.10]) + hoverBob
        let scale = keyframed(progress, points: FlightAnimationSpec.ufoMotionKeyframes, values: [0, 1.2, 1, 1, 0.1]) * flight.scale
        let beamHeight = keyframed(progress, points: FlightAnimationSpec.ufoBeamKeyframes + [1], values: [0, 0, 320, 320, 0, 0])
        let beamOpacity = keyframed(progress, points: FlightAnimationSpec.ufoBeamKeyframes + [1], values: [0, 0, 0.8, 0.9, 0, 0])
        let hitScale = max(scale, 0.8)
        let hitRegion = flightHitRegion(
            center: CGPoint(x: CGFloat(x), y: CGFloat(y)),
            size: CGSize(
                width: CGFloat(260 * hitScale),
                height: CGFloat(max(160, (beamHeight + 80) * hitScale))
            )
        )
        let ufoLightOpacity = FlightAnimationSpec.ufoLightOpacity(
            elapsed: now.timeIntervalSince(startedAt)
        )
        let accent = Color(flight.bannerAccentColor)
        let aircraftAccent = Color(flight.aircraftAccentColor)

        return VStack(spacing: 0) {
            UFOSaucerView(lightOpacity: ufoLightOpacity, accent: aircraftAccent)
            UFOBeamView(message: flight.message, height: beamHeight, opacity: beamOpacity, accent: accent)
        }
        .scaleEffect(scale)
        .opacity(isWarping ? 0.42 : 1)
        .blur(radius: isWarping ? 1.6 : 0)
        .position(x: x, y: y)
        .animation(.easeInOut(duration: FlightAnimationSpec.airplaneHoverBobDuration), value: pausedAt != nil)
        .reportsFlightHitRegion(id: flight.id, region: hitRegion)
        .onChange(of: isPointerHovering) { isInside in
            handleHover(isInside: isInside, now: Date())
        }
        .onTapGesture {
            onAcknowledged()
            warp(now: Date())
        }
        .onChange(of: progress) { value in
            guard value >= 0.999, !didComplete else { return }
            didComplete = true
            onComplete()
        }
        .onAppear {
            startedAt = flight.createdAt
            handleHover(isInside: isPointerHovering, now: Date())
        }
    }

    private func progress(at now: Date) -> Double {
        if let warpStartedAt {
            let warpT = max(0, min(1, now.timeIntervalSince(warpStartedAt) / FlightAnimationSpec.airplaneWarpDuration))
            return min(1, warpBaseProgress + (1 - warpBaseProgress) * warpT)
        }

        let effectiveNow = pausedAt ?? now
        let elapsed = max(0, effectiveNow.timeIntervalSince(startedAt) - accumulatedPause)
        return min(1, elapsed / duration)
    }

    private func handleHover(isInside: Bool, now: Date) {
        guard warpStartedAt == nil, !didComplete else { return }

        if isInside, pausedAt == nil {
            pausedAt = now
        } else if !isInside, let pausedAt {
            accumulatedPause += now.timeIntervalSince(pausedAt)
            self.pausedAt = nil
        }
    }

    private func warp(now: Date) {
        guard warpStartedAt == nil, !didComplete else { return }
        warpBaseProgress = progress(at: now)
        if let pausedAt {
            accumulatedPause += now.timeIntervalSince(pausedAt)
            self.pausedAt = nil
        }
        warpStartedAt = now
    }
}

private struct UFOSaucerView: View {
    let lightOpacity: Double
    let accent: Color

    var body: some View {
        ZStack(alignment: .top) {
            Capsule()
                .fill(.linearGradient(colors: [.slateMetal, .white.opacity(0.85), .slateMetal], startPoint: .leading, endPoint: .trailing))
                .frame(width: 96, height: 28)
                .overlay {
                    HStack(spacing: 13) {
                        Circle().fill(.red).frame(width: 6, height: 6).opacity(0.88)
                        Circle().fill(.green).frame(width: 6, height: 6).opacity(lightOpacity)
                        Circle().fill(.blue).frame(width: 6, height: 6).opacity(0.88)
                        Circle().fill(.yellow).frame(width: 6, height: 6).opacity(lightOpacity)
                    }
                }
                .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 10)

            Circle()
                .fill(accent.opacity(0.35))
                .frame(width: 48, height: 48)
                .offset(y: -25)
                .overlay {
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                        .opacity(lightOpacity)
                }
                .overlay(
                    Circle()
                        .stroke(accent.opacity(0.75), lineWidth: 1)
                        .offset(y: -25)
                )

            Capsule()
                .fill(Color.slateMetal.opacity(0.95))
                .frame(width: 32, height: 10)
                .offset(y: 26)
        }
        .frame(width: 110, height: 58)
        .shadow(color: accent.opacity(0.45), radius: 18, x: 0, y: 0)
    }
}

private struct UFOBeamView: View {
    let message: String
    let height: Double
    let opacity: Double
    let accent: Color

    var body: some View {
        ZStack(alignment: .top) {
            Trapezoid()
                .fill(.linearGradient(colors: [accent.opacity(0.35), accent.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(width: 80, height: height)
                .opacity(opacity)

            UFOTriLaserLineView(accent: accent)
                .frame(height: height)
                .opacity(opacity)

            if height > 80 {
                UFOBeamLabelView(message: message, accent: accent)
                    .offset(y: height * 0.33)
            }
        }
        .frame(width: 120, height: height, alignment: .top)
    }
}

private struct UFOTriLaserLineView: View {
    let accent: Color

    var body: some View {
        HStack(spacing: 12) {
            Capsule().fill(accent.opacity(0.35)).frame(width: 1.4)
            Capsule().fill(accent.opacity(0.82)).frame(width: 2)
            Capsule().fill(accent.opacity(0.35)).frame(width: 1.4)
        }
        .blur(radius: 0.35)
    }
}

private struct UFOBeamLabelView: View {
    let message: String
    let accent: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(message)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent.opacity(0.92))
                .lineLimit(1)
                .truncationMode(.tail)

            Text(LocalizationCatalog.text("overlay.ufo.processed", for: FlightCenter.shared.resolvedLanguage))
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent.opacity(0.70))
                .lineLimit(1)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(accent.opacity(0.30), lineWidth: 1)
                )
        }
        .frame(maxWidth: 240)
        .shadow(color: accent.opacity(0.24), radius: 12, x: 0, y: 0)
    }
}
