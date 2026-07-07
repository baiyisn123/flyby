import Foundation

public enum ConsoleTab: String, CaseIterable, Equatable, Sendable {
    case timer
    case control
    case hooks
    case history
    case stats
    case settings
}

public enum ConsoleCopiedSnippet: String, Equatable, Sendable {
    case codex
    case claudeCode
    case cursor
    case vscode
    case claude
    case terminal
    case cliInstall
}

public enum ConsoleHeaderStatusKind: Equatable, Sendable {
    case active
    case paused
    case starting
    case unavailable
}

public enum ConsoleStatusTone: Equatable, Sendable {
    case green
    case yellow
    case orange
    case red
}

public struct ConsoleHeaderStatus: Equatable, Sendable {
    public let kind: ConsoleHeaderStatusKind
    public let title: String
    public let detail: String
    public let tone: ConsoleStatusTone
    public let accessibilityLabel: String

    public init(
        kind: ConsoleHeaderStatusKind,
        title: String,
        detail: String,
        tone: ConsoleStatusTone,
        accessibilityLabel: String
    ) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.tone = tone
        self.accessibilityLabel = accessibilityLabel
    }

    public init(isMonitoring: Bool, lifecycle: LocalTriggerServerLifecycle, language: ResolvedLanguage) {
        if !isMonitoring {
            self.init(
                kind: .paused,
                title: LocalizationCatalog.text("console.control.monitoring.paused", for: language),
                detail: LocalizationCatalog.text("console.control.monitoring.pausedDetail", for: language),
                tone: .yellow,
                accessibilityLabel: LocalizationCatalog.text("console.header.paused.a11y", for: language)
            )
            return
        }

        let serverText = lifecycle.displayText(for: language)
        switch lifecycle {
        case .unavailable:
            self.init(
                kind: .unavailable,
                title: LocalizationCatalog.text("console.header.unavailable.title", for: language),
                detail: serverText,
                tone: .red,
                accessibilityLabel: LocalizationCatalog.format("console.header.unavailable.a11y", for: language, serverText)
            )
        case .listening:
            self.init(
                kind: .active,
                title: LocalizationCatalog.text("console.header.active.title", for: language),
                detail: serverText,
                tone: .green,
                accessibilityLabel: LocalizationCatalog.format("console.header.active.a11y", for: language, serverText)
            )
        case .starting, .restarting, .stopped:
            self.init(
                kind: .starting,
                title: LocalizationCatalog.text("console.header.starting.title", for: language),
                detail: serverText,
                tone: .orange,
                accessibilityLabel: LocalizationCatalog.format("console.header.starting.a11y", for: language, serverText)
            )
        }
    }
}

public struct ConsoleState: Equatable, Sendable {
    public var activeTab: ConsoleTab
    public private(set) var copiedSnippet: ConsoleCopiedSnippet?

    public init(
        activeTab: ConsoleTab = .timer,
        copiedSnippet: ConsoleCopiedSnippet? = nil
    ) {
        self.activeTab = activeTab
        self.copiedSnippet = copiedSnippet
    }

    public mutating func markSnippetCopied(_ snippet: ConsoleCopiedSnippet) {
        copiedSnippet = snippet
    }

    public mutating func clearCopiedSnippet(_ snippet: ConsoleCopiedSnippet) {
        guard copiedSnippet == snippet else { return }
        copiedSnippet = nil
    }
}

public struct ConsoleAchievements: Equatable, Sendable {
    public let totalFlights: Int
    public let streak: Int

    public init(totalFlights: Int, streak: Int) {
        self.totalFlights = totalFlights
        self.streak = streak
    }

    public var firstTakeoffUnlocked: Bool {
        totalFlights >= 1
    }

    public var dopamineArchitectUnlocked: Bool {
        totalFlights >= 10
    }

    public var commanderUnlocked: Bool {
        streak >= 5
    }
}

public struct ConsoleSnippetTemplates: Equatable, Sendable {
    public let port: UInt16
    public let language: ResolvedLanguage

    public init(port: UInt16, language: ResolvedLanguage) {
        self.port = port
        self.language = language
    }

    public var cursorSpell: String {
        LocalizationCatalog.format("snippet.template.cursor", for: language, Int(port))
    }

    public var vscodeTask: String {
        LocalizationCatalog.format("snippet.template.vscode", for: language, Int(port))
    }

    public var codexHook: String {
        LocalizationCatalog.format("snippet.template.codex", for: language, Int(port))
    }

    public var claudeCodeHook: String {
        LocalizationCatalog.format("snippet.template.claudeCode", for: language, Int(port))
    }

    public var terminalCommand: String {
        LocalizationCatalog.format("snippet.template.terminal", for: language, Int(port))
    }

    public var claudeMarkdown: String {
        LocalizationCatalog.format("snippet.template.claudeMarkdown", for: language, Int(port))
    }
}
