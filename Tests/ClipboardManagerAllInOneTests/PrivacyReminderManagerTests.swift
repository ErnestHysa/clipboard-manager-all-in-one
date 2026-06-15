import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class PrivacyReminderManagerTests: XCTestCase {

    /// Fresh defaults — onboarding must be incomplete.
    func testDefaultsToNotAcknowledged() {
        let defaults = UserDefaults(suiteName: "test-privacy-default-\(UUID().uuidString)")!
        let manager = PrivacyReminderManager(defaults: defaults)

        XCTAssertFalse(manager.privacyReminderAcknowledged)
        XCTAssertFalse(manager.hasCompletedOnboarding)
        XCTAssertTrue(manager.requiresOnboarding)
    }

    /// After acknowledge(), both flags must be true and requiresOnboarding false.
    func testAcknowledgePersistsState() {
        let suite = "test-privacy-ack-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!

        let manager = PrivacyReminderManager(defaults: defaults)
        manager.acknowledge()

        XCTAssertTrue(manager.privacyReminderAcknowledged)
        XCTAssertTrue(manager.hasCompletedOnboarding)
        XCTAssertFalse(manager.requiresOnboarding)

        // Simulate relaunch — state persists.
        let defaults2 = UserDefaults(suiteName: suite)!
        let manager2 = PrivacyReminderManager(defaults: defaults2)
        XCTAssertTrue(manager2.privacyReminderAcknowledged)
        XCTAssertTrue(manager2.hasCompletedOnboarding)
        XCTAssertFalse(manager2.requiresOnboarding)
    }

    /// reset() clears all onboarding state.
    func testResetClearsState() {
        let defaults = UserDefaults(suiteName: "test-privacy-reset-\(UUID().uuidString)")!
        let manager = PrivacyReminderManager(defaults: defaults)

        manager.acknowledge()
        XCTAssertFalse(manager.requiresOnboarding)

        manager.reset()
        XCTAssertTrue(manager.requiresOnboarding)
        XCTAssertFalse(manager.privacyReminderAcknowledged)
        XCTAssertFalse(manager.hasCompletedOnboarding)
    }

    /// requiresOnboarding is the capture gate — it must be true before ack
    /// and false after.
    func testRequiresOnboardingTransitionsCorrectly() {
        let defaults = UserDefaults(suiteName: "test-privacy-trans-\(UUID().uuidString)")!
        let manager = PrivacyReminderManager(defaults: defaults)

        XCTAssertTrue(manager.requiresOnboarding)

        manager.privacyReminderAcknowledged = true
        XCTAssertFalse(manager.requiresOnboarding)

        manager.privacyReminderAcknowledged = false
        XCTAssertTrue(manager.requiresOnboarding)
    }
}
