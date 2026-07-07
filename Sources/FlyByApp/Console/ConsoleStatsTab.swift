import FlyByCore
import SwiftUI

struct ConsoleStatsTab: View {
    @ObservedObject var center: FlightCenter

    private var achievements: ConsoleAchievements {
        ConsoleAchievements(totalFlights: center.totalFlights, streak: center.streak)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                StatCard(title: LocalizationCatalog.text("console.stats.total.title", for: center.resolvedLanguage), value: "\(center.totalFlights)", tint: .primary, language: center.resolvedLanguage)
                StatCard(title: LocalizationCatalog.text("console.stats.streak.title", for: center.resolvedLanguage), value: "\(center.streak)", tint: .orange, language: center.resolvedLanguage)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label(LocalizationCatalog.text("console.stats.achievements.section", for: center.resolvedLanguage), systemImage: "trophy.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                AchievementRow(
                    icon: achievements.firstTakeoffUnlocked ? "🏆" : "🔒",
                    title: LocalizationCatalog.text("console.stats.achievement.firstTakeoff.title", for: center.resolvedLanguage),
                    subtitle: LocalizationCatalog.text("console.stats.achievement.firstTakeoff.subtitle", for: center.resolvedLanguage),
                    unlocked: achievements.firstTakeoffUnlocked,
                    tint: .indigo,
                    language: center.resolvedLanguage
                )

                AchievementRow(
                    icon: achievements.dopamineArchitectUnlocked ? "⚡" : "🔒",
                    title: LocalizationCatalog.text("console.stats.achievement.architect.title", for: center.resolvedLanguage),
                    subtitle: LocalizationCatalog.format("console.stats.achievement.architect.subtitle", for: center.resolvedLanguage, min(center.totalFlights, 10)),
                    unlocked: achievements.dopamineArchitectUnlocked,
                    tint: .yellow,
                    language: center.resolvedLanguage
                )

                AchievementRow(
                    icon: achievements.commanderUnlocked ? "☄️" : "🔒",
                    title: LocalizationCatalog.text("console.stats.achievement.commander.title", for: center.resolvedLanguage),
                    subtitle: LocalizationCatalog.format("console.stats.achievement.commander.subtitle", for: center.resolvedLanguage, min(center.streak, 5)),
                    unlocked: achievements.commanderUnlocked,
                    tint: .red,
                    language: center.resolvedLanguage
                )
            }

            Text(LocalizationCatalog.text("console.stats.footer", for: center.resolvedLanguage))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let tint: Color
    let language: ResolvedLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
        .help(LocalizationCatalog.format("console.stats.card.help", for: language, title, value))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

private struct AchievementRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let unlocked: Bool
    let tint: Color
    let language: ResolvedLanguage

    var body: some View {
        HStack(spacing: 10) {
            Text(icon)
                .font(.system(size: 14))
                .frame(width: 28, height: 28)
                .background(unlocked ? AnyShapeStyle(tint.opacity(0.22)) : AnyShapeStyle(.quaternary), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(11)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
        .help(accessibilitySummary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(unlockStateText)
        .accessibilityHint(subtitle)
    }

    private var unlockStateText: String {
        unlocked
            ? LocalizationCatalog.text("console.stats.achievement.unlocked", for: language)
            : LocalizationCatalog.text("console.stats.achievement.locked", for: language)
    }

    private var accessibilitySummary: String {
        LocalizationCatalog.format("console.stats.achievement.summary", for: language, title, unlockStateText, subtitle)
    }
}
