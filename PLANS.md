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
- **The owner is holding 0.5.0 back for a big update (stated 24 Dec 2026).** The Island content architecture (item 2) is done and device-verified, but he does not want to release on its strength alone: about a month and a half has passed since 0.4.5 and 0.5.0 should carry real weight. His decision, made with him, is item 4 below -- the scope and build order he accepted on 24 Dec 2026.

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

Four items: the first has priority over the others until its issues are resolved (`WORKFLOW.md`, "Release priorities"); the second is complete — kept as a record until the release ships; the third is put aside by the owner for now; and the fourth, the owner's accepted 0.5.0 scope, is the active work.

### 1. Issues reported by testers

The owner asked for testers in a Discord server; every reported issue is worked until it is fixed, explained or closed with the reporter's answer. Reports so far (an iPhone X, iOS 16.7.16, Dopamine rootless):

- **On notched phones the Island and the status bar must work together** (reported: the status bar does not move for the Island, for example while charging or recording). Acceptance: understood from the reporter's answers and logs; either fixed or the supported Status Bar Layout choice documented with what it does on that phone.
- **Notifications on notched phones must line up under the Island** (reported). Acceptance: the device table row for that phone measured on the device (`DEVICES.md`) or the custom position values documented; the row is no longer only inherited.
- **The odd behaviour when a screen recording ends** (reported by a tester and seen by the owner on his iPhone 8 Plus). Acceptance: described, reproduced with a log, and fixed or explained.
- Anything else a tester reports enters this list.

### 2. Island content architecture — **complete and device-verified (24 Dec 2026); nothing outstanding**

Both of the owner's two required 0.5.0 features (stated 2 Dec 2026) are implemented on `experiments` and verified on his iPhone 8 Plus: **(1) Queue rules** — Insula's Island content runs on one internal mechanism and Apple's own elements keep their own handling, with accepted rules deciding the pairs: Rule 1, an Insula notification cancels a registered charging indicator; Rule 2, the AirPods connection below. Live behind the off-by-default `islandQueuingEnabled` setting ("Insula Queuing System"), forced off in Apple Mode. **(2) Context awareness** — "If X, then Y" rules, the first one: when AirPods connect, the Island asks whether to open the chosen music app; tapping the prompt opens it (owner-confirmed). The music-app picker is Tellus-only (the owner is retiring the Insula Settings page): installed apps with names and icons — including TrollStore sideloads like Muriel, which `LSApplicationWorkspace` and `NSBundle` both resolve — system apps (`com.apple.*`) filtered out on the owner's ask, and the prompt shows one bold, centred line (the owner's refinement; `cf44933`).

Device checks: phases 1–3 on 22–23 Dec 2026 (builds `OITI-exp-2026-12-22-b`, `OITI-exp-2026-12-22-c`, `OITI-exp-2026-12-23-a`); phase 4 on 24 Dec 2026 (build `OITI-exp-2026-12-24-a`): the owner confirmed the download bar, notifications, the Hello, Rule 1, the picker (found and chose Muriel, search, icons) and the AirPods rule (one prompt, tap opens Muriel, Apple's indicator dropped). Not device-tested: phase 4's inert cases (no app chosen, Apple Mode) — inert by code path. The design (`DESIGN-Island-Content.md` sections 14–16), the research rounds and every lesson (`LEARNINGS.md`) and the commit history are the record, not this file. What remains for 0.5.0 is the release itself: the owner's decision (merge, version, notes, tag).

New work enters this file only after the owner explicitly accepts it from `IDEAS.md`. The optional update check at Tellus launch and the release tool (`status`, `verify`, `candidate`, `release`, all used for real) are done and shipped (see `OVERVIEW.md`).

### 3. The Island and screenshots

A Discord user suggested that, for people with a custom position, a screenshot shows the Island at its original position, or without it. The owner does not find the feature very useful himself and has put it aside for now: nothing is done on it until he says so.

Outcome (open until a way exists): the Island is drawn at its original position in a screenshot, or hidden from it. An off-by-default setting.

Findings so far (details in `LEARNINGS.md`): an idle Island is not in a screenshot, one that shows something is, at the custom position; `DSScreenshotTaken` comes twice per screenshot and probably after the capture; the four SpringBoard methods wrapped by the second probe (`captureScreenshot` and three neighbours) are not called for a button screenshot on the iPhone 8 Plus, so the capture happens somewhere else.

When resumed: one more log-only round (a short call stack when `DSScreenshotTaken` fires, the methods of `SSScreenCapturer` and similar classes, the remaining screenshot classes of SpringBoard). Stop rule: if that finds no safe point before the capture, the item is closed with the findings written down.

Acceptance: tested on a phone with the Island showing content, no visible jump or flicker on the screen, the safe-mode path intact. The log-only probe code in `OITIDumpTriggers.xm` must be removed before any release candidate unless this work is resumed first.

### 4. The owner's 0.5.0 big update -- **scope and build order accepted 24 Dec 2026**

The owner is holding 0.5.0 for a big update (see "Release discipline"): a bunch of new features, a mix of power-user and playful, plus the capped polish bucket. He accepted the list and the order below on 24 Dec 2026. One feature at a time: each is designed with him, built, and device-verified before the next begins. The version name is his; no dates are attached.

In build order:

1. **Several simultaneous downloads.** The Island shows more than one running download at once (App Store and browser sources), each with its own progress, finish and cancel. The content queue (item 2) is the machinery for it; today the download side keeps a single item (`sDownloadItem`), so the tracker and the presenter learn to hold several.
2. **Focus/DND-aware rules.** The Island's behaviour follows the Focus mode, on the proven rule table. The exact behaviours are settled with the owner when it is designed. **Paused by the owner's decision -- the phone's Control Center has no Focus module (a Control Center tweak interferes); the detection research is done (DESIGN-Focus-Aware-Rules.md), and resuming needs only a Focus-toggling session (Siri or Shortcuts can toggle Focus without the CC module).**
3. **New context-rule pairs.** The owner's standing rule: one pair at a time, with him. The research named timer, hotspot, low battery and downloads as candidates; which pairs and what each does are his call as they come. The approved queue: (1) elements that yield to Insula notices -- charging, timer, now playing, hotspot, all unconditional under the queuing system (the owner's calls: "included and always on", then "get rid of the other three new toggles" -- no per-element controls); (2) per-app Island suppression; (3) quiet hours, a Focus-lite clock gate. Designed in DESIGN-Rule-Pairs.md, one at a time, each device-verified.
4. **Startup animation variants.** More than one built-in Hello animation to choose from. The owner explicitly does not want user-supplied custom clips (closed in `IDEAS.md`).
5. **Event flourishes.** Small celebrations tied to moments -- a download finishing and similar -- quiet by default, on the queue and presenter.
6. **Easter eggs.** One or two hidden animations for secret moments or tap sequences -- found, not configured.
7. **Settings export/import.** Back up and restore the whole configuration as a file; the format needs a schema version, value validation, defaults for missing keys and rejection of malformed input. The owner explicitly does not want presets (closed in `IDEAS.md`).

Rides along, not debated: the tester-reported notch-phone issues (item 1 keeps its priority if the tester answers), validation passes on real hardware, the two phase-4 inert-case checks (no music app chosen; Apple Mode), and the hygiene ideas in `IDEAS.md` (clean-uninstall audit, legacy position migration).

Explicitly rejected for 0.5.0 -- closed in `IDEAS.md`, not to return without the owner's request: notification snooze, notification history, presets, custom startup-animation clips, theme packs, live settings preview (most settings already apply live), and the developer/debug overlay.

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
