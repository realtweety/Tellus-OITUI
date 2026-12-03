# OITUI Diagnostics (OITS first, then OITI)

> `COMMANDS.md` section numbers in this file ("section 48" and so on) refer to the file as it was before the reset of 28 Nov 2026: sections 1 to 54 are in `git show v0.4.4:COMMANDS.md`. `COMMANDS.md` itself now holds only the work in progress.

The sections up to "OITI diagnostics" are about the OITS status bar build. The OITI sections (log tags, the respring-loop guard, dumps) start at "OITI diagnostics".

The OITS diagnostic build adds extensive logging for status bar problems. It is **not yet tested on-device** and should live on a branch (for example `oits-diag`) until it has been. Repositioning behavior is unchanged from the normal build apart from the fixes listed in `OVERVIEW.md`.

## Where things are

| Item | Location |
| --- | --- |
| Log file | `/tmp/OITSDebug.log` (rotates at about 6 MB to `/tmp/OITSDebug.log.1`) |
| Dump trigger | `touch /tmp/OITSDump.trigger` (detected by modification time within about a second) |
| Dump via Darwin notification | `com.wilburt.oits/DumpState` |
| Prefs keys | `DiagnosticsEnabled` (bool, default on), `DiagnosticsLevel` (0–2, **default 0**) |

Levels: 0 = legacy lines only; 1 = events, state changes and heartbeat; 2 = adds every hooked call (rate limited) and a filtered tap on system notifications.

**Diagnostics are off by default.** At level 0 OITS writes only its few legacy, session and preference lines and the `MAINSTALL` warning; there is no heartbeat, visibility watchdog, baseline dump or notification tap. To collect diagnostics, raise the level on the phone and respring:

```
defaults write com.wilburt.oits.prefs DiagnosticsLevel -int 2
sbreload
```

Set it back with `-int 0` (or `defaults delete com.wilburt.oits.prefs DiagnosticsLevel`) when you are done.

Logging is asynchronous and rate limited, so it should not stall SpringBoard. Deleting the log while running is safe; a fresh file is started.

## Log line format

`MM-DD HH:MM:SS.mmm +seconds-since-load #sequence M|B tNNN [TAG] message`

`M` or `B` is main or background thread; `tNNN` is the enforcer tick count.

## Tags

| Tag | Meaning |
| --- | --- |
| `SESSION` | Start and ready lines with build tag, PID, OS and device. More than one `START` in a file means SpringBoard restarted. |
| `PREF` | Preference reload with every value, marked CHANGED or no change |
| `TRACK` | A view started being tracked, how it was found, and its natural X. `UNTRACK` lines appear here too |
| `SKIP` | A candidate view was not tracked, with the reason (logged once per view) |
| `DEAD` | A tracked view left its window, with how long it was tracked |
| `APPLY` | OITS wrote a transform or hidden flag (old to new, with every intermediate value) |
| `REFUSED` | A computed delta was rejected as implausible |
| `STATE` | A tracked view's hidden, alpha, transform, frame, superview, window or text changed |
| `VIS` | A view's visibility changed, with the reason (`hidden@Class`, `alpha~0@Class`, `no-window`, `offscreen`, `partial NN%`) |
| `SYS-SET` | Something other than OITS changed hidden, alpha or transform. Includes `third-party=[...]` dylibs on the stack and a capped stack trace |
| `MOVE` / `REMOVE` | `didMoveToWindow` and `removeFromSuperview`, with stack for tracked views |
| `SETFRAME` / `LAYOUT` / `SUBVIEW` | Level 2 detail on frame writes, foreground view layout, and subview add/remove |
| `DISCOVER` | Tracked-view counts changed, with the window list |
| `HB` | Heartbeat every 3 seconds: enforcer state, tracked counts, per-view position and visibility |
| `WARN` | An element is enabled but nothing is tracked |
| `TICKGAP` / `TICKSLOW` / `MAINSTALL` | Display link gaps, slow ticks, and main-thread stalls |
| `ENFORCER` | Display link started or stopped |
| `DUMP` | Hierarchy dumps (see below) |
| `NOTIF` / `DARWIN` | Filtered system notifications correlated with events |

## Hierarchy dumps

A dump lists every window and then, for each status-bar-related subtree, one line per view with its label, frame, transform, alpha, text and visibility, plus ancestor chains. It also prints a `PROVIDER` line naming each `_UIStatusBar`'s visual provider class together with screen bounds and scale (build `2026-10-02-c` and later).

Dumps happen automatically 2 seconds after SpringBoard is ready (a baseline), the first 8 times a status bar view becomes invisible, and on demand.

## Commands

On the phone. Do not paste commands with trailing comments; zsh passes them as arguments.

```
rm -f /tmp/OITSDebug.log /tmp/OITSDebug.log.1
sbreload
```

After the respring, in a new SSH shell:

```
mark() { echo "$(date '+%m-%d %H:%M:%S') [MARK] $*" >> /tmp/OITSDebug.log; }
mark START
touch /tmp/OITSDump.trigger
```

Reading results:

```
grep -c SESSION /tmp/OITSDebug.log
grep -E "MARK|VIS|SYS-SET|REMOVE|DEAD" /tmp/OITSDebug.log | tail -80
grep DUMP /tmp/OITSDebug.log | tail -300
grep -E "REFUSED|APPLY" /tmp/OITSDebug.log | tail -40
grep -E "TICKGAP|TICKSLOW|MAINSTALL" /tmp/OITSDebug.log | tail -20
grep -E "SESSION|PROVIDER" /tmp/OITSDebug.log
ls -t /var/mobile/Library/Logs/CrashReporter/SpringBoard-*.ips | head -3
```

On the Mac, with the `iproxy 2222 22` tunnel running:

```
scp -P 2222 root@localhost:/tmp/OITSDebug.log ~/Desktop/OITSDebug.log
```

## Reading results

| Around the symptom | Likely meaning |
| --- | --- |
| `SYS-SET ... by=SYSTEM` | The system, or the tweak named in `third-party=[...]`, changed the view. The stack shows who |
| `REMOVE` or `DEAD` | The view was torn down; check whether a `TRACK` line re-tracked its replacement |
| `VIS ... hidden@X` / `alpha~0@X` | An ancestor `X` is hiding it, not the view itself |
| `VIS ... text=""` or a transparent `textColor` | The text went blank or clear |
| `REFUSED`, or a huge `APPLY` delta with `parentScale` far from the layout's scale | The scale math is wrong for that instance |
| `TRACK ... "VZW Wi-Fi"` labelled clock | Clock mis-detection (fixed in the diagnostic build) |
| `WARN ... ENABLED but nothing is tracked` | Discovery is failing for that element |
| `TICKGAP` / `MAINSTALL` | The main thread was blocked, or the display link paused (screen off) |

## Overhead

Ticks that run discovery and the visibility watchdog together (every 30 ticks) measured about 4 ms in testing, and app transitions measured 5–13 ms. That is acceptable for diagnosis but not for a release build; set `DiagnosticsEnabled` off or ship without the diagnostic build for daily use.

## OITI diagnostics

OITI has the same kind of logging, built on `OITLogger` from OITCore.

| Item | Location |
| --- | --- |
| Log file | `/tmp/OITIDebug.log` (rotates at about 6 MB to `/tmp/OITIDebug.log.1`) |
| Prefs-bundle log (MobileGestalt writes) | `/tmp/OITIPrefsDebug.log` |
| Dump trigger | `touch /tmp/OITIDump.trigger`, or Darwin notification `com.wilburt.oiti/Dump` (needs level 1 or higher) |
| Class query | put class names, one per line, in `/tmp/OITIClassQuery.txt` before triggering a dump |
| Install dump trigger | `touch /tmp/OITIInstallDump.trigger`, or Darwin notification `com.wilburt.oiti/InstallDump` (needs level 1 or higher; see "OITI install progress dump" below) |
| Install dump keys | `InstallDumpSamples` (0 to 30, default 6), `InstallDumpIntervalSeconds` (1 to 10, default 2), `InstallDumpCallGetters` (default NO: also call declared property getters) |
| Prefs keys | `DiagnosticsEnabled` (bool, default on), `DiagnosticsLevel` (0–2, **default 0**) |

Where the code lives (since the v0.3.0 split, round 1): `OITI/Diagnostics/OITIDump.xm` (the dump and its helpers), `OITIStatusBarDiagnostic.xm` (STATUSBAR report), `OITIInstallDump.xm` (INSTALL dump) and `OITIDumpTriggers.xm` (trigger files, Darwin notifications, the automatic dump). The `OITIDiagnosticHooks` hook group (level-1 tracing of Apple's Island manager and element authority) is still in `Tweak.xm`. Behavior and log lines did not change.

At level 0 OITI writes only `SESSION`, `GUARD`, `SAFE`, `CHECK` and a few `NOTIF` / `ELEMENT` lines (the two install lines, the promotion guard's catches and its switch-off, the cross-launch recovery start and end, and any failure, see below), about a dozen per boot, and that includes every warning (respring-loop guard, safe mode, MobileGestalt spoof self-check). It runs no polling timer and tracks no windows. Level 1 adds events and state changes (`PREF`, `ISLAND`, `CURTAIN`, `COLOR`, `BANNER`, `GAINMAP`, `TOUCHPASS`), starts the trigger-file poll and takes one baseline dump after the Island first lays out. The aperture research build also logs rate-limited `APERTURE` element-construction and manager-registration events at level 1. Level 2 adds rate-limited per-call lines (`LAYOUT`).

Moved from level 0 to level 1 in batch 2 (the summaries are only built when the line is written): `ELEMENT our element before layout values`, `ELEMENT our element parts`, `ELEMENT registered ...`, `ELEMENT remembered real layout values ...`, `ELEMENT RECOVERY: <reason> is not shown as an Island element` (the per-attempt line; the lines that start and end the recovery window stay at level 0) and `DOWNLOAD pill <when>: window hidden=...`.

OITI `PREF` lines (level 1): `PREF position <key> = <value> is not a plain number, using <default>` or `... is outside the allowed range, using <limited value>` appears when a typed position (`xPos`, `yPos`, `xNot`, `yNot`) is rejected or limited to the ceiling of 1000 on load (v0.3.0 polish, batch 1; the one-screen limit is applied silently where the value is used). The `NotificationHaptic` entry of the preference snapshot is the effective value, so it reads 0 while Apple Mode is on.

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1
sbreload
```

Safe mode: after 5 SpringBoard launches within 120 s OITI stops installing its hooks until `/var/mobile/Library/Preferences/OITISafeMode.plist` is removed (or Darwin notification `com.wilburt.oiti/ClearSafeMode`, or the **Clear Safe Mode & Respring** button in the banner that every OITI settings page shows while it is on), then respring. Installing or upgrading the package clears it.

Order inside the %ctor (v0.3.0 polish, batch 2, build `OITI-exp-2026-11-02-a`, reported working on the phone): the log opens, then `OITIPrepareEarlyPreferences` reads only the log and guard settings, `OITIGuardBeginLaunch` records this launch, `OITIEvaluateLoopGuard` decides, and only then does `preferencesChanged()` run (in safe mode the tweak loads `OITIApplySafeModePreferences` instead, which reads just `islandEnabled` and the log and guard settings, so a failing preference path cannot run again). Before batch 2 the launch was recorded after `preferencesChanged()`, so a SpringBoard that died inside it left no trace and safe mode could not trip (the batch 1 bootloop). `python3 tools/check_ctor_path.py` checks this order and that no UIKit singleton call reaches the launch path.

Promotion-guard notice: when the guard has caught five exceptions and switched element creation off, it logs `ELEMENT GUARD element creation is now OFF until the next respring (N exceptions caught, last: <name>)` once at level 0 and writes `/var/mobile/Library/Preferences/OITIElementsOff.plist` (`time`, `failures`, `reason`, `build`). Every OITI settings page shows a yellow banner with a Respring button while that file exists; the next SpringBoard launch deletes it. The per-attempt line `element creation is off until the next respring` is level 1.

A respring requested from OITI's own settings (the Respring button, or Clear Safe Mode) first writes `/var/mobile/Library/Preferences/OITIRespringIntent.plist` with a timestamp. On the next launch the guard deletes it; if it is under 30 s old the launch is not counted and the launch history is cleared (`GUARD respring requested from OITI settings N s ago: launch not counted, history cleared`). An older marker is ignored (`GUARD ignored a stale respring marker`). Resprings from elsewhere still count, so a real crash loop trips the guard as before. Tested on-device (build `OITI-exp-2026-10-20-a`).

### OITI dump contents

A dump (`touch /tmp/OITIDump.trigger`, or the `dumpstate` helper in `COMMANDS.md`) writes `DUMP` lines for: the environment and preference snapshot (`ENV`, `PREFS`), a window overview (`WINDOWS`), a **`METRICS` section** (every no-argument getter on `SBUISystemApertureLayoutMetrics` and its class, the multiplier in use, and the raw value Apple returned to the hook), each tracked Island window's view and view-controller tree (`WINDOW`, `VC`, `TREE`), every loaded class with "aperture" in its name (`CLASSES`), and loaded protocols with "aperture" in their name (`PROTOCOL`). `RESEARCH` lines report actual method encodings on this device for the element/provider constructors and registration APIs. This read-only ABI check comes before adding event hooks against private methods. Classes named in `/tmp/OITIClassQuery.txt` are described under `CLASSQ` (superclass chain, protocols, ivars, methods). Query at most 5 classes per dump so the logger's backlog limit (4000 lines) does not drop lines.

Useful greps on the phone: `grep METRICS /tmp/OITIDebug.log`, `grep CLASSQ /tmp/OITIDebug.log`, `grep MARK /tmp/OITIDebug.log`. The exact commands, per-state labels (`idle-home`, `lockscreen`, `spotify-collapsed`, `spotify-expanded`, `timer-compact`, ...) and class batches are in `COMMANDS.md`, sections 5 and 6.

A normal install runs at level 0, so none of this is active until `DiagnosticsLevel` is raised.

### OITI status bar layout and provider log (STATUSBAR)

Chases the red status bar titled `rdar:45025538` that some notch iPhones show while the Island spoof is on. With the Island on, UIKit's `+[_UIStatusBarVisualProvider_iOS visualProviderSubclassForScreen:visualProviderInfo:]` returned `nil` on an iPhone 13 mini and iOS fell back to its placeholder. OITI hooks that method (always calling `%orig`) and can return the device's native provider.

Level 0:

- `CHOICE`: what UIKit returned, the screen's native bounds, the Island state, the Status Bar Layout setting, the decision taken and what OITI returned. One line per distinct combination, at most 16.

Level 1 (boot report 4 seconds after SpringBoard starts, and with every dump):

- `BEGIN` / `END`, `SCREEN` (bounds, native bounds, scale, native scale), `TABLE` (device table entry), `OVERRIDE` (`UIStatusBarVisualProviderClassName` in `com.apple.UIKit`, if any), `LAYOUT` (the setting).
- `PROVIDER`: every loaded class named `_UIStatusBar*Provider*` with its superclass, up to 60.
- `LIVE`: for each `_UIStatusBar`, from `-_prepareVisualProviderIfNeeded`: the provider class it has, its class name, target screen and window. At most 24.

Status Bar Layout (key `StatusBarLayout`, picker at the bottom of the settings page), only while the Island is on:

- `auto` (default): on a notch iPhone in the device table, return its native provider when UIKit chose nothing or `_UIStatusBarVisualProvider_Fallback`, or, for the 828 and 1080 pixel screens, when UIKit chose anything else. Everything else is left alone.
- `off`: never change UIKit's answer.
- a `_UIStatusBarVisualProvider_*` class name: return that class.

The native provider `auto` returns comes from, in order: the record the phone wrote about itself (`/var/mobile/Library/Preferences/OITINativeProvider.plist`), a table entry read from a device's own log (Island off; `iPhone14,4`, the 13 mini, uses `_UIStatusBarVisualProvider_Split1080_Wide`), and a guess by native pixel width. The decision text in the `CHOICE` line says which one answered.

`LEARN` lines (level 0, untested, build `OITI-exp-2026-10-20-b`): the first time a launch with the Island off builds a status bar, OITI records the provider UIKit chose. It only records when the answer is certainly native: the Island was off when SpringBoard started and still is, the phone is a notch iPhone in the device table, UIKit chose a real provider (not nil, not Fallback), the MobileGestalt cache does not hold the spoofed 2556 and no `UIStatusBarVisualProviderClassName` override is set. One attempt per launch; an identical record is not rewritten; a record for another machine identifier is ignored. The level 1 boot report adds a `NATIVE` line with the provider `auto` would use and where it came from.

Steps and commands: `COMMANDS.md`, section 12.

### OITI download progress (DOWNLOAD, builds `OITI-exp-2026-10-21-d` to `-j`, tested on-device)

Level 0 lines, all rare: `DOWNLOAD started <id> (<title>), total <size>`, `progress element up for <title>`, `limit reached (<size> downloaded | NN% downloaded | N s on screen): the Island returns to idle, the download carries on`, `finished <id>` / `cancelled <id>`, `progress element removed (<reason>): it stays away until the next download starts` (a swipe, a notification replacing it, or stack capacity), and `test download started: <size> (Download Progress is on | OFF, so nothing will show)`. At level 1 the Detailed look adds `Detailed look: completion check shown in the trailing slot (label {{x, y}, {w, h}})` when a download completes (build `OITI-exp-2026-11-03-b`). Presenting goes through the normal element path, so `ELEMENT` lines (registered, `RECOVERY`, the breadcrumb) also appear. If the element cannot be presented (no manager seen yet, recovery window, creation failure) the tracker retries every 10 s instead of every tick. `the progress element left the screen after N s but nothing in OITI removed it, so the system ended it (drop N of 5)` means Apple ended the element on its own (its alert timer, or something taking over the Island); the tracker puts it back after 1.5, 4.5, 13.5 and 30 s on successive drops and logs `giving up on putting the progress element back for this download` after five. The alert timer is answered by `preferredAlertingDuration:`, which returns 24 hours for a download element and the notice duration for everything else, so this line should not appear in normal use. The Minimal pill logs `progress pill up for <title> (window level N)`, then two state lines, `pill shown:` and `pill 0.8 s later:`, with the window's hidden flag, scene, level, key state, whether the pill is in that window, alpha, on-screen frame and `island={...} (<source>) -> pill={...}` (the source says whether the Island's own pill view was found or the rectangle was computed from the stock size), and `progress pill dismissed (<reason>)` where the reason is swipe, download-limit, download-complete, download-cancelled, restyle or feature-disabled. Per-tick progress is not logged.

### OITI App Store download source (DOWNLOAD, build `OITI-exp-2026-10-25-a`, working on the device)

Lines of the App Store source share the `DOWNLOAD` tag. Level 0, rare: `App Store source: the placeholder list is not available (controller found|missing). The classes may differ on this iOS version; ...` (once per launch; means `placeholdersByDisplayID` did not answer, so run the install dump), `App Store source: exception <name>: <reason>`, and the tracker's `started <id> (<title>), percentage only (no sizes)` and `finished` / `cancelled` / `dropped <id>` lines (`dropped`: the source was switched off, so no Cancelled state). Level 1: `App Store source on: polling the placeholders every 1 s` / `App Store source off`, `tracking <bundle ID> (<name>) at N% (<detail>)`, `<bundle ID> paused|resumed at N% (<detail>)`, `<bundle ID> left the placeholder list at N%: complete|cancelled (app installed: yes|no)` and `the placeholder for <bundle ID> has no readable progress object, skipped`. Level 2: `appstore-poll` once a second per download: `<bundle ID> <fraction> paused=<0|1> <detail>`. The detail is `installPhase=<n> installState=<n> nsProgress=<0|1> progressPaused=<0|1> placeholderPaused=<YES|NO|?>`; the first `paused` line shows which flag reflects a pause (`?` means `isPaused` could not be called). Observed on iOS 16.7.16: `installPhase=3 installState=0` at 0% right after the download starts, `installPhase=0 installState=1` while downloading, `installState=2` with `placeholderPaused=YES` while paused (`progressPaused` stays 0), and `installState=1` again after resuming. Nothing is logged while the feature is off.

0.4.2 build `-e`, tag `DOWNLOAD`: with Completion Haptic on, an ended download logs `completion haptic played (one, finished): <identifier>` or `completion haptic played (two, failed or cancelled): <identifier>` (level 1), or `completion haptic skipped (another one played less than 0.6 s ago): <identifier>` when two downloads end together. The line before it (`finished`, `cancelled` or `dropped`, level 0) is unchanged; a `dropped` download never plays a haptic. No haptic line with the switch on means the end was never reported to the tracker.

Insula 0.4.3 (work build `-a` of 29 Nov 2026), tag `CHECK`: when the Insula switch is on, the phone has no native Island, safe mode is off and the MobileGestalt cache does not hold 2556, the startup self-check repairs it: `REPAIR islandEnabled is ON but the cache does not hold 2556 (<value>): setting the Island identity now; the Island appears after the next respring`, then the `[GESTALT]` lines of the write (original captured, breadcrumb, `cache set to 2556`) and `REPAIR done (write ok=1, cache now 2556)` (or `REPAIR FAILED ...`, which stays a warning). Tellus' Insula Status page then shows `Insula has just set up the Island identity ... Respring once more to show the Island.`; after that respring the check says `OK spoof state matches islandEnabled`.

Work build `OITI-exp-2026-11-30-a` (not released), tag `SHOTPROBE` (Log Detail Detailed): `touch /tmp/OITIScreenshotProbe.trigger` starts a 120 s capture probe (`OITIRunScreenshotCaptureProbe`, `OITIDumpTriggers.xm`). It wraps `-[_SBMainScreenScreenshotProvider captureScreenshot]`, `-[SBScreenshotManager saveScreenshotsWithCompletion:]`, `-[SBScreenshotManager _fetchEligibleScreenshotProvidersForSnapshotting]` and `-[_SBScreenshotPersistenceCoordinator saveScreenshot:withCompletion:]` at run time, only when the type encoding is a simple shape (otherwise the encoding is logged and the method is left alone), and logs `WRAP`, `ENTER`/`EXIT` (milliseconds since the trigger, thread, arguments and results by class name, the Island windows and the Island view rectangle in screen coordinates), `AFTER` (150 ms after `captureScreenshot` returned) and every notification with `screenshot` in its name. It calls the original with the same arguments and changes nothing.

Install phase recorder (batch 6 round 1, build `OITI-exp-2026-11-05-a`, level 1 or higher, read-only). `DOWNLOAD PHASE <bundle ID> t=+<seconds since tracking began>s (first reading)|CHANGED fraction=<0 to 1> installPhase=<n> installState=<n> progressState=<n> expectedFinalPhase=<n> placeholderPaused=YES|NO|? units=<done>/<total> indeterminate=<0|1> finished=<0|1> cancelled=<0|1> paused=<0|1> userInfo[phase=.. state=.. final=..] description="..." additional="..."` is written when any of installPhase, installState, the progress object's state, the expected final phase, the paused flags, the `NSProgress` flags or userInfo, or the wording of its descriptions (digits ignored) changes, so a plain percentage step is not a line. `DOWNLOAD PHASE <bundle ID> t=+...s the placeholder is no longer in the list (last fraction ..., app installed: yes|no)` is written once when the placeholder leaves the list, before the existing `left the placeholder list` line. `PHASE ... recorder exception` means a read threw (it is caught). The recorder reads instance variables and public `NSProgress` API only and never calls pause or cancel. `STACKCARDS refresh:` lines now end with `N new, N leaving, N moved, animated=<0|1>, reduce motion=<0|1>` (`animated=1` means the cards were showing when the stack changed).

Cards placement (batch 7). `STACKCARDS cards placement: island=<rect> first card=<rect> last card=<rect> screen=<size> settings: scale=<0|1> x=<n> y=<n>, custom position=<0|1> y=<n>` is written (level 1) when the Island rectangle, the cards' places or those settings change while the cards show; `WARNING: the cards leave the screen` and `WARNING: the first card overlaps the Island` are appended when true. `STACKCARDS refresh:` lines now also say `N morphing from the Island` (a copy of the demoted notice was started). A download card has no log line of its own; its state is the tracker's.

Batch 8 lines. `DOWNLOAD App Store source: <bundle> installing at N% (installPhase=.. installState=.. ...)` (level 1) is written when the App Store reports the install phase (installPhase 1, not paused) and `... no longer installing ...` when it stops; the `PHASE` recorder lines from batch 6 still show every change of phase and state. `STACKCARDS cards hidden: island rectangle found, newest on screen=<0|1> (settled=<0|1>), stable=<0|1>, landscape=<0|1>` now says whether the newest notice has been on screen for 0.30 s. `PREF preset positions migrated once: device <identifier> (<model name or "no table entry">), Fix Island Position was on|off, Fix Notification Positioning was on|off` (level 0) is written once, the first time this build starts; with a table entry and a Fix switch on, the custom position keys have been written. The `ISLAND` and `BANNER` signature lines no longer carry `fix=` or `notificationFix=`.

0.4.1 line (build `OITI-exp-0.4.1-b`). `ISLANDFRAME setFrame incoming=<rect> used=<rect> current=<rect> scale=<0|1>` (level 1, rate limited to 5 a second) is written by the `setFrame:` hook on `SBSystemApertureWindow` only when it had to move the frame to the custom position (Use Custom Position on). A line that appears right after an unlock, with an `incoming` origin that differs from `used`, is the evidence that SpringBoard re-frames the Island window itself (the reported bug where the Island goes back behind the notch after a lock and unlock, see `OVERVIEW.md`). No line after an unlock while the bug still shows means the frame is not being reset through `setFrame:`, and the cause is somewhere else (`setCenter:`, the layer position or a recreated window). At level 0 nothing is written. Settings > Insula > Diagnostics > Copy Report to Clipboard lists `ISLANDFRAME` lines among its key lines (with `SESSION`, `SAFE`, `GUARD`, `STATUSBAR`, `GESTALT`), so a user only has to set Log Detail to Detailed, reproduce the bug and paste the report.

0.4.1 batch 2 (build `OITI-exp-0.4.1-c`): the startup self-check now also writes its result to `/var/mobile/Library/Preferences/OITISelfCheck.plist` (`time`, `result` = `ok`, `warn` or `unknown`, `issues` = short plain-language lines, `build`). The log lines (`CHECK ...`) stay the full record; the plist is only for Tellus' Insula Status page, and the package's `postinst` removes it on install. A log line `CHECK could not write the self-check result file` means the write failed (the page then says the check has not run). The bridge action `recoveryState` now answers with `OITIBuildStatusSnapshot()`: the old `safeMode` and `elementsOff` plus `islandEnabled`, `appleMode`, `hooksInstalled`, `build`, `guard` (`enabled`, `launches`, `maxLaunches`, `windowSeconds`) and `selfCheck`. No new log lines.

0.4.1 batch 3 (builds `-d` to `-g`, level 1): tag `ISLANDTOUCH`. `touch began at <p> window=<class> view=<class> taps=N` for every touch that begins in the top-centre band (y under 60 pt, within 90 pt of the screen's middle; rate limited, 5 a second), written from a `UIApplication sendEvent:` hook that calls the original first. It shows which window SpringBoard gave the touch to: `UIStatusBarWindow` or `SBMainSwitcherWindow` with a status bar view means the status bar took it (the idle Island); `SBSystemApertureWindow` means an Island element took it. With Double Tap Opens Tellus on, a second tap (`taps=2`) is followed by either `double tap accepted: opening com.wilburt.tellus` (and the usual `ELEMENT open app com.wilburt.tellus via ... -> 1|0` line) or `double tap rejected: <reason>` with one of: the touch was not taken by the status bar (window ..., view ...), safe mode, Apple Mode, Insula is off, debounced (opened less than a second ago), device is locked, lock state not available, Insula is showing an element. Nothing is written when the switch is off and Log Detail is below 1. From the 0.4.1 candidate on, the `_UISystemGestureWindow` copy of a touch (it appears first, with `view=no view`) only logs its `touch began` line and no `rejected` line. (Builds `-d` and `-e` logged `hitTest`, `recognizer offered a touch` and `DOUBLE TAP recognized` lines from a recognizer on `SBSystemApertureWindow`; that approach was dropped.)

0.4.2 probe (work builds `-a` to `-e` only, REMOVED in the release; kept here as the record of what the logs of those builds contain), level 1; log only): tag `ISLANDPROBE`. Lines for touches that BEGIN in the top 170 points of the screen (the real touch only, not the `_UISystemGestureWindow` copy; rate limited, 12 a second), from the same `UIApplication sendEvent:` observer as `ISLANDTOUCH`. A first tap gives `tap1 at <p> window=<class> view=<class>`; the second tap of a double tap gives the full line: `tap2 at <p> taps=N window=<class> view=<class> chain=[view < superview < ...] inBand=0|1 | islandWindow frame=<rect> center=<pt> a=<scale x> d=<scale y> pill=<rect> inPill=0|1 (or pill=not drawn) | customPos=.. x=.. y=.. customScale=.. sx=.. sy=.. size=<w>x<h> apple=.. dtOpensTellus=.. lock=unlocked|<reason> notices=<n> download=0|1`. `inBand` says whether the shipped fixed band would have matched; `inPill` whether the point is within 10 points of the Island's drawn pill (the pill is only found when the Island draws one). The probe reads and decides nothing; the double tap behaviour is unchanged. `grep ISLANDPROBE /tmp/OITIDebug.log`.

0.4.2 build `-c`, tag `ISLANDTOUCH` (level 1): `touch began at <p> window=<class> view=<class> taps=N (zone centre x <x>, half width <w> (fixed band|follows the Island))` for touches in the top 60 points inside the zone, then for the second tap of a double tap either `double tap accepted via the status bar (<zone>): opening com.wilburt.tellus` or `double tap rejected: <reason>` (`the touch was not taken by the status bar (window ..., view ...)` (since build `-d` any view with a `UIStatusBar_Modern` ancestor counts as the status bar), safe mode, Apple Mode, Insula is off, debounced, a lock reason, `Insula is showing an element`). The zone note says whether the zone is the fixed band or follows the Island window's centre. A double tap with no decision line was not in the zone or never reached a handler: compare with the `ISLANDPROBE` `tap2` line (window, view, pill rectangle, settings).

### OITI install progress dump (INSTALL, build `OITI-exp-2026-10-24-c`; `-b` and `-c` ran on the device for an App Store download; update and TestFlight not run yet)

Download Progress stage 2, step 1: a read-only look at what SpringBoard exposes about an install that is running (App Store download, later an update and a TestFlight install). It exists to answer one question before any source is written: is there an `NSProgress` with real byte counts, or only a fraction? Nothing is hooked, nothing is written, and nothing on screen changes. Apple Mode does not switch it off (like the other dumps it is a diagnostic, not a customization). It also works in safe mode.

Gating: it runs only on request and only at `DiagnosticsLevel` 1 or higher. At level 0 no timer exists for it, and a request through the Darwin notification just logs `install dump request ignored: DiagnosticsLevel is 0`. The trigger file is detected by modification time (never deleted, never re-run at boot), so a crash while dumping cannot loop.

What it calls. By default no method on a private object, apart from a few explicit accessors: the shared controller instances, `iconManager`, `iconModel`, `icon`, identifier getters (`bundleIdentifier`, `displayName`, ...) and a fixed list of collection getters (`allApplications`, `allBundleIdentifiers`, `allPlaceholders`, `placeholders`, `leafIcons`, ...). Everything else is read from instance variables (plain memory reads of progress-related ivars, following objects whose class name mentions progress, install, download or placeholder up to two levels) and from the public `NSProgress` API. The `METHODS` lines list the matching method names of each described class without calling them. Reason: build `-a` called getters chosen by name and crashed SpringBoard: `-[FBSApplicationPlaceholderProgress _queue_updateFromProgress]` matched the filter and asserts that it runs on its own queue (`BSDispatchQueueAssert`, `EXC_BREAKPOINT`). A name filter cannot tell an action from a getter on private classes. `InstallDumpCallGetters` (default NO) additionally calls zero-argument getters that the class declares as `@property` getters and that pass the name checks; use it only for a second pass. Every class and selector is found by name at run time; the class names in the code and in `OVERVIEW.md` are guesses and the output says which exist. An `NSProgress` is always described in full.

Each run is a snapshot followed by compact samples (default 6, every 2 s) so you can see whether values move. Lines carry the tag `INSTALL` and a phase in brackets: `[snapshot]` or `[sample 3/6 +6s]`.

| Line | Meaning |
| --- | --- |
| `=== BEGIN #n ... ===` / `=== END #n ===` | One run, with build, OS, machine, sample settings and `callGetters=0` or `1`. Several runs in one log are separated by your `MARK` lines. |
| `CLASSES` | Written by the first run after a respring only (later runs say so). Loaded classes whose names mention placeholder, install, download or a progress view (SB, IX, MI, FBS and AS names first; UIKit, Foundation and CoreAnimation names skipped), with superclass and image. At most 120. |
| `CLASSPROBE` | Also first run after a respring only. The guessed classes (`SBApplicationPlaceholder`, `SBHProxiedApplicationPlaceholder`, `SBApplicationPlaceholderProxy`, `SBApplicationPlaceholderController`, `SBApplicationController`, `SBApplication`, `SBIconController`, `SBHIconManager`, `SBIconModel`, `SBLeafIcon`, `SBApplicationIcon`, `SBIconView`, `SBIconProgressView`, `IXAppInstallCoordinator`, `IXPlaceholder`, `FBSApplicationPlaceholder`): `not loaded in this process`, or present with chain and image, plus their own methods that mention progress, install, download, placeholder, fraction, percent, byte, pause, update, status or phase, with type encodings (at most 30 per class and kind). |
| `CONTROLLERS`, `SOURCE`, `ITEMS` | Which shared controllers were found, which collection getters answered (applications, placeholders by display ID, bundle identifiers, leaf icons) and how many objects of which class they hold. |
| `CANDIDATE` | An app, placeholder or icon that is a placeholder class or has a progress-like instance variable that is non-zero or non-nil (`active=[ivar ...]`). At most 12. Followed by `OBJECT`, `METHODS` (method names, not called; `(p)` marks declared properties), `IVAR` (instance variable values) and, only with `InstallDumpCallGetters`, `GET` lines for it. |
| `PROGRESSICON` | Build `-c`: for each progress view, the icon view that owns it, its icon, the icon's `progressPercent`, `progressState` and `isProgressPaused` accessors and its `applicationPlaceholder`, followed by ivar descriptions of the icon and the placeholder (up to three levels, so an `NSProgress` held by the placeholder's progress object shows as a `PROGRESS` line). |
| `VIEWS`, `PROGRESSVIEW`, `ICONVIEW` | The Home Screen view walk (all windows): how many views were visited, progress-looking views with their ancestry and frame, and icon views whose icon or view reports progress or is a placeholder. If no icon views exist the `HINT` line says to open the Home Screen page that shows the installing icon. |
| `PROGRESS ... NSProgress@...` | An `NSProgress` found anywhere above: `fraction`, `completed`, `total`, `indeterminate`, `paused`, `cancelled`, `finished`, kind, `fileOperationKind`, `throughput`, `eta`, file counts, `fileURL`, descriptions and `userInfo`, then a units guess (`BYTES`, percentage, bare fraction, unclear). |
| `IVAR ... = ` (or `GET ... = ` with `InstallDumpCallGetters`) with a progress, fraction or percent name | A numeric progress value that is not an `NSProgress`. Every one is also collected for the verdict as a `FRACTION` finding. |
| `VERDICT` | End of the snapshot: every `NSProgress` found, up to ten fraction-like values, and how to read them. |
| `SUMMARY` | End of each sample: how many `NSProgress` objects and fraction values were found. |
| `ERROR`, `(output budget used up ...)` | An exception that was caught, or the describe budget (240 lines for the snapshot, 40 per sample) was reached. |

Reading it: an `NSProgress` whose total is large and whose `completed` grows between samples is real bytes (sizes and speed are possible). A total of 100, or only `FRACTION` lines, means a fraction only (percent and bar work, sizes would show `?`). Nothing at all means the install was not visible to the dump (icon not on the visible Home Screen page, nothing downloading, or the object is not where the dump looks); `CLASSPROBE` and `CLASSES` then say what to query next with `/tmp/OITIClassQuery.txt`.

Output is bounded (typically a few hundred lines for a snapshot and about 1,300 at the very most, under the logger's 4000-line backlog). The `CANDIDATE`, `ICONVIEW` and `ITEMS` lines can contain the name and bundle identifier of the app being installed and of other apps on the Home Screen page; read them before sharing a log. Steps and commands: `COMMANDS.md`, section 17.

### OITI Island Notifications and Startup Animation (NOTIF, ELEMENT and HELLO, 0.2.0)

Two tags cover the feature. `NOTIF` is the banner hook and the stock banner. `ELEMENT` is the Island element's life. At level 0 only the install lines and failures are written (so a bug report always has them); everything else needs level 1.

Level 0:

- `NOTIF banner hook installed on -[SBNotificationBannerDestination postNotificationRequest:] (encoding v24@0:8@16)`, or `NOTIF banner hook NOT installed ...` followed by `CANDIDATES` lines listing the related methods (the selector differs between iOS versions).
- `ELEMENT promotion guard installed ...`, or `... NOT installed` with the reason.
- Failures: `no SAUISystemApertureManager seen yet`, `missing class`, `creation failed`, `exception while creating/registering the element`, `could not dismiss the element`, `could not open <bundle>`, `GESTURES: no host view found`, `element creation is off until the next respring`.
- `ELEMENT GUARD caught <exception>: <reason>` with the first ten stack symbols, `GUARD element` and `GUARD parts` lines for every registered element, and `dismissed element ...`. This is the promotion guard doing its job: an exception inside `-[SAUISystemApertureManager _reevaluatePromotedElements]` while one of OITI's elements was live. After 5 catches in one SpringBoard session, element creation stays off until a respring.
- `ELEMENT RECOVERY ...` (level 0, build `OITI-exp-2026-10-21-c`, tested on-device): cross-launch crash recovery. While any OITI Island element (a notice or the startup Hello) is live, `/var/mobile/Library/Preferences/OITILiveElement.plist` exists (time, pid, reason, build); it is written just before the element is registered and deleted when the last one leaves, or when the promotion guard catches an exception. At launch, `RECOVERY the previous SpringBoard ended while an OITI Island element was live (...)` means the file was left behind: a crash, or a respring from somewhere other than OITI's own settings. That launch keeps Island notifications and the startup animation off for 120 s; each suppressed notice logs `RECOVERY: notification is not shown as an Island element (N s left); the stock banner is used`, and `RECOVERY window is over` marks the end. `RECOVERY not needed: SpringBoard was restarted from OITI's settings ...` means the respring was requested from OITI's Respring button (the loop-guard intent marker), so nothing is suppressed. Nothing else in OITI is affected.
- `ELEMENT STUB identifier was sent -<selector>`: Apple asked OITI's identifier object for something other than `elementIdentifier` / `clientIdentifier`. Once per selector per launch.

Level 1 adds:

- `NOTIF banner request <request> bundle=... app=... title=... message=... (feature on|off)`: one line per banner, with the title and message cut to 40 and 60 characters. **These lines contain notification text; look before sharing a log.** `DUMP TREE` lines (level 1, about 1.3 s after a notice registers) can contain label text from the notice too (`text="..."`). Copy Report never includes DUMP lines and replaces the title and message of `banner request` lines, so share the report, not the raw log.
- `NOTIF stock banner window restored after N s`, `NOTIF haptic played`. `ELEMENT tap: no matching stock banner (found N), using the fallback` (level 1): the tap found no live stock banner for that notice, usually an older card, so the notice is opened another way. `PREF CHANGED <key>: <old> -> <new>` (level 1, several changes are joined by a comma) is written when a setting changes. `STACKCARDS window created: scene=<class> level=<n>` (level 1) is written once, when the cards window is made; `SBSystemApertureWindowScene` and, after a respring, `SBSystemApertureCurtainWindowScene` were seen on the iPhone 8 Plus.
- `HELLO startup prototype presented`, `suppressed by five-minute cooldown`, `activity observed before prototype presentation`, `promoted startup animation ahead of charging activity`, and `yielding startup card`: startup eligibility and handoff events. `HELLO video playback started`, then `HELLO video reached end; holding the last frame 0.25 s before removing the startup element` (the number is `kOITIStartupHelloEndHold`; build `OITI-exp-2026-11-03-a` had 0.5 and one decimal), then that long later `STACK removed ... reason=video-finished`; `HELLO video playback failed; ...` removes the element at once (`reason=video-failed`). A tap on the Hello logs `ELEMENT TAP on the startup animation (<bundle>) seen by <view>` then `open url prefs:root=Insula via openURL:options:completionHandler:` and `STACK removed ... reason=tap` (build `OITI-exp-2026-11-03-b`). The prototype is controlled by `IslandStartupHelloEnabled` (default off); its persistent cooldown timestamp is `IslandStartupHelloLastPlayedAt`.
- `ELEMENT registered <identifier> (<reason>) registrar=... registration=... duration=...`, `STACK layout ...` (compact/expanded mode plus alert/activity behavior), `STACK full ... evicting oldest ...`, and `STACK removed ... remaining=N`. The older notices are cards of their own below the Island (tag `STACKCARDS`, below). Expiration restarts on promotion, and on demotion in Expanded and Wide; in Compact style all items use compact mode and a demoted item keeps its original timer. The Experimental Notification Stack toggle in Settings > Insula > Notifications disables multi-item stacking and replaces the previous notice when a new one arrives. Turning stacking off while notices are visible retains the newest and clears older items. These lines show stack transitions and per-item expiration/dismissal.
- `ELEMENT VIEWS element / parts / leading / trailing / primary / secondary` 0.9 s after registering: where each view ended up (frame, frame in window, hidden, alpha, window, superview chain).
- `ELEMENT CORNERS leading chain` (corner radius, mask and size of every ancestor) and `CORNERS applied +N` when `IslandNotificationsCornerExtra` is set.
- `ELEMENT GESTURES attached to SAUIElementView and SBSystemApertureWindow`, `TOUCH began (element|window) hit=<class> at <point>` (where a touch landed), `TAP on the notification element ... seen by <view>`, `tap ran -_executeDefaultAction: on NCNotificationShortLookViewController` (the normal case), `tap: no matching stock banner (found N), using the fallback`, then `open url ...` or `open app <bundle> via ... -> 1`, and `SWIPE up ...`. With Dismiss When Tapped on (`NotificationTapDismisses`, default off; shown in the `PREF` snapshot as the effective value), a tap on a notification notice also logs `TAP dismisses the notification element (Notification Tap Dismisses is on)` and, 0.25 s later, `STACK removed ... reason=tap`. The stack cards (build `OITI-exp-2026-11-03-c`; the only stack look since `-d`) log under tag `STACKCARDS`: at level 1 `window created: scene=... level=...`, `refresh: N older notices as cards (stack of M)`, and, only when the decision changes, `cards shown: N under island {{x, y}, {w, h}}`, `cards hidden: island rectangle found|NOT found, newest on screen=0|1, stable=0|1, landscape=0|1` and `cards removed (<why>)`; at level 2 the probe lines `island rectangle probe: containers=[...] chosen=...` (every `SBSystemApertureContainerView` rectangle found in screen coordinates and the one used) and `island rectangle changed to ... (was ...)`. (Build `OITI-exp-2026-11-03-c` also logged `STACK separate-cards` / `STACK older notices drawn outside the Island`; since `-d` there is no in-card look and no such line.) Taps on a card log the usual `ELEMENT TAP on the notification element ...` lines (seen by the card view), and a swipe logs `STACK removed ... reason=swipe`.
- The **diagnostic hooks** (only installed at level 1, so they cost nothing at level 0): `REAL element ...` and `REAL parts ...` for Apple's own elements (identifiers, layout modes, which views each has), `PROBE <role> = <class>` followed by that class's methods (`CLASSQ` lines), `TRACE ...` (what Apple asks OITI's element: `respondsToSelector:`, `conformsToProtocol:`, `isKindOfClass:`, accessors), `VCFOR element=... creating=N -> class|nil` (the manager's view controller lookup), `VCINIT provider=... -> ...`, and `AUTH in=[...] previous=[...] out=[...]` (the authority's ordering).

Developer tools (level 1):

| Item | What it does |
| --- | --- |
| `touch /tmp/OITIPoC.trigger` | Shows a test notification element (app icon, title, message) without a real notification. |
| `/tmp/OITIPoCSample.txt` | Optional text for that test element: title, message, bundle id, subtitle, one per line (empty lines are skipped). Remove it afterwards. |
| `IslandNotificationsHelloOnBoot` | If set to 1, shows the test element 10 s after every launch (default 0). |
| `IslandNotificationsDevLayout` | Forces a layout variant (1 compact, 3 min 1 / preferred 2 / max 3, 4 charging-like, 5 expanded, 6 wide), ignoring the Style picker. |
| `IslandNotificationsPoCRegistrar` | 0 registers through `SBSystemApertureController` (default), 1 through the SAUI manager (the old way; fails). |

Commands and the reporting recipe for testers: `COMMANDS.md`, section 13.

Release candidate lines (v0.3.0, level 1 unless stated). `STACKCARDS island rectangle rejected: <rect> (width|height|y ...) ...; limits width <a>-<b> height <c>-<d> <y rule>; scale=<0|1> sx=<n> sy=<n>` is written once per change when the Island has container rectangles but none passed the plausibility test (the cards stay hidden, nothing is guessed); it names the failed limit of each rectangle, and the limits follow Use Custom Scale (`y: bottom edge on screen` while the scale differs from 1, `origin y -5 to <n>` otherwise). Before this line the log only said `island rectangle NOT found`. At level 2 the `island rectangle changed to ...` line ends with `- drift while showing, gate stays open` when a step of up to 12 pt (times the larger scale factor while Custom Scale is on) was followed while the cards were showing. `tools/cards_matrix.sh` ends with three blink checks that print `RESULT <name>: no blink` or `BLINK (hidden again after showing: n)`. The build tags of the release are `OITI-0.3.0` (log header, breadcrumb files) and `OITIPrefs-0.3.0` (Settings log); `DiagnosticsLevel` is 0 unless set (OITI reads it with default 0; `OITLogger` starts at 0).

0.3.1 lines. `STACKCARDS cards held under the last settled rectangle <rect>: newest settled=<0|1>, stable=<0|1>` (level 1) is written when cards that are already showing stay up while a new notice settles (the hold, see `LEARNINGS.md`); it is followed by `cards shown: ...` again when the notice has settled. A `cards hidden` line while cards were showing now means the hold ended (the newest left the screen, the Island rectangle was not found, or 1.2 s passed). `tools/cards_matrix.sh` blink checks print `RESULT <name>: no blink (...)` when no `cards hidden` line follows the fourth notice. Build tags: `OITI-0.3.1`, `OITIPrefs-0.3.1`.

Browser downloads and research (0.3.5). The Arc source writes the lines `source on|off (SpringBoard's "Show Arc Downloads" state)` and `source: sent running|finished|cancelled for download <ptr> (serial n, v/10000)` to the research log (only when `OITIBrowserDump.enable` exists); SpringBoard writes `DOWNLOAD browser source on|off` and, at level 1, `DOWNLOAD browser source: browser.<pid>.<serial> status=<1 running|2 finished|3 cancelled> <percent>%`, `... replaces ...` and `... process <pid> is gone, ending ... as cancelled` (a dead browser) to `/tmp/OITIDebug.log`. The message format is in `Browser/OITIBrowserProtocol.h`; `tools/browser_protocol_test.c` checks it on the PC. Not part of `DiagnosticsLevel`: it is switched on per browser by the file `OITIBrowserDump.enable` in that app's own Library folder (Arc Search `company.thebrowser.ArcMobile2`, Safari `com.apple.mobilesafari`; no other app is touched) and writes `OITIBrowser.log` next to it, because an app cannot write `/tmp` (batch 1 and 2 used the tmp folder; iOS may purge it, and the enable file vanished). `tools/browser_research.sh` (run on the phone) does every phone-side step. Tag `BROWSER`. Lines: `browser research dump is on in <bundle>`; `WKDownload -setDelegate: hook installed (<when>)` or `WKDownload class is not loaded (<when>)`; batch 2 adds `WKDownload -cancel: hook installed` and `WKWebView -resumeDownloadFromResumeData:completionHandler: hook installed` (or "does not answer ... (no hook)"); `WKDownload <ptr> seen (setDelegate:): delegate=<class> responds[...] progress=<class> host=<host> extension=<ext>` (the host only, never the full URL); `WKDownload <ptr> progress: fraction=... units=done/total finished= cancelled= paused=` when the public NSProgress changes by 1 percent or a flag changes (units total -1 means not known yet); `WKDownload <ptr> released`; `WKDownload <ptr> cancel: called (...)` and `WKWebView resumeDownloadFromResumeData: called (resume data n bytes, ...)` (batch 2); `channel test #n sent: libnotify register_check=<n> set_state=<n> post=<n>` (0 = ok). The batch 1 census is gone (it stopped Arc twice). SpringBoard answers at level 1 in `/tmp/OITIDebug.log` with `BROWSER channel test: the plain Darwin notification ... arrived` and `... the libnotify notification ... arrived` (state value `0xA5......` in the low 32 bits and the browser's pid in the high 32 bits). Post `com.wilburt.oiti/BrowserDump` (`notifyutil -p`) to run the channel test. Procedure: `COMMANDS.md`, section 23.

Diagnostics page and report (0.3.6 batch 3). Settings > Insula > Diagnostics: **Copy Report to Clipboard**, **Share Full Report**, **Log Detail** (Normal = `DiagnosticsLevel` 0, Detailed = 1; the key is the same one `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1` sets; 2 is not offered) and **Clear Log Files** (`/tmp/OITIDebug.log`, `.1` and `/tmp/OITIPrefsDebug.log`). The report is built in the Settings process when a button is tapped; it reads, it changes nothing. Sections: `== Device ==` (machine and marketing name from the device table, iOS version and build, native screen size and scale, the Settings bundle's path, which shows the jailbreak layout), `== Insula ==` (version, the newest SpringBoard `[SESSION] START build=` line, Log Detail, `ArtworkDeviceSubType` from the MobileGestalt cache, the native provider record), `== Settings ==` (every stored value of `com.wilburt.oiti.prefs`, 120 characters at most per value; a setting that is not listed is at its default), then the tweak log and the Settings log. Log lines tagged INSTALL, DUMP or CLASSQ are never included. Removed from every line: the title and message of `banner request` lines (written at level 1) and the file name of `file name for` lines (level 1), replaced by `(removed from the report)`. Nothing else is redacted, so the page tells the person to read the report before posting it. `DiagnosticsLevel` stays 0 by default (decision of 14 Nov 2026; level 1 runs the trigger-file poll and the automatic dump and writes notification text). The level applies at once (no respring): the picker posts `com.wilburt.oiti/PrefsChanged`, and every `preferencesChanged()` re-reads it; only the diagnostic hooks (`OITIInstallDiagnosticHooks`, installed once at launch when the level is 1 or more), the automatic report and baseline dump 4 seconds after SpringBoard starts, and the hello-on-boot element need a respring. **Run Status Bar Check** (0.3.6 batch 4) posts the Darwin notification `com.wilburt.oiti/Dump` (the same request as `notifyutil -p com.wilburt.oiti/Dump`), so the STATUSBAR report can be written at any time while Log Detail is Detailed. The report has an `== Environment checks ==` section (iOS version against 16, the jailbreak layout guessed from the Settings bundle path, whether the UIKit class and method the status bar fix hooks exist, the provider classes present, a `UIStatusBarVisualProviderClassName` override); it is computed in the Settings app, whose UIKit is the same as SpringBoard's.

Browser downloads, 0.3.6 batch 2 (build `OITI-exp-0.3.6-b`). Browser side (Arc, Chrome; research log only if `OITIBrowserDump.enable` exists): `source: sent running|finished|cancelled for download <ptr> (serial <n>, <n>/10000, name <name|none>)`, `source: name published (serial <n>, <n> of <m> bytes, <k> failures)`, `source: the pid ... or the browser ID ... cannot be encoded; nothing is sent ...`, `destination hook installed on <class>`. SpringBoard (`DOWNLOAD`): level 0: `started browser.<pid>.<serial> (browser download, file name not logged), percentage only` and the `progress element up for` / `progress pill up for` lines with the same placeholder (the file name is never in the default log); level 1: `browser source: name tokens registered (<k> failures)`, `browser source: browser.<pid>.<serial> (<Arc|Chrome>) status=<n> <p>% name flag <0|1>`, `browser source: file name for <id>: <name | not available (will try again)>` (this line contains the file name), `browser source: ignored state 0x... (not a version 2 download message)` (also what an old Arc process's messages look like). Safari probe (research log, Safari only): `Safari probe: installing (<when>)`, `Safari probe: class <name>: <n> instance methods (first <m>): ...` and `... instance variables ...` for `_SFDownload`, `_SFDownloadManager` and `_SFDownloadDispatcher`, `Safari probe: -[<class> <selector>] hooked (encoding ...)` or `... has another shape (encoding ...); no hook` or `... does not exist`, and per call `Safari probe: -[<class> <selector>] receiver=<ptr> arg=...` plus, for `_SFDownload` receivers, `[filename=... estimatedProgress=... bytesLoaded=... progress=...]`; the write-progress selector is logged about once a second.

Safari source, 0.3.7 batch 1 (build `OITI-exp-0.3.7-a`). Browser side (Safari; the `Safari source:` lines go to the research log only if `OITIBrowserDump.enable` exists in Safari's Library folder, the source itself needs only the switch): `Safari source: download <n> begun (<start|destination, no start seen|write, no start seen>; serial <n>; object <ptr>)`, `Safari source: file name <name>`, `Safari source: the download ended (finished|cancelled|failed, shown as cancelled|process crash, shown as cancelled)`, `Safari source: sent running|finished|cancelled for download <n> (serial <n>, <n>/10000, name <name|none>)`, `Safari source: download <n> ended as cancelled before anything was shown; nothing is sent`, `Safari source: the pid ... or the browser ID ... cannot be encoded; nothing is sent`, `Safari source: download hidden (Private Browsing: the data store is not persistent|cannot tell whether it is private (<reason>), hidden to be safe; <start|destination, no start seen|write, no start seen>; object <ptr>)` (0.3.7 batch 3; the file name of a hidden download is never logged). The probe lines (`Safari probe: -[<class> <selector>] ...`) now end in `main=<0|1>` (whether the call came on the main thread), the write line also carries `arg=<class> <pointer>`, the hook lines end in `, source` on `_SFDownloadDispatcher`, and each start is followed by `Safari probe: _WKDownload <ptr> originatingWebView -> webView=<class> store=<class> persistent=<0|1>` (Private Browsing research: `persistent=0` would mean a private tab; `does not answer originatingWebView` means the property is not there). Log-only selectors: `startDownloadFromWebView:URL:` and `downloadFromWKDownload:userInitiatedAction:` on the dispatcher. SpringBoard writes the usual `browser source:` lines (level 1) with the app name `Safari`. `tools/safari_source_model.py` is the PC model of the record and publish logic.

Browser research, 0.3.6 batch 1 (build `OITI-exp-0.3.6-a`). Browser research log (Arc, Safari, Chrome; only with `OITIBrowserDump.enable`): `census (<when>) image <path>: <n> classes, <m> with "download": <names>` (one per image that has any; `<when>` is `8 s after launch` or `channel test`), `census (<when>) summary: ...`, `census (<when>) class <name> (super <name>): <n> instance methods; related: <selectors>`, `census (<when>) done`; `destination hook installed on <delegate class> (encoding ...)` or `destination hook: <class> does not implement the destination method (no hook)`; per download `WKDownload <ptr> destination: suggestedFilename=<name> (<n> chars, <n> UTF-8 bytes) response.suggestedFilename=<name> mime=<type> expectedContentLength=<n> urlLastComponent=<name>`; the `seen (setDelegate:)` line now ends with `lastComponent=<name>`; `name test: <n> of <m> bytes packed in 8 chunk states (<k> failures)`. The log contains the file names of the test downloads. SpringBoard (`BROWSER`, level 1): `name test: pid <pid> serial <n>: read failures=<k> header=0x<hex> length=<n> valid UTF-8=<0|1> name=<text>`. None of this is part of `DiagnosticsLevel`.

Island content research, round 1 (2 Dec 2026, build `OITI-exp-2026-12-02-a`; log only; **DiagnosticsLevel 2 only**, set with `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 2` and a respring; the Settings picker offers only Normal and Detailed, so set it back with `-int 1` afterwards). Code: `OITI/Diagnostics/OITIContentResearch.xm`; tag `CONTENT`. Lines: `hook registerElement: installed on SAUISystemApertureManager`, `hook -<invalidate method> installed on SAUIElementAssertion` (one per method; `... NOT installed: unsupported shape` lists the encoding), `hook promotion order installed ...` and `notification probe installed ...` (each says NOT installed with the reason when the method or its encoding is not the expected one); `REGISTER <identifier> class=<c> client=<id> layout pref=<n> min=<n> max=<n> alert=<Y|N|?> indicator=<..> activity=<..> alertDurationMethod=<yes|no> ours=<0|1> assertion=<class> live=[<identifiers, oldest first>]` for every element that is registered, Apple's and OITI's (the identifier is the stable name: Apple's class names can be random); `REMOVE <identifier> class=<c> via -<selector> args=[...] lived=<s> ours=<0|1> live=[...]` for every call of an `invalidate*` method of `SAUIElementAssertion` (`REMOVE (not tracked ...)` when the registration was not seen or a nested invalidate call already removed it); `ORDER [<identifiers>] (candidates [...])` whenever the promotion order of `SBSystemApertureElementAuthority` changes (the level 1 `AUTH` line only exists while an OITI notice is live); `NOTE <notification name> object=<class> keys=[...]` for in-process notifications whose name mentions Bluetooth, AirPods, headphones, route, hotspot, tethering, battery, power source, low power, charging, charger or headset (at most 4 a second per name; names, the posting object's class and userInfo keys only, never values; Darwin notifications are not observed); `methods <Class> (<n> of <m> own instance methods match)` followed by `methods <Class>: name{encoding} ...` about 6 s after launch, one class every 1.5 s (the aperture classes, methods whose names mention register, invalidate, remove, dismiss, promote, assertion, alert or behavior). The log's own `+<seconds>` column gives the time since launch. No notification text is logged.

Island content research, round 1b (2 Dec 2026, build `OITI-exp-2026-12-02-b`; same level 2 switch as round 1). `NOTE` now matches only `BluetoothDeviceConnectSuccessNotification`, `BluetoothDeviceDisconnectSuccessNotification`, `BluetoothAccessoryInEarStatusNotification`, `SBBluetoothConnectionChangedNotification`, `UIDeviceBatteryStateDidChangeNotification`, `AVAudioSessionRouteChangeNotification` and names containing Hotspot, tethering, LowPower, BatterySaver, LowBattery or PowerAlert (round 1 matched about 3,500 lines in two hours). New lines: `hook -[<Class> <selector>] installed` or `NOT installed: ... (wanted <encoding>)` for the traced private methods of `SAUISystemApertureManager` and `SBSystemAperturePresentableManager`; `CALL -[<Class> <selector>] args=[...] live=[...]` for each call of those (arguments named `element(<id>)`, `assertion(<id>)`, strings in quotes; at most 6 a second per method); `ALERTDURATION <s>s host=<class> element=<..>` for the value of `alertingDurationForHost:` (at most 3 a second); `AUTO ready: ...` at launch; `AUTO rule '<rule>' matched <element> (client <id>): test notice in <n> ms` and `AUTO firing the test notice now ...`; `AUTO arm file not understood ...`. The arm file `/tmp/OITIContentAuto.arm` holds one line `<rule> <delay in ms>` (rules `charging`, `airpods` (client `com.apple.BluetoothUIService`), `timer`, `nowplaying`, `hotspot`, `activity`, `any`; delay 0 to 10000, default 1000). When the next matching Apple element registers, the developer test notice (`OITIRunPoCElement`; its text comes from `/tmp/OITIPoCSample.txt` if that file exists) is shown after the delay, once per write of the file. A file that already existed at launch does nothing; a file owned by root works (the modification time is remembered, the file is never deleted).

0.3.5 build tags: `OITI-0.3.5` (the release; the DEBUG build of the same commit has the same tag, tell them apart with `dpkg -s com.wilburt.oiti | grep Version`: the DEBUG version ends in `+debug`) and `OITIPrefs-0.3.5`.

### Tellus app: updater, download and install (0.4.0)

Tellus has no log file of its own. What it knows is on screen, and the helper's output is kept in the row's **Details** while the screen is open (it is copyable). Read it with this table:

| Where | What you see | Meaning |
| --- | --- | --- |
| Check for Updates | `No internet connection`, `GitHub did not respond in time` | Network. Try again. |
| Check for Updates | `GitHub is limiting requests from this network` | GitHub's 60 requests an hour per address is used up. Wait, or use another network. |
| Check for Updates | `No published release was found` | The repository has no release (or no pre-release when that switch is on). |
| Check for Updates | `GitHub's release information could not be read` | Malformed answer. Report it with the time. |
| Download | `...does not match its checksum`, `...not the size the release lists`, `...not a Debian package` | The file was discarded. Try again; if it repeats the release may be wrong. |
| Download | `GitHub's digest and the release's checksum list disagree` | The release's `SHA256SUMS` was made from a different run than the attached `.deb` files. Nothing was downloaded. |
| Download | `This release has no checksum for the package` | Neither GitHub's digest nor `SHA256SUMS` is there, so nothing is installed. |
| Download | `The package could not be saved: no writable folder (...)` | Tellus lost its entitlements (see `LEARNINGS.md`, "The Tellus app"). Reinstall the package. |
| Install | `The installer could not be started (...)` | The persona spawn failed: check `ls -l /var/jb/usr/libexec/tellus-helper` and the entitlements. |
| Install | `ERROR: ...` lines in Details, with a code | The helper's exit codes are in `LEARNINGS.md`; 18 and 20 mean the file or the checksum is wrong, 30 means `dpkg` failed (its own message is just above). |
| Install | `dpkg: error: dpkg frontend lock is locked by another process` | Sileo, Zebra or another `dpkg` is running. Close it and try again. |
| Install | `still running` | The install went past five minutes. It was not stopped; check `dpkg -s <package>` before trying again. |

On the phone (zsh, as root over SSH):

```
ls -l /var/jb/usr/libexec/tellus-helper
/var/jb/usr/libexec/tellus-helper --probe
ls -l /var/mobile/Library/Caches/TellusUpdates /var/jb/var/tmp/tellus-install
dpkg -s com.wilburt.tellus | grep -E 'Status|Version'
```

The helper should be `-rwxr-xr-x` owned by root (no `s` bit). `--probe` run as root prints `uid=0 euid=0`; run as `mobile` it prints `uid=501`. A signing-capable helper also prints `trusted signing keys: 2`. A verified download waits in `TellusUpdates` until it is installed or Tellus is removed; the helper's private copy in `tellus-install` should not outlive an install. Off the phone, `sh tools/tellus_helper_test.sh` (as root, needs `dpkg`, `dpkg-deb` and OpenSSL 3) checks every refusal path of the helper.
