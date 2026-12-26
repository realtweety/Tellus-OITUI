// OITIDownloadTracker.xm -- the download tracker, the Minimal pill window and the simulated test download (OITI download progress).
//
// Moved from Tweak.xm unchanged in the v0.3.0 module split (round 2, DownloadProgress). The download settings that the
// preferences reload (Shared/OITIPreferences.xm) writes are defined here (they were file-level statics at the top of Tweak.xm) and declared
// in OITIDownloadProgress.h. The Island element of the Detailed look is created by the notification presenter (IslandNotifications/),
// which keeps sDownloadItem, sDownloadShownAt and sDownloadDropCount; the tracker reads and updates them.

#import "Shared/OITIShared.h"
#import "DownloadProgress/OITIDownloadProgress.h"
#import "IslandNotifications/OITIIslandNotifications.h"
#import "IslandContent/OITIContentQueue.h"
#import "IslandContent/OITIContentRules.h"

// The download settings (DownloadProgressEnabled and the keys below), written by the preferences reload (Shared/OITIPreferences.xm).
BOOL sDownloadProgressEnabled;          // DownloadProgressEnabled (default NO)
BOOL sDownloadAppStoreEnabled;          // DownloadAppStoreEnabled (default NO): feed the tracker from App Store downloads
BOOL sDownloadBrowserEnabled;           // DownloadBrowserEnabled (default NO): feed the tracker from Arc Search downloads (OITIBrowserSource.xm)
BOOL sDownloadTestFractionOnly;         // DownloadTestFractionOnly (default NO, defaults write only): the test download reports a percentage only
BOOL sDownloadCompletionHapticEnabled;  // DownloadCompletionHaptic (default NO; "Completion Haptic" under Download Progress, 0.4.2): a haptic when a download ends; forced off by Apple Mode
CGFloat sDownloadIdleAfterMB = 0;       // DownloadIdleAfterMB: return the Island to idle after this many MB downloaded, 0 = never
CGFloat sDownloadIdleAfterSeconds = 0;  // DownloadIdleAfterSeconds: the same after this long on screen, 0 = never
CGFloat sDownloadIdleAfterPercent = 0;  // DownloadIdleAfterPercent: the same after this percentage (1 to 99) is reached, 0 = never; works for every download
CGFloat sDownloadTestSizeMB = 800;      // DownloadTestSizeMB: size of the test download
NSInteger sDownloadStyle = 0;           // DownloadProgressStyle: 0 minimal (default), 1 detailed
CGFloat sDownloadPillWidth = 296;         // DownloadPillWidth: the Minimal pill, in points (never narrower than the Island plus a margin)
CGFloat sDownloadPillBottomPadding = 10;  // DownloadPillBottomPadding: space under the content
CGFloat sDownloadPillNudgeY = 0;          // DownloadPillNudgeY: moves the pill up or down from the Island's top

// =============================================================================================
// MARK: Download progress (the tracker, the Minimal pill and the Detailed element; the App Store source is below)
// =============================================================================================
// A small tracker that takes bytes from any source and drives one Island element. Everything here runs on the main
// thread. Sources call OITIDownloadUpdate while a download runs and OITIDownloadFinish when it ends.

static NSMutableDictionary<NSString *, NSMutableDictionary *> *sDownloads;   // id -> title, bundleID, downloaded, total, speed, lastBytes, lastTime
static NSTimer *sDownloadTimer;
static BOOL sDownloadCollapsed = NO;            // dismissed or limit reached: stays away until a new download starts
static CFAbsoluteTime sDownloadNextPresentAttempt = 0;
static NSUInteger sDownloadCompleteGeneration = 0;

// Defined below, next to the view updates; the pill's tap handler and the refresh path need it.
static NSString *OITIDownloadHeaderText(NSDictionary *snapshot);
static void OITIDownloadLogExpandedGeometry(NSDictionary *item, NSString *when);

// The Detailed element's expansion state (DESIGN-Simultaneous-Downloads.md): toggling RE-PRESENTS the element,
// because the in-place content swap could not grow Apple's card (measured 25 Dec 2026: a 140 pt list inside a
// 94 pt card, laid out at the card origin). Resets when no download is running.
static BOOL sDownloadExpandedRequested = NO;

static NSString *OITIDownloadBytesText(double bytes) {
    return [NSByteCountFormatter stringFromByteCount:(long long)MAX(0.0, bytes) countStyle:NSByteCountFormatterCountStyleFile];
}

// Totals over every tracked download, or nil when none is running. A download is either byte-based (OITIDownloadUpdate) or
// fraction-only (OITIDownloadUpdateFraction, for sources such as the App Store that only know a percentage). When any
// download is fraction-only the snapshot is in fraction mode: `fraction` is the mean over all downloads, sizes and speed
// are not shown, and `eta` is the longest estimate (-1 unless every download is fraction-only and moving).
static NSDictionary *OITIDownloadSnapshot(void) {
    if (!sDownloads.count) return nil;
    double downloaded = 0, total = 0, speed = 0, fractionSum = 0, etaMax = 0;
    BOOL totalKnown = YES, anyFraction = NO, allFraction = YES, allPaused = YES, etaKnown = YES, allInstalling = YES;
    NSString *title = nil, *bundleID = nil, *appName = nil;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    for (NSDictionary *download in sDownloads.allValues) {
        double itemDownloaded = [download[@"downloaded"] doubleValue];
        double size = [download[@"total"] doubleValue];
        downloaded += itemDownloaded;
        if (size > 0) total += size; else totalKnown = NO;
        speed += [download[@"speed"] doubleValue];
        if ([download[@"fractionOnly"] boolValue]) {
            anyFraction = YES;
            double fraction = [download[@"fraction"] doubleValue];
            fractionSum += fraction;
            double rate = [download[@"fractionRate"] doubleValue];
            BOOL stalled = now - [download[@"fractionChangeTime"] doubleValue] > 20.0;
            if ([download[@"installing"] boolValue]) {
                // Installing: no estimate is needed from this one (the others, if any, still decide it).
            } else if (rate > 0 && fraction < 1.0 && !stalled && ![download[@"paused"] boolValue]) {
                etaMax = MAX(etaMax, (1.0 - fraction) / rate);
            } else {
                etaKnown = NO;
            }
        } else {
            allFraction = NO;
            etaKnown = NO;
            fractionSum += size > 0 ? MIN(1.0, itemDownloaded / size) : 0.0;
        }
        if (![download[@"paused"] boolValue]) allPaused = NO;
        if (![download[@"installing"] boolValue]) allInstalling = NO;
        if (!title) { title = download[@"title"]; bundleID = download[@"bundleID"]; appName = download[@"appName"]; }
    }
    return @{ @"count": @(sDownloads.count), @"downloaded": @(downloaded), @"total": @(totalKnown ? total : 0.0),
              @"speed": @(speed), @"title": title ?: @"Download", @"appName": appName ?: @"", @"bundleID": bundleID ?: @"",
              @"fractionMode": @(anyFraction), @"fraction": @(fractionSum / (double)sDownloads.count), @"paused": @(allPaused), @"installing": @(allInstalling),
              @"eta": @(allFraction && etaKnown ? etaMax : -1.0) };
}

// "~45 s left", "~7 min left", "~1 h 5 min left"; empty when the estimate is unknown.
static NSString *OITIDownloadETAText(double seconds) {
    if (!isfinite(seconds) || seconds < 0) return @"";
    if (seconds < 60.0) return [NSString stringWithFormat:@"~%d s left", MAX(5, (int)(ceil(seconds / 5.0) * 5.0))];
    int minutes = (int)ceil(seconds / 60.0);
    if (minutes < 60) return [NSString stringWithFormat:@"~%d min left", minutes];
    return [NSString stringWithFormat:@"~%d h %d min left", minutes / 60, minutes % 60];
}

// ---- The Minimal look: OITI's own pill ----------------------------------------------------------
// Apple's layouts cannot hold this design. The compact and wide layouts are two slots either side of the sensor (the
// owner's screenshot of the wide build showed only the icon and the percentage, none of the body), and the expanded
// layout adds the sensor row above its body. So the Minimal look is drawn by OITI: a black capsule in a window of its
// own at the top centre, above the Island's window. Touches outside the pill fall through. Its width, height and
// distance from the top are settings, so the size can be tuned on the phone without a rebuild. Portrait only.
// Ending rows still held (increment C): a download that ended while others keep running stays a visible
// Done/Cancelled row for its moment, then leaves. Newest first; pruned by expiry in OITIDownloadRowData.
static NSMutableArray<NSMutableDictionary *> *sDownloadEndingRows = nil;

// One dictionary per running download for the expanded list (DESIGN-Simultaneous-Downloads.md): the row view is
// pure presentation, so all of its text is built here. Held ending rows come first, then the running downloads,
// most-advanced first (the view caps the list). The contract: identifier, bundleID (empty when unknown),
// titleLine, percentText, detailText, fraction, completed, cancelled, and for held rows expiresAt.
NSArray<NSDictionary *> *OITIDownloadRowData(void) {
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (sDownloadEndingRows.count) {
        NSMutableArray<NSMutableDictionary *> *kept = [NSMutableArray arrayWithCapacity:sDownloadEndingRows.count];
        for (NSMutableDictionary *ghost in sDownloadEndingRows) {
            if ([ghost[@"expiresAt"] doubleValue] > now) [kept addObject:ghost];
        }
        sDownloadEndingRows = kept;
    }
    NSMutableArray<NSDictionary *> *live = [NSMutableArray arrayWithCapacity:sDownloads.count];
    for (NSString *identifier in sDownloads) {
        NSDictionary *download = sDownloads[identifier];
        BOOL fractionOnly = [download[@"fractionOnly"] boolValue];
        BOOL paused = [download[@"paused"] boolValue];
        BOOL installing = [download[@"installing"] boolValue];
        double fraction = 0;
        NSString *percentText = @"…";
        NSString *detailText = @"";
        if (fractionOnly) {
            fraction = [download[@"fraction"] doubleValue];
            percentText = [NSString stringWithFormat:@"%d%%", (int)floor(fraction * 100.0 + 0.0001)];
            detailText = paused ? @"Paused" : (installing ? @"Installing…" : @"Downloading");
        } else {
            double downloadedBytes = [download[@"downloaded"] doubleValue];
            double total = [download[@"total"] doubleValue];
            fraction = total > 0 ? MIN(1.0, downloadedBytes / total) : 0.0;
            if (total > 0) percentText = [NSString stringWithFormat:@"%d%%", (int)floor(fraction * 100.0 + 0.0001)];
            NSMutableArray<NSString *> *parts = [NSMutableArray array];
            [parts addObject:total > 0 ? [NSString stringWithFormat:@"%@ of %@", OITIDownloadBytesText(downloadedBytes), OITIDownloadBytesText(total)]
                                       : OITIDownloadBytesText(downloadedBytes)];
            double speed = [download[@"speed"] doubleValue];
            if (speed > 0) [parts addObject:[NSString stringWithFormat:@"%@/s", OITIDownloadBytesText(speed)]];
            if (!paused && !installing && speed > 0 && total > downloadedBytes) {
                double eta = (total - downloadedBytes) / speed;
                if (isfinite(eta) && eta >= 1.0) [parts addObject:OITIDownloadETAText(eta)];
            }
            detailText = paused ? @"Paused" : (installing ? @"Installing…" : [parts componentsJoinedByString:@" · "]);
        }
        NSString *appName = download[@"appName"];
        NSString *title = download[@"title"];
        NSString *titleLine = appName.length ? [NSString stringWithFormat:@"%@ · %@", appName, title.length ? title : @"Download"]
                                             : (title.length ? title : identifier);
        NSString *bundleID = [download[@"bundleID"] isKindOfClass:[NSString class]] ? download[@"bundleID"] : @"";
        [live addObject:@{ @"identifier": identifier,
                           @"bundleID": bundleID,
                           @"titleLine": titleLine,
                           @"percentText": percentText,
                           @"detailText": detailText,
                           @"fraction": @(fraction),
                           @"completed": @NO,
                           @"cancelled": @NO }];
    }
    [live sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        double fa = [a[@"fraction"] doubleValue], fb = [b[@"fraction"] doubleValue];
        if (fa != fb) return fa > fb ? NSOrderedAscending : NSOrderedDescending;   // most advanced first
        return [a[@"titleLine"] localizedCaseInsensitiveCompare:b[@"titleLine"]];   // stable, alphabetical tie-break
    }];
    NSMutableArray<NSDictionary *> *rows = [NSMutableArray arrayWithCapacity:sDownloadEndingRows.count + live.count];
    [rows addObjectsFromArray:sDownloadEndingRows ?: @[]];   // the ending rows lead (the sketch's Done row on top)
    [rows addObjectsFromArray:live];
    return rows;
}

NSUInteger OITIDownloadTrackedCount(void) {
    return sDownloads.count;
}

// The headline and percentage the collapsed display shows -- the expanded list's header is fed the same pair, so
// its first painted frame (before the next tick) is already right.
NSDictionary *OITIDownloadAggregateText(void) {
    NSDictionary *snapshot = OITIDownloadSnapshot();
    if (!snapshot) return @{ @"header": @"", @"percent": @"" };
    BOOL fractionMode = [snapshot[@"fractionMode"] boolValue];
    double total = [snapshot[@"total"] doubleValue];
    double fraction = fractionMode ? [snapshot[@"fraction"] doubleValue]
                                   : (total > 0 ? [snapshot[@"downloaded"] doubleValue] / total : 0.0);
    NSString *percent = (fractionMode || total > 0) ? [NSString stringWithFormat:@"%d%%", (int)floor(fraction * 100.0 + 0.0001)] : @"…";
    return @{ @"header": OITIDownloadHeaderText(snapshot) ?: @"", @"percent": percent };
}

// The Detailed element's expansion, requested from a tap, the dev trigger or the self-collapse: the element is
// RE-PRESENTED with the requested state (a fresh registration measures and places the taller content -- the
// proven presentation path), because the in-place swap could not grow Apple's card. Expanding needs 2+ tracked
// downloads; below that the request is ignored.
void OITIDownloadRequestExpansion(BOOL on) {
    if (on == sDownloadExpandedRequested) return;
    if (on && sDownloads.count < 2) return;   // the expansion exists only while several downloads are tracked
    sDownloadExpandedRequested = on;
    if (sDownloadItem) {
        [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"restyle"];   // "restyle" is one of ours: no collapse
        sDownloadNextPresentAttempt = 0;   // present the new state at once
    }
    OITIDownloadsRefresh();
}

// The level-1 geometry dump: the list's own description plus the frames of the stack, the element host and the
// card container they all sit in -- the numbers a remote device check needs to verify placement (DIAGNOSTICS.md).
static void OITIDownloadLogExpandedGeometry(NSDictionary *item, NSString *when) {
    OITIDownloadExpandedView *list = item[@"downloadExpandedView"];
    UIView *stack = (UIView *)item[@"secondaryView"];
    UIView *host = stack.superview;
    while (host && ![NSStringFromClass([host class]) isEqualToString:@"SAUIElementView"]) host = host.superview;
    UIView *card = host.superview;
    while (card && [NSStringFromClass([card class]) rangeOfString:@"ContainerView"].location == NSNotFound) card = card.superview;
    if ([list isKindOfClass:[OITIDownloadExpandedView class]]) {
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"EXPANDED GEOMETRY (%@): %@", when, [list geometryDescription]];
    }
    [sLog logLevel:1 tag:@"DOWNLOAD" format:@"EXPANDED GEOMETRY (%@): stack %@ | host %@ | card %@",
     when, OITIViewDiag(stack), OITIViewDiag(host), OITIViewDiag(card)];
}

static void OITIDownloadPillSwiped(void);

static UIWindowLevel OITIDownloadPillWindowLevel(void) {
    UIWindowLevel level = UIWindowLevelAlert + 1000.0;
    for (UIView *view in sLiveApertureWindows.allObjects) {
        if ([view isKindOfClass:[UIWindow class]]) level = MAX(level, ((UIWindow *)view).windowLevel + 1.0);
    }
    return level;
}

// SpringBoard's windows belong to a window scene. A window created without one can be "visible" yet never drawn on
// iOS 16, so the pill's window is built in the same scene as the Island's own window (the most reliable match), or in any
// window scene the application knows.
static UIWindowScene *OITIDownloadPillWindowScene(void) {
    for (UIView *view in sLiveApertureWindows.allObjects) {
        UIWindowScene *scene = [view isKindOfClass:[UIWindow class]] ? ((UIWindow *)view).windowScene : nil;
        if (scene) return scene;
    }
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) return (UIWindowScene *)scene;
    }
    return nil;
}

// ---- Where the Island is -------------------------------------------------------------------------
// The pill covers the Island, so it needs the Island's rectangle on screen: its top, its height (the "sensor row" the pill
// keeps clear at its own top, like the expanded Island) and its width and centre. The Island's own pill view
// (SBSystemApertureContainerView, the rounded black shape) is looked for in the Island's windows and converted to screen
// coordinates, which includes OITI's position and scale transforms. If none is on screen (the Island is idle and not
// drawn on a phone without the hardware) or it looks wrong, the rectangle is computed from the stock idle size (125 x
// 36.667 window units) times the Island Size sliders and the window's scale, and the top comes from a constant.
static const CGFloat kOITIIslandStockWidth = 125.0;
static const CGFloat kOITIIslandStockHeight = 36.667;
static const CGFloat kOITIIslandFallbackTop = 11.0;

static void OITICollectIslandRects(UIView *view, Class containerClass, NSUInteger depth, NSMutableArray<NSValue *> *rects) {
    if (containerClass && [view isKindOfClass:containerClass]) {
        if (!view.hidden && view.alpha > 0.01) {
            CGRect rect = [[UIScreen mainScreen].coordinateSpace convertRect:view.bounds fromCoordinateSpace:view];
            if (rect.size.width > 20.0 && rect.size.height > 10.0) [rects addObject:[NSValue valueWithCGRect:rect]];
        }
        return;   // not inside the pill
    }
    if (depth >= 8) return;
    for (UIView *subview in view.subviews) OITICollectIslandRects(subview, containerClass, depth + 1, rects);
}

// Sets *rectOut to the Island pill in screen points and says where it came from.
static void OITIIslandPillRect(CGRect *rectOut, NSString **sourceOut) {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    Class containerClass = NSClassFromString(@"SBSystemApertureContainerView");
    NSMutableArray<NSValue *> *rects = [NSMutableArray array];
    CGFloat scaleX = 1.0, scaleY = 1.0;
    BOOL haveScale = NO;
    for (UIView *view in sLiveApertureWindows.allObjects) {
        if (![view isKindOfClass:[UIWindow class]] || view.hidden) continue;
        OITICollectIslandRects(view, containerClass, 0, rects);
        if (!haveScale && view.transform.a > 0.1 && view.transform.d > 0.1) {
            scaleX = view.transform.a;
            scaleY = view.transform.d;
            haveScale = YES;
        }
    }
    CGFloat computedWidth = kOITIIslandStockWidth * sMetricsSensorX * scaleX;
    CGFloat computedHeight = kOITIIslandStockHeight * sMetricsSensorY * scaleY;

    // The topmost candidate (the widest if two start at the same height).
    CGRect best = CGRectNull;
    for (NSValue *value in rects) {
        CGRect rect = value.CGRectValue;
        if (CGRectIsNull(best) || rect.origin.y < best.origin.y - 1.0 ||
            (fabs(rect.origin.y - best.origin.y) <= 1.0 && rect.size.width > best.size.width)) best = rect;
    }
    BOOL plausible = !CGRectIsNull(best) && best.size.width >= 60.0 && best.size.width <= screen.width - 20.0 &&
                     best.origin.y >= -5.0 && best.origin.y <= 80.0 && best.size.height >= 20.0;
    if (plausible) {
        // An expanded Island is far taller than the sensor row; only its top and centre are of use then.
        CGFloat height = best.size.height <= 80.0 ? best.size.height : computedHeight;
        *rectOut = CGRectMake(best.origin.x, best.origin.y, best.size.width, height);
        *sourceOut = [NSString stringWithFormat:@"the Island's pill view (%lu candidate%@)", (unsigned long)rects.count, rects.count == 1 ? @"" : @"s"];
        return;
    }
    *rectOut = CGRectMake((screen.width - computedWidth) / 2.0, kOITIIslandFallbackTop, computedWidth, computedHeight);
    *sourceOut = [NSString stringWithFormat:@"computed from the stock size (%lu candidates, none usable)", (unsigned long)rects.count];
}

@interface OITIDownloadPillController : UIViewController
@end
@implementation OITIDownloadPillController
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end

@interface OITIDownloadPillWindow : UIWindow
@end
@implementation OITIDownloadPillWindow
// Only the pill takes touches; everything else goes to whatever is underneath.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return (hit == self || hit == self.rootViewController.view) ? nil : hit;
}
@end



@implementation OITIDownloadPill {
    OITIDownloadPillWindow *_window;
    UIView *_pill;
    BOOL _dismissed;
    NSString *_geometryNote;
    OITIDownloadExpandedView *_expandedView;   // created lazily on the first expansion (DESIGN-Simultaneous-Downloads.md)
    BOOL _expanded;
}
- (CGAffineTransform)collapsedTransform {
    // About a third of the height and half the width, kept at the top edge, like the Island growing from its idle size.
    return CGAffineTransformMake(0.5, 0, 0, 0.35, 0, -_pill.bounds.size.height * 0.325);
}
- (instancetype)init {
    if ((self = [super init])) {
        UIWindowScene *scene = OITIDownloadPillWindowScene();
        _window = scene ? [[OITIDownloadPillWindow alloc] initWithWindowScene:scene]
                        : [[OITIDownloadPillWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        _window.backgroundColor = [UIColor clearColor];
        OITIDownloadPillController *controller = [[OITIDownloadPillController alloc] init];
        controller.view.backgroundColor = [UIColor clearColor];
        _window.rootViewController = controller;
        _level = OITIDownloadPillWindowLevel();
        _window.windowLevel = _level;
        _pill = [[UIView alloc] initWithFrame:CGRectZero];
        _pill.backgroundColor = [UIColor blackColor];
        _pill.layer.cornerCurve = kCACornerCurveContinuous;
        _content = [[OITIMinimalDownloadView alloc] initWithFrame:CGRectZero];
        [_pill addSubview:_content];
        [controller.view addSubview:_pill];
        UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swiped)];
        swipe.direction = UISwipeGestureRecognizerDirectionUp;
        [_pill addGestureRecognizer:swipe];
        // Tap (not swipe): with 2+ downloads tracked it grows the pill into the per-download list; inside the
        // list a row opens its app and anywhere else collapses it. The swipe-up still dismisses everything.
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(pillTapped:)];
        [_pill addGestureRecognizer:tap];
        [self relayout];
    }
    return self;
}
- (void)swiped { OITIDownloadPillSwiped(); }

// Tap: collapsed with 2+ downloads tracked -> grow into the list; expanded -> a running row opens its app and
// anywhere else collapses (DESIGN-Simultaneous-Downloads.md).
- (void)pillTapped:(UITapGestureRecognizer *)gesture {
    if (_expanded && _expandedView) {
        NSString *bundleID = [_expandedView bundleIDAtPoint:[gesture locationInView:_expandedView]];
        if (bundleID.length) {
            [sLog logLevel:1 tag:@"DOWNLOAD" format:@"pill: a row was tapped, opening %@", bundleID];
            OITIOpenApp(bundleID);
            return;
        }
        [self setExpanded:NO];
        return;
    }
    if (sDownloads.count >= 2) [self setExpanded:YES];
}

- (void)setExpanded:(BOOL)on {
    if (on == _expanded) return;
    if (on && sDownloads.count < 2) return;   // the expansion exists only while several downloads are tracked
    if (!CGAffineTransformIsIdentity(_pill.transform)) {
        // Mid present/dismiss spring: relayout would be skipped -- retry on the next turn of the main queue.
        dispatch_async(dispatch_get_main_queue(), ^{ [self setExpanded:on]; });
        return;
    }
    if (on && !_expandedView) {
        _expandedView = [[OITIDownloadExpandedView alloc] initWithFrame:CGRectZero];
        _expandedView.hidden = YES;
        [_pill addSubview:_expandedView];
    }
    if (on) {
        // Feed it the current data first, so the first painted frame already has the right height.
        NSDictionary *snapshot = OITIDownloadSnapshot();
        double fraction = [snapshot[@"fraction"] doubleValue];
        NSString *percent = [NSString stringWithFormat:@"%d%%", (int)floor(fraction * 100.0 + 0.0001)];
        NSString *header = OITIDownloadHeaderText(snapshot);
        [_expandedView updateWithHeader:header.length ? header : @"downloads" percent:percent rows:OITIDownloadRowData()];
    }
    _expanded = on;
    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    void (^changes)(void) = ^{
        self->_content.hidden = on;
        self->_content.alpha = on ? 0.0 : 1.0;
        self->_expandedView.hidden = !on;
        [self relayout];
    };
    if (reduceMotion) {
        changes();
    } else {
        [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseInOut
                         animations:changes completion:nil];
    }
    [sLog logLevel:1 tag:@"DOWNLOAD" format:@"pill %@ (%lu download%@ tracked)", on ? @"expanded" : @"collapsed",
     (unsigned long)sDownloads.count, sDownloads.count == 1 ? @"" : @"s"];
    if (on && _expandedView) {
        // Where the list and its rows actually landed (the pill's relayout is synchronous, so this is settled).
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"pill geometry: pill %@ list %@ | %@",
         NSStringFromCGRect(_pill.frame), NSStringFromCGRect(_expandedView.frame), [_expandedView geometryDescription]];
    }
}

- (void)updateExpandedWithHeader:(NSString *)header percent:(NSString *)percent {
    if (!_expanded || !_expandedView) return;
    [_expandedView updateWithHeader:header percent:percent rows:OITIDownloadRowData()];
    [self relayout];   // the row count may have changed; relayout is a no-op mid-spring
}
// One line describing why the pill is or is not on screen. Written right after it is shown and again 0.8 s later.
- (void)logState:(NSString *)when {
    CALayer *shown = _pill.layer.presentationLayer;
    [sLog logLevel:1 tag:@"DOWNLOAD" format:@"pill %@: window hidden=%d scene=%@ level=%.0f key=%d pillWindowMatches=%d pill hidden=%d alpha=%.2f onScreenFrame=%@ | %@",
     when, _window.hidden, _window.windowScene ? NSStringFromClass([_window.windowScene class]) : @"none", (double)_window.windowLevel,
     _window.isKeyWindow, _pill.window == _window, _pill.hidden, _pill.alpha, shown ? NSStringFromCGRect(shown.frame) : @"none",
     _geometryNote ?: @"no geometry"];
}
- (void)relayout {
    if (!CGAffineTransformIsIdentity(_pill.transform)) return;   // mid-animation: the next refresh will do it
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGRect island = CGRectZero;
    NSString *source = nil;
    OITIIslandPillRect(&island, &source);

    // The pill starts at the Island's top, is centred on it and wide enough to cover it. Its top row is the Island's own
    // height and stays empty (the sensor row of the expanded Island); the content sits under it.
    CGFloat rowHeight = MAX(24.0, MIN(60.0, island.size.height));
    CGFloat width = MAX(MAX(200.0, sDownloadPillWidth), island.size.width + 32.0);
    width = MIN(width, screen.width - 16.0);
    CGFloat centerX = CGRectGetMidX(island);
    CGFloat x = MAX(8.0, MIN(screen.width - width - 8.0, centerX - width / 2.0));
    CGFloat contentTop = rowHeight + 3.0;
    // The expanded list has its own height (fixed rows, so the width does not matter).
    CGFloat contentHeight = (_expandedView && !_expandedView.hidden) ? [_expandedView heightForWidth:0] : kOITIMinimalHeight;
    CGFloat height = contentTop + contentHeight + sDownloadPillBottomPadding;
    _pill.frame = CGRectMake(floor(x), island.origin.y + sDownloadPillNudgeY, width, height);
    CGFloat radius = MIN(height / 2.0, MAX(rowHeight / 2.0 + 6.0, 22.0));
    _pill.layer.cornerRadius = radius;
    CGFloat padding = MAX(16.0, radius * 0.75);
    _content.frame = CGRectMake(padding, contentTop, MAX(100.0, width - 2.0 * padding), kOITIMinimalHeight);
    if (_expandedView && !_expandedView.hidden) {
        _expandedView.frame = CGRectMake(padding, contentTop, MAX(100.0, width - 2.0 * padding), contentHeight);
    }
    _geometryNote = [NSString stringWithFormat:@"island=%@ (%@) -> pill=%@", NSStringFromCGRect(island), source, NSStringFromCGRect(_pill.frame)];
}
- (void)refreshOrientation {
    _pill.hidden = UIDeviceOrientationIsLandscape([UIDevice currentDevice].orientation);   // portrait only
}
- (void)present {
    _dismissed = NO;
    _window.hidden = NO;
    [_window.rootViewController.view layoutIfNeeded];
    _pill.alpha = 0.0;
    _pill.transform = [self collapsedTransform];
    [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.4
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ self->_pill.alpha = 1.0; self->_pill.transform = CGAffineTransformIdentity; } completion:nil];
    [self logState:@"shown"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!self->_dismissed) [self logState:@"0.8 s later"];
    });
}
- (void)dismiss {
    _dismissed = YES;
    [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseIn
                     animations:^{ self->_pill.alpha = 0.0; self->_pill.transform = [self collapsedTransform]; }
                     completion:^(BOOL finished) { if (self->_dismissed) self->_window.hidden = YES; }];
}
@end

OITIDownloadPill *sDownloadPill;   // the Minimal look, while it is on screen

// A browser download's title is its file name, which is private: the default log (level 0) gets a placeholder for it, never the name.
static NSString *OITIDownloadLogTitle(NSString *bundleID, NSString *title) {
    static NSSet<NSString *> *browsers;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        browsers = [NSSet setWithArray:@[@"company.thebrowser.ArcMobile2", @"com.google.chrome.ios", @"com.apple.mobilesafari"]];
    });
    return [browsers containsObject:bundleID ?: @""] ? @"browser download, file name not logged" : (title ?: @"?");
}

static void OITIDownloadPillPresent(NSDictionary *snapshot) {
    OITIDownloadPill *pill = [[OITIDownloadPill alloc] init];
    sDownloadPill = pill;
    sDownloadShownAt = CFAbsoluteTimeGetCurrent();
    [pill present];
    [sLog logTag:@"DOWNLOAD" format:@"progress pill up for %@ (window level %.0f)", OITIDownloadLogTitle(snapshot[@"bundleID"], snapshot[@"title"]), (double)pill.level];
}

void OITIDownloadPillDismiss(NSString *reason) {
    OITIDownloadPill *pill = sDownloadPill;
    if (!pill) return;
    sDownloadPill = nil;
    [pill dismiss];
    [sLog logTag:@"DOWNLOAD" format:@"progress pill dismissed (%@)", reason];
}

// A swipe up: gone, and it stays away until the next download starts.
static void OITIDownloadPillSwiped(void) {
    sDownloadCollapsed = YES;
    OITIDownloadPillDismiss(@"swipe");
}

// "App Name - File Name" for one download, "N downloads" for several.
static NSString *OITIDownloadHeaderText(NSDictionary *snapshot) {
    NSUInteger count = [snapshot[@"count"] unsignedIntegerValue];
    if (count > 1) return [NSString stringWithFormat:@"%lu downloads", (unsigned long)count];
    NSString *appName = snapshot[@"appName"];
    NSString *title = snapshot[@"title"];
    return appName.length ? [NSString stringWithFormat:@"%@ - %@", appName, title] : title;
}

// Writes the snapshot into whichever look is showing. complete shows the finished state.
// ending: 0 = running, 1 = completed, 2 = cancelled (a short red "Cancelled" state).
// The Detailed look's completion check: in the trailing slot a green circle with a drawn check replaces the percentage text
// (the label keeps its text and size, only its colour is cleared, so nothing in the element's layout changes). Any later update
// that is not a completion (a new download started, or the download was cancelled) puts the percentage back.
static void OITIDownloadSetDetailedCheck(UILabel *trailing, BOOL show) {
    OITICheckBadgeView *badge = nil;
    for (UIView *subview in trailing.subviews) {
        if ([subview isKindOfClass:[OITICheckBadgeView class]]) { badge = (OITICheckBadgeView *)subview; break; }
    }
    if (show) {
        if (badge) return;   // the end state can be applied more than once
        CGFloat d = 16.0;
        badge = [[OITICheckBadgeView alloc] initWithFrame:CGRectMake(0, 0, d, d)];
        badge.restoreColor = trailing.textColor;
        badge.center = CGPointMake(trailing.bounds.size.width / 2.0, trailing.bounds.size.height / 2.0);
        badge.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                                 UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        [trailing addSubview:badge];
        trailing.textColor = [UIColor clearColor];
        [badge playAnimated:!UIAccessibilityIsReduceMotionEnabled()];
        // The flourish (DESIGN-Event-Flourishes.md): the download finishing is the celebration moment --
        // one soft glow pulse on the badge when the owner turned event flourishes on. Reduce Motion is
        // checked inside the pulse helper, so the setting alone gates this call.
        if (islandEventFlourishesEnabled) OITIPlayFlourishPulse(badge.layer, 1.22, @"done badge", @"DOWNLOAD");
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"Detailed look: completion check shown in the trailing slot (label %@)", NSStringFromCGRect(trailing.frame)];
    } else if (badge) {
        trailing.textColor = badge.restoreColor ?: [UIColor whiteColor];
        [badge removeFromSuperview];
    }
}

static void OITIDownloadUpdateViews(NSDictionary *snapshot, NSInteger ending) {
    BOOL complete = ending == 1;
    BOOL cancelled = ending == 2;
    OITIContentItem *item = [[OITIContentQueue sharedQueue] downloadItem];
    OITIMinimalDownloadView *minimal = sDownloadPill.content;
    if ((!item && !minimal) || !snapshot) return;
    double downloaded = [snapshot[@"downloaded"] doubleValue];
    double total = [snapshot[@"total"] doubleValue];
    double speed = [snapshot[@"speed"] doubleValue];
    BOOL fractionMode = [snapshot[@"fractionMode"] boolValue];
    BOOL paused = [snapshot[@"paused"] boolValue];
    BOOL installing = !complete && !paused && [snapshot[@"installing"] boolValue];
    NSString *etaText = (complete || paused || installing) ? @"" : OITIDownloadETAText([snapshot[@"eta"] doubleValue]);
    double fraction = complete ? 1.0 : (fractionMode ? [snapshot[@"fraction"] doubleValue] : (total > 0 ? downloaded / total : 0.0));
    NSString *percent = (fractionMode || total > 0 || complete) ? [NSString stringWithFormat:@"%d%%", (int)floor(fraction * 100.0 + 0.0001)] : @"…";
    NSString *header = OITIDownloadHeaderText(snapshot);

    // The expanded list (Minimal look, several downloads): its chevron, its rows in step with the aggregate,
    // and the self-collapse when fewer downloads remain -- the expansion exists only while several run.
    if (minimal) {
        [minimal setExpandable:sDownloads.count >= 2];
        if (sDownloadPill.expanded && sDownloads.count < 2) [sDownloadPill setExpanded:NO];
        else if (sDownloadPill.expanded) [sDownloadPill updateExpandedWithHeader:header percent:percent];
    }

    if (minimal && cancelled) {
        [minimal resetCompletion];
        [minimal setHeader:header downloaded:@"Cancelled" total:@"" speed:@"" percent:percent fraction:fraction complete:NO];
        [minimal.bar setCancelled:YES];
        [sDownloadPill refreshOrientation];
        return;
    }
    if (minimal && fractionMode) {
        // A source that only knows a percentage: no sizes and no speed, a state word above the bar and the estimate below it.
        [minimal setHeader:header
                downloaded:complete ? @"Download complete" : (paused ? @"Paused" : (installing ? @"Installing…" : @"Downloading"))
                     total:etaText
                     speed:complete ? @"Done" : @""
                   percent:percent fraction:fraction complete:complete];
        if (complete) [minimal playCompletion]; else [minimal resetCompletion];
        [sDownloadPill refreshOrientation];
        return;
    }
    if (minimal) {
        [minimal setHeader:header
                downloaded:OITIDownloadBytesText(complete && total > 0 ? total : downloaded)
                     total:total > 0 ? OITIDownloadBytesText(total) : @"?"
                     speed:complete ? @"Done" : [NSString stringWithFormat:@"%@/s", OITIDownloadBytesText(speed)]
                   percent:percent fraction:fraction complete:complete];
        if (complete) [minimal playCompletion]; else [minimal resetCompletion];
        [sDownloadPill refreshOrientation];
        return;
    }
    UILabel *trailing = (UILabel *)item.trailingView;
    OITIProgressBarView *bar = (OITIProgressBarView *)item.downloadBar;
    UILabel *detail = (UILabel *)item.downloadDetail;
    UILabel *headline = (UILabel *)item.primaryView;
    if ([headline isKindOfClass:[UILabel class]] && ![headline.text isEqualToString:header]) headline.text = header;
    NSString *detailText;
    if (cancelled) {
        detailText = @"Download cancelled";
    } else if (complete) {
        detailText = fractionMode ? @"Download complete" : [NSString stringWithFormat:@"Download complete · %@", OITIDownloadBytesText(downloaded)];
    } else if (fractionMode) {
        // The percentage is the label on the right (the same number the Minimal look shows right of its bar), so this line does not
        // repeat it (0.3.5: it used to read "42% · ~1 min left" beside a "42%" label).
        detailText = paused ? @"Paused" : (installing ? @"Installing…" : (etaText.length ? [NSString stringWithFormat:@"Downloading · %@", etaText] : @"Downloading"));
    } else if (total > 0) {
        detailText = [NSString stringWithFormat:@"%@ of %@ · %@/s", OITIDownloadBytesText(downloaded), OITIDownloadBytesText(total),
                      OITIDownloadBytesText(speed)];
    } else {
        detailText = [NSString stringWithFormat:@"%@ · %@/s", OITIDownloadBytesText(downloaded), OITIDownloadBytesText(speed)];
    }
    if (![detail.text isEqualToString:detailText]) detail.text = detailText;
    [bar setComplete:complete];
    if (cancelled) [bar setCancelled:YES];
    [bar setFraction:fraction animated:YES];
    if ([trailing isKindOfClass:[UILabel class]] && ![trailing.text isEqualToString:percent]) {
        trailing.text = percent;
        [trailing sizeToFit];
    }
    if ([trailing isKindOfClass:[UILabel class]]) OITIDownloadSetDetailedCheck(trailing, complete);
    OITIStackCardsDownloadUpdate(header, percent, fraction, ending);   // the same state for the download's card, if a notice has pushed it down
    // The expanded list (increments B+C): the chevron's visibility and place, the re-presented expansion
    // state, and the rows in step with the aggregate while the list is open.
    OITIDownloadElementSetExpandable(sDownloads.count >= 2, header);
    if (sDownloads.count < 2) {
        if (sDownloadExpandedRequested) OITIDownloadRequestExpansion(NO);   // self-collapse below 2
    } else {
        OITIDownloadExpandedView *expanded = OITIDownloadElementExpandedView();
        if (expanded) {
            [expanded updateWithHeader:header percent:percent rows:OITIDownloadRowData()];
            // One geometry dump per expanded presentation: now, and once more after Apple's layout settles.
            if (sDownloadItem && ![sDownloadItem[@"geometryDumped"] boolValue]) {
                sDownloadItem[@"geometryDumped"] = @YES;
                OITIDownloadLogExpandedGeometry(sDownloadItem, @"now");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (sDownloadItem && [sDownloadItem[@"downloadExpanded"] boolValue]) OITIDownloadLogExpandedGeometry(sDownloadItem, @"after layout");
                });
            }
        }
    }
}

static void OITIDownloadsEnsureTimer(void);
static void OITIFakeDownloadAdvance(void);

// The one-line progress text the Detailed look gives the element ("42%" or "12.3 MB of 80 MB").
static NSString *OITIDownloadMessageText(NSDictionary *snapshot) {
    return [snapshot[@"fractionMode"] boolValue]
        ? [NSString stringWithFormat:@"%d%%", (int)floor([snapshot[@"fraction"] doubleValue] * 100.0 + 0.0001)]
        : [NSString stringWithFormat:@"%@ of %@", OITIDownloadBytesText([snapshot[@"downloaded"] doubleValue]),
           [snapshot[@"total"] doubleValue] > 0 ? OITIDownloadBytesText([snapshot[@"total"] doubleValue]) : @"?"];
}

// Presents, updates and ends the element for the current state. Called after every update and from the timer.
void OITIDownloadsRefresh(void) {
    static BOOL sQuietHoursGateLogged = NO;   // log the quiet-hours yield once per activation (rule pair 3)
    if (!sDownloadProgressEnabled) {
        [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"feature-disabled"];
        OITIDownloadPillDismiss(@"feature-disabled");
        return;
    }
    // Quiet hours (rule pair 3, DESIGN-Rule-Pairs.md): while the window is active, Insula's download content
    // yields the Island -- the same shape as feature-disabled: remove what is up and present nothing. The
    // removal reason is one of ours (OITIDownloadItemRemoved), so sDownloadCollapsed stays NO and a download
    // still running comes back by itself when the window ends (the next tick presents it); a download that
    // ended during the window took the ordinary ending flow.
    if (OITIContentGateIsActive()) {
        if (sDownloadItem || sDownloadPill) {
            if (!sQuietHoursGateLogged) {
                [sLog logTag:@"DOWNLOAD" format:@"quiet hours active: the download content yields the Island; it returns when the window ends"];
                sQuietHoursGateLogged = YES;
            }
            [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"quiet-hours"];
            OITIDownloadPillDismiss(@"quiet-hours");
        }
        return;
    }
    sQuietHoursGateLogged = NO;   // the gate is inactive again: the next activation logs once more
    NSDictionary *snapshot = OITIDownloadSnapshot();
    if (!snapshot) return;   // OITIDownloadFinish handles the end
    sDownloadCompleteGeneration++;   // a pending "complete" removal no longer applies
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();

    // Return to idle by size, by percentage or by time, whichever look is showing.
    if (sDownloadItem || sDownloadPill) {
        double limitBytes = sDownloadIdleAfterMB * 1000.0 * 1000.0;   // decimal MB, like the size text
        BOOL byBytes = limitBytes > 0 && ![snapshot[@"fractionMode"] boolValue] && [snapshot[@"downloaded"] doubleValue] >= limitBytes;   // sizes are unknown in fraction mode
        BOOL byTime = sDownloadIdleAfterSeconds > 0 && now - sDownloadShownAt >= sDownloadIdleAfterSeconds;
        // The percentage is the snapshot's fraction (the same value the bar shows; the mean with several downloads), so it also
        // works for App Store downloads, which report no sizes. Like the size limit it counts what is downloaded, not time on
        // screen: a download that is already past the limit when it first appears never shows.
        double percentNow = [snapshot[@"fraction"] doubleValue] * 100.0;
        BOOL byPercent = sDownloadIdleAfterPercent > 0 && percentNow + 0.0001 >= sDownloadIdleAfterPercent;
        if (byBytes || byPercent || byTime) {
            [sLog logTag:@"DOWNLOAD" format:@"limit reached (%@): the Island returns to idle, the download carries on",
             byBytes ? [NSString stringWithFormat:@"%@ downloaded", OITIDownloadBytesText([snapshot[@"downloaded"] doubleValue])]
                     : (byPercent ? [NSString stringWithFormat:@"%.0f%% downloaded", percentNow]
                                  : [NSString stringWithFormat:@"%.0f s on screen", (double)(now - sDownloadShownAt)])];
            sDownloadCollapsed = YES;
            [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"download-limit"];
            OITIDownloadPillDismiss(@"download-limit");
            return;
        }
    }

    if (sDownloadStyle == 0) {
        // Minimal: OITI's own pill. Nothing of the Apple element is used.
        [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"restyle"];
        if (!sDownloadPill && !sDownloadCollapsed && now >= sDownloadNextPresentAttempt) OITIDownloadPillPresent(snapshot);
        OITIDownloadUpdateViews(snapshot, NO);
        return;
    }
    OITIDownloadPillDismiss(@"restyle");

    // Detailed: the Apple element.
    if (sDownloadItem) {
        // The system can end an element on its own (its alert timer) without telling OITI. If the bar was on screen and
        // should still be the one showing but its views have left the window, record that and put it back. At most
        // five times per download, so a system that keeps ending it can never make the bar flicker forever.
        UIView *probe = sDownloadItem[@"downloadBar"];
        if (probe && sIslandNoticeItems.lastObject == sDownloadItem) {
            if (probe.window) {
                sDownloadItem[@"downloadSeenOnScreen"] = @YES;
            } else if ([sDownloadItem[@"downloadSeenOnScreen"] boolValue]) {
                sDownloadDropCount++;
                [sLog logTag:@"DOWNLOAD" format:@"the progress element left the screen after %.0f s but nothing in OITI removed it, so the system ended it (drop %lu of 5)",
                 (double)(now - sDownloadShownAt), (unsigned long)sDownloadDropCount];
                if (sDownloadDropCount >= 5) {
                    sDownloadCollapsed = YES;
                    [sLog logTag:@"DOWNLOAD" format:@"giving up on putting the progress element back for this download"];
                } else {
                    // Wait longer after every drop (1.5, 4.5, 13.5, 30 s): if something else really took the Island over,
                    // such as a call, the bar should not keep pushing back in.
                    sDownloadNextPresentAttempt = now + MIN(30.0, 1.5 * pow(3.0, (double)(sDownloadDropCount - 1)));
                }
                [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"system-dismissed"];
                return;
            }
        }
    } else if (!sDownloadCollapsed && now >= sDownloadNextPresentAttempt) {
        NSString *message = OITIDownloadMessageText(snapshot);
        NSMutableDictionary *info = [NSMutableDictionary dictionaryWithDictionary:@{ @"bundleID": snapshot[@"bundleID"], @"appName": snapshot[@"appName"], @"title": snapshot[@"title"], @"message": message }];
        if (sDownloadExpandedRequested) info[@"expanded"] = @"1";   // the presenter builds the list as the element's content
        if ([[OITIContentQueue sharedQueue] enqueueDownloadWithInfo:info]) {
            [sLog logTag:@"DOWNLOAD" format:@"progress element up for %@", OITIDownloadLogTitle(snapshot[@"bundleID"], snapshot[@"title"])];
        } else {
            sDownloadNextPresentAttempt = now + 10.0;   // not ready, recovering or failed: try again later, not every tick
        }
    }
    OITIDownloadUpdateViews(snapshot, NO);
}

// Called from OITIRemoveNoticeItem when the download element leaves. Removals we made ourselves are recorded as such;
// anything else (a swipe by the user, the system or a failure) keeps it away until the next download starts. A notification no
// longer removes it: the presenter keeps the Detailed download in the stack (v0.3.0 polish, A8); the "capacity" and
// "stack-disabled-replaced" reasons below stay only as a safety net.
void OITIDownloadItemRemoved(NSDictionary *item, NSString *reason) {
    sDownloadItem = nil;
    NSArray<NSString *> *ours = @[@"download-limit", @"download-complete", @"download-cancelled", @"feature-disabled",
                                  @"restyle", @"system-dismissed",
                                  @"quiet-hours"];   // rule pair 3: the window hid it -- a download still running comes back when the window ends
    if (![ours containsObject:reason]) {
        sDownloadCollapsed = YES;
        [sLog logTag:@"DOWNLOAD" format:@"progress element removed (%@): it stays away until the next download starts", reason];
    }
}

// Sources call this with the bytes so far. total is 0 when unknown. Speed is smoothed from the byte deltas.
static void OITIDownloadUpdate(NSString *identifier, NSString *appName, NSString *title, NSString *bundleID, double downloaded, double total) {
    if (!identifier.length) return;
    if (!sDownloads) sDownloads = [NSMutableDictionary dictionary];
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    NSMutableDictionary *download = sDownloads[identifier];
    if (!download) {
        download = [NSMutableDictionary dictionary];
        sDownloads[identifier] = download;
        download[@"speed"] = @0.0;
        download[@"lastBytes"] = @(MAX(0.0, downloaded));
        download[@"lastTime"] = @(now);
        sDownloadCollapsed = NO;   // a new download brings the element back
        sDownloadNextPresentAttempt = 0;
        sDownloadDropCount = 0;
        [sLog logTag:@"DOWNLOAD" format:@"started %@ (%@), total %@", identifier, title ?: @"?",
         total > 0 ? OITIDownloadBytesText(total) : @"unknown"];
    }
    download[@"title"] = title.length ? title : @"Download";
    download[@"appName"] = appName ?: @"";
    download[@"bundleID"] = bundleID ?: @"";
    download[@"total"] = @(MAX(0.0, total));
    download[@"downloaded"] = @(MAX(0.0, downloaded));
    double dt = now - [download[@"lastTime"] doubleValue];
    if (dt >= 0.25) {
        double instant = MAX(0.0, downloaded - [download[@"lastBytes"] doubleValue]) / dt;
        double previous = [download[@"speed"] doubleValue];
        download[@"speed"] = @(previous > 0 ? previous * 0.7 + instant * 0.3 : instant);
        download[@"lastBytes"] = @(MAX(0.0, downloaded));
        download[@"lastTime"] = @(now);
    }
    OITIDownloadsEnsureTimer();
    OITIDownloadsRefresh();
}

// Sources that only know a percentage (the App Store) call this instead. fraction is 0 to 1. The estimate of the time
// left comes from how fast the fraction moves (smoothed, unknown while paused or when it has not moved for 20 s).
// `installing` is the App Store's install phase after the bytes are done (installPhase 1 in the device logs of 2026-11-06); the
// download keeps moving its fraction, so the bar stays, only the words change.
void OITIDownloadUpdateFraction(NSString *identifier, NSString *appName, NSString *title, NSString *bundleID, double fraction, BOOL paused, BOOL installing) {
    if (!identifier.length) return;
    if (!sDownloads) sDownloads = [NSMutableDictionary dictionary];
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    double clamped = isfinite(fraction) ? MAX(0.0, MIN(1.0, fraction)) : 0.0;
    NSMutableDictionary *download = sDownloads[identifier];
    if (!download) {
        download = [NSMutableDictionary dictionary];
        sDownloads[identifier] = download;
        download[@"fractionOnly"] = @YES;
        download[@"fractionRate"] = @0.0;
        download[@"fractionLast"] = @(clamped);
        download[@"fractionLastTime"] = @(now);
        download[@"fractionChangeTime"] = @(now);
        sDownloadCollapsed = NO;   // a new download brings the element back
        sDownloadNextPresentAttempt = 0;
        sDownloadDropCount = 0;
        [sLog logTag:@"DOWNLOAD" format:@"started %@ (%@), percentage only (no sizes)", identifier, OITIDownloadLogTitle(bundleID, title)];
    }
    download[@"title"] = title.length ? title : @"Download";
    download[@"appName"] = appName ?: @"";
    download[@"bundleID"] = bundleID ?: @"";
    download[@"fraction"] = @(clamped);
    download[@"paused"] = @(paused);
    download[@"installing"] = @(installing && !paused);
    double last = [download[@"fractionLast"] doubleValue];
    if (clamped > last + 0.0005) {
        double dt = now - [download[@"fractionLastTime"] doubleValue];
        if (dt >= 0.25) {
            double instant = (clamped - last) / dt;
            double previous = [download[@"fractionRate"] doubleValue];
            download[@"fractionRate"] = @(previous > 0 ? previous * 0.7 + instant * 0.3 : instant);
        }
        download[@"fractionLast"] = @(clamped);
        download[@"fractionLastTime"] = @(now);
        download[@"fractionChangeTime"] = @(now);
    } else if (clamped < last - 0.0005) {   // started over: forget the old rate
        download[@"fractionRate"] = @0.0;
        download[@"fractionLast"] = @(clamped);
        download[@"fractionLastTime"] = @(now);
        download[@"fractionChangeTime"] = @(now);
    }
    OITIDownloadsEnsureTimer();
    OITIDownloadsRefresh();
}

// ---- Completion haptic (0.4.2) ------------------------------------------------------------------
// One haptic when a tracked download or installation finishes, two short ones in a quick burst when it fails or is cancelled. Haptic
// only, no sound; UIKit decides whether the system plays it (System Haptics). Two endings less than 0.6 seconds apart give one haptic.
// The generator is used on the main queue, like the notification haptic.
static void OITIDownloadPlayCompletionHaptic(BOOL success, NSString *identifier) {
    static CFAbsoluteTime lastHaptic = 0;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - lastHaptic < 0.6) {
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"completion haptic skipped (another one played less than 0.6 s ago): %@", identifier];
        return;
    }
    lastHaptic = now;
    dispatch_async(dispatch_get_main_queue(), ^{
        static UIImpactFeedbackGenerator *generator;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        if (!generator) generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
#pragma clang diagnostic pop
        [generator prepare];
        [generator impactOccurredWithIntensity:success ? 1.0 : 0.8];
        if (!success) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [generator impactOccurredWithIntensity:0.8];
            });
        }
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"completion haptic played (%@): %@", success ? @"one, finished" : @"two, failed or cancelled", identifier];
    });
}

// outcome: 0 = drop quietly (the feature or the source was switched off), 1 = completed (a short "complete" state with the
// check animation), 2 = cancelled (a short red "Cancelled" state). With several downloads only the one that ended is removed.
static void OITIDownloadEnd(NSString *identifier, NSInteger outcome) {
    NSMutableDictionary *download = sDownloads[identifier];
    if (!download) return;
    BOOL completed = outcome == 1;
    double total = [download[@"total"] doubleValue];
    if (completed && total > 0) download[@"downloaded"] = @(total);
    if (completed && [download[@"fractionOnly"] boolValue]) download[@"fraction"] = @1.0;
    NSDictionary *finalSnapshot = OITIDownloadSnapshot();
    [sDownloads removeObjectForKey:identifier];
    [sLog logTag:@"DOWNLOAD" format:@"%@ %@", completed ? @"finished" : (outcome == 2 ? @"cancelled" : @"dropped"), identifier];
    if (outcome != 0 && sDownloadCompletionHapticEnabled) OITIDownloadPlayCompletionHaptic(completed, identifier);   // before the early return below: every ended download counts
    // The expanded list's ending row (increment C): when other downloads keep running, the ended one stays a
    // visible row for its moment -- Done for ~3 s (the completion hold below), Cancelled for ~1.6 s (the cancel
    // hold) -- then leaves. With nothing left running, the ending flow below owns the moment and there is no row.
    if (outcome != 0 && sDownloads.count) {
        NSString *appName = download[@"appName"];
        NSString *title = download[@"title"];
        double totalBytes = [download[@"total"] doubleValue];
        BOOL fractionOnly = [download[@"fractionOnly"] boolValue];
        double rowFraction = fractionOnly ? (completed ? 1.0 : [download[@"fraction"] doubleValue])
                                          : (totalBytes > 0 ? MIN(1.0, [download[@"downloaded"] doubleValue] / totalBytes) : 0.0);
        NSMutableDictionary *ghost = [NSMutableDictionary dictionary];
        ghost[@"identifier"] = identifier;
        ghost[@"bundleID"] = [download[@"bundleID"] isKindOfClass:[NSString class]] ? download[@"bundleID"] : @"";
        ghost[@"titleLine"] = appName.length ? [NSString stringWithFormat:@"%@ · %@", appName, title.length ? title : @"Download"]
                                             : (title.length ? title : identifier);
        ghost[@"percentText"] = completed ? @"Done" : @"Cancelled";
        ghost[@"detailText"] = (completed && !fractionOnly && totalBytes > 0) ? OITIDownloadBytesText(totalBytes) : @"";
        ghost[@"fraction"] = @(rowFraction);
        ghost[@"completed"] = @(completed);
        ghost[@"cancelled"] = @(outcome == 2);
        ghost[@"expiresAt"] = @(CFAbsoluteTimeGetCurrent() + (completed ? 3.0 : 1.6));
        if (!sDownloadEndingRows) sDownloadEndingRows = [NSMutableArray array];
        [sDownloadEndingRows insertObject:ghost atIndex:0];   // newest first
        [sLog logLevel:1 tag:@"DOWNLOAD" format:@"ending row held in the expanded list: %@ (%@)", completed ? @"Done" : @"Cancelled", identifier];
    }
    OITIDownloadsEnsureTimer();
    if (sDownloads.count) {
        OITIDownloadsRefresh();
        return;
    }
    sDownloadExpandedRequested = NO;   // nothing is running: the next set of downloads starts collapsed
    if (!sDownloadItem && !sDownloadPill) return;
    if (!completed) {
        if (outcome == 2 && finalSnapshot) {
            OITIDownloadUpdateViews(finalSnapshot, 2);
            NSUInteger cancelGeneration = ++sDownloadCompleteGeneration;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (cancelGeneration == sDownloadCompleteGeneration && !sDownloads.count) {
                    [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"download-cancelled"];
                    OITIDownloadPillDismiss(@"download-cancelled");
                }
            });
            return;
        }
        [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"download-cancelled"];
        OITIDownloadPillDismiss(@"download-cancelled");
        return;
    }
    OITIDownloadUpdateViews(finalSnapshot, 1);
    NSUInteger generation = ++sDownloadCompleteGeneration;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (generation == sDownloadCompleteGeneration && !sDownloads.count) {
            [[OITIContentQueue sharedQueue] dequeueDownloadWithReason:@"download-complete"];
            OITIDownloadPillDismiss(@"download-complete");
        }
    });
}

// A download ended: completed YES shows the "complete" state, NO shows "Cancelled" (the last one only).
void OITIDownloadFinish(NSString *identifier, BOOL completed) {
    OITIDownloadEnd(identifier, completed ? 1 : 2);
}

// A download stops being tracked without a verdict (the source was switched off): the bar goes at once.
void OITIDownloadDrop(NSString *identifier) {
    OITIDownloadEnd(identifier, 0);
}

static void OITIDownloadsEnsureTimer(void) {
    BOOL needed = sDownloads.count > 0;
    if (needed && !sDownloadTimer) {
        sDownloadTimer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
            OITIFakeDownloadAdvance();
            OITIDownloadsRefresh();
        }];
        [[NSRunLoop mainRunLoop] addTimer:sDownloadTimer forMode:NSRunLoopCommonModes];
    } else if (!needed && sDownloadTimer) {
        [sDownloadTimer invalidate];
        sDownloadTimer = nil;
    }
}

// ---- Test downloads (single: "Start Test Download"; several: "Start 3 Test Downloads") ----------------
// One record per running fake; the tracker's records (sDownloads) are fed exactly like a real source's, so every
// ending, limit and haptic behaves as it does for a real download. The multi set (DESIGN-Simultaneous-Downloads.md:
// the Minimal pill's expansion needs 2+ downloads) staggers the sizes so one finishes clearly first, and makes the
// third percentage-only (App Store style) so the mixed byte/fraction look is exercised. Started from Tellus >
// Download Progress (Darwin com.wilburt.oiti/TestDownloadStart|Stop|Multi) and the Insula Settings page (single).
static NSMutableArray<NSMutableDictionary *> *sFakeDownloads = nil;
static NSString * const kOITIFakeDownloadIdentifier = @"oiti.test-download";

static NSMutableDictionary *OITIFakeAdd(NSString *identifier, NSString *title, double sizeMB, double speedMBps, BOOL fractionOnly) {
    if (!sFakeDownloads) sFakeDownloads = [NSMutableArray array];
    NSMutableDictionary *fake = [NSMutableDictionary dictionary];
    fake[@"identifier"] = identifier;
    fake[@"title"] = title;
    fake[@"total"] = @(sizeMB * 1000.0 * 1000.0);
    fake[@"bytes"] = @0.0;
    fake[@"speed"] = @(speedMBps * 1000.0 * 1000.0);
    fake[@"lastTick"] = @(CFAbsoluteTimeGetCurrent());
    fake[@"fractionOnly"] = @(fractionOnly);
    [sFakeDownloads addObject:fake];
    return fake;
}

static CGFloat OITIFakeSizeMB(void) {
    return isfinite(sDownloadTestSizeMB) ? MAX(50.0, MIN(5000.0, sDownloadTestSizeMB)) : 800.0;
}

// Reports one fake's simulated bytes, or only a whole-percent fraction when the fake is percentage-only (or the
// single test download runs in fraction mode, as it always has -- DownloadTestFractionOnly).
static void OITIFakeReport(NSMutableDictionary *fake) {
    double total = [fake[@"total"] doubleValue];
    double bytes = [fake[@"bytes"] doubleValue];
    if ([fake[@"fractionOnly"] boolValue] || sDownloadTestFractionOnly) {
        double fraction = total > 0 ? floor(bytes / total * 100.0) / 100.0 : 0.0;
        // From 90 percent it shows the Installing state, so the look can be tried without a real install.
        OITIDownloadUpdateFraction(fake[@"identifier"], @"App Store", fake[@"title"], @"com.apple.AppStore", fraction, NO, fraction >= 0.90 && fraction < 1.0);
    } else {
        OITIDownloadUpdate(fake[@"identifier"], @"App Store", fake[@"title"], @"com.apple.AppStore", bytes, total);
    }
}

void OITIFakeDownloadStart(void) {
    if (sFakeDownloads.count) {
        // Already running: Start brings a bar that was dismissed or timed out back.
        [sLog logTag:@"DOWNLOAD" format:@"test download is already running; showing the bar again"];
        sDownloadCollapsed = NO;
        sDownloadNextPresentAttempt = 0;
        sDownloadDropCount = 0;
        OITIDownloadsRefresh();
        return;
    }
    CGFloat sizeMB = OITIFakeSizeMB();
    NSMutableDictionary *fake = OITIFakeAdd(kOITIFakeDownloadIdentifier, @"Test Download", sizeMB, 8.0 + (double)arc4random_uniform(6000) / 1000.0, NO);
    [sLog logTag:@"DOWNLOAD" format:@"test download started: %@ (Download Progress is %@)", OITIDownloadBytesText([fake[@"total"] doubleValue]),
     sDownloadProgressEnabled ? @"on" : @"OFF, so nothing will show"];
    OITIFakeReport(fake);
}

void OITIFakeDownloadStartMulti(void) {
    if (sFakeDownloads.count) {
        // Already running: Start brings the list back, the same contract as the single test download. Pressing it
        // repeatedly must not stack duplicate fake entries -- they share identifiers, and once one duplicate
        // finished, its sibling would keep reporting the identifier back into the tracker (a "Done" download
        // reappearing). Stop first for a fresh set.
        [sLog logTag:@"DOWNLOAD" format:@"test downloads are already running; showing them again"];
        sDownloadCollapsed = NO;
        sDownloadNextPresentAttempt = 0;
        sDownloadDropCount = 0;
        OITIDownloadsRefresh();
        return;
    }
    CGFloat sizeMB = OITIFakeSizeMB();
    // Staggered sizes and speeds: the third finishes first, the second next; the third is percentage-only.
    NSMutableDictionary *first = OITIFakeAdd(@"oiti.test-download-1", @"Test Download 1", sizeMB, 10.0, NO);
    NSMutableDictionary *second = OITIFakeAdd(@"oiti.test-download-2", @"Test Download 2", sizeMB * 0.55, 6.0, NO);
    NSMutableDictionary *third = OITIFakeAdd(@"oiti.test-download-3", @"Test Download 3", sizeMB * 0.30, 4.5, YES);
    sDownloadCollapsed = NO;
    sDownloadNextPresentAttempt = 0;
    sDownloadDropCount = 0;
    [sLog logTag:@"DOWNLOAD" format:@"test downloads started: %lu running now (staggered; the third is percentage-only; Download Progress is %@)",
     (unsigned long)sFakeDownloads.count, sDownloadProgressEnabled ? @"on" : @"OFF, so nothing will show"];
    for (NSMutableDictionary *fake in @[first, second, third]) OITIFakeReport(fake);
    OITIDownloadsRefresh();
}

// Called from the tracker's timer: moves each simulated download along with a speed that drifts between 2 and 28 MB/s.
static void OITIFakeDownloadAdvance(void) {
    if (!sFakeDownloads.count) return;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    for (NSMutableDictionary *fake in [sFakeDownloads copy]) {
        double dt = MAX(0.0, MIN(2.0, now - [fake[@"lastTick"] doubleValue]));
        fake[@"lastTick"] = @(now);
        double drift = ((double)arc4random_uniform(2001) - 1000.0) / 1000.0 * 1.5e6;
        double speed = MAX(2.0e6, MIN(28.0e6, [fake[@"speed"] doubleValue] + drift));
        fake[@"speed"] = @(speed);
        double bytes = MIN([fake[@"total"] doubleValue], [fake[@"bytes"] doubleValue] + speed * dt);
        fake[@"bytes"] = @(bytes);
        if (bytes >= [fake[@"total"] doubleValue]) {
            [sFakeDownloads removeObjectIdenticalTo:fake];
            OITIFakeReport(fake);
            OITIDownloadFinish(fake[@"identifier"], YES);
        } else {
            OITIFakeReport(fake);
        }
    }
}

void OITIFakeDownloadStop(void) {
    if (!sFakeDownloads.count) return;
    for (NSMutableDictionary *fake in [sFakeDownloads copy]) {
        [sFakeDownloads removeObjectIdenticalTo:fake];
        OITIDownloadFinish(fake[@"identifier"], NO);
    }
}
