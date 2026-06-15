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

    // Cancellable for observing session store changes
    private var sessionObserver: AnyCancellable?

    init() {}

    func start() {
        setupSessionStore()
        setupMenuBar()
        setupClipboardMonitor()
    }

    func stop() {
        clipboardMonitor?.stop()
    }

    // MARK: - Setup

    private func setupSessionStore() {
        let store = SessionHistoryStore(limit: settings.sessionHistoryLimit)
        self.sessionStore = store

        // Observe changes and update menu bar session count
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

    // MARK: - Actions

    private func openHistory() {
        // Phase 4: open Quick Switcher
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
}
