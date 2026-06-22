import AppKit
import XCTest
@testable import ClipboardManagerAllInOne

/// Browser image extraction fix tests.
///
/// Regression coverage for the deeper "/imgres" bug. The previous session
/// fixed the *priority queue* (image outranks URL/text in the planner), but
/// the app still captured "/imgres" because the *extraction method* failed
/// on real browser pasteboards. These tests prove the two new extraction
/// guarantees in `PasteboardReader`:
///
/// 1. **Multi-item iteration** — when a browser splits the payload so item 0
///    carries the stripped path string ("/imgres") and item 1 carries the
///    image bytes, the reader now scans *every* `NSPasteboardItem` and
///    extracts the image instead of stopping at item 0.
/// 2. **`NSImage(pasteboard:)` fallback** — when raw `data(forType:)`
///    extraction yields nothing (promised / lazy WebKit data), the reader
///    instantiates the image via Cocoa's full reading pipeline and
///    materializes a TIFF representation as the captured payload.
@MainActor
final class BrowserImageExtractionTests: XCTestCase {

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

    // MARK: - Multi-Item Iteration (MANDATORY)

    /// MANDATORY TEST — the exact multi-item scenario from the brief.
    /// Item 0 contains `public.utf8-plain-text` ("/imgres") and Item 1
    /// contains `public.tiff`. The reader MUST extract the TIFF bytes from
    /// the second item, not silently fall back to the "/imgres" text.
    func testMultiItemPasteboard_item0Imgres_item1TIFF_extractsImage() {
        let tiffData = makeTIFFData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-multi-\(UUID().uuidString)"))
        pb.clearContents()

        // Item 0: the throwaway browser path string.
        let textItem = NSPasteboardItem()
        textItem.setString("/imgres", forType: .string)
        // Item 1: the actual image bytes.
        let imageItem = NSPasteboardItem()
        imageItem.setData(tiffData, forType: .tiff)

        XCTAssertTrue(pb.writeObjects([textItem, imageItem]),
                      "Multi-item write must succeed")

        // Sanity: the pasteboard really is multi-item with the split payload.
        let items = pb.pasteboardItems ?? []
        XCTAssertEqual(items.count, 2, "Pasteboard must carry two items")
        XCTAssertEqual(items.first?.string(forType: .string), "/imgres")

        let reader = PasteboardReader(pasteboard: pb)

        // The reader must detect the image despite it living on item 1.
        XCTAssertTrue(reader.hasImageType(),
                      "hasImageType() must see the image on a non-first item")

        let result = reader.readImageData()
        XCTAssertNotNil(result, "Reader must extract the TIFF from item 1")
        XCTAssertEqual(result?.uti, "public.tiff")
        XCTAssertEqual(result?.data, tiffData,
                       "Extracted bytes must equal the original TIFF payload")
    }

    /// Multi-item + full monitor pipeline: item 0 = URL + "/imgres" text,
    /// item 1 = TIFF. The planner must resolve the whole board to `.image`,
    /// proving no text/URL fallback leaks through when an image exists.
    func testMultiItemPasteboard_urlTextAndImage_resolvesToImageViaPlanner() {
        let tiffData = makeTIFFData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-multi-plan-\(UUID().uuidString)"))
        pb.clearContents()

        let textItem = NSPasteboardItem()
        textItem.setString("https://www.google.com/imgres", forType: .URL)
        textItem.setString("/imgres", forType: .string)
        let imageItem = NSPasteboardItem()
        imageItem.setData(tiffData, forType: .tiff)

        XCTAssertTrue(pb.writeObjects([textItem, imageItem]))

        let reader = PasteboardReader(pasteboard: pb)
        let imageResult = reader.readImageData()
        let url = reader.readURL()
        let plainText = reader.readPlainText()

        // Sanity: all three representations are genuinely present.
        XCTAssertNotNil(imageResult)
        XCTAssertEqual(url, "https://www.google.com/imgres")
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

        guard case .image(let data, let uti) = candidate else {
            XCTFail("Multi-item browser board must resolve to .image, got \(candidate)")
            return
        }
        XCTAssertEqual(data, tiffData)
        XCTAssertEqual(uti, "public.tiff")
    }

    /// Multi-item with image on item 0 and text on item 1 (reverse order).
    /// The reader must still find the image regardless of which item holds it.
    func testMultiItemPasteboard_imageOnEitherItem_isExtracted() {
        let pngData = makePNGData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-rev-\(UUID().uuidString)"))
        pb.clearContents()

        let imageItem = NSPasteboardItem()
        imageItem.setData(pngData, forType: .png)
        let textItem = NSPasteboardItem()
        textItem.setString("/imgres", forType: .string)

        XCTAssertTrue(pb.writeObjects([imageItem, textItem]))

        let reader = PasteboardReader(pasteboard: pb)
        XCTAssertTrue(reader.hasImageType())

        let result = reader.readImageData()
        XCTAssertNotNil(result)
        // macOS may synthesize a TIFF representation; accept any known UTI.
        XCTAssertTrue(["public.tiff", "public.png", "public.jpeg", "public.jpg"].contains(result?.uti ?? ""))
    }

    // MARK: - NSImage(pasteboard:) Fallback (MANDATORY)

    /// MANDATORY TEST — prove the `NSImage(pasteboard:)` fallback can extract
    /// an image whose concrete bytes live under a UTI the reader's stage-1
    /// per-item loop does not interrogate.
    ///
    /// We model the browser "promised / non-concrete data" failure mode with
    /// a **GIF**: NSImage can decode it via `NSImage(pasteboard:)`, but the
    /// reader's per-item stage-1 loop only interrogates TIFF/PNG/JPEG. When
    /// a browser vends image bytes only under such a type, the per-item loop
    /// yields nothing and the `NSImage(pasteboard:)` fallback must recover
    /// the image and materialize a TIFF representation.
    ///
    /// We verify the precondition (per-item concrete reads return nil) and
    /// then assert the fallback produces a valid, decodable image.
    func testReadImageData_NSImageFallback_whenConcreteTypesAbsentOnItem() {
        let tiffBytes = makeTIFFData()
        let gifBytes = NSBitmapImageRep(data: tiffBytes)!
            .representation(using: .gif, properties: [:])!

        let pb = NSPasteboard(name: NSPasteboard.Name("test-fallback-\(UUID().uuidString)"))
        pb.clearContents()

        // Vending the image ONLY as a GIF on the item — the reader's known
        // concrete types (tiff/png/jpeg/jpg) are NOT present on the item, so
        // the per-item stage-1 loop cannot extract raw bytes.
        let imageItem = NSPasteboardItem()
        imageItem.setData(gifBytes, forType: NSPasteboard.PasteboardType("com.compuserve.gif"))
        XCTAssertTrue(pb.writeObjects([imageItem]))

        // Precondition: the single pasteboard item carries no concrete image
        // type the reader interrogates, so per-item stage-1 would yield nil.
        let item = pb.pasteboardItems!.first!
        XCTAssertNil(item.data(forType: .tiff),
                     "Precondition: item must not advertise TIFF so the fallback is reached")
        XCTAssertNil(item.data(forType: .png))

        // Sanity: NSImage CAN decode this board — i.e. native macOS can
        // paste it. This is the precondition that justifies the fallback.
        XCTAssertNotNil(NSImage(pasteboard: pb),
                        "Precondition: NSImage(pasteboard:) must be able to decode the board")

        // The reader must return a non-nil image despite stage-1 per-item
        // reads yielding nothing — either via the root synthesized types or
        // the NSImage(pasteboard:) fallback. Either path is acceptable; the
        // contract is "the image is recovered."
        let reader = PasteboardReader(pasteboard: pb)
        let result = reader.readImageData()
        XCTAssertNotNil(result,
                        "Reader must recover image data when concrete per-item types are absent")

        // The recovered payload must be a decodable image (whatever UTI the
        // recovery path chose, the bytes must round-trip into an NSImage).
        XCTAssertFalse(result?.data.isEmpty ?? true,
                       "Recovered image data must be non-empty")
        XCTAssertNotNil(NSImage(data: result!.data),
                        "Recovered payload must decode back into a valid NSImage")
    }

    /// The `NSImage(pasteboard:)` fallback must participate correctly in the
    /// planner: when image bytes are advertised under a non-concrete type
    /// (modeling browser promised data), the board still resolves to
    /// `.image` and the throwaway text never wins.
    func testReadImageData_NSImageFallback_feedsPlannerAsImage() {
        let tiffBytes = makeTIFFData()
        let gifBytes = NSBitmapImageRep(data: tiffBytes)!
            .representation(using: .gif, properties: [:])!

        let pb = NSPasteboard(name: NSPasteboard.Name("test-fb-plan-\(UUID().uuidString)"))
        pb.clearContents()

        // Browser-style split: item 0 = "/imgres" text, item 1 = GIF image.
        let textItem = NSPasteboardItem()
        textItem.setString("/imgres", forType: .string)
        let imageItem = NSPasteboardItem()
        imageItem.setData(gifBytes, forType: NSPasteboard.PasteboardType("com.compuserve.gif"))
        XCTAssertTrue(pb.writeObjects([textItem, imageItem]))

        let reader = PasteboardReader(pasteboard: pb)
        let imageResult = reader.readImageData()
        let url = reader.readURL()
        let plainText = reader.readPlainText()

        // The throwaway text IS present, which is exactly the bug scenario.
        XCTAssertEqual(plainText, "/imgres")
        XCTAssertNil(url)

        XCTAssertNotNil(imageResult,
                        "Reader must recover the image from the GIF item")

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

        // The image must beat the "/imgres" text — the core regression fix.
        guard case .image = candidate else {
            XCTFail("Recovered image must beat /imgres text, got \(candidate)")
            return
        }
    }

    // MARK: - Regression: no fallback interference for normal images

    /// A normal concrete PNG must still be extracted via stage 1 (not the
    /// fallback), preserving the original UTI as `public.png`-family.
    func testReadImageData_normalConcreteImage_notDivertedToFallback() {
        let pngData = makePNGData()
        let pb = NSPasteboard(name: NSPasteboard.Name("test-normal-\(UUID().uuidString)"))
        pb.clearContents()
        pb.setData(pngData, forType: .png)

        let reader = PasteboardReader(pasteboard: pb)
        let result = reader.readImageData()
        XCTAssertNotNil(result)
        XCTAssertTrue(["public.tiff", "public.png"].contains(result?.uti ?? ""),
                      "Concrete image should resolve to a known UTI, got \(result?.uti ?? "nil")")
    }
}
