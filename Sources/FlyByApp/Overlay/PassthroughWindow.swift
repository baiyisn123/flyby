import AppKit
import FlyByCore
import SwiftUI

final class PassthroughWindow: NSPanel {
    var interactiveRegionsProvider: () -> [CGRect] = { [] }
    var pointerHoverStateUpdater: (_ appKitPoint: NSPoint, _ boundsHeight: CGFloat, _ allowsNewHover: Bool) -> Void = { _, _, _ in }

    private var mousePassThroughTimer: Timer?
    private var lastMouseSample: NSPoint?

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Flight banners fly over arbitrary desktop content, so keep their
        // high-contrast dark-glass look regardless of the system appearance.
        appearance = NSAppearance(named: .darkAqua)
        // Sit above the menu panel (.statusBar) so a launched flight is never
        // covered by the still-open console panel — without dismissing the panel.
        // Dismissing it would deactivate the (accessory) app and the system would
        // throttle the flight's TimelineView animation, making it stutter/freeze.
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func startMousePassThroughTracking() {
        updateMousePassThrough()

        guard mousePassThroughTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.updateMousePassThrough()
        }
        mousePassThroughTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stopMousePassThroughTracking() {
        mousePassThroughTimer?.invalidate()
        mousePassThroughTimer = nil
        lastMouseSample = nil
        ignoresMouseEvents = true
    }

    func updateMousePassThrough(at screenPoint: NSPoint = NSEvent.mouseLocation) {
        let pointerDidMove = Self.pointerDidMove(from: lastMouseSample, to: screenPoint)
        lastMouseSample = screenPoint

        let windowPoint = convertPoint(fromScreen: screenPoint)
        let boundsHeight = contentView?.bounds.height ?? frame.height
        let interactiveRegions = interactiveRegionsProvider()
        pointerHoverStateUpdater(windowPoint, boundsHeight, pointerDidMove)

        let shouldCaptureMouse = frame.contains(screenPoint) && FlightHitTesting.shouldCapture(
            appKitPoint: windowPoint,
            boundsHeight: boundsHeight,
            interactiveRegions: interactiveRegions
        )

        ignoresMouseEvents = !shouldCaptureMouse
    }

    private static func pointerDidMove(from previousPoint: NSPoint?, to currentPoint: NSPoint) -> Bool {
        guard let previousPoint else { return false }

        let dx = currentPoint.x - previousPoint.x
        let dy = currentPoint.y - previousPoint.y
        return hypot(dx, dy) > 1
    }
}

@MainActor
final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    var interactiveRegionsProvider: () -> [CGRect] = { [] }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let isInsideInteractiveRegion = FlightHitTesting.shouldCapture(
            appKitPoint: point,
            boundsHeight: bounds.height,
            interactiveRegions: interactiveRegionsProvider()
        )

        guard isInsideInteractiveRegion else {
            return nil
        }

        return super.hitTest(point)
    }
}

@MainActor
final class OverlayWindowController {
    private let store: FlightCanvasStore
    private var screenCanvases: [String: ScreenCanvas] = [:]

    init(store: FlightCanvasStore) {
        self.store = store
    }

    @discardableResult
    func show(on screen: NSScreen? = nil) -> String? {
        guard let targetScreen = screen ?? Self.preferredScreen() else {
            return nil
        }
        let screenID = Self.screenIdentifier(for: targetScreen)

        if let canvas = screenCanvases[screenID] {
            canvas.window.setFrame(targetScreen.frame, display: true)
            canvas.hostingView.frame = NSRect(origin: .zero, size: targetScreen.frame.size)
            canvas.window.orderFrontRegardless()
            canvas.window.startMousePassThroughTracking()
            return screenID
        }

        let window = PassthroughWindow(screen: targetScreen)
        let rootView = FlightCanvasView(store: store, screenID: screenID)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.clear)

        let hostingView = PassthroughHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: targetScreen.frame.size)
        hostingView.autoresizingMask = [.width, .height]
        let interactiveRegionsProvider: () -> [CGRect] = { [weak store] in
            guard let store else { return [] }
            return store.hitRegions(for: screenID)
        }
        window.interactiveRegionsProvider = interactiveRegionsProvider
        window.pointerHoverStateUpdater = { [weak store] appKitPoint, boundsHeight, allowsNewHover in
            store?.updateHoveredFlightIDs(
                for: screenID,
                appKitPoint: appKitPoint,
                boundsHeight: boundsHeight,
                allowsNewHover: allowsNewHover
            )
        }
        hostingView.interactiveRegionsProvider = interactiveRegionsProvider

        window.contentView = hostingView
        // Force SwiftUI's first layout pass before ordering in, so the
        // FlightCanvas GeometryReader reports the full screen size on the first
        // frame. Without this, a borderless panel can order in before SwiftUI
        // has laid out, GeometryReader returns a degenerate size, and every
        // flight's proportional geometry collapses to the bottom of the screen.
        hostingView.layoutSubtreeIfNeeded()
        window.orderFrontRegardless()
        window.startMousePassThroughTracking()
        screenCanvases[screenID] = ScreenCanvas(window: window, hostingView: hostingView)
        return screenID
    }

    func hideIdleCanvases(activeScreenIDs: Set<String>) {
        for (screenID, canvas) in screenCanvases where !activeScreenIDs.contains(screenID) {
            canvas.window.stopMousePassThroughTracking()
            store.clearHitRegions(for: screenID)
            canvas.window.orderOut(nil)
        }
    }

    static func preferredScreen() -> NSScreen? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            return nil
        }

        let mouseLocation = NSEvent.mouseLocation
        let mainScreenIndex = NSScreen.main.flatMap { mainScreen in
            screens.firstIndex { $0 === mainScreen }
        }
        let selectedIndex = FlightScreenRouting.selectScreenIndex(
            mouseLocation: mouseLocation,
            activeWindowFrame: frontmostWindowFrame(),
            screens: screens.map(\.frame),
            mainScreenIndex: mainScreenIndex
        )

        guard let selectedIndex else {
            return NSScreen.main ?? screens[0]
        }
        return screens[selectedIndex]
    }

    private static func screenIdentifier(for screen: NSScreen) -> String {
        if let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return screenNumber.stringValue
        }

        let frame = screen.frame
        return "\(Int(frame.origin.x)):\(Int(frame.origin.y)):\(Int(frame.width)):\(Int(frame.height))"
    }

    private static func frontmostWindowFrame() -> CGRect? {
        guard let frontmostProcessIdentifier = NSWorkspace.shared.frontmostApplication?.processIdentifier else {
            return nil
        }

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windowInfo = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        for info in windowInfo {
            let processIdentifier = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value
            let layer = (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0

            guard processIdentifier == frontmostProcessIdentifier, layer == 0 else {
                continue
            }
            guard let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary) else {
                continue
            }

            return bounds
        }

        return nil
    }
}

private struct ScreenCanvas {
    let window: PassthroughWindow
    let hostingView: NSView
}
