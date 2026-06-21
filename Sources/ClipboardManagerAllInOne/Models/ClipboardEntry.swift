import Foundation

/// In-memory model for one pasteboard change event.
///
/// A single copy action produces one ClipboardEntry containing one or more
/// ClipboardItems. Each item can have multiple representations.
/// Multiple representations of the same item are NOT separate entries.
struct ClipboardEntry: Identifiable, Sendable {
    let id: UUID
    let capturedAt: Date
    let source: ClipboardSource
    let items: [ClipboardItem]
    let contentHash: String
    let preview: ClipboardPreview
    let metadata: ClipboardMetadata
    let changeCount: Int

    var savedEntryID: UUID?

    init(
        id: UUID = UUID(),
        capturedAt: Date = Date(),
        source: ClipboardSource,
        items: [ClipboardItem],
        contentHash: String,
        preview: ClipboardPreview,
        metadata: ClipboardMetadata,
        changeCount: Int,
        savedEntryID: UUID? = nil
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.source = source
        self.items = items
        self.contentHash = contentHash
        self.preview = preview
        self.metadata = metadata
        self.changeCount = changeCount
        self.savedEntryID = savedEntryID
    }

    // MARK: - Convenience

    /// Primary searchable text from the first text item.
    var searchText: String {
        items.compactMap { $0.searchableText }.joined(separator: "\n")
    }
}

// MARK: - Equatable

/// Identity-based equality for change detection in SwiftUI `.onChange`.
/// Compares only the immutable `id` and the mutable `savedEntryID` — all
/// other properties are `let` and cannot change after init, so a full
/// structural comparison would be wasteful (items can contain large Data).
extension ClipboardEntry: Equatable {
    static func == (lhs: ClipboardEntry, rhs: ClipboardEntry) -> Bool {
        lhs.id == rhs.id && lhs.savedEntryID == rhs.savedEntryID
    }
}
