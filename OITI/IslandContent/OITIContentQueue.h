// OITIContentQueue.h -- the mediator for the content that can appear in the Island (Island content
// architecture, DESIGN-Island-Content.md sections 5.2 and 13).
//
// Phase 1: a thin facade over the notification presenter's proven path, with the Detailed download element as
// the one feature moved onto it. enqueue calls OITIPresentNoticeElement(info, @"download-progress"); dequeue
// calls OITIRemoveNoticeItem; behaviour is therefore identical to calling those directly. Phase 2 moves the
// notifications and the Hello over, at which point the presenter's presentation path is absorbed into the
// queue; phase 3 adds the drop rules (filter / invalidate) beside Apple's elements.
//
// The queue never registers, restyles or re-parents an Apple element, and it does not replace Apple's system.
//
// Main thread only (the presenter's functions are).

#import <Foundation/Foundation.h>

#import "IslandContent/OITIContentItem.h"

NS_ASSUME_NONNULL_BEGIN

@interface OITIContentQueue : NSObject

+ (instancetype)sharedQueue;

// Presents the Detailed download element for `info` (bundleID, appName, title, message) through the queue.
// Returns the item now showing, or nil when the element could not be created or registered (the presenter
// logs why; the caller decides what to do, e.g. the download tracker's retry back-off).
- (nullable OITIContentItem *)enqueueDownloadWithInfo:(NSDictionary<NSString *, NSString *> *)info;

// Ends the Detailed download element that is showing, if any, with `reason` (the same reason strings the
// tracker has always used, so OITIDownloadItemRemoved's own-vs-external bookkeeping is unchanged). The
// presenter clears sDownloadItem and runs the removal chain; this only forwards to OITIRemoveNoticeItem.
- (void)dequeueDownloadWithReason:(NSString *)reason;

// The Detailed download item currently showing, or nil. Reads the presenter's sDownloadItem.
@property (nonatomic, readonly, nullable) OITIContentItem *downloadItem;

@end

NS_ASSUME_NONNULL_END