import FlyByCore
import AppKit
import SwiftUI

struct FlyBySettingsView: View {
    @ObservedObject var center: FlightCenter
    @Environment(\.openURL) private var openURL

    /// Hides the legacy manual-integration surfaces — the snippet-templates tab and
    /// the localhost port + terminal-bridge (CLI) controls — for the Watch-first V1.
    /// The code stays dormant for the V1.1 full removal (M5); this only gates the UI,
    /// mirroring `showsLegacyConnectSources` / `showsTimerTestFlight`.
    private static let showsLegacyIntegrations = false

    var body: some View {
        TabView {
            Form {
                VStack(alignment: .leading, spacing: 8) {
                    Slider(value: speedBinding, in: 1...100) {
                        Text(LocalizationCatalog.text("settings.appearance.speed.label", for: center.resolvedLanguage))
                    }
                    .help(speedSliderHelp)
                    .accessibilityLabel(LocalizationCatalog.text("settings.appearance.speed.label", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.appearance.speed.hint", for: center.resolvedLanguage))
                    .accessibilityValue(LocalizationCatalog.text(center.presentationSettings.speedLabelKey, for: center.resolvedLanguage))
                    HStack {
                        Text(LocalizationCatalog.text(center.presentationSettings.speedLabelKey, for: center.resolvedLanguage))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(center.presentationSettings.speed))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                Picker(LocalizationCatalog.text("settings.appearance.scale.label", for: center.resolvedLanguage), selection: scaleBinding) {
                    ForEach(FlightScalePreference.allCases, id: \.self) { scale in
                        Text(LocalizationCatalog.text(scale.localizationKey, for: center.resolvedLanguage)).tag(scale)
                    }
                }
                .pickerStyle(.segmented)
                .help(scalePickerHelp)
                .accessibilityLabel(LocalizationCatalog.text("settings.appearance.scale.a11yLabel", for: center.resolvedLanguage))
                .accessibilityHint(LocalizationCatalog.text("settings.appearance.scale.hint", for: center.resolvedLanguage))
                .accessibilityValue(LocalizationCatalog.text(center.presentationSettings.scale.localizationKey, for: center.resolvedLanguage))
                Toggle(LocalizationCatalog.text("settings.appearance.presentation.label", for: center.resolvedLanguage), isOn: presentationModeBinding)
                    .help(presentationModeSettingsHelp)
                    .accessibilityLabel(LocalizationCatalog.text("settings.appearance.presentation.label", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.appearance.presentation.hint", for: center.resolvedLanguage))
                    .accessibilityValue(center.presentationMode ? LocalizationCatalog.text("common.on", for: center.resolvedLanguage) : LocalizationCatalog.text("common.off", for: center.resolvedLanguage))
                Text(LocalizationCatalog.text("settings.appearance.presentation.caption", for: center.resolvedLanguage))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Section(LocalizationCatalog.text("settings.sourceColors.section", for: center.resolvedLanguage)) {
                    ForEach(FlightSource.customizableAccentSources, id: \.self) { source in
                        let hasCustomColor = center.sourceAccentColors[source] != nil
                        HStack {
                            ColorPicker(
                                source.displayName,
                                selection: sourceColorBinding(for: source),
                                supportsOpacity: false
                            )
                            .help(sourceColorHelp(for: source, hasCustomColor: hasCustomColor))
                            .accessibilityLabel(LocalizationCatalog.format("settings.sourceColors.item.a11yLabel", for: center.resolvedLanguage, source.displayName))
                            .accessibilityHint(LocalizationCatalog.format("settings.sourceColors.item.a11yHint", for: center.resolvedLanguage, source.displayName))
                            .accessibilityValue(sourceColorAccessibilityValue(for: source, hasCustomColor: hasCustomColor))
                            Button {
                                center.resetSourceAccentColor(for: source)
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            .buttonStyle(.borderless)
                            .disabled(!hasCustomColor)
                            .help(hasCustomColor ? LocalizationCatalog.format("settings.sourceColors.reset.a11yLabel", for: center.resolvedLanguage, source.displayName) : LocalizationCatalog.format("settings.sourceColors.reset.help.default", for: center.resolvedLanguage, source.displayName))
                            .accessibilityLabel(LocalizationCatalog.format("settings.sourceColors.reset.a11yLabel", for: center.resolvedLanguage, source.displayName))
                            .accessibilityHint(LocalizationCatalog.format("settings.sourceColors.reset.a11yHint", for: center.resolvedLanguage, source.displayName))
                            .accessibilityValue(hasCustomColor ? LocalizationCatalog.text("settings.sourceColors.value.custom", for: center.resolvedLanguage) : LocalizationCatalog.text("settings.sourceColors.value.default", for: center.resolvedLanguage))
                        }
                    }
                    Divider()
                    Button {
                        center.resetAllSourceAccentColors()
                    } label: {
                        Label(LocalizationCatalog.text("settings.sourceColors.resetAll.label", for: center.resolvedLanguage), systemImage: "arrow.counterclockwise.circle")
                    }
                    .disabled(center.sourceAccentColors.isEmpty)
                    .help(center.sourceAccentColors.isEmpty ? LocalizationCatalog.text("settings.sourceColors.resetAll.help.empty", for: center.resolvedLanguage) : LocalizationCatalog.text("settings.sourceColors.resetAll.help.action", for: center.resolvedLanguage))
                    .accessibilityLabel(LocalizationCatalog.text("settings.sourceColors.resetAll.a11yLabel", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.sourceColors.resetAll.a11yHint", for: center.resolvedLanguage))
                    .accessibilityValue(center.sourceAccentColors.isEmpty ? LocalizationCatalog.text("settings.sourceColors.resetAll.value.none", for: center.resolvedLanguage) : LocalizationCatalog.format("settings.sourceColors.resetAll.value.count", for: center.resolvedLanguage, center.sourceAccentColors.count))
                }
            }
            .scrollContentBackground(.hidden)
            .padding(20)
            .tabItem { Label(LocalizationCatalog.text("settings.tab.appearance", for: center.resolvedLanguage), systemImage: "paintpalette") }

            Form {
                Picker(LocalizationCatalog.text("settings.language.label", for: center.resolvedLanguage), selection: $center.language) {
                    Text(LocalizationCatalog.text("settings.language.option.system", for: center.resolvedLanguage)).tag(AppLanguage.system)
                    Text(LocalizationCatalog.text("settings.language.option.chinese", for: center.resolvedLanguage)).tag(AppLanguage.chinese)
                    Text(LocalizationCatalog.text("settings.language.option.english", for: center.resolvedLanguage)).tag(AppLanguage.english)
                }
                .accessibilityLabel(LocalizationCatalog.text("settings.language.label", for: center.resolvedLanguage))
                .accessibilityValue(LocalizationCatalog.text(languageOptionKey, for: center.resolvedLanguage))
                Toggle(LocalizationCatalog.text("settings.engine.launchAtLogin.label", for: center.resolvedLanguage), isOn: launchAtLoginBinding)
                    .help(launchAtLoginHelp)
                    .accessibilityLabel(LocalizationCatalog.text("settings.engine.launchAtLogin.label", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.engine.launchAtLogin.hint", for: center.resolvedLanguage))
                    .accessibilityValue(center.launchAtLoginEnabled ? LocalizationCatalog.text("common.enabled", for: center.resolvedLanguage) : LocalizationCatalog.text("common.disabled", for: center.resolvedLanguage))
                Text(LocalizationCatalog.text(center.launchAtLoginStatusKey, for: center.resolvedLanguage))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle(LocalizationCatalog.text("settings.engine.strictSafety.label", for: center.resolvedLanguage), isOn: $center.strictSystemSafety)
                    .help(strictSafetyHelp)
                    .accessibilityLabel(LocalizationCatalog.text("settings.engine.strictSafety.label", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.engine.strictSafety.hint", for: center.resolvedLanguage))
                    .accessibilityValue(center.strictSystemSafety ? LocalizationCatalog.text("common.enabled", for: center.resolvedLanguage) : LocalizationCatalog.text("common.disabled", for: center.resolvedLanguage))
                Text(LocalizationCatalog.text("settings.engine.caption.strictSafety", for: center.resolvedLanguage))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // Legacy webhook/CLI trigger controls — hidden for the Watch-first V1,
                // kept dormant for the V1.1 full removal (M5). See showsLegacyIntegrations.
                if Self.showsLegacyIntegrations {
                TextField(LocalizationCatalog.text("settings.engine.port.label", for: center.resolvedLanguage), value: portBinding, formatter: Self.portFormatter)
                    .help(portFieldHelp)
                    .accessibilityLabel(LocalizationCatalog.text("settings.engine.port.a11yLabel", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("settings.engine.port.hint", for: center.resolvedLanguage))
                    .accessibilityValue(LocalizationCatalog.format("settings.engine.port.a11yValue", for: center.resolvedLanguage, Int(center.port)))
                Text(center.serverLifecycle.displayText(for: center.resolvedLanguage))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(LocalizationCatalog.text("settings.engine.caption.terminalBridge", for: center.resolvedLanguage))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Button(center.cliBridgeStatus.installCommandButtonTitle(isCopied: center.consoleState.copiedSnippet == .cliInstall, language: center.resolvedLanguage)) {
                    center.copySnippet(
                        CLIInstallCommandFactory.command(appBundlePath: Bundle.main.bundlePath),
                        id: .cliInstall
                    )
                }
                .disabled(!center.cliBridgeStatus.canCopyInstallCommand)
                .help(cliInstallButtonHelp)
                .accessibilityLabel(LocalizationCatalog.text("settings.engine.cli.a11yLabel", for: center.resolvedLanguage))
                .accessibilityHint(LocalizationCatalog.text("settings.engine.cli.hint", for: center.resolvedLanguage))
                .accessibilityValue(center.cliBridgeStatus.displayValue(for: center.resolvedLanguage))
                Text(center.cliBridgeStatus.detail(for: center.resolvedLanguage))
                    .font(.caption)
                    .foregroundStyle(center.cliBridgeStatus.isInstalled ? .green : .secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .padding(20)
            .tabItem { Label(LocalizationCatalog.text("settings.tab.engine", for: center.resolvedLanguage), systemImage: "cpu") }

            // Legacy snippet-templates tab — hidden for the Watch-first V1, kept dormant
            // for the V1.1 full removal (M5). See showsLegacyIntegrations.
            if Self.showsLegacyIntegrations {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SnippetButton(title: "Codex", text: snippets.codexHook, id: .codex, tint: Color(center.sourceAccentColor(for: .codex)), center: center)
                    SnippetButton(title: "Claude Code", text: snippets.claudeCodeHook, id: .claudeCode, tint: Color(center.sourceAccentColor(for: .claudeCode)), center: center)
                    SnippetButton(title: "Cursor", text: snippets.cursorSpell, id: .cursor, tint: Color(center.sourceAccentColor(for: .cursor)), center: center)
                    SnippetButton(title: "Terminal", text: snippets.terminalCommand, id: .terminal, tint: Color(center.sourceAccentColor(for: .cli)), center: center)
                    SnippetButton(title: "VS Code", text: snippets.vscodeTask, id: .vscode, tint: Color(center.sourceAccentColor(for: .vscode)), center: center)
                    SnippetButton(title: "Claude", text: snippets.claudeMarkdown, id: .claude, tint: Color(center.sourceAccentColor(for: .claude)), center: center)
                }
                .padding(20)
            }
            .scrollIndicators(.visible)
            .tabItem { Label(LocalizationCatalog.text("settings.tab.snippets", for: center.resolvedLanguage), systemImage: "wand.and.stars") }
            }

            ScrollView {
                VStack(spacing: 12) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                        .frame(width: 72, height: 72)
                    Text("FlyBy")
                        .font(.title2.weight(.semibold))
                    Text(LocalizationCatalog.format("about.version", for: center.resolvedLanguage, appVersion, appBuild))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(LocalizationCatalog.text("about.tagline", for: center.resolvedLanguage))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Divider().padding(.vertical, 4)

                    Text(LocalizationCatalog.text("about.privacy", for: center.resolvedLanguage))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Button {
                        if let url = URL(string: "mailto:\(Self.supportEmail)") {
                            openURL(url)
                        }
                    } label: {
                        Label(LocalizationCatalog.text("about.support", for: center.resolvedLanguage), systemImage: "envelope")
                    }
                    .help(LocalizationCatalog.text("about.support.help", for: center.resolvedLanguage))
                    .accessibilityLabel(LocalizationCatalog.text("about.support", for: center.resolvedLanguage))
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
            }
            .tabItem { Label(LocalizationCatalog.text("settings.tab.about", for: center.resolvedLanguage), systemImage: "info.circle") }
        }
        .background(settingsGlassBackground)
        .tint(Color.flybyAccent)
        .onAppear {
            center.refreshExternalIntegrationStatuses()
            // The Settings scene can open behind other apps when summoned
            // from the accessory menu bar context; bring it forward.
            NSApp.activate(ignoringOtherApps: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            center.refreshExternalIntegrationStatuses()
        }
    }

    // Matches the menu panel exactly (ConceptPopoverShell): the same opaque warm
    // white→cream fill — not the cool, semi-transparent system frosted material —
    // so Settings reads as the identical surface as the panel.
    private var settingsGlassBackground: some View {
        LinearGradient(
            colors: [
                Color(red: 1.000, green: 0.990, blue: 0.972),
                Color(red: 0.998, green: 0.974, blue: 0.946)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var snippets: ConsoleSnippetTemplates {
        ConsoleSnippetTemplates(port: center.port, language: center.resolvedLanguage)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var appBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    // FlyBy 支持邮箱（所有者提供）
    private static let supportEmail = "sllbailuo@outlook.com"

    private var speedBinding: Binding<Double> {
        Binding {
            center.presentationSettings.speed
        } set: { speed in
            center.setFlightSpeed(speed)
        }
    }

    private var scaleBinding: Binding<FlightScalePreference> {
        Binding {
            center.presentationSettings.scale
        } set: { scale in
            center.setFlightScale(scale)
        }
    }

    private var presentationModeBinding: Binding<Bool> {
        Binding {
            center.presentationMode
        } set: { isOn in
            center.setPresentationMode(isOn)
        }
    }

    private var portBinding: Binding<UInt16> {
        Binding {
            center.port
        } set: { port in
            center.setPort(port)
        }
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding {
            center.launchAtLoginEnabled
        } set: { isEnabled in
            center.setLaunchAtLogin(isEnabled)
        }
    }

    private var languageOptionKey: String {
        switch center.language {
        case .system:
            return "settings.language.option.system"
        case .chinese:
            return "settings.language.option.chinese"
        case .english:
            return "settings.language.option.english"
        }
    }

    private var cliInstallButtonHelp: String {
        center.cliBridgeStatus.canCopyInstallCommand
            ? LocalizationCatalog.text("settings.engine.cli.help.available", for: center.resolvedLanguage)
            : LocalizationCatalog.text("settings.engine.cli.help.missing", for: center.resolvedLanguage)
    }

    private var speedSliderHelp: String {
        LocalizationCatalog.text("settings.appearance.speed.help", for: center.resolvedLanguage)
    }

    private var scalePickerHelp: String {
        LocalizationCatalog.text("settings.appearance.scale.help", for: center.resolvedLanguage)
    }

    private var presentationModeSettingsHelp: String {
        center.presentationMode
            ? LocalizationCatalog.text("settings.appearance.presentation.help.on", for: center.resolvedLanguage)
            : LocalizationCatalog.text("settings.appearance.presentation.help.off", for: center.resolvedLanguage)
    }

    private var launchAtLoginHelp: String {
        LocalizationCatalog.text("settings.engine.launchAtLogin.help", for: center.resolvedLanguage)
    }

    private var portFieldHelp: String {
        LocalizationCatalog.format("settings.engine.port.help", for: center.resolvedLanguage, Int(FlyByPortPolicy.minimumAllowedPort))
    }

    private var strictSafetyHelp: String {
        LocalizationCatalog.text("settings.engine.strictSafety.help", for: center.resolvedLanguage)
    }

    private func sourceColorHelp(for source: FlightSource, hasCustomColor: Bool) -> String {
        LocalizationCatalog.format(
            "settings.sourceColors.item.help",
            for: center.resolvedLanguage,
            source.displayName,
            LocalizationCatalog.text(hasCustomColor ? "common.custom" : "common.default", for: center.resolvedLanguage)
        )
    }

    private func sourceColorAccessibilityValue(for source: FlightSource, hasCustomColor: Bool) -> String {
        LocalizationCatalog.format(
            "settings.sourceColors.item.a11yValue",
            for: center.resolvedLanguage,
            source.displayName,
            LocalizationCatalog.text(hasCustomColor ? "settings.sourceColors.value.custom" : "settings.sourceColors.value.default", for: center.resolvedLanguage)
        )
    }

    private func sourceColorBinding(for source: FlightSource) -> Binding<Color> {
        Binding {
            Color(center.sourceAccentColor(for: source))
        } set: { color in
            guard let visualColor = FlightVisualColor(color: color) else { return }
            center.setSourceAccentColor(visualColor, for: source)
        }
    }

    private static let portFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.allowsFloats = false
        formatter.minimum = NSNumber(value: FlyByPortPolicy.minimumAllowedPort)
        formatter.maximum = NSNumber(value: FlyByPortPolicy.maximumAllowedPort)
        return formatter
    }()
}

private struct SnippetButton: View {
    let title: String
    let text: String
    let id: ConsoleCopiedSnippet
    let tint: Color
    let center: FlightCenter

    private var isCopied: Bool {
        center.consoleState.copiedSnippet == id
    }

    var body: some View {
        Button {
            center.copySnippet(text, id: id)
        } label: {
            HStack {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                    .overlay {
                        Circle().stroke(tint.opacity(0.28), lineWidth: 5)
                    }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(text)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer()
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .foregroundStyle(isCopied ? .green : tint)
            }
        }
        .help(isCopied ? LocalizationCatalog.text("snippet.copied", for: center.resolvedLanguage) : LocalizationCatalog.text("snippet.copy", for: center.resolvedLanguage))
        .accessibilityLabel(isCopied ? LocalizationCatalog.text("snippet.copied", for: center.resolvedLanguage) : LocalizationCatalog.text("snippet.copy", for: center.resolvedLanguage))
        .accessibilityHint(LocalizationCatalog.format("snippet.copy.a11yHint", for: center.resolvedLanguage, title))
    }
}
