# External Alpha Feedback Log

**Phase 17 — External Alpha Feedback & Bug-Fix Triage**
**App:** Clipboard Manager All In One
**Version:** 0.1.0
**Build:** 27
**Status:** Pending external testers

---

## How This Log Works

Every bug report or feedback item from external alpha testers is recorded here with a unique ID. Items are classified by severity (P0/P1/P2/P3) per the triage rules in [QA/External-Alpha-Triage-Rules.md](External-Alpha-Triage-Rules.md).

Only P0 and P1 issues are fixed during Phase 17. P2 and P3 issues are documented and deferred.

---

## Feedback Log

| ID | Tester | Date | macOS | Mac Model | Build | Signed | Feature Area | Severity | Summary | Steps | Expected | Actual | Diag? | Status | Commit |
|----|--------|------|-------|-----------|-------|--------|-------------|----------|---------|-------|----------|--------|-------|--------|--------|
| *No external feedback received yet* | — | — | — | — | — | — | — | — | — | — | — | — | — | **pending** | — |

---

## Summary

| Severity | Count | Open | Fixed | Deferred | By Design | Cannot Repro |
|----------|-------|------|-------|----------|-----------|--------------|
| P0 | 0 | 0 | 0 | 0 | 0 | 0 |
| P1 | 0 | 0 | 0 | 0 | 0 | 0 |
| P2 | 0 | 0 | 0 | 0 | 0 | 0 |
| P3 | 0 | 0 | 0 | 0 | 0 | 0 |

---

## Instructions for the Developer

When feedback arrives:

1. Assign the next sequential ID (e.g. `EXT-001`).
2. Record all fields in the table above.
3. Classify severity per [QA/External-Alpha-Triage-Rules.md](External-Alpha-Triage-Rules.md).
4. Enter `investigating` status.
5. Attempt to reproduce. If reproducible:
   - P0/P1: fix, add regression test, update status to `fixed`, record commit.
   - P2/P3: update status to `deferred`.
6. If not reproducible: update status to `cannot reproduce`.
7. If working as designed: update status to `by design`.
8. Update the summary table.

**Important:** Do not include raw clipboard contents in this log. Summarize the symptom generically (e.g. "capture not working for rich text from Safari") without including the actual copied text, URLs, file paths, or image/PDF data. Diagnostic reports should not be pasted directly into this log — note whether one was attached.
