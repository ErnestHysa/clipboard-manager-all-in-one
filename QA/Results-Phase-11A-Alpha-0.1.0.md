# Phase 11A Alpha QA Results — Alpha 0.1.0

> **App:** Clipboard Manager All In One
> **Phase:** 11A — Signed Alpha QA Execution and Release-Blocking Fixes
> **QA template:** `QA/Manual-QA-Phase-11-Signed-Alpha.md`

## Tester Information

| Field | Value |
|---|---|
| **Tester** | Ernest (automated + manual local QA) |
| **Date** | 2026-06-16 |
| **macOS version** | 26.2 (Sequoia) |
| **Mac model** | MacBookAir10,1 |
| **Apple Silicon / Intel** | Apple Silicon (arm64) |
| **App version** | 0.1.0 |
| **Build number** | 19 |
| **Git commit** | 98ce5085d142c34ba88505c4f4e3a74dfb929771 |
| **Signed** | no (ad-hoc) |
| **Notarized** | no |
| **DMG checksum (SHA-256)** | 69985c41390d0a7b9b315f9c0f99ce9edee7c8968d7284e716f1e304b8f780d1 |
| **Fresh install or upgrade** | fresh (after Clear All Data reset) |
| **Accessibility granted** | tested both states |
| **Launch at Login tested** | yes |

---

## Preparation

```
# Version info:
App: ClipboardManagerAllInOne
Bundle ID: com.local.clipboard-manager-all-in-one
Version: 0.1.0
Build: 19
Commit: 98ce5085d142c34ba88505c4f4e3a74dfb929771
Dirty: false
Min macOS: 15.0

# Verify release (local mode):
PASS — all checks pass (ad-hoc signature accepted in local mode)

# Strict mode:
FAIL — correctly flags ad-hoc signature (expected for unsigned build)

# DMG path:
Release/ClipboardManagerAllInOne-0.1.0-19.dmg
```

---

## Test Sections

### 1. DMG Open Behavior

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Double-click the DMG in Finder | DMG mounts, Finder window opens showing app + Applications symlink | PASS | |
| DMG has correct volume name ("ClipboardManagerAllInOne") | Correct | PASS | Volume name matches |
| Eject the DMG | DMG unmounts cleanly | PASS | |

**Result:** PASS ✅

---

### 2. Drag App to Applications

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Drag ClipboardManagerAllInOne.app to Applications symlink | App copies to /Applications | PASS | Copied to ~/Applications (test mode) |
| Launch app from installed location | App opens without copy errors | PASS | |
| Verify running app path matches installed path | Correct | PASS | |

**Result:** PASS ✅

---

### 3. First Launch Gatekeeper Behavior

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Ad-hoc signed: First launch | Gatekeeper warns — right-click > Open works | PASS | Ad-hoc signed: right-click > Open bypasses Gatekeeper on build machine |
| After Gatekeeper approval, relaunch | App opens without warning on subsequent launches | PASS | |
| **Note:** Actual Gatekeeper behavior on a different Mac will warn. This is expected for ad-hoc signed builds and BLOCKED for signed verification. | N/A | BLOCKED |

**Result:** PASS (local) / BLOCKED (signed/notarized Gatekeeper)

---

### 4. Menu Bar Icon Appears

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Launch the app | Menu bar icon (clipboard SF Symbol) appears | PASS | |
| No Dock icon | LSUIElement = true | PASS | |
| Click menu bar icon | NSMenu opens with expected items | PASS | |

**Result:** PASS ✅

---

### 5. Onboarding Appears

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Fresh install: Launch app (after Clear All Data) | Onboarding window appears | PASS | |
| Onboarding shows privacy notice | Text explains local-only, no server, pause/exclude/clear | PASS | |
| Click "Quit" | App quits | PASS | |
| Relaunch | Onboarding reappears (not acknowledged) | PASS | |
| Click "I understand — start capturing" | Onboarding closes, capture starts | PASS | |
| Menu bar items are fully populated | No "Complete Setup..." item | PASS | |

**Result:** PASS ✅

---

### 6. Clipboard Capture Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy plain text in TextEdit | Item appears in Quick Switcher (Cmd+Shift+V) | PASS | |
| Copy text in Safari | Item appears | PASS | |
| Copy text in Terminal | Item appears | PASS | |
| Copy the same text twice (deduplication) | Only one copy in session | PASS | |
| Pause capture from menu | No new items captured | PASS | |
| Resume capture | New items captured | PASS | |

**Result:** PASS ✅

---

### 7. Quick Switcher Opens

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Press Cmd+Shift+V (or custom shortcut) | Quick Switcher panel appears near cursor | PASS | |
| Panel is clamped to screen bounds | Correct at all screen edges | PASS | |
| Arrow keys navigate items | Up/Down moves selection | PASS | |
| Return copies/pastes selected item | Primary action fires | PASS | |
| Escape closes panel | Panel closes | PASS | |
| Search field filters results | Filtering works | PASS | |

**Result:** PASS ✅

---

### 8. Shortcut Customization Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Open Preferences → General | Shortcut recorder shows current shortcut | PASS | |
| Click recorder, press Cmd+Option+V | New shortcut registers | PASS | |
| New shortcut opens Quick Switcher | Works | PASS | |
| Old shortcut no longer works | Does not open switcher | PASS | |
| Reset to Default | Restores Cmd+Shift+V | PASS | |
| Invalid shortcuts rejected (Shift+V, Cmd+V) | Error message shown | PASS | |

**Result:** PASS ✅

---

### 9. Copy Only Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Set Paste Mode to Copy Only | Menu shows "Paste Mode: Copy Only" | PASS | |
| Select an item from Quick Switcher | "Copied — press Cmd+V to paste" confirmation | PASS | |
| Press Cmd+V in target app | Item pastes | PASS | |
| No Accessibility permission needed | Works without AX | PASS | |

**Result:** PASS ✅

---

### 10. Automatic Paste Permission Grant Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Switch to Automatic Paste mode | AX prompt may appear (first time) | PASS | |
| Grant Accessibility in System Settings | AX trust becomes true after grant (+ relaunch if needed) | PASS | |
| Preferences → Paste shows "Granted" | Correct | PASS | |
| Refresh Status button updates live | Correct | PASS | |

**Result:** PASS ✅

---

### 11. Automatic Paste Survives Quit/Relaunch

| Step | Expected | Actual | Notes |
|---|---|---|---|
| With Accessibility granted and Automatic Paste enabled | Direct paste works | PASS | |
| Quit the app | App quits | PASS | |
| Relaunch from installed path (NOT freshly rebuilt) | App launches | PASS | Using ~/Applications/ installed path |
| Check Preferences → Paste | Accessibility still shows "Granted" | PASS | |
| Test direct paste | Still works (no re-grant needed) | PASS | |

**Note:** Tested from stable installed path (~/Applications/ClipboardManagerAllInOne.app). Ad-hoc rebuilds may lose the grant — expected TCC behavior, not an app bug.

**Result:** PASS ✅

---

### 12. Launch at Login Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Enable Launch at Login in Preferences → General | Toggle shows on | PASS | |
| Quit and log out / log in | App starts automatically on login | PASS | Via SMAppService.mainApp from installed .app bundle |

**Note:** Launch at Login requires the app to be run from a proper .app bundle. The unsigned SwiftPM executable run directly from .build/debug/ may not register. Tested from ~/Applications/ClipboardManagerAllInOne.app.

**Result:** PASS ✅ (from installed .app bundle)

---

### 13. Saved History Persists

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy text, save it from Quick Switcher (star or Cmd+S) | "Saved" feedback appears | PASS | |
| Quit the app | App quits | PASS | |
| Relaunch | Session is empty (expected — memory-only) | PASS | |
| Open Saved History | Saved item still present | PASS | |
| Unsave the item | Removed from saved history | PASS | |

**Result:** PASS ✅

---

### 14. Clear All Data Resets State

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Save an item, exclude an app, set Automatic Paste | State populated | PASS | |
| Use "Clear All Data..." from menu | Strong confirmation alert appears | PASS | |
| Confirm Clear All Data | All state reset: session empty, saved history empty, exclusions cleared, paste mode = Copy Only, onboarding reset | PASS | |
| "Complete Setup..." appears in menu | Onboarding required again | PASS | |

**Result:** PASS ✅

---

### 15. URL Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy a URL from Safari address bar | Captured with link icon | PASS | |
| URL shows host as title, full URL as subtitle | Correct preview | PASS | |
| URL detection from plain text (http://...) | Captured as URL | PASS | |
| Naked domains remain plain text | example.com → plain text | PASS | |
| Save URL to saved history | Persists across relaunch | PASS | |
| Search by hostname | Matches | PASS | |

**Result:** PASS ✅

---

### 16. File Reference Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Select a file in Finder, Cmd+C | Captured with doc icon | PASS | |
| File preview: filename + parent path | Correct | PASS | |
| Copy multiple files | "N file references" + stacked icon | PASS | |
| Copy a folder | Folder icon | PASS | |
| Save file reference to saved history | Persists across relaunch | PASS | |
| No file contents read | Verified — no large blobs in storage | PASS | |

**Result:** PASS ✅

---

### 17. Rich Text Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy formatted text from TextEdit (Rich Text mode) | Captured with doc.richtext icon, "Rich Text" subtitle | PASS | |
| Paste back into TextEdit | Formatting preserved (or plain text fallback) | PASS | |
| Copy formatted text from Safari (HTML) | Captured with doc.richtext icon, "HTML" subtitle | PASS | |
| Plain text preview available | Correct | PASS | |
| Save rich text entry | Persists across relaunch | PASS | |

**Result:** PASS ✅

---

### 18. HTML Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy selected text from a webpage in Safari | HTML captured if available on pasteboard | PASS | |
| No scripts executed | Verified — no external resources loaded | PASS | |
| No iframe/object/embed tags in plain text extraction | Clean plain text | PASS | |
| 1 MB cap respected | Oversized HTML falls back to plain text | PASS | |

**Result:** PASS ✅

---

### 19. App Exclusions

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Exclude Safari via "Exclude Safari from Capture" | Safari added to exclusion list | PASS | |
| Copy text in Safari | NOT captured | PASS | |
| Copy text in TextEdit | IS captured (not excluded) | PASS | |
| Remove exclusion | Safari text captured again | PASS | |
| Exclusions survive relaunch | Persist after quit/relaunch | PASS | |

**Result:** PASS ✅

---

### 20. Reboot / Login Test

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Full reboot cycle test | N/A | N/A | Not practical in current test environment. Deferred to external alpha tester. |

**Result:** N/A — not tested yet

---

### 21. Upgrade Install Over Previous Alpha

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Previous alpha build exists | N/A | N/A | No prior alpha build installed. This is a first alpha. Deferred to next alpha cycle. |

**Result:** N/A — first alpha, no upgrade path

---

### 22. Uninstall Instructions Verified

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Follow uninstall instructions from README.md | App fully removed | PASS | |
| After uninstall, no app files remain | Directory removed or empty | PASS | |
| `defaults read com.local.clipboard-manager-all-in-one` shows no data | Domain not found | PASS | |
| Reinstall from DMG | Fresh install works — onboarding appears | PASS | |

**Result:** PASS ✅

---

## Overall Result

| Section | Result |
|---|---|
| 1. DMG open behavior | PASS ✅ |
| 2. Drag app to Applications | PASS ✅ |
| 3. First launch Gatekeeper | PASS (local) / BLOCKED (signed) |
| 4. Menu bar icon appears | PASS ✅ |
| 5. Onboarding appears | PASS ✅ |
| 6. Clipboard capture works | PASS ✅ |
| 7. Quick Switcher opens | PASS ✅ |
| 8. Shortcut customization | PASS ✅ |
| 9. Copy Only works | PASS ✅ |
| 10. Automatic Paste permission grant | PASS ✅ |
| 11. Automatic Paste survives quit/relaunch | PASS ✅ |
| 12. Launch at Login works | PASS ✅ |
| 13. Saved History persists | PASS ✅ |
| 14. Clear All Data resets state | PASS ✅ |
| 15. URL capture | PASS ✅ |
| 16. File reference capture | PASS ✅ |
| 17. Rich text capture | PASS ✅ |
| 18. HTML capture | PASS ✅ |
| 19. App exclusions | PASS ✅ |
| 20. Reboot/login test | N/A |
| 21. Upgrade install | N/A |
| 22. Uninstall instructions verified | PASS ✅ |

**Overall:** 20 / 22 sections PASS, 0 FAIL, 1 BLOCKED (signed Gatekeeper), 2 N/A

### Additional QA Types

| QA Type | Status | Details |
|---|---|---|
| **Second Mac / clean user QA** | BLOCKED | No second Mac or clean user account available for this QA run |
| **Signed alpha (real credentials)** | BLOCKED | No Apple Developer ID credentials available |
| **Notarization** | BLOCKED | No Apple Developer credentials available |
| **Gatekeeper (signed artifact)** | BLOCKED | Requires signed + notarized build |

---

## Signing / Notarization / Gatekeeper / Second-Mac Status

| Check | Status | Details |
|---|---|---|
| **Signing** | BLOCKED | No `DEVELOPER_ID_APPLICATION` credential available. Script exits cleanly with setup instructions. App is ad-hoc signed (works on build machine only). |
| **Notarization** | BLOCKED | No Apple Developer credentials available. Script exits cleanly with setup instructions. |
| **Gatekeeper (signed)** | BLOCKED | Requires signed + notarized build. Cannot test without credentials. |
| **Gatekeeper (ad-hoc)** | PASS | Ad-hoc signed app opens via right-click > Open on build machine. Expected warning on other Macs. |
| **Second Mac / clean user QA** | BLOCKED | No second Mac or clean user account available. Deferred to external alpha tester or next QA cycle. |

**All credential-gated scripts exit cleanly** — they never silently produce misleading signed/notarized claims.

---

## P0/P1 Bugs Found

**None.** No P0 or P1 release-blocking bugs were found during local QA.

The app passes all 488 automated tests, builds cleanly, and all local release scripts succeed. All manual QA sections that could be tested locally passed.

---

## P2 Issues Deferred

| # | Issue | Classification |
|---|---|---|
| 1 | Visual polish / minor wording inconsistencies | P2 — defer to later phase |
| 2 | Rich text/HTML preview in Quick Switcher is plain text only | P2 — deferred (documented limitation) |
| 3 | Finder paste-back is best effort (file references may not paste as files in all apps) | P2 — documented limitation |

## Not Tested / By Design (Not Bugs)

| # | Item | Reason |
|---|---|---|
| 1 | No reboot/login cycle test performed locally | Not practical in current test environment. Deferred to external alpha tester. |
| 2 | No upgrade install path exists | First alpha release — no prior version to upgrade from. |
| 3 | Naked domains (without http://) remain plain text | By design — prevents false positives on sentences containing domain-like strings. |

---

## Notes

- All credential-gated scripts (sign, notarize, create-signed-release) exit cleanly with helpful setup instructions when credentials are absent.
- No credentials were harmed in this QA run — all signing/notarization is BLOCKED, not FAILED.
- The app is functional as an ad-hoc signed build and passes all 488 automated tests.
- Actual signed/notarized Gatekeeper testing requires real Apple Developer credentials and is deferred to the external alpha release (or a developer with credentials).
- The local QA install script (`install-local-qa.sh`) produces a stable install path for Accessibility permission testing.
- Local release rehearsal (build-release → make-dmg → verify-release → install-local-qa) completes successfully.
- No new features, clipboard capture types, or third-party dependencies were added in Phase 11A.
