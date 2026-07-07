import FlyByCore
import SwiftUI

/// The "Launch" tab: fire a test flight to see the animation. Native controls in
/// the same restrained style as the rest of the panel — no custom cards.
struct ConsoleControlTab: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if center.totalFlights == 0 {
                Button {
                    center.setConsoleTab(.hooks)
                } label: {
                    Label(
                        LocalizationCatalog.text("console.control.onboarding.title", for: center.resolvedLanguage),
                        systemImage: "wand.and.stars"
                    )
                }
                .help(LocalizationCatalog.text("console.control.onboarding.help", for: center.resolvedLanguage))
                .accessibilityHint(LocalizationCatalog.text("console.control.onboarding.help", for: center.resolvedLanguage))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizationCatalog.text("console.control.aircraft.caption", for: center.resolvedLanguage))
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Button {
                        center.launchPreview(.airplane)
                    } label: {
                        Label(LocalizationCatalog.text("console.control.aircraft.plane.title", for: center.resolvedLanguage), systemImage: "paperplane.fill")
                            .frame(maxWidth: .infinity)
                            .lineLimit(1)
                    }
                    .tint(.indigo)
                    .help(LocalizationCatalog.text("console.control.aircraft.plane.help", for: center.resolvedLanguage))
                    .accessibilityLabel(LocalizationCatalog.format("console.control.aircraft.a11yLabel", for: center.resolvedLanguage, LocalizationCatalog.text("console.control.aircraft.plane.title", for: center.resolvedLanguage)))

                    Button {
                        center.launchPreview(.rocket)
                    } label: {
                        Label(LocalizationCatalog.text("console.control.aircraft.rocket.title", for: center.resolvedLanguage), systemImage: "flame.fill")
                            .frame(maxWidth: .infinity)
                            .lineLimit(1)
                    }
                    .tint(.orange)
                    .help(LocalizationCatalog.text("console.control.aircraft.rocket.help", for: center.resolvedLanguage))
                    .accessibilityLabel(LocalizationCatalog.format("console.control.aircraft.a11yLabel", for: center.resolvedLanguage, LocalizationCatalog.text("console.control.aircraft.rocket.title", for: center.resolvedLanguage)))
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }

            Button {
                center.launchFrenzyFromConsole()
            } label: {
                Label(LocalizationCatalog.text("console.control.frenzy.title", for: center.resolvedLanguage), systemImage: "sparkles")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .help(LocalizationCatalog.text("console.control.frenzy.help", for: center.resolvedLanguage))
            .accessibilityHint(LocalizationCatalog.text("console.control.frenzy.a11yHint", for: center.resolvedLanguage))

            AircraftGalleryView(variants: AircraftVariant.variants(for: .airplane) + AircraftVariant.variants(for: .rocket), language: center.resolvedLanguage)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
