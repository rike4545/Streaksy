import SwiftUI

/// Thin wrapper only.
/// Uses local-first model `GFRoutine` and your canonical card `GFRoutineCard`.
struct RoutineCardView: View {
    let routine: GFRoutine

    var body: some View {
        NavigationLink {
            RoutineDetailView(routineID: routine.id)
        } label: {
            GFRoutineCard(routine: routine)
        }
        .buttonStyle(.plain)
    }
}
