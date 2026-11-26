//
//  GFPeriodProgress.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


//
//  GFPeriodProgress.swift
//  GridFlow
//
//  Period progress helper (local-first)
//  - NO redeclarations of GFStreakSummary / GFStreakEngine
//  - NO Calendar extension dependencies
//  - Computes “done days” vs “target days” for Day / Week / Month
//

import Foundation

struct GFPeriodProgress: Hashable, Sendable {
    let period: GFGoalPeriod
    let label: String
    let completed: Int
    let target: Int
    let daysRemainingIncludingToday: Int

    var fraction: Double {
        guard target > 0 else { return 0 }
        return min(1, Double(completed) / Double(target))
    }

    // MARK: - Habit

    static func forHabit(_ habit: GFHabit, store: GFStore, date: Date = Date(), calendar: Calendar = .current) -> GFPeriodProgress {
        let day = calendar.startOfDay(for: date)

        switch habit.goalPeriod {
        case .day:
            let done = store.isDayComplete(habit, on: day) ? 1 : 0
            return GFPeriodProgress(
                period: .day,
                label: "Today",
                completed: done,
                target: 1,
                daysRemainingIncludingToday: (done == 1 ? 0 : 1)
            )

        case .week:
            let interval = calendar.dateInterval(of: .weekOfYear, for: day)
                ?? DateInterval(start: day, duration: 7 * 86_400)

            let targetDays = max(1, habit.goalTarget)
            let doneDays = countCompleteDays(
                in: interval,
                calendar: calendar,
                isComplete: { d in store.isDayComplete(habit, on: d) }
            )

            return GFPeriodProgress(
                period: .week,
                label: "This week",
                completed: doneDays,
                target: targetDays,
                daysRemainingIncludingToday: daysRemainingIncludingToday(in: interval, from: day, calendar: calendar)
            )

        case .month:
            let interval = calendar.dateInterval(of: .month, for: day)
                ?? DateInterval(start: day, duration: 30 * 86_400)

            let targetDays = max(1, habit.goalTarget)
            let doneDays = countCompleteDays(
                in: interval,
                calendar: calendar,
                isComplete: { d in store.isDayComplete(habit, on: d) }
            )

            return GFPeriodProgress(
                period: .month,
                label: "This month",
                completed: doneDays,
                target: targetDays,
                daysRemainingIncludingToday: daysRemainingIncludingToday(in: interval, from: day, calendar: calendar)
            )
        }
    }

    // MARK: - Routine (simple: daily completion)

    static func forRoutine(_ routine: GFRoutine, store: GFStore, date: Date = Date(), calendar: Calendar = .current) -> GFPeriodProgress {
        let day = calendar.startOfDay(for: date)
        let done = store.isRoutineComplete(routine, day: day) ? 1 : 0
        return GFPeriodProgress(
            period: .day,
            label: "Today",
            completed: done,
            target: 1,
            daysRemainingIncludingToday: (done == 1 ? 0 : 1)
        )
    }

    // MARK: - Internals

    private static func countCompleteDays(
        in interval: DateInterval,
        calendar: Calendar,
        isComplete: (Date) -> Bool
    ) -> Int {
        // iterate days from interval.start to endInclusive; count unique completed days
        let start = calendar.startOfDay(for: interval.start)
        let endInclusive = calendar.startOfDay(for: interval.end.addingTimeInterval(-1))

        var count = 0
        var cursor = start
        while cursor <= endInclusive {
            if isComplete(cursor) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = calendar.startOfDay(for: next)
        }
        return count
    }

    private static func daysRemainingIncludingToday(in interval: DateInterval, from date: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: interval.start)
        let endInclusive = calendar.startOfDay(for: interval.end.addingTimeInterval(-1))
        let today = calendar.startOfDay(for: date)

        let clamped: Date
        if today < start { clamped = start }
        else if today > endInclusive { clamped = endInclusive }
        else { clamped = today }

        let diff = calendar.dateComponents([.day], from: clamped, to: endInclusive).day ?? 0
        return max(0, diff + 1)
    }
}
