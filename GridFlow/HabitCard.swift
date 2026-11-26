//
//  HabitCard.swift
//  GridFlow
//
//  Canonical “card” UI for habits + routines (local-first)
//  IMPORTANT:
//  - This file intentionally defines **GFHabitCard** and **GFRoutineCard**
//    (NOT HabitCard / RoutineCard) to avoid redeclaration collisions in your project.
//  - Update call sites:
//      HabitCard(habit:)   -> GFHabitCard(habit:)
//      RoutineCard(routine:) -> GFRoutineCard(routine:)
//

import SwiftUI

// MARK: - Habit Card

struct GFHabitCard: View {
    @EnvironmentObject private var store: GFStore
    @Environment(\.colorScheme) private var scheme

    let habit: GFHabit

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        let doneToday = store.isDayComplete(habit, on: today)
        let valueToday = store.dayValue(for: habit, on: today)
        let tint = Color(hex: habit.colorHex)

        VStack(alignment: .leading, spacing: 10) {

            headerRow(doneToday: doneToday, valueToday: valueToday, tint: tint)

            progressRow(doneToday: doneToday, valueToday: valueToday, tint: tint)

            GFInlineRecentDots(
                color: tint,
                isComplete: { day in store.isDayComplete(habit, on: day) }
            )
        }
        .gfCard()
        .contextMenu {
            Button(habit.isPinned ? "Unpin" : "Pin") {
                Task { await store.setHabitPinned(habit.id, !habit.isPinned) }
            }
            Button(habit.isArchived ? "Unarchive" : "Archive") {
                Task { await store.setHabitArchived(habit.id, !habit.isArchived) }
            }
            Divider()
            Button("Delete", role: .destructive) {
                Task { await store.deleteHabit(habit.id) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(habit.name). \(statusLine(doneToday: doneToday, valueToday: valueToday))")
    }

    @ViewBuilder
    private func headerRow(doneToday: Bool, valueToday: Double, tint: Color) -> some View {
        HStack(spacing: 10) {
            Text(habit.emoji)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.headline)
                    .lineLimit(1)

                Text(statusLine(doneToday: doneToday, valueToday: valueToday))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                Task { await store.quickActHabitToday(habit.id) }
            } label: {
                Image(systemName: quickIcon(doneToday: doneToday))
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(tint.opacity(scheme == .dark ? 0.18 : 0.12))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(quickLabel(doneToday: doneToday))
        }
    }

    @ViewBuilder
    private func progressRow(doneToday: Bool, valueToday: Double, tint: Color) -> some View {
        switch habit.kind {
        case .check:
            HStack(spacing: 8) {
                Image(systemName: doneToday ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(doneToday ? tint : .secondary.opacity(0.7))
                Text(doneToday ? "Checked in today" : "Tap + to check in")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }

        case .count:
            let target = max(1, habit.metricTarget)
            let clamped = min(target, max(0, valueToday))
            let pct = target <= 0 ? 0 : Double(clamped) / Double(target)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(Int(valueToday)) / \(Int(target))")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(pct * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                GFProgressBar(progress: pct, tint: tint)
            }

        case .timer:
            let targetSec = max(60, habit.metricTarget)
            let clamped = min(targetSec, max(0, valueToday))
            let pct = Double(clamped) / Double(targetSec)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(formatMinutes(valueToday)) / \(formatMinutes(targetSec))")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(pct * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                GFProgressBar(progress: pct, tint: tint)
            }
        }
    }

    private func statusLine(doneToday: Bool, valueToday: Double) -> String {
        switch habit.kind {
        case .check:
            return doneToday ? "Done today" : "Not yet today"
        case .count:
            return "Today: \(Int(valueToday)) • Goal: \(Int(habit.metricTarget))"
        case .timer:
            return "Today: \(formatMinutes(valueToday)) • Goal: \(formatMinutes(habit.metricTarget))"
        }
    }

    private func quickIcon(doneToday: Bool) -> String {
        switch habit.kind {
        case .check:
            return doneToday ? "checkmark.circle.fill" : "plus.circle.fill"
        case .count, .timer:
            return "plus.circle.fill"
        }
    }

    private func quickLabel(doneToday: Bool) -> String {
        switch habit.kind {
        case .check: return doneToday ? "Undo today" : "Check in"
        case .count: return "Add count"
        case .timer: return "Add minutes"
        }
    }

    private func formatMinutes(_ seconds: Double) -> String {
        let mins = Int((seconds / 60).rounded())
        return "\(mins) min"
    }
}

// MARK: - Routine Card

struct GFRoutineCard: View {
    @EnvironmentObject private var store: GFStore
    @Environment(\.colorScheme) private var scheme

    let routine: GFRoutine

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        let doneToday = store.isRoutineComplete(routine, day: today)
        let reqTotal = max(1, routine.steps.filter { !$0.isOptional }.count)
        let reqDone = requiredDoneCount(on: today, calendar: cal)
        let tint = Color(hex: routine.colorHex)

        VStack(alignment: .leading, spacing: 10) {

            HStack(spacing: 10) {
                Text(routine.emoji)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(routine.name)
                        .font(.headline)
                        .lineLimit(1)

                    Text(doneToday ? "Done today" : routineRuleTitle(routine.rule))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    Task { await store.completeRoutineRequiredSteps(routine.id) }
                } label: {
                    Image(systemName: doneToday ? "checkmark.circle.fill" : "checklist.checked")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(tint)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(tint.opacity(scheme == .dark ? 0.18 : 0.12))
                        )
                }
                .buttonStyle(.plain)
                .disabled(doneToday)
                .accessibilityLabel(doneToday ? "Completed" : "Complete required steps")
            }

            HStack {
                Text("Required: \(min(reqDone, reqTotal))/\(reqTotal)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(doneToday ? "✅" : " ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            GFInlineRecentDots(
                color: tint,
                isComplete: { day in store.isRoutineComplete(routine, day: day) }
            )
        }
        .gfCard()
        .contextMenu {
            Button(routine.isPinned ? "Unpin" : "Pin") {
                Task { await store.setRoutinePinned(routine.id, !routine.isPinned) }
            }
            Button(routine.isArchived ? "Unarchive" : "Archive") {
                Task { await store.setRoutineArchived(routine.id, !routine.isArchived) }
            }
            Divider()
            Button("Delete", role: .destructive) {
                Task { await store.deleteRoutine(routine.id) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(routine.name). Required \(reqDone) of \(reqTotal). \(doneToday ? "Done today" : "Not done today")")
    }

    private func requiredDoneCount(on day: Date, calendar: Calendar) -> Int {
        let required = routine.steps.filter { !$0.isOptional }
        return required.reduce(0) { acc, step in
            let done = step.logs.contains { calendar.isDate($0.day, inSameDayAs: day) }
            return acc + (done ? 1 : 0)
        }
    }

    private func routineRuleTitle(_ rule: GFRoutineRule) -> String {
        switch rule {
        case .allRequired:
            return "All required"
        case .atLeast(let n):
            return "At least \(max(1, n))"
        }
    }
}

// MARK: - Small UI Helpers (kept file-local to avoid redeclaration collisions)

private struct GFProgressBar: View {
    let progress: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: h / 2)
                    .fill(.secondary.opacity(0.14))

                RoundedRectangle(cornerRadius: h / 2)
                    .fill(tint)
                    .frame(width: max(0, min(w, w * CGFloat(max(0, min(1, progress))))))
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

private struct GFInlineRecentDots: View {
    let color: Color
    let isComplete: (Date) -> Bool

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        // 14 days, HabitKit-ish “density” without being heavy
        let days = (0..<14).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.reversed()

        HStack(spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                RoundedRectangle(cornerRadius: 3)
                    .fill(isComplete(d) ? color : .secondary.opacity(0.16))
                    .frame(width: 10, height: 10)
            }
            Spacer()
        }
        .accessibilityHidden(true)
    }
}

// Intentionally no file-level color helpers; use Color(hex:) from GFHabitKind.swift.
