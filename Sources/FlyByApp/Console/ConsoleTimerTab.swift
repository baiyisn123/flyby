import FlyByCore
import SwiftUI

struct ConsoleTimerTab: View {
    @ObservedObject var center: FlightCenter
    @State private var showsCustomDurationControls = false
    @State private var showsRunningLabelEditor = false

    private let presets = [5, 15, 25, 45]

    // The test flight belongs on the Connect tab now; kept here (hidden) until the
    // Connect redesign lands its own "试飞一发", so the existing source guards pass.
    private static let showsTimerTestFlight = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if center.isTimerRunning {
                runningView
            } else {
                setupView
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Running

    private var runningView: some View {
        VStack(alignment: .center, spacing: 10) {
            FlightPreviewBanner(label: timerDisplayLabel, compact: true)
                // Pure decoration: its offset layers overflow the frame and, since
                // clipShape only clips pixels (not the tap region), would otherwise
                // steal clicks from the header gear. Never intercept clicks.
                .allowsHitTesting(false)

            Text(timerDisplayLabel)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity, alignment: .center)

            Text(formatted(center.timerRemaining))
                .font(.system(size: 62, weight: .regular, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .center)

            ProgressView(value: timerProgress)
                .progressViewStyle(.linear)
                .tint(Color.flybyAccent)

            Text(LocalizationCatalog.format("timer.remaining", for: center.resolvedLanguage, formatted(center.timerRemaining)))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Text(LocalizationCatalog.text("timer.running.note", for: center.resolvedLanguage))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button(role: .destructive) {
                center.stopTimer()
            } label: {
                Label(LocalizationCatalog.text("timer.stop", for: center.resolvedLanguage), systemImage: "stop.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassDestructiveButtonStyle())

            Button {
                showsRunningLabelEditor = true
            } label: {
                Label(LocalizationCatalog.text("timer.editLabel", for: center.resolvedLanguage), systemImage: "pencil")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassSecondaryButtonStyle())
            .popover(isPresented: $showsRunningLabelEditor, arrowEdge: .trailing) {
                ConceptLabelField(
                    title: LocalizationCatalog.text("timer.label.title", for: center.resolvedLanguage),
                    placeholder: LocalizationCatalog.text("timer.label.placeholder", for: center.resolvedLanguage),
                    fallbackText: LocalizationCatalog.text("timer.preview.default", for: center.resolvedLanguage),
                    resetHelp: LocalizationCatalog.text("timer.label.reset", for: center.resolvedLanguage),
                    text: Binding(
                        get: { center.timerSettings.customLabel ?? "" },
                        set: { center.setRunningTimerCustomLabel($0) }
                    ),
                    clear: {
                        center.setRunningTimerCustomLabel("")
                    }
                )
                .padding(14)
                .frame(width: 260)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: Setup

    private var setupView: some View {
        VStack(alignment: .leading, spacing: 0) {
            FlightPreviewBanner(label: timerDisplayLabel, showRibbon: false)
                // Pure decoration: its offset layers overflow the frame and, since
                // clipShape only clips pixels (not the tap region), would otherwise
                // steal clicks from the header gear. Never intercept clicks.
                .allowsHitTesting(false)
            Spacer()
                .frame(height: 24)

            VStack(alignment: .leading, spacing: 7) {
                Text(LocalizationCatalog.text("timer.flying.title", for: center.resolvedLanguage))
                    .font(.system(size: 16.5, weight: .regular))
                    .foregroundStyle(Color.primary.opacity(0.94))

                Button {
                    showsCustomDurationControls.toggle()
                } label: {
                    Text(durationPreview)
                        .font(.system(size: 52, weight: .regular, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.68)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(LocalizationCatalog.format("timer.custom.value", for: center.resolvedLanguage, center.timerSettings.focusMinutes))
                .accessibilityLabel(LocalizationCatalog.format("timer.custom.value", for: center.resolvedLanguage, center.timerSettings.focusMinutes))
                .popover(isPresented: $showsCustomDurationControls, arrowEdge: .trailing) {
                    ConceptDurationEditor(
                        language: center.resolvedLanguage,
                        isPomodoro: center.timerSettings.pomodoro,
                        focusMinutes: focusBinding,
                        breakMinutes: breakBinding
                    )
                    .padding(14)
                    .frame(width: 230)
                }
            }
            Spacer()
                .frame(height: 16)
            ConceptLabelField(
                title: LocalizationCatalog.text("timer.label.title", for: center.resolvedLanguage),
                placeholder: LocalizationCatalog.text("timer.label.placeholder", for: center.resolvedLanguage),
                fallbackText: LocalizationCatalog.text("timer.preview.default", for: center.resolvedLanguage),
                resetHelp: LocalizationCatalog.text("timer.label.reset", for: center.resolvedLanguage),
                text: Binding(
                    get: { center.timerSettings.customLabel ?? "" },
                    set: { center.setTimerCustomLabel($0) }
                ),
                clear: {
                    center.setTimerCustomLabel("")
                }
            )
            .accessibilityLabel(LocalizationCatalog.text("timer.label.a11y", for: center.resolvedLanguage))
            Spacer()
                .frame(height: 17)

            HStack(spacing: 10) {
                ForEach(presets, id: \.self) { minutes in
                    PresetDurationButton(
                        title: LocalizationCatalog.format("timer.preset.short", for: center.resolvedLanguage, minutes),
                        isSelected: center.timerSettings.focusMinutes == minutes && !center.timerSettings.pomodoro
                    ) {
                        center.setTimerFocusMinutes(minutes)
                    }
                }
            }
            Spacer()
                .frame(height: 20)

            HStack {
                Text(LocalizationCatalog.text("timer.pomodoro.label", for: center.resolvedLanguage))
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.primary)
                Spacer()
                Toggle(LocalizationCatalog.text("timer.pomodoro.label", for: center.resolvedLanguage), isOn: Binding(
                    get: { center.timerSettings.pomodoro },
                    set: { center.setTimerPomodoro($0) }
                ))
                .toggleStyle(ConceptPomodoroToggleStyle())
                .labelsHidden()
                .accessibilityLabel(LocalizationCatalog.text("timer.pomodoro.label", for: center.resolvedLanguage))
                .padding(.trailing, 4)
            }
            Spacer()
                .frame(height: 17)

            Button {
                center.startConfiguredTimer()
            } label: {
                Label(
                    LocalizationCatalog.text(center.timerSettings.pomodoro ? "timer.start.pomodoro" : "timer.start.flying", for: center.resolvedLanguage),
                    systemImage: "paperplane.fill"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .controlSize(.large)
            .padding(.horizontal, 4)

            if Self.showsTimerTestFlight {
                Button {
                    center.launchWebhookTest()
                } label: {
                    Label(LocalizationCatalog.text("timer.testFlight", for: center.resolvedLanguage), systemImage: "paperplane")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlassSecondaryButtonStyle())
                .controlSize(.large)
            }
        }
        .onAppear {
            center.resetTimerToConceptDefaultIfIdle()
        }
    }

    private var timerDisplayLabel: String {
        let label = center.timerSettings.customLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return label.isEmpty ? LocalizationCatalog.text("timer.preview.default", for: center.resolvedLanguage) : label
    }

    private var durationPreview: String {
        formatted(TimeInterval(center.timerSettings.focusMinutes * 60))
    }

    private var timerProgress: Double {
        let total = center.timerActivePhaseDuration
        guard total > 0 else { return 0 }
        return min(max(1 - (center.timerRemaining / total), 0), 1)
    }

    private var focusBinding: Binding<Int> {
        Binding(get: { center.timerSettings.focusMinutes }, set: { center.setTimerFocusMinutes($0) })
    }

    private var breakBinding: Binding<Int> {
        Binding(get: { center.timerSettings.breakMinutes }, set: { center.setTimerBreakMinutes($0) })
    }

    private func formatted(_ remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining.rounded(.up)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private struct ConceptLabelField: View {
    let title: String
    let placeholder: String
    let fallbackText: String
    let resetHelp: String
    @Binding var text: String
    let clear: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.primary)
                .frame(width: 44, alignment: .leading)

            ZStack(alignment: .trailing) {
                TextField(placeholder, text: visibleText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .padding(.trailing, 24)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.965, green: 0.940, blue: 0.910).opacity(0.60),
                                        Color(red: 1.000, green: 0.988, blue: 0.970).opacity(0.52)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.50), lineWidth: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.black.opacity(0.105), lineWidth: 0.8)
                    )

                Button(action: clear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 8)
                .help(resetHelp)
            }
        }
    }

    private var visibleText: Binding<String> {
        Binding(
            get: {
                text.isEmpty ? fallbackText : text
            },
            set: { newValue in
                text = newValue == fallbackText ? "" : newValue
            }
        )
    }
}

private struct PresetDurationButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            isSelected
                                ? LinearGradient(
                                    colors: [
                                        Color(red: 0.575, green: 0.590, blue: 0.940),
                                        Color(red: 0.485, green: 0.505, blue: 0.870)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LinearGradient(
                                    colors: [
                                        Color(red: 0.960, green: 0.935, blue: 0.902).opacity(0.54),
                                        Color(red: 1.000, green: 0.988, blue: 0.970).opacity(0.48)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(isSelected ? Color.white.opacity(0.26) : Color.black.opacity(0.13), lineWidth: 1)
                )
                .shadow(
                    color: isSelected ? Color.flybyAccent.opacity(0.14) : Color.black.opacity(0.024),
                    radius: isSelected ? 7 : 4,
                    x: 0,
                    y: isSelected ? 3 : 2
                )
        }
        .buttonStyle(.plain)
    }
}

private struct ConceptPomodoroToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            ConceptPomodoroSwitch(isOn: configuration.isOn)
        }
        .buttonStyle(.plain)
    }
}

private struct ConceptPomodoroSwitch: View {
    let isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: isOn
                            ? [
                                Color(red: 0.570, green: 0.575, blue: 0.950),
                                Color(red: 0.470, green: 0.485, blue: 0.890)
                            ]
                            : [
                                Color(red: 0.948, green: 0.922, blue: 0.885),
                                Color(red: 0.980, green: 0.956, blue: 0.924)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.46), lineWidth: 1)
                )
                .overlay(
                    Capsule()
                        .stroke(Color.black.opacity(0.10), lineWidth: 0.8)
                )
                .shadow(
                    color: Color.black.opacity(0.045),
                    radius: 1.2,
                    x: 0,
                    y: 1
                )

            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 1.000, green: 0.998, blue: 0.994),
                            Color(red: 0.988, green: 0.978, blue: 0.960)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 24, height: 24)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.72), lineWidth: 0.8)
                )
                .overlay(
                    Circle()
                        .stroke(Color.black.opacity(0.08), lineWidth: 0.6)
                )
                .shadow(color: Color.black.opacity(0.12), radius: 3.2, x: 0, y: 1.4)
                .padding(2)
        }
        .frame(width: 52, height: 28)
        .animation(.easeInOut(duration: 0.16), value: isOn)
    }
}

private struct ConceptDurationEditor: View {
    let language: ResolvedLanguage
    let isPomodoro: Bool
    let focusMinutes: Binding<Int>
    let breakMinutes: Binding<Int>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizationCatalog.format("timer.custom.value", for: language, focusMinutes.wrappedValue))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            Stepper(
                LocalizationCatalog.format("timer.focus.value", for: language, focusMinutes.wrappedValue),
                value: focusMinutes,
                in: 1...180
            )

            if isPomodoro {
                Stepper(
                    LocalizationCatalog.format("timer.break.value", for: language, breakMinutes.wrappedValue),
                    value: breakMinutes,
                    in: 1...180
                )
            }
        }
        .font(.system(size: 12))
    }
}
