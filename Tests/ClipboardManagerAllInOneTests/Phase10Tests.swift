import XCTest
@testable import ClipboardManagerAllInOne

// MARK: - FormattedTextExtractor Tests

final class FormattedTextExtractorTests: XCTestCase {

    // MARK: - RTF Extraction

    func testRTFToPlainText() {
        // Basic RTF: "Hello World" in 12pt Helvetica
        let rtfData = makeBasicRTFData("Hello World")
        guard let data = rtfData else {
            XCTFail("Failed to create RTF test data")
            return
        }
        let result = FormattedTextExtractor.plainTextFromRTF(data)
        XCTAssertNotNil(result)
        XCTAssertTrue(result?.contains("Hello") ?? false)
    }

    func testRTFEmptyDataReturnsNil() {
        let result = FormattedTextExtractor.plainTextFromRTF(Data())
        XCTAssertNil(result)
    }

    // MARK: - HTML Extraction

    func testHTMLToPlainText() {
        let html = "<html><body><p>Hello World</p></body></html>"
        guard let data = html.data(using: .utf8) else {
            XCTFail("Failed to encode HTML")
            return
        }
        let result = FormattedTextExtractor.plainTextFromHTML(data)
        XCTAssertNotNil(result)
        XCTAssertTrue(result?.contains("Hello") ?? false)
    }

    func testHTMLEmptyDataReturnsNil() {
        let result = FormattedTextExtractor.plainTextFromHTML(Data())
        XCTAssertNil(result)
    }

    func testHTMLWithBoldText() {
        let html = "<html><body><b>Bold</b> and <i>italic</i></body></html>"
        guard let data = html.data(using: .utf8) else {
            XCTFail("Failed to encode HTML")
            return
        }
        let result = FormattedTextExtractor.plainTextFromHTML(data)
        XCTAssertNotNil(result)
        XCTAssertTrue(result?.contains("Bold") ?? false)
        XCTAssertTrue(result?.contains("italic") ?? false)
    }

    // MARK: - Conservative HTML String Fallback

    func testConservativeHTMLStripsTags() {
        let html = "<p>Hello <b>World</b></p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Hello"))
        XCTAssertTrue(result.contains("World"))
        XCTAssertFalse(result.contains("<b>"))
    }

    func testConservativeHTMLStripsScriptTags() {
        let html = "<html><script>alert('xss')</script><p>Safe content</p></html>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Safe content"))
        XCTAssertFalse(result.contains("alert"))
        XCTAssertFalse(result.contains("script"))
    }

    func testConservativeHTMLStripsStyleTags() {
        let html = "<html><style>.red{color:red}</style><p>Text</p></html>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Text"))
        XCTAssertFalse(result.contains(".red"))
    }

    func testConservativeHTMLStripsComments() {
        let html = "<!-- secret --><p>Visible</p><!-- also secret -->"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Visible"))
        XCTAssertFalse(result.contains("secret"))
    }

    func testConservativeHTMLDecodesAmpersand() {
        let html = "&amp; &lt;div&gt;"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "& <div>")
    }

    func testConservativeHTMLDecodesNumericEntities() {
        let html = "&#65;&#66;&#67;"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "ABC")
    }

    func testConservativeHTMLDecodesNbsp() {
        let html = "word&nbsp;word"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "word word")
    }

    func testConservativeHTMLBlockTagsBecomeNewlines() {
        let html = "<p>First</p><p>Second</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("First"))
        XCTAssertTrue(result.contains("Second"))
        // Should have a newline separating paragraphs
        let lines = result.components(separatedBy: "\n")
        XCTAssertGreaterThanOrEqual(lines.count, 2)
    }

    func testConservativeHTMLEmptyStringReturnsEmpty() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("")
        XCTAssertEqual(result, "")
    }

    // MARK: - Helpers

    /// Create minimal RTF data from plain text without relying on AppKit font rendering.
    private func makeBasicRTFData(_ text: String) -> Data? {
        let rtf = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Helvetica;}} \\f0\\fs24 \(text)}"
        return rtf.data(using: .utf8)
    }
}

// MARK: - Capture Planner Tests (Phase 10)

final class Phase10CapturePlannerTests: XCTestCase {

    // MARK: - Rich Text / RTF priority

    func testRTFBeatsPlainText() {
        let rtfData = makeTestRTFData("Formatted Text")
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: "Formatted Text"
        )
        switch candidate {
        case .richText(_, let text, _):
            XCTAssertEqual(text, "Formatted Text")
        default:
            XCTFail("Expected richText candidate, got \(candidate)")
        }
    }

    func testRTFBeatsPlainTextEvenWithoutPlainTextOnPasteboard() {
        let rtfData = makeTestRTFData("Extracted from RTF")
        // No plainText provided — extraction should work from the RTF data itself
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: nil
        )
        switch candidate {
        case .richText(_, let text, _):
            XCTAssertTrue(text.contains("Extracted"))
        default:
            XCTFail("Expected richText candidate, got \(candidate)")
        }
    }

    func testHTMLBeatsPlainText() {
        let htmlData = "<html><body>HTML content</body></html>".data(using: .utf8)!
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: "HTML content"
        )
        switch candidate {
        case .html(_, let text):
            XCTAssertTrue(text.contains("HTML"))
        default:
            XCTFail("Expected html candidate, got \(candidate)")
        }
    }

    // MARK: - Priority ordering

    func testFileReferenceBeatsRTF() {
        let rtfData = makeTestRTFData("Text")
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///test.txt"],
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: "Text"
        )
        switch candidate {
        case .fileReference(let urls):
            XCTAssertEqual(urls, ["file:///test.txt"])
        default:
            XCTFail("Expected fileReference, got \(candidate)")
        }
    }

    func testURLTypeBeatsRTF() {
        let rtfData = makeTestRTFData("Text")
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            rtfData: rtfData,
            htmlData: nil,
            plainText: "https://example.com"
        )
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testRTFBeatsHTMLWhenBothPresent() {
        let rtfData = makeTestRTFData("RTF content")
        let htmlData = "<html><body>HTML content</body></html>".data(using: .utf8)!
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: htmlData,
            plainText: "Content"
        )
        switch candidate {
        case .richText(let rtf, let text, let html):
            // RTF should beat HTML when both are present
            XCTAssertFalse(rtf.isEmpty, "RTF data should not be empty")
            XCTAssertNotNil(html, "HTML data should be included alongside RTF")
            XCTAssertFalse(text.isEmpty, "Extracted text should not be empty")
        default:
            XCTFail("Expected richText with htmlData, got \(candidate)")
        }
    }

    func testURLTypeBeatsHTMLWhenExplicitURLExists() {
        let htmlData = "<html><a href='https://example.com'>link</a></html>".data(using: .utf8)!
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            rtfData: nil,
            htmlData: htmlData,
            plainText: "https://example.com"
        )
        // Explicit URL type should win over HTML
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testHTMLBeatsPlainTextURL() {
        // When HTML is present but no explicit URL type, HTML should win over
        // plain text URL detection
        let htmlData = "<html><body>Formatted link text</body></html>".data(using: .utf8)!
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: "https://example.com"
        )
        switch candidate {
        case .html(_, let text):
            // HTML wins because it's formatted content, not just a URL address
            XCTAssertTrue(text.contains("Formatted"))
        default:
            XCTFail("Expected html candidate, got \(candidate)")
        }
    }

    func testPlainTextURLStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: "https://example.com/page"
        )
        XCTAssertEqual(candidate, .url("https://example.com/page"))
    }

    func testPlainTextFallbackStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .plainText("hello world"))
    }

    // MARK: - 1 MB safety cap

    func testRTFOversizeFallsBackToPlainText() {
        // Create RTF data that exceeds 1 MB
        let oversizedPlain = String(repeating: "A", count: 1_500_000)
        let rtfData = makeTestRTFData(oversizedPlain)
        if rtfData.count > ClipboardCapturePlanner.maxFormattedDataSize {
            // Should skip RTF due to size cap and fall to plain text
            let candidate = ClipboardCapturePlanner.chooseCandidate(
                fileURLs: nil,
                url: nil,
                rtfData: rtfData,
                htmlData: nil,
                plainText: "hello world"
            )
            XCTAssertEqual(candidate, .plainText("hello world"))
        } else {
            // If compression made it smaller than 1 MB, the RTF should still be captured
            let candidate = ClipboardCapturePlanner.chooseCandidate(
                fileURLs: nil, url: nil, rtfData: rtfData, htmlData: nil,
                plainText: "Test"
            )
            switch candidate {
            case .richText: break
            default: XCTFail("Small RTF should still be captured as richText")
            }
        }
    }

    func testHTMLOversizeFallsBackToPlainText() {
        // Create HTML data that exceeds 1 MB
        let oversized = String(repeating: "x", count: 1_500_000)
        let htmlData = "<html><body>\(oversized)</body></html>".data(using: .utf8)!
        XCTAssertGreaterThan(htmlData.count, ClipboardCapturePlanner.maxFormattedDataSize)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: "hello world"
        )
        XCTAssertEqual(candidate, .plainText("hello world"))
    }

    // MARK: - Helpers

    /// Create minimal RTF data from plain text without relying on AppKit font rendering.
    private func makeTestRTFData(_ text: String) -> Data {
        let rtf = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Helvetica;}} \\f0\\fs24 \(text)}"
        return rtf.data(using: .utf8) ?? Data()
    }
}

// MARK: - Normalizer Tests (Phase 10)

final class Phase10NormalizerTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    // MARK: - Rich Text Entry

    func testRichTextEntryKind() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let markers = makeMarkers()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Rich content",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .richText)
    }

    func testRichTextEntryIcon() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let markers = makeMarkers()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Rich content",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.iconName, "doc.richtext")
    }

    func testRichTextEntrySubtitle() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let markers = makeMarkers()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Rich content",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.subtitle, "Rich Text")
    }

    func testRichTextEntryTitleIsPlainText() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let markers = makeMarkers()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Hello formatted world",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "Hello formatted world")
    }

    func testRichTextWithHTMLEntry() {
        let rtfData = Data([0x01])
        let htmlData = Data([0x02])
        let markers = makeMarkers()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Both formats",
            htmlData: htmlData,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        // Should have RTF, HTML, and plain text representations
        let typeIDs = entry.items.flatMap { $0.representations }.map { $0.typeIdentifier }
        XCTAssertTrue(typeIDs.contains("public.rtf"))
        XCTAssertTrue(typeIDs.contains("public.html"))
        XCTAssertTrue(typeIDs.contains("public.utf8-plain-text"))
    }

    // MARK: - HTML Entry

    func testHTMLEntryKind() {
        let htmlData = Data([0x01])
        let markers = makeMarkers()
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "HTML content",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .html)
    }

    func testHTMLEntryIcon() {
        let htmlData = Data([0x01])
        let markers = makeMarkers()
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "HTML",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.iconName, "doc.richtext")
    }

    func testHTMLEntrySubtitle() {
        let htmlData = Data([0x01])
        let markers = makeMarkers()
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "HTML",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.subtitle, "HTML")
    }

    // MARK: - Hash includes kind and formatting

    func testSamePlainTextDifferentRTFProducesDifferentHash() {
        let rtf1 = Data([0x01, 0x02])
        let rtf2 = Data([0x01, 0x03])
        let hash1 = ClipboardNormalizer.computeFormattedHash(
            plainText: "Hello", rtfData: rtf1, htmlData: nil, kind: .richText
        )
        let hash2 = ClipboardNormalizer.computeFormattedHash(
            plainText: "Hello", rtfData: rtf2, htmlData: nil, kind: .richText
        )
        XCTAssertNotEqual(hash1, hash2)
    }

    func testSameFormattedTextDeduplicates() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let hash1 = ClipboardNormalizer.computeFormattedHash(
            plainText: "Hello", rtfData: rtfData, htmlData: nil, kind: .richText
        )
        let hash2 = ClipboardNormalizer.computeFormattedHash(
            plainText: "Hello", rtfData: rtfData, htmlData: nil, kind: .richText
        )
        XCTAssertEqual(hash1, hash2)
    }

    func testKindIncludedInFormattedHash() {
        let data = Data([0x01])
        let richHash = ClipboardNormalizer.computeFormattedHash(
            plainText: "Test", rtfData: data, htmlData: data, kind: .richText
        )
        let htmlHash = ClipboardNormalizer.computeFormattedHash(
            plainText: "Test", rtfData: nil, htmlData: data, kind: .html
        )
        // Different kinds should produce different hashes
        XCTAssertNotEqual(richHash, htmlHash)
    }

    // MARK: - Plain text unchanged

    func testPlainTextEntryStillWorks() {
        let markers = makeMarkers()
        let entry = normalizer.makeTextEntry(
            text: "hello",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
        XCTAssertEqual(entry.preview.iconName, "text.alignleft")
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

// MARK: - Saved History Tests (Phase 10)

@MainActor
final class Phase10SavedHistoryTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    // MARK: - Save Rich Text

    func testSaveRichTextEntry() throws {
        let entry = makeRichTextEntry()
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .richText)
        XCTAssertNotNil(saved.richTextData)
        XCTAssertEqual(saved.plainText, "Rich text sample")
    }

    func testSaveHTMLEntry() throws {
        let entry = makeHTMLEntry()
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .html)
        XCTAssertNotNil(saved.htmlData)
        XCTAssertEqual(saved.plainText, "HTML content here")
    }

    func testFetchRichTextEntry() throws {
        let entry = makeRichTextEntry()
        _ = try store.save(entry)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.kind, .richText)
        XCTAssertNotNil(all.first?.richTextData)
    }

    func testFetchHTMLEntry() throws {
        let entry = makeHTMLEntry()
        _ = try store.save(entry)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.kind, .html)
        XCTAssertNotNil(all.first?.htmlData)
    }

    // MARK: - Search

    func testSearchRichTextByPlainText() throws {
        _ = try store.save(makeRichTextEntry(plainText: "Unique phrase alpha"))
        _ = try store.save(makeRichTextEntry(plainText: "Another phrase beta"))

        let results = try store.search("alpha")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.plainText, "Unique phrase alpha")
    }

    func testSearchHTMLByPlainText() throws {
        _ = try store.save(makeHTMLEntry(plainText: "HTML searchable text"))

        let results = try store.search("searchable")
        XCTAssertEqual(results.count, 1)
    }

    // MARK: - Duplicate prevention

    func testDuplicateRichTextPrevented() throws {
        let entry = makeRichTextEntry()
        let first = try store.save(entry)
        let second = try store.save(entry)

        // Same contentHash should return the existing record
        XCTAssertEqual(first.id, second.id)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
    }

    func testDuplicateHTMLPrevented() throws {
        let entry = makeHTMLEntry()
        _ = try store.save(entry)
        _ = try store.save(entry)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
    }

    // MARK: - Legacy compatibility

    func testLegacyPlainTextCompatibility() throws {
        // Create a saved entry with no kindRaw (simulating pre-Phase-9 entry)
        let entry = makeTextEntry()
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .plainText)
        // Should fall back to plainText icon
        XCTAssertEqual(saved.iconName, "text.alignleft")
    }

    // MARK: - Clear works

    func testClearDeletesRichText() throws {
        _ = try store.save(makeRichTextEntry())
        _ = try store.save(makeHTMLEntry())

        try store.clearAll()

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 0)
    }

    // MARK: - Delete works

    func testDeleteRichTextEntry() throws {
        let saved = try store.save(makeRichTextEntry())
        try store.delete(id: saved.id)

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 0)
    }

    // MARK: - Helpers

    private func makeRichTextEntry(plainText: String = "Rich text sample") -> ClipboardEntry {
        let markers = makeMarkers()
        let rtfData = Data([0x01, 0x02, 0x03])
        return ClipboardNormalizer().makeRichTextEntry(
            rtfData: rtfData,
            plainText: plainText,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeHTMLEntry(plainText: String = "HTML content here") -> ClipboardEntry {
        let markers = makeMarkers()
        let htmlData = Data([0x04, 0x05, 0x06])
        return ClipboardNormalizer().makeHTMLEntry(
            htmlData: htmlData,
            plainText: plainText,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeTextEntry() -> ClipboardEntry {
        let markers = makeMarkers()
        return ClipboardNormalizer().makeTextEntry(
            text: "hello",
            source: .unknown,
            markers: markers,
            changeCount: 1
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

// MARK: - SavedHistoryEntry Icon Tests

final class SavedHistoryEntryIconTests: XCTestCase {

    func testRichTextIcon() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "test",
            previewText: "test",
            contentHash: "hash",
            kindRaw: ClipboardKind.richText.rawValue,
            richTextData: Data([0x01])
        )
        XCTAssertEqual(entry.iconName, "doc.richtext")
    }

    func testHTMLIcon() {
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "test",
            previewText: "test",
            contentHash: "hash",
            kindRaw: ClipboardKind.html.rawValue,
            htmlData: Data([0x01])
        )
        XCTAssertEqual(entry.iconName, "doc.richtext")
    }
}

// MARK: - Regression Tests (Phase 10)

final class Phase10RegressionTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    // MARK: - URL tests still pass

    func testURLDetectionStillWorks() {
        let result = PasteboardReader.detectURL(in: "https://example.com")
        XCTAssertEqual(result, "https://example.com")
    }

    func testLocalhostURLStillDetected() {
        let result = PasteboardReader.detectURL(in: "http://localhost:8080")
        XCTAssertEqual(result, "http://localhost:8080")
    }

    func testIPv6LoopbackStillDetected() {
        let result = PasteboardReader.detectURL(in: "http://[::1]:3000")
        XCTAssertEqual(result, "http://[::1]:3000")
    }

    // MARK: - File reference tests still pass

    func testFileReferenceEntryStillWorks() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///test.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
    }

    func testMultipleFileReferencesStillWork() {
        let markers = makeMarkers()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///a.txt", "file:///b.txt"],
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
        XCTAssertEqual(entry.preview.title, "2 file references")
    }

    // MARK: - Shortcut customization still persists

    func testShortcutDefinitionDefaultStillCmdShiftV() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertTrue(shortcut.displayString.contains("V"))
        XCTAssertTrue(shortcut.displayString.contains("\u{2318}"))
        XCTAssertTrue(shortcut.displayString.contains("\u{21E7}"))
    }

    // MARK: - Star click still does not paste

    func testQuickSwitcherRowActionToggleSavedStillExists() {
        let entry = makeTextEntry("test")
        let action = QuickSwitcherRowAction.toggleSaved(entry)
        switch action {
        case .toggleSaved: break
        default: XCTFail("Expected toggleSaved")
        }
    }

    // MARK: - Copy Only still works

    @MainActor
    func testCopyOnlyModeStillDefault() {
        let mode = PasteMode.copyOnly
        XCTAssertEqual(mode.rawValue, "copyOnly")
        let settings = SettingsManager.shared
        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    // MARK: - Automatic Paste fallback still works

    @MainActor
    func testPasteDirectlyModeExists() {
        let mode = PasteMode.pasteDirectly
        XCTAssertEqual(mode.rawValue, "pasteDirectly")
    }

    // MARK: - Privacy: no blobs for rich text and HTML entries

    func testRichTextEntryHasNoBlobRepresentations() {
        let rtfData = Data([0x01])
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasBlobs = entry.items.flatMap { $0.representations }.contains { rep in
            if case .blob = rep.storage { return true }
            return false
        }
        XCTAssertFalse(hasBlobs, "Rich text entries must not contain blob representations")
    }

    func testHTMLEntryHasNoBlobRepresentations() {
        let htmlData = Data([0x01])
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasBlobs = entry.items.flatMap { $0.representations }.contains { rep in
            if case .blob = rep.storage { return true }
            return false
        }
        XCTAssertFalse(hasBlobs, "HTML entries must not contain blob representations")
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
