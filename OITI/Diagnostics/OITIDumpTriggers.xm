// OITIDumpTriggers.xm -- what starts a dump (OITI diagnostics).
//
// Moved from Tweak.xm unchanged in the v0.3.0 module split (round 1, Diagnostics): the trigger-file poll (one timer, only
// while DiagnosticsLevel >= 1), the Darwin notification observers and the one-shot automatic dump. Touching
// /tmp/OITIDump.trigger, /tmp/OITIPoC.trigger or /tmp/OITIInstallDump.trigger, or posting the matching
// notification, runs the dump, the hello element test or the install dump. Reference: DIAGNOSTICS.md, "Triggers".

#import "Shared/OITIShared.h"
#import "Diagnostics/OITIDiagnostics.h"
#import "DownloadProgress/OITIDownloadProgress.h"
#import "IslandNotifications/OITIIslandNotifications.h"
#import "IslandContent/OITIContentQueue.h"
#import <objc/runtime.h>
#import <mach/mach_time.h>
#import <string.h>

static NSString * const kOITIDumpNotification = @"com.wilburt.oiti/Dump";
static NSString * const kOITIDumpTriggerPath = @"/tmp/OITIDump.trigger";
static NSString * const kOITIPoCTriggerPath = @"/tmp/OITIPoC.trigger";
// 0.5.0 dev tools (DESIGN-Simultaneous-Downloads.md): remote test hooks for the download expansion.
static NSString * const kOITITestDownloadsTriggerPath = @"/tmp/OITITestDownloads.trigger";
static NSString * const kOITIDownloadExpandTriggerPath = @"/tmp/OITIDownloadExpand.trigger";
// 0.5.0 feature 2 (DESIGN-Focus-Aware-Rules.md section 3): the Focus probe's on-demand sweep.
static NSString * const kOITIFocusProbeTriggerPath = @"/tmp/OITIFocusProbe.trigger";
static NSString * const kOITIInstallDumpNotification = @"com.wilburt.oiti/InstallDump";
static NSString * const kOITIInstallDumpTriggerPath = @"/tmp/OITIInstallDump.trigger";
static int64_t sLastInstallTriggerMtimeNs = 0;

static BOOL sAutoDumpScheduled = NO;
static dispatch_source_t sDumpTriggerTimer;
static int64_t sLastTriggerMtimeNs = 0;

static int64_t OITIFileMtimeNs(NSString *path) {
    struct stat st;
    if (stat(path.fileSystemRepresentation, &st) != 0) return 0;
    return (int64_t)st.st_mtimespec.tv_sec * 1000000000ll + (int64_t)st.st_mtimespec.tv_nsec;
}

static int64_t OITITriggerFileMtimeNs(void) {
    return OITIFileMtimeNs(kOITIDumpTriggerPath);
}

static int64_t sLastPoCTriggerMtimeNs = 0;
static int64_t sLastTestDownloadsMtimeNs = 0;
static int64_t sLastDownloadExpandMtimeNs = 0;
static int64_t sLastFocusProbeMtimeNs = 0;

// Polls the trigger file once a second, but only while diagnostics are on (DiagnosticsLevel >= 1), so a normal
// install runs no timer at all. Detects by modification time, never deletes (/tmp is sticky).
// ---- Screenshot capture probe (build OITI-exp-2026-11-30-a; research only, log only) -------------------------------------------
// A Discord user suggested: the Island goes back to its original position while a screenshot is taken (IDEAS.md). The first probe
// (29 Nov 2026) found that DSScreenshotTaken comes twice per screenshot and probably after the capture, and named
// -[_SBMainScreenScreenshotProvider captureScreenshot] as a candidate hook point. This probe wraps that method and three neighbours
// at run time. It changes nothing: every wrapper calls the original with the same arguments and returns its result. A method is only
// wrapped when its type encoding is one of a few simple shapes (an object or nothing back, object arguments only); any other
// encoding is logged and the method is left alone. Touch /tmp/OITIScreenshotProbe.trigger (Log Detail Detailed); for 120 s every call
// logs ENTER and EXIT under the tag SHOTPROBE with the milliseconds since the trigger, the thread, and the Island windows (frame and
// the Island view's rectangle in screen coordinates), and 150 ms after captureScreenshot returns the Island state once more.
static NSString * const kOITIScreenshotProbeTriggerPath = @"/tmp/OITIScreenshotProbe.trigger";
static int64_t sLastScreenshotProbeMtimeNs = 0;
static BOOL sShotInstalled = NO;
static BOOL sShotActive = NO;
static NSUInteger sShotGeneration = 0;
static uint64_t sShotStart = 0;

static double OITIShotMs(void) {
    static mach_timebase_info_data_t timebase;
    if (timebase.denom == 0) mach_timebase_info(&timebase);
    uint64_t ticks = mach_absolute_time() - sShotStart;
    return (double)ticks * (double)timebase.numer / (double)timebase.denom / 1.0e6;
}

static void OITIShotCollectContainers(UIView *view, Class containerClass, NSUInteger depth, NSMutableArray<NSString *> *out) {
    if (containerClass && [view isKindOfClass:containerClass]) {
        CGRect rect = [[UIScreen mainScreen].coordinateSpace convertRect:view.bounds fromCoordinateSpace:view];
        [out addObject:[NSString stringWithFormat:@"island view %@ hidden=%d alpha=%.2f", NSStringFromCGRect(rect), view.hidden, view.alpha]];
        return;
    }
    if (depth >= 8) return;
    for (UIView *subview in view.subviews) OITIShotCollectContainers(subview, containerClass, depth + 1, out);
}

// The Island windows (the live ones Insula already tracks), read on the main thread only: a UIKit read from another thread is not safe
// and waiting for the main thread from inside a SpringBoard call could deadlock.
static NSString *OITIShotIslandState(void) {
    if (![NSThread isMainThread]) return @"(Island state not read: not the main thread)";
    Class containerClass = NSClassFromString(@"SBSystemApertureContainerView");
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (UIView *view in sLiveApertureWindows.allObjects) {
        if (![view isKindOfClass:[UIWindow class]]) continue;
        NSMutableArray<NSString *> *containers = [NSMutableArray array];
        OITIShotCollectContainers(view, containerClass, 0, containers);
        [parts addObject:[NSString stringWithFormat:@"window frame=%@ hidden=%d [%@]", NSStringFromCGRect(view.frame), view.hidden,
                          containers.count ? [containers componentsJoinedByString:@"; "] : @"no island view"]];
    }
    return parts.count ? [parts componentsJoinedByString:@" | "] : @"(no live Island window)";
}

static NSString *OITIShotDescribe(id value) {
    if (!value) return @"nil";
    NSMutableString *text = [NSMutableString stringWithString:NSStringFromClass([value class])];
    if ([value isKindOfClass:[UIImage class]]) [text appendFormat:@" size=%@ scale=%.1f", NSStringFromCGSize(((UIImage *)value).size), ((UIImage *)value).scale];
    else if ([value isKindOfClass:[NSArray class]]) [text appendFormat:@" count=%lu", (unsigned long)((NSArray *)value).count];
    return text;
}

static void OITIShotEnter(Class cls, SEL sel, NSString *arguments) {
    if (!sShotActive) return;
    [sLog logTag:@"SHOTPROBE" format:@"ENTER %s %s +%.1f ms thread=%@ args=%@ | %@", class_getName(cls), sel_getName(sel), OITIShotMs(),
     [NSThread isMainThread] ? @"main" : @"other", arguments ?: @"-", OITIShotIslandState()];
}

static void OITIShotExit(Class cls, SEL sel, double enteredMs, NSString *result) {
    if (!sShotActive) return;
    [sLog logTag:@"SHOTPROBE" format:@"EXIT  %s %s +%.1f ms (took %.1f ms) thread=%@ result=%@ | %@", class_getName(cls), sel_getName(sel), OITIShotMs(),
     OITIShotMs() - enteredMs, [NSThread isMainThread] ? @"main" : @"other", result ?: @"-", OITIShotIslandState()];
    if (strcmp(sel_getName(sel), "captureScreenshot") == 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (sShotActive) [sLog logTag:@"SHOTPROBE" format:@"AFTER +%.1f ms (150 ms after captureScreenshot returned) | %@", OITIShotMs(), OITIShotIslandState()];
        });
    }
}

static void OITIShotWrap(const char *className, const char *selectorName) {
    Class cls = objc_getClass(className);
    SEL sel = sel_registerName(selectorName);
    Method method = cls ? class_getInstanceMethod(cls, sel) : NULL;
    if (!method) {
        [sLog logTag:@"SHOTPROBE" format:@"WRAP %s %s: %s", className, selectorName, cls ? "method not found" : "class not loaded"];
        return;
    }
    const char *encoding = method_getTypeEncoding(method) ?: "";
    char shape[40] = {0};
    size_t length = 0;
    for (const char *c = encoding; *c && length < sizeof(shape) - 1; c++) if (*c < '0' || *c > '9') shape[length++] = *c;
    IMP original = method_getImplementation(method);
    IMP replacement = NULL;
    if (strcmp(shape, "v@:") == 0) {
        replacement = imp_implementationWithBlock(^(id receiver) {
            double t0 = OITIShotMs();
            OITIShotEnter(cls, sel, nil);
            ((void (*)(id, SEL))original)(receiver, sel);
            OITIShotExit(cls, sel, t0, nil);
        });
    } else if (strcmp(shape, "@@:") == 0) {
        replacement = imp_implementationWithBlock(^id(id receiver) {
            double t0 = OITIShotMs();
            OITIShotEnter(cls, sel, nil);
            id result = ((id (*)(id, SEL))original)(receiver, sel);
            OITIShotExit(cls, sel, t0, OITIShotDescribe(result));
            return result;
        });
    } else if (strcmp(shape, "v@:@") == 0 || strcmp(shape, "v@:@?") == 0) {
        replacement = imp_implementationWithBlock(^(id receiver, id first) {
            double t0 = OITIShotMs();
            OITIShotEnter(cls, sel, OITIShotDescribe(first));
            ((void (*)(id, SEL, id))original)(receiver, sel, first);
            OITIShotExit(cls, sel, t0, nil);
        });
    } else if (strcmp(shape, "v@:@@") == 0 || strcmp(shape, "v@:@@?") == 0) {
        replacement = imp_implementationWithBlock(^(id receiver, id first, id second) {
            double t0 = OITIShotMs();
            OITIShotEnter(cls, sel, [NSString stringWithFormat:@"%@, %@", OITIShotDescribe(first), OITIShotDescribe(second)]);
            ((void (*)(id, SEL, id, id))original)(receiver, sel, first, second);
            OITIShotExit(cls, sel, t0, nil);
        });
    } else if (strcmp(shape, "@@:@") == 0 || strcmp(shape, "@@:@?") == 0) {
        replacement = imp_implementationWithBlock(^id(id receiver, id first) {
            double t0 = OITIShotMs();
            OITIShotEnter(cls, sel, OITIShotDescribe(first));
            id result = ((id (*)(id, SEL, id))original)(receiver, sel, first);
            OITIShotExit(cls, sel, t0, OITIShotDescribe(result));
            return result;
        });
    }
    if (!replacement) {
        [sLog logTag:@"SHOTPROBE" format:@"WRAP %s %s: encoding %s (shape %s) is not one of the simple shapes, left alone", className, selectorName, encoding, shape];
        return;
    }
    class_replaceMethod(cls, sel, replacement, encoding);
    [sLog logTag:@"SHOTPROBE" format:@"WRAP %s %s: wrapped (encoding %s)", className, selectorName, encoding];
}

static void OITIRunScreenshotCaptureProbe(NSString *reason) {
    sShotStart = mach_absolute_time();
    sShotActive = YES;
    NSUInteger generation = ++sShotGeneration;
    [sLog logTag:@"SHOTPROBE" format:@"START (%@): capture probe for 120 s, take screenshots now. Island now: %@", reason, OITIShotIslandState()];
    if (!sShotInstalled) {
        sShotInstalled = YES;
        OITIShotWrap("_SBMainScreenScreenshotProvider", "captureScreenshot");
        OITIShotWrap("SBScreenshotManager", "saveScreenshotsWithCompletion:");
        OITIShotWrap("SBScreenshotManager", "_fetchEligibleScreenshotProvidersForSnapshotting");
        OITIShotWrap("_SBScreenshotPersistenceCoordinator", "saveScreenshot:withCompletion:");
        [[NSNotificationCenter defaultCenter] addObserverForName:nil object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (!sShotActive) return;
            NSString *name = note.name;
            if (!name.length || [name rangeOfString:@"screenshot" options:NSCaseInsensitiveSearch].location == NSNotFound) return;
            [sLog logTag:@"SHOTPROBE" format:@"NOTIFICATION %@ +%.1f ms thread=%@", name, OITIShotMs(), [NSThread isMainThread] ? @"main" : @"other"];
        }];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 120 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (generation != sShotGeneration) return;
        sShotActive = NO;
        [sLog logTag:@"SHOTPROBE" format:@"END"];
    });
}

// ---- Pair 2 device check (DESIGN-Rule-Pairs.md): a test notice through the REAL queue path -----------------
// Touch /tmp/OITINotice.trigger -- optionally with the bundle id to enqueue as the file's content (empty
// content = com.oiti.test-notice). Unlike the PoC trigger (which deliberately bypasses the queue, per the
// phase-3 decision), this goes through enqueueNotificationWithInfo:, so the pair 1 rule machinery AND the
// pair 2 suppression are verifiable remotely: with the bundle id on the suppression list, expect a
// "notice held back" line and no element; without it, expect the notice to present.
static NSString * const kOITITestNoticeTriggerPath = @"/tmp/OITINotice.trigger";
static int64_t sLastTestNoticeMtimeNs = 0;

static void OITIRunTestNotice(void) {
    @try {
        NSString *content = [NSString stringWithContentsOfFile:kOITITestNoticeTriggerPath encoding:NSUTF8StringEncoding error:nil];
        NSString *bundleID = [content stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!bundleID.length) bundleID = @"com.oiti.test-notice";
        NSDictionary *info = @{ @"bundleID": bundleID, @"appName": @"Test Notice", @"title": @"Test notice",
                                @"message": @"Insula 0.5.0 device check" };
        [sLog logLevel:1 tag:@"NOTIF" format:@"test notice trigger: enqueuing for %@ through the real queue path", bundleID];
        BOOL shown = [[OITIContentQueue sharedQueue] enqueueNotificationWithInfo:info];
        [sLog logLevel:1 tag:@"NOTIF" format:@"test notice trigger: enqueue returned %d (0 = held back by the suppression list or failed -- see the RULES line)", shown];
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"NOTIF" format:@"test notice trigger: raised %@ (never fatal)", exception.name];
    }
}

void OITIUpdateDumpTrigger(void) {
    BOOL wanted = sLog.enabled && sLog.level >= 1;
    if (wanted && !sDumpTriggerTimer) {
        sLastTriggerMtimeNs = OITITriggerFileMtimeNs();
        sLastPoCTriggerMtimeNs = OITIFileMtimeNs(kOITIPoCTriggerPath);
        sLastInstallTriggerMtimeNs = OITIFileMtimeNs(kOITIInstallDumpTriggerPath);
        sLastScreenshotProbeMtimeNs = OITIFileMtimeNs(kOITIScreenshotProbeTriggerPath);
        sLastTestDownloadsMtimeNs = OITIFileMtimeNs(kOITITestDownloadsTriggerPath);
        sLastDownloadExpandMtimeNs = OITIFileMtimeNs(kOITIDownloadExpandTriggerPath);
        sLastFocusProbeMtimeNs = OITIFileMtimeNs(kOITIFocusProbeTriggerPath);
        sLastTestNoticeMtimeNs = OITIFileMtimeNs(kOITITestNoticeTriggerPath);
        sDumpTriggerTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(sDumpTriggerTimer,
                                  dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC),
                                  NSEC_PER_SEC, NSEC_PER_SEC / 2);
        dispatch_source_set_event_handler(sDumpTriggerTimer, ^{
            if (!sLog.enabled || sLog.level < 1) return;
            int64_t mtime = OITITriggerFileMtimeNs();
            if (mtime != 0 && mtime != sLastTriggerMtimeNs) {
                sLastTriggerMtimeNs = mtime;
                OITIRunDump(@"trigger-file");
            }
            int64_t pocMtime = OITIFileMtimeNs(kOITIPoCTriggerPath);
            if (pocMtime != 0 && pocMtime != sLastPoCTriggerMtimeNs) {
                sLastPoCTriggerMtimeNs = pocMtime;
                OITIRunPoCElement(@"trigger-file");
            }
            int64_t installMtime = OITIFileMtimeNs(kOITIInstallDumpTriggerPath);
            if (installMtime != 0 && installMtime != sLastInstallTriggerMtimeNs) {
                sLastInstallTriggerMtimeNs = installMtime;
                OITIRunInstallDump(@"trigger-file");
            }
            int64_t shotMtime = OITIFileMtimeNs(kOITIScreenshotProbeTriggerPath);
            if (shotMtime != 0 && shotMtime != sLastScreenshotProbeMtimeNs) {
                sLastScreenshotProbeMtimeNs = shotMtime;
                OITIRunScreenshotCaptureProbe(@"trigger-file");
            }
            int64_t testMtime = OITIFileMtimeNs(kOITITestDownloadsTriggerPath);
            if (testMtime != 0 && testMtime != sLastTestDownloadsMtimeNs) {
                sLastTestDownloadsMtimeNs = testMtime;
                OITIFakeDownloadStartMulti();
            }
            int64_t expandMtime = OITIFileMtimeNs(kOITIDownloadExpandTriggerPath);
            if (expandMtime != 0 && expandMtime != sLastDownloadExpandMtimeNs) {
                sLastDownloadExpandMtimeNs = expandMtime;
                OITIDownloadElementDebugToggle();
            }
            int64_t focusMtime = OITIFileMtimeNs(kOITIFocusProbeTriggerPath);
            if (focusMtime != 0 && focusMtime != sLastFocusProbeMtimeNs) {
                sLastFocusProbeMtimeNs = focusMtime;
                OITIFocusProbeRunSweep(@"trigger-file");
            }
            int64_t noticeMtime = OITIFileMtimeNs(kOITITestNoticeTriggerPath);
            if (noticeMtime != 0 && noticeMtime != sLastTestNoticeMtimeNs) {
                sLastTestNoticeMtimeNs = noticeMtime;
                OITIRunTestNotice();
            }
        });
        dispatch_resume(sDumpTriggerTimer);
        [sLog logLevel:1 tag:@"DUMP" format:@"trigger polling started (touch %@ for a dump, %@ for the hello element, %@ for the install dump)", kOITIDumpTriggerPath, kOITIPoCTriggerPath, kOITIInstallDumpTriggerPath];
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"trigger polling started (touch %@ for three test downloads, %@ to toggle the detailed element's expanded list)", kOITITestDownloadsTriggerPath, kOITIDownloadExpandTriggerPath];
        [sLog logLevel:1 tag:@"FOCUS" format:@"trigger polling started (touch %@ for the Focus probe sweep)", kOITIFocusProbeTriggerPath];
        [sLog logLevel:1 tag:@"NOTIF" format:@"trigger polling started (touch %@ to enqueue a test notice through the real queue path; the file's content is the bundle id)", kOITITestNoticeTriggerPath];
    } else if (!wanted && sDumpTriggerTimer) {
        dispatch_source_cancel(sDumpTriggerTimer);
        sDumpTriggerTimer = nil;
    }
}

// The Darwin notification is passive (no timer), so it is registered once at launch.
void OITIObserveDumpNotification(void) {
    OITObserveDarwinNotification(kOITIInstallDumpNotification, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            OITIRunInstallDump(@"darwin-notification");
        });
    });
    OITObserveDarwinNotification(kOITIDumpNotification, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (sLog.enabled && sLog.level >= 1) {
                OITIRunDump(@"darwin-notification");
            } else {
                [sLog logTag:@"DUMP" format:@"dump request ignored: DiagnosticsLevel is 0 (set it to 1 or 2 and respring)"];
            }
        });
    });
}

// One baseline dump a few seconds after the Island first lays out.
void OITIScheduleAutoDump(void) {
    if (sAutoDumpScheduled) return;
    sAutoDumpScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (sLog.enabled && sLog.level >= 1) OITIRunDump(@"auto-baseline");
    });
}
