import AppKit
import Foundation

/// Tracks the last application that was active before our own process.
///
/// When the user clicks the menu bar item, our app briefly becomes frontmost,
/// which clobbers `NSWorkspace.frontmostApplication`. This tracker listens to
/// `didActivateApplicationNotification` and remembers the most recent app that
/// is NOT us, so menu labels like "Exclude Safari from Capture" and paste-back
/// targeting can use a reliable "previous app" reference.
@MainActor
final class ActiveApplicationTracker {

    /// Snapshot of the last external (non-self) app to activate.
    struct ActiveApp: Sendable {
        let bundleIdentifier: String?
        let localizedName: String?
        let processIdentifier: pid_t
    }

    private(set) var lastExternalApp: ActiveApp?

    private var observer: NSObjectProtocol?
    private let ownPID: pid_t

    init(ownPID: pid_t = NSRunningApplication.current.processIdentifier) {
        self.ownPID = ownPID
    }

    func start() {
        guard observer == nil else { return }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            // Extract Sendable primitives before crossing into the main actor
            // closure. NSRunningApplication itself is not Sendable.
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication else { return }
            let pid = app.processIdentifier
            let bundleId = app.bundleIdentifier
            let name = app.localizedName
            MainActor.assumeIsolated {
                self?.recordActivation(pid: pid, bundleId: bundleId, name: name)
            }
        }

        // Seed with the current frontmost app if it's not us.
        seedFromFrontmost()
    }

    func stop() {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            self.observer = nil
        }
    }

    // MARK: - Internal

    private func handleActivation(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication else { return }

        if app.processIdentifier == ownPID {
            return
        }

        lastExternalApp = ActiveApp(
            bundleIdentifier: app.bundleIdentifier,
            localizedName: app.localizedName,
            processIdentifier: app.processIdentifier
        )
    }

    /// Called from the notification observer with already-extracted primitives.
    private func recordActivation(pid: pid_t, bundleId: String?, name: String?) {
        if pid == ownPID { return }

        lastExternalApp = ActiveApp(
            bundleIdentifier: bundleId,
            localizedName: name,
            processIdentifier: pid
        )
    }

    private func seedFromFrontmost() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        if app.processIdentifier == ownPID { return }

        lastExternalApp = ActiveApp(
            bundleIdentifier: app.bundleIdentifier,
            localizedName: app.localizedName,
            processIdentifier: app.processIdentifier
        )
    }

    /// Test-only injection point.
    func setLastExternalAppForTesting(_ app: ActiveApp?) {
        lastExternalApp = app
    }
}
