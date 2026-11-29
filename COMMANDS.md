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

## 55. The 0.4.5 release: OITUI 0.4.5 = Insula 0.4.3, Tellus 0.1.4 (unchanged), OITCore 0.1.0 (unchanged)

Status: written and checked offline in the container (`bash tools/offline_check.sh`: 36 files `errors=0`, ending `FAILED` as expected without an SDK; `check_settings.py`, `check_ctor_path.py`, `oitui_release_test.py` 51 tests OK). Not built by CI, not tested as a candidate. The release number 0.4.5 is my proposal: change it before step 2 if you want another. Changes since build `-b`: the screenshot probe is removed (`OITIDumpTriggers.xm` is identical to `main`), Insula `0.4.3` (`OITI/control`, build tags `OITI-0.4.3`, `OITIPrefs-0.4.3`). What ships: the first-run Island repair (device-tested on the 8 Plus in build `-b`, key absent) and the Copy Report layout guess for a rootless path under `/private/preboot/` (never looked at on a device). Tellus and OITCore are not rebuilt: the tool attaches the byte-identical files of the releases that first shipped them.

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.3-a.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 10 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `IDEAS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `OITI/Diagnostics/OITIDumpTriggers.xm`, `OITI/OITIPrefs/OITIRootListController.m`, `OITI/Safety/OITISafety.xm`, `OITI/Tweak.xm`, `OITI/control`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "0.4.5 release preparation: Insula 0.4.3, screenshot probe removed"
git push origin experiments
git rev-parse HEAD origin/experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

Expected: the same hash twice, then a green run. A red run: tell me the failing step (an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit). I have not seen CI for `60e36d4` or later: tell me what it says for this one.

**2. Release build of HEAD, then the candidate:**

```
gh workflow run release-oiti.yml --ref experiments --repo realtweety/Tellus-OITUI
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=release-oiti.yml --limit 1 --json databaseId --jq '.[0].databaseId')
oitui-release candidate 0.4.5 --dry-run
rm -rf ~/Downloads/oiti-release-v0.4.5-rc.1
oitui-release candidate 0.4.5
```

Expected from the real run: the three packages, Tellus and OITCore marked as byte-identical files of earlier releases; `Sign this SHA256SUMS ...? [y/N]` (then the key passphrase); `ok   signed; the primary key built into the helper accepts it`; the publish question; then four `ok` lines. If the tool marks Tellus as rebuilt instead, stop and tell me.

**3. Put the phone back on the 0.4.4 release** (removes the `+debug` builds; Insula `0.4.2`, Tellus `0.1.4`, OITCore `0.1.0` go on by hand):

```
rm -rf ~/Downloads/oiti-v044; gh release download v0.4.4 --repo realtweety/Tellus-OITUI -D ~/Downloads/oiti-v044
ls ~/Downloads/oiti-v044
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-044; mkdir /var/mobile/oiti-044'
scp -P 2222 ~/Downloads/oiti-v044/*.deb root@127.0.0.1:/var/mobile/oiti-044/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-044/*.deb; for p in com.wilburt.oitcore com.wilburt.oiti com.wilburt.tellus; do dpkg -s $p | grep Version; done; sbreload'
```

Expected: `ls` shows three `.deb` files, `SHA256SUMS` and `SHA256SUMS.sig`; versions `0.1.0`, `0.4.2`, `0.1.4`, no `+debug`.

**4. Update All from Tellus:** About > Check for Updates > menu > Include Pre-releases on. Expected: only Insula `0.4.3` is offered (Tellus and OITCore are up to date). Run Update All, respring if asked, then:

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; for p in com.wilburt.oitcore com.wilburt.oiti com.wilburt.tellus; do dpkg -s $p | grep Version; done; grep "START build=" /tmp/OITIDebug.log | tail -n 1'
```

Expected: `0.1.0`, `0.4.3`, `0.1.4`, and `build=OITI-0.4.3`.

**5. The first-run repair on the candidate** (the 8 Plus, Log Detail Normal). Turn the Island switch in Tellus OFF and wait until it has finished, then:

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; defaults write com.wilburt.oiti.prefs islandEnabled -bool true; sbreload'
```

Wait about 30 seconds (an `sbreload` over ssh starts SpringBoard twice, the check runs in the second launch), then:

```
ssh -p 2222 root@127.0.0.1 'grep -E "CHECK|GESTALT" /tmp/OITIDebug.log | tail -n 12'
```

Expected: `[CHECK] REPAIR islandEnabled is ON but the cache does not hold 2556 ((absent))`, `[GESTALT] islandEnabled ON requested`, `cache set to 2556 ok=1`, `[CHECK] REPAIR done (write ok=1, cache now 2556)`. Open Tellus > Diagnostics > Insula Status: it says Insula has just set up the Island identity and to respring once more. Respring once more: the same `grep` ends with `[CHECK] OK spoof state matches islandEnabled`, and the Island is back. If the `REPAIR` lines are missing, tell me before going on.

**6. The checks** (yes or no each; what you saw). Settings as you normally use them.

1. The Island switch in Tellus and in Settings > Insula both agree with each other and with what you see (Island shown when on).
2. Settings > Insula shows `0.4.3` at the bottom and every page opens; every Tellus page opens.
3. A banner Island still appears and opens its app when tapped; the status bar tap still scrolls an app to the top.
4. A real App Store download or install shows progress as before.
5. Settings > Insula > Diagnostics > Copy Report: the session line says `OITI-0.4.3`, and the Jailbreak layout line says rootless (paste that line: the new guess has not been looked at before).

Tell me the answers. I give you an honest readiness verdict from them. The root helper and Tellus are unchanged, so the helper tamper tests are not repeated.

**7. Release notes, then the release.** Notes to a file outside the repository (fish; no apostrophes on purpose):

```
printf '%s\n' '## What is new in OITUI 0.4.5' '' '**Insula 0.4.3**' '' '- Fixes a fresh install on a phone without a Dynamic Island: if the Insula switch was turned on before Insula was loaded (for example in Tellus right after installing), the Island identity was never written and the Island never appeared. Insula now repairs this when it starts and Tellus (Diagnostics > Insula Status) tells you to respring once more.' '- Copy Report now recognises a rootless jailbreak by the real path under /private/preboot, instead of saying the layout is not recognized.' '' 'Tellus 0.1.4 and OITCore 0.1.0 are unchanged.' > ~/Downloads/oiti-0.4.5-notes.md
cat ~/Downloads/oiti-0.4.5-notes.md
```

Then, only when we both agree it is ready:

```
oitui-release release v0.4.5-rc.1 --notes-file ~/Downloads/oiti-0.4.5-notes.md --dry-run
oitui-release release v0.4.5-rc.1 --notes-file ~/Downloads/oiti-0.4.5-notes.md
oitui-release verify v0.4.5
git rev-parse main experiments origin/experiments
```

Expected: five `ok` lines in the dry run and `[dry-run] nothing was changed`; the real run asks nothing; `verify` ends with `verdict: signed, complete and consistent`.

**8. Cleanup.** The tool deletes only its own candidate; `v0.4.1-rc.1` is still on GitHub (your decision). Remove `/var/mobile/oiti-044` on the phone and `~/Downloads/oiti-v044`. After the release I give you the docs update (`OVERVIEW.md`, `PLANS.md`, `COMMANDS.md`, `LEARNINGS.md`, `IDEAS.md`) to commit.
