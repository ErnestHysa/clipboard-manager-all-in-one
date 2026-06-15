import Foundation
import AppKit

/// SettingsManager owns all user-facing settings persisted via UserDefaults.
///
/// MVP skeleton: only pause state is stored. Full UserSettings struct is
/// added as settings grow.
@MainActor
final class SettingsManager {

    static let shared = SettingsManager()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Capture State

    var isPaused: Bool {
        get { defaults.bool(forKey: Keys.isPaused) }
        set { defaults.set(newValue, forKey: Keys.isPaused) }
    }

    // MARK: - Session

    var sessionHistoryLimit: Int {
        get {
            let stored = defaults.integer(forKey: Keys.sessionHistoryLimit)
            return stored == 0 ? 100 : stored
        }
        set { defaults.set(newValue, forKey: Keys.sessionHistoryLimit) }
    }

    private enum Keys {
        static let isPaused = "isPaused"
        static let sessionHistoryLimit = "sessionHistoryLimit"
    }
}
