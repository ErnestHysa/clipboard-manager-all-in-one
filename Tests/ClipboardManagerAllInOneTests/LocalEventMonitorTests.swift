import XCTest
import AppKit
@testable import ClipboardManagerAllInOne

/// Tests for `LocalEventMonitor`, the encapsulated NSEvent local-monitor
/// lifecycle owner introduced to fix the Cmd+S monitor leak in
/// `FloatingPanelController`.
///
/// The real `NSEvent.addLocalMonitorForEvents`/`removeMonitor` entry points
/// are injected as stubs so these tests exercise the token lifecycle without a
/// running `NSApplication` event loop. The lifecycle contract under test:
///
/// 1. A fresh monitor is not installed.
/// 2. `install` registers exactly one token.
/// 3. Re-`install` removes the previous token before adding a new one — the
///    rapid-toggle guarantee (no stacked registrations, no leak).
/// 4. `uninstall` when not installed is a safe no-op.
/// 5. Deallocation while installed removes the active token (the dealloc-leak
///    fix that the raw `Any?` field could not provide).
final class LocalEventMonitorTests: XCTestCase {

    // MARK: - Basic lifecycle

    func testFreshMonitorIsNotInstalled() {
        let monitor = LocalEventMonitor(handler: { $0 })
        XCTAssertFalse(monitor.isInstalled)
    }

    func testInstallRegistersToken() {
        var added = 0
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in added += 1; return "token-\(added)" },
            remove: { _ in }
        )
        monitor.install(matching: .keyDown)
        XCTAssertTrue(monitor.isInstalled)
        XCTAssertEqual(added, 1)
    }

    func testUninstallClearsToken() {
        var removed: [String] = []
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in "token-1" },
            remove: { removed.append(($0 as? String) ?? "") }
        )
        monitor.install(matching: .keyDown)
        monitor.uninstall()
        XCTAssertFalse(monitor.isInstalled)
        XCTAssertEqual(removed, ["token-1"])
    }

    // MARK: - Rapid toggle / re-install guarantee

    /// The headline guarantee: calling `install` twice must remove the first
    /// token before adding the second, so rapidly toggling the panel can never
    /// stack or leak monitor registrations.
    func testReinstallRemovesPreviousTokenBeforeAddingNew() {
        var removed: [String] = []
        var seq = 0
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in seq += 1; return "token-\(seq)" },
            remove: { removed.append(($0 as? String) ?? "") }
        )

        monitor.install(matching: .keyDown)   // token-1
        monitor.install(matching: .keyDown)   // removes token-1, adds token-2

        XCTAssertEqual(removed, ["token-1"])
        XCTAssertTrue(monitor.isInstalled)

        monitor.uninstall()
        XCTAssertEqual(removed, ["token-1", "token-2"])
        XCTAssertFalse(monitor.isInstalled)
    }

    /// Three rapid installs must leave exactly one active token, with the two
    /// prior tokens removed in order.
    func testTripleInstallLeavesSingleActiveToken() {
        var removed: [String] = []
        var seq = 0
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in seq += 1; return "token-\(seq)" },
            remove: { removed.append(($0 as? String) ?? "") }
        )

        monitor.install(matching: .keyDown)
        monitor.install(matching: .keyDown)
        monitor.install(matching: .keyDown)

        XCTAssertEqual(removed, ["token-1", "token-2"])
        XCTAssertTrue(monitor.isInstalled)

        monitor.uninstall()
        XCTAssertEqual(removed, ["token-1", "token-2", "token-3"])
    }

    // MARK: - Safety

    func testUninstallWhenNotInstalledIsNoOp() {
        var removeCalled = false
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in "token" },
            remove: { _ in removeCalled = true }
        )
        // Should not crash and should not invoke remove.
        monitor.uninstall()
        XCTAssertFalse(monitor.isInstalled)
        XCTAssertFalse(removeCalled)
    }

    func testUninstallIsIdempotent() {
        var removed: [String] = []
        let monitor = LocalEventMonitor(
            handler: { $0 },
            add: { _, _ in "token-1" },
            remove: { removed.append(($0 as? String) ?? "") }
        )
        monitor.install(matching: .keyDown)
        monitor.uninstall()
        monitor.uninstall()  // second uninstall is a no-op
        monitor.uninstall()  // third too
        XCTAssertEqual(removed, ["token-1"], "Only the active token should be removed once")
    }

    // MARK: - Deallocation cleanup (the leak fix)

    /// If the owning controller is deallocated while the panel is visible
    /// (monitor installed), the token must be removed in `deinit`. With the
    /// old raw `Any?` field there was no such guarantee — the registration
    /// lived on for the app's lifetime, evaluating every keyDown.
    func testDeinitRemovesActiveToken() {
        var removed: [String] = []
        do {
            let monitor = LocalEventMonitor(
                handler: { $0 },
                add: { _, _ in "token-A" },
                remove: { removed.append(($0 as? String) ?? "") }
            )
            monitor.install(matching: .keyDown)
            XCTAssertTrue(monitor.isInstalled)
        } // `monitor` deallocated here

        XCTAssertEqual(removed, ["token-A"],
                       "deinit must remove the active monitor token")
    }

    func testDeinitWhenNotInstalledDoesNotRemove() {
        var removed: [String] = []
        do {
            _ = LocalEventMonitor(
                handler: { $0 },
                add: { _, _ in "token-A" },
                remove: { removed.append(($0 as? String) ?? "") }
            )
        }
        XCTAssertTrue(removed.isEmpty,
                      "deinit of a never-installed monitor must not call remove")
    }
}
