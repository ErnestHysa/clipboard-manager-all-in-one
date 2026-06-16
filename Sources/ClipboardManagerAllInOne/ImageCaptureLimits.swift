import Foundation

/// Size caps and limits for image clipboard capture.
///
/// These are conservative defaults that handle real-world screenshots
/// and photos while preventing memory pressure and disk bloat.
enum ImageCaptureLimits {
    /// Maximum image data size accepted into the current session.
    /// Images exceeding this limit are skipped (with diagnostics).
    /// If plain text is also available on the pasteboard, that is captured instead.
    /// 10 MB covers most screenshots and small photos.
    static let maxSessionImageBytes: Int = 10 * 1024 * 1024

    /// Maximum image data size accepted for explicit save.
    /// Images exceeding this limit are rejected with a user-facing error.
    /// 25 MB is generous but prevents accidental multi-hundred-MB saves.
    static let maxSavedImageBytes: Int = 25 * 1024 * 1024

    /// Maximum dimension (width or height) for thumbnail generation.
    /// Aspect ratio is preserved; the longer side is capped at this value.
    static let maxThumbnailDimension: Int = 256

    /// Warning threshold for total saved blob storage.
    /// When the Blobs/ directory exceeds this size, a non-blocking warning
    /// is shown in Preferences and Saved History footer.
    static let savedBlobWarningBytes: Int = 250 * 1024 * 1024

    // MARK: - Formatting

    /// Format a byte count into a human-readable string (e.g. "10 MB", "256 KB").
    static func formatBytes(_ bytes: Int) -> String {
        guard bytes > 0 else { return "0 B" }
        let units = ["B", "KB", "MB", "GB"]
        var size = Double(bytes)
        var unitIndex = 0
        while size >= 1024 && unitIndex < units.count - 1 {
            size /= 1024
            unitIndex += 1
        }
        if unitIndex == 0 {
            return "\(bytes) B"
        }
        return String(format: "%.0f %@", size, units[unitIndex])
    }
}
