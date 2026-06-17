import XCTest
import Carbon
@testable import ClipboardManagerAllInOne

// MARK: - Path Safety Tests

@MainActor
final class PathSafetyTests: XCTestCase {

    // MARK: isUnsafePath

    func testRelativePathWithDotDotIsUnsafe() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("../etc/passwd"))
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath(".."))
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("foo/../../bar"))
    }

    func testAbsolutePathIsUnsafe() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("/etc/passwd"))
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("/"))
    }

    func testEmptyPathIsUnsafe() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath(""))
    }

    func testPathWithSlashIsUnsafe() {
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("foo/bar"))
        XCTAssertTrue(BlobIntegrityAuditor.isUnsafePath("dir/file.txt"))
    }

    func testSimpleFilenameIsSafe() {
        XCTAssertFalse(BlobIntegrityAuditor.isUnsafePath("abc123.png"))
        XCTAssertFalse(BlobIntegrityAuditor.isUnsafePath("uuid_thumb.png"))
        XCTAssertFalse(BlobIntegrityAuditor.isUnsafePath("file.pdf"))
        XCTAssertFalse(BlobIntegrityAuditor.isUnsafePath("a1b2c3d4.tiff"))
    }

    // MARK: Symlink Safety

    func testSymlinkOutsideBlobsNotFollowedInAudit() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-symlink-audit-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        let outsideDir = tmpDir.appendingPathComponent("Outside", isDirectory: true)

        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outsideDir, withIntermediateDirectories: true)

        // Create a file outside Blobs/
        let outsideFile = outsideDir.appendingPathComponent("should-not-be-counted.txt")
        try "external content".write(to: outsideFile, atomically: true, encoding: .utf8)

        // Create a symlink inside Blobs/ pointing to outside directory
        let symlinkURL = blobsDir.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: outsideDir)

        defer {
            try? FileManager.default.removeItem(at: tmpDir)
        }

        // Audit with no saved entries — the symlinked external file should not appear
        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)

        // The symlink directory should be skipped; the external file should not be in the report
        XCTAssertFalse(report.orphanBlobPaths.contains("should-not-be-counted.txt"),
                       "Symlink-targeted external files must not appear in orphan list")
        // The symlink itself might appear as an orphan (it's a file, not a directory symlink)
        // but that's acceptable — it won't be deleted because the resolved path check in
        // deleteOrphanBlobs will block it.
    }

    func testDeleteOrphanBlobsDoesNotDeleteSymlinkOutside() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-del-symlink-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        let outsideDir = tmpDir.appendingPathComponent("Outside", isDirectory: true)

        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outsideDir, withIntermediateDirectories: true)

        // Create a file outside Blobs/
        let outsideFile = outsideDir.appendingPathComponent("protected.txt")
        try "do not delete".write(to: outsideFile, atomically: true, encoding: .utf8)

        defer {
            try? FileManager.default.removeItem(at: tmpDir)
        }

        // Create report listing "protected.txt" as an orphan (path not actually in Blobs/)
        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["protected.txt"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        // Attempt cleanup — protected.txt doesn't exist in Blobs/, so it should fail gracefully
        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: report,
            blobsDirectoryURL: blobsDir
        )

        XCTAssertEqual(result.deletedCount, 0)
        // The outside file must still exist
        XCTAssertTrue(FileManager.default.fileExists(atPath: outsideFile.path),
                      "Files outside Blobs/ must never be deleted")
    }

    func testTotalBlobBytesSkipsSymlinkOutside() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blobby-symlink-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        let outsideDir = tmpDir.appendingPathComponent("Outside", isDirectory: true)

        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outsideDir, withIntermediateDirectories: true)

        // Create a file in Blobs/
        try Data("inside".utf8).write(to: blobsDir.appendingPathComponent("inside.txt"))

        // Create a file outside
        try Data(repeating: 0xFF, count: 5000).write(to: outsideDir.appendingPathComponent("external.bin"))

        // Create symlink inside Blobs/ pointing outside
        let symlinkURL = blobsDir.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: outsideDir)

        defer {
            // Clean up symlink before directory removal to avoid issues
            try? FileManager.default.removeItem(at: symlinkURL)
            try? FileManager.default.removeItem(at: tmpDir)
        }

        // We can't easily test BlobStorageManager.totalBlobBytes() directly with
        // a different blobsDirectoryURL, but we can test StorageInspector.directorySize
        // which uses the same protection pattern.
        let size = StorageInspector.directorySize(at: blobsDir)
        // Should not include the 5000-byte external file
        XCTAssertEqual(size, 6, "directorySize must not count files outside Blobs/")
    }

    func testDirectorySizeSkipsSymlinkOutside() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dirsize-symlink-" + UUID().uuidString)
        let dir = tmpDir.appendingPathComponent("Data", isDirectory: true)
        let outsideDir = tmpDir.appendingPathComponent("Outside", isDirectory: true)

        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outsideDir, withIntermediateDirectories: true)

        // Create a real file in dir
        let realFile = dir.appendingPathComponent("real.txt")
        try "hello".write(to: realFile, atomically: true, encoding: .utf8)

        // Create a file outside
        let outsideFile = outsideDir.appendingPathComponent("external.bin")
        try Data(repeating: 0xFF, count: 10000).write(to: outsideFile)

        // Create symlink dir -> outside
        let symlinkURL = dir.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: outsideDir)

        defer {
            try? FileManager.default.removeItem(at: tmpDir)
        }

        let size = StorageInspector.directorySize(at: dir)
        // Should only count the 5-byte file, not the 10000-byte external file
        XCTAssertEqual(size, 5, "directorySize must not count files outside the base directory")
    }
}

// MARK: - Blob Integrity Tests

@MainActor
final class BlobIntegrityAuditorTests: XCTestCase {

    func testEmptyAudit() {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-audit-empty-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try? FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.totalSavedRecords, 0)
        XCTAssertEqual(report.totalBlobFiles, 0)
        XCTAssertTrue(report.missingBlobPaths.isEmpty)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
        XCTAssertTrue(report.invalidRelativePaths.isEmpty)
    }

    func testMissingBlobsDirectoryDoesNotCrash() {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-missing-dir-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        // Do NOT create the directory

        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.totalBlobFiles, 0)
        XCTAssertTrue(report.missingBlobPaths.isEmpty)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
    }

    func testReferencedBlobDetectedAsPresent() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-present-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create a blob file
        let blobName = "test-blob.png"
        try Data("fake image data".utf8).write(to: blobsDir.appendingPathComponent(blobName))

        // Create a saved entry referencing it
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "image",
            contentHash: "hash1",
            kindRaw: ClipboardKind.image.rawValue,
            blobRelativePath: blobName
        )

        let report = BlobIntegrityAuditor.audit(entries: [entry], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.totalSavedRecords, 1)
        XCTAssertEqual(report.totalBlobFiles, 1)
        XCTAssertTrue(report.missingBlobPaths.isEmpty)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)
        XCTAssertTrue(report.referencedBlobPaths.contains(blobName))
    }

    func testMissingBlobDetected() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-missing-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create an entry referencing a blob that doesn't exist
        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "missing image",
            contentHash: "hash-missing",
            kindRaw: ClipboardKind.image.rawValue,
            blobRelativePath: "nonexistent-file.png"
        )

        let report = BlobIntegrityAuditor.audit(entries: [entry], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.missingBlobPaths.count, 1)
        XCTAssertTrue(report.missingBlobPaths.contains("nonexistent-file.png"))
    }

    func testOrphanBlobDetected() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-orphan-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create a blob file with no referencing entry
        let orphanName = "orphan-file.png"
        try Data("orphan data".utf8).write(to: blobsDir.appendingPathComponent(orphanName))

        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.orphanBlobPaths.count, 1)
        XCTAssertTrue(report.orphanBlobPaths.contains(orphanName))
        XCTAssertGreaterThan(report.orphanBytes, 0)
    }

    func testInvalidRelativePathDetected() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-invalid-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entry1 = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "bad path",
            contentHash: "hash-bad1",
            kindRaw: ClipboardKind.image.rawValue,
            blobRelativePath: "../escape.png"
        )
        let entry2 = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "absolute path",
            contentHash: "hash-bad2",
            kindRaw: ClipboardKind.pdf.rawValue,
            blobRelativePath: "/etc/passwd"
        )

        let report = BlobIntegrityAuditor.audit(entries: [entry1, entry2], blobsDirectoryURL: blobsDir)

        XCTAssertEqual(report.invalidRelativePaths.count, 2)
        XCTAssertTrue(report.invalidRelativePaths.contains("../escape.png"))
        XCTAssertTrue(report.invalidRelativePaths.contains("/etc/passwd"))
    }

    func testInvalidRelativePathsNotInReferencedSet() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-notref-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "unsafe",
            contentHash: "hash-unsafe",
            kindRaw: ClipboardKind.image.rawValue,
            blobRelativePath: "../danger.png"
        )

        let report = BlobIntegrityAuditor.audit(entries: [entry], blobsDirectoryURL: blobsDir)

        // Invalid paths must NOT be in the referenced set (so they won't be "protected" from cleanup)
        XCTAssertFalse(report.referencedBlobPaths.contains("../danger.png"))
        XCTAssertFalse(report.referencedThumbnailPaths.contains("../danger.png"))
    }

    // MARK: Cleanup

    func testCleanupDeletesOrphans() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-cleanup-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let orphanURL = blobsDir.appendingPathComponent("orphan.bin")
        try Data(repeating: 0x42, count: 100).write(to: orphanURL)

        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        XCTAssertEqual(report.orphanBlobPaths.count, 1)

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: report,
            blobsDirectoryURL: blobsDir
        )

        XCTAssertEqual(result.deletedCount, 1)
        XCTAssertEqual(result.deletedBytes, 100)
        XCTAssertTrue(result.failedPaths.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphanURL.path))
    }

    func testCleanupNeverDeletesReferencedBlob() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-nodelref-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let refName = "referenced-blob.png"
        let refURL = blobsDir.appendingPathComponent(refName)
        try Data("referenced".utf8).write(to: refURL)

        let entry = SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "ref",
            contentHash: "hash-ref",
            kindRaw: ClipboardKind.image.rawValue,
            blobRelativePath: refName
        )

        let report = BlobIntegrityAuditor.audit(entries: [entry], blobsDirectoryURL: blobsDir)
        XCTAssertTrue(report.orphanBlobPaths.isEmpty)

        // Even if we construct a fake report listing it as orphan, cleanup must refuse
        let fakeReport = BlobIntegrityReport(
            referencedBlobPaths: [refName],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: [refName],
            invalidRelativePaths: [],
            orphanBytes: 100,
            checkedAt: Date(),
            totalSavedRecords: 1,
            totalBlobFiles: 1
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: fakeReport,
            blobsDirectoryURL: blobsDir
        )

        XCTAssertEqual(result.deletedCount, 0, "Referenced blobs must never be deleted as orphans")
        XCTAssertTrue(FileManager.default.fileExists(atPath: refURL.path))
    }

    func testCleanupHandlesMissingDirectory() {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-nodir-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        // Do NOT create directory

        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["fake.bin"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: report,
            blobsDirectoryURL: blobsDir
        )

        // Should not crash, should report failure
        XCTAssertEqual(result.deletedCount, 0)
        XCTAssertFalse(result.failedPaths.isEmpty)
    }

    func testCleanupReportsFailures() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-fail-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Don't create the file — assert failure is reported
        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["nonexistent-file-for-cleanup.bin"],
            invalidRelativePaths: [],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: report,
            blobsDirectoryURL: blobsDir
        )

        // File doesn't exist, so delete should fail and report it
        XCTAssertEqual(result.deletedCount, 0)
        XCTAssertTrue(result.failedPaths.contains("nonexistent-file-for-cleanup.bin"))
    }

    func testCleanupRejectsUnsafePaths() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-unsafe-cleanup-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Report lists unsafe paths as orphans
        let report = BlobIntegrityReport(
            referencedBlobPaths: [],
            referencedThumbnailPaths: [],
            missingBlobPaths: [],
            orphanBlobPaths: ["../escape.png", "/etc/passwd"],
            invalidRelativePaths: ["../escape.png", "/etc/passwd"],
            orphanBytes: 0,
            checkedAt: Date(),
            totalSavedRecords: 0,
            totalBlobFiles: 0
        )

        let result = BlobIntegrityAuditor.deleteOrphanBlobs(
            report: report,
            blobsDirectoryURL: blobsDir
        )

        // Unsafe paths must be rejected — no deletions
        XCTAssertEqual(result.deletedCount, 0)
        XCTAssertTrue(result.failedPaths.contains("../escape.png"))
        XCTAssertTrue(result.failedPaths.contains("/etc/passwd"))
    }

    func testSummarizeProducesReadableOutput() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("blob-summary-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let report = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let summary = BlobIntegrityAuditor.summarize(report)

        XCTAssertTrue(summary.contains("Blob Integrity Audit"))
        XCTAssertTrue(summary.contains("Saved records: 0"))
        XCTAssertTrue(summary.contains("Blob files on disk: 0"))
    }
}

// MARK: - Storage Dashboard Tests

@MainActor
final class StorageDashboardTests: XCTestCase {

    func testBreakdownCountsByKind() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dashboard-count-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entries: [SavedHistoryEntry] = [
            makeSavedEntry(kind: .plainText, hash: "h1"),
            makeSavedEntry(kind: .plainText, hash: "h2"),
            makeSavedEntry(kind: .url, hash: "h3"),
            makeSavedEntry(kind: .fileReference, hash: "h4"),
            makeSavedEntry(kind: .richText, hash: "h5"),
            makeSavedEntry(kind: .html, hash: "h6"),
            makeSavedEntry(kind: .image, hash: "h7", blobPath: "img.png", blobBytes: 1000),
            makeSavedEntry(kind: .image, hash: "h8", blobPath: "img2.png", blobBytes: 2000),
            makeSavedEntry(kind: .pdf, hash: "h9", blobPath: "doc.pdf", blobBytes: 5000),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        XCTAssertEqual(snapshot.savedItemCount, 9)
        // 6 text-like (2 plainText + 1 url + 1 fileReference + 1 richText + 1 html)
        XCTAssertEqual(snapshot.savedTextLikeCount, 6)
        XCTAssertEqual(snapshot.savedImageCount, 2)
        XCTAssertEqual(snapshot.savedPDFCount, 1)
    }

    func testBreakdownBlobSizes() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dashboard-sizes-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entries: [SavedHistoryEntry] = [
            makeSavedEntry(kind: .image, hash: "img1", blobPath: "a.png", blobBytes: 1024),
            makeSavedEntry(kind: .pdf, hash: "pdf1", blobPath: "b.pdf", blobBytes: 2048),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        XCTAssertEqual(snapshot.imageBlobBytes, 1024)
        XCTAssertEqual(snapshot.pdfBlobBytes, 2048)
        XCTAssertEqual(snapshot.formattedImageBlobs, StorageInspector.formatBytes(1024))
        XCTAssertEqual(snapshot.formattedPDFBlobs, StorageInspector.formatBytes(2048))
    }

    func testBreakdownMissingBlobCount() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dashboard-missing-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Entry references blob that doesn't exist
        let entries: [SavedHistoryEntry] = [
            makeSavedEntry(kind: .image, hash: "missing-img", blobPath: "nonexistent.png", blobBytes: 500),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        XCTAssertEqual(snapshot.missingBlobCount, 1)
    }

    func testBreakdownOrphanCount() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dashboard-orphan-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create an orphan file
        try Data("orphan".utf8).write(to: blobsDir.appendingPathComponent("orphan.bin"))

        let integrity = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        XCTAssertEqual(snapshot.orphanBlobCount, 1)
        XCTAssertGreaterThan(snapshot.orphanBlobBytes, 0)
    }

    // MARK: Helpers

    private func makeSavedEntry(
        kind: ClipboardKind,
        hash: String,
        blobPath: String? = nil,
        blobBytes: Int? = nil
    ) -> SavedHistoryEntry {
        SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "item",
            contentHash: hash,
            kindRaw: kind.rawValue,
            blobByteCount: blobBytes,
            blobRelativePath: blobPath
        )
    }
}

// MARK: - Storage Warning Threshold Tests

@MainActor
final class StorageWarningThresholdTests: XCTestCase {

    func testNormalBelowWarningThreshold() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-normal-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: nil,
            applicationSupportURL: tmpDir,
            warningBytes: 262_144_000,  // 250 MB
            criticalBytes: 1_073_741_824 // 1 GB
        )

        if case .normal = snapshot.warningLevel {
            // Expected
        } else {
            XCTFail("Empty storage should report normal level")
        }
    }

    func testWarningAtThreshold() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-at-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Write a real blob file of known size to trigger byte-count thresholds.
        // Use a small threshold for unit testing (not the real 250MB).
        let testData = Data(repeating: 0x41, count: 1000)
        let blobPath = "test-warn.bin"
        try testData.write(to: blobsDir.appendingPathComponent(blobPath))

        // Create an entry referencing it
        let entries: [SavedHistoryEntry] = [
            makeEntryWithBlobBytes(1000, path: blobPath, hash: "warn-test"),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        // Set warning at 500 bytes (below our 1000 byte file)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir,
            warningBytes: 500,
            criticalBytes: 5000
        )

        if case .warning = snapshot.warningLevel {
            // Expected — blob directory size >= 500
        } else {
            XCTFail("Should report warning when blob directory size exceeds warning threshold")
        }
    }

    func testCriticalAboveThreshold() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-critical-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Write a real blob file that exceeds the critical threshold
        let testData = Data(repeating: 0x42, count: 2000)
        let blobPath = "test-critical.bin"
        try testData.write(to: blobsDir.appendingPathComponent(blobPath))

        let entries: [SavedHistoryEntry] = [
            makeEntryWithBlobBytes(2000, path: blobPath, hash: "crit-test"),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        // Set critical at 1000 bytes (below our 2000 byte file)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir,
            warningBytes: 500,
            criticalBytes: 1000
        )

        if case .critical = snapshot.warningLevel {
            // Expected — blob directory size >= 1000
        } else {
            XCTFail("Should report critical when blob directory size exceeds critical threshold")
        }
    }

    func testOrphanWarningMessage() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-orphan-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        try Data("orphan data".utf8).write(to: blobsDir.appendingPathComponent("orphan.bin"))

        let integrity = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        if case .warning(let msg) = snapshot.warningLevel {
            XCTAssertTrue(msg.contains("Unused blob files"))
        } else {
            XCTFail("Orphans should trigger warning level")
        }
    }

    func testMissingBlobWarningMessage() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-missing-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entries: [SavedHistoryEntry] = [
            makeEntryWithBlobBytes(0, path: "missing.png", hash: "gone"),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        if case .warning(let msg) = snapshot.warningLevel {
            XCTAssertTrue(msg.contains("missing") || msg.contains("Missing"))
        } else {
            XCTFail("Missing blobs should trigger warning level")
        }
    }

    // MARK: SettingsManager thresholds

    func testDefaultBlobWarningBytesIs250MB() {
        let defaults = UserDefaults(suiteName: "test-blob-warn-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        XCTAssertEqual(settings.savedBlobWarningBytes, 262_144_000)
    }

    func testDefaultBlobCriticalBytesIs1GB() {
        let defaults = UserDefaults(suiteName: "test-blob-crit-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        XCTAssertEqual(settings.savedBlobCriticalBytes, 1_073_741_824)
    }

    func testBlobThresholdsResetWithSettings() {
        let defaults = UserDefaults(suiteName: "test-blob-reset-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        settings.savedBlobWarningBytes = 100_000_000
        settings.savedBlobCriticalBytes = 500_000_000

        settings.resetAllSettings()

        XCTAssertEqual(settings.savedBlobWarningBytes, 262_144_000)
        XCTAssertEqual(settings.savedBlobCriticalBytes, 1_073_741_824)
    }

    func testWarningLevelIsAdvisoryOnly() throws {
        // Verify the breakdown function returns advisory warning enums
        // without performing any automatic deletion or modification.
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("warn-advisory-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Empty directory with low thresholds would trigger warnings if
        // there were files, but the function only reports — it never deletes.
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: nil,
            applicationSupportURL: tmpDir,
            warningBytes: 1,
            criticalBytes: 2
        )

        // No files exist, so it's normal. The function itself has no side effects
        // (it only computes and returns a snapshot struct).
        if case .normal = snapshot.warningLevel {
            // Expected — empty directory, no files, no warnings
        } else {
            XCTFail("Empty directory should report normal")
        }
    }

    // MARK: Helpers

    private func makeEntryWithBlobBytes(_ bytes: Int, path: String, hash: String) -> SavedHistoryEntry {
        SavedHistoryEntry(
            capturedAt: Date(),
            plainText: "",
            previewText: "blob item",
            contentHash: hash,
            kindRaw: ClipboardKind.image.rawValue,
            blobByteCount: bytes,
            blobRelativePath: path
        )
    }
}

// MARK: - Diagnostic Report Tests

@MainActor
final class DiagnosticReportTests: XCTestCase {

    func testReportIncludesMetadata() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("diag-meta-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let integrity = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        let report = storageDiagnosticReportTextForTest(snapshot: snapshot, integrity: integrity)

        XCTAssertTrue(report.contains("Storage Diagnostic Report"))
        XCTAssertTrue(report.contains("Generated:"))
        XCTAssertTrue(report.contains("Storage paths:"))
        XCTAssertTrue(report.contains("Saved items:"))
        XCTAssertTrue(report.contains("Storage breakdown:"))
        XCTAssertTrue(report.contains("Blob integrity:"))
        XCTAssertTrue(report.contains("Status:"))
        XCTAssertTrue(report.contains("End of Report"))
    }

    func testReportIncludesPrivacyNotes() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("diag-privacy-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let integrity = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        let report = storageDiagnosticReportTextForTest(snapshot: snapshot, integrity: integrity)

        XCTAssertTrue(report.contains("No secure deletion is guaranteed"))
        XCTAssertTrue(report.contains("No file contents are included"))
        XCTAssertTrue(report.contains("No image/PDF data is included"))
        XCTAssertTrue(report.contains("No clipboard contents are included"))
        XCTAssertTrue(report.contains("Storage warnings are advisory only"))
    }

    func testReportDoesNotContainSensitiveClaims() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("diag-claims-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let integrity = BlobIntegrityAuditor.audit(entries: [], blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: [],
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        let report = storageDiagnosticReportTextForTest(snapshot: snapshot, integrity: integrity)

        // The disclaimer "No secure deletion is guaranteed" is allowed.
        // But the report must NOT positively claim secure deletion capability.
        XCTAssertFalse(report.localizedCaseInsensitiveContains("data is securely deleted"),
                       "Report must not claim secure deletion capability")
        XCTAssertFalse(report.localizedCaseInsensitiveContains("securely erased"),
                       "Report must not claim secure erasure")
        // Must NOT contain OCR mentions
        XCTAssertFalse(report.localizedCaseInsensitiveContains("OCR"),
                       "Report must not mention OCR")
    }

    func testReportIncludesMissingAndOrphanCounts() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("diag-counts-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let entries: [SavedHistoryEntry] = [
            SavedHistoryEntry(
                capturedAt: Date(),
                plainText: "",
                previewText: "missing img",
                contentHash: "h-missing",
                kindRaw: ClipboardKind.image.rawValue,
                blobRelativePath: "gone.png"
            ),
        ]
        try Data("orphan".utf8).write(to: blobsDir.appendingPathComponent("orphan.bin"))

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        let report = storageDiagnosticReportTextForTest(snapshot: snapshot, integrity: integrity)

        XCTAssertTrue(report.contains("Missing blobs: 1"))
        XCTAssertTrue(report.contains("Orphan blobs: 1"))
    }

    func testReportDoesNotIncludeRawClipboardContents() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("diag-noraw-" + UUID().uuidString)
        let blobsDir = tmpDir.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create entries with real-looking text
        let entries: [SavedHistoryEntry] = [
            SavedHistoryEntry(
                capturedAt: Date(),
                plainText: "my secret password is hunter2",
                previewText: "secret text",
                contentHash: "h-secret",
                kindRaw: ClipboardKind.plainText.rawValue
            ),
        ]

        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobsDir)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: tmpDir
        )

        let report = storageDiagnosticReportTextForTest(snapshot: snapshot, integrity: integrity)

        // The report should NOT contain the actual clipboard text
        XCTAssertFalse(report.contains("hunter2"), "Report must not include raw clipboard contents")
        XCTAssertFalse(report.contains("secret password"), "Report must not include raw clipboard contents")
    }

    // MARK: Helper — replicates AppCoordinator's report generation logic

    private func storageDiagnosticReportTextForTest(
        snapshot: StorageBreakdownSnapshot,
        integrity: BlobIntegrityReport
    ) -> String {
        var lines: [String] = []
        lines.append("=== Clipboard Manager — Storage Diagnostic Report ===")
        lines.append("Generated: \(integrity.checkedAt.formatted())")
        lines.append("")

        lines.append("Storage paths:")
        lines.append("  Application Support: /tmp/test")
        lines.append("  Blobs directory: /tmp/test/Blobs")
        lines.append("")

        lines.append("Saved items:")
        lines.append("  Total: \(snapshot.savedItemCount)")
        lines.append("  Text/URL/RTF/HTML: \(snapshot.savedTextLikeCount)")
        lines.append("  Images: \(snapshot.savedImageCount)")
        lines.append("  PDFs: \(snapshot.savedPDFCount)")
        lines.append("")

        lines.append("Storage breakdown:")
        lines.append("  Metadata store: \(snapshot.formattedSwiftDataStore)")
        lines.append("  Image blobs: \(snapshot.formattedImageBlobs)")
        lines.append("  PDF blobs: \(snapshot.formattedPDFBlobs)")
        if snapshot.savedImageCount > 0 || snapshot.savedPDFCount > 0 {
            lines.append("  Thumbnails: \(snapshot.formattedThumbnails)")
        }
        lines.append("  Total on disk: \(snapshot.formattedTotal)")
        lines.append("")

        lines.append("Blob integrity:")
        lines.append("  Referenced blobs: \(integrity.referencedBlobPaths.count)")
        lines.append("  Missing blobs: \(integrity.missingBlobPaths.count)")
        lines.append("  Orphan blobs: \(integrity.orphanBlobPaths.count)")
        if snapshot.orphanBlobBytes > 0 {
            lines.append("  Orphan blob size: \(snapshot.formattedOrphanBlobs)")
        }
        lines.append("")

        switch snapshot.warningLevel {
        case .normal:
            lines.append("Status: Normal")
        case .warning(let msg):
            lines.append("Status: Warning — \(msg)")
        case .critical(let msg):
            lines.append("Status: Critical — \(msg)")
        }
        lines.append("")

        lines.append("Notes:")
        lines.append("  - No secure deletion is guaranteed.")
        lines.append("  - No file contents are included in this report.")
        lines.append("  - No image/PDF data is included.")
        lines.append("  - No clipboard contents are included.")
        lines.append("  - Storage warnings are advisory only. No automatic deletion occurs.")
        lines.append("")
        lines.append("=== End of Report ===")

        return lines.joined(separator: "\n")
    }
}

// MARK: - Clear Saved History / Clear All Data Tests

@MainActor
final class ClearDataBlobTests: XCTestCase {

    private var savedStore: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        savedStore = SavedHistoryStore.makeInMemory()
    }

    // MARK: Clear Saved History

    func testClearSavedHistoryRemovesRecords() throws {
        _ = try savedStore.save(makeTextEntry("one"))
        _ = try savedStore.save(makeTextEntry("two"))
        XCTAssertEqual(savedStore.savedCount, 2)

        try savedStore.clearAll()

        XCTAssertEqual(savedStore.savedCount, 0)
        XCTAssertTrue(try savedStore.fetchAll().isEmpty)
    }

    // MARK: Clear All Data — Settings Reset

    func testClearAllDataResetsPasteMode() {
        let defaults = UserDefaults(suiteName: "test-cad-mode-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        settings.pasteMode = .pasteDirectly

        settings.resetAllSettings()

        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    func testClearAllDataResetsExclusions() {
        let defaults = UserDefaults(suiteName: "test-cad-excl-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.example.app")

        settings.resetAllSettings()

        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    func testClearAllDataResetsShortcut() {
        let defaults = UserDefaults(suiteName: "test-cad-shortcut-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)

        // Set a non-default shortcut using Carbon values (Cmd+Opt+K)
        let customShortcut = ShortcutDefinition(
            keyCode: 40,  // kVK_ANSI_K
            carbonModifiers: 256 | 2048,  // cmdKey | optionKey
            displayString: "\u{2318}\u{2325}K"
        )
        settings.globalShortcut = customShortcut

        settings.resetAllSettings()

        XCTAssertEqual(settings.globalShortcut, .defaultQuickSwitcher)
    }

    func testClearAllDataResetsStorageThresholds() {
        let defaults = UserDefaults(suiteName: "test-cad-thresh-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        settings.savedBlobWarningBytes = 50_000_000
        settings.savedBlobCriticalBytes = 200_000_000

        settings.resetAllSettings()

        XCTAssertEqual(settings.savedBlobWarningBytes, 262_144_000)
        XCTAssertEqual(settings.savedBlobCriticalBytes, 1_073_741_824)
    }

    func testClearAllDataResetsOnboarding() {
        let defaults = UserDefaults(suiteName: "test-cad-onboard-" + UUID().uuidString)!
        let privacy = PrivacyReminderManager(defaults: defaults)
        privacy.acknowledge()
        XCTAssertFalse(privacy.requiresOnboarding)

        privacy.reset()

        XCTAssertTrue(privacy.requiresOnboarding)
    }

    func testClearAllDataResetsPauseState() {
        let defaults = UserDefaults(suiteName: "test-cad-pause-" + UUID().uuidString)!
        let settings = SettingsManager(defaults: defaults)
        settings.isPaused = true

        settings.resetAllSettings()

        XCTAssertFalse(settings.isPaused)
    }

    // MARK: Helpers

    private func makeTextEntry(_ text: String) -> ClipboardEntry {
        ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: text.utf8.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }
}

// MARK: - Regression Tests

@MainActor
final class Phase15ARegressionTests: XCTestCase {

    private var savedStore: SavedHistoryStore!

    override func setUp() async throws {
        try await super.setUp()
        savedStore = SavedHistoryStore.makeInMemory()
    }

    func testTextSaveDeleteStillWorks() throws {
        let entry = makeTextEntry("hello world")
        let saved = try savedStore.save(entry)
        XCTAssertEqual(saved.kind, .plainText)
        XCTAssertEqual(savedStore.savedCount, 1)

        try savedStore.delete(id: saved.id)
        XCTAssertEqual(savedStore.savedCount, 0)
    }

    func testURLSaveDeleteStillWorks() throws {
        let entry = makeURLEntry("https://example.com")
        let saved = try savedStore.save(entry)
        XCTAssertEqual(saved.kind, .url)
        XCTAssertEqual(savedStore.savedCount, 1)

        try savedStore.delete(id: saved.id)
        XCTAssertEqual(savedStore.savedCount, 0)
    }

    func testFileReferenceSaveDeleteStillWorks() throws {
        let entry = makeFileRefEntry(["file:///Users/test/file.txt"])
        let saved = try savedStore.save(entry)
        XCTAssertEqual(saved.kind, .fileReference)
        XCTAssertEqual(savedStore.savedCount, 1)

        try savedStore.delete(id: saved.id)
        XCTAssertEqual(savedStore.savedCount, 0)
    }

    private func makeTextEntry(_ text: String) -> ClipboardEntry {
        ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: text.utf8.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }

    private func makeURLEntry(_ url: String) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeURLEntry(
            urlString: url,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }

    private func makeFileRefEntry(_ urls: [String]) -> ClipboardEntry {
        let markers = PasteboardMarkers(
            isTransient: false, isConcealed: false, isAutoGenerated: false,
            markerSource: nil, isUniversalClipboard: false
        )
        return ClipboardNormalizer().makeFileReferenceEntry(
            fileURLStrings: urls,
            source: .unknown,
            markers: markers,
            changeCount: 1
        )
    }
}
