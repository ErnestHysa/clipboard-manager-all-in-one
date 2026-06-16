import Carbon.HIToolbox
import Foundation

/// Produces human-readable shortcut display strings from Carbon key codes and
/// modifier masks.
///
/// Supported keys: letters A–Z, numbers 0–9, Space, Return, Escape, Tab,
/// Delete, and arrow keys. Unrecognised key codes are shown as "Key <code>".
enum ShortcutDisplayFormatter {

    // MARK: - Public API

    /// Build a display string from a Carbon key code and modifier mask.
    static func displayString(keyCode: UInt32, carbonModifiers: UInt32) -> String {
        let modSymbols = modifierSymbols(carbonModifiers)
        let keySymbol = keySymbolForCode(keyCode)
        return modSymbols + keySymbol
    }

    /// Create a ShortcutDefinition from the raw Carbon values.
    static func definition(keyCode: UInt32, carbonModifiers: UInt32) -> ShortcutDefinition {
        ShortcutDefinition(
            keyCode: keyCode,
            carbonModifiers: carbonModifiers,
            displayString: displayString(keyCode: keyCode, carbonModifiers: carbonModifiers)
        )
    }

    // MARK: - Modifiers

    /// Returns modifier symbols in macOS conventional order: ⌘⇧⌥⌃
    private static func modifierSymbols(_ carbon: UInt32) -> String {
        var result = ""
        if (carbon & UInt32(cmdKey))     != 0 { result += "\u{2318}" }   // ⌘
        if (carbon & UInt32(shiftKey))   != 0 { result += "\u{21E7}" }   // ⇧
        if (carbon & UInt32(optionKey))  != 0 { result += "\u{2325}" }   // ⌥
        if (carbon & UInt32(controlKey)) != 0 { result += "\u{2303}" }   // ⌃
        return result
    }

    // MARK: - Key Codes

    /// Map plausible Carbon virtual key codes to display strings.
    private static func keySymbolForCode(_ code: UInt32) -> String {
        // Letters A–Z: kVK_ANSI_A = 0, kVK_ANSI_Z = 6, kVK_ANSI_... others up to ~25
        if let letter = letterForCode(code) { return letter }

        // Numbers 0–9: kVK_ANSI_0 = 29 through kVK_ANSI_9 = 25
        if let digit = digitForCode(code) { return digit }

        // Common named keys
        switch Int(code) {
        case 49:  return "Space"
        case 36:  return "\u{21A9}"        // Return ↵
        case 53:  return "\u{238B}"        // Escape ⎋
        case 48:  return "\u{21E5}"        // Tab ⇥
        case 51:  return "\u{232B}"        // Delete ⌫
        case 117: return "\u{2326}"        // Forward Delete ⌦
        case 123: return "\u{2190}"        // Left Arrow ←
        case 124: return "\u{2192}"        // Right Arrow →
        case 125: return "\u{2193}"        // Down Arrow ↓
        case 126: return "\u{2191}"        // Up Arrow ↑
        case 122: return "F1"
        case 120: return "F2"
        case 99:  return "F3"
        case 118: return "F4"
        case 96:  return "F5"
        case 97:  return "F6"
        case 98:  return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default:  return "Key \(code)"
        }
    }

    private static func letterForCode(_ code: UInt32) -> String? {
        // Carbon virtual key codes are NOT in alphabetical order.
        // kVK_ANSI_A = 0, S = 1, D = 2, F = 3, H = 4, G = 5, Z = 6
        switch Int(code) {
        case 0:  return "A"
        case 1:  return "S"
        case 2:  return "D"
        case 3:  return "F"
        case 4:  return "H"
        case 5:  return "G"
        case 6:  return "Z"
        case 7:  return "X"
        case 8:  return "C"
        case 9:  return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 31: return "O"
        case 32: return "U"
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 40: return "K"
        case 41: return ";"
        case 45: return "N"
        case 46: return "M"
        default: return nil
        }
    }

    private static func digitForCode(_ code: UInt32) -> String? {
        switch Int(code) {
        case 29: return "0"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 23: return "5"
        case 22: return "6"
        case 26: return "7"
        case 28: return "8"
        case 25: return "9"
        default: return nil
        }
    }
}
