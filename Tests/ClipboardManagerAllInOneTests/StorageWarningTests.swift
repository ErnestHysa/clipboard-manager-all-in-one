import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for the saved-history warning threshold logic.
/// The threshold is advisory — no pruning, no hard cap.
@MainActor
final class StorageWarningTests: XCTestCase {

    // MARK: - Default Threshold

    func testDefaultThresholdIs1000() {
        let defaults = UserDefaults(suiteName: "test-warn-default-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertEqual(settings.savedHistoryWarningItemCount, 1000)
    }

    // MARK: - Below Threshold

    func testBelowThresholdNoWarning() {
        let defaults = UserDefaults(suiteName: "test-warn-below-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertFalse(settings.shouldWarnForSavedHistoryCount(0))
        XCTAssertFalse(settings.shouldWarnForSavedHistoryCount(1))
        XCTAssertFalse(settings.shouldWarnForSavedHistoryCount(500))
        XCTAssertFalse(settings.shouldWarnForSavedHistoryCount(999))
    }

    // MARK: - At Threshold (Exact Boundary)

    func testAtThresholdTriggersWarning() {
        let defaults = UserDefaults(suiteName: "test-warn-exact-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(1000))
    }

    // MARK: - Above Threshold

    func testAboveThresholdTriggersWarning() {
        let defaults = UserDefaults(suiteName: "test-warn-above-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(1001))
        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(5000))
        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(100_000))
    }

    // MARK: - Custom Threshold

    func testCustomThresholdBoundary() {
        let defaults = UserDefaults(suiteName: "test-warn-custom-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.savedHistoryWarningItemCount = 5

        XCTAssertFalse(settings.shouldWarnForSavedHistoryCount(4))
        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(5))
        XCTAssertTrue(settings.shouldWarnForSavedHistoryCount(10))
    }

    func testCustomThresholdZeroFallsBackToDefault() {
        let defaults = UserDefaults(suiteName: "test-warn-zero-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.savedHistoryWarningItemCount = 0

        // Setting to 0 should read back as default (1000)
        XCTAssertEqual(settings.savedHistoryWarningItemCount, 1000)
    }

    // MARK: - Persistence

    func testThresholdPersistsAcrossInstances() {
        let suite = "test-warn-persist-\(UUID().uuidString)"
        let defaults1 = UserDefaults(suiteName: suite)!
        let settings1 = SettingsManager(defaults: defaults1)
        settings1.savedHistoryWarningItemCount = 250

        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)

        XCTAssertEqual(settings2.savedHistoryWarningItemCount, 250)
        XCTAssertTrue(settings2.shouldWarnForSavedHistoryCount(250))
        XCTAssertFalse(settings2.shouldWarnForSavedHistoryCount(249))
    }
}
