import Carbon.HIToolbox
import Foundation

extension Notification.Name {
    static let hotKeyPressed = Notification.Name("ClipboardManagerHotKeyPressed")
}

/// Manages a global keyboard shortcut via Carbon RegisterEventHotKey.
///
/// Carbon hot keys do NOT require Accessibility or Input Monitoring permission.
/// This is a stable legacy API commonly used for this purpose.
///
/// Default shortcut: Cmd+Shift+V (keyCode 9 on ANSI layout).
///
/// Phase 8C: supports dynamic shortcut updates. Unregisters the old hotkey
/// before registering a new one. Persisted via SettingsManager.
@MainActor
final class ShortcutManager {

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var observer: NSObjectProtocol?

    /// The shortcut that is currently registered (or was last attempted).
    /// Nil until the first registration succeeds.
    private(set) var currentShortcut: ShortcutDefinition?

    /// Called when the shortcut is triggered.
    var onTrigger: (() -> Void)?

    /// Set if registration fails. UI can display this.
    private(set) var lastError: String?

    /// Whether the shortcut is currently registered.
    private(set) var isRegistered: Bool = false

    init() {
        // Observe the notification posted by the C callback.
        // This bridges the non-isolated Carbon callback to the main actor.
        // queue: .main guarantees the closure runs on the main thread.
        observer = NotificationCenter.default.addObserver(
            forName: .hotKeyPressed,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.onTrigger?()
            }
        }
    }

    // MARK: - Registration

    /// Register a shortcut. Unregisters any previously registered hotkey first.
    ///
    /// - Parameter shortcut: The shortcut definition to register.
    /// - Returns: true if registration succeeded, false otherwise.
    ///   lastError is set on failure.
    @discardableResult
    func register(_ shortcut: ShortcutDefinition) -> Bool {
        unregister()
        lastError = nil

        let keyCode = shortcut.keyCode
        let modifiers = shortcut.carbonModifiers

        // Step 1: Install the carbon event handler
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        var handler: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            shortcutEventHandlerCallback,
            1,
            &eventSpec,
            nil,
            &handler
        )

        guard installStatus == noErr else {
            let msg = "Failed to install event handler (OSStatus: \(installStatus))"
            lastError = msg
            #if DEBUG
            print("[ShortcutManager] \(msg)")
            #endif
            return false
        }

        self.eventHandler = handler

        // Step 2: Register the specific hot key
        // Four-char code 'CLBM' = CLipBoard Manager
        let hotKeyID = EventHotKeyID(
            signature: OSType(0x434C424D),
            id: UInt32(1)
        )

        var ref: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        guard registerStatus == noErr else {
            let msg = "Shortcut unavailable — another app may already use \(shortcut.displayString)."
            lastError = msg
            #if DEBUG
            print("[ShortcutManager] \(msg)")
            #endif
            if let handler = handler {
                RemoveEventHandler(handler)
                self.eventHandler = nil
            }
            return false
        }

        self.hotKeyRef = ref
        self.currentShortcut = shortcut
        self.isRegistered = true

        #if DEBUG
        print("[ShortcutManager] Registered \(shortcut.displayString)")
        #endif

        return true
    }

    /// Convenience: register the default shortcut (Cmd+Shift+V).
    func registerDefault() {
        register(.defaultQuickSwitcher)
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
        isRegistered = false
    }

    /// Clean up all resources. Called by AppCoordinator on app termination.
    func cleanup() {
        unregister()
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
    }
}

// MARK: - Carbon C Callback

/// C-compatible callback for Carbon event handler.
/// Cannot capture context — uses NotificationCenter to bridge to Swift.
private let shortcutEventHandlerCallback: @convention(c) (
    EventHandlerCallRef?,
    EventRef?,
    UnsafeMutableRawPointer?
) -> OSStatus = { (_, _, _) in
    DispatchQueue.main.async {
        NotificationCenter.default.post(name: .hotKeyPressed, object: nil)
    }
    return noErr
}
