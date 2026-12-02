// OITIContentResearch.xm -- Round 1 of the Island content research (PLANS.md, item 2: "A log-only research build").
//
// LOG ONLY. Nothing here changes what is on screen, what Apple's code does or what OITI does. It is installed only at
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
//   methods   once per class, a few seconds after launch: the methods of the aperture classes whose names suggest registration,
//             removal, promotion or behaviour, with their type encodings, so the next round knows what exists.

#import "Shared/OITIShared.h"
#import "Diagnostics/OITIDiagnostics.h"
#import "IslandNotifications/OITIIslandNotifications.h"

// SAUIElementAssertion (weak, by pointer) -> @{ name, class, time, ours }. The assertion is what registerElement: returns.
static NSMapTable *sContentLive;
static NSString *sContentLastOrder;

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
        if ([object isKindOfClass:[NSString class]]) return [NSString stringWithFormat:@"\"%@\"", object];
        return [NSString stringWithFormat:@"<%@>", NSStringFromClass([object class])];
    }
    return [NSString stringWithFormat:@"%lld", (long long)raw];
}

static BOOL OITIContentSimpleArgType(char kind) {
    return kind != 0 && strchr("@qQiIlLsScCB", kind) != NULL;
}

static void OITIContentHookInvalidate(Class cls, Method method) {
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
            OITIContentNoteInvalidated(receiver, name, @"[]");
        });
    } else if (extra == 1) {
        replacement = imp_implementationWithBlock(^(id receiver, uint64_t a) {
            NSString *args = [NSString stringWithFormat:@"[%@]", OITIContentArgText(kind0, a)];
            ((void (*)(id, SEL, uint64_t))original)(receiver, selector, a);
            OITIContentNoteInvalidated(receiver, name, args);
        });
    } else {
        replacement = imp_implementationWithBlock(^(id receiver, uint64_t a, uint64_t b) {
            NSString *args = [NSString stringWithFormat:@"[%@, %@]", OITIContentArgText(kind0, a), OITIContentArgText(kind1, b)];
            ((void (*)(id, SEL, uint64_t, uint64_t))original)(receiver, selector, a, b);
            OITIContentNoteInvalidated(receiver, name, args);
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
        OITIContentHookInvalidate(assertionClass, methods[i]);
        hooked++;
    }
    if (methods) free(methods);
    if (!hooked) [sLog logTag:@"CONTENT" format:@"no invalidate* method found on SAUIElementAssertion (%u methods of its own); see the methods lines", count];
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
            NSString *list = OITIContentOrderList(result);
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
    NSArray<NSString *> *needles = @[@"luetooth", @"AirPods", @"eadphone", @"Route", @"Hotspot", @"ethering", @"Battery",
                                     @"PowerSource", @"LowPower", @"Charging", @"Charger", @"Headset"];
    [[NSNotificationCenter defaultCenter] addObserverForName:nil object:nil queue:nil usingBlock:^(NSNotification *note) {
        NSString *name = note.name;
        if (!name.length) return;
        BOOL match = NO;
        for (NSString *needle in needles) {
            if ([name rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound) { match = YES; break; }
        }
        if (!match) return;
        NSString *key = [@"note-" stringByAppendingString:name];
        OITLOGGER_LOG_RATED(sLog, 2, @"CONTENT", key, 4, @"NOTE %@ object=%@ keys=[%@]", name,
                            note.object ? NSStringFromClass([note.object class]) : @"nil",
                            [[note.userInfo.allKeys valueForKey:@"description"] componentsJoinedByString:@", "] ?: @"");
    }];
    [sLog logTag:@"CONTENT" format:@"notification probe installed (names containing %@)", [needles componentsJoinedByString:@", "]];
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
    [sLog logTag:@"CONTENT" format:@"Round 1 research hooks (DiagnosticsLevel 2, log only) starting"];
    OITIContentInstallRegisterHook();
    OITIContentInstallInvalidateHooks();
    OITIContentInstallOrderHook();
    OITIContentInstallNotificationProbe();
    OITIContentScheduleMethodLists();
}
