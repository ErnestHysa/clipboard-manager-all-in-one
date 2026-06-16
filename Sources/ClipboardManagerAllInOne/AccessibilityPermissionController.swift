import ApplicationServices
import AppKit
import Foundation

/// Controls Accessibility (AX) trust checks, prompts, and diagnostics.
///
/// Accessibility permission is required because direct paste posts a synthetic
/// Cmd+V key event (CGEvent) into the previously active application. Without AX
/// trust, CGEvent.post silently does nothing and the paste fails.
///
/// Copy-only mode does NOT require Accessibility — it only writes to
/// NSPasteboard.general, which needs no special permission.
///
/// This controller never requests AX at app launch. It only triggers the system
/// prompt when the user explicitly enables Automatic Paste or first attempts it.
///
/// **Trust is read live, never cached.** Every check calls `AXIsProcessTrusted()`
/// afresh. There is no `isAccessibilityTrusted` stored in UserDefaults — the
/// state belongs to the operating system and can change at any moment (user
/// toggles the System Settings switch, app is rebuilt under a different
/// identity, TCC decides to re-prompt, etc.). The OS is the source of truth.
///
/// **The AX prompt is asynchronous.** `AXIsProcessTrustedWithOptions` with
/// `kAXTrustedCheckOptionPrompt` only *asks* the system to show the prompt;
/// the return value does not become `true` synchronously. The user must grant
/// permission in System Settings, and may need to relaunch the app before
/// macOS honors it.
///
/// **The app cannot grant itself Accessibility.** Only the user, via System
/// Settings > Privacy & Security > Accessibility, can grant this. The best we
/// can do is open the settings pane.
enum AccessibilityPermissionController {

    // MARK: - Trust check (live)

    /// Whether the current process is trusted for Accessibility.
    ///
    /// This is a live check — it calls `AXIsProcessTrusted()` every time and
    /// does not trigger a prompt. Callers should treat the result as
    /// instantaneous and possibly stale within milliseconds.
    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    // MARK: - Prompt

    /// Trigger the system Accessibility prompt.
    ///
    /// Uses `kAXTrustedCheckOptionPrompt` which causes macOS to show the
    /// "Accessibility" permission dialog. The call returns immediately;
    /// trust does not become true synchronously — the user must grant
    /// permission in System Settings and may need to relaunch the app.
    ///
    /// Call this only when the user explicitly enables Automatic Paste,
    /// clicks "Request Permission Again", or first attempts to use it.
    /// Never on app launch, never just from opening Preferences.
    static func requestPrompt() {
        // kAXTrustedCheckOptionPrompt is a C global that Swift 6 flags as
        // non-Sendable. Its value is the literal string "AXTrustedCheckOptionPrompt".
        // We use the literal to avoid the concurrency-safety warning.
        let options: NSDictionary = [
            "AXTrustedCheckOptionPrompt": true
        ]
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Backwards-compatible alias for the previous API name.
    static func requestPromptIfNeeded() {
        requestPrompt()
    }

    // MARK: - System Settings

    /// Open System Settings to Privacy & Security > Accessibility.
    /// Uses the modern URL scheme available on macOS 13+.
    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        NSWorkspace.shared.open(url ?? URL(fileURLWithPath: "/"))
    }

    // MARK: - Diagnostics

    /// Diagnostic snapshot of the Accessibility permission state plus the
    /// app's bundle identity. This is purely informational — it does not
    /// modify any system state and is safe to read at any time.
    ///
    /// The signature fields are derived from the on-disk bundle via
    /// `Bundle.main` — they describe the running app binary, not what the
    /// system believes about a previous build. Detailed code-signature
    /// authority is exposed by `Scripts/dev/reset-accessibility-permission.sh`
    /// and `Scripts/install-local-qa.sh` via `codesign -dv`.
    static func diagnosticSnapshot() -> AccessibilityDiagnosticSnapshot {
        let bundle = Bundle.main
        let bundleID = bundle.bundleIdentifier ?? "unknown"
        let execPath = bundle.executableURL?.path ?? "unknown"
        let bundlePath = bundle.bundleURL.path

        // Heuristic code-signature classification. The runtime API surface
        // for stable code-signature inspection is heavy (SecCode /
        // SecRequirement / SecCodeCopySigningInformation), so we keep the
        // app-side snapshot simple and rely on the shell diagnostic scripts
        // for detailed authority. macOS leaves `Bundle.main.codeResources`
        // and `Bundle.main.infoDictionary` empty for ad-hoc builds, and we
        // have no "Authority=" line at runtime. We do not shell out from
        // the app — that would block the main actor and is unnecessary for
        // a status read.
        let signatureSummary: String
        let isAdHoc: Bool
        let isDeveloperID: Bool
        let isAppleDev: Bool

        // Best-effort: ask Security.framework for the signing identity
        // without spawning a process. This is cheap and off-main-actor-safe
        // for read-only `kSecCSRequirementInformation`.
        let liveIdentity = readCurrentSigningAuthority()
        if let authority = liveIdentity {
            signatureSummary = authority
            isAdHoc = authority.contains("- adhoc") || authority.lowercased() == "adhoc"
            isDeveloperID = authority.contains("Developer ID Application")
            isAppleDev = authority.contains("Apple Development:")
        } else {
            // Fall back to bundle path heuristics. Built artifacts under
            // `.build/` or a fresh `~/Applications` install are typically
            // ad-hoc unless the user signed them. We do not pretend to know
            // more than we do.
            let looksLikeAdHoc = bundlePath.hasPrefix("/Users/")
                || bundlePath.hasPrefix("/tmp/")
                || bundlePath.hasPrefix(NSHomeDirectory())
            signatureSummary = looksLikeAdHoc ? "Ad-hoc (assumed)" : "Unknown"
            isAdHoc = looksLikeAdHoc
            isDeveloperID = false
            isAppleDev = false
        }

        return AccessibilityDiagnosticSnapshot(
            isTrusted: AXIsProcessTrusted(),
            bundleIdentifier: bundleID,
            executablePath: execPath,
            bundlePath: bundlePath,
            codeSignatureSummary: signatureSummary,
            isAdHocSigned: isAdHoc,
            isDeveloperIDSigned: isDeveloperID,
            isAppleDevelopmentSigned: isAppleDev
        )
    }

    /// The exact `tccutil reset` command users can copy to recover from
    /// stuck Accessibility state. We do not run this from the app — the
    /// user must invoke it themselves. The bundle identifier is read live
    /// from `Bundle.main` so the command never lies about which app it
    /// targets.
    static func tccutilResetCommand() -> String {
        let bid = Bundle.main.bundleIdentifier ?? "com.local.clipboard-manager-all-in-one"
        return "tccutil reset Accessibility \(bid)"
    }

    // MARK: - Internal

    /// Best-effort runtime read of the current signing authority. Returns
    /// nil if Security.framework cannot determine it. We deliberately use
    /// `SecCodeCopySelf` + `SecCodeCopySigningInformation` rather than
    /// shelling out — this keeps the call safe to invoke from the main
    /// actor and avoids spawning a child process for a status read.
    private static func readCurrentSigningAuthority() -> String? {
        var selfCode: SecCode?
        let createStatus = SecCodeCopySelf([], &selfCode)
        guard createStatus == errSecSuccess, let code = selfCode else {
            return nil
        }

        // SecCodeCopySigningInformation requires a SecStaticCode. The
        // modern overlay returns SecCode from SecCodeCopySelf, so we
        // bridge via SecCodeCopyStaticCode (which has been stable since
        // macOS 10.7).
        var staticCode: SecStaticCode?
        let staticStatus = SecCodeCopyStaticCode(code, [], &staticCode)
        guard staticStatus == errSecSuccess, let staticRef = staticCode else {
            return nil
        }

        var infoCF: CFDictionary?
        let infoStatus = SecCodeCopySigningInformation(
            staticRef,
            SecCSFlags(rawValue: kSecCSRequirementInformation),
            &infoCF
        )
        guard infoStatus == errSecSuccess, let info = infoCF as? [String: Any] else {
            return nil
        }

        // kSecCodeInfoTrust is the SecTrustRef — too heavy to introspect
        // here. kSecCodeInfoCertificates is the certificate chain; if
        // absent it is an ad-hoc signature. kSecCodeInfoIdentifier is the
        // signing identifier string for normal signatures.
        if let certs = info[kSecCodeInfoCertificates as String] as? [SecCertificate], !certs.isEmpty {
            // Walk the leaf certificate for a human-readable subject.
            if let leaf = certs.first,
               let summaryCF = SecCertificateCopySubjectSummary(leaf) as String? {
                return summaryCF
            }
            return "Signed (\(certs.count) certificate\(certs.count == 1 ? "" : "s"))"
        }

        // No certificate chain → ad-hoc signature.
        if info[kSecCodeInfoIdentifier as String] != nil {
            return "Ad-hoc (has identifier)"
        }
        return "Ad-hoc (no certificate chain)"
    }
}

// MARK: - Snapshot

/// Immutable diagnostic snapshot of the Accessibility permission state and
/// the app's bundle identity. Exposed in Preferences so the user can verify
/// that the running app is the one macOS sees in Privacy & Security.
struct AccessibilityDiagnosticSnapshot: Equatable {
    let isTrusted: Bool
    let bundleIdentifier: String
    let executablePath: String
    let bundlePath: String
    let codeSignatureSummary: String
    let isAdHocSigned: Bool
    let isDeveloperIDSigned: Bool
    let isAppleDevelopmentSigned: Bool

    /// Human-readable label for the current signature class.
    var signingClassLabel: String {
        if isDeveloperIDSigned { return "Developer ID" }
        if isAppleDevelopmentSigned { return "Apple Development" }
        if isAdHocSigned { return "Ad-hoc" }
        return "Unknown"
    }
}
