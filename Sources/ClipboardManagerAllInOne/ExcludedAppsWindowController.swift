import AppKit
import SwiftUI

/// Simple window listing excluded apps with remove/clear-all actions.
///
/// This is intentionally minimal — no app picker. Apps are added via the
/// menu bar's "Exclude <Last App> from Capture" action.
@MainActor
final class ExcludedAppsWindowController {

    private var window: NSWindow?
    private let settings: SettingsManager

    /// Called after any mutation so the coordinator can refresh menu labels.
    var onExclusionsChanged: (() -> Void)?

    init(settings: SettingsManager) {
        self.settings = settings
    }

    func show() {
        if window == nil {
            createWindow()
        }

        refreshContent()
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    // MARK: - Internal

    private func refreshContent() {
        let view = ExcludedAppsView(
            bundleIds: settings.excludedBundleIdentifiers,
            onRemove: { [weak self] id in
                self?.remove(id)
            },
            onClearAll: { [weak self] in
                self?.clearAll()
            },
            onClose: { [weak self] in
                self?.window?.close()
            }
        )
        window?.contentViewController = NSHostingController(rootView: view)
    }

    private func remove(_ id: String) {
        settings.removeExcludedApp(bundleIdentifier: id)
        refreshContent()
        onExclusionsChanged?()
    }

    private func clearAll() {
        settings.clearExcludedApps()
        refreshContent()
        onExclusionsChanged?()
    }

    private func createWindow() {
        let rect = NSRect(x: 0, y: 0, width: 420, height: 360)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Excluded Apps"
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.hidesOnDeactivate = false
        self.window = window
    }
}
