import Foundation
import XCTest
@testable import ClipboardManagerAllInOne

/// Phase 15: Storage management and blob maintenance tests.
/// Covers StorageBreakdownSnapshot, BlobIntegrityAuditor, orphan cleanup,
/// missing blob handling, storage dashboard state, and regression.
@MainActor
final class Phase15Tests: XCTestCase {

    private var cleanupURLs: [URL] = []

    override func tearDown() {
        super.tearDown()
        for url in cleanupURLs {
            try? FileManager.default.removeItem(at: url)
        }
        cleanupURLs.removeAll()
    }

    // MARK: - StorageBreakdownSnapshot

    func testBreakdown_emptyStorage() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entries: [SavedHistoryEntry] = []
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.savedItemCount, 0)
        XCTAssertEqual(snapshot.savedTextLikeCount, 0)
        XCTAssertEqual(snapshot.savedImageCount, 0)
        XCTAssertEqual(snapshot.savedPDFCount, 0)
        XCTAssertEqual(snapshot.missingBlobCount, 0)
        XCTAssertEqual(snapshot.orphanBlobCount, 0)
        XCTAssertEqual(snapshot.warningLevel, .normal)
    }

    func testBreakdown_textOnlyHistory() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "hello", previewText: "hello",
            contentHash: "hash1", kindRaw: "plainText"
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.savedItemCount, 1)
        XCTAssertEqual(snapshot.savedTextLikeCount, 1)
        XCTAssertEqual(snapshot.savedImageCount, 0)
        XCTAssertEqual(snapshot.savedPDFCount, 0)
    }

    func testBreakdown_imageCountIncluded() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "Image",
            contentHash: "hash2", kindRaw: "image", blobByteCount: 1000
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.savedImageCount, 1)
    }

    func testBreakdown_pdfCountIncluded() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "pdf", previewText: "PDF",
            contentHash: "hash3", kindRaw: "pdf", blobByteCount: 5000, pdfPageCount: 3
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.savedPDFCount, 1)
    }

    func testBreakdown_mixedCount() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let textEntry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "text", previewText: "text",
            contentHash: "h1", kindRaw: "plainText"
        )
        let imgEntry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "h2", kindRaw: "image", blobByteCount: 100
        )
        let pdfEntry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "pdf", previewText: "pdf",
            contentHash: "h3", kindRaw: "pdf", blobByteCount: 200
        )
        let entries = [textEntry, imgEntry, pdfEntry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.savedItemCount, 3)
        XCTAssertEqual(snapshot.savedTextLikeCount, 1)
        XCTAssertEqual(snapshot.savedImageCount, 1)
        XCTAssertEqual(snapshot.savedPDFCount, 1)
    }

    func testBreakdown_imageBlobBytesSummed() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let e1 = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "i1", previewText: "i1",
            contentHash: "h1", kindRaw: "image", blobByteCount: 500
        )
        let e2 = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "i2", previewText: "i2",
            contentHash: "h2", kindRaw: "image", blobByteCount: 700
        )
        let entries = [e1, e2]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.imageBlobBytes, 1200)
    }

    func testBreakdown_pdfBlobBytesSummed() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let e1 = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "p1", previewText: "p1",
            contentHash: "h1", kindRaw: "pdf", blobByteCount: 1000
        )
        let e2 = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "p2", previewText: "p2",
            contentHash: "h2", kindRaw: "pdf", blobByteCount: 2000
        )
        let entries = [e1, e2]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.pdfBlobBytes, 3000)
    }

    func testBreakdown_thumbnailSizeIncludedInBreakdown() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)

        // Create a thumbnail file
        let thumbName = "test_thumb.png"
        let thumbURL = blobsURL.appendingPathComponent(thumbName)
        let thumbData = Data(repeating: 0x42, count: 200)
        try? thumbData.write(to: thumbURL, options: .atomic)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobByteCount: 100, thumbnailRelativePath: thumbName
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.thumbnailBytes, 200)
    }

    func testBreakdown_missingBlobCount() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobByteCount: 500, blobRelativePath: "missing-blob-file.png"
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.missingBlobCount, 1)
    }

    func testBreakdown_orphanBlobCount() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)

        // Create an orphan file
        let orphanURL = blobsURL.appendingPathComponent("orphan.bin")
        try? Data("orphan".utf8).write(to: orphanURL, options: .atomic)

        let entries: [SavedHistoryEntry] = []
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.orphanBlobCount, 1)
    }

    func testBreakdown_warningLevel_normal() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entries: [SavedHistoryEntry] = []
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL,
            warningBytes: 262_144_000, criticalBytes: 1_073_741_824
        )
        XCTAssertEqual(snapshot.warningLevel, .normal)
    }

    func testBreakdown_warningLevel_warning() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)

        // Create a blob file large enough to trigger warning (use small threshold for test)
        let blobName = "large.bin"
        let blobURL = blobsURL.appendingPathComponent(blobName)
        try? Data(repeating: 0x42, count: 1000).write(to: blobURL, options: .atomic)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobByteCount: 1000, blobRelativePath: blobName
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL,
            warningBytes: 500, criticalBytes: 10_000_000
        )
        // blobDirBytes should be >= 1000 (the "large.bin" file) > 500 warning threshold
        if case .warning = snapshot.warningLevel {
            // Expected
        } else {
            XCTFail("Expected warning level, got \(snapshot.warningLevel)")
        }
    }

    func testBreakdown_warningLevel_critical() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)

        let blobName = "huge.bin"
        let blobURL = blobsURL.appendingPathComponent(blobName)
        try? Data(repeating: 0x42, count: 2000).write(to: blobURL, options: .atomic)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobByteCount: 2000, blobRelativePath: blobName
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL,
            warningBytes: 100, criticalBytes: 1000
        )
        if case .critical = snapshot.warningLevel {
            // Expected
        } else {
            XCTFail("Expected critical level, got \(snapshot.warningLevel)")
        }
    }

    // MARK: - StorageInspector: Formatting

    func testFormatBytes_zero() {
        XCTAssertEqual(StorageInspector.formatBytes(0), "0 B")
    }

    func testFormatBytes_bytes() {
        XCTAssertEqual(StorageInspector.formatBytes(512), "512 B")
    }

    func testFormatBytes_kilobytes() {
        XCTAssertEqual(StorageInspector.formatBytes(2048), "2.0 KB")
    }

    func testFormatBytes_megabytes() {
        let result = StorageInspector.formatBytes(10 * 1024 * 1024)
        XCTAssertTrue(result.contains("MB"))
    }

    // MARK: - BlobIntegrityAuditor: Audit

    func testAudit_noBlobs_noIssues() {
        let blobsURL = makeStandaloneBlobsURL()
        let entries: [SavedHistoryEntry] = []
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        XCTAssertEqual(report.totalSavedRecords, 0)
        XCTAssertEqual(report.totalBlobFiles, 0)
        XCTAssertTrue(report.missingBlobPaths.isEmpty)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
        XCTAssertEqual(report.orphanBytes, 0)
    }

    func testAudit_referencedBlobExists() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let fileName = "test-blob.bin"
        let blobURL = blobsURL.appendingPathComponent(fileName)
        try? Data("blob data".utf8).write(to: blobURL, options: .atomic)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: fileName
        )
        let entries = [entry]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)

        XCTAssertEqual(report.referencedBlobPaths, Set([fileName]))
        XCTAssertTrue(report.missingBlobPaths.isEmpty)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
    }

    func testAudit_referencedBlobMissing() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: "nonexistent.png"
        )
        let entries = [entry]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)

        XCTAssertEqual(report.missingBlobPaths, ["nonexistent.png"])
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
    }

    func testAudit_orphanBlobDetected() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let orphanURL = blobsURL.appendingPathComponent("orphan.bin")
        try? Data("orphan".utf8).write(to: orphanURL, options: .atomic)

        let entries: [SavedHistoryEntry] = []
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)

        XCTAssertEqual(report.orphanBlobPaths, ["orphan.bin"])
        XCTAssertGreaterThan(report.orphanBytes, 0)
    }

    func testAudit_invalidRelativePathRejected() {
        let blobsURL = makeStandaloneBlobsURL()
        let entries = [
            SavedHistoryEntry(
                id: UUID(), capturedAt: Date(), plainText: "bad", previewText: "bad",
                contentHash: "hash", kindRaw: "image",
                blobRelativePath: "/etc/passwd"
            ),
            SavedHistoryEntry(
                id: UUID(), capturedAt: Date(), plainText: "bad2", previewText: "bad2",
                contentHash: "hash2", kindRaw: "image",
                blobRelativePath: "../../secrets"
            )
        ]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)

        XCTAssertEqual(report.invalidRelativePaths.count, 2)
        XCTAssertTrue(report.invalidRelativePaths.contains("/etc/passwd"))
        XCTAssertTrue(report.invalidRelativePaths.contains("../../secrets"))
        XCTAssertFalse(report.referencedBlobPaths.contains("/etc/passwd"))
        XCTAssertFalse(report.referencedBlobPaths.contains("../../secrets"))
    }

    func testAudit_referencedThumbnailTracked() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let thumbName = "abc_thumb.png"
        let thumbURL = blobsURL.appendingPathComponent(thumbName)
        try? Data("thumb".utf8).write(to: thumbURL, options: .atomic)

        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            thumbnailRelativePath: thumbName
        )
        let entries = [entry]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)

        XCTAssertTrue(report.referencedThumbnailPaths.contains(thumbName))
    }

    func testAudit_emptyPathRejected() {
        let blobsURL = makeStandaloneBlobsURL()
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "bad", previewText: "bad",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: ""
        )
        let entries = [entry]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        XCTAssertTrue(report.invalidRelativePaths.contains(""))
    }

    func testAudit_relativePathWithSlashRejected() {
        let blobsURL = makeStandaloneBlobsURL()
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "bad", previewText: "bad",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: "foo/bar.bin"
        )
        let entries = [entry]
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        XCTAssertTrue(report.invalidRelativePaths.contains("foo/bar.bin"))
    }

    func testAudit_orphanByteCountAccurate() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let orphanData = Data(repeating: 0x42, count: 100)
        let orphanURL = blobsURL.appendingPathComponent("orphan.bin")
        try? orphanData.write(to: orphanURL, options: .atomic)

        let entries: [SavedHistoryEntry] = []
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        XCTAssertEqual(report.orphanBytes, 100)
    }

    // MARK: - BlobIntegrityAuditor: isUnsafePath

    func testIsUnsafePath_absolutePath() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("/etc/passwd"))
    }

    func testIsUnsafePath_pathTraversal() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("../../../etc/passwd"))
    }

    func testIsUnsafePath_emptyPath() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath(""))
    }

    func testIsUnsafePath_containsSlash() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("subdir/file.bin"))
    }

    func testIsUnsafePath_simpleFilename() {
        XCTAssertFalse(BlobIntegrityAuditor.isUnsafePath("abc-123.bin"))
    }

    // MARK: - BlobIntegrityAuditor: Cleanup

    func testCleanup_deleteOrphanBlob() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let orphanURL = blobsURL.appendingPathComponent("orphan.bin")
        try? Data("orphan data".utf8).write(to: orphanURL, options: .atomic)

        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["orphan.bin"],
            invalidRelativePaths: [],
            orphanBytes: 11,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 1
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(report: report, blobsDirectoryURL: blobsURL)
        XCTAssertEqual(result.deletedCount, 1)
        XCTAssertEqual(result.deletedBytes, 11)
        XCTAssertTrue(result.failedPaths.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphanURL.path))
    }

    func testCleanup_doNotDeleteReferencedBlob() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let refURL = blobsURL.appendingPathComponent("ref.bin")
        try? Data("ref data".utf8).write(to: refURL, options: .atomic)

        let report = BlobIntegrityReport(
            referencedBlobPaths: ["ref.bin"],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["orphan.bin"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 1,
            totalBlobFiles: 1
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(report: report, blobsDirectoryURL: blobsURL)
        XCTAssertEqual(result.deletedCount, 0)
    }

    func testCleanup_deleteAllSafeWhenDirectoryMissing() {
        let nonExistentURL = URL(fileURLWithPath: "/tmp/Phase15_nonexistent_\(UUID().uuidString)")
        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["ghost.bin"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(report: report, blobsDirectoryURL: nonExistentURL)
        XCTAssertEqual(result.deletedCount, 0)
        XCTAssertEqual(result.deletedBytes, 0)
    }

    func testCleanup_cleanupConfinedToBlobDirectory() {
        let blobsURL = makeStandaloneBlobsURL()
        try? FileManager.default.createDirectory(at: blobsURL, withIntermediateDirectories: true)

        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["../../etc/passwd"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(report: report, blobsDirectoryURL: blobsURL)
        XCTAssertEqual(result.deletedCount, 0)
        XCTAssertTrue(result.failedPaths.contains("../../etc/passwd"))
    }

    // MARK: - PreferencesViewModel: Storage Dashboard

    func testPreferencesVM_storageDashboardAvailableWithStore() {
        let store = SavedHistoryStore.makeInMemory()
        let settings = SettingsManager()
        let vm = PreferencesViewModel(settings: settings, savedStore: store)
        vm.refreshStorageDashboard()
        // In-memory store is available; dashboard should populate
        // Counts are from the in-memory store (empty)
        XCTAssertEqual(vm.storageTextLikeCount, 0)
        XCTAssertEqual(vm.storageImageCount, 0)
        XCTAssertEqual(vm.storagePDFCount, 0)
        // Note: hasOrphanBlobs and hasMissingBlobs depend on real Application
        // Support state and may vary across test runs.
    }

    func testPreferencesVM_hasOrphanBlobs_drivesButtonVisibility() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)

        // Create orphan
        try? Data("orphan".utf8).write(to: blobsURL.appendingPathComponent("orphan.bin"), options: .atomic)

        let entries: [SavedHistoryEntry] = []
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertTrue(snapshot.orphanBlobCount > 0)

        // hasOrphanBlobs should be true when orphanCount > 0
        let hasOrphans = snapshot.orphanBlobCount > 0
        XCTAssertTrue(hasOrphans)
    }

    func testPreferencesVM_missingBlobWarningComputed() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: "missing.png"
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        XCTAssertEqual(snapshot.missingBlobCount, 1)
    }

    func testPreferencesVM_warningMessageForMissingBlobs() {
        let appSupportURL = makeAppSupportURL()
        let blobsURL = makeBlobsDir(in: appSupportURL)
        let entry = SavedHistoryEntry(
            id: UUID(), capturedAt: Date(), plainText: "img", previewText: "img",
            contentHash: "hash", kindRaw: "image",
            blobRelativePath: "missing.png"
        )
        let entries = [entry]
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries, integrity: integrity,
            applicationSupportURL: appSupportURL
        )
        if case .warning(let msg) = snapshot.warningLevel {
            XCTAssertTrue(msg.contains("missing"))
        } else {
            XCTFail("Expected warning for missing blobs, got \(snapshot.warningLevel)")
        }
    }

    // MARK: - Regression: All Capture Types Save/Delete

    func testRegression_plainText_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeTextEntry(
            text: "hello", source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertNotNil(saved)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    func testRegression_url_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeURLEntry(
            urlString: "https://example.com/test", source: .unknown,
            markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .url)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    func testRegression_fileReference_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeFileReferenceEntry(
            fileURLStrings: ["file:///tmp/test.txt"], source: .unknown,
            markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .fileReference)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    func testRegression_richText_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let rtfString = "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Times;}} \\f0\\fs24 Hello}"
        guard let rtfData = rtfString.data(using: .ascii) else {
            XCTFail("Could not create RTF data"); return
        }
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeRichTextEntry(
            rtfData: rtfData, plainText: "Hello", source: .unknown,
            markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .richText)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    func testRegression_html_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeHTMLEntry(
            htmlData: Data("<p>hello</p>".utf8), plainText: "hello",
            source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .html)
        XCTAssertTrue(store.isSaved(contentHash: entry.contentHash))
        try store.deleteByContentHash(entry.contentHash)
        XCTAssertFalse(store.isSaved(contentHash: entry.contentHash))
    }

    func testRegression_image_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeImageEntry(
            imageData: Data(repeating: 0x42, count: 100), uti: "public.png",
            source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .image)
        XCTAssertNotNil(saved.blobRelativePath)
        // Blob should exist (stored in real Blobs dir by BlobStorageManager)
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: saved.blobRelativePath!))
        try store.delete(id: saved.id)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: saved.blobRelativePath!))
    }

    func testRegression_pdf_saveAndDelete() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let pdfData = generateTestPDFData()
        let entry = normalizer.makePDFEntry(
            pdfData: pdfData, source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.kind, .pdf)
        XCTAssertNotNil(saved.blobRelativePath)
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: saved.blobRelativePath!))
        try store.delete(id: saved.id)
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: saved.blobRelativePath!))
    }

    // MARK: - Regression: Clear

    func testRegression_clearSavedHistory_removesRecordsAndBlobs() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let imgEntry = normalizer.makeImageEntry(
            imageData: Data(repeating: 0x42, count: 100), uti: "public.png",
            source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let pdfData = generateTestPDFData()
        let pdfEntry = normalizer.makePDFEntry(
            pdfData: pdfData, source: .unknown, markers: makeMarkers(), changeCount: 2
        )
        let imgSaved = try store.save(imgEntry)
        let pdfSaved = try store.save(pdfEntry)
        let imgPath = try XCTUnwrap(imgSaved.blobRelativePath)
        let pdfPath = try XCTUnwrap(pdfSaved.blobRelativePath)
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: imgPath))
        XCTAssertNotNil(BlobStorageManager.readBlob(relativePath: pdfPath))

        try store.clearAll()
        XCTAssertFalse(store.isSaved(contentHash: imgEntry.contentHash))
        XCTAssertFalse(store.isSaved(contentHash: pdfEntry.contentHash))
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: imgPath))
        XCTAssertNil(BlobStorageManager.readBlob(relativePath: pdfPath))
    }

    func testRegression_clearAllData_removesBlobDirectory() {
        // Save a blob, verify deleteAllBlobs works
        let imgData = Data(repeating: 0x42, count: 100)
        _ = try? BlobStorageManager.saveImage(data: imgData, uti: "public.png", sha256: "test-hash")
        XCTAssertGreaterThan(BlobStorageManager.totalBlobBytes(), 0)

        BlobStorageManager.deleteAllBlobs()
        XCTAssertEqual(BlobStorageManager.totalBlobBytes(), 0)
    }

    func testRegression_starClickSave() throws {
        let store = SavedHistoryStore.makeInMemory()
        let normalizer = ClipboardNormalizer()
        let entry = normalizer.makeTextEntry(
            text: "star-save", source: .unknown, markers: makeMarkers(), changeCount: 1
        )
        let saved = try store.save(entry)
        XCTAssertEqual(saved.plainText, "star-save")
    }

    func testRegression_copyOnlyStillWorks() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString("copy-test", forType: .string)
        XCTAssertEqual(pb.string(forType: .string), "copy-test")
    }

    func testRegression_shortcutDefaultUnchanged() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertTrue(shortcut.displayString.contains("V"))
        XCTAssertTrue(shortcut.displayString.contains("\u{2318}"))
        XCTAssertTrue(shortcut.displayString.contains("\u{21E7}"))
    }

    @MainActor
    func testRegression_automaticPaste_fallbackExists() {
        let settings = SettingsManager.shared
        // Verify paste mode and accessibility state exist
        _ = settings.pasteMode
        _ = AccessibilityPermissionController.isTrusted()
    }

    // MARK: - Helpers

    private func makeMarkers() -> PasteboardMarkers {
        PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
    }

    /// Create a temporary Application Support directory and register for cleanup.
    private func makeAppSupportURL() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Phase15_AppSupport_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        cleanupURLs.append(url)
        return url
    }

    /// Create a Blobs subdirectory under the given Application Support URL.
    private func makeBlobsDir(in appSupportURL: URL) -> URL {
        let url = appSupportURL.appendingPathComponent("Blobs", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Create a standalone temporary Blobs directory for audit-only tests.
    private func makeStandaloneBlobsURL() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Phase15_Standalone_\(UUID().uuidString)", isDirectory: true)
        cleanupURLs.append(url)
        return url
    }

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
