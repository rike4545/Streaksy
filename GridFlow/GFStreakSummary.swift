//
//  GFStreakSummary.swift
//  GridFlow
//
//  Canonical streak/progress summary + engine (module-internal)
//  FIX: removes `public` access so it can take GFStore (internal) without compiler errors.
//

import Foundation

struct GFStreakSummary: Hashable, Sendable {
    let period: GFGoalPeriod
    let label: String

    /// Done days within the period (day: 0/1; week/month: count of completed days)
    let completedDays: Int

    /// Target done-days to meet the goal (day: 1; week/month: habit.goalTarget)
    let targetDays: Int

    /// Days remaining in the period INCLUDING today
    let daysRemainingIncludingToday: Int

    var isMet: Bool { completedDays >= targetDays }

    var fraction: Double {
        guard targetDays > 0 else { return 0 }
        return min(1, Double(completedDays) / Double(targetDays))
    }
}

enum GFStreakEngine {

    // MARK: - Summaries

    static func summarize(habit: GFHabit, store: GFStore, date: Date = Date(), calendar: Calendar = .current) -> [GFStreakSummary] {
        let d = calendar.startOfDay(for: date)
        return [
            summarizeDay(habit: habit, store: store, day: d, calendar: calendar),
            summarizeWeek(habit: habit, store: store, day: d, calendar: calendar),
            summarizeMonth(habit: habit, store: store, day: d, calendar: calendar)
        ]
    }

    static func summarizeGoalPeriod(habit: GFHabit, store: GFStore, date: Date = Date(), calendar: Calendar = .current) -> GFStreakSummary {
        let d = calendar.startOfDay(for: date)
        switch habit.goalPeriod {
        case .day:   return summarizeDay(habit: habit, store: store, day: d, calendar: calendar)
        case .week:  return summarizeWeek(habit: habit, store: store, day: d, calendar: calendar)
        case .month: return summarizeMonth(habit: habit, store: store, day: d, calendar: calendar)
        }
    }

    // MARK: - Streaks

    static func currentStreakDays(habit: GFHabit, store: GFStore, date: Date = Date(), calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: date)
        let completed = completedDaySet(habit: habit, store: store, calendar: calendar)

        var streak = 0
        var cursor = today
        while completed.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = calendar.startOfDay(for: prev)
        }
        return streak
    }

    static func bestStreakDays(habit: GFHabit, store: GFStore, calendar: Calendar = .current) -> Int {
        let days = Array(completedDaySet(habit: habit, store: store, calendar: calendar)).sorted()
        guard !days.isEmpty else { return 0 }

        var best = 1
        var cur = 1

        for i in 1..<days.count {
            let prev = days[i - 1]
            let now = days[i]
            let diff = calendar.dateComponents([.day], from: prev, to: now).day ?? 999

            if diff == 1 {
                cur += 1
                best = max(best, cur)
            } else {
                cur = 1
            }
        }
        return best
    }

    // MARK: - Internals

    private static func summarizeDay(habit: GFHabit, store: GFStore, day: Date, calendar: Calendar) -> GFStreakSummary {
        let done = store.isDayComplete(habit, on: day) ? 1 : 0
        let remaining = done == 1 ? 0 : 1
        return GFStreakSummary(
            period: .day,
            label: "Today",
            completedDays: done,
            targetDays: 1,
            daysRemainingIncludingToday: remaining
        )
    }

    private static func summarizeWeek(habit: GFHabit, store: GFStore, day: Date, calendar: Calendar) -> GFStreakSummary {
        let interval = calendar.dateInterval(of: .weekOfYear, for: day)
            ?? DateInterval(start: day, duration: 7 * 86_400)

        let target = max(1, habit.goalPeriod == .week ? habit.goalTarget : 1)
        let doneDays = countCompletedDays(habit: habit, store: store, in: interval, calendar: calendar)
        let remaining = daysRemainingIncludingToday(in: interval, from: day, calendar: calendar)

        return GFStreakSummary(
            period: .week,
            label: "This week",
            completedDays: doneDays,
            targetDays: target,
            daysRemainingIncludingToday: remaining
        )
    }

    private static func summarizeMonth(habit: GFHabit, store: GFStore, day: Date, calendar: Calendar) -> GFStreakSummary {
        let interval = calendar.dateInterval(of: .month, for: day)
            ?? DateInterval(start: day, duration: 30 * 86_400)

        let target = max(1, habit.goalPeriod == .month ? habit.goalTarget : 1)
        let doneDays = countCompletedDays(habit: habit, store: store, in: interval, calendar: calendar)
        let remaining = daysRemainingIncludingToday(in: interval, from: day, calendar: calendar)

        return GFStreakSummary(
            period: .month,
            label: "This month",
            completedDays: doneDays,
            targetDays: target,
            daysRemainingIncludingToday: remaining
        )
    }

    private static func completedDaySet(habit: GFHabit, store: GFStore, calendar: Calendar) -> Set<Date> {
        let uniqueDays = Set(habit.logs.map { calendar.startOfDay(for: $0.day) })
        var completed: Set<Date> = []
        completed.reserveCapacity(uniqueDays.count)

        for d in uniqueDays {
            if store.isDayComplete(habit, on: d) {
                completed.insert(d)
            }
        }
        return completed
    }

    private static func countCompletedDays(habit: GFHabit, store: GFStore, in interval: DateInterval, calendar: Calendar) -> Int {
        let uniqueDays = Set(habit.logs.map { calendar.startOfDay(for: $0.day) })
        var count = 0

        for d in uniqueDays {
            let inside = interval.contains(d) || interval.contains(d.addingTimeInterval(12 * 3600))
            guard inside else { continue }
            if store.isDayComplete(habit, on: d) { count += 1 }
        }
        return count
    }

    private static func daysRemainingIncludingToday(in interval: DateInterval, from day: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: interval.start)
        let endInclusive = calendar.startOfDay(for: interval.end.addingTimeInterval(-1))
        let today = calendar.startOfDay(for: day)

        let clampedToday: Date
        if today < start { clampedToday = start }
        else if today > endInclusive { clampedToday = endInclusive }
        else { clampedToday = today }

        let diff = calendar.dateComponents([.day], from: clampedToday, to: endInclusive).day ?? 0
        return max(0, diff + 1)
    }
}
