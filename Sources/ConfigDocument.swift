import Foundation

/// The user's settings. Stored in UserDefaults by UserDefaultsConfigRepository.
struct Settings: Equatable {
    var showSeconds = true
    var showDate = true
    var use24Hour = true
    var showDay = false
    /// Code of a file in Resources/lang, e.g. "nl"; nil follows the macOS language.
    var language: String?
    /// A click on the time of the macOS clock opens Clock Plus; Clock Plus itself shows an icon.
    var openViaSystemClock = false
    /// Tints the click area over the system clock, to check where it sits (defaults write only).
    var showClickArea = false
    /// Points between the end of the system clock's time and the screen edge (defaults write only).
    var systemClockInset = 20.0
    /// How the menu opens from the macOS clock while Hidden Bar runs.
    var hiddenBarMode = HiddenBarMode.panel
    /// The first-run setup has been finished or closed; it is not shown again.
    var setupCompleted = false

    var clockStyle: ClockStyle {
        ClockStyle(showSeconds: showSeconds, showDate: showDate, use24Hour: use24Hour)
    }
}

/// A time zone in the menu. Stored by IANA id, so daylight saving time is always right.
struct Zone: Equatable {
    var timeZone: String   // IANA id, e.g. "Asia/Jakarta"
    var name: String?      // custom display name; nil uses the city from the id
}

/// Everything the user set: the zones in menu order, and the settings.
struct ConfigDocument: Equatable {
    var zones: [Zone] = []
    var settings = Settings()

    static let standard = ConfigDocument()
}
