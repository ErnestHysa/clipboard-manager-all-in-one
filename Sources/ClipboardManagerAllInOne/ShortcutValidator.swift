import Carbon.HIToolbox
import Foundation

/// Structured result of shortcut validation.
enum ShortcutValidationResult: Equatable {
    /// Shortcut is valid and can be registered.
    case valid

    /// Shortcut can be registered but has a noteworthy concern (e.g. Cmd+Shift+V
    /// that may conflict with Paste and Match Style).
    case warning(String)

    /// Shortcut is rejected and must not be registered.
    case invalid(String)
}

/// Validates shortcut definitions before registration.
///
/// Rules enforced:
/// - Must have at least one real modifier (Command, Option, or Control).
/// - Shift alone is not allowed.
/// - Plain keys (no modifier) are not allowed.
/// - Cmd+V, Cmd+Q, Cmd+W, Cmd+Tab, Cmd+Space are forbidden (system conflicts).
/// - Cmd+Shift+V produces a warning (Paste and Match Style conflict).
enum ShortcutValidator {

    /// Validate a candidate shortcut. Returns `.valid`, `.warning(...)`, or
    /// `.invalid(...)`.
    static func validate(_ shortcut: ShortcutDefinition) -> ShortcutValidationResult {
        // Must have at least one real modifier.
        if shortcut.hasNoRealModifier {
            if (shortcut.carbonModifiers & UInt32(shiftKey)) != 0 {
                return .invalid("Shift+V cannot be used because it would block normal typing.")
            }
            return .invalid("A shortcut must include at least Command, Option, or Control.")
        }

        // Forbidden system shortcuts — detected by key code + modifiers.
        let code = shortcut.keyCode

        // Cmd+V (kVK_ANSI_V = 9)
        if code == 9 && isCmdOnly(shortcut) {
            return .invalid("⌘V is reserved for Paste and cannot be used.")
        }

        // Cmd+Q (kVK_ANSI_Q = 12)
        if code == 12 && isCmdOnly(shortcut) {
            return .invalid("⌘Q is reserved for Quit and cannot be used.")
        }

        // Cmd+W (kVK_ANSI_W = 13)
        if code == 13 && isCmdOnly(shortcut) {
            return .invalid("⌘W is reserved for Close Window and cannot be used.")
        }

        // Cmd+Tab (kVK_Tab = 48)
        if code == 48 && isCmdOnly(shortcut) {
            return .invalid("⌘Tab is reserved for App Switcher and cannot be used.")
        }

        // Cmd+Space (kVK_Space = 49)
        if code == 49 && isCmdOnly(shortcut) {
            return .invalid("⌘Space is reserved for Spotlight and cannot be used.")
        }

        // Cmd+Shift+V — warning (may conflict with Paste and Match Style)
        if shortcut == .defaultQuickSwitcher {
            return .warning("\u{2318}\u{21E7}V may conflict with Paste and Match Style.")
        }

        return .valid
    }

    // MARK: - Helpers

    private static func isCmdOnly(_ shortcut: ShortcutDefinition) -> Bool {
        return shortcut.carbonModifiers == UInt32(cmdKey)
    }
}
