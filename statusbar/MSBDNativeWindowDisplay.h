// MSBDNativeWindowDisplay.h -- our own windows (Finder, TextEdit, Activity Monitor, Quick Look) on an external display (the iPadOS 15 desktop there,
// statusbar/Ext15Desktop.m). Part of statusbar/MSBDNativeWindowFinder.m: included by that file only, at its end, inside #if MSBD_EXT15.
//
// It is the iPad's own window class in another place: a window asked for on the display (a click there a moment ago: its Dock's Finder icon, an icon
// of its desktop, a row of its menus) is shown in a holder of the display's desktop instead of the iPad's layer. Such a window is never in the iPad's
// list of windows and never the iPad's active window, so nothing of the iPad's -- its layer's level, its menus, the Dock's dot, the Mac Switcher --
// counts it. Its touches are real touches made by the display's cursor (statusbar/Ext15OwnWindows.h); its keys come from there too, one by one,
// because SpringBoard's typing does not reach a window on that display. When the display's desktop goes (unplugged, switched off) its windows
// are the iPad's. Nothing here runs while nothing happens.
#include "../common/MotionSprings.h"
#include "WindowKeysRule.h"   // (what a tile is: MSBDWinIsTileName, MSBDWinNear)

static NSMutableArray<DMNativeWindow *> *gDWList;   // (the windows on the display, back to front)
static DMNativeWindow *gDWActive;                   // (the display's active one)
static int gDWScope;                                // (> 0: what runs now works for a window on the display -- DMNativeDesktop answers for the display)
static char kDWHolderKey;
#if DEBUG
static NSHashTable<DMNativeWindow *> *gDWCameOver;   // (debug builds: the windows that came from a display to the iPad, so a test row can close them again)
#endif

@implementation DMDisplayKey   // (Ext15Desktop.h: what -dm_handleKey: reads of a key, for a key that came from the display's key hook)
@end

static BOOL DWIs(DMNativeWindow *w) { return w && gDWList && [gDWList indexOfObjectIdenticalTo:w] != NSNotFound; }
static NSArray<DMNativeWindow *> *MSBDDisplayWinsWith(NSArray<DMNativeWindow *> *ipads) {   // (a copy: what is done to a window may close it)
    NSArray<DMNativeWindow *> *all = [ipads copy] ?: @[];
    return gDWList.count ? [all arrayByAddingObjectsFromArray:gDWList] : all;
}
static UIView *DWHolder(DMNativeWindow *w) { return w ? objc_getAssociatedObject(w, &kDWHolderKey) : nil; }
static UIView *DWLights(DMNativeWindow *w) { for (UIView *v in w.titleBar.subviews) if (objc_getAssociatedObject(v, kLightGroupKey)) return v; return nil; }
static BOOL MSBDDisplayWinIs(DMNativeWindow *w) { return DWIs(w); }
static BOOL MSBDDisplayWinIsActive(DMNativeWindow *w) { return w && w == gDWActive; }
static int MSBDDisplayWinEnter(DMNativeWindow *w) { if (!DWIs(w)) return 0; gDWScope++; return 1; }
static void MSBDDisplayWinLeave(int *entered) { if (*entered && gDWScope > 0) gDWScope--; }
MSBD_INTERNAL int MSBDDisplayWinScopeIn(DMNativeWindow *w) { return MSBDDisplayWinEnter(w); }   // (the title bar's double tap: MSBDWindowChrome.x)
MSBD_INTERNAL void MSBDDisplayWinScopeOut(int *entered) { MSBDDisplayWinLeave(entered); }
static BOOL MSBDDisplayWinDesk(CGRect *out) {
    if (gDWScope <= 0) return NO;
    CGRect a = MSBDDeskArea();
    if (CGRectIsEmpty(a)) return NO;
    *out = a;
    return YES;
}
static CGRect DWClamp(CGRect f, CGSize minSize) { gDWScope++; CGRect r = DMNativeClamp(f, minSize); gDWScope--; return r; }
// A list there does not scroll under a press. Where UIKit scrolls it (the wheel, two fingers: iPadOS 16 to 18), its pan stays on and takes no touch.
static void DWListPan(UIScrollView *s, BOOL touches) {
    UIPanGestureRecognizer *pan = s.panGestureRecognizer;
    if (!gMSBDDeskOn || !gMSBDDeskOn->uikitScrolls) { pan.enabled = touches; return; }
    pan.allowedTouchTypes = touches ? @[@(UITouchTypeDirect), @(UITouchTypeIndirect), @(UITouchTypePencil), @(UITouchTypeIndirectPointer)] : @[];
}
// A window there is driven by the display's cursor: a press that moves lifts the item under it, as on a Mac -- the hold before a lift is short and
// the list does not scroll under the press (the wheel and two fingers scroll it); a drive is not dragged out of the sidebar there (the Trash that
// would eject it is the iPad's). Back on the iPad the window is a finger's again.
static void DWCursorWays(DMNativeWindow *w, BOOL cursor) {
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w]; int seen = 0;
    while (todo.count && seen++ < 4096) {
        UIView *v = todo.lastObject; [todo removeLastObject];
        for (UIGestureRecognizer *g in v.gestureRecognizers) {
            if ([g.name isEqualToString:@"dm.finder.sidedrag"]) g.enabled = !cursor;
            else if ([g.name isEqualToString:@"dm.finder.drag"] && [g isKindOfClass:[UILongPressGestureRecognizer class]]) {
                ((UILongPressGestureRecognizer *)g).minimumPressDuration = cursor ? 0.12 : 0.3;
                if ([v isKindOfClass:[UIScrollView class]]) DWListPan((UIScrollView *)v, !cursor);
            }
        }
        [todo addObjectsFromArray:v.subviews];
    }
}
// (a press begins in a list there: its own scrolling stays off for it -- the item's hold switches it on again each time it arms)
static void DWPressIn(UIView *hit) {
    for (UIView *v = hit; v && ![v isKindOfClass:[DMNativeWindow class]]; v = v.superview) {
        if (![v isKindOfClass:[UIScrollView class]]) continue;
        for (UIGestureRecognizer *g in v.gestureRecognizers) if ([g.name isEqualToString:@"dm.finder.drag"]) { DWListPan((UIScrollView *)v, NO); break; }
    }
}
static void DWSetActive(DMNativeWindow *w) {
    DMNativeWindow *was = gDWActive;
    if (w == was) { if (w) { MSBDDeskFront(DWHolder(w)); MSBDDeskKeys(YES); } return; }
    gDWActive = w;
    if (was) { [was endEditing:YES]; [was setNeedsLayout]; if (was.onActiveChanged) was.onActiveChanged(was, NO); }
    if (w) {
        [gDWList removeObjectIdenticalTo:w]; [gDWList addObject:w];
        MSBDDeskFront(DWHolder(w));
        [w setNeedsLayout]; if (w.onActiveChanged) w.onActiveChanged(w, YES);
    }
    MSBDDeskKeys(w != nil);
    MSBExt15LightsRefresh();
    DMNativeMenuBarChanged();   // (that display's bar names its active window)
    DMLog([NSString stringWithFormat:@"[native] on the display: %@", w ? [@"active: " stringByAppendingString:NSStringFromClass([w class])] : @"none of our windows is the active one"]);
}
// The name that display's bar shows in place of Finder: TextEdit, Activity Monitor or another window of ours is the active one there (nil: none
// of ours, or a Finder window).
MSBD_INTERNAL NSString *MSBDDisplayWinActiveName(void) {
    DMNativeWindow *w = gDWActive; NSString *n = DWIs(w) ? w.appName : nil;
    return n.length && ![n isEqualToString:@"Finder"] ? n : nil;
}
static BOOL MSBDDisplayWinSetActive(DMNativeWindow *w) {   // (DMNativeSetActive: a window on the display is that display's active one, never the iPad's)
    if (!DWIs(w)) return NO;
    DWSetActive(w);
    return YES;
}
// A window of the display becomes one of the iPad's: behind the iPad's own, not active.
static void DWToIPad(DMNativeWindow *w, NSString *why) {
    if (!DWIs(w)) return;
    MSBDGenieCut(w);
    if (w.dm_wasMinimized) w.hidden = YES;   // (on its way into that display's Dock: put away, as it would have been)
    UIView *holder = DWHolder(w);
    [gDWList removeObjectIdenticalTo:w];
    if (gDWActive == w) { gDWActive = nil; [w endEditing:YES]; if (w.onActiveChanged) w.onActiveChanged(w, NO); }
    objc_setAssociatedObject(w, &kDWHolderKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *lights = DWLights(w); if (lights) MSBExt15LightsFollow(lights, nil);
    DWCursorWays(w, NO);
#if DEBUG
    if (!gDWCameOver) gDWCameOver = [NSHashTable weakObjectsHashTable];
    [gDWCameOver addObject:w];
#endif
    [w.layer removeAllAnimations];
    w.transform = CGAffineTransformIdentity; w.alpha = 1; w.userInteractionEnabled = YES;
    UIView *host = DMNativeHost();
    if (host) {
        if (!gNativeWindows) gNativeWindows = [NSMutableArray array];
        if (![gNativeWindows containsObject:w]) [gNativeWindows insertObject:w atIndex:0];
        [host insertSubview:w atIndex:0];
        DMNativeApplyLevel();   // (the iPad's layer shows while any of its windows does)
        [gNativeLayer layoutIfNeeded];
        DMNativeUpdateRotation();
        w.frame = DMNativeClamp(w.frame, w.minSize);
        [w setNeedsLayout];
    } else [w removeFromSuperview];
    MSBDDeskHolderGone(holder);
    DMLog([NSString stringWithFormat:@"[native] %@ comes from the display to the iPad (%@)", NSStringFromClass([w class]), why]);
}
// -[DMNativeWindow show], before anything else. YES: the window is on the display, shown there.
static BOOL MSBDDisplayWinShow(DMNativeWindow *w) {
    BOOL mine = DWIs(w);
    if (!mine) {
        if (w.superview || (gNativeWindows && [gNativeWindows indexOfObjectIdenticalTo:w] != NSNotFound)) return NO;   // (a window of the iPad's stays the iPad's)
        if (!MSBDDeskAsked()) return NO;
    }
    UIView *holder = DWHolder(w);
    if (!holder.superview) {
        holder = MSBDDeskHolder();
        if (!holder) { if (mine) DWToIPad(w, @"its display's desktop is not up"); return NO; }
        objc_setAssociatedObject(w, &kDWHolderKey, holder, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DM_FEATURE_MARK("ext15-own-windows");
    DMNativeHooksInit();
    if (!gDWList) gDWList = [NSMutableArray array];
    if (!mine) [gDWList addObject:w];
    if (w.superview != holder) {   // (new there: in the middle of the display's free area, each a little further down and right)
        [holder addSubview:w];
        CGRect a = MSBDDeskArea(), f = w.frame;
        f.size.width = MIN(f.size.width, a.size.width - 16.0); f.size.height = MIN(f.size.height, a.size.height - 16.0);
        CGFloat step = 24.0 * (CGFloat)((gDWList.count - 1) % 8);
        f.origin = CGPointMake(CGRectGetMidX(a) - f.size.width / 2.0 + step, CGRectGetMidY(a) - f.size.height / 2.0 + step);
        w.frame = f;
        __weak DMNativeWindow *ww = w;
        UIView *lights = DWLights(w); if (lights) MSBExt15LightsFollow(lights, ^BOOL{ return ww && ww == gDWActive; });
        DWCursorWays(w, YES);
    }
    w.hidden = NO;
    w.frame = DWClamp(w.frame, w.minSize);
    if (gNativeQuiet && gDWActive != w) { [gDWList removeObjectIdenticalTo:w]; [gDWList addObject:w]; MSBDDeskFront(DWHolder(w)); [w setNeedsLayout]; }   // (nobody asked for it now: the active one stays)
    else DWSetActive(w);
    BOOL back = w.dm_wasMinimized || MSBDGenieFlies(w);   // (or on its way with the Genie Effect still: turned round, or going on)
    CGRect target = (back && !MSBReduceMotion()) ? MSBDDeskDockRect() : CGRectNull;
    w.dm_wasMinimized = NO;
    w.userInteractionEnabled = YES;
    BOOL genie = !CGRectIsNull(target) && MSBDGenieOut(w, target, MSBDDockBottom, w.superview, nil);   // (the Genie Effect: MSBDGenie.h; the Dock there is at the bottom)
    if (!genie) { MSBDGenieCut(w); [w.layer removeAllAnimations]; }
    if (genie) {
        w.transform = CGAffineTransformIdentity; w.alpha = 1;
    } else if (!CGRectIsNull(target)) {   // (back out of the display's Dock)
        w.transform = [w dm_transformToRect:target]; w.alpha = 0.0;
        MSBAnimateSpring(kMSBDSpringLand, 0, UIViewAnimationOptionAllowUserInteraction, ^{ w.transform = CGAffineTransformIdentity; w.alpha = 1; }, nil);
    } else {
        w.alpha = 0; w.transform = CGAffineTransformMakeScale(0.96, 0.96);
        MSBAnimateSpring(kMSBDSpringArrive, 0, UIViewAnimationOptionAllowUserInteraction, ^{ w.alpha = 1; w.transform = CGAffineTransformIdentity; }, nil);
    }
    DMLog([NSString stringWithFormat:@"[native] %@ is shown on the display: %@ (%lu of our windows there)", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), (unsigned long)gDWList.count]);
    return YES;
}
// -[DMNativeWindow close], after the window's own going. YES: it was on the display; the next one there is the active one.
static BOOL MSBDDisplayWinClosed(DMNativeWindow *w) {
    if (!DWIs(w)) return NO;
    UIView *holder = DWHolder(w);
    [gDWList removeObjectIdenticalTo:w];
    objc_setAssociatedObject(w, &kDWHolderKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBDDeskHolderGone(holder); });
    if (gDWActive == w) {
        DMNativeWindow *next = nil; for (DMNativeWindow *x in gDWList) if (!x.hidden && !x.dm_wasMinimized && MSBDDeskHere(DWHolder(x)) && (!next || next.dm_comesLast || !x.dm_comesLast)) next = x;
        DWSetActive(next);
    }
    return YES;
}
// -[DMNativeWindow minimize] and -dm_minimizeNow, before anything else. YES: it was on the display, and is in that display's Dock now.
static BOOL MSBDDisplayWinMinimize(DMNativeWindow *w, BOOL now) {
    if (!DWIs(w) || !w.minimizable) return NO;
    if (!now && w.dm_wasMinimized && MSBDGenieFlies(w)) return YES;   // (asked for again on its way into the Dock)
    if (now) MSBDGenieCut(w);
    CGRect target = (now || MSBReduceMotion() || w.hidden) ? CGRectNull : MSBDDeskDockRect();
    void (^landed)(BOOL) = ^(BOOL f) {
        if (!DWIs(w) || !w.dm_wasMinimized) return;   // (closed, moved to the iPad or shown again meanwhile)
        w.transform = CGAffineTransformIdentity; w.alpha = 1; w.userInteractionEnabled = YES; w.hidden = YES;
        [w endEditing:YES];   // (a text in it had the typing again after its window was put away from the Window menu: iPadOS's keyboard button stayed on the display)
    };
    w.dm_wasMinimized = YES;
    if (!CGRectIsNull(target)) {
        w.userInteractionEnabled = NO;
        CGAffineTransform t = [w dm_transformToRect:target];
        if (!MSBDGenieIn(w, target, MSBDDockBottom, w.superview, landed)) MSBAnimateSpring(kMSBDSpringCalm, 0, UIViewAnimationOptionBeginFromCurrentState, ^{ w.transform = t; w.alpha = 0.0; }, landed);
    } else landed(YES);
    if (gDWActive == w) {
        DMNativeWindow *next = nil; for (DMNativeWindow *x in gDWList) if (!x.hidden && x != w && !x.dm_wasMinimized && MSBDDeskHere(DWHolder(x)) && (!next || next.dm_comesLast || !x.dm_comesLast)) next = x;
        DWSetActive(next);
    }
    DMLog([NSString stringWithFormat:@"[native] %@ goes into the display's Dock", NSStringFromClass([w class])]);
    return YES;
}
// Finder asked for on the display (DMFinderOpen): the Finder window in front on the desktop shown there, nil: a new one, which opens there.
static DMNativeWindow *MSBDDisplayFinderFront(void) {
    for (DMNativeWindow *w in [gDWList reverseObjectEnumerator]) if ([w isKindOfClass:[DMFinderWindow class]] && MSBDDeskHere(DWHolder(w))) return w;
    return nil;
}
// The display's Dock's Finder icon (DMFinderDockTapped), as the iPad's: its open windows there come forward, else the last one put away comes back,
// else a new one. Only the desktop that is shown counts, as on the iPad. NO: not asked on a display.
static BOOL MSBDDisplayFinderDockTapped(void) {
    if (!MSBDDeskAsked()) return NO;
    NSMutableArray<DMNativeWindow *> *open = [NSMutableArray array], *mini = [NSMutableArray array];
    for (DMNativeWindow *w in gDWList ?: @[]) if ([w isKindOfClass:[DMFinderWindow class]] && MSBDDeskHere(DWHolder(w))) [(w.hidden || w.dm_wasMinimized) ? mini : open addObject:w];
    DMNativeWindow *asks = DMProgressAsking();
    if (open.count) { for (DMNativeWindow *w in open) MSBDDeskFront(DWHolder(w)); DWSetActive(open.lastObject); }
    if (asks && DWIs(asks) && MSBDDeskHere(DWHolder(asks))) DMProgressToFront();
    else if (open.count) {}
    else if (mini.count) [mini.lastObject show];
    else DMFinderOpen(nil, YES);
    DMLog([NSString stringWithFormat:@"[finder] the display's Dock icon: %lu open there, %lu put away", (unsigned long)open.count, (unsigned long)mini.count]);
    return YES;
}
// A menu of a window on the display (DMFinderShowMenu) opens on that display: its menus' window, while the click that asked is a moment old.
static UIView *MSBDDisplayWinMenuHost(void) {
    DMNativeWindow *w = gDWActive;
    if (!w || w.hidden || !w.window || !MSBDDeskAsked()) return nil;
    return (UIView *)MSBDCoreExtMenuWindowFor(w);
}

// ---- called by the display's desktop (statusbar/Ext15OwnWindows.h) ----
MSBD_INTERNAL BOOL MSBDDisplayWinAt(UIView *hit) {   // (what the display's root shows at a point is in a window of ours there)
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) return DWIs((DMNativeWindow *)v);
    return NO;
}
MSBD_INTERNAL void MSBDDisplayWinPressed(UIView *hit) {   // (a click or a press begins on it: it is the display's active window, as a touch makes one on the iPad)
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) { if (DWIs((DMNativeWindow *)v)) { DWSetActive((DMNativeWindow *)v); DWPressIn(hit); } return; }
}
MSBD_INTERNAL BOOL MSBDDisplayWinAny(void) { return gDWList.count != 0; }
// The display's desktops and its overview (statusbar/Ext15Desks.h, Ext15Overview.h) know a window by its holder. NO: none is to be seen in it (closed, or
// in the Dock). frame: where it stands in the holder, also while it is on its way in; title: as the iPad's Mac Switcher names it, for the eye only.
static DMNativeWindow *DWIn(UIView *holder) {
    if (holder) for (DMNativeWindow *w in gDWList ?: @[]) if (DWHolder(w) == holder) return w;
    return nil;
}
MSBD_INTERNAL BOOL MSBDDisplayWinIn(UIView *holder, CGRect *frame, NSString *__autoreleasing *title) {
    DMNativeWindow *w = DWIn(holder);
    if (!w || w.hidden || w.dm_wasMinimized) return NO;
    CGSize s = w.bounds.size;
    if (frame) *frame = CGRectMake(w.center.x - s.width / 2, w.center.y - s.height / 2, s.width, s.height);
    if (title) *title = w.title.length ? w.title : (MSBDShownOwnApp(w.appName) ?: @"Window");
    return YES;
}
MSBD_INTERNAL UIView *MSBDDisplayWinActiveHolder(void) { return DWHolder(gDWActive); }
MSBD_INTERNAL DMNativeWindow *MSBDDisplayWinActiveNow(void) { return DWIs(gDWActive) && !gDWActive.hidden ? gDWActive : nil; }   // (the Window menu's and the window keys' window there)
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDDisplayWinList(void) { return [gDWList copy] ?: @[]; }
// One of the Window menu's layouts for a window there: in that display's free area; "previous": back to its frame from before it was tiled, while it
// still stands in that tile (Globe-Control-R). NO: the window is the iPad's.
static char kDWTileKey;   // (on the window: its frame from before the tile, and the tile)
MSBD_INTERNAL BOOL MSBDDisplayWinPlace(DMNativeWindow *w, NSString *name) {
    if (!DWIs(w)) return NO;
    CGRect a = MSBDDeskArea(), f = w.frame;
    if (CGRectIsEmpty(a)) return YES;
    NSArray<NSValue *> *tile = objc_getAssociatedObject(w, &kDWTileKey);
    BOOL inTile = tile && MSBDWinNear(f, tile[1].CGRectValue);
    if ([name isEqualToString:@"previous"]) {
        if (tile) objc_setAssociatedObject(w, &kDWTileKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!inTile) return YES;
        f = tile[0].CGRectValue;
    } else if ([name isEqualToString:@"center"]) f.origin = CGPointMake(round(CGRectGetMidX(a) - f.size.width / 2.0), round(MAX(CGRectGetMinY(a), CGRectGetMidY(a) - f.size.height / 2.0)));
    else if (w.resizable) f = DMLayoutFrameInArea(name, a, DWHolder(w).bounds.size);
    if (CGRectIsNull(f) || CGRectIsEmpty(f)) return YES;
    w.restoreFrame = CGRectNull; w.layoutName = nil;
    f = DWClamp(f, w.minSize);
    if (w.resizable && MSBDWinIsTileName(name.UTF8String)) objc_setAssociatedObject(w, &kDWTileKey, @[inTile ? tile[0] : [NSValue valueWithCGRect:w.frame], [NSValue valueWithCGRect:f]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ w.frame = f; }, nil);
    return YES;
}
// Dragged by its title bar to the display's edge, into its menu bar, or out of a tile (Drag Windows to Screen Edges to Tile, FB05 part B, 572): the iPad's
// rule (MSBDTilePlace.h) in this display's points, asked when the drag has ended. YES: the window has its place, the drag's end is done.
__attribute__((noinline)) static BOOL MSBDDisplayWinTileDrag(DMNativeWindow *w, UIGestureRecognizer *g, CGRect before) {
    if (g.state != UIGestureRecognizerStateEnded || !MSBDTileOn() || !w.resizable) return NO;
    UIView *holder = DWHolder(w), *sup = w.superview;
    CGRect a = MSBDDeskArea();
    if (!holder || !sup || CGRectIsEmpty(a)) return NO;
    CGSize desk = holder.bounds.size;
    CGPoint p = [g locationInView:sup], way = [(UIPanGestureRecognizer *)g translationInView:sup];
    if (hypot(way.x, way.y) <= kMSBDTileAwayBy) return NO;   // (a nudge beside an edge is no drag to it, nor out of a tile)
    NSString *name = MSBDTileNameAt(p, (MSBDTileDesk){ .width = desk.width, .height = desk.height, .top = CGRectGetMinY(a), .bottom = CGRectGetMaxY(a), .bar = CGRectGetMinY(a) > 6.0 ? CGRectGetMinY(a) : 0.0 });
    NSArray<NSValue *> *tile = objc_getAssociatedObject(w, &kDWTileKey);
    BOOL wasIn = tile && MSBDWinNear(before, tile[1].CGRectValue);   // (it was dragged out of a tile)
    CGRect to = CGRectNull;
    if (name) {
        to = DWClamp(DMLayoutFrameInArea(name, a, desk), w.minSize);
        objc_setAssociatedObject(w, &kDWTileKey, @[wasIn ? tile[0] : [NSValue valueWithCGRect:before], [NSValue valueWithCGRect:to]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (wasIn) {
        CGRect was = tile[0].CGRectValue; double x = w.frame.origin.x;
        MSBDTileAway(w.frame.origin.x, w.frame.size.width, p.x, was.size.width, &x);
        objc_setAssociatedObject(w, &kDWTileKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        to = DWClamp(CGRectMake(round(x), w.frame.origin.y, was.size.width, was.size.height), w.minSize);
    } else return NO;
    w.restoreFrame = CGRectNull; w.layoutName = nil;
    MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionBeginFromCurrentState, ^{ w.frame = to; }, nil);
    DMLog([NSString stringWithFormat:@"[tile] %@ on the display: %@ %@", w.title ?: @"our window", name ?: @"out of its tile, its size from before,", NSStringFromCGRect(to)]);
    return YES;
}
MSBD_INTERNAL void MSBDDisplayWinActivate(UIView *holder) { DMNativeWindow *w = DWIn(holder); if (w) DWSetActive(w); }
// A secondary click of the display's cursor in a Finder window there: the menu a secondary click opens in it on the iPad -- an item's, the folder's,
// a drive's in the sidebar -- (-dm_secondaryClickIn:at:), which opens on that display. Other windows have none.
static __weak UIView *gDWSecondaryIn;   // (the list that click is in: DMNativeTakeSecondaryPress answers for it, once)
static BOOL MSBDDisplayWinSecondary(UIView *in) { if (!in || in != gDWSecondaryIn) return NO; gDWSecondaryIn = nil; return YES; }
MSBD_INTERNAL void MSBDDisplayWinMenu(UIView *hit, CGPoint windowPoint) {
    DMNativeWindow *w = nil; UIView *list = nil;
    for (UIView *v = hit; v; v = v.superview) {
        if (!list && ([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UICollectionView class]])) list = v;
        if ([v isKindOfClass:[DMNativeWindow class]]) { w = (DMNativeWindow *)v; break; }
    }
    if (list && DWIs(w) && [list.superview isKindOfClass:DMArchiveView.class]) { [(DMArchiveView *)list.superview dm_secondaryAt:[list convertPoint:windowPoint fromView:nil]]; return; }   // (Quick Look's list of what is in an archive)
    if (!list || !DWIs(w) || ![w isKindOfClass:[DMFinderWindow class]]) return;
    gDWSecondaryIn = list;
    ((void (*)(id, SEL, UIView *, CGPoint))objc_msgSend)(w, @selector(dm_secondaryClickIn:at:), list, [list convertPoint:windowPoint fromView:nil]);
    gDWSecondaryIn = nil;
}
MSBD_INTERNAL void MSBDDisplayWinStepBack(NSString *why) {   // (something else on the display is its active thing, or the pointer left it)
    if (!gDWActive) return;
    DMLog([NSString stringWithFormat:@"[native] on the display: %@", why]);
    DWSetActive(nil);
}
static void DWDragCut(NSString *why);   // (below)
MSBD_INTERNAL void MSBDDisplayWinsToIPad(NSString *why) {
    DWDragCut(why);
    if (!gDWList.count) { gDWActive = nil; return; }
    for (DMNativeWindow *w in [gDWList copy]) DWToIPad(w, why);
    gDWActive = nil;
    MSBDDeskKeys(NO);
}
MSBD_INTERNAL void MSBDDisplayWinsArea(void) {   // (the display's free area changed: every window keeps its title bar inside it)
    for (DMNativeWindow *w in gDWList ?: @[]) if (!w.hidden && !w.dm_wasMinimized) {
        CGRect f = DWClamp(w.frame, w.minSize);
        if (!CGRectEqualToRect(f, w.frame)) w.frame = f;
    }
}
// ---- dragging files on the display: Finder's own drag (its picture, its rules, its file work); what lies under it is asked of the display ----
static __weak DMFDrag *gDWDrag;   // (the drag that began in a window on the display)
// The display goes with a file on the finger: it is put back. Its window goes to the iPad, the press in it with it, and the let go was then taken for one
// over the iPad: into the folder, the app or the Trash that stood at the same numbers there (691).
static void DWDragCut(NSString *why) {
    DMFDrag *d = gDWDrag;
    gDWDrag = nil;
    if (!d || d.finished) return;
    DMLog([NSString stringWithFormat:@"[fdrag] on the display: put back (%@)", why]);
    DMFDFinish(d, NO);
}
static DMFinderWindow *DWFinderOf(UIView *hit) {
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMFinderWindow class]]) return (DWIs((DMNativeWindow *)v) && !v.hidden) ? (DMFinderWindow *)v : nil;
    return nil;
}
// DMFDTileHost: the picture of a drag out of a window on the display rides on that display, in front of its windows.
static UIView *MSBDDisplayDragHost(DMFDrag *d) {
    if (!d || !d.from || !DWIs((DMNativeWindow *)d.from)) return nil;
    UIView *h = MSBDDeskDragHolder();
    if (h) gDWDrag = d;
    return h;
}
// DMFinderDragMove, once the picture is at the cursor. YES: the drag is the display's -- a Finder window there, or its desktop, takes it; over
// anything else there (an app's window, the bar, the Dock) it shows that nothing does.
static BOOL MSBDDisplayDragMove(DMFDrag *d, CGPoint sp, BOOL option) {
    if (!d || d != gDWDrag) return NO;
    UIView *hit = nil; int over = MSBDDeskDragOver(sp, &hit);
    DMFinderWindow *fw = over == 1 ? DWFinderOf(hit) : nil;
    NSString *dest = fw ? DMFDFolderIn(fw, sp) : over == 2 ? MSBDDisplayDesktopFolderAt(sp, NULL) : nil;
    if (dest.length) DMFDCheckDest(d, dest, option);
    else { d.checkedDest = nil; DMFDBadge(d, 0); }
    return YES;
}
// DMFinderDragEnd. YES: the drag was the display's.
static BOOL MSBDDisplayDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option) {
    if (!d || d != gDWDrag) return NO;
    gDWDrag = nil;
    d.option = option;   // (asked before the iPad's own end sets it)
    if (!drop) { DMFDFinish(d, NO); return YES; }
    UIView *hit = nil; int over = MSBDDeskDragOver(sp, &hit);
    DMFinderWindow *fw = over == 1 ? DWFinderOf(hit) : nil;
    if (fw) { DMFDDropInto(d, DMFDFolderIn(fw, sp), fw, @"a Finder folder on the display"); return YES; }
    if (over == 2 && MSBDDisplayDesktopTakeDrop(d, sp)) return YES;
    DMLog(@"[finder] drop on the display: nothing takes it there");
    DMFDFinish(d, NO);
    return YES;
}
// Icons of the display's desktop let go over a Finder window there (statusbar/MSBDDesktopDisplay.h): into the folder under the cursor, by the same
// rules as any drop into a Finder folder. NO: no Finder window of ours there (the icons stay the desktop's).
MSBD_INTERNAL BOOL MSBDDisplayWinTakeItems(NSArray *items, CGPoint screenPoint, BOOL option) {
    UIView *hit = nil;
    if (!items.count || MSBDDeskDragOver(screenPoint, &hit) != 1) return NO;
    DMFinderWindow *fw = DWFinderOf(hit);
    if (!fw) return NO;
    DMFDrag *d = [DMFDrag new];
    d.items = items; d.from = DMFinderOps(); d.option = option; d.proposal = -1; d.trashKind = -1;
    DMFDDropInto(d, DMFDFolderIn(fw, screenPoint), fw, @"a Finder folder on the display, from its desktop");
    return YES;
}
// The same onto a folder's icon on that desktop (its caller has looked: a plain folder, nothing over it).
MSBD_INTERNAL void MSBDDisplayDropOntoFolder(NSArray *items, NSString *folder, BOOL option) {
    DMFDrag *d = [DMFDrag new];
    d.items = items; d.from = DMFinderOps(); d.option = option; d.proposal = -1; d.trashKind = -1;
    DMFDDropInto(d, folder, DMFinderOps(), @"a folder on the display's desktop, from that desktop");
}
// The field or text of that window that has the typing.
static UIResponder<UIKeyInput> *DWTyping(DMNativeWindow *w) {
    UIWindow *host = w.window; UIResponder *fr = nil;
    @try { fr = host ? [host valueForKey:@"firstResponder"] : nil; } @catch (id e) { fr = nil; }
    if ([fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w] && [fr conformsToProtocol:@protocol(UIKeyInput)]) return (UIResponder<UIKeyInput> *)fr;
    return nil;
}
// Is anything typed into it: a field, or a text that can be changed. ROOT CAUSE of a PDF in Quick Look that let the arrows and Space do nothing: PDFKit's
// page is a key input too and becomes the first responder as it is shown, and every plain key went to it as typing.
static BOOL DWTypes(UIResponder *r) { return [r isKindOfClass:[UITextField class]] || ([r isKindOfClass:[UITextView class]] && ((UITextView *)r).editable); }
MSBD_INTERNAL UIView<UITextInput> *MSBDDisplayWinField(void) {
    DMNativeWindow *w = gDWActive;
    UIResponder<UIKeyInput> *f = w && !w.hidden && DWIs(w) ? DWTyping(w) : nil;
    return DWTypes(f) ? (UIView<UITextInput> *)f : nil;
}
// A key of the hardware keyboard while the display's cursor is on the display and a window of ours is its active one. YES: it was that window's.
// Typing goes into the field or text that has it, as UIKit's own typing would put it (its insert and delete); everything else is the window's own
// keys (-dm_handleKey:), else the keys every window has.
MSBD_INTERNAL BOOL MSBDDisplayWinKey(long code, long mods, BOOL down, NSString *typed, NSString *plain) {
    static long handledDown = -1;
    DMNativeWindow *w = gDWActive;
    if (!w || w.hidden || !DWIs(w)) return NO;
    if (!down) { BOOL was = handledDown == code; if (was) handledDown = -1; return was; }
    BOOL command = (mods & (UIKeyModifierCommand | UIKeyModifierControl)) != 0;
    BOOL printable = typed.length && [typed characterAtIndex:0] >= 32 && [typed characterAtIndex:0] != 127 && ![typed hasPrefix:@"UIKeyInput"];
    UIResponder<UIKeyInput> *field = DWTyping(w);
    if (field && DWTypes(field) && !command && code != 41) {   // (Esc is the window's: it ends a rename, a search, a sheet)
        handledDown = code;
        id<UITextInput> ti = [field conformsToProtocol:@protocol(UITextInput)] ? (id<UITextInput>)field : nil;
        if (code == 42) { [field deleteBackward]; return YES; }
        if (code == 76 && ti) {   // forward Delete: what is selected, else the character after the caret
            UITextRange *r = ti.selectedTextRange;
            UITextPosition *p = r.empty ? [ti positionFromPosition:r.end offset:1] : nil;
            UITextRange *after = p ? [ti.tokenizer rangeEnclosingPosition:r.end withGranularity:UITextGranularityCharacter inDirection:UITextStorageDirectionForward] ?: [ti textRangeFromPosition:r.end toPosition:p] : nil;
            if (after) ti.selectedTextRange = [ti textRangeFromPosition:r.end toPosition:after.end];
            if (after || (r && !r.empty)) [field deleteBackward];
            return YES;
        }
        if (code == 40 || code == 88) {
            if (![field isKindOfClass:[UITextField class]]) { [field insertText:@"\n"]; return YES; }
            UITextField *tf = (UITextField *)field; id<UITextFieldDelegate> d = tf.delegate;
            if ([d respondsToSelector:@selector(textFieldShouldReturn:)]) [d textFieldShouldReturn:tf];
            return YES;
        }
        if ((code == 79 || code == 80) && ti) {   // Right / Left: the caret
            UITextRange *r = ti.selectedTextRange;
            UITextPosition *p = r ? [ti positionFromPosition:(code == 80 ? r.start : r.end) offset:(r.empty ? (code == 80 ? -1 : 1) : 0)] : nil;
            if (p) ti.selectedTextRange = [ti textRangeFromPosition:p toPosition:p];
            return YES;
        }
        if ((code == 81 || code == 82) && [field isKindOfClass:[UITextField class]]) { handledDown = -1; goto window; }   // (Down / Up from a field: the window's list)
        if (printable) [field insertText:typed];
        return YES;
    }
    if (field && (mods & UIKeyModifierCommand) && !(mods & (UIKeyModifierControl | UIKeyModifierAlternate))) {   // (the text's own Command keys)
        long at = MSBDCommandKey(code, plain.UTF8String);   // (the letter the layout types there, 770)
        SEL act = at == 4 ? @selector(selectAll:) : at == 6 ? @selector(copy:) : at == 27 ? @selector(cut:) : at == 25 ? @selector(paste:) : NULL;
        if (act && [field canPerformAction:act withSender:nil]) {
            handledDown = code;
            ((void (*)(id, SEL, id))objc_msgSend)(field, act, nil);
            return YES;
        }
    }
window:;
    DMDisplayKey *key = [DMDisplayKey new];
    key.keyCode = code; key.modifierFlags = mods; key.characters = typed ?: @""; key.charactersIgnoringModifiers = plain ?: typed ?: @"";
    BOOL own = [w respondsToSelector:@selector(dm_handleKey:)];
    BOOL done = own ? ((BOOL (*)(id, SEL, id))objc_msgSend)(w, @selector(dm_handleKey:), key) : DMNativeWindowKeys(w, (UIKey *)(id)key);
    if (done) DMLog([NSString stringWithFormat:@"[native] on the display: key 0x%02lx (modifiers 0x%lx) handled by %@", code, mods, NSStringFromClass([w class])]);
    if (done || !command) handledDown = code;
    return done || !command;   // (a plain key the active window has no use for goes nowhere else, as on a Mac)
}
MSBD_INTERNAL BOOL MSBDDisplayKeyEvent(id event, BOOL windows, CFTimeInterval *askedAt) {   // (DisplayDesk.h: UIKit's own key event, as SpringBoard's -handleKeyUIEvent: gets it)
    SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mi = NSSelectorFromString(@"_modifiedInput"), ui = NSSelectorFromString(@"_unmodifiedInput"), mf = NSSelectorFromString(@"_modifierFlags");
    if (![event respondsToSelector:kc] || ![event respondsToSelector:dn]) return NO;
    long code = ((long (*)(id, SEL))objc_msgSend)(event, kc); BOOL down = ((BOOL (*)(id, SEL))objc_msgSend)(event, dn);
    long mods = [event respondsToSelector:mf] ? ((long (*)(id, SEL))objc_msgSend)(event, mf) : 0;
    id typed = [event respondsToSelector:mi] ? ((id (*)(id, SEL))objc_msgSend)(event, mi) : nil, plain = [event respondsToSelector:ui] ? ((id (*)(id, SEL))objc_msgSend)(event, ui) : nil;
    if (![typed isKindOfClass:[NSString class]]) typed = nil;
    if (![plain isKindOfClass:[NSString class]]) plain = nil;
    CFTimeInterval was = *askedAt;
    if (down) *askedAt = CACurrentMediaTime();   // (a window this key opens -- Quick Look, a folder, Get Info -- opens there)
    if (windows ? MSBDDisplayWinKey(code, mods, down, typed, plain) : MSBDDisplayDesktopKey(code, mods, down, typed)) return YES;
    *askedAt = was;   // (not theirs: it asked for nothing there)
    return NO;
}
#if DEBUG
MSBD_INTERNAL void MSBDDisplayWinDebug(BOOL close) {   // (desk_display:windows / closewins: what is there, for the device rows; a window's title is its folder's or its file's name -- never printed)
    if (close) {   // (the test's own windows: the ones on the display and the ones that came over from it)
        NSMutableArray<DMNativeWindow *> *all = [NSMutableArray arrayWithArray:gDWList ?: @[]];
        for (DMNativeWindow *w in gDWCameOver.allObjects) if (![all containsObject:w] && w.superview) [all addObject:w];
        for (DMNativeWindow *w in all) [w close];
        DMLog([NSString stringWithFormat:@"[native] test display windows: %lu closed", (unsigned long)all.count]);
        return;
    }
    DMLog([NSString stringWithFormat:@"[native] test display windows: %lu, active %@, scope %d", (unsigned long)gDWList.count, gDWActive ? NSStringFromClass([gDWActive class]) : @"none", gDWScope]);
    for (DMNativeWindow *w in gDWList ?: @[]) {
        UIView *h = DWHolder(w); CGFloat k = h ? h.transform.a : 1;
        DMLog([NSString stringWithFormat:@"[native] test display window %@: frame %@ pt (x %.0f..%.0f, y %.0f..%.0f px), hidden %d, put away %d, typing %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame),
               CGRectGetMinX(w.frame) * k, CGRectGetMaxX(w.frame) * k, CGRectGetMinY(w.frame) * k, CGRectGetMaxY(w.frame) * k, w.hidden, w.dm_wasMinimized, DWTyping(w) ? NSStringFromClass([DWTyping(w) class]) : @"none"]);
    }
}
#endif
