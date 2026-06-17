import Foundation

/// Metadata for a stored blob file, used by BlobStorageManager.
/// Stored alongside (but separately from) SwiftData records.
struct StoredBlobMetadata: Codable, Equatable, Sendable {
    let blobID: UUID
    let kindRaw: String
    let uti: String
    let byteCount: Int
    let sha256: String
    let relativePath: String
    let thumbnailRelativePath: String?

    init(
        blobID: UUID,
        kindRaw: String,
        uti: String,
        byteCount: Int,
        sha256: String,
        relativePath: String,
        thumbnailRelativePath: String?
    ) {
        self.blobID = blobID
        self.kindRaw = kindRaw
        self.uti = uti
        self.byteCount = byteCount
        self.sha256 = sha256
        self.relativePath = relativePath
        self.thumbnailRelativePath = thumbnailRelativePath
    }
}

/// Blob file storage manager.
///
/// All blob file operations (write, read, delete) go through this component.
/// No other code constructs blob file paths directly.
///
/// Path layout:
/// ```
/// ~/Library/Application Support/<bundle-id>/Blobs/
///   <uuid>.<ext>
///   <uuid>_thumb.png
/// ```
///
/// Rules:
/// - Blob files are stored outside SwiftData.
/// - Atomic writes where practical.
/// - Stable filenames based on UUID.
/// - No path traversal.
/// - Missing blob files handled gracefully (nil return, no crash).
///
/// This enum runs on the main actor for AppKit sandboxing, but its file
/// operations are pure path-based and safe from any context.
@MainActor
enum BlobStorageManager {

    // MARK: - Directory

    /// The root blob storage directory.
    /// Created lazily on first use.
    static var blobsDirectoryURL: URL {
        AppDirectories.shared.savedBlobsURL
    }

    /// Ensure the blobs directory exists.
    static func ensureDirectory() throws {
        let fm = FileManager.default
        try fm.createDirectory(at: blobsDirectoryURL, withIntermediateDirectories: true)
    }

    // MARK: - Save

    /// Save image data as a blob file and generate a metadata record.
    ///
    /// - Parameters:
    ///   - data: Raw image data.
    ///   - uti: Image UTI (e.g. "public.png").
    ///   - sha256: SHA-256 hash of the image data (for dedup).
    ///   - thumbnailData: Optional PNG thumbnail data.
    /// - Returns: Blob metadata with relative paths.
    /// - Throws: If directory creation or file write fails.
    static func saveImage(
        data: Data,
        uti: String,
        sha256: String,
        thumbnailData: Data? = nil
    ) throws -> StoredBlobMetadata {
        try ensureDirectory()

        let blobID = UUID()
        let fileExtension = Self.fileExtension(for: uti)
        let fileName = "\(blobID.uuidString).\(fileExtension)"
        let blobURL = blobsDirectoryURL.appendingPathComponent(fileName)

        // Write blob atomically
        try data.write(to: blobURL, options: .atomic)

        // Write thumbnail if provided
        var thumbnailRelativePath: String? = nil
        if let thumbData = thumbnailData {
            let thumbFileName = "\(blobID.uuidString)_thumb.png"
            let thumbURL = blobsDirectoryURL.appendingPathComponent(thumbFileName)
            try thumbData.write(to: thumbURL, options: .atomic)
            thumbnailRelativePath = thumbFileName
        }

        return StoredBlobMetadata(
            blobID: blobID,
            kindRaw: "image",
            uti: uti,
            byteCount: data.count,
            sha256: sha256,
            relativePath: fileName,
            thumbnailRelativePath: thumbnailRelativePath
        )
    }

    /// Save PDF data as a blob file and generate a metadata record.
    ///
    /// - Parameters:
    ///   - data: Raw PDF data.
    ///   - sha256: SHA-256 hash of the PDF data (for dedup).
    ///   - thumbnailData: Optional PNG thumbnail data.
    /// - Returns: Blob metadata with relative paths.
    /// - Throws: If directory creation or file write fails.
    static func savePDF(
        data: Data,
        sha256: String,
        thumbnailData: Data? = nil
    ) throws -> StoredBlobMetadata {
        try ensureDirectory()

        let blobID = UUID()
        let fileExtension = "pdf"
        let fileName = "\(blobID.uuidString).\(fileExtension)"
        let blobURL = blobsDirectoryURL.appendingPathComponent(fileName)

        // Write blob atomically
        try data.write(to: blobURL, options: .atomic)

        // Write thumbnail if provided
        var thumbnailRelativePath: String? = nil
        if let thumbData = thumbnailData {
            let thumbFileName = "\(blobID.uuidString)_thumb.png"
            let thumbURL = blobsDirectoryURL.appendingPathComponent(thumbFileName)
            try thumbData.write(to: thumbURL, options: .atomic)
            thumbnailRelativePath = thumbFileName
        }

        return StoredBlobMetadata(
            blobID: blobID,
            kindRaw: "pdf",
            uti: "com.adobe.pdf",
            byteCount: data.count,
            sha256: sha256,
            relativePath: fileName,
            thumbnailRelativePath: thumbnailRelativePath
        )
    }

    // MARK: - Read

    /// Read blob data from a relative file path.
    ///
    /// - Parameter relativePath: The filename (not full path) stored in metadata.
    /// - Returns: Blob data, or nil if the file is missing or cannot be read.
    static func readBlob(relativePath: String) -> Data? {
        let url = blobsDirectoryURL.appendingPathComponent(relativePath)
        return try? Data(contentsOf: url)
    }

    /// Read thumbnail data from a relative file path.
    ///
    /// - Parameter relativePath: The thumbnail filename stored in metadata.
    /// - Returns: Thumbnail PNG data, or nil if missing.
    static func readThumbnail(relativePath: String) -> Data? {
        let url = blobsDirectoryURL.appendingPathComponent(relativePath)
        return try? Data(contentsOf: url)
    }

    // MARK: - Delete

    /// Delete a blob file by its relative path.
    /// Best-effort — failures are silently ignored (orphaned files are
    /// acceptable for v1).
    static func deleteBlob(relativePath: String) {
        let url = blobsDirectoryURL.appendingPathComponent(relativePath)
        try? FileManager.default.removeItem(at: url)
    }

    /// Delete a thumbnail file by its relative path.
    /// Best-effort.
    static func deleteThumbnail(relativePath: String) {
        let url = blobsDirectoryURL.appendingPathComponent(relativePath)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Bulk Delete

    /// Delete all blobs in the blobs directory.
    /// Best-effort — recreates the empty directory afterward.
    static func deleteAllBlobs() {
        let fm = FileManager.default
        try? fm.removeItem(at: blobsDirectoryURL)
        try? fm.createDirectory(at: blobsDirectoryURL, withIntermediateDirectories: true)
    }

    // MARK: - Size

    /// Calculate the total size of the blobs directory in bytes.
    /// Returns 0 if the directory does not exist or is empty.
    /// Skips symbolic-link directories and files that resolve outside Blobs/.
    static func totalBlobBytes() -> Int64 {
        let fm = FileManager.default
        guard fm.fileExists(atPath: blobsDirectoryURL.path) else { return 0 }

        var total: Int64 = 0
        if let enumerator = fm.enumerator(
            at: blobsDirectoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .isSymbolicLinkKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                // Skip symbolic-link directories so the enumerator does not
                // descend outside the blob storage root.
                if let values = try? fileURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
                   values.isSymbolicLink == true,
                   values.isDirectory == true {
                    enumerator.skipDescendants()
                    continue
                }
                // Resolve symlinks and verify the resolved path stays inside
                // the blobs directory. Skip any file that resolves outside.
                let resolvedURL = fileURL.resolvingSymlinksInPath()
                guard resolvedURL.path.hasPrefix(blobsDirectoryURL.path) else {
                    continue
                }
                if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let size = values.fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }

    // MARK: - Helpers

    /// Map a UTI to a file extension.
    static func fileExtension(for uti: String) -> String {
        switch uti {
        case "public.png":
            return "png"
        case "public.jpeg", "public.jpg":
            return "jpg"
        case "public.tiff":
            return "tiff"
        default:
            return "bin"
        }
    }
}
