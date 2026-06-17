import AppKit

/// Manages the NSStatusItem and its dropdown NSMenu.
///
/// All status item and menu work happens on the main actor.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {

    private var statusItem: NSStatusItem!
    private let settings: SettingsManager
    private let privacy: PrivacyReminderManager

    // Callbacks wired by AppCoordinator
    var onOpenHistory: (() -> Void)?
    var onTogglePause: (() -> Void)?
    var onTogglePasteMode: (() -> Void)?
    var onEnableAutomaticPaste: (() -> Void)?
    var onClearSession: (() -> Void)?
    var onQuit: (() -> Void)?
    var onCompleteSetup: (() -> Void)?
    var onOpenPrivacyNotice: (() -> Void)?
    var onManageExcludedApps: (() -> Void)?
    var onToggleExcludeCurrentApp: (() -> Void)?
    var onOpenSavedHistory: (() -> Void)?
    var onClearSavedHistory: (() -> Void)?
    var onClearAllData: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onOpenStorageDiagnostics: (() -> Void)?
    /// Fired when the user clicks "Refresh Accessibility Status" in the
    /// menu. AppCoordinator re-reads live trust and the diagnostic
    /// snapshot, and the menu re-renders on the next open.
    var onRefreshAccessibilityStatus: (() -> Void)?

    /// Snapshot of the last external app, refreshed by the coordinator.
    private var lastExternalAppName: String?
    private var lastExternalAppBundleId: String?
    private var lastExternalAppExcluded: Bool = false

    /// Whether SwiftData persistence is available.
    private var savedHistoryAvailable: Bool = true
    /// Current formatted storage status from the storage inspector.
    private var storageStatus: String = ""

    /// The current shortcut display string. Updated by `updateShortcut(_:)`.
    private var currentShortcutString: String = ShortcutDefinition.defaultQuickSwitcher.displayString

    init(settings: SettingsManager, privacy: PrivacyReminderManager) {
        self.settings = settings
        self.privacy = privacy
        super.init()
        setupStatusItem()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "list.clipboard",
                accessibilityDescription: "Clipboard Manager"
            )
            button.image?.isTemplate = true
        }

        let menu = buildMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    // MARK: - Menu Construction

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // Open Clipboard History
        let openItem = NSMenuItem(
            title: "Open Clipboard History",
            action: #selector(openHistory),
            keyEquivalent: "v"
        )
        openItem.target = self
        openItem.keyEquivalentModifierMask = [.command, .shift]
        openItem.isEnabled = true
        menu.addItem(openItem)

        // Shortcut status (shown only if hotkey registration failed)
        let shortcutStatusItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        shortcutStatusItem.tag = MenuItemTags.shortcutStatus
        shortcutStatusItem.isEnabled = false
        shortcutStatusItem.isHidden = true
        menu.addItem(shortcutStatusItem)

        // Open Saved History…
        let savedHistoryItem = NSMenuItem(
            title: "Open Saved History\u{2026}",
            action: #selector(openSavedHistory),
            keyEquivalent: ""
        )
        savedHistoryItem.target = self
        savedHistoryItem.isEnabled = true
        savedHistoryItem.tag = MenuItemTags.openSavedHistory
        menu.addItem(savedHistoryItem)

        // Preferences…
        let prefsItem = NSMenuItem(
            title: "Preferences\u{2026}",
            action: #selector(openPreferences),
            keyEquivalent: ","
        )
        prefsItem.target = self
        prefsItem.keyEquivalentModifierMask = [.command]
        prefsItem.isEnabled = true
        prefsItem.tag = MenuItemTags.preferences
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        // Complete Setup… (only when onboarding is incomplete)
        let setupItem = NSMenuItem(
            title: "Complete Setup\u{2026}",
            action: #selector(completeSetup),
            keyEquivalent: ""
        )
        setupItem.target = self
        setupItem.isEnabled = true
        setupItem.tag = MenuItemTags.completeSetup
        menu.addItem(setupItem)

        // Capturing / Paused toggle
        let pauseItem = NSMenuItem(
            title: settings.isPaused ? "Resume Capture" : "Pause Capture",
            action: #selector(togglePause),
            keyEquivalent: ""
        )
        pauseItem.target = self
        pauseItem.isEnabled = true
        menu.addItem(pauseItem)

        // Session count
        let sessionItem = NSMenuItem(title: "Current Session: 0 items", action: nil, keyEquivalent: "")
        sessionItem.isEnabled = false
        sessionItem.tag = MenuItemTags.sessionCount
        menu.addItem(sessionItem)

        // Saved count (Phase 6)
        let savedItem = NSMenuItem(title: "Saved: 0 items", action: nil, keyEquivalent: "")
        savedItem.isEnabled = false
        savedItem.tag = MenuItemTags.savedCount
        menu.addItem(savedItem)

        // Storage status
        let storageItem = NSMenuItem(title: "Storage: —", action: nil, keyEquivalent: "")
        storageItem.isEnabled = false
        storageItem.tag = MenuItemTags.storageStatus
        storageItem.isHidden = true
        menu.addItem(storageItem)

        // Paste mode toggle
        let pasteModeItem = NSMenuItem(
            title: "Paste Mode: \(settings.pasteMode.displayName)",
            action: #selector(togglePasteMode),
            keyEquivalent: ""
        )
        pasteModeItem.target = self
        pasteModeItem.isEnabled = true
        pasteModeItem.tag = MenuItemTags.pasteMode
        menu.addItem(pasteModeItem)

        // Enable Automatic Paste (only visible when AX is not trusted
        // but mode is set to pasteDirectly)
        let enableItem = NSMenuItem(
            title: "Enable Automatic Paste\u{2026}",
            action: #selector(enableAutomaticPaste),
            keyEquivalent: ""
        )
        enableItem.target = self
        enableItem.isEnabled = true
        enableItem.tag = MenuItemTags.enableAutoPaste
        enableItem.isHidden = true
        menu.addItem(enableItem)

        // Refresh Accessibility Status — always available (hidden in copyOnly
        // via refreshPasteModeMenu), so the user can re-read live trust
        // after toggling the System Settings switch.
        let refreshAXItem = NSMenuItem(
            title: "Refresh Accessibility Status",
            action: #selector(refreshAccessibilityStatus),
            keyEquivalent: ""
        )
        refreshAXItem.target = self
        refreshAXItem.isEnabled = true
        refreshAXItem.tag = MenuItemTags.refreshAccessibility
        refreshAXItem.isHidden = true
        menu.addItem(refreshAXItem)

        menu.addItem(.separator())

        // Exclude / Allow <Last App>
        let excludeItem = NSMenuItem(
            title: "Exclude App from Capture",
            action: #selector(toggleExcludeCurrentApp),
            keyEquivalent: ""
        )
        excludeItem.target = self
        excludeItem.isEnabled = false
        excludeItem.tag = MenuItemTags.excludeCurrentApp
        menu.addItem(excludeItem)

        // Manage Excluded Apps…
        let manageItem = NSMenuItem(
            title: "Manage Excluded Apps\u{2026}",
            action: #selector(manageExcludedApps),
            keyEquivalent: ""
        )
        manageItem.target = self
        manageItem.isEnabled = true
        menu.addItem(manageItem)

        // Privacy Notice…
        let privacyItem = NSMenuItem(
            title: "Privacy Notice\u{2026}",
            action: #selector(openPrivacyNotice),
            keyEquivalent: ""
        )
        privacyItem.target = self
        privacyItem.isEnabled = true
        menu.addItem(privacyItem)

        menu.addItem(.separator())

        // Clear Current Session
        let clearItem = NSMenuItem(
            title: "Clear Current Session\u{2026}",
            action: #selector(clearSession),
            keyEquivalent: ""
        )
        clearItem.target = self
        clearItem.isEnabled = true
        menu.addItem(clearItem)

        // Clear Saved History…
        let clearSavedItem = NSMenuItem(
            title: "Clear Saved History\u{2026}",
            action: #selector(clearSavedHistory),
            keyEquivalent: ""
        )
        clearSavedItem.target = self
        clearSavedItem.isEnabled = true
        clearSavedItem.tag = MenuItemTags.clearSavedHistory
        menu.addItem(clearSavedItem)

        // Clear All Data…
        let clearAllItem = NSMenuItem(
            title: "Clear All Data\u{2026}",
            action: #selector(clearAllData),
            keyEquivalent: ""
        )
        clearAllItem.target = self
        clearAllItem.isEnabled = true
        clearAllItem.tag = MenuItemTags.clearAllData
        menu.addItem(clearAllItem)

        menu.addItem(.separator())

        // Storage Diagnostics…
        let diagnosticsItem = NSMenuItem(
            title: "Storage Diagnostics\u{2026}",
            action: #selector(openStorageDiagnostics),
            keyEquivalent: ""
        )
        diagnosticsItem.target = self
        diagnosticsItem.isEnabled = true
        diagnosticsItem.tag = MenuItemTags.storageDiagnostics
        menu.addItem(diagnosticsItem)

        menu.addItem(.separator())

        // Quit
        let quitItem = NSMenuItem(
            title: "Quit Clipboard Manager",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.isEnabled = true
        menu.addItem(quitItem)

        return menu
    }

    // MARK: - NSMenuDelegate

    /// Refresh dynamic items right before the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        refreshOnboardingVisibility()
        refreshExcludeItem()
        refreshPauseLabel()
        refreshPasteModeMenu()
        refreshSavedAvailability()
    }

    // MARK: - Public State Updates

    /// Update the session count shown in the menu.
    func updateSessionCount(_ count: Int) {
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: MenuItemTags.sessionCount) {
            item.title = "Current Session: \(count) item\(count == 1 ? "" : "s")"
        }
    }

    /// Update the saved count shown in the menu.
    func updateSavedCount(_ count: Int) {
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: MenuItemTags.savedCount) {
            item.title = "Saved: \(count) item\(count == 1 ? "" : "s")"
        }
    }

    /// Update the storage status shown in the menu.
    func updateStorageStatus(_ status: String) {
        storageStatus = status
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: MenuItemTags.storageStatus) {
            item.title = "Storage: \(status)"
            if status.isEmpty || !savedHistoryAvailable {
                item.isHidden = true
            } else {
                item.isHidden = false
            }
        }
    }

    /// Enable/disable saved history items based on SwiftData availability.
    func updateSavedAvailability(_ available: Bool) {
        savedHistoryAvailable = available
        refreshSavedAvailability()
        // Re-apply storage status visibility
        updateStorageStatus(storageStatus)
    }

    /// Show or hide the shortcut registration status in the menu.
    func updateShortcutStatus(available: Bool) {
        guard let menu = statusItem?.menu else { return }
        // Update the Open Clipboard History item's shortcut and status.
        for item in menu.items {
            if item.action == #selector(openHistory) {
                if available {
                    item.keyEquivalent = resolveKeyEquivalent(from: currentShortcutString)
                    item.keyEquivalentModifierMask = resolveModifierMask(from: currentShortcutString)
                } else {
                    // Keep the item clickable but mark it unavailable.
                    item.keyEquivalent = ""
                    item.keyEquivalentModifierMask = []
                }
            }
        }
        if let item = menu.item(withTag: MenuItemTags.shortcutStatus) {
            if available {
                item.isHidden = true
            } else {
                item.title = "Shortcut unavailable (\(currentShortcutString) may be in use)"
                item.isEnabled = false
                item.isHidden = false
            }
        }
    }

    /// Update the shortcut shown in the menu and status item.
    func updateShortcut(_ shortcut: ShortcutDefinition) {
        currentShortcutString = shortcut.displayString
        guard let menu = statusItem?.menu else { return }
        for item in menu.items {
            if item.action == #selector(openHistory) {
                item.keyEquivalent = resolveKeyEquivalent(from: shortcut.displayString)
                item.keyEquivalentModifierMask = resolveModifierMask(from: shortcut.displayString)
            }
        }
    }

    /// Refresh the pause/resume label.
    func refreshPauseLabel() {
        guard let menu = statusItem?.menu else { return }
        for item in menu.items {
            if item.action == #selector(togglePause) {
                item.title = settings.isPaused ? "Resume Capture" : "Pause Capture"
            }
        }
    }

    /// Refresh the paste mode label and the "Enable Automatic Paste" item
    /// based on the current settings and Accessibility trust state.
    ///
    /// Trust is read live from `AXIsProcessTrusted()` every time the menu
    /// is about to be shown. The status text is intentionally short — the
    /// full diagnostic lives in Preferences.
    func refreshPasteModeMenu() {
        guard let menu = statusItem?.menu else { return }

        if let modeItem = menu.item(withTag: MenuItemTags.pasteMode) {
            let axOK = AccessibilityPermissionController.isTrusted()
            let needsAX = settings.pasteMode == .pasteDirectly && !axOK
            let suffix: String
            if settings.pasteMode == .pasteDirectly {
                suffix = axOK ? "" : " — Permission Needed"
            } else {
                suffix = ""
            }
            modeItem.title = "Paste Mode: \(settings.pasteMode.displayName)\(suffix)"
            _ = needsAX // used below for the Enable item
        }

        if let enableItem = menu.item(withTag: MenuItemTags.enableAutoPaste) {
            // Show only when the user has enabled pasteDirectly but AX is not trusted.
            let needsAX = settings.pasteMode == .pasteDirectly
                          && !AccessibilityPermissionController.isTrusted()
            enableItem.isHidden = !needsAX
        }

        if let refreshItem = menu.item(withTag: MenuItemTags.refreshAccessibility) {
            // Only worth showing in Automatic Paste mode where trust matters.
            refreshItem.isHidden = settings.pasteMode == .copyOnly
        }
    }

    /// Update the last-known external app used for the exclude/allow menu item.
    func updateLastExternalApp(name: String?, bundleId: String?, isExcluded: Bool) {
        self.lastExternalAppName = name
        self.lastExternalAppBundleId = bundleId
        self.lastExternalAppExcluded = isExcluded
        // Refresh immediately in case the menu is open.
        refreshExcludeItem()
    }

    // MARK: - Dynamic Item Refresh

    private func refreshOnboardingVisibility() {
        guard let menu = statusItem?.menu,
              let item = menu.item(withTag: MenuItemTags.completeSetup) else { return }
        let needsSetup = privacy.requiresOnboarding
        item.isHidden = !needsSetup
    }

    private func refreshExcludeItem() {
        guard let menu = statusItem?.menu,
              let item = menu.item(withTag: MenuItemTags.excludeCurrentApp) else { return }

        guard let name = lastExternalAppName, !name.isEmpty,
              let bundleId = lastExternalAppBundleId, !bundleId.isEmpty else {
            item.title = "Exclude App from Capture"
            item.isEnabled = false
            return
        }

        if settings.isExcluded(bundleId) {
            item.title = "Allow \(name) Capture"
        } else {
            item.title = "Exclude \(name) from Capture"
        }
        item.isEnabled = true
    }

    /// Enable/disable saved history menu items based on availability.
    private func refreshSavedAvailability() {
        guard let menu = statusItem?.menu else { return }

        let openItem = menu.item(withTag: MenuItemTags.openSavedHistory)
        let savedCountItem = menu.item(withTag: MenuItemTags.savedCount)
        let clearItem = menu.item(withTag: MenuItemTags.clearSavedHistory)

        if savedHistoryAvailable {
            openItem?.title = "Open Saved History\u{2026}"
            openItem?.isEnabled = true
            clearItem?.title = "Clear Saved History\u{2026}"
            clearItem?.isEnabled = true
        } else {
            openItem?.title = "Saved History Unavailable"
            openItem?.isEnabled = false
            if let item = savedCountItem { item.title = "Saved: unavailable" }
            clearItem?.title = "Saved History Unavailable"
            clearItem?.isEnabled = false
        }

        // Also update storage diagnostics visibility
        if let diagItem = menu.item(withTag: MenuItemTags.storageDiagnostics) {
            diagItem.isEnabled = savedHistoryAvailable
        }
    }

    // MARK: - Actions

    @objc private func openHistory() {
        onOpenHistory?()
    }

    @objc private func togglePause() {
        settings.isPaused.toggle()
        refreshPauseLabel()
        onTogglePause?()
    }

    @objc private func togglePasteMode() {
        onTogglePasteMode?()
    }

    @objc private func enableAutomaticPaste() {
        onEnableAutomaticPaste?()
    }

    @objc private func refreshAccessibilityStatus() {
        onRefreshAccessibilityStatus?()
    }

    @objc private func clearSession() {
        onClearSession?()
    }

    @objc private func completeSetup() {
        onCompleteSetup?()
    }

    @objc private func openPrivacyNotice() {
        onOpenPrivacyNotice?()
    }

    @objc private func manageExcludedApps() {
        onManageExcludedApps?()
    }

    @objc private func toggleExcludeCurrentApp() {
        onToggleExcludeCurrentApp?()
    }

    @objc private func openSavedHistory() {
        onOpenSavedHistory?()
    }

    @objc private func openPreferences() {
        onOpenPreferences?()
    }

    @objc private func clearSavedHistory() {
        onClearSavedHistory?()
    }

    @objc private func clearAllData() {
        onClearAllData?()
    }

    @objc private func openStorageDiagnostics() {
        onOpenStorageDiagnostics?()
    }

    @objc private func quit() {
        onQuit?()
    }

    // MARK: - Constants

    /// Resolve the key equivalent character from a display string.
    /// E.g. "⌘⇧V" → "v".
    private func resolveKeyEquivalent(from display: String) -> String {
        // Handle named keys first: strip modifiers and match the remainder.
        let stripped = stripModifiers(from: display)
        switch stripped {
        case "Space":  return " "
        case "\u{21A9}": return "\r"     // Return ↵ → carriage return
        case "\u{238B}": return "\u{1B}" // Escape ⎋
        case "\u{21E5}": return "\t"     // Tab ⇥
        case "\u{232B}": return String(UnicodeScalar(NSDeleteCharacter)!) // Delete ⌫
        default: break
        }

        // For single-character keys (letters, numbers, arrows), use the last
        // visible character.
        if let last = stripped.last, last.isLetter || last.isNumber {
            return String(last).lowercased()
        }

        // Arrow symbols or other specials — no key equivalent available.
        return ""
    }

    /// Remove modifier symbols from a display string.
    private func stripModifiers(from display: String) -> String {
        var result = display
        result = result.replacingOccurrences(of: "\u{2318}", with: "")  // ⌘
        result = result.replacingOccurrences(of: "\u{21E7}", with: "")  // ⇧
        result = result.replacingOccurrences(of: "\u{2325}", with: "")  // ⌥
        result = result.replacingOccurrences(of: "\u{2303}", with: "")  // ⌃
        return result
    }

    /// Resolve the modifier mask from a display string.
    /// E.g. "⌘⇧V" → [.command, .shift].
    private func resolveModifierMask(from display: String) -> NSEvent.ModifierFlags {
        var mask: NSEvent.ModifierFlags = []
        if display.contains("\u{2318}") { mask.insert(.command) }    // ⌘
        if display.contains("\u{21E7}") { mask.insert(.shift) }      // ⇧
        if display.contains("\u{2325}") { mask.insert(.option) }     // ⌥
        if display.contains("\u{2303}") { mask.insert(.control) }    // ⌃
        return mask
    }

    private enum MenuItemTags {
        static let sessionCount = 100
        static let shortcutStatus = 101
        static let pasteMode = 102
        static let enableAutoPaste = 103
        static let completeSetup = 104
        static let excludeCurrentApp = 105
        static let openSavedHistory = 106
        static let savedCount = 107
        static let clearSavedHistory = 108
        static let clearAllData = 109
        static let preferences = 110
        static let refreshAccessibility = 111
        static let storageStatus = 112
        static let storageDiagnostics = 113
    }
}
