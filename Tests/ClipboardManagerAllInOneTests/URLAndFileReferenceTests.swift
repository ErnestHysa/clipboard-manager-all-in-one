import XCTest
@testable import ClipboardManagerAllInOne

// MARK: - URL Parsing Tests

@MainActor
final class URLParsingTests: XCTestCase {

    func testHTTPURLDetected() {
        let result = PasteboardReader.detectURL(in: "http://example.com")
        XCTAssertEqual(result, "http://example.com")
    }

    func testHTTPSURLDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/path")
        XCTAssertEqual(result, "https://example.com/path")
    }

    func testPlainSentenceNotDetectedAsURL() {
        XCTAssertNil(PasteboardReader.detectURL(in: "hello world"))
        XCTAssertNil(PasteboardReader.detectURL(in: "meet at example.com later"))
        XCTAssertNil(PasteboardReader.detectURL(in: "just some text with a dot."))
    }

    func testTextWithDotNotDetectedAsURL() {
        // A dot alone does not make a URL
        XCTAssertNil(PasteboardReader.detectURL(in: "readme.txt"))
    }

    func testMalformedURLDetectedAsURL() {
        // Starts with https:// so it's detected even if it looks odd
        let result = PasteboardReader.detectURL(in: "https://")
        XCTAssertNil(result, "URL with empty host should not be detected")
    }

    func testURLWithPathDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/path/to/page")
        XCTAssertEqual(result, "https://example.com/path/to/page")
    }

    func testURLWithQueryParamsDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/search?q=hello")
        XCTAssertEqual(result, "https://example.com/search?q=hello")
    }

    func testMultilineTextNotDetectedAsURL() {
        let result = PasteboardReader.detectURL(in: "line one\nhttps://example.com\nline three")
        XCTAssertNil(result, "Multiline text should not be detected as a URL")
    }

    func testWhitespaceTrimmedBeforeDetection() {
        let result = PasteboardReader.detectURL(in: "  https://example.com  ")
        XCTAssertEqual(result, "https://example.com")
    }

    func testLocalhostURLDetected() {
        let result = PasteboardReader.detectURL(in: "http://localhost:3000")
        XCTAssertEqual(result, "http://localhost:3000")
    }
}

// MARK: - URL Normalization Tests

final class URLNormalizationTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    func testURLEntryCreated() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        XCTAssertEqual(entry.items.first?.preferredKind, .url)
        XCTAssertEqual(entry.preview.iconName, "link")
        // Phase 9A: title is host, subtitle is full URL
        XCTAssertEqual(entry.preview.title, "example.com")
        XCTAssertEqual(entry.preview.subtitle, "https://example.com")
    }

    func testURLEntryHasStringFallbackRepresentation() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            plainText: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        let stringReps = entry.items.first?.representations.filter { rep in
            rep.typeIdentifier == "public.utf8-plain-text"
        }
        XCTAssertEqual(stringReps?.count, 1)
    }

    func testURLEntryHasURLRepresentation() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        let urlReps = entry.items.first?.representations.filter { rep in
            rep.typeIdentifier == "public.url"
        }
        XCTAssertEqual(urlReps?.count, 1)
    }

    func testURLEntryHostExtractedAsSubtitle() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com/path",
            source: ClipboardSource(
                bundleIdentifier: "com.apple.Safari",
                displayName: "Safari",
                markerSource: nil,
                isUniversalClipboard: false,
                confidence: .frontmostAppSnapshot
            ),
            markers: markers,
            changeCount: 5
        )

        // Phase 9A: subtitle is now the full URL, not the host
        XCTAssertEqual(entry.preview.subtitle, "https://example.com/path")
    }

    func testURLHashIncludesKind() {
        let markers = makeMarkers()
        let urlEntry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )
        let textEntry = normalizer.makeTextEntry(
            text: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        // Same text but different kinds should have different hashes
        XCTAssertNotEqual(urlEntry.contentHash, textEntry.contentHash,
            "URL and plain text with same content must have different hashes")
    }

    func testURLPreviewUsesLinkIcon() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        XCTAssertEqual(entry.preview.iconName, "link")
    }

    // MARK: - Helpers

    private func makeMarkers() -> PasteboardMarkers {
        PasteboardMarkers(
            isTransient: false,
            isConcealed: false,
            isAutoGenerated: false,
            markerSource: nil,
            isUniversalClipboard: false
        )
    }
}

// MARK: - File Reference Tests

final class FileReferenceTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    func testFileReferenceEntryCreated() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
        XCTAssertEqual(entry.preview.iconName, "doc")
    }

    func testFileNameExtractedForPreview() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        XCTAssertEqual(entry.preview.title, "notes.txt")
    }

    func testFileReferenceSubtitleIsParentPath() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        // Phase 9A: subtitle is now the parent path for single files
        XCTAssertEqual(entry.preview.subtitle, "/Users/test/Documents")
    }

    func testFileReferenceHasStringFallback() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        let stringReps = entry.items.first?.representations.filter { rep in
            rep.typeIdentifier == "public.utf8-plain-text"
        }
        XCTAssertEqual(stringReps?.count, 1)
    }

    func testFileReferenceHasFileURLRepresentation() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        let fileURLReps = entry.items.first?.representations.filter { rep in
            rep.typeIdentifier == "public.file-url"
        }
        XCTAssertEqual(fileURLReps?.count, 1)
    }

    func testMultipleFileReferencesJoined() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: [
                "file:///Users/test/Documents/file1.txt",
                "file:///Users/test/Documents/file2.txt"
            ],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        // Phase 9A: multi-file title is "N file references"
        XCTAssertEqual(entry.preview.title, "2 file references")
        // Subtitle is first filename
        XCTAssertEqual(entry.preview.subtitle, "file1.txt")
        // Should have file URL reps for each, plus one string fallback
        let fileURLReps = entry.items.first?.representations.filter { rep in
            rep.typeIdentifier == "public.file-url"
        }
        XCTAssertEqual(fileURLReps?.count, 2)
        // Multi-file icon is stacked
        XCTAssertEqual(entry.preview.iconName, "doc.on.doc")
    }

    func testFileReferenceHashIncludesKind() {
        let markers = makeMarkers()
        let fileEntry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/file.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 5
        )
        let textEntry = normalizer.makeTextEntry(
            text: "file:///Users/test/file.txt",
            source: .unknown,
            markers: markers,
            changeCount: 5
        )

        XCTAssertNotEqual(fileEntry.contentHash, textEntry.contentHash,
            "File reference and plain text with same content must have different hashes")
    }

    func testDirectoryDetectedForIcon() {
        let icon = ClipboardNormalizer.inferFileIcon(from: ["file:///Users/test/Documents/"])
        XCTAssertEqual(icon, "folder")
    }

    func testRegularFileGetsDocIcon() {
        let icon = ClipboardNormalizer.inferFileIcon(from: ["file:///Users/test/Documents/file.txt"])
        XCTAssertEqual(icon, "doc")
    }

    // MARK: - Helpers

    private func makeMarkers() -> PasteboardMarkers {
        PasteboardMarkers(
            isTransient: false,
            isConcealed: false,
            isAutoGenerated: false,
            markerSource: nil,
            isUniversalClipboard: false
        )
    }
}

// MARK: - URL Deduplication Tests

final class URLDeduplicationTests: XCTestCase {

    private let dedup = DeduplicationEngine()
    private let normalizer = ClipboardNormalizer()

    func testSameURLDedupes() {
        let markers = makeMarkers()
        let entry1 = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        let result = dedup.isDuplicate(hash: entry1.contentHash, recentEntry: entry1)
        XCTAssertTrue(result)
    }

    func testDifferentURLsDoNotDedupe() {
        let markers = makeMarkers()
        let entry1 = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        let entry2 = normalizer.makeURLEntry(
            urlString: "https://different.com",
            source: .unknown,
            markers: markers,
            changeCount: 2
        )

        let result = dedup.isDuplicate(hash: entry2.contentHash, recentEntry: entry1)
        XCTAssertFalse(result)
    }

    func testSameFileReferencesDedupe() {
        let markers = makeMarkers()
        let entry1 = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/file.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        let result = dedup.isDuplicate(hash: entry1.contentHash, recentEntry: entry1)
        XCTAssertTrue(result)
    }

    // MARK: - Helpers

    private func makeMarkers() -> PasteboardMarkers {
        PasteboardMarkers(
            isTransient: false,
            isConcealed: false,
            isAutoGenerated: false,
            markerSource: nil,
            isUniversalClipboard: false
        )
    }
}

// MARK: - URL Search Tests

final class URLSearchTests: XCTestCase {

    private let search = SearchService()
    private let normalizer = ClipboardNormalizer()

    func testURLSearchByHost() {
        let markers = makeMarkers()
        let urlEntry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        let results = search.search(query: "example", in: [urlEntry])
        XCTAssertEqual(results.count, 1)
    }

    func testURLSearchByPath() {
        let markers = makeMarkers()
        let urlEntry = normalizer.makeURLEntry(
            urlString: "https://example.com/path/to/page",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        let results = search.search(query: "path", in: [urlEntry])
        XCTAssertEqual(results.count, 1)
    }

    func testFileReferenceSearchByFileName() {
        let markers = makeMarkers()
        let fileEntry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/notes.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        let results = search.search(query: "notes", in: [fileEntry])
        XCTAssertEqual(results.count, 1)
    }

    // MARK: - Helpers

    private func makeMarkers() -> PasteboardMarkers {
        PasteboardMarkers(
            isTransient: false,
            isConcealed: false,
            isAutoGenerated: false,
            markerSource: nil,
            isUniversalClipboard: false
        )
    }
}

// MARK: - Saved History Kind Tests

@MainActor
final class SavedHistoryKindTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    func testSaveURLEntryPreservesKind() throws {
        let entry = makeURLEntry(url: "https://example.com")
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .url)
        XCTAssertEqual(saved.urlString, "https://example.com")
        XCTAssertEqual(saved.iconName, "link")
    }

    func testFetchURLEntryAfterSave() throws {
        let entry = makeURLEntry(url: "https://example.com")
        _ = try store.save(entry)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.kind, .url)
        XCTAssertEqual(all.first?.urlString, "https://example.com")
    }

    func testSearchSavedURLByHost() throws {
        _ = try store.save(makeURLEntry(url: "https://example.com/page"))
        _ = try store.save(makeTextEntry(text: "hello world"))

        let results = try store.search("example")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.kind, .url)
    }

    func testSaveFileReferenceEntryPreservesKind() throws {
        let entry = makeFileRefEntry(urls: ["file:///Users/test/notes.txt"])
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .fileReference)
        XCTAssertEqual(saved.iconName, "doc")
        XCTAssertNotNil(saved.fileURLString)
    }

    func testSearchSavedFileReferenceByFileName() throws {
        _ = try store.save(makeFileRefEntry(urls: ["file:///Users/test/notes.txt"]))
        _ = try store.save(makeTextEntry(text: "hello"))

        let results = try store.search("notes")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.kind, .fileReference)
    }

    func testDuplicateURLHashDoesNotCreateDuplicateSavedRecord() throws {
        let entry1 = makeURLEntry(url: "https://example.com")
        let entry2 = makeURLEntry(url: "https://example.com")

        _ = try store.save(entry1)
        _ = try store.save(entry2)

        XCTAssertEqual(store.savedCount, 1)
    }

    func testDuplicateFileReferenceHashDoesNotCreateDuplicateSavedRecord() throws {
        let entry1 = makeFileRefEntry(urls: ["file:///Users/test/file.txt"])
        let entry2 = makeFileRefEntry(urls: ["file:///Users/test/file.txt"])

        _ = try store.save(entry1)
        _ = try store.save(entry2)

        XCTAssertEqual(store.savedCount, 1)
    }

    func testExistingPlainTextSavedEntriesStillWork() throws {
        let entry = makeTextEntry(text: "existing plain text entry")
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .plainText)
        XCTAssertEqual(saved.iconName, "text.alignleft")
        XCTAssertEqual(saved.plainText, "existing plain text entry")
    }

    func testSavedEntryDefaultKindIsPlainText() throws {
        // Simulate what old entries look like - they won't have a kindRaw set
        let entry = makeTextEntry(text: "legacy")
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .plainText)
    }

    // MARK: - Helpers

    private func makeURLEntry(url: String) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeURLEntry(
            urlString: url,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeFileRefEntry(urls: [String]) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeFileReferenceEntry(
            fileURLStrings: urls,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeTextEntry(text: String) -> ClipboardEntry {
        ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "text.alignleft", searchableText: text),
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

// MARK: - Compute Hash Tests (Phase 9 changes)

final class ComputeHashPhase9Tests: XCTestCase {

    func testComputeHashIncludesKind() {
        let hash1 = ClipboardNormalizer.computeHash("hello", kind: .plainText)
        let hash2 = ClipboardNormalizer.computeHash("hello", kind: .url)

        XCTAssertNotEqual(hash1, hash2, "Same content with different kind should produce different hashes")
    }

    func testComputeHashDefaultKindIsPlainText() {
        // Backward compatibility: calling without kind should still work
        let hash = ClipboardNormalizer.computeHash("hello")
        let hashExplicit = ClipboardNormalizer.computeHash("hello", kind: .plainText)
        XCTAssertEqual(hash, hashExplicit)
    }

    func testSameKindSameContentProducesSameHash() {
        let hash1 = ClipboardNormalizer.computeHash("https://example.com", kind: .url)
        let hash2 = ClipboardNormalizer.computeHash("https://example.com", kind: .url)
        XCTAssertEqual(hash1, hash2)
    }
}

// MARK: - Extract Host Tests

final class ExtractHostTests: XCTestCase {

    func testExtractHostFromHTTPURL() {
        let host = ClipboardNormalizer.extractHost(from: "http://example.com")
        XCTAssertEqual(host, "example.com")
    }

    func testExtractHostFromHTTPSURL() {
        let host = ClipboardNormalizer.extractHost(from: "https://example.com/path")
        XCTAssertEqual(host, "example.com")
    }

    func testExtractHostReturnsNilForInvalidURL() {
        XCTAssertNil(ClipboardNormalizer.extractHost(from: "not a url"))
        XCTAssertNil(ClipboardNormalizer.extractHost(from: ""))
    }

    func testExtractHostWithPort() {
        let host = ClipboardNormalizer.extractHost(from: "http://localhost:3000/path")
        XCTAssertEqual(host, "localhost")
    }
}

// MARK: - Extract File Name Tests

final class ExtractFileNameTests: XCTestCase {

    func testExtractFileName() {
        let name = ClipboardNormalizer.extractFileName(from: "file:///Users/test/Documents/notes.txt")
        XCTAssertEqual(name, "notes.txt")
    }

    func testExtractFileNameReturnsNilForNonFileURL() {
        XCTAssertNil(ClipboardNormalizer.extractFileName(from: "https://example.com"))
    }
}

// MARK: - SavedHistoryEntry Kind Tests

@MainActor
final class SavedHistoryEntryKindTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    func testPlainTextEntryHasTextIcon() {
        let entry = makePlainTextSavedEntry()
        XCTAssertEqual(entry.iconName, "text.alignleft")
    }

    func testURLEntryHasLinkIcon() {
        let entry = makeURLSavedEntry()
        XCTAssertEqual(entry.iconName, "link")
    }

    func testFileReferenceEntryHasDocIcon() {
        let entry = makeFileSavedEntry()
        XCTAssertEqual(entry.iconName, "doc")
    }

    func testKindDefaultsToPlainText() {
        // SavedHistoryEntry with default kindRaw should be plainText
        let entry = makePlainTextSavedEntry()
        XCTAssertEqual(entry.kind, .plainText)
    }

    // MARK: - Helpers

    private func makePlainTextSavedEntry() -> SavedHistoryEntry {
        SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "hello",
            previewText: "hello",
            contentHash: "hash1"
        )
    }

    private func makeURLSavedEntry() -> SavedHistoryEntry {
        SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "https://example.com",
            previewText: "https://example.com",
            contentHash: "hash2",
            kindRaw: ClipboardKind.url.rawValue,
            urlString: "https://example.com"
        )
    }

    private func makeFileSavedEntry() -> SavedHistoryEntry {
        SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "file:///Users/test/file.txt",
            previewText: "file.txt",
            contentHash: "hash3",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///Users/test/file.txt"
        )
    }
}

// MARK: - Regression Tests

final class Phase9RegressionTests: XCTestCase {

    /// Ensure `computeHash` still works the same for plainText with the default kind
    func testPlainTextHashBackwardCompatibility() {
        let hash = ClipboardNormalizer.computeHash("hello world")
        XCTAssertFalse(hash.isEmpty)
        // SHA-256 produces 64 hex characters
        XCTAssertEqual(hash.count, 64)
    }

    /// Ensure `makeTextEntry` still produces entries with plainText kind
    func testMakeTextEntryStillWorks() {
        let normalizer = ClipboardNormalizer()
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        let entry = normalizer.makeTextEntry(
            text: "hello",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
        XCTAssertFalse(entry.contentHash.isEmpty)
    }
}
