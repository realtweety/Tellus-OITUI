# DESIGN — New context-rule pairs (0.5.0 feature 3)

**Status: pair 1 is designed and built in this pass; pairs 2–3 are stubs, designed when their turn comes. The owner approved the order 1 → 2 → 3 ("Your suggested order looks good to me!").**

The rule table (`OITI/IslandContent/OITIContentRules.xm`) is the machinery; pairs are added one at a time, each device-verified (the owner's standing rule). The research (`OITIContentResearch.xm`, `OITIContentAutoMatches`) named the element types seen on the test phone: charging, AirPods, **timer** (`systemApertureElementIdentifierTimer`), **now playing** (`systemApertureElementIdentifierNowPlaying`), **hotspot** (identifier prefixed `SBSystemApertureStatusBarPillElement` and containing `tethering`), activity. Matching is by identifier/client, never class name (the standing rule).

## Pair 1 — elements that yield to Insula notices (built in this pass)

**Shape.** Rule 1 generalised: when an Insula notification is about to present (trigger (a)), every tracked registration whose element type is one of the package's yields via `dropForGood`. **The yields are unconditional under the master switch, charging-style (owner, 25 Dec, second call: "Since the three new things are included and always on when the 'Use Queuing System' toggle is on, we should get rid of the other three new toggles")** — charging, timer, now-playing and hotspot all yield when the queuing system is on; there are no per-element prefs keys, globals or Tellus controls:

| Element | Matcher (identifier, per the research's verified matchers) |
|---|---|
| charging | `SBChargingSystemApertureElementProvider` (rule 1, unchanged) |
| timer | `systemApertureElementIdentifierTimer` |
| now playing | `systemApertureElementIdentifierNowPlaying` |
| hotspot | identifier prefixed `SBSystemApertureStatusBarPillElement` and containing `tethering` |

**Why.** The logic the owner already approved for charging — "a notice matters more than Apple's chip right now" — extended to the other elements the research found on his phone, and the owner settled the controls question twice (first: on by default, "like the other yielding stuff"; then: no toggles at all — the package is the package). If an element's yielding misbehaves on a phone (the re-show question below), the recourse is a behaviour fix or a new decision — not a hidden knob.

**Builder calls.**

1. The matchers mirror the research's verified ones exactly (name equality for timer/now playing; prefix+contains for hotspot) — the research proved these against real registrations on the phone.
2. `OITIContentRulesNoticeAboutToPresent` generalises from "the newest charging registration" to "every tracked registration matching an active yield type": matches are collected strongly under `@synchronized`, removed from the table, then dropped one by one with the type named in the level-1 `dropForGood` line.
3. The yields are evaluated when a notice presents (trigger (a)); the only gate is the master switch (hook installation — toggling it needs a respring, as before). There are no per-element settings, so nothing needs keeping in sync live.
4. Tellus: no new controls — the queuing section's footer documents the package ("Apple's charging, timer, now-playing and hotspot elements yield to Insula notices"). The briefly-lived prefs keys from the intermediate builds are ignored if present.
5. Way back: the master switch off (or Apple Mode) and Apple's elements behave stock; the code change is additive (matchers + a generalised loop).
6. **Two supersessions recorded (owner, 25 Dec):** first the per-element toggles ship default ON ("included in 'Use the Queuing System' like how the other yielding stuff is"), then the toggles are removed entirely ("Since the three new things are included and always on when the 'Use Queuing System' toggle is on, we should get rid of the other three new toggles"). The final shape is the unconditional package above; if an element's yielding misbehaves (the re-show question below), the recourse is a behaviour fix or a new decision — not a hidden knob.

**Device-check questions — the phone decides these:**

- **Re-show:** after `dropForGood` on a timer/now-playing element and the notice ends, does Apple re-register (does the chip come back)? Round 2 proved "Apple does not re-register while the trigger persists" for charging; the re-show path after the trigger ends is unproven for these types. If a chip never comes back, the toggle stays the owner's informed choice — or gets reverted.
- **Hotspot on this phone:** whether the hotspot element registers at all on the 8 Plus (the matcher came from the research's vocabulary; the production rule is only as good as the registrations it sees). The level-1 log answers it passively: the type appears in a drop line or it never does.

## Pair 2 — per-app Island suppression (stub — designed when its turn comes)

Shape sketch: trigger (a); condition: the notice's bundleID is on the owner's suppression list (a Tellus app picker — the `LSApplicationWorkspace` pattern the music-app picker proved); action: the Insula notice is not presented; stock behaviour is untouched (the standing rule). Open questions to settle at design time: what "suppressed" means for the stock banner path (it should mean nothing — Insula's own content only), what happens to a notice already on screen when its app gets suppressed, and the Tellus list UX.

## Pair 3 — quiet hours, Focus-lite (stub — designed when its turn comes)

Shape sketch: a Tellus time window; inside it, Insula content holds exactly like the Focus gate would have (DESIGN-Focus-Aware-Rules.md section 5 — that design carries over, the trigger swapping from Focus state to local time; it needs no Control Center module, which is why it survives the Focus pause). Open questions: what happens to held content when the window ends (present vs drop), midnight-spanning windows, and the download element's interaction (it is persistent — hold or keep?).
