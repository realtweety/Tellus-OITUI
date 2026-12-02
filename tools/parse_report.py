#!/usr/bin/env python3
"""Summarise a pasted Insula "Copy Report" (Settings > Insula > Diagnostics) for tester reports.

Reads the report text from a file or from standard input and prints only what the report says: the machine, iOS
build and jailbreak layout, the Insula version and Log Detail, the hook-install lines, the notice and card lines,
and any SAFE, GUARD or RECOVERY line. It cuts everything else. It does not decide whether a phone works, does not
estimate any offset and does not suggest a device-table row; a person does that (DEVICES.md, "Adding a row").
Anything the report does not contain is printed as "not in the report", never guessed.

The report format is the one built by OITI/OITIPrefs/OITIReport.m and OITIReportText.h. The short report keeps the
hook-install and notice lines only inside its last 120 log lines, so a tester should copy it right after the test.

Usage:
    python3 tools/parse_report.py ~/Downloads/report.txt
    wl-paste | python3 tools/parse_report.py             (Wayland clipboard; X11: xclip -o -selection clipboard | ...)
    python3 tools/parse_report.py --settings report.txt  (also lists every stored setting)

Exit status: 0 the report was read, 2 the text is not an Insula report, 1 bad usage.
"""
import re
import sys
from collections import Counter

MAX_SHOWN = 200   # characters per printed line
RECENT = 6        # how many of the newest lines of a kind are printed

HEADER_RX = re.compile(r"^Insula diagnostics report \((\w+)\)")
SECTION_RX = re.compile(r"^== (.*?) ==\s*$")
TAG_RX = re.compile(r"\[([A-Z][A-Z0-9_]*)\]")
LOG_TIME_RX = re.compile(r"^\s*(\d\d-\d\d \d\d:\d\d:\d\d\.\d+)")


def clip(text, limit=MAX_SHOWN):
    text = " ".join(text.split())
    return text if len(text) <= limit else text[: limit - 3] + "..."


def read_input(args):
    paths = [a for a in args if not a.startswith("--")]
    if len(paths) > 1:
        sys.exit(__doc__)
    if paths and paths[0] != "-":
        with open(paths[0], "rb") as handle:
            raw = handle.read()
    else:
        raw = sys.stdin.buffer.read()
    text = raw.decode("utf-8", errors="replace").lstrip("\ufeff")
    return text.replace("\r\n", "\n").replace("\r", "\n")


def split_sections(lines):
    """[(heading, [lines])]; the heading of the part before the first section is ''. Report headings start at column 0."""
    sections = [("", [])]
    for line in lines:
        m = SECTION_RX.match(line)
        if m:
            sections.append((m.group(1), []))
        else:
            sections[-1][1].append(line)
    return sections


def find_section(sections, prefix):
    for heading, body in sections:
        if heading.startswith(prefix):
            return body
    return None


def value_after(body, label):
    """The text after 'Label: ' on the first line that starts with the label, or None."""
    if body is None:
        return None
    for line in body:
        if line.startswith(label):
            return line[len(label):].strip()
    return None


def parse_log_line(line):
    m = TAG_RX.search(line)
    if not m:
        return None
    time_m = LOG_TIME_RX.match(line)
    return {"time": time_m.group(1) if time_m else "", "tag": m.group(1), "msg": line[m.end():].strip(), "raw": line.strip()}


def main():
    args = sys.argv[1:]
    show_settings = "--settings" in args
    args = [a for a in args if a != "--settings"]
    if any(a.startswith("--") for a in args):
        sys.exit(__doc__)
    text = read_input(args)
    lines = text.split("\n")

    header = None
    for line in lines[:10]:
        header = HEADER_RX.match(line.strip())
        if header:
            break
    if not header:
        print("This does not look like an Insula Copy Report (no 'Insula diagnostics report (...)' line at the top).")
        print("Paste the whole report, from its first line. Nothing was parsed.")
        return 2

    kind = header.group(1)
    sections = split_sections(lines)
    warnings = []

    created = next((l.split(":", 1)[1].strip() for l in lines[:10] if l.startswith("Created:")), None)

    device = find_section(sections, "Device")
    env = find_section(sections, "Environment checks")
    insula = find_section(sections, "Insula")
    settings = find_section(sections, "Settings")
    log_sections = [(h, b) for h, b in sections if h.startswith("Log:")]

    machine = value_after(device, "Machine:")
    ios = value_after(device, "iOS:")
    screen = value_after(device, "Screen:")
    path_line = next((l for l in (device or []) if "path" in l.split(":", 1)[0] and ":" in l), None)

    print("== Report ==")
    print(f"kind                : {kind}   created: {created or 'not in the report'}")
    print(f"machine             : {machine or 'not in the report'}")
    print(f"iOS                 : {ios or 'not in the report'}")
    print(f"screen              : {screen or 'not in the report'}")
    if path_line:
        print(f"layout path         : {clip(path_line.split(':', 1)[1])}")

    # ---- environment checks -------------------------------------------------------------------------------------
    print("\n== Environment checks ==")
    if env is None:
        print("not in the report")
    else:
        for line in env:
            if not line.strip():
                continue
            print(clip(line))
            if "MISSING" in line:
                warnings.append("An environment check says MISSING: " + clip(line, 120))
            if "outside what Insula is built and tested for" in line:
                warnings.append("iOS is not 16 (Insula is built and tested for iOS 16).")
            if line.startswith("Jailbreak layout") and "not recognized" in line:
                warnings.append("The jailbreak layout was not recognized from the path.")
            if line.startswith("Jailbreak layout") and "roothide" in line:
                warnings.append("Layout looks like roothide; Insula is built for rootless.")

    # ---- Insula -------------------------------------------------------------------------------------------------
    print("\n== Insula ==")
    version = next((l.strip() for l in (insula or []) if l.startswith("Insula (OITI) version")), None)
    session = value_after(insula, "Latest SpringBoard session start in the log:")
    detail = value_after(insula, "Log Detail (DiagnosticsLevel):")
    gestalt = next((l.strip() for l in (insula or []) if l.startswith("MobileGestalt cache:")), None)
    provider = value_after(insula, "Native status bar provider record:")
    print(f"version             : {version or 'not in the report'}")
    print(f"session start       : {clip(session) if session else 'not in the report'}")
    print(f"log detail          : {detail or 'not in the report'}")
    print(f"gestalt             : {gestalt or 'not in the report'}")
    print(f"native provider     : {clip(provider, 160) if provider else 'not in the report'}")
    if session and session.startswith("none found"):
        warnings.append("No SpringBoard session line in the log: the tweak may not have loaded, or the log was empty.")
    if detail and detail.startswith("0"):
        warnings.append("Log Detail is 0 (Normal): notice, card and tap lines are written only at Detailed (1).")
    build = None
    if session:
        bm = re.search(r"build=(\S+)", session)
        build = bm.group(1) if bm else None

    # ---- settings -----------------------------------------------------------------------------------------------
    print("\n== Settings ==")
    stored = [l for l in (settings or []) if " = " in l]
    if settings is None:
        print("not in the report")
    elif not stored:
        print("no stored settings (every setting is at its default)")
    else:
        print(f"{len(stored)} stored values (a setting not listed is at its default); run with --settings to list them")
        if show_settings:
            for line in stored:
                print("  " + clip(line))

    # ---- log ----------------------------------------------------------------------------------------------------
    tweak_log = log_sections[0][1] if log_sections else []
    settings_log = log_sections[1][1] if len(log_sections) > 1 else []
    parsed = [p for p in (parse_log_line(l) for l in tweak_log) if p]
    prefs_parsed = [p for p in (parse_log_line(l) for l in settings_log) if p]
    log_head = log_sections[0][0] if log_sections else ""

    print("\n== Tweak log ==")
    if not log_sections:
        print("no log section in the report")
    else:
        print(clip(log_head, 160))
        for l in tweak_log:
            if l.startswith("-- ") and l.rstrip().endswith("--"):
                print("  " + clip(l))
        if "could not be read" in "\n".join(tweak_log) or "not readable" in log_head:
            warnings.append("The tweak log could not be read, so no hook or notice lines are available.")
        counts = Counter(p["tag"] for p in parsed)
        print("lines per tag       : " + (", ".join(f"{t} {n}" for t, n in counts.most_common()) or "none"))
        times = [p["time"] for p in parsed if p["time"]]
        if times:
            print(f"log time range      : {times[0]} to {times[-1]} (month-day, as in the log)")

    # ---- hooks --------------------------------------------------------------------------------------------------
    print("\n== Hook install lines ==")
    hook_patterns = [
        ("banner hook", "NOTIF", re.compile(r"banner hook (installed|NOT installed)")),
        ("promotion guard", "ELEMENT", re.compile(r"promotion guard (installed|NOT installed)")),
    ]
    any_hook = False
    for label, tag, rx in hook_patterns:
        found = [p for p in parsed if p["tag"] == tag and rx.search(p["msg"])]
        if found:
            any_hook = True
            for p in found[-2:]:
                print(f"{label:16}: {clip(p['raw'], 190)}")
                if "NOT installed" in p["msg"]:
                    warnings.append(f"The {label} reports NOT installed: " + clip(p["msg"], 120))
        else:
            print(f"{label:16}: not in the report")
    if not any_hook and parsed:
        warnings.append("No hook-install line is in the report. The short report keeps only the last 120 log lines, so "
                        "a late copy can lose them (or the tweak did not run); ask for the report right after a respring and one test.")

    # ---- notices ------------------------------------------------------------------------------------------------
    print("\n== Notices ==")
    requests = [p for p in parsed if p["tag"] == "NOTIF" and p["msg"].startswith("banner request")]
    registered = [p for p in parsed if p["tag"] == "ELEMENT" and p["msg"].startswith("registered ")]
    removed = [p for p in parsed if p["tag"] == "ELEMENT" and p["msg"].startswith("STACK removed")]
    print(f"banner requests     : {len(requests)}")
    bundles = Counter()
    for p in requests:
        bm = re.search(r"bundle=(\S+)", p["msg"])
        bundles[bm.group(1) if bm else "(no bundle)"] += 1
    if bundles:
        print("  by bundle         : " + ", ".join(f"{b} x{n}" for b, n in bundles.most_common()))
    print(f"elements registered : {len(registered)}")
    reasons = Counter()
    for p in removed:
        rm = re.search(r"reason=(\S+)", p["msg"])
        reasons[rm.group(1) if rm else "(no reason)"] += 1
    print(f"stack removals      : {len(removed)}" + (" (" + ", ".join(f"{r} x{n}" for r, n in reasons.most_common()) + ")" if reasons else ""))
    for p in registered[-RECENT:]:
        print("  registered        : " + clip(p["time"] + " " + p["msg"], 180))
    for p in removed[-RECENT:]:
        print("  removed           : " + clip(p["time"] + " " + p["msg"], 180))
    if not (requests or registered or removed):
        print("no notice lines in the report (needs Log Detail Detailed and a notification inside the last log lines)")

    # ---- cards --------------------------------------------------------------------------------------------------
    print("\n== Stack cards (STACKCARDS) ==")
    cards = [p for p in parsed if p["tag"] == "STACKCARDS"]
    kinds = [("cards placement", "placement"), ("cards shown", "shown"), ("cards hidden", "hidden"),
             ("island rectangle rejected", "rectangle rejected"), ("window created", "window created")]
    if not cards:
        print("no STACKCARDS lines in the report")
    for prefix, name in kinds:
        subset = [p for p in cards if p["msg"].startswith(prefix)]
        if subset:
            print(f"{name:18}: {len(subset)} line(s); newest: {clip(subset[-1]['time'] + ' ' + subset[-1]['msg'], 170)}")
    if any(p["msg"].startswith("island rectangle rejected") for p in cards):
        warnings.append("STACKCARDS 'island rectangle rejected' is present: the cards stayed hidden on this phone (read that line).")

    # ---- safety -------------------------------------------------------------------------------------------------
    print("\n== Safe mode, guard, recovery, position ==")
    safety = [p for p in parsed if p["tag"] in ("SAFE", "GUARD")
              or (p["tag"] == "ELEMENT" and (p["msg"].startswith("GUARD") or p["msg"].startswith("RECOVERY")))]
    frames = [p for p in parsed if p["tag"] == "ISLANDFRAME"]
    if not safety:
        print("no SAFE, GUARD or RECOVERY lines")
    for p in safety[:RECENT * 2]:
        print("  " + clip(p["time"] + " [" + p["tag"] + "] " + p["msg"], 190))
    if len(safety) > RECENT * 2:
        print(f"  ... {len(safety) - RECENT * 2} more")
    if safety:
        warnings.append(f"{len(safety)} SAFE/GUARD/RECOVERY line(s) in the log: read them above before anything else.")
    print(f"ISLANDFRAME lines   : {len(frames)}" + (f"; newest: {clip(frames[-1]['time'] + ' ' + frames[-1]['msg'], 150)}" if frames else ""))

    if prefs_parsed:
        problems = [p for p in prefs_parsed if re.search(r"fail|error|cannot|could not", p["msg"], re.I)]
        print(f"\nSettings-app log    : {len(prefs_parsed)} tagged line(s), {len(problems)} that mention a failure")
        for p in problems[-3:]:
            print("  " + clip(p["raw"], 190))

    # ---- report-level problems ----------------------------------------------------------------------------------
    if "[cut:" in text or "[cut: the report is longer" in text:
        warnings.append("The report says it was cut ('[cut: ...]'): it is longer than a GitHub comment; ask for Share Full Report.")
    if machine and "not in Insula's device table" in machine:
        warnings.append("The machine is not in Insula's device table (no entry; see DEVICES.md).")
    if tweak_log and tweak_log[0].strip().startswith("(the log could not be read)"):
        warnings.append("The tweak log could not be read.")

    # ---- warnings and facts line --------------------------------------------------------------------------------
    print("\n== Things to look at ==")
    if warnings:
        seen = set()
        for w in warnings:
            if w not in seen:
                seen.add(w)
                print("- " + w)
    else:
        print("nothing flagged by this parser (that is not a statement that the phone works)")

    print("\n== Facts for DEVICES.md (copy by hand; no offsets are measured here) ==")
    layout = next((l.split(":", 1)[1].strip() for l in (env or []) if l.startswith("Jailbreak layout")), None)
    layout_short = (layout or "layout not in the report").split(" (")[0].split(":")[-1].strip() if layout else "layout not in the report"
    print(f"{machine or '?'} | {ios or '?'} | {version or 'Insula version not in the report'} | build {build or '?'} | {layout_short} | log detail {detail.split(' ')[0] if detail else '?'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
