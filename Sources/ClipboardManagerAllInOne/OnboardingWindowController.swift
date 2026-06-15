import AppKit
import SwiftUI

/// Controller for the first-launch privacy / onboarding window.
///
/// The window is centered, modest, and non-fullscreen. It shows the privacy
/// notice and two buttons:
/// - "I understand — start capturing" → acknowledges privacy, starts capture
/// - "Quit" → terminates the app
///
/// Closing the window without acknowledging does NOT start capture and does
/// NOT quit the app — the user can reopen it from the menu ("Complete Setup…").
///
/// When `isAcknowledged` is true (opened later via "Privacy Notice…"), the
/// view shows the same content read-only and the primary button is a plain
/// "Close".
@MainActor
final class OnboardingWindowController {

    private var window: NSWindow?

    var onAcknowledge: (() -> Void)?
    var onQuit: (() -> Void)?

    /// Show the onboarding / privacy window.
    /// - Parameter alreadyAcknowledged: when true, the view is informational only.
    func show(alreadyAcknowledged: Bool) {
        if window == nil {
            createWindow()
        }

        let view = OnboardingView(
            alreadyAcknowledged: alreadyAcknowledged,
            onAcknowledge: { [weak self] in
                self?.window?.close()
                self?.onAcknowledge?()
            },
            onQuit: { [weak self] in
                self?.window?.close()
                self?.onQuit?()
            },
            onClose: { [weak self] in
                self?.window?.close()
            }
        )

        let hosting = NSHostingController(rootView: view)
        window?.contentViewController = hosting
        window?.center()
        window?.makeKeyAndOrderFront(nil)

        // Briefly activate so the window is visible even on first launch
        // where no other app interaction has occurred.
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    // MARK: - Window Creation

    private func createWindow() {
        let rect = NSRect(x: 0, y: 0, width: 480, height: 540)

        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Clipboard Manager"
        window.isMovableByWindowBackground = false
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = NSColor.windowBackgroundColor
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.center()

        self.window = window
    }
}
