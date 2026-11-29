import SwiftUI

struct GFEventCard: View {
    @Environment(GFStore.self) private var store
    @Environment(\.colorScheme) private var scheme

    let event: GFEvent

    var body: some View {
        let tint = Color(hex: event.colorHex)
        let sinceText = sinceLastText
        let averageText = averageIntervalText

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(event.emoji)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.name)
                        .font(.headline)
                        .lineLimit(1)

                    Text(sinceText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    Task { await store.logEvent(event.id) }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(tint)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(tint.opacity(scheme == .dark ? 0.18 : 0.12))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log event")
            }

            HStack {
                Text(averageText)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(event.logs.count) logs")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            GFEventMonthlyBars(event: event, color: tint)
        }
        .gfCard()
        .contextMenu {
            Button(event.isPinned ? "Unpin" : "Pin") {
                Task { await store.setEventPinned(event.id, !event.isPinned) }
            }
            Button(event.isArchived ? "Unarchive" : "Archive") {
                Task { await store.setEventArchived(event.id, !event.isArchived) }
            }
            Divider()
            Button("Delete", role: .destructive) {
                Task { await store.deleteEvent(event.id) }
            }
        }
    }

    private var sinceLastText: String {
        guard let days = store.daysSinceLastEvent(event) else { return "No logs yet" }
        if days == 0 { return "Logged today" }
        if days == 1 { return "1 day since last" }
        return "\(days) days since last"
    }

    private var averageIntervalText: String {
        guard let avg = store.averageEventIntervalDays(event) else {
            return "Need 2+ logs for interval"
        }
        return String(format: "Average every %.1f days", avg)
    }
}

struct GFEventDetailView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("gfConfirmDestructiveActions") private var confirmDestructiveActions: Bool = true

    let eventID: UUID

    @State private var showingEdit = false
    @State private var showArchiveConfirm = false
    @State private var showDeleteConfirm = false
    @State private var showNoteSheet = false
    @State private var noteText: String = ""

    var body: some View {
        Group {
            if let event = store.event(eventID) {
                content(event)
            } else {
                ContentUnavailableView("Event not found", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ event: GFEvent) -> some View {
        ZStack {
            GFBackground()

            ScrollView {
                VStack(spacing: GFTheme.sectionSpacing) {
                    headerCard(event: event)
                    insightsCard(event: event)
                    trendCard(event: event)
                    recentLogsCard(event: event)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(event.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showingEdit = true }

                    Button(event.isPinned ? "Unpin" : "Pin") {
                        Task { await store.setEventPinned(event.id, !event.isPinned) }
                    }

                    if event.isArchived {
                        Button("Unarchive") {
                            Task { await store.setEventArchived(event.id, false) }
                        }
                    } else {
                        Button("Archive", role: .destructive) {
                            if confirmDestructiveActions {
                                showArchiveConfirm = true
                            } else {
                                Task { await store.setEventArchived(event.id, true) }
                            }
                        }
                    }

                    Divider()

                    Button("Delete", role: .destructive) {
                        if confirmDestructiveActions {
                            showDeleteConfirm = true
                        } else {
                            Task {
                                await store.deleteEvent(event.id)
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
            GFAddEditEventView(editing: event)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showNoteSheet) {
            NavigationStack {
                Form {
                    Section("Log note") {
                        TextField("Optional note", text: $noteText, axis: .vertical)
                            .lineLimit(4, reservesSpace: true)
                    }
                }
                .navigationTitle("Log Event")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", systemImage: "xmark") {
                            noteText = ""
                            showNoteSheet = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Log") {
                            Task {
                                await store.logEvent(event.id, note: noteText)
                                noteText = ""
                                showNoteSheet = false
                            }
                        }
                    }
                }
            }
        }
        .alert("Archive event?", isPresented: $showArchiveConfirm) {
            Button("Archive", role: .destructive) {
                Task { await store.setEventArchived(event.id, true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can unarchive it later from filters.")
        }
        .confirmationDialog("Delete event?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await store.deleteEvent(event.id) }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the event and its log history on this device.")
        }
    }

    private func headerCard(event: GFEvent) -> some View {
        let tint = Color(hex: event.colorHex)
        let since = store.daysSinceLastEvent(event)
        let lastLogged = store.lastEventLogDate(event)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(event.emoji)
                    .font(.largeTitle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.name)
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)
                    Text(sinceLabel(since))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            if let lastLogged {
                Text("Last logged: \(GFEventFormatters.dayTime.string(from: lastLogged))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await store.logEvent(event.id) }
                } label: {
                    Label("Log now", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(tint.opacity(0.20), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)

                Button {
                    showNoteSheet = true
                } label: {
                    Label("Log with note", systemImage: "text.badge.plus")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
        .gfCard()
    }

    private func insightsCard(event: GFEvent) -> some View {
        let avg = store.averageEventIntervalDays(event)
        let thisMonth = logsThisMonth(event).count

        return VStack(alignment: .leading, spacing: 10) {
            Text("Insights")
                .font(.headline)

            HStack {
                metric("Total logs", "\(event.logs.count)")
                Spacer()
                metric("This month", "\(thisMonth)")
                Spacer()
                metric("Avg interval", avg.map { String(format: "%.1f d", $0) } ?? "—")
            }
        }
        .gfCard()
    }

    private func trendCard(event: GFEvent) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("6-Month Trend")
                .font(.headline)

            GFEventMonthlyBars(event: event, color: Color(hex: event.colorHex))
                .frame(height: 44)

            Text("Bars show number of logs in each month.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .gfCard()
    }

    private func recentLogsCard(event: GFEvent) -> some View {
        let logs = event.logs.sorted { $0.loggedAt > $1.loggedAt }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Logs")
                    .font(.headline)
                Spacer()
            }

            if logs.isEmpty {
                Text("No logs yet. Tap Log now to start tracking intervals.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(logs.prefix(20)) { log in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(Color(hex: event.colorHex).opacity(0.85))
                            .frame(width: 8, height: 8)
                            .padding(.top, 6)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(GFEventFormatters.dayTime.string(from: log.loggedAt))
                                .font(.subheadline.weight(.semibold))
                            if let note = log.note, !note.isEmpty {
                                Text(note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer()

                        Button {
                            Task { await store.deleteEventLog(event.id, logID: log.id) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .gfCard()
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
        }
    }

    private func logsThisMonth(_ event: GFEvent) -> [GFEventLog] {
        let cal = Calendar.current
        guard let interval = cal.dateInterval(of: .month, for: Date()) else { return [] }
        return event.logs.filter { interval.contains($0.loggedAt) }
    }

    private func sinceLabel(_ days: Int?) -> String {
        guard let days else { return "No logs yet" }
        if days == 0 { return "Logged today" }
        if days == 1 { return "1 day since last" }
        return "\(days) days since last"
    }
}

struct GFAddEditEventView: View {
    @Environment(GFStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let editing: GFEvent?

    @State private var name: String
    @State private var emoji: String
    @State private var colorHex: String
    @State private var isPinned: Bool
    @State private var isArchived: Bool

    @State private var showDeleteConfirm = false
    @State private var showValidationAlert = false
    @State private var validationMessage = ""

    init(editing: GFEvent?) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _emoji = State(initialValue: editing?.emoji ?? "📌")
        _colorHex = State(initialValue: editing?.colorHex ?? "#0EA5E9")
        _isPinned = State(initialValue: editing?.isPinned ?? false)
        _isArchived = State(initialValue: editing?.isArchived ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Event") {
                    HStack(spacing: 12) {
                        TextField("Emoji", text: $emoji)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .frame(width: 64)
                            .multilineTextAlignment(.center)
                            .font(.title2)

                        TextField("Name", text: $name)
                    }
                }

                Section("Appearance") {
                    GFEventColorPalettePicker(selectedHex: $colorHex)
                    Toggle("Pinned", isOn: $isPinned)
                    if editing != nil {
                        Toggle("Archived", isOn: $isArchived)
                    }
                }

                if editing != nil {
                    Section {
                        Button("Delete Event", role: .destructive) {
                            showDeleteConfirm = true
                        }
                    }
                }
            }
            .navigationTitle(editing == nil ? "New Event" : "Edit Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { saveTapped() }
                }
            }
            .confirmationDialog("Delete event?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    guard let event = editing else { return }
                    Task {
                        await store.deleteEvent(event.id)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the event and its log history on this device.")
            }
            .alert("Can’t Save", isPresented: $showValidationAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(validationMessage)
            }
        }
    }

    private func saveTapped() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            validationMessage = "Please enter an event name."
            showValidationAlert = true
            return
        }

        let normalizedEmoji = normalizeEmoji(emoji)
        if normalizedEmoji.isEmpty {
            validationMessage = "Please add an emoji for the event."
            showValidationAlert = true
            return
        }

        let final = GFEvent(
            id: editing?.id ?? UUID(),
            name: trimmedName,
            emoji: normalizedEmoji,
            colorHex: normalizeHex(colorHex),
            isPinned: isPinned,
            isArchived: isArchived,
            createdAt: editing?.createdAt ?? Date(),
            logs: editing?.logs ?? []
        )

        Task {
            await store.upsertEvent(final)
            dismiss()
        }
    }

    private func normalizeEmoji(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return String(trimmed.prefix(2))
    }

    private func normalizeHex(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !s.hasPrefix("#") { s = "#" + s }
        if s.count > 7 { s = String(s.prefix(7)) }
        if s.count < 7 { return "#0EA5E9" }
        return s
    }
}

private struct GFEventColorPalettePicker: View {
    @Binding var selectedHex: String

    private let colors = [
        "#0EA5E9", "#5B8CFF", "#22C55E", "#16A34A",
        "#F59E0B", "#FB7185", "#EC4899", "#A855F7",
        "#06B6D4", "#14B8A6", "#4F46E5", "#334155"
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 10), count: 6), spacing: 10) {
            ForEach(colors, id: \.self) { hex in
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
            }
        }
    }

    private func normalize(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !t.hasPrefix("#") { t = "#" + t }
        if t.count > 7 { t = String(t.prefix(7)) }
        return t
    }
}

private struct GFEventMonthlyBars: View {
    let event: GFEvent
    let color: Color

    var body: some View {
        let points = monthPoints()
        let maxValue = max(1, points.map(\.count).max() ?? 1)

        HStack(alignment: .bottom, spacing: 8) {
            ForEach(points, id: \.label) { p in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color.opacity(p.count == 0 ? 0.22 : 0.82))
                        .frame(height: CGFloat(p.count) / CGFloat(maxValue) * 32 + 2)
                    Text(p.label)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityLabel("Monthly event frequency chart")
    }

    private func monthPoints() -> [(label: String, count: Int)] {
        let cal = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"

        let now = Date()
        var values: [(label: String, count: Int)] = []

        for offset in (0..<6).reversed() {
            guard let date = cal.date(byAdding: .month, value: -offset, to: now),
                  let interval = cal.dateInterval(of: .month, for: date) else {
                continue
            }
            let count = event.logs.filter { interval.contains($0.loggedAt) }.count
            values.append((label: formatter.string(from: date), count: count))
        }
        return values
    }
}

private enum GFEventFormatters {
    static let dayTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()
}
