import Foundation

/// Writes time differences in the approved notation: whole hours "6", half hours "4½",
/// quarter hours "4:45". Negative values use a real minus sign (−), like the mockup.
enum OffsetFormatter {
    static let minus = "\u{2212}"

    /// Unsigned amount of hours: "6", "4½", "4:45", "½".
    static func hours(minutes: Int) -> String {
        let total = abs(minutes)
        let hours = total / 60, rest = total % 60
        switch rest {
        case 0: return "\(hours)"
        case 30: return hours == 0 ? "½" : "\(hours)½"
        default: return String(format: "%d:%02d", hours, rest)
        }
    }

    /// Signed difference for compact places such as search results: "+6", "−4½", "0".
    static func signed(minutes: Int) -> String {
        guard minutes != 0 else { return "0" }
        return (minutes > 0 ? "+" : minus) + hours(minutes: minutes)
    }

    /// Offset from UTC in the usual clock notation: "UTC+7", "UTC+5:30", "UTC−3:30", "UTC".
    static func utc(minutes: Int) -> String {
        guard minutes != 0 else { return "UTC" }
        let total = abs(minutes)
        let amount = total % 60 == 0 ? "\(total / 60)" : String(format: "%d:%02d", total / 60, total % 60)
        return "UTC" + (minutes > 0 ? "+" : minus) + amount
    }
}
