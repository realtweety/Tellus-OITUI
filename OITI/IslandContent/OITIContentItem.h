// OITIContentItem.h -- one piece of content Insula can show in the Island (Island content architecture,
// DESIGN-Island-Content.md section 5.1).
//
// Phase 1 covers the Detailed download item. The item dictionary stays the single source of truth (it is owned
// by the notification presenter, OITINoticePresenter.xm); an OITIContentItem is a typed, read-only view over
// that dictionary, not a second storage. It exists so the queue -- and later the rules -- can hand out and
// reason about "an Island item" without every caller reaching into dictionary string keys.
//
// Main thread only, like the rest of the Island content path.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OITIContentKind) {
    OITIContentKindNotification = 0,
    OITIContentKindDownload,
    OITIContentKindHello,
    OITIContentKindPrompt,
};

@interface OITIContentItem : NSObject

// What kind of content this is. Set by whoever creates the item (the queue knows for a download).
@property (nonatomic, readonly) OITIContentKind kind;

// The standard content slots (the presenter's item keys: leadingView, trailingView, primaryView,
// secondaryView). nil when the kind does not use that slot.
@property (nonatomic, readonly, nullable) UIView *leadingView;
@property (nonatomic, readonly, nullable) UIView *trailingView;
@property (nonatomic, readonly, nullable) UIView *primaryView;
@property (nonatomic, readonly, nullable) UIView *secondaryView;

// The Detailed download look's extra slots (the presenter's downloadBar and downloadDetail keys).
@property (nonatomic, readonly, nullable) UIView *downloadBar;
@property (nonatomic, readonly, nullable) UIView *downloadDetail;

// Internal: the queue creates an item over a dictionary the presenter already owns. The dictionary is kept by
// reference (never copied): the presenter keeps mutating it, and the item must see those changes.
- (instancetype)initWithDictionary:(NSDictionary *)item kind:(OITIContentKind)kind;

@end

NS_ASSUME_NONNULL_END