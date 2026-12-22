// OITIContentItem.m -- see the header. A typed, read-only view over the presenter's item dictionary; every
// accessor is a plain read of the dictionary key it mirrors, so behaviour is identical to the old
// item[@"key"] reads it replaces.

#import "IslandContent/OITIContentItem.h"

@implementation OITIContentItem
{
    NSDictionary *_item;   // kept by reference (the presenter owns and mutates it); never copied
    OITIContentKind _kind;
}

- (instancetype)initWithDictionary:(NSDictionary *)item kind:(OITIContentKind)kind
{
    self = [super init];
    if (self) {
        _item = item;
        _kind = kind;
    }
    return self;
}

- (OITIContentKind)kind { return _kind; }

- (UIView *)leadingView   { return _item[@"leadingView"]; }
- (UIView *)trailingView  { return _item[@"trailingView"]; }
- (UIView *)primaryView   { return _item[@"primaryView"]; }
- (UIView *)secondaryView { return _item[@"secondaryView"]; }
- (UIView *)downloadBar   { return _item[@"downloadBar"]; }
- (UIView *)downloadDetail { return _item[@"downloadDetail"]; }

@end