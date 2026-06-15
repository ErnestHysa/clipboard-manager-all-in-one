import Foundation

enum BlobScope: String, Codable, Sendable {
    case sessionCache
    case saved
}

enum OmissionReason: String, Codable, Sendable {
    case unsupportedType
    case exceedsSizeLimit
    case pasteboardAccessDenied
    case transient
    case concealed
    case sourceAppExcluded
    case readFailed
}

/// Storage for a single pasteboard representation.
enum RepresentationStorage: Codable, Sendable {
    case string(String)
    case data(Data)
    case blob(filename: String, scope: BlobScope)
    case urlString(String)
    case fileURLString(String)
    case omitted(reason: OmissionReason)
}

/// One representation of a pasteboard item (e.g. plain text, RTF, HTML).
struct PasteboardRepresentation: Identifiable, Codable, Sendable {
    let id: UUID
    let typeIdentifier: String
    let storage: RepresentationStorage
    let byteCount: Int?

    init(id: UUID = UUID(), typeIdentifier: String, storage: RepresentationStorage, byteCount: Int? = nil) {
        self.id = id
        self.typeIdentifier = typeIdentifier
        self.storage = storage
        self.byteCount = byteCount
    }
}
