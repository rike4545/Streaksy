import Foundation

@MainActor
final class GFFileStore {
    static let shared = GFFileStore()

    private init() {}

    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    func loadStore() throws -> GFStoreState {
        let url = GFShared.storeURL()
        guard FileManager.default.fileExists(atPath: url.path) else {
            return GFStoreState.seeded()
        }

        let data = try Data(contentsOf: url)
        return try decoder.decode(GFStoreState.self, from: data)
    }

    /// Copies an existing but unreadable store file to a timestamped sibling so
    /// that re-seeding never destroys the user's data. No-op if there is no file.
    func preserveUnreadableStore() throws {
        let url = GFShared.storeURL()
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
        let backupURL = url.deletingLastPathComponent()
            .appendingPathComponent("gridflow_store.unreadable-\(stamp).json")
        try FileManager.default.copyItem(at: url, to: backupURL)
    }

    func saveStore(_ state: GFStoreState) throws {
        let url = GFShared.storeURL()
        let data = try encoder.encode(state)
        try atomicWrite(data, to: url)
    }

    func loadSnapshot() throws -> GFWidgetSnapshot {
        let url = GFShared.snapshotURL()
        guard FileManager.default.fileExists(atPath: url.path) else {
            return GFWidgetSnapshot(generatedAt: Date(), focus: [])
        }

        let data = try Data(contentsOf: url)
        return try decoder.decode(GFWidgetSnapshot.self, from: data)
    }

    func saveSnapshot(_ snapshot: GFWidgetSnapshot) throws {
        let url = GFShared.snapshotURL()
        let data = try encoder.encode(snapshot)
        try atomicWrite(data, to: url)
    }

    private func atomicWrite(_ data: Data, to url: URL) throws {
        let directoryURL = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let temporaryURL = directoryURL
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("tmp")

        try data.write(to: temporaryURL, options: [.atomic])

        if FileManager.default.fileExists(atPath: url.path) {
            _ = try? FileManager.default.replaceItemAt(url, withItemAt: temporaryURL)
        } else {
            try FileManager.default.moveItem(at: temporaryURL, to: url)
        }
    }
}
