//
//  DashboardView.swift
//  GridFlow
//
//  Dashboard (local-first)
//  - Fixes missing AddEditRoutineView / QuickLogSheet references
//  - Fixes “.medium/.large cannot be resolved” by using PresentationDetent.medium/large
//  - Uses GFAddEditRoutineView for routines and an in-file DashboardQuickLogSheet for habits
//

import SwiftUI

struct DashboardView: View {
    @Environment(GFStore.self) private var store

    @State private var showingAddHabit = false
    @State private var showingAddRoutine = false
    @State private var showingAddEvent = false

    @State private var quickLogHabit: GFHabit? = nil
    @State private var quickLogDay: Date = Date()

    private static let headerDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "EEEE, MMM d"
        return df
    }()

    var body: some View {
        NavigationStack {
            ZStack {
                GFBackground()

                ScrollView {
                    LazyVStack(spacing: GFTheme.sectionSpacing) {
                        dashboardHeader
                        pinnedSection
                        habitsSection
                        routinesSection
                        eventsSection
                        // Last, and only once there is something to track.
                        if hasAnythingToTrack {
                            NativeAdCard(slot: "dashboard")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("GridFlow")
            .claimsNativeAd("dashboard", when: hasAnythingToTrack)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingAddHabit = true
                        } label: {
                            Label("New Habit", systemImage: "checkmark.circle")
                        }

                        Button {
                            showingAddRoutine = true
                        } label: {
                            Label("New Routine", systemImage: "checklist")
                        }

                        Button {
                            showingAddEvent = true
                        } label: {
                            Label("New Event", systemImage: "calendar.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddHabit) {
            gfDetented(AddEditHabitView(editing: nil))
        }
        .sheet(isPresented: $showingAddRoutine) {
            // If you still have duplicates, keep using the GF-prefixed editor.
            gfDetented(GFAddEditRoutineView(editing: nil))
        }
        .sheet(isPresented: $showingAddEvent) {
            gfDetented(GFAddEditEventView(editing: nil))
        }
        .sheet(item: $quickLogHabit) { habit in
            gfDetented(DashboardQuickLogSheet(habit: habit, day: quickLogDay))
        }
    }

    private var hasAnythingToTrack: Bool {
        store.habits.contains { !$0.isArchived }
            || store.routines.contains { !$0.isArchived }
            || store.events.contains { !$0.isArchived }
    }

    // MARK: - Sections

    private var dashboardHeader: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let activeHabits = store.habits.filter { !$0.isArchived }
        let activeRoutines = store.routines.filter { !$0.isArchived }
        let doneHabits = activeHabits.filter { store.isDayComplete($0, on: today) }.count
        let doneRoutines = activeRoutines.filter { store.isRoutineComplete($0, day: today) }.count

        let total = activeHabits.count + activeRoutines.count
        let done = doneHabits + doneRoutines
        let progress = total == 0 ? 0 : Double(done) / Double(total)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(greetingTitle)
                        .font(.system(.title2, design: .rounded).weight(.bold))

                    Text(formattedToday)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(done)/\(max(1, total))")
                        .font(.headline.weight(.semibold))
                    Text("Completed today")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            DashboardProgressBar(progress: progress)

            HStack(spacing: 10) {
                Button {
                    showingAddHabit = true
                } label: {
                    Label("New Habit", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    showingAddRoutine = true
                } label: {
                    Label("New Routine", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    showingAddEvent = true
                } label: {
                    Label("New Event", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: GFTheme.heroCornerRadius)
                .fill(.thinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: GFTheme.heroCornerRadius)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                )
        )
    }

    private var pinnedSection: some View {
        let pinnedHabits = store.habits.filter { !$0.isArchived && $0.isPinned }
        let pinnedRoutines = store.routines.filter { !$0.isArchived && $0.isPinned }
        let pinnedEvents = store.events.filter { !$0.isArchived && $0.isPinned }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Pinned")
                    .font(.headline)
                Spacer()
            }

            if pinnedHabits.isEmpty && pinnedRoutines.isEmpty && pinnedEvents.isEmpty {
                Text("Pin habits, routines, and events to keep them here.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(pinnedHabits) { h in
                    habitRow(h)
                }
                ForEach(pinnedRoutines) { r in
                    routineRow(r)
                }
                ForEach(pinnedEvents) { e in
                    eventRow(e)
                }
            }
        }
    }

    private var habitsSection: some View {
        let habits = store.habits.filter { !$0.isArchived }.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Habits")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddHabit = true
                } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                }
                .buttonStyle(.plain)
            }

            if habits.isEmpty {
                Text("Add your first habit.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(habits) { h in
                    habitRow(h)
                }
            }
        }
    }

    private var routinesSection: some View {
        let routines = store.routines.filter { !$0.isArchived }.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Routines")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddRoutine = true
                } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                }
                .buttonStyle(.plain)
            }

            if routines.isEmpty {
                Text("Add your first routine.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(routines) { r in
                    routineRow(r)
                }
            }
        }
    }

    private var eventsSection: some View {
        let events = store.events.filter { !$0.isArchived }.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Events")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddEvent = true
                } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                }
                .buttonStyle(.plain)
            }

            if events.isEmpty {
                Text("Add your first event tracker.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(events) { event in
                    eventRow(event)
                }
            }
        }
    }

    // MARK: - Rows

    @ViewBuilder
    private func habitRow(_ habit: GFHabit) -> some View {
        VStack(spacing: 8) {
            NavigationLink {
                GFHabitDetailView(habitID: habit.id)
            } label: {
                GFHabitCard(habit: habit)
            }
            .buttonStyle(.plain)

            // Quick log row for count/timer (check uses the + in the card)
            if habit.kind == .count || habit.kind == .timer {
                HStack {
                    Button {
                        quickLogDay = Date()
                        quickLogHabit = habit
                    } label: {
                        Label("Log", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(habit.isPinned ? "Unpin" : "Pin") {
                        Task { await store.setHabitPinned(habit.id, !habit.isPinned) }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private func routineRow(_ routine: GFRoutine) -> some View {
        NavigationLink {
            GFRoutineDetailView(routineID: routine.id)
        } label: {
            GFRoutineCard(routine: routine)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func eventRow(_ event: GFEvent) -> some View {
        NavigationLink {
            GFEventDetailView(eventID: event.id)
        } label: {
            GFEventCard(event: event)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    @ViewBuilder
    private func gfDetented<Content: View>(_ content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.presentationDetents([PresentationDetent.medium, PresentationDetent.large])
        } else {
            content
        }
    }

    private var greetingTitle: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Welcome back"
        }
    }

    private var formattedToday: String {
        Self.headerDateFormatter.string(from: Date())
    }
}

// MARK: - In-file Quick Log Sheet (avoids missing QuickLogSheet type + avoids redeclaration collisions)

private struct DashboardQuickLogSheet: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let habit: GFHabit
    let day: Date

    @State private var countValue: Double = 1
    @State private var minutesValue: Double = 5

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Text(habit.emoji).font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.name).font(.headline)
                            Text(subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }

                Section("Log") {
                    switch habit.kind {
                    case .check:
                        Text("This is a check habit. Use the + button on the card.")
                            .foregroundStyle(.secondary)

                    case .count:
                        Stepper(value: $countValue, in: 1...100_000, step: max(1, habit.quickAdd)) {
                            Text("Add: \(Int(countValue))")
                        }
                        Text("Goal: \(Int(max(1, habit.metricTarget)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                    case .timer:
                        Stepper(value: $minutesValue, in: 1...600, step: max(1, habit.quickAdd / 60)) {
                            Text("Add: \(Int(minutesValue)) min")
                        }
                        Text("Goal: \(Int(max(1, habit.metricTarget / 60))) min")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Quick Log")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", systemImage: "plus") {
                        Task {
                            switch habit.kind {
                            case .check:
                                await store.toggleCheckHabit(habit.id, day: day)
                            case .count:
                                await store.addHabitValue(habit.id, day: day, value: countValue, note: nil)
                            case .timer:
                                await store.addHabitValue(habit.id, day: day, value: minutesValue * 60, note: nil)
                            }
                            dismiss()
                        }
                    }
                    .disabled(habit.kind == .check)
                }
            }
            .onAppear {
                if habit.kind == .count { countValue = max(1, habit.quickAdd) }
                if habit.kind == .timer { minutesValue = max(1, habit.quickAdd / 60) }
            }
        }
    }

    private var subtitle: String {
        switch habit.kind {
        case .check:
            return "Check-in"
        case .count:
            return "Count"
        case .timer:
            return "Timer"
        }
    }
}

private struct DashboardProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: h / 2)
                    .fill(.secondary.opacity(0.12))

                RoundedRectangle(cornerRadius: h / 2)
                    .fill(Color.accentColor.opacity(0.85))
                    .frame(width: max(0, min(w, w * CGFloat(max(0, min(1, progress))))))
            }
        }
        .frame(height: 10)
        .accessibilityLabel("Daily completion \(Int(progress * 100)) percent")
    }
}
