# Phase 18 Design Proposal — Search Hardening & Multi-Tier Find

**Status:** Design-only — no runtime implementation
**Date:** June 22, 2026
**Phase:** 18 — Design proposed as the next logical iteration
**App:** Clipboard Manager All In One (Alpha 0.4.0, Phase 17)
**Predecessor:** Phase 17 (External Alpha Feedback Workflow)

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Motivation — Why Search Is the Right Phase 18](#2-motivation--why-search-is-the-right-phase-18)
3. [Current State (Audit Findings)](#3-current-state-audit-findings)
4. [Goals & Non-Goals](#4-goals--non-goals)
5. [Technical Scope](#5-technical-scope)
6. [Architecture: Unified Search Service](#6-architecture-unified-search-service)
7. [Kind-Keyword Predicate Centralization](#7-kind-keyword-predicate-centralization)
8. [Fetch-Limit & Paging Strategy](#8-fetch-limit--paging-strategy)
9. [Indexing Strategy (Token Cache)](#9-indexing-strategy-token-cache)
10. [UI/UX Changes](#10-uiux-changes)
11. [Testing Strategy](#11-testing-strategy)
12. [Risks & Mitigations](#12-risks--mitigations)
13. [Implementation Sub-Phases](#13-implementation-sub-phases)
14. [Acceptance Criteria](#14-acceptance-criteria)

---

## 1. Executive Summary

Phase 17 completed the external-alpha feedback workflow without adding any
runtime features. The repository is feature-frozen at seven capture types
(plain text, URL, file reference, RTF, HTML, image, PDF) with a working
release pipeline. The documentation's own "Next recommended phase" entry
reads: *"Phase 18 — Next iteration based on alpha feedback."*

A full audit of the `main` branch (see Repository Truth Audit, 2026-06-22)
establishes that **search is the highest-leverage area to harden next**.
Search is the primary interaction surface of any clipboard manager, yet the
current implementation is MVP-grade:

- O(n) linear scan, `lowercased()` recomputed per field per keystroke.
- A latent inverted-predicate bug in the PDF kind-keyword clause
  (`"pdf".contains(lower)`) that polluted results. **Fixed and regression-
  tested as part of the audit on `fix/roadmap-alignment`** — Phase 18
  generalizes the fix into a centralized, tested predicate.
- The `fetchAll` cap of 500 rows is silently shared by `search()` and the
  blob integrity audit, so users with >500 saved items get incomplete
  results and incomplete orphan detection.
- The Quick Switcher (current session) and Saved History use **two
  different** filter implementations. The session side does not search
  history at all.

Phase 18 proposes a **Unified Search Service** that both surfaces consume,
a centralized kind-keyword predicate, fetch-limit decoupling, an optional
in-memory token index for large histories, and a session-↔-history fallback
hint that already exists as static text.

No new capture formats. No networking. No persistence schema break — the
token index is a derived cache, fully rebuildable from existing
`SavedHistoryEntry` rows.

---

## 2. Motivation — Why Search Is the Right Phase 18

The audit scored candidate next-features against three criteria: (a) user
impact, (b) risk, (c) alignment with the existing privacy-first, local-only
model.

| Candidate | User impact | Risk | Privacy fit | Verdict |
|---|---|---|---|---|
| **Search hardening** | High (every session) | Low (no new surfaces) | ✅ Local-only | **Phase 18** |
| iCloud sync | High | Very high (crypto, conflicts) | ❌ Violates local-only | Defer / opt-in only |
| OCR (image/PDF text) | Medium | High (Vision framework, async) | ✅ Local-only | Phase 19 candidate |
| Collections/tags | Medium | Medium (schema) | ✅ Local-only | Phase 20 candidate |
| Arbitrary blob capture | Low | Medium | ⚠️ Privacy surface | Defer indefinitely |

Search wins on impact-per-risk and requires **no privacy model changes**.
It also retires the highest-severity latent bug found in the audit.

---

## 3. Current State (Audit Findings)

### 3.1 What works
- `SearchService.swift` performs case-insensitive substring search across
  `title`, `searchableText`, and `sourceDisplayName` for the **session**
  list.
- `SavedHistoryStore.search(_:)` searches `plainText`, `previewText`,
  `sourceDisplayName`, `urlString`, `fileURLString`, `blobKindRaw`,
  `blobUTI`, and the PDF kind keyword.
- Empty/whitespace query returns all entries (newest first).

### 3.2 What is shallow / broken
- **Inverted PDF predicate (FIXED in audit).** `SavedHistoryStore.swift:429`
  and `SavedHistoryView.swift:72` both read `(kind == .pdf && "pdf".contains(lower))`.
  Replaced with `lower.contains("pdf")`; locked by `PDFKeywordSearchTests`.
- **Two parallel filter implementations.** `SearchService` (session) and
  `SavedHistoryStore.search` + `SavedHistoryView.filtered` (history) are
  independent and can drift again — the bug existed in *two* places.
- **O(n) with no index.** Every keystroke lowercases every field of every
  row. At 500 rows this is fine; at 5,000 it is noticeable; the fetch cap
  means power users never even reach 500 in results.
- **Shared fetch limit.** `maxFetchLimit = 500` is reused by `fetchAll()`,
  `search()`, and `BlobIntegrityAuditor.audit(entries:)`. Documented at
  `SavedHistoryStore.swift:400-410`. A user with 600 saved items gets
  incomplete search results *and* an incomplete integrity audit silently.
- **No cross-scope search.** The Quick Switcher searches only the current
  memory-only session. There is a static "Search Saved History…" hint in
  the no-results state, but no unified find.
- **Dead diagnostics path.** `PasteboardDiagnostics` builds a candidate
  without image data, so its `case .image` arm is unreachable (see audit).

---

## 4. Goals & Non-Goals

### Goals
1. One authoritative search implementation shared by session + history.
2. Centralize the kind-keyword predicate so it cannot diverge again.
3. Decouple search from the 500-row `fetchAll` cap via server-side
   `FetchDescriptor` predicates (let SQLite do the filtering).
4. Add an opt-in in-memory token index for histories > N rows.
5. Maintain 100% backward compatibility — no schema migration required.

### Non-Goals
- Fuzzy matching / typo tolerance (Phase 19).
- OCR / image content indexing (Phase 19).
- iCloud or cross-device sync (not in scope for v1).
- Replacing SwiftData with a custom store.
- Full-text search via SQLite FTS5 (evaluated, rejected for v1 — see §9).

---

## 5. Technical Scope

| File | Change |
|---|---|
| `SearchService.swift` | Promote to the single search entry point. Add `search(query:in:history:)` that accepts both session entries and saved entries and returns a unified, ranked result. |
| `SavedHistoryStore.swift` | Replace `search()` body with a `FetchDescriptor`-based predicate pushdown (§8). Keep the public signature. Extract kind-keyword match into `SearchService.kindKeywordMatches`. |
| `SavedHistoryView.swift` | Delete the local `filtered` computed property; bind to `SearchService` so session and history share one filter. |
| `QuickSwitcherView.swift` | Optional: when session search has no matches, show a single "Search N saved items for '<query>'" row that opens Saved History pre-seeded with the query (wires up the existing static hint). |
| `SearchIndex.swift` (new) | Lazily-built `[token: Set<UUID>]` over saved entries, invalidated on save/delete/clear. Pure cache; rebuilt from store if missing. |
| `Tests/.../SearchServiceTests.swift` | Expand existing tests for unified ranking + history fallthrough. |
| `Tests/.../PDFKeywordSearchTests.swift` | Already added in the audit; extended in Phase 18 to cover the centralized predicate. |

---

## 6. Architecture: Unified Search Service

```
                    ┌──────────────────────────┐
   UI (Switcher) ──▶│                          │
   UI (Saved Hist)─▶│     SearchService        │──▶ session results
                    │  search(query:scope:)    │──▶ history results (paged)
                    │                          │──▶ unified ranked list
                    └──────────┬───────────────┘
                               │
                ┌──────────────┴───────────────┐
                ▼                              ▼
   SessionHistoryStore               SavedHistoryStore
   (memory-only)                     (SwiftData + FetchDescriptor)
                                     │
                                     ▼ (optional, > threshold)
                              SearchIndex cache
```

**Contract.** `SearchService.search` returns `[SearchResult]` where
`SearchResult` is a lightweight value type carrying the entry id, a
`SearchScope` (`.session` / `.saved`), the matched field, and a relevance
score. The UI maps results back to its row models. This keeps the heavy
`ClipboardEntry` / `SavedHistoryEntry` objects out of the search hot path.

---

## 7. Kind-Keyword Predicate Centralization

The audit found the same inverted bug in two files because the predicate
was duplicated. Phase 18 moves it to one place:

```swift
extension SearchService {
    /// Keywords a user might type to filter by kind, lowercased.
    static let kindKeywords: [ClipboardKind: [String]] = [
        .plainText:     ["text", "plain"],
        .url:           ["url", "link"],
        .fileReference: ["file", "files"],
        .richText:      ["rtf", "richtext", "rich"],
        .html:          ["html"],
        .image:         ["image", "img", "photo", "picture"],
        .pdf:           ["pdf"],
    ]

    /// True if `query` references the entry's kind keyword.
    static func kindKeywordMatches(query lowercasedQuery: String, kind: ClipboardKind) -> Bool {
        guard let keywords = kindKeywords[kind] else { return false }
        return keywords.contains { lowercasedQuery.contains($0) }
    }
}
```

Both `SavedHistoryStore.search` and the session search call this. The
keyword map is data-driven, so adding a future kind (e.g. `.color`) is a
one-line table change with no predicate logic to copy.

---

## 8. Fetch-Limit & Paging Strategy

**Problem.** `maxFetchLimit = 500` is shared by `fetchAll`, `search`, and
the integrity audit. Users beyond 500 rows lose correctness silently.

**Fix.** Stop using `fetchAll()` as the input to `search()`. Instead, push
the query into a SwiftData `FetchDescriptor` predicate so SQLite filters
before materializing rows:

```swift
let descriptor = FetchDescriptor<SavedHistoryEntry>(
    predicate: #Predicate { entry in
        entry.plainText.localizedStandardContains(query) ||
        entry.previewText.localizedStandardContains(query) ||
        // ... remaining fields
        true
    },
    sortBy: [SortDescriptor(\.savedAt, order: .reverse)]
)
descriptor.fetchLimit = 200   // results page, not the full store
```

- `localizedStandardContains` is the Apple-recommended, locale-aware,
  case/diacritic-insensitive predicate (macOS 13+).
- The 500-row `fetchAll` cap stays for **bulk** operations (dashboard
  counts, integrity audit) but is no longer in the search path.
- The integrity audit gets its **own** unbounded enumeration path (it must
  see every row to detect orphans) — implemented as a streaming
  `FetchDescriptor` with `fetchLimit = 0` (unbounded) and properties
  limited to id + blob paths via `propertiesToFetch`.

---

## 9. Indexing Strategy (Token Cache)

For histories under ~1,000 rows, predicate pushdown is fast enough. Above
that, we add an optional in-memory token index.

**Why not FTS5?** SQLite FTS5 is available under SwiftData only via raw
SQL, which breaks the lightweight-migration story and adds operational
complexity disproportionate to v1 needs. A token cache gives 90% of the
benefit at 10% of the risk.

**Design.**
- `SearchIndex` is a `[String: Set<UUID>]` mapping lowercased word tokens
  → entry ids, plus a `[UUID: SavedHistorySnapshot]` for fast row
  reconstruction.
- Built lazily on first search after launch; rebuilt if the store's
  `savedCount` disagrees with the index size (cheap sanity check).
- Invalidated incrementally on `save` / `delete` / `clearAll` via the
  existing `ObservableObject` bridge.
- Lives in memory only — never persisted. If missing, it is rebuilt
  transparently. Zero migration risk.

**Threshold.** Index is only built when `savedCount > 1000`. Below that,
predicate pushdown is used directly. This keeps small-history users on the
simplest path.

---

## 10. UI/UX Changes

Minimal and additive:

1. **Saved History search bar** — unchanged externally, but now backed by
   `SearchService` (no visible behavior change beyond correct PDF results).
2. **Quick Switcher no-results state** — the existing static "Search Saved
   History…" hint becomes a **tappable row** that opens Saved History with
   the current query pre-filled. One new affordance, no new window.
3. **Result count** — show "N matches" in the Saved History footer when a
   query is active (already partially present; standardize).

No new top-level windows. No new settings. No new permissions.

---

## 11. Testing Strategy

| Layer | Tests |
|---|---|
| `SearchService` | Unified ranking, scope separation, kind-keyword centralization, empty/whitespace, locale diacritics. |
| `SavedHistoryStore.search` | Predicate pushdown correctness vs. old in-memory filter (parity test), >500-row paging, `localizedStandardContains` diacritic-insensitive match. |
| `SearchIndex` | Build, incremental invalidate, rebuild-on-mismatch, threshold gating (<1000 skips index). |
| Regression | `PDFKeywordSearchTests` (already added) stays green; add image-keyword parity tests. |
| Performance | New `PerformanceHardeningTests` case: 5,000 saved entries, search < 50 ms (index path) and < 200 ms (pushdown path). |

All tests run under the existing `swift test` target. No new test
infrastructure.

---

## 12. Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `localizedStandardContains` predicate not compilable in `#Predicate` macro | Medium | Verified against Apple's supported predicate list; fall back to manual filter if needed (parity test catches drift). |
| Token index memory growth | Low | Threshold-gated; bounded by saved entry count; pure cache, droppable. |
| Ranking changes surprise existing users | Low | Keep substring match as the primary signal; ranking only orders ties. |
| Search regressions vs. alpha expectations | Medium | Parity test against the current `SavedHistoryStore.search` output before shipping. |
| Scope creep into fuzzy search | Medium | Explicitly a Phase 19 non-goal; this doc forbids it. |

---

## 13. Implementation Sub-Phases

- **Phase 18A — Centralization.** Extract `SearchService.kindKeywordMatches`,
  rewire `SavedHistoryStore.search` and `SavedHistoryView.filtered` to call
  it. No behavior change beyond the already-fixed PDF bug. Parity tests.
- **Phase 18B — Predicate pushdown.** Replace `fetchAll().filter` with a
  `FetchDescriptor` predicate; add paging. Decouple integrity audit.
- **Phase 18C — Unified service.** `SearchService.search(query:scope:)`
  returns ranked unified results; Switcher and Saved History consume it.
- **Phase 18D — Token index (opt-in).** Build `SearchIndex`, gate at >1000
  rows, wire invalidation.
- **Phase 18E — UX polish.** Tappable "Search Saved History…" row, result
  count in footer, QA pass.

Each sub-phase is independently shippable and independently testable.

---

## 14. Acceptance Criteria

- [ ] All existing tests pass (currently 802 + 6 new from the audit).
- [ ] `PDFKeywordSearchTests` green and extended for the centralized
      predicate.
- [ ] Parity test: new search output equals old search output for a fixed
      1,000-row fixture (excluding the corrected PDF keyword behavior).
- [ ] 5,000-row search completes in < 200 ms (pushdown) / < 50 ms (index).
- [ ] Integrity audit sees all rows regardless of `maxFetchLimit`.
- [ ] No new persistence schema; no migration required.
- [ ] No new permissions, no networking, no new capture formats.
- [ ] `./Scripts/release/build-release.sh && make-dmg.sh && verify-release.sh`
      all exit 0.

---

**End of Phase 18 Design Proposal.**
