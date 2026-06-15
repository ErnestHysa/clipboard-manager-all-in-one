import Foundation

/// Display-facing preview metadata for a clipboard entry.
struct ClipboardPreview: Codable, Sendable {
    /// Short title shown in list rows.
    let title: String
    /// Optional subtitle (e.g. source app).
    let subtitle: String?
    /// SF Symbol name for the entry kind.
    let iconName: String
    /// Full searchable text, used for search and copy-back.
    let searchableText: String?

    /// Truncate text for preview display.
    static func truncateForTitle(_ text: String, maxLength: Int = 60) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= maxLength {
            return trimmed.isEmpty ? "(empty)" : trimmed
        }
        let endIndex = trimmed.index(trimmed.startIndex, offsetBy: maxLength)
        return String(trimmed[..<endIndex]) + "…"
    }
}
