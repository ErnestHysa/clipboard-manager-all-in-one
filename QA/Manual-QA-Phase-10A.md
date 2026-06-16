# Manual QA — Phase 10A

Rich text and HTML capture hardening. Formatted-text stability testing across
real macOS apps before images, PDFs, blobs, or wider distribution.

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
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

Diagnostics (for test documentation):
```swift
// In debug context:
let snap = PasteboardDiagnostics.snapshot()
print(snap.formatted())
```

---

## Source App: TextEdit (Rich Text)

| # | Field | Value |
|---|-------|-------|
| 1.1 | Steps | Open TextEdit, create new Rich Text document. Type "Hello **Bold** World" with some bold text. Copy (Cmd+C). |
| 1.2 | Expected | Quick Switcher shows entry with doc.richtext icon. Subtitle: "Rich Text". Title: extracted plain text. Pasteboard diagnostic shows hasRTF: true. |
| 1.3 | Actual | |
| 1.4 | Result | |
| 1.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 1.2 | Steps | Paste the copied rich text into a new TextEdit rich text document (Copy Only mode → paste manually). |
| 1.3 | Expected | Formatting (bold) is preserved, or at minimum plain text pastes correctly. |
| 1.4 | Actual | |
| 1.5 | Result | |
| 1.6 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 1.3 | Steps | Save the rich text entry (star). Quit and relaunch. Open Saved History. |
| 1.4 | Expected | Rich text entry persists. Search by plain text works. Copy from Saved History preserves formatting where possible. |
| 1.5 | Actual | |
| 1.6 | Result | |
| 1.7 | Notes | |

---

## Source App: Safari (Webpage Text Selection)

| # | Field | Value |
|---|-------|-------|
| 2.1 | Steps | Open Safari, navigate to any webpage with formatted text (bold, links, lists). Select and copy a paragraph. |
| 2.2 | Expected | Quick Switcher shows entry with doc.richtext icon. Subtitle shows "Rich Text" or "HTML" depending on pasteboard types. Pasteboard diagnostic shows hasHTML: true and/or hasRTF: true. |
| 2.3 | Actual | |
| 2.4 | Result | |
| 2.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 2.2 | Steps | Paste the copied selection into TextEdit (rich text mode) and into a plain text field (browser address bar). |
| 2.3 | Expected | Rich TextEdit: formatting preserved where possible. Plain text field: only plain text pastes. No images, no scripts, no external resources. |
| 2.4 | Actual | |
| 2.5 | Result | |
| 2.6 | Notes | |

---

## Source App: Safari (Address Bar URL)

| # | Field | Value |
|---|-------|-------|
| 3.1 | Steps | In Safari, click the address bar, select the full URL, copy (Cmd+C). |
| 3.2 | Expected | Quick Switcher shows link icon. Subtitle shows full URL. Title shows hostname. Entry is classified as URL, NOT HTML. |
| 3.3 | Actual | |
| 3.4 | Result | |
| 3.5 | Notes | Browser address bar copies may include HTML + plain text types but no explicit URL type. Phase 10A heuristic should classify minimal HTML wrappers of URLs as URL. |

| # | Field | Value |
|---|-------|-------|
| 3.2 | Steps | Paste the copied URL into TextEdit. |
| 3.3 | Expected | URL pastes correctly as plain text or as a link. |
| 3.4 | Actual | |
| 3.5 | Result | |
| 3.6 | Notes | |

---

## Source App: Safari (Copied Link Text)

| # | Field | Value |
|---|-------|-------|
| 4.1 | Steps | On a webpage, right-click a link and "Copy Link". Alternatively select text that contains a hyperlink and copy. |
| 4.2 | Expected | If the copied content is meaningfully formatted, classify as HTML/Rich Text. If it's just a URL address, classify as URL. |
| 4.3 | Actual | |
| 4.4 | Result | |
| 4.5 | Notes | |

---

## Source App: Notes

| # | Field | Value |
|---|-------|-------|
| 5.1 | Steps | Open Notes, create a note with formatted text (bold, checklists, etc). Copy the content. |
| 5.2 | Expected | Rich Text entry captured. Diagnostic shows pasteboard types. |
| 5.3 | Actual | |
| 5.4 | Result | |
| 5.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 5.2 | Steps | Paste back into Notes. |
| 5.3 | Expected | Formatting preserved, or plain text fallback works. |
| 5.4 | Actual | |
| 5.5 | Result | |
| 5.6 | Notes | |

---

## Source App: Mail Compose

| # | Field | Value |
|---|-------|-------|
| 6.1 | Steps | Open Mail, compose a new message. Type formatted text. Copy the content. |
| 6.2 | Expected | Rich Text or HTML entry captured. |
| 6.3 | Actual | |
| 6.4 | Result | |
| 6.5 | Notes | |

---

## Source App: Pages (if installed)

| # | Field | Value |
|---|-------|-------|
| 7.1 | Steps | Open Pages, create a document with formatted text. Copy. |
| 7.2 | Expected | Rich Text entry captured. |
| 7.3 | Actual | |
| 7.4 | Result | |
| 7.5 | Notes | Skip if Pages not installed. |

---

## Source App: Microsoft Word (if installed)

| # | Field | Value |
|---|-------|-------|
| 8.1 | Steps | Open Word, type formatted text. Copy. |
| 8.2 | Expected | Rich Text entry captured, or plain text fallback. |
| 8.3 | Actual | |
| 8.4 | Result | |
| 8.5 | Notes | Skip if Word not installed. |

---

## Source App: Slack / Discord / Notion (if installed)

| # | Field | Value |
|---|-------|-------|
| 9.1 | Steps | Open Slack/Discord/Notion. Copy a message with formatting (bold, code blocks, links). |
| 9.2 | Expected | Rich Text or HTML entry. Plain text extract shows message content without formatting markers. |
| 9.3 | Actual | |
| 9.4 | Result | |
| 9.5 | Notes | Skip if app not installed. |

---

## Source App: Plain Text Editor

| # | Field | Value |
|---|-------|-------|
| 10.1 | Steps | Open a plain text editor (Terminal, TextEdit in plain mode, Xcode, VS Code). Type plain text. Copy. |
| 10.2 | Expected | Plain text entry with text icon. No RTF/HTML diagnostic flags. |
| 10.3 | Actual | |
| 10.4 | Result | |
| 10.5 | Notes | This is a regression check — plain text must not be misclassified. |

---

## Target App: Terminal / Plain Text Field

| # | Field | Value |
|---|-------|-------|
| 11.1 | Steps | Copy formatted text from TextEdit/Safari. Paste into Terminal. |
| 11.2 | Expected | Only plain text pastes. No formatting artifacts, no HTML tags visible. |
| 11.3 | Actual | |
| 11.4 | Result | |
| 11.5 | Notes | |

---

## Capture Priority Verification

| # | Field | Value |
|---|-------|-------|
| 12.1 | Steps | Copy a file in Finder (Cmd+C). Check Quick Switcher. |
| 12.2 | Expected | File reference entry (not URL, not rich text). doc/folder icon. |
| 12.3 | Actual | |
| 12.4 | Result | |
| 12.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 12.2 | Steps | Copy a URL from browser address bar. Check Quick Switcher. |
| 12.3 | Expected | URL entry with link icon (not HTML, not rich text). Host as title. |
| 12.4 | Actual | |
| 12.5 | Result | |
| 12.6 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 12.3 | Steps | Copy plain text "hello world" from TextEdit. |
| 12.4 | Expected | Plain text entry with text icon. |
| 12.5 | Actual | |
| 12.6 | Result | |
| 12.7 | Notes | |

---

## Privacy Verification

| # | Field | Value |
|---|-------|-------|
| 13.1 | Steps | Copy a webpage selection that contains images. Check that no image blobs are created on disk. |
| 13.2 | Expected | No image representations in entry. No image files in Application Support or Caches. Pasteboard diagnostic shows only text/RTF/HTML types. |
| 13.3 | Actual | |
| 13.4 | Result | |
| 13.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 13.2 | Steps | Copy from a local HTML file containing &lt;script&gt; tags. Check extracted text. |
| 13.3 | Expected | Script content is NOT present in extracted plain text. |
| 13.4 | Actual | |
| 13.5 | Result | |
| 13.6 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 13.3 | Steps | Verify no network activity while capturing HTML. Monitor with Activity Monitor or Little Snitch. |
| 13.4 | Expected | No outbound connections during capture or pasteback. |
| 13.5 | Actual | |
| 13.6 | Result | |
| 13.7 | Notes | |

---

## Pasteboard Diagnostics

| # | Field | Value |
|---|-------|-------|
| 14.1 | Steps | Copy rich text. Run `PasteboardDiagnostics.formattedSnapshot()` and inspect output. |
| 14.2 | Expected | Output includes: hasRTF, rtfByteCount, hasHTML, htmlByteCount, plainStringByteCount, firstItemTypeOrder, captureCandidate. RTF/HTML data content is NOT dumped. |
| 14.3 | Actual | |
| 14.4 | Result | |
| 14.5 | Notes | |

---

## Saved History Hardening

| # | Field | Value |
|---|-------|-------|
| 15.1 | Steps | Save a rich text entry. Quit app. Relaunch. Open Saved History. |
| 15.2 | Expected | Rich text entry survives relaunch. Search works by plain text. |
| 15.3 | Actual | |
| 15.4 | Result | |
| 15.5 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 15.2 | Steps | Save an HTML entry. Verify duplicate save prevention (save same entry twice → only one record). |
| 15.3 | Expected | One record, not two. |
| 15.4 | Actual | |
| 15.5 | Result | |
| 15.6 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 15.3 | Steps | Save the same plain text with different RTF formatting. |
| 15.4 | Expected | Two separate records (different content hashes due to different RTF data). |
| 15.5 | Actual | |
| 15.6 | Result | |
| 15.7 | Notes | |

| # | Field | Value |
|---|-------|-------|
| 15.4 | Steps | Delete a rich text entry from Saved History. Clear all saved history. |
| 15.5 | Expected | Delete removes single entry. Clear All removes all. |
| 15.6 | Actual | |
| 15.7 | Result | |
| 15.8 | Notes | |

---

## Unified Regression Checklist

Before signing off on Phase 10A, verify no regressions:

- [ ] Plain text capture still works
- [ ] URL capture still works (link icon, host as title)
- [ ] File reference capture still works (doc/folder/doc.on.doc icon)
- [ ] Shortcut customization persists (Preferences → General)
- [ ] Star click does not paste (Quick Switcher row body vs star isolation)
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back when AX missing
- [ ] Accessibility status refreshes live (Preferences → Paste)
- [ ] App exclusions still skip before content read
- [ ] Clear All Data still resets everything (including shortcut to default)
- [ ] Onboarding still gates capture on fresh install
- [ ] Quick Switcher opens with configured shortcut
- [ ] Saved History survives relaunch
- [ ] `swift test` passes all tests
- [ ] `./Scripts/build-app.sh` succeeds
- [ ] `./Scripts/release/verify-release.sh` passes
- [ ] `./Scripts/install-local-qa.sh` succeeds

---

## Known Issues Found During QA

1.
2.
3.

---

## RTF Behavior Summary

| Source App | Pasteboard Types | Expected Kind | Actual Kind | Formatting Preserved? | Notes |
|---|---|---|---|---|---|
| TextEdit (rich) | | richText | | | |
| Safari selection | | richText/html | | | |
| Notes | | richText/html | | | |
| Mail compose | | richText/html | | | |

## HTML Behavior Summary

| Source App | Pasteboard Types | Expected Kind | Actual Kind | Plain Text Clean? | Notes |
|---|---|---|---|---|---|
| Safari selection | | html | | | |
| Safari address bar | | url | | | N/A — should be URL |
| Safari link copy | | url/html | | | Depends on content |
| Google Docs (if available) | | html | | | |

## Capture Priority Summary

| Content | Expected Priority | Actual | Notes |
|---|---|---|---|
| File in Finder | fileReference | | |
| URL in address bar | url | | |
| Formatted text with RTF | richText | | |
| Webpage selection | html/richText | | |
| Plain text URL | url | | |
| Plain text | plainText | | |
