//
//  MiniGrid.swift
//  GridFlow
//
//  Small “last 7 days” mini grid for habits + routines
//  FIX: removes any `today:` parameter requirements and uses a simple closure signature.
//

import SwiftUI

struct MiniGrid: View {
    @EnvironmentObject private var store: GFStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {

            if !store.habits.isEmpty {
                Text("Habits")
                    .font(.headline)

                ForEach(store.habits.filter { !$0.isArchived }.prefix(4)) { h in
                    HStack(spacing: 10) {
                        Text(h.emoji)
                        Text(h.name)
                            .lineLimit(1)

                        Spacer()

                        MiniDots(color: Color(hex: h.colorHex)) { day in
                            store.isDayComplete(h, on: day)
                        }
                    }
                    .font(.subheadline)
                }
            }

            if !store.routines.isEmpty {
                Text("Routines")
                    .font(.headline)
                    .padding(.top, store.habits.isEmpty ? 0 : 8)

                ForEach(store.routines.filter { !$0.isArchived }.prefix(4)) { r in
                    HStack(spacing: 10) {
                        Text(r.emoji)
                        Text(r.name)
                            .lineLimit(1)

                        Spacer()

                        MiniDots(color: Color(hex: r.colorHex)) { day in
                            store.isRoutineComplete(r, day: day)
                        }
                    }
                    .font(.subheadline)
                }
            }

            if store.habits.isEmpty && store.routines.isEmpty {
                Text("No items yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct MiniDots: View {
    let color: Color
    let isComplete: (Date) -> Bool

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days: [Date] = (0..<7).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.reversed()

        HStack(spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                Circle()
                    .fill(isComplete(d) ? color : Color.secondary.opacity(0.16))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}
