import Foundation

/// Size caps and limits for PDF clipboard capture.
///
/// Follows the same pattern as ImageCaptureLimits.
/// PDFs are often larger than images, so session/saved caps are set to 25 MB.
enum PDFCaptureLimits {
    /// Maximum PDF data size accepted into the current session.
    /// PDFs exceeding this limit are skipped (with diagnostics).
    /// If plain text is also available on the pasteboard, that is captured instead.
    /// 25 MB covers most typical PDFs while preventing memory pressure.
    static let maxSessionPDFBytes: Int = 25 * 1024 * 1024

    /// Maximum PDF data size accepted for explicit save.
    /// PDFs exceeding this limit are rejected with a user-facing error.
    /// 25 MB is generous but prevents accidental multi-hundred-MB saves.
    static let maxSavedPDFBytes: Int = 25 * 1024 * 1024

    /// Maximum dimension (width or height) for PDF thumbnail generation.
    /// Aspect ratio is preserved; the longer side is capped at this value.
    static let maxThumbnailDimension: Int = 256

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
