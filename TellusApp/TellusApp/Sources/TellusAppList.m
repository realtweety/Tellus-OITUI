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
        _icon = icon;   // nil for now -- see the threading note above TellusInstalledApps; icons are a main-thread follow-up
    }
    return self;
}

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

// Every installed app, sorted by display name.
//
// THREADING: the music-app picker calls this OFF the main thread (it can take a moment), so this must touch
// nothing that is main-thread-only. Launch Services (LSApplicationWorkspace) and Foundation (NSBundle) are
// thread-safe and used here; UIKit is NOT. That is why this enumerates bundle ids and names only and does not
// load app icons: icons come from UIKit ([UIScreen mainScreen].scale and the private
// [UIImage _applicationIconImageForBundleIdentifier:...]), and calling UIKit off the main thread corrupts the
// heap -- which crashed Tellus with objc_retain on a freed object the moment SwiftUI rendered the list.
// TellusAppInfo.icon stays nil until icons are loaded on the main thread (a deliberate follow-up).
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
        if ([app isKindOfClass:[NSString class]]) {
            bundleID = app;                       // the collection handed us bundle ids directly
        } else {
            for (NSString *getter in @[@"bundleIdentifier", @"applicationBundleID", @"bundleID"]) {
                bundleID = TellusAppString(app, getter);
                if (bundleID.length) break;
            }
            name = TellusAppDisplayName(app, bundleID);
        }
        if (!bundleID.length) continue;           // no bundle id: nothing to store or launch, skip it
        [result addObject:[[TellusAppInfo alloc] initWithBundleIdentifier:bundleID displayName:(name ?: bundleID) icon:nil]];
    }
    [result sortUsingComparator:^NSComparisonResult(TellusAppInfo *a, TellusAppInfo *b) {
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];
    return result;
}
