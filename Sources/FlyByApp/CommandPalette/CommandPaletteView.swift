import FlyByCore
import SwiftUI

struct CommandPaletteView: View {
    @ObservedObject var center: FlightCenter
    @FocusState private var isSearchFocused: Bool

    private var commands: [CommandPaletteCommand] {
        center.commandPaletteState.filteredCommands
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField(LocalizationCatalog.text("palette.search.placeholder", for: center.resolvedLanguage), text: queryBinding)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($isSearchFocused)
                    .onSubmit {
                        performFirstCommand()
                    }
                    .help(commandSearchHelp)
                    .accessibilityLabel(LocalizationCatalog.text("palette.search.label", for: center.resolvedLanguage))
                    .accessibilityHint(LocalizationCatalog.text("palette.search.hint", for: center.resolvedLanguage))
                    .accessibilityValue(center.commandPaletteState.query.isEmpty ? LocalizationCatalog.text("common.empty", for: center.resolvedLanguage) : center.commandPaletteState.query)

                Button("ESC") {
                    center.closeCommandPalette()
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                .help(LocalizationCatalog.text("palette.close.label", for: center.resolvedLanguage))
                .accessibilityLabel(LocalizationCatalog.text("palette.close.label", for: center.resolvedLanguage))
                .accessibilityHint(LocalizationCatalog.text("palette.close.hint", for: center.resolvedLanguage))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(.quaternary)

            Divider()

            ScrollView {
                if commands.isEmpty {
                    Text(LocalizationCatalog.text("palette.empty.title", for: center.resolvedLanguage))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                        .help(LocalizationCatalog.text("palette.empty.help", for: center.resolvedLanguage))
                        .accessibilityLabel(LocalizationCatalog.text("palette.empty.label", for: center.resolvedLanguage))
                        .accessibilityHint(LocalizationCatalog.text("palette.empty.hint", for: center.resolvedLanguage))
                } else {
                    VStack(spacing: 5) {
                        ForEach(Array(commands.enumerated()), id: \.element.id) { index, command in
                            CommandPaletteRow(
                                command: command,
                                isHighlighted: index == 0,
                                language: center.resolvedLanguage
                            ) {
                                handle(command)
                            }
                        }
                    }
                    .padding(8)
                }
            }
            .frame(maxHeight: 270)
        }
        .frame(width: 520, height: 330)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
        .onAppear {
            center.resetCommandPalette()
            isSearchFocused = true
        }
        .onExitCommand {
            center.closeCommandPalette()
        }
    }

    private var commandSearchHelp: String {
        LocalizationCatalog.text("palette.search.help", for: center.resolvedLanguage)
    }

    private var queryBinding: Binding<String> {
        Binding {
            center.commandPaletteState.query
        } set: { query in
            center.setCommandPaletteQuery(query)
        }
    }

    private func handle(_ command: CommandPaletteCommand) {
        if command.action == .preferences {
            center.closeCommandPalette()
            SettingsWindowController.shared.show()
        } else {
            center.performCommandPaletteCommand(command)
        }
    }

    private func performFirstCommand() {
        guard let command = commands.first else { return }
        handle(command)
    }
}

private struct CommandPaletteRow: View {
    let command: CommandPaletteCommand
    let isHighlighted: Bool
    let language: ResolvedLanguage
    let perform: () -> Void

    var body: some View {
        Button(action: perform) {
            HStack(spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isHighlighted ? .white : iconTint)
                    .frame(width: 22)

                Text(LocalizationCatalog.text(command.titleKey, for: language))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isHighlighted ? .white : .primary)

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isHighlighted ? Color.flybyAccent : Color.clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(commandAccessibilityHelp)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(LocalizationCatalog.text(command.titleKey, for: language))
        .accessibilityValue(isHighlighted ? LocalizationCatalog.text("palette.row.firstMatch", for: language) : LocalizationCatalog.text("palette.row.available", for: language))
        .accessibilityHint(commandAccessibilityHint)
    }

    private var iconName: String {
        switch command.action {
        case .launch:
            "paperplane.fill"
        case .frenzy:
            "sparkles"
        case .preferences:
            "gearshape.fill"
        case .clearLogs:
            "trash.fill"
        case .togglePresentationMode:
            "person.wave.2.fill"
        }
    }

    private var iconTint: Color {
        switch command.action {
        case .launch:
            .orange
        case .frenzy:
            .yellow
        case .preferences:
            .green
        case .clearLogs:
            .red
        case .togglePresentationMode:
            .orange
        }
    }

    private var commandAccessibilityHelp: String {
        "\(LocalizationCatalog.text(command.titleKey, for: language)). \(commandAccessibilityHint)"
    }

    private var commandAccessibilityHint: String {
        LocalizationCatalog.text(command.hintKey, for: language)
    }
}
