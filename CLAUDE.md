# OITUI: Claude Code Project Instructions

## Mission

OITUI (Order In The User Interface) is a modular jailbreak-tweak project that brings modern iOS interface features to older devices. Work carefully: SpringBoard hooks and status-bar view handling can cause device-wide regressions.

Treat this file as project guidance, not a substitute for inspecting the current code. Keep this file concise and update it when a lasting project convention changes.

## Start Every Task Safely

1. Confirm the repository root and current branch. Inspect `git status --short --branch` and recent commits before editing.
2. Preserve all pre-existing and uncommitted work. Do not assume every change in the working tree belongs to the current task.
3. Read the relevant source, Makefiles, package metadata, and documentation before proposing or changing behavior.
4. For non-trivial work, read `OITUI_HISTORY.md`, especially the relevant hard-won technical lessons and debugging history. Read `README.md` and other relevant docs as needed.
5. Treat history and documentation as potentially stale. Check claims against the current source, recent commits, and the user's latest instructions. Do not repeat a known-bad approach simply because an older document mentions it.
6. Before a substantial implementation, briefly state the plan and the files likely to change. Ask a question only when a missing detail blocks safe progress.

## Project Context

- The repository contains separate components such as OITI, OITS, and OITCore, plus diagnostic tooling. Verify the current layout rather than assuming every historical component is still active.
- OITI implements Dynamic Island-related behavior and has included notification-related features. OITS customizes status-bar elements. OITCore provides shared utilities. Inspect current code before relying on these summaries.
- The project targets jailbroken iOS, with iOS 16 and rootless Theos packaging important to compatibility. Confirm the current target and package settings in the relevant Makefiles and control files.
- The iPhone 8 Plus on Dopamine/rootless iOS 16 has been a key test environment. It is reachable over SSH: `ssh iphone` (Tailscale, user `mobile`, key `~/.ssh/iphone_ed25519`) or `ssh iphone-lan` (local fallback). The phone may be asleep or briefly unreachable; check reachability before planning device work, and never assume a command succeeded without seeing its output. The owner's Macs (`macbook-neo`, `macbook-neo-rex`) are also on the tailnet.
- `TellusApp/` is the SwiftUI companion app (new in 0.4.0): Insula's settings, recovery tools and an updater that installs OITCore, Insula and Tellus through a root helper (`TellusApp/Helper/tellus-helper.c`, started through the persona API; the app is signed with `platform-application`, `no-sandbox` and `persona-mgmt`). Read `TellusApp/Documentation/` and `LEARNINGS.md`, "The Tellus app", before changing it. It is built with `xcodebuild` (a Mac — the tailnet Macs or the macOS CI runner — not this Arch PC).
- **The root helper's checks are a security boundary.** Do not widen its package allowlist, its folder rules or its checksum and package-name checks, and do not add a mode that touches arbitrary paths, without discussing it with the owner first. After any change to `tellus-helper.c`, run `sh tools/tellus_helper_test.sh` (as root; it needs `dpkg-deb`) and report the result.
- OITG is not active scope unless the user explicitly asks to work on it. Do not introduce or revive it as part of unrelated work.

## Plans and ideas

- `PLANS.md` holds only work the owner has explicitly accepted, without version numbers or dates. `IDEAS.md` is a pool of unapproved possibilities, not commitments.
- Claude may recommend, rank and flag risks, but never moves an idea into `PLANS.md` (or starts building one) without the owner's explicit decision. Do not assign release numbers or dates to either file.
- When work ships, remove it from both files (the history lives in `OVERVIEW.md`, `LEARNINGS.md` and the Git history) instead of leaving it looking like future work.

## Implementation Standards

- Prefer the smallest correct change that fits the existing architecture. Avoid broad refactors, unrelated cleanup, and speculative rewrites.
- Search for existing helpers and call sites before adding new utilities or changing shared behavior.
- Preserve existing behavior outside the requested scope. Check callers, lifecycle assumptions, ownership, and cleanup when changing hooks, observers, callbacks, or view traversal.
- Respect iOS-target and rootless packaging requirements. Do not change deployment targets, package identifiers, dependencies, or project structure without a clear reason and explicit discussion when the change is consequential.
- Avoid hardcoding machine-specific paths, device IP addresses, credentials, or local environment assumptions. Reuse established project configuration when possible.
- Add comments to explain non-obvious reasoning, constraints, and workarounds, not to restate what the code already says.
- Never invent APIs, test results, compiler output, or device behavior. Clearly label anything that remains unverified.

## Build and Test

- Inspect the relevant Makefile and available targets before running build commands; run commands from the correct component directory.
- Builds run in GitHub Actions: `.github/workflows/build-oiti.yml` (DEBUG, every push to `experiments`) and `.github/workflows/release-oiti.yml` (`FINALPACKAGE=1`, manual or `v*` tag). Claude does not build or release packages itself; off the phone it runs `tools/offline_check.sh` (see below). `TellusApp/Makefile` has no `clean` target: use `make package`. Do not build release packages on the Arch PC.
- Do not run `make install`, deploy a package to a phone, respring a device, or change device settings unless the user explicitly requests that action in the current conversation.
- A Theos tree with the iPhoneOS16.5 SDK exists on the Arch PC at `~/theos`, but the `theos` launcher was not found in `bin/`; verify the toolchain before relying on a local build. Packages are still built in GitHub Actions, not here. If validation cannot run, explain the specific limitation and perform appropriate static checks instead.
- After edits, inspect the final diff and check for accidental unrelated changes. Summarize what changed, what was tested, and any remaining risks.

## Off-device checks (v0.3.0 polish)

Where a Theos build is not available (a container, the chat), `tools/offline_check.sh` Logos-preprocesses every `OITI_FILES` source, syntax-compiles it for arm64 iOS 16 against a Theos SDK, checks that every OITI-owned symbol is defined, compiles the Settings bundle and runs `tools/check_ctor_path.py` and `tools/check_settings.py`. The setup is in the script's header. It is not a Theos build and not a device test: a clean compile has not always guaranteed runtime safety on this project (the v0.3.0 batch 1 bootloop compiled cleanly; that bug is fixed, but the lesson stands). `tools/guard_model.py` is a Python mirror of the respring-loop guard's logic (keep it in step with `OITI/Safety/OITISafety.xm`). Nothing on the launch path (the `%ctor`, `preferencesChanged()` and what they import) may call UIKit singletons, and the loop guard must run before `preferencesChanged()`; `tools/check_ctor_path.py` enforces both.

## Git and Branch Safety

- `main` is the stable branch. `experiments` is the development branch.
- Do not merge `experiments` into `main` unless the user and assistant have reviewed the intended changes and the user explicitly approves the merge.
- Prefer feature branches based on `experiments` for new development unless the user specifies another base. Verify the actual branch and target before acting; do not switch branches automatically.
- Never force-push, rewrite shared history, or run destructive operations such as `git reset --hard` or `git clean -fd` without explicit approval.
- Do not discard, overwrite, or silently stash the user's work. Do not stage everything with `git add -A`; stage only files that belong to the requested change.
- Do not commit or push unless the user requests that action. Before committing, inspect both the working diff and staged diff.

## GitHub Actions and Collaboration

- Use `gh` only after confirming the repository and relevant authentication/status when needed. Never expose tokens or other credentials.
- For issue comments, PR conversation comments, inline review comments, reviews, branch pushes, PR creation/retargeting, issue closure, and releases, show the intended action and exact public text first unless the user explicitly requested that specific action in the current conversation.
- Draft PR descriptions from the real diff and actual validation results. Clearly state untested areas; do not claim checks passed unless they were run and passed.
- Never merge a PR or publish a release without explicit approval. Never approve a PR on the user's behalf unless explicitly instructed.
- When reviewing a PR, prioritize concrete correctness, regression, compatibility, and lifecycle issues. Report findings by severity with file/line references where possible; do not invent issues to fill a report.

## Communication

- Be direct and stepwise. For terminal troubleshooting, lead with one main action at a time and explain risky commands before running them.
- Separate confirmed facts from hypotheses. If a build, device test, or GitHub action did not run, say so plainly.
- Do not make changes outside the requested scope just because they seem like improvements. Suggest follow-up work separately.

## Running commands (owner's Arch PC; ssh to the devices)

Claude runs directly on the owner's Arch PC (the session shell is bash; the owner's interactive shell is fish). The phone and the owner's Macs are reachable over Tailscale (`ssh iphone`, `ssh iphone-lan`, the Macs by their tailnet names). Run commands directly when they are safe and in scope; hand a command to the owner only when he must do it himself (passcodes, UI taps, physical actions) — then give complete, exact commands, one block at a time, never a summary of steps.

Lessons of 0.3.0 to 0.3.5 that still apply, whether Claude or the owner runs the command:
- No `<placeholders>` in a command handed to a human. In fish `<name>` is a redirect and creates an empty file (`-D` and `^{tree}` were committed that way). Use `set VAR (command)` and `$VAR`, or give the literal value.
- fish and zsh abort a command on a `*` that matches nothing (a collection command once printed nothing, not even its header). Quote patterns for git, use `find` on the PC, and run phone-side steps from a script with `sh` (`tools/browser_research.sh` is the pattern).
- After every push: `git rev-parse HEAD origin/experiments` must print the same hash twice (two commits once never left the PC and an old package was installed). Find the CI or release run by the commit's SHA (a loop with `gh run list --json databaseId,headSha`), never by "newest run". `gh` is authenticated on this PC. After installing: `dpkg -s com.wilburt.oiti | grep Version` (a DEBUG package ends in `+debug`) and the `START build` line of the log.
- Stage only the files the change belongs to; before committing, `git status --short` must list exactly those files.
- Releases: tag first, then `gh release create vX.Y.Z --verify-tag` (without it a missing tag is created on the default branch's newest commit); attach the tested artifact, not the rebuild the tag push starts; compare `git rev-parse <tested commit>^{tree}` with `origin/main^{tree}`. Recreate `experiments` only after the Release exists, from `main`, with `git switch main` first (git refuses to delete the branch you are on, and `git push -u origin experiments` pushes whatever the local branch holds).
- A switch or a log for an app must not live in the app's tmp folder (iOS may purge it); use its Library folder.
- After copying a script to the phone with `scp`, verify the new copy is there (`grep -c <a word that only the new version has>`); put every `level 1` and `disable` step before the first test of a research block.
- A package change after a tested release candidate (even one settings row) means the release workflow runs again and the new files are tested; say so, and run the short check.
- Be honest about what was not seen: say "I have not seen the output" instead of assuming a step worked.

