#!/usr/bin/env python3
"""Checks tools/parse_report.py on the PC (no device, no Theos): python3 tools/parse_report_test.py

The reports below are SYNTHETIC. They follow the layout that OITI/OITIPrefs/OITIReport.m writes, but every value is
invented for the test (the phone, the bundles, the times). They are not a record of any real device. A real tester
report is still the real test of the parser; when one arrives, run the parser on it and fix what it gets wrong.
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PARSER = os.path.join(HERE, "parse_report.py")

GOOD = """Insula diagnostics report (short)
Created: 2026-12-02T10:00:00Z

== Device ==
Machine: iPhone15,2 (iPhone 14 Pro)
iOS: Version 16.7.10 (Build 20H350)
Screen: nativeBounds {{0, 0}, {1179, 2556}}, scale 3.00
Settings bundle path (shows the jailbreak layout): /private/preboot/ABC/dopamine-XYZ/procursus/Library/PreferenceBundles/OITIPrefs.bundle

== Environment checks ==
iOS 16.7.10: the iOS version Insula is built and tested for (16)
Jailbreak layout, guessed from the path above: rootless (/var/jb, or its real path under /private/preboot) (Insula is built for rootless)
UIKit class _UIStatusBarVisualProvider_iOS: present
+visualProviderSubclassForScreen:visualProviderInfo: (the method the status bar fix hooks): present
Status bar provider classes on this phone (2 shown): _UIStatusBarVisualProvider_Split58, _UIStatusBarVisualProvider_iPad
UIStatusBarVisualProviderClassName override in com.apple.UIKit: none

== Insula ==
Insula (OITI) version 0.4.3-1
Latest SpringBoard session start in the log: 12-02 09:58:01.100 +0.001 #1 M t0 [SESSION] START build=OITI-0.4.3 pid=500 proc=SpringBoard
Log Detail (DiagnosticsLevel): 1 (0 = Normal, 1 = Detailed)
MobileGestalt cache: ArtworkDeviceSubType is not set (no Island spoof stored)
Native status bar provider record: none

== Settings (stored values; a setting that is not listed is at its default) ==
DiagnosticsLevel = 1
IslandNotificationsStyle = 2

== Log: /tmp/OITIDebug.log: 5000 bytes, modified 2026-12-02 10:00:00 +0000 ==
-- key lines (SESSION, SAFE, GUARD, STATUSBAR, GESTALT) before the last lines: 1 --
12-02 09:58:01.100 +0.001 #1 M t0 [SESSION] START build=OITI-0.4.3 pid=500 proc=SpringBoard
-- last 6 lines of the log --
12-02 09:58:01.200 +0.1 #2 M t0 [NOTIF] banner hook installed on -[SBNotificationBannerDestination postNotificationRequest:] (encoding v24@0:8@16)
12-02 09:58:01.210 +0.1 #3 M t0 [ELEMENT] promotion guard installed on -[SAUISystemApertureManager _reevaluatePromotedElements]
12-02 09:59:10.000 +9.0 #4 M t0 [NOTIF] banner request r1 bundle=com.example.chat app=Chat title=(removed from the report) message=(removed from the report) (feature on)
12-02 09:59:10.050 +9.0 #5 M t0 [ELEMENT] registered id1 (notification) registrar=a registration=b duration=4.0s
12-02 09:59:10.900 +9.9 #6 M t0 [STACKCARDS] cards placement: island={{100, 10}, {200, 40}} first card=x last card=y
12-02 09:59:14.100 +13 #7 M t0 [ELEMENT] STACK removed id1 reason=expired remaining=0

== Log: /tmp/OITIPrefsDebug.log: 0 bytes, modified 2026-12-02 10:00:00 +0000 ==
"""

BAD_LOG = GOOD.replace("Log Detail (DiagnosticsLevel): 1", "Log Detail (DiagnosticsLevel): 0") \
    .replace("[NOTIF] banner hook installed on -[SBNotificationBannerDestination postNotificationRequest:] (encoding v24@0:8@16)",
             "[NOTIF] banner hook NOT installed: no postNotificationRequest* method with a supported shape. Candidates follow.") \
    .replace("[ELEMENT] promotion guard installed on", "[SAFE] safe mode on; promotion guard NOT installed? see") \
    .replace("Jailbreak layout, guessed from the path above: rootless (/var/jb, or its real path under /private/preboot) (Insula is built for rootless)",
             "Jailbreak layout, guessed from the path above: not recognized (Insula is built for rootless)") \
    .replace("iOS 16.7.10: the iOS version Insula is built and tested for (16)",
             "iOS 15.8.0: outside what Insula is built and tested for (iOS 16): some features may not work")

NO_HOOKS = "\n".join(l for l in GOOD.splitlines() if "hook installed" not in l and "promotion guard installed" not in l) + "\n"

failures = 0
checks = 0


def run(text, *args):
    return subprocess.run([sys.executable, PARSER, *args], input=text.encode(), capture_output=True)


def check(condition, what):
    global failures, checks
    checks += 1
    if not condition:
        failures += 1
        print("FAIL  " + what)


r = run(GOOD)
out = r.stdout.decode()
check(r.returncode == 0, "good report: exit 0")
check("iPhone15,2 (iPhone 14 Pro)" in out and "Version 16.7.10 (Build 20H350)" in out, "machine and iOS are printed")
check("banner hook" in out and "banner hook installed on" in out and "promotion guard installed on" in out, "both hook lines are printed")
check("banner requests     : 1" in out and "com.example.chat x1" in out, "one banner request, by bundle")
check("elements registered : 1" in out and "expired x1" in out, "registered element and removal reason")
check("placement" in out and "no SAFE, GUARD or RECOVERY lines" in out, "card placement line and no safety lines")
check("nothing flagged" in out, "a clean report flags nothing")
check("iPhone15,2 (iPhone 14 Pro) | Version 16.7.10 (Build 20H350) | Insula (OITI) version 0.4.3-1 | build OITI-0.4.3 | rootless | log detail 1" in out,
      "facts line for DEVICES.md")
check("Anna" not in out and "message=" not in out, "no notification text is printed")
check("IslandNotificationsStyle" not in out, "settings are not listed without --settings")

r = run(GOOD, "--settings")
check("IslandNotificationsStyle = 2" in r.stdout.decode(), "--settings lists the stored values")

r = run(GOOD.replace("\n", "\r\n"))
check(r.returncode == 0 and "banner requests     : 1" in r.stdout.decode(), "CRLF line ends (Windows clipboard) work")

r = run("\ufeff" + GOOD)
check(r.returncode == 0 and "iPhone15,2" in r.stdout.decode(), "a byte order mark is ignored")

r = run(BAD_LOG)
out = r.stdout.decode()
check(r.returncode == 0, "bad report: exit 0")
check("banner hook reports NOT installed" in out, "NOT installed banner hook is flagged")
check("1 SAFE/GUARD/RECOVERY line(s)" in out, "a SAFE line is flagged")
check("Log Detail is 0" in out, "Log Detail 0 is flagged")
check("jailbreak layout was not recognized" in out, "unrecognized layout is flagged")
check("iOS is not 16" in out, "iOS other than 16 is flagged")

r = run(NO_HOOKS)
out = r.stdout.decode()
check("No hook-install line is in the report" in out and "not in the report" in out, "missing hook lines are reported, not guessed")

r = run("hello world\n")
check(r.returncode == 2 and "does not look like an Insula Copy Report" in r.stdout.decode(), "a non-report exits 2")

r = run("")
check(r.returncode == 2, "empty input exits 2")

r = run(GOOD, "--nonsense")
check(r.returncode != 0, "an unknown option is refused")

print(f"{checks - failures}/{checks} checks passed")
sys.exit(1 if failures else 0)
