import AppKit
import Foundation

/// PasteboardAccessController provides privacy-aware access to NSPasteboard.
///
/// PRIVACY DISTINCTION:
///
/// - Polling `NSPasteboard.general.changeCount` does NOT read clipboard contents.
///   It is an integer comparison that does not trigger macOS pasteboard privacy
///   indicators and does not require any content access permission.
///
/// - Reading string contents via `string(forType:)` DOES access clipboard content.
///   On macOS 15.4+, the system may show a transient pasteboard access banner
///   (e.g. "Clipboard Manager pasted from AppName") when content is read.
///   The read itself does not fail due to privacy restrictions — it may return
///   nil if no compatible content is available, the pasteboard is empty, or the
///   content was concealed by a password manager.
///
/// This controller wraps reads so failures are logged clearly and never crash.
/// It does not implement a permission UI — that is deferred per MVP scope.
@MainActor
final class PasteboardAccessController {

    private let reader: PasteboardReader

    init(reader: PasteboardReader = PasteboardReader()) {
        self.reader = reader
    }

    /// Convenience init with a specific pasteboard (useful for testing).
    init(pasteboard: NSPasteboard) {
        self.reader = PasteboardReader(pasteboard: pasteboard)
    }

    /// Check the pasteboard changeCount without reading content.
    /// This is safe and does not trigger any privacy indicators.
    var currentChangeCount: Int {
        // changeCount is a lightweight integer — no content access occurs.
        reader.changeCount
    }

    /// Safely read plain text from the pasteboard.
    /// Returns nil if the read fails or no text is available.
    /// Logs a clear non-fatal message on every nil return.
    func safeReadPlainText() -> String? {
        if let text = reader.readPlainText() {
            return text
        }
        // Non-fatal: this is expected for image/file-only clipboard states,
        // empty pasteboards, or concealed content from password managers.
        logNonFatal("No readable plain text on pasteboard (may be empty, non-text, or concealed).")
        return nil
    }

    /// Inspect pasteboard marker types without reading content strings.
    func inspectMarkers() -> PasteboardMarkers {
        reader.inspectMarkers()
    }

    /// Check whether the pasteboard has a readable string type.
    func hasReadableText() -> Bool {
        reader.hasReadableText()
    }

    /// Check whether the pasteboard has a URL type.
    func hasURLType() -> Bool {
        reader.hasURLType()
    }

    /// Check whether the pasteboard has a file URL type.
    func hasFileURLType() -> Bool {
        reader.hasFileURLType()
    }

    /// Check whether the pasteboard has RTF data.
    func hasRTFType() -> Bool {
        reader.hasRTFType()
    }

    /// Check whether the pasteboard has HTML data.
    func hasHTMLType() -> Bool {
        reader.hasHTMLType()
    }

    /// Check whether the pasteboard has known image data.
    func hasImageType() -> Bool {
        reader.hasImageType()
    }

    /// Check whether the pasteboard has known PDF data.
    func hasPDFType() -> Bool {
        reader.hasPDFType()
    }

    /// Check whether any readable content is available.
    func hasReadableContent() -> Bool {
        reader.hasReadableContent()
    }

    /// Safely read a URL from the pasteboard.
    func safeReadURL() -> String? {
        if let url = reader.readURL() {
            return url
        }
        logNonFatal("No readable URL on pasteboard.")
        return nil
    }

    /// Safely read file URLs from the pasteboard.
    func safeReadFileURLs() -> [String]? {
        if let urls = reader.readFileURLs(), !urls.isEmpty {
            return urls
        }
        logNonFatal("No readable file URLs on pasteboard.")
        return nil
    }

    /// Safely read RTF data from the pasteboard.
    func safeReadRTF() -> Data? {
        if let data = reader.readRTF() {
            return data
        }
        logNonFatal("No readable RTF data on pasteboard.")
        return nil
    }

    /// Safely read HTML data from the pasteboard.
    func safeReadHTML() -> Data? {
        if let data = reader.readHTML() {
            return data
        }
        logNonFatal("No readable HTML data on pasteboard.")
        return nil
    }

    /// Safely read image data from the pasteboard.
    func safeReadImage() -> ImageReadResult? {
        if let result = reader.readImageData() {
            return result
        }
        logNonFatal("No readable image data on pasteboard.")
        return nil
    }

    /// Safely read PDF data from the pasteboard.
    func safeReadPDF() -> PDFReadResult? {
        if let result = reader.readPDFData() {
            return result
        }
        logNonFatal("No readable PDF data on pasteboard.")
        return nil
    }

    private func logNonFatal(_ message: String) {
        print("[PasteboardAccess] \(message)")
    }
}
