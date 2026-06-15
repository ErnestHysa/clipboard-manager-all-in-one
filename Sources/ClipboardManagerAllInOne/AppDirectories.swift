import Foundation

/// Centralized directory management for app data locations.
///
/// Uses the bundle identifier (not display name) for directory paths,
/// per the architecture spec.
///
/// Layout:
/// ```
/// ~/Library/Application Support/com.local.clipboard-manager-all-in-one/
///   Blobs/                  (saved history blobs — not used in MVP)
///
/// ~/Library/Caches/com.local.clipboard-manager-all-in-one/
///   SessionBlobs/            (temporary session blobs — not used in MVP)
/// ```
@MainActor
final class AppDirectories {

    static let shared = AppDirectories()

    let bundleIdentifier: String

    init(bundleIdentifier: String = "com.local.clipboard-manager-all-in-one") {
        self.bundleIdentifier = bundleIdentifier
    }

    // MARK: - Application Support

    var applicationSupportURL: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent(bundleIdentifier, isDirectory: true)
    }

    var savedBlobsURL: URL {
        applicationSupportURL.appendingPathComponent("Blobs", isDirectory: true)
    }

    /// SwiftData persistent store for saved clipboard history.
    /// Phase 6 is text-only — no blobs are written here.
    var persistentStoreURL: URL {
        applicationSupportURL.appendingPathComponent("SavedHistory.store", isDirectory: false)
    }

    // MARK: - Caches

    var cachesURL: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Caches")
        return base.appendingPathComponent(bundleIdentifier, isDirectory: true)
    }

    var sessionBlobsURL: URL {
        cachesURL.appendingPathComponent("SessionBlobs", isDirectory: true)
    }

    // MARK: - Creation

    func createAll() {
        let fm = FileManager.default
        for url in [applicationSupportURL, savedBlobsURL, cachesURL, sessionBlobsURL] {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        // Exclude caches from Time Machine backups
        try? (cachesURL as NSURL).setResourceValue(true, forKey: .isExcludedFromBackupKey)
    }
}
