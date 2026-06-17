# Alpha 0.4.0 — Tester Packet

## App Information

- **App:** Clipboard Manager (All In One)
- **Version:** 0.1.0
- **Build:** 26
- **Commit:** e129e83 (Phase 15A: harden storage management QA)
- **Bundle ID:** com.local.clipboard-manager-all-in-one
- **Signing:** Ad-hoc (local builds)

## DMG / Install

The DMG is generated from the signed or ad-hoc .app bundle.

**DMG path:** `Release/staging/ClipboardManagerAllInOne.dmg`
**Checksum (SHA-256):** Run `shasum -a 256 Release/staging/ClipboardManagerAllInOne.dmg` after creating.

### Install Instructions

1. Open the DMG and drag `ClipboardManagerAllInOne.app` to your Applications folder.
2. Open **Finder → ~/Applications/** and double-click `ClipboardManagerAllInOne.app`.
3. If macOS blocks the app (unidentified developer):
   - Open **System Settings → Privacy & Security**
   - Scroll down and click **Open Anyway**

## First Launch Expectations

1. The app runs as a **menu bar accessory** — no Dock icon. Look for the clipboard icon (📋) in your menu bar.
2. On first launch, a **privacy/onboarding window** appears. Read it and click **"I understand — start capturing"**.
3. Clipboard capture begins immediately after acknowledgment.

## Permission Instructions

### Accessibility (for Automatic Paste only)

Automatic Paste is optional. If you enable it:

1. Go to **Preferences…** from the menu bar
2. In the **Paste** section, select **Automatic Paste**
3. macOS will prompt for Accessibility permission
4. Open **System Settings → Privacy & Security → Accessibility**
5. Enable the toggle for **Clipboard Manager**
6. Click **Refresh Status** to confirm

If the grant doesn't stick (ad-hoc signed builds may lose it after rebuild):
- Run the app from `~/Applications/ClipboardManagerAllInOne.app` (stable path)
- Or sign with an Apple Development certificate

## Core Workflows to Test

### 1. Basic Capture
- Copy text, URLs, formatted text, images, or PDFs from any app
- Press **⌘⇧V** (default shortcut) to open the Quick Switcher
- Verify items appear with previews and source app info

### 2. Copy Only Mode
- Default mode: selecting an item copies it to the clipboard
- Press ⌘V manually in your target app to paste

### 3. Automatic Paste Mode
- Enable in Preferences → Paste → Automatic Paste
- Grant Accessibility permission
- Selecting an item copies AND sends ⌘V to the previous app

### 4. Saving Items
- In the Quick Switcher, click the **star** icon next to any item
- Or press **⌘S** with an item selected
- Saved items persist across app restarts

### 5. Saved History
- Open from the menu bar: **Open Saved History…**
- Search, copy, paste, or delete saved items
- Clear all saved items with **Clear All…**

### 6. Preferences
- Open from menu bar: **Preferences…** or **⌘,**
- Customize shortcut, toggle paste mode, manage exclusions
- View Storage dashboard for disk usage

### 7. App Exclusions
- From the menu bar, select **Exclude [App] from Capture** to stop capturing from a specific app
- Manage excluded apps via **Manage Excluded Apps…**

### 8. Clear All Data
- Preferences → Privacy → **Clear All Data…**
- Resets everything: session, saved history, settings, onboarding

## Known Limitations

- **No HEIC, GIF, or BMP image capture** — only TIFF, PNG, JPEG
- **No OCR or text extraction** from images or PDFs
- **No cloud sync** — all data is local
- **No auto-update** — re-download new builds manually
- **Ad-hoc signing** — Accessibility permission may need re-granting after rebuild
- **Saved history** requires SwiftData (macOS 14+)
- **Not notarized** by Apple (local development build)
- **No secure deletion** — deleted files may be recoverable

## Uninstall / Reset

1. Quit Clipboard Manager from the menu bar
2. Delete `~/Applications/ClipboardManagerAllInOne.app`
3. Delete `~/Library/Application Support/com.local.clipboard-manager-all-in-one/`
4. (Optional) Reset Accessibility: `tccutil reset Accessibility com.local.clipboard-manager-all-in-one`

## Bug Report Template

Please include the following in any bug report:

```
**macOS version:**
**Mac model:**
**Apple Silicon / Intel:**
**App version/build:**
**Signed/Ad-hoc:**
**Accessibility granted: yes/no**

**Steps to reproduce:**
1. ...
2. ...
3. ...

**Expected result:**

**Actual result:**

**Paste mode:** Copy Only / Automatic Paste

**Copied content type:** text / URL / file reference / rich text / HTML / image / PDF

**Screenshot or log (if comfortable):**

**Storage diagnostic report (if relevant):**
In Preferences → Storage → Copy Diagnostic Report, then paste here.
```
