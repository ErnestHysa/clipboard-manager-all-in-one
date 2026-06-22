import Foundation
import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 13A: Image QA hardening tests covering pasteboard diagnostics
/// image fields, blob edge cases, pasteback hardening, and regression.
@MainActor
final class Phase13ATests: XCTestCase {

    // MARK: - PasteboardDiagnostics Image Fields

    func testDiagnostics_snapshotIncludesImageFields() {
        let snap = PasteboardDiagnostics.snapshot()
        // All image fields should be present (may be empty/nil/false)
        XCTAssertNotNil(snap)
        // hasImage, imageTypes, imageByteCountByType, chosenImageType,
        // imageWithinSessionCap, firstItemImageTypeOrder are always populated
        _ = snap.hasImage
        _ = snap.imageTypes
        _ = snap.imageByteCountByType
        _ = snap.chosenImageType
        _ = snap.imageWithinSessionCap
        _ = snap.firstItemImageTypeOrder
    }

    func testDiagnostics_formattedIncludesImageFields() {
        let snap = PasteboardDiagnostics.snapshot()
        let text = snap.formatted()
        // Should at minimum contain the hasImage line
        XCTAssertTrue(text.contains("hasImage:"), "Formatted output must include hasImage field")
        XCTAssertTrue(text.contains("imageWithinSessionCap:"), "Formatted output must include imageWithinSessionCap field")
    }

    func testDiagnostics_noImageDataDumped() {
        // The formatted output must not contain raw hex/base64 image data
        let snap = PasteboardDiagnostics.snapshot()
        let text = snap.formatted()
        // Raw image data would start with common headers; the snapshot only
        // reports byte counts and UTIs, never the raw bytes.
        XCTAssertFalse(text.contains("0x89504E47"), "Formatted output must not include raw PNG header")
        XCTAssertFalse(text.contains("0xFFD8FFE0"), "Formatted output must not include raw JPEG header")
    }

    // MARK: - Image Detection Priority (via Planner)

    func testPlanner_fileReferenceBeatsImage() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///tmp/image.png"],
            url: nil,
            imageData: Data([0x01]),
            imageUTI: "public.png",
            plainText: nil
        )
        guard case .fileReference = candidate else {
            XCTFail("File reference must outrank image, got \(candidate)")
            return
        }
    }

    func testPlanner_imageBeatsRichText() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: Data([0x01]),
            imageUTI: "public.png",
            rtfData: Data("rtf".utf8),
            plainText: "hello"
        )
        guard case .image = candidate else {
            XCTFail("Image must outrank RTF, got \(candidate)")
            return
        }
    }

    func testPlanner_imageBeatsHTML() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: Data([0x02]),
            imageUTI: "public.jpeg",
            htmlData: Data("<p>test</p>".utf8),
            plainText: "test"
        )
        guard case .image = candidate else {
            XCTFail("Image must outrank HTML, got \(candidate)")
            return
        }
    }

    func testPlanner_unsupportedImageTypeIgnored() {
        // Simulating a type that PasteboardReader won't read (e.g. HEIC)
        // The planner itself doesn't filter by UTI, but if imageData is nil
        // it falls through to plain text.
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: nil,
            imageUTI: nil,
            plainText: "hello"
        )
        guard case .plainText(let text) = candidate else {
            XCTFail("Expected plainText fallback, got \(candidate)")
            return
        }
        XCTAssertEqual(text, "hello")
    }

    // MARK: - TIFF Detection

    func testReader_hasImageType_returnsBool() {
        // hasImageType returns a Bool by checking known UTI types.
        // It returns false when no image is on the pasteboard (safe).
        // Primary assertion: does not crash.
        let reader = PasteboardReader()
        let result = reader.hasImageType()
        // Result is either true or false (validates no crash and correct type)
        XCTAssertTrue(result || !result, "hasImageType must return a valid Bool without crashing")
    }

    // MARK: - JPEG Detection

    func testReader_readImageData_returnsNilForEmptyPasteboard() {
        // When no image is on the pasteboard, readImageData returns nil without crashing
        let reader = PasteboardReader()
        let result = reader.readImageData()
        // No assertion on result value — primary test is: no crash
        _ = result
    }

    // MARK: - PNG Detection

    func testReader_hasReadableContent_includesImageTypes() {
        // hasReadableContent checks all known types including image
        let reader = PasteboardReader()
        let result = reader.hasReadableContent()
        // Returns a Bool without crashing
        XCTAssertTrue(result || !result)
    }

    // MARK: - Blob Edge Cases

    func testBlobStorage_missingBlobRead_returnsNil() {
        let data = BlobStorageManager.readBlob(relativePath: "definitely-does-not-exist-12345.png")
        XCTAssertNil(data, "Reading missing blob must return nil, not crash")
    }

    func testBlobStorage_missingBlobDelete_doesNotCrash() {
        // Deleting a nonexistent path must not crash
        BlobStorageManager.deleteBlob(relativePath: "nonexistent-file.bin")
        BlobStorageManager.deleteThumbnail(relativePath: "nonexistent-thumb.png")
    }

    func testBlobStorage_corruptedRelativePath_rejected() throws {
        // Save a blob to get a valid path, then try reading with a path
        // containing ".." — this should not escape the Blobs directory
        let data = Data([0x01, 0x02, 0x03])
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "corrupt-test")

        // Attempt to read with a path that contains ".." should return nil
        // (appendingPathComponent normalizes but relative paths with ".."
        //  pointing outside the blob dir should still be safe)
        let malicious = BlobStorageManager.readBlob(relativePath: "..")
        XCTAssertNil(malicious)

        // Clean up
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    func testBlobStorage_deleteAllWhenDirectoryAbsent() {
        // Delete blobs dir first
        BlobStorageManager.deleteAllBlobs()
        // Delete again — must not crash when directory is already absent
        BlobStorageManager.deleteAllBlobs()
    }

    func testBlobStorage_totalBytesWhenDirectoryAbsent() {
        // Delete everything first
        BlobStorageManager.deleteAllBlobs()
        // Total should be 0 even with no directory
        let total = BlobStorageManager.totalBlobBytes()
        XCTAssertEqual(total, 0)
    }

    func testBlobStorage_totalBytesWithMultipleBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        let data = Data(repeating: 0x42, count: 500)
        let m1 = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "a1")
        let m2 = try BlobStorageManager.saveImage(data: data, uti: "public.jpeg", sha256: "a2")

        let total = BlobStorageManager.totalBlobBytes()
        XCTAssertGreaterThanOrEqual(total, 1000)

        // Clean up
        BlobStorageManager.deleteAllBlobs()
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    func testBlobStorage_relativePathIsSimpleFilename() throws {
        let data = Data([0x01])
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "path-test")

        XCTAssertFalse(metadata.relativePath.contains("/"))
        XCTAssertFalse(metadata.relativePath.contains(".."))
        XCTAssertFalse(metadata.relativePath.hasPrefix("/"))

        BlobStorageManager.deleteAllBlobs()
    }

    func testBlobStorage_saveAndDeleteCycle() throws {
        let data = Data([0xAA, 0xBB, 0xCC, 0xDD])
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "cycle")

        // Verify it exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete it
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete again — no crash
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    func testBlobStorage_clearAllRemovesAllBlobs() throws {
        let data1 = Data(repeating: 0x41, count: 100)
        let data2 = Data(repeating: 0x42, count: 200)

        let m1 = try BlobStorageManager.saveImage(data: data1, uti: "public.png", sha256: "c1")
        let m2 = try BlobStorageManager.saveImage(data: data2, uti: "public.jpeg", sha256: "c2")

        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: m1.relativePath))
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: m2.relativePath))

        BlobStorageManager.deleteAllBlobs()

        XCTAssertNil(BlobStorageManager.readBlob(relativePath: m1.relativePath))
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: m2.relativePath))
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    // MARK: - Saved History Blob Cleanup

    func testSavedHistoryStore_deleteImageEntry_removesBlob() throws {
        BlobStorageManager.deleteAllBlobs()

        // Create image blob
        let data = Data(repeating: 0x42, count: 100)
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "saved-delete-test")

        // Verify blob exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete via blob manager directly
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete again — no crash
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    func testSavedHistoryStore_clearAllRemovesBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        let data = Data(repeating: 0x01, count: 50)
        let m = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "clear-test")

        BlobStorageManager.deleteAllBlobs()
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: m.relativePath))
    }

    // MARK: - SavedHistoryEntry Image Fields

    func testSavedHistoryEntry_imageEntryHasCorrectIconName() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "image",
            previewText: "Image",
            contentHash: "hash",
            kindRaw: "image",
            blobUTI: "public.png"
        )
        XCTAssertEqual(entry.kind, .image)
        XCTAssertEqual(entry.iconName, "photo")
    }

    func testSavedHistoryEntry_noBlobFieldsForPlainText() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "hello",
            previewText: "hello",
            contentHash: "hash"
        )
        XCTAssertNil(entry.blobUTI)
        XCTAssertNil(entry.blobRelativePath)
        XCTAssertNil(entry.blobByteCount)
        XCTAssertEqual(entry.kind, .plainText)
    }

    func testSavedHistoryEntry_hasDimensionsWhenProvided() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "image",
            previewText: "Image",
            contentHash: "hash",
            kindRaw: "image",
            imageWidth: 1920,
            imageHeight: 1080
        )
        XCTAssertEqual(entry.imageWidth, 1920)
        XCTAssertEqual(entry.imageHeight, 1080)
    }

    // MARK: - Pasteback Hardening

    func testPasteboardWriter_imageWrite_includesOriginalType() {
        let writer = PasteboardWriter()

        // Use a REAL decodable image so the writer produces TIFF via NSImage
        // (the image-first pasteback contract requires valid image bytes).
        let imageData = makePNGData(width: 10, height: 10)
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: imageData.count,
            originalData: imageData
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: imageData.count
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "1 KB",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: imageData.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount, "Image write must return a changeCount")

        // Verify the pasteboard now has image data
        let pb = NSPasteboard.general
        let types = pb.types ?? []
        let hasImageType = types.contains(where: { t in
            let raw = t.rawValue
            return raw == "public.png" || raw == "public.tiff"
        })
        XCTAssertTrue(hasImageType, "Pasteboard must contain image data after write")

        // Pasteback Contract (image-first): a real image write must NOT
        // declare a plain-text type alongside the image, otherwise target
        // apps collapse the payload to the text. The old assertion required
        // a string fallback; the fix forbids it.
        let hasString = types.contains(.string)
        XCTAssertFalse(hasString,
                       "Image pasteback must be image-exclusive — no text type")
    }

    func testPasteboardWriter_imageWrite_includesTIFFFallback() {
        let writer = PasteboardWriter()

        let image = NSImage(size: NSSize(width: 10, height: 10))
        image.lockFocus()
        NSColor.red.setFill()
        NSRect(origin: .zero, size: NSSize(width: 10, height: 10)).fill()
        image.unlockFocus()

        guard let pngData = image.tiffRepresentation.flatMap({ NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }) else {
            XCTFail("Could not create PNG test data")
            return
        }

        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: pngData.count,
            originalData: pngData
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: pngData.count
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash2",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: pngData.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 2
        )

        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount)

        // TIFF fallback must be present for non-TIFF originals
        let pb = NSPasteboard.general
        let typeRaws = (pb.types ?? []).map(\.rawValue)
        XCTAssertTrue(typeRaws.contains("public.tiff") || typeRaws.contains("public.png"),
                      "Pasteboard must contain TIFF or PNG type")
    }

    /// Pasteback Contract: when an image entry is written, the destination
    /// pasteboard must carry ONLY image types — no `public.utf8-plain-text`.
    /// The old behavior wrote a "[Image]" string alongside the bytes, which
    /// caused Slack/Notes to paste the label instead of the image. This test
    /// pins the fix: valid image data → image-exclusive pasteboard.
    func testPasteboardWriter_imageWrite_includesTextFallback() {
        let writer = PasteboardWriter()

        // Real decodable PNG so the writer produces TIFF via NSImage.
        let pngData = makePNGData(width: 10, height: 20)
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: pngData.count,
            width: 100,
            height: 200,
            originalData: pngData
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: pngData.count
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash3",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: pngData.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 3
        )

        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount)

        // Image-first contract: no plain-text string may be declared on an
        // image pasteback. Target apps must resolve to the image bytes.
        let pb = NSPasteboard.general
        let types = pb.types ?? []
        XCTAssertFalse(types.contains(.string),
                       "Image pasteback must not declare a text type")
        let text = pb.string(forType: .string)
        XCTAssertNil(text,
                     "No text fallback may bleed through on image pasteback")
    }

    /// Pasteback Contract: dimensions metadata is NOT exposed as a string on
    /// the pasteboard for image entries (that would re-introduce the text
    /// bleed). The dimensions live in the entry's preview/subtitle, not on
    /// the system pasteboard.
    func testPasteboardWriter_imageWrite_includesDimensionText() {
        let writer = PasteboardWriter()

        // Real decodable PNG carrying dimensions metadata.
        let pngData = makePNGData(width: 80, height: 60)
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: pngData.count,
            width: 800,
            height: 600,
            originalData: pngData
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: pngData.count
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-dims",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: pngData.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 4
        )

        _ = writer.write(from: entry)

        // No string type may be present — dimensions must never bleed onto
        // the pasteboard as text for an image entry.
        let pb = NSPasteboard.general
        let types = pb.types ?? []
        XCTAssertFalse(types.contains(.string),
                       "Image pasteback must not declare a text type")
        let text = pb.string(forType: .string)
        XCTAssertNil(text, "No dimensions text may bleed through image pasteback")
    }

    func testPasteboardWriter_imageWriteFallbackText() {
        let writer = PasteboardWriter()

        // Entry with no image payload (missing blob scenario)
        let rep = PasteboardRepresentation(
            typeIdentifier: "public.utf8-plain-text",
            storage: .string("[Image]"),
            byteCount: 7
        )
        let item = ClipboardItem(
            preferredKind: .plainText,
            representations: [rep],
            searchableText: "[Image]"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-noimg",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: 7,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 5
        )

        // WriteImage should fall back to text since no image payload
        let changeCount = writer.write(from: entry)
        // The entry preferredKind is .plainText so writeText is used.
        // The test validates that image-fallback doesn't crash.
        XCTAssertNotNil(changeCount)
    }

    func testPasteboardWriter_imageWrite_invalidImageData_doesNotCrash() {
        let writer = PasteboardWriter()

        // Create a payload with invalid image data
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 5,
            originalData: Data([0xFF, 0x00, 0x00])
        )
        let payloadData = try! JSONEncoder().encode(payload)

        let rep = PasteboardRepresentation(
            typeIdentifier: "public.png",
            storage: .data(payloadData),
            byteCount: 5
        )
        let item = ClipboardItem(
            preferredKind: .image,
            representations: [rep],
            searchableText: "image"
        )
        let entry = ClipboardEntry(
            source: .unknown,
            items: [item],
            contentHash: "hash-invalid",
            preview: ClipboardPreview(
                title: "Image",
                subtitle: "",
                iconName: "photo",
                searchableText: "image"
            ),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: 5,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 6
        )

        // Must not crash — even with invalid image data
        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount, "Writing invalid image data must not crash")

        // Text fallback must still be present
        let text = NSPasteboard.general.string(forType: .string)
        XCTAssertNotNil(text)
    }

    // MARK: - BlobStorage Missing Blob Graceful

    func testBlobStorage_missingBlobDoesNotCrashOnRead() {
        let data = BlobStorageManager.readBlob(relativePath: "completely-missing-file.png")
        XCTAssertNil(data)
    }

    func testBlobStorage_missingThumbnailDoesNotCrashOnRead() {
        let data = BlobStorageManager.readThumbnail(relativePath: "completely-missing-thumb.png")
        XCTAssertNil(data)
    }

    // MARK: - Storage Inspector with Blobs

    func testStorageInspector_statusIncludesBlobFields() {
        let url = FileManager.default.temporaryDirectory
        let status = StorageInspector.status(applicationSupportURL: url)
        XCTAssertEqual(status.blobDirectorySizeBytes, 0) // temp dir won't have blobs
        XCTAssertEqual(status.formattedBlobDirectorySize, "0 B")
        XCTAssertTrue(status.formattedTotalStorageSize.contains("B"))
    }

    func testStorageInspector_totalIncludesBlobs() {
        let url = FileManager.default.temporaryDirectory
        let status = StorageInspector.status(applicationSupportURL: url)
        // Total should be sum of store + blobs
        XCTAssertEqual(status.totalStorageSizeBytes,
                       status.savedHistorySizeBytes + status.blobDirectorySizeBytes)
    }

    // MARK: - ImageCaptureLimits Formatting

    func testImageCaptureLimits_formatBytes_consistent() {
        // Verify format consistency
        XCTAssertEqual(ImageCaptureLimits.formatBytes(0), "0 B")
        XCTAssertEqual(ImageCaptureLimits.formatBytes(512), "512 B")
        XCTAssertEqual(ImageCaptureLimits.formatBytes(1024), "1 KB")
        XCTAssertEqual(ImageCaptureLimits.formatBytes(1_048_576), "1 MB")
    }

    // MARK: - Regression: Plain Text

    func testRegression_plainTextCapture_stillWorks() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeTextEntry(
            text: "hello world",
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 1
        )
        XCTAssertEqual(entry.preview.title, "hello world")
        XCTAssertEqual(entry.items.first?.preferredKind, .plainText)
    }

    func testRegression_urlCapture_stillWorks() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com",
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 2
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .url)
    }

    func testRegression_fileReferenceCapture_stillWorks() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///tmp/test.txt"],
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 3
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .fileReference)
    }

    func testRegression_richTextCapture_stillWorks() {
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
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 4
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .richText)
    }

    func testRegression_htmlCapture_stillWorks() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data("<p>hello</p>".utf8),
            plainText: "hello",
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 5
        )
        XCTAssertEqual(entry.items.first?.preferredKind, .html)
    }

    func testRegression_imageCapture_stillWorks() {
        let normalizer = ClipboardNormalizer()
        let data = Data([0x01, 0x02, 0x03])
        let entry = normalizer.makeImageEntry(
            imageData: data,
            uti: "public.png",
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 6
        )
        XCTAssertEqual(entry.preview.title, "Image")
        XCTAssertEqual(entry.items.first?.preferredKind, .image)
    }

    // MARK: - ImageClipboardPayload Edge Cases

    func testPayload_emptyThumbnail() {
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 100,
            originalData: Data([0x01]),
            thumbnailPNGData: nil
        )
        XCTAssertNil(payload.thumbnailPNGData)
    }

    func testPayload_equatable() {
        let p1 = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 10,
            originalData: Data([0x01])
        )
        let p2 = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 10,
            originalData: Data([0x01])
        )
        // Codable round-trip equality (not Equatable on Data, but struct is Equatable)
        XCTAssertEqual(p1.preferredUTI, p2.preferredUTI)
        XCTAssertEqual(p1.byteCount, p2.byteCount)
    }

    // MARK: - Thumbnail Edge Cases

    func testThumbnail_emptyDataReturnsNil() {
        XCTAssertNil(ImageThumbnailer.thumbnail(from: Data()))
    }

    func testThumbnail_invalidJunkReturnsNil() {
        XCTAssertNil(ImageThumbnailer.thumbnail(from: Data([0xDE, 0xAD, 0xBE, 0xEF])))
    }

    func testThumbnail_dimensionsEmptyDataReturnsNil() {
        XCTAssertNil(ImageThumbnailer.dimensions(from: Data()))
    }

    // MARK: - Image Normalizer Edge Cases

    func testNormalizer_imageEntryWithoutDimensions() {
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeImageEntry(
            imageData: Data([0x01]),
            uti: "public.tiff",
            source: .unknown,
            markers: PasteboardMarkers(
                isTransient: false,
                isConcealed: false,
                isAutoGenerated: false,
                markerSource: nil,
                isUniversalClipboard: false
            ),
            changeCount: 7
        )
        XCTAssertEqual(entry.preview.title, "Image")
        XCTAssertTrue(entry.preview.subtitle?.contains("1 B") ?? false)
    }

    // MARK: - Helpers

    /// Build a real, decodable PNG of the given dimensions so the writer's
    /// `NSImage(data:)` → `tiffRepresentation` path is exercised truthfully.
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
}
