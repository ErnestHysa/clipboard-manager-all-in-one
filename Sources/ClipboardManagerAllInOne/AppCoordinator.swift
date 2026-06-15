import Foundation
import AppKit

/// AppCoordinator is the central controller that wires up and owns all
/// subsystems (menu bar, monitor, stores, panel, shortcut).
@MainActor
final class AppCoordinator {

    private let settings = SettingsManager.shared
    private var menuBarController: MenuBarController?
    private var clipboardMonitor: ClipboardMonitor?

    init() {}

    func start() {
        setupMenuBar()
        setupClipboardMonitor()
    }

    func stop() {
        clipboardMonitor?.stop()
    }

    // MARK: - Setup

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
        // Pause/resume state already persisted by MenuBarController.
        // Monitor reads settings.isPaused on each poll.
    }

    private func clearSession() {
        let count = sessionCount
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

    private var sessionCount: Int {
        0 // Phase 3: replace with SessionHistoryStore count
    }

    private func performClearSession() {
        clipboardMonitor?.mostRecentEntry = nil
        menuBarController?.updateSessionCount(0)
    }

    // MARK: - Capture Handling

    private func handleCapture(_ entry: ClipboardEntry) {
        // Phase 3: store in SessionHistoryStore
        // For now, just update the menu count
        #if DEBUG
        print("[ClipboardMonitor] Captured: \(entry.preview.title)")
        #endif
    }
}
