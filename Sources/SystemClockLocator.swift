import AppKit

/// Estimates where the time part of the macOS menu bar clock is: "01:55:11" in
/// "Sun 22 Nov 01:55:11". The clock is always the rightmost item, so the time ends at the
/// right edge minus a small inset; its width follows from the clock's own settings.
/// Without Accessibility access macOS does not tell an app the exact frame, hence the estimate.
struct SystemClockLocator {
    /// Space between the end of the time and the right edge of the screen, in points
    /// (measured on macOS 27: about 21).
    var rightInset: CGFloat = 20
    /// The area starts this much before the time, in the gap after the date, so the first digit is
    /// in and the highlight pill has room on the left.
    private let leadingSlack: CGFloat = 6

    private struct ClockPreferences {
        var isAnalog = false
        var showSeconds = false
        var show24Hour = true
        var showAMPM = true
    }

    /// The area over the time on this screen, from the start of the time to the screen edge.
    /// Nil when there is nothing to cover, such as with a menu bar that hides itself.
    func timeArea(on screen: NSScreen) -> NSRect? {
        guard !UserDefaults.standard.bool(forKey: "_HIHideMenuBar") else { return nil }
        let preferences = readPreferences()
        let height = menuBarHeight(on: screen)
        let width = preferences.isAnalog ? 22 : timeWidth(preferences)
        let left = screen.frame.maxX - rightInset - width - leadingSlack
        return NSRect(x: left, y: screen.frame.maxY - height, width: screen.frame.maxX - left, height: height)
    }

    private func readPreferences() -> ClockPreferences {
        let defaults = UserDefaults(suiteName: "com.apple.menuextra.clock")
        var preferences = ClockPreferences()
        func flag(_ key: String) -> Bool? { defaults?.object(forKey: key) as? Bool }
        preferences.isAnalog = flag("IsAnalog") ?? false
        preferences.showSeconds = flag("ShowSeconds") ?? false
        preferences.show24Hour = flag("Show24Hour") ?? true
        preferences.showAMPM = flag("ShowAMPM") ?? true
        return preferences
    }

    /// Width of the time as the clock draws it, measured with the menu bar font.
    private func timeWidth(_ preferences: ClockPreferences) -> CGFloat {
        var template = (preferences.show24Hour ? "H" : "h") + "mm" + (preferences.showSeconds ? "ss" : "")
        if !preferences.show24Hour && preferences.showAMPM { template += "a" }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate(template)
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
        return ceil((formatter.string(from: Date()) as NSString).size(withAttributes: [.font: font]).width)
    }

    private func menuBarHeight(on screen: NSScreen) -> CGFloat {
        let height = screen.frame.maxY - screen.visibleFrame.maxY
        return height > 0 ? height : NSStatusBar.system.thickness
    }
}
