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

    // MARK: - kindRaw Migration Compatibility (Phase 6 → Phase 9+)

    /// Stores created before Phase 9 lack the kindRaw column. After making
    /// kindRaw optional, those rows migrate with nil and the computed `kind`
    /// must fall back to .plainText. This is what allows the Phase 6 on-disk
    /// store to open without a ModelContainer failure.
    func testKindRawDefaultsToPlainTextWhenNil() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "legacy",
            previewText: "legacy",
            contentHash: "hash123",
            kindRaw: nil
        )
        XCTAssertEqual(entry.kind, .plainText,
                       "Nil kindRaw from pre-Phase-9 migration should default to plainText")
    }

    func testKindRawExplicitValuePreserved() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "url entry",
            previewText: "url entry",
            contentHash: "hash456",
            kindRaw: ClipboardKind.url.rawValue
        )
        XCTAssertEqual(entry.kind, .url)
    }

    // MARK: - Store Recovery

    /// When the on-disk store file is corrupt or has an incompatible schema,
    /// makeStore(at:) must back up the bad files and create a fresh store
    /// rather than entering a permanent unavailable state.
    func testStoreRecoversFromCorruptStoreFile() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let storeURL = tmpDir.appendingPathComponent("TestRecovery.store")
        // Write garbage to simulate a corrupt / incompatible store file.
        try Data([0xDE, 0xAD, 0xBE, 0xEF]).write(to: storeURL)

        let recovered = SavedHistoryStore.makeStore(at: storeURL)
        XCTAssertTrue(recovered.isAvailable,
                       "Store should recover from corrupt file via backup-and-recreate")
        XCTAssertEqual(recovered.savedCount, 0)

        // The corrupt file must have been backed up, not silently deleted.
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: tmpDir.path)) ?? []
        XCTAssertTrue(contents.contains { $0.contains(".bak") },
                       "Corrupt store file should be preserved as a .bak backup")
    }

    /// A fresh store at a path with no existing file should open normally
    /// without triggering the recovery path.
    func testStoreOpensFreshWhenNoExistingFile() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let storeURL = tmpDir.appendingPathComponent("TestFresh.store")
        let store = SavedHistoryStore.makeStore(at: storeURL)
        XCTAssertTrue(store.isAvailable)
        XCTAssertEqual(store.savedCount, 0)
    }

    // MARK: - Fetch Limit (Performance Hardening)

    /// fetchAll() respects maxFetchLimit when the store exceeds the cap.
    /// fetchAll is the *bulk* path (dashboard/list refresh) and keeps its
    /// memory cap; search is decoupled (Phase 18B) and has its own test.
    func testFetchAllRespectsLimit() throws {
        let limit = SavedHistoryStore.maxFetchLimit
        for i in 0..<(limit + 10) {
            _ = try store.save(makeEntry(text: "entry-\(i)"))
        }

        // savedCount uses fetchCount (unbounded) so reflects the true total.
        XCTAssertEqual(store.savedCount, limit + 10)

        // fetchAll() caps at maxFetchLimit.
        let all = try store.fetchAll()
        XCTAssertEqual(all.count, limit, "fetchAll must cap at maxFetchLimit")
    }

    /// Phase 18B: search() is no longer capped by maxFetchLimit. It uses its
    /// own uncapped FetchDescriptor so SQLite returns every matching row.
    /// Previously search inherited the 500 cap and silently dropped results
    /// for users with >500 saved items — the exact brittleness Phase 18B
    /// removes via predicate pushdown.
    func testSearchIsNotCappedByFetchLimit() throws {
        let limit = SavedHistoryStore.maxFetchLimit
        // Insert 10 more than the cap, ALL matching a shared query prefix.
        for i in 0..<(limit + 10) {
            _ = try store.save(makeEntry(text: "common-prefix-\(i)"))
        }

        let results = try store.search("common-prefix")
        XCTAssertEqual(results.count, limit + 10,
                       "search must return ALL matches, not cap at maxFetchLimit (Phase 18B pushdown)")
    }

    /// Phase 18B: search() without a query (return-all path) is also uncapped.
    func testSearchEmptyQueryIsNotCappedByFetchLimit() throws {
        let limit = SavedHistoryStore.maxFetchLimit
        for i in 0..<(limit + 5) {
            _ = try store.save(makeEntry(text: "entry-\(i)"))
        }

        let results = try store.search("")
        XCTAssertEqual(results.count, limit + 5,
                       "search('') must return all entries, not cap at maxFetchLimit")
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
