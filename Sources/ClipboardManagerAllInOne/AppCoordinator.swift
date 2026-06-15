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
            self?.openHistory()
        }
        controller.onTogglePause = { [weak self] in
            self?.handlePauseToggle()
        }
        controller.onClearSession = { [weak self] in
            self?.clearSession()
        }
        controller.onQuit = {
            NSApp.terminate(nil)
        }
        controller.updateSessionCount(0)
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
    }

    // MARK: - Actions

    private func openHistory() {
        panelController?.showPanel()
    }

    private func handlePauseToggle() {
        // Monitor reads settings.isPaused on each poll.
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

    // MARK: - Copy-Back (Phase 4.5)

    func copyEntryBack(_ entry: ClipboardEntry) {
        // Arm self-write suppression BEFORE writing to prevent re-capture
        clipboardMonitor?.armSelfWriteSuppression()

        // Write the text to the pasteboard
        let writer = PasteboardWriter()
        writer.writeText(from: entry)

        print("[CopyBack] Copied: \(entry.preview.title) — press \u{2318}V to paste")
    }
}
