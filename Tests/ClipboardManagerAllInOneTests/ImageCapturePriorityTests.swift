import AppKit
import XCTest
@testable import ClipboardManagerAllInOne

/// Image capture priority fix tests.
///
/// Regression coverage for the browser pasteboard bug: when a modern browser
/// (Safari/Chrome) copies an image, the pasteboard is populated with a *mixed
/// payload* — the image bytes (TIFF/PNG) arrive alongside `public.url` (the
/// source page URL), `public.html`, and `public.utf8-plain-text` (often a
/// stripped path like "/imgres"). Previously the planner ranked URL above
/// image, so the throwaway text won and the app captured "/imgres" instead of
/// the image. These tests prove the recalibrated hierarchy: image (and PDF)
/// now outrank URL/RTF/HTML/plaintext, with file references as the sole
/// override (an explicit Finder copy of a non-image file still wins).
@MainActor
final class ImageCapturePriorityTests: XCTestCase {

    // MARK: - Helpers

    /// Build a small, real TIFF payload via NSImage so the live pasteboard
    /// pipeline (which decodes via `NSImage`) exercises a valid image.
    private func makeTIFFData() -> Data {
        let image = NSImage(size: NSSize(width: 4, height: 4))
        image.lockFocus()
        NSColor.red.setFill()
        NSRect(origin: .zero, size: NSSize(width: 4, height: 4)).fill()
        image.unlockFocus()
        return image.tiffRepresentation!
    }

    private func makePNGData() -> Data {
        let tiff = makeTIFFData()
        return NSBitmapImageRep(data: tiff)!
            .representation(using: .png, properties: [:])!
    }

    // MARK: - Pure Planner: Mixed Payload Resolution

    /// MANDATORY TEST — the exact browser scenario.
    /// Plain text "/imgres" + URL + image data must resolve to `.image`,
    /// NOT to `.url` or `.plainText`.
    func testPlanner_browserMixedPayload_resolvesToImage_notImgres() {
        let imageData = makePNGData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://www.google.com/imgres",   // source page URL
            imageData: imageData,
            imageUTI: "public.png",
            rtfData: nil,
            htmlData: Data("<html><img src='/imgres'></html>".utf8),
            plainText: "/imgres"                     // stripped path text
        )

        guard case .image(let data, let uti) = candidate else {
            XCTFail("Browser image copy must resolve to .image, got \(candidate)")
            return
        }
        XCTAssertEqual(data, imageData)
        XCTAssertEqual(uti, "public.png")
    }

    /// TIFF image must beat plain text, URL, AND HTML simultaneously.
    func testPlanner_image_beats_text_url_and_html() {
        let tiffData = makeTIFFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            imageData: tiffData,
            imageUTI: "public.tiff",
            htmlData: Data("<html><body>hello</body></html>".utf8),
            plainText: "hello world"
        )

        guard case .image(_, let uti) = candidate else {
            XCTFail("Image must outrank url/html/plaintext, got \(candidate)")
            return
        }
        XCTAssertEqual(uti, "public.tiff")
    }

    /// Image beats URL across all supported image UTIs (TIFF/PNG/JPEG).
    func testPlanner_eachImageUTI_beats_url() {
        let url = "https://example.com/page"
        for uti in ["public.tiff", "public.png", "public.jpeg", "public.jpg"] {
            let candidate = ClipboardCapturePlanner.chooseCandidate(
                fileURLs: nil,
                url: url,
                imageData: Data(repeating: 0x01, count: 100),
                imageUTI: uti,
                plainText: nil
            )
            guard case .image(_, let resolvedUTI) = candidate else {
                XCTFail("UTI \(uti) must beat url, got \(candidate)")
                continue
            }
            XCTAssertEqual(resolvedUTI, uti)
        }
    }

    // MARK: - File Reference Exception (the one valid override)

    /// File reference is the ONLY type that may beat an image: an explicit
    /// Finder copy of a non-image file must remain a file reference.
    func testPlanner_fileReference_beats_image() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/Documents/report.txt"],
            url: nil,
            imageData: makePNGData(),
            imageUTI: "public.png",
            plainText: nil
        )
        guard case .fileReference(let urls) = candidate else {
            XCTFail("File reference must beat image, got \(candidate)")
            return
        }
        XCTAssertEqual(urls, ["file:///Users/test/Documents/report.txt"])
    }

    // MARK: - Live NSPasteboard Pipeline (end-to-end reader → planner)

    /// MANDATORY TEST — mock a real NSPasteboard carrying BOTH
    /// `public.utf8-plain-text` ("/imgres") AND `public.tiff`, then run the
    /// exact pipeline ClipboardMonitor uses (PasteboardReader → planner) and
    /// assert the resolved candidate is `.image`.
    func testLivePasteboard_imgresAndTIFF_resolvesToImage() {
        let tiffData = makeTIFFData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-imgres-\(UUID().uuidString)"))
        pb.clearContents()
        // The browser's mixed payload: text path + TIFF image bytes.
        pb.setString("/imgres", forType: .string)
        pb.setData(tiffData, forType: .tiff)

        let reader = PasteboardReader(pasteboard: pb)

        // Mirror ClipboardMonitor.readEntry's gating + reads.
        XCTAssertTrue(reader.hasImageType(), "Pasteboard must report an image type")
        XCTAssertTrue(reader.hasReadableText(), "Pasteboard must also report text (/imgres)")

        let imageResult = reader.readImageData()
        let plainText = reader.readPlainText()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: imageResult?.data,
            imageUTI: imageResult?.uti,
            pdfData: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: plainText
        )

        guard case .image(let data, let uti) = candidate else {
            XCTFail("Live /imgres+TIFF pasteboard must resolve to .image, got \(candidate)")
            return
        }
        XCTAssertEqual(data, tiffData)
        XCTAssertEqual(uti, "public.tiff")
    }

    /// Live pipeline: browser mixed payload with URL + text + TIFF image.
    /// The image must win even when an explicit `public.url` is present.
    func testLivePasteboard_urlAndTextAndTIFF_resolvesToImage() {
        let tiffData = makeTIFFData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-browser-\(UUID().uuidString)"))
        pb.clearContents()
        pb.setString("https://www.google.com/search", forType: .URL)
        pb.setString("/imgres", forType: .string)
        pb.setData(tiffData, forType: .tiff)

        let reader = PasteboardReader(pasteboard: pb)
        let imageResult = reader.readImageData()
        let url = reader.readURL()
        let plainText = reader.readPlainText()

        // Sanity: all three representations were actually written.
        XCTAssertNotNil(imageResult, "Image data should be readable")
        XCTAssertEqual(url, "https://www.google.com/search")
        XCTAssertEqual(plainText, "/imgres")

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: url,
            imageData: imageResult?.data,
            imageUTI: imageResult?.uti,
            pdfData: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: plainText
        )

        guard case .image = candidate else {
            XCTFail("Browser mixed payload (URL+text+TIFF) must resolve to .image, got \(candidate)")
            return
        }
    }

    /// Regression guard: an image-only pasteboard (no text/url) still resolves
    /// to `.image`. Ensures the reordering didn't regress the simple case.
    func testLivePasteboard_imageOnly_resolvesToImage() {
        let pngData = makePNGData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-imgonly-\(UUID().uuidString)"))
        pb.clearContents()
        pb.setData(pngData, forType: .png)

        let reader = PasteboardReader(pasteboard: pb)
        let imageResult = reader.readImageData()
        let url = reader.readURL()
        let plainText = reader.readPlainText()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: url,
            imageData: imageResult?.data,
            imageUTI: imageResult?.uti,
            pdfData: nil,
            rtfData: nil,
            htmlData: nil,
            plainText: plainText
        )

        guard case .image(let data, let uti) = candidate else {
            XCTFail("Image-only pasteboard must resolve to .image, got \(candidate)")
            return
        }
        XCTAssertFalse(data.isEmpty, "Image data must be non-empty")
        // macOS may auto-synthesize a TIFF representation when PNG is written
        // to a pasteboard, and PasteboardReader prefers TIFF — so the
        // resolved UTI/data here is the reader's choice, not the input PNG.
        // The point of this test is that it resolves to .image at all.
        XCTAssertTrue(["public.tiff", "public.png", "public.jpeg", "public.jpg"].contains(uti),
                      "Resolved UTI must be a known image UTI, got \(uti)")
    }

    // MARK: - Pasteback Assurance (clean image payload)

    /// When an image entry is paste-backed, the destination pasteboard must
    /// carry the image type and must NOT bleed the stale "/imgres" text as
    /// the primary string. The string fallback is an inert "[Image…]" label.
    func testPasteboardWriter_imagePasteback_isCleanOfImgres() {
        let writer = PasteboardWriter()

        let payload = ImageClipboardPayload(
            preferredUTI: "public.tiff",
            byteCount: makeTIFFData().count,
            originalData: makeTIFFData()
        )
        let payloadData = try! JSONEncoder().encode(payload)
        let rep = PasteboardRepresentation(
            typeIdentifier: "public.tiff",
            storage: .data(payloadData),
            byteCount: payload.byteCount
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "imgres-fix",
            preview: ClipboardPreview(
                title: "Image", subtitle: nil, iconName: "photo", searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: payload.byteCount,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        XCTAssertNotNil(writer.write(from: entry))

        let pb = NSPasteboard.general
        let typeRaws = (pb.types ?? []).map(\.rawValue)

        // Image type must be present.
        XCTAssertTrue(
            typeRaws.contains("public.tiff") || typeRaws.contains("public.png"),
            "Pasteback must include the image type"
        )
        // The "/imgres" text must never bleed through as a string.
        let writtenString = pb.string(forType: .string)
        XCTAssertNotEqual(writtenString, "/imgres",
                          "Stale browser text must not bleed through image pasteback")
    }
}
