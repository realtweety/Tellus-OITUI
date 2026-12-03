# OITUI Commands

> **Purpose:** the exact commands and checks for the work that is about to be tested on the phone, and nothing else. It holds ONE section at a time. It is not a manual and not a history.

## How to use this file

1. **One section only** (`## Current section

**Island content research, round 1b (build `OITI-exp-2026-12-02-b`).** Status: round 1 ran on 2 Dec 2026 (results in `LEARNINGS.md`, "Apple's Island elements and alerts"). Round 1b is written; `tools/offline_check.sh` passes in the container (compile, link closure and repo guards; not a Theos build); not built by CI; not tested on the phone. It adds an arm file that shows the test notice for you a set time after an Apple element appears, so nothing has to be timed by hand. The phone must stay at `DiagnosticsLevel` 2 (it is, from round 1). Needs: the PC with `iproxy 2222 22` running, a charger, your AirPods; a second device for the hotspot is optional.

1. **Apply the archive** (Arch PC, fish; cumulative on `8e7cec8`).

```
tar -xzf ~/Downloads/oitui-v045-content-research-round1b.tar.gz -C ~/OITUI .
git -C ~/OITUI status --short
```

Expected, exactly these seven lines: ` M COMMANDS.md`, ` M DIAGNOSTICS.md`, ` M LEARNINGS.md`, ` M OITI/Diagnostics/OITIContentResearch.xm`, ` M OITI/Tweak.xm`, ` M OVERVIEW.md`, ` M PLANS.md`. If it differs, stop and tell Claude.

2. **Commit and push** (standard block). Expected: `rev-parse` prints one hash twice.

```
git -C ~/OITUI add -A
git -C ~/OITUI commit -m "Island content research round 1b"
git -C ~/OITUI push origin experiments
git -C ~/OITUI rev-parse HEAD origin/experiments
```

3. **Wait for CI** and 4. **install the CI build on the phone** (standard blocks above). Expected: green, then the `dpkg` lines with no error.
5. **Respring, wait 120 s, check the hooks.** The level 2 setting is still stored, so nothing to set.

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'
```

After 120 s:

```
ssh -p 2222 root@127.0.0.1 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; grep -E "START build=|READY hooks installed|\[CONTENT\] (Round|hook|invalidate|no invalidate|notification|AUTO ready)" /tmp/OITIDebug.log | tail -n 30 | cut -c1-240'
```

Expected: `START build=OITI-exp-2026-12-02-b`, `READY hooks installed (... level=2)`, `Round 1b research hooks`, `hook registerElement: installed`, `hook -invalidateWithReason:layoutModeChangeReason: installed`, up to eleven `hook -[SAUISystemApertureManager ...]` or `-[SBSystemAperturePresentableManager ...] installed` lines, `hook alertingDurationForHost: installed`, `hook promotion order installed`, `notification probe installed`, `AUTO ready`. A `NOT installed` line is a finding: paste it.

6. **Open one shell on the phone and stay in it** (one passphrase for all the scenarios):

```
ssh -p 2222 root@127.0.0.1
```

Then, inside the phone shell:

```
export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH
rm -f /tmp/OITIPoCSample.txt
```

Expected: no output (the second line makes the test notice use its default text, "Island Notification / Hello from Insula").

7. **Control: a notice alone.** Inside the phone shell: `touch /tmp/OITIPoC.trigger`. Expected: the test notice appears and expires by itself. Pass: it appeared.
8. **Charging with a notice.** Inside the phone shell:

```
echo "charging 1500" > /tmp/OITIContentAuto.arm
```

Then unplug the charger, wait 5 s, plug it in and do not touch the screen. Expected: the charging indicator, and 1.5 s later the Insula notice. Write down: did the charging indicator vanish when the notice came, and did it come back after the notice ended. Check inside the shell:

```
grep "\[CONTENT\] AUTO" /tmp/OITIDebug.log | tail -n 4 | cut -c1-240
```

Expected: `AUTO rule 'charging' matched SBChargingSystemApertureElementProvider ...` then `AUTO firing the test notice now`.

9. **Charging, notice sooner.** `echo "charging 500" > /tmp/OITIContentAuto.arm`, then unplug, wait 5 s, plug in. Write down what you saw.
10. **AirPods with a notice.** `echo "airpods 1000" > /tmp/OITIContentAuto.arm`, then put the AirPods in so they connect. Write down what the Island showed and in what order.
11. **Timer.** `echo "timer 2000" > /tmp/OITIContentAuto.arm`, then start a 1 minute timer in the Clock app. Write down what you saw.
12. **Music.** `echo "nowplaying 2000" > /tmp/OITIContentAuto.arm`, then start playing music.
13. **Hotspot** (optional). `echo "hotspot 2000" > /tmp/OITIContentAuto.arm`, then switch Personal Hotspot on.
14. **Cut the log down and save it** (still inside the phone shell):

```
n=$(grep -n "START build=OITI-exp-2026-12-02-b" /tmp/OITIDebug.log | tail -n 1 | cut -d: -f1); tail -n +$n /tmp/OITIDebug.log | grep -E "START build=|\[CONTENT\]|\[ELEMENT\] (registered|STACK removed)" | cut -c1-420 > /tmp/content-round1b.log; wc -c /tmp/content-round1b.log
```

Expected: a size well under the 790 KB of round 1 (tens of KB). Then `exit` to leave the phone shell, and on the PC:

```
scp -P 2222 root@127.0.0.1:/tmp/content-round1b.log ~/Downloads/content-round1b.log
```

Expected: the transfer line ends at 100%. Attach the file, with your notes from steps 7 to 13.

15. **Set the level back to Detailed** and respring (standard `DiagnosticsLevel` block in `DIAGNOSTICS.md`):

```
ssh -p 2222 root@127.0.0.1 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1; defaults read com.wilburt.oiti.prefs DiagnosticsLevel; sbreload'
```

Expected: prints `1`.
