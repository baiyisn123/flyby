import AppKit
import SwiftUI

@MainActor
private final class CommandPalettePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class CommandPaletteWindowController {
    private weak var center: FlightCenter?
    private var panel: CommandPalettePanel?

    init(center: FlightCenter) {
        self.center = center
    }

    func toggle() {
        if panel?.isVisible == true {
            close()
        } else {
            show()
        }
    }

    func show() {
        guard let center else { return }
        center.resetCommandPalette()

        guard let screen = OverlayWindowController.preferredScreen() else {
            return
        }
        let size = NSSize(width: 520, height: 330)
        let frame = NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - screen.frame.height * 0.24 - size.height / 2,
            width: size.width,
            height: size.height
        )

        let panel = panel ?? makePanel(frame: frame, center: center)
        panel.setFrame(frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.panel = panel
    }

    func close() {
        panel?.orderOut(nil)
    }

    private func makePanel(frame: NSRect, center: FlightCenter) -> CommandPalettePanel {
        let panel = CommandPalettePanel(
            contentRect: frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = true
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: CommandPaletteView(center: center))
        return panel
    }
}
