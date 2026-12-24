// OITIContentQueue.h -- the mediator for the content that can appear in the Island (Island content
// architecture, DESIGN-Island-Content.md sections 5.2 and 13).
//
// Phase 1: a thin facade over the notification presenter's proven path, with the Detailed download element as
// the one feature moved onto it. enqueue calls OITIPresentNoticeElement(info, @"download-progress"); dequeue
// calls OITIRemoveNoticeItem; behaviour is therefore identical to calling those directly.
// Phase 2 (DESIGN-Island-Content.md section 14): the notification and the Hello presentation are routed
// through the queue the same way (enqueueNotificationWithInfo: / enqueueHelloWithInfo: forward to
// OITIPresentNoticeElement with the unchanged reason strings), so the queue is the single presentation entry
// point for all three features while the presenter stays the implementation -- no behaviour change. The queue
// does not yet absorb the presenter's body, and removal stays on OITIRemoveNoticeItem (the presenter's stack
// machinery and the notification-only stack cards drive it). Phase 3 adds the drop rules (filter / invalidate)
// beside Apple's elements.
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

// Phase 2: presents a notification element for `info` through the queue. Returns YES when the element went
// up (the caller fades the stock banner only then), matching OITIPresentNoticeElement(info, @"notification").
- (BOOL)enqueueNotificationWithInfo:(NSDictionary<NSString *, NSString *> *)info;

// Phase 2: presents the Hello animation element for `info` through the queue. Returns YES when it went up
// (the caller persists the cooldown only then), matching OITIPresentNoticeElement(info, @"startup-hello").
- (BOOL)enqueueHelloWithInfo:(NSDictionary<NSString *, NSString *> *)info;

// Phase 4: presents the AirPods "open music app?" prompt for `info` (bundleID, appName, title) through the
// queue -- the same seam the notices use, so it interleaves with them by the queue's policy. Returns YES when
// the element actually went up, which is what lets the AirPods rule drop Apple's indicator only when the prompt
// can be shown (DESIGN-Island-Content.md section 16). Unlike enqueueNotificationWithInfo:, this does NOT run the
// drop rules: Rule 1 is for notices and the prompt is not one, and Rule 1's behaviour must stay exactly as it was.
- (BOOL)enqueuePromptWithInfo:(NSDictionary<NSString *, NSString *> *)info;

// Ends the Detailed download element that is showing, if any, with `reason` (the same reason strings the
// tracker has always used, so OITIDownloadItemRemoved's own-vs-external bookkeeping is unchanged). The
// presenter clears sDownloadItem and runs the removal chain; this only forwards to OITIRemoveNoticeItem.
- (void)dequeueDownloadWithReason:(NSString *)reason;

// The Detailed download item currently showing, or nil. Reads the presenter's sDownloadItem.
@property (nonatomic, readonly, nullable) OITIContentItem *downloadItem;

@end

NS_ASSUME_NONNULL_END