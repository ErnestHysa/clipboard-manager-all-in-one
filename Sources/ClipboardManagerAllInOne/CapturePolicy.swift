import Foundation

/// Decides whether a clipboard change should be captured or skipped based on
/// app exclusions.
///
/// Pure policy logic — no AppKit, no pasteboard reads. This is intentionally
/// testable in isolation so the privacy-critical "skip before read" decision
/// can be verified without spinning up a real ClipboardMonitor.
@MainActor
struct CapturePolicy {

    private let settings: SettingsManager

    init(settings: SettingsManager) {
        self.settings = settings
    }

    /// Returns true if clipboard changes from the given source must be skipped.
    ///
    /// Privacy contract:
    /// - If the source bundle identifier is nil (unknown source), do NOT exclude.
    /// - If the source bundle identifier is in the exclusion list, exclude.
    /// - This check must happen BEFORE the pasteboard content is read.
    func shouldExclude(source: ClipboardSource) -> Bool {
        guard let bundleID = source.bundleIdentifier, !bundleID.isEmpty else {
            return false
        }
        return settings.isExcluded(bundleID)
    }
}
