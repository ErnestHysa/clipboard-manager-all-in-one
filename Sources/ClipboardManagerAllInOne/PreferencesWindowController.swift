import AppKit
import SwiftUI

/// Window controller for the lightweight Preferences window.
///
/// Hosts `PreferencesView` (backed by `PreferencesViewModel`) in a standard
/// `NSWindow`. If the window is already open when `show()` is called, it is
/// brought forward rather than recreated.
///
/// The controller does not own any destructive logic — it builds the view
/// model and wires callbacks provided by `AppCoordinator`.
@MainActor
final class PreferencesWindowController {

    private var window: NSWindow?
    private var viewModel: PreferencesViewModel?

    let settings: SettingsManager
    let savedStore: SavedHistoryStore

    init(settings: SettingsManager, savedStore: SavedHistoryStore) {
        self.settings = settings
        self.savedStore = savedStore
    }

    // MARK: - Lifecycle

    func show(sessionItemCount: Int) {
        if window == nil {
            createWindow()
        }

        // Always rebuild the view model so counts / storage / AX reflect the
        // current state. Cheap — the model only reads lightweight values.
        let model = PreferencesViewModel(
            settings: settings,
            savedStore: savedStore,
            sessionItemCount: sessionItemCount
        )
        model.onRequestClearSession = { [weak self] in self?.clearSession() }
        model.onRequestClearSavedHistory = { [weak self] in self?.clearSavedHistory() }
        model.onRequestClearAllData = { [weak self] in self?.clearAllData() }
        model.onRequestOpenSavedHistory = { AppPreferencesActions.shared.openSavedHistory?() }
        model.onRequestOpenPrivacyNotice = { AppPreferencesActions.shared.openPrivacyNotice?() }
        model.onRequestManageExcludedApps = { AppPreferencesActions.shared.manageExcludedApps?() }
        model.onPasteModeChanged = { _ in AppPreferencesActions.shared.pasteModeChanged?() }
        model.onCapturingChanged = { _ in AppPreferencesActions.shared.capturingChanged?() }

        self.viewModel = model

        let view = PreferencesView(viewModel: model)
        window?.contentView = NSHostingView(rootView: view)
        window?.title = "Preferences"
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Close the window if open. Called by Clear All Data.
    func closeWindow() {
        window?.close()
    }

    // MARK: - Destructive actions
    //
    // All three route through AppPreferencesActions so AppCoordinator owns the
    // single source of confirmation alerts and the actual mutations. Nothing
    // destructive is duplicated here.

    private func clearSession() {
        AppPreferencesActions.shared.clearSession?()
    }

    private func clearSavedHistory() {
        AppPreferencesActions.shared.clearSavedHistory?()
    }

    private func clearAllData() {
        AppPreferencesActions.shared.clearAllData?()
    }

    // MARK: - Window creation

    private func createWindow() {
        let rect = NSRect(x: 0, y: 0, width: 580, height: 600)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Preferences"
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.center()
        // Keep the window reasonably sized — it is a single scrolling view.
        window.minSize = NSSize(width: 520, height: 520)
        window.maxSize = NSSize(width: 720, height: 800)
        self.window = window
    }
}

/// Bridge so `PreferencesWindowController` can invoke coordinator-owned
/// actions without holding a reference to the coordinator (avoiding retain
/// cycles and keeping the controller testable in isolation).
///
/// `AppCoordinator` installs closures into `shared` at startup.
@MainActor
final class AppPreferencesActions {
    static let shared = AppPreferencesActions()

    var clearSession: (() -> Void)?
    var clearSavedHistory: (() -> Void)?
    var clearAllData: (() -> Void)?
    var openSavedHistory: (() -> Void)?
    var openPrivacyNotice: (() -> Void)?
    var manageExcludedApps: (() -> Void)?
    var pasteModeChanged: (() -> Void)?
    var capturingChanged: (() -> Void)?
}
