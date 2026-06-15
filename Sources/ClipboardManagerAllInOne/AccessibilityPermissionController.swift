import ApplicationServices
import AppKit

/// Controls Accessibility (AX) trust checks and prompts.
///
/// Accessibility permission is required because direct paste posts a synthetic
/// Cmd+V key event (CGEvent) into the previously active application. Without AX
/// trust, CGEvent.post silently does nothing and the paste fails.
///
/// Copy-only mode does NOT require Accessibility — it only writes to
/// NSPasteboard.general, which needs no special permission.
///
/// This controller never requests AX at app launch. It only triggers the system
/// prompt when the user explicitly enables Automatic Paste or first attempts it.
enum AccessibilityPermissionController {

    /// Whether the current process is trusted for Accessibility.
    /// This is a lightweight check — it does not trigger a prompt.
    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Trigger the system Accessibility prompt exactly once.
    ///
    /// Uses kAXTrustedCheckOptionPrompt which causes macOS to show the
    /// "Accessibility" permission dialog. The call returns immediately;
    /// trust does not become true synchronously — the user must grant
    /// permission in System Settings and may need to relaunch the app.
    ///
    /// Call this only when the user explicitly enables Automatic Paste
    /// or clicks "Enable Automatic Paste…" in the menu.
    static func requestPromptIfNeeded() {
        // kAXTrustedCheckOptionPrompt is a C global that Swift 6 flags as
        // non-Sendable. Its value is the literal string "AXTrustedCheckOptionPrompt".
        // We use the literal to avoid the concurrency-safety warning.
        let options: NSDictionary = [
            "AXTrustedCheckOptionPrompt": true
        ]
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Open System Settings to Privacy & Security > Accessibility.
    /// Uses the modern URL scheme available on macOS 13+.
    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        NSWorkspace.shared.open(url ?? URL(fileURLWithPath: "/"))
    }
}
