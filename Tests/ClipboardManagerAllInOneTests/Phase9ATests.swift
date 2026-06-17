import XCTest
@testable import ClipboardManagerAllInOne

// MARK: - ClipboardCapturePlanner Tests

final class ClipboardCapturePlannerTests: XCTestCase {

    // MARK: - File reference priority

    func testFileReferenceBeatsURLWhenFileURLsPresent() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/file.txt"],
            url: "https://example.com",
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .fileReference(["file:///Users/test/file.txt"]))
    }

    func testFileReferenceBeatsPlainTextWhenFileURLsPresent() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/file.txt"],
            url: nil,
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .fileReference(["file:///Users/test/file.txt"]))
    }

    func testMultipleFileURLsAllPassedThrough() {
        let urls = ["file:///Users/test/file1.txt", "file:///Users/test/file2.txt"]
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: urls,
            url: nil,
            plainText: nil
        )
        XCTAssertEqual(candidate, .fileReference(urls))
    }

    // MARK: - URL priority

    func testURLTypeBeatsPlainTextURL() {
        // When pasteboard URL type is present, it should win over plain text
        // even if the plain text is also a URL
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            plainText: "https://example.com"
        )
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testURLTypeBeatsPlainText() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testPlainTextURLDetected() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "https://example.com/page"
        )
        XCTAssertEqual(candidate, .url("https://example.com/page"))
    }

    func testPlainTextURLDetectionDelegated() {
        // Custom detector that only detects "custom://..."
        let detector: (String) -> String? = { text in
            if text.hasPrefix("custom://") { return text }
            return nil
        }
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "custom://example.com",
            urlDetector: detector
        )
        XCTAssertEqual(candidate, .url("custom://example.com"))
    }

    // MARK: - Plain text priority

    func testPlainTextFallback() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .plainText("hello world"))
    }

    func testPlainTextWithDotNotDetectedAsURL() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "readme.txt"
        )
        XCTAssertEqual(candidate, .plainText("readme.txt"))
    }

    func testPlainTextSentenceContainingURLNotDetected() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "meet at https://example.com later"
        )
        // The default detectURL rejects multiline/whitespace-containing text
        // "meet at https://example.com later" contains spaces, so it won't be detected as URL
        XCTAssertEqual(candidate, .plainText("meet at https://example.com later"))
    }

    // MARK: - None fallback

    func testNoneWhenAllNil() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: nil
        )
        XCTAssertEqual(candidate, .none)
    }

    func testNoneWhenAllEmpty() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: [],
            url: "",
            plainText: ""
        )
        XCTAssertEqual(candidate, .none)
    }

    func testNoneWhenOnlyWhitespace() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "   \n  "
        )
        XCTAssertEqual(candidate, .none)
    }

    // MARK: - Equality

    func testCaptureCandidateEquality() {
        XCTAssertEqual(
            ClipboardCaptureCandidate.fileReference(["a"]),
            ClipboardCaptureCandidate.fileReference(["a"])
        )
        XCTAssertNotEqual(
            ClipboardCaptureCandidate.fileReference(["a"]),
            ClipboardCaptureCandidate.fileReference(["b"])
        )
        XCTAssertEqual(
            ClipboardCaptureCandidate.url("https://x.com"),
            ClipboardCaptureCandidate.url("https://x.com")
        )
        XCTAssertNotEqual(
            ClipboardCaptureCandidate.url("https://x.com"),
            ClipboardCaptureCandidate.url("https://y.com")
        )
        XCTAssertEqual(ClipboardCaptureCandidate.none, .none)
    }
}

// MARK: - URL Detection Polish Tests (Phase 9A)

final class URLDetectionPolishTests: XCTestCase {

    func testLocalhostURLDetected() {
        let result = PasteboardReader.detectURL(in: "http://localhost:3000")
        XCTAssertEqual(result, "http://localhost:3000")
    }

    func testLocalhostURLWithPathDetected() {
        let result = PasteboardReader.detectURL(in: "http://localhost:8080/api/test")
        XCTAssertEqual(result, "http://localhost:8080/api/test")
    }

    func testIPv4LoopbackDetected() {
        let result = PasteboardReader.detectURL(in: "http://127.0.0.1:3000")
        XCTAssertEqual(result, "http://127.0.0.1:3000")
    }

    func testIPv6LoopbackDetected() {
        let result = PasteboardReader.detectURL(in: "http://[::1]:3000")
        XCTAssertEqual(result, "http://[::1]:3000")
    }

    func testIPv6LoopbackWithoutBracketsDetected() {
        let result = PasteboardReader.detectURL(in: "http://::1")
        XCTAssertEqual(result, "http://::1")
    }

    func testQueryStringDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/search?q=hello&page=1")
        XCTAssertEqual(result, "https://example.com/search?q=hello&page=1")
    }

    func testFragmentDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/page#section")
        XCTAssertEqual(result, "https://example.com/page#section")
    }

    func testPercentEncodedPathDetected() {
        let result = PasteboardReader.detectURL(in: "https://example.com/path%20with%20spaces")
        XCTAssertEqual(result, "https://example.com/path%20with%20spaces")
    }

    func testNakedDomainNotDetected() {
        // Naked domains (no scheme) remain plain text
        XCTAssertNil(PasteboardReader.detectURL(in: "example.com"))
        XCTAssertNil(PasteboardReader.detectURL(in: "www.example.com"))
    }

    func testBareHTTPSchemeRejected() {
        // "http://" with no host should be rejected
        let result = PasteboardReader.detectURL(in: "http://")
        XCTAssertNil(result)
    }

    func testURLWithPortAndPath() {
        let result = PasteboardReader.detectURL(in: "https://example.com:8443/admin")
        XCTAssertEqual(result, "https://example.com:8443/admin")
    }

    func testSentenceContainingURLRemainsPlainTextViaDetector() {
        // The detectURL function itself should return nil for text with spaces
        XCTAssertNil(PasteboardReader.detectURL(in: "check out https://example.com today"))
    }
}

// MARK: - File Reference Preview Polish Tests

final class FileReferencePreviewPolishTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    func testSingleFileTitleIsFileName() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/report.pdf"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "report.pdf")
    }

    func testSingleFileSubtitleIsParentPath() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/Documents/report.pdf"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.subtitle, "/Users/test/Documents")
    }

    func testMultipleFilesTitleIsCount() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: [
                "file:///Users/test/a.txt",
                "file:///Users/test/b.txt",
                "file:///Users/test/c.txt"
            ],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "3 file references")
    }

    func testMultipleFilesSubtitleIsFirstName() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: [
                "file:///Users/test/alpha.txt",
                "file:///Users/test/beta.txt"
            ],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.subtitle, "alpha.txt")
    }

    func testMultipleFilesIconIsStacked() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: [
                "file:///Users/test/a.txt",
                "file:///Users/test/b.txt"
            ],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.iconName, "doc.on.doc")
    }

    func testSingleFolderIconIsFolder() {
        let icon = ClipboardNormalizer.inferFileIcon(from: ["file:///Users/test/Documents/"])
        XCTAssertEqual(icon, "folder")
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

// MARK: - URL Preview Polish Tests

final class URLPreviewPolishTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    func testURLTitleIsHost() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com/path/to/page",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "example.com")
    }

    func testURLSubtitleIsFullURL() {
        let markers = makeMarkers()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com/path/to/page",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.subtitle, "https://example.com/path/to/page")
    }

    func testURLTitleFallsBackToURLWhenNoHost() {
        let markers = makeMarkers()
        // An unusual URL that Foundation can't parse a host from
        let entry = normalizer.makeURLEntry(
            urlString: "file:///some/path",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        // file:// URLs don't have a host, so title falls back to the URL
        XCTAssertEqual(entry.preview.title, "file:///some/path")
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

// MARK: - Extract Parent Path Tests

final class ExtractParentPathTests: XCTestCase {

    func testExtractParentPath() {
        let path = ClipboardNormalizer.extractParentPath(
            from: "file:///Users/test/Documents/notes.txt"
        )
        XCTAssertEqual(path, "/Users/test/Documents")
    }

    func testExtractParentPathForRootFile() {
        let path = ClipboardNormalizer.extractParentPath(
            from: "file:///file.txt"
        )
        XCTAssertEqual(path, "/")
    }

    func testExtractParentPathReturnsNilForNonFileURL() {
        XCTAssertNil(ClipboardNormalizer.extractParentPath(from: "https://example.com"))
    }
}

// MARK: - Multiple File URL Join/Split Tests

final class MultipleFileURLStringTests: XCTestCase {

    func testSplitNewlineSeparatedFileURLs() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "file:///a.txt\nfile:///b.txt",
            previewText: "a.txt, b.txt",
            contentHash: "hash",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///a.txt\nfile:///b.txt"
        )

        let urls = entry.fileURLStrings
        XCTAssertEqual(urls.count, 2)
        XCTAssertEqual(urls[0], "file:///a.txt")
        XCTAssertEqual(urls[1], "file:///b.txt")
    }

    func testEmptyFileURLStringReturnsEmptyArray() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "",
            contentHash: "hash",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: nil
        )
        XCTAssertEqual(entry.fileURLStrings, [])
    }

    func testFileURLStringTrimsWhitespace() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "a\nb",
            previewText: "a",
            contentHash: "hash",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///a.txt \n file:///b.txt"
        )
        let urls = entry.fileURLStrings
        XCTAssertEqual(urls, ["file:///a.txt", "file:///b.txt"])
    }

    func testFileNamesExtractedFromMultipleURLs() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "a, b",
            previewText: "a, b",
            contentHash: "hash",
            kindRaw: ClipboardKind.fileReference.rawValue,
            fileURLString: "file:///Users/a/report.pdf\nfile:///Users/b/notes.txt"
        )
        let names = entry.fileNames
        XCTAssertEqual(names, ["report.pdf", "notes.txt"])
    }
}

// MARK: - Multi-File Saved History Tests

@MainActor
final class MultiFileSavedHistoryTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    func testMultipleFileRefsPersist() throws {
        let entry = makeMultiFileEntry(urls: [
            "file:///Users/test/file1.txt",
            "file:///Users/test/file2.txt"
        ])
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .fileReference)
        XCTAssertNotNil(saved.fileURLString)
        // fileURLString should contain both URLs
        XCTAssertTrue(saved.fileURLString?.contains("file1.txt") ?? false)
        XCTAssertTrue(saved.fileURLString?.contains("file2.txt") ?? false)
    }

    func testSearchMultiFileRefBySecondFileName() throws {
        _ = try store.save(makeMultiFileEntry(urls: [
            "file:///Users/test/alpha.txt",
            "file:///Users/test/beta.txt"
        ]))

        let results = try store.search("beta")
        XCTAssertEqual(results.count, 1)
    }

    func testSearchMultiFileRefByPath() throws {
        _ = try store.save(makeMultiFileEntry(urls: [
            "file:///Users/test/Documents/report.txt"
        ]))

        let results = try store.search("Documents")
        XCTAssertEqual(results.count, 1)
    }

    // MARK: - Helpers

    private func makeMultiFileEntry(urls: [String]) -> ClipboardEntry {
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
}

// MARK: - Regression Tests (Phase 9A)

final class Phase9ARegressionTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    // MARK: Text capture unchanged

    func testMakeTextEntryStillWorks() {
        let markers = makeMarkers()
        let entry = normalizer.makeTextEntry(
            text: "hello world",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )

        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
        XCTAssertEqual(entry.preview.title, "hello world")
        XCTAssertEqual(entry.preview.iconName, "text.alignleft")
        XCTAssertFalse(entry.contentHash.isEmpty)
    }

    // MARK: Copy Only default preserved

    @MainActor
    func testCopyOnlyIsAvailable() {
        // Copy Only must remain a valid paste mode option
        let mode = PasteMode.copyOnly
        XCTAssertEqual(mode.rawValue, "copyOnly")
        // Default preference in SettingsManager is copyOnly
        let settings = SettingsManager.shared
        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    // MARK: Star click isolation

    func testQuickSwitcherRowActionCasesExist() {
        let entry = makeTextEntry("test")
        let primary = QuickSwitcherRowAction.performPrimary(entry)
        let saved = QuickSwitcherRowAction.toggleSaved(entry)
        let removed = QuickSwitcherRowAction.removeSaved(entry)
        let deleted = QuickSwitcherRowAction.deleteFromSession(entry)

        // Verify enum cases compile and are distinct
        switch primary {
        case .performPrimary: break
        default: XCTFail("Expected performPrimary")
        }
        switch saved {
        case .toggleSaved: break
        default: XCTFail("Expected toggleSaved")
        }
        switch removed {
        case .removeSaved: break
        default: XCTFail("Expected removeSaved")
        }
        switch deleted {
        case .deleteFromSession: break
        default: XCTFail("Expected deleteFromSession")
        }
    }

    // MARK: Privacy: no blobs for URL/file entries

    func testURLEntryHasNoBlobRepresentations() {
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasBlobs = entry.items.flatMap { $0.representations }.contains { rep in
            if case .blob = rep.storage { return true }
            if case .data = rep.storage { return true }
            return false
        }
        XCTAssertFalse(hasBlobs, "URL entries must not contain blob/data representations")
    }

    func testFileReferenceEntryHasNoBlobRepresentations() {
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///test/file.txt"],
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasBlobs = entry.items.flatMap { $0.representations }.contains { rep in
            if case .blob = rep.storage { return true }
            if case .data = rep.storage { return true }
            return false
        }
        XCTAssertFalse(hasBlobs, "File reference entries must not contain blob/data representations")
    }

    // MARK: Shortcut customization persists

    func testShortcutDefinitionDefaultIsCmdShiftV() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertTrue(shortcut.displayString.contains("V"))
        XCTAssertTrue(shortcut.displayString.contains("\u{2318}"))
        XCTAssertTrue(shortcut.displayString.contains("\u{21E7}"))
    }

    // MARK: Session memory-only

    @MainActor
    func testSessionHistoryStoreIsInMemory() {
        let store = SessionHistoryStore(limit: 10)
        let entry = makeTextEntry("test")
        store.add(entry)
        XCTAssertEqual(store.count, 1)
        // No persistence: clearing should work without disk I/O
        store.clear()
        XCTAssertEqual(store.count, 0)
    }

    // MARK: - Helpers

    private func makeTextEntry(_ text: String) -> ClipboardEntry {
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

// MARK: - Diagnostics Tests

final class PasteboardDiagnosticsTests: XCTestCase {

    func testFormattedIncludesChangeCount() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 42,
            itemCount: 1,
            itemTypes: [["public.utf8-plain-text"]],
            hasString: true,
            hasURL: false,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: false,
            hasImage: false,
            hasPDF: false,
            pdfTypes: [],
            pdfByteCountByType: [:],
            chosenPDFType: nil,
            pdfWithinSessionCap: false,
            firstPDFTypeOrder: [],
            imageTypes: [],
            imageByteCountByType: [:],
            chosenImageType: nil,
            imageWithinSessionCap: false,
            rtfByteCount: nil,
            htmlByteCount: nil,
            plainStringByteCount: 10,
            firstItemTypeOrder: ["public.utf8-plain-text"],
            firstItemImageTypeOrder: [],
            stringPreview: "hello",
            captureCandidate: nil
        )
        let formatted = snap.formatted()
        XCTAssertTrue(formatted.contains("changeCount: 42"))
        XCTAssertTrue(formatted.contains("itemCount: 1"))
        XCTAssertTrue(formatted.contains("hasString: true"))
        XCTAssertTrue(formatted.contains("public.utf8-plain-text"))
    }

    func testFormattedIncludesItemTypes() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
            itemCount: 2,
            itemTypes: [["public.utf8-plain-text"], ["public.url"]],
            hasString: true,
            hasURL: true,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: false,
            hasImage: false,
            hasPDF: false,
            pdfTypes: [],
            pdfByteCountByType: [:],
            chosenPDFType: nil,
            pdfWithinSessionCap: false,
            firstPDFTypeOrder: [],
            imageTypes: [],
            imageByteCountByType: [:],
            chosenImageType: nil,
            imageWithinSessionCap: false,
            rtfByteCount: nil,
            htmlByteCount: nil,
            plainStringByteCount: nil,
            firstItemTypeOrder: ["public.utf8-plain-text"],
            firstItemImageTypeOrder: [],
            stringPreview: nil,
            captureCandidate: nil
        )
        let formatted = snap.formatted()
        XCTAssertTrue(formatted.contains("item 0:"))
        XCTAssertTrue(formatted.contains("item 1:"))
        XCTAssertTrue(formatted.contains("public.url"))
    }

    func testSnapshotDoesNotReadFileContents() {
        // Testing that the snapshot struct itself doesn't have any file-content
        // fields — it's purely type metadata and a short string preview.
        // The mirror confirms the fields are lightweight.
        let mirror = Mirror(reflecting: PasteboardDiagnosticSnapshot(
            changeCount: 0, itemCount: 0, itemTypes: [],
            hasString: false, hasURL: false, hasFileURL: false,
            hasRTF: false, hasHTML: false,
            hasImage: false, hasPDF: false, pdfTypes: [], pdfByteCountByType: [:],
            chosenPDFType: nil, pdfWithinSessionCap: false, firstPDFTypeOrder: [],
            imageTypes: [], imageByteCountByType: [:],
            chosenImageType: nil, imageWithinSessionCap: false,
            rtfByteCount: nil, htmlByteCount: nil, plainStringByteCount: nil,
            firstItemTypeOrder: [], firstItemImageTypeOrder: [],
            stringPreview: nil, captureCandidate: nil
        ))
        let fieldNames = mirror.children.compactMap { $0.label }
        XCTAssertTrue(fieldNames.contains("changeCount"))
        XCTAssertTrue(fieldNames.contains("itemTypes"))
        // No "fileContents", "blobData", "rawData", etc.
        XCTAssertFalse(fieldNames.contains { $0.lowercased().contains("content") })
    }

    func testFormattedHandlesEmptySnapshot() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 0,
            itemCount: 0,
            itemTypes: [],
            hasString: false,
            hasURL: false,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: false,
            hasImage: false,
            hasPDF: false,
            pdfTypes: [],
            pdfByteCountByType: [:],
            chosenPDFType: nil,
            pdfWithinSessionCap: false,
            firstPDFTypeOrder: [],
            imageTypes: [],
            imageByteCountByType: [:],
            chosenImageType: nil,
            imageWithinSessionCap: false,
            rtfByteCount: nil,
            htmlByteCount: nil,
            plainStringByteCount: nil,
            firstItemTypeOrder: [],
            firstItemImageTypeOrder: [],
            stringPreview: nil,
            captureCandidate: nil
        )
        let formatted = snap.formatted()
        XCTAssertTrue(formatted.contains("changeCount: 0"))
        XCTAssertTrue(formatted.contains("itemCount: 0"))
    }
}
