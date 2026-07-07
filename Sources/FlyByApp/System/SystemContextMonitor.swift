import AppKit
import CoreGraphics
import FlyByCore
import Foundation

struct SystemContextMonitor {
    func currentContext(
        isMonitoring: Bool,
        presentationMode: Bool,
        strictUnknownSystemSignals: Bool
    ) -> SystemSafetyContext {
        // FlyBy intentionally never reads system Focus status (it is excluded by
        // the App Store private-API guard and the app's privacy stance), so the
        // Focus signal is always reported as unknown to the safety policy.
        SystemContextDetector.context(
            isMonitoring: isMonitoring,
            presentationMode: presentationMode,
            strictUnknownSystemSignals: strictUnknownSystemSignals,
            focus: .unknown,
            runningApplications: Self.runningApplicationSnapshots(),
            windows: Self.windowSnapshots(),
            displays: Self.displaySnapshots(),
            frontmostProcessIdentifier: Self.frontmostProcessIdentifier()
        )
    }

    private static func runningApplicationSnapshots() -> [SystemRunningApplicationSnapshot] {
        NSWorkspace.shared.runningApplications.map { application in
            SystemRunningApplicationSnapshot(
                bundleIdentifier: application.bundleIdentifier,
                localizedName: application.localizedName
            )
        }
    }

    private static func windowSnapshots() -> [SystemWindowSnapshot] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windowInfo = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        return windowInfo.compactMap { info in
            guard let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary) else {
                return nil
            }

            let processIdentifier = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value
            let layer = (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0

            return SystemWindowSnapshot(
                ownerProcessIdentifier: processIdentifier,
                bounds: bounds,
                layer: layer
            )
        }
    }

    private static func displaySnapshots() -> [SystemDisplaySnapshot] {
        NSScreen.screens.map { screen in
            SystemDisplaySnapshot(frame: screen.frame)
        }
    }

    private static func frontmostProcessIdentifier() -> Int32? {
        NSWorkspace.shared.frontmostApplication?.processIdentifier
    }
}
