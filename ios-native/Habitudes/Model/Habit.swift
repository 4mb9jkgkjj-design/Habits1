import Foundation

enum HabitKind: String, Codable, CaseIterable, Identifiable {
    /// Something to do: one tap and the day is done.
    case build
    /// Something to avoid: every day without a relapse counts.
    case quit
    /// A quantity with a daily goal (glasses of water, pages, minutes…).
    case amount

    var id: String { rawValue }

    var label: String {
        switch self {
        case .build: return "À faire"
        case .quit: return "À éviter"
        case .amount: return "Quantité"
        }
    }

    var explanation: String {
        switch self {
        case .build: return "Un appui et c'est fait pour la journée."
        case .quit: return "Chaque jour sans écart compte. Note un écart quand ça arrive."
        case .amount: return "Ajoute une quantité jusqu'à atteindre ton objectif du jour."
        }
    }
}

enum Schedule: Codable, Hashable {
    case daily
    /// Weekdays in Calendar convention: 1 = Sunday … 7 = Saturday.
    case weekdays(Set<Int>)
    case timesPerWeek(Int)
    case everyNDays(Int)

    var label: String {
        switch self {
        case .daily:
            return "Tous les jours"
        case .weekdays(let set):
            if set.count == 7 { return "Tous les jours" }
            if set == [2, 3, 4, 5, 6] { return "En semaine" }
            if set == [1, 7] { return "Le week-end" }
            return Weekday.ordered.filter { set.contains($0.number) }.map(\.short).joined(separator: " ")
        case .timesPerWeek(let n):
            return "\(n) fois par semaine"
        case .everyNDays(let n):
            return n == 1 ? "Tous les jours" : "Tous les \(n) jours"
        }
    }

    var isWeekly: Bool {
        if case .timesPerWeek = self { return true }
        return false
    }
}

struct Weekday: Identifiable, Hashable {
    let number: Int // 1 = Sunday … 7 = Saturday
    let short: String
    let letter: String
    var id: Int { number }

    /// Monday first, the French way.
    static let ordered: [Weekday] = [
        Weekday(number: 2, short: "Lun", letter: "L"),
        Weekday(number: 3, short: "Mar", letter: "M"),
        Weekday(number: 4, short: "Mer", letter: "M"),
        Weekday(number: 5, short: "Jeu", letter: "J"),
        Weekday(number: 6, short: "Ven", letter: "V"),
        Weekday(number: 7, short: "Sam", letter: "S"),
        Weekday(number: 1, short: "Dim", letter: "D"),
    ]
}

struct Reminder: Codable, Hashable {
    var enabled: Bool = false
    var hour: Int = 20
    var minute: Int = 0
}

struct Habit: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var icon: String = "checkmark"
    var color: HabitColor = .violet
    var kind: HabitKind = .build
    var schedule: Schedule = .daily
    /// Daily goal for `.amount` habits.
    var goal: Double = 1
    var unit: String = ""
    /// Step added by one tap on an `.amount` habit.
    var step: Double = 1
    var reminder: Reminder = Reminder()
    var start: Day = .today
    var archived: Bool = false
    var order: Int = 0
    /// Day key → value. `.build`: 1 when done. `.quit`: number of relapses. `.amount`: quantity.
    var log: [String: Double] = [:]
    /// Day key → note written for that day.
    var notes: [String: String] = [:]

    func value(on day: Day) -> Double { log[day.key] ?? 0 }

    func note(on day: Day) -> String? {
        guard let n = notes[day.key], !n.isEmpty else { return nil }
        return n
    }

    /// Whether the day counts as a success for this habit.
    func isDone(on day: Day) -> Bool {
        switch kind {
        case .build: return value(on: day) >= 1
        case .amount: return value(on: day) >= max(goal, 0.0001)
        case .quit: return day >= start && day <= .today && value(on: day) == 0
        }
    }

    /// 0…1, how far the day went (used for rings and the grid shades).
    func progress(on day: Day) -> Double {
        switch kind {
        case .build: return value(on: day) >= 1 ? 1 : 0
        case .amount: return min(1, value(on: day) / max(goal, 0.0001))
        case .quit: return isDone(on: day) ? 1 : 0
        }
    }

    /// Whether the habit asks for something on that day.
    func isDue(on day: Day) -> Bool {
        guard day >= start else { return false }
        switch schedule {
        case .daily, .timesPerWeek:
            return true
        case .weekdays(let set):
            return set.contains(day.weekday)
        case .everyNDays(let n):
            return start.days(to: day) % max(n, 1) == 0
        }
    }

    func doneCount(inWeekOf day: Day) -> Int {
        let monday = day.startOfWeek
        return (0..<7).filter { isDone(on: monday.adding(days: $0)) }.count
    }

    var weeklyTarget: Int {
        if case .timesPerWeek(let n) = schedule { return max(1, n) }
        return 7
    }

    /// Text like "2/3 cette semaine" or "1,5 / 2 L".
    func status(on day: Day) -> String? {
        switch kind {
        case .amount:
            return "\(Format.number(value(on: day))) / \(Format.number(goal))\(unit.isEmpty ? "" : " \(unit)")"
        case .quit:
            let r = Int(value(on: day))
            return r == 0 ? nil : (r == 1 ? "1 écart" : "\(r) écarts")
        case .build:
            if schedule.isWeekly {
                return "\(doneCount(inWeekOf: day))/\(weeklyTarget) cette semaine"
            }
            return nil
        }
    }
}

enum Format {
    static func number(_ v: Double) -> String {
        if v.rounded() == v { return String(Int(v)) }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? String(v)
    }

    static func percent(_ v: Double) -> String {
        "\(Int((v * 100).rounded())) %"
    }
}
