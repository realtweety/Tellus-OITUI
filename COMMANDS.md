# OITUI Commands

> **Purpose:** the exact commands and checks for the work that is about to be tested on the phone, and nothing else. It holds ONE section at a time. It is not a manual and not a history.

## How to use this file

1. **One section only** (`## Current section

**Island content research, round 2: dropping Apple's alert (build `OITI-exp-2026-12-03-a`).** Status: round 1b ran on 3 Dec 2026 (results in `LEARNINGS.md`). Round 2 is written; `tools/offline_check.sh` passes in the container (compile, link closure and repo guards; not a Theos build); not built by CI; not tested on the phone. The arm file now takes a third word, `filter` or `invalidate`: when the test notice registers, the Apple alert the rule matched is dropped by that method, so we can see whether it stays gone after the notice ends. It only affects that one element, only for the auto notice, only at `DiagnosticsLevel` 2 (the phone is still at 2). If SpringBoard crashes or resprings during a test, that is a result: tell Claude which scenario it was. Needs: the PC with `iproxy 2222 22` running, a charger, your AirPods.

1. **Apply the archive** (Arch PC, fish; cumulative on `cb9fc3e`).

```
tar -xzf ~/Downloads/oitui-v045-content-research-round2.tar.gz -C ~/OITUI .
git -C ~/OITUI status --short
```

Expected, exactly these seven lines: ` M COMMANDS.md`, ` M DIAGNOSTICS.md`, ` M LEARNINGS.md`, ` M OITI/Diagnostics/OITIContentResearch.xm`, ` M OITI/Tweak.xm`, ` M OVERVIEW.md`, ` M PLANS.md`. If it differs, stop and tell Claude.

2. **Commit and push** (standard block). Expected: `rev-parse` prints one hash twice.

```
git -C ~/OITUI add -A
git -C ~/OITUI commit -m "Island content research round 2"
git -C ~/OITUI push origin experiments
git -C ~/OITUI rev-parse HEAD origin/experiments
```

3. **Wait for CI** and 4. **install the CI build on the phone** (standard blocks above). Expected: green, then the `dpkg` lines with no error.
5. **Respring, wait 120 s, check the hooks.**

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'
```

After 120 s:

```
ssh -p 2222 root@127.0.0.1 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; grep -E "START build=|READY hooks installed|\[CONTENT\] (Round|hook promotion|hook registerElement|notification|AUTO ready)" /tmp/OITIDebug.log | tail -n 8 | cut -c1-260'
```

Expected: `START build=OITI-exp-2026-12-03-a`, `Round 2 research hooks`, `hook registerElement: installed`, `hook promotion order installed`, `notification probe installed`, `AUTO ready: write ...<rule> <delay ms> [filter|invalidate]... to /tmp/OITIContentAuto.arm`, `READY hooks installed (... level=2)`. A `NOT installed` line is a finding: paste it.

6. **Open one shell on the phone and stay in it:**

```
ssh -p 2222 root@127.0.0.1
```

Then, inside the phone shell:

```
export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH
rm -f /tmp/OITIPoCSample.txt
```

Expected: no output.

7. **Charging, `filter`.** Inside the phone shell:

```
echo "charging 1500 filter" > /tmp/OITIContentAuto.arm
```

Then unplug the charger, wait 5 s, plug it in and do not touch the screen. Expected: the charging indicator, 1.5 s later the Insula notice. Write down: did the charging indicator come back after the notice ended (watch the 3 s after it). Check inside the shell:

```
grep -E "\[CONTENT\] (AUTO|DROP)" /tmp/OITIDebug.log | tail -n 5 | cut -c1-260
```

Expected: `AUTO rule 'charging' matched ... then drop it by filter`, `AUTO firing the test notice now`, `DROP filter: SBChargingSystemApertureElementProvider is removed from the promotion order ...`.

8. **Charging, `invalidate`.** Wait about 15 s so the previous charging element is gone, then:

```
echo "charging 1500 invalidate" > /tmp/OITIContentAuto.arm
```

Unplug, wait 5 s, plug in, do not touch the screen. Write down the same thing: did the charging indicator come back after the notice. Check with the same `grep` as step 7. Expected: `DROP invalidate: ending the registration ...` then `DROP invalidate: the call for ... returned`.

9. **AirPods, `filter`.** `echo "airpods 1000 filter" > /tmp/OITIContentAuto.arm`, then put the AirPods in so they connect. Write down whether Apple's AirPods indicator came back after the notice.
10. **AirPods, `invalidate`.** Take the AirPods out, wait 15 s, `echo "airpods 1000 invalidate" > /tmp/OITIContentAuto.arm`, then put them in again. Write down the same thing.
11. **Control, nothing armed.** Plug the charger in once with no arm line written, after waiting 15 s since the last test, to make sure normal charging still works (nothing dropped, the indicator shows its 3 s). Write down what you saw.
12. **Cut the log down and save it** (still inside the phone shell):

```
n=$(grep -n "START build=OITI-exp-2026-12-03-a" /tmp/OITIDebug.log | tail -n 1 | cut -d: -f1); tail -n +$n /tmp/OITIDebug.log | grep -E "START build=|\[CONTENT\]|\[ELEMENT\] (registered|STACK removed)" | cut -c1-420 > /tmp/content-round2.log; wc -c /tmp/content-round2.log
```

Expected: a size in the tens of KB. Then `exit` to leave the phone shell, and on the PC:

```
scp -P 2222 root@127.0.0.1:/tmp/content-round2.log ~/Downloads/content-round2.log
```

Expected: the transfer line ends at 100%. Attach the file with your notes from steps 7 to 11.

13. **Set the level back to Detailed** and respring:

```
ssh -p 2222 root@127.0.0.1 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1; defaults read com.wilburt.oiti.prefs DiagnosticsLevel; sbreload'
```

Expected: prints `1`.
