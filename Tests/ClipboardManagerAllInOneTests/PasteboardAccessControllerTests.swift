import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class PasteboardAccessControllerTests: XCTestCase {

    private func makePasteboard() -> NSPasteboard {
        NSPasteboard(name: NSPasteboard.Name("test-\(UUID().uuidString)"))
    }

    func testEmptyPasteboardReturnsNil() {
        let pb = makePasteboard()
        pb.clearContents()
        let controller = PasteboardAccessController(pasteboard: pb)
        XCTAssertNil(controller.safeReadPlainText())
        XCTAssertFalse(controller.hasReadableText())
    }

    func testReadableTextAfterWrite() {
        let pb = makePasteboard()
        pb.clearContents()
        pb.setString("hello world", forType: .string)
        let controller = PasteboardAccessController(pasteboard: pb)
        XCTAssertTrue(controller.hasReadableText())
        XCTAssertEqual(controller.safeReadPlainText(), "hello world")
    }

    func testChangeCountIncrementsAfterWrite() {
        let pb = makePasteboard()
        pb.clearContents()
        let controller = PasteboardAccessController(pasteboard: pb)
        let initial = controller.currentChangeCount
        pb.clearContents()
        pb.setString("change", forType: .string)
        XCTAssertGreaterThan(controller.currentChangeCount, initial)
    }

    func testEmptyStringTreatedAsNoText() {
        let pb = makePasteboard()
        pb.clearContents()
        pb.setString("", forType: .string)
        let controller = PasteboardAccessController(pasteboard: pb)
        // Empty string is not useful — safeReadPlainText returns nil
        XCTAssertNil(controller.safeReadPlainText())
    }
}
