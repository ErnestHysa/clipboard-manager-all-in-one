import Foundation

/// Lightweight image payload model for session memory.
///
/// Session entries may hold `originalData` in memory (subject to session cap).
/// Saved history does NOT store `originalData` inside SwiftData — blob files
/// are stored separately and SwiftData holds only metadata.
///
/// No EXIF extraction beyond dimensions is performed. No OCR. No network.
struct ImageClipboardPayload: Codable, Equatable, Sendable {
    /// Preferred UTI of the image (e.g. "public.png", "public.tiff", "public.jpeg").
    let preferredUTI: String

    /// Byte count of the original image data.
    let byteCount: Int

    /// Image width in pixels, if available from NSImage.
    let width: Int?

    /// Image height in pixels, if available from NSImage.
    let height: Int?

    /// The original image data. Held in memory for session entries.
    /// Not persisted to SwiftData for saved entries — saved history uses
    /// BlobStorageManager instead.
    let originalData: Data

    /// PNG-encoded thumbnail data (max 256px dimension, aspect-ratio preserved).
    /// Generated on capture via ImageThumbnailer. Used for UI preview in
    /// Quick Switcher rows and Saved History.
    let thumbnailPNGData: Data?

    init(
        preferredUTI: String,
        byteCount: Int,
        width: Int? = nil,
        height: Int? = nil,
        originalData: Data,
        thumbnailPNGData: Data? = nil
    ) {
        self.preferredUTI = preferredUTI
        self.byteCount = byteCount
        self.width = width
        self.height = height
        self.originalData = originalData
        self.thumbnailPNGData = thumbnailPNGData
    }

    /// Human-readable dimensions string, e.g. "800×600".
    var dimensionsString: String? {
        guard let w = width, let h = height else { return nil }
        return "\(w)×\(h)"
    }
}
