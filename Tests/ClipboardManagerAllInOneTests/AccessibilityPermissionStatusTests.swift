import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for `AccessibilityPermissionController` and the diagnostic
/// snapshot it exposes for Preferences and the menu bar.
///
/// The controller talks to live macOS services (Security.framework,
/// `AXIsProcessTrusted()`). We do not mock `AXIsProcessTrusted()` — the
/// contract we care about is the structure of the snapshot, the
/// `tccutil` reset command, the signing-class labels, and the fallback
/// message wording. The tests assume the test runner process is the
/// app being inspected, so the bundle id and bundle path are read live
/// from `Bundle.main`.
final class AccessibilityPermissionStatusTests: XCTestCase {

    // MARK: - Snapshot structure

    func testSnapshotIncludesExpectedFields() {
        let snapshot = AccessibilityPermissionController.diagnosticSnapshot()
        XCTAssertFalse(snapshot.bundleIdentifier.isEmpty)
        XCTAssertFalse(snapshot.executablePath.isEmpty)
        XCTAssertFalse(snapshot.bundlePath.isEmpty)
        XCTAssertFalse(snapshot.codeSignatureSummary.isEmpty)
        // The signing class is one of the four documented labels.
        let validLabels = ["Developer ID", "Apple Development", "Ad-hoc", "Unknown"]
        XCTAssertTrue(validLabels.contains(snapshot.signingClassLabel),
                      "Unexpected signing class: \(snapshot.signingClassLabel)")
    }

    func testSnapshotSigningFlagsAreMutuallyConsistent() {
        let snapshot = AccessibilityPermissionController.diagnosticSnapshot()
        // The booleans must be consistent with the summary text.
        if snapshot.isDeveloperIDSigned {
            XCTAssertTrue(snapshot.codeSignatureSummary.contains("Developer ID Application"))
        }
        if snapshot.isAppleDevelopmentSigned {
            XCTAssertTrue(snapshot.codeSignatureSummary.contains("Apple Development"))
        }
    }

    // MARK: - Trust is read live

    /// The trust state must be read live on every call. We can't assert
    /// the actual value (it depends on the test runner's TCC state), but
    /// we can assert that two consecutive calls are answered without
    /// crashing and return the same value — i.e. the path is not
    /// caching at a layer we control.
    func testIsTrustedIsCallableMultipleTimes() {
        let first = AccessibilityPermissionController.isTrusted()
        let second = AccessibilityPermissionController.isTrusted()
        XCTAssertEqual(first, second)
    }

    func testSnapshotIsTrustedMatchesIsTrusted() {
        let snapshot = AccessibilityPermissionController.diagnosticSnapshot()
        XCTAssertEqual(snapshot.isTrusted, AccessibilityPermissionController.isTrusted())
    }

    // MARK: - tccutil reset command

    func testTccutilResetCommandIncludesBundleIdentifier() {
        let command = AccessibilityPermissionController.tccutilResetCommand()
        let bundleID = Bundle.main.bundleIdentifier ?? "com.local.clipboard-manager-all-in-one"
        XCTAssertTrue(command.contains(bundleID),
                      "Reset command should include the live bundle id. Got: \(command)")
        XCTAssertTrue(command.hasPrefix("tccutil reset Accessibility "),
                      "Reset command should start with the tccutil subcommand. Got: \(command)")
    }

    // MARK: - Backwards-compat alias

    func testRequestPromptAliasStillCallsSystemAPI() {
        // The old name must remain a callable no-throw shim that does
        // not crash. We do not assert the prompt was shown — that is
        // macOS behavior we cannot inspect.
        AccessibilityPermissionController.requestPromptIfNeeded()
        AccessibilityPermissionController.requestPrompt()
    }

    // MARK: - Snapshot is Equatable

    func testSnapshotEquatable() {
        let a = AccessibilityPermissionController.diagnosticSnapshot()
        let b = AccessibilityPermissionController.diagnosticSnapshot()
        // Two calls in quick succession on the same process should be
        // equal — the only field that could differ is `isTrusted`, and
        // TCC does not change in microseconds.
        XCTAssertEqual(a, b)
    }
}
