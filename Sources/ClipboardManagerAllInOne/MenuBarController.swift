import AppKit

/// Manages the NSStatusItem and its dropdown NSMenu.
///
/// All status item and menu work happens on the main actor.
@MainActor
final class MenuBarController: NSObject {

    private var statusItem: NSStatusItem!
    private let settings: SettingsManager

    // Callbacks wired by AppCoordinator
    var onOpenHistory: (() -> Void)?
    var onTogglePause: (() -> Void)?
    var onTogglePasteMode: (() -> Void)?
    var onEnableAutomaticPaste: (() -> Void)?
    var onClearSession: (() -> Void)?
    var onQuit: (() -> Void)?

    init(settings: SettingsManager) {
        self.settings = settings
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

        statusItem.menu = buildMenu()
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

        menu.addItem(.separator())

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
        let sessionItem = NSMenuItem(title: "Session: 0 items", action: nil, keyEquivalent: "")
        sessionItem.isEnabled = false
        sessionItem.tag = MenuItemTags.sessionCount
        menu.addItem(sessionItem)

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

        menu.addItem(.separator())

        // Quit
        let quitItem = NSMenuItem(
            title: "Quit Clipboard Manager All In One",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.isEnabled = true
        menu.addItem(quitItem)

        return menu
    }

    // MARK: - Public State Updates

    /// Update the session count shown in the menu.
    func updateSessionCount(_ count: Int) {
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: MenuItemTags.sessionCount) {
            item.title = "Session: \(count) item\(count == 1 ? "" : "s")"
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

    /// Show or hide the shortcut registration status in the menu.
    func updateShortcutStatus(available: Bool) {
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: MenuItemTags.shortcutStatus) {
            if available {
                item.isHidden = true
            } else {
                item.title = "Shortcut unavailable (\u{2318}\u{21E7}V may be in use)"
                item.isEnabled = false
                item.isHidden = false
            }
        }
    }

    /// Refresh the paste mode label and the "Enable Automatic Paste" item
    /// based on the current settings and Accessibility trust state.
    func refreshPasteModeMenu() {
        guard let menu = statusItem?.menu else { return }

        if let modeItem = menu.item(withTag: MenuItemTags.pasteMode) {
            modeItem.title = "Paste Mode: \(settings.pasteMode.displayName)"
        }

        if let enableItem = menu.item(withTag: MenuItemTags.enableAutoPaste) {
            // Show only when the user has enabled pasteDirectly but AX is not trusted.
            let needsAX = settings.pasteMode == .pasteDirectly
                          && !AccessibilityPermissionController.isTrusted()
            enableItem.isHidden = !needsAX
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

    @objc private func clearSession() {
        onClearSession?()
    }

    @objc private func quit() {
        onQuit?()
    }

    // MARK: - Constants

    private enum MenuItemTags {
        static let sessionCount = 100
        static let shortcutStatus = 101
        static let pasteMode = 102
        static let enableAutoPaste = 103
    }
}
