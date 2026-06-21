import Foundation
import SwiftData

/// SwiftData model for a single explicitly-saved clipboard entry.
///
/// Phase 13 adds image blob metadata alongside existing text/URL/file/RTF/HTML
/// fields. Original image Data is NEVER stored in SwiftData — only metadata
/// references to blob files managed by BlobStorageManager.
///
/// This model deliberately has no PDF, collection, tag, or favorite fields.
/// Those can be added in a later phase once the storage surface is proven.
///
/// Persistence is explicit-save only: no clipboard capture writes to disk
/// automatically. A record is created here only when the user explicitly
/// saves an item from the Quick Switcher.
@Model
final class SavedHistoryEntry {

    @Attribute(.unique) var id: UUID
    var capturedAt: Date
    var savedAt: Date
    var plainText: String
    var previewText: String
    var sourceDisplayName: String?
    var sourceBundleIdentifier: String?
    var contentHash: String

    // Phase 9: kind-aware fields
    /// Raw value of ClipboardKind. Optional so that stores created before
    /// Phase 9 (which lack this column) can be opened via CoreData's
    /// lightweight migration — a non-optional attribute cannot be added
    /// to existing rows without a value, which blocks ModelContainer
    /// creation and puts the store in an unavailable state.
    var kindRaw: String?
    /// For url items: the full URL string.
    var urlString: String?
    /// For fileReference items: the file URL string(s), newline-separated
    /// when multiple file references are stored in one entry.
    var fileURLString: String?
    /// For richText items: the RTF data.
    var richTextData: Data?
    /// For richText or html items: the HTML data.
    var htmlData: Data?

    // Phase 13: image blob metadata (no original Data stored in SwiftData)
    /// UUID of the blob in BlobStorageManager.
    var blobIDRaw: String?
    /// Raw ClipboardKind value for the blob type ("image").
    var blobKindRaw: String?
    /// UTI of the blob (e.g. "public.png").
    var blobUTI: String?
    /// Byte count of the blob file.
    var blobByteCount: Int?
    /// SHA-256 hash of the blob data.
    var blobSHA256: String?
    /// Relative path of the blob file within Blobs/ directory.
    var blobRelativePath: String?
    /// Relative path of the thumbnail file, if available.
    var thumbnailRelativePath: String?
    /// Image width in pixels, if available.
    var imageWidth: Int?
    /// Image height in pixels, if available.
    var imageHeight: Int?
    /// Phase 14: page count for PDF entries, if available.
    var pdfPageCount: Int?

    /// Convenience: split fileURLString into individual file URL strings.
    /// Returns an empty array when fileURLString is nil.
    var fileURLStrings: [String] {
        guard let raw = fileURLString, !raw.isEmpty else { return [] }
        return raw.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Convenience: all filenames extracted from file URL strings.
    var fileNames: [String] {
        fileURLStrings.compactMap { urlStr in
            guard let url = URL(string: urlStr), url.isFileURL else { return nil }
            let name = url.lastPathComponent
            return name.isEmpty ? nil : name
        }
    }

    /// Computed kind — falls back to .plainText for existing pre-Phase-9
    /// entries whose kindRaw is nil (migrated from a schema without the column).
    var kind: ClipboardKind {
        ClipboardKind(rawValue: kindRaw ?? ClipboardKind.plainText.rawValue) ?? .plainText
    }

    /// Icon name for the entry kind (SF Symbol).
    var iconName: String {
        switch kind {
        case .url:          return "link"
        case .fileReference: return "doc"
        case .richText:     return "doc.richtext"
        case .html:         return "doc.richtext"
        case .image:        return "photo"
        case .pdf:          return "doc.richtext"
        default:            return "text.alignleft"
        }
    }

    init(
        id: UUID = UUID(),
        capturedAt: Date,
        savedAt: Date = Date(),
        plainText: String,
        previewText: String,
        sourceDisplayName: String? = nil,
        sourceBundleIdentifier: String? = nil,
        contentHash: String,
        kindRaw: String? = ClipboardKind.plainText.rawValue,
        urlString: String? = nil,
        fileURLString: String? = nil,
        richTextData: Data? = nil,
        htmlData: Data? = nil,
        blobIDRaw: String? = nil,
        blobKindRaw: String? = nil,
        blobUTI: String? = nil,
        blobByteCount: Int? = nil,
        blobSHA256: String? = nil,
        blobRelativePath: String? = nil,
        thumbnailRelativePath: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        pdfPageCount: Int? = nil
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.savedAt = savedAt
        self.plainText = plainText
        self.previewText = previewText
        self.sourceDisplayName = sourceDisplayName
        self.sourceBundleIdentifier = sourceBundleIdentifier
        self.contentHash = contentHash
        self.kindRaw = kindRaw
        self.urlString = urlString
        self.fileURLString = fileURLString
        self.richTextData = richTextData
        self.htmlData = htmlData
        self.blobIDRaw = blobIDRaw
        self.blobKindRaw = blobKindRaw
        self.blobUTI = blobUTI
        self.blobByteCount = blobByteCount
        self.blobSHA256 = blobSHA256
        self.blobRelativePath = blobRelativePath
        self.thumbnailRelativePath = thumbnailRelativePath
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.pdfPageCount = pdfPageCount
    }
}
