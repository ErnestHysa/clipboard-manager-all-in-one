import SwiftUI

/// Privacy / onboarding view shown on first launch and re-openable from the menu.
struct OnboardingView: View {

    let alreadyAcknowledged: Bool
    let onAcknowledge: () -> Void
    let onQuit: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Title
                Text("Your clipboard, finally remembered")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .fixedSize(horizontal: false, vertical: true)

                // Intro
                Text("This app keeps a local history of text you copy so you can recover it later.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()

                // Privacy section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Your clipboard history stays on your Mac.")
                        .font(.headline)

                    Text(bodyText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                // Buttons
                VStack(spacing: 10) {
                    Button(action: primaryAction) {
                        Text(primaryButtonTitle)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    if alreadyAcknowledged {
                        Button("Done", action: onClose)
                            .buttonStyle(.bordered)
                    } else {
                        Button("Quit", role: .destructive, action: onQuit)
                            .buttonStyle(.bordered)
                    }
                }
                .padding(.top, 6)
            }
            .padding(24)
            .frame(width: 480, alignment: .leading)
        }
        .frame(width: 480, height: 540)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Computed

    private var bodyText: String {
        """
        This app can capture sensitive text you copy, including passwords, \
        private notes, tokens, and personal information. Nothing is sent to \
        a server. No analytics. No telemetry. You can pause capture, exclude \
        apps, or clear the current session at any time.

        How your data is handled:
        \u{2022} captures plain text, URLs, file references, rich text, \
        HTML, and images
        \u{2022} image capture is for image data (TIFF, PNG, JPEG) — \
        Finder image file copies remain file references, not file-content capture
        \u{2022} rich text and HTML are captured only as text representations
        \u{2022} the app does not fetch external resources referenced by HTML
        \u{2022} the app does not execute scripts
        \u{2022} no OCR or image analysis is performed
        \u{2022} captures PDF data copied as PDFs from Preview, browsers, \
        and other apps
        \u{2022} Finder PDF file copies remain file references, not \
        file-content capture
        \u{2022} current session PDFs are memory-only
        \u{2022} saved PDFs are written to local blob files, not embedded \
        in the database
        \u{2022} no PDF text extraction or content indexing
        \u{2022} no arbitrary blob data is captured
        \u{2022} current session is memory-only and clears when the app quits
        \u{2022} current session images are held in memory only
        \u{2022} saved items are stored locally on disk only when you explicitly \
        save them
        \u{2022} saved images are written to local blob files, not embedded \
        in the database
        \u{2022} saved blobs are stored at ~/Library/Application Support/\
        com.local.clipboard-manager-all-in-one/Blobs/
        \u{2022} saved formatted text may use more disk space than plain text
        \u{2022} saved history is stored at ~/Library/Application Support/\
        com.local.clipboard-manager-all-in-one/SavedHistory.store
        \u{2022} saved history is not encrypted beyond normal macOS account / \
        FileVault protection
        \u{2022} Clear Saved History deletes records and blob files but does \
        not guarantee secure deletion
        \u{2022} Clear All Data resets settings and saved records, and deletes \
        blob files, but does not guarantee forensic secure wipe
        \u{2022} excluded apps are skipped before clipboard contents are read
        \u{2022} Automatic Paste is optional and requires Accessibility permission
        """
    }

    private var primaryButtonTitle: String {
        alreadyAcknowledged ? "Close" : "I understand — start capturing"
    }

    private func primaryAction() {
        if alreadyAcknowledged {
            onClose()
        } else {
            onAcknowledge()
        }
    }
}
