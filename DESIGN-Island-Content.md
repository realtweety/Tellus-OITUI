# Island content architecture — design

> **Status:** draft v2, 22 Dec 2026 — the owner reviewed it and made the four key decisions (recorded in sections 5.1, 6, 9 and 11). This is the "written design, agreed with the owner before any code" that `PLANS.md` item 2 requires. **Phase 1 (section 13) has been implemented, built by CI and device-verified on the owner's iPhone 8 Plus (22 Dec 2026, build `OITI-exp-2026-12-22-b`, commit `16808bf`): the content-item/queue mechanism with Download Progress moved onto it, no visible change.** Phases 2–4 are not started. Every claim about Apple's system is marked: **[verified]** (seen in code or in a research log), **[proposed]** (my design, not yet built), or **[open]** (needs a decision, a measurement, or more research). Class names below were checked against the source, not taken from older docs.

## 1. Scope

One internal mechanism for everything that can appear in the Island — notices, Download Progress, the Hello animation, and the new context-aware prompts — so that activities stop replacing each other, and so Insula's events can be **slotted in beside Apple's own elements without replacing Apple's system**.

This is not a public SDK. It is Insula's internal plumbing. It ships behind settings that are **off by default, off in Apple Mode, and safe-mode friendly**, and it must not change the stock look at defaults (`PLANS.md`, the owner's standing rules).

## 2. Guiding constraints (the owner's, restated)

1. **Slot beside Apple, never replace.** Apple's elements (charging, timer, music, hotspot, AirPods, …) keep their own registration, promotion and removal. Insula only adds its own content and, by rule, drops a specific Apple element when a rule says so.
2. **Two rules are accepted for 0.5.0** (`PLANS.md` item 2):
   - **Rule 1 — charging:** an Insula Island notification arrives while the charging indicator is showing → the charging indicator is cancelled and does not come back when the notification ends. Only while the user uses Island notifications; stock notifications (Apple Mode) do not do this.
   - **Rule 2 — AirPods:** Apple's AirPods connection indicator and Insula's own prompt for the same connection fire at the same time → Apple's is dropped and Insula's has the Island.
3. **New features and diagnostics are off by default, off in Apple Mode, safe-mode friendly, low risk; the stock look at defaults does not change.**
4. **Design before code; existing features move one at a time with a device check and a way back** (`PLANS.md` item 2 phases).
5. **Performance budgets come from on-device measurements**, not guesses (`IDEAS.md` principles; the test phone is an A11). *Amended by the owner's decision (22 Dec 2026): the cost of what is being built here is bear-zero — event-driven bookkeeping, no polling, no per-frame work — so no measurement budget is set for it. See section 9.*

## 3. What is already true (verified from the code)

The pieces a queue needs mostly exist; they are implicit and tangled rather than absent.

### 3.1 One presentation path already exists — [verified]

`OITIPresentNoticeElement(info, reason)` in `OITI/IslandNotifications/OITINoticePresenter.xm` already serves **all three** current content types, told apart only by the `reason` string and special-case branches:

- `"notification"` — real notifications (`OITIHandleBannerRequest`).
- `"startup-hello"` — the Hello animation (`OITI/Startup/OITIStartupHello.xm`).
- `"download-progress"` — Download Progress, Detailed look (`OITI/DownloadProgress/OITIDownloadTracker.xm`).

It builds the element, registers it, schedules its timeout, manages the stack, and attaches tap/swipe recognizers. A parallel removal path, `OITIRemoveNoticeItem(item, reason)`, ends an item and promotes the newest survivor.

### 3.2 The element and its registration — [verified]

- The element class is a runtime subclass, `OITINotificationElement`, of Apple's `SBSystemApertureProvidedContentElement` (`OITINoticeElement.xm`). It answers `hasAlertBehavior` (the newest item), `hasActivityBehavior` (ours but not newest), `hasIndicatorBehavior` (NO) and `preferredAlertingDuration:` (per item: a notice gets the notice duration, a download 86400 s, the Hello its clip length).
- Content is built from `SBUISystemApertureCustomContentProvider` wrappers (leading / trailing / primary / secondary) inside one `SBUISystemApertureContentProvider`.
- Registration goes through `SBSystemApertureController -registerElement:` (or a `SAUISystemApertureManager`), which returns an **assertion** (`SAUIElementAssertion`) — the handle that ends the element.
- The item's identifier must be an **object** answering `elementIdentifier` (a plain string crashed Apple's code); `OITIElementIdentifierStub` does this.
- Dismissal (`OITIDismissNoticeItem`) already ends an element with `invalidateWithReason:layoutModeChangeReason:` — the exact call round 2 validated against Apple's elements.

### 3.3 State is split across globals — [verified]

` sIslandNoticeItems` (the stack, limit 4), `sDownloadItem`, `sStartupHelloItem`, `sPendingNoticeRequest`, `sDownloadShownAt`, `sDownloadDropCount`. Downloads and the Hello are tracked **beside** the stack, with ad-hoc interactions (a running Detailed download is spared eviction; the Hello yields to charging via `OITIIsChargingSystemElement`). This split is the main thing a queue would unify.

### 3.4 Failure machinery already exists — [verified]

- **Promotion guard** (`OITINotificationHooks.xm`): hooks `-[SAUISystemApertureManager _reevaluatePromotedElements]`; while any OITI element is live it catches the exception Apple throws when an element has no view controller, logs it, dismisses our items, and after **5** catches switches element creation off until the next respring (`sPoCDisabledAfterFailure` + the `OITIElementsOff.plist` Settings banner). With none of ours live it **rethrows**, so Apple's own behaviour is never changed.
- **Element recovery breadcrumb** (`OITINoticeSupport.xm`): written synchronously just before the risky `registerElement:` call; a crash leaves it, and the next launch opens a short window with elements off (stock banners) — `OITIElementRecoveryActive`.
- **Respring-loop guard** (`OITISafety.xm`): records each launch, trips **safe mode** (no hooks installed) after 5 launches in 120 s, clears history after 45 s stable; a respring requested from Insula's settings does not count.
- **Apple Mode**: one override block in `preferencesChanged` forces the customisation flags off (so every feature, including a future queue, must be gated there too).

### 3.5 The stack cards are notification-only — [verified]

`OITI/IslandNotifications/OITINoticeStackCards.xm` draws the older notices as cards under the Island. This is a notification-specific renderer; it is **not** part of the core element path and phases 1–2 must leave it untouched.

## 4. What the research established (rounds 1, 1b, 2)

From `LEARNINGS.md` ("Apple's Island elements and alerts", "Dropping Apple's Island elements") and the round-2 log (`~/Downloads/content-round2.log`). All on the owner's iPhone 8 Plus, iOS 16.7.16.

- **[verified]** Everything registers through `-[SAUISystemApertureManager registerElement:]` and gets an `SAUIElementAssertion`. Match Apple's elements by **identifier and client, never class name** (class names can be obfuscated — the flashlight's was `_a1OpyV3kGCtoOwB`).
- **[verified]** The promotion order is whatever `-[SBSystemApertureElementAuthority elementsOrderedByPromotionFromTemporallyOrderedElements:withPreviousOrdering:]` returns. Apple promotes **one alert at a time**; alerts stay promoted 3.0 s and, without intervention, **come back** after an OITI notice ends (round 1b: charging and AirPods both returned and ran a fresh 3.0 s).
- **[verified, round 2]** An Apple alert **can be dropped for good**, two ways, both safe on charging and on AirPods:
  - **`filter`** — take the element out of the promotion order the authority returns, for as long as its registration lives (the `ORDER` line then shows `filtered=[…]`). Soft drop; the registration is untouched.
  - **`invalidate`** — call `invalidateWithReason:@"OITI" layoutModeChangeReason:0` on the element's **assertion**. Hard drop; the call runs the normal removal chain, **returned cleanly (no exception, no crash)**, and Apple **did not re-register** the element while the trigger persisted (charger connected / AirPods in ear).
- **[verified]** A control run with nothing armed showed normal 3.0 s charging behaviour — the research hooks do not affect Apple when unused.
- **[open]** What starts an Apple element's removal **on its own** was never caught (round 1b). **[open]** Hardware-Island-phone behaviour. **[open]** Whether `filter`/`invalidate` are equally safe for **non-alert** elements (timer, Now Playing, activities) — only alerts were tested.
- **[open]** A `filter` is keyed to one registration; a **later** registration of the same kind is not filtered (round 2 saw one charging registration ~40 s after a filtered one, promoted normally). Whether that second registration was a user replug or Apple re-registering was not established.

## 5. Proposed design

Three layers, each small. The point is to make the existing implicit path explicit, not to rewrite it.

### 5.1 Content item / provider — [proposed]

Replace the loose `info` dictionary + `reason` string + the `sDownloadItem`/`sStartupHelloItem` globals with one **content item** object that describes itself:

- `kind` (notification / download / hello / prompt / …),
- the four content views (leading / trailing / primary / secondary) — or a builder block,
- `priority` and `lane` (see 5.3),
- `timeout` (0 = the source decides when it ends, as a download does today),
- `interruptible` / `interrupts` (can it be replaced; does it replace what is showing),
- callbacks: `onTap`, `onDismiss`, `onEnd`.

A **provider** is whatever produces items (the banner hook, the download tracker, the Hello, a future context rule). Providers hand items to the queue; they do not touch Apple's classes directly. The current `OITIPresentNoticeElement`/`OITIRemoveNoticeItem`/`sIslandNoticeItems` become the queue's internals, so **phases 1–2 change no look or behaviour** — the item object is a repackaging of what the `reason` branches already special-case.

> **Pushback / risk:** the temptation is a grand unified renderer. Resist it. The Detailed download look, the Hello's video card and the notification stack have genuinely different views and timings; the abstraction should cover *lifecycle and ordering*, not force one view model. If a feature does not fit the item shape, it stays on the old path until it fits.

> **Decision (owner delegated it, 22 Dec 2026):** build the **queue + content item + the small rule table** now — what phases 1–3 need. Do **not** build a general provider/plugin interface (a registry, an external API) until phase 4, when the first genuinely new source (the context prompt) appears and its needs are concrete. The three built-in sources (banner hook, download tracker, Hello) are the queue's clients through the content-item object; no plugin layer for now.

### 5.2 The queue — [proposed]

The queue owns the set of Insula items that may be on the Island and the order they present in. It keeps today's rules (newest is the alert, older ones are compact activities / stack cards, limit 4, a running download is spared eviction) but expresses them as queue policy instead of scattered branches. One item is "on the Island" at a time in the alert lane; the rest wait.

The queue is **off unless a feature that uses it is on**, and **off in Apple Mode** (section 7). At defaults it registers nothing and changes nothing.

### 5.3 Interleaving with Apple's elements — [proposed]

Two operations, both already proven in round 2, exposed as queue primitives:

- **`dropForGood(element)`** → `invalidate` on the element's assertion. Used where the owner's rule says "does not come back" (Rule 1). Strongest; it ends Apple's registration.
- **`suppressWhile(element, condition)`** → `filter`. Used where an Apple element should stay out of the way only while an Insula item is up, and Apple may legitimately bring it back later.

The queue never registers, restyles or re-parents an Apple element. It only (a) adds its own items beside them and (b) drops a specific Apple element when a rule fires.

**Matching** an Apple element uses identifier + client (never class name), the same way the research code does (`OITIContentAutoMatches`). The charging element is `SBChargingSystemApertureElementProvider` (client `com.apple.springboard`); the AirPods element carries the generic identifier `systemApertureElementIdentifierUnknown` and is identified by client `com.apple.BluetoothUIService` — both verified in the round-1/2 logs.

### 5.4 The rule engine ("if X then Y") — [proposed]

A small, code-driven table — **not** a scripting language. Each rule is:

- a **trigger**: an Apple element registers (matched by identifier/client), or an Insula item is about to present, or a context event (phase 4),
- a **condition** (optional): e.g. "only while Island notifications are on", "only if the user has chosen a music app",
- an **action**: drop an Apple element (`dropForGood` / `suppressWhile`), or present an Insula item.

The two accepted rules are the first two entries (section 6). Rules are evaluated on the registration/presentation events the queue already sees; there is no polling.

> **Risk:** a general rule engine is how this could balloon. Keep phase 3 to the two accepted rules plus the queue's own priority/interruption policy. Context rules (phase 4) only enter once the queue is solid and a rule's needs are concrete.

## 6. The two accepted rules, concretely

### Rule 1 — charging — [proposed, mechanism verified]

- **Trigger:** an Insula notification is about to present **and** the charging element (`SBChargingSystemApertureElementProvider`) is showing or registered.
- **Action:** `dropForGood(charging)` — verified in round 2: the indicator does not return after the notice, and Apple does not re-register while the charger stays connected.
- **Condition:** only while the user uses Island notifications (Apple Mode / notifications off → no drop; stock behaviour).
- **Replug semantics (owner decision, 22 Dec 2026):** on a later replug (a new charging registration) the indicator is cancelled again **only if an Insula notification/notice is up**; otherwise Apple's charging indicator shows normally. The cancellation is not sticky across the charge session — it is tied to an Insula notice being up.
- **Mechanism (owner decision, 22 Dec 2026): `dropForGood` (invalidate).** Round 2 proved it returns cleanly, does not re-register while the trigger persists, and matches the "cancelled for good" wording. Ending Apple's registration is accepted as low-risk given that clean result; the promotion guard (section 8) stays the backstop.

### Rule 2 — AirPods — [proposed, mechanism verified]

- **Trigger:** the AirPods element (client `com.apple.BluetoothUIService`) registers, **and** Insula has its own prompt for the connection (phase 4's "open music app?" prompt; in phase 3 there is no prompt yet, so the rule is inert or only suppresses).
- **Action:** drop Apple's AirPods indicator (`dropForGood`, per round 2) and let Insula's prompt have the Island.
- **Scope (owner decision, 22 Dec 2026):** do **not** suppress Apple's AirPods indicator when no music-app prompt is configured — that would silently eat a system alert. Phase 3 ships the plumbing and Rule 1; Rule 2's user-visible half (suppress + prompt) goes live only with phase 4's prompt, and only when the user has opted in.

## 7. Apple Mode and safe mode — [proposed]

- **Apple Mode:** the queue registers nothing and applies no drop rules. Apple's Island behaves exactly stock. This follows the existing pattern (Apple Mode forces the customisation flags off in `preferencesChanged`); the queue's enable flag is forced off in the same block.
- **Safe mode:** no hooks are installed at all (the loop guard), so the queue is inert. The queue's own drop operations must also be skipped when `sSafeModeActive` or when element creation is off (`sPoCDisabledAfterFailure`).
- **Defaults:** every queue-related setting defaults off; a fresh install shows the stock Island.

## 8. Failure handling — [proposed, builds on verified machinery]

The queue must not become a new crash-loop source. It reuses what exists and adds two rules:

1. **Registration crashes** keep using the promotion guard (catch while ours are live, rethrow otherwise, 5-strike switch-off, `OITIElementsOff` banner) and the recovery breadcrumb. A queue item that fails to register is removed and the queue continues — it must not take the stack down with it.
2. **Drop operations are defensive** (the research code is the model): match by encoding before hooking; hold Apple's assertion/element **weakly** except for the brief window needed to act; skip a drop if the target is already gone or too old (round 2 used a 25 s staleness guard); wrap every call in `@try`; log and continue on failure. A failed drop is logged, never fatal.
3. **The promotion-order hook** (needed for `filter`) runs on every order change. It must call `%orig` first, never throw (the research hook wraps its body in `@try` and returns the original result untouched), and early-return when no drop is active. This is a correctness/safety requirement, not a performance one — the hook is event-driven and its cost is bear-zero (section 9).
4. **The respring-loop guard is untouched.** If the queue ever contributes to a crash loop, safe mode turns it off wholesale — that is the intended backstop.

## 9. Performance and battery — owner decision: bear-zero, no budget

The owner judged (22 Dec 2026) that this build's cost is **bear-zero** and waived the on-device measurement budget that `PLANS.md` item 2 listed for the design. The design bears that out: the queue is **event-driven bookkeeping** — no polling, no timers, no per-frame or display-link work. The only always-on hook (promotion order) fires on discrete element register/remove/promote events and early-returns when no drop is active; the drop operations and rule evaluation are one-shot. Memory is a handful of item objects and **weak** references to Apple's assertions (never retained past the brief window needed to act). No continuous work means no battery impact.

`PLANS.md` item 2 still lists "performance budgets from on-device measurements" as a design requirement; the owner's waiver supersedes it for this build. If a later phase adds anything continuous (a timer, a per-tick check, a renderer), measurement comes back for that — not for the queue and rules described here.

## 10. Phasing (from `PLANS.md` item 2), with acceptance and a way back

Each phase is shippable on its own; one feature moves at a time; every phase needs a device check, the safe-mode path re-tested, no regression in existing features, and a way back.

1. **Provider mechanism + move Download Progress.** Introduce the content item / queue; move the Detailed download onto it. **No change in look or behaviour.** Acceptance: the download bar, its pause/complete/cancel states, the system-dismissed back-off and the "spared from eviction" behaviour all match today's, on the device. Way back: the download stays on the old path if the queue misbehaves (the two paths can coexist during the move).
2. **Move notifications and the Hello.** Again unchanged. Acceptance: the stack, cards, taps, swipes, timeouts, the Hello video and its yield-to-charging all match today's. Way back: per feature.
3. **The queue + the two rules.** Insula's events slotted beside Apple's by rule; priority/interruption policy for Insula's own content. **First user-visible change** (Rule 1 becomes live). Acceptance: Rule 1 behaves per the owner's decision (incl. the replug answer); safe-mode and Apple Mode paths intact; no regression. Way back: the rules sit behind a setting that is off by default.
4. **Context awareness on top of the queue.** The AirPods rule first (the prompt, the chosen music app, the app list). The order is Claude's dependency proposal — the AirPods rule needs the queue to drop Apple's indicator; the owner decides. Acceptance: per `PLANS.md` (the prompt, the app picker, the no-music-app case all answered).

## 11. Decisions and open questions

**Decided (owner, 22 Dec 2026) — recorded in sections 5.1, 6 and 9:**
- Rule 1 replug: cancelled again **only if an Insula notification/notice is up**; not sticky across the charge session.
- Rule 1 mechanism: **invalidate** (`dropForGood`).
- Rule 2: do **not** suppress Apple's AirPods indicator when no prompt is configured.
- Abstraction: build the **queue + content item + rule table** now; **defer** a general provider/plugin interface to phase 4 (owner delegated this call).
- Performance budget: **waived** — the cost is bear-zero (section 9).

**Research still needed:**
- What starts an Apple element's removal on its own (round 1b never caught it).
- Hardware-Island-phone behaviour (needs a tester — the call for testers is outstanding).
- Whether `filter`/`invalidate` are safe for non-alert elements (timer, Now Playing, activities).
- How Settings can list installed apps; how a tap on the Island opens a chosen app; what the prompt does when no music app is chosen (`PLANS.md` item 2).

## 12. What this design deliberately does not do

- It does not replace, restyle or re-parent any Apple element.
- It does not build a general scripting/rule language.
- It does not force one view model on the download, the Hello and notifications.
- It does not change the stock look at defaults, and nothing here is on unless a setting turns it on.
- It does not assign a release number or date.

## 13. Phase 1 implementation plan (drafted 22 Dec 2026; **implemented, CI-built and device-verified 22 Dec 2026** — build `OITI-exp-2026-12-22-b`, commit `16808bf`; sections 1–12 are approved and unchanged)

**Scope.** Phase 1 = introduce the content-item / queue mechanism and move the **Detailed** download element onto it. No change in look or behaviour. Out of scope: the **Minimal** download pill (it is OITI's own window, not an Apple Island element — the queue is for Island elements); notifications and the Hello (phase 2); the `filter`/`invalidate` drop rules (phase 3).

**Why the phase 1 queue is a thin facade.** Section 5.2 has the queue eventually *absorb* the presentation path; that cannot happen in phase 1, because the presenter still serves notifications and the Hello. So in phase 1 the queue is a facade over the proven primitives: `enqueue` builds the same `info` and calls `OITIPresentNoticeElement(info, @"download-progress")`; `dequeue` calls `OITIRemoveNoticeItem(item, reason)`. Behaviour is preserved **by construction** — the same code runs. Phase 2 (notifications + Hello move over) is when the primitives get absorbed into the queue. This is the design's "move Download Progress first, validate the mechanism on one feature".

**Interface (minimal phase 1 slice — illustrative, not final).**

```objc
// OITIContentItem — a typed wrapper over the presenter's item dictionary. The dictionary stays the
// single source of truth (the presenter owns it); this is accessors, not a second storage.
@interface OITIContentItem : NSObject
@property (nonatomic, readonly) OITIContentKind kind;                       // .download in phase 1
@property (nonatomic, readonly) NSDictionary *item;                         // the underlying item dictionary
@property (nonatomic, readonly) UIView *primaryView, *secondaryView, *trailingView;
@property (nonatomic, readonly) UIView *downloadBar, *downloadDetail;       // the Detailed-look slots
@end

// OITIContentQueue — the facade in phase 1.
@interface OITIContentQueue : NSObject
+ (instancetype)sharedQueue;
- (OITIContentItem *)enqueueDownloadWithInfo:(NSDictionary *)info;   // → OITIPresentNoticeElement(info, @"download-progress"); nil on failure
- (void)dequeue:(OITIContentItem *)item reason:(NSString *)reason;   // → OITIRemoveNoticeItem(item, reason)
@property (nonatomic, readonly) OITIContentItem *downloadItem;       // the current Detailed download item, or nil (reads the presenter's sDownloadItem)
@end
```

**Per-file changes.**

1. **New `OITI/IslandContent/OITIContentItem.h/.xm`** — the typed wrapper (accessors for the item-dictionary keys the tracker already reads: `downloadBar`, `downloadDetail`, `trailingView`, `primaryView`).
2. **New `OITI/IslandContent/OITIContentQueue.h/.xm`** — the facade (`enqueueDownloadWithInfo:`, `dequeue:reason:`, `downloadItem`). `downloadItem` reads the presenter's `sDownloadItem`, already `extern` in `OITIIslandNotifications.h`.
3. **Edit `OITI/DownloadProgress/OITIDownloadTracker.xm`** — the calls that cross into the presentation layer go through the queue:
   - present, in `OITIDownloadsRefresh` (the Detailed branch): `OITIPresentNoticeElement(info, @"download-progress")` → `[[OITIContentQueue sharedQueue] enqueueDownloadWithInfo:info]`;
   - every `OITIRemoveNoticeItem(sDownloadItem, …)` (in `OITIDownloadsRefresh`, `OITIDownloadEnd`): → `[[OITIContentQueue sharedQueue] dequeue:… reason:…]`;
   - the view reads in `OITIDownloadUpdateViews` (`item[@"downloadBar"]` &c.) → the content-item's typed accessors.
   - **Untouched:** all tracker state (`sDownloads`, `sDownloadCollapsed`, `sDownloadNextPresentAttempt`, `sDownloadDropCount`, `sDownloadCompleteGeneration`), the speed smoothing / ETA / fraction-mode logic, the back-off, the completion haptic, the test download, the Minimal pill, and the sources. That is download logic, not queue logic, and phase 1 does not move it.
4. **Edit `OITI/Makefile`** — add the two new files to `OITI_FILES` (a file left out compiles nothing and fails only at link).
5. **`OITINoticePresenter.xm`: no change in phase 1.** The queue calls its existing functions, and `OITIDownloadItemRemoved` stays the removal callback (the presenter already calls it from `OITIRemoveNoticeItem`).

**Fallback / way back.** The old path stays intact — the queue calls it. If the queue misbehaves the tracker calls `OITIPresentNoticeElement` / `OITIRemoveNoticeItem` directly again (revert change 3); the two paths coexist, which is the way back section 10 promises. Full revert = `git checkout` the tracker and remove the new files.

**Behaviour to verify on the device (phase 1 acceptance is "no change", so each of these is a regression risk the port could introduce):**

- the Detailed bar shows percent, bytes, speed and ETA, and the Paused / Installing… / Downloading states;
- completion: the green check badge in the trailing slot, the 3.0 s hold, then removal — and the generation guard still stops a stale removal when a new download starts or one is cancelled;
- cancel: the red "Download cancelled", the 1.6 s hold, removal;
- the system-dismissed back-off: element left the screen while it should still show → re-present at 1.5 / 4.5 / 13.5 / 30 s, collapse after 5 drops;
- the eviction-spared rule: a running Detailed download is not evicted by a new notification;
- the idle limits (`DownloadIdleAfterMB` / `Percent` / `Seconds`): the Island returns to idle, the download carries on, collapsed until the next download;
- the stack-card sync (`OITIDownloadUpdate`) shows the same state on the download's card;
- several downloads: only the ended one is removed, the snapshot averages, fraction mode takes the mean;
- feature switched off → removal; the Minimal style still uses the pill, unchanged; the completion haptic still fires.

**Device check (the acceptance).** Settings > Insula > Download Progress, style Detailed: run the built-in test download (and a real App Store download if possible); walk running → paused → installing → complete, then a separate cancelled one; confirm every bullet above; then switch to Minimal (pill unchanged) and toggle Apple Mode. Record the result in `OVERVIEW.md`. The phase does not ship until this passes on the phone.

**Size and why it is staged.** The rewire itself is small — three call sites plus two small new files. The risk is not the volume of code but the behavioural equivalence above, none of which can be checked without the phone. That is why phase 1 is written up here for review and a device test rather than rewired unattended overnight.

## 14. Phase 2 implementation plan (drafted 22 Dec 2026; notifications + Hello onto the queue, no behaviour change — **implemented, CI-built and device-verified 23 Dec 2026**: build tag `OITI-exp-2026-12-22-c`, commit `570b7d5`, CI run green; an independent review found no regressions; the owner tested notifications and the Hello on his iPhone 8 Plus and the device log corroborates both running cleanly through the queue — notification register → promote → dismiss via `invalidateWithReason:` → stack removed; Hello video created → presented → played → end-of-frame hold — with zero exceptions, guard-caught errors or dismiss failures, no crash loop, no safe mode and no crash report. The download-sparing rule and the Apple Mode check rest on the owner's confirmation, not the log; both are code paths phase 2 did not touch)

**Scope.** Phase 2 = route the **notification** and the **Hello** presentation through the content queue, the same way phase 1 routed the Detailed download. No change in look or behaviour. Out of scope: the queue *absorbing* the presenter's body (section 5.2's longer-term shape — that is a later refactor, not this phase); the `filter`/`invalidate` drop rules (phase 3); the stack cards (`OITINoticeStackCards.xm`, which section 3.5 says phases 1–2 leave untouched); the removal paths (they stay on `OITIRemoveNoticeItem`, driven by the presenter's own stack machinery and the notification-only card renderer).

**Why phase 2 is a facade extension, not an absorption.** Section 13 noted phase 2 is "when the primitives get absorbed into the queue". Reading the code, the honest minimal step that satisfies "no change in behaviour" is to extend the *same thin facade* phase 1 built: the queue gains `enqueueNotificationWithInfo:` and `enqueueHelloWithInfo:`, each forwarding to the proven `OITIPresentNoticeElement(info, reason)`, and the two present call sites route through the queue. Absorbing the 290-line `OITIPresentNoticeElement` body into the queue is a much larger rewrite whose only benefit is structural; it buys nothing the rule phase (3) needs and contradicts the design's own "resist the grand unified renderer" pushback (section 5.1). So phase 2 makes the queue the **single presentation entry point** for all three features (download, notification, Hello) while the presenter stays the implementation — behaviour preserved **by construction**, the same argument as phase 1. Absorption can follow later if a concrete need appears.

**Interface (the phase 2 slice).**

```objc
// OITIContentQueue.h — additions over phase 1.
// Presents a notification element for `info` through the queue. Returns YES when the element went up
// (the caller fades the stock banner only then), matching OITIPresentNoticeElement(info, @"notification").
- (BOOL)enqueueNotificationWithInfo:(NSDictionary<NSString *, NSString *> *)info;

// Presents the Hello animation element for `info` through the queue. Returns YES when it went up (the
// caller persists the cooldown only then), matching OITIPresentNoticeElement(info, @"startup-hello").
- (BOOL)enqueueHelloWithInfo:(NSDictionary<NSString *, NSString *> *)info;
```

The methods are thin: `return OITIPresentNoticeElement(info, @"notification");` and `… @"startup-hello");`. The `reason` strings are unchanged, so every special-case branch inside the presenter (the Hello's video card and timeout, the notification's stack/tap/swipe, the download-sparing eviction rule) runs exactly as before.

**Changes.**

1. **`OITI/IslandContent/OITIContentQueue.h` / `.xm`:** add the two methods above (header doc + implementation). The `.xm` already imports `Shared/OITIShared.h` (which declares `OITIPresentNoticeElement`), so no new import. The file stays `.xm` (the linkage lesson, `LEARNINGS.md`).
2. **`OITI/IslandNotifications/OITINoticePresenter.xm` (`OITIHandleBannerRequest`, the `dispatch_async` block):** replace `BOOL shown = OITIPresentNoticeElement(info, @"notification");` with `BOOL shown = [[OITIContentQueue sharedQueue] enqueueNotificationWithInfo:info];`. Add `#import "IslandContent/OITIContentQueue.h"`. The `sPendingNoticeRequest` set/clear around the call is untouched (the queue does not manage it — the caller keeps ownership, as in phase 1).
3. **`OITI/Startup/OITIStartupHello.xm` (the readiness block):** replace `BOOL shown = OITIPresentNoticeElement(info, @"startup-hello");` with `BOOL shown = [[OITIContentQueue sharedQueue] enqueueHelloWithInfo:info];`. Add the import. The cooldown persistence (`if (shown) …`) is untouched.
4. **`OITI/Tweak.xm`:** bump `kOITIBuildTag` (Insula code changed).
5. **Docs:** `OVERVIEW.md` / `PLANS.md` phase-2 status; this section's status line once device-verified.

**Untouched (the regression surface is only the two call sites):** the whole of `OITIPresentNoticeElement` and `OITIRemoveNoticeItem`; the stack, timeouts, tap/swipe/Hello-tap actions; the stack cards; `OITICancelStartupHello` (yield-to-charging); the download tracker (already on the queue); the promotion guard, recovery breadcrumb and loop guard.

**Fallback / way back.** Per feature: if a notification misbehaves, change `OITIHandleBannerRequest` back to calling `OITIPresentNoticeElement` directly (one line); same for the Hello. The queue methods can stay (unused) or be removed. Full revert = `git checkout` the two call-site files and the queue header/impl.

**Behaviour to verify on the device (phase 2 acceptance is "no change"):**

- a real notification (Messages / any app): the Island notice goes up with icon, title, message; the stock banner fades only when the element went up; the notice times out after the set duration; tap dismisses (with Dismiss When Tapped on) or stays to timeout (off); swipe up dismisses;
- a stack: several notices in quick succession → newest is the alert, older ones become cards under the Island, limit 4, the oldest evicted at capacity; a demoted notice's timer restarts (Expanded/Wide) and does not (Compact);
- a running Detailed download is **not** evicted by a new notification (the sparing rule);
- the Hello: on first launch (no cooldown, no Island activity, no existing item) the video card plays, holds the last frame, then leaves; a tap opens Insula's Settings page and removes it; a notification arriving during the observation window yields the Hello (`OITICancelStartupHello`); the five-minute cooldown suppresses a repeat;
- Apple Mode: notifications and the Hello stay off (the feature flags are forced off in `preferencesChanged`, so the queue presents nothing);
- safe mode / loop guard: unchanged (phase 2 adds no launch-path code).

**Device check (the acceptance).** With notifications on: send a few real notices (single, then a burst for the stack), exercise tap/swipe with Dismiss When Tapped on and off, start a download during a notice to confirm the sparing rule; restart to see the Hello (and confirm a notice during its window yields it). Confirm Apple Mode silences both. Record the result in `OVERVIEW.md`. The phase does not ship until this passes on the phone.

**Size and risk.** Two one-line call-site changes plus two thin queue methods. The risk is not the volume but the same behavioural-equivalence question as phase 1 — which is why this is written up for a device test, not shipped unattended. The offline check (`tools/offline_check.sh`) can catch a compile/link-closure error but **not** a linkage mismatch (the phase 1 lesson) — and phase 2 adds no new cross-file call that the `.xm` queue does not already make, so that class of error does not apply here.

## 15. Phase 3 implementation plan (drafted 23 Dec 2026; the queue rules — the first user-visible change — **approved by the owner 23 Dec 2026 (decisions at the end), implemented, CI-built, installed and DEVICE-VERIFIED by the owner 23 Dec 2026** — build `OITI-exp-2026-12-23-a` (commit `468ee0f`) + the Tellus Extras toggle (commit `f227af3`). The owner confirmed on his iPhone 8 Plus: Rule 1 (a notification cancels the charging indicator and it stays cancelled), the replug behaviour (replug with no notice → the indicator returns; replug + notice → cancelled again), setting-off = stock, and Apple Mode = no drops; the Tellus toggle appears in Extras and reads the same pref as Settings. The device log corroborates: `dropForGood(charging)` fired three times with `invalidateWithReason:` returning cleanly each time, no exceptions, guard catches or dismiss failures, and SpringBoard stayed stable 6+ h (no crash, no safe mode). The first CI run failed on `-Werror,-Wunused-function` for the phase-4 AirPods matcher and was fixed with `__unused`, see `LEARNINGS.md`)

**Scope.** Phase 3 = the rule mechanism, with **Rule 1 (charging) live** behind a new off-by-default setting, and **Rule 2 (AirPods) present but inert** (its user-visible half needs phase 4's prompt; per the owner's 22 Dec decision, Apple's AirPods indicator is NOT suppressed when no prompt is configured). This is the first phase where something behaves differently — but only for a user who turns the new setting on; at defaults (setting off) nothing changes and no new hook is installed. Out of scope: the `filter` / `suppressWhile` primitive and the promotion-order hook (no phase 3 rule uses `filter`; see "Why phase 3 ships one primitive, not two"); the vague "priority and interruption rules for Insula's own content" from section 10 (the presenter already orders Insula items and changing that would be a second, unapproved user-visible change — deferred); phase 4's context prompt.

**Why this shape.** The two mechanisms are proven (round 2, `LEARNINGS.md`): `invalidate` ends an Apple registration cleanly and Apple does not re-register while the trigger persists; `filter` takes an element out of the promotion order for its registration's life. The owner decided (22 Dec, section 11): Rule 1 uses **invalidate** (`dropForGood`), and on a later replug the indicator is cancelled again **only if an Insula notice is up** (not sticky across the charge session). Rule 2 stays inert until phase 4. Matching is by **identifier + client, never class name** (section 5.3; the research's `OITIContentAutoMatches` does exactly this — charging is the element whose `elementIdentifier` is `SBChargingSystemApertureElementProvider`, the AirPods element is the one whose `clientIdentifier` is `com.apple.BluetoothUIService`). The research code that proved all this (`OITI/Diagnostics/OITIContentResearch.xm`) is **level 2, research-only** and stays that way; phase 3 writes a **new production file** that reuses the proven patterns, it does not enable the research code.

**Why phase 3 ships one primitive, not two.** Section 5.2 gives the queue two drop primitives: `dropForGood` (invalidate) and `suppressWhile` (filter). Rule 1 uses invalidate. Rule 2, when it goes live in phase 4, also uses invalidate (section 6). **No accepted rule uses `filter`**, so phase 3 does not build `suppressWhile` and does **not** install the promotion-order hook (`elementsOrderedByPromotionFromTemporallyOrderedElements:…`) — that hook runs on every order change and is the riskier of the two. Deferring it keeps phase 3's always-on surface to the single registration hook below. `suppressWhile` + the order hook land when a rule first needs them. *(Open question 1 below.)*

**The registration tracker — the one new hook.** To invalidate an Apple element we need its **assertion** (what `registerElement:` returns); the only reliable way to hold it is to record it at registration. So phase 3 installs one defensive hook on `-[SAUISystemApertureManager registerElement:]` (the same method and encoding `@24@0:8@16` the research hook already verified, `OITIContentResearch.xm:261-278`). It: calls `%orig` first and returns its result untouched; wraps the tracking in `@try`; records Apple's (non-OITI) registrations **weakly** (element identifier, client, assertion, time — the research's `sContentLive` pattern, `OITIContentResearch.xm:228-259`); and does **no** per-registration logging (the research logged every registration at level 2; production stays quiet and logs only when a rule actually fires). It is installed **only when the rules setting is on at launch** (and never in safe mode), so a default install has no new hook at all. *(Open question 2: install-at-launch-means-enabling-the-setting-needs-a-respring; the alternative is install-always-but-no-op-when-off, which avoids the respring but keeps a hook present at defaults. Recommendation: install-at-launch, matching how the research and diagnostic hooks are gated.)*

**The rule table.** A small code-driven table (section 5.4), not a scripting language. Phase 3 ships it with two entries:

- **Rule 1 — charging (live).** Trigger: an Insula notification is about to present. Condition: the rules setting is on (notifications are on by construction — a notice is presenting). Action: `dropForGood` the registered element whose identifier is `SBChargingSystemApertureElementProvider`. Because the trigger re-evaluates on every notification, the replug behaviour falls out correctly: a later charging registration is cancelled again **only** when another Insula notice comes up; with no notice up, Apple's indicator shows normally (the owner's 22 Dec decision).
- **Rule 2 — AirPods (inert).** Trigger: the AirPods element (client `com.apple.BluetoothUIService`) registers **and** Insula has a connection prompt configured. No prompt exists until phase 4, so the condition is never satisfiable now; the entry is shipped documented-and-inert (or as a comment) and its trigger is wired in phase 4 with the prompt. *(Open question 3: ship the inert entry now to prove the table generalises, or defer Rule 2 entirely to phase 4. Recommendation: ship the inert entry — it is a few lines and shows the table is not a one-rule hack.)*

**The trigger.** Rule 1 is evaluated in the queue's `enqueueNotificationWithInfo:` (phase 2's single notification entry point, which `OITIHandleBannerRequest` calls) — one guarded call into the rules file before the present. The dev-only PoC trigger (`OITIRunPoCElement`, which calls the presenter directly) is **not** wired to the rules; the owner tests Rule 1 with a real notification, which is the real path.

**`dropForGood` — the production invalidate.** A primitive in the rules file mirroring the research's validated path (`OITIContentResearch.xm:210-223`): hold the assertion **weakly**; skip if the target is already gone or **older than 25 s** (the round-2 staleness guard); call `invalidateWithReason:@"OITI" layoutModeChangeReason:0` on the next turn of the main queue inside `@try`; log and continue on failure — a failed drop is never fatal. This is the exact call round 2 proved returns cleanly.

**The setting.** A new preference, key `islandQueuingEnabled` (the `island…Enabled` pattern, matching `islandNotificationsEnabled`), **default NO**. Owner's words for the UI (23 Dec 2026): title **"Insula Queuing System"**, description **"An opinionated queuing system for Apple's Dynamic Island events and Insula's Dynamic Island events."** It gets its own Settings group (the system grows through phase 4, so it is not buried under one feature); exact pane/plist placement is settled at implementation. Read into a global in `preferencesChanged` (`OITIPreferences.xm`); **forced off in the Apple Mode block** (alongside the other feature flags, `OITIPreferences.xm:153-171`), so Apple Mode = stock Island, no drops. Off by default satisfies the owner's standing rule and section 10's way-back ("the rules sit behind a setting that is off by default").

**Changes.**

1. **New `OITI/IslandContent/OITIContentRules.xm` (+ `.h`):** the registration tracker hook, the rule table, `dropForGood`, and the trigger evaluation. `.xm` (Objective-C++) — it references Apple runtime selectors and is called from the `.xm` queue (the phase 1 linkage lesson). Installed from the `%ctor` hook block (`Tweak.xm` ~line 343-351) gated on the setting + not safe mode; the setting global is already read by `preferencesChanged` (line 299) before hooks install.
2. **`OITI/IslandContent/OITIContentQueue.xm`:** `enqueueNotificationWithInfo:` gains one guarded call to the rule evaluation (no-op when the setting is off). The queue stays the thin facade; the rules live in their own file.
3. **`OITI/Shared/OITIPreferences.xm`:** read the new key into a global; force it off in the Apple Mode block.
4. **`OITI/Tweak.xm`:** call the rules installer in the `%ctor` hook block (gated); bump `kOITIBuildTag`.
5. **Settings bundle:** the new "Insula Queuing System" group with its toggle (key `islandQueuingEnabled`, default off) + its list controller if one is needed.
6. **Docs:** `DIAGNOSTICS.md` (the new log tag, below), `OVERVIEW.md` / `PLANS.md` status, this section's status line.

**Logging.** A new tag, suggested `RULES`, at **level 1** (visible in Detailed, the level the owner runs): one line when Rule 1 fires ("dropped the charging element for an Island notification"), one when a drop is skipped (target gone / too old), one when the tracker hook installs or is declined. Quiet otherwise — unlike the research's per-registration `CONTENT` lines.

**Untouched (the regression surface).** The whole of `OITIPresentNoticeElement` / `OITIRemoveNoticeItem`; the stack, cards, timeouts, tap/swipe; the Hello; the download tracker; the promotion guard, element-recovery breadcrumb and respring-loop guard (the tracker hook calls `%orig` first and never throws, so it cannot disturb the guard); the research code (stays level 2, research-only). At the default (setting off) the only executable change is one no-op branch in `enqueueNotificationWithInfo:`.

**Failure handling.** Safe mode → no hooks installed at all, rules inert (the existing loop-guard backstop). Apple Mode → the setting is forced off, no drops. A registration the tracker cannot record is simply not dropped (the rule's staleness guard also means a stale/unknown target is skipped, never acted on). A `dropForGood` that throws is logged and ignored. If the tracker hook ever misbehaved, safe mode turns the whole tweak off — the intended backstop (section 8).

**Fallback / way back.** The setting off = stock behaviour (no drops, and with install-at-launch no hook). Per rule: Rule 1 can be disabled by the setting; the rules file can be removed and the one guarded call in the queue reverted. Full revert = `git checkout` the five touched files and delete the rules file.

**Behaviour to verify on the device (phase 3 acceptance is "Rule 1 per the owner's decision, everything else unchanged"):**

- **Rule 1 fires:** with the setting ON and notifications on, plug the charger in (Apple's charging indicator appears), then send a real notification → the charging indicator is cancelled and **does not come back** while the charger stays connected (round-2 behaviour, now automatic).
- **Replug:** unplug and replug with **no** notification in between → Apple's charging indicator shows normally (not cancelled). Replug, **then** send a notification → cancelled again. (The owner's 22 Dec replug decision.)
- **Setting off = stock:** with the setting OFF, plug in and send a notification → the charging indicator behaves exactly as today (shows, and returns after the notice per Apple's own promotion); no `RULES` lines.
- **Apple Mode:** with the setting ON and Apple Mode switched on → no drops (stock charging), confirming the force-off.
- **No regression:** notifications, the stack, tap/swipe, the Hello and the download all behave as in phase 2; the promotion guard still catches and the loop guard still clears.
- **Safe mode / crash safety:** confirm a normal launch still reaches `READY hooks installed` and `stable for 45 s`; if SpringBoard crash-loops during testing that is a result — report it.

**Device check (the acceptance).** Settings: turn the new rule setting on (and respring if install-at-launch). Plug in the charger, send a real notification, confirm the charging indicator is cancelled and stays cancelled; unplug/replug with no notice and confirm it returns; replug + notice and confirm it is cancelled again. Then turn the setting off and confirm stock charging behaviour, and toggle Apple Mode to confirm no drops. Record the result in `OVERVIEW.md`. The phase does not ship until this passes on the phone.

**Size and risk.** One new file (tracker + table + `dropForGood`), one guarded call in the queue, one setting, one `%ctor` installer, one toggle. The risk is concentrated in the **registration tracker hook** (it wraps Apple's `registerElement:` for every registration) — mitigated by calling `%orig` first, `@try`, weak recording, no per-registration logging, install-only-when-on, and the 25 s staleness guard. It is the first phase that touches Apple's element lifecycle in production, so it is written up for review and a device test, not shipped unattended. `tools/offline_check.sh` checks compile + link closure + the ctor-path guard (the new `%ctor` installer must keep the loop-guard-first order and add no UIKit singleton on the launch path); only the CI Theos link and the phone can confirm runtime behaviour.

**Decisions (owner, 23 Dec 2026 — he read the plan and answered; the phase is approved to build):**

1. **Ship one primitive now — YES.** Phase 3 builds `dropForGood` (invalidate) only; `suppressWhile` (filter) + the promotion-order hook are deferred until a rule needs them.
2. **Hook install timing — install-at-launch.** The registration hook is installed only when `islandQueuingEnabled` is on at launch (and never in safe mode), so a default install has no new hook; enabling the setting needs a respring. (The owner agreed with the recommendation.)
3. **Rule 2 now — ship the inert entry.** The Rule 2 (AirPods) table entry ships now, documented and inert (its condition needs phase 4's prompt, so it never fires yet); its trigger is wired in phase 4. (The owner agreed with the recommendation.)
4. **The setting — "Insula Queuing System".** Key `islandQueuingEnabled`, default off. Title **"Insula Queuing System"**, description **"An opinionated queuing system for Apple's Dynamic Island events and Insula's Dynamic Island events."** (the owner's words). Its own Settings group; exact plist/pane placement settled at implementation.
5. **Deferred "priority/interruption" work — stands as drafted.** The owner read the plan and raised no objection, so the deferral holds: phase 3 does not rework Insula's internal item ordering (the presenter already does it; reworking that is a separate user-visible change for a later phase if the owner wants it).

## 16. Phase 4 implementation plan (context awareness — the AirPods rule + prompt — drafted and **approved 23 Dec 2026**; the owner said "move on with Phase 4" after the five proposals below were put to him, so the proposed defaults are adopted — he can refine any of them, especially the prompt wording (#4), as we go. **Complete: implemented 23 Dec 2026, CI-built, and device-verified on the owner's phone 24 Dec 2026.** One change from the plan below: the picker is **Tellus-only** — the owner is retiring the Insula Settings page in favour of Tellus as the single settings UI, so the Settings picker that was briefly added (it crashed Settings on open: `loadView` read `self.view`, re-entering `loadView`) was ripped out again and the picker rebuilt in Tellus next to the AirPods rule and prompt. The Tellus picker then crashed a second time (UIKit off the main thread — `LEARNINGS.md`); fixed in `8152eee`, and icons plus the `com.apple.` system-app filter (the owner's ask) followed in `bf9bec1`. The picker is device-verified (owner, 23–24 Dec 2026): `LSApplicationWorkspace` resolves the TrollStore-sideloaded Muriel with her name, search works, she can be chosen, every installed app shows its icon and system apps (`com.apple.*`) are filtered out (the owner's ask). **The device check passed (owner, 24 Dec 2026, build `OITI-exp-2026-12-24-a`):** on real AirPods Rule 2 fired — `NSBundle` resolved the sideload, Apple's connection indicator was dropped, the prompt showed and tapping it opened Muriel (owner-confirmed). The owner refined the prompt's look mid-check: the notice chrome's trailing slot duplicated the question, so the prompt now empties that slot and shows one bold, centred line (`cf44933`; the layout facts are in `LEARNINGS.md`). Not device-tested: the no-app-chosen and Apple Mode cases — inert by code path.)

**Scope.** Phase 4 is the second of the owner's two required 0.5.0 features (PLANS item 2 #2): **context awareness**, as "If X, then Y" rules. The first — and for now only — rule: **when AirPods connect, the Island asks whether to open the music app the user chose.** This ships:

- a **music-app picker** in Settings (and Tellus, for parity): a list of apps installed on the phone, the user chooses one (stored as a bundle id);
- a **prompt**: an Island element shown when AirPods connect and a music app is chosen; tapping it opens that app;
- **Rule 2 (AirPods) goes live**: AirPods connect + a music app is chosen → Apple's AirPods indicator is dropped (`dropForGood`) and Insula's prompt has the Island instead;
- the **minimal general rule mechanism** (§5.4: trigger + condition + action) the AirPods rule is the first instance of.

Out of scope: rules beyond AirPods (timer, hotspot, low battery — undecided, and per the owner's rule decided one pair at a time with him); a general provider/plugin interface (deferred by the owner's 22 Dec decision until a concrete new source appears); the larger "If X and Y, then Z" rule forms (discussed when needed).

**Grounding — what already exists (this de-risks the phase; two of the design's three "still needed" research items are answered).**

- *How a tap on the Island opens a chosen app* → **answered:** `OITIOpenApp(bundleID)` (`OITINoticeActions.xm`) already launches an app via `LSApplicationWorkspace`; it backs the notification tap and the double-tap-opens-Tellus gesture. The prompt's tap reuses it as-is.
- *Rule 2's trigger* → **answered:** the phase-3 registration tracker already records the AirPods element (client `com.apple.BluetoothUIService`; it carries the generic identifier, so it is matched by **client**, not identifier), and round 2 established the element **registration** is the dependable trigger (the Bluetooth notifications are not).
- *How Settings can list installed apps* → **partly answered:** `LSApplicationWorkspace` (already referenced in `OITINoticeActions.xm` and the install-dump diagnostics) exposes `allApplications()` / `allBundleIdentifiers()`. Turning that into a friendly picker (display names + icons) needs a little more private-API work (`LSApplicationProxy` or similar) — **the one genuine research item left**, to be nailed down during implementation.
- The third open item — *what the prompt does when no music app is chosen* — is a design decision (open question 2).

**Proposed design.**

- **The music-app picker.** A new setting, `IslandMusicAppBundleID` (default unset). A Settings UI (and the Tellus parity view) lists installed apps for the user to choose from; the chosen bundle id is stored. Built on `LSApplicationWorkspace` (name/icon resolution is the research bit above).
- **The prompt.** A new queued content kind (`OITIContentKindPrompt` already exists in `OITIContentItem.h`). When it fires it presents a notice-style Island element: the music app's icon + name and a short "Open [app]?" affordance; tapping it calls `OITIOpenApp(chosenBundleID)` and dismisses. It carries a notice-like timeout (it does not linger). It is presented through the content queue (the phase-2 seam), so it interleaves with notices/downloads by the queue's policy.
- **Rule 2 (AirPods) goes live.** Trigger: the AirPods element registers (via the phase-3 tracker). Condition: `IslandMusicAppBundleID` is set **and** that app is still installed. Action: `dropForGood` the AirPods element (invalidate — the round-2-proven mechanism) **and** present the prompt. This is the owner's rule: "Apple's is dropped and Insula's has the Island."
- **The no-music-app case (proposed; open question 2).** If no music app is chosen — or the chosen app is no longer installed — the rule is inert: no prompt, and Apple's AirPods indicator is **not** suppressed (stock behaviour). This follows the owner's 22 Dec decision ("do not suppress Apple's AirPods indicator when no prompt is configured") — a prompt that cannot be answered should not eat a system alert.
- **The rule mechanism.** A minimal extension of the phase-3 rule table: a new trigger type ("an Apple element registered") evaluated in the tracker's `registerElement:` hook (already defensive and %orig-first). The AirPods rule is its first entry. The mechanism stays a small code-driven table (§5.4), not a scripting language; more rules are added one pair at a time with the owner.

**Changes (sketched; refined once the owner answers the open questions).**

1. **`OITI/IslandContent/OITIContentRules.xm`:** wire Rule 2's trigger — evaluate on an AirPods-element registration; condition = a music app is chosen and installed; action = `dropForGood` + present the prompt.
2. **The prompt content:** a builder for the prompt element (icon + name + "Open [app]?"), presented through the queue (`OITIContentKindPrompt`) — likely a small new file (e.g. `OITI/IslandContent/OITIContentPrompt.xm`) plus a queue method.
3. **The music-app picker:** a Settings UI (a new plist section/pane + list controller) and the Tellus parity view; built on `LSApplicationWorkspace`.
4. **`OITIPreferences.xm` / `OITIShared.h` / `OITIState.xm`:** the `IslandMusicAppBundleID` global + read; forced off in the Apple Mode block (the prompt is a customisation).
5. **`OITI/Tweak.xm`:** bump `kOITIBuildTag`.
6. **Docs:** `DIAGNOSTICS.md` (any new lines), `OVERVIEW.md` / `PLANS.md` status, this section's status line.

**Untouched (the regression surface).** The phase 1–3 queue and rules (Rule 1 charging is unchanged); the presenter's notice/download/Hello paths; the stack cards; the promotion guard, recovery breadcrumb and loop guard; Apple's elements (the queue only drops per a rule, never restyles). The AirPods drop reuses the proven `dropForGood`.

**Failure handling.** Safe mode → no hooks, rules inert (the existing backstop). Apple Mode → the prompt is forced off → the stock AirPods indicator. **A prompt that cannot be presented must not eat the alert:** drop Apple's element only if the prompt can actually show (proposed; open question 5). A `dropForGood` that throws is logged, never fatal (the phase-3 pattern).

**Fallback / way back.** The feature is gated: with no music app chosen (the default) Rule 2 is inert and the AirPods indicator is stock. Per feature: the picker can be removed, the prompt not shown, Rule 2's trigger unwired. Full revert = `git checkout` the touched files and delete the prompt/rules additions.

**Behaviour to verify on the device (phase 4 acceptance, per PLANS — "the prompt, the app picker, the no-music-app case all answered").**

- **Picker:** Settings lists installed apps; the user picks a music app; it persists.
- **Prompt fires:** with a music app chosen, connect AirPods → Apple's connection indicator is dropped and Insula's prompt ("Open [app]?") has the Island; tapping it opens the chosen app.
- **No music app:** with none chosen, connect AirPods → Apple's indicator shows normally (stock), no prompt.
- **Chosen app gone:** pick an app, delete it, connect AirPods → (proposed) stock behaviour (the rule is inert when the app is missing).
- **Apple Mode:** on → the stock AirPods indicator, no prompt.
- **No regression:** Rule 1 (charging), notifications, downloads, the Hello and the stack behave as in phase 3; safe mode and the loop guard intact.

**Device check (the acceptance).** With a music app chosen: connect real AirPods, confirm the prompt appears and its tap opens the app; with none chosen, confirm stock; toggle Apple Mode. Record the result in `OVERVIEW.md`. The phase does not ship until this passes on the phone.

**Size and risk.** Bigger than phase 3: a new Settings picker (app enumeration via private API — the one genuine research item), a new prompt content kind, and Rule 2's trigger wiring. The drop mechanism and the trigger are proven (phase 3 / round 2); the risk is concentrated in the picker (private-API app listing with names/icons) and the prompt UX. `tools/offline_check.sh` covers compile + link closure + the ctor-path guard; only the CI Theos link and the phone confirm runtime behaviour.

**Decisions (owner, 23 Dec 2026 — he said "move on with Phase 4" after these were put to him, so the proposed defaults are adopted; he can refine any, especially #4):**

1. **Scope — AirPods first, on a minimal general rule table.** The AirPods rule is the first "If X, then Y" context rule; more rules come later, one pair at a time with the owner (his standing rule). No general provider/plugin interface yet (deferred by his 22 Dec decision).
2. **The no-music-app case — no prompt, no suppression.** With no music app chosen (or the chosen app no longer installed), the rule is inert and Apple's AirPods indicator is stock. This follows the owner's 22 Dec decision ("do not suppress Apple's AirPods indicator when no prompt is configured"); the design doc had left it explicitly open.
3. **The picker: a curated list of normal music apps + "Other app…" for anything else** (revised by the owner 23 Dec 2026, replacing "list every installed app"). The picker offers a short curated list — Apple Music, Spotify, YouTube Music (known bundle ids, so the common case needs **no** app enumeration) — plus an **"Other app…"** option that lists the apps installed on the phone (names + icons where resolvable) to choose any. "Other app…" is what covers sideloaded/TrollStore apps — the owner uses Muriel, a sideloaded music player (a Riff fork) — and anything not in the curated list. The curated bundle ids are a starting point the owner can extend. This also de-risks the build: the curated path and the core mechanism (Rule 2 + prompt) need no enumeration, so they are testable with Apple Music (preinstalled); only the "Other app…" path depends on the enumeration, and that is the piece verified on the device (that sideloaded apps like Muriel appear, with names/icons).
4. **The prompt — notice-style, "Open [app]?", notice-like timeout.** A notice-style Island element with the app's icon + name and an "Open [app]?" affordance; tapping it opens the app via `OITIOpenApp`; it carries a notice-like timeout (does not linger). **The exact wording and duration are the owner's to refine** — "Open [app]?" is the working default.
5. **A failed prompt never eats the alert.** Apple's AirPods indicator is dropped only if the prompt can actually be shown, so a failed presentation never silently removes a system alert.