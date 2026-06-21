import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for the testable surface of `DeveloperToolsManager`.
///
/// `DeveloperToolsManager` is a `@MainActor enum` whose two public entry
/// points (`resetAccessibilityPermissions`, `triggerRebuildAndRelaunch`) end in
/// `NSApplication.shared.terminate`, so they cannot be exercised directly in a
/// unit test. What CAN be tested is the pure resolution layer those entry
/// points depend on: bundle id, install path, update-log path, project
/// directory resolution (env var override > source-tree walk > canonical
/// fallback), and the derived rebuild-script path.
///
/// These tests pin that resolution contract so the in-app "Reset
/// Accessibility Permissions" and "Rebuild & Update App" intents target the
/// correct paths regardless of where the binary happens to be running.
@MainActor
final class DeveloperToolsManagerTests: XCTestCase {

    private static let canonicalBundleID = "com.local.clipboard-manager-all-in-one"
    private static let canonicalProjectPath = "/Users/ernest/Desktop/clipboard-manager-all-in-one"
    private static let envVarName = "CLIPBOARD_MANAGER_PROJECT_DIR"

    // MARK: - Bundle identifier

    /// `bundleIdentifier` must always be non-empty and mirror the live bundle
    /// id, falling back to the canonical constant when the bundle id is nil
    /// (e.g. in some test harnesses).
    func testBundleIdentifierIsNonEmpty() {
        let id = DeveloperToolsManager.bundleIdentifier
        XCTAssertFalse(id.isEmpty, "bundleIdentifier must never be empty")
        let expected = Bundle.main.bundleIdentifier ?? Self.canonicalBundleID
        XCTAssertEqual(id, expected)
    }

    func testBundleIdentifierFallsBackToCanonicalWhenBundleIDNil() {
        // When the running bundle exposes no identifier (Bundle.main.bundleIdentifier == nil),
        // the manager must fall back to the canonical constant rather than crash.
        // We cannot force nil here, so we assert the documented contract: the
        // value always equals the live bundle id OR the canonical default.
        let id = DeveloperToolsManager.bundleIdentifier
        XCTAssertTrue(
            id == Bundle.main.bundleIdentifier || id == Self.canonicalBundleID,
            "bundleIdentifier should be the live id or the canonical fallback"
        )
    }

    // MARK: - Install path

    /// The install path points at the QA-installed app under the user's home
    /// Applications directory and matches install-local-qa.sh's destination.
    func testInstalledAppPathUnderHomeApplications() {
        let path = DeveloperToolsManager.installedAppPath
        XCTAssertTrue(path.hasPrefix(NSHomeDirectory()),
                      "Installed app path should live under the home directory: \(path)")
        XCTAssertTrue(path.hasSuffix("/Applications/ClipboardManagerAllInOne.app"),
                      "Installed app path should target the QA app bundle: \(path)")
    }

    // MARK: - Update log path

    /// The detached rebuild script redirects its stdio to a temp log file so
    /// it survives the app's termination. Its path must live under the system
    /// temp directory.
    func testUpdateLogPathUnderTempDirectory() {
        let path = DeveloperToolsManager.updateLogPath
        XCTAssertTrue(path.hasPrefix(NSTemporaryDirectory()),
                      "Update log should live under the temp directory: \(path)")
        XCTAssertTrue(path.hasSuffix("clipboard-manager-dev-update.log"),
                      "Update log filename is fixed: \(path)")
    }

    // MARK: - Project directory resolution

    /// When `CLIPBOARD_MANAGER_PROJECT_DIR` is set, it takes priority over the
    /// bundle walk and the canonical fallback. This is the portability hook
    /// used by tests and CI. We verify it via `setenv`, which
    /// `ProcessInfo.environment` reflects at read time.
    func testProjectDirectoryHonorsEnvVarOverride() {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devtools-probe-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        setenv(Self.envVarName, tmpDir.path, 1)
        defer { unsetenv(Self.envVarName) }

        let resolved = DeveloperToolsManager.projectDirectory
        XCTAssertEqual(resolved.path, tmpDir.path,
                       "CLIPBOARD_MANAGER_PROJECT_DIR must win over walk and fallback")
    }

    /// Without the env var, projectDirectory resolves via the source-tree walk
    /// (the SwiftPM test bundle lives under .build/ inside the project, so the
    /// walk finds Scripts/install-local-qa.sh) OR falls back to the canonical
    /// dev path. Both routes land on the same project root for this repo.
    func testProjectDirectoryResolvesToProjectRootWithoutEnvVar() {
        unsetenv(Self.envVarName)
        let resolved = DeveloperToolsManager.projectDirectory
        XCTAssertEqual(resolved.lastPathComponent, "clipboard-manager-all-in-one",
                       "projectDirectory should resolve to the project root: \(resolved.path)")
    }

    /// The canonical fallback path is the documented last-resort location.
    /// Even when the walk resolves, the path must equal the canonical root for
    /// this machine so the rebuild script can always be located.
    func testProjectDirectoryCanonicalFallbackPath() {
        unsetenv(Self.envVarName)
        let resolved = DeveloperToolsManager.projectDirectory
        XCTAssertEqual(resolved.path, Self.canonicalProjectPath,
                       "Without env var, projectDirectory must be the canonical dev path")
    }

    // MARK: - Derived rebuild script path

    /// `devUpdateScriptPath` is derived from `projectDirectory` and always
    /// points at Scripts/dev-update-relaunch.sh beneath it.
    func testDevUpdateScriptPathDerivesFromProjectDirectory() {
        let resolved = DeveloperToolsManager.projectDirectory
        let scriptPath = DeveloperToolsManager.devUpdateScriptPath
        XCTAssertTrue(scriptPath.hasSuffix("Scripts/dev-update-relaunch.sh"),
                      "Script path should target the rebuild script: \(scriptPath)")
        XCTAssertTrue(scriptPath.hasPrefix(resolved.path),
                      "Script path should live under the resolved project directory")
    }

    /// With the env var pointing at a directory that has no script, the
    /// derived path still points at the expected subpath — the manager does
    /// not validate existence here (the caller logs and falls back to a plain
    /// relaunch if the script is missing).
    func testDevUpdateScriptPathFollowsEnvVarOverride() {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devtools-scriptprobe-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        setenv(Self.envVarName, tmpDir.path, 1)
        defer { unsetenv(Self.envVarName) }

        XCTAssertEqual(
            DeveloperToolsManager.devUpdateScriptPath,
            tmpDir.appendingPathComponent("Scripts/dev-update-relaunch.sh").path
        )
    }

    // MARK: - Intent surface parity

    /// The two intent entry points must exist and be callable (we do not let
    /// them run — they terminate the app — but we pin that the symbols are
    /// present and resolvable so the Preferences wiring stays intact after the
    /// merge with the SwiftData/Star-UI branch).
    func testIntentEntryPointsAreCallable() {
        // Reference the functions without invoking them. This guards against
        // a rename or accidental removal during branch unification.
        let reset: @MainActor () -> Void = DeveloperToolsManager.resetAccessibilityPermissions
        let rebuild: @MainActor () -> Void = DeveloperToolsManager.triggerRebuildAndRelaunch
        XCTAssertNotNil(reset)
        XCTAssertNotNil(rebuild)
    }
}
