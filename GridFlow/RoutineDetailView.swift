//
//  RoutineDetailView.swift
//  GridFlow
//
//  Canonical RoutineDetailView (local-first, no SwiftData)
//  FIX: removes @ToolbarContent (was causing “Unknown attribute 'ToolbarContent'”)
//

import SwiftUI

struct RoutineDetailView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let routineID: UUID

    @State private var showingEdit = false
    @State private var showArchiveConfirm = false
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if let routine = store.routine(routineID) {
                content(routine)
            } else {
                ContentUnavailableView("Routine not found", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ routine: GFRoutine) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        let doneToday = store.isRoutineComplete(routine, day: today)
        let reqTotal = max(1, routine.steps.filter { !$0.isOptional }.count)
        let reqDone = requiredDoneCount(routine: routine, day: today, calendar: cal)

        return ScrollView {
            VStack(spacing: 14) {
                headerCard(routine: routine, doneToday: doneToday, reqDone: reqDone, reqTotal: reqTotal)
                stepsCard(routine: routine, day: today)
                historyCard(routine: routine)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .navigationTitle(routine.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showingEdit = true }

                    Button(routine.isPinned ? "Unpin" : "Pin") {
                        Task { await store.setRoutinePinned(routine.id, !routine.isPinned) }
                    }

                    if routine.isArchived {
                        Button("Unarchive") {
                            Task { await store.setRoutineArchived(routine.id, false) }
                        }
                    } else {
                        Button("Archive", role: .destructive) { showArchiveConfirm = true }
                    }

                    Divider()

                    Button("Delete", role: .destructive) { showDeleteConfirm = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            GFAddEditRoutineView(editing: routine)
                .presentationDetents([.medium, .large])
        }
        .alert("Archive routine?", isPresented: $showArchiveConfirm) {
            Button("Archive", role: .destructive) {
                Task { await store.setRoutineArchived(routine.id, true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can unarchive it later from filters.")
        }
        .confirmationDialog("Delete routine?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await store.deleteRoutine(routine.id) }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the routine and its history on this device.")
        }
    }

    // MARK: - Cards

    private func headerCard(routine: GFRoutine, doneToday: Bool, reqDone: Int, reqTotal: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(routine.emoji)
                    .font(.largeTitle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(routine.name)
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)

                    Text(doneToday ? "Done today" : routine.rule.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: doneToday ? "checkmark.seal.fill" : "checkmark.seal")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(doneToday ? Color(hex: routine.colorHex) : .secondary)
            }

            HStack {
                Text("Required: \(min(reqDone, reqTotal))/\(reqTotal)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if routine.isPinned {
                    Text("Pinned")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                Task { await store.completeRoutineRequiredSteps(routine.id) }
            } label: {
                HStack {
                    Image(systemName: doneToday ? "checkmark.circle.fill" : "checklist.checked")
                    Text(doneToday ? "Completed" : "Complete required steps")
                    Spacer()
                }
                .font(.headline)
                .padding()
                .background(Color(hex: routine.colorHex).opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .disabled(doneToday)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func stepsCard(routine: GFRoutine, day: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today")
                .font(.headline)

            if routine.steps.isEmpty {
                Text("No steps yet. Edit the routine to add steps.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(routine.steps.sorted(by: { $0.order < $1.order })) { step in
                    RoutineStepRow(step: step, day: day)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func historyCard(routine: GFRoutine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 28 days")
                .font(.headline)

            GFRecentGrid28(
                color: Color(hex: routine.colorHex),
                isComplete: { day in store.isRoutineComplete(routine, day: day) }
            )

            Text("Tap steps above to log today. This grid is a quick visual summary.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Helpers

    private func requiredDoneCount(routine: GFRoutine, day: Date, calendar: Calendar) -> Int {
        let required = routine.steps.filter { !$0.isOptional }
        return required.reduce(0) { acc, step in
            let done = step.logs.contains { calendar.isDate($0.day, inSameDayAs: day) }
            return acc + (done ? 1 : 0)
        }
    }
}

// MARK: - Step Row (file-private to avoid collisions)

private struct RoutineStepRow: View {
    @Environment(GFStore.self) private var store

    let step: GFRoutineStep
    let day: Date

    var body: some View {
        let cal = Calendar.current
        let done = step.logs.contains { cal.isDate($0.day, inSameDayAs: day) }

        Button {
            Task { await store.toggleStep(step.id, day: day) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(done ? .primary : .secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(step.title)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if step.isOptional {
                        Text("Optional")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if done {
                    Text("Done")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 28-day mini history grid (file-private)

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
