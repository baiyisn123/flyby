import AppKit
import SwiftUI

/// Hosts the menu-bar dropdown panel: a self-built borderless `NSPanel` that
/// carries `FlyByMenuView`. Split out from `MenuBarPanelController` so the
/// status item and the panel window have single responsibilities — mirroring
/// the sibling app notchstats' `StatusBarController` / `NotchWindowManager`
/// split. The controller owns the status item and forwards clicks here.
///
/// The panel is purely a carrier: it is clear/borderless and does no drawing.
/// The rounded frosted shape, arrow, and shadow all live in the SwiftUI
/// `ConceptPopoverShell`, so there is no AppKit-level mask (a layer mask
/// desyncs the visible pixels from the clickable controls — the header
/// gear/power bug).
@MainActor
final class MenuBarPanelPresenter {
    /// Supplies the status-bar button, used as the anchor for positioning and
    /// for the system's selected-item highlight while the panel is open. Wired
    /// up by `MenuBarPanelController`, which owns the status item.
    var statusButtonProvider: (() -> NSStatusBarButton?)?

    private var panel: MenuBarPanel?
    private let conceptPopoverWidth: CGFloat = 420

    // Event-monitor and observer tokens are process-level and must be removed
    // explicitly. Marked nonisolated(unsafe) so `deinit` can release them; they
    // are only ever read/written on the main thread.
    nonisolated(unsafe) private var localClickMonitor: Any?
    nonisolated(unsafe) private var globalClickMonitor: Any?
    nonisolated(unsafe) private var resignActiveObserver: Any?

    deinit {
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        if let resignActiveObserver { NotificationCenter.default.removeObserver(resignActiveObserver) }
    }

    func toggle() {
        if panel?.isVisible == true {
            hide()
        } else {
            show()
        }
    }

    private func show() {
        let panel = panel ?? makePanel()
        self.panel = panel
        // Show the system's selected-status-item highlight (the accent-colored
        // background other menu-bar items use) while the panel is open.
        statusButtonProvider?()?.highlight(true)
        // Force a SwiftUI layout pass before positioning so fittingSize reflects
        // the active tab's real height (not the placeholder contentRect), avoiding
        // a first-frame size/position jump.
        panel.contentView?.layoutSubtreeIfNeeded()
        position(panel)
        // The panel is a .nonactivatingPanel (see makePanel) so it can become key
        // — and take button clicks / text input — WITHOUT the app activating.
        // Accessory-app activation is unreliable on modern macOS (NSApp.activate
        // is effectively a no-op here), and a non-key panel swallows the first
        // click on a SwiftUI control just to grant key status, so the launch
        // buttons would otherwise need a throwaway first click. makeKey does not
        // stick synchronously, so re-assert it on the next runloop.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak panel] in
            panel?.makeKey()
            // Don't auto-focus the timer label: macOS selects-all its remembered
            // text on first focus, which looks jarring. The user taps the label
            // to edit it.
            panel?.makeFirstResponder(nil)
        }
        installOutsideClickMonitors()
        FlightCenter.shared.markAllFlightsRead()
        FlightCenter.shared.refreshExternalIntegrationStatuses()
    }

    private func hide() {
        panel?.orderOut(nil)
        statusButtonProvider?()?.highlight(false)
        removeOutsideClickMonitors()
    }

    private func makePanel() -> MenuBarPanel {
        let panel = MenuBarPanel(
            contentRect: NSRect(x: 0, y: 0, width: conceptPopoverWidth, height: 200),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The SwiftUI popover shell owns the rounded shadow. A panel-level
        // shadow is rectangular and makes the bottom corners look inconsistent
        // as tab content heights change.
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Float above ordinary windows and don't take main-window status; matches
        // notchstats' carrier window so ordering stays predictable.
        panel.isFloatingPanel = true
        // Appear instantly under the icon — no open/close scale+fade. The system's
        // default animationBehavior gives a borderless panel a zoom that reads as a
        // "breathing" pop; .none makes it pop in crisply.
        panel.animationBehavior = .none

        let hosting = SizeTrackingHostingView(rootView: FlyByMenuView(center: FlightCenter.shared).frame(width: conceptPopoverWidth))
        hosting.onContentHeightChange = { [weak self] height in
            self?.resizePanelHeight(to: height)
        }
        panel.contentView = hosting
        return panel
    }

    /// Keeps the panel's top edge anchored under the menu bar while its height
    /// follows the active tab's content (the previous MenuBarExtra resized the
    /// same way as tabs changed height).
    private func resizePanelHeight(to height: CGFloat) {
        guard let panel, height > 1, abs(panel.frame.height - height) > 0.5 else { return }
        let topY = panel.frame.maxY
        var frame = panel.frame
        frame.size.height = height
        frame.origin.y = topY - height
        panel.setFrame(frame, display: true)
    }

    private func position(_ panel: MenuBarPanel) {
        let size = panel.contentView?.fittingSize ?? panel.frame.size
        let width = conceptPopoverWidth
        let height = size.height > 1 ? size.height : panel.frame.height

        guard let button = statusButtonProvider?(), let buttonWindow = button.window else {
            panel.setContentSize(NSSize(width: width, height: height))
            panel.center()
            return
        }
        let anchor = buttonWindow.frame
        var frame = NSRect(
            x: anchor.midX - width / 2,
            y: anchor.minY - height - 4,
            width: width,
            height: height
        )
        // Keep the panel inside the screen's visible frame so near the right edge
        // it tucks under the icon instead of hanging off (mirrors notchstats'
        // clampedToBounds).
        if let screen = screenContaining(anchor) {
            frame = Self.clamped(frame, to: screen.visibleFrame)
        }
        panel.setFrame(frame, display: true)
    }

    private func screenContaining(_ rect: CGRect) -> NSScreen? {
        NSScreen.screens.first { $0.frame.intersects(rect) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    private static func clamped(_ rect: CGRect, to bounds: CGRect) -> CGRect {
        let width = min(rect.width, bounds.width)
        let height = min(rect.height, bounds.height)
        let x = max(bounds.minX, min(rect.minX, bounds.maxX - width))
        let y = max(bounds.minY, min(rect.minY, bounds.maxY - height))
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private func installOutsideClickMonitors() {
        removeOutsideClickMonitors()
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, let panel = self.panel else { return event }
            // The local monitor fires before the status button's action, so
            // excluding the status-item window here prevents a premature close
            // that toggle would then immediately re-open. Clicks on any other
            // window mean "outside, please close".
            if event.window !== panel && event.window !== self.statusButtonProvider?()?.window {
                self.hide()
            }
            return event
        }
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.hide()
        }
        // Mouse monitors miss keyboard-driven focus loss (Cmd+Tab, Spotlight),
        // so also close when the app deactivates. Opening Settings is a same-app
        // key change that does NOT deactivate the app, so this won't fight the
        // gear button.
        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.hide() }
        }
    }

    private func removeOutsideClickMonitors() {
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let resignActiveObserver {
            NotificationCenter.default.removeObserver(resignActiveObserver)
            self.resignActiveObserver = nil
        }
    }
}

/// Borderless panel that can still take key focus so the Launch tab's text
/// field accepts input (mirrors `CommandPalettePanel`).
@MainActor
private final class MenuBarPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    // Return the requested frame unchanged. The system otherwise nudges a
    // borderless panel (e.g. to keep it clear of the menu-bar region), and a
    // shifted window desyncs the visible pixels from hit-testing — the header
    // gear/power rendered where drawn but clicks landed on the pre-shift frame.
    // Mirrors notchstats' NotchPanelWindow.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

private final class SizeTrackingHostingView<Content: View>: NSHostingView<Content> {
    var onContentHeightChange: ((CGFloat) -> Void)?
    private var lastReportedHeight: CGFloat = 0

    required init(rootView: Content) {
        super.init(rootView: rootView)
        configureTransparentBacking()
    }

    @MainActor @preconcurrency required dynamic init?(coder: NSCoder) {
        super.init(coder: coder)
        configureTransparentBacking()
    }

    override var isOpaque: Bool { false }

    override func layout() {
        super.layout()
        // Debounce at the source: only notify when the height actually moved,
        // so a stable layout doesn't keep round-tripping through setFrame.
        let height = fittingSize.height
        guard abs(height - lastReportedHeight) > 0.5 else { return }
        lastReportedHeight = height
        onContentHeightChange?(height)
    }

    private func configureTransparentBacking() {
        wantsLayer = true
        guard let layer else { return }
        layer.backgroundColor = NSColor.clear.cgColor
        layer.isOpaque = false
        layer.masksToBounds = false
        // Do NOT mask this NSHostingView's layer. AppKit still routes mouse events
        // through this host, and a CAShapeLayer mask desynchronizes the visible
        // pixels from the controls that should receive clicks — the header gear /
        // power rendered but were unclickable. The SwiftUI shell already draws &
        // clips the rounded popover shape, so no AppKit-level mask is needed.
        layer.mask = nil
    }
}
