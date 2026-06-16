# Alpha 0.1.0 Release Notes — Clipboard Manager All In One

> **Release:** Alpha 0.1.0  
> **Date:** June 16, 2026  
> **Build:** 19  
> **Git commit:** `98ce5085d142c34ba88505c4f4e3a74dfb929771`

---

## Release Summary

Alpha 0.1.0 is the first distributable alpha of Clipboard Manager All In One, a native macOS clipboard history manager. This release is intended for internal and trusted external alpha testers to validate core functionality, distribution packaging, and real-world use.

This is **alpha software**. It is not ready for production use, not on the Mac App Store, and has no automatic update mechanism. Expect rough edges and known limitations.

---

## Feature Summary

- **Menu bar app** — lives in the menu bar, no Dock icon
- **Clipboard capture** — monitors clipboard changes for plain text, URLs, file references, rich text (RTF), and HTML
- **Quick Switcher** — press Cmd+Shift+V to summon a panel showing recent clipboard history near your cursor
- **Copy Only** (default) — copies selected items to the clipboard; paste manually with Cmd+V
- **Automatic Paste** (optional) — pastes directly into your previous app (requires Accessibility permission)
- **Saved History** — bookmark items for long-term storage (SwiftData-persisted, survives quit/relaunch)
- **App Exclusions** — prevent capture from specific apps before content is read
- **Shortcut Customization** — change the Quick Switcher hotkey from Preferences
- **Launch at Login** — optional, via SMAppService.mainApp
- **Clear All Data** — nuclear reset of session, saved history, exclusions, and settings
- **Preferences window** — five sections: General, Capture, Paste, Saved History, Privacy
- **Accessibility diagnostics** — live trust status, signing class, tccutil reset troubleshooting

---

## Supported Capture Types

| Type | Icon | Source | Notes |
|---|---|---|---|
| Plain text | `text.alignleft` | `public.utf8-plain-text`, `.string` | Full text |
| URL | `link` | `.URL` type, or plain text http/https | Host shown as title, full URL as subtitle |
| File reference | `doc`/`folder`/`doc.on.doc` | `.fileURL` type (Finder copy) | Paths only, no file contents. Multi-file support. |
| Rich text (RTF) | `doc.richtext` | `.rtf` type | Plain text fallback. 1 MB cap. |
| HTML | `doc.richtext` | `.html` type | Plain text extraction (no scripts, no images). 1 MB cap. |

**Not captured:** Images, PDFs, blobs, colors, file contents, webpage metadata. No network requests are made.

---

## Privacy Model

- **Local only** — all data stays on your Mac. No server, no cloud, no telemetry.
- **Memory-only session** — temporary clipboard history clears on quit.
- **Explicit save only** — nothing persists to disk unless you explicitly save it.
- **App exclusions** — skip clipboard content read for excluded apps.
- **No networking code** — auditable in source, no analytics SDKs, no crash reporting.
- **No third-party runtime dependencies** — Apple frameworks only.
- **Saved history is plaintext** on disk (protected by macOS account/FileVault).
- **No secure deletion guarantee** — clearing data uses standard file removal.

---

## Installation

### DMG (Primary)

Download `ClipboardManagerAllInOne-0.1.0-19.dmg`, open it, drag the app to Applications.

### From Source

```bash
swift test
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app
```

See `README.md` for full build and distribution instructions.

---

## QA Status

| QA Type | Status |
|---|---|
| **Automated tests** | PASS — 488 tests, 0 failures |
| **Build** | PASS — builds cleanly for arm64 |
| **Local QA (20/22 sections)** | PASS — 20 of 22 manual QA sections pass, 2 N/A |
| **Local release rehearsal** | PASS — build-release, make-dmg, verify-release, install-local-qa all succeed |
| **Signed QA** | BLOCKED — no Apple Developer ID credentials available |
| **Notarization** | BLOCKED — no Apple Developer credentials available |
| **Gatekeeper (signed)** | BLOCKED — requires signed + notarized artifact |
| **Second Mac QA** | BLOCKED — no second Mac or clean user account available for this run |
| **Reboot/login cycle** | N/A — not tested in this QA cycle |

**Summary:** Local QA passes on the build machine. The app is functional as an ad-hoc signed build. Signed, notarized, and second-Mac testing is blocked pending Apple Developer credentials and additional hardware.

---

## Known Limitations

See `Release/Alpha-0.1.0-Tester-Instructions.md` for the full known limitations list. Key highlights:

- Not Mac App Store — distributed as a DMG outside the App Store
- No auto-update (no Sparkle)
- No image, PDF, or blob capture
- No file-content reading
- No webpage metadata fetching
- Formatting preservation on paste depends on target app support
- Finder paste-back is best effort
- Automatic Paste requires Accessibility permission
- Launch at Login may not work reliably for ad-hoc signed builds
- No encryption at rest beyond macOS account/FileVault
- No secure deletion guarantee
- Rich text/HTML preview in Quick Switcher is plain text only

---

## What's Not In This Release

- Image / PDF / blob capture (deferred to Phase 12+)
- Auto-update / Sparkle (deferred)
- Mac App Store distribution (deferred)
- iCloud sync or networking (not planned for v1)
- Analytics or crash reporting (explicitly excluded)
- Collections, tags, favorites, pins (deferred)
- Multi-paste mode (deferred)
- Webpage title/metadata fetching (deferred)

---

## Testing Focus for Alpha Testers

1. **Install & first launch** — DMG open, drag to Applications, Gatekeeper behavior, onboarding
2. **Core capture** — Copy text from TextEdit, Safari, Terminal; check deduplication works
3. **Quick Switcher** — Open with Cmd+Shift+V, search, navigate, select items
4. **Copy Only mode** — Confirm copy-to-clipboard works without Accessibility
5. **Automatic Paste** — Grant Accessibility, test direct paste into TextEdit/Safari/Notes/Terminal
6. **Saved History** — Save items, quit/relaunch, confirm items persist
7. **Shortcut customization** — Change the hotkey, test it works, reset to default
8. **App exclusions** — Exclude an app, verify its copies are skipped
9. **Launch at Login** — Enable, log out/in, verify app starts automatically
10. **Clear All Data** — Verify complete reset of all state
11. **URL capture** — Copy URLs from Safari, verify icon and preview
12. **File reference capture** — Copy files in Finder, verify paths only (no contents)
13. **Rich text / HTML capture** — Copy formatted text, verify formatting on paste
14. **Uninstall** — Follow uninstall instructions and verify clean removal
15. **Reboot cycle** — Test full restart with Launch at Login enabled

---

## Reporting Issues

When reporting bugs, include:
- macOS version and Mac model
- App version / build number (from Preferences > Privacy)
- Steps to reproduce
- Signed or ad-hoc build
- Accessibility status and paste mode
- Shortcut in use

Report via the repository where you received the DMG.

---

*This is alpha software. Thank you for testing!*
