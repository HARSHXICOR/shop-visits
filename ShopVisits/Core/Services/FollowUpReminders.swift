import Foundation
import UserNotifications

/// One notification for a morning, naming every shop due that day.
struct Reminder: Equatable {
    static let hour = 9
    /// iOS keeps at most 64 waiting notifications per app.
    static let limit = 60

    let day: Date
    let title: String
    let body: String

    /// Reminders for the mornings still to come, soonest first.
    static func plan(for shops: [Shop], now: Date) -> [Reminder] {
        let calendar = Calendar.current
        let byDay = Dictionary(grouping: shops.filter { $0.followUpDue != nil }) { calendar.startOfDay(for: $0.followUpDue!) }
        return byDay.keys.sorted()
            .filter { day in calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day).map { $0 > now } ?? false }
            .prefix(limit)
            .map { day in
                let names = byDay[day]!.map(\.name).sorted()
                return Reminder(day: day,
                                title: names.count == 1 ? "Follow-up due today" : "\(names.count) follow-ups due today",
                                body: names.formatted(.list(type: .and)))
            }
    }
}

@MainActor
protocol ReminderScheduling: AnyObject {
    /// Replaces every waiting reminder. `asking` may show the permission prompt.
    func replace(with reminders: [Reminder], asking: Bool)
    /// True if the user has refused notifications in iOS.
    func isDenied() async -> Bool
}

/// Local notifications, so they arrive without signal.
@MainActor
final class NotificationReminders: ReminderScheduling {
    private var current: Task<Void, Never>?

    func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    func replace(with reminders: [Reminder], asking: Bool) {
        let previous = current
        current = Task {
            await previous?.value // one at a time, so an older list never overwrites a newer one
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            guard !reminders.isEmpty else { return }
            // iOS shows its prompt only the first time.
            if asking { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
            for reminder in reminders {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                var when = Calendar.current.dateComponents([.year, .month, .day], from: reminder.day)
                when.hour = Reminder.hour
                try? await center.add(UNNotificationRequest(
                    identifier: "follow-up-\(DayString.make(from: reminder.day))", content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
            }
        }
    }
}
