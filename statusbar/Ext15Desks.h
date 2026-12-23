// Ext15Desks.h -- the desktops of the iPadOS 15 desktop on an external display (part of statusbar/Ext15Desktop.m: included by that file only, after
// everything it uses). The display has its own, as on a Mac whose displays have separate Spaces: changing one leaves the iPad's as they are.
// common/TVDesks.h has the rules. A window belongs to one of them (MSBExt15TVApp.desk). The windows of a desktop that is not shown are put away as one in
// the Dock is: the window hidden, its app in the background; its last picture stays in the window, so that it comes back without an empty moment.
// Changing desktop: the one that comes and the one that goes slide side by side, each with its wallpaper, under the menu bar and the Dock.
#include "MSWSlideMath.h"   // (where a swipe ends: the iPad's own rule)

static void XDesksWrite(void) {
    id stored = XTVPrefDict(CFSTR(MSBD_TV_DESKS_KEY)); NSDictionary *all = MSBDTVDesksStored(stored, gTVBuiltKey ?: XTVDisplayKey(), gTVDesks);
    if (all ? [all isEqual:stored] : !stored) return;
    CFPreferencesSetValue(CFSTR(MSBD_TV_DESKS_KEY), (__bridge CFDictionaryRef)all, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// ---- our own windows here: Finder, TextEdit, Activity Monitor (Ext15OwnWindows.h) ----
// Each is in a holder as large as the display, and the holder is on one of the desktops, as an app's window is. It is hidden with its desktop; the window
// in it knows nothing of that, so a window in the Dock stays there and one that goes to the iPad is seen there.
@interface MSBExt15OwnHolder : MSBExt15PassThroughView
@property (nonatomic) int desk;
@property (nonatomic, strong) UIView *picture;   // (as it was left, for its desktop's tile: never seen in the holder)
@end
@implementation MSBExt15OwnHolder
@end
static UIView *gDeskHolder;                     // (Ext15OwnWindows.h: the desktop's icons and notes; every desktop has the same ones)
static NSMutableArray<UIView *> *gWinHolders;   // (Ext15OwnWindows.h)
static MSBExt15OwnHolder *XOwnOf(UIView *box) { return [box isKindOfClass:[MSBExt15OwnHolder class]] ? (MSBExt15OwnHolder *)box : nil; }
static BOOL XOwnHere(UIView *box) { MSBExt15OwnHolder *h = XOwnOf(box); return h && h.superview == gTVRoot && h.desk == gTVDesks.now; }
static NSString *XOwnKey(UIView *box) { return [NSString stringWithFormat:@"own:%p", box]; }   // (beside the apps' bundle ids)
static CGAffineTransform XOwnRest(void) { CGFloat k = XTVScale(); return CGAffineTransformMakeScale(k, k); }
static NSArray<MSBExt15OwnHolder *> *XOwnOn(int desk) {   // (-1: on all of them)
    NSMutableArray<MSBExt15OwnHolder *> *a = [NSMutableArray array];
    for (UIView *v in gWinHolders) { MSBExt15OwnHolder *h = XOwnOf(v); if (h && (desk < 0 || h.desk == desk)) [a addObject:h]; }
    return a;
}
static UIView *XOwnFront(void) {   // (the one in front on the desktop that is shown)
    for (UIView *v in [gTVRoot.subviews reverseObjectEnumerator]) if (XOwnHere(v) && !v.hidden && MSBDDisplayWinIn(v, NULL, NULL)) return v;
    return nil;
}
static void XOwnForward(MSBExt15OwnHolder *h) { [h.picture removeFromSuperview]; h.picture = nil; h.hidden = NO; h.alpha = 1; }
static void XOwnAway(MSBExt15OwnHolder *h) {
    UIView *shot = !h.hidden && !h.picture && MSBDDisplayWinIn(h, NULL, NULL) ? [h snapshotViewAfterScreenUpdates:NO] : nil;
    if (shot) {   // (behind the window, never drawn there; the view itself is kept: its picture may go with it)
        UIView *v = [[UIView alloc] initWithFrame:h.bounds]; shot.frame = v.bounds; [v addSubview:shot];
        v.hidden = YES; v.userInteractionEnabled = NO; [h addSubview:v]; h.picture = v;
    }
    h.hidden = YES; h.alpha = 1;
    [UIView performWithoutAnimation:^{ h.transform = XOwnRest(); }];
}
// What the wallpaper copies of a slide and of the overview go over: the desktop's icons and notes, else the Desktop Picture (nil: neither is there).
static UIView *XFloor(void) { return gDeskHolder && gDeskHolder.superview == gTVRoot ? gDeskHolder : gTVWallView.superview == gTVRoot ? gTVWallView : nil; }
static UIView *XIconsCopy(void) {   // (a live one, as large as the display; let go with MSBExt15PortalLetGo)
    UIView *v = gDeskHolder && gDeskHolder.superview == gTVRoot ? MSBExt15Portal(gDeskHolder) : nil;
    v.bounds = gDeskHolder.bounds; v.transform = gDeskHolder.transform; v.center = gDeskHolder.center;
    return v;
}
// ---- a window put away with its desktop, and back ----
static UIView *XPictureOf(UIView *picture) {   // (another view of the same picture, for its desktop's tile: nothing is copied; nil: it has none that can be shown twice)
    UIView *shot = picture.subviews.firstObject; CALayer *l = shot.layer;
    if (!l.contents) l = l.sublayers.firstObject;
    if (!l.contents) return nil;
    UIView *v = [[UIView alloc] initWithFrame:picture.frame], *in = [[UIView alloc] initWithFrame:shot.frame];
    in.layer.contents = l.contents; in.layer.contentsRect = l.contentsRect; [v addSubview:in];
    v.clipsToBounds = YES; v.userInteractionEnabled = NO;
    return v;
}
static void XPictureTake(MSBExt15TVApp *a) {   // (the app's part of the window as it is now, as fine as the display shows it; one that still waits for its app stays)
    UIView *pv = XCall(a.presenter, @"presentationView");
    if (a.picture || pv.superview != a.box) return;
    UIView *shot = [a.box snapshotViewAfterScreenUpdates:NO]; CGRect f = pv.frame;
    if (!shot || f.size.width < 1 || f.size.height < 1) return;
    UIView *v = [[UIView alloc] initWithFrame:f];
    shot.frame = CGRectMake(-f.origin.x, -f.origin.y, a.box.bounds.size.width, a.box.bounds.size.height);   // (the view itself is kept: its picture may go with it)
    shot.autoresizingMask = v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.clipsToBounds = YES; v.userInteractionEnabled = NO; [v addSubview:shot];
    [a.box insertSubview:v aboveSubview:pv]; a.picture = v;
}
static void XPictureGoes(MSBExt15TVApp *a) {   // (the app is asked for: its picture makes room once it has drawn itself)
    UIView *pic = a.picture; if (!pic) return;
    a.shownAt = CACurrentMediaTime();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (a.picture != pic || a.box.hidden || CACurrentMediaTime() - a.shownAt < 0.4) return;   // (put away again meanwhile)
        a.picture = nil;
        [UIView animateWithDuration:0.15 animations:^{ pic.alpha = 0; } completion:^(BOOL f) { [pic removeFromSuperview]; }];
    });
}
static void XDeskAway(MSBExt15TVApp *a, NSString *bundle) {
    if (!a.minimized && !a.box.hidden) XPictureTake(a);
    a.box.hidden = YES; a.box.alpha = 1;
    [UIView performWithoutAnimation:^{ a.box.transform = CGAffineTransformIdentity; }];
    XTVSceneFollows(a, bundle, YES);
}
static void XDeskForward(MSBExt15TVApp *a, NSString *bundle) {
    if (a.minimized || a.leaving) return;
    XTVSceneFollows(a, bundle, NO);
    a.box.hidden = NO; a.box.alpha = 1;
    XPictureGoes(a);
}
static void XDesksSettle(void) {   // each window as its desktop says
    for (NSString *b in gTVApps.allKeys) {
        MSBExt15TVApp *a = gTVApps[b]; if (!a.box || a.leaving) continue;
        if (a.desk != gTVDesks.now) { if (!a.box.hidden) XDeskAway(a, b); }
        else if (a.box.hidden && !a.minimized) XDeskForward(a, b);
    }
    for (MSBExt15OwnHolder *h in XOwnOn(-1)) { if (h.desk != gTVDesks.now) { if (!h.hidden) XOwnAway(h); } else if (h.hidden) XOwnForward(h); }
}
// ---- the slide ----
@interface MSBExt15Page : NSObject   // one desktop on its way: its place in the row, its wallpaper with the icons and notes on it, and how its windows stood in the overview it was left from
@property (nonatomic) int desk, slot;
@property (nonatomic, strong) UIView *wall, *icons;
@property (nonatomic, copy) NSDictionary<NSString *, NSValue *> *from;
@end
@implementation MSBExt15Page
@end
static NSMutableArray<MSBExt15Page *> *gPages;   // nil: at rest
static UIView *gPageBack;                        // (black behind them, seen past the outer desktops)
static int gPageRun;                             // (a landing that is not the last one asked for does nothing)
static double gPageFrom, gPageTo, gPageV; static CFTimeInterval gPageAt;   // the row's way: from, to, its first speed (ways a second), since when (0: it stands)

static UIImageView *XWallCopy(void) {   // (the same picture, nothing decoded again)
    UIImageView *v = [[UIImageView alloc] initWithFrame:gTVRoot.bounds];
    v.image = gTVWallView.image; v.contentMode = gTVWallView.contentMode; v.layer.contentsRect = gTVWallView.layer.contentsRect;
    v.backgroundColor = gTVWallView.image ? nil : gTVWindow.backgroundColor;
    v.clipsToBounds = YES; v.userInteractionEnabled = NO; v.accessibilityIgnoresInvertColors = YES;
    return v;
}
static double XPagesWhere(double *speed) {   // where the row is now, and how fast it goes (desktops a second)
    double t = CACurrentMediaTime() - gPageAt, way = gPageTo - gPageFrom;
    if (speed) *speed = 0;
    if (gPageAt <= 0 || t >= MSBDSpringSettle(kMSBDSpringCalm)) return gPageTo;
    double at = MSBDSpringAt(kMSBDSpringCalm, gPageV, t);
    if (speed) *speed = way * (MSBDSpringAt(kMSBDSpringCalm, gPageV, t + 0.001) - at) / 0.001;
    return gPageFrom + way * at;
}
static void XPagesHeld(void) {   // (the fingers take a row that still slides: its movement ends where it is, else it would go on over what they do)
    for (MSBExt15Page *p in gPages) {
        [p.wall.layer removeAllAnimations];
        for (NSString *b in gTVApps) if (gTVApps[b].desk == p.desk && !gTVApps[b].leaving && !gTVApps[b].minimized) [gTVApps[b].box.layer removeAllAnimations];
        for (MSBExt15OwnHolder *h in XOwnOn(p.desk)) [h.layer removeAllAnimations];
    }
}
static void XPageAt(MSBExt15Page *p, double at) {
    CGAffineTransform t = CGAffineTransformMakeTranslation(round((p.slot - at) * gTVRoot.bounds.size.width), 0);
    p.wall.transform = t;
    for (NSString *b in gTVApps) {
        MSBExt15TVApp *a = gTVApps[b]; if (a.desk != p.desk || a.box.hidden || a.minimized || a.leaving) continue;
        NSValue *small = p.from[b];
        a.box.transform = small ? CGAffineTransformConcat(small.CGAffineTransformValue, t) : t;
    }
    for (MSBExt15OwnHolder *h in XOwnOn(p.desk)) { NSValue *small = p.from[XOwnKey(h)]; h.transform = CGAffineTransformConcat(small ? small.CGAffineTransformValue : XOwnRest(), t); }
}
static void XPageWall(MSBExt15Page *p) {   // (its wallpaper, and the desktop's icons and notes as they are: they go with it, as each desktop has them)
    p.wall = XWallCopy(); p.icons = XIconsCopy();
    if (p.icons) [p.wall addSubview:p.icons];
    [gTVRoot insertSubview:p.wall aboveSubview:gPageBack];
}
static MSBExt15Page *XPageOf(int desk) { for (MSBExt15Page *p in gPages) if (p.desk == desk) return p; return nil; }
static MSBExt15Page *XPageUp(int desk, int slot, double at) {
    MSBExt15Page *p = [MSBExt15Page new]; p.desk = desk; p.slot = slot; XPageWall(p);
    for (NSString *b in gTVApps) if (gTVApps[b].desk == desk && gTVApps[b].box.hidden) XDeskForward(gTVApps[b], b);
    for (MSBExt15OwnHolder *h in XOwnOn(desk)) if (h.hidden) XOwnForward(h);
    [gPages addObject:p];
    [UIView performWithoutAnimation:^{ XPageAt(p, at); }];
    return p;
}
static void XPageDown(MSBExt15Page *p) { if (p.icons) MSBExt15PortalLetGo(p.icons); [p.wall removeFromSuperview]; [gPages removeObjectIdenticalTo:p]; }
static void XPagesUp(NSDictionary *from) {   // (the desktop that is shown is the first one of the row)
    if (gPages || !gTVRoot) return;
    gPages = [NSMutableArray array]; gPageFrom = gPageTo = 0; gPageV = 0; gPageAt = 0;
    gPageBack = [[UIView alloc] initWithFrame:gTVRoot.bounds]; gPageBack.backgroundColor = UIColor.blackColor; gPageBack.userInteractionEnabled = NO;
    UIView *floor = XFloor();
    if (floor) [gTVRoot insertSubview:gPageBack aboveSubview:floor]; else [gTVRoot insertSubview:gPageBack atIndex:0];
    MSBExt15Page *p = [MSBExt15Page new]; p.desk = gTVDesks.now; p.slot = 0; p.from = from; XPageWall(p); [gPages addObject:p];
    if (!from || !p.icons) return;
    p.icons.alpha = 0; MSBAnimate(kMSBDLeaveTime, 0, 0, kXTurns, ^{ p.icons.alpha = 1; }, nil);   // (they were under the overview's wallpaper)
}
// The desktop beside the one the row goes to; one that stood at that place in the row makes room.
static MSBExt15Page *XPageBeside(MSBExt15Page *aim, int desk, double at) {
    MSBExt15Page *p = XPageOf(desk); int slot = aim.slot + (desk > aim.desk ? 1 : -1);
    if (p) return p;
    for (MSBExt15Page *o in [gPages copy]) if (o.slot == slot) {
        XPageDown(o);
        for (NSString *b in gTVApps.allKeys) if (gTVApps[b].desk == o.desk && !gTVApps[b].leaving) XDeskAway(gTVApps[b], b);
        for (MSBExt15OwnHolder *h in XOwnOn(o.desk)) XOwnAway(h);
    }
    return XPageUp(desk, slot, at);
}
static int gSwipe; static double gSwipeFrom; static CGPoint gSwipeZero; static CFTimeInterval gSwipeAt; static MSBDHand gSwipeHand;   // the trackpad's swipe: 1 began, 2 the desktops follow it
static void XPagesEnd(void) {   // it has landed, or ends here
    gPageRun++; gSwipe = 0;
    if (!gPages) return;
    for (MSBExt15Page *p in [gPages copy]) XPageDown(p);
    [gPageBack removeFromSuperview]; gPageBack = nil; gPages = nil; gPageAt = 0;
    [UIView performWithoutAnimation:^{
        for (NSString *b in gTVApps) { MSBExt15TVApp *a = gTVApps[b]; if (a.desk == gTVDesks.now && !a.box.hidden && !a.minimized && !a.leaving) a.box.transform = CGAffineTransformIdentity; }
        for (MSBExt15OwnHolder *h in XOwnOn(gTVDesks.now)) h.transform = XOwnRest();
    }];
    XDesksSettle(); XUpdateChrome();
}
// Another desktop is shown: what is in front on it is the active one, an app's window or one of ours. One of ours that went with its desktop steps back,
// else the keys would still be its own.
static void XDeskFocus(void) {
    UIView *active = MSBDDisplayWinActiveHolder(), *own = XOwnFront(); MSBExt15TVApp *app = XFrontTVApp();
    if (XOwnHere(active)) { XUpdateChrome(); return; }   // (it was asked for, and its desktop came with it)
    if (active) MSBDDisplayWinStepBack(@"its desktop is not shown any more");
    NSArray<UIView *> *all = gTVRoot.subviews;
    if (own && gOnTV && (!app || [all indexOfObjectIdenticalTo:own] > [all indexOfObjectIdenticalTo:app.box])) { MSBDDisplayWinActivate(own); return; }
    XTVFocusNext(gTVActiveBundle, @"MSBExt15TVDesktop");
}
// To another desktop of the display. speed: the fingers', in desktops a second (0: from rest, or on from a slide that runs); from: how the windows that go
// stood in the overview.
static void XDeskGo(int to, double speed, NSDictionary *from, NSString *why) {
    if (!gTVRoot || gTVLocked || to < 0 || to >= gTVDesks.count || (to == gTVDesks.now && !gPages)) return;
    int was = gTVDesks.now; double going = 0;
    gSwipe = 0;
    if (gPages && !XPageOf(was)) XPagesEnd();
    if (MSBReduceMotion()) {   // (no slide: one desktop fades into the other)
        XPagesEnd(); gTVDesks.now = to;
        NSMutableArray<UIView *> *come = [NSMutableArray array], *go = [NSMutableArray array];
        for (NSString *b in gTVApps.allKeys) { MSBExt15TVApp *a = gTVApps[b];
            if (a.minimized || a.leaving) continue;
            if (a.desk == to) { if (a.box.hidden) { XDeskForward(a, b); a.box.alpha = 0; } [come addObject:a.box]; }
            else if (!a.box.hidden) [go addObject:a.box]; }
        for (MSBExt15OwnHolder *h in XOwnOn(-1)) {
            if (h.desk == to) { if (h.hidden) { XOwnForward(h); h.alpha = 0; } [come addObject:h]; }
            else if (!h.hidden) [go addObject:h]; }
        int run = ++gPageRun;
        MSBAnimate(kMSBRMDuration, 0, 0, kXTurns, ^{ for (UIView *v in come) v.alpha = 1; for (UIView *v in go) v.alpha = 0; }, ^(BOOL f) { if (run == gPageRun) XDesksSettle(); });
    } else {
        XPagesUp(from);
        double at = XPagesWhere(&going);
        MSBExt15Page *aim = XPageOf(was), *p = to == was ? aim : XPageBeside(aim, to, at);
        p.from = nil;
        gTVDesks.now = to;
        double way = p.slot - at, w = gTVRoot.bounds.size.width;
        gPageFrom = at; gPageTo = p.slot; gPageAt = CACurrentMediaTime(); gPageV = fabs(way) * w < 1 ? 0 : (speed != 0 ? speed : going) / way;
        gPageV = MAX(-20, MIN(20, gPageV));
        int run = ++gPageRun;
        MSBAnimateSpring(kMSBDSpringCalm, gPageV, kXTurns, ^{ for (MSBExt15Page *o in gPages) XPageAt(o, p.slot); }, ^(BOOL f) { if (run == gPageRun) XPagesEnd(); });
    }
    if (to != was) { XDesksWrite(); XDeskFocus(); }   // (its front window is the active one)
    XL(@"[ext15] desktop %d of %d on the display (%@)", to + 1, gTVDesks.count, why);
}
// ---- one more, one less ----
static int XDeskAdd(void) {   // (its place; -1: there are the most already)
    if (gTVDesks.count >= kMSBDTVDesksMax) return -1;
    gTVDesks = MSBDTVDesksMake(gTVDesks.count + 1, gTVDesks.now); XDesksWrite();
    XL(@"[ext15] the display has %d desktops", gTVDesks.count);
    return gTVDesks.count - 1;
}
static BOOL XDeskRemove(int desk) {   // its windows go to the one on the left
    if (!MSBDTVDeskCanGo(gTVDesks, desk)) return NO;
    XPagesEnd();
    for (NSString *b in gTVApps) gTVApps[b].desk = MSBDTVDeskAfter(gTVApps[b].desk, desk);
    for (MSBExt15OwnHolder *h in XOwnOn(-1)) h.desk = MSBDTVDeskAfter(h.desk, desk);
    gTVDesks = MSBDTVDesksWithout(gTVDesks, desk); XDesksWrite();
    XDesksSettle(); XUpdateChrome();
    XL(@"[ext15] desktop %d is gone, the display has %d", desk + 1, gTVDesks.count);
    return YES;
}
// The Dock, Command-Tab or a link asks for a window on another desktop: it comes to the one that is shown, or that desktop is shown (Settings > Go to
// the App's Desktop), as on the iPad.
static void XDeskBring(MSBExt15TVApp *a) {
    if (a.desk == gTVDesks.now) return;
    if (XPrefBool(CFSTR("goToAppDesktop"), NO)) { XDeskGo(a.desk, 0, nil, @"its window is there"); return; }
    a.desk = gTVDesks.now; XPictureGoes(a);
}
static void XOwnBring(MSBExt15OwnHolder *h) {   // (one of ours: a file opened again, a window out of the Dock)
    if (!h || h.desk == gTVDesks.now) return;
    if (XPrefBool(CFSTR("goToAppDesktop"), NO)) { XDeskGo(h.desk, 0, nil, @"its window is there"); return; }
    h.desk = gTVDesks.now; XOwnForward(h);
}
// ---- the trackpad's sideways swipe and Control-Left / Control-Right, while the pointer is on the display (MSBDMacSwitcher.m) ----
static BOOL XDesksBusy(void) { return !gTVRoot || !gTVWindow || gTVWindow.hidden || gTVLocked || gMoveBox || gResizeApp || gDragBundle || gFileDrag || gSysDrag || gLayerDrag; }
BOOL MSBExt15DeskArrows(void) { return gOnTV && gTVWindow && !gTVWindow.hidden && !gTVLocked && gTVDesks.count > 1; }
static void XOvLeave(int to, NSString *why);   // (Ext15Overview.h)
void MSBExt15DeskStep(NSInteger side, NSString *why) {
    int to = MSBDTVDeskBeside(gTVDesks, (int)side);
    if (!MSBExt15DeskArrows() || to < 0 || XDesksBusy()) return;
    XClosePanel(@"another desktop");
    if (gOverviewUp) XOvLeave(to, why); else XDeskGo(to, 0, nil, why);
}
// phase 0 it began, 1 it moved, 2 the fingers lifted; tr: how far they went, in the iPad's points. YES: the display's desktops follow it, the iPad does nothing.
static NSDictionary *XOvLetGoForSwipe(void);   // (Ext15Overview.h)
BOOL MSBExt15DeskSwipe(int phase, CGPoint tr) {
    double now = CACurrentMediaTime(), w = MAX(1, [UIScreen mainScreen].bounds.size.width);
    if (phase == 0) { gSwipe = 0; if (isfinite(tr.x) && MSBExt15DeskArrows() && !MSBReduceMotion() && !XDesksBusy()) { gSwipe = 1; gSwipeZero = tr; } return NO; }
    if (!gSwipe) return NO;
    if (gSwipe == 1) {
        CGFloat x = tr.x - gSwipeZero.x, y = tr.y - gSwipeZero.y;
        if (phase != 1 || !(fabs(x) > 8) || fabs(x) < 1.2 * fabs(y)) return NO;   // (a quick flick with no moves is a step at its end; up is the overview's)
        if (XDesksBusy() || !MSBExt15DeskArrows()) { gSwipe = 0; return NO; }
        XClosePanel(@"the desktops move");
        NSDictionary *from = gOverviewUp ? XOvLetGoForSwipe() : nil;
        XPagesUp(from);
        gSwipeFrom = XPagesWhere(NULL); gSwipeZero = tr; gSwipe = 2; gSwipeHand.n = 0; gPageRun++; gPageAt = 0;
        XPagesHeld();
        XL(@"[ext15] the desktops follow the fingers from %.2f", gSwipeFrom);
    }
    MSBExt15Page *aim = XPageOf(gTVDesks.now);
    if (!aim || !gTVRoot) { XPagesEnd(); return NO; }
    if (isfinite(tr.x)) { MSBDHandAt(&gSwipeHand, now, tr.x, tr.y); gSwipeAt = now; } else tr = gSwipeHand.n ? CGPointMake(gSwipeHand.x[gSwipeHand.n - 1], 0) : gSwipeZero;
    double way = gSwipeFrom - aim.slot - (tr.x - gSwipeZero.x) / w;
    int beside = MSBDTVDeskBeside(gTVDesks, way < 0 ? -1 : 1);
    double at = aim.slot + MSBDTVDeskPull(way, MSBDTVDeskBeside(gTVDesks, -1) >= 0, MSBDTVDeskBeside(gTVDesks, 1) >= 0);
    if (beside >= 0 && way != 0) XPageBeside(aim, beside, at);
    [UIView performWithoutAnimation:^{ for (MSBExt15Page *p in gPages) XPageAt(p, at); }];
    gPageFrom = gPageTo = at;
    if (phase == 1) return YES;
    double vx = 0, vy = 0; MSBDHandSpeed(&gSwipeHand, now, &vx, &vy);
    long k = DMMSWGrabSlot(-(at - aim.slot) * w, w, vx, MSBDTVDeskBeside(gTVDesks, -1) >= 0 ? -1 : 0, MSBDTVDeskBeside(gTVDesks, 1) >= 0 ? 1 : 0);
    XDeskGo(gTVDesks.now + (int)k, -vx / w, nil, @"the trackpad's swipe");
    return YES;
}
static void XDesksSecond(void) { if (gSwipe == 2 && CACurrentMediaTime() - gSwipeAt > 3) XDeskGo(gTVDesks.now, 0, nil, @"a swipe with no end"); }
// The desktop came into sight, or is no longer (a lock, an unplug, a rebuild, the switch).
static void XDesksParts(BOOL up, NSString *why) {
    if (!up) { XPagesEnd(); return; }
    gTVDesks = MSBDTVDesksRead(XTVPrefDict(CFSTR(MSBD_TV_DESKS_KEY)), gTVBuiltKey ?: XTVDisplayKey());
    if (gTVDesks.count > 1) XL(@"[ext15] the display has %d desktops, %d is shown (%@)", gTVDesks.count, gTVDesks.now + 1, why);
}
#if DEBUG   // desks: what is where; desk_<n>, deskadd, deskdel_<n>, deskmove_<bundle>_<n> (n from 1), deskstep_<-1|1>, deskswipe_<points>_<ms>
static void XDesksTestSwipe(double x, int step, int steps) {   // (a swipe as the trackpad's comes: 120 moves a second)
    CGPoint at = CGPointMake(x * step / MAX(1, steps), 0);
    if (step >= steps) { MSBExt15DeskSwipe(2, at); return; }
    MSBExt15DeskSwipe(step ? 1 : 0, at);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC / 120)), dispatch_get_main_queue(), ^{ XDesksTestSwipe(x, step + 1, steps); });
}
static void XDesksCommand(NSArray<NSString *> *q) {
    NSString *verb = q.firstObject; int n = q.count > 1 ? [q.lastObject intValue] - 1 : -1;
    if ([verb isEqualToString:@"desk"]) XDeskGo(n, 0, nil, @"trigger");
    else if ([verb isEqualToString:@"deskadd"]) XDeskAdd();
    else if ([verb isEqualToString:@"deskstep"]) MSBExt15DeskStep([q.lastObject integerValue], @"trigger");
    else if ([verb isEqualToString:@"deskswipe"] && q.count > 2) XDesksTestSwipe([q[1] doubleValue], 0, MAX(2, [q[2] intValue] * 120 / 1000));
    else if ([verb isEqualToString:@"deskdel"]) XDeskRemove(n);
    else if ([verb isEqualToString:@"deskmove"] && q.count > 2 && gTVApps[q[1]] && n >= 0 && n < gTVDesks.count) { gTVApps[q[1]].desk = n; XDesksSettle(); XTVFocusNext(gTVActiveBundle, @"MSBExt15TVDesktop"); }
    NSMutableString *m = [NSMutableString stringWithFormat:@"[ext15] desktops %d, shown %d, slide %d, overview %d, active %@", gTVDesks.count, gTVDesks.now + 1, gPages != nil, gOverviewUp, gTVActiveBundle ?: @"none"];
    for (NSString *b in XTVKeysBackToFront()) { MSBExt15TVApp *a = gTVApps[b];
        [m appendFormat:@"\n  %@ on %d%@%@ fg %d picture %d", b, a.desk + 1, a.box.hidden ? @" hidden" : @"", a.minimized ? @" in the Dock" : @"", XBool(XCall(a.scene, @"settings"), @"isForeground"), a.picture != nil]; }
    for (UIView *v in gTVRoot.subviews) { MSBExt15OwnHolder *h = XOwnOf(v); if (h) [m appendFormat:@"\n  %@ on %d%@ seen %d active %d picture %d", XOwnKey(h), h.desk + 1, h.hidden ? @" hidden" : @"", MSBDDisplayWinIn(h, NULL, NULL), h == MSBDDisplayWinActiveHolder(), h.picture != nil]; }
    XL(@"%@", m);
}
#endif
