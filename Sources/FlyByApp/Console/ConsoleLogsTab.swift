import FlyByCore
import SwiftUI

struct ConsoleLogsTab: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(LocalizationCatalog.text("console.history.today", for: center.resolvedLanguage))
                .font(.system(size: 17.5, weight: .bold))
                .foregroundStyle(HistoryWarmTone.todayLabel)
                .frame(height: 24, alignment: .leading)
                .offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.todayLabelY)

            HistorySpecSurface(cornerRadius: 17) {
                if center.logs.isEmpty {
                    HistoryEmptyStateContent(center: center)
                } else {
                    HistoryRecentFlightsCard(
                        logs: Array(center.logs.prefix(3)),
                        sourceAccentColors: center.sourceAccentColors,
                        language: center.resolvedLanguage
                    )
                }
            }
            .frame(width: HistoryPanelSpec.cardWidth, height: HistoryPanelSpec.recentCardHeight)
            .offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.recentCardY)

            Text(LocalizationCatalog.text("console.history.milestones", for: center.resolvedLanguage))
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(HistoryWarmTone.milestoneLabel)
                .frame(height: 24, alignment: .leading)
                .offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.milestoneLabelY)

            HistorySpecSurface(cornerRadius: 17) {
                HistoryMilestoneStrip(
                    totalFlights: String(center.totalFlights),
                    totalFlightsLabel: LocalizationCatalog.text("console.history.totalFlights.label", for: center.resolvedLanguage),
                    streak: String(center.streak),
                    streakLabel: LocalizationCatalog.text("console.history.streak.label", for: center.resolvedLanguage)
                )
            }
            .frame(width: HistoryPanelSpec.cardWidth, height: HistoryPanelSpec.milestoneCardHeight)
            .offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.milestoneCardY)

            Button(role: .destructive) { center.clearLogs() } label: {
                HStack(spacing: 8) {
                    HistoryTrashMark()
                        .frame(width: 16, height: 16)

                    Text(LocalizationCatalog.text("console.history.clear", for: center.resolvedLanguage))
                }
                .frame(maxWidth: .infinity)
                .offset(x: HistoryPanelSpec.clearContentOpticalOffsetX)
            }
            .buttonStyle(HistoryClearPlaceholderButtonStyle())
            .disabled(center.logs.isEmpty)
            .frame(width: HistoryPanelSpec.cardWidth, height: HistoryPanelSpec.clearButtonHeight)
            .offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.clearButtonY)
        }
        .frame(width: HistoryPanelSpec.panelWidth, height: HistoryPanelSpec.contentHeight, alignment: .topLeading)
    }
}

private enum HistoryPanelSpec {
    static let panelWidth: CGFloat = 420
    static let contentHeight: CGFloat = 526
    static let sideInset: CGFloat = 25.6
    static let cardWidth: CGFloat = 368.7
    static let todayLabelY: CGFloat = 22.9
    static let recentCardY: CGFloat = 53.5
    static let recentCardHeight: CGFloat = 235.6
    static let milestoneLabelY: CGFloat = 306.4
    static let milestoneCardY: CGFloat = 344.9
    static let milestoneCardHeight: CGFloat = 87.4
    static let clearButtonY: CGFloat = 462.4
    static let clearButtonHeight: CGFloat = 42.9
    static let clearContentOpticalOffsetX: CGFloat = 10.7
}

private struct HistorySpecSurface<Content: View>: View {
    let cornerRadius: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                HistoryWarmTone.cardFillTop,
                                HistoryWarmTone.cardFillBottom
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color(red: 0.349, green: 0.251, blue: 0.149).opacity(0.05), radius: 13, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(HistoryWarmTone.cardStroke, lineWidth: 1)
            )
    }
}

private struct HistoryEmptyStateContent: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "paperplane")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(Color.primary.opacity(0.62))
                .frame(width: 42, height: 42)
                .background(HistoryWarmTone.aircraftDiscFill, in: Circle())

            Text(LocalizationCatalog.text("console.history.empty.title", for: center.resolvedLanguage))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.primary.opacity(0.82))

            Text(LocalizationCatalog.text("console.history.empty.subtitle", for: center.resolvedLanguage))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct HistoryRecentFlightsCard: View {
    let logs: [FlightLogEntry]
    let sourceAccentColors: [FlightSource: FlightVisualColor]
    let language: ResolvedLanguage

    var body: some View {
        ZStack(alignment: .topLeading) {
            HistoryRecentDivider()
                .offset(x: HistoryRecentLayout.dividerX, y: HistoryRecentLayout.firstDividerY)

            HistoryRecentDivider()
                .offset(x: HistoryRecentLayout.dividerX, y: HistoryRecentLayout.secondDividerY)

            ForEach(Array(logs.enumerated()), id: \.element.id) { index, log in
                HistoryRecentFlightRow(
                    log: log,
                    sourceAccentColorOverride: sourceAccentColors[log.source],
                    language: language
                )
                .frame(width: HistoryRecentLayout.rowWidth, height: HistoryRecentLayout.rowHeight, alignment: .topLeading)
                .offset(x: HistoryRecentLayout.rowX, y: HistoryRecentLayout.firstRowY + CGFloat(index) * HistoryRecentLayout.rowSpacing)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private enum HistoryRecentLayout {
    static let rowX: CGFloat = 15.4
    static let firstRowY: CGFloat = 17.7
    static let rowSpacing: CGFloat = 75.8
    static let rowWidth: CGFloat = 338
    static let rowHeight: CGFloat = 56
    static let iconY: CGFloat = 5
    static let titleX: CGFloat = 60.4
    static let titleY: CGFloat = 2.8
    static let metadataX: CGFloat = 60.4
    static let metadataY: CGFloat = 32.2
    static let timeX: CGFloat = 289
    static let timeY: CGFloat = 14.1
    static let dividerX: CGFloat = 15.1
    static let dividerWidth: CGFloat = 338.7
    static let firstDividerY: CGFloat = 82.5
    static let secondDividerY: CGFloat = 158.8
}

private struct HistoryRecentDivider: View {
    var body: some View {
        Rectangle()
            .fill(HistoryWarmTone.divider)
            .frame(width: HistoryRecentLayout.dividerWidth, height: 1)
    }
}

private struct HistoryRecentFlightRow: View {
    let log: FlightLogEntry
    let sourceAccentColorOverride: FlightVisualColor?
    let language: ResolvedLanguage

    var body: some View {
        ZStack(alignment: .topLeading) {
            HistoryRecentAircraftDisc(skin: log.skin)
                .frame(width: 45, height: 45)
                .offset(x: 0, y: HistoryRecentLayout.iconY)

            Text(log.message)
                .font(.system(size: 16.2, weight: .regular))
                .foregroundStyle(Color.primary.opacity(0.86))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: 248, alignment: .leading)
                .offset(x: HistoryRecentLayout.titleX, y: HistoryRecentLayout.titleY)

            HStack(spacing: 6) {
                Text(log.source.displayName)
                    .foregroundStyle(sourceColor)
                    .lineLimit(1)

                Circle()
                    .fill(Color.secondary.opacity(0.46))
                    .frame(width: 3, height: 3)

                Text(LocalizationCatalog.text(log.skin.localizationKey, for: language))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(LocalizationCatalog.text(log.status.localizationKey, for: language))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.13), in: Capsule())
            }
            .font(.system(size: 12.7, weight: .regular))
            .frame(width: 180, alignment: .leading)
            .offset(x: HistoryRecentLayout.metadataX, y: HistoryRecentLayout.metadataY)

            Text(FlightLogEntry.displayTime(for: log.date))
                .font(.system(size: 13.5, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
                .offset(x: HistoryRecentLayout.timeX, y: HistoryRecentLayout.timeY)
        }
    }

    private var sourceColor: Color {
        (sourceAccentColorOverride ?? log.sourceAccentColor).map(Color.init) ?? .secondary
    }

    private var statusColor: Color {
        switch log.status {
        case .success: .green
        case .queued: .cyan
        case .warn: .orange
        case .blocked: .red
        }
    }
}

private struct HistoryRecentAircraftDisc: View {
    let skin: AircraftSkin

    var body: some View {
        ZStack {
            Circle()
                .fill(HistoryWarmTone.aircraftDiscFill)

            HistoryRecentAircraftGlyph(skin: skin)
                .stroke(
                    skin == .rocket ? HistoryWarmTone.aircraftAccent : HistoryWarmTone.aircraftStroke.opacity(0.70),
                    style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 30, height: 30)
                .rotationEffect(.degrees(skin == .rocket ? -20 : -8))
                .offset(x: skin == .rocket ? -1 : 0, y: skin == .rocket ? 1 : 0)
        }
    }
}

private struct HistoryRecentAircraftGlyph: Shape {
    let skin: AircraftSkin

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let scale = min(rect.width, rect.height) / 30
        let origin = CGPoint(x: rect.midX - 15 * scale, y: rect.midY - 15 * scale)

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + x * scale, y: origin.y + y * scale)
        }

        switch skin {
        case .rocket:
            path.move(to: point(7, 19))
            path.addLine(to: point(22, 8))
            path.addLine(to: point(17, 23))
            path.addLine(to: point(13, 17))
            path.addLine(to: point(7, 19))
            path.move(to: point(9, 23))
            path.addLine(to: point(4, 26))
            path.move(to: point(11, 25))
            path.addLine(to: point(6, 28))
        case .airplane, .ufo:
            path.move(to: point(5, 16))
            path.addLine(to: point(25, 7))
            path.addLine(to: point(18, 24))
            path.addLine(to: point(14, 18))
            path.addLine(to: point(8, 22))
            path.move(to: point(14, 18))
            path.addLine(to: point(25, 7))
        }

        return path
    }
}

private enum HistoryMilestoneIcon {
    case flag
    case flame
}

private enum HistoryMilestoneLayout {
    static let cardWidth: CGFloat = 368.7
    static let cardHeight: CGFloat = 87.4
    static let discSize: CGFloat = 45
    static let flightsDiscX: CGFloat = 21.4
    static let streakDiscX: CGFloat = 209.4
    static let discY: CGFloat = 21.8
    static let flagX: CGFloat = 31.9
    static let flagY: CGFloat = 30.65
    static let flameX: CGFloat = 218
    static let flameY: CGFloat = 30.6
    static let valueY: CGFloat = 16.3
    static let valueHeight: CGFloat = 31
    static let flightsValueX: CGFloat = 90.8
    static let flightsValueWidth: CGFloat = 50
    static let streakValueX: CGFloat = 274
    static let streakValueWidth: CGFloat = 42
    static let labelY: CGFloat = 50.1
    static let labelHeight: CGFloat = 20
    static let flightsLabelX: CGFloat = 90
    static let flightsLabelWidth: CGFloat = 64
    static let streakLabelX: CGFloat = 274.2
    static let streakLabelWidth: CGFloat = 76
    static let dividerX: CGFloat = 183.8
    static let dividerY: CGFloat = 14.5
    static let dividerHeight: CGFloat = 60.7
}

private struct HistoryMilestoneStrip: View {
    let totalFlights: String
    let totalFlightsLabel: String
    let streak: String
    let streakLabel: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            HistoryMilestoneDisc(icon: .flag)
                .offset(x: HistoryMilestoneLayout.flightsDiscX, y: HistoryMilestoneLayout.discY)

            Text(totalFlights)
                .font(.system(size: 25.5, weight: .regular))
                .foregroundStyle(Color.primary.opacity(0.90))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: HistoryMilestoneLayout.flightsValueWidth, height: HistoryMilestoneLayout.valueHeight, alignment: .leading)
                .offset(x: HistoryMilestoneLayout.flightsValueX, y: HistoryMilestoneLayout.valueY)

            Text(totalFlightsLabel)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HistoryWarmTone.milestoneLabel)
                .lineLimit(1)
                .frame(width: HistoryMilestoneLayout.flightsLabelWidth, height: HistoryMilestoneLayout.labelHeight, alignment: .leading)
                .offset(x: HistoryMilestoneLayout.flightsLabelX, y: HistoryMilestoneLayout.labelY)

            Rectangle()
                .fill(HistoryWarmTone.divider)
                .frame(width: 1, height: HistoryMilestoneLayout.dividerHeight)
                .offset(x: HistoryMilestoneLayout.dividerX, y: HistoryMilestoneLayout.dividerY)

            HistoryMilestoneDisc(icon: .flame)
                .offset(x: HistoryMilestoneLayout.streakDiscX, y: HistoryMilestoneLayout.discY)

            Text(streak)
                .font(.system(size: 25.5, weight: .regular))
                .foregroundStyle(Color.primary.opacity(0.90))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: HistoryMilestoneLayout.streakValueWidth, height: HistoryMilestoneLayout.valueHeight, alignment: .leading)
                .offset(x: HistoryMilestoneLayout.streakValueX, y: HistoryMilestoneLayout.valueY)

            Text(streakLabel)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HistoryWarmTone.milestoneLabel)
                .lineLimit(1)
                .frame(width: HistoryMilestoneLayout.streakLabelWidth, height: HistoryMilestoneLayout.labelHeight, alignment: .leading)
                .offset(x: HistoryMilestoneLayout.streakLabelX, y: HistoryMilestoneLayout.labelY)
        }
        .frame(width: HistoryMilestoneLayout.cardWidth, height: HistoryMilestoneLayout.cardHeight, alignment: .topLeading)
    }
}

private struct HistoryMilestoneDisc: View {
    let icon: HistoryMilestoneIcon

    var body: some View {
        ZStack(alignment: .topLeading) {
            Circle()
                .fill(HistoryWarmTone.milestoneDiscFill)
                .frame(width: HistoryMilestoneLayout.discSize, height: HistoryMilestoneLayout.discSize)

            HistoryMilestoneGlyph(icon: icon)
                .stroke(HistoryWarmTone.milestoneTint, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                .frame(width: icon.glyphSize.width, height: icon.glyphSize.height)
                .offset(icon.glyphOffset)
        }
        .frame(width: HistoryMilestoneLayout.discSize, height: HistoryMilestoneLayout.discSize, alignment: .topLeading)
    }
}

private extension HistoryMilestoneIcon {
    var viewBox: CGSize {
        switch self {
        case .flag:
            CGSize(width: 24, height: 24)
        case .flame:
            CGSize(width: 24, height: 29)
        }
    }

    var glyphSize: CGSize {
        switch self {
        case .flag:
            CGSize(width: 24, height: 27.3)
        case .flame:
            CGSize(width: 24, height: 29)
        }
    }

    var glyphOffset: CGSize {
        switch self {
        case .flag:
            CGSize(
                width: HistoryMilestoneLayout.flagX - HistoryMilestoneLayout.flightsDiscX,
                height: HistoryMilestoneLayout.flagY - HistoryMilestoneLayout.discY
            )
        case .flame:
            CGSize(
                width: HistoryMilestoneLayout.flameX - HistoryMilestoneLayout.streakDiscX,
                height: HistoryMilestoneLayout.flameY - HistoryMilestoneLayout.discY
            )
        }
    }
}

private struct HistoryMilestoneGlyph: Shape {
    let icon: HistoryMilestoneIcon

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let viewBox = icon.viewBox
        let scale = min(rect.width / viewBox.width, rect.height / viewBox.height)
        let origin = CGPoint(
            x: rect.midX - viewBox.width * scale / 2,
            y: rect.midY - viewBox.height * scale / 2
        )

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + x * scale, y: origin.y + y * scale)
        }

        switch icon {
        case .flag:
            // Figma vector 23:2 (viewBox 24×24)
            path.move(to: point(6.5, 19))
            path.addLine(to: point(6.5, 5))
            path.move(to: point(6.7, 6.2))
            path.addCurve(to: point(14.4, 6.5), control1: point(9.5, 4.9), control2: point(11.9, 5.1))
            path.addCurve(to: point(19, 6.8), control1: point(16.1, 7.4), control2: point(17.5, 7.5))
            path.addLine(to: point(19, 14.8))
            path.addCurve(to: point(14, 14.5), control1: point(17.3, 15.5), control2: point(15.7, 15.4))
            path.addCurve(to: point(6.7, 14.2), control1: point(11.4, 13.1), control2: point(9.3, 12.9))
            path.closeSubpath()
        case .flame:
            // Figma vector 9:66 (viewBox 24×29)
            path.move(to: point(13.05, 3.806))
            path.addCurve(to: point(8.7, 16.675), control1: point(13.5, 8.609), control2: point(8.7, 11.056))
            path.addCurve(to: point(14.1, 23.381), control1: point(8.7, 20.753), control2: point(11.175, 23.381))
            path.addCurve(to: point(19.125, 17.0375), control1: point(16.95, 23.381), control2: point(19.125, 20.572))
            path.addCurve(to: point(13.95, 6.434), control1: point(19.125, 12.506), control2: point(16.275, 9.334))
            path.addCurve(to: point(10.875, 11.691), control1: point(13.65, 9.063), control2: point(12.15, 10.15))
            path.addCurve(to: point(13.05, 3.806), control1: point(11.025, 8.972), control2: point(11.625, 6.253))
            path.closeSubpath()
            path.move(to: point(13.95, 15.678))
            path.addCurve(to: point(12, 19.666), control1: point(12.6, 16.856), control2: point(12, 18.306))
            path.addCurve(to: point(14.1, 22.203), control1: point(12, 21.206), control2: point(12.975, 22.203))
            path.addCurve(to: point(16.2, 19.666), control1: point(15.3, 22.203), control2: point(16.2, 21.116))
            path.addCurve(to: point(13.95, 15.678), control1: point(16.2, 18.034), control2: point(15.3, 16.584))
            path.closeSubpath()
        }

        return path
    }
}

private struct HistoryTrashMark: View {
    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let lineWidth = max(1.2, size * 0.095)

            Path { path in
                let x = { (value: CGFloat) in value / 16 * size + (proxy.size.width - size) / 2 }
                let y = { (value: CGFloat) in value / 16 * size + (proxy.size.height - size) / 2 }

                path.move(to: CGPoint(x: x(4.0), y: y(4.7)))
                path.addLine(to: CGPoint(x: x(12.0), y: y(4.7)))
                path.move(to: CGPoint(x: x(6.6), y: y(3.0)))
                path.addLine(to: CGPoint(x: x(9.4), y: y(3.0)))
                path.move(to: CGPoint(x: x(5.2), y: y(6.1)))
                path.addLine(to: CGPoint(x: x(5.8), y: y(13.0)))
                path.addQuadCurve(to: CGPoint(x: x(7.0), y: y(14.0)), control: CGPoint(x: x(5.9), y: y(13.8)))
                path.addLine(to: CGPoint(x: x(9.0), y: y(14.0)))
                path.addQuadCurve(to: CGPoint(x: x(10.2), y: y(13.0)), control: CGPoint(x: x(10.1), y: y(13.8)))
                path.addLine(to: CGPoint(x: x(10.8), y: y(6.1)))
                path.move(to: CGPoint(x: x(7.3), y: y(7.0)))
                path.addLine(to: CGPoint(x: x(7.3), y: y(12.2)))
                path.move(to: CGPoint(x: x(8.8), y: y(7.0)))
                path.addLine(to: CGPoint(x: x(8.8), y: y(12.2)))
            }
            .stroke(HistoryWarmTone.clearPlaceholderForeground, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct HistoryClearPlaceholderButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14.5, weight: .medium))
            .foregroundStyle(isEnabled ? Color.primary.opacity(0.58) : HistoryWarmTone.clearPlaceholderForeground)
            .tint(HistoryWarmTone.clearPlaceholderForeground)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(HistoryWarmTone.clearPlaceholderFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(HistoryWarmTone.clearPlaceholderStroke, lineWidth: 0.8)
            )
    }
}
