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

/// Posted by `QuickSwitcherView` (via `SavedHistorySearchIntent`, Phase 18C)
/// when the user escalates the current query into Saved History — either by
/// clicking the tappable "Search Saved History" row in the empty state, or by
/// pressing `Cmd+Return` while the Quick Switcher holds a non-blank query.
///
/// `FloatingPanelController` observes this for the panel's lifetime, reads
/// `userInfo["query"]`, and routes to `AppCoordinator.showSavedHistory(query:)`
/// — the existing path that brings the Saved History window to the front and
/// pre-seeds its search bar with the query.
extension Notification.Name {
    static let quickSwitcherRequestSavedHistory =
        Notification.Name("QuickSwitcherRequestSavedHistory")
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

    /// Observer token for `.quickSwitcherRequestSavedHistory` (Phase 18C).
    /// Registered in `init`, removed in `deinit` so the token cannot outlive
    /// the controller even if the panel is never explicitly torn down.
    ///
    /// `nonisolated(unsafe)` because `NSObjectProtocol` is not `Sendable` and
    /// `deinit` on a `@MainActor` class is `nonisolated`. The token is only
    /// ever written on the main actor (in `init`/`observeSavedHistorySearchIntent`)
    /// and read once in `deinit`; by the time `deinit` runs no other reference
    /// exists, so the access is race-free.
    nonisolated(unsafe) private var savedHistorySearchObserver: NSObjectProtocol?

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

    /// Style mask for the Quick Switcher HUD panel. Exposed as a testable
    /// constant — see `HUDPanelConfigurationTests`. `.borderless` strips the
    /// title bar so `frame.size` matches the visible content rectangle (the
    /// root-cause fix for screen-edge clipping). `.nonactivatingPanel` lets
    /// the panel become the key window without activating the app, preserving
    /// the previous app for the direct-paste path.
    static let panelStyleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]

    /// Corner radius drawn by the SwiftUI HUD container (not by AppKit — the
    /// panel itself is transparent and borderless). Centralised here so the
    /// confirmation view, the switcher view, and tests agree on one value.
    static let panelCornerRadius: CGFloat = 12

    /// Hairline border drawn by the SwiftUI HUD container for definition
    /// against arbitrary wallpapers. Kept thin to match Spotlight/Raycast.
    static let panelBorderWidth: CGFloat = 0.5

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        observeSavedHistorySearchIntent()
    }

    deinit {
        // `deinit` is nonisolated on a @MainActor class, so we cannot touch
        // the property after reading it. Capture the token into a local first,
        // then remove — the standard NotificationCenter teardown pattern.
        if let observer = savedHistorySearchObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Register the observer that routes a `SavedHistorySearchIntent` (posted
    /// by the hosted view) into the coordinator's `showSavedHistory(query:)`.
    /// This is the cross-window handoff: the Quick Switcher yields focus
    /// (`hidePanel`) and the Saved History window comes front with the query
    /// pre-seeded into its search bar (the existing `showSavedHistory` path).
    private func observeSavedHistorySearchIntent() {
        savedHistorySearchObserver = NotificationCenter.default.addObserver(
            forName: .quickSwitcherRequestSavedHistory,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let query = (notification.userInfo?["query"] as? String) ?? ""
            Task { @MainActor [weak self] in
                guard let self else { return }
                // Yield the Quick Switcher so the Saved History window gets
                // focus cleanly, then bring Saved History front + pre-seed.
                self.hidePanel()
                self.coordinator?.showSavedHistory(query: query)
            }
        }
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

        // Position uses the locked constant size (see positionNearCursor),
        // then setFrame(_:display:) atomically sets both size AND origin.
        // Called AFTER resetView so the SwiftUI hosting controller is already
        // attached — any intrinsic-content-size pass it triggers cannot beat
        // the explicit setFrame that follows.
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

        // Modern borderless HUD configuration.
        //
        // The old [.titled, .fullSizeContentView] mask was the root cause of
        // the persistent screen-edge clipping: the title bar's height is part
        // of the panel's `frame.size`, so clamping on `frame.size` left the
        // visual top edge rendering under the menu bar / off-screen even when
        // the frame was technically in-bounds. Spotlight / Raycast / every
        // modern macOS overlay avoids this by using a borderless, transparent
        // panel where the SwiftUI content draws its own background, rounded
        // corners, and border. With no title-bar overhang, the frame and the
        // visible content are the same rectangle, so the pure clamping math
        // finally matches what the user sees.
        //
        // .nonactivatingPanel: the panel becomes the key window (keyboard
        //   input flows) WITHOUT activating the application. Critical for a
        //   clipboard picker — the previous app stays frontmost so the
        //   direct-paste path still has a valid target.
        // .borderless: no title bar, no chrome. SwiftUI draws everything.
        let panel = NSPanel(
            contentRect: rect,
            styleMask: Self.panelStyleMask,
            backing: .buffered,
            defer: false
        )

        // Transparent + non-opaque: the OS-provided shadow follows the
        // visible (non-clear) content drawn by SwiftUI, so the rounded
        // corners of the material background produce a correctly-shaped
        // shadow with no title-bar overhang to confuse it.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.level = .floating

        // A transient picker is positioned by the app near the cursor; it
        // should not be draggable by its background (Spotlight isn't). This
        // also prevents accidental drags from being interpreted as a re-flow
        // that triggers a follow-up setFrameOrigin.
        panel.isMovableByWindowBackground = false
        panel.isMovable = false

        // Lifecycle lock: pin min == max == desired size so neither the
        // hosting controller's intrinsic-content-size pass nor a
        // windowDidResize notification can change the panel's dimensions
        // after we set the spawn origin. This is the structural fix that
        // makes post-setFrameOrigin repositioning mathematically impossible.
        let lockedSize = NSSize(width: Self.panelWidth, height: Self.panelHeight)
        panel.minSize = lockedSize
        panel.maxSize = lockedSize

        // .canJoinAllSpaces: visible on every Space (including fullscreen apps).
        // .fullScreenAuxiliary: can share a Space with a fullscreen app without
        //   pulling the background app out of fullscreen mode.
        // .transient: may move offscreen during Spaces transition animations
        //   (the panel does not need to be visible during the animation).
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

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
    ///
    /// Lifecycle lock: we deliberately use the constant `panelWidth`/`panelHeight`
    /// (NOT `panel.frame.size`) when computing the origin, then set BOTH the
    /// origin AND size atomically via `setFrame(_:display:)`. Combined with
    /// the min==max size lock in `createPanel()`, this guarantees the panel's
    /// on-screen rectangle cannot be changed by a subsequent resize/layout
    /// pass — eliminating the post-`setFrameOrigin` repositioning that caused
    /// the live-clipping symptom even when the pure math was correct.
    private func positionNearCursor() {
        guard let panel = panel else { return }

        let mouseLocation = NSEvent.mouseLocation

        // Find the screen containing the cursor. Falls back to NSScreen.main
        // if the cursor is somehow in a gap between displays.
        let screen = NSScreen.screens.first { screen in
            NSMouseInRect(mouseLocation, screen.frame, false)
        } ?? NSScreen.main ?? NSScreen.screens.first

        guard let screen = screen else { return }

        // Use the constant target size, not panel.frame.size, so the clamp
        // math runs against the rectangle we are about to lock in.
        let panelSize = CGSize(width: Self.panelWidth, height: Self.panelHeight)

        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: mouseLocation,
            visibleFrame: screen.visibleFrame
        )

        let targetFrame = CGRect(origin: origin, size: panelSize)
        panel.setFrame(targetFrame, display: false)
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
                // Classify the key via the pure `PanelKeyShortcut` helper so
                // the "which key code → which action" contract is unit-tested
                // (see `PanelKeyShortcutTests`). Only the panel key-window
                // check and the resulting action need the main actor. NSEvent
                // is non-Sendable so it cannot cross into a @MainActor block,
                // but local monitors dispatch synchronously on the main thread,
                // so the hop is always sound.
                guard let action = PanelKeyShortcut.action(for: event) else {
                    return event
                }

                let panelIsKey = MainActor.assumeIsolated {
                    self?.panel?.isKeyWindow == true
                }
                guard panelIsKey else { return event }

                switch action {
                case .dismiss:
                    // Escape: the controller owns the dismiss path. Same
                    // teardown the close button reaches via `onDismiss`.
                    MainActor.assumeIsolated {
                        self?.hidePanel()
                    }
                    return nil
                case .toggleSaveSelected:
                    // Cmd+S: toggling saved state needs view-level context
                    // (the selected row), so route through a notification.
                    NotificationCenter.default.post(name: .quickSwitcherCmdSPressed, object: nil)
                    return nil
                }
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
        // Same HUD chrome as the main QuickSwitcher: the panel is now
        // borderless + transparent, so the SwiftUI view owns the visual
        // window shape. A material background + rounded corners + thin
        // border makes the confirmation look like the same floating window
        // rather than a flat overlay pasted on the desktop.
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: FloatingPanelController.panelCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: FloatingPanelController.panelCornerRadius)
                .strokeBorder(.quaternary, lineWidth: FloatingPanelController.panelBorderWidth)
        )
    }
}
