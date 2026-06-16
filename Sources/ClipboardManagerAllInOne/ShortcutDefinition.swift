import Carbon.HIToolbox
import Foundation

/// Immutable definition of a global keyboard shortcut.
///
/// Stores Carbon virtual key codes and modifier masks so it can be passed to
/// `RegisterEventHotKey`. Also carries a human-readable display string.
///
/// Codable for UserDefaults persistence; Equatable so UI can detect changes.
struct ShortcutDefinition: Codable, Equatable, Sendable {

    /// Carbon virtual key code (e.g. kVK_ANSI_V = 9).
    let keyCode: UInt32

    /// Carbon modifier mask (e.g. cmdKey | shiftKey).
    let carbonModifiers: UInt32

    /// Human-readable display string (e.g. "⌘⇧V").
    let displayString: String

    init(keyCode: UInt32, carbonModifiers: UInt32, displayString: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.displayString = displayString
    }

    // MARK: - Default

    /// The default Quick Switcher shortcut: Cmd+Shift+V.
    static let defaultQuickSwitcher = ShortcutDefinition(
        keyCode: 9,                                    // kVK_ANSI_V
        carbonModifiers: UInt32(cmdKey | shiftKey),    // Cmd + Shift
        displayString: "\u{2318}\u{21E7}V"             // ⌘⇧V
    )

    // MARK: - Convenience

    /// True when this is the default Cmd+Shift+V shortcut.
    var isDefault: Bool {
        self == Self.defaultQuickSwitcher
    }

    /// True when Shift is the only modifier (not allowed).
    var isShiftOnly: Bool {
        let hasCmd  = (carbonModifiers & UInt32(cmdKey)) != 0
        let hasOpt  = (carbonModifiers & UInt32(optionKey)) != 0
        let hasCtrl = (carbonModifiers & UInt32(controlKey)) != 0
        let hasShift = (carbonModifiers & UInt32(shiftKey)) != 0
        return hasShift && !hasCmd && !hasOpt && !hasCtrl
    }

    /// True when no modifier is held.
    var hasNoRealModifier: Bool {
        let hasCmd  = (carbonModifiers & UInt32(cmdKey)) != 0
        let hasOpt  = (carbonModifiers & UInt32(optionKey)) != 0
        let hasCtrl = (carbonModifiers & UInt32(controlKey)) != 0
        return !hasCmd && !hasOpt && !hasCtrl
    }
}
