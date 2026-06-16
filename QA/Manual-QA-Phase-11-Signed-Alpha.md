# Manual QA — Phase 11 Signed Alpha Distribution

> **Phase:** 11 — Signed Alpha Distribution and Notarization Hardening
> **App:** Clipboard Manager All In One
> **Distribution:** Developer ID signed DMG, optionally notarized

## Tester Information

| Field | Value |
|---|---|
| **Tester** | |
| **Date** | |
| **macOS version** | |
| **Mac model** | |
| **Apple Silicon / Intel** | |
| **App version** | |
| **Build number** | |
| **Git commit** | |
| **Signed** | yes / no |
| **Notarized** | yes / no |
| **DMG checksum (SHA-256)** | |
| **Fresh install or upgrade** | fresh / upgrade |
| **Accessibility granted** | yes / no |
| **Launch at Login tested** | yes / no |

---

## Preparation

Before starting, confirm the release artifact is ready:

```bash
# Check version info
./Scripts/release/version-info.sh

# Verify the release
RELEASE_STRICT=1 ./Scripts/release/verify-release.sh --app Release/staging/ClipboardManagerAllInOne.app

# If DMG exists, verify it too
RELEASE_STRICT=1 ./Scripts/release/verify-release.sh \
  --app Release/staging/ClipboardManagerAllInOne.app \
  --dmg Release/ClipboardManagerAllInOne-<version>-<build>.dmg
```

Record the version, build, git commit, and DMG checksum above.

---

## Test Sections

### 1. DMG Open Behavior

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Double-click the DMG in Finder | DMG mounts, Finder window opens showing app + Applications symlink | | |
| DMG has correct volume name ("ClipboardManagerAllInOne") | Correct | | |
| Eject the DMG | DMG unmounts cleanly | | |

**Result:** PASS / FAIL

---

### 2. Drag App to Applications

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Drag ClipboardManagerAllInOne.app to the Applications symlink in the DMG window | App copies to /Applications (requires authentication on some systems) | | |
| Or: copy to ~/Applications for testing without admin | App copies to ~/Applications | | |
| Launch app from installed location | App opens without copy errors | | |
| Verify the running app path matches the installed path | Preferences → Paste → "App path" shows the installed path | | |

**Result:** PASS / FAIL

---

### 3. First Launch Gatekeeper Behavior

| Step | Expected | Actual | Notes |
|---|---|---|---|
| **If signed + notarized:** First launch from installed path | App opens without Gatekeeper warning | | |
| **If signed only (not notarized):** First launch | Gatekeeper warns "unidentified developer" — right-click > Open works | | |
| **If unsigned/ad-hoc:** First launch | Gatekeeper warns — right-click > Open works | | |
| After Gatekeeper approval, relaunch the app | App opens without warning on subsequent launches | | |

**Result:** PASS / FAIL

---

### 4. Menu Bar Icon Appears

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Launch the app | Menu bar icon (clipboard SF Symbol) appears | | |
| No Dock icon | LSUIElement = true — no Dock icon | | |
| Click menu bar icon | NSMenu opens with expected items | | |

**Result:** PASS / FAIL

---

### 5. Onboarding Appears

| Step | Expected | Actual | Notes |
|---|---|---|---|
| **Fresh install:** Launch app for the first time (reset with Clear All Data or `defaults delete` if needed) | Onboarding window appears | | |
| Onboarding shows privacy notice | Text explains local-only, no server, pause/exclude/clear | | |
| Click "Quit" | App quits | | |
| Relaunch | Onboarding reappears (not acknowledged) | | |
| Click "I understand — start capturing" | Onboarding closes, capture starts | | |
| Menu bar items are fully populated | No "Complete Setup..." item | | |

**Result:** PASS / FAIL

---

### 6. Clipboard Capture Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy plain text in TextEdit | Item appears in Quick Switcher (Cmd+Shift+V) | | |
| Copy text in Safari | Item appears | | |
| Copy text in Terminal | Item appears | | |
| Copy the same text twice (deduplication) | Only one copy in session | | |
| Pause capture from menu | No new items captured | | |
| Resume capture | New items captured | | |

**Result:** PASS / FAIL

---

### 7. Quick Switcher Opens

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Press Cmd+Shift+V (or custom shortcut) | Quick Switcher panel appears near cursor | | |
| Panel is clamped to screen bounds | Correct at all screen edges | | |
| Arrow keys navigate items | Up/Down moves selection | | |
| Return copies/pastes selected item | Primary action fires | | |
| Escape closes panel | Panel closes | | |
| Search field filters results | Filtering works | | |

**Result:** PASS / FAIL

---

### 8. Shortcut Customization Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Open Preferences → General | Shortcut recorder shows current shortcut | | |
| Click recorder, press Cmd+Option+V | New shortcut registers | | |
| New shortcut opens Quick Switcher | Works | | |
| Old shortcut no longer works | Does not open switcher | | |
| Reset to Default | Restores Cmd+Shift+V | | |
| Invalid shortcuts rejected (Shift+V, Cmd+V) | Error message shown | | |

**Result:** PASS / FAIL

---

### 9. Copy Only Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Set Paste Mode to Copy Only | Menu shows "Paste Mode: Copy Only" | | |
| Select an item from Quick Switcher | "Copied — press Cmd+V to paste" confirmation | | |
| Press Cmd+V in target app | Item pastes | | |
| No Accessibility permission needed | Works without AX | | |

**Result:** PASS / FAIL

---

### 10. Automatic Paste Permission Grant Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Switch to Automatic Paste mode | AX prompt may appear (first time) | | |
| Grant Accessibility in System Settings | AX trust becomes true after grant (+ relaunch if needed) | | |
| Preferences → Paste shows "Granted" | Correct | | |
| Refresh Status button updates live | Correct | | |

**Result:** PASS / FAIL

---

### 11. Automatic Paste Survives Quit/Relaunch

| Step | Expected | Actual | Notes |
|---|---|---|---|
| With Accessibility granted and Automatic Paste enabled | Direct paste works | | |
| Quit the app | App quits | | |
| Relaunch from the installed path (NOT a freshly rebuilt .build path) | App launches | | |
| Check Preferences → Paste | Accessibility still shows "Granted" | | |
| Test direct paste | Still works (no re-grant needed) | | |

**Note:** If using an ad-hoc signed local build, Accessibility may not survive
a rebuild. This is expected TCC behavior, not an app bug. Use
`install-local-qa.sh` for a stable path, or sign with a real certificate.

**Result:** PASS / FAIL

---

### 12. Launch at Login Works

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Enable Launch at Login in Preferences → General | Toggle shows on | | |
| Quit and log out / log in (or restart) | App starts automatically on login | | |
| **Note:** Launch at Login may not work for unsigned/ad-hoc builds. A signed build with a proper .app bundle is required for reliable SMAppService registration. | | | |

**Result:** PASS / FAIL (or N/A for unsigned builds)

---

### 13. Saved History Persists

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy text, save it from Quick Switcher (star or Cmd+S) | "Saved" feedback appears | | |
| Quit the app | App quits | | |
| Relaunch | Session is empty (expected — memory-only) | | |
| Open Saved History | Saved item still present | | |
| Unsave the item | Removed from saved history | | |

**Result:** PASS / FAIL

---

### 14. Clear All Data Resets State

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Save an item, exclude an app, set Automatic Paste | State populated | | |
| Use "Clear All Data..." from menu | Strong confirmation alert appears | | |
| Confirm Clear All Data | All state reset: session empty, saved history empty, exclusions cleared, paste mode = Copy Only, onboarding reset | | |
| "Complete Setup..." appears in menu | Onboarding required again | | |

**Result:** PASS / FAIL

---

### 15. URL Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy a URL from Safari address bar | Captured with link icon | | |
| URL shows host as title, full URL as subtitle | Correct preview | | |
| URL detection from plain text (http://...) | Captured as URL | | |
| Naked domains remain plain text | example.com → plain text | | |
| Save URL to saved history | Persists across relaunch | | |
| Search by hostname | Matches | | |

**Result:** PASS / FAIL

---

### 16. File Reference Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Select a file in Finder, Cmd+C | Captured with doc icon | | |
| File preview: filename + parent path | Correct | | |
| Copy multiple files | "N file references" + stacked icon | | |
| Copy a folder | Folder icon | | |
| Save file reference to saved history | Persists across relaunch | | |
| No file contents read | Verified — no large blobs in storage | | |

**Result:** PASS / FAIL

---

### 17. Rich Text Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy formatted text from TextEdit (Rich Text mode) | Captured with doc.richtext icon, "Rich Text" subtitle | | |
| Paste back into TextEdit | Formatting preserved (or plain text fallback) | | |
| Copy formatted text from Safari (HTML) | Captured with doc.richtext icon, "HTML" subtitle | | |
| Plain text preview available | Correct | | |
| Save rich text entry | Persists across relaunch | | |

**Result:** PASS / FAIL

---

### 18. HTML Capture

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Copy selected text from a webpage in Safari | HTML captured if available on pasteboard | | |
| No scripts executed | Verified — no external resources loaded | | |
| No iframe/object/embed tags in plain text extraction | Clean plain text | | |
| 1 MB cap respected | Oversized HTML falls back to plain text | | |

**Result:** PASS / FAIL

---

### 19. App Exclusions

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Exclude Safari via "Exclude Safari from Capture" | Safari added to exclusion list | | |
| Copy text in Safari | NOT captured | | |
| Copy text in TextEdit | IS captured (not excluded) | | |
| Remove exclusion | Safari text captured again | | |
| Exclusions survive relaunch | Persist after quit/relaunch | | |

**Result:** PASS / FAIL

---

### 20. Reboot / Login Test

If practical, test a full reboot cycle:

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Restart the Mac | System reboots | | |
| App launches at login (if enabled) | App starts automatically | | |
| Clipboard capture works after reboot | Copy text → captured | | |
| Saved history intact | Saved items still present | | |
| Accessibility grant survives reboot | Checked in Preferences | | |

**Result:** PASS / FAIL (or N/A)

---

### 21. Upgrade Install Over Previous Alpha

If a previous alpha build exists, test upgrading:

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Close the running app | App quits | | |
| Replace the old .app with the new DMG version | Drag new app to Applications, replace | | |
| Launch the new version | App opens | | |
| Saved history from previous version intact | Still present | | |
| Preferences survive upgrade | Settings unchanged | | |
| Accessibility grant survives upgrade | Still granted | | |

**Note:** Accessibility grants may not survive if the signing identity changed.
This is expected macOS TCC behavior. Use `tccutil reset` to re-grant if needed.

**Result:** PASS / FAIL (or N/A)

---

### 22. Uninstall Instructions Verified

| Step | Expected | Actual | Notes |
|---|---|---|---|
| Follow uninstall instructions from README.md | App fully removed | | |
| After uninstall, no app files remain in ~/Library/Application Support/ | Directory removed or empty | | |
| `defaults read com.local.clipboard-manager-all-in-one` shows no data | Domain not found | | |
| Reinstall from DMG | Fresh install works — onboarding appears | | |

**Result:** PASS / FAIL

---

## Overall Result

| Section | Result |
|---|---|
| 1. DMG open behavior | |
| 2. Drag app to Applications | |
| 3. First launch Gatekeeper | |
| 4. Menu bar icon appears | |
| 5. Onboarding appears | |
| 6. Clipboard capture works | |
| 7. Quick Switcher opens | |
| 8. Shortcut customization | |
| 9. Copy Only works | |
| 10. Automatic Paste permission grant | |
| 11. Automatic Paste survives quit/relaunch | |
| 12. Launch at Login works | |
| 13. Saved History persists | |
| 14. Clear All Data resets state | |
| 15. URL capture | |
| 16. File reference capture | |
| 17. Rich text capture | |
| 18. HTML capture | |
| 19. App exclusions | |
| 20. Reboot/login test | |
| 21. Upgrade install | |
| 22. Uninstall instructions verified | |

**Overall:** ____ / 22 sections PASS

---

## Notes

- For signed alpha releases, the app should be distributed as a DMG with
  Developer ID Application signing and (ideally) notarization.
- Local ad-hoc builds will trigger Gatekeeper warnings — this is expected.
- Accessibility grant survival depends on the app's signing identity and
  on-disk path being stable. Signed builds are far more stable.
- Launch at Login requires a proper signed .app bundle to register reliably
  with SMAppService.
- Do not test with real credentials unless you have them configured.
  Scripts exit cleanly with instructions when credentials are missing.
