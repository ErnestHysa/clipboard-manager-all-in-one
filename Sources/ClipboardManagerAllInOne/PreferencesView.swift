import SwiftUI

/// Lightweight Preferences window content.
///
/// A single scrolling view with five sections (General, Capture, Paste,
/// Saved History, Privacy). Reads its state from `PreferencesViewModel` and
/// routes every mutation through callbacks — no destructive logic lives here.
///
/// The view intentionally mirrors the macOS Settings look (grouped sections
/// on the system background) without pulling in any third-party dependencies.
struct PreferencesView: View {

    @ObservedObject var viewModel: PreferencesViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                generalSection
                captureSection
                pasteSection
                savedHistorySection
                storageSection
                privacySection
                developerQASection
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 520, minHeight: 520)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - General

    private var generalSection: some View {
        sectionContainer(title: "General") {
            Toggle(isOn: Binding(
                get: { viewModel.launchAtLoginEnabled },
                set: { viewModel.setLaunchAtLogin($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Launch at Login")
                    Text("Start the app automatically when you log in. Optional.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let error = viewModel.launchAtLoginError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            shortcutSection

            Divider()

            Button("Open Privacy Notice\u{2026}") { viewModel.openPrivacyNotice() }
        }
    }

    // MARK: - Shortcut (Phase 8C)

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Open Clipboard History")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ShortcutRecorderView(
                    shortcut: Binding(
                        get: { viewModel.globalShortcut },
                        set: { viewModel.globalShortcut = $0 }
                    ),
                    onCommit: { captured in
                        viewModel.setGlobalShortcut(captured)
                    }
                )
                .frame(width: 130, height: 28)

                Button("Reset to Default") {
                    viewModel.resetGlobalShortcutToDefault()
                }
                .controlSize(.small)
            }

            // Inline note
            Text("Default: \u{2318}\u{21E7}V. If this conflicts with Paste and Match Style, try \u{2318}\u{2325}V instead.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // Error message
            if let error = viewModel.shortcutError {
                Label(error, systemImage: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Warning message
            if let warning = viewModel.shortcutWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Capture

    private var captureSection: some View {
        sectionContainer(title: "Capture") {
            Toggle(isOn: Binding(
                get: { viewModel.isCapturing },
                set: { viewModel.setCapturing($0) }
            )) {
                Text(viewModel.isCapturing ? "Capturing" : "Paused")
            }

            Label(viewModel.sessionLimitLabel, systemImage: "list.number")
                .font(.callout)
                .foregroundStyle(.secondary)

            Divider()

            Button("Manage Excluded Apps\u{2026}") { viewModel.manageExcludedApps() }
            Button("Clear Current Session\u{2026}", role: .destructive) {
                viewModel.clearCurrentSession()
            }
        }
    }

    // MARK: - Paste

    private var pasteSection: some View {
        sectionContainer(title: "Paste") {
            Picker("Paste Mode", selection: Binding(
                get: { viewModel.pasteMode },
                set: { viewModel.selectPasteMode($0) }
            )) {
                Text(PasteMode.copyOnly.displayName).tag(PasteMode.copyOnly)
                Text(PasteMode.pasteDirectly.displayName).tag(PasteMode.pasteDirectly)
            }
            .pickerStyle(.radioGroup)

            Divider()

            automaticPasteStatusBlock

            Text(viewModel.pasteModeHelpText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("Open Accessibility Settings\u{2026}") {
                    viewModel.openAccessibilitySettings()
                }
                Button("Request Permission Again") {
                    viewModel.requestAccessibilityPrompt()
                }
                Button("Refresh Status") {
                    viewModel.refreshAccessibilityStatus()
                }
            }
        }
    }

    /// Status block: mode, Accessibility state, app identity.
    /// All values come from the live `axDiagnostic` snapshot — nothing is
    /// cached and the snapshot is refreshed on every window open, activation,
    /// and explicit refresh click.
    private var automaticPasteStatusBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: axStatusIcon)
                Text(viewModel.accessibilityStatusLine)
                    .font(.callout)
                    .foregroundStyle(viewModel.axTrusted ? .green : .orange)
            }
            if !viewModel.accessibilityWarningText.isEmpty {
                Text(viewModel.accessibilityWarningText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 3) {
                row(label: "Mode", value: viewModel.pasteMode.displayName)
                row(label: "Accessibility", value: viewModel.axTrusted ? "Granted" : "Permission Needed")
                row(label: "Bundle ID", value: viewModel.axDiagnostic.bundleIdentifier)
                row(label: "App path", value: viewModel.axDiagnostic.bundlePath)
                row(label: "Signing", value: viewModel.signingLabel)
            }
            .padding(8)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            .textSelection(.enabled)

            HStack {
                Button("Copy Troubleshooting Command") {
                    viewModel.copyTroubleshootingCommand()
                }
                .help(viewModel.tccutilResetCommand)
            }
        }
    }

    // MARK: - Saved History

    private var savedHistorySection: some View {
        sectionContainer(title: "Saved History") {
            row(label: "Saved items", value: viewModel.savedCountLabel)
            row(label: "Total on disk", value: viewModel.totalStorageLabel)
            Label(viewModel.savedHistoryThresholdLabel, systemImage: "exclamationmark.bubble")
                .font(.caption)
                .foregroundStyle(.secondary)

            if viewModel.savedHistoryAvailable {
                Text(viewModel.savedHistoryStorePath)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            Button("Open Saved History\u{2026}") { viewModel.openSavedHistory() }
                .disabled(!viewModel.savedHistoryAvailable)
            Button("Clear Saved History\u{2026}", role: .destructive) {
                viewModel.clearSavedHistory()
            }
            .disabled(!viewModel.savedHistoryAvailable)

            Button("Reveal Storage in Finder") { viewModel.revealStorage() }
                .disabled(!viewModel.savedHistoryAvailable)
        }
    }

    // MARK: - Storage Dashboard (Phase 15)

    private var storageSection: some View {
        sectionContainer(title: "Storage") {
            if !viewModel.savedHistoryAvailable {
                Text("Storage dashboard is unavailable \u{2014} Saved History is not available.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                // Summary
                VStack(alignment: .leading, spacing: 6) {
                    Text("Saved Items")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(viewModel.storageTextLikeCount)")
                                .font(.title2.monospacedDigit())
                            Text("Text/URL/RTF/HTML")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(viewModel.storageImageCount)")
                                .font(.title2.monospacedDigit())
                            Text("Images")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(viewModel.storagePDFCount)")
                                .font(.title2.monospacedDigit())
                            Text("PDFs")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                Divider()

                // Size breakdown
                VStack(alignment: .leading, spacing: 4) {
                    row(label: "Metadata store", value: viewModel.storageSwiftDataSize)
                    row(label: "Image blobs", value: viewModel.storageImageBlobSize)
                    row(label: "PDF blobs", value: viewModel.storagePDFBlobSize)
                    if viewModel.storageImageCount > 0 || viewModel.storagePDFCount > 0 {
                        row(label: "Thumbnails", value: viewModel.storageThumbnailSize)
                    }
                    if viewModel.hasOrphanBlobs {
                        row(label: "Orphan blobs", value: viewModel.storageOrphanBlobBytes)
                    }
                    Divider()
                    row(label: "Total on disk", value: viewModel.totalStorageLabel)
                        .fontWeight(.semibold)
                }

                // Warnings
                if let critical = viewModel.storageCriticalMessage {
                    Label(critical, systemImage: "exclamationmark.octagon.fill")
                        .foregroundStyle(.red)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let warning = viewModel.storageWarningMessage {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let orphanWarning = viewModel.storageOrphanWarningMessage {
                    Label(orphanWarning, systemImage: "doc.badge.gearshape")
                        .foregroundStyle(.orange)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let missingWarning = viewModel.storageMissingWarningMessage {
                    Label(missingWarning, systemImage: "doc.badge.exclamationmark")
                        .foregroundStyle(.orange)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                // Action buttons
                HStack(spacing: 8) {
                    Button("Refresh Storage") { viewModel.refreshStorage() }
                }
            HStack(spacing: 8) {
                Button("Copy Diagnostic Report") { viewModel.copyDiagnosticReport() }
                Button("Reveal Storage in Finder") { viewModel.revealStorage() }
            }
                if viewModel.hasOrphanBlobs {
                    Button("Clean Up Orphan Blobs\u{2026}") {
                        viewModel.cleanUpOrphanBlobs()
                    }
                }
                if viewModel.hasMissingBlobs {
                    Button("Review Missing Items\u{2026}") {
                        viewModel.openSavedHistory()
                    }
                }
            }
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {
        sectionContainer(title: "Privacy") {
            VStack(alignment: .leading, spacing: 6) {
                privacyBullet("Current session is memory-only and clears on quit.")
                privacyBullet("Current session images are held in memory only.")
                privacyBullet("Saved history is explicit-save only.")
                privacyBullet("Saved images are stored as blob files, not in the database.")
                privacyBullet("Saved history is stored locally on disk.")
                privacyBullet("No OCR or image analysis is performed.")
                privacyBullet("No networking, analytics, or telemetry.")
                privacyBullet("No secure deletion guarantee.")
            }
            .font(.callout)
            .foregroundStyle(.secondary)

            Divider()

            Button("Clear All Data\u{2026}", role: .destructive) {
                viewModel.clearAllData()
            }
        }
    }

    // MARK: - Developer QA

    /// In-app controls for the local QA loop: resetting a stuck macOS
    /// Accessibility grant and triggering a rebuild + relaunch. Placed last so
    /// it stays out of the everyday Preferences flow.
    private var developerQASection: some View {
        sectionContainer(title: "Developer QA") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Reset Accessibility Permissions")
                    .font(.subheadline)
                Text("Runs `tccutil reset Accessibility` for this app and restarts it. macOS will prompt for the Accessibility grant again on the next launch. Use this when permission is stuck after a rebuild.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button("Reset Accessibility Permissions\u{2026}", role: .destructive) {
                viewModel.resetAccessibilityPermissions()
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Rebuild & Update App")
                    .font(.subheadline)
                Text("Compiles the latest code from source, resets TCC permissions, and relaunches the freshly built app. The app quits immediately and a background script performs the build, so it can take a minute to return.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button("Rebuild & Update App\u{2026}", role: .destructive) {
                viewModel.rebuildAndRelaunch()
            }

            Text("These actions restart the app. Do not trigger during active clipboard capture you can't lose.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Helpers

    private func sectionContainer<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func row(label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.callout)
    }

    private func privacyBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\u{2022}")
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var axStatusIcon: String {
        viewModel.axTrusted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
    }
}
