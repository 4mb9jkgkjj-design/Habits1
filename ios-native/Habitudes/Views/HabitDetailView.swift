import SwiftUI

struct HabitDetailView: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let habitID: UUID

    @State private var editing = false
    @State private var month: Day = Day.today.startOfMonth
    @State private var amountDay: Day?
    @State private var noteDay: Day?

    var body: some View {
        Group {
            if let habit = store.habit(habitID) {
                content(habit)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(Color(.systemGroupedBackground))
    }

    private func content(_ habit: Habit) -> some View {
        let stats = HabitStats(habit: habit)
        let color = habit.color.color

        return ScrollView {
            VStack(spacing: 16) {
                // Header
                VStack(spacing: 10) {
                    HabitIconView(icon: habit.icon, color: color, size: 72)
                    Text(habit.name)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                    Text(subtitle(habit))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)

                // Figures
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    StatTile(title: "Série actuelle", value: "\(stats.current)", detail: stats.unit,
                             icon: "flame.fill", color: .orange)
                    StatTile(title: "Record", value: "\(stats.best)", detail: stats.unit,
                             icon: "trophy.fill", color: .yellow)
                    StatTile(title: "Réussite", value: Format.percent(stats.rate),
                             detail: "depuis le début", icon: "chart.pie.fill", color: color)
                    if habit.kind == .amount {
                        StatTile(title: "Total", value: Format.number(stats.totalAmount),
                                 detail: habit.unit.isEmpty ? "au total" : habit.unit, icon: "sum", color: .teal)
                    } else {
                        StatTile(title: habit.kind == .quit ? "Jours sans" : "Jours faits", value: "\(stats.totalDone)",
                                 detail: "au total", icon: "calendar", color: .teal)
                    }
                }

                // Strength
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Force de l'habitude", systemImage: "bolt.heart.fill")
                                .font(.headline)
                            Spacer()
                            Text("\(stats.strength) %")
                                .font(.system(.headline, design: .rounded))
                                .foregroundStyle(color)
                        }
                        ProgressView(value: Double(stats.strength), total: 100)
                            .tint(color)
                        Text("Elle monte à chaque réussite et baisse doucement à chaque oubli.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                // Activity grid
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Activité")
                            .font(.headline)
                        Heatmap(habit: habit)
                    }
                }

                // Calendar
                Card {
                    MonthCalendar(habit: habit, month: $month) { day in
                        guard day <= .today else { return }
                        if habit.kind == .amount {
                            amountDay = day
                        } else {
                            withAnimation(.snappy) { store.tap(habit.id, on: day) }
                        }
                    } onLongPress: { day in
                        guard day <= .today else { return }
                        noteDay = day
                    }
                }

                // Notes
                let notes = noteItems(habit)
                if !notes.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Notes")
                                .font(.headline)
                            ForEach(notes) { item in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(color)
                                    Text(item.text)
                                        .font(.subheadline)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture { noteDay = item.day }
                            }
                        }
                    }
                }

                Text("Touche un jour du calendrier pour le cocher ou le décocher.\nAppui long pour écrire une note.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            HabitEditorView(habit: habit)
        }
        .sheet(item: $amountDay) { day in
            AmountSheet(habitID: habit.id, day: day)
                .presentationDetents([.height(340)])
        }
        .sheet(item: $noteDay) { day in
            NoteSheet(habitID: habit.id, day: day)
                .presentationDetents([.medium])
        }
    }

    private struct NoteItem: Identifiable {
        let day: Day
        let text: String
        var id: String { day.key }
    }

    private func noteItems(_ habit: Habit) -> [NoteItem] {
        var items: [NoteItem] = []
        for (key, text) in habit.notes {
            if let day = Day(key: key) { items.append(NoteItem(day: day, text: text)) }
        }
        return Array(items.sorted { $0.day > $1.day }.prefix(20))
    }

    private func subtitle(_ habit: Habit) -> String {
        var parts = [habit.kind.label, habit.schedule.label]
        if habit.kind == .amount {
            parts.append("\(Format.number(habit.goal)) \(habit.unit)".trimmingCharacters(in: .whitespaces))
        }
        if habit.archived { parts.append("archivée") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Heatmap

/// GitHub-style grid: one column per week, Monday at the top.
struct Heatmap: View {
    let habit: Habit
    var weeks: Int = 17

    var body: some View {
        let color = habit.color.color
        let firstMonday = Day.today.startOfWeek.adding(days: -7 * (weeks - 1))

        GeometryReader { geo in
            let gap: CGFloat = 4
            let side = (geo.size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks)

            HStack(alignment: .top, spacing: gap) {
                ForEach(0..<weeks, id: \.self) { w in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { d in
                            let day = firstMonday.adding(days: w * 7 + d)
                            RoundedRectangle(cornerRadius: side * 0.25, style: .continuous)
                                .fill(fill(day, color))
                                .frame(width: side, height: side)
                                .overlay {
                                    if day == .today {
                                        RoundedRectangle(cornerRadius: side * 0.25, style: .continuous)
                                            .stroke(Color.primary.opacity(0.6), lineWidth: 1.5)
                                    }
                                }
                        }
                    }
                }
            }
        }
        .aspectRatio(CGFloat(weeks) / 7, contentMode: .fit)
    }

    private func fill(_ day: Day, _ color: Color) -> Color {
        if day > .today || day < habit.start { return Color.secondary.opacity(0.08) }
        if habit.kind == .quit && habit.value(on: day) > 0 { return Color.red.opacity(0.7) }
        let p = habit.progress(on: day)
        if p <= 0 { return Color.secondary.opacity(0.16) }
        return color.opacity(0.3 + 0.7 * p)
    }
}

// MARK: - Month calendar

struct MonthCalendar: View {
    let habit: Habit
    @Binding var month: Day
    let onTap: (Day) -> Void
    let onLongPress: (Day) -> Void

    var body: some View {
        let color = habit.color.color
        let first = month.startOfMonth
        let leading = first.days(to: first.startOfWeek) * -1 // blanks before the 1st
        let count = month.daysInMonth

        VStack(spacing: 12) {
            HStack {
                Button {
                    withAnimation(.snappy) { month = month.addingMonths(-1) }
                } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(first.date.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "fr_FR"))).capitalized)
                    .font(.headline)
                Spacer()
                Button {
                    withAnimation(.snappy) { month = month.addingMonths(1) }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(month.addingMonths(1) > Day.today)
            }
            .font(.headline)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                ForEach(Weekday.ordered, id: \.short) { wd in
                    Text(wd.letter)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach((0..<leading).map { "blank\($0)" }, id: \.self) { _ in
                    Color.clear.frame(height: 36)
                }
                ForEach(first.through(first.adding(days: count - 1))) { day in
                    cell(day, color)
                        .onTapGesture { onTap(day) }
                        .onLongPressGesture { onLongPress(day) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: habit.log)
    }

    private func cell(_ day: Day, _ color: Color) -> some View {
        let future = day > .today
        let before = day < habit.start
        let done = habit.isDone(on: day)
        let p = habit.progress(on: day)
        let relapse = habit.kind == .quit && habit.value(on: day) > 0
        let due = habit.isDue(on: day)

        return ZStack {
            if relapse {
                Circle().fill(Color.red.opacity(0.8))
            } else if done && !before {
                Circle().fill(color)
            } else if habit.kind == .amount && p > 0 {
                ProgressRing(progress: p, color: color, lineWidth: 3)
            } else if day == .today {
                Circle().stroke(color, lineWidth: 1.5)
            }
            Text("\(day.day)")
                .font(.system(.subheadline, design: .rounded, weight: done || relapse ? .bold : .regular))
                .foregroundStyle((done && !before) || relapse ? Color.white : (future || before ? Color.secondary.opacity(0.5) : (due ? Color.primary : Color.secondary)))
            if habit.note(on: day) != nil {
                Circle()
                    .fill((done && !before) || relapse ? Color.white : color)
                    .frame(width: 4, height: 4)
                    .offset(y: 12)
            }
        }
        .frame(width: 36, height: 36)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
