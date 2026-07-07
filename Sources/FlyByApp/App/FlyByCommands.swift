import AppKit
import FlyByCore
import SwiftUI

struct FlyByCommands: Commands {
    let center: FlightCenter

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button(LocalizationCatalog.text("menu.command.settings", for: center.resolvedLanguage)) {
                SettingsWindowController.shared.show()
            }
            .keyboardShortcut(",", modifiers: .command)
        }

        CommandMenu("FlyBy") {
            Button(LocalizationCatalog.text("menu.command.palette", for: center.resolvedLanguage)) {
                center.toggleCommandPalette()
            }
            .keyboardShortcut("k", modifiers: .command)
        }
    }
}
