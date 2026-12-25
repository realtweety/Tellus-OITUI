// OITIFocusProbe.xm -- the Focus/DND detection spike (0.5.0 feature 2, DESIGN-Focus-Aware-Rules.md section 3).
//
// LOG ONLY, like the rest of Diagnostics: nothing here is presented, dropped, asserted or changed -- it only
// answers, on the real phone, WHICH Focus signal a rule can trust. Installed only at DiagnosticsLevel >= 1 (a
// normal install runs none of it), never in safe mode. The questions it answers:
//
//   NOTIFY   do the candidate change signals fire on a real iOS 16 Focus toggle? The four Darwin names from
//            the community research (com.apple.donotdisturb.enabled,
//            com.apple.notificationcenter.dnd.state.changed, com.apple.focus.assertion.state.changed,
//            com.apple.focus.status.changed). Every arrival is logged with its name. (The distributed-center
//            names -- _NSDoNotDisturbEnabled/DisabledNotification -- are macOS-only: the iOS SDK does not
//            declare CFNotificationCenterGetDistributedCenter, which the first spike build proved at compile
//            time; on iOS the Darwin bus is the cross-process channel.)
//   STATE    is -[DNDState isActive] (the hook Shake2Toggle proved exists) called in SpringBoard, how often, and
//            with what value? The hook caches the latest value; the log is rate-limited (the first 20 calls, then
//            every 100th) so a chatty caller cannot flood the log, and every call is counted.
//   SWEEP    which Focus classes exist on this build, and which of their methods mention activ/focus/dnd/disturb/
//            mode/state/assert? Pure enumeration (class_copyMethodList) -- the spike calls NO private method of
//            uncertain shape, so it cannot springboard the phone into safe mode. Run once a few seconds after
//            launch and on demand: touch /tmp/OITIFocusProbe.trigger (the level-1 poller in OITIDumpTriggers.xm).
//
// The test script (the owner's part, ~30 s): with DiagnosticsLevel 1, toggle Focus on (Control Center), wait
// ~3 s, off, wait ~3 s, on again, off; then touch the trigger file (or the watcher does it remotely) and read
// the FOCUS-tagged log. What fires decides the detection mechanism of the real feature (section 3 of the design).
//
// .xm for the same linkage reason as the rules file: it is called from .xm files (Tweak.xm, OITIDumpTriggers.xm).

#import <objc/message.h>
#import <objc/runtime.h>

#import "Shared/OITIShared.h"
#import "Diagnostics/OITIDiagnostics.h"

// ---- STATE: the -[DNDState isActive] hook ---------------------------------------------------------------

static BOOL sFocusProbeHookInstalled = NO;
static BOOL sFocusProbeLastActive = NO;
static CFAbsoluteTime sFocusProbeLastSeen = 0;
static NSUInteger sFocusProbeCallCount = 0;

static void OITIFocusProbeInstallDNDStateHook(void) {
    Class cls = NSClassFromString(@"DNDState");
    SEL selector = NSSelectorFromString(@"isActive");
    Method method = cls ? class_getInstanceMethod(cls, selector) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    // The encoding check the rules tracker uses: install only on the exact shape this build can forward, so a
    // different shape is left untouched. -[DNDState isActive] is a BOOL back with no arguments: "c16@0:8" on
    // x86_64/32-bit runtimes and "B16@0:8" on arm64, where BOOL is C's bool -- the first spike build proved
    // the arm64 spelling the hard way (the sweep listed isActive as B16@0:8 while the hook sat uninstalled).
    if (!encoding || (strcmp(encoding, "c16@0:8") != 0 && strcmp(encoding, "B16@0:8") != 0)) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"STATE hook NOT installed: DNDState=%d isActive=%d encoding=%s",
         cls != NULL, method != NULL, encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = imp_implementationWithBlock(^BOOL(id receiver) {
        BOOL active = ((BOOL (*)(id, SEL))original)(receiver, selector);
        @try {
            sFocusProbeHookInstalled = YES;
            sFocusProbeLastActive = active;
            sFocusProbeLastSeen = CFAbsoluteTimeGetCurrent();
            sFocusProbeCallCount++;
            if (sFocusProbeCallCount <= 20 || sFocusProbeCallCount % 100 == 0) {
                [sLog logLevel:1 tag:@"FOCUS" format:@"STATE: -[DNDState isActive] -> %d (call #%lu)",
                 active, (unsigned long)sFocusProbeCallCount];
            }
        } @catch (NSException *exception) {
            // The hook must never break the caller (the research code's rule).
        }
        return active;
    });
    class_replaceMethod(cls, selector, replacement, encoding);
    [sLog logLevel:1 tag:@"FOCUS" format:@"STATE hook installed (-[DNDState isActive]; logged: first 20 calls, then every 100th)"];
}

// ---- NOTIFY: the Darwin observers log through OITCore's helper (see Install below) --------------------------

// ---- SWEEP: what exists on this build ----------------------------------------------------------------------

// The method-name needles a Focus query is likely to contain (lowercased, substring match).
static NSArray<NSString *> *OITIFocusProbeNeedles(void) {
    static NSArray *needles = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        needles = @[ @"activ", @"focus", @"dnd", @"disturb", @"mode", @"state", @"assert" ];
    });
    return needles;
}

static void OITIFocusProbeLogMethodMatches(NSString *className, NSString *when, Method *methods,
                                           unsigned int count, NSString *kind) {
    NSMutableArray<NSString *> *hits = [NSMutableArray array];
    for (unsigned int i = 0; i < count; i++) {
        NSString *methodName = NSStringFromSelector(method_getName(methods[i]));
        NSString *lower = [methodName lowercaseString];
        for (NSString *needle in OITIFocusProbeNeedles()) {
            if ([lower containsString:needle]) {
                if (hits.count < 25) {
                    [hits addObject:[NSString stringWithFormat:@"%@ (%s)", methodName, method_getTypeEncoding(methods[i])]];
                } else if (hits.count == 25) {
                    [hits addObject:@"... (more; re-run with a narrower needle set if needed)"];
                }
                break;
            }
        }
    }
    [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): %@ %@ methods: %u total, %lu matching: %@",
     when, className, kind, count, (unsigned long)hits.count, hits.count ? [hits componentsJoinedByString:@", "] : @"(none)"];
}

// dumpAllClassMethods: log every class method unfiltered -- the constructors the implementation increment
// needs to see (serviceForClientIdentifier:, sharedActivityManager) do not match the filtered needles.
static void OITIFocusProbeSweepClass(NSString *className, NSString *when, BOOL dumpAllClassMethods) {
    Class cls = NSClassFromString(className);
    if (!cls) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): %@ -- class absent", when, className];
        return;
    }
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);   // instance methods
    if (methods) {
        OITIFocusProbeLogMethodMatches(className, when, methods, count, @"instance");
        free(methods);
    }
    Class meta = object_getClass(cls);                     // class methods
    methods = meta ? class_copyMethodList(meta, &count) : NULL;
    if (methods) {
        if (dumpAllClassMethods) {
            NSMutableArray<NSString *> *all = [NSMutableArray array];
            for (unsigned int i = 0; i < count; i++) [all addObject:NSStringFromSelector(method_getName(methods[i]))];
            [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): %@ class methods (all): %@", when, className, [all componentsJoinedByString:@", "]];
        } else {
            OITIFocusProbeLogMethodMatches(className, when, methods, count, @"class");
        }
        free(methods);
    }
}

void OITIFocusProbeRunSweep(NSString *when) {
    @try {
        NSString *hookState = sFocusProbeHookInstalled ? @"installed" : @"ABSENT";
        NSString *age = sFocusProbeLastSeen > 0
            ? [NSString stringWithFormat:@"%.1f s ago", CFAbsoluteTimeGetCurrent() - sFocusProbeLastSeen]
            : @"never called";
        [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): DNDState hook %@; last isActive -> %d (%@); calls: %lu",
         when, hookState, sFocusProbeLastActive, age, (unsigned long)sFocusProbeCallCount];
        for (NSString *className in @[ @"DNDState", @"DNDModeAssertionService", @"DNDModeSelectionService",
                                       @"DNDSRemoteServiceProvider", @"FCActivityManager", @"FBActivitySettingsDataSource" ]) {
            // The two service classes get their class methods dumped whole: their constructors do not match
            // the filtered needles (the launch sweep showed 0 matching class methods for both).
            BOOL dumpAll = [className isEqualToString:@"DNDModeAssertionService"] || [className isEqualToString:@"FCActivityManager"];
            OITIFocusProbeSweepClass(className, when, dumpAll);
        }
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): raised %@ (never fatal)", when, exception.name];
    }
}

// ---- Install ------------------------------------------------------------------------------------------------

void OITIFocusProbeInstall(void) {
    @try {
        // The Darwin observers, through the project's own helper (OITCore's OITNotifications.m). The distributed
        // center is not an option on iOS: the SDK does not declare it (see the header comment).
        for (NSString *name in @[ @"com.apple.donotdisturb.enabled",
                                  @"com.apple.notificationcenter.dnd.state.changed",
                                  @"com.apple.focus.assertion.state.changed",
                                  @"com.apple.focus.status.changed" ]) {
            OITObserveDarwinNotification(name, ^{
                [sLog logLevel:1 tag:@"FOCUS" format:@"NOTIFY (darwin): %@ arrived", name];
            });
        }
        OITIFocusProbeInstallDNDStateHook();
        // The sweep a few seconds after launch (the research code's pattern), so the log already has the class
        // inventory before the owner toggles anything.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            OITIFocusProbeRunSweep(@"launch+3s");
        });
        [sLog logLevel:1 tag:@"FOCUS" format:@"focus probe installed (4 darwin observers; DNDState hook; sweep on touch /tmp/OITIFocusProbe.trigger)"];
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"focus probe install raised %@ (never fatal)", exception.name];
    }
}
