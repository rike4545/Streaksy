import Foundation

enum GFShared {
    static let appGroupID = "group.com.bryan.gridflow"
    static let storeFilename = "gridflow_store.json"
    static let snapshotFilename = "gridflow_snapshot.json"

    static func containerURLFallbackOK() -> URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return url
        }

        if let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return documentsURL
        }

        return URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    static func storeURL() -> URL {
        containerURLFallbackOK().appendingPathComponent(storeFilename)
    }

    static func snapshotURL() -> URL {
        containerURLFallbackOK().appendingPathComponent(snapshotFilename)
    }
}
