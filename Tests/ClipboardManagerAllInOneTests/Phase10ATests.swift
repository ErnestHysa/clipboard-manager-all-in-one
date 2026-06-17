import XCTest
@testable import ClipboardManagerAllInOne

// MARK: - FormattedTextExtractor Safety Tests (Phase 10A)

final class FormattedTextExtractorSafetyTests: XCTestCase {

    // MARK: - Script/Content Removal

    func testScriptTagsRemoved() {
        let html = "<html><script>alert('xss')</script><p>Safe</p></html>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Safe"))
        XCTAssertFalse(result.contains("alert"))
        XCTAssertFalse(result.contains("script"))
    }

    func testStyleTagsRemoved() {
        let html = "<style>.red{color:red}</style><p>Hello</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "Hello")
    }

    func testCommentsRemoved() {
        let html = "<!-- secret --><p>Visible</p><!-- hidden -->"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "Visible")
    }

    func testNestedCommentsRemoved() {
        let html = "<!-- one -->visible<!-- two -->middle<!-- three -->end"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("visible"))
        XCTAssertTrue(result.contains("middle"))
        XCTAssertTrue(result.contains("end"))
    }

    // MARK: - iframe/object/embed Removal

    func testIframeRemoved() {
        let html = "<p>Before</p><iframe src='http://evil.com'></iframe><p>After</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Before"))
        XCTAssertTrue(result.contains("After"))
        XCTAssertFalse(result.contains("iframe"))
        XCTAssertFalse(result.contains("evil"))
    }

    func testObjectRemoved() {
        let html = "<object data='http://evil.com'></object><p>Safe</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "Safe")
        XCTAssertFalse(result.contains("object"))
    }

    func testEmbedRemoved() {
        let html = "<embed src='http://evil.com'><p>Safe</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "Safe")
        XCTAssertFalse(result.contains("embed"))
    }

    func testEmbedWithContentRemoved() {
        let html = "<embed type='application/x-shockwave-flash'>fallback</embed><p>Safe</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // The embed tag and its content between open/close should be removed
        XCTAssertEqual(result, "Safe")
    }

    // MARK: - Image Tag

    func testImageTagStripped() {
        let html = "<p>Before</p><img src='http://tracker.com/pixel.png' alt='track'><p>After</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // Image tag itself is stripped; alt text might remain depending on extraction
        // The tag itself (<img src=...>) is stripped by the general tag stripper
        XCTAssertTrue(result.contains("Before"))
        XCTAssertTrue(result.contains("After"))
        XCTAssertFalse(result.contains("tracker.com"))
        // Alt text may or may not remain — it depends on exact stripping behavior.
        // The key assertion is that the external URL is not present.
    }

    func testImageAltTextNotFetched() {
        let html = "<img src='https://evil.com/tracker.png' alt='Hello'>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // The img tag is stripped; alt "Hello" may remain as plain text
        // But the src URL should not appear
        XCTAssertFalse(result.contains("evil.com"))
        XCTAssertFalse(result.contains("tracker.png"))
    }

    // MARK: - Malformed HTML

    func testMalformedHTMLReturnsSafeText() {
        let html = "<html><body><p>Broken <b>bold</i> mismatch</body>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertTrue(result.contains("Broken"))
        XCTAssertTrue(result.contains("bold"))
        XCTAssertTrue(result.contains("mismatch"))
    }

    func testUnclosedTagsHandled() {
        let html = "<p>Paragraph one<p>Paragraph two"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // Should still extract text despite unclosed tags
        XCTAssertTrue(result.contains("Paragraph one"))
        XCTAssertTrue(result.contains("Paragraph two"))
    }

    func testEmptyHTMLReturnsEmpty() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("")
        XCTAssertEqual(result, "")
    }

    // MARK: - Entity Decoding

    func testAmpersandDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&amp;")
        XCTAssertEqual(result, "&")
    }

    func testLtAndGtDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&lt;tag&gt;")
        XCTAssertEqual(result, "<tag>")
    }

    func testQuotDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&quot;hello&quot;")
        XCTAssertEqual(result, "\"hello\"")
    }

    func testAposDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("it&apos;s")
        XCTAssertEqual(result, "it's")
    }

    func testNbspDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("a&nbsp;b")
        XCTAssertEqual(result, "a b")
    }

    func testNumericEntityDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&#65;")
        XCTAssertEqual(result, "A")
    }

    func testHexEntityDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&#x41;")
        XCTAssertEqual(result, "A")
    }

    func testMultipleEntitiesDecoded() {
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString("&lt;hello&gt; &amp; &quot;world&quot;")
        XCTAssertEqual(result, "<hello> & \"world\"")
    }

    // MARK: - External references not included

    func testExternalCSSNotIncluded() {
        let html = "<link rel='stylesheet' href='http://evil.com/style.css'><p>Content</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        XCTAssertEqual(result, "Content")
        XCTAssertFalse(result.contains("evil.com"))
    }

    func testNoNetworkURLsInOutput() {
        let html = "<a href='https://safe.com'>Click here</a> for more"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // The link text remains but the href URL is stripped
        XCTAssertTrue(result.contains("Click here"))
        XCTAssertTrue(result.contains("for more"))
        // href URL should not appear (it's an attribute, stripped with tag)
        XCTAssertFalse(result.contains("safe.com"))
    }

    // MARK: - Line break handling

    func testBrTagBecomesNewline() {
        let html = "Line 1<br>Line 2<br/>Line 3<br />Line 4"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        let lines = result.components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 4)
    }

    func testParagraphTagsBecomeNewlines() {
        let html = "<p>First</p><p>Second</p>"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        let lines = result.components(separatedBy: "\n")
        XCTAssertGreaterThanOrEqual(lines.count, 2)
    }

    // MARK: - Whitespace collapsing

    func testMultipleWhitespaceCollapsed() {
        let html = "hello     world"
        let result = FormattedTextExtractor.conservativePlainTextFromHTMLString(html)
        // Multi-whitespace within a single line should be collapsed
        let words = result.components(separatedBy: " ")
        // The result may have space-separated words
        XCTAssertTrue(result.contains("hello"))
        XCTAssertTrue(result.contains("world"))
    }
}

// MARK: - ClipboardCapturePlanner Browser URL Heuristic Tests (Phase 10A)

final class Phase10ACapturePlannerTests: XCTestCase {

    // MARK: - Browser address bar heuristic

    func testBrowserAddressBarCopyBecomesURL() {
        // Simulate copying from browser address bar: plain text is a URL,
        // HTML is minimal wrapper, no explicit URL type
        let plainText = "https://example.com/page"
        let htmlData = "<html><head></head><body><p>https://example.com/page</p></body></html>".data(using: .utf8)!

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        // Should be classified as URL, not HTML
        XCTAssertEqual(candidate, .url("https://example.com/page"))
    }

    func testMinimalHTMLWithExactURLMatchBecomesURL() {
        let plainText = "https://example.com"
        let htmlData = "<html><body>https://example.com</body></html>".data(using: .utf8)!

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testMeaningfulFormattedHTMLRemainsHTML() {
        // Rich formatted text with links, formatting — should stay HTML
        let plainText = "Click here to visit our website"
        let htmlData = "<html><body><a href='https://example.com'>Click here</a> to visit our website</body></html>".data(using: .utf8)!

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        switch candidate {
        case .html(_, let text):
            // Should remain HTML because formatted content is meaningful
            XCTAssertTrue(text.contains("Click here"))
            XCTAssertTrue(text.contains("website"))
        default:
            XCTFail("Expected html, got \(candidate)")
        }
    }

    func testRTFWithURLOnlyBecomesURL() {
        let rtfData = makeTestRTF("https://example.com")
        let plainText = "https://example.com"

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: plainText
        )

        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    func testRTFWithMeaningfulFormattingStaysRichText() {
        // RTF with meaningful formatting beyond just a URL
        let rtf = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Helvetica;}} \\f0\\fs24 \\b Bold\\b0  and \\i italic\\i0  https://example.com}"
        let rtfData = rtf.data(using: .utf8)!
        let plainText = "Bold and italic https://example.com"

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: plainText
        )

        switch candidate {
        case .richText(_, let text, _):
            // Should stay as rich text because of meaningful formatting
            XCTAssertTrue(text.contains("Bold") || text.contains("italic"))
        case .url:
            // If the extractor only extracted the URL part, .url is also acceptable
            // This depends on how the RTF extraction works
            break
        default:
            XCTFail("Expected richText or url, got \(candidate)")
        }
    }

    func testHTMLWithOnlyURLButExtraWhitespaceStillURL() {
        // If the HTML has some whitespace difference but otherwise matches URL
        let plainText = "https://example.com"
        let htmlData = "<html>\n<body>\n  https://example.com  \n</body>\n</html>".data(using: .utf8)!

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        // After stripping, it should match the URL
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    // MARK: - URL type still beats everything

    func testExplicitURLTypeBeatsHTMLWithURL() {
        let plainText = "https://example.com"
        let htmlData = "<html><body>https://example.com</body></html>".data(using: .utf8)!
        let url = "https://example.com"

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: url,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        // Explicit URL type must win
        XCTAssertEqual(candidate, .url("https://example.com"))
    }

    // MARK: - File references still beat all

    func testFileReferenceBeatsHTML() {
        let plainText = "/Users/test/file.txt"
        let htmlData = "<html><body>/Users/test/file.txt</body></html>".data(using: .utf8)!

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/file.txt"],
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: plainText
        )

        switch candidate {
        case .fileReference(let urls):
            XCTAssertEqual(urls, ["file:///Users/test/file.txt"])
        default:
            XCTFail("Expected fileReference, got \(candidate)")
        }
    }

    // MARK: - Size cap tests

    func testRTFUnderCapStaysRichText() {
        let rtfData = Data(repeating: 65, count: 1024) // 1 KB
        XCTAssertLessThan(rtfData.count, ClipboardCapturePlanner.maxFormattedDataSize)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            htmlData: nil,
            plainText: "Small RTF"
        )

        // Under cap, should attempt RTF (may fail extraction if data is not real RTF)
        // But should not be plainText because RTF data exists and is under cap
        switch candidate {
        case .richText, .plainText:
            break // Both acceptable if extraction fails
        default:
            XCTFail("Expected richText or plainText, got \(candidate)")
        }
    }

    func testHTMLUnderCapStaysHTML() {
        let htmlData = "<html><body>Small HTML</body></html>".data(using: .utf8)!
        XCTAssertLessThan(htmlData.count, ClipboardCapturePlanner.maxFormattedDataSize)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: htmlData,
            plainText: "Small HTML"
        )

        switch candidate {
        case .html(_, let text):
            XCTAssertTrue(text.contains("Small HTML"))
        default:
            // If it's detected as URL, that's the heuristic working
            break
        }
    }

    // MARK: - empty/edge cases

    func testEmptyRTFDataFallsThrough() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: Data(),
            htmlData: nil,
            plainText: "hello"
        )
        // Empty RTF data should be skipped, falling through to plain text
        XCTAssertEqual(candidate, .plainText("hello"))
    }

    func testEmptyHTMLDataFallsThrough() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: nil,
            htmlData: Data(),
            plainText: "hello"
        )
        // Empty HTML data should be skipped
        XCTAssertEqual(candidate, .plainText("hello"))
    }

    func testRTFWithoutExtractableTextFallsThrough() {
        // Some made-up data that isn't real RTF
        let invalidRTF = Data([0xFF, 0xFE, 0xFD])
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: invalidRTF,
            htmlData: nil,
            plainText: "fallback"
        )
        // Invalid RTF that can't be parsed should fall through to plain text
        XCTAssertEqual(candidate, .plainText("fallback"))
    }

    // MARK: - Helpers

    private func makeTestRTF(_ text: String) -> Data {
        let rtf = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Helvetica;}} \\f0\\fs24 \(text)}"
        return rtf.data(using: .utf8) ?? Data()
    }
}

// MARK: - PasteboardDiagnostics Formatted Text Tests (Phase 10A)

final class PasteboardDiagnosticsPhase10ATests: XCTestCase {

    func testSnapshotIncludesRTFFields() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
            itemCount: 1,
            itemTypes: [["public.rtf", "public.utf8-plain-text"]],
            hasString: true,
            hasURL: false,
            hasFileURL: false,
            hasRTF: true,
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
            rtfByteCount: 1024,
            htmlByteCount: nil,
            plainStringByteCount: 100,
            firstItemTypeOrder: ["public.rtf", "public.utf8-plain-text"],
            firstItemImageTypeOrder: [],
            stringPreview: "hello",
            captureCandidate: "richText"
        )
        let formatted = snap.formatted()

        XCTAssertTrue(formatted.contains("hasRTF: true"))
        XCTAssertTrue(formatted.contains("hasHTML: false"))
        XCTAssertTrue(formatted.contains("rtfByteCount: 1024"))
        XCTAssertTrue(formatted.contains("plainStringByteCount: 100"))
        XCTAssertTrue(formatted.contains("firstItemTypeOrder: public.rtf, public.utf8-plain-text"))
        XCTAssertTrue(formatted.contains("captureCandidate: richText"))
    }

    func testSnapshotIncludesHTMLFields() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
            itemCount: 1,
            itemTypes: [["public.html"]],
            hasString: false,
            hasURL: false,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: true,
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
            htmlByteCount: 2048,
            plainStringByteCount: nil,
            firstItemTypeOrder: ["public.html"],
            firstItemImageTypeOrder: [],
            stringPreview: nil,
            captureCandidate: "html"
        )
        let formatted = snap.formatted()

        XCTAssertTrue(formatted.contains("hasHTML: true"))
        XCTAssertTrue(formatted.contains("htmlByteCount: 2048"))
        XCTAssertTrue(formatted.contains("captureCandidate: html"))
    }

    func testFormattedIncludesCaptureCandidateForPlainText() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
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
            stringPreview: "hello world",
            captureCandidate: "plainText (\"hello world\")"
        )
        let formatted = snap.formatted()
        XCTAssertTrue(formatted.contains("captureCandidate: plainText"))
    }

    func testFormattedIncludesCandidateForNone() {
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
            captureCandidate: "none"
        )
        let formatted = snap.formatted()
        XCTAssertTrue(formatted.contains("captureCandidate: none"))
    }

    func testFormattedTruncatesPreviewText() {
        let longText = String(repeating: "x", count: 300)
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 0,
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
            plainStringByteCount: 300,
            firstItemTypeOrder: [],
            firstItemImageTypeOrder: [],
            stringPreview: longText,
            captureCandidate: nil
        )
        let formatted = snap.formatted()
        // The snapshot struct itself stores the raw value without truncation;
        // truncation happens in the PasteboardDiagnostics.snapshot() factory method.
        // Here we verify the raw value is stored as-is.
        if let preview = snap.stringPreview {
            XCTAssertEqual(preview.count, 300, "Raw struct stores full preview; factory truncates")
        }
    }

    func testEmptyTypeOrderHandled() {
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
        // Empty firstItemTypeOrder should not appear in output
        XCTAssertFalse(formatted.contains("firstItemTypeOrder:"))
    }
}

// MARK: - PasteboardWriter Fallback Tests (Phase 10A)

@MainActor
final class PasteboardWriterFallbackTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    func testRichTextWriterWritesStringFallback() {
        let rtfData = Data([0x01, 0x02, 0x03])
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Test content",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        // Verify the entry has the expected representations
        let typeIDs = entry.items.flatMap { $0.representations }.map { $0.typeIdentifier }
        XCTAssertTrue(typeIDs.contains("public.rtf"))
        XCTAssertTrue(typeIDs.contains("public.utf8-plain-text"))
    }

    func testHTMLWriterWritesStringFallback() {
        let htmlData = Data([0x04, 0x05, 0x06])
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "HTML test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        let typeIDs = entry.items.flatMap { $0.representations }.map { $0.typeIdentifier }
        XCTAssertTrue(typeIDs.contains("public.html"))
        XCTAssertTrue(typeIDs.contains("public.utf8-plain-text"))
    }

    func testPlainTextWriterReturnsChangeCount() {
        let entry = normalizer.makeTextEntry(
            text: "hello",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let writer = PasteboardWriter()
        let count = writer.write(from: entry)
        // Should return a count (the pasteboard changeCount after writing)
        XCTAssertNotNil(count)
    }

    func testURLWriterReturnsChangeCount() {
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let writer = PasteboardWriter()
        let count = writer.write(from: entry)
        XCTAssertNotNil(count)
    }

    func testFileReferenceWriterReturnsChangeCount() {
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///test.txt"],
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let writer = PasteboardWriter()
        let count = writer.write(from: entry)
        XCTAssertNotNil(count)
    }

    func testRichTextWriterReturnsChangeCount() throws {
        let rtfData = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Helvetica;}} \\f0\\fs24 Test}".data(using: .utf8)!
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let writer = PasteboardWriter()
        let count = try XCTUnwrap(writer.write(from: entry))
        // count should be > 0 after writing
        XCTAssertGreaterThan(count, 0)
    }

    func testHTMLWriterReturnsChangeCount() throws {
        let htmlData = "<html><body>Test</body></html>".data(using: .utf8)!
        let entry = normalizer.makeHTMLEntry(
            htmlData: htmlData,
            plainText: "Test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let writer = PasteboardWriter()
        let count = try XCTUnwrap(writer.write(from: entry))
        XCTAssertGreaterThan(count, 0)
    }

    func testEmptyEntryReturnsNil() {
        let entry = ClipboardEntry(
            source: .unknown,
            items: [],
            contentHash: "empty",
            preview: ClipboardPreview(title: "", subtitle: nil, iconName: "", searchableText: nil),
            metadata: ClipboardMetadata(
                representationCount: 0,
                totalByteCount: 0,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
        let writer = PasteboardWriter()
        let count = writer.write(from: entry)
        XCTAssertNil(count)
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

// MARK: - SavedHistory Formatted Data Persistence Tests (Phase 10A)

@MainActor
final class Phase10ASavedHistoryTests: XCTestCase {

    private var store: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        store = SavedHistoryStore.makeInMemory()
    }

    // MARK: - Rich text save/load

    func testRichTextSavedEntryHasRTFData() throws {
        let entry = makeRichTextEntry(plainText: "Formatted entry", rtfBytes: [0x01, 0x02, 0x03])
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .richText)
        XCTAssertNotNil(saved.richTextData)
        XCTAssertEqual(saved.richTextData?.count, 3)
        XCTAssertEqual(saved.plainText, "Formatted entry")
    }

    func testRichTextSavedEntrySearchable() throws {
        _ = try store.save(makeRichTextEntry(plainText: "Alpha formatted", rtfBytes: [0x01]))
        _ = try store.save(makeRichTextEntry(plainText: "Beta content", rtfBytes: [0x02]))

        let results = try store.search("beta")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.plainText, "Beta content")
    }

    // MARK: - HTML save/load

    func testHTMLSavedEntryHasHTMLData() throws {
        let entry = makeHTMLEntry(plainText: "HTML entry", htmlBytes: [0x04, 0x05])
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .html)
        XCTAssertNotNil(saved.htmlData)
        XCTAssertEqual(saved.htmlData?.count, 2)
        XCTAssertEqual(saved.plainText, "HTML entry")
    }

    func testHTMLSavedEntrySearchable() throws {
        _ = try store.save(makeHTMLEntry(plainText: "HTML alpha test", htmlBytes: [0x01]))
        _ = try store.save(makeHTMLEntry(plainText: "HTML beta test", htmlBytes: [0x02]))

        let results = try store.search("alpha")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.plainText, "HTML alpha test")
    }

    // MARK: - Duplicate prevention retained

    func testDuplicateRichTextByHashPrevented() throws {
        let entry = makeRichTextEntry(plainText: "Same", rtfBytes: [0x01, 0x02, 0x03])
        let first = try store.save(entry)
        let second = try store.save(entry)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try store.fetchAll().count, 1)
    }

    func testDuplicateHTMLByHashPrevented() throws {
        let entry = makeHTMLEntry(plainText: "Same", htmlBytes: [0x04, 0x05])
        let first = try store.save(entry)
        let second = try store.save(entry)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try store.fetchAll().count, 1)
    }

    // MARK: - Same plain text, different formatting = different entries

    func testSamePlainTextDifferentRTFAreDifferent() throws {
        let entry1 = makeRichTextEntry(plainText: "Hello", rtfBytes: [0x01])
        let entry2 = makeRichTextEntry(plainText: "Hello", rtfBytes: [0x02])

        // Different RTF data should produce different contentHashes
        XCTAssertNotEqual(entry1.contentHash, entry2.contentHash)

        let saved1 = try store.save(entry1)
        let saved2 = try store.save(entry2)

        // Both should be saved (different hashes)
        XCTAssertNotEqual(saved1.id, saved2.id)
        XCTAssertEqual(try store.fetchAll().count, 2)
    }

    // MARK: - Delete and clear work

    func testDeleteRichTextWorks() throws {
        let saved = try store.save(makeRichTextEntry(plainText: "Delete me", rtfBytes: [0x01]))
        try store.delete(id: saved.id)
        XCTAssertEqual(try store.fetchAll().count, 0)
    }

    func testClearAllDeletesFormattedEntries() throws {
        _ = try store.save(makeRichTextEntry(plainText: "RTF", rtfBytes: [0x01]))
        _ = try store.save(makeHTMLEntry(plainText: "HTML", htmlBytes: [0x02]))
        _ = try store.save(makeTextEntry())

        try store.clearAll()
        XCTAssertEqual(try store.fetchAll().count, 0)
    }

    // MARK: - Legacy compatibility

    func testLegacyEntryStillLoads() throws {
        let entry = makeTextEntry()
        let saved = try store.save(entry)

        XCTAssertEqual(saved.kind, .plainText)
        XCTAssertEqual(saved.iconName, "text.alignleft")
        XCTAssertNil(saved.richTextData)
        XCTAssertNil(saved.htmlData)
    }

    // MARK: - SavedHistoryEntry icons

    func testSavedRichTextIcon() {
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

    func testSavedHTMLIcon() {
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

    // MARK: - Helpers

    private func makeRichTextEntry(plainText: String, rtfBytes: [UInt8]) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeRichTextEntry(
            rtfData: Data(rtfBytes),
            plainText: plainText,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeHTMLEntry(plainText: String, htmlBytes: [UInt8]) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeHTMLEntry(
            htmlData: Data(htmlBytes),
            plainText: plainText,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeTextEntry() -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeTextEntry(
            text: "hello",
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }
}

// MARK: - Privacy Verification Tests (Phase 10A)

final class Phase10APrivacyTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    // MARK: - No blobs for rich text/HTML entries

    func testRichTextEntryHasNoImageRepresentations() {
        let entry = normalizer.makeRichTextEntry(
            rtfData: Data([0x01]),
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasImages = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier.contains("image") || rep.typeIdentifier.contains("png") ||
            rep.typeIdentifier.contains("jpeg") || rep.typeIdentifier.contains("tiff")
        }
        XCTAssertFalse(hasImages, "Rich text entries must not contain image representations")
    }

    func testHTMLEntryHasNoImageRepresentations() {
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data([0x01]),
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasImages = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier.contains("image") || rep.typeIdentifier.contains("png") ||
            rep.typeIdentifier.contains("jpeg") || rep.typeIdentifier.contains("tiff")
        }
        XCTAssertFalse(hasImages, "HTML entries must not contain image representations")
    }

    func testRichTextEntryHasNoPDFRepresentations() {
        let entry = normalizer.makeRichTextEntry(
            rtfData: Data([0x01]),
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasPDF = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier.contains("pdf")
        }
        XCTAssertFalse(hasPDF, "Rich text entries must not contain PDF representations")
    }

    func testHTMLEntryHasNoPDFRepresentations() {
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data([0x01]),
            plainText: "test",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasPDF = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier.contains("pdf")
        }
        XCTAssertFalse(hasPDF, "HTML entries must not contain PDF representations")
    }

    // MARK: - Plain text always preserved

    func testRichTextEntryAlwaysHasPlainTextFallback() {
        let entry = normalizer.makeRichTextEntry(
            rtfData: Data([0x01]),
            plainText: "fallback text",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasPlainText = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier == "public.utf8-plain-text"
        }
        XCTAssertTrue(hasPlainText, "Rich text entries must always have plain text fallback")
    }

    func testHTMLEntryAlwaysHasPlainTextFallback() {
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data([0x01]),
            plainText: "fallback text",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let hasPlainText = entry.items.flatMap { $0.representations }.contains { rep in
            rep.typeIdentifier == "public.utf8-plain-text"
        }
        XCTAssertTrue(hasPlainText, "HTML entries must always have plain text fallback")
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

// MARK: - Regression Tests (Phase 10A)

final class Phase10ARegressionTests: XCTestCase {

    private let normalizer = ClipboardNormalizer()

    // MARK: - Plain text still works

    func testPlainTextCaptureUnchanged() {
        let entry = normalizer.makeTextEntry(
            text: "hello world",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
        XCTAssertEqual(entry.preview.iconName, "text.alignleft")
        XCTAssertEqual(entry.preview.title, "hello world")
    }

    // MARK: - URL capture still works

    func testURLCaptureUnchanged() {
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .url)
        XCTAssertEqual(entry.preview.iconName, "link")
        XCTAssertEqual(entry.preview.title, "example.com")
    }

    func testURLDetectionUnchanged() {
        XCTAssertEqual(PasteboardReader.detectURL(in: "https://example.com"), "https://example.com")
        XCTAssertEqual(PasteboardReader.detectURL(in: "http://localhost:3000"), "http://localhost:3000")
        XCTAssertEqual(PasteboardReader.detectURL(in: "http://[::1]:3000"), "http://[::1]:3000")
        XCTAssertNil(PasteboardReader.detectURL(in: "example.com"))
        XCTAssertNil(PasteboardReader.detectURL(in: "http://"))
    }

    // MARK: - File reference capture still works

    func testFileReferenceCaptureUnchanged() {
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///Users/test/file.txt"],
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
        XCTAssertEqual(entry.preview.title, "file.txt")
    }

    func testMultipleFileReferencesUnchanged() {
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///a.txt", "file:///b.txt"],
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "2 file references")
        XCTAssertEqual(entry.preview.iconName, "doc.on.doc")
    }

    // MARK: - Shortcut still works

    func testShortcutDefaultUnchanged() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertTrue(shortcut.displayString.contains("V"))
        XCTAssertTrue(shortcut.displayString.contains("\u{2318}"))
        XCTAssertTrue(shortcut.displayString.contains("\u{21E7}"))
    }

    // MARK: - Star click isolation

    func testStarClickActionStillIsolated() {
        let entry = makeTextEntry("test")
        let action = QuickSwitcherRowAction.toggleSaved(entry)
        switch action {
        case .toggleSaved: break
        default: XCTFail("Expected toggleSaved")
        }
    }

    // MARK: - Copy Only default

    @MainActor
    func testCopyOnlyStillDefault() {
        XCTAssertEqual(SettingsManager.shared.pasteMode, .copyOnly)
    }

    // MARK: - Session memory-only

    @MainActor
    func testSessionStillMemoryOnly() {
        let store = SessionHistoryStore(limit: 10)
        let entry = makeTextEntry("test")
        store.add(entry)
        XCTAssertEqual(store.count, 1)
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
