import Foundation

/// AppCoordinator is the central controller that wires up and owns all
/// subsystems (menu bar, monitor, stores, panel, shortcut).
///
/// For Phase 0 this is a skeleton. Subsystems are added in subsequent phases.
@MainActor
final class AppCoordinator {

    private let settings = SettingsManager.shared

    init() {}

    func start() {
        // Phase 1 will add MenuBarController
        // Phase 2 will add ClipboardMonitor
        // Phase 3 will add SessionHistoryStore
        // Phase 4 will add ShortcutManager + FloatingPanelController
    }

    func stop() {
        // Cleanup on quit
    }
}
