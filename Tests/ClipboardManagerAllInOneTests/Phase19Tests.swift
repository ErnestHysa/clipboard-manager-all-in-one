import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 19 — Advanced Deduplication & Memory Polish.
///
/// These tests lock in the three behaviors introduced in Phase 19:
/// 1. **Historical deduplication** in `SessionHistoryStore` — re-copying old
///    content bumps it to index 0 with a fresh timestamp instead of producing
///    a duplicate row (`[A, B, A] → [A, B]`).
/// 2. **Historical deduplication** in `SavedHistoryStore` — re-saving bumps
///    `savedAt`/`capturedAt` without creating a second record or rewriting the
///    blob.
/// 3. **SearchIndex lifecycle** — a bumped entry appears exactly once in the
///    index (not twice), so search stays consistent with the deduped list.
/// 4. **Memory polish** — `ClipboardMonitor` retains only a content hash, not
///    the heavy payload, after a capture.
@MainActor
final class Phase19Tests: XCTestCase {

    // MARK: - SessionHistoryStore: Historical Dedup

    /// The canonical Phase 19 scenario: copy A, then B, then A again.
    /// Expected: `[A, B]` with the freshly-copied A on top.
    func testSessionStore_HistoricalDedup_BumpsToTop() {
        let store = SessionHistoryStore(limit: 100)

        let entryA_old = makeEntry(text: "apple", capturedAt: Date(timeIntervalSince1970: 1000))
        store.add(entryA_old)
        store.add(makeEntry(text: "banana", capturedAt: Date(timeIntervalSince1970: 2000)))

        // Precondition: [banana, apple]
        XCTAssertEqual(store.count, 2)
        XCTAssertEqual(store.entries.map(\.preview.title), ["banana", "apple"])

        // Re-copy "apple" — a NEW ClipboardEntry (fresh id + timestamp), same hash.
        let entryA_new = makeEntry(text: "apple", capturedAt: Date(timeIntervalSince1970: 3000))
        store.add(entryA_new)

        // [A, B, A] -> [A, B]: count must NOT grow, and A must be on top.
        XCTAssertEqual(store.count, 2, "Re-copying A must not increase the count")
        XCTAssertEqual(store.entries.map(\.preview.title), ["apple", "banana"],
                       "Re-copied A must be bumped to index 0")
        // Only ONE copy of A exists (by contentHash, not just title).
        let appleCount = store.entries.filter { $0.contentHash == entryA_new.contentHash }.count
        XCTAssertEqual(appleCount, 1, "There must be exactly one A after a bump")
    }

    /// The bumped entry must carry the *new* timestamp, not the stale one.
    func testSessionStore_BumpUsesNewTimestamp() {
        let store = SessionHistoryStore(limit: 100)
        let oldTime = Date(timeIntervalSince1970: 1000)
        let newTime = Date(timeIntervalSince1970: 9999)

        store.add(makeEntry(text: "same", capturedAt: oldTime))
        store.add(makeEntry(text: "same", capturedAt: newTime))

        XCTAssertEqual(store.count, 1)
        XCTAssertEqual(store.entries.first?.capturedAt, newTime,
                       "Bumped entry must reflect the new capturedAt")
    }

    /// The bumped entry must keep its `savedEntryID` marker so a re-copied
    /// but already-saved item keeps its "Saved" badge.
    func testSessionStore_BumpPreservesSavedMarker() {
        let store = SessionHistoryStore(limit: 100)
        let savedID = UUID()

        // First copy, then mark it saved.
        var first = makeEntry(text: "saved item")
        store.add(first)
        store.markSaved(contentHash: first.contentHash, savedEntryID: savedID)
        XCTAssertEqual(store.entries.first?.savedEntryID, savedID)

        // Re-copy the same content (a brand-new ClipboardEntry, no marker).
        let recopy = makeEntry(text: "saved item")
        XCTAssertNil(recopy.savedEntryID, "Sanity: the re-copied entry starts unmarked")
        store.add(recopy)

        XCTAssertEqual(store.count, 1, "Bump must not duplicate")
        XCTAssertEqual(store.entries.first?.savedEntryID, savedID,
                       "The saved badge must survive the bump")
    }

    /// A bump for a non-head entry (A is at index 2, not 0) must still remove
    /// it from its deep position and lift it to the top.
    func testSessionStore_BumpFromDeepPosition() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "alpha"))   // index will become 2
        store.add(makeEntry(text: "bravo"))   // index will become 1
        store.add(makeEntry(text: "charlie")) // index 0

        // [charlie, bravo, alpha] — now re-copy "alpha" (the deep one).
        store.add(makeEntry(text: "alpha"))

        XCTAssertEqual(store.count, 3, "Count must stay at 3")
        XCTAssertEqual(store.entries.map(\.preview.title), ["alpha", "charlie", "bravo"],
                       "Deep alpha must be lifted to index 0; order otherwise preserved")
        let alphaCount = store.entries.filter { $0.preview.title == "alpha" }.count
        XCTAssertEqual(alphaCount, 1, "Exactly one alpha remains")
    }

    /// Distinct content must never dedup against each other.
    func testSessionStore_DistinctContentDoesNotDedup() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "one"))
        store.add(makeEntry(text: "two"))
        store.add(makeEntry(text: "three"))

        XCTAssertEqual(store.count, 3)
        XCTAssertEqual(store.entries.map(\.preview.title), ["three", "two", "one"])
    }

    /// Image entries dedup by their kind-aware image hash, not text. This
    /// proves the dedup works for binary payloads (the 25 MB case), not just
    /// strings.
    func testSessionStore_ImageEntries_DedupByImageHash() {
        let store = SessionHistoryStore(limit: 100)
        let pixels = Data(repeating: 0xAA, count: 64)

        let img1 = makeImageEntry(imageData: pixels)
        let img2 = makeImageEntry(imageData: Data(repeating: 0xBB, count: 64)) // different bytes
        store.add(img1)
        store.add(img2)

        // Re-copy the SAME image bytes as img1 -> must bump img1, not add a 3rd.
        let img1Again = makeImageEntry(imageData: pixels)
        store.add(img1Again)

        XCTAssertEqual(store.count, 2, "Same image bytes must dedup to one row")
        XCTAssertEqual(store.entries.first?.contentHash, img1.contentHash,
                       "The bumped image must be on top")
    }

    // MARK: - SearchIndex Lifecycle (must not break on a bump)

    /// After a bump, a search for the bumped content must return exactly one
    /// result — the index must not show stale duplicate postings.
    func testSearchIndex_BumpProducesSingleSearchResult() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "report"))
        store.add(makeEntry(text: "invoice"))
        store.add(makeEntry(text: "report")) // bump

        // "report" appears once on disk after the bump, so the index must
        // resolve it to exactly one entry.
        let reportResults = store.search(query: "report")
        XCTAssertEqual(reportResults.count, 1,
                       "SearchIndex must reflect the deduped state — one 'report'")
        XCTAssertEqual(reportResults.first?.preview.title, "report")

        // The non-bumped item is still searchable and singular.
        XCTAssertEqual(store.search(query: "invoice").count, 1)

        // Blank query returns the full deduped list.
        XCTAssertEqual(store.search(query: "").count, 2)
    }

    /// A multi-word query over a bumped entry must still resolve (token
    /// intersection survives the rebuild that follows a bump).
    func testSearchIndex_MultiWordQueryAfterBump() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "annual report 2026"))
        store.add(makeEntry(text: "intermediate item"))
        store.add(makeEntry(text: "annual report 2026")) // bump

        let results = store.search(query: "annual report")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.preview.title, "annual report 2026")
    }

    // MARK: - SavedHistoryStore: Historical Dedup (bump on re-save)

    /// Re-saving content that is already saved must NOT create a duplicate and
    /// must refresh `savedAt` to now.
    func testSavedStore_ResaveBumpsTimestamp_NoDuplicate() throws {
        let store = SavedHistoryStore.makeInMemory()

        let first = makeEntry(text: "persisted content", capturedAt: Date(timeIntervalSince1970: 1000))
        let saved1 = try store.save(first)
        let savedAt1 = saved1.savedAt
        XCTAssertEqual(store.savedCount, 1)

        // Advance the clock and re-save identical content.
        Thread.sleep(forTimeInterval: 0.01)
        let second = makeEntry(text: "persisted content", capturedAt: Date(timeIntervalSince1970: 5000))
        let saved2 = try store.save(second)

        XCTAssertEqual(store.savedCount, 1, "Re-save must not create a duplicate record")
        XCTAssertEqual(saved1.id, saved2.id, "Re-save must return the same record (by UUID)")
        XCTAssertNotEqual(saved2.savedAt, savedAt1, "savedAt must be refreshed on re-save")
        XCTAssertEqual(saved2.capturedAt, Date(timeIntervalSince1970: 5000),
                       "capturedAt must be updated from the new entry")
    }

    /// Re-saving must not rewrite the blob: a saved image record keeps its
    /// blob references across a re-save.
    func testSavedStore_ResaveKeepsBlobReferences() throws {
        let store = SavedHistoryStore.makeInMemory()
        BlobStorageManager.deleteAllBlobs()

        let pixels = Data(repeating: 0x42, count: 32)
        let imgEntry = makeImageEntry(imageData: pixels)
        let saved1 = try store.save(imgEntry)
        XCTAssertNotNil(saved1.blobRelativePath, "Sanity: first save wrote a blob")

        // Re-save the same image content.
        let saved2 = try store.save(makeImageEntry(imageData: pixels))

        XCTAssertEqual(saved1.id, saved2.id)
        XCTAssertEqual(saved2.blobRelativePath, saved1.blobRelativePath,
                       "Re-save must reuse the existing blob, not rewrite it")
        XCTAssertEqual(store.savedCount, 1)

        BlobStorageManager.deleteAllBlobs()
    }

    /// The newest-saved-first ordering must reflect the bumped `savedAt` so a
    /// re-saved item floats to the top of the saved list.
    func testSavedStore_ResaveFloatsToTop() throws {
        let store = SavedHistoryStore.makeInMemory()

        _ = try store.save(makeEntry(text: "older"))
        Thread.sleep(forTimeInterval: 0.01)
        _ = try store.save(makeEntry(text: "newer"))

        // "older" is below "newer" initially.
        var all = try store.fetchAll()
        XCTAssertEqual(all.map(\.plainText), ["newer", "older"])

        // Re-save "older" -> it should now be on top.
        Thread.sleep(forTimeInterval: 0.01)
        _ = try store.save(makeEntry(text: "older"))
        all = try store.fetchAll()
        XCTAssertEqual(all.map(\.plainText), ["older", "newer"],
                       "Re-saved item must float to the top of newest-saved-first")
        XCTAssertEqual(all.count, 2, "Still only two records — no duplicate")
    }

    // MARK: - Memory Polish (ClipboardMonitor retains hash only)

    /// After a capture, the monitor must retain only the content hash — never
    /// a strong reference to the heavy `ClipboardEntry`. This is the
    /// regression test for the 25 MB retain cycle flagged in the Phase 18
    /// audit (`ClipboardMonitor.mostRecentEntry`).
    func testClipboardMonitor_RetainsHashNotEntry() {
        let monitor = ClipboardMonitor(
            accessController: PasteboardAccessController(),
            settings: SettingsManager()
        )

        // No mostRecentEntry field exists anymore — only a hash.
        XCTAssertNil(monitor.lastCaptureHash, "Fresh monitor has no last hash")

        let entry = makeEntry(text: "secret payload")
        monitor.setMostRecent(forDedup: entry)

        XCTAssertEqual(monitor.lastCaptureHash, entry.contentHash,
                       "Monitor must store only the hash after a capture")

        monitor.clearMostRecentForDedup()
        XCTAssertNil(monitor.lastCaptureHash, "Clear must drop the hash")
    }

    /// The hash-only field is sufficient for the monitor's sequential dedup:
    /// re-feeding the same hash is detected as a duplicate, a different hash
    /// is not. (Mirrors what `readAndCapture` does internally.)
    func testClipboardMonitor_HashIsSufficientForDedup() {
        let monitor = ClipboardMonitor(
            accessController: PasteboardAccessController(),
            settings: SettingsManager()
        )
        let a = makeEntry(text: "alpha")
        let b = makeEntry(text: "bravo")

        monitor.setMostRecent(forDedup: a)
        XCTAssertTrue(monitor.lastCaptureHash == a.contentHash,
                      "Same content -> duplicate")
        XCTAssertFalse(monitor.lastCaptureHash == b.contentHash,
                       "Different content -> not a duplicate")
    }

    // MARK: - Helpers

    private func makeEntry(text: String, capturedAt: Date = Date()) -> ClipboardEntry {
        ClipboardEntry(
            capturedAt: capturedAt,
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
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

    /// Build an image ClipboardEntry mirroring `ClipboardNormalizer.makeImageEntry`,
    /// including a `.data(...)` representation that carries the payload bytes
    /// (the thing Phase 2 stops the monitor from retaining).
    private func makeImageEntry(imageData: Data) -> ClipboardEntry {
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: imageData.count,
            originalData: imageData,
            thumbnailPNGData: nil
        )
        let payloadData = (try? JSONEncoder().encode(payload)) ?? imageData
        let representation = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: imageData.count
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [representation],
            searchableText: "image"
        )
        return ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: ClipboardNormalizer.computeImageHash(imageData: imageData),
            preview: ClipboardPreview(title: "Image", subtitle: nil, iconName: "photo", searchableText: "image"),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: imageData.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }
}
