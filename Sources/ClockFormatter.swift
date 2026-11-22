import Foundation

/// How the menu bar clock is shown. Value object; the settings store owns the user's choice.
struct ClockStyle: Equatable {
    var showSeconds = true
    var showDate = true
    var use24Hour = true

    static let standard = ClockStyle()
}

protocol ClockFormatting {
    func menuBarText(for date: Date) -> String
}

/// Formats the menu bar text like the macOS clock, e.g. "Sat 21 Nov 21:45:03".
/// Day and month names follow the locale of the app language.
struct ClockFormatter: ClockFormatting {
    private let dateFormatter: DateFormatter?
    private let timeFormatter: DateFormatter

    init(locale: Locale, style: ClockStyle, timeZone: TimeZone = .autoupdatingCurrent) {
        func make(_ template: String) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.setLocalizedDateFormatFromTemplate(template)
            return formatter
        }
        // "H" forces 24-hour and "h" 12-hour, whatever the locale prefers.
        let hour = style.use24Hour ? "H" : "h"
        timeFormatter = make(hour + (style.showSeconds ? "mmss" : "mm"))
        dateFormatter = style.showDate ? make("EEEdMMM") : nil
    }

    func menuBarText(for date: Date) -> String {
        // The macOS clock shows no comma after the weekday ("Sat 21 Nov"), in Latin or Arabic script.
        let day = dateFormatter?.string(from: date)
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "،", with: "")
        return [day, timeFormatter.string(from: date)]
            .compactMap { $0 }
            .joined(separator: " ")
    }
}
