// OITIDownloadProgress.h -- what other files use of the download progress module (v0.3.0 module split, round 2).
//
// The module is OITIDownloadViews.xm (bar and views), OITIDownloadTracker.xm (tracker, Minimal pill, test download) and
// OITIAppStoreSource.xm (App Store source). The class declarations below moved here unchanged from the files that
// implement them, because the notification presenter and the pill use them too.

#import "Shared/OITIShared.h"

// The settings (defined in OITIDownloadTracker.xm, written by the preferences reload in Shared/OITIPreferences.xm).
extern BOOL sDownloadProgressEnabled;
extern BOOL sDownloadAppStoreEnabled;
extern BOOL sDownloadBrowserEnabled;
extern BOOL sDownloadTestFractionOnly;
extern BOOL sDownloadCompletionHapticEnabled;
extern CGFloat sDownloadIdleAfterMB;
extern CGFloat sDownloadIdleAfterSeconds;
extern CGFloat sDownloadIdleAfterPercent;
extern CGFloat sDownloadTestSizeMB;
extern NSInteger sDownloadStyle;
extern CGFloat sDownloadPillWidth;
extern CGFloat sDownloadPillBottomPadding;
extern CGFloat sDownloadPillNudgeY;

// Views.
@interface OITIProgressBarView : UIView
@property (nonatomic, readonly) double fraction;
@property (nonatomic, assign) CGFloat barHeight;   // default 6
- (void)setFraction:(double)fraction animated:(BOOL)animated;
- (void)setComplete:(BOOL)complete;
- (void)setCancelled:(BOOL)cancelled;   // red fill; call after setComplete:, which resets the colour
@end

static const CGFloat kOITIMinimalHeight = 56.0;          // height it asks for

@interface OITIMinimalDownloadView : UIView
@property (nonatomic, readonly) OITIProgressBarView *bar;
- (void)setHeader:(NSString *)header downloaded:(NSString *)downloaded total:(NSString *)total speed:(NSString *)speed
          percent:(NSString *)percent fraction:(double)fraction complete:(BOOL)complete;
- (void)playCompletion;    // the text fades out, the bar becomes a green circle and a check is drawn in it
- (void)resetCompletion;   // back to the normal layout (a new download started)
- (void)setExpandable:(BOOL)expandable;   // a small chevron beside the header: the tap that expands the list is discoverable while several downloads run
@end

// A small green circle with a white check that is drawn when it appears. The Detailed look puts it in the element's trailing slot
// in place of the percentage when a download completes (the Minimal look has its own, larger version inside the pill).
@interface OITICheckBadgeView : UIView
@property (nonatomic, strong) UIColor *restoreColor;   // the text colour of the label it replaced
- (void)playAnimated:(BOOL)animated;
@end

// The flourish primitive (0.5.0 feature 5, DESIGN-Event-Flourishes.md): one soft scale+glow pulse on a layer --
// single shot, no loop, no sound. Reduce Motion turns it off, and the log says so (a device check can then see
// the gate worked). what/tag only feed the log line; both current callers are in the tracker and the presenter.
void OITIPlayFlourishPulse(CALayer *layer, CGFloat peakScale, NSString *what, NSString *tag);

// The list the Minimal pill grows into when it is tapped while several downloads run
// (DESIGN-Simultaneous-Downloads.md): one row per download -- app · file, its own percentage and detail line --
// under a header with the aggregate percentage and a chevron. Pure presentation: the tracker feeds it row
// dictionaries (the contract is at OITIDownloadRowData in OITIDownloadTracker.xm) and asks for the height the
// pill's relayout needs. The pill owns the taps and routes them with bundleIDAtPoint:.
@interface OITIDownloadExpandedView : UIView
@property (nonatomic, assign) CGFloat maxWidth;   // the width the content may use; 0 = the 260 default. The pill sizes the list directly; the element's host measures it through the slot.
@property (nonatomic, assign) BOOL showsHeader;   // the list's own header ("N downloads", percentage, chevron). YES in the pill (its aggregate content is hidden while expanded); NO in the element, whose chrome -- headline, trailing percentage, chevron -- already says it (the duplication the owner rejected on the AirPods prompt).
- (void)updateWithHeader:(NSString *)header percent:(NSString *)percent rows:(NSArray<NSDictionary *> *)rows;
- (CGFloat)heightForWidth:(CGFloat)width;   // the height this content needs (the rows are a fixed height; the width is for the future)
- (NSString *)bundleIDAtPoint:(CGPoint)p;   // the running row under a point in this view's coordinates, else nil
- (NSString *)geometryDescription;          // the level-1 diagnostic: the list's bounds and every subview's frame and text
@end

@interface OITIDownloadPill : NSObject
@property (nonatomic, readonly) OITIMinimalDownloadView *content;
@property (nonatomic, readonly) UIWindowLevel level;
@property (nonatomic, readonly) BOOL expanded;   // whether the pill is showing the per-download list right now
- (void)present;
- (void)relayout;
- (void)refreshOrientation;
- (void)dismiss;
- (void)setExpanded:(BOOL)expanded;   // expands only while 2 or more downloads are tracked; collapses by itself below that
- (void)updateExpandedWithHeader:(NSString *)header percent:(NSString *)percent;   // keeps the rows in step while expanded
@end

extern OITIDownloadPill *sDownloadPill;   // the Minimal look, while it is on screen

// OITIDownloadViews.xm
OITINoticeStackView *OITIBuildDownloadStack(OITIProgressBarView **barOut, UILabel **detailOut);

// OITIDownloadTracker.xm
void OITIDownloadsRefresh(void);
void OITIDownloadPillDismiss(NSString *reason);
void OITIDownloadItemRemoved(NSDictionary *item, NSString *reason);
void OITIDownloadUpdateFraction(NSString *identifier, NSString *appName, NSString *title, NSString *bundleID, double fraction, BOOL paused, BOOL installing);
void OITIDownloadFinish(NSString *identifier, BOOL completed);
void OITIDownloadDrop(NSString *identifier);
// The expanded list's data (DESIGN-Simultaneous-Downloads.md): one dictionary per running download -- plus any
// ending row still held -- most-advanced first; the contract is at OITIDownloadRowData in the tracker.
// OITIDownloadAggregateText is the headline and percentage the collapsed display shows; OITIDownloadTrackedCount
// is how many downloads are running (the expansion exists only at 2+).
NSArray<NSDictionary *> *OITIDownloadRowData(void);
NSDictionary *OITIDownloadAggregateText(void);
NSUInteger OITIDownloadTrackedCount(void);
void OITIFakeDownloadStart(void);
void OITIFakeDownloadStartMulti(void);   // three test downloads at once (staggered sizes, the third percentage-only) -- the pill's expansion needs 2+
void OITIFakeDownloadStop(void);
// The Detailed element's expansion state (DESIGN-Simultaneous-Downloads.md): toggling RE-PRESENTS the element,
// because the in-place swap cannot grow Apple's card (measured 25 Dec 2026: a 140 pt list inside a 94 pt card).
// Expanding needs 2+ tracked downloads; the request is ignored below that, and resets when none are running.
void OITIDownloadRequestExpansion(BOOL on);

// OITIAppStoreSource.xm
void OITIAppStoreSourceRefresh(void);
void OITIBrowserSourceRefresh(void);   // OITIBrowserSource.xm: the flag the browser reads and the listener for its messages
