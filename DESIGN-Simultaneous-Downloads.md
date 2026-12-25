# DESIGN — Several simultaneous downloads (PLANS item 4, feature 1 of 7)

**Status:** **approved by the owner, 24 Dec 2026** -- the approach (option 1 of 3, with the sketch below) and every **[builder]** decision in the Design section. The approach was his choice with the sketch; he then reviewed the flagged builder calls and approved all of them.

**Progress:** increment A (the Minimal pill expands, the multi test trigger) is **built, installed and device-verified by the owner, 24 Dec 2026** (build `OITI-exp-2026-12-24-b`, commit `13e8942`): "it works... PERFECTLY!!! ... no regressions or anything negative." Increments B (the Detailed element expands: the element's tap toggles the list through a point-carrying tap variant set only for the download element, so the proven notification/prompt/Hello tap paths are untouched; the list swaps into the element's secondary slot, so the provider, the registration and the promotion machinery never change; whether Apple's card grows in place is the device check's question, with re-presenting the element as the fallback) and C (ending rows: a download that ends while others run stays a Done/Cancelled row for its hold -- ~3 s / ~1.6 s, the same holds as the collapsed display -- then leaves; the last download's ending flow is unchanged) are **implemented, build `OITI-exp-2026-12-24-c`, installed and working on the owner's phone (his morning test: "It works")** --

**Polish pass (the owner's morning test also said: "needs a good bit of polishing. Mostly just spacing and where things are placed"; he asked for it all fixed autonomously):** the remote device check (25 Dec 2026, build `OITI-exp-2026-12-24-d` + the `EXPANDED GEOMETRY` dumps and dev triggers described in `DIAGNOSTICS.md`) found the real bugs: the in-place swap laid the 140 pt list out inside the 94 pt card **at the card origin** -- Apple's host does not re-measure or re-place content after registration -- so the list clipped and mispositioned; and the element's tap routing received `{0, 0}` (`locationInView:` on the recognizer returned zero on device), so row taps could never open an app. **The redesign (build `OITI-exp-2026-12-25-a`)**: toggling now **re-presents** the element -- the documented fallback became the primary approach -- so a fresh registration measures and places the expanded content through the proven presentation path (the content slot measured 171.33 pt wide at card-x 83 on the 8 Plus); the tap routing uses the touch location captured by the recognizer (the `TOUCH began` lines prove the capture sees the true coordinates); the list's internal header is hidden inside the element (the chrome already shows the headline, percentage and chevron -- the repetition was the duplication the owner rejected on the AirPods prompt); row percentage columns are slimmer for the narrow slot. The pill (owner-verified "PERFECT") keeps its in-place expansion. **The redesign's device check passed (25 Dec 2026, build `OITI-exp-2026-12-25-a`, remote measurement while the phone was awake):** the owner's real tap on the collapsed element was logged with its true location `{213.9, 53.5}` (the capture fix), the tap re-presented the element (`reason=restyle` dequeue, fresh registration), and the after-layout dump shows the list at the content slot -- `frame {83, 43.67} {171.33, 118}`, inWindow `{94.33, 55}` -- with **the card grown from 94 pt to 184.67 pt** to fit it (the 118 pt height confirms the hidden internal header: 4 + 3×36 + 6); the collapse toggle re-presented back through the same path. What only the owner's eyes can check remains: the row text fit in the slimmer columns, the chevron states, and a row tap opening its app (no remote touch synthesis exists). Build `OITI-exp-2026-12-25-b` restores the dump's list-description line (the re-present build stopped setting the `downloadExpandedView` item key the dump reads, so the row-level numbers were missing from the 09:44 dump); it is staged but **not installed** -- the phone stays on `-a` while the owner tests.

**Feature 1 is device-verified by the owner (25 Dec 2026):** his verdict on the re-presented list -- "This looks MUCH better" -- and the one behaviour no remote check can produce, a row tap, confirmed by him and by the log: `detailed element: a row was tapped, opening com.apple.AppStore` then `open app com.apple.AppStore via launchApplicationWithIdentifier: -> 1` (the test fakes target the App Store, so that is the designed outcome; real downloads carry their app's bundle id). His session also exercised the toggle both ways and the self-collapse below 2 downloads (a finishing download re-presented the element collapsed). One test-mechanism bug surfaced while reading his session: pressing **Start 3 Test Downloads** again stacked duplicate fake entries (the array has no identity check, unlike the tracked-download dictionary), and once one duplicate finished, its sibling would report the identifier back in -- a "Done" download reappearing. Build `OITI-exp-2026-12-25-c` gives the multi start the same re-press contract the single test download always had: already running means "show it again", Stop gives a fresh set.

## Intent and why

The owner's first 0.5.0 feature: the Island must handle several downloads at once **as individuals**, not just as an aggregate. Today N downloads collapse into one aggregate card — the header reads "N downloads" with combined MB, summed speed, mean percentage and the longest ETA — and the individual downloads are invisible; one finishing is a haptic plus a silent re-aggregate unless it was the last one.

The data layer is already multi-aware and stays as it is: `sDownloads` is a dictionary keyed by identifier (`OITIDownloadTracker.xm`), `OITIDownloadSnapshot()` aggregates every tracked download (byte-based and App Store fraction-only records, paused and installing states), `OITIDownloadEnd` removes **only the download that ended**, and the completion haptic fires per ending with a 0.6 s debounce. This feature is a **presentation** feature on top of that.

The owner's words for what it must add: "each with its own progress, finish, cancel."

## The approved concept (owner, 24 Dec 2026)

**Aggregate + tap-to-expand.** The proven aggregate headline stays; tapping it opens a per-download list:

```
Today (2 running):              Expanded (tap):
┌──────────────────────┐        ┌────────────────────────────────┐
│ 2 downloads     47%  │        │ 2 downloads                    │
│ ▓▓▓▓▓▓░░░ 56/120 MB  │  tap → │ ✓ Filza · 12.1 MB      Done   │
│ 12.3 MB/s   ~1 min   │        │ ▓▓▓░░ Muriel assets    63%     │
└──────────────────────┘        │       4.1 MB/s · ~2 min        │
                                └────────────────────────────────┘
```

Approaches considered and dropped: **stacked pills** (one pill per download — N windows, clutter, fights the notification stack and the one-card Island culture) and **always-on rows, Detailed only** (Detailed is not the default look, eats Island space, overflows with many downloads).

## Goals

1. With **2 or more** downloads running, tapping the pill (Minimal look) or the element (Detailed look) shows a list with each download's own state.
2. A download finishing or being cancelled **shows** as a row state (check / "Cancelled"), not only as a haptic and a re-aggregate.
3. The aggregate display and **every existing behaviour stay exactly as they are** for the collapsed state and for a single download: swipe-up dismissal, the idle limits (MB / percent / seconds), the collapse-until-next-download rule, stack cards, restyle handling, the promotion guard, Apple Mode gating.
4. A device-verification path exists: the test download can spawn several fakes (project rule: everything is device-checked).

## Non-goals

- No change to the aggregate maths or the snapshot; no change to the tracker's data model.
- No user-initiated pause/resume/cancel **actions** — "cancel" here is the state shown when a source reports a cancel (`OITIDownloadFinish(id, NO)`); sources do not expose a cancel we could call.
- No history of finished downloads beyond the short-lived ending rows (notification history is closed for 0.5.0).
- No second Island element and no new registration — the expansion is content inside the one existing element / pill, so the promotion machinery is untouched.
- No new settings keys; the expansion is an interaction, not a preference.

## Anti-goals (failures even if it "works")

- Regressing the single-download flow — the owner has tested the download bar extensively; with one download, everything must behave exactly as today.
- Touching the queue, the rules or the promotion machinery more than the content swap requires.
- Clutter on the iPhone 8 Plus screen: the expanded list must fit and cap.

## Constraints

- Everything runs on the main thread, like the whole tracker.
- **Minimal look:** the pill is our own `UIWindow` (`OITIDownloadPillWindow`, hit-test passes everything except the pill through) with an up-swipe gesture already on it — it can grow and host rows; a row tap gesture must coexist with the existing swipe.
- **Detailed look:** an Apple SystemAperture element; our content goes in the providers (today the secondary slot is `OITIBuildDownloadStack` — a vertical stack of bar + detail label). The list replaces that content in the expanded state; the element's geometry rules (layout modes, the 260 pt content width) apply.
- Row content may show file names (the UI already does — "Arc - <file name>"); the log redaction of browser file names (`OITIDownloadLogTitle`) stays exactly as it is.
- iOS 16 rootless, no new dependencies, no new hooks.

## Design

**When the expansion exists** — only while 2 or more downloads are tracked. A single download keeps today's full-detail display and its tap does nothing (the aggregate already shows everything). **[builder]**

**The affordance** — when 2+ are running, a small disclosure chevron beside the "N downloads" header in both looks, so the tap is discoverable; it flips when expanded. **[builder]**

**A row** (both looks, same view builder): status glyph or nothing · app name and file/title · the download's own progress — its percentage, and in byte mode its own downloaded/total, speed and ETA (in fraction mode, just the percentage and the state word: Downloading / Paused / Installing…). Rows are ~36 pt, ≤ 260 pt wide, built from the per-id records in `sDownloads` (the snapshot's per-download data is already computed there).

**Endings, per download** — when one of N ends, its row flips to a state instead of vanishing: completed → a green check (`OITICheckBadgeView`, the Detailed look's existing completion badge) and "Done", held ~3 s (today's completion hold); cancelled → red "Cancelled", held ~1.6 s (today's cancel hold); then the row leaves. If it was the **last** download, today's ending flow runs unchanged (the element/pill completion state and dismissal). The haptic stays per ending. **[builder — the holds mirror the existing ones]**

**Minimal look expansion** — the pill window grows (animated) and the list replaces the aggregate content inside the pill; width stays `sDownloadPillWidth`, height grows with the rows (the pill's `relayout` already sizes from its content). Swipe-up still dismisses everything, expanded or not. Tapping the chevron (or the aggregate area) collapses back. **[builder]**

**Detailed look expansion** — the element's secondary content swaps from the bar+detail stack to the list (same element, same registration — the promotion guard and the system-dismissal recovery keep working because nothing about the element changes, only the views inside). The headline keeps "N downloads" and the trailing keeps the aggregate percentage. The chevron collapses back. The stack card, if a notice has pushed the download down, stays the aggregate — expansion is an interaction with the live element, not with a history card. **[builder]**

**Restyle while expanded** — switching the look (Minimal ↔ Detailed) presents the new host collapsed; the expanded state is not carried across. **[builder]**

**Motion** — the expand/collapse animation respects Reduce Motion, like the completion check already does (`playAnimated:!UIAccessibilityIsReduceMotionEnabled()`). **[builder]**

**Row tap** — a running row opens its source app via `OITIOpenApp(bundleID)` (the path the AirPods prompt proved); a row whose bundle id is missing or empty is inert; finished/cancelled rows are inert (a history moment, nothing to open). Row taps are row-level gesture recognizers, not element taps — the download element keeps having no whole-element tap action, as today. **[builder — veto welcome; the precedent is notification/prompt taps opening apps]**

**Row cap** — at most 5 rows; beyond that, the 4 most-advanced plus a non-tappable "+N more" line. **[builder]**

**Updates while expanded** — the existing 0.5 s timer already drives `OITIDownloadsRefresh`; in the expanded state it refreshes the rows in place (and re-sizes the pill). Ending rows follow the holds above even while the list is open; a new download starting re-expands nothing on its own (the user's expanded state stays; the new download simply joins the list). **[builder]**

**Test download, multi** — the test mechanism (`OITIFakeDownloadStart/Stop`, triggered from `OITI/Tweak.xm`) gains the ability to run several fakes at once with staggered sizes/speeds, including at least one fraction-only fake so the mixed byte/fraction snapshot mode is exercised — this is how the feature gets its device check. The trigger shape, settled while building: a new Darwin notification `com.wilburt.oiti/TestDownloadMulti`, observed in `Tweak.xm` beside the existing single-download ones (stable code, not the pre-RC probe file), fired by a **"Start 3 Test Downloads"** button in Tellus > Download Progress; Stop ends every running test download. **[builder -- decided 24 Dec 2026]**

**Logging** — level-1 `DOWNLOAD` lines for expand/collapse ("pill expanded: N rows", "element expanded: N rows") and for a row ending inside an expanded list; `DIAGNOSTICS.md` gains the lines when this ships.

**Failure handling** — every new path is defensive the way the tracker already is: a missing bundle id makes a row inert, an expansion with 0 tracked downloads collapses, a failed grow simply keeps the aggregate. Nothing here can throw into SpringBoard: no new hooks, no new classes Apple owns.

## Acceptance (the device check, per the project's rules)

1. **Multi-fake test**: with the test trigger running 3 fakes (one fraction-only), the pill shows "3 downloads"; tap expands; the 3 rows show their own states; one fake finishing flips its row to Done (+ haptic), the aggregate updates after the row leaves; tap a running row → its app opens; swipe-up dismisses everything.
2. **Single-download regression**: one fake (and one real browser + one real App Store download separately) behaves **exactly** as today — display, endings, limits, swipe, haptic.
3. **Detailed look**: the same walkthrough through the element, including the stack card staying aggregate when a notice pushes the download down.
4. **The existing limits**: idle-after-MB/percent/seconds still collapse an expanded list (it goes away like today's pill); collapse-until-next-download still holds.
5. **Apple Mode**: whatever gating the download feature has under Apple Mode is unchanged (the completion haptic is already forced off there).
6. `tools/offline_check.sh` green, CI green, installed on the owner's iPhone 8 Plus, and the owner's eyes on it.

## What is left to the builder

The plan (settled in the implementation plan, project style): the row view code and its two hosts (pill growth, element secondary swap), the chevron glyph, the multi-fake trigger shape, the refresh path for expanded state, the ending-row holds, and the DIAGNOSTICS lines. The aggregate maths, the snapshot and the queue are not touched.

## Build plan (three increments, each CI-green and device-checkable)

Tracer-bullet order: the first increment is end-to-end visible, the later ones extend it. Each increment is committed with its code (doc changes ride along, per the owner's 24 Dec rule that docs-only changes are not committed on their own), passes `tools/offline_check.sh`, builds in CI, installs on the owner's iPhone 8 Plus, and gets his eyes before the next starts.

- **Increment A -- the Minimal pill expands, end to end.** The row view builder (one row from an `sDownloads` record: status glyph, app · file, its own percentage plus bytes/speed/ETA, or percentage plus state word in fraction mode); the expanded state on `OITIDownloadPill`; the chevron beside "N downloads" while 2+ downloads are tracked; tap grows the pill into the list, the chevron (or the aggregate area) collapses it; row tap opens the source app via `OITIOpenApp(bundleID)` (inert without a bundle id); rows refresh from the existing 0.5 s timer; and the multi-fake test trigger (several fakes, staggered sizes/speeds, at least one fraction-only) so the whole thing is visible on the test download. The Detailed look stays aggregate for now.
- **Increment B -- the Detailed element expands the same way.** The chevron in the headline; tap swaps the element's secondary content (the bar+detail stack) to the list and back; the same row builder and row-tap behaviour; the stack card stays aggregate; a restyle while expanded presents collapsed.
- **Increment C -- per-download endings, logging, acceptance.** Ending rows inside an expanded list (Done held ~3 s with `OITICheckBadgeView`, Cancelled ~1.6 s, then the row leaves; the last download's ending flow unchanged); the level-1 `DOWNLOAD` lines for expand/collapse/row endings and their `DIAGNOSTICS.md` entries; and the full acceptance walkthrough -- the six points above, the single-download regression pass, and the Reduce Motion check.

Way back: every increment is additive beside the existing single-download paths -- reverting an increment restores today's behaviour exactly (git revert; the feature has no data or settings migration anywhere).
