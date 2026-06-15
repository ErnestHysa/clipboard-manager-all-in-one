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

    init(limit: Int = 100) {
        self.limit = max(limit, 10)
    }

    // MARK: - Add

    /// Add a new entry to the front of the list.
    /// Evicts the oldest entry if the limit is exceeded.
    func add(_ entry: ClipboardEntry) {
        entries.insert(entry, at: 0)

        if entries.count > limit {
            let overflow = entries.count - limit
            entries.removeLast(overflow)
        }
    }

    // MARK: - Remove

    func remove(at index: Int) {
        guard entries.indices.contains(index) else { return }
        entries.remove(at: index)
    }

    func removeEntry(id: UUID) {
        entries.removeAll { $0.id == id }
    }

    // MARK: - Clear

    func clear() {
        entries.removeAll()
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
}
