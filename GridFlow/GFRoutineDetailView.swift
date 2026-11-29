//
//  GFRoutineDetailView.swift
//  GridFlow
//
//  GF-prefixed routine detail view (local-first)
//  FIX: removes @ToolbarContent (was causing “Unknown attribute 'ToolbarContent'”)
//

import SwiftUI

struct GFRoutineDetailView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("gfConfirmDestructiveActions") private var confirmDestructiveActions: Bool = true

    let routineID: UUID

    @State private var monthOffset: Int = 0
    @State private var showingEdit: Bool = false
    @State private var showArchiveConfirm: Bool = false
    @State private var showDeleteConfirm: Bool = false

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
        let monthDate = cal.date(byAdding: .month, value: monthOffset, to: today) ?? today

        let doneToday = store.isRoutineComplete(routine, day: today)
        let reqTotal = max(1, routine.steps.filter { !$0.isOptional }.count)
        let reqDone = requiredDoneCount(routine: routine, day: today, calendar: cal)

        return ZStack {
            GFBackground()

            ScrollView {
                VStack(spacing: GFTheme.sectionSpacing) {
                    headerCard(routine: routine, doneToday: doneToday, reqDone: reqDone, reqTotal: reqTotal)
                    stepsCard(routine: routine, day: today)

                    // Month grid is optional: only show if GFMonthGrid exists in your project.
                    GFMonthGrid(
                        titleDate: monthDate,
                        color: Color(hex: routine.colorHex),
                        isComplete: { day in store.isRoutineComplete(routine, day: day) },
                        onTapDay: { _ in },
                        onPrev: { monthOffset -= 1 },
                        onNext: { monthOffset += 1 }
                    )
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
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
                        Button("Archive", role: .destructive) {
                            if confirmDestructiveActions {
                                showArchiveConfirm = true
                            } else {
                                Task { await store.setRoutineArchived(routine.id, true) }
                            }
                        }
                    }

                    Divider()

                    Button("Delete", role: .destructive) {
                        if confirmDestructiveActions {
                            showDeleteConfirm = true
                        } else {
                            Task {
                                await store.deleteRoutine(routine.id)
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
        .gfCard()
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
                    GFRoutineStepRow(step: step, day: day)
                }
            }
        }
        .gfCard()
    }

    private func requiredDoneCount(routine: GFRoutine, day: Date, calendar: Calendar) -> Int {
        let required = routine.steps.filter { !$0.isOptional }
        return required.reduce(0) { acc, step in
            let done = step.logs.contains { calendar.isDate($0.day, inSameDayAs: day) }
            return acc + (done ? 1 : 0)
        }
    }
}

private struct GFRoutineStepRow: View {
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
