// OITIContentRules.xm -- see the header. The Island content queue's drop rules (DESIGN-Island-Content.md
// section 15). Phase 3: Rule 1 (charging) live behind islandQueuingEnabled; Rule 2 (AirPods) inert until
// phase 4.
//
// This file is .xm (Objective-C++) on purpose, NOT .m: it is called from the .xm queue and uses the runtime
// hook machinery, and a .m file calling into the .xm queue would hit the C/C++ linkage mismatch that broke the
// phase 1 CI build (LEARNINGS.md, "offline_check does not catch C/C++ linkage mismatches"). Do not rename.
//
// The drop mechanism is the one round 2 proved on the phone (LEARNINGS.md, "Dropping Apple's Island
// elements"): -[SAUIElementAssertion invalidateWithReason:layoutModeChangeReason:] on the element's
// registration ends it cleanly, and Apple does not re-register while the trigger persists. The registration
// tracker is the research code's proven pattern (OITIContentResearch.xm): an NSMapTable keyed WEAKLY by the
// assertion, so a registration that Apple releases drops out of the table on its own -- no sweep, no leak.

#import <objc/message.h>
#import <objc/runtime.h>

#import "IslandContent/OITIContentRules.h"
#import "IslandContent/OITIContentQueue.h"       // phase 4: the AirPods prompt is presented through the queue

#import "Shared/OITIShared.h"                    // sLog, OITIKVCObject, islandQueuingEnabled, sSafeModeActive, islandMusicAppBundleID
#import "IslandNotifications/OITIIslandNotifications.h"   // OITIIsOurElement

// Apple's element registrations we might drop, keyed WEAKLY by the assertion (what registerElement: returned)
// so an entry disappears when Apple releases it. Value: @{ identifier, client (optional), time }. Guarded by
// @synchronized (the hook fires on whichever thread registers; the drop runs on the main thread).
static NSMapTable *sOITITrackedRegistrations;

// ---- Small readers (the research code's proven patterns) ----------------------------------------------

// The stable name of an element: its elementIdentifier string. OITI's own elements answer with a stub object
// whose `value` is the string. Returns nil when no identifier can be read (such an element is never matched).
static NSString *OITIContentRulesElementName(id element)
{
    if (!element) return nil;
    id identifier = OITIKVCObject(element, @"elementIdentifier");
    if ([identifier isKindOfClass:[NSString class]]) return identifier;
    id value = identifier ? OITIKVCObject(identifier, @"value") : nil;
    if ([value isKindOfClass:[NSString class]]) return value;
    return nil;
}

// ---- The rule table (DESIGN-Island-Content.md section 15, section 5.4) --------------------------------
//
// A small, code-driven table, not a scripting language. Each rule matches a tracked registration by
// identifier and/or client (never by class name -- LEARNINGS.md: Apple's class names can be random) and is
// ended by invalidate (dropForGood). Phase 3 ships Rule 1 live; Rule 2's matcher is ready but its trigger
// (the AirPods registration + a configured connection prompt) is wired in phase 4, so it never runs yet.

// Rule 1 -- charging. The charging element is class SBPowerAlertElement with identifier
// SBChargingSystemApertureElementProvider (verified in the round 1/2 logs, LEARNINGS.md).
static BOOL OITIContentRulesIsCharging(NSDictionary *info)
{
    return [info[@"identifier"] isEqualToString:@"SBChargingSystemApertureElementProvider"];
}

// Rule 2 -- AirPods. The AirPods element carries the generic identifier systemApertureElementIdentifierUnknown,
// so only its client identifies it (LEARNINGS.md). Phase 4 wires its trigger: OITIContentRulesNoteRegistration
// runs this matcher on every tracked registration and, on a match, handles the connection on the main thread
// (OITIContentRulesAirPodsRegistered below).
static BOOL OITIContentRulesIsAirPods(NSDictionary *info)
{
    return [info[@"client"] isEqualToString:@"com.apple.BluetoothUIService"];
}

// The yield matchers, mirroring the research's verified matchers (OITIContentAutoMatches -- proved against
// real registrations on the phone): identifier matching, never class names (the standing rule). The owner's
// 25 Dec decision: the yields are part of the queuing system's package -- always on under the master switch,
// charging-style, with no per-element toggles.
static BOOL OITIContentRulesIsTimer(NSDictionary *info)
{
    return [info[@"identifier"] isEqualToString:@"systemApertureElementIdentifierTimer"];
}

static BOOL OITIContentRulesIsNowPlaying(NSDictionary *info)
{
    return [info[@"identifier"] isEqualToString:@"systemApertureElementIdentifierNowPlaying"];
}

static BOOL OITIContentRulesIsHotspot(NSDictionary *info)
{
    NSString *identifier = info[@"identifier"];
    return [identifier hasPrefix:@"SBSystemApertureStatusBarPillElement"] && [identifier containsString:@"tethering"];
}

// The yield type an info dict matches, or nil: charging first (rule 1's always-on type), then the package
// types the owner made unconditional (DESIGN-Rule-Pairs.md, pair 1 -- "included and always on when the
// 'Use Queuing System' toggle is on").
static NSString *OITIContentRulesYieldType(NSDictionary *info)
{
    if (OITIContentRulesIsCharging(info)) return @"charging";
    if (OITIContentRulesIsTimer(info)) return @"timer";
    if (OITIContentRulesIsNowPlaying(info)) return @"nowplaying";
    if (OITIContentRulesIsHotspot(info)) return @"hotspot";
    return nil;
}

// ---- dropForGood: end one registration cleanly (the round-2 invalidate) --------------------------------

static void OITIContentRulesDropForGood(id assertion, NSString *what)
{
    SEL selector = NSSelectorFromString(@"invalidateWithReason:layoutModeChangeReason:");
    if (!assertion || ![assertion respondsToSelector:selector]) {
        [sLog logLevel:1 tag:@"RULES" format:@"dropForGood(%@): skipped, the registration is gone or has no invalidateWithReason:layoutModeChangeReason:", what];
        return;
    }
    [sLog logLevel:1 tag:@"RULES" format:@"dropForGood(%@): ending the registration on the next turn of the main queue", what];
    // The same call, on the next turn of the main queue, that round 2 validated against Apple's charging and
    // AirPods elements: it returned cleanly and Apple did not re-register while the trigger persisted.
    dispatch_async(dispatch_get_main_queue(), ^{
        @try {
            ((void (*)(id, SEL, id, long long))objc_msgSend)(assertion, selector, @"OITI", 0LL);
            [sLog logLevel:1 tag:@"RULES" format:@"dropForGood(%@): the call returned", what];
        } @catch (NSException *exception) {
            [sLog logLevel:1 tag:@"RULES" format:@"dropForGood(%@): the call raised %@", what, exception.name];
        }
    });
}

// ---- Rule 2 (AirPods) -- phase 4 (DESIGN-Island-Content.md section 16) -------------------------------------
//
// Runs on the main thread (dispatched from the registration hook) when Apple's AirPods element registers. If a
// music app is chosen AND still installed, present the "open music app?" prompt through the queue and -- only
// because the prompt actually went up -- drop Apple's indicator so Insula's prompt has the Island. With no app
// chosen, or the chosen app gone, stay inert and leave the stock indicator alone: the owner's 22 Dec decision is
// that a prompt which cannot be answered must not eat a system alert. Everything is defensive; a raise is logged,
// never fatal (the phase-3 pattern).
static void OITIContentRulesAirPodsRegistered(id assertion)
{
    @try {
        if (!islandQueuingEnabled) return;   // the master switch (off by default, forced off in Apple Mode)
        if (sSafeModeActive) return;         // belt and braces; safe mode installs no hooks, so this is inert anyway
        NSString *bundleID = islandMusicAppBundleID;
        if (!bundleID.length) {
            // No music app chosen: stock behaviour. Logged (level 1) so a device check can see the rule saw the
            // AirPods element and stayed inert on purpose, rather than guessing whether it fired at all.
            [sLog logLevel:1 tag:@"RULES" format:@"Rule 2 (AirPods): the element registered but no music app is chosen; leaving the stock indicator"];
            return;
        }
        NSBundle *app = [NSBundle bundleWithIdentifier:bundleID];
        if (!app) {
            // The chosen app is no longer installed (or cannot be resolved -- e.g. a sideloaded app NSBundle does
            // not see): stock behaviour. This line is the diagnostic for "I picked Muriel but nothing happened".
            [sLog logLevel:1 tag:@"RULES" format:@"Rule 2 (AirPods): %@ is chosen but NSBundle does not resolve it as installed; leaving the stock indicator", bundleID];
            return;
        }
        NSString *appName = [app objectForInfoDictionaryKey:@"CFBundleDisplayName"];
        if (![appName isKindOfClass:[NSString class]] || ![(NSString *)appName length]) {
            appName = [app objectForInfoDictionaryKey:@"CFBundleName"];
        }
        if (![appName isKindOfClass:[NSString class]] || ![(NSString *)appName length]) {
            appName = [bundleID componentsSeparatedByString:@"."].lastObject ?: bundleID;
        }
        NSDictionary *info = @{ @"bundleID": bundleID,
                                @"appName": appName,
                                @"title": [NSString stringWithFormat:@"Open %@?", appName] };
        if (![[OITIContentQueue sharedQueue] enqueuePromptWithInfo:info]) {
            // The prompt could not go up (no registrar seen yet, the promotion guard tripped, ...), so Apple's
            // indicator must stay: dropping it now would silently eat a system alert (section 16, question 5).
            [sLog logLevel:1 tag:@"RULES" format:@"Rule 2 (AirPods): the prompt could not be presented; leaving Apple's indicator up"];
            return;
        }
        [sLog logLevel:1 tag:@"RULES" format:@"Rule 2 (AirPods): %@ is chosen and the prompt is up; dropping Apple's indicator for it", bundleID];
        OITIContentRulesDropForGood(assertion, @"airpods");
    } @catch (NSException *exception) {
        [sLog logLevel:1 tag:@"RULES" format:@"Rule 2 (AirPods): raised %@ (never fatal)", exception.name];
    }
}

// ---- The registration tracker -------------------------------------------------------------------------

static void OITIContentRulesNoteRegistration(id element, id assertion)
{
    @try {
        if (!element || !assertion) return;
        if (OITIIsOurElement(element)) return;   // never track or drop our own elements
        NSString *identifier = OITIContentRulesElementName(element);
        if (!identifier) return;
        NSString *client = OITIKVCObject(element, @"clientIdentifier");
        NSMutableDictionary *info = [NSMutableDictionary dictionary];
        info[@"identifier"] = identifier;
        if ([client isKindOfClass:[NSString class]]) info[@"client"] = client;
        info[@"time"] = @(CFAbsoluteTimeGetCurrent());
        @synchronized (sOITITrackedRegistrations) {
            // Weak key: when Apple releases the assertion (the element is removed) this entry goes with it.
            [sOITITrackedRegistrations setObject:info forKey:assertion];
        }
        // Rule 2 (AirPods): if this registration is Apple's AirPods element (matched by client), handle the
        // connection on the main thread -- the queue and the drop are main-thread -- and the block holds the
        // assertion strongly until then. Our own elements returned above, so presenting the prompt (which
        // registers an element of its own) can never re-enter this and fire the rule twice.
        if (OITIContentRulesIsAirPods(info)) {
            dispatch_async(dispatch_get_main_queue(), ^{
                OITIContentRulesAirPodsRegistered(assertion);
            });
        }
    } @catch (NSException *exception) {
        // Tracking must never break a registration (the research code's rule, OITIContentResearch.xm).
    }
}

static void OITIContentRulesInstallRegisterHook(void)
{
    Class managerClass = NSClassFromString(@"SAUISystemApertureManager");
    SEL selector = NSSelectorFromString(@"registerElement:");
    Method method = managerClass ? class_getInstanceMethod(managerClass, selector) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    // The same encoding check the research hook uses (OITIContentResearch.xm): install only on the exact
    // shape this build can forward, so a different iOS shape is left untouched rather than mis-wrapped.
    if (!encoding || strcmp(encoding, "@24@0:8@16") != 0) {
        [sLog logLevel:1 tag:@"RULES" format:@"registerElement: tracking hook NOT installed: method=%d encoding=%s", method != NULL, encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = imp_implementationWithBlock(^id(id receiver, id element) {
        id result = ((id (*)(id, SEL, id))original)(receiver, selector, element);   // %orig first, always
        OITIContentRulesNoteRegistration(element, result);
        return result;
    });
    class_replaceMethod(managerClass, selector, replacement, encoding);
    [sLog logLevel:1 tag:@"RULES" format:@"registerElement: tracking hook installed (Insula queuing system)"];
}

// ---- Public entry points ------------------------------------------------------------------------------

void OITIContentRulesInstallHooks(void)
{
    if (sOITITrackedRegistrations) return;   // installed once per SpringBoard session
    sOITITrackedRegistrations = [NSMapTable mapTableWithKeyOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsOpaquePersonality
                                                     valueOptions:NSPointerFunctionsStrongMemory];
    OITIContentRulesInstallRegisterHook();
}

void OITIContentRulesNoticeAboutToPresent(void)
{
    if (!islandQueuingEnabled) return;   // the setting is the master switch (off by default, off in Apple Mode)
    if (sSafeModeActive) return;         // belt and braces; safe mode installs no hooks, so this is inert anyway

    // Rule 1 generalised (rule pair 1, DESIGN-Rule-Pairs.md): an Insula notification is coming up, so every
    // tracked registration whose element the owner let yield to notices ends for good. Charging always yields
    // (rule 1's behaviour, unchanged -- it now runs through this path); the timer, now-playing and hotspot
    // elements yield when their Tellus toggle is on (all off by default, so a default install behaves exactly
    // as rule 1 always did). Because this runs on every notification, the owner's replug decision falls out:
    // a later charging registration is cancelled again only when another Insula notice comes up; with no
    // notice up, Apple's elements show normally (DESIGN-Island-Content.md section 6, Rule 1).
    NSMutableArray *targets = [NSMutableArray array];      // strong for the brief window the drops need (the table holds them weakly)
    NSMutableArray<NSString *> *targetTypes = [NSMutableArray array];
    @synchronized (sOITITrackedRegistrations) {
        NSEnumerator *keys = [sOITITrackedRegistrations keyEnumerator];
        id assertion;
        while ((assertion = [keys nextObject]) != nil) {
            NSString *type = OITIContentRulesYieldType([sOITITrackedRegistrations objectForKey:assertion]);
            if (!type) continue;
            [targets addObject:assertion];
            [targetTypes addObject:type];
        }
        for (id matched in [targets copy]) [sOITITrackedRegistrations removeObjectForKey:matched];   // out of the table either way
    }
    for (NSUInteger i = 0; i < targets.count; i++) {
        OITIContentRulesDropForGood(targets[i], targetTypes[i]);
    }

    // Rule 2 (AirPods) has its own trigger type ("an Apple element registered"), wired in
    // OITIContentRulesNoteRegistration -- it is not evaluated here.
}

// Rule pair 2 (DESIGN-Rule-Pairs.md): the owner's suppression list. A notice whose bundle id is on the list
// never reaches the Island: the queue checks this before the rule table, so a suppressed notice also never
// triggers the yields (nothing presents => nothing to yield for). Under the queuing master switch like the
// rest of the pairs; Apple Mode forces the switch off, so the list is inert there and preserved for when it
// returns. The list itself is read defensively by preferencesChanged (a malformed value degrades to the
// entries that are valid).
BOOL OITIContentRulesSuppressesNotification(NSString *bundleID)
{
    if (!islandQueuingEnabled) return NO;
    if (!bundleID.length) return NO;
    if (![sIslandSuppressedApps containsObject:bundleID]) return NO;
    [sLog logLevel:1 tag:@"RULES" format:@"notice held back: %@ is on the suppression list", bundleID];
    return YES;
}

// The content gate (rule pair 3, DESIGN-Rule-Pairs.md): the quiet-hours window, in the device's local time
// (the system calendar -- DST and timezone changes are the system's business). Window semantics, all
// documented in the design doc: start <= end is [start, end); start > end spans midnight; start == end is an
// empty window and the gate is off. The gate is part of the queuing package, so the master switch (and with
// it Apple Mode) turns it off wholesale.
BOOL OITIContentGateIsActive(void)
{
    if (!islandQueuingEnabled) return NO;
    if (!islandQuietHoursEnabled) return NO;
    NSInteger start = islandQuietHoursStartMinutes;
    NSInteger end = islandQuietHoursEndMinutes;
    if (start == end) return NO;   // an empty window: the gate is off
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDateComponents *components = [calendar components:(NSCalendarUnitHour | NSCalendarUnitMinute) fromDate:[NSDate date]];
    NSInteger now = components.hour * 60 + components.minute;
    if (start <= end) return now >= start && now < end;
    return now >= start || now < end;   // spans midnight
}
