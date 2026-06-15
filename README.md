# Clipboard Manager All In One

Native macOS clipboard history manager. Local-first, no third-party dependencies, no network access, no analytics.

## What This App Does

A working clipboard history picker with privacy controls and app exclusions:

1. On first launch, a privacy notice explains what the app captures and how to control it
2. After acknowledging the notice, copy text anywhere — the app captures it in memory
3. Press `Cmd+Shift+V` — the Quick Switcher appears near your cursor
4. Click an item (or arrow + Return) — it becomes the current clipboard
5. Depending on your paste mode:
   - **Copy Only** (default): a brief "Copied — press Cmd+V to paste" confirmation appears
   - **Automatic Paste**: the app hides the switcher, reactivates your previous app, and simulates Cmd+V for you

Copy-only mode needs no special permission. Automatic Paste requires Accessibility because the app sends a synthetic Cmd+V into the previous app.

## Build & Run

```bash
# Run unit tests
swift test

# Build and create .app bundle
./Scripts/build-app.sh

# Launch
open .build/ClipboardManagerAllInOne.app
```

Or build without bundling:
```bash
swift build
.build/debug/ClipboardManagerAllInOne
```

## Current Scope (Phase 6)

- Menu bar clipboard manager (LSUIElement, no Dock icon)
- Text-only clipboard capture via `NSPasteboard.general.changeCount` polling
- In-memory session history (max 100 items, oldest evicted on overflow)
- Quick Switcher panel (420x480, near cursor, keyboard-first)
- Explicit saved history backed by SwiftData (opt-in, text-only)
- Copy Only default paste mode (no permission needed)
- Optional Automatic Paste (requires Accessibility, opt-in)
- First-launch privacy acknowledgement (capture does not start until acknowledged)
- App exclusions (clipboard changes from excluded apps are skipped before content is read)
- Pause/resume capture
- Clear current session / clear saved history
- Deduplication (same text copied twice is not added twice)
- Global shortcut Cmd+Shift+V via Carbon

## Saved History

Saved history is an explicit, opt-in feature. Clipboard items are NOT automatically persisted.

- Items only reach disk when you explicitly save them from the Quick Switcher (star icon or Cmd+S).
- The current session remains memory-only and clears on quit.
- Saved items survive quit/relaunch.
- Saved history is text-only (no images, PDFs, or rich text).
- Duplicate content is not saved twice — same text is de-duplicated by content hash.
- Saved items can be searched, deleted, or bulk-cleared from the Saved History window.

Storage location:

```
~/Library/Application Support/com.local.clipboard-manager-all-in-one/SavedHistory.store
```

If SwiftData fails to initialize, the app falls back to memory-only mode and saved history menu items are disabled with a "Saved History Unavailable" label.

## Not Implemented Yet (Deferred)

- Image / PDF / blob capture
- Rich text / HTML / URL capture
- Preferences window
- Launch at login
- Shortcut recorder
- Notifications
- Notarization / DMG distribution
- Metal rendering

## Privacy

- Your clipboard history stays on your Mac.
- Nothing is sent to a server. No analytics, telemetry, cloud sync, or advertising code.
- Text clipboard contents are captured only after you acknowledge the privacy notice.
- The current session is memory-only. Quitting the app clears it completely.
- Saved history is persistent and stored locally on disk. Only items you explicitly save are persisted.
- Saved history is not encrypted beyond normal macOS account / FileVault protection.
- Clear Saved History deletes saved records, but secure deletion is not guaranteed.
- Excluded apps are skipped before clipboard contents are read.
- Automatic Paste requires Accessibility but is optional. Declining Accessibility does not break capture or copy-only behavior.
- No networking code exists in the codebase.

## Automatic Paste / Accessibility

**Copy Only mode** needs no Accessibility permission. The app writes to `NSPasteboard.general` and you paste manually with Cmd+V. Declining Accessibility does not break capture or copy-only behavior.

**Automatic Paste** needs Accessibility because the app sends a synthetic Cmd+V key event (CGEvent) into the previously active application. Without Accessibility trust, CGEvent.post does nothing and the paste fails silently — but the item is still copied to the clipboard.

**The global shortcut** (Cmd+Shift+V) does not need Accessibility or Input Monitoring. It uses the Carbon RegisterEventHotKey API, which is a stable legacy mechanism that does not require special permission.

The app asks for Accessibility permission only when you enable Automatic Paste from the menu or first attempt to use it. It never requests Accessibility at launch.

If permission is declined or not yet granted:
- No CGEvent is posted.
- The selected item is still copied to the clipboard.
- You can paste manually with Cmd+V.
- A "Enable Automatic Paste..." item appears in the menu bar, linking to System Settings.

Some apps may refuse synthetic paste events (e.g. certain sandboxed apps or security-focused input fields). In those cases, press Cmd+V manually after the item is copied.

## App Exclusions

You can exclude specific apps from clipboard capture:

- Use the menu bar's "Exclude \<App\> from Capture" action to exclude the last active app.
- Clipboard changes from excluded apps are skipped **before** clipboard contents are read — this is a privacy feature, not just a UI filter.
- Manage exclusions via "Manage Excluded Apps..." in the menu.
- Excluded apps persist across quit/relaunch.
- Unknown sources (no bundle identifier) are never excluded.

## Troubleshooting

**Cmd+Shift+V does not open the picker:**
Another app may already own that shortcut. Open the menu bar item and check for "Shortcut unavailable". You can still open the picker from "Open Clipboard History" in the menu.

**No items appear after copying:**
- Make sure you have completed the first-launch privacy notice (check for "Complete Setup..." in the menu).
- Make sure capture is not paused (check the menu for "Resume Capture").
- Check that the source app is not excluded.
- The monitor polls every 0.5 seconds, so allow a brief moment after copying.

**Automatic Paste does not paste automatically:**
- Accessibility permission may not be granted. Check System Settings > Privacy & Security > Accessibility.
- You may need to quit and relaunch the app after granting Accessibility.
- Some apps ignore synthetic Cmd+V events. Press Cmd+V manually.

**macOS shows a pasteboard access banner:**
macOS 15.4+ may display a transient banner ("Clipboard Manager pasted from AppName") when the app reads clipboard contents. This is expected behavior.

## Pasteboard Privacy Note

The app distinguishes between:
- **changeCount polling** — a lightweight integer check that does NOT read clipboard content and does not trigger privacy indicators.
- **Content reads** — reading the actual string from the pasteboard, which may trigger the system banner on macOS 15.4+.

If a pasteboard read fails or returns nil (empty clipboard, non-text content, concealed content from password managers), the app logs a non-fatal message and continues without crashing.

## Completed Phases

- [x] Phase 0: Project skeleton
- [x] Phase 1: Menu bar app
- [x] Phase 2: Text clipboard monitor
- [x] Phase 3: In-memory session history
- [x] Phase 4: Quick Switcher + global shortcut
- [x] Phase 4.5: Copy-back selection behavior
- [x] Phase 4.6: MVP validation and hardening
- [x] Phase 5: Accessibility-gated direct paste-back
- [x] Phase 5.5: Privacy onboarding and app exclusions
- [x] Phase 6: Explicit saved history (SwiftData)

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full design document.
See [TESTING.md](TESTING.md) for the manual QA checklist.

## Requirements

- macOS 15 Sequoia or later
- Swift 6 / Xcode 16 toolchain
