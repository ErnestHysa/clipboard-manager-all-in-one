import AppKit
import SwiftUI

/// Posted when Cmd+S is intercepted at the AppKit level while the Quick
/// Switcher panel is key. The hosted SwiftUI view listens via `.onReceive`
/// and toggles the save state of its selected row.
///
/// This is the panel-level keyboard tracking block that backs Cmd+S.
/// SwiftUI's `.onKeyPress(keys: ["s"])` alone is unreliable on macOS 15.4+
/// when the search TextField holds keyboard focus — the event may be
/// absorbed by the first responder before reaching the container's
/// `.onKeyPress` handler. The local `NSEvent` monitor fires before the
/// responder chain, guaranteeing delivery.
extension Notification.Name {
    static let quickSwitcherCmdSPressed = Notification.Name("QuickSwitcherCmdSPressed")
}

/// Manages the Quick Switcher floating panel.
///
/// Creates an NSPanel hosting SwiftUI, positions it near the cursor,
/// and handles show/hide. The panel uses floating level and can join
/// all Spaces including fullscreen auxiliaries.
@MainActor
final class FloatingPanelController {

    private weak var coordinator: AppCoordinator?
    private var panel: NSPanel?
    private var hostingController: NSHostingController<QuickSwitcherView>?
    private var closeWorkItem: DispatchWorkItem?

    /// Local NSEvent monitor that intercepts Cmd+S while the panel is key.
    /// Installed in `showPanel`, removed in `hidePanel`. This is the
    /// AppKit-level backup for the SwiftUI `.onKeyPress` handler — see
    /// the note on `quickSwitcherCmdSPressed`.
    ///
    /// Owned through `LocalEventMonitor`, which guarantees the monitor token
    /// is removed even if this controller is deallocated while the panel is
    /// visible (the token would otherwise leak for the app's lifetime). The
    /// monitor object is created lazily on first install because its handler
    /// captures `self`.
    private var cmdSMonitor: LocalEventMonitor?

    static let panelWidth: CGFloat = 420
    static let panelHeight: CGFloat = 480
    private let margin: CGFloat = 8

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    // MARK: - Show / Hide

    func toggle() {
        if panel?.isVisible == true {
            hidePanel()
        } else {
            showPanel()
        }
    }

    func showPanel() {
        closeWorkItem?.cancel()
        closeWorkItem = nil

        if panel == nil {
            createPanel()
        }

        // Reset the view for clean state each time
        resetView()

        positionNearCursor()
        panel?.makeKeyAndOrderFront(nil)
        installCmdSMonitor()
    }

    func hidePanel() {
        removeCmdSMonitor()
        panel?.orderOut(nil)
    }

    // MARK: - Panel Creation

    private func createPanel() {
        let rect = NSRect(
            x: 0,
            y: 0,
            width: Self.panelWidth,
            height: Self.panelHeight
        )

        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.titled, .fullSizeContentView, .closable],
            backing: .buffered,
            defer: false
        )

        panel.title = "Clipboard History"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = NSColor.windowBackgroundColor
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        // Ensure the panel becomes the key window when shown so that
        // keyboard events are delivered reliably on macOS 15.4+.
        // NSPanel's default for becomesKeyOnlyIfNeeded can prevent
        // .onKeyPress handlers from receiving events.
        panel.becomesKeyOnlyIfNeeded = false

        self.panel = panel
    }

    private func resetView() {
        guard let sessionStore = coordinator?.sessionStore else { return }
        guard let coordinator = coordinator else { return }

        let savedAvailable = coordinator.savedStore.isAvailable
        let mode = SettingsManager.shared.pasteMode
        let axTrusted = AccessibilityPermissionController.isTrusted()

        let primaryLabel = Self.primaryActionLabel(mode: mode, axTrusted: axTrusted)
        let hint = Self.footerHint(mode: mode, axTrusted: axTrusted)

        let view = QuickSwitcherView(
            sessionStore: sessionStore,
            footerHint: hint,
            modeLabel: primaryLabel,
            isSavedHistoryAvailable: savedAvailable,
            onPrimaryAction: { [weak self] entry in
                self?.handleSelect(entry)
            },
            onDismiss: { [weak self] in
                self?.hidePanel()
            },
            onToggleSave: { [weak coordinator] entry in
                coordinator?.toggleSave(entry) ?? ""
            },
            onRemoveSaved: { [weak coordinator] entry in
                coordinator?.removeSaved(entry) ?? ""
            },
            onDeleteFromSession: { [weak coordinator] entry in
                coordinator?.deleteEntryFromSession(entry)
            },
            onSearchSaved: { [weak self] query in
                self?.coordinator?.showSavedHistory(query: query)
            }
        )

        let hosting = NSHostingController(rootView: view)
        panel?.contentViewController = hosting
        self.hostingController = hosting
    }

    /// Verb used in the primary action affordance, e.g. "Copy" or "Paste".
    /// In Automatic Paste mode without Accessibility, falls back to "Copy"
    /// because direct paste cannot succeed.
    static func primaryActionLabel(mode: PasteMode, axTrusted: Bool) -> String {
        switch mode {
        case .copyOnly:
            return "Copy"
        case .pasteDirectly:
            return axTrusted ? "Paste" : "Copy"
        }
    }

    /// Footer hint shown on the right side of the Quick Switcher footer.
    /// Phase 8A: explicit about star click, ⌘S, and Accessibility fallback.
    static func footerHint(mode: PasteMode, axTrusted: Bool) -> String {
        switch mode {
        case .copyOnly:
            return "Click item to copy \u{2022} Click star to save \u{2022} \u{2318}S saves selected"
        case .pasteDirectly:
            if axTrusted {
                return "Click item to paste \u{2022} Click star to save \u{2022} \u{2318}S saves selected"
            } else {
                return "Click item to copy \u{2014} Accessibility needed for automatic paste \u{2022} Click star to save"
            }
        }
    }

    // MARK: - Positioning

    /// Positions the panel near the cursor, clamped to the screen's visibleFrame.
    private func positionNearCursor() {
        guard let panel = panel else { return }

        let mouseLocation = NSEvent.mouseLocation

        // Find the screen containing the cursor
        let screen = NSScreen.screens.first { screen in
            NSMouseInRect(mouseLocation, screen.frame, false)
        } ?? NSScreen.main ?? NSScreen.screens.first

        guard let screen = screen else { return }

        let visibleFrame = screen.visibleFrame
        let panelSize = panel.frame.size

        // Center on cursor
        var x = mouseLocation.x - panelSize.width / 2
        var y = mouseLocation.y - panelSize.height / 2

        // Clamp to visible frame with margin
        x = max(visibleFrame.minX + margin, min(x, visibleFrame.maxX - panelSize.width - margin))
        y = max(visibleFrame.minY + margin, min(y, visibleFrame.maxY - panelSize.height - margin))

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - Selection

    private func handleSelect(_ entry: ClipboardEntry) {
        Task { [weak self] in
            await self?.coordinator?.handleSelection(entry)
        }
    }

    /// Replace panel content with a brief confirmation, then close after 0.9s.
    func showConfirmation(message: String) {
        guard let panel = panel else { return }

        panel.contentViewController = NSHostingController(
            rootView: CopyConfirmationView(message: message)
        )

        closeWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.hidePanel()
        }
        closeWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: workItem)
    }

    // MARK: - Cmd+S Local Monitor

    /// Install an app-local NSEvent monitor that intercepts Cmd+S while
    /// the Quick Switcher panel is the key window. The monitor posts
    /// `quickSwitcherCmdSPressed`, which the hosted SwiftUI view receives
    /// via `.onReceive` to toggle the selected row's saved state.
    ///
    /// This guarantees Cmd+S delivery independent of SwiftUI's `.onKeyPress`
    /// propagation, which is unreliable when the search TextField holds
    /// keyboard focus on macOS 15.4+.
    private func installCmdSMonitor() {
        if cmdSMonitor == nil {
            cmdSMonitor = LocalEventMonitor { [weak self] event in
                // Pull the Cmd+S decision from the event in the non-isolated
                // handler (NSEvent is non-Sendable, so it cannot cross into a
                // @MainActor context). Only the panel key-window check needs
                // the main actor. Local monitors dispatch synchronously on the
                // main thread, so the hop is always sound.
                let isCmdS = event.modifierFlags.contains(.command)
                    && event.charactersIgnoringModifiers?.lowercased() == "s"
                guard isCmdS else { return event }

                let panelIsKey = MainActor.assumeIsolated {
                    self?.panel?.isKeyWindow == true
                }
                guard panelIsKey else { return event }

                NotificationCenter.default.post(name: .quickSwitcherCmdSPressed, object: nil)
                return nil
            }
        }
        cmdSMonitor?.install(matching: .keyDown)
    }

    private func removeCmdSMonitor() {
        cmdSMonitor?.uninstall()
    }
}

// MARK: - Copy Confirmation View

private struct CopyConfirmationView: View {
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 36))
                .foregroundStyle(.green)
            Text(message)
                .font(.headline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
        }
        .frame(width: FloatingPanelController.panelWidth, height: FloatingPanelController.panelHeight)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
