import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class CapturePolicyTests: XCTestCase {

    /// A source with an excluded bundle ID must be excluded.
    func testExcludedSourceIsSkipped() {
        let defaults = UserDefaults(suiteName: "test-policy-excl-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        let policy = CapturePolicy(settings: settings)
        let source = ClipboardSource(
            bundleIdentifier: "com.apple.Safari",
            displayName: "Safari",
            markerSource: nil,
            isUniversalClipboard: false,
            confidence: .frontmostAppSnapshot
        )

        XCTAssertTrue(policy.shouldExclude(source: source))
    }

    /// A source with a non-excluded bundle ID must not be excluded.
    func testNonExcludedSourceIsNotSkipped() {
        let defaults = UserDefaults(suiteName: "test-policy-ok-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        let policy = CapturePolicy(settings: settings)
        let source = ClipboardSource(
            bundleIdentifier: "com.apple.TextEdit",
            displayName: "TextEdit",
            markerSource: nil,
            isUniversalClipboard: false,
            confidence: .frontmostAppSnapshot
        )

        XCTAssertFalse(policy.shouldExclude(source: source))
    }

    /// A source with nil bundle ID must never be excluded — unknown sources
    /// are captured. This is the privacy-critical nil-safety contract.
    func testNilBundleIdNeverExcluded() {
        let defaults = UserDefaults(suiteName: "test-policy-nil-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        let policy = CapturePolicy(settings: settings)

        XCTAssertFalse(policy.shouldExclude(source: .unknown))
    }

    /// Empty bundle ID is treated the same as nil — never excluded.
    func testEmptyBundleIdNeverExcluded() {
        let defaults = UserDefaults(suiteName: "test-policy-empty-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        let policy = CapturePolicy(settings: settings)
        let source = ClipboardSource(
            bundleIdentifier: "",
            displayName: "WeirdApp",
            markerSource: nil,
            isUniversalClipboard: false,
            confidence: .unknown
        )

        XCTAssertFalse(policy.shouldExclude(source: source))
    }

    /// Removing an exclusion un-skips the source immediately.
    func testRemovingExclusionUnblocksSource() {
        let defaults = UserDefaults(suiteName: "test-policy-rm-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.apple.Safari")

        let policy = CapturePolicy(settings: settings)
        let source = ClipboardSource(
            bundleIdentifier: "com.apple.Safari",
            displayName: "Safari",
            markerSource: nil,
            isUniversalClipboard: false,
            confidence: .frontmostAppSnapshot
        )

        XCTAssertTrue(policy.shouldExclude(source: source))

        settings.removeExcludedApp(bundleIdentifier: "com.apple.Safari")
        XCTAssertFalse(policy.shouldExclude(source: source))
    }
}
