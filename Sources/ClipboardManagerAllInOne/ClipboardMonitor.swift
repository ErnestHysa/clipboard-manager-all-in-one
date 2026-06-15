import AppKit
import Foundation

/// Monitors NSPasteboard.general for changes by polling changeCount.
///
/// Polls every 0.5 seconds on the main actor. When a change is detected:
/// 1. Snapshots frontmost app immediately
/// 2. Checks self-write suppression and paused state
/// 3. Debounces content reads by 120ms
/// 4. Reads text only (MVP)
/// 5. Normalizes and deduplicates
/// 6. Calls onCapture callback
///
/// All NSPasteboard access happens on the main actor.
@MainActor
final class ClipboardMonitor {

    private let reader: PasteboardReader
    private let normalizer = ClipboardNormalizer()
    private let deduplicationEngine = DeduplicationEngine()
    private let settings: SettingsManager

    private var pollTimer: Timer?
    private var debounceTimer: Timer?

    private var lastChangeCount: Int
    private var selfWriteUntil: Date?
    private var pendingSource: ClipboardSource?
    private var pendingMarkers: PasteboardMarkers?

    /// Called when a new entry is captured. The coordinator stores it.
    var onCapture: ((ClipboardEntry) -> Void)?

    /// Most recent captured entry, used for deduplication.
    var mostRecentEntry: ClipboardEntry?

    init(reader: PasteboardReader = PasteboardReader(), settings: SettingsManager) {
        self.reader = reader
        self.settings = settings
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    // MARK: - Lifecycle

    func start() {
        guard pollTimer == nil else { return }
        lastChangeCount = NSPasteboard.general.changeCount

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
        let currentCount = NSPasteboard.general.changeCount

        guard currentCount != lastChangeCount else { return }

        // Update before any early returns so we don't keep re-triggering
        lastChangeCount = currentCount

        // Snapshot frontmost app immediately at change detection time
        let markers = reader.inspectMarkers()
        pendingMarkers = markers
        pendingSource = ClipboardNormalizer.sourceFromFrontmostApp(markers: markers)

        // Self-write suppression: skip capture of our own copy-back writes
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

        // Read text only for MVP
        guard reader.hasReadableText(),
              let text = reader.readPlainText() else {
            return
        }

        // Deduplicate against most recent entry
        if deduplicationEngine.isDuplicate(text: text, recentEntry: mostRecentEntry) {
            return
        }

        // Build entry
        let entry = normalizer.makeTextEntry(
            text: text,
            source: source,
            markers: markers,
            changeCount: lastChangeCount
        )

        mostRecentEntry = entry
        onCapture?(entry)
    }

    // MARK: - Self-Write Suppression

    /// Called before the app writes to the pasteboard (copy-back).
    /// Sets a suppression window so the monitor doesn't capture its own write.
    func armSelfWriteSuppression() {
        selfWriteUntil = Date().addingTimeInterval(0.5)
        lastChangeCount = NSPasteboard.general.changeCount
    }
}
