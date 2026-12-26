// OITIContentQueue.xm -- see the header. The queue is a facade: every method forwards to the notification
// presenter's existing, device-proven path, so moving a feature onto the queue changes no behaviour. Phase 1
// routed the Detailed download; phase 2 (DESIGN-Island-Content.md section 14) routes the notification and the
// Hello the same way, making the queue the single presentation entry point for all three. Phase 3 adds the
// drop rules (filter / invalidate) on top.
//
// This file is .xm (Objective-C++) on purpose, NOT .m: it calls OITIPresentNoticeElement and
// OITIRemoveNoticeItem, which are defined in OITINoticePresenter.xm and so have C++ linkage (mangled
// symbols). A .m file (C linkage) referencing them looks for the unmangled _OITIPresentNoticeElement and
// fails to link ("Undefined symbols") -- exactly what the 2026-12-22 CI build hit. Objective-C++ mangles
// the references to match, the same way OITIDownloadTracker.xm calls them. Do not rename this to .m.

#import "IslandContent/OITIContentQueue.h"
#import "IslandContent/OITIContentRules.h"   // phase 3: the drop rules, evaluated when a notification is about to present

#import "Shared/OITIShared.h"   // OITIPresentNoticeElement, OITIRemoveNoticeItem, sDownloadItem

@implementation OITIContentQueue

+ (instancetype)sharedQueue
{
    static OITIContentQueue *queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = [[self alloc] init];
    });
    return queue;
}

- (nullable OITIContentItem *)enqueueDownloadWithInfo:(NSDictionary<NSString *, NSString *> *)info
{
    // OITIPresentNoticeElement sets sDownloadItem itself when the Detailed element goes up, so on success the
    // current download item is readable straight back. On failure sDownloadItem stays nil and we return nil.
    if (OITIPresentNoticeElement(info, @"download-progress")) {
        return self.downloadItem;
    }
    return nil;
}

- (void)dequeueDownloadWithReason:(NSString *)reason
{
    // Mirrors the tracker's old "if (sDownloadItem) OITIRemoveNoticeItem(sDownloadItem, reason)" exactly,
    // including the reason strings, so OITIDownloadItemRemoved's own-vs-external handling is unchanged.
    NSMutableDictionary *item = sDownloadItem;
    if (item) OITIRemoveNoticeItem(item, reason);
}

- (BOOL)enqueueNotificationWithInfo:(NSDictionary<NSString *, NSString *> *)info
{
    // Quiet hours (rule pair 3, DESIGN-Rule-Pairs.md): the gate is checked first -- quiet hours subsumes the
    // suppression list (nothing presents at all). Dropped, not held: quiet hours does not filter inflow the
    // way Focus does, so a hold would mean a stale flood when the window ends (the design doc's pair-3 table).
    if (OITIContentGateIsActive()) {
        [sLog logLevel:1 tag:@"RULES" format:@"notice held back: quiet hours active"];
        return NO;
    }
    // Rule pair 2 (DESIGN-Rule-Pairs.md): an app on the owner's suppression list keeps its notifications off
    // the Island. Checked before the rule table, so a suppressed notice never triggers the yields either;
    // returning NO is the queue's existing "not presented" contract -- OITIHandleBannerRequest then leaves
    // the stock banner alone ("only fade the stock banner when our element really went up").
    if (OITIContentRulesSuppressesNotification(info[@"bundleID"])) return NO;
    // Phase 3: an Insula notification is about to present, so the drop rules get their chance to act (Rule 1
    // cancels a registered charging element). A no-op unless islandQueuingEnabled is on; it never blocks or
    // changes the presentation below.
    OITIContentRulesNoticeAboutToPresent();
    // Phase 2: a thin forward, the same reason string OITIHandleBannerRequest used to pass directly, so every
    // branch inside the presenter (stack, timeout, tap/swipe, the download-sparing eviction rule) runs as before.
    return OITIPresentNoticeElement(info, @"notification");
}

- (BOOL)enqueueHelloWithInfo:(NSDictionary<NSString *, NSString *> *)info
{
    // Quiet hours (rule pair 3): the gate skips the Hello inside the window (skip, not hold -- the design
    // doc's pair-3 table). The Hello's own launch checks the gate and logs the skip; this is the safety net
    // for any other path.
    if (OITIContentGateIsActive()) return NO;
    // Phase 2: a thin forward with the unchanged "startup-hello" reason, so the Hello's video card, its timeout
    // and its tap-to-Settings action are built exactly as they were when OITIStartupHello.xm called directly.
    return OITIPresentNoticeElement(info, @"startup-hello");
}

- (BOOL)enqueuePromptWithInfo:(NSDictionary<NSString *, NSString *> *)info
{
    // Phase 4: a thin forward with the "airpod-prompt" reason. The presenter builds it notice-style (the music
    // app's icon + name + "Open [app]?") and gives its tap the action that opens the chosen app. The YES/NO is
    // what the AirPods rule uses to decide whether Apple's indicator may be dropped: only when this went up.
    // The drop rules are deliberately NOT run here -- Rule 1 belongs to notices (see the header).
    //
    // Quiet hours (rule pair 3): inside the window the prompt is inert and Apple's indicator stays -- the 22
    // Dec principle (a prompt that cannot be answered must not eat a system alert) applied to the gate: the
    // AirPods rule reads this NO and leaves the indicator alone.
    if (OITIContentGateIsActive()) return NO;
    return OITIPresentNoticeElement(info, @"airpod-prompt");
}

- (nullable OITIContentItem *)downloadItem
{
    NSMutableDictionary *item = sDownloadItem;
    if (!item) return nil;
    return [[OITIContentItem alloc] initWithDictionary:item kind:OITIContentKindDownload];
}

@end