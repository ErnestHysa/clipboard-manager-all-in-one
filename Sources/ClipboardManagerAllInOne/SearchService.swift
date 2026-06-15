import Foundation

/// Case-insensitive search over session entries.
///
/// Searches preview title, searchable text, and source app name.
struct SearchService {

    func search(query: String, in entries: [ClipboardEntry]) -> [ClipboardEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }

        let lowerQuery = trimmed.lowercased()
        return entries.filter { entry in
            entry.preview.title.lowercased().contains(lowerQuery)
            || (entry.preview.searchableText?.lowercased().contains(lowerQuery) ?? false)
            || (entry.source.displayName?.lowercased().contains(lowerQuery) ?? false)
        }
    }
}
