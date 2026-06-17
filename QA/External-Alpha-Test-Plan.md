# External Alpha Test Plan

**Phase 17 — External Alpha Feedback & Bug-Fix Triage**
**App:** Clipboard Manager All In One (Alpha 0.4.0)
**Estimated duration:** 30–60 minutes for guided test + 1–3 days of daily use

---

## Before You Start

1. Read the [Bug Report Template](External-Alpha-Bug-Report-Template.md) so you know what information to collect if you find an issue.
2. Read the privacy guidelines in the bug report template — **do not include private clipboard contents in any bug report.**
3. Install from the DMG provided by the developer.
4. If macOS blocks the app (unidentified developer):
   - Open **System Settings → Privacy & Security**
   - Scroll down and click **Open Anyway**

---

## Guided Test Workflow (30–60 minutes)

Work through these steps in order. If anything behaves unexpectedly, note the step number and refer to the bug report template.

### 1. Install from DMG

- [ ] Open the DMG
- [ ] Drag Clipboard Manager All In One.app to the Applications folder
- [ ] Eject the DMG
- [ ] Open the app from Applications

### 2. First Launch and Onboarding

- [ ] App launches with no Dock icon (menu bar only)
- [ ] Onboarding window appears: "Your clipboard, finally remembered"
- [ ] Read the privacy notice
- [ ] Click "I understand — start capturing"
- [ ] Menu bar shows the clipboard icon (📋)

### 3. Copy Plain Text

- [ ] Open TextEdit (or any text app)
- [ ] Type some text and copy it (Cmd+C)
- [ ] Wait 1–2 seconds
- [ ] Click the menu bar icon — confirm "Current Session: 1 item"

### 4. Open Clipboard History

- [ ] Press Cmd+Shift+V (default shortcut)
- [ ] Confirm the Quick Switcher panel appears near your cursor
- [ ] Confirm the copied text appears in the list

### 5. Copy/Paste Previous Item

- [ ] With the Quick Switcher open, click the item or press Return
- [ ] Confirm "Copied — press Cmd+V to paste" appears briefly (Copy Only mode)
- [ ] Switch to TextEdit, press Cmd+V — confirm text pastes

### 6. Save Item

- [ ] Copy another piece of text
- [ ] Open Quick Switcher
- [ ] Click the star icon next to the item (or press Cmd+S)
- [ ] Confirm star fills (yellow) and "Saved" feedback appears

### 7. Open Saved History

- [ ] From the menu bar, click "Open Saved History…"
- [ ] Confirm the saved item appears in the Saved History window
- [ ] Confirm the item count in the footer

### 8. Try Shortcut Customization

- [ ] Open Preferences (menu bar → Preferences… or Cmd+,)
- [ ] Go to the General section
- [ ] Click the shortcut recorder (shows ⌘⇧V)
- [ ] Press Cmd+Option+V — confirm it changes
- [ ] Press Cmd+Option+V outside the app — confirm Quick Switcher opens
- [ ] Click "Reset to Default" or change back to Cmd+Shift+V

### 9. Try Copy Only Mode

- [ ] In Preferences → Paste, confirm "Copy Only" is selected (default)
- [ ] Select an item from Quick Switcher
- [ ] Confirm "Copied — press Cmd+V to paste" appears
- [ ] Confirm no automatic paste occurs

### 10. Try Automatic Paste (if comfortable granting Accessibility)

- [ ] In Preferences → Paste, switch to "Automatic Paste"
- [ ] macOS prompts for Accessibility permission
- [ ] Open System Settings → Privacy & Security → Accessibility
- [ ] Enable the toggle for "Clipboard Manager"
- [ ] If required, quit and relaunch the app
- [ ] Open TextEdit, place cursor in a text field
- [ ] Press Cmd+Shift+V, select an item
- [ ] Confirm the text pastes directly into TextEdit without pressing Cmd+V

### 11. Try URL Capture

- [ ] Open Safari (or any browser)
- [ ] Select a URL in the address bar and copy it
- [ ] Open Quick Switcher
- [ ] Confirm the URL appears with a link icon and the host shown as title

### 12. Try File Reference Capture

- [ ] In Finder, select a file (not an image — try a .txt or .pdf file)
- [ ] Copy it (Cmd+C)
- [ ] Open Quick Switcher
- [ ] Confirm the file reference appears with a document icon and filename

### 13. Try Rich Text / HTML Capture

- [ ] In TextEdit, create a Rich Text document
- [ ] Type some text with formatting (bold, italic)
- [ ] Copy the formatted text
- [ ] Open Quick Switcher
- [ ] Confirm the entry appears with "Rich Text" subtitle

### 14. Try Image Capture

- [ ] Take a screenshot (Cmd+Shift+Ctrl+4) or copy an image from Preview
- [ ] Open Quick Switcher
- [ ] Confirm the image appears with a thumbnail
- [ ] Select the image — confirm it copies to the clipboard
- [ ] Paste into a compatible app (Preview, Notes, Mail) — confirm it pastes

### 15. Try PDF Capture

- [ ] Open a PDF in Preview
- [ ] Select a page or all content and copy (Cmd+C)
- [ ] Open Quick Switcher
- [ ] Confirm the PDF appears
- [ ] Select the PDF — confirm it copies to the clipboard
- [ ] Note: PDF pasteback behavior varies by target app. [PDF] text fallback is expected in plain-text editors.

### 16. Try App Exclusions

- [ ] Make Safari (or any app) the active app
- [ ] From the menu bar, click "Exclude [App Name] from Capture"
- [ ] Copy text from that app
- [ ] Confirm it is NOT captured (session count does not increase)
- [ ] Copy text from a different app — confirm it IS captured

### 17. Try Storage Dashboard

- [ ] Open Preferences → Storage
- [ ] Confirm the dashboard shows item counts by kind and storage size
- [ ] Click "Copy Diagnostic Report"
- [ ] Paste into TextEdit — review the report (counts, sizes, metadata — no clipboard contents)
- [ ] Click "Reveal Storage in Finder" — confirm Finder opens at the Application Support directory

### 18. Try Clear Current Session

- [ ] From the menu bar, click "Clear Current Session…"
- [ ] Confirm the confirmation alert shows the correct item count
- [ ] Click "Clear" — confirm session returns to 0
- [ ] Confirm saved items are NOT deleted

### 19. Try Clear Saved History

- [ ] Open Preferences → Saved History
- [ ] Click "Clear Saved History…"
- [ ] Confirm the confirmation alert
- [ ] Click "Delete All" — confirm saved history is cleared
- [ ] For images/PDFs: confirm the blob files are removed (open Storage → Reveal in Finder and check Blobs/)

### 20. Try Clear All Data (only if comfortable resetting)

> **Warning:** This resets EVERYTHING — session, saved history, settings, exclusions, onboarding. You'll need to re-acknowledge onboarding.

- [ ] From the menu bar, click "Clear All Data…"
- [ ] Read the confirmation alert carefully
- [ ] Click "Clear All Data"
- [ ] Confirm onboarding appears again
- [ ] Confirm saved history is empty
- [ ] Confirm paste mode is reset to Copy Only
- [ ] Confirm excluded apps are cleared

### 21. Quit / Relaunch

- [ ] Quit the app (menu bar → Quit)
- [ ] Relaunch from Applications
- [ ] Confirm the app starts normally
- [ ] Confirm saved items (if any) persist
- [ ] Confirm current session is empty (memory-only, cleared on quit)

### 22. Optional: Launch at Login

- [ ] Open Preferences → General
- [ ] Toggle "Launch at Login" on
- [ ] Quit the app
- [ ] Log out and back in (or restart)
- [ ] Confirm the app launches automatically
- [ ] Note: Launch at Login may not work reliably with ad-hoc signed builds. This is expected.

### 23. Optional: Reboot / Login

- [ ] Reboot your Mac (or log out and back in)
- [ ] Confirm launch behavior (if Launch at Login was enabled)
- [ ] Confirm the app works normally after reboot

---

## Daily Use Prompt (1–3 days)

Use the app naturally for 1–3 days alongside your normal work. Pay attention to:

- **Confusing UX:** Anything that doesn't behave the way you'd expect.
- **Accidental paste/copy behavior:** Items pasting when you didn't intend, or items not pasting when you did.
- **Permission issues:** Accessibility prompts appearing unexpectedly, or permission being lost.
- **Storage warnings:** Any warnings about storage usage that seem concerning or confusing.
- **Performance:** Any noticeable lag when opening the Quick Switcher or copying/pasting.
- **App compatibility:** Apps where capture doesn't work, or paste-back behaves strangely.

When reporting issues from daily use, describe the situation generically without including private clipboard content.

---

## What We're Looking For

During this external alpha, we are specifically looking for:

1. **Crashes or hangs** — the app should never crash or become unresponsive.
2. **Data loss** — saved items should not disappear through normal use.
3. **Capture failures** — clipboard content that should be captured but isn't.
4. **Permission issues** — Accessibility or pasteboard access problems.
5. **Usability confusion** — anything that doesn't make sense or is hard to figure out.

We are **not** looking for feature requests (HEIC, GIF, OCR, cloud sync, etc.) at this stage. Those are on the roadmap for later.
