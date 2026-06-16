import AppKit
import Foundation

/// Monitors NSPasteboard.general for changes by polling changeCount.
///
/// Polls every 0.5 seconds on the main actor. When a change is detected:
/// 1. Snapshots frontmost app immediately
/// 2. Checks self-write suppression and paused state
/// 3. Debounces content reads by 120ms
/// 4. Reads text, URLs, and file references (Phase 9)
/// 5. Normalizes and deduplicates
/// 6. Calls onCapture callback
///
/// All NSPasteboard access happens on the main actor.
@MainActor
final class ClipboardMonitor {

    private let accessController: PasteboardAccessController
    private let normalizer = ClipboardNormalizer()
    private let deduplicationEngine = DeduplicationEngine()
    private let settings: SettingsManager
    private let capturePolicy: CapturePolicy

    private var pollTimer: Timer?
    private var debounceTimer: Timer?

    private var lastChangeCount: Int
    private var selfWriteUntil: Date?
    private var suppressedChangeCounts: Set<Int> = []
    private var pendingSource: ClipboardSource?
    private var pendingMarkers: PasteboardMarkers?

    /// Called when a new entry is captured. The coordinator stores it.
    var onCapture: ((ClipboardEntry) -> Void)?

    /// Called (non-fatally) when a change is skipped because the source app
    /// is excluded. Useful for diagnostics and UI feedback.
    var onSkippedExcluded: ((String) -> Void)?

    /// Most recent captured entry, used for deduplication.
    var mostRecentEntry: ClipboardEntry?

    init(
        accessController: PasteboardAccessController = PasteboardAccessController(),
        settings: SettingsManager,
        capturePolicy: CapturePolicy? = nil
    ) {
        self.accessController = accessController
        self.settings = settings
        self.capturePolicy = capturePolicy ?? CapturePolicy(settings: settings)
        self.lastChangeCount = accessController.currentChangeCount
    }

    // MARK: - Lifecycle

    func start() {
        guard pollTimer == nil else { return }
        lastChangeCount = accessController.currentChangeCount

        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.poll()
            }
        }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        debounceTimer?.invalidate()
        debounceTimer = nil
    }

    // MARK: - Polling

    private func poll() {
        let currentCount = accessController.currentChangeCount

        guard currentCount != lastChangeCount else { return }

        // Update before any early returns so we don't keep re-triggering
        lastChangeCount = currentCount

        // Snapshot markers immediately at change detection time
        let markers = accessController.inspectMarkers()
        pendingMarkers = markers
        pendingSource = ClipboardNormalizer.sourceFromFrontmostApp(markers: markers)

        // Self-write suppression: skip capture of our own copy-back writes.
        // Primary mechanism: exact changeCount match (set by suppressChangeCount).
        if suppressedChangeCounts.contains(currentCount) {
            suppressedChangeCounts.remove(currentCount)
            pendingSource = nil
            pendingMarkers = nil
            return
        }
        // Fallback mechanism: time window (covers edge cases where the
        // changeCount-based suppression wasn't armed or raced).
        if let until = selfWriteUntil, Date() < until {
            pendingSource = nil
            pendingMarkers = nil
            return
        }

        // Respect paused state
        if settings.isPaused {
            pendingSource = nil
            pendingMarkers = nil
            return
        }

        // Exclusion check (privacy feature): if the source app is excluded,
        // skip capture BEFORE reading pasteboard contents. We already updated
        // lastChangeCount above, so this change won't re-trigger.
        if let source = pendingSource, capturePolicy.shouldExclude(source: source) {
            let label = source.displayName ?? source.bundleIdentifier ?? "unknown app"
            print("[ClipboardMonitor] Skipped clipboard capture from excluded app: \(label)")
            onSkippedExcluded?(label)
            pendingSource = nil
            pendingMarkers = nil
            return
        }

        // Start/restart debounce — restarts while changeCount keeps changing
        debounceTimer?.invalidate()
        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.readAndCapture()
            }
        }
    }

    // MARK: - Capture

    private func readAndCapture() {
        guard let source = pendingSource, let markers = pendingMarkers else { return }
        defer {
            pendingSource = nil
            pendingMarkers = nil
        }

        // Skip transient and concealed content (password managers, etc.)
        if markers.isTransient || markers.isConcealed {
            return
        }

        // Phase 9: capture priority is URL > file URL > plain text with URL detection
        let entry = readEntry(source: source, markers: markers)
        guard let entry else { return }

        // Deduplicate against most recent entry
        if deduplicationEngine.isDuplicate(hash: entry.contentHash, recentEntry: mostRecentEntry) {
            return
        }

        mostRecentEntry = entry
        onCapture?(entry)
    }

    /// Read a ClipboardEntry from the pasteboard, trying URL first, then
    /// file URL, then plain text with URL detection.
    private func readEntry(source: ClipboardSource, markers: PasteboardMarkers) -> ClipboardEntry? {
        // Priority 1: pasteboard contains URL type
        if accessController.hasURLType(),
           let urlString = accessController.safeReadURL() {
            let plainText = accessController.safeReadPlainText()
            return normalizer.makeURLEntry(
                urlString: urlString,
                plainText: plainText,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )
        }

        // Priority 2: pasteboard contains file URL type
        if accessController.hasFileURLType(),
           let fileURLs = accessController.safeReadFileURLs(), !fileURLs.isEmpty {
            return normalizer.makeFileReferenceEntry(
                fileURLStrings: fileURLs,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )
        }

        // Priority 3: plain text — detect if it's a URL
        guard accessController.hasReadableText(),
              let text = accessController.safeReadPlainText() else {
            return nil
        }

        // Check if the text is a valid URL
        if let detectedURL = PasteboardReader.detectURL(in: text) {
            return normalizer.makeURLEntry(
                urlString: detectedURL,
                plainText: text,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )
        }

        // Plain text
        return normalizer.makeTextEntry(
            text: text,
            source: source,
            markers: markers,
            changeCount: lastChangeCount
        )
    }

    // MARK: - Self-Write Suppression

    /// Whether self-write suppression is currently active.
    /// Used to prevent the monitor from re-capturing its own copy-back writes.
    var isSelfWriteSuppressed: Bool {
        guard let until = selfWriteUntil else { return false }
        return Date() < until
    }

    /// Called before the app writes to the pasteboard (copy-back).
    /// Sets a suppression window so the monitor doesn't capture its own write.
    func armSelfWriteSuppression() {
        selfWriteUntil = Date().addingTimeInterval(0.5)
        lastChangeCount = accessController.currentChangeCount
    }

    /// Suppress capture for a specific changeCount.
    /// Called right after PasteboardWriter writes, using the returned changeCount.
    /// This is more precise than the time-window approach because it targets
    /// the exact pasteboard revision produced by our own write.
    func suppressChangeCount(_ count: Int) {
        suppressedChangeCounts.insert(count)
        lastChangeCount = count
    }

    /// Whether a specific changeCount is currently suppressed.
    var isSuppressedChangeCount: Bool {
        !suppressedChangeCounts.isEmpty
    }
}
