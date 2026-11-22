import AppKit

/// A small native panel: search field, results (city, IANA id, difference with local time),
/// Cancel and Add. Enter adds the selected result, Esc cancels, the arrow keys move
/// through the results while typing, and a double click adds a row.
@MainActor
final class AddZonePanelController: NSObject, NSWindowDelegate, NSSearchFieldDelegate,
                                    NSTableViewDataSource, NSTableViewDelegate {
    var onClose: () -> Void = {}
    private let search: TimeZoneSearch
    private let localizer: Localizing
    private let onAdd: (TimeZoneSearchResult) -> Void
    private let panel: NSPanel
    private let field = NSSearchField()
    private let table = NSTableView()
    private let emptyLabel = NSTextField(labelWithString: "")
    private let addButton = NSButton(title: "", target: nil, action: nil)
    private var results: [TimeZoneSearchResult] = []
    private var offsets: [String] = []

    private enum Column: String, CaseIterable {
        case city, identifier, offset
    }

    init(search: TimeZoneSearch, localizer: Localizing, onAdd: @escaping (TimeZoneSearchResult) -> Void) {
        self.search = search
        self.localizer = localizer
        self.onAdd = onAdd
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 360),
                        styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init()
        build()
    }

    func show() {
        update(query: "")
        panel.center()
        // A menu bar app is never frontmost by itself; bring the panel to the front.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
    }

    func close() {
        panel.close()
    }

    // MARK: Layout

    private func build() {
        panel.title = localizer.t("addZone.title")
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false   // no Dock icon to bring it back with
        panel.delegate = self

        field.placeholderString = localizer.t("addZone.searchPlaceholder")
        field.delegate = self

        for column in Column.allCases {
            let tableColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(column.rawValue))
            // The city column takes whatever room is left (first-column autoresizing).
            switch column {
            case .city: tableColumn.width = 120
            case .identifier: tableColumn.width = 150
            case .offset: tableColumn.width = 44
            }
            table.addTableColumn(tableColumn)
        }
        table.headerView = nil
        table.rowHeight = 24
        table.style = .inset
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(addSelected)

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        emptyLabel.stringValue = localizer.t("addZone.noResults")
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.isHidden = true

        let cancel = NSButton(title: localizer.t("common.cancel"), target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        addButton.title = localizer.t("addZone.add")
        addButton.target = self
        addButton.action = #selector(addSelected)
        addButton.keyEquivalent = "\r"
        let buttons = NSStackView(views: [cancel, addButton])
        buttons.spacing = 8

        let content = panel.contentView!
        for view in [field, scroll, emptyLabel, buttons] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            field.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            field.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            field.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            scroll.topAnchor.constraint(equalTo: field.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: field.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: field.trailingAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            buttons.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 16),
            buttons.trailingAnchor.constraint(equalTo: field.trailingAnchor),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
        ])
    }

    // MARK: Results

    private func update(query: String) {
        results = search.search(query)
        let local = TimeZone.current.secondsFromGMT()
        offsets = results.map { result in
            let minutes = ((TimeZone(identifier: result.timeZone)?.secondsFromGMT() ?? local) - local) / 60
            return localizer.t("offset.short", ["offset": OffsetFormatter.signed(minutes: minutes)])
        }
        table.reloadData()
        if results.isEmpty {
            table.deselectAll(nil)
        } else {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
        emptyLabel.isHidden = !results.isEmpty
        addButton.isEnabled = !results.isEmpty
    }

    private func moveSelection(by offset: Int) {
        guard !results.isEmpty else { return }
        let row = min(max(table.selectedRow + offset, 0), results.count - 1)
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    // MARK: Actions

    @objc private func addSelected() {
        let row = table.selectedRow
        guard results.indices.contains(row) else { return }
        onAdd(results[row])
        close()
    }

    @objc private func cancel() {
        close()
    }

    // MARK: NSSearchFieldDelegate

    func controlTextDidChange(_ notification: Notification) {
        update(query: field.stringValue)
    }

    /// Keys typed in the search field: Enter adds, Esc cancels, arrows move the selection.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)): addSelected()
        case #selector(NSResponder.cancelOperation(_:)): cancel()
        case #selector(NSResponder.moveDown(_:)): moveSelection(by: 1)
        case #selector(NSResponder.moveUp(_:)): moveSelection(by: -1)
        default: return false
        }
        return true
    }

    // MARK: NSTableViewDataSource / Delegate

    func numberOfRows(in tableView: NSTableView) -> Int { results.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn, let column = Column(rawValue: tableColumn.identifier.rawValue) else { return nil }
        let cell = (tableView.makeView(withIdentifier: tableColumn.identifier, owner: self) as? NSTableCellView)
            ?? makeCell(column, identifier: tableColumn.identifier)
        switch column {
        case .city: cell.textField?.stringValue = results[row].name
        case .identifier: cell.textField?.stringValue = results[row].timeZone
        case .offset: cell.textField?.stringValue = offsets[row]
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        addButton.isEnabled = table.selectedRow >= 0
    }

    /// A cell view with one label; NSTableCellView turns its text white on a selected row.
    private func makeCell(_ column: Column, identifier: NSUserInterfaceItemIdentifier) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = identifier
        let label = NSTextField(labelWithString: "")
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        if column == .city {
            label.font = .systemFont(ofSize: NSFont.systemFontSize)
        } else {
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            label.textColor = .secondaryLabelColor
            label.alignment = column == .offset ? .right : .left
        }
        cell.addSubview(label)
        cell.textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    // MARK: NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
