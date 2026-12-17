import Foundation

enum FollowUp {
    /// For example "Due tomorrow" or "Overdue since 12 Dec".
    static func text(due: Date, today: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: today, to: due).day ?? 0
        switch days {
        case ..<0: return "Overdue since \(due.formatted(.dateTime.day().month()))"
        case 0: return "Due today"
        case 1: return "Due tomorrow"
        default: return "Due \(due.formatted(.dateTime.weekday().day().month()))"
        }
    }
}
