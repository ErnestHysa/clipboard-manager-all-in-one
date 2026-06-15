import Foundation
import ServiceManagement

/// View model backing the Preferences window.
///
/// Holds the live state for every Preferences section and routes mutations
/// through the existing controllers (via callbacks) rather than duplicating
/// destructive logic. System-dependent checks (Accessibility trust, SMAppService
/// status) are injected as closures so the view model is fully testable without
/// touching real OS services.
///
/// The model is the single source of truth the SwiftUI view reads from. The
/// window controller rebuilds / refreshes it each time the window opens so
/// counts and storage size stay current.
@MainActor
final class PreferencesViewModel: ObservableObject {

    // MARK: - Published state

    @Published var isCapturing: Bool
    @Published var pasteMode: PasteMode
    @Published var launchAtLoginEnabled: Bool
    @Published var launchAtLoginError: String?
    @Published var axTrusted: Bool
    @Published var savedCount: Int
    @Published var savedStorageSize: String
    @Published var savedHistoryAvailable: Bool
    @Published var savedHistoryStorePath: String
    @Published var sessionHistoryLimit: Int
    @Published var savedHistoryWarningItemCount: Int
    @Published var sessionItemCount: Int

    // MARK: - Callbacks (wired by AppCoordinator)

    /// User asked to clear the current session. Coordinator runs the
    /// confirmation alert and the actual clear.
    var onRequestClearSession: (() -> Void)?
    /// User asked to clear saved history. Coordinator runs confirmation + clear.
    var onRequestClearSavedHistory: (() -> Void)?
    /// User asked to clear all data. Coordinator runs the nuclear reset.
    var onRequestClearAllData: (() -> Void)?
    var onRequestOpenSavedHistory: (() -> Void)?
    var onRequestOpenPrivacyNotice: (() -> Void)?
    var onRequestManageExcludedApps: (() -> Void)?
    /// Fired after the user changes paste mode so the menu bar can refresh.
    var onPasteModeChanged: ((PasteMode) -> Void)?
    /// Fired after the user toggles capture so the menu bar label can refresh.
    var onCapturingChanged: ((Bool) -> Void)?

    // MARK: - Injected system checks

    private let settings: SettingsManager
    private let savedStore: SavedHistoryStore
    private let axTrustedProvider: () -> Bool
    private let loginItemEnabledProvider: () -> Bool
    private let loginItemSetter: (Bool) throws -> Void
    private let storageStatusProvider: () -> StorageStatus

    // MARK: - Init

    init(
        settings: SettingsManager,
        savedStore: SavedHistoryStore,
        sessionItemCount: Int = 0,
        axTrustedProvider: @escaping () -> Bool = { AccessibilityPermissionController.isTrusted() },
        loginItemEnabledProvider: @escaping () -> Bool = { LoginItemManager.isEnabled },
        loginItemSetter: @escaping (Bool) throws -> Void = { try LoginItemManager.setEnabled($0) },
        storageStatusProvider: @escaping () -> StorageStatus = { StorageInspector.currentStatus() }
    ) {
        self.settings = settings
        self.savedStore = savedStore
        self.axTrustedProvider = axTrustedProvider
        self.loginItemEnabledProvider = loginItemEnabledProvider
        self.loginItemSetter = loginItemSetter
        self.storageStatusProvider = storageStatusProvider

        self.isCapturing = !settings.isPaused
        self.pasteMode = settings.pasteMode
        self.launchAtLoginEnabled = loginItemEnabledProvider()
        self.axTrusted = axTrustedProvider()
        self.savedCount = savedStore.savedCount
        self.savedHistoryAvailable = savedStore.isAvailable
        self.sessionHistoryLimit = settings.sessionHistoryLimit
        self.savedHistoryWarningItemCount = settings.savedHistoryWarningItemCount
        self.sessionItemCount = sessionItemCount

        let status = storageStatusProvider()
        self.savedStorageSize = status.formattedSavedHistorySize
        self.savedHistoryStorePath = status.savedHistoryStoreURL.path
    }

    // MARK: - Refresh

    /// Re-read all live state. Called when the window opens and after any
    /// destructive action completes (so counts update immediately).
    func refresh(sessionItemCount: Int? = nil) {
        isCapturing = !settings.isPaused
        pasteMode = settings.pasteMode
        launchAtLoginEnabled = loginItemEnabledProvider()
        axTrusted = axTrustedProvider()
        savedCount = savedStore.savedCount
        savedHistoryAvailable = savedStore.isAvailable
        sessionHistoryLimit = settings.sessionHistoryLimit
        savedHistoryWarningItemCount = settings.savedHistoryWarningItemCount
        if let sessionItemCount { self.sessionItemCount = sessionItemCount }

        let status = storageStatusProvider()
        savedStorageSize = status.formattedSavedHistorySize
        savedHistoryStorePath = status.savedHistoryStoreURL.path
    }

    // MARK: - General

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try loginItemSetter(enabled)
            // SMAppService is source of truth — read back the actual state.
            launchAtLoginEnabled = loginItemEnabledProvider()
            settings.launchAtLoginDesired = launchAtLoginEnabled
            launchAtLoginError = nil
        } catch {
            // Registration failed. Reflect actual status and surface a message.
            launchAtLoginEnabled = loginItemEnabledProvider()
            settings.launchAtLoginDesired = launchAtLoginEnabled
            launchAtLoginError = error.localizedDescription
        }
    }

    // MARK: - Capture

    func setCapturing(_ capturing: Bool) {
        settings.isPaused = !capturing
        isCapturing = capturing
        onCapturingChanged?(capturing)
    }

    // MARK: - Paste

    func selectPasteMode(_ mode: PasteMode) {
        settings.pasteMode = mode
        pasteMode = mode
        // Re-check AX so the UI updates immediately.
        axTrusted = axTrustedProvider()

        // Request the AX prompt ONLY when the user explicitly switches to
        // Automatic Paste. Never on app launch, never just from opening Prefs.
        if mode == .pasteDirectly, !axTrusted {
            AccessibilityPermissionController.requestPromptIfNeeded()
        }
        onPasteModeChanged?(mode)
    }

    /// Open System Settings > Privacy & Security > Accessibility.
    func openAccessibilitySettings() {
        AccessibilityPermissionController.openAccessibilitySettings()
    }

    // MARK: - Destructive actions (routed through coordinator)

    func clearCurrentSession() { onRequestClearSession?() }
    func clearSavedHistory() { onRequestClearSavedHistory?() }
    func clearAllData() { onRequestClearAllData?() }
    func openSavedHistory() { onRequestOpenSavedHistory?() }
    func openPrivacyNotice() { onRequestOpenPrivacyNotice?() }
    func manageExcludedApps() { onRequestManageExcludedApps?() }

    // MARK: - Derived display strings (pure, testable)

    /// "Automatic Paste: Available" or "Automatic Paste: Permission Needed".
    var automaticPasteStatusText: String {
        axTrusted ? "Automatic Paste: Available" : "Automatic Paste: Permission Needed"
    }

    /// Short hint shown under the paste mode picker explaining the permission model.
    var pasteModeHelpText: String {
        "Copy Only does not require Accessibility. Automatic Paste requires Accessibility so the app can send Cmd+V to the previous app."
    }

    /// Button label for the AX action. Changes depending on current mode + trust.
    var accessibilityActionButtonLabel: String {
        if axTrusted {
            return "Open Accessibility Settings"
        }
        return "Enable Automatic Paste\u{2026}"
    }

    /// True when the "Enable Automatic Paste…" button should be visible.
    var showsAccessibilityAction: Bool {
        pasteMode == .pasteDirectly
    }

    /// Read-only session-limit label. The limit is not user-configurable yet.
    var sessionLimitLabel: String {
        "Current session limit: \(sessionHistoryLimit) items"
    }

    /// Saved-history warning threshold label.
    var savedHistoryThresholdLabel: String {
        "Warn when saved history exceeds: \(savedHistoryWarningItemCount) items"
    }

    /// Saved count label, or "unavailable" when SwiftData is down.
    var savedCountLabel: String {
        savedHistoryAvailable ? "\(savedCount) item\(savedCount == 1 ? "" : "s")" : "Unavailable"
    }

    /// Storage size label, or "unavailable".
    var savedStorageLabel: String {
        savedHistoryAvailable ? savedStorageSize : "Unavailable"
    }
}
