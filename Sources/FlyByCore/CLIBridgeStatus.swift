import Foundation

public enum CLIBridgeInstallState: String, Equatable, Sendable {
    case installed
    case bundledOnly
    case missingBundledHelper
    case conflictingDestination
}

public struct CLIBridgeStatus: Equatable, Sendable {
    public let installState: CLIBridgeInstallState
    public let helperPath: String
    public let destinationPath: String

    public init(
        installState: CLIBridgeInstallState,
        helperPath: String,
        destinationPath: String
    ) {
        self.installState = installState
        self.helperPath = helperPath
        self.destinationPath = destinationPath
    }

    public var isInstalled: Bool {
        installState == .installed
    }

    public var canCopyInstallCommand: Bool {
        installState != .missingBundledHelper
    }

    public func installCommandButtonTitle(isCopied: Bool, language: ResolvedLanguage) -> String {
        guard canCopyInstallCommand else { return LocalizationCatalog.text("cli.bridge.button.missing", for: language) }
        guard !isCopied else { return LocalizationCatalog.text("cli.bridge.button.copied", for: language) }

        switch installState {
        case .installed:
            return LocalizationCatalog.text("cli.bridge.button.reinstall", for: language)
        case .bundledOnly:
            return LocalizationCatalog.text("cli.bridge.button.install", for: language)
        case .conflictingDestination:
            return LocalizationCatalog.text("cli.bridge.button.repoint", for: language)
        case .missingBundledHelper:
            return LocalizationCatalog.text("cli.bridge.button.missing", for: language)
        }
    }

    public func displayValue(for language: ResolvedLanguage) -> String {
        switch installState {
        case .installed:
            return LocalizationCatalog.text("cli.bridge.value.installed", for: language)
        case .bundledOnly:
            return LocalizationCatalog.text("cli.bridge.value.copyCmd", for: language)
        case .missingBundledHelper:
            return LocalizationCatalog.text("cli.bridge.value.missing", for: language)
        case .conflictingDestination:
            return LocalizationCatalog.text("cli.bridge.value.conflict", for: language)
        }
    }

    public func detail(for language: ResolvedLanguage) -> String {
        switch installState {
        case .installed:
            return LocalizationCatalog.format("cli.bridge.detail.installed", for: language, destinationPath)
        case .bundledOnly:
            return LocalizationCatalog.text("cli.bridge.detail.bundledOnly", for: language)
        case .missingBundledHelper:
            return LocalizationCatalog.text("cli.bridge.detail.missing", for: language)
        case .conflictingDestination:
            return LocalizationCatalog.format("cli.bridge.detail.conflict", for: language, destinationPath)
        }
    }
}

public enum CLIBridgeInspector {
    public static func status(
        appBundlePath: String,
        destinationPath: String = CLIInstallCommandFactory.destinationPath
    ) -> CLIBridgeStatus {
        status(
            appBundlePath: appBundlePath,
            destinationPath: destinationPath,
            fileExists: { FileManager.default.fileExists(atPath: $0) },
            symlinkDestination: { try? FileManager.default.destinationOfSymbolicLink(atPath: $0) }
        )
    }

    public static func status(
        appBundlePath: String,
        destinationPath: String = CLIInstallCommandFactory.destinationPath,
        fileExists: (String) -> Bool,
        symlinkDestination: (String) -> String?
    ) -> CLIBridgeStatus {
        let helperPath = URL(fileURLWithPath: appBundlePath)
            .appendingPathComponent("Contents/MacOS/flyby")
            .path

        guard fileExists(helperPath) else {
            return CLIBridgeStatus(
                installState: .missingBundledHelper,
                helperPath: helperPath,
                destinationPath: destinationPath
            )
        }

        let destinationSymlinkTarget = symlinkDestination(destinationPath)
        guard fileExists(destinationPath) || destinationSymlinkTarget != nil else {
            return CLIBridgeStatus(
                installState: .bundledOnly,
                helperPath: helperPath,
                destinationPath: destinationPath
            )
        }

        let normalizedHelper = normalizedPath(helperPath)
        let normalizedDestination = destinationSymlinkTarget
            .map { normalizedSymlinkTarget($0, relativeTo: destinationPath) }

        return CLIBridgeStatus(
            installState: normalizedDestination == normalizedHelper ? .installed : .conflictingDestination,
            helperPath: helperPath,
            destinationPath: destinationPath
        )
    }

    private static func normalizedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    private static func normalizedSymlinkTarget(_ target: String, relativeTo destinationPath: String) -> String {
        let targetURL: URL
        if target.hasPrefix("/") {
            targetURL = URL(fileURLWithPath: target)
        } else {
            targetURL = URL(fileURLWithPath: destinationPath)
                .deletingLastPathComponent()
                .appendingPathComponent(target)
        }
        return targetURL.standardizedFileURL.path
    }
}
