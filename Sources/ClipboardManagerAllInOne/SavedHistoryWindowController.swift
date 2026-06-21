import AppKit
import SwiftUI

/// Window controller for the Saved History management window.
///
/// Hosts SwiftUI SavedHistoryView in a standard NSWindow.
/// Handles copy, paste, delete, and clear-all operations via SavedHistoryStore.
/// Rebuilds the view after each mutation to reflect SwiftData state.
@MainActor
final class SavedHistoryWindowController {

    private var window: NSWindow?
    private let savedStore: SavedHistoryStore
    private let sessionStore: SessionHistoryStore
    private let settings: SettingsManager
    private var initialQuery: String = ""

    /// The app that was frontmost before this window opened.
    /// Used for paste-back when the user clicks "Paste".
    private var previousApp: NSRunningApplication?

    /// Pending title-reset task from `showStatus`. Cancelled when a newer
    /// status message arrives so a stale reset can't clobber a fresher title.
    private var statusResetTask: Task<Void, Never>?

    init(
        savedStore: SavedHistoryStore,
        sessionStore: SessionHistoryStore,
        settings: SettingsManager
    ) {
        self.savedStore = savedStore
        self.sessionStore = sessionStore
        self.settings = settings
    }

    func show(initialQuery: String? = nil) {
        if let q = initialQuery { self.initialQuery = q }

        // Capture previous app before activating our window.
        let frontmost = NSWorkspace.shared.frontmostApplication
        let ourPID = NSRunningApplication.current.processIdentifier
        if frontmost?.processIdentifier != ourPID {
            previousApp = frontmost
        } else {
            previousApp = nil
        }

        if window == nil {
            createWindow()
        }

        refreshContent()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Close the window if it is currently visible. Called by Clear All Data.
    func closeWindow() {
        window?.close()
    }

    // MARK: - Content

    private func refreshContent() {
        guard savedStore.isAvailable else {
            showUnavailable()
            return
        }

        let entries = (try? savedStore.fetchAll()) ?? []
        let savedCount = savedStore.savedCount
        let canPaste = settings.pasteMode == .pasteDirectly
                        && AccessibilityPermissionController.isTrusted()

        let storageStatus = StorageInspector.currentStatus()
        let warning: String? = settings.shouldWarnForSavedHistoryCount(savedCount)
            ? "Saved history is getting large. Review or clear old items."
            : nil

        // Phase 15: determine blob info for footer
        let hasBlobItems = entries.contains { $0.kind == .image || $0.kind == .pdf }
        let blobSizeStr: String? = hasBlobItems ? storageStatus.formattedBlobDirectorySize : nil

        let view = SavedHistoryView(
            entries: entries,
            savedCount: savedCount,
            formattedStorageSize: storageStatus.formattedTotalStorageSize,
            storageWarning: warning,
            canPaste: canPaste,
            initialQuery: initialQuery,
            hasBlobItems: hasBlobItems,
            formattedBlobSize: blobSizeStr,
            onCopy: { [weak self] entry in
                self?.copyEntry(entry)
            },
            onPaste: { [weak self] entry in
                self?.pasteEntry(entry)
            },
            onDelete: { [weak self] entry in
                self?.deleteEntry(entry)
            },
            onClearAll: { [weak self] in
                self?.clearAll()
            },
            onClose: { [weak self] in
                self?.window?.close()
            }
        )

        window?.contentViewController = NSHostingController(rootView: view)
        window?.title = "Saved History"
    }

    private func showUnavailable() {
        let view = VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            Text("Saved History Unavailable")
                .font(.headline)
            Text("SwiftData could not be initialized. The app is running in memory-only mode.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: 420, height: 300)
        .background(Color(nsColor: .windowBackgroundColor))

        window?.contentViewController = NSHostingController(rootView: view)
        window?.title = "Saved History — Unavailable"
    }

    // MARK: - Actions

    private func copyEntry(_ entry: SavedHistoryEntry) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch entry.kind {
        case .url:
            // Write URL type + string fallback
            if let urlStr = entry.urlString {
                pasteboard.setString(urlStr, forType: .URL)
            }
            pasteboard.setString(entry.plainText, forType: .string)
        case .fileReference:
            // Write file URL type + string fallback
            if let fileURLs = entry.fileURLString {
                let urls: [URL] = fileURLs
                    .components(separatedBy: "\n")
                    .compactMap { URL(string: $0) }
                if !urls.isEmpty {
                    pasteboard.writeObjects(urls as [NSURL])
                }
            }
            pasteboard.setString(entry.plainText, forType: .string)
        case .plainText:
            fallthrough
        default:
            pasteboard.setString(entry.plainText, forType: .string)
        }

        showStatus("Copied \u{2014} press \u{2318}V to paste")
    }

    private func pasteEntry(_ entry: SavedHistoryEntry) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch entry.kind {
        case .url:
            if let urlStr = entry.urlString {
                pasteboard.setString(urlStr, forType: .URL)
            }
            pasteboard.setString(entry.plainText, forType: .string)
        case .fileReference:
            if let fileURLs = entry.fileURLString {
                let urls: [URL] = fileURLs
                    .components(separatedBy: "\n")
                    .compactMap { URL(string: $0) }
                if !urls.isEmpty {
                    pasteboard.writeObjects(urls as [NSURL])
                }
            }
            pasteboard.setString(entry.plainText, forType: .string)
        default:
            pasteboard.setString(entry.plainText, forType: .string)
        }

        guard AccessibilityPermissionController.isTrusted(),
              let app = previousApp, !app.isTerminated else {
            showStatus("Copied \u{2014} press \u{2318}V to paste")
            return
        }

        window?.close()
        _ = app.activate(options: .activateAllWindows)

        // Brief delay to let the target app become frontmost before posting Cmd+V.
        Task { [app] in
            for _ in 0..<10 {
                if NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier {
                    _ = KeyboardEventPoster.postCommandV()
                    return
                }
                try? await Task.sleep(nanoseconds: 30_000_000)
            }
        }
    }

    private func deleteEntry(_ entry: SavedHistoryEntry) {
        do {
            try savedStore.delete(id: entry.id)
            sessionStore.markUnsaved(contentHash: entry.contentHash)
            refreshContent()
        } catch {
            showStatus("Could not delete item")
        }
    }

    private func clearAll() {
        guard savedStore.savedCount > 0 else { return }

        let alert = NSAlert()
        alert.messageText = "Clear Saved History"
        alert.informativeText = "Delete all \(savedStore.savedCount) saved items? This cannot be undone."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Delete All")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            do {
                try savedStore.clearAll()
                sessionStore.clearAllSavedMarkers()
                refreshContent()
            } catch {
                showStatus("Could not clear saved history")
            }
        }
    }

    private func showStatus(_ message: String) {
        #if DEBUG
        print("[SavedHistory] \(message)")
        #endif
        // Brief in-window feedback via title suffix.
        window?.title = "Saved History — \(message)"
        // Cancel any pending reset so a slow, stale timer can't overwrite a
        // newer status message that arrived in the meantime.
        statusResetTask?.cancel()
        statusResetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if Task.isCancelled { return }
            self?.window?.title = "Saved History"
        }
    }

    // MARK: - Window

    private func createWindow() {
        let rect = NSRect(x: 0, y: 0, width: 520, height: 480)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Saved History"
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.center()
        self.window = window
    }
}
