import FlyByCore
import SwiftUI

struct RocketFlightView: View {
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
    @State private var contentSize: CGSize = .zero

    private var duration: TimeInterval {
        FlightAnimationSpec.rocketBaseDuration / flight.speedFactor
    }

    var body: some View {
        let badge = LocalizationCatalog.text(flight.badgeKey ?? "banner.badge.rocket", for: FlightCenter.shared.resolvedLanguage)
        let progress = progress(at: now)
        let yProgress = FlightAnimationSpec.rocketYTimingCurve.easedProgress(at: progress)
        let laneX = canvasSize.width * (0.10 + Double(flight.lane) * 0.085)
        let wobble = sin(progress * .pi * 5) * canvasSize.width * 0.018
        let hoverBob = if let pausedAt {
            FlightAnimationSpec.aircraftHoverBobOffset(
                elapsed: now.timeIntervalSince(pausedAt),
                canvasHeight: canvasSize.height
            )
        } else {
            0.0
        }
        let y = canvasSize.height * (1.05 - yProgress * 1.35) + hoverBob
        let x = laneX + wobble
        // Measured rocket content (rocket + string + banner) for an exact hover box;
        // the box position stays analytical from x,y (no lag). Size is stable in flight.
        let rocketScale = CGFloat(flight.scale)
        let mw = contentSize.width > 0 ? contentSize.width : 100
        let mh = contentSize.height > 0 ? contentSize.height : 200
        let hitRegion = flightHitRegion(
            center: CGPoint(x: CGFloat(x), y: CGFloat(y)),
            size: CGSize(width: (mw + 8) * rocketScale, height: (mh + 8) * rocketScale)
        )
        let isWarping = warpStartedAt != nil
        let accent = FlightTheme.rocket
        let elapsed = now.timeIntervalSince(startedAt)

        return VStack(spacing: 0) {
            RocketIcon(variant: flight.variant, elapsed: elapsed)

            // The banner always trails BELOW the climbing rocket — a banner
            // riding above it reads wrong. The belly variant gently sways the
            // hanging banner so the two attachment styles still differ.
            VStack(spacing: 0) {
                RocketString(accent: accent)
                FlightBanner(text: flight.message, badge: badge, accent: accent)
            }
            .padding(.top, 6)
            .rotationEffect(
                .degrees(flight.attachmentStyle == .belly ? bellySwingAngle(elapsed: elapsed) : 0),
                anchor: .top
            )
        }
        .background(GeometryReader { proxy in Color.clear.preference(key: RocketSizeKey.self, value: proxy.size) })
        .scaleEffect(flight.scale)
        .rotationEffect(.degrees(isWarping ? 12 : sin(progress * .pi * 4) * 3))
        .opacity(isWarping ? 0.32 : 1)
        .blur(radius: isWarping ? 2.4 : 0)
        .position(x: x, y: y)
        .animation(.easeInOut(duration: FlightAnimationSpec.airplaneHoverBobDuration), value: pausedAt != nil)
        .reportsFlightHitRegion(id: flight.id, region: hitRegion)
        .onPreferenceChange(RocketSizeKey.self) { contentSize = $0 }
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

    private func bellySwingAngle(elapsed: TimeInterval) -> Double {
        sin(elapsed / 3.0 * 2.0 * .pi) * 3.0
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

// The rocket icon: the prototype's exact lucide path(s) for the variant, with a
// downward flame exhaust beneath it.
private struct RocketIcon: View {
    let variant: AircraftVariant
    let elapsed: TimeInterval

    var body: some View {
        let style = aircraftVariantStyle(variant)
        return ZStack {
            RocketFlame(elapsed: elapsed)
                .offset(y: 34)

            SVGShape(paths: style.paths)
                .fill(style.fill)
                .overlay(
                    SVGShape(paths: style.paths)
                        .stroke(style.stroke, style: StrokeStyle(lineWidth: style.strokeWidth, lineCap: .round, lineJoin: .round))
                )
                .frame(width: 48, height: 48)
                .shadow(color: FlightTheme.rocket.opacity(0.45), radius: 10, x: 0, y: 4)
        }
        .frame(width: 56, height: 56)
    }
}

// The downward exhaust — three fading, pulsing flame lines beneath the rocket,
// matching the prototype's orange/yellow/rose jet stream.
private struct RocketFlame: View {
    let elapsed: TimeInterval

    var body: some View {
        let pulse = 0.6 + 0.4 * abs(sin(elapsed * 6.0))
        HStack(alignment: .top, spacing: 3) {
            flame(height: 22, color: Color(red: 0.98, green: 0.57, blue: 0.24))
            flame(height: 36, color: Color(red: 0.98, green: 0.80, blue: 0.20))
                .offset(y: 10)
            flame(height: 16, color: Color(red: 0.98, green: 0.44, blue: 0.52))
                .opacity(0.7)
        }
        .opacity(0.85 * pulse)
    }

    private func flame(height: CGFloat, color: Color) -> some View {
        Capsule()
            .fill(LinearGradient(colors: [color, .clear], startPoint: .top, endPoint: .bottom))
            .frame(width: 1.5, height: height)
    }
}

// The string connecting the banner to the rocket on either attachment.
private struct RocketString: View {
    let accent: Color

    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [accent.opacity(0.8), accent.opacity(0.2)], startPoint: .top, endPoint: .bottom))
            .frame(width: 1.5, height: 22)
    }
}

/// Carries the rocket's measured content size up so its hover box matches the art
/// exactly; the box position stays computed from x,y (frame-perfect, no lag).
private struct RocketSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}
