import Foundation
import ServiceManagement

/// Starts the app when the user logs in.
@MainActor
protocol LoginItemManaging {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool)
}

/// Through SMAppService (macOS 13+); the user sees and can switch it off in System Settings › Login Items.
struct LoginItem: LoginItemManaging {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Log.app.error("Open at login could not be changed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
