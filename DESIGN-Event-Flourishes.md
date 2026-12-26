# DESIGN — Event flourishes (0.5.0 feature 5)

**Status: PROPOSED — built after the variants' device check (the approved order). Every builder decision is marked and vetoable; the owner is away.**

PLANS item 4.5: *"Event flourishes. Small celebrations tied to moments -- a download finishing and similar -- quiet by default, on the queue and presenter."*

## 1. What "quiet" means here (a reading decision, flagged)

"Quiet by default" is read two ways at once, and both are honoured: the **toggle is off by default** (the standing rule: new behaviour is opt-in — if the owner meant "on by default but subtle", flipping one default is a one-line change), and **the animations themselves are quiet**: single-shot, ~0.5 s, no loops, no sound, no motion when Reduce Motion is on (`UIAccessibilityIsReduceMotionEnabled` — a flourish that ignores Reduce Motion would be loud by definition).

## 2. The flourishes (a small, fixed set — moments that already exist)

| Moment | Flourish | Where it lives |
|---|---|---|
| A download finishes (the Done ending row appears) | The **check badge plays one soft glow pulse** — a single scale 1.0 → 1.22 → 1.0 with a brief shadow glow, ~0.5 s | `OITICheckBadgeView` (OITIDownloadViews.xm) gains a `playGlow`; the tracker calls it when the badge is created for a Done row, only when the setting is on |
| The AirPods prompt appears | The prompt's **icon pulses once** (the same scale pulse, gentler: 1.0 → 1.12 → 1.0) | The presenter's airpod-prompt branch, after the element is up, only when the setting is on |

Deliberately **not** flourished: notice arrivals (too frequent — a celebration every 30 s is noise), the Cancelled row (the red already says it; a pulse would dramatisise bad news), the yield rules and the download element's ordinary updates (the moment is the *ending*, and only the successful ending celebrates).

## 3. The setting and the gates

- `IslandEventFlourishesEnabled` (toggle, **default off**) → global `islandEventFlourishesEnabled`, read by `preferencesChanged`, **forced off in Apple Mode** (a customisation of the Island's moments; Apple Mode's Island is stock), inert in safe mode (no hooks, and the views are never built with a flourish call).
- Tellus: the toggle lives in the **Insula Queuing System** section (the flourishes ride the queue's moments) with a Reset entry. Footer: "Small one-time animations for Insula's celebration moments (Insula 0.5.0 or later). Quiet by design: no loops, no sound, and Reduce Motion turns them off."
- Live: the checks read the global at the moment's occurrence — no respring for the toggle.

## 4. The shared animation primitive

One small helper (in OITIDownloadViews.xm or a shared spot — an implementation detail) that plays the single scale+glow pulse on any layer, used by both flourishes, so the two moments feel like one family. Reduce Motion is checked inside the helper: when on, the pulse is skipped and a level-1 log line says so (the device check can then see the setting worked even on a Reduce Motion phone).

## 5. Acceptance (the device check)

- **Remote (mechanics)**: with the setting on, `/tmp/OITITestDownloads.trigger` → let a download finish → the log shows the Done row + a `flourish: done badge` line; the AirPods prompt path logs its flourish when it goes up (the prompt needs a real AirPods registration — if none is available on the day, the prompt flourish is verified by code path + the owner's eyes). With the setting off: the same moments play with no flourish lines. Reduce Motion on: the skip line appears.
- **The owner's eyes**: the look of both pulses (they are new motion — his veto shapes them; each is one small animation, so a redo is cheap).

## 6. Way back

Toggle off ⇒ the moments play exactly as today (the flourishes are additive calls guarded by the setting). The code change is additive: one setting, one animation helper, two call sites, the Tellus toggle.
