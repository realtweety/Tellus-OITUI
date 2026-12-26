# DESIGN — Settings export/import (0.5.0 feature 7)

**Status: PROPOSED — built after the flourishes and eggs (the approved order). Every builder decision is marked and vetoable; the owner is away.**

PLANS item 4.7: *"Back up and restore the whole configuration as a file; the format needs a schema version, value validation, defaults for missing keys and rejection of malformed input. The owner explicitly does not want presets (closed in IDEAS.md)."* — one export, one import; no named configurations.

## 1. Scope: what "the whole configuration" is

**Insula's configuration = the `com.wilburt.oiti.prefs` domain, in full.** OITS (the status-bar side, `com.wilburt.oits.prefs`) is a separate component and stays out — it can be added later as its own decision if the owner wants it. **Two keys are excluded as state, not configuration:** `IslandStartupHelloLastPlayedAt` (the cooldown timestamp) and `PresetPositionsMigrated` (the one-time migration marker). Import treats those two as *preserve-if-missing* (the only exception to full-restore semantics) — resetting the migration marker would re-run the migration, and resetting the timestamp would let the Hello play again immediately; neither is a setting.

## 2. The format

JSON, human-readable and diffable, with a schema version:

```json
{
  "schemaVersion": 1,
  "exportedAt": "2026-12-26T04:00:00Z",
  "exportedBy": { "tellus": "0.2.0", "insula": "0.5.0" },
  "settings": { "<key>": <value>, ... }
}
```

- `schemaVersion` 1 is the only known version. A higher version ⇒ **reject the whole file** with a clear message ("this backup was made by a newer Insula/Tellus") — importing a newer schema into older code is where silent misunderstandings live.
- Unknown-but-well-formed keys inside `settings` (from a newer Insula) **pass through** untouched (future-proofing), with a level-1 note of how many were passed through.

## 3. Export

- Collect every key of the domain (minus the two state keys), serialize to the JSON above.
- Hand the file to the iOS **share sheet** (`ShareLink`) — the owner saves it to Files, AirDrops it, or sends it wherever; no custom file handling, no permissions. The file is named **`insula-settings.json`** (the owner's name, 26 Dec 2026). **Decision reversal, 26 Dec 2026:** the first build used the native **file exporter** (one API, a consistent filename, save-to-Files with sharing from there for AirDrop), and the owner hit *"You don't have permission to save the file 'Insula-Settings-Backup.json' in the folder 'tmp'"* — the save panel's permission wall. The export now writes the file to the app's own temporary directory (which it can always write) and hands that URL to `ShareLink`; the share extensions (Save to Files, AirDrop, Mail, ...) each handle their own save permissions, so the wall is bypassed entirely. This is the share-sheet option this design originally proposed. `BackupSettingsView.prepareExportFile()` builds the file; the page shows the `ShareLink` as soon as the file exists.
- **No root-helper involvement** — Tellus is `no-sandbox`, and the share sheet needs nothing beyond what the app already has. The helper's security boundary is untouched (the standing rule).
- Tellus placement: a dedicated **Backup** page in the Tellus root (the utility is first-class; hiding it in Extras would undersell it) — one NavigationLink, one new Swift file, the pbxproj entry (the proven pattern). Builder decision; the owner can relocate it.

## 4. Import — validation, in two tiers

**Tier 1 — the file (reject the whole import):** not valid JSON; not an object; `settings` missing or not an object; `schemaVersion` missing, not a number, or greater than 1. Each rejection names its reason on the page.

**Tier 2 — each value (repair, don't reject):** every known key is validated against the same rules `preferencesChanged` applies — types, the position clamps, quiet-hours 0–1439, the variant names, the suppressed-apps array of strings, style 0/1 — an invalid value falls back to **that key's default**, and the page reports how many values were reset ("3 values were reset to defaults"). The import writes the repaired set, then posts the existing PrefsChanged notification, so Insula picks everything up live (the same path every Tellus write takes). Keys missing from the backup take their code defaults — **full-restore semantics: the file is the source of truth** — except the two preserved state keys (section 1).

The validation rules live in one table in the new Swift file, mirroring `OITIPreferences.xm` — when a setting's rules change there, the table changes with it (noted in both files' comments so the pair doesn't drift silently).

## 5. Acceptance (the device check)

- **Round trip**: export, then import the same file ⇒ the domain diff is empty (the two state keys excepted by design).
- **Malformed**: a truncated/non-JSON file ⇒ the rejection message, the domain untouched.
- **Missing keys**: a file with half the keys ⇒ the missing ones take defaults, the page reports it, the domain matches.
- **Invalid values**: a file with a nonsense quiet-hours end (99999) ⇒ that key takes its default and the report says so; the rest imports.
- **Remote verification**: the domain is readable over ssh before and after — the owner's import (a few minutes of finger work: export to Files, import back) is the check; everything around it (the domain diff, the log) is read remotely. This is a **finger-list** feature: the file picker and share sheet are UI.
- **The owner's eyes**: the Backup page's look and the wording of its messages.

## 6. Way back

Additive: one Tellus page, one Swift file, one pbxproj entry. **Insula's code is untouched** — import writes the same domain through the same PrefsChanged path every Tellus write uses, and `preferencesChanged` validates everything it receives exactly as before. Removing the page removes the feature.
