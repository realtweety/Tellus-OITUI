#import "TellusAppList.h"

#import <objc/message.h>
#import <objc/runtime.h>

@implementation TellusAppInfo

- (instancetype)initWithBundleIdentifier:(NSString *)bundleIdentifier
                             displayName:(NSString *)displayName
                                    icon:(UIImage *)icon
{
    self = [super init];
    if (self) {
        _bundleIdentifier = [bundleIdentifier copy];
        NSString *name = [displayName copy];
        _displayName = name.length ? name : [bundleIdentifier copy];   // never show an empty row
        _icon = icon;
    }
    return self;
}

@end

// Apple's private UIImage accessor for an installed app's icon, given only its bundle id. Declared here so
// the compiler knows the selector; the call site guards it with respondsToSelector: because it is not present
// in every process. The Insula tweak uses the same method in SpringBoard.
@interface UIImage (TellusAppListIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

// Read a zero-argument string getter safely: only when the object answers it and it returns a string.
static NSString *TellusAppString(id object, NSString *name)
{
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    if (![object respondsToSelector:selector]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

// Read a zero-argument UIImage getter safely.
static UIImage *TellusAppImage(id object, NSString *name)
{
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    if (![object respondsToSelector:selector]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:[UIImage class]] ? value : nil;
}

// An app's icon from its bundle id alone, via Apple's private UIImage accessor. nil when the accessor is
// not available in this process.
static UIImage *TellusAppIconForBundleID(NSString *bundleID)
{
    if (bundleID.length && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        return [UIImage _applicationIconImageForBundleIdentifier:bundleID format:0 scale:[UIScreen mainScreen].scale];
    }
    return nil;
}

// An app's display name: the proxy object's name getter if it has one, else the installed bundle's
// Info.plist (a public API), else nil so the caller can fall back to the bundle id.
static NSString *TellusAppDisplayName(id app, NSString *bundleID)
{
    for (NSString *name in @[@"localizedName", @"displayName", @"name"]) {
        NSString *value = TellusAppString(app, name);
        if (value.length) return value;
    }
    NSBundle *bundle = [NSBundle bundleWithIdentifier:bundleID];
    if (bundle) {
        NSString *value = [bundle objectForInfoDictionaryKey:@"CFBundleDisplayName"];
        if (![value isKindOfClass:[NSString class]] || ![(NSString *)value length]) {
            value = [bundle objectForInfoDictionaryKey:@"CFBundleName"];
        }
        if ([value isKindOfClass:[NSString class]] && [(NSString *)value length]) return value;
    }
    return nil;
}

NSArray<TellusAppInfo *> *TellusInstalledApps(void)
{
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    if (!workspaceClass) return @[];
    SEL defaultWorkspace = NSSelectorFromString(@"defaultWorkspace");
    if (![workspaceClass respondsToSelector:defaultWorkspace]) return @[];
    id workspace = ((id (*)(id, SEL))objc_msgSend)(workspaceClass, defaultWorkspace);
    if (!workspace) return @[];

    // allApplications()/installedApplications() normally return app proxy objects; allBundleIdentifiers
    // returns the bundle ids as strings. Each is checked before use, and the loop below handles both shapes.
    NSArray *apps = nil;
    for (NSString *name in @[@"allApplications", @"installedApplications", @"allBundleIdentifiers"]) {
        SEL selector = NSSelectorFromString(name);
        if (![workspace respondsToSelector:selector]) continue;
        id result = ((id (*)(id, SEL))objc_msgSend)(workspace, selector);
        if ([result isKindOfClass:[NSArray class]] && [(NSArray *)result count] > 0) { apps = result; break; }
    }
    if (apps.count == 0) return @[];

    NSMutableArray<TellusAppInfo *> *result = [NSMutableArray arrayWithCapacity:apps.count];
    for (id app in apps) {
        NSString *bundleID = nil;
        NSString *name = nil;
        UIImage *icon = nil;
        if ([app isKindOfClass:[NSString class]]) {
            bundleID = app;                       // the collection handed us bundle ids directly
        } else {
            for (NSString *getter in @[@"bundleIdentifier", @"applicationBundleID", @"bundleID"]) {
                bundleID = TellusAppString(app, getter);
                if (bundleID.length) break;
            }
            name = TellusAppDisplayName(app, bundleID);
            icon = TellusAppImage(app, @"iconImage") ?: TellusAppImage(app, @"icon");
        }
        if (!bundleID.length) continue;           // no bundle id: nothing to store or launch, skip it
        if (!icon) icon = TellusAppIconForBundleID(bundleID);
        [result addObject:[[TellusAppInfo alloc] initWithBundleIdentifier:bundleID displayName:(name ?: bundleID) icon:icon]];
    }
    [result sortUsingComparator:^NSComparisonResult(TellusAppInfo *a, TellusAppInfo *b) {
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];
    return result;
}
