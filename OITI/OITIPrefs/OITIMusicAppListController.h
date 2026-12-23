// OITIMusicAppListController.h -- the "Which music app should Insula open?" picker
// (Island content architecture phase 4, DESIGN-Island-Content.md section 16).
//
// A plain view controller (the other Settings pages are plist-driven cards through OITIBaseListController,
// which cannot show a searchable dynamic list) that lists the curated music apps plus every installed app
// under a search bar, so a sideloaded player such as Muriel can be picked. It is pushed from the main
// Insula page by a PSLinkCell whose detail names this class.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OITIMusicAppListController : UIViewController
@end

NS_ASSUME_NONNULL_END
