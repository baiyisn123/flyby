import FlyByCore
import SwiftUI

struct ConsoleHooksTab: View {
    @ObservedObject var center: FlightCenter
    @State private var showsWebhookDetails = false

    // Legacy webhook / CLI / Shortcuts connect rows are retired in favor of Watch
    // mode (O1). Hidden from the UI now so the Connect tab shows only Watch; the
    // code, guards, and catalog keys are removed together in M5 (ADR-003), after
    // Watch is verified on device — keeping the old path available until then.
    private static let showsLegacyConnectSources = false

    private var snippets: ConsoleSnippetTemplates {
        ConsoleSnippetTemplates(port: center.port, language: center.resolvedLanguage)
    }

    var body: some View {
        VStack(spacing: 0) {
            WatchConnectSection(center: center)

            Button {
                center.launchWatchTestFlight()
            } label: {
                Label(LocalizationCatalog.text("watch.testFlight", for: center.resolvedLanguage), systemImage: "paperplane")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(GlassSecondaryButtonStyle())
            .frame(width: 114)
            .padding(.top, 26)
            .help(LocalizationCatalog.text("console.hooks.webhookTest.help", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("watch.testFlight", for: center.resolvedLanguage))

            if Self.showsLegacyConnectSources {
                Text(LocalizationCatalog.text("console.connect.subtitle", for: center.resolvedLanguage))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                ConnectSourceList(
                    center: center,
                    snippets: snippets,
                    showsWebhookDetails: $showsWebhookDetails
                )

                Divider()
                    .overlay(Color.primary.opacity(0.08))

                Button {
                    center.launchWebhookTest()
                } label: {
                    Label(LocalizationCatalog.text("timer.testFlight", for: center.resolvedLanguage), systemImage: "paperplane")
                        .font(.system(size: 13, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlassSecondaryButtonStyle())
                .help(webhookTestHelp)
                .accessibilityLabel(LocalizationCatalog.text("timer.testFlight", for: center.resolvedLanguage))
                .accessibilityHint(LocalizationCatalog.text("console.hooks.webhookTest.a11yHint", for: center.resolvedLanguage))
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 44)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var webhookTestHelp: String {
        LocalizationCatalog.text("console.hooks.webhookTest.help", for: center.resolvedLanguage)
    }
}

private struct ConnectSourceList: View {
    @ObservedObject var center: FlightCenter
    let snippets: ConsoleSnippetTemplates
    @Binding var showsWebhookDetails: Bool

    var body: some View {
        GlassGroupedSurface {
            VStack(spacing: 0) {
                ConnectSourceRow(
                    icon: .claudeCode,
                    title: LocalizationCatalog.text("console.connect.source.claudeCode.title", for: center.resolvedLanguage),
                    detail: localServerDetail,
                    statusTone: center.serverLifecycle.isListening ? .green : .secondary,
                    actionTitle: copyTitle(for: .claudeCode),
                    actionSystemImage: center.consoleState.copiedSnippet == .claudeCode ? "checkmark.circle.fill" : "doc.on.doc",
                    isCopied: center.consoleState.copiedSnippet == .claudeCode,
                    language: center.resolvedLanguage
                ) {
                    center.copySnippet(snippets.claudeCodeHook, id: .claudeCode)
                }

                ConnectSourceDivider()

                ConnectSourceRow(
                    icon: .terminal,
                    title: LocalizationCatalog.text("console.connect.source.cli.title", for: center.resolvedLanguage),
                    detail: cliDetail,
                    statusTone: cliBridgeStatusSummary.isActive ? .green : .secondary,
                    actionTitle: copyTitle(for: .terminal),
                    actionSystemImage: center.consoleState.copiedSnippet == .terminal ? "checkmark.circle.fill" : "doc.on.doc",
                    isCopied: center.consoleState.copiedSnippet == .terminal,
                    language: center.resolvedLanguage
                ) {
                    center.copySnippet(snippets.terminalCommand, id: .terminal)
                }

                ConnectSourceDivider()

                ConnectSourceRow(
                    icon: .webhook,
                    title: LocalizationCatalog.text("console.connect.source.webhook.title", for: center.resolvedLanguage),
                    detail: LocalizationCatalog.format("console.connect.source.webhook.detail", for: center.resolvedLanguage, String(center.port)),
                    statusTone: nil,
                    actionTitle: nil,
                    actionSystemImage: "chevron.right",
                    isCopied: false,
                    language: center.resolvedLanguage
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showsWebhookDetails.toggle()
                    }
                }

                if showsWebhookDetails {
                    ConnectSnippetDetailPanel(center: center, snippets: snippets)
                        .padding(.top, 10)
                }

                ConnectSourceDivider()

                ConnectSourceRow(
                    icon: .shortcuts,
                    title: LocalizationCatalog.text("console.connect.source.shortcuts.title", for: center.resolvedLanguage),
                    detail: LocalizationCatalog.text("console.connect.source.shortcuts.status", for: center.resolvedLanguage),
                    statusTone: nil,
                    actionTitle: nil,
                    actionSystemImage: "lock",
                    isCopied: false,
                    isDisabled: true,
                    language: center.resolvedLanguage,
                    action: nil
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var cliBridgeStatusSummary: (value: String, isActive: Bool) {
        (
            value: center.cliBridgeStatus.displayValue(for: center.resolvedLanguage),
            isActive: center.cliBridgeStatus.isInstalled
        )
    }

    private var cliDetail: String {
        cliBridgeStatusSummary.isActive
            ? LocalizationCatalog.text("console.connect.source.cli.installed", for: center.resolvedLanguage)
            : cliBridgeStatusSummary.value
    }

    private var localServerDetail: String {
        center.serverLifecycle.isListening
            ? LocalizationCatalog.text("console.connect.source.claudeCode.status", for: center.resolvedLanguage)
            : center.serverLifecycle.displayText(for: center.resolvedLanguage)
    }

    private func copyTitle(for snippet: ConsoleCopiedSnippet) -> String {
        center.consoleState.copiedSnippet == snippet
            ? LocalizationCatalog.text("console.connect.action.copied", for: center.resolvedLanguage)
            : LocalizationCatalog.text("console.connect.action.copy", for: center.resolvedLanguage)
    }
}

private struct ConnectSourceDivider: View {
    var body: some View {
        Divider()
            .padding(.leading, 70)
            .overlay(Color.primary.opacity(0.08))
    }
}

private enum ConnectIconKind {
    case claudeCode
    case terminal
    case webhook
    case shortcuts
}

private struct ConnectIconTile: View {
    let icon: ConnectIconKind
    let isDisabled: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(background)

            Image(systemName: symbol)
                .font(.system(size: icon == .claudeCode ? 28 : 25, weight: .semibold))
                .foregroundStyle(glyphColor)
        }
        .frame(width: 52, height: 52)
        .opacity(isDisabled ? 0.62 : 1)
    }

    private var symbol: String {
        switch icon {
        case .claudeCode:
            return "asterisk"
        case .terminal:
            return "terminal"
        case .webhook:
            return "point.3.connected.trianglepath.dotted"
        case .shortcuts:
            return "square.stack.3d.up"
        }
    }

    // The terminal tile stays dark (a terminal reads as black), but its glyph
    // carries the CLI green so the card ties to the same green used by the log
    // accent and the Settings "Source Colors" swatch. Other tiles use white.
    private var glyphColor: Color {
        icon == .terminal ? Color(FlightVisualColor.cliGreen) : .white
    }

    // Connect tiles derive their gradient from the shared brand colors in
    // `FlightVisualColor`, so each source reads one color across the Connect
    // card, the log accent, and the Settings swatch. Terminal/Shortcuts have no
    // brand hue, so they keep an intentional dark / neutral tile.
    private var background: LinearGradient {
        switch icon {
        case .claudeCode:
            return Self.brandGradient(.claudeCodeCoral)
        case .terminal:
            return LinearGradient(colors: [Color.black.opacity(0.92), Color.black.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .webhook:
            return Self.brandGradient(.webhookViolet)
        case .shortcuts:
            return LinearGradient(colors: [Color.gray.opacity(0.58), Color.gray.opacity(0.38)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private static func brandGradient(_ color: FlightVisualColor) -> LinearGradient {
        LinearGradient(
            colors: [
                Color(color),
                Color(red: color.red * 0.80, green: color.green * 0.80, blue: color.blue * 0.80)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct ConnectSourceRow: View {
    let icon: ConnectIconKind
    let title: String
    let detail: String
    let statusTone: Color?
    let actionTitle: String?
    let actionSystemImage: String
    let isCopied: Bool
    var isDisabled = false
    let language: ResolvedLanguage
    var action: (() -> Void)?

    var body: some View {
        if actionTitle == nil, let action, !isDisabled {
            Button(action: action) {
                rowContent
            }
            .buttonStyle(.plain)
        } else {
            rowContent
        }
    }

    @ViewBuilder
    private var rowContent: some View {
        HStack(spacing: 16) {
            ConnectIconTile(icon: icon, isDisabled: isDisabled)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isDisabled ? .secondary : .primary)

                HStack(spacing: 8) {
                    if let statusTone {
                        Circle()
                            .fill(statusTone)
                            .frame(width: 8, height: 8)
                    }

                    Text(detail)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if let actionTitle {
                ConnectSourceActionButton(
                    title: actionTitle,
                    sourceTitle: title,
                    isCopied: isCopied,
                    language: language,
                    action: action ?? {}
                )
            } else {
                Group {
                    if actionSystemImage == "lock" {
                        Image(systemName: "lock")
                    } else if actionSystemImage == "chevron.right" {
                        Image(systemName: "chevron.right")
                    } else {
                        Image(systemName: actionSystemImage)
                    }
                }
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
            }
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .opacity(isDisabled ? 0.72 : 1)
        .help(helpText)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
    }

    private var helpText: String {
        if isDisabled {
            return LocalizationCatalog.format("console.connect.row.locked.help", for: language, title)
        }
        if actionTitle != nil {
            return LocalizationCatalog.format("console.connect.row.copy.help", for: language, title)
        }
        return LocalizationCatalog.format("console.connect.row.open.help", for: language, title)
    }

    private var accessibilityLabel: String {
        if isDisabled {
            return LocalizationCatalog.format("console.connect.row.a11y.locked", for: language, title, detail)
        }
        if actionTitle != nil {
            return LocalizationCatalog.format("console.connect.row.a11y.copy", for: language, title, detail)
        }
        return LocalizationCatalog.format("console.connect.row.a11y.open", for: language, title, detail)
    }

    private var accessibilityValue: String {
        isCopied ? LocalizationCatalog.text("console.connect.action.copied", for: language) : detail
    }
}

private struct ConnectSourceActionButton: View {
    let title: String
    let sourceTitle: String
    let isCopied: Bool
    let language: ResolvedLanguage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundStyle(isCopied ? Color.green : Color.primary.opacity(0.68))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(0.34))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(accessibilityTitle)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityHint(LocalizationCatalog.format("console.connect.row.copy.help", for: language, sourceTitle))
    }

    private var accessibilityTitle: String {
        "\(title) \(sourceTitle)"
    }
}

private struct ConnectSnippetDetailPanel: View {
    @ObservedObject var center: FlightCenter
    let snippets: ConsoleSnippetTemplates

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizationCatalog.text("console.connect.detail.title", for: center.resolvedLanguage))
                    .font(.system(size: 12, weight: .semibold))
                Text(LocalizationCatalog.text("console.connect.detail.subtitle", for: center.resolvedLanguage))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .truncationMode(.tail)
            }

            HStack(spacing: 8) {
                ConnectSnippetMiniButton(title: "Codex", isCopied: center.consoleState.copiedSnippet == .codex, language: center.resolvedLanguage) {
                    center.copySnippet(snippets.codexHook, id: .codex)
                }
                ConnectSnippetMiniButton(title: "Cursor", isCopied: center.consoleState.copiedSnippet == .cursor, language: center.resolvedLanguage) {
                    center.copySnippet(snippets.cursorSpell, id: .cursor)
                }
                ConnectSnippetMiniButton(title: "VS Code", isCopied: center.consoleState.copiedSnippet == .vscode, language: center.resolvedLanguage) {
                    center.copySnippet(snippets.vscodeTask, id: .vscode)
                }
                ConnectSnippetMiniButton(title: "Claude", isCopied: center.consoleState.copiedSnippet == .claude, language: center.resolvedLanguage) {
                    center.copySnippet(snippets.claudeMarkdown, id: .claude)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }
}

private struct ConnectSnippetMiniButton: View {
    let title: String
    let isCopied: Bool
    let language: ResolvedLanguage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .lineLimit(1)
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(isCopied ? Color.green : Color.flybyAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.white.opacity(0.34))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(Color.primary.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(accessibilityTitle)
        .accessibilityLabel(accessibilityTitle)
    }

    private var accessibilityTitle: String {
        isCopied
            ? "\(LocalizationCatalog.text("console.connect.action.copied", for: language)) \(title)"
            : "\(LocalizationCatalog.text("console.connect.action.copy", for: language)) \(title)"
    }
}

// MARK: - Watch Mode (AI Connect)

/// Connect surface for Watch mode (zero-config auto-fly): a "watch sessions"
/// heading + subtitle, then one independent rounded card per source (brand
/// icon tile + live status + connect/disconnect), matching 概念图/接入.png.
/// Replaces the legacy webhook/CLI source list (hidden behind
/// `showsLegacyConnectSources` until M5).
private struct WatchConnectSection: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Label {
                    Text(LocalizationCatalog.text("watch.connect.title", for: center.resolvedLanguage))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "link")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Text(LocalizationCatalog.text("watch.connect.subtitle", for: center.resolvedLanguage))
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            WatchSourceCard(center: center, source: .codex, title: "Codex")
                .padding(.top, 22)
            WatchSourceCard(center: center, source: .claudeCode, title: "Claude Code")
                .padding(.top, 18)
        }
    }
}

/// One independent rounded card for a watch source (Codex / Claude Code).
private struct WatchSourceCard: View {
    @ObservedObject var center: FlightCenter
    let source: FlightSource
    let title: String

    private var connected: Bool { center.isWatchConnected(source) }

    var body: some View {
        GlassGroupedSurface(cornerRadius: 18) {
            HStack(spacing: 18) {
                WatchSourceIconTile(source: source)

                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 19.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .layoutPriority(2)

                    HStack(spacing: 7) {
                        Circle()
                            .fill(connected ? Color.green : Color(red: 0.68, green: 0.71, blue: 0.72).opacity(0.66))
                            .frame(width: 9, height: 9)
                        Text(LocalizationCatalog.text(connected ? "watch.connect.status.connected" : "watch.connect.status.disconnected", for: center.resolvedLanguage))
                            .font(.system(size: 14.5, weight: .regular))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .layoutPriority(2)

                Spacer(minLength: 6)

                Button {
                    if connected {
                        center.disconnectWatch(source)
                    } else {
                        center.connectWatch(source)
                    }
                } label: {
                    Text(LocalizationCatalog.text(connected ? "watch.connect.action.disconnect" : "watch.connect.action.connect", for: center.resolvedLanguage))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .buttonStyle(WatchConnectActionButtonStyle())
                // Fixed width so both cards' buttons match while leaving room
                // for the source names at the concept panel width.
                .frame(width: 72)
            }
            .padding(.leading, 14)
            .padding(.trailing, 24)
            .padding(.vertical, 15)
        }
    }
}

private struct WatchConnectActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14.5, weight: .medium))
            .foregroundStyle(Color.primary.opacity(0.80))
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 1.000, green: 0.996, blue: 0.988).opacity(configuration.isPressed ? 0.48 : 0.66),
                                Color(red: 0.990, green: 0.978, blue: 0.958).opacity(configuration.isPressed ? 0.36 : 0.54)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color.black.opacity(configuration.isPressed ? 0.016 : 0.026), radius: 5, x: 0, y: 2)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.white.opacity(0.62), lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.black.opacity(configuration.isPressed ? 0.12 : 0.085), lineWidth: 0.8)
            )
    }
}

/// Brand icon tile: a soft accent-tinted rounded square holding a vector glyph
/// drawn to match 概念图/接入.png — a Codex audio waveform and a Claude Code
/// radial burst. The accent comes from the source's `visualProfile` (the same
/// single source-of-truth used by log accents and Settings swatches).
private struct WatchSourceIconTile: View {
    let source: FlightSource

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(iconFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(iconStroke, lineWidth: 1)
                )

            switch source {
            case .codex:
                CodexWaveformGlyph(color: glyphColor)
                    .frame(width: 34, height: 29)
            case .claudeCode:
                ClaudeBurstGlyph(color: glyphColor)
                    .frame(width: 34, height: 34)
            default:
                Image(systemName: "app.dashed").foregroundStyle(glyphColor)
            }
        }
        .frame(width: 66, height: 66)
    }

    private var glyphColor: Color {
        switch source {
        case .codex:
            return Color(red: 0.38, green: 0.51, blue: 0.68)
        case .claudeCode:
            return Color(red: 0.74, green: 0.48, blue: 0.32)
        default:
            return Color(source.visualProfile.accentColor ?? .codexBlue)
        }
    }

    private var iconFill: LinearGradient {
        switch source {
        case .codex:
            return LinearGradient(
                colors: [
                    Color(red: 0.91, green: 0.95, blue: 1.00).opacity(0.86),
                    Color(red: 0.84, green: 0.91, blue: 0.99).opacity(0.66)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .claudeCode:
            return LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.94, blue: 0.88).opacity(0.84),
                    Color(red: 0.98, green: 0.88, blue: 0.78).opacity(0.56)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        default:
            return LinearGradient(
                colors: [
                    Color(source.visualProfile.accentColor ?? .codexBlue).opacity(0.18),
                    Color(source.visualProfile.accentColor ?? .codexBlue).opacity(0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var iconStroke: Color {
        switch source {
        case .codex:
            return Color(red: 0.38, green: 0.51, blue: 0.68).opacity(0.18)
        case .claudeCode:
            return Color(red: 0.74, green: 0.48, blue: 0.32).opacity(0.18)
        default:
            return Color.primary.opacity(0.06)
        }
    }
}

/// Codex audio waveform: rounded vertical bars of varying height (tallest in
/// the middle), echoing the session-activity glyph in the mockup.
private struct CodexWaveformGlyph: View {
    let color: Color
    private let heights: [CGFloat] = [0.42, 0.66, 0.50, 0.92, 1.0, 0.92, 0.50, 0.66, 0.42]

    var body: some View {
        GeometryReader { geo in
            let barWidth = geo.size.width / CGFloat(heights.count * 2 - 1)
            HStack(alignment: .center, spacing: barWidth) {
                ForEach(heights.indices, id: \.self) { i in
                    Capsule()
                        .fill(color)
                        .frame(width: barWidth, height: geo.size.height * heights[i])
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Claude Code radial burst: a center dot with eight rays, each tipped with a
/// small dot — the sparkle motif from the mockup.
private struct ClaudeBurstGlyph: View {
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(0..<8) { i in
                    Capsule()
                        .fill(color)
                        .frame(width: s * 0.07, height: s * 0.30)
                        .offset(y: -s * 0.30)
                        .rotationEffect(.degrees(Double(i) * 45))
                    Circle()
                        .fill(color)
                        .frame(width: s * 0.11, height: s * 0.11)
                        .offset(y: -s * 0.45)
                        .rotationEffect(.degrees(Double(i) * 45))
                }
                Circle()
                    .fill(color)
                    .frame(width: s * 0.18, height: s * 0.18)
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
