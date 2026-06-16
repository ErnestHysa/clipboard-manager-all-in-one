# Release

This directory holds generated release artifacts: signed app bundles, DMGs,
and notarization logs. These files are **not committed** — the `.gitignore`
rules exclude them. Only this README is tracked.

## Local development build (unsigned)

The default workflow — no signing, no notarization:

```
swift test
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app
```

Or use the release staging script (runs tests first, copies to staging):

```
./Scripts/release/build-release.sh
```

The resulting app is unsigned. It works on the machine it was built on, but
macOS Gatekeeper will flag it if moved to another Mac.

### Unsigned local app caveats

- Gatekeeper will warn ("unidentified developer") if the app is opened on a
  different Mac. The user must right-click > Open, or remove the quarantine
  attribute with `xattr -dr com.apple.quarantine <app>`.
- Launch at Login via `SMAppService.mainApp` may not register reliably without
  a proper code signature. macOS may report `.notFound` for unsigned bundles.
- Notarization is impossible without a Developer ID Application certificate.
- These limitations are expected for local development. They are not bugs.

## Accessibility permission after rebuild

macOS Accessibility grants are tied to the app's identity (bundle id +
on-disk path + code signature). After an unsigned or ad-hoc rebuild, macOS
may treat the new build as a different binary and the old grant no longer
applies. This is documented TCC behavior, not an app bug.

### Local QA: stable install path

For manual QA, run the app from a stable installed path so macOS sees the
same bundle path between launches:

```bash
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

The script builds the app, copies it to `~/Applications/ClipboardManagerAllInOne.app`,
and prints the installed path, bundle id, and signing status. Pass
`--system` to install to `/Applications` (requires sudo).

### Local QA: stable signing

If a real Apple Development or Developer ID Application certificate is
available in your login keychain, re-sign the local QA install with it for
the most stable Accessibility grants:

```bash
export LOCAL_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

This calls `codesign --force --deep --options runtime --timestamp=none
--sign "$LOCAL_CODESIGN_IDENTITY" <app>`. Without a real certificate the
script preserves the existing ad-hoc signature and prints a warning.

### Recovery: stuck permission

If the Accessibility grant gets stuck after a rebuild (the toggle in
System Settings > Privacy & Security > Accessibility appears enabled, but
the app still says "Permission Needed"), reset the grant with the
public `tccutil` mechanism:

```bash
./Scripts/dev/reset-accessibility-permission.sh
```

This calls `tccutil reset Accessibility <bundle-id>` and prints next-step
instructions. It does not edit the TCC database, does not use sqlite, and
does not touch any system files. The same command is available in the
app's Preferences → Paste section as the "Copy Troubleshooting Command"
button.

### Ununsigned builds do not retain Accessibility forever

The local unsigned workflow is supported, but we do not promise that the
Accessibility grant will survive every rebuild. Use `install-local-qa.sh`
for stable manual QA, sign with a real certificate for even more stability,
and run `reset-accessibility-permission.sh` to recover if TCC gets stuck.

## Developer ID release flow (signed + notarized)

Prerequisites:

1. **Apple Developer Program** membership (paid).
2. **Developer ID Application** certificate installed in your login keychain.
3. **notarytool credentials** stored in a keychain profile, or available as
   environment variables.
4. **Xcode Command Line Tools** installed (`xcode-select --install`).

Full flow:

```bash
# 1. Build + test, copy to staging
./Scripts/release/build-release.sh

# 2. Sign with Developer ID Application + Hardened Runtime
export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"
./Scripts/release/sign-app.sh

# 3. Package into a DMG
./Scripts/release/make-dmg.sh

# 4. Notarize the DMG
#    Option A — keychain profile (recommended):
export NOTARY_PROFILE="your-profile-name"
#    Option B — environment variables:
export APPLE_ID="you@example.com"
export TEAM_ID="XXXXXXXXXX"
export APP_SPECIFIC_PASSWORD="your-app-specific-password"
./Scripts/release/notarize-dmg.sh Release/ClipboardManagerAllInOne-<version>.dmg

# 5. Staple the notarization ticket and verify
./Scripts/release/staple-and-verify.sh Release/ClipboardManagerAllInOne-<version>.dmg

# 6. Final verification (optional strict mode)
RELEASE_STRICT=1 ./Scripts/release/verify-release.sh
```

## Entitlements

The Hardened Runtime entitlements file is at `Resources/Entitlements.plist`.

It is intentionally minimal — an empty entitlements dictionary. Hardened Runtime
is enabled by the `--options runtime` flag in `sign-app.sh`, not by the
entitlements file. The file defines exceptions only; this app needs none.

Key points:
- No `com.apple.security.get-task-allow` (no debugger attachment in distribution).
- No network entitlements (no networking code exists).
- No App Sandbox (the app needs direct pasteboard, Carbon hotkey, and CGEvent access).
- No Accessibility or Input Monitoring entitlements. **Accessibility is a TCC
  permission**, not an entitlement. The user grants it in System Settings >
  Privacy & Security > Accessibility. It is required only for Automatic Paste
  and is entirely optional. See the main README for details.

## File layout

```
Release/
  README.md              ← this file (tracked)
  staging/               ← unsigned/signed app copy (generated, ignored)
  dmg-staging/           ← temporary DMG assembly (generated, ignored)
  ClipboardManagerAllInOne-<version>.dmg   ← final DMG (generated, ignored)
  notary-logs/           ← notarytool output logs (generated, ignored)
```
