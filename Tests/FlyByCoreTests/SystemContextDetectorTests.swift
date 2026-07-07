import CoreGraphics
import XCTest
@testable import FlyByCore

final class SystemContextDetectorTests: XCTestCase {
    func testScreenSharingDetectsAppleRemoteSharingProcesses() {
        let runningApplications = [
            SystemRunningApplicationSnapshot(bundleIdentifier: "com.apple.finder", localizedName: "Finder"),
            SystemRunningApplicationSnapshot(bundleIdentifier: "com.apple.ScreenSharing", localizedName: "Screen Sharing")
        ]

        XCTAssertEqual(
            SystemContextDetector.screenSharingState(runningApplications: runningApplications),
            .active
        )
    }

    func testScreenSharingReturnsInactiveWhenKnownApplicationsDoNotMatch() {
        let runningApplications = [
            SystemRunningApplicationSnapshot(bundleIdentifier: "com.apple.finder", localizedName: "Finder"),
            SystemRunningApplicationSnapshot(bundleIdentifier: "com.apple.dt.Xcode", localizedName: "Xcode")
        ]

        XCTAssertEqual(
            SystemContextDetector.screenSharingState(runningApplications: runningApplications),
            .inactive
        )
    }

    func testFullscreenDetectsFrontmostLayerZeroWindowMatchingDisplaySize() {
        let windows = [
            SystemWindowSnapshot(
                ownerProcessIdentifier: 42,
                bounds: CGRect(x: 0, y: 0, width: 1440, height: 900),
                layer: 0
            )
        ]
        let displays = [
            SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        ]

        XCTAssertEqual(
            SystemContextDetector.fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: 42
            ),
            .active
        )
    }

    func testFullscreenRequiresWindowFrameToCoverDisplayNotJustMatchDisplaySize() {
        let windows = [
            SystemWindowSnapshot(
                ownerProcessIdentifier: 42,
                bounds: CGRect(x: 120, y: 80, width: 1440, height: 900),
                layer: 0
            )
        ]
        let displays = [
            SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        ]

        XCTAssertEqual(
            SystemContextDetector.fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: 42
            ),
            .inactive
        )
    }

    func testFullscreenFrameMatchingAllowsSmallCoreGraphicsTolerance() {
        let windows = [
            SystemWindowSnapshot(
                ownerProcessIdentifier: 42,
                bounds: CGRect(x: 1.5, y: -1.5, width: 1438.5, height: 901.5),
                layer: 0
            )
        ]
        let displays = [
            SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        ]

        XCTAssertEqual(
            SystemContextDetector.fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: 42
            ),
            .active
        )
    }

    func testFullscreenIgnoresInvalidZeroSizedGeometrySnapshots() {
        let windows = [
            SystemWindowSnapshot(
                ownerProcessIdentifier: 42,
                bounds: CGRect(x: 0, y: 0, width: 0, height: 0),
                layer: 0
            )
        ]
        let displays = [
            SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 0, height: 0))
        ]

        XCTAssertEqual(
            SystemContextDetector.fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: 42
            ),
            .inactive
        )
    }

    func testFullscreenIgnoresNonFrontmostAndNonBaseLayerWindows() {
        let windows = [
            SystemWindowSnapshot(
                ownerProcessIdentifier: 99,
                bounds: CGRect(x: 0, y: 0, width: 1440, height: 900),
                layer: 0
            ),
            SystemWindowSnapshot(
                ownerProcessIdentifier: 42,
                bounds: CGRect(x: 0, y: 0, width: 1440, height: 900),
                layer: 25
            )
        ]
        let displays = [
            SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        ]

        XCTAssertEqual(
            SystemContextDetector.fullscreenState(
                windows: windows,
                displays: displays,
                frontmostProcessIdentifier: 42
            ),
            .inactive
        )
    }

    func testScreenSharingDetectsThirdPartyRemoteAccessTools() {
        XCTAssertEqual(
            SystemContextDetector.screenSharingState(runningApplications: [
                SystemRunningApplicationSnapshot(bundleIdentifier: "com.teamviewer.TeamViewer", localizedName: "TeamViewer")
            ]),
            .active
        )
        XCTAssertEqual(
            SystemContextDetector.screenSharingState(runningApplications: [
                SystemRunningApplicationSnapshot(bundleIdentifier: "com.philandro.anydesk", localizedName: "AnyDesk")
            ]),
            .active
        )
    }

    func testScreenSharingTreatsMeetingAppsAsInactiveBecauseRunningIsNotSharing() {
        XCTAssertEqual(
            SystemContextDetector.screenSharingState(runningApplications: [
                SystemRunningApplicationSnapshot(bundleIdentifier: "us.zoom.xos", localizedName: "zoom.us")
            ]),
            .inactive
        )
    }

    func testBuildsSafetyContextForwardingProvidedFocusAndPresentationFlags() {
        let context = SystemContextDetector.context(
            isMonitoring: true,
            presentationMode: true,
            strictUnknownSystemSignals: true,
            focus: .active,
            runningApplications: [
                SystemRunningApplicationSnapshot(bundleIdentifier: "com.apple.finder", localizedName: "Finder")
            ],
            windows: [],
            displays: [SystemDisplaySnapshot(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))],
            frontmostProcessIdentifier: 42
        )

        XCTAssertEqual(context.isMonitoring, true)
        XCTAssertEqual(context.presentationMode, true)
        XCTAssertEqual(context.strictUnknownSystemSignals, true)
        XCTAssertEqual(context.focusMode, .active)
        XCTAssertEqual(context.screenSharing, .inactive)
        XCTAssertEqual(context.fullscreen, .unknown)
    }
}
