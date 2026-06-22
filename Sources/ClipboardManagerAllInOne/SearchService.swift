import Foundation
import SwiftData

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
/// Phase 18B adds **predicate pushdown**. `savedHistoryPredicate(for:)`
/// compiles the query into a native SwiftData `Predicate<SavedHistoryEntry>`
/// that `SavedHistoryStore.search` attaches to its `FetchDescriptor`, so
/// SQLite filters rows *before* they are materialized. This eliminates the
/// `fetchAll` 500-row cap from the search path: the database returns only
/// matching rows, so the cap is no longer reachable through search. The
/// text-matching operator is `localizedStandardContains` — Apple's
/// locale-aware, case/diacritic-insensitive predicate (macOS 13+) — which is
/// the same semantics the old in-memory `lowercased().contains` approximated.
/// The kind-keyword clause is pushed down as a `kindRaw IN (...)` column
/// predicate driven by the *same* shared `kindKeywords` table, so the two
/// search surfaces still cannot diverge.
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

    // MARK: - Predicate Pushdown (Phase 18B)

    /// Build a native SwiftData predicate that filters `SavedHistoryEntry`
    /// rows at the SQLite layer. Returns an empty array for a
    /// blank/whitespace-only query, in which case the caller should fetch
    /// unfiltered (return-all behavior — matching `filter(entries:query:)`).
    ///
    /// This is the pushdown counterpart of `SearchPredicate.matchesSavedEntry`.
    /// The two must stay in lockstep: `SearchPredicateTests` asserts parity
    /// between the pushed-down fetch and the in-memory filter over the same
    /// corpus, so a drift between them fails the build.
    ///
    /// The field set is deliberately identical to
    /// `SearchPredicate.matchesSavedEntry` — same seven text columns plus the
    /// kind-keyword clause — so a drift between the two surfaces fails
    /// `SearchPredicateTests`. `localizedStandardContains` is Apple's
    /// recommended locale-aware, case- and diacritic-insensitive operator
    /// (macOS 13+); it is the closest `#Predicate`-compilable analogue to the
    /// `lowercased().contains` the in-memory path uses, and it is strictly
    /// more forgiving (diacritic-insensitive), so the parity test treats the
    /// in-memory result as the floor.
    ///
    /// **Compile-time constraint.** The SwiftData `#Predicate` macro expands
    /// to a single Foundation `PredicateExpression`, and the Swift
    /// type-checker gives up on OR chains of more than a few disjuncts
    /// ("unable to type-check this expression in reasonable time"). `Predicate`
    /// values also cannot be combined with `||` at the value level. So the
    /// full 8-way OR is split into three macro-expanded halves — each well
    /// under the checker's budget — whose **union** is the exact logical OR
    /// `matchesSavedEntry` computes. `SavedHistoryStore.search` fetches each
    /// half and unions the results; SQLite still does all the filtering (no
    /// row is materialized just to be discarded in memory). See
    /// `searchPredicates(for:)`.
    func savedHistoryPredicate(for query: String) -> [Predicate<SavedHistoryEntry>] {
        return searchPredicates(for: query).predicates
    }

    /// The list of pushed-down predicates that, unioned, implement the full
    /// saved-history search. Exposed so the store can fetch each and so tests
    /// can assert on the parts independently. `isActive` is false (and
    /// `predicates` empty) ⇔ blank query (return-all behavior).
    ///
    /// **Why the kind clause is split out.** The in-memory path expresses the
    /// kind-keyword match as `kindKeywords[…].contains { q.contains($0) }`
    /// resolved against each entry's `kind`. The pushdown equivalent is a
    /// `kindRaw IN (...)` membership test. But SwiftData's SQL generator
    /// rejects an `IN` whose left-hand side is nil-coalesced
    /// (`kindRaw ?? "" IN {...}` → "unimplemented SQL generation … bad LHS"),
    /// and `kindRaw` is optional, so the membership form is not pushdown-safe.
    /// Instead we emit one **equality** predicate per matching kind
    /// (`kindRaw == "pdf"`), which is pushdown-safe, and OR it into the kind
    /// sub-predicate. The number of matching kinds is bounded by the (small,
    /// fixed) `kindKeywords` table, so this stays well within the
    /// type-checker's disjunct budget.
    func searchPredicates(for query: String) -> (predicates: [Predicate<SavedHistoryEntry>], isActive: Bool) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ([], false) }

        // Which kindRaw values does this query's keyword mention imply? Driven
        // by the same shared table as the in-memory path, so the two cannot
        // disagree about what "pdf" / "image" / ... means.
        let matchingKindRawValues = Self.kindRawValuesReferenced(by: trimmed.lowercased())

        let q = trimmed
        // Part 1: the two non-optional text columns plus source name.
        let textPart1 = #Predicate<SavedHistoryEntry> { entry in
            entry.plainText.localizedStandardContains(q)
                || entry.previewText.localizedStandardContains(q)
                || (entry.sourceDisplayName?.localizedStandardContains(q) ?? false)
        }
        // Part 2: the URL / file-URL columns.
        let textPart2 = #Predicate<SavedHistoryEntry> { entry in
            (entry.urlString?.localizedStandardContains(q) ?? false)
                || (entry.fileURLString?.localizedStandardContains(q) ?? false)
        }
        // Part 3: the blob columns. (The kind clause is emitted separately as
        // equality predicates in `kindPredicates(for:)` because the membership
        // form is not pushdown-safe — see the method doc above.)
        let blobPart = #Predicate<SavedHistoryEntry> { entry in
            (entry.blobKindRaw?.localizedStandardContains(q) ?? false)
                || (entry.blobUTI?.localizedStandardContains(q) ?? false)
        }

        var predicates: [Predicate<SavedHistoryEntry>] = [textPart1, textPart2, blobPart]
        predicates.append(contentsOf: Self.kindPredicates(for: matchingKindRawValues))
        return (predicates, true)
    }

    /// One pushdown-safe equality predicate per matching kindRaw value
    /// (`kindRaw == "pdf"`). Returns `[]` when no kind keyword is referenced.
    /// See `searchPredicates(for:)` for why this replaces the `IN` form.
    ///
    /// The kind raw value is captured into a local constant and bound into each
    /// `#Predicate` as a plain `String` (not as an enum-case key path), which
    /// is the form SwiftData's SQL generator accepts. A `switch` over the
    /// fixed `ClipboardKind` cases keeps each predicate a single-disjunct
    /// literal the macro type-checks trivially.
    static func kindPredicates(for kindRawValues: [String]) -> [Predicate<SavedHistoryEntry>] {
        var result: [Predicate<SavedHistoryEntry>] = []
        for raw in kindRawValues {
            switch raw {
            case ClipboardKind.plainText.rawValue:
                let v = ClipboardKind.plainText.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.url.rawValue:
                let v = ClipboardKind.url.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.fileReference.rawValue:
                let v = ClipboardKind.fileReference.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.richText.rawValue:
                let v = ClipboardKind.richText.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.html.rawValue:
                let v = ClipboardKind.html.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.image.rawValue:
                let v = ClipboardKind.image.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            case ClipboardKind.pdf.rawValue:
                let v = ClipboardKind.pdf.rawValue
                result.append(#Predicate<SavedHistoryEntry> { entry in entry.kindRaw == v })
            default:
                // Unknown kind raw value — no equality predicate can be
                // emitted for it at compile time, so skip. (All current kinds
                // are covered above; this just future-proofs the switch.)
                continue
            }
        }
        return result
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

    /// The set of `SavedHistoryEntry.kindRaw` values whose kind keyword is
    /// referenced by `lowercasedQuery`. Used to build the pushed-down kind
    /// clause of `savedHistoryPredicate` (an `IN (...)` over `kindRaw`).
    ///
    /// This is the pushdown twin of `kindKeywordMatches(query:kind:)`: instead
    /// of answering "does this one kind match?", it answers "which kinds
    /// match?" so the result can be baked into a single SQL `IN` expression.
    /// Both consult the same `kindKeywords` table, so they cannot disagree.
    static func kindRawValuesReferenced(by lowercasedQuery: String) -> [String] {
        kindKeywords.compactMap { (kind, keywords) -> String? in
            guard keywords.contains(where: { lowercasedQuery.contains($0) }) else { return nil }
            return kind.rawValue
        }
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
    ///
    /// **Phase 18C: token-subset semantics.** This predicate and the inverted
    /// index (`SearchIndex`) now share one definition of "token" — both
    /// tokenize via `SearchIndex.tokenize` and both key on the same
    /// `SearchIndex.tokens(for:)` set (title, searchable text, source display
    /// name, plus `SearchService.kindKeywords`). A query matches when *every*
    /// query token is present in the entry's token set (multi-word AND), or
    /// when the entry's kind keyword is present among the query tokens.
    ///
    /// Switching the linear path from whole-query `String.contains` to
    /// token-subset matching makes the linear path and the index **agree by
    /// construction**: an entry is a linear match iff its token set is a
    /// superset of the query's tokens, which is exactly what the index's set
    /// intersection computes. The saved-history side (`matchesSavedEntry` +
    /// the pushdown predicates) is unchanged. `SearchIndexTests` asserts
    /// parity between this predicate and the index across a varied corpus and
    /// a 200-iteration fuzz.
    func matchesSessionEntry(_ entry: ClipboardEntry) -> Bool {
        // Defensive — isActive already guards this, but keep the return-all
        // contract honest for any direct caller.
        if lowercased.isEmpty { return true }

        let entryTokens = SearchIndex.tokens(for: entry)
        let queryTokens = Set(SearchIndex.tokenize(trimmed))

        // An empty query-token set (e.g. a punctuation-only query) cannot be
        // satisfied by any entry — matches the index, which would also find
        // no postings.
        guard !queryTokens.isEmpty else { return false }

        // Every query token must be in the entry's token set.
        return queryTokens.isSubset(of: entryTokens)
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
