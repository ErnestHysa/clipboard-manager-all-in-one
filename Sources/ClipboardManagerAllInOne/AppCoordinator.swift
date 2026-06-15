import Foundation
import AppKit

/// AppCoordinator is the central controller that wires up and owns all
/// subsystems (menu bar, monitor, stores, panel, shortcut).
@MainActor
final class AppCoordinator {

    private let settings = SettingsManager.shared
    private var menuBarController: MenuBarController?

    init() {}

    func start() {
        setupMenuBar()
    }

    func stop() {
        // Cleanup on quit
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

    // MARK: - Actions

    private func openHistory() {
        // Phase 4: open Quick Switcher
    }

    private func handlePauseToggle() {
        // Pause/resume state already persisted by MenuBarController.
        // Phase 2 will connect this to ClipboardMonitor.
    }

    private func clearSession() {
        let alert = NSAlert()
        alert.messageText = "Clear Current Session"
        alert.informativeText = "Remove all \(sessionCount) items from the current session? This cannot be undone."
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
        // Phase 3: clear SessionHistoryStore
        menuBarController?.updateSessionCount(0)
    }
}
