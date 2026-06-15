import XCTest
@testable import ClipboardManagerAllInOne

final class ClipboardPreviewTests: XCTestCase {

    func testShortTextNotTruncated() {
        let result = ClipboardPreview.truncateForTitle("Hello")
        XCTAssertEqual(result, "Hello")
    }

    func testExactMaxLengthNotTruncated() {
        let text = String(repeating: "a", count: 60)
        let result = ClipboardPreview.truncateForTitle(text)
        XCTAssertEqual(result, text)
        XCTAssertFalse(result.hasSuffix("…"))
    }

    func testLongTextTruncated() {
        let text = String(repeating: "a", count: 100)
        let result = ClipboardPreview.truncateForTitle(text)
        XCTAssertEqual(result.count, 61) // 60 chars + ellipsis
        XCTAssertTrue(result.hasSuffix("…"))
    }

    func testWhitespaceTrimmed() {
        let result = ClipboardPreview.truncateForTitle("  hello  ")
        XCTAssertEqual(result, "hello")
    }

    func testEmptyStringShowsPlaceholder() {
        let result = ClipboardPreview.truncateForTitle("")
        XCTAssertEqual(result, "(empty)")
    }

    func testOnlyWhitespaceShowsPlaceholder() {
        let result = ClipboardPreview.truncateForTitle("   \n  ")
        XCTAssertEqual(result, "(empty)")
    }

    func testMultilineCollapsed() {
        let result = ClipboardPreview.truncateForTitle("line1\nline2\nline3")
        XCTAssertEqual(result, "line1\nline2\nline3")
        // Multiline is not collapsed, just trimmed
    }

    // MARK: - Multiline Truncation (Phase 4.6)

    func testMultilineUnderLimitPreserved() {
        let text = "line one\nline two\nline three"
        let result = ClipboardPreview.truncateForTitle(text)
        XCTAssertEqual(result, text)
    }

    func testMultilineOverLimitTruncated() {
        let text = String(repeating: "abcdefghij\n", count: 10) // 110 chars
        let result = ClipboardPreview.truncateForTitle(text)
        XCTAssertTrue(result.hasSuffix("…"))
        XCTAssertEqual(result.count, 61) // 60 chars + ellipsis
    }

    func testMultilineWithLeadingTrailingNewlinesTrimmed() {
        let result = ClipboardPreview.truncateForTitle("\n\nhello world\n\n")
        XCTAssertEqual(result, "hello world")
    }

    func testMultilineTrailingWhitespaceDoesNotAffectTruncation() {
        let text = "actual content here\n  \n  "
        let result = ClipboardPreview.truncateForTitle(text)
        XCTAssertEqual(result, "actual content here")
    }

    func testCustomMaxLength() {
        let result = ClipboardPreview.truncateForTitle("Hello World", maxLength: 5)
        XCTAssertEqual(result, "Hello…")
    }
}
