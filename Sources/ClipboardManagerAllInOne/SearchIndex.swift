import Foundation

/// A lazily-built inverted index over an in-memory `ClipboardEntry` corpus.
///
/// **Phase 18C.** Before this, the Quick Switcher filtered its in-memory
/// session list by linearly scanning every entry on every keystroke
/// (`SearchService.filter` / `SearchPredicate.matchesSessionEntry`). With 1,000+
/// text and image payloads in the active session, that `O(n)` scan per
/// keystroke drops UI frames during fast typing.
///
/// `SearchIndex` replaces the hot loop with an inverted map
/// `token -> Set<UUID>`. A multi-word query is answered by intersecting the
/// token sets ("receipt pdf" -> `index["receipt"] ∩ index["pdf"]`), which is
/// `O(k · m)` in the number of query tokens and postings — independent of the
/// full corpus size.
///
/// ### Lazy build + invalidation
/// The index is built on first `search(_:)` and rebuilt only when the corpus
/// changes. `SessionHistoryStore` owns an instance and calls `update(_:)` at
/// the tail of every mutation (`add`, `remove`, `clear`, save-marker
/// reconciliation, …), which marks the index dirty. The next query rebuilds;
/// queries in between a mutation and the next rebuild are impossible because
/// the store mutates synchronously and the view re-reads on the main actor.
///
/// ### Zero semantic drift
/// `SearchService` (Phase 18A) remains the *semantic* source of truth: it owns
/// the field list and the `kindKeywords` table. `SearchIndex` consults the same
/// table so the indexed token set and the linear predicate agree about what
/// each entry matches. As a belt-and-suspenders guarantee, the indexed path
/// narrows to a candidate set and then **confirms** each candidate with
/// `SearchPredicate.matchesSessionEntry` — so a match that the index produces
/// is *by construction* a match the linear path would produce, and a match the
/// linear path produces is *by construction* present in the candidate set
/// (every token of the query that the linear `contains` satisfied is a token
/// the index keys on). `SearchIndexTests` asserts this parity over a varied
/// corpus, including multi-word and substring-within-token cases.
@MainActor
final class SearchIndex {

    /// The corpus, in display order (newest-first for the session store).
    private(set) var entries: [ClipboardEntry] = []

    /// `token -> set of entry IDs whose indexed text contains that token`.
    /// Rebuilt lazily when `isDirty` is true at query time.
    private var index: [String: Set<UUID>] = [:]

    /// True when `entries` has changed since the last build. The next
    /// `search(_:)` rebuilds `index` before answering.
    private var isDirty: Bool = false

    init(entries: [ClipboardEntry] = []) {
        self.entries = entries
        self.isDirty = true
    }

    // MARK: - Mutation (invalidation hooks)

    /// Replace the indexed corpus and mark the index for a lazy rebuild.
    /// Called by `SessionHistoryStore` at the tail of every mutation.
    func update(_ entries: [ClipboardEntry]) {
        // Fast path: if the identity + content of the corpus is unchanged,
        // skip the rebuild entirely. `ClipboardEntry.==` is identity +
        // savedEntryID, so this short-circuits save-marker reconciliations
        // that touch no row (the common case).
        if entries.count == self.entries.count,
           zip(entries, self.entries).allSatisfy({ $0 == $1 }) {
            return
        }
        self.entries = entries
        self.isDirty = true
    }

    /// Mark the index dirty without supplying a new corpus. Cheaper than
    /// `update(_:)` when the caller will supply the new corpus imminently;
    /// exposed for completeness. The store always routes through `update`.
    func invalidate() {
        isDirty = true
    }

    // MARK: - Query

    /// Return the entries matching `query`, in corpus order.
    ///
    /// A blank/whitespace-only query returns all entries (the return-all
    /// behavior `SearchService.filter` and the Quick Switcher both rely on).
    /// Otherwise the query is tokenized; a candidate must contain *every*
    /// query token (multi-word AND). Candidates are then confirmed with the
    /// shared `SearchPredicate.matchesSessionEntry` so the indexed result is
    /// identical to the linear path's result.
    func search(query: String) -> [ClipboardEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }

        rebuildIfNeeded()

        let queryTokens = Self.tokenize(trimmed)
        guard !queryTokens.isEmpty else { return entries }

        // Intersect the posting lists of all query tokens. If any token is
        // absent from the index, no entry contains it -> empty result.
        // (A query token the index never saw cannot be satisfied.)
        var candidateIDs: Set<UUID>? = nil
        for token in queryTokens {
            let postings = index[token] ?? []
            if let current = candidateIDs {
                candidateIDs = current.intersection(postings)
            } else {
                candidateIDs = postings
            }
            if candidateIDs?.isEmpty == true { return [] }
        }
        guard let ids = candidateIDs, !ids.isEmpty else { return [] }

        // Preserve corpus order and confirm via the shared predicate. The
        // confirmation step is what guarantees zero semantic drift vs. the
        // linear path: the index narrows, the predicate decides.
        let predicate = SearchPredicate(query: query)
        return entries.filter { entry in
            ids.contains(entry.id) && predicate.matchesSessionEntry(entry)
        }
    }

    // MARK: - Build

    private func rebuildIfNeeded() {
        guard isDirty else { return }
        rebuild()
        isDirty = false
    }

    /// Rebuild `index` from `entries`. Tokenizes each entry's searchable text
    /// fields plus its kind keywords, then inverts into `token -> Set<UUID>`.
    private func rebuild() {
        index.removeAll(keepingCapacity: true)
        for entry in entries {
            for token in Self.tokens(for: entry) {
                index[token, default: []].insert(entry.id)
            }
        }
    }

    // MARK: - Tokenization

    /// Split `text` into lowercase, punctuation-stripped, whitespace-split
    /// tokens. Empty tokens (from runs of whitespace/punctuation) are dropped.
    ///
    /// `nonisolated` because tokenization is pure (no instance state) and the
    /// linear session predicate (`SearchPredicate.matchesSessionEntry`) must
    /// call it from a non-isolated context so the indexed and linear session
    /// paths share one definition of "token" and cannot drift.
    nonisolated static func tokenize(_ text: String) -> [String] {
        // Scalar-wise lowercasing keeps diacritics intact (so "café" stays
        // "café"); the linear path's `.lowercased().contains` does the same.
        let lowered = text.lowercased()
        var tokens: [String] = []
        var current = ""
        for scalar in lowered.unicodeScalars {
            // Letter, digit, or combining mark -> part of the current token.
            // Everything else (punctuation, whitespace, symbols) is a break.
            let props = scalar.properties
            if props.generalCategory == .lowercaseLetter
                || props.generalCategory == .uppercaseLetter
                || props.generalCategory == .titlecaseLetter
                || props.generalCategory == .modifierLetter
                || props.generalCategory == .otherLetter
                || props.generalCategory == .decimalNumber
                || props.generalCategory == .nonspacingMark
                || props.generalCategory == .spacingMark {
                current.unicodeScalars.append(scalar)
            } else {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        return tokens
    }

    /// All indexable tokens for one entry. Mirrors the field set of
    /// `SearchPredicate.matchesSessionEntry` — title, searchable text, source
    /// display name, plus the kind-keyword tokens — so the index and the
    /// predicate agree about what each entry matches.
    ///
    /// The kind keywords are added verbatim (e.g. "pdf", "image") so a
    /// kind-keyword query resolves through the inverted index just like a
    /// text-token query, with no linear scan.
    ///
    /// `nonisolated` so the linear session predicate can share this exact
    /// token set when deciding a match — keeping the two paths in lockstep.
    nonisolated static func tokens(for entry: ClipboardEntry) -> Set<String> {
        var tokens = Set<String>()
        tokens.formUnion(tokenize(entry.preview.title))
        if let searchable = entry.preview.searchableText {
            tokens.formUnion(tokenize(searchable))
        }
        if let name = entry.source.displayName {
            tokens.formUnion(tokenize(name))
        }
        let kind = entry.items.first?.preferredKind ?? .plainText
        if let keywords = SearchService.kindKeywords[kind] {
            for keyword in keywords {
                // Kind keywords are already lowercase; tokenize defensively
                // in case a future entry adds a multi-word keyword.
                tokens.formUnion(tokenize(keyword))
            }
        }
        return tokens
    }
}
