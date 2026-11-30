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

## Current section

## 56. Work build OITI-exp-2026-11-30-a: Copy Report layout line and the screenshot capture probe

Status: written and checked offline in the container (`bash tools/offline_check.sh`: 36 files `errors=0`; the 27 `OBJECT FAIL` lines are the same without my change, there is no SDK here; `check_settings.py`, `check_ctor_path.py` and `oitui_release_test.py` OK). Not built by CI, not tested on a phone. A work build: Insula stays `0.4.3`, only the build tag changes. Two things in it: (1) the Copy Report takes the jailbreak layout from the path of Insula's own library when it is built inside SpringBoard (the 8 Plus report said `not recognized` with the SpringBoard path); (2) a log-only probe that wraps `-[_SBMainScreenScreenshotProvider captureScreenshot]` and three neighbouring methods and logs when they run and where the Island is, to learn whether lifting the position and scale override around a screenshot can work. The probe changes nothing on the screen.

**1. Apply, push, wait for CI, install** with the standard blocks above. Archive: `oitui-shot-probe-a.tar.gz`. Commit message: `Work build 2026-11-30-a: Copy Report layout line, screenshot capture probe`. This archive also contains the post-0.4.5 docs update (the `oitui-docs-0.4.5.tar.gz` files), so apply this one and skip that one. `git status --short` must show exactly 9 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `IDEAS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `OITI/Diagnostics/OITIDumpTriggers.xm`, `OITI/OITIPrefs/OITIReport.m`, `OITI/Tweak.xm`. If you already committed the docs archive, only 7 differ (`COMMANDS.md`, `DIAGNOSTICS.md`, `IDEAS.md`, `OVERVIEW.md` and the three code files): tell me what you see. The build line after the install must say `build=OITI-exp-2026-11-30-a`.

**2. The layout line** (Log Detail does not matter). Tellus > Diagnostics > Copy Report (short), paste it into a file or a message and send me its first 12 lines. Expected: a line `Insula library path (the Settings bundle is not loaded in this process; shows the jailbreak layout): /var/jb/...` (or a `/private/preboot/...` path) and `Jailbreak layout, guessed from the path above: rootless`. Then Settings > Insula > Diagnostics > Copy Report (short) and send the same lines. Expected there: `Settings bundle path (shows the jailbreak layout): ...` and `rootless`. A `not recognized` in either is the answer I need, send it.

**3. Start the probe** (Log Detail must be Detailed: your last report showed 1, so it is; if you changed it, set it in Tellus > Diagnostics and respring). Then:

```
ssh -p 2222 root@127.0.0.1 'touch /tmp/OITIScreenshotProbe.trigger'
```

Wait 3 seconds. The probe runs for 120 seconds: do steps 4 to 6 inside that time. If you miss it, touch the file again.

**4. Three screenshots, one after another**, with the hardware buttons, each about 10 seconds apart, in this order: (A) nothing in the Island; (B) music playing so the Island shows it; (C) the same as B once more. Your Island settings as they are now (custom position and scale on).

**5. Look at the three screenshots in Photos** and answer for each (the Island visible in the picture or not; if visible, is it at the position you see on screen, or at the original position): A, B, C. Also: did you see the Island jump or flicker when you took them?

**6. Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|SHOTPROBE|ISLANDFRAME" /tmp/OITIDebug.log | tail -n 150' > ~/Downloads/shotprobe.log
wc -c ~/Downloads/shotprobe.log
```

Expected: four `WRAP` lines (`wrapped`, or `left alone` with the encoding, or `not found`: all are data), then for each screenshot `ENTER`/`EXIT` pairs for `captureScreenshot` and the neighbours, an `AFTER` line 150 ms after `captureScreenshot` returned, and `NOTIFICATION DSScreenshotTaken` lines. Send me the file. If SpringBoard respringed when you took a screenshot, send the log anyway and run `ssh -p 2222 root@127.0.0.1 'rm -f /tmp/OITIScreenshotProbe.trigger'`: the wrapping does not survive a respring.

**7. Afterwards** set Log Detail back to Normal (Tellus > Diagnostics). The packages stay on the phone until the next build or release.
