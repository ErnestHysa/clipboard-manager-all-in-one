import Combine
import Foundation
import AppKit

/// AppCoordinator is the central controller that wires up and owns all
/// subsystems (menu bar, monitor, stores, panel, shortcut, onboarding,
/// exclusions).
@MainActor
final class AppCoordinator {

    private let settings = SettingsManager.shared
    private let privacy = PrivacyReminderManager()
    private var menuBarController: MenuBarController?
    private var clipboardMonitor: ClipboardMonitor?
    private(set) var sessionStore: SessionHistoryStore!
    private(set) var savedStore: SavedHistoryStore!
    private var shortcutManager: ShortcutManager?
    private var panelController: FloatingPanelController?
    private var pasteController: PasteController?
    private var onboardingController: OnboardingWindowController?
    private var excludedAppsController: ExcludedAppsWindowController?
    private var savedHistoryController: SavedHistoryWindowController?
    private var preferencesController: PreferencesWindowController?
    private var activeAppTracker: ActiveApplicationTracker?

    /// The app that was frontmost before the Quick Switcher appeared.
    /// Captured when the global hotkey fires. Nil when opened from the menu bar,
    /// which forces paste-back to fall back to copy-only.
    private(set) var previousApp: NSRunningApplication?

    // Cancellables for observing store changes
    private var sessionObserver: AnyCancellable?
    private var savedObserver: AnyCancellable?
    private var appActivationObserver: NSObjectProtocol?

    init() {}

    func start() {
        setupSavedStore()
        setupSessionStore()
        setupMenuBar()
        setupPreferencesActions()
        setupClipboardMonitor()
        setupShortcut()
        setupPanel()
        setupActiveAppTracker()
        setupAppActivationObserver()

        if privacy.privacyReminderAcknowledged {
            // Returning user — start capture immediately.
            startCapture()
        } else {
            // First launch (or reset) — show onboarding before any capture.
            showOnboarding()
        }
    }

    func stop() {
        clipboardMonitor?.stop()
        shortcutManager?.cleanup()
        activeAppTracker?.stop()
        if let observer = appActivationObserver {
            NotificationCenter.default.removeObserver(observer)
            appActivationObserver = nil
        }
    }

    // MARK: - Setup

    private func setupSavedStore() {
        let store = SavedHistoryStore.makeDefault()
        self.savedStore = store

        savedObserver = store.$savedCount
            .receive(on: RunLoop.main)
            .sink { [weak self] count in
                self?.menuBarController?.updateSavedCount(count)
                self?.updateMenuBarStorageStatus()
            }
    }

    private func setupSessionStore() {
        let store = SessionHistoryStore(limit: settings.sessionHistoryLimit)
        self.sessionStore = store

        // Reconcile session saved markers: mark rows whose content is already
        // saved, and clear orphaned markers for records that no longer exist.
        store.reconcileAllSavedState(against: savedStore)

        sessionObserver = store.$entries
            .receive(on: RunLoop.main)
            .sink { [weak self] entries in
                self?.menuBarController?.updateSessionCount(entries.count)
                // Keep the monitor's dedup window in sync with the session head.
                // Stores only the content hash (Phase 19) — no payload retained.
                self?.clipboardMonitor?.setMostRecent(forDedup: entries.first)
            }
    }

    private func setupMenuBar() {
        let controller = MenuBarController(settings: settings, privacy: privacy)
        controller.onOpenHistory = { [weak self] in
            // Menu-opened: no reliable previous app for direct paste.
            self?.previousApp = nil
            self?.openHistory()
        }
        controller.onTogglePause = { [weak self] in
            self?.handlePauseToggle()
        }
        controller.onTogglePasteMode = { [weak self] in
            self?.handlePasteModeToggle()
        }
        controller.onEnableAutomaticPaste = {
            AccessibilityPermissionController.openAccessibilitySettings()
        }
        controller.onRefreshAccessibilityStatus = { [weak self] in
            // The menu bar just needs to re-render with the live trust
            // state. We also push the new value to the Preferences view
            // model in case the window is open.
            self?.menuBarController?.refreshPasteModeMenu()
            self?.preferencesController?.refreshAccessibilityStatus()
        }
        controller.onClearSession = { [weak self] in
            self?.clearSession()
        }
        controller.onCompleteSetup = { [weak self] in
            self?.showOnboarding()
        }
        controller.onOpenPrivacyNotice = { [weak self] in
            self?.showPrivacyNotice()
        }
        controller.onManageExcludedApps = { [weak self] in
            self?.showExcludedAppsWindow()
        }
        controller.onToggleExcludeCurrentApp = { [weak self] in
            self?.toggleExcludeCurrentApp()
        }
        controller.onOpenSavedHistory = { [weak self] in
            self?.showSavedHistory(query: nil)
        }
        controller.onClearSavedHistory = { [weak self] in
            self?.clearSavedHistory()
        }
        controller.onClearAllData = { [weak self] in
            self?.clearAllData()
        }
        controller.onOpenPreferences = { [weak self] in
            self?.showPreferences()
        }
        controller.onOpenStorageDiagnostics = { [weak self] in
            self?.showPreferences()
        }
        controller.onQuit = {
            NSApp.terminate(nil)
        }
        controller.updateSessionCount(0)
        controller.updateSavedCount(savedStore.savedCount)
        controller.updateSavedAvailability(savedStore.isAvailable)
        controller.refreshPasteModeMenu()
        updateMenuBarStorageStatus()
        self.menuBarController = controller
    }

    // MARK: - Preferences (Phase 7)

    /// Install the bridge closures that `PreferencesWindowController` invokes.
    /// Routing through `AppPreferencesActions` lets the preferences view model
    /// trigger coordinator-owned actions (clear session/saved/all-data, open
    /// windows) without holding a reference to the coordinator — keeping the
    /// controller testable in isolation and avoiding retain cycles.
    private func setupPreferencesActions() {
        let actions = AppPreferencesActions.shared
        actions.clearSession = { [weak self] in self?.clearSession() }
        actions.clearSavedHistory = { [weak self] in self?.clearSavedHistory() }
        actions.clearAllData = { [weak self] in self?.clearAllData() }
        actions.openSavedHistory = { [weak self] in self?.showSavedHistory(query: nil) }
        actions.openPrivacyNotice = { [weak self] in self?.showPrivacyNotice() }
        actions.manageExcludedApps = { [weak self] in self?.showExcludedAppsWindow() }
        actions.pasteModeChanged = { [weak self] in self?.menuBarController?.refreshPasteModeMenu() }
        actions.capturingChanged = { [weak self] in self?.menuBarController?.refreshPauseLabel() }
        actions.setGlobalShortcut = { [weak self] candidate in self?.updateGlobalShortcut(candidate) }
        actions.resetGlobalShortcut = { [weak self] in self?.resetGlobalShortcutToDefault() }

        // Phase 15: Storage dashboard actions
        actions.refreshStorage = { [weak self] in self?.preferencesController?.refreshStorageDashboard() }
        actions.cleanUpOrphanBlobs = { [weak self] in self?.cleanUpOrphanBlobs() }
        actions.copyDiagnosticReport = { [weak self] in self?.copyDiagnosticReport() }
        actions.revealStorage = { [weak self] in self?.revealStorageInFinder() }
    }

    /// Show the Preferences window. Brings the existing window forward if open.
    private func showPreferences() {
        if preferencesController == nil {
            preferencesController = PreferencesWindowController(
                settings: settings,
                savedStore: savedStore
            )
        }
        preferencesController?.show(sessionItemCount: sessionStore.count)
    }

    /// Creates the ClipboardMonitor and wires its capture callback, but does
    /// NOT start polling. Polling is gated on privacy acknowledgement.
    private func setupClipboardMonitor() {
        let monitor = ClipboardMonitor(settings: settings)
        monitor.onCapture = { [weak self] entry in
            self?.handleCapture(entry)
        }
        monitor.onSkippedExcluded = { label in
            #if DEBUG
            print("[ClipboardMonitor] Excluded: \(label)")
            #endif
        }
        self.clipboardMonitor = monitor
    }

    private func setupShortcut() {
        let manager = ShortcutManager()
        manager.onTrigger = { [weak self] in
            self?.capturePreviousAppBeforeShowingSwitcher()
            self?.openHistory()
        }

        // Register the persisted shortcut (or default if none).
        let shortcut = settings.globalShortcut
        manager.register(shortcut)
        self.shortcutManager = manager

        // Keep the menu in sync with the current shortcut.
        menuBarController?.updateShortcut(shortcut)
        menuBarController?.updateShortcutStatus(available: manager.isRegistered)

        if let error = manager.lastError {
            print("[ShortcutManager] \(error)")
        }
    }

    // MARK: - Shortcut Update (Phase 8C)

    /// Attempt to change the global shortcut.
    ///
    /// Flow:
    /// 1. Validate the candidate.
    /// 2. If valid or warning, try to register via Carbon.
    /// 3. On success, persist and update UI.
    /// 4. On failure, keep the old shortcut and return the error.
    ///
    /// - Parameter candidate: The new shortcut definition.
    /// - Returns: `nil` on success, or an error message on failure.
    @discardableResult
    func updateGlobalShortcut(_ candidate: ShortcutDefinition) -> String? {
        guard let manager = shortcutManager else {
            return "Shortcut manager is not available."
        }

        // Persist the candidate regardless of Carbon outcome so the UI
        // can display what the user tried to set.
        settings.globalShortcut = candidate

        // Attempt registration.
        let ok = manager.register(candidate)

        if ok {
            // Success — persist + update menus.
            menuBarController?.updateShortcut(candidate)
            menuBarController?.updateShortcutStatus(available: true)
            return nil
        } else {
            // Registration failed — restore the old shortcut.
            let fallback = manager.currentShortcut ?? .defaultQuickSwitcher
            if fallback != candidate {
                // Only re-register the fallback if it differs from the failed
                // candidate (Carbon may have already cleaned up).
                _ = manager.register(fallback)
                settings.globalShortcut = fallback
            }
            menuBarController?.updateShortcut(fallback)
            menuBarController?.updateShortcutStatus(available: manager.isRegistered)
            return manager.lastError ?? "Shortcut could not be registered."
        }
    }

    /// Reset the global shortcut to the default Cmd+Shift+V.
    func resetGlobalShortcutToDefault() {
        let fallback = ShortcutDefinition.defaultQuickSwitcher
        if shortcutManager?.register(fallback) == true {
            settings.globalShortcut = fallback
        } else {
            // If even the default fails, still persist it so the UI shows it.
            settings.globalShortcut = fallback
        }
        menuBarController?.updateShortcut(fallback)
        menuBarController?.updateShortcutStatus(
            available: shortcutManager?.isRegistered ?? false
        )
    }

    private func setupPanel() {
        let controller = FloatingPanelController(coordinator: self)
        self.panelController = controller

        let paste = PasteController(
            settings: settings,
            monitor: clipboardMonitor!,
            writer: PasteboardWriter(),
            panelController: controller
        )
        self.pasteController = paste
    }

    private func setupActiveAppTracker() {
        let tracker = ActiveApplicationTracker()
        tracker.start()
        self.activeAppTracker = tracker
        refreshExcludeMenuItem()
    }

    /// When the app comes to the front (the user clicked the menu bar icon
    /// or returned from System Settings), refresh any UI that displays live
    /// Accessibility state. This is the canonical "trust changed, redraw"
    /// path. Trust is read live — we do not cache.
    private func setupAppActivationObserver() {
        if let observer = appActivationObserver {
            NotificationCenter.default.removeObserver(observer)
            appActivationObserver = nil
        }
        appActivationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.menuBarController?.refreshPasteModeMenu()
                self?.preferencesController?.refreshAccessibilityStatus()
            }
        }
    }

    // MARK: - Onboarding / Privacy

    private func showOnboarding() {
        let controller = OnboardingWindowController()
        controller.onAcknowledge = { [weak self] in
            self?.completeOnboarding()
        }
        controller.onQuit = {
            NSApp.terminate(nil)
        }
        self.onboardingController = controller
        controller.show(alreadyAcknowledged: false)
    }

    private func showPrivacyNotice() {
        let controller = OnboardingWindowController()
        controller.show(alreadyAcknowledged: true)
        self.onboardingController = controller
    }

    /// Called when the user acknowledges the privacy notice for the first time.
    private func completeOnboarding() {
        privacy.acknowledge()
        startCapture()
    }

    /// Start clipboard polling. Idempotent — safe to call once after onboarding.
    private func startCapture() {
        clipboardMonitor?.start()
    }

    // MARK: - Exclusions

    private func showExcludedAppsWindow() {
        let controller = ExcludedAppsWindowController(settings: settings)
        controller.onExclusionsChanged = { [weak self] in
            self?.refreshExcludeMenuItem()
        }
        self.excludedAppsController = controller
        controller.show()
    }

    private func toggleExcludeCurrentApp() {
        guard let app = activeAppTracker?.lastExternalApp,
              let bundleId = app.bundleIdentifier, !bundleId.isEmpty else {
            return
        }

        if settings.isExcluded(bundleId) {
            settings.removeExcludedApp(bundleIdentifier: bundleId)
        } else {
            settings.addExcludedApp(bundleIdentifier: bundleId)
        }
        refreshExcludeMenuItem()
    }

    /// Push the current last-external-app snapshot into the menu controller.
    private func refreshExcludeMenuItem() {
        let app = activeAppTracker?.lastExternalApp
        let isExcluded: Bool
        if let id = app?.bundleIdentifier {
            isExcluded = settings.isExcluded(id)
        } else {
            isExcluded = false
        }
        menuBarController?.updateLastExternalApp(
            name: app?.localizedName,
            bundleId: app?.bundleIdentifier,
            isExcluded: isExcluded
        )
    }

    // MARK: - Actions

    private func openHistory() {
        panelController?.showPanel()
    }

    private func handlePauseToggle() {
        clipboardMonitor?.setPaused(settings.isPaused)
    }

    // MARK: - Paste Mode

    private func handlePasteModeToggle() {
        switch settings.pasteMode {
        case .copyOnly:
            settings.pasteMode = .pasteDirectly
            if !AccessibilityPermissionController.isTrusted() {
                // Trigger the system AX prompt once. Non-blocking — the user
                // grants permission in System Settings at their own pace.
                AccessibilityPermissionController.requestPromptIfNeeded()
            }
        case .pasteDirectly:
            settings.pasteMode = .copyOnly
        }
        menuBarController?.refreshPasteModeMenu()
    }

    // MARK: - Previous App Capture

    /// Capture the frontmost app before showing the Quick Switcher.
    /// If the frontmost app is us (the menu bar accessory), set nil so
    /// paste-back falls back to copy-only safely.
    private func capturePreviousAppBeforeShowingSwitcher() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        let ourPID = NSRunningApplication.current.processIdentifier

        if frontmost?.processIdentifier == ourPID {
            previousApp = nil
        } else {
            previousApp = frontmost
        }
    }

    private func clearSession() {
        let count = sessionStore.count
        let alert = NSAlert()
        alert.messageText = "Clear Current Session"
        if count > 0 {
            alert.informativeText = "Remove all \(count) items from the current session? This cannot be undone."
        } else {
            alert.informativeText = "The session is already empty."
        }
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            performClearSession()
        }
    }

    private func performClearSession() {
        sessionStore.clear()
        clipboardMonitor?.clearMostRecentForDedup()
    }

    // MARK: - Saved History (Phase 6)

    /// Toggle the saved state of a session entry. Called from the Quick Switcher.
    /// Returns a short feedback message for the UI.
    @discardableResult
    func toggleSave(_ entry: ClipboardEntry) -> String {
        guard savedStore.isAvailable else {
            return "Saved History is unavailable"
        }

        let result: String
        if entry.savedEntryID != nil {
            // Unsave
            do {
                try savedStore.deleteByContentHash(entry.contentHash)
                sessionStore.markUnsaved(contentHash: entry.contentHash)
                result = "Removed from Saved"
            } catch {
                result = "Could not remove from Saved"
            }
        } else {
            // Save
            do {
                let saved = try savedStore.save(entry)
                sessionStore.markSaved(contentHash: entry.contentHash, savedEntryID: saved.id)
                result = "Saved"
            } catch {
                result = "Could not save"
            }
        }
        updateMenuBarStorageStatus()
        return result
    }

    /// Remove the persistent saved record for a session entry, if one exists.
    /// Used by the context menu "Remove from Saved History" item. Does NOT
    /// perform a primary action and does NOT close the panel.
    @discardableResult
    func removeSaved(_ entry: ClipboardEntry) -> String {
        guard savedStore.isAvailable else {
            return "Saved History is unavailable"
        }
        guard entry.savedEntryID != nil else {
            return "Not in Saved History"
        }
        do {
            try savedStore.deleteByContentHash(entry.contentHash)
            sessionStore.markUnsaved(contentHash: entry.contentHash)
            updateMenuBarStorageStatus()
            return "Removed from Saved"
        } catch {
            return "Could not remove from Saved"
        }
    }

    /// Remove a session entry from the in-memory session. Does NOT delete
    /// any saved record — the saved copy (if any) survives in Saved History.
    /// Used by the row context menu's "Delete from Current Session" item.
    func deleteEntryFromSession(_ entry: ClipboardEntry) {
        sessionStore.removeEntry(id: entry.id)
        // Re-seed the monitor's dedup hash from the new session head. The
        // monitor no longer holds an entry (Phase 19), so the head's hash is
        // the correct thing to dedup against after a deletion.
        clipboardMonitor?.setMostRecent(forDedup: sessionStore.entries.first)
    }

    func showSavedHistory(query: String?) {
        let controller = SavedHistoryWindowController(
            savedStore: savedStore,
            sessionStore: sessionStore,
            settings: settings
        )
        controller.show(initialQuery: query)
        self.savedHistoryController = controller
    }

    private func clearSavedHistory() {
        guard savedStore.isAvailable else { return }

        let count = savedStore.savedCount
        let alert = NSAlert()
        alert.messageText = "Clear Saved History"
        if count > 0 {
            alert.informativeText = "Delete all \(count) saved items? This cannot be undone."
        } else {
            alert.informativeText = "Saved History is already empty."
        }
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Delete All")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            do {
                try savedStore.clearAll()
                sessionStore.clearAllSavedMarkers()
                updateMenuBarStorageStatus()
            } catch {
                #if DEBUG
                print("[AppCoordinator] Failed to clear saved history: \(error)")
                #endif
            }
        }
    }

    // MARK: - Menu Bar Storage Status

    /// Update the menu bar storage line with the current blob + store size.
    private func updateMenuBarStorageStatus() {
        guard savedStore.isAvailable else {
            menuBarController?.updateStorageStatus("")
            return
        }
        let status = StorageInspector.currentStatus()
        menuBarController?.updateStorageStatus(status.formattedTotalStorageSize)
    }

    private func handleCapture(_ entry: ClipboardEntry) {
        sessionStore.add(entry)

        #if DEBUG
        print("[ClipboardMonitor] Captured: \(entry.preview.title) (\(sessionStore.count) items)")
        #endif
    }

    // MARK: - Clear All Data (Phase 6.5)

    // MARK: - Phase 15: Storage Dashboard

    /// Clean up orphan blobs with user confirmation.
    private func cleanUpOrphanBlobs() {
        guard savedStore.isAvailable else { return }

        let entries = (try? savedStore.fetchAll()) ?? []
        let blobURL = AppDirectories.shared.savedBlobsURL
        let report = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobURL)

        guard !report.orphanBlobPaths.isEmpty else {
            // No orphans — nothing to do.
            return
        }

        let formattedSize = StorageInspector.formatBytes(report.orphanBytes)
        let alert = NSAlert()
        alert.messageText = "Clean Up Orphan Blobs"
        alert.informativeText = """
            Found \(report.orphanBlobPaths.count) unused blob file\(report.orphanBlobPaths.count == 1 ? "" : "s") \(report.orphanBlobPaths.count == 1 ? "not" : "not") referenced by any saved item, using \(formattedSize).

            These files will be permanently deleted. This cannot be undone.

            No saved items will be affected.
            """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Clean Up")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            let result = BlobIntegrityAuditor.deleteOrphanBlobs(
                report: report,
                blobsDirectoryURL: blobURL
            )
            #if DEBUG
            print("[AppCoordinator] Orphan cleanup: deleted \(result.deletedCount), freed \(StorageInspector.formatBytes(result.deletedBytes)), failed \(result.failedPaths.count)")
            #endif
            // Refresh storage dashboard after cleanup.
            preferencesController?.refreshStorageDashboard()
            updateMenuBarStorageStatus()
        }
    }

    /// Copy the storage diagnostic report to the clipboard.
    private func copyDiagnosticReport() {
        let entries = (try? savedStore.fetchAll()) ?? []
        let blobURL = AppDirectories.shared.savedBlobsURL
        let integrity = BlobIntegrityAuditor.audit(entries: entries, blobsDirectoryURL: blobURL)
        let snapshot = StorageInspector.breakdown(
            entries: entries,
            integrity: integrity,
            applicationSupportURL: AppDirectories.shared.applicationSupportURL,
            warningBytes: settings.savedBlobWarningBytes,
            criticalBytes: settings.savedBlobCriticalBytes
        )
        let reportText = storageDiagnosticReportText(snapshot: snapshot, integrity: integrity)

        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(reportText, forType: .string)

        #if DEBUG
        print("[AppCoordinator] Storage diagnostic report copied to clipboard.")
        #endif
    }

    /// Reveal the Application Support directory in Finder.
    private func revealStorageInFinder() {
        let url = AppDirectories.shared.applicationSupportURL
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Generate a user-copyable storage diagnostic report.
    private func storageDiagnosticReportText(
        snapshot: StorageBreakdownSnapshot,
        integrity: BlobIntegrityReport
    ) -> String {
        var lines: [String] = []
        lines.append("=== Clipboard Manager — Storage Diagnostic Report ===")
        lines.append("Generated: \(integrity.checkedAt.formatted())")
        lines.append("")

        // App info
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            lines.append("App version: \(version)")
        }
        if let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
            lines.append("Build number: \(build)")
        }
        lines.append("")

        // Storage paths
        lines.append("Storage paths:")
        lines.append("  Application Support: \(AppDirectories.shared.applicationSupportURL.path)")
        lines.append("  Blobs directory: \(AppDirectories.shared.savedBlobsURL.path)")
        lines.append("")

        // Item counts
        lines.append("Saved items:")
        lines.append("  Total: \(snapshot.savedItemCount)")
        lines.append("  Text/URL/RTF/HTML: \(snapshot.savedTextLikeCount)")
        lines.append("  Images: \(snapshot.savedImageCount)")
        lines.append("  PDFs: \(snapshot.savedPDFCount)")
        lines.append("")

        // Size breakdown
        lines.append("Storage breakdown:")
        lines.append("  Metadata store: \(snapshot.formattedSwiftDataStore)")
        lines.append("  Image blobs: \(snapshot.formattedImageBlobs)")
        lines.append("  PDF blobs: \(snapshot.formattedPDFBlobs)")
        if snapshot.savedImageCount > 0 || snapshot.savedPDFCount > 0 {
            lines.append("  Thumbnails: \(snapshot.formattedThumbnails)")
        }
        lines.append("  Total on disk: \(snapshot.formattedTotal)")
        lines.append("")

        // Integrity
        lines.append("Blob integrity:")
        lines.append("  Referenced blobs: \(integrity.referencedBlobPaths.count)")
        lines.append("  Missing blobs: \(integrity.missingBlobPaths.count)")
        lines.append("  Orphan blobs: \(integrity.orphanBlobPaths.count)")
        if !integrity.missingBlobPaths.isEmpty {
            lines.append("  Missing blob paths:")
            for path in integrity.missingBlobPaths {
                lines.append("    - \(path)")
            }
        }
        if !integrity.orphanBlobPaths.isEmpty {
            lines.append("  Orphan blob paths:")
            for path in integrity.orphanBlobPaths {
                lines.append("    - \(path)")
            }
        }
        if snapshot.orphanBlobBytes > 0 {
            lines.append("  Orphan blob size: \(snapshot.formattedOrphanBlobs)")
        }
        lines.append("")

        // Warning level
        switch snapshot.warningLevel {
        case .normal:
            lines.append("Status: Normal")
        case .warning(let msg):
            lines.append("Status: Warning — \(msg)")
        case .critical(let msg):
            lines.append("Status: Critical — \(msg)")
        }
        lines.append("")

        // Privacy notes
        lines.append("Notes:")
        lines.append("  - No secure deletion is guaranteed.")
        lines.append("  - No file contents are included in this report.")
        lines.append("  - No image/PDF data is included.")
        lines.append("  - No clipboard contents are included.")
        lines.append("  - Storage warnings are advisory only. No automatic deletion occurs.")
        lines.append("")
        lines.append("=== End of Report ===")

        return lines.joined(separator: "\n")
    }

    /// Nuclear reset: clears session, saved history, onboarding, exclusions,
    /// and settings. Stops capture until onboarding is re-acknowledged.
    private func clearAllData() {
        let alert = NSAlert()
        alert.messageText = "Clear all clipboard manager data?"
        alert.informativeText = """
            This clears the current session, saved history, onboarding \
            acknowledgement, app exclusions, and settings such as paste mode. \
            This cannot be undone.
            """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Clear All Data")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            performClearAllData()
        }
    }

    /// Perform the actual clear. Does NOT delete the SwiftData backing store
    /// files while the container is open — that would risk corruption. Records
    /// are deleted via clearAll(); the store file remains but is empty.
    private func performClearAllData() {
        // Stop capture immediately.
        clipboardMonitor?.stop()

        // Clear current session.
        sessionStore.clear()
        clipboardMonitor?.clearMostRecentForDedup()

        // Clear saved history records (if available).
        if savedStore.isAvailable {
            do {
                try savedStore.clearAll()
            } catch {
                #if DEBUG
                print("[AppCoordinator] Failed to clear saved history during Clear All Data: \(error)")
                #endif
            }
        }

        // Phase 13: Delete all blob files (best-effort).
        BlobStorageManager.deleteAllBlobs()
        sessionStore.clearAllSavedMarkers()

        // Reset onboarding / privacy acknowledgement.
        privacy.reset()

        // Reset all user-facing settings (paste mode, exclusions, paused state).
        settings.resetAllSettings()

        // Close the Saved History window if open.
        savedHistoryController?.closeWindow()
        // Close the Preferences window if open — its view model holds stale
        // counts and the destructive action has just completed.
        preferencesController?.closeWindow()

        // Refresh menu to reflect reset state.
        menuBarController?.refreshPasteModeMenu()
        menuBarController?.refreshPauseLabel()
        menuBarController?.updateSavedCount(savedStore.savedCount)
        menuBarController?.updateSessionCount(0)
        updateMenuBarStorageStatus()

        // Show onboarding again — capture will not start until acknowledged.
        showOnboarding()
    }

    // MARK: - Selection / Paste-Back (Phase 5)

    /// Called by FloatingPanelController when the user selects an item.
    /// Routes through PasteController which handles copy-only or direct paste.
    func handleSelection(_ entry: ClipboardEntry) async {
        await pasteController?.handleSelection(entry: entry, previousApp: previousApp)
    }
}
