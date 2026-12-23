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

// Every installed app, sorted by display name (case-insensitive). Empty when the workspace is unavailable
// or nothing can be read. Call this off the main thread -- it can take a moment on a phone with many apps.
NSArray<TellusAppInfo *> *TellusInstalledApps(void);

NS_ASSUME_NONNULL_END
