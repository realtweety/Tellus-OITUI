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

**Island content research, round 1 (build `OITI-exp-2026-12-02-a`).** Status: written; `tools/offline_check.sh` passes in the container (compile, link closure and repo guards; not a Theos build); not built by CI; not tested on the phone. It only writes log lines (tag `CONTENT`, DiagnosticsLevel 2) and changes nothing on screen. Plan: `PLANS.md` item 2, "A log-only research build". Steps 5 to 12 need: the PC with `iproxy 2222 22` running, a charger, your AirPods, a second device for the hotspot (optional).

1. **Apply the archive** (Arch PC, fish; cumulative on `8bc444b`).

```
tar -xzf ~/Downloads/oitui-v045-content-research-round1.tar.gz -C ~/OITUI .
git -C ~/OITUI status --short
```

Expected, exactly these seven lines: ` M COMMANDS.md`, ` M DIAGNOSTICS.md`, ` M OITI/Diagnostics/OITIDiagnostics.h`, ` M OITI/Makefile`, ` M OITI/Tweak.xm`, ` M OVERVIEW.md`, `?? OITI/Diagnostics/OITIContentResearch.xm`. If it differs, stop and tell Claude.

2. **Commit and push** (standard block). Expected: `rev-parse` prints one hash twice.

```
git -C ~/OITUI add -A
git -C ~/OITUI commit -m "Island content research round 1 (log only)"
git -C ~/OITUI push origin experiments
git -C ~/OITUI rev-parse HEAD origin/experiments
```

3. **Wait for CI** (standard block above). Expected: green.
4. **Install the CI build on the phone** (standard block above). Expected: the last line names `OITI-exp-2026-12-02-a`.
5. **Turn level 2 on and respring.** Wait 120 s after the respring (the loop guard counts quick launches).

```
ssh iphone 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 2; defaults read com.wilburt.oiti.prefs DiagnosticsLevel'
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'
```

Expected: the first command prints `2`; the second returns with no error.

6. **Check the hooks went in.** After the 120 s:

```
ssh iphone 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; grep -E "READY hooks installed|\[CONTENT\] (Round|hook|invalidate|no invalidate|notification)" /tmp/OITIDebug.log | tail -n 14 | cut -c1-300'
```

Expected: `READY hooks installed (... level=2)` and `installed` lines for registerElement:, one or more `-invalidate...`, the promotion order and the notification probe. Any `NOT installed` line: paste it, that is a finding.

7. **Charger alone.** Unplug, wait 5 s, plug in, watch the Island until the indicator is gone. Pass: step 13 shows a `CONTENT REGISTER SBChargingSystemApertureElementProvider` line and a `REMOVE` for it.
8. **Charger and a notice.** Island Notifications on, Apple Mode off. Unplug, wait 5 s, plug in, and while the indicator is up send yourself a test notification your usual way. Write down what you saw. Pass: both elements appear in `REGISTER` lines.
9. **AirPods alone.** Connect them (case open near the phone or put them in). Write down whether anything appeared on the Island and what. Pass: a `REGISTER` or `NOTE` line near that time (no line is also an answer).
10. **AirPods and a notice.** Connect them again and send a notification while the Island shows something.
11. **Timer and music.** Start a 1 minute timer, send a notification during it; then play music and send one during it.
12. **Lock, unlock, hotspot.** Lock and unlock once. If you have a second device, switch Personal Hotspot on and connect it. Low battery only if it happens by itself.
13. **Read the log** (no notification text is in these lines):

```
ssh iphone 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; grep -E "START build=|\[CONTENT\]|\[ELEMENT\] (registered|STACK removed)" /tmp/OITIDebug.log' | cut -c1-420 > ~/Downloads/content-round1.log
wc -c ~/Downloads/content-round1.log
```

Expected: a file of a few tens of KB. Attach it, with your notes from steps 7 to 12 (what you saw and roughly when).

14. **Set the level back to Detailed** and respring:

```
ssh iphone 'export PATH=/var/jb/usr/bin:/var/jb/bin:$PATH; defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1; defaults read com.wilburt.oiti.prefs DiagnosticsLevel'
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; sbreload'
```

Expected: prints `1`.
