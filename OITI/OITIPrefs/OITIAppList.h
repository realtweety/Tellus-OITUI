// OITIAppList.h -- the list of apps installed on the phone, for the music-app picker's "Other app…"
// list (Island content architecture phase 4, DESIGN-Island-Content.md section 16).
//
// The picker offers a curated few normal music apps plus "Other app…", which lists every installed app
// (so sideloaded/TrollStore apps -- the owner uses Muriel -- can be chosen). This enumerates them via
// LSApplicationWorkspace, the same private API OITIOpenApp already uses to launch an app. It is read-only
// and defensive: every accessor is checked before it is called, a failure returns an empty list, and it
// never throws into the Settings UI.
//
// Runs in the Settings process (this is the OITIPrefs bundle), not SpringBoard, so it does not use the
// tweak's logger.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// One installed app: what the picker shows and stores.
@interface OITIAppInfo : NSObject

@property (nonatomic, copy, readonly) NSString *bundleIdentifier;   // what gets stored in IslandMusicAppBundleID
@property (nonatomic, copy, readonly) NSString *displayName;        // localised name, or the bundle id if none
@property (nonatomic, strong, readonly, nullable) UIImage *icon;    // best effort; nil when it cannot be read

- (instancetype)initWithBundleIdentifier:(NSString *)bundleIdentifier
                             displayName:(NSString *)displayName
                                    icon:(nullable UIImage *)icon;

@end

// Every installed app, sorted by display name (case-insensitive). Empty when the workspace is unavailable
// or nothing can be read. Called from the music-app picker.
NSArray<OITIAppInfo *> *OITIInstalledApps(void);

NS_ASSUME_NONNULL_END
