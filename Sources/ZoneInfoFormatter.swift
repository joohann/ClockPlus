import Foundation

extension Zone {
    /// City from the IANA id: "America/New_York" gives "New York".
    var cityName: String {
        (timeZone.split(separator: "/").last.map(String.init) ?? timeZone).replacingOccurrences(of: "_", with: " ")
    }

    /// The custom name when set, else the city.
    var displayName: String { name ?? cityName }
}

/// Everything one zone row shows, ready for the menu.
struct ZoneInfo: Equatable {
    let name: String
    let time: String
    let dayLabel: String?   // "tomorrow"/"yesterday", only with "Show Day" on and another day
    let tooltip: String
}

/// Formats a zone for the menu: time, optional day label and the hover tooltip.
struct ZoneInfoFormatter {
    private let localizer: Localizing
    private let use24Hour: Bool
    private let showDay: Bool
    private let localTimeZone: TimeZone

    init(localizer: Localizing, use24Hour: Bool, showDay: Bool, localTimeZone: TimeZone = .current) {
        self.localizer = localizer
        self.use24Hour = use24Hour
        self.showDay = showDay
        self.localTimeZone = localTimeZone
    }

    func info(for zone: Zone, at date: Date) -> ZoneInfo {
        let timeZone = TimeZone(identifier: zone.timeZone) ?? localTimeZone
        let hour = use24Hour ? "H" : "h"
        let days = Self.dayOffset(of: date, in: timeZone, comparedTo: localTimeZone)
        let dayLabel = showDay && days != 0 ? localizer.t(days > 0 ? "day.tomorrow" : "day.yesterday") : nil

        // Tooltip: name / full date and time there / IANA id, abbreviation, UTC offset / difference with local.
        let fullDate = formatter("EEEEdMMMM" + hour + "mm", timeZone).string(from: date)
        let identity = [zone.timeZone, abbreviation(of: timeZone, at: date),
                        OffsetFormatter.utc(minutes: timeZone.secondsFromGMT(for: date) / 60)]
            .compactMap { $0 }
            .joined(separator: " · ")
        let difference = (timeZone.secondsFromGMT(for: date) - localTimeZone.secondsFromGMT(for: date)) / 60

        return ZoneInfo(
            name: zone.displayName,
            time: formatter(hour + "mm", timeZone).string(from: date),
            dayLabel: dayLabel,
            tooltip: [zone.displayName, fullDate, identity, relative(difference)].joined(separator: "\n"))
    }

    /// "6 hours ahead of local time", from the language file.
    private func relative(_ minutes: Int) -> String {
        guard minutes != 0 else { return localizer.t("offset.same") }
        let key = (minutes > 0 ? "offset.ahead" : "offset.behind") + (abs(minutes) == 60 ? ".one" : ".other")
        return localizer.t(key, ["hours": OffsetFormatter.hours(minutes: minutes)])
    }

    /// A real abbreviation such as "WIB" or "EST"; nil when macOS only knows an offset
    /// ("GMT+7", or "غرينتش+7" in Arabic). Real abbreviations have no digits.
    private func abbreviation(of timeZone: TimeZone, at date: Date) -> String? {
        let style: NSTimeZone.NameStyle = timeZone.isDaylightSavingTime(for: date) ? .shortDaylightSaving : .shortStandard
        guard let name = timeZone.localizedName(for: style, locale: localizer.locale),
              !name.hasPrefix("GMT"), !name.hasPrefix("UTC"),
              name.rangeOfCharacter(from: .decimalDigits) == nil else { return nil }
        return name
    }

    private func formatter(_ template: String, _ timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = localizer.locale
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    /// +1 when it is already tomorrow there, −1 when it is still yesterday, else 0.
    static func dayOffset(of date: Date, in zone: TimeZone, comparedTo local: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let there = calendar.dateComponents([.year, .month, .day], from: date)
        calendar.timeZone = local
        let here = calendar.dateComponents([.year, .month, .day], from: date)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        guard let thereDay = calendar.date(from: there), let hereDay = calendar.date(from: here) else { return 0 }
        return calendar.dateComponents([.day], from: hereDay, to: thereDay).day ?? 0
    }
}
