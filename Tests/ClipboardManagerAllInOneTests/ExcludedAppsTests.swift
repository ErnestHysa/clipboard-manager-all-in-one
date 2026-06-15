import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class ExcludedAppsTests: XCTestCase {

    /// Default excluded list is empty.
    func testDefaultIsEmpty() {
        let defaults = UserDefaults(suiteName: "test-excl-default-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    /// Adding an app stores it.
    func testAddExcludedApp() {
        let defaults = UserDefaults(suiteName: "test-excl-add-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        XCTAssertEqual(settings.excludedBundleIdentifiers, ["com.apple.Safari"])
        XCTAssertTrue(settings.isExcluded("com.apple.Safari"))
    }

    /// Adding the same app twice does not duplicate.
    func testDuplicateNotStoredTwice() {
        let defaults = UserDefaults(suiteName: "test-excl-dup-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")
        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        XCTAssertEqual(settings.excludedBundleIdentifiers.count, 1)
    }

    /// Removing an app works.
    func testRemoveExcludedApp() {
        let defaults = UserDefaults(suiteName: "test-excl-remove-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")
        settings.addExcludedApp(bundleIdentifier: "com.apple.Terminal")

        settings.removeExcludedApp(bundleIdentifier: "com.apple.Safari")

        XCTAssertEqual(settings.excludedBundleIdentifiers, ["com.apple.Terminal"])
        XCTAssertFalse(settings.isExcluded("com.apple.Safari"))
        XCTAssertTrue(settings.isExcluded("com.apple.Terminal"))
    }

    /// Clearing removes all.
    func testClearExcludedApps() {
        let defaults = UserDefaults(suiteName: "test-excl-clear-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")
        settings.addExcludedApp(bundleIdentifier: "com.apple.Terminal")

        settings.clearExcludedApps()

        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    /// isExcluded handles nil safely — never excludes unknown sources.
    func testIsExcludedHandlesNil() {
        let defaults = UserDefaults(suiteName: "test-excl-nil-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        XCTAssertFalse(settings.isExcluded(nil))
        XCTAssertFalse(settings.isExcluded(""))
        XCTAssertTrue(settings.isExcluded("com.apple.Safari"))
    }

    /// Adding empty/whitespace strings is a no-op.
    func testAddEmptyStringIsNoOp() {
        let defaults = UserDefaults(suiteName: "test-excl-empty-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "")
        settings.addExcludedApp(bundleIdentifier: "   ")

        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    /// Exclusions persist across SettingsManager instances.
    func testExclusionsPersistAcrossInstances() {
        let suite = "test-excl-persist-\(UUID().uuidString)"

        let defaults1 = UserDefaults(suiteName: suite)!
        let settings1 = SettingsManager(defaults: defaults1)
        settings1.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)

        XCTAssertEqual(settings2.excludedBundleIdentifiers, ["com.apple.Safari"])
        XCTAssertTrue(settings2.isExcluded("com.apple.Safari"))
    }
}
