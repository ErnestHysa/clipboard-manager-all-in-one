import SwiftUI
import SwiftData

/// Management window for saved clipboard history.
///
/// Lists all saved entries (newest saved first), supports search, copy,
/// paste (when allowed), delete, and clear-all.
/// Phase 13: supports image entries with thumbnail display and
/// missing-file state.
struct SavedHistoryView: View {

    let entries: [SavedHistoryEntry]
    let savedCount: Int
    let formattedStorageSize: String
    let storageWarning: String?
    let hasBlobItems: Bool
    let formattedBlobSize: String?
    let canPaste: Bool
    let initialQuery: String
    let onCopy: (SavedHistoryEntry) -> Void
    let onPaste: (SavedHistoryEntry) -> Void
    let onDelete: (SavedHistoryEntry) -> Void
    let onClearAll: () -> Void
    let onClose: () -> Void

    @State private var searchText: String
    @State private var selectedId: UUID?
    @State private var feedback: String?

    init(
        entries: [SavedHistoryEntry],
        savedCount: Int,
        formattedStorageSize: String,
        storageWarning: String? = nil,
        canPaste: Bool,
        initialQuery: String = "",
        hasBlobItems: Bool = false,
        formattedBlobSize: String? = nil,
        onCopy: @escaping (SavedHistoryEntry) -> Void,
        onPaste: @escaping (SavedHistoryEntry) -> Void,
        onDelete: @escaping (SavedHistoryEntry) -> Void,
        onClearAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.entries = entries
        self.savedCount = savedCount
        self.formattedStorageSize = formattedStorageSize
        self.storageWarning = storageWarning
        self.canPaste = canPaste
        self.initialQuery = initialQuery
        self.hasBlobItems = hasBlobItems
        self.formattedBlobSize = formattedBlobSize
        self.onCopy = onCopy
        self.onPaste = onPaste
        self.onDelete = onDelete
        self.onClearAll = onClearAll
        self.onClose = onClose
        self._searchText = State(initialValue: initialQuery)
    }

    private var filtered: [SavedHistoryEntry] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }
        let lower = trimmed.lowercased()
        return entries.filter { e in
            e.plainText.lowercased().contains(lower)
                || e.previewText.lowercased().contains(lower)
                || (e.sourceDisplayName?.lowercased().contains(lower) ?? false)
                // Phase 13-14: image/PDF entries match kind keywords
                || (e.blobKindRaw?.lowercased().contains(lower) ?? false)
                || (e.blobUTI?.lowercased().contains(lower) ?? false)
                || (e.kind == .pdf && "pdf".contains(lower))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search saved history\u{2026}", text: $searchText)
                    .textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // List or empty state
            if filtered.isEmpty {
                emptyState
            } else {
                listView
            }

            Divider()

            // Footer
            footer
        }
        .frame(width: 520, height: 480)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Subviews

    private var listView: some View {
        List(filtered, selection: $selectedId) { entry in
            SavedEntryRow(
                entry: entry,
                canPaste: canPaste,
                onCopy: { onCopy(entry) },
                onPaste: { onPaste(entry) },
                onDelete: { onDelete(entry) }
            )
            .tag(entry.id)
        }
        .listStyle(.inset)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: searchText.isEmpty ? "star" : "magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty
                 ? "No saved items yet."
                 : "No saved results for '\(searchText)'.")
                .font(.headline)
            if searchText.isEmpty {
                Text("Save items from the Clipboard History with the star button or \u{2318}S.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("Saved items are stored locally. Try a different search or clear the field to see all.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let storageWarning {
                Text(storageWarning)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                if let feedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    if hasBlobItems, let blobSize = formattedBlobSize {
                        Text("\(savedCount) saved item\(savedCount == 1 ? "" : "s") \u{2022} \(formattedStorageSize) on disk including \(blobSize) images/PDFs")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(savedCount) saved item\(savedCount == 1 ? "" : "s") \u{2022} \(formattedStorageSize) on disk")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if !entries.isEmpty {
                    Button("Clear All\u{2026}", role: .destructive, action: onClearAll)
                }
                Button("Close", action: onClose)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - Saved Entry Row

private struct SavedEntryRow: View {
    let entry: SavedHistoryEntry
    let canPaste: Bool
    let onCopy: () -> Void
    let onPaste: () -> Void
    let onDelete: () -> Void

    /// Whether the blob file is missing for an image or PDF entry.
    /// Uses FileManager.fileExists for a light check instead of reading blob data.
    private var isMissingBlob: Bool {
        guard (entry.kind == .image || entry.kind == .pdf),
              let path = entry.blobRelativePath else { return false }
        let url = BlobStorageManager.blobsDirectoryURL.appendingPathComponent(path)
        return !FileManager.default.fileExists(atPath: url.path)
    }

    /// Whether Copy/Paste should be disabled (missing blob).
    private var actionsDisabled: Bool {
        (entry.kind == .image || entry.kind == .pdf) && isMissingBlob
    }

    var body: some View {
        HStack(spacing: 10) {
            // Phase 13-14: show thumbnail for image/PDF entries if available
            if (entry.kind == .image || entry.kind == .pdf),
               let thumbPath = entry.thumbnailRelativePath,
               let thumbData = BlobStorageManager.readThumbnail(relativePath: thumbPath),
               let nsImage = NSImage(data: thumbData) {
                SwiftUI.Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            } else {
                Image(systemName: isMissingBlob ? "doc.badge.exclamationmark" : entry.iconName)
                    .font(.system(size: 14))
                    .foregroundStyle(isMissingBlob ? .orange : .secondary)
                    .frame(width: 20, height: 20)
            }

            VStack(alignment: .leading, spacing: 3) {
                if isMissingBlob {
                    let kindLabel = entry.kind == .pdf ? "PDF" : "Image"
                    Text("\(kindLabel) — Missing file")
                        .font(.body)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                } else {
                    Text(entry.previewText)
                        .font(.body)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 6) {
                    if (entry.kind == .image || entry.kind == .pdf),
                       let size = entry.blobByteCount {
                        let formattedSize = entry.kind == .pdf
                            ? PDFCaptureLimits.formatBytes(size)
                            : ImageCaptureLimits.formatBytes(size)
                        Text(formattedSize)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\u{00B7}")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    if let app = entry.sourceDisplayName {
                        Text(app)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\u{00B7}")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Text("saved \(entry.savedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Actions
            HStack(spacing: 4) {
                Button("Copy", action: onCopy)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(actionsDisabled)
                if canPaste {
                    Button("Paste", action: onPaste)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(actionsDisabled)
                }
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
                .help("Delete this saved item")
            }
        }
        .padding(.vertical, 4)
    }
}
