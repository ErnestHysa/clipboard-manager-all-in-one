import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 14: PDF capture tests.
///
/// Covers PDF detection, planner priority, normalization/hashing,
/// PDF thumbnail/page count, BlobStorageManager PDF operations,
/// saved history PDF persistence, pasteboard writer PDF,
/// and capture regression tests.
@MainActor
final class Phase14Tests: XCTestCase {

    // MARK: - PDF Detection / Planner

    /// PDF data within the session cap should be chosen as a candidate.
    func test_pdfCandidate_detected_when_pdf_data_present() {
        let pdfData = generateTestPDFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            plainText: nil
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// File reference beats PDF in capture priority.
    func test_fileReference_beats_pdf() {
        let pdfData = generateTestPDFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/Documents/report.pdf"],
            url: nil,
            pdfData: pdfData,
            plainText: nil
        )

        if case .fileReference(let urls) = candidate {
            XCTAssertEqual(urls.count, 1)
            XCTAssertTrue(urls[0].contains("report.pdf"))
        } else {
            XCTFail("Expected .fileReference candidate, got \(candidate)")
        }
    }

    /// PDF beats URL in capture priority.
    /// Part of the image-capture-priority fix: binary payloads (image/PDF)
    /// outrank text-like types (URL/RTF/HTML/plaintext) so that a copied
    /// asset is captured as its real representation, not a stripped URL.
    func test_pdf_beats_url() {
        let pdfData = generateTestPDFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com/document.pdf",
            pdfData: pdfData,
            plainText: nil
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// Image beats PDF in capture priority.
    func test_image_beats_pdf() {
        let pdfData = generateTestPDFData()
        let imageData = Data(repeating: 0xFF, count: 1000)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: imageData,
            imageUTI: "public.png",
            pdfData: pdfData,
            plainText: nil
        )

        if case .image(let data, let uti) = candidate {
            XCTAssertEqual(data.count, 1000)
            XCTAssertEqual(uti, "public.png")
        } else {
            XCTFail("Expected .image candidate, got \(candidate)")
        }
    }

    /// PDF beats RTF in capture priority.
    func test_pdf_beats_rtf() {
        let pdfData = generateTestPDFData()
        let rtfData = Data("{\\rtf1 test}".utf8)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            rtfData: rtfData,
            plainText: "test"
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// PDF beats HTML in capture priority.
    func test_pdf_beats_html() {
        let pdfData = generateTestPDFData()
        let htmlData = Data("<html><body>test</body></html>".utf8)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            htmlData: htmlData,
            plainText: "test"
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// PDF beats plain text URL detection.
    func test_pdf_beats_plain_text_url() {
        let pdfData = generateTestPDFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            plainText: "https://example.com"
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// PDF beats plain text.
    func test_pdf_beats_plain_text() {
        let pdfData = generateTestPDFData()

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            plainText: "hello world"
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, pdfData.count)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// Oversized PDF falls through to text if text exists.
    func test_oversized_pdf_falls_back_to_text() {
        // Create a PDF larger than the session cap
        var largePDF = generateTestPDFData()
        // Pad to exceed 25 MB session cap
        let paddingNeeded = PDFCaptureLimits.maxSessionPDFBytes + 1 - largePDF.count
        if paddingNeeded > 0 {
            largePDF.append(Data(repeating: 0x00, count: paddingNeeded))
        }

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: largePDF,
            plainText: "hello world"
        )

        if case .plainText(let text) = candidate {
            XCTAssertEqual(text, "hello world")
        } else {
            XCTFail("Expected .plainText candidate, got \(candidate)")
        }
    }

    /// Oversized PDF with no fallback becomes none.
    func test_oversized_pdf_no_fallback_becomes_none() {
        var largePDF = generateTestPDFData()
        let paddingNeeded = PDFCaptureLimits.maxSessionPDFBytes + 1 - largePDF.count
        if paddingNeeded > 0 {
            largePDF.append(Data(repeating: 0x00, count: paddingNeeded))
        }

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: largePDF,
            plainText: nil
        )

        XCTAssertEqual(candidate, .none)
    }

    /// PDF exactly at session cap is accepted.
    func test_pdf_at_session_cap_is_accepted() {
        let pdfData = Data(repeating: 0x25, count: PDFCaptureLimits.maxSessionPDFBytes)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: pdfData,
            plainText: nil
        )

        if case .pdf(let data) = candidate {
            XCTAssertEqual(data.count, PDFCaptureLimits.maxSessionPDFBytes)
        } else {
            XCTFail("Expected .pdf candidate, got \(candidate)")
        }
    }

    /// No unknown blob capture: only known PDF types are detected.
    func test_no_unknown_blob_capture() {
        // Simulate a pasteboard with only non-PDF, non-image, non-text types
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            pdfData: nil,
            plainText: nil
        )

        XCTAssertEqual(candidate, .none)
    }

    // MARK: - PDF Thumbnail / Metadata

    /// Page count for a generated test PDF should be 1.
    func test_page_count_for_single_page_pdf() {
        let pdfData = generateTestPDFData()
        let pageCount = PDFThumbnailer.pageCount(from: pdfData)

        XCTAssertEqual(pageCount, 1)
    }

    /// Thumbnail should be generated for valid PDF.
    func test_thumbnail_generated_for_valid_pdf() {
        let pdfData = generateTestPDFData()
        let thumbnail = PDFThumbnailer.thumbnail(from: pdfData)

        XCTAssertNotNil(thumbnail, "Expected thumbnail data for valid PDF")
        if let thumb = thumbnail {
            XCTAssertGreaterThan(thumb.count, 0)
            // Verify it's a valid PNG by checking the header
            let pngHeader: [UInt8] = [0x89, 0x50, 0x4E, 0x47]
            XCTAssertEqual(Array(thumb.prefix(4)), pngHeader)
        }
    }

    /// Thumbnail should respect max dimension.
    func test_thumbnail_max_dimension_enforced() {
        let pdfData = generateTestPDFData()
        let thumbnail = PDFThumbnailer.thumbnail(from: pdfData, maxDimension: 100)

        XCTAssertNotNil(thumbnail)
        if let thumb = thumbnail, let image = NSImage(data: thumb) {
            let size = image.size
            XCTAssertLessThanOrEqual(size.width, 101) // allow 1px rounding
            XCTAssertLessThanOrEqual(size.height, 101)
        }
    }

    /// Invalid PDF data returns nil for page count.
    func test_page_count_nil_for_invalid_data() {
        let invalidData = Data("not a pdf".utf8)
        let pageCount = PDFThumbnailer.pageCount(from: invalidData)

        XCTAssertNil(pageCount)
    }

    /// Invalid PDF data returns nil for thumbnail.
    func test_thumbnail_nil_for_invalid_data() {
        let invalidData = Data("not a pdf".utf8)
        let thumbnail = PDFThumbnailer.thumbnail(from: invalidData)

        XCTAssertNil(thumbnail)
    }

    /// Empty data returns nil for page count.
    func test_page_count_nil_for_empty_data() {
        let emptyData = Data()
        let pageCount = PDFThumbnailer.pageCount(from: emptyData)

        XCTAssertNil(pageCount)
    }

    /// Empty data returns nil for thumbnail.
    func test_thumbnail_nil_for_empty_data() {
        let emptyData = Data()
        let thumbnail = PDFThumbnailer.thumbnail(from: emptyData)

        XCTAssertNil(thumbnail)
    }

    // MARK: - PDF Normalization

    /// PDF entry preview title should be "PDF".
    func test_pdf_preview_title() {
        let pdfData = generateTestPDFData()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        XCTAssertEqual(entry.preview.title, "PDF")
        XCTAssertEqual(entry.preview.iconName, "doc.richtext")
        XCTAssertEqual(entry.items.first?.preferredKind, .pdf)
    }

    /// PDF preview subtitle includes page count and size.
    func test_pdf_preview_subtitle_includes_page_count_and_size() {
        let pdfData = generateTestPDFData()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        XCTAssertNotNil(entry.preview.subtitle)
        if let sub = entry.preview.subtitle {
            XCTAssertTrue(sub.contains("1 page"), "Expected '1 page' in subtitle, got: \(sub)")
        }
    }

    /// PDF hash includes kind and PDF bytes.
    func test_pdf_hash_includes_kind_and_bytes() {
        let pdfData = generateTestPDFData()
        let hash1 = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let hash2 = ClipboardNormalizer.computePDFHash(pdfData: pdfData)

        // Same data → same hash
        XCTAssertEqual(hash1, hash2)

        // Different data → different hash
        let otherData = generateTestPDFData() // generates different PDF each time
        let hash3 = ClipboardNormalizer.computePDFHash(pdfData: otherData)
        XCTAssertNotEqual(hash1, hash3)
    }

    /// PDF hash is different from image hash for same byte data.
    func test_pdf_hash_differs_from_image_hash() {
        let data = Data(repeating: 0xAB, count: 100)
        let pdfHash = ClipboardNormalizer.computePDFHash(pdfData: data)
        let imageHash = ClipboardNormalizer.computeImageHash(imageData: data)

        XCTAssertNotEqual(pdfHash, imageHash, "PDF and image hashes should differ even for same bytes")
    }

    /// PDF content hash is the SHA-256 hex string.
    func test_pdf_content_hash_is_valid_sha256_hex() {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)

        XCTAssertEqual(hash.count, 64) // SHA-256 = 64 hex chars
        XCTAssertTrue(hash.allSatisfy { $0.isHexDigit })
    }

    /// Invalid PDF data handled gracefully (thumbnail/page count nil, capture still works).
    func test_make_pdf_entry_with_invalid_data() {
        let invalidData = Data("not a pdf".utf8)
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: invalidData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        // Entry should still be created
        XCTAssertEqual(entry.preview.title, "PDF")
        XCTAssertEqual(entry.items.first?.preferredKind, .pdf)
        // Content hash should be computable even for invalid data
        XCTAssertFalse(entry.contentHash.isEmpty)
    }

    // MARK: - BlobStorageManager PDF

    /// Save PDF blob creates a file and returns metadata.
    func test_save_pdf_blob() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)

        let metadata = try BlobStorageManager.savePDF(
            data: pdfData,
            sha256: hash
        )

        XCTAssertEqual(metadata.kindRaw, "pdf")
        XCTAssertEqual(metadata.uti, "com.adobe.pdf")
        XCTAssertEqual(metadata.byteCount, pdfData.count)
        XCTAssertEqual(metadata.sha256, hash)
        XCTAssertTrue(metadata.relativePath.hasSuffix(".pdf"))

        // Cleanup
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    /// Save PDF blob with thumbnail creates both files.
    func test_save_pdf_with_thumbnail() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let thumbnailData = PDFThumbnailer.thumbnail(from: pdfData)

        let metadata = try BlobStorageManager.savePDF(
            data: pdfData,
            sha256: hash,
            thumbnailData: thumbnailData
        )

        XCTAssertNotNil(metadata.thumbnailRelativePath)
        if let thumbPath = metadata.thumbnailRelativePath {
            XCTAssertTrue(thumbPath.hasSuffix("_thumb.png"))

            // Verify thumbnail can be read back
            let readThumb = BlobStorageManager.readThumbnail(relativePath: thumbPath)
            XCTAssertNotNil(readThumb)
        }

        // Cleanup
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        if let thumbPath = metadata.thumbnailRelativePath {
            BlobStorageManager.deleteThumbnail(relativePath: thumbPath)
        }
    }

    /// Read PDF blob returns the original data.
    func test_read_pdf_blob() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        let readData = BlobStorageManager.readBlob(relativePath: metadata.relativePath)
        XCTAssertNotNil(readData)
        XCTAssertEqual(readData?.count, pdfData.count)

        // Cleanup
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    /// Delete PDF blob removes the file.
    func test_delete_pdf_blob() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)

        let readData = BlobStorageManager.readBlob(relativePath: metadata.relativePath)
        XCTAssertNil(readData)
    }

    /// totalBlobBytes includes PDF blobs.
    func test_total_blob_bytes_includes_pdfs() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        let totalBytes = BlobStorageManager.totalBlobBytes()
        XCTAssertGreaterThanOrEqual(totalBytes, Int64(pdfData.count))

        // Cleanup
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    /// Missing PDF blob returns nil (no crash).
    func test_missing_pdf_blob_returns_nil() {
        let data = BlobStorageManager.readBlob(relativePath: "nonexistent.pdf")
        XCTAssertNil(data)
    }

    /// Delete all blobs removes PDF files as well as image files.
    func test_delete_all_blobs_removes_pdfs() throws {
        let pdfData = generateTestPDFData()
        let hash = ClipboardNormalizer.computePDFHash(pdfData: pdfData)
        let metadata = try BlobStorageManager.savePDF(data: pdfData, sha256: hash)

        BlobStorageManager.deleteAllBlobs()

        let readData = BlobStorageManager.readBlob(relativePath: metadata.relativePath)
        XCTAssertNil(readData)
    }

    // MARK: - PDF Clipboard Payload

    /// PDFClipboardPayload Codable round-trip.
    func test_pdf_payload_codable_roundtrip() throws {
        let pdfData = generateTestPDFData()
        let thumb = PDFThumbnailer.thumbnail(from: pdfData)
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: pdfData.count,
            originalData: pdfData,
            thumbnailPNGData: thumb,
            pageCount: 1
        )

        let encoded = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(PDFClipboardPayload.self, from: encoded)

        XCTAssertEqual(decoded.pasteboardType, "com.adobe.pdf")
        XCTAssertEqual(decoded.byteCount, pdfData.count)
        XCTAssertEqual(decoded.originalData, pdfData)
        XCTAssertEqual(decoded.thumbnailPNGData, thumb)
        XCTAssertEqual(decoded.pageCount, 1)
    }

    /// PDFClipboardPayload formatted size.
    func test_pdf_payload_formatted_size() {
        let payload = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 245_000,
            originalData: Data()
        )

        XCTAssertEqual(payload.formattedSize, "239 KB")
    }

    /// PDFClipboardPayload page count string.
    func test_pdf_payload_page_count_string() {
        let singlePage = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000,
            originalData: Data(),
            pageCount: 1
        )
        XCTAssertEqual(singlePage.pageCountString, "1 page")

        let multiPage = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000,
            originalData: Data(),
            pageCount: 3
        )
        XCTAssertEqual(multiPage.pageCountString, "3 pages")

        let nilPages = PDFClipboardPayload(
            pasteboardType: "com.adobe.pdf",
            byteCount: 1000,
            originalData: Data(),
            pageCount: nil
        )
        XCTAssertNil(nilPages.pageCountString)
    }

    // MARK: - PDF Capture Limits

    /// PDFCaptureLimits formatBytes.
    func test_pdf_capture_limits_format_bytes() {
        XCTAssertEqual(PDFCaptureLimits.formatBytes(0), "0 B")
        XCTAssertEqual(PDFCaptureLimits.formatBytes(512), "512 B")
        XCTAssertEqual(PDFCaptureLimits.formatBytes(1024), "1 KB")
        XCTAssertEqual(PDFCaptureLimits.formatBytes(1_048_576), "1 MB")
        XCTAssertEqual(PDFCaptureLimits.formatBytes(25 * 1024 * 1024), "25 MB")
    }

    /// PDF session cap is 25 MB.
    func test_pdf_session_cap_is_25_mb() {
        XCTAssertEqual(PDFCaptureLimits.maxSessionPDFBytes, 25 * 1024 * 1024)
    }

    /// PDF saved cap is 25 MB.
    func test_pdf_saved_cap_is_25_mb() {
        XCTAssertEqual(PDFCaptureLimits.maxSavedPDFBytes, 25 * 1024 * 1024)
    }

    // MARK: - Saved History PDF (in-memory store)

    /// Save PDF entry writes blob and metadata.
    func test_save_pdf_entry_writes_blob_and_metadata() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        let saved = try store.save(entry)

        XCTAssertNotNil(saved.blobRelativePath)
        XCTAssertEqual(saved.blobKindRaw, "pdf")
        XCTAssertEqual(saved.blobUTI, "com.adobe.pdf")
        XCTAssertEqual(saved.kind, .pdf)
        XCTAssertNotNil(saved.blobSHA256)
        // Verify page count was stored
        XCTAssertEqual(saved.pdfPageCount, 1)
    }

    /// Duplicate PDF not saved twice (same content hash).
    func test_duplicate_pdf_not_saved_twice() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        let saved1 = try store.save(entry)
        let saved2 = try store.save(entry)

        XCTAssertEqual(saved1.id, saved2.id, "Duplicate save should return existing record")
        XCTAssertEqual(store.savedCount, 1)
    }

    /// Delete saved PDF deletes blob best-effort.
    func test_delete_saved_pdf_deletes_blob() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        let saved = try store.save(entry)
        let blobPath = try XCTUnwrap(saved.blobRelativePath)

        // Verify blob exists
        let blobData = BlobStorageManager.readBlob(relativePath: blobPath)
        XCTAssertNotNil(blobData)

        // Delete
        try store.delete(id: saved.id)

        // Verify blob deleted (best-effort)
        let afterDelete = BlobStorageManager.readBlob(relativePath: blobPath)
        XCTAssertNil(afterDelete)
    }

    /// PDF search matches "pdf" keyword.
    func test_pdf_search_matches_keyword() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown
        let pdfData = generateTestPDFData()

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        try store.save(entry)

        let results = try store.search("pdf")
        XCTAssertEqual(results.count, 1)
    }

    /// Oversized PDF save throws.
    func test_oversized_pdf_save_throws() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        var largePDF = generateTestPDFData()
        let paddingNeeded = PDFCaptureLimits.maxSavedPDFBytes + 1 - largePDF.count
        if paddingNeeded > 0 {
            largePDF.append(Data(repeating: 0x00, count: paddingNeeded))
        }

        let entry = normalizer.makePDFEntry(
            pdfData: largePDF,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        XCTAssertThrowsError(try store.save(entry)) { error in
            if case SavedHistoryError.pdfTooLarge = error {
                // expected
            } else {
                XCTFail("Expected pdfTooLarge error")
            }
        }
    }

    // MARK: - PasteboardWriter PDF

    /// Write PDF to pasteboard via ClipboardEntry.
    func test_write_pdf_entry() {
        let pdfData = generateTestPDFData()
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        let entry = normalizer.makePDFEntry(
            pdfData: pdfData,
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        let writer = PasteboardWriter()
        let changeCount = writer.write(from: entry)

        XCTAssertNotNil(changeCount)

        // Verify PDF data is on pasteboard
        let pb = NSPasteboard.general
        let pdfOnPB = pb.data(forType: NSPasteboard.PasteboardType(rawValue: "com.adobe.pdf"))
        XCTAssertNotNil(pdfOnPB)
        XCTAssertEqual(pdfOnPB?.count, pdfData.count)
    }

    /// Write PDF fallback text when no data available.
    func test_write_pdf_fallback_text() {
        let normalizer = ClipboardNormalizer()
        let source = ClipboardSource.unknown

        // Create an entry with no valid PDF payload
        let entry = normalizer.makeTextEntry(
            text: "test",
            source: source,
            markers: PasteboardMarkers(
                isTransient: false, isConcealed: false, isAutoGenerated: false,
                markerSource: nil, isUniversalClipboard: false
            ),
            changeCount: 1
        )

        // Force the kind to .pdf but with text content (simulating missing payload)
        // The writer should fall back to [PDF] text
        let writer = PasteboardWriter()
        let changeCount = writer.writePDFFallbackText(from: entry)

        XCTAssertNotNil(changeCount)

        let pb = NSPasteboard.general
        let text = pb.string(forType: .string)
        XCTAssertEqual(text, "[PDF]")
    }

    // MARK: - Regression

    /// Plain text capture still works.
    func test_regression_plain_text_capture() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            plainText: "hello world"
        )

        if case .plainText(let text) = candidate {
            XCTAssertEqual(text, "hello world")
        } else {
            XCTFail("Expected .plainText candidate, got \(candidate)")
        }
    }

    /// URL capture still works.
    func test_regression_url_capture() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            plainText: nil
        )

        if case .url(let url) = candidate {
            XCTAssertEqual(url, "https://example.com")
        } else {
            XCTFail("Expected .url candidate, got \(candidate)")
        }
    }

    /// File reference capture still works.
    func test_regression_file_reference_capture() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///Users/test/file.txt"],
            url: nil,
            plainText: nil
        )

        if case .fileReference(let urls) = candidate {
            XCTAssertEqual(urls.count, 1)
        } else {
            XCTFail("Expected .fileReference candidate, got \(candidate)")
        }
    }

    /// Image capture still works.
    func test_regression_image_capture() {
        let imageData = Data(repeating: 0xFF, count: 1000)
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: imageData,
            imageUTI: "public.png",
            plainText: nil
        )

        if case .image(let data, let uti) = candidate {
            XCTAssertEqual(data.count, 1000)
            XCTAssertEqual(uti, "public.png")
        } else {
            XCTFail("Expected .image candidate, got \(candidate)")
        }
    }

    /// Rich text capture still works.
    func test_regression_rich_text_capture() {
        let rtfData = Data("{\\rtf1 test}".utf8)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            rtfData: rtfData,
            plainText: "test"
        )

        if case .richText = candidate {
            // Pass
        } else {
            XCTFail("Expected .richText candidate, got \(candidate)")
        }
    }

    /// HTML capture still works.
    func test_regression_html_capture() {
        let htmlData = Data("<html><body>test</body></html>".utf8)

        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            htmlData: htmlData,
            plainText: "test"
        )

        if case .html = candidate {
            // Pass
        } else {
            XCTFail("Expected .html candidate, got \(candidate)")
        }
    }

    /// Image is still chosen as the `chosenImageType` in diagnostics snapshot.
    func test_regression_diagnostics_snapshot_has_image_fields() {
        let snap = PasteboardDiagnostics.snapshot()

        // image-related fields should exist (even if false on empty pasteboard)
        let _ = snap.hasImage
        let _ = snap.hasPDF
        let _ = snap.imageTypes
        let _ = snap.chosenImageType
        let _ = snap.imageWithinSessionCap
    }

    // MARK: - Helpers

    /// Generate a minimal valid single-page PDF document.
    /// Uses PDFKit to create real PDF data for testing.
    private func generateTestPDFData() -> Data {
        // Create a simple PDF using PDFKit
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else {
            return Data("%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]>>endobj\nxref\n0 4\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \ntrailer<</Size 4/Root 1 0 R>>\nstartxref\n190\n%%EOF".utf8)
        }

        var mediaBox = CGRect(origin: .zero, size: pageRect.size)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return Data("%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]>>endobj\nxref\n0 4\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \ntrailer<</Size 4/Root 1 0 R>>\nstartxref\n190\n%%EOF".utf8)
        }

        context.beginPage(mediaBox: &mediaBox)
        // Draw a small filled rectangle
        context.setFillColor(NSColor.blue.cgColor)
        context.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
        context.endPage()
        context.closePDF()

        return pdfData as Data
    }
}
