import Foundation
import ServiceManagement

/// Manages Launch at Login registration via the modern `SMAppService.mainApp`
/// API (macOS 13+). The legacy `SMLoginItemSetEnabled` API is not used.
///
/// `SMAppService.mainApp` is the source of truth for the actual launch-at-login
/// status. `SettingsManager.launchAtLoginDesired` may mirror the user's intent
/// in UserDefaults, but the UI must reflect what `SMAppService` reports, not
/// the mirrored value — otherwise the toggle would lie when macOS rejects the
/// registration (e.g. unsigned CLI executable not recognized as a proper app).
///
/// Launch at login is never enabled by default. It is opt-in only.
enum LoginItemManager {

    /// Whether the app is currently registered to launch at login.
    /// Reads from `SMAppService.mainApp.status` — not from UserDefaults.
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// The raw `SMAppService` status. Exposed for diagnostics / Preferences UI.
    static var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    /// Enable or disable launch at login. Throws a `LoginItemError` with a
    /// user-facing message if registration fails — the caller decides how to
    /// surface it (Preferences shows it inline; it never crashes the app).
    static func setEnabled(_ enabled: Bool) throws {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            throw LoginItemError.registrationFailed(error.localizedDescription)
        }
    }

    /// Convenience for `setEnabled(true)`.
    static func enable() throws { try setEnabled(true) }

    /// Convenience for `setEnabled(false)`.
    static func disable() throws { try setEnabled(false) }

    /// Map an `SMAppService.Status` to a short user-facing label.
    /// Pure function — safe to unit test without touching the system service.
    static func statusLabel(for status: SMAppService.Status) -> String {
        switch status {
        case .enabled:
            return "Enabled"
        case .notRegistered:
            return "Not enabled"
        case .notFound:
            // macOS does not recognize the app as a registrable login item.
            // Common for unsigned SwiftPM executables run outside a .app bundle.
            return "Not available (app not recognized as a login item)"
        case .requiresApproval:
            return "Requires approval in System Settings"
        @unknown default:
            return "Unknown status"
        }
    }
}

/// Errors thrown by `LoginItemManager`. The `errorDescription` is suitable for
/// direct display to the user.
enum LoginItemError: LocalizedError {
    /// Registration or unregistration with `SMAppService` failed.
    case registrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .registrationFailed(let detail):
            return "Could not change Launch at Login. \(detail)"
        }
    }
}
