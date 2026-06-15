import Foundation

/// Owns the first-launch privacy acknowledgement state.
///
/// Two persisted flags:
/// - `hasCompletedOnboarding`: the user has seen and dismissed the onboarding window.
/// - `privacyReminderAcknowledged`: the user explicitly accepted the privacy notice.
///
/// Capture must not start until `privacyReminderAcknowledged` is true.
/// Both flags are set together when the user clicks "I understand — start capturing".
@MainActor
final class PrivacyReminderManager {

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Whether the user has ever completed onboarding.
    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Keys.hasCompletedOnboarding) }
        set { defaults.set(newValue, forKey: Keys.hasCompletedOnboarding) }
    }

    /// Whether the user has explicitly acknowledged the privacy notice.
    /// This is the gate for clipboard capture.
    var privacyReminderAcknowledged: Bool {
        get { defaults.bool(forKey: Keys.privacyReminderAcknowledged) }
        set { defaults.set(newValue, forKey: Keys.privacyReminderAcknowledged) }
    }

    /// True only when onboarding is incomplete — capture must not start.
    var requiresOnboarding: Bool {
        !privacyReminderAcknowledged
    }

    /// Mark onboarding complete and privacy notice acknowledged.
    /// Called when the user clicks "I understand — start capturing".
    func acknowledge() {
        privacyReminderAcknowledged = true
        hasCompletedOnboarding = true
    }

    /// Reset all privacy/onboarding state. Useful for testing or a "reset" action.
    func reset() {
        privacyReminderAcknowledged = false
        hasCompletedOnboarding = false
    }

    private enum Keys {
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let privacyReminderAcknowledged = "privacyReminderAcknowledged"
    }
}
