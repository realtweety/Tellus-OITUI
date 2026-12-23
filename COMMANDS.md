# OITUI Commands

> **Purpose:** the exact commands and checks for the work that is about to be tested on the phone, and nothing else. It holds ONE section at a time. It is not a manual and not a history.

## How to use this file

1. **One section only** (`## Current section`, below). When its work is released, dropped or replaced, delete the section before writing the next one. Do not append. Facts that must outlive it go elsewhere first: the state to `OVERVIEW.md`, a lesson to `LEARNINGS.md`, a log tag to `DIAGNOSTICS.md`, a standing procedure to `WORKFLOW.md`.
2. **Old material is in git history.** Before this reset the file had sections 1 to 54 (machines, phone connection, logs, dumps, the respring-loop guard, signing, the release tool, every release since 0.1.0): `git show v0.4.4:COMMANDS.md`. "COMMANDS.md section N" in other files means those old sections.
3. **A section starts with a status line** that says only what is true: written, checked offline, built by CI, device-tested (on which phone). Never claim a test that was not done.
4. **Steps are numbered, one block each.** Every block is complete, exact and pasteable, with no placeholders (a real value that cannot be known, such as a path on a USB stick, is named as such). After each block: the expected output, and what to do if it differs. Say where it runs (Arch PC, Mac, phone).
5. **Shells:** the Arch PC uses fish (no heredocs: use `printf` or ship the file in the archive), the Mac uses zsh, the phone is reached with `ssh -p 2222 root@127.0.0.1` while `iproxy 2222 22` runs on the PC. Since 30 Nov 2026 the owner also has passwordless ssh and an alias: `ssh iphone` opens a shell on the phone as `mobile` (prompt `mobile%`); the commands in this file use the root form until a step says otherwise.
6. **The first step applies the archive** and names the exact `git status --short` result (every file, none untracked). Claude checks that every file that should differ is in the archive and really differs.
7. **Checks are numbered yes/no questions**: one action and one pass criterion each, the most important first. The last step reads the log with one command and says what to paste back.
8. **Keep it short.** Over about 100 lines means the work should be split. Say once what a block does, not what every flag means.

## Standard blocks

Copy the ones a section needs and fill in the real names. Arch PC, fish, unless it says phone.

**Apply the archive, commit, push**

```
tar -xzf ~/Downloads/<archive name>.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: the files listed in the section, none untracked. If the list differs, stop and tell Claude. Then (Mac: `-C ~/theos-projects/OITUI`):

```
git add -A
git commit -m "<message>"
git push origin experiments
```

**Wait for CI**

```
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

Expected: ends green (the run builds OITCore, Insula and Tellus). Red: tell Claude the failing step (a compile error is Claude's). A failure only at `upload-artifact` with `ENOTFOUND` is a runner error: `gh run rerun <run id> --failed --repo realtweety/Tellus-OITUI`, no commit.

**Install the CI build on the phone** (the debug build, version carries `+debug`)

```
cd ~/OITUI
gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json headSha,conclusion,status
git rev-parse HEAD
```

`headSha` must equal the second line and `conclusion` must be `success`. Then:

```
rm -rf ~/Downloads/oiti-ci
gh run download (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --repo realtweety/Tellus-OITUI -D ~/Downloads/oiti-ci
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-ci; mkdir /var/mobile/oiti-ci'
scp -P 2222 (find ~/Downloads/oiti-ci -name '*.deb') root@127.0.0.1:/var/mobile/oiti-ci/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-ci/*.deb; sbreload'
ssh -p 2222 root@127.0.0.1 'grep "START build=" /tmp/OITIDebug.log | tail -n 1'
```

Expected: the last line names the build tag of the section (`kOITIBuildTag` in `OITI/Tweak.xm`). If it names an older one, respring again and tell Claude.

**Read the log** (Log Detail Detailed first: Tellus > Diagnostics; set it back to Normal afterwards)

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|<tag>" /tmp/OITIDebug.log | tail -n 60' > ~/Downloads/<name>.log
wc -c ~/Downloads/<name>.log
```

Paste the file, or attach it if it is long.

**Release candidate, test, release** (`oitui-release`; the steps and rules are in `WORKFLOW.md`, "Releases")

```
oitui-release candidate <n> --dry-run
rm -rf ~/Downloads/oiti-release-v<n>-rc.1
oitui-release candidate <n>
```

The dry run leaves its output folder, so remove it before the real run. The real run asks before it signs (then openssl asks for the passphrase) and before it publishes. Test the candidate on the phone (put the phone back on the previous release first; `WORKFLOW.md` lists the candidate checks), then:

```
oitui-release release v<n>-rc.1 --notes-file ~/Downloads/oiti-<n>-notes.md --dry-run
oitui-release release v<n>-rc.1 --notes-file ~/Downloads/oiti-<n>-notes.md
oitui-release verify v<n>
```

Expected: the real run asks nothing; `verify` ends with `verdict: signed, complete and consistent`.

## Current section

**Island content research, round 2: dropping Apple's alert (build `OITI-exp-2026-12-03-a`).** Status: round 1b ran on 3 Dec 2026 (results in `LEARNINGS.md`). Round 2 is written, built by CI (commit `178a548`, run found by SHA) and **tested on the phone 22 Dec 2026** — all four drop runs (charging and AirPods × `filter` and `invalidate`) and the no-arm control passed; results in `LEARNINGS.md`, log `~/Downloads/content-round2.log`. The phone is back at `DiagnosticsLevel` 1. This section can be deleted when the next device section is written. The arm file now takes a third word, `filter` or `invalidate`: when the test notice registers, the Apple alert the rule matched is dropped by that method, so we can see whether it stays gone after the notice ends. It only affects that one element, only for the auto notice, only at `DiagnosticsLevel` 2 (the phone is still at 2). If SpringBoard crashes or resprings during a test, that is a result: tell Claude which scenario it was. Needs: the PC with `iproxy 2222 22` running, a charger, your AirPods.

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
