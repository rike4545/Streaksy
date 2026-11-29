//
//  AddEditHabitView.swift
//  GridFlow
//
//  Canonical habit editor (local-first, no SwiftData)
//
//  FIXES in this revision:
//  ✅ Reorders GFHabit initializer args so `colorHex` precedes `kind`
//  ✅ Renames NumberField min/max props to avoid shadowing Swift.min/Swift.max
//

import SwiftUI

struct AddEditHabitView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let editing: GFHabit?

    @State private var name: String
    @State private var emoji: String
    @State private var kind: GFHabitKind

    @State private var goalPeriod: GFGoalPeriod
    @State private var goalTargetDays: Int

    // For .count: metricTarget is a COUNT
    // For .timer: metricTarget is SECONDS
    @State private var metricTarget: Double
    @State private var quickAdd: Double

    @State private var colorHex: String
    @State private var isPinned: Bool
    @State private var isArchived: Bool

    @State private var showDeleteConfirm = false
    @State private var showValidationAlert = false
    @State private var validationMessage = ""

    @FocusState private var nameFocused: Bool

    init(editing: GFHabit?) {
        self.editing = editing

        _name = State(initialValue: editing?.name ?? "")
        _emoji = State(initialValue: (editing?.emoji ?? "✨").isEmpty ? "✨" : (editing?.emoji ?? "✨"))
        _kind = State(initialValue: editing?.kind ?? .check)

        _goalPeriod = State(initialValue: editing?.goalPeriod ?? .day)
        _goalTargetDays = State(initialValue: Swift.max(1, editing?.goalTarget ?? 3))

        let defaultMetric: Double
        let defaultQuick: Double
        if let h = editing {
            defaultMetric = h.metricTarget
            defaultQuick = h.quickAdd
        } else {
            defaultMetric = 1
            defaultQuick = 1
        }
        _metricTarget = State(initialValue: defaultMetric)
        _quickAdd = State(initialValue: defaultQuick)

        _colorHex = State(initialValue: (editing?.colorHex ?? "#5B8CFF"))
        _isPinned = State(initialValue: editing?.isPinned ?? false)
        _isArchived = State(initialValue: editing?.isArchived ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    HStack(spacing: 12) {
                        TextField("Emoji", text: $emoji)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .frame(width: 64)
                            .multilineTextAlignment(.center)
                            .font(.title2)

                        TextField("Name", text: $name)
                            .focused($nameFocused)
                            .textInputAutocapitalization(.sentences)
                    }

                    Picker("Type", selection: $kind) {
                        Text("Check").tag(GFHabitKind.check)
                        Text("Count").tag(GFHabitKind.count)
                        Text("Timer").tag(GFHabitKind.timer)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, newKind in
                        normalizeForKind(newKind)
                    }
                }

                Section("Goal") {
                    Picker("Period", selection: $goalPeriod) {
                        Text("Daily").tag(GFGoalPeriod.day)
                        Text("Weekly").tag(GFGoalPeriod.week)
                        Text("Monthly").tag(GFGoalPeriod.month)
                    }

                    if goalPeriod != .day {
                        Stepper(value: $goalTargetDays, in: 1...31, step: 1) {
                            Text("Target days: \(goalTargetDays)")
                        }
                        Text(goalHelpText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Daily goals are evaluated per day.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    switch kind {
                    case .check:
                        Text("Check habits are complete when you check in for the day.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                    case .count:
                        NumberField(
                            title: "Daily target",
                            value: Binding(
                                get: { Swift.max(1, metricTarget) },
                                set: { metricTarget = Swift.max(1, $0) }
                            ),
                            suffix: "times",
                            minValue: 1,
                            maxValue: 100_000
                        )

                        NumberField(
                            title: "Quick add",
                            value: Binding(
                                get: { Swift.max(1, quickAdd) },
                                set: { quickAdd = Swift.max(1, $0) }
                            ),
                            suffix: "times",
                            minValue: 1,
                            maxValue: 100_000
                        )

                    case .timer:
                        // Stored as seconds; edit as minutes
                        NumberField(
                            title: "Daily target",
                            value: Binding(
                                get: { Swift.max(1, (metricTarget / 60.0).rounded(.toNearestOrAwayFromZero)) },
                                set: { metricTarget = Swift.max(1, $0) * 60.0 }
                            ),
                            suffix: "min",
                            minValue: 1,
                            maxValue: 600
                        )

                        NumberField(
                            title: "Quick add",
                            value: Binding(
                                get: { Swift.max(1, (quickAdd / 60.0).rounded(.toNearestOrAwayFromZero)) },
                                set: { quickAdd = Swift.max(1, $0) * 60.0 }
                            ),
                            suffix: "min",
                            minValue: 1,
                            maxValue: 600
                        )
                    }
                }

                Section("Appearance") {
                    ColorPalettePicker(selectedHex: $colorHex)
                    Toggle("Pinned", isOn: $isPinned)

                    if editing != nil {
                        Toggle("Archived", isOn: $isArchived)
                    }
                }

                if editing != nil {
                    Section {
                        Button("Delete Habit", role: .destructive) {
                            showDeleteConfirm = true
                        }
                    }
                }
            }
            .navigationTitle(editing == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { saveTapped() }
                }
            }
            .confirmationDialog("Delete habit?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    guard let h = editing else { return }
                    Task {
                        await store.deleteHabit(h.id)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the habit and its history on this device.")
            }
            .alert("Can’t Save", isPresented: $showValidationAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(validationMessage)
            }
            .onAppear {
                if editing == nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        nameFocused = true
                    }
                }
                normalizeForKind(kind)
            }
        }
    }

    // MARK: - Save

    private func saveTapped() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            validationMessage = "Please enter a habit name."
            showValidationAlert = true
            return
        }

        let normalizedEmoji = normalizeEmoji(emoji)
        if normalizedEmoji.isEmpty {
            validationMessage = "Please add an emoji (or a single character) for the habit."
            showValidationAlert = true
            return
        }

        var finalMetric = metricTarget
        var finalQuick = quickAdd

        switch kind {
        case .check:
            finalMetric = 1
            finalQuick = 1
        case .count:
            finalMetric = Swift.max(1, finalMetric)
            finalQuick = Swift.max(1, finalQuick)
        case .timer:
            finalMetric = Swift.max(60, finalMetric) // seconds
            finalQuick = Swift.max(60, finalQuick)   // seconds
        }

        let finalGoalTarget = (goalPeriod == .day) ? 1 : Swift.max(1, goalTargetDays)
        let finalHex = normalizeHex(colorHex)

        let id = editing?.id ?? UUID()
        let createdAt = editing?.createdAt ?? Date()
        let logs = editing?.logs ?? []

        // IMPORTANT: Swift requires the same argument order as the initializer definition.
        // Your GFHabit has colorHex before kind (per compiler error), so we match that order here.
        let updated = GFHabit(
            id: id,
            name: trimmedName,
            emoji: normalizedEmoji,
            colorHex: finalHex,
            kind: kind,
            goalPeriod: goalPeriod,
            goalTarget: finalGoalTarget,
            metricTarget: finalMetric,
            quickAdd: finalQuick,
            isPinned: isPinned,
            isArchived: (editing == nil ? false : isArchived),
            createdAt: createdAt,
            logs: logs
        )

        Task {
            await store.upsertHabit(updated)
            dismiss()
        }
    }

    // MARK: - Normalization

    private func normalizeForKind(_ newKind: GFHabitKind) {
        switch newKind {
        case .check:
            metricTarget = 1
            quickAdd = 1
        case .count:
            if metricTarget < 1 { metricTarget = 1 }
            if quickAdd < 1 { quickAdd = 1 }
        case .timer:
            if metricTarget < 60 { metricTarget = 5 * 60 }
            if quickAdd < 60 { quickAdd = 5 * 60 }
        }
    }

    private func normalizeEmoji(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "" }
        // Keep first grapheme-ish chunk; good enough for emoji input
        return String(t.prefix(2)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalizeHex(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if t.isEmpty { return "#5B8CFF" }
        if !t.hasPrefix("#") { t = "#" + t }
        if t.count >= 7 { return String(t.prefix(7)) }
        return t
    }

    private var goalHelpText: String {
        switch goalPeriod {
        case .day:
            return ""
        case .week:
            return "Example: 3 days/week means you must complete this habit on any 3 days this week."
        case .month:
            return "Example: 12 days/month means you must complete this habit on any 12 days this month."
        }
    }
}

//
// MARK: - Palette + NumberField (file-private)
//

private struct ColorPalettePicker: View {
    @Binding var selectedHex: String

    private let palette: [String] = [
        "#5B8CFF", "#7C5CFF", "#FF4D6D", "#FF7A00", "#FFD166",
        "#06D6A0", "#22C55E", "#14B8A6", "#0EA5E9", "#111827"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Color")
                .font(.subheadline.weight(.semibold))

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 10), count: 8), spacing: 10) {
                ForEach(palette, id: \.self) { hex in
                    Button {
                        selectedHex = hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 26, height: 26)

                            if normalize(selectedHex) == normalize(hex) {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Color \(hex)")
                }
            }

            HStack {
                TextField("#RRGGBB", text: $selectedHex)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.subheadline, design: .monospaced))
                Spacer()
                Circle()
                    .fill(Color(hex: selectedHex))
                    .frame(width: 18, height: 18)
                    .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 1))
            }
        }
        .padding(.vertical, 2)
    }

    private func normalize(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !t.hasPrefix("#") { t = "#" + t }
        if t.count > 7 { t = String(t.prefix(7)) }
        return t
    }
}

private struct NumberField: View {
    let title: String
    @Binding var value: Double
    let suffix: String
    let minValue: Double
    let maxValue: Double

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("", value: $value, format: .number.precision(.fractionLength(0)))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(suffix)
                .foregroundStyle(.secondary)
        }
        .onChange(of: value) { _, newValue in
            value = clamp(newValue)
        }
        .accessibilityElement(children: .combine)
    }

    private func clamp(_ x: Double) -> Double {
        Swift.min(maxValue, Swift.max(minValue, x))
    }
}
