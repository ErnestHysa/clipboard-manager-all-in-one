import AppKit
import XCTest
@testable import ClipboardManagerAllInOne

/// **Regression tests for the "/imgres" root-cause fix.**
///
/// These tests pin the END-TO-END behavior that was broken across many
/// prior sessions: when Safari/Chrome copy an image, the pasteboard carries
/// the image's *source* http(s) URL as an `NSURL` object
/// (e.g. `https://www.google.com/imgres?q=...`). The old `readFileURLs()`
/// returned that remote URL because it never checked `isFileURL`, which
/// caused `ClipboardCapturePlanner` (Priority 1 = fileReference) to
/// mis-capture the browser image as a "File reference" entry. On paste-back,
/// `writeFileReference` wrote `URL("https://www.google.com/imgres?...").path`
/// as the text fallback — which is exactly **`"/imgres"`**.
///
/// The fix has two layers:
/// 1. `PasteboardReader.readFileURLs()` now filters to genuine `file://`
///    URLs only, so a browser image copy falls through to Priority 2 (image).
/// 2. `PasteboardWriter.writeFileReference()` now refuses to coerce a
///    non-file URL into a `.path` text fallback (defense-in-depth).
@MainActor
final class ImgresFileURLRegressionTests: XCTestCase {

    // MARK: - Helpers

    private func makePNGData(width: Int, height: Int) -> Data {
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.red.setFill()
        NSRect(origin: .zero, size: NSSize(width: width, height: height)).fill()
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            preconditionFailure("Could not synthesize test PNG data")
        }
        return png
    }

    private func makePasteboard() -> NSPasteboard {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-imgres-reg-\(UUID().uuidString)"))
        pb.clearContents()
        return pb
    }

    /// Seed the EXACT Safari image-copy payload: a single multi-type item
    /// carrying the http source URL (as .URL), the stripped path text, and
    /// the real image bytes. This mirrors what `pb.readObjects([NSURL.self])`
    /// returns as an NSURL for the source URL.
    private func seedSafariImagePayload(on pb: NSPasteboard, sourceURL: String = "https://www.google.com/imgres?q=dogs&imgurl=https%3A%2F%2Fexample.com%2Fdog.jpg") {
        let png = makePNGData(width: 24, height: 16)
        let item = NSPasteboardItem()
        item.setString(sourceURL, forType: .URL)
        item.setString("/imgres", forType: .string)
        item.setData(png, forType: .tiff)
        pb.clearContents()
        pb.writeObjects([item])
    }

    // MARK: - ROOT CAUSE: readFileURLs must reject http(s) URLs

    /// **The headline root-cause test.** A browser image-copy payload whose
    /// source URL is an http(s) URL must NOT be returned by `readFileURLs()`.
    /// Returning it was the root cause of the /imgres bug: it made the
    /// planner mis-capture the image as a file reference.
    func testReadFileURLs_rejectsHttpsURL_fromBrowserImageCopy() {
        let pb = makePasteboard()
        seedSafariImagePayload(on: pb)

        let reader = PasteboardReader(pasteboard: pb)

        // Sanity: the pasteboard DOES vend the http URL as an NSURL object —
        // this is the trap that the old code fell into.
        let rawObjects = pb.readObjects(forClasses: [NSURL.self], options: [:]) as? [URL]
        XCTAssertNotNil(rawObjects?.first)
        XCTAssertFalse(rawObjects!.first!.isFileURL,
                       "Sanity: Safari payload vends an http URL as NSURL")

        // The fix: readFileURLs() must filter it out.
        XCTAssertNil(reader.readFileURLs(),
                     "readFileURLs() MUST return nil for a browser image-copy payload. "
                      + "Returning the http source URL caused the /imgres regression.")
    }

    /// A genuine Finder file copy (file:// URL) must STILL be returned by
    /// `readFileURLs()`. This is the regression guard: the isFileURL filter
    /// must not break legitimate file references.
    func testReadFileURLs_acceptsGenuineFileURL() {
        let pb = makePasteboard()
        let item = NSPasteboardItem()
        item.setString("file:///Users/test/Documents/report.txt", forType: .fileURL)
        pb.clearContents()
        pb.writeObjects([item])

        let reader = PasteboardReader(pasteboard: pb)
        let fileURLs = reader.readFileURLs()

        XCTAssertEqual(fileURLs, ["file:///Users/test/Documents/report.txt"],
                       "Genuine file:// URLs must still be returned by readFileURLs()")
    }

    /// Mixed payload: when a pasteboard carries BOTH a file:// URL and an
    /// http(s) URL, only the file:// URL may be returned. The http URL must
    /// be stripped, not mixed in.
    func testReadFileURLs_filtersOutHttpURLs_fromMixedPayload() {
        let pb = makePasteboard()
        let item = NSPasteboardItem()
        item.setString("file:///Users/test/Documents/report.txt", forType: .fileURL)
        item.setString("https://www.google.com/imgres?q=dogs", forType: .URL)
        pb.clearContents()
        pb.writeObjects([item])

        let reader = PasteboardReader(pasteboard: pb)
        let fileURLs = reader.readFileURLs() ?? []

        XCTAssertEqual(fileURLs, ["file:///Users/test/Documents/report.txt"],
                       "Only file:// URLs may be returned; http URLs must be filtered out")
        XCTAssertFalse(fileURLs.contains(where: { $0.hasPrefix("http") }),
                       "No http(s) URL may leak through readFileURLs()")
    }

    // MARK: - END-TO-END: browser image copy resolves to .image

    /// **The end-to-end regression test mirroring the user's screenshot.**
    /// Seeds the exact Safari payload (http source URL + /imgres text +
    /// TIFF bytes) and runs the FULL reader → planner pipeline. The chosen
    /// candidate MUST be `.image`, NOT `.fileReference`. This is the test
    /// that would have caught the bug all along.
    func testBrowserImageCopy_resolvesToImage_notFileReference() {
        let pb = makePasteboard()
        seedSafariImagePayload(on: pb)

        let reader = PasteboardReader(pasteboard: pb)

        // Mirror exactly what ClipboardMonitor.readEntry does.
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: reader.readFileURLs(),
            url: reader.readURL(),
            imageData: reader.readImageData()?.data,
            imageUTI: reader.readImageData()?.uti,
            pdfData: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: reader.readPlainText()
        )

        guard case .image(_, let uti) = candidate else {
            XCTFail("Browser image copy MUST resolve to .image, got \(candidate). "
                    + "If this is .fileReference, the /imgres bug has regressed: readFileURLs "
                    + "is returning the http source URL again.")
            return
        }
        XCTAssertTrue(["public.tiff", "public.png", "public.jpeg", "public.jpg"].contains(uti),
                      "Resolved UTI must be a known image UTI, got \(uti)")
    }

    // MARK: - DEFENSE-IN-DEPTH: writeFileReference must not emit url.path

    /// Even if a non-file URL somehow ended up in a file-reference entry
    /// (e.g. a future regression in readFileURLs), the text fallback must
    /// NOT be the URL's `.path` component — because for
    /// `https://www.google.com/imgres?...` that path is exactly "/imgres".
    /// The writer must refuse to coerce non-file URLs into paths.
    func testWriteFileReference_doesNotEmitImgresPath_forHttpURL() {
        let pb = makePasteboard()
        let writer = PasteboardWriter(pasteboard: pb)

        // Build a file-reference entry carrying an http URL (simulating the
        // pre-fix capture state). Even in this degraded state, the writer
        // must NOT emit "/imgres" as the text fallback.
        let httpURL = "https://www.google.com/imgres?q=dogs&imgurl=https%3A%2F%2Fexample.com%2Fdog.jpg"
        let entry = ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(
                preferredKind: .fileReference,
                representations: [PasteboardRepresentation(
                    typeIdentifier: "public.file-url",
                    storage: .fileURLString(httpURL),
                    byteCount: httpURL.utf8.count
                )],
                searchableText: httpURL
            )],
            contentHash: "imgres-defense-\(UUID().uuidString)",
            preview: ClipboardPreview(title: "imgres", subtitle: "File reference", iconName: "doc", searchableText: httpURL),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: httpURL.utf8.count,
                hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        _ = writer.write(from: entry)

        let writtenText = pb.string(forType: .string)
        XCTAssertNotEqual(writtenText, "/imgres",
                          "DEFENSE-IN-DEPTH: writeFileReference must NEVER emit '/imgres' as the text "
                           + "fallback for an http URL. url.path of an http URL is a junk path fragment.")
    }

    /// A genuine file:// URL must still produce a usable path text fallback.
    /// Regression guard for the defense-in-depth change: the isFileURL gate
    /// must not break the legitimate file-reference text fallback.
    func testWriteFileReference_emitsFilePath_forGenuineFileURL() {
        let pb = makePasteboard()
        let writer = PasteboardWriter(pasteboard: pb)

        let fileURL = "file:///Users/test/Documents/report.txt"
        let entry = ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(
                preferredKind: .fileReference,
                representations: [PasteboardRepresentation(
                    typeIdentifier: "public.file-url",
                    storage: .fileURLString(fileURL),
                    byteCount: fileURL.utf8.count
                )],
                searchableText: fileURL
            )],
            contentHash: "fileref-\(UUID().uuidString)",
            preview: ClipboardPreview(title: "report.txt", subtitle: "/Users/test/Documents", iconName: "doc", searchableText: fileURL),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: fileURL.utf8.count,
                hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        _ = writer.write(from: entry)

        let writtenText = pb.string(forType: .string)
        XCTAssertEqual(writtenText, "/Users/test/Documents/report.txt",
                       "Genuine file:// URLs must still produce a path text fallback")
    }

    // MARK: - The /imgres path-component trap (documents the root mechanism)

    /// Documents WHY the bug produced exactly "/imgres": Foundation's
    /// `URL.path` for an http URL returns only the path component, stripping
    /// the host and query. For `https://www.google.com/imgres?q=...` that is
    /// `/imgres`. This test exists so the mechanism is never forgotten.
    func testURLPathComponent_isTheImgresSource() {
        let url = URL(string: "https://www.google.com/imgres?q=dogs&imgurl=x")!
        XCTAssertEqual(url.path, "/imgres",
                       "Foundation returns the path component for http URLs — this is the "
                        + "exact string that leaked when writeFileReference used url.path.")
        XCTAssertFalse(url.isFileURL,
                       "The Safari source URL is NOT a file URL — readFileURLs must reject it.")
    }
}
