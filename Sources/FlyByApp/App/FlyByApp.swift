import SwiftUI

@main
struct FlyByApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var center = FlightCenter.shared

    var body: some Scene {
        // The menu-bar status item and its panel are owned by
        // MenuBarPanelController (created in AppDelegate) — a self-built
        // borderless AppKit panel rather than a SwiftUI menu-bar scene, whose
        // private window painted a stray vertical-resize cursor on its edges
        // that no AppKit call could suppress. This empty Settings scene only
        // carries the Cmd+, shortcut and the FlyBy command menu; settings
        // itself opens through the AppKit SettingsWindowController.
        Settings {
            EmptyView()
        }
        .commands {
            FlyByCommands(center: center)
        }
    }
}
