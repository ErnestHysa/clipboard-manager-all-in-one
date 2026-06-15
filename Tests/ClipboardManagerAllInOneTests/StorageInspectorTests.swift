import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for StorageInspector byte formatting and file-size reporting.
/// Uses temporary directories — no real Application Support access.
final class StorageInspectorTests: XCTestCase {

    // MARK: - Byte Formatting

    func testFormatBytesZero() {
        XCTAssertEqual(StorageInspector.formatBytes(0), "0 B")
    }

    func testFormatBytesOne() {
        XCTAssertEqual(StorageInspector.formatBytes(1), "1 B")
    }

    func testFormatBytesBelowKB() {
        XCTAssertEqual(StorageInspector.formatBytes(512), "512 B")
    }

    func testFormatBytesExactlyKB() {
        XCTAssertEqual(StorageInspector.formatBytes(1024), "1.0 KB")
    }

    func testFormatBytesFractionalKB() {
        XCTAssertEqual(StorageInspector.formatBytes(1536), "1.5 KB")
    }

    func testFormatBytesExactlyMB() {
        XCTAssertEqual(StorageInspector.formatBytes(1_048_576), "1.0 MB")
    }

    func testFormatBytesExactlyGB() {
        XCTAssertEqual(StorageInspector.formatBytes(1_073_741_824), "1.0 GB")
    }

    func testFormatBytesLargeMB() {
        // 50 MB
        XCTAssertEqual(StorageInspector.formatBytes(52_428_800), "50.0 MB")
    }

    // MARK: - Missing Store

    func testMissingStoreReportsSizeZero() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        let status = StorageInspector.status(applicationSupportURL: tempDir)

        XCTAssertFalse(status.savedHistoryStoreExists)
        XCTAssertEqual(status.savedHistorySizeBytes, 0)
        XCTAssertEqual(status.formattedSavedHistorySize, "0 B")
    }

    func testMissingStoreNonExistentPathDoesNotCrash() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-\(UUID().uuidString)/deeply/nested")

        let status = StorageInspector.status(applicationSupportURL: url)

        XCTAssertFalse(status.savedHistoryStoreExists)
        XCTAssertEqual(status.savedHistorySizeBytes, 0)
    }

    // MARK: - Empty Directory

    func testEmptyDirectoryNoStore() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let status = StorageInspector.status(applicationSupportURL: tempDir)

        XCTAssertFalse(status.savedHistoryStoreExists)
        XCTAssertEqual(status.savedHistorySizeBytes, 0)
        XCTAssertEqual(status.formattedSavedHistorySize, "0 B")

        // Cleanup
        try? FileManager.default.removeItem(at: tempDir)
    }

    // MARK: - Existing Store

    func testExistingStoreReportsSize() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let storeURL = tempDir.appendingPathComponent("SavedHistory.store")
        let testData = Data(repeating: 0x42, count: 2048)
        try? testData.write(to: storeURL)

        let status = StorageInspector.status(applicationSupportURL: tempDir)

        XCTAssertTrue(status.savedHistoryStoreExists)
        XCTAssertEqual(status.savedHistorySizeBytes, 2048)
        XCTAssertEqual(status.formattedSavedHistorySize, "2.0 KB")
        XCTAssertEqual(status.savedHistoryStoreURL.lastPathComponent, "SavedHistory.store")

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testCustomStoreFileName() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let storeURL = tempDir.appendingPathComponent("custom.store")
        try? Data(repeating: 0x00, count: 100).write(to: storeURL)

        let status = StorageInspector.status(
            applicationSupportURL: tempDir,
            storeFileName: "custom.store"
        )

        XCTAssertTrue(status.savedHistoryStoreExists)
        XCTAssertEqual(status.savedHistorySizeBytes, 100)

        try? FileManager.default.removeItem(at: tempDir)
    }

    // MARK: - Directory Size

    func testDirectorySizeCalculatesTotal() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        try? Data(repeating: 0x41, count: 100).write(to: tempDir.appendingPathComponent("a"))
        try? Data(repeating: 0x42, count: 200).write(to: tempDir.appendingPathComponent("b"))

        let size = StorageInspector.directorySize(at: tempDir)
        XCTAssertEqual(size, 300)

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testDirectorySizeMissingIsZero() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-\(UUID().uuidString)")
        XCTAssertEqual(StorageInspector.directorySize(at: url), 0)
    }

    func testFileSizeMissingIsZero() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-\(UUID().uuidString)/file")
        XCTAssertEqual(StorageInspector.fileSize(at: url), 0)
    }

    // MARK: - Status URLs

    func testStatusContainsCorrectURLs() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        let status = StorageInspector.status(applicationSupportURL: tempDir)

        XCTAssertEqual(status.applicationSupportURL, tempDir)
        XCTAssertEqual(
            status.savedHistoryStoreURL,
            tempDir.appendingPathComponent("SavedHistory.store")
        )
    }
}
