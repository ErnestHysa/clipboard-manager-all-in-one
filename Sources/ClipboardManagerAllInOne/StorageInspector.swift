import Foundation

/// Storage warning level for UI display.
/// Advisory only — no automatic deletion occurs.
enum StorageWarningLevel: Equatable {
    case normal
    case warning(String)
    case critical(String)
}

/// Rich breakdown of saved storage for the storage dashboard.
///
/// Phase 15: provides counts by kind, blob breakdown, orphan/missing counts,
/// and warning level for the Preferences storage dashboard.
struct StorageBreakdownSnapshot: Equatable {
    let savedItemCount: Int
    let savedTextLikeCount: Int
    let savedImageCount: Int
    let savedPDFCount: Int

    let swiftDataStoreBytes: Int64
    let blobDirectoryBytes: Int64
    let imageBlobBytes: Int64
    let pdfBlobBytes: Int64
    let thumbnailBytes: Int64
    let orphanBlobBytes: Int64

    let missingBlobCount: Int
    let orphanBlobCount: Int
    let totalSavedBytes: Int64
    let warningLevel: StorageWarningLevel

    let formattedSwiftDataStore: String
    let formattedBlobDirectory: String
    let formattedImageBlobs: String
    let formattedPDFBlobs: String
    let formattedThumbnails: String
    let formattedOrphanBlobs: String
    let formattedTotal: String
}

/// Snapshot of saved-history storage state for UI display.
///
/// All fields are pre-computed so the struct is safe to pass across the main
/// actor without additional file-system access.
///
/// Phase 13: includes blob directory size alongside SwiftData store size.
struct StorageStatus: Equatable {
    let applicationSupportURL: URL
    let savedHistoryStoreURL: URL
    let savedHistoryStoreExists: Bool
    let savedHistorySizeBytes: Int64
    let formattedSavedHistorySize: String
    /// Phase 13: blob directory size in bytes.
    let blobDirectorySizeBytes: Int64
    let formattedBlobDirectorySize: String
    /// Phase 13: combined total (store + blobs).
    let totalStorageSizeBytes: Int64
    let formattedTotalStorageSize: String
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
    /// Skips symbolic-link directories and files that resolve outside the
    /// base directory.
    static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return 0 }

        var total: Int64 = 0
        if let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isSymbolicLinkKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                // Skip symbolic-link directories so the enumerator does not
                // descend outside the base directory.
                if let values = try? fileURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
                   values.isSymbolicLink == true,
                   values.isDirectory == true {
                    enumerator.skipDescendants()
                    continue
                }
                // Resolve symlinks and verify the resolved path stays inside
                // the base directory. Skip any file that resolves outside.
                let resolvedURL = fileURL.resolvingSymlinksInPath()
                guard resolvedURL.path.hasPrefix(url.path) else {
                    continue
                }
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

        // Phase 13: blob directory sizing
        let blobURL = applicationSupportURL.appendingPathComponent("Blobs", isDirectory: true)
        let blobSize = directorySize(at: blobURL)
        let totalSize = size + blobSize

        return StorageStatus(
            applicationSupportURL: applicationSupportURL,
            savedHistoryStoreURL: storeURL,
            savedHistoryStoreExists: exists,
            savedHistorySizeBytes: size,
            formattedSavedHistorySize: formatBytes(size),
            blobDirectorySizeBytes: blobSize,
            formattedBlobDirectorySize: formatBytes(blobSize),
            totalStorageSizeBytes: totalSize,
            formattedTotalStorageSize: formatBytes(totalSize)
        )
    }

    // MARK: - Breakdown Snapshot (Phase 15)

    /// Build a rich storage breakdown from saved entries and blob state.
    ///
    /// - Parameters:
    ///   - entries: All saved history entries.
    ///   - integrity: Optional blob integrity report (if nil, no orphan/missing info).
    ///   - applicationSupportURL: The Application Support directory.
    ///   - storeFileName: SwiftData store file name.
    ///   - warningBytes: Blob byte threshold for warning level (default 250 MB).
    ///   - criticalBytes: Blob byte threshold for critical level (default 1 GB).
    /// - Returns: A StorageBreakdownSnapshot for the dashboard.
    static func breakdown(
        entries: [SavedHistoryEntry],
        integrity: BlobIntegrityReport?,
        applicationSupportURL: URL,
        storeFileName: String = "SavedHistory.store",
        warningBytes: Int64 = 262_144_000,
        criticalBytes: Int64 = 1_073_741_824
    ) -> StorageBreakdownSnapshot {
        let storeURL = applicationSupportURL.appendingPathComponent(storeFileName)
        let blobURL = applicationSupportURL.appendingPathComponent("Blobs", isDirectory: true)

        // Count by kind
        var textLike = 0
        var imageCount = 0
        var pdfCount = 0
        for entry in entries {
            switch entry.kind {
            case .image: imageCount += 1
            case .pdf:   pdfCount += 1
            default:     textLike += 1
            }
        }

        // Sizes
        let storeBytes = fileSize(at: storeURL)
        let blobDirBytes = directorySize(at: blobURL)

        // Image vs PDF blob bytes by summing entry blobByteCount
        var imgBytes: Int64 = 0
        var pBytes: Int64 = 0
        var thumbBytes: Int64 = 0
        for entry in entries {
            let size = Int64(entry.blobByteCount ?? 0)
            switch entry.kind {
            case .image: imgBytes += size
            case .pdf:   pBytes += size
            default:     break
            }
            // Estimate thumbnail size
            if entry.thumbnailRelativePath != nil {
                let thumbURL = blobURL.appendingPathComponent(entry.thumbnailRelativePath!)
                thumbBytes += fileSize(at: thumbURL)
            }
        }

        let orphanBytes = integrity?.orphanBytes ?? 0
        let missingCount = integrity?.missingBlobPaths.count ?? 0
        let orphanCount = integrity?.orphanBlobPaths.count ?? 0

        let totalBytes = storeBytes + blobDirBytes

        // Warning level
        let warningLevel: StorageWarningLevel
        if blobDirBytes >= criticalBytes {
            warningLevel = .critical("Saved blob storage exceeds \(formatBytes(criticalBytes)). Consider reviewing and cleaning up saved items.")
        } else if blobDirBytes >= warningBytes {
            warningLevel = .warning("Saved images/PDFs are using significant disk space (\(formatBytes(blobDirBytes))).")
        } else if orphanCount > 0 {
            warningLevel = .warning("Unused blob files were found (\(orphanCount), \(formatBytes(orphanBytes))). You can clean them up.")
        } else if missingCount > 0 {
            warningLevel = .warning("Some saved items (\(missingCount)) are missing their backing files.")
        } else {
            warningLevel = .normal
        }

        return StorageBreakdownSnapshot(
            savedItemCount: entries.count,
            savedTextLikeCount: textLike,
            savedImageCount: imageCount,
            savedPDFCount: pdfCount,
            swiftDataStoreBytes: storeBytes,
            blobDirectoryBytes: blobDirBytes,
            imageBlobBytes: imgBytes,
            pdfBlobBytes: pBytes,
            thumbnailBytes: thumbBytes,
            orphanBlobBytes: orphanBytes,
            missingBlobCount: missingCount,
            orphanBlobCount: orphanCount,
            totalSavedBytes: totalBytes,
            warningLevel: warningLevel,
            formattedSwiftDataStore: formatBytes(storeBytes),
            formattedBlobDirectory: formatBytes(blobDirBytes),
            formattedImageBlobs: formatBytes(imgBytes),
            formattedPDFBlobs: formatBytes(pBytes),
            formattedThumbnails: formatBytes(thumbBytes),
            formattedOrphanBlobs: formatBytes(orphanBytes),
            formattedTotal: formatBytes(totalBytes)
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
