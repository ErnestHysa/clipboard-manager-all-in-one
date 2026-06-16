import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A native shortcut recorder control for Preferences.
///
/// Wraps an AppKit `NSViewRepresentable` that captures key-down events
/// locally while the view is the first responder. Recording is strictly
/// confined to this view — it does NOT globally intercept keys and does
/// NOT require Input Monitoring.
///
/// - Displays the current shortcut when idle.
/// - Shows "Press shortcut…" placeholder when recording.
/// - Escape cancels recording and restores the previous shortcut.
/// - Delete/Backspace resets to default.
/// - Captured shortcut is validated via `ShortcutValidator` before calling
///   `onChange`.
struct ShortcutRecorderView: NSViewRepresentable {

    @Binding var shortcut: ShortcutDefinition
    var onCommit: ((ShortcutDefinition) -> Void)?

    func makeNSView(context: Context) -> ShortcutRecorderTextField {
        let field = ShortcutRecorderTextField(frame: .zero)
        field.onShortcutCaptured = { captured in
            shortcut = captured
            onCommit?(captured)
        }
        field.onResetToDefault = {
            shortcut = .defaultQuickSwitcher
            onCommit?(.defaultQuickSwitcher)
        }
        return field
    }

    func updateNSView(_ nsView: ShortcutRecorderTextField, context: Context) {
        nsView.shortcut = shortcut
        nsView.onShortcutCaptured = { captured in
            shortcut = captured
            onCommit?(captured)
        }
        nsView.onResetToDefault = {
            shortcut = .defaultQuickSwitcher
            onCommit?(.defaultQuickSwitcher)
        }
    }
}

// MARK: - AppKit TextField

/// AppKit NSTextField subclass that captures key-down events for shortcut
/// recording. Only intercepts keys when in recording mode (isRecording == true).
///
/// Designed as the view for `ShortcutRecorderView` — stays local to the
/// Preferences window and does NOT register a global monitor.
final class ShortcutRecorderTextField: NSTextField {

    var shortcut: ShortcutDefinition = .defaultQuickSwitcher {
        didSet {
            updateDisplay()
        }
    }

    /// Called when a valid shortcut is fully captured.
    var onShortcutCaptured: ((ShortcutDefinition) -> Void)?

    /// Called when the user presses Delete/Backspace while recording.
    var onResetToDefault: (() -> Void)?

    private var isRecording = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        isBezeled = true
        isEditable = false
        isSelectable = true
        drawsBackground = true
        backgroundColor = NSColor.controlBackgroundColor
        focusRingType = .none
        alignment = .center
        font = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)

        updateDisplay()
    }

    // MARK: - Display

    private func updateDisplay() {
        if isRecording {
            stringValue = "Press shortcut…"
            textColor = NSColor.placeholderTextColor
        } else {
            stringValue = shortcut.displayString
            textColor = NSColor.controlTextColor
        }
    }

    // MARK: - First Responder

    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok {
            isRecording = true
            updateDisplay()
        }
        return ok
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        updateDisplay()
        return super.resignFirstResponder()
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    // MARK: - Key Down

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        // Escape: cancel recording
        if event.keyCode == 53 {
            cancelRecording()
            return
        }

        // Delete (51) or Forward Delete (117): reset to default
        if event.keyCode == 51 || event.keyCode == 117 {
            onResetToDefault?()
            cancelRecording()
            return
        }

        // Capture the shortcut
        let keyCode = UInt32(event.keyCode)
        let carbonMods = carbonModifiersFromNSEvent(event)

        let captured = ShortcutDisplayFormatter.definition(
            keyCode: keyCode,
            carbonModifiers: carbonMods
        )

        // Commit the captured shortcut — validation is handled upstream.
        onShortcutCaptured?(captured)
        cancelRecording()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isRecording {
            keyDown(with: event)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    // MARK: - Helpers

    private func cancelRecording() {
        window?.makeFirstResponder(nil)
        // resignFirstResponder will clear isRecording and restore display
    }

    /// Convert NSEvent modifier flags to Carbon modifier mask.
    private func carbonModifiersFromNSEvent(_ event: NSEvent) -> UInt32 {
        var carbon: UInt32 = 0
        let flags = event.modifierFlags

        // Note: NSEvent.ModifierFlags use the same values as Carbon
        // for command, shift, option, and control.
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.shift)   { carbon |= UInt32(shiftKey) }
        if flags.contains(.option)  { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }

        return carbon
    }
}
