// OITIStartup.h -- what other OITI files use of the Startup module (v0.3.0 module split, round 5).
//
// The module is OITIStartupHello.xm. Everything below is declared here because the Island notification files (the presenter
// and the hooks) or Tweak.xm use it; every other helper is static in OITIStartupHello.xm. The declarations are copies of the
// definitions. The setting islandStartupHelloEnabled is defined in Shared/OITIState.xm (the preferences reload writes it).

#import "Shared/OITIShared.h"

@interface OITIStartupVideoView : UIView
@property (nonatomic, strong, readonly) AVPlayer *player;
- (instancetype)initWithURL:(NSURL *)url;
- (NSTimeInterval)mediaDuration;
- (void)startPlayback;
- (void)stopPlayback;
@end

// The code-drawn startup animation variants (0.5.0 feature 4, DESIGN-Startup-Variants.md): Pulse, Wave and
// Bloom. The same lifetime contract as the clip view -- a duration, a start, one finish -- drawn with Core
// Animation, no assets and no player. The card chrome matches the video view (black, continuous 24 pt corners,
// the familiar 260x146 frame) so swapping the variant never changes the card's shape.
@interface OITIStartupAnimationView : UIView
// No nullability annotation here on purpose: this header has none, and -Wnullability-completeness (-Werror in
// the CI build) then demands every pointer in it be annotated -- the first build of this feature proved it the
// hard way (the same lesson as OITIIslandNotifications.h). The handler is optional at runtime (the view checks
// it before calling), which is all the code needs.
@property (nonatomic, copy) void (^finishHandler)(void);   // called exactly once when the animation is over
@property (nonatomic, readonly) NSTimeInterval animationDuration;
- (instancetype)initWithVariant:(NSString *)variant;
- (void)startAnimation;
- (void)stopAnimation;
@end

extern const NSTimeInterval kOITIStartupHelloPrototypeDuration;
extern const NSTimeInterval kOITIStartupHelloEndHold;   // seconds the last frame stays after the clip ends (v0.3.0 polish)
extern BOOL islandStartupHelloEnabled;   // defined in Shared/OITIState.xm
extern NSString *islandStartupHelloVariant;   // defined in Shared/OITIState.xm (0.5.0 feature 4)
extern BOOL sStartupHelloObservationWindowOpen;
extern BOOL sStartupHelloActivitySeen;
extern NSMutableDictionary *sStartupHelloItem;
void OITICancelStartupHello(NSString *reason);
OITIStartupVideoView *OITIBuildStartupVideoView(void);
// Builds the code-drawn view for the variant; nil for an unknown variant (the caller falls back to the clip).
OITIStartupAnimationView *OITIBuildStartupAnimationView(NSString *variant);
// Easter egg 2 "First snow" (DESIGN-Easter-Eggs.md): one snowflake drifts across the Hello card inside the
// seasonal window (December 20 - January 2); silent outside it. Owns the window check, the Reduce Motion
// gate and the log.
void OITIPlayFirstSnowOn(UIView *card);
void OITIRunStartupHello(void);
