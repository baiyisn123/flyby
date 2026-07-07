import XCTest
@testable import FlyByCore

final class CommandPaletteStateTests: XCTestCase {
    func testDefaultCommandsExposePrototypeCommandsPlusNativePresentationToggle() {
        let state = CommandPaletteState()

        // The four React-prototype commands keep their relative order; the
        // native-only presentation toggle sits beside Preferences so the
        // destructive Clear command stays last.
        XCTAssertEqual(state.filteredCommands.map(\.id), ["launch", "frenzy", "settings", "present", "clear"])
        XCTAssertEqual(state.filteredCommands.first?.titleKey, "palette.launch.title")
    }

    func testCommandsAreSearchableInBothChineseAndEnglish() {
        // English query matches the English catalog title.
        XCTAssertEqual(CommandPaletteState(query: "preferences").filteredCommands.map(\.id), ["settings"])
        // Chinese query matches the Chinese catalog title, regardless of UI language.
        XCTAssertEqual(CommandPaletteState(query: "偏好").filteredCommands.map(\.id), ["settings"])
        XCTAssertEqual(CommandPaletteState(query: "狂欢").filteredCommands.map(\.id), ["frenzy"])
    }

    func testPresentationToggleCommandIsDiscoverableAndMapsToToggleAction() {
        XCTAssertEqual(CommandPaletteState(query: "present").filteredCommands.map(\.id), ["present"])
        XCTAssertEqual(CommandPaletteState(query: "disturb").filteredCommands.map(\.id), ["present"])
        XCTAssertEqual(CommandPaletteState(query: "免打扰").filteredCommands.map(\.id), ["present"])

        let command = CommandPaletteState().filteredCommands.first { $0.id == "present" }
        XCTAssertEqual(command?.titleKey, "palette.present.title")
        XCTAssertEqual(command?.action, .togglePresentationMode)
    }

    func testFiltersCommandsByTitleOrIdentifier() {
        XCTAssertEqual(CommandPaletteState(query: "pref").filteredCommands.map(\.id), ["settings"])
        XCTAssertEqual(CommandPaletteState(query: "many").filteredCommands.map(\.id), ["frenzy"])
        XCTAssertEqual(CommandPaletteState(query: "clear").filteredCommands.map(\.id), ["clear"])
    }

    func testCommandWordKeepsMatchingCommandWhenQueryIncludesLaunchMessage() {
        XCTAssertEqual(CommandPaletteState(query: "launch Build passed").filteredCommands.map(\.id), ["launch"])
        XCTAssertEqual(CommandPaletteState(query: "frenzy Ship all targets").filteredCommands.map(\.id), ["frenzy"])
    }

    func testLaunchMessageStripsLeadingLaunchCommand() {
        XCTAssertEqual(CommandPaletteState(query: "launch Build passed").launchMessage, "Build passed")
        XCTAssertEqual(CommandPaletteState(query: "   ").launchMessage, "Triggered from Cmd+K")
    }

    func testLaunchMessageStripsLeadingFrenzyCommand() {
        XCTAssertEqual(CommandPaletteState(query: "frenzy Ship all targets").launchMessage, "Ship all targets")
    }

    func testLaunchMessageCollapsesWhitespaceAndUsesBannerLengthLimit() {
        let longMessage = "launch  Build\n\tReady   "
            + String(repeating: "x", count: 80)

        XCTAssertEqual(
            CommandPaletteState(query: longMessage).launchMessage,
            "Build Ready " + String(repeating: "x", count: 30)
        )
    }
}
