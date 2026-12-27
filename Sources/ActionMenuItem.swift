import AppKit

/// A menu item that runs a closure, so the menu builder needs no @objc action methods.
final class ActionMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, keyEquivalent: String = "", handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("ActionMenuItem is not used from a nib")
    }

    @objc private func run() { handler() }

    /// Runs the item's action, for the menu panel that shows this item outside a real menu.
    func perform() { handler() }
}
