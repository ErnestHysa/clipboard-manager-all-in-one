import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class SessionHistoryStoreTests: XCTestCase {

    func testEmptyStoreHasZeroCount() {
        let store = SessionHistoryStore(limit: 100)
        XCTAssertEqual(store.count, 0)
        XCTAssertNil(store.mostRecentEntry)
    }

    func testAddIncreasesCount() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "alpha"))
        XCTAssertEqual(store.count, 1)
    }

    func testNewestIsFirst() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "first"))
        store.add(makeEntry(text: "second"))
        XCTAssertEqual(store.entries.first?.preview.title, "second")
        XCTAssertEqual(store.entries.last?.preview.title, "first")
    }

    func testClearRemovesAll() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "alpha"))
        store.add(makeEntry(text: "beta"))
        store.clear()
        XCTAssertEqual(store.count, 0)
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testLimitEvictsOldest() {
        // Minimum limit is 10, so use a value >= 10
        let store = SessionHistoryStore(limit: 10)
        for i in 0..<11 {
            store.add(makeEntry(text: "item\(i)"))
        }
        XCTAssertEqual(store.count, 10)
        // "item0" (first added = oldest) should be evicted
        XCTAssertNil(store.entries.first(where: { $0.preview.title == "item0" }))
        // "item10" (last added = newest) should be most recent
        XCTAssertEqual(store.entries.first?.preview.title, "item10")
    }

    func testRemoveById() {
        let store = SessionHistoryStore(limit: 100)
        let entry = makeEntry(text: "target")
        store.add(entry)
        store.add(makeEntry(text: "other"))
        store.removeEntry(id: entry.id)
        XCTAssertEqual(store.count, 1)
        XCTAssertEqual(store.entries.first?.preview.title, "other")
    }

    func testRemoveByIndex() {
        let store = SessionHistoryStore(limit: 100)
        store.add(makeEntry(text: "first"))
        store.add(makeEntry(text: "second"))
        store.remove(at: 0)
        XCTAssertEqual(store.count, 1)
        XCTAssertEqual(store.entries.first?.preview.title, "first")
    }

    func testEntryById() {
        let store = SessionHistoryStore(limit: 100)
        let entry = makeEntry(text: "find me")
        store.add(entry)
        let found = store.entry(id: entry.id)
        XCTAssertEqual(found?.preview.title, "find me")
    }

    func testMinimumLimitEnforced() {
        let store = SessionHistoryStore(limit: 5)
        // Should be clamped to minimum of 10
        for i in 0..<12 {
            store.add(makeEntry(text: "item\(i)"))
        }
        XCTAssertEqual(store.count, 10)
    }

    // MARK: - Limit Boundary (Phase 4.6)

    func testLimitAtExactly100DoesNotEvict() {
        let store = SessionHistoryStore(limit: 100)
        for i in 0..<100 {
            store.add(makeEntry(text: "item\(i)"))
        }
        XCTAssertEqual(store.count, 100)
        // item0 (oldest) should still be present
        XCTAssertNotNil(store.entries.first(where: { $0.preview.title == "item0" }))
        // item99 (newest) should be first
        XCTAssertEqual(store.entries.first?.preview.title, "item99")
    }

    func testLimitAt101EvictsOldest() {
        let store = SessionHistoryStore(limit: 100)
        for i in 0..<101 {
            store.add(makeEntry(text: "item\(i)"))
        }
        XCTAssertEqual(store.count, 100)
        // item0 (oldest) should be evicted
        XCTAssertNil(store.entries.first(where: { $0.preview.title == "item0" }))
        // item100 (newest) should be first
        XCTAssertEqual(store.entries.first?.preview.title, "item100")
        // item1 (second oldest) should still be present (now last)
        XCTAssertEqual(store.entries.last?.preview.title, "item1")
    }

    // MARK: - Saved State (Phase 6)

    func testMarkSavedSetsSavedEntryID() {
        let store = SessionHistoryStore(limit: 100)
        let entry = makeEntry(text: "save me")
        store.add(entry)

        let savedID = UUID()
        store.markSaved(contentHash: entry.contentHash, savedEntryID: savedID)

        XCTAssertEqual(store.entries.first?.savedEntryID, savedID)
    }

    func testMarkUnsavedClearsSavedEntryID() {
        let store = SessionHistoryStore(limit: 100)
        let entry = makeEntry(text: "unsave me")
        store.add(entry)
        store.markSaved(contentHash: entry.contentHash, savedEntryID: UUID())
        XCTAssertNotNil(store.entries.first?.savedEntryID)

        store.markUnsaved(contentHash: entry.contentHash)
        XCTAssertNil(store.entries.first?.savedEntryID)
    }

    func testClearAllSavedMarkersRemovesAllMarkers() {
        let store = SessionHistoryStore(limit: 100)
        let e1 = makeEntry(text: "one")
        let e2 = makeEntry(text: "two")
        store.add(e1)
        store.add(e2)
        store.markSaved(contentHash: e1.contentHash, savedEntryID: UUID())
        store.markSaved(contentHash: e2.contentHash, savedEntryID: UUID())

        store.clearAllSavedMarkers()

        for entry in store.entries {
            XCTAssertNil(entry.savedEntryID)
        }
    }

    func testSavedSessionItemCanStillBeEvicted() {
        let store = SessionHistoryStore(limit: 10)
        let target = makeEntry(text: "will be saved then evicted")
        store.add(target)
        store.markSaved(contentHash: target.contentHash, savedEntryID: UUID())
        XCTAssertNotNil(store.entries.first?.savedEntryID)

        // Fill past the limit to evict the saved item
        for i in 0..<10 {
            store.add(makeEntry(text: "overflow\(i)"))
        }

        // The saved session row should be gone (evicted)
        XCTAssertNil(store.entries.first(where: { $0.contentHash == target.contentHash }))
        XCTAssertEqual(store.count, 10)
    }

    // MARK: - Reconciliation (Phase 6.5)

    func testReconcileOrphanedSavedMarkersClearsDeletedRecords() throws {
        let savedStore = SavedHistoryStore.makeInMemory()
        let session = SessionHistoryStore(limit: 100)

        // Save an entry, mark it in session
        let entry = makeEntry(text: "orphan test")
        let saved = try savedStore.save(entry)
        var sessionEntry = entry
        sessionEntry.savedEntryID = saved.id
        session.add(sessionEntry)

        XCTAssertEqual(session.entries.first?.savedEntryID, saved.id)

        // Delete the saved record
        try savedStore.delete(id: saved.id)

        // Reconcile should clear the orphaned marker
        session.reconcileOrphanedSavedMarkers(against: savedStore)

        XCTAssertNil(session.entries.first?.savedEntryID)
    }

    func testReconcileOrphanedSavedMarkersKeepsValidRecords() throws {
        let savedStore = SavedHistoryStore.makeInMemory()
        let session = SessionHistoryStore(limit: 100)

        let entry = makeEntry(text: "still saved")
        let saved = try savedStore.save(entry)
        var sessionEntry = entry
        sessionEntry.savedEntryID = saved.id
        session.add(sessionEntry)

        session.reconcileOrphanedSavedMarkers(against: savedStore)

        XCTAssertEqual(session.entries.first?.savedEntryID, saved.id)
    }

    func testReconcileOrphanedSavedMarkersIgnoresUnmarkedEntries() {
        let savedStore = SavedHistoryStore.makeInMemory()
        let session = SessionHistoryStore(limit: 100)

        let entry = makeEntry(text: "never saved")
        session.add(entry)
        // No savedEntryID set

        session.reconcileOrphanedSavedMarkers(against: savedStore)

        XCTAssertNil(session.entries.first?.savedEntryID)
    }

    func testReconcileAllSavedStateMarksAndClearsOrphans() throws {
        let savedStore = SavedHistoryStore.makeInMemory()
        let session = SessionHistoryStore(limit: 100)

        // Entry 1: saved in store, should get marker
        let entry1 = makeEntry(text: "in store")
        _ = try savedStore.save(entry1)
        session.add(entry1)

        // Entry 2: has orphaned marker (record deleted)
        let entry2 = makeEntry(text: "orphaned")
        var sessionEntry2 = entry2
        sessionEntry2.savedEntryID = UUID()  // Non-existent record
        session.add(sessionEntry2)

        session.reconcileAllSavedState(against: savedStore)

        // Entry 1 should now have a saved marker
        let e1 = session.entries.first(where: { $0.contentHash == entry1.contentHash })
        XCTAssertNotNil(e1?.savedEntryID)

        // Entry 2 orphaned marker should be cleared
        let e2 = session.entries.first(where: { $0.contentHash == entry2.contentHash })
        XCTAssertNil(e2?.savedEntryID)
    }

    // MARK: - Helpers

    private func makeEntry(text: String) -> ClipboardEntry {
        ClipboardEntry(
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
}
