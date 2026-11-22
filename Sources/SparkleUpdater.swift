import AppKit
import Sparkle

/// Updates through Sparkle 2. Feed URL, public key and check interval come from Info.plist,
/// which scripts/build.sh fills from config.json. Every update must carry a valid EdDSA signature.
/// Automatic background checks are on by default (SUEnableAutomaticChecks).
@MainActor
final class SparkleUpdater: NSObject, UpdaterService, SPUStandardUserDriverDelegate {
    private var controller: SPUStandardUpdaterController!

    override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil,
                                                  userDriverDelegate: self)
    }

    var isAvailable: Bool { true }
    var canCheckForUpdates: Bool { controller.updater.canCheckForUpdates }
    var lastCheckDate: Date? { controller.updater.lastUpdateCheckDate }

    var automaticallyChecks: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    func checkForUpdates() {
        // A menu bar app is never frontmost by itself; bring Sparkle's window to the front.
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    // MARK: SPUStandardUserDriverDelegate

    /// Tells Sparkle this background app handles scheduled updates gently (no window popping up
    /// behind other apps): when one is found, the app comes to the front with Sparkle's dialog.
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        guard handleShowingUpdate else { return }
        Task { @MainActor in NSApp.activate(ignoringOtherApps: true) }
    }
}
