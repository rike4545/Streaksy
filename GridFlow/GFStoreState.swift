import Foundation

struct GFStoreState: Codable, Hashable, Sendable {
    var habits: [GFHabit]
    var routines: [GFRoutine]
    var events: [GFEvent]

    private enum CodingKeys: String, CodingKey {
        case habits
        case routines
        case events
    }

    init(habits: [GFHabit], routines: [GFRoutine], events: [GFEvent] = []) {
        self.habits = habits
        self.routines = routines
        self.events = events
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        habits = try container.decode([GFHabit].self, forKey: .habits)
        routines = try container.decode([GFRoutine].self, forKey: .routines)
        events = try container.decodeIfPresent([GFEvent].self, forKey: .events) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(habits, forKey: .habits)
        try container.encode(routines, forKey: .routines)
        try container.encode(events, forKey: .events)
    }

    static func seeded() -> GFStoreState {
        let calendar = Calendar.current
        let today = calendar.startOfDaySafe(Date())

        let habit1 = GFHabit(
            name: "Water",
            emoji: "💧",
            colorHex: "#2563EB",
            kind: .check,
            goalPeriod: .day,
            goalTarget: 1,
            metricTarget: 1,
            quickAdd: 1,
            isPinned: true,
            logs: []
        )

        let habit2 = GFHabit(
            name: "Walk",
            emoji: "🚶",
            colorHex: "#16A34A",
            kind: .timer,
            goalPeriod: .week,
            goalTarget: 5,
            metricTarget: 20 * 60,
            quickAdd: 5 * 60,
            isPinned: true,
            logs: [
                GFHabitLog(day: today, value: 10 * 60)
            ]
        )

        let routine = GFRoutine(
            name: "Morning",
            emoji: "🌅",
            colorHex: "#F59E0B",
            rule: .allRequired,
            isPinned: true,
            steps: [
                GFRoutineStep(title: "Make bed", order: 0, isOptional: false),
                GFRoutineStep(title: "Stretch", order: 1, isOptional: false),
                GFRoutineStep(title: "Journal", order: 2, isOptional: true)
            ]
        )

        let event = GFEvent(
            name: "Deep Clean",
            emoji: "🧼",
            colorHex: "#06B6D4",
            isPinned: true,
            logs: [
                GFEventLog(loggedAt: calendar.date(byAdding: .day, value: -13, to: today) ?? today),
                GFEventLog(loggedAt: calendar.date(byAdding: .day, value: -6, to: today) ?? today)
            ]
        )

        return GFStoreState(habits: [habit1, habit2], routines: [routine], events: [event])
    }
}
