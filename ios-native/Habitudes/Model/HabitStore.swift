import Foundation
import Observation
import SwiftUI

/// Every habit, saved as one JSON file in the app's Documents folder.
/// The same file is what "Exporter" writes and "Importer" reads.
@MainActor
@Observable
final class HabitStore {
    static let shared = HabitStore()

    private(set) var habits: [Habit] = []

    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("habitudes.json")
    }()

    init() {
        load()
    }

    // MARK: Reading

    var active: [Habit] {
        habits.filter { !$0.archived }.sorted { $0.order < $1.order }
    }

    var archived: [Habit] {
        habits.filter(\.archived).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func habit(_ id: UUID) -> Habit? {
        habits.first { $0.id == id }
    }

    // MARK: Editing

    func add(_ habit: Habit) {
        var h = habit
        h.order = (habits.map(\.order).max() ?? -1) + 1
        habits.append(h)
        save()
        Reminders.schedule(h)
    }

    func update(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[i] = habit
        save()
        Reminders.schedule(habit)
    }

    func delete(_ id: UUID) {
        habits.removeAll { $0.id == id }
        save()
        Reminders.cancel(id)
    }

    func setArchived(_ id: UUID, _ archived: Bool) {
        edit(id) { $0.archived = archived }
        if let h = habit(id) { Reminders.schedule(h) }
    }

    func move(from source: IndexSet, to destination: Int) {
        var list = active
        list.move(fromOffsets: source, toOffset: destination)
        for (i, h) in list.enumerated() {
            if let idx = habits.firstIndex(where: { $0.id == h.id }) { habits[idx].order = i }
        }
        save()
    }

    /// The one-tap action: done / undone, a relapse, or one more step of quantity.
    func tap(_ id: UUID, on day: Day) {
        edit(id) { h in
            switch h.kind {
            case .build:
                h.log[day.key] = h.value(on: day) >= 1 ? nil : 1
            case .quit:
                h.log[day.key] = h.value(on: day) > 0 ? nil : 1
            case .amount:
                h.log[day.key] = h.value(on: day) + max(h.step, 0.0001)
            }
        }
    }

    func setValue(_ id: UUID, on day: Day, _ value: Double) {
        edit(id) { h in
            h.log[day.key] = value <= 0 ? nil : value
        }
    }

    func setNote(_ id: UUID, on day: Day, _ note: String) {
        edit(id) { h in
            let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
            h.notes[day.key] = trimmed.isEmpty ? nil : trimmed
        }
    }

    /// Marks the habit done for the day (from a notification button): never undoes.
    func markDone(_ id: UUID, on day: Day) {
        edit(id) { h in
            switch h.kind {
            case .build: h.log[day.key] = 1
            case .amount: h.log[day.key] = max(h.value(on: day), h.goal)
            case .quit: break
            }
        }
    }

    private func edit(_ id: UUID, _ change: (inout Habit) -> Void) {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        change(&habits[i])
        save()
    }

    // MARK: Files

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            habits = []
            return
        }
        if let backup = try? HabitStore.decoder.decode(Backup.self, from: data) {
            habits = backup.habits
        }
    }

    private func save() {
        do {
            let data = try HabitStore.encoder.encode(Backup(habits: habits))
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            print("Save failed: \(error)")
        }
    }

    func exportData() throws -> Data {
        try HabitStore.encoder.encode(Backup(habits: habits))
    }

    /// Replaces every habit with the ones in the file.
    func importData(_ data: Data) throws {
        let backup = try HabitStore.decoder.decode(Backup.self, from: data)
        habits = backup.habits
        save()
        Reminders.rescheduleAll(habits)
    }

    func deleteEverything() {
        habits = []
        save()
        Reminders.rescheduleAll(habits)
    }

    struct Backup: Codable {
        var app = "Habitudes"
        var version = 1
        var exported = Date()
        var habits: [Habit]
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
