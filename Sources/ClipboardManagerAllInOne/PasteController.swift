import AppKit
import Foundation

/// Owns the paste-back flow when a user selects an item from the Quick Switcher.
///
/// Two paths:
/// - **Copy-only**: writes to NSPasteboard, shows confirmation, closes panel.
/// - **Direct paste**: writes to NSPasteboard, hides panel, reactivates the
///   previous app, posts Cmd+V via CGEvent. Requires Accessibility permission.
///
/// Direct paste is best-effort. Any failure (missing AX, no previous app,
/// activation failure) silently falls back to copy-only.
@MainActor
final class PasteController {

    private let settings: SettingsManager
    private let monitor: ClipboardMonitor
    private let writer: PasteboardWriter
    private weak var panelController: FloatingPanelController?

    /// Injectable for testing. Production default checks real AX trust.
    var accessibilityChecker: () -> Bool = { AccessibilityPermissionController.isTrusted() }
    /// Injectable for testing. Production default posts a real CGEvent.
    var keyboardPoster: () -> Bool = { KeyboardEventPoster.postCommandV() }
    /// Injectable for testing. Production default uses the live diagnostic
    /// snapshot to choose the most accurate fallback message — ad-hoc
    /// builds get the "may need to be re-granted for this build" line,
    /// signed builds get the standard "needs Accessibility permission".
    var fallbackMessageProvider: () -> String = {
        let diagnostic = AccessibilityPermissionController.diagnosticSnapshot()
        if diagnostic.isAdHocSigned {
            return "Copied — Accessibility permission may need to be re-granted for this build."
        }
        return "Copied — Automatic Paste needs Accessibility permission."
    }

    init(
        settings: SettingsManager,
        monitor: ClipboardMonitor,
        writer: PasteboardWriter,
        panelController: FloatingPanelController? = nil
    ) {
        self.settings = settings
        self.monitor = monitor
        self.writer = writer
        self.panelController = panelController
    }

    // MARK: - Selection Handling

    func handleSelection(entry: ClipboardEntry, previousApp: NSRunningApplication?) async {
        // Always: write to pasteboard and arm suppression.
        monitor.armSelfWriteSuppression()

        guard let changeCount = writer.writeText(from: entry) else {
            panelController?.showConfirmation(message: "Could not copy — this item has no text.")
            return
        }

        // Precise suppression: target the exact changeCount we produced.
        monitor.suppressChangeCount(changeCount)

        #if DEBUG
        print("[PasteController] Wrote entry to pasteboard (changeCount=\(changeCount), mode=\(settings.pasteMode.rawValue))")
        #endif

        switch settings.pasteMode {
        case .copyOnly:
            panelController?.showConfirmation(message: "Copied — press \u{2318}V to paste")

        case .pasteDirectly:
            await attemptDirectPaste(previousApp: previousApp)
        }
    }

    // MARK: - Direct Paste

    private func attemptDirectPaste(previousApp: NSRunningApplication?) async {
        // 1. Accessibility must be trusted. If not, fall back silently.
        //    We re-check immediately before posting so a stale UI state
        //    cannot cause a CGEvent to silently drop on the floor.
        guard accessibilityChecker() else {
            let message = fallbackMessageProvider()
            panelController?.showConfirmation(message: message)
            return
        }

        // 2. previousApp must exist and still be running.
        //    Nil happens when the switcher was opened from the menu bar
        //    rather than the global hotkey.
        guard let app = previousApp, !app.isTerminated else {
            panelController?.showConfirmation(message: "Copied — press \u{2318}V to paste")
            return
        }

        // 3. Re-check trust one more time right before we re-activate the
        //    previous app. The first check above is correct, but a slow
        //    activation could let the user toggle the permission off
        //    between the read and the post. This is cheap (an AX call)
        //    and removes a race window. If the user revoked trust, fall
        //    back to copy-only with a clear message.
        guard accessibilityChecker() else {
            let message = fallbackMessageProvider()
            panelController?.showConfirmation(message: message)
            return
        }

        // All preconditions met. Hide the panel before activation so it
        // doesn't interfere with focus transfer.
        panelController?.hidePanel()

        let targetPID = app.processIdentifier

        // Reactivate the previous app.
        //
        // NSRunningApplication.activate(options:) is deprecated since macOS 14,
        // but as of macOS 15 there is no direct non-deprecated replacement for
        // activating ANOTHER application. NSApplication.activate() (macOS 14+)
        // only activates the current process. yieldActivation(to:) is cooperative
        // and may not force the target to frontmost. The deprecated API remains
        // the most reliable mechanism, so we use it.
        let activated = app.activate(options: .activateAllWindows)

        guard activated else {
            // Activation returned false. Item is on the clipboard;
            // user can paste manually.
            #if DEBUG
            print("[PasteController] Activation returned false for PID \(targetPID)")
            #endif
            return
        }

        // Poll for up to ~300ms (10 × 30ms) waiting for the target to
        // become frontmost. Do not block the main thread — use Task.sleep.
        for _ in 0..<10 {
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == targetPID {
                // Target is frontmost. Post Cmd+V.
                let posted = keyboardPoster()
                #if DEBUG
                print("[PasteController] Cmd+V posted: \(posted)")
                #endif
                return
            }
            try? await Task.sleep(nanoseconds: 30_000_000)
        }

        // Target did not become frontmost within the polling window.
        // Item remains on the clipboard; user can paste manually.
        #if DEBUG
        print("[PasteController] Target PID \(targetPID) did not become frontmost within 300ms")
        #endif
    }
}
