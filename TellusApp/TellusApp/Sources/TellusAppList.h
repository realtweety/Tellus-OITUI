// TellusAppList.h -- the list of apps installed on the phone, for the music-app picker's "all apps"
// list (Island content architecture phase 4, DESIGN-Island-Content.md section 16).
//
// Tellus is the only settings UI now (the Insula Settings page is being retired), so the picker that used
// to live in Settings lives here. This enumerates installed apps through LSApplicationWorkspace -- the same
// private API family the Insula tweak already uses -- and is exposed to Swift through the bridging header.
// It is read-only and defensive: every accessor is checked before it is called, a failure returns an empty
// list, and it never throws into the UI.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// One installed app: what the picker shows and stores.
@interface TellusAppInfo : NSObject

@property (nonatomic, copy, readonly) NSString *bundleIdentifier;   // what gets stored in IslandMusicAppBundleID
@property (nonatomic, copy, readonly) NSString *displayName;        // localised name, or the bundle id if none
@property (nonatomic, strong, readonly, nullable) UIImage *icon;    // best effort; nil when it cannot be read

- (instancetype)initWithBundleIdentifier:(NSString *)bundleIdentifier
                             displayName:(NSString *)displayName
                                    icon:(nullable UIImage *)icon;

@end

// Every non-system app, sorted by display name (case-insensitive). System apps -- anything whose bundle id
// starts with com.apple. (Apple's own apps and internal services like AAUIViewService, AirDropUI, ...) -- are
// filtered out; the com.apple. prefix is reserved, so no third-party or sideloaded app is caught by it. Empty
// when the workspace is unavailable or nothing can be read. Call this off the main thread -- it can take a
// moment on a phone with many apps, and it deliberately touches no UIKit.
NSArray<TellusAppInfo *> *TellusInstalledApps(void);

// Rule pair 2 (DESIGN-Rule-Pairs.md): every installed app INCLUDING system apps (com.apple.*), sorted by
// display name -- the suppression list can name an Apple app too (the owner's noisy sources include HIPCharge,
// com.apple.powerui.smartcharging). Same defensive behaviour and the same threading rules as
// TellusInstalledApps: call it off the main thread.
NSArray<TellusAppInfo *> *TellusAllInstalledApps(void);

// One app's icon, via Apple's private UIKit accessor. MAIN-THREAD ONLY: the accessor is UIKit, and UIKit off
// the main thread corrupts the heap (that crashed the picker before). Returns nil when called off the main
// thread, when the accessor is unavailable, or when the icon cannot be read. TellusAppInfo.icon is always nil
// (enumeration runs off the main thread); the picker loads icons through this on the main thread instead.
// (_Nullable, not bare `nullable`: clang only accepts the latter in property/parameter positions.)
UIImage * _Nullable TellusAppIcon(NSString *bundleID);

NS_ASSUME_NONNULL_END
