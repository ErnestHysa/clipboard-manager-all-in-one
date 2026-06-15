# Manual QA — Phase 7.5

Results template for manual alpha QA of Clipboard Manager All In One.
Fill in the actual results for each test. Mark pass/fail/blocker.

---

## Test Environment

| Field | Value |
|-------|-------|
| Tester | |
| Date | |
| macOS version | |
| Mac model | |
| Apple Silicon or Intel | |
| Build commit (git SHA) | |
| Signed or unsigned | |
| Accessibility permission granted? | yes / no |
| Launch at Login tested? | yes / no |
| App version (CFBundleShortVersionString) | |

### Test result summary

| Result | Count |
|--------|-------|
| Pass | |
| Fail | |
| Blocker | |

Overall verdict: ____ (pass / fail / needs fixes)

---

## How to use this template

For each test below:
- **Steps:** follow the numbered actions.
- **Expected:** what should happen.
- **Actual:** what you observed.
- **Result:** PASS / FAIL / BLOCKER / N/A.
- **Notes:** anything relevant — timing, edge cases, console output.

Build before testing:

```
swift test
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app
```

Or for a release staging build:

```
./Scripts/release/build-release.sh
```

---

## 1. First launch / onboarding

| # | Field | Value |
|---|-------|-------|
| 1.1 | Steps | Delete app defaults (see TESTING.md). Launch the app. |
| 1.2 | Expected | Menu bar icon appears. Onboarding window appears. "Complete Setup..." in menu. Copying text before acknowledgement does NOT capture. |
| 1.3 | Actual | |
| 1.4 | Result | |
| 1.5 | Notes | |

## 2. Clipboard capture

| # | Field | Value |
|---|-------|-------|
| 2.1 | Steps | Acknowledge onboarding. Copy text from TextEdit, Safari, Terminal. Copy same text twice. |
| 2.2 | Expected | Items appear in session. Duplicate text is not added twice. Session count updates. |
| 2.3 | Actual | |
| 2.4 | Result | |
| 2.5 | Notes | |

## 3. App exclusions

| # | Field | Value |
|---|-------|-------|
| 3.1 | Steps | Exclude an app (e.g. Safari) from the menu. Copy text in excluded app. Copy text in non-excluded app. |
| 3.2 | Expected | Excluded app's clipboard changes are skipped before content read. Non-excluded app captures normally. Toggle works. |
| 3.3 | Actual | |
| 3.4 | Result | |
| 3.5 | Notes | |

## 4. Quick Switcher

| # | Field | Value |
|---|-------|-------|
| 4.1 | Steps | Press Cmd+Shift+V. Type in search. Use arrow keys. Press Return. Press Escape. Click a row. |
| 4.2 | Expected | Panel appears near cursor. Items listed newest-first. Search filters. Arrows navigate. Return copies. Escape closes. Click copies and closes. |
| 4.3 | Actual | |
| 4.4 | Result | |
| 4.5 | Notes | |

## 5. Copy Only mode

| # | Field | Value |
|---|-------|-------|
| 5.1 | Steps | Set Paste Mode to Copy Only. Open switcher, select an item. |
| 5.2 | Expected | Confirmation "Copied — press Cmd+V to paste". No CGEvent posted. Manual Cmd+V works. |
| 5.3 | Actual | |
| 5.4 | Result | |
| 5.5 | Notes | |

## 6. Automatic Paste without Accessibility

| # | Field | Value |
|---|-------|-------|
| 6.1 | Steps | Set Paste Mode to Automatic Paste. Do NOT grant Accessibility. Select an item from the switcher. |
| 6.2 | Expected | Fallback to copy-only. Confirmation says permission needed. No CGEvent. Item is on clipboard — manual Cmd+V works. |
| 6.3 | Actual | |
| 6.4 | Result | |
| 6.5 | Notes | |

## 7. Automatic Paste with Accessibility

| # | Field | Value |
|---|-------|-------|
| 7.1 | Steps | Grant Accessibility in System Settings. Relaunch if needed. Set Automatic Paste. Select item from switcher while in TextEdit. |
| 7.2 | Expected | Panel hides immediately. Text pastes directly into TextEdit. Console shows Cmd+V posted: true. |
| 7.3 | Actual | |
| 7.4 | Result | |
| 7.5 | Notes | |

## 8. Saved History

| # | Field | Value |
|---|-------|-------|
| 8.1 | Steps | Save an item (star icon or Cmd+S). Quit and relaunch. Open Saved History window. Search, delete, clear. |
| 8.2 | Expected | Saved items persist across relaunch. Session does not. Search filters by text. Delete removes. Clear all confirms then removes. |
| 8.3 | Actual | |
| 8.4 | Result | |
| 8.5 | Notes | |

## 9. Preferences

| # | Field | Value |
|---|-------|-------|
| 9.1 | Steps | Open Preferences. Check all five sections (General, Capture, Paste, Saved History, Privacy). Toggle settings. |
| 9.2 | Expected | Window appears with all sections. Settings reflect and control app state. Reopening brings existing window forward (no duplicate). |
| 9.3 | Actual | |
| 9.4 | Result | |
| 9.5 | Notes | |

## 10. Clear All Data

| # | Field | Value |
|---|-------|-------|
| 10.1 | Steps | Set up state (save items, exclude apps, enable Automatic Paste, pause capture). Use Clear All Data. |
| 10.2 | Expected | Confirmation alert. After confirm: session empty, saved history empty, exclusions cleared, paste mode reset to Copy Only, onboarding reset, "Complete Setup..." appears. |
| 10.3 | Actual | |
| 10.4 | Result | |
| 10.5 | Notes | |

## 11. Launch at Login

| # | Field | Value |
|---|-------|-------|
| 11.1 | Steps | Toggle Launch at Login on in Preferences. Quit the app. Log out and back in (or restart). |
| 11.2 | Expected | App starts automatically on login. (Note: requires a properly signed .app bundle to register reliably. Unsigned builds may report notFound.) |
| 11.3 | Actual | |
| 11.4 | Result | |
| 11.5 | Notes | |

## 12. Fullscreen / Spaces

| # | Field | Value |
|---|-------|-------|
| 12.1 | Steps | Enter fullscreen in an app. Press Cmd+Shift+V. Switch Spaces. Press Cmd+Shift+V again. |
| 12.2 | Expected | Quick Switcher appears over fullscreen window. Works in other Spaces. |
| 12.3 | Actual | |
| 12.4 | Result | |
| 12.5 | Notes | |

## 13. Multi-display

| # | Field | Value |
|---|-------|-------|
| 13.1 | Steps | Connect a second display. Move cursor to each screen. Press Cmd+Shift+V on each. |
| 13.2 | Expected | Panel appears on the screen containing the cursor. Panel clamped to screen bounds on each display. |
| 13.3 | Actual | |
| 13.4 | Result | |
| 13.5 | Notes | |

## 14. Sleep / wake

| # | Field | Value |
|---|-------|-------|
| 14.1 | Steps | Let the Mac sleep. Wake it. Copy text. Open the switcher. |
| 14.2 | Expected | Capture resumes after wake. No crash. Switcher works normally. Session items preserved. |
| 14.3 | Actual | |
| 14.4 | Result | |
| 14.5 | Notes | |

## 15. Quit / relaunch / session behavior

| # | Field | Value |
|---|-------|-------|
| 15.1 | Steps | Copy several items. Quit the app (Cmd+Q or menu). Relaunch. |
| 15.2 | Expected | Session is empty on relaunch (memory-only). Saved items persist. Onboarding does not reappear. Exclusions persist. Paste mode persists. |
| 15.3 | Actual | |
| 15.4 | Result | |
| 15.5 | Notes | |

## 16. Storage path verification

| # | Field | Value |
|---|-------|-------|
| 16.1 | Steps | Save an item. Check ~/Library/Application Support/com.local.clipboard-manager-all-in-one/ in Finder or Terminal. |
| 16.2 | Expected | SavedHistory.store exists. No session blobs in Application Support or Caches. Preferences > Saved History shows correct path. |
| 16.3 | Actual | |
| 16.4 | Result | |
| 16.5 | Notes | |

## 17. Signed build / Gatekeeper behavior

| # | Field | Value |
|---|-------|-------|
| 17.1 | Steps | (If Developer ID cert available) Build and sign with sign-app.sh. Run verify-release.sh. Open the signed app. |
| 17.2 | Expected | codesign --verify passes. verify-release.sh reports Developer ID signature. App launches without Gatekeeper warning on the building Mac. |
| 17.3 | Actual | |
| 17.4 | Result | |
| 17.5 | Notes | Skip if no Developer ID cert. |

## 18. Notarized DMG behavior

| # | Field | Value |
|---|-------|-------|
| 18.1 | Steps | (If credentials available) Build, sign, make-dmg, notarize, staple. Mount the DMG. Drag app to Applications. Open from /Applications on a clean Mac (or after removing quarantine). |
| 18.2 | Expected | DMG opens with app + Applications symlink. App passes Gatekeeper on first launch without warning. spctl assess passes. stapler validate passes. |
| 18.3 | Actual | |
| 18.4 | Result | |
| 18.5 | Notes | Skip if no notarization credentials. Notarization requires real Apple Developer credentials and cannot be fully tested without them. |

---

## Regression notes

After Phase 7.5, verify that no existing behavior regressed:
- [ ] Clipboard capture still works
- [ ] App exclusions still skip before content read
- [ ] Quick Switcher still opens with Cmd+Shift+V
- [ ] Save/unsave still works
- [ ] Saved history survives relaunch
- [ ] Copy Only remains the default paste mode
- [ ] Automatic Paste still works / falls back correctly
- [ ] Clear All Data still resets everything

## Known issues found during QA

(List any bugs, crashes, or unexpected behavior discovered during testing.)

1.
2.
3.
