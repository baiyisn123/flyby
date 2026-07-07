import AppKit
import FlyByCore

/// Owns the menu-bar status item and forwards clicks to `MenuBarPanelPresenter`,
/// which hosts the dropdown panel. This split mirrors the sibling app
/// notchstats' `StatusBarController` (status item) / `NotchWindowManager`
/// (panel window) separation, keeping each piece single-responsibility.
///
/// The status item uses a native `button.image` (not a hosted SwiftUI view), so
/// the system draws its standard accent-colored highlight on click.
@MainActor
final class MenuBarPanelController {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let presenter = MenuBarPanelPresenter()

    init() {
        configureStatusItem()
        // The presenter needs the status button as its anchor (positioning) and
        // to toggle the system highlight; hand it a live accessor rather than a
        // snapshot so it stays correct if the button rebuilds.
        presenter.statusButtonProvider = { [weak self] in self?.statusItem.button }
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }

        // A native template image button — this is what earns the system's
        // standard blue/accent highlight when clicked (a hosted SwiftUI subview
        // with a nil button.image painted the highlight as an opaque black box).
        let image = NSImage(systemSymbolName: "paperplane.fill", accessibilityDescription: "FlyBy")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(togglePanel)
        button.toolTip = LocalizationCatalog.text("menu.statusItem.idle", for: FlightCenter.shared.resolvedLanguage)
    }

    @objc private func togglePanel() {
        presenter.toggle()
    }
}
