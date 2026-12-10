import Foundation

/// A calendar day with no time and no time zone, stored as "yyyy-MM-dd".
/// Every habit log is keyed by a `Day`, so changing time zone never moves a check.
struct Day: Hashable, Comparable, Codable, Identifiable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    var id: String { key }

    static let calendar: Calendar = {
        var cal = Calendar.current
        cal.locale = Locale(identifier: "fr_FR")
        cal.firstWeekday = 2 // Monday
        return cal
    }()

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date) {
        let c = Day.calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    init?(key: String) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    static var today: Day { Day(Date()) }

    var key: String { String(format: "%04d-%02d-%02d", year, month, day) }
    var description: String { key }

    /// Noon on that day, so daylight saving changes never push it to another day.
    var date: Date {
        Day.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }

    func adding(days: Int) -> Day {
        Day(Day.calendar.date(byAdding: .day, value: days, to: date) ?? date)
    }

    func days(to other: Day) -> Int {
        let a = Day.calendar.startOfDay(for: date)
        let b = Day.calendar.startOfDay(for: other.date)
        return Day.calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// 1 = Sunday … 7 = Saturday (Calendar convention).
    var weekday: Int { Day.calendar.component(.weekday, from: date) }

    /// The Monday that starts this day's week.
    var startOfWeek: Day {
        let offset = (weekday + 5) % 7 // Monday → 0, Sunday → 6
        return adding(days: -offset)
    }

    var startOfMonth: Day { Day(year: year, month: month, day: 1) }

    var daysInMonth: Int {
        Day.calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    func addingMonths(_ n: Int) -> Day {
        Day(Day.calendar.date(byAdding: .month, value: n, to: startOfMonth.date) ?? date)
    }

    static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // Codable as a plain string.
    init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let d = Day(key: s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad day \(s)"))
        }
        self = d
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(key)
    }
}

extension Day {
    /// Every day from `self` to `end`, both included.
    func through(_ end: Day) -> [Day] {
        guard self <= end else { return [] }
        var out: [Day] = []
        var d = self
        while d <= end {
            out.append(d)
            d = d.adding(days: 1)
        }
        return out
    }
}
