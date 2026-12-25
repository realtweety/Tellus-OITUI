// OITIFocusProbe.xm -- the Focus/DND detection spike (0.5.0 feature 2, DESIGN-Focus-Aware-Rules.md section 3).
//
// LOG ONLY, like the rest of Diagnostics: nothing here is presented, dropped, asserted or changed -- it only
// answers, on the real phone, WHICH Focus signal a rule can trust. Installed only at DiagnosticsLevel >= 1 (a
// normal install runs none of it), never in safe mode. The questions it answers:
//
//   NOTIFY   do the candidate change signals fire on a real iOS 16 Focus toggle? Two distributed-center names
//            (_NSDoNotDisturbEnabledNotification / _NSDoNotDisturbDisabledNotification, the bus Control Center
//            and the macOS Focus tooling use) and four Darwin names (com.apple.donotdisturb.enabled,
//            com.apple.notificationcenter.dnd.state.changed, com.apple.focus.assertion.state.changed,
//            com.apple.focus.status.changed). Every arrival is logged with its bus and name.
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
    // The encoding check the rules tracker uses: install only on the exact shape this build can forward
    // (-[DNDState isActive] is "c16@0:8": BOOL back, no arguments), so a different shape is left untouched.
    if (!encoding || strcmp(encoding, "c16@0:8") != 0) {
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

// ---- NOTIFY: the distributed-center callback (a C function, so the name comes in as an argument) ----------

static void OITIFocusProbeDistributedCallback(CFNotificationCenterRef center, void *observer,
                                              CFNotificationName name, const void *object, CFDictionaryRef userInfo) {
    @try {
        [sLog logLevel:1 tag:@"FOCUS" format:@"NOTIFY (distributed): %@ arrived", (__bridge NSString *)name];
    } @catch (NSException *exception) {
        // Never fatal.
    }
}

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

static void OITIFocusProbeSweepClass(NSString *className, NSString *when) {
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
        OITIFocusProbeLogMethodMatches(className, when, methods, count, @"class");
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
            OITIFocusProbeSweepClass(className, when);
        }
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"SWEEP (%@): raised %@ (never fatal)", when, exception.name];
    }
}

// ---- Install ------------------------------------------------------------------------------------------------

void OITIFocusProbeInstall(void) {
    @try {
        // The distributed-center observers (the Focus-change bus Control Center uses; see the design doc, section 2).
        CFNotificationCenterRef distributed = CFNotificationCenterGetDistributedCenter();
        CFNotificationCenterAddObserver(distributed, NULL, OITIFocusProbeDistributedCallback,
                                        CFSTR("_NSDoNotDisturbEnabledNotification"), NULL, CFNotificationSuspensionBehaviorHold);
        CFNotificationCenterAddObserver(distributed, NULL, OITIFocusProbeDistributedCallback,
                                        CFSTR("_NSDoNotDisturbDisabledNotification"), NULL, CFNotificationSuspensionBehaviorHold);
        // The Darwin observers, through the project's own helper (OITCore's OITNotifications.m).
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
        [sLog logLevel:1 tag:@"FOCUS" format:@"focus probe installed (2 distributed + 4 darwin observers; DNDState hook; sweep on touch /tmp/OITIFocusProbe.trigger)"];
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"FOCUS" format:@"focus probe install raised %@ (never fatal)", exception.name];
    }
}
