# DESIGN — Easter eggs (0.5.0 feature 6)

**Status: BUILT — shipped in 0.5.0. Egg 1 was redesigned 26 Dec 2026 on the owner's feedback (Ripple → Balloon pop); see section 2. The owner is back and judges the look.**

PLANS item 4.6: *"Easter eggs. One or two hidden animations for secret moments or tap sequences -- found, not configured."*

## 1. The design rules (from the scope's own words)

- **Found, not configured**: no setting for either egg — they happen when the moment happens. (The Tellus page gets no egg controls; the eggs are discovered by using the phone.)
- **One or two**: exactly two, both small.
- **Hidden moments**: each egg needs a non-obvious trigger — something the owner (or a curious tester) stumbles into, not a menu.

## 2. The two eggs

### Egg 1 — "Balloon pop" (a secret input)

**Trigger:** a **long press (~0.8 s) on the idle Island**.
**Animation:** a glowing balloon inflates at the press point with a wobbly swell, stretches in the moment before it bursts, **pops** (a shockwave ring plus seven glowing shards thrown outward with a little gravity), and **three seconds later floats back** with a springy settle before fading away (~5.5 s end to end, single shot).

**Redesigned 26 Dec 2026 on the owner's feedback.** The first build was a "Ripple" — one soft ring blooming from the press point — and the owner could not tell it apart from stock ("I can't really tell a difference between stock and having the Ripple easter egg"). His replacement, verbatim: *"replace the Ripple with the Island popping like a balloon and coming back 3 seconds after it pops."* The redesign keeps the trigger and the gates exactly as they were and replaces only the visual: a balloon is unmistakable, the inflate-then-pop gives it a beginning and an end, and the three-second return is the joke he asked for. The balloon draws on the touch's own window (where the Ripple drew), so nothing is added to or removed from any real view. Implementation: `OITIMakeBalloonLayer` / `OITIEmitBalloonPop` / `OITIRunBalloonPop` in OITIIslandHooks.xm; the model layer rests at each phase's end value so no phase snaps when the next begins.

Why a long press and not a tap sequence: the existing *Double Tap Opens Tellus* is a touch observer that fires on `tapCount == 2` (OITIIslandHooks.xm) — any tap-sequence egg would be interrupted by the double tap on its second tap (or would have to fight it). A long press is a different gesture entirely: the double-tap observer ignores it (one touch, held), so the two coexist with zero interference and no setting to reconcile. The idle Island is already a touchable surface on the owner's phone (the double-tap feature proves it), so the surface exists.

### Egg 2 — "First snow" (a seasonal moment)

**Trigger:** the Hello card presenting between **December 20 and January 2** (a hardcoded seasonal window — documented here so a future reader knows it is intentional, not a bug that expired).
**Animation:** one faint snowflake drifts down across the card (~2.5 s, single shot), on top of any variant (classic or code-drawn).

Why a date window: it is found by living — boot the phone over the holidays and the Hello carries a small snow; outside the window the Hello is untouched. It needs no configuration and no discovery gesture, and it gives the release a moment tied to when it actually shipped (the owner is away over the holidays; a respring during the window will carry the egg — the level-1 log records it even when the screen was pocketed).

## 3. Shared rules

- **Quiet**: single-shot, no loops, no sound — the flourishes' register (DESIGN-Event-Flourishes.md section 1) applies to both.
- **Reduce Motion**: skipped when `UIAccessibilityIsReduceMotionEnabled`, with a level-1 log line saying so (the device check can verify the gate even on a Reduce Motion phone).
- **Gates**: both eggs ride existing surfaces (the Island's touch handling; the Hello's presentation path) — so Apple Mode (Island stock, Hello off) and safe mode (no hooks) leave them inert automatically; no new setting means no new Apple-Mode line, but the log records every egg so the device check can see the trigger paths fire.
- **Logging**: level-1 lines `easter egg: balloon pop` / `easter egg: first snow` (and the Reduce-Motion variants) — the eggs are hidden from the UI but not from the log.

## 4. Acceptance (the device check)

- **Egg 1**: a long press on the idle Island (the owner's finger, or — if the surface allows a synthetic touch path during a remote check — the log) ⇒ `easter egg: balloon pop` and the balloon inflates, pops and returns once; a normal tap and the double tap behave exactly as before (no regression: the double-tap observer is untouched).
- **Egg 2**: inside the window, a Hello presentation ⇒ `easter egg: first snow` and the snowflake drifts once; outside the window, no snow line. The window is verifiable by reading the date logic against the clock (and, if the owner wants, by moving the phone's date — his choice, not part of the check).
- **The owner's eyes**: the look of both eggs (both are small; a redo is cheap).

## 5. Way back

The eggs are additive (a long-press recognizer + a seasonal overlay on existing surfaces, both guarded by their moment checks). Removing the code restores today's behaviour exactly; there is no setting to turn off because there was never one to turn on.
