import Foundation

/// A calendar day such as "2026-12-20", with no time or time zone, so a
/// follow-up stays on the same day wherever the phone is.
enum DayString {
    private static var style: Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
    }

    static func make(from date: Date) -> String { date.formatted(style) }
    /// The first day of the month `date` is in.
    static func month(of date: Date) -> String { make(from: startOfMonth(date)) }
    static func startOfMonth(_ date: Date) -> Date { Calendar.current.dateInterval(of: .month, for: date)?.start ?? date }
    static func date(from day: String) -> Date? { try? Date(day, strategy: style) }
}
