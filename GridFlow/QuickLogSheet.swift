import SwiftUI

struct QuickLogSheet: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let habitID: UUID
    private let day: Date

    @State private var addCount: Double = 1
    @State private var addMinutes: Double = 5
    @State private var note: String = ""

    init(habitID: UUID, day: Date = Date()) {
        self.habitID = habitID
        self.day = day
    }

    init(habit: GFHabit, day: Date = Date()) {
        self.habitID = habit.id
        self.day = day
    }

    var body: some View {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: day)

        NavigationStack {
            Group {
                if let habit = store.habit(habitID) {
                    Form {
                        header(habit: habit, day: startOfDay)

                        switch habit.kind {
                        case .check:
                            checkSection(habit: habit, day: startOfDay)
                        case .count:
                            countSection(habit: habit, day: startOfDay)
                        case .timer:
                            timerSection(habit: habit, day: startOfDay)
                        }

                        Section("Note (optional)") {
                            TextField("Add a note", text: $note, axis: .vertical)
                                .lineLimit(3, reservesSpace: true)
                        }
                    }
                    .onAppear { seedDefaults(from: habit) }
                } else {
                    ContentUnavailableView("Habit not found", systemImage: "exclamationmark.triangle")
                        .padding()
                }
            }
            .navigationTitle("Quick Log")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) {
                        Task { await commit(day: startOfDay) }
                    }
                    .disabled(!canConfirm)
                }
            }
        }
    }

    @ViewBuilder
    private func header(habit: GFHabit, day: Date) -> some View {
        Section {
            HStack(spacing: 10) {
                Text(habit.emoji).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name).font(.headline)
                    Text(dayLabel(day))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func checkSection(habit: GFHabit, day: Date) -> some View {
        let done = store.isDayComplete(habit, on: day)

        Section("Today") {
            Button {
                Task {
                    await store.toggleCheckHabit(habit.id, day: day)
                    dismiss()
                }
            } label: {
                HStack {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .symbolRenderingMode(.hierarchical)
                    Text(done ? "Checked in (tap to undo)" : "Check in")
                    Spacer()
                }
            }
        }
    }

    @ViewBuilder
    private func countSection(habit: GFHabit, day: Date) -> some View {
        let current = store.dayValue(for: habit, on: day)
        let target = max(1, habit.metricTarget)

        Section("Add") {
            Stepper(value: $addCount, in: 1...100_000, step: 1) {
                Text("Add: \(Int(addCount))")
            }

            Text("Today: \(Int(current))/\(Int(target))")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                addCount = max(1, habit.quickAdd)
            } label: {
                Text("Use quick add (\(Int(max(1, habit.quickAdd))))")
            }
        }
    }

    @ViewBuilder
    private func timerSection(habit: GFHabit, day: Date) -> some View {
        let currentSeconds = store.dayValue(for: habit, on: day)
        let targetSeconds = max(60, habit.metricTarget)

        Section("Add") {
            Stepper(value: $addMinutes, in: 1...600, step: 1) {
                Text("Add: \(Int(addMinutes)) min")
            }

            Text("Today: \(minutesString(fromSeconds: currentSeconds))/\(minutesString(fromSeconds: targetSeconds))")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                addMinutes = max(1, habit.quickAdd / 60)
            } label: {
                Text("Use quick add (\(Int(max(1, habit.quickAdd / 60))) min)")
            }
        }
    }

    private var canConfirm: Bool {
        guard let habit = store.habit(habitID) else { return false }

        switch habit.kind {
        case .check:
            return true
        case .count:
            return addCount >= 1
        case .timer:
            return addMinutes >= 1
        }
    }

    private var confirmTitle: String {
        guard let habit = store.habit(habitID) else { return "Add" }
        return habit.kind == .check ? "Done" : "Add"
    }

    private func commit(day: Date) async {
        guard let habit = store.habit(habitID) else { return }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteOrNil = trimmedNote.isEmpty ? nil : trimmedNote

        switch habit.kind {
        case .check:
            await store.toggleCheckHabit(habit.id, day: day)
        case .count:
            await store.addHabitValue(habit.id, day: day, value: max(1, addCount), note: noteOrNil)
        case .timer:
            await store.addHabitValue(habit.id, day: day, value: max(60, addMinutes * 60), note: noteOrNil)
        }

        dismiss()
    }

    private func seedDefaults(from habit: GFHabit) {
        switch habit.kind {
        case .check:
            break
        case .count:
            addCount = max(1, habit.quickAdd)
        case .timer:
            addMinutes = max(1, habit.quickAdd / 60)
        }
    }

    private func minutesString(fromSeconds seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded(.down))
        return "\(minutes) min"
    }

    private func dayLabel(_ day: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: day)
    }
}
