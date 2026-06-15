import Foundation

/// Snapshot of saved-history storage state for UI display.
///
/// All fields are pre-computed so the struct is safe to pass across the main
/// actor without additional file-system access.
struct StorageStatus: Equatable {
    let applicationSupportURL: URL
    let savedHistoryStoreURL: URL
    let savedHistoryStoreExists: Bool
    let savedHistorySizeBytes: Int64
    let formattedSavedHistorySize: String
}

/// Pure-logic storage inspection utilities.
///
/// Functions take explicit URLs so tests can point at temporary directories
/// without touching real Application Support. No function throws — missing
/// paths return size 0 and exists false.
enum StorageInspector {

    // MARK: - Byte Formatting

    /// Format an integer byte count into a human-readable string.
    ///
    /// - 0 → "0 B"
    /// - 512 → "512 B"
    /// - 1024 → "1.0 KB"
    /// - 1_048_576 → "1.0 MB"
    static func formatBytes(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 B" }

        let units = ["B", "KB", "MB", "GB", "TB"]
        var size = Double(bytes)
        var unitIndex = 0

        while size >= 1024 && unitIndex < units.count - 1 {
            size /= 1024
            unitIndex += 1
        }

        if unitIndex == 0 {
            return "\(bytes) B"
        }
        return String(format: "%.1f %@", size, units[unitIndex])
    }

    // MARK: - File / Directory Sizing

    /// Return the size of a single file in bytes, or 0 if it does not exist.
    static func fileSize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return 0 }
        let attrs = try? fm.attributesOfItem(atPath: url.path)
        return Int64(attrs?[.size] as? UInt ?? 0)
    }

    /// Return the total size of a directory tree in bytes, or 0 if missing.
    static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return 0 }

        var total: Int64 = 0
        if let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let size = values.fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }

    // MARK: - Status Snapshot

    /// Build a StorageStatus from an Application Support URL and store file name.
    /// Non-throwing: returns size 0 and exists false for missing paths.
    static func status(
        applicationSupportURL: URL,
        storeFileName: String = "SavedHistory.store"
    ) -> StorageStatus {
        let storeURL = applicationSupportURL.appendingPathComponent(storeFileName)
        let exists = FileManager.default.fileExists(atPath: storeURL.path)
        let size = fileSize(at: storeURL)

        return StorageStatus(
            applicationSupportURL: applicationSupportURL,
            savedHistoryStoreURL: storeURL,
            savedHistoryStoreExists: exists,
            savedHistorySizeBytes: size,
            formattedSavedHistorySize: formatBytes(size)
        )
    }

    /// Convenience for production: reads from the shared AppDirectories.
    @MainActor
    static func currentStatus(
        directories: AppDirectories = .shared
    ) -> StorageStatus {
        status(applicationSupportURL: directories.applicationSupportURL)
    }
}
