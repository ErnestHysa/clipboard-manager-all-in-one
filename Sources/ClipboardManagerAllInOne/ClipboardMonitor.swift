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

    #if DEBUG
    /// **Phase 3 — Strict Capture Protocol audit.** Records the result of the
    /// last capture-cycle changeCount tripwire so tests can assert that the
    /// capture path did not mutate the pasteboard. Production builds omit this
    /// entirely; the tripwire itself is DEBUG-only.
    private(set) var lastCaptureWriteAudit: CaptureWriteAudit?
    #endif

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

        // ⚠️ FORENSIC INSTRUMENTATION (Phase 1).
        // Snapshot the pasteboard the INSTANT a change is detected and BEFORE
        // this app reads/captures anything. This captures "what the source app
        // (e.g. Chrome) actually put on the pasteboard" — the ground-truth
        // pre-processing state. DEBUG-gated so it never runs in release; read
        // paths only, so it cannot itself be the write we are hunting.
        #if DEBUG
        PasteboardForensicLogger.snapshot(
            phase: .preCapture,
            changeCount: currentCount
        )
        #endif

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

        // ⚠️ STRICT CAPTURE PROTOCOL — Phase 3 tripwire.
        //
        // The capture path MUST be read-only. The only legitimate write to the
        // pasteboard happens during a user-initiated Paste (Cmd+V), routed
        // through PasteController → PasteboardWriter. If anything inside
        // `readEntry(...)` / `onCapture(...)` mutates the pasteboard, that is
        // exactly the "Secondary Overwrite" Heisenbug: the browser's image
        // payload gets clobbered by our own capture logic.
        //
        // We snapshot changeCount before the read and assert it is identical
        // afterward. A changeCount delta here is a hard failure in DEBUG — it
        // names the bug at the moment it happens instead of letting it manifest
        // downstream as "the target app received plain text". The recorded
        // `lastCaptureWriteAudit` lets tests assert the tripwire behavior in
        // isolation.
        let changeCountBeforeRead = accessController.currentChangeCount

        // Phase 9: capture priority is URL > file Url > plain text with URL detection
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

        // ⚠️ STRICT CAPTURE PROTOCOL — Phase 3 tripwire (post-read half).
        //
        // After the entire capture pipeline (read + onCapture store) has run,
        // the pasteboard changeCount MUST be identical to what it was before.
        // Any delta means a capture-path component mutated the pasteboard — the
        // Secondary Overwrite. Record the audit for tests; in DEBUG, assert
        // loudly so the sabotage is named at its source.
        let changeCountAfterRead = accessController.currentChangeCount
        let captureWasReadOnly = (changeCountAfterRead == changeCountBeforeRead)
        #if DEBUG
        lastCaptureWriteAudit = CaptureWriteAudit(
            changeCountBefore: changeCountBeforeRead,
            changeCountAfter: changeCountAfterRead,
            wasReadOnly: captureWasReadOnly,
            phase: "readAndCapture"
        )
        if !captureWasReadOnly {
            // The tripwire fired. Dump the state of the pasteboard now so the
            // console shows exactly what the capture path left behind, and emit
            // a loudly-visible, structured VIOLATION log. We do NOT call
            // `assertionFailure` here so the recorded audit remains inspectable
            // by the test suite (a fatal assertion would terminate the process
            // before the test could read `lastCaptureWriteAudit`). The
            // executable guard is `testTripwire_detectsSecondaryWriteInCapturePath`.
            PasteboardForensicLogger.snapshot(
                phase: .postCapture,
                changeCount: changeCountAfterRead
            )
            print("""

            ⛔ —————————————————————————————————————————————————————————————————
            ⛔ STRICT CAPTURE PROTOCOL VIOLATION (Secondary Overwrite detected)
            ⛔ The pasteboard changeCount changed during capture:
            ⛔     before=\(changeCountBeforeRead)  after=\(changeCountAfterRead)
            ⛔ A capture-path component wrote to the pasteboard. Capture MUST be
            ⛔ read-only; only PasteController/PasteboardWriter may write, and
            ⛔ only on a user-initiated paste (Cmd+V).
            ⛔ —————————————————————————————————————————————————————————————————
            """)
        }
        #endif

        // ⚠️ FORENSIC INSTRUMENTATION (Phase 1).
        // Snapshot the pasteboard AFTER the capture pipeline has finished.
        // Capture is read-only by contract (see PasteboardForensicLogger), so
        // this snapshot should be IDENTICAL to the pre-capture one. If it is
        // NOT identical, the diff is the "Secondary Overwrite" smoking gun —
        // some code path mutated the pasteboard during a phase that must be
        // strictly read-only. DEBUG-gated.
        #if DEBUG
        PasteboardForensicLogger.snapshot(
            phase: .postCapture,
            changeCount: lastChangeCount
        )
        #endif
    }

    #if DEBUG
    /// **Strict Capture Protocol — test seam.**
    ///
    /// Drives one full capture cycle SYNCHRONOUSLY: a poll (which arms the
    /// pending source/markers and the debounce) immediately followed by the
    /// debounced `readAndCapture()`. This exists ONLY so tests can exercise
    /// the real poll→capture flow — including the Phase 3 changeCount
    /// tripwire — without depending on `Timer`/runloop scheduling, which is
    /// unreliable inside XCTest. Production never calls this; the live app
    /// always goes through the `Timer`-driven `poll()`.
    ///
    /// Call this AFTER seeding the pasteboard with a change the monitor has
    /// not yet seen (so `currentChangeCount != lastChangeCount`).
    func driveOneCaptureCycleForTesting() {
        poll()
        // If poll armed the debounce, fire the capture immediately instead of
        // waiting for the scheduled timer.
        if pendingSource != nil {
            readAndCapture()
        }
    }
    #endif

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

// MARK: - CaptureWriteAudit (Strict Capture Protocol)

/// **Phase 3 — Strict Capture Protocol audit record.**
///
/// Captures the result of the changeCount tripwire that brackets every
/// capture cycle in `ClipboardMonitor.readAndCapture`. If `wasReadOnly` is
/// false, a capture-path component mutated the pasteboard — the exact
/// "Secondary Overwrite" this audit hunts. Kept DEBUG-only so production
/// builds pay zero cost; tests read it to assert the capture path never
/// writes.
#if DEBUG
struct CaptureWriteAudit: Equatable {
    /// The pasteboard `changeCount` recorded immediately before the capture
    /// read sequence began.
    let changeCountBefore: Int
    /// The pasteboard `changeCount` recorded after the capture read sequence
    /// and the `onCapture` store callback completed.
    let changeCountAfter: Int
    /// `true` iff `changeCountAfter == changeCountBefore`. A `false` value is
    /// a Strict Capture Protocol violation — a write happened during a phase
    /// that must be read-only.
    let wasReadOnly: Bool
    /// Human-readable label of the lifecycle phase that was audited (e.g.
    /// `"readAndCapture"`).
    let phase: String
}
#endif
