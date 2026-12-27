# DESIGN — Startup animation variants (0.5.0 feature 4)

**Status: BUILT and POLISHED 26 Dec 2026.** The first pass shipped linear-timed, plain-shape variants; the owner's verdict was "all three of these new animations could use some work lol. Spend as much time as you need on them perfecting them." This pass re-crafted all three with real motion design (see section 2a). The owner is back and is the final judge of the look.

PLANS item 4.4: *"Startup animation variants. More than one built-in Hello animation to choose from. The owner explicitly does not want user-supplied custom clips (closed in IDEAS.md)."*

## 1. What exists today

The Hello is a **single video clip**: `/var/jb/Library/Application Support/OITI/StartupHello.mp4` (172 KB), played by an `AVPlayerLayer`-backed view inside the notice-style element the queue presents for reason `startup-hello` (OITIStartupHello.xm + the presenter's startup branch). The launch path: boot → `OITIRunStartupHello` polls for the unlocked Home Screen (up to 180 s), skips when the Island is disabled, when Island activity or an OITI item is already up, when the content gate is active (pair 3), and on a five-minute cooldown; on success it enqueues through the queue and records the play time. The clip ends on a black frame, which the element holds (`kOITIStartupHelloEndHold`) before leaving; the element's timeout is derived from the clip.

**Two facts that shape this design:**

- The clip **is packaged**: it lives in the repo at `OITI/layout/Library/Application Support/OITI/StartupHello.mp4` (tracked since the 0.4.1 era), and theos's rootless scheme lands it at `/var/jb/Library/Application Support/OITI/StartupHello.mp4` on install — the exact path the tweak reads. (An earlier note in this design claimed a fresh-install gap; that was wrong — the Makefile grep missed theos's layout-directory convention. The `layout/DEBIAN/postinst`/`prerm` scripts are about the safe-mode reset and the MobileGestalt restore, not the clip.) A fresh install therefore has the clip.
- Everything else Insula draws is **code-drawn** (the island elements, the cards, the prompt, the download views). Code-drawn variants cost nothing to ship and carry no asset pipeline.

## 2. The variant set (builder decision — the owner's aesthetic veto applies)

| Variant | What it is | Source |
|---|---|---|
| **Classic** | The existing clip, unchanged — the default, so the owner's phone behaves exactly as today | The mp4 on the phone (and, once packaged, in the deb) |
| **Pulse** | Code-drawn: a glowing orb at the card's centre pulses **four** times — it swells and its glow flares on each beat, a ring ripples out with every one, each beat building slightly stronger before a final settle and fade | Core Animation, no assets |
| **Wave** | Code-drawn: a luminous diagonal band sweeps across once with a gentle ease, a thinner shimmer trailing a beat behind it for depth; both fade in at the edges and out again | Core Animation, no assets |
| **Bloom** | Code-drawn: a bright centre flares, then three rings bloom outward in sequence, each fading as it expands — a ripple of light | Core Animation, no assets |

Three code-drawn variants, all quiet and on-brand (the project's register: restrained, dark, one accent). The clip stays as Classic — it is the owner's, it works, and removing it would change his phone's behaviour.

## 2a. The polish pass (26 Dec 2026)

The first pass drew the variants with **linear timing and plain shapes**, and the owner could not feel them ("could use some work"; the same "can't tell it's there" problem the Ripple egg had). The polish applies the lesson the Ripple redesign taught — *subtle is invisible* — plus standard motion craft:

- **Eased curves, never linear.** Every variant now uses `easeInEaseOut` / `easeOut` timing; nothing moves at a constant robotic rate.
- **A soft glow so they are actually seen.** Each variant carries a white outer glow (a zero-offset shadow). A layer's opacity fades its shadow too, so the glow rides the existing fade tracks with no extra animation.
- **Secondary motion for a finished feel.** Pulse emits a ring on each breath; Wave trails a thinner shimmer a beat behind the main band; Bloom fires three staggered rings instead of two.
- **A gentle settle.** Every variant ends on an empty black card (each animated property returns to its invisible initial state), so the end-hold looks exactly like the clip's black frame — the lifetime contract is unchanged.
- **Durations retuned** to give the motion room: Pulse 3.4 s, Wave 2.9 s, Bloom 3.2 s (the presenter's end-hold constants are untouched).

The mechanics are unchanged — one preference, one presentation path, the same lifetime contract (a duration, a start, one finish). Only the drawing inside `OITIStartupAnimationView` changed, so a redo of any single variant stays cheap.

**Pulse iteration (same day, after the owner's second look).** Wave and Bloom were approved; Pulse was not — the owner's words: *"It is mostly just the pulse one. There needs to be more than one pulse I think. Overall, just make it better."* Pulse now pulses **four** distinct times: the orb swells, its glow flares, and a ring ripples out on each beat, every beat building slightly stronger (peak scale 1.05 → 1.10 → 1.15 → 1.22) before a final settle and fade. Four rings (two more than before, two new layers) leave just after each swell (~0.34 / 1.02 / 1.70 / 2.38 s) and finish inside the 3.4 s duration. The other two variants are untouched.

## 3. Behaviour and mechanics

- **Preference**: `IslandStartupHelloVariant` (string: `classic` / `pulse` / `wave` / `bloom`; default `classic`). Read into a global by `preferencesChanged`; the Hello's builder dispatches on it at presentation time (live — changing it needs no respring; the existing `IslandStartupHelloEnabled` toggle and its respring semantics are untouched).
- **One presentation path, four content views**: the queue, the element, the timeout, the cooldown, the skip conditions and the pair-3 gate all stay exactly as they are — only the content view inside the element differs (Classic: the existing AVPlayer view; the others: a UIView-driven animation view with the same lifetime contract — it ends, the element leaves after the same end-hold).
- **Timing**: the code-drawn variants match the clip's feel — a few seconds of motion, then the end-hold, then the element leaves (the existing constants govern; the animation view reports "finished" the way the player's end-of-clip notification does today).
- **Classic without the file**: the variant is requested but the mp4 is missing for any reason ⇒ the **existing** placeholder-card path stands (the builder logs `video asset missing...; retaining the placeholder card` and the presenter's prototype-duration branch presents the card) — no new fallback was added; the design's earlier "fall back to pulse" idea was rejected in favour of the mechanism that already exists. Defensive only: the clip is packaged (section 1), so this path should never fire on a normal install.
- **No packaging work needed**: the clip already ships in the deb via `layout/` (section 1) — the variants feature adds no asset plumbing; the code-drawn variants need no files at all.
- **Apple Mode / safe mode**: unchanged — the Hello is already off in Apple Mode (`islandStartupHelloEnabled` forced off) and inert in safe mode.

## 4. Tellus

The **Startup settings page** (StartupSettingsView — where the Hello toggle lives) gains a "Startup Animation" picker: Classic / Pulse / Wave / Bloom, one-line descriptions, the chosen variant's name shown. Reset-This-Page removes the key (= Classic). Footer: "Needs Insula 0.5.0 or later."

## 5. Acceptance (the device check)

- **Remote (mechanics)**: set each variant remotely (`defaults write` + `notifyutil -p com.wilburt.oiti/PrefsChanged`), respring (a respring is a fresh boot — the Hello's natural trigger; the five-minute cooldown is bypassed by clearing the last-play key or waiting it out) ⇒ the log shows which variant presented (`startup prototype presented (variant pulse)` — the log gains the variant name), the element's lifetime matches the constants, the cooldown and skip conditions behave identically for every variant, and the pair-3 gate skips all of them inside a window.
- **The packaged clip**: the deb contains `/var/jb/Library/Application Support/OITI/StartupHello.mp4` (verified by inspecting the built deb — it has since 0.4.1; re-verified for the variants build so the claim stays true).
- **The owner's eyes**: the three code-drawn animations' look and feel (they are new motion design — his veto shapes them; each is a small, self-contained view, so a redo is cheap).

## 6. Way back

Pick Classic (or remove the key) ⇒ today's behaviour exactly. The code change is additive: one preference, a dispatch in the Hello's content builder, three small animation views, the Tellus picker, the packaging change. Reverting restores the single-clip path.
