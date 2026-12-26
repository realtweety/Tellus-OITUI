// OITIDownloadViews.xm -- the views of the download progress feature: the progress bar, the Minimal look's content view and
// the stack the Detailed look puts in its Island element (OITI download progress).
//
// Moved from Tweak.xm unchanged in the v0.3.0 module split (round 2, DownloadProgress). The class declarations and
// kOITIMinimalHeight are in OITIDownloadProgress.h because the pill and the Island notification element use them.

#import "Shared/OITIShared.h"
#import "DownloadProgress/OITIDownloadProgress.h"

// ---- Download progress element views ----------------------------------------------------------
// Apple's system blue (#007AFF) for the bar, a tint of it for the track, system green when finished. The ends are
// round: the corner radius is always half the bar height.
static UIColor *OITIDownloadBlue(void) { return [UIColor colorWithRed:0.0 green:122.0 / 255.0 blue:1.0 alpha:1.0]; }
static UIColor *OITIDownloadRed(void) { return [UIColor colorWithRed:255.0 / 255.0 green:69.0 / 255.0 blue:58.0 / 255.0 alpha:1.0]; }
static UIColor *OITIDownloadGreen(void) { return [UIColor colorWithRed:52.0 / 255.0 green:199.0 / 255.0 blue:89.0 / 255.0 alpha:1.0]; }


@implementation OITIProgressBarView {
    UIView *_fill;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _barHeight = 6.0;
        self.backgroundColor = [OITIDownloadBlue() colorWithAlphaComponent:0.28];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.masksToBounds = YES;
        _fill = [[UIView alloc] initWithFrame:CGRectZero];
        _fill.backgroundColor = OITIDownloadBlue();
        _fill.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_fill];
    }
    return self;
}
- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, _barHeight);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat radius = self.bounds.size.height / 2.0;
    self.layer.cornerRadius = radius;
    _fill.layer.cornerRadius = radius;
    _fill.frame = CGRectMake(0, 0, self.bounds.size.width * _fraction, self.bounds.size.height);
}
- (void)setFraction:(double)fraction animated:(BOOL)animated {
    _fraction = isfinite(fraction) ? MAX(0.0, MIN(1.0, fraction)) : 0.0;
    CGRect target = CGRectMake(0, 0, self.bounds.size.width * _fraction, self.bounds.size.height);
    if (animated && self.window) {
        [UIView animateWithDuration:0.45 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveLinear
                         animations:^{ self->_fill.frame = target; } completion:nil];
    } else {
        _fill.frame = target;
    }
}
- (void)setComplete:(BOOL)complete {
    _fill.backgroundColor = complete ? OITIDownloadGreen() : OITIDownloadBlue();
}
- (void)setCancelled:(BOOL)cancelled {
    if (cancelled) _fill.backgroundColor = OITIDownloadRed();
}
@end

// The minimal look, on the WIDE layout. The same body for every download:
//
//          App Name - File Name
//                212 MB
//   9.4 MB/s [████████░░░░░░] 26%
//                800 MB
//
// The bar is in the middle of the row with the speed on its left and the percentage on its right; the downloaded size is
// centered above the bar and the total size centered below it. Everything is laid out from the view's bounds, so it
// follows whatever width the Island gives it. The constants are the knobs for size and spacing.
static const CGFloat kOITIMinimalWidth = 260.0;          // width it asks for
static const CGFloat kOITIMinimalSpeedWidth = 62.0;      // speed, left of the bar
static const CGFloat kOITIMinimalPercentWidth = 36.0;    // percentage, right of the bar
static const CGFloat kOITIMinimalGap = 6.0;
static const CGFloat kOITIMinimalBarHeight = 7.0;


@implementation OITIMinimalDownloadView {
    UILabel *_header;
    UILabel *_top;
    UILabel *_bottom;
    UILabel *_speed;
    UILabel *_percent;
    CAShapeLayer *_check;
    BOOL _completionShown;
    UIImageView *_chevron;   // shown while several downloads are tracked: the tap that expands the list
    BOOL _expandable;
}
- (UILabel *)minimalLabelWithSize:(CGFloat)size weight:(UIFontWeight)weight alignment:(NSTextAlignment)alignment {
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont monospacedDigitSystemFontOfSize:size weight:weight];
    label.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    label.textAlignment = alignment;
    label.numberOfLines = 1;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.75;
    label.text = @" ";
    return label;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:CGRectMake(0, 0, kOITIMinimalWidth, kOITIMinimalHeight)])) {
        _bar = [[OITIProgressBarView alloc] initWithFrame:CGRectZero];
        _bar.barHeight = kOITIMinimalBarHeight;
        _header = [self minimalLabelWithSize:11 weight:UIFontWeightSemibold alignment:NSTextAlignmentCenter];
        _top = [self minimalLabelWithSize:10 weight:UIFontWeightMedium alignment:NSTextAlignmentCenter];
        _bottom = [self minimalLabelWithSize:10 weight:UIFontWeightMedium alignment:NSTextAlignmentCenter];
        _speed = [self minimalLabelWithSize:10 weight:UIFontWeightMedium alignment:NSTextAlignmentRight];
        _percent = [self minimalLabelWithSize:10 weight:UIFontWeightMedium alignment:NSTextAlignmentLeft];
        for (UIView *view in @[_header, _top, _bar, _bottom, _speed, _percent]) [self addSubview:view];
        UIImage *chevronImage = [UIImage systemImageNamed:@"chevron.down"];
        _chevron = [[UIImageView alloc] initWithImage:chevronImage];
        _chevron.tintColor = [UIColor colorWithWhite:1.0 alpha:0.7];
        _chevron.contentMode = UIViewContentModeScaleAspectFit;
        _chevron.hidden = YES;   // setExpandable: shows it while 2+ downloads are tracked
        [self addSubview:_chevron];
    }
    return self;
}
- (CGSize)intrinsicContentSize { return CGSizeMake(kOITIMinimalWidth, kOITIMinimalHeight); }
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(kOITIMinimalWidth, kOITIMinimalHeight); }
- (CGRect)completionCircleFrame {
    CGFloat diameter = 30.0;
    return CGRectMake((self.bounds.size.width - diameter) / 2.0, (self.bounds.size.height - diameter) / 2.0, diameter, diameter);
}
- (NSArray<UILabel *> *)allLabels {
    return @[_header, _top, _bottom, _speed, _percent];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (_completionShown) {   // the labels are faded out (and scaled, so their frames are left alone); only the circle needs placing
        _bar.frame = [self completionCircleFrame];
        return;
    }
    CGFloat width = self.bounds.size.width;
    CGFloat barX = kOITIMinimalSpeedWidth + kOITIMinimalGap;
    CGFloat barWidth = MAX(40.0, width - barX - kOITIMinimalGap - kOITIMinimalPercentWidth);
    CGFloat rowCenter = 36.0;   // the row with the bar: header 13, gap 2, downloaded 12, gap 2, row 14, gap 1, total 12
    _header.frame = CGRectMake(0, 0, width, 13);
    _chevron.frame = CGRectMake(width - 15.0, 0, 14.0, 13.0);
    _top.frame = CGRectMake(barX, 15, barWidth, 12);
    _speed.frame = CGRectMake(0, rowCenter - 7, kOITIMinimalSpeedWidth, 14);
    _bar.frame = CGRectMake(barX, rowCenter - kOITIMinimalBarHeight / 2.0, barWidth, kOITIMinimalBarHeight);
    _percent.frame = CGRectMake(barX + barWidth + kOITIMinimalGap, rowCenter - 7, kOITIMinimalPercentWidth, 14);
    _bottom.frame = CGRectMake(barX, 44, barWidth, 12);
}
- (void)setHeader:(NSString *)header downloaded:(NSString *)downloaded total:(NSString *)total speed:(NSString *)speed
          percent:(NSString *)percent fraction:(double)fraction complete:(BOOL)complete {
    if (![_header.text isEqualToString:header]) _header.text = header;
    if (![_top.text isEqualToString:downloaded]) _top.text = downloaded;
    if (![_bottom.text isEqualToString:total]) _bottom.text = total;
    if (![_speed.text isEqualToString:speed]) _speed.text = speed;
    if (![_percent.text isEqualToString:percent]) _percent.text = percent;
    [_bar setComplete:complete];
    [_bar setFraction:fraction animated:YES];
}
// The chevron beside the header: shown while several downloads are tracked, so the tap that expands the
// per-download list is discoverable. Hidden again during the completion state.
- (void)setExpandable:(BOOL)expandable {
    _expandable = expandable;
    _chevron.hidden = !expandable || _completionShown;
}
// Completion: all the text fades and shrinks away while the bar contracts into a green circle, then a white check is drawn
// in the circle (a stroke animation). With Reduce Motion on, the end state appears at once.
- (void)playCompletion {
    if (_completionShown) return;
    _completionShown = YES;
    _chevron.hidden = YES;
    CGRect circle = [self completionCircleFrame];
    if (!_check) {
        _check = [CAShapeLayer layer];
        _check.fillColor = nil;
        _check.strokeColor = UIColor.whiteColor.CGColor;
        _check.lineWidth = 3.0;
        _check.lineCap = kCALineCapRound;
        _check.lineJoin = kCALineJoinRound;
        [self.layer addSublayer:_check];
    }
    CGFloat d = circle.size.width;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(CGRectGetMinX(circle) + d * 0.28, CGRectGetMinY(circle) + d * 0.52)];
    [path addLineToPoint:CGPointMake(CGRectGetMinX(circle) + d * 0.43, CGRectGetMinY(circle) + d * 0.67)];
    [path addLineToPoint:CGPointMake(CGRectGetMinX(circle) + d * 0.72, CGRectGetMinY(circle) + d * 0.35)];
    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _check.frame = self.bounds;
    _check.path = path.CGPath;
    _check.hidden = NO;
    _check.strokeEnd = reduceMotion ? 1.0 : 0.0;
    [CATransaction commit];
    [_bar.layer removeAllAnimations];
    for (UIView *subview in _bar.subviews) [subview.layer removeAllAnimations];
    if (reduceMotion) {
        for (UILabel *label in [self allLabels]) label.alpha = 0.0;
        _bar.frame = circle;
        [_bar setFraction:1.0 animated:NO];
        return;
    }
    [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        for (UILabel *label in [self allLabels]) {
            label.alpha = 0.0;
            label.transform = CGAffineTransformMakeScale(0.8, 0.8);
        }
    } completion:nil];
    [UIView animateWithDuration:0.45 delay:0.05 usingSpringWithDamping:0.78 initialSpringVelocity:0.0 options:0 animations:^{
        self->_bar.frame = circle;
    } completion:nil];
    [_bar setFraction:1.0 animated:YES];   // the bar's bounds are already the circle's, so the fill shrinks with it
    CABasicAnimation *draw = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
    draw.fromValue = @0.0;
    draw.toValue = @1.0;
    draw.duration = 0.32;
    draw.beginTime = [_check convertTime:CACurrentMediaTime() fromLayer:nil] + 0.32;
    draw.fillMode = kCAFillModeBackwards;
    draw.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _check.strokeEnd = 1.0;
    [CATransaction commit];
    [_check addAnimation:draw forKey:@"draw"];
}
- (void)resetCompletion {
    if (!_completionShown) return;
    _completionShown = NO;
    _chevron.hidden = !_expandable;
    [_bar.layer removeAllAnimations];
    for (UIView *subview in _bar.subviews) [subview.layer removeAllAnimations];
    [_check removeAllAnimations];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _check.hidden = YES;
    _check.strokeEnd = 0.0;
    [CATransaction commit];
    for (UILabel *label in [self allLabels]) {
        label.alpha = 1.0;
        label.transform = CGAffineTransformIdentity;
    }
    [self setNeedsLayout];
}
@end

// The completion badge of the Detailed look: a green circle that pops in with a white check drawn inside it (stroke animation),
// like the Minimal look's check but small enough for the trailing slot. With Reduce Motion on it appears at once.
// The flourish primitive (0.5.0 feature 5, DESIGN-Event-Flourishes.md): one soft scale+glow pulse on a layer --
// single shot, no loop, no sound. The glow is a shadow whose opacity animates 0 -> peak -> 0 while the model
// state keeps shadowOpacity at 0, so the layer rests exactly as it did (no restore pass needed). Reduce Motion
// skips the pulse and says so in the log, so a device check can see the gate worked on such a phone.
void OITIPlayFlourishPulse(CALayer *layer, CGFloat peakScale, NSString *what, NSString *tag) {
    if (!layer) return;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        [sLog logLevel:1 tag:tag.length ? tag : @"ELEMENT" format:@"flourish skipped (Reduce Motion): %@", what];
        return;
    }
    CAKeyframeAnimation *pulse = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    pulse.values = @[ [NSValue valueWithCATransform3D:CATransform3DMakeScale(1.0, 1.0, 1.0)],
                      [NSValue valueWithCATransform3D:CATransform3DMakeScale(peakScale, peakScale, 1.0)],
                      [NSValue valueWithCATransform3D:CATransform3DMakeScale(1.0, 1.0, 1.0)] ];
    pulse.keyTimes = @[ @(0.0), @(0.45), @(1.0) ];
    pulse.duration = 0.5;
    pulse.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [layer addAnimation:pulse forKey:@"flourishPulse"];
    layer.shadowColor = [UIColor colorWithWhite:1.0 alpha:1.0].CGColor;
    layer.shadowRadius = 6.0;
    layer.shadowOffset = CGSizeZero;
    CAKeyframeAnimation *glow = [CAKeyframeAnimation animationWithKeyPath:@"shadowOpacity"];
    glow.values = @[ @(0.0), @(0.55), @(0.0) ];
    glow.keyTimes = @[ @(0.0), @(0.45), @(1.0) ];
    glow.duration = 0.5;
    [layer addAnimation:glow forKey:@"flourishGlow"];
    [sLog logLevel:1 tag:tag.length ? tag : @"ELEMENT" format:@"flourish: %@", what];
}

@implementation OITICheckBadgeView {
    CAShapeLayer *_check;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = OITIDownloadGreen();
        self.userInteractionEnabled = NO;
        _check = [CAShapeLayer layer];
        _check.fillColor = nil;
        _check.strokeColor = UIColor.whiteColor.CGColor;
        _check.lineCap = kCALineCapRound;
        _check.lineJoin = kCALineJoinRound;
        [self.layer addSublayer:_check];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat d = MIN(self.bounds.size.width, self.bounds.size.height);
    self.layer.cornerRadius = d / 2.0;
    _check.frame = self.bounds;
    _check.lineWidth = MAX(1.5, d * 0.11);
    UIBezierPath *path = [UIBezierPath bezierPath];   // the same proportions as the Minimal look's check
    [path moveToPoint:CGPointMake(d * 0.28, d * 0.52)];
    [path addLineToPoint:CGPointMake(d * 0.43, d * 0.67)];
    [path addLineToPoint:CGPointMake(d * 0.72, d * 0.35)];
    _check.path = path.CGPath;
}
- (void)playAnimated:(BOOL)animated {
    [self layoutIfNeeded];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _check.strokeEnd = 1.0;
    [CATransaction commit];
    if (!animated) return;
    self.transform = CGAffineTransformMakeScale(0.5, 0.5);
    self.alpha = 0.0;
    [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.7 initialSpringVelocity:0.0 options:0 animations:^{
        self.transform = CGAffineTransformIdentity;
        self.alpha = 1.0;
    } completion:nil];
    CABasicAnimation *draw = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
    draw.fromValue = @0.0;
    draw.toValue = @1.0;
    draw.duration = 0.28;
    draw.beginTime = [_check convertTime:CACurrentMediaTime() fromLayer:nil] + 0.14;
    draw.fillMode = kCAFillModeBackwards;
    draw.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [_check addAnimation:draw forKey:@"draw"];
}
@end

// The expanded body of the download element: the bar with one line of text under it.
OITINoticeStackView *OITIBuildDownloadStack(OITIProgressBarView **barOut, UILabel **detailOut) {
    OITIProgressBarView *bar = [[OITIProgressBarView alloc] initWithFrame:CGRectZero];
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *detail = [[UILabel alloc] init];
    detail.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];
    detail.textColor = [UIColor colorWithWhite:1.0 alpha:0.8];
    detail.numberOfLines = 1;
    detail.lineBreakMode = NSLineBreakByTruncatingTail;
    detail.adjustsFontSizeToFitWidth = YES;
    detail.minimumScaleFactor = 0.8;
    detail.text = @" ";
    OITINoticeStackView *stack = [OITINoticeStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentFill;
    stack.distribution = UIStackViewDistributionFill;
    stack.spacing = 7;
    [stack addArrangedSubview:bar];
    [stack addArrangedSubview:detail];
    CGSize size = [stack sizeThatFits:CGSizeMake(260, CGFLOAT_MAX)];
    stack.frame = CGRectMake(0, 0, size.width, size.height);
    *barOut = bar;
    *detailOut = detail;
    return stack;
}


// ---- The expanded list inside the Minimal pill (DESIGN-Simultaneous-Downloads.md) -------------------------
// One row per running download under a header (the aggregate percentage and a chevron). Pure presentation: the
// tracker feeds it row dictionaries (the contract is at OITIDownloadRowData in OITIDownloadTracker.xm) and asks
// for the height the pill's relayout needs. The pill owns the taps; bundleIDAtPoint: tells it which running row
// is under a point. The rows are a fixed height, so the height does not depend on the width.
static const CGFloat kOITIExpandedTopPadding = 4.0;
static const CGFloat kOITIExpandedHeaderHeight = 16.0;
static const CGFloat kOITIExpandedGap = 6.0;
static const CGFloat kOITIRowHeight = 36.0;
static const CGFloat kOITIExpandedBottomPadding = 6.0;
static const CGFloat kOITIExpandedSidePadding = 12.0;
static const NSUInteger kOITIRowLimit = 5;   // beyond this: the 4 most-advanced rows plus a "+N more" line

static UILabel *OITIDownloadListLabel(CGFloat size, UIFontWeight weight, UIColor *color, NSTextAlignment alignment) {
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont monospacedDigitSystemFontOfSize:size weight:weight];
    label.textColor = color;
    label.textAlignment = alignment;
    label.numberOfLines = 1;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.text = @" ";
    return label;
}

// One row: a title line (app · file, with its own percentage on the right) and a detail line under it (its own
// bytes · speed · estimate, or the state word), with a hairline at the bottom.
@interface OITIDownloadRowLine : UIView
@property (nonatomic, strong, readonly) UILabel *title;
@property (nonatomic, strong, readonly) UILabel *percent;
@property (nonatomic, strong, readonly) UILabel *detail;
@end

@implementation OITIDownloadRowLine {
    UIView *_separator;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _title = OITIDownloadListLabel(12, UIFontWeightMedium, [UIColor colorWithWhite:1.0 alpha:0.92], NSTextAlignmentLeft);
        _percent = OITIDownloadListLabel(11, UIFontWeightSemibold, [UIColor colorWithWhite:1.0 alpha:0.9], NSTextAlignmentRight);
        _detail = OITIDownloadListLabel(10, UIFontWeightMedium, [UIColor colorWithWhite:1.0 alpha:0.6], NSTextAlignmentLeft);
        _separator = [[UIView alloc] init];
        _separator.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
        for (UIView *view in @[_title, _percent, _detail, _separator]) [self addSubview:view];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    _title.frame = CGRectMake(0, 1, MAX(0, w - 46), 16);
    _percent.frame = CGRectMake(w - 44, 1, 44, 16);
    _detail.frame = CGRectMake(0, 18, w, 14);
    _separator.frame = CGRectMake(0, kOITIRowHeight - 0.5, w, 0.5);
}
@end

@implementation OITIDownloadExpandedView {
    UILabel *_header;
    UILabel *_percent;
    UIImageView *_chevron;
    UILabel *_more;
    NSMutableArray<OITIDownloadRowLine *> *_rowLines;
    NSArray<NSDictionary *> *_rows;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _header = OITIDownloadListLabel(11, UIFontWeightSemibold, [UIColor colorWithWhite:1.0 alpha:0.9], NSTextAlignmentLeft);
        _percent = OITIDownloadListLabel(11, UIFontWeightMedium, [UIColor colorWithWhite:1.0 alpha:0.9], NSTextAlignmentRight);
        _more = OITIDownloadListLabel(11, UIFontWeightMedium, [UIColor colorWithWhite:1.0 alpha:0.6], NSTextAlignmentLeft);
        _more.hidden = YES;
        UIImage *chevronImage = [UIImage systemImageNamed:@"chevron.up"];
        _chevron = [[UIImageView alloc] initWithImage:chevronImage];
        _chevron.tintColor = [UIColor colorWithWhite:1.0 alpha:0.7];
        _chevron.contentMode = UIViewContentModeScaleAspectFit;
        _chevron.hidden = chevronImage == nil;
        for (UIView *view in @[_header, _percent, _chevron, _more]) [self addSubview:view];
        _rowLines = [NSMutableArray array];
        _rows = @[];
        _maxWidth = 260.0;
        _showsHeader = YES;
    }
    return self;
}

- (CGFloat)effectiveWidth {
    return _maxWidth > 0 ? _maxWidth : 260.0;
}

// More than the limit: the 4 most-advanced rows plus the "+N more" line in the fifth slot.
- (NSUInteger)visibleRowSlots {
    return _rows.count > kOITIRowLimit ? 4 + 1 : _rows.count;
}

- (void)updateWithHeader:(NSString *)header percent:(NSString *)percent rows:(NSArray<NSDictionary *> *)rows {
    _rows = rows ?: @[];
    if (header.length && ![_header.text isEqualToString:header]) _header.text = header;
    if (percent.length && ![_percent.text isEqualToString:percent]) _percent.text = percent;
    NSUInteger limit = _rows.count > kOITIRowLimit ? 4 : _rows.count;
    _more.hidden = _rows.count <= kOITIRowLimit;
    if (_rows.count > kOITIRowLimit) {
        NSString *moreText = [NSString stringWithFormat:@"+%lu more", (unsigned long)(_rows.count - 4)];
        if (![_more.text isEqualToString:moreText]) _more.text = moreText;
    }
    while (_rowLines.count < limit) {
        OITIDownloadRowLine *line = [[OITIDownloadRowLine alloc] initWithFrame:CGRectZero];
        [_rowLines addObject:line];
        [self addSubview:line];
    }
    while (_rowLines.count > limit) {
        OITIDownloadRowLine *line = _rowLines.lastObject;
        [_rowLines removeLastObject];
        [line removeFromSuperview];
    }
    for (NSUInteger i = 0; i < limit; i++) {
        NSDictionary *row = _rows[i];
        OITIDownloadRowLine *line = _rowLines[i];
        NSString *title = row[@"titleLine"];
        if ([title isKindOfClass:[NSString class]] && ![line.title.text isEqualToString:title]) line.title.text = title;
        NSString *percentText = row[@"percentText"];
        if ([percentText isKindOfClass:[NSString class]] && ![line.percent.text isEqualToString:percentText]) line.percent.text = percentText;
        NSString *detail = row[@"detailText"];
        if ([detail isKindOfClass:[NSString class]] && ![line.detail.text isEqualToString:detail]) line.detail.text = detail;
        // Ending rows (increment C) colour their right-hand text: Done in the system green, Cancelled in the red.
        BOOL completed = [row[@"completed"] boolValue];
        BOOL cancelled = [row[@"cancelled"] boolValue];
        line.percent.textColor = completed ? OITIDownloadGreen() : (cancelled ? OITIDownloadRed() : [UIColor colorWithWhite:1.0 alpha:0.9]);
    }
    [self setNeedsLayout];
}

- (CGFloat)heightForWidth:(CGFloat)width {
    return kOITIExpandedTopPadding + (_showsHeader ? kOITIExpandedHeaderHeight + kOITIExpandedGap : 0)
         + [self visibleRowSlots] * kOITIRowHeight + kOITIExpandedBottomPadding;
}

// The element's secondary stack measures through these when the list is swapped in (the pill sizes it the same
// way), so the height it reports is the height it lays out at. The width is capped at maxWidth -- the element's
// host sets it to the width the collapsed content proved, because the element's content area is narrower than
// the pill's and a too-wide list clips its right-hand column.
- (CGSize)intrinsicContentSize {
    return CGSizeMake([self effectiveWidth], [self heightForWidth:[self effectiveWidth]]);
}
- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat w = size.width > 0 ? MIN(size.width, [self effectiveWidth]) : [self effectiveWidth];
    return CGSizeMake(w, [self heightForWidth:w]);
}

// The geometry diagnostic (level 1): where the list and every part of it actually landed, with the row texts, so
// a remote device check can verify the layout numerically instead of by eye.
- (NSString *)geometryDescription {
    NSMutableString *out = [NSMutableString stringWithFormat:@"list bounds=%@ inWindow=%@ maxWidth=%.0f | header frame=%@ inWindow=%@ text='%@' | percent frame=%@ inWindow=%@ text='%@'",
        NSStringFromCGRect(self.bounds), NSStringFromCGRect([self convertRect:self.bounds toView:nil]), _maxWidth,
        NSStringFromCGRect(_header.frame), NSStringFromCGRect([_header convertRect:_header.bounds toView:nil]), _header.text,
        NSStringFromCGRect(_percent.frame), NSStringFromCGRect([_percent convertRect:_percent.bounds toView:nil]), _percent.text];
    if (!_chevron.hidden) {
        [out appendFormat:@" | chevron frame=%@ inWindow=%@", NSStringFromCGRect(_chevron.frame), NSStringFromCGRect([_chevron convertRect:_chevron.bounds toView:nil])];
    }
    for (UIView *view in self.subviews) {
        if (![view isKindOfClass:[OITIDownloadRowLine class]]) continue;
        OITIDownloadRowLine *line = (OITIDownloadRowLine *)view;
        [out appendFormat:@"\n  row frame=%@ inWindow=%@ title='%@' percent='%@' detail='%@'",
         NSStringFromCGRect(line.frame), NSStringFromCGRect([line convertRect:line.bounds toView:nil]),
         line.title.text, line.percent.text, line.detail.text];
    }
    return out;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat side = kOITIExpandedSidePadding;
    // The element's copy hides the header: its chrome (headline, trailing percentage, chevron) already says it,
    // and repeating it inside the list read as the question twice -- the duplication the owner rejected on the
    // AirPods prompt. The pill keeps its header (the aggregate content is hidden while the list is open).
    _header.hidden = !_showsHeader;
    _percent.hidden = !_showsHeader;
    _chevron.hidden = !_showsHeader || _chevron.image == nil;
    CGFloat chevronW = _chevron.hidden ? 0.0 : 14.0;
    CGFloat percentW = 44.0;   // "25%" needs ~26 pt at this size; the column used to waste 58 of a narrow slot
    _header.frame = CGRectMake(side, kOITIExpandedTopPadding, MAX(0, w - 2 * side - chevronW - percentW), kOITIExpandedHeaderHeight);
    _percent.frame = CGRectMake(w - side - chevronW - percentW, kOITIExpandedTopPadding, percentW, kOITIExpandedHeaderHeight);
    _chevron.frame = CGRectMake(w - side - 11, kOITIExpandedTopPadding, 11, kOITIExpandedHeaderHeight);
    CGFloat rowX = MAX(4.0, side - 4.0);
    CGFloat rowW = MAX(0, w - 2 * rowX);
    CGFloat y = kOITIExpandedTopPadding + (_showsHeader ? kOITIExpandedHeaderHeight + kOITIExpandedGap : 0);
    for (OITIDownloadRowLine *line in _rowLines) {
        line.frame = CGRectMake(rowX, y, rowW, kOITIRowHeight);
        y += kOITIRowHeight;
    }
    if (!_more.hidden) {
        _more.frame = CGRectMake(rowX, y + (kOITIRowHeight - 14) / 2.0, rowW, 14);
    }
}

- (NSString *)bundleIDAtPoint:(CGPoint)p {
    for (OITIDownloadRowLine *line in _rowLines) {
        if (!CGRectContainsPoint(line.frame, p)) continue;
        NSUInteger index = [_rowLines indexOfObject:line];
        if (index >= _rows.count) return nil;
        NSDictionary *row = _rows[index];
        // Ending rows are inert (increment C gives them their holds); a running row opens its app.
        if ([row[@"completed"] boolValue] || [row[@"cancelled"] boolValue]) return nil;
        NSString *bundleID = row[@"bundleID"];
        return [bundleID isKindOfClass:[NSString class]] && bundleID.length ? bundleID : nil;
    }
    return nil;
}
@end
