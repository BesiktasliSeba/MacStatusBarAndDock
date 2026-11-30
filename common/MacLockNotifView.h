// MacLockNotifView.h -- UIKit strip & expanded group bar for grouped Lock Screen notifications (1.8.9.2).
// Included by macsettings/MacLockScreen.x. Uses MLTagOurs on all custom views so MacLockCoexist.h skips them cleanly.
#pragma once
#import <UIKit/UIKit.h>
#include "MacLockNotifModel.h"

@interface UIImage (MSBDLockAppIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

static NSCache<NSString *, UIImage *> *MLNotifIconCache(void) {
    static NSCache *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = [NSCache new];
        c.countLimit = 32;
    });
    return c;
}

static UIImage *MLNotifFallbackBellIcon(void) {
    static UIImage *bell;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(34.0, 34.0)];
        bell = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIColor colorWithWhite:0.16 alpha:0.92] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 34.0, 34.0) cornerRadius:8.0] fill];
            UIImage *sym = [UIImage systemImageNamed:@"bell.badge.fill"
                                   withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16.0 weight:UIFontWeightSemibold]];
            [[UIColor whiteColor] setFill];
            UIImage *tinted = [sym imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
            [tinted drawAtPoint:CGPointMake(round((34.0 - tinted.size.width) * 0.5), round((34.0 - tinted.size.height) * 0.5))];
        }];
    });
    return bell;
}

static UIImage *MLNotifResolveIcon(NSString *sectionID, id notifRequest) {
    if (sectionID.length) {
        UIImage *cached = [MLNotifIconCache() objectForKey:sectionID];
        if (cached) return cached;
        if ([UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
            CGFloat sc = [UIScreen mainScreen].scale ?: 2.0;
            UIImage *ico = [UIImage _applicationIconImageForBundleIdentifier:sectionID format:2 scale:sc];
            if (!ico) ico = [UIImage _applicationIconImageForBundleIdentifier:sectionID format:0 scale:sc];
            if (ico && ico.size.width > 1.0) {
                [MLNotifIconCache() setObject:ico forKey:sectionID];
                return ico;
            }
        }
    }
    if (notifRequest) {
        SEL pSel = NSSelectorFromString(@"parentSectionIdentifier");
        if ([notifRequest respondsToSelector:pSel]) {
            id parentID = ((id (*)(id, SEL))objc_msgSend)(notifRequest, pSel);
            if ([parentID isKindOfClass:[NSString class]] && [(NSString *)parentID length] && ![parentID isEqualToString:sectionID]) {
                UIImage *pIco = MLNotifResolveIcon(parentID, nil);
                if (pIco && pIco != MLNotifFallbackBellIcon()) return pIco;
            }
        }
        SEL cSel = NSSelectorFromString(@"content");
        id content = [notifRequest respondsToSelector:cSel] ? ((id (*)(id, SEL))objc_msgSend)(notifRequest, cSel) : nil;
        if (content) {
            SEL iconsSel = NSSelectorFromString(@"icons");
            id icons = [content respondsToSelector:iconsSel] ? ((id (*)(id, SEL))objc_msgSend)(content, iconsSel) : nil;
            if ([icons isKindOfClass:[NSArray class]] && [(NSArray *)icons firstObject]) {
                id first = [(NSArray *)icons firstObject];
                if ([first isKindOfClass:[UIImage class]]) {
                    if (sectionID.length) [MLNotifIconCache() setObject:first forKey:sectionID];
                    return first;
                }
            }
            SEL iconSel = NSSelectorFromString(@"icon");
            id one = [content respondsToSelector:iconSel] ? ((id (*)(id, SEL))objc_msgSend)(content, iconSel) : nil;
            if ([one isKindOfClass:[UIImage class]]) {
                if (sectionID.length) [MLNotifIconCache() setObject:one forKey:sectionID];
                return one;
            }
        }
    }
    return MLNotifFallbackBellIcon();
}

@interface MLNotifItemButton : UIControl <UIContextMenuInteractionDelegate>
@property (nonatomic, copy) NSString *sectionID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic) NSUInteger badgeCount;
@property (nonatomic, copy) void (^onClearSection)(NSString *secID);
- (void)configureWithEntry:(MLNotifGroupEntry *)entry icon:(UIImage *)icon selectedSection:(NSString *)selectedSec;
@end

@implementation MLNotifItemButton {
    UIImageView *_iconView;
    UIView *_pillView;
    UILabel *_pillLabel;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        MLTagOurs(self.layer);
        _iconView = [[UIImageView alloc] initWithFrame:CGRectMake(5.0, 6.0, 34.0, 34.0)];
        _iconView.layer.cornerRadius = 8.0;
        _iconView.layer.cornerCurve = kCACornerCurveContinuous;
        _iconView.clipsToBounds = YES;
        _iconView.contentMode = UIViewContentModeScaleAspectFill;
        MLTagOurs(_iconView.layer);
        [self addSubview:_iconView];

        _pillView = [UIView new];
        _pillView.backgroundColor = [UIColor colorWithRed:28/255.0 green:28/255.0 blue:30/255.0 alpha:0.88];
        _pillView.layer.cornerRadius = 9.0;
        _pillView.layer.cornerCurve = kCACornerCurveContinuous;
        _pillView.layer.borderWidth = 0.5;
        _pillView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.28].CGColor;
        _pillView.userInteractionEnabled = NO;
        MLTagOurs(_pillView.layer);
        [self addSubview:_pillView];

        _pillLabel = [UILabel new];
        _pillLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.0 weight:UIFontWeightSemibold];
        _pillLabel.textColor = [UIColor whiteColor];
        _pillLabel.textAlignment = NSTextAlignmentCenter;
        MLTagOurs(_pillLabel.layer);
        [_pillView addSubview:_pillLabel];

        [self addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    }
    return self;
}

- (void)configureWithEntry:(MLNotifGroupEntry *)entry icon:(UIImage *)icon selectedSection:(NSString *)selectedSec {
    self.sectionID = entry.sectionID;
    self.appName = entry.appName;
    NSUInteger prevCount = self.badgeCount;
    self.badgeCount = entry.count;
    _iconView.image = icon ?: MLNotifFallbackBellIcon();

    BOOL anySelected = selectedSec.length > 0;
    BOOL isSelected = anySelected && [selectedSec isEqualToString:entry.sectionID];
    self.alpha = (!anySelected || isSelected) ? 1.0 : 0.55;
    _iconView.layer.borderWidth = isSelected ? 1.5 : 0.0;
    _iconView.layer.borderColor = isSelected ? [UIColor colorWithWhite:1.0 alpha:0.85].CGColor : NULL;

    NSString *btxt = MLNotifBadgeText(entry.count);
    _pillView.hidden = (btxt == nil);
    if (btxt) {
        _pillLabel.text = btxt;
        [_pillLabel sizeToFit];
        CGFloat pw = MAX(18.0, ceil(_pillLabel.bounds.size.width) + 10.0);
        _pillView.frame = CGRectMake(39.0 - pw + 5.0, 2.0, pw, 18.0);
        _pillLabel.frame = _pillView.bounds;
        if (prevCount > 0 && entry.count > prevCount) {
            _pillView.transform = CGAffineTransformMakeScale(1.16, 1.16);
            [UIView animateWithDuration:0.18 animations:^{ self->_pillView.transform = CGAffineTransformIdentity; }];
        }
    }
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %lu notifications", entry.appName ?: @"App", (unsigned long)entry.count];
}

- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location {
    NSString *sec = self.sectionID;
    NSString *title = [NSString stringWithFormat:@"Clear %@ (%lu)", self.appName ?: @"Notifications", (unsigned long)self.badgeCount];
    __weak MLNotifItemButton *weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested) {
        UIAction *clearAct = [UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"xmark.circle"] identifier:nil handler:^(__kindof UIAction *action) {
            MLNotifItemButton *me = weakSelf;
            if (me && me.onClearSection && sec.length) me.onClearSection(sec);
        }];
        clearAct.attributes = UIMenuElementAttributesDestructive;
        return [UIMenu menuWithTitle:@"" children:@[clearAct]];
    }];
}
@end

@interface MLNotifStripView : UIView
@property (nonatomic, copy) void (^onTapSection)(NSString *sectionID);
@property (nonatomic, copy) void (^onClearSection)(NSString *sectionID);
- (void)reloadWithGroups:(NSArray<MLNotifGroupEntry *> *)groups selectedSection:(NSString *)selectedSec iconProvider:(UIImage *(^)(NSString *secID))iconProvider;
@end

@implementation MLNotifStripView {
    UIScrollView *_scroll;
    NSMutableArray<MLNotifItemButton *> *_buttons;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        MLTagOurs(self.layer);
        _scroll = [[UIScrollView alloc] initWithFrame:self.bounds];
        _scroll.showsHorizontalScrollIndicator = NO;
        _scroll.showsVerticalScrollIndicator = NO;
        _scroll.alwaysBounceHorizontal = NO;
        MLTagOurs(_scroll.layer);
        [self addSubview:_scroll];
        _buttons = [NSMutableArray array];
    }
    return self;
}

- (void)reloadWithGroups:(NSArray<MLNotifGroupEntry *> *)groups selectedSection:(NSString *)selectedSec iconProvider:(UIImage *(^)(NSString *secID))iconProvider {
    while (_buttons.count > groups.count) {
        [_buttons.lastObject removeFromSuperview];
        [_buttons removeLastObject];
    }
    while (_buttons.count < groups.count) {
        MLNotifItemButton *b = [[MLNotifItemButton alloc] initWithFrame:CGRectMake(0, 0, 44.0, 46.0)];
        [b addTarget:self action:@selector(ml_btnTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_scroll addSubview:b];
        [_buttons addObject:b];
    }
    __weak MLNotifStripView *weakSelf = self;
    for (NSUInteger i = 0; i < groups.count; i++) {
        MLNotifGroupEntry *g = groups[i];
        MLNotifItemButton *b = _buttons[i];
        b.onClearSection = ^(NSString *secID) {
            MLNotifStripView *me = weakSelf;
            if (me && me.onClearSection) me.onClearSection(secID);
        };
        UIImage *ico = iconProvider ? iconProvider(g.sectionID) : MLNotifResolveIcon(g.sectionID, nil);
        [b configureWithEntry:g icon:ico selectedSection:selectedSec];
    }
    [self setNeedsLayout];
}

- (void)ml_btnTapped:(MLNotifItemButton *)sender {
    if (self.onTapSection && sender.sectionID.length) self.onTapSection(sender.sectionID);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _scroll.frame = self.bounds;
    NSUInteger n = _buttons.count;
    CGFloat itemW = 44.0, step = 44.0; // 34 pt icon + 10 pt spacing = 44 pt pitch
    CGFloat contentW = n > 0 ? (n * step) : 0.0;
    _scroll.contentSize = CGSizeMake(contentW, self.bounds.size.height);
    CGFloat insetX = contentW < self.bounds.size.width ? floor((self.bounds.size.width - contentW) * 0.5) : 4.0;
    _scroll.contentInset = UIEdgeInsetsMake(0, insetX, 0, insetX);
    for (NSUInteger i = 0; i < n; i++) {
        _buttons[i].frame = CGRectMake(i * step, 0, itemW, 46.0);
    }
}
@end

@interface MLHitSlopButton : UIButton
@end

@implementation MLHitSlopButton
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGRect b = self.bounds;
    CGFloat dx = b.size.width < 44.0 ? (b.size.width - 44.0) * 0.5 : 0.0;
    CGFloat dy = b.size.height < 32.0 ? (b.size.height - 32.0) * 0.5 : 0.0;
    return CGRectContainsPoint(CGRectInset(b, dx, dy), point);
}
@end

@interface MLNotifGroupBar : UIView
@property (nonatomic, copy) NSString *sectionID;
@property (nonatomic, copy) void (^onShowLess)(void);
@property (nonatomic, copy) void (^onClear)(NSString *sectionID);
- (void)configureWithAppName:(NSString *)appName sectionID:(NSString *)secID;
@end

@implementation MLNotifGroupBar {
    UILabel *_titleLbl;
    UIButton *_lessBtn;
    UIButton *_clearBtn;
}

static UIButton *MLMakeCapsuleBarButton(NSString *title) {
    UIButton *b = [MLHitSlopButton buttonWithType:UIButtonTypeCustom];
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.userInteractionEnabled = NO;
    blur.layer.cornerRadius = 12.0;
    blur.layer.cornerCurve = kCACornerCurveContinuous;
    blur.clipsToBounds = YES;
    blur.tag = 901;
    MLTagOurs(blur.layer);
    [b addSubview:blur];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.92] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    [b bringSubviewToFront:b.titleLabel];
    MLTagOurs(b.layer);
    return b;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        MLTagOurs(self.layer);
        _titleLbl = [UILabel new];
        _titleLbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
        _titleLbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.94];
        _titleLbl.layer.shadowColor = [UIColor blackColor].CGColor;
        _titleLbl.layer.shadowOpacity = 0.35;
        _titleLbl.layer.shadowRadius = 3.0;
        _titleLbl.layer.shadowOffset = CGSizeZero;
        MLTagOurs(_titleLbl.layer);
        [self addSubview:_titleLbl];

        _lessBtn = MLMakeCapsuleBarButton(@"Show Less");
        [_lessBtn addTarget:self action:@selector(ml_lessTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_lessBtn];

        _clearBtn = MLMakeCapsuleBarButton(@"Clear");
        [_clearBtn addTarget:self action:@selector(ml_clearTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_clearBtn];

        UISwipeGestureRecognizer *up = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(ml_lessTapped)];
        up.direction = UISwipeGestureRecognizerDirectionUp;
        [self addGestureRecognizer:up];
    }
    return self;
}

- (void)configureWithAppName:(NSString *)appName sectionID:(NSString *)secID {
    self.sectionID = secID;
    _titleLbl.text = appName ?: @"Notifications";
    [self setNeedsLayout];
}

- (void)ml_lessTapped {
    if (self.onShowLess) self.onShowLess();
}

- (void)ml_clearTapped {
    if (self.onClear && self.sectionID.length) self.onClear(self.sectionID);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    CGFloat clearW = 56.0, lessW = 82.0;
    _clearBtn.frame = CGRectMake(w - clearW, (h - 28.0) * 0.5, clearW, 28.0);
    [_clearBtn viewWithTag:901].frame = CGRectMake(0, 2.0, clearW, 24.0);
    _lessBtn.frame = CGRectMake(w - clearW - 8.0 - lessW, (h - 28.0) * 0.5, lessW, 28.0);
    [_lessBtn viewWithTag:901].frame = CGRectMake(0, 2.0, lessW, 24.0);
    _titleLbl.frame = CGRectMake(4.0, 0, MAX(40.0, CGRectGetMinX(_lessBtn.frame) - 12.0), h);
}
@end
