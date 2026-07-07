import Foundation
import ServiceManagement

@MainActor
struct LaunchAtLoginController {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    var statusKey: String {
        switch SMAppService.mainApp.status {
        case .enabled:
            "common.enabled"
        case .requiresApproval:
            "launchAtLogin.status.requiresApproval"
        case .notRegistered:
            "common.disabled"
        case .notFound:
            "launchAtLogin.status.unavailable"
        @unknown default:
            "launchAtLogin.status.unknown"
        }
    }

    func setEnabled(_ isEnabled: Bool) throws {
        if isEnabled {
            guard SMAppService.mainApp.status != .enabled else { return }
            try SMAppService.mainApp.register()
        } else {
            guard SMAppService.mainApp.status == .enabled else { return }
            try SMAppService.mainApp.unregister()
        }
    }
}
