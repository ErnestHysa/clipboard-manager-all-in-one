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
    private var activationObserver: NSObjectProtocol?

    let settings: SettingsManager
    let savedStore: SavedHistoryStore

    init(settings: SettingsManager, savedStore: SavedHistoryStore) {
        self.settings = settings
        self.savedStore = savedStore
    }

    // NOTE: do not add a deinit here. The activation observer is an
    // AnyObject token whose Swift overlay is non-Sendable, and the
    // @MainActor class cannot access it from a nonisolated deinit.
    // Cleanup is wired through AppPreferencesActions when the
    // PreferencesWindowController is torn down by Clear All Data, and the
    // observer lives for the full app lifetime in normal flow.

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
        model.onSetGlobalShortcut = { candidate in AppPreferencesActions.shared.setGlobalShortcut?(candidate) }
        model.onResetGlobalShortcut = { AppPreferencesActions.shared.resetGlobalShortcut?() }

        // Phase 15: Storage dashboard callbacks
        model.onRequestRefreshStorage = { [weak model] in
            model?.refreshStorageDashboard()
        }
        model.onRequestCleanUpOrphanBlobs = { AppPreferencesActions.shared.cleanUpOrphanBlobs?() }
        model.onRequestCopyDiagnosticReport = { AppPreferencesActions.shared.copyDiagnosticReport?() }
        model.onRequestRevealStorage = { AppPreferencesActions.shared.revealStorage?() }

        // Developer QA: in-app lifecycle tools.
        model.onRequestResetAccessibility = { DeveloperToolsManager.resetAccessibilityPermissions() }
        model.onRequestRebuildAndRelaunch = { DeveloperToolsManager.triggerRebuildAndRelaunch() }

        self.viewModel = model

        let view = PreferencesView(viewModel: model)
        window?.contentView = NSHostingView(rootView: view)
        window?.title = "Preferences"
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        installWindowActivationObserver()
    }

    /// Close the window if open. Called by Clear All Data.
    func closeWindow() {
        window?.close()
    }

    /// Re-read live Accessibility state if the window is open. Called by
    /// `AppCoordinator` when the app becomes active (e.g. the user
    /// returned from System Settings).
    func refreshAccessibilityStatus() {
        viewModel?.refreshAccessibilityStatus()
    }

    /// Phase 15: Refresh only the storage dashboard.
    func refreshStorageDashboard() {
        viewModel?.refreshStorageDashboard()
    }

    // MARK: - Activation observer

    /// Re-read live Accessibility state whenever the Preferences window
    /// becomes the key window. This is the most common path for the user
    /// after they have returned from System Settings — they flip the
    /// toggle there, come back, and expect the status block to reflect
    /// the new state.
    private func installWindowActivationObserver() {
        // Idempotent — remove any previous observer before adding a new one
        // so repeated `show()` calls do not stack observers.
        if let observer = activationObserver {
            NotificationCenter.default.removeObserver(observer)
            activationObserver = nil
        }
        guard let window = window else { return }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            // The closure runs on .main but the view model is @MainActor,
            // so hop explicitly to satisfy Swift 6 strict concurrency.
            Task { @MainActor in
                self?.viewModel?.refreshAccessibilityStatus()
            }
        }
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
    var setGlobalShortcut: ((ShortcutDefinition) -> Void)?
    var resetGlobalShortcut: (() -> Void)?

    // Phase 15: Storage dashboard
    var refreshStorage: (() -> Void)?
    var cleanUpOrphanBlobs: (() -> Void)?
    var copyDiagnosticReport: (() -> Void)?
    var revealStorage: (() -> Void)?
}
