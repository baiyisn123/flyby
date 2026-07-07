import SwiftUI

struct FlightPreviewBanner: View {
    let label: String
    var compact = false
    var showRibbon = true

    var body: some View {
        // Plane sits to the left (banner on the right) when the ribbon shows; it
        // flies near the centre when the hero stands alone (idle Timer screen).
        let planeX: CGFloat = showRibbon ? (compact ? -84 : -90) : 88
        let trailX: CGFloat = showRibbon ? -2 : -52
        let trailY: CGFloat = showRibbon ? 2 : 24
        let shadowX: CGFloat = showRibbon ? -30 : 58

        return ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.72, green: 0.84, blue: 0.92),
                            Color(red: 0.84, green: 0.89, blue: 0.91),
                            Color(red: 0.97, green: 0.93, blue: 0.84),
                            Color(red: 0.99, green: 0.89, blue: 0.76)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // warm low light along the horizon
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 1.0, green: 0.92, blue: 0.78).opacity(0.72), Color.white.opacity(0.0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 190
                    )
                )
                .frame(width: 340, height: 150)
                .offset(x: -12, y: 72)

            // sun, upper right
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 1.0, green: 0.98, blue: 0.91).opacity(0.95), Color.white.opacity(0.0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 66
                    )
                )
                .frame(width: 170, height: 170)
                .offset(x: 124, y: -44)

            if !showRibbon {
                FlightPreviewMountainLayer()
                    .frame(height: 92)
                    .offset(y: 38)

                Ellipse()
                    .fill(Color.white.opacity(0.30))
                    .frame(width: 360, height: 66)
                    .blur(radius: 18)
                    .offset(x: 6, y: 68)

                FlightPreviewArcTrail()
                    .frame(width: 310, height: 112)
                    .offset(x: 8, y: 6)
            }

            // clouds
            Ellipse()
                .fill(Color.white.opacity(0.88))
                .frame(width: 172, height: 40)
                .blur(radius: 12)
                .offset(x: -124, y: 34)

            Ellipse()
                .fill(Color.white.opacity(0.72))
                .frame(width: 136, height: 30)
                .blur(radius: 10)
                .offset(x: 134, y: 46)

            Ellipse()
                .fill(Color.white.opacity(0.52))
                .frame(width: 120, height: 26)
                .blur(radius: 9)
                .offset(x: 12, y: 62)

            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(width: compact ? 130 : 172, height: 12)
                .blur(radius: 10)
                .offset(x: shadowX, y: compact ? 28 : 48)

            FlightPreviewMotionTrail()
                .frame(width: compact ? 206 : (showRibbon ? 244 : 220), height: compact ? 54 : (showRibbon ? 68 : 54))
                .opacity(showRibbon ? 1 : 0.62)
                .offset(x: trailX, y: trailY)

            PaperPlaneMark()
                .frame(width: compact ? 104 : (showRibbon ? 132 : 108), height: compact ? 63 : (showRibbon ? 80 : 65))
                .shadow(color: .black.opacity(0.16), radius: 15, x: 0, y: 10)
                .offset(x: planeX, y: showRibbon ? -2 : -24)

            if showRibbon {
                FlightRibbonTag(label: label)
                    .frame(width: compact ? 150 : 156, height: compact ? 42 : 46)
                    .offset(x: compact ? 64 : 68, y: 0)
            }
        }
        .frame(height: compact ? 118 : 146)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.5), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

private struct FlightPreviewMountainLayer: View {
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: -width * 0.06, y: height * 0.84))
                    path.addCurve(
                        to: CGPoint(x: width * 0.44, y: height * 0.62),
                        control1: CGPoint(x: width * 0.12, y: height * 0.74),
                        control2: CGPoint(x: width * 0.28, y: height * 0.70)
                    )
                    path.addCurve(
                        to: CGPoint(x: width * 1.08, y: height * 0.36),
                        control1: CGPoint(x: width * 0.66, y: height * 0.50),
                        control2: CGPoint(x: width * 0.82, y: height * 0.44)
                    )
                    path.addLine(to: CGPoint(x: width * 1.08, y: height))
                    path.addLine(to: CGPoint(x: -width * 0.06, y: height))
                    path.closeSubpath()
                }
                .fill(Color(red: 0.58, green: 0.61, blue: 0.64).opacity(0.10))
                .blur(radius: 1.2)

                Path { path in
                    path.move(to: CGPoint(x: width * 0.34, y: height * 0.92))
                    path.addLine(to: CGPoint(x: width * 0.58, y: height * 0.58))
                    path.addLine(to: CGPoint(x: width * 0.72, y: height * 0.76))
                    path.addLine(to: CGPoint(x: width * 0.86, y: height * 0.46))
                    path.addLine(to: CGPoint(x: width * 1.10, y: height * 0.84))
                    path.addLine(to: CGPoint(x: width * 1.10, y: height))
                    path.addLine(to: CGPoint(x: width * 0.34, y: height))
                    path.closeSubpath()
                }
                .fill(Color(red: 0.52, green: 0.56, blue: 0.60).opacity(0.12))
                .blur(radius: 1.8)
            }
        }
    }
}

private struct FlightPreviewArcTrail: View {
    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 12, y: 82))
                path.addCurve(
                    to: CGPoint(x: 272, y: 28),
                    control1: CGPoint(x: 94, y: 72),
                    control2: CGPoint(x: 174, y: 44)
                )
            }
            .stroke(Color.white.opacity(0.42), style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
            .blur(radius: 0.7)

            Path { path in
                path.move(to: CGPoint(x: 34, y: 90))
                path.addCurve(
                    to: CGPoint(x: 236, y: 45),
                    control1: CGPoint(x: 104, y: 82),
                    control2: CGPoint(x: 168, y: 60)
                )
            }
            .stroke(Color(red: 1.0, green: 0.94, blue: 0.82).opacity(0.22), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            .blur(radius: 4)
        }
    }
}

private struct FlightPreviewMotionTrail: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.white.opacity(0.52))
                .frame(width: 214, height: 8)
                .blur(radius: 2.4)
                .offset(x: 28)

            Capsule()
                .fill(Color.white.opacity(0.38))
                .frame(width: 150, height: 6)
                .blur(radius: 1)
                .offset(x: 48, y: -18)

            Capsule()
                .fill(Color.white.opacity(0.30))
                .frame(width: 116, height: 5)
                .blur(radius: 1)
                .offset(x: 48, y: 18)
        }
    }
}

private struct PaperPlaneMark: View {
    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 2, y: 28))
                path.addLine(to: CGPoint(x: 94, y: 2))
                path.addLine(to: CGPoint(x: 62, y: 56))
                path.addLine(to: CGPoint(x: 48, y: 38))
                path.addLine(to: CGPoint(x: 30, y: 48))
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [Color.white, Color.white.opacity(0.86)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            Path { path in
                path.move(to: CGPoint(x: 48, y: 38))
                path.addLine(to: CGPoint(x: 94, y: 2))
                path.addLine(to: CGPoint(x: 62, y: 56))
                path.closeSubpath()
            }
            .fill(Color.white.opacity(0.32))

            Path { path in
                path.move(to: CGPoint(x: 30, y: 48))
                path.addLine(to: CGPoint(x: 48, y: 38))
                path.addLine(to: CGPoint(x: 94, y: 2))
            }
            .stroke(Color.black.opacity(0.10), lineWidth: 1.2)
        }
        .rotationEffect(.degrees(-7))
    }
}

private struct FlightRibbonTag: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.leading, 30)
            .padding(.trailing, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(
                FlightRibbonShape()
                    .fill(
                        LinearGradient(
                            colors: [Color.black.opacity(0.76), Color.black.opacity(0.60)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 6)
    }
}

private struct FlightRibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let notch = rect.width * 0.10
        let tail = rect.width * 0.11
        let radius: CGFloat = 8

        path.move(to: CGPoint(x: notch + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - tail, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - tail * 0.45, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: notch + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: notch, y: rect.maxY - radius), control: CGPoint(x: notch, y: rect.maxY))
        path.addLine(to: CGPoint(x: notch, y: rect.midY + 3))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: notch, y: rect.midY - 3))
        path.addLine(to: CGPoint(x: notch, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: notch + radius, y: rect.minY), control: CGPoint(x: notch, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
