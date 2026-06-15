import Foundation

/// One logical pasteboard item, potentially with multiple representations
/// (e.g. plain text + RTF + HTML of the same content).
struct ClipboardItem: Identifiable, Codable, Sendable {
    let id: UUID
    let preferredKind: ClipboardKind
    let representations: [PasteboardRepresentation]
    let searchableText: String?

    init(id: UUID = UUID(), preferredKind: ClipboardKind, representations: [PasteboardRepresentation], searchableText: String?) {
        self.id = id
        self.preferredKind = preferredKind
        self.representations = representations
        self.searchableText = searchableText
    }
}
