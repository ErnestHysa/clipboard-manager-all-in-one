import AppKit
import Foundation

/// Monitors NSPasteboard.general for changes by polling changeCount.
///
/// Polls every 0.5 seconds on the main actor with a 0.1s tolerance to allow
/// the OS to coalesce timer firings and reduce energy impact. When a change
/// is detected:
/// 1. Checks paused state (cheapest check, before any pasteboard access)
/// 2. Snapshots frontmost app immediately
/// 3. Checks self-write suppression
/// 4. Debounces content reads by 120ms
/// 5. Reads text, URLs, and file references (Phase 9)
/// 6. Normalizes and deduplicates
/// 7. Calls onCapture callback
///
/// When paused via `setPaused(true)`, the poll timer is fully invalidated
/// so the app consumes zero CPU on the polling path. `setPaused(false)`
/// recreates the timer and resyncs `lastChangeCount`.
///
/// All NSPasteboard access happens on the main actor.
@MainActor
final class ClipboardMonitor {

    /// Polling interval in seconds.
    static let pollInterval: TimeInterval = 0.5

    /// Tolerance added to the poll timer to let the OS coalesce wakeups.
    static let pollTolerance: TimeInterval = 0.1

    private let accessController: PasteboardAccessController
    private let normalizer = ClipboardNormalizer()
    private let settings: SettingsManager
    private let capturePolicy: CapturePolicy

    private var pollTimer: Timer?
    private var debounceTimer: Timer?

    private var lastChangeCount: Int
    private var selfWriteUntil: Date?
    private var suppressedChangeCounts: Set<Int> = []
    private var pendingSource: ClipboardSource?
    private var pendingMarkers: PasteboardMarkers?

    /// Whether polling is explicitly paused. When true, the poll timer is
    /// invalidated so no CPU is spent on idle polling.
    private var isPollingPaused: Bool = false

    /// Called when a new entry is captured. The coordinator stores it.
    var onCapture: ((ClipboardEntry) -> Void)?

    /// Called (non-fatally) when a change is skipped because the source app
    /// is excluded. Useful for diagnostics and UI feedback.
    var onSkippedExcluded: ((String) -> Void)?

    /// The content hash of the most recently captured entry, used only for
    /// sequential deduplication.
    ///
    /// **Phase 19 — memory polish.** Previously this was a full
    /// `ClipboardEntry?`, which pinned up to 25 MB of image/PDF payload bytes
    /// (`ClipboardEntry.items[*].representations[*].storage == .data(...)`) in
    /// memory for the monitor's lifetime. The monitor only ever reads the
    /// entry's `contentHash` (see `DeduplicationEngine.isDuplicate`), so a
    /// 64-char hex string is sufficient and lets the heavy `Data` be released
    /// the moment the entry is handed to the store and displayed.
    private(set) var lastCaptureHash: String?

    /// Backstop setter used by `AppCoordinator` to keep the dedup window in
    /// sync with the session head (e.g. after a clear or a row deletion).
    /// Accepts an entry but stores only its hash — never the payload.
    func setMostRecent(forDedup entry: ClipboardEntry?) {
        lastCaptureHash = entry?.contentHash
    }

    /// Clears the dedup hash (e.g. on session clear / Clear All Data).
    func clearMostRecentForDedup() {
        lastCaptureHash = nil
    }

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
        guard !isPollingPaused else { return }
        lastChangeCount = accessController.currentChangeCount

        let timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.poll()
            }
        }
        timer.tolerance = Self.pollTolerance
        pollTimer = timer
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        debounceTimer?.invalidate()
        debounceTimer = nil
    }

    // MARK: - Pause / Resume

    /// Whether the poll timer is currently active.
    var isPolling: Bool { pollTimer != nil }

    /// Pause or resume pasteboard polling.
    ///
    /// When paused, the poll timer is fully invalidated so the app consumes
    /// zero CPU on the polling path. On resume, `lastChangeCount` is resynced
    /// to the current pasteboard state and the timer is recreated.
    ///
    /// This is distinct from `stop()` which also clears the debounce timer
    /// and pending state — `setPaused` only controls the poll timer lifecycle.
    func setPaused(_ paused: Bool) {
        isPollingPaused = paused
        if paused {
            pollTimer?.invalidate()
            pollTimer = nil
        } else {
            start()
        }
    }

    // MARK: - Polling

    private func poll() {
        // Cheapest check first: if settings say paused, bail before any
        // pasteboard access. This is a safety net — setPaused should have
        // already stopped the timer, but this guards against races.
        guard !settings.isPaused else { return }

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

        // Deduplicate against the most recent capture by content hash only.
        // `lastCaptureHash` is a 64-char string, so no payload bytes are
        // retained here even for 25 MB image/PDF entries (Phase 19).
        if lastCaptureHash == entry.contentHash {
            return
        }

        lastCaptureHash = entry.contentHash
        onCapture?(entry)
    }

    /// Read a ClipboardEntry from the pasteboard.
    ///
    /// Reads all available content types (file URLs, URL, image, PDF, RTF, HTML,
    /// plain text), then delegates to ClipboardCapturePlanner for priority ordering.
    /// This makes capture priority testable in isolation.
    ///
    /// Priority (via ClipboardCapturePlanner):
    /// 1. fileReference if explicit file URLs exist
    /// 2. image if known image data exists and is within session cap
    /// 3. pdf if known PDF data exists and is within session cap
    /// 4. url if pasteboard URL type
    /// 5. richText if RTF data present with extractable plain text
    /// 6. html if HTML data present with extractable plain text
    /// 7. url if plain text detected as URL
    /// 8. plainText
    /// 9. none
    ///
    /// Note: image/pdf outrank url/RTF/HTML/text so that browser image
    /// copies (mixed payload of image bytes + source URL + text path) are
    /// captured as images, not as the throwaway text representation.
    private func readEntry(source: ClipboardSource, markers: PasteboardMarkers) -> ClipboardEntry? {
        // Read all available content types without priority filtering
        let fileURLs = accessController.safeReadFileURLs()
        let urlString = accessController.safeReadURL()

        // Only read image data if image type is detected (avoid unnecessary
        // large data reads when no image is present).
        let imageResult: ImageReadResult?
        if accessController.hasImageType() {
            imageResult = accessController.safeReadImage()
        } else {
            imageResult = nil
        }

        // Only read PDF data if PDF type is detected (avoid unnecessary
        // large data reads when no PDF is present).
        let pdfResult: PDFReadResult?
        if accessController.hasPDFType() {
            pdfResult = accessController.safeReadPDF()
        } else {
            pdfResult = nil
        }

        let rtfData = accessController.safeReadRTF()
        let htmlData = accessController.safeReadHTML()
        let plainText = accessController.safeReadPlainText()

        // Delegate priority decision to the pure planner
        let candidate = ClipboardCapturePlanner.chooseCandidate(
            fileURLs: fileURLs,
            url: urlString,
            imageData: imageResult?.data,
            imageUTI: imageResult?.uti,
            pdfData: pdfResult?.data,
            rtfData: rtfData,
            htmlData: htmlData,
            plainText: plainText
        )

        switch candidate {
        case .fileReference(let urls):
            return normalizer.makeFileReferenceEntry(
                fileURLStrings: urls,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .url(let url):
            return normalizer.makeURLEntry(
                urlString: url,
                plainText: plainText,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .image(let data, let uti):
            return normalizer.makeImageEntry(
                imageData: data,
                uti: uti,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .pdf(let data):
            return normalizer.makePDFEntry(
                pdfData: data,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .richText(let rtf, let text, let html):
            return normalizer.makeRichTextEntry(
                rtfData: rtf,
                plainText: text,
                htmlData: html,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .html(let html, let text):
            return normalizer.makeHTMLEntry(
                htmlData: html,
                plainText: text,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .plainText(let text):
            return normalizer.makeTextEntry(
                text: text,
                source: source,
                markers: markers,
                changeCount: lastChangeCount
            )

        case .none:
            return nil
        }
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
