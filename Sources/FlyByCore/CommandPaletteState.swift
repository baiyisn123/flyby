import Foundation

public enum CommandPaletteAction: Equatable, Sendable {
    case launch(AircraftSkin)
    case frenzy
    case preferences
    case clearLogs
    case togglePresentationMode
}

public struct CommandPaletteCommand: Equatable, Identifiable, Sendable {
    public let id: String
    /// Localization keys (resolved by the view); the command itself is
    /// language-agnostic so Core stays free of display strings.
    public let titleKey: String
    public let hintKey: String
    public let action: CommandPaletteAction

    public init(id: String, titleKey: String, hintKey: String, action: CommandPaletteAction) {
        self.id = id
        self.titleKey = titleKey
        self.hintKey = hintKey
        self.action = action
    }
}

public struct CommandPaletteState: Equatable, Sendable {
    public var query: String

    public init(query: String = "") {
        self.query = query
    }

    public var filteredCommands: [CommandPaletteCommand] {
        let normalizedQuery = Self.singleLine(query).lowercased()
        guard !normalizedQuery.isEmpty else {
            return Self.commands
        }

        if let commandWord = normalizedQuery.split(separator: " ").first,
           let exactCommand = Self.commands.first(where: { $0.id == commandWord }) {
            return [exactCommand]
        }

        return Self.commands.filter { command in
            command.id.contains(normalizedQuery) || Self.titleMatches(command, query: normalizedQuery)
        }
    }

    /// Matches against both languages so a search in either Chinese or English
    /// finds the command regardless of the active interface language.
    private static func titleMatches(_ command: CommandPaletteCommand, query: String) -> Bool {
        guard let entry = LocalizationCatalog.entries[command.titleKey] else { return false }
        return entry.zh.lowercased().contains(query) || entry.en.lowercased().contains(query)
    }

    public var launchMessage: String {
        var value = Self.singleLine(query)
        if let commandWord = value.lowercased().split(separator: " ").first,
           Self.messageCommandIDs.contains(String(commandWord)) {
            value.removeFirst(commandWord.count)
            value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !value.isEmpty else {
            return "Triggered from Cmd+K"
        }
        return String(value.prefix(FlightRequest.maximumMessageLength))
    }

    public static let commands: [CommandPaletteCommand] = [
        CommandPaletteCommand(id: "launch", titleKey: "palette.launch.title", hintKey: "palette.launch.hint", action: .launch(.airplane)),
        CommandPaletteCommand(id: "frenzy", titleKey: "palette.frenzy.title", hintKey: "palette.frenzy.hint", action: .frenzy),
        CommandPaletteCommand(id: "settings", titleKey: "palette.settings.title", hintKey: "palette.settings.hint", action: .preferences),
        CommandPaletteCommand(id: "present", titleKey: "palette.present.title", hintKey: "palette.present.hint", action: .togglePresentationMode),
        CommandPaletteCommand(id: "clear", titleKey: "palette.clear.title", hintKey: "palette.clear.hint", action: .clearLogs)
    ]

    private static let messageCommandIDs: Set<String> = ["launch", "frenzy"]

    private static func singleLine(_ value: String) -> String {
        value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}
