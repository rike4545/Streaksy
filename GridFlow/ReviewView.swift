import SwiftUI

struct ReviewView: View {
    @Environment(GFStore.self) private var store
    @AppStorage("gfShowArchivedByDefault") private var showArchivedByDefault: Bool = false
    @State private var showArchived = false
    @State private var searchText = ""
    @State private var didApplyArchivedDefault = false

    var body: some View {
        let habits = filteredHabits()
        let routines = filteredRoutines()
        let events = filteredEvents()
        let hasResults = !(habits.isEmpty && routines.isEmpty && events.isEmpty)

        NavigationStack {
            ZStack {
                GFBackground()

                ScrollView {
                    LazyVStack(spacing: GFTheme.sectionSpacing) {
                        pinnedSection(habits: habits, routines: routines, events: events)
                        habitsSection(habits: habits)
                        routinesSection(routines: routines)
                        eventsSection(events: events)
                        // Last, and never under an empty list.
                        if hasResults {
                            NativeAdCard(slot: "review")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Review")
            .claimsNativeAd("review", when: hasResults)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: "Search habits, routines & events"
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle("Show archived", isOn: $showArchived)
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
            }
            .onAppear {
                guard !didApplyArchivedDefault else { return }
                showArchived = showArchivedByDefault
                didApplyArchivedDefault = true
            }
        }
    }

    @ViewBuilder
    private func pinnedSection(habits: [GFHabit], routines: [GFRoutine], events: [GFEvent]) -> some View {
        let pinnedHabits = habits.filter(\.isPinned)
        let pinnedRoutines = routines.filter(\.isPinned)
        let pinnedEvents = events.filter(\.isPinned)

        VStack(alignment: .leading, spacing: 10) {
            Text("Pinned")
                .font(.headline)

            if pinnedHabits.isEmpty && pinnedRoutines.isEmpty && pinnedEvents.isEmpty {
                Text("Pin habits, routines, and events to keep them at the top.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(pinnedHabits) { habit in
                    NavigationLink {
                        GFHabitDetailView(habitID: habit.id)
                    } label: {
                        GFHabitCard(habit: habit)
                    }
                    .buttonStyle(.plain)
                }

                ForEach(pinnedRoutines) { routine in
                    NavigationLink {
                        GFRoutineDetailView(routineID: routine.id)
                    } label: {
                        GFRoutineCard(routine: routine)
                    }
                    .buttonStyle(.plain)
                }

                ForEach(pinnedEvents) { event in
                    NavigationLink {
                        GFEventDetailView(eventID: event.id)
                    } label: {
                        GFEventCard(event: event)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func habitsSection(habits: [GFHabit]) -> some View {
        let unpinned = habits.filter { !$0.isPinned }

        VStack(alignment: .leading, spacing: 10) {
            Text("Habits")
                .font(.headline)

            if unpinned.isEmpty {
                Text("No habits yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(unpinned) { habit in
                    NavigationLink {
                        GFHabitDetailView(habitID: habit.id)
                    } label: {
                        GFHabitCard(habit: habit)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func routinesSection(routines: [GFRoutine]) -> some View {
        let unpinned = routines.filter { !$0.isPinned }

        VStack(alignment: .leading, spacing: 10) {
            Text("Routines")
                .font(.headline)

            if unpinned.isEmpty {
                Text("No routines yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(unpinned) { routine in
                    NavigationLink {
                        GFRoutineDetailView(routineID: routine.id)
                    } label: {
                        GFRoutineCard(routine: routine)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func eventsSection(events: [GFEvent]) -> some View {
        let unpinned = events.filter { !$0.isPinned }

        VStack(alignment: .leading, spacing: 10) {
            Text("Events")
                .font(.headline)

            if unpinned.isEmpty {
                Text("No events yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
            } else {
                ForEach(unpinned) { event in
                    NavigationLink {
                        GFEventDetailView(eventID: event.id)
                    } label: {
                        GFEventCard(event: event)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func filteredHabits() -> [GFHabit] {
        var list = store.habits

        if !showArchived {
            list.removeAll(where: \.isArchived)
        }

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            list = list.filter {
                $0.name.lowercased().contains(query) ||
                $0.emoji.lowercased().contains(query)
            }
        }

        return list.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }
    }

    private func filteredRoutines() -> [GFRoutine] {
        var list = store.routines

        if !showArchived {
            list.removeAll(where: \.isArchived)
        }

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            list = list.filter {
                $0.name.lowercased().contains(query) ||
                $0.emoji.lowercased().contains(query)
            }
        }

        return list.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }
    }

    private func filteredEvents() -> [GFEvent] {
        var list = store.events

        if !showArchived {
            list.removeAll(where: \.isArchived)
        }

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            list = list.filter {
                $0.name.lowercased().contains(query) ||
                $0.emoji.lowercased().contains(query)
            }
        }

        return list.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.createdAt > $1.createdAt
        }
    }
}
