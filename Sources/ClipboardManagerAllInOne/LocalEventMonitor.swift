import AppKit

/// Owns a single app-local `NSEvent` monitor token with guaranteed cleanup.
///
/// `NSEvent.addLocalMonitorForEvents(matching:handler:)` returns an opaque
/// token that the system does **not** automatically release when the
/// registering object is deallocated. Before this helper existed, the Quick
/// Switcher's Cmd+S monitor lived as a raw `Any?` on
/// `FloatingPanelController`. That worked for the show/hide toggle path
/// (install always removes first), but if the controller were ever torn down
/// while the panel was visible, the token would leak for the lifetime of the
/// app, evaluating every `keyDown` against a `weak self` that is already nil.
///
/// This type centralizes the install/remove lifecycle and, critically, removes
/// the token in `deinit` so a monitor can never leak — including rapid
/// toggling of the panel, where every install replaces the previous token.
///
/// `deinit` here is intentionally `nonisolated` (this is a plain reference
/// type, not `@MainActor`). This sidesteps the Swift 6 strict-concurrency
/// problem that prevents `@MainActor` controllers from tearing down non-Sendable
/// observer tokens in their own `deinit` (see the documented constraint on
/// `PreferencesWindowController`). The token is `Any` (Sendable), so reading it
/// from `deinit` is sound. Callers (`FloatingPanelController`) install/remove
/// from the main actor, matching `NSEvent`'s main-thread contract.
///
/// The matching/handling predicate is supplied by the caller; this type owns
/// only the token lifecycle. The real `NSEvent` add/remove entry points are
/// injected (defaulting to the system implementations) so the lifecycle is
/// fully unit-testable without a running `NSApplication` event loop.
final class LocalEventMonitor {

    /// The opaque monitor token returned by the add entry point, or nil when
    /// no monitor is installed.
    private var token: Any?

    /// The caller's predicate. Returns nil to consume the event, or the event
    /// to pass it through unchanged.
    private let handler: (NSEvent) -> NSEvent?

    /// Registers a monitor for the given mask. Defaults to the real
    /// `NSEvent.addLocalMonitorForEvents(matching:handler:)`.
    private let add: (NSEvent.EventTypeMask, @escaping (NSEvent) -> NSEvent?) -> Any

    /// Unregisters a previously returned token. Defaults to
    /// `NSEvent.removeMonitor(_:)`.
    private let remove: (Any) -> Void

    /// - Parameters:
    ///   - handler: The matching/handling predicate.
    ///   - add: Injected monitor-registration entry point (testable).
    ///   - remove: Injected monitor-unregistration entry point (testable).
    init(
        handler: @escaping (NSEvent) -> NSEvent?,
        add: @escaping (NSEvent.EventTypeMask, @escaping (NSEvent) -> NSEvent?) -> Any
            = NSEvent.addLocalMonitorForEvents(matching:handler:),
        remove: @escaping (Any) -> Void
            = { NSEvent.removeMonitor($0) }
    ) {
        self.handler = handler
        self.add = add
        self.remove = remove
    }

    /// Install the monitor for the given event mask.
    ///
    /// Always removes any previously installed token first, so repeated calls
    /// and rapid toggle cycles can never stack registrations. Safe to call
    /// when already installed.
    func install(matching mask: NSEvent.EventTypeMask) {
        removeCurrentToken()
        token = add(mask, handler)
    }

    /// Remove the current monitor if one is installed. Safe to call when not
    /// installed (no-op).
    func uninstall() {
        removeCurrentToken()
    }

    /// Whether a monitor is currently installed.
    var isInstalled: Bool { token != nil }

    private func removeCurrentToken() {
        if let token {
            remove(token)
            self.token = nil
        }
    }

    deinit {
        // The system never auto-removes a local monitor token. Without this,
        // a controller deallocated while the panel was visible would leave the
        // registration alive for the rest of the process.
        if let token {
            remove(token)
        }
    }
}
