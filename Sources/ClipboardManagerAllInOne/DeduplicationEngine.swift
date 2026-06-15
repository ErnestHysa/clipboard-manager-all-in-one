import Foundation

/// Deduplicates clipboard entries against the most recent session item.
///
/// MVP: only dedupes against the newest entry using a SHA-256 content hash.
/// If the hash matches, the entry is considered a duplicate and is skipped.
struct DeduplicationEngine {

    /// Returns true if the given hash matches the most recent entry's hash.
    func isDuplicate(hash: String, recentEntry: ClipboardEntry?) -> Bool {
        guard let recent = recentEntry else { return false }
        return recent.contentHash == hash
    }

    /// Convenience: compute hash from text and check against most recent entry.
    func isDuplicate(text: String, recentEntry: ClipboardEntry?) -> Bool {
        let hash = ClipboardNormalizer.computeHash(text)
        return isDuplicate(hash: hash, recentEntry: recentEntry)
    }
}
