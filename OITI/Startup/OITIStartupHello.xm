// OITIStartupHello.xm -- the Hello startup animation (OITI Settings > Startup Animation).
//
// Moved from Tweak.xm unchanged in the v0.3.0 module split (round 5, Startup): the muted single-play video view, the
// cooldown and readiness checks (unlocked, SpringBoard on the Home Screen, no other Island activity) and the runner that
// asks the notification presenter for the startup element. The setting itself (islandStartupHelloEnabled) is still defined
// in Tweak.xm; the presenter and the hooks in IslandNotifications/ reach this file through Startup/OITIStartup.h.
// OITIRunStartupHello lost its `static` so the %ctor in Tweak.xm can call it.

#import "Shared/OITIShared.h"
#import "Startup/OITIStartup.h"
#import "IslandNotifications/OITIIslandNotifications.h"
#import "IslandContent/OITIContentQueue.h"
#import "IslandContent/OITIContentRules.h"

static NSString * const kOITIStartupHelloLastPlayedKey = @"IslandStartupHelloLastPlayedAt";
static NSString * const kOITIStartupHelloVideoPath = @"/var/jb/Library/Application Support/OITI/StartupHello.mp4";
static const NSTimeInterval kOITIStartupHelloCooldown = 300.0;
const NSTimeInterval kOITIStartupHelloPrototypeDuration = 8.0;
// The clip ends on a black frame and AVPlayer keeps showing the last frame after the end, so waiting this long before the element
// is removed adds that many seconds of the empty black card; nothing moves. Owner request (v0.3.0 polish): Hello 0.5 s longer in
// build OITI-exp-2026-11-03-a, then judged too long at 0.5 and set to 0.25 s in OITI-exp-2026-11-03-b.
const NSTimeInterval kOITIStartupHelloEndHold = 0.25;

BOOL sStartupHelloObservationWindowOpen;
BOOL sStartupHelloActivitySeen;
static BOOL sStartupHelloReadinessLogged;
static int sStartupHelloPolls;   // once-a-second readiness checks so far; the check gives up after 180 (3 minutes)

NSMutableDictionary *sStartupHelloItem;


void OITICancelStartupHello(NSString *reason) {
    NSDictionary *item = sStartupHelloItem;
    if (!item) return;
    [sLog logLevel:1 tag:@"HELLO" format:@"yielding startup card to Island activity (%@)", reason];
    OITIRemoveNoticeItem(item, reason ?: @"interrupted");
}


@implementation OITIStartupVideoView
+ (Class)layerClass { return [AVPlayerLayer class]; }

- (instancetype)initWithURL:(NSURL *)url {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
    _player = [AVPlayer playerWithPlayerItem:item];
    _player.muted = YES;
    AVPlayerLayer *playerLayer = (AVPlayerLayer *)self.layer;
    playerLayer.player = _player;
    // Keep the familiar 16:9 Island content frame; the video is pre-cropped with safe margins
    // so aspect-fill enlarges the word without cutting off either end.
    playerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    self.backgroundColor = UIColor.blackColor;
    self.layer.cornerRadius = 24.0;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.masksToBounds = YES;
    self.isAccessibilityElement = NO;
    return self;
}

- (CGSize)intrinsicContentSize { return CGSizeMake(260.0, 146.0); }
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(260.0, 146.0); }
- (NSTimeInterval)mediaDuration {
    NSTimeInterval duration = CMTimeGetSeconds(self.player.currentItem.duration);
    return isfinite(duration) && duration > 0 ? duration : 0;
}
- (void)startPlayback { [self.player seekToTime:kCMTimeZero]; [self.player play]; }
- (void)stopPlayback {
    [self.player pause];
    [self.player replaceCurrentItemWithPlayerItem:nil];
}
@end

OITIStartupVideoView *OITIBuildStartupVideoView(void) {
    if (![[NSFileManager defaultManager] fileExistsAtPath:kOITIStartupHelloVideoPath]) {
        [sLog logLevel:1 tag:@"HELLO" format:@"video asset missing at %@; retaining the placeholder card", kOITIStartupHelloVideoPath];
        return nil;
    }
    NSURL *url = [NSURL fileURLWithPath:kOITIStartupHelloVideoPath];
    OITIStartupVideoView *view = [[OITIStartupVideoView alloc] initWithURL:url];
    if (view) [sLog logLevel:1 tag:@"HELLO" format:@"created muted, single-play video view duration=%.2fs", (double)view.mediaDuration];
    return view;
}

// ---- The code-drawn startup animation variants (0.5.0 feature 4, DESIGN-Startup-Variants.md) ----------------
// Pulse, Wave and Bloom -- refined 26 Dec 2026 on the owner's feedback ("could use some work"). Every variant
// now has real motion craft: eased curves instead of linear, a soft glow so they are actually SEEN (the Ripple
// lesson -- subtle is invisible), secondary motion (emitted rings, a trailing shimmer) for a finished feel, and
// a gentle settle so each ends on an empty black card (the end-hold then looks exactly like the clip's black
// frame). The card chrome matches the video view (black, continuous 24 pt corners, the familiar 260x146 frame).

static NSTimeInterval OITIStartupVariantDuration(NSString *variant) {
    if ([variant isEqualToString:@"pulse"]) return 3.4;
    if ([variant isEqualToString:@"wave"]) return 2.9;
    if ([variant isEqualToString:@"bloom"]) return 3.2;
    return 0;
}

// A soft white outer glow on a layer (a zero-offset shadow). Animating shadowOpacity pulses the glow; the
// shadow scales with the layer's transform, so a swelling orb swells its glow too.
static void OITIGlowOnLayer(CALayer *layer, CGFloat radius) {
    layer.shadowColor = [UIColor colorWithWhite:1.0 alpha:1.0].CGColor;
    layer.shadowRadius = radius;
    layer.shadowOffset = CGSizeZero;
    layer.shadowOpacity = 0.0;
}

// A stroked circle centred on a point, invisible until animated -- the rings Pulse and Bloom emit.
static CAShapeLayer *OITIRingAtCenter(CGFloat diameter, CGFloat lineWidth, CGFloat alpha) {
    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = CGRectMake(-diameter / 2.0, -diameter / 2.0, diameter, diameter);
    ring.path = [UIBezierPath bezierPathWithOvalInRect:ring.bounds].CGPath;
    ring.strokeColor = [UIColor colorWithWhite:1.0 alpha:alpha].CGColor;
    ring.lineWidth = lineWidth;
    ring.fillColor = [UIColor clearColor].CGColor;
    ring.opacity = 0.0;
    ring.anchorPoint = CGPointMake(0.5, 0.5);
    return ring;
}

@implementation OITIStartupAnimationView {
    NSString *_variant;
    CALayer *_orb;                          // pulse: the pulsing glowing orb
    CAShapeLayer *_pulseRing1, *_pulseRing2, *_pulseRing3, *_pulseRing4; // pulse: a ring ripples out on each pulse
    CAGradientLayer *_waveBand;             // wave: the luminous sweeping band (bright core + soft halo)
    CAGradientLayer *_waveShimmer;          // wave: the thinner, faster trailing shimmer
    CALayer *_bloomCenter;                  // bloom: the flaring centre (a cornerRadius circle, not a shape)
    CAShapeLayer *_bloomRing1, *_bloomRing2, *_bloomRing3; // bloom: the expanding rings
    BOOL _finished;
    BOOL _started;
}

- (instancetype)initWithVariant:(NSString *)variant {
    self = [super initWithFrame:CGRectMake(0, 0, 260, 146)];
    if (!self) return nil;
    _variant = [variant copy];
    self.backgroundColor = UIColor.blackColor;
    self.layer.cornerRadius = 24.0;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.masksToBounds = YES;
    self.isAccessibilityElement = NO;
    CGPoint center = CGPointMake(130.0, 73.0);
    if ([_variant isEqualToString:@"pulse"]) {
        // A glowing orb that pulses, emitting a ring on each pulse.
        _orb = [CALayer layer];
        _orb.frame = CGRectMake(center.x - 13, center.y - 13, 26, 26);
        _orb.cornerRadius = 13.0;
        _orb.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.95].CGColor;
        _orb.opacity = 0.0;
        OITIGlowOnLayer(_orb, 14.0);
        [self.layer addSublayer:_orb];
        _pulseRing1 = OITIRingAtCenter(26.0, 1.6, 0.85);
        _pulseRing2 = OITIRingAtCenter(26.0, 1.5, 0.75);
        _pulseRing3 = OITIRingAtCenter(26.0, 1.4, 0.65);
        _pulseRing4 = OITIRingAtCenter(26.0, 1.3, 0.55);
        for (CAShapeLayer *ring in @[ _pulseRing1, _pulseRing2, _pulseRing3, _pulseRing4 ]) {
            ring.position = center;
            [self.layer addSublayer:ring];
        }
    } else if ([_variant isEqualToString:@"wave"]) {
        // A luminous band with a bright core and a soft halo, plus a thinner trailing shimmer for depth.
        _waveBand = [CAGradientLayer layer];
        _waveBand.frame = CGRectMake(-120, -30, 120, 206);
        _waveBand.colors = @[ (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor,
                              (id)[UIColor colorWithWhite:1.0 alpha:0.28].CGColor,
                              (id)[UIColor colorWithWhite:1.0 alpha:0.95].CGColor,
                              (id)[UIColor colorWithWhite:1.0 alpha:0.28].CGColor,
                              (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor ];
        _waveBand.startPoint = CGPointMake(0.0, 0.5);
        _waveBand.endPoint = CGPointMake(1.0, 0.5);
        _waveBand.transform = CATransform3DMakeRotation(-0.26, 0, 0, 1);   // a gentle diagonal lean
        [self.layer addSublayer:_waveBand];
        _waveShimmer = [CAGradientLayer layer];
        _waveShimmer.frame = CGRectMake(-70, -30, 46, 206);
        _waveShimmer.colors = @[ (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor,
                                 (id)[UIColor colorWithWhite:1.0 alpha:0.5].CGColor,
                                 (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor ];
        _waveShimmer.startPoint = CGPointMake(0.0, 0.5);
        _waveShimmer.endPoint = CGPointMake(1.0, 0.5);
        _waveShimmer.transform = CATransform3DMakeRotation(-0.26, 0, 0, 1);
        _waveShimmer.opacity = 0.0;
        [self.layer addSublayer:_waveShimmer];
    } else {
        // A bright centre that flares, blooming three expanding rings outward.
        _bloomCenter = [CALayer layer];
        _bloomCenter.frame = CGRectMake(center.x - 7, center.y - 7, 14, 14);
        _bloomCenter.cornerRadius = 7.0;
        _bloomCenter.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.98].CGColor;
        _bloomCenter.opacity = 0.0;
        OITIGlowOnLayer(_bloomCenter, 10.0);
        [self.layer addSublayer:_bloomCenter];
        _bloomRing1 = OITIRingAtCenter(20.0, 2.0, 0.9);
        _bloomRing1.position = center;
        [self.layer addSublayer:_bloomRing1];
        _bloomRing2 = OITIRingAtCenter(20.0, 1.6, 0.6);
        _bloomRing2.position = center;
        [self.layer addSublayer:_bloomRing2];
        _bloomRing3 = OITIRingAtCenter(20.0, 1.2, 0.4);
        _bloomRing3.position = center;
        [self.layer addSublayer:_bloomRing3];
    }
    return self;
}

- (CGSize)intrinsicContentSize { return CGSizeMake(260.0, 146.0); }
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(260.0, 146.0); }
- (NSTimeInterval)animationDuration { return OITIStartupVariantDuration(_variant); }

// A scale keyframe animation from a list of scale factors at evenly-spread key times.
static CAKeyframeAnimation *OITIScaleKeys(NSArray<NSNumber *> *scales, NSTimeInterval duration,
                                          CAMediaTimingFunction *easing) {
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    NSMutableArray *values = [NSMutableArray array];
    for (NSNumber *s in scales) {
        [values addObject:[NSValue valueWithCATransform3D:CATransform3DMakeScale(s.doubleValue, s.doubleValue, 1.0)]];
    }
    animation.values = values;
    NSMutableArray<NSNumber *> *times = [NSMutableArray array];
    for (NSUInteger i = 0; i < scales.count; i++) {
        [times addObject:@((double)i / (double)(scales.count - 1))];
    }
    animation.keyTimes = times;
    animation.duration = duration;
    animation.timingFunction = easing;
    return animation;
}

static CAKeyframeAnimation *OITIOpacityKeys(NSArray<NSNumber *> *values, NSTimeInterval duration,
                                            CAMediaTimingFunction *easing) {
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    animation.values = values;
    NSMutableArray<NSNumber *> *times = [NSMutableArray array];
    for (NSUInteger i = 0; i < values.count; i++) {
        [times addObject:@((double)i / (double)(values.count - 1))];
    }
    animation.keyTimes = times;
    animation.duration = duration;
    animation.timingFunction = easing;
    return animation;
}

- (void)startAnimation {
    if (_started) return;
    _started = YES;
    NSTimeInterval duration = OITIStartupVariantDuration(_variant);
    if (duration <= 0) return;
    CAMediaTimingFunction *easeInOut = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    CAMediaTimingFunction *easeOut = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    NSTimeInterval now = CACurrentMediaTime();

    if (_orb) {
        // Pulse: four distinct pulses -- the orb swells and its glow flares on each beat, and a ring of
        // light ripples out with every one. The beats build slightly stronger toward the end, then the orb
        // settles and fades to the empty card. The owner asked for "more than one pulse"; four clear beats
        // on a steady rhythm read unmistakably as pulsing, and the build gives them an arc. Eleven evenly
        // spread keyframes put the four swells at ~0.34 / 1.02 / 1.70 / 2.38 s; each ring leaves just after
        // its swell and finishes inside the duration.
        [_orb addAnimation:OITIScaleKeys(@[@0.5, @1.05, @0.85, @1.10, @0.85, @1.15, @0.85, @1.22, @0.9, @0.6, @0.45], duration, easeInOut) forKey:@"pulseScale"];
        // The orb stays visible through the pulses (dimming slightly between them); its glow flares with
        // each beat on a separate shadowOpacity track -- one keyPath per animation, no fighting over a property.
        [_orb addAnimation:OITIOpacityKeys(@[@0.0, @1.0, @0.85, @1.0, @0.85, @1.0, @0.85, @1.0, @0.9, @0.5, @0.0], duration, easeInOut) forKey:@"pulseFade"];
        CAKeyframeAnimation *glow = OITIOpacityKeys(@[@0.0, @0.9, @0.4, @0.95, @0.4, @1.0, @0.45, @1.0, @0.5, @0.2, @0.0], duration, easeInOut);
        glow.keyPath = @"shadowOpacity";
        [_orb addAnimation:glow forKey:@"pulseGlowShadow"];
        // A ring ripples out on each of the four pulses, each expanding and fading inside the duration.
        NSArray *ringSpec = @[ _pulseRing1, _pulseRing2, _pulseRing3, _pulseRing4 ];
        NSTimeInterval pulseTimes[4] = { 0.38, 1.06, 1.74, 2.42 };
        for (NSUInteger i = 0; i < ringSpec.count; i++) {
            CAShapeLayer *ring = ringSpec[i];
            CAKeyframeAnimation *grow = OITIScaleKeys(@[@0.5, @1.4, @2.4], 0.7, easeOut);
            grow.beginTime = now + pulseTimes[i];
            CAKeyframeAnimation *ringFade = OITIOpacityKeys(@[@0.0, @0.8, @0.0], 0.7, easeOut);
            ringFade.beginTime = now + pulseTimes[i];
            [ring addAnimation:grow forKey:@"ringGrow"];
            [ring addAnimation:ringFade forKey:@"ringFade"];
        }
    } else if (_waveBand) {
        // Wave: a luminous diagonal band sweeps across with a gentle ease, a thinner shimmer trailing a
        // beat behind it for depth; both fade in at the edges and out again so nothing hard-edged enters.
        NSTimeInterval sweepIn = 0.35;
        CAKeyframeAnimation *bandMove = [CAKeyframeAnimation animationWithKeyPath:@"position.x"];
        bandMove.values = @[@(-60.0), @(150.0), @(330.0)];
        bandMove.keyTimes = @[@0.0, @(0.5), @1.0];
        bandMove.duration = duration;
        bandMove.timingFunction = easeInOut;
        [_waveBand addAnimation:bandMove forKey:@"waveSweep"];
        CAKeyframeAnimation *bandFade = OITIOpacityKeys(@[@0.0, @1.0, @1.0, @0.0], duration, easeInOut);
        [_waveBand addAnimation:bandFade forKey:@"waveFade"];
        CAKeyframeAnimation *shimmerMove = [CAKeyframeAnimation animationWithKeyPath:@"position.x"];
        shimmerMove.values = @[@(-35.0), @(180.0), @(360.0)];
        shimmerMove.keyTimes = @[@0.0, @(0.5), @1.0];
        shimmerMove.duration = duration * 0.82;
        shimmerMove.beginTime = now + sweepIn;
        shimmerMove.timingFunction = easeInOut;
        [_waveShimmer addAnimation:shimmerMove forKey:@"shimmerMove"];
        CAKeyframeAnimation *shimmerFade = OITIOpacityKeys(@[@0.0, @0.8, @0.8, @0.0], duration * 0.82, easeInOut);
        shimmerFade.beginTime = now + sweepIn;
        [_waveShimmer addAnimation:shimmerFade forKey:@"shimmerFade"];
    } else {
        // Bloom: the centre flares bright, then three rings bloom outward in sequence, each fading as it
        // expands -- a ripple of light. The centre flares up then settles back to nothing.
        [_bloomCenter addAnimation:OITIScaleKeys(@[@0.3, @1.5, @1.1, @0.9, @0.2], 1.1, easeOut) forKey:@"centerScale"];
        [_bloomCenter addAnimation:OITIOpacityKeys(@[@0.0, @1.0, @0.9, @0.7, @0.0], 1.1, easeOut) forKey:@"centerFade"];
        CAKeyframeAnimation *centerGlow = OITIOpacityKeys(@[@0.0, @1.0, @0.7, @0.4, @0.0], 1.1, easeOut);
        centerGlow.keyPath = @"shadowOpacity";
        [_bloomCenter addAnimation:centerGlow forKey:@"centerGlow"];
        NSArray *rings = @[ _bloomRing1, _bloomRing2, _bloomRing3 ];
        for (NSUInteger i = 0; i < rings.count; i++) {
            CAShapeLayer *ring = rings[i];
            NSTimeInterval begin = 0.15 + (double)i * 0.5;
            CAKeyframeAnimation *grow = OITIScaleKeys(@[@0.4, @1.4, @2.6], 1.9, easeOut);
            grow.beginTime = now + begin;
            CAKeyframeAnimation *fade = OITIOpacityKeys(@[@0.0, @0.85, @0.0], 1.9, easeOut);
            fade.beginTime = now + begin;
            [ring addAnimation:grow forKey:@"bloomGrow"];
            [ring addAnimation:fade forKey:@"bloomFade"];
        }
    }
    // One finish, after the full duration: the presenter holds the (now empty) card for the end-hold and
    // removes it -- the same contract the clip's end-of-play notification drives.
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(duration * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_finished) return;
        strongSelf->_finished = YES;
        if (strongSelf.finishHandler) strongSelf.finishHandler();
    });
}

- (void)stopAnimation {
    for (CALayer *layer in @[_orb, _pulseRing1, _pulseRing2, _pulseRing3, _pulseRing4, _waveBand, _waveShimmer,
                             _bloomCenter, _bloomRing1, _bloomRing2, _bloomRing3]) {
        [layer removeAllAnimations];
    }
    _finished = YES;   // a stopped animation never calls its handler (the item is going away anyway)
}
@end

OITIStartupAnimationView *OITIBuildStartupAnimationView(NSString *variant) {
    if (OITIStartupVariantDuration(variant) <= 0) {
        [sLog logLevel:1 tag:@"HELLO" format:@"unknown startup variant '%@'", variant];
        return nil;
    }
    OITIStartupAnimationView *view = [[OITIStartupAnimationView alloc] initWithVariant:variant];
    if (view) [sLog logLevel:1 tag:@"HELLO" format:@"created code-drawn startup variant %@ duration=%.2fs", variant, (double)view.animationDuration];
    return view;
}

// ---- Easter egg 2 "First snow" (DESIGN-Easter-Eggs.md) ------------------------------------------------------
// Between December 20 and January 2 the Hello card carries one faint snowflake drifting across it -- found,
// not configured, on top of any variant (classic or code-drawn). The window is a hardcoded seasonal moment
// (the design doc says so, so the expiry reads as intentional); outside it the function is silent. Reduce
// Motion skips the snowflake and logs the skip, so a device check can see the gate worked.

static BOOL OITIStartupHelloIsInSnowWindow(void) {
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDateComponents *components = [calendar components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:[NSDate date]];
    NSInteger month = components.month;
    NSInteger day = components.day;
    return (month == 12 && day >= 20) || (month == 1 && day <= 2);
}

void OITIPlayFirstSnowOn(UIView *card) {
    if (!card) return;
    if (!OITIStartupHelloIsInSnowWindow()) return;   // outside the season: no snow, no log
    // One small six-point flake (three strokes crossing at 60 degrees), drawn in a 10x10 layer.
    CGFloat arm = 5.0;
    CAShapeLayer *flake = [CAShapeLayer layer];
    UIBezierPath *path = [UIBezierPath bezierPath];
    for (int i = 0; i < 3; i++) {
        CGFloat angle = (CGFloat)i * (CGFloat)M_PI / 3.0;
        CGFloat dx = cos(angle) * arm;
        CGFloat dy = sin(angle) * arm;
        [path moveToPoint:CGPointMake(arm - dx, arm - dy)];
        [path addLineToPoint:CGPointMake(arm + dx, arm + dy)];
    }
    flake.path = path.CGPath;
    flake.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.75].CGColor;
    flake.lineWidth = 1.0;
    flake.frame = CGRectMake(0, 0, arm * 2, arm * 2);
    [card.layer addSublayer:flake];
    CGFloat cardWidth = card.bounds.size.width;
    CGFloat cardHeight = card.bounds.size.height;
    CAKeyframeAnimation *drift = [CAKeyframeAnimation animationWithKeyPath:@"position"];
    drift.values = @[ [NSValue valueWithCGPoint:CGPointMake(cardWidth * 0.30, -6.0)],
                      [NSValue valueWithCGPoint:CGPointMake(cardWidth * 0.52, cardHeight * 0.5)],
                      [NSValue valueWithCGPoint:CGPointMake(cardWidth * 0.62, cardHeight + 6.0)] ];
    drift.keyTimes = @[ @(0.0), @(0.5), @(1.0) ];
    drift.duration = 2.5;
    drift.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    fade.values = @[ @(0.0), @(0.75), @(0.0) ];
    fade.keyTimes = @[ @(0.0), @(0.5), @(1.0) ];
    fade.duration = 2.5;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        [sLog logLevel:1 tag:@"HELLO" format:@"easter egg: first snow skipped (Reduce Motion)"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [flake removeFromSuperlayer];
        });
        return;
    }
    [flake addAnimation:drift forKey:@"snowDrift"];
    [flake addAnimation:fade forKey:@"snowFade"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [flake removeFromSuperlayer];
    });
    [sLog logLevel:1 tag:@"HELLO" format:@"easter egg: first snow"];
}


static BOOL OITIStartupHelloIsAtUnlockedHomeScreen(BOOL *stateAvailable) {
    if (stateAvailable) *stateAvailable = NO;
    Class lockClass = NSClassFromString(@"SBLockScreenManager");
    id lockManager = OITISafeObject(lockClass, @"sharedInstance");
    BOOL lockStateAvailable = NO;
    BOOL locked = OITISafeBool(lockManager, @"isUILocked", &lockStateAvailable);

    Class workspaceClass = NSClassFromString(@"SBMainWorkspace");
    id workspace = OITISafeObject(workspaceClass, @"sharedInstance");
    BOOL homeStateAvailable = NO;
    BOOL springBoardFrontmost = OITISafeBool(workspace, @"isSpringBoardActive", &homeStateAvailable);

    BOOL unlocked = lockStateAvailable && !locked && UIApplication.sharedApplication.protectedDataAvailable;
    BOOL atHome = homeStateAvailable && springBoardFrontmost;
    if (stateAvailable) *stateAvailable = lockStateAvailable && homeStateAvailable;
    return unlocked && atHome;
}

static BOOL OITIStartupHelloHasActiveSystemElement(void) {
    id manager = sRegisteringManager ?: sSeenManager;
    id elements = OITISafeObject(manager, @"registeredElements");
    if (![elements conformsToProtocol:@protocol(NSFastEnumeration)]) return NO;
    for (id element in elements) {
        if (!OITIIsOurElement(element) && !OITIIsBaselineLockElement(element) &&
            !OITIIsChargingSystemElement(element)) return YES;
    }
    return NO;
}

void OITIRunStartupHello(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!islandStartupHelloEnabled) { sStartupHelloObservationWindowOpen = NO; return; }
        if (!islandEnabled) {
            sStartupHelloObservationWindowOpen = NO;
            [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype skipped because the Dynamic Island is disabled"];
            return;
        }
        // Quiet hours (rule pair 3, DESIGN-Rule-Pairs.md): the gate skips the Hello inside the window --
        // skip, not hold: the startup moment has passed by the time the window ends, and a video card playing
        // then would be stranger than a miss. The queue's enqueueHelloWithInfo: gate is the safety net.
        if (OITIContentGateIsActive()) {
            sStartupHelloObservationWindowOpen = NO;
            [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype skipped: quiet hours active"];
            return;
        }
        BOOL stateAvailable = NO;
        if (!OITIStartupHelloIsAtUnlockedHomeScreen(&stateAvailable)) {
            sStartupHelloObservationWindowOpen = NO;
            if (!stateAvailable) {
                if (!sStartupHelloReadinessLogged) {
                    [sLog logLevel:1 tag:@"HELLO" format:@"waiting for unlock/Home Screen state (SpringBoard state selectors unavailable or not ready)"];
                    sStartupHelloReadinessLogged = YES;
                }
            } else if (sStartupHelloReadinessLogged) {
                [sLog logLevel:1 tag:@"HELLO" format:@"waiting until unlocked on the Home Screen"];
                sStartupHelloReadinessLogged = NO;
            }
            if (++sStartupHelloPolls > 180) {
                [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype gave up waiting for an unlocked Home Screen after %d checks", sStartupHelloPolls - 1];
                return;
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ OITIRunStartupHello(); });
            return;
        }
        sStartupHelloReadinessLogged = NO;
        sStartupHelloObservationWindowOpen = YES;
        if (sStartupHelloActivitySeen || OITIStartupHelloHasActiveSystemElement()) {
            sStartupHelloObservationWindowOpen = NO;
            [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype skipped because Island activity is already present"];
            return;
        }
        if (sStartupHelloItem || sIslandNoticeItems.count) {
            sStartupHelloObservationWindowOpen = NO;
            [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype skipped because an OITI Island item is already active"];
            return;
        }
        NSTimeInterval now = NSDate.date.timeIntervalSince1970;
        NSTimeInterval last = [sOITIPreferences floatForKey:kOITIStartupHelloLastPlayedKey default:0];
        if (last > 0 && now >= last && now - last < kOITIStartupHelloCooldown) {
            sStartupHelloObservationWindowOpen = NO;
            [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype suppressed by five-minute cooldown (%.0f seconds remain)",
             kOITIStartupHelloCooldown - (now - last)];
            return;
        }
        // Persist only after the Island element was registered, so a failed presentation does not consume the cooldown.
        NSDictionary *info = @{ @"bundleID": @"com.apple.Preferences", @"appName": @"Insula",
                                @"title": @"Hello", @"subtitle": @"", @"message": @"Startup animation" };
        // Phase 2 (DESIGN-Island-Content.md section 14): presented through the content queue, which forwards to
        // OITIPresentNoticeElement(info, @"startup-hello") -- the same call this used to make directly.
        BOOL shown = [[OITIContentQueue sharedQueue] enqueueHelloWithInfo:info];
        sStartupHelloObservationWindowOpen = NO;
        if (shown) {
            [sOITIPreferences setObject:@(now) forKey:kOITIStartupHelloLastPlayedKey];
            [sOITIPreferences synchronize];
        }
        [sLog logLevel:1 tag:@"HELLO" format:@"startup prototype %@", shown ? @"presented" : @"could not be presented"];
    });
}
