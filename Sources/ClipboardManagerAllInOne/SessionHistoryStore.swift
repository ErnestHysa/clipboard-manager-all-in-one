import Foundation
import Combine

/// In-memory session history store. Newest-first ordered array.
///
/// Memory-only: nothing is persisted to disk. Cleared on quit or explicit clear.
/// Default limit is 100 entries; oldest entries are evicted on overflow.
///
/// Observable so SwiftUI views and menu bar can react to changes.
@MainActor
final class SessionHistoryStore: ObservableObject {

    /// Published entries for UI binding.
    @Published private(set) var entries: [ClipboardEntry] = []

    let limit: Int

    /// Lazily-built inverted index over `entries` (Phase 18C). Invalidated at
    /// the tail of every mutation via `invalidateIndex()`, rebuilt on the next
    /// `search(_:)`. See `SearchIndex`.
    private let searchIndex = SearchIndex()

    init(limit: Int = 100) {
        self.limit = max(limit, 10)
    }

    // MARK: - Add

    /// Add a new entry to the front of the list.
    ///
    /// **Phase 19 — Historical deduplication.** Before inserting, any existing
    /// entry with the same `contentHash` is removed from its previous position
    /// so re-copying old content *bumps* it to the top instead of creating a
    /// duplicate: copying A, then B, then A again yields `[A, B]`, not
    /// `[A, B, A]`. The bumped entry uses the *new* `ClipboardEntry` (which
    /// carries a fresh `capturedAt`), and inherits the previous entry's
    /// `savedEntryID` so a re-copied-but-already-saved item keeps its badge.
    ///
    /// `contentHash` is kind-aware (it prefixes the kind), so this dedups
    /// text/URL/file/RTF/HTML/image/PDF uniformly without cross-kind false
    /// positives. The lookup is O(limit) over at most `limit` (≤100) rows —
    /// negligible against the SHA-256 already paid at capture time.
    ///
    /// Evicts the oldest entry if the limit is exceeded.
    func add(_ entry: ClipboardEntry) {
        // Historical dedup: drop any older entry with the same payload hash.
        // Most re-copies hit the head (index 0); the rare deep hit is still
        // O(limit). `contentHash` equality is exact (SHA-256 hex), so there is
        // no risk of removing a different-but-similar entry.
        var bumped = entry
        var removedSavedMarker: UUID? = nil
        for i in entries.indices where entries[i].contentHash == entry.contentHash {
            removedSavedMarker = entries[i].savedEntryID
            entries.remove(at: i)
            break // contentHash is effectively unique per capture; at most one
        }
        // Preserve the saved badge across the bump (Phase 6 marker continuity).
        if let saved = removedSavedMarker, bumped.savedEntryID == nil {
            bumped.savedEntryID = saved
        }

        entries.insert(bumped, at: 0)

        if entries.count > limit {
            let overflow = entries.count - limit
            entries.removeLast(overflow)
        }
        invalidateIndex()
    }

    // MARK: - Remove

    func remove(at index: Int) {
        guard entries.indices.contains(index) else { return }
        entries.remove(at: index)
        invalidateIndex()
    }

    func removeEntry(id: UUID) {
        entries.removeAll { $0.id == id }
        invalidateIndex()
    }

    // MARK: - Clear

    func clear() {
        entries.removeAll()
        invalidateIndex()
    }

    // MARK: - Saved State (Phase 6)

    /// Mark all session rows matching `contentHash` as saved, recording the
    /// persistent record's UUID. Called when a session item is explicitly saved.
    func markSaved(contentHash: String, savedEntryID: UUID) {
        for i in entries.indices where entries[i].contentHash == contentHash {
            entries[i].savedEntryID = savedEntryID
        }
        invalidateIndex()
    }

    /// Clear the saved marker from session rows matching `contentHash`.
    /// The on-disk record is not affected — only the in-memory session row.
    func markUnsaved(contentHash: String) {
        for i in entries.indices where entries[i].contentHash == contentHash {
            entries[i].savedEntryID = nil
        }
        invalidateIndex()
    }

    /// Clear the saved marker from session rows whose `savedEntryID` matches.
    /// Used after deleting a saved record by UUID.
    func markUnsaved(savedEntryID: UUID) {
        for i in entries.indices where entries[i].savedEntryID == savedEntryID {
            entries[i].savedEntryID = nil
        }
        invalidateIndex()
    }

    /// Clear the saved marker from ALL session rows, regardless of contentHash.
    /// The on-disk records are not affected. Used after "Clear Saved History".
    func clearAllSavedMarkers() {
        for i in entries.indices {
            entries[i].savedEntryID = nil
        }
        invalidateIndex()
    }

    /// Reconcile session saved markers against the saved store after launch.
    /// Any session row whose contentHash is already saved gets marked, without
    /// creating new saved records. This handles the case where a user copies
    /// text that was previously saved.
    func reconcileSavedState(against savedStore: SavedHistoryStore) {
        for i in entries.indices {
            let hash = entries[i].contentHash
            if let saved = savedStore.savedEntry(forContentHash: hash) {
                entries[i].savedEntryID = saved.id
            }
        }
        invalidateIndex()
    }

    /// Clear saved markers from session rows whose persistent record no longer
    /// exists in the saved store. This handles edge cases where a saved record
    /// was deleted externally or via a previous session. Future-proofing:
    /// since the session is empty on launch, this is a no-op in normal use,
    /// but guards against inconsistent state.
    func reconcileOrphanedSavedMarkers(against savedStore: SavedHistoryStore) {
        for i in entries.indices {
            guard let savedID = entries[i].savedEntryID else { continue }
            if savedStore.savedEntry(forID: savedID) == nil {
                entries[i].savedEntryID = nil
            }
        }
        invalidateIndex()
    }

    /// Full reconciliation: mark rows whose content is saved, and clear
    /// markers for rows whose saved record no longer exists.
    func reconcileAllSavedState(against savedStore: SavedHistoryStore) {
        reconcileSavedState(against: savedStore)
        reconcileOrphanedSavedMarkers(against: savedStore)
    }

    // MARK: - Accessors

    var count: Int { entries.count }

    var mostRecentEntry: ClipboardEntry? { entries.first }

    func entry(at index: Int) -> ClipboardEntry? {
        guard entries.indices.contains(index) else { return nil }
        return entries[index]
    }

    func entry(id: UUID) -> ClipboardEntry? {
        entries.first { $0.id == id }
    }

    // MARK: - Search (Phase 18C)

    /// Fast in-memory search over the session via the lazily-built inverted
    /// index. Replaces the per-keystroke linear scan the Quick Switcher used
    /// to perform. Semantics are identical to `SearchService.filter` over the
    /// same entries — the index narrows to candidates, then the shared
    /// `SearchPredicate` confirms each — so the two surfaces cannot diverge.
    /// See `SearchIndex`.
    func search(query: String) -> [ClipboardEntry] {
        searchIndex.search(query: query)
    }

    /// Push the current `entries` into the index and mark it for a lazy
    /// rebuild. Called at the tail of every mutation. Cheap when the corpus
    /// is unchanged (the index's `update` short-circuits on identity-equal
    /// input), so calling it unconditionally is safe.
    private func invalidateIndex() {
        searchIndex.update(entries)
    }
}
