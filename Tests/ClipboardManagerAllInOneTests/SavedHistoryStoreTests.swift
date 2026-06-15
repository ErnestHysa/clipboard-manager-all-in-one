import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for SavedHistoryStore using an in-memory SwiftData container.
@MainActor
final class SavedHistoryStoreTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    // MARK: - Start State

    func testStartsEmpty() throws {
        XCTAssertTrue(store.isAvailable)
        XCTAssertEqual(store.savedCount, 0)
        let all = try store.fetchAll()
        XCTAssertTrue(all.isEmpty)
    }

    // MARK: - Save

    func testSaveCreatesEntry() throws {
        let entry = makeEntry(text: "hello world")
        let saved = try store.save(entry)

        XCTAssertEqual(saved.plainText, "hello world")
        XCTAssertFalse(saved.id.uuidString.isEmpty)
        XCTAssertEqual(store.savedCount, 1)
    }

    func testSavedEntryCanBeFetchedAfterSave() throws {
        let entry = makeEntry(text: "fetch me")
        let saved = try store.save(entry)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.id, saved.id)
        XCTAssertEqual(all.first?.plainText, "fetch me")
    }

    // MARK: - Duplicate Handling

    func testDuplicateContentHashDoesNotCreateDuplicate() throws {
        let text = "same content"
        let entry1 = makeEntry(text: text)
        let entry2 = makeEntry(text: text)

        let saved1 = try store.save(entry1)
        let saved2 = try store.save(entry2)

        XCTAssertEqual(saved1.contentHash, saved2.contentHash)
        XCTAssertEqual(saved1.id, saved2.id)
        XCTAssertEqual(store.savedCount, 1)
    }

    // MARK: - Delete

    func testDeleteRemovesEntry() throws {
        let entry = makeEntry(text: "delete me")
        let saved = try store.save(entry)
        XCTAssertEqual(store.savedCount, 1)

        try store.delete(id: saved.id)
        XCTAssertEqual(store.savedCount, 0)
        XCTAssertTrue(try store.fetchAll().isEmpty)
    }

    func testDeleteByContentHashRemovesEntry() throws {
        let entry = makeEntry(text: "hash delete")
        _ = try store.save(entry)
        XCTAssertEqual(store.savedCount, 1)

        try store.deleteByContentHash(entry.contentHash)
        XCTAssertEqual(store.savedCount, 0)
    }

    // MARK: - Clear All

    func testClearAllRemovesAllEntries() throws {
        _ = try store.save(makeEntry(text: "one"))
        _ = try store.save(makeEntry(text: "two"))
        _ = try store.save(makeEntry(text: "three"))
        XCTAssertEqual(store.savedCount, 3)

        try store.clearAll()
        XCTAssertEqual(store.savedCount, 0)
    }

    // MARK: - Search

    func testSearchEmptyQueryReturnsAll() throws {
        _ = try store.save(makeEntry(text: "alpha"))
        _ = try store.save(makeEntry(text: "beta"))

        let results = try store.search("")
        XCTAssertEqual(results.count, 2)
    }

    func testSearchFiltersByText() throws {
        _ = try store.save(makeEntry(text: "hello world"))
        _ = try store.save(makeEntry(text: "goodbye moon"))

        let results = try store.search("hello")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.plainText, "hello world")
    }

    func testSearchIsCaseInsensitive() throws {
        _ = try store.save(makeEntry(text: "Hello World"))

        let results = try store.search("hello")
        XCTAssertEqual(results.count, 1)
    }

    func testSearchFiltersByPreviewText() throws {
        let entry = makeEntry(text: "abcdef")
        _ = try store.save(entry)

        // The preview title is the same as the text in makeEntry
        let results = try store.search("abc")
        XCTAssertEqual(results.count, 1)
    }

    // MARK: - isSaved

    func testIsSavedReturnsTrueForExistingHash() throws {
        let entry = makeEntry(text: "check me")
        _ = try store.save(entry)

        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
    }

    func testIsSavedReturnsFalseForMissingHash() {
        XCTAssertFalse(store.isSaved(contentHash: "nonexistent-hash"))
    }

    func testIsSavedReturnsFalseAfterDelete() throws {
        let entry = makeEntry(text: "temporary")
        _ = try store.save(entry)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))

        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    // MARK: - savedEntry(forID:) (Phase 6.5)

    func testSavedEntryForIDReturnsExistingRecord() throws {
        let entry = makeEntry(text: "find by id")
        let saved = try store.save(entry)

        let found = store.savedEntry(forID: saved.id)

        XCTAssertEqual(found?.id, saved.id)
        XCTAssertEqual(found?.plainText, "find by id")
    }

    func testSavedEntryForIDReturnsNilForMissing() {
        let result = store.savedEntry(forID: UUID())
        XCTAssertNil(result)
    }

    func testSavedEntryForIDReturnsNilAfterDelete() throws {
        let entry = makeEntry(text: "delete by id")
        let saved = try store.save(entry)
        XCTAssertNotNil(store.savedEntry(forID: saved.id))

        try store.delete(id: saved.id)

        XCTAssertNil(store.savedEntry(forID: saved.id))
    }

    // MARK: - Fetch Ordering

    func testFetchAllReturnsNewestSavedFirst() throws {
        let entry1 = makeEntry(text: "first")
        let entry2 = makeEntry(text: "second")
        _ = try store.save(entry1)
        _ = try store.save(entry2)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 2)
        XCTAssertEqual(all.first?.plainText, "second")
        XCTAssertEqual(all.last?.plainText, "first")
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
