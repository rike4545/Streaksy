import SwiftUI

enum GFActions {

    static func quickAct(store: GFStore, habit: GFHabit) {
        Task { await store.quickActHabitToday(habit.id) }
    }

    static func togglePinned(store: GFStore, habit: GFHabit) {
        Task { await store.setHabitPinned(habit.id, !habit.isPinned) }
    }

    static func toggleArchived(store: GFStore, habit: GFHabit) {
        Task { await store.setHabitArchived(habit.id, !habit.isArchived) }
    }

    static func togglePinned(store: GFStore, routine: GFRoutine) {
        Task { await store.setRoutinePinned(routine.id, !routine.isPinned) }
    }

    static func toggleArchived(store: GFStore, routine: GFRoutine) {
        Task { await store.setRoutineArchived(routine.id, !routine.isArchived) }
    }

    static func delete(store: GFStore, habit: GFHabit) {
        Task { await store.deleteHabit(habit.id) }
    }

    static func delete(store: GFStore, routine: GFRoutine) {
        Task { await store.deleteRoutine(routine.id) }
    }
}
