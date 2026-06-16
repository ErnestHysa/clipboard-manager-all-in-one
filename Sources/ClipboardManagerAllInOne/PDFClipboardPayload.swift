import Foundation

/// Lightweight PDF payload model for session memory.
///
/// Session entries may hold `originalData` in memory (subject to session cap).
/// Saved history does NOT store `originalData` inside SwiftData — blob files
/// are stored separately and SwiftData holds only metadata.
///
/// No OCR. No text extraction. No embedded resource inspection.
/// PDFKit is used only for thumbnail generation and page count.
struct PDFClipboardPayload: Codable, Equatable, Sendable {
    /// The pasteboard type used to read the PDF data (e.g. "com.adobe.pdf").
    let pasteboardType: String

    /// Byte count of the original PDF data.
    let byteCount: Int

    /// The original PDF data. Held in memory for session entries.
    /// Not persisted to SwiftData for saved entries — saved history uses
    /// BlobStorageManager instead.
    let originalData: Data

    /// PNG-encoded thumbnail data (max 256px dimension, aspect-ratio preserved).
    /// Generated on capture via PDFThumbnailer from the first page.
    /// Used for UI preview in Quick Switcher rows and Saved History.
    let thumbnailPNGData: Data?

    /// Page count from PDFKit, or nil if the PDF is invalid or PDFKit is unavailable.
    let pageCount: Int?

    init(
        pasteboardType: String,
        byteCount: Int,
        originalData: Data,
        thumbnailPNGData: Data? = nil,
        pageCount: Int? = nil
    ) {
        self.pasteboardType = pasteboardType
        self.byteCount = byteCount
        self.originalData = originalData
        self.thumbnailPNGData = thumbnailPNGData
        self.pageCount = pageCount
    }

    /// Human-readable size string, e.g. "245 KB".
    var formattedSize: String {
        PDFCaptureLimits.formatBytes(byteCount)
    }

    /// Human-readable page count string, e.g. "3 pages".
    var pageCountString: String? {
        guard let pages = pageCount, pages > 0 else { return nil }
        return pages == 1 ? "1 page" : "\(pages) pages"
    }
}
