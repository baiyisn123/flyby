import XCTest

final class ReleaseMetadataTests: XCTestCase {
    func testInfoPlistContainsMenuBarURLSchemeAndMinimumOS() throws {
        let info = try NSDictionary(contentsOf: infoPlistURL()).unwrap()

        XCTAssertEqual(info["CFBundleDisplayName"] as? String, "FlyBy")
        XCTAssertEqual(info["LSMinimumSystemVersion"] as? String, "13.0")
        XCTAssertEqual(info["LSUIElement"] as? Bool, true)
        XCTAssertEqual(info["LSApplicationCategoryType"] as? String, "public.app-category.developer-tools")
        XCTAssertEqual(info["ITSAppUsesNonExemptEncryption"] as? Bool, false)

        let urlTypes = try XCTUnwrap(info["CFBundleURLTypes"] as? [[String: Any]])
        let schemes = urlTypes.flatMap { ($0["CFBundleURLSchemes"] as? [String]) ?? [] }
        XCTAssertTrue(schemes.contains("flyby"))
    }

    func testURLSchemeReviewDocsCoverMinimalQueryOnlyTriggerFormat() throws {
        let appDelegate = try sourceContent("Sources/FlyByApp/App/AppDelegate.swift")
        let parser = try sourceContent("Sources/FlyByCore/FlightTriggerParser.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(appDelegate.contains("handleGetURLEvent"))
        XCTAssertTrue(appDelegate.contains("FlightCenter.shared.handle(urlString: urlString)"))
        XCTAssertTrue(parser.contains("target.isEmpty || target == \"fly\""))
        XCTAssertTrue(parser.contains("components?.user == nil"))
        XCTAssertTrue(parser.contains("components?.password == nil"))
        XCTAssertTrue(parser.contains("components?.fragment == nil"))
        XCTAssertTrue(parser.contains("case unsafeURLComponents"))
        XCTAssertTrue(parser.contains("sourceOverride(defaultSource: transportSource)"))
        XCTAssertTrue(parser.contains("FlightSource.externalTriggerSource(rawValue: value)"))

        XCTAssertTrue(masNotes.contains("flyby:?msg=Done&skin=rocket"))
        XCTAssertTrue(masNotes.contains("URL scheme source labels preserve external tool names"))
        XCTAssertTrue(masNotes.contains("Trigger URLs with userinfo or fragments are blocked without logging the raw unsafe URL"))
        XCTAssertTrue(qaChecklist.contains("open 'flyby:?msg=Done&skin=rocket'"))
        XCTAssertTrue(qaChecklist.contains("URL scheme triggers with source labels show the external tool source"))
        XCTAssertTrue(qaChecklist.contains("URL scheme triggers with userinfo or fragments are blocked"))
        XCTAssertTrue(releaseChecklist.contains("flyby:?msg=Done&skin=rocket"))
        XCTAssertTrue(releaseChecklist.contains("URL scheme triggers with source labels show the external tool source"))
        XCTAssertTrue(releaseChecklist.contains("URL scheme triggers with userinfo or fragments log a blocked event"))
    }

    func testEntitlementsAreAppStoreSandboxReady() throws {
        let entitlements = try NSDictionary(contentsOf: entitlementsURL()).unwrap()

        XCTAssertEqual(entitlements["com.apple.security.app-sandbox"] as? Bool, true)
        XCTAssertEqual(entitlements["com.apple.security.network.server"] as? Bool, true)
        XCTAssertNil(entitlements["com.apple.security.network.client"])
        // Watch mode (AI Connect): read-only access to a user-authorized session
        // folder, persisted across launches via an app-scoped security bookmark.
        XCTAssertEqual(entitlements["com.apple.security.files.user-selected.read-only"] as? Bool, true)
        XCTAssertEqual(entitlements["com.apple.security.files.bookmarks.app-scope"] as? Bool, true)
    }

    func testXcodeAppTargetEnablesMacAppStoreSandboxCapabilities() throws {
        let generator = try sourceContent("Scripts/generate_xcode_project.py")
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")

        XCTAssertTrue(project.contains("CODE_SIGN_ENTITLEMENTS = \"Xcode/FlyBy.entitlements\""))
        XCTAssertTrue(project.contains("ENABLE_APP_SANDBOX = \"YES\""))
        XCTAssertTrue(generator.contains("\"ENABLE_DEBUG_DYLIB\": \"NO\""))
        XCTAssertTrue(project.contains("ENABLE_DEBUG_DYLIB = \"NO\""))
        XCTAssertTrue(generator.contains("\"EXECUTABLE_NAME\": \"FlyByApp\""))
        XCTAssertTrue(project.contains("EXECUTABLE_NAME = \"FlyByApp\""))
        XCTAssertTrue(project.contains("ENABLE_HARDENED_RUNTIME = \"YES\""))
        XCTAssertTrue(project.contains("ENABLE_INCOMING_NETWORK_CONNECTIONS = \"YES\""))
        XCTAssertEqual(project.components(separatedBy: "ENABLE_OUTGOING_NETWORK_CONNECTIONS = \"YES\"").count - 1, 2)
        XCTAssertTrue(project.contains("ENABLE_RESOURCE_ACCESS_AUDIO_INPUT = \"NO\""))
    }

    func testXcodeProjectDeclaresReleaseTargetsAndSigningFiles() throws {
        let projectFile = packageRoot().appendingPathComponent("FlyBy.xcodeproj/project.pbxproj")
        let content = try String(contentsOf: projectFile, encoding: .utf8)

        XCTAssertTrue(content.contains("FlyBy.app"))
        XCTAssertTrue(content.contains("FlyByCLI"))
        XCTAssertTrue(content.contains("FlyByCoreTests"))
        XCTAssertTrue(content.contains("Xcode/Info.plist"))
        XCTAssertTrue(content.contains("Xcode/FlyBy.entitlements"))
        XCTAssertTrue(content.contains("MACOSX_DEPLOYMENT_TARGET = \"13.0\""))
        XCTAssertTrue(content.contains("PRODUCT_BUNDLE_IDENTIFIER = \"$(FLYBY_PRODUCT_BUNDLE_IDENTIFIER)\""))
    }

    func testAutomatedReleaseGateRequiresSwift59OrNewerToolchain() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_swift_toolchain.sh")
        let package = try sourceContent("Package.swift")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(package.hasPrefix("// swift-tools-version: 5.9"))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(releaseGate.contains("Scripts/check_swift_toolchain.sh"))
        XCTAssertTrue(releaseChecklist.contains("Swift 5.9 or newer toolchain"))
        XCTAssertTrue(qaChecklist.contains("Swift 5.9 or newer toolchain"))

        guard FileManager.default.fileExists(atPath: scriptURL.path) else { return }

        let script = try sourceContent("Scripts/check_swift_toolchain.sh")
        XCTAssertTrue(script.contains("Package.swift"))
        XCTAssertTrue(script.contains("SWIFT_VERSION_OUTPUT"))

        let tooOld = try runSwiftToolchainCheck(
            environment: ["SWIFT_VERSION_OUTPUT": "Apple Swift version 5.8.1 (swiftlang-5.8.1 clang-1403.0.22.11.100)"]
        )
        let modern = try runSwiftToolchainCheck(
            environment: ["SWIFT_VERSION_OUTPUT": "Apple Swift version 5.9.2 (swiftlang-5.9.2 clang-1500.1.0.2.5)"]
        )

        XCTAssertEqual(tooOld.status, 1)
        XCTAssertTrue(tooOld.output.contains("Swift 5.9 or newer is required"))
        XCTAssertEqual(modern.status, 0)
        XCTAssertTrue(modern.output.contains("Swift toolchain is release-ready"))
    }

    func testXcodeProjectDeclaresSwift59LanguageVersionForNativeReleaseBaseline() throws {
        let generator = try sourceContent("Scripts/generate_xcode_project.py")
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(generator.contains("SWIFT_LANGUAGE_VERSION = \"5.9\""))
        XCTAssertTrue(project.contains("SWIFT_VERSION = \"5.9\""))
        XCTAssertFalse(generator.contains("\"SWIFT_VERSION\": \"5.0\""))
        XCTAssertFalse(project.contains("SWIFT_VERSION = \"5.0\""))
        XCTAssertTrue(releaseChecklist.contains("Xcode Swift language version is 5.9 for all generated native targets"))
        XCTAssertTrue(qaChecklist.contains("Xcode Swift language version is 5.9"))
        XCTAssertTrue(coverage.contains("Xcode native targets declare Swift language version 5.9"))
    }

    func testReleaseMetadataIsCentralizedInXcconfigForArchiveReadiness() throws {
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let config = try sourceContent("Xcode/FlyByRelease.xcconfig")
        let info = try sourceContent("Xcode/Info.plist")
        let checklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(project.contains("Xcode/FlyByRelease.xcconfig"))
        XCTAssertTrue(project.contains("baseConfigurationReference"))
        XCTAssertTrue(project.contains("DEVELOPMENT_TEAM = \"$(FLYBY_DEVELOPMENT_TEAM)\""))
        XCTAssertTrue(project.contains("MARKETING_VERSION = \"$(FLYBY_MARKETING_VERSION)\""))
        XCTAssertTrue(project.contains("CURRENT_PROJECT_VERSION = \"$(FLYBY_CURRENT_PROJECT_VERSION)\""))

        XCTAssertTrue(config.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.sllbailuo.flyby"))
        XCTAssertTrue(config.contains("FLYBY_DEVELOPMENT_TEAM ="))
        XCTAssertTrue(config.contains("FLYBY_MARKETING_VERSION = 1.0"))
        XCTAssertTrue(config.contains("FLYBY_CURRENT_PROJECT_VERSION = 2"))

        XCTAssertTrue(info.contains("$(MARKETING_VERSION)"))
        XCTAssertTrue(info.contains("$(CURRENT_PROJECT_VERSION)"))
        XCTAssertTrue(checklist.contains("Xcode/FlyByRelease.xcconfig"))
    }

    func testAppStoreArchiveAndExportEntryPointIsDocumentedAndCheckedIn() throws {
        let exportOptionsURL = packageRoot().appendingPathComponent("Xcode/ExportOptions-AppStore.plist")
        let archiveScriptURL = packageRoot().appendingPathComponent("Scripts/archive_app_store.sh")
        let validationScriptURL = packageRoot().appendingPathComponent("Scripts/validate_signed_app_bundle.sh")
        let exportValidationScriptURL = packageRoot().appendingPathComponent("Scripts/validate_app_store_export.sh")
        let archivePreparationScriptURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_archive_path.sh")
        let exportPreparationScriptURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_export_directory.sh")
        let exportOptions = try NSDictionary(contentsOf: exportOptionsURL).unwrap()
        let archiveScript = try sourceContent("Scripts/archive_app_store.sh")
        let validationScript = try sourceContent("Scripts/validate_signed_app_bundle.sh")
        let exportValidationScript = (try? sourceContent("Scripts/validate_app_store_export.sh")) ?? ""
        let archivePreparationScript = (try? sourceContent("Scripts/prepare_app_store_archive_path.sh")) ?? ""
        let exportPreparationScript = (try? sourceContent("Scripts/prepare_app_store_export_directory.sh")) ?? ""
        let checklist = try sourceContent("RELEASE_CHECKLIST.md")
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")

        XCTAssertEqual(exportOptions["method"] as? String, "app-store-connect")
        XCTAssertEqual(exportOptions["destination"] as? String, "export")
        XCTAssertEqual(exportOptions["signingStyle"] as? String, "automatic")
        XCTAssertEqual(exportOptions["stripSwiftSymbols"] as? Bool, true)
        XCTAssertEqual(exportOptions["manageAppVersionAndBuildNumber"] as? Bool, false)

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: archiveScriptURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: validationScriptURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: exportValidationScriptURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: archivePreparationScriptURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: exportPreparationScriptURL.path))
        XCTAssertTrue(archiveScript.contains("set -euo pipefail"))
        XCTAssertTrue(archiveScript.contains("Xcode/FlyByRelease.xcconfig"))
        XCTAssertTrue(archiveScript.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER"))
        XCTAssertTrue(archiveScript.contains("FLYBY_DEVELOPMENT_TEAM"))
        XCTAssertTrue(archiveScript.contains("ARCHIVE_PATH, EXPORT_PATH, and DERIVED_DATA_PATH must stay under the project"))
        XCTAssertTrue(archiveScript.contains("DERIVED_DATA_PATH must stay under the project .build directory"))
        XCTAssertTrue(archiveScript.contains("validate_derived_data_path"))
        XCTAssertTrue(archiveScript.contains("resolved_derived_data_path"))
        XCTAssertTrue(archiveScript.contains("pwd -P"))
        XCTAssertTrue(archiveScript.contains("refusing to use unsafe App Store DerivedData path"))
        XCTAssertTrue(archiveScript.contains("sub(/[[:space:]]*\\/\\/.*$/, \"\", value)"))
        XCTAssertTrue(archiveScript.contains("sub(/[[:space:]]*\\/\\*.*\\*\\/[[:space:]]*$/, \"\", value)"))
        XCTAssertTrue(archiveScript.contains("-scheme FlyBy"))
        XCTAssertTrue(archiveScript.contains("-configuration Release"))
        XCTAssertTrue(archiveScript.contains("-archivePath"))
        XCTAssertTrue(archiveScript.contains("-exportOptionsPlist Xcode/ExportOptions-AppStore.plist"))
        XCTAssertTrue(archiveScript.contains("-exportPath"))
        XCTAssertTrue(archiveScript.contains("Scripts/validate_signed_app_bundle.sh"))
        XCTAssertTrue(archiveScript.contains("$ARCHIVE_PATH/Products/Applications/FlyBy.app"))
        XCTAssertTrue(archiveScript.contains("\"$BUNDLE_ID\""))
        XCTAssertTrue(archiveScript.contains("\"$BUNDLE_ID.CLI\""))
        XCTAssertTrue(archiveScript.contains("\"$TEAM_ID\""))
        XCTAssertTrue(archiveScript.contains("\"$MARKETING_VERSION\""))
        XCTAssertTrue(archiveScript.contains("\"$BUILD_NUMBER\""))
        XCTAssertTrue(archiveScript.contains("Scripts/prepare_app_store_archive_path.sh \"$ARCHIVE_PATH\""))
        XCTAssertTrue(archiveScript.contains("Scripts/prepare_app_store_export_directory.sh \"$EXPORT_PATH\""))
        XCTAssertTrue(archiveScript.contains("Scripts/validate_app_store_export.sh \"$EXPORT_PATH\""))

        XCTAssertTrue(validationScript.contains("codesign --verify --deep --strict --verbose=2"))
        XCTAssertTrue(validationScript.contains("codesign -d -vvv --entitlements :-"))
        XCTAssertTrue(validationScript.contains("EXPECTED_TEAM_ID"))
        XCTAssertTrue(validationScript.contains("EXPECTED_MARKETING_VERSION"))
        XCTAssertTrue(validationScript.contains("EXPECTED_BUILD_NUMBER"))
        XCTAssertTrue(validationScript.contains("TeamIdentifier=$EXPECTED_TEAM_ID"))
        XCTAssertTrue(validationScript.contains("spctl --assess --type execute"))
        XCTAssertTrue(validationScript.contains("FlyBy.app/Contents/Info.plist"))
        XCTAssertTrue(validationScript.contains("assert_plist_value"))
        XCTAssertTrue(validationScript.contains(":CFBundleIdentifier"))
        XCTAssertTrue(validationScript.contains(":CFBundleDisplayName"))
        XCTAssertTrue(validationScript.contains(":CFBundleShortVersionString"))
        XCTAssertTrue(validationScript.contains(":CFBundleVersion"))
        XCTAssertTrue(validationScript.contains(":LSApplicationCategoryType"))
        XCTAssertTrue(validationScript.contains(":LSMinimumSystemVersion"))
        XCTAssertTrue(validationScript.contains(":LSUIElement"))
        XCTAssertTrue(validationScript.contains(":ITSAppUsesNonExemptEncryption"))
        XCTAssertTrue(validationScript.contains(":NSLocalNetworkUsageDescription"))
        XCTAssertTrue(validationScript.contains(":CFBundleURLTypes:0:CFBundleURLSchemes:0"))
        XCTAssertTrue(validationScript.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(validationScript.contains("FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy"))
        XCTAssertTrue(validationScript.contains("missing PrivacyInfo.xcprivacy"))
        XCTAssertTrue(validationScript.contains("assert_privacy_manifest_required_reason"))
        XCTAssertTrue(validationScript.contains("assert_privacy_manifest_no_tracking_or_collected_data"))
        XCTAssertTrue(validationScript.contains("assert_plist_array_empty"))
        XCTAssertTrue(validationScript.contains("NSPrivacyAccessedAPICategoryUserDefaults"))
        XCTAssertTrue(validationScript.contains("NSPrivacyAccessedAPITypeReasons:$reason_index"))
        XCTAssertTrue(validationScript.contains("NSPrivacyTracking"))
        XCTAssertTrue(validationScript.contains("NSPrivacyCollectedDataTypes"))
        XCTAssertTrue(validationScript.contains("NSPrivacyTrackingDomains"))
        XCTAssertTrue(validationScript.contains("CA92.1"))
        XCTAssertTrue(validationScript.contains("com.apple.security.network.server"))
        XCTAssertTrue(validationScript.contains("com.apple.security.network.client"))
        XCTAssertTrue(validationScript.contains("com.apple.security.inherit"))
        XCTAssertTrue(validationScript.contains("assert_no_sensitive_entitlements"))
        XCTAssertTrue(validationScript.contains("com.apple.security.device.audio-input"))
        XCTAssertTrue(validationScript.contains("com.apple.security.automation.apple-events"))
        XCTAssertTrue(validationScript.contains("com.apple.security.temporary-exception"))
        XCTAssertTrue(validationScript.contains("assert_contains"))
        XCTAssertTrue(exportValidationScript.contains("find \"$EXPORT_PATH\""))
        XCTAssertTrue(exportValidationScript.contains("-name '*.pkg'"))
        XCTAssertTrue(exportValidationScript.contains("missing App Store export package"))
        XCTAssertTrue(exportValidationScript.contains("unexpected App Store export package name"))
        XCTAssertTrue(exportValidationScript.contains("FlyBy.pkg|FlyBy-*.pkg"))
        XCTAssertTrue(exportValidationScript.contains("pkgutil --check-signature"))
        XCTAssertTrue(exportValidationScript.contains("pkgutil --payload-files"))
        XCTAssertTrue(exportValidationScript.contains("invalid App Store export package signature"))
        XCTAssertTrue(exportValidationScript.contains("missing FlyBy app payload"))
        XCTAssertTrue(exportValidationScript.contains("FlyBy.app/Contents/Info.plist"))
        XCTAssertTrue(exportValidationScript.contains("FlyBy.app/Contents/MacOS/FlyByApp"))
        XCTAssertTrue(exportValidationScript.contains("App Store export package is ready"))
        XCTAssertTrue(archivePreparationScript.contains("refusing to clean unsafe App Store archive path"))
        XCTAssertTrue(archivePreparationScript.contains("PROJECT_ROOT"))
        XCTAssertTrue(archivePreparationScript.contains("\"$PROJECT_ROOT/.build/\"*"))
        XCTAssertTrue(archivePreparationScript.contains("rm -rf -- \"$ARCHIVE_PATH\""))
        XCTAssertTrue(archivePreparationScript.contains("Prepared clean App Store archive path"))
        XCTAssertTrue(exportPreparationScript.contains("refusing to clean unsafe App Store export path"))
        XCTAssertTrue(exportPreparationScript.contains("PROJECT_ROOT"))
        XCTAssertTrue(exportPreparationScript.contains("\"$PROJECT_ROOT/.build/\"*"))
        XCTAssertTrue(exportPreparationScript.contains("rm -rf -- \"$EXPORT_PATH\""))
        XCTAssertTrue(exportPreparationScript.contains("Prepared clean App Store export directory"))

        XCTAssertTrue(project.contains("Xcode/ExportOptions-AppStore.plist"))
        XCTAssertTrue(checklist.contains("Scripts/archive_app_store.sh"))
        XCTAssertTrue(checklist.contains("Scripts/validate_signed_app_bundle.sh"))
        XCTAssertTrue(checklist.contains("Scripts/validate_app_store_export.sh"))
        XCTAssertTrue(checklist.contains("Scripts/prepare_app_store_archive_path.sh"))
        XCTAssertTrue(checklist.contains("Scripts/prepare_app_store_export_directory.sh"))
        XCTAssertTrue(checklist.contains("Xcode/ExportOptions-AppStore.plist"))
        XCTAssertTrue(checklist.contains("signed app bundle validation fails if PrivacyInfo.xcprivacy is missing"))
        XCTAssertTrue(checklist.contains("signed app bundle validation verifies the PrivacyInfo.xcprivacy UserDefaults required-reason declaration"))
        XCTAssertTrue(checklist.contains("signed app bundle validation verifies PrivacyInfo.xcprivacy declares no tracking, no tracking domains, and no collected data types"))
        XCTAssertTrue(checklist.contains("signed app bundle validation verifies FlyBy display name, developer-tool category, local network usage description, export compliance flag, LSUIElement, macOS 13.0, and flyby URL scheme"))
        XCTAssertTrue(checklist.contains("signed app bundle validation verifies CFBundleShortVersionString and CFBundleVersion"))
        XCTAssertTrue(checklist.contains("signed app bundle validation rejects sensitive extra entitlements"))
        XCTAssertTrue(checklist.contains("signed app bundle validation verifies the app and CLI helper TeamIdentifier"))
        XCTAssertTrue(checklist.contains("App Store archive preparation clears stale archives under the project .build directory before archive"))
        XCTAssertTrue(checklist.contains("App Store export preparation clears stale packages under the project .build directory before export"))
        XCTAssertTrue(checklist.contains("App Store export validation verifies the exported FlyBy package exists"))
        XCTAssertTrue(checklist.contains("App Store export validation verifies the exported FlyBy package signature"))
        XCTAssertTrue(checklist.contains("App Store export validation verifies the exported FlyBy package payload"))
    }

    func testAppStoreArchiveScriptRejectsUnknownArgumentsBeforeReleaseConfigCheck() throws {
        let result = try runArchiveAppStoreScript(arguments: ["--dry-run"])

        XCTAssertEqual(result.status, 2)
        XCTAssertTrue(result.output.contains("error: unknown argument: --dry-run"))
        XCTAssertTrue(result.output.contains("Usage: Scripts/archive_app_store.sh"))
        XCTAssertFalse(result.output.contains("Release config is not ready for App Store archive."))
    }

    func testAppStoreArchiveScriptRunsNonVisualPreflightGuardsBeforeArchive() throws {
        let archiveScript = try sourceContent("Scripts/archive_app_store.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let archiveMarker = try XCTUnwrap(archiveScript.range(of: "  archive")?.lowerBound)
        let expectedPreflightCommands = [
            "Scripts/check_app_store_private_api_guard.sh",
            "Scripts/check_cli_install_boundary.sh",
            "Scripts/check_swift_toolchain.sh",
            "python3 Scripts/generate_xcode_project.py --check",
            "python3 Scripts/generate_app_icon.py --check",
        ]

        for command in expectedPreflightCommands {
            let commandRange = try XCTUnwrap(archiveScript.range(of: command))

            XCTAssertLessThan(commandRange.lowerBound, archiveMarker)
            XCTAssertTrue(releaseChecklist.contains(command))
            XCTAssertTrue(qaChecklist.contains(command))
        }

        XCTAssertTrue(releaseChecklist.contains("canonical App Store archive/export entry point runs non-visual preflight guards before xcodebuild archive"))
        XCTAssertTrue(qaChecklist.contains("canonical App Store archive/export entry point runs non-visual preflight guards before xcodebuild archive"))
    }

    func testAppStoreArchiveScriptPreparesCleanArchivePathBeforeArchive() throws {
        let archivePreparationScriptURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_archive_path.sh")
        let archiveScript = try sourceContent("Scripts/archive_app_store.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let archiveMarker = try XCTUnwrap(archiveScript.range(of: "  archive")?.lowerBound)
        let preparationCommand = "Scripts/prepare_app_store_archive_path.sh \"$ARCHIVE_PATH\""
        let preparationRange = try XCTUnwrap(archiveScript.range(of: preparationCommand))

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: archivePreparationScriptURL.path))
        XCTAssertLessThan(preparationRange.lowerBound, archiveMarker)
        XCTAssertTrue(releaseChecklist.contains("App Store archive preparation clears stale archives under the project .build directory before archive"))
        XCTAssertTrue(qaChecklist.contains("App Store archive preparation clears stale archives under the project `.build` directory before archive"))
    }

    func testAppStoreArchiveScriptRejectsDerivedDataOutsideProjectBuildDirectory() throws {
        let archiveScript = try sourceContent("Scripts/archive_app_store.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(archiveScript.contains("DERIVED_DATA_PATH must stay under the project .build directory"))
        XCTAssertTrue(releaseChecklist.contains("App Store DerivedData path resolves under the project .build directory"))
        XCTAssertTrue(qaChecklist.contains("App Store DerivedData path resolves under the project `.build` directory"))

        let externalDerivedDataURL = URL(fileURLWithPath: "/private/tmp/FlyByExternalDerivedData")
        let result = try runAppStoreArchiveScript(
            environment: ["DERIVED_DATA_PATH": externalDerivedDataURL.path]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe App Store DerivedData path"))
        XCTAssertTrue(result.output.contains(externalDerivedDataURL.path))
    }

    func testAppStoreArchiveScriptRejectsDerivedDataSymlinkEscapingProjectBuildDirectory() throws {
        let symlinkURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("ExternalDerivedDataLink")
        let externalTargetURL = URL(fileURLWithPath: "/private/tmp/FlyByExternalDerivedDataSymlinkTarget")
        defer {
            try? FileManager.default.removeItem(at: symlinkURL)
            try? FileManager.default.removeItem(at: externalTargetURL)
        }

        try? FileManager.default.removeItem(at: symlinkURL)
        try? FileManager.default.removeItem(at: externalTargetURL)
        try FileManager.default.createDirectory(at: symlinkURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: externalTargetURL, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: externalTargetURL)

        let result = try runAppStoreArchiveScript(
            environment: ["DERIVED_DATA_PATH": symlinkURL.path]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe App Store DerivedData path"))
        XCTAssertTrue(result.output.contains(symlinkURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: externalTargetURL.appendingPathComponent("Build").path))
    }

    func testAutomatedReleaseGateRejectsDerivedDataOutsideProjectBuildDirectory() throws {
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(releaseGate.contains("DERIVED_DATA_PATH must stay under the project .build directory"))
        XCTAssertTrue(releaseChecklist.contains("Automated release gate DerivedData path resolves under the project .build directory"))
        XCTAssertTrue(qaChecklist.contains("Automated release gate DerivedData path resolves under the project `.build` directory"))
        XCTAssertTrue(coverage.contains("Scripts/verify_release_gates.sh` keeps Xcode DerivedData under the project `.build` directory"))

        let mockBinURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("MockReleaseGateTools")
        let externalDerivedDataURL = URL(fileURLWithPath: "/private/tmp/FlyByAutomatedGateExternalDerivedData")
        defer {
            try? FileManager.default.removeItem(at: mockBinURL)
            try? FileManager.default.removeItem(at: externalDerivedDataURL)
        }
        try createMockReleaseGateTools(at: mockBinURL)

        let result = try runAutomatedReleaseGate(
            environment: [
                "DERIVED_DATA_PATH": externalDerivedDataURL.path,
                "PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe automated release DerivedData path"))
        XCTAssertTrue(result.output.contains(externalDerivedDataURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: externalDerivedDataURL.appendingPathComponent("Build").path))
    }

    func testAutomatedReleaseGateRejectsDerivedDataSymlinkEscapingProjectBuildDirectory() throws {
        let symlinkURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("AutomatedGateExternalDerivedDataLink")
        let externalTargetURL = URL(fileURLWithPath: "/private/tmp/FlyByAutomatedGateExternalDerivedDataSymlinkTarget")
        let mockBinURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("MockReleaseGateSymlinkTools")
        defer {
            try? FileManager.default.removeItem(at: symlinkURL)
            try? FileManager.default.removeItem(at: externalTargetURL)
            try? FileManager.default.removeItem(at: mockBinURL)
        }

        try? FileManager.default.removeItem(at: symlinkURL)
        try? FileManager.default.removeItem(at: externalTargetURL)
        try FileManager.default.createDirectory(at: symlinkURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: externalTargetURL, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: externalTargetURL)
        try createMockReleaseGateTools(at: mockBinURL)

        let result = try runAutomatedReleaseGate(
            environment: [
                "DERIVED_DATA_PATH": symlinkURL.path,
                "PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe automated release DerivedData path"))
        XCTAssertTrue(result.output.contains(symlinkURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: externalTargetURL.appendingPathComponent("Build").path))
    }

    func testAppStoreExportValidationRejectsMissingPackageAfterExport() throws {
        let exportURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("EmptyAppStoreExport")

        try? FileManager.default.removeItem(at: exportURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)

        let scriptURL = packageRoot().appendingPathComponent("Scripts/validate_app_store_export.sh")
        guard FileManager.default.isExecutableFile(atPath: scriptURL.path) else {
            XCTFail("Scripts/validate_app_store_export.sh should be executable")
            return
        }

        let result = try runAppStoreExportValidation(exportURL: exportURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("missing App Store export package"))
        XCTAssertTrue(result.output.contains(exportURL.path))
    }

    func testAppStoreExportValidationHelpDocumentsSignatureGate() throws {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/validate_app_store_export.sh")
        process.arguments = ["--help"]
        process.currentDirectoryURL = packageRoot()

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        let helpText = String(decoding: data, as: UTF8.self)

        XCTAssertEqual(process.terminationStatus, 0)
        XCTAssertTrue(helpText.contains("single non-empty signed"))
        XCTAssertTrue(helpText.contains("pkgutil --check-signature"))
    }

    func testAppStoreExportValidationRejectsUnexpectedPackageNameBeforeUpload() throws {
        let exportURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("WrongAppStorePackage")
        let wrongPackageURL = exportURL.appendingPathComponent("OtherApp.pkg")

        try? FileManager.default.removeItem(at: exportURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "not FlyBy".write(to: wrongPackageURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreExportValidation(exportURL: exportURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("unexpected App Store export package name"))
        XCTAssertTrue(result.output.contains("OtherApp.pkg"))
        XCTAssertTrue(result.output.contains("FlyBy"))
    }

    func testAppStoreExportValidationRejectsUnsignedPackageBeforeUpload() throws {
        let exportURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("UnsignedAppStorePackage")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        try? FileManager.default.removeItem(at: exportURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "not a signed package".write(to: packageURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreExportValidation(exportURL: exportURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("invalid App Store export package signature"))
        XCTAssertTrue(result.output.contains("FlyBy.pkg"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation verifies the exported FlyBy package signature"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation verifies the exported FlyBy package signature"))
    }

    func testAppStoreExportValidationRejectsSignedPackageMissingFlyByPayloadBeforeUpload() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedWrongPayloadPackage")
        let exportURL = rootURL.appendingPathComponent("Export")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "signed package placeholder".write(to: packageURL, atomically: true, encoding: .utf8)
        try createMockPkgutil(
            at: mockBinURL,
            payloadFiles: [
                "Other.app/Contents/Info.plist",
                "Other.app/Contents/MacOS/Other"
            ]
        )

        let result = try runAppStoreExportValidation(
            exportURL: exportURL,
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("missing FlyBy app payload"))
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/Info.plist"))
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/MacOS/FlyByApp"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation verifies the exported FlyBy package payload"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation verifies the exported FlyBy package payload"))
    }

    func testAppStoreExportValidationRejectsSignedPackageMissingHelperOrPrivacyPayloadBeforeUpload() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedIncompleteFlyByPayloadPackage")
        let exportURL = rootURL.appendingPathComponent("Export")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let validationScript = try sourceContent("Scripts/validate_app_store_export.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(validationScript.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(validationScript.contains("FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation verifies the bundled CLI helper and PrivacyInfo.xcprivacy payload"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation verifies the bundled CLI helper and PrivacyInfo.xcprivacy payload"))
        XCTAssertTrue(coverage.contains("CLI helper and PrivacyInfo.xcprivacy payload entries"))

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "signed package placeholder".write(to: packageURL, atomically: true, encoding: .utf8)
        try createMockPkgutil(
            at: mockBinURL,
            payloadFiles: [
                "FlyBy.app/Contents/Info.plist",
                "FlyBy.app/Contents/MacOS/FlyByApp"
            ]
        )

        let result = try runAppStoreExportValidation(
            exportURL: exportURL,
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("missing FlyBy app payload"))
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy"))
    }

    func testAppStoreExportValidationRejectsExtraAppPayloadBeforeUpload() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedExtraPayloadPackage")
        let exportURL = rootURL.appendingPathComponent("Export")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let validationScript = try sourceContent("Scripts/validate_app_store_export.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(validationScript.contains("unexpected extra app payload"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation rejects extra app payloads"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation rejects extra app payloads"))
        XCTAssertTrue(coverage.contains("sole FlyBy.app payload"))

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "signed package placeholder".write(to: packageURL, atomically: true, encoding: .utf8)
        try createMockPkgutil(
            at: mockBinURL,
            payloadFiles: [
                "FlyBy.app/Contents/Info.plist",
                "FlyBy.app/Contents/MacOS/FlyByApp",
                "FlyBy.app/Contents/MacOS/flyby",
                "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy",
                "Other.app/Contents/Info.plist",
                "Other.app/Contents/MacOS/Other"
            ]
        )

        let result = try runAppStoreExportValidation(
            exportURL: exportURL,
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("unexpected extra app payload"))
        XCTAssertTrue(result.output.contains("Other.app"))
        XCTAssertTrue(result.output.contains("FlyBy.app"))
    }

    func testAppStoreExportValidationRejectsPayloadOutsideFlyByAppBeforeUpload() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedUnexpectedPayloadPackage")
        let exportURL = rootURL.appendingPathComponent("Export")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let validationScript = try sourceContent("Scripts/validate_app_store_export.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(validationScript.contains("unexpected non-FlyBy payload"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation rejects payload entries outside FlyBy.app"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation rejects payload entries outside FlyBy.app"))
        XCTAssertTrue(coverage.contains("rejects payload entries outside FlyBy.app"))

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "signed package placeholder".write(to: packageURL, atomically: true, encoding: .utf8)
        try createMockPkgutil(
            at: mockBinURL,
            payloadFiles: [
                "FlyBy.app/Contents/Info.plist",
                "FlyBy.app/Contents/MacOS/FlyByApp",
                "FlyBy.app/Contents/MacOS/flyby",
                "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy",
                "Library/LaunchAgents/app.flyby.unexpected.plist"
            ]
        )

        let result = try runAppStoreExportValidation(
            exportURL: exportURL,
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("unexpected non-FlyBy payload"))
        XCTAssertTrue(result.output.contains("Library/LaunchAgents/app.flyby.unexpected.plist"))
        XCTAssertTrue(result.output.contains("FlyBy.app"))
    }

    func testAppStoreExportValidationRejectsExtraTopLevelUploadArtifactsBeforeUpload() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedPackageWithExtraUploadArtifact")
        let exportURL = rootURL.appendingPathComponent("Export")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let packageURL = exportURL.appendingPathComponent("FlyBy.pkg")
        let extraUploadArtifactURL = exportURL.appendingPathComponent("FlyBy.dmg")
        let validationScript = try sourceContent("Scripts/validate_app_store_export.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(validationScript.contains("unexpected App Store export artifact"))
        XCTAssertTrue(releaseChecklist.contains("App Store export validation rejects extra top-level upload artifacts"))
        XCTAssertTrue(qaChecklist.contains("App Store export validation rejects extra top-level upload artifacts"))
        XCTAssertTrue(coverage.contains("rejects extra top-level upload artifacts"))

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "signed package placeholder".write(to: packageURL, atomically: true, encoding: .utf8)
        try "stale disk image".write(to: extraUploadArtifactURL, atomically: true, encoding: .utf8)
        try createMockPkgutil(
            at: mockBinURL,
            payloadFiles: [
                "FlyBy.app/Contents/Info.plist",
                "FlyBy.app/Contents/MacOS/FlyByApp",
                "FlyBy.app/Contents/MacOS/flyby",
                "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy"
            ]
        )

        let result = try runAppStoreExportValidation(
            exportURL: exportURL,
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("unexpected App Store export artifact"))
        XCTAssertTrue(result.output.contains("FlyBy.dmg"))
        XCTAssertTrue(result.output.contains("FlyBy.pkg"))
    }

    func testAppStoreExportDirectoryPreparationRemovesStalePackagesBeforeExport() throws {
        let exportURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("StaleAppStoreExport")
        let stalePackageURL = exportURL.appendingPathComponent("FlyBy.pkg")

        try? FileManager.default.removeItem(at: exportURL)
        try FileManager.default.createDirectory(at: exportURL, withIntermediateDirectories: true)
        try "stale".write(to: stalePackageURL, atomically: true, encoding: .utf8)

        let scriptURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_export_directory.sh")
        guard FileManager.default.isExecutableFile(atPath: scriptURL.path) else {
            XCTFail("Scripts/prepare_app_store_export_directory.sh should be executable")
            return
        }

        let result = try runAppStoreExportDirectoryPreparation(exportURL: exportURL)

        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("Prepared clean App Store export directory"))
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportURL.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
        XCTAssertFalse(FileManager.default.fileExists(atPath: stalePackageURL.path))
    }

    func testAppStoreExportDirectoryPreparationRejectsParentTraversalBeforeRemovingFiles() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("ExportParentTraversal")
        let childURL = rootURL.appendingPathComponent("child")
        let sentinelURL = rootURL.appendingPathComponent("keep-me.txt")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: childURL, withIntermediateDirectories: true)
        try "do not delete".write(to: sentinelURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreExportDirectoryPreparation(
            exportPath: "..",
            currentDirectoryURL: childURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to clean unsafe App Store export path"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sentinelURL.path))
    }

    func testAppStoreArchivePathPreparationRemovesStaleArchiveBeforeArchive() throws {
        let archiveURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("StaleAppStoreArchive")
            .appendingPathComponent("FlyBy.xcarchive")
        let staleFileURL = archiveURL
            .appendingPathComponent("Products")
            .appendingPathComponent("old-build.txt")

        try? FileManager.default.removeItem(at: archiveURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: staleFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "stale".write(to: staleFileURL, atomically: true, encoding: .utf8)

        let scriptURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_archive_path.sh")
        guard FileManager.default.isExecutableFile(atPath: scriptURL.path) else {
            XCTFail("Scripts/prepare_app_store_archive_path.sh should be executable")
            return
        }

        let result = try runAppStoreArchivePathPreparation(archiveURL: archiveURL)

        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("Prepared clean App Store archive path"))
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: archiveURL.deletingLastPathComponent().path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
        XCTAssertFalse(FileManager.default.fileExists(atPath: archiveURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: staleFileURL.path))
    }

    func testAppStoreArchivePathPreparationRejectsParentTraversalBeforeRemovingFiles() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("ArchiveParentTraversal")
        let childURL = rootURL.appendingPathComponent("child")
        let sentinelURL = rootURL.appendingPathComponent("keep-me.txt")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: childURL, withIntermediateDirectories: true)
        try "do not delete".write(to: sentinelURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreArchivePathPreparation(
            archivePath: "..",
            currentDirectoryURL: childURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to clean unsafe App Store archive path"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sentinelURL.path))
    }

    func testSignedBundleValidationFindsPrivacyRequiredReasonRegardlessOfManifestArrayOrder() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundlePrivacyOrder")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(at: mockBinURL)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):/usr/bin:/bin:/usr/sbin:/sbin"]
        )

        XCTAssertEqual(result.status, 0, result.output)
        XCTAssertTrue(result.output.contains("Signed FlyBy app bundle validated."))
    }

    func testSignedBundleValidationRejectsVersionMetadataMismatchBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleVersionMismatch")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(at: mockBinURL)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            marketingVersion: "2.0",
            buildNumber: "42",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("CFBundleShortVersionString"))
        XCTAssertTrue(result.output.contains("expected FlyBy.app/Contents/Info.plist :CFBundleShortVersionString to be 2.0"))
    }

    func testSignedBundleValidationRejectsMissingStorefrontMetadataBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleMissingStorefrontMetadata")
        let missingDisplayNameAppURL = rootURL.appendingPathComponent("MissingDisplayName/FlyBy.app")
        let missingCategoryAppURL = rootURL.appendingPathComponent("MissingCategory/FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: missingDisplayNameAppURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: missingCategoryAppURL)
        try createMockCodesign(at: mockBinURL)

        let missingDisplayNameInfoPlistURL = missingDisplayNameAppURL.appendingPathComponent("Contents/Info.plist")
        let missingDisplayNameInfo = try XCTUnwrap(NSMutableDictionary(contentsOf: missingDisplayNameInfoPlistURL))
        missingDisplayNameInfo.removeObject(forKey: "CFBundleDisplayName")
        missingDisplayNameInfo.write(to: missingDisplayNameInfoPlistURL, atomically: true)

        let missingDisplayNameResult = try runSignedBundleValidation(
            appURL: missingDisplayNameAppURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(missingDisplayNameResult.status, 1)
        XCTAssertTrue(missingDisplayNameResult.output.contains("CFBundleDisplayName"))

        let missingCategoryInfoPlistURL = missingCategoryAppURL.appendingPathComponent("Contents/Info.plist")
        let missingCategoryInfo = try XCTUnwrap(NSMutableDictionary(contentsOf: missingCategoryInfoPlistURL))
        missingCategoryInfo.removeObject(forKey: "LSApplicationCategoryType")
        missingCategoryInfo.write(to: missingCategoryInfoPlistURL, atomically: true)

        let missingCategoryResult = try runSignedBundleValidation(
            appURL: missingCategoryAppURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(missingCategoryResult.status, 1)
        XCTAssertTrue(missingCategoryResult.output.contains("LSApplicationCategoryType"))
    }

    func testSignedBundleValidationRejectsMissingExportComplianceFlagBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleMissingExportCompliance")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(at: mockBinURL)

        let infoPlistURL = appURL.appendingPathComponent("Contents/Info.plist")
        let info = try XCTUnwrap(NSMutableDictionary(contentsOf: infoPlistURL))
        info.removeObject(forKey: "ITSAppUsesNonExemptEncryption")
        info.write(to: infoPlistURL, atomically: true)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("ITSAppUsesNonExemptEncryption"))
        XCTAssertTrue(result.output.contains("expected FlyBy.app/Contents/Info.plist :ITSAppUsesNonExemptEncryption to be false"))
    }

    func testSignedBundleValidationRejectsMissingLocalNetworkPurposeBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleMissingLocalNetworkPurpose")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let infoPlistURL = appURL.appendingPathComponent("Contents/Info.plist")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(at: mockBinURL)

        let info = try XCTUnwrap(NSMutableDictionary(contentsOf: infoPlistURL))
        info.removeObject(forKey: "NSLocalNetworkUsageDescription")
        info.write(to: infoPlistURL, atomically: true)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("NSLocalNetworkUsageDescription"))
    }

    func testSignedBundleValidationRejectsExtraURLSchemeRegistrationsBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleExtraURLScheme")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let infoPlistURL = appURL.appendingPathComponent("Contents/Info.plist")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(at: mockBinURL)

        let info = try XCTUnwrap(NSMutableDictionary(contentsOf: infoPlistURL))
        var urlType = try XCTUnwrap((info["CFBundleURLTypes"] as? [[String: Any]])?.first)
        var schemes = try XCTUnwrap(urlType["CFBundleURLSchemes"] as? [String])
        schemes.append("flyby-internal")
        urlType["CFBundleURLSchemes"] = schemes
        info["CFBundleURLTypes"] = [urlType]
        info.write(to: infoPlistURL, atomically: true)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("CFBundleURLTypes:0:CFBundleURLSchemes:1"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation rejects extra URL scheme registrations beyond flyby"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation rejects extra URL scheme registrations beyond flyby"))
    }

    func testSignedBundleValidationRejectsLegacyCLIHelperResourceCopiesBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleLegacyCLIHelperResource")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let legacyHelperURL = appURL.appendingPathComponent("Contents/Resources/bin/flyby")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try FileManager.default.createDirectory(
            at: legacyHelperURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try "#!/bin/sh\nexit 0\n".write(to: legacyHelperURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: legacyHelperURL.path)
        try createMockCodesign(at: mockBinURL)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/Resources/bin/flyby"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation rejects legacy CLI helper copies under Contents/Resources/bin"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation rejects legacy CLI helper copies under Contents/Resources/bin"))
    }

    func testSignedBundleValidationRejectsMissingMainExecutableBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleMissingMainExecutable")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try FileManager.default.removeItem(at: appURL.appendingPathComponent("Contents/MacOS/FlyByApp"))
        try createMockCodesign(at: mockBinURL)

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("FlyBy.app/Contents/MacOS/FlyByApp"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation verifies the main app executable"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation verifies the main app executable"))
    }

    func testSignedBundleValidationRejectsSensitiveExtraEntitlementsBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundleSensitiveEntitlement")
        let appURL = rootURL.appendingPathComponent("FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: appURL)
        try createMockCodesign(
            at: mockBinURL,
            extraAppEntitlements: ["com.apple.security.device.audio-input"]
        )

        let result = try runSignedBundleValidation(
            appURL: appURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("com.apple.security.device.audio-input"))
    }

    func testSignedBundleValidationRejectsPrivacyManifestTrackingOrCollectedDataBeforeExport() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("SignedBundlePrivacyManifestDataUse")
        let trackingAppURL = rootURL.appendingPathComponent("Tracking/FlyBy.app")
        let collectedDataAppURL = rootURL.appendingPathComponent("CollectedData/FlyBy.app")
        let mockBinURL = rootURL.appendingPathComponent("mock-bin")

        try? FileManager.default.removeItem(at: rootURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: trackingAppURL)
        try createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at: collectedDataAppURL)
        try createMockCodesign(at: mockBinURL)

        let trackingManifestURL = trackingAppURL.appendingPathComponent("Contents/Resources/PrivacyInfo.xcprivacy")
        let trackingManifest = try XCTUnwrap(NSMutableDictionary(contentsOf: trackingManifestURL))
        trackingManifest["NSPrivacyTracking"] = true
        trackingManifest.write(to: trackingManifestURL, atomically: true)

        let trackingResult = try runSignedBundleValidation(
            appURL: trackingAppURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(trackingResult.status, 1)
        XCTAssertTrue(trackingResult.output.contains("NSPrivacyTracking"))

        let collectedDataManifestURL = collectedDataAppURL.appendingPathComponent("Contents/Resources/PrivacyInfo.xcprivacy")
        let collectedDataManifest = try XCTUnwrap(NSMutableDictionary(contentsOf: collectedDataManifestURL))
        collectedDataManifest["NSPrivacyCollectedDataTypes"] = [
            ["NSPrivacyCollectedDataType": "NSPrivacyCollectedDataTypeProductInteraction"]
        ]
        collectedDataManifest.write(to: collectedDataManifestURL, atomically: true)

        let collectedDataResult = try runSignedBundleValidation(
            appURL: collectedDataAppURL,
            appBundleID: "com.example.flyby",
            cliBundleID: "com.example.flyby.CLI",
            teamID: "ABCD123456",
            environment: ["PATH": "\(mockBinURL.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "")"]
        )

        XCTAssertEqual(collectedDataResult.status, 1)
        XCTAssertTrue(collectedDataResult.output.contains("NSPrivacyCollectedDataTypes"))
    }

    func testAutomatedReleaseGateScriptCollectsNonVisualPreflightChecks() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/verify_release_gates.sh")
        let script = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(script.contains("set -euo pipefail"))
        XCTAssertTrue(script.contains("python3 Scripts/generate_xcode_project.py --check"))
        XCTAssertTrue(script.contains("python3 Scripts/generate_app_icon.py --check"))
        XCTAssertTrue(script.contains("SWIFTPM_CACHE_PATH=\"${SWIFTPM_CACHE_PATH:-.build/swiftpm-cache}\""))
        XCTAssertTrue(script.contains("swift test --cache-path \"$SWIFTPM_CACHE_PATH\""))
        XCTAssertTrue(script.contains("swift build --cache-path \"$SWIFTPM_CACHE_PATH\""))
        XCTAssertFalse(script.contains("swift test --cache-path .build/swiftpm-cache"))
        XCTAssertFalse(script.contains("swift build --cache-path .build/swiftpm-cache"))
        XCTAssertTrue(script.contains("xcodebuild -list -project FlyBy.xcodeproj"))
        XCTAssertTrue(script.contains("-scheme FlyBy"))
        XCTAssertTrue(script.contains("-destination 'platform=macOS' test"))
        XCTAssertTrue(script.contains("-scheme FlyByCLI"))
        XCTAssertTrue(script.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertFalse(script.contains("FlyBy.app/Contents/Resources/bin/flyby"))
        XCTAssertTrue(script.contains("Scripts/archive_app_store.sh --help"))
        XCTAssertTrue(script.contains("Manual visual QA remains required"))

        XCTAssertTrue(releaseChecklist.contains("Scripts/verify_release_gates.sh"))
        XCTAssertTrue(releaseChecklist.contains("python3 Scripts/generate_xcode_project.py --check"))
        XCTAssertTrue(releaseChecklist.contains("python3 Scripts/generate_app_icon.py --check"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation fails if PrivacyInfo.xcprivacy is missing"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation verifies the PrivacyInfo.xcprivacy UserDefaults required-reason declaration"))
        XCTAssertTrue(releaseChecklist.contains("signed app bundle validation verifies PrivacyInfo.xcprivacy declares no tracking, no tracking domains, and no collected data types"))
        XCTAssertTrue(qaChecklist.contains("Scripts/verify_release_gates.sh"))
        XCTAssertTrue(qaChecklist.contains("python3 Scripts/generate_xcode_project.py --check"))
        XCTAssertTrue(qaChecklist.contains("python3 Scripts/generate_app_icon.py --check"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation fails if PrivacyInfo.xcprivacy is missing"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation verifies the PrivacyInfo.xcprivacy UserDefaults required-reason declaration"))
        XCTAssertTrue(qaChecklist.contains("signed app bundle validation verifies PrivacyInfo.xcprivacy declares no tracking, no tracking domains, and no collected data types"))
    }

    func testXcodeProjectGeneratorSupportsCheckModeForReleaseReproducibility() throws {
        let script = try sourceContent("Scripts/generate_xcode_project.py")
        let result = try runXcodeProjectGeneratorCheck()

        XCTAssertTrue(script.contains("--check"))
        XCTAssertTrue(script.contains("Xcode project is up to date."))
        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("Xcode project is up to date."))
    }

    func testReleaseConfigReadinessScriptReportsPlaceholdersAndSupportsStrictMode() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_release_config.sh")
        let script = try sourceContent("Scripts/check_release_config.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let archiveScript = try sourceContent("Scripts/archive_app_store.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(script.contains("set -euo pipefail"))
        XCTAssertTrue(script.contains("STRICT=false"))
        XCTAssertTrue(script.contains("--strict"))
        XCTAssertTrue(script.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER"))
        XCTAssertTrue(script.contains("FLYBY_DEVELOPMENT_TEAM"))
        XCTAssertTrue(script.contains("EXPORT_OPTIONS_PLIST"))
        XCTAssertTrue(script.contains("app.flyby.FlyBy"))
        XCTAssertTrue(script.contains("Release config is ready for App Store archive"))
        XCTAssertTrue(script.contains("Release config is not ready for App Store archive"))
        XCTAssertTrue(script.contains("App Store export options are not ready"))
        XCTAssertTrue(script.contains("Release config file is missing: $CONFIG_FILE"))

        XCTAssertTrue(releaseGate.contains("Scripts/check_release_config.sh"))
        XCTAssertTrue(archiveScript.contains("Scripts/check_release_config.sh --strict"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_release_config.sh --strict"))
        XCTAssertTrue(releaseChecklist.contains("check_release_config verifies App Store export options"))
        XCTAssertTrue(qaChecklist.contains("Scripts/check_release_config.sh --strict"))
        XCTAssertTrue(qaChecklist.contains("check_release_config verifies App Store export options"))
    }

    func testReleaseConfigReadinessScriptListsAllPlaceholderProblems() throws {
        // Run against a placeholder fixture (not the real, now-filled xcconfig) so this
        // keeps guarding that check_release_config.sh flags an unfilled bundle ID + team.
        let fixtureURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("PlaceholderRelease.xcconfig")
        try FileManager.default.createDirectory(
            at: fixtureURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = app.flyby.FlyBy
        FLYBY_MARKETING_VERSION = 1.0
        FLYBY_CURRENT_PROJECT_VERSION = 1
        """.write(to: fixtureURL, atomically: true, encoding: .utf8)
        let environment = ["CONFIG_FILE": fixtureURL.path]

        let nonStrict = try runReleaseConfigCheck(environment: environment)
        let strict = try runReleaseConfigCheck(arguments: ["--strict"], environment: environment)

        XCTAssertEqual(nonStrict.status, 0)
        XCTAssertTrue(nonStrict.output.contains("Release config is not ready for App Store archive."))
        XCTAssertTrue(nonStrict.output.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER still uses placeholder app.flyby.FlyBy"))
        XCTAssertTrue(nonStrict.output.contains("FLYBY_DEVELOPMENT_TEAM is missing"))

        XCTAssertEqual(strict.status, 1)
        XCTAssertTrue(strict.output.contains("Release config is not ready for App Store archive."))
        XCTAssertTrue(strict.output.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER still uses placeholder app.flyby.FlyBy"))
        XCTAssertTrue(strict.output.contains("FLYBY_DEVELOPMENT_TEAM is missing"))
    }

    func testReleaseConfigReadinessScriptReportsMissingConfigFileClearly() throws {
        let missingConfigPath = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("MissingRelease.xcconfig")
            .path
        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: ["CONFIG_FILE": missingConfigPath]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Release config file is missing: \(missingConfigPath)"))
    }

    func testReleaseConfigReadinessScriptRejectsMalformedArchiveMetadata() throws {
        let invalidConfigURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("InvalidRelease.xcconfig")
        try FileManager.default.createDirectory(
            at: invalidConfigURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = FlyBy
        FLYBY_DEVELOPMENT_TEAM = TEAM
        FLYBY_MARKETING_VERSION = v1
        FLYBY_CURRENT_PROJECT_VERSION = 1b
        """.write(to: invalidConfigURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: ["CONFIG_FILE": invalidConfigURL.path]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER must be a reverse-DNS bundle identifier"))
        XCTAssertTrue(result.output.contains("FLYBY_DEVELOPMENT_TEAM must be a 10-character Apple Team ID"))
        XCTAssertTrue(result.output.contains("FLYBY_MARKETING_VERSION must use dotted numeric version format"))
        XCTAssertTrue(result.output.contains("FLYBY_CURRENT_PROJECT_VERSION must be numeric"))
    }

    func testReleaseConfigReadinessScriptRejectsMalformedExportOptions() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
        let validConfigURL = rootURL.appendingPathComponent("ValidReleaseForExportOptions.xcconfig")
        let invalidExportOptionsURL = rootURL.appendingPathComponent("InvalidExportOptions.plist")
        try FileManager.default.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.2.3
        FLYBY_CURRENT_PROJECT_VERSION = 42
        """.write(to: validConfigURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>destination</key>
            <string>upload</string>
            <key>manageAppVersionAndBuildNumber</key>
            <true/>
            <key>method</key>
            <string>development</string>
            <key>signingStyle</key>
            <string>manual</string>
            <key>stripSwiftSymbols</key>
            <false/>
        </dict>
        </plist>
        """.write(to: invalidExportOptionsURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: [
                "CONFIG_FILE": validConfigURL.path,
                "EXPORT_OPTIONS_PLIST": invalidExportOptionsURL.path
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Store export options are not ready."))
        XCTAssertTrue(result.output.contains("ExportOptions :method must be app-store-connect"))
        XCTAssertTrue(result.output.contains("ExportOptions :destination must be export"))
        XCTAssertTrue(result.output.contains("ExportOptions :signingStyle must be automatic"))
        XCTAssertTrue(result.output.contains("ExportOptions :manageAppVersionAndBuildNumber must be false"))
        XCTAssertTrue(result.output.contains("ExportOptions :stripSwiftSymbols must be true"))
    }

    func testReleaseConfigReadinessScriptRejectsMalformedEntitlementBaselinesBeforeArchive() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
        let validConfigURL = rootURL.appendingPathComponent("ValidReleaseForEntitlements.xcconfig")
        let invalidAppEntitlementsURL = rootURL.appendingPathComponent("InvalidFlyBy.entitlements")
        let invalidCLIEntitlementsURL = rootURL.appendingPathComponent("InvalidFlyByCLI.entitlements")
        let script = try sourceContent("Scripts/check_release_config.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(script.contains("APP_ENTITLEMENTS_PLIST"))
        XCTAssertTrue(script.contains("CLI_ENTITLEMENTS_PLIST"))
        XCTAssertTrue(releaseChecklist.contains("check_release_config verifies app and CLI entitlement baselines"))
        XCTAssertTrue(qaChecklist.contains("check_release_config verifies app and CLI entitlement baselines"))
        XCTAssertTrue(coverage.contains("validates app and CLI entitlement baselines"))

        try FileManager.default.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.2.3
        FLYBY_CURRENT_PROJECT_VERSION = 42
        """.write(to: validConfigURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>com.apple.security.app-sandbox</key>
            <false/>
            <key>com.apple.security.network.client</key>
            <true/>
        </dict>
        </plist>
        """.write(to: invalidAppEntitlementsURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>com.apple.security.app-sandbox</key>
            <true/>
            <key>com.apple.security.network.server</key>
            <true/>
        </dict>
        </plist>
        """.write(to: invalidCLIEntitlementsURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: [
                "CONFIG_FILE": validConfigURL.path,
                "APP_ENTITLEMENTS_PLIST": invalidAppEntitlementsURL.path,
                "CLI_ENTITLEMENTS_PLIST": invalidCLIEntitlementsURL.path
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Entitlement baselines are not ready."))
        XCTAssertTrue(result.output.contains("App entitlements :com.apple.security.app-sandbox must be true"))
        XCTAssertTrue(result.output.contains("App entitlements :com.apple.security.network.server must be true"))
        XCTAssertTrue(result.output.contains("App entitlements must not include com.apple.security.network.client"))
        XCTAssertTrue(result.output.contains("CLI entitlements :com.apple.security.network.client must be true"))
        XCTAssertTrue(result.output.contains("CLI entitlements must not include com.apple.security.network.server"))
    }

    func testReleaseConfigReadinessScriptRejectsSensitiveEntitlementBaselinesBeforeArchive() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
        let validConfigURL = rootURL.appendingPathComponent("ValidReleaseForSensitiveEntitlements.xcconfig")
        let sensitiveAppEntitlementsURL = rootURL.appendingPathComponent("SensitiveFlyBy.entitlements")
        let sensitiveCLIEntitlementsURL = rootURL.appendingPathComponent("SensitiveFlyByCLI.entitlements")
        let script = try sourceContent("Scripts/check_release_config.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(script.contains("record_sensitive_entitlement"))
        XCTAssertTrue(script.contains("com.apple.security.device.camera"))
        XCTAssertTrue(script.contains("com.apple.security.temporary-exception"))
        XCTAssertTrue(releaseChecklist.contains("check_release_config rejects sensitive extra entitlement baselines"))
        XCTAssertTrue(qaChecklist.contains("check_release_config rejects sensitive extra entitlement baselines"))
        XCTAssertTrue(coverage.contains("rejects sensitive extra entitlement baselines"))

        try FileManager.default.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.2.3
        FLYBY_CURRENT_PROJECT_VERSION = 42
        """.write(to: validConfigURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>com.apple.security.app-sandbox</key>
            <true/>
            <key>com.apple.security.network.server</key>
            <true/>
            <key>com.apple.security.device.camera</key>
            <true/>
        </dict>
        </plist>
        """.write(to: sensitiveAppEntitlementsURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>com.apple.security.app-sandbox</key>
            <true/>
            <key>com.apple.security.network.client</key>
            <true/>
            <key>com.apple.security.temporary-exception.files.absolute-path.read-write</key>
            <array>
                <string>/tmp</string>
            </array>
        </dict>
        </plist>
        """.write(to: sensitiveCLIEntitlementsURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: [
                "CONFIG_FILE": validConfigURL.path,
                "APP_ENTITLEMENTS_PLIST": sensitiveAppEntitlementsURL.path,
                "CLI_ENTITLEMENTS_PLIST": sensitiveCLIEntitlementsURL.path
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Entitlement baselines are not ready."))
        XCTAssertTrue(result.output.contains("App entitlements must not include sensitive entitlement com.apple.security.device.camera"))
        XCTAssertTrue(result.output.contains("CLI entitlements must not include sensitive entitlement com.apple.security.temporary-exception"))
    }

    func testReleaseConfigReadinessScriptRejectsMalformedInfoPlistBaselineBeforeArchive() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
        let validConfigURL = rootURL.appendingPathComponent("ValidReleaseForInfoPlist.xcconfig")
        let malformedInfoPlistURL = rootURL.appendingPathComponent("MalformedInfo.plist")
        let script = try sourceContent("Scripts/check_release_config.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(script.contains("INFO_PLIST"))
        XCTAssertTrue(releaseChecklist.contains("check_release_config verifies Info.plist baseline before archive"))
        XCTAssertTrue(qaChecklist.contains("check_release_config verifies Info.plist baseline before archive"))
        XCTAssertTrue(coverage.contains("validates the Info.plist baseline before archive"))
        XCTAssertTrue(releaseChecklist.contains("Info.plist export compliance flag"))
        XCTAssertTrue(qaChecklist.contains("Info.plist export compliance flag"))

        try FileManager.default.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.2.3
        FLYBY_CURRENT_PROJECT_VERSION = 42
        """.write(to: validConfigURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleDisplayName</key>
            <string>FlyBy Debug</string>
            <key>CFBundleURLTypes</key>
            <array>
                <dict>
                    <key>CFBundleURLSchemes</key>
                    <array>
                        <string>flyby-debug</string>
                        <string>flyby-debug</string>
                    </array>
                </dict>
                <dict>
                    <key>CFBundleURLSchemes</key>
                    <array>
                        <string>other</string>
                    </array>
                </dict>
            </array>
            <key>LSApplicationCategoryType</key>
            <string>public.app-category.utilities</string>
            <key>LSMinimumSystemVersion</key>
            <string>12.0</string>
            <key>LSUIElement</key>
            <false/>
            <key>ITSAppUsesNonExemptEncryption</key>
            <true/>
            <key>NSLocalNetworkUsageDescription</key>
            <string>Local network access.</string>
        </dict>
        </plist>
        """.write(to: malformedInfoPlistURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: [
                "CONFIG_FILE": validConfigURL.path,
                "INFO_PLIST": malformedInfoPlistURL.path
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Info.plist baseline is not ready."))
        XCTAssertTrue(result.output.contains("Info.plist :CFBundleDisplayName must be FlyBy"))
        XCTAssertTrue(result.output.contains("Info.plist :LSApplicationCategoryType must be public.app-category.developer-tools"))
        XCTAssertTrue(result.output.contains("Info.plist :LSMinimumSystemVersion must be 13.0"))
        XCTAssertTrue(result.output.contains("Info.plist :LSUIElement must be true"))
        XCTAssertTrue(result.output.contains("Info.plist :ITSAppUsesNonExemptEncryption must be false"))
        XCTAssertTrue(result.output.contains("Info.plist :NSLocalNetworkUsageDescription must be FlyBy listens on localhost so developer tools and AI workflows can trigger completion flights."))
        XCTAssertTrue(result.output.contains("Info.plist :CFBundleURLTypes:0:CFBundleURLSchemes:0 must be flyby"))
        XCTAssertTrue(result.output.contains("Info.plist must not declare extra URL schemes"))
    }

    func testReleaseConfigReadinessScriptRejectsMalformedPrivacyManifestBaselineBeforeArchive() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
        let validConfigURL = rootURL.appendingPathComponent("ValidReleaseForPrivacyManifest.xcconfig")
        let malformedPrivacyManifestURL = rootURL.appendingPathComponent("MalformedPrivacyInfo.xcprivacy")
        let script = try sourceContent("Scripts/check_release_config.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(script.contains("PRIVACY_MANIFEST"))
        XCTAssertTrue(releaseChecklist.contains("check_release_config verifies PrivacyInfo.xcprivacy baseline before archive"))
        XCTAssertTrue(qaChecklist.contains("check_release_config verifies PrivacyInfo.xcprivacy baseline before archive"))
        XCTAssertTrue(coverage.contains("validates the PrivacyInfo.xcprivacy baseline before archive"))

        try FileManager.default.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.2.3
        FLYBY_CURRENT_PROJECT_VERSION = 42
        """.write(to: validConfigURL, atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>NSPrivacyAccessedAPITypes</key>
            <array>
                <dict>
                    <key>NSPrivacyAccessedAPIType</key>
                    <string>NSPrivacyAccessedAPICategoryFileTimestamp</string>
                    <key>NSPrivacyAccessedAPITypeReasons</key>
                    <array>
                        <string>C617.1</string>
                    </array>
                </dict>
            </array>
            <key>NSPrivacyCollectedDataTypes</key>
            <array>
                <dict/>
            </array>
            <key>NSPrivacyTracking</key>
            <true/>
            <key>NSPrivacyTrackingDomains</key>
            <array>
                <string>tracking.example.com</string>
            </array>
        </dict>
        </plist>
        """.write(to: malformedPrivacyManifestURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: [
                "CONFIG_FILE": validConfigURL.path,
                "PRIVACY_MANIFEST": malformedPrivacyManifestURL.path
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("PrivacyInfo.xcprivacy baseline is not ready."))
        XCTAssertTrue(result.output.contains("PrivacyInfo.xcprivacy must declare NSPrivacyAccessedAPICategoryUserDefaults with reason CA92.1"))
        XCTAssertTrue(result.output.contains("PrivacyInfo.xcprivacy :NSPrivacyTracking must be false"))
        XCTAssertTrue(result.output.contains("PrivacyInfo.xcprivacy :NSPrivacyTrackingDomains must be empty"))
        XCTAssertTrue(result.output.contains("PrivacyInfo.xcprivacy :NSPrivacyCollectedDataTypes must be empty"))
    }

    func testReleaseConfigReadinessScriptRejectsBundleIdentifierLabelsEndingWithHyphen() throws {
        let invalidConfigURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("TrailingHyphenBundleID.xcconfig")
        try FileManager.default.createDirectory(
            at: invalidConfigURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = app.flyby-
        FLYBY_DEVELOPMENT_TEAM = ABCD123456
        FLYBY_MARKETING_VERSION = 1.0
        FLYBY_CURRENT_PROJECT_VERSION = 1
        """.write(to: invalidConfigURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: ["CONFIG_FILE": invalidConfigURL.path]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER must be a reverse-DNS bundle identifier"))
    }

    func testReleaseConfigReadinessScriptIgnoresXcconfigInlineComments() throws {
        let commentedConfigURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("CommentedRelease.xcconfig")
        try FileManager.default.createDirectory(
            at: commentedConfigURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        FLYBY_PRODUCT_BUNDLE_IDENTIFIER = com.example.flyby // final App Store bundle id
        FLYBY_DEVELOPMENT_TEAM = ABCD123456 // Apple Developer Team ID
        FLYBY_MARKETING_VERSION = 1.2.3 // marketing version
        FLYBY_CURRENT_PROJECT_VERSION = 42 // build number
        """.write(to: commentedConfigURL, atomically: true, encoding: .utf8)

        let result = try runReleaseConfigCheck(
            arguments: ["--strict"],
            environment: ["CONFIG_FILE": commentedConfigURL.path]
        )

        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("Release config is ready for App Store archive."))
        XCTAssertTrue(result.output.contains("Bundle ID: com.example.flyby"))
        XCTAssertTrue(result.output.contains("Team ID: ABCD123456"))
        XCTAssertTrue(result.output.contains("Version: 1.2.3 (42)"))
    }

    func testAppIconAssetCatalogIsConfiguredForReleaseBuilds() throws {
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let contents = try sourceContent("Sources/FlyByApp/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json")
        let generator = try sourceContent("Scripts/generate_app_icon.py")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let checkResult = try runAppIconGeneratorCheck()

        XCTAssertTrue(project.contains("Sources/FlyByApp/Resources/Assets.xcassets"))
        XCTAssertTrue(project.contains("PBXResourcesBuildPhase"))
        XCTAssertTrue(project.contains("Assets.xcassets in Resources"))
        XCTAssertTrue(project.contains("ASSETCATALOG_COMPILER_APPICON_NAME = \"AppIcon\""))
        XCTAssertTrue(generator.contains("--check"))
        XCTAssertTrue(generator.contains("App icon asset catalog is up to date."))
        XCTAssertTrue(releaseGate.contains("python3 Scripts/generate_app_icon.py --check"))
        XCTAssertEqual(checkResult.status, 0)
        XCTAssertTrue(checkResult.output.contains("App icon asset catalog is up to date."))

        for filename in [
            "flyby-app-icon-16.png",
            "flyby-app-icon-32.png",
            "flyby-app-icon-64.png",
            "flyby-app-icon-128.png",
            "flyby-app-icon-256.png",
            "flyby-app-icon-512.png",
            "flyby-app-icon-1024.png"
        ] {
            XCTAssertTrue(contents.contains(filename), "Missing \(filename) in AppIcon Contents.json")
            XCTAssertTrue(
                FileManager.default.fileExists(
                    atPath: packageRoot()
                        .appendingPathComponent("Sources/FlyByApp/Resources/Assets.xcassets/AppIcon.appiconset")
                        .appendingPathComponent(filename)
                        .path
                ),
                "Missing \(filename) on disk"
            )
        }
    }

    func testPrivacyManifestDeclaresRequiredReasonAPIsAndShipsInAppResources() throws {
        let manifest = try NSDictionary(contentsOf: privacyManifestURL()).unwrap()
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let reviewNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((manifest["NSPrivacyTrackingDomains"] as? [String]) ?? [], [])
        XCTAssertEqual((manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]])?.count ?? 0, 0)

        let apiTypes = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let userDefaultsEntry = try XCTUnwrap(apiTypes.first {
            $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults"
        })
        let reasons = try XCTUnwrap(userDefaultsEntry["NSPrivacyAccessedAPITypeReasons"] as? [String])
        XCTAssertTrue(reasons.contains("CA92.1"))

        XCTAssertTrue(project.contains("Sources/FlyByApp/Resources/PrivacyInfo.xcprivacy"))
        XCTAssertTrue(project.contains("PrivacyInfo.xcprivacy in Resources"))
        XCTAssertTrue(reviewNotes.contains("PrivacyInfo.xcprivacy"))
        XCTAssertTrue(reviewNotes.contains("NSPrivacyAccessedAPICategoryUserDefaults"))
        XCTAssertTrue(qaChecklist.contains("PrivacyInfo.xcprivacy"))
    }

    func testPrivacyPolicyDraftIsPreparedForPublicHosting() throws {
        let privacyPolicy = try sourceContent("PRIVACY_POLICY.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(privacyPolicy.contains("# FlyBy Privacy Policy"))
        XCTAssertTrue(privacyPolicy.contains("FlyBy does not track you"))
        XCTAssertTrue(privacyPolicy.contains("FlyBy does not collect personal data"))
        XCTAssertTrue(privacyPolicy.contains("does not use analytics, advertising identifiers, or remote telemetry"))
        XCTAssertTrue(privacyPolicy.contains("local flight log"))
        XCTAssertTrue(privacyPolicy.contains("UserDefaults"))
        XCTAssertTrue(privacyPolicy.contains("localhost loopback"))
        XCTAssertTrue(privacyPolicy.contains("URL scheme"))
        XCTAssertTrue(privacyPolicy.contains("optional command-line bridge"))
        XCTAssertTrue(privacyPolicy.contains("fullscreen"))
        XCTAssertTrue(privacyPolicy.contains("screen sharing"))
        XCTAssertTrue(privacyPolicy.contains("Strict Safety"))
        XCTAssertTrue(privacyPolicy.contains("No camera, microphone, location, or contacts are requested"))
        XCTAssertTrue(privacyPolicy.contains("Watch Mode (Optional AI Session Folders)"))
        XCTAssertTrue(privacyPolicy.contains("never writes to those files and never transmits their contents"))

        XCTAssertTrue(appStoreSubmission.contains("Privacy policy draft: `PRIVACY_POLICY.md`"))
        XCTAssertTrue(releaseChecklist.contains("Publish `PRIVACY_POLICY.md`"))
        XCTAssertTrue(qaChecklist.contains("Privacy Policy URL points to the published `PRIVACY_POLICY.md` content"))
    }

    func testAppStorePrivacyAnswersArePreparedForConnectQuestionnaire() throws {
        let privacyAnswers = try sourceContent("APP_STORE_PRIVACY_ANSWERS.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")
        let reviewNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(privacyAnswers.contains("# FlyBy App Store Privacy Answers"))
        XCTAssertTrue(privacyAnswers.contains("Data Collection: No"))
        XCTAssertTrue(privacyAnswers.contains("Tracking: No"))
        XCTAssertTrue(privacyAnswers.contains("Third-Party Advertising: No"))
        XCTAssertTrue(privacyAnswers.contains("Analytics: No"))
        XCTAssertTrue(privacyAnswers.contains("Linked To User: No"))
        XCTAssertTrue(privacyAnswers.contains("UserDefaults"))
        XCTAssertTrue(privacyAnswers.contains("local preferences"))
        XCTAssertTrue(privacyAnswers.contains("local flight log"))
        XCTAssertTrue(privacyAnswers.contains("localhost loopback"))
        XCTAssertTrue(privacyAnswers.contains("optional CLI helper"))
        XCTAssertTrue(privacyAnswers.contains("PrivacyInfo.xcprivacy"))
        XCTAssertTrue(privacyAnswers.contains("PRIVACY_POLICY.md"))

        XCTAssertTrue(appStoreSubmission.contains("App Store privacy answers draft: `APP_STORE_PRIVACY_ANSWERS.md`"))
        XCTAssertTrue(releaseChecklist.contains("Complete the App Store privacy questionnaire using `APP_STORE_PRIVACY_ANSWERS.md`"))
        XCTAssertTrue(qaChecklist.contains("Confirm App Store privacy answers match `APP_STORE_PRIVACY_ANSWERS.md`"))
        XCTAssertTrue(coverage.contains("App Store privacy questionnaire answers are drafted in `APP_STORE_PRIVACY_ANSWERS.md`"))
        XCTAssertTrue(reviewNotes.contains("APP_STORE_PRIVACY_ANSWERS.md"))
    }

    func testAppStorePrivacyAnswersReadinessScriptChecksManifestAndDocs() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_privacy_answers.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let submissionGate = try sourceContent("Scripts/check_release_submission_ready.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(releaseGate.contains("Scripts/check_app_store_privacy_answers.sh"))
        XCTAssertTrue(submissionGate.contains("Scripts/check_app_store_privacy_answers.sh"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_app_store_privacy_answers.sh"))
        XCTAssertTrue(qaChecklist.contains("Scripts/check_app_store_privacy_answers.sh"))
        XCTAssertTrue(coverage.contains("check_app_store_privacy_answers.sh"))
        XCTAssertTrue(appStoreSubmission.contains("Scripts/check_app_store_privacy_answers.sh"))

        guard FileManager.default.fileExists(atPath: scriptURL.path) else {
            return
        }

        let script = try sourceContent("Scripts/check_app_store_privacy_answers.sh")
        XCTAssertTrue(script.contains("PRIVACY_ANSWERS_FILE"))
        XCTAssertTrue(script.contains("PRIVACY_MANIFEST"))
        XCTAssertTrue(script.contains("APP_STORE_SUBMISSION.md"))
        XCTAssertTrue(script.contains("PRIVACY_POLICY.md"))
        XCTAssertTrue(script.contains("NSPrivacyTracking"))
        XCTAssertTrue(script.contains("NSPrivacyCollectedDataTypes"))
        XCTAssertTrue(script.contains("NSPrivacyAccessedAPICategoryUserDefaults"))
        XCTAssertTrue(script.contains("CA92.1"))

        let result = try runAppStorePrivacyAnswersCheck()
        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("App Store privacy answers are structurally ready."))
    }

    func testAppStorePrivacyAnswersReadinessScriptRejectsMissingRequiredAnswers() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_privacy_answers.sh")
        guard FileManager.default.fileExists(atPath: scriptURL.path) else {
            return
        }

        let answersURL = packageRoot()
            .appendingPathComponent(".build/privacy-answer-fixtures/MissingPrivacyAnswers.md")
        try? FileManager.default.removeItem(at: answersURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: answersURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Privacy Answers

        ## Summary Answers

        - Tracking: No
        - Third-Party Advertising: No
        - Analytics: No

        ## Local-Only Data

        FlyBy stores local preferences and today's flight log with UserDefaults.
        """.write(to: answersURL, atomically: true, encoding: .utf8)

        let result = try runAppStorePrivacyAnswersCheck(answersFile: answersURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Store privacy answers are structurally incomplete."))
        XCTAssertTrue(result.output.contains("Missing required privacy answer text: Data Collection: No"))
        XCTAssertTrue(result.output.contains("Missing required privacy answer text: PrivacyInfo.xcprivacy"))
    }

    func testAppStorePrivacyAnswersReadinessScriptRejectsContradictorySummaryAnswers() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_privacy_answers.sh")
        guard FileManager.default.fileExists(atPath: scriptURL.path) else {
            return
        }

        let answersURL = packageRoot()
            .appendingPathComponent(".build/privacy-answer-fixtures/ContradictoryPrivacyAnswers.md")
        try? FileManager.default.removeItem(at: answersURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: answersURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Privacy Answers

        ## Summary Answers

        - Data Collection: Yes
        - Tracking: Yes
        - Third-Party Advertising: Yes
        - Analytics: Yes
        - Linked To User: Yes

        Legacy copy that should not override the field values:
        Data Collection: No
        Tracking: No
        Third-Party Advertising: No
        Analytics: No
        Linked To User: No

        ## Data Collection Detail

        FlyBy has no backend service. The localhost trigger engine listens on localhost loopback only. The optional CLI helper only sends a user-invoked request to the local FlyBy listener.

        ## Local-Only Data

        FlyBy stores local preferences and today's flight log with UserDefaults. These values remain on the user's Mac.

        ## Privacy Manifest Alignment

        PrivacyInfo.xcprivacy declares no tracking, no tracking domains, no collected data types, and UserDefaults reason CA92.1.

        PRIVACY_POLICY.md should match these answers.
        """.write(to: answersURL, atomically: true, encoding: .utf8)

        let result = try runAppStorePrivacyAnswersCheck(answersFile: answersURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Data Collection must be No"))
        XCTAssertTrue(result.output.contains("Tracking must be No"))
        XCTAssertTrue(result.output.contains("Third-Party Advertising must be No"))
        XCTAssertTrue(result.output.contains("Analytics must be No"))
        XCTAssertTrue(result.output.contains("Linked To User must be No"))
    }

    func testMenuBarLabelIsPlainTemplateIconWithoutUnreadDot() throws {
        let panel = try sourceContent("Sources/FlyByApp/Menu/MenuBarPanelController.swift")

        // A native template image button (so the status item shows the system's
        // accent highlight on click, like other menu-bar items).
        XCTAssertTrue(panel.contains("button.image = image"))
        XCTAssertTrue(panel.contains("systemSymbolName: \"paperplane.fill\""))
        XCTAssertTrue(panel.contains("image?.isTemplate = true"))
        // The unread dot was removed — a plain icon with no corner dot. Guard it
        // stays gone (do not reintroduce the unread indicator).
        XCTAssertFalse(panel.contains("class UnreadDotView"))
        XCTAssertFalse(panel.contains("$hasUnread"))
    }

    func testHeaderChromeHasNoStatusBallOrMonitoringToggle() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")

        // The header status ball + monitoring toggle were removed: "pause flights"
        // is covered by Do Not Disturb in Settings, and the always-"Ready" chip
        // carried no real signal. Guard the header chrome stays clean (brand /
        // gear / power only) and the toggle does not creep back in.
        XCTAssertFalse(menu.contains("center.isMonitoring.toggle()"))
        XCTAssertFalse(menu.contains("productStatusTitleKey"))
        XCTAssertFalse(menu.contains("headerStatus.accessibilityLabel"))
        XCTAssertFalse(menu.contains(".help(monitoringToggleHelp)"))
        XCTAssertFalse(menu.contains("private var monitoringToggleHelp"))
    }

    func testConceptOneFooterNavigationReplacesEqualConsoleTabs() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertFalse(menu.contains(".pickerStyle(.segmented)"))
        XCTAssertFalse(menu.contains("menu.tab.picker.label"))
        XCTAssertTrue(menu.contains("private struct ConceptFooterNavigation"))
        XCTAssertTrue(menu.contains("FooterNavButton("))
        XCTAssertTrue(menu.contains("(.timer, \"menu.nav.timer\", \"timer\")"))
        XCTAssertTrue(menu.contains("(.hooks, \"menu.nav.connect\", \"link\")"))
        XCTAssertTrue(menu.contains("(.history, \"menu.nav.history\", \"clock\")"))
        XCTAssertTrue(menu.contains("private var selectedTab: ConsoleTab"))
        XCTAssertTrue(menu.contains("isSelected: selectedTab == item.tab"))
        XCTAssertFalse(menu.contains("isSelected: center.consoleState.activeTab == item.tab"))
        XCTAssertFalse(menu.contains("ConsoleSettingsTab"))
        XCTAssertTrue(menu.contains("SettingsWindowController.shared.show()"))
        XCTAssertFalse(menu.contains("usesLocalScreenHeader"))
        XCTAssertFalse(menu.contains("showsRunningTimerNavigation"))
        XCTAssertTrue(catalog.contains("\"menu.nav.history\""))
        XCTAssertTrue(catalog.contains("\"menu.nav.connect\""))
        XCTAssertTrue(catalog.contains("\"menu.nav.settings\""))
        XCTAssertTrue(qaChecklist.contains("Concept 1 footer navigation opens Timer, Connect, and History without restoring the five-tab picker"))
        XCTAssertTrue(releaseChecklist.contains("Concept 1 footer navigation replaces the equal-weight console tab picker"))
    }

    func testRunningShellVisualBaselineUsesFlyingHeaderConnectShortcutAndCompactPopover() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let presenter = try sourceContent("Sources/FlyByApp/Menu/MenuBarPanelPresenter.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(presenter.contains("private let conceptPopoverWidth: CGFloat = 420"))
        XCTAssertFalse(presenter.contains("private let conceptPopoverWidth: CGFloat = 380"))

        XCTAssertTrue(menu.contains(".frame(maxWidth: .infinity, minHeight: ConceptPanelMetrics.contentHeight, maxHeight: ConceptPanelMetrics.contentHeight, alignment: contentAlignment)"))
        XCTAssertTrue(menu.contains("private var contentAlignment: Alignment"))
        XCTAssertTrue(menu.contains("private var contentAlignment: Alignment { .topLeading }"))
        XCTAssertTrue(menu.contains("static let contentHeight: CGFloat = 526"))
        XCTAssertFalse(menu.contains("static let contentHeight: CGFloat = 531"))
        XCTAssertFalse(menu.contains("static let contentHeight: CGFloat = 500"))
        XCTAssertTrue(menu.contains("static let shellCornerRadius: CGFloat = 22"))
        XCTAssertTrue(menu.contains(".compositingGroup()"))
        XCTAssertTrue(menu.contains(".shadow(color: Color.black.opacity(0.10), radius: 18, x: 0, y: 8)"))
        XCTAssertTrue(presenter.contains("panel.hasShadow = false"))
        XCTAssertFalse(presenter.contains("panel.hasShadow = true"))
        XCTAssertTrue(presenter.contains("override var isOpaque: Bool { false }"))
        XCTAssertTrue(presenter.contains("private func configureTransparentBacking()"))
        XCTAssertTrue(presenter.contains("layer.backgroundColor = NSColor.clear.cgColor"))
        // The NSHostingView layer mask was removed: a CAShapeLayer mask on the
        // host desynchronized visible pixels from clickable controls (the header
        // gear/power rendered but were unclickable). The SwiftUI shell already
        // draws & clips the rounded popover shape, so no AppKit mask is needed.
        // Guard that the mask stays gone (do not reintroduce it).
        XCTAssertTrue(presenter.contains("layer.mask = nil"))
        XCTAssertFalse(presenter.contains("popoverMaskLayer"))
        XCTAssertFalse(presenter.contains("updatePopoverShapeMask()"))
        XCTAssertFalse(presenter.contains("private enum ConceptPanelMaskMetrics"))
        XCTAssertFalse(menu.contains("case .hooks:\n            return 437"))
        XCTAssertTrue(menu.contains(".font(.system(size: 27, weight: .regular))"))
        XCTAssertTrue(menu.contains("Color.primary.opacity(0.66)"))
        XCTAssertFalse(menu.contains(".font(.system(size: 25, weight: .semibold))"))
        XCTAssertTrue(menu.contains(".font(.system(size: 20, weight: .semibold))"))
        XCTAssertTrue(menu.contains(".padding(.leading, 6)"))
        XCTAssertTrue(menu.contains(".font(.system(size: 20, weight: .regular))"))
        XCTAssertTrue(menu.contains("if center.isTimerRunning && center.consoleState.activeTab == .timer"))
        XCTAssertTrue(menu.contains("center.setConsoleTab(.hooks)"))
        XCTAssertTrue(menu.contains("Image(systemName: \"paperplane\")"))
        XCTAssertTrue(menu.contains("private var visibleItems: [(tab: ConsoleTab, titleKey: String, systemImage: String)]"))
        XCTAssertTrue(menu.contains("center.isTimerRunning && center.consoleState.activeTab == .timer && item.tab == .hooks"))

        XCTAssertTrue(catalog.contains("\"menu.status.flying\": LocalizedText(zh: \"飞行中\", en: \"Flying\")"))

        XCTAssertTrue(qaChecklist.contains("Running shell baseline shows the Flying status pill, hides Connect from the Timer footer, and keeps Connect reachable from the header paper plane."))
        XCTAssertTrue(qaChecklist.contains("Task 4 timer idle and running layouts are finalized with FlightPreviewBanner baselines, centered running label/time, remaining copy, note, red Stop, and Edit Label popover while preserving timer actions."))
        XCTAssertTrue(releaseChecklist.contains("Running shell baseline keeps Connect reachable from the header paper plane without showing it in the quiet Timer footer."))
        XCTAssertTrue(releaseChecklist.contains("Task 4 timer idle and running layouts are finalized with FlightPreviewBanner baselines, centered running label/time, remaining copy, note, red Stop, and Edit Label popover while preserving timer actions."))
    }

    func testConceptOneHeaderHasNoOverflowMenu() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        // Concept 1 keeps the top-right gear and power controls without an overflow menu.
        XCTAssertFalse(menu.contains("ellipsis.circle"))
        XCTAssertFalse(menu.contains("menu.more.tools"))
        XCTAssertTrue(menu.contains("Image(systemName: \"gearshape\")"))
        XCTAssertTrue(menu.contains("Image(systemName: \"power\")"))
        XCTAssertTrue(menu.contains("menu.quit"))
        XCTAssertTrue(qaChecklist.contains("header has no overflow \"More\" menu"))
        XCTAssertTrue(releaseChecklist.contains("header has no overflow \"More\" menu"))
    }

    func testConceptOneVisualRefinementUsesLocalizedProductCopy() throws {
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(catalog.contains("\"menu.nav.history\": LocalizedText(zh: \"历史\", en: \"History\")"))
        XCTAssertTrue(catalog.contains("\"menu.nav.connect\": LocalizedText(zh: \"接入\", en: \"Connect\")"))
        XCTAssertTrue(catalog.contains("\"menu.nav.settings\": LocalizedText(zh: \"设置\", en: \"Settings\")"))
        XCTAssertTrue(catalog.contains("\"timer.flying.title\": LocalizedText(zh: \"飞行计时器\", en: \"Flying Timer\")"))
        XCTAssertTrue(catalog.contains("\"timer.label.title\": LocalizedText(zh: \"标签\", en: \"Label\")"))
        XCTAssertTrue(catalog.contains("\"timer.preview.default\": LocalizedText(zh: \"专注\", en: \"Deep work\")"))
        XCTAssertTrue(catalog.contains("\"timer.pomodoro.label\": LocalizedText(zh: \"番茄钟\", en: \"Pomodoro\")"))
        XCTAssertTrue(catalog.contains("\"timer.start.flying\": LocalizedText(zh: \"开始飞行计时\", en: \"Start Flying Timer\")"))
        XCTAssertTrue(catalog.contains("\"timer.testFlight\": LocalizedText(zh: \"发送测试飞行\", en: \"Send Test Flight\")"))
        XCTAssertTrue(qaChecklist.contains("Concept 1 refined menu uses localized (中文/English) product copy on the primary timer surface"))
        XCTAssertTrue(releaseChecklist.contains("Concept 1 refined menu uses localized (中文/English) product copy on the primary timer surface"))
    }

    func testConceptOneSecondPassUsesWiderWarmGlassShell() throws {
        let presenter = try sourceContent("Sources/FlyByApp/Menu/MenuBarPanelPresenter.swift")
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(presenter.contains("contentRect: NSRect(x: 0, y: 0, width: conceptPopoverWidth, height: 200)"))
        XCTAssertTrue(presenter.contains(".frame(width: conceptPopoverWidth)"))
        XCTAssertTrue(presenter.contains("let width = conceptPopoverWidth"))
        XCTAssertFalse(presenter.contains("width: 360"))
        XCTAssertTrue(menu.contains("private struct ConceptPopoverArrow"))
        XCTAssertTrue(menu.contains("ConceptPopoverArrow()"))
        XCTAssertTrue(menu.contains("VStack(spacing: -3)"))
        XCTAssertTrue(menu.contains("ZStack {"))
        XCTAssertTrue(menu.contains(".frame(width: 32, height: 15)"))
        XCTAssertFalse(menu.contains(".fill(.regularMaterial)"))
        XCTAssertTrue(menu.contains("Color(red: 1.000, green: 0.990, blue: 0.972)"))
        XCTAssertTrue(menu.contains("Color(red: 0.998, green: 0.974, blue: 0.946)"))
        XCTAssertFalse(menu.contains("Color(red: 1.000, green: 0.982, blue: 0.948).opacity(0.92)"))
        XCTAssertFalse(menu.contains("Color(red: 0.996, green: 0.956, blue: 0.918).opacity(0.86)"))
        XCTAssertTrue(qaChecklist.contains("Concept 1 second pass uses a wider, warmer white/glass menu shell"))
        XCTAssertTrue(releaseChecklist.contains("Concept 1 second pass uses a wider, warmer white/glass menu shell"))
    }

    func testPanelVisualCalibrationScriptDocumentsConceptScreenshotDeltas() throws {
        let script = try sourceContent("Scripts/visual_calibrate_panel.py")

        XCTAssertTrue(script.contains("REGIONS"))
        XCTAssertTrue(script.contains("HISTORY_ELEMENTS"))
        XCTAssertTrue(script.contains("ELEMENT_BOXES"))
        XCTAssertTrue(script.contains("\"history\""))
        XCTAssertTrue(script.contains("\"timer\""))
        XCTAssertTrue(script.contains("\"connect\""))
        XCTAssertTrue(script.contains("ElementBox(29, \"303\", 116.4, 438, 50, 31, \"purple\")"))
        XCTAssertTrue(script.contains("ElementBox(42, \"history label\", 327, 647.8, 31, 18, \"green\")"))
        XCTAssertTrue(script.contains("delta_e"))
        XCTAssertTrue(script.contains("r_minus_b"))
        XCTAssertTrue(script.contains("panel_bounds"))
        XCTAssertTrue(script.contains("resolve_panel_bounds"))
        XCTAssertTrue(script.contains("parse_bounds"))
        XCTAssertTrue(script.contains("make_contact_sheet"))
        XCTAssertTrue(script.contains("make_overlay_artifacts"))
        XCTAssertTrue(script.contains("draw_element_boxes"))
        XCTAssertTrue(script.contains("element_delta_rows"))
        XCTAssertTrue(script.contains("make_element_sheet"))
        XCTAssertTrue(script.contains("region_delta_rows"))
        XCTAssertTrue(script.contains("-figma-app-blend.png"))
        XCTAssertTrue(script.contains("-figma-app-diff.png"))
        XCTAssertTrue(script.contains("-app-element-overlay.png"))
        XCTAssertTrue(script.contains("-figma-element-overlay.png"))
        XCTAssertTrue(script.contains("-figma-app-element-blend.png"))
        XCTAssertTrue(script.contains("-figma-app-element-diff.png"))
        XCTAssertTrue(script.contains("-element-comparison-sheet.png"))
        XCTAssertTrue(script.contains("mean_abs_rgb_delta"))
        XCTAssertTrue(script.contains("rms_rgb_delta"))
        XCTAssertTrue(script.contains("--target-width"))
        XCTAssertTrue(script.contains("--actual-history-bounds"))
        XCTAssertTrue(script.contains("--concept-history-bounds"))
        XCTAssertTrue(script.contains("visual-calibration-report.md"))
        XCTAssertTrue(script.contains("visual-calibration.json"))
        XCTAssertTrue(script.contains("--actual-history"))
        XCTAssertTrue(script.contains("--concept-history"))
        XCTAssertTrue(script.contains("--output-dir"))
    }

    func testConceptOneTimerVisualRefreshPreservesTimerActions() throws {
        let timer = try sourceContent("Sources/FlyByApp/Console/ConsoleTimerTab.swift")
        let preview = try sourceContent("Sources/FlyByApp/Components/FlightPreviewBanner.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")

        XCTAssertTrue(preview.contains("struct FlightPreviewBanner: View"))
        XCTAssertTrue(timer.contains("FlightPreviewBanner(label: timerDisplayLabel, compact: true)"))
        XCTAssertTrue(timer.contains("FlightPreviewBanner(label: timerDisplayLabel, showRibbon: false)"))
        XCTAssertFalse(timer.contains("TimerFlightPreview"))
        XCTAssertTrue(timer.contains("center.resetTimerToConceptDefaultIfIdle()"))
        XCTAssertTrue(timer.contains(".onAppear"))
        XCTAssertTrue(timer.contains("center.setTimerFocusMinutes(minutes)"))
        XCTAssertFalse(timer.contains("center.startSimpleTimer(minutes: minutes)"))
        XCTAssertTrue(timer.contains("center.startConfiguredTimer()"))
        XCTAssertTrue(timer.contains("center.stopTimer()"))
        XCTAssertTrue(timer.contains("center.setTimerPomodoro($0)"))
        XCTAssertTrue(timer.contains("center.setTimerCustomLabel($0)"))
        XCTAssertTrue(timer.contains("center.launchWebhookTest()"))
        XCTAssertTrue(center.contains("func startSimpleTimer(minutes: Int)"))
        XCTAssertTrue(center.contains("func startConfiguredTimer()"))
        XCTAssertTrue(center.contains("func stopTimer()"))
        XCTAssertTrue(center.contains("func resetTimerToConceptDefaultIfIdle()"))
        XCTAssertTrue(center.contains("settings.focusMinutes = 25"))
        XCTAssertTrue(center.contains("settings.pomodoro = false"))
        XCTAssertTrue(center.contains("guard !isTimerRunning else { return }"))
        XCTAssertTrue(center.contains("func setTimerPomodoro(_ enabled: Bool)"))
        XCTAssertTrue(center.contains("func setTimerCustomLabel(_ raw: String)"))
        XCTAssertTrue(center.contains("func launchWebhookTest()"))
        XCTAssertTrue(catalog.contains("\"timer.start.flying\""))
        XCTAssertTrue(catalog.contains("\"timer.preview.default\""))
    }

    func testConceptOneTimerVisualRefinementDemotesFormChrome() throws {
        let timer = try sourceContent("Sources/FlyByApp/Console/ConsoleTimerTab.swift")
        let glassControls = try sourceContent("Sources/FlyByApp/Components/GlassMenuControls.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(timer.contains("@State private var showsCustomDurationControls = false"))
        XCTAssertTrue(timer.contains("private struct ConceptLabelField"))
        XCTAssertTrue(timer.contains("fallbackText: LocalizationCatalog.text(\"timer.preview.default\", for: center.resolvedLanguage)"))
        XCTAssertTrue(timer.contains("private var visibleText: Binding<String>"))
        XCTAssertTrue(timer.contains(".padding(.horizontal, 20)"))
        XCTAssertTrue(timer.contains("VStack(alignment: .leading, spacing: 0)"))
        XCTAssertFalse(timer.contains(".frame(height: 33)"))
        XCTAssertTrue(timer.contains(".frame(height: 24)"))
        XCTAssertTrue(timer.contains(".frame(height: 16)"))
        XCTAssertTrue(timer.contains(".frame(height: 17)"))
        XCTAssertTrue(timer.contains(".frame(height: 20)"))
        XCTAssertFalse(timer.contains(".frame(height: 2)"))
        XCTAssertFalse(timer.contains(".frame(height: 34)"))
        XCTAssertTrue(timer.contains("VStack(alignment: .leading, spacing: 7)"))
        XCTAssertTrue(timer.contains(".font(.system(size: 16.5, weight: .regular))"))
        XCTAssertTrue(timer.contains(".font(.system(size: 52, weight: .regular, design: .rounded))"))
        XCTAssertFalse(timer.contains(".font(.system(size: 18, weight: .semibold))"))
        XCTAssertFalse(timer.contains(".font(.system(size: 68, weight: .regular, design: .rounded))"))
        XCTAssertTrue(timer.contains(".frame(maxWidth: .infinity, alignment: .center)"))
        XCTAssertTrue(timer.contains("private struct PresetDurationButton"))
        XCTAssertTrue(timer.contains(".frame(height: 40)"))
        XCTAssertTrue(timer.contains("private struct ConceptPomodoroToggleStyle"))
        XCTAssertTrue(timer.contains("private struct ConceptPomodoroSwitch"))
        XCTAssertTrue(timer.contains(".toggleStyle(ConceptPomodoroToggleStyle())"))
        XCTAssertFalse(timer.contains(".toggleStyle(.switch)"))
        XCTAssertFalse(timer.contains(".scaleEffect(1.08, anchor: .trailing)"))
        XCTAssertTrue(timer.contains("Color(red: 0.965, green: 0.940, blue: 0.910).opacity(0.60)"))
        XCTAssertTrue(timer.contains("Color(red: 0.575, green: 0.590, blue: 0.940)"))
        XCTAssertTrue(timer.contains("Color(red: 0.485, green: 0.505, blue: 0.870)"))
        XCTAssertTrue(timer.contains(".padding(.trailing, 4)"))
        XCTAssertTrue(timer.contains(".padding(.horizontal, 4)"))
        XCTAssertTrue(timer.contains("Color(red: 0.948, green: 0.922, blue: 0.885)"))
        XCTAssertTrue(timer.contains("Color(red: 0.980, green: 0.956, blue: 0.924)"))
        XCTAssertTrue(timer.contains(".stroke(Color.white.opacity(0.46), lineWidth: 1)"))
        XCTAssertTrue(timer.contains(".stroke(Color.black.opacity(0.10), lineWidth: 0.8)"))
        XCTAssertTrue(timer.contains("Color(red: 1.000, green: 0.998, blue: 0.994)"))
        XCTAssertTrue(timer.contains("Color(red: 0.988, green: 0.978, blue: 0.960)"))
        XCTAssertTrue(timer.contains(".frame(width: 52, height: 28)"))
        XCTAssertTrue(timer.contains(".frame(width: 24, height: 24)"))
        XCTAssertTrue(timer.contains("private struct ConceptDurationEditor"))
        XCTAssertTrue(timer.contains(".popover(isPresented: $showsCustomDurationControls"))
        XCTAssertFalse(timer.contains("Image(systemName: \"slider.horizontal.3\")"))
        XCTAssertFalse(timer.contains("private struct ConceptDurationStepperDisclosure"))
        XCTAssertTrue(timer.contains(".buttonStyle(GlassPrimaryButtonStyle())"))
        XCTAssertTrue(timer.contains(".buttonStyle(GlassSecondaryButtonStyle())"))
        XCTAssertTrue(timer.contains(".buttonStyle(GlassDestructiveButtonStyle())"))
        XCTAssertFalse(timer.contains("private struct ConceptPrimaryTimerButtonStyle"))
        XCTAssertFalse(timer.contains("private struct ConceptSecondaryTimerButtonStyle"))
        XCTAssertFalse(timer.contains("private struct ConceptStopTimerButtonStyle"))
        XCTAssertTrue(glassControls.contains("struct GlassPrimaryButtonStyle"))
        XCTAssertTrue(glassControls.contains(".font(.system(size: 16, weight: .semibold))"))
        XCTAssertTrue(glassControls.contains(".padding(.vertical, 12)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.515, green: 0.540, blue: 0.940)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.405, green: 0.435, blue: 0.860)"))
        XCTAssertTrue(glassControls.contains("Color.white.opacity(0.10)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.white.opacity(0.42), lineWidth: 1)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.black.opacity(0.070), lineWidth: 0.8)"))
        XCTAssertTrue(glassControls.contains("struct GlassSecondaryButtonStyle"))
        XCTAssertTrue(glassControls.contains("struct GlassDestructiveButtonStyle"))
        XCTAssertTrue(timer.contains("center.setTimerFocusMinutes(minutes)"))
        XCTAssertFalse(timer.contains("center.startSimpleTimer(minutes: minutes)"))
        XCTAssertTrue(timer.contains("center.startConfiguredTimer()"))
        XCTAssertTrue(timer.contains("center.setTimerFocusMinutes($0)"))
        XCTAssertTrue(timer.contains("center.setTimerBreakMinutes($0)"))
        XCTAssertTrue(timer.contains("center.launchWebhookTest()"))
        XCTAssertTrue(timer.contains("LocalizationCatalog.text(\"timer.flying.title\""))
        XCTAssertTrue(timer.contains("LocalizationCatalog.text(\"timer.testFlight\""))
        XCTAssertTrue(timer.contains(".accessibilityLabel(LocalizationCatalog.text(\"timer.pomodoro.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(qaChecklist.contains("Concept 1 one-to-one timer keeps the default screen clean"))
        XCTAssertTrue(qaChecklist.contains("Concept 1 third pass opens the idle Timer menu in the approved 25-minute visual state"))
        XCTAssertTrue(releaseChecklist.contains("Concept 1 one-to-one timer keeps the default screen clean"))
        XCTAssertTrue(releaseChecklist.contains("Concept 1 third pass opens the idle Timer menu in the approved 25-minute visual state"))
    }

    func testTaskFourTimerIdleAndRunningVisualBodyIsFinalized() throws {
        let timer = try sourceContent("Sources/FlyByApp/Console/ConsoleTimerTab.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(timer.contains("@State private var showsRunningLabelEditor = false"))
        XCTAssertTrue(timer.contains("VStack(alignment: .center, spacing: 10)"))
        XCTAssertTrue(timer.contains("FlightPreviewBanner(label: timerDisplayLabel, compact: true)"))
        XCTAssertTrue(timer.contains("Text(timerDisplayLabel)"))
        XCTAssertTrue(timer.contains(".font(.system(size: 22, weight: .regular))"))
        XCTAssertTrue(timer.contains(".minimumScaleFactor(0.72)"))
        XCTAssertTrue(timer.contains(".font(.system(size: 62, weight: .regular, design: .rounded))"))
        XCTAssertTrue(timer.contains("ProgressView(value: timerProgress)"))
        XCTAssertTrue(timer.contains(".tint(Color.flybyAccent)"))
        XCTAssertTrue(timer.contains("LocalizationCatalog.format(\"timer.remaining\", for: center.resolvedLanguage, formatted(center.timerRemaining))"))
        XCTAssertTrue(timer.contains("LocalizationCatalog.text(\"timer.running.note\", for: center.resolvedLanguage)"))
        XCTAssertTrue(timer.contains("LocalizationCatalog.text(\"timer.editLabel\", for: center.resolvedLanguage)"))
        XCTAssertTrue(timer.contains(".popover(isPresented: $showsRunningLabelEditor"))
        XCTAssertTrue(timer.contains("ConceptLabelField("))
        XCTAssertTrue(timer.contains("set: { center.setRunningTimerCustomLabel($0) }"))
        XCTAssertTrue(timer.contains("center.setRunningTimerCustomLabel(\"\")"))
        XCTAssertTrue(timer.contains("center.setTimerCustomLabel(\"\")"))
        XCTAssertTrue(timer.contains(".buttonStyle(GlassDestructiveButtonStyle())"))
        XCTAssertTrue(timer.contains(".font(.system(size: 16.5, weight: .regular))"))
        XCTAssertTrue(timer.contains(".font(.system(size: 62, weight: .regular, design: .rounded))"))
        XCTAssertTrue(timer.contains(".font(.system(size: 52, weight: .regular, design: .rounded))"))
        XCTAssertFalse(timer.contains(".font(.system(size: 18, weight: .semibold))"))
        XCTAssertFalse(timer.contains(".font(.system(size: 68, weight: .regular, design: .rounded))"))

        XCTAssertTrue(center.contains("func setRunningTimerCustomLabel(_ raw: String)"))
        XCTAssertTrue(center.contains("let normalized = normalizedTimerCustomLabel(raw)"))
        XCTAssertTrue(center.contains("timerSettings.customLabel = normalized"))
        XCTAssertTrue(center.contains("if flightTimer.isRunning && flightTimer.settings.customLabel != normalized"))
        XCTAssertTrue(center.contains("flightTimer.settings.customLabel = normalized"))
        XCTAssertTrue(center.contains("flightTimer.settings.customLabel?.trimmingCharacters(in: .whitespacesAndNewlines)"))

        XCTAssertTrue(catalog.contains("\"timer.remaining\": LocalizedText(zh: \"剩余 %@\", en: \"%@ remaining\")"))
        XCTAssertTrue(catalog.contains("\"timer.running.note\": LocalizedText(zh: \"到点会飞出一架纸飞机。\", en: \"A paper plane will fly when time is up.\")"))
        XCTAssertTrue(catalog.contains("\"timer.editLabel\": LocalizedText(zh: \"编辑标签\", en: \"Edit Label\")"))
        XCTAssertTrue(catalog.contains("\"timer.stop\": LocalizedText(zh: \"停止\", en: \"Stop\")"))

        XCTAssertTrue(qaChecklist.contains("Task 4 timer idle and running layouts are finalized with FlightPreviewBanner baselines, centered running label/time, remaining copy, note, red Stop, and Edit Label popover while preserving timer actions."))
        XCTAssertFalse(qaChecklist.contains("Running timer body/layout remains Task 4"))
        XCTAssertTrue(releaseChecklist.contains("Task 4 timer idle and running layouts are finalized with FlightPreviewBanner baselines, centered running label/time, remaining copy, note, red Stop, and Edit Label popover while preserving timer actions."))
        XCTAssertFalse(releaseChecklist.contains("Running timer body/layout remains Task 4"))
    }

    func testConceptOneAircraftPreviewUsesPlaneTrailAndRibbonPieces() throws {
        let timer = try sourceContent("Sources/FlyByApp/Console/ConsoleTimerTab.swift")
        let preview = try sourceContent("Sources/FlyByApp/Components/FlightPreviewBanner.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(preview.contains("struct FlightPreviewBanner: View"))
        XCTAssertTrue(preview.contains("private struct FlightPreviewMotionTrail"))
        XCTAssertTrue(preview.contains("private struct FlightPreviewMountainLayer"))
        XCTAssertTrue(preview.contains("private struct FlightPreviewArcTrail"))
        XCTAssertTrue(preview.contains("private struct PaperPlaneMark"))
        XCTAssertTrue(preview.contains("private struct FlightRibbonTag"))
        XCTAssertTrue(preview.contains("private struct FlightRibbonShape"))
        XCTAssertTrue(preview.contains(".frame(width: compact ? 206 : (showRibbon ? 244 : 220), height: compact ? 54 : (showRibbon ? 68 : 54))"))
        XCTAssertTrue(preview.contains(".frame(width: compact ? 104 : (showRibbon ? 132 : 108), height: compact ? 63 : (showRibbon ? 80 : 65))"))
        XCTAssertTrue(preview.contains(".frame(width: compact ? 150 : 156, height: compact ? 42 : 46)"))
        XCTAssertTrue(preview.contains(".frame(height: compact ? 118 : 146)"))
        XCTAssertTrue(preview.contains("Ellipse()"))
        XCTAssertTrue(preview.contains(".shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 6)"))
        XCTAssertTrue(preview.contains("LinearGradient("))
        XCTAssertTrue(preview.contains(".accessibilityElement(children: .ignore)"))
        XCTAssertTrue(preview.contains(".accessibilityLabel(label)"))
        XCTAssertFalse(timer.contains("private struct PaperPlaneMark"))
        XCTAssertFalse(timer.contains("private struct FlightRibbonTag"))
        XCTAssertFalse(timer.contains("private struct FlightRibbonShape"))
        XCTAssertTrue(qaChecklist.contains("Concept 1 aircraft preview shows a larger paper plane"))
    }

    func testFlightPreviewBannerDocumentsPlannedNormalAndCompactBaseline() throws {
        let preview = try sourceContent("Sources/FlyByApp/Components/FlightPreviewBanner.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(preview.contains(".frame(width: compact ? 206 : (showRibbon ? 244 : 220), height: compact ? 54 : (showRibbon ? 68 : 54))"))
        XCTAssertTrue(preview.contains(".frame(width: compact ? 104 : (showRibbon ? 132 : 108), height: compact ? 63 : (showRibbon ? 80 : 65))"))
        XCTAssertTrue(preview.contains(".frame(width: compact ? 150 : 156, height: compact ? 42 : 46)"))
        XCTAssertTrue(preview.contains(".frame(height: compact ? 118 : 146)"))
        XCTAssertTrue(qaChecklist.contains("FlightPreviewBanner extraction intentionally adopts the planned normal 110-point and compact 96-point banner baseline for the upcoming Task 4 timer layouts."))
    }

    func testConsoleLogSourceBadgesUseToolAccentProfiles() throws {
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(row.contains("private var sourceColor: Color"))
        XCTAssertTrue(row.contains("(sourceAccentColorOverride ?? log.sourceAccentColor).map(Color.init) ?? .secondary"))
        XCTAssertTrue(row.contains(".foregroundStyle(sourceColor)"))
        XCTAssertFalse(row.contains("Text(log.source.displayName)\n                        .font(.system(size: 9, weight: .medium, design: .monospaced))\n                        .foregroundStyle(.secondary)"))
        XCTAssertTrue(qaChecklist.contains("console source badges"))
    }

    func testConsoleLaunchButtonsExposePrototypeTooltipsAndAccessibilityLabels() throws {
        let control = try sourceContent("Sources/FlyByApp/Console/ConsoleControlTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(control.contains(".help(LocalizationCatalog.text(\"console.control.aircraft.plane.help\", for: center.resolvedLanguage))"))
        XCTAssertTrue(control.contains(".help(LocalizationCatalog.text(\"console.control.aircraft.rocket.help\", for: center.resolvedLanguage))"))
        XCTAssertFalse(control.contains("console.control.aircraft.ufo"))
        XCTAssertTrue(control.contains(".buttonStyle(.bordered)"))
        XCTAssertTrue(control.contains("console.control.aircraft.a11yLabel"))
        XCTAssertTrue(qaChecklist.contains("launch aircraft buttons expose tooltips and accessibility labels"))
        XCTAssertTrue(releaseChecklist.contains("launch aircraft buttons expose tooltips and accessibility labels"))
    }

    func testConsoleStatsUsesProductCopyInsteadOfStorefrontPricingCopy() throws {
        let stats = try sourceContent("Sources/FlyByApp/Console/ConsoleStatsTab.swift")

        XCTAssertFalse(stats.contains("Pull 4.99 USD of satisfaction"))
        XCTAssertFalse(stats.contains("4.99 USD"))
        XCTAssertTrue(stats.contains("console.stats.footer"))
    }

    func testConsoleStatsAchievementsKeepPrototypeUnlockTints() throws {
        let stats = try sourceContent("Sources/FlyByApp/Console/ConsoleStatsTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(stats.contains("tint: .indigo"))
        XCTAssertTrue(stats.contains("tint: .yellow"))
        XCTAssertTrue(stats.contains("tint: .red"))
        XCTAssertTrue(stats.contains("let tint: Color"))
        XCTAssertTrue(stats.contains(".background(unlocked ? AnyShapeStyle(tint.opacity(0.22)) : AnyShapeStyle(.quaternary), in: Circle())"))
        XCTAssertFalse(stats.contains("Color.indigo.opacity(0.22)"))

        XCTAssertTrue(qaChecklist.contains("Stats achievements keep the prototype unlock tint progression"))
        XCTAssertTrue(releaseChecklist.contains("Stats achievements keep the prototype unlock tint progression"))
    }

    func testConsoleStatsCardsAndAchievementsExposeAccessibleProgressState() throws {
        let stats = try sourceContent("Sources/FlyByApp/Console/ConsoleStatsTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(stats.contains(".help(LocalizationCatalog.format(\"console.stats.card.help\", for: language, title, value))"))
        XCTAssertTrue(stats.contains(".accessibilityElement(children: .combine)"))
        XCTAssertTrue(stats.contains(".accessibilityLabel(title)"))
        XCTAssertTrue(stats.contains(".accessibilityValue(value)"))
        XCTAssertTrue(stats.contains(".help(accessibilitySummary)"))
        XCTAssertTrue(stats.contains(".accessibilityLabel(title)"))
        XCTAssertTrue(stats.contains(".accessibilityValue(unlockStateText)"))
        XCTAssertTrue(stats.contains(".accessibilityHint(subtitle)"))
        XCTAssertTrue(stats.contains("private var accessibilitySummary: String"))
        XCTAssertTrue(stats.contains("LocalizationCatalog.format(\"console.stats.achievement.summary\", for: language, title, unlockStateText, subtitle)"))

        XCTAssertTrue(qaChecklist.contains("Stats cards and achievement rows expose tooltip and accessibility progress state"))
        XCTAssertTrue(releaseChecklist.contains("Stats cards and achievement rows expose tooltip and accessibility progress state"))
    }

    func testFlightLogRowUsesPRDStyleReadableTimestampAndStatus() throws {
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")

        XCTAssertTrue(row.contains("FlightLogEntry.displayTime(for: log.date)"))
        XCTAssertTrue(row.contains("LocalizationCatalog.text(log.status.localizationKey, for: language)"))
        XCTAssertTrue(row.contains("let language: ResolvedLanguage"))
        XCTAssertFalse(row.contains("dateFormat = \"HH:mm:ss\""))
        XCTAssertFalse(row.contains("log.status.rawValue.uppercased()"))
    }

    func testFlightLogRowsSurfaceTriggerSourceForDiagnosticsAndFutureProfiles() throws {
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let models = try sourceContent("Sources/FlyByCore/FlightModels.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(row.contains("log.source.displayName"))
        XCTAssertTrue(models.contains("case unknown"))
        XCTAssertTrue(models.contains("source: try container.decodeIfPresent(FlightSource.self, forKey: .source) ?? .unknown"))
        XCTAssertTrue(qaChecklist.contains("log rows show trigger source labels"))
        XCTAssertTrue(releaseChecklist.contains("logs show timestamp, skin, message, status, source, and newest-first order"))
    }

    func testFlightLogRowsExposeAccessibleDiagnosticSummary() throws {
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(row.contains(".help(accessibilitySummary)"))
        XCTAssertTrue(row.contains(".accessibilityElement(children: .combine)"))
        XCTAssertTrue(row.contains(".accessibilityLabel(log.message)"))
        XCTAssertTrue(row.contains(".accessibilityValue(LocalizationCatalog.format(\"logs.row.a11yValue\", for: language, statusText, log.source.displayName, skinText))"))
        XCTAssertTrue(row.contains(".accessibilityHint(LocalizationCatalog.format(\"logs.row.a11yHint\", for: language, FlightLogEntry.displayTime(for: log.date)))"))
        XCTAssertTrue(row.contains("private var accessibilitySummary: String"))
        XCTAssertTrue(row.contains("FlightLogEntry.displayTime(for: log.date)"))
        XCTAssertTrue(row.contains("LocalizationCatalog.format(\"logs.row.summary\", for: language, FlightLogEntry.displayTime(for: log.date), log.message, statusText, log.source.displayName, skinText)"))
        XCTAssertTrue(row.contains("HistoryAircraftMark(skin: log.skin)"))
        XCTAssertTrue(row.contains(".frame(width: 48, height: 48)"))
        XCTAssertTrue(row.contains(".background(HistoryWarmTone.aircraftDiscFill, in: Circle())"))
        XCTAssertTrue(row.contains("HistoryWarmTone.aircraftStroke"))
        XCTAssertTrue(row.contains("HistoryWarmTone.aircraftAccent"))
        XCTAssertFalse(row.contains("HistoryAircraftMark(skin: log.skin, tint: sourceColor)"))
        XCTAssertFalse(row.contains("case .airplane: \"✈️\""))
        XCTAssertFalse(row.contains("case .rocket: \"🚀\""))
        XCTAssertFalse(row.contains("case .ufo: \"🛸\""))

        XCTAssertTrue(qaChecklist.contains("log rows expose tooltip and accessibility diagnostic summaries"))
        XCTAssertTrue(releaseChecklist.contains("log rows expose tooltip and accessibility diagnostic summaries"))
    }

    func testHistoryScreenUsesRecentFlightsGlassLayout() throws {
        let logs = try sourceContent("Sources/FlyByApp/Console/ConsoleLogsTab.swift")
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(logs.contains("ZStack(alignment: .topLeading)"))
        XCTAssertTrue(logs.contains("private enum HistoryPanelSpec"))
        XCTAssertTrue(logs.contains("static let panelWidth: CGFloat = 420"))
        XCTAssertTrue(logs.contains("static let contentHeight: CGFloat = 526"))
        XCTAssertTrue(logs.contains("static let sideInset: CGFloat = 25.6"))
        XCTAssertTrue(logs.contains("static let cardWidth: CGFloat = 368.7"))
        XCTAssertTrue(logs.contains("static let recentCardHeight: CGFloat = 235.6"))
        XCTAssertTrue(logs.contains("static let milestoneCardHeight: CGFloat = 87.4"))
        XCTAssertTrue(logs.contains("static let clearButtonHeight: CGFloat = 42.9"))
        XCTAssertTrue(logs.contains("static let clearContentOpticalOffsetX: CGFloat = 10.7"))
        XCTAssertTrue(logs.contains(".frame(width: HistoryPanelSpec.panelWidth, height: HistoryPanelSpec.contentHeight"))
        XCTAssertTrue(logs.contains(".font(.system(size: 17.5, weight: .bold))"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.todayLabel"))
        XCTAssertTrue(logs.contains(".font(.system(size: 18, weight: .regular))"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.milestoneLabel"))
        XCTAssertTrue(logs.contains("console.history.today"))
        XCTAssertTrue(logs.contains("HistoryEmptyStateContent(center: center)"))
        XCTAssertTrue(logs.contains("HistorySpecSurface(cornerRadius: 17)"))
        XCTAssertTrue(logs.contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.cardFillTop"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.cardFillBottom"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.cardStroke"))
        XCTAssertTrue(logs.contains("logs: Array(center.logs.prefix(3))"))
        XCTAssertEqual(logs.components(separatedBy: "HistoryRecentDivider()").count - 1, 2)
        XCTAssertTrue(logs.contains(".frame(width: HistoryPanelSpec.cardWidth, height: HistoryPanelSpec.recentCardHeight)"))
        XCTAssertTrue(logs.contains(".offset(x: HistoryPanelSpec.sideInset, y: HistoryPanelSpec.recentCardY)"))
        XCTAssertTrue(logs.contains("private struct HistoryRecentFlightsCard"))
        XCTAssertTrue(logs.contains("private struct HistoryRecentFlightRow"))
        XCTAssertTrue(logs.contains("private struct HistoryRecentAircraftDisc"))
        XCTAssertTrue(logs.contains("private struct HistoryRecentAircraftGlyph"))
        XCTAssertTrue(logs.contains("private enum HistoryRecentLayout"))
        XCTAssertTrue(logs.contains("static let rowX: CGFloat = 15.4"))
        XCTAssertTrue(logs.contains("static let firstRowY: CGFloat = 17.7"))
        XCTAssertTrue(logs.contains("static let rowSpacing: CGFloat = 75.8"))
        XCTAssertTrue(logs.contains("static let rowWidth: CGFloat = 338"))
        XCTAssertTrue(logs.contains("static let rowHeight: CGFloat = 56"))
        XCTAssertTrue(logs.contains("static let titleX: CGFloat = 60.4"))
        XCTAssertTrue(logs.contains("static let titleY: CGFloat = 2.8"))
        XCTAssertTrue(logs.contains("static let metadataY: CGFloat = 32.2"))
        XCTAssertTrue(logs.contains("static let timeX: CGFloat = 289"))
        XCTAssertTrue(logs.contains("static let timeY: CGFloat = 14.1"))
        XCTAssertTrue(logs.contains("static let dividerWidth: CGFloat = 338.7"))
        XCTAssertTrue(logs.contains(".frame(width: HistoryRecentLayout.rowWidth, height: HistoryRecentLayout.rowHeight, alignment: .topLeading)"))
        XCTAssertFalse(logs.contains(".frame(width: 336, height: 56)\n                .offset(x: 16"))
        XCTAssertTrue(logs.contains(".font(.system(size: 16.2, weight: .regular))"))
        XCTAssertFalse(logs.contains(".font(.system(size: 15.5, weight: .semibold))"))
        XCTAssertTrue(logs.contains(".font(.system(size: 12.7, weight: .regular))"))
        XCTAssertTrue(logs.contains("console.history.milestones"))
        XCTAssertTrue(logs.contains("center.totalFlights"))
        XCTAssertTrue(logs.contains("center.streak"))
        XCTAssertTrue(logs.contains("private enum HistoryMilestoneLayout"))
        XCTAssertTrue(logs.contains("static let cardWidth: CGFloat = 368.7"))
        XCTAssertTrue(logs.contains("static let cardHeight: CGFloat = 87.4"))
        XCTAssertTrue(logs.contains("static let flightsDiscX: CGFloat = 21.4"))
        XCTAssertTrue(logs.contains("static let streakDiscX: CGFloat = 209.4"))
        XCTAssertTrue(logs.contains("static let flagX: CGFloat = 31.9"))
        XCTAssertTrue(logs.contains("static let flameX: CGFloat = 218"))
        XCTAssertTrue(logs.contains("static let flightsValueX: CGFloat = 90.8"))
        XCTAssertTrue(logs.contains("static let streakValueX: CGFloat = 274"))
        XCTAssertTrue(logs.contains("static let flightsLabelX: CGFloat = 90"))
        XCTAssertTrue(logs.contains("static let streakLabelX: CGFloat = 274.2"))
        XCTAssertTrue(logs.contains("static let dividerX: CGFloat = 183.8"))
        XCTAssertTrue(logs.contains("static let dividerHeight: CGFloat = 60.7"))
        XCTAssertTrue(logs.contains("HistoryMilestoneStrip("))
        XCTAssertTrue(logs.contains("private struct HistoryMilestoneDisc"))
        XCTAssertTrue(logs.contains("icon: .flag"))
        XCTAssertTrue(logs.contains("icon: .flame"))
        XCTAssertTrue(logs.contains("HistoryMilestoneGlyph(icon: icon)"))
        XCTAssertTrue(logs.contains(".frame(width: HistoryMilestoneLayout.discSize, height: HistoryMilestoneLayout.discSize)"))
        XCTAssertTrue(logs.contains("private extension HistoryMilestoneIcon"))
        XCTAssertTrue(logs.contains("CGSize(width: 24, height: 27.3)"))
        XCTAssertTrue(logs.contains("CGSize(width: 24, height: 29)"))
        XCTAssertTrue(logs.contains(".offset(icon.glyphOffset)"))
        XCTAssertTrue(logs.contains(".frame(width: 1, height: HistoryMilestoneLayout.dividerHeight)"))
        XCTAssertTrue(logs.contains(".frame(width: HistoryMilestoneLayout.cardWidth, height: HistoryMilestoneLayout.cardHeight, alignment: .topLeading)"))
        XCTAssertTrue(logs.contains(".font(.system(size: 25.5, weight: .regular))"))
        XCTAssertTrue(logs.contains(".font(.system(size: 14, weight: .regular))"))
        XCTAssertFalse(logs.contains(".font(.system(size: 28, weight: .semibold))"))
        XCTAssertTrue(logs.contains("Text(FlightLogEntry.displayTime(for: log.date))"))
        XCTAssertTrue(logs.contains(".monospacedDigit()"))
        XCTAssertFalse(logs.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        XCTAssertFalse(logs.contains(".padding(.horizontal, 26)"))
        XCTAssertFalse(logs.contains(".padding(.vertical, 13)"))
        XCTAssertTrue(logs.contains("console.history.totalFlights.label"))
        XCTAssertTrue(logs.contains("console.history.streak.label"))
        XCTAssertTrue(logs.contains("String(center.totalFlights)"))
        XCTAssertTrue(logs.contains("Button(role: .destructive) { center.clearLogs() }"))
        XCTAssertTrue(logs.contains("console.history.clear"))
        XCTAssertTrue(logs.contains("HistoryTrashMark()"))
        XCTAssertTrue(logs.contains(".buttonStyle(HistoryClearPlaceholderButtonStyle())"))
        XCTAssertTrue(logs.contains(".disabled(center.logs.isEmpty)"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.clearPlaceholderFill"))
        XCTAssertTrue(logs.contains("HistoryWarmTone.clearPlaceholderForeground"))
        XCTAssertTrue(logs.contains(".font(.system(size: 14.5, weight: .medium))"))
        XCTAssertTrue(logs.contains(".frame(width: 16, height: 16)"))
        XCTAssertTrue(row.contains("static let sectionLabel = Color(red: 0.420, green: 0.405, blue: 0.380).opacity(0.74)"))
        XCTAssertTrue(row.contains("static let cardFillTop = Color(red: 0.984, green: 0.969, blue: 0.957).opacity(0.78)"))
        XCTAssertTrue(row.contains("static let cardFillBottom = Color(red: 0.984, green: 0.969, blue: 0.957).opacity(0.78)"))
        XCTAssertTrue(row.contains("static let cardStroke = Color(red: 0.871, green: 0.847, blue: 0.831)"))
        XCTAssertTrue(row.contains("static let clearPlaceholderFill = Color(red: 0.970, green: 0.956, blue: 0.936).opacity(0.34)"))
        XCTAssertTrue(row.contains("static let clearPlaceholderStroke = Color.black.opacity(0.065)"))
        XCTAssertTrue(row.contains("static let clearPlaceholderForeground = Color(red: 0.450, green: 0.420, blue: 0.390).opacity(0.40)"))

        XCTAssertFalse(logs.contains("console.logs.count"))
        XCTAssertFalse(logs.contains("console.logs.empty"))
        XCTAssertFalse(logs.contains(".frame(height: 300)"))
        XCTAssertFalse(logs.contains("private var logCountHelp"))
        XCTAssertFalse(logs.contains("VStack(alignment: .leading, spacing: 12)"))
        XCTAssertFalse(logs.contains("HistoryRecentListLayout"))
        XCTAssertFalse(logs.contains("HistoryEmptyState(center: center)"))
        XCTAssertFalse(logs.contains("FlightLogRow("))
        XCTAssertFalse(logs.contains("Label(LocalizationCatalog.text(\"console.history.clear\""))
        XCTAssertTrue(logs.contains("center.clearLogs()"))

        XCTAssertTrue(qaChecklist.contains("History recent flights visual shows Today, a three-item recent list, Milestones, and a working Clear History button that clears the flight log, enabled only when history is non-empty."))
        XCTAssertTrue(releaseChecklist.contains("History recent flights visual shows Today, a three-item recent list, Milestones, and a working Clear History button that clears the flight log, enabled only when history is non-empty."))
    }

    func testHistoryScreenUsesFigmaSpecRowsWithoutFakingFlightData() throws {
        let logs = try sourceContent("Sources/FlyByApp/Console/ConsoleLogsTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(logs.contains("HistoryRecentFlightRow("))
        XCTAssertTrue(logs.contains("log: log"))
        XCTAssertTrue(logs.contains("sourceAccentColorOverride: sourceAccentColors[log.source]"))
        XCTAssertTrue(logs.contains("language: language"))
        XCTAssertTrue(logs.contains("logs: Array(center.logs.prefix(3))"))
        XCTAssertFalse(logs.contains("FlightLogRow("))
        XCTAssertFalse(logs.contains("FlightLogEntry(message:"))
        XCTAssertTrue(qaChecklist.contains("History uses Figma-spec custom recent rows while still rendering only real FlightLogEntry data from the three most recent flights."))
    }

    func testFlightViewsUseSourceVisualProfileAccentForToolSpecificFlightColors() throws {
        let models = try sourceContent("Sources/FlyByCore/FlightModels.swift")
        let airplane = try sourceContent("Sources/FlyByApp/Flights/AirplaneFlightView.swift")
        let rocket = try sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")
        let ufo = try sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let logs = try sourceContent("Sources/FlyByApp/Console/ConsoleLogsTab.swift")
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let preferencesStore = try sourceContent("Sources/FlyByCore/FlyByPreferencesStore.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(models.contains("public struct FlightVisualColor"))
        XCTAssertTrue(models.contains("public struct FlightSourceVisualProfile"))
        XCTAssertTrue(models.contains("public var visualProfile: FlightSourceVisualProfile"))
        XCTAssertTrue(models.contains("public static let cliGreen"))
        XCTAssertTrue(models.contains("case .cli:"))
        XCTAssertTrue(models.contains("accentColor: .cliGreen"))
        XCTAssertTrue(models.contains("public var isDisplaySafe: Bool"))
        XCTAssertTrue(models.contains("public var bannerAccentColor: FlightVisualColor"))
        XCTAssertTrue(models.contains("public var aircraftAccentColor: FlightVisualColor"))

        XCTAssertTrue(airplane.contains("FlightTheme.airplane"))
        XCTAssertTrue(airplane.contains("AirplanePlaneIcon(variant: flight.variant"))
        XCTAssertTrue(rocket.contains("FlightTheme.rocket"))
        XCTAssertTrue(rocket.contains("RocketIcon(variant: flight.variant"))
        XCTAssertTrue(ufo.contains("Color(flight.bannerAccentColor)"))
        XCTAssertTrue(ufo.contains("let aircraftAccent = Color(flight.aircraftAccentColor)"))
        XCTAssertTrue(ufo.contains("UFOSaucerView(lightOpacity: ufoLightOpacity, accent: aircraftAccent)"))

        XCTAssertTrue(center.contains("@Published private(set) var sourceAccentColors"))
        XCTAssertTrue(center.contains("payload.applyingSourceAccentColor(sourceAccentColors[payload.source])"))
        XCTAssertTrue(center.contains("guard source.supportsCustomAccentColor, color.isDisplaySafe else { return }"))
        XCTAssertTrue(center.contains("func resetAllSourceAccentColors()"))
        XCTAssertTrue(center.contains("sourceAccentColors.removeAll()"))
        XCTAssertTrue(center.contains("sourceAccentColors: sourceAccentColors"))
        XCTAssertTrue(settings.contains("Section(LocalizationCatalog.text(\"settings.sourceColors.section\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains("ColorPicker("))
        XCTAssertTrue(settings.contains("FlightSource.customizableAccentSources"))
        XCTAssertTrue(settings.contains("let hasCustomColor = center.sourceAccentColors[source] != nil"))
        XCTAssertTrue(settings.contains("Label(LocalizationCatalog.text(\"settings.sourceColors.resetAll.label\", for: center.resolvedLanguage), systemImage: \"arrow.counterclockwise.circle\")"))
        XCTAssertTrue(settings.contains("center.resetAllSourceAccentColors()"))
        XCTAssertTrue(settings.contains(".disabled(center.sourceAccentColors.isEmpty)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.sourceColors.resetAll.a11yLabel\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.sourceColors.resetAll.a11yHint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".disabled(!hasCustomColor)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.format(\"settings.sourceColors.reset.a11yLabel\", for: center.resolvedLanguage, source.displayName))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.format(\"settings.sourceColors.reset.a11yHint\", for: center.resolvedLanguage, source.displayName))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(hasCustomColor ? LocalizationCatalog.text(\"settings.sourceColors.value.custom\", for: center.resolvedLanguage) : LocalizationCatalog.text(\"settings.sourceColors.value.default\", for: center.resolvedLanguage))"))
        XCTAssertTrue(logs.contains("sourceAccentColors: center.sourceAccentColors"))
        XCTAssertTrue(logs.contains("sourceAccentColorOverride: sourceAccentColors[log.source]"))
        XCTAssertTrue(logs.contains("language: center.resolvedLanguage"))
        XCTAssertTrue(row.contains("sourceAccentColorOverride ?? log.sourceAccentColor"))
        XCTAssertTrue(preferencesStore.contains("color.isDisplaySafe"))
        XCTAssertTrue(preferencesStore.contains("app.flyby.preferences.language"))
        XCTAssertTrue(preferencesStore.contains("func storedLanguage() -> AppLanguage"))

        XCTAssertTrue(qaChecklist.contains("custom Source Colors"))
        XCTAssertTrue(qaChecklist.contains("Source Colors reset buttons expose default/custom accessibility state"))
        XCTAssertTrue(qaChecklist.contains("Source Colors reset-all button clears every custom tool color without changing other Appearance preferences"))
        XCTAssertTrue(releaseChecklist.contains("custom Source Colors"))
        XCTAssertTrue(releaseChecklist.contains("Source Colors reset buttons expose default/custom accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Source Colors reset-all button clears every custom tool color without changing other Appearance preferences"))
    }

    func testConnectConceptUsesSourceListInsteadOfSnippetScroll() throws {
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let glassControls = try sourceContent("Sources/FlyByApp/Components/GlassMenuControls.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertFalse(hooks.contains("ConnectScreenHeader"))
        XCTAssertFalse(hooks.contains("private struct ConnectScreenHeader"))
        XCTAssertFalse(hooks.contains("Button(action: back)"))
        XCTAssertFalse(hooks.contains("Image(systemName: \"chevron.left\")"))
        XCTAssertFalse(hooks.contains("Image(systemName: \"paperplane.fill\")"))
        XCTAssertFalse(hooks.contains("console.connect.optional"))
        XCTAssertTrue(hooks.contains("console.connect.subtitle"))
        XCTAssertTrue(hooks.contains("Text(LocalizationCatalog.text(\"console.connect.subtitle\", for: center.resolvedLanguage))"))
        XCTAssertTrue(hooks.contains("var body: some View {\n        VStack(spacing: 0) {"))
        XCTAssertTrue(hooks.contains(".frame(width: 114)"))
        XCTAssertTrue(hooks.contains(".padding(.top, 26)"))
        XCTAssertTrue(hooks.contains("WatchSourceCard(center: center, source: .codex, title: \"Codex\")\n                .padding(.top, 22)"))
        XCTAssertTrue(hooks.contains("WatchSourceCard(center: center, source: .claudeCode, title: \"Claude Code\")\n                .padding(.top, 18)"))
        XCTAssertTrue(hooks.contains("HStack(spacing: 18)"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 14.5, weight: .semibold))"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 13.5, weight: .regular))"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 19.5, weight: .semibold))"))
        XCTAssertTrue(hooks.contains(".minimumScaleFactor(0.78)"))
        XCTAssertTrue(hooks.contains(".layoutPriority(2)"))
        XCTAssertTrue(hooks.contains("Spacer(minLength: 6)"))
        XCTAssertTrue(hooks.contains(".frame(width: 9, height: 9)"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 14.5, weight: .regular))"))
        XCTAssertTrue(hooks.contains("WatchConnectActionButtonStyle"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 14.5, weight: .medium))"))
        XCTAssertTrue(hooks.contains(".frame(width: 72)"))
        XCTAssertTrue(hooks.contains(".padding(.leading, 14)"))
        XCTAssertTrue(hooks.contains(".padding(.trailing, 24)"))
        XCTAssertTrue(hooks.contains(".padding(.vertical, 15)"))
        XCTAssertTrue(hooks.contains(".frame(width: 66, height: 66)"))
        XCTAssertTrue(hooks.contains(".frame(width: 34, height: 29)"))
        XCTAssertTrue(hooks.contains(".frame(width: 34, height: 34)"))
        XCTAssertTrue(hooks.contains(".stroke(iconStroke, lineWidth: 1)"))
        XCTAssertTrue(hooks.contains("Color(red: 0.38, green: 0.51, blue: 0.68)"))
        XCTAssertTrue(hooks.contains("Color(red: 0.74, green: 0.48, blue: 0.32)"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 14, weight: .regular))"))
        XCTAssertTrue(hooks.contains(".padding(.horizontal, 24)"))
        XCTAssertTrue(hooks.contains(".padding(.top, 44)"))
        XCTAssertTrue(hooks.contains(".padding(.bottom, 16)"))
        XCTAssertTrue(hooks.contains(".frame(maxWidth: .infinity, alignment: .center)"))
        XCTAssertFalse(hooks.contains("minHeight: 515"))
        XCTAssertTrue(hooks.contains("private struct ConnectSourceList"))
        XCTAssertTrue(hooks.contains("private struct ConnectSourceRow"))
        XCTAssertTrue(hooks.contains("private struct ConnectIconTile"))
        XCTAssertTrue(hooks.contains("private struct ConnectSnippetDetailPanel"))
        XCTAssertTrue(hooks.contains("ConnectSourceRow("))
        XCTAssertTrue(hooks.contains("console.connect.source.claudeCode.title"))
        XCTAssertTrue(hooks.contains("console.connect.source.cli.title"))
        XCTAssertTrue(hooks.contains("console.connect.source.webhook.title"))
        XCTAssertTrue(hooks.contains("console.connect.source.shortcuts.title"))
        XCTAssertTrue(hooks.contains("detail: cliDetail"))
        XCTAssertTrue(hooks.contains("cliBridgeStatusSummary.isActive"))
        XCTAssertTrue(hooks.contains("LocalizationCatalog.text(\"console.connect.source.cli.installed\", for: center.resolvedLanguage)"))
        XCTAssertTrue(hooks.contains("cliBridgeStatusSummary.value"))
        XCTAssertFalse(hooks.contains("installState"))
        XCTAssertFalse(hooks.contains("copyCommand"))
        XCTAssertFalse(hooks.contains("missing"))
        XCTAssertFalse(hooks.contains("conflict"))
        XCTAssertTrue(hooks.contains("showsWebhookDetails.toggle()"))
        XCTAssertTrue(hooks.contains("ConnectSnippetDetailPanel(center: center, snippets: snippets)"))
        XCTAssertTrue(hooks.contains("actionSystemImage: \"lock\""))
        XCTAssertTrue(hooks.contains("isDisabled: true"))
        XCTAssertTrue(hooks.contains("action: nil"))
        XCTAssertTrue(hooks.contains("GlassGroupedSurface {"))
        XCTAssertTrue(glassControls.contains("struct GlassGroupedSurface<Content: View>: View"))
        XCTAssertTrue(glassControls.contains("init(cornerRadius: CGFloat = 18"))
        XCTAssertTrue(glassControls.contains("Color(red: 1.000, green: 0.996, blue: 0.990).opacity(0.78)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.998, green: 0.988, blue: 0.972).opacity(0.58)"))
        XCTAssertTrue(glassControls.contains(".shadow(color: Color.black.opacity(0.028), radius: 14, x: 0, y: 5)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.white.opacity(0.70), lineWidth: 1)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.black.opacity(0.034), lineWidth: 0.8)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.515, green: 0.540, blue: 0.940)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.405, green: 0.435, blue: 0.860)"))
        XCTAssertTrue(glassControls.contains("Color.white.opacity(0.10)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.white.opacity(0.42), lineWidth: 1)"))
        XCTAssertTrue(glassControls.contains(".stroke(Color.black.opacity(0.070), lineWidth: 0.8)"))
        XCTAssertTrue(glassControls.contains("Color(red: 1.000, green: 0.992, blue: 0.980).opacity(configuration.isPressed ? 0.38 : 0.52)"))
        XCTAssertTrue(glassControls.contains("Color(red: 0.992, green: 0.975, blue: 0.952).opacity(configuration.isPressed ? 0.30 : 0.44)"))
        XCTAssertFalse(hooks.contains("HookStatusCard("))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.codex.title\", for: center.resolvedLanguage)"))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.cursor.title\", for: center.resolvedLanguage)"))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.vscode.title\", for: center.resolvedLanguage)"))
        XCTAssertFalse(hooks.contains("VStack(spacing: 0) {\n            VStack(spacing: 22)"))
        XCTAssertFalse(hooks.contains("Spacer(minLength: 18)"))
        XCTAssertFalse(hooks.contains(".frame(minHeight: 520)"))
        XCTAssertFalse(hooks.contains("ConnectTestFlightButtonStyle"))
        XCTAssertTrue(hooks.contains("center.launchWebhookTest()"))
        XCTAssertTrue(hooks.contains("LocalizationCatalog.text(\"timer.testFlight\", for: center.resolvedLanguage)"))
        XCTAssertTrue(hooks.contains(".font(.system(size: 13, weight: .medium))"))
        XCTAssertTrue(hooks.contains(".buttonStyle(GlassSecondaryButtonStyle())"))

        XCTAssertTrue(catalog.contains("\"console.connect.source.shortcuts.status\""))
        XCTAssertTrue(qaChecklist.contains("Concept 2 Connect shows source rows for Claude Code, CLI, Webhook, and Shortcuts"))
        XCTAssertTrue(releaseChecklist.contains("Concept 2 Connect source-list visual matches the approved mockup"))
    }


    func testConnectConceptPreservesSnippetCopyAndWebhookActions() throws {
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let models = try sourceContent("Sources/FlyByCore/ConsoleModels.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(hooks.contains("ConsoleSnippetTemplates(port: center.port, language: center.resolvedLanguage)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.claudeCodeHook, id: .claudeCode)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.terminalCommand, id: .terminal)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.codexHook, id: .codex)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.cursorSpell, id: .cursor)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.vscodeTask, id: .vscode)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.claudeMarkdown, id: .claude)"))
        XCTAssertTrue(hooks.contains("center.launchWebhookTest()"))
        XCTAssertTrue(hooks.contains("LocalizationCatalog.text(\"timer.testFlight\", for: center.resolvedLanguage)"))
        XCTAssertTrue(models.contains("public var claudeCodeHook"))
        XCTAssertTrue(models.contains("public var terminalCommand"))
        XCTAssertTrue(models.contains("public var codexHook"))
        XCTAssertTrue(models.contains("public var cursorSpell"))
        XCTAssertTrue(models.contains("public var vscodeTask"))
        XCTAssertTrue(models.contains("public var claudeMarkdown"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Codex\", text: snippets.codexHook, id: .codex"))

        XCTAssertTrue(qaChecklist.contains("Connect preserves Claude Code, CLI, Codex, Cursor, VS Code, and Claude snippet copy actions"))
        XCTAssertTrue(releaseChecklist.contains("Connect preserves snippet copy actions and parser-backed test flight behavior"))
    }

    func testSnippetSurfacesPreserveFullTemplatesOutsideConnectFirstScreen() throws {
        let models = try sourceContent("Sources/FlyByCore/ConsoleModels.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(models.contains("case codex"))
        XCTAssertTrue(models.contains("case claudeCode"))
        XCTAssertTrue(models.contains("case cursor"))
        XCTAssertTrue(models.contains("case terminal"))
        XCTAssertTrue(models.contains("public var codexHook"))
        XCTAssertTrue(models.contains("public var claudeCodeHook"))
        XCTAssertTrue(models.contains("public var cursorSpell"))
        XCTAssertTrue(models.contains("public var terminalCommand"))
        XCTAssertTrue(models.contains("public var vscodeTask"))
        XCTAssertTrue(models.contains("public var claudeMarkdown"))

        XCTAssertTrue(settings.contains("SnippetButton(title: \"Codex\", text: snippets.codexHook, id: .codex"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Claude Code\", text: snippets.claudeCodeHook, id: .claudeCode"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Cursor\", text: snippets.cursorSpell, id: .cursor"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Terminal\", text: snippets.terminalCommand, id: .terminal"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"VS Code\", text: snippets.vscodeTask, id: .vscode"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Claude\", text: snippets.claudeMarkdown, id: .claude"))

        XCTAssertTrue(hooks.contains("private struct ConnectSnippetDetailPanel"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.codexHook, id: .codex)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.cursorSpell, id: .cursor)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.vscodeTask, id: .vscode)"))
        XCTAssertTrue(hooks.contains("center.copySnippet(snippets.claudeMarkdown, id: .claude)"))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.codex.title\", for: center.resolvedLanguage)"))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.cursor.title\", for: center.resolvedLanguage)"))
        XCTAssertFalse(hooks.contains("title: LocalizationCatalog.text(\"snippet.card.vscode.title\", for: center.resolvedLanguage)"))

        XCTAssertTrue(qaChecklist.contains("Connect preserves Claude Code, CLI, Codex, Cursor, VS Code, and Claude snippet copy actions"))
        XCTAssertTrue(releaseChecklist.contains("Connect preserves snippet copy actions and parser-backed test flight behavior"))
    }

    func testConsoleMenuUsesGlobalHeaderWithoutLocalHeaderException() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")

        XCTAssertTrue(menu.contains("ConsoleHeader(center: center)"))
        XCTAssertFalse(menu.contains("private var usesLocalScreenHeader: Bool"))
        XCTAssertTrue(menu.contains("private var contentAlignment: Alignment"))
        XCTAssertFalse(menu.contains("if !usesLocalScreenHeader"))
        XCTAssertFalse(menu.contains("private var primaryNavigationTitleKey: String"))
        XCTAssertFalse(menu.contains("center.consoleState.activeTab == .hooks ? \"menu.nav.timer\" : \"menu.nav.history\""))
        XCTAssertFalse(menu.contains("center.setConsoleTab(center.consoleState.activeTab == .hooks ? .timer : .history)"))
        XCTAssertTrue(catalog.contains("\"menu.nav.timer\": LocalizedText(zh: \"计时\", en: \"Timer\")"))
    }

    func testConnectConceptSourceRowsExposeStateAndAccessibility() throws {
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let catalog = try sourceContent("Sources/FlyByCore/LocalizationCatalog.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(hooks.contains("center.serverLifecycle.isListening"))
        XCTAssertTrue(hooks.contains("center.cliBridgeStatus.isInstalled"))
        XCTAssertTrue(hooks.contains("center.cliBridgeStatus.displayValue(for: center.resolvedLanguage)"))
        XCTAssertTrue(hooks.contains("Image(systemName: isCopied ? \"checkmark.circle.fill\" : \"doc.on.doc\")"))
        XCTAssertTrue(hooks.contains(".help(helpText)"))
        XCTAssertTrue(hooks.contains(".accessibilityElement(children: .combine)"))
        XCTAssertTrue(hooks.contains(".accessibilityLabel(accessibilityLabel)"))
        XCTAssertTrue(hooks.contains(".accessibilityValue(accessibilityValue)"))
        XCTAssertTrue(hooks.contains("Image(systemName: \"lock\")"))
        XCTAssertTrue(hooks.contains("Image(systemName: \"chevron.right\")"))

        XCTAssertTrue(catalog.contains("\"console.connect.source.claudeCode.status\""))
        XCTAssertTrue(catalog.contains("\"console.connect.source.cli.installed\""))
        XCTAssertTrue(catalog.contains("\"console.connect.source.webhook.detail\""))
        XCTAssertTrue(catalog.contains("\"console.connect.source.shortcuts.status\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.copy.help\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.open.help\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.locked.help\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.a11y.copy\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.a11y.open\""))
        XCTAssertTrue(catalog.contains("\"console.connect.row.a11y.locked\""))
        XCTAssertTrue(qaChecklist.contains("Connect source rows expose copy, disabled, disclosure, tooltip, and accessibility states"))
        XCTAssertTrue(releaseChecklist.contains("Connect source rows expose accessible status and action state"))
    }

    func testSourceColorPickersExposeToolSpecificHelpAndAccessibilityState() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains(".help(sourceColorHelp(for: source, hasCustomColor: hasCustomColor))"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.format(\"settings.sourceColors.item.a11yLabel\", for: center.resolvedLanguage, source.displayName))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.format(\"settings.sourceColors.item.a11yHint\", for: center.resolvedLanguage, source.displayName))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(sourceColorAccessibilityValue(for: source, hasCustomColor: hasCustomColor))"))
        XCTAssertTrue(settings.contains("private func sourceColorHelp(for source: FlightSource, hasCustomColor: Bool) -> String"))
        XCTAssertTrue(settings.contains("private func sourceColorAccessibilityValue(for source: FlightSource, hasCustomColor: Bool) -> String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(hasCustomColor ? \"settings.sourceColors.value.custom\" : \"settings.sourceColors.value.default\", for: center.resolvedLanguage)"))

        XCTAssertTrue(qaChecklist.contains("Source Colors color pickers expose tool-specific help and accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Source Colors color pickers expose tool-specific help and accessibility state"))
    }

    func testFlightCenterPreservesTriggerSourceInConsoleLogs() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(center.contains("source: request.source"))
        XCTAssertTrue(center.contains("source: adjustedPayload.source"))
        XCTAssertTrue(center.contains("source: logSource(for: url)"))
        XCTAssertTrue(center.contains("FlightTriggerParser.diagnosticSource(for: url)"))
        XCTAssertTrue(center.contains("source: .webhook"))
        XCTAssertFalse(center.contains("case \"http\", \"https\":"))
        XCTAssertTrue(center.contains("appendLog(message: LocalizationCatalog.format(\"console.log.serverFailed\", for: resolvedLanguage, reason), skin: .airplane, status: .warn, source: .webhook)"))
        XCTAssertTrue(masNotes.contains("Rejected trigger logs preserve valid source labels"))
        XCTAssertTrue(qaChecklist.contains("rejected Codex or Claude Code triggers still show their source label"))
        XCTAssertTrue(releaseChecklist.contains("rejected external triggers with valid source labels keep their source in logs"))
    }

    func testCompactConsoleAndFlightTextUsesTailTruncation() throws {
        let banner = try sourceContent("Sources/FlyByApp/Components/FlightBanner.swift")
        let row = try sourceContent("Sources/FlyByApp/Console/FlightLogRow.swift")
        let control = try sourceContent("Sources/FlyByApp/Console/ConsoleControlTab.swift")
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")

        XCTAssertTrue(banner.contains(".lineLimit(1)"))
        XCTAssertTrue(banner.contains(".truncationMode(.tail)"))
        XCTAssertTrue(row.contains(".lineLimit(1)"))
        XCTAssertTrue(row.contains(".truncationMode(.tail)"))
        XCTAssertTrue(control.contains(".lineLimit(1)"))
        XCTAssertTrue(hooks.contains(".lineLimit(3)"))
        XCTAssertTrue(hooks.contains(".truncationMode(.tail)"))
        XCTAssertTrue(settings.contains(".lineLimit(1)"))
        XCTAssertTrue(settings.contains(".truncationMode(.tail)"))
    }

    func testAppFollowsSystemAppearanceWhileFlightOverlayStaysDark() throws {
        let appDelegate = try sourceContent("Sources/FlyByApp/App/AppDelegate.swift")
        let overlayWindow = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        // The app no longer forces a global dark appearance — it follows the system.
        XCTAssertFalse(appDelegate.contains("NSApp.appearance ="))
        // The flight overlay pins its own dark appearance for legibility over any content.
        XCTAssertTrue(overlayWindow.contains("appearance = NSAppearance(named: .darkAqua)"))
        XCTAssertTrue(qaChecklist.contains("menu bar panel follows the system light/dark appearance"))
        XCTAssertTrue(releaseChecklist.contains("menu bar panel follows the system light/dark appearance"))
        XCTAssertTrue(masNotes.contains("flight overlay stays dark"))
    }

    func testSettingsWindowUsesLightFrostedGlassAppearance() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let controller = try sourceContent("Sources/FlyByApp/Preferences/SettingsWindowController.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        // Settings commits to FlyBy's single warm light frosted-glass appearance
        // (matching the menu panel) instead of following system dark — the menu
        // panel and flight visuals are light-only by design, so a system-dark
        // Settings window was the lone surface that broke the one-app feel.
        XCTAssertFalse(settings.contains(".preferredColorScheme(.dark)"))
        XCTAssertFalse(settings.contains("Color(red: 0.085"))
        XCTAssertFalse(controller.contains("NSAppearance(named: .darkAqua)"))
        XCTAssertTrue(controller.contains("window.appearance = NSAppearance(named: .aqua)"))
        XCTAssertTrue(controller.contains("window.isOpaque = false"))
        // Settings background now matches the menu panel's exact warm-white fill
        // (ConceptPopoverShell) rather than the cool, semi-transparent system
        // .regularMaterial, so the two surfaces read identically.
        XCTAssertFalse(settings.contains(".regularMaterial"))
        XCTAssertTrue(settings.contains("Color(red: 1.000, green: 0.990, blue: 0.972)"))
        XCTAssertTrue(qaChecklist.contains("Settings uses FlyBy's light frosted-glass appearance"))
        XCTAssertTrue(releaseChecklist.contains("Settings uses FlyBy's light frosted-glass appearance"))
    }

    func testFrenzyConsoleLogsUseNativeStatusCopy() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")

        XCTAssertFalse(center.contains("FRENZY MODE INITIATED"))
        XCTAssertFalse(center.contains("Maximum satisfaction achieved"))
        XCTAssertTrue(center.contains("console.log.frenzy.started"))
        XCTAssertTrue(center.contains("console.log.frenzy.completed"))
    }

    func testRocketFlightUsesPrototypeCubicTimingCurveForVerticalMotion() throws {
        let spec = try sourceContent("Sources/FlyByCore/FlightAnimationSpec.swift")
        let rocket = try sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")

        XCTAssertTrue(spec.contains("public func easedProgress(at progress: Double) -> Double"))
        XCTAssertTrue(rocket.contains("let yProgress = FlightAnimationSpec.rocketYTimingCurve.easedProgress(at: progress)"))
        XCTAssertTrue(rocket.contains("1.05 - yProgress * 1.35"))
        XCTAssertFalse(rocket.contains("1.05 - progress * 1.35"))
    }

    func testRocketFlightUsesNativeVectorBodyInsteadOfEmojiGlyph() throws {
        let rocket = try sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")

        XCTAssertTrue(rocket.contains("RocketIcon(variant: flight.variant"))
        XCTAssertTrue(rocket.contains("struct RocketIcon"))
        XCTAssertTrue(rocket.contains("SVGShape(paths: style.paths)"))
        XCTAssertTrue(rocket.contains("aircraftVariantStyle(variant)"))
        XCTAssertTrue(rocket.contains("flight.attachmentStyle == .belly"))
        XCTAssertTrue(rocket.contains("struct RocketFlame"))
        XCTAssertFalse(rocket.contains("Text(\"🚀\")"))
    }

    func testAirplaneFlightUsesNativeVariantShapesInsteadOfSystemSymbol() throws {
        let airplane = try sourceContent("Sources/FlyByApp/Flights/AirplaneFlightView.swift")

        XCTAssertTrue(airplane.contains("AirplanePlaneIcon(variant: flight.variant"))
        XCTAssertTrue(airplane.contains("struct AirplanePlaneIcon"))
        XCTAssertTrue(airplane.contains("SVGShape(paths: style.paths)"))
        XCTAssertTrue(airplane.contains("aircraftVariantStyle(variant)"))
        XCTAssertTrue(airplane.contains("switch flight.attachmentStyle"))
        XCTAssertTrue(airplane.contains("AirplaneRopeConnector"))
        XCTAssertTrue(airplane.contains("struct AirplaneJetStream"))
        XCTAssertTrue(airplane.contains("private struct AirplaneWarpTrailView: View"))
        XCTAssertFalse(airplane.contains("Image(systemName: \"paperplane.fill\")"))
    }

    func testAirplaneHoverUsesPrototypeViewportBounceSpec() throws {
        let spec = try sourceContent("Sources/FlyByCore/FlightAnimationSpec.swift")
        let airplane = try sourceContent("Sources/FlyByApp/Flights/AirplaneFlightView.swift")

        XCTAssertTrue(spec.contains("airplaneHoverBobAmplitudeRatio = 0.025"))
        XCTAssertTrue(spec.contains("aircraftHoverBobOffset(elapsed:"))
        XCTAssertTrue(spec.contains("airplaneHoverBobOffset(elapsed:"))
        XCTAssertTrue(airplane.contains("FlightAnimationSpec.aircraftHoverBobOffset("))
        XCTAssertTrue(airplane.contains("now.timeIntervalSince(pausedAt)"))
        XCTAssertFalse(airplane.contains("timeIntervalSinceReferenceDate * 4.2"))
        XCTAssertFalse(airplane.contains("* 6"))
    }

    func testRocketAndUFOHoverUseSharedPauseRelativeViewportBounceSpec() throws {
        let rocket = try sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")
        let ufo = try sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift")

        for source in [rocket, ufo] {
            XCTAssertTrue(source.contains("FlightAnimationSpec.aircraftHoverBobOffset("))
            XCTAssertTrue(source.contains("now.timeIntervalSince(pausedAt)"))
            XCTAssertTrue(source.contains("canvasHeight: canvasSize.height"))
        }

        XCTAssertFalse(rocket.contains("sin(context.date.timeIntervalSinceReferenceDate * 4.5) * 7"))
        XCTAssertFalse(ufo.contains("sin(context.date.timeIntervalSinceReferenceDate * 4.0) * 8"))
    }

    func testUFOFlightUsesPrototypeAbsoluteExitXTarget() throws {
        let spec = try sourceContent("Sources/FlyByCore/FlightAnimationSpec.swift")
        let ufo = try sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift")

        XCTAssertTrue(spec.contains("public static let ufoExitXViewportRatio = 1.50"))
        XCTAssertTrue(ufo.contains("FlightAnimationSpec.ufoBaseXRatio(forLane: flight.lane)"))
        XCTAssertTrue(ufo.contains("FlightAnimationSpec.ufoExitXOffsetRatio(fromBaseXRatio: baseXRatio)"))
        XCTAssertFalse(ufo.contains("canvasSize.width * 1.35"))
    }

    func testUFOBeamUsesPrototypeConcurrentProcessedProjection() throws {
        let spec = try sourceContent("Sources/FlyByCore/FlightAnimationSpec.swift")
        let ufo = try sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift")

        XCTAssertTrue(spec.contains("public static let ufoLightPulseDuration: TimeInterval = 0.4"))
        XCTAssertTrue(spec.contains("ufoLightOpacity(elapsed:"))
        XCTAssertTrue(ufo.contains("let ufoLightOpacity = FlightAnimationSpec.ufoLightOpacity("))
        XCTAssertTrue(ufo.contains("let accent = Color(flight.bannerAccentColor)"))
        XCTAssertTrue(ufo.contains("let aircraftAccent = Color(flight.aircraftAccentColor)"))
        XCTAssertTrue(ufo.contains("UFOSaucerView(lightOpacity: ufoLightOpacity, accent: aircraftAccent)"))
        XCTAssertTrue(ufo.contains("UFOBeamView(message: flight.message, height: beamHeight, opacity: beamOpacity, accent: accent)"))
        XCTAssertTrue(ufo.contains("private struct UFOBeamLabelView: View"))
        XCTAssertTrue(ufo.contains("private struct UFOTriLaserLineView: View"))
        XCTAssertTrue(ufo.contains("overlay.ufo.processed"))
        XCTAssertFalse(ufo.contains("badge: \"UFO PROCESSED\""))
    }

    func testEngineSettingsUsesUserFacingCLIInstallCopy() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")

        XCTAssertFalse(settings.contains("Mac App Store builds should present"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(\"settings.engine.caption.terminalBridge\", for: center.resolvedLanguage)"))
    }

    func testAircraftClickAcknowledgesUnreadFlightState() throws {
        let coreTracker = try sourceContent("Sources/FlyByCore/FlightUnreadTracker.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let canvas = try sourceContent("Sources/FlyByApp/Overlay/FlightCanvasView.swift")
        let airplane = try sourceContent("Sources/FlyByApp/Flights/AirplaneFlightView.swift")
        let rocket = try sourceContent("Sources/FlyByApp/Flights/RocketFlightView.swift")
        let ufo = try sourceContent("Sources/FlyByApp/Flights/UFOFlightView.swift")

        XCTAssertTrue(coreTracker.contains("public struct FlightUnreadTracker"))
        XCTAssertTrue(center.contains("private var unreadTracker = FlightUnreadTracker()"))
        XCTAssertTrue(center.contains("store.onFlightAcknowledged"))
        XCTAssertTrue(center.contains("private func markFlightUnread"))
        XCTAssertTrue(center.contains("private func markFlightAcknowledged"))
        XCTAssertTrue(center.contains("unreadTracker.markAllRead()"))

        XCTAssertTrue(canvas.contains("var onFlightAcknowledged: ((FlightID) -> Void)?"))
        XCTAssertTrue(canvas.contains("func acknowledgeFlight(id: FlightID)"))
        XCTAssertTrue(canvas.contains("onAcknowledged: { store.acknowledgeFlight(id: flight.id) }"))

        XCTAssertTrue(airplane.contains("let onAcknowledged: () -> Void"))
        XCTAssertTrue(airplane.contains("onAcknowledged()"))
        XCTAssertTrue(rocket.contains("let onAcknowledged: () -> Void"))
        XCTAssertTrue(rocket.contains("onAcknowledged()"))
        XCTAssertTrue(ufo.contains("let onAcknowledged: () -> Void"))
        XCTAssertTrue(ufo.contains("onAcknowledged()"))
    }

    func testMenuBarAppDeclaresNativeKeyboardCommandsForSettingsAndPalette() throws {
        let app = try sourceContent("Sources/FlyByApp/App/FlyByApp.swift")
        let commands = try sourceContent("Sources/FlyByApp/App/FlyByCommands.swift")
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(app.contains("FlyByCommands(center: center)"))
        XCTAssertTrue(commands.contains("struct FlyByCommands: Commands"))
        XCTAssertTrue(commands.contains("CommandGroup(replacing: .appSettings)"))
        XCTAssertTrue(commands.contains("SettingsWindowController.shared.show()"))
        XCTAssertTrue(commands.contains(".keyboardShortcut(\",\", modifiers: .command)"))
        XCTAssertTrue(commands.contains("center.toggleCommandPalette()"))
        XCTAssertTrue(commands.contains(".keyboardShortcut(\"k\", modifiers: .command)"))
        XCTAssertTrue(menu.contains("SettingsWindowController.shared.show()"))
        XCTAssertTrue(menu.contains("Image(systemName: \"gearshape\")"))
        XCTAssertTrue(menu.contains("Image(systemName: \"power\")"))
        XCTAssertTrue(menu.contains(".help(LocalizationCatalog.text(\"menu.settings.open\""))
        XCTAssertTrue(menu.contains(".accessibilityLabel(LocalizationCatalog.text(\"menu.settings.open\""))
        XCTAssertTrue(menu.contains(".help(LocalizationCatalog.text(\"menu.quit\""))
        XCTAssertTrue(menu.contains(".accessibilityLabel(LocalizationCatalog.text(\"menu.quit\""))
        XCTAssertTrue(menu.contains(".help(title)"))
        XCTAssertTrue(menu.contains(".accessibilityLabel(title)"))
        XCTAssertTrue(menu.contains("menu.quit"))
        XCTAssertTrue(qaChecklist.contains("menu bar settings and quit icon buttons expose tooltips and accessibility labels"))
        XCTAssertTrue(releaseChecklist.contains("Cmd+K opens the command palette"))
        XCTAssertTrue(releaseChecklist.contains("menu bar settings and quit icon buttons expose tooltips and accessibility labels"))
    }

    func testMenuBarHostedByBorderlessAppKitPanelInsteadOfMenuBarExtra() throws {
        let app = try sourceContent("Sources/FlyByApp/App/FlyByApp.swift")
        let appDelegate = try sourceContent("Sources/FlyByApp/App/AppDelegate.swift")
        let panel = try sourceContent("Sources/FlyByApp/Menu/MenuBarPanelController.swift")
        let presenter = try sourceContent("Sources/FlyByApp/Menu/MenuBarPanelPresenter.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/SettingsWindowController.swift")

        // The stray vertical-resize cursor came from SwiftUI's MenuBarExtra(.window)
        // private window; the menu bar is now a self-built borderless AppKit panel
        // (mirroring notchstats), whose rounded frosted look is supplied by the
        // content. Settings opens through a self-managed AppKit window.
        XCTAssertFalse(app.contains("MenuBarExtra"))
        XCTAssertFalse(app.contains("menuBarExtraStyle"))
        XCTAssertFalse(app.contains("FlyBySettingsView"))
        XCTAssertTrue(appDelegate.contains("MenuBarPanelController()"))
        XCTAssertTrue(panel.contains("NSStatusBar.system.statusItem"))
        XCTAssertTrue(presenter.contains("styleMask: [.borderless, .nonactivatingPanel]"))
        XCTAssertTrue(presenter.contains("FlyByMenuView(center: FlightCenter.shared)"))
        XCTAssertTrue(presenter.contains("addLocalMonitorForEvents"))
        XCTAssertTrue(presenter.contains("addGlobalMonitorForEvents"))
        // The panel window is carried by MenuBarPanelPresenter (split from the
        // status-item controller, mirroring notchstats). Two notchstats cleanups
        // keep hit-testing aligned: the panel returns its frame unchanged from
        // constrainFrameRect (no system nudge that desyncs pixels from clicks),
        // and it floats as a non-main panel.
        XCTAssertTrue(presenter.contains("override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect"))
        XCTAssertTrue(presenter.contains("panel.isFloatingPanel = true"))
        XCTAssertTrue(settings.contains("final class SettingsWindowController"))
        XCTAssertTrue(settings.contains("NSHostingView(rootView: FlyBySettingsView(center: FlightCenter.shared))"))
    }

    // Regression guards for the 2026-07-04 menu hit-test rewrite. Root cause of the
    // "visible but unclickable / clicks pass through / gear does nothing" family:
    // decorative or absolutely-positioned layers whose tap region didn't follow the
    // pixels (.offset doesn't move the hit region; clipShape clips pixels not hits).
    func testMenuChromeStaysSemanticAndHitTestable() throws {
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let timer = try sourceContent("Sources/FlyByApp/Console/ConsoleTimerTab.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/SettingsWindowController.swift")

        // Footer must stay a semantic HStack — the old absolute .offset/.position
        // layout stranded every tab's tap target at the origin. Don't reintroduce it.
        XCTAssertFalse(menu.contains(".offset(x: item.icon.minX"))
        XCTAssertFalse(menu.contains(".position(x: colX + colW"))

        // The decorative flight-preview hero overflows its frame; clipShape clips
        // pixels but NOT the tap region, so it would steal clicks from the header
        // gear on the Timer tab. It must never intercept clicks.
        XCTAssertTrue(timer.contains("FlightPreviewBanner"))
        XCTAssertTrue(timer.contains(".allowsHitTesting(false)"))

        // Settings centers on the screen the user is on (multi-display), so the gear
        // doesn't look dead by opening Settings on a different display.
        XCTAssertTrue(settings.contains("NSEvent.mouseLocation"))
    }

    func testCommandPaletteBehavesLikeTransientNativePanel() throws {
        let palette = try sourceContent("Sources/FlyByApp/CommandPalette/CommandPaletteWindowController.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(palette.contains("private final class CommandPalettePanel: NSPanel"))
        XCTAssertTrue(palette.contains("panel.level = .floating"))
        XCTAssertTrue(palette.contains("panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]"))
        XCTAssertTrue(palette.contains("panel.hidesOnDeactivate = true"))
        XCTAssertTrue(qaChecklist.contains("Cmd+K command palette hides when FlyBy loses focus"))
        XCTAssertTrue(releaseChecklist.contains("Cmd+K command palette hides when the app deactivates"))
    }

    func testCommandPaletteViewExposesSearchCloseEmptyAndRowAccessibility() throws {
        let palette = try sourceContent("Sources/FlyByApp/CommandPalette/CommandPaletteView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(palette.contains(".help(commandSearchHelp)"))
        XCTAssertTrue(palette.contains(".accessibilityLabel(LocalizationCatalog.text(\"palette.search.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityHint(LocalizationCatalog.text(\"palette.search.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityValue(center.commandPaletteState.query.isEmpty ? LocalizationCatalog.text(\"common.empty\", for: center.resolvedLanguage) : center.commandPaletteState.query)"))
        XCTAssertTrue(palette.contains("private var commandSearchHelp: String"))

        XCTAssertTrue(palette.contains(".help(LocalizationCatalog.text(\"palette.close.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityLabel(LocalizationCatalog.text(\"palette.close.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityHint(LocalizationCatalog.text(\"palette.close.hint\", for: center.resolvedLanguage))"))

        XCTAssertTrue(palette.contains(".help(LocalizationCatalog.text(\"palette.empty.help\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityLabel(LocalizationCatalog.text(\"palette.empty.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(palette.contains(".accessibilityHint(LocalizationCatalog.text(\"palette.empty.hint\", for: center.resolvedLanguage))"))

        XCTAssertTrue(palette.contains(".help(commandAccessibilityHelp)"))
        XCTAssertTrue(palette.contains(".accessibilityElement(children: .combine)"))
        XCTAssertTrue(palette.contains(".accessibilityLabel(LocalizationCatalog.text(command.titleKey, for: language))"))
        XCTAssertTrue(palette.contains(".accessibilityValue(isHighlighted ? LocalizationCatalog.text(\"palette.row.firstMatch\", for: language) : LocalizationCatalog.text(\"palette.row.available\", for: language))"))
        XCTAssertTrue(palette.contains(".accessibilityHint(commandAccessibilityHint)"))
        XCTAssertTrue(palette.contains("private var commandAccessibilityHelp: String"))
        XCTAssertTrue(palette.contains("private var commandAccessibilityHint: String"))

        XCTAssertTrue(qaChecklist.contains("Command palette search, close, empty state, and result rows expose tooltip and accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Command palette search, close, empty state, and result rows expose tooltip and accessibility state"))
    }

    func testSettingsSnippetsTabUsesScrollableContentForToolTemplates() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains("ScrollView"))
        XCTAssertTrue(settings.contains(".scrollIndicators(.visible)"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Claude\", text: snippets.claudeMarkdown, id: .claude"))
        XCTAssertTrue(qaChecklist.contains("Settings Snippets tab scrolls to all tool templates"))
        XCTAssertTrue(releaseChecklist.contains("Settings Snippets tab remains scrollable after adding tool-specific templates"))
    }

    func testSettingsSnippetCopyButtonsExposePrototypeIconFeedbackAndAccessibility() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains("private var isCopied: Bool"))
        XCTAssertTrue(settings.contains("Image(systemName: isCopied ? \"checkmark.circle.fill\" : \"doc.on.doc\")"))
        XCTAssertTrue(settings.contains(".foregroundStyle(isCopied ? .green : tint)"))
        XCTAssertTrue(settings.contains(".help(isCopied ? LocalizationCatalog.text(\"snippet.copied\", for: center.resolvedLanguage) : LocalizationCatalog.text(\"snippet.copy\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(isCopied ? LocalizationCatalog.text(\"snippet.copied\", for: center.resolvedLanguage) : LocalizationCatalog.text(\"snippet.copy\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.format(\"snippet.copy.a11yHint\", for: center.resolvedLanguage, title))"))
        XCTAssertFalse(settings.contains("Image(systemName: center.consoleState.copiedSnippet == id ? \"checkmark.circle.fill\" : \"doc.on.doc\")"))

        XCTAssertTrue(qaChecklist.contains("Settings snippet copy buttons expose icon feedback, tooltips, and accessibility labels"))
        XCTAssertTrue(releaseChecklist.contains("Settings snippet copy buttons expose icon feedback, tooltips, and accessibility labels"))
    }

    func testSettingsSnippetCardsPreviewConfiguredSourceColors() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains("SnippetButton(title: \"Codex\", text: snippets.codexHook, id: .codex, tint: Color(center.sourceAccentColor(for: .codex))"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Claude Code\", text: snippets.claudeCodeHook, id: .claudeCode, tint: Color(center.sourceAccentColor(for: .claudeCode))"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Cursor\", text: snippets.cursorSpell, id: .cursor, tint: Color(center.sourceAccentColor(for: .cursor))"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Terminal\", text: snippets.terminalCommand, id: .terminal, tint: Color(center.sourceAccentColor(for: .cli))"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"VS Code\", text: snippets.vscodeTask, id: .vscode, tint: Color(center.sourceAccentColor(for: .vscode))"))
        XCTAssertTrue(settings.contains("SnippetButton(title: \"Claude\", text: snippets.claudeMarkdown, id: .claude, tint: Color(center.sourceAccentColor(for: .claude))"))
        XCTAssertTrue(settings.contains("let tint: Color"))
        XCTAssertTrue(settings.contains(".foregroundStyle(tint)"))
        XCTAssertTrue(settings.contains("Circle()"))
        XCTAssertTrue(qaChecklist.contains("Settings snippet cards preview the configured Source Colors for Codex, Claude Code, Cursor, Terminal, VS Code, and Claude"))
        XCTAssertTrue(releaseChecklist.contains("Settings snippet cards preview the configured Source Colors for Codex, Claude Code, Cursor, Terminal, VS Code, and Claude"))
    }

    func testOverlayRoutesFlightsByMouseThenFrontmostWindowForMultiDisplaySetups() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let routing = try sourceContent("Sources/FlyByCore/FlightScreenRouting.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(overlay.contains("FlightScreenRouting.selectScreenIndex"))
        XCTAssertTrue(overlay.contains("frontmostWindowFrame()"))
        XCTAssertTrue(overlay.contains("NSWorkspace.shared.frontmostApplication"))
        XCTAssertTrue(overlay.contains("CGWindowListCopyWindowInfo"))
        XCTAssertTrue(routing.contains("activeWindowFrame"))
        XCTAssertTrue(routing.contains("screenIndexWithLargestIntersection"))
        XCTAssertTrue(qaChecklist.contains("mouse display first, then frontmost window display"))
    }

    func testOverlayWindowsAreCreatedOnDemandAfterLaunchRequest() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        let startBody = try functionBody(named: "start", in: center)
        let submitBody = try functionBody(named: "submit", in: center)

        XCTAssertFalse(startBody.contains("overlayController.show()"))
        XCTAssertTrue(submitBody.contains("guard let screenID = overlayController.show() else"))
        XCTAssertTrue(masNotes.contains("Overlay windows are created on demand only when a flight is about to be presented"))
        XCTAssertTrue(qaChecklist.contains("app launch does not create overlay windows before the first flight"))
        XCTAssertTrue(releaseChecklist.contains("overlay windows are created on demand after a trigger request"))
    }

    func testOverlayWindowsHideWhenNoFlightsRemainOnScreen() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let canvas = try sourceContent("Sources/FlyByApp/Overlay/FlightCanvasView.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(canvas.contains("func activeScreenIDs() -> Set<String>"))
        XCTAssertTrue(canvas.contains("func clearHitRegions(for screenID: String)"))
        XCTAssertTrue(overlay.contains("func hideIdleCanvases(activeScreenIDs: Set<String>)"))
        XCTAssertTrue(overlay.contains("store.clearHitRegions(for: screenID)"))
        XCTAssertTrue(overlay.contains("canvas.window.orderOut(nil)"))
        XCTAssertTrue(center.contains("overlayController.hideIdleCanvases(activeScreenIDs: store.activeScreenIDs())"))
        XCTAssertTrue(qaChecklist.contains("idle overlay windows hide after the last flight leaves a display"))
        XCTAssertTrue(releaseChecklist.contains("idle overlay windows hide after the last flight leaves a display"))
    }

    func testPassthroughOverlayUsesWindowLevelMousePassthroughOutsideAircraftRegions() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let hitTesting = try sourceContent("Sources/FlyByCore/FlightHitTesting.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(overlay.contains("ignoresMouseEvents = true"))
        XCTAssertTrue(overlay.contains("var interactiveRegionsProvider: () -> [CGRect]"))
        XCTAssertTrue(overlay.contains("private var mousePassThroughTimer: Timer?"))
        XCTAssertTrue(overlay.contains("var pointerHoverStateUpdater:"))
        XCTAssertTrue(overlay.contains("_ allowsNewHover: Bool"))
        XCTAssertTrue(overlay.contains("func startMousePassThroughTracking()"))
        XCTAssertTrue(overlay.contains("func stopMousePassThroughTracking()"))
        XCTAssertTrue(overlay.contains("func updateMousePassThrough(at screenPoint: NSPoint = NSEvent.mouseLocation)"))
        XCTAssertTrue(overlay.contains("convertPoint(fromScreen: screenPoint)"))
        XCTAssertTrue(overlay.contains("pointerHoverStateUpdater(windowPoint, boundsHeight, pointerDidMove)"))
        XCTAssertTrue(overlay.contains("ignoresMouseEvents = !shouldCaptureMouse"))
        XCTAssertTrue(overlay.contains("window.interactiveRegionsProvider"))
        XCTAssertTrue(overlay.contains("window.pointerHoverStateUpdater"))
        XCTAssertTrue(overlay.contains("window.startMousePassThroughTracking()"))
        XCTAssertTrue(overlay.contains("canvas.window.stopMousePassThroughTracking()"))
        XCTAssertTrue(hitTesting.contains("isUsableHitRegion"))
        XCTAssertTrue(hitTesting.contains("!isEmpty"))

        XCTAssertTrue(qaChecklist.contains("transparent areas keep the overlay window in mouse-event passthrough mode"))
        XCTAssertTrue(qaChecklist.contains("zero-sized aircraft hit regions do not capture transparent clicks"))
        XCTAssertTrue(releaseChecklist.contains("overlay window defaults to mouse-event passthrough outside aircraft hit regions"))
        XCTAssertTrue(releaseChecklist.contains("zero-sized aircraft hit regions do not capture transparent clicks"))
    }

    func testPassthroughOverlayCoversAllSpacesAndFullscreenAuxiliarySpaces() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(overlay.contains("NSWindow.Level.statusBar.rawValue + 1"))
        XCTAssertTrue(overlay.contains(".canJoinAllSpaces"))
        XCTAssertTrue(overlay.contains(".fullScreenAuxiliary"))
        XCTAssertTrue(overlay.contains(".stationary"))
        XCTAssertTrue(overlay.contains(".ignoresCycle"))
        XCTAssertTrue(qaChecklist.contains("overlay joins all spaces and appears above fullscreen-compatible spaces"))
        XCTAssertTrue(releaseChecklist.contains("overlay joins all spaces and appears above fullscreen-compatible spaces"))
    }

    func testOverlayKeepsActiveFlightsScopedToTheirLaunchScreen() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let canvas = try sourceContent("Sources/FlyByApp/Overlay/FlightCanvasView.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(overlay.contains("private var screenCanvases: [String: ScreenCanvas] = [:]"))
        XCTAssertTrue(overlay.contains("func show(on screen: NSScreen? = nil) -> String?"))
        XCTAssertTrue(overlay.contains("screenIdentifier(for: targetScreen)"))
        XCTAssertTrue(overlay.contains("FlightCanvasView(store: store, screenID: screenID)"))
        XCTAssertTrue(overlay.contains("store.hitRegions(for: screenID)"))

        XCTAssertTrue(canvas.contains("@Published private var assignments: [FlightID: String] = [:]"))
        XCTAssertTrue(canvas.contains("@Published private var hoveredFlightIDs: Set<FlightID> = []"))
        XCTAssertTrue(canvas.contains("func launch(_ payload: FlightPayload, on screenID: String)"))
        XCTAssertTrue(canvas.contains("func flights(for screenID: String) -> [FlightPayload]"))
        XCTAssertTrue(canvas.contains("func updateHitRegions(_ regions: [FlightID: CGRect], for screenID: String)"))
        XCTAssertTrue(canvas.contains("allowsNewHover: Bool"))
        XCTAssertTrue(canvas.contains("isPointerHovering: store.isHovered(flight.id)"))
        XCTAssertTrue(canvas.contains("ForEach(store.flights(for: screenID))"))

        XCTAssertTrue(center.contains("guard let screenID = overlayController.show() else"))
        XCTAssertTrue(center.contains("store.launch(adjustedPayload, on: screenID)"))

        XCTAssertTrue(qaChecklist.contains("active flights remain on their original display"))
        XCTAssertTrue(releaseChecklist.contains("active flights remain pinned to the display they launched on"))
    }

    func testOverlayScreenSelectionDoesNotForceUnwrapWhenDisplaysAreUnavailable() throws {
        let overlay = try sourceContent("Sources/FlyByApp/Overlay/PassthroughWindow.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let palette = try sourceContent("Sources/FlyByApp/CommandPalette/CommandPaletteWindowController.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(overlay.contains("func show(on screen: NSScreen? = nil) -> String?"))
        XCTAssertTrue(overlay.contains("guard let targetScreen = screen ?? Self.preferredScreen() else"))
        XCTAssertTrue(overlay.contains("static func preferredScreen() -> NSScreen?"))
        XCTAssertFalse(overlay.contains("NSScreen.main!"))

        XCTAssertTrue(center.contains("guard let screenID = overlayController.show() else"))
        XCTAssertTrue(center.contains("console.log.noDisplay"))
        XCTAssertTrue(center.contains("status: .warn"))
        XCTAssertTrue(palette.contains("guard let screen = OverlayWindowController.preferredScreen() else"))
        XCTAssertTrue(qaChecklist.contains("no available display is logged instead of crashing"))
    }

    func testFlightCenterSchedulesFlightsIndependentlyPerLaunchScreen() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let scheduler = try sourceContent("Sources/FlyByCore/FlightScheduler.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let prdCoverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(scheduler.contains("public struct FlightScheduleBoard"))
        XCTAssertTrue(scheduler.contains("maxActiveFlightsPerScreen"))
        XCTAssertTrue(scheduler.contains("maxQueuedFlightsPerScreen"))
        XCTAssertTrue(scheduler.contains("schedulersByScreen"))
        XCTAssertTrue(scheduler.contains("flightScreens"))
        XCTAssertTrue(scheduler.contains("overloadSuppressionUntil"))
        XCTAssertTrue(scheduler.contains("return .suppressed"))
        XCTAssertTrue(scheduler.contains("return .queueFull"))
        XCTAssertTrue(scheduler.contains("normalizedBurstWindow"))
        XCTAssertTrue(scheduler.contains("burstWindow.isFinite && burstWindow > 0 ? burstWindow : 1.0"))

        XCTAssertTrue(center.contains("private var scheduleBoard = FlightScheduleBoard(maxActiveFlightsPerScreen: 10, maxQueuedFlightsPerScreen: 50, burstLimitPerScreen: 20)"))
        XCTAssertFalse(center.contains("private var scheduler = FlightScheduler"))
        XCTAssertTrue(center.contains("guard let screenID = overlayController.show() else"))
        XCTAssertTrue(center.contains("let result = scheduleBoard.submit(request, on: screenID"))
        XCTAssertTrue(center.contains("private func present(_ payload: FlightPayload, status: FlightLogEntry.Status, on screenID: String, countsAsPilotFlight: Bool)"))
        // Overload warnings reach present() but must not inflate lifetime stats or the streak.
        XCTAssertTrue(center.contains("if countsAsPilotFlight {"))
        XCTAssertTrue(center.contains("store.launch(adjustedPayload, on: screenID)"))
        XCTAssertTrue(center.contains("guard let completion = scheduleBoard.complete(id: id)"))
        XCTAssertTrue(center.contains("present(payload, status: .success, on: completion.screenID, countsAsPilotFlight: result.countsAsPilotFlight)"))
        XCTAssertTrue(center.contains("present(payload, status: .warn, on: completion.screenID, countsAsPilotFlight: result.countsAsPilotFlight)"))
        XCTAssertTrue(center.contains("case .suppressed:"))
        XCTAssertTrue(center.contains("case .queueFull(let limit):"))
        XCTAssertTrue(center.contains("console.log.queueFull"))

        XCTAssertTrue(qaChecklist.contains("more than 10 active flights queue per display"))
        XCTAssertTrue(qaChecklist.contains("queue is bounded"))
        XCTAssertTrue(qaChecklist.contains("burst overload suppresses additional requests in the same one-second window"))
        XCTAssertTrue(releaseChecklist.contains("max active aircraft remains at 10 per display"))
        XCTAssertTrue(releaseChecklist.contains("bounded queue"))
        XCTAssertTrue(releaseChecklist.contains("burst overload suppresses additional requests in the same one-second window"))
        XCTAssertTrue(masNotes.contains("burst overload suppresses additional requests in the same one-second window"))
        XCTAssertTrue(prdCoverage.contains("bounded per-display queue"))
        XCTAssertTrue(prdCoverage.contains("queueFull"))
    }

    func testAutomatedReleaseGateScansForPrivateFocusAPIsBeforeAppStoreReview() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_private_api_guard.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(releaseGate.contains("Scripts/check_app_store_private_api_guard.sh"))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_app_store_private_api_guard.sh"))
        XCTAssertTrue(qaChecklist.contains("no private APIs are used for Focus mode detection"))
        XCTAssertTrue(masNotes.contains("does not use private Focus APIs"))

        guard FileManager.default.fileExists(atPath: scriptURL.path) else { return }

        let script = try sourceContent("Scripts/check_app_store_private_api_guard.sh")
        XCTAssertTrue(script.contains("SOURCE_ROOTS"))
        XCTAssertTrue(script.contains("INFocusStatusCenter"))
        XCTAssertTrue(script.contains("com.apple.ncprefs"))

        let fixtureRootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("PrivateAPIGuardFixture")
        try FileManager.default.createDirectory(
            at: fixtureRootURL,
            withIntermediateDirectories: true
        )
        try """
        import Foundation

        let unsafeFocusProbe = "INFocusStatusCenter"
        """.write(to: fixtureRootURL.appendingPathComponent("UnsafeFocusProbe.swift"), atomically: true, encoding: .utf8)

        let result = try runAppStorePrivateAPIGuard(environment: ["SOURCE_ROOTS": fixtureRootURL.path])

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Private API guard failed."))
        XCTAssertTrue(result.output.contains("INFocusStatusCenter"))
    }

    func testSwiftPackageExcludesXcodeOnlyAppResources() throws {
        let package = try sourceContent("Package.swift")

        XCTAssertTrue(package.contains("name: \"FlyByApp\""))
        XCTAssertTrue(package.contains("exclude: [\"Resources\"]"))
    }

    func testXcodeSharedSchemeIncludesCoreTests() throws {
        let schemeFile = packageRoot().appendingPathComponent("FlyBy.xcodeproj/xcshareddata/xcschemes/FlyBy.xcscheme")
        let content = try String(contentsOf: schemeFile, encoding: .utf8)

        XCTAssertTrue(content.contains("BlueprintName = \"FlyBy\""))
        XCTAssertTrue(content.contains("BlueprintName = \"FlyByCoreTests\""))
        XCTAssertTrue(content.contains("BuildableName = \"FlyByCoreTests.xctest\""))
    }

    func testAppBundleEmbedsCLIHelperAndSettingsInstallCommandUsesBundledPath() throws {
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let factory = try sourceContent("Sources/FlyByCore/CLIInstallCommandFactory.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let appScheme = try sourceContent("FlyBy.xcodeproj/xcshareddata/xcschemes/FlyBy.xcscheme")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(project.contains("Copy flyby CLI helper"))
        XCTAssertTrue(project.contains("EXECUTABLE_NAME = \"FlyByApp\""))
        XCTAssertTrue(project.contains("$CONTENTS_FOLDER_PATH/MacOS/flyby"))
        XCTAssertFalse(project.contains("$UNLOCALIZED_RESOURCES_FOLDER_PATH/bin"))
        XCTAssertTrue(project.contains("$BUILT_PRODUCTS_DIR/flyby"))
        XCTAssertTrue(project.contains("remoteInfo = FlyByCLI"))
        XCTAssertTrue(appScheme.contains("BlueprintName = \"FlyByCLI\""))
        XCTAssertTrue(factory.contains("sudo mkdir -p"))
        XCTAssertTrue(factory.contains("sudo ln -shf"))
        XCTAssertFalse(factory.contains("sudo ln -sfn"))
        XCTAssertTrue(settings.contains("CLIInstallCommandFactory.command(appBundlePath: Bundle.main.bundlePath)"))
        XCTAssertTrue(settings.contains("center.cliBridgeStatus.installCommandButtonTitle"))
        XCTAssertTrue(settings.contains(".disabled(!center.cliBridgeStatus.canCopyInstallCommand)"))
        XCTAssertTrue(settings.contains("settings.engine.cli.hint"))
        XCTAssertFalse(settings.contains("/Applications/FlyBy.app/Contents/Resources/bin/flyby"))
        XCTAssertFalse(settings.contains("/Applications/FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(qaChecklist.contains("CLI install command creates `/usr/local/bin` before linking"))
        XCTAssertTrue(qaChecklist.contains("current app bundle's `Contents/MacOS/flyby`"))
        XCTAssertTrue(qaChecklist.contains("CLI install command uses macOS `ln -shf`"))
        XCTAssertTrue(qaChecklist.contains("CLI install copy button is disabled when the bundled helper is missing"))
        XCTAssertTrue(masNotes.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(masNotes.contains("standard macOS executable location"))
        XCTAssertTrue(masNotes.contains("copy button is disabled when the bundled helper is missing"))
        XCTAssertTrue(masNotes.contains("CLI install command creates the destination directory before linking"))
        XCTAssertTrue(masNotes.contains("CLI install command uses macOS `ln -shf`"))
        XCTAssertTrue(releaseChecklist.contains("FlyBy.app/Contents/MacOS/flyby"))
        XCTAssertTrue(releaseChecklist.contains("CLI install command uses macOS `ln -shf`"))
        XCTAssertTrue(releaseChecklist.contains("CLI install copy button disables when the bundled helper is missing"))
    }

    func testEngineCLIInstallButtonExplainsCopyOnlyMASBoundary() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(settings.contains("private var cliInstallButtonHelp: String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(\"settings.engine.cli.help.available\", for: center.resolvedLanguage)"))
        XCTAssertTrue(settings.contains(".help(cliInstallButtonHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.engine.cli.a11yLabel\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.engine.cli.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(center.cliBridgeStatus.displayValue(for: center.resolvedLanguage))"))

        XCTAssertTrue(qaChecklist.contains("Settings CLI install copy button exposes copy-only tooltip and accessibility hint"))
        XCTAssertTrue(releaseChecklist.contains("Settings CLI install copy button exposes copy-only tooltip and accessibility hint"))
        XCTAssertTrue(masNotes.contains("FlyBy never executes the copied CLI install command itself"))
    }

    func testCLIInstallBoundaryGuardRejectsSilentGlobalCommandInstallation() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_cli_install_boundary.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(releaseGate.contains("Scripts/check_cli_install_boundary.sh"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_cli_install_boundary.sh"))
        XCTAssertTrue(qaChecklist.contains("CLI install boundary guard"))
        XCTAssertTrue(masNotes.contains("FlyBy never executes the copied CLI install command itself"))

        guard FileManager.default.fileExists(atPath: scriptURL.path) else { return }

        let fixtureRootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("CLIInstallBoundaryFixture")
        try? FileManager.default.removeItem(at: fixtureRootURL)
        try FileManager.default.createDirectory(
            at: fixtureRootURL,
            withIntermediateDirectories: true
        )
        try """
        import Foundation

        func silentlyInstallFlyByCLI() throws {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", "sudo ln -shf /Applications/FlyBy.app/Contents/MacOS/flyby /usr/local/bin/flyby"]
            try process.run()
        }
        """.write(to: fixtureRootURL.appendingPathComponent("SilentCLIInstall.swift"), atomically: true, encoding: .utf8)

        let result = try runCLIInstallBoundaryGuard(environment: ["SOURCE_ROOTS": fixtureRootURL.path])

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("CLI install boundary guard failed."))
        XCTAssertTrue(result.output.contains("/usr/local/bin/flyby"))
    }

    func testCLIInstallBoundaryGuardRejectsSilentInstallExecutionEvenInAllowedUICopyFiles() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_cli_install_boundary.sh")
        let script = try sourceContent("Scripts/check_cli_install_boundary.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(script.contains("CLI_INSTALL_EXECUTION_PATTERNS"))
        XCTAssertTrue(releaseChecklist.contains("CLI install boundary guard also scans allowed UI copy files for process execution"))
        XCTAssertTrue(qaChecklist.contains("CLI install boundary guard also scans allowed UI copy files for process execution"))
        XCTAssertTrue(masNotes.contains("Allowed UI files may display or copy the install command, but are still scanned for process execution"))

        let fixtureRootURL = packageRoot()
            .appendingPathComponent(".build")
            .appendingPathComponent("ReleaseMetadataTests")
            .appendingPathComponent("AllowedCLIInstallBoundaryFixture")
        let allowedSettingsFixtureURL = fixtureRootURL
            .appendingPathComponent("Sources")
            .appendingPathComponent("FlyByApp")
            .appendingPathComponent("Preferences")
            .appendingPathComponent("FlyBySettingsView.swift")
        try? FileManager.default.removeItem(at: fixtureRootURL)
        try FileManager.default.createDirectory(
            at: allowedSettingsFixtureURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        import Foundation
        import SwiftUI

        struct FlyBySettingsView: View {
            var body: some View {
                Button("Install") {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/bin/sh")
                    process.arguments = ["-c", "sudo ln -shf /Applications/FlyBy.app/Contents/MacOS/flyby /usr/local/bin/flyby"]
                    try? process.run()
                }
            }
        }
        """.write(to: allowedSettingsFixtureURL, atomically: true, encoding: .utf8)

        let result = try runCLIInstallBoundaryGuard(environment: ["SOURCE_ROOTS": fixtureRootURL.path])

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("CLI install boundary guard failed."))
        XCTAssertTrue(result.output.contains("App Store-unsafe CLI install execution pattern"))
        XCTAssertTrue(result.output.contains("FlyBySettingsView.swift"))
        XCTAssertTrue(result.output.contains("Process()"))
    }

    func testCLIHelperTargetDeclaresStandaloneSandboxSigningMetadata() throws {
        let generator = try sourceContent("Scripts/generate_xcode_project.py")
        let project = try sourceContent("FlyBy.xcodeproj/project.pbxproj")
        let entitlements = try NSDictionary(contentsOf: packageRoot().appendingPathComponent("Xcode/FlyByCLI.entitlements")).unwrap()
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertEqual(entitlements["com.apple.security.app-sandbox"] as? Bool, true)
        XCTAssertEqual(entitlements["com.apple.security.network.client"] as? Bool, true)
        XCTAssertNil(entitlements["com.apple.security.inherit"])
        XCTAssertTrue(generator.contains("\"CODE_SIGN_ENTITLEMENTS\": \"Xcode/FlyByCLI.entitlements\""))
        XCTAssertTrue(generator.contains("\"CREATE_INFOPLIST_SECTION_IN_BINARY\": \"YES\""))
        XCTAssertTrue(generator.contains("\"OTHER_CODE_SIGN_FLAGS\": \"$(inherited) -i $(PRODUCT_BUNDLE_IDENTIFIER)\""))
        XCTAssertTrue(generator.contains("\"PRODUCT_BUNDLE_IDENTIFIER\": \"$(FLYBY_PRODUCT_BUNDLE_IDENTIFIER).CLI\""))
        XCTAssertTrue(project.contains("CODE_SIGN_ENTITLEMENTS = \"Xcode/FlyByCLI.entitlements\""))
        XCTAssertTrue(project.contains("CREATE_INFOPLIST_SECTION_IN_BINARY = \"YES\""))
        XCTAssertTrue(project.contains("OTHER_CODE_SIGN_FLAGS = \"$(inherited) -i $(PRODUCT_BUNDLE_IDENTIFIER)\""))
        XCTAssertTrue(project.contains("PRODUCT_BUNDLE_IDENTIFIER = \"$(FLYBY_PRODUCT_BUNDLE_IDENTIFIER).CLI\""))
        XCTAssertTrue(masNotes.contains("The CLI helper has its own sandbox entitlements"))
        XCTAssertTrue(releaseChecklist.contains("Validate `FlyBy.app/Contents/MacOS/flyby` code signing identifier and entitlements"))
    }

    func testReleaseReviewDocsCoverAppStoreAndManualQA() throws {
        let masNotes = try String(contentsOf: packageRoot().appendingPathComponent("MAS_REVIEW_NOTES.md"), encoding: .utf8)
        let qaChecklist = try String(contentsOf: packageRoot().appendingPathComponent("QA_CHECKLIST.md"), encoding: .utf8)
        let releaseChecklist = try String(contentsOf: packageRoot().appendingPathComponent("RELEASE_CHECKLIST.md"), encoding: .utf8)

        XCTAssertTrue(masNotes.contains("App Sandbox"))
        XCTAssertTrue(masNotes.contains("localhost"))
        XCTAssertTrue(masNotes.contains("NSLocalNetworkUsageDescription"))
        XCTAssertTrue(masNotes.contains("/usr/local/bin"))
        XCTAssertTrue(qaChecklist.contains("transparent click-through"))
        XCTAssertTrue(qaChecklist.contains("URL scheme"))
        XCTAssertTrue(qaChecklist.contains("Mac App Store"))
        XCTAssertTrue(qaChecklist.contains("Manual visual QA"))
        XCTAssertTrue(releaseChecklist.contains("user-run visual QA"))
    }

    func testAppStoreSubmissionMetadataPacketIsPreparedForReview() throws {
        let metadataURL = packageRoot().appendingPathComponent("APP_STORE_SUBMISSION.md")
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.fileExists(atPath: metadataURL.path))
        XCTAssertTrue(metadata.contains("## App Store Connect Metadata"))
        XCTAssertTrue(metadata.contains("App Name: FlyBy"))
        XCTAssertTrue(metadata.contains("Promotional Text:"))
        XCTAssertTrue(metadata.contains("Primary Category: Developer Tools"))
        XCTAssertTrue(metadata.contains("SKU: TODO"))
        XCTAssertTrue(metadata.contains("Copyright: TODO"))
        XCTAssertTrue(metadata.contains("Age Rating: TODO"))
        XCTAssertTrue(metadata.contains("Age Rating Questionnaire:"))
        XCTAssertTrue(metadata.contains("Price Tier: TODO"))
        XCTAssertTrue(metadata.contains("Pricing Target: USD 4.99 lifetime purchase."))
        XCTAssertTrue(metadata.contains("Content Rights: FlyBy uses native vector shapes. No third-party media is bundled."))
        XCTAssertTrue(metadata.contains("USD 4.99"))
        XCTAssertTrue(metadata.contains("Keywords:"))
        XCTAssertTrue(metadata.contains("## Product Description"))
        XCTAssertTrue(metadata.contains("When code finishes, FlyBy turns the moment into a full-screen native flight."))
        XCTAssertTrue(metadata.contains("## Privacy And Data"))
        XCTAssertTrue(metadata.contains("No tracking"))
        XCTAssertTrue(metadata.contains("No collected data"))
        XCTAssertTrue(metadata.contains("UserDefaults"))
        XCTAssertTrue(metadata.contains("localhost"))
        XCTAssertTrue(metadata.contains("## App Review Information"))
        XCTAssertTrue(metadata.contains("App Review Contact Name: TODO"))
        XCTAssertTrue(metadata.contains("App Review Contact Email: TODO"))
        XCTAssertTrue(metadata.contains("App Review Contact Phone: TODO"))
        XCTAssertTrue(metadata.contains("Sign-in Required: No"))
        XCTAssertTrue(metadata.contains("Demo Account: Not required"))
        XCTAssertTrue(metadata.contains("## Review Notes"))
        XCTAssertTrue(metadata.contains("App Review Notes Text:"))
        XCTAssertTrue(metadata.contains("MAS_REVIEW_NOTES.md"))
        XCTAssertTrue(metadata.contains("curl 'http://localhost:9999/fly?msg=Review%20Trigger&skin=rocket'"))
        XCTAssertTrue(metadata.contains("open 'flyby://fly?msg=URL%20Scheme%20Review&skin=airplane'"))
        XCTAssertTrue(metadata.contains("optional CLI"))
        XCTAssertTrue(metadata.contains("/usr/local/bin"))
        XCTAssertTrue(metadata.contains("Final Support, Marketing, and Privacy Policy URLs must contain no whitespace or trailing notes"))
        XCTAssertTrue(metadata.contains("Keywords must be comma-separated without empty entries or extra spaces around commas."))
        XCTAssertTrue(metadata.contains("Pricing Target must stay USD 4.99 lifetime purchase for the V1.0 App Store release."))
        XCTAssertTrue(metadata.contains("Content Rights must keep confirming that no third-party media is bundled."))
        XCTAssertTrue(metadata.contains("## Assets To Capture"))
        XCTAssertTrue(metadata.contains("15-second marketing GIF"))
        XCTAssertTrue(metadata.contains("manual visual QA"))

        XCTAssertTrue(releaseChecklist.contains("APP_STORE_SUBMISSION.md"))
        XCTAssertTrue(qaChecklist.contains("APP_STORE_SUBMISSION.md"))
        XCTAssertTrue(coverage.contains("App Store submission metadata lives in `APP_STORE_SUBMISSION.md`"))
    }

    func testAppStoreSubmissionMetadataKeywordsStayWithinAppStoreConnectLimit() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let keywords = try metadataField("Keywords", in: metadata)

        XCTAssertLessThanOrEqual(keywords.utf8.count, 100)
        XCTAssertFalse(keywords.localizedCaseInsensitiveContains("FlyBy"))
    }

    func testAppStoreSubmissionMetadataKeywordsAvoidThirdPartyAppAndCompanyNames() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let keywords = try metadataField("Keywords", in: metadata)
        let restrictedTerms = ["Cursor", "Claude", "Codex", "VS Code", "Visual Studio Code", "SwiftUI"]

        for term in restrictedTerms {
            XCTAssertFalse(
                keywords.localizedCaseInsensitiveContains(term),
                "Keywords should avoid platform, framework, app, or company names: \(term)"
            )
        }
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsMalformedKeywordSeparators() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MalformedKeywordSeparatorsAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No objectionable content, accounts, purchases, gambling, ads, or unrestricted web access.
        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.
        - Price Tier: Price Point 4.99
        - Keywords: build alert,, localhost
        - Support URL: https://example.com/flyby/support
        - Marketing URL: https://example.com/flyby
        - Privacy Policy URL: https://example.com/flyby/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Keywords must not contain empty comma-separated entries"))
        XCTAssertTrue(result.output.contains("Keywords must not include leading or trailing spaces around comma-separated terms"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsMissingCommercialAndReviewFacts() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MissingCommercialAndReviewFactsAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No objectionable content, accounts, purchases, gambling, ads, or unrestricted web access.
        - Content Rights: Third-party launch media still needs review.
        - Pricing Target: Free launch promo.
        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.
        - Price Tier: Tier 5
        - Keywords: build alert,localhost,menu bar
        - Support URL: https://example.com/flyby/support
        - Marketing URL: https://example.com/flyby
        - Privacy Policy URL: https://example.com/flyby/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: Please launch FlyBy and review the menu bar app.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Pricing Target must confirm USD 4.99 lifetime purchase"))
        XCTAssertTrue(result.output.contains("Content Rights must confirm no third-party media is bundled"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention localhost trigger testing"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention URL scheme trigger testing"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention transparent click-through overlay behavior"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention optional CLI install boundaries"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention no account requirement"))
        XCTAssertTrue(result.output.contains("App Review Notes Text must mention no analytics or telemetry"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsReviewNotesMissingTelemetryStatement() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MissingTelemetryReviewNotesAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Content Rights: FlyBy uses native vector shapes. No third-party media is bundled.
        - Pricing Target: USD 4.99 lifetime purchase.
        - Price Tier: Tier 5
        - Keywords: build alert,localhost,menu bar
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent click-through overlay optional CLI does not install no account no analytics.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Review Notes Text must explicitly mention no telemetry"))
    }

    func testAppStoreSubmissionMetadataSubtitleStaysWithinAppStoreConnectLimit() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let subtitle = try metadataField("Subtitle", in: metadata)

        XCTAssertLessThanOrEqual(subtitle.count, 30)
    }

    func testAppStoreSubmissionMetadataNameAndDescriptionStayWithinAppStoreConnectLimits() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let appName = try metadataField("App Name", in: metadata)
        let description = try metadataSection(
            "## Product Description",
            before: "## Privacy And Data",
            in: metadata
        )

        XCTAssertGreaterThanOrEqual(appName.count, 2)
        XCTAssertLessThanOrEqual(appName.count, 30)
        XCTAssertFalse(description.isEmpty)
        XCTAssertLessThanOrEqual(description.count, 4_000)
    }

    func testAppStoreSubmissionMetadataPromotionalTextStaysWithinAppStoreConnectLimit() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let promotionalText = try metadataField("Promotional Text", in: metadata)

        XCTAssertFalse(promotionalText.isEmpty)
        XCTAssertLessThanOrEqual(promotionalText.count, 170)
    }

    func testAppStoreSubmissionMetadataAgeRatingIsTrackedForFinalSubmission() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")

        XCTAssertEqual(try metadataField("Age Rating", in: metadata), "TODO, complete the App Store Connect age rating questionnaire and confirm the final generated rating before submission.")
        XCTAssertTrue(try metadataField("Age Rating Questionnaire", in: metadata).contains("expected global age rating is 4+"))
    }

    func testAppStoreSubmissionMetadataSKUAndCopyrightAreTrackedForFinalSubmission() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")

        XCTAssertEqual(try metadataField("SKU", in: metadata), "TODO, set the final App Store Connect SKU before creating or saving the app record; suggested stable value: flyby-macos-1.")
        XCTAssertEqual(try metadataField("Copyright", in: metadata), "TODO, set the final App Store copyright year and legal owner before submission, for example: 2026 <Legal Owner>.")
        XCTAssertTrue(metadata.contains("SKU must use only letters, numbers, hyphens, periods, or underscores."))
        XCTAssertTrue(metadata.contains("Copyright should be entered without the leading copyright symbol."))
    }

    func testAppStoreSubmissionMetadataAppReviewContactFieldsAreTrackedForFinalSubmission() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")

        XCTAssertEqual(try metadataField("App Review Contact Name", in: metadata), "TODO, set the final App Review contact name before submission.")
        XCTAssertEqual(try metadataField("App Review Contact Email", in: metadata), "TODO, set the final App Review contact email before submission.")
        XCTAssertEqual(try metadataField("App Review Contact Phone", in: metadata), "TODO, set the final App Review contact phone number before submission.")
        XCTAssertEqual(try metadataField("Sign-in Required", in: metadata), "No")
        XCTAssertEqual(try metadataField("Demo Account", in: metadata), "Not required; FlyBy has no account system.")
    }

    func testAppStoreSubmissionMetadataReviewNotesTextIsReadyForAppReviewField() throws {
        let metadata = try sourceContent("APP_STORE_SUBMISSION.md")
        let notes = try metadataField("App Review Notes Text", in: metadata)

        XCTAssertFalse(notes.isEmpty)
        XCTAssertLessThanOrEqual(notes.utf8.count, 4_000)
        XCTAssertTrue(notes.contains("localhost"))
        XCTAssertTrue(notes.contains("URL scheme"))
        XCTAssertTrue(notes.contains("transparent"))
        XCTAssertTrue(notes.contains("no account"))
        XCTAssertTrue(notes.contains("optional CLI"))
        XCTAssertTrue(notes.contains("does not install"))
        XCTAssertTrue(notes.contains("no analytics"))
        XCTAssertTrue(notes.contains("no telemetry"))
    }

    func testSupportAndMarketingPageDraftsArePreparedForPublicHosting() throws {
        let support = try sourceContent("SUPPORT.md")
        let marketing = try sourceContent("MARKETING_PAGE.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(support.contains("# FlyBy Support"))
        XCTAssertTrue(support.contains("Localhost trigger"))
        XCTAssertTrue(support.contains("URL scheme"))
        XCTAssertTrue(support.contains("optional command-line bridge"))
        XCTAssertTrue(support.contains("Strict Safety"))
        XCTAssertTrue(support.contains("Privacy"))
        XCTAssertTrue(support.contains("App Store"))

        XCTAssertTrue(marketing.contains("# FlyBy"))
        XCTAssertTrue(marketing.contains("When code finishes"))
        XCTAssertTrue(marketing.contains("full-screen completion flights"))
        XCTAssertTrue(marketing.contains("localhost webhook"))
        XCTAssertTrue(marketing.contains("URL scheme"))
        XCTAssertTrue(marketing.contains("optional CLI"))
        XCTAssertTrue(marketing.contains("15-second marketing GIF"))
        XCTAssertTrue(marketing.contains("Mac App Store"))

        XCTAssertTrue(appStoreSubmission.contains("Support page draft: `SUPPORT.md`"))
        XCTAssertTrue(appStoreSubmission.contains("Marketing page draft: `MARKETING_PAGE.md`"))
        XCTAssertTrue(releaseChecklist.contains("Publish `SUPPORT.md`"))
        XCTAssertTrue(releaseChecklist.contains("Publish `MARKETING_PAGE.md`"))
        XCTAssertTrue(qaChecklist.contains("Support URL points to the published `SUPPORT.md` content"))
        XCTAssertTrue(qaChecklist.contains("Marketing URL points to the published `MARKETING_PAGE.md` content"))
        XCTAssertTrue(coverage.contains("Public support and marketing page drafts live in `SUPPORT.md` and `MARKETING_PAGE.md`"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptWarnsUntilStorefrontURLsAndPricingAreFinal() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_submission_metadata.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(releaseGate.contains("Scripts/check_app_store_submission_metadata.sh"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_app_store_submission_metadata.sh --strict"))
        XCTAssertTrue(qaChecklist.contains("Scripts/check_app_store_submission_metadata.sh --strict"))

        let nonStrict = try runAppStoreSubmissionMetadataCheck()
        XCTAssertEqual(nonStrict.status, 0)
        XCTAssertTrue(nonStrict.output.contains("App Store submission metadata is not ready for submission."))
        XCTAssertTrue(nonStrict.output.contains("Support URL is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Marketing URL is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Privacy Policy URL is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Price tier is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("SKU is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Copyright is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Age Rating is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("App Review Contact Name is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("App Review Contact Email is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("App Review Contact Phone is still TODO"))

        let strict = try runAppStoreSubmissionMetadataCheck(arguments: ["--strict"])
        XCTAssertEqual(strict.status, 1)
        XCTAssertTrue(strict.output.contains("App Store submission metadata is not ready for submission."))
        XCTAssertTrue(strict.output.contains("Price tier is still TODO"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsMalformedFinalStorefrontValues() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MalformedAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: Unrated
        - Age Rating Questionnaire:
        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.
        - Price Tier: USD 4.99
        - Keywords: developer tools,FlyBy,localhost
        - Support URL: ftp://flyby.local/support
        - Marketing URL: flyby.example
        - Privacy Policy URL: http://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Support URL must be an https:// URL"))
        XCTAssertTrue(result.output.contains("Marketing URL must be an https:// URL"))
        XCTAssertTrue(result.output.contains("Privacy Policy URL must be an https:// URL"))
        XCTAssertTrue(result.output.contains("Price tier must be a final App Store price tier label"))
        XCTAssertTrue(result.output.contains("Age Rating must not be Unrated for App Store publishing"))
        XCTAssertTrue(result.output.contains("Age Rating Questionnaire summary is empty"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsMalformedSKUAndCopyright() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MalformedSKUAndCopyrightAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: FlyBy Store SKU
        - Copyright: 2026
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("SKU must use only letters, numbers, hyphens, periods, or underscores"))
        XCTAssertTrue(result.output.contains("Copyright must be a final App Store copyright value"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsOverlongKeywords() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/OverlongKeywordsAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: developer tools,AI coding,build notification,localhost,menu bar,SwiftUI,productivity,webhook,CLI,Cursor,Claude,Codex
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Keywords must be 100 bytes or fewer"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsOverlongPromotionalText() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/OverlongPromotionalTextAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: FlyBy celebrates completed local builds, terminal jobs, scripts, and AI coding runs with full-screen native flights, interactive hover pauses, click dismissals, menu bar controls, snippets, and local-only privacy.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Promotional Text must be 170 characters or fewer"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsMissingReviewContactInformation() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/MissingReviewContactAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name:
        - App Review Contact Email: reviewer
        - App Review Contact Phone: voice only
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Review Contact Name is empty"))
        XCTAssertTrue(result.output.contains("App Review Contact Email must be a valid email address"))
        XCTAssertTrue(result.output.contains("App Review Contact Phone must include a phone number"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsOverlongReviewNotesText() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/OverlongReviewNotesAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let oversizedNotes = String(repeating: "localhost URL scheme transparent overlay optional CLI does not install no account. ", count: 70)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: \(oversizedNotes)

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Review Notes Text must be 4000 bytes or fewer"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsThirdPartyKeywordNames() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/ThirdPartyKeywordNamesAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,Cursor,Claude,Codex
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Keywords must not include platform, framework, app, or company names"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsPlatformAndFrameworkKeywordNames() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/PlatformKeywordNamesAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,SwiftUI,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Keywords must not include platform, framework, app, or company names"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsOverlongSubtitle() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/OverlongSubtitleAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen completion flights for developers
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Subtitle must be 30 characters or fewer"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsOverlongNameAndDescription() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/OverlongNameAndDescriptionAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let oversizedDescription = String(repeating: "FlyBy launches local completion flights for developer workflows. ", count: 80)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy Native Completion Flight Console
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: AI coding,build alert,localhost
        - Support URL: https://flyby.example/support
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        \(oversizedDescription)

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Name must be 30 characters or fewer"))
        XCTAssertTrue(result.output.contains("Product Description must be 4000 characters or fewer"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsEmptyFinalStorefrontValues() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/EmptyAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: developer tools,FlyBy,localhost
        - Support URL:
        - Marketing URL: https://flyby.example
        - Privacy Policy URL: https://flyby.example/privacy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Support URL is empty"))
    }

    func testAppStoreSubmissionMetadataReadinessScriptRejectsFinalStorefrontURLsWithTrailingText() throws {
        let metadataURL = packageRoot()
            .appendingPathComponent(".build/metadata-fixtures/TrailingTextAppStoreSubmission.md")
        try? FileManager.default.removeItem(at: metadataURL.deletingLastPathComponent())
        try FileManager.default.createDirectory(at: metadataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        # FlyBy App Store Submission Packet

        ## App Store Connect Metadata

        - App Name: FlyBy
        - Subtitle: Full-screen build flights
        - Promotional Text: Full-screen completion flights for local developer workflows.
        - Primary Category: Developer Tools
        - SKU: flyby-macos-1
        - Copyright: 2026 FlyBy Release Owner
        - Age Rating: 4+
        - Age Rating Questionnaire: No restricted web, chat, user-generated content, mature content, gambling, or location features.
        - Price Tier: Tier 5
        - Keywords: developer tools,FlyBy,localhost
        - Support URL: https://flyby.example/support final
        - Marketing URL: https://flyby.example landing
        - Privacy Policy URL: https://flyby.example/privacy policy

        ## Product Description

        FlyBy is a localhost completion flight tool.

        ## Privacy And Data

        - No tracking
        - No collected data
        - UserDefaults stores preferences.
        - localhost triggers stay local.

        ## App Review Information

        - App Review Contact Name: Release Owner
        - App Review Contact Email: review@example.com
        - App Review Contact Phone: +1 555 010 9999
        - Sign-in Required: No
        - Demo Account: Not required; FlyBy has no account system.

        ## Review Notes

        - App Review Notes Text: localhost URL scheme transparent overlay optional CLI does not install no account.

        See MAS_REVIEW_NOTES.md.

        ## Assets To Capture

        - 15-second marketing GIF
        """.write(to: metadataURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreSubmissionMetadataCheck(
            arguments: ["--strict"],
            metadataFile: metadataURL
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Support URL must be an https:// URL"))
        XCTAssertTrue(result.output.contains("Marketing URL must be an https:// URL"))
        XCTAssertTrue(result.output.contains("Privacy Policy URL must be an https:// URL"))
    }

    func testAppStoreVisualAssetsManifestAndReadinessGateTrackSubmissionMedia() throws {
        let assetsURL = packageRoot().appendingPathComponent("APP_STORE_VISUAL_ASSETS.md")
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_app_store_visual_assets.sh")
        let assets = try sourceContent("APP_STORE_VISUAL_ASSETS.md")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let strictGate = try sourceContent("Scripts/check_release_submission_ready.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.fileExists(atPath: assetsURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(assets.contains("Overall Status: PENDING"))
        XCTAssertTrue(assets.contains("Release Candidate Build: TODO"))
        XCTAssertTrue(assets.contains("Asset Owner: TODO"))
        XCTAssertTrue(assets.contains("Capture Date: TODO"))
        XCTAssertTrue(assets.contains("App Store Screenshot Directory: TODO"))
        XCTAssertTrue(assets.contains("Menu Bar Console Screenshot: TODO"))
        XCTAssertTrue(assets.contains("Settings Screenshot: TODO"))
        XCTAssertTrue(assets.contains("Marketing GIF: TODO"))
        XCTAssertTrue(assets.contains("No screenshots or screen control are performed by this thread"))
        XCTAssertTrue(assets.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(assets.contains("Release Candidate Build uses the format"))
        XCTAssertTrue(assets.contains("Capture Date uses ISO format"))

        XCTAssertTrue(releaseGate.contains("Scripts/check_app_store_visual_assets.sh"))
        XCTAssertTrue(strictGate.contains("Scripts/check_app_store_visual_assets.sh --strict"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_app_store_visual_assets.sh --strict"))
        XCTAssertTrue(qaChecklist.contains("APP_STORE_VISUAL_ASSETS.md"))
        XCTAssertTrue(appStoreSubmission.contains("APP_STORE_VISUAL_ASSETS.md"))
        XCTAssertTrue(coverage.contains("App Store visual asset inventory lives in `APP_STORE_VISUAL_ASSETS.md`"))

        let nonStrict = try runAppStoreVisualAssetsCheck()
        XCTAssertEqual(nonStrict.status, 0)
        XCTAssertTrue(nonStrict.output.contains("App Store visual assets are not ready for submission."))
        XCTAssertTrue(nonStrict.output.contains("Overall Status is still PENDING"))
        XCTAssertTrue(nonStrict.output.contains("App Store Screenshot Directory is still TODO"))
        XCTAssertTrue(nonStrict.output.contains("Marketing GIF is still TODO"))

        let strict = try runAppStoreVisualAssetsCheck(arguments: ["--strict"])
        XCTAssertEqual(strict.status, 1)
        XCTAssertTrue(strict.output.contains("App Store visual assets are not ready for submission."))
    }

    func testAppStoreVisualAssetsReadinessScriptAcceptsExistingFinalAssetPaths() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/visual-assets-fixtures/ReadyVisualAssets")
        let screenshotsURL = rootURL.appendingPathComponent("Screenshots")
        let menuURL = rootURL.appendingPathComponent("menu-console.png")
        let settingsURL = rootURL.appendingPathComponent("settings.jpg")
        let gifURL = rootURL.appendingPathComponent("flyby-launch.gif")
        let manifestURL = rootURL.appendingPathComponent("APP_STORE_VISUAL_ASSETS.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: screenshotsURL, withIntermediateDirectories: true)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: screenshotsURL.appendingPathComponent("overview.png"))
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: menuURL)
        try Data([0xFF, 0xD8, 0xFF]).write(to: settingsURL)
        try Data("GIF89a".utf8).write(to: gifURL)

        try """
        # FlyBy App Store Visual Assets

        Overall Status: READY
        Release Candidate Build: 1.0 (42)
        Asset Owner: Release Owner
        Capture Date: 2026-06-06

        App Store Screenshot Directory: \(screenshotsURL.path)
        Menu Bar Console Screenshot: \(menuURL.path)
        Settings Screenshot: \(settingsURL.path)
        Marketing GIF: \(gifURL.path)

        - [x] App Store screenshots captured from the release candidate.
        - [x] Menu bar console screenshot captured from the release candidate.
        - [x] Settings screenshot captured from the release candidate.
        - [x] 15-second marketing GIF captured from the release candidate.
        - [x] Asset filenames are final for App Store Connect upload.

        No screenshots or screen control are performed by this thread.
        Use VISUAL_QA_RUNBOOK.md before marking these assets ready.
        """.write(to: manifestURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreVisualAssetsCheck(arguments: ["--strict"], visualAssetsFile: manifestURL)

        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("App Store visual assets are ready for submission."))
    }

    func testAppStoreVisualAssetsReadinessScriptRejectsFutureCaptureDate() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/visual-assets-fixtures/FutureCaptureDate")
        let screenshotsURL = rootURL.appendingPathComponent("Screenshots")
        let menuURL = rootURL.appendingPathComponent("menu-console.png")
        let settingsURL = rootURL.appendingPathComponent("settings.jpg")
        let gifURL = rootURL.appendingPathComponent("flyby-launch.gif")
        let manifestURL = rootURL.appendingPathComponent("APP_STORE_VISUAL_ASSETS.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: screenshotsURL, withIntermediateDirectories: true)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: screenshotsURL.appendingPathComponent("overview.png"))
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: menuURL)
        try Data([0xFF, 0xD8, 0xFF]).write(to: settingsURL)
        try Data("GIF89a".utf8).write(to: gifURL)

        try """
        # FlyBy App Store Visual Assets

        Overall Status: READY
        Release Candidate Build: 1.0 (42)
        Asset Owner: Release Owner
        Capture Date: 2999-01-01

        App Store Screenshot Directory: \(screenshotsURL.path)
        Menu Bar Console Screenshot: \(menuURL.path)
        Settings Screenshot: \(settingsURL.path)
        Marketing GIF: \(gifURL.path)

        - [x] App Store screenshots captured from the release candidate.
        - [x] Menu bar console screenshot captured from the release candidate.
        - [x] Settings screenshot captured from the release candidate.
        - [x] 15-second marketing GIF captured from the release candidate.
        - [x] Asset filenames are final for App Store Connect upload.

        No screenshots or screen control are performed by this thread.
        Use VISUAL_QA_RUNBOOK.md before marking these assets ready.
        """.write(to: manifestURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreVisualAssetsCheck(arguments: ["--strict"], visualAssetsFile: manifestURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Capture Date must not be in the future"))
    }

    func testAppStoreVisualAssetsReadinessScriptRejectsMissingFinalAssetFiles() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/visual-assets-fixtures/MissingVisualAssets")
        let manifestURL = rootURL.appendingPathComponent("APP_STORE_VISUAL_ASSETS.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try """
        # FlyBy App Store Visual Assets

        Overall Status: READY
        Release Candidate Build: 1.0 (42)
        Asset Owner: Release Owner
        Capture Date: 2026-06-06

        App Store Screenshot Directory: \(rootURL.appendingPathComponent("Screenshots").path)
        Menu Bar Console Screenshot: \(rootURL.appendingPathComponent("menu-console.png").path)
        Settings Screenshot: \(rootURL.appendingPathComponent("settings.png").path)
        Marketing GIF: \(rootURL.appendingPathComponent("flyby-launch.gif").path)

        - [x] App Store screenshots captured from the release candidate.
        - [x] Menu bar console screenshot captured from the release candidate.
        - [x] Settings screenshot captured from the release candidate.
        - [x] 15-second marketing GIF captured from the release candidate.
        - [x] Asset filenames are final for App Store Connect upload.

        No screenshots or screen control are performed by this thread.
        Use VISUAL_QA_RUNBOOK.md before marking these assets ready.
        """.write(to: manifestURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreVisualAssetsCheck(arguments: ["--strict"], visualAssetsFile: manifestURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("App Store Screenshot Directory does not exist"))
        XCTAssertTrue(result.output.contains("Menu Bar Console Screenshot does not exist"))
        XCTAssertTrue(result.output.contains("Marketing GIF does not exist"))
    }

    func testAppStoreVisualAssetsReadinessScriptRejectsMalformedReleaseCandidateMetadata() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/visual-assets-fixtures/MalformedVisualAssetMetadata")
        let screenshotsURL = rootURL.appendingPathComponent("Screenshots")
        let menuURL = rootURL.appendingPathComponent("menu-console.png")
        let settingsURL = rootURL.appendingPathComponent("settings.jpg")
        let gifURL = rootURL.appendingPathComponent("flyby-launch.gif")
        let manifestURL = rootURL.appendingPathComponent("APP_STORE_VISUAL_ASSETS.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: screenshotsURL, withIntermediateDirectories: true)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: screenshotsURL.appendingPathComponent("overview.png"))
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: menuURL)
        try Data([0xFF, 0xD8, 0xFF]).write(to: settingsURL)
        try Data("GIF89a".utf8).write(to: gifURL)

        try """
        # FlyBy App Store Visual Assets

        Overall Status: READY
        Release Candidate Build: release candidate
        Asset Owner: Release Owner
        Capture Date: June 6 2026

        App Store Screenshot Directory: \(screenshotsURL.path)
        Menu Bar Console Screenshot: \(menuURL.path)
        Settings Screenshot: \(settingsURL.path)
        Marketing GIF: \(gifURL.path)

        - [x] App Store screenshots captured from the release candidate.
        - [x] Menu bar console screenshot captured from the release candidate.
        - [x] Settings screenshot captured from the release candidate.
        - [x] 15-second marketing GIF captured from the release candidate.
        - [x] Asset filenames are final for App Store Connect upload.

        No screenshots or screen control are performed by this thread.
        Use VISUAL_QA_RUNBOOK.md before marking these assets ready.
        """.write(to: manifestURL, atomically: true, encoding: .utf8)

        let result = try runAppStoreVisualAssetsCheck(arguments: ["--strict"], visualAssetsFile: manifestURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Release Candidate Build must use version/build format like 1.0 (42)"))
        XCTAssertTrue(result.output.contains("Capture Date must use YYYY-MM-DD format"))
    }

    func testManualQASignoffGateTracksVisualAndMarketingReleaseEvidence() throws {
        let signoffURL = packageRoot().appendingPathComponent("MANUAL_QA_SIGNOFF.md")
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_manual_qa_signoff.sh")
        let signoff = try sourceContent("MANUAL_QA_SIGNOFF.md")
        let script = try sourceContent("Scripts/check_manual_qa_signoff.sh")
        let releaseGate = try sourceContent("Scripts/verify_release_gates.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.fileExists(atPath: signoffURL.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(signoff.contains("Overall Status: PENDING"))
        XCTAssertTrue(signoff.contains("Release Candidate Build: TODO"))
        XCTAssertTrue(signoff.contains("Release Owner: TODO"))
        XCTAssertTrue(signoff.contains("QA Date: TODO"))
        XCTAssertTrue(signoff.contains("Overlay visual parity"))
        XCTAssertTrue(signoff.contains("Hover and click feel"))
        XCTAssertTrue(signoff.contains("Multi-display routing"))
        XCTAssertTrue(signoff.contains("Transparent click-through"))
        XCTAssertTrue(signoff.contains("Menu bar console and Settings"))
        XCTAssertTrue(signoff.contains("Localhost webhook"))
        XCTAssertTrue(signoff.contains("URL scheme trigger"))
        XCTAssertTrue(signoff.contains("15-second marketing GIF"))
        XCTAssertTrue(signoff.contains("App Store screenshots"))
        XCTAssertTrue(signoff.contains("Menu bar console screenshot"))
        XCTAssertTrue(signoff.contains("Settings screenshot"))
        XCTAssertTrue(signoff.contains("no screenshots or screen control"))
        XCTAssertTrue(signoff.contains("Release Candidate Build uses the format"))
        XCTAssertTrue(signoff.contains("QA Date uses ISO format"))
        XCTAssertTrue(script.contains("require_text \"App Store screenshots\""))
        XCTAssertTrue(script.contains("require_text \"Menu bar console screenshot\""))
        XCTAssertTrue(script.contains("require_text \"Settings screenshot\""))

        XCTAssertTrue(releaseGate.contains("Scripts/check_manual_qa_signoff.sh"))
        XCTAssertTrue(releaseChecklist.contains("Scripts/check_manual_qa_signoff.sh --strict"))
        XCTAssertTrue(qaChecklist.contains("MANUAL_QA_SIGNOFF.md"))
        XCTAssertTrue(appStoreSubmission.contains("MANUAL_QA_SIGNOFF.md"))
        XCTAssertTrue(coverage.contains("Manual QA signoff lives in `MANUAL_QA_SIGNOFF.md`"))

        let nonStrict = try runManualQASignoffCheck()
        XCTAssertEqual(nonStrict.status, 0)
        XCTAssertTrue(nonStrict.output.contains("Manual QA signoff is not ready for submission."))
        XCTAssertTrue(nonStrict.output.contains("Overall Status is still PENDING"))
        XCTAssertTrue(nonStrict.output.contains("unchecked manual QA items remain"))

        let strict = try runManualQASignoffCheck(arguments: ["--strict"])
        XCTAssertEqual(strict.status, 1)
        XCTAssertTrue(strict.output.contains("Manual QA signoff is not ready for submission."))
    }

    func testManualQASignoffGateRejectsMalformedReadyMetadata() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/manual-qa-fixtures/MalformedReadySignoff")
        let signoffURL = rootURL.appendingPathComponent("MANUAL_QA_SIGNOFF.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try """
        # FlyBy Manual QA Signoff

        This file records the release owner checks that require direct visual inspection on the target Mac. Keep it as `PENDING` until the release candidate has been reviewed on real displays.

        Overall Status: DONE
        Release Candidate Build: release candidate
        Release Owner: Release Owner
        QA Date: June 6 2026

        ## Visual And Interaction Checks

        - [x] Overlay visual parity: paper plane, rocket, UFO, banners, trails, beam, plume, and dark native materials match the intended product feel.
        - [x] Hover and click feel: hover creates the intended pause/bob interaction, and click dismissal accelerates cleanly without stealing unrelated clicks.
        - [x] Transparent click-through: empty overlay regions pass mouse events to the app underneath.
        - [x] Multi-display routing: flights launch on the mouse display first, fall back to the frontmost-window display, and active flights stay pinned to their original display.
        - [x] Menu bar console and Settings: Launch, Hooks, Logs, Stats, Appearance, Engine, and Snippets surfaces are readable, polished, and remain in dark appearance.
        - [x] Localhost webhook: `curl 'http://localhost:9999/fly?msg=Build%20Success&skin=rocket'` triggers one rocket and logs the event.
        - [x] URL scheme trigger: `open 'flyby://fly?msg=Done&skin=airplane'` triggers one airplane and logs the event.
        - [x] Safety behavior: monitoring pause, detected fullscreen, detected screen sharing, and strict unknown-context mode route events to blocked logs.
        - [x] App Store screenshots: release owner captured the final App Store screenshot set from the release candidate build.
        - [x] Menu bar console screenshot: release owner captured the final console state with launch controls, logs, hooks, and stats.
        - [x] Settings screenshot: release owner captured the final Appearance, Engine, and Snippets tabs.
        - [x] 15-second marketing GIF: release owner captured the final full-screen flight moment from the release candidate build.

        ## Notes

        - This thread must use no screenshots or screen control, so these checks must be performed by the release owner on their own Mac display.
        - Use `VISUAL_QA_RUNBOOK.md` as the release-owner execution guide before checking the items above.
        - Replace `TODO` values above and change `Overall Status` to `READY` only after every manual checkbox is complete.
        """.write(to: signoffURL, atomically: true, encoding: .utf8)

        let result = try runManualQASignoffCheck(arguments: ["--strict"], signoffFile: signoffURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Overall Status must be READY before submission"))
        XCTAssertTrue(result.output.contains("Release Candidate Build must use version/build format like 1.0 (42)"))
        XCTAssertTrue(result.output.contains("QA Date must use YYYY-MM-DD format"))
    }

    func testManualQASignoffGateRejectsFutureQADate() throws {
        let rootURL = packageRoot()
            .appendingPathComponent(".build/manual-qa-fixtures/FutureQADateSignoff")
        let signoffURL = rootURL.appendingPathComponent("MANUAL_QA_SIGNOFF.md")

        try? FileManager.default.removeItem(at: rootURL)
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try """
        # FlyBy Manual QA Signoff

        This file records the release owner checks that require direct visual inspection on the target Mac. Keep it as `PENDING` until the release candidate has been reviewed on real displays.

        Overall Status: READY
        Release Candidate Build: 1.0 (42)
        Release Owner: Release Owner
        QA Date: 2999-01-01

        ## Visual And Interaction Checks

        - [x] Overlay visual parity: paper plane, rocket, UFO, banners, trails, beam, plume, and dark native materials match the intended product feel.
        - [x] Hover and click feel: hover creates the intended pause/bob interaction, and click dismissal accelerates cleanly without stealing unrelated clicks.
        - [x] Transparent click-through: empty overlay regions pass mouse events to the app underneath.
        - [x] Multi-display routing: flights launch on the mouse display first, fall back to the frontmost-window display, and active flights stay pinned to their original display.
        - [x] Menu bar console and Settings: Launch, Hooks, Logs, Stats, Appearance, Engine, and Snippets surfaces are readable, polished, and remain in dark appearance.
        - [x] Localhost webhook: `curl 'http://localhost:9999/fly?msg=Build%20Success&skin=rocket'` triggers one rocket and logs the event.
        - [x] URL scheme trigger: `open 'flyby://fly?msg=Done&skin=airplane'` triggers one airplane and logs the event.
        - [x] Safety behavior: monitoring pause, detected fullscreen, detected screen sharing, and strict unknown-context mode route events to blocked logs.
        - [x] App Store screenshots: release owner captured the final App Store screenshot set from the release candidate build.
        - [x] Menu bar console screenshot: release owner captured the final console state with launch controls, logs, hooks, and stats.
        - [x] Settings screenshot: release owner captured the final Appearance, Engine, and Snippets tabs.
        - [x] 15-second marketing GIF: release owner captured the final full-screen flight moment from the release candidate build.

        ## Notes

        - This thread must use no screenshots or screen control, so these checks must be performed by the release owner on their own Mac display.
        - Use `VISUAL_QA_RUNBOOK.md` as the release-owner execution guide before checking the items above.
        - Replace `TODO` values above and change `Overall Status` to `READY` only after every manual checkbox is complete.
        """.write(to: signoffURL, atomically: true, encoding: .utf8)

        let result = try runManualQASignoffCheck(arguments: ["--strict"], signoffFile: signoffURL)

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("QA Date must not be in the future"))
    }

    func testManualVisualQARunbookIsPreparedForReleaseOwnerExecution() throws {
        let runbookURL = packageRoot().appendingPathComponent("VISUAL_QA_RUNBOOK.md")
        let runbook = try sourceContent("VISUAL_QA_RUNBOOK.md")
        let signoff = try sourceContent("MANUAL_QA_SIGNOFF.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.fileExists(atPath: runbookURL.path))
        XCTAssertTrue(runbook.contains("# FlyBy Visual QA Runbook"))
        XCTAssertTrue(runbook.contains("This runbook is user-run"))
        XCTAssertTrue(runbook.contains("No screenshots or screen control are performed by this thread"))
        XCTAssertTrue(runbook.contains("Transparent click-through"))
        XCTAssertTrue(runbook.contains("Hover pause"))
        XCTAssertTrue(runbook.contains("Click warp"))
        XCTAssertTrue(runbook.contains("Multi-display routing"))
        XCTAssertTrue(runbook.contains("Localhost trigger"))
        XCTAssertTrue(runbook.contains("URL scheme trigger"))
        XCTAssertTrue(runbook.contains("Strict Safety"))
        XCTAssertTrue(runbook.contains("Source Colors"))
        XCTAssertTrue(runbook.contains("15-second marketing GIF"))
        XCTAssertTrue(runbook.contains("App Store screenshots"))
        XCTAssertTrue(runbook.contains("curl 'http://localhost:9999/fly?msg=Build%20Success&skin=rocket'"))
        XCTAssertTrue(runbook.contains("open 'flyby://fly?msg=Done&skin=airplane'"))

        XCTAssertTrue(signoff.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(releaseChecklist.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(qaChecklist.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(appStoreSubmission.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(coverage.contains("Manual visual QA runbook lives in `VISUAL_QA_RUNBOOK.md`"))
    }

    func testReleaseOwnerHandoffSummarizesFinalSubmissionSequence() throws {
        let handoffURL = packageRoot().appendingPathComponent("RELEASE_OWNER_HANDOFF.md")
        let handoff = try sourceContent("RELEASE_OWNER_HANDOFF.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.fileExists(atPath: handoffURL.path))
        XCTAssertTrue(handoff.contains("# FlyBy Release Owner Handoff"))
        XCTAssertTrue(handoff.contains("Xcode/FlyByRelease.xcconfig"))
        XCTAssertTrue(handoff.contains("FLYBY_DEVELOPMENT_TEAM"))
        XCTAssertTrue(handoff.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER"))
        XCTAssertTrue(handoff.contains("Support URL"))
        XCTAssertTrue(handoff.contains("Marketing URL"))
        XCTAssertTrue(handoff.contains("Privacy Policy URL"))
        XCTAssertTrue(handoff.contains("SKU is still TODO"))
        XCTAssertTrue(handoff.contains("Copyright is still TODO"))
        XCTAssertTrue(handoff.contains("Price tier is still TODO"))
        XCTAssertTrue(handoff.contains("Age Rating is still TODO"))
        XCTAssertTrue(handoff.contains("App Review Contact Name is still TODO"))
        XCTAssertTrue(handoff.contains("App Review Contact Email is still TODO"))
        XCTAssertTrue(handoff.contains("App Review Contact Phone is still TODO"))
        XCTAssertTrue(handoff.contains("Support URL is still TODO"))
        XCTAssertTrue(handoff.contains("Marketing URL is still TODO"))
        XCTAssertTrue(handoff.contains("Privacy Policy URL is still TODO"))
        XCTAssertTrue(handoff.contains("FLYBY_DEVELOPMENT_TEAM is missing"))
        XCTAssertTrue(handoff.contains("FLYBY_PRODUCT_BUNDLE_IDENTIFIER still uses placeholder app.flyby.FlyBy"))
        XCTAssertTrue(handoff.contains("Overall Status is still PENDING"))
        XCTAssertTrue(handoff.contains("Marketing GIF is still TODO"))
        XCTAssertTrue(handoff.contains("unchecked manual QA items remain"))
        XCTAssertTrue(handoff.contains("Price Point USD 4.99"))
        XCTAssertTrue(handoff.contains("Scripts/verify_release_gates.sh"))
        XCTAssertTrue(handoff.contains("Scripts/archive_app_store.sh"))
        XCTAssertTrue(handoff.contains("VISUAL_QA_RUNBOOK.md"))
        XCTAssertTrue(handoff.contains("MANUAL_QA_SIGNOFF.md"))
        XCTAssertTrue(handoff.contains("Scripts/check_release_submission_ready.sh"))
        XCTAssertTrue(handoff.contains("Upload the exported package to App Store Connect"))
        XCTAssertTrue(handoff.contains("Do not install the optional global CLI command silently"))

        XCTAssertTrue(appStoreSubmission.contains("RELEASE_OWNER_HANDOFF.md"))
        XCTAssertTrue(releaseChecklist.contains("RELEASE_OWNER_HANDOFF.md"))
        XCTAssertTrue(releaseChecklist.contains("final App Store Connect SKU"))
        XCTAssertTrue(releaseChecklist.contains("legal copyright value"))
        XCTAssertTrue(qaChecklist.contains("RELEASE_OWNER_HANDOFF.md"))
        XCTAssertTrue(coverage.contains("Release owner handoff lives in `RELEASE_OWNER_HANDOFF.md`"))
    }

    func testReleaseSubmissionReadinessGateAggregatesStrictPreSubmissionChecks() throws {
        let scriptURL = packageRoot().appendingPathComponent("Scripts/check_release_submission_ready.sh")
        let script = (try? sourceContent("Scripts/check_release_submission_ready.sh")) ?? ""
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let appStoreSubmission = try sourceContent("APP_STORE_SUBMISSION.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: scriptURL.path))
        XCTAssertTrue(script.contains("Scripts/verify_release_gates.sh"))
        XCTAssertTrue(script.contains("FLYBY_SKIP_AUTOMATED_RELEASE_GATES"))
        XCTAssertTrue(script.contains("FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES"))
        XCTAssertTrue(script.contains("Scripts/check_release_config.sh --strict"))
        XCTAssertTrue(script.contains("Scripts/check_app_store_submission_metadata.sh --strict"))
        XCTAssertTrue(script.contains("Scripts/check_app_store_privacy_answers.sh"))
        XCTAssertTrue(script.contains("Scripts/check_manual_qa_signoff.sh --strict"))
        XCTAssertTrue(script.contains("--archive-path PATH"))
        XCTAssertTrue(script.contains("ARCHIVE_PATH"))
        XCTAssertTrue(script.contains("SIGNED_APP_PATH=\"$ARCHIVE_PATH/Products/Applications/FlyBy.app\""))
        XCTAssertTrue(script.contains("Scripts/validate_signed_app_bundle.sh"))
        XCTAssertTrue(script.contains("\"$SIGNED_APP_PATH\""))
        XCTAssertTrue(script.contains("Scripts/validate_app_store_export.sh \"$EXPORT_PATH\""))
        XCTAssertTrue(script.contains("Signed archived app bundle"))
        XCTAssertTrue(script.contains("Release submission readiness failed."))
        XCTAssertTrue(script.contains("Release submission readiness passed."))

        XCTAssertTrue(releaseChecklist.contains("Scripts/check_release_submission_ready.sh"))
        XCTAssertTrue(releaseChecklist.contains("strict final App Store submission gate validates the App Store privacy answers"))
        XCTAssertTrue(releaseChecklist.contains("strict final App Store submission gate validates the signed archived app bundle"))
        XCTAssertTrue(qaChecklist.contains("Scripts/check_release_submission_ready.sh"))
        XCTAssertTrue(qaChecklist.contains("strict final App Store submission gate validates the App Store privacy answers"))
        XCTAssertTrue(qaChecklist.contains("strict final App Store submission gate validates the signed archived app bundle"))
        XCTAssertTrue(appStoreSubmission.contains("Scripts/check_release_submission_ready.sh"))
        XCTAssertTrue(appStoreSubmission.contains("App Store privacy answers"))
        XCTAssertTrue(appStoreSubmission.contains("signed archived app bundle"))
        XCTAssertTrue(coverage.contains("Strict App Store submission readiness gate"))
        XCTAssertTrue(coverage.contains("signed archived app bundle"))

        guard FileManager.default.isExecutableFile(atPath: scriptURL.path) else {
            return
        }

        let result = try runReleaseSubmissionReadinessCheck(
            environment: [
                "FLYBY_SKIP_AUTOMATED_RELEASE_GATES": "true",
                "FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES": "true"
            ]
        )
        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("Skipping automated release gates for test harness."))
        // Release signing config is now filled (real bundle ID + team), so it passes here;
        // its placeholder detection stays guarded by testReleaseConfigReadinessScriptListsAllPlaceholderProblems.
        XCTAssertTrue(result.output.contains("App Store submission metadata is not ready for submission."))
        XCTAssertTrue(result.output.contains("App Store privacy answers"))
        XCTAssertTrue(result.output.contains("Manual QA signoff is not ready for submission."))
        XCTAssertTrue(result.output.contains("Signed archived app bundle"))
        XCTAssertTrue(result.output.contains("missing app bundle"))
        XCTAssertTrue(result.output.contains("missing App Store export directory"))
        XCTAssertTrue(result.output.contains("Release submission readiness failed."))
    }

    func testReleaseSubmissionReadinessGateRejectsAutomatedGateSkipOutsideTestHarness() throws {
        let result = try runReleaseSubmissionReadinessCheck(
            environment: ["FLYBY_SKIP_AUTOMATED_RELEASE_GATES": "true"]
        )

        XCTAssertEqual(result.status, 2)
        XCTAssertTrue(result.output.contains("FLYBY_SKIP_AUTOMATED_RELEASE_GATES is reserved for the test harness"))
        XCTAssertFalse(result.output.contains("Skipping automated release gates for test harness."))
    }

    func testReleaseSubmissionReadinessGateRejectsArchivePathOutsideProjectBuildDirectory() throws {
        let script = try sourceContent("Scripts/check_release_submission_ready.sh")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let coverage = try sourceContent("PRD_COVERAGE.md")
        let unsafeArchivePath = "/private/tmp/FlyByReleaseSubmissionExternalArchive.xcarchive"

        XCTAssertTrue(script.contains("ARCHIVE_PATH and EXPORT_PATH must stay under the project .build directory"))
        XCTAssertTrue(releaseChecklist.contains("Strict submission gate archive/export paths resolve under the project .build directory"))
        XCTAssertTrue(qaChecklist.contains("Strict submission gate archive/export paths resolve under the project `.build` directory"))
        XCTAssertTrue(coverage.contains("Scripts/check_release_submission_ready.sh` keeps archive/export validation paths under the project `.build` directory"))

        let result = try runReleaseSubmissionReadinessCheck(
            arguments: [
                "--archive-path", unsafeArchivePath,
                "--export-path", ".build/exports/AppStore"
            ],
            environment: [
                "FLYBY_SKIP_AUTOMATED_RELEASE_GATES": "true",
                "FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES": "true"
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe release submission archive path"))
        XCTAssertTrue(result.output.contains(unsafeArchivePath))
        XCTAssertFalse(result.output.contains("Release signing and export config"))
    }

    func testReleaseSubmissionReadinessGateRejectsExportSymlinkEscapingProjectBuildDirectory() throws {
        let fileManager = FileManager.default
        let buildRootURL = packageRoot().appendingPathComponent(".build/ReleaseMetadataTests")
        let externalTargetURL = URL(fileURLWithPath: "/private/tmp/FlyByReleaseSubmissionExternalExportTarget")
        let exportLinkURL = buildRootURL.appendingPathComponent("EscapingSubmissionExport")

        try? fileManager.removeItem(at: exportLinkURL)
        try? fileManager.removeItem(at: externalTargetURL)
        try fileManager.createDirectory(at: buildRootURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: externalTargetURL, withIntermediateDirectories: true)
        try fileManager.createSymbolicLink(at: exportLinkURL, withDestinationURL: externalTargetURL)

        let result = try runReleaseSubmissionReadinessCheck(
            arguments: [
                "--archive-path", ".build/archives/FlyBy.xcarchive",
                "--export-path", exportLinkURL.path
            ],
            environment: [
                "FLYBY_SKIP_AUTOMATED_RELEASE_GATES": "true",
                "FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES": "true"
            ]
        )

        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("refusing to use unsafe release submission export path"))
        XCTAssertTrue(result.output.contains(exportLinkURL.path))
        XCTAssertFalse(result.output.contains("Release signing and export config"))
    }

    func testSystemSafetyDocsCoverInvalidFullscreenGeometryFalsePositives() throws {
        let detector = try sourceContent("Sources/FlyByCore/SystemContextDetector.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(detector.contains("isUsableFrame"))
        XCTAssertTrue(detector.contains("frame.width > 0"))
        XCTAssertTrue(detector.contains("frame.height > 0"))
        XCTAssertTrue(masNotes.contains("Invalid or zero-sized fullscreen geometry snapshots are ignored"))
        XCTAssertTrue(qaChecklist.contains("invalid or zero-sized fullscreen geometry does not block animations"))
        XCTAssertTrue(releaseChecklist.contains("invalid or zero-sized fullscreen geometry does not route triggers to logs"))
    }

    func testStrictSafetySettingExplainsUnknownContextLogOnlyBehavior() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains(".help(strictSafetyHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.engine.strictSafety.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.engine.strictSafety.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(center.strictSystemSafety ? LocalizationCatalog.text(\"common.enabled\", for: center.resolvedLanguage) : LocalizationCatalog.text(\"common.disabled\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains("private var strictSafetyHelp: String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(\"settings.engine.strictSafety.help\", for: center.resolvedLanguage)"))

        XCTAssertTrue(qaChecklist.contains("Strict Safety settings toggle exposes unknown-context log-only help and accessibility text"))
        XCTAssertTrue(releaseChecklist.contains("Strict Safety settings toggle exposes unknown-context log-only help and accessibility text"))
    }

    func testEngineSettingsExposesLanguagePickerBoundToPreference() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")

        XCTAssertTrue(settings.contains("Picker(LocalizationCatalog.text(\"settings.language.label\", for: center.resolvedLanguage), selection: $center.language)"))
        XCTAssertTrue(settings.contains(".tag(AppLanguage.system)"))
        XCTAssertTrue(settings.contains(".tag(AppLanguage.chinese)"))
        XCTAssertTrue(settings.contains(".tag(AppLanguage.english)"))
        XCTAssertTrue(settings.contains("private var languageOptionKey: String"))
    }

    func testLaunchAtLoginSettingExplainsServiceManagementState() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains(".help(launchAtLoginHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.engine.launchAtLogin.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.engine.launchAtLogin.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(center.launchAtLoginEnabled ? LocalizationCatalog.text(\"common.enabled\", for: center.resolvedLanguage) : LocalizationCatalog.text(\"common.disabled\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains("private var launchAtLoginHelp: String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(\"settings.engine.launchAtLogin.help\", for: center.resolvedLanguage)"))

        XCTAssertTrue(qaChecklist.contains("Launch at Login toggle exposes ServiceManagement help and accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Launch at Login toggle exposes ServiceManagement help and accessibility state"))
    }

    func testAppearanceSettingsControlsExplainSpeedAndScaleState() throws {
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(settings.contains(".help(speedSliderHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.appearance.speed.label\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.appearance.speed.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(LocalizationCatalog.text(center.presentationSettings.speedLabelKey, for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains("private var speedSliderHelp: String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.text(\"settings.appearance.speed.help\", for: center.resolvedLanguage)"))

        XCTAssertTrue(settings.contains(".help(scalePickerHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.appearance.scale.a11yLabel\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.appearance.scale.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(LocalizationCatalog.text(center.presentationSettings.scale.localizationKey, for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains("private var scalePickerHelp: String"))

        XCTAssertTrue(qaChecklist.contains("Appearance speed and scale controls expose help and accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Appearance speed and scale controls expose help and accessibility state"))
    }

    func testLaunchFrenzyControlExposesNativeHelpAndAccessibility() throws {
        let controlTab = try sourceContent("Sources/FlyByApp/Console/ConsoleControlTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(controlTab.contains(".help(LocalizationCatalog.text(\"console.control.frenzy.help\", for: center.resolvedLanguage))"))
        XCTAssertTrue(controlTab.contains(".accessibilityHint(LocalizationCatalog.text(\"console.control.frenzy.a11yHint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(controlTab.contains("console.control.frenzy.title"))

        XCTAssertTrue(qaChecklist.contains("Launch tab Multi-Engine Launch exposes help and accessibility state"))
        XCTAssertTrue(releaseChecklist.contains("Launch tab Multi-Engine Launch exposes help and accessibility state"))
    }

    func testPRDCoverageMatrixTracksAllProductRequirementsAndExternalGaps() throws {
        let coverage = try sourceContent("PRD_COVERAGE.md")

        for featureID in ["F-A1", "F-A2", "F-A3", "F-B1", "F-B2", "F-B3", "F-C1", "F-C2", "F-D1", "F-D2", "F-E1"] {
            XCTAssertTrue(coverage.contains(featureID), "Missing \(featureID)")
        }

        XCTAssertTrue(coverage.contains("Scripts/verify_release_gates.sh"))
        XCTAssertTrue(coverage.contains("Scripts/archive_app_store.sh` runs the same critical archive preflight guards before `xcodebuild archive"))
        XCTAssertTrue(coverage.contains("Scripts/check_app_store_private_api_guard.sh"))
        XCTAssertTrue(coverage.contains("Scripts/check_cli_install_boundary.sh"))
        XCTAssertTrue(coverage.contains("Scripts/check_swift_toolchain.sh"))
        XCTAssertTrue(coverage.contains("python3 Scripts/generate_xcode_project.py --check"))
        XCTAssertTrue(coverage.contains("python3 Scripts/generate_app_icon.py --check"))
        XCTAssertTrue(coverage.contains("Xcode/FlyByRelease.xcconfig"))
        XCTAssertTrue(coverage.contains("Manual visual QA"))
        XCTAssertTrue(coverage.contains("no screenshots or screen control"))
        XCTAssertTrue(coverage.contains("Mac App Store"))
        XCTAssertTrue(coverage.contains("Sources/FlyByApp/Overlay/PassthroughWindow.swift"))
        XCTAssertFalse(coverage.contains("Sources/FlyByApp/Overlay/OverlayWindowController.swift"))
    }

    func testPRDCoverageTracksConfigurableToolSpecificAircraftColorProfiles() throws {
        let coverage = try sourceContent("PRD_COVERAGE.md")

        XCTAssertTrue(coverage.contains("Configurable tool-specific aircraft color profiles"))
        XCTAssertTrue(coverage.contains("Source Colors"))
        XCTAssertTrue(coverage.contains("Codex"))
        XCTAssertTrue(coverage.contains("Claude Code"))
        XCTAssertTrue(coverage.contains("Cursor"))
        XCTAssertTrue(coverage.contains("UserDefaults"))
        XCTAssertTrue(coverage.contains("Display-unsafe persisted color values are ignored"))
        XCTAssertTrue(coverage.contains("Runtime Source Colors setters and flight payload constructors also reject display-unsafe values"))
    }

    func testProjectReadmePointsToNativeReleaseEntryPoint() throws {
        let readmeURL = packageRoot()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("README.md")
        let readme = try String(contentsOf: readmeURL, encoding: .utf8)

        XCTAssertTrue(readme.contains("Native macOS App"))
        XCTAssertTrue(readme.contains("macos/FlyBy/FlyBy.xcodeproj"))
        XCTAssertTrue(readme.contains("React/Vite prototype remains in `src/`"))
        XCTAssertTrue(readme.contains("Scripts/verify_release_gates.sh"))
        XCTAssertFalse(readme.contains("Run and deploy your AI Studio app"))
        XCTAssertFalse(readme.contains("View your app in AI Studio"))
    }

    func testWorkspaceReadmeDisambiguatesCanonicalNativeProjectPath() throws {
        let readmeURL = packageRoot()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("README.md")
        let readme = try String(contentsOf: readmeURL, encoding: .utf8)

        XCTAssertTrue(readme.contains("Canonical native project"))
        XCTAssertTrue(readme.contains("flyby/macos/FlyBy/FlyBy.xcodeproj"))
        XCTAssertTrue(readme.contains("flyby/macos/FlyBy/Scripts/verify_release_gates.sh"))
        XCTAssertTrue(readme.contains("The top-level `macos/` directory is not the release project."))
    }

    func testLocalTriggerServerIsExplicitlyRestrictedToLoopbackInterfaces() throws {
        let server = try sourceContent("Sources/FlyByApp/Networking/LocalTriggerServer.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(server.contains("parameters.requiredInterfaceType = .loopback"))
        XCTAssertTrue(masNotes.contains("loopback interface only"))
    }

    func testLocalTriggerServerSupportsBrowserPrivateNetworkPreflight() throws {
        let parser = try sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift")
        let server = try sourceContent("Sources/FlyByApp/Networking/LocalTriggerServer.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(parser.contains("Access-Control-Request-Method"))
        XCTAssertTrue(parser.contains("headerValue(named: \"Origin\""))
        XCTAssertTrue(parser.contains("isAllowedOriginHeaderValue"))
        XCTAssertTrue(parser.contains("scheme == \"http\" || scheme == \"https\""))
        XCTAssertTrue(parser.contains("caseInsensitiveCompare(\"GET\")"))
        XCTAssertTrue(server.contains("Access-Control-Allow-Origin: *"))
        XCTAssertTrue(server.contains("Access-Control-Allow-Methods: GET, OPTIONS"))
        XCTAssertTrue(server.contains("Access-Control-Allow-Private-Network: true"))
        XCTAssertTrue(masNotes.contains("Private Network Access preflight"))
        XCTAssertTrue(masNotes.contains("preflight requests must include exactly one non-empty `Origin` header and explicitly request `GET`"))
        XCTAssertTrue(masNotes.contains("Preflight `Origin` values must be valid `http` or `https` web origins"))
        XCTAssertTrue(qaChecklist.contains("Private Network Access"))
        XCTAssertTrue(qaChecklist.contains("preflight requests for missing or non-GET methods do not launch"))
        XCTAssertTrue(qaChecklist.contains("preflight requests without exactly one Origin header do not launch"))
        XCTAssertTrue(qaChecklist.contains("preflight requests with invalid or non-web Origin values do not launch"))
        XCTAssertTrue(releaseChecklist.contains("preflight requests for missing or non-GET methods do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("preflight requests without exactly one Origin header do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("preflight requests with invalid or non-web Origin values do not trigger animations"))
    }

    func testLocalTriggerServerAccumulatesFragmentedHTTPRequestHeaders() throws {
        let server = try sourceContent("Sources/FlyByApp/Networking/LocalTriggerServer.swift")
        let parser = try sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(parser.contains("public struct LocalTriggerHTTPRequestBuffer"))
        XCTAssertTrue(parser.contains("defaultMaximumHeaderBytes"))
        XCTAssertTrue(parser.contains("case awaitingMoreData"))
        XCTAssertTrue(parser.contains("case tooLarge"))
        XCTAssertTrue(server.contains("let buffer = LocalTriggerHTTPRequestBuffer()"))
        XCTAssertTrue(server.contains("receiveRequest(from: connection, buffer: buffer)"))
        XCTAssertTrue(server.contains("case .awaitingMoreData"))
        XCTAssertTrue(server.contains("case .tooLarge"))
        XCTAssertTrue(qaChecklist.contains("fragmented localhost request headers still trigger once complete"))
        XCTAssertTrue(masNotes.contains("Fragmented localhost request headers are accumulated"))
    }

    func testLocalTriggerServerReportsActualListenerLifecycleToConsoleStatus() throws {
        let lifecycle = try sourceContent("Sources/FlyByCore/LocalTriggerServerLifecycle.swift")
        let server = try sourceContent("Sources/FlyByApp/Networking/LocalTriggerServer.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(lifecycle.contains("public enum LocalTriggerServerLifecycle"))
        XCTAssertTrue(server.contains("private let onStateChange"))
        XCTAssertTrue(server.contains("stateUpdateHandler"))
        XCTAssertTrue(server.contains("case .ready"))
        XCTAssertTrue(server.contains("LocalTriggerServerLifecycle.listening(port: port)"))
        XCTAssertTrue(server.contains("case .failed(let error)"))
        XCTAssertTrue(server.contains("LocalTriggerServerLifecycle.unavailable(port: port"))
        XCTAssertTrue(center.contains("onStateChange: { lifecycle in"))
        XCTAssertTrue(center.contains("serverLifecycle = lifecycle"))
        XCTAssertFalse(center.contains("serverStatus = \"Listening :\\(port)\""))
        XCTAssertTrue(qaChecklist.contains("server status changes to Listening only after the listener reports ready"))
    }

    func testUnsupportedLocalhostHTTPRoutesAreRecordedAsBlockedLogs() throws {
        let server = try sourceContent("Sources/FlyByApp/Networking/LocalTriggerServer.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(server.contains("private let onRejected"))
        XCTAssertTrue(server.contains("onRejected: @escaping @Sendable (String) -> Void"))
        XCTAssertTrue(server.contains("case .unsupported"))
        XCTAssertTrue(server.contains("onRejected(LocalTriggerHTTPRejectionDiagnostic.summary(for: request))"))
        XCTAssertTrue(server.contains("Unreadable localhost request"))
        XCTAssertTrue(parserContainsHTTPAbsoluteTargetGuard())
        XCTAssertTrue(parserContainsHTTPAbsoluteTargetPortGuard())
        XCTAssertTrue(parserContainsHTTPRequestTargetFormGuard())
        XCTAssertTrue(parserContainsHTTPRequestLineGuard())
        XCTAssertTrue(parserContainsHTTPHostHeaderGuard())
        XCTAssertTrue(parserContainsHTTPHeaderLineSyntaxGuard())

        XCTAssertTrue(center.contains("onRejected: { requestLine in"))
        XCTAssertTrue(center.contains("console.log.rejectedRequest"))
        XCTAssertTrue(center.contains("status: .blocked"))
        XCTAssertTrue(center.contains("expectedWebhookPort: port"))
        XCTAssertTrue(server.contains("LocalTriggerHTTPRequestParser.parse(request, port: port)"))

        XCTAssertTrue(masNotes.contains("Unsupported localhost requests are recorded locally as blocked log entries"))
        XCTAssertTrue(masNotes.contains("Unsupported localhost request logs sanitize query strings, userinfo, and fragments"))
        XCTAssertTrue(masNotes.contains("Malformed HTTP request lines are rejected before any animation can launch"))
        XCTAssertTrue(masNotes.contains("Malformed HTTP header lines are rejected before any animation can launch"))
        XCTAssertTrue(masNotes.contains("Unsupported HTTP versions are rejected before any animation can launch"))
        XCTAssertTrue(masNotes.contains("Absolute-form HTTP request targets must use plain `http`"))
        XCTAssertTrue(masNotes.contains("`https` and other schemes are rejected"))
        XCTAssertTrue(masNotes.contains("Ambiguous request-targets between origin-form and absolute-form are rejected"))
        XCTAssertTrue(masNotes.contains("Request-targets with userinfo or fragments are rejected"))
        XCTAssertTrue(masNotes.contains("Explicit absolute-form ports must match the active FlyBy listener port"))
        XCTAssertTrue(masNotes.contains("Absolute-form localhost request targets without an explicit listener port are rejected"))
        XCTAssertTrue(masNotes.contains("App-level webhook URL parsing also requires the URL port to match the current Engine port"))
        XCTAssertTrue(masNotes.contains("Origin-form HTTP Host headers must include the active FlyBy listener port"))
        XCTAssertTrue(masNotes.contains("HTTP/1.1 requests without a Host header are rejected"))
        XCTAssertTrue(qaChecklist.contains("unsupported localhost paths do not animate and appear as blocked logs"))
        XCTAssertTrue(qaChecklist.contains("unsupported localhost request logs do not echo query strings, userinfo, or fragments"))
        XCTAssertTrue(qaChecklist.contains("malformed localhost request lines do not animate"))
        XCTAssertTrue(qaChecklist.contains("malformed localhost header lines do not animate"))
        XCTAssertTrue(qaChecklist.contains("unsupported HTTP versions do not animate"))
        XCTAssertTrue(qaChecklist.contains("ambiguous localhost request targets between origin-form and absolute-form do not animate"))
        XCTAssertTrue(qaChecklist.contains("localhost request targets with userinfo or fragments do not animate"))
        XCTAssertTrue(qaChecklist.contains("absolute-form localhost targets with HTTPS or other non-plain-HTTP schemes do not animate"))
        XCTAssertTrue(qaChecklist.contains("absolute-form localhost targets with mismatched ports do not animate"))
        XCTAssertTrue(qaChecklist.contains("absolute-form localhost targets without explicit listener ports do not animate"))
        XCTAssertTrue(qaChecklist.contains("app-level webhook URLs with missing or mismatched ports do not animate"))
        XCTAssertTrue(qaChecklist.contains("origin-form localhost requests without explicit Host ports do not animate"))
        XCTAssertTrue(qaChecklist.contains("origin-form localhost requests with non-loopback or mismatched Host headers do not animate"))
        XCTAssertTrue(qaChecklist.contains("HTTP/1.1 localhost requests without Host headers do not animate"))
        XCTAssertTrue(releaseChecklist.contains("unsupported paths return no animation and record a blocked log"))
        XCTAssertTrue(releaseChecklist.contains("unsupported localhost request logs do not echo query strings, userinfo, or fragments"))
        XCTAssertTrue(releaseChecklist.contains("malformed localhost request lines do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("malformed localhost header lines do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("unsupported HTTP versions do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("ambiguous localhost request targets between origin-form and absolute-form do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("localhost request targets with userinfo or fragments do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("absolute-form localhost targets with HTTPS or other non-plain-HTTP schemes do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("absolute-form localhost targets with mismatched ports do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("absolute-form localhost targets without explicit listener ports do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("app-level webhook URLs with missing or mismatched ports do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("origin-form localhost requests without explicit Host ports do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("origin-form localhost requests with non-loopback or mismatched Host headers do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("HTTP/1.1 localhost requests without Host headers do not trigger animations"))
    }

    func testExternalTriggersRejectUnsupportedSkinsBeforeLaunchingAnimations() throws {
        let triggerParser = try sourceContent("Sources/FlyByCore/FlightTriggerParser.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let cliParser = try sourceContent("Sources/FlyByCore/CLIArgumentParser.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(triggerParser.contains("case unsupportedSkin(String)"))
        XCTAssertTrue(triggerParser.contains("case malformedURLString"))
        XCTAssertTrue(triggerParser.contains("case duplicateQueryItem(String)"))
        XCTAssertTrue(triggerParser.contains("case unsupportedSource(String)"))
        XCTAssertTrue(triggerParser.contains("throw FlightTriggerParserError.unsupportedSkin"))
        XCTAssertTrue(triggerParser.contains("throw FlightTriggerParserError.unsupportedSource"))
        XCTAssertTrue(triggerParser.contains("throwIfDuplicateSemanticTriggerItems"))
        XCTAssertTrue(triggerParser.contains("percentEncodedQuery.replacingOccurrences(of: \"+\", with: \"%20\")"))
        XCTAssertTrue(center.contains("triggerRejectionMessage"))
        XCTAssertTrue(center.contains("FlightTriggerParserError.malformedURLString"))
        XCTAssertTrue(center.contains("FlightTriggerRejectionDiagnostic.message(urlString: urlString, error: error)"))
        XCTAssertTrue(triggerParser.contains("public enum FlightTriggerRejectionDiagnostic"))
        XCTAssertTrue(triggerParser.contains("sanitizedURLSummary"))
        XCTAssertFalse(center.contains("\"Rejected malformed trigger: \\(urlString)\""))
        XCTAssertFalse(center.contains("\"Rejected malformed trigger: \\(error.localizedDescription) \\(urlString)\""))
        XCTAssertTrue(cliParser.contains("case invalidSkin(String)"))
        XCTAssertTrue(cliParser.contains("case invalidSource(String)"))
        XCTAssertTrue(cliParser.contains("case duplicateOption(String)"))
        XCTAssertTrue(cliParser.contains("throw CLIArgumentParserError.invalidSkin"))
        XCTAssertTrue(cliParser.contains("throw CLIArgumentParserError.invalidSource"))
        XCTAssertTrue(cliParser.contains("throw CLIArgumentParserError.duplicateOption"))
        XCTAssertTrue(masNotes.contains("Unsupported `skin` values are rejected before any animation can launch"))
        XCTAssertTrue(masNotes.contains("Unsupported `source` values are rejected before any animation can launch"))
        XCTAssertTrue(masNotes.contains("missing or empty `skin` still defaults to the paper-plane skin"))
        XCTAssertTrue(masNotes.contains("Duplicate `msg` or `skin` query items are rejected as malformed triggers"))
        XCTAssertTrue(masNotes.contains("Form-style `+` characters in trigger query values are decoded as spaces"))
        XCTAssertTrue(masNotes.contains("App-level trigger rejection logs sanitize URL query strings, userinfo, and fragments"))
        XCTAssertTrue(masNotes.contains("Malformed app-level trigger URL strings are logged without echoing raw input"))
        XCTAssertTrue(masNotes.contains("Invalid CLI `source` values are rejected before contacting localhost"))
        XCTAssertTrue(masNotes.contains("Duplicate CLI `msg`, `skin`, `port`, or `source` options are rejected before contacting localhost"))
        XCTAssertTrue(qaChecklist.contains("invalid skin values do not animate and appear as blocked logs"))
        XCTAssertTrue(qaChecklist.contains("invalid source values do not animate and appear as blocked logs"))
        XCTAssertTrue(qaChecklist.contains("duplicate msg or skin query items do not animate and appear as blocked logs"))
        XCTAssertTrue(qaChecklist.contains("form-style plus signs in trigger messages display as spaces while encoded plus signs stay visible"))
        XCTAssertTrue(qaChecklist.contains("app-level trigger rejection logs do not echo query strings, userinfo, or fragments"))
        XCTAssertTrue(qaChecklist.contains("malformed app-level trigger URL strings do not echo raw input"))
        XCTAssertTrue(qaChecklist.contains("CLI bridge command `flyby --source slack` exits with an invalid source error before contacting localhost"))
        XCTAssertTrue(qaChecklist.contains("duplicate CLI msg, skin, port, or source options exit before contacting localhost"))
        XCTAssertTrue(releaseChecklist.contains("invalid skin values do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("invalid source values do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("duplicate msg or skin query items do not trigger animations"))
        XCTAssertTrue(releaseChecklist.contains("form-style plus signs in trigger messages display as spaces while encoded plus signs stay visible"))
        XCTAssertTrue(releaseChecklist.contains("app-level trigger rejection logs do not echo query strings, userinfo, or fragments"))
        XCTAssertTrue(releaseChecklist.contains("malformed app-level trigger URL strings do not echo raw input"))
        XCTAssertTrue(releaseChecklist.contains("invalid CLI source values exit before contacting localhost"))
        XCTAssertTrue(releaseChecklist.contains("duplicate CLI msg, skin, port, or source options exit before contacting localhost"))
    }

    func testFlightLogsLimitExternalDiagnosticMessageLengthForConsoleAndPersistence() throws {
        let models = try sourceContent("Sources/FlyByCore/FlightModels.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(models.contains("public static let maximumMessageLength = 160"))
        XCTAssertTrue(models.contains("private static func normalizedMessage"))
        XCTAssertTrue(models.contains("guard !singleLine.isEmpty else { return \"Log event\" }"))
        XCTAssertTrue(models.contains("split(whereSeparator: { $0.isWhitespace }).joined(separator: \" \")"))
        XCTAssertTrue(masNotes.contains("External diagnostic log messages are capped before being stored"))
        XCTAssertTrue(masNotes.contains("External trigger messages and diagnostics are normalized to single-line text"))
        XCTAssertTrue(masNotes.contains("Blank log messages fall back to a readable local placeholder"))
        XCTAssertTrue(qaChecklist.contains("oversized malformed trigger logs are capped before persistence"))
        XCTAssertTrue(qaChecklist.contains("multi-line trigger messages collapse to a single-line banner and log entry"))
        XCTAssertTrue(qaChecklist.contains("blank log messages display a readable fallback"))
        XCTAssertTrue(releaseChecklist.contains("oversized malformed trigger diagnostics are capped in logs"))
        XCTAssertTrue(releaseChecklist.contains("multi-line trigger messages collapse to single-line console and banner text"))
        XCTAssertTrue(releaseChecklist.contains("blank log messages display a readable fallback"))
    }

    func testConsoleWebhookTestUsesRealLocalhostTriggerParserPath() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(center.contains("func launchWebhookTest()"))
        XCTAssertTrue(center.contains("http://localhost:\\(port)/fly?msg=Webhook%20Received&skin=rocket"))
        XCTAssertTrue(center.contains("handle(urlString: urlString)"))
        XCTAssertTrue(hooks.contains("center.launchWebhookTest()"))
        XCTAssertFalse(hooks.contains("MOCK:"))
        XCTAssertTrue(qaChecklist.contains("test webhook uses the localhost trigger parser path"))
    }

    func testCLIUsesEphemeralSessionForLocalhostTriggers() throws {
        let cli = try sourceContent("Sources/FlyByCLI/main.swift")

        XCTAssertTrue(cli.contains("URLSessionConfiguration.ephemeral"))
        XCTAssertTrue(cli.contains("configuration.timeoutIntervalForRequest = 2.0"))
        XCTAssertTrue(cli.contains("configuration.timeoutIntervalForResource = 2.0"))
        XCTAssertTrue(cli.contains("URLSession(configuration: configuration)"))
        XCTAssertTrue(cli.contains("CLITriggerURLFactory.url(for: command)"))
    }

    func testCLILocalhostTriggersPreserveCLISourceForLogs() throws {
        let factory = try sourceContent("Sources/FlyByCore/CLITriggerURLFactory.swift")
        let cliParser = try sourceContent("Sources/FlyByCore/CLIArgumentParser.swift")
        let parser = try sourceContent("Sources/FlyByCore/FlightTriggerParser.swift")
        let masNotes = try sourceContent("MAS_REVIEW_NOTES.md")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(cliParser.contains("case invalidSource(String)"))
        XCTAssertTrue(cliParser.contains("--source cli|codex|cursor|vscode|claude|claude-code"))
        XCTAssertTrue(cliParser.contains("FlightSource.externalTriggerSource(rawValue: value)"))
        XCTAssertTrue(factory.contains("URLQueryItem(name: \"source\", value: command.request.source.rawValue)"))
        let models = try sourceContent("Sources/FlyByCore/FlightModels.swift")
        XCTAssertTrue(models.contains("\"claude code\""))
        XCTAssertTrue(models.contains("\"vs code\""))
        XCTAssertTrue(parser.contains("sourceOverride(defaultSource: transportSource)"))
        XCTAssertTrue(parser.contains("FlightSource.externalTriggerSource(rawValue: value)"))
        XCTAssertTrue(masNotes.contains("CLI requests stamp `source=cli`"))
        XCTAssertTrue(masNotes.contains("CLI requests may override the source with `--source codex` or `--source claude-code`"))
        XCTAssertTrue(masNotes.contains("Human-readable source aliases such as `Claude Code` and `VS Code` map to their configured tool colors"))
        XCTAssertTrue(qaChecklist.contains("CLI-triggered flight log rows show the CLI source label"))
        XCTAssertTrue(qaChecklist.contains("CLI bridge command `flyby --msg \"Codex done\" --source codex` shows the Codex source label"))
        XCTAssertTrue(qaChecklist.contains("human-readable `source=Claude Code` and `source=VS Code` aliases resolve to the configured tool colors"))
        XCTAssertTrue(releaseChecklist.contains("CLI-triggered flight log rows show the CLI source label"))
        XCTAssertTrue(releaseChecklist.contains("CLI source overrides for Codex and Claude Code show the matching source label"))
        XCTAssertTrue(releaseChecklist.contains("Human-readable `source=Claude Code` and `source=VS Code` aliases resolve to the configured tool colors"))
    }

    func testCLIHelpAndChecklistCoverEqualsStyleLongOptions() throws {
        let parser = try sourceContent("Sources/FlyByCore/CLIArgumentParser.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(parser.contains("LongEqualsOption"))
        XCTAssertTrue(parser.contains("--msg=Build"))
        XCTAssertTrue(parser.contains("--skin=rocket"))
        XCTAssertTrue(parser.contains("--port=9999"))
        XCTAssertTrue(parser.contains("--source=codex"))
        XCTAssertTrue(qaChecklist.contains("flyby --msg=\"Build Success\" --skin=rocket --port=9999"))
        XCTAssertTrue(qaChecklist.contains("flyby --msg=\"Codex done\" --source=codex"))
    }

    func testConsoleHooksShowsLiveCLIBridgeStatus() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let cliBridge = try sourceContent("Sources/FlyByCore/CLIBridgeStatus.swift")
        let hooks = try sourceContent("Sources/FlyByApp/Console/ConsoleHooksTab.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(center.contains("@Published private(set) var cliBridgeStatus"))
        XCTAssertTrue(center.contains("func refreshCLIBridgeStatus()"))
        XCTAssertTrue(center.contains("CLIBridgeInspector.status(appBundlePath: Bundle.main.bundlePath)"))
        XCTAssertTrue(cliBridge.contains("destinationSymlinkTarget"))
        XCTAssertTrue(hooks.contains("value: center.cliBridgeStatus.displayValue"))
        XCTAssertTrue(hooks.contains("isActive: center.cliBridgeStatus.isInstalled"))
        XCTAssertFalse(hooks.contains("HookStatusCard(title: \"CLI bridge\", value: \"/usr/local/bin\", isActive: false)"))
        XCTAssertTrue(settings.contains("center.cliBridgeStatus.detail"))
        XCTAssertTrue(qaChecklist.contains("CLI bridge card reflects whether /usr/local/bin/flyby targets the bundled helper"))
        XCTAssertTrue(qaChecklist.contains("broken /usr/local/bin/flyby symlink appears as a CLI bridge conflict"))
        XCTAssertTrue(releaseChecklist.contains("broken /usr/local/bin/flyby symlink appears as a CLI bridge conflict"))
    }

    func testExternalIntegrationStatusRefreshesWhenAppBecomesActive() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let menu = try sourceContent("Sources/FlyByApp/Console/FlyByMenuView.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(center.contains("func refreshExternalIntegrationStatuses()"))
        XCTAssertTrue(center.contains("refreshLaunchAtLoginStatus()"))
        XCTAssertTrue(center.contains("refreshCLIBridgeStatus()"))
        XCTAssertTrue(menu.contains("NSApplication.didBecomeActiveNotification"))
        XCTAssertTrue(menu.contains("center.refreshExternalIntegrationStatuses()"))
        XCTAssertTrue(settings.contains("NSApplication.didBecomeActiveNotification"))
        XCTAssertTrue(settings.contains("center.refreshExternalIntegrationStatuses()"))
        XCTAssertTrue(qaChecklist.contains("CLI bridge and Launch at Login status refresh after returning to FlyBy"))
        XCTAssertTrue(releaseChecklist.contains("CLI bridge and Launch at Login status refresh after the app becomes active"))
    }

    func testAppDelegateRegistersSystemURLSchemeHandler() throws {
        let appDelegate = try sourceContent("Sources/FlyByApp/App/AppDelegate.swift")
        let app = try sourceContent("Sources/FlyByApp/App/FlyByApp.swift")

        XCTAssertTrue(appDelegate.contains("NSAppleEventManager.shared().setEventHandler"))
        XCTAssertTrue(appDelegate.contains("kInternetEventClass"))
        XCTAssertTrue(appDelegate.contains("kAEGetURL"))
        XCTAssertTrue(appDelegate.contains("FlightCenter.shared.handle(urlString:"))
        XCTAssertTrue(appDelegate.contains("removeEventHandler"))
        XCTAssertFalse(app.contains(".onOpenURL"))
    }

    func testAppTerminationStopsLocalServerAndHidesOverlayWindows() throws {
        let appDelegate = try sourceContent("Sources/FlyByApp/App/AppDelegate.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")

        XCTAssertTrue(appDelegate.contains("FlightCenter.shared.stop()"))
        XCTAssertTrue(center.contains("func stop()"))
        XCTAssertTrue(center.contains("localServer?.stop()"))
        XCTAssertTrue(center.contains("overlayController.hideIdleCanvases(activeScreenIDs: [])"))
        XCTAssertTrue(center.contains("serverLifecycle = .stopped(port: port)"))
    }

    func testLaunchAtLoginUsesServiceManagementInsteadOfLocalState() throws {
        let controller = try sourceContent("Sources/FlyByApp/System/LaunchAtLoginController.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")

        XCTAssertTrue(controller.contains("import ServiceManagement"))
        XCTAssertTrue(controller.contains("SMAppService.mainApp"))
        XCTAssertTrue(center.contains("setLaunchAtLogin"))
        XCTAssertFalse(settings.contains("@State private var launchAtLogin"))
        XCTAssertTrue(settings.contains("launchAtLoginBinding"))
    }

    func testPreferencesPersistThroughUserDefaultsStoreAndFlightCenterIntegration() throws {
        let store = try sourceContent("Sources/FlyByCore/FlyByPreferencesStore.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")

        XCTAssertTrue(store.contains("UserDefaults"))
        XCTAssertTrue(store.contains("FlyByPreferences"))
        XCTAssertTrue(store.contains("public var isMonitoring: Bool"))
        XCTAssertTrue(store.contains("public static let isMonitoring"))
        XCTAssertTrue(center.contains("private let preferencesStore = FlyByPreferencesStore()"))
        XCTAssertTrue(center.contains("preferencesStore.load()"))
        XCTAssertTrue(center.contains("isMonitoring = preferences.isMonitoring"))
        XCTAssertTrue(center.contains("isMonitoring: isMonitoring"))
        XCTAssertTrue(center.contains("preferencesStore.save"))
        // Language preference is read on launch, persisted on change, and resolved for the UI.
        XCTAssertTrue(store.contains("public var language: AppLanguage"))
        XCTAssertTrue(center.contains("language = preferences.language"))
        XCTAssertTrue(center.contains("language: language"))
        XCTAssertTrue(center.contains("LanguageResolver.resolve(language, systemLanguageCode: Self.systemLanguageCode)"))
        XCTAssertTrue(qaChecklist.contains("preferences persist across app relaunch"))
        XCTAssertTrue(qaChecklist.contains("monitoring pause state persists across app relaunch"))
    }

    func testEnginePortChangesRejectPrivilegedPortsBeforeRestartingLocalServer() throws {
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let cliParser = try sourceContent("Sources/FlyByCore/CLIArgumentParser.swift")
        let preferences = try sourceContent("Sources/FlyByCore/FlyByPreferencesStore.swift")
        let settings = try sourceContent("Sources/FlyByApp/Preferences/FlyBySettingsView.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")

        XCTAssertTrue(center.contains("guard FlyByPortPolicy.isAllowed(newPort) else"))
        XCTAssertTrue(center.contains("LocalizationCatalog.format(\"console.log.port.rejected\", for: resolvedLanguage, Int(newPort))"))
        XCTAssertTrue(center.contains("status: .warn"))
        XCTAssertTrue(center.contains("guard port != newPort else"))

        XCTAssertTrue(cliParser.contains("FlyByPortPolicy.isAllowed(parsedPort)"))
        XCTAssertTrue(preferences.contains("value >= Int(FlyByPortPolicy.minimumAllowedPort)"))
        XCTAssertTrue(preferences.contains("FlyByPortPolicy.isAllowed(UInt16(value))"))
        XCTAssertTrue(settings.contains(".help(portFieldHelp)"))
        XCTAssertTrue(settings.contains(".accessibilityLabel(LocalizationCatalog.text(\"settings.engine.port.a11yLabel\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityHint(LocalizationCatalog.text(\"settings.engine.port.hint\", for: center.resolvedLanguage))"))
        XCTAssertTrue(settings.contains(".accessibilityValue(LocalizationCatalog.format(\"settings.engine.port.a11yValue\", for: center.resolvedLanguage, Int(center.port)))"))
        XCTAssertTrue(settings.contains("private var portFieldHelp: String"))
        XCTAssertTrue(settings.contains("LocalizationCatalog.format(\"settings.engine.port.help\", for: center.resolvedLanguage, Int(FlyByPortPolicy.minimumAllowedPort))"))
        XCTAssertTrue(settings.contains("formatter.minimum = NSNumber(value: FlyByPortPolicy.minimumAllowedPort)"))
        XCTAssertTrue(qaChecklist.contains("invalid or privileged ports below 1024 are rejected"))
        XCTAssertTrue(qaChecklist.contains("negative or corrupted stored Engine ports fall back to the default port"))
        XCTAssertTrue(qaChecklist.contains("Engine port field exposes range, current value, and restart behavior through help and accessibility text"))
        XCTAssertTrue(releaseChecklist.contains("invalid or privileged ports below 1024 are rejected"))
        XCTAssertTrue(releaseChecklist.contains("negative or corrupted stored Engine ports fall back to the default port"))
        XCTAssertTrue(releaseChecklist.contains("Engine port field exposes range, current value, and restart behavior through help and accessibility text"))
    }

    func testTodayFlightLogsPersistThroughUserDefaultsStoreAndFlightCenterIntegration() throws {
        let store = try sourceContent("Sources/FlyByCore/FlightLogStore.swift")
        let center = try sourceContent("Sources/FlyByApp/App/FlightCenter.swift")
        let qaChecklist = try sourceContent("QA_CHECKLIST.md")
        let releaseChecklist = try sourceContent("RELEASE_CHECKLIST.md")
        let reviewNotes = try sourceContent("MAS_REVIEW_NOTES.md")

        XCTAssertTrue(store.contains("UserDefaults"))
        XCTAssertTrue(store.contains("calendar.startOfDay"))
        XCTAssertTrue(store.contains(".sorted { $0.date > $1.date }"))
        XCTAssertTrue(store.contains(".prefix(limit)"))
        XCTAssertTrue(center.contains("private let logStore = FlightLogStore()"))
        XCTAssertTrue(center.contains("logs = logStore.load()"))
        XCTAssertTrue(center.contains("logStore.save(logs)"))
        XCTAssertTrue(center.contains("logStore.clear()"))
        XCTAssertTrue(qaChecklist.contains("flight log persists across app relaunch"))
        XCTAssertTrue(qaChecklist.contains("newest-first order before the 200-entry limit"))
        XCTAssertTrue(releaseChecklist.contains("newest-first order"))
        XCTAssertTrue(reviewNotes.contains("local flight log"))
        XCTAssertTrue(reviewNotes.contains("sorted newest first"))
    }

    private func packageRoot() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.lastPathComponent != "Tests" {
            url.deleteLastPathComponent()
        }
        url.deleteLastPathComponent()
        return url
    }

    private func infoPlistURL() -> URL {
        packageRoot().appendingPathComponent("Xcode/Info.plist")
    }

    private func entitlementsURL() -> URL {
        packageRoot().appendingPathComponent("Xcode/FlyBy.entitlements")
    }

    private func privacyManifestURL() -> URL {
        packageRoot().appendingPathComponent("Sources/FlyByApp/Resources/PrivacyInfo.xcprivacy")
    }

    private func sourceContent(_ relativePath: String) throws -> String {
        try String(contentsOf: packageRoot().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func metadataField(_ label: String, in metadata: String) throws -> String {
        let prefix = "- \(label): "
        let line = try XCTUnwrap(metadata.split(separator: "\n").first { $0.hasPrefix(prefix) })
        return String(line.dropFirst(prefix.count))
    }

    private func metadataSection(_ heading: String, before nextHeading: String, in metadata: String) throws -> String {
        let startRange = try XCTUnwrap(metadata.range(of: heading))
        let bodyStart = startRange.upperBound
        let endRange = try XCTUnwrap(metadata[bodyStart...].range(of: nextHeading))
        return metadata[bodyStart..<endRange.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func functionBody(named name: String, in source: String) throws -> String {
        let marker = "func \(name)("
        let start = try XCTUnwrap(source.range(of: marker)?.lowerBound)
        let rest = source[start...]
        var depth = 0
        var hasEnteredBody = false
        var body = ""

        for character in rest {
            if character == "{" {
                depth += 1
                hasEnteredBody = true
            } else if character == "}" {
                depth -= 1
            }

            body.append(character)

            if hasEnteredBody, depth == 0 {
                return body
            }
        }

        return body
    }

    private func parserContainsHTTPAbsoluteTargetGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("isAllowedTargetScheme") && parser.contains("return scheme == \"http\"")
    }

    private func parserContainsHTTPAbsoluteTargetPortGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("isAllowedTargetPort") && parser.contains("targetPort == Int(listenerPort)")
    }

    private func parserContainsHTTPRequestTargetFormGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("isAllowedRequestTargetForm")
            && parser.contains("components.scheme != nil")
            && parser.contains("components.host == nil")
            && parser.contains("components.user == nil")
            && parser.contains("components.password == nil")
            && parser.contains("components.fragment == nil")
    }

    private func parserContainsHTTPRequestLineGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("parseRequestLine") &&
            parser.contains("line.split(separator: \" \", omittingEmptySubsequences: false)") &&
            parser.contains("parts.allSatisfy({ !$0.isEmpty })") &&
            parser.contains("isAllowedHTTPVersion") &&
            parser.contains("HTTP/1.0") &&
            parser.contains("HTTP/1.1")
    }

    private func parserContainsHTTPHostHeaderGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("isAllowedHostHeaders") &&
            parser.contains("headerValue(named: \"Host\"") &&
            parser.contains("isAllowedHostHeaderValue") &&
            parser.contains("requiresHost: httpVersion == \"HTTP/1.1\"")
    }

    private func parserContainsHTTPHeaderLineSyntaxGuard() -> Bool {
        guard let parser = try? sourceContent("Sources/FlyByCore/LocalTriggerHTTPRequestParser.swift") else {
            return false
        }
        return parser.contains("areAllowedHeaderLines") &&
            parser.contains("line.firstIndex(of: \":\")") &&
            parser.contains("name.allSatisfy(isAllowedHeaderNameCharacter)") &&
            parser.contains("private static func isAllowedHeaderNameCharacter") &&
            parser.contains("0x30...0x39")
    }

    private func runReleaseConfigCheck(
        arguments: [String] = [],
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_release_config.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runSwiftToolchainCheck(
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_swift_toolchain.sh")
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStorePrivateAPIGuard(
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_app_store_private_api_guard.sh")
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runCLIInstallBoundaryGuard(
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_cli_install_boundary.sh")
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runXcodeProjectGeneratorCheck() throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", "Scripts/generate_xcode_project.py", "--check"]
        process.currentDirectoryURL = packageRoot()

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppIconGeneratorCheck() throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", "Scripts/generate_app_icon.py", "--check"]
        process.currentDirectoryURL = packageRoot()

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runArchiveAppStoreScript(arguments: [String] = []) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/archive_app_store.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreExportValidation(
        exportURL: URL,
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/validate_app_store_export.sh")
        process.arguments = [exportURL.path]
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreArchiveScript(
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/archive_app_store.sh")
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAutomatedReleaseGate(
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/verify_release_gates.sh")
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreArchivePathPreparation(archiveURL: URL) throws -> (status: Int32, output: String) {
        try runAppStoreArchivePathPreparation(
            archivePath: archiveURL.path,
            currentDirectoryURL: packageRoot()
        )
    }

    private func runAppStoreArchivePathPreparation(
        archivePath: String,
        currentDirectoryURL: URL
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_archive_path.sh")
        process.arguments = [archivePath]
        process.currentDirectoryURL = currentDirectoryURL

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreSubmissionMetadataCheck(
        arguments: [String] = [],
        metadataFile: URL? = nil
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_app_store_submission_metadata.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()
        if let metadataFile {
            process.environment = ProcessInfo.processInfo.environment.merging(["METADATA_FILE": metadataFile.path]) { _, new in new }
        }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStorePrivacyAnswersCheck(
        answersFile: URL? = nil,
        metadataFile: URL? = nil,
        privacyPolicyFile: URL? = nil,
        privacyManifestFile: URL? = nil
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_app_store_privacy_answers.sh")
        process.currentDirectoryURL = packageRoot()

        var environment = ProcessInfo.processInfo.environment
        if let answersFile {
            environment["PRIVACY_ANSWERS_FILE"] = answersFile.path
        }
        if let metadataFile {
            environment["METADATA_FILE"] = metadataFile.path
        }
        if let privacyPolicyFile {
            environment["PRIVACY_POLICY_FILE"] = privacyPolicyFile.path
        }
        if let privacyManifestFile {
            environment["PRIVACY_MANIFEST"] = privacyManifestFile.path
        }
        process.environment = environment

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreVisualAssetsCheck(
        arguments: [String] = [],
        visualAssetsFile: URL? = nil
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_app_store_visual_assets.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()
        if let visualAssetsFile {
            process.environment = ProcessInfo.processInfo.environment.merging(["VISUAL_ASSETS_FILE": visualAssetsFile.path]) { _, new in new }
        }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runManualQASignoffCheck(
        arguments: [String] = [],
        signoffFile: URL? = nil
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_manual_qa_signoff.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()
        if let signoffFile {
            process.environment = ProcessInfo.processInfo.environment.merging(["SIGNOFF_FILE": signoffFile.path]) { _, new in new }
        }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runReleaseSubmissionReadinessCheck(
        arguments: [String] = [],
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/check_release_submission_ready.sh")
        process.arguments = arguments
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runAppStoreExportDirectoryPreparation(exportURL: URL) throws -> (status: Int32, output: String) {
        try runAppStoreExportDirectoryPreparation(
            exportPath: exportURL.path,
            currentDirectoryURL: packageRoot()
        )
    }

    private func runAppStoreExportDirectoryPreparation(
        exportPath: String,
        currentDirectoryURL: URL
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/prepare_app_store_export_directory.sh")
        process.arguments = [exportPath]
        process.currentDirectoryURL = currentDirectoryURL

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func runSignedBundleValidation(
        appURL: URL,
        appBundleID: String,
        cliBundleID: String,
        teamID: String,
        marketingVersion: String = "1.0",
        buildNumber: String = "1",
        environment: [String: String] = [:]
    ) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = packageRoot().appendingPathComponent("Scripts/validate_signed_app_bundle.sh")
        process.arguments = [appURL.path, appBundleID, cliBundleID, teamID, marketingVersion, buildNumber]
        process.currentDirectoryURL = packageRoot()
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        try process.run()
        process.waitUntilExit()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func createUnsignedAppBundleWithPrivacyManifestUserDefaultsAtSecondIndex(at appURL: URL) throws {
        let contentsURL = appURL.appendingPathComponent("Contents")
        let resourcesURL = contentsURL.appendingPathComponent("Resources")
        let macOSURL = contentsURL.appendingPathComponent("MacOS")
        try FileManager.default.createDirectory(at: resourcesURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: macOSURL, withIntermediateDirectories: true)

        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleIdentifier</key>
            <string>com.example.flyby</string>
            <key>CFBundleDisplayName</key>
            <string>FlyBy</string>
            <key>CFBundleShortVersionString</key>
            <string>1.0</string>
            <key>CFBundleVersion</key>
            <string>1</string>
            <key>LSApplicationCategoryType</key>
            <string>public.app-category.developer-tools</string>
            <key>LSMinimumSystemVersion</key>
            <string>13.0</string>
            <key>LSUIElement</key>
            <true/>
            <key>ITSAppUsesNonExemptEncryption</key>
            <false/>
            <key>NSLocalNetworkUsageDescription</key>
            <string>FlyBy listens on localhost so developer tools and AI workflows can trigger completion flights.</string>
            <key>CFBundleURLTypes</key>
            <array>
                <dict>
                    <key>CFBundleURLSchemes</key>
                    <array>
                        <string>flyby</string>
                    </array>
                </dict>
            </array>
        </dict>
        </plist>
        """.write(to: contentsURL.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>NSPrivacyAccessedAPITypes</key>
            <array>
                <dict>
                    <key>NSPrivacyAccessedAPIType</key>
                    <string>NSPrivacyAccessedAPICategoryFileTimestamp</string>
                    <key>NSPrivacyAccessedAPITypeReasons</key>
                    <array>
                        <string>C617.1</string>
                    </array>
                </dict>
                <dict>
                    <key>NSPrivacyAccessedAPIType</key>
                    <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
                    <key>NSPrivacyAccessedAPITypeReasons</key>
                    <array>
                        <string>CA92.1</string>
                    </array>
                </dict>
            </array>
            <key>NSPrivacyCollectedDataTypes</key>
            <array/>
            <key>NSPrivacyTracking</key>
            <false/>
            <key>NSPrivacyTrackingDomains</key>
            <array/>
        </dict>
        </plist>
        """.write(to: resourcesURL.appendingPathComponent("PrivacyInfo.xcprivacy"), atomically: true, encoding: .utf8)

        let appExecutableURL = macOSURL.appendingPathComponent("FlyByApp")
        try "#!/bin/sh\nexit 0\n".write(to: appExecutableURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: appExecutableURL.path)

        let helperURL = macOSURL.appendingPathComponent("flyby")
        try "#!/bin/sh\nexit 0\n".write(to: helperURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helperURL.path)
    }

    private func createMockCodesign(
        at directoryURL: URL,
        extraAppEntitlements: [String] = [],
        extraCLIEntitlements: [String] = []
    ) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let codesignURL = directoryURL.appendingPathComponent("codesign")
        let appExtraOutput = extraAppEntitlements
            .map { "              echo \"\($0)\"" }
            .joined(separator: "\n")
        let cliExtraOutput = extraCLIEntitlements
            .map { "              echo \"\($0)\"" }
            .joined(separator: "\n")
        try """
        #!/bin/sh
        if [ "$1" = "--verify" ]; then
          exit 0
        fi

        if [ "$1" = "-d" ]; then
          target=""
          for arg in "$@"; do
            target="$arg"
          done

          case "$target" in
            */Contents/MacOS/flyby)
              echo "Identifier=com.example.flyby.CLI"
              echo "TeamIdentifier=ABCD123456"
              echo "com.apple.security.app-sandbox"
              echo "com.apple.security.network.client"
        \(cliExtraOutput)
              ;;
            *)
              echo "Identifier=com.example.flyby"
              echo "TeamIdentifier=ABCD123456"
              echo "com.apple.security.app-sandbox"
              echo "com.apple.security.network.server"
        \(appExtraOutput)
              ;;
          esac
          exit 0
        fi

        exit 1
        """.write(to: codesignURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: codesignURL.path)
    }

    private func createMockReleaseGateTools(at directoryURL: URL) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let swiftURL = directoryURL.appendingPathComponent("swift")
        try """
        #!/bin/sh
        if [ "$1" = "--version" ]; then
          echo "Apple Swift version 5.9.2 (swiftlang-5.9.2 clang-1500.1.0.2.5)"
        fi
        exit 0
        """.write(to: swiftURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swiftURL.path)

        let pythonURL = directoryURL.appendingPathComponent("python3")
        try """
        #!/bin/sh
        exit 0
        """.write(to: pythonURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pythonURL.path)

        let xcodebuildURL = directoryURL.appendingPathComponent("xcodebuild")
        try """
        #!/bin/sh
        exit 0
        """.write(to: xcodebuildURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: xcodebuildURL.path)
    }

    private func createMockPkgutil(
        at directoryURL: URL,
        payloadFiles: [String]
    ) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let pkgutilURL = directoryURL.appendingPathComponent("pkgutil")
        let payloadOutput = payloadFiles.map { "  echo '\($0)'" }.joined(separator: "\n")
        try """
        #!/bin/sh
        if [ "$1" = "--check-signature" ]; then
          echo "Package signed by trusted certificate"
          exit 0
        fi

        if [ "$1" = "--payload-files" ]; then
        \(payloadOutput)
          exit 0
        fi

        exit 1
        """.write(to: pkgutilURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pkgutilURL.path)
    }
}

private extension Optional where Wrapped == NSDictionary {
    func unwrap(file: StaticString = #filePath, line: UInt = #line) throws -> NSDictionary {
        try XCTUnwrap(self, file: file, line: line)
    }
}
