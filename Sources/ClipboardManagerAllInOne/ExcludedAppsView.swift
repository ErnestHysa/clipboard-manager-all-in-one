import SwiftUI

/// Lists excluded bundle identifiers with per-row remove and a clear-all action.
struct ExcludedAppsView: View {

    let bundleIds: [String]
    let onRemove: (String) -> Void
    let onClearAll: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Explanation
            Text("Clipboard changes from these apps are ignored before clipboard contents are read.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            // List
            if bundleIds.isEmpty {
                emptyState
            } else {
                listView
            }

            Divider()

            // Footer
            HStack(spacing: 10) {
                Spacer()
                if !bundleIds.isEmpty {
                    Button("Clear All", role: .destructive, action: onClearAll)
                }
                Button("Close", action: onClose)
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 420, height: 360)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Subviews

    private var listView: some View {
        List {
            ForEach(bundleIds, id: \.self) { id in
                HStack {
                    Image(systemName: "app.dashed")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName(for: id))
                            .font(.body)
                        Text(id)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                    Button(action: { onRemove(id) }) {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Remove this exclusion")
                }
                .padding(.vertical, 3)
            }
        }
        .listStyle(.inset)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 32))
                .foregroundStyle(.green)
            Text("No excluded apps.")
                .font(.headline)
            Text("Use the menu's \"Exclude <App> from Capture\" action to add apps.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
    }

    // MARK: - Helpers

    /// Try to resolve a human-readable name from the bundle identifier.
    /// Falls back to the raw bundle ID.
    private func displayName(for bundleId: String) -> String {
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            let name = FileManager.default.displayName(atPath: app.path)
            if name != app.lastPathComponent {
                return name
            }
            return app.deletingPathExtension().lastPathComponent
        }
        return bundleId
    }
}
