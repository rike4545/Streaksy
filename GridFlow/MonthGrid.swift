import SwiftUI

struct GFMonthGrid: View {
    let titleDate: Date
    let color: Color
    let isComplete: (Date) -> Bool
    let onTapDay: (Date) -> Void
    let onPrev: () -> Void
    let onNext: () -> Void

    var body: some View {
        let cal = Calendar.current
        let interval = cal.dateInterval(of: .month, for: titleDate)
            ?? DateInterval(start: cal.startOfDay(for: titleDate), duration: 30 * 86_400)

        let cells = makeCells(monthStart: interval.start, calendar: cal)

        VStack(spacing: 10) {
            HStack {
                Button(action: onPrev) {
                    Image(systemName: "chevron.left")
                        .padding(8)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                Spacer()
                Text(monthTitle(titleDate)).font(.headline)
                Spacer()
                Button(action: onNext) {
                    Image(systemName: "chevron.right")
                        .padding(8)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }

            HStack(spacing: 6) {
                ForEach(cal.shortStandaloneWeekdaySymbols, id: \.self) { s in
                    Text(s)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(cells) { cell in
                    if let day = cell.date {
                        let done = isComplete(day)
                        RoundedRectangle(cornerRadius: 8)
                            .fill(done ? color : color.opacity(0.12))
                            .frame(height: 34)
                            .overlay(
                                Text("\(cal.component(.day, from: day))")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(done ? .white : .secondary)
                            )
                            .onTapGesture { onTapDay(day) }
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
            }
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func monthTitle(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "MMMM yyyy"
        return df.string(from: date)
    }

    private func makeCells(monthStart: Date, calendar: Calendar) -> [DayCell] {
        let range = calendar.range(of: .day, in: .month, for: monthStart) ?? 1..<2
        let firstWeekdayIndex = calendar.component(.weekday, from: monthStart) // 1..7

        var cells: [DayCell] = []
        let blanks = max(0, firstWeekdayIndex - 1)
        for _ in 0..<blanks { cells.append(DayCell(date: nil)) }

        for day in range {
            var comps = calendar.dateComponents([.year, .month], from: monthStart)
            comps.day = day
            cells.append(DayCell(date: calendar.date(from: comps)))
        }
        return cells
    }

    struct DayCell: Identifiable {
        let id = UUID()
        let date: Date?
    }
}
