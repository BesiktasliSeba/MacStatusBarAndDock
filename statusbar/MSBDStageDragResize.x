// MSBDStageDragResize.x -- the Stage Manager module (M08), one of its unit files: title bars and traffic lights on Apple's window cards, drag to move
// (past the edges too), touches on the Dock and full-screen windows, resize edges, corners and anchor. Moved out of MSBDStageManager.x unchanged
// after 1.8.9.9 (behaviour as in 1.8.9.9); what the module's files share is in MSBDStageManagerInternal.h.
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#define MSBD_STAGE_MODULE_TU 1
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <stdarg.h>
#import <unistd.h>
#import <dlfcn.h>
#include <ptrauth.h>
#import <mach/mach.h>
#include <mach/mach_time.h>
#import <pthread.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <sys/time.h>
#import <notify.h>
#include <os/lock.h>
#import <CoreText/CoreText.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
// (1.9.0.0 split) kept out of line, as the one-file build (published 1.8.9.9) had them: in this file the compiler would build them
// into their one caller, and a crash in their code would then turn off the caller's switch instead of their own (tools/crashmap-rules.txt)
static BOOL DMSMKeySetRemove(NSMutableSet<NSString *> *set, NSString *key) __attribute__((noinline));   // (statusbar/SMWindowKey.h; alone here in -[DMSMTitleBar dm_pan:])
static inline BOOL MSBDGuidedAccessActive(void) __attribute__((noinline));   // (common/GuidedAccess.h; alone here in DMSMActivateOnTouch)
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#include "../common/MacResizeCursor.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/BarAutoHide.h"
#include "../common/HookList.h"
#include "../common/Diag.h"
#include "../common/TapRule.h"
#include "SMWindowKey.h"
#include "SMOneFullScreen.h"   // (1.8.9.6: one full-screen window per stage, and which is the stage's -- Mac test tools/test-smonefull.sh)
#include "WindowMinSize.h"
#include "TitleBarRule.h"
#include "WindowSnap.h"
#include "FitPlan.h"
#include "SBLaunchRule.h"
#include "KeyboardDock.h"
#include "TurnPlace.h"
#import "MSBDCoreInternal.h"
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#import "MSBDCrashReporter.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#import "MSBDTilePlace.h"
#pragma clang diagnostic pop
#import "MSBDStageManager.h"

#ifndef MSBD_WELCOME_PENDING
#define MSBD_WELCOME_PENDING "/var/jb/var/lib/macstatusbaranddock/welcome-pending"
#endif
#ifndef kMSBDKeyboardSMDockLevel
#define kMSBDKeyboardSMDockLevel 5.5
#endif

@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBIconView : UIView
@end
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (long long)interfaceOrientation;
@end
@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
@end
#if DEBUG
@interface DMBlockLink : NSObject
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
#endif
#import "MSBDStageManagerInternal.h"
// (forward declarations StatusBar.x had for the code below)
MSBD_STAGE_MODULE_SHARED void DMSMChrome(UIView *card);
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowBundles(void);   // (Stage Manager engine: the apps whose windows are on screen, below)
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowKeys(void);      // (... and those windows themselves, one key each)
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardFor(NSString *key);
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardOfView(UIView *v);   // (below, with the title bars: the window card a view is in)
static void DMSMLogCorners(void);
static BOOL DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at);   // (a title-bar drop: where it snaps -- the snapcheck trigger)
static BOOL DMSMPointerOnResizeEdge(UIView *card);   // (SMResizeEdges.h: the pointer marks a resize band of that window)
MSBD_STAGE_MODULE_SHARED SBAppSwitcherPageView *DMSMPageViewOf(UIView *card);   // (a Stage Manager window's page; declared here for every build -- the one further down is debug only)
MSBD_STAGE_MODULE_SHARED void DMSMBringToFront(NSString *key);
MSBD_STAGE_MODULE_SHARED void DMSMActivateOnTouch(UIEvent *event);
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardBundle(UIView *card);
static NSArray<NSString *> *DMSMWindowKeysOn(UIScreen *screen);
static void DMSMBarsForEnvironment(long long mode);   // (below, with the title bars)
static BOOL DMSMScreenInSwitcher(UIScreen *screen);   // (below, with the title bars: that screen's App Switcher is up)
static BOOL DMSMCardGoesHome(UIView *card);           // (below, with the title bars: its display's switcher goes Home, or is there)
static BOOL DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit);   // (with our Stage Manager title bar, below)
static void DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated);   // (our Stage Manager engine's title bars, as step 2 below: after DMSMChrome)
void DMSMRefreshBars(void);
void DMSMRefreshBars(void);
MSBD_STAGE_MODULE_SHARED void DMWindowedGripsFollow(void);   // (every engine's resize grips in the colour their inputs give now -- with the Stage Manager engine's grips, below)

// ---- a window let go partly past the screen's edges stays there (1.8.8.3, GitHub #19: as Zetsu's and MilkyWay4's; the rule: SMPastEdge.h) ----------
// The drop records it (DMSMPastEdgeDropped; Stage Manager's own window drag too, 1.8.9: DMSMAppleDragNote): its centre and size in points, on a screen of
// that size, where Stage Manager will lay it out. Our requests
// (DMSMAttrsFitScreen) and Stage Manager's layout passes (16: DMSMPastEdgeBefore16 / After16 around its stage-area constraint; 17 and 18: DMSM17PassEnd)
// keep a window standing at a recorded place there instead of fitting it inside the desktop; any other place is fitted as before. By the place, not
// the window's key: the passes hand over places and sizes (iPadOS 17's auto-layout items name their window only through a display item, read for
// Stage Manager's own drag alone: DMSMAppleDragPass17). The drag's own move holds only its top under the menu bar (DMSMPastEdgeDragKept), as
// every engine's drag; a resize by hand takes the record along (DMSMPastEdgeResizeBegan), as the other engines' resizes leave a window where it is.
// Memory only (a respring's windows come back inside, as the other engines' restore fits them); the iPad's other shape's records go after a turn (every
// engine's turn fits every window inside); at most 16, those of windows no longer in any stage dropped at each new record.
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gSMPastEdge;   // (window key -> @[centre, size, screen size], points)
static NSMutableArray<NSString *> *gSMPastEdgeOrder;   // (the keys, oldest first)
// A resize by hand of a recorded window (DMSMPastEdgeResizeBegan): its key, its card as the resize began (the record's place and size), the sides the
// resize drags (SMPastEdge.h kDMSMPastEdgeLeft ...); until the next drag of a title bar or the next resize. One noted per resize in the log.
static NSString *gSMPastEdgeResizeKey; static CGRect gSMPastEdgeResizeFrom; static unsigned gSMPastEdgeResizeSides; static BOOL gSMPastEdgeResizeTold;
// 1.8.9 (GitHub #20): a window is known by the size Stage Manager lays it out at (SMPastEdge.h DMSMPastEdgeLaidOut) -- in the record and in every
// lookup, where our requests and a window's way back read the size its attributes ask: never smaller than the first width and height of the size grid
// its screen's windows are laid out on, as the grid's rounding makes it. Before, the record kept the size asked, and a window asked smaller than the
// grid's first sizes (App Window Sizes' Small in landscape on a native iPadOS 16 iPad, whose heights start at 480 by our reading of 17.6.1, SMPastEdge.h)
// was never found by the layout passes, which see it laid out bigger: let go past an edge, it was fitted inside at once. Each container size's first sizes, as the gridWidths /
// gridHeights hooks hand the lists over (DMSMPastEdgeGridNote); none read yet for a screen: the size as asked, as before.
static NSMutableDictionary<NSString *, NSValue *> *gSMGridFirstBySize;   // (container size -> @(CGSize): the lists' first width and height, points)
static CGSize DMSMPastEdgeGridFirst(CGSize scr) {
    NSValue *v = gSMGridFirstBySize[NSStringFromCGSize(scr)];
    return v ? v.CGSizeValue : CGSizeZero;
}
static CGSize DMSMPastEdgeLaid(CGSize s, CGSize scr) {
    return DMSMPastEdgeLaidOut(s, DMSMPastEdgeGridFirst(scr));
}
// A size list handed over for a container (axis 0 the widths, 1 the heights): its first entry noted when it changes. A list of anything but numbers,
// or a first size not a sane number, notes nothing (that axis then keeps what it had, 0 at the start).
MSBD_STAGE_MODULE_SHARED void DMSMPastEdgeGridNote(CGSize container, int axis, id list) {
    if ((axis != 0 && axis != 1) || !(container.width >= 1.0) || !(container.height >= 1.0) || ![list isKindOfClass:[NSArray class]]) return;
    id f = [(NSArray *)list firstObject];
    double v = [f isKindOfClass:[NSNumber class]] ? [f doubleValue] : NAN;
    if (!isfinite(v) || v < 1.0 || v > 20000.0) return;
    NSString *k = NSStringFromCGSize(container);   // (as the minimum width's note in -gridWidths makes one per call: a few per layout pass)
    CGSize was = [gSMGridFirstBySize[k] CGSizeValue], now = was;
    if (axis == 0) now.width = v; else now.height = v;
    if (fabs(now.width - was.width) < 0.01 && fabs(now.height - was.height) < 0.01 && gSMGridFirstBySize[k]) return;
    if (!gSMGridFirstBySize) gSMGridFirstBySize = [NSMutableDictionary dictionary];
    gSMGridFirstBySize[k] = [NSValue valueWithCGSize:now];
}
// That screen's Dock stands at its bottom (a TV's always; the iPad's unless Settings > Dock > Position puts it at a side in landscape): windows may go past.
static BOOL DMSMPastEdgeAllowedOn(CGSize scr) {
    CGSize main = [UIScreen mainScreen].bounds.size;
    BOOL ipad = CGSizeEqualToSize(scr, main) || CGSizeEqualToSize(scr, CGSizeMake(main.height, main.width));
    return !ipad || DMDockSideNow(scr) == MSBDDockBottom;
}
static void DMSMPastEdgeRemove(NSString *key) {
    if (!key) return;
    [gSMPastEdge removeObjectForKey:key];
    [gSMPastEdgeOrder removeObject:key];
    if ([gSMPastEdgeResizeKey isEqualToString:key]) gSMPastEdgeResizeKey = nil;
}
// A window at this centre and size, on a screen of this size, stands where the user let it go past an edge -- or it is the window a resize by hand
// began on there, at its new size (its sides not dragged where they were, SMPastEdge.h DMSMPastEdgeResized): its record follows it to this place and
// size, so it stays where it is, as on the other engines. (Also drops the iPad's other shape's records: the iPad turned since.)
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeHeld(CGPoint c, CGSize s, CGSize scr) {
    if (!gSMPastEdge.count || !DMSMFree()) return NO;
    s = DMSMPastEdgeLaid(s, scr);   // (1.8.9: as Stage Manager lays it out, as the record has it)
    CGSize main = [UIScreen mainScreen].bounds.size;
    BOOL hit = NO; NSMutableArray<NSString *> *turned = nil;
    for (NSString *k in gSMPastEdge) {
        NSArray<NSValue *> *r = gSMPastEdge[k];
        if (r.count != 3) continue;
        CGSize rscr = r[2].CGSizeValue;
        if (DMSMPastEdgeTurnedAway(rscr, main)) { if (!turned) turned = [NSMutableArray array]; [turned addObject:k]; continue; }
        if (DMSMPastEdgeSame(c, s, scr, r[0].CGPointValue, r[1].CGSizeValue, rscr)) hit = YES;
    }
    NSMutableArray<NSString *> *names = turned.count ? [NSMutableArray array] : nil;
    for (NSString *k in turned) { [names addObject:DMSMKeyText(k)]; DMSMPastEdgeRemove(k); }
    if (turned.count) DMLog([NSString stringWithFormat:@"[smpast] the iPad turned: %lu window(s) let go past an edge are fitted into the desktop as every window (%@)", (unsigned long)turned.count, [names componentsJoinedByString:@", "]]);
    NSArray<NSValue *> *rr = gSMPastEdgeResizeKey ? gSMPastEdge[gSMPastEdgeResizeKey] : nil;
    CGSize rrs = rr.count == 3 ? rr[2].CGSizeValue : CGSizeZero;   // (the followed window's screen: only a window on a screen of that size)
    if (!hit && rr.count == 3 && fabs(scr.width - rrs.width) < 0.5 && fabs(scr.height - rrs.height) < 0.5 && DMSMPastEdgeResized(c, s, gSMPastEdgeResizeFrom, gSMPastEdgeResizeSides)) {
        hit = YES;
        if (!DMSMPastEdgeSame(c, s, scr, rr[0].CGPointValue, rr[1].CGSizeValue, rr[2].CGSizeValue)) {
            gSMPastEdge[gSMPastEdgeResizeKey] = @[[NSValue valueWithCGPoint:c], [NSValue valueWithCGSize:s], rr[2]];
            DM_FEATURE_MARK("sm-past-edge-resized");
            if (!gSMPastEdgeResizeTold) {
                gSMPastEdgeResizeTold = YES;
                DMLog([NSString stringWithFormat:@"[smpast] %@ resized by hand past the screen's edge: it stays where it is (centre %@, size %@)", DMSMKeyText(gSMPastEdgeResizeKey), NSStringFromCGPoint(c), NSStringFromCGSize(s)]);
            }
        }
    }
    return hit && DMSMPastEdgeAllowedOn(scr);
}
// A resize by hand begins (SMResizeAnchor.h's gesture hook, 16 and 17 / 18): the card as it began (start, in its screen's points) and the sides it drags
// (SMPastEdge.h kDMSMPastEdgeLeft ...). A recorded window's card there (one, every side within 3 pt) is followed: its record goes along with its new size
// (DMSMPastEdgeHeld). Any other resize ends a follow.
static void DMSMPastEdgeResizeBegan(unsigned dragged, CGRect start) {
    gSMPastEdgeResizeKey = nil; gSMPastEdgeResizeTold = NO;
    if (!gSMPastEdge.count || !DMSMFree()) return;
    if (!dragged || !DMSMPastEdgeFiniteRect(start)) {   // (the resize's edge or its card not read: nothing followed)
        static int told = 0;
        if (told < 3) { told++; DMLog(@"[smpast] a resize began whose edge or card could not be read: a window past an edge resized now is fitted inside"); }
        return;
    }
    NSString *hit = nil; int n = 0;
    for (NSString *k in gSMPastEdge) {
        NSArray<NSValue *> *r = gSMPastEdge[k];
        if (r.count == 3 && DMSMPastEdgeSameCard(start, r[0].CGPointValue, r[1].CGSizeValue)) { hit = k; n++; }
    }
    if (n > 1) DMLog([NSString stringWithFormat:@"[smpast] a resize began on %@, where %d windows past an edge were let go: not followed", NSStringFromCGRect(start), n]);
    if (n != 1) return;   // (none, or two alike: not followed -- its new size then matches no record, and it is fitted inside as before)
    NSArray<NSValue *> *r = gSMPastEdge[hit];
    CGPoint c = r[0].CGPointValue; CGSize z = r[1].CGSizeValue;
    gSMPastEdgeResizeKey = hit; gSMPastEdgeResizeSides = dragged;
    gSMPastEdgeResizeFrom = CGRectMake(c.x - z.width / 2.0, c.y - z.height / 2.0, z.width, z.height);
    DM_FEATURE_MARK("sm-past-edge-resize");
}
// Our request for a recorded window (DMSMAttrsFitScreen): its centre *cp kept by the rule in the desktop u as it is now: its top under the desktop's top
// (a taller menu bar since: moved down only as far as that, and the record follows it); nothing else -- a Dock grown since may cover its title bar, as
// with the other engines. YES when it moved.
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeKeepIn(CGPoint *cp, CGSize pts, CGSize scr, CGRect u) {
    if (!cp) return NO;
    pts = DMSMPastEdgeLaid(pts, scr);   // (1.8.9: its top as Stage Manager lays it out -- a window raised to the grid's first height reaches higher -- and the record's size)
    CGPoint k = DMSMPastEdgeCardCenter(*cp, pts, u, kSMBarH);
    DM_FEATURE_MARK("sm-past-edge-kept");
    if (fabs(k.x - cp->x) < 0.5 && fabs(k.y - cp->y) < 0.5) return NO;
    for (NSString *key in [gSMPastEdge allKeys]) {
        NSArray<NSValue *> *r = gSMPastEdge[key];
        if (r.count == 3 && DMSMPastEdgeSame(*cp, pts, scr, r[0].CGPointValue, r[1].CGSizeValue, r[2].CGSizeValue))
            gSMPastEdge[key] = @[[NSValue valueWithCGPoint:k], r[1], r[2]];
    }
    DMLog([NSString stringWithFormat:@"[smpast] a window past an edge at %@ kept to the desktop as it is now (%@): %@", NSStringFromCGPoint(*cp), NSStringFromCGRect(u), NSStringFromCGPoint(k)]);
    *cp = k;
    return YES;
}
// A window moved by the menu bar hiding itself or coming back (1.8.8.4, DMAutoHideSMRetop: the whole window `was` -> `now`, on the screen of size scr):
// a record of it at `was` follows it, so it stays past the edge at its new top.
MSBD_STAGE_MODULE_SHARED void DMSMPastEdgeMoved(CGRect was, CGRect now, CGSize scr) {
    if (!gSMPastEdge.count || was.size.height <= kSMBarH || now.size.height <= kSMBarH) return;
    CGPoint c0 = CGPointMake(CGRectGetMidX(was), CGRectGetMinY(was) + kSMBarH + (was.size.height - kSMBarH) / 2.0);
    CGPoint c1 = CGPointMake(CGRectGetMidX(now), CGRectGetMinY(now) + kSMBarH + (now.size.height - kSMBarH) / 2.0);
    CGSize s0 = DMSMPastEdgeLaid(CGSizeMake(was.size.width, was.size.height - kSMBarH), scr), s1 = DMSMPastEdgeLaid(CGSizeMake(now.size.width, now.size.height - kSMBarH), scr);   // (1.8.9: as laid out)
    for (NSString *key in [gSMPastEdge allKeys]) {
        NSArray<NSValue *> *r = gSMPastEdge[key];
        if (r.count != 3 || !DMSMPastEdgeSame(c0, s0, scr, r[0].CGPointValue, r[1].CGSizeValue, r[2].CGSizeValue)) continue;
        gSMPastEdge[key] = @[[NSValue valueWithCGPoint:c1], [NSValue valueWithCGSize:s1], r[2]];
        DMLog([NSString stringWithFormat:@"[smpast] %@ past an edge moved with the menu bar's room: kept there (centre %@)", DMSMKeyText(key), NSStringFromCGPoint(c1)]);
    }
}
// The desktop of the screen s of this size as our requests read it (DMSMUsableAreaForIdentity: under its menu bar, down to its Dock's line), for the
// drag's hold and the layout passes' keep. CGRectNull when the desktop read is not that screen's: a TV whose display is not read is never held to the
// iPad's desktop.
static CGRect DMSMPastEdgeDeskOn(UIScreen *s, CGSize size) {
    if (!s || !CGSizeEqualToSize(s.bounds.size, size)) return CGRectNull;
    CGSize got = CGSizeZero;
    CGRect u = DMSMUsableAreaForIdentity(s == [UIScreen mainScreen] ? nil : DMSMIdentityOfScreen(s), &got);
    return CGSizeEqualToSize(got, size) ? u : CGRectNull;
}
// Stage Manager's layout passes (16: DMSMPastEdgeBefore16; 17 and 18: DMSM17PassEnd, handed this): YES for a window at a recorded place (or the window a
// resize by hand of one is changing), and in *keep the place it keeps -- by the rule against its screen's desktop as it is now, as our requests keep it
// (DMSMPastEdgeKeepIn): its top under the desktop's top, the record with it; a Dock grown since (Icon Size, fewer apps) moves nothing, as with the other
// engines.
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeHeldAt(CGPoint c, CGSize s, CGSize scr, CGPoint *keep) {
    if (!DMSMPastEdgeHeld(c, s, scr)) return NO;
    CGPoint k = c;
    CGRect u = DMSMPastEdgeDeskOn(DMSMScreenOfSize(scr), scr);
    if (DMSMPastEdgeFiniteRect(u)) (void)DMSMPastEdgeKeepIn(&k, s, scr, u);
    if (keep) *keep = k;
    return YES;
}
// The drag of a title bar: the desktop it is held in, read once at its start (the screen the card is on: the iPad's desktop, or the TV's). A drag also
// ends the follow of a resize by hand (DMSMPastEdgeResizeBegan).
static CGRect gSMPastEdgeDesk; static CGSize gSMPastEdgeScreen; static BOOL gSMPastEdgeStopped;
static void DMSMPastEdgeDragBegin(UIView *card) {
    UIScreen *scr = card.window.screen ?: [UIScreen mainScreen];
    gSMPastEdgeScreen = scr.bounds.size;
    gSMPastEdgeDesk = DMSMPastEdgeDeskOn(scr, gSMPastEdgeScreen);
    gSMPastEdgeStopped = NO;
    gSMPastEdgeResizeKey = nil;
}
// The drag's travel t (in the card's superview) held to the rule: the window as drawn there (our bar and the card, read with the drag's own transform,
// as the drop reads it) with its top under the menu bar, as Aerial's, Zetsu's and MilkyWay4's drags hold a title bar (DMTopLimit), and the travel
// that puts it there. Left, right and down the window follows the finger (the point it holds stays on the screen), with the Dock anywhere.
static CGPoint DMSMPastEdgeDragKept(UIView *card, CGPoint t) {
    UIView *sup = card.superview;
    UIScreen *scr = card.window.screen ?: [UIScreen mainScreen];
    if (!sup || !DMSMFree() || !isfinite(t.x) || !isfinite(t.y)) return t;
    if (!CGSizeEqualToSize(scr.bounds.size, gSMPastEdgeScreen) || !DMSMPastEdgeFiniteRect(gSMPastEdgeDesk)) DMSMPastEdgeDragBegin(card);   // (no start seen)
    if (!DMSMPastEdgeFiniteRect(gSMPastEdgeDesk)) return t;
    CGAffineTransform was = card.transform;
    card.transform = CGAffineTransformMakeTranslation(t.x, t.y);
    CGRect c = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
    card.transform = was;
    CGRect w = CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH);
    CGRect k = DMSMPastEdgeKeep(w, gSMPastEdgeDesk);
    if (fabs(k.origin.x - w.origin.x) < 0.01 && fabs(k.origin.y - w.origin.y) < 0.01) return t;
    CGPoint a = [sup convertPoint:w.origin fromCoordinateSpace:scr.coordinateSpace], b = [sup convertPoint:k.origin fromCoordinateSpace:scr.coordinateSpace];
    if (!gSMPastEdgeStopped) {
        gSMPastEdgeStopped = YES;
        DM_FEATURE_MARK("sm-past-edge-limit");
        DMLog([NSString stringWithFormat:@"[smpast] the drag stops under the menu bar: the window %@ held at %@ (desktop %@)", NSStringFromCGRect(w), NSStringFromCGRect(k), NSStringFromCGRect(gSMPastEdgeDesk)]);
    }
    return CGPointMake(t.x + (b.x - a.x), t.y + (b.y - a.y));
}
// A new record: the window `key` at this centre and size (as laid out), on a screen of size S. With `prune` the records of windows no longer in any stage
// go first (a window's key or its app's, as the stages name them; a stage not read whole: nothing taken for gone; not from inside a layout pass, which
// leaves them to the next drop); then the oldest past 16.
static void DMSMPastEdgeSet(NSString *key, CGPoint centre, CGSize size, CGSize S, BOOL prune) {
    if (!key.length) return;
    if (!gSMPastEdge) { gSMPastEdge = [NSMutableDictionary dictionary]; gSMPastEdgeOrder = [NSMutableArray array]; }
    DMSMPastEdgeRemove(key);
    NSSet<NSString *> *present = prune && gSMPastEdge.count ? DMSMWindowKeysIn(DMSMRecentStages()) : nil;   // (nil: a stage not read whole -- nothing taken for gone)
    for (NSString *k in [gSMPastEdgeOrder copy]) if (present && !DMSMKeysHold(present, k)) DMSMPastEdgeRemove(k);   // (a window's key or its app's: as the stages name them)
    while (gSMPastEdgeOrder.count >= 16) DMSMPastEdgeRemove(gSMPastEdgeOrder.firstObject);
    gSMPastEdge[key] = @[[NSValue valueWithCGPoint:centre], [NSValue valueWithCGSize:size], [NSValue valueWithCGSize:S]];
    [gSMPastEdgeOrder addObject:key];
}
// The drop (after its snap): the card where it ends on the screen (snapped: its middle at `at`, a share of the screen; else as dropped) and the place
// asked for (`at`, or `plain`: the dropped middle's share of the stage view). Past the screen's left, right or bottom edge: recorded where Stage
// Manager will lay it out -- the place asked for in the screen's points, the size its attributes give (as DMSMAttrsFitScreen reads it; else the
// card's) as Stage Manager lays it out (1.8.9, DMSMPastEdgeLaid: never under its size grid's first sizes). Any other drop takes the window's record away.
static void DMSMPastEdgeDropped(NSString *key, UIScreen *scn, CGRect droppedOnScreen, BOOL snapped, CGPoint at, CGPoint plain) {
    if (!key.length || !scn) return;
    CGSize S = scn.bounds.size;
    CGPoint asked = snapped ? at : plain;
    BOOL ok = DMSMFree() && isfinite(asked.x) && isfinite(asked.y) && S.width > 0 && S.height > 0 && DMSMPastEdgeFiniteRect(droppedOnScreen);
    CGRect card = droppedOnScreen;
    if (ok && snapped) card = CGRectMake(at.x * S.width - card.size.width / 2.0, at.y * S.height - card.size.height / 2.0, card.size.width, card.size.height);
    CGRect whole = CGRectMake(card.origin.x, card.origin.y - kSMBarH, card.size.width, card.size.height + kSMBarH);
    BOOL past = ok && DMSMPastEdgeAllowedOn(S) && DMSMPastEdgeOut(whole, CGRectMake(0, 0, S.width, S.height));
    BOOL had = gSMPastEdge[key] != nil;
    DMSMPastEdgeRemove(key);
    if (!past) {
        if (had) DMLog([NSString stringWithFormat:@"[smpast] %@ let go inside the screen at %@: no longer past an edge", DMSMKeyText(key), NSStringFromCGRect(whole)]);
        return;
    }
    CGSize size = card.size;
    id attrs = nil;
    DMSMAttributedSize sz;
    if (DMSMItemFor(DMSMStageOf(key), key, &attrs) && attrs && DMSMAttrAttributedSize(attrs, &sz)) {
        CGSize p = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, S);
        if (p.width > 0 && p.height > 0) size = p;
    }
    CGSize askedSize = size;
    size = DMSMPastEdgeLaid(size, S);   // (1.8.9, GitHub #20: the size the layout passes see; asked smaller than the grid's first sizes, it is laid out at them)
    BOOL raised = fabs(size.width - askedSize.width) >= 0.5 || fabs(size.height - askedSize.height) >= 0.5;
    if (raised) DM_FEATURE_MARK("sm-past-edge-laid-size");
    CGPoint centre = CGPointMake(asked.x * S.width, asked.y * S.height);
    DMSMPastEdgeSet(key, centre, size, S, YES);
    DM_FEATURE_MARK("sm-past-edge-drop");
    DMLog([NSString stringWithFormat:@"[smpast] %@ let go past the screen's edge at %@ (screen %@): it stays there (centre %@, size %@%@)", DMSMKeyText(key), NSStringFromCGRect(whole), NSStringFromCGSize(S), NSStringFromCGPoint(centre), NSStringFromCGSize(size),
           raised ? [NSString stringWithFormat:@", as Stage Manager lays it out: its attributes ask %@, under the size grid's first %@", NSStringFromCGSize(askedSize), NSStringFromCGSize(DMSMPastEdgeGridFirst(S))] : @""]);
}
// ---- Stage Manager's own window drag keeps a window past an edge too (1.8.9, B114) ---------------------------------------------------------------------
// Stage Manager's window drag (the system gesture of a window's top strip: on iPadOS 16 the band just under our title bar, the card's status bar's,
// some 22 pt; on 17 and 18 the window's top part, its toolbar too) moves a window as the finger goes. Its layout passes then fitted that window inside
// the stage area: let go past an edge -- or a window already there, moved on -- it jumped back inside at the let go (16.7.7: Tips at {656, 397} ->
// {512, 168}, Settings at x 485 -> 225; 17.5.1: Settings at x 806 -> 625, held at the edge for the whole drag), where our title bar's drag keeps it
// (1.8.8.3's rule, SMPastEdge.h). The window it drags is the one under the finger where the drag began (DMSMAppleDragBegins: the windows' own hit
// test, top window first; 16's passes name it themselves, their dragging item). While that drag's transaction runs, each layout pass hands that window's
// place as the finger has it -- before Stage Manager's own step -- to DMSMAppleDragNote: held by the rule (its top under the desktop's top; left, right
// and down as far as the finger takes it), past an edge it is recorded there as our drop records a window and the pass keeps it (16: DMSMPastEdgeBefore16
// / After16; 17 and 18: DMSM17PassEnd); inside the screen its record goes and it is fitted inside as before. Its snap and the behind-the-Dock mark stay
// our title bar's (Stage Manager's own drag never snapped or went behind the Dock with our engine, as before).
static NSString *gSMAppleDragKey;   // (the window Stage Manager's own drag took: DMSMAppleDragBegins; nil once that drag is over)
static CFTimeInterval gSMAppleDragToldAt; static BOOL gSMAppleDragPast;   // (its line: once a second while it holds a window past an edge)
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowDragLive(void) {   // (Stage Manager's own window drag's transaction is running: SMGestureHook.h's list of SpringBoard's transactions, not complete)
    static Class c; static SEL done; static BOOL looked;
    if (!looked) { looked = YES; c = objc_getClass("SBWindowDragGestureWorkspaceTransaction"); done = NSSelectorFromString(@"isComplete"); }
    if (!c || !gSMGestureTxs.count) return NO;
    for (id t in gSMGestureTxs.allObjects) {
        if (![t isKindOfClass:c]) continue;
        if (DMSMGTGetter(t, done, 'B') && ((BOOL (*)(id, SEL))objc_msgSend)(t, done)) continue;   // (complete: over, though not out of the list yet)
        return YES;
    }
    return NO;
}
// A pass's window under Stage Manager's own drag, its centre *c and size s (as laid out) on a screen of size scr: held by the rule; past an edge, recorded
// there and *c that place (YES); inside the screen, its record (if any) taken away and *c as it was (NO). A window as big as the screen (our full
// screen): nothing, as before.
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppleDragNote(NSString *key, CGPoint *c, CGSize s, CGSize scr) {
    if (!key.length || !c || !DMSMFree() || !isfinite(c->x) || !isfinite(c->y) || !(s.width > 0) || !(s.height > 0) || !(scr.width > 0) || !(scr.height > 0)) return NO;
    if (s.width >= scr.width - 1.0 && s.height >= scr.height - 1.0) return NO;   // (our full screen, as big as the container: never past an edge -- as 17's pass leaves it out, review)
    CGSize laid = DMSMPastEdgeLaid(s, scr);
    CGRect u = DMSMPastEdgeDeskOn(DMSMScreenOfSize(scr), scr);
    CGPoint k = DMSMPastEdgeFiniteRect(u) ? DMSMPastEdgeCardCenter(*c, laid, u, kSMBarH) : *c;   // (its top under the desktop's top, as the drag of a title bar holds it)
    CGRect whole = CGRectMake(k.x - laid.width / 2.0, k.y - laid.height / 2.0 - kSMBarH, laid.width, laid.height + kSMBarH);
    BOOL past = DMSMPastEdgeAllowedOn(scr) && DMSMPastEdgeOut(whole, CGRectMake(0, 0, scr.width, scr.height));
    NSArray<NSValue *> *r = gSMPastEdge[key];
    if (!past) {
        if (r) { DMSMPastEdgeRemove(key); DMLog([NSString stringWithFormat:@"[smpast] %@ in Stage Manager's own drag at %@: inside the screen, no longer past an edge", DMSMKeyText(key), NSStringFromCGRect(whole)]); }
        gSMAppleDragPast = NO;
        return NO;
    }
    NSArray<NSValue *> *now = @[[NSValue valueWithCGPoint:k], [NSValue valueWithCGSize:laid], [NSValue valueWithCGSize:scr]];
    if (r) gSMPastEdge[key] = now;   // (its record follows the finger: its place in the order kept)
    else DMSMPastEdgeSet(key, k, laid, scr, NO);   // (inside a layout pass: no stage read, the cap only)
    DM_FEATURE_MARK("sm-past-edge-apple-drag");
    CFTimeInterval t = CACurrentMediaTime();
    if (!gSMAppleDragPast || t - gSMAppleDragToldAt > 1.0) {
        gSMAppleDragToldAt = t;
        DMLog([NSString stringWithFormat:@"[smpast] %@ in Stage Manager's own drag past the screen's edge at %@ (screen %@): it stays where the finger has it (centre %@, size %@)%@", DMSMKeyText(key), NSStringFromCGRect(whole),
               NSStringFromCGSize(scr), NSStringFromCGPoint(k), NSStringFromCGSize(laid), fabs(k.y - c->y) >= 0.5 ? @", its top held under the menu bar" : @""]);
    }
    gSMAppleDragPast = YES;
    *c = k;
    return YES;
}
// Stage Manager's own drag begins (its begin question, Apple's answer yes: DMSMUnpinBegin), the finger down at p of that screen: the window under it --
// the windows' own hit test there, top window first (DMSMTouchTarget), as SpringBoard's touch went; its card's window -- is the drag's (none read: no
// window, the passes as before). A drag also ends the follow of a resize by hand, as our title bar's does (DMSMPastEdgeDragBegin).
static UIView *DMSMTouchTarget(UITouch *x, UIEvent *event, UIScreen *screen, CGPoint p);   // (below, with the touch that brings a window forward)
MSBD_STAGE_MODULE_SHARED void DMSMAppleDragBegins(CGPoint p, UIScreen *screen) {
    gSMAppleDragKey = nil; gSMAppleDragPast = NO;
    if (!DMSMFree() || !screen || !isfinite(p.x) || !isfinite(p.y)) return;
    UIView *card = DMSMCardOfView(DMSMTouchTarget(nil, nil, screen, p));
    gSMAppleDragKey = card ? DMSMCardKey(card) : nil;
    gSMPastEdgeResizeKey = nil;
}
// iPadOS 17 and 18 (DMSM17PassEnd's `dragged`): an auto-layout item is the window Stage Manager's own drag took -- its display item's key, read quietly
// (no display item there: no window is taken for it, the pass as before) -- and its place *p is noted as above.
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppleDragPass17(id item, CGPoint *p, CGSize z, CGSize container) {
    if (!gSMAppleDragKey) return NO;
    if (!DMSMWindowDragLive()) { gSMAppleDragKey = nil; return NO; }   // (that drag is over: its window is no longer taken for it)
    static SEL s; static BOOL told;
    if (!s) s = NSSelectorFromString(@"displayItem");
    Method m = item ? class_getInstanceMethod(object_getClass(item), s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigObj()]) {
        if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[smpast] Stage Manager's layout items name no window here (%@): its own drag fits a window inside as before", item ? NSStringFromClass(object_getClass(item)) : @"none"]); }
        return NO;
    }
    id di = ((id (*)(id, SEL))objc_msgSend)(item, s);
    NSString *k = di ? DMSMItemKey(di) : nil;
    return [k isEqualToString:gSMAppleDragKey] && DMSMAppleDragNote(k, p, z, container);
}
// ---- Stage Manager engine: our Mac window chrome on every window (title bar, traffic lights, drag to move) ----
// A Stage Manager window is a card (SBFluidSwitcherItemContainer) in SBMainSwitcherWindow. Our title bar is a plain view added to the card ABOVE its
// content (y -24), laid out when the card lays itself out (no timer); the stage keeps the room for it (_statusBarHeight). The card's own hit test
// is widened to the bar. Hidden when the window is full screen or scaled (the App Switcher).
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardBundle(UIView *card) {   // "card:<bundle id>:<scene id>"
    NSString *ident = card.accessibilityIdentifier;
    if (![ident hasPrefix:@"card:"]) return nil;
    NSArray *p = [ident componentsSeparatedByString:@":"];
    return p.count > 1 ? p[1] : nil;
}
// A window of the stage (map: its items' attributes) is in front: newer than every other window there (SMFrontRule.h MSBDSMNewestAlone -- a tie is
// not in front: iPadOS 16.3.1 can leave two windows at one interaction time, and the stage keeps their old order then). newest: the stage's newest
// time (a time that can't be read counts as 0, as before). NO when the window is not in the map.
MSBD_STAGE_MODULE_SHARED BOOL DMSMItemInFront(NSDictionary *map, id item, long long *newest) {
    long long times[64]; int n = 0, at = -1;
    for (id it in map) {
        if (n >= 64) break;
        if (it == item || [it isEqual:item]) at = n;
        times[n++] = DMSMAttrTimeOr(map[it], 0);
    }
    long long top = 0; for (int i = 0; i < n; i++) top = MAX(top, times[i]);
    if (newest) *newest = top;
    return MSBDSMNewestAlone(times, n, at);
}
MSBD_STAGE_MODULE_SHARED NSString *gSMFullActive;   // (a full-screen window made active behind the windows over it, its key: DMSMFullScreenActivate below)
MSBD_STAGE_MODULE_SHARED void DMSMBringToFront(NSString *key) {   // (newest interaction time in the stage -> in front, keyboard focus with it)
    if (DMGARefuses(@"a window brought forward")) return;   // (Guided Access keeps the iPad in one app: logic test 6 Oct, a played session)
    if (gSMFullActive) DMSMFullScreenActiveEnd();   // (a full-screen window made active behind the windows: whichever comes forward is the active one)
    id stage = DMSMStageOf(key), attrs = nil;   // (its own stage, on whichever display)
    id item = DMSMItemFor(stage, key, &attrs);
    if (!item) return;
    // (B81: the user's bring-forward -- a tap, a click, its title bar, its Dock icon, Command-Tab, the Mac Switcher, Spotlight, the Window menu --
    //  makes its display the one in use, also for a window already in front there, which asks no transition: the other display's app stayed active)
    DMBarFrontInUseUser(DMSMStageDisplayIdentity(stage), @"a window brought forward");
    NSDictionary *map = DMSMStageItemsMap(stage);
    long long newest = 0, mine = 0;
    if (!DMSMAttrLastInteractionTime(attrs, &mine) || DMSMItemInFront(map, item, &newest)) return;   // (in front already, alone)
    // As Stage Manager brings a window forward itself -- a tap on it, a resize, a drag (-[SBFluidSwitcherViewController
    // appLayoutByBringingItemToFront:inAppLayout:] and -[SBMainSwitcherControllerCoordinator _configureRequest:forSwitcherTransitionRequest:
    // withEventLabel:], 16.3.1 read): the whole stage asked for, every window in its role with its own interaction time, this one with the newest
    // as the transition's activating and frontmost window. (debug /tmp/msb-sm-front-alone: this window alone, as before -- to compare)
    if (!DMTestFlag("/tmp/msb-sm-front-alone") && DMSMRequestStageOrderAs(stage, @{item: @(newest + 1)}, item, YES)) { DM_FEATURE_MARK("sm-bring-forward-stage"); return; }
    id a = DMSMAttrWithLastInteractionTime(attrs, newest + 1);   // (a window of the stage unreadable: this window alone)
    if (a) DMSMRequestWindow(DMSMItemKey(item), a, -1);   // (this very window: another window of its app stays where it is in the order, M-2)
}
MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMDragUntil = 0; static CGFloat gSMDragSlid = 0;   // (a title-bar drag in progress, and 1 s after: the stage area reaches the screen bottom, _stageAreaForModel; the drag's start on a title bar slid down with the menu bar: DMAutoHideSMBake)
__attribute__((noinline)) static CGFloat DMAutoHideSMBake(UIView *bar);   // (1.8.8.4: after DMSMChrome; its own function, so a crash in it is the auto-hide's, ^_?DMAutoHide)
// Our Stage Manager title bar's drag (-dm_pan:) has ended with the finger's travel t (in the card's superview): YES and the place to ask for when it
// snaps as every engine's windows snap (1.7.3 item 3, WindowSnap.h) -- the window as drawn (our bar and the card) against the desktop of the iPad's
// screen (DMSMUsableAreaForIdentity: under the menu bar, above the Dock line) and the stage's other windows (DMSMOpenWindowFrames). Stage Manager's own
// pass would snap a window put down (45 pt, its auto-layout's snap step); with our engine that step is skipped (free placement: SMLayout16 /
// SMLayout17), so the move snaps here, once, where we ask for its place. The dropped frame is the card's own on the screen, drawn at t; the place
// asked for is the snapped card's middle as a share of the screen, as the turn's re-fit asks (DMSMSetWindowGeometry) -- not from the card's
// centre: while a window is lifted Stage Manager moves the card's anchor to the finger (16.7.7: {0.47, -0.02}, on our title bar), so its centre is
// the finger's point, not its middle. A TV's windows are left as they are.
static CGRect DMSMSnappedWindow(NSString *key, UIScreen *scr, CGRect window) {   // (the whole window let go at `window` on that screen: where it snaps to)
    // (1.8.6, tv-parity row 22: a TV's window snaps too, to the TV's own desktop and the TV's other windows -- the screen its card is on, its
    //  neighbours only those drawn on that screen (each frame is in its own screen's points), the area that display's. Until then the TV was left
    //  out: the area and the neighbours were the iPad's, so a TV window would have been pulled onto the iPad's lines)
    CGRect others[32]; int n = 0;
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    for (NSString *k in frames) {
        if (n >= 32 || [k isEqualToString:key]) continue;
        if (((DMSMCardFor(k).window.screen ?: [UIScreen mainScreen]) == scr)) others[n++] = frames[k].CGRectValue;   // (the same screen's windows only)
    }
    return DMSnapFrameFor(DMSMKeyText(key), window, MSBDSnapMove, others, n, DMSMUsableAreaForIdentity(scr == [UIScreen mainScreen] ? nil : DMSMIdentityOfScreen(scr), NULL));
}
static BOOL DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at) {
    UIView *sup = card.superview;
    UIScreen *scr = card.window.screen ?: [UIScreen mainScreen];
    CGSize screen = scr.bounds.size;
    if (!sup || !key.length || DMSnapOff() || !(screen.width > 0) || !(screen.height > 0)) return NO;
    CGAffineTransform was = card.transform;
    card.transform = CGAffineTransformMakeTranslation(t.x, t.y);   // (the card where the drag ends; put back at once)
    CGRect dropped = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
    card.transform = was;
    CGRect window = CGRectMake(dropped.origin.x, dropped.origin.y - kSMBarH, dropped.size.width, dropped.size.height + kSMBarH);
    CGRect s = DMSMSnappedWindow(key, scr, window);
    if (CGRectEqualToRect(s, window)) return NO;
    *at = CGPointMake(CGRectGetMidX(s) / screen.width, (CGRectGetMinY(s) + kSMBarH + CGRectGetMaxY(s)) / 2.0 / screen.height);
    return YES;
}
// ---- let go at the screen's edge (FB05 part B, 572; off unless switched on: MSBDTilePlace.h) ----
// The other engines' MSBDTileDrag (MSBDWindowState.x) for our Stage Manager title bar, on whichever display its stage is: the drop asks Stage Manager
// for the Window menu's own place; out of a tile into the open it gets its size from before.
MSBD_INTERNAL CGRect MSBDStage_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen);   // (MSBDStagePlacement.x: the Window menu's places, never narrower than a window can be)
MSBD_INTERNAL CGRect MSBDStage_DMSMUsableAreaForStage(id stage, CGSize *screenOut);
MSBD_INTERNAL NSString *MSBDWin_DMSMWindowKeyOf(NSString *key);   // (MSBDWindowState.x)
MSBD_INTERNAL void MSBDWin_DMSMFitLetGo(NSString *key);
static char kSMTileFromKey;   // (on the card while it is dragged: the whole window's frame from before the drag, whether a finger has it -- at the end no button is down any more --, and the point its drag was first seen at)
static CGPoint DMSMTilePoint(UIView *card, UIGestureRecognizer *g) { return [card.superview convertPoint:[g locationInView:card.superview] toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; }   // (on its screen)
static void DMSMTileBegan(UIView *card, NSString *key, UIGestureRecognizer *g) {
    BOOL on = MSBDTileOn() && key.length && card.superview;
    // (from the card: DMSMOpenWindowFrames knows the display in use only, and a drag can begin on another one, whose window comes forward after this)
    CGRect c = on ? [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull;
    NSValue *from = on ? [NSValue valueWithCGRect:CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH)] : nil;
    objc_setAssociatedObject(card, &kSMTileFromKey, from ? @[from, @(g.buttonMask == 0), [NSValue valueWithCGPoint:DMSMTilePoint(card, g)]] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSString *DMSMTileNameAt(UIView *card, CGPoint point, BOOL finger) {   // (the place it was let go in, or nil; point: on its screen)
    UIScreen *scr = card.window.screen ?: [UIScreen mainScreen];
    CGSize sc = scr.bounds.size;
    CGRect u = DMSMUsableAreaForIdentity(scr == [UIScreen mainScreen] ? nil : DMSMIdentityOfScreen(scr), NULL);
    CGFloat top = CGRectGetMinY(u);
    return MSBDTileNameAt(point, (MSBDTileDesk){ .width = sc.width, .height = sc.height, .top = top, .bottom = CGRectGetMaxY(u), .bar = top > 6.0 ? top : 0.0, .finger = finger });
}
// Let go (on: the card on its screen, centre: its centre there, in its superview). YES: the window has its place.
__attribute__((noinline)) static BOOL DMSMTileLetGo(UIView *card, NSString *key, UIGestureRecognizer *g, CGRect on, CGPoint centre) {
    NSArray *began = objc_getAssociatedObject(card, &kSMTileFromKey); NSValue *from = began.firstObject;
    if (!from) return NO;
    objc_setAssociatedObject(card, &kSMTileFromKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (g.state != UIGestureRecognizerStateEnded || !card.superview) return NO;
    CGPoint point = DMSMTilePoint(card, g), first = [began[2] CGPointValue];
    if (hypot(point.x - first.x, point.y - first.y) <= kMSBDTileAwayBy) return NO;   // (a nudge beside an edge is no drag to it, nor out of a tile: the hand's own way, not the window's, which the menu bar may have pushed down)
    NSString *name = DMSMTileNameAt(card, point, [began[1] boolValue]);
    if (name && DMSMAppHasOneSize(DMSMKeyBundle(key))) name = nil;   // (it cannot take the place's size: an ordinary drop, as on the other engines)
    id stage = DMSMStageOf(key);
    CGSize scr = CGSizeZero; CGRect u = MSBDStage_DMSMUsableAreaForStage(stage, &scr), to = CGRectNull;
    if (scr.width < 1.0 || scr.height < 1.0) return NO;
    BOOL behind = NO;
    if (name) {
        to = MSBDStage_DMSMLayoutFrameIn(name, u, scr);
        if (CGRectIsNull(to)) return NO;
        DMTileNoteSM(key, stage, from.CGRectValue, to);
    } else {
        if (!MSBDTileOn()) return NO;
        CGRect was = DMTileWasBeforeSM(key, stage, from.CGRectValue);
        if (CGRectIsNull(was) || CGRectIsEmpty(was)) return NO;
        double x = on.origin.x;
        MSBDTileAway(on.origin.x, on.size.width, point.x, was.size.width, &x);
        to = DMSMSnappedWindow(key, card.window.screen ?: [UIScreen mainScreen], CGRectMake(x, on.origin.y - kSMBarH, was.size.width, was.size.height));
        to.origin.y = MAX(CGRectGetMinY(u), to.origin.y);   // (its title bar stays under the finger; past another edge it stays as any window let go there: below)
        behind = DMSMPastEdgeAllowedOn(scr) && CGRectGetMaxY(to) > CGRectGetMaxY(u) + 4.0;   // (another display's Dock is at its bottom, wherever the iPad's is)
    }
    card.transform = CGAffineTransformIdentity;
    card.center = centre;   // (where it was let go; the stage then lays itself out from there)
    for (NSString *k in [gSMTurnPlaced allKeys]) if (DMSMKeyCovers(key, k)) [gSMTurnPlaced removeObjectForKey:k];   // (placed now, as a layout)
    CGRect c = CGRectMake(to.origin.x, to.origin.y + kSMBarH, to.size.width, to.size.height - kSMBarH);
    DMSMPastEdgeRemove(key);
    if (!name && DMSMFree() && DMSMPastEdgeAllowedOn(scr) && DMSMPastEdgeOut(to, CGRectMake(0, 0, scr.width, scr.height)))   // (as DMSMPastEdgeDropped, with the size it gets)
        DMSMPastEdgeSet(key, CGPointMake(CGRectGetMidX(c), CGRectGetMidY(c)), DMSMPastEdgeLaid(c.size, scr), scr, YES);
    if (behind) { if (!gSMBehindDock) gSMBehindDock = [NSMutableSet set]; [gSMBehindDock addObject:key]; } else DMSMKeySetRemove(gSMBehindDock, MSBDWin_DMSMWindowKeyOf(key));
    BOOL ok = DMSMSetWindowGeometry(key, CGPointMake(CGRectGetMidX(c) / scr.width, CGRectGetMidY(c) / scr.height), CGSizeMake(c.size.width / scr.width, c.size.height / scr.height));
    if (ok) MSBDWin_DMSMFitLetGo(key);   // (placed by the user: no longer one of Fit to Window's tiles)
    DMSMSeenLook(YES);
    DMLog([NSString stringWithFormat:@"[tile] %@ %@ -> %@ (before the drag %@; %@)", DMSMKeyText(key), name ? [NSString stringWithFormat:@"let go at the edge: %@,", name] : @"dragged out of its tile: its size from before,",
           NSStringFromCGRect(to), NSStringFromCGRect(from.CGRectValue), ok ? @"done" : @"not in the stage"]);
    return YES;
}
// ---- Stage Manager engine: the title bar itself and its traffic lights (a header of its own: the tiling's, above, is another switch's to the crash guard) ----
@implementation DMSMTitleBar
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.layer.cornerRadius = kSMCornerR; self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        self.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { return t.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithRed:0.110 green:0.110 blue:0.118 alpha:1] : [UIColor colorWithWhite:0.965 alpha:1]; }];   // (the top of most apps: #1C1C1E dark, #F6F6F6 light -- no band between bar and window)
        _title = [UILabel new];
        _title.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
        _title.textColor = [UIColor secondaryLabelColor];
        _title.textAlignment = NSTextAlignmentCenter;
        _title.hidden = YES;   // (no app name in the title bar, as with every engine: the menu bar says which app it is)
        [self addSubview:_title];
        NSMutableArray *ls = [NSMutableArray array], *dots = [NSMutableArray array];   // (each dot kept as it is made: review 1.8.3.1 L4)
        for (int i = 0; i < 3; i++) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.tag = i;
            UIView *dot = DMMakeLightDot(i, NO, NULL);
            dot.center = CGPointMake(10.0, 10.0);
            [b addSubview:dot];
            [b addTarget:self action:@selector(dm_light:) forControlEvents:UIControlEventTouchUpInside];
            b.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
            [self addSubview:b]; [ls addObject:b]; [dots addObject:dot];
        }
        _lights = ls;
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_pan:)];
        pan.delegate = self;   // (a pointer press on a resize band is the window's resize: gestureRecognizer:shouldReceiveTouch:)
        [self addGestureRecognizer:pan];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tap:)];
        tap.cancelsTouchesInView = NO;
        tap.delegate = self;   // (never on a traffic light: the button's own TouchUpInside acts on the first tap)
        [self addGestureRecognizer:tap];
        DMTitleTapAttach(self, kDMTitleSM);   // (a double tap: Fill, Zoom, Minimize or nothing, as the setting says -- TitleBarTap.h)
        __weak DMSMTitleBar *weakSelf = self;   // (grey on an inactive window, symbols on hover or press: the shared light behaviour)
        DMLightGroupAttach(self, ls, dots, ^NSString *{ return weakSelf.key ?: weakSelf.bundle; });   // (colored on the front WINDOW only: DMActiveBundleForLights)
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    for (UIButton *b in _lights) b.frame = CGRectMake(8.0 + b.tag * 20.0, (kSMBarH - 20.0) / 2.0, 20.0, 20.0);
    _title.frame = CGRectMake(72.0, 0, MAX(0, w - 144.0), kSMBarH);   // (no light refresh here: every frame of a resize, logic review P1 -- the
    DMPinSyncBarButton(self, _key ?: _bundle, NO, [(_key ?: _bundle) isEqualToString:DMSMFrontWindowKey()]);
}                                                                     //  lights follow front changes and card changes, DMSMChrome)
// (Dark Mode switched: our resize grips have a colour of their own, DMResizeGripColorFor, not one that follows the style. The card is laid out
//  again, where the grips' look is compared (DMSMChrome), and Stage Manager's own grabbers draw their tint again: 1.8.7.5, audit L41)
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    UIView *card = _card;
    if (!card || (previous && previous.userInterfaceStyle == self.traitCollection.userInterfaceStyle)) return;
    [card setNeedsLayout];
    DMSMReapplyGrabbers(card);
}
- (void)dm_updateLights {
    BOOL front = [(_key ?: _bundle) isEqualToString:DMSMFrontWindowKey()];
    [objc_getAssociatedObject(self, kLightGroupKey) apply];
    _title.textColor = front ? [UIColor labelColor] : [UIColor secondaryLabelColor];
    DMPinSyncBarButton(self, _key ?: _bundle, NO, front);
}
- (void)dm_light:(UIButton *)b {
    if (DMGARefuses(@"window traffic light")) return;   // (Guided Access: see DMGALightsContainerInert -- also when an assistive feature presses it)
    NSString *w = _key ?: _bundle;
    DMLog([NSString stringWithFormat:@"[smchrome] %@ light %ld", DMSMKeyText(w), (long)b.tag]);
    if (b.tag == 0) DMSMRedLight(w);   // (the app quits with its last window on screen, as on every engine)
    else if (b.tag == 1) DMSMWindowAction(w, @"removeFromSet");
    else DMSMToggleZoom(w);
}
- (void)dm_tap:(UITapGestureRecognizer *)g { DMSMBringToFront(_key ?: _bundle); }
// (the drag's touches: a pointer press while the pointer marks a resize band -- at the bar's top or sides, SMResizeEdges.h, or a window's behind it
//  -- is SpringBoard's live resize, not a move. Only the pointer's: SpringBoard resizes with the pointer alone, so a finger always moves the window)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    if ([g isKindOfClass:[UITapGestureRecognizer class]]) {
        for (UIView *v = t.view; v && v != self; v = v.superview) if ([v isKindOfClass:[UIControl class]]) return NO;
        return YES;
    }
    if (t.type == UITouchTypeIndirectPointer && DMSMPointerOnResizeEdge(_card)) return NO;
    // (1.8.8.3: where it goes down, for the drag to follow from there, -dm_pan:. Another touch while the noted one is still down: a two-finger
    //  pan, its middle no finger's point -- that drag goes by UIKit's translation, as before)
    UITouch *had = _downTouch;
    if (had && had != t && had.phase != UITouchPhaseEnded && had.phase != UITouchPhaseCancelled) _downTwo = YES;
    else { _downTouch = t; _downWindow = t.window; _downAt = [t locationInView:nil]; _downStamp = t.timestamp; _downTwo = NO; }
    return YES;
}
- (void)dm_pan:(UIPanGestureRecognizer *)g {
    // (the drag's end is handled first, whatever became of the window: a failed drag, or one whose window went away meanwhile, left the area at
    //  full height for an hour -- logic review L4)
    if (g.state == UIGestureRecognizerStateFailed || ((g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) && (!_card || !_card.superview)))
        gSMDragUntil = 0;
    UIView *card = _card; UIView *sup = card.superview;
#if DEBUG
    if ((!card || !sup) && DMTestFlag("/tmp/msb-smdragtrace")) DMLog([NSString stringWithFormat:@"[smdrag] %@ state %ld: no card (%p) or no superview -- nothing done", DMSMKeyText(_key ?: _bundle), (long)g.state, card]);
#endif
    if (!card || !sup) return;
    CGPoint t = [g translationInView:sup];
    NSString *w = _key ?: _bundle;
    // (1.8.8.3, extended in 1.8.9.2: the window follows the finger -- or the pointer -- from where it went down on the bar, as Zetsu's, Aerial's and
    //  MilkyWay4's windows do (DMZetsuBarPan, DMA5DragFollow, DMMWResizeCatchUp). The way before the pan began is blended smoothly via SmoothDrag.h
    //  over MAX(24 pt, 2 * before), with fast-flick strokes on the same live touch allowed up to MSBD_SMOOTH_FLICK_LIMIT.)
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan) {
        UITouch *dt = _downTouch;
        _follows = NO; _handed = NO; _caught = 0; _followTouch = nil;
        if (dt && !_downTwo && _downWindow && _downWindow == sup.window && g.numberOfTouches == 1 && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled) {
            CGPoint down = [sup convertPoint:_downAt fromView:nil], now = [dt locationInView:sup];
            CGPoint before = CGPointMake(now.x - down.x, now.y - down.y);
            if (isfinite(before.x) && isfinite(before.y) && hypot(before.x, before.y) < MSBDSmoothMaxBefore(YES, dt.timestamp - _downStamp)) { _follows = YES; _followTouch = dt; _panBegan = _lastAt = now; _panBefore = before; _lastWay = CGPointZero; }
        }
    }
    BOOL followed = _follows;
    if (followed) {
        // (that finger's own point, not the pan's: another finger put on the bar during the drag moves nothing -- the pan's point is the
        //  touches' middle, which jumped halfway to it; UIKit's translation made up for that, the finger's own point needs nothing. That very
        //  finger (followTouch): a touch put down on the bar meanwhile is the next drag's)
        UITouch *ft = _followTouch;
        if (!end && (!ft || ft.phase == UITouchPhaseEnded || ft.phase == UITouchPhaseCancelled)) {
            // (review: that finger lifted while another goes on with the pan -- UIKit goes on with the other one: from here the window goes by
            //  UIKit's translation, which carries on across a finger lifted, from where the window is now: no jump, the drag not lost. Read by
            //  the lifted finger, the window stopped where that finger left it, or, once UIKit let that touch go, jumped to the other's point)
            _follows = followed = NO; _handed = YES;
            _handOff = CGPointMake(_lastWay.x - t.x, _lastWay.y - t.y);
        } else {
            CGPoint now = ft ? [ft locationInView:sup] : _lastAt, since = CGPointMake(now.x - _panBegan.x, now.y - _panBegan.y), b = _panBefore;
            _caught = MSBDSmoothAdvance(_caught, since.x, since.y, b.x, b.y, end);
            if (isfinite(since.x) && isfinite(since.y) && isfinite(_caught)) { t = CGPointMake(since.x + b.x * _caught, since.y + b.y * _caught); _lastAt = now; _lastWay = t; }
            if (end) _follows = NO;
        }
    }
    BOOL handed = _handed;
    if (handed) {
        t = CGPointMake(t.x + _handOff.x, t.y + _handOff.y);
        if (end) _handed = NO;
    }
    // (1.8.8.4: a drag that starts on the title bar slid down with the menu bar over a window at the top edge: the window moves down to it, under the
    //  finger -- DMAutoHideSMBake, as the other engines' -- and the drag goes on from there)
    if (g.state == UIGestureRecognizerStateBegan) gSMDragSlid = DMAutoHideSMBake(self);
    t.y += gSMDragSlid;
    // (1.8.8.3: the drag held to SMPastEdge.h's rule at every move -- the top under the menu bar, as every engine holds a title bar; past the screen's
    //  left, right and bottom edges as far as the finger takes it -- so the window stops under the menu bar instead of jumping at the drop)
    if (g.state == UIGestureRecognizerStateBegan) DMSMPastEdgeDragBegin(card);
    else t = DMSMPastEdgeDragKept(card, t);
#if DEBUG
    if (DMTestFlag("/tmp/msb-smdragtrace")) {   // (debug, 1.7.4 item 13: the drag's states with the card's anchor, centre, transform and frame on the screen)
        static CFTimeInterval began = 0, lastAt = 0;
        CFTimeInterval tn = CACurrentMediaTime();
        if (g.state == UIGestureRecognizerStateBegan) began = tn;
        if (g.state != UIGestureRecognizerStateChanged || tn - lastAt > 0.08) {
            lastAt = tn;
            CGRect onScr = [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
            DMLog([NSString stringWithFormat:@"[smdrag] %@ state %ld at %.0f ms: t %@, anchor %@, centre %@, transform %@, card on screen %@, superview %@ %@", DMSMKeyText(w), (long)g.state, (tn - began) * 1000.0,
                NSStringFromCGPoint(t), NSStringFromCGPoint(card.layer.anchorPoint), NSStringFromCGPoint(card.center), NSStringFromCGAffineTransform(card.transform), NSStringFromCGRect(onScr),
                NSStringFromClass([sup class]), NSStringFromCGRect(sup.bounds)]);
        }
    }
#endif
    if (g.state == UIGestureRecognizerStateBegan) { DMSMTileBegan(card, w, g); gSMDragUntil = CACurrentMediaTime() + 3600.0; DMSMBringToFront(w); }
    if (g.state == UIGestureRecognizerStateChanged || (g.state == UIGestureRecognizerStateBegan && gSMDragSlid > 0)) card.transform = CGAffineTransformMakeTranslation(t.x, t.y);
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        gSMDragUntil = CACurrentMediaTime() + 1.0;
        DMTitleRecordMovedSM(w);   // (a move by hand: the title bar's frame from before is older, P4-1)
        // (the dropped card, read once: the card drawn where the drag ends, in its superview and on its screen; both the place and "behind the
        //  Dock" below come from it. The place asked for is its MIDDLE -- 1.7.4 item 13: not card.center + t, which is its anchor's point: while
        //  Stage Manager lifts a window (16.7.7) the card's anchor is at the finger, on our title bar, so a drop in open space asked for the
        //  window's middle there, half a window too high, and Stage Manager's constraint put it back near its start -- "springs back". The snap
        //  path has read it so since 528ef53. The card itself goes in place at once by its anchor, as before.)
        UIScreen *scn = card.window.screen ?: [UIScreen mainScreen];
        CGAffineTransform was = card.transform;
        card.transform = CGAffineTransformMakeTranslation(t.x, t.y);
        CGRect dropped = [card convertRect:card.bounds toView:sup];
        CGRect droppedOnScreen = [card convertRect:card.bounds toCoordinateSpace:scn.coordinateSpace];
        card.transform = was;
        CGPoint c = CGPointMake(card.center.x + t.x, card.center.y + t.y), mid = CGPointMake(CGRectGetMidX(dropped), CGRectGetMidY(dropped)), at = CGPointZero;
        if (DMSMTileLetGo(card, w, g, droppedOnScreen, c)) return;   // (572: let go at the screen's edge, or out of a tile)
        BOOL snapped = DMSMSnapMoveTarget(w, card, t, &at);   // (1.7.3 item 3: let go, it lines up with what is near -- 16, 17 and 18 alike)
        {
            CGSize ss = scn.bounds.size;
            CGRect endWin = snapped && ss.width > 0 && ss.height > 0
                ? CGRectMake(at.x * ss.width - droppedOnScreen.size.width / 2.0, at.y * ss.height - droppedOnScreen.size.height / 2.0 - kSMBarH, droppedOnScreen.size.width, droppedOnScreen.size.height + kSMBarH)
                : CGRectMake(droppedOnScreen.origin.x, droppedOnScreen.origin.y - kSMBarH, droppedOnScreen.size.width, droppedOnScreen.size.height + kSMBarH);
            DMTitleRecordSnapSettledSM(w, endWin);
        }
        {   // (put behind the Dock by hand, or not: recorded now, not guessed later from sizes -- logic review R2. From the dropped card's bottom,
            //  nothing added: the card read as it was already carried the drag (the transform of its last move), and adding the drag again counted
            //  it twice -- a window let go 300 pt lower, its bottom well above the Dock, was taken for one put behind it and later fitted under it;
            //  one behind the Dock nudged up a little was pulled above it. Audit M4 of 1.8.7.2, tools/test-smdropdock.sh. Where the window ends: a
            //  snap moves the card, its size kept, its middle to the snapped place -- one let go up to 45 pt under the line snaps up onto it and is
            //  not behind the Dock, 1.8.7.5 round 1)
            NSNumber *dock = gSMDockHeightBySize[NSStringFromCGSize(scn.bounds.size)];
            CGFloat line = scn.bounds.size.height - (dock ? dock.doubleValue : 117.0) - 2.0;
            if (!gSMBehindDock) gSMBehindDock = [NSMutableSet set];
            if (DMDockSideNow(scn.bounds.size)) line = scn.bounds.size.height + 1000.0;   // (Settings > Dock > Position: no Dock at the bottom to lie behind)
            CGFloat endsAt = snapped ? at.y * scn.bounds.size.height + droppedOnScreen.size.height / 2.0 : CGRectGetMaxY(droppedOnScreen);
            if (w.length) { if (endsAt > line + 4.0) [gSMBehindDock addObject:w]; else DMSMKeySetRemove(gSMBehindDock, w); }
        }
        CGSize b = sup.bounds.size;
        // (1.8.8.3: let go past the screen's left, right or bottom edge -- where it ends after its snap --: recorded, so it stays there; else not)
        DMSMPastEdgeDropped(w, scn, droppedOnScreen, snapped, at, b.width > 0 && b.height > 0 ? CGPointMake(mid.x / b.width, mid.y / b.height) : CGPointMake(NAN, NAN));
        card.transform = CGAffineTransformIdentity;
        card.center = c;   // (in place at once; the stage then lays itself out there)
        if (snapped) DMSMSetWindowGeometry(w, at, CGSizeZero);
        else if (b.width > 0 && b.height > 0) DMSMSetWindowGeometry(w, CGPointMake(mid.x / b.width, mid.y / b.height), CGSizeZero);
        DMSMSeenLook(YES);   // (where it was dropped is its place at once -- a close right after the move leaves this one, not the last tick's)
        DMLog([NSString stringWithFormat:@"[smchrome] %@ moved by %@%@", DMSMKeyText(w), NSStringFromCGPoint(t),
               followed ? [NSString stringWithFormat:@" (the finger's whole way from where it went down; UIKit's pan began %@ after it)", NSStringFromCGPoint(_panBefore)]
               : handed ? @" (the finger's way from where it went down, then UIKit's translation: another finger went on with the drag)" : @" (UIKit's translation: no touch-down to follow from)"]);
    }
}
@end
MSBD_STAGE_MODULE_SHARED NSHashTable *gSMBars;   // (our title bars: their lights follow the front window)
// 1.7.4 item 13 (iPadOS 16): a touch that starts on our title bar is the bar's -- its drag (-dm_pan:) or a light. Stage Manager's window drag
// (-[SBFluidSwitcherGestureManager _unpinSplitViewApplicationGestureRecognizer], the system gesture of type 9 with its
// SBWindowDragGestureWorkspaceTransaction) asks only what window card lies under the finger: it took the bar's drag over ~175 ms in (iPad 2,
// 16.7.7: our pan cancelled at the system gesture gate, the window lifted and moved by Stage Manager's own drag), so our own drop -- its place,
// its snapping (1.7.3 item 3) -- never ran on a drag longer than that, and a place asked for at the cancel came back after the lift: "springs
// back near its start". 17 and 18 leave the bar's drag to us already. A pointer press on a resize band of the bar stays SpringBoard's live
// resize, as our pan leaves it (DMSMPointerOnResizeEdge). SpringBoard's own grabbers and edges elsewhere are untouched.
// The shown title bar at that point of that screen (in its points) for the touch t. Where two windows' bars overlap there, the front one: the bar the
// windows' own hit test lands in, top window first (DMSMTouchTarget), as the touch goes (1.8.9, B114: the first bar of the set was taken -- the log named
// a window behind the one dragged, and a pointer's press was asked about that window's resize band); a third window's card in front of them: none (the
// touch is that window's); else the first, as before.
static DMSMTitleBar *DMSMTitleBarAt(CGPoint p, UIScreen *screen, UITouch *t) {
    DMSMTitleBar *first = nil; NSMutableArray<DMSMTitleBar *> *more = nil;
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        if (!bar.window || bar.hidden || bar.alpha < 0.01 || (bar.window.screen ?: [UIScreen mainScreen]) != screen) continue;
        if (!CGRectContainsPoint([bar convertRect:bar.bounds toCoordinateSpace:screen.coordinateSpace], p)) continue;
        if (!first) first = bar;
        else { if (!more) more = [NSMutableArray arrayWithObject:first]; [more addObject:bar]; }
    }
    if (!more) return first;
    UIView *hit = DMSMTouchTarget(t, nil, screen, p);
    for (DMSMTitleBar *bar in more) if ([hit isDescendantOfView:bar]) { DM_FEATURE_MARK("sm-titlebar-front-pick"); return bar; }
    UIView *hc = DMSMCardOfView(hit);   // (a third window's card in front of both bars there: the touch is that window's, not a title bar's -- review)
    if (hc) { BOOL theirs = NO; for (DMSMTitleBar *bar in more) if (bar.card == hc) theirs = YES; if (!theirs) return nil; }
    return first;
}
static BOOL DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit) {   // (1.7.4 item 17: a shown title bar there that the touch is on)
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        if (!bar.window || bar.hidden || bar.alpha < 0.01 || (bar.window.screen ?: [UIScreen mainScreen]) != screen) continue;
        if (CGRectContainsPoint([bar convertRect:bar.bounds toCoordinateSpace:screen.coordinateSpace], p) && [hit isDescendantOfView:bar]) return YES;
    }
    return NO;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsWindowDrag(id manager, UIGestureRecognizer *g) {   // (Stage Manager's window drag, that recogniser of the manager's)
    static Ivar iv; static Class ivClass;
    if (ivClass != object_getClass(manager)) { ivClass = object_getClass(manager); iv = class_getInstanceVariable(ivClass, "_unpinSplitViewApplicationGestureRecognizer"); }
    return iv && object_getIvar(manager, iv) == g;
}
static BOOL DMSMTitleBarDragTouch(id manager, UIGestureRecognizer *g, UITouch *t) {
    if (!t || !g || !DMSMEngine() || !gSMBars.count) return NO;
    if (!DMSMIsWindowDrag(manager, g)) return NO;
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    DMSMTitleBar *bar = DMSMTitleBarAt(p, screen, t);
    if (!bar) return NO;
    if (t.type == UITouchTypeIndirectPointer && DMSMPointerOnResizeEdge(bar.card)) return NO;   // (the pointer's resize band: SpringBoard's)
    DM_FEATURE_MARK("sm-titlebar-drag-own");
    static __weak UITouch *told;
    if (told != t && DMTestFlag("/tmp/macstatusbar-debug")) { told = t; DMLog([NSString stringWithFormat:@"[smchrome] a touch on %@'s title bar: Stage Manager's window drag left out (the bar's own drag)", DMSMKeyText(bar.key ?: bar.bundle)]); }
    return YES;
}
// Going Home -- the switcher's environment 1, the Home Screen itself, which shows no window -- every window card on screen is leaving: SpringBoard
// zooms it into its app icon in the Dock or on the Home Screen, cross-fading the window's picture into the icon. Our title bar sits on the card
// (above its top edge) and was scaled along without fading: at the end it was a thin light line on top of the icon until the zoom was over (KT
// 24 Oct, RC3: "when I close an app it minimizes towards the dock and shows a small line above its icon"; frame by frame, burst_ captures). It fades
// out as the zoom starts, faster than the picture; back in a window environment it is shown again by the card's own layout (DMSMChrome).
// Only the windows of the display going Home leave (1.8.7, KT 11 Nov): each display has a switcher of its own, and the last switcher event (gEnvMode)
// is any display's -- the iPad going Home faded the title bars on the TV too, and kept them faded while the iPad stayed at its Home Screen (a centered
// TV window with no title bar and no lights). Each title bar now asks its own display's switcher (common/SMBarHome.h, tools/test-smbarhome.sh).
#include "../common/SMBarHome.h"
static id DMSwitcherObjCall(id obj, NSString *name) {   // (an object getter of SpringBoard's, type-checked)
    SEL s = NSSelectorFromString(name);
    return obj && [obj respondsToSelector:s] && DMSMSigOK(obj, s, DMSMSigObj(), name.UTF8String) ? ((id (*)(id, SEL))objc_msgSend)(obj, s) : nil;
}
// The environment (1 Home, 2 App Switcher, 3 application) of the switcher of the display a view is on: the coordinator's switcher for that view's
// window scene (the iPad's main one, a TV's own), read from its layout context as DMSMCardsInSwitcher reads the main one -- where its transition is
// going, from the transition's start, else its layout state. NO when it can't be read (no window scene, a call not there or of another shape).
static BOOL DMSwitcherEnvOfScene(UIWindowScene *scene, long long *env) {
    *env = 0;
    id c = DMSwitcherController();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (!scene || ![c respondsToSelector:forScene] || !DMSMSigOK(c, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return NO;
    id lc = DMSwitcherObjCall(DMSwitcherObjCall(((id (*)(id, SEL, id))objc_msgSend)(c, forScene, scene), @"contentViewController"), @"layoutContext");
    id state = DMSwitcherObjCall(lc, @"transitioningToLayoutState") ?: DMSwitcherObjCall(lc, @"layoutState");
    id stage = nil;
    return DMSMHomeStateOf(state, env, &stage);
}
static BOOL DMSwitcherEnvOfView(UIView *v, long long *env) {
    UIWindowScene *scene = v.window.windowScene;
    return DMSwitcherEnvOfScene(scene, env);
}
// The same for a screen (a touch's point on it): SpringBoard's window scene on that screen whose switcher reads (a window scene with no screen is
// the iPad's, as MSBDMainWindowScene takes it).
static BOOL DMSwitcherEnvOfScreen(UIScreen *screen, long long *env) {
    *env = 0;
    if (!screen) return NO;
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]] || (((UIWindowScene *)sc).screen ?: [UIScreen mainScreen]) != screen) continue;
            if (DMSwitcherEnvOfScene((UIWindowScene *)sc, env)) return YES;
        }
    } @catch (NSException *e) {}
    *env = 0;
    return NO;
}
static BOOL DMSMCardInSwitcher(UIView *card) {   // (its own display's App Switcher is up: common/SMBarHome.h MSBDSMInSwitcher)
    long long env = 0;
    BOOL read = card.window && DMSwitcherEnvOfView(card, &env);
    return MSBDSMInSwitcher(read, env, gEnvMode, DMSnapScreenOf(card) == [UIScreen mainScreen]);
}
static BOOL DMSMScreenInSwitcher(UIScreen *screen) {   // (that screen's App Switcher is up)
    long long env = 0;
    BOOL read = DMSwitcherEnvOfScreen(screen, &env);
    return MSBDSMInSwitcher(read, env, gEnvMode, screen == [UIScreen mainScreen]);
}
static BOOL DMSMCardGoesHome(UIView *card) {   // (its own display's switcher is going Home, or is there: its title bar leaves)
    long long env = 0;
    BOOL read = card.window && DMSwitcherEnvOfView(card, &env);
    return MSBDSMBarGoesHome(read, env, gEnvMode, DMSnapScreenOf(card) == [UIScreen mainScreen]);
}
static char kSMBarFadingKey;   // (a title bar fading out as its window goes Home)
static void DMSMFadeBar(DMSMTitleBar *bar) {
    if (!bar || bar.hidden || bar.alpha < 0.01 || [objc_getAssociatedObject(bar, &kSMBarFadingKey) boolValue]) return;
    objc_setAssociatedObject(bar, &kSMBarFadingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DM_FEATURE_MARK("sm-bar-fades-home");
    [UIView animateWithDuration:0.12 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut animations:^{ bar.alpha = 0.0; } completion:^(BOOL done) {
        objc_setAssociatedObject(bar, &kSMBarFadingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (DMSMCardGoesHome(bar.card)) bar.hidden = YES;
        bar.alpha = 1.0;   // (hidden while at Home; shown by the next layout in a window environment)
    }];
}
static void DMSMBarsForEnvironment(long long mode) {
    if (!DMSMEngine()) return;
    if (mode == 1) {
        for (DMSMTitleBar *bar in gSMBars.allObjects) {
            BOOL goes = DMSMCardGoesHome(bar.card);
#if DEBUG
            if (DMTestFlag("/tmp/macstatusbar-debug") && bar.window && !bar.hidden && bar.alpha >= 0.01) {
                long long env = 0; BOOL read = bar.card.window && DMSwitcherEnvOfView(bar.card, &env);
                DMLog([NSString stringWithFormat:@"[smbars] a switcher went Home: %@ on %@, its display's switcher %@ -> %@", DMSMKeyText(bar.key ?: bar.bundle),
                    DMSnapScreenOf(bar) == [UIScreen mainScreen] ? @"the iPad" : @"another display", read ? [NSString stringWithFormat:@"at environment %lld", env] : @"not read", goes ? @"fades" : @"keeps its bar"]);
            }
#endif
            if (goes) DMSMFadeBar(bar);
        }
        return;
    }
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        if (bar.alpha >= 1.0 || [objc_getAssociatedObject(bar, &kSMBarFadingKey) boolValue]) continue;
        if (bar.key.length && gSMGrowing[bar.key].superview) continue;   // (its window grows out of the Dock: held out of sight until the picture is there, DMSMGrowWatch)
        bar.alpha = 1.0;
    }
}
#if DEBUG
static void DMSMDebugPtrState(void) {
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        UIView *card = bar.card;
        if (!card || !bar.window) continue;
        SEL hov = NSSelectorFromString(@"pointerIsHoveringOverEdge");
        unsigned long long edge = [card respondsToSelector:hov] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(card, hov) : 0;
        id sw = [card respondsToSelector:@selector(delegate)] ? DMCall(card, @"delegate") : nil;
        id target = [sw respondsToSelector:NSSelectorFromString(@"itemContainerToResizeUsingPointer")] ? DMCall(sw, @"itemContainerToResizeUsingPointer") : nil;
        DMLog([NSString stringWithFormat:@"[ptrstate] %@: hovering edge %llu; switcher %@ resizes %@ with the next pointer press; our drag leaves it %d", DMSMKeyText(bar.key), edge,
            sw ? NSStringFromClass([sw class]) : @"-", target ? (DMSMCardKey(target) ?: NSStringFromClass([target class])) : @"nothing", DMSMPointerOnResizeEdge(card)]);
    }
}
static void DMSMDebugBars(void) {
    // (screen points in the interface orientation, as tapsys_ takes them: the topmost ancestor as big as the screen turned that way -- the switcher
    //  window itself can stay portrait with its content turned inside)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    long o = DMRealInterfaceOrientation();
    CGSize want = (o == 3 || o == 4) ? CGSizeMake(MAX(sc.width, sc.height), MIN(sc.width, sc.height)) : CGSizeMake(MIN(sc.width, sc.height), MAX(sc.width, sc.height));
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        if (!bar.window || bar.hidden) continue;
        UIView *root = nil;
        for (UIView *x = bar.superview; x; x = x.superview) if (fabs(x.bounds.size.width - want.width) < 1.0 && fabs(x.bounds.size.height - want.height) < 1.0) root = x;
        if (!root) { DMLog([NSString stringWithFormat:@"[smbars] %@: no screen-sized ancestor", DMSMKeyText(bar.key)]); continue; }
        CGRect card = bar.card ? [bar.card convertRect:bar.card.bounds toView:root] : CGRectNull;
        NSMutableArray *ls = [NSMutableArray array];
        for (UIButton *b in bar.lights) { CGRect r = [b convertRect:b.bounds toView:root]; [ls addObject:[NSString stringWithFormat:@"(%.0f, %.0f)", CGRectGetMidX(r), CGRectGetMidY(r)]]; }
        DMLog([NSString stringWithFormat:@"[smbars] %@: card %@, lights red/yellow/green %@ (in %@, orientation %ld)", DMSMKeyText(bar.key), NSStringFromCGRect(card), [ls componentsJoinedByString:@" "], NSStringFromClass([root class]), o]);
        {   // (where the window's content starts against the bar's bottom edge, in points and the screen's pixels: the thin line, 1.5.2)
            UIView *page = bar.card ? (UIView *)DMSMPageViewOf(bar.card) : nil;
            CGFloat sc = bar.window.screen.scale ?: [UIScreen mainScreen].scale;
            // (in the card's own space: the screen-sized ancestor can be turned -- upside down its y runs the other way)
            CGRect b = bar.card ? [bar convertRect:bar.bounds toView:bar.card] : CGRectNull, p = page && bar.card ? [page convertRect:page.bounds toView:bar.card] : CGRectNull;
            NSMutableString *chain = [NSMutableString string];
            for (UIView *v = page; v && v != bar.card; v = v.superview) [chain appendFormat:@" %@ y %.3f;", NSStringFromClass([v class]), v.frame.origin.y];
            DMLog([NSString stringWithFormat:@"[smbars]   bar bottom %.3f, content top %.3f: gap %.3f pt = %.2f px; left %.3f / %.3f, right %.3f / %.3f; page chain:%@", CGRectGetMaxY(b), CGRectGetMinY(p),
                CGRectGetMinY(p) - CGRectGetMaxY(b), (CGRectGetMinY(p) - CGRectGetMaxY(b)) * sc, CGRectGetMinX(b), CGRectGetMinX(p), CGRectGetMaxX(b), CGRectGetMaxX(p), chain]);
        }
    }
    DMLog(@"[smbars] done");
}
#endif
static NSHashTable *gSMCards;  // (every window card seen on the iPad's switcher window, with or without our title bar: a card that is full screen from
                               //  its first layout never gets a bar -- the Mac Switcher's view and its pictures read this list, DMSMChrome fills it)
// The card of a window on screen, from our title bars (no view walk): that very window's; for an app key the app's newest window's (by the stage
// model), else any of the app's cards (as before).
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardFor(NSString *key) {
    if (!key.length) return nil;
    NSString *want = key;
    if (DMSMKeyIsApp(key) && DMSMPerWindow()) { id it = DMSMItemFor(DMSMStageOf(key), key, nil); NSString *wk = it ? DMSMItemKey(it) : nil; if (wk) want = wk; }
    UIView *anyOfApp = nil;
    for (DMSMTitleBar *bar in gSMBars) {
        UIView *card = bar.card;
        if (!(card.window && !card.window.hidden && card.alpha > 0.01)) continue;
        NSString *ck = DMSMCardKey(card);
        if ([ck isEqualToString:want]) return card;
        if (!anyOfApp && DMSMKeyIsApp(key) && DMSMKeyCovers(key, ck)) anyOfApp = card;
    }
    return anyOfApp;
}
static NSArray<NSString *> *DMSMWindowKeysOn(UIScreen *screen) {   // (the windows on screen, one key each -- windows only: not a full-screen app; on that screen, nil: any)
    NSMutableOrderedSet<NSString *> *out = [NSMutableOrderedSet orderedSet];
    for (DMSMTitleBar *bar in gSMBars) {
        UIView *card = bar.card;
        NSString *k = card ? DMSMCardKey(card) : nil;
        if (k && card.window && !card.window.hidden && card.alpha > 0.01 && !DMSMCardIsFullSize(card) && (!screen || DMSnapScreenOf(card) == screen)) [out addObject:k];
    }
    return out.array;
}
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowKeys(void) { return DMSMWindowKeysOn(nil); }
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowBundles(void) {   // (... and their apps, each once)
    NSMutableOrderedSet<NSString *> *out = [NSMutableOrderedSet orderedSet];
    for (NSString *k in DMSMWindowKeys()) { NSString *b = DMSMKeyBundle(k); if (b) [out addObject:b]; }
    return out.array;
}
// ---- Stage Manager engine: our Mac window chrome on every window (title bar, traffic lights, drag to move) ----
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardOfView(UIView *v);   // (below, with the title bars)
void DMSMRefreshBars(void) {
    DMLightGroupsRefresh();   // (the active app as the lights see it, first: every bar's lights from it)
    for (DMSMTitleBar *b in gSMBars.allObjects) { [b dm_updateLights]; [b.card setNeedsLayout]; if (b.card) DMSMReapplyGrabbers(b.card); }
    DMShowResizeHandlesSyncSMCards();
    // (the window order changed: which full-screen card's status bar copy is the menu bar may have too -- every copy in a window card, dressed or not
    //  yet: the one that is the menu bar now may never have been, its card was below another until now; a hold ends once it is dressed, as at its
    //  own layout)
    for (UIView *fg in gAllBarCopies.allObjects) {
        if (![NSStringFromClass([fg.window class]) isEqualToString:@"SBMainSwitcherWindow"]) continue;
        [(_UIStatusBarForegroundView *)fg dm_layoutLogo];
        if (!DMSMStripIsMenuBar(fg)) continue;
        if (objc_getAssociatedObject(fg, kLogoKey) || objc_getAssociatedObject(fg, kNoClockLayoutKey)) DMReleaseStatusBarCopy(fg);
#if DEBUG
        if (fg.alpha < 1.0 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smstrips] the menu bar's strip (%@) was at %.2f: shown", DMSMCardBundle(DMSMCardOfView(fg)) ?: @"?", fg.alpha]);
#endif
        if (fg.alpha < 1.0) { gDMHoldOwnAlpha = YES; fg.alpha = 1.0; gDMHoldOwnAlpha = NO; }
    }
}
// ---- one piece: our title bar and Apple's window card --------------------------------------------------------------------------------------------
// The card's page view rounds all four corners (its content clip, SBAsymmetricalCornerRadiusWrapperView, and its shadow follow its maskedCorners),
// which left a notch of wallpaper under each end of our bar, and its shadow wrapped the window only. While our bar is on a card: only the bottom
// corners are rounded (the bar has the top ones, at the card's own radius), and the shadow view reaches up over the bar -- one shape, one shadow.
MSBD_STAGE_MODULE_SHARED char kSMAppleCornersKey;
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardOfView(UIView *v) {
    Class cc = objc_getClass("SBFluidSwitcherItemContainer");
    while (v && !(cc && [v isKindOfClass:cc])) v = v.superview;
    return v;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMCardHasBar(UIView *card) {
    UIView *bar = card ? objc_getAssociatedObject(card, kSMBarKey) : nil;
    return bar && !bar.hidden && [bar isDescendantOfView:card];
}
MSBD_STAGE_MODULE_SHARED SBAppSwitcherPageView *DMSMPageViewOf(UIView *card) {
    Class pc = objc_getClass("SBAppSwitcherPageView");
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithArray:card.subviews];
    for (NSUInteger depth = 0; depth < 4 && todo.count; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) { if (pc && [v isKindOfClass:pc]) return (SBAppSwitcherPageView *)v; [next addObjectsFromArray:v.subviews]; }
        todo = next;
    }
    return nil;
}
static char kSMShapedKey;
static void DMSMShapeCard(UIView *card, UIView *bar) {   // (on a change of the bar: corners and shadow again, and the bar at the card's radius)
    SBAppSwitcherPageView *page = DMSMPageViewOf(card);
    objc_setAssociatedObject(card, &kSMShapedKey, page && bar ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a card whose page is built later is shaped then)
    if (!page) return;
    NSNumber *apple = objc_getAssociatedObject(page, &kSMAppleCornersKey);
    [page setMaskedCorners:apple ? apple.unsignedLongLongValue : [page maskedCorners]];   // (the hook below decides)
    [page setNeedsLayout];
}
// A finger's tap in a window that is not the front one brings it forward, as a click does on a Mac. A slide or a scroll in it does not (1.8.1,
// GitHub #10: with this engine alone a scroll in a big window brought it over the small window in front of it; with Aerial and Zetsu only a tap
// raises one -- MacAppBridge's tap, the same rule: common/TapRule.h --, as Stage Manager's own tap-to-front, and a scroll on a Mac leaves a window
// behind). It happens when the finger LIFTS: bringing it forward is a workspace transition, and one started while the finger was down broke the
// app's touch (a scroll in Clock's list became a tap that opened an alarm). A pointer's scroll does not activate (a Mac's doesn't either).
// Which window the touch is for is SpringBoard's own hit test, top window first -- the Dock, the menu bar or a menu above a window keep theirs.
// Debug /tmp/msb-sm-slide-raises: a slide brings the window forward too (before 1.8.1).
static __weak UITouch *gSMPendingTouch;
static CGPoint gSMPendingAt;            // (where the finger went down, screen points)
static CFTimeInterval gSMPendingSince;  // (when)
static BOOL gSMPendingOnBar;            // (it went down on the menu bar: DMSMScreenPointOnMenuBar)
// The menu bar is a full-screen window's own status bar strip while that window is in full screen (DMSMStripIsMenuBar: inside its window card, in
// the switcher window), so a touch on the menu bar was a touch on that window: Stage Manager's tap that brings a window forward, its window drag (a
// slide along the bar) and ours below took it as one, and the full-screen window came over the windows in front of it -- a menu title's tap opened
// its menu with the full-screen app's name in the bar by then (GitHub #10 after 1.7.9.2, iPad 2 16.7.7: DismissSwitcherNoninteractive with that
// window activating). A touch on the menu bar is the bar's, and so is one on the screen's own bar while it is the menu bar (iPadOS 17 and 18, with a
// window in front of the full-screen one: DMSMMainBarShown). UIKit gives that bar's touches to its own window, but Stage Manager's window drag is a
// system gesture that asks only what window card lies under the finger: a slide along the bar began it, and the full-screen window came over the small
// one (1.8.1 regression, 17.5.1 and 18.5: gesture type 8, SBWindowDragGestureWorkspaceTransaction, the point read as not on the bar).
// Not in that screen's own App Switcher (a card's touch is the card's; 1.8.7: its display's switcher, not the last event of any -- DMSMScreenInSwitcher).
// Debug /tmp/msb-sm-bartouch-asbuilt: the bar's touches reach the window as before.
MSBD_STAGE_MODULE_SHARED BOOL DMSMScreenPointOnMenuBar(CGPoint sp, UIScreen *screen) {
    if (!screen || DMTestFlag("/tmp/msb-sm-bartouch-asbuilt") || DMSMScreenInSwitcher(screen)) return NO;
    UIView *own = DMSMMainBarOn(screen, nil);   // (one menu bar per screen: while this one shows no strip is it)
    if (own) { UIView *bar = own.superview ?: own; return CGRectContainsPoint(bar.bounds, [bar convertPoint:sp fromCoordinateSpace:screen.coordinateSpace]); }
    for (UIView *fg in gCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || (w.screen ?: [UIScreen mainScreen]) != screen || fg.hidden || fg.alpha < 0.01) continue;
        if (![NSStringFromClass([w class]) isEqualToString:@"SBMainSwitcherWindow"] || !DMSMStripIsMenuBar(fg)) continue;
        UIView *bar = fg.superview ?: fg;   // (the strip's whole bar: _UIStatusBar, as tall as the menu bar)
        if (CGRectContainsPoint(bar.bounds, [bar convertPoint:sp fromCoordinateSpace:screen.coordinateSpace])) return YES;
    }
    return NO;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchOnMenuBar(UITouch *t) {
    UIWindow *w = [t isKindOfClass:[UITouch class]] ? t.window : nil;
    if (!w) return NO;
    UIScreen *screen = w.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnMenuBar([w convertPoint:[t locationInView:w] toCoordinateSpace:screen.coordinateSpace], screen);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureOnMenuBar(UIGestureRecognizer *g) {
    UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? g.view : nil;
    if (!v.window) return NO;
    UIScreen *screen = v.window.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnMenuBar([v convertPoint:[g locationInView:v] toCoordinateSpace:screen.coordinateSpace], screen);
}
// ---- a touch on the Dock is the Dock's (1.8.9, GitHub #20, the second report) ----
// Stage Manager's window gestures -- the tap and the pointer's click that bring a window forward, the live resize, the window drag -- live in the system
// gesture window and see every touch on the screen; they ask only which window card lies under the point. Apple's Dock hides where windows overlap it,
// ours stays over them (a window may sit behind it, as on a Mac): a tap on a Dock icon over a window behind another also brought that window forward,
// with the app the icon opened ("tapping one of the three Dock icons on the left changes the two windows, the others do not": a Settings window under
// them, Safari in front). As the menu bar's (DMSMScreenPointOnMenuBar): a point the Dock takes -- a shown Dock window on that screen (the iPad's or a
// TV's, its root passes every other point through) hit there -- is no window's. Debug /tmp/msb-sm-docktouch-asbuilt: as built before.
static BOOL DMSMScreenPointOnDock(CGPoint sp, UIScreen *screen) {
    if (!screen || DMTestFlag("/tmp/msb-sm-docktouch-asbuilt") || !isfinite(sp.x) || !isfinite(sp.y)) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || !w.userInteractionEnabled || (w.screen ?: [UIScreen mainScreen]) != screen) continue;
        if (![NSStringFromClass([w class]) hasPrefix:@"SBFloatingDock"]) continue;
        UIView *hit = [w hitTest:[w convertPoint:sp fromCoordinateSpace:screen.coordinateSpace] withEvent:nil];
        if (hit && hit != w) return YES;
    }
    return NO;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchOnDock(UITouch *t) {
    UIWindow *w = [t isKindOfClass:[UITouch class]] ? t.window : nil;
    if (!w) return NO;
    UIScreen *screen = w.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnDock([w convertPoint:[t locationInView:w] toCoordinateSpace:screen.coordinateSpace], screen);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureOnDock(UIGestureRecognizer *g) {
    UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? g.view : nil;
    if (!v.window) return NO;
    UIScreen *screen = v.window.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnDock([v convertPoint:[g locationInView:v] toCoordinateSpace:screen.coordinateSpace], screen);
}
// The Dock as drawn: a point on a shown Dock's platter (SpringBoard's SBFloatingDockPlatterView, the icons on it) of that screen. The Dock window
// takes touches a little above its platter too (17.5.1: some 17 pt, its icon list's band) -- where a window ending at the Dock's line keeps the lower
// part of its corners' resize zone.
static BOOL DMSMScreenPointOnDockPlatter(CGPoint sp, UIScreen *screen) {
    if (!screen || DMTestFlag("/tmp/msb-sm-docktouch-asbuilt") || !isfinite(sp.x) || !isfinite(sp.y)) return NO;
    Class platter = objc_getClass("SBFloatingDockPlatterView");
    if (!platter) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || !w.userInteractionEnabled || (w.screen ?: [UIScreen mainScreen]) != screen) continue;
        if (![NSStringFromClass([w class]) hasPrefix:@"SBFloatingDock"]) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (NSUInteger i = 0; i < todo.count && i < 2000; i++) {
            UIView *v = todo[i];
            if (v.hidden || v.alpha < 0.01) continue;
            if ([v isKindOfClass:platter]) { if (CGRectContainsPoint(v.bounds, [v convertPoint:sp fromCoordinateSpace:screen.coordinateSpace])) return YES; continue; }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return NO;
}
// ... where a gesture went down, on the Dock as drawn: a pan's point less its travel (its recogniser begins only past its hysteresis, the finger by then
// elsewhere -- a corner drag of a window above the Dock whose first move goes onto the Dock is the window's; one that starts on a Dock icon over a
// corner is the Dock's), as the window drag's start (DMSMUnpinBegin); any other recogniser where it is.
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureStartOnDock(UIGestureRecognizer *g) {
    UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? g.view : nil;
    if (!v.window) return NO;
    UIScreen *screen = v.window.screen ?: [UIScreen mainScreen];
    CGPoint p = [g locationInView:v];
    if ([g isKindOfClass:[UIPanGestureRecognizer class]]) {
        CGPoint t = [(UIPanGestureRecognizer *)g translationInView:v];
        if (isfinite(t.x) && isfinite(t.y)) p = CGPointMake(p.x - t.x, p.y - t.y);
    }
    return DMSMScreenPointOnDockPlatter([v convertPoint:p toCoordinateSpace:screen.coordinateSpace], screen);
}
// ---- a full-screen window under windows (1.8.1, GitHub #10, KT: as Aerial and Zetsu) ----
// With Aerial, Zetsu and MilkyWay4 a full-screen app stays behind the windows over it when it is tapped: they stay in view, and the full-screen app
// gets the menu bar and the keyboard (DMRaiseStageForBundle: "reclaimed the status bar"); its Dock icon, the Mac Switcher, Command-Tab or the Window
// menu bring it over them, and a window goes with its own lights. With this engine a full-screen window is one of its stage's windows, in front or
// behind by interaction order, and Stage Manager's own tap brought it over the small window in front of it (iPad 2 16.7.7: "DismissSwitcher-
// Noninteractive" with it activating; ours at the lift as well). Now a touch on it where no window in front covers it is its own: Stage Manager's tap
// and click that bring a window forward pass over it, and at the lift of a tap it becomes the active window -- the menu bar's app, the lights, the
// menus (DMSMFrontWindowKey) -- without moving, and SpringBoard's own focus request for its scene, what a tap in it makes, gives it the keyboard. A
// tap on a window in front, or any window brought forward (DMSMBringToFront: the Dock, a launch, the Mac Switcher, Command-Tab, the Window menu),
// makes that one active again; so does a new window in front or the full-screen window leaving full screen. A plain window behind another still
// comes forward with a tap, on every engine. Debug /tmp/msb-sm-fullfront-asbuilt: a tap brings the full-screen window forward, as before.
MSBD_STAGE_MODULE_SHARED NSString *gSMFullActiveOver;   // (the window in front of it then -- another window coming to the front ends it; gSMFullActive: that full-screen window, its key)
static BOOL DMSMCardCoveredAt(UIView *card, CGPoint at, UIView *space);   // (SMResizeEdges.h)
// The stage's full-screen window when a window of its stage is in front of it (newer), else nil.
MSBD_STAGE_MODULE_SHARED NSString *DMSMFullScreenUnderWindows(void) {
    if (DMTestFlag("/tmp/msb-sm-fullfront-asbuilt")) return nil;
    NSString *fk = DMSMFullScreenKey();
    NSDictionary *map = fk.length ? DMSMStageItemsMap(DMSMFrontStage()) : nil;
    long long times[64]; int n = 0, at = -1;
    for (id it in map) {
        if (n >= 64) return nil;
        NSString *k = DMSMItemKey(it);
        if (k && [k isEqualToString:fk]) at = n;
        times[n++] = DMSMAttrTimeOr(map[it], 0);
    }
    return at >= 0 && n > 1 && !MSBDSMNewestAlone(times, n, at) ? fk : nil;
}
// A touch at that screen point is the full-screen window's own: it is under windows (above), and none of them covers it there. Not in its display's
// App Switcher (1.8.7: the card's own display's switcher, not the last event of any -- DMSMCardInSwitcher).
static BOOL DMSMFullScreenOwnAt(CGPoint sp, UIScreen *screen) {
    NSString *fk = DMSMFullScreenUnderWindows();
    UIView *card = fk ? DMSMCardFor(fk) : nil;
    if (!card.window || (card.window.screen ?: [UIScreen mainScreen]) != screen || DMSMCardInSwitcher(card)) return NO;
    CGPoint p = [card convertPoint:sp fromCoordinateSpace:screen.coordinateSpace];
    return CGRectContainsPoint(card.bounds, p) && !DMSMCardCoveredAt(card, p, card);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureFullScreenOwn(UIGestureRecognizer *g) {
    UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? g.view : nil;
    if (!v.window) return NO;
    UIScreen *screen = v.window.screen ?: [UIScreen mainScreen];
    return DMSMFullScreenOwnAt([v convertPoint:[g locationInView:v] toCoordinateSpace:screen.coordinateSpace], screen);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchFullScreenOwn(UITouch *t) {
    UIWindow *w = [t isKindOfClass:[UITouch class]] ? t.window : nil;
    if (!w) return NO;
    UIScreen *screen = w.screen ?: [UIScreen mainScreen];
    return DMSMFullScreenOwnAt([w convertPoint:[t locationInView:w] toCoordinateSpace:screen.coordinateSpace], screen);
}
// The full-screen window tapped behind the windows becomes the active one, where it is.
MSBD_STAGE_MODULE_SHARED void DMSMFullScreenActivate(NSString *key) {
    DMBarFrontInUseUser(DMSMStageDisplayIdentity(DMSMStageOf(key)), @"a full-screen window tapped behind the windows");   // (B81: its display in use first: the window in front there is read below)
    gSMFullActive = [key copy]; gSMFullActiveOver = [DMSMNewestKeyNow() copy];
    DMSnapForgetSMFront();
    DM_FEATURE_MARK("sm-full-screen-active-behind");
    NSString *uid = DMSMKeyUid(key);
    id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance"), scene = nil;
    SEL byID = NSSelectorFromString(@"sceneWithIdentifier:");
    if ([uid hasPrefix:@"sceneID:"] && [mgr respondsToSelector:byID]) scene = ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, uid);   // (that window's own scene, M-2)
    BOOL keys = DMKBUserFocusRequest(DMKeyboardFocusController(), scene ?: DMKBSceneForApp(DMSMKeyBundle(key)), @"MacStatusBar: the full-screen window behind the windows was tapped");
    DMLog([NSString stringWithFormat:@"[smengine] %@ (full screen, windows in front of it) tapped: it stays behind them, the active window now%@", DMSMKeyText(key), keys ? @" with the keyboard" : @" (its keyboard focus could not be asked)"]);
    DMSMRefreshBars();
    for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout];
}
static NSString *gSMPendingBundle;   // (the window touched: its key)
// The view a touch is for, top window first. UIKit's own choice when it made one in a real window: the touch's window and view (a touch UIKit gave
// the Dock, the menu bar, a menu or Control Center stays theirs). Only when it went to the system gesture window (or none): OUR hit test, over the
// windows that can hold a window card or sit above one -- with the touch's real event (no touch and no event at the start of Stage Manager's own window
// drag and for overlapping title bars, 1.8.9 B114: the windows hit-tested are these known ones all the same). It used to hit-test EVERY SpringBoard window with no event
// (review S5: native M1/M2 SpringBoard has windows the iPad 2 never had -- Pencil hover, the Stage Manager strip -- whose hit tests may rely on it).
static UIView *DMSMTouchTarget(UITouch *x, UIEvent *event, UIScreen *screen, CGPoint p) {
    UIWindow *tw = x.window;
    NSString *twc = tw ? NSStringFromClass([tw class]) : nil;
    if (tw && ![twc isEqualToString:@"_UISystemGestureWindow"]) {
        UIView *v = x.view;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smtouch] UIKit: %@ > %@", twc, NSStringFromClass([v class])]);
        return v;
    }
    // (the windows a window card lives in or that can sit above one on 16.7.7: the switcher, the Dock, the status bar, Control Center, the Cover
    //  Sheet, banners, alerts, SpringBoard's own keyboards -- and ours: menus, panels, questions, alerts (MSB... / DM... / plain UIWindow))
    static NSSet<NSString *> *known;
    if (!known) known = [NSSet setWithObjects:@"SBMainSwitcherWindow", @"SBFloatingDockWindow", @"UIStatusBarWindow", @"SBControlCenterWindow", @"SBCoverSheetWindow",
                         @"SBBannerWindow", @"SBMedusaHostedKeyboardWindow", @"SBHomeScreenWindow", @"SBSwitcherWindow", @"UITextEffectsWindow", @"UIRemoteKeyboardWindow", nil];
    if (DMSBUseSTUI() && ![known containsObject:DMSBName("UIStatusBarWindow")]) known = [known setByAddingObject:DMSBName("UIStatusBarWindow")];   // (iPadOS 17+: SBStatusBarWindow)
    NSMutableArray<UIWindow *> *wins = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || !w.userInteractionEnabled || (w.screen ?: [UIScreen mainScreen]) != screen) continue;   // (the touched screen's, L3)
        NSString *wc = NSStringFromClass([w class]);
        BOOL ours = [w class] == [UIWindow class] || [wc hasPrefix:@"MSB"] || [wc hasPrefix:@"DM"];
        BOOL above = [wc containsString:@"Alert"] || [wc containsString:@"Banner"] || [wc containsString:@"TransientOverlay"];
        if (ours || above || [known containsObject:wc]) [wins addObject:w];
    }
    [wins sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : (a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame); }];
    UIView *hit = nil;
    for (UIWindow *w in wins) {
        hit = [w hitTest:[w convertPoint:p fromCoordinateSpace:screen.coordinateSpace] withEvent:event];
        if (hit) break;
    }
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smtouch] %@: ours over %lu windows > %@ in %@", twc ?: @"no window", (unsigned long)wins.count, NSStringFromClass([hit class]), NSStringFromClass([hit.window class])]);
    return hit;
}
MSBD_STAGE_MODULE_SHARED void DMSMActivateOnTouch(UIEvent *event) {
    DM_FEATURE_MARK("sm-activate-on-touch");
    if (MSBDGuidedAccessActive()) { gSMPendingTouch = nil; gSMPendingBundle = nil; return; }   // (Guided Access: no other window comes forward, 1.3.7 audit M-7)
    for (UITouch *x in event.allTouches) {
        if (x.type != UITouchTypeDirect && x.type != UITouchTypePencil) continue;   // (the Pencil too: its tap on a window behind left that one behind, 693)
        if (x.phase == UITouchPhaseBegan && !gSMPendingTouch) {
            if (!gSMBars.count) return;
            UIScreen *screen = x.window.screen ?: [UIScreen mainScreen];
            CGPoint p = [x.window convertPoint:[x locationInView:x.window] toCoordinateSpace:screen.coordinateSpace];
            // (a key tap is never a touch in the window under the keyboard -- the keyboard is drawn by the app, so SpringBoard's hit test found the
            //  card below it: that window came forward and the keyboard closed, logic test K2)
            if (gSMKeyboardShown && screen == [UIScreen mainScreen] && CGRectContainsPoint(gSMKeyboardFrame, p)) continue;
            // (not in the App Switcher, and not a Home Screen swipe from the bottom edge: a card swiped away or a stage left for Home came back,
            //  logic review L7)
            if (DMSwitcherVisible() || p.y > screen.bounds.size.height - 24.0) continue;
            if (gMSWOpen || gMSWSwitching) continue;   // (the Mac Switcher's view or a desktop sliding in is over the cards: the touch is theirs)
            UIView *hit = DMSMTouchTarget(x, event, screen, p);
            // (a touch on our own title bar is the title bar's: its lights close or minimize the window, its tap and drag bring it forward
            //  themselves -- activating it here as well brought a closed or minimized window straight back, logic review L8)
            BOOL onBar = NO; for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMSMTitleBar class]]) { onBar = YES; break; }
            if (onBar) continue;
            UIView *card = DMSMCardOfView(hit);
            NSString *bundle = card ? DMSMCardKey(card) : nil;   // (the window: a touch in another window of the front app brings that one forward, M-2)
            if (!bundle.length || [bundle isEqualToString:DMSMFrontWindowKey()]) continue;
            gSMPendingTouch = x; gSMPendingBundle = bundle; gSMPendingAt = p; gSMPendingSince = CACurrentMediaTime(); gSMPendingOnBar = DMSMScreenPointOnMenuBar(p, screen);
        } else if (x == gSMPendingTouch && (x.phase == UITouchPhaseEnded || x.phase == UITouchPhaseCancelled)) {
            NSString *bundle = gSMPendingBundle;
            gSMPendingTouch = nil; gSMPendingBundle = nil;
            if (x.phase == UITouchPhaseCancelled || [bundle isEqualToString:DMSMFrontWindowKey()]) continue;   // (a tap Stage Manager already took, or a cancelled touch)
            int what;
            {   // (a tap, not a slide or a long press, and not on the menu bar; a full-screen window under windows stays behind them: common/TapRule.h)
                UIScreen *screen = x.window.screen ?: [UIScreen mainScreen];
                CGPoint p = [x.window convertPoint:[x locationInView:x.window] toCoordinateSpace:screen.coordinateSpace];
                double moved = hypot(p.x - gSMPendingAt.x, p.y - gSMPendingAt.y), secs = CACurrentMediaTime() - gSMPendingSince;
                if (DMTestFlag("/tmp/msb-sm-slide-raises") && !gSMPendingOnBar) moved = secs = 0.0;   // (debug: as before 1.8.1)
                what = MSBDSMTouchOutcome(gSMPendingOnBar, [bundle isEqualToString:DMSMFullScreenUnderWindows()], moved, secs);
                if (what == kMSBDSMTouchNothing) {
                    if (gSMPendingOnBar) DM_FEATURE_MARK("sm-menubar-touch-not-window"); else DM_FEATURE_MARK("sm-slide-not-forward");
                    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smengine] %@ stays where it is: the touch %@ (moved %.0f pt in %.2f s)", DMSMKeyText(bundle), gSMPendingOnBar ? @"was on the menu bar" : @"in it was no tap", moved, secs]);
                    continue;
                }
            }
            if (DMSwitcherVisible() || !DMFrontApp()) continue;   // (the App Switcher or the Home Screen came up meanwhile, L7)
            if (what == kMSBDSMTouchActiveInPlace) { NSString *k = [bundle copy]; dispatch_async(dispatch_get_main_queue(), ^{ DMSMFullScreenActivate(k); }); continue; }   // (it stays behind them: above)
            dispatch_async(dispatch_get_main_queue(), ^{ DMSMBringToFront(bundle); DMLog([NSString stringWithFormat:@"[smengine] %@ brought forward by a touch in it", DMSMKeyText(bundle)]); });
        }
    }
}
// B81: a pointer's click in a window makes its display the one in use, as a click does on a Mac -- also in a window already in front there, which
// Stage Manager's own click leaves as it is (no transition: the other display's app stayed the active one, B69). A click in a window behind
// is Stage Manager's own as before (its transition makes that display's stage the most recent); a finger's tap does it as it lifts (above:
// DMSMBringToFront). Not on the menu bar (a full-screen window's strip is the bar there), not on our title bar (its tap and drag bring the window
// forward themselves, and its lights act without making the window active, as a Mac's on a window behind), not in an App Switcher or the Mac
// Switcher. Nothing with the iPad alone.
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMBarFrontInUsePress(UIEvent *event) {
    for (UITouch *x in event.allTouches) {
        if (x.type != UITouchTypeIndirectPointer || x.phase != UITouchPhaseBegan || !x.window) continue;
        if (DMBarFrontSkipped() || DMDispScreens().count < 2) return;
        UIScreen *screen = x.window.screen ?: [UIScreen mainScreen];
        CGPoint p = [x.window convertPoint:[x locationInView:x.window] toCoordinateSpace:screen.coordinateSpace];
        if (DMSwitcherVisible() || gMSWOpen || gMSWSwitching || DMSMScreenPointOnMenuBar(p, screen)) return;
        UIView *hit = DMSMTouchTarget(x, event, screen, p);
        for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMSMTitleBar class]]) return;
        if (!DMSMCardKey(DMSMCardOfView(hit)).length) return;
        DMBarFrontInUseUser(DMSMIdentityOfScreen(screen), @"a click in a window there");
        return;
    }
}
// ---- several windows at once: the Window menu's Fit to Window and Swap rows, with Stage Manager as the engine ----------------------------------------
static void DMSMLogCorners(void) {
        for (DMSMTitleBar *bar in gSMBars) {
            UIView *card = bar.card; if (!card.window) continue;
            SBAppSwitcherPageView *page = DMSMPageViewOf(card);
            NSMutableString *o = [NSMutableString stringWithFormat:@"[smcorners] %@ bar %d r %.1f; page %p masked %llu layer r %.1f m %lu", DMSMCardBundle(card), !bar.hidden, bar.layer.cornerRadius, page, page ? [page maskedCorners] : 0, page.layer.cornerRadius, (unsigned long)page.layer.maskedCorners];
            for (UIView *v in page.subviews) [o appendFormat:@" | %@ layer r %.1f m %lu clips %d", NSStringFromClass([v class]), v.layer.cornerRadius, (unsigned long)v.layer.maskedCorners, v.clipsToBounds];
            DMLog(o);
        }
}
// Our resize grips on a window card (Settings > Resize Handles = Mac): the two bottom corners, as with our other engines; Stage Manager's own
// grabbers (white, and the ones that pop up on a touch) stay invisible -- SBAppResizeGrabberView below. Apple's resize gesture stays.
static char kSMGripLKey, kSMGripRKey;
static void DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show) {
    BOOL dark = card.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    for (int side = 0; side < 2; side++) {
        char *key = side == 0 ? &kSMGripLKey : &kSMGripRKey;
        UIView *grip = objc_getAssociatedObject(card, key);
        BOOL allow = !gDMShowHandlesSMCardFn || gDMShowHandlesSMCardFn(card);
        if (!show || !allow || gSMAppleHandles) { grip.hidden = YES; continue; }
        if (!grip) {
            grip = DMMakeResizeGrip();
            objc_setAssociatedObject(card, key, grip, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [card addSubview:grip];
        }
        CGFloat W = card.bounds.size.width, H = card.bounds.size.height, c = kSMCornerR;
        grip.hidden = NO;
        grip.backgroundColor = DMResizeGripColorFor(bundle, dark);
        grip.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);   // "/" bottom-left, "\" bottom-right
        grip.center = CGPointMake(side == 0 ? c : W - c, H - c);
        [card bringSubviewToFront:grip];
    }
}
// Our title bar and our grips over SpringBoard's own views of the card, at every layout of the card. SpringBoard puts its own views back on top
// when it updates a card: on iPadOS 16.7.7 (the iPad 2, read with its view tree, 15 Nov) a window's card had its content -- the swipe-to-close
// scroll view holding the window's page -- moved over ours at its launch and, on every card, at each change of the front window (a minimize, a
// restore from the Dock, a window back from its hidden stage did the same in the device check). Only the bar was raised again at the card's next
// layout; the grips were raised only when they were placed again (a size, window, scale or look change: DMSMChrome's change check), so from the
// first front change on they stayed under the window's content, there but unseen, on every window, until a Resize Handles, Tint Resize Handles or
// Dark Mode change placed them again (KT's grips gone, the iPad 2's check of 1.8.7.5~a02; so since the per-frame work was cut down, 29 Sep:
// before, every layout placed them). The views ours are in are read, not the card's: the card hands the views added to it to an inner clipping
// view (_SBFActualClippingView) and its own -subviews is that view. Nothing is moved while ours are the last of them already, in DMSMPlaceGrips's
// order (the bar, then the two grips).
static void DMSMChromeOnTop(UIView *card, UIView *bar) {
    UIView *box = bar.superview;
    if (!box) return;
    UIView *ours[3]; int k = 0;
    ours[k++] = bar;
    for (int side = 0; side < 2; side++) {
        UIView *g = objc_getAssociatedObject(card, side == 0 ? &kSMGripLKey : &kSMGripRKey);
        if (g && g.superview == box) ours[k++] = g;
    }
    NSArray<UIView *> *subs = box.subviews;
    NSUInteger n = subs.count;
    BOOL onTop = n >= (NSUInteger)k;
    for (int i = 0; onTop && i < k; i++) if (subs[n - k + i] != ours[i]) onTop = NO;
    if (onTop) return;
    BOOL gripsUnder = NO;   // (a view of SpringBoard's above a shown grip: what the user saw -- logged)
    for (int i = 1; i < k && !gripsUnder; i++) {
        if (ours[i].hidden) continue;
        for (NSUInteger j = [subs indexOfObjectIdenticalTo:ours[i]] + 1; j < n; j++) {
            UIView *v = subs[j];
            if (v != ours[0] && v != ours[1] && v != ours[k - 1]) { gripsUnder = YES; break; }
        }
    }
    for (int i = 0; i < k; i++) [box bringSubviewToFront:ours[i]];
    if (!gripsUnder) return;
    DM_FEATURE_MARK("sm-grips-over-content");
    DMLog([NSString stringWithFormat:@"[grips] %@: SpringBoard's own views were over its resize grips -- the title bar and grips on top again", DMSMCardBundle(card) ?: @"?"]);
}
// Every engine's resize grips follow their colour's inputs at once. A window's grips take their colour from Tint Resize Handles, light or dark,
// and the tint its app reports (DMResizeGripColorFor; MacAppBridge sets the app's tint as a notify state when the app becomes active and every
// 4 s while it is, with no post). Each engine set that colour only in a pass of its own: Zetsu's every tick (DMZetsuMacShape), Aerial 5's theme
// tick (light or dark at the next tick, the rest within a second), Aerial 3's and MilkyWay4's only at their window's next layout (DMStyleStage,
// DMRestyleWindowButtons), the Stage Manager engine's at its card's layout (a setting or a style change lays the cards out since 1.8.7.5, audit
// L41; an app's tint coming in late waited for the next one). So the same switch reached the open windows at once on one engine and only after a
// move or a resize on another (1.8.7.5, review of audit track f, finding 3). Now the 0.2 s watcher gives every shown grip of every engine the
// colour its own pass gives it -- the same function, the same light or dark, the same app -- when it has another; nothing else of the window is
// touched. A window's grips as its engine's pass keeps them, the shown ones:
static NSArray<UIView *> *DMWindowedGripsOf(UIView *w) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    for (int side = 0; side < 2; side++) {
        UIView *g = objc_getAssociatedObject(w, side == 0 ? kStageGripBLKey : kStageGripBRKey);   // (Aerial 3.0: on the stage, DMStyleStage)
        if (g && !g.hidden) [out addObject:g];
        for (int e = 0; e < 2; e++) {   // (Aerial 5: DMAerial5Theme; Zetsu: DMZetsuMacShape -- the grip in a box of ours)
            UIView *box = objc_getAssociatedObject(w, e == 0 ? (side == 0 ? kA5GripBLKey : kA5GripBRKey) : (side == 0 ? kZetsuGripLKey : kZetsuGripRKey));
            UIView *in = box && !box.hidden ? box.subviews.firstObject : nil;
            if (in && !in.hidden) [out addObject:in];
        }
    }
    Class mw = objc_getClass("AXWindowView");   // (MilkyWay4: on its size changer, DMRestyleWindowButtons)
    if (mw && [w isKindOfClass:mw]) {
        UIView *sc = nil; @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id e) {}
        UIView *g = [sc isKindOfClass:[UIView class]] ? objc_getAssociatedObject(sc, kMWGripKey) : nil;
        if (g && !g.hidden) [out addObject:g];
    }
    return out;
}
MSBD_STAGE_MODULE_SHARED void DMWindowedGripsFollow(void) {
    NSUInteger n = 0;
    if (DMSMEngine()) {   // (our Stage Manager engine: the cards' grips, coloured as DMSMPlaceGrips does -- the card's own light or dark)
        for (UIView *card in gSMCards.allObjects) {
            if (!card.window) continue;
            NSMutableArray<UIView *> *gs = [NSMutableArray array];
            for (int side = 0; side < 2; side++) { UIView *g = objc_getAssociatedObject(card, side == 0 ? &kSMGripLKey : &kSMGripRKey); if (g && !g.hidden) [gs addObject:g]; }
            if (!gs.count) continue;
            UIColor *c = DMResizeGripColorFor(DMSMCardBundle(card), card.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
            BOOL took = NO;
            for (UIView *g in gs) if (![g.backgroundColor isEqual:c]) { g.backgroundColor = c; took = YES; }
            if (took) n++;
        }
    } else if (DMActiveEngine() != DMEngineNone && DMWindowWorkNeeded()) {   // (Aerial 3 and 5, Zetsu, MilkyWay4: every desktop's windows)
        BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;   // (as each of their passes reads it)
        for (UIView *w in DMAerialStagesAll()) {
            NSArray<UIView *> *gs = DMWindowedGripsOf(w);
            if (!gs.count) continue;
            UIColor *c = DMResizeGripColorFor(DMStageBundle(w), dark);
            BOOL took = NO;
            for (UIView *g in gs) if (![g.backgroundColor isEqual:c]) { g.backgroundColor = c; took = YES; }
            if (took) n++;
        }
    }
    if (!n) return;
    DM_FEATURE_MARK("grips-follow-colour");
    DMLog([NSString stringWithFormat:@"[grips] %lu window(s): resize grips in the colour Tint Resize Handles, light or dark and the app's tint give now", (unsigned long)n]);
}
// Our title bar's place on a window card. iPadOS 17 and 18 put the window's content (its SBAppSwitcherPageView) inside the card's swipe-to-close
// scroll view (SBFluidSwitcherTouchPassThroughScrollView): SpringBoard rounds that scroll view's frame to half a point but keeps the page's exact
// offset inside it, so the content starts up to 0.25 pt below or above the card's top edge, depending on the window's height (measured 26 Oct:
// -0.258 to +0.246 pt over ten heights on the 17.5 iPad; +0.22 pt for the A12Z's default window). A bar on the card's edge left that sliver open
// below it: wherever the layers are not snapped to whole pixels -- the iPad turned to landscape, both iPads -- the window's background showed
// through as a thin dark line between the bar and the window (KT, 25 Oct; 17.5 landscape: one column (40,40,41) between bar (28,28,29) and a
// light window). So on 17/18 the bar sits on the content's own top edge and reaches one pixel into it: bar and window are one piece. Only
// SpringBoard's rounding is followed (a page moved further, as by a swipe, is not); 15/16: exactly as before.
static const void *kSMBarPageTopKey = &kSMBarPageTopKey;
static CGRect DMSMBarFrame(UIView *card) {
    CGFloat w = card.bounds.size.width;
    if (DMSMLayoutGen() != 17) return CGRectMake(0, -kSMBarH, w, kSMBarH);
    UIView *page = (UIView *)DMSMPageViewOf(card);
    CGFloat top = page ? [page convertRect:page.bounds toView:card].origin.y : 0.0;
    if (DMSMGestureLive()) {   // (during a live resize the card moves at 120 Hz while the scene's page trails behind: keep the settled offset so the bar never jitters)
        NSNumber *kept = card ? objc_getAssociatedObject(card, kSMBarPageTopKey) : nil;
        top = kept ? kept.doubleValue : (!isfinite(top) || fabs(top) > 0.35 ? 0.0 : top);
    } else {
        if (!isfinite(top) || fabs(top) > 1.0) top = 0.0;
        if (card) objc_setAssociatedObject(card, kSMBarPageTopKey, @(top), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat scale = card.window.screen.scale > 0 ? card.window.screen.scale : [UIScreen mainScreen].scale;
    DM_FEATURE_MARK("sm-bar-on-content-17");
    return CGRectMake(0, top - kSMBarH, w, kSMBarH + 1.0 / MAX(1.0, scale));
}
// ... and, while the menu bar shows over its window at the top edge, slid down with the bar (1.8.8.4, DMAutoHideSMSlideBars below): part of the bar's
// frame, which every layout of the card sets again (a transform would only be undone with it), worked out from where the card is at each layout, so
// a resize, a turn or a request that moves the window takes its title bar along (BarAutoHide.h MSBDBarAHTitleSlide, every engine's rule). Not on a
// card scaled in the App Switcher (it takes no touch there), not on a TV, not while its drag is going on. gSMSlideBarH: the bar's height while it shows
// over windows with auto-hide on (DMStatusBarMoveWindows), else 0 -- then nothing is worked out.
static CGFloat gSMSlideBarH = 0;
static BOOL DMAutoHideSMBarDragged(UIView *bar);
// (its own function, not inlined into DMSMBarFrameNow: a crash in the slide is the auto-hide's -- crash rule ^_?DMAutoHide, Automatically Hide and Show
//  the Menu Bar turned off --, not the whole window code's; DMAutoHideSMBake the same, not the title bar's drag. Review of 1.8.8.4)
__attribute__((noinline)) static CGFloat DMAutoHideSMSlideFor(UIView *card, UIView *bar);
static CGFloat DMAutoHideSMSlideFor(UIView *card, UIView *bar) {
    if (!(gSMSlideBarH > 0) || !bar.userInteractionEnabled || !card.window || DMAutoHideSMBarDragged(bar)) return 0.0;
    UIScreen *main = [UIScreen mainScreen];
    if ((card.window.screen ?: main) != main) return 0.0;
    CGRect c = [card convertRect:card.bounds toCoordinateSpace:main.coordinateSpace];   // (the window's card on the screen: the whole window starts our bar above it)
    return MSBDBarAHTitleSlide(CGRectGetMinY(c) - kSMBarH, gSMSlideBarH, MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight()) - 1.0, YES);
}
static CGRect DMSMBarFrameNow(UIView *card, UIView *bar) {
    CGRect f = DMSMBarFrame(card);
    f.origin.y += DMAutoHideSMSlideFor(card, bar);
    return f;
}
// A title bar's window card: the one whose layout placed it last (DMSMChrome: bar.card), while the bar is still in it -- anywhere under it, not as its
// direct subview: the card hands the views added to it to its inner clipping view (_SBFActualClippingView, DMSMChromeOnTop), so a title bar's
// superview is never its card on the iPad. Asked as "superview == card", every show and hide of the menu bar moved no title bar and a title bar slid
// down by a card's layout was never taken back (1.8.8.4's first device passes, iPadOS 16.7.7, 17.5.1 and 18.5; a test card holding the bar itself hid it).
static UIView *DMAutoHideSMCardOf(UIView *bar) {
    if (![bar isKindOfClass:[DMSMTitleBar class]]) return nil;
    UIView *card = ((DMSMTitleBar *)bar).card;
    return card && [bar isDescendantOfView:card] ? card : nil;
}
static CGFloat DMAutoHideSMSlideDrawn(UIView *bar) {   // (how far a title bar is slid down as it is drawn now: its frame against its place)
    UIView *card = DMAutoHideSMCardOf(bar);
    if (!card) return 0.0;
    CGFloat d = bar.frame.origin.y - DMSMBarFrame(card).origin.y;
    return isfinite(d) && d > 0.25 ? d : 0.0;
}
MSBD_STAGE_MODULE_SHARED void DMSMChrome(UIView *card) {
    DMSMHoldGrowingCard(card);   // (a window growing out of its Dock icon: its card stays out of sight -- DMSMGrowFromDock)
    DMSMTitleBar *bar = objc_getAssociatedObject(card, kSMBarKey);
    if (DMSMEngine()) {   // (the app's own status bar copy is our menu bar only while the card is full screen: on a change, walk the card once and re-apply)
        static char kFullKey;
        BOOL fullNow = DMSMInFullScreenCard(card);
        NSNumber *was = objc_getAssociatedObject(card, &kFullKey);
        if (!was || was.boolValue != fullNow) {
            objc_setAssociatedObject(card, &kFullKey, @(fullNow), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (was) {
                Class fgc = DMSBClass("_UIStatusBarForegroundView");
                NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:card];
                while (todo.count) {
                    UIView *v = todo.lastObject; [todo removeLastObject];
                    if (fgc && [v isKindOfClass:fgc]) { [(_UIStatusBarForegroundView *)v dm_layoutLogo]; if (fullNow && v.alpha < 1.0) { gDMHoldOwnAlpha = YES; v.alpha = 1.0; gDMHoldOwnAlpha = NO; } continue; }
                    [todo addObjectsFromArray:v.subviews];
                }
            }
        }
    }
    NSString *bundle = DMSMCardBundle(card);
    BOOL inSwitcherWindow = [NSStringFromClass([card.window class]) isEqualToString:@"SBMainSwitcherWindow"];
    if (bundle && inSwitcherWindow && DMSMEngine()) { if (!gSMCards) gSMCards = [NSHashTable weakObjectsHashTable]; [gSMCards addObject:card]; }
    BOOL want = DMSMEngine() && bundle && !DMTestFlag("/tmp/msb-sm-nochrome") && inSwitcherWindow;
    // (a window's card in iPadOS's App Switcher keeps its title bar, scaled with the card, as a window keeps its title bar in Mission Control on a
    //  Mac (1.8.1 item 7, KT: the cards had none, and the bars came back with a jump on the way out of the App Switcher). There it is the card's:
    //  a tap on it opens the card (no light acts), and the resize grips go. Debug /tmp/msb-sm-cards-nobar: no bar on the cards, as before)
    BOOL scaled = NO, full = NO;
    if (want) {   // (full screen: no title bar, like a Mac window in full screen)
        CGAffineTransform tr = card.transform;
        full = DMSMCardIsFullSize(card);   // (both sides: a full-width window -- Top Half -- is still a window)
        // (scaled in its display's App Switcher only: a background window Stage Manager shrinks is still a window with its bar and grips; 1.8.7:
        //  the card's own display's switcher, not the last event of any -- DMSMCardInSwitcher)
        scaled = (fabs(tr.a - 1.0) > 0.02 || fabs(card.layer.presentationLayer.transform.m11 - 1.0) > 0.05) && DMSMCardInSwitcher(card);
        if (full || (scaled && DMTestFlag("/tmp/msb-sm-cards-nobar"))) want = NO;
    }
    if (want && DMSMCardGoesHome(card)) { DMSMFadeBar(bar); return; }   // (its display's Home Screen itself: the window is leaving into its icon -- DMSMBarsForEnvironment)
    if (!want) {
        BOOL wasShown = bar && !bar.hidden;
        bar.hidden = YES;
        DMSMPlaceGrips(card, nil, NO);
        if (wasShown) DMSMShapeCard(card, nil);
        // (its lights went with its title bar: the menu bar has them now, DMSMKeepsTitleBar)
        if (wasShown && full) dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
        return;
    }
    BOOL wasShown = bar && !bar.hidden;
    if (!bar) {
        bar = [[DMSMTitleBar alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(card, kSMBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [card addSubview:bar];
        if (!gSMBars) gSMBars = [NSHashTable weakObjectsHashTable];
        [gSMBars addObject:bar];
        if (gSMBars.count == 1) DMSM17DiagSoon();   // (iPadOS 17 diagnostics: the first title bar on a window card)
    }
    // (this runs on every layout of the card -- every frame of a drag or an animation: only what changed is redone; the lights follow the front
    //  window through DMSMRefreshBars, logic test 29 Sep P2)
    NSString *key = DMSMCardKey(card);   // (its window: a card shown again for another window of the same app is another window, M-2)
    BOOL bundleChanged = ![bar.bundle isEqualToString:bundle] || !(key == bar.key || [key isEqualToString:bar.key]);
    bar.card = card; bar.bundle = bundle; bar.key = key; bar.hidden = NO;
    if (!wasShown || !objc_getAssociatedObject(card, &kSMShapedKey)) DMSMShapeCard(card, bar);
    static char kSMLaidSizeKey;
    NSValue *laid = objc_getAssociatedObject(card, &kSMLaidSizeKey);
    BOOL sizeChanged = !laid || !CGSizeEqualToSize(laid.CGSizeValue, card.bounds.size);
    if (sizeChanged) objc_setAssociatedObject(card, &kSMLaidSizeKey, [NSValue valueWithCGSize:card.bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    static char kSMCardScaledKey;
    BOOL scaledChanged = [objc_getAssociatedObject(card, &kSMCardScaledKey) boolValue] != scaled;
    if (scaledChanged) objc_setAssociatedObject(card, &kSMCardScaledKey, scaled ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // (and the grips' look as they are drawn -- Settings > Resize Handles, Tint Resize Handles, the app's tint once it comes in, Dark Mode: the colour
    //  they get, or none with Stage Manager's own handles or on a card in the App Switcher. Only the size, the window and the scale were compared,
    //  so the layout a settings change asks for (DMSMRefreshBars) left both sets of handles, or none, until a resize: 1.8.7.5, audit L41)
    static char kSMGripLookKey;
    id look = gSMAppleHandles ? @"stagemanager" : (scaled ? @"none" : DMResizeGripColorFor(bundle, card.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark));
    id lookWas = objc_getAssociatedObject(card, &kSMGripLookKey);
    BOOL lookChanged = !(look == lookWas || [look isEqual:lookWas]);
    if (lookChanged) objc_setAssociatedObject(card, &kSMGripLookKey, look, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!wasShown || sizeChanged || bundleChanged || scaledChanged || lookChanged) DMSMPlaceGrips(card, bundle, !scaled);
    if (bar.userInteractionEnabled == scaled) { bar.userInteractionEnabled = !scaled; if (scaled) DM_FEATURE_MARK("sm-switcher-card-bar"); }
    CGRect f = DMSMBarFrameNow(card, bar);   // (17/18: on the window content's own top edge -- above; slid down with the menu bar while it shows over it)
    if (!CGRectEqualToRect(bar.frame, f)) bar.frame = f;
    DMSMChromeOnTop(card, bar);   // (the bar and the grips over SpringBoard's own views of the card: it puts its content back on top, above)
    if (!wasShown || bundleChanged) [bar dm_updateLights];
    if (!wasShown && gSMGrowing.count) DMSMHoldGrowingCard(card);   // (a bar made or shown just now)
}
// 1.8.8.4 (engine parity, item 5): our title bars with the menu bar that hides itself, as Aerial's, Zetsu's and MilkyWay4's (the window stays, its title
// bar slides with the bar).
// While the bar hides itself a window can be at the screen's top edge, as on a Mac and with every engine. When the bar slides in over it, the window
// stays and its title bar slides down the bar's height with the bar, in lockstep (0.25 s, the bar's own curve), over the app's top strip, and back
// when the bar hides: BarAutoHide.h MSBDBarAHTitleSlide, the rule of the other engines' step (DMStatusBarMoveWindows). A title bar of a window card
// on the iPad's screen only (a TV keeps its bar's room: nothing is up there), shown, not scaled in the App Switcher (it takes no touch there), not
// full screen (it has none), not mid-drag. Its touches follow its frame: the card's hit test, DMSMTitleBarAt, the resize edges read the bar's own frame.
static BOOL DMAutoHideSMBarDragged(UIView *bar) {   // (its drag in progress: -dm_pan:'s recogniser began)
    for (UIGestureRecognizer *g in bar.gestureRecognizers)
        if ([g isKindOfClass:[UIPanGestureRecognizer class]] && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged)) return YES;
    return NO;
}
// The bar shows (h: its height) or hides: every title bar to its place, sliding in lockstep with the bar.
static void DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated) {
    gSMSlideBarH = show && DMSMFree() && h > 0 ? h : 0.0;
    if (!gSMBars.count) return;
    NSUInteger n = 0;
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        UIView *card = DMAutoHideSMCardOf(bar);   // (its card as its layout knows it: the bar is in the card's inner clipping view, not the card itself)
        if (!card || bar.hidden) continue;
        CGRect f = DMSMBarFrameNow(card, bar);
        if (gSMSlideBarH > 0) DMSMChromeOnTop(card, bar);   // (slid into the card's bounds: keep the bar above _killScrollView before the first tap)
        if (fabs(f.origin.y - bar.frame.origin.y) < 0.25) continue;
        void (^apply)(void) = ^{ bar.frame = f; };
        if (animated) [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:apply completion:nil];
        else [UIView performWithoutAnimation:apply];
        n++;
    }
    if (!n) return;
    DM_FEATURE_MARK("sm-autohide-title-slide");
    DMLog([NSString stringWithFormat:@"[autohide] Stage Manager: %lu title bars %@", (unsigned long)n, gSMSlideBarH > 0 ? @"slid down with the bar" : @"slid back up"]);
}
// A drag that starts on a title bar slid down with the bar: the slide goes (no slide while its drag goes on) and the window moves down by it, under the
// finger, then the drag as always -- as the other engines' DMAutoHideBake. -dm_pan: adds what this returns to the drag's travel (0: no slide).
// B107: a press rests on a title bar slid down with the bar (DMAutoHidePressHolds: the bar stays meanwhile). Not once its drag began: the slide is
// gone then, taken by the window (below).
static BOOL DMAutoHideSMPressHolds(void) {
    if (!(gSMSlideBarH > 0)) return NO;
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        UITouch *t = bar.downTouch;
        if (t && t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled && DMAutoHideSMSlideDrawn(bar) > 0) return YES;
    }
    return NO;
}
static CGFloat DMAutoHideSMBake(UIView *v) {
    if (![v isKindOfClass:[DMSMTitleBar class]]) return 0.0;
    DMSMTitleBar *bar = (DMSMTitleBar *)v;
    CGFloat s = DMAutoHideSMSlideDrawn(bar);
    if (!(s > 0)) return 0.0;
    [bar.layer removeAnimationForKey:@"position"];
    [UIView performWithoutAnimation:^{ bar.frame = DMSMBarFrame(bar.card); }];
    DMLog([NSString stringWithFormat:@"[autohide] %@: moved down to its title bar (a drag started on it)", DMSMKeyText(bar.key ?: bar.bundle)]);
    return s;
}
// ==== SECTION: SMResizeEdges.h ====
// SMResizeEdges.h -- a window's top resize zone at our title bar's outer edge, as on a Mac (1.5.2, item 7). Included by StatusBar.x after
// SMAfterHome.h; DMSMTitleBar (StatusBar.x) asks DMSMPointerOnResizeEdge before its drag takes a pointer press.
//   Stage Manager resizes a window with the pointer from bands around its content. SpringBoard's system pointer interaction
//   (SBSystemPointerInteractionManager) asks a window's page view (SBAppSwitcherPageView, registered with it) only for pointer positions within the
//   page's bounds grown by -pointerInteractionHitTestInsetsForView: (5 pt each side), and the page asks
//   +[SBEdgeResizeSystemPointerInteractionHelper shouldBeginPointerInteractionAtLocation:frame:...] with its own bounds as the frame (bands 5 pt
//   inside, 12.5 pt outside, corners 25 pt; read on 18.5 with synthetic region requests, ptrask_ / ptrtrace_). A hovered band marks the window's
//   container (-[SBFluidSwitcherItemContainer _updateForPointerHoveringOverEdge:] -> the switcher's -pointerBeganResizingItemContainer:), and the
//   next pointer press anywhere starts the live resize of that container (-[SBFluidSwitcherGestureManager
//   _shouldLiveResizeItemContainerGestureWithPointer:receiveTouch:] only asks -itemContainerToResizeUsingPointer). Our title bar sits above the
//   content and is part of the window, so the top band lay across the bar's LOWER edge and the window's real top edge had none (KT, 26 Oct: "it
//   feels like the window ends below the bar").
//   While our bar is on a window: the page's pointer hit area and the helper's frame reach up to the bar's top edge, so the top band and the top
//   corners are at the bar's outer edge (5 pt into the bar) and the bar's sides resize sideways; never over our traffic lights (their buttons are
//   theirs); the content's top edge is inside the window again. Our bar's own drag takes no pointer press while the pointer marks a resize band, so
//   the live resize takes it (a finger still moves the window).
//   Front to back (item 9): a window's zones answer only where no window in front of it covers the spot (DMSMEdgesCoveredBy, below). The same
//   for a FINGER's corner (1.7.9.2, GitHub #10: DMSMTouchCornersInstall, below).
//   Capability-checked: all three of Apple's methods with the signatures written for, else the zones stay Apple's (logged once).
#include "SMFrontRule.h"

static BOOL gSMEdgesHooked = NO;
static CGFloat gSMEdgesGrow = 0;   // (while a page with our bar answers a pointer request: how far the window's top is above its content)

// How far the window's top (our bar's outer edge) is above the page's own top, in the page's points; 0 when the window shows no bar of ours.
static CGFloat DMSMEdgesGrowFor(UIView *page) {
    if (!gSMEdgesHooked || !DMSMEngine() || !page) return 0;
    UIView *card = DMSMCardOfView(page);
    UIView *bar = card ? objc_getAssociatedObject(card, kSMBarKey) : nil;
    if (!bar || bar.hidden || bar.alpha < 0.01 || !bar.window || ![bar isDescendantOfView:card]) return 0;
    CGFloat top = [bar convertRect:bar.bounds toView:page].origin.y;
    return isfinite(top) && top < -1.0 && top > -60.0 ? -top : 0;
}
static UIEdgeInsets (*o_SMEdgesInsets)(id, SEL, id);
static UIEdgeInsets DMSMEdgesInsets(id self, SEL _cmd, id view) {
    UIEdgeInsets e = o_SMEdgesInsets(self, _cmd, view);
    CGFloat grow = DMSMEdgesGrowFor((UIView *)self);
    if (grow > 0) e.top -= grow;   // (insets are negative outward: the hit area reaches over the bar, to the same 5 pt above its top edge)
    return e;
}
static BOOL (*o_SMEdgesBegin)(id, SEL, id, CGPoint, id);
// (a pointer over one of our traffic lights is the light's, never a resize band: the top-left corner zone (25 pt) and the top band (5 pt) reach
//  over the lights once they are at the bar's edge -- the red light sits 8 pt in. Apple's own question is then asked for the window's middle, so
//  its answer is "no band" and the hovered edge it keeps for the window is cleared as for any other spot inside)
static BOOL DMSMEdgesOverLight(UIView *page, CGPoint location, UIView *view) {
    UIView *card = DMSMCardOfView(page);
    DMSMTitleBar *bar = card ? objc_getAssociatedObject(card, kSMBarKey) : nil;
    if (![bar isKindOfClass:[DMSMTitleBar class]] || !view) return NO;
    CGPoint p = [view convertPoint:location toView:bar];
    for (UIButton *b in bar.lights) if (!b.hidden && CGRectContainsPoint(b.frame, p)) return YES;
    return NO;
}
// Front to back (1.5.2 item 9, KT): SpringBoard's pointer manager asks the registered window pages in the order of its own table (an NSMapTable:
// no order on screen) and takes the first that answers yes, and a page asks only about its own window -- so a window BEHIND answered with its
// edges under the window in front (read on 18.5: -[SBSystemPointerInteractionManager pointerInteraction:window:regionForRequest:defaultRegion:]
// loops over _registeredViewsToDelegates; the page's container refuses only its own top affordance and floating elements). Every window page
// now answers only where no window in front of it covers the spot: that window's pointer area, i.e. where the manager would ask that window's
// page (its content, our bar, Apple's 5 pt ring for its own edges), so the window in front keeps all of its zones.
// a in front of b: at their common ancestor, the higher layer zPosition, then the later subview.
static BOOL DMSMViewInFrontOf(UIView *a, UIView *b) {
    if (!a || !b || a == b) return NO;
    NSMutableArray *chainB = [NSMutableArray array];
    for (UIView *v = b; v; v = v.superview) [chainB addObject:v];
    UIView *childA = a;
    for (UIView *v = a.superview; v; childA = v, v = v.superview) {
        NSUInteger j = [chainB indexOfObjectIdenticalTo:v];
        if (j == NSNotFound) continue;
        if (j == 0) return NO;   // (b holds a)
        UIView *childB = chainB[j - 1];
        if (childA.layer.zPosition != childB.layer.zPosition) return childA.layer.zPosition > childB.layer.zPosition;
        NSArray *subs = v.subviews;
        return [subs indexOfObjectIdenticalTo:childA] > [subs indexOfObjectIdenticalTo:childB];
    }
    return NO;   // (not in one window)
}
// The window card in front of this page's window whose pointer area holds the location (location in `view`'s points), or nil.
static UIView *DMSMEdgesCoveredBy(UIView *page, CGPoint location, UIView *view) {
    static SEL ins; if (!ins) ins = NSSelectorFromString(@"pointerInteractionHitTestInsetsForView:");
    UIView *card = DMSMCardOfView(page);
    if (!card || !card.window || !view) return nil;
    for (UIView *other in gSMCards.allObjects) {
        if (other == card || other.window != card.window || !DMSMViewShown(other) || !DMSMViewInFrontOf(other, card)) continue;   // (StatusBar.x: shown on screen)
        UIView *op = (UIView *)DMSMPageViewOf(other);
        if (!op || !DMSMViewShown(op)) continue;
        UIEdgeInsets e = [op respondsToSelector:ins] ? ((UIEdgeInsets (*)(id, SEL, id))objc_msgSend)(op, ins, op) : UIEdgeInsetsMake(-5, -5, -5, -5);
        if (CGRectContainsPoint(UIEdgeInsetsInsetRect(op.bounds, e), [view convertPoint:location toView:op])) return other;
    }
    return nil;
}
static BOOL DMSMEdgesBegin(id self, SEL _cmd, id request, CGPoint location, id view) {
    CGFloat was = gSMEdgesGrow;
    gSMEdgesGrow = DMSMEdgesGrowFor((UIView *)self);
    UIView *cover = DMSMEngine() && [view isKindOfClass:[UIView class]] ? DMSMEdgesCoveredBy((UIView *)self, location, (UIView *)view) : nil;
#if DEBUG
    if (cover && DMTestFlag("/tmp/msb-edges-anyorder")) cover = nil;   // (debug: SpringBoard's own pick, for a before / after on one build)
#endif
    if (cover) DM_FEATURE_MARK("sm-resize-front-to-back");
    if (cover || (gSMEdgesGrow > 0 && [view isKindOfClass:[UIView class]] && DMSMEdgesOverLight((UIView *)self, location, (UIView *)view))) {
        CGRect b = ((UIView *)self).bounds;   // (Apple's own answer for the window's middle: no band, and the hovered edge it keeps is cleared)
        location = [(UIView *)self convertPoint:CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)) toView:(UIView *)view];
    }
#if DEBUG
    if (DMTestFlag("/tmp/msb-edgesdebug")) DMLog([NSString stringWithFormat:@"[edges] page %p asked at %@: grow %.2f%@", self, NSStringFromCGPoint(location), gSMEdgesGrow,
        cover ? [NSString stringWithFormat:@", covered by %@", DMSMCardKey(cover) ?: @"a window in front"] : @""]);
#endif
    BOOL r = NO;
    @try { r = o_SMEdgesBegin(self, _cmd, request, location, view); }
    @finally { gSMEdgesGrow = was; }
    return r;
}
static BOOL (*o_SMEdgesHelper)(id, SEL, CGPoint, CGRect, double, double, double, unsigned long long, unsigned long long *, CGRect *);
static BOOL DMSMEdgesHelper(id self, SEL _cmd, CGPoint location, CGRect frame, double inner, double outer, double corner, unsigned long long occupied, unsigned long long *edge, CGRect *region) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-edgesdebug")) DMLog([NSString stringWithFormat:@"[edges] helper at %@ frame %@ grow %.2f", NSStringFromCGPoint(location), NSStringFromCGRect(frame), gSMEdgesGrow]);
#endif
    CGFloat grow = gSMEdgesGrow;
    if (grow <= 0 || CGRectIsNull(frame)) return o_SMEdgesHelper(self, _cmd, location, frame, inner, outer, corner, occupied, edge, region);
    // (only inside our page's own question. The helper measures from the frame's size alone -- its origin is not used (18.5: a frame moved up
    //  gave the same bands) -- so the window is given to it from our bar's top edge down: the location moved down by the bar, the frame as tall as
    //  bar and content, and the band it hands back moved up again into the page's points)
    DM_FEATURE_MARK("sm-resize-top-at-bar");
    CGRect whole = CGRectMake(frame.origin.x, frame.origin.y, frame.size.width, frame.size.height + grow);
    BOOL r = o_SMEdgesHelper(self, _cmd, CGPointMake(location.x, location.y + grow), whole, inner, outer, corner, occupied, edge, region);
    if (region && !CGRectIsNull(*region)) region->origin.y -= grow;
    return r;
}
// The pointer's next press is SpringBoard's live resize of a window: our bar's drag leaves that press alone. While a resize band of a window is
// hovered, its container tells the switcher (its delegate: -pointerBeganResizingItemContainer:, and -pointerEndedResizingItemContainer: when the
// band is left), and every pointer press then resizes that window (-[SBFluidSwitcherGestureManager _shouldLiveResizeItemContainerGestureWithPointer:
// receiveTouch:] asks for a pointer touch and that container, not where the press is). That can be a band of a window BEHIND this one: Apple asks
// every window under the pointer, front to back, and only a window's own top affordance keeps its band away (18.5, read from
// -[SBFluidSwitcherItemContainer appSwitcherPageView:shouldBeginPointerInteractionAtLocation:window:]) -- so the switcher's answer is the one asked;
// this window's own hovered edge only where the switcher cannot be asked.
static BOOL DMSMPointerOnResizeEdge(UIView *card) {
    static SEL hov, del, res;
    if (!hov) { hov = NSSelectorFromString(@"pointerIsHoveringOverEdge"); del = NSSelectorFromString(@"delegate"); res = NSSelectorFromString(@"itemContainerToResizeUsingPointer"); }
    if (!gSMEdgesHooked || !card) return NO;
    NSString *obj = DMSMExpect(@encode(id), NULL);
    Method md = class_getInstanceMethod(object_getClass(card), del);
    id sw = md && [DMSMSigOfMethod(md) isEqualToString:obj] ? ((id (*)(id, SEL))objc_msgSend)(card, del) : nil;
    Method mr = sw ? class_getInstanceMethod(object_getClass(sw), res) : NULL;
    if (mr && [DMSMSigOfMethod(mr) isEqualToString:obj]) return ((id (*)(id, SEL))objc_msgSend)(sw, res) != nil;
    Method mh = class_getInstanceMethod(object_getClass(card), hov);
    if (!mh || ![DMSMSigOfMethod(mh) isEqualToString:DMSMExpect(@encode(unsigned long long), NULL)]) return NO;
    return ((unsigned long long (*)(id, SEL))objc_msgSend)(card, hov) != 0;
}
MSBD_STAGE_MODULE_SHARED void DMSMEdgesInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class page = objc_getClass("SBAppSwitcherPageView"), helper = objc_getClass("SBEdgeResizeSystemPointerInteractionHelper");
    SEL si = sel_registerName("pointerInteractionHitTestInsetsForView:"), sb = sel_registerName("shouldBeginPointerInteractionRequest:atLocation:forView:");
    SEL sh = sel_registerName("shouldBeginPointerInteractionAtLocation:frame:innerLengthOfInteractionRegion:outerLengthOfInteractionRegion:cornerLengthOfInteractionRegion:occupiedCorners:hoveringOverEdge:pointerRegion:");
    Method mi = page ? class_getInstanceMethod(page, si) : NULL, mb = page ? class_getInstanceMethod(page, sb) : NULL, mh = helper ? class_getClassMethod(helper, sh) : NULL;
    BOOL ok = mi && mb && mh
           && [DMSMSigOfMethod(mi) isEqualToString:DMSMExpect(@encode(UIEdgeInsets), @encode(id), NULL)]
           && [DMSMSigOfMethod(mb) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), @encode(CGPoint), @encode(id), NULL)]
           && [DMSMSigOfMethod(mh) isEqualToString:DMSMExpect(@encode(BOOL), @encode(CGPoint), @encode(CGRect), @encode(double), @encode(double), @encode(double), @encode(unsigned long long), "o^Q", "o^{CGRect={CGPoint=dd}{CGSize=dd}}", NULL)];
    if (!ok) {
        DMLog([NSString stringWithFormat:@"[smengine] the pointer's window-edge resize zones are not as expected here (page %d %d, helper %d): the top zone stays at the content's edge", mi != NULL, mb != NULL, mh != NULL]);
        return;
    }
    MSHookMessageEx(page, si, (IMP)DMSMEdgesInsets, (IMP *)&o_SMEdgesInsets);
    MSHookMessageEx(page, sb, (IMP)DMSMEdgesBegin, (IMP *)&o_SMEdgesBegin);
    MSHookMessageEx(object_getClass((id)helper), sh, (IMP)DMSMEdgesHelper, (IMP *)&o_SMEdgesHelper);
    gSMEdgesHooked = o_SMEdgesInsets && o_SMEdgesBegin && o_SMEdgesHelper;
    DMLog(gSMEdgesHooked ? @"[smengine] a window's top resize zone is at the title bar's outer edge (pointer)" : @"[smengine] the window-edge resize hooks did not all go in");
}
// ---- a finger's resize corner (1.7.9.2, GitHub #10) ----
// Stage Manager's finger resize (-[SBFluidSwitcherGestureManager _shouldLiveResizeItemContainerGestureWithTouch:receiveTouch:], read on 16.3.1
// 20D67 and 17.5.1) asks the switcher for the window whose CORNER is nearest the finger (-[SBFluidSwitcherViewController _itemContainerNearestLocation:
// environment:prioritizeForegroundedItemContainers:]: the windows on screen sorted by the finger's distance to their nearest corner, the first one)
// and takes the touch when the finger is in that window's corner zone (a square of 50 pt and the screen edge padding, 10 pt in from the corner); the
// resize's own begin (-[SBLiveWindowResizeGestureWorkspaceTransaction _beginWithGesture:]) and its gesture's gates ask the same, and nothing else
// does (16.3.1, 17.5.1). Which window the finger is ON is not asked: only the windows Stage Manager marks occluded in its stage are passed over
// (-isOccludedInContinuousExposeStage, with "prioritize foregrounded"), and Stage Manager's own layout keeps a window's corners out from under the
// others. Ours places windows freely, so a
// small window behind a big one keeps its corners under it: a drag on the big window there resized the small one, which jumped to the front (GitHub
// #10, iPad Air 5 16.3.1; the same on 17.5.1). While the switcher looks for that window, a window covered at the finger by a window in front of it
// counts as occluded: Apple's own rule passes over it, and the nearest corner of the windows the finger can reach there is the one asked -- the window
// in front keeps every zone of its own, a back window's corner that shows still takes the finger, a touch on the front window is that window's.
// Optional: both methods with the signatures written for, else Apple's pick (logged once). Debug /tmp/msb-corners-anyorder: Apple's pick, to compare.
static struct { BOOL on; __unsafe_unretained UIView *space; CGPoint at; } gSMNearAsk;
// The card is covered at `at` (in space's points) by a window card in front of it, as drawn: the card and our title bar above it.
static BOOL DMSMCardCoveredAt(UIView *card, CGPoint at, UIView *space) {
    if (!card.window || !space || !isfinite(at.x) || !isfinite(at.y)) return NO;
    CGRect fronts[32]; int n = 0;
    for (UIView *other in gSMCards.allObjects) {
        if (n >= 32) break;
        if (other == card || other.window != card.window || !DMSMViewShown(other) || !DMSMViewInFrontOf(other, card)) continue;   // (StatusBar.x: shown on screen)
        CGRect r = [other convertRect:other.bounds toView:space];
        UIView *bar = objc_getAssociatedObject(other, kSMBarKey);
        if (bar && !bar.hidden && bar.alpha >= 0.01 && [bar isDescendantOfView:other]) r = CGRectUnion(r, [bar convertRect:bar.bounds toView:space]);
        fronts[n++] = r;
    }
    return MSBDSMCoveredAt(at, fronts, n);
}
static id (*o_SMNearest)(id, SEL, CGPoint, long long, BOOL);
static id DMSMNearest(id self, SEL _cmd, CGPoint at, long long env, BOOL fore) {
    if (!fore || gSMNearAsk.on || !DMSMFree() || ![self isKindOfClass:[UIViewController class]] || ![(UIViewController *)self isViewLoaded]) return o_SMNearest(self, _cmd, at, env, fore);
#if DEBUG
    if (DMTestFlag("/tmp/msb-corners-anyorder")) return o_SMNearest(self, _cmd, at, env, fore);
#endif
    gSMNearAsk.on = YES; gSMNearAsk.space = [(UIViewController *)self view]; gSMNearAsk.at = at;
    id r = nil;
    @try { r = o_SMNearest(self, _cmd, at, env, fore); }
    @finally { gSMNearAsk.on = NO; gSMNearAsk.space = nil; }
#if DEBUG
    if (DMTestFlag("/tmp/msb-edgesdebug")) DMLog([NSString stringWithFormat:@"[edges] finger at %@: the nearest corner's window %@", NSStringFromCGPoint(at), [r isKindOfClass:[UIView class]] ? (DMSMCardKey((UIView *)r) ?: @"(no key)") : @"none"]);
#endif
    return r;
}
static BOOL (*o_SMOccluded)(id, SEL);
static BOOL DMSMOccluded(id self, SEL _cmd) {
    BOOL r = o_SMOccluded(self, _cmd);
    if (r || !gSMNearAsk.on || ![self isKindOfClass:[UIView class]] || !DMSMCardCoveredAt((UIView *)self, gSMNearAsk.at, gSMNearAsk.space)) return r;
    DM_FEATURE_MARK("sm-touch-corner-front-to-back");
#if DEBUG
    if (DMTestFlag("/tmp/msb-edgesdebug")) DMLog([NSString stringWithFormat:@"[edges] finger at %@: %@ is covered there -- its corners are passed over", NSStringFromCGPoint(gSMNearAsk.at), DMSMCardKey((UIView *)self) ?: @"a window"]);
#endif
    return YES;
}
MSBD_STAGE_MODULE_SHARED void DMSMTouchCornersInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class vc = objc_getClass("SBFluidSwitcherViewController"), ic = objc_getClass("SBFluidSwitcherItemContainer");
    SEL sn = sel_registerName("_itemContainerNearestLocation:environment:prioritizeForegroundedItemContainers:"), so = sel_registerName("isOccludedInContinuousExposeStage");
    Method mn = vc ? class_getInstanceMethod(vc, sn) : NULL, mo = ic ? class_getInstanceMethod(ic, so) : NULL;
    BOOL ok = mn && mo
           && [DMSMSigOfMethod(mn) isEqualToString:DMSMExpect(@encode(id), @encode(CGPoint), @encode(long long), @encode(BOOL), NULL)]
           && [DMSMSigOfMethod(mo) isEqualToString:DMSMExpect(@encode(BOOL), NULL)];
    if (!ok) {
        DMLog([NSString stringWithFormat:@"[smengine] a finger's resize corner is not looked for as expected here (nearest %d, occluded %d): a covered window's corner keeps Apple's pick", mn != NULL, mo != NULL]);
        return;
    }
    MSHookMessageEx(vc, sn, (IMP)DMSMNearest, (IMP *)&o_SMNearest);
    MSHookMessageEx(ic, so, (IMP)DMSMOccluded, (IMP *)&o_SMOccluded);
    DMLog(o_SMNearest && o_SMOccluded ? @"[smengine] a finger's resize corner: only where no window in front covers it" : @"[smengine] the finger's resize corner hooks did not all go in");
}
// ==== END SECTION: SMResizeEdges.h ====
// ==== SECTION: SMResizeAnchor.h ====
// SMResizeAnchor.h -- a window resized by a corner or side keeps its opposite corner where it is, as with our other engines and on a Mac (1.7.0,
// the Stage Manager engine). Included by StatusBar.x after SMResizeEdges.h; installed by the engine's start-up self-check (optional: a class, method,
// instance variable or signature not as expected = Apple's way, the engine runs). The geometry: SMResizeAnchorMath.h (Mac-tested).
//   iPadOS 16 (read on the iPad 2, 16.7.7, 29 Oct): every step of a live resize is -[SBItemResizeGestureSwitcherModifier
//   _responseForGestureUpdateAtGestureEnd:]. With _resizeAnchor 0 -- every window but one within 22 pt of the stage area's side with others on the
//   stage, set as the gesture begins -- it mirrors the finger about the window's centre as the drag began: the proposed width and height are twice the
//   finger's distance from that centre, and the window's centre for any size (a block of the step's flags: the drawn frame, the scene's centre) stays
//   there, so both sides move. Its held-side arithmetic (anchor 1 / 2: the width the finger to the area's side, the centre that side plus half the
//   size; a height whose mirrored side passes the area's: held there) is used only at the stage area's sides. 17.5.1 holds the window's own opposite
//   sides instead (its anchors measured from the window's frame, the height from its far side).
//   Our engine on 16: for that one call, Apple's held-side arithmetic with the window's own frame as the area (the anchor from 17's table, the area
//   for resizing the frame, the frame's centre half a window past its far side where the height is dragged: SMResizeAnchorMath.h) -- Stage Manager
//   still works out every size, its grid and its rubber band, and the app gets those. The scene's centre for a size is the opposite corner kept also
//   when the step's scene-ready answer (-handleSceneReadyEvent:) sends the size again with the drawn frame's centre (the drawn frame is the rubber-
//   banded size: past the smallest size the scene would have moved by half the difference). And the dragged side keeps its distance from where the
//   finger touched down (16's step puts it at the finger itself: it jumped onto the finger at the first step), as 17 and Aerial keep it: the step
//   reads the finger plus that grab offset (SMResizeAnchorMath.h MSBDResizeGrabOffset). Everything is put back after the call.
//   iPadOS 17 (17.5.1) holds the opposite sides itself (a lone window in its default position excepted -- our engine's windows never are: they go
//   out as placed by the user, SMEngineAPI.h DMSMAttrPlacedByUser; a fresh lone window was held at its corner, 29 Oct). But each step puts the
//   dragged side at the finger plus an edge adjustment measured where the gesture began, after the pan's start distance: the side stays behind the
//   finger by that travel (a corner dragged in past the smallest size and back out ended ~20 pt ahead of it); our catch-up adds the travel, as for
//   Aerial's handle (-resizeCatchUp:), so the side keeps the distance it had where the finger touched down.
//   Debug /tmp/msb-sm-applecorner: Apple's way. /tmp/msb-resizetrace: every step's values in the log.
#include "SMResizeAnchorMath.h"

static Ivar gSMRAEdgeIv, gSMRAAnchorIv, gSMRAStartIv, gSMRALayoutIv, gSMRALocIv, gSMRAAdjIv, gSMRADrawIv, gSMRASceneIv;
static BOOL gSMRAOn16, gSMRAOn17, gSMRAOff;   // (installed for 16 / 17; switched off after a step that did not ask for the area as read)
// (16, during one step for one of our windows: the area Apple's step asks for, once, from the model it asks -- and what the step was given)
static struct { BOOL armed, used; __unsafe_unretained id model; MSBDResizeFake16 fake; } gSMRAArea;
static struct { BOOL in; __unsafe_unretained id mod; unsigned long long edge; CGRect start; BOOL vertical; } gSMRAStep;
static struct { __unsafe_unretained id mod; CGPoint down; } gSMRADown;   // (16: where the finger touched down for this modifier's gesture -- its grab offset)

static BOOL DMSMRARead(id o, Ivar iv, void *out, size_t n) {
    if (!o || !iv) return NO;
    memcpy(out, (const char *)(__bridge const void *)o + ivar_getOffset(iv), n);
    return YES;
}
static void DMSMRAWrite(id o, Ivar iv, const void *v, size_t n) {
    if (o && iv) memcpy((char *)(__bridge void *)o + ivar_getOffset(iv), v, n);
}
static BOOL DMSMRAOurs(void) { return DMSMFree() && !gSMRAOff && !DMTestFlag("/tmp/msb-sm-applecorner"); }
#if DEBUG
static void DMSMRATrace(id mod, NSString *what) {
    if (!DMTestFlag("/tmp/msb-resizetrace")) return;
    unsigned long long edge = 0, anchor = 0; CGPoint loc = CGPointZero, adj = CGPointZero; CGRect start = CGRectNull, draw = CGRectNull; CGSize scene = CGSizeZero;
    DMSMRARead(mod, gSMRAEdgeIv, &edge, sizeof edge); DMSMRARead(mod, gSMRAAnchorIv, &anchor, sizeof anchor); DMSMRARead(mod, gSMRALocIv, &loc, sizeof loc);
    BOOL hasAdj = DMSMRARead(mod, gSMRAAdjIv, &adj, sizeof adj);
    DMSMRARead(mod, gSMRAStartIv, &start, sizeof start); DMSMRARead(mod, gSMRADrawIv, &draw, sizeof draw); DMSMRARead(mod, gSMRASceneIv, &scene, sizeof scene);
    DMLog([NSString stringWithFormat:@"[smresize] %@: edge %llu anchor %llu location %@%@ start %@ drawn %@ scene %@", what, edge, anchor,
        NSStringFromCGPoint(loc), hasAdj ? [NSString stringWithFormat:@" (edge adjustment %@)", NSStringFromCGPoint(adj)] : @"", NSStringFromCGRect(start), NSStringFromCGRect(draw), NSStringFromCGSize(scene)]);
}
#endif
// ---- iPadOS 16 ----
static CGRect (*o_SMRAArea)(id, SEL);
static CGRect DMSMRAArea(id self, SEL _cmd) {   // -[SBChamoisOverlappingModel stageAreaForResizing]
    CGRect r = o_SMRAArea(self, _cmd);
    if (!gSMRAArea.armed || self != gSMRAArea.model) return r;
    gSMRAArea.armed = NO; gSMRAArea.used = YES;   // (once: the step asks right after it read the window's frame)
    r.origin.x = gSMRAArea.fake.areaX; r.size.width = gSMRAArea.fake.areaW;
    if (gSMRAArea.fake.vertical) { r.origin.y = gSMRAArea.fake.areaY; r.size.height = gSMRAArea.fake.areaH; }
    return r;
}
// 16's last step (the finger lifted): where the dragged sides end, snapped as on every engine (1.7.3 item 3, WindowSnap.h: within 10 pt of the
// desktop's edges or the stage's other windows' sides; 17 and 18 snap a resized side themselves and are left as Apple has them). at: the location
// the step reads, which is where it puts the dragged sides; start: the card as the drag began (the switcher's points: the screen's); the window as
// drawn is the card with our title bar above it. The window being resized is the one whose held sides are start's (WindowSnap.h
// MSBDSnapHeldSidesMatch). This step runs for a TV's window too (16 with an extended display), and the working stage can be the TV's: until 1.8.6
// a TV's window was left as Apple's step has it (the area here was the iPad's desktop and the neighbours another screen's points, so a TV's side
// was pulled up to 10 pt onto a line of the iPad's); now it snaps to its own screen's desktop and windows. One not found is left (1.7.3 review).
// A resize by hand of the working stage's window whose held sides are start's: the title bar's frame from before is older (review 1.8.3 P4-1) --
// at 16's last step, also with Snapping off, and where any resize begins, 17 and 18's own too, whatever size it ends at (L2).
static void DMSMRADropTitleRecord(unsigned long long edge, CGRect start) {
    if (!DMTitleRecordSMAny()) return;   // (none kept: nothing to read)
    MSBDResizeSides sd = MSBDResizeSidesOf(edge);
    unsigned how = (sd.left ? MSBDSnapLeft : 0) | (sd.right ? MSBDSnapRight : 0) | (sd.top ? MSBDSnapTop : 0) | (sd.bottom ? MSBDSnapBottom : 0);
    if (!how) return;
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    for (NSString *k in frames) {
        CGRect f = frames[k].CGRectValue, c = CGRectMake(f.origin.x, f.origin.y + kSMBarH, f.size.width, f.size.height - kSMBarH);
        if (MSBDSnapHeldSidesMatch(c, start, how)) DMTitleRecordMovedSM(k);
    }
}
static CGPoint DMSMRASnapEnd(unsigned long long edge, CGRect start, CGPoint at) {
    MSBDResizeSides sd = MSBDResizeSidesOf(edge);
    if (!(sd.left || sd.right || sd.top || sd.bottom)) return at;
    DMSMRADropTitleRecord(edge, start);   // (Snapping on or off: review 1.8.3 L2 -- the off case returned before the drop)
    if (DMSnapOff()) return at;
    CGRect card = start;
    if (sd.left) { card.origin.x = at.x; card.size.width = CGRectGetMaxX(start) - at.x; }
    if (sd.right) card.size.width = at.x - start.origin.x;
    if (sd.top) { card.origin.y = at.y; card.size.height = CGRectGetMaxY(start) - at.y; }
    if (sd.bottom) card.size.height = at.y - start.origin.y;
    if (!(card.size.width > 0) || !(card.size.height > 0)) return at;
    CGRect window = CGRectMake(card.origin.x, card.origin.y - kSMBarH, card.size.width, card.size.height + kSMBarH);
    unsigned how = (sd.left ? MSBDSnapLeft : 0) | (sd.right ? MSBDSnapRight : 0) | (sd.top ? MSBDSnapTop : 0) | (sd.bottom ? MSBDSnapBottom : 0);
    // (1.8.6, tv-parity row 22: a TV's window snaps too -- to the TV's desktop and the TV's other windows, as a move does (DMSMSnapMoveTarget):
    //  the neighbours are the windows drawn on the resized window's own screen, the area that display's; before, a TV's window was left as is)
    CGRect others[32]; int n = 0, mine = 0;
    UIScreen *scr = nil;
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    for (NSString *k in frames) {
        CGRect f = frames[k].CGRectValue, c = CGRectMake(f.origin.x, f.origin.y + kSMBarH, f.size.width, f.size.height - kSMBarH);
        if (MSBDSnapHeldSidesMatch(c, start, how)) { mine++; scr = DMSMCardFor(k).window.screen ?: [UIScreen mainScreen]; }   // (the window being resized)
    }
    if (mine != 1 || !scr) {   // (none of the working stage's windows, or two alike: left as Apple's step has it)
        static int told = 0;
        if (told < 4) { told++; DMLog([NSString stringWithFormat:@"[snap] a Stage Manager window's resize ended where %@: not snapped", mine ? @"two of the working stage's windows match" : @"none of the working stage's windows is"]); }
        return at;
    }
    for (NSString *k in frames) {
        CGRect f = frames[k].CGRectValue, c = CGRectMake(f.origin.x, f.origin.y + kSMBarH, f.size.width, f.size.height - kSMBarH);
        if (MSBDSnapHeldSidesMatch(c, start, how)) continue;   // (not a neighbour of its own)
        if (n < 32 && (DMSMCardFor(k).window.screen ?: [UIScreen mainScreen]) == scr) others[n++] = f;
    }
    CGRect s = DMSnapFrameFor(@"a Stage Manager window", window, how, others, n, DMSMUsableAreaForIdentity(scr == [UIScreen mainScreen] ? nil : DMSMIdentityOfScreen(scr), NULL));
    if (CGRectEqualToRect(s, window)) return at;
    if (sd.left) at.x = CGRectGetMinX(s);
    if (sd.right) at.x = CGRectGetMaxX(s);
    if (sd.top) at.y = CGRectGetMinY(s) + kSMBarH;
    if (sd.bottom) at.y = CGRectGetMaxY(s);
    return at;
}
static id (*o_SMRAStep16)(id, SEL, BOOL);
static id DMSMRAStep16(id self, SEL _cmd, BOOL end) {   // -[SBItemResizeGestureSwitcherModifier _responseForGestureUpdateAtGestureEnd:]
    unsigned long long edge = 0, anchor = 0; CGRect start = CGRectNull; id layout = nil;
    if (!DMSMRAOurs() || gSMRAStep.in || !DMSMRARead(self, gSMRAEdgeIv, &edge, sizeof edge) || edge < 1 || edge > 8
        || !DMSMRARead(self, gSMRAStartIv, &start, sizeof start) || !DMSMRectSane(start) || !DMSMRARead(self, gSMRAAnchorIv, &anchor, sizeof anchor))
        return o_SMRAStep16(self, _cmd, end);
    // (the model the step asks for the area -- the calculator's cached last model, so the same object here and there -- and the two lengths the step
    //  tells a full-height window by: the container's height and the screen-edge padding)
    layout = object_getIvar(self, gSMRALayoutIv);
    static SEL modelS, boundsS, attrsS, padS;
    static NSString *modelSig;
    if (!modelS) { modelS = NSSelectorFromString(@"overlappingModelForAppLayout:"); boundsS = NSSelectorFromString(@"containerViewBounds");
                   attrsS = NSSelectorFromString(@"chamoisLayoutAttributes"); padS = NSSelectorFromString(@"screenEdgePadding"); modelSig = DMSMExpect(@encode(id), @encode(id), NULL); }
    id model = layout && DMSMSigOK(self, modelS, modelSig, "resize step's overlapping model") ? ((id (*)(id, SEL, id))objc_msgSend)(self, modelS, layout) : nil;
    id attrs = DMSMSigOK(self, attrsS, DMSMSigObj(), "resize step's layout attributes") ? ((id (*)(id, SEL))objc_msgSend)(self, attrsS) : nil;
    if (!DMSMIsKind(model, "SBChamoisOverlappingModel") || !attrs || !DMSMSigOK(self, boundsS, DMSMSigRect(), "resize step's container")
        || !DMSMSigOK(attrs, padS, DMSMSigDouble(), "screenEdgePadding")) return o_SMRAStep16(self, _cmd, end);
    CGRect container = ((CGRect (*)(id, SEL))objc_msgSend)(self, boundsS);
    double pad = ((double (*)(id, SEL))objc_msgSend)(attrs, padS);
    MSBDResizeFake16 f = MSBDResizeFake16For(edge, start, container.size.height, pad);
    CGPoint loc = CGPointZero, grab = gSMRADown.mod == self ? MSBDResizeGrabOffset(edge, start, gSMRADown.down) : CGPointZero;
    BOOL moveLoc = (grab.x != 0 || grab.y != 0) && DMSMRARead(self, gSMRALocIv, &loc, sizeof loc);
    gSMRAArea.armed = YES; gSMRAArea.used = NO; gSMRAArea.model = model; gSMRAArea.fake = f;
    gSMRAStep.in = YES; gSMRAStep.mod = self; gSMRAStep.edge = edge; gSMRAStep.start = start; gSMRAStep.vertical = f.vertical;
    DMSMRAWrite(self, gSMRAAnchorIv, &f.anchor, sizeof f.anchor);
    DMSMRAWrite(self, gSMRAStartIv, &f.frame, sizeof f.frame);
    if (moveLoc) { CGPoint at = CGPointMake(loc.x + grab.x, loc.y + grab.y); DMSMRAWrite(self, gSMRALocIv, &at, sizeof at); }
    if (end) {   // (1.7.3 item 3: the finger lifted -- the dragged sides where they snap; the location put back after the step, as the grab's)
        CGPoint cur = CGPointZero;
        if (DMSMRARead(self, gSMRALocIv, &cur, sizeof cur)) {
            CGPoint snapped = DMSMRASnapEnd(edge, start, cur);
            if (!CGPointEqualToPoint(snapped, cur)) {
                if (!moveLoc) { loc = cur; moveLoc = YES; }
                DMSMRAWrite(self, gSMRALocIv, &snapped, sizeof snapped);
            }
        }
    }
    id r = nil;
    @try { r = o_SMRAStep16(self, _cmd, end); }
    @finally {
        DMSMRAWrite(self, gSMRAAnchorIv, &anchor, sizeof anchor);
        DMSMRAWrite(self, gSMRAStartIv, &start, sizeof start);
        if (moveLoc) DMSMRAWrite(self, gSMRALocIv, &loc, sizeof loc);
        gSMRAArea.armed = NO; gSMRAArea.model = nil; gSMRAStep.in = NO; gSMRAStep.mod = nil;
    }
    if (!gSMRAArea.used) {   // (the step did not ask that model for the area: its frame and side were Apple's for nothing -- Apple's way from now on)
        gSMRAOff = YES;
        DMLog(@"[smresize] iPadOS 16's resize step did not ask for its area as read on 16.7.7: corner drags are Apple's (around the window's centre) from now on");
        return r;
    }
    DM_FEATURE_MARK("sm-resize-keeps-corner");
#if DEBUG
    DMSMRATrace(self, end ? @"16 step (end)" : @"16 step");
#endif
    return r;
}
// The scene's size and centre for a step: the centre is the opposite corner kept (the step's own centre for its size is that already; the scene-ready
// answer's is the drawn frame's, the rubber-banded size's).
static id (*o_SMRASceneSize)(id, SEL, CGSize, CGPoint, BOOL);
static id DMSMRASceneSize(id self, SEL _cmd, CGSize size, CGPoint c, BOOL only) {
    CGPoint was = c;
    if (gSMRAOn16 && DMSMRAOurs() && isfinite(size.width) && isfinite(size.height) && size.width > 0 && size.height > 0) {
        unsigned long long edge = 0; CGRect start = CGRectNull; BOOL vertical = NO, known = NO;
        if (gSMRAStep.in && gSMRAStep.mod == self) { edge = gSMRAStep.edge; start = gSMRAStep.start; vertical = gSMRAStep.vertical; known = YES; }
        else if (DMSMRARead(self, gSMRAEdgeIv, &edge, sizeof edge) && DMSMRARead(self, gSMRAStartIv, &start, sizeof start) && DMSMRectSane(start)) {
            static SEL boundsS, attrsS, padS;
            if (!boundsS) { boundsS = NSSelectorFromString(@"containerViewBounds"); attrsS = NSSelectorFromString(@"chamoisLayoutAttributes"); padS = NSSelectorFromString(@"screenEdgePadding"); }
            id attrs = DMSMSigOK(self, attrsS, DMSMSigObj(), "resize step's layout attributes") ? ((id (*)(id, SEL))objc_msgSend)(self, attrsS) : nil;
            if (attrs && DMSMSigOK(self, boundsS, DMSMSigRect(), "resize step's container") && DMSMSigOK(attrs, padS, DMSMSigDouble(), "screenEdgePadding")) {
                CGRect container = ((CGRect (*)(id, SEL))objc_msgSend)(self, boundsS);
                vertical = MSBDResizeFake16For(edge, start, container.size.height, ((double (*)(id, SEL))objc_msgSend)(attrs, padS)).vertical;
                known = YES;
            }
        }
        if (known && edge >= 1 && edge <= 8) c = MSBDResizeCenterKeeping(edge, start, size, c, vertical);
    }
#if DEBUG
    if (DMTestFlag("/tmp/msb-resizetrace")) DMLog([NSString stringWithFormat:@"[smresize] scene %@ at %@%@%@", NSStringFromCGSize(size), NSStringFromCGPoint(c),
        CGPointEqualToPoint(c, was) ? @"" : [NSString stringWithFormat:@" (Apple's %@)", NSStringFromCGPoint(was)], only ? @", scene only" : @""]);
#endif
    return o_SMRASceneSize(self, _cmd, size, c, only);
}
// ---- iPadOS 17 (and the debug trace on both) ----
// The event's phase (1: the gesture began), its translation from where the finger touched down and the finger, by signature; NO when unreadable.
static BOOL DMSMRAEventRead(id event, unsigned long long *phase, CGPoint *translation, CGPoint *location) {
    static SEL phaseS, transS, locS;
    static NSString *phaseSig, *pointSig;
    if (!phaseS) { phaseS = NSSelectorFromString(@"phase"); transS = NSSelectorFromString(@"translationInContainerView"); locS = NSSelectorFromString(@"locationInContainerView");
                   phaseSig = DMSMExpect(@encode(unsigned long long), NULL); pointSig = DMSMExpect(@encode(CGPoint), NULL); }
    if (!DMSMSigOK(event, phaseS, phaseSig, "resize event's phase") || !DMSMSigOK(event, transS, pointSig, "resize event's translation")
        || !DMSMSigOK(event, locS, pointSig, "resize event's location")) return NO;
    *phase = ((unsigned long long (*)(id, SEL))objc_msgSend)(event, phaseS);
    *translation = ((CGPoint (*)(id, SEL))objc_msgSend)(event, transS);
    *location = ((CGPoint (*)(id, SEL))objc_msgSend)(event, locS);
    return isfinite(translation->x) && isfinite(translation->y) && isfinite(location->x) && isfinite(location->y);
}
// 16: where the finger touched down, in the switcher's points. 16.7.7's event starts its translation where the gesture began (it read {0, -0.5} at
// the begin of a drag that had gone 13 pt), so the touch-down comes from the recogniser behind the event (its touch history provider,
// SBFluidSwitcherPanGestureRecognizer): its _initialTouchLocation, in its own view (the system gesture window's: the screen's portrait points --
// {77, 501} for a touch at {501, 691} in landscape), in the screen's coordinate space, which the switcher's points are (read: {501, 691}). Only a
// touch-down near the finger as the gesture began (60 pt).
static BOOL DMSMRATouchDown16(id event, CGPoint began, CGPoint *down) {
    Ivar hp = class_getInstanceVariable(object_getClass(event), "_touchHistoryProvider");
    const char *ht = hp ? ivar_getTypeEncoding(hp) : NULL;
    id prov = ht && ht[0] == '@' ? object_getIvar(event, hp) : nil;
    if (![prov isKindOfClass:[UIGestureRecognizer class]]) return NO;
    Ivar it = class_getInstanceVariable(object_getClass(prov), "_initialTouchLocation");
    const char *tt = it ? ivar_getTypeEncoding(it) : NULL;
    UIView *from = ((UIGestureRecognizer *)prov).view;
    UIScreen *screen = from.window.screen;
    if (!tt || ![DMSMNormEncoding(tt) isEqualToString:DMSMNormEncoding(@encode(CGPoint))] || !screen) return NO;
    CGPoint first; memcpy(&first, (const char *)(__bridge const void *)prov + ivar_getOffset(it), sizeof first);
    CGPoint p = [from convertPoint:first toCoordinateSpace:screen.coordinateSpace];
    if (!isfinite(p.x) || !isfinite(p.y) || hypot(p.x - began.x, p.y - began.y) > 60.0) return NO;
    *down = p;
    return YES;
}
static id (*o_SMRAGesture)(id, SEL, id);
static id DMSMRAGesture(id self, SEL _cmd, id event) {   // -[SBItemResizeGestureSwitcherModifier handleGestureEvent:]
    unsigned long long edge = 0, phase = 0; CGPoint t = CGPointZero, at = CGPointZero, adj = CGPointZero;
    BOOL read = DMSMRAEventRead(event, &phase, &t, &at);
    // (16: where the finger touched down, before the gesture's first step; unknown: no grab offset, the side at the finger as Apple has it)
    if (gSMRAOn16 && read && phase == 1) { CGPoint d = CGPointZero; gSMRADown.mod = DMSMRATouchDown16(event, at, &d) ? self : nil; gSMRADown.down = d; }
#if DEBUG
    if (gSMRAOn16 && read && phase == 1 && DMTestFlag("/tmp/msb-resizetrace"))
        DMLog([NSString stringWithFormat:@"[smresize] began: finger %@, translation %@, touched down %@", NSStringFromCGPoint(at), NSStringFromCGPoint(t), gSMRADown.mod == self ? NSStringFromCGPoint(gSMRADown.down) : @"unknown"]);
#endif
    id r = o_SMRAGesture(self, _cmd, event);
    // (a resize began: by hand -- the title bar's frame from before of the window being resized is older, on 16, 17 and 18 alike, whatever size it
    //  ends at: 17 and 18 resize as Apple has them, with no last step of ours to drop it at; review 1.8.3 L2)
    if (read && phase == 1 && DMTitleRecordSMAny()) {
        unsigned long long e = 0; CGRect st = CGRectNull;
        if (DMSMRARead(self, gSMRAEdgeIv, &e, sizeof e) && e >= 1 && e <= 8 && DMSMRARead(self, gSMRAStartIv, &st, sizeof st) && DMSMRectSane(st)) DMSMRADropTitleRecord(e, st);
    }
    // (1.8.8.3: a resize by hand of a window left partly past the screen's edge keeps it where it is, as Aerial's, Zetsu's and MilkyWay4's resizes
    //  do: its record follows it -- StatusBar.x DMSMPastEdgeResizeBegan; on 16, 17 and 18 alike. The edge and the card as the resize began not
    //  read: nothing followed, the window at its new size is fitted inside as before)
    if (read && phase == 1) {
        unsigned long long e = 0; CGRect st = CGRectNull;
        if (DMSMRARead(self, gSMRAEdgeIv, &e, sizeof e) && e >= 1 && e <= 8 && DMSMRARead(self, gSMRAStartIv, &st, sizeof st) && DMSMRectSane(st)) {
            MSBDResizeSides sd = MSBDResizeSidesOf(e);
            DMSMPastEdgeResizeBegan((sd.left ? kDMSMPastEdgeLeft : 0) | (sd.right ? kDMSMPastEdgeRight : 0) | (sd.top ? kDMSMPastEdgeTop : 0) | (sd.bottom ? kDMSMPastEdgeBottom : 0), st);
        } else DMSMPastEdgeResizeBegan(0, CGRectNull);
    }
    // (17.5.1 measures the edge adjustment -- each step's side = the finger plus it -- as the side minus the finger where the gesture BEGAN, once the
    //  pan had gone its start distance: the side then keeps that much more distance from the finger for the whole drag than it had where the finger
    //  touched down (17.5: {17, 21} for a corner grabbed 6 pt in; a late start {60, 83}), behind the finger in the drag's first direction -- in past
    //  the smallest size and back out, ~20 pt ahead of it. As our Aerial catch-up (-resizeCatchUp:): the adjustment plus the pan's travel before it
    //  began (the event's translation then, from the touch-down), so the side keeps the distance it had from where the finger touched; from the next
    //  step on. Only for a touch-down near the side (the result within 60 pt), each axis the edge drags)
    if (gSMRAOn17 && DMSMRAOurs() && read && phase == 1 && DMSMRARead(self, gSMRAEdgeIv, &edge, sizeof edge) && edge >= 1 && edge <= 8
        && DMSMRARead(self, gSMRAAdjIv, &adj, sizeof adj)) {
        MSBDResizeSides s = MSBDResizeSidesOf(edge);
        CGPoint was = adj;
        if ((s.left || s.right) && fabs(adj.x + t.x) <= 60.0) adj.x += t.x;
        if ((s.top || s.bottom) && fabs(adj.y + t.y) <= 60.0) adj.y += t.y;
        if (!CGPointEqualToPoint(adj, was)) {
            DMSMRAWrite(self, gSMRAAdjIv, &adj, sizeof adj);
            DM_FEATURE_MARK("sm-resize-catch-up");
#if DEBUG
            if (DMTestFlag("/tmp/msb-resizetrace")) DMLog([NSString stringWithFormat:@"[smresize] began %@ from the touch-down: edge adjustment %@ -> %@", NSStringFromCGPoint(t), NSStringFromCGPoint(was), NSStringFromCGPoint(adj)]);
#endif
        }
    }
#if DEBUG
    if (DMTestFlag("/tmp/msb-resizetrace") && read) DMSMRATrace(self, [NSString stringWithFormat:@"event phase %llu translation %@ finger %@%@", phase, NSStringFromCGPoint(t), NSStringFromCGPoint(at),
        gSMRADown.mod == self ? [NSString stringWithFormat:@" (touched down %@)", NSStringFromCGPoint(gSMRADown.down)] : @""]);
#endif
    return r;
}
MSBD_STAGE_MODULE_SHARED void DMSMResizeAnchorInstall(int gen) {   // (optional: once, from the start-up self-check; gen = the layout engine's table, 16 or 17)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBItemResizeGestureSwitcherModifier"), model = objc_getClass("SBChamoisOverlappingModel");
    // (each instance variable by name, of the type read and written here -- its encoding's shape: 16.7.7 names the struct fields, {CGRect="origin"...})
    Ivar (^iv)(const char *, const char *) = ^Ivar(const char *name, const char *type) {
        Ivar v = c ? class_getInstanceVariable(c, name) : NULL;
        const char *t = v ? ivar_getTypeEncoding(v) : NULL;
        return t && [DMSMNormEncoding(t) isEqualToString:DMSMNormEncoding(type)] ? v : NULL;
    };
    gSMRAEdgeIv = iv("_selectedEdge", @encode(unsigned long long)); gSMRAAnchorIv = iv("_resizeAnchor", @encode(unsigned long long));
    gSMRAStartIv = iv("_initialFrameInScreenCoordinates", @encode(CGRect));
    gSMRALocIv = iv("_location", @encode(CGPoint)); gSMRADrawIv = iv("_currentFrameForDrawingInScreenCoordinates", @encode(CGRect));
    gSMRASceneIv = iv("_currentSceneSize", @encode(CGSize));
    Ivar layoutIv = c ? class_getInstanceVariable(c, "_currentAppLayout") : NULL;
    gSMRALayoutIv = layoutIv && ivar_getTypeEncoding(layoutIv) && ivar_getTypeEncoding(layoutIv)[0] == '@' ? layoutIv : NULL;
    gSMRAAdjIv = iv("_locationEdgeAdjustment", @encode(CGPoint));
    BOOL has17 = class_getInstanceVariable(c, "_selectedItemWasInitiallyInDefaultPosition") != NULL;   // (17's other new one: tells the two steps apart)
    SEL stepS = sel_registerName("_responseForGestureUpdateAtGestureEnd:"), sceneS = sel_registerName("_responseForSceneSizeUpdateToSize:center:sceneUpdatesOnly:");
    SEL gestureS = sel_registerName("handleGestureEvent:"), areaS = sel_registerName("stageAreaForResizing");
    Method mStep = c ? class_getInstanceMethod(c, stepS) : NULL, mScene = c ? class_getInstanceMethod(c, sceneS) : NULL, mGesture = c ? class_getInstanceMethod(c, gestureS) : NULL;
    Method mArea = model ? class_getInstanceMethod(model, areaS) : NULL;
    BOOL gestureOK = mGesture && [DMSMSigOfMethod(mGesture) isEqualToString:DMSMExpect(@encode(id), @encode(id), NULL)];
    BOOL sceneOK = mScene && [DMSMSigOfMethod(mScene) isEqualToString:DMSMExpect(@encode(id), @encode(CGSize), @encode(CGPoint), @encode(BOOL), NULL)];
    if (gen == 16) {
        // (16's step as read on 16.7.7: its instance variables -- none of 17's edge adjustment or default position --, the step, the scene's answer,
        //  the model's area for resizing)
        BOOL ok = gSMRAEdgeIv && gSMRAAnchorIv && gSMRAStartIv && gSMRALayoutIv && gSMRALocIv && !gSMRAAdjIv && !has17 && sceneOK && mArea
               && mStep && [DMSMSigOfMethod(mStep) isEqualToString:DMSMExpect(@encode(id), @encode(BOOL), NULL)]
               && [DMSMSigOfMethod(mArea) isEqualToString:DMSMSigRect()];
        if (!ok) {
            DMLog([NSString stringWithFormat:@"[smresize] iPadOS 16's resize step is not as read on 16.7.7 here (ivars %d%d%d%d, no 17 ones %d%d, step %s, scene %d, area %s): a corner drag resizes around the window's centre, as Apple has it",
                gSMRAEdgeIv != NULL, gSMRAAnchorIv != NULL, gSMRAStartIv != NULL, gSMRALayoutIv != NULL, !gSMRAAdjIv, !has17, mStep ? method_getTypeEncoding(mStep) : "-", sceneOK, mArea ? method_getTypeEncoding(mArea) : "-"]);
            return;
        }
        MSHookMessageEx(model, areaS, (IMP)DMSMRAArea, (IMP *)&o_SMRAArea);
        MSHookMessageEx(c, stepS, (IMP)DMSMRAStep16, (IMP *)&o_SMRAStep16);
        MSHookMessageEx(c, sceneS, (IMP)DMSMRASceneSize, (IMP *)&o_SMRASceneSize);
        gSMRAOn16 = o_SMRAArea && o_SMRAStep16 && o_SMRASceneSize;
        if (gSMRAOn16 && gestureOK) MSHookMessageEx(c, gestureS, (IMP)DMSMRAGesture, (IMP *)&o_SMRAGesture);   // (16: the touch-down, for the grab offset)
        DMLog(gSMRAOn16 ? [NSString stringWithFormat:@"[smresize] a corner or side drag keeps the window's opposite corner (iPadOS 16's resize step held at the window's own frame)%@",
                           o_SMRAGesture ? @", the side its distance from where the finger touched" : @" -- the side at the finger (the gesture event is not as read)"]
                        : @"[smresize] the resize hooks did not all go in");
        return;
    }
    BOOL ok = gSMRAEdgeIv && gSMRAAdjIv && gestureOK;
    if (!ok) {
        DMLog([NSString stringWithFormat:@"[smresize] iPadOS 17's resize gesture is not as read on 17.5.1 here (ivars %d%d, gesture %d): a dragged side stays behind the finger by the pan's start distance, as Apple has it",
            gSMRAEdgeIv != NULL, gSMRAAdjIv != NULL, gestureOK]);
        return;
    }
    MSHookMessageEx(c, gestureS, (IMP)DMSMRAGesture, (IMP *)&o_SMRAGesture);
    gSMRAOn17 = o_SMRAGesture != NULL;
#if DEBUG
    if (sceneOK) MSHookMessageEx(c, sceneS, (IMP)DMSMRASceneSize, (IMP *)&o_SMRASceneSize);   // (17: only the trace -- gSMRAOn16 is off)
#endif
    DMLog(gSMRAOn17 ? @"[smresize] a dragged side keeps its distance from where the finger touched (17's edge adjustment caught up with the pan's start)"
                    : @"[smresize] the resize hook did not go in");
}
// ==== END SECTION: SMResizeAnchor.h ====
// ===== end Stage Manager module body =====
MSBD_INTERNAL void MSBDStage_DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated) { DMAutoHideSMSlideBars(show, h, animated); }
MSBD_INTERNAL CGFloat MSBDStage_DMAutoHideSMSlideDrawn(UIView *bar) { return DMAutoHideSMSlideDrawn(bar); }
MSBD_INTERNAL BOOL MSBDStage_DMAutoHideSMPressHolds(void) { return DMAutoHideSMPressHolds(); }
MSBD_INTERNAL void MSBDStage_DMSMBarsForEnvironment(long long mode) { DMSMBarsForEnvironment(mode); }
MSBD_INTERNAL void MSBDStage_DMSMBringToFront(NSString *key) { DMSMBringToFront(key); }
MSBD_INTERNAL NSString * MSBDStage_DMSMCardBundle(UIView *card) { return DMSMCardBundle(card); }
MSBD_INTERNAL UIView * MSBDStage_DMSMCardFor(NSString *key) { return DMSMCardFor(key); }
MSBD_INTERNAL BOOL MSBDStage_DMSMCardGoesHome(UIView *card) { return DMSMCardGoesHome(card); }
MSBD_INTERNAL BOOL MSBDStage_DMSMCardHasBar(UIView *card) { return DMSMCardHasBar(card); }
MSBD_INTERNAL BOOL MSBDStage_DMSMCardInSwitcher(UIView *card) { return DMSMCardInSwitcher(card); }
MSBD_INTERNAL UIView * MSBDStage_DMSMCardOfView(UIView *v) { return DMSMCardOfView(v); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMChrome(UIView *card) { DMSMChrome(card); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMChromeOnTop(UIView *card, UIView *bar) { DMSMChromeOnTop(card, bar); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDebugBars(void) { DMSMDebugBars(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDebugPtrState(void) { DMSMDebugPtrState(); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMItemInFront(NSDictionary *map, id item, long long *newest) { return DMSMItemInFront(map, item, newest); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMLogCorners(void) { DMSMLogCorners(); }
#endif
MSBD_INTERNAL SBAppSwitcherPageView * MSBDStage_DMSMPageViewOf(UIView *card) { return DMSMPageViewOf(card); }
MSBD_INTERNAL void MSBDStage_DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show) { DMSMPlaceGrips(card, bundle, show); }
MSBD_INTERNAL BOOL MSBDStage_DMSMScreenInSwitcher(UIScreen *screen) { return DMSMScreenInSwitcher(screen); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at) { return DMSMSnapMoveTarget(key, card, t, at); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit) { return DMSMTitleBarAtScreenPoint(p, screen, hit); }
MSBD_INTERNAL BOOL MSBDStage_DMSMTitleBarDragTouch(id manager, UIGestureRecognizer *g, UITouch *t) { return DMSMTitleBarDragTouch(manager, g, t); }
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowBundles(void) { return DMSMWindowBundles(); }
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowKeysOn(UIScreen *screen) { return DMSMWindowKeysOn(screen); }
MSBD_INTERNAL BOOL MSBDStage_DMSwitcherEnvOfView(UIView *v, long long *env) { return DMSwitcherEnvOfView(v, env); }
MSBD_INTERNAL id MSBDStage_DMSwitcherObjCall(id obj, NSString *name) { return DMSwitcherObjCall(obj, name); }
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMBars_ref(void) { return &gSMBars; }
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMCards_ref(void) { return &gSMCards; }
MSBD_INTERNAL NSString * __strong *MSBDStage_gSMFullActive_ref(void) { return &gSMFullActive; }
MSBD_INTERNAL char *MSBDStage_kSMGripLKey_ref(void) { return &kSMGripLKey; }
MSBD_INTERNAL char *MSBDStage_kSMGripRKey_ref(void) { return &kSMGripRKey; }
