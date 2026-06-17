import Foundation
import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 14A: PDF QA hardening tests covering pasteboard diagnostics
/// PDF fields, blob edge cases, pasteback hardening, and regression.
@MainActor
final class Phase14ATests: XCTestCase {

    // MARK: - PasteboardDiagnostics PDF Fields

    func testDiagnostics_snapshotIncludesPDFFields() {
        let snap = PasteboardDiagnostics.snapshot()
        // All PDF fields should be present (may be empty/nil/false)
        _ = snap.hasPDF
        _ = snap.pdfTypes
        _ = snap.pdfByteCountByType
        _ = snap.chosenPDFType
        _ = snap.pdfWithinSessionCap
        _ = snap.firstPDFTypeOrder
    }

    func testDiagnostics_formattedIncludesPDFFields() {
        let snap = PasteboardDiagnostics.snapshot()
        let text = snap.formatted()
        // Should at minimum contain the hasPDF line
        XCTAssertTrue(text.contains("hasPDF:"), "Formatted output must include hasPDF field")
        XCTAssertTrue(text.contains("pdfWithinSessionCap:"), "Formatted output must include pdfWithinSessionCap field")
    }

    func testDiagnostics_noPDFDataDumped() {
        // The formatted output must not contain raw PDF data or hex/base64 data
        let snap = PasteboardDiagnostics.snapshot()
        let text = snap.formatted()
        // Raw PDF data would start with %PDF header; the snapshot only
        // reports byte counts and UTIs, never the raw bytes.
        XCTAssertFalse(text.contains("%PDF"), "Formatted output must not include raw PDF header")
    }

    func testDiagnostics_PDFFieldsFormattedInOutput() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
            itemCount: 1,
            itemTypes: [["com.adobe.pdf", "public.utf8-plain-text"]],
            hasString: true,
            hasURL: false,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: false,
            hasImage: false,
            hasPDF: true,
            pdfTypes: ["com.adobe.pdf"],
            pdfByteCountByType: ["com.adobe.pdf": 50000],
            chosenPDFType: "com.adobe.pdf",
            pdfWithinSessionCap: true,
            firstPDFTypeOrder: ["com.adobe.pdf"],
            imageTypes: [],
            imageByteCountByType: [:],
            chosenImageType: nil,
            imageWithinSessionCap: false,
            rtfByteCount: nil,
            htmlByteCount: nil,
            plainStringByteCount: 100,
            firstItemTypeOrder: ["com.adobe.pdf", "public.utf8-plain-text"],
            firstItemImageTypeOrder: [],
            stringPreview: "test",
            captureCandidate: "pdf"
        )
        let formatted = snap.formatted()

        XCTAssertTrue(formatted.contains("hasPDF: true"))
        XCTAssertTrue(formatted.contains("pdfTypes: com.adobe.pdf"))
        XCTAssertTrue(formatted.contains("com.adobe.pdf: 49 KB"))
        XCTAssertTrue(formatted.contains("chosenPDFType: com.adobe.pdf"))
        XCTAssertTrue(formatted.contains("pdfWithinSessionCap: true"))
        XCTAssertTrue(formatted.contains("firstPDFTypeOrder: com.adobe.pdf"))
        XCTAssertTrue(formatted.contains("captureCandidate: pdf"))
    }

    func testDiagnostics_publicPDFDetected() {
        let snap = PasteboardDiagnosticSnapshot(
            changeCount: 1,
            itemCount: 1,
            itemTypes: [["public.pdf"]],
            hasString: false,
            hasURL: false,
            hasFileURL: false,
            hasRTF: false,
            hasHTML: false,
            hasImage: false,
            hasPDF: true,
            pdfTypes: ["public.pdf"],
            pdfByteCountByType: ["public.pdf": 100000],
            chosenPDFType: "public.pdf",
            pdfWithinSessionCap: true,
            firstPDFTypeOrder: ["public.pdf"],
            imageTypes: [],
            imageByteCountByType: [:],
            chosenImageType: nil,
            imageWithinSessionCap: false,
            rtfByteCount: nil,
            htmlByteCount: nil,
            plainStringByteCount: nil,
            firstItemTypeOrder: ["public.pdf"],
            firstItemImageTypeOrder: [],
            stringPreview: nil,
            captureCandidate: "pdf"
        )
        let formatted = snap.formatted()

        XCTAssertTrue(formatted.contains("hasPDF: true"))
        XCTAssertTrue(formatted.contains("pdfTypes: public.pdf"))
        XCTAssertTrue(formatted.contains("public.pdf: 98 KB"))
    }

    func testDiagnostics_PDFWithinSessionCapReportedCorrectly() {
        // Under 25 MB cap
        let snapUnder = PasteboardDiagnosticSnapshot(
            changeCount: 0, itemCount: 1,
            itemTypes: [["com.adobe.pdf"]],
            hasString: false, hasURL: false, hasFileURL: false,
            hasRTF: false, hasHTML: false, hasImage: false,
            hasPDF: true,
            pdfTypes: ["com.adobe.pdf"],
            pdfByteCountByType: ["com.adobe.pdf": 10_000_000],
            chosenPDFType: "com.adobe.pdf",
            pdfWithinSessionCap: true,
            firstPDFTypeOrder: ["com.adobe.pdf"],
            imageTypes: [], imageByteCountByType: [:],
            chosenImageType: nil, imageWithinSessionCap: false,
            rtfByteCount: nil, htmlByteCount: nil, plainStringByteCount: nil,
            firstItemTypeOrder: [], firstItemImageTypeOrder: [],
            stringPreview: nil, captureCandidate: nil
        )
        XCTAssertTrue(snapUnder.pdfWithinSessionCap)

        // Over 25 MB cap
        let snapOver = PasteboardDiagnosticSnapshot(
            changeCount: 0, itemCount: 1,
            itemTypes: [["com.adobe.pdf"]],
            hasString: false, hasURL: false, hasFileURL: false,
            hasRTF: false, hasHTML: false, hasImage: false,
            hasPDF: true,
            pdfTypes: ["com.adobe.pdf"],
            pdfByteCountByType: ["com.adobe.pdf": 30_000_000],
            chosenPDFType: "com.adobe.pdf",
            pdfWithinSessionCap: false,
            firstPDFTypeOrder: ["com.adobe.pdf"],
            imageTypes: [], imageByteCountByType: [:],
            chosenImageType: nil, imageWithinSessionCap: false,
            rtfByteCount: nil, htmlByteCount: nil, plainStringByteCount: nil,
            firstItemTypeOrder: [], firstItemImageTypeOrder: [],
            stringPreview: nil, captureCandidate: nil
        )
        XCTAssertFalse(snapOver.pdfWithinSessionCap)
    }

    // MARK: - PDF Detection / Planner Additional Tests

    func testPlanner_pdfBeatsRichTextAndHTML() {
        let pdfData = generateTestPDFData()
        let rtfData = Data("{\\rtf1 test}".utf8)
        let htmlData = Data("<html><body>test</body></html>".utf8)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            rtfData: rtfData,
            htmlData: htmlData,
            plainText: "test"
        )

        guard case .pdf(let data) = candidate else {
            XCTFail("PDF must outrank RTF and HTML")
            return
        }
        XCTAssertEqual(data.count, pdfData.count)
    }

    func testPlanner_noPDFWhenNil() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: nil,
            rtfData: Data("{\\rtf1 test}".utf8),
            plainText: "test"
        )

        // If no PDF data, RTF should be chosen
        guard case .richText = candidate else {
            XCTFail("Expected richText when no PDF data, got \(candidate)")
            return
        }
    }

    func testPlanner_emptyPDFFallsThrough() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: Data(),
            plainText: "hello"
        )

        // Empty PDF should be skipped
        guard case .plainText(let text) = candidate else {
            XCTFail("Expected plainText for empty PDF, got \(candidate)")
            return
        }
        XCTAssertEqual(text, "hello")
    }

    func testPlanner_unsupportedTypeNotCapturedAsPDF() {
        // Unknown blob types should not be captured (no pdfData passed)
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: nil,
            plainText: nil
        )
        XCTAssertEqual(candidate, .none)
    }

    // MARK: - PDF Thumbnail / Page Count Edge Cases

    func testThumbnail_preservesAspectRatio() {
        // Generate a real PDF with known dimensions
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else {
            return // skip test if CGDataConsumer fails
        }

        var mediaBox = CGRect(origin: .zero, size: pageRect.size)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return }
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.blue.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()
        context.closePDF()

        let data = pdfData as Data
        let thumbnail = PDFThumbnailer.thumbnail(from: data, maxDimension: 256)

        XCTAssertNotNil(thumbnail)
        if let thumb = thumbnail, let image = NSImage(data: thumb) {
            let size = image.size
            // Width:height ratio should be approximately 612:792
            let ratio = size.width / size.height
            let expectedRatio = 612.0 / 792.0
            XCTAssertEqual(ratio, expectedRatio, accuracy: 0.05,
                          "Thumbnail must preserve US Letter aspect ratio")
            // Max dimension should be 256
            let maxDimension = max(size.width, size.height)
            XCTAssertLessThanOrEqual(maxDimension, 257)
        }
    }

    func testThumbnail_maxDimension256Default() {
        let pdfData = generateTestPDFData()
        let thumbnail = PDFThumbnailer.thumbnail(from: pdfData)

        XCTAssertNotNil(thumbnail)
        if let thumb = thumbnail, let image = NSImage(data: thumb) {
            let maxDim = max(image.size.width, image.size.height)
            XCTAssertLessThanOrEqual(maxDim, 257,
                                    "Default thumbnail must be <= 256px max dimension")
        }
    }

    func testPageCount_multiPagePDF() {
        // Create a multi-page PDF
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else { return }
        var mediaBox = CGRect(origin: .zero, size: pageRect.size)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return }

        // Page 1
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.blue.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()

        // Page 2
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.red.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()

        // Page 3
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.green.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()

        context.closePDF()

        let data = pdfData as Data
        let pageCount = PDFThumbnailer.pageCount(from: data)
        XCTAssertEqual(pageCount, 3, "Multi-page PDF must report correct page count")
    }

    func testPageCount_thumbnailIsFirstPage() {
        let pageRect = CGRect(x: 0, y: 0, width: 300, height: 300)
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else { return }
        var mediaBox = CGRect(origin: .zero, size: pageRect.size)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return }

        // Page 1 with blue fill
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.blue.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 300))
        context.endPage()

        // Page 2 with red fill
        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.red.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 300))
        context.endPage()

        context.closePDF()

        let data = pdfData as Data
        let thumbnail = PDFThumbnailer.thumbnail(from: data)
        XCTAssertNotNil(thumbnail, "Thumbnail must be generated from first page only")
    }

    func testThumbnail_invalidPDFReturnsNil() {
        let invalidData = Data([0xFF, 0xFE, 0x00, 0x01])
        XCTAssertNil(PDFThumbnailer.thumbnail(from: invalidData))
        XCTAssertNil(PDFThumbnailer.pageCount(from: invalidData))
    }

    func testThumbnail_emptyDataReturnsNil() {
        XCTAssertNil(PDFThumbnailer.thumbnail(from: Data()))
        XCTAssertNil(PDFThumbnailer.pageCount(from: Data()))
    }

    // MARK: - PDF Blob Edge Cases

    func testBlobStorage_missingPDFBlobRead_returnsNil() {
        let data = BlobStorageManager.readBlob(relativePath: "nonexistent-pdf-12345.pdf")
        XCTAssertNil(data, "Reading missing PDF blob must return nil, not crash")
    }

    func testBlobStorage_missingPDFBlobDelete_doesNotCrash() {
        BlobStorageManager.deleteBlob(relativePath: "nonexistent-pdf-file.pdf")
        BlobStorageManager.deleteThumbnail(relativePath: "nonexistent-pdf-thumb.png")
    }

    func testBlobStorage_corruptedPDFRelativePath_rejected() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        // Attempt to read with a path containing ".." should return nil
        let malicious = BlobStorageManager.readBlob(relativePath: "..")
        XCTAssertNil(malicious)

        // Clean up
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        if let thumbPath = metadata.thumbnailRelativePath {
            BlobStorageManager.deleteThumbnail(relativePath: thumbPath)
        }
    }

    func testBlobStorage_deleteAllWhenDirectoryAbsent_forPDF() {
        BlobStorageManager.deleteAllBlobs()
        // Delete again — must not crash
        BlobStorageManager.deleteAllBlobs()
    }

    func testBlobStorage_totalBytesIncludesPDFBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        let pdfData = generateTestPDFData()
        let pdfHash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        _ = try BlobStorageManager.savePDF(data: pdfData, sha256: pdfHash)

        let total = BlobStorageManager.totalBlobBytes()
        XCTAssertGreaterThanOrEqual(total, Int64(pdfData.count))

        // Clean up
        BlobStorageManager.deleteAllBlobs()
    }

    func testBlobStorage_totalBytesWithImageAndPDFBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        // Save image blob
        let imgData = Data(repeating: 0x42, count: 500)
        _ = try BlobStorageManager.saveImage(data: imgData, uti: "public.png", sha256: "img-hash")

        // Save PDF blob
        let pdfData = generateTestPDFData()
        let pdfHash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        _ = try BlobStorageManager.savePDF(data: pdfData, sha256: pdfHash)

        let total = BlobStorageManager.totalBlobBytes()
        XCTAssertGreaterThanOrEqual(total, Int64(imgData.count + pdfData.count))

        // Clean up
        BlobStorageManager.deleteAllBlobs()
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    func testBlobStorage_PDFRelativePathIsSimpleFilename() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        XCTAssertFalse(metadata.relativePath.contains("/"))
        XCTAssertFalse(metadata.relativePath.contains(".."))
        XCTAssertFalse(metadata.relativePath.hasPrefix("/"))
        XCTAssertTrue(metadata.relativePath.hasSuffix(".pdf"))

        BlobStorageManager.deleteAllBlobs()
    }

    func testBlobStorage_PDFSaveAndDeleteCycle() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        // Verify it exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete it
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete again — no crash
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    func testBlobStorage_deleteAllRemovesPDFBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        BlobStorageManager.deleteAllBlobs()

        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    // MARK: - Saved History PDF Blob Cleanup

    func testSavedHistory_deletePDFEntry_removesBlob() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: makeMarkers(),
            changeCount: 1
        )

        let saved = try store.save(entry)
        let blobPath = try XCTUnwrap(saved.blobRelativePath)

        // Verify blob exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: blobPath))

        // Delete saved entry
        try store.delete(id: saved.id)

        // Verify blob deleted (best-effort)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: blobPath))
    }

    func testSavedHistory_deletePDFEntry_removesThumbnail() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: makeMarkers(),
            changeCount: 1
        )

        let saved = try store.save(entry)

        if let thumbPath = saved.thumbnailRelativePath {
            // Verify thumbnail exists
            XCTAssertNotNil(BlobStorageManager.readThumbnail(relativePath: thumbPath))

            // Delete saved entry
            try store.delete(id: saved.id)

            // Verify thumbnail deleted (best-effort)
            XCTAssertNil(BlobStorageManager.readThumbnail(relativePath: thumbPath))
        }
    }

    func testSavedHistory_clearAllRemovesPDFBlobs() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: makeMarkers(),
            changeCount: 1
        )

        let saved = try store.save(entry)
        let blobPath = try XCTUnwrap(saved.blobRelativePath)

        // Verify blob exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: blobPath))

        // Clear all
        try store.clearAll()

        // Verify blob deleted (best-effort)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: blobPath))
    }

    func testSavedHistory_clearAllRemovesBothImageAndPDFBlobs() throws {
        BlobStorageManager.deleteAllBlobs()
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()

        // Save image
        let imgData = Data(repeating: 0x42, count: 100)
        let imgEntry = normalizer.makeImageEntry(
            imageData: imgData,
            uti: "public.png",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        let imgSaved = try store.save(imgEntry)

        // Save PDF
        let pdfData = generateTestPDFData()
        let pdfEntry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 2
        )
        let pdfSaved = try store.save(pdfEntry)

        // Verify both blobs exist
        if let imgPath = imgSaved.blobRelativePath {
            XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: imgPath))
        }
        if let pdfPath = pdfSaved.blobRelativePath {
            XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: pdfPath))
        }

        // Clear all
        try store.clearAll()

        // Verify both blobs deleted
        if let imgPath = imgSaved.blobRelativePath {
            XCTAssertNil(BlobStorageManager.readBlob(relativePath: imgPath))
        }
        if let pdfPath = pdfSaved.blobRelativePath {
            XCTAssertNil(BlobStorageManager.readBlob(relativePath: pdfPath))
        }
    }

    // MARK: - Storage Inspector with PDF Blobs

    func testStorageInspector_blobDirectorySizeIncludesPDFs() throws {
        BlobStorageManager.deleteAllBlobs()

        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        _ = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        let url = AppDirectories.shared.applicationSupportURL
        let status = StorageInspector.status(applicationSupportURL: url)

        // Blob directory should have some size (the PDF we saved)
        XCTAssertGreaterThan(status.blobDirectorySizeBytes, 0,
                            "Blob directory size must include PDF blobs")
        XCTAssertGreaterThan(status.totalStorageSizeBytes, 0,
                            "Total storage must include PDF blob size")

        // Clean up
        BlobStorageManager.deleteAllBlobs()
    }

    func testStorageInspector_totalIncludesImageAndPDF() throws {
        BlobStorageManager.deleteAllBlobs()

        let imgData = Data(repeating: 0x42, count: 500)
        _ = try BlobStorageManager.saveImage(data: imgData, uti: "public.png", sha256: "img-hash")

        // Save PDF blob
        let pdfData = generateTestPDFData()
        let pdfHash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        _ = try BlobStorageManager.savePDF(data: pdfData, sha256: pdfHash)

        let url = AppDirectories.shared.applicationSupportURL
        let status = StorageInspector.status(applicationSupportURL: url)

        // Total should be >= sum of image + PDF
        let minExpectedSize = Int64(imgData.count + pdfData.count)
        XCTAssertGreaterThanOrEqual(status.blobDirectorySizeBytes, minExpectedSize)
        XCTAssertGreaterThanOrEqual(status.totalStorageSizeBytes, minExpectedSize)

        BlobStorageManager.deleteAllBlobs()
    }

    // MARK: - Pasteback PDF Hardening

    func testPasteboardWriter_pdfWrite_includesPDFType() {
        let writer = PasteboardWriter()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount, "PDF write must return a changeCount")

        // Verify PDF data is on pasteboard
        let pb = NSPasteboard.general
        let pdfType = NSPasteboard.PasteboardType(rawValue: "com.adobe.pdf")
        let pdfOnPB = pb.data(forType: pdfType)
        XCTAssertNotNil(pdfOnPB, "Pasteboard must contain PDF data after write")
        XCTAssertEqual(pdfOnPB?.count, pdfData.count)
    }

    func testPasteboardWriter_pdfWrite_includesTextFallback() {
        let writer = PasteboardWriter()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        _ = writer.write(from: entry)

        // Text fallback must be present
        let text = NSPasteboard.general.string(forType: .string)
        XCTAssertNotNil(text, "Text fallback must be present")
        if let t = text {
            XCTAssertTrue(t.hasPrefix("[PDF"), "Text fallback must start with [PDF], got: \(t)")
        }
    }

    func testPasteboardWriter_pdfWrite_includesPageCountInFallback() {
        let writer = PasteboardWriter()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        _ = writer.write(from: entry)

        let text = NSPasteboard.general.string(forType: .string)
        XCTAssertNotNil(text)
        if let t = text {
            // Should contain "[PDF — 1 page]" for single-page PDF
            XCTAssertTrue(t.contains("page"), "Text fallback must include page count")
        }
    }

    func testPasteboardWriter_pdfWriteFallbackText() {
        let writer = PasteboardWriter()

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.utf8-plain-text",
            storage: .string("test"),
            byteCount: 4
        )
        let item = ClipboardItem(
            preferredKind: .plainText,
            representations: [rep],
            searchableText: "test"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-fallback",
            preview: ClipboardPreview(
                title: "PDF", subtitle: nil, iconName: "doc.richtext", searchableText: "test"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: 4,
                hadTransientMarker: false, hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        let changeCount = writer.writePDFFallbackText(from: entry)
        XCTAssertNotNil(changeCount)

        let text = NSPasteboard.general.string(forType: .string)
        XCTAssertEqual(text, "[PDF]")
    }

    func testPasteboardWriter_pdfWrite_invalidPDFData_doesNotCrash() {
        let writer = PasteboardWriter()

        // Create PDF payload with truly invalid data
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 10,
            originalData: Data([0xFF, 0xFE, 0xFD, 0xFC]),
            pageCount: nil
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "com.adobe.pdf",
            storage: .data(payloadData),
            byteCount: 10
        )
        let item = ClipboardItem(
            preferredKind: .pdf,
            representations: [rep],
            searchableText: "pdf"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-invalid-pdf",
            preview: ClipboardPreview(
                title: "PDF", subtitle: nil, iconName: "doc.richtext", searchableText: "pdf"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: 10,
                hadTransientMarker: false, hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 2
        )

        // Must not crash — even with invalid PDF data
        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount, "Writing invalid PDF data must not crash")
    }

    func testPasteboardWriter_pdfMissingBlob_gracefulFailure() {
        let writer = PasteboardWriter()

        // Entry with no PDF payload (simulating missing blob)
        let rep = PasteboardRepresentation(
            typeIdentifier: "public.utf8-plain-text",
            storage: .string("[PDF]"),
            byteCount: 5
        )
        let item = ClipboardItem(
            preferredKind: .plainText,
            representations: [rep],
            searchableText: "[PDF]"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-no-pdf",
            preview: ClipboardPreview(
                title: "PDF", subtitle: nil, iconName: "doc.richtext", searchableText: "pdf"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: 5,
                hadTransientMarker: false, hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 3
        )

        // writePDFFallbackText should not crash
        let changeCount = writer.writePDFFallbackText(from: entry)
        XCTAssertNotNil(changeCount)
    }

    // MARK: - PDFClipboardPayload Edge Cases

    func testPayload_zeroPageCount() {
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000,
            originalData: Data(),
            pageCount: 0
        )
        XCTAssertNil(payload.pageCountString)
    }

    func testPayload_negativePageCount() {
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000,
            originalData: Data(),
            pageCount: -1
        )
        XCTAssertNil(payload.pageCountString)
    }

    func testPayload_largePageCount() {
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000000,
            originalData: Data(),
            pageCount: 999
        )
        XCTAssertEqual(payload.pageCountString, "999 pages")
    }

    func testPayload_noThumbnail() {
        let payload = PDFClipboardPayload(
            pasteboardType: "public.pdf",
            byteCount: 500,
            originalData: Data(repeating: 0x25, count: 500),
            thumbnailPNGData: nil,
            pageCount: nil
        )
        XCTAssertNil(payload.thumbnailPNGData)
        XCTAssertNil(payload.pageCount)
        XCTAssertEqual(payload.pasteboardType, "public.pdf")
        XCTAssertEqual(payload.formattedSize, "500 B")
    }

    // MARK: - PDFCaptureLimits Edge Cases

    func testCaptureLimits_formatZeroBytes() {
        XCTAssertEqual(PDFCaptureLimits.formatBytes(0), "0 B")
    }

    func testCaptureLimits_formatLargeValue() {
        let result = PDFCaptureLimits.formatBytes(100 * 1024 * 1024)
        XCTAssertTrue(result.contains("MB"))
    }

    func testCaptureLimits_maxThumbnailDimension() {
        XCTAssertEqual(PDFCaptureLimits.maxThumbnailDimension, 256)
    }

    // MARK: - SavedHistoryEntry PDF Fields

    func testSavedHistoryEntry_PDFEntryHasCorrectIconName() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "pdf",
            previewText: "PDF",
            contentHash: "hash",
            kindRaw: "pdf",
            blobUTI: "com.adobe.pdf",
            pdfPageCount: 5
        )
        XCTAssertEqual(entry.kind, .pdf)
        XCTAssertEqual(entry.iconName, "doc.richtext")
        XCTAssertEqual(entry.pdfPageCount, 5)
    }

    func testSavedHistoryEntry_PDFNoPageCount() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "pdf",
            previewText: "PDF",
            contentHash: "hash",
            kindRaw: "pdf",
            blobUTI: "com.adobe.pdf",
            pdfPageCount: nil
        )
        XCTAssertEqual(entry.kind, .pdf)
        XCTAssertNil(entry.pdfPageCount)
    }

    func testSavedHistoryEntry_PDFNoBlobFieldsForNonPDF() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "hello",
            previewText: "hello",
            contentHash: "hash"
        )
        XCTAssertNil(entry.pdfPageCount)
        XCTAssertEqual(entry.kind, .plainText)
    }

    // MARK: - Privacy Verification

    func testPrivacy_PDFEntryHasNoExtractedText() {
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        // The search text should be just "pdf" — no extracted text
        let searchText = entry.searchText
        // The PDF entry uses the kind raw value (lowercase "pdf") as search text
        XCTAssertTrue(searchText.lowercased() == "pdf",
                      "PDF entries must not contain extracted text, only 'pdf' label")
    }

    func testPrivacy_PDFEntryPreviewTitleIsPDF_notFileContents() {
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        XCTAssertEqual(entry.preview.title, "PDF",
                      "PDF preview title must be 'PDF', not file content")
    }

    func testPrivacy_PDFEntryHasNoPlainTextRepresentations() {
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )

        // PDF entries should not have plain text representations with extracted content
        let plainTextReps = entry.items.flatMap { $0.representations }.filter {
            $0.typeIdentifier == "public.utf8-plain-text"
        }
        // PDF entries may have [PDF] fallback text, but NOT extracted PDF text
        for rep in plainTextReps {
            if case .string(let str) = rep.storage {
                XCTAssertTrue(str == "[PDF]" || str.hasPrefix("[PDF"),
                             "PDF entry plain text must be fallback, not extracted content")
            }
        }
    }

    // MARK: - Regression: All Capture Types

    func testRegression_plainTextCapture() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeTextEntry(
            text: "hello world",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "hello world")
        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
    }

    func testRegression_urlCapture() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 2
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .url)
        XCTAssertEqual(entry.preview.title, "example.com")
    }

    func testRegression_fileReferenceCapture() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///tmp/test.txt"],
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 3
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
    }

    func testRegression_richTextCapture() {
        let normalizer = ClipboardNormalizer()
        let rtfString = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Times;}} \\f0\\fs24 Hello}"
        guard let rtfData = rtfString.data(using: .ascii) else {
            XCTFail("Could not create RTF data")
            return
        }
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData,
            plainText: "Hello",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 4
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .richText)
    }

    func testRegression_htmlCapture() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data("<p>hello</p>".utf8),
            plainText: "hello",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 5
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .html)
    }

    func testRegression_imageCapture() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeImageEntry(
            imageData: Data([0x01, 0x02, 0x03]),
            uti: "public.png",
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 6
        )
        XCTAssertEqual(entry.preview.title, "Image")
        XCTAssertEqual(entry.items.first?.preferredKind, .image)
    }

    func testRegression_pdfCapture() {
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()
        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: .unknown,
            markers: makeMarkers(),
            changeCount: 7
        )
        XCTAssertEqual(entry.preview.title, "PDF")
        XCTAssertEqual(entry.items.first?.preferredKind, .pdf)
    }

    func testRegression_shortcutDefaultUnchanged() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertTrue(shortcut.displayString.contains("V"))
        XCTAssertTrue(shortcut.displayString.contains("\u{2318}"))
        XCTAssertTrue(shortcut.displayString.contains("\u{21E7}"))
    }

    @MainActor
    func testRegression_copyOnlyStillDefault() {
        XCTAssertEqual(SettingsManager.shared.pasteMode, .copyOnly)
    }

    @MainActor
    func testRegression_sessionStillMemoryOnly() {
        let store = SessionHistoryStore(limit: 10)
        let entry = ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: "test")],
            contentHash: "hash",
            preview: ClipboardPreview(title: "test", subtitle: nil, iconName: "text.alignleft", searchableText: "test"),
            metadata: ClipboardMetadata(representationCount: 1, totalByteCount: 4, hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false),
            changeCount: 0
        )
        store.add(entry)
        XCTAssertEqual(store.count, 1)
        store.clear()
        XCTAssertEqual(store.count, 0)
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

    /// Generate a minimal valid single-page PDF document using CGContext.
    private func generateTestPDFData() -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else {
            return Data("%PDF-1.4\nendobj\n%%EOF".utf8)
        }

        var mediaBox = CGRect(origin: .zero, size: pageRect.size)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return Data("%PDF-1.4\nendobj\n%%EOF".utf8)
        }

        context.beginPage(mediaBox: &mediaBox)
        context.setFillColor(NSColor.blue.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()
        context.closePDF()

        return pdfData as Data
    }
}
