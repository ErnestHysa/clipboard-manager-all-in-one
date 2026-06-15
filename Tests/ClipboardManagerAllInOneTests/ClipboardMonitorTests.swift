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
}
