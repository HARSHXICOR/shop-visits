import Foundation

/// A calendar day such as "2026-12-20", with no time or time zone, so a
/// follow-up stays on the same day wherever the phone is.
enum DayString {
    private static var style: Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
    }

    static func make(from date: Date) -> String { date.formatted(style) }
    static func date(from day: String) -> Date? { try? Date(day, strategy: style) }
}
