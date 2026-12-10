import SwiftUI

struct HabitEditorView: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    @State private var habit: Habit
    @State private var scheduleKind: ScheduleKind
    @State private var weekdays: Set<Int>
    @State private var perWeek: Int
    @State private var everyN: Int
    @State private var reminderTime: Date
    @State private var showIcons = false
    @State private var askDelete = false

    enum ScheduleKind: String, CaseIterable, Identifiable {
        case daily, weekdays, perWeek, everyN
        var id: String { rawValue }
        var label: String {
            switch self {
            case .daily: return "Tous les jours"
            case .weekdays: return "Certains jours"
            case .perWeek: return "X fois par semaine"
            case .everyN: return "Tous les N jours"
            }
        }
    }

    init(habit: Habit?) {
        let h = habit ?? Habit(name: "")
        isNew = habit == nil
        _habit = State(initialValue: h)

        var kind = ScheduleKind.daily
        var days: Set<Int> = [2, 3, 4, 5, 6]
        var times = 3
        var n = 2
        switch h.schedule {
        case .daily: kind = .daily
        case .weekdays(let s): kind = .weekdays; days = s
        case .timesPerWeek(let t): kind = .perWeek; times = t
        case .everyNDays(let e): kind = .everyN; n = e
        }
        _scheduleKind = State(initialValue: kind)
        _weekdays = State(initialValue: days)
        _perWeek = State(initialValue: times)
        _everyN = State(initialValue: n)

        let time = Day.calendar.date(from: DateComponents(hour: h.reminder.hour, minute: h.reminder.minute)) ?? Date()
        _reminderTime = State(initialValue: time)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Button {
                            showIcons = true
                        } label: {
                            HabitIconView(icon: habit.icon, color: habit.color.color, size: 52)
                        }
                        .buttonStyle(.plain)
                        TextField("Nom de l'habitude", text: $habit.name)
                            .font(.title3.weight(.semibold))
                            .submitLabel(.done)
                    }
                    .padding(.vertical, 4)

                    ColorRow(selection: $habit.color)
                }

                Section {
                    Picker("Type", selection: $habit.kind) {
                        ForEach(HabitKind.allCases) { kind in
                            Text(kind.label).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    Text(habit.kind.explanation)
                }

                if habit.kind == .amount {
                    Section("Objectif") {
                        HStack {
                            Text("Par jour")
                            Spacer()
                            TextField("8", value: $habit.goal, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                        HStack {
                            Text("Unité")
                            Spacer()
                            TextField("verres, pages, min…", text: $habit.unit)
                                .multilineTextAlignment(.trailing)
                        }
                        HStack {
                            Text("Un appui ajoute")
                            Spacer()
                            TextField("1", value: $habit.step, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }
                }

                Section("Fréquence") {
                    Picker("Fréquence", selection: $scheduleKind) {
                        ForEach(ScheduleKind.allCases) { k in
                            Text(k.label).tag(k)
                        }
                    }
                    switch scheduleKind {
                    case .daily:
                        EmptyView()
                    case .weekdays:
                        WeekdayPicker(selection: $weekdays, color: habit.color.color)
                    case .perWeek:
                        Stepper("\(perWeek) fois par semaine", value: $perWeek, in: 1...6)
                    case .everyN:
                        Stepper("Tous les \(everyN) jours", value: $everyN, in: 2...30)
                    }
                    DatePicker("Depuis le", selection: startBinding, in: ...Date(), displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "fr_FR"))
                }

                Section {
                    Toggle("Rappel", isOn: $habit.reminder.enabled.animation())
                    if habit.reminder.enabled {
                        DatePicker("Heure", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .environment(\.locale, Locale(identifier: "fr_FR"))
                    }
                } footer: {
                    if habit.reminder.enabled {
                        Text("La notification a un bouton « C'est fait » pour cocher sans ouvrir l'app.")
                    }
                }

                if !isNew {
                    Section {
                        Button(habit.archived ? "Désarchiver" : "Archiver") {
                            habit.archived.toggle()
                            save()
                        }
                        Button("Supprimer l'habitude", role: .destructive) {
                            askDelete = true
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Nouvelle habitude" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Créer" : "OK") { save() }
                        .bold()
                        .disabled(habit.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .sheet(isPresented: $showIcons) {
                IconPicker(selection: $habit.icon, color: habit.color.color)
                    .presentationDetents([.medium, .large])
            }
            .confirmationDialog("Supprimer « \(habit.name) » et tout son historique ?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    store.delete(habit.id)
                    dismiss()
                }
            }
            .onChange(of: habit.reminder.enabled) { _, on in
                if on { Task { _ = await Reminders.requestPermission() } }
            }
        }
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { habit.start.date },
            set: { habit.start = Day($0) }
        )
    }

    private func save() {
        var h = habit
        h.name = h.name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch scheduleKind {
        case .daily: h.schedule = .daily
        case .weekdays: h.schedule = weekdays.isEmpty ? .daily : .weekdays(weekdays)
        case .perWeek: h.schedule = .timesPerWeek(perWeek)
        case .everyN: h.schedule = .everyNDays(everyN)
        }
        if h.kind == .amount {
            h.goal = max(h.goal, 0.01)
            h.step = max(h.step, 0.01)
        } else {
            h.goal = 1
        }
        let c = Day.calendar.dateComponents([.hour, .minute], from: reminderTime)
        h.reminder.hour = c.hour ?? 20
        h.reminder.minute = c.minute ?? 0

        if isNew { store.add(h) } else { store.update(h) }
        dismiss()
    }
}

struct ColorRow: View {
    @Binding var selection: HabitColor

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(HabitColor.allCases) { c in
                    Circle()
                        .fill(c.color)
                        .frame(width: 32, height: 32)
                        .overlay {
                            if c == selection {
                                Image(systemName: "checkmark")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                        .onTapGesture { withAnimation(.snappy) { selection = c } }
                        .accessibilityLabel(c.rawValue)
                        .accessibilityAddTraits(c == selection ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.ordered) { wd in
                let on = selection.contains(wd.number)
                Text(wd.letter)
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(on ? color : color.opacity(0.12), in: Circle())
                    .foregroundStyle(on ? .white : color)
                    .onTapGesture {
                        if on { selection.remove(wd.number) } else { selection.insert(wd.number) }
                    }
                    .accessibilityLabel(wd.short)
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

struct IconPicker: View {
    @Binding var selection: String
    let color: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 6), spacing: 12) {
                    ForEach(HabitIcons.all, id: \.self) { icon in
                        Image(systemName: icon)
                            .font(.title3)
                            .frame(width: 48, height: 48)
                            .foregroundStyle(icon == selection ? .white : color)
                            .background(icon == selection ? color : color.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .onTapGesture {
                                selection = icon
                                dismiss()
                            }
                    }
                }
                .padding()
            }
            .navigationTitle("Icône")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
