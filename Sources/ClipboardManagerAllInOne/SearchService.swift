import Foundation

/// The single, authoritative search entry point for the app.
///
/// Before Phase 18A, three divergent filter implementations coexisted and
/// had already drifted apart:
///
///   - `SearchService.search` (Quick Switcher session list) matched only the
///     preview title, searchable text, and source display name.
///   - `SavedHistoryStore.search` matched plainText, previewText, source
///     display name, URL, file URL, the PDF kind keyword, blob kind, and
///     blob UTI.
///   - `SavedHistoryView.filtered` matched almost the same fields as the
///     store but silently dropped the URL and file-URL clauses — exactly the
///     "logic drift" that let the inverted PDF predicate bug live in two
///     places undetected.
///
/// Phase 18A consolidates all of that into one place. Both the session
/// (in-memory `ClipboardEntry`) and the saved-history (SwiftData
/// `SavedHistoryEntry`) surfaces delegate to this service. The kind-keyword
/// predicate (e.g. "pdf" -> PDF entries) is a data-driven table, so adding a
/// new kind is a one-line table change with no predicate logic to copy.
///
/// This is Phase 18A (centralization) only: behavior is unchanged except that
/// the view-layer filter now matches the store-layer filter (the URL/file-URL
/// drift is repaired). Fetch-limit decoupling, predicate pushdown, and the
/// optional token index are deferred to later sub-phases — see
/// `Docs/Phase-18-Search-Hardening-Design.md`.
struct SearchService {

    // MARK: - Public Entry Points

    /// Filter in-memory session entries (`ClipboardEntry`), as used by the
    /// Quick Switcher. Empty/whitespace-only `query` returns all entries.
    func search(query: String, in entries: [ClipboardEntry]) -> [ClipboardEntry] {
        filter(entries: entries, query: query)
    }

    /// Unified filter over session entries (`ClipboardEntry`).
    /// Empty/whitespace-only `query` returns all entries unchanged.
    func filter(entries: [ClipboardEntry], query: String) -> [ClipboardEntry] {
        let predicate = SearchPredicate(query: query)
        guard predicate.isActive else { return entries }
        return entries.filter { entry in
            predicate.matchesSessionEntry(entry)
        }
    }

    /// Unified filter over saved-history entries (`SavedHistoryEntry`).
    /// Empty/whitespace-only `query` returns all entries unchanged.
    func filter(entries: [SavedHistoryEntry], query: String) -> [SavedHistoryEntry] {
        let predicate = SearchPredicate(query: query)
        guard predicate.isActive else { return entries }
        return entries.filter { entry in
            predicate.matchesSavedEntry(entry)
        }
    }

    // MARK: - Kind-Keyword Mapping (table-driven)

    /// Keywords a user might type to filter by kind, all lowercased.
    ///
    /// A query matches an entry of `kind` when the lowercased query *contains*
    /// any of that kind's keywords. This is intentionally a `contains` test,
    /// not an equality test, so "pdf report" still surfaces PDF entries (the
    /// case the old inverted predicate never matched). Data-driven so a future
    /// kind (e.g. `.color`) is a one-line addition with no copied predicate.
    ///
    /// Note: this replaces the inline `(entry.kind == .pdf && lower.contains("pdf"))`
    /// clause that was duplicated — and once inverted — across the store and
    /// the view. Keeping it here means the corrected logic cannot drift again.
    static let kindKeywords: [ClipboardKind: [String]] = [
        .plainText:     ["text", "plain"],
        .url:           ["url", "link"],
        .fileReference: ["file", "files"],
        .richText:      ["rtf", "richtext", "rich"],
        .html:          ["html"],
        .image:         ["image", "img", "photo", "picture"],
        .pdf:           ["pdf"]
    ]

    /// True if `lowercasedQuery` references the entry's kind keyword.
    static func kindKeywordMatches(query lowercasedQuery: String, kind: ClipboardKind) -> Bool {
        guard let keywords = kindKeywords[kind] else { return false }
        return keywords.contains { lowercasedQuery.contains($0) }
    }
}

// MARK: - SearchPredicate

/// A precompiled, reusable search predicate.
///
/// Builds the trimmed query and its lowercased form once at construction so
/// the per-entry hot loop does not recompute them per field per keystroke.
/// `SearchPredicate` is the single place that decides whether an entry
/// matches; both `ClipboardEntry` and `SavedHistoryEntry` route through it so
/// the two surfaces cannot diverge.
struct SearchPredicate {

    /// The trimmed query (whitespace stripped from both ends). Empty when the
    /// query is blank/whitespace-only, in which case `isActive` is false and
    /// every entry is considered a match (return-all behavior).
    let trimmed: String

    /// Lowercased form of `trimmed`, used for case-insensitive matching.
    let lowercased: String

    init(query: String) {
        self.trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.lowercased = trimmed.lowercased()
    }

    /// Whether the predicate should actually filter. A blank/whitespace-only
    /// query is inactive and returns all entries.
    var isActive: Bool { !trimmed.isEmpty }

    // MARK: - Session Entries

    /// Match a session (`ClipboardEntry`) entry against the query.
    /// Searches preview title, preview searchable text, source display name,
    /// and applies the centralized kind-keyword predicate.
    func matchesSessionEntry(_ entry: ClipboardEntry) -> Bool {
        // Phase 18A: the session side now gains the same kind-keyword
        // matching that the saved-history side had, so searching "pdf" /
        // "image" in the Quick Switcher behaves consistently.
        lowercased.isEmpty  // defensive — isActive already guards this
            || entry.preview.title.lowercased().contains(lowercased)
            || (entry.preview.searchableText?.lowercased().contains(lowercased) ?? false)
            || (entry.source.displayName?.lowercased().contains(lowercased) ?? false)
            || SearchService.kindKeywordMatches(query: lowercased, kind: entry.items.first?.preferredKind ?? .plainText)
    }

    // MARK: - Saved-History Entries

    /// Match a saved-history (`SavedHistoryEntry`) entry against the query.
    /// Searches plainText, previewText, source display name, URL string,
    /// file URL string, blob kind raw, blob UTI, and applies the centralized
    /// kind-keyword predicate. This is the union of the fields the store and
    /// the view previously searched — closing the URL/file-URL drift.
    func matchesSavedEntry(_ entry: SavedHistoryEntry) -> Bool {
        entry.plainText.lowercased().contains(lowercased)
            || entry.previewText.lowercased().contains(lowercased)
            || (entry.sourceDisplayName?.lowercased().contains(lowercased) ?? false)
            || (entry.urlString?.lowercased().contains(lowercased) ?? false)
            || (entry.fileURLString?.lowercased().contains(lowercased) ?? false)
            || (entry.blobKindRaw?.lowercased().contains(lowercased) ?? false)
            || (entry.blobUTI?.lowercased().contains(lowercased) ?? false)
            || SearchService.kindKeywordMatches(query: lowercased, kind: entry.kind)
    }
}
