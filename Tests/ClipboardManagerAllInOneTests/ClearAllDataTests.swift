import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for the components exercised by "Clear All Data":
/// - SettingsManager.resetAllSettings()
/// - PrivacyReminderManager.reset()
/// - SavedHistoryStore.clearAll()
/// - SessionHistoryStore.clear() + clearAllSavedMarkers()
///
/// These are the building blocks. The AppCoordinator-level orchestration
/// (stopping capture, showing onboarding) is covered by manual QA.
@MainActor
final class ClearAllDataTests: XCTestCase {

    // MARK: - Settings Reset

    func testResetClearsExcludedApps() {
        let defaults = UserDefaults(suiteName: "test-clear-excl-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        settings.addExcludedApp(bundleIdentifier: "com.test.app1")
        settings.addExcludedApp(bundleIdentifier: "com.test.app2")
        XCTAssertEqual(settings.excludedBundleIdentifiers.count, 2)

        settings.resetAllSettings()

        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    func testResetSetsPasteModeToCopyOnly() {
        let defaults = UserDefaults(suiteName: "test-clear-mode-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.pasteMode = .pasteDirectly

        settings.resetAllSettings()

        XCTAssertEqual(settings.pasteMode, .copyOnly)
    }

    func testResetSetsPausedToFalse() {
        let defaults = UserDefaults(suiteName: "test-clear-pause-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.isPaused = true

        settings.resetAllSettings()

        XCTAssertFalse(settings.isPaused)
    }

    func testResetRestoresDefaultSessionLimit() {
        let defaults = UserDefaults(suiteName: "test-clear-limit-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.sessionHistoryLimit = 50

        settings.resetAllSettings()

        XCTAssertEqual(settings.sessionHistoryLimit, 100)
    }

    func testResetPersistsAcrossInstances() {
        let suite = "test-clear-persist-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)
        settings.addExcludedApp(bundleIdentifier: "com.test.app")
        settings.pasteMode = .pasteDirectly
        settings.isPaused = true

        settings.resetAllSettings()

        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)

        XCTAssertTrue(settings2.excludedBundleIdentifiers.isEmpty)
        XCTAssertEqual(settings2.pasteMode, .copyOnly)
        XCTAssertFalse(settings2.isPaused)
    }

    // MARK: - Launch at Login desired-state mirror (Phase 7)

    func testLaunchAtLoginDesiredDefaultsFalse() {
        let defaults = UserDefaults(suiteName: "test-lai-default-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertFalse(settings.launchAtLoginDesired)
    }

    func testLaunchAtLoginDesiredPersists() {
        let suite = "test-lai-persist-\(UUID().uuidString)"
        let defaults1 = UserDefaults(suiteName: suite)!
        let settings1 = SettingsManager(defaults: defaults1)
        settings1.launchAtLoginDesired = true

        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)

        XCTAssertTrue(settings2.launchAtLoginDesired)
    }

    func testResetClearsLaunchAtLoginDesired() {
        let defaults = UserDefaults(suiteName: "test-lai-reset-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.launchAtLoginDesired = true

        settings.resetAllSettings()

        XCTAssertFalse(settings.launchAtLoginDesired)
    }

    // MARK: - Warning threshold reset (Phase 7 fix)

    func testResetRestoresDefaultWarningThreshold() {
        let defaults = UserDefaults(suiteName: "test-warn-reset-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        settings.savedHistoryWarningItemCount = 50

        settings.resetAllSettings()

        XCTAssertEqual(settings.savedHistoryWarningItemCount, 1000)
    }

    // MARK: - Onboarding Reset

    func testResetClearsOnboardingAcknowledgement() {
        let defaults = UserDefaults(suiteName: "test-clear-onboard-\(UUID().uuidString)")!
        let privacy = PrivacyReminderManager(defaults: defaults)
        privacy.acknowledge()
        XCTAssertFalse(privacy.requiresOnboarding)

        privacy.reset()

        XCTAssertTrue(privacy.requiresOnboarding)
        XCTAssertFalse(privacy.privacyReminderAcknowledged)
        XCTAssertFalse(privacy.hasCompletedOnboarding)
    }

    func testRequiresOnboardingTrueAfterReset() {
        let defaults = UserDefaults(suiteName: "test-clear-req-\(UUID().uuidString)")!
        let privacy = PrivacyReminderManager(defaults: defaults)
        privacy.acknowledge()

        privacy.reset()

        XCTAssertTrue(privacy.requiresOnboarding)
    }

    // MARK: - Saved History Clear

    func testClearAllRemovesAllSavedRecords() throws {
        let store = SavedHistoryStore.makeInMemory()
        _ = try store.save(makeEntry(text: "one"))
        _ = try store.save(makeEntry(text: "two"))
        _ = try store.save(makeEntry(text: "three"))
        XCTAssertEqual(store.savedCount, 3)

        try store.clearAll()

        XCTAssertEqual(store.savedCount, 0)
        XCTAssertTrue(try store.fetchAll().isEmpty)
    }

    // MARK: - Session Clear

    func testSessionClearRemovesAllEntries() {
        let session = SessionHistoryStore(limit: 100)
        session.add(makeEntry(text: "alpha"))
        session.add(makeEntry(text: "beta"))
        XCTAssertEqual(session.count, 2)

        session.clear()
        session.clearAllSavedMarkers()

        XCTAssertEqual(session.count, 0)
        XCTAssertTrue(session.entries.isEmpty)
    }

    func testClearAllSavedMarkersRemovesAllSessionMarkers() {
        let session = SessionHistoryStore(limit: 100)
        session.add(makeEntry(text: "one"))
        session.add(makeEntry(text: "two"))
        session.markSaved(contentHash: ClipboardNormalizer.computeHash("one"), savedEntryID: UUID())
        session.markSaved(contentHash: ClipboardNormalizer.computeHash("two"), savedEntryID: UUID())

        session.clearAllSavedMarkers()

        for entry in session.entries {
            XCTAssertNil(entry.savedEntryID)
        }
    }

    // MARK: - Helpers

    private func makeEntry(text: String) -> ClipboardEntry {
        ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: ClipboardNormalizer.computeHash(text),
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: text.utf8.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }
}
