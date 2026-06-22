import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for `SearchIndex` (Phase 18C — In-Memory Token Index).
///
/// `SearchIndex` is the lazily-built inverted index that backs the Quick
/// Switcher's session search. It must:
///
///   1. Tokenize text (lowercase, punctuation-stripped, whitespace-split).
///   2. Build an inverted `token -> Set<UUID>` map including kind keywords.
///   3. Answer multi-word queries via set intersection.
///   4. Invalidate cleanly when the corpus mutates (add/remove/clear/save).
///   5. Produce results **identical** to the linear `SearchService.filter`
///      path over the same corpus (zero semantic drift) — the parity oracle.
@MainActor
final class SearchIndexTests: XCTestCase {

    private let searchService = SearchService()

    // MARK: - Tokenization

    func testTokenizeLowercases() {
        XCTAssertEqual(SearchIndex.tokenize("Hello WORLD"), ["hello", "world"])
    }

    func testTokenizeStripsPunctuation() {
        XCTAssertEqual(SearchIndex.tokenize("hello, world!"), ["hello", "world"])
        XCTAssertEqual(SearchIndex.tokenize("a.b;c:d"), ["a", "b", "c", "d"])
    }

    func testTokenizeSplitsOnWhitespace() {
        XCTAssertEqual(SearchIndex.tokenize("alpha   beta\n\tgamma"), ["alpha", "beta", "gamma"])
    }

    func testTokenizeEmptyAndPunctuationOnly() {
        XCTAssertTrue(SearchIndex.tokenize("").isEmpty)
        XCTAssertTrue(SearchIndex.tokenize("   ").isEmpty)
        XCTAssertTrue(SearchIndex.tokenize("...!!!,,,").isEmpty)
    }

    func testTokenizeKeepsDigitsAttachedToLetters() {
        // "pdf2" stays one token; "file 42" splits into "file", "42".
        XCTAssertEqual(SearchIndex.tokenize("pdf2 file 42"), ["pdf2", "file", "42"])
    }

    // MARK: - Build + single-token lookup

    func testSingleTokenMatch() {
        let idx = SearchIndex(entries: makeSessionEntries(["alpha beta", "gamma delta"]))
        let results = idx.search(query: "alpha")
        XCTAssertEqual(results.map(\.contentHash), [makeContentHash("alpha beta")])
    }

    func testCaseInsensitiveTokenMatch() {
        let idx = SearchIndex(entries: makeSessionEntries(["Hello World", "Goodbye"]))
        XCTAssertEqual(idx.search(query: "hello").count, 1)
    }

    func testNoTokenMatch() {
        let idx = SearchIndex(entries: makeSessionEntries(["alpha", "beta"]))
        XCTAssertTrue(idx.search(query: "zzz").isEmpty)
    }

    // MARK: - Multi-word intersection

    /// "receipt pdf" must return only the entry that contains BOTH tokens.
    /// This is the headline Phase 18C behavior: set intersection, not OR.
    func testMultiWordIntersection() {
        let pdfReceipt = makeSessionEntry(text: "quarterly receipt", kind: .pdf)
        let textReceipt = makeSessionEntry(text: "lunch receipt", kind: .plainText)
        let pdfOther = makeSessionEntry(text: "scanned form", kind: .pdf)
        let idx = SearchIndex(entries: [pdfReceipt, textReceipt, pdfOther])

        // "receipt pdf": the PDF receipt (text "receipt" + kind keyword "pdf").
        // The plain-text receipt lacks the "pdf" kind token; the other PDF
        // lacks the "receipt" text token.
        let results = idx.search(query: "receipt pdf")
        XCTAssertEqual(results.map(\.id), [pdfReceipt.id])
    }

    /// A query token absent from the index yields zero results (no OR fallback).
    func testMultiWordWithMissingTokenIsEmpty() {
        let idx = SearchIndex(entries: makeSessionEntries(["alpha beta"]))
        XCTAssertTrue(idx.search(query: "alpha zzz").isEmpty)
    }

    // MARK: - Kind-keyword token

    /// Searching "pdf" surfaces a PDF entry whose text contains no "pdf" token
    /// — the only way it can match is via the indexed kind keyword.
    func testKindKeywordTokenFindsPDFByTextWithoutPdfWord() {
        let pdf = makeSessionEntry(text: "scanned document", kind: .pdf)
        let text = makeSessionEntry(text: "notes", kind: .plainText)
        let idx = SearchIndex(entries: [text, pdf])

        XCTAssertEqual(idx.search(query: "pdf").map(\.id), [pdf.id])
    }

    func testKindKeywordTokenFindsImage() {
        let image = makeSessionEntry(text: "screenshot", kind: .image)
        let text = makeSessionEntry(text: "notes", kind: .plainText)
        let idx = SearchIndex(entries: [text, image])

        XCTAssertEqual(idx.search(query: "image").map(\.id), [image.id])
        XCTAssertEqual(idx.search(query: "img").map(\.id), [image.id])
        XCTAssertEqual(idx.search(query: "photo").map(\.id), [image.id])
    }

    // MARK: - Blank / whitespace query

    func testBlankQueryReturnsAll() {
        let entries = makeSessionEntries(["a", "b", "c"])
        let idx = SearchIndex(entries: entries)
        XCTAssertEqual(idx.search(query: "").count, 3)
        XCTAssertEqual(idx.search(query: "   ").count, 3)
        XCTAssertEqual(idx.search(query: "\n\n  \n").count, 3)
    }

    // MARK: - Order preservation

    /// Results come back in corpus order, not index-iteration order. The
    /// Quick Switcher relies on newest-first ordering from the store.
    func testResultsPreserveCorpusOrder() {
        let e1 = makeSessionEntry(text: "match one", kind: .plainText)
        let e2 = makeSessionEntry(text: "match two", kind: .plainText)
        let e3 = makeSessionEntry(text: "nomatch", kind: .plainText)
        let e4 = makeSessionEntry(text: "match three", kind: .plainText)
        let idx = SearchIndex(entries: [e1, e2, e3, e4])

        let results = idx.search(query: "match")
        XCTAssertEqual(results.map(\.id), [e1.id, e2.id, e4.id])
    }

    // MARK: - Invalidation lifecycle

    /// `update(_:)` with a new corpus is reflected on the next query.
    func testUpdateReplacesCorpus() {
        let idx = SearchIndex(entries: makeSessionEntries(["alpha"]))
        XCTAssertEqual(idx.search(query: "alpha").count, 1)

        idx.update(makeSessionEntries(["beta", "gamma"]))
        XCTAssertTrue(idx.search(query: "alpha").isEmpty)
        XCTAssertEqual(idx.search(query: "beta").count, 1)
        XCTAssertEqual(idx.search(query: "gamma").count, 1)
    }

    /// `update(_:)` with an identical corpus is a no-op fast path: the index
    /// is not marked dirty, so no rebuild. Verified indirectly by checking
    /// that the cached results are still valid and that a subsequent real
    /// mutation still invalidates.
    func testUpdateWithIdenticalCorpusIsNoOp() {
        let entries = makeSessionEntries(["alpha"])
        let idx = SearchIndex(entries: entries)
        // Prime the index.
        _ = idx.search(query: "alpha")

        // Same entries -> no-op.
        idx.update(entries)
        XCTAssertEqual(idx.search(query: "alpha").count, 1)

        // A real change afterwards still works (proves the no-op didn't wedge
        // the dirty flag).
        idx.update(makeSessionEntries(["delta"]))
        XCTAssertTrue(idx.search(query: "alpha").isEmpty)
        XCTAssertEqual(idx.search(query: "delta").count, 1)
    }

    /// `invalidate()` forces a rebuild on the next query. Tested by mutating
    /// the underlying entries reference externally is not possible (the store
    /// owns it), so we exercise the public `update` path which is the real
    /// invalidation hook, plus a direct `invalidate` after a manual corpus
    /// swap via `update` to confirm both paths rebuild.
    func testInvalidateForcesRebuild() {
        let idx = SearchIndex(entries: makeSessionEntries(["alpha"]))
        _ = idx.search(query: "alpha")
        // Swap corpus then explicitly invalidate.
        idx.update(makeSessionEntries(["beta"]))
        idx.invalidate()
        XCTAssertTrue(idx.search(query: "alpha").isEmpty)
        XCTAssertEqual(idx.search(query: "beta").count, 1)
    }

    /// Removing an entry and re-querying drops it from results.
    func testRemovedEntryDroppedFromResults() {
        let e1 = makeSessionEntry(text: "keep me", kind: .plainText)
        let e2 = makeSessionEntry(text: "keep me too", kind: .plainText)
        let idx = SearchIndex(entries: [e1, e2])
        XCTAssertEqual(idx.search(query: "keep").count, 2)

        idx.update([e1])
        XCTAssertEqual(idx.search(query: "keep").map(\.id), [e1.id])
    }

    // MARK: - SessionHistoryStore integration (the real invalidation hooks)

    /// The store's `search(_:)` must reflect additions/removals without any
    /// manual index plumbing — the store invalidates internally.
    func testStoreSearchReflectsAdd() {
        let store = SessionHistoryStore(limit: 100)
        XCTAssertTrue(store.search(query: "alpha").isEmpty)

        store.add(makeSessionEntry(text: "alpha beta", kind: .plainText))
        XCTAssertEqual(store.search(query: "alpha").count, 1)
        XCTAssertEqual(store.search(query: "beta").count, 1)
    }

    func testStoreSearchReflectsRemoveEntry() {
        let store = SessionHistoryStore(limit: 100)
        let e1 = makeSessionEntry(text: "alpha", kind: .plainText)
        let e2 = makeSessionEntry(text: "beta", kind: .plainText)
        store.add(e1)
        store.add(e2)
        XCTAssertEqual(store.search(query: "alpha").count, 1)

        store.removeEntry(id: e1.id)
        XCTAssertTrue(store.search(query: "alpha").isEmpty)
        XCTAssertEqual(store.search(query: "beta").count, 1)
    }

    func testStoreSearchReflectsClear() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeSessionEntry(text: "alpha", kind: .plainText))
        store.add(makeSessionEntry(text: "beta", kind: .plainText))
        XCTAssertEqual(store.search(query: "").count, 2)

        store.clear()
        XCTAssertTrue(store.search(query: "").isEmpty)
        XCTAssertTrue(store.search(query: "alpha").isEmpty)
    }

    // MARK: - PARITY (the lockstep guarantee)

    /// The indexed path's result set must equal the linear
    /// `SearchService.filter` result set over the same corpus, for every
    /// query shape. This is the guarantee that the index only narrows and
    /// the shared `SearchPredicate` decides — no semantic drift.
    func testParityWithLinearFilter_variedCorpus() {
        let corpus = makeVariedCorpus()
        let idx = SearchIndex(entries: corpus)

        let queries: [String] = [
            "",                       // blank (return-all)
            "   ",                    // whitespace (return-all)
            "alpha",                  // single token
            "ALPHA",                  // case
            "alpha gamma",            // multi-word AND
            "pdf",                    // kind keyword
            "image",                  // kind keyword
            "pdf receipt",            // multi-word + kind
            "receipt",                // matches multiple
            "zzznomatch",             // no results
            "p",                      // single letter (substring within tokens)
            "pdf2",                   // digit-bearing token
            "file",                   // kind keyword for fileReference
            "url"                     // kind keyword
        ]
        for query in queries {
            let indexed = Set(idx.search(query: query).map(\.id))
            let linear = Set(searchService.filter(entries: corpus, query: query).map(\.id))
            XCTAssertEqual(
                indexed, linear,
                "Parity drift for query \"\(query)\": indexed=\(indexed) linear=\(linear)"
            )
        }
    }

    /// Randomized fuzz: parity holds across many random multi-word queries.
    func testParityFuzzRandomMultiWordQueries() {
        let corpus = makeVariedCorpus()
        let idx = SearchIndex(entries: corpus)
        let vocabulary = ["alpha", "beta", "gamma", "delta", "pdf", "image",
                          "url", "file", "receipt", "report", "notes", "zzz"]

        for _ in 0..<200 {
            let wordCount = Int.random(in: 1...3)
            let query = (0..<wordCount).map { _ in vocabulary.randomElement()! }
                .joined(separator: " ")
            let indexed = Set(idx.search(query: query).map(\.id))
            let linear = Set(searchService.filter(entries: corpus, query: query).map(\.id))
            XCTAssertEqual(indexed, linear, "Fuzz parity drift for query \"\(query)\"")
        }
    }

    // MARK: - Helpers

    private func makeSessionEntries(_ texts: [String]) -> [ClipboardEntry] {
        texts.map { makeSessionEntry(text: $0, kind: .plainText) }
    }

    private func makeContentHash(_ text: String) -> String {
        ClipboardNormalizer.computeHash(text)
    }

    private func makeSessionEntry(text: String, kind: ClipboardKind) -> ClipboardEntry {
        ClipboardEntry(
            source: ClipboardSource(
                bundleIdentifier: nil,
                displayName: "TestApp",
                markerSource: nil,
                isUniversalClipboard: false,
                confidence: .unknown
            ),
            items: [ClipboardItem(preferredKind: kind, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: "TestApp", iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: text.utf8.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }

    /// A corpus spanning plain text, multi-word, kind keywords, and
    /// substring-within-token cases — designed to stress the parity
    /// guarantee between the indexed and linear paths.
    private func makeVariedCorpus() -> [ClipboardEntry] {
        [
            makeSessionEntry(text: "alpha beta gamma", kind: .plainText),
            makeSessionEntry(text: "delta epsilon", kind: .plainText),
            makeSessionEntry(text: "quarterly receipt", kind: .pdf),
            makeSessionEntry(text: "scanned form", kind: .pdf),
            makeSessionEntry(text: "screenshot notes", kind: .image),
            makeSessionEntry(text: "pdf2 reference doc", kind: .plainText),  // "pdf2" is a token, not the kind keyword
            makeSessionEntry(text: "alpha report", kind: .plainText),
            makeSessionEntry(text: "alpha report", kind: .url),
            makeSessionEntry(text: "url shortener link", kind: .url),
            makeSessionEntry(text: "file archive", kind: .fileReference)
        ]
    }
}
