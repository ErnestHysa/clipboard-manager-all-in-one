import XCTest
import ServiceManagement
@testable import ClipboardManagerAllInOne

/// Tests for LoginItemManager.
///
/// SMAppService.mainApp is a system singleton that talks to launchd — it
/// cannot be faked without a real signed .app bundle, so actual enable/disable
/// is covered by manual QA. These tests cover the pure mapping / formatting
/// logic that the Preferences UI relies on.
@MainActor
final class LoginItemManagerTests: XCTestCase {

    // MARK: - Status label mapping (pure function)

    func testStatusLabelEnabled() {
        XCTAssertEqual(LoginItemManager.statusLabel(for: .enabled), "Enabled")
    }

    func testStatusLabelNotRegistered() {
        XCTAssertEqual(LoginItemManager.statusLabel(for: .notRegistered), "Not enabled")
    }

    func testStatusLabelNotFound() {
        // Unsigned CLI executables run outside a proper .app bundle hit this.
        let label = LoginItemManager.statusLabel(for: .notFound)
        XCTAssertTrue(label.contains("Not available"))
    }

    func testStatusLabelRequiresApproval() {
        XCTAssertEqual(
            LoginItemManager.statusLabel(for: .requiresApproval),
            "Requires approval in System Settings"
        )
    }

    // MARK: - isEnabled consistency

    /// isEnabled must agree with statusLabel(.enabled). We cannot force a
    /// specific status in the test runner, but we can assert the invariant
    /// holds for whatever the system currently reports.
    func testIsEnabledAgreesWithStatusLabel() {
        let enabled = LoginItemManager.isEnabled
        let labelSaysEnabled = LoginItemManager.statusLabel(for: LoginItemManager.status) == "Enabled"
        XCTAssertEqual(enabled, labelSaysEnabled)
    }

    // MARK: - Error formatting

    func testLoginItemErrorDescriptionContainsDetail() {
        let error = LoginItemError.registrationFailed("the disk is full")
        let desc = error.localizedDescription
        XCTAssertTrue(desc.contains("Launch at Login"))
        XCTAssertTrue(desc.contains("the disk is full"))
    }

    func testLoginItemErrorDescriptionIsUserFacing() {
        // Must never be empty — Preferences shows it directly.
        let error = LoginItemError.registrationFailed("")
        XCTAssertFalse(error.localizedDescription.isEmpty)
    }
}
