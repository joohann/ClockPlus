import AppKit
import SwiftUI

/// The settings window: a native preferences toolbar with three tabs (General, Time Zones,
/// Updates). Each tab sizes the window to its content. The tab names follow the app language.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private var window: NSWindow?
    private var tabs: NSTabViewController?
    private let tabKeys = ["tab.general", "settings.timeZones", "tab.updates"]

    init(model: SettingsModel, store: ConfigStore) {
        self.model = model
        super.init()
        store.observe { [weak self] in self?.updateLabels() }
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible { window.center() }
        // A menu bar app is never frontmost by itself; bring the window to the front.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        let pages: [(String, AnyView)] = [
            ("gearshape", AnyView(GeneralSettingsView(model: model))),
            ("globe", AnyView(ZonesSettingsView(model: model))),
            ("arrow.triangle.2.circlepath", AnyView(UpdatesSettingsView(model: model))),
        ]
        for (index, (symbol, view)) in pages.enumerated() {
            let host = NSHostingController(rootView: view)
            host.sizingOptions = .preferredContentSize
            let item = NSTabViewItem(viewController: host)
            item.label = model.t(tabKeys[index])
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }
        self.tabs = tabs
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The tab controller sets the title on a tab switch only; start with the first tab's name.
        window.title = tabs.tabViewItems.first?.label ?? ""
        return window
    }

    private func updateLabels() {
        guard let tabs else { return }
        for (item, key) in zip(tabs.tabViewItems, tabKeys) { item.label = model.t(key) }
        window?.title = tabs.tabViewItems[tabs.selectedTabViewItemIndex].label
    }
}
