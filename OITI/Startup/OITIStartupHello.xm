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
// Pulse, Wave and Bloom: the same lifetime contract as the clip view -- a duration, a start, one finish --
// drawn with Core Animation, no assets and no player. Every variant's end state is an empty black card (each
// animated property returns to its invisible initial state when its animation ends), so the end-hold looks
// exactly like the clip's black frame. The card chrome matches the video view (black, continuous 24 pt
// corners, the familiar 260x146 frame) so swapping the variant never changes the card's shape.

static NSTimeInterval OITIStartupVariantDuration(NSString *variant) {
    if ([variant isEqualToString:@"pulse"]) return 3.2;
    if ([variant isEqualToString:@"wave"]) return 2.8;
    if ([variant isEqualToString:@"bloom"]) return 3.0;
    return 0;
}

@implementation OITIStartupAnimationView {
    NSString *_variant;
    CALayer *_dot;               // pulse
    CAGradientLayer *_band;      // wave
    CAShapeLayer *_ring1;        // bloom
    CAShapeLayer *_ring2;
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
        _dot = [CALayer layer];
        _dot.frame = CGRectMake(center.x - 11, center.y - 11, 22, 22);
        _dot.cornerRadius = 11.0;
        _dot.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.92].CGColor;
        _dot.opacity = 0.0;   // invisible until the animation starts; the end state is invisible again
        [self.layer addSublayer:_dot];
    } else if ([_variant isEqualToString:@"wave"]) {
        _band = [CAGradientLayer layer];
        _band.frame = CGRectMake(-90, 0, 90, 146);
        _band.colors = @[ (id)[UIColor clearColor].CGColor,
                          (id)[UIColor colorWithWhite:1.0 alpha:0.5].CGColor,
                          (id)[UIColor clearColor].CGColor ];
        _band.startPoint = CGPointMake(0.0, 0.5);
        _band.endPoint = CGPointMake(1.0, 0.5);
        [self.layer addSublayer:_band];
    } else {
        _ring1 = [self bloomRingWithCenter:center];
        _ring2 = [self bloomRingWithCenter:center];
    }
    return self;
}

- (CAShapeLayer *)bloomRingWithCenter:(CGPoint)center {
    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = CGRectMake(center.x - 13, center.y - 13, 26, 26);
    ring.path = [UIBezierPath bezierPathWithOvalInRect:ring.bounds].CGPath;
    ring.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
    ring.lineWidth = 2.0;
    ring.fillColor = [UIColor clearColor].CGColor;
    ring.opacity = 0.0;   // invisible until the animation starts
    ring.anchorPoint = CGPointMake(0.5, 0.5);
    [self.layer addSublayer:ring];
    return ring;
}

- (CGSize)intrinsicContentSize { return CGSizeMake(260.0, 146.0); }
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(260.0, 146.0); }
- (NSTimeInterval)animationDuration { return OITIStartupVariantDuration(_variant); }

- (void)startAnimation {
    if (_started) return;
    _started = YES;
    NSTimeInterval duration = OITIStartupVariantDuration(_variant);
    if (duration <= 0) return;
    if (_dot) {
        // Pulse: the dot breathes -- two swells, then fades out. Scale and opacity share the key times.
        NSArray<NSNumber *> *times = @[ @(0.0), @(0.26), @(0.5), @(0.74), @(1.0) ];
        CAKeyframeAnimation *scale = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
        NSMutableArray *scales = [NSMutableArray array];
        for (NSNumber *s in @[ @(0.55), @(1.12), @(0.92), @(1.12), @(0.55) ]) {
            [scales addObject:[NSValue valueWithCATransform3D:CATransform3DMakeScale(s.doubleValue, s.doubleValue, 1.0)]];
        }
        scale.values = scales;
        scale.keyTimes = times;
        scale.duration = duration;
        scale.calculationMode = kCAAnimationLinear;
        CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        fade.values = @[ @(0.0), @(1.0), @(0.8), @(1.0), @(0.0) ];
        fade.keyTimes = times;
        fade.duration = duration;
        fade.calculationMode = kCAAnimationLinear;
        [_dot addAnimation:scale forKey:@"pulseScale"];
        [_dot addAnimation:fade forKey:@"pulseFade"];
    } else if (_band) {
        // Wave: one light sweep across the card, left to right.
        CABasicAnimation *sweep = [CABasicAnimation animationWithKeyPath:@"position.x"];
        sweep.fromValue = @(-45.0);
        sweep.toValue = @(305.0);
        sweep.duration = duration;
        sweep.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [_band addAnimation:sweep forKey:@"waveSweep"];
    } else {
        // Bloom: two rings bloom outward, staggered; each grows and fades as it goes.
        for (CAShapeLayer *ring in @[ _ring1, _ring2 ]) {
            NSTimeInterval delay = (ring == _ring1) ? 0.0 : 0.7;
            CAKeyframeAnimation *grow = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
            grow.values = @[ [NSValue valueWithCATransform3D:CATransform3DMakeScale(0.4, 0.4, 1.0)],
                             [NSValue valueWithCATransform3D:CATransform3DMakeScale(1.7, 1.7, 1.0)] ];
            grow.keyTimes = @[ @(0.0), @(1.0) ];
            grow.duration = 1.6;
            grow.beginTime = CACurrentMediaTime() + delay;
            grow.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
            fade.values = @[ @(0.9), @(0.0) ];
            fade.keyTimes = @[ @(0.0), @(1.0) ];
            fade.duration = 1.6;
            fade.beginTime = CACurrentMediaTime() + delay;
            fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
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
    [_dot removeAllAnimations];
    [_band removeAllAnimations];
    [_ring1 removeAllAnimations];
    [_ring2 removeAllAnimations];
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
