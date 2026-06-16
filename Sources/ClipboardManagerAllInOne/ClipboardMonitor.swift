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

    /// Read a ClipboardEntry from the pasteboard.
    ///
    /// Reads all available content types (file URLs, URL, image, PDF, RTF, HTML,
    /// plain text), then delegates to ClipboardCapturePlanner for priority ordering.
    /// This makes capture priority testable in isolation.
    ///
    /// Priority (via ClipboardCapturePlanner):
    /// 1. fileReference if explicit file URLs exist
    /// 2. url if pasteboard URL type
    /// 3. image if known image data exists and is within session cap
    /// 4. pdf if known PDF data exists and is within session cap
    /// 5. richText if RTF data present with extractable plain text
    /// 6. html if HTML data present with extractable plain text
    /// 7. url if plain text detected as URL
    /// 8. plainText
    /// 9. none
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
