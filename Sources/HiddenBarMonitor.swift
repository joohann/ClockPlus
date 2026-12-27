import AppKit

/// How Clock Plus opens its menu while Hidden Bar runs. Hidden Bar catches clicks on the macOS
/// clock (also on Clock Plus's area over it), expands, repeats the click and comes to the front;
/// each of those closes an ordinary menu.
enum HiddenBarMode: String, CaseIterable {
    /// A panel that looks like the menu and stays open while Hidden Bar does its work.
    case panel
    /// The ordinary menu, opened once Hidden Bar is done (about a second later).
    case wait
}

/// Knows whether Hidden Bar (the menu bar manager) runs, and when it comes to the front.
@MainActor
final class HiddenBarMonitor {
    nonisolated static let bundleIdentifier = "com.dwarvesv.minimalbar"

    var onChange: () -> Void = {}
    /// Called each time Hidden Bar becomes the active app.
    var onActivate: (() -> Void)?
    private(set) var isRunning = false

    init() {
        isRunning = Self.findRunning()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard Self.isHiddenBar(note) else { return }
                MainActor.assumeIsolated {
                    self?.isRunning = Self.findRunning()
                    self?.onChange()
                }
            }
        }
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard Self.isHiddenBar(note) else { return }
            MainActor.assumeIsolated { self?.onActivate?() }
        }
    }

    private static func findRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private nonisolated static func isHiddenBar(_ note: Notification) -> Bool {
        (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == bundleIdentifier
    }
}
