# OITUI Commands

> **Purpose:** the exact commands and checks for the work that is about to be tested on the phone, and nothing else. It holds ONE section at a time. It is not a manual and not a history.

## How to use this file

1. **One section only** (`## Current section`, below). When its work is released, dropped or replaced, delete the section before writing the next one. Do not append. Facts that must outlive it go elsewhere first: the state to `OVERVIEW.md`, a lesson to `LEARNINGS.md`, a log tag to `DIAGNOSTICS.md`, a standing procedure to `WORKFLOW.md`.
2. **Old material is in git history.** Before this reset the file had sections 1 to 54 (machines, phone connection, logs, dumps, the respring-loop guard, signing, the release tool, every release since 0.1.0): `git show v0.4.4:COMMANDS.md`. "COMMANDS.md section N" in other files means those old sections.
3. **A section starts with a status line** that says only what is true: written, checked offline, built by CI, device-tested (on which phone). Never claim a test that was not done.
4. **Steps are numbered, one block each.** Every block is complete, exact and pasteable, with no placeholders (a real value that cannot be known, such as a path on a USB stick, is named as such). After each block: the expected output, and what to do if it differs. Say where it runs (Arch PC, Mac, phone).
5. **Shells:** the Arch PC uses fish (no heredocs: use `printf` or ship the file in the archive), the Mac uses zsh, the phone is reached with `ssh -p 2222 root@127.0.0.1` while `iproxy 2222 22` runs on the PC.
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

## Current section: build `OITI-exp-2026-11-29-b` (tester issues: first-run Island repair; userspace reboot test; screenshot discovery)

Status: written and syntax-checked offline (`bash tools/offline_check.sh`: `errors=0` for every file, same output as before), NOT compiled by CI, NOT device-tested. Insula and Tellus versions are unchanged (`0.4.2` and `0.1.4`). Three things: (1) the startup self-check now WRITES the missing Island identity when the Insula switch is on but the device identity lacks it (the first tester report: iPhone X, switch turned on before Insula was loaded, so the Island never appeared); one more respring then shows the Island, and Tellus' Insula Status page says so; the Copy Report guess of the jailbreak layout recognizes a rootless path under `/private/preboot/`; (2) Part B needs no code: a test of whether a userspace reboot really fixes the screen recording bug and what brings it back; (3) a log-only research probe (`SHOTPROBE`, never released) for the screenshot idea in `IDEAS.md`, started by a trigger file.

**1. Apply, commit, push** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-tester-issues-b.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 11 modified files, none untracked: `COMMANDS.md`, `DEVICES.md`, `DIAGNOSTICS.md`, `IDEAS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `OITI/Diagnostics/OITIDumpTriggers.xm`, `OITI/OITIPrefs/OITIReport.m`, `OITI/Safety/OITISafety.xm`, `OITI/Tweak.xm`. If the list differs, stop and tell Claude. Then:

```
git add -A
git commit -m "Tester issues: PLANS with the tester list and the content architecture; first-run Island repair; screenshot discovery probe (build OITI-exp-2026-11-29-b, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

Expected: the run ends green. Red: tell Claude the failing step (a compile error is Claude's; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <run id> --failed --repo realtweety/Tellus-OITUI`, no commit).

**2. Install the CI build** (`iproxy 2222 22` running):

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

Expected: the last line names `build=OITI-exp-2026-11-29-b`. Otherwise respring again and tell Claude.

**3. Part A: the first-run repair** (simulate the tester's state: switch on, identity not written).

1. Tellus > Insula > Island: turn **Enable Dynamic Island OFF** (it says `Saved. Respring to apply the change.`). Do not respring yet.
2. Switch it on in the preference only, without the write:

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; defaults write com.wilburt.oiti.prefs islandEnabled -bool true; sbreload'
```

3. After the respring, wait 30 seconds, then:

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|CHECK|GESTALT" /tmp/OITIDebug.log | tail -n 20'
```

Expected, in this order: `START build=OITI-exp-2026-11-29-b`, a `[CHECK] ArtworkDeviceSubType in cache=<the original value> islandEnabled=1 ...` line, `[CHECK] REPAIR islandEnabled is ON but the cache does not hold 2556 ...`, `[GESTALT] islandEnabled ON requested` and `cache set to 2556 ok=1`, `[CHECK] REPAIR done (write ok=1, cache now 2556)`. The Island is not there yet. If `REPAIR FAILED` or no `REPAIR` line shows up, send the lines to Claude.

4. Tellus > Diagnostics > Insula Status: the self-check shows `Insula has just set up the Island identity ... Respring once more to show the Island.`
5. Respring once more (`ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'`), wait 30 seconds and run the `grep` of step 3 again: the last `[CHECK]` line must be `OK spoof state matches islandEnabled`, and the Island (and its notifications) works as before.

**4. Part B: does a userspace reboot really fix the screen recording bug?** (no log needed; Island switch ON, Apple Mode as you normally use it.)

1. Reboot userspace from your jailbreak app. Record the screen for 10 seconds and stop it. Answer: is the bug gone (yes or no)?
2. Respring three times (`ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'`, 30 seconds apart). Record and stop again. Answer: does the bug come back (yes or no)?
3. Tellus > Insula > Island: turn **Enable Dynamic Island OFF**, then **ON**, respring once, record and stop again. Answer: does the bug come back (yes or no)?
4. In one sentence: what does the bug look like?

**5. Part C: screenshot discovery** (Log Detail **Detailed**: Tellus > Diagnostics; respring after changing it).

1. Start the probe, then take screenshots within 90 seconds:

```
ssh -p 2222 root@127.0.0.1 'touch /tmp/OITIScreenshotProbe.trigger'
```

Take four screenshots (side button and volume up): two with the Island idle, two while an Island element shows (start a timer in Clock, or Start Test Download under Settings > Insula > Download Progress). Wait for the 90 seconds to pass (the log says `END`), then:

```
ssh -p 2222 root@127.0.0.1 'grep SHOTPROBE /tmp/OITIDebug.log' > ~/Downloads/oiti-shotprobe.log
wc -c ~/Downloads/oiti-shotprobe.log
```

Expected: a `START`, some `CLASS ...` lines, `... now watching notifications for 90 s`, a few `NOTIFICATION ...` lines when you took the screenshots, and `END`. If the trigger does nothing, check that Log Detail is Detailed and that the respring happened.

2. Open the four screenshots in Photos. For each: is the Island (or its pill) visible in the saved image (yes or no), and in which position (stock or your custom one)? Send the two with an element showing to Claude.

Afterwards set Log Detail back to Normal.

**6. Send Claude:** the CI result, what you saw in Part A (yes or no per step 3 to 5, plus the pasted lines if something differs), your four Part B answers, the Part C log file and what the screenshots show.
