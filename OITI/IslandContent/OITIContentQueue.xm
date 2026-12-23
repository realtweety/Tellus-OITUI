// OITIContentQueue.xm -- see the header. Phase 1 is a facade: every method forwards to the notification
// presenter's existing, device-proven path, so moving the download onto the queue changes no behaviour. The
// value is the seam: phase 2 routes the other features through here, and phase 3 adds the drop rules on top.
//
// This file is .xm (Objective-C++) on purpose, NOT .m: it calls OITIPresentNoticeElement and
// OITIRemoveNoticeItem, which are defined in OITINoticePresenter.xm and so have C++ linkage (mangled
// symbols). A .m file (C linkage) referencing them looks for the unmangled _OITIPresentNoticeElement and
// fails to link ("Undefined symbols") -- exactly what the 2026-12-22 CI build hit. Objective-C++ mangles
// the references to match, the same way OITIDownloadTracker.xm calls them. Do not rename this to .m.

#import "IslandContent/OITIContentQueue.h"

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

- (nullable OITIContentItem *)downloadItem
{
    NSMutableDictionary *item = sDownloadItem;
    if (!item) return nil;
    return [[OITIContentItem alloc] initWithDictionary:item kind:OITIContentKindDownload];
}

@end