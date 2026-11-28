# OITUI Commands

Every command used while working on OITUI, grouped by purpose. Each command is complete and exact: copy it as written.

## How to read this

- **Where** says which terminal to use.
  - **Phone**: type it after logging in with `ssh -p 2222 root@127.0.0.1`.
  - **Arch PC** / **Mac**: type it in a normal terminal on that computer.
- **†** means the command is written from the project's setup but has not been confirmed working on your setup yet.
- Phone commands: never add a trailing `# comment`. The phone shell passes it to the command as arguments.
- Tables only hold commands without a pipe (`|`) so they copy cleanly. Commands that need one are in the code blocks under each table.

## 1. Machines

| Machine | Repo folder | Theos device settings | Shell |
| --- | --- | --- | --- |
| Arch PC | `~/OITUI` | `THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222` | fish |
| Mac | `~/theos-projects/OITUI` | `THEOS_DEVICE_IP=127.0.0.1 THEOS_DEVICE_PORT=2222` | zsh |

## 2. Connect to the phone

| Command | What it does | Where |
| --- | --- | --- |
| `iproxy 2222 22` | Starts the USB tunnel. Leave it running in its own terminal. | Arch PC, Mac |
| `ssh -p 2222 root@127.0.0.1` | Logs in to the phone. | Arch PC, Mac |
| `exit` | Leaves the phone session. | Phone |
| `scp -P 2222 root@127.0.0.1:/tmp/OITIDebug.log ~/Downloads/OITIDebug.log` | Copies the OITI log to the PC. | Arch PC |
| `scp -P 2222 root@127.0.0.1:/tmp/OITIDebug.log ~/Desktop/OITIDebug.log` | Copies the OITI log to the Mac desktop. | Mac |
| `scp -P 2222 root@127.0.0.1:/tmp/OITSDebug.log ~/Downloads/OITSDebug.log` | Copies the OITS log to the PC. | Arch PC |
| `scp -P 2222 root@127.0.0.1:/tmp/OITIPrefsDebug.log ~/Downloads/OITIPrefsDebug.log` | Copies the OITI settings log to the PC. | Arch PC |

The phone asks for the root password at every login and at every install step. `make package install` asks for it twice.

## 3. Build and install

Build **OITCore first** whenever OITCore changed, because OITI and OITS compile against its installed headers. Run the block for your machine from any folder.

Arch PC:

```
cd ~/OITUI/OITCore
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

```
cd ~/OITUI/OITI
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

```
cd ~/OITUI/OITS
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

Mac:

```
cd ~/theos-projects/OITUI/OITCore
THEOS_DEVICE_IP=127.0.0.1 THEOS_DEVICE_PORT=2222 make package install
```

```
cd ~/theos-projects/OITUI/OITI
THEOS_DEVICE_IP=127.0.0.1 THEOS_DEVICE_PORT=2222 make package install
```

```
cd ~/theos-projects/OITUI/OITS
THEOS_DEVICE_IP=127.0.0.1 THEOS_DEVICE_PORT=2222 make package install
```

OITInspector (†), Arch PC:

```
cd ~/OITUI/OITInspector
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

| Command | What it does | Where |
| --- | --- | --- |
| `make package` | Builds the `.deb` without installing. Phone not needed. Run inside a module folder. | Arch PC, Mac |
| `make clean package` | Full rebuild without installing. Run inside a module folder. | Arch PC, Mac |
| `grep -c OITLogger ~/theos/include/OITCore/OITLog.h` | Checks that the installed OITCore header is the new one. Prints a number above 0. | Arch PC, Mac |

Build notes:
- The arm64e linker warnings ("incompatible arm64e ABI compiler") on the Arch PC are harmless for your iPhone 8 Plus. Do not publish `.deb` files built on the Arch PC.
- dpkg's "downgrading" warning is harmless. Each machine counts the package build number separately.
- GitHub Actions builds the `.deb` files (every push to `experiments`: DEBUG; the release workflow: `FINALPACKAGE=1`, see section 10). The local commands above are for quick tests on the phone only; never publish a package built on the Arch PC.

## 4. Respring and settings on the phone

| Command | What it does | Where |
| --- | --- | --- |
| `sbreload` | Restarts SpringBoard (respring). Your SSH session may drop. | Phone |
| `defaults read com.wilburt.oiti.prefs` | Shows every OITI setting. | Phone |
| `defaults read com.wilburt.oits.prefs` | Shows every OITS setting. | Phone |

The phone's `defaults` has no `delete` mode. Set a value instead, as below.

Diagnostics level (0 = quiet default, 1 = events and dumps, 2 = also per-call lines). Run `sbreload` after changing it.

| Command | What it does | Where |
| --- | --- | --- |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0` | OITI quiet: only `SESSION`, `GUARD`, `SAFE`, `CHECK` lines. | Phone |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1` | OITI events, state changes and dumps. | Phone |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 2` | OITI everything, including per-layout lines. | Phone |
| `defaults write com.wilburt.oits.prefs DiagnosticsLevel -int 0` | OITS quiet. | Phone |
| `defaults write com.wilburt.oits.prefs DiagnosticsLevel -int 1` | OITS events, state changes and heartbeat. | Phone |
| `defaults write com.wilburt.oits.prefs DiagnosticsLevel -int 2` | OITS everything. | Phone |
| `defaults write com.wilburt.oiti.prefs DiagnosticsEnabled -bool false` | Turns all OITI diagnostics off. | Phone |
| `defaults write com.wilburt.oiti.prefs DiagnosticsEnabled -bool true` | Turns OITI diagnostics back on. | Phone |
| `defaults write com.wilburt.oits.prefs DiagnosticsEnabled -bool false` | Turns all OITS diagnostics off. | Phone |
| `defaults write com.wilburt.oits.prefs DiagnosticsEnabled -bool true` | Turns OITS diagnostics back on. | Phone |

Respring-loop guard settings (OITI):

| Command | What it does | Where |
| --- | --- | --- |
| `defaults write com.wilburt.oiti.prefs SafeModeGuardEnabled -bool false` | Turns the loop guard off. | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeGuardEnabled -bool true` | Turns the loop guard on (default). | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeRestoreGestalt -bool true` | On a guard trip, also run the MobileGestalt restore helper. † | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeRestoreGestalt -bool false` | On a guard trip, leave the Island spoof alone (default). | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeMaxLaunches -int 5` | Trip after 5 launches (default). | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeWindowSeconds -int 120` | Count launches within 120 seconds (default). | Phone |
| `defaults write com.wilburt.oiti.prefs SafeModeStableSeconds -int 45` | Forget the history after 45 stable seconds (default). | Phone |

## 5. Reading logs on the phone

OITI log (`/tmp/OITIDebug.log`):

| Command | What it does | Where |
| --- | --- | --- |
| `grep -e SESSION -e GUARD -e SAFE -e CHECK /tmp/OITIDebug.log` | The boot summary: build tag, loop guard, MobileGestalt self-check. | Phone |
| `grep -e CHECK /tmp/OITIDebug.log` | Only the self-check lines. | Phone |
| `grep -e PREF -e ISLAND -e CURTAIN -e COLOR -e BANNER -e GAINMAP -e TOUCHPASS /tmp/OITIDebug.log` | Setting changes and Island events (needs level 1 or higher). | Phone |
| `grep DUMP /tmp/OITIDebug.log` | Every dump line. | Phone |
| `grep CLASSQ /tmp/OITIDebug.log` | Class query results. | Phone |
| `grep METRICS /tmp/OITIDebug.log` | The layout-metrics values Apple builds the Island from, and the size multiplier in use. | Phone |
| `grep MARK /tmp/OITIDebug.log` | The labels you added with `dumpstate`. | Phone |
| `grep -c SESSION /tmp/OITIDebug.log` | Counts SpringBoard starts in the log. | Phone |
| `tail -n 40 /tmp/OITIDebug.log` | The last 40 lines. | Phone |
| `rm -f /tmp/OITIDebug.log /tmp/OITIDebug.log.1` | Deletes the OITI logs. A fresh one starts at the next respring. | Phone |

OITI settings log (`/tmp/OITIPrefsDebug.log`):

| Command | What it does | Where |
| --- | --- | --- |
| `grep GESTALT /tmp/OITIPrefsDebug.log` | Every MobileGestalt read, write and repair. | Phone |
| `cat /tmp/OITIPrefsDebug.log` | The whole settings log. | Phone |
| `rm -f /tmp/OITIPrefsDebug.log` | Deletes it. | Phone |

OITS log (`/tmp/OITSDebug.log`):

| Command | What it does | Where |
| --- | --- | --- |
| `grep -e SESSION -e PREF /tmp/OITSDebug.log` | Build tag and preference lines. | Phone |
| `grep -c SESSION /tmp/OITSDebug.log` | Counts SpringBoard starts in the log. | Phone |
| `grep -e REFUSED -e APPLY /tmp/OITSDebug.log` | Position changes OITS made or refused. | Phone |
| `grep -e TICKGAP -e TICKSLOW -e MAINSTALL /tmp/OITSDebug.log` | Main-thread stalls and slow ticks. | Phone |
| `grep -e MARK -e VIS -e SYS-SET -e REMOVE -e DEAD /tmp/OITSDebug.log` | Visibility changes and who caused them. | Phone |
| `grep DUMP /tmp/OITSDebug.log` | Every OITS dump line. | Phone |
| `tail -n 40 /tmp/OITSDebug.log` | The last 40 lines. | Phone |
| `touch /tmp/OITSDump.trigger` | Asks OITS for a status-bar dump (needs level 1 or higher). | Phone |
| `rm -f /tmp/OITSDebug.log /tmp/OITSDebug.log.1` | Deletes the OITS logs. | Phone |

Level-0 quiet test for OITI (confirms that the dump trigger does nothing at level 0):

```
grep -e SESSION -e CHECK /tmp/OITIDebug.log | tail -n 4
M=$(wc -l < /tmp/OITIDebug.log)
touch /tmp/OITIDump.trigger
sleep 4
tail -n +$((M+1)) /tmp/OITIDebug.log | grep -c DUMP
```

The last number should be `0` at level 0 and above `0` at level 1.

Crash logs:

| Command | What it does | Where |
| --- | --- | --- |
| `ls -t /var/mobile/Library/Logs/CrashReporter/SpringBoard-*.ips` | Lists SpringBoard crash logs, newest first. | Phone |
| `grep -il oit /var/mobile/Library/Logs/CrashReporter/SpringBoard-*.ips` | Lists crash logs that mention an OIT module. | Phone |

## 6. Island dumps (research)

Dumps need `DiagnosticsLevel` 1 or higher on OITI. Set it first and respring:

| Command | What it does | Where |
| --- | --- | --- |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1` | Turns dumps on. | Phone |
| `sbreload` | Applies it. Wait about 10 seconds afterwards. | Phone |

Define the helper once per SSH login (it is forgotten when you log out):

```
dumpstate() { echo "$(date '+%m-%d %H:%M:%S') [MARK] $1" >> /tmp/OITIDebug.log; touch /tmp/OITIDump.trigger; }
```

One dump per phone state. Wait at least 3 seconds between them. The `sleep 10;` versions give you time to set up the phone after pressing Enter.

| Command | Phone state | Where |
| --- | --- | --- |
| `dumpstate idle-home` | Unlocked, on the home screen, nothing running. | Phone |
| `dumpstate idle-app` | An app (for example Settings) open and idle. | Phone |
| `sleep 10; dumpstate lockscreen` | Press Enter, then lock and wake the phone without unlocking. | Phone |
| `dumpstate spotify-collapsed` | Spotify playing, Island showing the compact player. | Phone |
| `sleep 10; dumpstate spotify-expanded` | Press Enter, then long-press the Island so the full player opens. | Phone |
| `dumpstate timer-compact` | A Clock timer running, on the home screen. | Phone |
| `dumpstate idle-home-scale1` | Same as `idle-home`, with "Use Custom Scale" turned off. | Phone |
| `dumpstate charging` | Just after plugging in the charging cable. | Phone |

Class queries. Do them one batch at a time, never all at once, so the logger does not drop lines.

Batch A (layout classes):

```
cat > /tmp/OITIClassQuery.txt <<'EOF'
SBSystemApertureSettings
SBSwitcherSystemApertureSettings
SBUISystemApertureLayoutMetrics
_SBSystemApertureLayoutState
_SBSystemApertureElementLayoutState
EOF
dumpstate classq-A
```

Batch B (controller and container classes). Wait a few seconds after batch A first:

```
cat > /tmp/OITIClassQuery.txt <<'EOF'
SBSystemApertureController
SBSystemApertureViewController
SBSystemApertureContainerView
_SBSystemApertureContainerViewContentView
SBSystemApertureStatusBarPillElement
EOF
dumpstate classq-B
```

Batch C (content classes). Wait a few seconds after batch B first:

```
cat > /tmp/OITIClassQuery.txt <<'EOF'
SBSystemApertureElementAuthority
SBSystemAperturePresentableManager
SBSystemApertureProvidedContentElement
SBChargingSystemApertureElementProvider
SBUISystemApertureElementSource
EOF
dumpstate classq-C
```

Batch D (more content classes). Wait a few seconds after batch C first:

```
cat > /tmp/OITIClassQuery.txt <<'EOF'
SBUISystemApertureElementConfiguration
SBUISystemApertureCustomContentProvider
SAUISystemApertureManager
SAUIElementViewController
SAUIElementView
EOF
dumpstate classq-D
```

| Command | What it does | Where |
| --- | --- | --- |
| `rm -f /tmp/OITIClassQuery.txt` | Removes the class query so later state dumps stay small. | Phone |
| `rm -f /tmp/OITIDump.trigger` | Removes the trigger file. | Phone |

When you are done, copy the log to the PC with the `scp` command from section 2 and upload it as a file.

## 6A. Island size (metrics)

Makes the Island itself smaller or larger while its contents keep their normal size. Only the width and height multipliers of Apple's `sensorRegionSize` are used (the experiments showed it is the root input; the other sizes follow from it). 1.0 is Apple's own size. Changes apply immediately, with no respring. You can also set these on the Settings > Insula > Scale page (Island Size sliders). Keep "Use Custom Scale" turned off while judging the result.

| Command | What it does | Where |
| --- | --- | --- |
| `defaults read com.wilburt.oiti.prefs` | Shows the current multipliers (`MetricsSensorWidthScale`, `MetricsSensorHeightScale`). A missing key means 1.0. | Phone |
| `grep METRICS /tmp/OITIDebug.log` | Shows Apple's real values, the multiplier in use, and every derived size. Needs `DiagnosticsLevel` 1 and a dump (`dumpstate metrics-check`). | Phone |

Small Island (70% width and 80% height):

```
defaults write com.wilburt.oiti.prefs MetricsSensorWidthScale -float 0.7
defaults write com.wilburt.oiti.prefs MetricsSensorHeightScale -float 0.8
```

Smaller Island (55% width and 75% height):

```
defaults write com.wilburt.oiti.prefs MetricsSensorWidthScale -float 0.55
defaults write com.wilburt.oiti.prefs MetricsSensorHeightScale -float 0.75
```

Narrower only (60% width, normal height):

```
defaults write com.wilburt.oiti.prefs MetricsSensorWidthScale -float 0.6
defaults write com.wilburt.oiti.prefs MetricsSensorHeightScale -float 1.0
```

Back to Apple's own size:

```
defaults write com.wilburt.oiti.prefs MetricsSensorWidthScale -float 1.0
defaults write com.wilburt.oiti.prefs MetricsSensorHeightScale -float 1.0
```

Allowed range is 0.3 to 2.0. The settings page sliders use 0.4 to 1.5 for width and 0.7 to 1.5 for height. Your 0.7 height looks fine on the phone. Below roughly 0.6 the 22 point Spotify artwork would no longer fit inside the pill (not tested).

Your minimal look (65% width and 70% height):

```
defaults write com.wilburt.oiti.prefs MetricsSensorWidthScale -float 0.65
defaults write com.wilburt.oiti.prefs MetricsSensorHeightScale -float 0.7
```

If the Island looks broken, run the "Back to Apple's own size" block. If SpringBoard keeps restarting, the loop guard switches OITI's hooks off after the fifth launch within 120 seconds. Then run the same block and clear safe mode (section 7).

## 7. Respring-loop guard and safe mode (OITI)

| Command | What it does | Where |
| --- | --- | --- |
| `cat /var/mobile/Library/Preferences/OITISafeMode.plist` | Shows whether safe mode is active and why. An error means it is not active. | Phone |
| `cat /var/mobile/Library/Preferences/OITIBootLog.plist` | Shows the recent SpringBoard launch times the guard counts. | Phone |
| `rm /var/mobile/Library/Preferences/OITISafeMode.plist` | Clears safe mode. Respring afterwards. | Phone |
| `rm -f /var/mobile/Library/Preferences/OITISafeMode.plist /var/mobile/Library/Preferences/OITIBootLog.plist` | Clears safe mode and the launch history. Respring afterwards. | Phone |
| `grep -e GUARD -e SAFE /tmp/OITIDebug.log` | The guard's decisions. | Phone |
| `cat /var/mobile/Library/Preferences/OITIRespringIntent.plist` | The marker OITI's settings leave just before they respring (Respring button, Clear Safe Mode). The guard deletes it on the next launch, so an error here is normal. † | Phone |

Since batch 2 (build `OITI-exp-2026-11-02-a`, reported working on the phone; the loop-trip check was not itemized) the guard records the launch and decides before `preferencesChanged()`, so a crash inside the preference reload now trips safe mode too; the commands and log lines on this page are unchanged. Safe mode also shows as a banner at the top of every OITI settings page, with a **Clear Safe Mode & Respring** button (`experiments` build `OITI-exp-2026-10-20-a`). A respring started from OITI's own Respring button or that button is not counted as a possible crash: the guard logs `respring requested from OITI settings N s ago: launch not counted, history cleared`. A respring from anywhere else (`sbreload`, another tweak, Dopamine) still counts.

Test the marker. After each respring wait for the Island, then reopen Settings > Insula and tap Respring again. Do this six times about 20 seconds apart, then:

```
grep -e GUARD -e SAFE /tmp/OITIDebug.log | tail -n 20
```

Every launch after the first should say `launch not counted`, and there should be no `TRIPPED`. Then check that a real loop is still caught: run `sbreload` over SSH five times, about 10 seconds apart. The fifth launch should log `TRIPPED`, OITI's changes disappear, and the banner appears on the settings pages. Tap **Clear Safe Mode & Respring** and confirm OITI's changes return.

Deliberately trip the guard. This fakes four recent launches, so the next respring is the fifth:

```
NOW=$(date +%s)
cat > /var/mobile/Library/Preferences/OITIBootLog.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>launches</key><array>
<real>$((NOW-30))</real><real>$((NOW-20))</real><real>$((NOW-15))</real><real>$((NOW-10))</real>
</array></dict></plist>
EOF
chown mobile:mobile /var/mobile/Library/Preferences/OITIBootLog.plist
sbreload
```

After about 10 seconds, `grep -e GUARD -e SAFE /tmp/OITIDebug.log` should show `TRIPPED`, and the Island should lose OITI's changes. Then clear safe mode with the `rm -f` row above and respring.

## 8. Island spoof (MobileGestalt)

Turn the Island on or off with the Island on/off switch on the main OITI settings page, never by editing files.

| Command | What it does | Where |
| --- | --- | --- |
| `cat /var/mobile/Library/Preferences/OITIGestaltBackup.plist` | Shows the restore backup. Healthy for this phone: `OriginalValuePresent` false and `CaptureSuspect` true. | Phone |
| `grep GESTALT /tmp/OITIPrefsDebug.log` | Every capture, write and repair of the cache. | Phone |
| `grep -a -A2 ArtworkDeviceSubType /var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist` | Shows the Island value in the cache (2556 means on). † | Phone |
| `cp /var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist /var/mobile/OITI-MobileGestalt-island-on.plist` | Takes a snapshot of the cache. Do this before any risky test. | Phone |
| `cp /var/mobile/OITI-MobileGestalt-island-on.plist /var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist` | Puts the snapshot back (the Island-on state). Then run `sbreload`. | Phone |
| `/var/jb/usr/libexec/OITIRestoreGestalt` | Runs the restore helper by hand, the same one the uninstall script runs. Then run `sbreload`. † | Phone |

## 9. Packages on the phone

| Command | What it does | Where |
| --- | --- | --- |
| `dpkg -l "com.wilburt.*"` | Lists the installed OIT packages and their versions. | Phone |
| `dpkg -r com.wilburt.oits` | Removes OITS. † | Phone |
| `dpkg -r com.wilburt.oiti` | Removes OITI. Runs the Island restore helper. Remove OITI before OITCore. † | Phone |
| `dpkg -r com.wilburt.oitinspector` | Removes OITInspector. † | Phone |
| `dpkg -r com.wilburt.oitcore` | Removes OITCore. Do this last. † | Phone |

Run `sbreload` after removing anything.

## 10. Git and GitHub

The repo folder is `~/OITUI` on the Arch PC and `~/theos-projects/OITUI` on the Mac. Run these inside it.

Go to the repo:

| Command | What it does | Where |
| --- | --- | --- |
| `cd ~/OITUI` | Goes to the repo. | Arch PC |
| `cd ~/theos-projects/OITUI` | Goes to the repo. | Mac |

Start a work session:

| Command | What it does | Where |
| --- | --- | --- |
| `git fetch --prune origin` | Updates what git knows about GitHub. | Arch PC, Mac |
| `git switch main` | Switches to main. | Arch PC, Mac |
| `git pull --ff-only` | Brings the current branch up to date and refuses to create merge commits. | Arch PC, Mac |
| `git switch experiments` | Switches to the working branch. | Arch PC, Mac |
| `git status --short --branch` | Shows the branch and uncommitted changes. | Arch PC, Mac |
| `git stash list` | Lists stashed work. | Arch PC, Mac |
| `git branch -vv` | Lists branches and what they track. | Arch PC, Mac |
| `git log --oneline -5` | The last five commits. | Arch PC, Mac |
| `git diff --stat` | Shows which files changed and by how much. | Arch PC, Mac |

Save your work on `experiments`:

| Command | What it does | Where |
| --- | --- | --- |
| `git add -A` | Stages every change. Read `git status --short` first. | Arch PC, Mac |
| `git commit` | Opens your editor to write the commit message. | Arch PC, Mac |
| `git push` | Uploads the branch. | Arch PC, Mac |

Unpack a downloaded file bundle (run from any folder):

```
tar -xzf "$(command ls -t ~/Downloads/oitui-*.tar.gz | head -n 1)" -C ~/OITUI
```

```
tar -xzf "$(command ls -t ~/Downloads/oitui-*.tar.gz | head -n 1)" -C ~/theos-projects/OITUI
```

The first is for the Arch PC, the second for the Mac. Each unpacks the newest `oitui-*.tar.gz` in Downloads into the repo.

Land tested work on `main` (squash merge):

| Command | What it does | Where |
| --- | --- | --- |
| `gh pr create --base main --head experiments --fill` | Opens a pull request using the commit messages. Only after the changes pass on the phone. | Arch PC, Mac |
| `gh pr view --web` | Opens the pull request in the browser. | Arch PC, Mac |
| `gh pr status` | Shows the state of your pull requests. | Arch PC, Mac |
| `gh pr merge --squash` | Squash-merges the pull request for the current branch. | Arch PC, Mac |

After the merge, make a fresh working branch from the updated `main`:

```
git fetch --prune origin
git switch main
git pull --ff-only
git branch -D experiments
git switch -c experiments
git push -u origin experiments
git rev-parse main experiments origin/experiments
```

The three hashes in the last line must match. If GitHub already deleted the remote branch, `git push -u` simply recreates it. `-D` is needed because a squash merge does not make the old branch look merged to git. Check the pull request shows as merged before running it.

GitHub login (once per computer):

| Command | What it does | Where |
| --- | --- | --- |
| `sudo pacman -S github-cli` | Installs the GitHub CLI. | Arch PC |
| `gh auth login` | Logs in to GitHub. | Arch PC, Mac |
| `gh auth setup-git` | Lets git use that login. | Arch PC, Mac |
| `gh auth status` | Shows who you are logged in as. | Arch PC, Mac |

One-time repository settings (†). Allows only squash merges and deletes merged branches:

```
gh api -X PATCH repos/realtweety/Tellus-OITUI -F allow_squash_merge=true -F allow_merge_commit=false -F allow_rebase_merge=false -F delete_branch_on_merge=true -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY
```

Releases are created only from tested work, and the packages are built by GitHub Actions, not on a Mac or the PC (`WORKFLOW.md`). OITCore and OITI ship together; do not ship OITS until it is verified. The current release is `v0.3.5` (OITI `0.3.5`; OITCore remains `0.1.0`).

**1. Push the release candidate** (Arch PC, fish; the archive is the delta Claude gives you):

```
cd ~/OITUI
git switch experiments
git status --short
tar -xzf ~/Downloads/oitui-v030-rc.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "v0.3.0 release candidate"
git push
git log --oneline -1
```

The release-note files are already gone from `experiments`. If one ever comes back, quote the pattern for fish (fish stops on an unmatched `*`): `git rm -f --ignore-unmatch 'RELEASE_NOTES_*.md'`.

**2. The normal CI run** (DEBUG build) must be green:

```
gh run list --branch experiments --limit 3
gh run watch
```

**3. Build the release packages** (`FINALPACKAGE=1`, OITCore and OITI). Try the manual run first:

```
gh workflow run release-oiti.yml --ref experiments
gh run list --workflow=release-oiti.yml --limit 3
gh run watch
```

GitHub only dispatches a workflow file that exists on the default branch. `release-oiti.yml` has been on `main` since 0.3.0, so the first line works. (For 0.3.0 the file existed only on `experiments` and the run answered `HTTP 404: workflow release-oiti.yml not found on the default branch`; a workflow file that is new on a branch needs the tag trigger instead. A release-candidate tag on the pushed commit builds it; delete the tag after the test):

```
git tag v0.3.0-rc.1
git push origin v0.3.0-rc.1
gh run list --workflow=release-oiti.yml --limit 3
gh run watch
```

Download and check the artifact (the step "Collect and check packages" in the run prints the file names and SHA-256 sums):

```
rm -rf ~/Downloads/oiti-rc
gh run download <run-id> -D ~/Downloads/oiti-rc
ls -lR ~/Downloads/oiti-rc
shasum -a 256 ~/Downloads/oiti-rc/*/*.deb
```

There must be exactly two files, `com.wilburt.oitcore_0.1.0...deb` and `com.wilburt.oiti_0.3.0...deb`, with no `debug` in the names. Then test **those** files, section 21. After the test, delete the candidate tag if you made one:

```
git push origin --delete v0.3.0-rc.1
git tag -d v0.3.0-rc.1
```

**4. Land it** (only after the test passed and we both agreed): `gh pr create --base main --head experiments --title "OITUI 0.3.0" --body "Polish release, see the release notes."`, review the diff (`gh pr diff`), `gh pr merge --squash`, then recreate `experiments` from `main` (the block above). Check that the squash commit has the same tree as the tested commit, so the tested `.deb` files are the release:

```
git rev-parse origin/main^{tree}
git rev-parse <the hash of the commit you tested>^{tree}
```

The two tree hashes must be identical. Then tag `main` and publish the Release with the tested files (the Release body is the only release note):

```
git switch main
git pull --ff-only
git tag -a v0.3.0 -m "OITUI 0.3.0"
git push origin v0.3.0
gh release create v0.3.0 --verify-tag --title "OITUI 0.3.0" --notes "<the release text>" ~/Downloads/oiti-rc/*/*.deb
```

Pushing the tag also runs the release workflow on the tagged commit (a second, untested build of identical sources). Do not attach that one; keep the artifact you tested. Always push the tag first and keep `--verify-tag` in the command: without it, `gh release create` makes a missing tag on the default branch's newest commit (0.3.1 was tagged on the 0.3.0 commit that way and the tag had to be moved). Use `--notes-file` with a file outside the repo (for example `~/oiti-0.3.0-notes.md`) if the text is long.

| Command | What it does | Where |
| --- | --- | --- |
| `git tag -l` | Lists existing tags. | Arch PC |
| `git show v0.1.0 --stat` | Shows what the v0.1.0 tag points at. | Arch PC |
| `gh release list` | Lists GitHub Releases. | Arch PC |
| `gh release view v0.2.5` | Shows a release and its attached files. | Arch PC |
| `gh workflow list` | Lists the workflows GitHub knows. | Arch PC |

Pre-releases (betas, not used for 0.3.0). Use a tilde version such as `0.2.0~beta.1` (sorts below `0.2.0`), tag `v0.2.0-beta.1`, and create the Release with `--prerelease`. If a tag or release is wrong, delete it with `gh release delete <tag> --cleanup-tag --yes` and build again.

## 11. Gotchas

- `defaults delete` does not exist on this phone. Write a value instead (`-int 0`).
- `dumpstate` must be defined again after every new SSH login.
- If a dump seems to do nothing, check `DiagnosticsLevel` first: at level 0 the dump trigger is ignored on purpose.
- The first `make package install` after changing OITCore headers must be in OITCore, before OITI or OITS.
- Never add a trailing `# comment` to a command you paste into the phone.
- `git branch -d` is the safe delete (it refuses unmerged branches). `-D` forces it, so use it only after a squash-merged pull request.
- Releases come from the Mac with `FINALPACKAGE=1`. Packages built on the Arch PC print arm64e ABI warnings and should not be published.
- After a squash merge GitHub deletes `experiments`. Recreate it with the block under "After the merge" before starting new work.
- Every OITI source file must be listed in `OITI_FILES` in `OITI/Makefile`. A file that is missing from the list builds fine but fails at link time with undefined symbols (the `Diagnostics/` files are listed there since the split's round 1).

## 12. Status bar layout (red `rdar:45025538` bar) and provider check

Build `0.1.1` (tag `OITI-0.1.1-rc1`) has a **Status Bar Layout** picker at the bottom of OITI's settings page (Automatic, Off, or a named layout). It only acts while the Island is on, and the hooks are off in safe mode. The provider is chosen when a status bar is built, so a changed layout needs a respring. Level 0 writes one `CHOICE` line per distinct provider choice. Level 1 adds a boot report, `LAYOUT`, `PROVIDER` lists and one `LIVE` line per status bar.

| Command | What it does | Where |
| --- | --- | --- |
| `grep -e SESSION -e SAFE /tmp/OITIDebug.log` | Shows the build tag and whether hooks are installed. Look for `READY hooks installed` and no `SAFE MODE`. | Phone |
| `grep CHOICE /tmp/OITIDebug.log` | The provider UIKit chose, what OITI returned and why. Works at level 0. | Phone |
| `grep LEARN /tmp/OITIDebug.log` | Whether this phone recorded its own native provider this launch, or why not. Level 0. † | Phone |
| `cat /var/mobile/Library/Preferences/OITINativeProvider.plist` | The recorded native provider (machine, provider, nativeBounds, os, build, time). Absent until a launch with the Island off has built a status bar. † | Phone |
| `grep STATUSBAR /tmp/OITIDebug.log \| tail -90` | The whole report, including `LIVE`, `LAYOUT` and `PROVIDER` lines. Needs level 1 (`DiagnosticsLevel`, section 5). | Phone |

Wait at least 2 minutes between resprings so the respring-loop guard (section 7) does not trip. If it does, clear it with the `rm` row in section 7 and respring once.

**Someone reports the red bar.**
1. They install the `.deb` and respring once. Automatic is the default.
2. If it is still red or looks wrong: Settings > Insula > Status Bar Layout, pick another layout, tap Respring, wait 2 minutes.
3. They run `grep CHOICE /tmp/OITIDebug.log` and send the output.

**Reading a `CHOICE` line.**
- `UIKit chose X`: the provider iOS picked for this screen. With the Island off this is the device's native provider; write it down. `nil` with the Island on is what the red bar looks like.
- `-> returning Y`: what OITI returned, with the decision text. `auto replaced ...` means OITI substituted the native provider.
- The decision text ends with `[native provider from learned record]`, `[... from table]` or `[... from width guess]`: which source gave the native provider `auto` used.
- To read a device's native provider: set Enable Dynamic Island off, respring, and read the line with `islandEnabled=0` (or read `OITINativeProvider.plist`, which holds the same answer once a launch with the Island off has built a status bar). The table in `OITINativeProviderNameForScreen` in `Tweak.xm` only needs an entry for a device whose log shows something the learned record cannot give.

**Reading a `LEARN` line** (†, build `OITI-exp-2026-10-20-b`). `LEARN recorded: native provider for <machine> is <class>` means the record was written; `LEARN record already holds ...` means nothing changed. `LEARN skipped: ...` says why nothing was recorded: the phone is not in the device table (an iPhone 8 Plus, for example: the line proves the code ran and nothing changes), UIKit chose nil or Fallback, a `UIStatusBarVisualProviderClassName` override is set, the MobileGestalt cache holds the spoofed 2556, or the cache is unreadable. Nothing is recorded in a launch that started with the Island on: turn the Island off, respring once and wait for the Island-off launch to finish building the status bar, then turn it back on. Delete the plist to forget the record (`rm /var/mobile/Library/Preferences/OITINativeProvider.plist`); it is not removed on uninstall.

**To set the layout from a terminal instead of the picker:**

```
defaults write com.wilburt.oiti.prefs StatusBarLayout -string off
```

Valid values are `auto`, `off`, or a `_UIStatusBarVisualProvider_*` class name from the `PROVIDER` lines. The phone's `defaults` has no delete mode, so write `auto` to go back. A wrong class can crash SpringBoard; after 5 launches in 120 s safe mode turns the hooks off, and the red bar returns but the phone stays usable.

## 13. Island Notifications (OITI 0.2.0)

Island Notifications shows each notification banner as an Island element. It is off by default. The switches and sliders are on Settings > Insula > Notifications and write the domain `com.wilburt.oiti.prefs`. Everything except the install lines below needs the Island on (OITI's spoof or real hardware); otherwise the stock banner stays.

| Key | Meaning |
| --- | --- |
| `islandNotificationsEnabled` | Show notifications in the Island (default off). |
| `islandNotificationStackEnabled` | Keep a bounded stack of up to four notices (default on). Off keeps only the newest notice; toggling off clears older visible items. The Settings page warns that this is experimental and unpolished. |
| `islandNotificationsHideBanner` | Fade the stock banner window while the Island element shows (default off). Only acts after the element registered. |
| `IslandNotificationsStyle` | 0 Compact, 1 Wide, 2 Expanded (default). Compact and Wide are experimental. |
| `IslandNotificationsDuration` | Seconds on screen, 2 to 10 (default 4). |
| `IslandNotificationsMessageLines` | Message lines before the ellipsis, 1 to 4 (default 2). |
| `IslandNotificationsCornerExtra` | Points added to the Island's corner radius while a notification shows, -4 to 8 (default 0). |
| `NotificationHaptic` | One short light haptic per banner request (default off). Independent of the other switches. |
| `NotificationTapDismisses` | Settings > Insula > Notifications > Dismiss When Tapped (default off). A tap on a notification notice removes it 0.25 s after the tap. Not for the Hello or a download. Off under Apple Mode. |

### Experimental stack (owner-tested on iPhone 8 Plus / iOS 16.7.16)

The stack keeps up to four notices, oldest to newest. The newest is the Island notification in the chosen Style; the older notices are small cards of their own below the Island (build `OITI-exp-2026-11-03-d`; before that they were compact cards inside the newest notice's card). A fifth notice evicts the oldest. Each notice has its own timer; its lifetime resets when moved to compact or promoted. Swiping removes that notice, and removing the newest promotes the newest survivor. Tapping opens that notice but leaves its Island item until timeout or swipe (unless Dismiss When Tapped is on). The owner has confirmed the stack appears; timing, overflow and the full interaction matrix still need additional checking.

Regression checklist for a new build:

1. With Expanded selected, send two different notifications close together. Confirm the first becomes Compact and the second is Expanded.
2. Send four, then a fifth. Confirm the oldest disappears and the other four remain in newest-first order.
3. Swipe away the newest and confirm the newest survivor expands. Swipe an older compact item and confirm the others stay in place.
4. Tap a specific notice and confirm it opens the matching conversation/app, remains in the Island, and can still be swiped away.
5. Repeat in Compact style and confirm all four are compact. Check that demoted items receive a fresh visible lifetime.
6. Turn **Stack Multiple Notifications** off while notices are visible. Confirm the newest remains, older items clear, and each new notice replaces the previous one. Then turn Island Notifications off and confirm the stack clears, any hidden stock banner is restored, and new notifications use the stock path.
7. Check `/tmp/OITIDebug.log` for `STACK`, `AUTH`, `TAP`, `SWIPE`, and any `GUARD caught` lines.

The owner tested the current design on iOS 16.7.16, but real Dynamic Island hardware, other iOS builds, Compact/Wide styles and extended timeout behavior remain open. Leave the safe-mode guard enabled and allow two minutes between resprings.

**Reporting a problem (testers).** First raise the log level, wait 2 minutes after the respring (safe mode counts quick launches), trigger one notification, then read the log:

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1
```

```
sbreload
```

```
grep -E "SESSION|SAFE|NOTIF|ELEMENT" /tmp/OITIDebug.log | tail -80
```

Send that output, plus your device, iOS version and jailbreak. The `NOTIF banner request` lines contain the first characters of your notification titles and messages, so read them before sharing. Afterwards set the level back:

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0
```

**What a good run looks like.**

| Command | What to look for | Where |
| --- | --- | --- |
| `grep -E "SESSION\|SAFE" /tmp/OITIDebug.log` | The build tag `OITI-0.2.0`, `READY hooks installed` and no `SAFE MODE`. | Phone |
| `grep -E "banner hook\|promotion guard" /tmp/OITIDebug.log` | `banner hook installed on ...` and `promotion guard installed ...` (also at level 0). `NOT installed` plus `CANDIDATES` lines means this iOS version needs a code change. | Phone |
| `grep -E "banner request\|registered\|haptic played" /tmp/OITIDebug.log \| tail` | One `banner request` and one `registered` per notification (level 1); `haptic played` if the haptic is on. | Phone |
| `grep -E "GUARD\|GESTURES\|TOUCH\|TAP\|tap ran\|SWIPE\|open app" /tmp/OITIDebug.log \| tail` | `GESTURES attached` per notification; after a tap `TAP on the notification element` and `tap ran -_executeDefaultAction:` (the fallback lines `tap: no matching stock banner` / `open app` mean the stock banner was already gone); `SWIPE up` after a swipe. A `GUARD caught` line is a bug report. | Phone |

If a notification ever shows as a stock banner with the feature on, check the `ELEMENT` lines: `no SAUISystemApertureManager seen yet`, `missing class` and `element creation is off` are the safe failure paths.

**Developer tools** (need `DiagnosticsLevel` 1; details in `DIAGNOSTICS.md`). Show a test element without a real notification:

```
touch /tmp/OITIPoC.trigger
```

Try different text (title, message, bundle id, subtitle, one per line; empty lines are skipped), for example a long message, no title, or a subtitle:

```
printf 'Alex\nThis is a much longer message to see how the Island handles several lines of text without cutting it off in a bad way, even with a very long word like supercalifragilisticexpialidocious\ncom.apple.MobileSMS\n' > /tmp/OITIPoCSample.txt
```

```
printf '\nOnly a message and no title at all\ncom.apple.MobileSMS\n' > /tmp/OITIPoCSample.txt
```

```
printf 'Alex\nSee you at 7\ncom.apple.MobileSMS\nWeekend Plans\n' > /tmp/OITIPoCSample.txt
```

```
rm -f /tmp/OITIPoCSample.txt
```

Show where each view landed (about 1 s after a test element appears):

```
grep -E "VIEWS|layout variant|GUARD caught" /tmp/OITIDebug.log | tail -12
```

Force a layout variant, ignoring the Style picker (1 compact, 3, 4, 5 expanded, 6 wide; write -1 to turn the override off):

```
defaults write com.wilburt.oiti.prefs IslandNotificationsDevLayout -int 6
```

Stop the Island element from running at all (turn both switches off in settings, or):

```
defaults write com.wilburt.oiti.prefs islandNotificationsEnabled -int 0
```


## 14. Live settings check (builds `OITI-exp-2026-10-21-a` and `-b`)

Color, opacity, outline hiding and the custom banner position now apply while the setting changes, with no respring. The Island has to be on screen to see the first three, so start a timer first (Clock app, or ask Siri for one).

1. Settings > Insula > Color and Opacity. Turn on **Use Custom Color** and drag Red, Green and Blue: the Island background should follow the slider while it moves. Turn the switch off: the Island goes back to black.
2. Turn on **Use Custom Opacity** and drag **Opacity** (the slider used to be labelled "Blue"). The Island should fade and change as you drag, then return to normal when the switch goes off. (Before build `OITI-exp-2026-11-01-a` the same slider also set the custom color's alpha; the color is now always opaque, see section 20.)
3. Root page: switch **Disable Island Outline** on and off. The outline should hide and come back live.
4. Settings > Insula > Notifications: turn on **Use Custom Notification Position** and change X and Y. A banner window that already exists moves immediately; otherwise the next banner appears at the new position. Turning the custom position **off** only takes effect on the next banner, because OITI does not know the original frame.

5. Bottom of the main OITI page: the line under the credit should read `OITI version 0.2.0-1+debug` for a debug build, or `0.2.0` for a release package. It comes from the package database (`/var/jb/var/lib/dpkg/status`). If Settings is not allowed to read that file it shows the version taken from `control` at build time with `(built-in)` after it, which for a debug build lacks the `-1+debug` part.

6. Settings > Insula > Scale, **Use Custom Scale** (build `OITI-exp-2026-10-21-b`). The width and height sliders are relative to Apple's size now, so 1.0 is the stock Island. With the switch on and both sliders at 1.0, the Island must look the same as with the switch off, **position included**: turn it on and off and confirm nothing moves. Then change the sliders: below 1.0 shrinks the Island and its content, above 1.0 grows them. **Reset Scale** puts both back to 1.0. Anyone who had Custom Scale on before this build starts at 1.0 (the old values are not carried over).
7. Apple Mode, main page, the switch under **Enable Dynamic Island**. Set a few customizations first (a custom color, Island size 0.65 / 0.70, Use Custom Position, Island Notifications on). Turn **Apple Mode** on: a blue banner appears at the top of every page, and the Island should go back to the stock iOS one without a respring (custom color and size gone, notification stack cleared, banners back to the system banner). **Enable Dynamic Island**, Use Custom Position, Use Custom Notification Position (both stay on in Apple Mode since 0.3.0), Status Bar Layout and safe mode must keep working as set. On another page the banner has **Turn Off Apple Mode**. Turn it off and every customization must return exactly as it was. Log lines: `grep -e "Apple Mode" /tmp/OITIDebug.log` shows `PREF Apple Mode ON: ...` and `OFF`.

Check the log (level 1 shows COLOR, level 2 shows TOUCHPASS):

```
grep -e COLOR -e TOUCHPASS -e PREF /tmp/OITIDebug.log | tail -n 20
```

Report anything that only changes after a respring, and anything that fails to return to stock when its switch is turned off.

## 15. Element crash recovery check (build `OITI-exp-2026-10-21-c`)

While an OITI Island element is on screen, `/var/mobile/Library/Preferences/OITILiveElement.plist` exists. If SpringBoard ends while it does, the next launch keeps Island notifications and the startup animation off for 120 seconds and uses the stock banner. Test it by killing SpringBoard on purpose while a notice is showing.

| Command | What it does | Where |
| --- | --- | --- |
| `cat /var/mobile/Library/Preferences/OITILiveElement.plist` | The breadcrumb: time, pid, reason, build. Present only while an element is live. | Phone |
| `grep RECOVERY /tmp/OITIDebug.log` | The recovery decisions. Level 0. | Phone |
| `killall -9 SpringBoard` | Simulates a crash. | Phone |

Steps:

1. Settings > Insula > Notifications: turn **Island Notifications** on and set the duration to 15 seconds. Make sure Apple Mode is off.
2. Over SSH, confirm the breadcrumb is absent: `cat /var/mobile/Library/Preferences/OITILiveElement.plist` should say no such file.
3. Type `killall -9 SpringBoard` in the SSH session but do not press Enter. Make a notification arrive (a message from another device, or a timer). While the Island notice is showing, press Enter. In a second SSH session you can also check that the breadcrumb exists during the notice.
4. After the respring, wait for the Island and log in again: `grep RECOVERY /tmp/OITIDebug.log | tail -n 5` should show `RECOVERY the previous SpringBoard ended while an OITI Island element was live`, and no breadcrumb file should exist.
5. Within 120 seconds, make another notification arrive. It must appear as the **stock banner**, and the log should show `RECOVERY: notification is not shown as an Island element (N s left)`. Everything else in OITI (position, size, color) keeps working.
6. After 120 seconds, a new notification must be an Island notice again, and the log shows `RECOVERY window is over`.
7. Negative check: with a notice on screen, use OITI's own **Respring** button. The log should say `RECOVERY not needed: SpringBoard was restarted from OITI's settings`, and the first notification afterwards must be an Island notice at once.
8. Check that a normal notice that expires on its own leaves no breadcrumb: wait for it to disappear, then `cat` the file again (no such file).

Note: a respring from anywhere other than OITI's settings while a notice is on screen (`sbreload`, another tweak) also counts as a dirty exit and opens the window. That is expected and costs only 120 seconds of stock banners.

## 16. Download progress check (builds `OITI-exp-2026-10-21-d` to `-j`)

Stage 1 has one source, a simulated download (stage 2 adds App Store downloads and the percentage-only look: section 18). Settings > Insula > **Download Progress** has the switch, the two return-to-idle limits, the test size and the Start and Stop buttons. Everything is off by default, and Apple Mode hides it.

| Command | What it does | Where |
| --- | --- | --- |
| `grep DOWNLOAD /tmp/OITIDebug.log` | Start, finish, limit and removal decisions. Level 0. | Phone |

Steps:

1. Turn on **Show Download Progress**, leave both limits on Never, set the test size to 800 MB, tap **Start Test Download**. With Style **Minimal** (the default; OITI's own pill since build `-h`, matched to the Island since `-j`) a black pill should grow from the top of the Island, starting at the Island's own top edge and centered on it, with the Island's height kept empty at the top (like the expanded Island's sensor row) and, under it, as the owner designed it: the header `App Store - Test Download` centered; the downloaded size centered above the bar; the row with the speed on the left of the bar, the rounded blue bar in the middle and the percentage on the right; and the total size centered under the bar. An unknown total shows `?` and an unknown percentage `…`. The numbers update about twice a second, with the speed drifting between about 2 and 28 MB/s. **Settings > Insula > Download Progress > Minimal Size** has **Width**, **Bottom padding** and **Move up or down** sliders that apply while the pill is showing. Play music or start a timer first and check that the pill still covers the Island completely and lines up with its top edge. The log says how the Island was found: `grep DOWNLOAD /tmp/OITIDebug.log | tail -n 6` shows `island={{x, y}, {w, h}} (the Island's pill view (N candidates) | computed from the stock size ...) -> pill={...}`. If the pill's top edge does not line up with where the Island is, send that line and what you see, or use **Move up or down** meanwhile. Swipe the pill up to dismiss it. If no pill appears at all (build `-h` showed nothing), run `grep DOWNLOAD /tmp/OITIDebug.log | tail -n 15` and send the output. Build `-i` creates the pill's window in the Island's own window scene and writes `progress pill up for ...` plus two `pill shown:` and `pill 0.8 s later:` lines with the window's hidden flag, scene, level, whether the pill is in that window, its alpha and its frame, which says exactly why it is or is not on screen. If even `test download started` is missing from the log, the Start button never reached SpringBoard (check for a safe-mode banner or Apple Mode). **The bar must stay on screen well past your Island Notifications duration**: in build `-d` it disappeared after about that many seconds because the system's own alert timer ended it and OITI was never told. Leave the test running for a full minute and watch.
2. Let it finish: the bar turns green with `Download complete · 800 MB` for about 3 seconds, then the Island returns to idle. Check the compact state too (for example, open an app so the Island shows compact): it should show the app icon and a percentage.
3. Return to idle by size: set **After this much is downloaded** to 100 MB and start a test. At about 100 MB the Island should go idle and the log should say `limit reached (... downloaded)`. The download carries on in the background. Tap Start again after Stop: the bar returns.
4. By time: set the size limit back to Never, **After this long on screen** to 20 s, start a test. The Island should go idle after 20 seconds.
5. Swipe the bar up: it must go away and stay away until the next Start. Tapping **Start Test Download** while the test is still running counts as a next start and brings the bar back.
6. **Stop Test Download** while the bar is up: it should disappear at once.
7. Switch **Show Download Progress** off during a test: the bar goes. Switch it back on: it returns, because the test is still running. Do the same with **Apple Mode**.
8. With Island Notifications on, let a notification arrive during a test. Note what happens (the download should become a compact card or be replaced, depending on the stack setting; see the known limits in `OVERVIEW.md`) and report anything odd.
9. Crash check: during a test run `killall -9 SpringBoard`. After the respring there is no bar (the test lives in memory), and the log should show the element recovery line from section 15.

10. Settings no longer crash when a choice is picked (the Style picker here, **Style** on the Notifications page and **Status Bar Layout** on the main page all crashed Settings before, because the choice row kept its label and its specifier under one key). Pick a value in each and confirm Settings stays open and shows the new choice. Then switch **Style** to Detailed during a test: the bar should be replaced by the larger one with the name "Test Download" and a line like `212 MB of 800 MB · 9.4 MB/s`. Switch back to Minimal.
11. If the bar ever disappears on its own, `grep DOWNLOAD /tmp/OITIDebug.log` should show `the progress element left the screen after N s but nothing in OITI removed it, so the system ended it (drop 1 of 5)`, and the bar comes back after 1.5 s (then 4.5, 13.5 and 30 s on later drops, and it stops after five). Report that line and its time.

Report: layout problems (clipped text, bar too tall or too short), a speed or size that looks wrong, anything that stays on screen after Stop, and any stutter in other Island animations while the bar updates.

## 17. Install progress dump (build `OITI-exp-2026-10-24-c`)

Download Progress stage 2, step 1: a read-only dump of what SpringBoard exposes about a real install. It does not change anything on screen and needs `DiagnosticsLevel` 1. Line format and how to read it: `DIAGNOSTICS.md`, "OITI install progress dump". The output carries the tag `INSTALL`.

Set up once. Turn Auto-Lock off for the test (Settings > Display & Brightness > Auto-Lock > Never) so the screen stays on while the samples run, and keep the phone on the Home Screen page that shows the downloading icon.

| Command | What it does | Where |
| --- | --- | --- |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1` | Turns dumps on. | Phone |
| `sbreload` | Applies it. Wait about 10 seconds afterwards. | Phone |
| `defaults write com.wilburt.oiti.prefs InstallDumpSamples -int 6` | Samples after the snapshot (default 6, 0 to 30). | Phone |
| `defaults write com.wilburt.oiti.prefs InstallDumpIntervalSeconds -float 2` | Seconds between samples (default 2, 1 to 10). | Phone |
| `defaults write com.wilburt.oiti.prefs InstallDumpCallGetters -bool true` | Second pass only: also call declared property getters of private objects. Default off; build `-a` crashed SpringBoard calling methods by name. Leave it off for the first runs. | Phone |

Define the helper once per SSH login. It is forgotten when you log out, so define it again after reconnecting (a respring alone does not end your session). It writes a label into the log and asks for one install dump:

```
installdump() { echo "$(date '+%m-%d %H:%M:%S') [MARK] $1" >> /tmp/OITIDebug.log; touch /tmp/OITIInstallDump.trigger; }
```

One run takes the snapshot at once and then the samples, so about 12 seconds with the defaults. Wait for `=== END` before the next run and before collecting the log (a log collected mid-run is missing the samples):

```
grep INSTALL /tmp/OITIDebug.log | tail -n 3
```

Runs, in this order. Use a big app (1 GB or more) so the download lasts. The `sleep 15;` form gives you time to go back to the Home Screen after pressing Enter; make sure the downloading icon is visible on the page you are on.

| Command | Phone state | Where |
| --- | --- | --- |
| `installdump idle-nothing-installing` | Nothing downloading. A baseline to compare against. | Phone |
| `sleep 15; installdump appstore-downloading-early` | An App Store download is running, a few percent in, icon visible on the Home Screen. | Phone |
| `sleep 15; installdump appstore-downloading-later` | The same download, 20 percent or more further on. | Phone |
| `sleep 15; installdump appstore-paused` | Tap the icon on the Home Screen to pause the download first. Resume it afterwards. | Phone |
| `sleep 15; installdump appstore-installing` | Optional: the last moments, when the icon says Installing. | Phone |

Later, the same way (use the label to say what it is): `appstore-update-downloading` for an app update (start it from the App Store Updates tab) and `testflight-installing` for a TestFlight install.

Collect the result. The first command pulls out the useful lines; the second copies the file to the PC (it contains the names of the apps being installed, so read it before sharing):

```
grep -e MARK -e INSTALL /tmp/OITIDebug.log > /tmp/OITIInstall.txt
```

```
scp -P 2222 root@127.0.0.1:/tmp/OITIInstall.txt ~/Downloads/OITIInstall.txt
```

For a short paste instead of the file (the verdicts and sample summaries only):

```
grep -e MARK -e "INSTALL.*VERDICT" -e "INSTALL.*SUMMARY" -e "INSTALL.*PROGRESS " /tmp/OITIDebug.log | tail -n 80
```

Other greps:

| Command | What it shows | Where |
| --- | --- | --- |
| `grep "INSTALL.*CANDIDATE" /tmp/OITIDebug.log` | The apps, placeholders and icons that look like an install. | Phone |
| `grep "INSTALL.*CLASSPROBE" /tmp/OITIDebug.log` | Which guessed classes exist and their progress-related methods. | Phone |
| `grep "INSTALL.*ICONVIEW" /tmp/OITIDebug.log` | The Home Screen icon views that report progress. | Phone |
| `grep "INSTALL.*HINT" /tmp/OITIDebug.log` | Says when no icon views were found (wrong page, or Home Screen not showing). | Phone |
| `grep "INSTALL.*ERROR" /tmp/OITIDebug.log` | Any exception the dump caught. | Phone |

If a run prints nothing, check `DiagnosticsLevel` first (`install dump request ignored` appears only for the notification, and the trigger file does nothing at level 0), then `grep SESSION /tmp/OITIDebug.log | tail -n 2`. When you are done, set the level back with `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0` and run `sbreload`. A second class query on whatever the dump finds works as before (section 6: put the class names in `/tmp/OITIClassQuery.txt`, then `dumpstate classq-X`).

## 18. App Store downloads and the percentage-only look (build `OITI-exp-2026-10-26-a`; the App Store source, the Cancelled state and the Minimal look's check animation have been checked on the owner's phone; TestFlight is not confirmed and the Detailed look has no completion check yet)

Download Progress stage 2. Settings > Insula > **Download Progress** has a new group, **App Store Downloads**, with **Show App Store Downloads**. It needs **Show Download Progress** on too. Both are off by default, Apple Mode switches them off and safe mode never starts the source. App Store downloads report a percentage only (the install dump found no byte counts), so the bar shows the percentage and an estimate of the time left, and no sizes or speed. Section 17 is the read-only dump this was designed from.

| Command | What it does | Where |
| --- | --- | --- |
| `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1` then `sbreload` | Level 1 logs the App Store source (tracking, pause, finish). | Phone |
| `grep DOWNLOAD /tmp/OITIDebug.log \| tail -n 40` | The source and tracker lines (`DIAGNOSTICS.md`, "OITI App Store download source"). | Phone |
| `defaults write com.wilburt.oiti.prefs DownloadTestFractionOnly -bool true` then `sbreload` | Developer key: **Start Test Download** reports a whole-percent fraction only, to try the percentage-only look without a real download. `-bool false` and `sbreload` go back to bytes. | Phone |

Steps:

1. Percentage-only look with the test download. Turn on `DownloadTestFractionOnly` (above), leave the size limit on Never, tap **Start Test Download**. Minimal: header `App Store - Test Download`, `Downloading` above the bar, the percentage on the right, nothing on the left, and under the bar `~N s left` (it appears after the percentage has moved a few times). Detailed: a line under the bar like `Downloading · ~1 min left` (`Downloading` alone before the estimate exists; since 0.3.5 it no longer repeats the percentage, which is the label on the right). At the end the Minimal text fades into a green check (Detailed: `Download complete`); stop it with **Stop Test Download** instead and the bar turns red with `Cancelled` for a moment. The **size** limit does nothing in this mode (set it to 100 MB and check); the **time** limit works. Turn the key off and confirm the byte look is unchanged.
2. A real App Store download. Turn on **Show Download Progress** and **Show App Store Downloads**, set DiagnosticsLevel 1, start a new install of a large app (1 GB or more) and stay on the Home Screen. Within about a second the bar should appear with the header `App Store - <app name>`, `Downloading`, a percentage that rises in whole steps and an estimate after a few steps. The log should show `App Store source on`, then `tracking <bundle ID> (<name>) at N% (installPhase=... installState=... ...)`.
3. Pause: tap the downloading icon to pause. The bar should say `Paused` with no estimate. The log shows `paused at N% (...)`: please report that line, its `progressPaused` and `placeholderPaused` values tell which one reflects a pause. If neither changes the bar will not say Paused and the number just stops; report that too. Resume: `resumed`, and `Downloading` again.
4. The end: let it finish. Expect the completion animation in the Minimal look (the text fades, the bar contracts into a green circle and a white check is drawn in it, about 0.8 s; with Reduce Motion on it appears at once) or `Download complete` in Detailed, held for about 3 seconds, then the Island returns to idle, and the log shows `left the placeholder list at N%: complete (app installed: yes)`. Report how long it took from the last percentage change to that line (the earlier dump saw the fraction sit at 76 percent while the install phase changed).
5. Cancel: start another download and cancel it (press and hold the icon, Cancel Download, or remove the placeholder). After the 3 s grace the bar turns red with `Cancelled` for about 1.6 s and then goes (Detailed: `Download cancelled`), and the log says `cancelled (app installed: no)`. Switching the feature or the source off mid-download still removes the bar at once (the log says `dropped`).
6. An app update (Updates tab) and a TestFlight install: report whether the bar appears. If it does not, run the install dump (section 17) with the labels `appstore-update-downloading` and `testflight-installing`: an update of an installed app may not be a placeholder at all.
7. Two downloads at once: the header reads `2 downloads` (checked; any count above one reads `N downloads`) with the mean percentage.
8. Switch **Show App Store Downloads** (and then **Show Download Progress**, and **Apple Mode**) off during a download: the bar goes and nothing crashes; on again, it returns while the download is still running.

Report: a bar that never appears (and the `DOWNLOAD` lines), a wrong percentage compared with the icon's ring, an estimate that is far off or jumps, anything that stays on screen after the download is gone, and any respring.

## 19. Module split checks (v0.3.0, one per round)

Each round of the `Tweak.xm` split is built and checked on its own before the next one starts. Behavior must not change, so the check is: it builds, nothing looks different, and the module's own features still work. The build tag stays `OITI-exp-2026-10-26-a` during the split, so tell builds apart by the `[MARK]` lines below.

Before building, run the mechanical check from the repo root (it needs only `python3` and `git`, no phone). `--old HEAD` compares with the last commit, so run it before committing the round; after the commit use `--old HEAD~1`. If several rounds are ever left uncommitted, `HEAD` stays at the last commit, so the check covers every round since then and needs one `--allow-wrapper NAME` for each `%init` wrapper added in those rounds (so far `OITIInstallIslandSizeHooks`, `OITIInstallResearchHooks`, `OITIInstallDiagnosticHooks` and `OITIInstallStatusBarHooks`). It must print `RESULT: OK`:

```
cd ~/OITUI
python3 tools/check_split.py --old HEAD
```

Optional extra check (Logos syntax and hook count): `git clone https://github.com/theos/logos ~/logos`, then add `--logos ~/logos/bin/logos.pl`.

Build and install (Arch PC; section 3 has the Mac version). Run `make clean package` first if the build prints errors about missing files: every source file must be listed in `OITI_FILES` in `OITI/Makefile`.

```
cd ~/OITUI/OITI
make clean package
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

### Round 1: Diagnostics (files in `OITI/Diagnostics/`)

Level 0 (normal install). Nothing may look different and no dump machinery may run:

```
echo "$(date '+%m-%d %H:%M:%S') [MARK] round1-level0" >> /tmp/OITIDebug.log
sbreload
```

Wait 15 seconds, then:

```
sed -n '/round1-level0/,$p' /tmp/OITIDebug.log | grep -E 'SESSION|CHECK|DUMP|STATUSBAR|trigger polling'
```

Expected: `SESSION` lines ending in `READY hooks installed`, `CHECK` lines, no `trigger polling started` and no `DUMP` lines. Stock look, banners and Settings pages as before.

Level 1 (dumps on):

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1
echo "$(date '+%m-%d %H:%M:%S') [MARK] round1-level1" >> /tmp/OITIDebug.log
sbreload
```

Wait 15 seconds, then:

```
sed -n '/round1-level1/,$p' /tmp/OITIDebug.log | grep -E 'trigger polling started|STATUSBAR (BEGIN|END)|BEGIN #|END #'
```

Expected: `trigger polling started`, then `STATUSBAR BEGIN reason=boot` and `STATUSBAR END reason=boot`, then an `auto-baseline` dump (`=== BEGIN #1 reason=auto-baseline ===` and its `END`) a few seconds after the Island first lays out.

The dump trigger, the install dump trigger, the Darwin notification and the test element (define `dumpstate` and `installdump` first, sections 6 and 17):

```
dumpstate round1-dump
sleep 4
touch /tmp/OITIPoC.trigger
sleep 4
installdump round1-install
sleep 20
notifyutil -p com.wilburt.oiti/Dump
sleep 4
sed -n '/round1-dump/,$p' /tmp/OITIDebug.log | grep -E 'reason=|=== (BEGIN|END)'
```

Expected: a `trigger-file` dump (`BEGIN #2` to `END #2`), a hello element on the Island for a few seconds, an `INSTALL` run `=== BEGIN #1 reason=trigger-file ... ===` through its `END`, and a `darwin-notification` dump. Then compare one dump with an older one: `grep -c METRICS /tmp/OITIDebug.log` should be well above zero and the `METRICS multiplier` line should show your Island size settings.

Back to normal:

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0
sbreload
```

Report: a build error (the first lines of it), a missing expected line above, a dump that never starts, or anything on screen that looks different from before the split.

### Round 2: DownloadProgress (files in `OITI/DownloadProgress/`)

Run the check and the build from the top of this section. The full download checks are sections 16 and 18; this is the short version. Settings > Insula > **Download Progress** has the switches. Nothing may look or behave differently from before the split.

1. Switch **Show Download Progress** off (the default). Open the Download Progress page and the Style picker: no crash, and the Island looks stock.
2. Switch it on, Style **Minimal**, test size 800 MB, tap **Start Test Download**. The black pill appears under the Island, the bar runs with speed, size and percentage, and at the end it turns into the green check and goes away.
3. Start another test and swipe the pill up: it goes and stays away. **Start Test Download** while it runs brings it back. **Stop Test Download** removes it at once.
4. Style **Detailed**, start a test: an Island element with the app icon, the headline and the bar with its text line; at the end it turns green with `Download complete`, then the Island returns to idle.
5. Switch **Show Download Progress** off during a test (the bar goes), on again (it returns); the same with **Apple Mode**.
6. Switch **App Store Downloads** on. Start a real App Store download (a small free app): the percentage follows the App Store's. Pause it, resume it, cancel a second one, let a third finish. Each ends the way section 18 describes.
7. With Island Notifications on and Style **Detailed**, send a notification during a test download: the stack behaves as before the split.

```
grep DOWNLOAD /tmp/OITIDebug.log | tail -30
```

Expected: `DOWNLOAD started`, `progress element up` (Detailed) and `finished` or `cancelled` lines for each run above, and no `the system ended it` line.

Report: a build error (the first lines), a step above that behaves differently from before the split, or a crash or respring.

### Round 3: IslandSize (file in `OITI/IslandSize/`)

Run the check (`python3 tools/check_split.py --old HEAD --allow-wrapper OITIInstallIslandSizeHooks`) and the build from the top of this section. This module is the Island's position, size, scale and appearance, so a visual pass is the check: for each step, compare with how it looked before the split. Settings > Insula, main page unless a page is named.

1. Every setting at its default (or **Apple Mode** on): the Island looks stock, and a banner drops from the stock position.
2. **Scale** page, **Island Size**: drag **Island Width** and **Island Height**; the Island resizes live without a respring and returns to stock at 1.0 (**Reset Island Size to 1.0**).
3. **Scale** page, **Custom Island Scale**: switch on **Use Custom Scale** and drag **Width (X)** and **Height (Y)**; the whole Island scales around Apple's own size and returns at 1.0 (**Reset Width and Height to 1.0**).
4. (The Fix Island Position switch was removed in 0.3.0.) **Custom Island Positioning**: **Use Custom Position** with **X Position:** and **Y Position:**, and **Save**.
5. **Notifications** page (the Fix Notification Positioning switch was removed in 0.3.0): **Custom Notification Positioning** (**Use Custom Notification Position**, X and Y, **Save**). Send yourself a notification; the banner appears where the setting says.
6. **Color and Opacity** page: **Use Custom Color** with Red, Green and Blue, and **Use Custom Opacity**. Both apply live and switch off cleanly. Main page, **Misc**: **Hide When Not in Use** and **Disable Island Outline**, each on and off.
7. **Apple Mode** on: every customization above is off; the built-in position and notification fixes stay.

```
echo "$(date '+%m-%d %H:%M:%S') [MARK] round3" >> /tmp/OITIDebug.log
sbreload
sleep 15
sed -n '/round3/,$p' /tmp/OITIDebug.log | grep -E 'SESSION|CHECK|ERROR|WARN'
```

Expected: `SESSION` lines ending in `READY hooks installed`, and no new `ERROR` or `WARN` lines.

Report: a build error (the first lines), a step above that behaves differently from before the split, or a crash or respring.

### Round 4: IslandNotifications (files in `OITI/IslandNotifications/`)

Run the check and the build from the top of this section (`python3 tools/check_split.py --old HEAD --allow-wrapper OITIInstallResearchHooks --allow-wrapper OITIInstallDiagnosticHooks`). This is the biggest module, so the check is longer. Settings > Insula > **Notifications**; section 13 has the details.

1. Switch **Show Notifications in the Island** on, Style Expanded. Run the regression checklist of section 13, steps 1 to 6: two notifications close together, four and then a fifth, swipe the newest and an older one, tap one (it opens the matching app and stays swipeable), Compact style, **Stack Multiple Notifications** off and on, Island Notifications off (the stack clears, new notifications use the stock banner).
2. **Hide the Stock Banner** on: the stock banner fades while the Island element shows; off: it comes back. Check **Notification Haptic**, the duration, the message lines and the roundness slider once each.
3. Section 15 (crash recovery): steps 1 to 3 and the negative check in step 7 (OITI's own Respring does not start the 120 second window).
4. Detailed download with a notification: start a test download in the Detailed look, send a notification; the stack behaves as before the split.
5. Level 1 (`DiagnosticsLevel` 1, `sbreload`): `touch /tmp/OITIPoC.trigger` shows the test element, and one real notification logs `AUTH` lines (the diagnostic hook group).

```
grep -E 'STACK|AUTH|TAP|SWIPE|GUARD caught|RECOVERY|banner request|registered' /tmp/OITIDebug.log | tail -40
```

Expected: the same kinds of lines as before the split (`banner request` and `registered` per notification, `TAP` after a tap, `SWIPE` after a swipe, `AUTH` at level 1) and no `GUARD caught`.

Report: a build error (the first lines), a step above that behaves differently from before the split, or a crash or respring.

### Round 5: Startup (file in `OITI/Startup/`)

Run the check and the build from the top of this section (`python3 tools/check_split.py --old HEAD`; no `--allow-wrapper` is needed, this round adds no `%init` wrapper). Settings > Insula > **Startup Animation**.

1. Switch **Enable Hello Animation (Prototype)** on, then `sbreload`. Unlock and stay on the Home Screen: the Hello clip plays once in the Island, muted, and the Island element disappears when it ends.
2. Cooldown: `sbreload` again within five minutes, the animation does not play; after five minutes it does.
3. Gate: `sbreload`, stay on the Lock Screen; nothing plays until you unlock onto the Home Screen. Open an app right after unlocking: the animation does not appear over it.
4. Interruption: start a charging activity or a call, or send a notification while it plays; the card yields to it (`yielding startup card` in the log).
5. Toggle off: the setting stops it at the next respring; switching it off while it plays removes the element.

```
grep -E 'HELLO' /tmp/OITIDebug.log | tail -30
```

Needs `DiagnosticsLevel` 1 (`HELLO` lines are level 1). Expected: `waiting`/`created muted, single-play video view`/`startup prototype presented`, or the `suppressed by five-minute cooldown` and `yielding startup card` lines in steps 2 and 4.

Report: a build error (the first lines), a step above that behaves differently from before the split, or a crash or respring.

### Round 6: StatusBar (file in `OITI/StatusBar/`)

Run the check and the build from the top of this section (`python3 tools/check_split.py --old HEAD --allow-wrapper OITIInstallStatusBarHooks`). Settings > Insula > **Status Bar Layout**; section 12 has the details. The 8 Plus runs the provider code inert, so the check is that nothing changed:

1. After the install and `sbreload`, the status bar looks stock: no red `rdar:45025538` bar, clock, signal and battery in place, with the Island on and off.
2. Settings > Insula > Status Bar Layout: switch between Automatic and Off, respring each time; the status bar stays normal.
3. Respring-loop guard (section 7): safe mode still turns the status bar hooks off (no `CHOICE` lines in safe mode).

```
grep -E 'CHOICE|STATUSBAR|SESSION' /tmp/OITIDebug.log | tail -20
```

Expected: one `CHOICE` line per distinct combination (level 0), `READY hooks installed`, and at `DiagnosticsLevel` 1 the `LIVE` lines from the status bars.

Report: a build error (the first lines), a status bar that looks different, or a crash or respring.

### Round 7: Shared and core (files in `OITI/Shared/` and `OITI/Safety/`)

Run the check and the build from the top of this section (`python3 tools/check_split.py --old HEAD --allow-wrapper OITIInstallStatusBarHooks`; this round adds no `%init` wrapper). The round moves the shared state, the preferences reload, the respring-loop guard and the startup self-check, so it touches everything and the check covers the whole tweak.

1. Stock settings (every Island setting at its default) still look stock; banners and the settings pages open and save.
2. Live settings: change the Island color, transparency and relative scale in Settings > Insula; the Island follows without a respring. Change a Download setting and a Notifications setting once each (section 14).
3. Respring-loop guard and safe mode (section 7): the loop test still ends in safe mode with the banner on the Settings page; **Clear Safe Mode & Respring** brings the hooks back.
4. Self-check: with the Island on, `grep CHECK /tmp/OITIDebug.log` shows `OK spoof state matches islandEnabled`.
5. Apple Mode on and off; the Hello animation, a notification in the Island and a test download each work once.

```
grep -E 'SESSION|GUARD|SAFE|CHECK|PREF' /tmp/OITIDebug.log | tail -30
```

Expected: `READY hooks installed`, `OK spoof state matches islandEnabled`, a `CHANGED` line at `DiagnosticsLevel` 1 when you change a setting, and in the loop test the `GUARD` lines that lead to safe mode.

Report: a build error (the first lines), a setting that no longer applies live, safe mode not engaging or not clearing, or a crash or respring.

### Round 8: shared runtime helpers (file `OITI/Shared/OITIRuntimeHelpers.xm`)

Run the check and the build from the top of this section (`python3 tools/check_split.py --old HEAD --allow-wrapper OITIInstallStatusBarHooks`). The round moves eight getter helpers that three modules and the install dump call, so the check is that each caller still works:

1. Hello animation: switch **Enable Hello Animation (Prototype)** on, `sbreload`, unlock; it plays once (it uses `OITISafeObject` and `OITISafeBool` for the lock and Home Screen checks).
2. Island notifications: a notification shows in the Island with title, message and app name (uses `OITISafeString`); tapping it still opens the app (uses `OITIKVCObject`).
3. Download progress: **Show Download Progress** with the App Store source on, start a real App Store download; the Island follows it (uses the install helpers).
4. Install dump (needs `DiagnosticsLevel` 1): `touch /tmp/OITIInstallDump.trigger`, then `grep -c INSTALL /tmp/OITIDebug.log` is above 0.

Report: a build error (the first lines), a step that behaves differently from before the split, or a crash or respring.


## 20. v0.3.0 polish checks (one block per stage; build tag in the heading)

### Stage 1: colour alpha and Settings footers (build `OITI-exp-2026-11-01-a`; owner reports it works, checks not itemized)

Changes: Use Custom Color now always sets an opaque color; **Use Custom Opacity** and its **Opacity** slider are the only transparency control (applied once). The Settings page builder no longer drops a footer on a group with no rows after it (the Scale page's "Island Size" footer). The Color and Opacity page gained two footers. No setting was added or removed, no default changed.

1. Settings > Insula > Color and Opacity. Start a timer so the Island is on screen. Turn **Use Custom Color** on, pick a clearly visible color and leave **Use Custom Opacity** off. Set **Opacity** to 0.3: the Island must stay fully opaque in that color (before this build it went see-through).
2. Turn **Use Custom Opacity** on with Opacity at 0.3: the Island becomes see-through once (compare with Custom Color off: the same strength of fade, not a double fade). Opacity 1.0 looks the same as switching Use Custom Opacity off. Turn both off: the Island is stock black.
3. Read the two footers on that page (under Use Custom Opacity's slider and under Use Custom Color's switch): they must say the color is opaque and that changes apply immediately. Check that this is true.
4. Settings > Insula > Scale. Under the **Island Size** heading there must now be a small grey paragraph ("Makes the Island itself smaller or larger...") before **Island Width**. The other footers on the page (Custom Island Scale, Width (X), Height (Y)) are unchanged.
5. Quick pass over the other pages (Root, Notifications, Download Progress, Startup Animation): layout and footers look as before.
6. Level 1 `COLOR` lines: `background ... -> ...` should show alpha 1 for the applied color. Build tag in the log header: `OITI-exp-2026-11-01-a`.

Static check on the Mac or PC: `python3 tools/check_settings.py` (lists groups whose footer is shown under the header; currently only Scale > Island Size, as intended).

### Batch 1: Apple Mode haptic, position settings, device documentation (build `OITI-exp-2026-11-01-b`, run as part of the `-c` fix build; owner reports it works, checks not itemized)

Changes: Notification Haptic is off under Apple Mode (new global `sNotificationHapticEnabled`, forced off with the other customizations). The four position fields (Island X/Y, banner X/Y) are parsed strictly and limited to one screen, in Settings and again in the tweak; the Y Position default shown is 20.5 (the code default). The Save buttons check every field and show "Saved". Fix Notification Positioning shows the same "No built-in offsets / Estimated offsets" notice as Fix Island Position. Footers now say what applies immediately, from the next notification, or after a respring. Nothing in the device table changed; see `DEVICES.md`. Stage 1 (above) is included.

**Feature 1: Apple Mode haptic.** Level 1 log on (`defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1`).
1. Settings > Insula > Notifications: **Notification Haptic** on, **Show Notifications in the Island** off. Send yourself a notification: one light tap.
2. Settings > Insula, **Apple Mode** on. Send another: no tap, stock banner. The log shows `PREF CHANGED ... NotificationHaptic: 1 -> 0` (the snapshot is the effective value) and no `haptic played` line.
3. Apple Mode off again, no respring: the tap is back.
4. While Apple Mode is on, the blue banner on the Notifications page names the notification stack and the haptic as saved but not applied and says Fix Notification Positioning still applies; on the main page it says Fix Island Position and Status Bar Layout still apply. Read the Apple Mode footer on the main page: it lists the haptic and the stack.
5. Stack behavior is unchanged: with Apple Mode off, Island Notifications on and **Stack Multiple Notifications** on, a burst of three still stacks as before.

**Feature 2: position settings.**
6. Settings > Insula, Custom Island Positioning. In **Y Position:** type `abc`, tap elsewhere: an alert says it is not a number and the previous value is shown again. Type `20,5`: stored and shown as `20.5`. Type `99999`: an alert states the limit (one screen, in points; for X the screen width, for Y the screen height) and the field shows the limit. Clear the field: it shows `20.5` (Y) or `0` (X). The notifications page does the same for **X Position:** / **Y Position:** (defaults `0` and `40`).
7. With **Use Custom Position** on, the Island follows each accepted value immediately. Tap **Save** with the keyboard open: the field commits, the button reads "Saved" for about a second. Tap it again with no keyboard: same.
8. Strict-parser check from the PC (replace the notify command if yours differs): `defaults write com.wilburt.oiti.prefs yPos -string nan`, then `notifyutil -p com.wilburt.oiti/PrefsChanged`. With Use Custom Position on, the Island stays at Y 20.5 and the level 1 log says `PREF position yPos = nan is not a plain number, using 20.5`. Repeat with `-string 1e30` (same line) and `-float 5000` (`outside the allowed range, using 1000.0`; the Island then sits at the one-screen limit, which is applied when the position is used). Restore with `defaults delete com.wilburt.oiti.prefs yPos`.
9. Notifications page: turn **Fix Notification Positioning** on. On a device without a table entry (the 8 Plus) the alert "No built-in offsets" must appear, as it does for **Fix Island Position** on the main page. Read the new footer.
10. Footers: check each claim once. **Disable Island Outline** (immediately, timer on screen), **Hide When Not in Use** (respring; turning it off needs one), **Duration**, **Message Lines**, **Roundness**, **Style** and **Haptic** (from the next notification), custom banner position (a banner on screen moves at once; switching it off applies to the next banner). Report any footer that is wrong; the Fix Island Position and Hide When Not in Use curtain wording is from the code only, not from a device check.
11. The main page's Misc card now ends after the two toggles; the page links (Startup Animation ... Scale) are in their own card.

**Feature 3: devices.** No phone check for the table (nothing was added). When you run the protocol in `DEVICES.md` section 4, `python3 tools/measure_device.py <log>` has only been tested on synthetic lines so far; tell me if it fails on a real log.

**Regression pass.** Section 20 (Stage 1), stock settings look stock, the respring-loop guard (section 7) and a Download Progress test download with Apple Mode off.

### Bootloop fix: safe first run of build `OITI-exp-2026-11-01-c`

Background: the first batch 1 build hung SpringBoard at startup (see `OVERVIEW.md`, "batch 1 bootloop fix"). This build removes the suspected cause but has not run on the phone. Treat it as untrusted until it has booted once.

Before you install:
1. Keep the recovery path you already used: Dopamine > Settings > Tweak Injection off, jailbreak, then remove or disable OITI. Rename-to-disable is faster than uninstalling: `mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off` (the filter plist is what makes the tweak load).
2. Keep a copy of the last good package (`OITI 0.2.5`) on the PC.
3. Collect the evidence of the earlier failure first, if it still exists (it decides whether the fix is the real cause): `ls -lt /var/mobile/Library/Logs/CrashReporter | head -20` and `grep -l OITI /var/mobile/Library/Logs/CrashReporter/*.ips` (a `SpringBoard-*.ips` that lists `OITI.dylib` and a backtrace through `preferencesChanged` / `OITIReadPositionPreference` / `UIScreen` confirms the cause; no report at all suggests a hang rather than a crash). Also `cat /var/mobile/Library/Preferences/OITIBootLog.plist` and `ls /var/mobile/Library/Preferences/OITISafeMode.plist`: no launch entries from the failed attempts means the crash happened before the guard ran. Send me what you find. This is read-only; nothing here changes the phone.

Install and first run:
4. Build: `cd ~/OITUI/OITI && make clean package` (no `install`). Check that it is the new build: `strings "$(find .theos -name OITI.dylib | head -n 1)" | grep OITI-exp-2026-11-01-c` must print the tag.
5. Copy it over with `scp`, then `dpkg -i` it on the phone. Do NOT respring yet.
6. Disable it first and respring once without it, to prove the install did no harm: `mv .../OITI.plist .../OITI.plist.off` then `sbreload`. SpringBoard must come back normally.
7. Open a second SSH session and run `tail -F /tmp/OITIDebug.log` in it. In the first session: `mv .../OITI.plist.off .../OITI.plist`, then `sbreload`.
8. Within about 15 seconds SpringBoard must be back and the log must show `SESSION START build=OITI-exp-2026-11-01-c` followed by `SESSION READY hooks installed`. If the screen does not return after a minute, do not keep forcing reboots (each launch counts toward the loop guard and only helps if the guard gets to run); use the recovery path in step 1 and collect the crash report as in step 3.
9. If it boots: run `python3 tools/check_ctor_path.py` and the Batch 1 and Stage 1 device checks above, in that order. Check 6 and 8 (position fields and the `defaults write` cases) now exercise the one-screen limit at use time, which is new code that has not run on a device.

### Batch 2: loop guard order, Detailed download protection, promotion-guard notice, cleanup (build `OITI-exp-2026-11-02-a`; owner reports it works, checks not itemized)

Changes: see `OVERVIEW.md`, "batch 2". Compile-checked for arm64 iOS 16.5 off the phone (Logos plus clang, no link); the guard logic was also run through a Python mirror (`python3 tools/guard_model.py`, a mirror of the logic, not the Objective-C) and `python3 tools/check_ctor_path.py` passes. The off-device compile check is `tools/offline_check.sh`. Reported working on the phone by the owner (general report, 2026-11-02).

Safe first run (same recovery path as before: Dopamine > Tweak Injection off, jailbreak, then rename `OITI.plist` to `OITI.plist.off`). Keep a second SSH session on `tail -F /tmp/OITIDebug.log`.

**Feature 1: loop guard.**
1. Normal boot: the log shows `SESSION START build=OITI-exp-2026-11-02-a`, then `GUARD SpringBoard launches in the last 120 s: 1 (trip at 5)`, then `PREF initial` lines (level 1) and `SESSION READY`. The GUARD line must come BEFORE the first PREF line (it used to come after).
2. Respring from Settings > Insula > Respring: `GUARD respring requested from OITI settings N s ago: launch not counted, history cleared`, no `TRIPPED`.
3. Real loop still caught: run `sbreload` over SSH five times, about 10 seconds apart. The fifth launch logs `SAFE TRIPPED`, then `SESSION SAFE MODE`, and the settings pages show the orange banner. Tap Clear Safe Mode & Respring: the changes return.
4. In safe mode, `cat /var/mobile/Library/Preferences/OITIBootLog.plist` shows the launches, the log has no `PREF initial` line (the full preference reload is skipped there), and changing a setting does nothing (as before).
5. Optional, only if you want proof of the new coverage: this needs a deliberately failing build, so skip it unless you want to; the logic was checked off the phone only.

**Feature 2: Detailed download and the guard notice.**
6. Settings > Insula > Download Progress: Look Detailed, Show Download Progress on. Start the test download. While it runs, send yourself notifications (Island Notifications on, stack on): the download is no longer removed. Send four or more: the oldest notification is evicted, the download stays. The log shows `STACK full ... evicting oldest` (level 1) and no `progress element removed (capacity)`.
7. Turn Stack Multiple Notifications off and send a notification during the test download: the download stays beside the newest notice (two items), and a second notification replaces the first notification only. Report what the compact download card looks like and whether its percentage keeps updating while a notification is the newest item.
8. When the notification leaves, the download element comes back to its expanded look. Swiping the download away or Show Download Progress off still removes it for the rest of that download (unchanged).
9. Promotion-guard notice. This cannot be provoked on purpose. If you ever see `ELEMENT GUARD element creation is now OFF until the next respring` in the log, open Settings > Insula: a yellow "Island elements are switched off" banner with a Respring button must be at the top of every page, and gone after a respring. To only see the banner, create the file by hand: `printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>time</key><real>1788300000</real><key>failures</key><integer>5</integer></dict></plist>' > /var/mobile/Library/Preferences/OITIElementsOff.plist`, reopen Settings > Insula, then respring (the new launch deletes the file).

**Feature 3: cleanup.**
10. At DiagnosticsLevel 0 (`defaults delete com.wilburt.oiti.prefs DiagnosticsLevel`, respring), send two notifications: the log shows no `our element before layout values`, `our element parts` or `registered` lines. At level 1 they are back.
11. Settings > Insula > Startup Animation: the group and the switch no longer say "Prototype"; the main page header reads "Status Bar (Experimental)". The Hello animation itself behaves as before.

**Regression pass.** Section 20 Stage 1 and Batch 1 checks, the position fields and Apple Mode haptic, a normal notification burst with stacking on, and a test download with the Minimal look.


### Batch 3: Hello +0.5 s, Settings text and order, Dismiss When Tapped (build `OITI-exp-2026-11-03-a`; compile-checked only, not device-tested)

Changes: see `OVERVIEW.md`, "batch 3". Compile-checked for arm64 iOS 16.5 off the phone with `tools/offline_check.sh` (Logos plus clang, no link; `check_ctor_path.py` and `check_settings.py` pass). The %ctor and the launch path are untouched, so the normal safe first run is enough; keep a second SSH session on `tail -F /tmp/OITIDebug.log`. Recovery if anything misbehaves is the usual one (Dopamine > Tweak Injection off, then rename `OITI.plist`).

**Hello +0.5 s.** (Settings > Insula > Startup Animation > Enable Hello Animation on, Enable Dynamic Island on; set `DiagnosticsLevel` to 1 for the log lines, then respring and wait 10 s plus the unlock.)
1. The log shows `SESSION START build=OITI-exp-2026-11-03-a`. After unlocking the Hello plays: the word draws in, holds, fades; then the Island stays open and empty black for about half a second longer than before, then closes. Compare with the previous build if you can: the only visible difference is the black pause at the end. Report whether the pause reads as intended.
2. Log order: `HELLO video playback started`, then `HELLO video reached end; holding the last frame 0.5 s before removing the startup element`, then about 0.5 s later `ELEMENT STACK removed ... reason=video-finished remaining=0`. Total on screen about 6.8 s.
3. Settings > Insula > Notifications > Island Notification Duration at the minimum (2 s) and at 4 s (default): respring (wait out the five-minute cooldown between runs) and confirm the Hello still plays to the end and does not close at 2 s or 4 s. Then the same at the maximum (10 s).
4. Interruption still works: with Show Notifications in the Island on, send yourself a notification while the Hello plays (also try during the last half second, while the black frame is held): the Hello is cancelled (`HELLO ... cancel`/`STACK removed ... reason=...`), the notice shows, and no second removal line appears for the Hello afterwards. Plugging in the charger does not remove it (charging is kept behind the animation, as before).
5. Compact style (unverified): Settings > Insula > Notifications > Style Compact, Show Notifications in the Island on, respring and let the Hello play. Report whether it still shows the full expanded card as it does at Expanded. Put Style back to Expanded afterwards if you prefer.
6. Tap on the Hello (not changed): it opens the Settings app. Tell me whether it should do nothing instead.

**Settings text and order.**
7. Settings > Insula > Notifications: the first group is Island Notifications (Show Notifications in the Island, Hide the Stock Banner), then Experimental Notification Stack, then Island Notification Style, Tapping a Notification, Haptics and the rest. Every switch keeps its saved value.
8. Settings > Insula > Startup Animation and Download Progress: the footers now say what applies immediately and what needs a respring. Check each claim you can: Show Download Progress and Show App Store Downloads on and off during a test download (applies at once), Style Minimal to Detailed during a download (the bar is replaced at once), a Return to Idle limit changed while a bar is showing (applies to it), the test download size (applies on the next start). Report any footer that is wrong.

**Dismiss When Tapped.**
9. Default (off): send yourself a notification with Island Notifications on; tap it. It opens the app and the notice stays until the timeout or a swipe up (as before).
10. Settings > Insula > Notifications > Dismiss When Tapped on (no respring): send another and tap it. It opens the app and the notice leaves the Island shortly after. The log shows (level 1) `ELEMENT TAP dismisses the notification element ...` then `STACK removed ... reason=tap`.
11. With the stack on, send three notifications, tap the newest: only that notice goes and the next one is promoted. Tap on a notice that is already compact (an older one) and report what happens.
12. During a test download (Look Detailed) a tap on the download card does not remove it. A tap on the Hello is unchanged.
13. Apple Mode on: Island notifications are off as before; the Apple Mode banner on the Notifications page lists Dismiss When Tapped. The log shows `PREF CHANGED ... NotificationTapDismisses: 1 -> 0` (effective value).

**Regression pass.** Section 20 Stage 1, Batch 1 and Batch 2 checks, a normal notification burst with stacking on, a test download with both looks, and the respring-loop guard (section 7).

### Batch 4: Hello 0.25 s hold, Hello tap to Insula, return to idle by percentage, Detailed completion check (build `OITI-exp-2026-11-03-b`; compile-checked only, not device-tested)

Changes: see `OVERVIEW.md`, "batch 4". Compile-checked for arm64 iOS 16.5 off the phone with `tools/offline_check.sh`; `check_ctor_path.py` and `check_settings.py` pass. The %ctor and the launch path are untouched, so the normal safe first run is enough (second SSH session on `tail -F /tmp/OITIDebug.log`; recovery is the usual one). Set `DiagnosticsLevel` to 1 for the log lines.

**Hello hold and tap.** (Settings > Insula > Startup Animation > Enable Hello Animation on, Enable Dynamic Island on; respring, wait 10 s and unlock; the five-minute cooldown applies between runs.)
1. The log shows `SESSION START build=OITI-exp-2026-11-03-b`. The Hello plays; after the fade the black card stays about a quarter of a second, then closes. Log: `HELLO video reached end; holding the last frame 0.25 s ...`, then `STACK removed ... reason=video-finished`. Report whether 0.25 s feels right.
2. Tap the Hello while the word is on screen (not in the first second): Settings opens directly on Insula's page, not on the Settings main list. Log: `ELEMENT TAP on the startup animation ...`, `open url prefs:root=Insula via openURL:options:completionHandler:`, then `STACK removed ... reason=tap`. The Hello is gone when you come back to the Home Screen (it does not keep playing).
3. Tap it during the black hold at the end: same result, and no second removal line for it afterwards.
4. Interruptions still work as in batch 3 (a notification while it plays cancels it; the charger does not).

**Return to idle by percentage.** (Settings > Insula > Download Progress: Show Download Progress on; the new slider **After this percentage is reached** is in the Return to Idle group between the size and the time limits, default Never.)
5. Set it to 50 %, Style Minimal, **Start Test Download** (a size of 200 MB or more is easiest to watch). At 50 % the pill goes away, the log says `limit reached (50% downloaded): the Island returns to idle, the download carries on`, and the download keeps going. **Stop Test Download**, **Start Test Download** again: the bar returns. Repeat with Style Detailed.
6. With `DownloadTestFractionOnly` on (the percentage-only look, `COMMANDS.md` above): the same limit works with no sizes. If you have an App Store download to hand, the real App Store source is the most useful check: set 50 % and watch the Island return to idle at about half.
7. Changing the slider while a bar is showing applies to it at once: with the bar at 30 % set the limit to 20 % and the Island goes idle on the next tick; set it back to Never during a new download and the bar stays to the end.
8. Never (0) behaves exactly as before: the bar stays until completion, the size limit and the time limit still work (section 18 step 3).

**Detailed look completion check.** (Style Detailed.)
9. Let a test download finish (a small size, about 20 MB). In the trailing slot (right of the headline) the percentage is replaced by a small green circle with a white check that is drawn; the bar is green and the line under it says `Download complete`; about 3 s later the element goes. Report how the badge looks: size, position, whether anything is cut off. Log: `DOWNLOAD Detailed look: completion check shown in the trailing slot (label {...})` (please send me that line if the badge looks wrong).
10. With Reduce Motion on (Settings > Accessibility > Motion) the badge appears at once with the check already drawn.
11. Start another test during the 3 s after a completion: the percentage text is back and no check remains. **Stop Test Download** mid-download: `Download cancelled`, no check.
12. Minimal look unchanged: its own check inside the pill still plays at completion.

**Regression pass.** Section 20 Batch 3 checks, a notification burst with stacking on, and the respring-loop guard (section 7).

### Batch 5, round 1: Stack Look "Separate Cards" (build `OITI-exp-2026-11-03-c`; superseded by round 2 below, which removed the Stack Look setting; kept for history)

Changes: see `OVERVIEW.md`, "batch 5 round 1". New setting: Settings > Insula > Notifications > **Stack Look** (Inside the Island = default, Separate Cards). The %ctor and launch path are untouched, so the normal safe first run is enough (second SSH session on `tail -F /tmp/OITIDebug.log`; recovery is the usual one). Set `DiagnosticsLevel` to **2** for this round, because the level 2 `STACKCARDS` probe lines are what I need if the cards sit wrong; send me the `STACKCARDS` lines (and the `ELEMENT STACK` lines) from `/tmp/OITIDebug.log` after steps 2 to 4.

1. Default unchanged: with Stack Look on Inside the Island, send three notifications quickly (Island Notifications and the stack on): the older ones are small cards inside the newest notice's card exactly as in batch 4. Log `STACK separate-cards ...`.
2. Settings > Insula > Notifications > Stack Look > Separate Cards (no respring). Send three notifications about a second apart, Style Expanded. The Island shows only the newest notification (its card is now just that one); after a moment two small black capsules fade in under it, the most recent past notice first: app icon on the left, "Title: message" centred, "now" on the right. Report: where they sit relative to the Island's card (gap, width, centred or not), whether they appear while the Island is still growing, and anything cut off. Log: `STACKCARDS refresh: 2 older notices as cards`, `cards shown: 2 under island {...}`.
3. Same with Style Wide and then Style Compact (Compact is unverified: say whether Apple shows anything else for the older notices there).
4. Tap one of the cards: it opens that notice's app (the exact conversation only if the stock banner is still alive or the notification has a URL: tell me which it did) and the other cards are untouched; the tap never opens the newest notice. With Dismiss When Tapped on, the tapped card goes. Swipe up on a card: only that notice goes.
5. Let time pass: the newest expires, the next notice is promoted into the Island and the cards below recompute (one fewer); the card's time text changes from "now" to "1m" after a minute. Notice any flicker or jump.
6. Island Size / Position: change the Island sliders (Settings > Insula > Island Size) and repeat step 2 at a small and a large size, and with the notification position fix on: the cards must stay under the Island's card.
7. Stack Look back to Inside the Island with cards on screen: the cards go and the in-card compact cards return at once. Apple Mode on: no cards, no stack (as before).
8. Landscape / lock screen: the cards must not show in landscape; lock-screen-only deliveries still bypass the banner path (as before).
9. Regression pass: Section 20 Batch 4 checks (Hello tap to Insula, percentage limit, Detailed check), a normal notification burst with Inside the Island, the respring-loop guard (section 7).

### Batch 5, round 2: the stack is the separate cards only (build `OITI-exp-2026-11-03-d`; compile-checked only, not device-tested)

Changes: see `OVERVIEW.md`, "batch 5 round 2". The Stack Look setting is gone and the older notices are always drawn as the cards you tested in round 1. The %ctor and launch path are untouched, so the normal safe first run is enough. `DiagnosticsLevel` 1 is enough now (2 only if the cards sit wrong).
1. Settings > Insula > Notifications: the stack group has only **Stack Multiple Notifications (Experimental)** (no Stack Look row); its footer describes the cards.
2. Send four notifications in a burst (the SSH script, or real ones), Style Expanded: the Island shows only the newest notification; the older ones appear as cards below it exactly as in round 1. The Apple card of the newest notice has no compact cards inside it any more (it never had with Separate Cards on, so nothing should look different from your last test).
3. Style Wide and Compact: the same.
4. Tap a card with a **real** notification (for example a message from another phone, or a Messages or Mail one): tell me whether it opens that exact notification (the conversation or message) or only the app. With a test notification from the SSH script it can only launch the app.
5. A running Detailed download while notices arrive: the Detailed element behaves as in batch 4 when it is the newest; when a notice becomes newest the download is simply not shown as a card (this is the one visible difference to the removed look, where it was a compact card with a text line). The Minimal pill is unaffected.
6. Stack off (Stack Multiple Notifications off): only one notice at a time and no cards. Apple Mode on: no Island notifications and no cards. Respring-loop guard (section 7) and a normal single notification as regression.

### Batch 6: card animation, install-phase recorder, Settings audit (build `OITI-exp-2026-11-05-a`, Settings tag `OITIPrefs-0.3.0-2026-11-05-a`; compile-checked only, not device-tested)

Changes: see `OVERVIEW.md`, "batch 6". The %ctor and launch path are untouched, so the normal safe first run is enough. No new setting and no changed default. Run these with `DiagnosticsLevel` 1 (the cards' motion needs no log; the log shows what the gate did).
1. **Card animation, burst.** Settings > Insula > Notifications: Island Notifications and the stack on, Style Expanded. Run the four-notification SSH script (end of this section). Expect: older notices appear as cards under the Island; a card slides down a few points and fades in; when the stack changes the other cards glide to their places instead of jumping. Tell me what the **new** notification does: (a) the cards stay put and glide, or (b) the cards fade out and back in with the new one sliding in. `grep STACKCARDS /tmp/OITIDebug.log | tail -n 30` shows `cards hidden: ... newest on screen=0` right after a `refresh` line if it is (b).
2. **Leaving.** Swipe a card up: it slides up a little and fades while the cards below it glide up. Let one time out (Duration slider low): the same. Tap a card with Dismiss When Tapped on: the same after the tap.
3. **Promotion.** With three cards, swipe the newest (the Island's) notice away: the first card leaves the card list (slides up and fades) while the Island shows it as the notice, and the rest glide up.
4. **Reduce Motion** (Settings > Accessibility > Motion > Reduce Motion on): new cards only fade in, leaving cards only fade out, the others jump, no slides. Turn it off again.
5. **Size, position and Style.** Repeat step 1 with Style Wide and Compact, then with Island Width 0.8 and 1.3 and Height 1.2 (Settings > Insula > Scale), then with Use Custom Position at Y 35. The cards sit under the Island's card in each case and the motion is the same; report any case where a card slides in from the wrong place or overlaps the Island.
6. **Regression.** Tap and swipe on a card still act on that notice only; Stack off and Apple Mode on: no cards; a single notification, a Detailed download and the respring-loop guard (section 7) as before.
7. **Installing state, round 1 (read-only).** `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1`, `sbreload`. Settings > Insula > Download Progress: Show Download Progress and Show App Store Downloads on. Start an App Store install or update of a large app (1 GB or more is best: a short install phase is hard to catch) and stay on the Home Screen with the icon visible until the app is installed, ideally also pausing and resuming once. Then send me the output of `grep -E "DOWNLOAD" /tmp/OITIDebug.log | grep -E "PHASE|App Store source" | tail -n 80`. Each `PHASE` line is a change (the first reading, then every new phase or state, and one line when the placeholder leaves the list). If you can, note on the phone what the icon said at the end ("Waiting", "Installing"...). Set `DiagnosticsLevel` back to 0 afterwards; nothing about the feature changes on screen.
8. **Settings.** Color and Opacity: set a color and an opacity, tap **Reset Color to Black** and **Reset Opacity to 1.0**: the sliders return to 0 and 1.00 at once and the Island follows live; the two switches stay as they were. Main page, Use Custom Position with X 30 and Y 40, tap **Reset Position to X 0, Y 20.5**: the fields show 0 and 20.5 and the Island follows. Read the new footers of Fix Island Position, Status Bar Layout and Custom Opacity against what you see.

### Batch 7: cards matrix, download card, morph, Settings arrows (build `OITI-exp-2026-11-05-b`, Settings tag `OITIPrefs-0.3.0-2026-11-05-b`; compile-checked only, not device-tested)

Changes: see `OVERVIEW.md`, "batch 7". The %ctor and launch path are untouched. No new setting, no changed default.
1. **Settings arrows.** Settings > Insula: the arrows of Startup Animation, Notifications, Download Progress, Color and Opacity and Scale are small, evenly sized and sit at the right edge of the row. Tell me if any is still stretched, doubled or misplaced (a screenshot helps).
2. **Morph.** `DiagnosticsLevel` 1 or higher is not needed for this. Notifications on, Stack on, Style Expanded. Send one notice, wait a second, send another (`touch /tmp/OITIPoC.trigger` after writing the sample, or the SSH script at the end of this section). Expect: the first notice's card shrinks out of the Island and slides down into its place under the new one, instead of blinking in afterwards. Report what you see: smooth, too early, a black flash over the new notice, a copy that stays, or the old blink. `grep STACKCARDS /tmp/OITIDebug.log | grep refresh | tail -n 8` (level 1) shows `N morphing from the Island` when a copy was started. Reduce Motion on: no copy (the old behavior).
3. **Download card.** Download Progress on, Style Detailed (Settings > Insula > Download Progress), start a download (the test download from the same page is enough) and, while it runs, send one notice. Expect: the notice is the Island's, and a card for the download sits under it: app name, a thin bar that keeps moving, the percentage. Swipe the card up: it leaves and the download display stays away (like swiping the Detailed element); the download carries on. Let a download finish while the card shows: the bar goes green. With Stack Multiple Notifications off there is no card (as for notices).
4. **Cards matrix.** `DiagnosticsLevel` at least 1, Notifications and Stack on, Reduce Motion off. From the PC: `scp -P 2222 tools/cards_matrix.sh root@localhost:/tmp/; and ssh -p 2222 root@localhost bash /tmp/cards_matrix.sh`. About 3 minutes; it restores the settings it changed. Send me the whole output. Look yourself at the phone during the cases with Custom Position Y 35 and 60 (before this batch the cards did not show there) and at Custom Scale 1.3.
5. **Regression.** A single notice, a burst of four (the SSH script), Reduce Motion, tap and swipe on notice cards, Apple Mode on (no cards), the Minimal download pill, and the respring-loop guard (section 7) as before.

### Batch 8: Installing state, card gate flash, preset positions removed (build `OITI-exp-2026-11-07-a`, Settings tag `OITIPrefs-0.3.0-2026-11-07-a`; compile-checked, migration modelled, not device-tested)

Changes: see `OVERVIEW.md`, "batch 8". **This batch touches the launch path** (`preferencesChanged()` now runs a one-time migration, no UIKit), so use the safe first run (same recovery as the bootloop fix above: Dopamine > Settings > Tweak Injection off, jailbreak, then rename `OITI.plist`).
0. **Before installing**, keep your settings: `defaults read com.wilburt.oiti.prefs > /var/mobile/oiti-prefs-before.txt` (phone). From the PC after the GitHub Actions build: install the new package, then do NOT respring yet.
   - Disable it first and respring once without it: `mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off`, then `sbreload`. SpringBoard must come back normally.
   - Second SSH session: `tail -F /tmp/OITIDebug.log`. First session: `mv .../OITI.plist.off .../OITI.plist`, then `sbreload`.
   - In the log, expect one line `[PREF] preset positions migrated once: device iPhone10,2 (no table entry), Fix Island Position was ..., Fix Notification Positioning was ...` and then the normal start. SpringBoard must not restart. If it does, use the recovery path and send the last 40 lines of the log.
   - `defaults read com.wilburt.oiti.prefs PresetPositionsMigrated` prints `1`. Your position and banner settings are unchanged (compare with `/var/mobile/oiti-prefs-before.txt`), because the 8 Plus has no table entry.
   - Respring again: no second migration line.
1. **Settings.** Main page: **Fix Island Position** is gone, the footers of Apple Mode and Custom Island Positioning say what they now say. Notifications page: **Fix Notification Positioning** is gone, the Custom Notification Positioning footer ends with "Stays on in Apple Mode." Island and banner are where you had them.
2. **Apple Mode.** Turn it on: color, opacity, scale and size customizations go off as before; the Island and banner stay at your custom position and custom banner position (new in this batch). Turn it off again.
3. **Card gate flash.** Stack on, Style Expanded, `DiagnosticsLevel` 1. Send one notice, wait a second, send another (or the SSH script at the end of this section). Look at the new notice: the cards must NOT flash under the small pill before the Island expands; they appear once the notice is open, with the older notice travelling down (batch 7). Then `grep STACKCARDS /tmp/OITIDebug.log | tail -n 12`: expect `cards hidden: ... newest on screen=1 (settled=0)` and then one `cards shown` under the expanded rectangle (height about 94, not 33). Report if you still see a blink, and send those lines.
4. **Installing state (both looks).**
   - Settings > Insula > Download Progress: Show Download Progress and Show App Store Downloads on. On the phone: `defaults write com.wilburt.oiti.prefs DownloadTestFractionOnly -bool true`, then `notifyutil -p com.wilburt.oiti/PrefsChanged` (there is no Settings switch for this one). Start the test download (**Start Test Download**). From 90 percent the Detailed look says `9x% · Installing…` and the Minimal look says `Installing…` above the bar with no time below it; at 100 percent it completes as before. Do it once with each look (Settings > Insula > Download Progress > **Style**: Minimal, Detailed). Afterwards `defaults delete com.wilburt.oiti.prefs DownloadTestFractionOnly`.
   - Real install: start an App Store install or update, stay on the Home Screen. When the bytes are done the words change to Installing… and the percentage keeps moving to the end; then the completion check. `grep "installing" /tmp/OITIDebug.log | tail -n 6` (level 1) shows the start and end lines. Pausing and cancelling still say Paused and Cancelled.
5. **Matrix script.** First `ls /var/jb/usr/bin | grep -i notify` on the phone. Then `scp -P 2222 tools/cards_matrix.sh root@localhost:/tmp/; and ssh -p 2222 root@localhost bash /tmp/cards_matrix.sh`. It prints `using <path>` first, then `settings before the run: ...`; send the whole output. If it says `notifyutil not found`, send me the output of `dpkg -L darwintools | grep notifyutil`.
6. **Regression.** Single notice, burst of four, download card (batch 7 step 3), tap and swipe on cards, the respring-loop guard (section 7).

### Tool: four test notifications over SSH (shuffled order, random gaps)

Posts four test notices through the developer trigger (`DiagnosticsLevel` at least 1; the trigger file is polled once a second, so the gaps cannot be shorter than about 1.6 s). They go straight into the stack (so they exercise the stack and the cards), not through the stock banner path: no haptic, no stock banner to hide, and a tap on a card can only launch the app (no request). Paste into a `bash` or `zsh` shell on the phone (it needs `$RANDOM`):

```sh
for n in $(for i in 1 2 3 4; do echo "$RANDOM $i"; done | sort -n | cut -d' ' -f2); do
  case $n in
    1) t="Alex";     m="Are we still on for tonight?";  b=com.apple.MobileSMS ;;
    2) t="Calendar"; m="Standup starts in 10 minutes";  b=com.apple.mobilecal ;;
    3) t="Mail";     m="Your order has shipped";        b=com.apple.mobilemail ;;
    4) t="Mom";      m="Call me when you get a chance"; b=com.apple.MobileSMS ;;
  esac
  printf '%s\n%s\n%s\n' "$t" "$m" "$b" > /tmp/OITIPoCSample.txt
  touch /tmp/OITIPoC.trigger
  d=$((160 + RANDOM % 90)); sleep $((d / 100)).$(printf %02d $((d % 100)))
done
```

The four arrive in a random order over about 5 to 7.5 s. The last sample stays in `/tmp/OITIPoCSample.txt` and is reused by a plain `touch /tmp/OITIPoC.trigger`; `rm /tmp/OITIPoCSample.txt` restores the default test text. If `sleep` rejects decimals, use `sleep 2`. For the exact-notification tap use REAL notifications.

## 21. v0.3.0 release-candidate test (the exact release `.deb` files)

Test the `FINALPACKAGE=1` files from the release workflow (section 10, step 3), not the DEBUG build from the normal CI run. Release
packages are quiet: `DiagnosticsLevel` is 0, so the log has only `SESSION`, `GUARD`, `SAFE`, `CHECK` and the level 0 warnings; the
steps that need more say where to raise it. `iproxy 2222 22` must be running. Paths below assume the artifact is in
`~/Downloads/oiti-rc` (Arch PC, fish). Tell me which step number fails, with the lines the step names.

**This candidate touches the launch path again** (`preferencesChanged()` no longer reads the two retired Fix keys; no UIKit call
was added, `tools/check_ctor_path.py` passes). So the first start of the package uses the safe first-run procedure in step 1.

**0. What you are testing.** Copy the files to the phone and look at them:

```
scp -P 2222 ~/Downloads/oiti-rc/*/*.deb root@127.0.0.1:/var/mobile/
ssh -p 2222 root@127.0.0.1 'ls -l /var/mobile/*.deb; for f in /var/mobile/com.wilburt.oit*.deb; do echo $f; dpkg-deb -f $f Package Version; done'
```

Expect `com.wilburt.oitcore` `0.1.0` and `com.wilburt.oiti` `0.3.0`, no `+debug` in a version or a file name.

**1. Upgrade over 0.2.5** (the case most users are in).
1. Put 0.2.5 on the phone and change some settings (Island on, Use Custom Position, a color, Notifications on):

```
mkdir -p ~/Downloads/oiti-025
gh release download v0.2.5 -D ~/Downloads/oiti-025 --pattern '*.deb'
ssh -p 2222 root@127.0.0.1 mkdir -p /var/mobile/oiti025
scp -P 2222 ~/Downloads/oiti-025/*.deb root@127.0.0.1:/var/mobile/oiti025/
```

   On the phone: `dpkg -i /var/mobile/oiti025/*.deb && sbreload`. Your phone has run the batch 8 migration already, so run `defaults delete com.wilburt.oiti.prefs PresetPositionsMigrated` too, to see the migration run as it does for a user. Check that 0.2.5 works, then save the settings: `defaults read com.wilburt.oiti.prefs > /var/mobile/oiti-prefs-025.txt`.
2. Install the candidate WITHOUT respringing: `dpkg -i /var/mobile/com.wilburt.oitcore_*.deb /var/mobile/com.wilburt.oiti_*.deb`.
3. Safe first run. Disable the tweak, respring, then enable it with a log tail:

```
mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off
sbreload
```

   SpringBoard must come back normally. Second SSH session: `tail -F /tmp/OITIDebug.log`. First session: `mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist`, then `sbreload`. If SpringBoard restarts or hangs: Dopamine > Settings > Tweak Injection off, jailbreak, `rm /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist*`, and send me the last 40 lines of the log.
4. Expect one `PREF preset positions migrated once: device iPhone10,2 (no table entry) ...` line (the migration runs once on the first launch with 0.3.0, also over 0.2.5), a `SESSION` line with the build tag `OITI-0.3.0`, no `TRIPPED`. `defaults read com.wilburt.oiti.prefs PresetPositionsMigrated` prints `1`.
5. `defaults read com.wilburt.oiti.prefs > /var/mobile/oiti-prefs-030.txt; diff /var/mobile/oiti-prefs-025.txt /var/mobile/oiti-prefs-030.txt`: only `PresetPositionsMigrated` is new. The Island, the banner position and your colors are where they were. Settings > Insula shows `0.3.0` at the bottom.

**2. Clean install (no preferences).**

```
dpkg -r com.wilburt.oiti com.wilburt.oitcore
rm -f /var/mobile/Library/Preferences/com.wilburt.oiti.prefs.plist /var/mobile/Library/Preferences/OITISafeMode.plist /var/mobile/Library/Preferences/OITIBootLog.plist /var/mobile/Library/Preferences/OITIRespringIntent.plist /tmp/OITIDebug.log
killall cfprefsd
sbreload
dpkg -i /var/mobile/com.wilburt.oitcore_*.deb /var/mobile/com.wilburt.oiti_*.deb
sbreload
```

Wait for the respring. Expect the stock iOS look (Island off until you turn **Enable Dynamic Island** on, then a respring), Settings > Insula opens, every switch at its default, `defaults read com.wilburt.oiti.prefs DiagnosticsLevel` says the key does not exist (level 0), `grep -i -e session -e guard -e safe /tmp/OITIDebug.log` shows `OITI-0.3.0` and no `TRIPPED`. Turn the Island on and respring once more.

**3. Respring-loop guard** (section 7, with the release package): do the marker test (six Respring taps from Settings: every launch after the first says `launch not counted`, no `TRIPPED`), five `sbreload` over SSH about 10 s apart (the fifth logs `TRIPPED`, the banner appears, **Clear Safe Mode & Respring** brings OITI back) and the faked-launches block. All of it works at level 0.

**4. Stock look with every Island setting at its default.** Enable Dynamic Island on; Use Custom Position, Use Custom Scale, Island Size sliders at 1.0, Use Custom Color, Use Custom Opacity, Hide Outline, Hide When Not in Use, Custom Notification Position all off; Island Notifications off; Download Progress off; Startup Animation off. With a timer, music and the charging animation running, the Island must look and behave like the stock one on this device, and a real notification shows the stock banner. Report anything that differs.

**5. A burst of four notices** (level 1 and the stack on). `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1`, `notifyutil -p com.wilburt.oiti/PrefsChanged` (full path `/var/jb/usr/bin/notifyutil` if the shell does not find it), turn on Settings > Insula > Notifications > Show Notifications in the Island and Stack Multiple Notifications, respring, wait 2 minutes. Then the SSH script at the end of section 20 ("Tool: four test notifications over SSH"). Expect: the newest in the Island, the older ones as small cards that slide in, the demoted notice travelling down out of the Island, tap and swipe on each card, no blink. Then one real notification from another app.

**6. Custom Scale 1.15 and 1.3** with the matrix script (level 1, notifications and stack on, Reduce Motion off, notice duration at the default 4 s or longer). On the phone first `ls /var/jb/usr/bin | grep -i notify`. From the PC:

```
scp -P 2222 ~/OITUI/tools/cards_matrix.sh root@127.0.0.1:/tmp/
ssh -p 2222 root@127.0.0.1 bash /tmp/cards_matrix.sh | tee ~/Downloads/cards_matrix_rc.txt
```

About 4 minutes; it restores every key it changed. Look at the phone during the Custom Scale cases and the Y 35 and 60 cases. I need the whole output: for `custom scale 1.15` and `1.3` expect `cards shown`, a `cards placement` line without `WARNING`, and a `morph` count above 0 in the `refresh` lines instead of `island rectangle NOT found`; if the cards still do not show, the new line `island rectangle rejected: <rect> (width|height|y) ...; limits ...` says which limit failed. The last three blocks are the blink check: each ends with a `RESULT ...` line, and `Wide` and `Compact` must say `no blink`.

**7. Wide and Compact, by eye.** Settings > Insula > Notifications > Style: Wide, then Compact. Send two or three notices and look at the cards for 3 to 4 seconds after the last one settles: no short disappearance about a second after they appear. (The script's blink check does the same from the log; report if the eye and the script disagree.)

**8. A real download in both looks** (Download Progress and Show App Store Downloads on; Style Minimal, then Detailed). Start a real App Store install or update: percentage, estimate, pause and resume, then `Installing…` after the bytes are done, then the completion check and back to idle. `grep -i installing /tmp/OITIDebug.log | tail -n 6` (level 1) shows the start and end lines. With the Detailed look, send one notice while it runs: the download becomes a card under the notice.

**9. Apple Mode.** Turn it on: the Island is stock (color, opacity, scale, size, notifications, download progress and Hello are off), the Island and the banner stay at your custom positions, every Settings page shows the Apple Mode banner. Turn it off: everything is back as it was.

**10. The Settings pages.** Open every page (main, Color and Opacity, Scale, Notifications, Download Progress, Startup Animation): text fits, no stretched arrows, the three reset buttons (position, color, opacity) work, sliders feel responsive, no crash when a choice is picked (Notifications Style, Status Bar Layout, Download Style). Tap **Respring** and **Clear Safe Mode & Respring** once.

**11. Put the phone back.** `defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0`, `notifyutil -p com.wilburt.oiti/PrefsChanged`, respring.

## 22. v0.3.1 checks (the blink when a notice pushes older cards down)

Changes: see `OVERVIEW.md`, "Current state". One behavior change: cards that are already showing stay up while a new notice settles (`cards held ...` at level 1) instead of fading out and in. Compile-checked, not device-tested. The launch path is untouched. Test the release package (section 10 builds it; install it as in section 21, step 1 for the upgrade over 0.3.0; the safe first run is optional this time because the launch path did not change).
1. **Stock look and Settings:** Settings > Insula shows `0.3.1`; every Island setting at its default still looks stock.
2. **One older card pushed down.** Notifications and Stack on, Style Expanded, `DiagnosticsLevel` 1 (`defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1`, `notifyutil -p com.wilburt.oiti/PrefsChanged`). Send two notices (cards show for the first), then a third (the SSH script at the end of section 20 sends four). Look at the cards when the third lands: they must NOT fade out and back in. They should stay up and slide down by one slot while the demoted notice travels down out of the Island. Report anything else you see: a card floating under the small pill, a jump, a double copy.
3. **Two cards already showing, a third notice pushes them down** (the same, with the four-notice script): the same expectation, for both cards.
4. **Wide and Compact:** the same two checks in both styles.
5. **Reduce Motion on:** the cards stay up and move without the glide; no blink.
6. **Regression:** a single notice (no cards), tap and swipe on cards, a notice timing out while cards show, the download card, Apple Mode on (no cards), the respring-loop guard (section 7).
7. **Log:** `grep STACKCARDS /tmp/OITIDebug.log | tail -n 20`. Expect `cards held under the last settled rectangle ...` followed by `cards shown`, and no `cards hidden` between them. For a number, run the matrix script (section 21, step 6): each blink check ends with `RESULT ...: no blink`.
8. Put the phone back: `DiagnosticsLevel` 0.

## 23. Browser downloads research log (finished for Arc; still there for Safari and for checks)

The research of 9 and 10 Nov 2026 is done for Arc Search (results in `LEARNINGS.md`: Arc uses the public `WKDownload`, the progress is a public `NSProgress`, the channel from an app to SpringBoard works). The research log stays in the build: it runs in Arc Search (`company.thebrowser.ArcMobile2`) and Safari (`com.apple.mobilesafari`) only when the file `OITIBrowserDump.enable` exists in that app's **Library** folder (not tmp: iOS may purge tmp, which cost one test round), and writes `OITIBrowser.log` next to it (an app cannot write `/tmp`). Everything phone-side is in `tools/browser_research.sh` (run on the phone with `sh`; the phone's shell is zsh and aborts a command whose `*` matches nothing). Put it on the phone once: `scp -P 2222 ~/OITUI/tools/browser_research.sh root@127.0.0.1:/var/mobile/br.sh`; log in once with `ssh -p 2222 root@127.0.0.1` and type the commands on the phone: `sh /var/mobile/br.sh enable` (then force-quit and reopen the browser), `status`, `test` (the channel test), `mark TEXT`, `log`, `clear`, `level 0|1`, `source on|off`, `disable`; a trailing `safari` addresses Safari. Safari was researched on 12 Nov 2026: it does not call the public `WKDownload` (`LEARNINGS.md`); the next round is section 26 (0.3.6 batch 1), which also adds Chrome (`chrome` as the trailing word).

## 24. 0.3.5: Arc Search downloads in Download Progress (build tag `OITI-exp-0.3.5-arc-a`; released as 0.3.5 on 11 Nov 2026)

New: **Settings > Insula > Download Progress > Show Arc Downloads** (key `DownloadBrowserEnabled`, default off, experimental; it needs Show Download Progress; Apple Mode and safe mode switch it off). Arc's newest download appears in the Island with its percentage (no file name yet: 0.3.6), in both looks, with the finished and cancelled states and the return to idle by percentage. Written and compile-checked, **not device-tested**. Arc has no pause button, so nothing is ever shown as paused.

**1. Push the batch and get the DEBUG build (PC, fish).** Check `git rev-parse` after the push: last time two commits never left the PC and an old package was installed.

```
cd ~/OITUI
tar -xzf ~/Downloads/oitui-v035-arc-source.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "0.3.5: Arc Search downloads in Download Progress"
git push origin experiments
git rev-parse HEAD origin/experiments
```

`git status --short` must list exactly the files named in the batch report; the last command must print the same hash twice (if not, stop: the push did not happen). Then wait for the CI run of that exact commit:

```
set SHA (git rev-parse HEAD)
set -e RUN
for i in (seq 36)
    set RUN (gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId")
    if test -n "$RUN"
        break
    end
    sleep 5
end
echo $RUN
gh run watch $RUN --exit-status
rm -rf ~/Downloads/oiti-debug
gh run download $RUN -D ~/Downloads/oiti-debug
find ~/Downloads/oiti-debug -name '*.deb'
```

`echo $RUN` must print one number, the last command two `.deb` files.

**2. Install (PC).**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-d; mkdir /var/mobile/oiti-d'
scp -P 2222 (find ~/Downloads/oiti-debug -name '*.deb') root@127.0.0.1:/var/mobile/oiti-d/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-d/*.deb; sbreload'
scp -P 2222 ~/OITUI/tools/browser_research.sh root@127.0.0.1:/var/mobile/br.sh
```

Wait about 20 s. Open Settings, Photos and Arc once: all must launch normally (the dylib loads into every app). Then log in once and type the rest on the phone:

```
ssh -p 2222 root@127.0.0.1
```

```
grep "START build" /tmp/OITIDebug.log | tail -n 1
sh /var/mobile/br.sh level 1
sh /var/mobile/br.sh enable
```

The first line must say `OITI-exp-0.3.5-arc-a`. `enable` also switches the Arc research log on, so the Arc side of every test below is logged too. Force-quit Arc and open it again, then:

```
sh /var/mobile/br.sh clear
sh /var/mobile/br.sh status
```

**3. Default off.** Open Settings > Insula > Download Progress: **Show Arc Downloads** is off. With it off (and Arc restarted), start a download in Arc (see 5): Arc works as before, and the Island shows nothing. In `status`, the Arc log must say `source off` or nothing about a source, and no `sent` lines.

**4. Switch it on.** In Settings turn on **Show Download Progress** and **Show Arc Downloads** (or on the phone: `sh /var/mobile/br.sh source on`). Then `sh /var/mobile/br.sh status`: the SpringBoard part must show `browser source on` (DOWNLOAD lines) and the Arc log `source on (SpringBoard's "Show Arc Downloads" state)` and the hook lines, without restarting Arc (Arc must still be open when you switch it on).

**5. The test downloads.** PC, terminal 2: `python3 ~/OITUI/tools/throttle_server.py --size-mb 200 --rate-mb 1`; open its link in Arc. Watch the Island and run `mark` on the phone at each step (`sh /var/mobile/br.sh mark TEXT`):
1. **Start.** The Island shows Arc's download once Arc reports a size (the first 9 to 25 s Arc reports none, so nothing shows). Then the percentage rises about once a second. Check both looks (Settings > Download Progress > Look: Minimal, Detailed). Mark `bar-visible`.
2. **Cancel** in Arc after about 30 s. The Island shows the short red "Cancelled" state, then goes. Mark `cancel-pressed`.
3. **Finish.** Stop the server (Ctrl+C) and run `python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2`, open the link, let it finish. The Island shows complete with the check, then goes (by your idle setting). Mark `finished`. Stay in Arc's downloads list: Arc calls cancel about 17 s after the finish; the Island must NOT show "Cancelled" for it. Mark `after-finish-17s`.
4. **Arc killed.** Start another download, force-quit Arc from the app switcher while the bar shows. Within about 2 s the Island shows "Cancelled" and goes. Mark `arc-killed`.
5. **Two downloads.** Start a download, then open the same link again in a second tab: the Island follows the newest download. Mark `second-download`.
6. **Switches during a download.** Start a download and turn **Show Arc Downloads** off in Settings: the bar goes at once, Arc keeps downloading, nothing crashes. Turn it on again and start a new one. Then turn **Apple Mode** on during a download: the bar goes; turn it off. Mark each.
7. **Regression.** The App Store source (a real install or update) and the test download in Settings still work; the Island, cards and notices look as before.

**6. Collect (type `exit` first, then PC terminal 1).**

```
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh log' > ~/Downloads/OITIBrowser-all.log
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh marks' > ~/Downloads/oiti-marks.txt
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh status' > ~/Downloads/oiti-status.txt
ssh -p 2222 root@127.0.0.1 'grep -E "DOWNLOAD|BROWSER" /tmp/OITIDebug.log' > ~/Downloads/oiti-download-lines.txt
```

Send me the four files, and what you saw on the Island at each marked step (bar, percentage, look, any glitch).

**7. Put the phone back.**

```
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh disable; sh /var/mobile/br.sh level 0'
```

Keep **Show Arc Downloads** on if you like it; it is off by default for everyone else.

## 25. 0.3.5 release candidate: test the exact release package, then release (done on 11 Nov 2026; superseded by section 30, which fixes the release notes step: `--notes`, never `--notes-file`)

Changes since the Arc test (section 24): the Detailed look no longer repeats the percentage (percentage-only sources, so App Store and Arc: the line under the bar is `Downloading · ~1 min left`, the label on the right is the percentage), OITI `control` `0.3.5`, build tag `OITI-0.3.5`, Settings tag `OITIPrefs-0.3.5`, docs. OITCore stays `0.1.0`. The release package is `FINALPACKAGE=1`, `DiagnosticsLevel` 0.

**1. Push (PC, fish).** Check the push with `git rev-parse`:

```
cd ~/OITUI
tar -xzf ~/Downloads/oitui-v035-rc.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "OITI 0.3.5 release candidate"
git push origin experiments
git rev-parse HEAD origin/experiments
```

`git status --short` must list exactly the files in the batch report; the last line must print the same hash twice.

**2. The normal CI run of that commit must be green, then run the release workflow** (the release workflow file is on `main`, so the manual run works):

```
set SHA (git rev-parse HEAD)
set -e RUN
for i in (seq 36)
    set RUN (gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId")
    if test -n "$RUN"
        break
    end
    sleep 5
end
echo $RUN
gh run watch $RUN --exit-status
gh workflow run release-oiti.yml --ref experiments
set -e RELRUN
for i in (seq 36)
    set RELRUN (gh run list --workflow=release-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId" | head -n 1)
    if test -n "$RELRUN"
        break
    end
    sleep 5
end
echo $RELRUN
gh run watch $RELRUN --exit-status
rm -rf ~/Downloads/oiti-rc
gh run download $RELRUN -D ~/Downloads/oiti-rc
find ~/Downloads/oiti-rc -name '*.deb'
shasum -a 256 (find ~/Downloads/oiti-rc -name '*.deb')
```

Both `echo` lines must print one number. The `find` must list exactly two files, `com.wilburt.oitcore_0.1.0...deb` and `com.wilburt.oiti_0.3.5...deb`, with no `debug` in the names. If the manual `gh workflow run` answers an HTTP error, tell me; the fallback is a release-candidate tag (`git tag v0.3.5-rc.1`, `git push origin v0.3.5-rc.1`, find the run by `--branch v0.3.5-rc.1`).

**3. Install those exact files and check what is installed.**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-rc; mkdir /var/mobile/oiti-rc'
scp -P 2222 (find ~/Downloads/oiti-rc -name '*.deb') root@127.0.0.1:/var/mobile/oiti-rc/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-rc/*.deb; sbreload'
```

Wait about 20 s, open Settings, Photos and Arc once, then:

```
ssh -p 2222 root@127.0.0.1
```

On the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
defaults read com.wilburt.oiti.prefs DiagnosticsLevel
defaults read com.wilburt.oiti.prefs DownloadBrowserEnabled
sh /var/mobile/br.sh level 0
sh /var/mobile/br.sh disable
```

Expect `Version: 0.3.5` (no `+debug`), `Version: 0.1.0`, `build=OITI-0.3.5`, and for the two `defaults read` lines either `0` or `does not exist` (default off; a `1` is only fine if you turned it on yourself). `level 0` and `disable` (the Arc research file) put the phone in the state a user has. If `dpkg -s` shows anything else, stop and send me the lines.

**4. The checks on the release package** (answer yes or no to each, and tell me what you saw if it is not a plain yes):
1. Settings > Insula shows `0.3.5` at the bottom; every page opens; Download Progress shows **Show Arc Downloads**, off.
2. Stock look: with every Island setting at its default the Island and a real notification look stock.
3. Respring-loop guard (section 7 and section 21, step 3): five `sbreload` about 10 s apart trip it, the banner appears, **Clear Safe Mode & Respring** brings OITI back.
4. Show Download Progress and Show Arc Downloads on (Settings, or `sh /var/mobile/br.sh source on`), Arc already open: start a download (cellular is fine). The bar appears with Arc's percentage once Arc reports a size. **Detailed look: one percentage** (on the right), the line under the bar says `Downloading` or `Downloading · ~N s left`. **Minimal look:** one percentage right of the bar.
5. Cancel in Arc: short red `Cancelled`, then idle.
6. A download that finishes: complete with the check, then idle; about 17 s later no `Cancelled` appears.
7. Force-quit Arc during a download: `Cancelled` within about 2 s.
8. **Show Arc Downloads** off during a download: the bar goes, Arc keeps going. **Apple Mode** on during a download: the bar goes.
9. A real App Store install or update, if you have one, in the Detailed look: the same one-percentage line.
10. Set the phone back: `sh /var/mobile/br.sh level 0`.

**5. The verdict.** I give you my honest readiness verdict from your answers, and the release happens only if we both agree.

**6. Release (only after we both agree; I give the notes text).** Save the notes (outside the repo):

```
nano ~/oiti-0.3.5-notes.md
```

The text:

```
**Browser downloads for Download Progress.** Arc Search downloads now show in the Island with their percentage, in both looks, with the finished and cancelled states and the return to idle by percentage. Turn it on in Settings > Insula > Download Progress > Show Arc Downloads (off by default, experimental).

**Detailed look:** for percentage-only downloads (Arc and the App Store) the line under the bar no longer repeats the percentage.

**Known limits:** Arc Search only (tested with 1.49.0), percentage only (no file name yet), no pause (Arc has none); Safari and Chrome are not supported yet. Tested only on an iPhone 8 Plus (iOS 16.7.16, Dopamine 3). Download Progress, the notification stack and Status Bar are still experimental.
```

Then, one block at a time (the squash merge deletes `experiments` on GitHub; check the PR state first):

```
cd ~/OITUI
git status --short
gh pr create --base main --head experiments --title "OITUI 0.3.5" --body "Arc Search downloads in Download Progress."
gh pr diff --name-only
gh pr merge --squash
gh pr view --json state,mergeCommit
```

The state must say `MERGED`. Then check the tested tree is what landed (the release run's commit is `$SHA` from step 2; if the variable is gone, use the hash printed by `git rev-parse HEAD` in step 1):

```
git fetch --prune origin
git switch main
git pull --ff-only
git rev-parse $SHA^{tree}
git rev-parse origin/main^{tree}
```

The two hashes must be identical. Tag first, then the Release with `--verify-tag`:

```
git tag -a v0.3.5 -m "OITUI 0.3.5"
git push origin v0.3.5
gh release create v0.3.5 --verify-tag --title "OITUI 0.3.5" --notes-file ~/oiti-0.3.5-notes.md (find ~/Downloads/oiti-rc -name '*.deb')
gh release view v0.3.5
```

Attach the files from `~/Downloads/oiti-rc` (the tested artifact), not a rebuild: pushing the tag starts a second, untested release build of the same sources. Last, recreate `experiments` from `main` (the block in `WORKFLOW.md`).

## 26. 0.3.6 batch 1: browser research build (build tag `OITI-exp-0.3.6-a`; nothing new in the Island)

Research only. No setting is added, removed or changed, and no default changes. New in the research log (only for an app whose Library folder holds `OITIBrowserDump.enable`): **Chrome** (`com.google.chrome.ios`) joins Arc Search and Safari; a **class census** (every loaded Objective-C class with "download" in its name, and its related methods) 8 s after launch and on every `test`; the **file name** a download delegate is given (Arc and Chrome, if they use `WKDownload`); and a **file name transport test**: `test` publishes a sample name through eight libnotify states and SpringBoard logs what it read. Protocol version 2 (browser ID, name flag, name chunks) is defined in `Browser/OITIBrowserProtocol.h` and checked by `tools/browser_protocol_test.c`, but nothing sends or reads it in a real download yet (batch 2). Written, compile-checked and PC-tested; **not device-tested**.

The launch path: the only change is a third bundle ID (`com.google.chrome.ios`) in the allowlist comparison that every non-SpringBoard process runs, plus a `dispatch_after` that is scheduled only when the enable file exists. The `%ctor` order, `preferencesChanged()` and the headers they import are untouched (`tools/check_ctor_path.py` passes). The normal safe first run applies: keep a second SSH session on `tail -F /tmp/OITIDebug.log`; if an app or SpringBoard misbehaves, Dopamine > Settings > Tweak Injection off, jailbreak, then `mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off`.

**1. Push the batch and get the DEBUG build (PC, fish).**

```
cd ~/OITUI
tar -xzf ~/Downloads/oitui-v036-research.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "0.3.6 batch 1: browser research build (census, file name, Chrome, protocol v2)"
git push origin experiments
git rev-parse HEAD origin/experiments
```

`git status --short` must list exactly the files named in the batch report; the last command must print the same hash twice. Then fetch the CI build of that commit with the block in section 24, step 1 (`gh run list ... select(.headSha==...)`, `gh run watch`, `gh run download`).

**2. Install (PC)** with the block in section 24, step 2 (it also copies `br.sh`). Open Settings, Photos, Safari and Chrome once: all must launch normally. Then on the phone (`ssh -p 2222 root@127.0.0.1`):

```
grep "START build" /tmp/OITIDebug.log | tail -n 1
sh /var/mobile/br.sh level 1
sh /var/mobile/br.sh disable
sh /var/mobile/br.sh disable safari
sh /var/mobile/br.sh disable chrome
```

The first line must say `OITI-exp-0.3.6-a`. The three `disable` lines make sure no browser has an enable file: `test` is answered by every browser that has one, and their name tests would overwrite each other. Test **one browser at a time** (below).

**3. One browser.** The examples are for Chrome. For Safari write `safari` as the last word instead of `chrome`; for Arc Search leave the browser word out. Order that works: `clear` first, then `enable`, then force-quit and reopen the browser (a `clear` after the browser started deletes the first lines of its session). Example for Chrome:

```
sh /var/mobile/br.sh clear chrome
sh /var/mobile/br.sh enable chrome
```

Force-quit Chrome, open it again, wait 15 s, then:

```
sh /var/mobile/br.sh status chrome
```

The browser log must show `browser research dump is on in com.google.chrome.ios`, the hook lines, and `census (8 s after launch) ... summary`. Then start a download from the PC (terminal 2): `python3 ~/OITUI/tools/throttle_server.py --size-mb 400 --rate-mb 1`, open its link in the browser, and on the phone:

```
sh /var/mobile/br.sh mark download-started
sh /var/mobile/br.sh test chrome
sleep 3
sh /var/mobile/br.sh mark test-during-download
```

Cancel the download in the browser, `mark cancel-pressed`, then run the server again with `--size-mb 100 --rate-mb 2`, open the link, let it finish, `mark finished`, and run `sh /var/mobile/br.sh test chrome` once more (`mark test-after-finish`). In Safari, the census during a download is the important one.

**4. Collect (PC, once per browser; swap `chrome` for `safari`, or leave the word out for Arc, in the file names and in the `log` and `status` commands).**

```
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh log chrome' > ~/Downloads/OITIBrowser-chrome.log
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh marks' > ~/Downloads/OITI-marks-chrome.txt
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh status chrome' > ~/Downloads/OITI-status-chrome.txt
ssh -p 2222 root@127.0.0.1 'grep "name test" /tmp/OITIDebug.log | tail -n 6' > ~/Downloads/OITI-nametest.txt
```

After the run, on the phone: `sh /var/mobile/br.sh level 0` and `sh /var/mobile/br.sh disable chrome` (and for the other browsers).

**What a good run looks like.** Browser log: one `name test: 56 of 77 bytes packed in 8 chunk states (0 failures)` per `test`, and SpringBoard (level 1): `name test: pid <pid> serial <n>: read failures=0 header=0x... length=56 valid UTF-8=1 name=OITI-test café ファイル ✓ long-file-name-for-the-` (the sample is 77 bytes, cut to 56). For Arc and Chrome, if they use `WKDownload`: `destination hook installed on <delegate class>` and, per download, `WKDownload <id> destination: suggestedFilename=<the real name> ...`. For Safari: `census (...) image <path>: ... with "download": <class names>` and the `class <name> (super ...) ... related: <selectors>` lines that follow. Send the files; I do not need them earlier than that.

## 27. 0.3.6 batch 2: Arc and Chrome with the file name, Safari probe (build `OITI-exp-0.3.6-b`)

Written and compile-checked, **not device-tested**. What changed: Arc Search and Chrome publish their newest download (protocol version 2, browser ID) and the Island shows `Arc - <file name>` or `Chrome - <file name>` (`Download` when no name arrived); the switch label is "Show Browser Downloads" (key `DownloadBrowserEnabled`, off by default, no new settings); browser file names are not in the default log; Safari gets a log-only probe of its private download classes. The launch path: the allowlist comparison and the Chrome publisher flag only (`tools/check_ctor_path.py` passes); the safe first run of section 26 applies.

**Push and install** as in section 26, steps 1 and 2, with the archive `oitui-v036-publish.tar.gz` and the commit message `0.3.6 batch 2: Arc and Chrome with the file name, protocol v2 live, Safari probe`. The first line after installing must say `OITI-exp-0.3.6-b`:

```
grep "START build" /tmp/OITIDebug.log | tail -n 1
```

**Island test (Arc, then Chrome).** On the phone, switch the browser source on (Settings > Insula > Download Progress > Show Download Progress and Show Browser Downloads, or `sh /var/mobile/br.sh source on`) and set `sh /var/mobile/br.sh level 1`. Force-quit the browser after switching the source on. PC, terminal 2, the first download with a long name (no spaces in the name):

```
python3 ~/OITUI/tools/throttle_server.py --size-mb 200 --rate-mb 1 --name Quarterly-report-final-version-2026-long-file-name-test.bin
```

Open the printed link in the browser (in Chrome tap "Download" in its bar). Expected: the Island shows the bar with the browser's name and the file name (cut at the end if it is too long), in both looks; cancel in the browser: the red Cancelled state; start it again and let it finish: the finished state. Then the short one: `--size-mb 100 --rate-mb 2 --name test.bin` and check that the name is `test.bin`. In Chrome the first, immediate cancel of the link must show nothing. Check the logs (PC):

```
ssh -p 2222 root@127.0.0.1 'grep "file name for\|name tokens\|started browser\|replaces" /tmp/OITIDebug.log | tail -n 20' > ~/Downloads/OITI-batch2-names.txt
ssh -p 2222 root@127.0.0.1 'grep -c "file name not logged" /tmp/OITIDebug.log; grep -c "test.bin" /tmp/OITIDebug.log'
```

The last two numbers: the first must be above 0 for a download run at level 1, and `test.bin` is expected only on the `file name for` lines (level 1), not on the `started` lines.

**Safari probe.** On the phone: `sh /var/mobile/br.sh level 1`, `sh /var/mobile/br.sh disable` and `disable chrome`, then `clear safari`, `enable safari`, force-quit and reopen Safari, wait 15 s, download the 400 MB file (section 26, step 3: marks, `test safari` during the download, cancel, then the 100 MB one to the end). Collect with the commands of section 26 step 4 (the log is `sh /var/mobile/br.sh log safari`). The log must show `Safari probe: installing` and per selector `hooked (encoding ...)` or why not; the calls follow when a download runs.

After the run: `sh /var/mobile/br.sh level 0`, `sh /var/mobile/br.sh disable safari`, and `sh /var/mobile/br.sh source off` if you do not want the browser source on.

## 28. 0.3.6 batch 3: the Diagnostics page and the report button

Written and compile-checked; the text helper is PC-tested (`tools/report_text_test.c`); **not device-tested**. Nothing is on the tweak's launch path: the new code is in the Settings bundle (`OITIReport.m`, `OITIDiagnosticsListController.m`, `OITIReportText.h`, `Diagnostics.plist`), runs when a button is tapped, reads files and changes nothing except "Clear Log Files" and the Log Detail picker (`DiagnosticsLevel`, default Normal). No other setting changed. Install it with the same blocks as sections 26 and 27 (archive `oitui-v036-report.tar.gz`; commit message `0.3.6 batch 3: Diagnostics page, report button, issue template`).

**Device checks (answer yes or no to each; they decide whether it ships):**

1. Settings > Insula shows a row "Diagnostics" in a card of its own under "Status Bar (Experimental)" (moved there in RC 2, 15 Nov 2026; it was first between Download Progress and Color and Opacity), and it opens a page with the groups Report, Logging and Log Files.
2. "Copy Report to Clipboard": an alert "Report copied" appears within about a second; paste into Notes. The text starts with `Insula diagnostics report (short)`, has the sections Device, Insula, Settings and two Log sections, and is shorter than about 50 KB.
3. In the pasted text, "Machine" and "iOS" are right, "Latest SpringBoard session start in the log" shows the build tag you installed, and "ArtworkDeviceSubType" matches whether the Island is on (2556) or off.
4. Set Log Detail to Detailed, respring, wait two minutes, tap Copy Report again: the log part now contains `STATUSBAR` lines (the provider report). Make a notification arrive (any app): the pasted text must not contain the notification's title or message, and a browser download must not show its file name (look for `(removed from the report)`).
5. "Share Full Report": the share sheet opens with a file `Insula-report.txt`; saving it to Files works; it is longer than the short report.
6. "Clear Log Files" asks first; after Clear, the next Copy Report has a short log. Set Log Detail back to Normal afterwards.
7. Settings > Insula and every other Insula page still open normally and every Island setting at its default still looks stock.

If anything fails, send me the report text (check that it holds nothing you do not want to share) or a description of what you saw. Terminal check of the log files, if you want one (phone):

```
ls -l /tmp/OITIDebug.log /tmp/OITIPrefsDebug.log
```

**For a bug reporter (text for a GitHub reply, Insula 0.3.6 or newer):** Settings > Insula > Diagnostics > set Log Detail to Detailed > respring > wait two minutes > reproduce the problem > Copy Report to Clipboard > paste it into the issue. Reporters on older versions still need the SSH steps in section 12.

## 29. 0.3.6 batch 4: live Log Detail, Run Status Bar Check, environment checks (build `OITI-exp-0.3.6-c`)

Written and compile-checked; **not device-tested**. Settings bundle only (no launch-path change; the tweak changed only its build tag). No setting added or changed. Install with the blocks of sections 26 and 27 (archive `oitui-v036-statusbar.tar.gz`; commit message `0.3.6 batch 4: live Log Detail, Run Status Bar Check, environment checks, README`). The first line after installing must say `OITI-exp-0.3.6-c`.

**Device checks (yes or no each):**

1. Log Detail is Normal. Open Diagnostics > Run Status Bar Check: an alert says Log Detail is Normal (nothing is sent).
2. Set Log Detail to Detailed **without** responring. Wait 5 s, tap Copy Report and paste into Notes: the log part contains `DUMP trigger polling started` (the level applied live).
3. Tap Run Status Bar Check: "Check requested". Wait 5 s, Copy Report again: the log part has `STATUSBAR BEGIN reason=darwin-notification` lines and `CHOICE`/`PROVIDER` lines.
4. The pasted report has a section `== Environment checks ==` with the iOS version (and "the iOS version Insula is built and tested for (16)"), a jailbreak layout guess (rootless on your phone), the UIKit class and method as `present`, a list of `_UIStatusBarVisualProvider_*` classes and `override: none`.
5. Set Log Detail back to Normal; the picker shows Normal.
6. The footer under Log Detail reads naturally and says the level takes effect at once.

## 30. 0.3.6 release candidate: test the exact release package, then release

Changes since batch 4: `OITI/control` `0.3.6`, build tag `OITI-0.3.6`, Settings tag `OITIPrefs-0.3.6`, docs (Safari findings; Safari moved to 0.3.7). OITCore stays `0.1.0`. No code change beyond the version strings, so the device-tested behavior of batches 2, 3 and 4 is what ships; the release build differs from the CI debug build by `FINALPACKAGE=1` only (quiet defaults, no `+debug`).

**RC 2 (15 Nov 2026).** RC 1 passed all 12 checks below on the release package built from `d9f331a`. Then the owner asked to move the **Diagnostics** row out of the link list (between Download Progress and Color and Opacity) into a card of its own under the **Status Bar (Experimental)** group: only `OITI/OITIPrefs/Resources/Root.plist` changed (the link cell moved, plus an empty group on each side; `tools/check_settings.py` and the offline check pass). It is a different package, so the release workflow is run again and the new files are installed; RC 2 needs only the short check below, not all 12 again: (a) Settings > Insula: the list Startup Animation, Notifications, Download Progress, Color and Opacity, Scale is back to its old five rows, and **Diagnostics** is a card of its own under Status Bar Layout, above the Source Code and Twitter buttons; (b) every row still opens, Diagnostics included; (c) Copy Report works and its session line says `OITI-0.3.6`; (d) `dpkg -s com.wilburt.oiti | grep Version` says `0.3.6` with no `+debug`. Archive `oitui-v036-rc2.tar.gz`, commit message `Move the Diagnostics row to its own card under Status Bar`.

**1. Push (PC, fish).**

```
cd ~/OITUI
tar -xzf ~/Downloads/oitui-v036-rc.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "OITI 0.3.6 release candidate"
git push origin experiments
git rev-parse HEAD origin/experiments
```

`git status --short` must list exactly these 6 files: `COMMANDS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `OITI/Tweak.xm`, `OITI/control`, `OITI/OITIPrefs/OITIRootListController.m`; the last line must print the same hash twice.

**2. The normal CI run must be green, then run the release workflow:**

```
set SHA (git rev-parse HEAD)
set -e RUN
for i in (seq 36)
    set RUN (gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId")
    if test -n "$RUN"
        break
    end
    sleep 5
end
echo $RUN
gh run watch $RUN --exit-status
gh workflow run release-oiti.yml --ref experiments
set -e RELRUN
for i in (seq 36)
    set RELRUN (gh run list --workflow=release-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId" | head -n 1)
    if test -n "$RELRUN"
        break
    end
    sleep 5
end
echo $RELRUN
gh run watch $RELRUN --exit-status
rm -rf ~/Downloads/oiti-rc
gh run download $RELRUN -D ~/Downloads/oiti-rc
find ~/Downloads/oiti-rc -name '*.deb'
shasum -a 256 (find ~/Downloads/oiti-rc -name '*.deb')
```

Both `echo` lines must print one number. The `find` must list exactly `com.wilburt.oitcore_0.1.0...deb` and `com.wilburt.oiti_0.3.6...deb`, with no `debug` in the names.

**3. Install those exact files (PC), then check what is installed.**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-rc; mkdir /var/mobile/oiti-rc'
scp -P 2222 (find ~/Downloads/oiti-rc -name '*.deb') root@127.0.0.1:/var/mobile/oiti-rc/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-rc/*.deb; sbreload'
```

Wait about 20 s, open Settings, Photos, Safari, Chrome and Arc once, then `ssh -p 2222 root@127.0.0.1` and on the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
defaults read com.wilburt.oiti.prefs DiagnosticsLevel
defaults read com.wilburt.oiti.prefs DownloadBrowserEnabled
sh /var/mobile/br.sh level 0
sh /var/mobile/br.sh disable
sh /var/mobile/br.sh disable safari
sh /var/mobile/br.sh disable chrome
```

Expect `Version: 0.3.6` (no `+debug`), `Version: 0.1.0`, `build=OITI-0.3.6`, and for the two `defaults read` lines `0` or `does not exist` (a `1` is fine only if you turned it on yourself). The last four lines put the phone in the state a user has (no research files, level 0).

**4. The checks on the release package** (yes or no each; tell me what you saw if it is not a plain yes):
1. Settings > Insula shows `0.3.6` at the bottom; every page opens, including Diagnostics; Download Progress shows **Show Browser Downloads**, off.
2. Stock look: with every Island setting at its default the Island and a real notification look stock.
3. Respring-loop guard (sections 7 and 21, step 3): five `sbreload` about 10 s apart trip it, the banner appears, **Clear Safe Mode & Respring** brings OITI back.
4. Show Download Progress and Show Browser Downloads on (Settings, or `sh /var/mobile/br.sh source on`), Arc open: a download shows `Arc - <file name>` and the percentage; the Detailed look has one percentage.
5. Chrome open (tap "Download" in its bar): `Chrome - <file name>`; the immediate first cancel Chrome makes shows nothing.
6. In each browser: cancel shows the short red `Cancelled`, then idle; a finished download shows the check, then idle, and no `Cancelled` appears about 17 s later.
7. Force-quit a browser during a download: `Cancelled` within about 2 s.
8. Show Browser Downloads off during a download: the bar goes, the browser keeps going. Apple Mode on during a download: the bar goes.
9. Safari still opens and downloads a file normally with the switch on (Safari shows nothing in the Island; that is expected).
10. Diagnostics on the release package: Copy Report works; the report says `OITI-0.3.6` in the session line and has `== Environment checks ==`; Log Detail Detailed then Run Status Bar Check works; set it back to Normal.
11. A real App Store install or update, if you have one: unchanged (one percentage in the Detailed look).
12. Set the phone back: `sh /var/mobile/br.sh level 0`.

**5. The verdict.** I give you my honest readiness verdict from your answers, and the release happens only if we both agree.

**6. Release (only after we both agree).** The text of the GitHub Release is the only release note (no notes file, no `--notes-file`; WORKFLOW.md). One block at a time (the squash merge deletes `experiments` on GitHub; check the PR state first):

```
cd ~/OITUI
git status --short
gh pr create --base main --head experiments --title "OITUI 0.3.6" --body "Chrome and file names in Download Progress, Diagnostics page with a report button."
gh pr diff --name-only
gh pr merge --squash
gh pr view --json state,mergeCommit
```

The state must say `MERGED`. Then check the tested tree is what landed (`$SHA` from step 2; if the variable is gone, use the hash from step 1):

```
git fetch --prune origin
git switch main
git pull --ff-only
git rev-parse "$SHA^{tree}"
git rev-parse "origin/main^{tree}"
```

The two hashes must be identical. Tag first, then the Release with `--verify-tag`:

```
git tag -a v0.3.6 -m "OITUI 0.3.6"
git push origin v0.3.6
gh release create v0.3.6 --verify-tag --title "OITUI 0.3.6" --notes '**Download Progress: Chrome and file names.** Chrome downloads now show in the Island like Arc Search downloads, and both show the file name next to the percentage. The switch is now called Show Browser Downloads (Settings > Insula > Download Progress; off by default, experimental). File names never go into the default log.

**New: Diagnostics page** (Settings > Insula > Diagnostics). Copy Report to Clipboard puts a report for a bug report on the clipboard (device, iOS version, Insula settings and log; notification text and download file names are removed, but read it before you post it). Share Full Report makes a longer file. Log Detail (Normal or Detailed) replaces the SSH step and applies at once, Run Status Bar Check writes the status bar report without a respring, and Clear Log Files deletes the logs. There is also an issue template on GitHub.

**Known limits:** Safari downloads are not supported yet (planned for 0.3.7). Insula is built and tested for rootless jailbreaks on iOS 16 only (tested on an iPhone 8 Plus, iOS 16.7.16, Dopamine 3); other iOS versions and roothide are not supported. Download Progress, the notification stack and Status Bar are still experimental.' (find ~/Downloads/oiti-rc -name '*.deb')
gh release view v0.3.6
```

Attach the files from `~/Downloads/oiti-rc` (the tested artifact), not a rebuild: pushing the tag starts a second, untested release build of the same sources. Last, recreate `experiments` from `main` (the block in `WORKFLOW.md`).

## 31. 0.3.7 batch 1: the Safari source (build tag `OITI-exp-0.3.7-a`)

Written, compile-checked (`-Wall -Wextra`: 0 warnings) and model-tested on the PC (`tools/safari_source_model.py`), **not device-tested**. What is new: with **Show Download Progress** and **Show Browser Downloads** on, Safari's newest download appears in the Island as `Safari - <file name>` with the percentage, the finished state and the red Cancelled state. No new setting, no new default (Show Browser Downloads stays off by default). How: MobileSafari hooks the private `_SFDownloadDispatcher` calls (the eight selectors measured on 15 Nov 2026, each only when its encoding matches), only after SpringBoard's flag turns on; the hot `didWriteData` call stores two integers; once a second a timer sends protocol v2 with browser ID 2. SpringBoard needed one `case` (Safari, `com.apple.mobilesafari`). Safari no longer installs the public `WKDownload` hooks (it never calls them), so nothing can be published twice.

**Not handled yet, on purpose (batch 2 decides from this run's log):** Private Browsing downloads are NOT hidden (they show like any other; the research log records what the download's web view says about its data store), a failed download and a download-process crash end the bar as cancelled (unverified: neither was seen so far), a download that was already running when the switch went on is picked up at its next write with the title `Download` (name unknown), and with two downloads at once the newest is shown (when it ends, the older one that is still writing is shown as a new `Download`).

**The launch path.** In MobileSafari the `%ctor` now does what it already did in Arc and Chrome: one file-exists check and a block on the main queue that registers for SpringBoard's flag. No hook is installed at launch (unless the research enable file exists), no UIKit call, `tools/check_ctor_path.py` passes. The safe first-run procedure of section 26 applies: keep a second SSH session on `tail -F /tmp/OITIDebug.log`; if Safari or SpringBoard misbehaves, Dopamine > Settings > Tweak Injection off, jailbreak, then `mv /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist /var/jb/Library/MobileSubstrate/DynamicLibraries/OITI.plist.off`.

**1. Push the batch and get the DEBUG build (PC, fish).** `git status --short` must list exactly these 8 files: `COMMANDS.md`, `DIAGNOSTICS.md`, `OITI/Browser/OITIBrowserDump.xm`, `OITI/DownloadProgress/OITIBrowserSource.xm`, `OITI/Tweak.xm`, `OVERVIEW.md`, `tools/safari_source_model.py` (new, shown as `??` until added), `tools/throttle_server.py`.

```
cd ~/OITUI
tar -xzf ~/Downloads/oitui-v037-safari-source.tar.gz -C ~/OITUI .
git status --short
git add -A
git commit -m "0.3.7 batch 1: Safari source (_SFDownloadDispatcher), research additions"
git push origin experiments
git rev-parse HEAD origin/experiments
```

The last command must print the same hash twice (if not, stop). Then fetch the CI build of that exact commit:

```
set SHA (git rev-parse HEAD)
set -e RUN
for i in (seq 36)
    set RUN (gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId")
    if test -n "$RUN"
        break
    end
    sleep 5
end
echo $RUN
gh run watch $RUN --exit-status
rm -rf ~/Downloads/oiti-debug
gh run download $RUN -D ~/Downloads/oiti-debug
find ~/Downloads/oiti-debug -name '*.deb'
```

`echo $RUN` must print one number, the last command two `.deb` files.

**2. Install (PC).** Terminal 2 first: `ssh -p 2222 root@127.0.0.1` and then `tail -F /tmp/OITIDebug.log` (leave it running). Terminal 1:

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-d; mkdir /var/mobile/oiti-d'
scp -P 2222 (find ~/Downloads/oiti-debug -name '*.deb') root@127.0.0.1:/var/mobile/oiti-d/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-d/*.deb; sbreload'
scp -P 2222 ~/OITUI/tools/browser_research.sh root@127.0.0.1:/var/mobile/br.sh
ssh -p 2222 root@127.0.0.1 'grep -c "source on" /var/mobile/br.sh'
```

The last line must print a number above 0 (the copy of `br.sh` is there). Wait about 20 s. **Default-state check:** with the switch off and no enable file, open Settings, Photos, Arc, Chrome and Safari once: all must launch normally, and Safari must download a file with its own indicator and nothing in the Island. Then on the phone (`ssh -p 2222 root@127.0.0.1`):

```
export PATH=$PATH:/var/jb/usr/bin
dpkg -s com.wilburt.oiti | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
```

`Version` is `0.3.6` with `+debug`; the second line must say `OITI-exp-0.3.7-a`.

**3. Phone setup for the run (phone).** The order matters (`clear` before `enable`, then force-quit Safari):

```
sh /var/mobile/br.sh level 1
sh /var/mobile/br.sh disable
sh /var/mobile/br.sh disable chrome
sh /var/mobile/br.sh disable safari
sh /var/mobile/br.sh clear safari
sh /var/mobile/br.sh enable safari
sh /var/mobile/br.sh source on
```

Force-quit Safari, open it again, wait 15 s, then `sh /var/mobile/br.sh status safari`. The log must show `Safari probe: installing`, `-[_SFDownloadDispatcher _download:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:] hooked (encoding v48@0:8@16Q24Q32Q40, source)` (and the other seven selectors the same way), and for `startDownloadFromWebView:URL:` and `downloadFromWKDownload:userInitiatedAction:` either `hooked` or `has another shape (encoding ...); no hook` (both outcomes are information).

**4. The run.** The server (PC, terminal 3), then open its printed link in Safari and tap Download. `mark` lines go on the phone and give the log its time stamps. Answer yes or no to each check; add what you saw where the check says "write down".

T1, a normal download:

```
python3 ~/OITUI/tools/throttle_server.py --size-mb 400 --rate-mb 1 --name test.bin
```
```
sh /var/mobile/br.sh mark T1-started
```
Check: within a few seconds the Island shows `Safari - test.bin` and the percentage rises. Both looks if you like (Settings > Insula > Download Progress).

T2, cancel: cancel in Safari's download list, then `sh /var/mobile/br.sh mark T2-cancelled`. Check: the red Cancelled state, then the Island goes back to idle.

T3, finish: stop the server (Ctrl+C) and run `python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2 --name test.bin`, download it to the end, `sh /var/mobile/br.sh mark T3-finished`. Check: the finished state (check mark) at the end.

T4, two downloads: terminal 3 `python3 ~/OITUI/tools/throttle_server.py --size-mb 400 --rate-mb 1 --name one.bin --port 8099`, terminal 4 `python3 ~/OITUI/tools/throttle_server.py --size-mb 300 --rate-mb 1 --name two.bin --port 8100`. Download one.bin, then two.bin (use the links each server prints). `sh /var/mobile/br.sh mark T4-both-running`. Check: the Island shows `Safari - two.bin` (the newest). Cancel two.bin in Safari, `mark T4-two-cancelled`, and write down what the Island shows for the next 10 s (expected: `Safari - Download` for one.bin). Cancel one.bin too.

T5, the switch mid-download: start the 400 MB download again (T1 server). Then on the phone: `sh /var/mobile/br.sh source off` (the bar goes, Safari keeps downloading: write down), wait 10 s, `sh /var/mobile/br.sh source on`. Check: within a few seconds the Island shows `Safari - Download` with the percentage again (the name is unknown to a download picked up mid-way). Cancel the download.

T6, the server dies: start the 400 MB download, let it run to about 10 percent, press Ctrl+C in the server's terminal. `sh /var/mobile/br.sh mark T6-server-stopped`. Write down: what Safari shows, and whether the Island bar goes away (red Cancelled) or stays; wait up to 60 s. Do not retry.

T7, no Content-Length: `python3 ~/OITUI/tools/throttle_server.py --no-length --size-mb 100 --rate-mb 2 --name nolen.bin`. Download it. Check: nothing breaks; write down what the Island shows while it downloads (expected: nothing) and at the end (expected: the finished state or nothing).

T8, Private Browsing: open a private tab in Safari, download `test.bin` (100 MB at 2 MB/s), `sh /var/mobile/br.sh mark T8-private`. Write down whether the Island shows it (expected in this batch: yes).

T9, Safari killed: start the 400 MB download and force-quit Safari. Check: the Island bar ends (red Cancelled) within about 3 s.

T10, Arc still works: `sh /var/mobile/br.sh disable safari`, then a 100 MB download in Arc. Check: `Arc - test.bin`, rising percentage, finished state.

T11, back to the default: `sh /var/mobile/br.sh source off`, `sh /var/mobile/br.sh disable safari`, force-quit Safari, open it, download any file. Check: Safari downloads normally, nothing in the Island, no crash.

**5. Collect (PC).** Only after T1 to T11; the third file is the SpringBoard side:

```
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh log safari' > ~/Downloads/OITIBrowser-safari.log
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/br.sh marks' > ~/Downloads/OITI-marks-safari.txt
ssh -p 2222 root@127.0.0.1 'grep "DOWNLOAD" /tmp/OITIDebug.log | tail -n 120' > ~/Downloads/OITI-batch1-springboard.txt
```

After the run, on the phone: `sh /var/mobile/br.sh level 0`, `sh /var/mobile/br.sh disable safari`, and `sh /var/mobile/br.sh source off` if you do not want the source on.

**What a good run looks like (Safari log).** `Safari source: download 1 begun (start; serial 1; object 0x...)`, `Safari source: file name test.bin`, `Safari source: sent running for download 1 (serial 1, <n>/10000, name test.bin)` about once a second, then `Safari source: the download ended (finished)` and `sent finished`; the probe lines now end in `main=1` or `main=0` (is the dispatcher called on the main thread) and the write line carries `arg=<class> <pointer>` (the first argument of the write call, which the source keys on). The `originatingWebView -> webView=... persistent=1` line after each start is the Private Browsing evidence (`persistent=0` in T8 would be the answer; `does not answer originatingWebView` means another way is needed).

## 32. 0.3.7 release candidate: test the exact release package, then release

Changes since batch 1 (`OITI-exp-0.3.7-a`): `OITI/control` `0.3.7`, build tag `OITI-0.3.7`, Settings tag `OITIPrefs-0.3.7`, the Show Download Progress footer (`Downloads.plist`) and `README.md` name Safari and say that Safari's Private Browsing downloads are not shown, docs, and one code change (batch 3, `OITI/Browser/OITIBrowserDump.xm`): a Safari download from a private tab, or one that cannot be told from one, is hidden (the web view's data store is read once when a download begins; measured on 18 Nov 2026: `persistent=1` in a normal tab, `persistent=0` in a private one, every call on the main thread). Everything else is what the owner tested on the debug build of batch 1, and the release build differs from the CI debug build by `FINALPACKAGE=1` only (quiet defaults, no `+debug`). OITCore stays `0.1.0`. Known and shipped as documented: failure and crash of a Safari download show as Cancelled (not seen in a log; the owner reported the server-stopped test as expected); private tabs of Arc Search and Chrome are not checked (IDEAS.md). The hiding of batch 3 is mechanically verified (model, compile) and NOT device-tested: checks 5 and 10 below are its test, and on a failure there the fix is a new package. Any package change after a tested release candidate means the release workflow runs again and the new files are tested.

**1. Push (PC, fish).** The archive `oitui-v037-private.tar.gz` is cumulative (batch 1, the release candidate files and batch 3, 14 files), so it applies over the earlier `oitui-v037-rc.tar.gz` and over a clean tree alike; use this one, not the earlier archive.

```
cd ~/OITUI
git rev-parse HEAD origin/experiments
tar -xzf ~/Downloads/oitui-v037-private.tar.gz -C ~/OITUI .
git status --short
```

If batch 1 was already committed and pushed, `git status --short` must list exactly these 9 files: `COMMANDS.md`, `IDEAS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `README.md`, `OITI/Tweak.xm`, `OITI/control`, `OITI/OITIPrefs/OITIRootListController.m`, `OITI/OITIPrefs/Resources/Downloads.plist`. If batch 1 was never committed (the case on 18 Nov 2026), it must list those 9 plus `DIAGNOSTICS.md`, `OITI/Browser/OITIBrowserDump.xm`, `OITI/DownloadProgress/OITIBrowserSource.xm`, `tools/throttle_server.py` and `tools/safari_source_model.py` (shown as `??`): 14 files. Anything else: stop. Then:

```
git add -A
git commit -m "OITI 0.3.7 release candidate: Safari source"
git push origin experiments
git rev-parse HEAD origin/experiments
```

The last line must print the same hash twice.

**2. The normal CI run must be green, then run the release workflow:**

```
set SHA (git rev-parse HEAD)
set -e RUN
for i in (seq 36)
    set RUN (gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId")
    if test -n "$RUN"
        break
    end
    sleep 5
end
echo $RUN
gh run watch $RUN --exit-status
gh workflow run release-oiti.yml --ref experiments
set -e RELRUN
for i in (seq 36)
    set RELRUN (gh run list --workflow=release-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId" | head -n 1)
    if test -n "$RELRUN"
        break
    end
    sleep 5
end
echo $RELRUN
gh run watch $RELRUN --exit-status
rm -rf ~/Downloads/oiti-rc
gh run download $RELRUN -D ~/Downloads/oiti-rc
find ~/Downloads/oiti-rc -name '*.deb'
shasum -a 256 (find ~/Downloads/oiti-rc -name '*.deb')
```

Both `echo` lines must print one number. The `find` must list exactly `com.wilburt.oitcore_0.1.0...deb` and `com.wilburt.oiti_0.3.7...deb`, with no `debug` in the names.

**3. Install those exact files (PC), then check what is installed.**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-rc; mkdir /var/mobile/oiti-rc'
scp -P 2222 (find ~/Downloads/oiti-rc -name '*.deb') root@127.0.0.1:/var/mobile/oiti-rc/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-rc/*.deb; sbreload'
```

Wait about 20 s, open Settings, Photos, Safari, Chrome and Arc once, then `ssh -p 2222 root@127.0.0.1` and on the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
defaults read com.wilburt.oiti.prefs DiagnosticsLevel
defaults read com.wilburt.oiti.prefs DownloadBrowserEnabled
sh /var/mobile/br.sh level 0
sh /var/mobile/br.sh disable
sh /var/mobile/br.sh disable safari
sh /var/mobile/br.sh disable chrome
```

Expect `Version: 0.3.7` (no `+debug`), `Version: 0.1.0`, `build=OITI-0.3.7`, and for the two `defaults read` lines `0` or `does not exist` (a `1` is fine only if you turned it on yourself). The last four lines put the phone in the state a user has (no research files, level 0). The download tests use the PC server (`python3 ~/OITUI/tools/throttle_server.py --size-mb 400 --rate-mb 1 --name test.bin`; the 100 MB / 2 MB/s variant is for finishing quickly).

**4. The checks on the release package** (yes or no each; tell me what you saw if it is not a plain yes):
1. Settings > Insula shows `0.3.7` at the bottom; every page opens, including Diagnostics; Download Progress shows **Show Browser Downloads**, off, and its footer names Arc Search, Chrome and Safari and mentions Private Browsing.
2. Stock look: with every Island setting at its default the Island and a real notification look stock.
3. Respring-loop guard (sections 7 and 21, step 3): five `sbreload` about 10 s apart trip it, the banner appears, **Clear Safe Mode & Respring** brings OITI back.
4. **Safari with the switch off (the state a user has):** Safari opens and downloads a file normally with Show Browser Downloads off; nothing appears in the Island; nothing crashes.
5. Show Download Progress and Show Browser Downloads on (Settings, or `sh /var/mobile/br.sh source on`), then in each of Arc Search, Chrome and Safari a download shows `<Browser> - <file name>` and the percentage (Chrome: tap "Download" in its bar; Safari: tap Download, in a NORMAL tab: this is the proof that the private-tab check does not hide normal downloads on the release package); the Detailed look has one percentage.
6. In each of the three browsers: cancel shows the short red `Cancelled`, then idle; a finished download shows the check, then idle, and no `Cancelled` appears about 17 s later. Chrome's immediate first cancel shows nothing.
7. Force-quit each of the three browsers during a download: `Cancelled` within about 3 s.
8. Show Browser Downloads off during a download: the bar goes, the browser keeps going; turned on again during the Safari download, `Safari - Download` appears. Apple Mode on during a download: the bar goes.
9. Safari: stop the server (Ctrl+C) during a download: write down what the Island does (Cancelled, or the bar stays; if it stays, how long).
10. Safari, Private Browsing (new in batch 3): a 100 MB download from a private tab shows NOTHING in the Island while Safari itself downloads it normally; a download from a normal tab right afterwards shows `Safari - test.bin` again; and with a normal 400 MB download running, start a private download: the normal one's bar keeps going and does not switch to the private one. Write down anything else you see.
11. Diagnostics on the release package: Copy Report works; the report says `OITI-0.3.7` in the session line and has `== Environment checks ==`; Log Detail Detailed then Run Status Bar Check works; set it back to Normal.
12. A real App Store install or update, if you have one: unchanged (one percentage in the Detailed look).
13. Set the phone back: `sh /var/mobile/br.sh level 0`.

**5. The verdict.** I give you my honest readiness verdict from your answers, and the release happens only if we both agree.

**6. Release (only after we both agree).** I will give the PR, merge, tree check, tag and `gh release create --verify-tag` block with the tested hashes and the release text then (tag first; the text of the GitHub Release is the only release note: `--notes`, never `--notes-file`; the pattern is section 30, step 6).

## 33. Tellus app (0.4.0): build, install and check

The app needs Xcode, so it is built on the Mac (zsh) or by GitHub Actions. There is no `clean` target: use `make package`.

**Build (Mac).**

```
cd ~/theos-projects/OITUI/TellusApp && make package
ls -l packages
```

The newest `.deb` in `packages` is the one to install. CI builds the same three packages on every push to `experiments` (artifact of `build-oiti.yml`).

**Install over USB (Mac).** Terminal A (leave it running):

```
iproxy 2222 22
```

Terminal B:

```
cd ~/theos-projects/OITUI/TellusApp && THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

Tellus depends on Insula 0.4.0 or later: on a phone that still has an older Insula, install OITCore and Insula first (section 34, step 3 does all three at once with `dpkg -i`).

**Look at what is installed (phone, as root over SSH: `ssh -p 2222 root@127.0.0.1`).**

```
dpkg -s com.wilburt.tellus | grep -E 'Status|Version'
dpkg -s com.wilburt.oiti | grep Version
ls -l /var/jb/usr/libexec/
grep -a -o -E 'CFBundleShortVersionString|CFBundleVersion' /var/jb/Applications/Tellus.app/Info.plist | sort | uniq -c
/var/jb/usr/libexec/tellus-helper --probe
ls -l /var/mobile/Library/Caches/TellusUpdates
```

Expect `install ok installed`, the helper `-rwxr-xr-x` owned by root (no `tellus-helper-nosuid`), each Info.plist key once, `--probe` printing `uid=0 euid=0` (you are root), and `TellusUpdates` empty or `No such file or directory` before the first download.

**Checks (yes or no each).**
1. Tellus > About shows the Tellus and Insula versions (no `Unknown`) and a **Check for Updates** row.
2. Check for Updates loads; the menu (top right) holds **Check Again**, **Allow Reinstall and Downgrade** and **Include Pre-releases**, both switches off.
3. With nothing to update there is no Download button. Switch **Allow Reinstall and Downgrade** on: OITCore shows **Download Anyway**; it ends in **Downloaded and verified** with a hash and a path under `/var/mobile/Library/Caches/TellusUpdates`; **Reinstall** asks for confirmation and ends in **OITCore was installed**. Then `dpkg -s com.wilburt.oitcore | grep -E 'Status|Version'` says `install ok installed` and `0.1.0`, and the downloaded file is gone from `TellusUpdates`.
4. Airplane Mode on, **Check Again**: `No internet connection`.
5. Insula's **Reset This Page** (Tellus is not involved; use Settings > Insula): on Notifications, Downloads, Color, Scale, Startup Animation and Diagnostics a red **Reset This Page** is at the bottom and asks first; change a setting, reset, and it is back to the default; the main page has none; the section resets on Color and Scale still work.
6. **Update All** appears only when an update is available (needs the setup in section 34, step 6).
7. Remove Tellus and look for leftovers, then put it back:

```
dpkg -r com.wilburt.tellus
ls /var/mobile/Library/Caches/TellusUpdates /var/jb/var/tmp/tellus-install
```

Both folders must say `No such file or directory`. Reinstall Tellus afterwards (`dpkg -i` the `.deb`).
8. Off the phone (a container or Linux, as root, `dpkg-deb` installed): `sh tools/tellus_helper_test.sh` ends in `19 passed, 0 failed`.

**If Tellus will not open after an install** (a wrong entitlement can do that): from the Mac, `scp -P 2222` the previous `.deb` from `TellusApp/packages` to the phone and `dpkg -i` it over SSH; dpkg accepts the downgrade.

## 34. 0.4.0 release candidate: test the exact release package, then release

Run it only after the docs and the code are committed. Mac, zsh, with `iproxy 2222 22` running in another window.

**1. Push.**

```
cd ~/theos-projects/OITUI
git status --short
git rev-parse HEAD origin/experiments
git push origin experiments
git rev-parse HEAD origin/experiments
```

`git status --short` must print nothing (everything committed). The last line must print the same hash twice.

**2. The normal CI run must be green, then run the release workflow and download its artifact.**

```
SHA=$(git rev-parse HEAD)
RUN=""
for i in $(seq 36); do RUN=$(gh run list --workflow=build-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId" | head -n 1); [ -n "$RUN" ] && break; sleep 5; done
echo $RUN
gh run watch $RUN --exit-status
gh workflow run release-oiti.yml --ref experiments
RELRUN=""
for i in $(seq 36); do RELRUN=$(gh run list --workflow=release-oiti.yml --branch experiments --limit 10 --json databaseId,headSha --jq ".[] | select(.headSha==\"$SHA\") | .databaseId" | head -n 1); [ -n "$RELRUN" ] && break; sleep 5; done
echo $RELRUN
gh run watch $RELRUN --exit-status
rm -rf ~/Downloads/oiti-rc
gh run download $RELRUN -D ~/Downloads/oiti-rc
find ~/Downloads/oiti-rc -type f
```

Both `echo` lines must print one number. The `find` must list exactly four files: `com.wilburt.oitcore_0.1.0...deb`, `com.wilburt.oiti_0.4.0...deb`, `com.wilburt.tellus_0.1.0...deb` (no `debug` in any name) and `SHA256SUMS`. If the release run fails, the guard message says why (a `+debug` dependency, an Insula version below Tellus's requirement, or Tellus's two versions differing). Check the sums:

```
cd "$(dirname "$(find ~/Downloads/oiti-rc -name SHA256SUMS | head -n 1)")" && shasum -a 256 -c SHA256SUMS
```

Three `OK` lines.

**3. Install those exact files (all three in one `dpkg -i`), then check.**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-rc; mkdir /var/mobile/oiti-rc'
scp -P 2222 $(find ~/Downloads/oiti-rc -name '*.deb') root@127.0.0.1:/var/mobile/oiti-rc/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-rc/*.deb; sbreload'
```

Wait about 20 s, open Settings and Tellus once, then `ssh -p 2222 root@127.0.0.1` and on the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
dpkg -s com.wilburt.tellus | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
ls -l /var/jb/usr/libexec/
```

Expect `0.4.0`, `0.1.0`, `0.1.0` (no `+debug`), `build=OITI-0.4.0`, and the helper `-rwxr-xr-x` owned by root.

**4. Publish the candidate as a pre-release (only the tested files) and try the updater against it.** Pushing a `v*` tag also starts a release workflow run; ignore that run's artifact and attach the files you tested.

```
git tag -a v0.4.0-rc.1 -m "0.4.0 release candidate 1" $SHA
git push origin v0.4.0-rc.1
gh release create v0.4.0-rc.1 --verify-tag --prerelease --title "0.4.0 release candidate 1" --notes "Test build for the Tellus updater. Not for general use." $(find ~/Downloads/oiti-rc -type f \( -name '*.deb' -o -name SHA256SUMS \))
```

In Tellus: About > Check for Updates > menu > **Include Pre-releases** on. It must say `0.4.0 release candidate 1 (pre-release)` and show all three components `Up to date`. Then **Allow Reinstall and Downgrade** on and reinstall each from the pre-release: OITCore, Insula (respring afterwards) and Tellus (it may close; open it again). This exercises the real Release-configuration package, `SHA256SUMS` against GitHub's digest, and Tellus updating itself from a release.

**5. The checks on the release package** (yes or no each; tell me what you saw if it is not a plain yes):
1. Settings > Insula (the old pane) shows `0.4.0` at the bottom and every page opens; Tellus opens and every page opens, including Diagnostics; About shows Tellus `0.1.0` and Insula `0.4.0`.
2. Stock look: with every Island setting at its default the Island and a real notification look stock.
3. Respring-loop guard (sections 7 and 21, step 3): five `sbreload` about 10 s apart trip it, the banner appears in Insula's Settings and in Tellus, **Clear Safe Mode & Respring** (in either) brings OITI back.
4. Tellus: a slider applies live; **Respring** asks first and works; **Enable Dynamic Island** off and on again works (respring each time).
5. The normal check (switch off) shows what the latest published release holds; the pre-release switch shows the candidate (step 4).
6. The three reinstalls of step 4 end in a success message and `dpkg -s` is unchanged afterwards; the helper is still `-rwxr-xr-x`; `ls /var/mobile/Library/Caches/TellusUpdates` is empty.
7. **Reset This Page** on every Insula page except the main one (section 33, check 5).
8. Settings > Insula > Diagnostics > Copy Report: the session line says `OITI-0.4.0`.
9. Remove Tellus: the two folders of section 33, check 7, are gone; reinstall it.
10. Optional (not run in earlier releases): remove Insula, which runs the `prerm` MobileGestalt restore, then reinstall all three from the candidate and respring.
11. Set the phone back to a normal state (level 0, no research files) and delete the pre-release when the release is out (`gh release delete v0.4.0-rc.1 --cleanup-tag --yes`).

**6. Update All (0.4.0 shipped without this test; do it with the first release newer than 0.4.0).** Update All needs a release that is newer than what is installed, so the 0.4.0 candidate itself could not show it. Next time: install the current release (all three packages), publish the next candidate as a pre-release with higher versions, switch Include Pre-releases on, and Update All must appear and install OITCore, Insula and Tellus in that order. If you want to see it run, tell me and I will prepare a throwaway change (Insula `0.4.1`, Tellus `0.1.1` and a matching `Depends`) for a second pre-release; the real release does not include it.

**7. The verdict.** I give you my honest readiness verdict from your answers, and the release happens only if we both agree.

**8. Release (only after we both agree).** I will give the PR, merge, tree check, tag and `gh release create --verify-tag` block with the tested hashes and the release text then (tag first; the text of the GitHub Release is the only release note: `--notes`, never `--notes-file`; attach the three `.deb` files and `SHA256SUMS` of the tested run; the pattern is section 32).

## 35. 0.4.1 batch 1: Island position after lock and unlock (build tag `OITI-exp-0.4.1-b`)

Implemented and checked off the phone (`tools/offline_check.sh`); build `-a` was device-tested on the 8 Plus (checks 1, 2, 4, 5 passed, check 3 failed), build `-b` is not. You cannot reproduce the bug on the iPhone 8 Plus, so this check is a regression check, and the reporter's phone is the real test.

**1. Build and install (Arch PC, fish).** OITCore is unchanged, so only OITI is built. The USB tunnel from section 3 must be running (`iproxy 2222 22` in another terminal); the phone asks for the root password twice.

```
cd ~/OITUI/OITI
THEOS_DEVICE_IP=localhost THEOS_DEVICE_PORT=2222 make package install
```

Expected: the build finishes without errors (the known arm64e ABI linker warnings can be ignored), the package installs and the phone resprings.

**2. Boot summary (phone).**

```
grep -e SESSION /tmp/OITIDebug.log
```

Expected: a `SESSION` line with the build tag `OITI-exp-0.4.1-b`.

**3. Regression checks (phone screen).**

1. Settings > Insula > main page, turn on **Use Custom Position** and move the X and Y sliders: the Island moves live, as before.
2. Lock and unlock the phone twice: the Island stays at the custom position (on your phone it did before the change; this must stay so).
3. Turn **Use Custom Position** off: the Island returns to the stock place with no respring (build `-a` failed this check: the gap is older than the hook and build `-b` fixes it). Also try it with **Use Custom Scale** on and then off, and turn the position on again afterwards: it must move back to your custom place.
4. Start a timer (Clock) and lock and unlock: the Island still shows it at the right place.
5. Respring-loop guard: `COMMANDS.md`, section 7, unchanged.

**4. Log check (optional, shows whether the hook ever corrects a frame).**

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 1
killall -9 SpringBoard
```

Then lock and unlock the phone a few times and run:

```
grep ISLANDFRAME /tmp/OITIDebug.log
```

On your phone no line (or only lines at the first layout) is the normal result, since you never see the bug. Set the level back afterwards:

```
defaults write com.wilburt.oiti.prefs DiagnosticsLevel -int 0
killall -9 SpringBoard
```

**5. For the Reddit reporter** (iPhone 14 Plus, iOS 16.6): after you publish a pre-release with the package, ask him to turn Diagnostics Level to 1, lock and unlock, and send `/tmp/OITIDebug.log` (the `ISLANDFRAME` lines are the evidence). I will write his exact message when the package exists.

## 36. 0.4.1 release candidate 1 (pre-release for the Reddit reporter): build, test, publish

Insula `0.4.1~rc.1` (build tags `OITI-0.4.1-rc.1`, `OITIPrefs-0.4.1-rc.1`); OITCore `0.1.0` and Tellus `0.1.0` unchanged. Run it after section 35 passed on your phone (it did, build `-b`). Arch PC, fish only (the blocks use fish syntax, and `$(...)` needs fish 3.4 or newer). `gh` must be logged in there: check with `gh auth status`; if it is not, tell me and I will give the Mac (zsh) version instead. `iproxy 2222 22` must run in another terminal for step 3.

**Lesson from this release candidate (23 Nov 2026):** GitHub rewrote `~` to `.` in the Insula asset name, which made Tellus refuse the download until `SHA256SUMS` was re-uploaded with the dotted name (`WORKFLOW.md`, "No `~` in a version that Tellus has to download"). For the next pre-release give the version no `~`.

**1. Apply the archive and commit.**

```
tar -xzf ~/Downloads/oitui-v041-rc1.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: the files of the archive (the position fix of `-a` and `-b` plus this batch) and nothing else. Then:

```
git add -A
git commit -m "0.4.1 rc.1: Island position after lock/unlock and when switched off, ISLANDFRAME in Copy Report"
git push origin experiments
git rev-parse HEAD origin/experiments
```

The last command must print the same hash twice.

**2. CI, then the release workflow, then the artifact.** Wait about 10 s after the push so the run exists.

```
gh run watch $(gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```

Expected: ends green. Then:

```
gh workflow run release-oiti.yml --ref experiments
```

Wait about 10 s, then:

```
gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId,headSha,status
git rev-parse HEAD
```

The `headSha` must equal the hash printed second. Then:

```
gh run watch $(gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
rm -rf ~/Downloads/oiti-rc2
gh run download $(gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') -D ~/Downloads/oiti-rc2
find ~/Downloads/oiti-rc2 -type f
```

Expected: the `find` lists exactly four files: `com.wilburt.oitcore_0.1.0...deb`, `com.wilburt.oiti_0.4.1~rc.1...deb` (or `0.4.1-rc.1`, depending on how the file name is written), `com.wilburt.tellus_0.1.0...deb` (no `debug` in any name) and `SHA256SUMS`. Then the sums:

```
cd (dirname (find ~/Downloads/oiti-rc2 -name SHA256SUMS | head -n 1)); and sha256sum -c SHA256SUMS; cd ~/OITUI
```

Expected: three `OK` lines.

**3. Install those exact files on your phone.**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-rc2; mkdir /var/mobile/oiti-rc2'
scp -P 2222 (find ~/Downloads/oiti-rc2 -name '*.deb') root@127.0.0.1:/var/mobile/oiti-rc2/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-rc2/*.deb; sbreload'
```

(dpkg may print a downgrade note for OITCore or Tellus if your phone had a `+debug` build: that is fine.) Wait about 20 s, then on the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.tellus | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
```

Expected: `Version: 0.4.1~rc.1`, `Version: 0.1.0` (no `+debug`) and `build=OITI-0.4.1-rc.1`. Repeat the checks of section 35 step 3 (position on, lock and unlock, position off and on) and section 34 step 5 checks 1 to 4 on this release package. Open Tellus > About: Insula must say `0.4.1~rc.1` (if it shows something else, tell me what).

**4. Publish the tested files as a pre-release.** Pushing a `v*` tag also starts a release workflow run; ignore that run's artifact and attach the files you tested.

```
git tag -a v0.4.1-rc.1 -m "0.4.1 release candidate 1" (git rev-parse HEAD)
git push origin v0.4.1-rc.1
gh release create v0.4.1-rc.1 --verify-tag --prerelease --title "0.4.1 release candidate 1" --notes "Test build for a bug where the Island goes back behind the notch after a lock and unlock. Not for general use. Install it from Tellus (About > Check for Updates > menu > Include Pre-releases), or install the Insula .deb by hand." (find ~/Downloads/oiti-rc2 -type f \( -name '*.deb' -o -name SHA256SUMS \))
```

Then check it through Tellus on your own phone: About > Check for Updates > menu > **Include Pre-releases** on. If your phone already has `0.4.1~rc.1` it says `Up to date`; with **Allow Reinstall and Downgrade** on you can reinstall Insula from it.

**5. Message for the Reddit reporter** (reply to his comment):

> Thanks for the report! I think I found a likely cause and made a test build (I can't reproduce it on my own phone, so you are the test). Please try it: in Tellus go to About > Check for Updates, open the menu (top right) and switch on "Include Pre-releases", then tap Update (or Update All) and respring. If you don't have Tellus, download the Insula .deb from the 0.4.1 release candidate 1 page on GitHub and install it with Sileo or Filza.
> To tell me whether it worked: lock and unlock your phone a few times. If the Island still goes back behind the notch, open Tellus > Diagnostics, set Log Detail to Detailed, respring, lock and unlock again until it happens, then tap "Copy Report to Clipboard" and send me the text (a paste or a DM is fine). If it works now, just tell me, no log needed.

**6. After his answer.** If it works: tell me and we release `0.4.1` (a normal release: section 32's pattern, with the rc deleted by `gh release delete v0.4.1-rc.1 --cleanup-tag --yes`). If it does not: the report's `ISLANDFRAME` lines (or their absence) tell us whether the window frame is reset through `setFrame:` at all.

## 37. 0.4.1 batch 2: Insula Status page (Tellus > Diagnostics > Insula Status; build tag `OITI-exp-0.4.1-c`)

Implemented; the OITI side passes `tools/offline_check.sh`, the Swift side has not been compiled anywhere yet (CI is the first compile) and nothing is device-tested. Insula and Tellus both change, so push to `experiments` first and let CI build the packages (section 36 step 2 shows how to watch the run), or build Tellus on the Mac (`cd TellusApp && make package`). Install both, respring, then:

**1. Self-check file (phone, after a respring and about 10 s).**

```
cat /var/mobile/Library/Preferences/OITISelfCheck.plist
```

Expected: a plist with `result` = `ok`, an empty `issues` array and `build` = `OITI-exp-0.4.1-c`.

**2. The page (phone screen).** Open Tellus > Diagnostics > Insula Status. Checks (yes or no each):
1. **Healthy state:** the summary says "Nothing is switched off", and Now shows Insula switch On, Apple Mode Off, Safe mode Off, Hooks installed Yes, Island elements On and the running build.
2. **Respring-loop guard:** it says On and `0 of 5 in 120 s` (or a small count if you just resprang).
3. **Startup Check:** Result OK with a time, no issue lines.
4. **Insula switch:** in Tellus > Island turn **Enable Dynamic Island** off (it asks for a respring as before). Open Tellus > Diagnostics > Insula Status: the summary lists "The Insula switch is off." and Now shows Insula switch Off. Turn **Enable Dynamic Island** on again and respring.
5. **Apple Mode:** turn it on: the summary lists Apple Mode. Turn it off again.
6. **Safe mode.** On the phone (SSH, zsh) fake four recent launches, so the next respring is the fifth and trips the guard:

```
NOW=$(date +%s)
cat > /var/mobile/Library/Preferences/OITIBootLog.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>launches</key><array>
<real>$((NOW-30))</real><real>$((NOW-20))</real><real>$((NOW-15))</real><real>$((NOW-10))</real>
</array></dict></plist>
EOF
chown mobile:mobile /var/mobile/Library/Preferences/OITIBootLog.plist
sbreload
```

   After about 10 seconds open Tellus > Diagnostics > Insula Status: the summary says safe mode is on, Hooks installed says No, the reason ("5 SpringBoard launches within 120 s") is under Now, and the guard section shows the launches counted. Then tap **Clear Safe Mode & Respring** in the banner at the top of the page: the Island comes back after the respring and the page says "Nothing is switched off" again.
7. **Old file test:** `rm /var/mobile/Library/Preferences/OITISelfCheck.plist`, then open the page: Startup Check says "Not run yet" (no crash, no empty page).

**3. Insula switched off in a tweak manager (optional).** If your tweak manager can disable Insula for SpringBoard, do it and respring: the page shows "No answer from SpringBoard" with the explanation under it, and enabling Insula again brings the page back after a respring.

**4. Tellus 0.1.0 with the new Insula (optional but worth one look).** The released Tellus 0.1.0 must still show its Recovery banners correctly with the new Insula (it ignores the new keys).

> **Superseded by section 40.** The window-recognizer approach of builds `-d` and `-e` does not work for an idle Island (see `LEARNINGS.md`).

## 38. 0.4.1 batch 3: double-tap research probe (build `OITI-exp-0.4.1-d`, IDEAS #13)

Log only: the build opens no app and changes no touch. It answers two questions: does the idle Island window receive a touch near the top centre at all, and does a double-tap recognizer on it coexist with Apple's own handling. Not device-tested.

**1. Install the CI build** (after you push to `experiments` and the run is green; Arch PC, fish; `iproxy 2222 22` running):

```
cd ~/OITUI
gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json headSha,conclusion,status
git rev-parse HEAD
```

The `headSha` must equal the second line and `conclusion` must be `success`. Then:

```
rm -rf ~/Downloads/oiti-ci
gh run download (gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') -D ~/Downloads/oiti-ci
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-ci; mkdir /var/mobile/oiti-ci'
scp -P 2222 (find ~/Downloads/oiti-ci -name '*.deb') root@127.0.0.1:/var/mobile/oiti-ci/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-ci/*.deb; sbreload'
```

**2. Turn the probe on.** Tellus > Diagnostics > **Log Detail: Detailed**, then respring.

**3. Do these, in this order, without touching anything else in between** (the Island idle: no timer, download or notification):
1. Double tap three times on the spot where the Island is (top centre), about a second apart.
2. Single tap three times on the same spot.
3. Double tap once near the top left corner, and once in the middle of the screen.
4. Start a timer in Clock so the Island shows it, double tap the Island twice, then cancel the timer.

**4. Read the result.**

```
ssh -p 2222 root@127.0.0.1 'grep ISLANDTOUCH /tmp/OITIDebug.log | tail -n 70'
```

Send me the output and what you saw. How to read it: `hit=nil (passes through)` on the idle Island means the window does not take touches there; a view class means it does; `DOUBLE TAP recognized` lines mean the recognizer works in that state.

**5. Regression (must all pass).** With the probe attached: tapping the status bar still scrolls an app to the top; a notification Island still opens its app when tapped; nothing near the top of the screen feels delayed on a single tap. Turn Log Detail back to Normal afterwards (the probe is inactive there).

## 39. 0.4.1 batch 3: Double Tap Opens Tellus (build `OITI-exp-0.4.1-e`, Tellus > Insula > Extras)

Implemented; the OITI side passes `tools/offline_check.sh`, the Swift side and the project file edit have not been compiled yet (CI is the first compile), nothing is device-tested. **1. Install:** use the install block of section 38, step 1 (push, wait for a green run, download and install the CI packages; this time both Insula and Tellus change). Respring.

**2. Turn it on.** Tellus > Insula > **Extras** > **Double Tap Opens Tellus** on. Tellus > Diagnostics > **Log Detail: Detailed** (so the decisions are logged).

**3. Checks (yes or no each, and what you saw):**
1. On the Home Screen with the Island idle, double tap the Island: Tellus opens.
2. Inside another app (Safari, for example), double tap the Island: Tellus opens.
3. A single tap, and two taps with a pause between them, do not open Tellus.
4. Two quick double taps in a row: Tellus opens once (a second goes by before it can open again).
5. Lock the phone, wake it, double tap the Island on the Lock Screen: nothing happens.
6. Start a timer in Clock (Apple's own Island shows it) and double tap the Island. Tell me what happened: I expect nothing, but this is the check I am least sure of.
7. With an Insula notification or download element showing, double tap it: Tellus does not open and the notification still behaves as before.
8. Apple Mode on: nothing happens. Apple Mode off again.
9. Switch **Double Tap Opens Tellus** off: nothing happens, immediately, without a respring.
10. Regression (must still pass): the status bar tap scrolls an app to the top; a notification Island opens its app when tapped; single taps near the top do not feel delayed.

**4. Read the log.**

```
ssh -p 2222 root@127.0.0.1 'grep ISLANDTOUCH /tmp/OITIDebug.log | tail -n 80'
```

Send me the output and your results. `double tap accepted` and `double tap rejected: <reason>` lines show every decision; an unexpected reason (for example `the touch did not land in the idle Island view` when the Island was idle) tells me which check to change. Afterwards set Log Detail back to Normal.

### 39b. Build `-f`: why `-e` logged no touches (log only)

Install as in section 38 step 1 (`-f` changes Insula only), Tellus > Diagnostics > **Log Detail: Detailed**, respring. On the phone, in this order, with the phone unlocked on the Home Screen (no app open) and about two seconds between steps: double tap the Island; single tap it; double tap the middle of the screen. Then open any app (Safari) and double tap the Island once more. Then:

```
sed -n '/START build=OITI-exp-0.4.1-f/,$p' /tmp/OITIDebug.log | grep ISLANDTOUCH | tail -n 60
```

Send me the whole output and say which of the four steps you did and in what order. Lines named `SpringBoard received a touch ... window=<class>` show who got the touch; `hitTest` and `recognizer offered` lines follow if the Island window got it.

## 40. 0.4.1 batch 3: Double Tap Opens Tellus, status bar approach (build `OITI-exp-0.4.1-g`)

Replaces sections 38 to 39b. Implemented, `tools/offline_check.sh` passes, nothing device-tested. Install as in section 38 step 1 (Insula changes only; push to `experiments`, wait for a green run, install the CI packages), respring. Tellus > Insula > **Extras** > **Double Tap Opens Tellus** on, Tellus > Diagnostics > **Log Detail: Detailed**.

**Checks (yes or no each, and what you saw).** The Island must be really idle for 1 to 4: no timer, music, call or Insula element.
1. On the Home Screen, double tap the Island: Tellus opens.
2. Inside another app (Safari), double tap the Island: Tellus opens.
3. A single tap does not open Tellus; neither do two taps with a pause of a second or more.
4. Two quick double taps in a row: Tellus opens once.
5. Lock the phone, wake it, double tap the Island: nothing happens.
6. Start a timer in Clock and double tap the Island: I expect nothing from Insula (the Island takes the touch); tell me what happened.
7. Apple Mode on: nothing happens. Apple Mode off again.
8. Switch **Double Tap Opens Tellus** off: nothing happens, with no respring.
9. Regression: the status bar tap still scrolls an app to the top; a notification Island still opens its app when tapped; nothing near the top feels delayed.

**Read the log** (right after the checks):

```
sed -n '/START build=OITI-exp-0.4.1-g/,$p' /tmp/OITIDebug.log | grep ISLANDTOUCH | tail -n 60
```

Send me the output with your results. `double tap accepted` / `double tap rejected: <reason>` lines show every decision. If the Island is not where the code looks for it, the `touch began at ...` lines show where your taps land (the code watches y under 60 pt and within 90 pt of the middle of the screen). Afterwards set Log Detail back to Normal.

## 41. 0.4.1 release candidate 2: build, put the phone back on 0.4.0, test Update All, then the checks

Versions: Insula `0.4.1`, Tellus `0.1.1` (needs Insula 0.4.1), OITCore stays `0.1.0` (nothing changed in it; `WORKFLOW.md`). The candidate carries the final version numbers, so the files you test are the files that would be released. Arch PC, fish only (fish 3.4 or newer); `gh` logged in (`gh auth status`); `iproxy 2222 22` running in another terminal for steps 3 and 4. This is the first time Update All runs for real.

**0. Remove the stale `v0.4.1-rc.1` pre-release** (its Insula asset is named `0.4.1.rc.1`, which sorts above `0.4.1`, so Tellus could offer it as newer than the release):

```
gh release delete v0.4.1-rc.1 --cleanup-tag --yes
git tag -d v0.4.1-rc.1
git ls-remote --tags origin
```

Expected: the last command lists no `v0.4.1-rc.1` (only `v0.4.0` and older tags). If `git tag -d` says the tag does not exist, that is fine.

**1. Apply the archive, commit, push.**

```
tar -xzf ~/Downloads/oitui-v041-rc2.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: thirteen modified files and nothing else: `COMMANDS.md`, `DIAGNOSTICS.md`, `IDEAS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `README.md`, `WORKFLOW.md`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/OITIPrefs/OITIRootListController.m`, `OITI/Tweak.xm`, `OITI/control`, `TellusApp/TellusApp.xcodeproj/project.pbxproj` and `TellusApp/layout/DEBIAN/control`. (If build `-g` is still uncommitted on your PC it is included in these files; that is fine.) Then:

```
git add -A
git commit -m "0.4.1 rc.2: Insula 0.4.1, Tellus 0.1.1, double tap from the status bar touch, docs"
git push origin experiments
git rev-parse HEAD origin/experiments
```

The last line must print the same hash twice.

**2. CI, the release workflow, the artifact.** Wait about 10 s after the push.

```
gh run watch (gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
gh workflow run release-oiti.yml --ref experiments
```

Expected: the first command ends green; the second prints that the workflow run was created. Wait about 10 s, then:

```
gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId,headSha,status
git rev-parse HEAD
```

The `headSha` must equal the second line. Then:

```
gh run watch (gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
rm -rf ~/Downloads/oiti-041
gh run download (gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') -D ~/Downloads/oiti-041
find ~/Downloads/oiti-041 -type f
cd (dirname (find ~/Downloads/oiti-041 -name SHA256SUMS | head -n 1)); and sha256sum -c SHA256SUMS; cd ~/OITUI
```

Expected: the watch ends green (if the release run fails, its guard message says why: a `+debug` dependency, an Insula version below Tellus's requirement, or Tellus's two versions differing). The `find` lists exactly four files: `com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb`, `com.wilburt.oiti_0.4.1_iphoneos-arm64.deb`, `com.wilburt.tellus_0.1.1_iphoneos-arm64.deb` and `SHA256SUMS`; the sums print three `OK` lines.

**3. Put the phone on the released 0.4.0 state** (OITCore `0.1.0`, Insula `0.4.0`, Tellus `0.1.0`), so that 0.4.1 is a real update. This temporarily removes the 0.4.1 features from the phone.

```
rm -rf ~/Downloads/oiti-040
gh release download v0.4.0 -D ~/Downloads/oiti-040
cd ~/Downloads/oiti-040; and sha256sum -c SHA256SUMS; cd ~/OITUI
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-040; mkdir /var/mobile/oiti-040'
scp -P 2222 (find ~/Downloads/oiti-040 -name '*.deb') root@127.0.0.1:/var/mobile/oiti-040/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-040/*.deb; sbreload'
```

Expected: three `OK` lines, then dpkg unpacks and sets up all three (downgrade notes are fine), and the phone resprings. After about 20 s, on the phone (`ssh -p 2222 root@127.0.0.1`):

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
dpkg -s com.wilburt.tellus | grep Version
```

Expected: `Version: 0.4.0`, `Version: 0.1.0`, `Version: 0.1.0` (no `+debug`). Open Tellus once: About shows Tellus `0.1.0` and Insula `0.4.0`.

**4. Publish the candidate as a pre-release (the tested files only) and run Update All from it.** Pushing a `v*` tag also starts a release workflow run; ignore that run's artifact.

```
cd ~/OITUI
git tag -a v0.4.1-rc.2 -m "0.4.1 release candidate 2" (git rev-parse HEAD)
git push origin v0.4.1-rc.2
gh release create v0.4.1-rc.2 --verify-tag --prerelease --title "0.4.1 release candidate 2" --notes "Test build for 0.4.1. Not for general use. Install it from Tellus (About > Check for Updates > menu > Include Pre-releases)." (find ~/Downloads/oiti-041 -type f \( -name '*.deb' -o -name SHA256SUMS \))
gh release view v0.4.1-rc.2 --json isPrerelease,tagName,assets --jq '{isPrerelease, tagName, assets: [.assets[].name]}'
```

Expected: `isPrerelease` true and four assets with the exact names from step 2 (no `~` in any name, so GitHub renames nothing). On the phone, in Tellus: About > Check for Updates > menu > **Include Pre-releases** on. Expected: `0.4.1 release candidate 2 (pre-release)`; OITCore `Up to date`; Insula `0.4.0` to `0.4.1`; Tellus `0.1.0` to `0.1.1`; **Update All** is visible. Tap **Update All**. Expected: Insula installs first, then Tellus (last; the app may close and need opening again), with success messages. Tell me what each screen said, the order, how long it took and anything odd; if it stops with an error, copy the text exactly. Then on the phone:

```
dpkg -s com.wilburt.oiti | grep Version
dpkg -s com.wilburt.oitcore | grep Version
dpkg -s com.wilburt.tellus | grep Version
grep "START build" /tmp/OITIDebug.log | tail -n 1
ls -l /var/jb/usr/libexec/
ls /var/mobile/Library/Caches/TellusUpdates
```

Expected: `0.4.1`, `0.1.0`, `0.1.1` (no `+debug`); after a respring `build=OITI-0.4.1`; the helper `-rwxr-xr-x` owned by root; the last command prints nothing. Respring if Tellus asks, then open Tellus > About > Check for Updates: every component `Up to date`. If Update All fails half way, reinstall the candidate by hand (the pattern of step 3 with `~/Downloads/oiti-041`) and tell me what it said.

**5. The checks on the release files** (yes or no each; tell me what you saw when it is not a plain yes):
1. Settings > Insula (the old pane) shows `0.4.1` at the bottom and every page opens; Tellus opens and every page opens; About shows Tellus `0.1.1` and Insula `0.4.1`.
2. Stock look: with every Island setting at its default the Island and a real notification look stock.
3. Position (section 35, step 3): Use Custom Position on and moved live; lock and unlock twice, the Island stays; off returns it to the stock place without a respring; on again returns it to your place; the same with Use Custom Scale on and then off.
4. Insula Status (section 37, step 2, checks 1 to 7): healthy summary, guard line, Startup Check OK, Insula switch off and on, Apple Mode, the safe-mode trip with its pasteable commands and **Clear Safe Mode & Respring**, and the missing-file check.
5. Double Tap Opens Tellus (section 40, checks 1 to 9) on these files; with Log Detail on Detailed the lines are `double tap accepted` and `double tap rejected: <reason>`, and a second `rejected` line per touch (the system gesture copy) no longer appears.
6. Tellus: a slider applies live; **Respring** asks first and works; **Enable Dynamic Island** off and on again works (respring each time).
7. Settings > Insula > Diagnostics > Copy Report: the session line says `OITI-0.4.1`.
8. Set the phone back to a normal state: Log Detail Normal, **Include Pre-releases** off, no research files.

**6. The verdict.** I give you my honest readiness verdict from your answers; the release only happens if we both agree. Things the verdict will say plainly: the position fix is unconfirmed on the reporter's phone; the double-tap zone is fixed to the Island at the default position and scale; the packages are not signed; only the iPhone 8 Plus on iOS 16.7.16 and Dopamine has been tried.

**7. Release text** (for step 8 of the release, after the verdict; the text of the GitHub Release is the only release note, `--notes`, never `--notes-file`):

```
## Insula 0.4.1 and Tellus 0.1.1

**New**
- Tellus > Diagnostics > Insula Status: one page that says why Insula might be off (safe mode, the Insula switch, Apple Mode, Island elements switched off, the respring-loop guard count and the last startup check). It also works while Insula is in safe mode.
- Tellus > Insula > Extras: a new page for playful extras, all off by default. First one: Double Tap Opens Tellus. Double tap the idle Island (the area at the top centre of the screen) to open Tellus. It does nothing while the Island shows something, while the phone is locked, in Apple Mode or in safe mode. Its zone is fixed to where the Island sits at the default position and scale, so it may miss other positions.

**Fixed**
- The Island going back behind the notch after a lock and unlock until a respring (reported on an iPhone 14 Plus, iOS 16.6). The fix is in, but the reporter could not confirm it; it was only checked on an iPhone 8 Plus that never had the bug.
- Turning Use Custom Position off now puts the Island back at its normal place right away (it used to stay until a respring).

**Updates**
- Tellus 0.1.1 needs Insula 0.4.1. Update All installs Insula, then Tellus.
- OITCore stays at 0.1.0 (nothing changed in it).

**Known limits**
- Packages are not signed (signing is planned). Tested only on an iPhone 8 Plus, iOS 16.7.16, Dopamine (rootless).
```

## 42. After the 0.4.1 release (24 Nov 2026): what was run, and the cleanup

The release itself followed section 30, step 6, with these hashes: tested commit `ff96567a4139b8b0749dcae03c6aa4ddd3fed158` (tree `acf306ff6dbd9364ff814b5b61e74bf10196ba24`), PR #17, squash commit `a52bd1b04ef5b23487c2d8df1abd24c6b3929b63`; the merged tree equalled the tested tree; tag `v0.4.1` on `a52bd1b`; the tested files from the release workflow run were attached. If `git fetch` fails with `couldn't find remote ref refs/heads/experiments` after a merge, run `git remote set-branches origin '*'` first (`LEARNINGS.md`); do not tag from a tree check whose fetch failed.

**Cleanup after the release (Arch PC, fish):**

```
cd ~/OITUI
gh release list --limit 5
gh release delete v0.4.1-rc.2 --cleanup-tag --yes
git tag -d v0.4.1-rc.2
git fetch --prune origin
git switch main
git pull --ff-only
git branch -D experiments
git switch -c experiments
git push -u origin experiments
git rev-parse main experiments origin/experiments
git ls-remote --tags origin
```

Expected: the release list shows `v0.4.1` as the latest (not a pre-release) and `v0.4.1-rc.2`; `git branch -D` prints `Deleted branch experiments (was ff96567)` (or says there is no such branch); the three hashes in the `rev-parse` line are the same; the tag list has `v0.4.1` and older tags, no `rc` tag. Then on the phone, in Tellus: About > Check for Updates with **Include Pre-releases** off: Insula, Tellus and OITCore all `Up to date`.

## 43. Signing a release (design agreed 25 Nov 2026; first used by the Tellus 0.1.2 release candidate, section 44)

The private keys live in `~/oitui-signing` on the owner's PC, outside the repository, encrypted with a passphrase: `oitui-release-primary.key` (day-to-day) and `oitui-release-backup.key` (kept offline). Their public halves are the two constants `TELLUS_TRUSTED_KEY_1` and `TELLUS_TRUSTED_KEY_2` in `TellusApp/Helper/tellus-helper.c`. Never copy a `.key` file into the repository, and never put either key into CI.

**Signing step of a release (Arch PC, fish), after the exact release files have been tested.** The files must be in one folder, with the `.deb` file names exactly as they will be attached to the GitHub Release (no `~` in a version: GitHub rewrites it, and a signed manifest cannot be edited afterwards):

```
cd ~/Downloads/oiti-release
sha256sum *.deb > SHA256SUMS
cat SHA256SUMS
openssl pkeyutl -sign -rawin -inkey ~/oitui-signing/oitui-release-primary.key -in SHA256SUMS -out SHA256SUMS.sig
openssl pkeyutl -verify -rawin -pubin -inkey ~/oitui-signing/oitui-release-primary.pub.pem -in SHA256SUMS -sigfile SHA256SUMS.sig
ls -l SHA256SUMS SHA256SUMS.sig
```

Expected: `cat` lists exactly the three `.deb` files with 64-character hashes; the signing step asks for the key passphrase; the verify line prints `Signature Verified Successfully`; `SHA256SUMS.sig` is exactly 64 bytes. Attach `SHA256SUMS` and `SHA256SUMS.sig` next to the `.deb` files. If a file changes after signing, sign again.

**Off-phone helper tests (a container or Linux, as root; needs `dpkg`, `dpkg-deb` and OpenSSL 3):** `sh tools/tellus_helper_test.sh` must end in `48 passed, 0 failed` (the number grows when checks are added; any `FAIL` line blocks a release). The real helper on the phone is checked with `tools/tellus_helper_device_test.sh` (section 44, step 7).

**Checking the vendored Ed25519 code:** the SHA-256 of each Monocypher file is in `Third Party Licenses/MONOCYPHER-LICENSE.txt`; `sha256sum TellusApp/Helper/monocypher*` must print those values.

## 44. Tellus 0.1.2 release candidate 1: the first signed release candidate

Versions: Tellus `0.1.2` (needs Insula 0.4.1), Insula stays `0.4.1`, OITCore stays `0.1.0`. The candidate carries the final version numbers, so the files you test are the files that would be released. The Insula and OITCore files are the byte-identical ones from the released `v0.4.1` (`WORKFLOW.md`, "Signed releases"); only the Tellus package is new. Arch PC, fish; `gh` logged in; `iproxy 2222 22` running in another terminal for steps 5 to 7; OpenSSL 3 and the keys in `~/oitui-signing`. The pre-release tag `v0.4.2-rc.1` is a working name for the candidate; the tag of the final release is decided at release time.

What this proves, and what it does not: step 5 is the one-time move from the old Tellus 0.1.1 (old helper, no signature check) to the new one; steps 6 and 7 are the first runs of the arm64 helper with your real public keys. The refusal of a package older than the installed one (exit 24) is tested off the phone only (`tools/tellus_helper_test.sh`); on the phone only the version-check plumbing is exercised by the valid install.

**0. Check the starting state.**

```
cd ~/OITUI
gh auth status
openssl version
ls -l ~/oitui-signing/oitui-release-primary.key ~/oitui-signing/oitui-release-primary.pub.pem
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -s com.wilburt.tellus com.wilburt.oiti com.wilburt.oitcore | grep -E "^(Package|Version)"'
```

Expected: `OpenSSL 3.x`; both key files exist; the phone shows Tellus `0.1.1`, Insula `0.4.1`, OITCore `0.1.0` (no `+debug`). If it shows something else, put the phone back on the released 0.4.1 first: `gh release download v0.4.1 -D ~/Downloads/oiti-v041`, check `sha256sum -c SHA256SUMS` in that folder, `scp -P 2222` the three `.deb` files to `/var/mobile/oiti-041/` on the phone and run `dpkg -i /var/mobile/oiti-041/*.deb; sbreload` over ssh as in section 41, step 3.

**1. Apply the archive, commit, push.**

```
tar -xzf ~/Downloads/oitui-tellus-0_1_2-rc1.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: these files modified and nothing else: `COMMANDS.md`, `OVERVIEW.md`, `WORKFLOW.md`, `TellusApp/TellusApp.xcodeproj/project.pbxproj`, `TellusApp/layout/DEBIAN/control`, `tools/tellus_helper_test.sh`, plus the new `tools/tellus_helper_device_test.sh`.

```
git add -A
git commit -m "Tellus 0.1.2: signed-release verification; helper device test script; release docs"
git push origin experiments
git rev-parse HEAD origin/experiments
```

The last command must print the same hash twice.

**2. CI, the release workflow, the artifact.** Wait about 10 s after the push.

```
gh run watch (gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
gh workflow run release-oiti.yml --ref experiments
```

Wait about 10 s, then:

```
gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId,headSha,status
git rev-parse HEAD
```

The `headSha` must equal the second line. Then:

```
gh run watch (gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
rm -rf ~/Downloads/oiti-tellus-012-ci
gh run download (gh run list --workflow=release-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') -D ~/Downloads/oiti-tellus-012-ci
find ~/Downloads/oiti-tellus-012-ci -type f
```

Expected: both runs end green; the `find` lists four files: the OITCore, OITI and Tellus `.deb` files and `SHA256SUMS`, with the Tellus file named `com.wilburt.tellus_0.1.2_iphoneos-arm64.deb` (no `+debug`). If the release run fails, its guard message says why (a `+debug` dependency, an Insula version below Tellus's requirement, or Tellus's two versions differing).

**3. Put the candidate together and sign it.** Only the Tellus package comes from this build.

```
rm -rf ~/Downloads/oiti-v041 ~/Downloads/oiti-tellus-012-rc
gh release download v0.4.1 -D ~/Downloads/oiti-v041
cd ~/Downloads/oiti-v041; and sha256sum -c SHA256SUMS; cd ~/OITUI
mkdir ~/Downloads/oiti-tellus-012-rc
cp ~/Downloads/oiti-v041/com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb ~/Downloads/oiti-v041/com.wilburt.oiti_0.4.1_iphoneos-arm64.deb ~/Downloads/oiti-tellus-012-rc/
cp (find ~/Downloads/oiti-tellus-012-ci -name 'com.wilburt.tellus_0.1.2_iphoneos-arm64.deb') ~/Downloads/oiti-tellus-012-rc/
cd ~/Downloads/oiti-tellus-012-rc
sha256sum *.deb > SHA256SUMS
cat SHA256SUMS
grep -c -F -x -f ~/Downloads/oiti-v041/SHA256SUMS SHA256SUMS
```

Expected: the check of the old release prints three `OK` lines; `cat` lists exactly three lines (oitcore `0.1.0`, oiti `0.4.1`, tellus `0.1.2`); the `grep -c` prints `2` (the two unchanged packages have exactly the hashes of the released ones). If it prints `0`, the old list uses another line format: compare those two hashes by eye. Then sign, and check the key that signed is the key built into the helper:

```
openssl pkeyutl -sign -rawin -inkey ~/oitui-signing/oitui-release-primary.key -in SHA256SUMS -out SHA256SUMS.sig
openssl pkeyutl -verify -rawin -pubin -inkey ~/oitui-signing/oitui-release-primary.pub.pem -in SHA256SUMS -sigfile SHA256SUMS.sig
ls -l SHA256SUMS SHA256SUMS.sig
set pub (openssl pkey -pubin -in ~/oitui-signing/oitui-release-primary.pub.pem -outform DER | tail -c 32 | od -An -tx1 | tr -d ' \n')
grep -c $pub ~/OITUI/TellusApp/Helper/tellus-helper.c
cd ~/OITUI
```

Expected: the signing step asks for the key passphrase; `Signature Verified Successfully`; `SHA256SUMS.sig` is exactly 64 bytes; the `grep -c` prints `1`. If it prints `0`, stop: the key you signed with is not the one the helper trusts.

**4. Publish the candidate as a pre-release (the signed files only).** Pushing a `v*` tag also starts a release workflow run; ignore that run's artifact.

```
cd ~/OITUI
git tag -a v0.4.2-rc.1 -m "Tellus 0.1.2 release candidate 1" (git rev-parse HEAD)
git push origin v0.4.2-rc.1
gh release create v0.4.2-rc.1 --verify-tag --prerelease --title "Tellus 0.1.2 release candidate 1" --notes "Test build for Tellus 0.1.2 (signed releases). Not for general use. Install it from Tellus (About > Check for Updates > menu > Include Pre-releases)." (find ~/Downloads/oiti-tellus-012-rc -type f)
gh release view v0.4.2-rc.1 --json isPrerelease,tagName,assets --jq '{isPrerelease, tagName, assets: [.assets[].name]}'
```

Expected: `isPrerelease` is `true` and there are exactly five assets: the three `.deb` files, `SHA256SUMS` and `SHA256SUMS.sig`, with no `~` in any name.

**5. Update All from the old Tellus (the one-time bootstrap).** On the phone, in Tellus 0.1.1: About > Check for Updates > menu (top right) > **Include Pre-releases** on. It must say `Tellus 0.1.2 release candidate 1 (pre-release)`; Tellus shows an update `0.1.1` to `0.1.2`, OITCore and Insula `Up to date`. Tap **Update All**. Expected: `Tellus was updated. Close and reopen Tellus to use the new version.` (Tellus may close). Reopen it: About shows Tellus `0.1.2`. Then:

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -s com.wilburt.tellus | grep Version; /var/jb/usr/libexec/tellus-helper --probe | tail -1'
```

Expected: `Version: 0.1.2` and `trusted signing keys: 2`.

**6. A signed install through the new Tellus.** In Tellus 0.1.2: About > Check for Updates > menu > **Include Pre-releases** on and **Allow Reinstall** on. All three rows say `Up to date`.
- OITCore row: **Download to Reinstall**. Expected `Downloaded and verified`; then **Reinstall**, confirm. Expected `OITCore was installed.`, and **Details** contains `STEP: signature verified`, `STEP: checksum verified`, `STEP: version checked` and `RESULT: installed com.wilburt.oitcore`.
- Tellus row: **Download to Reinstall**, then **Reinstall**, confirm. Tellus replaces itself and closes; reopen it. Expected: About still shows Tellus `0.1.2`.

**7. The real helper, tampered files (on the phone, over ssh).**

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/tellus-rc-test; mkdir /var/mobile/tellus-rc-test'
scp -P 2222 ~/OITUI/tools/tellus_helper_device_test.sh ~/Downloads/oiti-tellus-012-rc/com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb ~/Downloads/oiti-tellus-012-rc/SHA256SUMS ~/Downloads/oiti-tellus-012-rc/SHA256SUMS.sig root@127.0.0.1:/var/mobile/tellus-rc-test/
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/tellus-rc-test/tellus_helper_device_test.sh /var/mobile/tellus-rc-test'
```

Expected: nine `ok` lines (two trusted keys reported; the signed release accepted, which reinstalls OITCore; a changed `SHA256SUMS` refused with 22; a changed signature byte 22; a missing signature 21; a changed package 18; a package the signed list does not mention 23; a package outside the update folder 14; a package ID that is not allowed 11) and `9 passed, 0 failed`. Any `FAIL` line shows the exit code it got instead: paste it.

**8. An unsigned release is refused.** In Tellus: menu > **Include Pre-releases** off, **Allow Reinstall** on. The stable release is the unsigned `0.4.1`: OITCore and Insula say `Up to date`, Tellus says `Newer than release` with no buttons. On the OITCore row tap **Download to Reinstall**. Expected: an orange message, `This release is not signed, so Tellus will not install it. You can still install its .deb yourself with Sileo, Zebra or dpkg.` Nothing is downloaded or installed.

**9. Answer these yes/no (and paste anything that was not as expected).** I give the readiness verdict from your answers, as for every release.
1. CI and the release run green, and the five release assets as listed in step 4.
2. Step 3: the unchanged packages matched the released hashes (`2`), the signature verified, and the key check printed `1`.
3. Step 5: Update All from 0.1.1 installed Tellus 0.1.2, and `--probe` said two trusted keys.
4. Step 6: the OITCore reinstall succeeded with the four `STEP` lines in Details.
5. Step 6: the Tellus reinstall succeeded and About shows `0.1.2`.
6. Step 7: `9 passed, 0 failed`.
7. Step 8: the unsigned release was refused with the "not signed" message.
8. Afterwards the phone works normally (Tellus opens, Insula settings load, the Island behaves as before).

The candidate is deleted or promoted afterwards as in section 42 (`gh release delete v0.4.2-rc.1 --cleanup-tag --yes` and `git tag -d v0.4.2-rc.1` if it is deleted).

## 45. The release tool: `oitui-release`

`tools/oitui-release` does steps 2 to 4 of section 44 in one command (check the repository and CI, use or start the release build, assemble the packages, show them, sign after your yes, check the signature against the keys built into the helper, publish the pre-release, and download it again to verify what GitHub serves) plus two read-only commands. It does **not** do the phone tests (section 44, steps 5 to 8). `release` promotes a tested candidate (the same signed files) to a release, replacing the manual procedure of section 30, step 6, which remains the fallback. Python 3, standard library only; needs `git`, `gh` (logged in) and OpenSSL 3.

**Install (Arch PC, fish).** A fish function, like your `update` alias:

```
chmod +x ~/OITUI/tools/oitui-release
mkdir -p ~/.config/fish/functions
printf 'function oitui-release\n    python3 ~/OITUI/tools/oitui-release $argv\nend\n' > ~/.config/fish/functions/oitui-release.fish
source ~/.config/fish/functions/oitui-release.fish
oitui-release status
```

Expected from `status`: the repository path, the branch with the HEAD hash and `clean`, whether `origin/experiments` matches HEAD, the CI result of HEAD, `latest stable release: v<the newest stable tag>`, the three package versions each marked `unchanged`, `CHANGED from ...` or `new`, and the candidate tags. It changes nothing.

**First real check (read-only).** Verify the candidate that was made by hand and the old unsigned release:

```
oitui-release verify v0.4.2-rc.1
oitui-release verify v0.4.1
```

Expected for `v0.4.2-rc.1`: an `ok ... matches SHA256SUMS` line for each of the three `.deb` files, `ok   SHA256SUMS.sig is a valid signature by the primary key`, and `verdict: signed, complete and consistent` (exit 0). Expected for `v0.4.1`: the three `ok` lines, `NOTE this release has no SHA256SUMS.sig: Tellus will not install it` and `verdict: consistent, but UNSIGNED` (exit 1; that is correct, the release is unsigned). `verify` also accepts a folder, for example `oitui-release verify ~/Downloads/oiti-tellus-012-rc`.

**Making a candidate.** Always rehearse first:

```
oitui-release candidate 0.4.2 --dry-run
oitui-release candidate 0.4.2
```

`0.4.2` is the OITUI release number the candidate is for; the tag is `v0.4.2-rc.<n>` with the next free number. The command refuses to go on unless: you are on `experiments` with a clean tree; HEAD is what `origin/experiments` has; CI built HEAD successfully; the release number is higher than the latest stable release; each package's version is not lower than the released one and at least one changed; the control file and Xcode project versions of Tellus agree and Tellus's Insula requirement is met; the downloaded build matches its own `SHA256SUMS`; the unchanged packages from the previous release match that release's `SHA256SUMS` (they are attached byte-identical, never rebuilt); no name has `+debug` or `~`. It uses an existing hand-started release build of HEAD if there is one (or the one named with `--run <id>`), otherwise it starts one and waits. Then it prints the files and their hashes and asks `Sign this SHA256SUMS ...? [y/N]` (answer `y`; `openssl` then asks for the key passphrase), refuses to go on unless one of the helper's built-in keys accepts the new signature, asks `Tag ... and publish the pre-release? [y/N]`, tags the commit, pushes the tag, creates the pre-release with the five files, and verifies the published release. The files are kept in `~/Downloads/oiti-release-<tag>` (change with `--out`). Pushing a tag also starts a release build of the same sources: ignore its artifact. With `--dry-run` nothing is signed, tagged, pushed or published: every such command is only printed. Each run writes a log (the commands and their exit codes, no secrets) to `~/.local/state/oitui-release/`.

**Tests.** `python3 tools/oitui_release_test.py` must end in `Ran 51 tests ... OK` (about 30 seconds). They use a fake `gh` and a throw-away repository, so they prove the tool's logic and refusals, not GitHub's real answers: the first real run is the dry run above.

**Releasing a tested candidate.** Save the release notes in a file outside the repository (the GitHub Release text is the only release note), push everything and wait for CI, then rehearse:

```
cd ~/OITUI
git switch experiments
git status --short
git push origin experiments
gh run watch --exit-status
oitui-release release v0.4.2-rc.1 --notes-file ~/Downloads/oiti-0.4.2-notes.md --dry-run
```

Expected from the dry run: a `stage: from the beginning` line; five `ok` lines for the candidate's three `.deb` files, the signature and `only documentation and tooling changed (N files)`; `ok   CI is green for <hash>`; the three packages with their hashes; the numbered list of what the run will do; and `[dry-run] nothing was changed`. Nothing is created, merged, tagged or deleted. A `STOPPED:` line says what is wrong; the refusals are: not on `experiments` or `main`, a dirty tree, a clone that does not fetch all branches (`git remote set-branches origin '*'`), a candidate that is not a signed, complete pre-release, packages in the candidate that differ from the versions at the tested commit, any file other than documentation and tooling changed since the tested commit (`FAIL product file changed since the test: <path>`, then make a new candidate), `experiments` not equal to `origin/experiments`, CI not green for it, `experiments` not containing `main`, an open pull request, a release number that is not higher than the latest release, no `--notes-file`.

Then the real run:

```
oitui-release release v0.4.2-rc.1 --notes-file ~/Downloads/oiti-0.4.2-notes.md
```

Up to the 0.4.3 release it asked whether the signing keys are safe and for the typed release number; since the 0.4.4 release it asks nothing on a normal run (see section 55): naming the candidate tag is the decision, so always rehearse with `--dry-run` first. It then: opens a pull request `experiments` to `main` and checks its file list; squash-merges it (the squash commit is `OITUI 0.4.2 (#<number>)`); fetches and fast-forwards `main` and stops if `main`'s tree is not exactly the tree of `experiments` that was merged, or if any file other than documentation and tooling differs from the tested commit; tags the merge commit `v0.4.2` and pushes the tag; creates the GitHub Release `OITUI 0.4.2` (not a pre-release) with the candidate's five files, byte-identical, and your notes; downloads it again and verifies hashes and signature; deletes the pre-release `v0.4.2-rc.1` with its tag; and recreates `experiments` from `main` (deleting the old remote `experiments` first if the merge left it there, and the old local branch only if its tree equals `main`'s and the remote one is at the same commit). It ends with `ok   experiments was recreated from main (<hash>)` and `Released v0.4.2.`.

If a run stops half way (network, `gh` error), fix the cause and run the same command again: it works out where it stopped (`stage: the merge has already happened`, `the tag exists, the release does not`, or `the release exists, only the cleanup is left`) and does only the rest; it never merges twice. If it says `NOT deleting it`, the release itself is done and your local `experiments` holds work that is not in `main`: nothing was deleted; look at it with `git log main..experiments` before doing anything else.

After a release: `oitui-release verify v0.4.2`, then on the phone, in Tellus with **Include Pre-releases** off, everything says `Up to date`.

## 46. Update check at launch and persistent switches: device checks

What changed in Tellus (written 26 Nov 2026, not yet device-tested): About > **Check When Tellus Opens** (off by default) with a badge, a Last Checked and a Last Result line; **Include Pre-releases** and **Allow Reinstall** now stay on once switched on. They are stored in `/var/mobile/Library/Preferences/com.wilburt.tellus.prefs.plist`. Install the build from CI (the Tellus package of the Build Insula (OITI) run of the commit, `0.1.3+debug`, which dpkg accepts over the released `0.1.2`), as in section 41, step 3, then:

```
cd ~/OITUI
gh run download (gh run list --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId') -D ~/Downloads/tellus-launch-check
find ~/Downloads/tellus-launch-check -name 'com.wilburt.tellus_*.deb'
ssh -p 2222 root@127.0.0.1 'mkdir -p /var/mobile/tellus-launch-check'
scp -P 2222 (find ~/Downloads/tellus-launch-check -name 'com.wilburt.tellus_*.deb') root@127.0.0.1:/var/mobile/tellus-launch-check/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/tellus-launch-check/com.wilburt.tellus_*.deb; dpkg -s com.wilburt.tellus | grep Version'
```

Expected: `Version: 0.1.3-1+debug` (the exact string dpkg shows for the CI build). Open Tellus.

**A. The switches stay on.** About > Check for Updates > menu: turn **Include Pre-releases** and **Allow Reinstall** on. Close Tellus completely (swipe it away) and open it again: both are still on. Then check the file, and install the same package again (it replaces the app) and reopen Tellus:

```
ssh -p 2222 root@127.0.0.1 'plutil -p /var/mobile/Library/Preferences/com.wilburt.tellus.prefs.plist'
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/tellus-launch-check/com.wilburt.tellus_*.deb'
```

Expected: the file lists `"updates.allowReinstall" => 1` and `"updates.includePrereleases" => 1`; after the reinstall and reopening, both switches are still on. Turn them off, reopen Tellus, and they are off (and the file says `0`). If the file is missing, or a switch resets, tell me which step.

**B. Off by default, no badge.** With the new switch off (its default) nothing is checked: no badge, no Last Result line.

**C. The badge, and the cache.** Make a temporary pre-release that looks like a newer Tellus (it contains a dummy file, so Tellus could not install it anyway; it is deleted at the end; the tag has no leading `v` so it starts no build):

```
cd /tmp; and echo dummy > com.wilburt.tellus_0.1.9_iphoneos-arm64.deb
gh release create badgetest-1 --target experiments --prerelease --title "badge test (temporary)" --notes "Temporary test, will be deleted." /tmp/com.wilburt.tellus_0.1.9_iphoneos-arm64.deb
```

On the phone, with **Include Pre-releases** on: About > turn **Check When Tellus Opens** on. Expected within a few seconds: Last Result `New answer from GitHub`, Last Checked now, and a red `1` on Check for Updates and on the About row of the main list. Go back to the main list: the About row shows the `1`. Close Tellus completely, open it again: the badge returns and Last Result says `Used the saved answer` (an answer less than an hour old is trusted). Turn the new switch off and on again: it asks GitHub with the saved ETag; expected Last Result `Nothing new (not modified)`, badge unchanged.

**D. Offline.** Switch the phone to Airplane Mode, then turn the new switch off and on: expected Last Result `Could not reach GitHub; it will try again later`, the badge still shows `1`, and Tellus works normally. Close and reopen Tellus (still offline, within 15 minutes): Last Result `Used the saved answer`, no error anywhere. Turn Airplane Mode off.

**E. Stable only, and clean up.** In Check for Updates turn **Include Pre-releases** off; reopen Tellus: no badge (the stable release is not newer than what is installed: the installed Tellus 0.1.3+debug is newer than the release's 0.1.2, and Insula 0.4.1 and OITCore 0.1.0 match). Then delete the test release and, if you like, turn the launch check off:

```
gh release delete badgetest-1 --cleanup-tag --yes
```

**F. The old rule still holds.** The Check for Updates screen still shows errors for itself (turn Airplane Mode on and press Check Again: it shows the offline message); only the launch check is silent.

Answer which of A to F matched, and paste what differed.

## 47. Two more checks of the real helper on the phone (older version, backup key)

Both use `tools/tellus_helper_device_test.sh` (see its header). Both can also be run before a candidate exists, with the files of the previous signed release (the v0.4.3 cycle did the older-version check that way: the previous release for both folders; the backup-key check was done with the candidate's files). Do them with the release candidate of the next Tellus release installed on the phone (so that the installed Tellus is newer than the previous signed release). Arch PC, fish, `iproxy 2222 22` running. `oitui-release candidate` keeps the candidate's files in `~/Downloads/oiti-release-<tag>`; the first command below finds the newest such folder.

**A. A signed package older than the installed one is refused (exit 24).** The older package is the Tellus of the previous signed release (v0.4.2, Tellus 0.1.2).

```
set rc (ls -dt ~/Downloads/oiti-release-v*-rc.* | head -n 1)
echo $rc
ls $rc
rm -rf ~/Downloads/oiti-v042
gh release download v0.4.2 -D ~/Downloads/oiti-v042
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/tellus-rc-test /var/mobile/tellus-older; mkdir /var/mobile/tellus-rc-test /var/mobile/tellus-older'
scp -P 2222 ~/OITUI/tools/tellus_helper_device_test.sh $rc/com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb $rc/SHA256SUMS $rc/SHA256SUMS.sig root@127.0.0.1:/var/mobile/tellus-rc-test/
scp -P 2222 ~/Downloads/oiti-v042/com.wilburt.tellus_0.1.2_iphoneos-arm64.deb ~/Downloads/oiti-v042/SHA256SUMS ~/Downloads/oiti-v042/SHA256SUMS.sig root@127.0.0.1:/var/mobile/tellus-older/
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/tellus-rc-test/tellus_helper_device_test.sh /var/mobile/tellus-rc-test /var/mobile/tellus-older'
```

Expected: `echo $rc` shows the folder of the newest candidate and `ls $rc` its five files; ten `ok` lines, including `ok   older signed Tellus 0.1.2 is refused while 0.1.3 is installed (exit 24)` (use the versions that are really installed), and `10 passed, 0 failed`. If the script says `skip the older-version check`, the installed Tellus is not newer than 0.1.2: install the candidate first. Any `FAIL` line shows the exit code it got instead: paste it.

**B. A release signed by the BACKUP key is accepted.** Sign a copy of the candidate's manifest with the backup key (the key file is on your offline storage: put its real path into the first line), check it with the release tool, and run the same script on it. The copy is thrown away afterwards; it is never published.

```
set backup /real/path/to/oitui-release-backup.key
rm -rf ~/Downloads/oiti-backup-check; mkdir ~/Downloads/oiti-backup-check
cp $rc/com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb $rc/com.wilburt.oiti_0.4.1_iphoneos-arm64.deb $rc/SHA256SUMS ~/Downloads/oiti-backup-check/
openssl pkeyutl -sign -rawin -inkey $backup -in ~/Downloads/oiti-backup-check/SHA256SUMS -out ~/Downloads/oiti-backup-check/SHA256SUMS.sig
oitui-release verify ~/Downloads/oiti-backup-check
```

Expected from the last command: `ok   SHA256SUMS.sig is a valid signature by the backup key` (the Tellus package is not in that folder on purpose, so `SHA256SUMS lists com.wilburt.tellus_... which is not in the release` appears as a FAIL line: ignore that one, the signature line is what counts here). Then on the phone:

```
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/tellus-backup-test; mkdir /var/mobile/tellus-backup-test'
scp -P 2222 ~/OITUI/tools/tellus_helper_device_test.sh ~/Downloads/oiti-backup-check/com.wilburt.oitcore_0.1.0_iphoneos-arm64.deb ~/Downloads/oiti-backup-check/SHA256SUMS ~/Downloads/oiti-backup-check/SHA256SUMS.sig root@127.0.0.1:/var/mobile/tellus-backup-test/
ssh -p 2222 root@127.0.0.1 'sh /var/mobile/tellus-backup-test/tellus_helper_device_test.sh /var/mobile/tellus-backup-test'
rm -rf ~/Downloads/oiti-backup-check
```

Expected: nine `ok` lines and `9 passed, 0 failed`: the real arm64 helper accepts a signature made by the backup key. Afterwards put the backup key back where it is kept (it should not stay on this PC).


## 48. The 0.4.3 release (27 Nov 2026): what was run, and the cleanup

Tellus `0.1.3`, Insula `0.4.1`, OITCore `0.1.0`; the first real use of `oitui-release candidate`. Arch PC, fish, `iproxy 2222 22` for the phone steps.

**1. CI, then a release build of HEAD by hand.** The build on `experiments` failed once at `upload-artifact` with `Failed to CreateArtifact: Unable to make request: ENOTFOUND` (a runner network error; the Tellus step had passed): `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit. A dry run of `candidate` without a release build of HEAD only prints `gh workflow run release-oiti.yml --ref experiments` and stops, so start that build first (the workflow has `contents: read`, only builds and uploads an artifact; it is the same call the tool makes), wait, then rehearse:

```
gh workflow run release-oiti.yml --ref experiments --repo realtweety/Tellus-OITUI
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=release-oiti.yml --limit 1 --json databaseId --jq '.[0].databaseId')
oitui-release candidate 0.4.3 --dry-run
oitui-release candidate 0.4.3
```

Expected from the real run: the three packages (the two unchanged ones marked `the byte-identical file of v0.4.2`), `Sign this SHA256SUMS ...? [y/N]` (then the key passphrase), `ok   signed; the primary key built into the helper accepts it`, `Tag v0.4.3-rc.1 ... publish the pre-release? [y/N]`, then four `ok` lines for what GitHub serves.

**2. Put the phone back before testing the update.** A CI build installed on the phone (`0.1.3-1+debug`) sorts ABOVE the candidate's `0.1.3` in dpkg order, so Tellus would not offer the candidate and the helper would refuse it (exit 24). Install the previous release's Tellus by hand first (`dpkg -i` allows the downgrade), then do the Update All test with Include Pre-releases on:

```
rm -rf ~/Downloads/oiti-v042; gh release download v0.4.2 --repo realtweety/Tellus-OITUI -D ~/Downloads/oiti-v042
ssh -p 2222 root@127.0.0.1 'mkdir -p /var/mobile/oiti-042'
scp -P 2222 ~/Downloads/oiti-v042/com.wilburt.tellus_0.1.2_iphoneos-arm64.deb root@127.0.0.1:/var/mobile/oiti-042/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-042/com.wilburt.tellus_0.1.2_iphoneos-arm64.deb; dpkg -s com.wilburt.tellus | grep Version'
```

After Update All: Tellus `0.1.3`; switch the two switches on, reinstall Tellus and OITCore through Tellus (Details shows the four `STEP` lines for OITCore); the switches must still be on after Tellus replaces itself. Then the helper script of section 46/47 with the candidate's folder (`~/Downloads/oiti-release-v0.4.3-rc.1`; `gh release download v0.4.3-rc.1 -D <folder>` recreates it if it was deleted).

**3. Release.** Release notes in a file outside the repository (`~/Downloads/oiti-0.4.3-notes.md`), then:

```
oitui-release release v0.4.3-rc.1 --notes-file ~/Downloads/oiti-0.4.3-notes.md --dry-run
oitui-release release v0.4.3-rc.1 --notes-file ~/Downloads/oiti-0.4.3-notes.md
oitui-release verify v0.4.3
git rev-parse main experiments origin/experiments
```

Expected from the dry run: five `ok` lines (`only documentation and tooling changed (0 files)` when nothing changed after the tested commit), `ok   CI is green`, the seven numbered steps and `[dry-run] nothing was changed`. Real run (as of 0.4.3; the two questions were removed after 0.4.4, section 55): it asked whether the signing keys are safe, then for the release number (`0.4.3`). Afterwards `verify` ends with `verdict: signed, complete and consistent`, the release list shows `OITUI 0.4.3` as Latest and the three hashes are equal.

**4. Cleanup.** The tool deletes its own candidate only. A pre-release left over from an earlier release (`v0.4.1-rc.1`) stays until the owner removes it: `gh release delete v0.4.1-rc.1 --repo realtweety/Tellus-OITUI --cleanup-tag --yes`. Remove the staged test files on the phone (`/var/mobile/oiti-042`, `/var/mobile/tellus-rc-test`, `/var/mobile/tellus-backup-test`) and the scratch folders in `~/Downloads`; the backup signing key must not stay on the PC outside its normal place.

## 49. 0.4.2 work, build `OITI-exp-2026-11-27-a`: Safari private downloads and the Double Tap probe

Two changes in one build, both Insula only (Insula stays `0.4.1` in `control` until it ships as `0.4.2`; Tellus is unchanged). Implemented and syntax-checked offline (`bash tools/offline_check.sh`: Logos and `clang -fsyntax-only` report `errors=0` for every file; its object step and the `check_split.py` symbol lines fail in a container without the SDK, exactly as before the change), `python3 tools/safari_source_model.py` passes. NOT compiled by CI yet, NOT device-tested.

1. **Safari downloads from Private Browsing are shown like any other** (owner's decision, 27 Nov 2026). `OITI/Browser/OITIBrowserDump.xm`: the hidden ring, `OITISafariPersistence` and the fail-closed rule are gone. Arc Search and Chrome are untouched. Texts changed: the Settings footer (`Downloads.plist`), `README.md`, `FeatureInventory.md`. The Tellus footer on Download Progress still says "Private browsing downloads are not checked in every browser" (Tellus change, not in this build).
2. **A log-only probe for the Double Tap hit zone** (`OITIProbeIslandTouch`, tag `ISLANDPROBE`, Log Detail Detailed). It decides nothing; Double Tap Opens Tellus behaves as before.

**1. Apply, push, wait for CI.** Arch PC, fish:

```
tar -xzf ~/Downloads/oitui-0.4.2-a.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 12 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `README.md`, `OITI/Browser/OITIBrowserDump.xm`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/OITIPrefs/Resources/Downloads.plist`, `OITI/Tweak.xm`, `TellusApp/Documentation/FeatureInventory.md`, `tools/safari_source_model.py`. If the list differs, stop and tell me. Then (your commit, as usual):

```
git add -A
git commit -m "Insula: show private-browsing downloads like any other; log-only Double Tap probe (build OITI-exp-2026-11-27-a, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

A red run: tell me the failing step (a compile error is mine; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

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
```

After the respring, the log's last start line must name the new build:

```
ssh -p 2222 root@127.0.0.1 'grep "START build=" /tmp/OITIDebug.log | tail -n 1'
```

Expected: `build=OITI-exp-2026-11-27-a`. If it still says `OITI-0.4.1` or an older `OITI-exp` tag, the old build is running: respring again and tell me.

**3. Settings for both parts.** Tellus > Diagnostics > **Log Detail: Detailed**. Tellus > Insula > Download Progress: **Show Download Progress** on and **Browser Downloads** on (Settings > Insula calls it **Show Browser Downloads**). Tellus > Insula > Extras: **Double Tap Opens Tellus OFF** for part B, so Tellus does not open over your test (the probe logs the touches anyway). Respring.

### Part A: Safari Private Browsing downloads (yes or no each; what you saw)

PC, a second terminal:

```
python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2 --name test.bin
```

A1. Open the printed link in a **Private** Safari tab and tap Download. Check: the Island shows `Safari - test.bin` with a rising percentage (before this build it showed nothing).
A2. Cancel it in Safari's download list. Check: the red Cancelled state, then the Island goes back to idle.
A3. Download `test.bin` again from a **normal** tab and let it finish. Check: the percentage rises and the finished state (check mark) shows at the end.
A4. Stop the server (Ctrl+C) and start two: `python3 ~/OITUI/tools/throttle_server.py --size-mb 400 --rate-mb 1 --name big.bin` in this terminal and `python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2 --name test.bin --port 8099` in a third. Download `big.bin` from a normal tab, and while it runs download `test.bin` from a **Private** tab (use the link each server prints). Write down which one the Island shows (the newest started download is expected) and what it shows after you cancel the newer one. Cancel both when done.
A5. Regression: one 100 MB download in Arc Search and one in Chrome (normal tabs): `Arc - test.bin` and `Chrome - test.bin` with rising percentage and a finished state, as before.

### Part B: where do double taps land? (the probe)

The Island must be really idle for every step (no timer, music, call, download or notification), on the Home Screen unless stated. Tellus > Insula > Island has **Use Custom Position**, **X Position**, **Y Position** and **Save Position** (type the numbers, tap Save Position); Tellus > Insula > Appearance has **Use Custom Scale** with the **Width (X)** and **Height (Y)** sliders under Custom Scale. Apple Mode off.

Set up each row, then do the taps below it. Row **S0** is your everyday settings, exactly as they are now (do not change anything first).

| Row | Use Custom Position | X / Y | Use Custom Scale | Width / Height |
|---|---|---|---|---|
| S0 | as you have it | as you have it | as you have it | as you have it |
| S1 | off | - | off | - |
| S2 | on | X 0, Y 60 | off | - |
| S3 | on | X 100, Y 20.5 | off | - |
| S4 | off | - | on | 0.7 / 0.7 |
| S5 | on | X 0, Y 60 | on | 0.7 / 0.7 |

For each row (the settings apply live, no respring):
1. Double tap twice on the Island's black pill, about a second apart. If the idle Island is not visible at a setting, start a timer in Clock to see where the Island sits, stop the timer, wait until it is idle again, then tap that spot.
2. Double tap once about 1.5 cm to the left of the pill, once about 1.5 cm to the right, and once at the top centre of the screen (where the Island sits at S1), even when the Island has moved away from it.
3. Write down for each tap whether anything visibly happened.

Inside an app: for S1, S2 and S4 also open Safari (a normal page) and repeat step 1 only.

Afterwards set Log Detail back to Normal and restore your everyday settings. **Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -c ISLANDPROBE /tmp/OITIDebug.log'
ssh -p 2222 root@127.0.0.1 'grep -E "ISLANDPROBE|ISLANDTOUCH|START build=" /tmp/OITIDebug.log' > ~/Downloads/oiti-probe.log
wc -c ~/Downloads/oiti-probe.log
```

The first line is the number of probe lines (expect about 15 to 20 per row). Paste the file, or attach it if it is too long. How to read it: `tap2` lines name the window and view that took the second tap and say `inBand` (would the old fixed band have matched) and `inPill` (is the point near the drawn pill); `pill=not drawn` means the Island did not draw a pill at that moment. A `UIStatusBar...` view with `window=UIStatusBarWindow` (Home Screen) or `SBMainSwitcherWindow` (in an app) is what the current detection needs; anything else means the touch cannot be told from an ordinary tap on an app.

### Regression (must all pass)

Stock settings (S1) still look stock; the status bar tap still scrolls an app to the top; a notification Island still opens its app when tapped; nothing near the top of the screen feels delayed; the Settings > Insula > Download Progress footer says that downloads from private browsing are shown like any other.

## 50. Build `OITI-exp-2026-11-27-b`: the Double Tap zone follows the Island

**Result (28 Nov 2026): tested; superseded by section 51.** Five accepts via the status bar, one correct rejection with a timer, no accept via the Island window; Y 60 is a limit (the touch goes to the Home Screen). The checks below stay as the record.

Insula only (still `0.4.1` in `control`). Written from the single probe log of section 49 (your everyday settings only), syntax-checked offline (`bash tools/offline_check.sh`: `errors=0` for every file, same output as before the change), NOT compiled by CI, NOT device-tested. What changed in `OITI/IslandSize/OITIIslandHooks.xm`:

- With **Use Custom Position**, **Use Custom Scale** or a changed Island Size width on, the status-bar zone is centred on the Island window (at least 90 points either side, wider for a wider pill). With all three off it is exactly the old fixed band.
- A double tap that **the Island window itself takes** now opens Tellus when no Island element is showing (the manager lists no element and no visible hosted-content view). The old build rejected these. The element test is a guess: Apple's own elements (timer, music, charging) must still be left alone, which is what check 4 is for.

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.2-b.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 7 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/Tweak.xm`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "Insula: Double Tap zone follows the Island (build OITI-exp-2026-11-27-b, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

A red run: tell me the failing step (a compile error is mine; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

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

Expected last line: `build=OITI-exp-2026-11-27-b`. Otherwise respring again and tell me.

**3. Settings.** Tellus > Diagnostics > **Log Detail: Detailed**, Tellus > Insula > Extras > **Double Tap Opens Tellus ON**, your everyday Island settings as they are. Respring.

**4. Checks** (yes or no each; what you saw). The Island fully idle unless stated. Checks 1, 2 and 4 matter most; do the rest as time allows.

1. Home Screen: double tap the Island pill. Tellus opens.
2. Inside Safari: double tap the Island pill. Tellus opens.
3. A single tap, or two taps a second or more apart, do nothing.
4. Start a timer in Clock and double tap the Island. **Nothing** from Insula (Apple's element takes it; the Clock app may open, that is Apple). This is the check for a false accept.
5. Plug in the charger so the charging element shows, double tap the Island during it. Nothing from Insula.
6. Open Tellus > Insula > Appearance and set Use Custom Scale to 1.0 / 1.0 and Use Custom Position off (stock look): double tap the Island. Tellus opens (the default case). Restore your settings afterwards.
7. Island moved: Tellus > Insula > Island > Use Custom Position on, X 0, Y 60 (Save Position): double tap the pill. Write down whether Tellus opens. Then X 100, Y 20.5: same. Restore your settings afterwards.
8. Lock the phone, wake it, double tap: nothing. Apple Mode on: nothing.
9. Regression: the status bar tap still scrolls an app to the top; a notification Island still opens its app when tapped; nothing near the top feels delayed.

**5. Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|double tap (accepted|rejected)" /tmp/OITIDebug.log | tail -n 40'
```

Send me the output and your answers. For every accepted line it says `via the status bar` or `via the Island window (<evidence>)`; for every rejected one the reason. A line `accepted via the Island window` during check 4 or 5 means the element test missed that element. Afterwards set Log Detail back to Normal.

## 51. Build `OITI-exp-2026-11-28-c`: the zone follows the Island, without the Island-window path

**Result (28 Nov 2026): tested; superseded by section 52.** Checks 1, 3 and 4 passed; check 2 (the true stock look) does not work on the iPhone 8 Plus because the stock pill sits below the status strip (a limit, not a regression; it never worked there); one status bar child view was wrongly refused (fixed in `-d`). The checks below stay as the record.

Insula only (still `0.4.1` in `control`). Build `-b` minus the path that accepted a double tap taken by the Island window (it never fired on an idle Island and carried a false-accept risk). What stays: the status-bar zone that follows the Island window when a custom position, scale or size is on (the fixed old band otherwise). Syntax-checked offline (`bash tools/offline_check.sh`: same output as before the change), NOT compiled by CI, NOT device-tested. Known limit (from your log): with the pill below the status strip (Y 60) nothing can see the double tap.

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.2-c.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 7 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/Tweak.xm`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "Insula: Double Tap zone follows the Island, Island-window path removed (build OITI-exp-2026-11-28-c, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

A red run: tell me the failing step (a compile error is mine; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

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

Expected last line: `build=OITI-exp-2026-11-28-c`. Otherwise respring again and tell me.

**3. Settings.** Tellus > Diagnostics > **Log Detail: Detailed**, Tellus > Insula > Extras > **Double Tap Opens Tellus ON**. Respring.

**4. Four checks** (the Island idle: no timer, music, call, download or charger; Home Screen; yes or no each):

1. Your everyday settings, as they are: double tap the pill. Tellus opens.
2. The true stock look: Tellus > Insula > Island > **Use Custom Position OFF**, Tellus > Insula > Appearance > **Use Custom Scale OFF** (leave Island Size as it is): double tap the pill. Tellus opens. This is the default case and it matters most.
3. Moved sideways: **Use Custom Position ON**, X 100, Y 20.5, **Save Position**, scale as in check 1: double tap the pill (it sits right of the middle). Write down whether Tellus opens.
4. Timer: start a timer in Clock and double tap the Island. Nothing from Insula.

Then restore your everyday settings and set Log Detail back to Normal.

**5. Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|ISLANDTOUCH|ISLANDPROBE" /tmp/OITIDebug.log | tail -n 100' > ~/Downloads/oiti-probe-c.log
wc -c ~/Downloads/oiti-probe-c.log
```

Paste the file or attach it, with your four answers. The `tap2` lines carry the settings in force (`customPos`, `customScale`, `size`), so I can match each tap to its check.

## 52. Build `OITI-exp-2026-11-28-d`: any status bar view counts

**Result (28 Nov 2026): tested, the owner says it seems to be fixed.** Seven accepts via the status bar (zone centre 207 and 293.4), no refusal. The checks below stay as the record.

Insula only (still `0.4.1` in `control`). Build `-c` plus one fix in `OITI/IslandSize/OITIIslandHooks.xm`: a plain `UIView` inside the status bar (it took touches at x 315 to 322 of a sideways pill and was refused) now counts, because any view with a `UIStatusBar_Modern` ancestor is a status bar view. Syntax-checked offline (`bash tools/offline_check.sh`: same output as before the change), NOT compiled by CI, NOT device-tested. The stock position of the iPhone 8 Plus remains a documented limit (the README says so).

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.2-d.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 9 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `README.md`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/Tweak.xm`, `TellusApp/Documentation/FeatureInventory.md`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "Insula: any status bar view counts for the Double Tap zone (build OITI-exp-2026-11-28-d, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

A red run: tell me the failing step (a compile error is mine; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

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

Expected last line: `build=OITI-exp-2026-11-28-d`. Otherwise respring again and tell me.

**3. Settings.** Tellus > Diagnostics > **Log Detail: Detailed**, Tellus > Insula > Extras > **Double Tap Opens Tellus ON**. Respring.

**4. Three checks** (the Island idle; Home Screen; yes or no each):

1. Your everyday settings: double tap the pill. Tellus opens.
2. Sideways: **Use Custom Position ON**, X 100, Y 20.5, **Save Position**: double tap the RIGHT part of the pill (about x 315 to 335, 1 to 2 cm from the right edge of the status bar icons), three times. Tellus opens each time (before, some of these were refused).
3. Timer: start a timer in Clock and double tap the Island. Nothing from Insula.

Restore your everyday settings and set Log Detail back to Normal.

**5. Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|double tap (accepted|rejected)" /tmp/OITIDebug.log | tail -n 30'
```

Paste the output with your three answers.

## 53. Build `OITI-exp-2026-11-28-e`: completion haptic (item 3)

Insula and Tellus (Swift). The new switch **Completion Haptic** is in Settings > Insula > Download Progress (a group of its own under the sources) and in Tellus > Insula > Download Progress > Completion. Off by default, off in Apple Mode. One medium haptic when a tracked download or installation finishes, two quick ones (0.15 s apart) when it fails or is cancelled; two endings less than 0.6 s apart give one haptic. The Tellus Download Progress footer no longer says private browsing is "not checked in every browser", and the Extras footer now states the status bar limit. Versions are unchanged (Insula `0.4.1`, Tellus `0.1.3` in the files; both are bumped when this ships). Written and syntax-checked offline for Insula (`bash tools/offline_check.sh`: same output as before the change; `python3 tools/check_settings.py` passes); the Swift changes are only bracket-checked by reading; NOT compiled by CI, NOT device-tested.

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.2-e.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 15 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `PLANS.md`, `README.md`, `OITI/DownloadProgress/OITIDownloadProgress.h`, `OITI/DownloadProgress/OITIDownloadTracker.xm`, `OITI/OITIPrefs/Resources/Downloads.plist`, `OITI/Shared/OITIPreferences.xm`, `OITI/Shared/OITIState.xm`, `OITI/Tweak.xm`, `TellusApp/Documentation/FeatureInventory.md`, `TellusApp/TellusApp/Sources/DownloadProgressSettingsView.swift`, `TellusApp/TellusApp/Sources/ExtrasSettingsView.swift`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "Insula, Tellus: completion haptic for downloads, corrected private-browsing and double tap footers (build OITI-exp-2026-11-28-e, untested)"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

The same run builds OITCore, Insula and Tellus (the step "Build Tellus"; a Tellus compile error makes the step "Fail the run if the Tellus build failed" red), so this is also the first compile of the Swift changes. A red run: tell me the failing step (a compile error is mine; an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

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

Expected last line: `build=OITI-exp-2026-11-28-e`. The artifact holds all three packages (OITCore, Insula, Tellus), so the commands above install the matching Tellus too, and the Tellus switch is there as well as the one in Settings.

**3. Settings.** Settings > Insula > Download Progress: **Show Download Progress** on, **Show App Store Downloads** and **Show Browser Downloads** on, **Completion Haptic** on. Tellus > Diagnostics > **Log Detail: Detailed**. System Settings > Sounds & Haptics > **System Haptics** on (UIKit plays nothing when it is off).

**4. Checks** (yes or no each; what you felt). Start with the test download, it needs no real download:

1. Settings > Insula > Download Progress > Start Test Download with **Test Size 50 MB**; let it finish by itself. **One** haptic at the end.
2. Start Test Download again and tap **Stop Test Download**. **Two** quick haptics.
3. Safari: the 100 MB download of `COMMANDS.md` section 49 (`python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2 --name test.bin`), let it finish: one haptic. Start another and cancel it in Safari's download list: two haptics. Fail one by stopping the server (Ctrl+C) in the middle: two haptics (a stopped connection may show as cancelled or fail; tell me which you got).
4. Arc Search and Chrome: one finished download each: one haptic; one cancelled each: two haptics.
5. App Store: install a small app: one haptic when the installation completes (not when the download part ends). Cancel one install while it downloads: two haptics.
6. With **Completion Haptic** off, check 1 and 2 again: no haptic.
7. Two downloads together (two Safari downloads started and cancelled within a second): one burst, not two.
8. **Apple Mode** on, Completion Haptic on, test download to the end: no haptic. Apple Mode off again afterwards.

Set Log Detail back to Normal afterwards.

**5. Read the log:**

```
ssh -p 2222 root@127.0.0.1 'grep -E "START build=|DOWNLOAD.*(finished|cancelled|dropped|completion haptic)" /tmp/OITIDebug.log | tail -n 60'
```

Paste the output with your answers. Every `finished` or `cancelled` line must be followed by a `completion haptic played` or `skipped` line while the switch is on, and by none while it is off.

## 54. The 0.4.4 release: OITUI 0.4.4 = Insula 0.4.2, Tellus 0.1.4, OITCore 0.1.0 (unchanged)

**Result (28 Nov 2026): released as `0.4.4`; what was actually run and what changed afterwards is in section 55.**

All three accepted items are device-tested (build `-e`). This section prepares and tests the release candidate. Changes since build `-e`: the research probe `ISLANDPROBE` and the unused fixed-band function are removed from `OITI/IslandSize/OITIIslandHooks.xm` (the double tap decisions and their `ISLANDTOUCH` log lines stay); versions Insula `0.4.2` (`OITI/control`), Tellus `0.1.4` (`TellusApp/layout/DEBIAN/control` and both `MARKETING_VERSION` in `project.pbxproj`; Tellus now needs `com.wilburt.oiti (>= 0.4.2)`), build tags `OITI-0.4.2` and `OITIPrefs-0.4.2`; the test fixture of `tools/oitui_release_test.py` also pins Tellus's requirement (51 tests, `OK`). OITCore stays `0.1.0` and is attached byte-identical from the release that first shipped it. Checked offline: `bash tools/offline_check.sh` (same output as before), `python3 tools/check_settings.py`, `python3 tools/oitui_release_test.py` (51, OK), `sh tools/tellus_helper_test.sh` as root (48 passed). NOT compiled by CI yet as a release.

**1. Apply, push, wait for CI** (Arch PC, fish):

```
tar -xzf ~/Downloads/oitui-0.4.2-f.tar.gz -C ~/OITUI
cd ~/OITUI
git status --short
```

Expected: 11 modified files, none untracked: `COMMANDS.md`, `DIAGNOSTICS.md`, `LEARNINGS.md`, `OVERVIEW.md`, `OITI/IslandSize/OITIIslandHooks.xm`, `OITI/OITIPrefs/OITIRootListController.m`, `OITI/Tweak.xm`, `OITI/control`, `TellusApp/TellusApp.xcodeproj/project.pbxproj`, `TellusApp/layout/DEBIAN/control`, `tools/oitui_release_test.py`. If the list differs, stop and tell me. Then:

```
git add -A
git commit -m "0.4.4 release preparation: Insula 0.4.2, Tellus 0.1.4, probe removed"
git push origin experiments
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=build-oiti.yml --branch experiments --limit 1 --json databaseId --jq '.[0].databaseId')
```

A red run: tell me the failing step (an `upload-artifact` `ENOTFOUND` is a runner error: `gh run rerun <id> --failed --repo realtweety/Tellus-OITUI`, no commit).

**2. Release build of HEAD, then the candidate** (same as section 48):

```
gh workflow run release-oiti.yml --ref experiments --repo realtweety/Tellus-OITUI
gh run watch --repo realtweety/Tellus-OITUI --exit-status (gh run list --repo realtweety/Tellus-OITUI --workflow=release-oiti.yml --limit 1 --json databaseId --jq '.[0].databaseId')
oitui-release candidate 0.4.4 --dry-run
oitui-release candidate 0.4.4
```

Expected from the real run: the three packages, only OITCore marked as the byte-identical file of the release that first shipped it; `Sign this SHA256SUMS ...? [y/N]` (then the key passphrase); `ok   signed; the primary key built into the helper accepts it`; `Tag v0.4.4-rc.1 ... publish the pre-release? [y/N]`; then four `ok` lines. A `release-oiti.yml` guard message names the problem if the versions do not agree (for example Tellus's requirement above the Insula version).

**3. Put the phone back on the 0.4.3 release.** The CI builds on the phone (`+debug`) must go: the Insula release `0.4.1` and Tellus `0.1.3` are installed by hand (dpkg allows the downgrade), so that `0.4.2` and `0.1.4` are real updates:

```
rm -rf ~/Downloads/oiti-v043; gh release download v0.4.3 --repo realtweety/Tellus-OITUI -D ~/Downloads/oiti-v043
ls ~/Downloads/oiti-v043
ssh -p 2222 root@127.0.0.1 'rm -rf /var/mobile/oiti-043; mkdir /var/mobile/oiti-043'
scp -P 2222 ~/Downloads/oiti-v043/*.deb root@127.0.0.1:/var/mobile/oiti-043/
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; dpkg -i /var/mobile/oiti-043/*.deb; for p in com.wilburt.oitcore com.wilburt.oiti com.wilburt.tellus; do dpkg -s $p | grep Version; done; sbreload'
```

Expected: `ls` shows three `.deb` files, `SHA256SUMS` and `SHA256SUMS.sig`; the versions are `0.1.0`, `0.4.1` and `0.1.3` with no `+debug`. Open Tellus: About shows Tellus `0.1.3` and Insula `0.4.1`.

**4. Update All from Tellus**, About > Check for Updates > menu > **Include Pre-releases** on. Expected: Insula `0.4.2` and Tellus `0.1.4` are offered (OITCore is up to date); run Update All and look at Details: Insula must be installed before Tellus (Tellus 0.1.4 needs it). After it: respring if Tellus asks; About shows Tellus `0.1.4` and Insula `0.4.2`; Check for Updates says `Up to date`.

```
ssh -p 2222 root@127.0.0.1 'export PATH=$PATH:/var/jb/usr/bin; for p in com.wilburt.oitcore com.wilburt.oiti com.wilburt.tellus; do dpkg -s $p | grep Version; done; grep "START build=" /tmp/OITIDebug.log | tail -n 1'
```

Expected: `0.1.0`, `0.4.2`, `0.1.4`, and `build=OITI-0.4.2`.

**5. The checks** (yes or no each; what you saw). Settings as you normally use them, Log Detail Normal.

1. The two update switches that were on stay on after Tellus replaced itself (Tellus > About).
2. Settings > Insula shows `0.4.2` at the bottom and every page opens; every Tellus page opens.
3. Safari: a download from a **Private** tab shows on the Island with its percentage; a normal tab too (use `python3 ~/OITUI/tools/throttle_server.py --size-mb 100 --rate-mb 2 --name test.bin`).
4. Double Tap Opens Tellus on (Tellus > Insula > Extras): at your everyday settings a double tap on the idle Island opens Tellus; with a timer running it does nothing from Insula.
5. Completion Haptic is a switch under Download Progress in Settings > Insula and in Tellus, and is **off** after Reset This Page there. Turn it on: Start Test Download (50 MB) to the end gives one haptic, Stop Test Download gives two.
6. A real App Store download or install shows progress as before; the status bar tap still scrolls an app to the top; a notification Island still opens its app when tapped.
7. Settings > Insula > Diagnostics > Copy Report: the session line says `OITI-0.4.2`.

Tell me the answers. I give you an honest readiness verdict from them. The root helper is unchanged (no file under `TellusApp/layout` changed except `control`), so the tamper tests of sections 46 and 47 are not repeated.

**6. Release notes, then the release.** Write the notes to a file outside the repository (fish; the text has no apostrophes on purpose):

```
printf '%s\n' '## What is new in OITUI 0.4.4' '' '**Insula 0.4.2**' '' '- Download progress now shows downloads from private browsing in Safari too, like Chrome and Arc Search always did. Before, Safari hid them. The Island shows the file name, so a private download is as visible on screen as any other.' '- New optional **Completion Haptic** (Settings > Insula > Download Progress, or Tellus > Insula > Download Progress): one short haptic when a download or installation finishes, two quick ones when it fails or is cancelled. Off by default, no sound.' '- **Double Tap Opens Tellus** now follows a moved, resized or scaled Island, as long as the Island reaches into the status bar strip at the top of the screen. On a phone without an Island, such as an iPhone 8 Plus, the stock position lies lower and the double tap cannot work there: move the Island up with Use Custom Position.' '' '**Tellus 0.1.4**' '' '- New Completion Haptic switch, corrected texts about private browsing and the double tap limit. Needs Insula 0.4.2 or later.' '' '**OITCore 0.1.0** is unchanged.' '' 'Update from Tellus: About > Check for Updates > Update All.' > ~/Downloads/oiti-0.4.4-notes.md
cat ~/Downloads/oiti-0.4.4-notes.md
```

Then, only when we both agree it is ready:

```
oitui-release release v0.4.4-rc.1 --notes-file ~/Downloads/oiti-0.4.4-notes.md --dry-run
oitui-release release v0.4.4-rc.1 --notes-file ~/Downloads/oiti-0.4.4-notes.md
oitui-release verify v0.4.4
git rev-parse main experiments origin/experiments
```

Expected as in section 48: five `ok` lines in the dry run, the seven steps and `[dry-run] nothing was changed`; the real run asked whether the signing keys are safe, then for the release number (`0.4.4`) (removed afterwards, section 55); `verify` ends with `verdict: signed, complete and consistent`; on the phone, with Include Pre-releases off, everything says `Up to date`.

**7. Cleanup.** The tool deletes its own candidate only. The old pre-release `v0.4.1-rc.1` is still on GitHub (your decision: `gh release delete v0.4.1-rc.1 --repo realtweety/Tellus-OITUI --cleanup-tag --yes`). Remove the staged files on the phone (`/var/mobile/oiti-043`, `/var/mobile/oiti-ci`) and the scratch folders in `~/Downloads` (`oiti-ci`, `oiti-v043`, the probe logs). After the release I give you the docs update (`OVERVIEW.md`, `PLANS.md`, `COMMANDS.md`, `LEARNINGS.md`, `IDEAS.md`) to commit.

## 55. The 0.4.4 release (28 Nov 2026): what was run, and the release tool without the two questions

Insula `0.4.2`, Tellus `0.1.4`, OITCore `0.1.0` unchanged. Arch PC, fish, `iproxy 2222 22` for the phone steps.

**What was run.** CI green for `ee9ed05` (the release preparation of section 54), `oitui-release candidate 0.4.4 --dry-run` (the three packages, OITCore marked as the byte-identical file of v0.4.3), then the real run, which first STOPPED with `... already exists: remove it or choose another folder with --out`: the dry run leaves its output folder `~/Downloads/oiti-release-v0.4.4-rc.1`; remove it (`rm -rf ~/Downloads/oiti-release-v0.4.4-rc.1`) between the dry run and the real run. The real run then signed (the passphrase asked by openssl), published `v0.4.4-rc.1` and printed four `ok` lines (three hashes, the signature). The phone was put back on the v0.4.3 release packages by `dpkg -i` of the three `.deb` files (dpkg warned about the downgrade from the `+debug` builds), Update All through Tellus with Include Pre-releases on gave OITCore `0.1.0`, Insula `0.4.2`, Tellus `0.1.4`, and the seven checks of section 54 were all Good. The release notes went to `~/Downloads/oiti-0.4.4-notes.md` and `oitui-release release v0.4.4-rc.1 --notes-file ~/Downloads/oiti-0.4.4-notes.md` made PR #20, the squash commit `a17d9dd` (`OITUI 0.4.4 (#20)`), the tag `v0.4.4`, the GitHub Release, deleted the candidate and recreated `experiments` from `main` (both at `a17d9dd`). That run still asked the two questions below.

**The release tool after 0.4.4** (owner's request: the questions were ceremony; the number comes from the candidate tag, and the tool cannot check where the keys are). `oitui-release release <candidate-tag> --notes-file <file>` now asks NOTHING on a normal run: it prints the files, the hashes and the numbered plan and goes on. Removed: `The signing key is safe: the primary key's copies and the offline backup key have been checked? [y/N]` and `Type the release number (<version>) to merge to main and publish:`. Kept: the dry run (always rehearse with `--dry-run`), every precondition and refusal (on `experiments`, clean, pushed, CI green, the tested commit and the tested files, no product file changed since, the number higher than the latest release, never merging twice), the single question `Go on with the rest of the release of <tag>? [y/N]` when it resumes a run that stopped half way, and the questions of `candidate` (before signing, before publishing, plus the passphrase that openssl asks). The tests: `python3 tools/oitui_release_test.py` ends in `Ran 51 tests ... OK` (the two tests of the questions were replaced by `test_a_normal_release_asks_nothing` and `test_a_resumed_run_still_asks_once_and_a_no_stops_it`).

**Next release, in short:** `oitui-release candidate <n> --dry-run`, remove the folder it leaves, `oitui-release candidate <n>`, test the candidate on the phone (section 44 and 54), then `oitui-release release v<n>-rc.1 --notes-file <file> --dry-run` and the same without `--dry-run`; the real run goes through without questions.

**Cleanup after the release.** The tool deletes its own candidate only. Still to do by the owner: `gh release delete v0.4.1-rc.1 --repo realtweety/Tellus-OITUI --cleanup-tag --yes` (his decision), the staged files on the phone (`/var/mobile/oiti-043`, `/var/mobile/oiti-ci`) and the scratch folders in `~/Downloads` (`oiti-ci`, `oiti-v043`, the probe logs).
