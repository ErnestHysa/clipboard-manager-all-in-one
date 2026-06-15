import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class PasteModeTests: XCTestCase {

    /// Default paste mode must be copyOnly.
    func testDefaultIsCopyOnly() {
        let defaults = UserDefaults(suiteName: "test-paste-mode-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    /// Paste mode persists across SettingsManager instances using the same UserDefaults.
    func testPasteModePersists() {
        let suite = "test-paste-persist-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!

        let settings1 = SettingsManager(defaults: defaults)
        settings1.pasteMode = .pasteDirectly

        // Simulate a new app launch: new SettingsManager, same UserDefaults
        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)
        XCTAssertEqual(settings2.pasteMode, .pasteDirectly)
    }

    /// Switching back to copyOnly persists.
    func testSwitchBackToCopyOnly() {
        let defaults = UserDefaults(suiteName: "test-paste-back-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.pasteMode = .pasteDirectly
        XCTAssertEqual(settings.pasteMode, .pasteDirectly)

        settings.pasteMode = .copyOnly
        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    /// Corrupted/unknown stored value falls back to copyOnly.
    func testUnknownValueFallsBackToCopyOnly() {
        let defaults = UserDefaults(suiteName: "test-paste-unknown-\(UUID().uuidString)")!
        defaults.set("nonsense", forKey: "pasteMode")
        let settings = SettingsManager(defaults: defaults)
        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    /// Display names are human-readable.
    func testDisplayNames() {
        XCTAssertEqual(PasteMode.copyOnly.displayName, "Copy Only")
        XCTAssertEqual(PasteMode.pasteDirectly.displayName, "Automatic Paste")
    }
}
