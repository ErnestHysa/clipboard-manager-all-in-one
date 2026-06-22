import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 18B — Predicate Pushdown tests.
///
/// These tests are the regression fence between the two search surfaces:
///
///   - **In-memory path** (`SearchService.filter` / `SearchPredicate.matchesSavedEntry`)
///     — the Phase 18A implementation that `SavedHistoryView` and the Quick
///     Switcher still use over their in-memory arrays.
///   - **Pushdown path** (`SavedHistoryStore.search` via
///     `SearchService.searchPredicates`) — the Phase 18B implementation that
///     compiles the query to a SwiftData `Predicate` so SQLite filters before
///     rows are materialized.
///
/// The single most important assertion here is **parity**: over a corpus that
/// exercises every searchable field and every kind, the two paths must return
/// the exact same set of matches. If a future edit drifts the field set of one
/// path without the other, these tests fail. This is the guard the design doc
/// (§11) requires: "Predicate pushdown correctness vs. old in-memory filter
/// (parity test)".
@MainActor
final class SearchPredicateTests: XCTestCase {

    private let search = SearchService()

    // MARK: - Predicate Generation (the clauses exist & behave)

    /// A blank/whitespace query is inactive: no predicates are generated, and
    /// the caller fetches unfiltered (return-all). This matches the in-memory
    /// path's `isActive == false` contract.
    func testBlankQueryProducesNoPredicates() {
        XCTAssertFalse(search.searchPredicates(for: "").isActive)
        XCTAssertTrue(search.searchPredicates(for: "").predicates.isEmpty)
        XCTAssertFalse(search.searchPredicates(for: "   \n\t ").isActive)
        XCTAssertTrue(search.searchPredicates(for: "   \n\t ").predicates.isEmpty)
    }

    /// Any non-blank query produces at least the three fixed sub-predicates
    /// (two text clauses + the blob clause) whose union implements the
    /// text/URL/blob OR. When the query also references a kind keyword, one
    /// pushdown-safe equality predicate per matching kind is appended (see
    /// `SearchService.kindPredicates`); the `IN` form is not pushdown-safe, so
    /// each kind is its own `kindRaw ==` predicate. This keeps every
    /// sub-predicate within the `#Predicate` macro's type-check budget.
    func testActiveQueryProducesAtLeastThreeSubPredicates() {
        let parts = search.searchPredicates(for: "hello")
        XCTAssertTrue(parts.isActive)
        XCTAssertGreaterThanOrEqual(parts.predicates.count, 3,
                                    "Active query must produce at least 3 fixed sub-predicates (text/blob clauses)")
    }

    /// A kind-keyword query ("pdf") appends exactly one extra equality
    /// predicate for that kind on top of the three fixed text/blob clauses.
    func testKindKeywordQueryAppendsOneEqualityPredicate() {
        let parts = search.searchPredicates(for: "pdf")
        XCTAssertEqual(parts.predicates.count, 4,
                       "'pdf' query: 3 fixed clauses + 1 kindRaw equality predicate")
    }

    /// The generated predicates must actually evaluate true for matching rows
    /// and false for non-matching ones. This exercises the SwiftData predicate
    /// evaluator directly (no SQL round-trip), proving the clauses compile to
    /// meaningful filter logic — not just that the macro type-checks.
    func testGeneratedPredicatesEvaluateCorrectly() throws {
        let matching = makeSavedEntry(text: "quarterly report", kind: .plainText)
        let nonMatching = makeSavedEntry(text: "zzzzzz no overlap", kind: .plainText, idSeed: 1)

        let parts = search.searchPredicates(for: "report")
        XCTAssertTrue(parts.isActive)

        // At least one sub-predicate must accept the matching row.
        let anyAcceptsMatching = parts.predicates.contains { p in
            (try? p.evaluate(matching)) == true
        }
        XCTAssertTrue(anyAcceptsMatching, "A sub-predicate must accept the matching row")

        // No sub-predicate may accept the non-matching row.
        for p in parts.predicates {
            let result = try p.evaluate(nonMatching)
            XCTAssertFalse(result, "No sub-predicate may accept a non-matching row")
        }
    }

    // MARK: - Parity: pushdown == in-memory (the core regression fence)

    /// Over a corpus spanning every searchable field and every kind, the
    /// pushed-down `SavedHistoryStore.search` must return the exact same set
    /// of ids as the in-memory `SearchService.filter`. This is THE test that
    /// locks the two surfaces together — the design doc (§11) requires it.
    func testPushdownParityWithInMemoryFilter() throws {
        let store = SavedHistoryStore.makeInMemory()
        // Seed via insertForTesting so optional columns (urlString,
        // fileURLString, blobUTI, sourceDisplayName) carry real values —
        // the parity test is only meaningful if every clause is exercised.
        let corpus = makeDiverseSavedCorpus()
        for entry in corpus { try store.insertForTesting(entry) }

        let queries = [
            "report",            // plainText match
            "Quarterly",         // case-insensitive plainText
            "PreviewTitle",      // previewText match
            "Safari",            // sourceDisplayName match
            "example.com",       // urlString match
            "Documents",         // fileURLString match
            "public.png",        // blobUTI match
            "image",             // kind-keyword -> image
            "pdf",               // kind-keyword -> pdf
            "pdf report",        // composite: keyword + text
            "img",               // alternate image keyword
            "link",              // url keyword
            "nomatchhere",       // no results
            ""                   // blank -> return all
        ]

        for q in queries {
            let pushed = try store.search(q)
            let inMemory = search.filter(entries: corpus, query: q)
            let pushedIds = Set(pushed.map(\.id))
            let inMemoryIds = Set(inMemory.map(\.id))
            XCTAssertEqual(pushedIds, inMemoryIds,
                           "Pushdown/in-memory id-set mismatch for query \"\(q)\"")
        }
    }

    /// Parity must hold at scale — beyond the old 500-row cap. This is the
    /// regression that motivated Phase 18B: previously the in-memory path
    /// could see all rows but the store path was capped, so the two diverged
    /// for power users. Now both see the full matching set.
    func testPushdownParityBeyondFiveHundredRows() throws {
        let limit = SavedHistoryStore.maxFetchLimit
        let store = SavedHistoryStore.makeInMemory()
        var corpus: [SavedHistoryEntry] = []
        // 600 rows: 300 match "needle", 300 do not. All beyond the 500 cap.
        for i in 0..<600 {
            let text = i < 300 ? "needle-\(i)" : "haystack-\(i)"
            let entry = ClipboardEntry(
                source: .unknown,
                items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
                contentHash: "h-\(i)",
                preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
                metadata: ClipboardMetadata(
                    representationCount: 1, totalByteCount: text.utf8.count,
                    hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false
                ),
                changeCount: 0
            )
            _ = try store.save(entry)
            corpus.append(SavedHistoryEntry(
                capturedAt: entry.capturedAt,
                plainText: text, previewText: text,
                contentHash: "h-\(i)", kindRaw: ClipboardKind.plainText.rawValue
            ))
        }
        XCTAssertGreaterThan(corpus.count, limit,
                             "sanity: corpus must exceed the 500 cap")

        let pushed = try store.search("needle")
        let inMemory = search.filter(entries: corpus, query: "needle")

        XCTAssertEqual(pushed.count, 300, "pushdown must return all 300 matches beyond the cap")
        XCTAssertEqual(pushed.count, inMemory.count, "pushdown count must equal in-memory count")
        XCTAssertEqual(Set(pushed.map(\.plainText)), Set(inMemory.map(\.plainText)))
    }

    // MARK: - Kind-Keyword Pushdown (the inverted-predicate regression)

    /// "pdf" must surface a PDF entry whose text fields do NOT contain "pdf" —
    /// the only way it matches is via the pushed-down kind-keyword clause
    /// (`kindRaw IN ["pdf"]`). This is the exact case the old *inverted*
    /// predicate (`"pdf".contains(lower)`) never matched; Phase 18A fixed it
    /// in memory, Phase 18B must preserve it at the database layer.
    func testKindKeywordPushdownFindsPDFByTextlessEntry() throws {
        let store = SavedHistoryStore.makeInMemory()
        _ = try store.save(makeClipboardEntry(text: "scanned document", kind: .pdf))
        _ = try store.save(makeClipboardEntry(text: "quarterly report", kind: .plainText))

        let results = try store.search("pdf")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.kind, .pdf)
    }

    /// "pdf report" (composite) still surfaces the PDF via the kind clause —
    /// the contains-semantics guarantee that the keyword need not be the whole
    /// query. Locked at the pushdown layer here, not just in memory.
    func testKindKeywordPushdownMatchesInsideLongerQuery() throws {
        let store = SavedHistoryStore.makeInMemory()
        _ = try store.save(makeClipboardEntry(text: "annual finance", kind: .pdf))

        let results = try store.search("pdf report")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.kind, .pdf)
    }

    /// A single letter that is a substring of a keyword ("p" ⊂ "pdf") must
    /// NOT spuriously match every PDF via the kind clause. This is the
    /// inverted-predicate regression at the pushdown layer: the old
    /// `"pdf".contains("p")` bug would have matched all PDFs on a bare "p".
    func testKindKeywordPushdownSingleLetterDoesNotSpuriouslyMatch() throws {
        let store = SavedHistoryStore.makeInMemory()
        _ = try store.save(makeClipboardEntry(text: "ice", kind: .plainText))
        _ = try store.save(makeClipboardEntry(text: "annual finance document", kind: .pdf))

        let results = try store.search("p")
        XCTAssertTrue(results.isEmpty,
                      "Single letter 'p' must not match a PDF via the pushed-down kind clause")
    }

    // MARK: - Field-level pushdown (each column reaches SQLite)

    /// urlString pushdown: a URL-only match must surface without any text
    /// field containing the query.
    func testPushdownMatchesURLString() throws {
        let store = SavedHistoryStore.makeInMemory()
        try store.insertForTesting(SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "x", previewText: "x",
            contentHash: "url-1",
            kindRaw: ClipboardKind.url.rawValue,
            urlString: "https://example.com/page"
        ))

        let r = try store.search("example")
        XCTAssertTrue(r.contains { $0.urlString?.contains("example") == true })
        let r2 = try store.search("page")
        XCTAssertTrue(r2.contains { $0.urlString?.contains("page") == true })
    }

    /// fileURLString pushdown.
    func testPushdownMatchesFileURLString() throws {
        let store = SavedHistoryStore.makeInMemory()
        try store.insertForTesting(SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "doc", previewText: "doc",
            contentHash: "file-1",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///Users/ernest/Documents/report.txt"
        ))
        XCTAssertEqual(try store.search("Documents").count, 1)
        XCTAssertEqual(try store.search("report").count, 1)
    }

    /// blobUTI pushdown.
    func testPushdownMatchesBlobUTI() throws {
        let store = SavedHistoryStore.makeInMemory()
        try store.insertForTesting(SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "picture", previewText: "picture",
            contentHash: "img-1",
            kindRaw: ClipboardKind.image.rawValue,
            blobUTI: "public.png"
        ))
        XCTAssertEqual(try store.search("png").count, 1)
        XCTAssertEqual(try store.search("public").count, 1)
    }

    /// sourceDisplayName pushdown.
    func testPushdownMatchesSourceDisplayName() throws {
        let store = SavedHistoryStore.makeInMemory()
        try store.insertForTesting(SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "x", previewText: "x",
            sourceDisplayName: "Safari",
            contentHash: "src-1",
            kindRaw: ClipboardKind.plainText.rawValue
        ))
        XCTAssertEqual(try store.search("safari").count, 1)
    }

    // MARK: - Result Ordering

    /// Pushdown results must remain newest-saved-first (the same ordering
    /// contract fetchAll provides and the UI depends on).
    func testPushdownResultsAreNewestSavedFirst() throws {
        let store = SavedHistoryStore.makeInMemory()
        _ = try store.save(makeClipboardEntry(text: "match-1", kind: .plainText))
        // Tiny delay so savedAt differs.
        Thread.sleep(forTimeInterval: 0.02)
        _ = try store.save(makeClipboardEntry(text: "match-2", kind: .plainText))
        Thread.sleep(forTimeInterval: 0.02)
        _ = try store.save(makeClipboardEntry(text: "match-3", kind: .plainText))

        let results = try store.search("match")
        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results.map(\.plainText), ["match-3", "match-2", "match-1"])
    }

    // MARK: - Helpers

    /// A diverse corpus of `SavedHistoryEntry` that puts a hit in every
    /// searchable field and every searchable kind, so the parity test actually
    /// exercises each clause on BOTH paths. Each entry has a stable id so the
    /// pushdown (SwiftData) and in-memory paths can be compared by id.
    private func makeDiverseSavedCorpus() -> [SavedHistoryEntry] {
        var e: [SavedHistoryEntry] = []
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            capturedAt: Date(),
            plainText: "quarterly report", previewText: "report preview",
            sourceDisplayName: "Notes",
            contentHash: "c1",
            kindRaw: ClipboardKind.plainText.rawValue))
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            capturedAt: Date(),
            plainText: "PreviewTitle hits previewText", previewText: "PreviewTitle",
            sourceDisplayName: "Notes",
            contentHash: "c2",
            kindRaw: ClipboardKind.plainText.rawValue))
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
            capturedAt: Date(),
            plainText: "scanned document", previewText: "scanned",
            sourceDisplayName: "Notes",
            contentHash: "c3",
            kindRaw: ClipboardKind.pdf.rawValue))
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
            capturedAt: Date(),
            plainText: "screenshot", previewText: "screenshot",
            sourceDisplayName: "Notes",
            contentHash: "c4",
            kindRaw: ClipboardKind.image.rawValue, blobUTI: "public.png"))
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!,
            capturedAt: Date(),
            plainText: "a link", previewText: "link",
            sourceDisplayName: "Safari",
            contentHash: "c5",
            kindRaw: ClipboardKind.url.rawValue,
            urlString: "https://example.com/page"))
        e.append(SavedHistoryEntry(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000006")!,
            capturedAt: Date(),
            plainText: "a file", previewText: "file",
            sourceDisplayName: "Finder",
            contentHash: "c6",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///Users/ernest/Documents/report.txt"))
        return e
    }

    private func makeClipboardEntry(text: String, kind: ClipboardKind) -> ClipboardEntry {
        let searchable = kind == .pdf ? nil : text
        return ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: kind, representations: [], searchableText: searchable)],
            contentHash: "\(kind.rawValue)-\(text)-\(UUID().uuidString)",
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: text.utf8.count,
                hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }

    private func makeSavedEntry(
        text: String, kind: ClipboardKind, idSeed: Int = 0
    ) -> SavedHistoryEntry {
        SavedHistoryEntry(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", idSeed)) ?? UUID(),
            capturedAt: Date(),
            plainText: text, previewText: text,
            contentHash: "\(kind.rawValue)-\(text)-\(idSeed)",
            kindRaw: kind.rawValue
        )
    }
}
