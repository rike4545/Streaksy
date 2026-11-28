//
//  GFHabitDetailView.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


//
//  GFHabitDetailView.swift
//  GridFlow
//
//  Habit detail (GF-prefixed, local-first, no SwiftData)
//  - Safe to coexist with any legacy HabitDetailView files
//  - Supports: check/count/timer logging, quick add, custom add, pin/archive/delete, 28-day grid
//

import SwiftUI

struct GFHabitDetailView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("gfConfirmDestructiveActions") private var confirmDestructiveActions: Bool = true

    let habitID: UUID

    @State private var showingEdit = false
    @State private var showArchiveConfirm = false
    @State private var showDeleteConfirm = false

    @State private var showCustomAdd = false
    @State private var customValue: Double = 1
    @State private var customNote: String = ""

    var body: some View {
        Group {
            if let habit = store.habit(habitID) {
                content(habit)
            } else {
                ContentUnavailableView("Habit not found", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ habit: GFHabit) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let todayValue = store.dayValue(for: habit, on: today)
        let doneToday = store.isDayComplete(habit, on: today)

        return ZStack {
            GFBackground()

            ScrollView {
                VStack(spacing: GFTheme.sectionSpacing) {
                    headerCard(habit: habit, todayValue: todayValue, doneToday: doneToday)
                    actionsCard(habit: habit, today: today, todayValue: todayValue, doneToday: doneToday)
                    progressCard(habit: habit)
                    historyCard(habit: habit)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(habit.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showingEdit = true }

                    Button(habit.isPinned ? "Unpin" : "Pin") {
                        Task { await store.setHabitPinned(habit.id, !habit.isPinned) }
                    }

                    if habit.isArchived {
                        Button("Unarchive") {
                            Task { await store.setHabitArchived(habit.id, false) }
                        }
                    } else {
                        Button("Archive", role: .destructive) {
                            if confirmDestructiveActions {
                                showArchiveConfirm = true
                            } else {
                                Task { await store.setHabitArchived(habit.id, true) }
                            }
                        }
                    }

                    Divider()

                    Button("Delete", role: .destructive) {
                        if confirmDestructiveActions {
                            showDeleteConfirm = true
                        } else {
                            Task {
                                await store.deleteHabit(habit.id)
                                dismiss()
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            AddEditHabitView(editing: habit)
                .presentationDetents([PresentationDetent.medium, PresentationDetent.large])
        }
        .alert("Archive habit?", isPresented: $showArchiveConfirm) {
            Button("Archive", role: .destructive) {
                Task { await store.setHabitArchived(habit.id, true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can unarchive it later from filters.")
        }
        .confirmationDialog("Delete habit?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await store.deleteHabit(habit.id) }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the habit and its history on this device.")
        }
        .sheet(isPresented: $showCustomAdd) {
            customAddSheet(habit: habit, today: Calendar.current.startOfDay(for: Date()))
                .presentationDetents([PresentationDetent.medium, PresentationDetent.large])
        }
        .onAppear {
            // initialize custom defaults
            switch habit.kind {
            case .check:
                customValue = 1
            case .count:
                customValue = max(1, habit.quickAdd)
            case .timer:
                customValue = max(60, habit.quickAdd) // seconds
            }
        }
    }

    // MARK: - Cards

    private func headerCard(habit: GFHabit, todayValue: Double, doneToday: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(habit.emoji)
                    .font(.largeTitle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)

                    Text(kindSubtitle(habit))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: doneToday ? "checkmark.seal.fill" : "checkmark.seal")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(doneToday ? Color(hex: habit.colorHex) : .secondary)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(todaySummaryText(habit: habit, value: todayValue))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if habit.isPinned {
                    Text("Pinned").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .gfCard()
    }

    private func actionsCard(habit: GFHabit, today: Date, todayValue: Double, doneToday: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Actions")
                .font(.headline)

            switch habit.kind {
            case .check:
                Button {
                    Task { await store.toggleCheckHabit(habit.id, day: today) }
                } label: {
                    actionRow(
                        title: doneToday ? "Uncheck today" : "Check in for today",
                        icon: doneToday ? "xmark.circle.fill" : "checkmark.circle.fill",
                        tint: Color(hex: habit.colorHex)
                    )
                }
                .buttonStyle(.plain)

            case .count:
                Button {
                    Task { await store.addHabitValue(habit.id, day: today, value: max(1, habit.quickAdd), note: nil) }
                } label: {
                    actionRow(
                        title: "Quick add \(Int(max(1, habit.quickAdd)))",
                        icon: "plus.circle.fill",
                        tint: Color(hex: habit.colorHex)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    showCustomAdd = true
                } label: {
                    actionRow(
                        title: "Custom add…",
                        icon: "slider.horizontal.3",
                        tint: .secondary
                    )
                }
                .buttonStyle(.plain)

            case .timer:
                Button {
                    Task { await store.addHabitValue(habit.id, day: today, value: max(60, habit.quickAdd), note: nil) }
                } label: {
                    actionRow(
                        title: "Quick add \(minutesString(seconds: max(60, habit.quickAdd)))",
                        icon: "plus.circle.fill",
                        tint: Color(hex: habit.colorHex)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    showCustomAdd = true
                } label: {
                    actionRow(
                        title: "Custom add…",
                        icon: "slider.horizontal.3",
                        tint: .secondary
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .gfCard()
    }

    private func progressCard(habit: GFHabit) -> some View {
        let progress = GFPeriodProgress.forHabit(habit, store: store, date: Date())
        return VStack(alignment: .leading, spacing: 10) {
            Text("Progress")
                .font(.headline)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(progress.label)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(progress.completed)/\(progress.target)")
                        .font(.title3.weight(.semibold))
                }
                Spacer()
                ProgressView(value: progress.fraction)
                    .frame(width: 120)
            }

            if habit.goalPeriod != .day {
                Text("Goal: \(progress.target) days \(habit.goalPeriod == .week ? "this week" : "this month")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .gfCard()
    }

    private func historyCard(habit: GFHabit) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 28 days")
                .font(.headline)

            GFRecentGrid28(
                color: Color(hex: habit.colorHex),
                isComplete: { day in store.isDayComplete(habit, on: day) }
            )

            Text("A filled square means you met your daily target for that day.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .gfCard()
    }

    // MARK: - Custom Add Sheet

    private func customAddSheet(habit: GFHabit, today: Date) -> some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    HStack(spacing: 10) {
                        Text(habit.emoji).font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.name).font(.headline)
                            Text(kindSubtitle(habit)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }

                Section("Add") {
                    switch habit.kind {
                    case .check:
                        Text("This habit is a check-in. Use the toggle action.")
                            .foregroundStyle(.secondary)

                    case .count:
                        Stepper(value: $customValue, in: 1...100_000, step: 1) {
                            Text("Value: \(Int(customValue))")
                        }
                        Text("Daily target: \(Int(max(1, habit.metricTarget)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                    case .timer:
                        // store seconds; show minutes stepper
                        Stepper(value: Binding(
                            get: { Int(max(1, (customValue / 60).rounded(.toNearestOrAwayFromZero))) },
                            set: { customValue = Double(max(1, $0)) * 60 }
                        ), in: 1...600, step: 1) {
                            Text("Minutes: \(Int(max(1, (customValue / 60).rounded())))")
                        }
                        Text("Daily target: \(Int(max(1, habit.metricTarget / 60))) min")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Note (optional)") {
                    TextField("Add a note", text: $customNote, axis: .vertical)
                        .lineLimit(3, reservesSpace: true)
                }
            }
            .navigationTitle("Custom Add")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        customNote = ""
                        showCustomAdd = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", systemImage: "plus") {
                        Task {
                            let v: Double
                            switch habit.kind {
                            case .check:
                                v = 1
                            case .count:
                                v = max(1, customValue)
                            case .timer:
                                v = max(60, customValue)
                            }
                            await store.addHabitValue(habit.id, day: today, value: v, note: customNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : customNote)
                            customNote = ""
                            showCustomAdd = false
                        }
                    }
                    .disabled(habit.kind == .check)
                }
            }
        }
    }

    // MARK: - UI Helpers

    private func actionRow(title: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .font(.title3)

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func kindSubtitle(_ habit: GFHabit) -> String {
        switch habit.kind {
        case .check:
            return "Check-in"
        case .count:
            return habit.goalPeriod == .day ? "Count (daily)" : "Count (\(habit.goalPeriod.rawValue))"
        case .timer:
            return habit.goalPeriod == .day ? "Timer (daily)" : "Timer (\(habit.goalPeriod.rawValue))"
        }
    }

    private func todaySummaryText(habit: GFHabit, value: Double) -> String {
        switch habit.kind {
        case .check:
            return store.isDayComplete(habit, on: Calendar.current.startOfDay(for: Date())) ? "Checked in today" : "Not checked in today"
        case .count:
            return "Today: \(Int(value))/\(Int(max(1, habit.metricTarget)))"
        case .timer:
            return "Today: \(minutesString(seconds: value))/\(minutesString(seconds: max(60, habit.metricTarget)))"
        }
    }

    private func minutesString(seconds: Double) -> String {
        let mins = Int((seconds / 60).rounded(.down))
        return "\(mins) min"
    }
}

// MARK: - 28-day mini history grid (file-private, avoids redeclaration)

private struct GFRecentGrid28: View {
    let color: Color
    let isComplete: (Date) -> Bool

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days = (0..<28).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.reversed()
        let cols: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        LazyVGrid(columns: cols, spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                RoundedRectangle(cornerRadius: 3)
                    .fill(isComplete(d) ? color : Color.secondary.opacity(0.16))
                    .frame(height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}
