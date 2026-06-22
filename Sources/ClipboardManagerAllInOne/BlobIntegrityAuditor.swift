import Foundation

/// Report from a blob integrity audit comparing SwiftData saved records
/// against files in the Blobs/ directory.
///
/// `Sendable` (Phase 19): all members are value types of `Sendable` elements,
/// so the report can be handed across actor boundaries (e.g. off the main
/// actor for a background audit) without wrapping.
struct BlobIntegrityReport: Equatable, Sendable {
    /// Relative paths of blob files referenced by saved records.
    let referencedBlobPaths: Set<String>
    /// Relative paths of thumbnail files referenced by saved records.
    let referencedThumbnailPaths: Set<String>
    /// Blob relative paths referenced by saved records where the file does not exist.
    let missingBlobPaths: [String]
    /// Blob files in the Blobs/ directory not referenced by any saved record.
    let orphanBlobPaths: [String]
    /// Relative paths that look unsafe (contain "..", absolute paths, etc.).
    let invalidRelativePaths: [String]
    /// Total byte size of orphan blob files.
    let orphanBytes: Int64
    /// When the audit was performed.
    let checkedAt: Date

    /// Total number of saved records examined.
    let totalSavedRecords: Int
    /// Total number of blob files in the Blobs/ directory.
    let totalBlobFiles: Int
}

/// Result of an orphan blob cleanup operation.
///
/// `Sendable` (Phase 19): see `BlobIntegrityReport`.
struct BlobCleanupResult: Equatable, Sendable {
    /// Number of orphan blob files successfully deleted.
    let deletedCount: Int
    /// Total bytes freed by deleted orphan blobs.
    let deletedBytes: Int64
    /// Paths that could not be deleted (and the error reason).
    let failedPaths: [String]
}

/// Audits blob file integrity by comparing SwiftData saved records with
/// files in the Blobs/ directory.
///
/// Rules:
/// - Do not delete anything during audit.
/// - Do not inspect image/PDF contents.
/// - Do not OCR.
/// - Do not read files beyond metadata/size.
/// - Only operate inside Application Support/Blobs.
/// - Treat invalid relative paths (containing "..", starting with "/") as
///   suspicious and do not follow them.
@MainActor
enum BlobIntegrityAuditor {

    // MARK: - Audit

    /// Run an integrity audit comparing saved records against blob files.
    ///
    /// - Parameters:
    ///   - entries: All saved history entries.
    ///   - blobsDirectoryURL: The Blobs/ directory.
    /// - Returns: A report describing the integrity state.
    static func audit(
        entries: [SavedHistoryEntry],
        blobsDirectoryURL: URL
    ) -> BlobIntegrityReport {
        let fm = FileManager.default
        let now = Date()

        // Collect all referenced relative paths from saved entries.
        var referencedBlobs = Set<String>()
        var referencedThumbnails = Set<String>()
        var invalidPaths: [String] = []

        for entry in entries {
            if let path = entry.blobRelativePath {
                if isUnsafePath(path) {
                    invalidPaths.append(path)
                } else {
                    referencedBlobs.insert(path)
                }
            }
            if let path = entry.thumbnailRelativePath {
                if isUnsafePath(path) {
                    invalidPaths.append(path)
                } else {
                    referencedThumbnails.insert(path)
                }
            }
        }

        // Check which referenced blobs are missing.
        var missingBlobs: [String] = []
        for path in referencedBlobs {
            let url = blobsDirectoryURL.appendingPathComponent(path)
            if !fm.fileExists(atPath: url.path) {
                missingBlobs.append(path)
            }
        }

        // Enumerate all files in the Blobs/ directory.
        // Safety: skip symbolic links that point outside Blobs/, and skip
        // symbolic-link directories that would cause the enumerator to
        // descend outside the storage root.
        var allBlobFiles: [String] = []
        if fm.fileExists(atPath: blobsDirectoryURL.path) {
            if let enumerator = fm.enumerator(
                at: blobsDirectoryURL,
                includingPropertiesForKeys: [.fileSizeKey, .isSymbolicLinkKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) {
                for case let fileURL as URL in enumerator {
                    // Skip symbolic-link directories so the enumerator does not
                    // descend outside the blob storage root.
                    if let values = try? fileURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
                       values.isSymbolicLink == true,
                       values.isDirectory == true {
                        enumerator.skipDescendants()
                        continue
                    }
                    // Resolve symlinks and verify the resolved path stays inside
                    // the blobs directory. Skip any file that resolves outside.
                    let resolvedURL = fileURL.resolvingSymlinksInPath()
                    guard resolvedURL.path.hasPrefix(blobsDirectoryURL.path) else {
                        continue
                    }
                    let relative = fileURL.lastPathComponent
                    guard !relative.isEmpty else { continue }
                    allBlobFiles.append(relative)
                }
            }
        }

        // Orphan = file in Blobs/ not referenced by any saved record.
        let allReferenced = referencedBlobs.union(referencedThumbnails)
        var orphanPaths: [String] = []
        var orphanBytes: Int64 = 0
        for file in allBlobFiles {
            if !allReferenced.contains(file) {
                orphanPaths.append(file)
                let fileURL = blobsDirectoryURL.appendingPathComponent(file)
                if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let size = values.fileSize {
                    orphanBytes += Int64(size)
                }
            }
        }

        // **Phase 19 — dead-code purge.** A previous loop here re-checked
        // each referenced thumbnail's existence with `_ = fm.fileExists(...)`
        // and discarded the result — pure dead work. Thumbnail missing-blob
        // reporting is not wired into the report (the struct has no field for
        // it), so the loop was removed rather than wired to an unused output.

        return BlobIntegrityReport(
            referencedBlobPaths: referencedBlobs,
            referencedThumbnailPaths: referencedThumbnails,
            missingBlobPaths: missingBlobs,
            orphanBlobPaths: orphanPaths.sorted(),
            invalidRelativePaths: invalidPaths,
            orphanBytes: orphanBytes,
            checkedAt: now,
            totalSavedRecords: entries.count,
            totalBlobFiles: allBlobFiles.count
        )
    }

    // MARK: - Cleanup

    /// Delete orphan blob files identified by an audit report.
    ///
    /// Rules:
    /// - Only delete files inside the blobs directory.
    /// - Only delete files listed as orphan by the audit.
    /// - Do not follow symlinks outside the blob directory.
    /// - Never delete referenced blobs.
    /// - Return deleted count, deleted bytes, failed paths.
    /// - Failure is non-fatal.
    /// - No secure deletion claim.
    ///
    /// - Parameters:
    ///   - report: The audit report identifying orphan files.
    ///   - blobsDirectoryURL: The Blobs/ directory.
    /// - Returns: A cleanup result describing what was deleted.
    static func deleteOrphanBlobs(
        report: BlobIntegrityReport,
        blobsDirectoryURL: URL
    ) -> BlobCleanupResult {
        let fm = FileManager.default
        var deletedCount = 0
        var deletedBytes: Int64 = 0
        var failedPaths: [String] = []

        for path in report.orphanBlobPaths {
            // Safety: re-check the path is not referenced.
            guard !report.referencedBlobPaths.contains(path) else { continue }
            guard !report.referencedThumbnailPaths.contains(path) else { continue }
            guard !isUnsafePath(path) else {
                failedPaths.append(path)
                continue
            }

            let fileURL = blobsDirectoryURL.appendingPathComponent(path)

            // Resolve symlinks and verify the resolved path is still inside Blobs/.
            let resolvedURL = fileURL.resolvingSymlinksInPath()
            guard resolvedURL.path.hasPrefix(blobsDirectoryURL.path) else {
                // Symlink pointed outside Blobs/ — do not delete.
                failedPaths.append(path)
                continue
            }

            // Get size before deletion for reporting.
            let size: Int64
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let s = values.fileSize {
                size = Int64(s)
            } else {
                size = 0
            }

            do {
                try fm.removeItem(at: fileURL)
                deletedCount += 1
                deletedBytes += size
            } catch {
                failedPaths.append(path)
            }
        }

        return BlobCleanupResult(
            deletedCount: deletedCount,
            deletedBytes: deletedBytes,
            failedPaths: failedPaths
        )
    }

    // MARK: - Helpers

    /// Returns true if a relative path is unsafe — contains "..", starts with
    /// "/", or contains other path traversal markers.
    static func isUnsafePath(_ relativePath: String) -> Bool {
        // Absolute paths are unsafe as "relative" paths.
        if relativePath.hasPrefix("/") { return true }
        // Path traversal.
        if relativePath.contains("..") { return true }
        // Empty path is unsafe.
        if relativePath.isEmpty { return true }
        // Must be a simple filename — no directory separators.
        if relativePath.contains("/") { return true }
        return false
    }

    // MARK: - Summary

    /// Produce a human-readable summary of the audit report.
    static func summarize(_ report: BlobIntegrityReport) -> String {
        var lines: [String] = []
        lines.append("Blob Integrity Audit — \(report.checkedAt.formatted())")
        lines.append("")
        lines.append("Saved records: \(report.totalSavedRecords)")
        lines.append("Blob files on disk: \(report.totalBlobFiles)")
        lines.append("Referenced blob paths: \(report.referencedBlobPaths.count)")
        lines.append("Referenced thumbnail paths: \(report.referencedThumbnailPaths.count)")
        lines.append("")

        if !report.missingBlobPaths.isEmpty {
            lines.append("⚠️ Missing blobs (\(report.missingBlobPaths.count)):")
            for path in report.missingBlobPaths {
                lines.append("  - \(path)")
            }
            lines.append("")
        } else {
            lines.append("✅ No missing blobs.")
            lines.append("")
        }

        if !report.orphanBlobPaths.isEmpty {
            let formattedBytes = StorageInspector.formatBytes(report.orphanBytes)
            lines.append("🗑 Orphan blobs (\(report.orphanBlobPaths.count), \(formattedBytes)):")
            for path in report.orphanBlobPaths {
                lines.append("  - \(path)")
            }
            lines.append("")
        } else {
            lines.append("✅ No orphan blobs.")
            lines.append("")
        }

        if !report.invalidRelativePaths.isEmpty {
            lines.append("🚫 Invalid relative paths (\(report.invalidRelativePaths.count)):")
            for path in report.invalidRelativePaths {
                lines.append("  - \(path)")
            }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
