# DESIGN — New context-rule pairs (0.5.0 feature 3)

**Status: pair 1 is designed and built in this pass; pairs 2–3 are stubs, designed when their turn comes. The owner approved the order 1 → 2 → 3 ("Your suggested order looks good to me!").**

The rule table (`OITI/IslandContent/OITIContentRules.xm`) is the machinery; pairs are added one at a time, each device-verified (the owner's standing rule). The research (`OITIContentResearch.xm`, `OITIContentAutoMatches`) named the element types seen on the test phone: charging, AirPods, **timer** (`systemApertureElementIdentifierTimer`), **now playing** (`systemApertureElementIdentifierNowPlaying`), **hotspot** (identifier prefixed `SBSystemApertureStatusBarPillElement` and containing `tethering`), activity. Matching is by identifier/client, never class name (the standing rule).

## Pair 1 — elements that yield to Insula notices (built in this pass)

**Shape.** Rule 1 generalised: when an Insula notification is about to present (trigger (a)), every tracked registration whose element type the owner has opted into ends via `dropForGood`. Charging stays always-on under the master switch (rule 1's behaviour is unchanged — it now runs through the generalised path); the new types are each behind their own Tellus toggle. **Defaults (owner, 25 Dec, after the first build): ON — the yields are part of the queuing system's package, "like the other yielding stuff" (charging has no toggle; these behave the same way unless unticked). The toggles remain as per-element opt-outs.**

| Prefs key | Tellus toggle | Element |
|---|---|---|
| `islandYieldTimerEnabled` | "Timer Yields to Notices" | `systemApertureElementIdentifierTimer` |
| `islandYieldNowPlayingEnabled` | "Now Playing Yields to Notices" | `systemApertureElementIdentifierNowPlaying` |
| `islandYieldHotspotEnabled` | "Hotspot Yields to Notices" | `SBSystemApertureStatusBarPillElement…tethering…` |

**Why.** The logic the owner already approved for charging — "a notice matters more than Apple's chip right now" — extended to the other elements the research found on his phone. The per-element toggles exist because the right answer can differ per element (hiding the music chip mid-song might be unwelcome): with the defaults ON, an element whose yielding misbehaves (the re-show question below) is one untick away.

**Builder calls.**

1. The matchers mirror the research's verified ones exactly (name equality for timer/now playing; prefix+contains for hotspot) — the research proved these against real registrations on the phone.
2. `OITIContentRulesNoticeAboutToPresent` generalises from "the newest charging registration" to "every tracked registration matching an active yield type": matches are collected strongly under `@synchronized`, removed from the table, then dropped one by one with the type named in the level-1 `dropForGood` line.
3. The toggles are **live** (read into globals by `preferencesChanged`; the matchers read the globals at evaluation) — no respring, unlike the master switch, which gates hook installation. Apple Mode forces all three off (same reasoning as `islandQueuingEnabled`: these customise Apple's elements).
4. Tellus: three toggles in the Insula Queuing System section + Reset-This-Page entries. Three toggles over a multi-select controller: simpler, matches the existing row pattern; revisitable if the list grows.
5. Way back: untick the toggles (or Apple Mode / master switch off) and only rule 1's behaviour remains; the code change is additive (matchers + a generalised loop + three globals).
6. **Builder call superseded once (owner, 25 Dec, after the first build):** the three toggles ship default ON, not opt-in -- "included in 'Use the Queuing System' like the other yielding stuff". The toggles stay as per-element opt-outs (removing them entirely was not asked for and would take the music-chip escape hatch away).

**Device-check questions — the phone decides these:**

- **Re-show:** after `dropForGood` on a timer/now-playing element and the notice ends, does Apple re-register (does the chip come back)? Round 2 proved "Apple does not re-register while the trigger persists" for charging; the re-show path after the trigger ends is unproven for these types. If a chip never comes back, the toggle stays the owner's informed choice — or gets reverted.
- **Hotspot on this phone:** whether the hotspot element registers at all on the 8 Plus (the matcher came from the research's vocabulary; the production rule is only as good as the registrations it sees). The level-1 log answers it passively: the type appears in a drop line or it never does.

## Pair 2 — per-app Island suppression (stub — designed when its turn comes)

Shape sketch: trigger (a); condition: the notice's bundleID is on the owner's suppression list (a Tellus app picker — the `LSApplicationWorkspace` pattern the music-app picker proved); action: the Insula notice is not presented; stock behaviour is untouched (the standing rule). Open questions to settle at design time: what "suppressed" means for the stock banner path (it should mean nothing — Insula's own content only), what happens to a notice already on screen when its app gets suppressed, and the Tellus list UX.

## Pair 3 — quiet hours, Focus-lite (stub — designed when its turn comes)

Shape sketch: a Tellus time window; inside it, Insula content holds exactly like the Focus gate would have (DESIGN-Focus-Aware-Rules.md section 5 — that design carries over, the trigger swapping from Focus state to local time; it needs no Control Center module, which is why it survives the Focus pause). Open questions: what happens to held content when the window ends (present vs drop), midnight-spanning windows, and the download element's interaction (it is persistent — hold or keep?).
