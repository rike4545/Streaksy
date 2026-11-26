//
//  HabitDetailView.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


//
//  HabitDetailView.swift
//  GridFlow
//
//  Canonical (non-prefixed) wrapper so older navigation links still work,
//  while the real implementation lives in GFHabitDetailView.
//

import SwiftUI

struct HabitDetailView: View {
    let habitID: UUID

    init(habitID: UUID) {
        self.habitID = habitID
    }

    init(habit: GFHabit) {
        self.habitID = habit.id
    }

    var body: some View {
        GFHabitDetailView(habitID: habitID)
    }
}
