import SwiftUI

/// Thin wrapper only.
/// Uses local-first model `GFHabit` and your canonical card `GFHabitCard`.
struct HabitCardView: View {
    let habit: GFHabit

    var body: some View {
        NavigationLink {
            HabitDetailView(habitID: habit.id)
        } label: {
            GFHabitCard(habit: habit)
        }
        .buttonStyle(.plain)
    }
}
