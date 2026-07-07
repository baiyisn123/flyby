import AppKit
import SwiftUI

/// Hosts the Settings UI in a self-managed AppKit window, replacing the SwiftUI
/// `Settings` scene. Settings now opens uniformly from the AppKit menu panel's
/// gear, the Cmd+, command, and the command palette — none of which can reach
/// SwiftUI's `openSettings` / `SettingsLink` once the menu panel is hosted by a
/// plain AppKit panel rather than a `MenuBarExtra` scene. The window is cached
/// and reused, and is fixed-size (no `.resizable`, min == max) so it never
/// shows a resize affordance.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?
    private let contentSize = NSSize(width: 480, height: 360)

    private init() {}

    func show() {
        if let window {
            present(window)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "FlyBy"
        // Run the warm-white content up under the title bar so there's no white
        // system strip on top; the traffic-light buttons float on the fill.
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        // FlyBy's whole UI is one warm light frosted-glass language (the menu
        // panel and flight visuals are light-only by design); Settings commits to
        // the same light glass rather than going dark in system dark mode, so it
        // reads as the same app. The frosted backdrop comes from the SwiftUI
        // content; the window stays clear and forces the light (.aqua) appearance.
        window.appearance = NSAppearance(named: .aqua)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.isReleasedWhenClosed = false
        // Sit one level above the menu-bar panel (.statusBar) so opening Settings
        // from the panel gear isn't hidden behind the still-open panel.
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        window.contentMinSize = contentSize
        window.contentMaxSize = contentSize

        let contentView = NSHostingView(rootView: FlyBySettingsView(center: FlightCenter.shared))
        contentView.frame = NSRect(origin: .zero, size: contentSize)
        contentView.autoresizingMask = [.width, .height]
        window.contentView = contentView

        position(window)
        self.window = window
        present(window)
    }

    private func present(_ window: NSWindow) {
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Center on the active screen, rounded to physical pixels so SwiftUI text
    /// stays crisp on Retina displays (mirrors notchstats' pixel alignment).
    private func position(_ window: NSWindow) {
        // Center on the screen the user is actually on (where the menu-bar panel
        // sits) — not always the primary display. On a multi-display setup, always
        // using NSScreen.main opens Settings on another screen, so the gear looks
        // like it "did nothing".
        let mouse = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouse) }
        guard let screen = activeScreen ?? NSScreen.main ?? NSScreen.screens.first else {
            window.center()
            return
        }
        let visible = screen.visibleFrame
        let scale = max(screen.backingScaleFactor, 1)
        let originX = (round((visible.midX - contentSize.width / 2) * scale) / scale)
        let originY = (round((visible.midY - contentSize.height / 2) * scale) / scale)
        window.setFrame(
            NSRect(x: originX, y: originY, width: contentSize.width, height: contentSize.height),
            display: true
        )
    }
}
