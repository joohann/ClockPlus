import AppKit

enum RenameResult: Equatable {
    case cancelled
    case renamed(String?)   // nil: back to the city name
}

@MainActor
protocol ZoneRenaming {
    func askName(for zone: Zone) -> RenameResult
}

/// A small native dialog with one text field. Empty means: use the original city name.
@MainActor
struct RenameZonePrompt: ZoneRenaming {
    let localizer: Localizing

    func askName(for zone: Zone) -> RenameResult {
        let alert = NSAlert()
        alert.messageText = localizer.t("rename.title", ["name": zone.displayName])
        alert.informativeText = localizer.t("rename.message")
        alert.addButton(withTitle: localizer.t("rename.save"))
        alert.addButton(withTitle: localizer.t("common.cancel"))

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = zone.name ?? ""
        field.placeholderString = zone.cityName
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        // A menu bar app is never frontmost by itself; bring the dialog to the front.
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return .cancelled }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return .renamed(text.isEmpty ? nil : text)
    }
}
