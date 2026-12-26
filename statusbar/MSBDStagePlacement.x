// MSBDStagePlacement.x -- the Stage Manager module (M08), one of its unit files: where a window goes: fitted into its desktop, new windows' frames,
// Fit to Window, Swap and the layouts, places kept through minimize and close, the re-fit under another bar. Moved out of MSBDStageManager.x
// unchanged after 1.8.9.9 (behaviour as in 1.8.9.9); what the module's files share is in MSBDStageManagerInternal.h.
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
static inline BOOL MSBDGuidedAccessActive(void) __attribute__((noinline));   // (common/GuidedAccess.h; alone here in DMSMJoinDesktop)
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
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestWindow(NSString *key, id attrs, long policy);   // (Stage Manager engine)
MSBD_STAGE_MODULE_SHARED BOOL DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size);
MSBD_STAGE_MODULE_SHARED id DMSMFrontStage(void);
MSBD_STAGE_MODULE_SHARED void DMSMDismissOtherFullScreen(id stage, NSString *keepKey);
MSBD_STAGE_MODULE_SHARED void DMSMRefitOldTopTick(void);   // (1.7.2 item 9: windows placed with the 24 pt bar's top, re-fitted once -- after the SMHome.h include)
static void DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places);
MSBD_STAGE_MODULE_SHARED void DMSMLibraryLaunched(NSString *bundle);   // (an app opened while the App Library shows closes it: 1.7.5 item 12)
MSBD_STAGE_MODULE_SHARED void DMSMForgetApp(NSString *bundle);
static CGRect DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen);   // (a layout slot's frame, never narrower than a window can be)
static CGRect DMSMNewWindowFrameIn(CGRect u, CGSize scr, id identity);   // (Window Size's place for a new window, Default too -- that display's Window Size, 1.8.7)
static CGRect DMSMOpeningFrameIn(NSString *bundle, CGRect u, CGSize scr, id identity, BOOL *atFill);   // (where a window with no size of its own opens: the app's own size first, App Window Sizes 1.8.8)
static int DMWindowSizeChoiceFor(id identity);   // (1.8.7: Window Size for the display a window opens on; the iPad's gWindowSizeChoice)
static BOOL DMNewWindowsFillFor(id identity);    // (... and New Windows Open at Fill; the iPad's gNewWindowsFill)
static CGRect DMSMUsableAreaForStage(id stage, CGSize *screenOut);
MSBD_STAGE_MODULE_SHARED CGRect DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_STAGE_MODULE_SHARED NSDictionary<NSString *, NSValue *> *DMSMOpenWindowFrames(void);
static BOOL DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout);
static BOOL DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *keyToLayout, id stage);
static BOOL DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage);   // (... each place a layout's name, or the whole window's frame)
static BOOL DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *keyToPlace, id stage, NSSet<NSString *> *placedByUser);   // (the same; the windows named in the set as the user's, DMSMAttrPlacedByUser, and they keep their behind-the-Dock mark)
static id DMSMNoFitPlace(id stage);   // (No Fit's free window: the middle place with room around it, or Window Size's window)
static id DMSMAttrsForLayoutIn(id attrs, NSString *name, id stage);   // (a window at a layout slot on its stage's screen)
static id DMSMAttrsForFrameIn(id attrs, CGRect w, id stage);   // (... at a frame of the whole window, our title bar included)
static id DMSMWorkingStage(void);
static NSString *DMSMSlotNameForFrameIn(CGRect f, id stage);
MSBD_STAGE_MODULE_SHARED void DMSMFitTick(BOOL force);
static void DMSMFitForgetClosed(NSString *opening);   // (Fit forgets the windows that closed: DMSMFitTick, and where a window opens)
static CGRect DMSMClosedPlaceOn(NSString *key, id identity, CGSize scr);   // (where a window of the app closed last while it runs: DMSMOpensAtOwnSize)
static void DMSMClosedPlaceSizeChanged(NSString *bundle);   // (App Window Sizes: DMSMAppSizeForgetPlace)
static void DMSMFitBackFree(NSString *key);   // (a window back from full screen as a free window gives its tile up: DMSMJoinAttributesOn)
static void DMSMFitBackAsNew(NSString *key);   // (... as a window Fit tiles, with no place of its own: a new window, its old tile no way back -- DMSMJoinAttributesOn)
#if DEBUG
static void DMSMFitDebugState(void);   // (the smfit trigger: Fit's memory with the Stage Manager engine)
#endif
static BOOL DMSMTurnSettling(void);   // (the screen changed shape a moment ago, or the switcher is still animating the turn)
MSBD_STAGE_MODULE_SHARED id DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage);
static id DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity);
static BOOL DMSMSetFullScreenInStage(NSString *key, BOOL front);
static BOOL DMSMFrontIsFullScreen(void);
static NSString *DMSMFullScreenBundle(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMFullScreenKey(void);
static BOOL DMSMWindowsBehindFullScreen(void);
static void DMSMWindowsForward(BOOL forward);
MSBD_STAGE_MODULE_SHARED long DMSMPolicyOf(id attrs);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrsFullScreen(id attrs);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWorkspaceBusy(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMToggleZoom(NSString *bundle);
static void DMSMSpreadFit(int tries);
__attribute__((noinline)) static void DMSMAppSizeForgetPlace(NSString *bundle);   // (with Stage Manager's Fit to Window)
MSBD_STAGE_MODULE_SHARED void DMSMBarsSettleSoon(NSString *why);         // (below, with DMSMRefreshBars: the top bar decided again once the switcher has settled)
static void DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged);
MSBD_STAGE_MODULE_SHARED BOOL DMSMOpensAsWindow(NSString *key, BOOL windowed, BOOL minimized);   // (below DMSMAddToStage: a minimized window comes back as that window)

// ---- a window's place as Stage Manager reads it, fitted into the desktop of its screen (SMFit.h, Mac test tools/test-smfit.sh) ------------------------
// The card area of a screen's desktop (u: DMSMUsableAreaFor..., the window area under the menu bar, above the Dock): under our title bar as well;
// behindDock: down to the screen's bottom edge (a window the user dragged behind the Dock keeps that place, gSMBehindDock).
static CGRect DMSMCardDesk(CGRect u, CGSize scr, BOOL behindDock) {
    CGFloat top = CGRectGetMinY(u) + kSMBarH, bottom = behindDock ? scr.height : CGRectGetMaxY(u);
    return CGRectMake(CGRectGetMinX(u), top, CGRectGetWidth(u), bottom - top);
}
// A window coming back at its own place as it joins a desktop (DMSMJoinAttributesOn: minimized and opened again -- its Dock icon, the Home Screen,
// Command-Tab, the App Switcher --, or back from our full screen at its place before): where the user left it, as our requests keep a window
// (DMSMAttrsFitScreen) and as Aerial's, Zetsu's and MilkyWay4's windows come back from minimized where they were (DMSurfaceWindowForApp): let go
// partly past the screen's edge (its record, kept by the rule against the desktop as it is now, DMSMPastEdgeHeldAt), or put behind the Dock
// (gSMBehindDock: inside the screen down to its bottom). Any other is fitted inside the desktop above the Dock, as before. (1.8.8.3: a window let
// go past the right edge, minimized by its yellow light or by Home and opened again from its Dock icon came back inside, its right edge on the
// screen's: 16.7.7 device pass; one behind the Dock came back above it.) pts and cp: the card's size and centre in points of the screen scr, u its desktop.
static void DMSMJoinOwnPlace(NSString *key, CGSize *pts, CGPoint *cp, CGSize scr, CGRect u) {
    CGPoint keep = *cp;
    if (DMSMPastEdgeHeldAt(*cp, *pts, scr, &keep)) {
        DM_FEATURE_MARK("sm-past-edge-join");
        DMLog([NSString stringWithFormat:@"[smpast] %@ comes back at its place past the screen's edge (centre %@, size %@)", DMSMKeyText(key), NSStringFromCGPoint(keep), NSStringFromCGSize(*pts)]);
        *cp = keep;
        return;
    }
    DMSMFitInDesk(pts, cp, DMSMCardDesk(u, scr, DMSMKeySetHas(gSMBehindDock, key)));
}
// A window's attributes made to fit the screen of `identity` as it is NOW: the size read in points of its OWN reference rectangle (Stage Manager reads
// a size as a fraction of the reference kept with the attributes, not of the screen -- a window made in portrait keeps portrait's after a turn, so
// it came back 737 pt tall into the 649 pt landscape desktop and Stage Manager kept its bottom above the Dock by pushing its top 40 pt above the
// screen: no title bar, no traffic lights, iPad 2 3 Oct), at most the desktop, all of it inside (DMSMFitInDesk: when too big, top and left edges
// win), handed over as fractions of THIS screen. Full-screen attributes (policy 2), sizes Stage Manager works out itself and attributes that fit
// already are returned as they are (no rewrite). bundle: for the log.
// Menu Bar Size (1.7.3): a window placed under a bar of another height, not yet re-fitted (DMSMSizeRefitPending), is first re-fitted under the bar
// now -- under a taller one keeping its bottom (DMSMAttrsRefitTop) -- before the fit below, which moves a window that starts above the desktop down
// whole: the start's own request hands the stage on screen over through here before DMSMRefitOldTopTick runs, and a top-left quarter came back 13 pt
// lower with its size, its bottom past its 6 pt gap (A12Z, Small -> Large).
static id DMSMAttrsRefitTop(id attrs, NSString *who, BOOL old24, BOOL sized, double placedTop);
static BOOL DMSMSizeRefitPending(double *placedTop);
static id DMSMAttrsFitScreen(id attrs, id identity, BOOL behindDock, NSString *bundle) {
    if (!DMSMIsAttrs(attrs) || DMSMAttrsFullScreen(attrs)) return attrs;
    double placedTop = NAN;
    if (DMSMIsMainIdentity(identity) && DMSMSizeRefitPending(&placedTop)) { id r = DMSMAttrsRefitTop(attrs, bundle, NO, YES, placedTop); if (r) attrs = r; }
    DMSMAttributedSize sz; CGPoint c;
    if (!DMSMAttrAttributedSize(attrs, &sz) || !DMSMAttrCenter(attrs, &c)) return attrs;
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForIdentity(identity, &scr);
    if (scr.width < 1.0 || scr.height < 1.0 || CGRectIsEmpty(u) || CGRectIsNull(u)) return attrs;
    CGSize pts = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, scr), was = pts;
    if (pts.width <= 0 || pts.height <= 0) return attrs;   // (a size Stage Manager works out itself: its grid caps it, _nearestGridSizeForSize)
    CGPoint cp = CGPointMake(c.x * scr.width, c.y * scr.height), wasC = cp;
    // (1.8.8.3: a window the user let go partly past the screen's edge, at that very place, keeps it -- by SMPastEdge.h's rule against the desktop as
    //  it is now; every other window is fitted inside)
    if (DMSMPastEdgeHeld(cp, pts, scr)) { if (!DMSMPastEdgeKeepIn(&cp, pts, scr, u)) return attrs; }
    else if (!DMSMFitInDesk(&pts, &cp, DMSMCardDesk(u, scr, behindDock))) return attrs;
    DMSMAttributedSize ns = sz;
    ns.normalizedSize = CGSizeMake(pts.width / scr.width, pts.height / scr.height); ns.type = 0;
    ns.referenceBounds = CGRectMake(0, 0, scr.width, scr.height);
    id a = DMSMAttrWith(attrs, ns, CGPointMake(cp.x / scr.width, cp.y / scr.height), DMSMPolicyOf(attrs), -1);
    if (!a) return attrs;   // (refused: as it was -- Stage Manager's constraint still keeps the top edge inside, DMSMConstrainEdges16)
    DM_FEATURE_MARK("sm-fit-screen");
    DMLog([NSString stringWithFormat:@"[sm] %@: window fitted to the screen as it is now: %.0f x %.0f pt at %.0f, %.0f (size %@ of reference %@) -> %.0f x %.0f pt at %.0f, %.0f",
        bundle ?: @"?", was.width, was.height, wasC.x - was.width / 2.0, wasC.y - was.height / 2.0, NSStringFromCGSize(sz.normalizedSize), NSStringFromCGRect(sz.referenceBounds),
        pts.width, pts.height, cp.x - pts.width / 2.0, cp.y - pts.height / 2.0]);
    return a;
}
// 1.7.2 item 9 (DMRefitTopWanted): a window's attributes with its top at the 24 pt bar's old top -- the whole window, our title bar on top: 24, its
// card 24 + 24 down -- moved up under the bar this iPad has (MSBDMenuBarRefitTop: a window down to the desktop's bottom keeps its bottom). Measured
// on the iPad's screen as it is now, as DMSMAttrsFitScreen measures; nil when it is not at the old top (or full screen, or not readable).
// Menu Bar Size (1.7.3; `sized`): a window placed under a bar of another height -- placedTop, the top under it (NAN: not known, before 1.7.3) -- goes
// under the bar now (MSBDMenuBarRefitSize: under a taller bar keeping its bottom, from a shorter bar's old top up), after item 9's step. A window
// whose size Stage Manager works out itself (its default size: no points in its attributes) is measured by its card when it is on screen (`key`):
// it was skipped, so a window at Medium's top stayed there back at Small, a 10 pt band of wallpaper under the bar (17.5 device pass); it is handed
// back with that size.
static id DMSMAttrsRefitTop(id attrs, NSString *key, BOOL old24, BOOL sized, double placedTop) {
    if (!DMSMIsAttrs(attrs) || DMSMAttrsFullScreen(attrs)) return nil;
    NSString *who = key ? DMSMKeyText(key) : nil;
    DMSMAttributedSize sz; CGPoint c;
    if (!DMSMAttrAttributedSize(attrs, &sz) || !DMSMAttrCenter(attrs, &c)) return nil;
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForIdentity(nil, &scr);
    if (scr.width < 1.0 || scr.height < 1.0 || CGRectIsEmpty(u) || CGRectIsNull(u)) return nil;
    CGSize pts = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, scr);
    if ((pts.width <= 0 || pts.height <= 0) && sized && key) {   // (Stage Manager's own size: its card's, on screen)
        UIView *card = DMSMCardFor(key);
        if (card.window && !DMSMCardIsFullSize(card)) pts = card.bounds.size;
    }
    if (pts.width <= 0 || pts.height <= 0) return nil;
    CGPoint cp = CGPointMake(c.x * scr.width, c.y * scr.height);
    double y = cp.y - pts.height / 2.0 - kSMBarH, h = pts.height + kSMBarH, oldY = y, oldH = h;   // (the whole window)
    BOOL moved = old24 && MSBDMenuBarRefitTop(&y, &h, kMSBDMenuBarDefault, DMMenuBarHeight(), CGRectGetMaxY(u));
    if (sized && MSBDMenuBarRefitSize(&y, &h, placedTop, DMMenuBarHeight(), CGRectGetMaxY(u), MSBDWindowMinSize().height)) moved = YES;
    if (!moved) return nil;
    CGSize np = CGSizeMake(pts.width, h - kSMBarH);
    CGPoint nc = CGPointMake(cp.x, y + kSMBarH + np.height / 2.0);
    DMSMAttributedSize ns = sz;
    ns.normalizedSize = CGSizeMake(np.width / scr.width, np.height / scr.height); ns.type = 0;
    ns.referenceBounds = CGRectMake(0, 0, scr.width, scr.height);
    id a = DMSMAttrWith(attrs, ns, CGPointMake(nc.x / scr.width, nc.y / scr.height), DMSMPolicyOf(attrs), -1);
    if (a) DMLog([NSString stringWithFormat:@"[menubar] %@: placed with %@ (top %.1f, %.0f pt tall) -- now under the %.0f pt bar: %.0f x %.0f pt at %.1f",
        who ?: @"a window", sized ? (isfinite(placedTop) ? [NSString stringWithFormat:@"the %.0f pt bar's top", placedTop] : @"the Small bar's top") : @"the 24 pt bar's top",
        oldY, oldH, DMMenuBarHeight(), np.width, np.height + kSMBarH, y]);
    return a;
}
// Every window a plan names (@[entity, role, attributes] each) fitted to the screen it is asked on -- the one place where our requests and launch
// plans hand windows to Stage Manager (DMSMRequestOn / DMSMRequestOnWhole below, and the launch plans of DMSMJoinDesktop and the Mac Switcher): a
// window coming back from full screen, from another desktop or from a hidden stage after a turn is never asked for bigger than the desktop.
MSBD_STAGE_MODULE_SHARED NSArray<NSArray *> *DMSMPlanFitted(id identity, NSArray<NSArray *> *plan) {
    NSMutableArray *out = nil;
    for (NSUInteger i = 0; i < plan.count; i++) {
        NSArray *row = plan[i];
        if (![row isKindOfClass:[NSArray class]] || row.count != 3) return plan;   // (malformed: the plan check refuses it as it is)
        NSString *key = DMSMEntityKey(row[0]);   // (the window: behind the Dock is a window's place, M-2)
        id a = DMSMAttrsFitScreen(row[2], identity, DMSMKeySetHas(gSMBehindDock, key), key ? DMSMKeyText(key) : nil);
        if (a == row[2]) continue;
        if (!out) out = [plan mutableCopy];
        out[i] = @[row[0], row[1], a];
    }
    return out ?: plan;
}
// The iPad turned: the stages NOT on screen (other Mac Switcher desktops, minimized windows, the stage left for the Home Screen) keep the other
// shape's sizes too, and Stage Manager brings them back by itself later -- a minimized Settings opened again in landscape came back at portrait's
// 461 x 870 pt, its bottom and resize corners past the screen's edge. Their windows are fitted to the new shape now, in the switcher's model only (no
// request): iPadOS 16.7.7 changes the stage in place and hands the same object back; a new object is put in its place (replaceAppLayout:
// withAppLayout:, as when another engine takes over, DMSMFlattenStages). onScreen: the stage whose windows the turn handler asked for itself. Not
// during a desktop switch (its plan reads these stages; the plan is fitted anyway, DMSMPlanFitted).
// 1.7.4 (TurnPlace.h, item 11): a window of such a stage first goes where the turn rule puts it -- its layout of the new shape (a hidden desktop's
// Fill window kept the portrait width after a round trip: fitted into portrait, it fitted landscape as it was), else where it was the last time the
// screen had this shape -- from what DMSMTurnNote kept of it when it was last on screen (layouts / places, as the turn read them); then fitted as
// before. A window full screen there stays so.
static void DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places) {
    if (!DMSMEngine() || gMSWSwitching) return;
    int n = 0, laid = 0, back = 0;
    NSString *shape = DMSMShapeKey([UIScreen mainScreen].bounds.size);
    for (id al in [DMSMRecentStages() copy]) {
        if ((onScreen && [al isEqual:onScreen]) || !DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        NSDictionary *m = DMSMStageItemsMap(al);
        id st = al; BOOL fitted = NO;
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            id a = m[it];
            if (k && !DMSMAttrsFullScreen(a)) {
                NSString *lay = layouts[k];
                NSValue *was = lay ? nil : places[k][shape];
                id placed = lay ? DMSMAttrsForLayoutIn(a, lay, al) : (was ? DMSMAttrsForFrameIn(a, was.CGRectValue, al) : nil);
                if (placed) { a = placed; if (lay) laid++; else back++; }
                if (placed && !lay) { if (!gSMTurnPlaced) gSMTurnPlaced = [NSMutableDictionary dictionary]; gSMTurnPlaced[k] = was; }   // (in no layout while it stays there, 1.7.5 item 14)
            }
            id f = DMSMAttrsFitScreen(a, nil, DMSMKeySetHas(gSMBehindDock, k), k ? DMSMKeyText(k) : nil);
            if (f == m[it]) continue;
            id ns = DMSMStageWithAttrs(st, f, it);
            if (ns) { st = ns; fitted = YES; }
        }
        if (fitted && (st == al || DMSMReplaceStage(al, st))) n++;   // (the same object: changed in place, nothing to replace)
    }
    if (laid || back) DM_FEATURE_MARK("sm-turn-hidden-layouts");
    if (n) { DM_FEATURE_MARK("sm-turn-fit-hidden"); DMLog([NSString stringWithFormat:@"[sm] the iPad turned: %d stage(s) not on screen fitted to the new shape (in the model; %d window(s) into their layout, %d back where they were in this shape)", n, laid, back]); }
}
// A workspace transition on the display of `identity` naming these windows (DMSMRequestPlan, SMEngineAPI.h: the whole plan checked first).
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestOn(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity) {
    return DMSMRequestPlan(identity, DMSMIsMainIdentity(identity), label, DMSMPlanFitted(identity, plan), allowed, frontEntity, NO);
}
// The same for a plan that is a whole stage (a Mac Switcher desktop): the windows of the stage on screen that the plan does not name are not kept.
static BOOL DMSMRequestOnWhole(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity) {
    return DMSMRequestPlan(identity, DMSMIsMainIdentity(identity), label, DMSMPlanFitted(identity, plan), allowed, frontEntity, YES);
}
// The same for a window added to the stage on screen: the roles of that stage's windows (keepRoles) stay as they are, every other window role is
// emptied -- left unset, SpringBoard laid the added app's own last stage under it, and the windows that once shared it came along (SMEngineAPI.h
// DMSMCtxClearRolesExcept).
static BOOL DMSMRequestOnKeeping(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, NSSet<NSNumber *> *keepRoles) {
    return DMSMRequestPlanEx(identity, DMSMIsMainIdentity(identity), label, DMSMPlanFitted(identity, plan), allowed, frontEntity, NO, keepRoles ?: [NSSet set]);
}
// The window a transition brings forward is also the stage's frontmost -- the one with keyboard focus, which Stage Manager credits the next
// touches to. Only the order (lastInteractionTime) was set before: after a return from full screen Settings was in front but Clock kept the focus,
// and the next drag in Settings bumped Clock. (DMSMCtxMarkFrontmost, passed as each plan's front entity)
// A new stage with the app full screen (from the Home Screen, apps not opening as windows). template: any window's attributes, re-made full screen.
static BOOL DMSMOpenFullScreenStage(NSString *bundle, id template, id identity) {
    DMSMAttributedSize sz;
    if (!template || !DMSMAttrAttributedSize(template, &sz)) return NO;
    sz.normalizedSize = CGSizeMake(1.0, 1.0); sz.type = 3;
    id a = DMSMAttrWith(template, sz, CGPointMake(0.5, 0.5), 2, -1);
    id entity = DMSMNewEntity(bundle, identity);
    if (!a || !entity) return NO;
    if (!DMSMRequestOnKeeping(identity, nil, @[@[entity, @1, a]], [NSSet setWithObject:@1], entity, nil)) return NO;   // (alone: no window of its last stage with it)
    DMLog([NSString stringWithFormat:@"[smengine] %@ opened full screen (apps do not open as windows)", bundle]);
    return YES;
}
// An app opened from the Home Screen or the Dock while a stage is on screen joins that stage as another window (like opening an app on a Mac),
// instead of Stage Manager's own "a new stage for every app". Layout roles: 1 primary, 2 side, 5 "additional side 0", 6.. the next ones.
// NO (the normal launch) when no stage is on screen, the app is already on the stage (the tap brings it forward), or the stage is full.
// (the roles a window joining a stage takes, first free first: SMRoles.h's table -- SpringBoard's own window roles, 1, 2, 5-9 on 16.7.7; until
//  sm-nolimit the engine had its own copy of Apple's 4: 1, 2, 5, 6)
MSBD_STAGE_MODULE_SHARED NSSet<NSNumber *> *DMSMNewWindowRoles(void) { return DMSMWindowRoleSet(); }
static BOOL gSMSkipFitAsk = NO;   // (the launch after the Fit question: not asked again)
// Fit to Window with two tiles: the third window is asked about BEFORE its app starts (the other engines' order, DMPromptBeforeLaunch). Launched first,
// it opened while the question was up and could end up behind the two tiles, needing another tap in the Dock (iPad 2, 29 Sep).
// (the stage's windows that take part, as the other engines count them: a No Fit window there is none -- with one on the desktop the third window
//  was tiled without the question, where Aerial, Zetsu and MilkyWay4 ask; a regular window over the tiles is one, it joins with the new one)
static BOOL DMSMOpensAtOwnSize(NSString *key);   // (below, with the join)
static BOOL DMSMFitAsksAbout(NSString *bundle, NSArray<NSString *> *stageKeys, NSString **leftOut, NSString **rightOut) {
    NSUInteger takingPart = 0;
    for (NSString *k in stageKeys) if (!DMSMKeySetHas(gSMFreeWindows, k)) takingPart++;
    if (gSMSkipFitAsk || !DMFitEnabled() || takingPart != 2 || gSMFitSlots.count != 2 || DMSMKeySetHas(gSMFreeWindows, bundle) || gSMFitPending[bundle] || (gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue])) return NO;   // (gSMFitPending: asked already, its launch on the way)
    // (New Windows Open at Fill: a window with no size of its own opens at Fill, which Fit leaves out: no question, as on the other engines,
    //  DMThirdWindowSides -- the very answer its join gives, DMSMOpensAtOwnSize; an app with a size of its own other than Fill is tiled under Fit
    //  and asked like any other window, and an app at Fill is left out as before: 381d)
    if (!MSBDFitTakesOpening(YES, MSBDOpensFree(DMAppSizeOf(DMSMKeyBundle(bundle)), gNewWindowsFill, DMSMOpensAtOwnSize(bundle), NO))) return NO;
    NSString *leftB = nil, *rightB = nil;   // (the two tiled windows' keys)
    for (NSString *k in stageKeys) { NSString *slot = gSMFitSlots[k]; if ([slot isEqualToString:@"left"]) leftB = k; else if ([slot isEqualToString:@"right"]) rightB = k; }
    if (!leftB || !rightB) return NO;
    if (leftOut) *leftOut = leftB;
    if (rightOut) *rightOut = rightB;
    return YES;
}
// The question, then the app opened by open(), then its window tiled once it is there.
static void DMSMFitAskThen(NSString *bundle, NSString *leftB, NSString *rightB, void (^open)(void)) {
    DM_FEATURE_MARK("sm-fit-ask-before-launch");
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: asking where %@ goes before launching it", bundle]);
    NSString *newB = [bundle copy];
    DMPromptForSideApply(nil, newB, leftB, rightB, ^(NSString *side) {
        // (newB is the app: its window does not exist yet -- it takes the app's entry over when it comes, DMSMFitTick)
        if (!gSMFitPending) gSMFitPending = [NSMutableDictionary dictionary];
        gSMFitPending[newB] = @(CACurrentMediaTime());
        if ([side isEqualToString:@"none"]) {   // No Fit: it opens free, in the middle; the two tiles stay
            if (!gSMFreeWindows) gSMFreeWindows = [NSMutableSet set];
            [gSMFreeWindows addObject:newB];
        } else if ([side isEqualToString:@"left"]) gSMFitSlots = [@{newB: @"topleft", leftB: @"bottomleft", rightB: @"right"} mutableCopy];
        else if ([side isEqualToString:@"right"]) gSMFitSlots = [@{newB: @"topright", rightB: @"bottomright", leftB: @"left"} mutableCopy];
        // (no choice: the default arrangement -- the new window in the left half, the two others keeping their places as far as they can
        //  (FitPlan.h), as with the other engines (DMSetSideChoiceGroup). The two tiles were dropped, so the two windows took the right side
        //  in the order of their last use)
        else gSMFitSlots = [@{leftB: @"left", rightB: @"right"} mutableCopy];
        gSMSkipFitAsk = YES;
        open();
        gSMSkipFitAsk = NO;
        // (once its window is there: tiled with the others, or centred when it is free)
        __block int tries = 0;
        __block void (^wait)(void);
        void (^w)(void) = ^{
            if ([DMSMWindowBundles() containsObject:newB]) {
                if (DMSMKeySetHas(gSMFreeWindows, newB)) { id st = DMSMFrontStage(); DMTitleRecordSMPlan(@{newB: DMSMNoFitPlace(st)}, st); DMSMApplyPlacesIn(@{newB: DMSMNoFitPlace(st)}, st); }   // (newB: the app's newest window = the new one; the middle place, or Window Size's window)
                else DMSMFitTick(YES);
                wait = nil; return;
            }
            if (++tries > 40) { wait = nil; return; }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), wait);
        };
        wait = w;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), wait);
    });
    if (![gSidePromptCtx[@"decided"] boolValue]) gSidePromptCtx[@"heldOpen"] = @YES;   // (this question holds a launch: DMShowSidePrompt reads the lock state again at its answer)
}
// (debug: why an icon tap was not added to the stage -- the normal launch then, joined by DMSMJoinDesktop. Release: just NO)
static BOOL DMSMAddNo(NSString *bundle, NSString *why) { DMLog([NSString stringWithFormat:@"[smtap] %@: not added to the stage (%@) -- the normal launch", bundle, why]); return NO; }
// (the app an icon tap at the Home Screen hands to SpringBoard's own launch, and when: a launch that SpringBoard then builds as the app's whole
//  last stage opens that app alone -- SMLaunchAlone.h, DMSMJoinStageAsked)
static NSString *gSMHomeTapApp = nil;
static CFTimeInterval gSMHomeTapAt = 0;
static void DMSMNoteHomeTap(NSString *bundle) { gSMHomeTapApp = [bundle copy]; gSMHomeTapAt = CACurrentMediaTime(); }
MSBD_STAGE_MODULE_SHARED NSString *DMSMHomeTapLaunching(void) { return gSMHomeTapApp && CACurrentMediaTime() - gSMHomeTapAt < 2.0 ? gSMHomeTapApp : nil; }
// A tap on an app's icon at the Home Screen while apps open full screen (Open Apps as Windows off): has the app a minimized WINDOW, one that comes
// back as that window (DMSMOpensAsWindow, 1.4.5: minimized at a window size of its own, by its yellow light or by Home with Home Minimizes Windows)?
// Then the tap is SpringBoard's own launch, which opens it, and the join brings it back as that window (DMSMJoinDesktop), as with Open Apps as
// Windows on, from the Dock with a stage on screen, and on the other engines. The Home Screen's branch made a full-screen stage of the app at once
// (DMSMOpenFullScreenStage) without asking, so the window came back full screen (1.8.7.4, audit M13 of 1.8.7.2). Each minimized window of the app by
// its own key (an older version's entry by app: the app's newest window); a full-screen app sent to the background answers NO, and its app opens full
// screen as before.
static BOOL DMSMHomeTapBringsWindow(NSString *bundle) {
    for (NSString *k in [DMSMMinimizedSet() allObjects]) if ([DMSMKeyBundle(k) isEqualToString:bundle] && DMSMOpensAsWindow(k, NO, YES)) return YES;
    return NO;
}
// A tap kept until its app's quit was over, done again: added to the stage, else the app's own launch. On another display the icon is tapped once more, as
// it was: SpringBoard's launch from there opens the app there. By its name it opened on the display in use, and after the quit of the only window on a TV
// there is no stage to add it to.
static void DMSMTapAgain(NSString *bundle, UIView *from) {
    SEL tap = NSSelectorFromString(@"_handleTap");
    UIScreen *there = from.window.screen;
    if (there && there != [UIScreen mainScreen] && [from respondsToSelector:tap] && [DMIconViewApp(from) isEqual:bundle]) {
        DMLog([NSString stringWithFormat:@"[smengine] %@: its icon on the other display is tapped again, its quit is over", bundle]);
        ((void (*)(id, SEL))objc_msgSend)(from, tap);
        return;
    }
    if (!DMSMAddToStage(bundle, from)) DMOpenApp(bundle);
}
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);   // (372d: MSBDWebAppDock.m)
static NSArray<NSString *> *DMSMFitKeptAway(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots);   // (1.8.8 H2: below, with Fit's look)
MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(NSString *bundle, UIView *from) {   // from: the icon tapped (its display: the iPad or the TV)
    DM_FEATURE_MARK("sm-add-to-stage");
    if (!DMSMEngine() || !bundle.length || DMTestFlag("/tmp/msb-sm-noadd")) return NO;
    DMSMMinimizedLook();   // (a minimized window gone since the last look -- its card swiped away, the Dock tapped in the App Switcher -- is not read below as the app's new window: no old picture over it)
    if (MSBDWebAppEngineBlocksOpen(bundle)) return YES;   // (372d: its profile was last used with a newer web engine: no launch, the tap handled)
    // (quit a moment ago, its process still ends: the tap is kept and done again once that is over -- before the stage is read, which then no longer has it)
    if (MSBDMemoryHoldLaunch(bundle, ^{ DMSMTapAgain(bundle, from); })) return YES;
    MSBDWin_DMQuitOpenedAgain(bundle);   // (the tap ends a quit whose process has ended, before the new one starts: its late removal took the new window, and its neighbour)
    DMSMTurnForgetOpening(bundle);   // (and a closed window's turn records: the app's next window is a new one -- 1.8.8 H5)
    BOOL windowed = DMWindowedLaunchOn();   // (Window menu > Open Apps as Windows: off = the app opens full screen, in front of the windows)
    id identity = DMSMIdentityOfScreen(from.window.screen ?: [UIScreen mainScreen]);
    DMBarFrontInUseFollow();   // (B81: the transition this tap asks is the user's, on whichever display the window comes)
    // (Mac Switcher: its window is on another desktop of that display -- the launch brings that desktop, DMMSWSMJoin / DMMSWSMJoinOn; 1.8.7: the TV's own
    //  desktops too)
    if (DMMSWSMElsewhereFor(identity, bundle)) return DMSMAddNo(bundle, @"its window is on another desktop");
    BOOL main = DMSMIsMainIdentity(identity);
    // (291c, P24: at the iPad's Home Screen no stage of the iPad is on screen and no app is in front there, whatever SpringBoard names as its front
    //  app -- after a respring it named the stage's first app while the desktop was not on screen, and a tap on the stage's newest window's app was
    //  taken for "in the stage on screen: forward": nothing came. From the Home Screen the tap is the usual launch, which brings its desktop)
    BOOL home = main && DMSMIPadAtHome();
    SBApplication *front = home ? nil : DMFrontApp();
    id al = home ? nil : DMSMFrontStageOnDisplay(identity);   // (the stage on the display the icon was tapped on)
    NSDictionary *map = DMSMStageItemsMap(al);
    NSMutableSet *inStage = [NSMutableSet set];   // (its apps)
    NSMutableArray<NSString *> *stageKeys = [NSMutableArray array];   // (its windows: two of one app are two)
    for (id item in map) { NSString *b = DMSMItemBundle(item), *k = DMSMItemKey(item); if (b) [inStage addObject:b]; if (k) [stageKeys addObject:k]; }
    // (B81: its window is in the stage that display shows -- the tap asks no transition when it is in front there, and SpringBoard's front app may be
    //  the other display's, below: that display is the one in use now)
    if ([inStage containsObject:bundle] && (main ? (al && [al isEqual:DMSMShownMainStage()]) : DMSMStageShownOnDisplay(al, identity))) DMBarFrontInUseUser(identity, @"its app's icon tapped there");
    if (!main && !al) return DMSMAddNo(bundle, @"nothing on the TV yet");   // (nothing on the TV yet: Stage Manager opens the app there itself)
    if (!main) {   // (the TV's stage only when it is on the TV now -- after a respring the TV desktop is empty while the old stage is still on record, and an
                   //  app added to that stage never appeared: then Stage Manager opens the app on the TV itself)
        BOOL shown = NO;
        for (id it in map) {
            UIView *card = DMSMCardFor(DMSMItemKey(it));
            if (card && [DMSMIdentityOfScreen(card.window.screen) isEqual:identity]) { shown = YES; break; }
        }
        if (!shown) return DMSMAddNo(bundle, @"the TV's stage is not on the TV");
        // (1.8.7: with Mac Switcher desktops of its own, only the stage the TV shows -- its current desktop's; at its empty desktop the launch makes one)
        if (DMMSWSMTVDesktops(identity) && al != DMMSWSMShownOn(identity) && ![al isEqual:DMMSWSMShownOn(identity)]) return DMSMAddNo(bundle, @"the TV shows no stage of its current desktop");
    }
    if (main && !front) {   // (the Home Screen: a new stage, as usual -- full screen when apps do not open as windows, a minimized window as that window)
        if (windowed || !map.count) { DMSMGrowFromDockAtTapForApp(bundle); DMSMNoteHomeTap(bundle); return DMSMAddNo(bundle, @"from the Home Screen (no app in front)"); }
        if (DMSMHomeTapBringsWindow(bundle)) { DMSMGrowFromDockAtTapForApp(bundle); DMSMNoteHomeTap(bundle); return DMSMAddNo(bundle, @"from the Home Screen: its minimized window comes back as that window"); }
        return DMSMOpenFullScreenStage(bundle, map[map.allKeys.firstObject], identity);
    }
    if (main && ![inStage containsObject:[front bundleIdentifier]]) return DMSMAddNo(bundle, [NSString stringWithFormat:@"the app in front (%@) is not in the front stage (%@)", [front bundleIdentifier], [[inStage allObjects] componentsJoinedByString:@", "]]);
    if ([inStage containsObject:bundle]) {   // (already in the stage: forward -- its newest window, when it has several; full screen it stays)
        DMSMBringToFront(bundle);
        return YES;
    }
    DMSMFitForgetClosed(bundle);   // (a window of the app that closed is forgotten before Fit's arrangement is read below: its new window is a new one)
    {   // (Fit to Window with two tiles: the third window is asked about first, DMSMFitAsksAbout)
        NSString *leftB = nil, *rightB = nil;
        if (main && windowed && DMSMFitAsksAbout(bundle, stageKeys, &leftB, &rightB)) {
            NSString *newB = [bundle copy];
            DMSMFitAskThen(newB, leftB, rightB, ^{
                if (!DMSMAddToStage(newB, from)) DMOpenApp(newB);   // (not added to the stage: the normal launch, joined by DMSMJoinDesktop)
            });
            return YES;
        }
    }
    // (layout roles read from a stage: 1 primary, 2 side, 5 "additional side 0", 6.. the next; 4 is the centre window -- turned into an additional side)
    // (the first role no window of the stage has -- a table indexed by the window count assumed Stage Manager's roles are contiguous, C7)
    long role = 0;
    NSMutableSet<NSNumber *> *used = [NSMutableSet set];   // (the roles of the stage's windows: they stay as they are, every other role is emptied)
    for (id it in map) { long long r = 0; if (!DMSMStageRoleOfItem(al, it, &r)) return DMSMAddNo(bundle, @"a role unreadable"); [used addObject:@(r)]; }   // (roles unreadable: the normal launch)
    if (map.count < DMSMWindowCap()) role = (long)DMSMFirstFreeRole(used);
    if (!role) return DMSMAddNo(bundle, @"the stage is full");   // (full -- every window role SpringBoard has is taken: the launch joins the desktop in DMSMJoinDesktop, the oldest window left out)
    if (map.count >= 4) DM_FEATURE_MARK("sm-windows-beyond-four");
    id entity = DMSMNewEntity(bundle, identity);
    if (!entity) return DMSMAddNo(bundle, @"no entity");
    NSString *newKey = DMSMEntityKey(entity) ?: bundle;   // (the window SpringBoard opens for the app: its place is that window's own, M-2)
    // In front, like a new window on a Mac: the newest interaction time of the stage + 1 (Stage Manager orders windows by it), cascaded down and
    // right from the front window (Stage Manager's auto-layout still has the last word on the exact spot).
    id frontAttrs = nil; long newest = 0;
    for (id item in map) {
        long t = DMSMAttrTimeOr(map[item], 0);
        if (t >= newest) { newest = t; frontAttrs = map[item]; }
    }
    BOOL asWindow = DMSMOpensAsWindow(newKey, windowed, DMSMIsMinimized(newKey));   // (a minimized window: as that window)
    id attrs = DMSMJoinAttributes(newKey, frontAttrs, asWindow, newest, al);   // (its own last place, or cascaded above the Dock; full screen when apps do not open as windows)
    if (!attrs) return DMSMAddNo(bundle, @"no attributes");   // (refused: the normal launch -- DMSMJoinDesktop then decides)
    // Fit to Window: the new window opens straight into its tile and the tiled windows move to theirs in the SAME transition. Added at its own
    // place first and re-tiled by Fit a moment later, it was two transitions: the window jumped, with a full-size frame of its launch screen and a
    // frame of wallpaper in between (iPadOS 17, frame-by-frame captures, 24 Oct). The arrangement is Fit's own (DMSMFitPlanDecide: the new window
    // first, the others keeping their places; one chosen for this app before its window existed -- the third window's question -- takes the new
    // window); Fit's next look finds every window in place and asks for nothing. Four tiles already kept, a full-screen window in front, or No Fit:
    // as before.
    NSMutableArray *addPlan = [NSMutableArray arrayWithObject:@[entity, @(role), attrs]];
    NSDictionary *fitPlan = nil;
    if (main && asWindow && DMFitEnabled() && !DMSMKeySetHas(gSMFreeWindows, newKey) && !DMSMKeySetHas(gSMFreeWindows, bundle) && !DMSMFrontIsFullScreen()) {
        NSArray *byTime = [map.allKeys sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
            long long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
            return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
        }];
        NSMutableArray<NSString *> *keys = [NSMutableArray arrayWithObject:newKey];
        NSMutableArray *tiled = [NSMutableArray array];
        for (id it in byTime) {
            NSString *k = DMSMItemKey(it);
            if (!k || DMSMAttrsFullScreen(map[it]) || DMSMKeySetHas(gSMFreeWindows, k)) continue;
            [keys addObject:k]; [tiled addObject:it];
        }
        NSMutableDictionary *slotsNow = gSMFitSlots ? [gSMFitSlots mutableCopy] : [NSMutableDictionary dictionary];
        if (slotsNow[bundle] && !slotsNow[newKey]) { slotsNow[newKey] = slotsNow[bundle]; [slotsNow removeObjectForKey:bundle]; }
        // (the arrangement's minimized windows take part with their tiles, not laid out here: they come back into them -- 1.8.8 H2, DMSMFitKeptAway)
        [keys addObjectsFromArray:DMSMFitKeptAway(keys, slotsNow)];
        // (the windows that take part, as at Fit's look: SMFitPlan.h DMSMFitTakingPart -- with four already taking part it opens as a regular window
        //  at its own place; a regular window over the tiles keeps its place unless this one gives it room to join)
        NSArray<NSString *> *part = DMTestFlag("/tmp/msb-fitloose-asbuilt") ? keys : DMSMFitTakingPart(keys, slotsNow, gSMFitLoose, NULL);   // (debug: as before 1.8.0)
        int how = DMSMFitDefault;
        NSDictionary *plan = [part containsObject:newKey] && part.count >= 2 && part.count <= 4 ? DMSMFitPlanDecide(slotsNow, part, DMDefaultSlotNames(part.count), &how) : nil;
        id newAttrs = plan[newKey] ? DMSMAttrsForLayoutIn(attrs, plan[newKey], al) : nil;
        if (plan.count == part.count && how != DMSMFitFourKept && newAttrs) {
            NSMutableArray *withTiles = [NSMutableArray array];
            BOOL whole = YES;
            for (id it in tiled) {
                NSString *k = DMSMItemKey(it);
                if (!plan[k]) continue;   // (a regular window over the tiles: it stays where it is, its role as it is)
                id e = DMSMEntityForStageItem(al, it), a = plan[k] ? DMSMAttrsForLayoutIn(map[it], plan[k], al) : nil;
                long long r = DMSMRoleOr(al, it, 0);
                if (!e || !a || r <= 0) { whole = NO; break; }
                [withTiles addObject:@[e, @(r), a]];
            }
            if (whole) {
                [withTiles addObject:@[entity, @(role), newAttrs]];
                addPlan = withTiles; fitPlan = plan;
                DM_FEATURE_MARK("sm-fit-open-in-tile");
            }
        }
    }
    if (main && asWindow) DMSMGrowFromDockAtTap(newKey);   // (a minimized window opened again: out of its Dock icon from the tap on)
    if (!DMSMRequestOnKeeping(identity, @"MSBDStageAdd", addPlan, DMSMNewWindowRoles(), entity, used)) { DMLog([NSString stringWithFormat:@"[smengine] adding %@ refused", bundle]); return NO; }
    // (what follows the request -- the arrangement, the minimized mark, the full-screen app sent away -- once it is really asked: queued after it
    //  while a switcher gesture holds the stage, so a request left in that queue changes nothing else either, 1.4.5 logic test F4)
    NSString *newKeyC = [newKey copy], *bundleC = [bundle copy], *frontB = main ? [[front bundleIdentifier] copy] : @"the TV";
    NSDictionary *fitPlanC = [fitPlan copy];
    id alC = al; BOOL asWindowC = asWindow, mainC = main; long roleC = role; NSUInteger countC = map.count, laidC = addPlan.count;
    void (^after)(void) = ^{
        if (fitPlanC) {
            gSMFitSlots = [fitPlanC mutableCopy];
            for (NSString *k in fitPlanC) [gSMFitLoose removeObject:k];   // (a regular window that joined with it is tiled now)
            NSString *kept = fitPlanC.count > laidC ? [NSString stringWithFormat:@" -- %lu minimized window(s) keep their tiles", (unsigned long)(fitPlanC.count - laidC)] : @"";   // (1.8.8 H2)
            DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ opens in its tile (%@), %lu window(s) tiled in the same transition%@", DMSMKeyText(newKeyC), fitPlanC[newKeyC], (unsigned long)laidC, kept]);
        }
        DMSMSetMinimized(newKeyC, NO);   // (a minimized window opened again from the Dock or the Home Screen is a window again)
        if (!asWindowC) DMSMDismissOtherFullScreen(alC, newKeyC);
        DMLog([NSString stringWithFormat:@"[smengine] %@ added to the stage of %@ (role %ld, %lu window(s) there before)%@", bundleC, frontB, roleC, (unsigned long)countC, mainC ? @"" : @" [external display]"]);
    };
    if (gSMRequestDeferred) DMSMAfterGesture([NSString stringWithFormat:@"after adding %@", bundle], after);
    else after();
    return YES;
}
// The stage on screen and one of its windows: its item, attributes and layout role (1 primary, 2 side, 4.. additional sides). nil when not there.
// (the stage on the iPad's own screen: the most recent stage overall can be the TV's -- menu bar, lights and full-screen checks are the iPad's, C3)
MSBD_STAGE_MODULE_SHARED id DMSMFrontStage(void) {
    id main = DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
    return main ?: [DMSMRecentStages() firstObject];
}
// Asks for a window of the stage on screen again, with these attributes (attrs), or with its current ones given sizing policy `policy` (>= 0), through
// the workspace transition an app launch uses (the app in its layout role; setRequestedLayoutAttributes:forEntity:). YES when requested.
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestWindow(NSString *key, id attrs, long policy) {
    id stage = DMSMStageOf(key), current = nil;
    id item = DMSMItemFor(stage, key, &current);
    if (!item) { DMLog([NSString stringWithFormat:@"[smengine] request for %@: no such window in the stages (%lu recent)", DMSMKeyText(key), (unsigned long)DMSMRecentStages().count]); return NO; }
    long long role = DMSMRoleOr(stage, item, 0);
    if (role <= 0) role = 1;
    if (!attrs) attrs = current;
    if (policy >= 0) attrs = DMSMAttrWithSizingPolicy(attrs, policy);
    id entity = DMSMEntityForStageItem(stage, item);   // (this very window, on the display the stage is on: the TV's windows stay there)
    NSString *wk = DMSMItemKey(item);
    if (!entity || !attrs) { DMLog([NSString stringWithFormat:@"[smengine] request for %@: no %@", DMSMKeyText(wk), entity ? @"attributes" : @"entity"]); return NO; }
    if (!DMSMRequestOn(DMSMStageDisplayIdentity(stage), nil, @[@[entity, @(role), attrs]], nil, entity)) { DMLog([NSString stringWithFormat:@"[smengine] request for %@ refused", DMSMKeyText(wk)]); return NO; }
    DMLog([NSString stringWithFormat:@"[smengine] %@ requested again (role %lld): %@", DMSMKeyText(wk), role, [[attrs description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
    return YES;
}
// Zoom that toggles, like a Mac's green button: Stage Manager's own Zoom (maximizationAction) only maximizes, and a maximized window asked for again
// keeps its size. So the attributes a window had before Zoom are kept, and the second press puts them back into the stage (the switcher model's
// replaceAppLayout:withAppLayout:) and asks for the window again. A window maximized before we saw it gets the size of another, un-maximized window.
static NSMutableDictionary<NSString *, id> *gSMPreZoom;   // (window key -> its attributes before full screen)
static BOOL DMSMPreZoomHas(NSString *key) { return DMSMKeyLookup(gSMPreZoom, key) != nil; }   // (made full screen by the green light)
// A Stage Manager window's own attributes to open with: its own last window's (one made full screen by our green button: its window from before).
static id DMSMOwnAttrsFor(NSString *key, BOOL windowed, id *ownItemOut) {
    id own = nil;
    id ownItem = DMSMItemFor(DMSMStageOf(key), key, &own);
    if (ownItemOut) *ownItemOut = ownItem;
    NSString *preKey = DMSMKeyLookup(gSMPreZoom, ownItem ? DMSMItemKey(ownItem) : key);
    if (own && DMSMAttrsFullScreen(own) && windowed && preKey) own = gSMPreZoom[preKey];   // (full screen by our green button: its window size from before)
    return own;
}
// ... a size of its own in them: a window's (not full screen), one Stage Manager can give (not one it works out itself, type 3).
static BOOL DMSMAttrsOwnSize(id attrs) {
    DMSMAttributedSize sz = { CGSizeZero, CGRectZero, 0 };
    return attrs && !DMSMAttrsFullScreen(attrs) && DMSMAttrAttributedSize(attrs, &sz) && sz.type != 3 && sz.normalizedSize.width > 0 && sz.normalizedSize.height > 0;
}
// A window opens at a size of its own (Stage Manager): else where a new window opens, Window Size's window or Fill. One answer before the launch
// (Fit's side question, DMSMFitAsksAbout) and as it joins (DMSMJoinAttributes): review 1.8.3 F5 -- the question counted a full-screen window's size
// from before, or a size Stage Manager works out itself, otherwise than the join did. (Or the place its app's window closed at while the app runs, on
// the iPad, where the question is asked: the join opens it there, DMSMClosedPlaceOn.)
static BOOL DMSMOpensAtOwnSize(NSString *key) { return DMSMAttrsOwnSize(DMSMOwnAttrsFor(key, YES, NULL)) || !CGRectIsNull(DMSMClosedPlaceOn(key, nil, [UIScreen mainScreen].bounds.size)); }
// The places before our full screen of every window of an app, in memory: this SpringBoard's attributes (gSMPreZoom) and the places kept across a
// respring (gSMPreZoomPlaces, read from the state file at their first use); and where its closed window was (DMSMClosedPlaces). YES when a kept place went: the caller puts that in the file (its app
// quit: the whole state, DMSMStateWrite; App Window Sizes' forget, with any engine: the file's preZoom only, DMAppSizeWriteSMPreZoom).
static BOOL DMSMForgetPlacesOf(NSString *bundle) {
    bundle = DMSMKeyBundle(bundle);
    if (!bundle.length) return NO;
    for (NSString *k in [gSMPreZoom allKeys]) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [gSMPreZoom removeObjectForKey:k];
    BOOL placesGone = NO;
    for (NSString *k in [DMSMPreZoomPlaces() allKeys]) if ([DMSMKeyBundle(k) isEqualToString:bundle]) { [gSMPreZoomPlaces removeObjectForKey:k]; placesGone = YES; }
    if (DMSMClosedPlaces()[bundle]) { [DMSMClosedPlaces() removeObjectForKey:bundle]; placesGone = YES; }   // (and where its closed window was)
    return placesGone;
}
MSBD_STAGE_MODULE_SHARED void DMSMForgetApp(NSString *bundle) {   // (the app quit: its windows' places from before full screen go -- every window of it)
    bundle = DMSMKeyBundle(bundle);
    if (!bundle.length) return;
    DMWindowPinOnBundleClosed(bundle);
    if (DMSMForgetPlacesOf(bundle)) DMSMStateWrite();
    // (and its minimized windows' pictures, first: none of its windows comes back. They stayed until eight others pushed them out, and with windows
    //  told apart by app -- the picture kept under the app's key -- the mark taken below could grow the closed window's picture out of the Dock: 1.8.7.5,
    //  audit L38 of 1.8.7.2. A picture growing now is not in the store: it ends with its card.)
    for (NSString *k in [gSMMinPictures allKeys]) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [gSMMinPictures removeObjectForKey:k];
    // (and its minimized marks: none of its windows is left anywhere. With windows told apart, a minimized window's mark is that window's scene, and
    //  the app's next launch may open another scene -- the old mark stayed in the saved set for good, 1.3.9 device pass)
    DMSMSetMinimized(bundle, NO);
    // (and its windows' layouts and places per shape: the app's next window on its default scene is a new window -- 1.8.2.1 review, finding 2)
    NSMutableSet<NSString *> *mine = [NSMutableSet set];
    for (NSString *k in DMSMTurnLayouts()) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [mine addObject:k];
    for (NSString *k in gSMTurnFrames) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [mine addObject:k];
    for (NSString *k in gSMBehindDock) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [mine addObject:k];   // (and their behind-the-Dock marks, as the other engines' at the app's exit: 1.8.8 H5)
    DMSMTurnForget(mine, @"its app quit");
}
// An open from outside SpringBoard -- a Spotlight pick, a link (SBMainWorkspace's -_handleOpenApplicationRequest:..., as the other engines' WindowLaunch
// hook) -- that would make a third window next to two tiles: asked about first, as from the Dock or the App Library, and the request held for the answer
// with everything it carries (the link, or the file AirDrop and the share sheet's Open in <App> hand over, is the app's when it opens: sharingd's
// requests too since 1.8.8.1 B67, SBLaunchRule.h). It asked once the window was up (DMSMFitTick, still there for what comes this way only: a request
// of a stage SpringBoard asks for). Debug /tmp/msb-sm-openasks-after: as before.
static void (*o_SMOpenRequest)(id, SEL, id, id, id, id, id);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppLinkTakes(id request, id options, id origin);   // (1.9.0 Web Apps, 273d: MSBDWebAppLinks.m)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID);     // (372: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDWebAppOpenResultRefuse(id block);                     // (372: MSBDWebAppDock.m)
static void DMSMOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {
    // (a link a web app hands to the browser is Web Apps' own, MSBDWebAppLinks.m: through untouched, never Fit's question for the browser)
    if (MSBDWebAppLinkTakes(request, options, origin)) { o_SMOpenRequest(self, _cmd, request, options, settings, origin, result); return; }
    @try {
        NSString *bundle = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);
        NSString *originName = DMOriginName(origin);
        BOOL background = MSBDOpenRequesterIsBackground(originName.UTF8String);
        id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
        if ([dict isKindOfClass:[NSDictionary class]] && [[(NSDictionary *)dict objectForKey:@"__ActivateSuspended"] respondsToSelector:@selector(boolValue)] && [[(NSDictionary *)dict objectForKey:@"__ActivateSuspended"] boolValue]) background = YES;
        // (372: refuse before Fit's side-picker prompt or Spotlight/Cover Sheet dismissal -- DMSMOpenRequest installs after WDGuardOpenRequest)
        if (bundle.length && (background ? MSBDWebAppEngineBlocksOpenSilent(bundle) : MSBDWebAppEngineBlocksOpen(bundle))) {
            DMLog([NSString stringWithFormat:@"[sm] %@open request for %@ refused: its profile was last used with a newer web engine", background ? @"background " : @"", bundle]);
            MSBDWebAppOpenResultRefuse(result);
            return;
        }
        if (DMSMEngine() && bundle.length && !gSMSkipFitAsk && DMWindowedLaunchOn() && !DMTestFlag("/tmp/msb-sm-openasks-after") && !DMSMIPadAtHome() && DMFrontApp()) {   // (the Home Screen in front: it opens alone, DMSMJoinDesktop -- also while SpringBoard still names a front app there, 291c)
            BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager"));   // (SpringBoard's own open makes this call again with the UI unlocked: asked then, SBLaunchRule.h)
            id identity = DMSMIdentityOfScreen([UIScreen mainScreen]);
            NSDictionary *map = DMSMStageItemsMap(DMSMFrontStageOnDisplay(identity));
            NSMutableSet *inStage = [NSMutableSet set];
            NSMutableArray<NSString *> *stageKeys = [NSMutableArray array];
            for (id item in map) { NSString *b = DMSMItemBundle(item), *k = DMSMItemKey(item); if (b) [inStage addObject:b]; if (k) [stageKeys addObject:k]; }
            NSString *leftB = nil, *rightB = nil;
            if (MSBDSMOpenMayAsk(background, gForceFullScreenLaunch, locked, DMHasHomeIcon(bundle), DMAppNeedsFullScreen(bundle), [inStage containsObject:bundle], DMMSWSMElsewhere(bundle)) && [inStage containsObject:[DMFrontApp() bundleIdentifier]]) {
                DMSMFitForgetClosed(bundle);   // (as DMSMAddToStage: a window of the app that closed is forgotten before Fit's arrangement is read)
                if (DMSMFitAsksAbout(bundle, stageKeys, &leftB, &rightB)) {
                    DM_FEATURE_MARK("sm-fit-ask-before-open");
                    DMLog([NSString stringWithFormat:@"[sm] an open from %@ of %@, a third window: the question first", originName ?: @"outside", bundle]);
                    DMSMFitAskThen(bundle, leftB, rightB, ^{ o_SMOpenRequest(self, _cmd, request, options, settings, origin, result); });
                    DMCoverSheetPutAway(bundle);
                    if ([originName isEqualToString:@"com.apple.Spotlight"] || [originName isEqualToString:@"Spotlight"]) DMDismissSpotlightSoon();   // (SpringBoard puts it away as part of a launch: not yet here)
                    return;
                }
            }
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[sm] an open request could not be read: %@", e.reason]); }
    o_SMOpenRequest(self, _cmd, request, options, settings, origin, result);
}
MSBD_STAGE_MODULE_SHARED void DMSMOpenRequestInstall(void) {   // (optional: without it the question comes once the window is up, DMSMFitTick)
    Class c = objc_getClass("SBMainWorkspace");
    SEL sel = sel_registerName("_handleOpenApplicationRequest:options:activationSettings:origin:withResult:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(id), @encode(id), @encode(id), @encode(id), NULL)]) { DMLog(@"[sm] SpringBoard's open request is not as read on 16.7.7: Fit's question for it comes once the window is up"); return; }
    MSHookMessageEx(c, sel, (IMP)DMSMOpenRequest, (IMP *)&o_SMOpenRequest);
}
// Full screen INSIDE the stage (as with our other engines: the full-screen app is one of the stage's items, maximized over the whole screen; the
// other windows stay in the stage, in front of or behind it by interaction order) -- not Stage Manager's "Enter Full Screen", which moved the app
// into a stage of its own where no window could come over it.
// The attributes a window joining the desktop gets: its own last window size/place if it has one (a window restored from minimize came back at
// the front window's size, logic test SM-8), else where a new window opens on every engine -- Window Size's window, kept off the desktop's other
// windows by the engines' one rule (1.8.0) --, kept ABOVE the Dock (new windows reached under it, SM-2); full screen when apps do not open as
// windows. newest: the stage's newest interaction time (the window goes in front).
// A minimized WINDOW opened again comes back as that window, also when apps open full screen (Open Apps as Windows off), as a minimized window does
// with Aerial, Zetsu and MilkyWay4 (DMSurfaceWindowForApp). From the Dock it came back full screen (1.4.5); from the Home Screen too, until its tap
// asked as well (DMSMHomeTapBringsWindow: 1.8.7.4, audit M13 of 1.8.7.2). A full-screen app sent to the background
// (Home marks it minimized) has full-screen attributes of its own and comes back full screen, as before. minimized: its mark before this launch.
MSBD_STAGE_MODULE_SHARED BOOL DMSMOpensAsWindow(NSString *key, BOOL windowed, BOOL minimized) {
    if (windowed || !minimized || !key.length) return windowed;
    id own = nil;
    if (!DMSMItemFor(DMSMStageOf(key), key, &own) || !own || DMSMAttrsFullScreen(own)) return NO;
    DM_FEATURE_MARK("sm-minimized-window-back-as-window");
    return YES;
}
// A window of a stage as Stage Manager has it, in points of the screen scr: the whole window, our title bar above its card (SMFit.h reads the size
// through its own reference). A size Stage Manager works out itself, or none: CGRectNull.
static CGRect DMSMWindowFrameOfAttrs(id attrs, CGSize scr) {
    DMSMAttributedSize sz; CGPoint c;
    if (!DMSMAttrAttributedSize(attrs, &sz) || !DMSMAttrCenter(attrs, &c)) return CGRectNull;
    CGSize pts = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, scr);
    if (!(pts.width > 0) || !(pts.height > 0)) return CGRectNull;
    return MSBDWindowOfCard(CGPointMake(c.x * scr.width, c.y * scr.height), pts, kSMBarH);
}
// A window closed while its app runs opens again where it was, at that size, as with Aerial, Zetsu and MilkyWay4 (gLastWindowFrames) -- Stage Manager
// keeps nothing of a closed window, so it opened as a new one. SMClosedPlace.h has the rule; here: the looks and where a window opens.
static NSMutableDictionary<NSString *, NSDictionary *> *gSMSeen;           // (window key -> its record: where it is while its app runs)
static CGSize DMSMScreenSizeOfIdentity(id identity) {   // (the screen a stage is on: the iPad's, or the TV's -- as DMSMUsableAreaForIdentity finds it)
    if (!DMSMIsMainIdentity(identity)) for (UIScreen *sc in [UIScreen screens]) if ([DMSMIdentityOfScreen(sc) isEqual:identity]) return sc.bounds.size;
    return [UIScreen mainScreen].bounds.size;
}
// Every window of every recent stage (both displays, the hidden ones too) as Stage Manager has it now, noted while its app runs (SMClosedPlace.h
// DMSMSeenNote): read on every tick where the stages changed and at least once a second -- also under the App Switcher, only reading --, and at
// once (now) at the end of our move by hand (a close right after it leaves the place it was dropped at). Stage Manager's own resize reaches
// its model at the gesture's end, a new stage object: the next tick.
MSBD_STAGE_MODULE_SHARED void DMSMSeenLook(BOOL now) {
    if (!DMSMEngine()) return;
    NSArray *stages = DMSMRecentStages();
    if (!stages) return;
    DMSMClosedPlacesFirstLook();
    static NSArray *last = nil; static CFTimeInterval lastAt = 0;
    CFTimeInterval t = CACurrentMediaTime();
    if (!now) {
        BOOL same = last.count == stages.count && t - lastAt < 1.0;
        for (NSUInteger i = 0; same && i < stages.count; i++) if (last[i] != stages[i]) same = NO;
        if (same) return;
    }
    last = [stages copy]; lastAt = t;
    if (!gSMSeen) gSMSeen = [NSMutableDictionary dictionary];
    NSSet<NSString *> *running = nil;
    for (id al in stages) {
        NSDictionary *m = DMSMStageItemsMap(al);
        if (!m.count) continue;
        id identity = DMSMStageDisplayIdentity(al);
        CGSize scr = DMSMScreenSizeOfIdentity(identity);
        BOOL main = DMSMIsMainIdentity(identity);
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k.length) continue;
            if (!running) running = DMLiveRunningBundleIDs();
            id a = m[it];
            CGRect f = DMSMAttrsFullScreen(a) ? CGRectNull : DMSMWindowFrameOfAttrs(a, scr);
            DMSMSeenNote(gSMSeen, k, f, scr, main, [running containsObject:DMSMKeyBundle(k)], t, DMSMAttrTimeOr(a, 0));
        }
    }
}
// The windows that closed since the last look leave their app its place (SMClosedPlace.h DMSMClosedTake: unless the app exited since the window
// was last seen running -- an App Switcher swipe-quit's, a force quit's). With nothing moving -- the tick's look, under the turn notes' gates
// (DMSMWatchTurn) -- and for one app where its window opens (app: DMSMClosedPlaceOn), as Fit's look forgets a closed window there
// (DMSMFitForgetClosed): a reopen right after the close finds the place. Never under a Mac Switcher slide or a gesture, or before the start has
// settled; nothing when a stage can't be read.
static void DMSMClosedLook(NSString *app) {
    if (!DMSMEngine() || !gSMSeen.count || !gSMTurnStartSettled || gMSWSwitching || DMSMGestureLive()) return;
    NSArray *stages = DMSMRecentStages();
    if (!stages) return;
    if (!app.length) {
        static NSArray *last = nil; static CFTimeInterval lastAt = 0;
        CFTimeInterval now = CACurrentMediaTime();
        BOOL same = last.count == stages.count && now - lastAt < 1.0;
        for (NSUInteger i = 0; same && i < stages.count; i++) if (last[i] != stages[i]) same = NO;
        if (same) return;
        last = [stages copy]; lastAt = now;
    }
    NSMutableSet<NSString *> *present = [NSMutableSet set];   // (every window of every stage: the hidden ones, another desktop's, the TV's)
    for (id al in stages) {
        NSDictionary *m = DMSMStageItemsMap(al);
        if (!m) return;
        for (id it in m) { NSString *k = DMSMItemKey(it); if (!k.length) return; [present addObject:k]; }
    }
    NSMutableArray<NSString *> *dropped = [NSMutableArray array];
    NSArray<NSString *> *placed = DMSMClosedTake(gSMSeen, present, gAppExitedAt, DMSMClosedPlaces(), app, dropped);
    for (NSString *b in placed) {
        DM_FEATURE_MARK("sm-closed-window-place");
        NSDictionary *p = DMSMClosedPlaces()[b];
        DMLog([NSString stringWithFormat:@"[smclosed] %@'s window closed while it runs: its next window opens where it was, %@ on %@", b, NSStringFromCGRect(DMSMPlaceArrRect(p[@"f"])), [p[@"m"] boolValue] ? @"the iPad" : @"the TV"]);
    }
    if (dropped.count) {
        NSMutableArray *names = [NSMutableArray array]; for (NSString *k in dropped) [names addObject:DMSMKeyText(k)];
        DMLog([NSString stringWithFormat:@"[smclosed] closed with its app quit or not running, no place kept: %@", [names componentsJoinedByString:@", "]]);
    }
    if (placed.count) DMSMStateWrite();
}
// Where a window of this app opens on that display (identity; nil: the iPad's), whose screen is scr: where its window closed last while the app
// runs -- CGRectNull for none there. Its windows that closed since the last look are looked at first.
static CGRect DMSMClosedPlaceOn(NSString *key, id identity, CGSize scr) {
    NSString *b = DMSMKeyBundle(key);
    if (!b.length || !DMSMEngine()) return CGRectNull;
    DMSMClosedPlacesFirstLook();
    DMSMClosedLook(b);
    return DMSMClosedPlaceIn(DMSMClosedPlaces()[b], DMSMIsMainIdentity(identity), scr);
}
static void DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why) {   // (the app quit: its next window is a new one)
    if (!bundle.length || !DMSMClosedPlaces()[bundle]) return;
    [DMSMClosedPlaces() removeObjectForKey:bundle];
    DMLog([NSString stringWithFormat:@"[smclosed] %@: where its closed window was is forgotten (%@)", bundle, why]);
    DMSMStateWrite();
}
// App Window Sizes: the app's size was changed in Settings. Its closed window's place is gone with the others (DMSMForgetPlacesOf); its open windows
// stay as they are, and closed so they leave no place (DMSMSeenSizeChanged): the next window opens at the size just picked.
static void DMSMClosedPlaceSizeChanged(NSString *bundle) {
    if (![UIApplication sharedApplication]) return;   // (the settings' first read, in SpringBoard's start: no window seen yet, and no stage may be asked for)
    DMSMSeenLook(YES);   // (a window opened since the last look too)
    DMSMSeenSizeChanged(gSMSeen, bundle);
}
MSBD_STAGE_MODULE_SHARED id DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage) {   // stage: the one it joins (its screen and Dock)
    return DMSMJoinAttributesOn(key, frontAttrs, windowed, newest, stage, DMSMStageDisplayIdentity(stage));
}
// identity: the display it opens on when there is no stage to join yet (a launch on an empty TV desktop: the TV's Window Size, not the iPad's)
static id DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity) {
    // (key: the joining window -- its own last place is that window's; a NEW window of an app (a second scene) has none and is cascaded, it no
    //  longer opens exactly on the app's other window -- unless a window of the app closed while it runs: there; an app key: the app's newest
    //  window's, as before)
    NSString *bundle = DMSMKeyBundle(key) ?: key;
    id ownItem = nil;
    id own = DMSMOwnAttrsFor(key, windowed, &ownItem);   // (full screen by our green button: its window size from before)
    id base = (own && (!DMSMAttrsFullScreen(own) || !windowed)) ? own : (frontAttrs ?: own);   // (no front window: its own attributes, re-made a window below)
    if (!base) {   // (nothing to start from -- an app with no stage left, on an empty desktop: new attributes, the default window below)
        base = DMSMAttrNew();
        if (base) DMLog([NSString stringWithFormat:@"[smjoin] %@: new window attributes (no earlier window)", bundle]);
    }
    if (!base) return nil;
    // (what Stage Manager has, read through the checked wrappers: a size or center it can't give sensibly counts as none -- the default window)
    DMSMAttributedSize sz = { CGSizeZero, CGRectZero, 0 };
    CGPoint c = CGPointMake(0.5, 0.48);
    (void)DMSMAttrAttributedSize(base, &sz);   // (read: whether it is a size of its own is DMSMAttrsOwnSize's, below)
    BOOL haveCenter = DMSMAttrCenter(base, &c);
    if (!haveCenter) c = CGPointMake(0.5, 0.48);
    long policy = windowed ? 0 : 2;
    if (!windowed) { sz.normalizedSize = CGSizeMake(1.0, 1.0); sz.type = 3; c = CGPointMake(0.5, 0.5); }
    else {
        // (no size of its own -- nothing to start from, a full-screen window's, a size Stage Manager works out itself, or a window joining a desktop
        //  that has a front window (base is then the front window's): it opens where a new window opens on every engine, below)
        // (base is own exactly when own is a window's: then fresh is own's size unusable; else base is the front window's, a new one, or a full-screen
        //  one -- fresh. The one predicate the side question asks before the launch: DMSMOpensAtOwnSize)
        BOOL fresh = !DMSMAttrsOwnSize(own);
        // Worked out in points of the screen it joins and handed over as fractions of THAT screen, its reference set to it. Stage Manager reads a size
        // as a fraction of the reference rectangle kept WITH the attributes, and this used to set the reference only when there was none: the default
        // window, meant for the screen as it is, kept the full-screen attributes' portrait reference in landscape and came out 461 x 737 pt in the
        // 649 pt desktop -- its top 40 pt above the screen, no title bar or traffic lights (iPad 2, 3 Oct: Settings back from full screen with green).
        // Its own size is read through its own reference (SMFit.h). Inside the usable desktop of the screen it joins: under the menu bar and title bar,
        // above that screen's Dock (logic test F8: a window joining a TV stage was clamped with the iPad's).
        CGSize scr = CGSizeZero;
        CGRect u = stage ? DMSMUsableAreaForStage(stage, &scr) : DMSMUsableAreaForIdentity(identity, &scr);
        id onDisplay = stage ? DMSMStageDisplayIdentity(stage) : identity;   // (1.8.7: the display it joins -- its own Window Size and New Windows Open at Fill)
        if (scr.width > 0 && scr.height > 0) {
            CGSize pts = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, 0, scr);
            CGPoint cp = CGPointMake(c.x * scr.width, c.y * scr.height);
            if (fresh) {
                // One Default and one cascade on every engine (1.8.0, KT 3 Nov): Window Size's window (DMSMNewWindowFrameIn -- at Default the middle
                // place, 78% of the width and 80% of the height under the menu bar, above the Dock), moved off the desktop's other windows by the rule
                // DMCascadeStage moves Aerial's, Zetsu's and MilkyWay4's by (common/WindowSize.h MSBDWindowCascadeIn). Until 1.8.0 Stage Manager had a
                // default of its own (60% x 72% of the screen) and gave a window joining a desktop the front window's size, cascaded 5% x 6% of the
                // screen from the front window's centre until clear of every window's centre (1.3.5 logic test M1: on the front window's spot only).
                // New Windows Open at Fill (1.8.3 item 2): the Fill layout instead, not moved on (it is the desktop), and Fit to Window leaves it out --
                // a free window as No Fit's (DMSMFitTick), as on the other engines (DMCascadeStage).
                // App Window Sizes (1.8.8, design 4.3): the app's own size first, on the iPad and on a TV alike, else that display's Open at Fill
                // and Window Size (DMSMOpeningFrameIn). A window at the app's own size that is not Fill is cascaded as Window Size's; it is left
                // out of Fit's tiles only at Fill (1.3: cascade, then free, the other engines' DMCascadeStage order; 381d: another own size is tiled).
                // First of all where the app's window closed last while it runs (SMClosedPlace.h, on this display) -- as Aerial, Zetsu and MilkyWay4 open
                // the app's window where it last was (gLastWindowFrames). A place of its own: not Fill, and the cascade's own place (MSBDWindowCascadeIn
                // own: moved a step only when its corner sits on another window's), as theirs (DMCascadeStage's ownPlace).
                int app = DMAppSizeOf(bundle);
                CGRect closedAt = DMSMClosedPlaceOn(key, onDisplay, scr);
                BOOL reopened = !CGRectIsNull(closedAt), atFill = NO;
                CGRect opening = reopened ? closedAt : DMSMOpeningFrameIn(bundle, u, scr, onDisplay, &atFill);
                BOOL opensFree = MSBDOpensFree(app, DMNewWindowsFillFor(onDisplay), reopened, false);   // (Fill: Fit leaves it out; 381d)
                if (CGRectIsNull(opening)) return nil;   // (no desktop to open it in -- never seen: Stage Manager's own launch, as for attributes refused)
                CGRect others[32]; int n = 0;
                NSDictionary *sm = DMSMStageItemsMap(stage);
                for (id it in sm) {   // (every other window of the desktop -- the app's other windows too; a full-screen one is no window there, as on the others)
                    if (atFill || n >= 32 || it == ownItem || DMSMKeyCovers(key, DMSMItemKey(it)) || DMSMAttrsFullScreen(sm[it])) continue;
                    CGRect o = DMSMWindowFrameOfAttrs(sm[it], scr);
                    if (!CGRectIsNull(o)) others[n++] = o;
                }
                int how = MSBDCascadeStays;
                CGRect placed = atFill ? opening : MSBDWindowCascadeIn(opening, others, n, u, reopened, &how);
                if (how != MSBDCascadeStays && how != MSBDCascadeNoRoom && how != MSBDCascadeOwnKept) DM_FEATURE_MARK("sm-window-cascade-engines");
                if (reopened) DM_FEATURE_MARK("sm-reopen-closed-place");
                if (atFill) DM_FEATURE_MARK("new-windows-fill-sm");
                if (opensFree && DMFitEnabled()) { if (!gSMFreeWindows) gSMFreeWindows = [NSMutableSet set]; [gSMFreeWindows addObject:key]; }   // (after the cascade)
                // (a window back from full screen so -- its place before full screen forgotten: App Window Sizes, 1.8.8 -- gives its tile up at once,
                //  the windows left close it up: DMSMFitBackFree, KT's decision c)
                if (opensFree && DMFitEnabled() && own && DMSMAttrsFullScreen(own)) DMSMFitBackFree(key);
                // (... and one that Fit tiles -- its entry removed, Open at Fill off -- is a new window: its old tile is no way back, it takes a tile as any new
                //  window does, as on the other engines: DMSMFitBackAsNew, the review of G1-G2)
                if (!opensFree && DMFitEnabled() && own && DMSMAttrsFullScreen(own)) DMSMFitBackAsNew(key);
                NSString *what = reopened ? @"where its window closed last, its app still running" : MSBDAppSizeValid(app) ? [NSString stringWithFormat:@"App Window Sizes %s", MSBDAppSizeName(app)]
                               : atFill ? @"Fill (New Windows Open at Fill)" : [NSString stringWithFormat:@"Window Size %s", MSBDWindowSizeName(DMWindowSizeChoiceFor(onDisplay))];
                DMLog([NSString stringWithFormat:@"[smjoin] %@: no size of its own -- %@ at %@%@%@", bundle, what, NSStringFromCGRect(opening),
                       how == MSBDCascadeStays ? @"" : how == MSBDCascadeNoRoom ? @" (over another window: no clear place, kept there)" : how == MSBDCascadeOwnKept ? @" (over another window, its corner clear: kept there)"
                       : [NSString stringWithFormat:@", over another window: moved %@ step %d to %@", how > 0 ? @"down and right" : @"up and left", abs(how), NSStringFromCGRect(placed)],
                       opensFree && DMFitEnabled() ? @"; Fit to Window leaves it out" : @""]);
                CGRect card = MSBDWindowCardOf(placed, kSMBarH);   // (the card: under our title bar)
                pts = card.size; cp = CGPointMake(CGRectGetMidX(card), CGRectGetMidY(card));
            }
            // (a new window inside the desktop above the Dock; one at its own place where the user left it -- past an edge, behind the Dock --, else as
            //  a new one: DMSMJoinOwnPlace, 1.8.8.3. A desktop too small to hold a window -- never seen -- leaves it as it is)
            if (!CGRectIsEmpty(u) && !CGRectIsNull(u)) { if (fresh) DMSMFitInDesk(&pts, &cp, DMSMCardDesk(u, scr, NO)); else DMSMJoinOwnPlace(key, &pts, &cp, scr, u); }
            sz.normalizedSize = CGSizeMake(pts.width / scr.width, pts.height / scr.height);
            sz.referenceBounds = CGRectMake(0, 0, scr.width, scr.height);
            c = CGPointMake(cp.x / scr.width, cp.y / scr.height);
        } else if (fresh) return nil;   // (no screen to work it out in -- never seen, DMSMUsableAreaForStage always names one: Stage Manager's own launch)
        sz.type = 0;
    }
    return DMSMAttrWith(base, sz, c, policy, MAX(0L, newest + 1));   // (nil if any part is refused: never half-made attributes)
}
// One full-screen app at a time, as with our other engines (iOS): another app going full screen in the stage sends the previous one away
// (minimized out of the stage, like a full-screen app left for another).
MSBD_STAGE_MODULE_SHARED void DMSMDismissOtherFullScreen(id stage, NSString *keep) {   // keep: the window going full screen (its key; an app key keeps every window of that app, as before)
    NSDictionary *map = DMSMStageItemsMap(stage);
    for (id it in map) {
        NSString *k = DMSMItemKey(it);
        if (k.length && !DMSMKeyCovers(keep, k) && DMSMAttrsFullScreen(map[it])) {
            DMLog([NSString stringWithFormat:@"[smengine] %@ goes full screen: the previous full-screen window %@ leaves the stage", DMSMKeyText(keep), DMSMKeyText(k)]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMWindowActionAs(k, @"removeFromSet", NO); });   // (the engine's own)
        }
    }
}
static BOOL DMSMSetFullScreenInStage(NSString *key, BOOL front) {
    id stage = DMSMStageOf(key), attrs = nil;   // (its own stage, on whichever display)
    id item = DMSMItemFor(stage, key, &attrs);
    DMSMAttributedSize sz;
    if (!item || !attrs || !DMSMAttrAttributedSize(attrs, &sz)) return NO;
    NSString *wk = DMSMItemKey(item);   // (this very window from here on: an app key named the app's newest)
    sz.normalizedSize = CGSizeMake(1.0, 1.0); sz.type = 3;   // (3 = full width and height)
    // (of the screen its stage is on, as DMSMSetWindowGeometry has it: a window opened on the TV carries the iPad's reference, and the first press of its green
    //  light came out 1366 x 1024 there, only a second one full screen -- A12Z TV rows, KT 9 Nov)
    { CGSize scr = CGSizeZero; DMSMUsableAreaForStage(stage, &scr); if (scr.width > 0) sz.referenceBounds = CGRectMake(0, 0, scr.width, scr.height); }
    long newest = 0;
    if (front) for (id it in DMSMStageItemsMap(stage)) newest = MAX(newest, (long)DMSMAttrTimeOr(DMSMStageItemsMap(stage)[it], 0));
    id a = DMSMAttrWith(attrs, sz, CGPointMake(0.5, 0.5), 2, front ? newest + 1 : -1);
    if (!a) return NO;
    id newStage = DMSMStageWithAttrs(stage, a, item);
    if (newStage) DMSMReplaceStage(stage, newStage);
    DMSMDismissOtherFullScreen(stage, wk);
    BOOL ok = DMSMRequestWindow(wk, a, -1);
    // (seen once on the iPad 2 with the TV on: the request asked for maximized and Stage Manager kept the window at snap-to-grid; not reproduced
    //  since -- if it comes back, the log has the state it happened in)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id st = DMSMStageOf(wk), now = nil;
        if (!DMSMItemFor(st, wk, &now) || DMSMAttrsFullScreen(now)) return;
        DMLog([NSString stringWithFormat:@"[smengine] full screen for %@ NOT taken: now %@ on %@ (%lu windows), most recent stage on %@", DMSMKeyText(wk),
            [[now description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "], DMSMStageDisplayIdentity(st),
            (unsigned long)[DMSMStageItemsMap(st) count], DMSMStageDisplayIdentity([DMSMRecentStages() firstObject])]);
    });
    return ok;
}
MSBD_STAGE_MODULE_SHARED long DMSMPolicyOf(id attrs) {
    return (long)DMSMPolicyOr(attrs, 0);
}
// A window in full screen: maximized (2), or zoomed-to-fill (1) over the whole screen. Stage Manager gives an app that only runs full screen
// (UIRequiresFullScreen, e.g. games) zoomed-to-fill when it is asked for maximized; counting only 2 kept such an app a "window", and the Dock
// stayed over it (iPad 2, 16.7.7: policy 0 as a window, 1 with FullWidthAndHeight in full screen).
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrsFullScreen(id attrs) {
    long p = DMSMPolicyOf(attrs);
    if (p == 2) return YES;
    if (p != 1) return NO;
    DMSMAttributedSize sz;
    return DMSMAttrAttributedSize(attrs, &sz) && (sz.type == 3 || (sz.normalizedSize.width >= 0.99 && sz.normalizedSize.height >= 0.99));
}
// ... but not one that does not cover its display (an app that only runs full screen, a game, on a TV: it keeps the iPad's shape there). It keeps its
// title bar, and its lights in it: it is a window for the menu bar, the arrows, the Window menu and the windows around it (25 Dec, iPadOS 18.5 with a TV:
// its lights stood in the menu bar and on the window). No card of it drawn now: what its attributes say.
static BOOL DMSMKeepsTitleBar(NSString *key) {
    UIView *card = DMSMCardFor(key), *bar = card ? objc_getAssociatedObject(card, kSMBarKey) : nil;
    return bar && !bar.hidden && !DMSMCardIsFullSize(card);
}
static NSString *DMSMFullScreenKeyIn(id stage) {   // (that stage's full-screen window, if it has one: each display's own, B69)
    NSDictionary *map = DMSMStageItemsMap(stage);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
    // (two for a moment -- the one leaving goes 0.35 s after the other came, DMSMDismissOtherFullScreen -- or left so by some path: the newest is
    //  the stage's, the one in front; never the dictionary's order, which made the bar and the card disagree: SMOneFullScreen.h)
    NSString *best = nil; long long bestT = 0;
    for (id it in map) {
        if (!DMSMAttrsFullScreen(map[it])) continue;
        NSString *k = DMSMItemKey(it);
        if (!k.length || DMSMKeepsTitleBar(k)) continue;
        long long t = DMSMAttrTimeOr(map[it], 0);
        if (MSBDSMFullPickBetter(t, k, bestT, best)) { best = k; bestT = t; }
    }
    return best;
#else
    for (id it in map) if (DMSMAttrsFullScreen(map[it]) && !DMSMKeepsTitleBar(DMSMItemKey(it))) return DMSMItemKey(it);
    return nil;
#endif
}
MSBD_STAGE_MODULE_SHARED NSString *DMSMFullScreenKey(void) { return DMSMFullScreenKeyIn(DMSMFrontStage()); }   // (the stage's full-screen window, if it has one)
static NSString *DMSMFullScreenBundle(void) { return DMSMKeyBundle(DMSMFullScreenKey()); }   // (... and its app)
static BOOL DMSMFrontIsFullScreen(void) {   // (the front window is the full-screen one: its menu bar lights, inward green arrows)
    // (the window, not its app: with two windows of one app -- one full screen, the other a window in front -- the front one is a window, M-2)
    NSString *front = DMSMFrontWindowKey(), *full = DMSMFullScreenKey();
    return front.length && [front isEqualToString:full];
}
static BOOL DMSMWindowsBehindFullScreen(void) { return DMSMFrontIsFullScreen(); }
// Bring All to Front / Send All to Back: the full-screen app's place in the stage's order -- behind every window, or in front of them all.
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates);
static BOOL DMSMRequestStageOrder(id stage, NSDictionary *timeByItem, id frontItem) { return DMSMRequestStageOrderAs(stage, timeByItem, frontItem, NO); }
static void DMSMWindowsForward(BOOL forward) {
    DM_FEATURE_MARK("sm-send-all-to-back");
    // One request that names every window of the stage with its new place in the order (logic review L1: a model change plus one window asked
    // for again moved nothing, or only that one window, over the full-screen app).
    id stage = DMSMFrontStage();
    NSString *full = DMSMFullScreenKey();
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (!full.length || map.count < 2) return;
    long lo = LONG_MAX, hi = 0; id fullItem = nil, topItem = nil; long topT = -1;
    for (id it in map) {
        long t = DMSMAttrTimeOr(map[it], 0);
        lo = MIN(lo, t); hi = MAX(hi, t);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
        if (!fullItem && DMSMAttrsFullScreen(map[it]) && [DMSMItemKey(it) isEqualToString:full]) fullItem = it;   // (that very window: the stage's full-screen one, DMSMFullScreenKeyIn -- not the first in the dictionary when there are two)
#else
        if (!fullItem && DMSMAttrsFullScreen(map[it])) fullItem = it;   // (the full-screen window itself, not its app: the app's other windows are windows, M-2)
#endif
        else if (t > topT) { topT = t; topItem = it; }
    }
    if (!fullItem) return;
    NSMutableDictionary *times = [NSMutableDictionary dictionary];
    if (forward) {   // Bring All to Front: the full-screen app behind every window, the top window in front
        times[fullItem] = @(MAX(0L, lo - 1));
        if (topItem) times[topItem] = @(hi + 1);
    } else times[fullItem] = @(hi + 1);   // Send All to Back: the full-screen app over them all
    DMSMRequestStageOrder(stage, times, forward ? topItem : fullItem);
}
// Every window of the stage asked for in one transition, in its role with its attributes -- interaction times changed where given -- and the
// front one marked frontmost (activates: the transition's activating window too -- a window brought forward, DMSMBringToFront).
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates) {
    NSDictionary *map = DMSMStageItemsMap(stage);
    NSMutableArray *plan = [NSMutableArray array]; id frontEntity = nil;
    for (id it in map) {
        id a = map[it];
        NSNumber *t = timeByItem[it];
        if (t) a = DMSMAttrWithLastInteractionTime(a, t.longLongValue);
        long long role = DMSMRoleOr(stage, it, 0);
        id e = DMSMEntityForStageItem(stage, it);   // (each window's own: two windows of one app are two scenes)
        if (!e || !a || role <= 0) return NO;
        [plan addObject:@[e, @(role), a]];
        if (it == frontItem) frontEntity = e;
    }
    id identity = DMSMStageDisplayIdentity(stage);
    if (!DMSMRequestPlanAct(identity, DMSMIsMainIdentity(identity), nil, DMSMPlanFitted(identity, plan), nil, frontEntity, NO, nil, activates)) { DMLog(@"[sm] order refused"); return NO; }
    DMLog([NSString stringWithFormat:@"[sm] order of %lu windows requested", (unsigned long)plan.count]);
    return YES;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMToggleZoom(NSString *key) {
    DM_FEATURE_MARK("sm-zoom-toggle");
    // (a strip a swipe brought out goes first, as for the other lights: a window going full screen or coming back while the stage stood aside for
    //  the strip, and the strip still out after it, review 1.8.4.4 L3. No window leaves its stage here: no waiting)
    DMSMStripPresentationEnd([NSString stringWithFormat:@"zoom on %@", DMSMKeyText(key)]);
    id stage = DMSMStageOf(key), attrs = nil;   // (its own stage, on whichever display)
    id item = DMSMItemFor(stage, key, &attrs);
    if (!item || !attrs) return NO;
    NSString *wk = DMSMItemKey(item);   // (this very window: its place before full screen is its own, M-2)
    long long policy = 0;
    if (!DMSMAttrSizingPolicy(attrs, &policy)) return NO;
    if (!gSMPreZoom) gSMPreZoom = [NSMutableDictionary dictionary];
    if (!DMSMAttrsFullScreen(attrs)) {   // green = native full screen (our standard); its old place and size are kept for the way back
        gSMPreZoom[wk] = attrs;
        NSValue *on = DMSMOpenWindowFrames()[wk];   // (and its place on the screen, kept across a respring: 1.7.4 item 11, DMSMPreZoomPlaces)
        CGSize scr = CGSizeZero; (void)DMSMUsableAreaForStage(stage, &scr);
        if (on && scr.width > 0 && DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage))) {
            DMSMPreZoomPlaces()[wk] = @{@"f": NSStringFromCGRect(on.CGRectValue), @"s": NSStringFromCGSize(scr)};
            DMSMPreZoomPrune(wk);   // (never more than the windows still around, past 64)
            DMSMStateWrite();
        }
        DMWindowPinOnKeyLifecycle(wk, NO, YES);
        return DMSMSetFullScreenInStage(wk, YES);   // (full screen inside the stage: the other windows can come over it, as with our other engines)
    }
    NSString *preKey = DMSMKeyLookup(gSMPreZoom, wk), *placeKey = DMSMKeyLookup(DMSMPreZoomPlaces(), wk);
    id back = preKey ? gSMPreZoom[preKey] : nil;   // (its own size before full screen; none known: the default below -- copying another window's size made
                                                    //  SofaScore a 1024 x 283 strip, logic test SM-5)
    if (!back && placeKey) {   // (a respring since: its place as kept, in proportion when the screen has turned since -- then fitted, below)
        NSDictionary *pl = gSMPreZoomPlaces[placeKey];
        CGRect f = CGRectFromString(pl[@"f"]); CGSize was = CGSizeFromString(pl[@"s"]), scr = CGSizeZero;
        (void)DMSMUsableAreaForStage(stage, &scr);
        if (was.width > 1 && was.height > 1 && scr.width > 1 && !CGSizeEqualToSize(was, scr))
            f = CGRectMake(f.origin.x * scr.width / was.width, f.origin.y * scr.height / was.height, f.size.width * scr.width / was.width, f.size.height * scr.height / was.height);
        back = DMSMAttrsForFrameIn(attrs, f, stage);
        if (back) { DM_FEATURE_MARK("sm-zoom-back-kept-place"); DMLog([NSString stringWithFormat:@"[smengine] zoom back on %@: its place before full screen as kept across the respring, %@", DMSMKeyText(wk), NSStringFromCGRect(f)]); }
    }
    // (its place from before full screen made to fit the screen as it is NOW: the iPad may have turned while it was full screen -- a window made in
    //  portrait came back 737 pt tall into landscape, its title bar above the screen, iPad 2 3 Oct)
    if (back) back = DMSMAttrsFitScreen(back, DMSMStageDisplayIdentity(stage), DMSMKeySetHas(gSMBehindDock, wk), DMSMKeyText(wk));
    if (!back) {   // (a window size of its own, between the menu bar and the Dock -- the same rule as every window joining the desktop)
        long t = (long)DMSMAttrTimeOr(attrs, 1);
        back = DMSMJoinAttributes(wk, attrs, YES, t - 1, stage);
        DMLog([NSString stringWithFormat:@"[smengine] zoom back on %@: no size of its own known, a default window", DMSMKeyText(wk)]);
    }
    if (!back) return NO;
    {   // (in front, where the user is: the attributes from before full screen carried their old interaction time, so the window came back behind
        //  windows opened meanwhile while keeping the keyboard focus -- logic review L2)
        NSDictionary *m = DMSMStageItemsMap(stage);
        long newest = 0; for (id it in m) newest = MAX(newest, (long)DMSMAttrTimeOr(m[it], 0));
        back = DMSMAttrWithLastInteractionTime(back, newest + 1);
    }
    if (!back) return NO;
    id newStage = DMSMStageWithAttrs(stage, back, item);
    BOOL replaced = newStage && DMSMReplaceStage(stage, newStage);
    if (preKey) [gSMPreZoom removeObjectForKey:preKey];
    if (placeKey) { [gSMPreZoomPlaces removeObjectForKey:placeKey]; DMSMStateWrite(); }
    DMLog([NSString stringWithFormat:@"[smengine] zoom back on %@: model %@ replaced", DMSMKeyText(wk), replaced ? @"" : @"NOT"]);
    DMSMRequestWindow(wk, back, -1);
    return YES;
}
// Moves / resizes a window of the stage on screen: its attributes changed in the stage model (replaceAppLayout:withAppLayout:), then the window
// asked for again (DMSMRequestWindow) so the stage lays itself out with it. center: normalized (NaN = keep); size: normalized (0 = keep).
MSBD_STAGE_MODULE_SHARED BOOL DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size) {
    id stage = DMSMStageOf(key), attrs = nil;   // (its own stage, on whichever display)
    id item = DMSMItemFor(stage, key, &attrs);
    if (!item || !attrs) return NO;
    id a = attrs;
    if (!isnan(center.x)) a = DMSMAttrWithCenter(a, center);   // (refused when not finite / far outside the screen: nothing moves)
    if (a && size.width > 0) {
        DMSMAttributedSize sz;
        if (!DMSMAttrAttributedSize(a, &sz)) return NO;
        sz.normalizedSize = size; sz.type = 0;
        // (sizes are fractions of the reference rectangle kept with the window: the screen its stage is on -- a window moved to the TV still carried
        //  the iPad's, and "half the TV" came out as half the iPad's width)
        CGSize scr = CGSizeZero; DMSMUsableAreaForStage(stage, &scr);
        if (scr.width > 0) sz.referenceBounds = CGRectMake(0, 0, scr.width, scr.height);
        a = DMSMAttrWithSize(a, sz);
        a = a ? DMSMAttrWithSizingPolicy(a, DMTestFlag("/tmp/msb-sm-policy1") ? 1 : 0) : nil;
    }
    if (!a) return NO;
    a = DMSMAttrPlacedByUser(a);   // (iPadOS 17+: a window moved or resized is the user's, Stage Manager leaves it there -- SMEngineAPI.h; 16: unchanged)
    id newStage = DMSMStageWithAttrs(stage, a, item);
    if (!newStage || !DMSMReplaceStage(stage, newStage)) return NO;
    DMSMSaveStagesSoon(@"a window placed");   // (163-SM: its place changed in place in the stage -- written to SpringBoard's stages once settled)
    return DMSMRequestWindow(DMSMItemKey(item), a, -1);   // (this very window)
}
// ---- several windows at once: the Window menu's Fit to Window and Swap rows, with Stage Manager as the engine ----------------------------------------
// Each open window's frame on the screen (the card and our title bar), by app: the same frames the layouts are compared with (DMSlotNameForFrame).
// The stage the Window menu acts on: the active window's (on the iPad or the TV) -- logic test F7: swap rows counted every screen's windows and
// then acted on the iPad's stage only.
static id DMSMWorkingStage(void) {
    if (gSMIPadDesktopScope > 0) return DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));   // (the iPad's desktop changed: its own stage, or none)
    NSString *front = DMSMFrontWindowKey();
    return front.length ? DMSMStageOf(front) : DMSMFrontStage();
}
// A window frame's layout slot on its stage's own screen (DMSlotNameForFrame measures against the iPad).
static NSString *DMSMSlotNameForFrameIn(CGRect f, id stage) {
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForStage(stage, &scr);
    for (NSString *name in @[@"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright"]) {
        CGRect t = DMSMLayoutFrameIn(name, u, scr);   // (the tiles as Stage Manager's windows get them: DMSMLayoutFrameIn)
        if (CGRectIsNull(t)) continue;
        if (fabs(t.origin.x - f.origin.x) < 16.0 && fabs(t.origin.y - f.origin.y) < 16.0 && fabs(t.size.width - f.size.width) < 16.0 && fabs(t.size.height - f.size.height) < 16.0) return name;
    }
    return nil;
}
MSBD_STAGE_MODULE_SHARED NSDictionary<NSString *, NSValue *> *DMSMOpenWindowFrames(void) {   // (the working stage's windows only; by window key: two of one app are two)
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    NSMutableSet *inStage = [NSMutableSet set];
    for (id it in DMSMStageItemsMap(DMSMWorkingStage())) { NSString *k = DMSMItemKey(it); if (k) [inStage addObject:k]; }
    for (NSString *b in DMSMWindowKeys()) {
        if (![inStage containsObject:b]) continue;
        UIView *card = DMSMCardFor(b);
        if (!card) continue;
        CGRect c = [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
        out[b] = [NSValue valueWithCGRect:CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH)];
    }
    return out;
}
// The usable desktop of the screen a stage is on: the iPad's (DMUsableArea), or the TV's -- under its menu bar, above ITS Dock (Stage Manager's own
// Dock height for that screen size, from the stage-area pass), so TV windows no longer reach under the TV's Dock.
MSBD_STAGE_MODULE_SHARED CGRect DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
static CGRect DMSMUsableAreaForStage(id stage, CGSize *screenOut) { return DMSMUsableAreaForIdentity(DMSMStageDisplayIdentity(stage), screenOut); }
// The top of the desktop on the screen of that size, where the windows' title bars may go: the iPad's (DMTopLimit: under its bar, the top edge while the
// bar hides itself -- 1.8.8.4, as every engine), a TV's (under its bar: DMTVBarHeight)
MSBD_STAGE_MODULE_SHARED CGFloat DMSMTopBarOf(CGSize size) {
    CGSize main = [UIScreen mainScreen].bounds.size;
    return CGSizeEqualToSize(size, main) || CGSizeEqualToSize(size, CGSizeMake(main.height, main.width)) ? DMTopLimit() : DMTVBarHeight();
}
// That display's Dock as it stands there: from the top of its platter to the screen's bottom (what Stage Manager's own number is, too). While it is away or
// moves: as it was last seen on a display of that size; 0: never seen. Asked only until Stage Manager has laid out a first app there and told its number
// (until then a fifth of the screen was taken for the Dock: a filled window ended 130 pt above it, and the icons of a desktop there moved with that first app).
static CGFloat DMSMDockSeen(UIScreen *sc) {
    static CGSize lastOn; static CGFloat last;
    CGFloat H = sc.bounds.size.height;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.windowScene.screen != sc || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"]) {
                CGRect r = [v convertRect:v.bounds toCoordinateSpace:sc.coordinateSpace];
                CGFloat h = round(H - CGRectGetMinY(r));
                if (!v.hidden && CGRectGetMaxY(r) <= H + 0.5 && h >= 30.0 && h <= H * 0.3) { lastOn = sc.bounds.size; last = h; }
                return CGSizeEqualToSize(lastOn, sc.bounds.size) ? last : 0;
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return CGSizeEqualToSize(lastOn, sc.bounds.size) ? last : 0;
}
MSBD_STAGE_MODULE_SHARED CGRect DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) {   // (the same for the display a plan is asked on)
    if (!DMSMIsMainIdentity(identity)) {
        for (UIScreen *sc in [UIScreen screens]) {
            if (![DMSMIdentityOfScreen(sc) isEqual:identity]) continue;
            CGSize size = sc.bounds.size;
            NSNumber *dock = gSMDockHeightBySize[NSStringFromCGSize(size)];
            CGFloat dh = dock ? dock.doubleValue : round(size.height * 0.2), top = DMTVBarHeight();
            if (!dock) { CGFloat seen = DMSMDockSeen(sc); if (seen > 0) dh = seen; }   // (no app has opened there yet: its Dock measured, not guessed)
            if (screenOut) *screenOut = size;
            CGFloat bottom = MSBDAutoHideRoomEdge(DMDockAutoHidesOn(sc), size.height - dh - 2.0, size.height);   // (1.8.7: its Dock hiding itself takes no room)
            return CGRectMake(0, top, size.width, MAX(100.0, bottom - top));
        }
    }
    if (screenOut) *screenOut = [UIScreen mainScreen].bounds.size;
    // (the top where Stage Manager's stage area has it: the _statusBarHeight hook -- our menu bar's height (DMMenuBarHeight: 24 pt, 20 on Home-button
    //  iPads), our title bar below that -- and the other engines' (DMTopLimit). While the bar hides itself the screen's top edge, as theirs (1.8.8.4,
    //  engine parity: it was the bar's height then too, so our windows, tiles and drags stopped 24 pt lower than Aerial's, Zetsu's and MilkyWay4's))
    CGRect u = DMUsableArea();
    CGFloat top = DMTopLimit();
    if (CGRectGetMinY(u) < top) u = CGRectMake(u.origin.x, top, u.size.width, MAX(100.0, CGRectGetMaxY(u) - top));
    return u;
}
// Attributes placing a window at a layout on its stage's screen (the whole window; the card is under our title bar).
// A layout slot's frame for a Stage Manager window (1.5.2 item 13): the slot as every engine has it, but never narrower than Stage Manager lets a
// window be -- as a Mac window keeps its minimum size when it is tiled. Stage Manager's own minimum is -[SBSwitcherChamoisLayoutAttributes
// minimumWindowWidth] (320 pt on 17.5.1 and 18.5); our engine's size grid starts lower (TrollPad's list from 150 pt, DMSMFineGrid), so a tile could
// be narrower than any app is laid out for (iPad 2, 16.7.7, portrait: two windows at 353 pt, Tips showing only its icon). SpringBoard keeps no
// minimum of an app's own (18.5: no such selector anywhere in it; an app's UISceneSizeRestrictions stay in the app), so Stage Manager's is the
// window's minimum. A tile narrower than it keeps its own side -- left tiles their left edge, right tiles their right edge -- and the window gets its
// minimum width, over its neighbour (the tiles overlap a little, nothing is squeezed). Every engine's own layouts (DMLayoutFrameInArea) unchanged.
// 1.7.0: the height too, and at least the other engines' smallest window (WindowMinSize.h, the app 320 x 300 under our title bar), as the engine's
// size lists now start there (DMSMFineGrid) -- one rule with DMWindowSlotInArea, a top tile keeping its top edge, a bottom one its bottom edge. On our
// iPads every tile is bigger already (the iPad 2's landscape quarters: 331 pt tall), so no layout moves there.
static CGFloat DMSMMinWindowWidth(CGSize screen) {
#if DEBUG
    NSString *ov = [NSString stringWithContentsOfFile:@"/tmp/msb-smminw-override" encoding:NSUTF8StringEncoding error:nil];   // (debug: as if larger)
    if (ov.doubleValue >= 100.0) return ov.doubleValue;
#endif
    NSNumber *v = gSMMinWidthBySize[NSStringFromCGSize(screen)] ?: gSMMinWidthBySize[NSStringFromCGSize(CGSizeMake(screen.height, screen.width))];
    return v.doubleValue >= 100.0 && v.doubleValue <= 1000.0 ? v.doubleValue : 320.0;   // (not seen yet: Stage Manager's 17 / 18 value)
}
static CGRect DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen) {
    CGRect r = DMLayoutFrameInArea(name, u, screen);
    if (CGRectIsNull(r) || CGRectIsNull(u)) return r;
    CGSize least = CGSizeMake(MAX(DMSMMinWindowWidth(screen), kMSBDWindowMinWidth), kMSBDWindowMinAppHeight + kSMBarH);   // (the whole window: our bar on top)
    CGRect m = MSBDWindowMinSlotOf(r, MSBDWindowKeepForLayout(name.UTF8String), u, least);
    if (CGRectEqualToRect(m, r)) return r;
    static NSMutableSet *told; if (!told) told = [NSMutableSet set];
    NSString *k = [NSString stringWithFormat:@"%@ %@", name, NSStringFromCGSize(screen)];
    if (![told containsObject:k]) {
        [told addObject:k];
        DM_FEATURE_MARK("sm-tile-min-width");
        DMLog([NSString stringWithFormat:@"[sm] tile %@ would be %@, smaller than a window can be (%.0f x %.0f): %@ (its own sides kept, over its neighbour)", name, NSStringFromCGRect(r), least.width, least.height, NSStringFromCGRect(m)]);
    }
    return m;
}
// Window Size (1.8.0 item 4) on our Stage Manager engine: where a new window opens -- the whole window, our title bar on top -- in the desktop u
// of the screen it joins: the other engines' window (common/WindowSize.h, DMNewWindowFrame) at every choice, Default the middle place as theirs
// (1.8.0, KT 3 Nov: Stage Manager's own default, 60% x 72% of the screen, is gone), never smaller than Stage Manager lets a window be. No desktop:
// CGRectNull.
// 1.8.7 (per display, plans/design-1.8.7-displays.md section 5): Window Size and New Windows Open at Fill of the display a window opens on (identity: a stage's
// display, FBSDisplayIdentity) -- the iPad's own, or none, the iPad's (gWindowSizeChoice, gNewWindowsFill) at once; another display its own, the iPad's until
// changed for it. Window Size is stored as the iPad's ("small" / "large"; a value of another type reads as not set, any other text as Default).
static int DMWindowSizeChoiceFor(id identity) {
    if (DMSMIsMainIdentity(identity)) return gWindowSizeChoice;
    id v = DMDispValueForIdentity(identity, "msb", kMSBDWindowSizeKey, nil);
    return [v isKindOfClass:[NSString class]] ? MSBDWindowSizeFromStored((__bridge CFTypeRef)v) : gWindowSizeChoice;
}
static BOOL DMNewWindowsFillFor(id identity) {
    if (DMSMIsMainIdentity(identity)) return gNewWindowsFill;
    return DMDispBoolForIdentity(identity, "msb", kMSBDNewWindowsFillKey, gNewWindowsFill);
}
// The window for what opens (choice: Window Size's Default, Small or Large -- an app at Medium opens Default --, or App Window Sizes' iPhone;
// MSBDOpeningSize's answer but Fill, which is the Fill layout): Default, Small and Large Window Size's own windows (1.8.7's exactly), iPhone the
// phone held upright under our title bar (common/AppWindowSize.h MSBDWindowPhoneIn), each never smaller than Stage Manager lets a window be.
// A new window's desktop at Window Size's Small or Large or an app's iPhone size on our engine: on the iPad's screen under the menu bar also while it
// hides itself, as the other engines' (DMNewWindowFrameWindowAt): the same window on every engine (1.8.8.4, now that our desktop reaches the top edge
// then). Default (the middle place: its top 12 pt under the bar either way) and Fill take the desktop as it is, as theirs. A TV's as it is.
static CGRect DMSMNewWindowDesk(CGRect u, CGSize scr) {
    CGSize main = [UIScreen mainScreen].bounds.size;
    if (!(CGSizeEqualToSize(scr, main) || CGSizeEqualToSize(scr, CGSizeMake(main.height, main.width)))) return u;
    CGFloat bar = DMMenuBarHeight();
    return CGRectGetMinY(u) < bar ? CGRectMake(u.origin.x, bar, u.size.width, MAX(100.0, CGRectGetMaxY(u) - bar)) : u;
}
static CGRect DMSMNewWindowFrameAt(int choice, CGRect u, CGSize scr) {
    if (CGRectIsNull(u) || CGRectIsEmpty(u) || scr.width < 1.0 || scr.height < 1.0) return CGRectNull;
    if (choice != MSBDWindowSizeDefault) DM_FEATURE_MARK("window-size-open-sm");
    if (choice != MSBDWindowSizeDefault) u = DMSMNewWindowDesk(u, scr);   // (under the bar also while it hides itself, as the other engines')
    CGSize least = CGSizeMake(MAX(DMSMMinWindowWidth(scr), kMSBDWindowMinWidth), kMSBDWindowMinAppHeight + kSMBarH);   // (as DMSMLayoutFrameIn's)
    if (choice == kMSBDOpenIPhone) { DM_FEATURE_MARK("app-window-size-iphone-sm"); return MSBDWindowPhoneIn(u, kSMBarH, least); }
    return MSBDWindowSizeFrameIn(choice, u, scr, DMCenterTopFor(scr), least);
}
static CGRect DMSMNewWindowFrameIn(CGRect u, CGSize scr, id identity) { return DMSMNewWindowFrameAt(DMWindowSizeChoiceFor(identity), u, scr); }   // (Window Size's window: No Fit's place)
// Where a window with no size of its own opens on our Stage Manager engine (App Window Sizes, 1.8.8, design 4.3), in the desktop u of the display
// it joins (identity): the app's own size first, else that display's New Windows Open at Fill, else that display's Window Size
// (common/AppWindowSize.h MSBDOpeningSize; the display's two by the per-display layer, 1.8.7). The app's size is one per app on every display
// (design 2.2), fitted to the desktop it opens in. atFill: it opens at Fill (the Fill layout, as Open at Fill gives: not moved on). With no
// entry 1.8.7's window on every input.
static CGRect DMSMOpeningFrameIn(NSString *bundle, CGRect u, CGSize scr, id identity, BOOL *atFill) {
    int app = DMAppSizeOf(bundle), s = MSBDOpeningSize(app, DMWindowSizeChoiceFor(identity), DMNewWindowsFillFor(identity));
    if (MSBDAppSizeValid(app)) DM_FEATURE_MARK("app-window-size-open-sm");
    if (atFill) *atFill = s == kMSBDOpenFill;
    if (s == kMSBDOpenFill) return DMSMLayoutFrameIn(@"fill", u, scr);
    return DMSMNewWindowFrameAt(s, u, scr);
}
// No Fit's free window on a Stage Manager desktop, as on the others (DMNoFitFrame): at Default the middle place centred in the desktop with room
// around it (common/WindowSize.h MSBDWindowNoFitIn -- it was the middle place itself, top-aligned), else Window Size's window.
static id DMSMNoFitPlace(id stage) {
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForStage(stage, &scr);
    id identity = DMSMStageDisplayIdentity(stage);   // (1.8.7: that stage's display's Window Size)
    CGRect f = DMWindowSizeChoiceFor(identity) != MSBDWindowSizeDefault ? DMSMNewWindowFrameIn(u, scr, identity) : MSBDWindowNoFitIn(DMSMLayoutFrameIn(@"center", u, scr), u);
    return CGRectIsNull(f) ? @"center" : [NSValue valueWithCGRect:f];
}
static id DMSMAttrsForLayoutIn(id attrs, NSString *name, id stage) {
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForStage(stage, &scr);
    return DMSMAttrsForFrameIn(attrs, DMSMLayoutFrameIn(name, u, scr), stage);
}
static id DMSMAttrsForFrameIn(id attrs, CGRect w, id stage) {   // (w: the whole window on its stage's screen; the card is below our title bar)
    CGSize scr = CGSizeZero;
    (void)DMSMUsableAreaForStage(stage, &scr);
    DMSMAttributedSize sz;
    if (!attrs || CGRectIsNull(w) || CGRectIsEmpty(w) || scr.width < 1 || scr.height < 1 || !DMSMAttrAttributedSize(attrs, &sz)) return nil;
    CGRect c = CGRectMake(w.origin.x, w.origin.y + kSMBarH, w.size.width, w.size.height - kSMBarH);
    sz.normalizedSize = CGSizeMake(c.size.width / scr.width, c.size.height / scr.height); sz.type = 0;
    sz.referenceBounds = CGRectMake(0, 0, scr.width, scr.height);   // (fractions of this screen, see DMSMSetWindowGeometry)
    return DMSMAttrWith(attrs, sz, CGPointMake(CGRectGetMidX(c) / scr.width, CGRectGetMidY(c) / scr.height), 0, -1);   // (nil if refused: not finite, no size)
}
// Every window of the stage to its layout in ONE workspace transition that names each window in its role with its new attributes (the requested
// attributes are what places a window -- -appLayoutByModifyingLayoutAttributes:forItem: returned the stage unchanged): the windows move together.
static BOOL DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout) { return DMSMApplyLayoutsIn(keyToLayout, DMSMWorkingStage()); }
// Two attributes put a window at the same place (size in points of their own reference, normalized center, sizing policy), within a point.
static BOOL DMSMAttrsSamePlace(id a, id b, CGSize screen) {
    DMSMAttributedSize sa, sb; CGPoint ca, cb;
    if (!DMSMAttrAttributedSize(a, &sa) || !DMSMAttrAttributedSize(b, &sb) || !DMSMAttrCenter(a, &ca) || !DMSMAttrCenter(b, &cb) || DMSMPolicyOf(a) != DMSMPolicyOf(b)) return NO;
    CGSize ra = CGRectIsEmpty(sa.referenceBounds) ? screen : sa.referenceBounds.size, rb = CGRectIsEmpty(sb.referenceBounds) ? screen : sb.referenceBounds.size;
    return fabs(sa.normalizedSize.width * ra.width - sb.normalizedSize.width * rb.width) < 1.0 && fabs(sa.normalizedSize.height * ra.height - sb.normalizedSize.height * rb.height) < 1.0
        && fabs(ca.x - cb.x) * screen.width < 1.0 && fabs(ca.y - cb.y) * screen.height < 1.0;
}
static BOOL DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage) { return DMSMApplyPlacesIn(bundleToLayout, stage); }   // (window key -> layout; an app key: the app's newest window)
// (each place a layout's name, or the whole window's frame as an NSValue -- Fit to Window's spread, DMSMSpreadFit)
static BOOL DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage) { return DMSMApplyPlacesMarkedIn(bundleToLayout, stage, nil); }
static BOOL DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser) {
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (!map.count || !bundleToLayout.count) return NO;
    NSMutableSet *usersItems = placedByUser.count ? [NSMutableSet set] : nil;
    // (which window each key names -- each window gets its own layout: two windows of one app took the same tile, M-2)
    NSMutableDictionary *layoutOf = [NSMutableDictionary dictionary];   // (item -> layout)
    for (NSString *k in [bundleToLayout.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        id it = DMSMItemFor(stage, k, nil);
        if (it && !layoutOf[it]) layoutOf[it] = bundleToLayout[k];
        if (it && [placedByUser containsObject:k]) [usersItems addObject:it];
        // (placed by a layout or a place of ours -- a tile, Fill, Centre, Zoom, a swap --: no longer behind the Dock. A window put back where the user
        //  had it -- placedByUser, the turn's: where it was in this shape, or kept inside the screen -- keeps its mark, which is the user's as that place
        //  is: taken here, a window pushed behind the Dock came back above it after a turn and back, A12Z 18.5, the 1.8.7.3 device check)
        if (it && ![placedByUser containsObject:k]) DMSMKeySetRemove(gSMBehindDock, DMSMItemKey(it));
    }
    NSMutableArray *plan = [NSMutableArray array];   // [entity, role, attrs]
    id frontEntity = nil; long long newest = LLONG_MIN;
    BOOL moves = NO;
    CGSize scr = CGSizeZero; DMSMUsableAreaForStage(stage, &scr);
    for (id it in map) {
        id a = map[it];
        id name = layoutOf[it];
        if (name) {
            id na = [name isKindOfClass:[NSValue class]] ? DMSMAttrsForFrameIn(a, [(NSValue *)name CGRectValue], stage) : DMSMAttrsForLayoutIn(a, name, stage);
            if (na && [usersItems containsObject:it]) na = DMSMAttrPlacedByUser(na);
            if (na) { if (!DMSMAttrsSamePlace(na, a, scr)) moves = YES; a = na; }
        }
        long long role = DMSMRoleOr(stage, it, 0);
        id e = DMSMEntityForStageItem(stage, it);   // (each window's own scene)
        if (!e || role <= 0) return NO;
        [plan addObject:@[e, @(role), a]];
        long long t = DMSMAttrTimeOr(a, 0);
        if (t > newest) { newest = t; frontEntity = e; }
    }
    // (every window already where the layout puts it: no request -- each one blocks SpringBoard's main thread ~0.2 s on the iPad 2, and Fit to
    //  Window asked again for the same tiles at every desktop switch)
    if (!moves) { DMLog([NSString stringWithFormat:@"[sm] layouts: all %lu windows already in place", (unsigned long)bundleToLayout.count]); return YES; }
    if (!DMSMRequestOn(DMSMStageDisplayIdentity(stage), nil, plan, nil, frontEntity)) { DMLog(@"[sm] layouts refused"); return NO; }
    DMSMSaveStagesSoon(@"windows placed together");   // (163-SM: their places changed in place in the stage -- written once settled)
    DMLog([NSString stringWithFormat:@"[sm] layouts applied to %lu windows", (unsigned long)bundleToLayout.count]);
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-animsample")) {   // (debug: does a layout request glide or jump? the first window's on-screen frame every 50 ms)
        NSString *b0 = bundleToLayout.allKeys.firstObject;
        for (int i = 0; i <= 16; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *card = DMSMCardFor(b0);
            CALayer *pl = card.layer.presentationLayer ?: card.layer;
            CGRect f = card ? [card.superview.layer convertRect:pl.frame toLayer:card.window.layer] : CGRectNull;
            DMLog([NSString stringWithFormat:@"[animsample] %@ t=%.2f %@ anims %lu", b0, i * 0.05, NSStringFromCGRect(f), (unsigned long)card.layer.animationKeys.count]);
        });
    }
#endif
    return YES;
}
// Fit to Window: the desktop's windows tiled like our other engines' (2: halves, 3: a half and two quarters, 4: quarters; newest first) -- again
// whenever the set of windows changes (one opens, closes, is minimized), not while the user moves one. force: now (the switch was turned on).
// The arrangement Fit to Window keeps (app -> layout slot) and the windows left out of it (No Fit), like the other engines' gFitSlots/gFreeWindows.
// Windows that went full screen, and the arrangement they left: coming back from full screen is not a new window (it was asked about as a
// third window again), it takes its tile back. (A window back that Fit does not tile -- free, or a regular window over the tiles -- leaves the set
// at Fit's first look at it: SMFitPlan.h DMSMFitBackUntiled, 1.8.8 F3.)
static NSMutableSet<NSString *> *gSMFitWentFull;
static NSDictionary<NSString *, NSString *> *gSMFitSlotsBeforeFull;
// App Window Sizes' forget on change on our Stage Manager engine (1.8.8, design 1.6 and 4.3): an app whose entry was added, changed or removed
// after SpringBoard's first read loses every place of its windows this engine remembers, so its next new window opens at the new size (removed:
// at Window Size's): its windows' places before our full screen, in memory and in the state file (DMSMForgetPlacesOf, then the file's preZoom
// only), and the tile a window of it left for full screen (its keys in gSMFitWentFull, and the arrangement such a window left,
// gSMFitSlotsBeforeFull, dropped as the other engines' DMFitForgetFullScreenWayBack drops theirs; an arrangement another window left stays that
// window's; its tile in gSMFitSlots stays, so a quit while full screen closes the tiles up, as on the other engines). From DMAppSizeForgetPlace
// with every engine (closing amendment 6: nothing stale after a switch of engine). An open window is not moved, and nothing else is touched: a
// window's own attributes in its stage, minimized marks, turn notes, free marks, Fit's arrangement of the open windows (gSMFitSlots).
// (and the behind-the-Dock mark of each window whose place before full screen it forgets: it was that place's, the window being full screen; its way
//  back now joins as a new window, above the Dock, and kept, the mark held it to the screen's bottom at a turn and in the stage area -- review R1 of the
//  port. Read before DMSMForgetPlacesOf, which an app's quit shares and which leaves the marks as in 1.8.7.7; a window of the app still open keeps its)
// (1.8.8 H5: the turn notes and the mark of a window that has closed are not this forget's: they went with the window, DMSMTurnForget -- also when it
//  was the iPad's last window, DMSMWindowKeysAfterStart, and when the app's next window opens first, DMSMTurnForgetOpening -- so the app's next window
//  opens with none of them, the entry changed or not. A window of the app still open keeps its own, as above.)
static void DMSMAppSizeForgetPlace(NSString *bundle) {
    bundle = DMSMKeyBundle(bundle);
    if (!bundle.length) return;
    NSUInteger zoom = gSMPreZoom.count, kept = DMSMPreZoomPlaces().count, full = 0, marks = 0;
    NSMutableSet<NSString *> *went = [NSMutableSet set];   // (the windows whose place before full screen goes)
    for (NSString *k in gSMPreZoom) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [went addObject:k];
    for (NSString *k in DMSMPreZoomPlaces()) if ([DMSMKeyBundle(k) isEqualToString:bundle]) [went addObject:k];
    if (DMSMForgetPlacesOf(bundle)) DMAppSizeWriteSMPreZoom();
    DMSMClosedPlaceSizeChanged(bundle);
    for (NSString *k in went) if (DMSMKeySetRemove(gSMBehindDock, k)) marks++;
    BOOL leftTile = NO;
    for (NSString *k in [gSMFitWentFull allObjects]) if ([DMSMKeyBundle(k) isEqualToString:bundle]) {
        [gSMFitWentFull removeObject:k]; full++;
        if (gSMFitSlotsBeforeFull[k]) leftTile = YES;
    }
    if (leftTile) gSMFitSlotsBeforeFull = nil;
    if (zoom == gSMPreZoom.count && kept == DMSMPreZoomPlaces().count && !full) return;
    DMLog([NSString stringWithFormat:@"[appsize] %@: Stage Manager's places forgotten: before full screen %lu in memory and %lu kept in the saved state, the tile for full screen %lu%@, behind-the-Dock marks with them %lu",
           bundle, (unsigned long)(zoom - gSMPreZoom.count), (unsigned long)(kept - DMSMPreZoomPlaces().count), (unsigned long)full, leftTile ? @" (with the arrangement it left)" : @"", (unsigned long)marks]);
}
// The arrangement remembered for each desktop, by its windows (SMFitPlan.h DMSMFitSlotsFor, 1.3.6 logic test L-7): at most 8 desktops' worth, the
// order the oldest first. (DMSMFitTick's own until 1.8.0: DMSMFitForgetClosed takes out the desktops of windows that closed.)
static NSMutableDictionary<NSString *, NSDictionary *> *gSMFitByDesk;
static NSMutableArray<NSString *> *gSMFitByDeskOrder;
// The desktop brought back by itself after a respring (SMHome.h DMSMRestoreDesktopTick) comes back as SpringBoard kept it: the tiles Fit to Window
// had laid out, a window placed by hand. Fit's own memory of them (which app in which tile, the No Fit windows) is not kept across a respring, so
// its first look saw "a new set of windows" and tiled them again in the default order -- windows swapped tiles (1.3.8 logic test M-1). That set is
// now taken as it comes back, once (while its windows come up, nothing is tiled; a window that is not one of them ends it); the next window opened
// or closed is tiled as always. Not kept across a respring still: a chosen arrangement's names (the third window's side) and No Fit.
static NSArray<NSString *> *gSMFitAdopt;
static CFTimeInterval gSMFitAdoptUntil;
MSBD_STAGE_MODULE_SHARED void DMSMFitAdoptRestored(NSArray<NSString *> *keys) {   // (the windows by key, M-2)
    gSMFitAdopt = keys.count ? [keys sortedArrayUsingSelector:@selector(compare:)] : nil;
    gSMFitAdoptUntil = CACurrentMediaTime() + 15.0;
}
// SpringBoard's workspace is in a transition (its -currentTransaction): a request asked now can be undone by the one in flight -- Fit's "fills
// the space" for the window left after a close came 150 ms into Stage Manager's own Close and lost: the window stayed half wide, centred
// (iPadOS 17, 24 Oct). Fit decides once the transition is over (the watcher asks again every 0.4 s).
MSBD_STAGE_MODULE_SHARED BOOL DMSMWorkspaceBusy(void) {
    static int has = -1;
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL s = NSSelectorFromString(@"currentTransaction");
    if (has < 0 && ws) has = [ws respondsToSelector:s] && DMSMSigOK(ws, s, DMSMSigObj(), "currentTransaction");
    return has > 0 && ((id (*)(id, SEL))objc_msgSend)(ws, s) != nil;
}
// The top bar once the switcher has settled (Stage Manager engine). Which full-screen card's status bar strip is the menu bar (DMSMStripIsMenuBar)
// depends on the cards around it -- the top screen-sized card wins -- but it was decided only at moments of the strip or its own card: its layout,
// iOS's own opacity for it, a front-window change (DMSMRefreshBars from the watcher), its card's layout when its own full-screen state flips. In a
// switch between two full-screen apps (the previous app by a swipe along the bottom edge, the desktop join right after it) both cards are
// screen-sized and on screen together; a decision taken then hid the incoming card's strip, and once the outgoing card had gone nothing asked
// again: no top bar at all (GitHub PR #8). Now every switcher transition and gesture end asks again once everything has settled: no switcher
// gesture's transaction running, no workspace transaction, and no switcher transition event for 0.35 s (as DMSMTurnSettling); at most 4 s.
static BOOL gSMBarsSettlePending = NO;
static CFTimeInterval gSMBarsSettleSince = 0;
static NSString *gSMBarsSettleWhy;
static void DMSMBarsSettleCheck(void) {
    CFTimeInterval now = CACurrentMediaTime();
    BOOL busy = DMSMGestureLive() || DMSMWorkspaceBusy() || now - gSwitcherEventAt < 0.35;
    if (busy && now - gSMBarsSettleSince < 4.0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMBarsSettleCheck(); });
        return;
    }
    gSMBarsSettlePending = NO;
    if (!DMSMEngine()) return;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smstrips] settled %.0f ms after %@%@: the top bar decided again", (now - gSMBarsSettleSince) * 1000.0, gSMBarsSettleWhy ?: @"?", busy ? @" (still busy after 4 s)" : @""]);
    DMSMRefreshBars();
}
MSBD_STAGE_MODULE_SHARED void DMSMBarsSettleSoon(NSString *why) {
    if (!DMSMEngine()) return;
    gSMBarsSettleSince = CACurrentMediaTime(); gSMBarsSettleWhy = why;
    if (gSMBarsSettlePending) return;
    gSMBarsSettlePending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMBarsSettleCheck(); });
}
// Stage Manager is animating: a turn, the stage that comes up when the engine switches on, an app launching into a stage -- switcher transitions,
// not workspace ones (DMSMWorkspaceBusy saw nothing). A layout asked in the middle of one interrupted it: its app icon overlay stayed over the
// window and the page's opacity was left out of range (-0.67 after a turn; 1.47 after the switch-on, with the app's Dock icon hidden, as the icon
// SpringBoard had lent to the overlay never came back) until the next transition (SM engine + Fit, iPad 2, 16.7.7, 24/25 Oct 2026). Fit and the
// turn's own re-layout wait until the screen's new shape is 1.2 s old and the switcher has sent no transition event for 0.35 s.
static BOOL DMSMTurnSettling(void) {
    static CGSize lastScr;
    CGSize scr = [UIScreen mainScreen].bounds.size;
    CFTimeInterval now = CACurrentMediaTime();
    if (!CGSizeEqualToSize(scr, lastScr)) { if (lastScr.width > 0.0) { gSMTurnAt = now; gSMTurns++; } lastScr = scr; }
    if (now - gSMTurnAt < 1.2) return YES;
    return now - gSwitcherEventAt < 0.35;
}
// The desktop that came back after a respring, laid out for ANOTHER screen shape: the iPad turned while SpringBoard restarted (17.5.1, 24 Oct:
// tiled in landscape, back in portrait -- each window 652 x 877 of the portrait screen, Tips over Settings, and Fit took them "as they were").
// The windows keep the old shape's sizes, but where they sit against each other names their tiles (SMFitPlan.h DMSMFitTilesFromCentres, Mac-
// tested): read from their centres, as fractions of this screen. nil when they do not read as distinct tiles. Read only.
static NSDictionary<NSString *, NSString *> *DMSMFitTilesFromPlaces(NSDictionary *map, NSArray *items, NSArray<NSString *> *keys) {
    NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *centres = [NSMutableDictionary dictionary];
    for (id it in items) {
        NSString *k = DMSMItemKey(it);
        if (!k || ![keys containsObject:k]) continue;
        CGPoint c;
        if (!DMSMAttrCenter(map[it], &c)) return nil;
        centres[k] = @[@(c.x), @(c.y)];
    }
    if (centres.count != keys.count) return nil;
    return DMSMFitTilesFromCentres(centres);
}
// Whether every window taking part sits in a tile of THIS screen, each in its own (the frames on the screen, as the Window menu reads them).
static BOOL DMSMFitWindowsInTilesNow(NSArray<NSString *> *keys) {
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    id stage = DMSMWorkingStage();
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *k in keys) {
        NSValue *f = frames[k];
        NSString *slot = f ? DMSMSlotNameForFrameIn(f.CGRectValue, stage) : nil;
        if (!slot && f && keys.count == 1) {   // (one window: the whole space)
            CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr), t = DMSMLayoutFrameIn(@"fill", u, scr), r = f.CGRectValue;
            if (!CGRectIsNull(t) && fabs(t.origin.x - r.origin.x) < 16.0 && fabs(t.origin.y - r.origin.y) < 16.0 && fabs(t.size.width - r.size.width) < 16.0 && fabs(t.size.height - r.size.height) < 16.0) slot = @"fill";
        }
        if (!slot || [seen containsObject:slot]) return NO;
        [seen addObject:slot];
    }
    return YES;
}
// The windows of keys that sit in a tile of this screen (as DMSMFitWindowsInTilesNow reads them), in keys' order: the others sit in none.
static NSArray<NSString *> *DMSMFitWindowsSittingInTiles(NSArray<NSString *> *keys) {
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    id stage = DMSMWorkingStage();
    NSMutableArray<NSString *> *in = [NSMutableArray array];
    for (NSString *k in keys) { NSValue *f = frames[k]; if (f && DMSMSlotNameForFrameIn(f.CGRectValue, stage)) [in addObject:k]; }
    return in;
}
// Fit to Window forgets the windows that have closed (SMFitPlan.h DMSMFitClosedKeys, Mac test tools/test-smfitclosed.sh): their tiles, the desktops
// remembered with them, their No Fit, the arrangement one left for full screen -- as the other engines' closure watcher does (DMWatchFitClosures).
// The windows left close up as when a tiled window closes on every engine (one fills the space, the others keep their places and grow into the
// tile that closed: FitPlan.h), laid out at Fit's next look with them on screen (gSMFitLookAgain). A window only out of sight -- minimized, on another
// desktop, in full screen -- is in a stage and keeps all of it. Before 1.8.0 nothing forgot a closed window's tile while no window of its
// arrangement was on screen to be tiled again: the desktop's last tiled window closed (it filled the space) and the app's next window, its default
// scene with the same key, opened filling the desktop instead of at Window Size's place, where the other engines open it (iPad 2, 16.7.7, the 1.8.0
// engine parity pass); and a No Fit window was forgotten as soon as it was not on screen, so it came back from a minimize as a new window (tiled,
// or asked about again). Asked at every look of Fit's, also with nothing on screen (the Home Screen after the desktop's last window closed: the
// look stops there), and where a window opens (opening: its key) -- a window being opened is in no stage yet, so a closed window's key is forgotten
// there even when its app comes back before Fit's next look. Read only from SpringBoard's stages, and only when every one of them can be read and
// none is being changed (a Mac Switcher desktop sliding in, a switcher gesture; a transaction in flight: Fit's look waits for it, a launch asks
// inside its own, before it changes the stages).
static BOOL gSMFitLookAgain = NO;
static void DMSMFitForgetClosed(NSString *opening) {
    if (!DMSMEngine() || !DMFitEnabled()) return;
    if (!gSMFitSlots.count && !gSMFreeWindows.count && !gSMFitLoose.count && !gSMFitByDesk.count && !gSMFitWentFull.count && !gSMFitSlotsBeforeFull.count) return;   // (nothing remembered)
    if (gMSWSwitching || DMSMGestureLive()) return;   // (the stages change under a switch or a gesture: asked again at the next look)
    NSArray *stages = DMSMRecentStages();
    if (!stages) return;   // (SpringBoard's stages not readable: nothing is taken for closed)
    // (Fit's look reads them again when they changed -- a window came, went or moved: a new stage object each time -- and at least every second)
    static NSArray *lastStages = nil; static CFTimeInterval lastAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (!opening) {
        BOOL same = lastStages.count == stages.count && now - lastAt < 1.0;
        for (NSUInteger i = 0; same && i < stages.count; i++) if (lastStages[i] != stages[i]) same = NO;
        if (same) return;
    }
    lastStages = [stages copy]; lastAt = now;
    NSMutableSet<NSString *> *present = [NSMutableSet set];   // (every window of every stage, the hidden ones too)
    NSMutableDictionary<NSString *, NSNumber *> *times = [NSMutableDictionary dictionary];
    for (id al in stages) {
        NSDictionary *m = DMSMStageItemsMap(al);
        if (!m) return;   // (a stage not read: no window is taken for closed)
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k.length) return;
            [present addObject:k];
            times[k] = @(MAX([times[k] longLongValue], (long long)DMSMAttrTimeOr(m[it], 0)));
        }
    }
    NSMutableSet<NSString *> *remembered = [NSMutableSet setWithArray:gSMFitSlots.allKeys ?: @[]];
    if (gSMFreeWindows) [remembered unionSet:gSMFreeWindows];
    if (gSMFitLoose) [remembered unionSet:gSMFitLoose];   // (a regular window that closed: the app's next window, the same key, is a new one)
    if (gSMFitWentFull) [remembered unionSet:gSMFitWentFull];
    [remembered addObjectsFromArray:gSMFitSlotsBeforeFull.allKeys ?: @[]];
    for (NSString *desk in gSMFitByDesk) [remembered addObjectsFromArray:[desk componentsSeparatedByString:@"\n"]];
    NSSet<NSString *> *closed = DMSMFitClosedKeys(remembered, present, [NSSet setWithArray:gSMFitPending.allKeys ?: @[]]);
    if (!closed.count) return;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSString *k in closed) [names addObject:DMSMKeyText(k)];
    [names sortUsingSelector:@selector(compare:)];
    NSString *when = opening.length ? [NSString stringWithFormat:@" (%@ opens)", DMSMKeyText(opening)] : @"";
    BOOL tiled = NO;
    for (NSString *k in gSMFitSlots) if ([closed containsObject:k]) { tiled = YES; break; }
    if (tiled) {
        NSArray<NSString *> *left = DMSMFitLeftAfterClose(gSMFitSlots, closed, times);
        gSMFitSlots = left.count ? [MSBDFitPlanKeepingPlaces(left, gSMFitSlots) mutableCopy] : nil;
        gSMFitLookAgain = YES;
        DM_FEATURE_MARK("sm-fit-closed-forgotten");
        NSMutableArray<NSString *> *tiles = [NSMutableArray array];
        for (NSString *k in left) [tiles addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), gSMFitSlots[k]]];
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ closed -- its tile is forgotten%@; %@", [names componentsJoinedByString:@", "], when,
               left.count ? [NSString stringWithFormat:@"the %lu window(s) left close up (%@)", (unsigned long)left.count, [tiles componentsJoinedByString:@", "]] : @"no tiled window left"]);
    }
    for (NSString *k in closed) { [gSMFreeWindows removeObject:k]; [gSMFitWentFull removeObject:k]; [gSMFitLoose removeObject:k]; }
    BOOL leftFull = NO;   // (the arrangement a window left for full screen, with one of its windows gone: not brought back -- DMFitFullScreenAppGone)
    for (NSString *k in gSMFitSlotsBeforeFull) if ([closed containsObject:k]) { leftFull = YES; break; }
    if (leftFull) gSMFitSlotsBeforeFull = nil;
    NSDictionary *mem = DMSMFitMemoryWithout(gSMFitByDesk, closed);
    if (mem != gSMFitByDesk) {
        gSMFitByDesk = [mem mutableCopy];
        for (NSString *d in [gSMFitByDeskOrder copy]) if (!mem[d]) [gSMFitByDeskOrder removeObject:d];
    }
    if (!tiled) DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ closed -- forgotten%@ (no tile of the arrangement)", [names componentsJoinedByString:@", "], when]);
}
// A window back from full screen as a free window (1.8.8, KT's decision c, 19 Nov): it joins as a new one -- App Window Sizes' forget took its place
// before full screen while it was full screen -- at Fill (the app's own Fill, or Fill with New Windows Open at Fill), which Fit to Window leaves out
// (DMSMJoinAttributesOn: our green light's way back, DMSMToggleZoom, or its Dock icon, DMSMAddToStage; 381d: an own size other than Fill is tiled).
// Its tile from before full screen is not coming back: the windows left close it
// up at once, as at its quit (DMSMFitForgetClosed, the same order and plan; Fit's next look lays them out), and its later quit changes nothing more.
// Before, the tile stayed in the arrangement until the window closed: with two tiles the other window kept its half next to the empty one. Aerial,
// Zetsu and MilkyWay4 the same (DMFitFullScreenBackFree). key: the window joining; the tile that stands for it goes (its key, or its app's: as
// DMSMFitLetGo), with the way back into it (as DMSMFitForgetClosed: not brought back).
static void DMSMFitBackFree(NSString *key) {
    if (!DMSMEngine() || !DMFitEnabled() || !key.length || !gSMFitSlots.count) return;
    NSMutableSet<NSString *> *gone = [NSMutableSet set];
    for (NSString *k in gSMFitSlots) if (DMSMKeyCovers(k, key)) [gone addObject:k];
    if (!gone.count) return;
    NSMutableDictionary<NSString *, NSNumber *> *times = [NSMutableDictionary dictionary];   // (the windows left newest first, as at a close)
    for (id al in DMSMRecentStages()) {
        NSDictionary *m = DMSMStageItemsMap(al);
        for (id it in m) { NSString *k = DMSMItemKey(it); if (k.length) times[k] = @(MAX([times[k] longLongValue], (long long)DMSMAttrTimeOr(m[it], 0))); }
    }
    NSArray<NSString *> *left = DMSMFitLeftAfterClose(gSMFitSlots, gone, times);
    gSMFitSlots = left.count ? [MSBDFitPlanKeepingPlaces(left, gSMFitSlots) mutableCopy] : nil;
    gSMFitLookAgain = YES;
    for (NSString *k in gone) [gSMFitWentFull removeObject:k];
    BOOL leftFull = NO;   // (the arrangement it left for full screen: not brought back -- as DMSMFitForgetClosed)
    for (NSString *k in gSMFitSlotsBeforeFull) if ([gone containsObject:k]) { leftFull = YES; break; }
    if (leftFull) gSMFitSlotsBeforeFull = nil;
    DM_FEATURE_MARK("sm-fit-back-free-closes-up");
    NSMutableArray<NSString *> *tiles = [NSMutableArray array];
    for (NSString *k in left) [tiles addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), gSMFitSlots[k]]];
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen as a free window -- its tile is not taken back; %@", DMSMKeyText(key),
           left.count ? [NSString stringWithFormat:@"the %lu window(s) left close up (%@)", (unsigned long)left.count, [tiles componentsJoinedByString:@", "]] : @"no tiled window left"]);
}
// ... or back as a window Fit to Window tiles (1.8.8, the review of G1-G2, finding 1): App Window Sizes' forget took its place before full screen
// while it was full screen and its entry went (Open at Fill off) or is now another own size than Fill (381d), so it joins at Window Size's or its own
// place -- a new window (design 1.6). The tile it left
// is no way back then: the forget kept it only for a quit while full screen, which closes it up (DMSMFitForgetClosed). The tile goes with no
// close-up (the tiled windows keep theirs), and so does what would bring the window back into it: its way back from full screen (gSMFitWentFull,
// which the tick's full-screen line had noted again while it was in front, and the arrangement it left) and the arrangements remembered with it
// (DMSMFitMemoryWithout, as for a window that closed: the same set of windows took the old tiles from there). Fit's next look, or DMSMAddToStage's
// plan for its Dock icon, tiles it as any new window: the first tile, the others keeping their places (FitPlan.h) -- as Aerial, Zetsu and MilkyWay4
// do (DMWindowLayout ends their record, DMCascadeStage joins it as a new window). Before, it took its old tile again: two tiles with Notes on the
// right, the other engines gave Notes the left half and Settings the right one, our Stage Manager engine kept Notes on the right; three, Notes in
// the bottom right quarter here, in the left half there. A window that left no tile (one opened full screen) is not touched: as before.
// key: the window joining (DMSMJoinAttributesOn: full screen, no place of its own, not free).
static void DMSMFitBackAsNew(NSString *key) {
    if (!DMSMEngine() || !DMFitEnabled() || !key.length) return;
    NSMutableSet<NSString *> *gone = [NSMutableSet set];   // (its tile, by its key or its app's: as DMSMFitBackFree)
    for (NSString *k in gSMFitSlots) if (DMSMKeyCovers(k, key)) [gone addObject:k];
    BOOL leftFull = NO;   // (the arrangement it left for full screen: it named the window -- its tile taken meanwhile, say)
    for (NSString *k in gSMFitSlotsBeforeFull) if (DMSMKeyCovers(k, key)) { leftFull = YES; break; }
    if (!gone.count && !leftFull) return;
    NSMutableSet<NSString *> *keys = [gone mutableCopy];
    [keys addObject:key];
    for (NSString *k in [gSMFitWentFull allObjects]) if ([keys containsObject:k] || DMSMKeyCovers(k, key)) [gSMFitWentFull removeObject:k];
    if (leftFull) gSMFitSlotsBeforeFull = nil;
    for (NSString *k in gone) [gSMFitSlots removeObjectForKey:k];
    if (!gSMFitSlots.count) gSMFitSlots = nil;
    NSDictionary *mem = DMSMFitMemoryWithout(gSMFitByDesk, keys);
    if (mem != gSMFitByDesk) {
        gSMFitByDesk = [mem mutableCopy];
        for (NSString *d in [gSMFitByDeskOrder copy]) if (!mem[d]) [gSMFitByDeskOrder removeObject:d];
    }
    DM_FEATURE_MARK("sm-fit-back-new-window");
    NSMutableArray<NSString *> *tiles = [NSMutableArray array];
    for (NSString *k in gSMFitSlots) [tiles addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), gSMFitSlots[k]]];
    [tiles sortUsingSelector:@selector(compare:)];
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen with no place of its own -- a new window, its tile from before is not taken back; %@", DMSMKeyText(key),
           tiles.count ? [NSString stringWithFormat:@"the %lu tiled window(s) keep theirs (%@), it joins them as a new window", (unsigned long)tiles.count, [tiles componentsJoinedByString:@", "]] : @"no tiled window left"]);
}
#if DEBUG
static void DMSMFitDebugState(void) {
    NSString *(^keys)(id<NSFastEnumeration>) = ^NSString *(id<NSFastEnumeration> c) {
        NSMutableArray *a = [NSMutableArray array];
        for (NSString *k in c) [a addObject:DMSMKeyText(k)];
        [a sortUsingSelector:@selector(compare:)];
        return a.count ? [a componentsJoinedByString:@", "] : @"none";
    };
    NSMutableArray *tiles = [NSMutableArray array];
    for (NSString *k in gSMFitSlots) [tiles addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), gSMFitSlots[k]]];
    [tiles sortUsingSelector:@selector(compare:)];
    NSMutableArray *desks = [NSMutableArray array];
    for (NSString *d in gSMFitByDeskOrder) [desks addObject:[NSString stringWithFormat:@"{%@}", keys([d componentsSeparatedByString:@"\n"])]];
    DMLog([NSString stringWithFormat:@"[smfit] Fit %d: tiles %@; regular windows over them %@; No Fit %@; full screen %@ (arrangement left %@); desktops remembered %@; asked before launch %@",
           DMFitEnabled(), tiles.count ? [tiles componentsJoinedByString:@", "] : @"none", keys(gSMFitLoose ?: [NSSet set]), keys(gSMFreeWindows ?: [NSSet set]), keys(gSMFitWentFull ?: [NSSet set]),
           gSMFitSlotsBeforeFull ? keys(gSMFitSlotsBeforeFull.allKeys) : @"none", desks.count ? [desks componentsJoinedByString:@" "] : @"none", keys(gSMFitPending.allKeys ?: @[])]);
}
#endif
// The windows full screen out of sight (1.8.8 G1, KT's decision b, 19 Nov): full screen in a stage of the iPad, not among the windows on screen
// (onScreen: DMSMWindowKeys) -- the desktop's windows came over it in its stage (the Dock, Command-Tab, Bring All to Front), or it is in a stage of
// its own while the desktop is on screen (sent to the background by Home, the desktop tapped in the strip). Such a window has not left its tile:
// it comes back into it, as with Aerial (a window gone full screen leaves the tiles, the others keep theirs, and it takes its tile back on its
// return: DMWatchFitClosures, DMFitRejoinAfterFullScreen). Fit's look keeps the tiles for it as for a minimized window, and keeps its way back
// (DMSMFitTick). Read only.
static NSSet<NSString *> *DMSMFitFullAway(NSSet<NSString *> *onScreen) {
    NSMutableSet<NSString *> *away = [NSMutableSet set];
    for (id al in DMSMRecentStages()) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        NSDictionary *m = DMSMStageItemsMap(al);
        for (id it in m) { NSString *k = DMSMItemKey(it); if (k.length && ![onScreen containsObject:k] && DMSMAttrsFullScreen(m[it])) [away addObject:k]; }
    }
    return away;
}
// The minimized windows of the arrangement, which keep their tiles (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their tiles
// on every engine): in a tile of slots, none of keys (the windows being laid out: on screen, or opening), still in a stage of the iPad's (not
// closed: DMSMFitForgetClosed), and minimized -- its yellow light, Home with Home Minimizes Windows, or Home's way to the background with it off,
// which counts a window so (DMSMIsMinimized) -- with a window of the arrangement among keys. Fit's plan takes them with keys, so a window that
// opens or comes back takes a tile next to theirs and they come back into theirs: the launch's open-in-tile (DMSMAddToStage) and Fit's look
// (DMSMFitTick), as Aerial, Zetsu and MilkyWay4 keep them in gFitGroup (StatusBar.x DMFitKeepsTile). Before, the plan was made for the windows on
// screen only: App Store opened from the Dock with Settings on screen and Clock sent to the background took the pair with Settings, and Clock's
// Dock icon was asked where it goes (A12Z, C15 of p03, Home Minimizes Windows off); Safari back from the Dock with Clock in its tile took the left
// half, Settings' tile went and Settings was asked about (17.5, C14). A window that is only full screen out of sight (G1) is not one: it keeps
// its way back (gSMFitSlotsBeforeFull), as Aerial's full-screen record; nor is one of another desktop or the TV. Sorted, by key. Read only.
// The minimized windows of an arrangement (slots): in a tile of slots, none of keys, still in a stage of the iPad's (not closed) and minimized
// (DMSMIsMinimized). Sorted, by key. Read only. DMSMFitKeptAway below, and the Mac Switcher's move to another desktop (MacSwitcherSM.h
// DMMSWSMMoveFinish: the tiles left close up with them, FitPlan.h's close-up rule -- the H2-H5 review, finding 3) and Stage Manager's own Close
// (DMSMPlacesInClose, the same rule: R2 of p07).
static NSArray<NSString *> *DMSMFitMinimizedIn(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots) {
    NSMutableSet<NSString *> *alive = [NSMutableSet set], *aliveApps = [NSMutableSet set];
    for (id al in DMSMRecentStages()) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) { [alive addObject:k]; [aliveApps addObject:DMSMKeyBundle(k)]; } }
    }
    NSMutableArray<NSString *> *away = [NSMutableArray array];
    for (NSString *k in [slots.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        BOOL shown = NO;
        for (NSString *b in keys) if ([k isEqualToString:b] || DMSMKeyCovers(k, b)) { shown = YES; break; }
        if (shown) continue;
        BOOL there = DMSMKeyIsApp(k) ? [aliveApps containsObject:k] : [alive containsObject:k];
        if (there && DMSMIsMinimized(k)) [away addObject:k];
    }
    return away;
}
static NSArray<NSString *> *DMSMFitKeptAway(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots) {
    BOOL tiled = NO;
    for (NSString *k in keys) if (slots[k]) { tiled = YES; break; }
    if (!tiled) return @[];
    return DMSMFitMinimizedIn(keys, slots);
}
// A window back from full screen into the tile Fit to Window kept for it (1.8.8 H3, the iPad 2's row C14 of p03): its way back is used up -- it is
// full screen's no more (gSMFitWentFull), and the arrangement it left goes unless it names a window still full screen (gSMFitSlotsBeforeFull: that
// window's way back while it is full screen out of sight, G1) -- as the tick's last path ends it for the window it finds back ("its tile again")
// and as the other engines' record ends at the way back (DMFitRejoinAfterFullScreen). Fit's look returns before that path while the other tiles
// are minimized or full screen out of sight (the minimized rule) and with one window on screen (the one-window rule), so a window back in its tile
// there stayed full screen's until the arrangement's other windows were back: the smfit trigger listed it so ("its tile again" came when Settings
// came back from the Dock), App Window Sizes' forget counted its tile for full screen, its next full screen noted no arrangement left, and with
// its tile taken meanwhile (two windows opened over it) its way back went at the next look: asked about as a third window on its return.
// keys: the windows the rule lays out (on screen, not full screen). One with no tile kept (taken while it was away) keeps its way back: it takes
// part with the tile it left when it joins the desktop (G1, the tick's last path). The one-window rule calls it only where it lays the window out
// (at Fill): a window alone in a stage of its own, its tile kept and the arrangement's other windows on another stage, is laid out by nothing
// there (L-7) and keeps its way back for the desktop too (the H-round review, finding 1). Fit's memory only.
static void DMSMFitBackInTile(NSArray<NSString *> *keys) {
    NSMutableArray<NSString *> *back = [NSMutableArray array];
    for (NSString *k in keys) if ([gSMFitWentFull containsObject:k] && gSMFitSlots[k]) [back addObject:k];
    if (!back.count) return;
    DM_FEATURE_MARK("sm-fit-back-in-kept-tile");
    for (NSString *k in back) {
        [gSMFitWentFull removeObject:k];
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen -- its tile again (%@)", DMSMKeyText(k), gSMFitSlots[k]]);
    }
    BOOL named = NO;   // (the arrangement left names a window still full screen: its way back, kept)
    for (NSString *k in gSMFitWentFull) if (gSMFitSlotsBeforeFull[k]) { named = YES; break; }
    if (!named) gSMFitSlotsBeforeFull = nil;
}
MSBD_STAGE_MODULE_SHARED void DMSMFitTick(BOOL force) {
    static NSArray *lastSet = nil;
    static BOOL forceWaiting = NO;
    if (!DMSMEngine() || !DMFitEnabled()) { lastSet = nil; gSMFitAdopt = nil; gSMFitLoose = nil; forceWaiting = NO; return; }
    if (DMSMWorkspaceBusy()) { if (force) forceWaiting = YES; return; }   // (after the transition in flight: DMSMWorkspaceBusy)
    DMSMFitForgetClosed(nil);   // (the windows that closed are forgotten -- also while nothing is laid out below: the Home Screen, a turn, Spotlight)
    if (DMSMTurnSettling()) { if (force) forceWaiting = YES; return; }   // (after the turn in flight: DMSMTurnSettling)
    if (DMSMSpotlightHolds()) { if (force) forceWaiting = YES; return; }   // (not under Spotlight: a request would dismiss it, DMSMSpotlightHolds)
    // (not under iPadOS's App Switcher: a layout request is a transition to the desktop and closes it -- 1.7.1, a window's own card swiped up there
    //  (SMCards.h) left one tiled window, which was made to fill the space at once and the App Switcher went, iPad 2. The desktop is tiled again
    //  once the App Switcher has gone, as it comes back on screen.)
    if (DMSwitcherVisible()) { if (force) forceWaiting = YES; return; }
    if (forceWaiting) { force = YES; forceWaiting = NO; }
    // (a Mac Switcher desktop is coming in: the cards on screen are changing stage under the cover, so the set read now is half of one desktop and
    //  half of the other -- it emptied the arriving desktop's arrangement and asked for a layout of a stage on its way out. Read once it is over.)
    if (gMSWSwitching) return;
    // (the Home Screen in front: no stage is shown -- the most recent one is only kept, hidden. Nothing is read or asked then: the arrangement
    //  stays for when its windows come back, and a layout request for the hidden stage brought it to the front over the Home Screen -- iPad 2,
    //  4 Oct: on the Home Screen a swipe up from the bottom edge, which SpringBoard answers by showing the stage's cards for the gesture, had the
    //  hidden stage tiled again in the default arrangement (its chosen one was dropped when the Home Screen came: no windows on screen) and its
    //  windows came up)
    if (!DMFrontApp()) return;
    {   // (which windows are full screen now: their tiles are kept for their return)
        NSDictionary *fm = DMSMStageItemsMap(DMSMFrontStage());
        for (id it in fm) if (DMSMAttrsFullScreen(fm[it])) {
            NSString *b = DMSMItemKey(it);
            if (!b || [gSMFitWentFull containsObject:b]) continue;
            if (!gSMFitWentFull) gSMFitWentFull = [NSMutableSet set];
            [gSMFitWentFull addObject:b];
            if (gSMFitSlots[b]) gSMFitSlotsBeforeFull = [gSMFitSlots copy];
        }
    }
    if (DMSMFrontIsFullScreen()) { lastSet = nil; return; }
    if (gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue]) return;   // (the side question is up: nothing moves until it is answered)
    // (every window by its own key: two windows of one app are two tiles -- they shared one, M-2)
    NSDictionary *map = DMSMStageItemsMap(DMSMFrontStage());
    NSSet *onScreen = [NSSet setWithArray:DMSMWindowKeys()];
    NSMutableArray *items = [NSMutableArray array];
    for (id it in map) if ([onScreen containsObject:DMSMItemKey(it)] && !DMSMAttrsFullScreen(map[it])) [items addObject:it];
    [items sortUsingComparator:^NSComparisonResult(id a, id b) {
        long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
        return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
    }];
    NSMutableArray<NSString *> *keysNow = [NSMutableArray array];   // (newest first)
    for (id it in items) { NSString *k = DMSMItemKey(it); if (k) [keysNow addObject:k]; }
    {   // (an arrangement or a No Fit chosen before its window existed -- Fit's question before a launch, by app: the app's new window takes it over)
        NSDictionary *adopted = gSMFitSlots.count ? DMSMKeysAdopt(gSMFitSlots, keysNow) : gSMFitSlots;
        if (adopted != gSMFitSlots) { gSMFitSlots = [adopted mutableCopy]; DMLog(@"[sm] Fit to Window: the window asked about before its launch takes its tile"); }
        NSSet *freeNow = gSMFreeWindows.count ? DMSMKeySetAdopt(gSMFreeWindows, keysNow) : gSMFreeWindows;
        if (freeNow != gSMFreeWindows) gSMFreeWindows = [freeNow mutableCopy];
        CFTimeInterval now = CACurrentMediaTime();
        for (NSString *k in [gSMFitPending allKeys]) if (now - [gSMFitPending[k] doubleValue] > 10.0 || (!gSMFitSlots[k] && ![gSMFreeWindows containsObject:k])) [gSMFitPending removeObjectForKey:k];
    }
    NSMutableArray *bundles = [NSMutableArray array];   // (the windows taking part: their keys, newest first)
    for (NSString *k in keysNow) if (![gSMFreeWindows containsObject:k]) [bundles addObject:k];
    for (NSString *k in DMSMFitBackUntiled(gSMFitWentFull, keysNow, bundles)) {   // (back from full screen as a free window: no tile to take -- SMFitPlan.h, 1.8.8 F3)
        [gSMFitWentFull removeObject:k];
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen as a free window -- no tile to take", DMSMKeyText(k)]);
    }
    // (a No Fit window is forgotten once it has closed, DMSMFitForgetClosed -- not while it is only out of sight: minimized, or on another desktop,
    //  it stays No Fit, as with the other engines. It went as soon as it was not on screen, and came back from a minimize tiled, or asked about.)
    // (the screen's shape is part of the set: the iPad turned, the tiles are laid out again -- logic review R1. And how often it turned: turned
    //  and back before Fit could act -- under Spotlight, which it waits for (DMSMSpotlightHolds), or inside one turn's settling -- the shape is the
    //  one Fit saw last, but Stage Manager's own two turns had moved the windows: iPad 2, 29 Oct, four quarters 54 pt in from their tiles, overlapping)
    NSArray *sorted = [bundles sortedArrayUsingSelector:@selector(compare:)];
    NSArray *set = [sorted arrayByAddingObject:[NSString stringWithFormat:@"%@ turn %u", NSStringFromCGSize([UIScreen mainScreen].bounds.size), gSMTurns]];
    if (gSMFitAdopt && !force) {   // (the desktop that came back after a respring: as it is -- above)
        if (CACurrentMediaTime() > gSMFitAdoptUntil) gSMFitAdopt = nil;
        else if ([sorted isEqualToArray:gSMFitAdopt]) {
            gSMFitAdopt = nil;
            if (DMSMFitWindowsInTilesNow(bundles)) {
                lastSet = set;
                // (and which tile each one is in, read from where they sit: the arrangement is known for the next turn. Without it the turn after a
                //  respring tiled them again as a new set, the newest window first -- Settings and Maps swapped sides, SM engine, iPad 2, 24 Oct)
                NSDictionary<NSString *, NSString *> *tiles = DMSMFitTilesFromPlaces(map, items, bundles);
                if (tiles.count == bundles.count) gSMFitSlots = [tiles mutableCopy];
                DMLog([NSString stringWithFormat:@"[sm] Fit to Window: the desktop came back after the respring as it was -- %lu window(s) keep their tiles (%@)", (unsigned long)sorted.count, tiles ? [[tiles.allValues sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "] : @"tiles not read"]);
                return;
            }
            {   // (some sit each in a tile of its own, the others in none: the tiles as they are, the others regular windows over them -- the windows past
                //  four, SMFitPlan.h DMSMFitTakingPart; the other engines' restore keeps its saved tiles and leaves those windows where they are. Before,
                //  the desktop was tiled again as a new set: the newest four, the window over the tiles took one of them, iPad 2, the 1.8.0 parity pass)
                NSArray<NSString *> *inTiles = DMSMFitWindowsSittingInTiles(bundles);
                NSDictionary<NSString *, NSString *> *tiles = inTiles.count >= 2 && inTiles.count <= 4 && inTiles.count < bundles.count && DMSMFitWindowsInTilesNow(inTiles)
                    ? DMSMFitTilesFromPlaces(map, items, inTiles) : nil;
                if (tiles.count == inTiles.count && tiles.count) {
                    DM_FEATURE_MARK("sm-fit-respring-loose");
                    lastSet = set;
                    gSMFitSlots = [tiles mutableCopy];
                    if (!gSMFitLoose) gSMFitLoose = [NSMutableSet set];
                    for (NSString *b in bundles) if (!tiles[b]) [gSMFitLoose addObject:b];
                    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: the desktop came back after the respring as it was -- %lu window(s) keep their tiles (%@), %lu regular window(s) over them stay where they are", (unsigned long)tiles.count, [[tiles.allValues sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "], (unsigned long)(bundles.count - tiles.count)]);
                    return;
                }
            }
            // (laid out for another screen shape -- the iPad turned while SpringBoard restarted: the same tiles, laid out for this screen)
            NSDictionary<NSString *, NSString *> *tiles = DMSMFitTilesFromPlaces(map, items, bundles);
            if (tiles) DMTitleRecordSMPlan(tiles, DMSMFrontStage());   // (Fit to Window's placements: the title bar's frame from before follows them, P4-1)
            if (tiles && DMSMApplyLayoutsIn(tiles, DMSMFrontStage())) {
                DM_FEATURE_MARK("sm-fit-respring-turned");
                gSMFitSlots = [tiles mutableCopy]; lastSet = set;
                DMLog([NSString stringWithFormat:@"[sm] Fit to Window: the desktop came back laid out for another screen shape -- its %lu tile(s) laid out again for this one (%@)", (unsigned long)tiles.count, [[tiles.allValues sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]]);
                return;
            }
            DMLog(@"[sm] Fit to Window: the desktop came back laid out for another screen shape and its tiles could not be read -- tiled again as a new set");
        } else if ([[NSSet setWithArray:sorted] isSubsetOfSet:[NSSet setWithArray:gSMFitAdopt]]) return;   // (its windows still coming up)
        else gSMFitAdopt = nil;   // (another window: Fit as always)
    }
    if (!force && !gSMFitLookAgain && [set isEqualToArray:lastSet ?: @[]]) return;
    gSMFitLookAgain = NO;   // (windows of the arrangement closed out of sight: the ones on screen are laid out again, as the set they were -- DMSMFitForgetClosed)
    NSArray *before = lastSet;
    lastSet = set;
    NSArray<NSString *> *keptAway = @[];   // (1.8.8 H2: the arrangement's minimized windows, in the plan with their tiles -- DMSMFitKeptAway)
    if (!DMTestFlag("/tmp/msb-fitloose-asbuilt")) {   // (debug: as before 1.8.0, every window takes part)
        // The regular windows over the tiles take no part (SMFitPlan.h DMSMFitTakingPart, the other engines' rule): a window that opened while four
        // others took part stays where it is -- also when a tile closes (before 1.8.0 the newest of them took the tile) -- and joins with the next
        // window that opens with room for them. (A window back from full screen counts with the tile it left: it rejoins its arrangement, as with
        // the other engines' DMFitRejoinAfterFullScreen, and pulls no regular window in.)
        NSMutableDictionary<NSString *, NSString *> *slotsForPart = nil;
        for (NSString *b in bundles) if ([gSMFitWentFull containsObject:b] && !gSMFitSlots[b] && gSMFitSlotsBeforeFull[b]) {
            if (!slotsForPart) slotsForPart = gSMFitSlots ? [gSMFitSlots mutableCopy] : [NSMutableDictionary dictionary];
            slotsForPart[b] = gSMFitSlotsBeforeFull[b];
        }
        NSSet<NSString *> *looseNow = nil;
        keptAway = DMSMFitKeptAway(bundles, slotsForPart ?: gSMFitSlots);   // (1.8.8 H2: they count with their tiles, as Aerial's gFitGroup keeps them)
        NSArray<NSString *> *part = DMSMFitTakingPart(keptAway.count ? [bundles arrayByAddingObjectsFromArray:keptAway] : bundles, slotsForPart ?: gSMFitSlots, gSMFitLoose, &looseNow);
        NSMutableArray<NSString *> *newLoose = [NSMutableArray array], *joined = [NSMutableArray array];
        for (NSString *b in bundles) {
            if ([looseNow containsObject:b] && ![gSMFitLoose containsObject:b]) [newLoose addObject:DMSMKeyText(b)];
            if ([gSMFitLoose containsObject:b] && [part containsObject:b]) [joined addObject:DMSMKeyText(b)];
        }
        if (newLoose.count) { DM_FEATURE_MARK("sm-fit-loose"); DMLog([NSString stringWithFormat:@"[sm] Fit to Window: four windows take part already, %@ open%@ as a regular window over the tiles", [newLoose componentsJoinedByString:@", "], newLoose.count == 1 ? @"s" : @""]); }
        if (joined.count) DMLog([NSString stringWithFormat:@"[sm] Fit to Window: a window opened with room for them -- the regular window(s) %@ join the tiles", [joined componentsJoinedByString:@", "]]);
        if (part.count - keptAway.count < bundles.count) DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %lu regular window(s) over the tiles stay where they are", (unsigned long)(bundles.count + keptAway.count - part.count)]);
        gSMFitLoose = looseNow.count ? [looseNow mutableCopy] : nil;
        for (NSString *k in DMSMFitBackUntiled(gSMFitWentFull, bundles, part)) {   // (back from full screen as a regular window over the tiles: no tile to take, as above)
            [gSMFitWentFull removeObject:k];
            DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen as a regular window over the tiles -- no tile to take", DMSMKeyText(k)]);
        }
        bundles = [part mutableCopy];   // (from here on: the windows Fit tiles)
        [bundles removeObjectsInArray:keptAway];   // (... on screen: the minimized ones are in the plan below, not laid out -- 1.8.8 H2)
    }
    // Minimized windows keep their tiles, as with every other engine: DMWatchFitClosures tiles again only for windows that CLOSED, and a minimized
    // window stays in the arrangement and comes back into its own tile (here: DMSMAddToStage's open-in-tile). So while the only windows of the
    // arrangement missing from the screen are minimized ones, the windows on screen keep their tiles (laid out again only for a new screen
    // shape). Before, the windows left were tiled again for the windows on screen -- the one left filled the space, about 0.7 s after the
    // minimize, through Stage Manager's placeholder, and shrank back when the window came back -- where Aerial 5.0 keeps them (iPad 2, 16.7.7,
    // frame-by-frame captures, 24 Oct 2026; the 7 Oct fix below had taken "minimized" for "closed" with the other engines).
    // So too while the windows missing are full screen out of sight (DMSMFitFullAway, 1.8.8 G1): with three tiles, the two on screen were tiled
    // again as a pair, and the window back from full screen was asked about as a third window (KT's decision b, 19 Nov: as Aerial keeps them).
    NSSet<NSString *> *fullAway = DMSMFitFullAway(onScreen);
    if (bundles.count && gSMFitSlots.count > bundles.count) {
        BOOL onlyMinimizedOut = YES;
        for (NSString *b in bundles) if (!gSMFitSlots[b]) { onlyMinimizedOut = NO; break; }   // (a window not in the arrangement: Fit decides as always)
        if (onlyMinimizedOut) {
            NSMutableSet<NSString *> *alive = [NSMutableSet set], *aliveApps = [NSMutableSet set];
            for (id al in DMSMRecentStages()) {
                if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
                for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) { [alive addObject:k]; [aliveApps addObject:DMSMKeyBundle(k)]; } }
            }
            for (NSString *k in gSMFitSlots) {
                BOOL shown = NO;
                for (NSString *b in bundles) if ([k isEqualToString:b] || DMSMKeyCovers(k, b)) { shown = YES; break; }
                if (shown) continue;
                BOOL there = DMSMKeyIsApp(k) ? [aliveApps containsObject:k] : [alive containsObject:k];
                if (!there || !(DMSMIsMinimized(k) || DMSMKeySetHas(fullAway, k))) { onlyMinimizedOut = NO; break; }   // (closed, or somewhere else: the rules below)
            }
        }
        if (onlyMinimizedOut) {
            DM_FEATURE_MARK("sm-fit-minimized-keep-tiles");
            NSMutableDictionary<NSString *, NSString *> *plan = [NSMutableDictionary dictionary];
            for (NSString *b in bundles) plan[b] = gSMFitSlots[b];
            DMSMFitBackInTile(bundles);   // (one of them back from full screen: in its tile again, its way back used here too -- 1.8.8 H3)
            NSUInteger full = 0;   // (of them, full screen out of sight and not minimized: G1)
            for (NSString *k in gSMFitSlots) if (!plan[k] && !DMSMIsMinimized(k) && DMSMKeySetHas(fullAway, k)) full++;
            if (full) DM_FEATURE_MARK("sm-fit-full-away-keep-tiles");
            if (!full) DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %lu minimized window(s) keep their tiles -- the %lu on screen keep theirs", (unsigned long)(gSMFitSlots.count - bundles.count), (unsigned long)bundles.count]);
            else DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %lu window(s) full screen out of sight (%lu minimized besides) keep their tiles for their way back -- the %lu on screen keep theirs",
                        (unsigned long)full, (unsigned long)(gSMFitSlots.count - bundles.count - full), (unsigned long)bundles.count]);
            DMTitleRecordSMPlan(plan, DMSMFrontStage());   // (as above)
            DMSMApplyLayoutsIn(plan, DMSMFrontStage());
            return;
        }
    }
    if (bundles.count < 2) {   // (one window: nothing to tile -- the desktop's arrangement is kept for when its windows are on screen again, L-7)
        // (... unless its arrangement says it fills the space: the one tiled window left when another went to another Mac Switcher desktop, or a
        //  window dragged alone onto a desktop -- MSBDFitPlanKeepingPlaces / DMMSWSMFitJoin; Fit's own rule with every engine, one window fills)
        NSString *one = bundles.firstObject;
        // (... and when the other tiled windows of its arrangement have closed -- in no stage any more -- the one left fills, as a tiled window
        //  closing does with every other engine (DMWatchFitClosures). It kept its half: Stage Manager + Fit, one of two tiled windows closed, iPad 2
        //  7 Oct. A window minimized when another closed drops out of the arrangement then, as there (only the windows taking part are tiled
        //  again); while minimized windows are all that is missing, the tiles stay (above). A window that is only in another stage -- a stage of
        //  its own on screen, a leftover stage -- is not gone: nothing changes then, L-7.)
        if (one && gSMFitSlots[one] && gSMFitSlots.count >= 2) {
            NSMutableSet<NSString *> *alive = [NSMutableSet set], *aliveApps = [NSMutableSet set];
            for (id al in DMSMRecentStages()) {
                if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
                for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) { [alive addObject:k]; [aliveApps addObject:DMSMKeyBundle(k)]; } }
            }
            BOOL othersGone = YES;
            for (NSString *k in gSMFitSlots) {
                if ([k isEqualToString:one]) continue;
                BOOL there = DMSMKeyIsApp(k) ? [aliveApps containsObject:k] : [alive containsObject:k];
                if (there && !DMSMIsMinimized(k)) { othersGone = NO; break; }
            }
            if (othersGone) {
                DMLog([NSString stringWithFormat:@"[sm] Fit to Window: the other tiled window(s) closed or minimized -- %@ is the one left", DMSMKeyText(one)]);
                gSMFitSlots = [MSBDFitPlanKeepingPlaces(@[one], nil) mutableCopy];   // (it fills)
            }
        }
        if (one && gSMFitSlots.count == 1 && [gSMFitSlots[one] isEqualToString:@"fill"]) {
            DMSMFitBackInTile(bundles);   // (the one back from full screen: in its tile again, here only, where it is laid out at Fill -- 1.8.8 H3)
            DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ fills the space (the desktop's only tiled window)", DMSMKeyText(one)]);
            DMTitleRecordSMPlan(@{ one: @"fill" }, DMSMFrontStage());   // (as above: one window at Fill, the frame it had is its way back)
            DMSMApplyLayoutsIn(@{ one: @"fill" }, DMSMFrontStage());
        }
        return;
    }
    // A third window joining two tiles: asked where it goes, as with the other engines (Where should ... go? left / right / No Fit)
    // Back from full screen: its old arrangement again when it covers these windows, and never the third-window question for it
    NSArray<NSString *> *planned = keptAway.count ? [bundles arrayByAddingObjectsFromArray:keptAway] : bundles;   // (with the minimized windows: their tiles kept -- 1.8.8 H2)
    NSString *returning = nil;
    for (NSString *b in bundles) if ([gSMFitWentFull containsObject:b]) returning = b;
    if (returning) {
        [gSMFitWentFull removeObject:returning];
        NSDictionary *old = gSMFitSlotsBeforeFull; gSMFitSlotsBeforeFull = nil;
        if (old.count == planned.count && [[NSSet setWithArray:old.allKeys] isEqualToSet:[NSSet setWithArray:planned]]) gSMFitSlots = [old mutableCopy];
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ back from full screen -- %@", returning, gSMFitSlots.count == planned.count ? @"its tile again" : @"the default arrangement"]);
    }
    // (a window that went full screen and is not on screen: closed, or a window again somewhere else -- but one that left a tile and is full screen
    //  out of sight keeps its way back, as with Aerial: DMSMFitFullAway, 1.8.8 G1. It was dropped as soon as it was not on screen -- a window opened
    //  on the desktop meanwhile, say -- and back on the desktop it was a new window to Fit, asked about as a third window)
    for (NSString *b in [gSMFitWentFull allObjects]) if (![onScreen containsObject:b] && !((gSMFitSlots[b] || gSMFitSlotsBeforeFull[b]) && [fullAway containsObject:b])) [gSMFitWentFull removeObject:b];   // (closed meanwhile)
    if (!returning && bundles.count == 3 && gSMFitSlots.count == 2 && !force) {
        NSString *newB = nil, *leftB = nil, *rightB = nil;
        for (NSString *b in bundles) { NSString *slot = gSMFitSlots[b]; if (!slot) newB = b; else if ([slot isEqualToString:@"left"]) leftB = b; else if ([slot isEqualToString:@"right"]) rightB = b; }
        if (newB && leftB && rightB && ![before containsObject:newB]) {
            DM_FEATURE_MARK("sm-fit-third-window-question");
            DMLog([NSString stringWithFormat:@"[sm] Fit to Window: asking where %@ goes", newB]);
            DMSMBringToFront(newB);   // (opened some other way -- Spotlight, a link: in front while the question is up, not behind the two tiles)
            DMPromptForSideApply(nil, newB, leftB, rightB, ^(NSString *side) {
                if ([side isEqualToString:@"none"]) {   // No Fit: in the middle, left out of Fit to Window; the two tiles stay
                    if (!gSMFreeWindows) gSMFreeWindows = [NSMutableSet set];
                    [gSMFreeWindows addObject:newB];
                    { id st = DMSMFrontStage(); DMTitleRecordSMPlan(@{newB: DMSMNoFitPlace(st)}, st); DMSMApplyPlacesIn(@{newB: DMSMNoFitPlace(st)}, st); }   // (the middle place, or Window Size's window)
                    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ free in the middle (No Fit)", newB]);
                    return;
                }
                if ([side isEqualToString:@"left"]) gSMFitSlots = [@{newB: @"topleft", leftB: @"bottomleft", rightB: @"right"} mutableCopy];
                else if ([side isEqualToString:@"right"]) gSMFitSlots = [@{newB: @"topright", rightB: @"bottomright", leftB: @"left"} mutableCopy];
                else gSMFitSlots = [@{leftB: @"left", rightB: @"right"} mutableCopy];   // (no choice: the default arrangement, each keeping its place -- above)
                DMSMFitTick(YES);
            });
            return;
        }
    }
    // Keep the chosen arrangement while it covers exactly these windows; four tiles all still open keep their places and the windows past them are
    // regular windows over them (the other engines' rule, SMFitPlan.h); otherwise the newest, at most four, are tiled again, each keeping its place
    // and a new one taking the first tile (FitPlan.h, every engine's rule).
    // (another stage on screen in between -- a window of its own, a leftover stage -- had replaced the arrangement: the one remembered for exactly
    //  these windows comes back, SMFitPlan.h DMSMFitSlotsFor, L-7)
    NSDictionary *slotsNow = DMSMFitSlotsFor(gSMFitSlots, gSMFitByDesk, planned);
    if (slotsNow != gSMFitSlots) { gSMFitSlots = [slotsNow mutableCopy]; DMLog(@"[sm] Fit to Window: these windows' arrangement from before"); }
    int how = DMSMFitDefault;
    NSDictionary *plan = DMSMFitPlanDecide(gSMFitSlots, planned, DMDefaultSlotNames(MIN((NSUInteger)4, planned.count)), &how);
    {   // (remembered for these windows: at most 8 desktops' worth)
        NSString *key = DMSMFitDeskKey(planned);
        if (!gSMFitByDesk) gSMFitByDesk = [NSMutableDictionary dictionary];
        if (!gSMFitByDeskOrder) gSMFitByDeskOrder = [NSMutableArray array];
        gSMFitByDesk[key] = how == DMSMFitDefault ? [plan copy] : [gSMFitSlots copy];
        [gSMFitByDeskOrder removeObject:key]; [gSMFitByDeskOrder addObject:key];
        while (gSMFitByDeskOrder.count > 8) { [gSMFitByDesk removeObjectForKey:gSMFitByDeskOrder.firstObject]; [gSMFitByDeskOrder removeObjectAtIndex:0]; }
    }
    if (how == DMSMFitFourKept) {   // (nothing moves: a tile moved by hand stays where it was put, as with the other engines)
        DM_FEATURE_MARK("sm-fit-four-kept");
        NSMutableArray *extra = [NSMutableArray array];
        for (NSString *b in bundles) if (!gSMFitSlots[b]) [extra addObject:b];
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: four windows are already tiled, %@ open%@ as regular window%@ over them", [extra componentsJoinedByString:@", "], extra.count == 1 ? @"s" : @"", extra.count == 1 ? @"" : @"s"]);
        return;
    }
    if (how == DMSMFitDefault) gSMFitSlots = [plan mutableCopy];
    NSUInteger keep = 0;   // (laid out: the windows on screen; the minimized ones keep their tiles for their return -- 1.8.8 H2)
    if (keptAway.count) { NSMutableDictionary *laid = [plan mutableCopy]; [laid removeObjectsForKeys:keptAway]; keep = plan.count - laid.count; plan = laid; }
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %lu windows tiled%@%@", (unsigned long)plan.count, how == DMSMFitKept ? @" (the chosen arrangement)" : @"", keep ? [NSString stringWithFormat:@" -- %lu minimized window(s) keep their tiles", (unsigned long)keep] : @""]);
    DMTitleRecordSMPlan(plan, DMSMFrontStage());   // (as Fit's other placements, P4-1)
    DMSMApplyLayoutsIn(plan, DMSMFrontStage());   // (the iPad's desktop, the one counted above)
}
// Fit to Window switched off (1.7.4 item 4, TurnPlace.h): the tiled windows of the desktop on screen spread back to a normal window size, as with our
// other engines (DMSpreadFitGroup) and as a Mac's windows leave a tiled arrangement -- they stayed tiled. Each window still in its tile: the Medium
// size, from the desktop's top-left corner (the oldest, at the back) to its bottom-right (the newest, in front), in one request; a tile moved by
// hand meanwhile stays where it is. The arrangement is let go (switched on again, Fit tiles the windows as it finds them). Not while something
// moves or covers the stage (the Fit tick's waits); with the Home Screen or a full-screen app in front, once the windows are shown again (a request
// now would bring the hidden stage up) -- for at most a minute.
static void DMSMSpreadFit(int tries) {
    if (!DMSMEngine() || DMFitEnabled()) return;
    BOOL busy = DMSMWorkspaceBusy() || DMSMTurnSettling() || DMSMSpotlightHolds() || DMSwitcherVisible() || gMSWSwitching || !DMFrontApp() || DMSMFrontIsFullScreen()
             || (gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue]);
    if (busy) {
        if (tries < 300) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMSpreadFit(tries + 1); });
        else { gSMFitSlots = nil; DMLog(@"[sm] Fit to Window off: the windows were not shown for a minute -- left as they are"); }
        return;
    }
    NSDictionary<NSString *, NSString *> *slots = [gSMFitSlots copy];
    NSSet<NSString *> *free = [gSMFreeWindows copy];
    gSMFitSlots = nil; gSMFitLoose = nil;   // (let go: as the other engines' group, gFitGroup = nil)
    id stage = DMSMFrontStage();
    NSDictionary *map = DMSMStageItemsMap(stage);
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    NSMutableArray *items = [NSMutableArray array];   // (the tiled windows on screen, still in their own tiles)
    for (id it in map) {
        NSString *k = DMSMItemKey(it), *sk = k ? DMSMKeyLookup(slots, k) : nil;
        if (!sk || DMSMKeySetHas(free, k) || DMSMAttrsFullScreen(map[it]) || !frames[k]) continue;
        NSString *slotNow = DMSMSlotNameForFrameIn(frames[k].CGRectValue, stage);
        if (![slotNow isEqualToString:slots[sk]] && !([slots[sk] isEqualToString:@"fill"] && !slotNow)) continue;   // (moved out of its tile by hand)
        [items addObject:it];
    }
    if (items.count < 2) { DMLog([NSString stringWithFormat:@"[sm] Fit to Window off: %lu window(s) in their tiles -- nothing to spread", (unsigned long)items.count]); return; }
    [items sortUsingComparator:^NSComparisonResult(id a, id b) {   // (oldest first: the back of the stage)
        long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
        return ta < tb ? NSOrderedAscending : (ta > tb ? NSOrderedDescending : NSOrderedSame);
    }];
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForStage(stage, &scr), size = DMSMLayoutFrameIn(@"medium", u, scr);
    if (CGRectIsNull(size) || CGRectIsEmpty(u)) return;
    NSMutableDictionary<NSString *, id> *plan = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < items.count; i++) {
        CGRect f = MSBDSpreadFrame((int)i, (int)items.count, u, size.size);
        NSString *k = DMSMItemKey(items[i]);
        if (k && !CGRectIsNull(f)) plan[k] = [NSValue valueWithCGRect:f];
    }
    DM_FEATURE_MARK("sm-fit-off-spread");
    DMTitleRecordSMPlan(plan, stage);   // (as Fit's other placements, P4-1)
    BOOL ok = DMSMApplyPlacesIn(plan, stage);
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window off: %lu windows back to a normal size, spread apart (%@)", (unsigned long)plan.count, ok ? @"asked" : @"refused"]);
}
MSBD_STAGE_MODULE_SHARED NSString *DMSMRemovingNow(void);   // (below SMLimit.h: the window our own Minimize is taking out, while its transition is due)
MSBD_STAGE_MODULE_SHARED void DMSMPlacesInMinimize(id ctx, NSString *removedId);   // (below SMLimit.h: the windows left keep their own places in that transition)
// An app whose window is on the desktop opened again some other way than its icon -- another tweak's launcher, Spotlight, a link, a notification,
// our menus (LaunchServices), FrontBoard's open service, -[SBUIController activateApplication:...] (16.3.1 read): every one of them is a launch
// SpringBoard builds with that window as the activating entity and no layout roles, and all of them meet here (-[SpringBoard
// launchApplicationWithIdentifier:suspended:] names the app alone in role 1 instead: SMDesktop.h DMSMJoinActivatesWindow). Its window comes to the front, as a Dock
// tap brings it (DMSMAddToStage -> DMSMBringToFront): left as SpringBoard built it, iPadOS 16.3.1 could give two windows one interaction time and
// keep their old order, so the covered window stayed behind (GitHub #10, after 1.7.9.1: the Dock brought it forward, InstaLauncher 2 did not). So
// the launch names the desktop's whole stage, every window in its role with its own time and this one at the newest + 1, frontmost -- the order the
// Dock's tap asks for (DMSMRequestStageOrderAs), here in SpringBoard's own launch: one transition. A window in front already (newer than all the
// others) and a stage a switcher gesture holds are left as SpringBoard built them; a window or role that can't be read leaves the whole launch as it was.
static void DMSMJoinBringsForward(id ctx, id act, id mine, id desk, NSDictionary *map, id identity, BOOL held) {
    NSString *key = DMSMItemKey(mine) ?: @"?";
    long long newest = 0;
    if (DMSMItemInFront(map, mine, &newest)) { DMLog([NSString stringWithFormat:@"[smjoin] %@: already on the desktop, in front", DMSMKeyText(key)]); return; }
    if (held || DMTestFlag("/tmp/msb-sm-launch-asbuilt")) { DMLog([NSString stringWithFormat:@"[smjoin] %@: already on the desktop, behind -- left as SpringBoard built it (%@)", DMSMKeyText(key), held ? @"a switcher gesture holds the stage" : @"debug"]); return; }
    NSMutableArray<NSArray *> *plan = [NSMutableArray array];
    for (id it in map) {
        long long role = 0;
        if (!DMSMStageRoleOfItem(desk, it, &role) || role <= 0) return;
        BOOL me = it == mine || [it isEqual:mine];
        id e = me ? act : DMSMEntityForStageItem(desk, it);   // (the launch's own entity for its window: its activation settings stay with it)
        id a = me ? DMSMAttrWithLastInteractionTime(map[it], newest + 1) : map[it];
        if (!e || !a) return;
        [plan addObject:@[e, @(role), a]];
    }
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *why = nil;
    if (!DMSMPlanValid(toWrite, nil, &why)) { DMSMAPIFail(@"bringing a launched window forward", [NSString stringWithFormat:@"%@: plan refused, context left as it was (%@)", DMSMKeyText(key), why]); return; }
    if (!DMSMWritePlan(ctx, toWrite, act)) { DMLog([NSString stringWithFormat:@"[smjoin] %@: writing the order failed, context emptied again (SpringBoard's own launch)", DMSMKeyText(key)]); return; }
    {   // (the desktop and nothing else, as a launch's join leaves it: the roles of the desktop stage's own windows stay, every other one is emptied)
        NSMutableSet<NSNumber *> *keep = [NSMutableSet set];
        BOOL readAll = YES;
        for (id it in DMSMStageItemsMap(desk)) { long long r = 0; if (DMSMStageRoleOfItem(desk, it, &r)) [keep addObject:@(r)]; else readAll = NO; }
        if (readAll) DMSMCtxClearRolesExcept(ctx, toWrite, keep);
    }
    DM_FEATURE_MARK("sm-launch-brings-forward");
    DMLog([NSString stringWithFormat:@"[smjoin] %@: already on the desktop, behind -- the launch brings it to the front (%lu windows, %lld)", DMSMKeyText(key), (unsigned long)toWrite.count, newest + 1]);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
    if (DMSMAttrsFullScreen(map[mine])) {   // (a full-screen window that comes forward: one full-screen app at a time, as every other arrival -- SMOneFullScreen.h)
        DM_FEATURE_MARK("sm-one-full-screen");
        DMSMDismissOtherFullScreen(desk, key);
    }
#endif
}
// A launch joining the desktop that Fit's question was answered for (DMSMFitAskThen: gSMFitPending; a Spotlight pick, a link): its window in the chosen tile or
// in the middle (No Fit), the other windows in their tiles, one plan -- it opened at a window's default place and moved 2.7 s later, once Maps had started
// (iPad 2, 4 Nov), where the other engines' opens go straight into the tile and SpringBoard's scene has the tile's size from the start. nil: no such
// launch, no choice made (the question's time ran out: Fit's look tiles it), or a place that could not be made.
static NSArray<NSArray *> *DMSMFitPlanInTiles(NSArray<NSArray *> *plan, id act, NSString *key, NSString *bundle, id desk) {
    if (!gSMFitPending[bundle] || !DMFitEnabled() || DMTestFlag("/tmp/msb-sm-openasks-after")) return nil;
    NSMutableDictionary *slots = gSMFitSlots ? [gSMFitSlots mutableCopy] : [NSMutableDictionary dictionary];
    if (slots[bundle] && !slots[key]) { slots[key] = slots[bundle]; [slots removeObjectForKey:bundle]; }
    BOOL isFree = DMSMKeySetHas(gSMFreeWindows, bundle) || DMSMKeySetHas(gSMFreeWindows, key);
    if (!slots[key] && !isFree) return nil;
    NSMutableArray<NSArray *> *out = [NSMutableArray arrayWithCapacity:plan.count];
    for (NSArray *row in plan) {
        NSString *k = row[0] == act ? key : DMSMEntityKey(row[0]);
        NSString *slot = k ? slots[k] : nil;
        id a = row[2];
        if (row[0] == act && isFree) { id place = DMSMNoFitPlace(desk); a = [place isKindOfClass:[NSValue class]] ? DMSMAttrsForFrameIn(a, [(NSValue *)place CGRectValue], desk) : DMSMAttrsForLayoutIn(a, place, desk); }
        else if (slot) a = DMSMAttrsForLayoutIn(a, slot, desk);
        if (!a) return nil;
        [out addObject:@[row[0], row[1], a]];
    }
    DM_FEATURE_MARK("sm-fit-open-request-in-tile");
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ opens straight into %@", DMSMKeyText(key), isFree ? @"the middle (No Fit)" : [NSString stringWithFormat:@"its tile (%@)", slots[key]]]);
    return out;
}
MSBD_STAGE_MODULE_SHARED void DMSMJoinDesktop(id ctx) {
    DM_FEATURE_MARK("sm-join-desktop");
    // (a Guided Access session: SpringBoard's transitions stay as Guided Access has them -- it limits the layout to the session's app, and joining
    //  the desktop's other windows in would bring them back: 1.3.7, audit M-7)
    if (MSBDGuidedAccessActive()) return;
    // Atomic (review S2): the whole rewrite -- every window's entity, role and attributes -- is planned and checked first (DMSMPlanValid), and only
    // then written into Apple's context (DMSMWritePlan, which empties what it wrote if a write fails). Any refusal on the way returns with the
    // context untouched: the launch goes on as Stage Manager's own (a new stage).
    if (DMSMCtxIsOurs(ctx)) return;   // (our own plan, or a request of ours: as we wrote it)
    if (DMTestFlag("/tmp/msb-sm-nojoin")) { DMLog(@"[smjoin] left as SpringBoard built it (debug /tmp/msb-sm-nojoin)"); return; }
    // A background activation -- an app launched or woken without being shown (background refresh, SpringBoard's auto-launch, a VoIP wake, a
    // suspended launch: -[SBWorkspaceApplicationSceneTransitionContext isBackground]) -- is no launch: SpringBoard's layout builder keeps the layout
    // state as it is for these and drops any roles written. The join took them for launches: a minimized window lost its "minimized" mark (the next
    // app opened could bring it back) and the log said "opened as a window" (iPad 2, 4 Oct: Stocks woken every ~8.5 min with the screen off).
    {
        SEL bg = NSSelectorFromString(@"isBackground");
        if ([ctx respondsToSelector:bg] && DMSMSigOK(ctx, bg, DMSMSigBool(), "isBackground") && ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) {
#if DEBUG
            static NSMutableSet *seen; if (!seen) seen = [NSMutableSet set];
            id act0 = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
            NSString *b0 = DMSMIsEntity(act0) ? DMCall(DMCall(act0, @"application"), @"bundleIdentifier") : nil;
            if (b0 && ![seen containsObject:b0]) { [seen addObject:b0]; DMLog([NSString stringWithFormat:@"[smjoin] %@: a background activation (not shown) -- left as SpringBoard built it", b0]); }
#endif
            return;
        }
    }
    // Roles set by SpringBoard itself (the App Switcher's card of a minimized window, Cmd-Tab, Stage Manager's drag and drop, the strip): another
    // stage is being asked for -- it joins the desktop instead of showing alone, where that is what it is (SMDesktop.h, SMDeskJoin.h).
    NSMutableArray<NSArray *> *asked = [NSMutableArray array];
    for (long r = 1; r <= (long)DMSMRoleTop(); r++) {   // (every window role, and 3 / 4 among them: SMRoles.h)
        BOOL readable = NO;
        id e = DMSMCtxEntityForRole(ctx, r, &readable);
        if (!readable) return;   // (refused: DMSMAPIFail said why)
        if (e) [asked addObject:@[@(r), e]];
    }
#if DEBUG
    {   // (which of SpringBoard's paths built this launch, and with what roles: the double-launch check)
        SEL rq = NSSelectorFromString(@"request");
        id req = [ctx respondsToSelector:rq] && DMSMSigOK(ctx, rq, DMSMSigObj(), "request") ? DMCall(ctx, @"request") : nil;
        id label = [req respondsToSelector:NSSelectorFromString(@"eventLabel")] ? DMCall(req, @"eventLabel") : nil;
        SEL srcS = NSSelectorFromString(@"source");
        long long source = [req respondsToSelector:srcS] && DMSMSigOK(req, srcS, DMSMSigTime(), "source") ? ((long long (*)(id, SEL))objc_msgSend)(req, srcS) : -1;
        id act0 = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
        NSMutableArray *rs = [NSMutableArray array];
        for (NSArray *a in asked) { id e = a[1]; NSString *b = DMSMIsEntity(e) ? DMCall(DMCall(e, @"application"), @"bundleIdentifier") : NSStringFromClass([e class]); [rs addObject:[NSString stringWithFormat:@"%@ %@", a[0], b]]; }
        DMLog([NSString stringWithFormat:@"[smctx] activating %@: label %@, source %lld, roles {%@}", DMSMIsEntity(act0) ? DMCall(DMCall(act0, @"application"), @"bundleIdentifier") : (act0 ? NSStringFromClass([act0 class]) : @"none"), [label isKindOfClass:[NSString class]] ? label : @"none", source, [rs componentsJoinedByString:@", "]]);
        // (GitHub #10: what a launch that names no activating window and no role holds instead -- the "requested" entities SpringBoard's own
        //  builders can fill, read-only)
        if (!act0 && !asked.count) {
            NSString *(^nm)(id) = ^NSString *(id e) { return !e ? @"-" : (DMSMIsEntity(e) ? [NSString stringWithFormat:@"%@", DMCall(DMCall(e, @"application"), @"bundleIdentifier")] : NSStringFromClass([e class])); };
            NSMutableArray *req2 = [NSMutableArray array];
            SEL rr = NSSelectorFromString(@"requestedWorkspaceEntityForLayoutRole:");
            if ([ctx respondsToSelector:rr] && DMSMSigOK(ctx, rr, DMSMSigObjLong(), "requestedWorkspaceEntityForLayoutRole:"))
                for (long long r = 1; r <= 9; r++) { id e = ((id (*)(id, SEL, long long))objc_msgSend)(ctx, rr, r); if (e) [req2 addObject:[NSString stringWithFormat:@"%lld %@", r, nm(e)]]; }
            id ra = [ctx respondsToSelector:NSSelectorFromString(@"requestedActivatingWorkspaceEntity")] ? DMCall(ctx, @"requestedActivatingWorkspaceEntity") : nil;
            id attrs = [ctx respondsToSelector:NSSelectorFromString(@"requestedEntityIdentifierToLayoutAttributes")] ? DMCall(ctx, @"requestedEntityIdentifierToLayoutAttributes") : nil;
            id appCtx = [req respondsToSelector:NSSelectorFromString(@"applicationContext")] ? DMCall(req, @"applicationContext") : nil;
            DMLog([NSString stringWithFormat:@"[smctx]   requested roles {%@}, requested activating %@, attributes for %@, request %@ (its context %@)", [req2 componentsJoinedByString:@", "], nm(ra),
                [attrs isKindOfClass:[NSDictionary class]] ? [[(NSDictionary *)attrs allKeys] componentsJoinedByString:@", "] : @"-", NSStringFromClass([req class]), appCtx == ctx ? @"this one" : (appCtx ? @"another" : @"none")]);
        }
    }
#endif
    if (asked.count) { DMSMJoinStageAsked(ctx, asked); return; }
    id act = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
    if (!DMSMIsEntity(act)) return;   // (the Home Screen, nothing -- or not an app's entity)
    NSString *bundle = DMCall(DMCall(act, @"application"), @"bundleIdentifier");
    id identity = DMCall(ctx, @"displayIdentity");
    if (![bundle isKindOfClass:[NSString class]] || !bundle.length) return;
    // (1.8.6, tv-parity-audit rows 24 and 27: a launch on the TV -- its Dock, its App Library -- joins the TV's desktop as the iPad's launches join the
    //  iPad's: Window Size, Open at Fill, Open Apps as Windows, stepping aside. The Mac Switcher's desktops, the App Library's close, the Home Screen
    //  start and Fit to Window's tiles are the iPad's own and stay so.)
    BOOL tv = !DMSMIsMainIdentity(identity);
    if (tv) DM_FEATURE_MARK("sm-join-tv");
    // (1.7.5 item 12: an app opened while the App Library shows -- from our menus, Spotlight, a link; an icon tap closes it itself, DMSMLibraryLaunched
    //  -- closes the App Library too, as anything that opens an app closes Launchpad on a Mac. It stayed over the stage, which SpringBoard brought
    //  forward behind it -- the app in front, nothing of it to see -- until a Home press: A12Z 18.5, Clock opened our menus' way, 1.7.4 R1)
    if (!tv && DMLibraryVisible()) { NSString *b = [bundle copy]; dispatch_async(dispatch_get_main_queue(), ^{ DMSMLibraryLaunched(b); }); }
    // (the window SpringBoard is opening: its scene -- an app's second window is a window of its own, which joins the desktop like any other; it
    //  counted as "already on the desktop" and SpringBoard showed it alone, the desktop's windows put away, M-2)
    NSString *key = DMSMEntityKey(act) ?: bundle;
    DMSMFitForgetClosed(key);   // (the window opening is in no stage yet: a closed window of its key leaves Fit's memory before Fit sees the new one)
    DMSMTurnForgetOpening(key);   // (and its turn records -- its places per shape, its behind-the-Dock mark: 1.8.8 H5)
    if (!tv && DMMSWForMain() && DMMSWSMJoin(ctx, act, key)) return;   // (Mac Switcher with more than one desktop: the current desktop's windows, or the window's own desktop -- MacSwitcherSM.h)
    if (tv && DMMSWSMJoinOn(identity, ctx, act, key)) return;   // (1.8.7: the TV with desktops of its own -- the same, on the TV's desktops)
    BOOL wasMinimized = DMSMIsMinimized(key);   // (a minimized window comes back as that window: DMSMOpensAsWindow; the mark goes once the join is written)
    // The desktop (DMSMDesktopFor): the most recent stage on the iPad with a window that is not minimized, not an app in full screen sent to the
    // background; minimized windows are left out of what joins.
    NSMutableDictionary *map = nil;
    // Nothing on screen -- the launch starts from the Home Screen itself, every window gone (the desktop's last window closed or minimized, a Home
    // SpringBoard made as it builds it, a respring before the desktop came back): there is no desktop to join, the app opens alone. The most
    // recent stage in SpringBoard's history is not the desktop then but an earlier one; taken for it, the launch was "already on the desktop" and
    // left as SpringBoard built it, and SpringBoard shows the app's last stage with every window that shared it (KT 24 Oct, RC3: Sileo from the
    // Dock brought Settings with it -- iPadOS 17 taps go through SpringBoard's own launch, DMSMHookIconTap17). The App Switcher (opened from the
    // desktop) and a start that can't be read keep the most recent stage.
    long long prevEnv = 0; id prevStage = nil;
    BOOL fromHome = !tv && DMSMHomeStateOf(DMSMHomePrevState(ctx), &prevEnv, &prevStage) && prevEnv == 1;
    id desk = fromHome ? nil : DMSMDesktopFor(tv ? nil : DMSMStageShownBefore(ctx), [NSSet setWithObject:key], &map, tv ? identity : nil);
    if (fromHome) DM_FEATURE_MARK("sm-launch-from-home-alone");
    BOOL held = DMSMGestureHoldsStage(desk);   // (a switcher gesture holds the desktop's stage: joining it now would make SpringBoard drop it -- SMGestureHold.h; below)
    NSMutableArray *plan = [NSMutableArray array];   // [entity, role, attrs], the launching app last
    NSString *what = nil;
    NSMutableArray<NSString *> *leftOut = [NSMutableArray array];   // (a 5th app's oldest window; Mac Switcher on: minimized and said, DMMSWSMLeftOut)
    id dismissFullIn = nil;   // (full screen launch: the stage whose previous full-screen app then leaves -- only once the plan is written)
    if (!map.count) {
        // An empty desktop: the app opens as Open Apps as Windows says, never at whatever Stage Manager remembered -- as a WINDOW (its own last window
        // size, else the default window; 1.1.0: an app once in full screen, like Safari, came back full screen from then on), or FULL SCREEN, as from
        // the Home Screen while a stage is on record (DMSMOpenFullScreenStage, which needs a window to copy and so never covered this case): a window
        // Stage Manager remembered from the other orientation came back 379 x 921 pt in the 649 pt landscape desktop, 200 pt past the screen's bottom
        // edge, its resize corners out of reach (iPad 2, 1.3.2 logic test)
        BOOL windowed = DMSMOpensAsWindow(key, DMWindowedLaunchOn(), wasMinimized);
        id attrs = DMSMJoinAttributesOn(key, nil, windowed, 0, nil, tv ? identity : nil);
        if (!attrs) { DMLog([NSString stringWithFormat:@"[smjoin] %@: no desktop to join (a new stage, Stage Manager's own size)", bundle]); return; }
        [plan addObject:@[act, @1, attrs]];
        what = [NSString stringWithFormat:@"[smjoin] %@: a new desktop%@%@, opened %@", bundle, tv ? @" on the TV" : @"", fromHome ? @" (nothing on screen)" : @"", windowed ? @"as a window" : @"full screen (apps do not open as windows)"];
    } else {
        BOOL appThere = NO;
        for (id it in map) {   // (already on the desktop -- that very window, or the app when windows are told apart by app: Stage Manager brings it forward)
            NSString *k = DMSMItemKey(it);
            if (DMSMKeyCovers(key, k) || DMSMKeyCovers(k, key)) { DMSMJoinBringsForward(ctx, act, it, desk, map, identity, held); return; }   // (to the front, as a Dock tap brings it)
            if ([DMSMItemBundle(it) isEqualToString:bundle]) appThere = YES;
        }
        if (appThere) DM_FEATURE_MARK("sm-second-window-joins");   // (another window of an app on the desktop: it joins, M-2)
        BOOL windowed = DMSMOpensAsWindow(key, DMWindowedLaunchOn(), wasMinimized);
        NSArray *items = [map.allKeys sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {   // (newest first)
            long long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
            return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
        }];
        NSUInteger keep = DMSMWindowCap() - 1;   // (room for the app: a stage holds one window per window role, SMRoles.h -- 7 on 16.7.7)
        for (NSUInteger i = keep; i < items.count; i++) { NSString *lk = DMSMItemKey(items[i]); if (lk) [leftOut addObject:lk]; }   // (each by its key; Mac Switcher on: minimized and said, DMMSWSMLeftOut)
        if (items.count > keep) items = [items subarrayWithRange:NSMakeRange(0, keep)];   // (the desktop full: its oldest window is left out)
        id front = items.firstObject;
        long long newest = 0;
        if (!DMSMAttrLastInteractionTime(map[front], &newest)) return;
        id attrs = DMSMJoinAttributes(key, map[front], windowed, (long)newest, desk);
        if (!attrs) return;
        NSSet<NSNumber *> *allowed = DMSMNewWindowRoles();
        NSMutableSet *used = [NSMutableSet set];
        NSMutableArray *kept = [NSMutableArray array];
        for (id it in items) {
            NSString *ib = DMSMItemBundle(it);
            if (ib.length && MSBDWebAppEngineBlocksOpenSilent(ib)) continue;   // (372: do not re-launch a blocked web app when another app joins)
            long long role = 0;
            if (!DMSMStageRoleOfItem(desk, it, &role)) return;
            if (role == 4 || ![allowed containsObject:@(role)]) role = 0;   // (the centre role, or one we never give: a side role below)
            id e = DMSMEntityForStageItem(desk, it);   // (each window's own scene: two windows of one app were named as one, twice)
            if (!e) return;
            [kept addObject:@[e, @(role), map[it]]];
            if (role > 0) [used addObject:@(role)];
        }
        long (^freeRole)(void) = ^long { return (long)DMSMFirstFreeRole(used); };
        for (NSArray *k in kept) {
            long role = [k[1] longValue] ?: freeRole();
            if (!role) return;
            [plan addObject:@[k[0], @(role), k[2]]];
        }
        long mine = freeRole();
        if (!mine) return;
        [plan addObject:@[act, @(mine), attrs]];
        dismissFullIn = windowed ? nil : desk;
        if (kept.count >= 4) DM_FEATURE_MARK("sm-windows-beyond-four");
        what = [NSString stringWithFormat:@"[smengine] %@ joins the desktop (role %ld, %lu window(s) kept%@)%@", DMSMKeyText(key), mine, (unsigned long)kept.count, map.count > keep ? @", the oldest left out" : @"", windowed ? @"" : @" full screen"];
    }
    {   // (Fit's question answered before this launch: straight into its tile, the others to theirs in the same transition, as from the Dock)
        NSArray<NSArray *> *inTiles = tv ? nil : DMSMFitPlanInTiles(plan, act, key, bundle, desk);
        if (inTiles) plan = [inTiles mutableCopy];
    }
    // (every window of the plan inside the desktop as it is now -- the desktop's own windows too: a stage left while the iPad turned kept the other
    //  shape's sizes, SMFit.h)
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *why = nil;
    if (!DMSMPlanValid(toWrite, DMSMNewWindowRoles(), &why)) { DMSMAPIFail(@"joining the desktop", [NSString stringWithFormat:@"%@: plan refused, context left as it was (%@)", bundle, why]); return; }
    // The desktop's stage held by a switcher gesture: SpringBoard's launch stays as built (the app shows alone for that moment), and the same
    // join is asked for as one stage once the gesture's transaction is over -- as SpringBoard's own stage requests are (DMSMJoinStageAsked). It
    // was dropped, and the app's minimized mark had gone before (1.4.5 logic test F3).
    if (held) {
        NSArray<NSArray *> *planC = [toWrite copy];
        NSArray<NSString *> *leftOutC = [leftOut copy];
        NSString *keyC = [key copy], *whatC = [what copy];
        id actC = act, identityC = identity, dismissC = dismissFullIn;
        DMLog([NSString stringWithFormat:@"[smjoin] %@: opened while a switcher gesture holds the desktop's stage -- it joins the desktop right after the gesture", DMSMKeyText(key)]);
        DMSMAfterGestureOnce(@"the launch join", ^{
            if (!DMSMRequestPlan(identityC, DMSMIsMainIdentity(identityC), @"MSBDJoinAfterGesture", planC, DMSMNewWindowRoles(), actC, YES)) { DMLog(@"[smjoin] after the gesture: the join could not be asked for -- left as it is"); return; }
            DMSMSetMinimized(keyC, NO);   // (opened again: no longer a minimized window)
            if (dismissC) DMSMDismissOtherFullScreen(dismissC, keyC);
            if (leftOutC.count) { DMSMMarkLeftOut(leftOutC, @"a launch on a full desktop"); DMMSWSMLeftOut(leftOutC, nil); }
            DMLog([NSString stringWithFormat:@"%@ (after the switcher gesture)", whatC]);
        });
        DM_FEATURE_MARK("sm-launch-join-after-gesture");
        return;
    }
#if DEBUG
    gSMSimulateWriteFail = DMTestFlag("/tmp/msb-sm-simulate-writefail") ? (int)toWrite.count - 1 : -1;   // (debug: the last write throws -- the roll-back)
#endif
    BOOL ok = DMSMWritePlan(ctx, toWrite, act);
#if DEBUG
    gSMSimulateWriteFail = -1;
#endif
    // (only the plan's windows and the desktop's: every other window role emptied -- left unset, SpringBoard keeps the launched app's last stage
    //  in them, and its old partners came along with it. The roles of the desktop stage's own windows stay as they are, whichever the plan names.)
    if (ok) {
        NSMutableSet<NSNumber *> *keepRoles = [NSMutableSet set];
        NSDictionary *deskItems = desk ? DMSMStageItemsMap(desk) : nil;
        BOOL readAll = YES;   // (a role that can't be read: nothing emptied, as before)
        for (id it in deskItems) { long long r = 0; if (DMSMStageRoleOfItem(desk, it, &r)) [keepRoles addObject:@(r)]; else readAll = NO; }
        if (readAll) DMSMCtxClearRolesExcept(ctx, toWrite, keepRoles);
    }
    if (ok) DMSMSetMinimized(key, NO);   // (opened again: no longer a minimized window -- only once the join is written, F3)
    if (ok && dismissFullIn) DMSMDismissOtherFullScreen(dismissFullIn, key);
    if (ok && leftOut.count) { DMSMMarkLeftOut(leftOut, @"a launch on a full desktop"); DMMSWSMLeftOut(leftOut, nil); }
    DMLog(ok ? what : [NSString stringWithFormat:@"[smjoin] %@: writing the plan failed, context emptied again (a new stage)", bundle]);
}
// A window closing with others left -- Stage Manager's own Close, a transition naming the windows that stay in their roles and the one going in its
// removal list -- gives the windows that stay their places in that same transition:
//  - with Fit to Window, when every one of them is a Fit tile and the one going was too: their new tiles (FitPlan.h, as on every engine: one fills,
//    the others keep their places and grow into the closed tile; the arrangement's minimized windows keep theirs, 1.8.8 H2). Asked afterwards, Fit's re-tile waited for the Close's transaction and the window
//    left stayed half wide for over a second before growing (iPadOS 17, frame-by-frame captures, 24 Oct); Fit's next look finds the tiles in place.
//  - otherwise: each its own attributes, as it is. Left to SpringBoard, 17.5.1 handed the window left the CLOSED window's size (fstrace: Settings
//    546 x 717 came out of Clock's Close at Clock's 972 x 877 and was pushed to the left edge; Fit off, KT's setting).
MSBD_STAGE_MODULE_SHARED void DMSMPlacesInClose(id ctx) {
    if (!DMSMEngine() || DMSMCtxIsOurs(ctx)) return;
    SEL rem = NSSelectorFromString(@"entitiesWithRemovalContexts");
    id removals = [ctx respondsToSelector:rem] && DMSMSigOK(ctx, rem, DMSMSigObj(), "entitiesWithRemovalContexts") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rem) : nil;
    if (![removals isKindOfClass:[NSArray class]] || ![removals count]) return;
    id stage = DMSMStageShownBefore(ctx);
    if (!stage || !DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage))) return;
    BOOL goingTiled = NO;
    NSMutableArray<NSString *> *going = [NSMutableArray array];   // (the windows the Close takes away: none of them keeps a tile below)
    for (id e in removals) { NSString *k = DMSMIsEntity(e) ? DMSMEntityKey(e) : nil; if (k) [going addObject:k]; if (k && gSMFitSlots[k]) goingTiled = YES; }
    BOOL fit = DMFitEnabled() && goingTiled && gSMFitSlots.count;
    NSMutableArray<NSArray *> *stay = [NSMutableArray array];   // @[entity, key, attrs, time, over the tiles]
    NSUInteger tiledStay = 0;
    for (long r = 1; r <= (long)DMSMRoleTop(); r++) {
        BOOL readable = NO;
        id e = DMSMCtxEntityForRole(ctx, r, &readable);
        if (!readable) return;
        if (!DMSMIsEntity(e)) continue;
        NSString *k = DMSMEntityKey(e);
        id attrs = nil;
        id item = k ? DMSMItemFor(stage, k, &attrs) : nil;
        if (!item || !attrs) return;   // (a window not in the stage on screen: SpringBoard's as built)
        // (a regular window over the tiles -- one past four, a No Fit one -- keeps its own place while the tiles close up, as at Fit's look:
        //  SMFitPlan.h DMSMFitTakingPart; with one there the tiles closed up only at Fit's next look, a second later)
        BOOL over = !gSMFitSlots[k] && !DMSMAttrsFullScreen(attrs) && (DMSMKeySetHas(gSMFitLoose, k) || DMSMKeySetHas(gSMFreeWindows, k));
        if (!over && (!gSMFitSlots[k] || DMSMAttrsFullScreen(attrs) || DMSMKeySetHas(gSMFreeWindows, k))) fit = NO;   // (not all of them Fit's tiles: each keeps its own place)
        if (!over) tiledStay++;
        [stay addObject:@[e, k, attrs, @(DMSMAttrTimeOr(attrs, 0)), @(over)]];
    }
    if (!stay.count || !DMSMCtxCanWrite(ctx)) return;
    if (tiledStay > 4 || !tiledStay) fit = NO;
    NSDictionary *plan = nil;
    NSArray<NSString *> *keptMin = @[];   // (the arrangement's minimized windows: in the plan with their tiles, not laid out -- in no role of the Close)
    if (fit) {
        [stay sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { long long ta = [a[3] longLongValue], tb = [b[3] longLongValue]; return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame); }];
        NSMutableArray<NSString *> *keys = [NSMutableArray array];
        for (NSArray *w in stay) if (![w[4] boolValue]) [keys addObject:w[1]];
        // (1.8.8 H2, KT's decision A: minimized tiled windows keep their tiles on every engine. The arrangement's minimized windows close the tile up
        //  with the windows on screen and come back into theirs, unless exactly one window is left on screen, which fills alone (O1) -- FitPlan.h's
        //  close-up rule, as the other engines' close-ups (DMFitLeftAtCloseUp), the Mac Switcher's move (DMMSWSMMoveFinish) and Fit's look after a
        //  close (DMSMFitForgetClosed). A window the Close takes away is none of them. Before, the plan had the windows on screen only and replaced
        //  the arrangement: four tiles, Clock minimized, App Store closed, and Clock's tile went before Fit's next look, so its Dock icon asked where
        //  it goes, where Zetsu kept it -- iPad 2, p07 row R2: the H2-H5 review's fix 2, meant for every engine)
        if (MSBDFitMinimizedStayAtCloseUp(keys.count)) keptMin = DMSMFitMinimizedIn([keys arrayByAddingObjectsFromArray:going], gSMFitSlots);
        [keys addObjectsFromArray:keptMin];
        plan = MSBDFitPlanKeepingPlaces(keys, gSMFitSlots);   // (the window used last took the left half: a swap, iPad 2, 3 Nov)
    }
    NSMutableArray<NSArray *> *writes = [NSMutableArray array];
    for (NSArray *w in stay) {
        id a = w[2];
        if (plan && ![w[4] boolValue]) { a = plan[w[1]] ? DMSMAttrsForLayoutIn(w[2], plan[w[1]], stage) : nil; if (!a) { plan = nil; a = w[2]; } }
        [writes addObject:@[w[0], a]];
    }
    if (!plan) { [writes removeAllObjects]; for (NSArray *w in stay) [writes addObject:@[w[0], w[2]]]; }   // (a tile could not be made: all as they are)
    SEL setA = NSSelectorFromString(@"setRequestedLayoutAttributes:forEntity:");
    if (![ctx respondsToSelector:setA]) return;
    @try { for (NSArray *w in writes) ((void (*)(id, SEL, id, id))objc_msgSend)(ctx, setA, w[1], w[0]); }
    @catch (NSException *x) { DMSMAPIFail(@"the windows' places in a Close", x.reason ?: @"exception"); return; }
    if (plan) {
        // (each a placement of ours, as Fit's others: the frame a window has now is its title bar's way back. Taken here, while the cards still
        //  stand in their old tiles -- Fit's next look finds the window left at Fill already and keeps none, so a double tap on its title bar
        //  filled it once more and nothing moved: KT, iPadOS 18.5, 25 Dec. The minimized windows are not laid out here: none for them)
        NSMutableDictionary *placed = [plan mutableCopy];
        [placed removeObjectsForKeys:keptMin];
        // (the frames are read from the stage that is worked on, which is the TV's while a TV window is in front: here from the iPad's when it closes there)
        BOOL iPads = [stage isEqual:DMSMIPadStageShown()];
        if (iPads) gSMIPadDesktopScope++;
        DMTitleRecordSMPlan(placed, stage);
        if (iPads) gSMIPadDesktopScope--;
        gSMFitSlots = [plan mutableCopy];
        DM_FEATURE_MARK("sm-fit-in-close");
        NSMutableArray<NSString *> *laid = [NSMutableArray array], *kept = [NSMutableArray array];
        for (NSString *k in plan) { if ([keptMin containsObject:k]) [kept addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), plan[k]]]; else [laid addObject:plan[k]]; }
        if (kept.count) DM_FEATURE_MARK("sm-fit-in-close-keeps-minimized");
        DMLog([NSString stringWithFormat:@"[sm] Fit to Window: a tiled window closes -- %lu window(s) left take their tiles in the same transition (%@)%@%@", (unsigned long)tiledStay, [laid componentsJoinedByString:@", "],
               stay.count > tiledStay ? [NSString stringWithFormat:@", %lu regular window(s) over them keep their places", (unsigned long)(stay.count - tiledStay)] : @"",
               kept.count ? [NSString stringWithFormat:@" -- %lu minimized window(s) keep their tiles (%@)", (unsigned long)kept.count, [kept componentsJoinedByString:@", "]] : @""]);
    } else {
        DM_FEATURE_MARK("sm-close-keeps-places");
        DMLog([NSString stringWithFormat:@"[sm] a window closes -- %lu window(s) left keep their own places and sizes", (unsigned long)stay.count]);
    }
}
MSBD_STAGE_MODULE_SHARED BOOL gSMInIconTap = NO;   // (an icon tap being handled: -_handleTap called from inside iPadOS 17's -_handleTapWithModifierFlags: is not handled twice)
// An app opened from an icon while the App Library shows -- one of its own icons or one in the Dock over it -- closes the App Library, as Launchpad
// on a Mac closes when an app is opened from it. The other engines' launches close it in DMWindowedLaunch / DMSurfaceWindowForApp
// (DMDismissLibraryForWindow); the Stage Manager engine's taps never go there (no third-party engine: DMWindowedLaunch says no), so the App
// Library stayed up, the new window faded away behind it with the rest (gWindowsHiddenForLibrary) -- the app looked as if it had not opened
// (KT, 26 Oct). Called once SpringBoard has the launch (or our own request for it), so the App Library's own close and the windows' return
// (DMLibTrans) run with it.
MSBD_STAGE_MODULE_SHARED void DMSMLibraryLaunched(NSString *bundle) {
    if (!DMSMEngine() || !DMLibraryVisible()) return;
    DM_FEATURE_MARK("sm-library-launch-closes");
    DMDismissLibraryForWindow(bundle);
}
MSBD_STAGE_MODULE_SHARED void DMSMLogIconTap(NSString *bundle, UIView *icon, NSString *how) {
#if DEBUG
    if (!DMSMEngine()) return;   // (the stages before and after an icon tap: the double-launch check)
    DMLog([NSString stringWithFormat:@"[smtap] icon tap on %@ (%@, in %@; front app %@)", bundle, how, NSStringFromClass([icon.window class]), [DMFrontApp() bundleIdentifier] ?: @"none"]);
    DMSMDebugWindows();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLog(@"[smtap] 1.5 s after the tap:"); DMSMDebugWindows(); });
#endif
}
// ---- several windows at once: the Window menu's Fit to Window and Swap rows, with Stage Manager as the engine ----------------------------------------
MSBD_STAGE_MODULE_SHARED NSString *DMSMRemovingNow(void) { return gSMRemovingId && CACurrentMediaTime() - gSMRemovingAt < 2.0 ? gSMRemovingId : nil; }
// Our Minimize (Stage Manager's own Minimise underneath): the windows left keep their own sizes and places in the transition that takes the window
// out. Left to SpringBoard, 17.5.1 handed the window left the minimized window's size (smwins, 24 Oct: Settings 0.45 x 0.5 of the screen came out
// of Clock's Minimise at Clock's 0.949 x 0.642, pushed to the left edge -- Fit off, KT's setting; with Fit on its re-tile hid it). The same as a
// Close (DMSMPlacesInClose), here for the windows Stage Manager names "as they were".
MSBD_STAGE_MODULE_SHARED void DMSMPlacesInMinimize(id ctx, NSString *removedId) {
    if (!removedId || !DMSMEngine() || DMSMCtxIsOurs(ctx)) return;
    id stage = DMSMStageShownBefore(ctx);
    if (!stage || !DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage))) return;
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (map.count < 2) return;
    NSMutableArray<NSArray *> *writes = [NSMutableArray array];
    BOOL found = NO;
    for (id it in map) {
        id u = DMCall(it, @"uniqueIdentifier");
        if ([u isEqual:removedId]) { found = YES; continue; }
        id e = DMSMEntityForStageItem(stage, it), a = map[it];
        if (!e || !a || DMSMAttrsFullScreen(a)) return;   // (unreadable, or a full-screen window: SpringBoard's as built)
        [writes addObject:@[e, a]];
    }
    if (!found || !writes.count || !DMSMCtxCanWrite(ctx)) return;
    SEL setA = NSSelectorFromString(@"setRequestedLayoutAttributes:forEntity:");
    if (![ctx respondsToSelector:setA]) return;
    @try { for (NSArray *w in writes) ((void (*)(id, SEL, id, id))objc_msgSend)(ctx, setA, w[1], w[0]); }
    @catch (NSException *x) { DMSMAPIFail(@"the windows' places in a Minimize", x.reason ?: @"exception"); return; }
    DM_FEATURE_MARK("sm-minimize-keeps-places");
    DMLog([NSString stringWithFormat:@"[sm] minimize -- %lu window(s) left keep their own places and sizes", (unsigned long)writes.count]);
}
// The start (SMHome.h, once the Home Screen can be reached after a respring): windows placed for another answer of Automatically Hide and Show the Dock
// than the one taken now -- switched while SpringBoard was not running: the crash guard's step at a start turns it off -- follow the room as it is, as at
// a change in Settings (DMDockChangedRelayout): each window into the layout it was in (the notes from before the respring: none were taken meanwhile,
// DMSMTurnNote), any other kept out of the Dock, the stages not on screen too. Once Stage Manager has finished bringing the desktop back. Regression
// 1.8.4 F2 (A12Z, 18.5): a Fill window kept the freed room's height under the Dock the guard had brought back. Then the answer they are placed for
// is written with the notes.
static void DMDockRoomAfterStartSMTry(int tries);
MSBD_STAGE_MODULE_SHARED void DMDockRoomAfterStartSM(void) {   // (once)
    static BOOL asked = NO;
    if (asked) return;
    asked = YES;
    DMDockRoomAfterStartSMTry(0);
}
static void DMDockRoomAfterStartSMTry(int tries) {
    if (!DMSMEngine()) return;   // (another engine's restore has the room: review H1)
    (void)DMSMTurnLayouts();     // (the room saved with the notes is read with them, before it is compared: review M1)
    int at = MSBDRoomAtStart(gDMWindowsRoomPending, DMDockRoomNow());
    // (the Dock part's answer not known yet, or Stage Manager still bringing the desktop back -- a request now could be undone by it: again shortly)
    if (tries < 30 && (at == MSBDRoomUnknown || (at == MSBDRoomChanged && (DMSMWorkspaceBusy() || DMSwitcherVisible())))) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDockRoomAfterStartSMTry(tries + 1); });
        return;
    }
    if (at == MSBDRoomUnknown) return;   // (the Dock part never answered: the room stays pending, and is written as it was saved -- M1)
    BOOL changed = at == MSBDRoomChanged;
    int was = gDMWindowsRoomPending;
    NSDictionary<NSString *, NSString *> *layouts = [DMSMRoomWaitMerged(DMSMTurnLayouts()) copy];   // (with the windows placed since the start: item 8)
    DMSMRoomWaitLift();   // (placed for the answer taken now from here on; the notes are taken again)
    if (changed) {
        DM_FEATURE_MARK("dock-room-changed-at-start");
        DMLog([NSString stringWithFormat:@"[autohide] the windows were placed with the Dock %@, it %@ now (switched while SpringBoard was not running): they follow the room as it is, layouts %@",
               was ? @"hiding itself" : @"shown", was ? @"shows" : @"hides itself", layouts]);
        gSMIPadDesktopScope++;   // (the iPad's room: its own stage's windows, 1.8.7)
        if (layouts.count) DMSMApplyLayouts(layouts); else DMDockAutoHideSMPass();
        DMDockPositionMoved(layouts);
        gSMIPadDesktopScope--;
    }
    DMSMStateWrite();   // (also where none was saved yet: the first start of this version)
}
// ---- several windows at once: the Window menu's Fit to Window and Swap rows, with Stage Manager as the engine ----------------------------------------
// 1.7.2 item 9 (DMRefitTopWanted): Stage Manager keeps every window's place itself, across a respring, so a window placed with the 24 pt bar's top
// still had it. Once, a moment after the start's desktop is back (SMHome.h gSMRestoreDone) and with nothing else going on: each window of the iPad's
// stages at the old top goes under the bar (DMSMAttrsRefitTop) -- the stage on screen asked for again window by window, as a move asks for it
// (DMSMSetWindowGeometry's way), every other stage in the switcher's model only, as a turn fits them (DMSMFitHiddenStages).
// (Apple's -appLayoutByModifyingLayoutAttributes:forItem: changes the stage in place and hands the same object back -- 16.7.7 and 17.5.1, as
//  DMSMFitHiddenStages has it; a new object would be put in its place. b12 asked for the windows on screen only when a NEW stage came back: the
//  switcher's model had the new place, the window on screen kept the old one until something laid it out.)
// SpringBoard writes its stages to disk (SBRecentAppLayouts, the App Switcher's list) when that list changes and when it quits normally -- not
// when a window's place in a stage changes in place, which is what the re-fit does (and a move or request of ours). Until then the re-fit lived in
// memory only, already marked done: a SpringBoard that ended abruptly meanwhile (a crash, a kill) came back with the old place for good (17.5: a
// test's kill -9 16 min after b12's re-fit, nothing written in between; iPad 2: -_persistSoon wrote nothing in 25 s, -_persistSynchronously at
// once; a normal respring wrote the place in memory). So once the requests are over the stages are written as they are now (SpringBoard's own
// call, type-checked), and only then is the re-fit marked done.
static void DMSMSaveStages(void) {
    id recents = DMCall(DMSMSwitcherModel(), @"_recentAppLayoutsController");
    if (!DMMSWHasMethod(recents ? object_getClass(recents) : Nil, @"_persistSynchronously", @"v@:")) { DMLog(@"[menubar] Stage Manager's stages: no -_persistSynchronously here -- written by SpringBoard when its list next changes"); return; }
    @try { ((void (*)(id, SEL))objc_msgSend)(recents, NSSelectorFromString(@"_persistSynchronously")); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[menubar] Stage Manager's stages NOT written: %@", e.reason]); return; }
    DMLog(@"[menubar] Stage Manager's stages written (the re-fitted places last past the next start)");
}
// 163-SM (the update after 1.8.9.9): a window's place changed in place -- our title bar's drop and every request of ours (DMSMSetWindowGeometry,
// DMSMApplyPlacesMarkedIn), Stage Manager's own drag and resize (DMSMGTBegin / DMSMGTDidComplete) -- lived in SpringBoard's memory only, as the re-fit's
// did before DMSMSaveStages: a SpringBoard that ended without its restart manager (a killall / SIGTERM, a crash, Safe Mode, jetsam) brought the window
// back where it was last written (17.5.1, 193b). So once the change has settled the stages are written with that same call, ONE write for a run of
// changes: SMSaveSoon.h says when (1.5 s after the last change and the last switcher gesture's end; not while a gesture runs; locked or the screen off:
// as the user is back; our Stage Manager engine only). One look queued at a time; it reads the newest change when it runs. Hold MSBD_SM_SAVE_ON_MOVE.
static CFTimeInterval gSMSaveChangedAt;   // (the last change not written yet; 0: none)
static int gSMSaveChanges;                // (the changes since the last write)
static NSString *gSMSaveWhy;              // (the last change's kind: the log line)
static BOOL gSMSaveLookQueued, gSMSaveBackWatch, gSMSaveToldWait;
static void DMSMSaveSoonLook(void);
static void DMSMSaveSoonAfter(double s) {
    if (gSMSaveLookQueued) return;
    gSMSaveLookQueued = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(s * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gSMSaveLookQueued = NO; DMSMSaveSoonLook(); });
}
static void DMSMSaveSoonLook(void) {
    if (gSMSaveChangedAt <= 0) return;
    double wait = 0.0;
    MSBDSMSaveStep step = MSBDSMSaveDecide(MSBD_SM_SAVE_ON_MOVE, DMSMEngine(), DMSMGestureLive(), DMScreenOnAndUnlocked(), !gDMScreenOff, CACurrentMediaTime(), gSMSaveChangedAt, gSMGestureEndedAt, &wait);
    if (step == MSBDSMSaveWait) { DMSMSaveSoonAfter(wait); return; }
    if (step == MSBDSMSaveGestureEnd) {
        if (!gSMSaveToldWait) { gSMSaveToldWait = YES; DMLog(@"[smsave] a switcher gesture has run 30 s: the stages are written after its end"); }
        return;   // (DMSMSaveStagesLook, at that gesture's end)
    }
    if (step == MSBDSMSaveWhenBack) {
        if (!gSMSaveBackWatch) {   // (registered once: each post only looks when a change is pending -- nothing runs while the screen is off)
            static int tokLock = 0, tokBlank = 0;
            gSMSaveBackWatch = YES;
            notify_register_dispatch("com.apple.springboard.lockstate", &tokLock, dispatch_get_main_queue(), ^(int t) { (void)t; if (gSMSaveChangedAt > 0) DMSMSaveSoonAfter(0.4); });
            notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &tokBlank, dispatch_get_main_queue(), ^(int t) { (void)t; if (gSMSaveChangedAt > 0) DMSMSaveSoonAfter(0.4); });
        }
        if (!gSMSaveToldWait) { gSMSaveToldWait = YES; DMLog([NSString stringWithFormat:@"[smsave] %d change(s) in place, the last %@: locked or the screen off -- written as the user is back", gSMSaveChanges, gSMSaveWhy]); }
        if (wait > 0) DMSMSaveSoonAfter(wait);
        return;
    }
    int n = gSMSaveChanges; NSString *why = gSMSaveWhy;
    gSMSaveChangedAt = 0; gSMSaveChanges = 0; gSMSaveWhy = nil; gSMSaveToldWait = NO;
    if (step != MSBDSMSaveNow) { DMLog([NSString stringWithFormat:@"[smsave] %d change(s) in place not written: Stage Manager is no longer our engine", n]); return; }
    CFTimeInterval t0 = CACurrentMediaTime();
    DMSMSaveStages();
    DM_FEATURE_MARK("sm-save-on-move");
    DMLog([NSString stringWithFormat:@"[smsave] %d change(s) in place, the last %@: SpringBoard's stages written in %.1f ms", n, why, (CACurrentMediaTime() - t0) * 1000.0]);
}
MSBD_STAGE_MODULE_SHARED void DMSMSaveStagesSoon(NSString *why) {
    if (!MSBD_SM_SAVE_ON_MOVE || !DMSMEngine()) return;   // (hold 0: as 1.8.9.9; another engine: nothing of ours in SpringBoard's stages)
    gSMSaveChangedAt = CACurrentMediaTime(); gSMSaveChanges++; gSMSaveWhy = why;
    DMSMSaveSoonAfter(MSBD_SM_SAVE_QUIET);
}
MSBD_STAGE_MODULE_SHARED void DMSMSaveStagesLook(void) { if (gSMSaveChangedAt > 0) DMSMSaveSoonAfter(0.0); }
// Menu Bar Size (1.7.3): the same once for a bar of another height -- the bar the stages were last fitted under is kept (pref stagesMenuBar, in
// points; not there: placed before 1.7.3, under the Small bar), and a start under a bar of another height re-fits them (DMSMAttrsRefitTop, `sized`).
static double DMSMStagesBar(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("stagesMenuBar"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double d = NAN;
    if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d); CFRelease(v); }
    return d > 0.0 ? d : NAN;
}
// The stages were placed under a bar of another height and are not re-fitted yet (DMSMRefitOldTopTick notes the bar once they are: then no more): a
// window handed to Stage Manager meanwhile is re-fitted on the way (DMSMAttrsFitScreen). Only once the bar is known; placedTop: the old bar's top.
static BOOL DMSMSizeRefitPending(double *placedTop) {
    if (!(gDMMenuBarH > 0)) return NO;
    double placed = DMSMStagesBar();
    if (!MSBDMenuBarRefitWanted(placed, gDMMenuBarH, gDMBarSize)) return NO;
    if (placedTop) *placedTop = isfinite(placed) ? MSBDMenuBarTopLimit(placed) : NAN;
    return YES;
}
static void DMSMNoteStagesBar(void) {   // (the stages are fitted under this bar now)
    if (!(gDMMenuBarH > 0)) return;
    double was = DMSMStagesBar(), h = gDMMenuBarH;
    if (isfinite(was) && fabs(was - h) < 0.25) return;
    CFNumberRef n = CFNumberCreate(NULL, kCFNumberDoubleType, &h);
    CFPreferencesSetValue(CFSTR("stagesMenuBar"), n, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(n);
    DMLog([NSString stringWithFormat:@"[barsize] Stage Manager's stages are fitted under the %.0f pt bar (was %@)", h, isfinite(was) ? [NSString stringWithFormat:@"%.0f", was] : @"not noted"]);
}
MSBD_STAGE_MODULE_SHARED void DMSMRefitOldTopTick(void) {
    static BOOL done = NO, again = NO; static CFTimeInterval readyAt = 0;
    static int sized = -1; static double placedTop = NAN;   // (Menu Bar Size: decided once the bar is known)
#if DEBUG
    if (gDMRefitTopAgain) { gDMRefitTopAgain = NO; done = NO; again = YES; readyAt = 0; DMLog(@"[menubar] (test) the windows' re-fit once more"); }
#endif
    if (done || !DMSMEngine() || !gSMRestoreDone) return;
    if (sized < 0 && gDMMenuBarH > 0) {
        double placed = DMSMStagesBar();
        sized = MSBDMenuBarRefitWanted(placed, gDMMenuBarH, gDMBarSize);
        placedTop = isfinite(placed) ? MSBDMenuBarTopLimit(placed) : NAN;
        if (sized) DMLog([NSString stringWithFormat:@"[barsize] Stage Manager's stages were placed under the %@ bar, the bar is %.0f pt now: re-fitted under it",
                          isfinite(placed) ? [NSString stringWithFormat:@"%.0f pt", placed] : @"Small", gDMMenuBarH]);
    }
    BOOL old24 = again || DMRefitTopWanted(2);
    if (!old24 && sized != 1) { if (gDMMenuBarH > 0) { done = YES; DMSMNoteStagesBar(); } return; }
    CFTimeInterval now = CACurrentMediaTime();
    if (readyAt <= 0) { readyAt = now + 3.0; return; }   // (the start's own request settles first)
    if (now < readyAt || gDMScreenOff || DMSMHomeUILocked() || DMCoverSheetShown() || gOverlay || gMSWSwitching || DMSwitcherVisible() || DMSMWorkspaceBusy() || DMSMSpotlightHolds()) return;
    NSArray *recent = DMSMRecentStages();
    if (!recent) return;   // (not readable yet)
    id front = !DMSwitcherVisible() ? DMSMIPadStageShown() : nil;
    int hidden = 0; NSMutableArray<NSArray *> *shown = [NSMutableArray array];
    for (id al in [recent copy]) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        NSDictionary *m = DMSMStageItemsMap(al);
        BOOL onScreen = front && [al isEqual:front];
        id st = al; BOOL changed = NO;
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            id a = DMSMAttrsRefitTop(m[it], k, old24, sized == 1, placedTop);
            if (!a) continue;
            if (onScreen) { [shown addObject:@[it, a]]; continue; }
            id ns = DMSMStageWithAttrs(st, a, it);
            if (ns) { st = ns; changed = YES; hidden++; }
        }
        if (changed && st != al) DMSMReplaceStage(al, st);   // (the same object: changed in place, nothing to replace)
    }
    if (shown.count) {
        id st = front; BOOL made = NO;
        for (NSArray *w in shown) { id ns = DMSMStageWithAttrs(st, w[1], w[0]); if (ns) { st = ns; made = YES; } }
        BOOL inModel = made && (st == front || DMSMReplaceStage(front, st));
        int asked = 0;
        if (inModel) for (NSArray *w in shown) asked += DMSMRequestWindow(DMSMItemKey(w[0]), w[1], -1) ? 1 : 0;
        DMLog([NSString stringWithFormat:@"[menubar] the stage on screen: %@, %d of %lu window(s) asked for again", inModel ? (st == front ? @"changed in place" : @"replaced") : (made ? @"NOT replaced" : @"NO stage with the new places"), asked, (unsigned long)shown.count]);
    }
    done = YES; again = NO;
    DM_FEATURE_MARK("menubar-refit-old-top");
    DMLog([NSString stringWithFormat:@"[menubar] Stage Manager: %lu window(s) on screen and %d in other stages re-fitted under the bar", (unsigned long)shown.count, hidden]);
    if (!shown.count && !hidden) { DMRefitTopDone(2); DMSMNoteStagesBar(); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMSaveStages(); DMRefitTopDone(2); DMSMNoteStagesBar(); });   // (the requests' transitions over)
}
// 1.8.8.4 (engine parity, item 5): our Stage Manager engine's windows at the top when the menu bar starts or stops hiding itself (the setting, a pointer
// attached or detached), as Aerial's, Zetsu's and MilkyWay4's (DMAutoHideRetopAll) -- one rule, BarAutoHide.h MSBDBarAHRetop: a window at the bar's line
// goes up to the screen's top edge, a full-height one growing; taken back, one in the bar's room goes under the bar, a full-height one shrinking. The
// iPad's stage on screen, as theirs is the current desktop's windows: at the switch, then once a second while auto-hide is active (a respring's restore,
// a stage brought back: another desktop's windows are caught as it comes back, as theirs), in one request (DMSMApplyPlacesMarkedIn, each window kept the
// user's: its behind-the-Dock mark, 17+'s placed-by-user), at most 4 moves per window and mode. Taken back, each window is also fitted as every request
// of ours fits it (DMSMAttrsFitScreen): Stage Manager's own pass may have moved it down whole first (its stage area is under the bar from the switch
// on), a full-height one then 24 pt past the Dock's line and no longer in the bar's room. Fit to Window's tiles are Fit's own (laid out again at the
// switch, DMAutoHideTick). Not while a transition, a turn, the App Switcher, a desktop switch, Spotlight, a drag, a window growing from the Dock, the
// Lock Screen, our menus or the start's restore are in flight: a switch waits on the 0.1 s tick, which runs on while one waits (DMAutoHideRefreshTimer).
static CGRect DMAutoHideSMWindowFrame(id attrs, NSString *key, CGSize scr, BOOL onScreen) {   // (the whole window by its attributes, as DMSMAttrsRefitTop measures it)
    if (!DMSMIsAttrs(attrs) || DMSMAttrsFullScreen(attrs) || scr.width < 1.0 || scr.height < 1.0) return CGRectNull;
    DMSMAttributedSize sz; CGPoint c;
    if (!DMSMAttrAttributedSize(attrs, &sz) || !DMSMAttrCenter(attrs, &c) || !isfinite(c.x) || !isfinite(c.y)) return CGRectNull;
    CGSize pts = DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, scr);
    if ((pts.width <= 0 || pts.height <= 0) && onScreen && key) {   // (a size Stage Manager works out itself: its card's, on screen)
        UIView *card = DMSMCardFor(key);
        if (card.window && !DMSMCardIsFullSize(card)) pts = card.bounds.size;
    }
    if (!(pts.width > 0) || !(pts.height > 0)) return CGRectNull;
    return CGRectMake(c.x * scr.width - pts.width / 2.0, c.y * scr.height - pts.height / 2.0 - kSMBarH, pts.width, pts.height + kSMBarH);
}
// A window of the stage `m` where the rule would move one while the bar's room is given (at the bar's line), not left alone after its 4 tries: the once-
// a-second pass reads no more of SpringBoard than the stage without one (review of 1.8.8.4: it read the desktop -- whose Dock is measured from the Dock
// window's views, DMUsableArea -- and Fill every second while the bar hid itself, with nothing to move).
static BOOL DMAutoHideSMAnyAtLine(NSDictionary *m) {
    CGSize scr = [UIScreen mainScreen].bounds.size; CGFloat bar = DMMenuBarHeight();
    for (id it in m) {
        NSString *k = DMSMItemKey(it);
        if (!k.length || [gSMRetopTries[k] intValue] >= 4) continue;
        CGRect was = DMAutoHideSMWindowFrame(m[it], k, scr, YES);
        double y = was.origin.y, h = was.size.height;   // (no bottom: whether it moves at all, not how tall it ends)
        if (!CGRectIsNull(was) && MSBDBarAHRetop(&y, &h, NAN, bar, YES, NO)) return YES;
    }
    return NO;
}
static CFTimeInterval gSMRetopAt = 0;
static void DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged) {
    static BOOL atHome = NO;   // (a switch waiting at the Home Screen: looked at once a second, not on every tick)
    if (modeChanged) { gSMRetopTries = nil; gSMRetopPending = layout ? 1 : 0; atHome = NO; }
    if (gSMRetopPending < 0 && !(layout && active)) return;   // (nothing to do: auto-hide not active and no switch waiting -- nothing at rest)
    if (!DMSMFree()) { gSMRetopPending = -1; return; }
    CFTimeInterval now = CACurrentMediaTime();
    BOOL atSwitch = gSMRetopPending >= 0;
    if ((!atSwitch || atHome) && now - gSMRetopAt < 1.0) return;
    if (gDMScreenOff || !gSMRestoreDone || DMSMHomeUILocked() || DMCoverSheetShown() || gOverlay || gSMGrowing.count || DMSMWorkspaceBusy() || DMSMTurnSettling()
        || DMSMGestureLive() || DMSwitcherVisible() || gMSWSwitching || DMSMSpotlightHolds() || now < gSMDragUntil) return;   // (the next tick)
    gSMRetopAt = now;
    BOOL give = atSwitch ? gSMRetopPending == 1 : YES;
    gSMRetopPending = -1;
    id shown = DMSMIPadStageShown();   // (the Home Screen: none -- a switch waits for the stage to be shown again)
    atHome = !shown && atSwitch;
    if (!shown) { if (atSwitch) gSMRetopPending = give ? 1 : 0; return; }
    if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(shown))) return;   // (a TV's: its bar's room is kept)
    NSDictionary *m = DMSMStageItemsMap(shown);
    if (!atSwitch && !DMAutoHideSMAnyAtLine(m)) return;   // (once a second: nothing at the bar's line, nothing more read)
    CGSize scr = CGSizeZero;
    CGRect u = DMSMUsableAreaForIdentity(nil, &scr);
    if (scr.width < 1.0 || scr.height < 1.0 || CGRectIsEmpty(u) || CGRectIsNull(u)) return;
    CGRect fill = DMSMLayoutFrameIn(@"fill", u, scr);   // (where a full-height window ends: Fill's bottom, as the other engines read it)
    CGFloat bottom = CGRectIsNull(fill) || CGRectIsEmpty(fill) ? CGRectGetMaxY(u) : CGRectGetMaxY(fill), bar = DMMenuBarHeight();
    BOOL tiled = DMFitEnabled() && gSMFitSlots.count >= 2;
    NSMutableDictionary<NSString *, NSValue *> *places = [NSMutableDictionary dictionary];
    for (id it in m) {
        NSString *k = DMSMItemKey(it);
        if (!k.length || (tiled && DMSMKeyLookup(gSMFitSlots, k))) continue;   // (a Fit tile: Fit's own)
        int tries = [gSMRetopTries[k] intValue];
        if (tries >= 4) continue;   // (Stage Manager keeps putting it back: left alone)
        CGRect was = DMAutoHideSMWindowFrame(m[it], k, scr, YES);
        if (CGRectIsNull(was)) continue;
        double y = was.origin.y, h = was.size.height;
        BOOL moved = MSBDBarAHRetop(&y, &h, bottom, bar, give, NO);
        CGRect f = moved ? CGRectMake(was.origin.x, y, was.size.width, h) : was;
        if (moved) DMSMPastEdgeMoved(was, f, scr);   // (let go past an edge: it stays there, at its new top)
        if (!give) {   // (taken back: as our requests fit it, whatever Stage Manager's own pass did first)
            id a = moved ? DMSMAttrsForFrameIn(m[it], f, shown) : m[it];
            id fa = a ? DMSMAttrsFitScreen(a, nil, DMSMKeySetHas(gSMBehindDock, k), DMSMKeyText(k)) : nil;
            CGRect g = fa ? DMAutoHideSMWindowFrame(fa, k, scr, YES) : CGRectNull;
            if (!CGRectIsNull(g)) f = g;
        }
        if (fabs(f.origin.x - was.origin.x) < 0.5 && fabs(f.origin.y - was.origin.y) < 0.5 && fabs(f.size.width - was.size.width) < 0.5 && fabs(f.size.height - was.size.height) < 0.5) continue;
        if (!gSMRetopTries) gSMRetopTries = [NSMutableDictionary dictionary];
        gSMRetopTries[k] = @(tries + 1);
        DMTitleRecordFollowDesktopSM(k, was, f);
        places[k] = [NSValue valueWithCGRect:f];
    }
    if (!places.count) return;
    BOOL asked = DMSMApplyPlacesMarkedIn(places, shown, [NSSet setWithArray:places.allKeys]);
    DM_FEATURE_MARK("sm-autohide-retop");
    NSMutableArray *names = [NSMutableArray array]; for (NSString *k in places) [names addObject:DMSMKeyText(k)];
    DMLog([NSString stringWithFormat:@"[autohide] Stage Manager: %lu window(s) %@%@ (%@)", (unsigned long)places.count, give ? @"up to the top edge" : @"back under the bar",
        asked ? @"" : @" NOT asked for", [names componentsJoinedByString:@", "]]);
}
// ===== end Stage Manager module body =====
MSBD_INTERNAL void MSBDStage_DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged) { DMAutoHideSMRetop(layout, active, modeChanged); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMNewWindowsFillFor(id identity) { return DMNewWindowsFillFor(identity); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMAppSizeForgetPlace(NSString *bundle) { DMSMAppSizeForgetPlace(bundle); }
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout) { return DMSMApplyLayouts(keyToLayout); }
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage) { return DMSMApplyLayoutsIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage) { return DMSMApplyPlacesIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser) { return DMSMApplyPlacesMarkedIn(bundleToLayout, stage, placedByUser); }
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL CGRect MSBDStage_DMSMWindowFrameOfAttrs(id attrs, CGSize scr) { return DMSMWindowFrameOfAttrs(attrs, scr); }
MSBD_INTERNAL void MSBDStage_DMSMBarsSettleSoon(NSString *why) { DMSMBarsSettleSoon(why); }
MSBD_INTERNAL void MSBDStage_DMSMDismissOtherFullScreen(id stage, NSString *keep) { DMSMDismissOtherFullScreen(stage, keep); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMFitDebugState(void) { DMSMFitDebugState(); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMPreZoomHas(NSString *key) { return DMSMPreZoomHas(key); }
MSBD_INTERNAL void MSBDStage_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places) { DMSMFitHiddenStages(onScreen, layouts, places); }
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMFitMinimizedIn(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots) { return DMSMFitMinimizedIn(keys, slots); }
MSBD_INTERNAL void MSBDStage_DMSMFitTick(BOOL force) { DMSMFitTick(force); }
MSBD_INTERNAL BOOL MSBDStage_DMSMFrontIsFullScreen(void) { return DMSMFrontIsFullScreen(); }
MSBD_INTERNAL id MSBDStage_DMSMFrontStage(void) { return DMSMFrontStage(); }
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenBundle(void) { return DMSMFullScreenBundle(); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenKey(void) { return DMSMFullScreenKey(); }
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenKeyIn(id stage) { return DMSMFullScreenKeyIn(stage); }
MSBD_INTERNAL void MSBDStage_DMSMSeenLook(BOOL now) { DMSMSeenLook(now); }
MSBD_INTERNAL void MSBDStage_DMSMClosedLook(NSString *app) { DMSMClosedLook(app); }
MSBD_INTERNAL void MSBDStage_DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why) { DMSMClosedPlaceForgetApp(bundle, why); }
MSBD_INTERNAL id MSBDStage_DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage) { return DMSMJoinAttributes(key, frontAttrs, windowed, newest, stage); }
MSBD_INTERNAL id MSBDStage_DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity) { return DMSMJoinAttributesOn(key, frontAttrs, windowed, newest, stage, identity); }
MSBD_INTERNAL CGRect MSBDStage_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen) { return DMSMLayoutFrameIn(name, u, screen); }
MSBD_INTERNAL CGFloat MSBDStage_DMSMMinWindowWidth(CGSize screen) { return DMSMMinWindowWidth(screen); }
MSBD_INTERNAL NSSet<NSNumber *> * MSBDStage_DMSMNewWindowRoles(void) { return DMSMNewWindowRoles(); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> * MSBDStage_DMSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDStage_DMSMOpeningFrameIn(NSString *bundle, CGRect u, CGSize scr, id identity, BOOL *atFill) { return DMSMOpeningFrameIn(bundle, u, scr, identity, atFill); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMOpensAtOwnSize(NSString *key) { return DMSMOpensAtOwnSize(key); }
#endif
MSBD_INTERNAL NSArray<NSArray *> * MSBDStage_DMSMPlanFitted(id identity, NSArray<NSArray *> *plan) { return DMSMPlanFitted(identity, plan); }
MSBD_INTERNAL long MSBDStage_DMSMPolicyOf(id attrs) { return DMSMPolicyOf(attrs); }
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestOnWhole(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity) { return DMSMRequestOnWhole(identity, label, plan, allowed, frontEntity); }
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates) { return DMSMRequestStageOrderAs(stage, timeByItem, frontItem, activates); }
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestWindow(NSString *key, id attrs, long policy) { return DMSMRequestWindow(key, attrs, policy); }
MSBD_INTERNAL BOOL MSBDStage_DMSMSetFullScreenInStage(NSString *key, BOOL front) { return DMSMSetFullScreenInStage(key, front); }
MSBD_INTERNAL BOOL MSBDStage_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size) { return DMSMSetWindowGeometry(key, center, size); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSlotNameForFrameIn(CGRect f, id stage) { return DMSMSlotNameForFrameIn(f, stage); }
MSBD_INTERNAL void MSBDStage_DMSMSpreadFit(int tries) { DMSMSpreadFit(tries); }
MSBD_INTERNAL BOOL MSBDStage_DMSMToggleZoom(NSString *key) { return DMSMToggleZoom(key); }
MSBD_INTERNAL BOOL MSBDStage_DMSMTurnSettling(void) { return DMSMTurnSettling(); }
MSBD_INTERNAL CGRect MSBDStage_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) { return DMSMUsableAreaForIdentity(identity, screenOut); }
MSBD_INTERNAL CGRect MSBDStage_DMSMUsableAreaForStage(id stage, CGSize *screenOut) { return DMSMUsableAreaForStage(stage, screenOut); }
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowsBehindFullScreen(void) { return DMSMWindowsBehindFullScreen(); }
MSBD_INTERNAL void MSBDStage_DMSMWindowsForward(BOOL forward) { DMSMWindowsForward(forward); }
MSBD_INTERNAL id MSBDStage_DMSMWorkingStage(void) { return DMSMWorkingStage(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMWorkspaceBusy(void) { return DMSMWorkspaceBusy(); }
#if DEBUG
MSBD_INTERNAL int MSBDStage_DMWindowSizeChoiceFor(id identity) { return DMWindowSizeChoiceFor(identity); }
#endif
#if DEBUG
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * __strong *MSBDStage_gSMFitSlotsBeforeFull_ref(void) { return &gSMFitSlotsBeforeFull; }
#endif
#if DEBUG
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStage_gSMFitWentFull_ref(void) { return &gSMFitWentFull; }
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, id> * __strong *MSBDStage_gSMPreZoom_ref(void) { return &gSMPreZoom; }
#endif
