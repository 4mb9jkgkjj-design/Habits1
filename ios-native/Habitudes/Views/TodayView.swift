import SwiftUI

struct TodayView: View {
    @Environment(HabitStore.self) private var store
    @State private var selected: Day = .today
    @State private var editing: Habit?
    @State private var creating = false
    @State private var amountFor: Habit?
    @State private var noteFor: Habit?
    @State private var confetti = false

    private var due: [Habit] { store.active.filter { $0.isDue(on: selected) } }
    private var notDue: [Habit] { store.active.filter { !$0.isDue(on: selected) && $0.start <= selected } }

    private var allDone: Bool {
        let daily = store.active.filter { $0.isDue(on: .today) && !$0.schedule.isWeekly }
        return !daily.isEmpty && daily.allSatisfy { $0.isDone(on: .today) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    WeekStrip(selected: $selected)

                    if store.active.isEmpty {
                        EmptyHabits { creating = true }
                    } else {
                        SummaryCard(day: selected)

                        VStack(spacing: 10) {
                            ForEach(due) { habit in
                                row(habit)
                            }
                        }

                        if !notDue.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Pas prévu ce jour-là")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)
                                ForEach(notDue) { habit in
                                    row(habit).opacity(0.55)
                                }
                            }
                            .padding(.top, 6)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
                .animation(.snappy, value: store.active.map(\.id))
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        creating = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                    }
                    .accessibilityLabel("Nouvelle habitude")
                }
                if selected != .today {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Aujourd'hui") {
                            withAnimation { selected = .today }
                        }
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                HabitDetailView(habitID: id)
            }
            .sheet(isPresented: $creating) {
                HabitEditorView(habit: nil)
            }
            .sheet(item: $editing) { habit in
                HabitEditorView(habit: habit)
            }
            .sheet(item: $amountFor) { habit in
                AmountSheet(habitID: habit.id, day: selected)
                    .presentationDetents([.height(340)])
            }
            .sheet(item: $noteFor) { habit in
                NoteSheet(habitID: habit.id, day: selected)
                    .presentationDetents([.medium])
            }
            .overlay {
                if confetti {
                    ConfettiView()
                        .task {
                            try? await Task.sleep(for: .seconds(3))
                            confetti = false
                        }
                }
            }
            .onChange(of: allDone) { was, now in
                if now && !was { confetti = true }
            }
            .sensoryFeedback(.success, trigger: allDone) { _, now in now }
        }
    }

    private var title: String {
        if selected == .today { return "Aujourd'hui" }
        if selected == Day.today.adding(days: -1) { return "Hier" }
        return selected.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized
    }

    private func row(_ habit: Habit) -> some View {
        HabitRow(habit: habit, day: selected) {
            withAnimation(.snappy) { store.tap(habit.id, on: selected) }
        }
        .contextMenu {
            if habit.kind == .amount {
                Button { amountFor = habit } label: { Label("Saisir une quantité", systemImage: "number") }
            }
            Button { noteFor = habit } label: { Label("Note du jour", systemImage: "note.text") }
            Button { editing = habit } label: { Label("Modifier", systemImage: "pencil") }
            Button { store.setArchived(habit.id, true) } label: { Label("Archiver", systemImage: "archivebox") }
        }
    }
}

// MARK: - Row

struct HabitRow: View {
    let habit: Habit
    let day: Day
    let onTap: () -> Void

    var body: some View {
        let stats = HabitStats(habit: habit)
        let color = habit.color.color

        HStack(spacing: 14) {
            NavigationLink(value: habit.id) {
                HStack(spacing: 14) {
                    HabitIconView(icon: habit.icon, color: color)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(habit.name)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .strikethrough(habit.kind == .build && habit.isDone(on: day), color: .secondary)
                            .lineLimit(2)

                        HStack(spacing: 8) {
                            if stats.current > 0 {
                                Label("\(stats.current)", systemImage: "flame.fill")
                                    .foregroundStyle(.orange)
                                    .labelStyle(CompactLabel())
                            }
                            if let status = habit.status(on: day) {
                                Text(status)
                            } else {
                                Text(habit.schedule.label)
                            }
                            if habit.note(on: day) != nil {
                                Image(systemName: "note.text")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            CheckButton(habit: habit, day: day, action: onTap)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct CompactLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) {
            configuration.icon
            configuration.title.fontWeight(.semibold)
        }
    }
}

// MARK: - Summary

struct SummaryCard: View {
    @Environment(HabitStore.self) private var store
    @AppStorage("accent") private var accentRaw = HabitColor.violet.rawValue
    private var accent: Color { (HabitColor(rawValue: accentRaw) ?? .violet).color }
    let day: Day

    var body: some View {
        let due = store.active.filter { $0.isDue(on: day) && !$0.schedule.isWeekly }
        let done = due.filter { $0.isDone(on: day) }.count
        let progress = OverallStats.completion(habits: store.active, on: day) ?? 0
        let overall = OverallStats(habits: store.habits)

        HStack(spacing: 18) {
            ZStack {
                ProgressRing(progress: progress, color: accent, lineWidth: 9)
                Text(Format.percent(progress))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
            }
            .frame(width: 70, height: 70)

            VStack(alignment: .leading, spacing: 4) {
                Text(message(done: done, total: due.count))
                    .font(.headline)
                Text("\(done) sur \(due.count) habitude\(due.count > 1 ? "s" : "")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if overall.perfectStreak > 1 {
                    Label("\(overall.perfectStreak) jours parfaits d'affilée", systemImage: "crown.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.yellow)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func message(done: Int, total: Int) -> String {
        if total == 0 { return "Journée libre" }
        if done == total { return "Tout est fait 🎉" }
        if done == 0 { return day == .today ? "C'est parti !" : "Rien de coché" }
        if Double(done) / Double(total) >= 0.5 { return "Plus que \(total - done), courage" }
        return "Bien lancé"
    }
}

// MARK: - Week strip

struct WeekStrip: View {
    @Environment(HabitStore.self) private var store
    @AppStorage("accent") private var accentRaw = HabitColor.violet.rawValue
    private var accent: Color { (HabitColor(rawValue: accentRaw) ?? .violet).color }
    @Binding var selected: Day

    private let days: [Day] = Day.today.adding(days: -59).through(.today)

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(days) { day in
                        cell(day)
                            .id(day)
                            .onTapGesture {
                                withAnimation(.snappy) { selected = day }
                            }
                    }
                }
                .padding(.vertical, 4)
            }
            .onAppear { proxy.scrollTo(Day.today, anchor: .trailing) }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func cell(_ day: Day) -> some View {
        let isSelected = day == selected
        let progress = OverallStats.completion(habits: store.active, on: day)
        let letter = Weekday.ordered.first { $0.number == day.weekday }?.letter ?? ""

        return VStack(spacing: 6) {
            Text(letter)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
            ZStack {
                if let progress {
                    ProgressRing(progress: progress, color: isSelected ? .white : accent, lineWidth: 3)
                }
                Text("\(day.day)")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(isSelected ? .white : .primary)
            }
            .frame(width: 32, height: 32)
        }
        .frame(width: 44, height: 66)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? accent : Color(.secondarySystemGroupedBackground))
        )
        .overlay(alignment: .bottom) {
            if day == .today && !isSelected {
                Circle().fill(accent).frame(width: 5, height: 5).offset(y: -4)
            }
        }
    }
}

// MARK: - Empty state

struct EmptyHabits: View {
    @Environment(HabitStore.self) private var store
    let create: () -> Void

    private let ideas: [Habit] = [
        Habit(name: "Boire de l'eau", icon: "drop.fill", color: .cyan, kind: .amount, goal: 8, unit: "verres", step: 1),
        Habit(name: "Lire", icon: "book.fill", color: .orange, kind: .amount, goal: 10, unit: "pages", step: 5),
        Habit(name: "Méditer", icon: "figure.mind.and.body", color: .violet),
        Habit(name: "Sport", icon: "dumbbell.fill", color: .red, schedule: .timesPerWeek(3)),
        Habit(name: "Marcher", icon: "figure.walk", color: .green),
        Habit(name: "Pas de réseaux sociaux", icon: "iphone.slash", color: .pink, kind: .quit),
        Habit(name: "Se coucher avant minuit", icon: "moon.stars.fill", color: .indigo),
    ]

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "flame.fill")
                .font(.system(size: 54))
                .foregroundStyle(.orange.gradient)
                .padding(.top, 30)
            Text("Ta première habitude")
                .font(.title2.bold())
            Text("Commence petit. Un appui par jour et la série grandit.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button(action: create) {
                Label("Créer une habitude", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)

            VStack(alignment: .leading, spacing: 8) {
                Text("Ou choisis une idée")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(ideas) { idea in
                    Button {
                        var h = idea
                        h.id = UUID()
                        h.start = .today
                        withAnimation { store.add(h) }
                    } label: {
                        HStack(spacing: 12) {
                            HabitIconView(icon: idea.icon, color: idea.color.color, size: 36)
                            VStack(alignment: .leading) {
                                Text(idea.name).foregroundStyle(.primary)
                                Text(idea.kind == .amount ? "\(Format.number(idea.goal)) \(idea.unit) par jour" : idea.schedule.label)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(idea.color.color)
                                .font(.title3)
                        }
                        .padding(10)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 10)
        }
    }
}
