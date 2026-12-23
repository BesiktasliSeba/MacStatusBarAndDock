// FinderIcon.m -- Finder in the Dock, like a Mac (2026-09-30). The first item of the Dock: Tweak.x reserves the slot in the Dock's layout numbers
// (before the apps) and calls DMFinderIconAttach with its rectangle; the icon magnifies with the others (DMFinderIcon).
// Finder itself lives in Mac Status Bar (statusbar/Finder.h, another library in SpringBoard): a tap is sent there as a Darwin notification
// (com.besiktasliseba.macstatusbar.finder.dock: open windows come forward, a minimized one comes back, none -> a new window), and Finder
// publishes how many windows it has open (the state of com.besiktasliseba.macstatusbar.finder.windows) for the dot under the icon.
#import <UIKit/UIKit.h>
#include "../common/DockSide.h"   // (Settings > Dock > Position)
#include "../common/DockWave.h"   // (1.8.9.7: MSBD_DOCKWAVE_SHIPPED)
#import <objc/runtime.h>
#include <notify.h>
// With the Mac pointer (Settings > Pointer > Pointer Style: Mac, the default) the Dock's icons don't lift under the pointer, as SpringBoard's own icons
// (StatusBar.x MacPointerIcons): iPadOS draws its pointer under a lifted icon, and the arrow went under it. iPadOS's pointer: the lift as before.
// (and while the Mac pointer stands down for another pointer tweak: then the pointer is iPadOS's -- common/MacPointerActive.h, logic test W5)
#import "../common/MacPointerActive.h"
#import "DMIconTheme.h"   // (1.7.5 item 7: the face as an app icon of its own, com.besiktasliseba.finder, that an icon theme can change)
#include "../common/StandardRenderer.h"
static BOOL DMDockIconLift(void) { return MSBDIPadPointerEffects(); }

#define kFinderDockTap   "com.besiktasliseba.macstatusbar.finder.dock"
#define kFinderDockNew   "com.besiktasliseba.macstatusbar.finder.new"
#define kFinderWindows   "com.besiktasliseba.macstatusbar.finder.windows"
#define kFinderDockRemove "com.besiktasliseba.macstatusbar.finder.remove"

// The Finder face, drawn (no picture file), in the current macOS style: a vivid blue left half and a pale grey-white right half, split by the
// nose line (down from the top, a notch for the nose, then on to the bottom), two thin dark eyes and one thin smile across both halves.
// K-4: the face fills the whole slot, as an app's picture fills its own (it used to be drawn 6% in from every side: 88% of the apps' size, measured
// 76 vs 85 px on the iPad 2 and 74 vs 82 px on the M1). Its corners are cut by the view's layer with SpringBoard's own app icon corner (below).
static UIImage *DMFinderFaceImage(CGSize size) {
    if (size.width < 4 || size.height < 4) return nil;
    UIGraphicsImageRenderer *r = MSBDStandardImageRenderer(size);
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGFloat w = size.width, h = size.height, s = MIN(w, h), ox = (w - s) / 2.0, oy = (h - s) / 2.0;
        CGRect tile = CGRectMake(ox, oy, s, s);
        CGFloat tx = CGRectGetMinX(tile), ty = CGRectGetMinY(tile), tw = tile.size.width, th = tile.size.height;
        CGPoint (^P)(CGFloat, CGFloat) = ^CGPoint(CGFloat x, CGFloat y) { return CGPointMake(tx + tw * x, ty + th * y); };   // (tile-relative 0..1)
        UIBezierPath *clip = [UIBezierPath bezierPathWithRect:tile];
        CGContextSaveGState(c);
        [clip addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat blue[] = { 0.33, 0.80, 0.99, 1,   0.05, 0.33, 0.86, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, blue, NULL, 2);
        CGContextDrawLinearGradient(c, g, CGPointMake(0, ty), CGPointMake(0, ty + th), 0);
        CGGradientRelease(g);
        // the right half, from the nose line on
        UIBezierPath *right = [UIBezierPath bezierPath];
        [right moveToPoint:P(0.53, 0.0)];
        [right addCurveToPoint:P(0.42, 0.56) controlPoint1:P(0.49, 0.18) controlPoint2:P(0.43, 0.38)];   // (down and in, to the tip of the nose)
        [right addLineToPoint:P(0.50, 0.575)];                                                              // (the notch under the nose)
        [right addCurveToPoint:P(0.585, 1.0) controlPoint1:P(0.50, 0.75) controlPoint2:P(0.54, 0.90)];     // (on down to the bottom edge)
        [right addLineToPoint:P(1.0, 1.0)];
        [right addLineToPoint:P(1.0, 0.0)];
        [right closePath];
        CGFloat pale[] = { 0.97, 0.97, 0.98, 1,   0.80, 0.82, 0.86, 1 };
        g = CGGradientCreateWithColorComponents(cs, pale, NULL, 2);
        CGContextSaveGState(c);
        [right addClip];
        CGContextDrawLinearGradient(c, g, CGPointMake(0, ty), CGPointMake(0, ty + th), 0);
        CGContextRestoreGState(c);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);
        // eyes and smile, thin and dark, the same on both halves
        UIColor *ink = [UIColor colorWithRed:0.09 green:0.10 blue:0.13 alpha:1];
        [ink setFill]; [ink setStroke];
        CGFloat ew = tw * 0.036, eh = th * 0.115;
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(P(0.29, 0).x - ew / 2.0, P(0, 0.235).y, ew, eh) cornerRadius:ew / 2.0] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(P(0.73, 0).x - ew / 2.0, P(0, 0.235).y, ew, eh) cornerRadius:ew / 2.0] fill];
        UIBezierPath *smile = [UIBezierPath bezierPath];
        smile.lineWidth = tw * 0.03; smile.lineCapStyle = kCGLineCapRound;
        [smile moveToPoint:P(0.19, 0.615)];
        [smile addQuadCurveToPoint:P(0.81, 0.615) controlPoint:P(0.50, 0.86)];
        [smile stroke];
        CGContextRestoreGState(c);
    }];
}

// SpringBoard's own app icon corner: its continuous corner radius as a share of the icon's width, from the Dock's icon image info (Dock.x sets it at
// every Dock layout; iPad 2 / M1: 17.12 / 76 = 0.225). The Finder picture's corners are cut with it, as continuous corners, like the apps' pictures.
CGFloat gDMIconCornerRatio = 0.2253;

// Finder as an app icon (1.7.5 item 7, DMIconTheme.h): the face is the icon's own picture -- masked with SpringBoard's corner, unmasked the whole
// square for a theme engine to shape like any app's (SnowBoard: its mask, corner radius, effects) --, and a theme's picture for
// com.besiktasliseba.finder (or com.apple.finder) replaces it, with everything the engine does to app icons.
static UIImage *DMFinderShaped(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) {
    UIImage *face = DMFinderFaceImage(size);
    if (!masked || !face || radius <= 0.0) return face;
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat(scale, NO);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:radius] addClip];
        [face drawInRect:CGRectMake(0, 0, size.width, size.height)];
    }];
}

// Where SpringBoard's icon chain is not as read (DMIconThemePicture nil: iPadOS 19+, or the probe failed) -- the way before 1.7.5: an icon theme's Finder picture,
// when an active SnowBoard theme has one: IconBundles/com.apple.finder-large.png (the macOS Finder's id, as icon
// themes name their pictures) or com.besiktasliseba.finder-large.png, checked in SnowBoard's own order (its active themes list), then SnowBoard's
// per-icon overrides for those ids. It is cut with the same corners as the apps' themed pictures. Looked up again only when SnowBoard's settings
// file changes (a theme switched on or off); nil = no theme has one: the drawn face.
static UIImage *DMFinderThemedImage(void) {
    static NSDate *seenDate = nil; static UIImage *cached = nil; static BOOL looked = NO;
    NSString *prefs = @"/var/jb/var/mobile/Library/Preferences/com.spark.snowboardprefs.plist";
    if (![[NSFileManager defaultManager] fileExistsAtPath:prefs]) prefs = @"/var/mobile/Library/Preferences/com.spark.snowboardprefs.plist";
    NSDate *date = [[[NSFileManager defaultManager] attributesOfItemAtPath:prefs error:nil] fileModificationDate];
    if (looked && ((!date && !seenDate) || [date isEqualToDate:seenDate])) return cached;
    looked = YES; seenDate = date; cached = nil;
    NSDictionary *d = date ? [NSDictionary dictionaryWithContentsOfFile:prefs] : nil;
    NSArray *ids = @[@"com.besiktasliseba.finder", @"com.apple.finder"];
    NSArray *themes = [d[@"ActiveMenuItems"] isKindOfClass:[NSArray class]] ? d[@"ActiveMenuItems"] : @[];
    for (NSString *theme in themes) {
        if (![theme isKindOfClass:[NSString class]]) continue;
        // (themes ship the plain name, or only scale variants: -large@2x.png, -large@3x.png)
        for (NSString *ident in ids) for (NSString *suffix in @[@"-large.png", @"-large@3x.png", @"-large@2x.png", @".png", @"@3x.png", @"@2x.png"]) {
            NSString *path = [[theme stringByAppendingPathComponent:@"IconBundles"] stringByAppendingPathComponent:[ident stringByAppendingString:suffix]];
            UIImage *img = [[NSFileManager defaultManager] fileExistsAtPath:path] ? [UIImage imageWithContentsOfFile:path] : nil;
            if (img.size.width >= 8.0) { cached = img; return cached; }
        }
    }
    NSDictionary *overrides = [d[@"IconOverrides"] isKindOfClass:[NSDictionary class]] ? d[@"IconOverrides"] : nil;
    for (NSString *ident in ids) {
        NSString *path = [overrides[ident] isKindOfClass:[NSString class]] ? overrides[ident] : nil;
        UIImage *img = path ? [UIImage imageWithContentsOfFile:path] : nil;
        if (img.size.width >= 8.0) { cached = img; return cached; }
    }
    return nil;
}

extern UITargetedPreview *MSBDDockSideIconPreview(UIView *icon, UIImage *picture, UIPreviewParameters *parameters);   // (dock/Dock.x, Settings > Dock > Position)
@interface DMFinderIconView : UIView <UIPointerInteractionDelegate, UIContextMenuInteractionDelegate>
@property (nonatomic, strong) UIImageView *image;
@property (nonatomic, strong) UIView *dot;
@property (nonatomic) CGSize drawnSize;          // (the size the drawn face was made for: an image's own size is rounded to whole pixels, 1.8.7.2)
@property (nonatomic) CGSize themeSize;          // (the size and theme-engine generation the shown app-icon picture was asked for)
@property (nonatomic) NSUInteger themeGeneration;
- (void)tapped;
- (void)updateDot;
@end
@implementation DMFinderIconView
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.image = [[UIImageView alloc] initWithFrame:self.bounds];
    self.image.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    self.image.contentMode = UIViewContentModeScaleAspectFit;
    self.image.userInteractionEnabled = NO;
    [self addSubview:self.image];
    self.dot = [UIView new];
    self.dot.backgroundColor = [UIColor labelColor];
    self.dot.userInteractionEnabled = NO;
    self.dot.hidden = YES;
    [self addSubview:self.dot];
    self.clipsToBounds = NO;   // (the dot hangs below the picture)
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)]];
    [self addInteraction:[[UIPointerInteraction alloc] initWithDelegate:self]];
    [self addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    // (assistive features, 1.3.7 audit M-3: "Finder, button", used as a tap is -- its menu through the context menu action, as for Apple's icons)
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"Finder";
    self.accessibilityTraits = UIAccessibilityTraitButton;
    DMIconThemeSetDrawer(MSBDIconFinder, ^UIImage *(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) { return DMFinderShaped(size, scale, radius, masked); });
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(dm_themeChanged) name:DMIconThemeChangedNotification object:nil];
    return self;
}
- (void)dm_themeChanged { [self setNeedsLayout]; }
- (BOOL)accessibilityActivate { [self tapped]; return YES; }
- (void)layoutSubviews {
    [super layoutSubviews];
    UIImage *was = self.image.image;
    [self dm_layoutPicture];
    if (self.image.image != was) DMDockItemPictureChanged(self);   // (its reflection and its Edit Home Screen stand-in follow: regression 1.8.4)
}
- (void)dm_layoutPicture {
    self.image.frame = self.bounds;
    // (1.7.5: the app icon's picture -- a theme's, or the face as SpringBoard / a theme engine shapes an app's own icon; its corners are its own)
    if (!CGSizeEqualToSize(self.themeSize, self.bounds.size) || self.themeGeneration != DMIconThemeGeneration() || !self.image.image) {
        UIImage *pic = DMIconThemePicture(MSBDIconFinder, self.bounds.size, NULL);
        self.themeSize = pic ? self.bounds.size : CGSizeZero; self.themeGeneration = DMIconThemeGeneration();
        if (pic) {
            self.image.layer.cornerRadius = 0; self.image.layer.masksToBounds = NO;
            self.image.contentMode = UIViewContentModeScaleAspectFit;
            self.image.image = pic;
            self.drawnSize = CGSizeZero;   // (a theme's picture shows: the face is drawn again when the theme gives none -- review of 1.8.7.2)
        }
    }
    if (!CGSizeEqualToSize(self.themeSize, CGSizeZero)) { [self updateDot]; return; }
    // (the corners: SpringBoard's own app icon corner for this size, continuous, cut by the layer -- the face fills the slot, K-4)
    CALayer *l = self.image.layer;
    l.cornerRadius = gDMIconCornerRatio * MIN(self.bounds.size.width, self.bounds.size.height);
    l.cornerCurve = kCACornerCurveContinuous;
    l.masksToBounds = YES;
    UIImage *themed = DMFinderThemedImage();
    if (themed) {
        if (self.image.image != themed) { self.image.contentMode = UIViewContentModeScaleAspectFill; self.image.image = themed; }
    } else if (!self.image.image || self.image.contentMode != UIViewContentModeScaleAspectFit || !CGSizeEqualToSize(self.drawnSize, self.bounds.size)) {
        // (1.8.7.2, KT 14 Nov, A12Z: moving a Dock icon froze SpringBoard until its watchdog. The face was drawn again whenever ITS size was not the
        //  view's -- but an image's size is whole pixels (47.6 pt draws a 48 pt image at 2x), so at a fractional Dock size every layout drew a new
        //  face and called it a new picture; in Edit Home Screen a new picture lays the Dock out again (DMDockItemPictureChanged), which laid this
        //  view out again: a layout loop on the main thread. The size the face was drawn for is kept and compared instead.)
        self.image.contentMode = UIViewContentModeScaleAspectFit;
        self.image.image = DMFinderFaceImage(self.bounds.size);
        self.drawnSize = self.bounds.size;
    }
    [self updateDot];
}
- (void)updateDot {   // (the running dot: Finder has a window open -- Finder publishes the count)
    static int token = 0;
    if (!token) notify_register_check(kFinderWindows, &token);
    uint64_t n = 0; if (token) notify_get_state(token, &n);
#if MSBD_DOCKWAVE_SHIPPED
    // (1.8.9.7: a shown dot keeps its place while the magnification's wave moves and scales this icon -- Glass Shelf's light reads the shelf's lip
    //  through the icon's transform; RunningIndicator.m the same)
    if (n != 0 && !self.dot.hidden && !CGRectIsEmpty(self.dot.frame) && !CGAffineTransformIsIdentity(self.transform)) return;
#endif
    CGFloat d = MAX(4.0, self.bounds.size.width * 0.045);
    extern CGFloat gDMDotGapBelowImage;   // (RunningIndicator.m: where the apps' dots sit below their pictures -- this view is only the picture)
    extern int MSBDDockSideIconTurnSide(UIView *icon);
    int dockSide = MSBDDockSideIconTurnSide(self);   // (Settings > Dock > Position: at the screen's edge side where the content is turned upright, as the apps' dots)
    self.dot.frame = dockSide ? MSBDDockSideDotFrame(dockSide, self.bounds.size.width, self.bounds.size.height, self.bounds.size.height + gDMDotGapBelowImage, d)
                              : CGRectMake((self.bounds.size.width - d) / 2.0, self.bounds.size.height + gDMDotGapBelowImage, d, d);
    self.dot.layer.cornerRadius = d / 2.0;
    extern void DMDockStyleDot(UIView *dot, UIView *iconView, CGFloat d);
    DMDockStyleDot(self.dot, self, d);   // (Dock Style, 1.8.4: Glass Shelf's lights; Default and Frosted keep this dot)
    self.dot.hidden = n == 0;
    [self bringSubviewToFront:self.dot];
}
- (void)tapped { notify_post(kFinderDockTap); }
- (UIPointerStyle *)pointerInteraction:(UIPointerInteraction *)interaction styleForRegion:(UIPointerRegion *)region {
    if (!DMDockIconLift()) return nil;
    return [UIPointerStyle styleWithEffect:[UIPointerLiftEffect effectWithPreview:MSBDDockSideIconPreview(self, self.image.image, nil) ?: [[UITargetedPreview alloc] initWithView:self]] shape:nil];
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)p {
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *s) {
        return [UIMenu menuWithTitle:@"" children:@[
            [UIAction actionWithTitle:@"New Finder Window" image:[UIImage systemImageNamed:@"macwindow.badge.plus"] identifier:nil handler:^(UIAction *a) { notify_post(kFinderDockNew); }],
            [UIAction actionWithTitle:@"Show Finder" image:[UIImage systemImageNamed:@"folder"] identifier:nil handler:^(UIAction *a) { notify_post(kFinderDockTap); }],
            // (never removes it: Finder always stays in the Dock, as on a Mac -- Mac Status Bar asks, and offers the Settings switch that hides it)
            [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[
                [UIAction actionWithTitle:@"Remove from Dock" image:[UIImage systemImageNamed:@"minus.circle"] identifier:nil handler:^(UIAction *a) { notify_post(kFinderDockRemove); }]]],
        ]];
    }];
}
// (with the Dock at a side: a copy of the picture, MSBDDockSideIconPreview; on the bottom UIKit's own, as ever)
- (UITargetedPreview *)dm_sidePreview {
    UIPreviewParameters *pp = [UIPreviewParameters new];
    pp.backgroundColor = [UIColor clearColor];
    return MSBDDockSideIconPreview(self, self.image.image, pp);
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_sidePreview]; }
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_sidePreview]; }
@end

#if MSBD_EXT15   // (for the iPadOS 15 desktop on an external display, statusbar/Ext15Desktop.m)
// One Finder picture for both Docks (58k; KT's look, 3 Dec: "the Finder icon is very square on the TV"). ROOT CAUSE: the TV's Dock took the
// bare face (the whole square, made to be shaped by whoever shows it) and showed it unshaped, where the iPad's Dock shows what
// -dm_layoutPicture picks: the app icon's picture from the icon chain (a theme's picture, or the face shaped the way SpringBoard or a theme
// engine shapes an app's own icon: its corners are its own), and where that chain gives none, a theme's Finder picture or the face, cut
// with SpringBoard's own icon corner. This is that pick for a Dock that is not this view (statusbar/Ext15Desktop.m, via dlsym): the
// picture, and what the one showing it still has to do -- cornerRatio: cut it with that share of its side, continuous corners (0: nothing,
// the picture is shaped); fill: shown aspect-fill, as a theme's own picture is.
UIImage *MSBDFinderDockPicture(CGFloat side, CGFloat *cornerRatio, BOOL *fill);
UIImage *MSBDFinderDockPicture(CGFloat side, CGFloat *cornerRatio, BOOL *fill) {
    CGSize size = CGSizeMake(side, side);
    if (cornerRatio) *cornerRatio = 0;
    if (fill) *fill = NO;
    UIImage *pic = DMIconThemePicture(MSBDIconFinder, size, NULL);
    if (pic) return pic;
    if (cornerRatio) *cornerRatio = gDMIconCornerRatio;
    UIImage *themed = DMFinderThemedImage();
    if (themed) {
        if (fill) *fill = YES;
        return themed;
    }
    return DMFinderFaceImage(size);
}
#endif

// ---- called from Tweak.x ----
static const void *kFinderIconKey = &kFinderIconKey;
void DMFinderIconAttach(UIView *platter, CGRect slot, BOOL show) {
    DMFinderIconView *icon = objc_getAssociatedObject(platter, kFinderIconKey);
    if (!show || slot.size.width < 8.0) { icon.hidden = YES; return; }
    if (!icon) {
        icon = [[DMFinderIconView alloc] initWithFrame:CGRectMake(0, 0, slot.size.width, slot.size.height)];
        objc_setAssociatedObject(platter, kFinderIconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [platter addSubview:icon];
        static int token = 0;   // (the dot follows Finder's window count as it changes)
        __weak DMFinderIconView *wi = icon;
        if (!token) notify_register_dispatch(kFinderWindows, &token, dispatch_get_main_queue(), ^(int t) { [wi updateDot]; });
    }
    icon.hidden = NO;
    icon.transform = CGAffineTransformIdentity;   // (hover magnification re-applies its own)
    icon.bounds = CGRectMake(0, 0, slot.size.width, slot.size.height);
    icon.center = CGPointMake(CGRectGetMidX(slot), CGRectGetMidY(slot));
    [icon setNeedsLayout];
    [platter bringSubviewToFront:icon];
}
UIView *DMFinderIcon(UIView *platter) {
    DMFinderIconView *icon = objc_getAssociatedObject(platter, kFinderIconKey);
    return (icon && !icon.hidden) ? icon : nil;
}
