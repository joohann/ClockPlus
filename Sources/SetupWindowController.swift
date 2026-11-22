import AppKit
import SwiftUI

/// Shows the first-run setup once. Closing it early also counts as done; everything it sets
/// can be changed later in the settings window.
@MainActor
final class SetupWindowController: NSObject, NSWindowDelegate {
    var onClose: () -> Void = {}
    private let setup: SetupModel
    private var window: NSWindow?

    init(setup: SetupModel) {
        self.setup = setup
        super.init()
        setup.onDone = { [weak self] in self?.window?.close() }
    }

    func show() {
        let host = NSHostingController(rootView: SetupView(setup: setup))
        host.sizingOptions = .preferredContentSize
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if !setup.settings.settings.setupCompleted { setup.settings.skipSetup() }
        onClose()
    }
}
