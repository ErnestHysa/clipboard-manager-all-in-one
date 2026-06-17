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
        This app can capture sensitive text you copy, including passwords, private notes, tokens, and personal information.

        Privacy:
        \u{2022} Current session is memory-only and clears when the app quits
        \u{2022} Current session images are held in memory only
        \u{2022} Saved items are stored locally on disk only when you explicitly save them
        \u{2022} Saved images and PDFs are written to local blob files
        \u{2022} No networking, analytics, or telemetry
        \u{2022} No OCR, image analysis, or PDF text extraction
        \u{2022} No secure deletion guarantee

        Capture:
        \u{2022} Plain text, URLs, file references, rich text, HTML
        \u{2022} Images (TIFF, PNG, JPEG data copied from image editors)
        \u{2022} PDFs (copied from Preview, browsers, and other apps)
        \u{2022} File copies from Finder remain file references, not file-content capture
        \u{2022} Excluded apps are skipped before clipboard contents are read

        Paste:
        \u{2022} Copy Only: copies to clipboard, you paste manually
        \u{2022} Automatic Paste: copies and sends Cmd+V to the previous app (requires Accessibility permission)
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
