import CoreGraphics

/// Posts a synthetic Cmd+V keystroke via CGEvent.
///
/// This requires Accessibility permission. The caller must verify trust
/// via AccessibilityPermissionController.isTrusted() before calling.
///
/// Virtual key code 9 = V on a standard ANSI keyboard layout.
enum KeyboardEventPoster {

    /// Post Cmd+V (key down + key up) to the HID event tap.
    /// Returns true only if both events were created and posted.
    static func postCommandV() -> Bool {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp   = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        else {
            return false
        }

        keyDown.flags = .maskCommand
        keyUp.flags   = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        return true
    }
}
