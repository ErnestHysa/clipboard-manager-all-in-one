import AppKit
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
    @Published var axDiagnostic: AccessibilityDiagnosticSnapshot
    @Published var savedCount: Int
    @Published var savedStorageSize: String
    @Published var blobStorageSize: String
    @Published var totalStorageSize: String
    @Published var savedHistoryAvailable: Bool
    @Published var savedHistoryStorePath: String
    @Published var sessionHistoryLimit: Int
    @Published var savedHistoryWarningItemCount: Int
    @Published var sessionItemCount: Int

    // MARK: - Shortcut (Phase 8C)
    @Published var globalShortcut: ShortcutDefinition
    @Published var shortcutError: String?
    @Published var shortcutWarning: String?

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
    private let axDiagnosticProvider: () -> AccessibilityDiagnosticSnapshot
    private let loginItemEnabledProvider: () -> Bool
    private let loginItemSetter: (Bool) throws -> Void
    private let storageStatusProvider: () -> StorageStatus

    // MARK: - Init

    init(
        settings: SettingsManager,
        savedStore: SavedHistoryStore,
        sessionItemCount: Int = 0,
        axTrustedProvider: @escaping () -> Bool = { AccessibilityPermissionController.isTrusted() },
        axDiagnosticProvider: @escaping () -> AccessibilityDiagnosticSnapshot = { AccessibilityPermissionController.diagnosticSnapshot() },
        loginItemEnabledProvider: @escaping () -> Bool = { LoginItemManager.isEnabled },
        loginItemSetter: @escaping (Bool) throws -> Void = { try LoginItemManager.setEnabled($0) },
        storageStatusProvider: @escaping () -> StorageStatus = { StorageInspector.currentStatus() }
    ) {
        self.settings = settings
        self.savedStore = savedStore
        self.axTrustedProvider = axTrustedProvider
        self.axDiagnosticProvider = axDiagnosticProvider
        self.loginItemEnabledProvider = loginItemEnabledProvider
        self.loginItemSetter = loginItemSetter
        self.storageStatusProvider = storageStatusProvider

        self.isCapturing = !settings.isPaused
        self.pasteMode = settings.pasteMode
        self.launchAtLoginEnabled = loginItemEnabledProvider()
        self.axTrusted = axTrustedProvider()
        self.axDiagnostic = axDiagnosticProvider()
        self.savedCount = savedStore.savedCount
        self.savedHistoryAvailable = savedStore.isAvailable
        self.sessionHistoryLimit = settings.sessionHistoryLimit
        self.savedHistoryWarningItemCount = settings.savedHistoryWarningItemCount
        self.sessionItemCount = sessionItemCount
        self.globalShortcut = settings.globalShortcut
        self.shortcutError = nil
        self.shortcutWarning = nil

        let status = storageStatusProvider()
        self.savedStorageSize = status.formattedSavedHistorySize
        self.blobStorageSize = status.formattedBlobDirectorySize
        self.totalStorageSize = status.formattedTotalStorageSize
        self.savedHistoryStorePath = status.savedHistoryStoreURL.path
    }

    // MARK: - Refresh

    /// Re-read all live state. Called when the window opens, when the window
    /// becomes active, after destructive actions, and after explicit refresh
    /// requests. Trust is read live — no value is cached across calls.
    func refresh(sessionItemCount: Int? = nil) {
        isCapturing = !settings.isPaused
        pasteMode = settings.pasteMode
        launchAtLoginEnabled = loginItemEnabledProvider()
        axTrusted = axTrustedProvider()
        axDiagnostic = axDiagnosticProvider()
        savedCount = savedStore.savedCount
        savedHistoryAvailable = savedStore.isAvailable
        sessionHistoryLimit = settings.sessionHistoryLimit
        savedHistoryWarningItemCount = settings.savedHistoryWarningItemCount
        if let sessionItemCount { self.sessionItemCount = sessionItemCount }
        globalShortcut = settings.globalShortcut
        shortcutError = nil
        shortcutWarning = nil

        let status = storageStatusProvider()
        savedStorageSize = status.formattedSavedHistorySize
        blobStorageSize = status.formattedBlobDirectorySize
        totalStorageSize = status.formattedTotalStorageSize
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
        // Re-check AX live so the UI updates immediately. The diagnostic
        // snapshot is refreshed in the same step so the status block,
        // signing label, and ad-hoc copy are all consistent.
        axTrusted = axTrustedProvider()
        axDiagnostic = axDiagnosticProvider()

        // Request the AX prompt ONLY when the user explicitly switches to
        // Automatic Paste. Never on app launch, never just from opening Prefs.
        if mode == .pasteDirectly, !axTrusted {
            AccessibilityPermissionController.requestPrompt()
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

    // MARK: - Shortcut (Phase 8C)

    /// The callback invoked when the user commits a new shortcut from the
    /// recorder. AppCoordinator wires this to `updateGlobalShortcut(_:)`.
    var onSetGlobalShortcut: ((ShortcutDefinition) -> Void)?

    /// Called when the user clicks "Reset to Default" for the shortcut.
    var onResetGlobalShortcut: (() -> Void)?

    /// Attempt to set a new shortcut captured by the recorder.
    func setGlobalShortcut(_ candidate: ShortcutDefinition) {
        // Clear previous messages
        shortcutError = nil
        shortcutWarning = nil

        let result = ShortcutValidator.validate(candidate)
        switch result {
        case .valid:
            // Delegate to coordinator for Carbon registration.
            onSetGlobalShortcut?(candidate)
            // Re-read from settings — coordinator may have rolled back
            // if Carbon registration failed.
            globalShortcut = settings.globalShortcut

        case .warning(let message):
            shortcutWarning = message
            // Allow the shortcut but show the warning.
            onSetGlobalShortcut?(candidate)
            // Re-read from settings in case registration failed.
            globalShortcut = settings.globalShortcut

        case .invalid(let message):
            shortcutError = message
            // Do NOT call onSetGlobalShortcut — keep the old shortcut.
        }
    }

    /// Reset the shortcut to default.
    func resetGlobalShortcutToDefault() {
        shortcutError = nil
        shortcutWarning = nil
        onResetGlobalShortcut?()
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

    /// Blob storage size label (separate from SwiftData store).
    var blobStorageLabel: String {
        savedHistoryAvailable ? blobStorageSize : "Unavailable"
    }

    /// Combined storage label (store + blobs).
    var totalStorageLabel: String {
        savedHistoryAvailable ? totalStorageSize : "Unavailable"
    }

    /// Whether blob storage exceeds warning threshold.
    var blobStorageWarning: String? {
        guard savedHistoryAvailable else { return nil }
        let status = storageStatusProvider()
        guard status.blobDirectorySizeBytes > Int64(ImageCaptureLimits.savedBlobWarningBytes) else { return nil }
        return "Saved blob storage is using \(status.formattedBlobDirectorySize). Review Saved History to free space."
    }

    // MARK: - Accessibility diagnostic (Phase 8B)

    /// Short, human-readable status line for the Automatic Paste section.
    var accessibilityStatusLine: String {
        if pasteMode == .copyOnly {
            return "Automatic Paste is off — Accessibility is not required."
        }
        return axTrusted
            ? "Automatic Paste is available."
            : "Automatic Paste needs Accessibility permission."
    }

    /// Long-form warning shown only when the user has enabled Automatic Paste
    /// but the process is not trusted. Mentions the most common local-dev
    /// failure modes so the user knows where to look.
    var accessibilityWarningText: String {
        guard pasteMode == .pasteDirectly, !axTrusted else { return "" }
        var lines: [String] = []
        lines.append("If Accessibility is enabled in System Settings but this still appears, macOS may be treating this build as a different app.")
        if axDiagnostic.isAdHocSigned {
            lines.append("This build is ad-hoc signed. Local unsigned or ad-hoc builds are more likely to lose the grant after a rebuild. Run the app from a stable path (~/Applications/ClipboardManagerAllInOne.app) or sign it with an Apple Development or Developer ID certificate.")
        } else if !axDiagnostic.isDeveloperIDSigned && !axDiagnostic.isAppleDevelopmentSigned {
            lines.append("This build is not signed with a Developer ID or Apple Development certificate, so the Accessibility grant may not survive a rebuild.")
        }
        return lines.joined(separator: "\n\n")
    }

    /// Single-line signing label for the status block.
    var signingLabel: String {
        axDiagnostic.signingClassLabel
    }

    /// One-liner trust explanation used by the fallback message in
    /// PasteController. The full list lives in PasteController; this is
    /// the model-side helper for tests and views.
    var fallbackMessageForUntrustedDirectPaste: String {
        axDiagnostic.isAdHocSigned
            ? "Copied — Accessibility permission may need to be re-granted for this build."
            : "Copied — Automatic Paste needs Accessibility permission."
    }

    /// The exact `tccutil reset` command for this app's bundle id.
    /// Surfaced as a button so the user can copy it to the clipboard.
    var tccutilResetCommand: String {
        AccessibilityPermissionController.tccutilResetCommand()
    }

    /// Copy the `tccutil reset` command to the system pasteboard so the
    /// user can paste it into Terminal. We do not run it ourselves — the
    /// reset is destructive and should be a deliberate user action.
    func copyTroubleshootingCommand() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(tccutilResetCommand, forType: .string)
    }

    /// Re-read live Accessibility state and update the published fields.
    /// Same effect as `refresh()` for AX only — exposed as a separate
    /// method so the "Refresh Status" button reads as a single intent.
    func refreshAccessibilityStatus() {
        axTrusted = axTrustedProvider()
        axDiagnostic = axDiagnosticProvider()
    }

    /// Re-trigger the macOS Accessibility prompt. Safe to call when the
    /// user clicks "Request Permission Again".
    func requestAccessibilityPrompt() {
        AccessibilityPermissionController.requestPrompt()
        // Trust is read async by macOS — refresh after a short delay so
        // the UI can pick up the new state once the user grants (or
        // dismisses) the prompt.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.refreshAccessibilityStatus()
        }
    }
}
