import Foundation
import SwiftData
import Combine

/// Owns the SwiftData-backed store for explicitly saved clipboard items.
///
/// Persistence is opt-in only. No clipboard capture writes here automatically.
/// A record is created only when the user explicitly saves an item.
///
/// Phase 13: supports plain text, URL, file-reference, rich text, HTML, and
/// image entries with kind-aware metadata. Image blob data is stored in
/// BlobStorageManager (file-based), not in SwiftData.
///
/// If SwiftData initialization fails at launch, the store enters an
/// `unavailable` state: all mutating operations throw, `isSaved` returns
/// false, and `savedCount` stays zero. The clipboard picker continues to work
/// as a memory-only app in that case.
@MainActor
final class SavedHistoryStore: ObservableObject {

    // MARK: - Status

    enum PersistenceStatus: Equatable {
        case available
        case unavailable(String)
    }

    @Published private(set) var status: PersistenceStatus
    @Published private(set) var savedCount: Int = 0

    var isAvailable: Bool {
        if case .available = status { return true }
        return false
    }

    // MARK: - Storage

    private let container: ModelContainer?
    private let context: ModelContext?

    // MARK: - Init (production)

    /// Create the store backed by the on-disk SwiftData container under
    /// Application Support. On failure, the store is created in an
    /// `unavailable` state — the app continues to run memory-only.
    static func makeDefault() -> SavedHistoryStore {
        let storeURL = AppDirectories.shared.persistentStoreURL
        return makeStore(at: storeURL)
    }

    /// Create an on-disk store at the given URL. If the existing store file
    /// cannot be opened (schema incompatibility, corruption), the incompatible
    /// files are moved aside as a timestamped backup and a fresh store is
    /// created so the app remains functional rather than entering permanent
    /// memory-only mode. The backed-up files are preserved for potential
    /// manual recovery — no data is silently destroyed.
    static func makeStore(at storeURL: URL) -> SavedHistoryStore {
        let fm = FileManager.default
        let dir = storeURL.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        let schema = Schema([SavedHistoryEntry.self])

        // First attempt: open the existing store (or create a new one).
        do {
            let config = ModelConfiguration(schema: schema, url: storeURL)
            let container = try ModelContainer(for: schema, configurations: [config])
            let store = SavedHistoryStore(container: container)
            store.refreshCount()
            return store
        } catch {
            // The existing store is incompatible or corrupt. Back it up so
            // no data is permanently lost, then create a fresh store.
            #if DEBUG
            print("[SavedHistoryStore] Store open failed (\(error.localizedDescription)). Backing up and recreating.")
            #endif
            Self.backupStoreFiles(at: storeURL)

            do {
                let config = ModelConfiguration(schema: schema, url: storeURL)
                let container = try ModelContainer(for: schema, configurations: [config])
                let store = SavedHistoryStore(container: container)
                store.refreshCount()
                return store
            } catch {
                let reason = "SwiftData initialization failed after recovery: \(error.localizedDescription)"
                return SavedHistoryStore(failureReason: reason)
            }
        }
    }

    /// Move incompatible store files (.store, .store-wal, .store-shm) aside
    /// so a fresh store can be created at the original URL. The backed-up
    /// files are preserved for potential manual recovery.
    private static func backupStoreFiles(at storeURL: URL) {
        let fm = FileManager.default
        let timestamp = Int(Date().timeIntervalSince1970)
        for suffix in ["", "-wal", "-shm"] {
            let original = URL(fileURLWithPath: storeURL.path + suffix)
            guard fm.fileExists(atPath: original.path) else { continue }
            let backup = URL(fileURLWithPath: storeURL.path + ".\(timestamp).bak" + suffix)
            try? fm.moveItem(at: original, to: backup)
        }
    }

    /// In-memory store for unit tests.
    static func makeInMemory() -> SavedHistoryStore {
        let schema = Schema([SavedHistoryEntry.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            let store = SavedHistoryStore(container: container)
            store.refreshCount()
            return store
        } catch {
            // Unreachable in practice; tests would fail regardless.
            return SavedHistoryStore(failureReason: "In-memory container failed: \(error)")
        }
    }

    private init(container: ModelContainer) {
        self.container = container
        self.context = ModelContext(container)
        self.status = .available
    }

    /// Internal init for the unavailable (memory-only fallback) state. Internal
    /// rather than private so unit tests can construct a store in the
    /// unavailable state — the memory-only fallback is a first-class production
    /// state (corrupt/incompatible store) that callers must handle, and it
    /// needs to be testable without forcing a real disk failure.
    init(failureReason: String) {
        self.container = nil
        self.context = nil
        self.status = .unavailable(failureReason)
    }

    // MARK: - Save

    /// Persist a session entry.
    ///
    /// **Phase 19 — Historical deduplication.** If a saved record with the
    /// same `contentHash` already exists, no duplicate is created. Instead the
    /// existing record is *bumped*: its `savedAt` is refreshed to now and its
    /// `capturedAt` is updated from the new entry, so a re-saved item floats
    /// to the top of the newest-saved-first list instead of looking stale. The
    /// record keeps its UUID and blob references — no blob is rewritten, no
    /// thumbnail is regenerated, and `savedCount` is unchanged. The caller is
    /// responsible for marking the session row's `savedEntryID`.
    @discardableResult
    func save(_ entry: ClipboardEntry) throws -> SavedHistoryEntry {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }

        // Duplicate check by contentHash — bump the existing record's
        // timestamps rather than creating a second row.
        if let existing = try fetchByContentHash(entry.contentHash) {
            existing.savedAt = Date()
            existing.capturedAt = entry.capturedAt
            try context.save()
            // savedCount is unchanged (no insert/delete); no refresh needed.
            return existing
        }

        let primaryItem = entry.items.first
        let kind = primaryItem?.preferredKind ?? .plainText

        // Extract URL string for url entries
        let urlStr: String? = {
            guard kind == .url else { return nil }
            for rep in primaryItem?.representations ?? [] {
                if case .urlString(let url) = rep.storage { return url }
            }
            return entry.searchText
        }()

        // Extract file URL strings for file-reference entries
        let fileURLs: String? = {
            guard kind == .fileReference else { return nil }
            let refs: [String] = primaryItem?.representations.compactMap { rep in
                if case .fileURLString(let urlStr) = rep.storage { return urlStr }
                return nil
            } ?? []
            return refs.isEmpty ? nil : refs.joined(separator: "\n")
        }()

        // Extract RTF data for rich-text entries
        let rtf: Data? = {
            guard kind == .richText else { return nil }
            return primaryItem?.representations.compactMap { rep -> Data? in
                if case .data(let d) = rep.storage, rep.typeIdentifier == "public.rtf" { return d }
                return nil
            }.first
        }()

        // Extract image blob metadata for image entries
        let blobMetadata: StoredBlobMetadata?
        if kind == .image {
            // Decode the ImageClipboardPayload to get image data and metadata
            let payload: ImageClipboardPayload? = primaryItem?.representations.compactMap { rep -> ImageClipboardPayload? in
                if case .data(let d) = rep.storage {
                    if let p = try? JSONDecoder().decode(ImageClipboardPayload.self, from: d) {
                        return p
                    }
                    // Fallback: treat raw data as image
                    return ImageClipboardPayload(
                        preferredUTI: rep.typeIdentifier,
                        byteCount: d.count,
                        originalData: d
                    )
                }
                return nil
            }.first

            if let payload = payload {
                // Enforce saved image size cap
                guard payload.byteCount <= ImageCaptureLimits.maxSavedImageBytes else {
                    throw SavedHistoryError.imageTooLarge(ImageCaptureLimits.formatBytes(payload.byteCount))
                }
                let hash = ClipboardNormalizer.computeImageHash(imageData: payload.originalData)
                do {
                    blobMetadata = try BlobStorageManager.saveImage(
                        data: payload.originalData,
                        uti: payload.preferredUTI,
                        sha256: hash,
                        thumbnailData: payload.thumbnailPNGData
                    )
                } catch {
                    // Blob save failed — throw instead of creating
                    // a metadata-only record with no blob data.
                    #if DEBUG
                    print("[SavedHistoryStore] Blob save failed: \(error)")
                    #endif
                    throw SavedHistoryError.persistenceUnavailable
                }
            } else {
                blobMetadata = nil
            }
        } else if kind == .pdf {
            // Decode the PDFClipboardPayload to get PDF data and metadata
            let payload: PDFClipboardPayload? = primaryItem?.representations.compactMap { rep -> PDFClipboardPayload? in
                if case .data(let d) = rep.storage {
                    if let p = try? JSONDecoder().decode(PDFClipboardPayload.self, from: d) {
                        return p
                    }
                    // Fallback: treat raw data as PDF
                    return PDFClipboardPayload(
                        pasteboardType: rep.typeIdentifier,
                        byteCount: d.count,
                        originalData: d
                    )
                }
                return nil
            }.first

            if let payload = payload {
                // Enforce saved PDF size cap
                guard payload.byteCount <= PDFCaptureLimits.maxSavedPDFBytes else {
                    throw SavedHistoryError.pdfTooLarge(PDFCaptureLimits.formatBytes(payload.byteCount))
                }
                let hash = ClipboardNormalizer.computePDFHash(pdfData: payload.originalData)
                do {
                    blobMetadata = try BlobStorageManager.savePDF(
                        data: payload.originalData,
                        sha256: hash,
                        thumbnailData: payload.thumbnailPNGData
                    )
                } catch {
                    #if DEBUG
                    print("[SavedHistoryStore] PDF blob save failed: \(error)")
                    #endif
                    throw SavedHistoryError.persistenceUnavailable
                }
            } else {
                blobMetadata = nil
            }
        } else {
            blobMetadata = nil
        }

        // Extract HTML data for rich-text or html entries
        let html: Data? = {
            guard kind == .richText || kind == .html else { return nil }
            return primaryItem?.representations.compactMap { rep -> Data? in
                if case .data(let d) = rep.storage, rep.typeIdentifier == "public.html" { return d }
                return nil
            }.first
        }()

        let saved = SavedHistoryEntry(
            id: UUID(),
            capturedAt: entry.capturedAt,
            savedAt: Date(),
            plainText: entry.searchText,
            previewText: entry.preview.title,
            sourceDisplayName: entry.source.displayName,
            sourceBundleIdentifier: entry.source.bundleIdentifier,
            contentHash: entry.contentHash,
            kindRaw: kind.rawValue,
            urlString: urlStr,
            fileURLString: fileURLs,
            richTextData: rtf,
            htmlData: html,
            blobIDRaw: blobMetadata?.blobID.uuidString,
            blobKindRaw: blobMetadata?.kindRaw,
            blobUTI: blobMetadata?.uti,
            blobByteCount: blobMetadata?.byteCount,
            blobSHA256: blobMetadata?.sha256,
            blobRelativePath: blobMetadata?.relativePath,
            thumbnailRelativePath: blobMetadata?.thumbnailRelativePath,
            imageWidth: (kind == .image)
                ? (primaryItem?.representations.compactMap { rep -> ImageClipboardPayload? in
                    if case .data(let d) = rep.storage {
                        return try? JSONDecoder().decode(ImageClipboardPayload.self, from: d)
                    }
                    return nil
                  }.first?.width)
                : nil,
            imageHeight: (kind == .image)
                ? (primaryItem?.representations.compactMap { rep -> ImageClipboardPayload? in
                    if case .data(let d) = rep.storage {
                        return try? JSONDecoder().decode(ImageClipboardPayload.self, from: d)
                    }
                    return nil
                  }.first?.height)
                : nil,
            pdfPageCount: (kind == .pdf)
                ? (primaryItem?.representations.compactMap { rep -> PDFClipboardPayload? in
                    if case .data(let d) = rep.storage {
                        return try? JSONDecoder().decode(PDFClipboardPayload.self, from: d)
                    }
                    return nil
                  }.first?.pageCount)
                : nil
        )
        context.insert(saved)
        try context.save()
        refreshCount()
        return saved
    }

    // MARK: - Delete

    func delete(id: UUID) throws {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }
        let descriptor = FetchDescriptor<SavedHistoryEntry>(
            predicate: #Predicate { $0.id == id }
        )
        for entry in try context.fetch(descriptor) {
            // Delete associated blob files (best-effort)
            if let blobPath = entry.blobRelativePath {
                BlobStorageManager.deleteBlob(relativePath: blobPath)
            }
            if let thumbPath = entry.thumbnailRelativePath {
                BlobStorageManager.deleteThumbnail(relativePath: thumbPath)
            }
            context.delete(entry)
        }
        try context.save()
        refreshCount()
    }

    func deleteByContentHash(_ hash: String) throws {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }
        if let entry = try fetchByContentHash(hash) {
            // Delete associated blob files (best-effort)
            if let blobPath = entry.blobRelativePath {
                BlobStorageManager.deleteBlob(relativePath: blobPath)
            }
            if let thumbPath = entry.thumbnailRelativePath {
                BlobStorageManager.deleteThumbnail(relativePath: thumbPath)
            }
            context.delete(entry)
        }
        try context.save()
        refreshCount()
    }

    func clearAll() throws {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }
        let descriptor = FetchDescriptor<SavedHistoryEntry>()
        for entry in try context.fetch(descriptor) {
            // Delete associated blob files (best-effort)
            if let blobPath = entry.blobRelativePath {
                BlobStorageManager.deleteBlob(relativePath: blobPath)
            }
            if let thumbPath = entry.thumbnailRelativePath {
                BlobStorageManager.deleteThumbnail(relativePath: thumbPath)
            }
            context.delete(entry)
        }
        try context.save()
        refreshCount()
    }

    // MARK: - Fetch

    /// Fetch counts by kind. Returns (textLike, image, pdf).
    func fetchCountByKind() -> (textLike: Int, image: Int, pdf: Int) {
        guard let entries = try? fetchAll() else { return (0, 0, 0) }
        var textLike = 0, image = 0, pdf = 0
        for e in entries {
            switch e.kind {
            case .image: image += 1
            case .pdf:   pdf += 1
            default:     textLike += 1
            }
        }
        return (textLike, image, pdf)
    }

    /// Maximum number of saved entries to load into memory in a single bulk
    /// fetch. Caps memory usage for the dashboard/list refresh and the blob
    /// integrity audit. **Phase 18B:** this cap no longer applies to `search`
    /// — search uses its own uncapped `FetchDescriptor` so SQLite filters
    /// before materializing rows (see `search(_:)`). `fetchAll` retains the
    /// cap because it is a *bulk* operation that must enumerate the whole list
    /// for display, not a filtered query.
    static let maxFetchLimit = 500

    func fetchAll() throws -> [SavedHistoryEntry] {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }
        var descriptor = FetchDescriptor<SavedHistoryEntry>(
            sortBy: [SortDescriptor(\.savedAt, order: .reverse)]
        )
        descriptor.fetchLimit = Self.maxFetchLimit
        return try context.fetch(descriptor)
    }

    /// Case-insensitive search over plainText, previewText, source app name,
    /// URL string, file URL string, and kind-specific fields.
    /// Empty or whitespace-only query returns all saved entries (newest saved first).
    ///
    /// **Phase 18B — predicate pushdown.** The query is compiled to native
    /// SwiftData `Predicate<SavedHistoryEntry>` values by `SearchService` and
    /// attached to the `FetchDescriptor`, so SQLite filters rows *before* they
    /// are materialized. Search no longer goes through `fetchAll()`, so the
    /// `maxFetchLimit` (500) cap is no longer reachable from the search path:
    /// the database returns only matching rows, however many there are. This
    /// is the correctness fix for users with >500 saved items — previously a
    /// search silently returned at most 500 results even when more matched.
    ///
    /// Because the `#Predicate` macro cannot express the full 8-way OR in a
    /// single type-checkable expression (see `SearchService.searchPredicates`),
    /// the predicate is split into three sub-predicates whose union is the
    /// logical OR. We fetch each and union by id, preserving the
    /// newest-saved-first sort. Each sub-fetch is a full pushdown — no row is
    /// loaded into memory just to be discarded by a Swift filter.
    ///
    /// The kind-keyword predicate (e.g. "pdf" -> PDF entries) is pushed down
    /// as a `kindRaw IN (...)` column test driven by the shared
    /// `SearchService.kindKeywords` table, so it cannot diverge from the
    /// in-memory `SearchPredicate` path that `SavedHistoryView` and the Quick
    /// Switcher use.
    func search(_ query: String) throws -> [SavedHistoryEntry] {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }

        let parts = searchService.searchPredicates(for: query)
        guard parts.isActive else {
            // Blank/whitespace query → return-all. This still goes through the
            // uncapped search path (sorted, no 500 limit) so an empty search
            // behaves identically to a populated one.
            var descriptor = FetchDescriptor<SavedHistoryEntry>(
                sortBy: [SortDescriptor(\.savedAt, order: .reverse)]
            )
            descriptor.fetchLimit = 0 // 0 == unbounded in SwiftData
            return try context.fetch(descriptor)
        }

        // Fetch each sub-predicate and union by id, preserving newest-first.
        // A row matching more than one sub-predicate is deduped.
        var seen = Set<UUID>()
        var results: [SavedHistoryEntry] = []
        for predicate in parts.predicates {
            var descriptor = FetchDescriptor<SavedHistoryEntry>(
                predicate: predicate,
                sortBy: [SortDescriptor(\.savedAt, order: .reverse)]
            )
            descriptor.fetchLimit = 0 // 0 == unbounded: return every match
            for entry in try context.fetch(descriptor) where !seen.contains(entry.id) {
                seen.insert(entry.id)
                results.append(entry)
            }
        }
        // Re-sort the union so newest-saved-first is guaranteed across the
        // merged result set (each sub-fetch is already sorted, but a merge of
        // sorted lists is not itself sorted).
        results.sort { $0.savedAt > $1.savedAt }
        return results
    }

    /// The shared search service. Held as a value; `SearchService` is a
    /// stateless struct, so there is no need to inject it per call.
    private let searchService = SearchService()

    func isSaved(contentHash: String) -> Bool {
        guard isAvailable else { return false }
        return (try? fetchByContentHash(contentHash)) != nil
    }

    /// Look up a saved entry by contentHash. Returns nil if not found or
    /// persistence is unavailable.
    func savedEntry(forContentHash hash: String) -> SavedHistoryEntry? {
        try? fetchByContentHash(hash)
    }

    /// Look up a saved entry by its UUID. Returns nil if not found or
    /// persistence is unavailable. Used for orphan reconciliation.
    func savedEntry(forID id: UUID) -> SavedHistoryEntry? {
        guard let context else { return nil }
        let descriptor = FetchDescriptor<SavedHistoryEntry>(
            predicate: #Predicate { $0.id == id }
        )
        return try? context.fetch(descriptor).first
    }

    // MARK: - Private

    private func fetchByContentHash(_ hash: String) throws -> SavedHistoryEntry? {
        guard let context else { return nil }
        let descriptor = FetchDescriptor<SavedHistoryEntry>(
            predicate: #Predicate { $0.contentHash == hash }
        )
        return try context.fetch(descriptor).first
    }

    private func refreshCount() {
        guard let context, isAvailable else {
            savedCount = 0
            return
        }
        let descriptor = FetchDescriptor<SavedHistoryEntry>()
        savedCount = (try? context.fetchCount(descriptor)) ?? 0
    }

    // MARK: - Testing Support

    #if DEBUG
    /// Insert a pre-built `SavedHistoryEntry` directly into the context.
    ///
    /// Production saves go through `save(_:)`, which extracts fields from a
    /// `ClipboardEntry`'s representations — but that path cannot populate
    /// arbitrary optional columns (urlString, fileURLString, blobUTI, …) with
    /// exact values, which the Phase 18B field-level pushdown tests need in
    /// order to assert that each column reaches SQLite. This internal helper
    /// bypasses representation extraction and persists the entry as-built.
    ///
    /// Internal (not private) and DEBUG-gated so release builds exclude it;
    /// `@testable import` makes it visible to the test target.
    @discardableResult
    func insertForTesting(_ entry: SavedHistoryEntry) throws {
        guard let context else { throw SavedHistoryError.persistenceUnavailable }
        context.insert(entry)
        try context.save()
        refreshCount()
    }
    #endif
}

// MARK: - Errors

enum SavedHistoryError: LocalizedError {
    case persistenceUnavailable
    case imageTooLarge(String)
    case pdfTooLarge(String)

    var errorDescription: String? {
        switch self {
        case .persistenceUnavailable:
            return "Saved History is unavailable. The app is running in memory-only mode."
        case .imageTooLarge(let size):
            return "Image is too large to save (\(size)). Maximum saved image size is \(ImageCaptureLimits.formatBytes(ImageCaptureLimits.maxSavedImageBytes))."
        case .pdfTooLarge(let size):
            return "PDF is too large to save (\(size)). Maximum saved PDF size is \(PDFCaptureLimits.formatBytes(PDFCaptureLimits.maxSavedPDFBytes))."
        }
    }
}
