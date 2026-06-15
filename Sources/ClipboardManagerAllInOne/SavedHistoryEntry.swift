import Foundation
import SwiftData

/// SwiftData model for a single explicitly-saved clipboard text entry.
///
/// Phase 6 is text-only. This model deliberately has no blob, image, PDF,
/// rich text, HTML, collection, tag, or favorite fields. Those can be added
/// in a later phase once the storage surface is proven.
///
/// Persistence is explicit-save only: no clipboard capture writes to disk
/// automatically. A record is created here only when the user explicitly
/// saves an item from the Quick Switcher or (in future) the management window.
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

    init(
        id: UUID = UUID(),
        capturedAt: Date,
        savedAt: Date = Date(),
        plainText: String,
        previewText: String,
        sourceDisplayName: String? = nil,
        sourceBundleIdentifier: String? = nil,
        contentHash: String
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.savedAt = savedAt
        self.plainText = plainText
        self.previewText = previewText
        self.sourceDisplayName = sourceDisplayName
        self.sourceBundleIdentifier = sourceBundleIdentifier
        self.contentHash = contentHash
    }
}
