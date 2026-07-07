import FlyByCore
import SwiftUI

struct AirplaneFlightView: View {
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
    @State private var bannerSize: CGSize = .zero

    private var duration: TimeInterval {
        FlightAnimationSpec.airplaneBaseDuration / flight.speedFactor
    }

    var body: some View {
        let badge = LocalizationCatalog.text(flight.badgeKey ?? "banner.badge.airplane", for: FlightCenter.shared.resolvedLanguage)
        let progress = progress(at: now)
        let baseY = canvasSize.height * (0.15 + Double(flight.lane) * 0.075)
        let hoverBob = if let pausedAt {
            FlightAnimationSpec.aircraftHoverBobOffset(
                elapsed: now.timeIntervalSince(pausedAt),
                canvasHeight: canvasSize.height
            )
        } else {
            0.0
        }
        let x = canvasSize.width * (-0.12 + progress * 1.62)
        let y = baseY + hoverBob
        let scale = CGFloat(flight.scale)
        let isBelly = flight.attachmentStyle == .belly
        // Analytical hit region (frame-perfect — it tracks the fast-moving plane
        // every frame, where a SwiftUI-layout-measured region would lag a frame
        // behind). Tail: a short box hugging the plane+banner row so approaching
        // from above/below doesn't pause before touching it. Belly: taller and
        // shifted down to cover the banner hanging beneath the plane.
        // Hug the rendered content so hover only pauses on touch (the prototype's
        // element-box behaviour) instead of a loose fixed box. Width is estimated
        // from the message since the banner grows with it.
        // Use the banner's MEASURED rendered size (no more guessing its width) for an
        // exact content box, but keep the box POSITION computed analytically from x,y so
        // it tracks the fast plane every frame with no lag. The size is stable in flight,
        // so measuring it doesn't reintroduce the frame-lag a layout-derived region would.
        let bw = bannerSize.width > 0 ? bannerSize.width : (isBelly ? 150 : 190)
        let bh = bannerSize.height > 0 ? bannerSize.height : 34
        let hitW: CGFloat = isBelly ? max(40, bw) : bw + 28 + 40   // belly: banner under plane; tail: banner+rope+plane
        let hitH: CGFloat = isBelly ? (64 + bh) : max(40, bh)       // belly: plane + string + banner stacked
        let hitCenterY = CGFloat(y) + (isBelly ? (24 + bh) / 2 : 0) * scale  // belly: center between plane and hanging banner
        let hitRegion = flightHitRegion(
            center: CGPoint(x: CGFloat(x), y: hitCenterY),
            size: CGSize(width: (hitW + 6) * scale, height: (hitH + 6) * scale)
        )
        let isWarping = warpStartedAt != nil
        let accent = FlightTheme.airplane
        let elapsed = now.timeIntervalSince(startedAt)
        let ribbon = FlightAnimationSpec.airplaneRibbonWave(elapsed: elapsed)

        return Group {
            switch flight.attachmentStyle {
            case .tail:
                HStack(spacing: 0) {
                    HStack(spacing: 0) {
                        FlightBanner(text: flight.message, badge: badge, accent: accent, flatTrailingCorner: true)
                            .background(GeometryReader { proxy in Color.clear.preference(key: BannerSizeKey.self, value: proxy.size) })
                        AirplaneRopeConnector(accent: accent, elapsed: elapsed)
                            .padding(.trailing, -2)
                    }
                    .offset(y: ribbon.yOffset)
                    .rotationEffect(.degrees(ribbon.rotationDegrees), anchor: .trailing)

                    AirplanePlaneIcon(variant: flight.variant, isWarping: isWarping, elapsed: elapsed)
                }
            case .belly:
                AirplanePlaneIcon(variant: flight.variant, isWarping: isWarping, elapsed: elapsed)
                    // Background (not overlay) so the connector sits BEHIND the plane —
                    // matching the prototype's z-10 belly vs z-20 plane, so the ~8pt
                    // overlap is hidden behind the craft instead of drawn across it.
                    .background(alignment: .bottom) {
                        VStack(spacing: 0) {
                            Rectangle()
                                .fill(LinearGradient(
                                    colors: [accent.opacity(0.9), accent.opacity(0.4)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ))
                                .frame(width: 1.5, height: 24)
                                .padding(.bottom, -2)  // overlap the banner so the fade doesn't read as a break
                            FlightBanner(text: flight.message, badge: badge, accent: accent, showBadge: false, compact: true)
                                .background(GeometryReader { proxy in Color.clear.preference(key: BannerSizeKey.self, value: proxy.size) })
                        }
                        // Size to the banner's own content (its Text caps at 200pt) instead of
                        // the 40pt plane width the enclosing .background proposes — otherwise the
                        // message is crushed to ~2 characters.
                        .fixedSize(horizontal: true, vertical: false)
                        .rotationEffect(.degrees(bellySwingAngle(elapsed: elapsed)), anchor: .top)
                        // Overlap the connector ~8pt up into the (rotated) plane body so it
                        // visibly bridges the plane and the hanging banner — mirrors the
                        // prototype's `top-80%` overlap instead of butting the frame edge.
                        .alignmentGuide(VerticalAlignment.bottom) { dimensions in dimensions[.top] + 8 }
                    }
            }
        }
        .scaleEffect(flight.scale)
        .rotationEffect(.degrees(isWarping ? 8 : 0))
        .opacity(isWarping ? 0.28 : 1)
        .blur(radius: isWarping ? 3 : 0)
        .position(x: x, y: y)
        .animation(.easeInOut(duration: FlightAnimationSpec.airplaneHoverBobDuration), value: pausedAt != nil)
        .reportsFlightHitRegion(id: flight.id, region: hitRegion)
        .onPreferenceChange(BannerSizeKey.self) { bannerSize = $0 }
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
        // Matches the prototype's `swing` keyframes: ±3° over a 3s cycle.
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

// The aircraft icon: the prototype's exact lucide path for the variant, drawn
// with a translucent fill, a thin neon stroke, a colored glow, and a trailing
// jet stream — plus the warp trail when tapped.
private struct AirplanePlaneIcon: View {
    let variant: AircraftVariant
    let isWarping: Bool
    let elapsed: TimeInterval

    var body: some View {
        let style = aircraftVariantStyle(variant)
        return ZStack {
            AirplaneJetStream(elapsed: elapsed)
                .offset(x: -26)

            SVGShape(paths: style.paths)
                .fill(style.fill)
                .overlay(
                    SVGShape(paths: style.paths)
                        .stroke(style.stroke, style: StrokeStyle(lineWidth: style.strokeWidth, lineCap: .round, lineJoin: .round))
                )
                .frame(width: 40, height: 40)
                .rotationEffect(.degrees(style.rotation))
                .shadow(color: FlightTheme.airplane.opacity(0.5), radius: 9, x: 0, y: 4)

            if isWarping {
                AirplaneWarpTrailView()
                    .offset(x: -38)
            }
        }
        .frame(width: 40, height: 40)
    }
}

// The trailing vapor stream behind the plane — three fading lines that pulse,
// matching the prototype's indigo/cyan/fuchsia jet stream.
private struct AirplaneJetStream: View {
    let elapsed: TimeInterval

    var body: some View {
        let pulse = 0.55 + 0.45 * abs(sin(elapsed * 3.0))
        VStack(alignment: .trailing, spacing: 3) {
            vapor(width: 22, color: Color(red: 0.65, green: 0.71, blue: 0.99))
            vapor(width: 36, color: Color(red: 0.40, green: 0.91, blue: 0.98))
                .offset(x: -10)
            vapor(width: 16, color: Color(red: 0.94, green: 0.65, blue: 0.99))
                .opacity(0.7)
        }
        .opacity(0.8 * pulse)
    }

    private func vapor(width: CGFloat, color: Color) -> some View {
        Capsule()
            .fill(LinearGradient(colors: [.clear, color], startPoint: .leading, endPoint: .trailing))
            .frame(width: width, height: 1.5)
    }
}

// The tail rope: a short dashed line fading into the source color with a small
// pulsing dot at the plane end.
private struct AirplaneRopeConnector: View {
    let accent: Color
    let elapsed: TimeInterval

    var body: some View {
        let pulse = 0.5 + 0.5 * abs(sin(elapsed * 3.0))
        ZStack(alignment: .trailing) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 6))
                path.addLine(to: CGPoint(x: 28, y: 6))
            }
            .stroke(
                LinearGradient(colors: [accent.opacity(0), accent.opacity(0.9)], startPoint: .leading, endPoint: .trailing),
                style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])
            )
            .frame(width: 28, height: 12)

            Circle()
                .fill(accent)
                .frame(width: 3.5, height: 3.5)
                .opacity(pulse)
                .offset(x: -1)
        }
        .frame(width: 28, height: 12)
    }
}

private struct AirplaneWarpTrailView: View {
    var body: some View {
        Capsule()
            .fill(.linearGradient(colors: [.white.opacity(0.9), .clear], startPoint: .trailing, endPoint: .leading))
            .frame(width: 180, height: 4)
            .blur(radius: 2)
    }
}

/// Carries the banner's measured rendered size up to the flight view so the hover
/// box can use its exact width/height instead of guessing. The box position stays
/// computed from x,y (frame-perfect, no lag); only the stable size is measured.
private struct BannerSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}
