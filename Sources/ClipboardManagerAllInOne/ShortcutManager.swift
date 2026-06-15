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
@MainActor
final class ShortcutManager {

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var observer: NSObjectProtocol?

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

    func register(
        keyCode: UInt32 = 9,              // V on ANSI layout
        modifiers: UInt32 = UInt32(cmdKey | shiftKey)  // Cmd + Shift
    ) {
        unregister()
        lastError = nil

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
            lastError = "Failed to install event handler (OSStatus: \(installStatus))"
            #if DEBUG
            print("[ShortcutManager] \(lastError ?? "")")
            #endif
            return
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
            lastError = "Failed to register hot key (OSStatus: \(registerStatus)). Another app may be using Cmd+Shift+V."
            #if DEBUG
            print("[ShortcutManager] \(lastError ?? "")")
            #endif
            if let handler = handler {
                RemoveEventHandler(handler)
                self.eventHandler = nil
            }
            return
        }

        self.hotKeyRef = ref
        self.isRegistered = true

        #if DEBUG
        print("[ShortcutManager] Registered Cmd+Shift+V")
        #endif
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
