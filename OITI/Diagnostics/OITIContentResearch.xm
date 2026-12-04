// OITIContentResearch.xm -- Rounds 1 and 1b of the Island content research (PLANS.md, item 2: "A log-only research build").
//
// LOG ONLY, with two exceptions that happen only when the AUTO arm file below asks for them: it shows a test notice through the
// same developer path as `touch /tmp/OITIPoC.trigger`, and (round 2) it can then drop the Apple alert the rule matched, by one of
// two methods, to test the queue rules in PLANS.md item 2. Nothing else here changes what is on screen, what Apple's code does or
// what OITI does. It is installed only at
// DiagnosticsLevel 2 (OITIInstallContentResearchHooks is called from the %ctor under `sLog.level >= 2`), so levels 0 and 1 pay
// nothing for it. The question it answers: what is in the Island at a time, who registers it, in what order, and how each
// element leaves (Apple's own: charging, timer, AirPods, hotspot and so on; OITI's own: notices, downloads, the Hello).
//
// Every hook calls the original first and returns its result untouched. Methods are found by name and installed only when the
// type encoding is the expected one, otherwise the log says NOT installed (and for the invalidate family it lists what exists).
// Everything is wrapped in @try. The log tag is CONTENT; the lines are described in DIAGNOSTICS.md.
//
//   REGISTER  every element that is registered with -[SAUISystemApertureManager registerElement:] (Apple's and ours): its
//             identifier (the stable name; Apple's class names can be obfuscated, for example the flashlight), client identifier,
//             layout modes, the behaviours it declares and the set of elements live after it.
//   REMOVE    every call of an invalidate method of SAUIElementAssertion (the registration object), with its arguments, how long
//             the element lived and what is live afterwards.
//   ORDER     the promotion order that SBSystemApertureElementAuthority returns, whenever it changes (not only while an OITI
//             notice is live, which is what the level 1 AUTH line does).
//   NOTE      in-process notifications (NSNotificationCenter) whose name mentions Bluetooth, AirPods, headphones, routes,
//             hotspot, battery, power or charging: only the name, the posting object's class and the userInfo KEYS, never values.
//             Darwin (notify_post) notifications are not observed here.
//   CALL      (round 1b) every call of the private methods that probably remove or invalidate an element, on the aperture manager
//             and the presentable manager, with the elements named. Round 1 showed that SAUIElementAssertion's invalidate method
//             is not how elements end.
//   ALERTDURATION  (round 1b) the value -[SAUISystemApertureManager alertingDurationForHost:] returns (the 3.0 s of Round 1's log).
//   AUTO      (round 1b) the arm file /tmp/OITIContentAuto.arm: one line `<rule> <delay in ms> [filter|invalidate]`, rule = charging,
//             airpods, timer, nowplaying, hotspot, activity or any. When the next Apple element that matches registers, the developer test notice is
//             shown after the delay (once per write of the file), so the overlap can be tested without timing anything by hand.
//   DROP      (round 2, only with the third word) when that test notice registers, the Apple element the rule matched is dropped:
//             `filter` removes it from the promotion order SBSystemApertureElementAuthority returns, for as long as its registration
//             lives (the ORDER line then says filtered=[...]); `invalidate` calls -invalidateWithReason:layoutModeChangeReason: on its
//             registration, the call OITI's own elements end with. Only that one element, only for the auto notice, only at level 2.
//   methods   once per class, a few seconds after launch: the methods of the aperture classes whose names suggest registration,
//             removal, promotion or behaviour, with their type encodings, so the next round knows what exists.

#import <objc/message.h>
#import <sys/stat.h>
#import "Shared/OITIShared.h"
#import "Diagnostics/OITIDiagnostics.h"
#import "IslandNotifications/OITIIslandNotifications.h"

// SAUIElementAssertion (weak, by pointer) -> @{ name, class, time, ours }. The assertion is what registerElement: returns.
static NSMapTable *sContentLive;
static NSString *sContentLastOrder;

// Round 2: dropping an Apple alert (an experiment, only when the arm file has a third word).
static NSString *sContentPendingMode;      // @"filter" or @"invalidate"; set when the rule matches, used when the auto notice registers
static id sContentPendingAssertion;        // strong until the drop is done or discarded
static __weak id sContentPendingElement;
static NSString *sContentPendingName;
static CFAbsoluteTime sContentPendingTime;
static BOOL sContentAutoNoticeFired;       // the auto notice has been asked for; its registration triggers the drop
static NSHashTable *sContentDropped;       // elements removed from the promotion order (weak, by pointer)

// ---- Small readers ----------------------------------------------------------------------------

static NSNumber *OITIContentNumber(id object, NSString *key) {
    id value = OITIKVCObject(object, key);
    return [value isKindOfClass:[NSNumber class]] ? (NSNumber *)value : nil;
}

// The stable name of an element: its elementIdentifier string. OITI's own elements answer with a stub object whose `value` is
// the string. Falls back to the class name (Apple's class names can be random, so the identifier is the one to trust).
static NSString *OITIContentElementName(id element) {
    if (!element) return @"(nil)";
    id identifier = OITIKVCObject(element, @"elementIdentifier");
    if ([identifier isKindOfClass:[NSString class]]) return identifier;
    id value = identifier ? OITIKVCObject(identifier, @"value") : nil;
    if ([value isKindOfClass:[NSString class]]) return value;
    return [NSString stringWithFormat:@"class:%@", NSStringFromClass([element class])];
}

static NSString *OITIContentFlag(id element, NSString *selectorName) {
    BOOL available = NO;
    BOOL value = OITISafeBool(element, selectorName, &available);
    return available ? (value ? @"Y" : @"N") : @"?";
}

static NSString *OITIContentLiveList(void) {
    NSMutableArray<NSDictionary *> *infos = [NSMutableArray array];
    @synchronized (sContentLive) {
        for (id key in sContentLive.keyEnumerator) {
            NSDictionary *info = [sContentLive objectForKey:key];
            if (info) [infos addObject:info];
        }
    }
    [infos sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"time"] compare:b[@"time"]];
    }];
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSDictionary *info in infos) [names addObject:info[@"name"]];
    return [NSString stringWithFormat:@"[%@]", [names componentsJoinedByString:@", "]];
}

static NSString *OITIContentOrderList(id elements) {
    if (![elements isKindOfClass:[NSArray class]]) return elements ? OITIObjectSummary(elements) : @"nil";
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (id element in (NSArray *)elements) [names addObject:OITIContentElementName(element)];
    return [NSString stringWithFormat:@"[%@]", [names componentsJoinedByString:@", "]];
}

// An object as short text: strings in quotes, a registration object by the element it belongs to, an element by its name.
static NSString *OITIContentDescribe(id object) {
    if (!object) return @"nil";
    if ([object isKindOfClass:[NSString class]]) return [NSString stringWithFormat:@"\"%@\"", object];
    NSDictionary *info = nil;
    @synchronized (sContentLive) { info = [sContentLive objectForKey:object]; }
    if (info) return [NSString stringWithFormat:@"assertion(%@)", info[@"name"]];
    if ([object respondsToSelector:NSSelectorFromString(@"elementIdentifier")]) return [NSString stringWithFormat:@"element(%@)", OITIContentElementName(object)];
    return [NSString stringWithFormat:@"<%@>", NSStringFromClass([object class])];
}

// ---- AUTO (arm file) ---------------------------------------------------------------------------

static NSString * const kOITIContentArmPath = @"/tmp/OITIContentAuto.arm";
static int64_t sContentArmConsumedMtimeNs;

static int64_t OITIContentFileMtimeNs(NSString *path) {
    struct stat st;
    if (stat(path.fileSystemRepresentation, &st) != 0) return 0;
    return (int64_t)st.st_mtimespec.tv_sec * 1000000000LL + (int64_t)st.st_mtimespec.tv_nsec;
}

static BOOL OITIContentAutoMatches(NSString *rule, NSString *name, NSString *client) {
    if ([rule isEqualToString:@"charging"]) return [name isEqualToString:@"SBChargingSystemApertureElementProvider"];
    if ([rule isEqualToString:@"airpods"]) return [client isEqualToString:@"com.apple.BluetoothUIService"];
    if ([rule isEqualToString:@"timer"]) return [name isEqualToString:@"systemApertureElementIdentifierTimer"];
    if ([rule isEqualToString:@"nowplaying"]) return [name isEqualToString:@"systemApertureElementIdentifierNowPlaying"];
    if ([rule isEqualToString:@"hotspot"]) return [name hasPrefix:@"SBSystemApertureStatusBarPillElement"] && [name containsString:@"tethering"];
    if ([rule isEqualToString:@"activity"]) return [name hasPrefix:@"activity:"];
    if ([rule isEqualToString:@"any"]) return ![name isEqualToString:@"systemApertureElementIdentifierLock"] && ![name isEqualToString:@"SBRecordingIndicatorSystemApertureElement"];
    return NO;
}

// Called for every registration that is not ours. Armed by writing the arm file; a file that was already there at launch does
// nothing, and one write fires once (the file's modification time is remembered, so a file owned by root, which SpringBoard
// cannot delete, does not fire again).
static void OITIContentMaybeAutoFire(NSString *name, NSString *client, id element, id assertion) {
    int64_t mtime = OITIContentFileMtimeNs(kOITIContentArmPath);
    if (mtime == 0 || mtime == sContentArmConsumedMtimeNs) return;
    NSString *text = [NSString stringWithContentsOfFile:kOITIContentArmPath encoding:NSUTF8StringEncoding error:nil];
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *part in [text componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]) {
        if (part.length) [parts addObject:part];
    }
    NSString *rule = parts.firstObject.lowercaseString;
    if (!rule.length) return;
    NSArray<NSString *> *known = @[@"charging", @"airpods", @"timer", @"nowplaying", @"hotspot", @"activity", @"any"];
    if (![known containsObject:rule]) {
        sContentArmConsumedMtimeNs = mtime;
        OITLOGGER_LOG(sLog, 2, @"CONTENT", @"AUTO arm file not understood (rule \"%@\"; use charging, airpods, timer, nowplaying, hotspot, activity or any); ignored", rule);
        return;
    }
    if (!OITIContentAutoMatches(rule, name, client)) return;   // stays armed for the next registration
    sContentArmConsumedMtimeNs = mtime;
    long delayMs = parts.count > 1 ? MAX(0L, MIN(10000L, parts[1].integerValue)) : 1000L;
    NSString *mode = parts.count > 2 ? parts[2].lowercaseString : nil;
    if (mode.length && ![mode isEqualToString:@"filter"] && ![mode isEqualToString:@"invalidate"]) {
        OITLOGGER_LOG(sLog, 2, @"CONTENT", @"AUTO mode \"%@\" not understood (use filter or invalidate); no drop", mode);
        mode = nil;
    }
    if (mode.length && element && assertion) {
        sContentPendingMode = mode;
        sContentPendingAssertion = assertion;
        sContentPendingElement = element;
        sContentPendingName = name;
        sContentPendingTime = CFAbsoluteTimeGetCurrent();
    } else {
        sContentPendingMode = nil;
        sContentPendingAssertion = nil;
        sContentPendingElement = nil;
        sContentPendingName = nil;
        mode = nil;
    }
    sContentAutoNoticeFired = NO;
    OITLOGGER_LOG(sLog, 2, @"CONTENT", @"AUTO rule '%@' matched %@ (client %@): test notice in %ld ms%@", rule, name, client ?: @"?", delayMs,
                  mode ? [NSString stringWithFormat:@", then drop it by %@", mode] : @"");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)delayMs * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        OITLOGGER_LOG(sLog, 2, @"CONTENT", @"AUTO firing the test notice now (rule '%@', %@) live=%@", rule, name, OITIContentLiveList());
        sContentAutoNoticeFired = YES;
        OITIRunPoCElement(@"content-auto");
    });
}

// Called when the auto notice registers (OITI's own element): drops the Apple element the rule matched, by the method in the arm file.
static void OITIContentPerformPendingDrop(void) {
    NSString *mode = sContentPendingMode;
    id assertion = sContentPendingAssertion;
    id element = sContentPendingElement;
    NSString *name = sContentPendingName;
    CFAbsoluteTime age = CFAbsoluteTimeGetCurrent() - sContentPendingTime;
    sContentPendingMode = nil;
    sContentPendingAssertion = nil;
    sContentPendingElement = nil;
    sContentPendingName = nil;
    if (!mode.length) return;
    if (!element || !assertion || age > 25.0) {
        OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP %@ skipped for %@: target %@ (age %.1fs)", mode, name, element ? @"too old" : @"already gone", age);
        return;
    }
    if ([mode isEqualToString:@"filter"]) {
        @synchronized (sContentDropped) { [sContentDropped addObject:element]; }
        OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP filter: %@ is removed from the promotion order from now on, until its registration ends; live=%@",
                      name, OITIContentLiveList());
        return;
    }
    OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP invalidate: ending the registration of %@ on the next turn of the main queue; live=%@", name, OITIContentLiveList());
    dispatch_async(dispatch_get_main_queue(), ^{
        SEL selector = NSSelectorFromString(@"invalidateWithReason:layoutModeChangeReason:");
        if (![assertion respondsToSelector:selector]) {
            OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP invalidate: %@ has no invalidateWithReason:layoutModeChangeReason:", name);
            return;
        }
        @try {
            ((void (*)(id, SEL, id, long long))objc_msgSend)(assertion, selector, @"OITI", 0LL);
            OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP invalidate: the call for %@ returned; live=%@", name, OITIContentLiveList());
        } @catch (NSException *exception) {
            OITLOGGER_LOG(sLog, 2, @"CONTENT", @"DROP invalidate: the call for %@ raised %@", name, exception.name);
        }
    });
}

// ---- REGISTER ----------------------------------------------------------------------------------

static void OITIContentNoteRegistered(id element, id assertion) {
    @try {
        NSString *name = OITIContentElementName(element);
        BOOL ours = OITIIsOurElement(element);
        NSDictionary *info = @{ @"name": name,
                                @"class": NSStringFromClass([element class]) ?: @"?",
                                @"time": @(CFAbsoluteTimeGetCurrent()),
                                @"ours": @(ours) };
        if (assertion) {
            @synchronized (sContentLive) { [sContentLive setObject:info forKey:assertion]; }
        }
        id client = OITIKVCObject(element, @"clientIdentifier");
        SEL durationSelector = NSSelectorFromString(@"preferredAlertingDuration:");
        OITLOGGER_LOG(sLog, 2, @"CONTENT",
            @"REGISTER %@ class=%@ client=%@ layout pref=%@ min=%@ max=%@ alert=%@ indicator=%@ activity=%@ alertDurationMethod=%@ ours=%d assertion=%@ live=%@",
            name, info[@"class"], [client isKindOfClass:[NSString class]] ? client : @"?",
            OITIContentNumber(element, @"preferredLayoutMode"), OITIContentNumber(element, @"minimumSupportedLayoutMode"),
            OITIContentNumber(element, @"maximumSupportedLayoutMode"),
            OITIContentFlag(element, @"hasAlertBehavior"), OITIContentFlag(element, @"hasIndicatorBehavior"),
            OITIContentFlag(element, @"hasActivityBehavior"),
            [element respondsToSelector:durationSelector] ? @"yes" : @"no", ours,
            assertion ? NSStringFromClass([assertion class]) : @"nil", OITIContentLiveList());
        if (!ours) {
            OITIContentMaybeAutoFire(name, [client isKindOfClass:[NSString class]] ? client : nil, element, assertion);
        } else if (sContentAutoNoticeFired) {
            sContentAutoNoticeFired = NO;
            OITIContentPerformPendingDrop();
        }
    } @catch (NSException *exception) {
        // Research must never break a registration.
    }
}

static void OITIContentInstallRegisterHook(void) {
    Class managerClass = NSClassFromString(@"SAUISystemApertureManager");
    SEL selector = NSSelectorFromString(@"registerElement:");
    Method method = managerClass ? class_getInstanceMethod(managerClass, selector) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    if (!encoding || strcmp(encoding, "@24@0:8@16") != 0) {
        [sLog logTag:@"CONTENT" format:@"hook registerElement: NOT installed: method=%d encoding=%s", method != NULL, encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = imp_implementationWithBlock(^id(id receiver, id element) {
        id result = ((id (*)(id, SEL, id))original)(receiver, selector, element);
        OITIContentNoteRegistered(element, result);
        return result;
    });
    class_replaceMethod(managerClass, selector, replacement, encoding);
    [sLog logTag:@"CONTENT" format:@"hook registerElement: installed on SAUISystemApertureManager (encoding %s)", encoding];
}

// ---- REMOVE ------------------------------------------------------------------------------------

static void OITIContentNoteInvalidated(id assertion, NSString *methodName, NSString *args) {
    @try {
        NSDictionary *info = nil;
        @synchronized (sContentLive) {
            info = [sContentLive objectForKey:assertion];
            if (info) [sContentLive removeObjectForKey:assertion];
        }
        if (info) {
            double lived = CFAbsoluteTimeGetCurrent() - [info[@"time"] doubleValue];
            OITLOGGER_LOG(sLog, 2, @"CONTENT", @"REMOVE %@ class=%@ via -%@ args=%@ lived=%.1fs ours=%d live=%@",
                          info[@"name"], info[@"class"], methodName, args, lived, [info[@"ours"] boolValue], OITIContentLiveList());
        } else {
            OITLOGGER_LOG(sLog, 2, @"CONTENT", @"REMOVE (not tracked: registered before the hooks, or already removed by a nested call) via -%@ args=%@ live=%@",
                          methodName, args, OITIContentLiveList());
        }
    } @catch (NSException *exception) {
    }
}

// An argument as text. Only objects and plain integers are accepted by the installer below, so '@' is a string or an object
// (class name) and everything else is the integer the caller passed.
static NSString *OITIContentArgText(char kind, uint64_t raw) {
    if (kind == '@') {
        if (!raw) return @"nil";
        __unsafe_unretained id object = (__bridge id)(void *)raw;
        return OITIContentDescribe(object);
    }
    return [NSString stringWithFormat:@"%lld", (long long)raw];
}

static BOOL OITIContentSimpleArgType(char kind) {
    return kind != 0 && strchr("@qQiIlLsScCB", kind) != NULL;
}

// A call of a traced (not removal-tracking) method: logged with the arguments named, at most 6 a second per method.
static void OITIContentNoteHooked(Class cls, BOOL tracksRemoval, id receiver, NSString *methodName, NSString *args) {
    if (tracksRemoval) {
        OITIContentNoteInvalidated(receiver, methodName, args);
        return;
    }
    @try {
        OITLOGGER_LOG_RATED(sLog, 2, @"CONTENT", ([@"call-" stringByAppendingString:methodName]), 6,
                            @"CALL -[%@ %@] args=%@ live=%@", NSStringFromClass(cls), methodName, args, OITIContentLiveList());
    } @catch (NSException *exception) {
    }
}

// Hooks a void method with up to two object or integer arguments. tracksRemoval = YES treats it as the end of the element's
// registration (REMOVE, and the live set is updated); NO only logs the call (CALL).
static void OITIContentHookMethod(Class cls, Method method, BOOL tracksRemoval) {
    SEL selector = method_getName(method);
    NSString *name = NSStringFromSelector(selector);
    const char *encoding = method_getTypeEncoding(method);
    NSMethodSignature *signature = nil;
    @try { signature = encoding ? [NSMethodSignature signatureWithObjCTypes:encoding] : nil; } @catch (NSException *exception) { signature = nil; }
    NSUInteger extra = signature ? signature.numberOfArguments - 2 : 99;
    BOOL returnsVoid = signature && signature.methodReturnType[0] == 'v';
    char kind0 = 0, kind1 = 0;
    if (extra >= 1 && extra <= 2) {
        kind0 = [signature getArgumentTypeAtIndex:2][0];
        if (extra == 2) kind1 = [signature getArgumentTypeAtIndex:3][0];
    }
    BOOL argsOK = extra == 0 || (OITIContentSimpleArgType(kind0) && (extra == 1 || OITIContentSimpleArgType(kind1)));
    if (!returnsVoid || extra > 2 || !argsOK) {
        [sLog logTag:@"CONTENT" format:@"hook -%@ on %@ NOT installed: unsupported shape (encoding %s)", name, NSStringFromClass(cls), encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement;
    if (extra == 0) {
        replacement = imp_implementationWithBlock(^(id receiver) {
            ((void (*)(id, SEL))original)(receiver, selector);
            OITIContentNoteHooked(cls, tracksRemoval, receiver, name, @"[]");
        });
    } else if (extra == 1) {
        replacement = imp_implementationWithBlock(^(id receiver, uint64_t a) {
            NSString *args = [NSString stringWithFormat:@"[%@]", OITIContentArgText(kind0, a)];
            ((void (*)(id, SEL, uint64_t))original)(receiver, selector, a);
            OITIContentNoteHooked(cls, tracksRemoval, receiver, name, args);
        });
    } else {
        replacement = imp_implementationWithBlock(^(id receiver, uint64_t a, uint64_t b) {
            NSString *args = [NSString stringWithFormat:@"[%@, %@]", OITIContentArgText(kind0, a), OITIContentArgText(kind1, b)];
            ((void (*)(id, SEL, uint64_t, uint64_t))original)(receiver, selector, a, b);
            OITIContentNoteHooked(cls, tracksRemoval, receiver, name, args);
        });
    }
    class_replaceMethod(cls, selector, replacement, encoding);
    [sLog logTag:@"CONTENT" format:@"hook -%@ installed on %@ (encoding %s)", name, NSStringFromClass(cls), encoding];
}

static void OITIContentInstallInvalidateHooks(void) {
    Class assertionClass = NSClassFromString(@"SAUIElementAssertion");
    if (!assertionClass) {
        [sLog logTag:@"CONTENT" format:@"invalidate hooks NOT installed: SAUIElementAssertion not found"];
        return;
    }
    unsigned int count = 0;
    Method *methods = class_copyMethodList(assertionClass, &count);
    int hooked = 0;
    for (unsigned int i = 0; i < count; i++) {
        NSString *name = NSStringFromSelector(method_getName(methods[i]));
        if (![name hasPrefix:@"invalidate"]) continue;
        OITIContentHookMethod(assertionClass, methods[i], YES);
        hooked++;
    }
    if (methods) free(methods);
    if (!hooked) [sLog logTag:@"CONTENT" format:@"no invalidate* method found on SAUIElementAssertion (%u methods of its own); see the methods lines", count];
}

// ---- CALL (round 1b) -----------------------------------------------------------------------------
// The methods named in Round 1's `methods` lines that probably remove or invalidate an element. Each is installed only with
// the exact encoding seen there.

static void OITIContentInstallTraceHooks(void) {
    static const struct { const char *className; const char *selector; const char *encoding; } targets[] = {
        { "SAUISystemApertureManager", "_removeAssertionForElement:", "v24@0:8@16" },
        { "SAUISystemApertureManager", "_elementAssertionDidInvalidate:", "v24@0:8@16" },
        { "SAUISystemApertureManager", "_addInvalidatedAssertion:forElement:", "v32@0:8@16@24" },
        { "SAUISystemApertureManager", "_removeInvalidatedAssertionForElement:", "v24@0:8@16" },
        { "SAUISystemApertureManager", "_removeElementViewController:", "v24@0:8@16" },
        { "SAUISystemApertureManager", "_purgeRemovedElementViewControllers", "v16@0:8" },
        { "SBSystemAperturePresentableManager", "_registerElement:", "v24@0:8@16" },
        { "SBSystemAperturePresentableManager", "_invalidateElement:withReason:", "v32@0:8@16@24" },
        { "SBSystemAperturePresentableManager", "_noteElementDidInvalidate:reason:", "v32@0:8@16@24" },
        { "SBSystemAperturePresentableManager", "_removeAssertionForElement:", "v24@0:8@16" },
        { "SBSystemAperturePresentableManager", "_removePresentableForElement:", "v24@0:8@16" },
    };
    for (size_t i = 0; i < sizeof targets / sizeof targets[0]; i++) {
        Class cls = NSClassFromString([NSString stringWithUTF8String:targets[i].className]);
        SEL selector = sel_registerName(targets[i].selector);
        Method method = cls ? class_getInstanceMethod(cls, selector) : NULL;
        const char *encoding = method ? method_getTypeEncoding(method) : NULL;
        if (!encoding || strcmp(encoding, targets[i].encoding) != 0) {
            [sLog logTag:@"CONTENT" format:@"hook -[%s %s] NOT installed: method=%d encoding=%s (wanted %s)", targets[i].className,
             targets[i].selector, method != NULL, encoding ?: "(none)", targets[i].encoding];
            continue;
        }
        OITIContentHookMethod(cls, method, NO);
    }
}

// -[SAUISystemApertureManager alertingDurationForHost:] returns a double: the value is logged next to the host, at most 3 a
// second, and returned untouched.
static void OITIContentInstallAlertDurationHook(void) {
    Class managerClass = NSClassFromString(@"SAUISystemApertureManager");
    SEL selector = NSSelectorFromString(@"alertingDurationForHost:");
    Method method = managerClass ? class_getInstanceMethod(managerClass, selector) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    if (!encoding || strcmp(encoding, "d24@0:8@16") != 0) {
        [sLog logTag:@"CONTENT" format:@"hook alertingDurationForHost: NOT installed: method=%d encoding=%s", method != NULL, encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = imp_implementationWithBlock(^double(id receiver, id host) {
        double value = ((double (*)(id, SEL, id))original)(receiver, selector, host);
        @try {
            id element = OITIKVCObject(host, @"element");
            OITLOGGER_LOG_RATED(sLog, 2, @"CONTENT", @"alert-duration", 3, @"ALERTDURATION %.2fs host=%@ element=%@",
                                value, host ? NSStringFromClass([host class]) : @"nil", element ? OITIContentDescribe(element) : @"?");
        } @catch (NSException *exception) {
        }
        return value;
    });
    class_replaceMethod(managerClass, selector, replacement, encoding);
    [sLog logTag:@"CONTENT" format:@"hook alertingDurationForHost: installed on SAUISystemApertureManager (encoding %s)", encoding];
}

// ---- ORDER -------------------------------------------------------------------------------------

static void OITIContentInstallOrderHook(void) {
    Class authorityClass = NSClassFromString(@"SBSystemApertureElementAuthority");
    SEL selector = NSSelectorFromString(@"elementsOrderedByPromotionFromTemporallyOrderedElements:withPreviousOrdering:");
    Method method = authorityClass ? class_getInstanceMethod(authorityClass, selector) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    if (!encoding || strcmp(encoding, "@32@0:8@16@24") != 0) {
        [sLog logTag:@"CONTENT" format:@"hook promotion order NOT installed: method=%d encoding=%s", method != NULL, encoding ?: "(none)"];
        return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = imp_implementationWithBlock(^id(id receiver, id elements, id previous) {
        id result = ((id (*)(id, SEL, id, id))original)(receiver, selector, elements, previous);
        @try {
            // Round 2: an element that was dropped by the `filter` method is taken out of the order the authority returns.
            NSMutableArray<NSString *> *filteredNames = nil;
            if (sContentDropped.count && [result isKindOfClass:[NSArray class]]) {
                NSMutableArray *kept = [NSMutableArray array];
                for (id element in (NSArray *)result) {
                    BOOL dropped;
                    @synchronized (sContentDropped) { dropped = [sContentDropped containsObject:element]; }
                    if (dropped) {
                        if (!filteredNames) filteredNames = [NSMutableArray array];
                        [filteredNames addObject:OITIContentElementName(element)];
                    } else {
                        [kept addObject:element];
                    }
                }
                if (filteredNames) result = [kept copy];
            }
            NSString *list = [OITIContentOrderList(result) stringByAppendingString:
                              filteredNames ? [NSString stringWithFormat:@" filtered=[%@]", [filteredNames componentsJoinedByString:@", "]] : @""];
            if (![list isEqualToString:sContentLastOrder]) {
                sContentLastOrder = list;
                OITLOGGER_LOG(sLog, 2, @"CONTENT", @"ORDER %@ (candidates %@)", list, OITIContentOrderList(elements));
            }
        } @catch (NSException *exception) {
        }
        return result;
    });
    class_replaceMethod(authorityClass, selector, replacement, encoding);
    [sLog logTag:@"CONTENT" format:@"hook promotion order installed on SBSystemApertureElementAuthority (encoding %s)", encoding];
}

// ---- NOTE (in-process notifications) -----------------------------------------------------------

static void OITIContentInstallNotificationProbe(void) {
    // Round 1's probe matched too much (about 3,500 lines in two hours: battery estimates, route changes and Bluetooth battery
    // levels). From round 1b only the names that showed a real event are kept, plus a few name fragments for events not yet seen.
    NSSet<NSString *> *exact = [NSSet setWithArray:@[@"BluetoothDeviceConnectSuccessNotification", @"BluetoothDeviceDisconnectSuccessNotification",
                                                     @"BluetoothAccessoryInEarStatusNotification", @"SBBluetoothConnectionChangedNotification",
                                                     @"UIDeviceBatteryStateDidChangeNotification", @"AVAudioSessionRouteChangeNotification"]];
    NSArray<NSString *> *needles = @[@"Hotspot", @"ethering", @"LowPower", @"LowBattery", @"PowerAlert"];
    [[NSNotificationCenter defaultCenter] addObserverForName:nil object:nil queue:nil usingBlock:^(NSNotification *note) {
        NSString *name = note.name;
        if (!name.length) return;
        BOOL match = [exact containsObject:name];
        for (NSString *needle in needles) {
            if (match) break;
            if ([name rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound) match = YES;
        }
        if (!match) return;
        NSString *key = [@"note-" stringByAppendingString:name];
        OITLOGGER_LOG_RATED(sLog, 2, @"CONTENT", key, 4, @"NOTE %@ object=%@ keys=[%@]", name,
                            note.object ? NSStringFromClass([note.object class]) : @"nil",
                            [[note.userInfo.allKeys valueForKey:@"description"] componentsJoinedByString:@", "] ?: @"");
    }];
    [sLog logTag:@"CONTENT" format:@"notification probe installed (%lu exact names; fragments %@)", (unsigned long)exact.count, [needles componentsJoinedByString:@", "]];
}

// ---- methods lists -----------------------------------------------------------------------------

static void OITIContentLogMethods(NSString *className, NSArray<NSString *> *needles) {
    Class cls = NSClassFromString(className);
    if (!cls) {
        [sLog logTag:@"CONTENT" format:@"methods %@: class not found", className];
        return;
    }
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    NSMutableArray<NSString *> *matches = [NSMutableArray array];
    for (unsigned int i = 0; i < count; i++) {
        NSString *name = NSStringFromSelector(method_getName(methods[i]));
        for (NSString *needle in needles) {
            if ([name rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound) {
                const char *encoding = method_getTypeEncoding(methods[i]);
                [matches addObject:[NSString stringWithFormat:@"%@{%s}", name, encoding ?: ""]];
                break;
            }
        }
    }
    if (methods) free(methods);
    [sLog logTag:@"CONTENT" format:@"methods %@ (%lu of %u own instance methods match)", className, (unsigned long)matches.count, count];
    for (NSUInteger i = 0; i < matches.count; i += 3) {
        NSRange range = NSMakeRange(i, MIN((NSUInteger)3, matches.count - i));
        [sLog logTag:@"CONTENT" format:@"methods %@: %@", className, [[matches subarrayWithRange:range] componentsJoinedByString:@" "]];
    }
}

// One class every 1.5 s, so the logger's backlog limit does not drop lines.
static void OITIContentScheduleMethodLists(void) {
    NSArray<NSString *> *classes = @[@"SAUISystemApertureManager", @"SBSystemApertureController", @"SAUIElementAssertion",
                                     @"SBSystemApertureElementAuthority", @"SBSystemAperturePresentableManager"];
    NSArray<NSString *> *needles = @[@"egister", @"nvalidate", @"emove", @"ismiss", @"romot", @"ssertion", @"lert", @"ehavior"];
    for (NSUInteger i = 0; i < classes.count; i++) {
        NSString *className = classes[i];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((6.0 + 1.5 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            OITIContentLogMethods(className, needles);
        });
    }
}

// ---- Entry point -------------------------------------------------------------------------------

void OITIInstallContentResearchHooks(void) {
    if (sContentLive) return;
    sContentLive = [NSMapTable mapTableWithKeyOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsOpaquePersonality
                                         valueOptions:NSPointerFunctionsStrongMemory];
    sContentDropped = [NSHashTable hashTableWithOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsOpaquePersonality];
    [sLog logTag:@"CONTENT" format:@"Round 2 research hooks (DiagnosticsLevel 2) starting"];
    OITIContentInstallRegisterHook();
    OITIContentInstallInvalidateHooks();
    OITIContentInstallTraceHooks();
    OITIContentInstallAlertDurationHook();
    OITIContentInstallOrderHook();
    OITIContentInstallNotificationProbe();
    sContentArmConsumedMtimeNs = OITIContentFileMtimeNs(kOITIContentArmPath);   // a file already there does not fire
    [sLog logTag:@"CONTENT" format:@"AUTO ready: write `<rule> <delay ms> [filter|invalidate]` to %@ (rules: charging, airpods, timer, nowplaying, hotspot, activity, any)", kOITIContentArmPath];
    OITIContentScheduleMethodLists();
}
