import Combine
import Foundation
import AppKit

/// AppCoordinator is the central controller that wires up and owns all
/// subsystems (menu bar, monitor, stores, panel, shortcut).
@MainActor
final class AppCoordinator {

    private let settings = SettingsManager.shared
    private var menuBarController: MenuBarController?
    private var clipboardMonitor: ClipboardMonitor?
    private(set) var sessionStore: SessionHistoryStore!
    private var shortcutManager: ShortcutManager?
    private var panelController: FloatingPanelController?
    private var pasteController: PasteController?

    /// The app that was frontmost before the Quick Switcher appeared.
    /// Captured when the global hotkey fires. Nil when opened from the menu bar,
    /// which forces paste-back to fall back to copy-only.
    private(set) var previousApp: NSRunningApplication?

    // Cancellable for observing session store changes
    private var sessionObserver: AnyCancellable?

    init() {}

    func start() {
        setupSessionStore()
        setupMenuBar()
        setupClipboardMonitor()
        setupShortcut()
        setupPanel()
    }

    func stop() {
        clipboardMonitor?.stop()
        shortcutManager?.cleanup()
    }

    // MARK: - Setup

    private func setupSessionStore() {
        let store = SessionHistoryStore(limit: settings.sessionHistoryLimit)
        self.sessionStore = store

        sessionObserver = store.$entries
            .receive(on: RunLoop.main)
            .sink { [weak self] entries in
                self?.menuBarController?.updateSessionCount(entries.count)
                self?.clipboardMonitor?.mostRecentEntry = entries.first
            }
    }

    private func setupMenuBar() {
        let controller = MenuBarController(settings: settings)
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
        controller.onClearSession = { [weak self] in
            self?.clearSession()
        }
        controller.onQuit = {
            NSApp.terminate(nil)
        }
        controller.updateSessionCount(0)
        controller.refreshPasteModeMenu()
        self.menuBarController = controller
    }

    private func setupClipboardMonitor() {
        let monitor = ClipboardMonitor(settings: settings)
        monitor.onCapture = { [weak self] entry in
            self?.handleCapture(entry)
        }
        self.clipboardMonitor = monitor
        monitor.start()
    }

    private func setupShortcut() {
        let manager = ShortcutManager()
        manager.onTrigger = { [weak self] in
            self?.capturePreviousAppBeforeShowingSwitcher()
            self?.openHistory()
        }
        manager.register()
        self.shortcutManager = manager

        // Reflect registration status in the menu bar
        let isAvailable = manager.isRegistered
        menuBarController?.updateShortcutStatus(available: isAvailable)

        if let error = manager.lastError {
            print("[ShortcutManager] \(error)")
        }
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

    // MARK: - Actions

    private func openHistory() {
        panelController?.showPanel()
    }

    private func handlePauseToggle() {
        // Monitor reads settings.isPaused on each poll.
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
        clipboardMonitor?.mostRecentEntry = nil
    }

    // MARK: - Capture Handling

    private func handleCapture(_ entry: ClipboardEntry) {
        sessionStore.add(entry)

        #if DEBUG
        print("[ClipboardMonitor] Captured: \(entry.preview.title) (\(sessionStore.count) items)")
        #endif
    }

    // MARK: - Selection / Paste-Back (Phase 5)

    /// Called by FloatingPanelController when the user selects an item.
    /// Routes through PasteController which handles copy-only or direct paste.
    func handleSelection(_ entry: ClipboardEntry) async {
        await pasteController?.handleSelection(entry: entry, previousApp: previousApp)
    }
}
