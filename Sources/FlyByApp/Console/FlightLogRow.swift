import FlyByCore
import SwiftUI

struct FlightLogRow: View {
    let log: FlightLogEntry
    let sourceAccentColorOverride: FlightVisualColor?
    let language: ResolvedLanguage

    init(log: FlightLogEntry, sourceAccentColorOverride: FlightVisualColor? = nil, language: ResolvedLanguage) {
        self.log = log
        self.sourceAccentColorOverride = sourceAccentColorOverride
        self.language = language
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            HistoryAircraftMark(skin: log.skin)
                .frame(width: 48, height: 48)
                .background(HistoryWarmTone.aircraftDiscFill, in: Circle())
                .overlay(
                    Circle()
                        .stroke(HistoryWarmTone.aircraftDiscStroke, lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(log.message)
                    .font(.system(size: 15.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)

                HStack(spacing: 6) {
                    Text(log.source.displayName)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(sourceColor)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Circle()
                        .fill(Color.secondary.opacity(0.42))
                        .frame(width: 3, height: 3)

                    Text(skinText)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(statusText)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(statusColor.opacity(0.13), in: Capsule())
                }
            }

            Spacer(minLength: 8)

            Text(FlightLogEntry.displayTime(for: log.date))
                .font(.system(size: 13.5, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .help(accessibilitySummary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(log.message)
        .accessibilityValue(LocalizationCatalog.format("logs.row.a11yValue", for: language, statusText, log.source.displayName, skinText))
        .accessibilityHint(LocalizationCatalog.format("logs.row.a11yHint", for: language, FlightLogEntry.displayTime(for: log.date)))
    }

    private var statusColor: Color {
        switch log.status {
        case .success: .green
        case .queued: .cyan
        case .warn: .orange
        case .blocked: .red
        }
    }

    private var sourceColor: Color {
        (sourceAccentColorOverride ?? log.sourceAccentColor).map(Color.init) ?? .secondary
    }

    private var statusText: String {
        LocalizationCatalog.text(log.status.localizationKey, for: language)
    }

    private var skinText: String {
        LocalizationCatalog.text(log.skin.localizationKey, for: language)
    }

    private var accessibilitySummary: String {
        LocalizationCatalog.format("logs.row.summary", for: language, FlightLogEntry.displayTime(for: log.date), log.message, statusText, log.source.displayName, skinText)
    }
}

struct HistoryWarmTone {
    static let sectionLabel = Color(red: 0.420, green: 0.405, blue: 0.380).opacity(0.74)
    static let todayLabel = Color(red: 0.467, green: 0.451, blue: 0.427)
    static let milestoneLabel = Color(red: 0.443, green: 0.427, blue: 0.416)
    static let cardFillTop = Color(red: 0.984, green: 0.969, blue: 0.957).opacity(0.78)
    static let cardFillBottom = Color(red: 0.984, green: 0.969, blue: 0.957).opacity(0.78)
    static let cardStroke = Color(red: 0.871, green: 0.847, blue: 0.831)
    static let aircraftDiscFill = Color(red: 0.988, green: 0.966, blue: 0.938).opacity(0.80)
    static let aircraftDiscStroke = Color.white.opacity(0.58)
    static let aircraftFill = Color(red: 0.760, green: 0.675, blue: 0.560).opacity(0.065)
    static let aircraftStroke = Color(red: 0.390, green: 0.385, blue: 0.365)
    static let aircraftAccent = Color(red: 0.805, green: 0.475, blue: 0.220)
    static let milestoneDiscFill = Color(red: 0.984, green: 0.954, blue: 0.916).opacity(0.84)
    static let milestoneTint = Color(red: 0.686, green: 0.490, blue: 0.290)
    static let divider = Color.black.opacity(0.070)
    static let clearPlaceholderFill = Color(red: 0.970, green: 0.956, blue: 0.936).opacity(0.34)
    static let clearPlaceholderStroke = Color.black.opacity(0.065)
    static let clearPlaceholderForeground = Color(red: 0.450, green: 0.420, blue: 0.390).opacity(0.40)
}

private struct HistoryAircraftMark: View {
    let skin: AircraftSkin

    var body: some View {
        let variant = displayVariant
        let style = aircraftVariantStyle(variant)

        ZStack {
            if skin == .rocket {
                HistoryRocketTrail()
                    .stroke(HistoryWarmTone.aircraftAccent.opacity(0.88), style: StrokeStyle(lineWidth: 1.45, lineCap: .round, lineJoin: .round))
                    .frame(width: 24, height: 18)
                    .offset(x: -9, y: 7)
            }

            SVGShape(paths: style.paths)
                .fill(HistoryWarmTone.aircraftFill)
                .overlay(
                    SVGShape(paths: style.paths)
                        .stroke(HistoryWarmTone.aircraftStroke.opacity(strokeOpacity), style: StrokeStyle(lineWidth: 1.46, lineCap: .round, lineJoin: .round))
                )
                .frame(width: iconSize, height: iconSize)
                .rotationEffect(.degrees(style.rotation))
        }
        .frame(width: 36, height: 36)
    }

    private var displayVariant: AircraftVariant {
        switch skin {
        case .airplane:
            return .jet
        case .rocket:
            return .apollo
        case .ufo:
            return .saucer
        }
    }

    private var iconSize: CGFloat {
        switch skin {
        case .airplane: 29
        case .rocket: 31
        case .ufo: 28
        }
    }

    private var strokeOpacity: Double {
        switch skin {
        case .rocket: 0.82
        case .airplane: 0.66
        case .ufo: 0.62
        }
    }
}

private struct HistoryRocketTrail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        path.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.midY + rect.height * 0.10))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.52, y: rect.midY - rect.height * 0.16))

        path.move(to: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.midY + rect.height * 0.38))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.70, y: rect.midY + rect.height * 0.08))

        path.move(to: CGPoint(x: rect.minX + rect.width * 0.02, y: rect.midY + rect.height * 0.45))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.midY + rect.height * 0.24))

        return path
    }
}
