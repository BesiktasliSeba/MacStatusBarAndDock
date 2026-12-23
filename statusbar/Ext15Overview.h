// Ext15Overview.h -- the desktops and all windows of the iPadOS 15 desktop on an external display, the Mac Switcher there (part of
// statusbar/Ext15Desktop.m: included by that file only, after everything it uses).
// It opens where the iPad's Mac Switcher would (MSBDMacSwitcher.m DMMSWOpenOn: Control-Up, Globe-Up, the trackpad's swipe up, a double press of the Home
// button, the Apple menu) while the pointer is on the display. At the top is the iPad's strip (MSBExt15DeskStrip) with the display's own desktops
// (Ext15Desks.h) and "+"; under it the windows of the one that is shown. These move themselves, live, to the places the iPad's Mac Switcher gives its own
// (DMMSWArrange): each window's box is made smaller with a transform and goes back when the view closes; nothing is copied and no app is told anything.
// A click on a window brings it to the front, a click beside them, Esc or the same gesture again goes back as it was. A click on a desktop goes there;
// "+" makes one more and goes there; a window dragged onto a desktop or onto "+" moves to it; the x on a desktop removes it, its windows go to the
// one on its left. All as on the iPad. Our own windows (Finder, TextEdit, Activity Monitor) are tiles like the apps'; the desktop's icons and notes
// go under the view's wallpaper, and each desktop in the strip shows them.
#include "MSWFlick.h"   // (which desktop a window is let go on: the iPad's own rule)
@interface MSBExt15Tile : NSObject
@property (nonatomic, copy) NSString *bundle, *name;   // (what it is called here: an app's bundle id, a window of ours by its holder; the title under it)
@property (nonatomic, strong) UIView *box;
@property (nonatomic, strong) UILabel *title;
@property (nonatomic) CGRect to;   // (its place in the view, in the root's pixels)
@end
@implementation MSBExt15Tile
@end
static NSArray<MSBExt15Tile *> *gOvTiles;                 // left to right, top to bottom
static UIView *gOvBack, *gOvTop, *gOvFrame;               // the wallpaper and its shade under the windows; the strip, the titles and the frame over them
static MSBExt15Tile *gOvOver, *gOvPressed;                // the window under the pointer (or chosen with the arrow keys); the one the button went down on
static id gOvFocusLock;                                   // SpringBoard has the hardware keys meanwhile (Esc)
static long gOvKey = -1;                                  // the last key taken here: its release is taken too
static UIView *gOvStrip; static NSArray<NSValue *> *gOvDesks; static CGRect gOvPlus;   // the strip; its desktops' places and that of "+", in its own points
static NSMutableArray<UIView *> *gOvPortals;              // the live copies in it
enum { kOvNone = -1, kOvNew = 100, kOvRemove = 200 };     // what is in the strip under the pointer: a desktop, "+", the x of a desktop (kOvRemove + its place)
static int gOvSpot = kOvNone, gOvSpotPressed = kOvNone, gOvGoTo = -1;   // (gOvGoTo: the desktop it closes to)

static NSString *XOvKey(UIView *box) {   // (nil: no window of the display)
    if (XOwnOf(box)) return XOwnKey(box);
    for (NSString *b in gTVApps) if (gTVApps[b].box == box) return b;
    return nil;
}
static CGRect XOvInner(UIView *box) {   // the window in its box's own points: all of an app's box, a part of the holder of one of ours
    CGRect f = box.bounds; if (XOwnOf(box)) MSBDDisplayWinIn(box, &f, NULL);
    return f;
}
// Where it stands on its desktop, in the root's pixels: at rest, also while it is moved or still on its way in.
static CGRect XOvHome(UIView *box) { return MSBDTVBoxHome(XOvInner(box), box.bounds.size, box.center, XOwnOf(box) ? XTVScale() : 1); }
static MSBExt15Tile *XOvTileAt(CGPoint p) { for (MSBExt15Tile *t in gOvTiles) if (CGRectContainsPoint(t.to, p)) return t; return nil; }
static void XOvFrame(CGRect r, CGFloat corner) {   // the blue frame goes round this (null: nothing)
    BOOL on = !CGRectIsNull(r);
    if (on) { gOvFrame.frame = r; gOvFrame.layer.cornerRadius = corner; }
    gOvFrame.hidden = !on;
}
static void XOvPoint(MSBExt15Tile *t) {
    if (t == gOvOver) return;
    gOvOver = t;
    CGFloat k = XTVScale();
    XOvFrame(t ? CGRectInset(t.to, -5 * k, -5 * k) : CGRectNull, 12 * k);
    for (MSBExt15Tile *o in gOvTiles) o.title.alpha = o == t ? 1 : 0.85;
}
// ---- the strip ----
static CGRect XOvFromStrip(CGRect r) { CGFloat k = XTVScale(); return CGRectMake(r.origin.x * k, (r.origin.y + XTVBarHeight()) * k, r.size.width * k, r.size.height * k); }
static int XOvSpotAt(CGPoint p, BOOL drop) {   // (drop: a window is held there; the strip's empty end is then "+" too, and the x is none)
    CGFloat k = XTVScale(), x = p.x / k, y = p.y / k - XTVBarHeight();
    if (!gOvStrip || y > gOvStrip.bounds.size.height + 4) return kOvNone;
    int i = 0;
    for (NSValue *v in gOvDesks) {
        CGRect r = v.CGRectValue; UIView *rm = [gOvStrip viewWithTag:kMSBDStripRemove + i];
        if (!drop && rm && !rm.hidden && CGRectContainsPoint(CGRectInset(rm.frame, -4, -4), CGPointMake(x, y))) return kOvRemove + i;
        if (MSBDMSWDropOnDesk(x, y, CGRectGetMinX(r), CGRectGetMinY(r), CGRectGetMaxX(r), CGRectGetMaxY(r))) return i;
        i++;
    }
    if (CGRectIsNull(gOvPlus)) return kOvNone;
    return drop ? (x > CGRectGetMaxX(gOvDesks.lastObject.CGRectValue) + 6 ? kOvNew : kOvNone) : CGRectContainsPoint(CGRectInset(gOvPlus, -6, -6), CGPointMake(x, y)) ? kOvNew : kOvNone;
}
static void XOvSpot(int spot, BOOL drop) {   // the frame goes round it, the desktop under the pointer shows its x; with a window held over it, it is lit
    if (spot == gOvSpot && !drop) return;
    CGFloat k = XTVScale(); gOvSpot = spot;
    int desk = spot >= kOvRemove ? spot - kOvRemove : spot == kOvNew ? -1 : spot;
    for (int i = 1; i < gTVDesks.count; i++) [gOvStrip viewWithTag:kMSBDStripRemove + i].hidden = drop || i != desk;
    [gOvStrip viewWithTag:kMSBDStripPlus].backgroundColor = [UIColor colorWithWhite:1 alpha:drop && spot == kOvNew ? 0.32 : 0.14];
    gOvFrame.backgroundColor = drop && spot != kOvNone ? [UIColor colorWithRed:0.25 green:0.55 blue:1.0 alpha:0.18] : nil;
    CGRect r = spot == kOvNew ? gOvPlus : desk >= 0 && desk < (int)gOvDesks.count ? gOvDesks[desk].CGRectValue : CGRectNull;
    if (CGRectIsNull(r) && gOvOver) return;
    XOvFrame(CGRectIsNull(r) ? r : XOvFromStrip(CGRectInset(r, -5, -5)), 9 * k);
}
static UIView *XOvCard(MSBExt15TVApp *a, NSString *bundle) {   // a window of a desktop that is not shown: as it was left, or its app's icon
    UIView *c = [[UIView alloc] initWithFrame:a.box.bounds], *pic = a.picture ? XPictureOf(a.picture) : nil;
    c.backgroundColor = a.box.backgroundColor; c.layer.cornerRadius = a.box.layer.cornerRadius; c.clipsToBounds = YES;
    if (pic) { [c addSubview:pic]; return c; }
    CGFloat side = MIN(c.bounds.size.width, c.bounds.size.height) * 0.45;
    UIImageView *i = [[UIImageView alloc] initWithImage:XDockPicture(bundle, 96, 1)];
    i.bounds = CGRectMake(0, 0, side, side); i.center = CGPointMake(CGRectGetMidX(c.bounds), CGRectGetMidY(c.bounds)); [c addSubview:i];
    return c;
}
static UIView *XOvOwnCard(MSBExt15OwnHolder *h) {   // (one of ours of such a desktop: as it was left, else a plain window where it stands)
    UIView *pic = h.picture ? XPictureOf(h.picture) : nil; if (pic) return pic;
    UIView *c = [[UIView alloc] initWithFrame:h.bounds], *w = [[UIView alloc] initWithFrame:XOvInner(h)];
    w.backgroundColor = UIColor.secondarySystemBackgroundColor; w.layer.cornerRadius = 10; [c addSubview:w];
    return c;
}
static void XOvFill(int desk, UIView *into) {   // what a desktop's tile shows: its wallpaper, the icons and notes, and its windows, the shown one's live
    UIView *px = [[UIView alloc] initWithFrame:gTVRoot.bounds], *icons = XIconsCopy(); CGFloat k = XTVScale();
    UIImageView *wall = XWallCopy(); wall.layer.minificationFilter = kCAFilterTrilinear; [px addSubview:wall];
    if (icons) { [gOvPortals addObject:icons]; [px addSubview:icons]; }
    for (UIView *box in gTVRoot.subviews) {   // (back to front, the apps' and ours)
        NSString *b = XOvKey(box); if (!b) continue;
        MSBExt15OwnHolder *own = XOwnOf(box); MSBExt15TVApp *a = own ? nil : gTVApps[b];
        if (own ? own.desk != desk || !MSBDDisplayWinIn(own, NULL, NULL) : a.desk != desk || a.minimized || a.leaving) continue;
        UIView *v = desk == gTVDesks.now && !box.hidden ? MSBExt15Portal(box) : nil;
        if (v) { [gOvPortals addObject:v]; v.bounds = box.bounds; } else v = own ? XOvOwnCard(own) : XOvCard(a, b);
        if (own) v.transform = XOwnRest();
        v.center = box.center; [px addSubview:v];
    }
    px.transform = CGAffineTransformMakeScale(1 / k, 1 / k); px.center = CGPointMake(CGRectGetMidX(into.bounds), CGRectGetMidY(into.bounds));
    [into addSubview:px];
}
// The strip as the desktops are now. was: where a desktop stood in the strip before, -1 a new one (nil: nothing moves).
static void XOvStrip(int (^was)(int desk)) {
    CGFloat k = XTVScale(); CGRect b = CGRectMake(0, 0, gTVRoot.bounds.size.width / k, gTVRoot.bounds.size.height / k), plus = CGRectNull, plusWas = gOvPlus;
    NSMutableArray<NSValue *> *rects = [NSMutableArray array]; NSArray<NSValue *> *before = gOvDesks; UIView *old = gOvStrip; NSArray<UIView *> *gone = gOvPortals;
    gOvPortals = [NSMutableArray array];
    UIView *strip = MSBExt15DeskStrip(b, (NSUInteger)gTVDesks.count, (NSUInteger)gTVDesks.now, ^(NSUInteger i, UIView *desk) { XOvFill((int)i, desk); }, rects, &plus);
    strip.transform = CGAffineTransformMakeScale(k, k); strip.center = CGPointMake(gTVRoot.bounds.size.width / 2, (XTVBarHeight() + strip.bounds.size.height / 2) * k);
    MSBExt15Sharpen(strip);
    NSMutableArray<UIView *> *todo = [strip.subviews mutableCopy];   // (its texts are kept as pictures: at the display's scale)
    while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if (v.layer.shouldRasterize) v.layer.rasterizationScale = k; if (v.tag < kMSBDStripTile || v.tag >= kMSBDStripName) [todo addObjectsFromArray:v.subviews]; }
    [gOvTop insertSubview:strip atIndex:0]; [old removeFromSuperview]; for (UIView *p in gone) MSBExt15PortalLetGo(p);
    gOvStrip = strip; gOvDesks = rects; gOvPlus = plus; gOvSpot = kOvNone;
    if (!was || !before.count || MSBReduceMotion()) return;
    NSMutableArray<UIView *> *moved = [NSMutableArray array], *fresh = [NSMutableArray array];
    void (^from)(UIView *, CGRect, CGRect) = ^(UIView *v, CGRect f, CGRect t) {
        if (!v || CGRectIsNull(f) || CGRectIsNull(t)) return;
        v.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(CGRectGetMidX(f) - CGRectGetMidX(t), CGRectGetMidY(f) - CGRectGetMidY(t)), f.size.width / t.size.width, f.size.height / t.size.height);
        [moved addObject:v];
    };
    [UIView performWithoutAnimation:^{
        for (int i = 0; i < gTVDesks.count; i++) {
            UIView *tile = [strip viewWithTag:kMSBDStripTile + i], *name = [strip viewWithTag:kMSBDStripName + i]; int o = was(i);
            if (o >= 0 && o < (int)before.count) { from(tile, before[o].CGRectValue, rects[i].CGRectValue); name.transform = CGAffineTransformMakeTranslation(tile.transform.tx, 0); [moved addObject:name]; }
            else { tile.transform = CGAffineTransformMakeScale(0.6, 0.6); tile.alpha = name.alpha = 0; [fresh addObject:tile]; [fresh addObject:name]; }
        }
        from([strip viewWithTag:kMSBDStripPlus], plusWas, plus);
    }];
    MSBAnimateSpring(kMSBDSpringPlace, 0, kXTurns, ^{ for (UIView *v in moved) v.transform = CGAffineTransformIdentity; }, nil);
    if (!fresh.count) return;
    MSBAnimate(kMSBDFadeTime, 0, 0, kXMoves, ^{ for (UIView *v in fresh) v.alpha = 1; }, nil);
    MSBAnimateSpring(kMSBDSpringArrive, 0, kXMoves, ^{ for (UIView *v in fresh) v.transform = CGAffineTransformIdentity; }, nil);
}
// ---- the windows ----
static CGAffineTransform XOvOnto(UIView *box, CGRect r) {
    MSBDTVOnto o = MSBDTVBoxOnto(XOvInner(box), box.bounds.size, box.center, r);
    return CGAffineTransformConcat(CGAffineTransformMakeScale(o.s, o.s), CGAffineTransformMakeTranslation(o.tx, o.ty));
}
static void XOvGather(void) { for (MSBExt15Tile *t in gOvTiles) { t.box.alpha = 1; t.box.transform = XOvOnto(t.box, t.to); } }
static void XOvPlaces(void) {   // the windows of the shown desktop, and where each goes
    for (MSBExt15Tile *t in gOvTiles) [t.title removeFromSuperview];
    NSMutableArray<MSBExt15Tile *> *tiles = [NSMutableArray array];
    for (UIView *box in gTVRoot.subviews) {   // (back to front)
        NSString *b = XOvKey(box), *title = nil; if (!b || box.hidden) continue;
        MSBExt15OwnHolder *own = XOwnOf(box); MSBExt15TVApp *a = own ? nil : gTVApps[b];
        if (own ? own.desk != gTVDesks.now || !MSBDDisplayWinIn(own, NULL, &title) : a.leaving || a.minimized || a.desk != gTVDesks.now) continue;
        CGRect home = XOvHome(box);
        if (home.size.width < 20 || home.size.height < 20) continue;
        MSBExt15Tile *t = [MSBExt15Tile new]; t.bundle = b; t.name = own ? title : XAppName(b); t.box = box;
        [tiles addObject:t];
    }
    gOvTiles = tiles; gOvOver = gOvPressed = nil; XOvFrame(CGRectNull, 0);
    NSUInteger n = tiles.count;
    if (!n) return;
    CGFloat k = XTVScale(), titleH = 30;
    CGSize sz = gTVRoot.bounds.size;
    CGFloat top = XTVBarHeight() + gOvStrip.bounds.size.height + 24, bottom = (gTVDock && gTVDock.alpha > 0.5 ? CGRectGetMinY(gTVDock.frame) / k : sz.height / k - 24) - 20;
    CGRect area = CGRectMake(48, top, sz.width / k - 96, MAX(100, bottom - top));
    CGRect *from = calloc(n, sizeof(CGRect)), *to = calloc(n, sizeof(CGRect));
    if (!from || !to) { free(from); free(to); gOvTiles = nil; return; }
    for (NSUInteger i = 0; i < n; i++) from[i] = XRectTimes(XOvHome(tiles[i].box), 1 / k);   // (in the desktop's points, at rest: a window still on its way in counts where it is going)
    MSBExt15Arrange(from, to, n, area, titleH);
    for (NSUInteger i = 0; i < n; i++) {
        MSBExt15Tile *t = tiles[i];
        t.to = CGRectMake(to[i].origin.x * k, to[i].origin.y * k, to[i].size.width * k, to[i].size.height * k);
        UILabel *l = [UILabel new];
        l.text = t.name; l.font = [UIFont systemFontOfSize:13 * k weight:UIFontWeightSemibold]; l.textColor = UIColor.whiteColor;
        l.textAlignment = NSTextAlignmentCenter; l.lineBreakMode = NSLineBreakByTruncatingTail;
        l.shadowColor = [UIColor colorWithWhite:0 alpha:0.6]; l.shadowOffset = CGSizeMake(0, k);
        CGFloat w = MIN(MAX(t.to.size.width, 120 * k), ceil([l sizeThatFits:CGSizeMake(CGFLOAT_MAX, titleH * k)].width) + 8 * k);
        l.frame = CGRectMake(round(CGRectGetMidX(t.to) - w / 2), round(CGRectGetMaxY(t.to) + 7 * k), w, round(18 * k));
        t.title = l; [gOvTop addSubview:l];
    }
    free(from); free(to);
    gOvTiles = [tiles sortedArrayUsingComparator:^NSComparisonResult(MSBExt15Tile *a, MSBExt15Tile *b) {
        if (CGRectGetMaxY(a.to) <= CGRectGetMinY(b.to)) return NSOrderedAscending;
        if (CGRectGetMaxY(b.to) <= CGRectGetMinY(a.to)) return NSOrderedDescending;
        return a.to.origin.x < b.to.origin.x ? NSOrderedAscending : a.to.origin.x > b.to.origin.x ? NSOrderedDescending : NSOrderedSame;
    }];
}
static void XOvAgain(NSSet<NSString *> *fresh) {   // the windows take their places anew; fresh: the ones that were not here
    XOvPlaces();
    NSMutableArray<UIView *> *come = [NSMutableArray array];
    [UIView performWithoutAnimation:^{ for (MSBExt15Tile *t in gOvTiles) { t.title.alpha = 0; if ([fresh containsObject:t.bundle]) { t.box.transform = XOvOnto(t.box, t.to); t.box.alpha = 0; [come addObject:t.box]; } } }];
    MSBAnimate(kMSBDFadeTime, 0, 0, kXMoves, ^{ for (MSBExt15Tile *t in gOvTiles) t.title.alpha = 0.85; for (UIView *v in come) v.alpha = 1; }, nil);
    MSBAnimateSpring(kMSBDSpringPlace, 0, kXTurns, ^{ XOvGather(); }, nil);
}
static void XOvActive(void) {   // (the active window went to another desktop: the one in front here is it now; the keyboard goes to it when the view closes)
    MSBExt15TVApp *a = gTVActiveBundle ? gTVApps[gTVActiveBundle] : nil;
    UIView *ours = MSBDDisplayWinActiveHolder(), *own = XOwnFront();
    if ((a && a.desk == gTVDesks.now && !a.box.hidden) || XOwnHere(ours)) return;
    if (ours) MSBDDisplayWinStepBack(@"it went to another desktop");
    gTVActiveBundle = nil;
    MSBExt15TVApp *next = XFrontTVApp(); NSArray<UIView *> *all = gTVRoot.subviews;
    if (own && (!next || [all indexOfObjectIdenticalTo:own] > [all indexOfObjectIdenticalTo:next.box])) { MSBDDisplayWinActivate(own); next = nil; }   // (one of ours has the keys at once: SpringBoard has them for the view already)
    for (NSString *b in gTVApps) if (next && gTVApps[b] == next) gTVActiveBundle = b;
    XRelayoutTVBar();
}
// ---- a window held by the pointer ----
static MSBExt15Tile *gOvDrag; static UIView *gOvShadow; static CGPoint gOvPressAt, gOvGrab; static CGFloat gOvSize; static CFTimeInterval gOvDragAt; static MSBDHand gOvHand; static int gOvDragRun; static NSUInteger gOvLayer;   // (gOvLayer: its place among the views there)
static void XOvDragTo(CGPoint p) {   // it stays under the pointer where it was taken; near the strip it is as small as a desktop there (as the iPad's DMMSWDragFrame)
    CGFloat k = XTVScale(); CGRect home = gOvDrag.to; double now = CACurrentMediaTime(), dt = MIN(0.05, MAX(0, now - gOvDragAt)); gOvDragAt = now;
    CGFloat reach = (XTVBarHeight() + gOvStrip.bounds.size.height + 94) * k, top = (XTVBarHeight() + gOvStrip.bounds.size.height * 0.5) * k;
    CGFloat small = MIN(1.04, gOvDesks.firstObject.CGRectValue.size.width * k * 0.62 / MAX(1, home.size.width)), near = MAX(0, MIN(1, (reach - p.y) / MAX(1, reach - top)));
    near = near * near * (3 - 2 * near);
    CGFloat want = 1.04 + (small - 1.04) * near; int run = ++gOvDragRun;
    gOvSize += (want - gOvSize) * (1 - exp(-dt / 0.05));
    if (fabs(want - gOvSize) > 0.005)   // (the pointer stands still: it goes on to that size, else it would hide the desktop it is held over)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC / 60)), dispatch_get_main_queue(), ^{ if (gOvDrag && run == gOvDragRun) XOvDragTo(p); });
    CGSize s = CGSizeMake(home.size.width * gOvSize, home.size.height * gOvSize);
    CGRect r = CGRectMake(p.x - gOvGrab.x * s.width, p.y - gOvGrab.y * s.height, s.width, s.height);
    MSBDHandAt(&gOvHand, now, p.x, p.y);
    [UIView performWithoutAnimation:^{
        gOvDrag.box.transform = XOvOnto(gOvDrag.box, r); gOvShadow.frame = r;
        gOvShadow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:gOvShadow.bounds cornerRadius:MIN(10 * k, s.width * 0.03)].CGPath;
    }];
    int spot = XOvSpotAt(p, YES); if (spot == gTVDesks.now) spot = kOvNone;
    if (spot != gOvSpot) XOvSpot(spot, YES);
}
static void XOvDragStart(MSBExt15Tile *t, CGPoint p) {
    CGFloat k = XTVScale(); CGRect home = t.to;
    XOvPoint(nil); gOvDrag = t; gOvSize = 1; gOvHand.n = 0; gOvDragAt = CACurrentMediaTime(); gOvSpot = kOvNone;
    gOvGrab = CGPointMake(MAX(0, MIN(1, (gOvPressAt.x - home.origin.x) / MAX(1, home.size.width))), MAX(0, MIN(1, (gOvPressAt.y - home.origin.y) / MAX(1, home.size.height))));
    gOvLayer = [gTVRoot.subviews indexOfObjectIdenticalTo:t.box];
    [t.box.layer removeAllAnimations]; XBoxToFront(t.box);   // (over the strip)
    gOvShadow = [[UIView alloc] initWithFrame:home]; gOvShadow.userInteractionEnabled = NO;
    gOvShadow.layer.shadowColor = UIColor.blackColor.CGColor; gOvShadow.layer.shadowOffset = CGSizeMake(0, 10 * k); gOvShadow.layer.shadowRadius = 18 * k; gOvShadow.layer.shadowOpacity = 0.45;
    [gTVRoot insertSubview:gOvShadow belowSubview:t.box];
    MSBAnimate(kMSBDFadeTime, 0, 0, kXTurns, ^{ t.title.alpha = 0; }, nil);
    XOvDragTo(p);
}
static void XOvLayerBack(UIView *box) { if (gOvLayer < gTVRoot.subviews.count && box.superview == gTVRoot) [gTVRoot insertSubview:box atIndex:(NSInteger)gOvLayer]; }   // (not dropped anywhere: the windows lie over each other as before)
static void XOvDragOff(void) { UIView *s = gOvShadow; gOvShadow = nil; gOvDrag = nil; MSBAnimate(kMSBDFadeTime, 0, 0, kXTurns, ^{ s.alpha = 0; }, ^(BOOL f) { [s removeFromSuperview]; }); }
static void XOvDrop(CGPoint p, BOOL cancelled) {
    MSBExt15Tile *t = gOvDrag; MSBExt15TVApp *a = gTVApps[t.bundle]; MSBExt15OwnHolder *own = XOwnOf(t.box); int spot = cancelled ? kOvNone : XOvSpotAt(p, YES);
    double vx = 0, vy = 0; MSBDHandSpeed(&gOvHand, CACurrentMediaTime(), &vx, &vy);
    CGRect held = gOvShadow.frame;   // (where it is in the hand)
    XOvDragOff(); XOvSpot(kOvNone, YES); gOvFrame.backgroundColor = nil;
    int desk = spot == kOvNew ? XDeskAdd() : spot;
    CGRect to = t.to; BOOL goes = (a || own) && desk >= 0 && desk != gTVDesks.now;
    if (goes) {
        if (own) own.desk = desk; else a.desk = desk;
        XOvActive();
        if (spot == kOvNew) XOvStrip(^int(int i) { return i == desk ? -1 : i; });
        CGRect r = XOvFromStrip(gOvDesks[desk].CGRectValue), z = XRectTimes(XOvHome(t.box), r.size.width / gTVRoot.bounds.size.width);
        to = CGRectOffset(z, r.origin.x, r.origin.y);   // (its place on that desktop)
        XL(@"[ext15] overview: %@ goes to desktop %d", t.bundle, desk + 1);
    } else { XOvLayerBack(t.box); t.title.alpha = 0.85; }
    CGPoint now = CGPointMake(CGRectGetMidX(held), CGRectGetMidY(held));
    double v = MSBDSpringVelocityAlong(vx, vy, CGRectGetMidX(to) - now.x, CGRectGetMidY(to) - now.y);
    MSBAnimateSpring(kMSBDSpringLetGo, v, kXTurns, ^{ t.box.transform = XOvOnto(t.box, to); }, ^(BOOL f) {
        if (!goes || t.box.hidden || t.box.superview != gTVRoot || (own ? own.desk : a.desk) == gTVDesks.now || (a && gTVApps[t.bundle] != a)) return;
        if (own) XOwnAway(own); else XDeskAway(a, t.bundle);
        if (gOverviewUp) XOvStrip(nil);   // (its picture is on that desktop's tile now)
    });
    if (goes) XOvAgain(nil);
}
static void XOvRemove(int desk) {
    if (!MSBDTVDeskCanGo(gTVDesks, desk)) return;
    NSMutableSet<NSString *> *fresh = [NSMutableSet set]; for (UIView *v in gTVRoot.subviews) { NSString *b = v.hidden ? XOvKey(v) : nil; if (b) [fresh addObject:b]; }
    if (!XDeskRemove(desk)) return;
    XOvActive(); XOvStrip(^int(int i) { return i >= desk ? i + 1 : i; }); XOvAgain(fresh);
}
// Everything goes back to its place; pick: that window comes to the front and gets the keyboard, else the one that had it.
static void XOvClose(MSBExt15Tile *pick, BOOL animated, NSString *why) {
    int go = gOvGoTo; gOvGoTo = -1;
    if (!gOverviewUp) return;
    if (gOvDrag) { XOvLayerBack(gOvDrag.box); XOvDragOff(); }
    gOverviewUp = NO;
    NSArray<MSBExt15Tile *> *tiles = gOvTiles; NSArray<UIView *> *portals = gOvPortals; UIView *back = gOvBack, *top = gOvTop, *strip = gOvStrip;
    gOvTiles = nil; gOvBack = gOvTop = gOvFrame = gOvStrip = nil; gOvOver = gOvPressed = nil; gOvPortals = nil; gOvDesks = nil; gOvSpot = gOvSpotPressed = kOvNone;
    id lock = gOvFocusLock; gOvFocusLock = nil; MSBDFocusUnlock(lock);
    void (^gone)(BOOL) = ^(BOOL f) { [back removeFromSuperview]; [top removeFromSuperview]; for (UIView *p in portals) MSBExt15PortalLetGo(p); };
    if (go >= 0) {   // to another desktop: its windows go as small as they stand here, with their desktop
        NSMutableDictionary<NSString *, NSValue *> *from = [NSMutableDictionary dictionary];
        for (MSBExt15Tile *t in tiles) from[t.bundle] = [NSValue valueWithCGAffineTransform:t.box.transform];
        if (!MSBReduceMotion()) [back.subviews.firstObject removeFromSuperview];   // (the desktops that slide have their own wallpaper: only the shade goes)
        MSBAnimate(kMSBDLeaveTime, 0, 0, kXTurns, ^{ back.alpha = 0; top.alpha = 0; }, gone);
        if (go == gTVDesks.now) XPagesUp(from); else XDeskGo(go, 0, from, why);   // (the same one: a swipe takes them from here)
        XUpdateChrome();
        return;
    }
    if (pick && pick.box.superview) XBoxToFront(pick.box);
    MSBExt15TVApp *app = pick ? gTVApps[pick.bundle] : gTVActiveBundle ? gTVApps[gTVActiveBundle] : nil;
    if (app && !app.box.hidden && !gTVLocked) XFocusScene(app.scene, @"MSBExt15Overview");
    if (pick && XOwnOf(pick.box) && !gTVLocked) MSBDDisplayWinActivate(pick.box);
    void (^home)(void) = ^{ for (MSBExt15Tile *t in tiles) { if (XOwnOf(t.box)) t.box.transform = XOwnRest(); else t.box.transform = CGAffineTransformIdentity; } back.alpha = 0; top.alpha = 0; };
    XDesksSettle();   // (a window let go on another desktop, still on its way there)
    if (animated && !UIAccessibilityIsReduceMotionEnabled()) {
        MSBAnimateSpring(kMSBDSpringPlace, 0, kXTurns, home, gone);
        MSBAnimateSpring(kMSBDSpringCalm, 0, kXTurns, ^{ strip.transform = CGAffineTransformConcat(strip.transform, CGAffineTransformMakeTranslation(0, -strip.frame.size.height)); }, nil);
    } else { [UIView performWithoutAnimation:home]; gone(YES); }
    XUpdateChrome();
    XL(@"[ext15] overview closed (%@)%@", why, pick ? [@": " stringByAppendingString:pick.bundle] : @"");
}
static void XOverviewEnd(NSString *why, BOOL animated) { XOvClose(nil, animated, why); }
static void XOvLeave(int to, NSString *why) { gOvGoTo = to; XOvClose(nil, YES, why); }
static NSDictionary *XOvLetGoForSwipe(void) { XOvLeave(gTVDesks.now, @"the trackpad's swipe"); return nil; }   // (its windows go on from where they stand here)
static void XOvOpen(NSString *why) {
    if (gOverviewUp || !gTVRoot || !gTVWindow || gTVWindow.hidden || gTVLocked) return;
    if (gMoveBox || gResizeApp || gDragBundle || gFileDrag || gSysDrag || gLayerDrag) { XL(@"[ext15] overview (%@): not while something is dragged", why); return; }
    XClosePanel(@"the overview opens");
    if (MSBExt15MenuOpen()) MSBExt15CloseMenus();
    MSBDDisplayDesktopClick(CGPointZero, 0, NO);   // (a name or a note typed in on the desktop ends: it goes out of sight)
    XPagesEnd();
    gOverviewUp = YES;
    XUpdateChrome();   // (over a full-screen app the menu bar and the Dock are there while the view is up)
    CGFloat k = XTVScale();
    // ROOT CAUSE of icons and notes that lay between the windows' tiles, and over the strip's end: the view only put a shade over the Desktop Picture, and
    // the desktop's holder stands over that. The view has the wallpaper itself, over them, as the iPad's Mac Switcher has.
    UIView *back = [[UIView alloc] initWithFrame:gTVRoot.bounds], *over = [[UIView alloc] initWithFrame:gTVRoot.bounds], *shade = [[UIView alloc] initWithFrame:gTVRoot.bounds], *floor = XFloor();
    shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28]; back.userInteractionEnabled = NO; back.alpha = 0;
    [back addSubview:XWallCopy()]; [back addSubview:shade];
    over.userInteractionEnabled = NO; over.alpha = 0;
    if (floor) [gTVRoot insertSubview:back aboveSubview:floor]; else [gTVRoot insertSubview:back atIndex:0];
    UIView *frame = [UIView new];
    frame.layer.borderColor = [UIColor systemBlueColor].CGColor; frame.layer.borderWidth = 3 * k; frame.layer.cornerRadius = 12 * k; frame.layer.cornerCurve = kCACornerCurveContinuous; frame.hidden = YES;
    [over addSubview:frame];
    XBoxToFront(over);
    gOvBack = back; gOvTop = over; gOvFrame = frame;
    XOvStrip(nil); XOvPlaces();
    gOvFocusLock = MSBDFocusLock(gTVWindow.windowScene, @"MacStatusBar TV overview", NULL);
    UIView *strip = gOvStrip; CGAffineTransform down = strip.transform;
    void (^spread)(void) = ^{ back.alpha = 1; over.alpha = 1; XOvGather(); };
    if (UIAccessibilityIsReduceMotionEnabled()) [UIView performWithoutAnimation:spread];
    else {
        strip.transform = CGAffineTransformConcat(down, CGAffineTransformMakeTranslation(0, -strip.frame.size.height));
        MSBAnimateSpring(kMSBDSpringLand, 0, kXTurns, spread, nil);
        MSBAnimateSpring(kMSBDSpringCalm, 0, kXTurns, ^{ strip.transform = down; }, nil);   // (it comes down from the menu bar)
    }
    XOvPoint(XOvTileAt(gTVCursorPos));
    XL(@"[ext15] overview open (%@): %lu windows, desktop %d of %d, keys %d", why, (unsigned long)gOvTiles.count, gTVDesks.now + 1, gTVDesks.count, gOvFocusLock != nil);
#if DEBUG
    for (MSBExt15Tile *t in gOvTiles) XL(@"[ext15] overview tile %@ at %@ px, from %@ px", t.bundle, NSStringFromCGRect(t.to), NSStringFromCGRect(XOvHome(t.box)));   // (never a window's title)
#endif
}
// The Mac Switcher asked for (any of its ways in). YES: the pointer is on the display, so its overview opens or closes and not the iPad's Mac Switcher,
// where the pointer could not reach it.
BOOL MSBExt15MacSwitcherAsked(NSString *why) {
    if (!gOnTV || !gTVWindow || gTVWindow.hidden) return NO;
    if (gOverviewUp) XOvClose(nil, YES, why); else XOvOpen(why);
    return YES;
}
static BOOL XOvKeyTaken(id ev) {   // Esc closes it, Return picks, Left and Right go round the windows; no other key goes anywhere while it is up (Control-Left and Control-Right are the desktops')
    SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mf = NSSelectorFromString(@"_modifierFlags");
    if (![ev respondsToSelector:kc] || ![ev respondsToSelector:dn]) return NO;
    long code = ((long (*)(id, SEL))objc_msgSend)(ev, kc);
    if (!((BOOL (*)(id, SEL))objc_msgSend)(ev, dn)) { BOOL ours = code == gOvKey; if (ours) gOvKey = -1; return ours; }   // (a key that went down before it opened comes up where it went down)
    if (code >= 224 || ([ev respondsToSelector:mf] && (((long (*)(id, SEL))objc_msgSend)(ev, mf) & (UIKeyModifierCommand | UIKeyModifierControl)))) return NO;   // (modifiers, and shortcuts with them: Control-Up again closes it)
    gOvKey = code;
    if (code == 41) XOvClose(nil, YES, @"Esc");
    else if (code == 40 || code == 88) { if (gOvOver) XOvClose(gOvOver, YES, @"Return"); }
    else if ((code == 79 || code == 80) && gOvTiles.count) {
        NSUInteger n = gOvTiles.count, i = gOvOver ? [gOvTiles indexOfObjectIdenticalTo:gOvOver] : NSNotFound;
        XOvPoint(gOvTiles[i == NSNotFound ? (code == 79 ? 0 : n - 1) : (i + (code == 79 ? 1 : n - 1)) % n]);
    }
    return YES;
}
static void XOvHover(CGPoint p) {
    int spot = XOvSpotAt(p, NO); MSBExt15Tile *t = spot == kOvNone ? XOvTileAt(p) : nil;
    if (spot != kOvNone) XOvPoint(nil);
    XOvSpot(spot, NO); XOvPoint(t);
}
static void XOvClick(int spot, MSBExt15Tile *t, NSString *why) {   // a desktop, "+", the x of a desktop, a window, or beside them all
    if (spot >= kOvRemove) { XOvRemove(spot - kOvRemove); XOvHover(gTVCursorPos); return; }
    if (spot == kOvNew) spot = XDeskAdd();
    if (spot >= 0 && spot != gTVDesks.now) XOvLeave(spot, why); else XOvClose(spot >= 0 ? nil : t, YES, why);
}
// Does the overview take this event (XLayerTakes)? Over the menu bar and the Dock it does not: a click there closes it and does what it does.
static BOOL XOverviewTakes(int kind, CGPoint p, id event) {
    if (!gOverviewUp) return kind == XLayerKey && gOvKey >= 0 && XOvKeyTaken(event) && NO;   // (closed by a key: that key's release is only forgotten)
    if (kind == XLayerKey) return XOvKeyTaken(event);
    BOOL chrome = !gOvDrag && ((gTVBarBox && XChromeCovers(gTVBarBox, p)) || (gTVDock && XChromeCovers(gTVDock, p)));
    switch (kind) {
        case XLayerMove: if (gOvDrag) return YES; if (chrome) { XOvSpot(kOvNone, NO); XOvPoint(nil); } else XOvHover(p); return !chrome;
        case XLayerClick:
            if (chrome) { XOvClose(nil, YES, @"a click in the menu bar or the Dock"); return NO; }
            XOvHover(p); XOvClick(XOvSpotAt(p, NO), XOvTileAt(p), @"click"); return YES;
        case XLayerRightClick: return !chrome;
        case XLayerPress:
            if (chrome) { XOvClose(nil, YES, @"a press in the menu bar or the Dock"); return NO; }
            XOvHover(p); gOvSpotPressed = XOvSpotAt(p, NO); gOvPressed = gOvSpotPressed == kOvNone ? XOvTileAt(p) : nil; gOvPressAt = p; return YES;
        case XLayerDrag:
            if (!gOvDrag && gOvPressed && hypot(p.x - gOvPressAt.x, p.y - gOvPressAt.y) > 6 * XTVScale()) XOvDragStart(gOvPressed, p);
            else if (gOvDrag) XOvDragTo(p);
            return YES;
        case XLayerRelease: {   // (a click that moved a little: the same thing under it at both ends)
            MSBExt15Tile *t = gOvPressed; int spot = gOvSpotPressed; gOvPressed = nil; gOvSpotPressed = kOvNone;
            if (gOvDrag) { XOvDrop(p, gPressCancelled); return YES; }
            if (!gPressCancelled && XOvSpotAt(p, NO) == spot && (spot != kOvNone || XOvTileAt(p) == t)) XOvClick(spot, t, @"press");
            return YES; }
        default: return YES;
    }
}
// (from the 1 s watch: a window whose app has gone leaves a hole, and its place could not be clicked)
static void XOverviewSecond(void) {
    XDesksSecond();
    if (!gOverviewUp) return;
    for (MSBExt15Tile *t in gOvTiles) if (t.box.superview != gTVRoot || !(XOwnOf(t.box) ? MSBDDisplayWinIn(t.box, NULL, NULL) : gTVApps[t.bundle] != nil)) { XOvClose(nil, YES, @"a window has gone"); return; }
}
// The desktop came into sight, or is no longer (a lock, an unplug, a rebuild, the switch): the overview is let go before its windows are.
static void XOverviewParts(BOOL up, NSString *why) { if (!up) XOvClose(nil, NO, why); }
