import CoreGraphics
import Foundation

public struct SystemRunningApplicationSnapshot: Equatable, Sendable {
    public let bundleIdentifier: String?
    public let localizedName: String?

    public init(bundleIdentifier: String?, localizedName: String?) {
        self.bundleIdentifier = bundleIdentifier
        self.localizedName = localizedName
    }
}

public struct SystemWindowSnapshot: Equatable, Sendable {
    public let ownerProcessIdentifier: Int32?
    public let bounds: CGRect
    public let layer: Int

    public init(ownerProcessIdentifier: Int32?, bounds: CGRect, layer: Int) {
        self.ownerProcessIdentifier = ownerProcessIdentifier
        self.bounds = bounds
        self.layer = layer
    }
}

public struct SystemDisplaySnapshot: Equatable, Sendable {
    public let frame: CGRect

    public init(frame: CGRect) {
        self.frame = frame
    }
}

public enum SystemContextDetector {
    private static let screenSharingBundleIdentifiers: Set<String> = [
        "com.apple.screensharing",
        "com.apple.screensharing.agent",
        "com.apple.screensharing.menuextra",
        "com.apple.remotedesktop",
        "com.apple.remotedesktop.agent"
    ]

    // Substrings that reliably indicate someone is viewing or remote-controlling
    // this screen. Meeting apps (Zoom/Teams/Meet) are intentionally excluded:
    // they are usually just running, not sharing, so the manual presentation
    // mode covers that case instead of suppressing flights all day.
    private static let screenSharingBundleFragments = [
        "screensharing",
        "remotedesktop",
        "teamviewer",
        "anydesk",
        "chromeremotedesktop",
        "vncviewer",
        "vncserver"
    ]

    private static let screenSharingNameFragments = [
        "screen sharing",
        "screensharing",
        "remote desktop",
        "teamviewer",
        "anydesk",
        "vnc viewer",
        "vnc server"
    ]

    public static func context(
        isMonitoring: Bool,
        presentationMode: Bool,
        strictUnknownSystemSignals: Bool,
        focus: SystemSignalState,
        runningApplications: [SystemRunningApplicationSnapshot],
        windows: [SystemWindowSnapshot],
        displays: [SystemDisplaySnapshot],
        frontmostProcessIdentifier: Int32?
    ) -> SystemSafetyContext {
        SystemSafetyContext(
            isMonitoring: isMonitoring,
            presentationMode: presentationMode,
            focusMode: focus,
            screenSharing: screenSharingState(runningApplications: runningApplications),
            fullscreen: fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: frontmostProcessIdentifier
            ),
            strictUnknownSystemSignals: strictUnknownSystemSignals
        )
    }

    public static func screenSharingState(
        runningApplications: [SystemRunningApplicationSnapshot]
    ) -> SystemSignalState {
        guard !runningApplications.isEmpty else {
            return .unknown
        }

        for application in runningApplications {
            let bundleIdentifier = application.bundleIdentifier?.lowercased()
            let localizedName = application.localizedName?.lowercased()

            if let bundleIdentifier,
               screenSharingBundleIdentifiers.contains(bundleIdentifier)
                || screenSharingBundleFragments.contains(where: bundleIdentifier.contains) {
                return .active
            }

            if let localizedName,
               screenSharingNameFragments.contains(where: localizedName.contains) {
                return .active
            }
        }

        return .inactive
    }

    public static func fullscreenState(
        windows: [SystemWindowSnapshot],
        displays: [SystemDisplaySnapshot],
        frontmostProcessIdentifier: Int32?
    ) -> SystemSignalState {
        guard !windows.isEmpty, !displays.isEmpty else {
            return .unknown
        }

        let candidateWindows = windows.filter { window in
            guard window.layer == 0 else { return false }
            guard let frontmostProcessIdentifier else { return true }
            return window.ownerProcessIdentifier == frontmostProcessIdentifier
        }

        guard !candidateWindows.isEmpty else {
            return .inactive
        }

        let isFullscreen = candidateWindows.contains { window in
            displays.contains { display in
                framesMatch(window.bounds, display.frame)
            }
        }

        return isFullscreen ? .active : .inactive
    }

    private static func framesMatch(_ windowFrame: CGRect, _ displayFrame: CGRect) -> Bool {
        guard isUsableFrame(windowFrame),
              isUsableFrame(displayFrame) else {
            return false
        }

        let tolerance: CGFloat = 4
        return abs(windowFrame.minX - displayFrame.minX) <= tolerance
            && abs(windowFrame.minY - displayFrame.minY) <= tolerance
            && abs(windowFrame.width - displayFrame.width) <= tolerance
            && abs(windowFrame.height - displayFrame.height) <= tolerance
    }

    private static func isUsableFrame(_ frame: CGRect) -> Bool {
        frame.origin.x.isFinite
            && frame.origin.y.isFinite
            && frame.width.isFinite
            && frame.height.isFinite
            && frame.width > 0
            && frame.height > 0
    }
}
