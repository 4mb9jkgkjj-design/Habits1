import SwiftUI

/// Type an exact quantity for an `.amount` habit.
struct AmountSheet: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let habitID: UUID
    let day: Day
    @State private var value: Double = 0
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            if let habit = store.habit(habitID) {
                VStack(spacing: 20) {
                    HStack(spacing: 14) {
                        stepButton("minus", habit: habit, sign: -1)
                        TextField("0", value: $value, format: .number)
                            .keyboardType(.decimalPad)
                            .focused($focused)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .frame(maxWidth: 160)
                        stepButton("plus", habit: habit, sign: 1)
                    }
                    Text("Objectif : \(Format.number(habit.goal)) \(habit.unit)")
                        .foregroundStyle(.secondary)

                    Button {
                        value = habit.goal
                    } label: {
                        Label("Objectif atteint", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(habit.color.color)

                    Spacer()
                }
                .padding(.top, 20)
                .navigationTitle(habit.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annuler") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer") {
                            store.setValue(habitID, on: day, value)
                            dismiss()
                        }
                        .bold()
                    }
                }
                .onAppear { value = habit.value(on: day) }
            }
        }
    }

    private func stepButton(_ icon: String, habit: Habit, sign: Double) -> some View {
        Button {
            value = max(0, value + sign * max(habit.step, 0.0001))
        } label: {
            Image(systemName: icon)
                .font(.title2.bold())
                .frame(width: 54, height: 54)
                .background(habit.color.color.opacity(0.15), in: Circle())
                .foregroundStyle(habit.color.color)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Write a few words about how the day went.
struct NoteSheet: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let habitID: UUID
    let day: Day
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .focused($focused)
                .padding(.horizontal)
                .scrollContentBackground(.hidden)
                .navigationTitle(day.date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR"))))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annuler") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer") {
                            store.setNote(habitID, on: day, text)
                            dismiss()
                        }
                        .bold()
                    }
                }
                .onAppear {
                    text = store.habit(habitID)?.note(on: day) ?? ""
                    focused = true
                }
        }
    }
}
