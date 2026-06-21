import XCTest
@testable import ClipboardManagerAllInOne

@MainActor
final class ClipboardMonitorTests: XCTestCase {

    /// Self-write suppression arms before a copy-back write and prevents
    /// the monitor from re-capturing its own pasteboard write.
    func testSelfWriteSuppressionArms() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-monitor-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-self-write-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        XCTAssertFalse(monitor.isSelfWriteSuppressed)

        monitor.armSelfWriteSuppression()
        XCTAssertTrue(monitor.isSelfWriteSuppressed)
    }

    /// Self-write suppression is not active before arming.
    func testSelfWriteSuppressionNotActiveByDefault() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-default-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-default-sup-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        XCTAssertFalse(monitor.isSelfWriteSuppressed)
    }

    // MARK: - Pause / Resume (Performance Hardening)

    /// start() creates an active poll timer.
    func testStartActivatesPolling() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-start-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-start-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        XCTAssertFalse(monitor.isPolling)
        monitor.start()
        XCTAssertTrue(monitor.isPolling)
        monitor.stop()
    }

    /// setPaused(true) fully invalidates the poll timer.
    func testSetPausedTrueStopsPolling() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-pause-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-pause-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        monitor.start()
        XCTAssertTrue(monitor.isPolling)

        monitor.setPaused(true)
        XCTAssertFalse(monitor.isPolling, "Poll timer must be invalidated when paused")
    }

    /// setPaused(false) recreates the poll timer after pausing.
    func testSetPausedFalseResumesPolling() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-resume-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-resume-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        monitor.start()
        monitor.setPaused(true)
        XCTAssertFalse(monitor.isPolling)

        monitor.setPaused(false)
        XCTAssertTrue(monitor.isPolling, "Poll timer must be recreated on resume")
    }

    /// Calling start() while paused should not create a timer.
    func testStartWhilePausedDoesNotPoll() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-start-paused-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-sp-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        monitor.setPaused(true)
        monitor.start()
        XCTAssertFalse(monitor.isPolling, "start() must be a no-op when paused")
    }

    /// Poll interval and tolerance are exposed for energy auditing.
    func testPollIntervalConstants() {
        XCTAssertEqual(ClipboardMonitor.pollInterval, 0.5)
        XCTAssertGreaterThan(ClipboardMonitor.pollTolerance, 0, "Tolerance must be > 0 for OS coalescing")
    }

    /// setPaused is idempotent — calling pause twice doesn't crash.
    func testSetPausedIsIdempotent() {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-idem-\(UUID().uuidString)"))
        pb.clearContents()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-idem-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        monitor.start()
        monitor.setPaused(true)
        monitor.setPaused(true)  // Should not crash
        XCTAssertFalse(monitor.isPolling)

        monitor.setPaused(false)
        monitor.setPaused(false)  // Should not crash or create duplicate
        XCTAssertTrue(monitor.isPolling)
    }
}
