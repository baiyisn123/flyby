import XCTest
@testable import FlyByCore

final class CLIInstallCommandFactoryTests: XCTestCase {
    func testBuildsInstallCommandFromCurrentBundlePath() {
        let command = CLIInstallCommandFactory.command(
            appBundlePath: "/Users/example/Test Apps/FlyBy Beta.app"
        )

        XCTAssertEqual(
            command,
            "sudo mkdir -p '/usr/local/bin' && sudo ln -shf '/Users/example/Test Apps/FlyBy Beta.app/Contents/MacOS/flyby' '/usr/local/bin/flyby'"
        )
    }

    func testShellQuotesApostrophesInBundlePath() {
        let command = CLIInstallCommandFactory.command(
            appBundlePath: "/Applications/User's FlyBy.app"
        )

        XCTAssertEqual(
            command,
            "sudo mkdir -p '/usr/local/bin' && sudo ln -shf '/Applications/User'\\''s FlyBy.app/Contents/MacOS/flyby' '/usr/local/bin/flyby'"
        )
    }

    func testInstallCommandCreatesCustomDestinationDirectoryBeforeLinking() {
        let command = CLIInstallCommandFactory.command(
            appBundlePath: "/Applications/FlyBy.app",
            destinationPath: "/opt/fly by/bin/flyby"
        )

        XCTAssertEqual(
            command,
            "sudo mkdir -p '/opt/fly by/bin' && sudo ln -shf '/Applications/FlyBy.app/Contents/MacOS/flyby' '/opt/fly by/bin/flyby'"
        )
    }

    func testInstallCommandDoesNotFollowExistingDestinationSymlinksWhenRepointing() {
        let command = CLIInstallCommandFactory.command(
            appBundlePath: "/Applications/FlyBy.app"
        )

        XCTAssertTrue(command.contains("sudo ln -shf "))
        XCTAssertFalse(command.contains("sudo ln -sf "))
    }

    func testCLIBridgeStatusReportsInstalledWhenDestinationSymlinkTargetsBundledHelper() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                [
                    "/Applications/FlyBy.app/Contents/MacOS/flyby",
                    "/usr/local/bin/flyby"
                ].contains(path)
            },
            symlinkDestination: { path in
                path == "/usr/local/bin/flyby"
                    ? "/Applications/FlyBy.app/Contents/MacOS/flyby"
                    : nil
            }
        )

        XCTAssertEqual(status.installState, .installed)
        XCTAssertTrue(status.isInstalled)
        XCTAssertTrue(status.canCopyInstallCommand)
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "Copy Terminal Reinstall Command")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .english), "Copied Terminal Command")
        XCTAssertEqual(status.displayValue(for: .english), "installed")
    }

    func testCLIBridgeStatusReportsBundledOnlyWhenDestinationIsMissing() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                path == "/Applications/FlyBy.app/Contents/MacOS/flyby"
            },
            symlinkDestination: { _ in nil }
        )

        XCTAssertEqual(status.installState, .bundledOnly)
        XCTAssertFalse(status.isInstalled)
        XCTAssertTrue(status.canCopyInstallCommand)
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "Copy Terminal Install Command")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .english), "Copied Terminal Command")
        XCTAssertEqual(status.displayValue(for: .english), "copy cmd")
        XCTAssertTrue(status.detail(for: .english).contains("Optional Terminal bridge"))
        XCTAssertTrue(status.detail(for: .english).contains("The app still works through the menu bar, localhost webhook, and URL scheme."))
    }

    func testCLIBridgeStatusExplainsInstallCommandIsManualAndOptional() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                path == "/Applications/FlyBy.app/Contents/MacOS/flyby"
            },
            symlinkDestination: { _ in nil }
        )

        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "Copy Terminal Install Command")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .english), "Copied Terminal Command")
        XCTAssertTrue(status.detail(for: .english).contains("Copy the command and run it yourself in Terminal."))
        XCTAssertTrue(status.detail(for: .english).contains("FlyBy never runs the install command for you."))
        XCTAssertTrue(status.detail(for: .english).contains("The app still works through the menu bar, localhost webhook, and URL scheme."))
    }

    func testCLIBridgeStatusLocalizesDerivedStringsInChinese() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                path == "/Applications/FlyBy.app/Contents/MacOS/flyby"
            },
            symlinkDestination: { _ in nil }
        )

        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .chinese), "复制终端安装命令")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .chinese), "已复制终端命令")
        XCTAssertEqual(status.displayValue(for: .chinese), "复制命令")
        XCTAssertTrue(status.detail(for: .chinese).contains("FlyBy 绝不替你执行安装命令"))
    }

    func testCLIBridgeStatusReportsMissingBundleHelperBeforeOfferingInstall() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { _ in false },
            symlinkDestination: { _ in nil }
        )

        XCTAssertEqual(status.installState, .missingBundledHelper)
        XCTAssertFalse(status.isInstalled)
        XCTAssertFalse(status.canCopyInstallCommand)
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "CLI Helper Missing")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .english), "CLI Helper Missing")
        XCTAssertEqual(status.displayValue(for: .english), "missing")
    }

    func testCLIBridgeStatusReportsConflictWhenDestinationPointsElsewhere() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                [
                    "/Applications/FlyBy.app/Contents/MacOS/flyby",
                    "/usr/local/bin/flyby"
                ].contains(path)
            },
            symlinkDestination: { path in
                path == "/usr/local/bin/flyby"
                    ? "/Applications/Other.app/Contents/MacOS/flyby"
                    : nil
            }
        )

        XCTAssertEqual(status.installState, .conflictingDestination)
        XCTAssertFalse(status.isInstalled)
        XCTAssertTrue(status.canCopyInstallCommand)
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "Copy Terminal Repoint Command")
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: true, language: .english), "Copied Terminal Command")
        XCTAssertEqual(status.displayValue(for: .english), "conflict")
    }

    func testCLIBridgeStatusReportsConflictWhenDestinationIsBrokenSymlink() {
        let status = CLIBridgeInspector.status(
            appBundlePath: "/Applications/FlyBy.app",
            fileExists: { path in
                path == "/Applications/FlyBy.app/Contents/MacOS/flyby"
            },
            symlinkDestination: { path in
                path == "/usr/local/bin/flyby"
                    ? "/Applications/DeletedFlyBy.app/Contents/MacOS/flyby"
                    : nil
            }
        )

        XCTAssertEqual(status.installState, .conflictingDestination)
        XCTAssertFalse(status.isInstalled)
        XCTAssertTrue(status.canCopyInstallCommand)
        XCTAssertEqual(status.installCommandButtonTitle(isCopied: false, language: .english), "Copy Terminal Repoint Command")
        XCTAssertEqual(status.displayValue(for: .english), "conflict")
    }
}
