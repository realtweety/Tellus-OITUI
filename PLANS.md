# OITUI Plans

> **Purpose:** This file describes work that has been accepted and is intended to happen. It is not a brainstorm, a release schedule, or a promise that every detail will ship unchanged.
>
> **Do not assign target version numbers or dates to plan items.** Work may be split, delayed, changed, or removed as implementation and testing reveal more. Keep unapproved possibilities in `IDEAS.md`.

## How to use this file

- Add something here only after the owner has explicitly decided that it is part of the plan.
- Keep the plan focused on outcomes, dependencies and acceptance criteria, not speculative implementation details.
- Do not attach a release number or deadline unless the owner explicitly asks for one.
- If scope changes, update this document. Do not preserve an outdated commitment just because it was written down earlier.
- When work is complete, remove it from here and record it in `OVERVIEW.md` (and the GitHub Release). Do not leave shipped work looking like future work.
- Claude may recommend changes, identify risks and propose alternatives, but must not silently promote an idea from `IDEAS.md` into this plan.

## Release discipline

These are process rules, not release assignments:

- A release is not ready merely because the code builds or a feature appears complete. The owner and Claude must agree that it is ready based on the actual test results.
- Claude gives an honest, unbiased readiness assessment. Do not rubber-stamp a release or hide unresolved failures to keep a planned version.
- Do not promise a feature for a particular version. Features can move, be split, or be removed as testing and implementation progress.
- Complete code and documentation cleanup as part of release-candidate preparation, after the feature work has been polished enough to review.
- Release notes live in the GitHub Release body (`WORKFLOW.md`).

## Current baseline

The latest published release is [OITUI 0.4.5](https://github.com/realtweety/Tellus-OITUI/releases/tag/v0.4.5):

| Package | Published version |
|---|---:|
| OITCore | `0.1.0` |
| Insula (formerly OITI) | `0.4.3` |
| Tellus | `0.1.4` |

Releases from 0.4.2 on are signed: Tellus verifies an Ed25519 signature of `SHA256SUMS` (`SHA256SUMS.sig`) before it installs anything, and never installs a version lower than the installed one. 0.4.4 changed Insula (private-browsing downloads shown like any other, the Double Tap zone follows the Island, the optional Completion Haptic) and Tellus (the Completion Haptic switch and corrected footers, now needing Insula 0.4.2); the OITCore file is byte-identical to the earlier releases. The Island position fix of 0.4.1 has not been confirmed by the person who reported the problem, and the owner's iPhone 8 Plus never had the bug.

Update All installs only packages that are newer, in this order: OITCore, Insula, Tellus.

### Current release limitations

- Releases up to 0.4.1 are not signed: Tellus does not install them (they can be installed by hand with Sileo, Zebra or dpkg). Releases from 0.4.2 on are signed.
- Insula is built and tested for rootless jailbreaks on iOS 16. The documented test device is an iPhone 8 Plus running iOS 16.7.16 with Dopamine. Other iOS versions and roothide are not supported.
- Notifications, Download Progress and Status Bar functionality remain experimental.
- Notched phones (the iPhone X first) are untested by the owner: their device table rows are inherited from the old code, not measured (`DEVICES.md`).
- Double Tap Opens Tellus only works while the Island's pill reaches into the status bar strip at the top of the screen; at the stock position of a phone without an Island (an iPhone 8 Plus) it does not, and the Island has to be moved up with Use Custom Position.

Treat these as real support boundaries. Do not describe untested combinations as supported.

## Accepted work

Three items. The first has priority over the others until its issues are resolved (`WORKFLOW.md`, "Release priorities"). The third is put aside by the owner for now.

### 1. Issues reported by testers

The owner asked for testers in a Discord server; every reported issue is worked until it is fixed, explained or closed with the reporter's answer. Reports so far (an iPhone X, iOS 16.7.16, Dopamine rootless):

- **On notched phones the Island and the status bar must work together** (reported: the status bar does not move for the Island, for example while charging or recording). Acceptance: understood from the reporter's answers and logs; either fixed or the supported Status Bar Layout choice documented with what it does on that phone.
- **Notifications on notched phones must line up under the Island** (reported). Acceptance: the device table row for that phone measured on the device (`DEVICES.md`) or the custom position values documented; the row is no longer only inherited.
- **The odd behaviour when a screen recording ends** (reported by a tester and seen by the owner on his iPhone 8 Plus). Acceptance: described, reproduced with a log, and fixed or explained.
- Anything else a tester reports enters this list.

### 2. Island content architecture

Outcome: Insula's Island content (notices and notifications, Download Progress, the hello animation, later more) runs on one internal mechanism, so that activities stop replacing each other. Nothing here is a public SDK.

**What the owner requires (stated 2 Dec 2026).** Two things must exist before the owner releases 0.5.0 (the owner asked for the version to be named here); he also wants other additions, which do not gate the release:

1. **Queue rules for everything that can happen in the Island.** This does not replace Apple's system. Apple's own elements (charging, timer, hotspot, the AirPods connection and the rest) keep their own handling, and Insula's own events (notifications, downloads, the hello animation and new ones) are slotted in beside them by rules. Rules decided so far:
   - An Insula Island notification arrives while the charging indicator is showing: the charging indicator is cancelled and does not come back when the notification ends. This applies only while the user uses Island notifications; stock notifications (Apple Mode) do not do this.
   - Apple's AirPods connection indicator and Insula's own prompt for the same connection (see rule 2) fire at the same time: Apple's is dropped and Insula's has the Island.
   - Rules for other pairs (timer, hotspot, low battery, downloads, and so on) are not decided; they are decided one pair at a time with the owner.
2. **Context awareness**, as simple rules of the form "If X, then Y". Larger forms ("If X and Y, then Z", "If X, then Y and Z") are discussed when they are needed. The first rule: when AirPods connect, the Island asks whether to open the music app the user chose; a setting lists the apps installed on the phone so the user can choose it. The owner states that an event for the AirPods connection already exists and shows in the Island.

**Known from the research build's logs** (2 and 3 Dec 2026, iPhone 8 Plus, read from the logs, details in `LEARNINGS.md`): Apple's AirPods connection is an element of its own (client `com.apple.BluetoothUIService`, generic identifier); alerts such as charging and the AirPods connection stay promoted for 3.0 s; Apple already puts the newest alert on top and shows the older one again afterwards for a fresh 3.0 s, and it does the same after an OITI notice ends (charging and AirPods came back in the promotion order every time); every element's removal runs one manager chain, and OITI's own elements start it with `invalidateWithReason:layoutModeChangeReason:`.

**Answered by round 2** (tested on the phone, 22 Dec 2026; details in `LEARNINGS.md`): an Apple alert **can** be dropped for good — `filter` (take it out of the promotion order) and `invalidate` (end its registration) both work, on the charging and the AirPods element; the invalidate call returns cleanly, and Apple does not re-register while the trigger persists (charger connected / AirPods in ear). **Not known yet:** what starts the removal of an Apple element on its own; whether the charging indicator is really invisible after an OITI notice with no drop (the round 1b log/eyes disagreement — less important now that the drop works); whether a hardware-Island phone behaves the same; whether `filter`/`invalidate` are equally safe for non-alert elements (timer, music, activities); how Settings can list the installed apps; how a tap on the Island can open a chosen app; what the prompt does when no music app is chosen.

Preparation, before any code of the mechanism:

- **A wider test base.** Testers, with a stated wish for owners of a hardware Dynamic Island, because the owner's phone has none. The baseline for them is the latest release.
- **Validation of the existing notification stack** (Compact and Wide layouts, real delivery paths, timeouts over longer intervals), so there is a baseline to compare against after the move.
- **A log-only research build** of the Island's content: what exists at a time, who registers it, in what order, and how Apple's own elements (timer, music, charging) coexist with Insula's, including how the charging and AirPods elements appear, go away and could be dropped (the rules above).
- **A written design, agreed with the owner before any code:** the provider interface, the queue rules (priority, interruption, timeouts), failure handling (safe mode and the respring-loop guard), Apple Mode behaviour. Performance budgets were originally required from on-device measurements; **the owner waived them 22 Dec 2026** — the Island content queue is event-driven bookkeeping (no polling, no per-frame work), so its cost is bear-zero; measurement returns if a later phase adds anything continuous. **Design: `DESIGN-Island-Content.md` — approved by the owner 22 Dec 2026 as the basis for phase 1.** (The log-only research build above is done — rounds 1, 1b and 2, tested on the phone 22 Dec 2026; results in `LEARNINGS.md`.)

Phases, each shippable on its own:

1. The internal provider mechanism, with Download Progress moved onto it and no change in look or behaviour. **Done and device-verified 22 Dec 2026** (build `OITI-exp-2026-12-22-b`, commit `16808bf`: the content-item/queue mechanism in `OITI/IslandContent/`, Download Progress moved onto it; the owner confirmed the bar behaved exactly as before and the device log shows a test download running the full lifecycle — present → update → finish/cancel → dismiss — through the queue with zero exceptions or guard-caught errors; see `OVERVIEW.md`).
2. Notifications and the hello animation moved over, again unchanged. **Done and device-verified 23 Dec 2026** (build tag `OITI-exp-2026-12-22-c`, commit `570b7d5`, CI run green; the notification and Hello presentation routed through the content queue via two new thin forwards, `enqueueNotificationWithInfo:` / `enqueueHelloWithInfo:`; `tools/offline_check.sh` green; an independent review found no regressions; plan in `DESIGN-Island-Content.md` section 14). The owner tested notifications and the Hello on his iPhone 8 Plus and the device log corroborates both running cleanly through the queue with zero exceptions, guard-caught errors or dismiss failures, no crash loop, no safe mode. The download-sparing rule and Apple Mode rest on his confirmation (untouched code paths).
3. The queue: Insula's events slotted in beside Apple's by the rules above, plus priority and interruption rules for Insula's own content. The first user-visible change. **Done and device-verified 23 Dec 2026** (build `OITI-exp-2026-12-23-a`, commit `468ee0f`; the Tellus Extras toggle in commit `f227af3`; plan + owner decisions in `DESIGN-Island-Content.md` section 15). The owner verified Rule 1 (a notification cancels the charging indicator and it stays cancelled), the replug behaviour, setting-off = stock and Apple Mode = no drops; the device log shows the drop firing three times with the call returning cleanly, no exceptions or guard catches, SpringBoard stable 6+ h. Phase 3 ships the rule mechanism with Rule 1 (charging) live behind the off-by-default `islandQueuingEnabled` setting and Rule 2 (AirPods) inert until phase 4; only `dropForGood` (invalidate) is built, the `filter`/promotion-order primitive is deferred until a rule needs it, and the vague "priority/interruption for Insula's own content" is deferred (the presenter already orders Insula's items — reworking that is a separate user-visible change).
4. Context awareness rules on top of the queue, the AirPods rule first. **The picker is done and device-verified; the AirPods rule is implemented and CI-built, and the owner's device check is the remaining step** (Rule 2 + the prompt in commit `d471179`, the Tellus picker in `a7ac238`, its crash fix in `8152eee`, icons + the system-app filter in `bf9bec1`; plan + owner decisions + status in `DESIGN-Island-Content.md` section 16). Rule 2 is live behind `islandQueuingEnabled`: AirPods connect + a chosen, still-installed music app → Insula's "Open [app]?" prompt has the Island and Apple's indicator is dropped; with no app chosen, or in Apple Mode, the stock indicator is untouched. **The picker is Tellus-only** — the owner is retiring the Insula Settings page in favour of Tellus as the single settings UI, so the Settings picker briefly added was ripped out (it crashed Settings on open) and the picker rebuilt in Tellus. Still to do: the picker was verified on the owner's phone 23–24 Dec 2026 — the TrollStore-sideloaded Muriel is found by name, search works, she can be chosen, and every installed app shows its icon; system apps (anything `com.apple.*`) are filtered out on the owner's ask, and his confirmation of the cleaned list rides along with the AirPods check. The owner's device check of the rule itself remains: real AirPods with a music app chosen, plus the no-app-chosen and Apple Mode cases.

Acceptance for every phase: a device check, the safe-mode path re-tested, no regression in the existing features, and a way back. One feature moves at a time.

Rules: if this work is delayed by smaller things, the small things stop and the big work is made shippable and released. At most two small items were chosen up front: the PC-side tester-report parser (no product change; done, see `OVERVIEW.md`) and several simultaneous downloads (it rides on the queue). Everything else waits in `IDEAS.md`.

New work enters this file only after the owner explicitly accepts it from `IDEAS.md`. The optional update check at Tellus launch and the release tool (`status`, `verify`, `candidate`, `release`, all used for real) are done and shipped (see `OVERVIEW.md`).

### 3. The Island and screenshots

A Discord user suggested that, for people with a custom position, a screenshot shows the Island at its original position, or without it. The owner does not find the feature very useful himself and has put it aside for now: nothing is done on it until he says so.

Outcome (open until a way exists): the Island is drawn at its original position in a screenshot, or hidden from it. An off-by-default setting.

Findings so far (details in `LEARNINGS.md`): an idle Island is not in a screenshot, one that shows something is, at the custom position; `DSScreenshotTaken` comes twice per screenshot and probably after the capture; the four SpringBoard methods wrapped by the second probe (`captureScreenshot` and three neighbours) are not called for a button screenshot on the iPhone 8 Plus, so the capture happens somewhere else.

When resumed: one more log-only round (a short call stack when `DSScreenshotTaken` fires, the methods of `SSScreenCapturer` and similar classes, the remaining screenshot classes of SpringBoard). Stop rule: if that finds no safe point before the capture, the item is closed with the findings written down.

Acceptance: tested on a phone with the Island showing content, no visible jump or flicker on the screen, the safe-mode path intact. The log-only probe code in `OITIDumpTriggers.xm` must be removed before any release candidate unless this work is resumed first.

## Ongoing updater requirements

These are validation requirements for updater work, not separate features:

- Keep the Update All behaviour: install only packages that are newer, in the order OITCore, Insula, Tellus.
- The next time OITCore itself changes, test the OITCore-first order of Update All end to end. It has not been tested, because 0.4.1 changed only Insula and Tellus.
- Do not install a package unless its signature and checksum checks have both passed, and keep signing every release and pre-release that Tellus has to install.
- Keep stable-release and prerelease version comparisons correct. A prerelease that Tellus must download must not contain `~` in its version, because GitHub rewrites it in asset names; carry the final version numbers instead.

## Explicitly not in the current plan

- **Litus integration is postponed.** Do not add Litus to Tellus' updater allowlists, installer or app pages until the owner decides to bring it back.
- **Landscape Island notifications are on hold for a long while.**

Everything else (uncommitted ideas, research topics, parked work) belongs in `IDEAS.md`.
