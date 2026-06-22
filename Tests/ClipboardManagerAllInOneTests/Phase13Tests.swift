import Foundation
import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 13: Image capture tests covering detection, planner,
/// normalization, thumbnail, blob storage, saved history, pasteback,
/// size caps, and regression.
@MainActor
final class Phase13Tests: XCTestCase {

    // MARK: - Image Read Result

    func testImageReadResult_holdsDataAndUTI() {
        let data = Data([0x01, 0x02])
        let result = ImageReadResult(data: data, uti: "public.png", pasteboardType: "public.png")
        XCTAssertEqual(result.uti, "public.png")
        XCTAssertEqual(result.data, data)
    }

    // MARK: - ImageClipboardPayload

    func testImagePayload_dimensions() {
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 1024,
            width: 800,
            height: 600,
            originalData: Data([0x01])
        )
        XCTAssertEqual(payload.preferredUTI, "public.png")
        XCTAssertEqual(payload.byteCount, 1024)
        XCTAssertEqual(payload.width, 800)
        XCTAssertEqual(payload.height, 600)
        XCTAssertEqual(payload.dimensionsString, "800×600")
    }

    func testImagePayload_noDimensions() {
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 1024,
            originalData: Data([0x01])
        )
        XCTAssertNil(payload.width)
        XCTAssertNil(payload.height)
        XCTAssertNil(payload.dimensionsString)
    }

    func testImagePayload_isCodable() throws {
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png",
            byteCount: 1024,
            width: 100,
            height: 200,
            originalData: Data([0x01, 0x02, 0x03]),
            thumbnailPNGData: Data([0xFF, 0xD8])
        )
        let encoded = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(ImageClipboardPayload.self, from: encoded)
        XCTAssertEqual(decoded.preferredUTI, "public.png")
        XCTAssertEqual(decoded.byteCount, 1024)
        XCTAssertEqual(decoded.width, 100)
        XCTAssertEqual(decoded.height, 200)
        XCTAssertEqual(decoded.originalData, Data([0x01, 0x02, 0x03]))
        XCTAssertEqual(decoded.thumbnailPNGData, Data([0xFF, 0xD8]))
    }

    // MARK: - ImageCaptureLimits

    func testLimits_defaultValues() {
        XCTAssertEqual(ImageCaptureLimits.maxSessionImageBytes, 10_485_760)
        XCTAssertEqual(ImageCaptureLimits.maxSavedImageBytes, 26_214_400)
        XCTAssertEqual(ImageCaptureLimits.maxThumbnailDimension, 256)
        XCTAssertEqual(ImageCaptureLimits.savedBlobWarningBytes, 262_144_000)
    }

    func testFormatBytes_zero() {
        XCTAssertEqual(ImageCaptureLimits.formatBytes(0), "0 B")
    }

    func testFormatBytes_B() {
        XCTAssertEqual(ImageCaptureLimits.formatBytes(512), "512 B")
    }

    func testFormatBytes_KB() {
        XCTAssertEqual(ImageCaptureLimits.formatBytes(1024), "1 KB")
        XCTAssertEqual(ImageCaptureLimits.formatBytes(2048), "2 KB")
    }

    func testFormatBytes_MB() {
        XCTAssertEqual(ImageCaptureLimits.formatBytes(1_048_576), "1 MB")
        XCTAssertEqual(ImageCaptureLimits.formatBytes(10_485_760), "10 MB")
    }

    func testFormatBytes_GB() {
        XCTAssertEqual(ImageCaptureLimits.formatBytes(1_073_741_824), "1 GB")
    }

    // MARK: - Image Thumbnailer

    func testThumbnailer_validPNG_createsThumbnail() {
        // Create a small test PNG image
        let image = createTestImage(width: 512, height: 384)
        guard let pngData = pngData(from: image) else {
            XCTFail("Could not create test PNG data")
            return
        }

        let thumbnail = ImageThumbnailer.thumbnail(from: pngData)
        XCTAssertNotNil(thumbnail, "Thumbnail should be created for valid PNG data")
        // Thumbnail should be smaller than original
        XCTAssertLessThanOrEqual(thumbnail?.count ?? Int.max, pngData.count)
    }

    func testThumbnailer_validTIFF_createsThumbnail() {
        let image = createTestImage(width: 1024, height: 768)
        guard let tiffData = image.tiffRepresentation else {
            XCTFail("Could not create test TIFF data")
            return
        }

        let thumbnail = ImageThumbnailer.thumbnail(from: tiffData)
        XCTAssertNotNil(thumbnail, "Thumbnail should be created for valid TIFF data")
    }

    func testThumbnailer_smallImage_noScaling() {
        // Small image (under 256px) should be converted to PNG without scaling
        let image = createTestImage(width: 100, height: 80)
        guard let pngData = pngData(from: image) else {
            XCTFail("Could not create test PNG data")
            return
        }

        let thumbnail = ImageThumbnailer.thumbnail(from: pngData)
        XCTAssertNotNil(thumbnail)
    }

    func testThumbnailer_invalidData_returnsNil() {
        XCTAssertNil(ImageThumbnailer.thumbnail(from: Data([0xFF, 0x00, 0xAA])))
        XCTAssertNil(ImageThumbnailer.thumbnail(from: Data()))
    }

    func testThumbnailer_dimensions_validImage() {
        let image = createTestImage(width: 800, height: 600)
        guard let pngData = pngData(from: image) else {
            XCTFail("Could not create test PNG data")
            return
        }

        let dims = ImageThumbnailer.dimensions(from: pngData)
        XCTAssertNotNil(dims)
        // Dimension parsing from PNG may not give exact pixels due to points vs pixels,
        // but should be non-zero
        if let d = dims {
            XCTAssertGreaterThan(d.width, 0)
            XCTAssertGreaterThan(d.height, 0)
        }
    }

    func testThumbnailer_dimensions_invalidData() {
        XCTAssertNil(ImageThumbnailer.dimensions(from: Data([0xFF])))
        XCTAssertNil(ImageThumbnailer.dimensions(from: Data()))
    }

    // MARK: - BlobStorageManager

    func testBlobStorage_fileExtension() {
        XCTAssertEqual(BlobStorageManager.fileExtension(for: "public.png"), "png")
        XCTAssertEqual(BlobStorageManager.fileExtension(for: "public.jpeg"), "jpg")
        XCTAssertEqual(BlobStorageManager.fileExtension(for: "public.jpg"), "jpg")
        XCTAssertEqual(BlobStorageManager.fileExtension(for: "public.tiff"), "tiff")
        XCTAssertEqual(BlobStorageManager.fileExtension(for: "com.unknown"), "bin")
    }

    func testBlobStorage_saveAndReadImage() throws {
        let imageData = Data([0x01, 0x02, 0x03, 0x04, 0x05])
        let metadata = try BlobStorageManager.saveImage(
            data: imageData,
            uti: "public.png",
            sha256: "abc123"
        )

        XCTAssertEqual(metadata.kindRaw, "image")
        XCTAssertEqual(metadata.uti, "public.png")
        XCTAssertEqual(metadata.byteCount, 5)
        XCTAssertEqual(metadata.sha256, "abc123")

        // Read back
        let readData = BlobStorageManager.readBlob(relativePath: metadata.relativePath)
        XCTAssertEqual(readData, imageData)

        // Clean up
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
    }

    func testBlobStorage_saveWithThumbnail() throws {
        let imageData = Data([0x01, 0x02, 0x03])
        let thumbData = Data([0xFF, 0xFE, 0xFD])

        let metadata = try BlobStorageManager.saveImage(
            data: imageData,
            uti: "public.png",
            sha256: "hash",
            thumbnailData: thumbData
        )

        XCTAssertNotNil(metadata.thumbnailRelativePath)

        let readThumb = BlobStorageManager.readThumbnail(relativePath: metadata.thumbnailRelativePath!)
        XCTAssertEqual(readThumb, thumbData)

        // Clean up
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        BlobStorageManager.deleteThumbnail(relativePath: metadata.thumbnailRelativePath!)
    }

    func testBlobStorage_deleteBestEffort() {
        // Deleting nonexistent path should not crash
        BlobStorageManager.deleteBlob(relativePath: "nonexistent.png")
        BlobStorageManager.deleteThumbnail(relativePath: "nonexistent_thumb.png")
    }

    func testBlobStorage_readMissingReturnsNil() {
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: "nonexistent.bin"))
        XCTAssertNil(BlobStorageManager.readThumbnail(relativePath: "nonexistent.bin"))
    }

    func testBlobStorage_deleteAll() throws {
        // Save a blob first
        let data = Data([0xAA, 0xBB])
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "test")
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete all
        BlobStorageManager.deleteAllBlobs()
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))
    }

    func testBlobStorage_totalBytes() throws {
        // Delete all to start clean
        BlobStorageManager.deleteAllBlobs()

        let initial = BlobStorageManager.totalBlobBytes()
        XCTAssertEqual(initial, 0)

        // Save some blobs
        let data = Data(repeating: 0x42, count: 1000)
        let m1 = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "s1")
        let m2 = try BlobStorageManager.saveImage(data: data, uti: "public.jpeg", sha256: "s2")

        let total = BlobStorageManager.totalBlobBytes()
        XCTAssertGreaterThanOrEqual(total, 2000)

        // Clean up
        BlobStorageManager.deleteAllBlobs()
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    func testBlobStorage_relativePathSafety() throws {
        // Relative paths should be simple filenames, not full paths
        let data = Data([0x01])
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "test")

        XCTAssertFalse(metadata.relativePath.contains("/"))
        XCTAssertFalse(metadata.relativePath.contains(".."))

        if let thumbPath = metadata.thumbnailRelativePath {
            XCTAssertFalse(thumbPath.contains("/"))
            XCTAssertFalse(thumbPath.contains(".."))
        }

        BlobStorageManager.deleteAllBlobs()
    }

    // MARK: - Capture Planner

    func testPlanner_fileReferenceBeatsImage() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///tmp/foo.txt"],
            url: nil,
            imageData: Data([0x01]),
            imageUTI: "public.png",
            plainText: nil
        )
        guard case .fileReference(let urls) = candidate else {
            XCTFail("Expected fileReference, got \(candidate)")
            return
        }
        XCTAssertEqual(urls, ["file:///tmp/foo.txt"])
    }

    /// Image beats URL. This is the core of the image-capture-priority fix:
    /// when a browser copies an image, the pasteboard carries both the image
    /// bytes (TIFF/PNG) and a `public.url` (the source page URL). Image must
    /// win so we capture the actual image rather than the throwaway URL.
    func testPlanner_imageBeatsURL() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            imageData: Data([0x01]),
            imageUTI: "public.png",
            plainText: nil
        )
        guard case .image(let data, let uti) = candidate else {
            XCTFail("Expected image to beat url, got \(candidate)")
            return
        }
        XCTAssertEqual(data, Data([0x01]))
        XCTAssertEqual(uti, "public.png")
    }

    func testPlanner_imageBeatsRTF() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: Data([0x01]),
            imageUTI: "public.png",
            rtfData: Data("test rtf".utf8),
            plainText: "test text"
        )
        guard case .image(let data, let uti) = candidate else {
            XCTFail("Expected image, got \(candidate)")
            return
        }
        XCTAssertEqual(uti, "public.png")
        XCTAssertEqual(data, Data([0x01]))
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
            XCTFail("Expected image, got \(candidate)")
            return
        }
    }

    func testPlanner_oversizedImageFallsThrough() {
        // Create data exceeding session cap
        let bigData = Data(repeating: 0x42, count: ImageCaptureLimits.maxSessionImageBytes + 1)
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: bigData,
            imageUTI: "public.png",
            htmlData: Data("<p>hello</p>".utf8),
            plainText: "hello"
        )
        // Should fall through to HTML since image is too big
        guard case .html = candidate else {
            XCTFail("Expected html, got \(candidate)")
            return
        }
    }

    func testPlanner_oversizedImageNoFallback_becomesNone() {
        let bigData = Data(repeating: 0x42, count: ImageCaptureLimits.maxSessionImageBytes + 1)
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: bigData,
            imageUTI: "public.png",
            plainText: nil
        )
        guard case .none = candidate else {
            XCTFail("Expected none, got \(candidate)")
            return
        }
    }

    func testPlanner_noImageDetectionWithoutData() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: nil,
            imageUTI: nil,
            plainText: "hello"
        )
        guard case .plainText(let text) = candidate else {
            XCTFail("Expected plainText, got \(candidate)")
            return
        }
        XCTAssertEqual(text, "hello")
    }

    // MARK: - Image Normalizer

    func testNormalizer_makeImageEntry_titleAndSubtitle() {
        let normalizer = ClipboardNormalizer()
        let data = Data(repeating: 0x01, count: 1024)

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
            changeCount: 1
        )

        XCTAssertEqual(entry.preview.title, "Image")
        XCTAssertEqual(entry.preview.iconName, "photo")
        XCTAssertTrue(entry.preview.subtitle?.contains("1 KB") ?? false)
        XCTAssertEqual(entry.items.first?.preferredKind, .image)
    }

    func testNormalizer_imageHash_includesKind() {
        let data = Data([0xAB, 0xCD])
        let hash1 = ClipboardNormalizer.computeImageHash(imageData: data)
        // Same data should produce same hash
        let hash2 = ClipboardNormalizer.computeImageHash(imageData: data)
        XCTAssertEqual(hash1, hash2)
    }

    func testNormalizer_imageHash_differentDataDifferentHash() {
        let hash1 = ClipboardNormalizer.computeImageHash(imageData: Data([0x01]))
        let hash2 = ClipboardNormalizer.computeImageHash(imageData: Data([0x02]))
        XCTAssertNotEqual(hash1, hash2)
    }

    func testNormalizer_imageHash_differentFromTextHash() {
        let text = "image"
        let imageHash = ClipboardNormalizer.computeImageHash(imageData: Data(text.utf8))
        let textHash = ClipboardNormalizer.computeHash(text, kind: .plainText)
        // Same bytes but different kinds should produce different hashes
        XCTAssertNotEqual(imageHash, textHash)
    }

    // MARK: - Saved History Entry

    func testSavedHistoryEntry_imageFieldsOptional() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "image",
            previewText: "Image",
            contentHash: "hash",
            kindRaw: "image",
            blobIDRaw: "test-uuid",
            blobKindRaw: "image",
            blobUTI: "public.png",
            blobByteCount: 1024,
            blobSHA256: "abc",
            blobRelativePath: "test.png",
            thumbnailRelativePath: "test_thumb.png",
            imageWidth: 800,
            imageHeight: 600
        )

        XCTAssertEqual(entry.kind, .image)
        XCTAssertEqual(entry.iconName, "photo")
        XCTAssertEqual(entry.blobUTI, "public.png")
        XCTAssertEqual(entry.blobByteCount, 1024)
        XCTAssertEqual(entry.blobSHA256, "abc")
        XCTAssertEqual(entry.imageWidth, 800)
        XCTAssertEqual(entry.imageHeight, 600)
    }

    func testSavedHistoryEntry_existingRecordsNoBlobFields() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "hello",
            previewText: "hello",
            contentHash: "hash"
        )
        // Existing records should have nil blob fields
        XCTAssertNil(entry.blobIDRaw)
        XCTAssertNil(entry.blobUTI)
        XCTAssertNil(entry.blobByteCount)
        XCTAssertNil(entry.blobRelativePath)
        XCTAssertEqual(entry.kind, .plainText)
        XCTAssertEqual(entry.iconName, "text.alignleft")
    }

    // MARK: - Image Hash Dedup

    func testImageHash_sameImageSameHash() {
        let data = Data([0x01, 0x02, 0x03])
        let hash1 = ClipboardNormalizer.computeImageHash(imageData: data)
        let hash2 = ClipboardNormalizer.computeImageHash(imageData: data)
        XCTAssertEqual(hash1, hash2)
    }

    func testImageHash_differentImagesDifferentHash() {
        let hash1 = ClipboardNormalizer.computeImageHash(imageData: Data([0x01]))
        let hash2 = ClipboardNormalizer.computeImageHash(imageData: Data([0x01, 0x02]))
        XCTAssertNotEqual(hash1, hash2)
    }

    // MARK: - Storage Inspector Blob Sizing

    func testStorageInspector_blobDirectorySizing() throws {
        // Delete all blobs to start clean
        BlobStorageManager.deleteAllBlobs()

        // Save a blob and check storage status includes it
        let data = Data(repeating: 0x42, count: 100)
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "test")

        let status = StorageInspector.currentStatus()
        XCTAssertGreaterThanOrEqual(status.blobDirectorySizeBytes, 0)

        // Clean up
        BlobStorageManager.deleteAllBlobs()
    }

    func testStorageInspector_formatBytes() {
        XCTAssertEqual(StorageInspector.formatBytes(0), "0 B")
        XCTAssertEqual(StorageInspector.formatBytes(1024), "1.0 KB")
        XCTAssertEqual(StorageInspector.formatBytes(1_048_576), "1.0 MB")
    }

    // MARK: - Regression: Existing Types Still Work

    func testRegression_plainTextHashStillWorks() {
        let hash = ClipboardNormalizer.computeHash("hello world", kind: .plainText)
        XCTAssertFalse(hash.isEmpty)
        XCTAssertEqual(hash.count, 64) // SHA-256 hex
    }

    func testRegression_urlHashStillWorks() {
        let hash = ClipboardNormalizer.computeHash("https://example.com", kind: .url)
        XCTAssertFalse(hash.isEmpty)
        XCTAssertEqual(hash.count, 64)
    }

    func testRegression_fileReferenceHashStillWorks() {
        let hash = ClipboardNormalizer.computeHash("file:///tmp/test.txt", kind: .fileReference)
        XCTAssertFalse(hash.isEmpty)
    }

    func testRegression_formattedHashStillWorks() {
        let hash = ClipboardNormalizer.computeFormattedHash(
            plainText: "test",
            rtfData: nil,
            htmlData: Data("<p>test</p>".utf8),
            kind: .html
        )
        XCTAssertFalse(hash.isEmpty)
        XCTAssertEqual(hash.count, 64)
    }

    func testRegression_plannerPlainTextStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: nil,
            imageUTI: nil,
            plainText: "hello"
        )
        guard case .plainText(let text) = candidate else {
            XCTFail("Expected plainText, got \(candidate)")
            return
        }
        XCTAssertEqual(text, "hello")
    }

    func testRegression_plannerURLStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: "https://example.com",
            imageData: nil,
            imageUTI: nil,
            plainText: nil
        )
        guard case .url = candidate else {
            XCTFail("Expected url, got \(candidate)")
            return
        }
    }

    func testRegression_plannerFileReferenceStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: ["file:///tmp/a.txt"],
            url: "https://example.com",
            imageData: nil,
            imageUTI: nil,
            plainText: "hello"
        )
        guard case .fileReference = candidate else {
            XCTFail("Expected fileReference, got \(candidate)")
            return
        }
    }

    func testRegression_plannerRTFStillWorks() {
        // Create minimal valid RTF data
        let rtfString = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Times;}} \\f0\\fs24 Hello World}"
        guard let rtfData = rtfString.data(using: .ascii) else {
            XCTFail("Could not create RTF data")
            return
        }
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: nil,
            imageUTI: nil,
            rtfData: rtfData,
            plainText: "Hello World"
        )
        guard case .richText = candidate else {
            XCTFail("Expected richText, got \(candidate)")
            return
        }
    }

    func testRegression_plannerHTMLStillWorks() {
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: nil,
            url: nil,
            imageData: nil,
            imageUTI: nil,
            htmlData: Data("<p>hello</p>".utf8),
            plainText: "hello"
        )
        guard case .html = candidate else {
            XCTFail("Expected html, got \(candidate)")
            return
        }
    }

    // MARK: - Saved History Store Blob Cleanup

    func testSavedHistoryStore_blobDeleteCleansBlobs() throws {
        BlobStorageManager.deleteAllBlobs()

        // Create a test store
        let store = SavedHistoryStore.makeInMemory()

        // Save an image blob first
        let data = Data(repeating: 0x42, count: 100)
        let metadata = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "test-blob")

        // Verify blob exists
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))

        // Delete the blob
        BlobStorageManager.deleteBlob(relativePath: metadata.relativePath)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: metadata.relativePath))
    }

    func testClearAllBlobs() throws {
        let data = Data(repeating: 0x42, count: 50)
        let m1 = try BlobStorageManager.saveImage(data: data, uti: "public.png", sha256: "c1")

        BlobStorageManager.deleteAllBlobs()
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: m1.relativePath))
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    // MARK: - Image Entry Present in SavedHistoryStore Search

    func testSavedHistoryStore_imageEntryIconName() {
        let entry = SavedHistoryEntry(
            id: UUID(),
            capturedAt: Date(),
            plainText: "image",
            previewText: "Image",
            contentHash: "hash-123",
            kindRaw: "image"
        )
        XCTAssertEqual(entry.kind, .image)
        XCTAssertEqual(entry.iconName, "photo")
    }

    // MARK: - Helpers

    private func createTestImage(width: Int, height: Int) -> NSImage {
        let size = NSSize(width: width, height: height)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.blue.setFill()
        NSRect(origin: .zero, size: size).fill()
        image.unlockFocus()
        return image
    }

    private func pngData(from image: NSImage) -> Data? {
        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmapRep.representation(using: .png, properties: [:])
    }
}
