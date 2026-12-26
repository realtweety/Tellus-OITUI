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

## Pair 2 — per-app Island suppression (designed and built in this pass)

**Shape.** A list of apps the owner suppresses (Tellus picker). When a notification whose `bundleID` is on the list reaches the queue, the Insula notice is **not presented**: `enqueueNotificationWithInfo:` returns NO without presenting, which the existing contract already handles correctly — `OITIHandleBannerRequest` fades the stock banner only "when our element really went up, so a failure never swallows a notification", so a suppressed notice leaves the stock banner exactly as stock. Insula's own content only; Apple's handling is untouched (the standing rule).

**Builder decisions (marked for the owner's veto):**

1. **Gate**: the suppression check runs under `islandQueuingEnabled` — the pairs are the queuing system's package (the owner's framing for pair 1: "included and always on when the 'Use Queuing System' toggle is on"), so pair 2 lives under the same switch. Apple Mode forces queuing off ⇒ inert; the stored list is preserved (like `IslandMusicAppBundleID`). Safe mode: no hooks, inert.
2. **Storage**: prefs key `IslandSuppressedApps` — an **array of bundle-id strings**, unset/empty = nothing suppressed. Both stores support it natively (OITCore's `objectForKey:` returns the array; Tellus's `write` takes `CFPropertyList`, arrays included) — decided after checking both APIs; the read is defensive (isKindOfClass, non-strings ignored). A joined string was the alternative; the array is the cleaner plist citizen and serialises naturally for the export/import feature.
3. **Check placement**: inside `enqueueNotificationWithInfo:`, **before** the rule-table evaluation — a suppressed notice never reaches `OITIContentRulesNoticeAboutToPresent`, so a suppressed app's notice also never triggers the yield rules (nothing presents ⇒ nothing to yield for). The check is `OITIContentRulesSuppressesNotification(bundleID)` in the rules file (the home of content policy), with a level-1 line: `notice held back: <bundleID> is on the suppression list`.
4. **Live**: the list is read into a global by `preferencesChanged`; the check reads the global at evaluation — no respring for list changes (the queue master switch still needs one, as before).
5. **In-flight notices** when an app gets suppressed: they run out their natural timeout — no yanking (the least surprising behaviour; the queue's existing removal paths own the moment).
6. **Downloads are orthogonal**: the app list suppresses *notifications*; the download element keeps its own source switches (feature 1's `DownloadAppStoreEnabled` / `DownloadBrowserEnabled`). A "suppress an app's download display" pair can come later — one pair at a time.
7. **Tellus**: a `Suppressed Apps` NavigationLink in the Insula Queuing System section (count badge) opening a multi-select picker — the music-app picker's proven app enumeration (`LSApplicationWorkspace`, `com.apple.*` filtered, icons, search) with checkmarks instead of radio choice; each tick writes the array immediately. Reset-This-Page removes the key (= empty list). The section footer gains one sentence describing the pair. "Needs Insula 0.5.0 or later."
8. **Device trigger folded into this increment**: `/tmp/OITINotice.trigger` enqueues a test notice **through the real queue path** (`enqueueNotificationWithInfo:`), so the whole notification path — pair 1's rule machinery and pair 2's suppression — becomes remotely verifiable without the owner's finger: the trigger file's content is the bundle id (empty content = `com.oiti.test-notice`). Set the list remotely to include that id ⇒ expect the held-back line and no element; clear it ⇒ expect presentation. (The PoC trigger deliberately stays unrouted through the queue, per the phase-3 decision — this is a new, separate trigger.)

**Acceptance (device check — fully remote for the core):**

- List contains the trigger's bundle id ⇒ `notice held back` in the log, no element, no banner-fade change; list empty ⇒ the notice presents (and, with a timer running, pair 1's drop line appears — the partial remote check of pair 1; the timer re-show observation stays on the finger-list).
- Remote pref writes need the PrefsChanged Darwin notification or a respring to reach Insula — whichever the phone's tooling allows (established during the check).
- Tellus picker: mechanics (enumerate, filter, search, tick, persist, count) verified from the app side; the look gets the owner's eyes.

**Way back.** Empty the list ⇒ stock Insula notification behaviour. The code change is additive (one check in the queue, one function in the rules, one global, one prefs read, the Tellus picker, the trigger).

## Pair 3 — quiet hours, Focus-lite (stub — designed when its turn comes)

Shape sketch: a Tellus time window; inside it, Insula content holds exactly like the Focus gate would have (DESIGN-Focus-Aware-Rules.md section 5 — that design carries over, the trigger swapping from Focus state to local time; it needs no Control Center module, which is why it survives the Focus pause). Open questions: what happens to held content when the window ends (present vs drop), midnight-spanning windows, and the download element's interaction (it is persistent — hold or keep?).
