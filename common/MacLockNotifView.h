// MacLockNotifView.h -- Axon-parity UIKit icon strip for grouped Lock Screen notifications (1.8.9.5).
// Included by macsettings/MacLockScreen.x. Uses MLTagOurs on all custom layers so MacLockCoexist.h skips them cleanly.
#pragma once
#import <UIKit/UIKit.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include "MacLockNotifModel.h"

@interface UIImage (MSBDLockAppIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

static NSCache<NSString *, UIImage *> *MLNotifIconCache(void) {
    static NSCache *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = [NSCache new];
        c.countLimit = 48;
    });
    return c;
}

static NSCache<NSString *, NSArray *> *MLNotifColorCache(void) {
    static NSCache *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = [NSCache new];
        c.countLimit = 48;
    });
    return c;
}

// A theme engine's refresh (SnowBoard's refreshComplete): the strip asks each app's icon and pill colour again (macsettings/MacLockScreen.x).
static inline void MLNotifThemeRefreshed(void) {
    [MLNotifIconCache() removeAllObjects];
    [MLNotifColorCache() removeAllObjects];
}

static UIImage *MLNotifFallbackBellIcon(void) {
    static UIImage *bell;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        CGFloat side = MLS_NOTIF_ICON_SIZE;
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
        bell = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIColor colorWithWhite:0.18 alpha:0.94] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:10.0] fill];
            UIImage *sym = [UIImage systemImageNamed:@"bell.badge.fill"
                                   withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIFontWeightSemibold]];
            UIImage *tinted = [sym imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
            [tinted drawAtPoint:CGPointMake(round((side - tinted.size.width) * 0.5), round((side - tinted.size.height) * 0.5))];
        }];
    });
    return bell;
}

// SpringBoard's SBIconImageInfo (iPadOS 15-18: size, scale, continuous corner radius).
typedef struct { CGSize size; double scale; double continuousCornerRadius; } MLNotifIconImageInfo;

// Safely asks SpringBoard's icon model for the active (possibly themed) app icon before falling back to UIImage private API.
// The image as Axon asks for it: -getIconImage:2 where an SBIcon has it (none of iPadOS 15.6.1-18.5 does), else -iconImageWithInfo: with
// {60 x 60, scale 2, radius 0} (15.6.1-18.5). Clock's is SpringBoard's drawn clock face, not the app's white placeholder picture.
static UIImage *MLNotifSpringBoardIcon(NSString *sectionID) {
    if (!sectionID.length) return nil;
    Class icCls = objc_getClass("SBIconController");
    if (!icCls || ![icCls respondsToSelector:@selector(sharedInstance)]) return nil;
    id ic = ((id (*)(id, SEL))objc_msgSend)(icCls, @selector(sharedInstance));
    if (!ic) return nil;
    id model = nil;
    SEL modelSel = NSSelectorFromString(@"model");
    if ([ic respondsToSelector:modelSel]) {
        Method m = class_getInstanceMethod(object_getClass(ic), modelSel);
        const char *e = m ? method_getTypeEncoding(m) : NULL;
        if (e && e[0] == '@' && method_getNumberOfArguments(m) == 2) {
            model = ((id (*)(id, SEL))objc_msgSend)(ic, modelSel);
        }
    }
    if (!model) {
        SEL mapSel = NSSelectorFromString(@"homescreenIconViewMap");
        if ([ic respondsToSelector:mapSel]) {
            Method m = class_getInstanceMethod(object_getClass(ic), mapSel);
            const char *e = m ? method_getTypeEncoding(m) : NULL;
            if (e && e[0] == '@' && method_getNumberOfArguments(m) == 2) {
                id map = ((id (*)(id, SEL))objc_msgSend)(ic, mapSel);
                SEL imSel = NSSelectorFromString(@"iconModel");
                if (map && [map respondsToSelector:imSel]) {
                    Method im = class_getInstanceMethod(object_getClass(map), imSel);
                    const char *ie = im ? method_getTypeEncoding(im) : NULL;
                    if (ie && ie[0] == '@' && method_getNumberOfArguments(im) == 2) {
                        model = ((id (*)(id, SEL))objc_msgSend)(map, imSel);
                    }
                }
            }
        }
    }
    if (!model) return nil;
    SEL appIconSel = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
    if (![model respondsToSelector:appIconSel]) return nil;
    Method am = class_getInstanceMethod(object_getClass(model), appIconSel);
    const char *ae = am ? method_getTypeEncoding(am) : NULL;
    if (!ae || ae[0] != '@' || method_getNumberOfArguments(am) != 3) return nil;
    id sbIcon = ((id (*)(id, SEL, id))objc_msgSend)(model, appIconSel, sectionID);
    if (!sbIcon) return nil;
    SEL getImgSel = NSSelectorFromString(@"getIconImage:");
    if ([sbIcon respondsToSelector:getImgSel]) {
        Method gm = class_getInstanceMethod(object_getClass(sbIcon), getImgSel);
        const char *ge = gm ? method_getTypeEncoding(gm) : NULL;
        if (ge && ge[0] == '@' && method_getNumberOfArguments(gm) == 3) {
            char argT[16] = {0};
            method_getArgumentType(gm, 2, argT, sizeof(argT));
            if (argT[0] == 'i' || argT[0] == 'I') {
                id img = ((id (*)(id, SEL, int))objc_msgSend)(sbIcon, getImgSel, 2);
                if ([img isKindOfClass:[UIImage class]] && [(UIImage *)img size].width > 1.0) return img;
            } else if (argT[0] == 'q' || argT[0] == 'Q') {
                id img = ((id (*)(id, SEL, long long))objc_msgSend)(sbIcon, getImgSel, 2);
                if ([img isKindOfClass:[UIImage class]] && [(UIImage *)img size].width > 1.0) return img;
            }
        }
    }
    SEL infoSel = NSSelectorFromString(@"iconImageWithInfo:");
    if ([sbIcon respondsToSelector:infoSel]) {
        Method im = class_getInstanceMethod(object_getClass(sbIcon), infoSel);
        const char *ie = im ? method_getTypeEncoding(im) : NULL;
        if (ie && ie[0] == '@' && method_getNumberOfArguments(im) == 3) {
            char argT[64] = {0};
            method_getArgumentType(im, 2, argT, sizeof(argT));
            NSUInteger argSize = 0;
            if (argT[0] == '{') NSGetSizeAndAlignment(argT, &argSize, NULL);
            if (argSize == sizeof(MLNotifIconImageInfo)) {   // (a struct of four doubles, as SBIconImageInfo on 15.6.1-18.5)
                MLNotifIconImageInfo info = { CGSizeMake(60.0, 60.0), 2.0, 0.0 };
                id img = nil;
                @try { img = ((id (*)(id, SEL, MLNotifIconImageInfo))objc_msgSend)(sbIcon, infoSel, info); } @catch (NSException *e) { img = nil; }
                if ([img isKindOfClass:[UIImage class]] && [(UIImage *)img size].width > 1.0) return img;
            }
        }
    }
    return nil;
}

static UIImage *MLNotifResolveIcon(NSString *sectionID, id notifRequest) {
    if (sectionID.length) {
        UIImage *cached = [MLNotifIconCache() objectForKey:sectionID];
        if (cached) return cached;
        UIImage *sbIco = MLNotifSpringBoardIcon(sectionID);
        if (sbIco) {
            [MLNotifIconCache() setObject:sbIco forKey:sectionID];
            return sbIco;
        }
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

// The pill's colour as Axon's (iPadOS 15.6.1): the icon drawn into a 1x1 premultiplied context, that pixel as it is (MLNotifBadgePillRGB), so the
// icon's transparent corners darken it as they do Axon's; white text (MLNotifBadgeNeedsDarkText).
static UIColor *MLNotifBadgeColorForIcon(UIImage *icon, NSString *cacheKey, BOOL *outDarkText) {
    if (cacheKey.length) {
        NSArray *cached = [MLNotifColorCache() objectForKey:cacheKey];
        if (cached.count == 2) {
            if (outDarkText) *outDarkText = [cached[1] boolValue];
            return cached[0];
        }
    }
    uint8_t r = 68, g = 68, b = 72;
    CGImageRef cg = icon.CGImage;
    if (cg) {
        uint8_t px[4] = {0, 0, 0, 0};
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        CGColorSpaceRelease(cs);
        if (ctx) {
            CGContextSetInterpolationQuality(ctx, kCGInterpolationMedium);
            CGContextDrawImage(ctx, CGRectMake(0, 0, 1, 1), cg);
            CGContextRelease(ctx);
            if (px[3] > 8) {
                uint8_t rgb[3];
                MLNotifBadgePillRGB(px, rgb);
                r = rgb[0];
                g = rgb[1];
                b = rgb[2];
            }
        }
    }
    BOOL darkText = MLNotifBadgeNeedsDarkText(r, g, b);
    UIColor *col = [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
    if (cacheKey.length) [MLNotifColorCache() setObject:@[ col, @(darkText) ] forKey:cacheKey];
    if (outDarkText) *outDarkText = darkText;
    return col;
}

@interface MLNotifAppCell : UICollectionViewCell
@property (nonatomic, copy) NSString *sectionID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic) NSUInteger badgeCount;
@property (nonatomic, copy) void (^onLongPress)(MLNotifAppCell *cell);
- (void)configureWithEntry:(MLNotifGroupEntry *)entry icon:(UIImage *)icon selected:(BOOL)selected;
- (void)setSelectedAppearance:(BOOL)selected animated:(BOOL)animated;
@end

@implementation MLNotifAppCell {
    UIImageView *_iconView;
    UILabel *_badgeLabel;
    BOOL _isMarkedSelected;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.layer.cornerRadius = MLS_NOTIF_CELL_RADIUS;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.masksToBounds = YES;
        MLTagOurs(self.layer);
        MLTagOurs(self.contentView.layer);

        _iconView = [[UIImageView alloc] initWithFrame:CGRectMake(MLS_NOTIF_ICON_X, MLS_NOTIF_ICON_Y, MLS_NOTIF_ICON_SIZE, MLS_NOTIF_ICON_SIZE)];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.userInteractionEnabled = NO;
        MLTagOurs(_iconView.layer);
        [self.contentView addSubview:_iconView];

        _badgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(round((MLS_NOTIF_CELL_W - MLS_NOTIF_BADGE_MIN_W) * 0.5), MLS_NOTIF_BADGE_Y, MLS_NOTIF_BADGE_MIN_W, MLS_NOTIF_BADGE_H)];
        _badgeLabel.font = [UIFont boldSystemFontOfSize:14.0];
        _badgeLabel.textAlignment = NSTextAlignmentCenter;
        _badgeLabel.layer.cornerRadius = MLS_NOTIF_BADGE_RADIUS;
        _badgeLabel.layer.masksToBounds = YES;
        _badgeLabel.userInteractionEnabled = NO;
        MLTagOurs(_badgeLabel.layer);
        [self.contentView addSubview:_badgeLabel];

        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(ml_handleLongPress:)];
        lp.minimumPressDuration = 0.5;
        [self addGestureRecognizer:lp];
    }
    return self;
}

- (void)ml_handleLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state == UIGestureRecognizerStateBegan && self.onLongPress && self.sectionID.length) {
        self.onLongPress(self);
    }
}

- (void)configureWithEntry:(MLNotifGroupEntry *)entry icon:(UIImage *)icon selected:(BOOL)selected {
    self.sectionID = entry.sectionID;
    self.appName = entry.appName;
    self.badgeCount = entry.count;
    UIImage *useIcon = icon ?: MLNotifFallbackBellIcon();
    _iconView.image = useIcon;
    _iconView.frame = CGRectMake(MLS_NOTIF_ICON_X, MLS_NOTIF_ICON_Y, MLS_NOTIF_ICON_SIZE, MLS_NOTIF_ICON_SIZE);

    NSString *txt = MLNotifBadgeText(entry.count);
    _badgeLabel.hidden = (txt == nil);
    if (txt) {
        _badgeLabel.text = txt;
        BOOL darkText = NO;
        UIColor *bg = MLNotifBadgeColorForIcon(useIcon, entry.sectionID, &darkText);
        _badgeLabel.backgroundColor = bg;
        _badgeLabel.textColor = darkText ? [UIColor colorWithWhite:0.1 alpha:1.0] : [UIColor whiteColor];
        CGSize fit = [txt sizeWithAttributes:@{ NSFontAttributeName: _badgeLabel.font }];
        CGFloat pw = (CGFloat)MLNotifBadgePillWidth((double)fit.width);
        _badgeLabel.frame = CGRectMake(round((MLS_NOTIF_CELL_W - pw) * 0.5), MLS_NOTIF_BADGE_Y, pw, MLS_NOTIF_BADGE_H);
    }

    self.alpha = 1.0;
    [self setSelectedAppearance:selected animated:NO];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %lu notifications", entry.appName ?: @"App", (unsigned long)entry.count];
}

- (void)setSelectedAppearance:(BOOL)selected animated:(BOOL)animated {
    _isMarkedSelected = selected;
    UIColor *target = selected ? [UIColor colorWithWhite:1.0 alpha:0.5] : [UIColor clearColor];
    if (animated) {
        [UIView animateWithDuration:0.15 delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            self.backgroundColor = target;
        } completion:nil];
    } else {
        self.backgroundColor = target;
    }
}

- (void)prepareForReuse {
    [super prepareForReuse];
    self.sectionID = nil;
    self.appName = nil;
    self.badgeCount = 0;
    self.onLongPress = nil;
    self.backgroundColor = [UIColor clearColor];
    _isMarkedSelected = NO;
}
@end

// A pointer's secondary click on a group opens its options sheet, the one a held finger or click opens (1.8.9.5; the rules: MLNotifPressTakesSheet,
// MLNotifReleaseSelects). That click reaches SpringBoard as a DIRECT touch whose event has the secondary button, and UIKit offers that touch to one
// kind of recognizer only, a context menu interaction's own (as in statusbar/NativeWindow.h): a tap or a long press set to the secondary button
// never sees it. So the strip's collection view has a context menu interaction. UIKit asks it for a configuration as the button goes down; it
// answers nil (UIKit's own menu never opens, and a finger's or a click's hold keeps the cell's long press, as before) and the sheet opens from
// that ask, once UIKit is done with the press. UIKit asks at a finger's and a primary click's press too, so -[UIApplication sendEvent:]
// (MacLockScreen.x, MLGroupNotifs) notes each press that begins in the strip's window, with its event's buttons, before UIKit handles it, and
// forgets it once that press is over.
static __weak UITouch *gNotifPressTouch;
static long gNotifPressButtons;
static int gNotifPressTaken;
__attribute__((noinline)) static void MLNotifNotePress(UIEvent *e, UIWindow *stripWindow) {
    if (!stripWindow) return;
    for (UITouch *t in e.allTouches) {
        if (t.phase != UITouchPhaseBegan || t.window != stripWindow) continue;   // (not the system gestures' copy of it: another window)
        long b = 0;
        if (@available(iOS 13.4, *)) b = (long)e.buttonMask;
        gNotifPressTouch = t; gNotifPressButtons = b; gNotifPressTaken = 0;
        return;
    }
}
// After UIKit handled the event: the noted press, once over (or gone), is forgotten (its release has been handled).
__attribute__((noinline)) static void MLNotifNotePressOver(void) {
    UITouch *t = gNotifPressTouch;
    if (!t && !gNotifPressButtons) return;
    if (!t || t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) { gNotifPressTouch = nil; gNotifPressButtons = 0; gNotifPressTaken = 0; }
}
// YES, once, when the press now down began on that group with the secondary button: the sheet is the caller's to open. A finger (no button), a
// primary click, a press that is over, or one on another group: NO.
static BOOL MLNotifTakeSecondaryPress(UIView *group) {
    UITouch *t = gNotifPressTouch;
    if (!t || !group) return NO;
    int down = t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled;
    UIView *hit = t.view;   // (the view it came down on; a pointer's press can come with none: then by its place)
    int on = hit ? [hit isDescendantOfView:group] : (t.window && t.window == group.window && [group pointInside:[t locationInView:group] withEvent:nil]);
    return MLNotifPressTakesSheet(gNotifPressButtons, &gNotifPressTaken, down, on) != 0;
}

@interface MLNotifStripView : UIView <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UIContextMenuInteractionDelegate>
@property (nonatomic, copy) void (^onTapSection)(NSString *sectionID);
@property (nonatomic, copy) void (^onLongPressSection)(NSString *sectionID, NSString *appName, UIView *sourceView);
@property (nonatomic, copy) void (^onSecondaryClickSection)(NSString *sectionID, NSString *appName, UIView *sourceView);   // (the same sheet, MacLockScreen.x)
@property (nonatomic, readonly) NSUInteger displayedGroupCount;
@property (nonatomic, readonly) NSUInteger visibleCellCount;
// CSAdjunctItemView compatibility properties (iPadOS 15-18 _stackView iterates arrangedSubviews)
@property (nonatomic, weak) id contentHost;
@property (nonatomic) CGSize sizeToMimic;
@property (nonatomic, copy) NSString *materialGroupNameBase;
@property (nonatomic, strong) UIView *platterView;
- (void)reloadWithGroups:(NSArray<MLNotifGroupEntry *> *)groups selectedSection:(NSString *)selectedSec iconProvider:(UIImage *(^)(NSString *secID))iconProvider;
- (void)updateSelectedSection:(NSString *)selectedSec animated:(BOOL)animated;
@end

@implementation MLNotifStripView {
    UICollectionView *_collectionView;
    UICollectionViewFlowLayout *_flowLayout;
    NSArray<MLNotifGroupEntry *> *_groups;
    NSString *_selectedSection;
    UIImage *(^_iconProvider)(NSString *secID);
    CGFloat _lastLaidOutWidth;
}

static NSString *const kMLNotifCellReuseID = @"MLNotifAppCell";

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
        MLTagOurs(self.layer);

        _flowLayout = [UICollectionViewFlowLayout new];
        _flowLayout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
        _flowLayout.itemSize = CGSizeMake(MLS_NOTIF_CELL_W, MLS_NOTIF_CELL_H);
        _flowLayout.minimumInteritemSpacing = MLS_NOTIF_CELL_SPACING;
        _flowLayout.minimumLineSpacing = MLS_NOTIF_CELL_SPACING;

        _collectionView = [[UICollectionView alloc] initWithFrame:self.bounds collectionViewLayout:_flowLayout];
        _collectionView.backgroundColor = [UIColor clearColor];
        _collectionView.showsHorizontalScrollIndicator = NO;
        _collectionView.showsVerticalScrollIndicator = NO;
        _collectionView.alwaysBounceHorizontal = NO;
        _collectionView.scrollsToTop = NO;
        _collectionView.clipsToBounds = NO;
        _collectionView.allowsMultipleSelection = NO;
        _collectionView.dataSource = self;
        _collectionView.delegate = self;
        [_collectionView registerClass:[MLNotifAppCell class] forCellWithReuseIdentifier:kMLNotifCellReuseID];
        MLTagOurs(_collectionView.layer);
        [self addSubview:_collectionView];
        [_collectionView addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];   // (a secondary click's sheet: the ask below)

        _groups = @[];
    }
    return self;
}

- (NSUInteger)displayedGroupCount {
    return _groups.count;
}

- (NSUInteger)visibleCellCount {
    return _collectionView.visibleCells.count;
}

- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, MLS_NOTIF_STRIP_H);
}

- (CGSize)sizeThatFits:(CGSize)size {
    return CGSizeMake(size.width > 0.0 ? size.width : 320.0, MLS_NOTIF_STRIP_H);
}

// (CSAdjunctItemView's calls the adjunct stack makes on its arranged subviews: the 15-17 host's own category, macsettings/MacLockNotifHostStack.x)

- (void)layoutSubviews {
    [super layoutSubviews];
    _collectionView.frame = self.bounds;
    if (fabs(_lastLaidOutWidth - self.bounds.size.width) > 0.5) {
        _lastLaidOutWidth = self.bounds.size.width;
        [_flowLayout invalidateLayout];
    }
}

- (void)reloadWithGroups:(NSArray<MLNotifGroupEntry *> *)groups selectedSection:(NSString *)selectedSec iconProvider:(UIImage *(^)(NSString *secID))iconProvider {
    _groups = [groups copy] ?: @[];
    _selectedSection = [selectedSec copy];
    _iconProvider = [iconProvider copy];
    [_flowLayout invalidateLayout];
    [_collectionView reloadData];
    [self setNeedsLayout];
}

- (void)updateSelectedSection:(NSString *)selectedSec animated:(BOOL)animated {
    _selectedSection = [selectedSec copy];
    for (UICollectionViewCell *c in _collectionView.visibleCells) {
        if ([c isKindOfClass:[MLNotifAppCell class]]) {
            MLNotifAppCell *ac = (MLNotifAppCell *)c;
            BOOL sel = _selectedSection.length > 0 && [_selectedSection isEqualToString:ac.sectionID];
            [ac setSelectedAppearance:sel animated:animated];
        }
    }
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return (NSInteger)_groups.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    MLNotifAppCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:kMLNotifCellReuseID forIndexPath:indexPath];
    if ((NSUInteger)indexPath.item < _groups.count) {
        MLNotifGroupEntry *g = _groups[(NSUInteger)indexPath.item];
        UIImage *ico = _iconProvider ? _iconProvider(g.sectionID) : MLNotifResolveIcon(g.sectionID, nil);
        BOOL sel = _selectedSection.length > 0 && [_selectedSection isEqualToString:g.sectionID];
        [cell configureWithEntry:g icon:ico selected:sel];
        __weak MLNotifStripView *weakSelf = self;
        cell.onLongPress = ^(MLNotifAppCell *pressedCell) {
            MLNotifStripView *me = weakSelf;
            if (me && me.onLongPressSection && pressedCell.sectionID.length) {
                me.onLongPressSection(pressedCell.sectionID, pressedCell.appName ?: pressedCell.sectionID, pressedCell);
            }
        };
    }
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    return CGSizeMake(MLS_NOTIF_CELL_W, MLS_NOTIF_CELL_H);
}

- (UIEdgeInsets)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout insetForSectionAtIndex:(NSInteger)section {
    CGFloat inset = (CGFloat)MLNotifCenteredHorizontalInset((double)collectionView.bounds.size.width, _groups.count, MLS_NOTIF_CELL_W, MLS_NOTIF_CELL_SPACING);
    return UIEdgeInsetsMake(0.0, inset, 0.0, inset);
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [collectionView deselectItemAtIndexPath:indexPath animated:NO];
    if ((NSUInteger)indexPath.item >= _groups.count) return;
    if (!MLNotifReleaseSelects(gNotifPressButtons)) return;   // (a secondary click's release: its sheet's, never an open or a close)
    MLNotifGroupEntry *g = _groups[(NSUInteger)indexPath.item];
    if (self.onTapSection && g.sectionID.length) self.onTapSection(g.sectionID);
}

// UIKit's ask, as a press goes down on the strip: nil always (UIKit's own menu never opens). A pointer's secondary click on a group, once: its
// options sheet opens right after, when UIKit is done with the press, as the hold's does (onSecondaryClickSection).
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)cmi configurationForMenuAtLocation:(CGPoint)loc {
    NSIndexPath *ip = [_collectionView indexPathForItemAtPoint:loc];
    UICollectionViewCell *c = ip ? [_collectionView cellForItemAtIndexPath:ip] : nil;
    MLNotifAppCell *cell = [c isKindOfClass:[MLNotifAppCell class]] ? (MLNotifAppCell *)c : nil;
    if (!cell.sectionID.length || !MLNotifTakeSecondaryPress(cell)) return nil;   // (a finger's press, a primary click: their sheet comes from the hold)
    NSString *sec = [cell.sectionID copy], *name = [(cell.appName ?: cell.sectionID) copy];
    __weak MLNotifStripView *ws = self;
    __weak MLNotifAppCell *wc = cell;
    dispatch_async(dispatch_get_main_queue(), ^{
        MLNotifStripView *me = ws;
        MLNotifAppCell *pressed = wc;
        if (!me || !pressed || !me.window || me.hidden || ![pressed.sectionID isEqualToString:sec]) return;   // (gone, or the cell now shows another group)
        if (me.onSecondaryClickSection) me.onSecondaryClickSection(sec, name, pressed);
    });
    return nil;
}
@end
