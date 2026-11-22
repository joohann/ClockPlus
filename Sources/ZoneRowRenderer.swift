import AppKit

/// Turns zone rows into attributed menu titles: name left, optional day label in small grey,
/// time right-aligned. Tab stops are measured over all rows, so the times line up.
@MainActor
struct ZoneRowRenderer {
    private let font = NSFont.menuFont(ofSize: 0)
    private let gap: CGFloat = 24        // between the name and the right-hand columns
    private let columnGap: CGFloat = 10  // between the day label and the time
    /// Short rows are widened to at least this, so a menu with one short city is not cramped.
    private let minimumWidth: CGFloat = 170

    /// `otherTitles` are the menu's other items (Settings…, Quit): the rows are made at least as
    /// wide, so they set the menu's width and the time ends at its right edge.
    func titles(for rows: [ZoneInfo], atLeastAsWideAs otherTitles: [String] = []) -> [NSAttributedString] {
        let small = NSFont.menuFont(ofSize: font.pointSize - 2)
        let timeFont = NSFont.monospacedDigitSystemFont(ofSize: font.pointSize, weight: .regular)
        let minimumWidth = max(self.minimumWidth, otherTitles.map { width($0, font) }.max() ?? 0)

        let nameWidth = rows.map { width($0.name, font) }.max() ?? 0
        let dayWidth = rows.compactMap { $0.dayLabel.map { width($0, small) } }.max() ?? 0
        let timeWidth = rows.map { width($0.time, timeFont) }.max() ?? 0

        var stops: [NSTextTab] = []
        let natural = nameWidth + gap + (dayWidth > 0 ? dayWidth + columnGap : 0) + timeWidth
        var x = nameWidth + gap + max(0, minimumWidth - natural)
        if dayWidth > 0 {
            x += dayWidth
            stops.append(NSTextTab(textAlignment: .right, location: x))
            x += columnGap
        }
        x += timeWidth
        stops.append(NSTextTab(textAlignment: .right, location: x))

        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = stops
        // The menu stays left to right, also when a name is Arabic.
        paragraph.baseWritingDirection = .leftToRight

        return rows.map { row in
            let title = NSMutableAttributedString(string: row.name, attributes: [.font: font, .paragraphStyle: paragraph])
            if dayWidth > 0 {
                title.append(NSAttributedString(string: "\t" + (row.dayLabel ?? ""), attributes: [
                    .font: small, .foregroundColor: NSColor.secondaryLabelColor, .paragraphStyle: paragraph,
                ]))
            }
            title.append(NSAttributedString(string: "\t" + row.time, attributes: [.font: timeFont, .paragraphStyle: paragraph]))
            return title
        }
    }

    private func width(_ text: String, _ font: NSFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}
