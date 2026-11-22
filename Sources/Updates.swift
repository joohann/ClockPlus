import Foundation

/// Checks for new versions. The settings window only talks to this protocol (SparkleUpdater or NoUpdates).
@MainActor
protocol UpdaterService: AnyObject {
    /// False when this build has no update key; the Updates tab then says so.
    var isAvailable: Bool { get }
    var canCheckForUpdates: Bool { get }
    var automaticallyChecks: Bool { get set }
    var lastCheckDate: Date? { get }
    /// Checks now and shows Sparkle's dialog (also for "you are up to date").
    func checkForUpdates()
}

/// Used until Sparkle is configured (no public key in config.json).
@MainActor
final class NoUpdates: UpdaterService {
    var isAvailable: Bool { false }
    var canCheckForUpdates: Bool { false }
    var automaticallyChecks = false
    var lastCheckDate: Date? { nil }
    func checkForUpdates() {}
}
