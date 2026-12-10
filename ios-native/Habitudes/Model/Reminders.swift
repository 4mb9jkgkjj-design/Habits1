import Foundation
import UserNotifications

/// Local notifications. They need no paid developer account.
enum Reminders {
    static let doneAction = "DONE"
    static let category = "HABIT"
    static let quitCategory = "HABIT_QUIT"

    private static var center: UNUserNotificationCenter { .current() }

    static func registerCategories() {
        let done = UNNotificationAction(identifier: doneAction, title: "C'est fait ✓", options: [])
        let habit = UNNotificationCategory(identifier: category, actions: [done], intentIdentifiers: [])
        let quit = UNNotificationCategory(identifier: quitCategory, actions: [], intentIdentifiers: [])
        center.setNotificationCategories([habit, quit])
    }

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func cancel(_ id: UUID) {
        let prefix = id.uuidString
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    static func rescheduleAll(_ habits: [Habit]) {
        center.removeAllPendingNotificationRequests()
        for h in habits { add(h) }
    }

    static func schedule(_ habit: Habit) {
        let prefix = habit.id.uuidString
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
            add(habit)
        }
    }

    private static func add(_ habit: Habit) {
        guard habit.reminder.enabled, !habit.archived else { return }

        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = line(for: habit)
        content.sound = .default
        content.categoryIdentifier = habit.kind == .quit ? quitCategory : category
        content.userInfo = ["habit": habit.id.uuidString]

        let time = DateComponents(hour: habit.reminder.hour, minute: habit.reminder.minute)

        switch habit.schedule {
        case .daily, .timesPerWeek:
            request(habit, "daily", content, UNCalendarNotificationTrigger(dateMatching: time, repeats: true))

        case .weekdays(let set):
            for wd in set.sorted() {
                var c = time
                c.weekday = wd
                request(habit, "wd\(wd)", content, UNCalendarNotificationTrigger(dateMatching: c, repeats: true))
            }

        case .everyNDays:
            // No repeating trigger fits "every N days": schedule the next few,
            // the app tops them up each time it opens.
            var day = Day.today
            var count = 0
            while count < 6 && day.days(to: .today) > -400 {
                if habit.isDue(on: day) {
                    var c = DateComponents(year: day.year, month: day.month, day: day.day)
                    c.hour = habit.reminder.hour
                    c.minute = habit.reminder.minute
                    if let date = Day.calendar.date(from: c), date > Date() {
                        request(habit, "d\(day.key)", content, UNCalendarNotificationTrigger(dateMatching: c, repeats: false))
                        count += 1
                    }
                }
                day = day.adding(days: 1)
            }
        }
    }

    private static func request(_ habit: Habit, _ suffix: String, _ content: UNNotificationContent, _ trigger: UNNotificationTrigger) {
        let r = UNNotificationRequest(identifier: "\(habit.id.uuidString)-\(suffix)", content: content, trigger: trigger)
        center.add(r)
    }

    private static func line(for habit: Habit) -> String {
        switch habit.kind {
        case .build:
            return ["C'est le moment. Un petit pas suffit.",
                    "Ta série t'attend 🔥",
                    "Deux minutes, et c'est coché.",
                    "Garde l'élan, tu es sur la bonne voie."].randomElement()!
        case .amount:
            let goal = Format.number(habit.goal)
            return "Objectif du jour : \(goal)\(habit.unit.isEmpty ? "" : " \(habit.unit)")."
        case .quit:
            return ["Tiens bon, chaque jour compte.",
                    "Encore une journée sans, tu peux être fier·e.",
                    "Respire. Tu gères."].randomElement()!
        }
    }
}
