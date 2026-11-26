import Foundation

import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

@MainActor
@Observable
final class GFStore {

    // MARK: - Published State

    private(set) var habits: [GFHabit] = []
    private(set) var routines: [GFRoutine] = []
    private(set) var events: [GFEvent] = []

    // MARK: - Internals

    private let cal = Calendar.current

    // MARK: - Init

    init() {
        Task { await load() }
    }

    // MARK: - Persistence

    func load() async {
        do {
            let state = try GFFileStore.shared.loadStore()
            habits = state.habits
            routines = state.routines
            events = state.events
            await publishSnapshotAndRefresh()
        } catch {
            // The save file exists but could not be read. Never overwrite it
            // without first keeping a copy; if the copy fails, leave the file
            // on disk alone and only show seeded data for this session.
            let seeded = GFStoreState.seeded()
            habits = seeded.habits
            routines = seeded.routines
            events = seeded.events

            do {
                try GFFileStore.shared.preserveUnreadableStore()
                await persist()
            } catch {
                print("Could not back up unreadable store, skipping save: \(error)")
            }
        }
    }

    func persist() async {
        do {
            try GFFileStore.shared.saveStore(
                GFStoreState(habits: habits, routines: routines, events: events)
            )
            await publishSnapshotAndRefresh()
        } catch {
            print("Persist error: \(error)")
        }
    }

    func resetToSeeded() async {
        let seeded = GFStoreState.seeded()
        habits = seeded.habits
        routines = seeded.routines
        events = seeded.events
        await persist()
    }

    func mergeImportedData(
        habits importedHabits: [GFHabit],
        routines importedRoutines: [GFRoutine],
        events importedEvents: [GFEvent]
    ) async -> (habits: Int, routines: Int, events: Int) {
        for habit in importedHabits {
            if let idx = habits.firstIndex(where: { $0.id == habit.id }) {
                habits[idx] = habit
            } else {
                habits.insert(habit, at: 0)
            }
        }

        for routine in importedRoutines {
            if let idx = routines.firstIndex(where: { $0.id == routine.id }) {
                routines[idx] = routine
            } else {
                routines.insert(routine, at: 0)
            }
        }

        for event in importedEvents {
            if let idx = events.firstIndex(where: { $0.id == event.id }) {
                events[idx] = event
            } else {
                events.insert(event, at: 0)
            }
        }

        await persist()
        return (
            habits: importedHabits.count,
            routines: importedRoutines.count,
            events: importedEvents.count
        )
    }

    func clearAllData() async {
        habits.removeAll(keepingCapacity: false)
        routines.removeAll(keepingCapacity: false)
        events.removeAll(keepingCapacity: false)
        await persist()
    }

    // MARK: - Lookup

    func habit(_ id: UUID) -> GFHabit? { habits.first { $0.id == id } }
    func routine(_ id: UUID) -> GFRoutine? { routines.first { $0.id == id } }
    func event(_ id: UUID) -> GFEvent? { events.first { $0.id == id } }

    // MARK: - Habits

    func upsertHabit(_ habit: GFHabit) async {
        if let idx = habits.firstIndex(where: { $0.id == habit.id }) {
            habits[idx] = habit
        } else {
            habits.insert(habit, at: 0)
        }
        await persist()
    }

    func deleteHabit(_ id: UUID) async {
        habits.removeAll { $0.id == id }
        await persist()
    }

    func setHabitPinned(_ id: UUID, _ pinned: Bool) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isPinned = pinned
        await persist()
    }

    func setHabitArchived(_ id: UUID, _ archived: Bool) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isArchived = archived
        await persist()
    }

    func dayValue(for habit: GFHabit, on day: Date) -> Double {
        let d = cal.startOfDaySafe(day)
        return habit.logs
            .filter { cal.isDate($0.day, inSameDayAs: d) }
            .reduce(0) { $0 + $1.value }
    }

    func isDayComplete(_ habit: GFHabit, on day: Date) -> Bool {
        dayValue(for: habit, on: day) >= habit.metricTarget
    }

    func toggleCheckHabit(_ id: UUID, day: Date = Date()) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let d = cal.startOfDaySafe(day)

        let has = habits[idx].logs.contains { cal.isDate($0.day, inSameDayAs: d) }
        if has {
            habits[idx].logs.removeAll { cal.isDate($0.day, inSameDayAs: d) }
        } else {
            habits[idx].logs.append(GFHabitLog(day: d, value: 1))
        }
        await persist()
    }

    func addHabitValue(_ id: UUID, day: Date = Date(), value: Double, note: String? = nil) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let d = cal.startOfDaySafe(day)

        habits[idx].logs.append(GFHabitLog(day: d, value: value, note: note))
        await persist()
    }

    func quickActHabitToday(_ id: UUID) async {
        guard let h = habits.first(where: { $0.id == id }) else { return }
        switch h.kind {
        case .check:
            await toggleCheckHabit(id, day: Date())
        case .count, .timer:
            await addHabitValue(id, day: Date(), value: h.quickAdd, note: nil)
        }
    }

    // MARK: - Routines

    func upsertRoutine(_ routine: GFRoutine) async {
        if let idx = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[idx] = routine
        } else {
            routines.insert(routine, at: 0)
        }
        await persist()
    }

    func deleteRoutine(_ id: UUID) async {
        routines.removeAll { $0.id == id }
        await persist()
    }

    func setRoutinePinned(_ id: UUID, _ pinned: Bool) async {
        guard let idx = routines.firstIndex(where: { $0.id == id }) else { return }
        routines[idx].isPinned = pinned
        await persist()
    }

    func setRoutineArchived(_ id: UUID, _ archived: Bool) async {
        guard let idx = routines.firstIndex(where: { $0.id == id }) else { return }
        routines[idx].isArchived = archived
        await persist()
    }

    func toggleStep(_ stepID: UUID, day: Date = Date()) async {
        let d = cal.startOfDaySafe(day)

        for ridx in routines.indices {
            for sidx in routines[ridx].steps.indices {
                if routines[ridx].steps[sidx].id == stepID {
                    let has = routines[ridx].steps[sidx].logs.contains { cal.isDate($0.day, inSameDayAs: d) }
                    if has {
                        routines[ridx].steps[sidx].logs.removeAll { cal.isDate($0.day, inSameDayAs: d) }
                    } else {
                        routines[ridx].steps[sidx].logs.append(GFRoutineStepLog(day: d))
                    }
                    await persist()
                    return
                }
            }
        }
    }

    func isRoutineComplete(_ routine: GFRoutine, day: Date = Date()) -> Bool {
        let d = cal.startOfDaySafe(day)
        let doneCount = routine.steps.filter { stepDone($0, day: d) }.count

        switch routine.rule {
        case .atLeast(let n):
            return doneCount >= max(1, n)
        case .allRequired:
            let required = routine.steps.filter { !$0.isOptional }
            guard !required.isEmpty else { return false }
            return required.allSatisfy { stepDone($0, day: d) }
        }
    }

    func completeRoutineRequiredSteps(_ routineID: UUID, day: Date = Date()) async {
        guard let ridx = routines.firstIndex(where: { $0.id == routineID }) else { return }
        let d = cal.startOfDaySafe(day)

        for sidx in routines[ridx].steps.indices {
            if routines[ridx].steps[sidx].isOptional { continue }
            let has = routines[ridx].steps[sidx].logs.contains { cal.isDate($0.day, inSameDayAs: d) }
            if !has {
                routines[ridx].steps[sidx].logs.append(GFRoutineStepLog(day: d))
            }
        }
        await persist()
    }

    private func stepDone(_ step: GFRoutineStep, day: Date) -> Bool {
        step.logs.contains { cal.isDate($0.day, inSameDayAs: day) }
    }

    // MARK: - Events

    func upsertEvent(_ event: GFEvent) async {
        if let idx = events.firstIndex(where: { $0.id == event.id }) {
            events[idx] = event
        } else {
            events.insert(event, at: 0)
        }
        await persist()
    }

    func deleteEvent(_ id: UUID) async {
        events.removeAll { $0.id == id }
        await persist()
    }

    func setEventPinned(_ id: UUID, _ pinned: Bool) async {
        guard let idx = events.firstIndex(where: { $0.id == id }) else { return }
        events[idx].isPinned = pinned
        await persist()
    }

    func setEventArchived(_ id: UUID, _ archived: Bool) async {
        guard let idx = events.firstIndex(where: { $0.id == id }) else { return }
        events[idx].isArchived = archived
        await persist()
    }

    func logEvent(_ id: UUID, at date: Date = Date(), note: String? = nil) async {
        guard let idx = events.firstIndex(where: { $0.id == id }) else { return }
        let normalizedNote: String?
        if let note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            normalizedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            normalizedNote = nil
        }
        events[idx].logs.append(GFEventLog(loggedAt: date, note: normalizedNote))
        await persist()
    }

    func deleteEventLog(_ eventID: UUID, logID: UUID) async {
        guard let eidx = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[eidx].logs.removeAll { $0.id == logID }
        await persist()
    }

    func lastEventLogDate(_ event: GFEvent) -> Date? {
        event.logs.map(\.loggedAt).max()
    }

    func hasEventLogToday(_ event: GFEvent, today: Date = Date()) -> Bool {
        let target = cal.startOfDaySafe(today)
        return event.logs.contains { cal.isDate($0.loggedAt, inSameDayAs: target) }
    }

    func daysSinceLastEvent(_ event: GFEvent, today: Date = Date()) -> Int? {
        guard let last = lastEventLogDate(event) else { return nil }
        let dayDiff = cal.dateComponents(
            [.day],
            from: cal.startOfDaySafe(last),
            to: cal.startOfDaySafe(today)
        ).day ?? 0
        return max(0, dayDiff)
    }

    func averageEventIntervalDays(_ event: GFEvent) -> Double? {
        let sorted = event.logs.map(\.loggedAt).sorted()
        guard sorted.count >= 2 else { return nil }

        var total: Double = 0
        var intervals = 0
        for i in 1..<sorted.count {
            let seconds = sorted[i].timeIntervalSince(sorted[i - 1])
            guard seconds > 0 else { continue }
            total += seconds / 86_400
            intervals += 1
        }

        guard intervals > 0 else { return nil }
        return total / Double(intervals)
    }

    // MARK: - Snapshot (widgets later)

    private func weekInterval(for date: Date) -> DateInterval {
        if let di = cal.dateInterval(of: .weekOfYear, for: date) { return di }
        let start = cal.startOfDaySafe(date)
        return DateInterval(start: start, duration: 7 * 86_400)
    }

    private func monthInterval(for date: Date) -> DateInterval {
        if let di = cal.dateInterval(of: .month, for: date) { return di }
        let comps = cal.dateComponents([.year, .month], from: date)
        let start = cal.date(from: comps) ?? cal.startOfDaySafe(date)
        let end = cal.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 86_400)
        return DateInterval(start: start, end: end)
    }

    private func completedDaysCount(_ habit: GFHabit, in interval: DateInterval) -> Int {
        let uniqueDays = Set(habit.logs.map { cal.startOfDaySafe($0.day) })
        var count = 0
        for d in uniqueDays {
            let inside = interval.contains(d) || interval.contains(d.addingTimeInterval(12 * 3600))
            guard inside else { continue }
            if isDayComplete(habit, on: d) { count += 1 }
        }
        return count
    }

    private func habitStatusLine(_ habit: GFHabit, today: Date) -> String {
        switch habit.goalPeriod {
        case .day:
            return isDayComplete(habit, on: today) ? "Done today" : "Not yet today"

        case .week:
            let goal = max(1, habit.goalTarget)
            let interval = weekInterval(for: today)
            let done = completedDaysCount(habit, in: interval)
            return done >= goal ? "Week met (\(done)/\(goal))" : "This week: \(done)/\(goal)"

        case .month:
            let goal = max(1, habit.goalTarget)
            let interval = monthInterval(for: today)
            let done = completedDaysCount(habit, in: interval)
            return done >= goal ? "Month met (\(done)/\(goal))" : "This month: \(done)/\(goal)"
        }
    }

    private func eventStatusLine(_ event: GFEvent, today: Date) -> String {
        guard let days = daysSinceLastEvent(event, today: today) else {
            return "No logs yet"
        }
        if days == 0 { return "Logged today" }
        if days == 1 { return "1 day since last" }
        return "\(days) days since last"
    }

    private func buildSnapshot() -> GFWidgetSnapshot {
        let today = cal.startOfDaySafe(Date())

        let pinnedHabits = habits
            .filter { !$0.isArchived && $0.isPinned }
            .sorted { $0.createdAt > $1.createdAt }

        let pinnedRoutines = routines
            .filter { !$0.isArchived && $0.isPinned }
            .sorted { $0.createdAt > $1.createdAt }

        let pinnedEvents = events
            .filter { !$0.isArchived && $0.isPinned }
            .sorted { $0.createdAt > $1.createdAt }

        var items: [GFFocusItem] = []

        for h in pinnedHabits {
            items.append(
                GFFocusItem(
                    id: h.id,
                    type: .habit,
                    title: h.name,
                    emoji: h.emoji,
                    colorHex: h.colorHex,
                    subtitle: habitStatusLine(h, today: today),
                    isCompleteToday: isDayComplete(h, on: today)
                )
            )
        }

        for r in pinnedRoutines {
            items.append(
                GFFocusItem(
                    id: r.id,
                    type: .routine,
                    title: r.name,
                    emoji: r.emoji,
                    colorHex: r.colorHex,
                    subtitle: isRoutineComplete(r, day: today) ? "Done today" : r.rule.title,
                    isCompleteToday: isRoutineComplete(r, day: today)
                )
            )
        }

        for e in pinnedEvents {
            items.append(
                GFFocusItem(
                    id: e.id,
                    type: .event,
                    title: e.name,
                    emoji: e.emoji,
                    colorHex: e.colorHex,
                    subtitle: eventStatusLine(e, today: today),
                    isCompleteToday: hasEventLogToday(e, today: today)
                )
            )
        }

        return GFWidgetSnapshot(generatedAt: Date(), focus: Array(items.prefix(3)))
    }

    private func publishSnapshotAndRefresh() async {
        let snapshot = buildSnapshot()
        do {
            try GFFileStore.shared.saveSnapshot(snapshot)
        } catch {
            print("Snapshot save error: \(error)")
        }

        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
