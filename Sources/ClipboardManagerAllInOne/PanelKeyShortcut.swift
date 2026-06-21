import AppKit

/// Pure classification of the keyboard shortcuts the Quick Switcher panel
/// intercepts at the AppKit level via `LocalEventMonitor`.
///
/// **Why this type exists.** The panel's `keyShortcutMonitor` handler in
/// `FloatingPanelController` classifies incoming `NSEvent.keyDown` events
/// into one of two actions (dismiss via Escape, or toggle-save via Cmd+S).
/// That classification was originally inline in the monitor closure, which
/// made it impossible to unit-test without a running `NSApplication` event
/// loop and a synthetic first responder. Extracting it into a pure static
/// function pins the "which key code → which action" contract in tests.
///
/// This is the testable surface of the AppKit Escape/Cmd+S backstop. The
/// skill documents that SwiftUI's `.onKeyPress` is unreliable when a
/// `TextField` holds focus in a borderless panel on macOS 15.4+, so the
/// `LocalEventMonitor` is the authoritative path. A regression in the
/// classification logic here would silently break Escape dismissal — the
/// exact UX regression this type guards against.
enum PanelKeyShortcut {

    /// The panel-level action a classified key event should trigger.
    enum Action: Equatable {
        /// Escape (keyCode 53). Routes to `FloatingPanelController.hidePanel()`.
        case dismiss
        /// Cmd+S. Posts `.quickSwitcherCmdSPressed` for the SwiftUI view to
        /// toggle the selected row's saved state.
        case toggleSaveSelected
    }

    /// kVK_Escape from Carbon.HIToolbox.Events.h. Hardcoded rather than
    /// imported because pulling the full Carbon framework for one constant
    /// is overkill, and the value (53) has been stable since the classic
    /// Mac OS. Documented here so the magic number is traceable.
    static let escapeKeyCode: UInt16 = 53

    /// Classify a key-down event into a panel shortcut action.
    ///
    /// - Parameters:
    ///   - keyCode: The hardware key code from `NSEvent.keyCode`.
    ///   - modifierFlags: The modifier flags from `NSEvent.modifierFlags`.
    ///   - charactersIgnoringModifiers: The unmodified glyph from
    ///     `NSEvent.charactersIgnoringModifiers` (may be nil for some events).
    /// - Returns: The matching `.dismiss` or `.toggleSaveSelected` action,
    ///   or `nil` if the event is not a panel-level shortcut (in which case
    ///   the caller passes the event through unchanged).
    ///
    /// This overload takes raw values rather than an `NSEvent` so the
    /// classification is fully unit-testable without constructing synthetic
    /// `NSEvent` instances — the `NSEvent(keyEvent:...)` initializer is
    /// fragile across SDK versions and requires a graphics context.
    static func action(
        keyCode: UInt16,
        modifierFlags: NSEvent.ModifierFlags,
        charactersIgnoringModifiers: String?
    ) -> Action? {
        if keyCode == escapeKeyCode {
            return .dismiss
        }
        if modifierFlags.contains(.command),
           charactersIgnoringModifiers?.lowercased() == "s" {
            return .toggleSaveSelected
        }
        return nil
    }

    /// Convenience overload: classify directly from an `NSEvent`. Used by
    /// the monitor handler in `FloatingPanelController`. Extracts the three
    /// decision values and forwards to the raw-value overload above.
    static func action(for event: NSEvent) -> Action? {
        action(
            keyCode: event.keyCode,
            modifierFlags: event.modifierFlags,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers
        )
    }
}
