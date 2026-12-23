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

#import "Shared/OITIShared.h"                    // sLog, OITIKVCObject, islandQueuingEnabled, sSafeModeActive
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

// Rule 2 -- AirPods (inert until phase 4). The AirPods element carries the generic identifier
// systemApertureElementIdentifierUnknown, so only its client identifies it (LEARNINGS.md). __unused: the
// matcher is reserved for phase 4 (its trigger, the AirPods registration plus a configured connection prompt,
// is not wired in phase 3); the Theos build runs with -Wall -Werror, so an unused static function must be
// marked or the build fails (this is exactly what broke the first phase 3 CI run).
__unused static BOOL OITIContentRulesIsAirPods(NSDictionary *info)
{
    return [info[@"client"] isEqualToString:@"com.apple.BluetoothUIService"];
}

// The newest live tracked registration the matcher accepts, or nil. Called under @synchronized. The key
// enumerator yields only the assertions that are still alive (the table's keys are weak), so a released
// registration is never returned.
static id OITIContentRulesFindNewestMatching(BOOL (^matcher)(NSDictionary *info))
{
    id target = nil;
    CFAbsoluteTime targetTime = 0;
    NSEnumerator *keys = [sOITITrackedRegistrations keyEnumerator];
    id assertion;
    while ((assertion = [keys nextObject]) != nil) {
        NSDictionary *info = [sOITITrackedRegistrations objectForKey:assertion];
        CFAbsoluteTime time = [info[@"time"] doubleValue];
        if (matcher(info) && time >= targetTime) {
            target = assertion;
            targetTime = time;
        }
    }
    return target;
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

    // Rule 1 (charging): an Insula notification is coming up, so cancel a registered charging element for good.
    // Because this runs on every notification, the owner's replug decision falls out: a later charging
    // registration is cancelled again only when another Insula notice comes up; with no notice up, Apple's
    // charging indicator shows normally (DESIGN-Island-Content.md section 6, Rule 1).
    id target;
    @synchronized (sOITITrackedRegistrations) {
        target = OITIContentRulesFindNewestMatching(^BOOL(NSDictionary *info) {
            return OITIContentRulesIsCharging(info);
        });
        if (target) [sOITITrackedRegistrations removeObjectForKey:target];   // drop it from the table either way
    }
    if (!target) return;   // no charging registration to cancel (nothing is charging, or it is already gone)

    id assertion = target;   // strong for the brief window the drop needs (the table holds it weakly)
    OITIContentRulesDropForGood(assertion, @"charging");

    // Rule 2 (AirPods) is inert until phase 4: its trigger (the AirPods registration plus a configured
    // connection prompt) is not wired in phase 3, and per the owner's decision Apple's AirPods indicator is
    // NOT suppressed when no prompt is configured. The matcher OITIContentRulesIsAirPods above is ready for it.
}
