import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for the performance and edge-case hardening pass:
/// - ClipboardEntry Equatable (identity-based for SwiftUI onChange)
/// - SessionHistoryStore scaling to 500+ items
@MainActor
final class PerformanceHardeningTests: XCTestCase {

    // MARK: - ClipboardEntry Equatable

    /// Entries with the same id and savedEntryID are equal.
    func testEntryEqualitySameIdSameSavedID() {
        let entry = makeEntry(text: "hello", id: UUID())
        let copy = entry
        XCTAssertEqual(entry, copy)
    }

    /// Entries with the same id but different savedEntryID are NOT equal.
    /// This is what lets SwiftUI .onChange fire when the save marker toggles.
    func testEntryInequalityDifferentSavedID() {
        let id = UUID()
        var entryA = makeEntry(text: "hello", id: id)
        var entryB = makeEntry(text: "hello", id: id)
        entryA.savedEntryID = UUID()
        entryB.savedEntryID = nil
        XCTAssertNotEqual(entryA, entryB)
    }

    /// Entries with different ids are never equal even if content is identical.
    func testEntryInequalityDifferentId() {
        let a = makeEntry(text: "same text", id: UUID())
        let b = makeEntry(text: "same text", id: UUID())
        XCTAssertNotEqual(a, b)
    }

    /// Same id and both savedEntryID nil are equal.
    func testEntryEqualityBothSavedNil() {
        let id = UUID()
        let a = makeEntry(text: "x", id: id)
        let b = makeEntry(text: "x", id: id)
        XCTAssertEqual(a, b)
    }

    /// Same id and both same non-nil savedEntryID are equal.
    func testEntryEqualityBothSameSavedUUID() {
        let id = UUID()
        let savedID = UUID()
        var a = makeEntry(text: "x", id: id)
        var b = makeEntry(text: "x", id: id)
        a.savedEntryID = savedID
        b.savedEntryID = savedID
        XCTAssertEqual(a, b)
    }

    // MARK: - SessionHistoryStore Large Dataset Scaling

    /// The store handles 500+ items without crashing and evicts correctly.
    func testStoreHandles500Items() {
        let store = SessionHistoryStore(limit: 500)
        for i in 0..<500 {
            store.add(makeEntry(text: "item-\(i)"))
        }
        XCTAssertEqual(store.count, 500)
        XCTAssertEqual(store.entries.first?.preview.title, "item-499")
        XCTAssertEqual(store.entries.last?.preview.title, "item-0")
    }

    /// Eviction at 500-item limit works exactly like the 100-item limit.
    func testStore500LimitEvicts() {
        let store = SessionHistoryStore(limit: 500)
        for i in 0..<501 {
            store.add(makeEntry(text: "item-\(i)"))
        }
        XCTAssertEqual(store.count, 500)
        // item-0 (first added = oldest) should be evicted
        XCTAssertNil(store.entries.first(where: { $0.preview.title == "item-0" }))
        // item-500 (last added = newest) should be first
        XCTAssertEqual(store.entries.first?.preview.title, "item-500")
    }

    /// rapid successive adds (simulating heavy clipboard use) maintain
    /// ordering and count integrity.
    func testRapidSuccessiveAdds() {
        let store = SessionHistoryStore(limit: 100)
        for i in 0..<150 {
            store.add(makeEntry(text: "rapid-\(i)"))
        }
        XCTAssertEqual(store.count, 100)
        // Most recent should be the last added
        XCTAssertEqual(store.entries.first?.preview.title, "rapid-149")
        // Items 0-49 should have been evicted
        XCTAssertNil(store.entries.first(where: { $0.preview.title == "rapid-0" }))
        XCTAssertNotNil(store.entries.first(where: { $0.preview.title == "rapid-50" }))
    }

    /// clear on a large store is fast and leaves it empty.
    func testClearOnLargeStore() {
        let store = SessionHistoryStore(limit: 500)
        for i in 0..<500 {
            store.add(makeEntry(text: "clear-\(i)"))
        }
        XCTAssertEqual(store.count, 500)
        store.clear()
        XCTAssertEqual(store.count, 0)
        XCTAssertTrue(store.entries.isEmpty)
    }

    /// entry(id:) lookup works on a large store.
    func testLookupOnLargeStore() {
        let store = SessionHistoryStore(limit: 500)
        let target = makeEntry(text: "find-me")
        for i in 0..<499 {
            store.add(makeEntry(text: "filler-\(i)"))
        }
        store.add(target)

        let found = store.entry(id: target.id)
        XCTAssertEqual(found?.preview.title, "find-me")
    }

    /// removeEntry(id:) works on a large store without disturbing others.
    func testRemoveByIdOnLargeStore() {
        let store = SessionHistoryStore(limit: 500)
        let target = makeEntry(text: "delete-me")
        for i in 0..<499 {
            store.add(makeEntry(text: "filler-\(i)"))
        }
        store.add(target)
        XCTAssertEqual(store.count, 500)

        store.removeEntry(id: target.id)
        XCTAssertEqual(store.count, 499)
        XCTAssertNil(store.entries.first(where: { $0.id == target.id }))
    }

    // MARK: - SavedHistoryStore maxFetchLimit constant

    /// The fetch limit is a sensible positive value.
    func testMaxFetchLimitIsPositive() {
        XCTAssertGreaterThan(SavedHistoryStore.maxFetchLimit, 0)
    }

    // MARK: - Helpers

    private func makeEntry(text: String, id: UUID = UUID()) -> ClipboardEntry {
        ClipboardEntry(
            id: id,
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
