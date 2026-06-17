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

    // MARK: - Storage Warning

    /// Saved-history item count at which a non-blocking "getting large"
    /// warning appears. Default 1000. No hard cap is enforced.
    var savedHistoryWarningItemCount: Int {
        get {
            let stored = defaults.integer(forKey: Keys.savedHistoryWarningItemCount)
            return stored == 0 ? 1000 : stored
        }
        set { defaults.set(newValue, forKey: Keys.savedHistoryWarningItemCount) }
    }

    /// Phase 15: Blob storage warning threshold in bytes (default 250 MB).
    var savedBlobWarningBytes: Int64 {
        get {
            let stored = defaults.integer(forKey: Keys.savedBlobWarningBytes)
            return stored == 0 ? 262_144_000 : Int64(stored)
        }
        set { defaults.set(Int(newValue), forKey: Keys.savedBlobWarningBytes) }
    }

    /// Phase 15: Blob storage critical threshold in bytes (default 1 GB).
    var savedBlobCriticalBytes: Int64 {
        get {
            let stored = defaults.integer(forKey: Keys.savedBlobCriticalBytes)
            return stored == 0 ? 1_073_741_824 : Int64(stored)
        }
        set { defaults.set(Int(newValue), forKey: Keys.savedBlobCriticalBytes) }
    }

    /// Returns true when the saved-history item count meets or exceeds the
    /// warning threshold. Advisory only — no pruning or hard cap.
    func shouldWarnForSavedHistoryCount(_ count: Int) -> Bool {
        count >= savedHistoryWarningItemCount
    }

    // MARK: - Launch at Login (desired state mirror)

    /// The user's desired launch-at-login state, mirrored in UserDefaults.
    ///
    /// `SMAppService.mainApp` is the source of truth for the actual status.
    /// This value only records intent — it is useful when macOS reports
    /// `.requiresApproval` or registration fails, so the app can remember
    /// what the user wanted. The Preferences UI must always display the value
    /// reported by `LoginItemManager.isEnabled`, not this mirror.
    var launchAtLoginDesired: Bool {
        get { defaults.bool(forKey: Keys.launchAtLoginDesired) }
        set { defaults.set(newValue, forKey: Keys.launchAtLoginDesired) }
    }

    // MARK: - Global Shortcut (Phase 8C)

    /// The user's chosen global shortcut for opening the Quick Switcher.
    /// Stored as JSON-encoded `ShortcutDefinition` in UserDefaults.
    /// If decoding fails (corrupted data, missing key), returns the default.
    var globalShortcut: ShortcutDefinition {
        get {
            guard let data = defaults.data(forKey: Keys.globalShortcut) else {
                return .defaultQuickSwitcher
            }
            do {
                return try JSONDecoder().decode(ShortcutDefinition.self, from: data)
            } catch {
                return .defaultQuickSwitcher
            }
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.globalShortcut)
            }
        }
    }

    /// Reset the global shortcut to the default Cmd+Shift+V.
    func resetGlobalShortcutToDefault() {
        globalShortcut = .defaultQuickSwitcher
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

    // MARK: - Nuclear Reset

    /// Reset all app-specific settings to defaults. Called by "Clear All Data".
    /// Does NOT touch the SwiftData store files — record deletion is handled
    /// separately by SavedHistoryStore.clearAll(). Also does NOT unregister
    /// the launch-at-login item — that is handled by LoginItemManager so the
    /// SMAppService source of truth stays consistent.
    func resetAllSettings() {
        for key in [
            Keys.isPaused,
            Keys.sessionHistoryLimit,
            Keys.pasteMode,
            Keys.excludedBundleIdentifiers,
            Keys.savedHistoryWarningItemCount,
            Keys.launchAtLoginDesired,
            Keys.globalShortcut,
            Keys.savedBlobWarningBytes,
            Keys.savedBlobCriticalBytes,
        ] {
            defaults.removeObject(forKey: key)
        }
    }

    private enum Keys {
        static let isPaused = "isPaused"
        static let sessionHistoryLimit = "sessionHistoryLimit"
        static let pasteMode = "pasteMode"
        static let excludedBundleIdentifiers = "excludedBundleIdentifiers"
        static let savedHistoryWarningItemCount = "savedHistoryWarningItemCount"
        static let launchAtLoginDesired = "launchAtLoginDesired"
        static let globalShortcut = "globalShortcut"
        static let savedBlobWarningBytes = "savedBlobWarningBytes"
        static let savedBlobCriticalBytes = "savedBlobCriticalBytes"
    }
}
