//
//  SettingsView.swift
//  GridFlow
//
//  Local-first settings (no cloud sync)
//
//  FIXES in this revision:
//  ✅ "Done" button now dismisses reliably in more presentation contexts by calling BOTH
//     Environment dismiss + presentationMode dismiss.
//  ✅ Expanded accent color palette (more choices).
//

import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import UIKit
import StoreKit

struct SettingsView: View {
    @Environment(GFStore.self) private var store
    @Environment(GFMonetizationManager.self) private var monetization
    @Environment(GFAdsManager.self) private var adsManager
    @Environment(\.dismiss) private var dismissView
    @Environment(\.presentationMode) private var presentationMode

    // MARK: - Preferences

    @AppStorage("gfAppearanceMode") private var appearanceModeRaw: String = GFAppearanceMode.system.rawValue
    @AppStorage("gfVisualTheme") private var visualThemeRaw: String = GFVisualTheme.gridflow.rawValue

    @AppStorage("gfAccentHex") private var accentHex: String = "#5B8CFF"
    @AppStorage("gfHapticsEnabled") private var hapticsEnabled: Bool = true
    @AppStorage("gfWeekStartsMonday") private var weekStartsMonday: Bool = false
    @AppStorage("gfShowArchivedByDefault") private var showArchivedByDefault: Bool = false

    @AppStorage("gfConfirmDestructiveActions") private var confirmDestructiveActions: Bool = true
    @AppStorage("gfShowCompletionBadges") private var showCompletionBadges: Bool = true

    // Daily reminder (single repeating notification)
    @AppStorage("gfDailyReminderEnabled") private var dailyReminderEnabled: Bool = false
    @AppStorage("gfDailyReminderSeconds") private var dailyReminderSeconds: Double = 20 * 3600 // 8pm

    // MARK: - UI State

    @State private var showingImporter = false
    @State private var showingResetConfirm = false

    @State private var shareURL: URL? = nil
    @State private var showingShareSheet = false

    @State private var noticeTitle: String = "Notice"
    @State private var noticeMessage: String = ""
    @State private var showingNotice = false

    @State private var showingHelp = false

    var body: some View {
        NavigationStack {
            Form {
                appearanceSection
                premiumSection
                behaviorSection
                remindersSection
                dataSection
                diagnosticsSection
                helpSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .tint(accentColor)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done", systemImage: "checkmark") { doneTapped() }
                }
            }
            .onAppear {
                Task { await syncDailyReminderWithSystem() }
            }
            .onChange(of: dailyReminderEnabled) { _, _ in
                Task { await syncDailyReminderWithSystem() }
            }
            .onChange(of: dailyReminderSeconds) { _, _ in
                Task { await syncDailyReminderWithSystem() }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [UTType.json],
                allowsMultipleSelection: false
            ) { result in
                Task { await handleImportResult(result) }
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = shareURL {
                    GFSettingsShareSheet(activityItems: [url])
                } else {
                    GFSettingsShareSheet(activityItems: [])
                }
            }
            .sheet(isPresented: $showingHelp) {
                GFSettingsHelpSheet(accent: accentColor)
            }
            .alert(noticeTitle, isPresented: $showingNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(noticeMessage)
            }
            .confirmationDialog(
                "Reset all local data?",
                isPresented: $showingResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Reset Everything", role: .destructive) {
                    Task { await resetAllLocalData() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes all habits, routines, and logs on this device. This cannot be undone.")
            }
        }
    }

    // MARK: - Sections

    private var appearanceSection: some View {
        SwiftUI.Section(
            header: Text("Appearance"),
            footer: Text("Choose System to follow device appearance.")
        ) {
            Picker("Mode", selection: $appearanceModeRaw) {
                ForEach(GFAppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode.rawValue)
                }
            }

            Picker("Theme", selection: $visualThemeRaw) {
                ForEach(GFVisualTheme.allCases) { theme in
                    Text(theme.title).tag(theme.rawValue)
                }
            }

            if let selectedTheme = GFVisualTheme(rawValue: visualThemeRaw) {
                Text(selectedTheme.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Image(systemName: "paintpalette.fill")
                    .foregroundStyle(accentColor)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Accent Color").font(.headline)
                    Text("Used for tint and highlights.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Circle()
                    .fill(accentColor)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 1))
            }

            GFSettingsColorPicker(selectedHex: $accentHex)
        }
    }

    private var behaviorSection: some View {
        SwiftUI.Section(
            header: Text("Behavior"),
            footer: Text("These preferences are stored on-device and apply immediately.")
        ) {
            Toggle(isOn: $hapticsEnabled) {
                Label("Haptics", systemImage: "waveform.path")
            }
            .onChange(of: hapticsEnabled) { _, newValue in
                if newValue { GFSettingsHaptics.selection() }
            }

            Toggle(isOn: $weekStartsMonday) {
                Label("Week starts on Monday", systemImage: "calendar")
            }

            Toggle(isOn: $showArchivedByDefault) {
                Label("Show archived by default", systemImage: "archivebox")
            }

            Toggle(isOn: $showCompletionBadges) {
                Label("Show completion badges", systemImage: "checkmark.seal")
            }

            Toggle(isOn: $confirmDestructiveActions) {
                Label("Confirm destructive actions", systemImage: "exclamationmark.triangle")
            }
        }
    }

    private var premiumSection: some View {
        SwiftUI.Section(
            header: Text("Premium"),
            footer: Text("Premium removes all ads across the app.")
        ) {
            if monetization.isAdsRemoved {
                Label("Premium active", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                HStack {
                    Label("Remove Ads", systemImage: "crown")
                    Spacer()

                    if monetization.isLoadingProducts {
                        ProgressView()
                            .controlSize(.small)
                    } else if let product = monetization.removeAdsProduct {
                        Text(product.displayPrice)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Unavailable")
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    Task { await purchaseRemoveAds() }
                } label: {
                    if monetization.isPurchasing {
                        Label("Processing...", systemImage: "clock")
                    } else {
                        Label("Purchase Remove Ads", systemImage: "cart.fill.badge.plus")
                    }
                }
                .disabled(monetization.isPurchasing || monetization.removeAdsProduct == nil)
            }

            Button {
                Task { await restorePurchases() }
            } label: {
                Label("Restore Purchases", systemImage: "arrow.clockwise.circle")
            }
            .disabled(monetization.isPurchasing)

            if !monetization.isAdsRemoved && monetization.removeAdsProduct == nil {
                Button {
                    Task { await monetization.loadProducts() }
                } label: {
                    Label("Reload Products", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(monetization.isLoadingProducts || monetization.isPurchasing)
            }

            if adsManager.privacyOptionsRequired {
                Button {
                    Task { await adsManager.presentPrivacyOptions(adsRemoved: monetization.isAdsRemoved) }
                } label: {
                    Label("Ad Privacy Choices", systemImage: "hand.raised")
                }
            }
        }
    }

    private var remindersSection: some View {
        SwiftUI.Section(
            header: Text("Reminders"),
            footer: Text("GridFlow can schedule one daily nudge. No cloud sync required.")
        ) {
            Toggle(isOn: $dailyReminderEnabled) {
                Label("Daily reminder", systemImage: "bell.badge.fill")
            }

            DatePicker(
                "Time",
                selection: Binding(
                    get: { dateForSeconds(dailyReminderSeconds) },
                    set: { dailyReminderSeconds = secondsFromDate($0) }
                ),
                displayedComponents: .hourAndMinute
            )
            .disabled(!dailyReminderEnabled)

            Button {
                Task { await testNotificationNow() }
            } label: {
                Label("Send test notification", systemImage: "paperplane.fill")
            }
            .disabled(!dailyReminderEnabled)

            Button {
                openAppSystemSettings()
            } label: {
                Label("Open system notification settings", systemImage: "gearshape")
            }
        }
    }

    private var dataSection: some View {
        SwiftUI.Section(
            header: Text("Data"),
            footer: Text("Import merges by ID: items in the file overwrite local items with the same ID.")
        ) {
            Button {
                Task { await exportAndShare() }
            } label: {
                Label("Export data (JSON)", systemImage: "square.and.arrow.up")
            }

            Button {
                showingImporter = true
            } label: {
                Label("Import data (JSON)", systemImage: "square.and.arrow.down")
            }

            Button(role: .destructive) {
                if confirmDestructiveActions {
                    showingResetConfirm = true
                } else {
                    Task { await resetAllLocalData() }
                }
            } label: {
                Label("Reset all local data", systemImage: "trash")
            }
        }
    }

    private var diagnosticsSection: some View {
        SwiftUI.Section(header: Text("Diagnostics")) {
            LabeledContent("Habits") { Text("\(store.habits.count)") }
            LabeledContent("Routines") { Text("\(store.routines.count)") }
            LabeledContent("Events") { Text("\(store.events.count)") }
            LabeledContent("Total habit logs") { Text("\(habitLogCount)") }
            LabeledContent("Total routine step logs") { Text("\(routineLogCount)") }
            LabeledContent("Total event logs") { Text("\(eventLogCount)") }
            LabeledContent("Estimated export size") {
                Text(exportSizeString).foregroundStyle(.secondary)
            }

            Button {
                UIPasteboard.general.string = diagnosticsString
                GFSettingsHaptics.success()
                showNotice("Copied", "Diagnostics copied to clipboard.")
            } label: {
                Label("Copy diagnostics", systemImage: "doc.on.doc")
            }
        }
    }

    private var helpSection: some View {
        SwiftUI.Section(header: Text("Help")) {
            Button {
                showingHelp = true
            } label: {
                Label("How GridFlow works", systemImage: "questionmark.circle")
            }

            Button {
                UIPasteboard.general.string = "support@gridflow.local"
                GFSettingsHaptics.selection()
                showNotice("Copied", "Support email copied to clipboard.")
            } label: {
                Label("Copy support email", systemImage: "envelope")
            }
        }
    }

    private var aboutSection: some View {
        SwiftUI.Section(header: Text("About")) {
            LabeledContent("Version") { Text(appVersionString).foregroundStyle(.secondary) }
            LabeledContent("Build") { Text(appBuildString).foregroundStyle(.secondary) }

            Button {
                UIPasteboard.general.string = deviceInfoString
                GFSettingsHaptics.success()
                showNotice("Copied", "Device info copied to clipboard.")
            } label: {
                Label("Copy device info", systemImage: "iphone")
            }
        }
    }

    // MARK: - Done

    private func doneTapped() {
        // Works for modal sheets, navigation pushes, and most presentation contexts.
        dismissView()
        presentationMode.wrappedValue.dismiss()
    }

    // MARK: - Computed

    private var accentColor: Color {
        GFSettingsColor.hex(accentHex) ?? Color.accentColor
    }

    private var habitLogCount: Int {
        store.habits.reduce(0) { $0 + $1.logs.count }
    }

    private var routineLogCount: Int {
        store.routines.reduce(0) { acc, r in
            acc + r.steps.reduce(0) { $0 + $1.logs.count }
        }
    }

    private var eventLogCount: Int {
        store.events.reduce(0) { $0 + $1.logs.count }
    }

    private var exportSizeString: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = (try? encoder.encode(exportFile())) ?? Data()
        return ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
    }

    private var appVersionString: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private var appBuildString: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
    }

    private var deviceInfoString: String {
        let model = UIDevice.current.model
        let system = UIDevice.current.systemName + " " + UIDevice.current.systemVersion
        return "GridFlow \(appVersionString) (\(appBuildString)) • \(model) • \(system)"
    }

    private var diagnosticsString: String {
        """
        GridFlow \(appVersionString) (\(appBuildString))
        Appearance: \(appearanceModeRaw)
        Theme: \(visualThemeRaw)
        Accent: \(accentHex)
        Ads removed: \(monetization.isAdsRemoved)
        Banner unit: \(GFAdsManager.productionBannerAdUnitID)
        Native unit: \(NativeAdConfig.liveUnitID)
        Habits: \(store.habits.count)
        Routines: \(store.routines.count)
        Events: \(store.events.count)
        Habit logs: \(habitLogCount)
        Routine step logs: \(routineLogCount)
        Event logs: \(eventLogCount)
        Export size: \(exportSizeString)
        """
    }

    // MARK: - Export / Import

    private func exportFile() -> GFSettingsExportFile {
        GFSettingsExportFile(
            exportedAt: Date(),
            app: "GridFlow",
            version: 1,
            habits: store.habits,
            routines: store.routines,
            events: store.events
        )
    }

    private func exportFilename() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return "GridFlow-Export-\(df.string(from: Date())).json"
    }

    private func exportAndShare() async {
        do {
            let url = try makeExportFileURL()
            shareURL = url
            showingShareSheet = true
            GFSettingsHaptics.success()
        } catch {
            GFSettingsHaptics.error()
            showNotice("Export Failed", error.localizedDescription)
        }
    }

    private func makeExportFileURL() throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(exportFile())
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appendingPathComponent(exportFilename())
        try data.write(to: url, options: [.atomic])
        return url
    }

    private func handleImportResult(_ result: Result<[URL], Error>) async {
        do {
            let urls = try result.get()
            guard let url = urls.first else { return }

            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            let file: GFSettingsExportFile
            if let wrapped = try? decoder.decode(GFSettingsExportFile.self, from: data) {
                file = wrapped
            } else if let raw = try? decoder.decode(GFSettingsExportFile.RawPayload.self, from: data) {
                file = GFSettingsExportFile(
                    exportedAt: raw.exportedAt ?? Date(),
                    app: raw.app ?? "GridFlow",
                    version: raw.version ?? 1,
                    habits: raw.habits ?? [],
                    routines: raw.routines ?? [],
                    events: raw.events ?? []
                )
            } else {
                throw NSError(domain: "GridFlow.Import", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Could not decode JSON export."
                ])
            }

            let mergeResult = await store.mergeImportedData(
                habits: file.habits,
                routines: file.routines,
                events: file.events
            )

            GFSettingsHaptics.success()
            showNotice(
                "Imported",
                "Imported \(mergeResult.habits) habits, \(mergeResult.routines) routines, and \(mergeResult.events) events."
            )
        } catch {
            GFSettingsHaptics.error()
            showNotice("Import Failed", error.localizedDescription)
        }
    }

    private func resetAllLocalData() async {
        await store.clearAllData()
        GFSettingsHaptics.success()
        showNotice("Reset Complete", "All local data has been deleted.")
    }

    private func purchaseRemoveAds() async {
        do {
            try await monetization.purchaseRemoveAds()
            GFSettingsHaptics.success()
            showNotice("Premium Active", "Ads have been removed.")
        } catch let purchaseError as GFPurchaseError {
            if purchaseError == .userCancelled {
                return
            }
            GFSettingsHaptics.error()
            showNotice("Purchase", purchaseError.localizedDescription)
        } catch {
            GFSettingsHaptics.error()
            showNotice("Purchase", error.localizedDescription)
        }
    }

    private func restorePurchases() async {
        do {
            try await monetization.restorePurchases()
            await monetization.loadProducts()
            GFSettingsHaptics.success()
            if monetization.isAdsRemoved {
                showNotice("Restored", "Your premium purchase is active.")
            } else {
                showNotice("No Purchases", "No eligible premium purchase was found.")
            }
        } catch {
            GFSettingsHaptics.error()
            showNotice("Restore Failed", error.localizedDescription)
        }
    }

    // MARK: - Notifications

    private func syncDailyReminderWithSystem() async {
        let center = UNUserNotificationCenter.current()

        if !dailyReminderEnabled {
            center.removePendingNotificationRequests(withIdentifiers: [GFSettingsNotificationIDs.dailyReminder])
            return
        }

        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                if !granted {
                    dailyReminderEnabled = false
                    showNotice("Notifications", "Permission was not granted.")
                    return
                }
            } catch {
                dailyReminderEnabled = false
                showNotice("Notifications", error.localizedDescription)
                return
            }
        } else if settings.authorizationStatus != .authorized && settings.authorizationStatus != .provisional {
            dailyReminderEnabled = false
            showNotice("Notifications", "Notifications are disabled for GridFlow in system settings.")
            return
        }

        center.removePendingNotificationRequests(withIdentifiers: [GFSettingsNotificationIDs.dailyReminder])

        let content = UNMutableNotificationContent()
        content.title = "Daily check-in"
        content.body = "Log a habit or complete a routine to keep your streak alive."
        content.sound = .default

        let seconds = Int(dailyReminderSeconds).clamped(0...86399)
        let hour = seconds / 3600
        let minute = (seconds % 3600) / 60

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(
            identifier: GFSettingsNotificationIDs.dailyReminder,
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
        } catch {
            dailyReminderEnabled = false
            showNotice("Notifications", "Could not schedule the reminder: \(error.localizedDescription)")
        }
    }

    private func testNotificationNow() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            showNotice("Notifications", "Notifications are not authorized.")
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "GridFlow"
        content.body = "This is a test reminder."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
        let request = UNNotificationRequest(
            identifier: GFSettingsNotificationIDs.testReminder,
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            GFSettingsHaptics.success()
        } catch {
            GFSettingsHaptics.error()
            showNotice("Notifications", error.localizedDescription)
        }
    }

    private func openAppSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Time helpers

    private func dateForSeconds(_ seconds: Double) -> Date {
        let s = Int(seconds).clamped(0...86399)
        let hour = s / 3600
        let minute = (s % 3600) / 60
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }

    private func secondsFromDate(_ date: Date) -> Double {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        let h = comps.hour ?? 0
        let m = comps.minute ?? 0
        return Double(h * 3600 + m * 60)
    }

    // MARK: - Notice

    private func showNotice(_ title: String, _ message: String) {
        noticeTitle = title
        noticeMessage = message
        showingNotice = true
    }
}

// MARK: - Export type

private struct GFSettingsExportFile: Codable, Sendable {
    let exportedAt: Date
    let app: String
    let version: Int
    let habits: [GFHabit]
    let routines: [GFRoutine]
    let events: [GFEvent]

    struct RawPayload: Codable {
        let exportedAt: Date?
        let app: String?
        let version: Int?
        let habits: [GFHabit]?
        let routines: [GFRoutine]?
        let events: [GFEvent]?
    }
}

// MARK: - IDs

private enum GFSettingsNotificationIDs {
    static let dailyReminder = "gf.dailyReminder"
    static let testReminder = "gf.testReminder"
}

// MARK: - Color helpers + Picker (expanded palette)

private enum GFSettingsColor {
    static func hex(_ raw: String) -> Color? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.isEmpty { return nil }
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 else { return nil }

        let rStr = String(s.prefix(2))
        let gStr = String(s.dropFirst(2).prefix(2))
        let bStr = String(s.dropFirst(4).prefix(2))

        guard
            let r = UInt8(rStr, radix: 16),
            let g = UInt8(gStr, radix: 16),
            let b = UInt8(bStr, radix: 16)
        else { return nil }

        return Color(
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0
        )
    }
}

private struct GFSettingsColorPicker: View {
    @Binding var selectedHex: String

    // Expanded palette (24)
    private let palette: [String] = [
        // Blues / Indigos
        "#5B8CFF", "#0EA5E9", "#2563EB", "#1D4ED8", "#4338CA", "#7C3AED",
        // Teals / Greens
        "#14B8A6", "#06D6A0", "#22C55E", "#16A34A", "#84CC16", "#A3E635",
        // Yellows / Oranges
        "#FFD166", "#FBBF24", "#F59E0B", "#FF7A00", "#FB7185", "#F97316",
        // Reds / Pinks / Purples
        "#EF4444", "#DC2626", "#EC4899", "#DB2777", "#A855F7", "#C026D3",
        // Neutrals
        "#111827", "#374151", "#6B7280", "#9CA3AF"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 10), count: 8), spacing: 10) {
                ForEach(palette, id: \.self) { hex in
                    Button {
                        selectedHex = hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(GFSettingsColor.hex(hex) ?? .gray)
                                .frame(width: 26, height: 26)

                            if normalize(selectedHex) == normalize(hex) {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Accent \(hex)")
                }
            }

            HStack(spacing: 10) {
                TextField("#RRGGBB", text: $selectedHex)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.subheadline, design: .monospaced))

                Spacer()

                Circle()
                    .fill(GFSettingsColor.hex(selectedHex) ?? .gray)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 1))

                Button("Normalize") {
                    selectedHex = normalize(selectedHex)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Reset") {
                    selectedHex = "#5B8CFF"
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .onChange(of: selectedHex) { _, newValue in
            if newValue.count > 7 { selectedHex = String(newValue.prefix(7)) }
        }
    }

    private func normalize(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if t.isEmpty { return "#5B8CFF" }
        if !t.hasPrefix("#") { t = "#" + t }
        if t.count > 7 { t = String(t.prefix(7)) }
        return t
    }
}

// MARK: - Share sheet

private struct GFSettingsShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    var applicationActivities: [UIActivity]? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Help sheet

private struct GFSettingsHelpSheet: View {
    let accent: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    card(title: "Habits",
                         body: "Habits are tracked day-by-day. A day is complete when you meet the daily target (or check in). Weekly/monthly goals count how many days you completed within the period.")
                    card(title: "Routines",
                         body: "Routines are checklists. Completing all required steps marks the routine complete for that day.")
                    card(title: "Streaks",
                         body: "A streak is consecutive completed days. If you miss a day, the streak breaks.")
                    card(title: "Appearance",
                         body: "Choose System to follow your device theme. Choose Dark to always use dark mode.")
                    card(title: "Export / Import",
                         body: "Export creates a JSON file you can save anywhere. Import merges by ID: items in the file overwrite local items with the same ID.")
                }
                .padding(16)
            }
            .navigationTitle("How it works")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .tint(accent)
        }
    }

    private func card(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(body).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Haptics

private enum GFSettingsHaptics {
    static func selection() {
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }
    static func success() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.success)
    }
    static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.error)
    }
}

// MARK: - Utilities

private extension Comparable {
    func clamped(_ range: ClosedRange<Self>) -> Self {
        Swift.min(range.upperBound, Swift.max(range.lowerBound, self))
    }
}
