import AppKit
import Foundation

/// Runs the developer / QA lifecycle shell scripts from inside the app.
///
/// Two operations, both wired to the "Developer QA" Preferences section:
///
/// 1. `resetAccessibilityPermissions()` — runs `tccutil reset` for this
///    bundle id, then relaunches the app. Used when macOS is stuck on a
///    stale Accessibility grant after a rebuild.
///
/// 2. `triggerRebuildAndRelaunch()` — spawns `Scripts/dev-update-relaunch.sh`
///    as a detached process, passing this app's PID, then terminates the app.
///    The detached script waits for the PID to exit, rebuilds, resets TCC,
///    and relaunches — mimicking an app update lifecycle.
///
/// All shell work goes through `Process`. The relaunch script is launched
/// detached (no `waitUntilExit`) with its stdio redirected to a log file so
/// it survives the app's termination and never breaks on a closed pipe.
///
/// `@MainActor` because every entry point ends in `NSApplication.shared.terminate`,
/// which is main-actor-isolated, and every caller (UI button -> view-model
/// callback) is already on the main actor.
@MainActor
enum DeveloperToolsManager {

    /// Canonical bundle id. Falls back to the live bundle id at runtime so a
    /// re-bundled dev build still targets the right app.
    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.local.clipboard-manager-all-in-one"
    }

    /// Where the rebuilt app lands (matches `install-local-qa.sh`).
    static var installedAppPath: String {
        "\(NSHomeDirectory())/Applications/ClipboardManagerAllInOne.app"
    }

    /// Log file for the detached rebuild script. Lets the developer inspect
    /// a failed rebuild after the fact.
    static var updateLogPath: String {
        "\(NSTemporaryDirectory())clipboard-manager-dev-update.log"
    }

    /// Project root that owns `Scripts/`. Resolved in priority order:
    ///   1. `CLIPBOARD_MANAGER_PROJECT_DIR` env var (portability / tests).
    ///   2. Walk up from the running bundle to find a source tree.
    ///   3. The canonical local dev path.
    static var projectDirectory: URL {
        if let env = ProcessInfo.processInfo.environment["CLIPBOARD_MANAGER_PROJECT_DIR"] {
            return URL(fileURLWithPath: env)
        }
        var url = URL(fileURLWithPath: Bundle.main.bundlePath)
        for _ in 0..<8 {
            if FileManager.default.fileExists(
                atPath: url.appendingPathComponent("Scripts/install-local-qa.sh").path
            ) {
                return url
            }
            url = url.deletingLastPathComponent()
        }
        return URL(fileURLWithPath: "/Users/ernest/Desktop/clipboard-manager-all-in-one")
    }

    /// Path to the detached rebuild/relaunch script.
    static var devUpdateScriptPath: String {
        projectDirectory
            .appendingPathComponent("Scripts/dev-update-relaunch.sh")
            .path
    }

    // MARK: - Public entry points

    /// Reset the macOS TCC Accessibility grant for this bundle id, then
    /// relaunch the app. The app terminates as the final step so the relaunched
    /// instance starts clean and re-prompts for permission.
    static func resetAccessibilityPermissions() {
        runTCCReset()
        relaunchAndTerminate()
    }

    /// Spawn the detached rebuild/relaunch script with this app's PID, then
    /// terminate immediately so the script can replace the running binary.
    static func triggerRebuildAndRelaunch() {
        guard FileManager.default.isExecutableFile(atPath: devUpdateScriptPath) else {
            NSLog("[DeveloperToolsManager] dev-update-relaunch.sh not found or not executable at \(devUpdateScriptPath)")
            relaunchAndTerminate()
            return
        }

        let pid = ProcessInfo.processInfo.processIdentifier
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [devUpdateScriptPath, "\(pid)"]

        // Redirect stdio to a log file so the detached script keeps writing
        // after this app exits (a Pipe owned by Process would close on dealloc
        // and break the script with SIGPIPE).
        attachLog(to: process)

        do {
            try process.run()
            NSLog("[DeveloperToolsManager] launched dev-update-relaunch.sh for PID \(pid); log at \(updateLogPath)")
        } catch {
            NSLog("[DeveloperToolsManager] failed to launch update script: \(error.localizedDescription)")
        }

        // Do NOT waitUntilExit — the script's first step is to wait for this
        // PID to die. Terminate now so it can proceed.
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Internals

    /// Run `tccutil reset Accessibility <bundle-id>` synchronously. Blocks the
    /// main thread briefly (~1s), which is acceptable because the app is about
    /// to relaunch anyway.
    static func runTCCReset() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", "Accessibility", bundleIdentifier]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8), !output.isEmpty {
                NSLog("[DeveloperToolsManager] tccutil: \(output.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
        } catch {
            NSLog("[DeveloperToolsManager] tccutil reset failed: \(error.localizedDescription)")
        }
    }

    /// Open the installed app, then terminate this instance.
    static func relaunchAndTerminate() {
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = [installedAppPath]
        do {
            try open.run()
        } catch {
            NSLog("[DeveloperToolsManager] relaunch (open) failed: \(error.localizedDescription)")
        }
        NSApplication.shared.terminate(nil)
    }

    /// Redirect the given process's stdout/stderr to the update log file,
    /// creating / truncating it first so each run starts clean.
    private static func attachLog(to process: Process) {
        let logURL = URL(fileURLWithPath: updateLogPath)
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        if let handle = try? FileHandle(forWritingTo: logURL) {
            process.standardOutput = handle
            process.standardError = handle
        } else {
            // Fall back to /dev/null — never leave stdio unset, or the app
            // can crash trying to write to a closed inherited descriptor.
            process.standardOutput = FileHandle(forWritingAtPath: "/dev/null")
            process.standardError = FileHandle(forWritingAtPath: "/dev/null")
        }
    }
}
