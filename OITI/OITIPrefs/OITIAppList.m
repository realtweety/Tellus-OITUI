#import "OITIAppList.h"

#import <objc/message.h>
#import <objc/runtime.h>

@implementation OITIAppInfo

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
// in every process. The tweak uses the same method in SpringBoard (see OITINoticeViews.xm / OITINoticeStackCards.xm).
@interface UIImage (OITIAppListIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

// Read a zero-argument string getter safely: only when the object answers it and it returns a string.
static NSString *OITIAppString(id object, NSString *name)
{
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    if (![object respondsToSelector:selector]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

// Read a zero-argument UIImage getter safely.
static UIImage *OITIAppImage(id object, NSString *name)
{
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    if (![object respondsToSelector:selector]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:[UIImage class]] ? value : nil;
}

// An app's icon from its bundle id alone, via Apple's private UIImage accessor (the verified path this
// project already uses elsewhere). nil when the accessor is not available in this process.
static UIImage *OITIAppIconForBundleID(NSString *bundleID)
{
    if (bundleID.length && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        return [UIImage _applicationIconImageForBundleIdentifier:bundleID format:0 scale:[UIScreen mainScreen].scale];
    }
    return nil;
}

// An app's display name: the proxy object's name getter if it has one, else the installed bundle's
// Info.plist (a public API), else nil so the caller can fall back to the bundle id.
static NSString *OITIAppDisplayName(id app, NSString *bundleID)
{
    for (NSString *name in @[@"localizedName", @"displayName", @"name"]) {
        NSString *value = OITIAppString(app, name);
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

NSArray<OITIAppInfo *> *OITIInstalledApps(void)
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

    NSMutableArray<OITIAppInfo *> *result = [NSMutableArray arrayWithCapacity:apps.count];
    for (id app in apps) {
        NSString *bundleID = nil;
        NSString *name = nil;
        UIImage *icon = nil;
        if ([app isKindOfClass:[NSString class]]) {
            bundleID = app;                       // the collection handed us bundle ids directly
        } else {
            for (NSString *getter in @[@"bundleIdentifier", @"applicationBundleID", @"bundleID"]) {
                bundleID = OITIAppString(app, getter);
                if (bundleID.length) break;
            }
            name = OITIAppDisplayName(app, bundleID);
            icon = OITIAppImage(app, @"iconImage") ?: OITIAppImage(app, @"icon");
        }
        if (!bundleID.length) continue;           // no bundle id: nothing to store or launch, skip it
        if (!icon) icon = OITIAppIconForBundleID(bundleID);
        [result addObject:[[OITIAppInfo alloc] initWithBundleIdentifier:bundleID displayName:(name ?: bundleID) icon:icon]];
    }
    [result sortUsingComparator:^NSComparisonResult(OITIAppInfo *a, OITIAppInfo *b) {
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];
    return result;
}
