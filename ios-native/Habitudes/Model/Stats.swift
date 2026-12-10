import Foundation

/// Streaks and figures for one habit, computed from its log.
struct HabitStats {
    var current: Int = 0
    var best: Int = 0
    /// "jours" or "semaines", depending on the schedule.
    var unit: String = "jours"
    /// Successful periods / periods that are over.
    var rate: Double = 0
    /// Days with a success (for `.amount`, days that reached the goal).
    var totalDone: Int = 0
    /// Sum of every logged quantity (`.amount` only).
    var totalAmount: Double = 0
    /// 0…100: an exponential average that rises with each success and falls with each miss.
    var strength: Int = 0

    init() {}

    init(habit: Habit, today: Day = .today) {
        let periods = HabitStats.periods(for: habit, today: today)
        unit = habit.schedule.isWeekly ? "semaines" : "jours"

        // Current streak: trailing run of successes. A last period still open
        // (today not done yet) neither counts nor breaks it.
        var trailing = periods
        if trailing.last == .open { trailing.removeLast() }
        current = 0
        for p in trailing.reversed() {
            if p == .done { current += 1 } else { break }
        }

        var run = 0
        best = 0
        for p in periods {
            switch p {
            case .done:
                run += 1
                best = max(best, run)
            case .missed:
                run = 0
            case .open:
                break
            }
        }

        let closed = periods.filter { $0 != .open }
        let done = closed.filter { $0 == .done }.count
        rate = closed.isEmpty ? 0 : Double(done) / Double(closed.count)

        let days = habit.start.through(today)
        totalDone = days.filter { habit.isDone(on: $0) }.count
        totalAmount = habit.log.values.reduce(0, +)

        var s = 0.0
        let alpha = 0.06
        for p in periods where p != .open {
            s = s * (1 - alpha) + (p == .done ? alpha : 0)
        }
        // A perfect record gets close to 100 after about two months.
        strength = Int((s * 100).rounded())
    }

    enum Period: Equatable { case done, missed, open }

    /// Every period from the habit's start to today, oldest first.
    static func periods(for habit: Habit, today: Day) -> [Period] {
        guard habit.start <= today else { return [] }

        switch (habit.kind, habit.schedule) {
        case (.quit, _):
            return habit.start.through(today).map { habit.isDone(on: $0) ? .done : .missed }

        case (_, .timesPerWeek(let n)):
            var out: [Period] = []
            var monday = habit.start.startOfWeek
            let thisWeek = today.startOfWeek
            while monday <= thisWeek {
                let count = (0..<7)
                    .map { monday.adding(days: $0) }
                    .filter { $0 >= habit.start && $0 <= today && habit.isDone(on: $0) }
                    .count
                if count >= n {
                    out.append(.done)
                } else if monday == thisWeek {
                    out.append(.open)
                } else {
                    out.append(.missed)
                }
                monday = monday.adding(days: 7)
            }
            return out

        default:
            return habit.start.through(today)
                .filter { habit.isDue(on: $0) }
                .map { day in
                    if habit.isDone(on: day) { return .done }
                    return day == today ? .open : .missed
                }
        }
    }
}

/// Figures across every active habit.
struct OverallStats {
    /// Days in a row where every due habit was done.
    var perfectStreak: Int = 0
    var bestPerfectStreak: Int = 0
    var doneToday: Int = 0
    var dueToday: Int = 0

    init(habits: [Habit], today: Day = .today) {
        let active = habits.filter { !$0.archived }
        let due = active.filter { $0.isDue(on: today) && !$0.schedule.isWeekly }
        dueToday = due.count
        doneToday = due.filter { $0.isDone(on: today) }.count

        guard let first = active.map(\.start).min() else { return }
        var run = 0
        var best = 0
        var current = 0
        for day in first.through(today) {
            let dueThatDay = active.filter { $0.isDue(on: day) && !$0.schedule.isWeekly }
            if dueThatDay.isEmpty { continue }
            let perfect = dueThatDay.allSatisfy { $0.isDone(on: day) }
            if perfect {
                run += 1
                best = max(best, run)
            } else if day != today {
                run = 0
            }
        }
        current = run
        perfectStreak = current
        bestPerfectStreak = best
    }

    /// Share of due habits done on a given day, 0…1 (nil when nothing was due).
    static func completion(habits: [Habit], on day: Day) -> Double? {
        let due = habits.filter { !$0.archived && $0.isDue(on: day) && !$0.schedule.isWeekly }
        guard !due.isEmpty else { return nil }
        let sum = due.map { $0.progress(on: day) }.reduce(0, +)
        return sum / Double(due.count)
    }
}
