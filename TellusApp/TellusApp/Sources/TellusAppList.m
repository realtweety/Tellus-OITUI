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
        _icon = icon;   // always nil: enumeration runs off the main thread and must not touch UIKit; the picker loads icons on the main thread via TellusAppIcon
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

// One app's icon, via Apple's private UIKit accessor. nil when called off the main thread, when the accessor
// is unavailable in this process, or when the icon cannot be read.
//
// MAIN-THREAD ONLY. The accessor and [UIScreen mainScreen] are UIKit; calling them off the main thread
// corrupts the heap -- that is exactly what crashed the picker (objc_retain on a freed object while SwiftUI
// built the cells). The guard below turns an off-main mistake into a nil instead of a crash.
UIImage *TellusAppIcon(NSString *bundleID)
{
    if (bundleID.length == 0) return nil;
    if (![NSThread isMainThread]) return nil;
    if (![UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) return nil;
    return [UIImage _applicationIconImageForBundleIdentifier:bundleID format:0 scale:[UIScreen mainScreen].scale];
}

// Apple's own apps and internal services (Settings, Safari, AAUIViewService, AirDropUI,
// CheckerBoardRemoteSetup, ...). The picker exists to choose a music app from the apps the owner actually
// installed, so these are noise. Apple reserves the com.apple. bundle-id prefix, so no legitimate
// third-party or TrollStore-sideloaded app (Muriel, Spotify, ...) can carry it.
static BOOL TellusIsSystemApp(NSString *bundleID)
{
    return [bundleID.lowercaseString hasPrefix:@"com.apple."];
}

// Every non-system app, sorted by display name. System apps (bundle id starts with com.apple.) are filtered
// out -- see TellusIsSystemApp.
//
// THREADING: the app pickers call this OFF the main thread (it can take a moment), so this must touch
// nothing that is main-thread-only. Launch Services (LSApplicationWorkspace) and Foundation (NSBundle) are
// thread-safe and used here; UIKit is NOT. That is why this enumerates bundle ids and names only and does not
// load app icons: icons come from UIKit ([UIScreen mainScreen].scale and the private
// [UIImage _applicationIconImageForBundleIdentifier:...]), and calling UIKit off the main thread corrupts the
// heap. The pickers load icons separately, on the main thread, via TellusAppIcon above.
static NSArray<TellusAppInfo *> *TellusEnumerateApps(BOOL includeSystemApps)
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
        if (!includeSystemApps && TellusIsSystemApp(bundleID)) continue; // the music picker keeps real apps only; the suppression list can name an Apple app (DESIGN-Rule-Pairs.md)
        [result addObject:[[TellusAppInfo alloc] initWithBundleIdentifier:bundleID displayName:(name ?: bundleID) icon:nil]];
    }
    [result sortUsingComparator:^NSComparisonResult(TellusAppInfo *a, TellusAppInfo *b) {
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];
    return result;
}

// Every non-system app, sorted by display name (see the enumerator's comments).
NSArray<TellusAppInfo *> *TellusInstalledApps(void)
{
    return TellusEnumerateApps(NO);
}

// Rule pair 2 (DESIGN-Rule-Pairs.md): every installed app INCLUDING system apps -- the suppression list can
// name an Apple app too (the owner's noisy sources include HIPCharge, com.apple.powerui.smartcharging).
NSArray<TellusAppInfo *> *TellusAllInstalledApps(void)
{
    return TellusEnumerateApps(YES);
}
