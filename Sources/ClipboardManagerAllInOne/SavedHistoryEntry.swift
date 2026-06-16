import Foundation
import SwiftData

/// SwiftData model for a single explicitly-saved clipboard entry.
///
/// Phase 10 adds rich text and HTML data alongside plain text.
/// This model deliberately has no blob, image, PDF, collection, tag,
/// or favorite fields. Those can be added in a later phase once the
/// storage surface is proven.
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
    /// Raw value of ClipboardKind. Defaults to "plainText" for existing
    /// entries so no migration is needed.
    var kindRaw: String
    /// For url items: the full URL string.
    var urlString: String?
    /// For fileReference items: the file URL string(s), newline-separated
    /// when multiple file references are stored in one entry.
    var fileURLString: String?
    /// For richText items: the RTF data.
    var richTextData: Data?
    /// For richText or html items: the HTML data.
    var htmlData: Data?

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
    /// entries that lack a kindRaw value.
    var kind: ClipboardKind {
        ClipboardKind(rawValue: kindRaw) ?? .plainText
    }

    /// Icon name for the entry kind (SF Symbol).
    var iconName: String {
        switch kind {
        case .url:          return "link"
        case .fileReference: return "doc"
        case .richText:     return "doc.richtext"
        case .html:         return "doc.richtext"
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
        kindRaw: String = ClipboardKind.plainText.rawValue,
        urlString: String? = nil,
        fileURLString: String? = nil,
        richTextData: Data? = nil,
        htmlData: Data? = nil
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
    }
}
