# Insula device support and measurement

What the device table (`OITI/OITIDeviceProfiles.h`) does, which devices have an entry, what is verified and what is not,
and how a row is added. Nothing in this file claims a measurement that has not been made.

## 1. What the table does (read from the code, v0.3.0)

`OITICurrentProfile()` looks the device's machine identifier up in the table. Since 0.3.0 the Fix Island Position and Fix
Notification Positioning switches are gone (their history is in `OVERVIEW.md`); the table now has three jobs:

| Job | Where | Without an entry |
|---|---|---|
| One-time migration: a Fix switch that was on becomes the same custom position, once, on the first launch of 0.3.0 | `OITIMigratePresetPositions` in `Shared/OITIPreferences.xm` | nothing is changed (the old switch did nothing without an entry) |
| Status Bar Layout **Automatic** | `StatusBar/OITIStatusBarProvider.xm` | stays idle (the manual layouts still work) |
| Size of the custom notification banner (Use Custom Notification Position) | `OITIBannerFrame` in `IslandSize/OITIIslandHooks.xm` | the system's own banner size is kept |

The migration is deleted in a later release; the other two jobs stay. Everything else is device independent in the code: Enable
Dynamic Island, custom Island and banner positions, Island size and scale, colour, opacity, outline, notifications, Download
Progress, Hello. "Independent in the code" is not "tested": the only device any of it has been run on is the owner's iPhone 8 Plus
(iOS 16.7.16, Dopamine 3). The migration has never run on a device that has a table entry.

## 2. What "verified" means in the table today

First tester report (29 Nov 2026): an iPhone X (`iPhone10,3`, iOS 16.7.16, Dopamine rootless) runs Insula 0.4.2 with the inherited row `iPhone X, islandY 20.5, banner 375x812`; he reports that the status bar does not move for the Island and that notifications are not aligned under it. Nothing is measured for that phone yet; see `PLANS.md` (tester issues) and `LEARNINGS.md`.

Notification card geometry on the iPhone 8 Plus (`iPhone10,2`, iOS 16.7.16, Dopamine; read from the log lines `STACKCARDS cards placement`, build `OITI-exp-2026-11-30-a`, 30 Nov 2026; screen 414x736; the owner's custom settings: Use Custom Position on at 0/0, relative scale 0.8466 x 0.9042, sensor scale 0.5547 x 0.7, Use Custom Notification Position on at x 0, y 36; the cards read the live Island rectangle). Expanded: Island {42.79, 11.78, 328.41x85.61}, first card {52, 105, 308.41x36}, second card y 146. Compact: Island {141.12, 11.09, 101.57x28.08}, card {71, 47, 240x36}. Wide: Island {140.47, 11.09, 137.60x28.08}, card {89, 47, 240x36}. These are readings of one phone at one set of settings, taken after a respring (after an Apple Mode on and off the Island is 27 pt further left until the next respring). They are not a table row: `islandY` and `bannerY` for this phone are still unmeasured (section 5).

`verified = YES` is inherited. The table was generated from six if/else chains in the old `Tweak.xm`, and `verified = NO` marks
the offsets that the original comments flagged as guesses. So `YES` means "not flagged as a guess upstream" (seven of 17 rows).
The project docs record no measurement (no log, no screenshot) for any of the 17 rows, so none of them is "measured by us".
Settings no longer shows a warning about estimated or missing offsets (that was part of the Fix switches).

## 3. Identifier check (web, 2026-11-01)

Checked against EveryMac's identifier lists, DeviceAtlas, and the WebRTC iOS source (which cites Apple support pages).

| Device | Machine identifier(s) | In the table | Status |
|---|---|---|---|
| iPhone 14 Plus | `iPhone14,8` | no | identifier confirmed; no offsets known; no entry added |
| iPhone SE (2nd generation) | `iPhone12,8` | no | identifier confirmed; no offsets known; no entry added |
| iPhone SE (3rd generation) | `iPhone14,6` | no | identifier confirmed; no offsets known; no entry added |
| iPhone 8 | `iPhone10,1`, `iPhone10,4` | no | identifiers confirmed; needs measurement |
| iPhone 8 Plus | `iPhone10,2`, `iPhone10,5` | no | identifiers confirmed; needs measurement (the owner's phone) |

"No entry" is the code's behaviour for any identifier without a row; it does not mean the device was tried and failed. The iPhone
SE models and the iPhone 8 / 8 Plus have a home button, so there is no sensor cut-out for the Island to align with; where the
Island should sit is a design choice, not a measured fact. No dimensions or offsets for these devices are stated here because none
has been measured. Offsets for any new row must come from a measurement on that identifier, not from another model's row.

### Phones with a hardware Dynamic Island (checked 30 Nov 2026)

Identifiers (EveryMac, The Apple Wiki, AppleInsider, web, 30 Nov 2026): the iPhone 14 Pro is `iPhone15,2` (6.1 inch) and the iPhone 14 Pro Max is `iPhone15,3` (6.7 inch); they are the phones with a hardware Island that shipped with iOS 16. Neither has a row in `kOITIDeviceProfiles`, and nothing of Insula has run on either.

What the code does (read, not run): `OITIMachineHasNativeIsland` in `Shared/OITIMobileGestalt.m` returns YES only for `iPhone15,2`, so `iPhone15,3` counts as a phone without an Island. `OITIMobileGestaltSetIslandEnabled(YES)` saves the current `ArtworkDeviceSubType` and writes 2556 without asking whether the phone has an Island; switching it off writes the saved value back. On `iPhone15,2` (whose own value is 2556, according to the comments in `OITIRestoreGestalt/main.m`) that writes the same value. On `iPhone15,3` it would replace the phone's own value; the native value is believed to be 2796 and was not checked. The native-Island check is used only to judge a recorded original of 2556 (`REPAIR backup recorded original=...`) and by the status bar provider. The Settings page does not hide the switch on these models (no check found). Until this is run, a tester with one of these phones is told not to change Enable Dynamic Island.

## 4. Measurement protocol (reusable for any identifier)

Goal: record, from the real device, the values a table row needs: Island window `origin.y` (`islandY`), banner window `origin.y`
(`bannerY`) and banner window size (`bannerWidth` x `bannerHeight`). Only worth doing if a new per-device value is wanted (for
example the banner size of a custom banner, or the migration for a device that is new). One build, one phone, one iOS version per run.

1. **Prepare.** On the phone: `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1`. In Settings > Insula: Enable
   Dynamic Island on and **Apple Mode** on (it forces the Island customizations off, so Apple's own frames are logged; it keeps
   Use Custom Position and Use Custom Notification Position, so those two stay off for this run). Respring, then wait 2 minutes (the loop guard counts quick launches).
2. **Capture stock frames.** Start a timer so the Island is on screen. `touch /tmp/OITIDump.trigger`. Receive one real
   notification (banner). Copy the log: `scp -P 2222 root@127.0.0.1:/tmp/OITIDebug.log ~/Downloads/OITIDebug.log`.
3. **Summarise.** `python3 tools/measure_device.py ~/Downloads/OITIDebug.log` prints the machine identifier, iOS version, screen
   and native bounds, whether the table has an entry, the Island window frames seen with every customization off, and the
   banner frames Apple asked for. It prints only what the log says and never suggests an offset.
4. **Choose the Island position.** Apple Mode off, Use Custom Position on. Adjust Y until the Island sits where you want it
   on this device; write the number down and take a screenshot. That chosen number is `islandY`. (On a notched phone the target
   is the sensor cut-out; on a home-button phone it is your choice, so say so in the record.) Custom position values are
   divided by the Y scale, which is 1.0 for this protocol.
5. **Choose the banner position.** Use Custom Notification Position on; adjust Y until a real banner sits where you want it
   below the Island; record the number and a screenshot. That is `bannerY`. The banner size is the `in=` frame from step 3; it
   should equal the screen size in points (the existing rows do).
6. **Record.** Add one line to the table in section 5 with the identifier, date, build tag, iOS version, the three numbers,
   the evidence kept (log file name, screenshots) and the status. Keep the log and screenshots outside the repo or in a
   dedicated folder; do not paste them into the docs.

**Status words.** *Measured*: all three values come from steps 3 to 5 on that exact identifier, and the evidence is kept.
*Estimated*: derived by analogy or by eye; the row must be `verified = NO`. *Unmeasured*: no row.

**Adding a row** (only after a *measured* or explicitly *estimated* record exists): append one row to `kOITIDeviceProfiles`,
`verified = YES` only for *measured*. A sibling identifier (for example `iPhone10,2` when only `iPhone10,5` was measured) gets no
row until it is measured itself, because it is a different machine identifier; if you decide to copy values across, mark that row
`verified = NO` and say why in this file. Update the "Device table" lines in `OVERVIEW.md` in the same change.

## 5. Measurement records

| Identifier | Date | Build | iOS | islandY | bannerY | Banner size | Evidence | Status |
|---|---|---|---|---|---|---|---|---|
| (none recorded yet) | | | | | | | | |
