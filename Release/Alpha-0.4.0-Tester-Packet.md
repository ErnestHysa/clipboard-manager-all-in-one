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
- **Gatekeeper warning** is expected for ad-hoc builds — right-click > Open or allow in System Settings
- **Saved history** requires SwiftData (macOS 14+)
- **Not notarized** by Apple (local development build)
- **No secure deletion** — deleted files may be recoverable
- **Launch at Login** may not work reliably with ad-hoc signed builds

## Uninstall / Reset

1. Quit Clipboard Manager from the menu bar
2. Delete `~/Applications/ClipboardManagerAllInOne.app`
3. Delete `~/Library/Application Support/com.local.clipboard-manager-all-in-one/`
4. (Optional) Reset Accessibility: `tccutil reset Accessibility com.local.clipboard-manager-all-in-one`

## Where to Report Bugs

Please use the bug report template in `QA/External-Alpha-Bug-Report-Template.md` or send feedback directly to the developer.

**Important privacy notice:**
- **DO NOT include raw clipboard contents** in bug reports — no actual copied text, URLs, passwords, filenames, or private data.
- **Diagnostic reports are safe to share** — they contain storage counts and metadata but no clipboard contents.
- **Screenshots are optional** — if you include them, make sure they don't show private clipboard content.
- **Describe content generically** — e.g. "plain text from TextEdit" instead of the actual text you copied.
- **This is an alpha build** — expect rough edges. The ad-hoc Gatekeeper warning is normal unless the app is notarized.

## Diagnostic Reports

### How to Copy Storage Diagnostics

1. Open **Preferences** from the menu bar (or press Cmd+,)
2. Go to the **Storage** section
3. Click **Copy Diagnostic Report**
4. Paste into your bug report

The diagnostic report includes:
- App version and build number
- Storage paths
- Item counts by kind (text, images, PDFs)
- Storage size breakdown
- Blob integrity summary (missing/orphan blobs)
- Storage warning level
- Privacy notes

It does **NOT** include raw clipboard text, image data, or PDF data.

### Pasteboard Diagnostics

For capture-related issues, the developer may ask you to run pasteboard diagnostics. This requires Terminal access and will be explained separately if needed.

## How to Describe Copied Content Without Including Private Content

Instead of:
> "I copied 'mysecretpassword123' from Notes and..."

Say:
> "I copied plain text from Notes and..."

Instead of:
> "I copied https://mybank.com/account/12345 from Safari and..."

Say:
> "I copied a URL from Safari and..."

Instead of:
> "I copied a screenshot showing my tax return from Preview and..."

Say:
> "I copied an image from Preview and..."

## How to Reset App Data

If you want to start fresh:

1. Open **Preferences** from the menu bar
2. Go to the **Privacy** section
3. Click **Clear All Data…**
4. Read the confirmation alert carefully
5. Click **Clear All Data**

This resets everything: session, saved history, settings, exclusions, onboarding.

Alternatively, from the menu bar:
- **Clear Current Session…** — clears only the current session (saved items remain)
- **Clear All Data…** — full nuclear reset

## How to Uninstall

1. Quit Clipboard Manager from the menu bar (or Cmd+Q)
2. Drag `ClipboardManagerAllInOne.app` from `/Applications` (or `~/Applications`) to Trash
3. Delete the Application Support directory:
   ```
   ~/Library/Application Support/com.local.clipboard-manager-all-in-one/
   ```
4. (Optional) Reset Accessibility permission:
   ```
   tccutil reset Accessibility com.local.clipboard-manager-all-in-one
   ```
5. (Optional) Clear UserDefaults:
   ```
   defaults delete com.local.clipboard-manager-all-in-one
   ```

## Bug Report Template

Please include the following in any bug report:

```
**macOS version:**
**Mac model:**
**Apple Silicon / Intel:**
**App version/build:**
**Installed path:** (e.g. /Applications/ClipboardManagerAllInOne.app)
**Signed/Ad-hoc:**
**Accessibility granted: yes/no**
**Launch at Login enabled: yes/no**

**Steps to reproduce:**
1. ...
2. ...
3. ...

**Expected result:**

**Actual result:**

**Paste mode:** Copy Only / Automatic Paste

**Copied content type:** text / URL / file reference / rich text / HTML / image / PDF

**Does it happen every time?** yes / no / sometimes (describe)

**Screenshot or screen recording (if comfortable):**
(Do NOT include screenshots showing private clipboard content.)

**Storage diagnostic report (if storage-related):**
In Preferences → Storage → Copy Diagnostic Report, then paste here.
```
