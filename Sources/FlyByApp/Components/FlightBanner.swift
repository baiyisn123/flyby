import SwiftUI

/// The flight's message pill, matching the prototype: a dark slate card with a
/// pulsing "live" dot, the message, and (tail only) a small status badge. The
/// border, badge, and message tint follow the flight's source accent; the pulse
/// dot is a fixed emerald "success" cue. `compact` renders the smaller belly
/// banner the prototype hangs under the plane (no badge, tighter type/padding).
struct FlightBanner: View {
    let text: String
    let badge: String
    let accent: Color
    /// Tail-attached banners flatten the trailing (right) corners where the rope
    /// meets the plane, matching the prototype's `rounded-l-xl rounded-r-md`.
    /// Belly and rocket banners stay uniformly rounded.
    var flatTrailingCorner: Bool = false
    /// The compact belly banner omits the status badge, matching the prototype
    /// (the badge only rides the tail banner).
    var showBadge: Bool = true
    /// The belly banner is smaller than the tail banner in the prototype
    /// (`text-[10px]`, tighter padding, narrower max width, smaller dot).
    var compact: Bool = false

    @State private var pinging = false

    private static let cardFill = Color(red: 0.04, green: 0.045, blue: 0.06)  // near-black for crisp text contrast (owner pref over the prototype's slate navy)
    private static let dotColor = Color(red: 0.20, green: 0.83, blue: 0.55)
    private static let textColor = Color(red: 0.93, green: 0.95, blue: 0.99)

    // Sizes mirror the prototype's two banners: the tail card vs the smaller belly card.
    private var dotSize: CGFloat { compact ? 8 : 10 }
    private var fontSize: CGFloat { compact ? 11 : 12.5 }
    private var rowSpacing: CGFloat { compact ? 8 : 10 }
    private var leadingPadding: CGFloat { compact ? 10 : 12 }
    private var trailingPadding: CGFloat { compact ? 8 : 10 }
    private var verticalPadding: CGFloat { compact ? 4 : 6 }
    private var maxTextWidth: CGFloat { compact ? 200 : 260 }

    private var bannerShape: AnyShape {
        if flatTrailingCorner {
            AnyShape(UnevenRoundedRectangle(
                topLeadingRadius: 12,
                bottomLeadingRadius: 12,
                bottomTrailingRadius: 6,
                topTrailingRadius: 6,
                style: .continuous
            ))
        } else {
            AnyShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    var body: some View {
        HStack(spacing: rowSpacing) {
            ZStack {
                Circle()
                    .fill(Self.dotColor)
                    .scaleEffect(pinging ? 2.3 : 1)
                    .opacity(pinging ? 0 : 0.7)
                Circle()
                    .fill(Self.dotColor)
                    .overlay(Circle().stroke(.black.opacity(0.35), lineWidth: 1))
            }
            .frame(width: dotSize, height: dotSize)

            Text(text)
                .font(.system(size: fontSize, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(Self.textColor)
                .shadow(color: .black.opacity(0.6), radius: 0.8, x: 0, y: 0.5)  // light edge definition
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: maxTextWidth, alignment: .leading)

            if showBadge {
                Text(badge)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(accent.opacity(0.35), lineWidth: 1)
                    )
            }
        }
        .padding(.leading, leadingPadding)
        .padding(.trailing, trailingPadding)
        .padding(.vertical, verticalPadding)
        .background(Self.cardFill.opacity(0.97), in: bannerShape)
        .overlay(bannerShape.stroke(accent.opacity(0.3), lineWidth: 1))
        .shadow(color: .black.opacity(0.6), radius: 10, x: 0, y: 8)
        .onAppear {
            withAnimation(.easeOut(duration: 1.5).repeatForever(autoreverses: false)) {
                pinging = true
            }
        }
    }
}
