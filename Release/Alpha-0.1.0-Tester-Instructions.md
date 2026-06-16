# Alpha Tester Instructions — Clipboard Manager All In One v0.1.0

> **Version:** 0.1.0 (Alpha)  
> **Build:** 19  
> **Date:** June 2026  
> **Distribution:** DMG (Developer ID signed or ad-hoc, depending on credential availability)

---

## What This App Does

Clipboard Manager All In One is a native macOS clipboard history manager. It lives in your menu bar and remembers text you've copied so you can find it again. It does not send anything to a server, has no analytics, and runs entirely on your Mac.

**Key features:**
- Remembers plain text, URLs, file references, rich text, and HTML from your clipboard
- Quick Switcher (Cmd+Shift+V) shows recent clipboard history near your cursor
- Copy-only mode works without any special permissions
- Optional Automatic Paste pastes directly into your last-used app (requires Accessibility permission)
- Saved History lets you bookmark items for long-term storage
- App exclusions prevent capture from specific apps
- Shortcut customization (change the Quick Switcher hotkey)

---

## System Requirements

- **macOS 15 (Sequoia) or later**  
  Tested on macOS 26.2 (Sequoia) with Apple Silicon (MacBookAir10,1). Intel Macs should also work but have not been tested.

---

## How to Install

### From DMG

1. Download the DMG file: `ClipboardManagerAllInOne-0.1.0-19.dmg` (or similar)
2. Double-click the DMG in Finder. It will mount and show a Finder window.
3. Drag `ClipboardManagerAllInOne.app` to the **Applications** folder (or `~/Applications`).
4. Eject the DMG (right-click the mounted volume on your desktop > Eject).

### Gatekeeper (First Launch)

**If the app is signed with a Developer ID:**
- The app should open normally after the standard macOS verification check.

**If the app is ad-hoc signed (unsigned for distribution):**
- macOS will show a warning: "ClipboardManagerAllInOne cannot be opened because it is from an unidentified developer."
- To open: **Right-click** the app in Finder and select **Open**, then click **Open** in the dialog. You only need to do this once.

**Do not remove the quarantine attribute with `xattr` unless you understand the implications.** Right-click > Open is the safer approach.

---

## First Launch Expectations

1. The app launches with **no Dock icon** — it lives in the menu bar only.
2. An **onboarding window** appears explaining what the app captures and how to control it.
3. Read the privacy notice. It explains:
   - All data stays on your Mac
   - Nothing is sent to a server
   - You can pause capture, exclude apps, or clear data at any time
   - How to manage saved history and permissions
4. Click **"I understand — start capturing"** to begin.

Until you acknowledge the onboarding, no clipboard capture occurs. The menu bar will show "Complete Setup..." while onboarding is pending.

---

## How to Use

### Copy Only (Default — No Permission Needed)

1. Copy text anywhere (Cmd+C) as you normally would.
2. Press **Cmd+Shift+V** (or your custom shortcut).
3. The **Quick Switcher** panel appears near your cursor.
4. Click an item, or use arrow keys and press Return.
5. The item is copied to your clipboard. Press **Cmd+V** to paste it into your current app.

Copy Only mode needs **no special permissions**.

### Automatic Paste (Requires Accessibility)

Automatic Paste pastes the selected item directly into the app you were last using, saving you the manual Cmd+V step.

1. Click the menu bar icon and select **"Paste Mode: Automatic Paste"**.
2. macOS will prompt you to grant **Accessibility** permission.
3. Open **System Settings > Privacy & Security > Accessibility**.
4. Find "ClipboardManagerAllInOne" in the list and enable the toggle.
5. You may need to quit and relaunch the app after granting.

Once granted:
- Select an item from the Quick Switcher
- It pastes directly into your previously active app

**If permission is denied or unavailable:**
- The app falls back to Copy Only mode
- The item is still copied to the clipboard — press Cmd+V manually

### Open the Quick Switcher

- **Default shortcut:** Cmd+Shift+V
- **From the menu:** Click the menu bar icon > "Open Clipboard History"
- The panel appears near your cursor and shows your recent clipboard history (newest first)
- Type to search, arrow keys to navigate, Return to select, Escape to close

### Save Items to Saved History

Items in the Quick Switcher are temporary — they clear when you quit the app. To keep items permanently:

- Click the **star icon** (☆) next to any item in the Quick Switcher, or press **Cmd+S** while the item is selected
- The star fills (★) and "Saved" appears briefly
- Saved items survive quit/relaunch and can be viewed in the **Saved History** window

### View Saved History

- Click the menu bar icon > **"Open Saved History..."**
- Browse, search, copy, or delete your saved items
- The window shows item count and storage size at the bottom

### Change the Shortcut

1. Click the menu bar icon > **"Preferences…"**
2. Go to the **General** section
3. Click the shortcut recorder field (shows current shortcut like ⌘⇧V)
4. Press your desired key combination
5. The new shortcut registers immediately
6. If the shortcut is invalid (e.g., Cmd+V, Shift+V alone), an error message appears

**To restore the default:** Click **"Reset to Default"** to restore Cmd+Shift+V.

---

## Managing Your Data

### Pause Capture

- Menu bar > **"Pause Capture"** — clipboard monitoring stops until you resume

### Exclude Apps

- While an app is active, open the menu bar and select **"Exclude [App] from Capture"**
- Clipboard changes from that app are skipped **before** content is read
- Manage all exclusions via **"Manage Excluded Apps…"**

### Clear Data

- **Clear Current Session:** Menu > "Clear Current Session…" — removes temporary history (saved items unaffected)
- **Clear Saved History:** Preferences > Saved History > "Clear Saved History…" — removes all saved items
- **Clear All Data:** Menu > "Clear All Data…" — resets everything (session, saved history, exclusions, settings, onboarding)

---

## Supported Capture Types

| Type | Description |
|---|---|
| **Plain text** | Any copied text |
| **URL** | URLs from address bars or text (http/https only) |
| **File references** | Files/folders copied in Finder (paths only — no contents) |
| **Rich text (RTF)** | Formatted text from TextEdit, Pages, etc. |
| **HTML** | Formatted text from web browsers |

**Not supported in this version:** Images, PDFs, blobs, file contents, webpage metadata fetching, colors.

---

## How to Uninstall

1. **Quit the app** from the menu bar (Cmd+Q or menu > Quit).
2. **Remove the app:**
   ```bash
   rm -rf ~/Applications/ClipboardManagerAllInOne.app
   # or if installed to /Applications:
   sudo rm -rf /Applications/ClipboardManagerAllInOne.app
   ```
3. **Remove app data:**
   ```bash
   rm -rf ~/Library/Application\ Support/com.local.clipboard-manager-all-in-one
   ```
4. **Remove preferences:**
   ```bash
   defaults delete com.local.clipboard-manager-all-in-one
   ```
5. **Remove Accessibility permission (optional):**
   ```bash
   tccutil reset Accessibility com.local.clipboard-manager-all-in-one
   ```

These steps use standard macOS file and preferences removal. They do not guarantee secure (forensic) deletion.

---

## How to Report Bugs

When reporting bugs, please include:

1. **macOS version** (Apple menu > About This Mac)
2. **Mac model** (Apple Silicon or Intel)
3. **App version** (menu bar > Preferences > Privacy — check the build number)
4. **Steps to reproduce** — what you did, what you expected, what happened instead
5. **Signed or ad-hoc build** — check if Gatekeeper warned on first launch
6. **Accessibility status** — Preferences > Paste shows the current status
7. **Paste mode** — Copy Only or Automatic Paste
8. **Shortcut in use** — the current Quick Switcher hotkey

Report issues to the project maintainer via the repository where you received the DMG.

---

## Known Limitations

| Limitation | Details |
|---|---|
| **Not Mac App Store** | Distributed as a DMG outside the App Store. Not sandboxed. |
| **No auto-update** | There is no automatic update mechanism. Check manually for new versions. |
| **No image/PDF capture** | Only text, URLs, file references, rich text, and HTML are captured. |
| **No file-content capture** | Copying a file in Finder stores only the path, not the file's contents. |
| **No webpage metadata** | URLs are stored as-is. Page titles, favicons, and descriptions are not fetched (no network requests). |
| **Formatting preservation varies** | Rich text and HTML formatting preservation on paste depends on the target app. Plain text fallback always works. |
| **Finder paste-back is best effort** | Pasted file references work in Finder but may not paste as files in all applications. |
| **Automatic Paste requires Accessibility** | Direct paste needs Accessibility permission. Without it, the app falls back to Copy Only. |
| **Launch at Login may not work with ad-hoc builds** | The SMAppService login item API requires a recognized app identity. Signed builds register more reliably. |
| **No secure deletion** | Clearing saved history or using Clear All Data does not guarantee forensic secure wipe. |
| **No encryption at rest** | Saved history is plaintext on disk, protected only by macOS account permissions and FileVault (if enabled). |
| **Naked domains remain plain text** | `example.com` without `http://` is captured as plain text, not a URL. |
| **Rich text/HTML preview is plain text only** | Quick Switcher previews show plain text, not rendered formatting. |

---

## Troubleshooting

### Cmd+Shift+V doesn't open the Quick Switcher

Another app may already own that shortcut. Open the menu bar and use "Open Clipboard History" instead. You can change the shortcut in Preferences > General.

### Automatic Paste doesn't paste automatically

1. Check Preferences > Paste — Accessibility should show "Granted"
2. If it shows "Permission Needed," grant Accessibility in System Settings > Privacy & Security > Accessibility
3. You may need to quit and relaunch after granting
4. Some apps ignore synthetic paste events (password fields, security-focused apps). Press Cmd+V manually.

### No items appear after copying

1. Make sure you clicked "I understand — start capturing" in the onboarding
2. Check that capture is not paused (menu bar should show "Pause Capture", not "Resume Capture")
3. Check that the source app is not excluded
4. Allow a moment — the monitor polls every 0.5 seconds

### "Saved History Unavailable" appears

The persistent storage couldn't initialize (disk full, permissions issue). The app still works for temporary clipboard history. Check disk space and Application Support folder permissions.

### Accessibility permission was lost after rebuild

If you rebuilt the app from source, macOS may treat it as a different binary. Install to a stable path using the QA install script and re-grant Accessibility. See the main README for details.

---

*Thank you for alpha testing Clipboard Manager All In One! Your feedback shapes the next release.*
