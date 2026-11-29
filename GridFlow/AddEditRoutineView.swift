import SwiftUI

/// NOTE:
/// This file intentionally DOES NOT define `AddEditRoutineView`
/// because your project already has another definition in Target Membership.
/// To avoid redeclaration errors, we provide a GF-prefixed canonical view instead.
///
/// If/when you remove the duplicate, update call sites to use `GFAddEditRoutineView`.
struct GFAddEditRoutineView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: GFRoutine
    // No inline defaults: with Xcode 27, @State is a macro and an inline
    // default wins over the value init sets (TN3211), so editing an
    // "at least N" routine would open as "All required, 3".
    @State private var ruleMode: RuleMode
    @State private var atLeastTarget: Int

    enum RuleMode: String, CaseIterable, Identifiable {
        case allRequired
        case atLeast
        var id: String { rawValue }
        var title: String {
            switch self {
            case .allRequired: return "All required"
            case .atLeast: return "At least…"
            }
        }
    }

    init(editing: GFRoutine? = nil) {
        if let r = editing {
            _draft = State(initialValue: r)
            switch r.rule {
            case .allRequired:
                _ruleMode = State(initialValue: .allRequired)
                _atLeastTarget = State(initialValue: 3)
            case .atLeast(let n):
                _ruleMode = State(initialValue: .atLeast)
                _atLeastTarget = State(initialValue: max(1, n))
            }
        } else {
            _ruleMode = State(initialValue: .allRequired)
            _atLeastTarget = State(initialValue: 3)
            _draft = State(initialValue: GFRoutine(
                name: "",
                emoji: "✅",
                colorHex: "#2563EB",
                rule: .allRequired,
                isPinned: false,
                isArchived: false,
                createdAt: Date(),
                steps: [
                    GFRoutineStep(title: "Step 1", order: 0, isOptional: false)
                ]
            ))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Routine") {
                    TextField("Name", text: $draft.name)
                    TextField("Emoji", text: $draft.emoji)

                    Picker("Rule", selection: $ruleMode) {
                        ForEach(RuleMode.allCases) { m in
                            Text(m.title).tag(m)
                        }
                    }

                    if ruleMode == .atLeast {
                        Stepper("At least \(atLeastTarget) steps", value: $atLeastTarget, in: 1...30)
                    }
                }

                Section("Steps") {
                    ForEach($draft.steps, id: \.id) { $step in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Step title", text: $step.title)
                            Toggle("Optional", isOn: $step.isOptional)
                                .font(.caption)
                        }
                    }
                    .onDelete { idx in
                        draft.steps.remove(atOffsets: idx)
                        normalizeOrders()
                    }

                    Button {
                        let nextOrder = (draft.steps.map(\.order).max() ?? -1) + 1
                        draft.steps.append(GFRoutineStep(title: "New step", order: nextOrder, isOptional: false))
                        normalizeOrders()
                    } label: {
                        Label("Add step", systemImage: "plus")
                    }
                }
            }
            .navigationTitle(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "New Routine" : "Edit Routine")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        Task {
                            normalizeOrders()
                            draft.rule = (ruleMode == .allRequired) ? .allRequired : .atLeast(max(1, atLeastTarget))
                            await store.upsertRoutine(draft)
                            dismiss()
                        }
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func normalizeOrders() {
        let sorted = draft.steps.sorted { $0.order < $1.order }
        for (i, s) in sorted.enumerated() {
            if let idx = draft.steps.firstIndex(where: { $0.id == s.id }) {
                draft.steps[idx].order = i
            }
        }
    }
}
