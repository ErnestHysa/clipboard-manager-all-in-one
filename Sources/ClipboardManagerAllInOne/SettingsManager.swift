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

    // MARK: - Paste Mode

    var pasteMode: PasteMode {
        get {
            let raw = defaults.string(forKey: Keys.pasteMode) ?? PasteMode.copyOnly.rawValue
            return PasteMode(rawValue: raw) ?? .copyOnly
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.pasteMode) }
    }

    // MARK: - App Exclusions

    /// Bundle identifiers excluded from clipboard capture.
    /// Changes from these apps are skipped before pasteboard content is read.
    var excludedBundleIdentifiers: [String] {
        get {
            defaults.stringArray(forKey: Keys.excludedBundleIdentifiers) ?? []
        }
    }

    func addExcludedApp(bundleIdentifier: String) {
        let trimmed = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var current = excludedBundleIdentifiers
        guard !current.contains(trimmed) else { return }
        current.append(trimmed)
        defaults.set(current, forKey: Keys.excludedBundleIdentifiers)
    }

    func removeExcludedApp(bundleIdentifier: String) {
        var current = excludedBundleIdentifiers
        current.removeAll { $0 == bundleIdentifier }
        defaults.set(current, forKey: Keys.excludedBundleIdentifiers)
    }

    func clearExcludedApps() {
        defaults.set([], forKey: Keys.excludedBundleIdentifiers)
    }

    /// Returns true if the given bundle identifier is excluded from capture.
    /// Nil or empty input is never excluded — unknown sources are captured.
    func isExcluded(_ bundleIdentifier: String?) -> Bool {
        guard let id = bundleIdentifier, !id.isEmpty else { return false }
        return excludedBundleIdentifiers.contains(id)
    }

    private enum Keys {
        static let isPaused = "isPaused"
        static let sessionHistoryLimit = "sessionHistoryLimit"
        static let pasteMode = "pasteMode"
        static let excludedBundleIdentifiers = "excludedBundleIdentifiers"
    }
}
