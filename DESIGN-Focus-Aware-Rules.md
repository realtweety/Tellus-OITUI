# DESIGN — Focus/DND-aware Island rules (0.5.0 feature 2)

**Status: PAUSED by the owner (25 Dec 2026): "for now, we stop the Focus thing and work on other stuff."** The measurement session is blocked only by the toggle path: the owner's Control Center has no Focus module (a Control-Cent tweak interferes; toggling the tweak off/on did not restore it). For resuming later, the CC module is NOT needed -- Siri ("Hey Siri, turn on Do Not Disturb") or a Shortcuts action toggles Focus. Everything else is ready: the behaviour is decided (section 4), detection is mapped (the sweep results below: the hook is fixed in `-f` and installed on the phone, SpringBoard calls `isActive` by itself at boot, `serviceForClientIdentifier:` and `sharedActivityManager` are confirmed), and the implementation waits only on the owner's toggle session's numbers. The `-f` spike stays on the phone as harmless log-only instrumentation (level 1, passive); the next feature build replaces it.

PLANS item 2: *"Focus/DND-aware rules. The Island's behaviour follows the Focus mode, on the proven rule table. The exact behaviours are settled with the owner when it is designed."* This document is that design pass: what we know about reading Focus state on jailbroken iOS 16, how to verify it on the phone before building on it, and the behaviour menu for the owner.

## 1. What exists today (the proven rule table)

The rule table (`OITI/IslandContent/OITIContentRules.xm`, DESIGN-Island-Content.md §5.4/§15/§16) is the machinery this feature extends:

- **The registration tracker** hooks `-[SAUISystemApertureManager registerElement:]` (%orig first, encoding-checked `@24@0:8@16`, `@try`-wrapped, never fatal) and records Apple's registrations weakly (identifier, client, time) keyed by the assertion.
- **Rules match by identifier and/or client — never class name** — and act through `dropForGood` (`invalidateWithReason:layoutModeChangeReason:` on the next turn of the main queue; the round-2-proven clean end).
- **Two trigger types exist:** (a) "an Insula notification is about to present" — `OITIContentRulesNoticeAboutToPresent()`, called from the queue's single notification entry point (`OITIContentQueue.xm:53`, `enqueueNotificationWithInfo:`); Rule 1 (charging) lives here. (b) "an Apple element registered" — the tracker's hook; Rule 2 (AirPods → prompt + drop) lives here.
- **Gates everywhere:** `islandQueuingEnabled` is the master switch (off by default, forced off in Apple Mode), `sSafeModeActive` is the belt-and-braces, level-1 logging on the RULES tag says what fired and what stayed inert.
- **The standing rule:** rules are added **one pair at a time with the owner**; the table stays a small code-driven table, not a scripting language.

A Focus-aware feature adds a third input to this machinery: **the Focus state** — a condition the triggers can consult, and a new trigger type ("the Focus state changed") if a rule needs to react to the change itself rather than sample it.

## 2. Detection research — what signal can we read?

There is **no public API** for a SpringBoard tweak to read Focus state (`INFocusStatusCenter` is app-facing: it needs the Communication Notifications capability, the Focus Status usage description, and the user's Focus Status sharing turned on — and it reads back `false` without all of that; it is not viable here). The jailbreak community's signals, with their evidence:

| # | Signal | Evidence | Shape |
|---|--------|----------|-------|
| A | **`-[DNDState isActive]`** | Shake2Toggle (active jailbreak tweak, iOS 14–16) hooks exactly this method to cache DND state in-process | In-process ObjC; something in SpringBoard calls it (the status-bar moon path), but the call cadence is unknown — a passive cache is only as fresh as the last call |
| B | **Distributed notifications** `_NSDoNotDisturbEnabledNotification` / `_NSDoNotDisturbDisabledNotification` | The macos-focus crate documents these as the primary Focus-change bus (Control Center, the macOS menu-bar moon, and Atoll — a Dynamic-Island-style tweak — all observe them) | **Not available on iOS** — the iOS SDK does not declare `CFNotificationCenterGetDistributedCenter` (the first spike build proved it at compile time, 25 Dec 2026); this is the macOS bus. On iOS the Darwin names in row C are the candidate change signals |
| C | **Darwin notifications** `com.apple.donotdisturb.enabled` (binary), `com.apple.notificationcenter.dnd.state.changed`, `com.apple.focus.assertion.state.changed`, `com.apple.focus.status.changed` | The same crate's "legacy belt-and-suspenders" set; `com.apple.donotdisturb.enabled` is the name simctl/notifyutil use for the binary DND state | Observable with the project's existing `OITObserveDarwinNotification` helper (Tweak.xm already uses it 7×); fire on change only |
| D | **The daemon chain** `donotdisturbd` → `DNDModeAssertionService` / `DNDModeSelectionService` → `FCActivityManager` | Michel Barnich's Control-Center→daemon trace (the activation path `activateModeWithDetails:...`, `-[FCActivityManager setActivity:active:withLifetime:reason:]`) | The authoritative state lives behind XPC with entitlement gates (`dnds_hasAnyValidEntitlement`, `dnds_hasModeAssertionEntitlementForClientIdentifier:`) — SpringBoard may well be allowed to query it, but the query selectors are undocumented and must be probed, not guessed |

**The honest summary:** no single documented signal gives both *the change* and *the state at launch*. A and B/C complement each other (a hook caches state when called; notifications catch changes in between), and D may offer a direct query once probed. Which combination actually fires on the owner's iPhone 8 Plus / iOS 16.7.16 / Dopamine is a device question — the same class of question the download geometry was, and the project's answer there was: measure first.

## 3. Increment 0 — the detection spike (measure before building)

A diagnostics-only build (no behaviour change, nothing presented, nothing dropped) that answers, on the real phone, which signals fire:

1. **Observe** C: `OITObserveDarwinNotification` for the four Darwin names. Every arrival logged (tag FOCUS, level 1) with the name. (B is not observable on iOS — the SDK does not declare the distributed center; see section 2. The Darwin arrival log does not carry the notification's value — the state comes from the hook and the sweep.)
2. **Hook** `-[DNDState isActive]` (A): log every call with its return value, and keep the latest value in a global. (Log volume is the question — if SpringBoard calls it in a loop, the log says so and the spike can rate-limit.)
3. **Probe** D read-only: at launch and on the dev trigger, check class existence and enumerate methods (filtered to `activ|focus|dnd|disturb|mode|state|assert`) for `DNDState`, `DNDModeAssertionService`, `DNDModeSelectionService`, `DNDSRemoteServiceProvider`, `FCActivityManager`, `FBActivitySettingsDataSource` — instance methods and class methods. **The spike calls no private method at all** — not even the proven `serviceForClientIdentifier:` constructor; `class_copyMethodList` on the class and its metaclass already shows what the implementation increment can use, and enumeration cannot crash SpringBoard into safe mode.
4. **Dev trigger** `/tmp/OITIFocusProbe.trigger` (the level-1 poller pattern from the download work): one touch runs the whole probe sweep on demand, so a measurement session is "touch the file, read the log".

**The test script (the owner's part, ~30 s):** with the spike installed and DiagnosticsLevel 1, toggle Focus on (Control Center), wait ~3 s, off, wait ~3 s, on again, off — then the log is read remotely (the watcher pattern) or pasted. What we read out: which of B/C fire on a real iOS 16 Focus toggle; whether A's hook gets called and how fresh its cache is; what D's classes expose. The winning combination decides section 5's shape.

**Safety:** level-1 logs only; no drops, no presents, no assertion take/invalidate; every probe `@try`-wrapped; installed under the existing diagnostics gating, never in safe mode, and the hooks come out with the build (this is a measurement build, tag-bumped like every other).

**First results -- the launch sweep (25 Dec 2026, build `-e`, on the iPhone 8 Plus / iOS 16.7.16 / Dopamine):**

- **`DNDState` exists in SpringBoard's address space**: 24 instance methods, including `isActive`, `activeModeIdentifier`, `activeModeUUID`, `activeModeAssertionMetadata`, `activeModeConfiguration`, `sb_isBedtimeModeActive`, `sb_isDimmingModeActive`, `sb_isDrivingModeActive`, `_isDNDSettingEnabled:` -- the state, and even the per-mode identity, are reachable in-process.
- **`DNDModeAssertionService` exists**: `activeModeAssertionWithError:` (the state query) and `addAssertionUpdateListener:error:`, `_handleChangeActiveModeAssertion:invalidation:`, `_registerForAssertionUpdatesIfRequiredWithCompletionHandler:` (change listeners) -- both halves of detection have an in-process candidate.
- **`DNDModeSelectionService` exists**: `allModesWithError:`, `availableModesWithError:` -- the mode catalogue (material for any future per-mode work).
- **`FCActivityManager` exists**: class methods `sharedActivityManager`, `newActivityManager`, `newActivityManagerWithIdentifier:`, `activitiesSettingsURL`; instance methods include `setActiveActivity:withLifetime:reason:` (the activation side -- out of scope), `defaultActivity`, `_carDNDStatus`.
- **`DNDSRemoteServiceProvider` and `FBActivitySettingsDataSource` are absent** from SpringBoard's space (daemon-side, or renamed in this build).
- **The spike caught a bug in itself**: `-​[DNDState isActive]` encodes as `B16@0:8` on arm64 (there `BOOL` is C's `bool`), not `c16@0:8` -- the first build's encoding check rejected it, so the hook sat uninstalled (the sweep line said "hook ABSENT, calls: 0"). `-f` accepts both spellings and dumps the two service classes' class methods whole (their constructors do not match the filtered needles).
- **Still pending the owner's session**: do the four Darwin names fire on a real Focus toggle; does the fixed hook get called by SpringBoard (and how often -- the cache's freshness); what `activeModeAssertionWithError:` returns (the implementation increment, called defensively).

## 4. The behaviour — DECIDED by the owner (25 Dec 2026)

**The owner's words:** *"I was thinking that when Focus is on, all of our custom stuff that comes from Insula like Download progress, Hello Startup Anim, etc all stop and don't appear until Focus is turned off."*

That is a Focus gate on **all of Insula's custom content**: notices, the download element, the startup Hello, the music prompt — nothing from Insula appears while Focus is active, and content that arrives during Focus is **held** and presented when Focus is turned off (the literal reading of "don't appear until Focus is turned off"). The gate sits under the existing queue, so the queue's ordering and eviction machinery applies to held items too. What follows from decisions already on record (flagged here so the owner can veto any of them):

- **Held inflow is naturally bounded**: Focus filters at the notification-centre level, so only allowed or bypassed notifications arrive while it is on — the flush on lift is a handful of items, not a night's backlog. No extra staleness cap for now; if a device check shows one is wanted, it is a small addition.
- **The startup Hello is held literally**: booting with Focus on means the Hello waits and plays when Focus lifts. If that feels wrong in the device check, skipping it instead is a one-line change — the owner's call after seeing it.
- **Rule 2 (AirPods) stays inert while Focus is on**: the gate blocks the prompt, and per the 22 Dec decision a prompt that cannot be answered must not eat a system alert — Apple's indicator stays up.
- **Rule 1 (charging) is unaffected**: its trigger is "a notice is about to present", and a gated presentation never fires it.
- **Apple's elements are untouched**: the instruction was about "our custom stuff that comes from Insula"; Apple's elements keep their own handling except by rule (the standing rule), and no Focus rule pair for them is decided yet.
- **The existing gates apply**: the `islandQueuingEnabled` master switch, forced off in Apple Mode (Apple Mode = stock), inert in safe mode, behind its own Tellus toggle (proposed name **"Island Respects Focus"** — the owner has not confirmed the wording).

*The options menu this decision came from, kept for the record:*

- **Option 1 — Focus on ⇒ Insula notices hold.** When Focus is active, a notification that reaches the queue is not presented. Sub-choices: **drop it** (simple, predictable; a notice is time-sensitive — a notice presented hours after Focus lifts is stale) versus **hold and present when Focus lifts** (the queue already holds items; risk: stale content, and a Focus that stays on for hours keeps a growing hold). *Recommendation: drop, logged at level 1 ("held back: Focus active") so the device check can see every one.* — **the owner chose the hold reading, for all content kinds, not just notices.**
- **Option 2 — Focus on ⇒ a chosen Apple element is suppressed by a rule pair.** The rule table's native shape: e.g. "Focus on AND the download element registers ⇒ dropForGood" (downloads keep running, the Island stays quiet), or the charging pair revisited under Focus. Each pair is its own decision, one at a time, per the standing rule. — *Not chosen now; the owner's gate covers Insula's own content, and Apple's elements keep their own handling.*
- **Option 3 — both** (notices hold + one element pair), built as separate increments in that order.
- **Option 4 — nothing user-visible; Focus only informs the existing rules.** E.g. Rule 2's prompt stays up under Focus (an affordance, not a notification) — that is today's behaviour, so "option 4" really means *feature closed, no rule added*. Listed so the menu is honest.

Whatever is chosen: the behaviour sits behind its own Tellus toggle (proposed key `islandRespectsFocusEnabled`, default off, in the Insula Queuing System group), under the `islandQueuingEnabled` master switch, **forced off in Apple Mode** (Apple Mode = stock), and inert in safe mode.

## 5. Architecture sketch (provisional — refined by the spike's numbers)

- **New `OITI/IslandContent/OITIFocusState.xm` (+ `.h`)** — or folded into `OITIContentRules.xm` if the spike shows the signal is a few lines: the observation setup (whichever of A/B/C won), the cached state global (`sOITIFocusActive`), the level-1 logging, and the dev-trigger sweep. `.xm` for the same linkage reason as the rules file. Installed from the `%ctor` hook block, gated on the setting + not safe mode + not Apple Mode — the rules file's gating, verbatim.
- **The rule evaluation consults the state**: `OITIContentRulesNoticeAboutToPresent()` (and any future Focus-change trigger) reads `OITIFocusStateIsActive()`; a Focus-on condition short-circuits the presentation *inside the rules file*, so the queue stays the thin facade it is.
- **Settings**: one new Tellus row (the project's rule: Tellus is the only settings UI — no Settings-bundle work); read in `preferencesChanged` like every other key; Apple Mode block forces it off.
- **The change-trigger question**: if the chosen behaviour only ever needs to *sample* the state at presentation time (option 1), no "Focus changed" trigger is needed at all — the cache + the notification observers keep it fresh, and the rule table gains no new trigger type. If a future pair must *react* to Focus lifting (e.g. re-present held content), the trigger type is added then — one pair at a time.

## 6. Acceptance (the device check, per the project's rules)

1. **The spike's numbers** (section 3) decide the detection mechanism — recorded here with the log lines that proved it, before any behaviour is built.
2. **The chosen pair, on the phone, with the owner's eyes**: Focus on → the behaviour happens (and the level-1 log shows it); Focus off → stock behaviour returns; Apple Mode → nothing happens; safe mode → no hooks.
3. **No regressions**: Rules 1 and 2, the download element and the pill all behave exactly as before with the new setting off (the default) — the same way-way-back the download feature recorded.
4. Offline check + CI green before install; install and the device check run in a wake window like the download verification did.

## 7. Out of scope (explicitly)

- **Turning Focus on/off** from Insula or Tellus (the write path is entitlement-gated at the daemon; "follows Focus" is read-only by design — and the owner never asked for a Focus remote).
- **Per-mode Focus awareness** (which Focus mode is active, per-app allowlists): the signals above are binary "any Focus active"; per-mode state would need D's deeper API and a much bigger probe. Revisit only if the owner asks.
- **Focus Status sharing** (`INFocusStatusCenter`): app-facing, entitlement-bound, and it reads the *sharing* state, not the device's Focus — not viable, not wanted.
- New rule pairs beyond the one settled here (the standing rule: one pair at a time, with the owner).

## Open questions for the owner

1. ~~Which behaviour?~~ **Answered 25 Dec 2026** (section 4): all of Insula's custom content is gated — held during Focus, presented when Focus lifts.
2. **The Tellus toggle's name** (proposed: "Island Respects Focus" — his words when he confirms)?
3. Anything about the spike's test script (section 3) that does not fit how he actually uses Focus?
4. **The build workflow** (his 25 Dec question): iteration builds on his MacBook instead of CI, CI kept for releases and big changes — settled once the Mac is reachable for setup (both Macs were asleep when this was written). The project's build conventions (CLAUDE.md) change with his answer.
