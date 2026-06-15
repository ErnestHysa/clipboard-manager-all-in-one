import Foundation

enum SourceConfidence: String, Codable, Sendable {
    case marker
    case frontmostAppSnapshot
    case unknown
}

/// Metadata about where a clipboard entry originated.
struct ClipboardSource: Codable, Sendable {
    let bundleIdentifier: String?
    let displayName: String?
    let markerSource: String?
    let isUniversalClipboard: Bool
    let confidence: SourceConfidence

    static let unknown = ClipboardSource(
        bundleIdentifier: nil,
        displayName: nil,
        markerSource: nil,
        isUniversalClipboard: false,
        confidence: .unknown
    )
}
