import AppKit
import SwiftUI

/// Posted when the Quick Switcher panel is ordered front. The hosted SwiftUI
/// view listens via `.onReceive` and resets its search text, selection, and
/// scroll position to the top — ensuring a fresh state every time the panel
/// is opened rather than inheriting stale scroll or selection from a prior
/// session.
extension Notification.Name {
    static let quickSwitcherPanelDidOpen = Notification.Name("QuickSwitcherPanelDidOpen")
}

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
/// Creates an NSPanel hosting SwiftUI, positions it near the cursor, clamped
/// to the active screen's visible frame, and handles show/hide. The panel
/// uses floating level and can join all Spaces including fullscreen
/// auxiliaries.
@MainActor
final class FloatingPanelController {

    private weak var coordinator: AppCoordinator?
    private var panel: NSPanel?
    private var hostingController: NSHostingController<QuickSwitcherView>?
    private var closeWorkItem: DispatchWorkItem?

    /// Local NSEvent monitor that intercepts Escape and Cmd+S while the panel
    /// is key. Installed in `showPanel`, removed in `hidePanel`.
    ///
    /// Escape hides the panel directly (the controller owns the dismiss path).
    /// Cmd+S posts `quickSwitcherCmdSPressed` for the SwiftUI view to handle
    /// (toggling the selected row's saved state requires view-level context).
    ///
    /// SwiftUI's `.onKeyPress` is unreliable on macOS 15.4+ when the search
    /// TextField holds keyboard focus — both Escape and Cmd+S can be absorbed
    /// by the first responder before reaching the container's handler. This
    /// monitor fires before the responder chain, guaranteeing delivery.
    ///
    /// Owned through `LocalEventMonitor`, which guarantees the monitor token
    /// is removed even if this controller is deallocated while the panel is
    /// visible (the token would otherwise leak for the app's lifetime).
    private var keyShortcutMonitor: LocalEventMonitor?

    static let panelWidth: CGFloat = 420
    static let panelHeight: CGFloat = 480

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

        // Reset the view for clean state each time. This creates a brand-new
        // QuickSwitcherView instance so all @State properties (search text,
        // selection, feedback) start from their defaults — guaranteeing the
        // scroll position and selection snap back to the top on every open.
        resetView()

        positionNearCursor()
        panel?.makeKeyAndOrderFront(nil)
        installKeyShortcutMonitor()

        // Signal the hosted view to reset scroll/selection/focus. Belt-and-
        // suspenders alongside the fresh-view guarantee above — also makes
        // the reset intent explicit and testable.
        NotificationCenter.default.post(name: .quickSwitcherPanelDidOpen, object: nil)
    }

    func hidePanel() {
        removeKeyShortcutMonitor()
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
        // .canJoinAllSpaces: visible on every Space (including fullscreen apps).
        // .fullScreenAuxiliary: can share a Space with a fullscreen app without
        //   pulling the background app out of fullscreen mode.
        // .transient: may move offscreen during Spaces transition animations
        //   (the panel does not need to be visible during the animation).
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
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

    /// Positions the panel near the cursor, clamped to the active screen's
    /// visible frame with a 16pt margin so it never renders partially
    /// off-screen — even when the cursor is at the extreme edge or corner.
    ///
    /// Multi-monitor aware: the active screen is the one containing the mouse
    /// cursor (not necessarily the primary display). The pure clamping math
    /// is delegated to `WindowGeometry` for testability.
    private func positionNearCursor() {
        guard let panel = panel else { return }

        let mouseLocation = NSEvent.mouseLocation

        // Find the screen containing the cursor. Falls back to NSScreen.main
        // if the cursor is somehow in a gap between displays.
        let screen = NSScreen.screens.first { screen in
            NSMouseInRect(mouseLocation, screen.frame, false)
        } ?? NSScreen.main ?? NSScreen.screens.first

        guard let screen = screen else { return }

        let origin = WindowGeometry.clampedOrigin(
            panelSize: panel.frame.size,
            anchor: mouseLocation,
            visibleFrame: screen.visibleFrame
        )

        panel.setFrameOrigin(origin)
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

    // MARK: - Keyboard Shortcut Monitor (Escape + Cmd+S)

    /// Install an app-local NSEvent monitor that intercepts Escape and Cmd+S
    /// while the Quick Switcher panel is the key window.
    ///
    /// Escape calls `hidePanel()` directly — the controller owns the dismiss
    /// path. Cmd+S posts `quickSwitcherCmdSPressed`, which the hosted SwiftUI
    /// view receives via `.onReceive` to toggle the selected row's saved state.
    ///
    /// This guarantees Escape and Cmd+S delivery independent of SwiftUI's
    /// `.onKeyPress` propagation, which is unreliable when the search
    /// TextField holds keyboard focus on macOS 15.4+.
    private func installKeyShortcutMonitor() {
        if keyShortcutMonitor == nil {
            keyShortcutMonitor = LocalEventMonitor { [weak self] event in
                // Pull the key decision from the event in the non-isolated
                // handler (NSEvent is non-Sendable, so it cannot cross into
                // a @MainActor context). Only the panel key-window check and
                // the dismiss action need the main actor. Local monitors
                // dispatch synchronously on the main thread, so the hop is
                // always sound.
                let isEscape = event.keyCode == 53  // kVK_Escape
                let isCmdS = event.modifierFlags.contains(.command)
                    && event.charactersIgnoringModifiers?.lowercased() == "s"
                guard isEscape || isCmdS else { return event }

                let panelIsKey = MainActor.assumeIsolated {
                    self?.panel?.isKeyWindow == true
                }
                guard panelIsKey else { return event }

                if isEscape {
                    MainActor.assumeIsolated {
                        self?.hidePanel()
                    }
                    return nil
                }

                // Cmd+S
                NotificationCenter.default.post(name: .quickSwitcherCmdSPressed, object: nil)
                return nil
            }
        }
        keyShortcutMonitor?.install(matching: .keyDown)
    }

    private func removeKeyShortcutMonitor() {
        keyShortcutMonitor?.uninstall()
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
