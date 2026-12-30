// FEATURE: mac-switcher, recent-strip
// MSBDMacSwitcher.m -- the Mac Switcher module of MacStatusBarCore (Wave 1 M13): the Mac Switcher (Mission Control and desktops, from
// MacSwitcher.h), the App Switcher cards of the engines' windows (WindowCards.h), the recent windows strip (RecentStrip.h), the Home button's
// double press (MacSwitcherButton.h) and the Mac Switcher's Stage Manager desktops (MacSwitcherSM.h): moved here unchanged from those headers,
// which StatusBar.x included. Linked into MacStatusBarCore.dylib (statusbar/Makefile); no %ctor: StatusBar.x's %ctor calls in as before.
// What it uses from the rest of the core comes through MSBDMacSwitcherCore.h; what the core uses from it, through MSBDMacSwitcher.h.
#define MSBD_MSW_MODULE_TU 1
#import <mach-o/loader.h>
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <spawn.h>
#import <unistd.h>
#import <sys/time.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include <ptrauth.h>
#import <mach/mach.h>
#import <pthread.h>
#import <sys/resource.h>
#import <sys/stat.h>
#import <notify.h>
#import <CoreText/CoreText.h>
#include <mach/mach_time.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
// (as in StatusBar.x: in a release build the test machinery is compiled out, and helpers only it used are left out of the binary)
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "SMWindowKey.h"   // (the window-key helpers the rule headers include: the core calls the ones the module does not)
#include "SMOneFullScreen.h"   // (1.8.9.6: one full-screen window per stage -- Mac test tools/test-smonefull.sh)
#pragma clang diagnostic pop
#import "MSBDCoreInternal.h"
#import "MSBDMacSwitcherCore.h"
#import "MSBDMacSwitcher.h"
#include "../common/StateWriter.h"
#include "../common/IconThemeIDs.h"
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)

// ---- the forward declarations StatusBar.x gave this code before it was included (moved with it) ----
@class DMMSWRecTarget, DMMSWSlideDelegate, DMMSWSlotHolder, DMMSWTarget, DMMSWTile, DMRStripCard, DMRStripDrag, DMRStripPress, DMRStripTarget, DMWinCardBar;
static BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);
static void DMMSWForgetApp(NSString *bundleID);
static void DMMSWKeptMadeFullScreen(NSString *b, BOOL full);
static BOOL gMSWOpen;
static void DMMSWNewStage(UIView *stage, NSString *bundleID);
static BOOL gMSWSwitching;
static BOOL gMSWOn;
static void DMMSWTick(void);
static void DMMSWScreenOff(void);
static void DMMSWOpen(NSString *why);
static BOOL DMMSWShowAppSwitcher(void);
static BOOL DMMSWStockOnce(void);
static void DMMSWSMApply(void);
static void DMMSWSMSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void));
static BOOL DMMSWSMRedirect(NSInteger side, CGFloat v, NSString *why);
static BOOL DMMSWSMCanTake(void);
static void DMMSWSMTaken(void);
static void DMMSWSMTakenLift(NSInteger k, CGFloat v);
static NSUInteger DMMSWSMAimPlace(void);
static UIView *DMMSWSMDeskPicture(NSInteger did, CGRect b);
static void DMMSWSMRecordFirst(void);
static void DMMSWSMMerged(NSUInteger into);
static BOOL DMMSWSMAlive(NSMutableSet<NSString *> *keys, NSMutableSet<NSString *> *apps);
static NSUInteger DMMSWSMStagesNow(NSMutableArray<NSArray<NSString *> *> *stages);
static NSArray *DMMSWSMCollect(UIView *root);
static UIView *DMMSWSMComposedDesktop(NSInteger did, CGRect b);
static BOOL DMMSWSMJoin(id ctx, id act, NSString *key);
static BOOL DMMSWSMElsewhere(NSString *key);
static BOOL DMMSWSMJoinOn(id identity, id ctx, id act, NSString *key);
static BOOL DMMSWSMElsewhereFor(id identity, NSString *key);
static id DMMSWSMShownOn(id identity);
static BOOL DMMSWSMAskedLeaveOn(id identity, NSArray<NSString *> *keys);
static BOOL DMMSWSMTVDesktops(id identity);
static NSArray<NSArray *> *DMMSWSMDeskWindows(NSInteger did);
static BOOL DMMSWForMain(void);
static void DMMSWOpenOn(UIScreen *s, NSString *why);
static BOOL DMMSWShowAppSwitcherOn(UIScreen *s);
static BOOL DMMSWAppSwitcherAvailableOn(UIScreen *s);
static void DMMSWSMLeftOut(NSArray<NSString *> *keys, NSString *desk);
static BOOL DMMSWSMDeskFull(NSInteger did);
static BOOL DMMSWSMDropRefused(NSInteger did);
static UIView *DMMSWSMCardPicture(UIView *card, CGRect *onScreen);
static void DMMSWSMMoveRecord(NSString *key, NSInteger toId);
static void DMMSWSMMoveFinish(NSString *key, NSInteger toId);
static void DMMSWHomeTick(void);
static void DMMSWHookHomeButton(void);
#if DEBUG
static BOOL DMMSWSMTrigger(NSString *cmd);
#endif
static BOOL DMMSWAppSwitcherAvailable(void);
static void DMWinCardsTick(void);
static BOOL DMRStripTickNeeded(void);
static void DMRStripTick(void);
static CGRect DMRStripFlightRect(UIView *window, BOOL *faded);
static double DMRStripFlightDelay(UIView *window);
static void DMRStripWillMinimize(UIView *stage);
static void DMRStripLanded(UIView *window);
static BOOL DMMSWLaunchSwitches(NSString *bundleID);
static BOOL DMMSWWindowElsewhere(NSString *bundleID);
static BOOL DMMSWQuietTransition(NSString *open, NSString *why);
static void DMMSWDockMovedRecords(void);
static NSDictionary *DMRStripSavedEntry(UIView *st);
static void DMRStripRestoreEntry(UIView *st, NSDictionary *saved);
void DMMSWRecordsBeforeRestore(NSArray<NSString *> *savedApps);
static void DMWinCardsSwitcherComing(long long mode);
static BOOL DMRStripKeys(NSSet<UIPress *> *presses);
static BOOL DMMSWIsOpen(void);
static void DMRStripForgetQuitApp(NSString *k);
static void DMMSWPurgeOpenTiles(NSString *b);
static BOOL DMMSWHasMethod(Class c, NSString *sel, NSString *types);
static BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);
static CGRect DMRStripNativeFlight(DMNativeWindow *w, BOOL into);
static void DMRStripNativeLanded(DMNativeWindow *w);
static CGRect DMRStripHomeAreaBeside(CGRect area);
static BOOL DMRStripHomeBandOn(void);
static void DMMSWOurWallChanged(void);
static void DMMSWDeskShotsDrop(void);
static BOOL DMMSWSMRequestEmpty(id identity, NSString *why);
static BOOL gMSWSMEmptyTaken;
static id DMMSWSMStateStage(id identity);
static void DMMSWKeysRefresh(void);

// ==== MacSwitcher.h (moved from statusbar/MacSwitcher.h) =======================================================================================
// MacSwitcher.h -- Mac Switcher (1.4), included into StatusBar.x. Settings > Status Bar > Mac Switcher (pref macSwitcher, off until the user
// switches it on; iPadOS 15/16, and 17 (DMMSWOSOK), and only when the self-check below passes).
// Mission Control and desktops as on a Mac, in place of the App Switcher: our own layer window over everything (just under the menu window) shows
// the current desktop's windows -- the engine's windows, Finder's native windows and the full-screen app -- as live thumbnails, spread out without
// overlapping, each with its title under it. A tap or click on one brings it forward and closes the view; Esc or a tap on empty space closes it. A
// strip at the top shows the desktops (the current one live, the others as they were left) and "+" for a new one (at most 8); a window can be
// dragged onto a desktop. Every desktop shows the same Home Screen page 1 and desktop icons (one Desktop folder, Desktop.h); only the windows
// differ. Opened by the Home gesture's hold, a double press of the Home button, Control-Up, the Apple menu and iPadOS's other ways to its App
// Switcher (the gestures section); a side swipe or Control-Left / Control-Right slides to the desktop beside (the Spaces slide). Every window
// engine: Aerial, Zetsu and MilkyWay4 here, the Stage Manager engine in MacSwitcherSM.h.
// Live thumbnails are _UIPortalViews: the render server draws the window's layers again, no copy, no app work. They exist only while the view
// is shown and are let go on close.
// Every private call goes through a checked wrapper (class, selector and type encoding); a mismatch keeps the feature off.

#include "MSWSlideMath.h"   // (the slide's arithmetic: the spring, its speed, the slot a taken slide goes to -- plain C, tools/test-mswslide.sh)
#include "MSWKept.h"        // (the desktops kept while it is off and what of them comes back -- plain Foundation, tools/test-mswkept.sh)
#include "MSWEngineRecords.h"   // (the window records across an engine change -- plain Foundation, tools/test-mswenginerecords.sh)
#include "../common/HiddenApps.h"   // (D54: the hidden and locked apps, one rule)
#include "../common/MotionFeel.h"   // (a let-go's speed into the spring back, the drag link's lowest rate -- plain C, tools/test-motionfeel.sh)
#include "MSWAppDesk.h"     // (where an app opens when its windows are on other desktops -- plain Foundation, tools/test-mswappdesk.sh)
#include "SMLaunchAlone.h"   // (a launch from the Home Screen leaves the current desktop's windows that are not on screen away -- plain Foundation, tools/test-smlaunchalone.sh)
#include "MSWFlick.h"       // (Swipe Up to Quit: a flick or a two-finger swipe that quits, against a drag that moves -- plain C, tools/test-mswflick.sh)
#include "MSWDisplays.h"    // (the desktops per display and their file, version 2 -- plain Foundation, tools/test-mswdisplays.sh; 1.8.7)

// ==== which display's desktops (1.8.7, plans/design-1.8.7-displays.md section 7) ================================================================
// The desktops and the current desktop are a model per display (MSWDisplays.h): the iPad's (gMSWMain) and each other display's (gMSWModels, by
// display key). gMSWModel is the one the code works on now; gMSWDesks and gMSWCur below are its desktops and current place, so every line that read
// the one list before reads the model in use. It is the iPad's but while the Mac Switcher works on another display, and is re-pointed only
// between sessions (no view open, no switch, no slide, no gesture followed, no drop landing: DMMSWSessionIdle). Everything deferred in this file and
// MacSwitcherSM.h goes through DMMSWAfter / DMMSWAsync, which run it with the model it was asked under and put back the one in use after: a
// switch's or a view's later step never lands on another display's desktops (tools/test-mswdisplays.sh: no raw dispatch_after or main-queue
// dispatch_async left in either file).
// (the iPad's model is made the first time anything reads it: gMSWMain is never nil where it is read. Read raw, a nil model's ivar was a NULL
//  dereference -- the debug trigger mswmem with the Mac Switcher not on since the start crashed SpringBoard: 1.8.7 review)
static DMMSWModel *gMSWMainModel;
static DMMSWModel *DMMSWMainModel(void) {
    if (!gMSWMainModel) { gMSWMainModel = [DMMSWModel new]; gMSWMainModel.key = kMSWDispMain; }
    return gMSWMainModel;
}
#define gMSWMain (DMMSWMainModel())                              // the iPad's desktops
static NSMutableDictionary<NSString *, DMMSWModel *> *gMSWModels;  // another display's desktops, by its display key (common/DisplayPrefs.h)
static DMMSWModel *gMSWModel;                                    // the desktops in use now
static NSInteger gMSWNextDesk = kMSWDispBase + 1;                // (the next id of another display's desktop: MSWDispNextId)
static DMMSWModel *DMMSWM(void) {
    if (!gMSWModel) gMSWModel = gMSWMain;
    return gMSWModel;
}
#define gMSWDesks (DMMSWM()->desks)   // the desktops' ids of the model in use, in strip order
#define gMSWCur (DMMSWM()->cur)       // its current desktop's place
// A deferred step runs under the model it was asked under. While a session runs on another display's model it waits until that session has ended
// (looked at 4 times a second): the session's view, switch and slide are that display's, and the step of the other display's took them for its own
// -- a drop's Recollect a second later rebuilt the TV's open view from the iPad's windows, a picture answer became the TV view's opening picture
// (1.8.7 review). A session's own steps, and a step asked with no model, run at once.
static BOOL DMMSWSessionIdle(void);   // (the sessions, below)
static void DMMSWRunUnder(DMMSWModel *m, dispatch_block_t b) {
    if (m && m != DMMSWM() && !DMMSWSessionIdle()) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMSWRunUnder(m, b); });
        return;
    }
    DMMSWModel *was = gMSWModel;
    if (m) gMSWModel = m;
    b();
    if (m && gMSWModel == m) gMSWModel = was;   // (a block that started a session on another model keeps it: that session puts it back)
}
static dispatch_block_t DMMSWModelBlock(DMMSWModel *m, dispatch_block_t b) {
    if (!b) return b;
    return ^{ DMMSWRunUnder(m, b); };
}
static void DMMSWAfter(double seconds, dispatch_block_t b) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), DMMSWModelBlock(gMSWModel, b)); }
static void DMMSWAsync(dispatch_block_t b) { dispatch_async(dispatch_get_main_queue(), DMMSWModelBlock(gMSWModel, b)); }
// (from another thread: the model read on the main thread before, nil for a block that touches no desktops)
static void DMMSWAsyncWith(DMMSWModel *m, dispatch_block_t b) { dispatch_async(dispatch_get_main_queue(), DMMSWModelBlock(m, b)); }
// The display of the model in use (1.8.7 commit 15, Stage Manager only: another display's desktops are its own stages, MacSwitcherSM.h): the iPad's
// screen, or the screen of SpringBoard's window scene on that display (its shell UI one, where its bar, Dock and windows are: DMDispDesktopScreen;
// never the first other UIScreen, which has no scene -- S1). nil for a display that is not connected now (its desktops stay, unused).
static BOOL DMMSWIsMain(void) { return DMMSWM() == gMSWMain; }
static void DMMSWSessionEndSoon(void);   // (the sessions, below DMMSWOpen)
static void DMMSWClearMine(void);        // (below DMMSWCollapse: the model in use's own records and entries go)
static UIScreen *DMMSWScreenOf(DMMSWModel *m) { return !m || m == gMSWMain ? [UIScreen mainScreen] : DMDispDesktopScreen(m.key, DMDispScreens()); }
static UIScreen *DMMSWScreen(void) { return DMMSWScreenOf(DMMSWM()) ?: [UIScreen mainScreen]; }
static id DMMSWIdentity(void) { return DMSMIdentityOfScreen(DMMSWScreen()); }   // (its display identity: what its stages' requests name)
// A stage of the model's display (each stage knows its display, SBAppLayout -preferredDisplayIdentity; the iPad's: its own or none).
static BOOL DMMSWStageHere(id al) {
    id i = DMSMStageDisplayIdentity(al);
    return DMMSWIsMain() ? DMSMIsMainIdentity(i) : [i isEqual:DMMSWIdentity()];
}

static BOOL gMSWOn = NO;                // the switch is on, the iPadOS has what it needs (DMMSWOSOK), and the self-check passed
static BOOL gMSWSwipeQuit = YES;         // Settings > Windows & Multitasking > Swipe Up to Quit (mswSwipeUpQuit, on unless switched off, 1.8.6, KT 10 Nov):
                                         //  in the view, a window flicked up (or swiped up with two fingers on a trackpad) quits its app, as in the App Switcher
static BOOL gMSWGoToAppDesk = NO;        // Settings > Windows & Multitasking > Go to the App's Desktop (goToAppDesktop, off unless switched on, 1.7.1):
                                         //  opening an app whose windows are all on other desktops goes to its desktop; off, its window comes here
// Where it runs: iPadOS 15/16 (tested), and 17 (every class, method and type encoding it calls is in iPadOS 17's SpringBoard and UIKit -- 17.0.3
// headers, 17.6.1 code --, the home gesture's destinations are the same numbers, the gesture's completion lives on the gesture manager, see
// DMMSWHookGestures). 18+ (1.6.0, 18.5): where SpringBoard's typed keyboard focus lock is there (StatusBar.x DMFocusLock18OK -- the 15-17 calls
// are gone on 18 and the new one asserts on a string reason); iPadOS's own App Switcher is asked for through the scene's switcher controller there
// (StatusBar.x DMToggleMainSwitcher18).
static BOOL DMMSWOSOK(void) { return [NSProcessInfo processInfo].operatingSystemVersion.majorVersion <= 17 || DMFocusLock18OK(); }
static UIWindow *gMSWWindow;             // our layer window (made on first open; hidden and empty while closed)
static UIView *gMSWRoot;                 // the content, turned with the screen (nil while closed)
static NSMutableArray *gMSWTiles;        // the window thumbnails (DMMSWTile) of the open view
static NSMutableArray<UIView *> *gMSWPortals;   // every portal of the open view (let go on close)
static BOOL gMSWOpen = NO, gMSWClosing = NO;
static CFTimeInterval gMSWTurnAt = 0;    // the screen is turning: the thumbnails wait until it has settled (DMMSWTick)
static CGSize gMSWBuiltSize;             // the root size the view was laid out for
static NSInteger gMSWBuiltTurn = -1;     // and the screen's turn then (DMMSWTurnKey; a turn lays it out again, also a half turn)
static CGRect gMSWDeskRect, gMSWPlusRect;   // the strip's current desktop and "+" (root coordinates)
static NSMutableArray<NSValue *> *gMSWDeskRects;   // every desktop's tile, in strip order
static NSMutableArray *gMSWXViews;                 // their remove buttons (NSNull for Desktop 1)
static BOOL gMSWAllX = NO;                         // a held finger showed every remove button
static UIView *gMSWHilite;               // the highlight around the tile under the pointer
static const CGFloat kMSWMaxScale = 0.8;    // a thumbnail is never bigger than this part of its window (Mission Control keeps them smaller)
static UIView *gMSWStrip;                          // the strip (laid out again in place when a window dropped on "+" makes a desktop)
static NSMutableArray<UIView *> *gMSWDeskClips;    // every desktop's tile in it, in strip order
static NSMutableArray<UIView *> *gMSWDeskLabels;   // and their names
static UIView *gMSWPlusView;                       // "+"
static NSMutableArray<UIView *> *gMSWStripPortals; // the current desktop's live tile's portals (let go when the strip is laid out again)
static CGRect gMSWArea;                            // where the window thumbnails are laid out (DMMSWArrange), root coordinates
static CGFloat gMSWStripH = 0, gMSWTitleH = 26.0;
static const CGFloat kMSWStripGap = kMSBDMSWStripGap, kMSWStripLabelH = kMSBDMSWStripLabelH;   // the strip: between two desktops' tiles; a desktop's name, kMSBDMSWStripLabelTop under its tile (MSWFlick.h)
static CFTimeInterval gMSWOwnHomeAt = 0;           // (the Mac Switcher asked for the Home Screen itself while its view stays open: MacSwitcherButton.h)
static NSMutableSet<NSString *> *gMSWQuitHere;     // (the apps quit from the open view by Swipe Up to Quit, until it closes -- DMMSWTeardown, or DMMSWCloseUnderSlide
                                                   //  under a desktop switch --: the Home Screen their end brings is the view's own, MacSwitcherButton.h DMMSWHomeTick)
// ---- a window dragged onto another desktop (the drag section, after the view's taps) ----
static const NSInteger kMSWDropNew = -1, kMSWDropNone = -2;   // (a drop target: a desktop's place, "+" -- a new desktop --, or nothing)
@class DMMSWTile;
static DMMSWTile *gMSWDragTile;          // the thumbnail being dragged (out of gMSWTiles meanwhile)
static BOOL gMSWDropping = NO;           // a dropped window is on its way into its desktop's tile
static void DMMSWDragReset(void);        // (the view's content goes: no drag is left behind)
static NSString *gMSWDropHold;           // a dropped window stays on the screen until its thumbnail has landed (DMMSWApply leaves it: its live portal flies)
static __weak DMNativeWindow *gMSWDropHoldNative;
static dispatch_block_t gMSWDropFinish;  // what a drop still has to do when it lands -- run at once when the view goes or a switch starts first
static void DMMSWDropFinishNow(void);
static void DMMSWDragAbort(void);        // (the view closes mid-drag: the window goes back among the others first)

// ---- measurement (debug builds only; defined at the end of this file): a frame-by-frame recording of a desktop switch or a gesture, armed while
// /tmp/msw-rec exists. A release build compiles these calls away (their arguments are type-checked, never evaluated). ----
#if DEBUG
static void DMMSWRecBegin(NSString *why);      // starts a recording (or names the running one)
static void DMMSWRecMark(NSString *mark);      // a named moment in the running recording
static void DMMSWRecEndAfter(double seconds);  // the running recording ends this long from now (a later call moves the end)
static void DMMSWRecTrack(UIView *v);          // the view whose on-screen x is recorded every frame (the slide's moving layer)
#define DMMSWMark(...) DMMSWRecMark(__VA_ARGS__)   // (variadic: an Objective-C message in the argument has commas)
#define DMMSWSpanBegin() DMSpanSample(YES, nil)        // (StatusBar.x: the main thread's stacks inside one call, armed by /tmp/msw-span)
#define DMMSWSpanEnd(...) DMSpanSample(NO, (__VA_ARGS__))
#else
#define DMMSWRecBegin(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#define DMMSWMark(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#define DMMSWRecEndAfter(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#define DMMSWRecTrack(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#define DMMSWSpanBegin() do {} while (0)
#define DMMSWSpanEnd(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif

// ---- checked access to the private classes ----
// The type encoding without its frame offsets ("q24@0:8@16" -> "q@:@"), to compare with what we call.
static NSString *DMMSWBareTypes(const char *enc) {
    if (!enc) return nil;
    NSMutableString *s = [NSMutableString string];
    for (const char *p = enc; *p; p++) if (!isdigit((unsigned char)*p)) [s appendFormat:@"%c", *p];
    return s;
}
static BOOL DMMSWHasMethod(Class c, NSString *sel, NSString *types) {
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(sel)) : NULL;
    return m && [DMMSWBareTypes(method_getTypeEncoding(m)) isEqualToString:types];
}
// What the Mac Switcher needs: the portal view and the window class our layers use. Asked once; a NO keeps the feature off.
static BOOL DMMSWSelfCheck(void) {
    static int result = -1;
    if (result >= 0) return result;
    NSMutableArray *missing = [NSMutableArray array];
    Class pc = objc_getClass("_UIPortalView");
    if (!pc || ![pc isSubclassOfClass:[UIView class]]) [missing addObject:@"_UIPortalView"];
    else {
        NSDictionary *need = @{ @"initWithSourceView:": @"@@:@", @"setSourceView:": @"v@:@", @"setMatchesPosition:": @"v@:B", @"setMatchesTransform:": @"v@:B", @"setMatchesAlpha:": @"v@:B" };
        for (NSString *sel in need) if (!DMMSWHasMethod(pc, sel, need[sel])) [missing addObject:sel];
    }
    if (!DMMSWHasMethod(objc_getClass("SBMainScreenActiveInterfaceOrientationWindow"), @"initWithRole:debugName:", @"@@:@@")) [missing addObject:@"window initWithRole:debugName:"];
    result = missing.count == 0;
    DMLog(result ? @"[macswitcher] self-check passed" : [NSString stringWithFormat:@"[macswitcher] self-check failed (%@): the Mac Switcher stays off", [missing componentsJoinedByString:@", "]]);
    return result;
}
static void DMMSWSetBool(id o, NSString *sel, BOOL v) {
    SEL s = NSSelectorFromString(sel);
    if (DMMSWHasMethod(object_getClass(o), sel, @"v@:B")) ((void (*)(id, SEL, BOOL))objc_msgSend)(o, s, v);
}
// A live copy of source (a portal): drawn by the render server where we put it, at the source's own size. Touches pass through it.
static UIView *DMMSWPortal(UIView *source) {
    if (!source || !DMMSWSelfCheck()) return nil;
    UIView *p = nil;
    @try {
        p = ((id (*)(id, SEL, id))objc_msgSend)([objc_getClass("_UIPortalView") alloc], @selector(initWithSourceView:), source);
        DMMSWSetBool(p, @"setMatchesPosition:", NO);
        DMMSWSetBool(p, @"setMatchesTransform:", NO);
        DMMSWSetBool(p, @"setMatchesAlpha:", NO);
        DMMSWSetBool(p, @"setHidesSourceView:", NO);
        DMMSWSetBool(p, @"setAllowsHitTesting:", NO);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] portal of %@ failed: %@", NSStringFromClass([source class]), e]); p = nil; }
    p.userInteractionEnabled = NO;
    if (p) { if (!gMSWPortals) gMSWPortals = [NSMutableArray array]; [gMSWPortals addObject:p]; }
    return p;
}
static void DMMSWPortalLetGo(UIView *p) {
    @try { if (DMMSWHasMethod(object_getClass(p), @"setSourceView:", @"v@:@")) ((void (*)(id, SEL, id))objc_msgSend)(p, @selector(setSourceView:), nil); } @catch (id e) {}
    [p removeFromSuperview];
}
// Puts a portal of src into holder where src lies on the screen, in the coordinates of space (a view on screen: UIKit converts through the
// screen, so windows that keep another orientation come out right; holder has space's coordinates but need not be on screen yet). The
// rectangle it covers is returned in *rect.
static UIView *DMMSWPortalInPlace(UIView *src, UIView *space, UIView *holder, CGRect *rect) {
    if (!src || !space || !holder || !space.window) return nil;
    CGRect b = src.bounds;
    if (b.size.width < 2.0 || b.size.height < 2.0) return nil;
    CGPoint o = [src convertPoint:b.origin toView:space];
    CGPoint x = [src convertPoint:CGPointMake(b.origin.x + 100.0, b.origin.y) toView:space];
    CGPoint c = [src convertPoint:CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)) toView:space];
    CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
    if (k < 0.01) return nil;
    UIView *p = DMMSWPortal(src);
    if (!p) return nil;
    p.bounds = b;
    p.center = c;
    p.transform = CGAffineTransformScale(CGAffineTransformMakeRotation(angle), k, k);
    [holder addSubview:p];
    if (rect) *rect = p.frame;
    return p;
}

// ---- the keyboard: SpringBoard holds the keyboard focus while the view is open (Esc reaches us even when an app was being typed in; the
// keys do not go on into the app under the view), and gives it back on close. The same calls as a native window's (NativeWindow.h DMNativeFocus,
// common/FocusLock.h): -lockFocusToSpringBoardWindowScene:forReason: on iPadOS 16/17, -lockFocusToSpringBoardForReason: on 15, the typed
// -focusLockSpringBoardWindowScene:forReason: on 18, each checked first. On 18 with the reason iPadOS's own App Switcher locks with, +appSwitcher,
// not our overlays' +activeTransientOverlay (1.9.3; FocusLock.h has SpringBoard's rule). A drop that empties the iPad's desktop goes Home under the
// open view (DMMSWSMMoveFinish; DMMSWOwnHome and a quit from the view the same); with a TV app in front, the TV's display then asks for the focus
// and takes it from an overlay lock, which wins over another display only while it is new: Esc went to the TV's app and the view stayed open. A
// second overlay lock taken after that Home (1.8.7's DMMSWFocusAgain) changed nothing: an equal reason taken while the first is held is never new
// (read on 18.5 only: iPadOS 15 to 17, whose locks are named by a string, keep that second lock as it was).
// The App Switcher's reason keeps the view's display against the other one's requests for as long as the view is open, as iPadOS's App Switcher
// does; only a newer lock of that strength on the other display (its Control Center, Command-Tab) can take it. ----
static id gMSWFocusLock;
static BOOL gMSWFocusLasts;   // that lock is the App Switcher's own (iPadOS 18): it holds through a Home of ours, no second one is taken
static void DMMSWFocus(BOOL take) {
    if (!take) {
        id l = gMSWFocusLock; gMSWFocusLock = nil;
        MSBDFocusUnlock(l);
        if (l) DMLog(@"[macswitcher] keyboard focus given back");
        return;
    }
    if (gMSWFocusLock) return;
    NSString *how = nil;
    gMSWFocusLock = MSBDFocusLockSwitcher(gMSWWindow.windowScene, @"MacStatusBar Mac Switcher", &how);
    gMSWFocusLasts = gMSWFocusLock && [how isEqualToString:@"18 +appSwitcher"];
    DMLog([NSString stringWithFormat:@"[macswitcher] keyboard focus to SpringBoard: %@%@", gMSWFocusLock ? NSStringFromClass([gMSWFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}

// ---- the current desktop's windows ----
typedef NS_ENUM(NSInteger, DMMSWKind) { DMMSWKindStage = 1, DMMSWKindNative = 2, DMMSWKindFullScreen = 3 };
@interface DMMSWTile : UIView
@property (nonatomic, assign) DMMSWKind kind;
@property (nonatomic, copy) NSString *bundle;            // the app (stage / full screen)
@property (nonatomic, weak) DMNativeWindow *native;      // the native window
@property (nonatomic, weak) UIView *source;              // what the portal shows
@property (nonatomic, assign) CGRect sourceRect;         // where the window is on the screen (root coordinates)
@property (nonatomic, assign) CGRect layoutRect;         // where its thumbnail goes
@property (nonatomic, strong) UIView *inner;             // holds the portal at the window's real place; scaled and moved onto layoutRect
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, copy) NSString *title;
@end
@implementation DMMSWTile
@end

static NSString *DMMSWAppName(NSString *bundle) {
    SBApplication *app = DMAppForBundle(bundle);
    NSString *n = [app respondsToSelector:@selector(displayName)] ? [app displayName] : nil;
    return n.length ? n : bundle;
}
// The app a scene view shows (SBSceneView -sceneHandle -application), or nil.
static NSString *DMMSWSceneViewBundle(UIView *v) {
    id app = DMCall(DMCall(v, @"sceneHandle"), @"application");
    id b = DMCall(app, @"bundleIdentifier");
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
// (MilkyWay4's windows live in its full-screen layer window, AXPassthroughWindow (DMMilkyWayLayer): as an engine window it is never one of the
//  "shared" windows every desktop shows -- a picture drawn from parts showed the desktop on screen's MilkyWay windows live in the coming desktop)
static BOOL DMMSWOurOrEngineWindow(UIWindow *w) {
    NSString *c = NSStringFromClass([w class]);
    return w == gMSWWindow || w == gNativeLayer || [c hasPrefix:@"Aerial"] || [c containsString:@"MilkyWay"] || [c isEqualToString:@"AXPassthroughWindow"] || DMIsZetsuWindow(w);
}
// The full-screen app's live view: its SBDeviceApplicationSceneView in SpringBoard's own windows (not one inside an engine's window), the
// biggest one showing that app; any big one when the scene does not say its app.
static UIView *DMMSWFullScreenView(NSString *bundle, BOOL logAll) {
    Class c = objc_getClass("SBDeviceApplicationSceneView");
    if (!c) return nil;
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGFloat big = MIN(screen.width, screen.height) * 0.6;
    UIView *best = nil; CGFloat bestArea = 0;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || DMMSWOurOrEngineWindow(w)) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 40 && todo.count; depth++) {   // (iPadOS 15: ~20 levels down in SBMainSwitcherWindow's page view)
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in todo) {
                if (v.hidden || v.alpha < 0.01) continue;
                if ([v isKindOfClass:c]) {
                    NSString *b = DMMSWSceneViewBundle(v);
                    CGRect r = [v convertRect:v.bounds toView:nil];
                    if (logAll) DMLog([NSString stringWithFormat:@"[macswitcher] scene view %p of %@ in %@ (level %.0f): %@, depth %d", v, b ?: @"?", NSStringFromClass([w class]), w.windowLevel, NSStringFromCGRect(r), depth]);
                    CGFloat area = r.size.width * r.size.height;
                    if (MIN(r.size.width, r.size.height) >= big && (!b || [b isEqualToString:bundle]) && area > bestArea) { best = v; bestArea = area; }
                    continue;
                }
                [next addObjectsFromArray:v.subviews];
            }
            todo = next;
        }
    }
    return best;
}
// The full-screen app as it shows, for its picture in a desktop drawn from its parts (DMMSWLeftFromParts): its scene view and the menu bar beside it.
// With an app full screen the menu bar on the screen is the status bar SpringBoard draws for that app inside its switcher page, NEXT TO the scene
// view (one container holds both: SBDeviceApplicationSceneView and the status bar's orientation wrapper), while UIStatusBarWindow's status bar is
// transparent (alpha 0) meanwhile -- so the scene view's picture had no menu bar and the shared windows' portal of UIStatusBarWindow showed none
// either (M1, landscape, fsbar probe 9 Oct; 1.4.1 logic test L-2's note). That container is pictured instead when it is the scene's own (the same
// place on the screen) and holds a status bar outside the scene view. Debug /tmp/msw-fsbar-old = the scene view alone.
static UIView *DMMSWFullScreenWithBar(UIView *fsv) {
    UIView *up = fsv.superview;
    if (!up || DMTestFlag("/tmp/msw-fsbar-old")) return fsv;
    id<UICoordinateSpace> sp = [UIScreen mainScreen].coordinateSpace;
    CGRect a = CGRectIntegral([fsv convertRect:fsv.bounds toCoordinateSpace:sp]), b = CGRectIntegral([up convertRect:up.bounds toCoordinateSpace:sp]);
    if (!CGRectEqualToRect(a, b)) return fsv;   // (not the scene's own container)
    Class barClass = NSClassFromString(DMSBName("UIStatusBar_Modern"));
    if (!barClass) return fsv;
    NSMutableArray<UIView *> *todo = [NSMutableArray array];
    for (UIView *x in up.subviews) if (x != fsv) [todo addObject:x];
    for (int depth = 0; depth < 6 && todo.count; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) {
            if (v.hidden || v.alpha < 0.01) continue;
            if ([v isKindOfClass:barClass]) return up;
            [next addObjectsFromArray:v.subviews];
        }
        todo = next;
    }
    return fsv;
}
// The windows of the current desktop, back to front: the full-screen app, the engine's windows, the native windows.
static NSArray<DMMSWTile *> *DMMSWCollect(UIView *root) {
    if (DMSMEngine()) return DMMSWSMCollect(root);   // (Stage Manager: its window cards, MacSwitcherSM.h)
    NSMutableArray<DMMSWTile *> *out = [NSMutableArray array];
    DMMSWTile *(^add)(DMMSWKind, UIView *, NSString *) = ^DMMSWTile *(DMMSWKind kind, UIView *src, NSString *title) {
        DMMSWTile *t = [DMMSWTile new];
        t.kind = kind; t.source = src; t.title = title;
        t.inner = [[UIView alloc] initWithFrame:root.bounds];
        t.inner.userInteractionEnabled = NO;
        CGRect r = CGRectNull;
        if (!DMMSWPortalInPlace(src, root, t.inner, &r) || CGRectIsNull(r) || r.size.width < 20.0 || r.size.height < 20.0) { for (UIView *p in [t.inner.subviews copy]) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); } return nil; }
        t.sourceRect = r;
        [out addObject:t];
        return t;
    };
    SBApplication *front = DMFrontApp();
    if (front && DMFullScreenAppInFront()) {
        UIView *v = DMMSWFullScreenView([front bundleIdentifier], NO);
        DMMSWTile *t = v ? add(DMMSWKindFullScreen, v, [front displayName] ?: [front bundleIdentifier]) : nil;
        t.bundle = [front bundleIdentifier];
        if (!v) DMLog([NSString stringWithFormat:@"[macswitcher] the full-screen app %@: no scene view found", [front bundleIdentifier]]);
    }
    if (DMActiveEngine() != DMEngineNone)
        for (UIView *s in DMAerialStages()) {
            NSString *b = DMStageBundle(s);
            if (s.hidden || s.alpha < 0.05 || DMStageMinimized(s) || !b.length || [objc_getAssociatedObject(s, kStageClosingKey) boolValue]) continue;
            DMMSWTile *t = add(DMMSWKindStage, s, DMMSWAppName(b));
            t.bundle = b;
        }
    if (gNativeLayer && !gNativeLayer.hidden)
        for (DMNativeWindow *w in [gNativeWindows copy]) {
            if (w.hidden || !w.superview || w.alpha < 0.05) continue;
            DMMSWTile *t = add(DMMSWKindNative, w, w.title.length ? w.title : (MSBDShownOwnApp(w.appName) ?: @"Window"));
            t.native = w;
        }
    return out;
}

// ---- Mission Control layout: no overlap, aspect kept, one scale for all, rows centred ----
static void DMMSWArrange(NSArray<DMMSWTile *> *tiles, CGRect area, CGFloat titleH) {
    NSUInteger n = tiles.count;
    if (!n) return;
    const CGFloat gap = 28.0;
    NSArray<DMMSWTile *> *byY = [tiles sortedArrayUsingComparator:^NSComparisonResult(DMMSWTile *a, DMMSWTile *b) {
        CGFloat ya = CGRectGetMidY(a.sourceRect), yb = CGRectGetMidY(b.sourceRect);
        return ya < yb ? NSOrderedAscending : ya > yb ? NSOrderedDescending : NSOrderedSame;
    }];
    NSArray<NSArray<DMMSWTile *> *> *bestRows = nil; CGFloat bestScale = -1;
    for (NSUInteger rows = 1; rows <= n; rows++) {
        NSUInteger per = (n + rows - 1) / rows;
        NSMutableArray *rowList = [NSMutableArray array];
        for (NSUInteger i = 0; i < n; i += per) {
            NSArray *row = [[byY subarrayWithRange:NSMakeRange(i, MIN(per, n - i))] sortedArrayUsingComparator:^NSComparisonResult(DMMSWTile *a, DMMSWTile *b) {
                CGFloat xa = CGRectGetMidX(a.sourceRect), xb = CGRectGetMidX(b.sourceRect);
                return xa < xb ? NSOrderedAscending : xa > xb ? NSOrderedDescending : NSOrderedSame;
            }];
            [rowList addObject:row];
        }
        CGFloat scale = kMSWMaxScale, heights = 0;
        for (NSArray<DMMSWTile *> *row in rowList) {
            CGFloat widths = 0, tallest = 0;
            for (DMMSWTile *t in row) { widths += t.sourceRect.size.width; tallest = MAX(tallest, t.sourceRect.size.height); }
            scale = MIN(scale, (area.size.width - gap * (row.count - 1)) / widths);
            heights += tallest;
        }
        scale = MIN(scale, (area.size.height - rowList.count * titleH - gap * (rowList.count - 1)) / heights);
        if (scale > bestScale + 0.001) { bestScale = scale; bestRows = rowList; }
    }
    CGFloat s = MAX(0.05, bestScale), total = 0;
    for (NSArray<DMMSWTile *> *row in bestRows) { CGFloat tallest = 0; for (DMMSWTile *t in row) tallest = MAX(tallest, t.sourceRect.size.height); total += tallest * s + titleH; }
    total += gap * (bestRows.count - 1);
    CGFloat y = CGRectGetMidY(area) - total / 2.0;
    for (NSArray<DMMSWTile *> *row in bestRows) {
        CGFloat widths = 0, tallest = 0;
        for (DMMSWTile *t in row) { widths += t.sourceRect.size.width * s; tallest = MAX(tallest, t.sourceRect.size.height * s); }
        CGFloat x = CGRectGetMidX(area) - (widths + gap * (row.count - 1)) / 2.0;
        for (DMMSWTile *t in row) {
            CGSize sz = CGSizeMake(t.sourceRect.size.width * s, t.sourceRect.size.height * s);
            t.layoutRect = CGRectIntegral(CGRectMake(x, y + (tallest - sz.height) / 2.0, sz.width, sz.height));
            x += sz.width + gap;
        }
        y += tallest + titleH + gap;
    }
}
#if MSBD_EXT15   // (the overview on the iPadOS 15 desktop's display, Ext15Overview.h: the same places for its windows)
void MSBExt15Arrange(const CGRect *from, CGRect *to, NSUInteger n, CGRect area, CGFloat titleH) {
    NSMutableArray<DMMSWTile *> *tiles = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) { DMMSWTile *t = [DMMSWTile new]; t.sourceRect = t.layoutRect = from[i]; [tiles addObject:t]; }
    DMMSWArrange(tiles, area, titleH);
    for (NSUInteger i = 0; i < n; i++) to[i] = tiles[i].layoutRect;
}
#endif
static BOOL DMMSWRectFinite(CGRect r) {
    return !CGRectIsNull(r) && !CGRectIsInfinite(r) &&
           isfinite(r.origin.x) && isfinite(r.origin.y) &&
           isfinite(r.size.width) && isfinite(r.size.height);
}
// inner (the root's size, the portal at the window's real place) shown on rect: scaled about its centre and moved.
static void DMMSWPlace(UIView *inner, CGRect from, CGRect to) {
    if (!inner || !DMMSWRectFinite(from) || !DMMSWRectFinite(to)) return;
    CGFloat s = from.size.width > 0 ? to.size.width / from.size.width : 1.0;
    CGPoint fc = CGPointMake(CGRectGetMidX(from), CGRectGetMidY(from)), tc = CGPointMake(CGRectGetMidX(to), CGRectGetMidY(to));
    CGPoint bc = CGPointMake(CGRectGetMidX(inner.bounds), CGRectGetMidY(inner.bounds));
    // (a scale s about bc puts fc at bc + s*(fc - bc); then the move lands it on tc)
    CGAffineTransform t = CGAffineTransformMakeTranslation(tc.x - (bc.x + s * (fc.x - bc.x)), tc.y - (bc.y + s * (fc.y - bc.y)));
    inner.transform = CGAffineTransformScale(t, s, s);
}

// ---- the layer window, turned with the screen ----
// The iPad's (gMSWMainWindow), or another display's: a window of ours in SpringBoard's window scene there at the same level (SceneLayer.h, role
// "macswitcher": made at first use, let go with its display -- DMMSWTVLayerGone ends a session that was on it). gMSWWindow is the model in use's.
static UIWindow *gMSWMainWindow;
static id DMMSWTVLayerHit(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {   // (a window's own hit test: it takes touches while it is interactive, as the iPad's)
    struct objc_super sup = { self, [UIWindow class] };
    return ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
}
static void DMMSWTVLayerGone(NSArray<UIWindow *> *gone);   // (below, with the sessions)
static UIWindow *DMMSWLayer(void) {
    if (!DMMSWIsMain()) {
        if (!DMMSWSelfCheck()) return nil;
        UIScreen *s = DMMSWScreenOf(DMMSWM());
        UIWindow *w = s && s != [UIScreen mainScreen] ? DMSceneLayer(s, @"macswitcher", kMenuWindowLevel - 0.5, (DMSceneLayerKind){ "MSBSceneMacSwitcherWindow", (IMP)DMMSWTVLayerHit, NULL, "macswitcher" },
                                                                    ^(NSArray<UIWindow *> *gone) { DMMSWTVLayerGone(gone); }) : nil;
        gMSWWindow = w;
        return w;
    }
    if (gMSWMainWindow) { gMSWWindow = gMSWMainWindow; return gMSWWindow; }
    if (!DMMSWSelfCheck()) return nil;
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([base alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarMacSwitcher");
        w.backgroundColor = [UIColor clearColor];
        w.windowLevel = kMenuWindowLevel - 0.5;   // (over every app window, Finder and the Dock; our menu window stays above)
        w.hidden = YES;
        gMSWWindow = gMSWMainWindow = w;
        DMSnapInvalidate();
        DMLog([NSString stringWithFormat:@"[macswitcher] layer window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] layer window failed: %@", e]); }
    return gMSWWindow;
}
// The content's bounds and turn: the screen as it is seen now (iPadOS 16 keeps this window class portrait while the scene turns; 15 turns it).
static void DMMSWTurnIn(UIWindow *l, UIView *root) {   // (another display's: never turned, its window is its screen)
    UIScreen *on = DMMSWScreen();
    CGSize screen = on.bounds.size, win = l.bounds.size;
    id<UICoordinateSpace> scr = on.coordinateSpace;
    CGPoint o = [l convertPoint:CGPointZero toCoordinateSpace:scr], x = [l convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    CGFloat angle = hypot(x.x - o.x, x.y - o.y) > 50.0 ? -round(atan2(x.y - o.y, x.x - o.x) / M_PI_2) * M_PI_2 : 0;
    BOOL turned = fabs(angle) > 0.01;
    root.transform = CGAffineTransformIdentity;
    root.bounds = CGRectMake(0, 0, turned ? screen.width : win.width, turned ? screen.height : win.height);
    root.center = CGPointMake(win.width / 2.0, win.height / 2.0);
    root.transform = turned ? CGAffineTransformMakeRotation(angle) : CGAffineTransformIdentity;
}

static void DMMSWClose(DMMSWTile *pick, BOOL animated);
static void DMMSWTapped(UITapGestureRecognizer *g);
static void DMMSWHover(UIHoverGestureRecognizer *g);
static void DMMSWHold(UILongPressGestureRecognizer *g);
static void DMMSWDragPan(UIPanGestureRecognizer *g);   // (the drag section)
// (Swipe Up to Quit: the trackpad's two-finger swipe. Its functions, DMMSWFlickEnd and DMMSWFlickQuit too, are kept out of line, so the crash map
//  always has them under their own names and a crash in them turns off Swipe Up to Quit, not the whole Mac Switcher -- tools/crashmap-rules.txt)
__attribute__((noinline)) static void DMMSWScrollPan(UIPanGestureRecognizer *g);
__attribute__((noinline)) static BOOL DMMSWScrollMayBegin(UIPanGestureRecognizer *g);
static UIPanGestureRecognizer *gMSWScrollPanGR;
static DMMSWTile *gMSWScrollTile;   // (the thumbnail the two-finger swipe carries)
static CGFloat gMSWScrollTop;       // (... and its highest place so far, a negative number)
static CFTimeInterval gMSWFlickDownAt = 0, gMSWFlickBeganAt = 0;   // (the drag's finger: when it touched down, when it first moved past the slop)
static void DMMSWDragFrame(void);
static BOOL DMMSWDragMayBegin(UIPanGestureRecognizer *g);
static BOOL DMMSWHoldMayBegin(UILongPressGestureRecognizer *g);
static UITouchType gMSWDragTouchType = UITouchTypeDirect;   // (the drag's last touch: a finger or the pointer, for the log)
static BOOL gMSWDragPointer = NO;   // (it is the pointer's: SpringBoard does not opt into indirect input, so a trackpad click comes as a type-0 touch, told
                                    //  apart by -[UITouch _isPointerTouch] -- see docs/ios15-second-desktop.md)
@interface DMMSWTarget : NSObject <UIGestureRecognizerDelegate>
@end
@implementation DMMSWTarget
- (void)tap:(UITapGestureRecognizer *)g { DMMSWTapped(g); }
- (void)hover:(UIHoverGestureRecognizer *)g { DMMSWHover(g); }
- (void)hold:(UILongPressGestureRecognizer *)g { DMMSWHold(g); }
- (void)pan:(UIPanGestureRecognizer *)g { DMMSWDragPan(g); }
- (void)scroll:(UIPanGestureRecognizer *)g { DMMSWScrollPan(g); }
- (void)dragFrame:(CADisplayLink *)link { DMMSWDragFrame(); }
// (the drag begins only on a window's thumbnail; the hold that shows the remove buttons only on a desktop -- it no longer takes a finger held on a
//  window, which may then still be dragged)
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g == gMSWScrollPanGR) return DMMSWScrollMayBegin((UIPanGestureRecognizer *)g);
    if ([g isKindOfClass:[UIPanGestureRecognizer class]]) return DMMSWDragMayBegin((UIPanGestureRecognizer *)g);
    if ([g isKindOfClass:[UILongPressGestureRecognizer class]]) return DMMSWHoldMayBegin((UILongPressGestureRecognizer *)g);
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if ([g isKindOfClass:[UIPanGestureRecognizer class]]) {
        static int has = -1;
        if (has < 0) has = DMMSWHasMethod([UITouch class], @"_isPointerTouch", @"B@:");
        gMSWDragTouchType = touch.type;
        gMSWFlickDownAt = CACurrentMediaTime();   // (Swipe Up to Quit: a flick has no hold before it moves -- MSWFlick.h)
        gMSWDragPointer = touch.type == UITouchTypeIndirectPointer || (has > 0 && ((BOOL (*)(id, SEL))objc_msgSend)(touch, NSSelectorFromString(@"_isPointerTouch")));
    }
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    return [a isKindOfClass:[UIHoverGestureRecognizer class]] || [b isKindOfClass:[UIHoverGestureRecognizer class]];   // (the pointer's hover never holds a drag back)
}
@end
static DMMSWTarget *gMSWTarget;

static UILabel *DMMSWLabel(NSString *text, CGFloat size, UIFontWeight weight) {
    UILabel *l = [UILabel new];
    l.text = text; l.textColor = [UIColor whiteColor]; l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textAlignment = NSTextAlignmentCenter; l.lineBreakMode = NSLineBreakByTruncatingTail;
    l.layer.shadowColor = [UIColor blackColor].CGColor; l.layer.shadowOpacity = 0.6; l.layer.shadowRadius = 2.0; l.layer.shadowOffset = CGSizeZero;
    // (245b, 1.9.0, the 230 audits: the label with its shadow is kept as a picture by the render server and drawn again only when its text
    //  changes. A layer shadow without a path takes a render pass of its own for each label in every frame the screen draws -- the view's titles,
    //  the desktops' names, "+" and the remove buttons: with them cached, an iPadOS 16 iPad's render server time while the pointer moves over the
    //  open view went from 94 to 35 ms per second, and an iPadOS 17 iPad's opening, close and cancel each drew 4-5 more frames per second
    //  (Reduce Motion on).
    //  Debug /tmp/msw-labellive = before.)
    if (!DMTestFlag("/tmp/msw-labellive")) { l.layer.shouldRasterize = YES; l.layer.rasterizationScale = [UIScreen mainScreen].scale; }
    return l;
}
// The windows of the screen as they are seen, back to front, for the desktop's thumbnail and the background (ours and the ones above us left out).
static NSArray<UIWindow *> *DMMSWScreenWindows(void) {
    NSMutableArray<UIWindow *> *list = [NSMutableArray array];
    // (SBRootSceneWindow: "visible", but laid out in another space (1668 x 2388 at y -1554 on the M1) and its portal is solid black -- it hid
    //  the Home Screen and the wallpaper in Desktop 1's thumbnail; DMMSWBuild also drops any window that does not land on the screen exactly)
    NSSet *skip = [NSSet setWithObjects:@"UITextEffectsWindow", @"_UISystemGestureWindow", @"SBRecordingIndicatorWindow", @"UIRemoteKeyboardWindow", @"SBRootSceneWindow", nil];
    for (UIWindow *w in DMAllWindows()) {
        if (w == gMSWWindow || w.hidden || w.alpha < 0.01 || w.windowLevel >= gMSWWindow.windowLevel || w.screen != DMMSWScreen()) continue;   // (the display the view is on)
        if ([skip containsObject:NSStringFromClass([w class])] || [NSStringFromClass([w class]) containsString:@"Screenshot"]) continue;
        [list addObject:w];
    }
    [list sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) {
        return a.windowLevel < b.windowLevel ? NSOrderedAscending : a.windowLevel > b.windowLevel ? NSOrderedDescending : NSOrderedSame;
    }];
    return list;
}

// ---- the background: the Home Screen wallpaper as a still picture, lightly dimmed, like Mission Control on a Mac ----
// The desktop's picture as the desktop shows it: our Desktop Picture where we draw it (DesktopWallpaper.h DMWPDesktopPictureView: our picture
// view, its decoded picture -- 1.8.7.5 SWITCHERWALL: before, iPadOS's wallpaper under it was read), else SpringBoard's own wallpaper objects:
// the wallpaper window's SBWWallpaperViewController -homescreenWallpaperView (or the view both
// variants share), and in it the image view the wallpaper is drawn with. Exact: its contents (the very image SpringBoard shows -- the current
// light / dark variant -- shared, not copied; ours: the picture we decoded and gave our view), contents rectangle and place, converted into our view, used when that comes out upright and
// covering the screen. Otherwise (the wallpaper window is hidden while an app is full screen and may not have followed a turn) the view's
// -wallpaperImage (ours: its picture), filling the screen from its centre. Nothing readable: the live blur, and the log says why. Kept between
// openings and taken again when the wallpaper's image (its hash; ours: its picture), our size or the screen's turn changes.
static NSInteger DMMSWTurnKey(void);
static id gMSWWallContents;                // the picture (a CGImage or whatever SpringBoard's layer holds)
static NSString *gMSWWallKey;              // what it was taken for
static CGRect gMSWWallBounds, gMSWWallContentsRect;
static CGPoint gMSWWallCenter;
static CGAffineTransform gMSWWallTransform;
static NSString *gMSWWallGravity;
static id gMSWWallContentsTransform;      // (iPadOS 17's poster picture as shown: the layer's contentsTransform -- its portrait picture turned into a landscape
                                           //  view by that transform, not by the view; without it the switcher showed the picture unturned in landscape)
static void DMMSWApplyWall(CALayer *l) {   // (the wallpaper picture onto one of our layers, as SpringBoard's layer shows it)
    l.contents = gMSWWallContents; l.contentsRect = gMSWWallContentsRect; l.contentsGravity = gMSWWallGravity ?: kCAGravityResize;
    if (gMSWWallContentsTransform) { @try { [l setValue:gMSWWallContentsTransform forKey:@"contentsTransform"]; } @catch (NSException *e) {} }
}
static CGSize gMSWWallSize;                // the screen's size it was placed for
static BOOL gMSWWallOurs;                  // (it is our Desktop Picture's: let go when that changes or goes, DMMSWOurWallChanged)
static __weak UIView *gMSWBackWall;        // (the open switcher's background picture: taken again there when ours changes)
// Every other view the switcher gives the picture -- a desktop drawn from its parts (in the strip, on a slide, kept as that desktop's picture; every
// engine) and the strip's tile of a desktop that shows only its wallpaper -- is made here and remembered (weakly), so a change of our Desktop Picture
// reaches each one at once (DMMSWOurWallChanged). Each was given its own copy when it was made, and only the background was taken again: with the
// switcher open the other desktops' thumbnails kept the picture before, also after None, until it was opened again (1.8.7.5 SWTHUMBS, the iPad 2's
// check of 1.8.7.5~a01 on 16.7.7, and the M1).
static NSHashTable<UIView *> *gMSWWallViews;
static const void *kMSWWallTileKey = &kMSWWallTileKey;   // (a strip tile's: the picture fills the tile)
static void DMMSWWallPlace(UIView *wv) {   // (the picture taken now into wv: filling its tile, or placed as the screen shows it -- in a desktop picture
    CALayer *l = wv.layer;                  //  of the screen's other shape, kept from before a turn, scaled to cover it: ours is decoded for the shape on screen)
    if ([objc_getAssociatedObject(wv, kMSWWallTileKey) boolValue]) {
        l.contents = gMSWWallContents; l.contentsRect = gMSWWallContentsRect; l.contentsGravity = kCAGravityResizeAspectFill;
        return;
    }
    DMMSWApplyWall(l);
    if (!gMSWWallContentsTransform) @try {   // (iPadOS 17's poster turned by its contentsTransform before: not the picture now)
        id t = [l valueForKey:@"contentsTransform"];
        if ([t isKindOfClass:[NSValue class]] && !CGAffineTransformIsIdentity([t CGAffineTransformValue])) [l setValue:[NSValue valueWithCGAffineTransform:CGAffineTransformIdentity] forKey:@"contentsTransform"];
    } @catch (NSException *e) {}
    CGSize box = wv.superview ? wv.superview.bounds.size : gMSWWallSize, w = gMSWWallSize;
    CGFloat k = box.width > 0 && box.height > 0 && w.width > 0 && w.height > 0 ? MAX(box.width / w.width, box.height / w.height) : 1.0;
    wv.transform = CGAffineTransformIdentity;
    wv.bounds = gMSWWallBounds;
    wv.center = CGPointMake(box.width / 2.0 + (gMSWWallCenter.x - w.width / 2.0) * k, box.height / 2.0 + (gMSWWallCenter.y - w.height / 2.0) * k);
    wv.transform = CGAffineTransformScale(gMSWWallTransform, k, k);   // (k = 1 in a picture of the screen's size: exactly as the screen shows it)
}
static UIView *DMMSWWallView(UIView *into, BOOL tile) {   // (a view showing the picture taken, in `into`; nil while none is taken)
    if (!gMSWWallContents) return nil;
    UIView *wv = [[UIView alloc] initWithFrame:tile ? into.bounds : CGRectZero];
    wv.userInteractionEnabled = NO;
    if (tile) objc_setAssociatedObject(wv, kMSWWallTileKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [into addSubview:wv];
    DMMSWWallPlace(wv);
    if (!gMSWWallViews) gMSWWallViews = [NSHashTable weakObjectsHashTable];
    [gMSWWallViews addObject:wv];
    return wv;
}
static UIView *DMMSWWallpaperImageView(UIView *wall);   // (below: the view whose layer holds the picture)
static UIView *DMMSWWallpaperView(void) {
    Class wvc = objc_getClass("SBWWallpaperViewController"), wv = objc_getClass("SBFWallpaperView");
    for (UIWindow *w in DMAllWindows()) {
        // (the iPad's own: with a TV connected its wallpaper window came first -- 2560 x 1440 for a 1366 x 1024 iPad, "does not fit", and the iPad's
        //  view fell back to the live blur, 1.8.6 with a TV and 1.8.7 d20-d26; read on the A12Z, 11 Nov)
        if (w.screen && w.screen != [UIScreen mainScreen]) continue;
        NSString *wc = NSStringFromClass([w class]);
        if (wvc && wv && [wc isEqualToString:@"_SBWallpaperWindow"] && [w.rootViewController isKindOfClass:wvc]) {   // (iPadOS 15)
            UIView *v = DMMSWHasMethod(wvc, @"homescreenWallpaperView", @"@@:") ? DMCall(w.rootViewController, @"homescreenWallpaperView") : nil;
            if (![v isKindOfClass:wv] && DMMSWHasMethod(wvc, @"sharedWallpaperView", @"@@:")) v = DMCall(w.rootViewController, @"sharedWallpaperView");
            if ([v isKindOfClass:wv]) return v;
        }
        // (iPadOS 16: PosterBoard draws it -- _SBWallpaperSecureWindow > PBUIWallpaperViewController > ... > PBUIStaticWallpaperView, whose
        //  PBUIStaticWallpaperImageView holds the picture; read on the iPad 2. The Mac Switcher showed the dark blur there instead.)
        if (![wc hasPrefix:@"_SBWallpaper"]) continue;
        // (iPadOS 17: no PBUI...WallpaperView any more -- the poster is PosterBoard's own scene, hosted, and next to it a PBUISnapshotReplicaView
        //  whose UIImageView holds the poster's picture as shown (17.5.1 view tree: _SBWallpaperSecureWindow > 5 plain views > PBUISnapshotReplicaView
        //  > UIImageView). Taken only when no wallpaper view of the 15/16 kind is there; the first visible one, nearest the window.)
        UIView *replica = nil;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 8 && todo.count; depth++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *x in todo) {
                NSString *c = NSStringFromClass([x class]);
                if (!x.hidden && depth < 6 && [c hasPrefix:@"PBUI"] && [c hasSuffix:@"WallpaperView"]) return x;
                if (!replica && !x.hidden && x.alpha > 0.01 && [c isEqualToString:@"PBUISnapshotReplicaView"] && DMMSWWallpaperImageView(x)) replica = x;
                [next addObjectsFromArray:x.subviews];
            }
            todo = next;
        }
        if (replica) return replica;
    }
    return nil;
}
static UIView *DMMSWWallpaperImageView(UIView *wall) {   // (the view whose layer holds the picture: SBFStaticWallpaperImageView on 15.6.1)
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:wall];
    for (int depth = 0; depth < 5 && todo.count; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) { if (v != wall && v.layer.contents && !v.hidden) return v; [next addObjectsFromArray:v.subviews]; }
        todo = next;
    }
    return nil;
}
static UIImage *DMMSWWallImage(UIView *wall) {   // (the wallpaper's whole picture: ours as decoded, or what iPadOS's view gives)
    if (wall && wall == DMWPDesktopPictureView()) return ((UIImageView *)wall).image;
    UIImage *img = nil;
    @try { for (NSString *sel in @[@"wallpaperImage", @"_displayedImage"]) if (!img && wall && DMMSWHasMethod(object_getClass(wall), sel, @"@@:")) { id i = DMCall(wall, sel); if ([i isKindOfClass:[UIImage class]]) img = i; } } @catch (id e) { img = nil; }
    return img;
}
static UIView *DMMSWWallpaperBackground(UIView *root, NSString **why) {
    if (DMTestFlag("/tmp/msw-liveblur")) { *why = @"debug: /tmp/msw-liveblur"; return nil; }   // (the live blur's fade checked on a device, L-3)
    UIImageView *ours = DMWPDesktopPictureView();   // (our Desktop Picture, where the desktop shows it)
    UIView *wall = ours ?: DMMSWWallpaperView();
    if (!wall) { *why = @"no Home Screen wallpaper view"; return nil; }
    UIView *iv = ours ?: DMMSWWallpaperImageView(wall);
    // (the picture: ours as we decoded it and gave it to our view; iPadOS's as its image view's layer holds it. Not ours from our view's layer:
    //  UIKit fills that layer from the view's image in its own time, and on the M1 (15.6.1) it still held the picture before right after our
    //  decode set the new one, which is when DesktopWallpaper.h tells the switcher (DMMSWOurWallChanged): another picture chosen while the
    //  switcher was open put the old one back as its background until it was opened again -- 1.8.7.5, the M1's check of SWITCHERWALL)
    id shown = ours ? (__bridge id)ours.image.CGImage : iv.layer.contents;
    id hash = !ours && DMMSWHasMethod(object_getClass(wall), @"displayedImageHashString", @"@@:") ? DMCall(wall, @"displayedImageHashString") : nil;
    CGRect b = root.bounds;
    NSString *key = [NSString stringWithFormat:@"%@ %p %@ %ld", ours ? @"ours" : [hash isKindOfClass:[NSString class]] ? hash : @"-", (__bridge void *)shown, NSStringFromCGSize(b.size), (long)DMMSWTurnKey()];
    if (![key isEqualToString:gMSWWallKey]) {
        gMSWWallKey = nil; gMSWWallContents = nil;
        NSString *mode = nil;
        if (iv && shown && iv.window) {   // exact: as SpringBoard shows it
            CGRect ib = iv.bounds;
            CGPoint o = [iv convertPoint:ib.origin toView:root], x = [iv convertPoint:CGPointMake(ib.origin.x + 100.0, ib.origin.y) toView:root];
            CGPoint c = [iv convertPoint:CGPointMake(CGRectGetMidX(ib), CGRectGetMidY(ib)) toView:root];
            CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
            CGRect r = CGRectMake(c.x - ib.size.width * k / 2.0, c.y - ib.size.height * k / 2.0, ib.size.width * k, ib.size.height * k);
            if (k > 0.01 && fabs(angle) < 0.01 && CGRectContainsRect(CGRectInset(r, -1.0, -1.0), b)) {
                gMSWWallContents = shown; gMSWWallBounds = ib; gMSWWallCenter = c; gMSWWallTransform = CGAffineTransformMakeScale(k, k);
                gMSWWallContentsRect = iv.layer.contentsRect; gMSWWallGravity = iv.layer.contentsGravity; gMSWWallSize = b.size;
                gMSWWallContentsTransform = nil;
                @try { id t = [iv.layer valueForKey:@"contentsTransform"]; if ([t isKindOfClass:[NSValue class]] && !CGAffineTransformIsIdentity([t CGAffineTransformValue])) gMSWWallContentsTransform = t; } @catch (NSException *e) {}
                mode = [NSString stringWithFormat:@"as shown (%@ at %@)", NSStringFromClass([iv class]), NSStringFromCGRect(r)];
            } else DMLog([NSString stringWithFormat:@"[macswitcher] wallpaper as shown does not fit (angle %.2f, %@ for %@): its picture fills the screen instead", angle, NSStringFromCGRect(r), NSStringFromCGSize(b.size)]);
        }
        if (!gMSWWallContents) {   // fill: the wallpaper's picture, from its centre
            UIImage *img = DMMSWWallImage(wall);
            if (!img.CGImage || img.size.width < 1 || img.size.height < 1) { *why = @"the wallpaper view gave no picture"; return nil; }
            CGFloat s = MAX(b.size.width / img.size.width, b.size.height / img.size.height);
            gMSWWallContents = (__bridge id)img.CGImage; gMSWWallBounds = CGRectMake(0, 0, img.size.width, img.size.height);
            gMSWWallCenter = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)); gMSWWallTransform = CGAffineTransformMakeScale(s, s);
            gMSWWallContentsRect = CGRectMake(0, 0, 1, 1); gMSWWallGravity = kCAGravityResize; gMSWWallSize = b.size; gMSWWallContentsTransform = nil;
            mode = [NSString stringWithFormat:@"filling the screen (%@ picture)", NSStringFromCGSize(img.size)];
        }
        gMSWWallKey = key; gMSWWallOurs = ours != nil;
        DMLog([NSString stringWithFormat:@"[macswitcher] wallpaper taken %@%@", mode, ours ? @": our Desktop Picture" : @""]);
    }
    UIView *v = [UIView new];
    v.userInteractionEnabled = NO;
    DMMSWApplyWall(v.layer);
    v.bounds = gMSWWallBounds; v.center = gMSWWallCenter; v.transform = gMSWWallTransform;
    return v;
}

// A desktop drawn from its parts before the wallpaper was ever taken (the Mac Switcher not opened since a respring: it slid in without its
// wallpaper, O4) -- or after memory pressure let its picture go (M-5) --, or one taken for the screen's other shape (a turn since: it covered
// the screen only in part): the wallpaper's picture now, filling the screen from its centre, as the view's own fallback reads it (cheap:
// SpringBoard's image, shared). The exact placement comes with the view's next opening (the key stays unset).
static void DMMSWWallLazy(void) {
    if (gMSWWallContents && CGSizeEqualToSize(gMSWWallSize, [UIScreen mainScreen].bounds.size)) return;
    UIView *wall = DMWPDesktopPictureView() ?: DMMSWWallpaperView();   // (our Desktop Picture where the desktop shows it, as the background takes it)
    UIImage *img = DMMSWWallImage(wall);
    if (!img.CGImage || img.size.width < 1 || img.size.height < 1) return;
    CGRect b = [UIScreen mainScreen].bounds;
    CGFloat s = MAX(b.size.width / img.size.width, b.size.height / img.size.height);
    gMSWWallContents = (__bridge id)img.CGImage; gMSWWallBounds = CGRectMake(0, 0, img.size.width, img.size.height);
    gMSWWallCenter = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)); gMSWWallTransform = CGAffineTransformMakeScale(s, s);
    gMSWWallContentsRect = CGRectMake(0, 0, 1, 1); gMSWWallGravity = kCAGravityResize; gMSWWallKey = nil; gMSWWallSize = b.size; gMSWWallContentsTransform = nil;
    gMSWWallOurs = wall && wall == DMWPDesktopPictureView();
    DMLog([NSString stringWithFormat:@"[macswitcher] wallpaper taken for a desktop drawn from its parts (filling the screen %@, %@ picture%@)", NSStringFromCGSize(b.size), NSStringFromCGSize(img.size), gMSWWallOurs ? @", our Desktop Picture" : @""]);
}
// Our Desktop Picture's picture changed (another shape after a turn, its dark version, another picture), went (None) or came (a picture chosen
// while iPadOS's wallpaper was taken): the copy taken before is let go -- the next desktop drawn from its parts, or the next opening, takes the
// picture shown now (DMMSWWallLazy kept the old one for as long as the screen kept its size: slides showed the old picture, and a full-screen decode
// stayed in memory) --, an open switcher's background is taken again at once (a turn with the switcher open took ours before it had followed the
// turn: the other shape's part, kept until it was opened again), and every other view given the picture (DMMSWWallView: the other desktops'
// thumbnails, desktops kept drawn from their parts) gets the one taken now. (1.8.7.5 round 1, the review of SWITCHERWALL.) Told right after our
// view was given the new picture: taken from that picture, not from the view's layer, which UIKit may not have filled yet (DMMSWWallpaperBackground;
// the M1's check of 1.8.7.5~a01). 1.8.7.5 SWTHUMBS (the iPad 2's check of a01, and the M1): with the switcher open the other desktops' thumbnails
// kept the picture before, also after None, and a picture chosen from None left iPadOS's wallpaper as the background and in those thumbnails, until
// it was opened again -- the thumbnails had their own copy, and only a copy of ours was let go.
static void DMMSWOurWallChanged(void) {
    BOOL wasOurs = gMSWWallOurs;
    if (!wasOurs && !DMWPDesktopPictureView()) return;   // (iPadOS's wallpaper taken, and it is still what the desktop shows: kept)
    DMMSWDeskShotsDrop();   // (how the other desktops looked when they were left: with the picture before, 702. Drawn from their parts, and taken again when next left)
    id was = gMSWWallContents;   // (the picture taken before: the log below says whether our view's layer still holds it)
    gMSWWallContents = nil; gMSWWallKey = nil; gMSWWallOurs = NO;
    NSString *what = wasOurs ? @"our Desktop Picture changed" : @"our Desktop Picture chosen over iPadOS's wallpaper", *back = nil;
    UIView *old = gMSWBackWall, *root = gMSWRoot;
    if (old.superview && root && old.window == root.window && DMMSWIsMain()) {   // (the open switcher's background)
        NSString *why = nil;
        UIView *wall = DMMSWWallpaperBackground(root, &why);
        if (!wall) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ while shown: kept as it was (%@)", what, why]); return; }
        [old.superview insertSubview:wall aboveSubview:old];
        [old removeFromSuperview];
        gMSWBackWall = wall;
        UIImageView *ours = DMWPDesktopPictureView();
        id layer = ours.layer.contents;
        back = !ours ? @"iPadOS's wallpaper" : layer == (__bridge id)ours.image.CGImage ? @"our picture as decoded; its view's layer has it too"
             : was && layer == was ? @"our picture as decoded; its view's layer still has the one before" : @"our picture as decoded; its view's layer has another";
    }
    NSArray<UIView *> *views = gMSWWallViews.allObjects;   // (the other views given the picture, still there)
    if (views.count && !gMSWWallContents) DMMSWWallLazy();   // (no open background on the iPad's screen: taken as a desktop drawn from its parts takes it)
    NSUInteger n = 0;
    if (gMSWWallContents) for (UIView *wv in views) if (wv.superview) { DMMSWWallPlace(wv); n++; }
    NSString *others = n ? [NSString stringWithFormat:@"%lu desktop thumbnail(s) or picture(s) drawn from their parts", (unsigned long)n] : nil;
    if (back) DMLog([NSString stringWithFormat:@"[macswitcher] %@ while shown: the background taken again (%@)%@", what, back, others ? [NSString stringWithFormat:@", and %@ with it", others] : @""]);
    else if (others) DMLog([NSString stringWithFormat:@"[macswitcher] %@: %@ given the picture shown now (%@)", what, others, gMSWWallOurs ? @"ours" : @"iPadOS's wallpaper"]);
}

// How the screen is turned now: SpringBoard's interface orientation (1-4), or -1.
static NSInteger DMMSWTurnKey(void) {
    id sb = [UIApplication sharedApplication];
    SEL s = NSSelectorFromString(@"activeInterfaceOrientation");
    return DMMSWHasMethod(object_getClass(sb), @"activeInterfaceOrientation", @"q@:") ? ((long long (*)(id, SEL))objc_msgSend)(sb, s) : -1;
}
// The screen is no longer as the open view was laid out for it: the other way round, or (the iPad's) another turn -- a half turn too. A turn
// under way, whether the tick has seen it yet or not (DMMSWTick lays the view out again; another display is never turned: the iPad's turn is not
// its). 245c: the view's picture of the desktop under it waits for it too (DMMSWOpenShotTry).
static BOOL DMMSWTurnedSinceBuilt(void) {
    CGSize screen = DMMSWScreen().bounds.size;
    BOOL portraitNow = screen.height > screen.width, portraitBuilt = gMSWBuiltSize.height > gMSWBuiltSize.width;
    return portraitNow != portraitBuilt || (DMMSWIsMain() && DMMSWTurnKey() != gMSWBuiltTurn);
}
// The content's root view with its background only (a turn shows just this until it has settled).
static const void *kMSWLiveBlurKey = &kMSWLiveBlurKey;   // (the view's background is the live blur: never faded as a group, DMMSWCloseUnderSlide)
static UIView *DMMSWBuildRoot(void) {
    UIWindow *w = gMSWWindow;
    UIView *host = w.rootViewController.view ?: w;
    UIView *root = [UIView new];
    root.backgroundColor = [UIColor clearColor];
    [host addSubview:root];
    gMSWRoot = root;
    DMMSWTurnIn(gMSWWindow, root);
    gMSWBuiltSize = root.bounds.size;
    gMSWBuiltTurn = DMMSWTurnKey();
    CGRect b = root.bounds;
    // the background: the Home Screen wallpaper, lightly dimmed; the live blur of the screen only when the wallpaper can't be read
    NSString *why = nil;
    // (another display: the live blur of what it shows -- the wallpaper read here is the iPad's, laid out for the iPad's screen)
    UIView *wall = DMMSWIsMain() ? DMMSWWallpaperBackground(root, &why) : nil;
    if (!DMMSWIsMain()) why = @"another display";
    gMSWBackWall = wall;
    UIView *back = nil;
    if (wall) {
        back = [[UIView alloc] initWithFrame:b];
        back.backgroundColor = [UIColor blackColor];
        back.clipsToBounds = YES;
        [back addSubview:wall];
        UIView *dim = [[UIView alloc] initWithFrame:b];
        dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.22];
        [back addSubview:dim];
    } else {
        DMLog([NSString stringWithFormat:@"[macswitcher] background: the live blur (%@)", why]);
        objc_setAssociatedObject(root, kMSWLiveBlurKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        back = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
        back.frame = b;
        UIView *dim = [[UIView alloc] initWithFrame:b];
        dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
        [((UIVisualEffectView *)back).contentView addSubview:dim];
    }
    back.userInteractionEnabled = NO;
    [root addSubview:back];
    return root;
}

// ==== a picture of a view without SpringBoard's main thread waiting for it (F5, 7 Oct) ===========================================================
// UIKit's -snapshotViewAfterScreenUpdates: asks the render server (backboardd) for the picture and WAITS on the main thread until the server has
// drawn it (-[UIView resizableSnapshotViewFromRect:afterScreenUpdates:withCapInsets:] -> CARenderServerSnapshot, a synchronous message; sampled
// on the M1: the main thread sat in mach_msg the whole time -- 3-250 ms per window during a desktop switch, 1-3.5 s after a half turn, while the
// server went on drawing the slide). The same request goes from a background queue here: the options UIKit 15.6.1 itself sends (read from its
// code: snapshot mode "layer", the screen's name, the layer's context id and the layer itself as its id, a scale transform, a destination slot,
// reuse backdrop contents, ignore the root's accessibility filters), the destination an image slot of the layer's own context (as
// _UISlotId makes one), the picture a view showing that slot. The main thread never waits; the picture is there when the server has drawn it.
// Everything is looked up and type-checked once; anything missing -> no picture (the caller's fallback), never UIKit's waiting call instead.
typedef BOOL (*DMMSWSnapFn)(mach_port_t, NSDictionary *);
static DMMSWSnapFn gMSWSnapFn;
static NSString *gMSWSnapKeyMode, *gMSWSnapModeLayer, *gMSWSnapKeyName, *gMSWSnapKeyCtx, *gMSWSnapKeyLayer, *gMSWSnapKeyDest, *gMSWSnapKeyTransform, *gMSWSnapKeyReuse, *gMSWSnapKeyIgnoreAX;
static NSString *gMSWSnapModeStopAfter, *gMSWSnapKeyList;   // (the screen's picture: mode "stop after context list", the screen's windows' contexts)
static NSString *DMMSWSnapConst(const char *name) {
    NSString *const *p = (NSString *const *)dlsym(RTLD_DEFAULT, name);
    return p && [*p isKindOfClass:[NSString class]] ? *p : nil;
}
static BOOL DMMSWAsyncPicturesOK(void) {
    static int ok = -1;
    if (ok >= 0) return ok;
    // (read and verified on iPadOS 15.6.1 -- UIKit's own call, BOOL CARenderServerSnapshot(mach_port_t, NSDictionary *), and the M1's pictures. 16 and 17
    //  keep the waiting pictures until UIKit's call is read there too: the debug hook snaphook logs it; then this line lets them in)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 15) { ok = 0; DMLog(@"[macswitcher] window pictures without waiting: only on iPadOS 15 so far (read there) -- the waiting pictures, as before"); return NO; }
    NSMutableArray *missing = [NSMutableArray array];
    gMSWSnapFn = (DMMSWSnapFn)dlsym(RTLD_DEFAULT, "CARenderServerSnapshot");
    if (!gMSWSnapFn) [missing addObject:@"CARenderServerSnapshot"];
    gMSWSnapKeyMode = DMMSWSnapConst("kCASnapshotMode"); gMSWSnapModeLayer = DMMSWSnapConst("kCASnapshotModeLayer"); gMSWSnapKeyName = DMMSWSnapConst("kCASnapshotDisplayName");
    gMSWSnapKeyCtx = DMMSWSnapConst("kCASnapshotContextId"); gMSWSnapKeyLayer = DMMSWSnapConst("kCASnapshotLayerId"); gMSWSnapKeyDest = DMMSWSnapConst("kCASnapshotDestination");
    gMSWSnapKeyTransform = DMMSWSnapConst("kCASnapshotTransform"); gMSWSnapKeyReuse = DMMSWSnapConst("kCASnapshotReuseBackdropContents"); gMSWSnapKeyIgnoreAX = DMMSWSnapConst("kCASnapshotIgnoreRootAccessibilityFilters");
    gMSWSnapModeStopAfter = DMMSWSnapConst("kCASnapshotModeStopAfterContextList"); gMSWSnapKeyList = DMMSWSnapConst("kCASnapshotContextList");
    if (!gMSWSnapKeyMode || !gMSWSnapModeLayer || !gMSWSnapKeyName || !gMSWSnapKeyCtx || !gMSWSnapKeyLayer || !gMSWSnapKeyDest || !gMSWSnapKeyTransform) [missing addObject:@"kCASnapshot keys"];
    Class ctx = objc_getClass("CAContext");
    if (!DMMSWHasMethod(ctx, @"createImageSlot:hasAlpha:", @"I@:{CGSize=dd}B")) [missing addObject:@"-[CAContext createImageSlot:hasAlpha:]"];
    if (!DMMSWHasMethod(ctx, @"deleteSlot:", @"v@:I")) [missing addObject:@"-[CAContext deleteSlot:]"];
    if (!DMMSWHasMethod(ctx, @"contextId", @"I@:")) [missing addObject:@"-[CAContext contextId]"];
    Method os = ctx ? class_getClassMethod(ctx, NSSelectorFromString(@"objectForSlot:")) : NULL;
    if (!os || ![DMMSWBareTypes(method_getTypeEncoding(os)) isEqualToString:@"@@:I"]) [missing addObject:@"+[CAContext objectForSlot:]"];
    if (!DMMSWHasMethod([CALayer class], @"context", @"@@:")) [missing addObject:@"-[CALayer context]"];
    ok = missing.count == 0;
    DMLog(ok ? @"[macswitcher] window pictures without waiting: available (the render server's own snapshot, from a background queue)"
             : [NSString stringWithFormat:@"[macswitcher] window pictures without waiting: not here (%@) -- no window pictures on the switch path", [missing componentsJoinedByString:@", "]]);
    return ok;
}
// The slot a picture shows: deleted when the picture view goes.
@interface DMMSWSlotHolder : NSObject
@property (nonatomic, strong) id context;
@property (nonatomic) uint32_t slot;
@end
@implementation DMMSWSlotHolder
- (void)dealloc {
    id c = _context; uint32_t s = _slot;
    if (!c || !s) return;
    void (^del)(void) = ^{ @try { ((void (*)(id, SEL, unsigned int))objc_msgSend)(c, NSSelectorFromString(@"deleteSlot:"), s); } @catch (id e) {} };
    if ([NSThread isMainThread]) del(); else DMMSWAsyncWith(nil, del);   // (from the picture queue: no desktops in it)
}
@end
static const void *kMSWSlotKey = &kMSWSlotKey;
static dispatch_queue_t DMMSWPicQueue(void) {   // (concurrent: a picture the server is slow with never holds the next one -- the screen's for a switch)
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("MacStatusBar.macswitcher.pictures", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_CONCURRENT, QOS_CLASS_USER_INITIATED, 0)); });
    return q;
}
// A picture of v as it is drawn now (its bounds, at the screen's scale), handed to done on the main thread: a view showing it, or nil (not drawn by
// the server, or no such call here). NO: nothing was asked (done is not called). ms: from the ask to the picture.
static BOOL DMMSWPictureAsync(UIView *v, void (^done)(UIView *pic, double ms)) {
    if (!v || !done || !DMMSWAsyncPicturesOK()) return NO;
    CALayer *l = v.layer;
    id ctx = DMCall(l, @"context");   // (the CAContext the layer is drawn in -- its window's: nil before that window was ever drawn)
    id slotCtx = ctx;                 // (the slot belongs to the same context, as UIKit's own picture: it goes when the picture view goes)
    NSString *why = nil;
    if (!ctx) why = @"its window has no render context yet";
    else if ([l respondsToSelector:NSSelectorFromString(@"hasBeenCommitted")] && !((BOOL (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"hasBeenCommitted"))) why = @"not drawn by the server yet";
    uint32_t cid = ctx ? ((uint32_t (*)(id, SEL))objc_msgSend)(ctx, NSSelectorFromString(@"contextId")) : 0;
    CGRect b = v.bounds;
    CGFloat s = [UIScreen mainScreen].scale;
    if (!why && (!cid || b.size.width < 1 || b.size.height < 1)) why = @"no context id or an empty view";
    if (why) { static NSMutableSet *told; if (!told) told = [NSMutableSet set]; if (![told containsObject:why]) { [told addObject:why]; DMLog([NSString stringWithFormat:@"[macswitcher] a picture without waiting could not be asked: %@", why]); } return NO; }
    CGSize px = CGSizeMake(ceil(b.size.width * s), ceil(b.size.height * s));
    CATransform3D t = CATransform3DConcat(CATransform3DMakeTranslation(-b.origin.x, -b.origin.y, 0), CATransform3DMakeScale(s, s, 1));   // (as UIKit's)
    id name = DMCall([UIScreen mainScreen], @"_name");
    NSMutableDictionary *opts = [NSMutableDictionary dictionary];
    opts[gMSWSnapKeyMode] = gMSWSnapModeLayer;
    if ([name isKindOfClass:[NSString class]]) opts[gMSWSnapKeyName] = name;
    opts[gMSWSnapKeyCtx] = @(cid);
    opts[gMSWSnapKeyLayer] = @((unsigned long long)(uintptr_t)(__bridge void *)l);   // (UIKit's layer id: the layer itself)
    opts[gMSWSnapKeyTransform] = [NSValue valueWithCATransform3D:t];
    if (gMSWSnapKeyReuse) opts[gMSWSnapKeyReuse] = @YES;
    if (gMSWSnapKeyIgnoreAX) opts[gMSWSnapKeyIgnoreAX] = @YES;
    CFTimeInterval t0 = CACurrentMediaTime();
    UIView *keep = v;   // (the layer stays alive until the server has drawn it)
    DMMSWModel *asked = gMSWModel;   // (the answer comes back under the model it was asked under)
    dispatch_async(DMMSWPicQueue(), ^{
        uint32_t slot = 0; BOOL ok = NO;
        @try { slot = ((uint32_t (*)(id, SEL, CGSize, BOOL))objc_msgSend)(slotCtx, NSSelectorFromString(@"createImageSlot:hasAlpha:"), px, YES); } @catch (id e) { slot = 0; }
        if (slot) { opts[gMSWSnapKeyDest] = @(slot); ok = gMSWSnapFn(MACH_PORT_NULL, opts); }
        if (DMTestFlag("/tmp/msw-slowpic")) usleep(450000);   // (debug: a server that answers late -- the waits and their limits are tried with it)
        DMMSWAsyncWith(asked, ^{
            (void)keep;
            double ms = (CACurrentMediaTime() - t0) * 1000.0;
            DMMSWSlotHolder *h = nil;
            if (slot) { h = [DMMSWSlotHolder new]; h.context = slotCtx; h.slot = slot; }
            if (!ok) { done(nil, ms); return; }   // (h goes: its slot is deleted)
            id contents = ((id (*)(id, SEL, unsigned int))objc_msgSend)(objc_getClass("CAContext"), NSSelectorFromString(@"objectForSlot:"), slot);
            if (!contents) { done(nil, ms); return; }
            UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height)];
            pic.userInteractionEnabled = NO;
            pic.layer.contents = contents;
            objc_setAssociatedObject(pic, kMSWSlotKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            done(pic, ms);
        });
    });
    return YES;
}

// ==== desktops ==================================================================================================================================
// A desktop has an id (1 = Desktop 1: always first, never removed; another gets the lowest free number from 2 when it is made) and is named by its
// place in the strip ("Desktop 2" is the second). Its windows are records: Aerial stages by their app (gMSWWinDesk, app -> id; a window that is in
// no record yet joins the current desktop), native windows by an associated id. A window of another desktop is "away" (StatusBar.x kMSWAwayKey):
// hidden, its app in the background (DMSyncMinimizedScenes counts it as not on screen), out of DMAerialStages(); native ones leave the layer.
// Files, as on a Mac: ONE Desktop folder for all desktops (owner's decision) -- every desktop shows the same page 1 with the same desktop icons
// (Desktop.h, On My iPad > Desktop); only the windows differ per desktop.
// A full-screen app stays on its desktop (owner's decision): leaving the desktop sends it Home and remembers it; coming back opens it again.
// Saved in com.besiktasliseba.macstatusbar.desktops.plist (the desktops, the current one, the window records); the windows themselves come back
// with the window state as before, then the records hide the ones of other desktops. Settings off: everything on Desktop 1 again, the desktops
// kept for when it is on again (DMMSWKeepForLater / DMMSWBringBack, 1.5.2 item 14).
// (gMSWDesks, the desktops' ids in strip order, and gMSWCur, the current desktop's place: the model in use's, at the top of this file)
static NSMutableDictionary<NSString *, NSNumber *> *gMSWWinDesk;     // app -> its window's desktop id
static NSMutableDictionary<NSString *, NSString *> *gMSWWinFrame;    // app -> its window's frame when it went away (an app iPadOS closed meanwhile comes back there)
static NSMutableDictionary<NSString *, NSString *> *gMSWFullScreen;  // desktop id ("2") -> the app that was full screen when it was left
static NSMutableDictionary<NSNumber *, UIView *> *gMSWShots;         // desktop id -> how it looked when it was left (its thumbnail in the strip)
static NSMutableArray<DMNativeWindow *> *gMSWAwayNatives;            // native windows of other desktops
static NSMutableDictionary<NSString *, UIView *> *gMSWWinShots;      // app -> its away window's picture (taken as it went away: thumbnails are made of them)
static NSMutableDictionary<NSNumber *, NSArray *> *gMSWShotSet;      // desktop id -> its windows when its picture was taken (another set now: the picture is stale)
static NSMutableDictionary<NSString *, NSDictionary *> *gMSWFit;    // desktop id ("2") -> its Fit to Window group, slots and free windows while away
static NSMutableDictionary<NSString *, NSString *> *gMSWLeftSize;    // desktop id ("2") -> the screen's size when it was left (turned since: arranged on return)
static NSMutableDictionary<NSString *, NSNumber *> *gMSWAsideDesk;   // another engine's windows while Stage Manager runs: app -> desktop id (MSWEngineRecords.h)
static NSMutableDictionary<NSString *, NSString *> *gMSWAsideFrame;  // ... and their frames
static BOOL gMSWKeysCopied = NO;                                     // (this stay on an engine of windows by app gave the apps their copies, DMMSWFoldWindowKeys)
static const void *kMSWNativeDeskKey = &kMSWNativeDeskKey;
static BOOL gMSWSwitching = NO, gMSWDesksDirty = NO;
static BOOL gMSWSwInChange = NO;   // (a switch's windows change runs: the pictures of windows coming back are kept until the switch ends, DMMSWSwEnd)
static NSMutableDictionary<NSString *, NSNumber *> *gMSWRelaunching;   // app -> until when its window is on its way (not forgotten meanwhile)
static NSMutableDictionary<NSString *, NSNumber *> *gMSWQuitting;      // app -> until when its force-quit window, still in the engine's layer while
                                                                       //  it goes, is left as it is (DMMSWForgetApp, DMMSWApply)
static const NSUInteger kMSWMaxDesks = 8;
// A new desktop's id for the model in use: the iPad's the lowest free number from 2, as always; another display's the next id above 1000, never one
// given before (MSWDisplays.h). DMMSWDeskAdded puts it at the end of the strip.
static NSInteger DMMSWNewDeskId(void) {
    if (DMMSWIsMain()) { NSInteger nid = 2; while ([gMSWDesks containsObject:@(nid)]) nid++; return nid; }
    return MSWDispNextId(MSWDispAllIds(gMSWMain, gMSWModels), gMSWNextDesk);
}
static void DMMSWDeskAdded(NSInteger nid) { [gMSWDesks addObject:@(nid)]; if (!DMMSWIsMain()) gMSWNextDesk = MAX(gMSWNextDesk, nid + 1); }
static NSInteger DMMSWCurId(void) { return gMSWDesks.count ? gMSWDesks[MIN(gMSWCur, gMSWDesks.count - 1)].integerValue : 1; }
// (every engine: Aerial, Zetsu and MilkyWay4 by the same records and the same away windows -- each engine's window is one of DMAerialStagesAll()'s
//  "stages": an AerialStage, a ZetsuWindow, an AXWindowView --; Stage Manager by its stages, MacSwitcherSM.h; no engine: Finder's windows)
static BOOL DMMSWDesktopsHere(void) { return gMSWOn; }
static BOOL DMMSWMulti(void) { return DMMSWDesktopsHere() && gMSWDesks.count > 1; }
static NSString *DMMSWDeskName(NSUInteger i) { return [NSString stringWithFormat:@"Desktop %lu", (unsigned long)i + 1]; }
static NSString *DMMSWStatePath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@MSBD_MSW_STATE_FILE]; }   // (common/DisplayPrefs.h: the registry reads it too)
// The desktops kept while the Mac Switcher is off (DMMSWKeepForLater / DMMSWBringBack): a file of their own beside the desktops file, written as it
// goes off and read once as it comes on -- nothing in between touches it (a respring, a save of the one desktop). gMSWKept: the same, in this run.
static NSDictionary *gMSWKept;
static NSString *DMMSWKeptPath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/com.besiktasliseba.macstatusbar.desktops-kept.plist"]; }
static void DMMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void));

static BOOL DMMSWAppKeysOnly(void);
// A desktop's windows now (its apps, sorted), to tell a stale picture. (With an engine of windows by app a Stage Manager window's record is no window here.)
// The app that was full screen on it when it was left counts (every engine but Stage Manager, whose records have it): it has no window record, so the
// desktop's picture, which shows it from edge to edge, stayed after it was locked or hidden with Face ID (D54), quit or brought to another desktop.
static NSArray *DMMSWWindowSet(NSInteger did) {
    NSMutableArray *a = [NSMutableArray array];
    BOOL appsOnly = DMMSWAppKeysOnly();
    for (NSString *b in gMSWWinDesk) if (gMSWWinDesk[b].integerValue == did && MSWRecordIsWindowHere(b, appsOnly)) [a addObject:b];
    NSString *fs = DMSMEngine() ? nil : gMSWFullScreen[[@(did) stringValue]];
    if (fs && ![a containsObject:fs]) [a addObject:fs];
    return [a sortedArrayUsingSelector:@selector(compare:)];
}
// (D54: iPadOS 18 covers a locked or hidden app with its own question as soon as it is left; a picture we kept of its window, or of a desktop it is
//  on, would still show what is in it. Such pictures go before a desktop is drawn or slid in: it is drawn from its parts then, with that app's card.
//  Nothing to do on iPadOS 15 to 17 and for a person who locks no app. The lists not readable: every app's go, common/HiddenApps.h.)
static void DMMSWDropProtectedPictures(void) {
    if (!gMSWShots.count && !gMSWWinShots.count) return;
    BOOL (^has)(NSArray *) = ^BOOL(NSArray *keys) { for (NSString *k in keys) if (!MSBDAppPictureAllowed(DMSMKeyBundle(k) ?: k)) return YES; return NO; };
    NSUInteger desks = 0, windows = 0;
    for (NSString *k in gMSWWinShots.allKeys) if (has(@[k])) { [gMSWWinShots removeObjectForKey:k]; windows++; }
    for (NSNumber *d in gMSWShots.allKeys) if (has(gMSWShotSet[d]) || has(DMMSWWindowSet(d.integerValue))) { [gMSWShots removeObjectForKey:d]; [gMSWShotSet removeObjectForKey:d]; desks++; }
    if (desks || windows) DMLog([NSString stringWithFormat:@"[macswitcher] kept pictures let go (locked or hidden apps): %lu desktops, %lu windows", (unsigned long)desks, (unsigned long)windows]);
}
// (written from a serial background queue, in order: the file write cost SpringBoard's main thread ~4 ms in the middle of a desktop switch, F5)
static dispatch_queue_t DMMSWSaveQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("MacStatusBar.macswitcher.save", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
static void DMMSWSave(void) {
    gMSWDesksDirty = NO;
    DMMSWM();
    // (version 1's keys are the iPad's desktops whatever model is in use -- MSWDisplays.h --, the records flat; version 2 adds the other displays')
    NSMutableArray *ids = [NSMutableArray array];
    for (NSNumber *n in gMSWMain->desks ?: @[@1]) [ids addObject:n];
    NSMutableDictionary *st = [@{@"desktops": ids, @"current": @(MSWDispCurId(gMSWMain)), @"windows": [gMSWWinDesk copy] ?: @{}, @"frames": [gMSWWinFrame copy] ?: @{},
                                 @"fullscreen": [gMSWFullScreen copy] ?: @{}, @"leftSizes": [gMSWLeftSize copy] ?: @{}, @"fit": [gMSWFit copy] ?: @{}} mutableCopy];
    if (gMSWAsideDesk.count) { st[@"asideWindows"] = [gMSWAsideDesk copy]; st[@"asideFrames"] = [gMSWAsideFrame copy] ?: @{}; }   // (only after an engine change)
    if (gMSWKeysCopied) st[@"keysCopied"] = @YES;
    MSWDispWrite(st, gMSWModels, gMSWNextDesk);
    static NSDictionary *last;
    if ([st isEqualToDictionary:last]) return;
    last = st;
    MSBDStateWrite(DMMSWSaveQueue(), st, DMMSWStatePath(), ^BOOL{ return last == st; });
    DMLog([NSString stringWithFormat:@"[macswitcher] desktops saved: %@, current %ld, %lu window records%@", [ids componentsJoinedByString:@","], (long)MSWDispCurId(gMSWMain), (unsigned long)gMSWWinDesk.count,
           gMSWModels.count ? [NSString stringWithFormat:@"; %lu other display(s)", (unsigned long)gMSWModels.count] : @""]);
}
static void DMMSWLoad(void) {
    dispatch_sync(DMMSWSaveQueue(), ^{});   // (switched off and on again at once: what was saved last is in the file first, else the desktops of before came back, 645)
    NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:DMMSWStatePath()];
    // (the iPad's desktops as version 1 read them; the other displays' from version 2's "displays" -- MSWDisplays.h; the model in use the iPad's)
    DMMSWM();
    if (!gMSWModels) gMSWModels = [NSMutableDictionary dictionary];
    MSWDispRead(st, kMSWMaxDesks, gMSWMain, gMSWModels, &gMSWNextDesk);
    gMSWModel = gMSWMain;
    gMSWWinDesk = [NSMutableDictionary dictionary]; gMSWWinFrame = [NSMutableDictionary dictionary]; gMSWFullScreen = [NSMutableDictionary dictionary]; gMSWLeftSize = [NSMutableDictionary dictionary]; gMSWFit = [NSMutableDictionary dictionary];
    gMSWAsideDesk = [NSMutableDictionary dictionary]; gMSWAsideFrame = [NSMutableDictionary dictionary]; gMSWKeysCopied = NO;
    if (!gMSWShots) gMSWShots = [NSMutableDictionary dictionary];
    if (!gMSWAwayNatives) gMSWAwayNatives = [NSMutableArray array];
    if ([st isKindOfClass:[NSDictionary class]]) {
        NSDictionary *w = st[@"windows"], *f = st[@"frames"], *fs = st[@"fullscreen"];
        // (a record of a desktop of any display's -- 1.8.6 kept only the iPad's, and with one model in use that is what this keeps)
        if ([w isKindOfClass:[NSDictionary class]]) for (id k in w) if ([k isKindOfClass:[NSString class]] && [w[k] isKindOfClass:[NSNumber class]] && MSWDispDeskKnown(w[k], gMSWMain, gMSWModels)) gMSWWinDesk[k] = w[k];
        if ([f isKindOfClass:[NSDictionary class]]) for (id k in f) if ([k isKindOfClass:[NSString class]] && [f[k] isKindOfClass:[NSString class]]) gMSWWinFrame[k] = f[k];
        NSDictionary *fit = st[@"fit"];
        if ([fit isKindOfClass:[NSDictionary class]]) for (id k in fit) if ([k isKindOfClass:[NSString class]] && [fit[k] isKindOfClass:[NSDictionary class]]) gMSWFit[k] = fit[k];
        NSDictionary *ls = st[@"leftSizes"];
        if ([ls isKindOfClass:[NSDictionary class]]) for (id k in ls) if ([k isKindOfClass:[NSString class]] && [ls[k] isKindOfClass:[NSString class]]) gMSWLeftSize[k] = ls[k];
        if ([fs isKindOfClass:[NSDictionary class]]) for (id k in fs) if ([k isKindOfClass:[NSString class]] && [fs[k] isKindOfClass:[NSString class]] && MSWDispDeskKnown(@([k integerValue]), gMSWMain, gMSWModels)) gMSWFullScreen[k] = fs[k];
        MSWAsideRead(st, gMSWAsideDesk, gMSWAsideFrame);
        gMSWKeysCopied = [st[@"keysCopied"] isKindOfClass:[NSNumber class]] && [st[@"keysCopied"] boolValue];
    }
    NSMutableArray *others = [NSMutableArray array];
    for (NSString *k in [gMSWModels.allKeys sortedArrayUsingSelector:@selector(compare:)]) [others addObject:[NSString stringWithFormat:@"%@: %@", k, [gMSWModels[k]->desks componentsJoinedByString:@","]]];
    DMLog([NSString stringWithFormat:@"[macswitcher] desktops loaded: %@, current %@ (%lu window records)%@", [gMSWDesks componentsJoinedByString:@","], DMMSWDeskName(gMSWCur), (unsigned long)gMSWWinDesk.count,
           others.count ? [NSString stringWithFormat:@"; other displays %@ (next id %ld)", [others componentsJoinedByString:@"; "], (long)gMSWNextDesk] : @""]);
}

// Keyboard focus never stays on another desktop: while a window is away, SpringBoard's keyboard focus controller is told to keep focus off its
// app's scene (-preventFocusForSceneWithIdentityToken:reason:, an assertion, checked first); it is let go when the window is back. Without it the
// keys went on to the hidden window's text field after a switch to an empty desktop (M1 3 Oct, kbfocus).
static NSMutableDictionary<NSString *, id> *gMSWNoFocus;   // app -> the assertion
static void DMMSWFocusAway(NSString *b, BOOL away) {
    if (!away) {
        id a = gMSWNoFocus[b];
        if (!a) return;
        [gMSWNoFocus removeObjectForKey:b];
        @try { if ([a respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(a, @selector(invalidate)); } @catch (id e) {}
        return;
    }
    if (gMSWNoFocus[b]) return;
    id kfc = DMKeyboardFocusController(), scene = DMSceneForBundle(b);
    id token = scene && DMMSWHasMethod(object_getClass(scene), @"identityToken", @"@@:") ? DMCall(scene, @"identityToken") : nil;
    static NSMutableSet *told; if (!told) told = [NSMutableSet set];
    if (!token || !DMMSWHasMethod(object_getClass(kfc), @"preventFocusForSceneWithIdentityToken:reason:", @"@@:@@")) { if ([told containsObject:b]) return; [told addObject:b]; DMLog([NSString stringWithFormat:@"[macswitcher] %@: its keyboard focus could not be held off (scene %d, token %d)", b, scene != nil, token != nil]); return; }
    id a = nil;
    @try { a = ((id (*)(id, SEL, id, id))objc_msgSend)(kfc, NSSelectorFromString(@"preventFocusForSceneWithIdentityToken:reason:"), token, @"MacStatusBar: its window is on another desktop"); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] prevent focus threw %@", e]); }
    if (!a) return;
    [told removeObject:b];
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: keyboard focus held off while its window is away", b]);
    if (!gMSWNoFocus) gMSWNoFocus = [NSMutableDictionary dictionary];
    gMSWNoFocus[b] = a;
}
// A window Aerial is making (the window state's restore after a respring, a launch): one recorded on another desktop is away and hidden at once,
// before its first frame -- the tick hid it only a moment later, and the restored windows of other desktops flashed up at every respring.
static void DMMSWNewStage(UIView *stage, NSString *b) {
    if (!DMMSWMulti() || !b.length) return;
    NSNumber *d = gMSWWinDesk[b];
    if (!d || d.integerValue == DMMSWCurId() || ![gMSWDesks containsObject:d]) return;
    objc_setAssociatedObject(stage, kMSWAwayKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    stage.hidden = YES;
    gMSWAwayCount++;
    DMLog([NSString stringWithFormat:@"[macswitcher] %@'s new window is on %@: hidden from the start", b, DMMSWDeskName([gMSWDesks indexOfObject:d])]);
}
// The screen as it is drawn, without SpringBoard waiting: the request UIKit 15.6.1 sends for -[UIScreen snapshotViewAfterScreenUpdates:] (read
// with the debug hook snaphook: mode "stop after context list", the screen's visible windows' contexts in UIKit's order, the screen's name, a
// transform from the display's fixed portrait points to the picture's pixels as the screen is turned now, a destination slot), from the background
// queue. exclude: windows left out (ours: the Mac Switcher's view is never in it). NO: nothing was asked (done is not called).
static BOOL DMMSWScreenPictureAsync(NSArray<UIWindow *> *exclude, void (^done)(UIView *pic, double ms)) {
    if (!done || !DMMSWAsyncPicturesOK() || !gMSWSnapModeStopAfter || !gMSWSnapKeyList) return NO;
    UIScreen *scr = [UIScreen mainScreen];
    SEL ws = NSSelectorFromString(@"allWindowsIncludingInternalWindows:onlyVisibleWindows:forScreen:");
    Method wm = class_getClassMethod([UIWindow class], ws);
    if (!wm || ![DMMSWBareTypes(method_getTypeEncoding(wm)) isEqualToString:@"@@:BB@"]) return NO;
    NSArray *wins = ((id (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)([UIWindow class], ws, YES, YES, scr);
    NSMutableArray *list = [NSMutableArray array];
    id slotCtx = nil;
#if DEBUG
    NSInteger subLo = -1, subHi = -1, idx = -1;   // (K-1 test: /tmp/msw-snapsub "<lo> <hi>" lists only those windows, by their place in this order)
    { NSArray *f = [[[NSString stringWithContentsOfFile:@"/tmp/msw-snapsub" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@" "];
      if (f.count == 2) { subLo = [f[0] integerValue]; subHi = [f[1] integerValue]; } }
#endif
    for (UIWindow *w in wins) {
        if (![w isKindOfClass:[UIWindow class]] || [exclude containsObject:w]) continue;
#if DEBUG
        idx++;
        if (subLo >= 0 && (idx < subLo || idx > subHi)) continue;
        if (subLo >= 0) DMLog([NSString stringWithFormat:@"[mswpic] listed %ld: %@ level %.1f", (long)idx, NSStringFromClass([w class]), w.windowLevel]);
#endif
        id c = DMCall(w.layer, @"context");
        uint32_t cid = c ? ((uint32_t (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(@"contextId")) : 0;
        if (!cid) continue;
        [list addObject:@{ gMSWSnapKeyCtx: @(cid) }];
        if (!slotCtx) slotCtx = c;   // (the slot belongs to the first window's context: SpringBoard's lowest, kept all along)
    }
    if (!list.count || !slotCtx) return NO;
    CGRect b = scr.bounds;
    CGFloat s = scr.scale;
    id<UICoordinateSpace> fixed = scr.fixedCoordinateSpace, now = scr.coordinateSpace;
    CGPoint o = [now convertPoint:CGPointZero fromCoordinateSpace:fixed], ex = [now convertPoint:CGPointMake(1, 0) fromCoordinateSpace:fixed], ey = [now convertPoint:CGPointMake(0, 1) fromCoordinateSpace:fixed];
    CGAffineTransform a = CGAffineTransformMake(ex.x - o.x, ex.y - o.y, ey.x - o.x, ey.y - o.y, o.x, o.y);   // (fixed points -> the turned screen's points)
    a = CGAffineTransformConcat(a, CGAffineTransformMakeScale(s, s));                                     // (-> pixels)
    CGSize px = CGSizeMake(ceil(b.size.width * s), ceil(b.size.height * s));
    id name = DMCall(scr, @"_name");
    NSMutableDictionary *opts = [NSMutableDictionary dictionary];
    opts[gMSWSnapKeyMode] = gMSWSnapModeStopAfter;
#if DEBUG
    if (DMTestFlag("/tmp/msw-snapinclude")) { NSString *inc = DMMSWSnapConst("kCASnapshotModeIncludeContextList"); if (inc) opts[gMSWSnapKeyMode] = inc; }   // (K-1 test: only the listed contexts)
#endif
    opts[gMSWSnapKeyList] = list;
    if ([name isKindOfClass:[NSString class]]) opts[gMSWSnapKeyName] = name;
    opts[gMSWSnapKeyTransform] = [NSValue valueWithCATransform3D:CATransform3DMakeAffineTransform(a)];
    CFTimeInterval t0 = CACurrentMediaTime();
    DMMSWModel *asked = gMSWModel;   // (the answer comes back under the model it was asked under)
    dispatch_async(DMMSWPicQueue(), ^{
        uint32_t slot = 0; BOOL ok = NO;
        @try { slot = ((uint32_t (*)(id, SEL, CGSize, BOOL))objc_msgSend)(slotCtx, NSSelectorFromString(@"createImageSlot:hasAlpha:"), px, NO); } @catch (id e) { slot = 0; }
        if (slot) { opts[gMSWSnapKeyDest] = @(slot); ok = gMSWSnapFn(MACH_PORT_NULL, opts); }
        DMMSWAsyncWith(asked, ^{
            double ms = (CACurrentMediaTime() - t0) * 1000.0;
            DMMSWSlotHolder *h = nil;
            if (slot) { h = [DMMSWSlotHolder new]; h.context = slotCtx; h.slot = slot; }
            id contents = ok ? ((id (*)(id, SEL, unsigned int))objc_msgSend)(objc_getClass("CAContext"), NSSelectorFromString(@"objectForSlot:"), slot) : nil;
            if (!contents) { done(nil, ms); return; }
            UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height)];
            pic.userInteractionEnabled = NO;
            pic.layer.contents = contents;
            objc_setAssociatedObject(pic, kMSWSlotKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            done(pic, ms);
        });
    });
    return YES;
}
static BOOL DMMSWAsyncScreenOn(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msw-syncscreen")) return NO;   // (debug comparison: the waiting screen picture of before)
#endif
    return YES;
}
// F5: the pictures of windows and of the screen, without SpringBoard waiting for them (where DMMSWAsyncPicturesOK: iPadOS 15).
static BOOL DMMSWAsyncPicsOn(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msw-syncpic")) return NO;   // (debug comparison: the waiting picture of before)
#endif
    return DMMSWAsyncPicturesOK();
}
// The windows about to go away get their pictures cut out of the left desktop's picture -- the screen as it was when the switch began, taken for
// the slide anyway -- so no picture of a single window is asked from the render server at all (F5). A single window's picture makes the server
// draw that window's layers once more on their own: with some windows (M1 7 Oct, right after a window was made from a full-screen app) that took the
// server ~200 ms, and while it did SpringBoard's next commit waited for it (sampled: the main thread in mach_msg inside Core Animation's commit) --
// waited for or not, that picture held SpringBoard. The screen's picture costs the server 5-15 ms in the same state. A cut-out of a window that
// another window of its desktop covered in part shows that part as it was; only a change of that desktop's windows while it is away (a force
// quit) can show it without its window.
static NSMutableDictionary<NSString *, UIView *> *gMSWFreshPics;   // app -> its picture cut out just before its window goes away
static const void *kMSWOverKey = &kMSWOverKey;                    // (a cut-out's windows in front of it, covering part of it: their parts are in it)
// After a window is dragged away in the open view, the view's opening picture (gMSWOpenShot) shows it still: it is no longer the desktop's picture
// (DMMSWMoveRecords drops it), but every other window's part of it is still right -- kept here for their pictures (DMMSWLeftFromParts, and their
// cut-outs when the desktop is left, DMMSWSwChange), with the windows each one had a dragged-away window in front of (gMSWCutSpoiled: those parts
// show that window -- a picture of theirs from it is true only where that window is too, DMMSWCutTrue / DMMSWPicTrueOn). Let go with the view or
// the switch.
static UIView *gMSWCutShot;
static NSInteger gMSWCutShotId = 0;
static NSMutableDictionary<NSString *, NSMutableSet<NSString *> *> *gMSWCutSpoiled;   // window (app, or "native:<address>") -> dragged-away windows over it
static void DMMSWCutLetGo(void) { gMSWCutShot = nil; gMSWCutShotId = 0; gMSWCutSpoiled = nil; }
static NSString *DMMSWNativeCutKey(UIView *w) { return [NSString stringWithFormat:@"native:%p", w]; }
static BOOL DMMSWCutTrue(NSString *key, NSInteger did) {   // (its part of gMSWCutShot shows no window that has left desktop `did` since)
    for (NSString *o in gMSWCutSpoiled[key]) if (gMSWWinDesk[o].integerValue != did) return NO;
    return YES;
}
// A window's picture is true on a desktop drawn from parts while every window that covered part of it when it was cut out is still on that desktop
// (a force quit while away: that window's part would show in the picture of the one behind it -- an app icon card is drawn for it instead).
static BOOL DMMSWPicTrueOn(UIView *pic, NSInteger did) {
    NSSet *over = objc_getAssociatedObject(pic, kMSWOverKey);
    for (NSString *o in over) if (gMSWWinDesk[o].integerValue != did) return NO;
    return YES;
}
static UIView *DMMSWCutOut(UIView *old, CGRect r) {   // (r: the window in screen points; a view of the window's whole size, its part on the screen cut out)
    id contents = old.layer.contents;
    CGSize s = old.bounds.size;
    if (!contents || s.width < 1 || s.height < 1 || r.size.width < 1 || r.size.height < 1) return nil;
    CGRect on = CGRectIntersection(r, CGRectMake(0, 0, s.width, s.height));
    if (CGRectIsNull(on) || on.size.width < 1 || on.size.height < 1) return nil;
    UIView *holder = [[UIView alloc] initWithFrame:CGRectMake(0, 0, r.size.width, r.size.height)];
    holder.userInteractionEnabled = NO; holder.clipsToBounds = YES;
    UIView *cut = [[UIView alloc] initWithFrame:CGRectOffset(on, -r.origin.x, -r.origin.y)];
    cut.userInteractionEnabled = NO;
    cut.layer.contents = contents;
    cut.layer.contentsRect = CGRectMake(on.origin.x / s.width, on.origin.y / s.height, on.size.width / s.width, on.size.height / s.height);
    id h = objc_getAssociatedObject(old, kMSWSlotKey);   // (the picture's slot lives while any cut-out of it does)
    if (h) objc_setAssociatedObject(cut, kMSWSlotKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [holder addSubview:cut];
    return holder;
}
static void DMMSWCutOutsFrom(UIView *old, NSInteger fromId) {
    gMSWFreshPics = nil;
    if (!DMMSWAsyncPicsOn() || DMTestFlag("/tmp/msw-nowinpics") || DMSMEngine()) return;   // (no picture without waiting here: DMMSWApply takes them the old way)
    gMSWFreshPics = [NSMutableDictionary dictionary];
    UIScreen *scr = [UIScreen mainScreen];
    if (!old.layer.contents || !CGSizeEqualToSize(old.bounds.size, scr.bounds.size)) { DMMSWMark(@"cut-outs: none (the left picture is drawn from parts or of another shape)"); return; }
    NSUInteger n = 0;
    NSMutableArray<UIView *> *shown = [NSMutableArray array];   // (the left desktop's windows on the screen, back to front)
    for (UIView *st in DMAerialStagesAll()) {
        NSString *b = DMStageBundle(st);
        if (!b.length || st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) continue;
        NSNumber *d = gMSWWinDesk[b];
        if (d && d.integerValue != fromId) continue;   // (the left desktop's windows; one in no record yet is the left desktop's too)
        [shown addObject:st];
    }
    for (NSUInteger i = 0; i < shown.count; i++) {
        UIView *st = shown[i];
        NSString *b = DMStageBundle(st);
        if (st.bounds.size.width <= 100 || gMSWWinShots[b]) continue;
        CGRect r = [st convertRect:st.bounds toCoordinateSpace:scr.coordinateSpace];
        UIView *c = DMMSWCutOut(old, r);
        if (!c) continue;
        NSMutableSet *over = [NSMutableSet set];   // (the windows in front of it that cover part of it: in its cut-out too)
        for (NSUInteger j = i + 1; j < shown.count; j++) if (CGRectIntersectsRect(r, [shown[j] convertRect:shown[j].bounds toCoordinateSpace:scr.coordinateSpace])) [over addObject:DMStageBundle(shown[j])];
        if (old == gMSWCutShot && gMSWCutSpoiled[b].count) [over unionSet:gMSWCutSpoiled[b]];   // (the windows dragged away since that covered part of it there)
        objc_setAssociatedObject(c, kMSWOverKey, over, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        gMSWFreshPics[b] = c; n++;
    }
    DMMSWMark([NSString stringWithFormat:@"cut-outs: %lu window(s)", (unsigned long)n]);
}
// Puts every window where its record says: the current desktop's shown, the others' away. Run every tick (a new window joins the current desktop;
// a window Aerial showed again while away is hidden again) and at once by a switch. With one desktop (or the feature off) nothing is away.
// Records made by the Stage Manager engine name each window by its own key, "<bundle>|<scene>" (SMWindowKey.h, since the 1.3.9 merge); the other
// engines know one window per app and look records up by the app. After an engine change from Stage Manager (the desktops stay) such a record was
// no app of theirs: DMMSWRelaunchClosed took it for an app closed while its desktop was away and asked to launch "<bundle>|<scene>". Their apps get a
// copy here, once per stay on such an engine (two windows of one app on two desktops: the app's window goes to one of them -- these engines have one
// window per app), and the records stay: those windows are still in Stage Manager's stages, and these records bring them back when it is the engine
// again (MSWEngineRecords.h; moved to the apps, the current desktop's were forgotten at once: A12Z, re-check of 1.8.1). Only
// while such an engine runs (DMActiveEngine): DMSMEngine() also reads NO for a moment with Stage Manager still the engine -- a Control Center tap
// that Stage Manager is switched back on after, the extra respring after a package switch -- and folding then lost a window's own desktop (re-check).
// (the records are by app now: an engine that keys windows by app runs -- Aerial, Zetsu, MilkyWay4 -- and Stage Manager is not the user's pick. In the
//  run right after a package was removed and installed again (beta <-> release), Choicy has given an engine back: it loads next to Stage Manager,
//  DMSMEngine() reads NO and DMActiveEngine() names that engine for one run -- the records must stay as Stage Manager keeps them, re-check N-1)
static BOOL DMMSWAppKeysOnly(void) { return DMActiveEngine() != DMEngineNone && ![gEnginePref isEqualToString:@"stagemanager"]; }
// A window we minimized stays hidden when its desktop comes back: Aerial's and Zetsu's by DMMinimizeStage (kStageHiddenKey), MilkyWay4's by
// DMMinimizeWindow (kMinimizedKey; a minimized MilkyWay4 window came back shown).
static BOOL DMMSWMinimizedByUs(UIView *st) { return [objc_getAssociatedObject(st, kStageHiddenKey) boolValue] || DMWindowMinimized(st); }
// Zetsu's own title-bar pill (_isReduction): the Lock Screen collapses every Zetsu window into it, and DMZetsuAfterUnlock reopens the windows on
// screen; an away one it marks (kZetsuLockPillKey, StatusBar.x). That one is opened again when its desktop comes, as a tap on its pill does, and goes
// back to its place (Zetsu reopens a window at its own default size), its front order kept.
static BOOL DMMSWZetsuReduced(UIView *w) {
    if (!DMIsZetsuWindow(w)) return NO;
    BOOL found = NO, reduced = DMBoolIvar(w, "_isReduction", &found);
    if (!found) @try { reduced = [[w valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
    return reduced;
}
static void DMMSWZetsuReopen(UIWindow *w) {
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: Zetsu collapsed its window while its desktop was away (the Lock Screen): opened again", DMZetsuWindowBundle(w)]);
    DMZetsuTap(w);
    gZetsuReopenedAt = CACurrentMediaTime();
    __weak UIWindow *ww = w;
    for (NSNumber *delay in @[@0.6, @1.6]) DMMSWAfter(delay.doubleValue, ^{
        UIWindow *x = ww;
        NSValue *intent = x ? objc_getAssociatedObject(x, kStageIntentKey) : nil;
        if (!intent || x.hidden || DMStageMinimized(x) || [objc_getAssociatedObject(x, kMSWAwayKey) boolValue]) return;
        CGRect want = intent.CGRectValue, f = x.frame;
        if (fabs(want.origin.x - f.origin.x) <= 1.0 && fabs(want.origin.y - f.origin.y) <= 1.0 && fabs(want.size.width - f.size.width) <= 1.0 && fabs(want.size.height - f.size.height) <= 1.0) return;
        gZetsuReopenedAt = CACurrentMediaTime();
        gMoveKeepsOrder = YES; DMZetsuMove(x, want, NO, nil); gMoveKeepsOrder = NO;
    });
}
static void DMMSWFoldWindowKeys(void) {
    if (gMSWKeysCopied) return;
    NSUInteger n = MSWRecordsCopyToApps(gMSWWinDesk, gMSWWinFrame);
    if (!n) return;
    gMSWKeysCopied = YES; gMSWDesksDirty = YES;
    DMLog([NSString stringWithFormat:@"[macswitcher] %lu window record(s) of the Stage Manager engine: their apps have a copy now (this engine has one window per app), the records stay for when it is the engine again", (unsigned long)n]);
}
// An engine of windows by app starts its restore (StatusBar.x DMRestoreWindows; savedApps: the apps in its saved state, nil: nothing saved), before its
// windows are made: one of another desktop is away from its first frame (DMMSWNewStage), and one with no record opens on the current desktop. So first what
// Stage Manager's tick put aside, for those apps, the rest goes; then the apps' copies of Stage Manager's records for the others (code review 1.8.1.1, finding 2:
// made only after the restore, a saved window with nothing aside opened on the current desktop, its app's copy no use by then). Not in a start where such an
// engine only stands in for Stage Manager: no restore gets here then.
MSBD_PUBLISHED_EXPORT void DMMSWRecordsBeforeRestore(NSArray<NSString *> *savedApps) {
    if (gMSWAsideDesk.count) {
        NSUInteger n = MSWRecordsFromAside(gMSWWinDesk, gMSWWinFrame, gMSWAsideDesk, gMSWAsideFrame, savedApps ?: @[], gMSWDesks);
        DMLog([NSString stringWithFormat:@"[macswitcher] %lu of %lu window record(s) put aside while Stage Manager ran are back", (unsigned long)n, (unsigned long)gMSWAsideDesk.count]);
        [gMSWAsideDesk removeAllObjects]; [gMSWAsideFrame removeAllObjects];
        gMSWDesksDirty = YES;
    }
    if (DMMSWAppKeysOnly()) DMMSWFoldWindowKeys();
    if (gMSWDesksDirty) DMMSWSave();
}
static BOOL DMMSWForMain(void);   // (the sessions, below DMMSWOpen)
static void DMMSWApply(void) {
    if (!DMMSWForMain()) return;   // (1.8.7: the iPad's desktops -- another display's session runs: next tick)
    if (DMSMEngine()) {   // (Stage Manager: a desktop is a stage, MacSwitcherSM.h; below only the native windows apply there)
        if (gMSWKeysCopied) { gMSWKeysCopied = NO; gMSWDesksDirty = YES; }   // (the stay on another engine is over)
        DMMSWSMApply();
    }
    // (records by window key, from the Stage Manager engine before an engine change: their apps get a copy here, where this engine's restore has not made them,
    //  DMMSWRecordsBeforeRestore: not before that, a record of its own put aside is the one that counts for its window. Something still aside with the restore over --
    //  the Mac Switcher came on again here with what its kept copy had aside, or no restore came (still locked after 20 min, the engine up late) --: the same step, for
    //  the windows there are now and those the saved state still holds, which come back at the next start. Left aside it lost to the app's copy now and beat the app's
    //  newer record at the next change to Stage Manager: code review 1.8.1.1, second pass, A. Without the saved ones their desktops went: review 1.8.1.2, finding 1)
    else if (DMMSWAppKeysOnly() && gWindowSaveOn && !gRestoringWindows) {
        if (gMSWAsideDesk.count) {
            NSMutableArray<NSString *> *windowApps = [NSMutableArray array];
            for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length) [windowApps addObject:b]; }
            [windowApps addObjectsFromArray:MSWSavedApps([NSDictionary dictionaryWithContentsOfFile:DMWindowStatePath()])];
            DMMSWRecordsBeforeRestore(windowApps);
        } else DMMSWFoldWindowKeys();
    }
    BOOL multi = DMMSWMulti();
    if (!multi && !gMSWAwayCount && !gMSWAwayNatives.count) return;
    NSInteger cur = DMMSWCurId();
    NSUInteger away = 0;
    NSMutableSet<NSString *> *alive = [NSMutableSet set];
    NSArray<UIView *> *stages = DMAerialStagesAll();
    for (UIView *st in stages) {
        NSString *b = DMStageBundle(st);
        if (!b.length) continue;
        [alive addObject:b];
#if MSBD_EXT15
        // (the iPadOS 15 TV desktop: an app living on the TV is on none of the iPad's desktops. Its iPad window stays hidden on every one of them, its record is
        //  the desktop on screen -- where Move to iPad brings it --, and its keyboard focus is never held off: with its hidden window recorded on Desktop 1, going to
        //  Desktop 2 took the keys from the app on the TV (DMMSWFocusAway), and a window opened on the TV while its desktop was away was shown again on
        //  the iPad when that desktop came: one scene on both displays)
        if (DM_EXT15 && MSBExt15BundleOnTV(b)) {
            DMMSWFocusAway(b, NO);
            objc_setAssociatedObject(st, kMSWAwayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (multi && gMSWWinDesk[b].integerValue != cur) { gMSWWinDesk[b] = @(cur); gMSWDesksDirty = YES; }
            if (![objc_getAssociatedObject(st, kStageHiddenKey) boolValue]) { objc_setAssociatedObject(st, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); st.hidden = YES; }
            continue;
        }
#endif
        NSNumber *quit = gMSWQuitting[b];
        if (quit && CACurrentMediaTime() < quit.doubleValue) {   // (force quit: its window goes as it is -- an away one stays hidden and away until
            if ([objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) { st.hidden = YES; away++; }   //  the engine has taken it out; with its record
            continue;                                             //  gone it was taken for a new window here and shown on this desktop, 7 Oct)
        }
        NSNumber *d = gMSWWinDesk[b];
        if (multi && (!d || ![gMSWDesks containsObject:d])) { gMSWWinDesk[b] = d = MSWDeskForNewWindow(b, gMSWAsideDesk, gMSWDesks, cur); gMSWDesksDirty = YES; }
        BOOL want = multi && d.integerValue != cur && !(gMSWDropHold && [b isEqualToString:gMSWDropHold]), is = [objc_getAssociatedObject(st, kMSWAwayKey) boolValue];
        if (want) {
            if (!is) {
                CFTimeInterval a0 = CACurrentMediaTime();
                NSString *how = @"";
                if (!st.hidden && st.bounds.size.width > 100 && !gMSWWinShots[b] && !DMTestFlag("/tmp/msw-nowinpics")) {   // (its picture, for the desktop's thumbnail if its set of windows changes
                                                                                       //  while away; one taken just now -- a drop -- is kept)
                    UIView *fresh = gMSWFreshPics[b];   // (cut out of the left desktop's picture just before the switch's windows change, DMMSWCutOutsFrom)
                    if (fresh) { if (!gMSWWinShots) gMSWWinShots = [NSMutableDictionary dictionary]; gMSWWinShots[b] = fresh; [gMSWFreshPics removeObjectForKey:b]; how = @" cut out of the left picture"; }
                    else if (DMMSWAsyncPicsOn()) how = @": none (not a switch)";
                    else {
                        DMMSWSpanBegin();
                        UIView *pic = [st snapshotViewAfterScreenUpdates:NO];
                        DMMSWSpanEnd([NSString stringWithFormat:@"away picture of %@", b]);
                        if (pic) { if (!gMSWWinShots) gMSWWinShots = [NSMutableDictionary dictionary]; gMSWWinShots[b] = pic; }
                    }
                }
                CFTimeInterval a1 = CACurrentMediaTime();
                objc_setAssociatedObject(st, kMSWAwayKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMMSWFocusAway(b, YES);
                gMSWWinFrame[b] = NSStringFromCGRect(st.frame); gMSWDesksDirty = YES;
                DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window is on Desktop %lu: away (picture %.1f ms%@, focus %.1f ms)", b, (unsigned long)[gMSWDesks indexOfObject:d] + 1, (a1 - a0) * 1000, how, (CACurrentMediaTime() - a1) * 1000]);
            } else if (!st.hidden) DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window was shown while away: hidden again", b]);
            st.hidden = YES;
            DMMSWFocusAway(b, YES);   // (again until its scene is there: after a respring the window comes before its scene)
            away++;
        } else if (is) {
            objc_setAssociatedObject(st, kMSWAwayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMMSWFocusAway(b, NO);
            if (!gMSWSwInChange) [gMSWWinShots removeObjectForKey:b];   // (a switch's change keeps it until the switch ends: a redirect may leave at once, DMMSWSwEnd)
            if (!DMMSWMinimizedByUs(st)) st.hidden = NO;   // (one we minimized stays minimized)
            if ([objc_getAssociatedObject(st, kZetsuLockPillKey) boolValue] && !DMMSWMinimizedByUs(st)) {   // (the lock collapsed it while away; one we minimized
                objc_setAssociatedObject(st, kZetsuLockPillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   //  keeps the mark: opened when its app is, DMZetsuSurface)
                if (DMMSWZetsuReduced(st)) DMMSWZetsuReopen((UIWindow *)st);
            }
            DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window is back (its desktop is current)", b]);
        }
    }
    gMSWAwayCount = away;
    for (NSString *b in gMSWQuitting.allKeys) if (CACurrentMediaTime() >= gMSWQuitting[b].doubleValue) [gMSWQuitting removeObjectForKey:b];
    for (NSString *b in gMSWNoFocus.allKeys) if (![alive containsObject:b]) DMMSWFocusAway(b, NO);
    // (a picture of a window recorded nowhere goes; a Stage Manager window's picture is kept by its key, and its record may still be its app's -- an
    //  older build's, taken over by MacSwitcherSM.h's tick within 20 s of a start: its picture stays meanwhile)
    for (NSString *b in gMSWWinShots.allKeys) if (!gMSWWinDesk[b] && !(DMSMEngine() && !DMSMKeyIsApp(b) && gMSWWinDesk[DMSMKeyBundle(b)])) [gMSWWinShots removeObjectForKey:b];
    // closed windows of the current desktop are forgotten; another desktop's record stays (its app may have been closed by iPadOS meanwhile: it
    // comes back when its desktop does, DMMSWRelaunchClosed)
    if (multi && gWindowSaveOn && !gRestoringWindows && !DMSMEngine())
        // (a Stage Manager window's key "<bundle>|<scene>" is never an app of this engine's: kept -- re-check N-1)
        for (NSString *b in gMSWWinDesk.allKeys) if (MSWRecordClosedHere(b, gMSWWinDesk[b].integerValue, cur, alive) && CACurrentMediaTime() > gMSWRelaunching[b].doubleValue) { [gMSWWinDesk removeObjectForKey:b]; [gMSWWinFrame removeObjectForKey:b]; gMSWDesksDirty = YES; }
    BOOL nativesChanged = NO;
    for (DMNativeWindow *w in [gNativeWindows copy]) {
        NSNumber *d = objc_getAssociatedObject(w, kMSWNativeDeskKey);
        if (!multi) continue;
        if (!d || ![gMSWDesks containsObject:d]) { d = @(cur); objc_setAssociatedObject(w, kMSWNativeDeskKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        if (d.integerValue == cur || w.hidden || w == gMSWDropHoldNative) continue;   // (a minimized one stays in Finder's list where it is; a dropped one until it lands)
        if (gNativeActive == w) DMNativeSetActive(nil);
        [w removeFromSuperview]; [gNativeWindows removeObjectIdenticalTo:w]; [gMSWAwayNatives addObject:w];
        nativesChanged = YES;
        DMLog([NSString stringWithFormat:@"[macswitcher] native window %@ is away", w.title]);
    }
    for (DMNativeWindow *w in [gMSWAwayNatives copy]) {
        NSNumber *d = objc_getAssociatedObject(w, kMSWNativeDeskKey);
        if (multi && d && d.integerValue != cur && [gMSWDesks containsObject:d]) continue;
        UIView *host = DMNativeHost();
        if (!host) continue;
        [gMSWAwayNatives removeObjectIdenticalTo:w];
        if (!gNativeWindows) gNativeWindows = [NSMutableArray array];
        [gNativeWindows addObject:w]; [host addSubview:w]; w.hidden = NO;
        nativesChanged = YES;
        DMLog([NSString stringWithFormat:@"[macswitcher] native window %@ is back", w.title]);
    }
    if (nativesChanged) { if (gNativeLayer && gNativeWindows.count) gNativeLayer.hidden = NO; DMNativeApplyLevel(); }
    if (gMSWDesksDirty) DMMSWSave();
}
// Quit on purpose (Force Quit): the app's desktop record goes, so opening it later is a new window on the current desktop, as on a Mac.
// (a full-screen app remembered on another desktop has no window record: it was kept -- returned early -- and that desktop opened the quit app
//  again when it came; seen with a full-screen app dragged onto another desktop, 4 Oct)
// Its window, if it has one, is left as it is while the engine takes it out (DMMSWApply: an away one stays hidden -- with the record gone the tick
// took the dying window for a new one of the current desktop and showed it there for 0.2-1 s, 7 Oct).
// A desktop's Fit to Window arrangement without app b; nil when b had no part in it. Its tiles close up as when a tiled window closes -- one fills,
// the others keep their places (FitPlan.h MSBDFitPlanKeepingPlaces). Aerial / Zetsu / MilkyWay4: group, slots, free by app. A Stage Manager desktop's
// arrangement (smslots / smfree, by window key) is the engine's own Fit tick's: one that no longer covers its windows is laid out the default way
// when the desktop comes -- left as it is.
static NSDictionary *DMMSWFitWithout(NSDictionary *fit, NSString *b) {
    if (![fit isKindOfClass:[NSDictionary class]] || !b.length) return nil;
    NSMutableDictionary *nf = [fit mutableCopy];
    BOOL changed = NO;
    NSArray *group = [fit[@"group"] isKindOfClass:[NSArray class]] ? fit[@"group"] : nil;
    if ([group containsObject:b]) {
        NSMutableArray *left = [NSMutableArray array];
        for (id x in group) if ([x isKindOfClass:[NSString class]] && ![x isEqualToString:b]) [left addObject:x];
        nf[@"group"] = left; nf[@"slots"] = MSBDFitPlanKeepingPlaces(left, [fit[@"slots"] isKindOfClass:[NSDictionary class]] ? fit[@"slots"] : nil);
        changed = YES;
    }
    NSArray *free = [fit[@"free"] isKindOfClass:[NSArray class]] ? fit[@"free"] : nil;
    if ([free containsObject:b]) { NSMutableArray *f2 = [free mutableCopy]; [f2 removeObject:b]; nf[@"free"] = f2; changed = YES; }
    return changed ? nf : nil;
}
// Quit on purpose while the Mac Switcher is off: the app goes from the desktops kept for when it is on again (DMMSWKeepForLater) as it would go
// from live ones -- its windows' records, a desktop's full-screen app, its tiles. The kept file is read when this run has no copy (a respring since).
static void DMMSWKeptForget(NSString *b) {
    if (gMSWOn || !b.length) return;   // (on: nothing is kept, the live records are the ones)
    NSString *path = DMMSWKeptPath();
    NSDictionary *st = gMSWKept;
    if (!st && [[NSFileManager defaultManager] fileExistsAtPath:path]) st = [NSDictionary dictionaryWithContentsOfFile:path];
    if (![st isKindOfClass:[NSDictionary class]]) return;
    NSMutableDictionary *ns = [st mutableCopy];
    NSMutableArray<NSString *> *what = [NSMutableArray array];
    NSDictionary *w = st[@"windows"], *f = st[@"frames"], *fs = st[@"fullscreen"], *fit = st[@"fit"];
    if ([w isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *nw = [w mutableCopy], *nf = [f isKindOfClass:[NSDictionary class]] ? [f mutableCopy] : nil;
        for (id k in w) if ([k isKindOfClass:[NSString class]] && [DMSMKeyBundle(k) isEqualToString:b]) { [nw removeObjectForKey:k]; [nf removeObjectForKey:k]; [what addObject:[NSString stringWithFormat:@"window record (desktop id %@)", w[k]]]; }
        ns[@"windows"] = nw; if (nf) ns[@"frames"] = nf;
    }
    if ([fs isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *nfs = [fs mutableCopy];
        for (id k in fs) if ([fs[k] isEqual:b]) { [nfs removeObjectForKey:k]; [what addObject:[NSString stringWithFormat:@"full screen on desktop id %@", k]]; }
        ns[@"fullscreen"] = nfs;
    }
    if ([fit isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *nfit = [fit mutableCopy];
        for (id dk in fit) { NSDictionary *x = DMMSWFitWithout(fit[dk], b); if (x) { nfit[dk] = x; [what addObject:[NSString stringWithFormat:@"tiles of desktop id %@", dk]]; } }
        ns[@"fit"] = nfit;
    }
    NSArray *mf = st[@"madeFullScreen"];   // (made full screen meanwhile, DMMSWKeptMadeFullScreen: its record goes with its windows')
    if ([mf isKindOfClass:[NSArray class]] && [mf containsObject:b]) { NSMutableArray *nmf = [mf mutableCopy]; [nmf removeObject:b]; ns[@"madeFullScreen"] = nmf; [what addObject:@"made full screen"]; }
    if (!what.count) return;
    gMSWKept = ns;
    BOOL ok = [ns writeToFile:path atomically:YES];
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ quit while the Mac Switcher is off: out of the desktops kept for when it is on again (%@)%@", b, [what componentsJoinedByString:@", "], ok ? @"" : @" -- the kept file could not be written"]);
}
// Made full screen with its green light while the Mac Switcher is off (1.6.0, the coordinator's R3 decision): recorded in the kept copy as a fact of
// its own, "madeFullScreen", as the quit set records a quit -- when the Mac Switcher is on again, that app's kept window is no window any more
// (MSWKept.h): its desktop does not open it again as a window. Its way back to a window (green on the full-screen app, DMSendToWindow) takes it
// off again (full NO). Aerial / Zetsu / MilkyWay4 only (Stage Manager keeps its own windows in their stages); an app with a kept window only;
// nothing kept, nothing written. The kept file is read when this run has no copy (a respring since), as DMMSWKeptForget does.
static void DMMSWKeptMadeFullScreen(NSString *b, BOOL full) {
    if (gMSWOn || !b.length || DMSMEngine()) return;
    NSString *path = DMMSWKeptPath();
    NSDictionary *st = gMSWKept;
    if (!st && [[NSFileManager defaultManager] fileExistsAtPath:path]) st = [NSDictionary dictionaryWithContentsOfFile:path];
    if (![st isKindOfClass:[NSDictionary class]]) return;
    NSMutableArray *mf = [st[@"madeFullScreen"] isKindOfClass:[NSArray class]] ? [st[@"madeFullScreen"] mutableCopy] : [NSMutableArray array];
    if (full) {
        BOOL kept = NO;
        NSDictionary *w = st[@"windows"];
        if ([w isKindOfClass:[NSDictionary class]]) for (id k in w) if ([k isKindOfClass:[NSString class]] && [DMSMKeyBundle(k) isEqualToString:b]) { kept = YES; break; }
        if (!kept || [mf containsObject:b]) return;
        [mf addObject:b];
    } else {
        if (![mf containsObject:b]) return;
        [mf removeObject:b];
    }
    NSMutableDictionary *ns = [st mutableCopy];
    ns[@"madeFullScreen"] = mf;
    gMSWKept = ns;
    BOOL ok = [ns writeToFile:path atomically:YES];
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ %@ while the Mac Switcher is off: %@%@", b, full ? @"made full screen" : @"back in a window",
           full ? @"its kept window will be no window when it is on again" : @"its kept window comes back on its desktop", ok ? @"" : @" -- the kept file could not be written (kept in this run only)"]);
}
static void DMMSWForgetApp(NSString *b) {
    if (!b.length) return;
    if (!gMSWQuitting) gMSWQuitting = [NSMutableDictionary dictionary];
    gMSWQuitting[b] = @(CACurrentMediaTime() + 4.0);
    DMMSWKeptForget(b);   // (the Mac Switcher off: out of the desktops it keeps for later, 1.5.2 item 14)
    // (every record of the app: Aerial's by app; the Stage Manager engine's one per window, "<bundle>|<scene>" -- SMWindowKey.h, M-2)
    NSMutableArray<NSString *> *mine = [NSMutableArray array];
    for (NSString *k in gMSWWinDesk.allKeys) if ([DMSMKeyBundle(k) isEqualToString:b]) [mine addObject:k];
    BOOL had = mine.count > 0;
    for (NSString *k in gMSWFullScreen.allKeys) if ([gMSWFullScreen[k] isEqualToString:b]) { [gMSWFullScreen removeObjectForKey:k]; had = YES; }
    if (!had) return;
    for (NSString *k in mine) { [gMSWWinDesk removeObjectForKey:k]; [gMSWWinFrame removeObjectForKey:k]; [gMSWWinShots removeObjectForKey:k]; }
    // (and out of the Fit to Window arrangements other desktops keep while away, DMMSWFitWithout. Kept, that desktop came back with a tile for a
    //  window that was gone, re-tiled only a tick later by the closure check, 1.4 logic test L-4)
    for (NSString *dk in [gMSWFit allKeys]) {
        NSDictionary *nf = DMMSWFitWithout(gMSWFit[dk], b);
        if (nf) { gMSWFit[dk] = nf; DMLog([NSString stringWithFormat:@"[macswitcher] %@ force quit: out of desktop id %@'s Fit to Window arrangement too", b, dk]); }
    }
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ force quit: its desktop record is forgotten", b]);
    DMMSWSave();
}
static void DMMSWLayOutTiles(void);
static void DMMSWOpenShotDrop(void);   // (below, with the open picture)
static void DMMSWPurgeOpenTiles(NSString *b) {
    if (!b.length) return;
    BOOL fitChanged = NO;
    for (NSString *dk in [gMSWFit allKeys]) {
        NSDictionary *nf = DMMSWFitWithout(gMSWFit[dk], b);
        if (nf) { gMSWFit[dk] = nf; fitChanged = YES; }
    }
    if (fitChanged) DMMSWSave();
    if (!gMSWOpen || !gMSWRoot || !gMSWTiles.count) return;
    NSMutableArray<DMMSWTile *> *drop = [NSMutableArray array];
    for (DMMSWTile *t in [gMSWTiles copy]) {
        if (t.kind != DMMSWKindNative && [DMSMKeyBundle(t.bundle) isEqualToString:b]) {
            [drop addObject:t];
            [gMSWTiles removeObjectIdenticalTo:t];
        }
    }
    if (!drop.count) return;
    if (!gMSWQuitHere) gMSWQuitHere = [NSMutableSet set];
    [gMSWQuitHere addObject:b];
    for (DMMSWTile *t in drop) { [t.label removeFromSuperview]; [t removeFromSuperview]; }
    DMMSWOpenShotDrop();   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows that app's window still, as after a drag away)
    DMMSWLayOutTiles();
}
// (MilkyWay4 keeps the window of an app iPadOS closed -- grey, its app gone -- where Aerial and Zetsu take theirs away: an away window whose app is
//  not running is taken for closed, goes with MilkyWay's own close, and its app opens again at its place, as on the other engines -- it came back as
//  an empty grey window, M1 7 Oct. Its desktop coming (DMMSWRelaunchClosed) or the window brought to the desktop on screen (DMMSWBringHere) asks.
//  *running: the running apps, read once for several windows.)
static BOOL DMMSWMWAppGone(UIView *st, NSString *b, NSSet **running) {
    id sc = DMStageScene(st, b);
    if (sc) return !DMSceneAlive(sc);
    NSSet *r = running && *running ? *running : DMLiveRunningBundleIDs();
    if (running) *running = r;
    return ![r containsObject:b];
}
static void DMMSWMWCloseGone(UIView *st) {
    objc_setAssociatedObject(st, kFitSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (no full screen to give back to an app that is gone)
    SEL close = NSSelectorFromString(@"closeButtonAction:");
    if ([st respondsToSelector:close]) ((void (*)(id, SEL, id))objc_msgSend)(st, close, nil);
}
// A user quit that was not our Force Quit (the App Switcher's swipe-up: StatusBar.x's reason-1 kill hook, after DMMSWForgetApp): MilkyWay4's window of
// the app on another desktop closes now, with MilkyWay's own close, as our Force Quit closes it. With its record forgotten only the quitting mark (4 s)
// kept it away, and when MilkyWay's dead-window check (StatusBar.x DMMilkyWayCloseDeadWindows) had not closed it by then -- the iPad locked right
// after the swipe, a desktop switch, the Mac Switcher's view open -- the tick took it for a new window of the desktop on screen and showed it there
// empty (review of 1.8.7.3's M9 fix). One already closing (our Force Quit's: its kill passes the hook too) is left as it is, and so is a window on
// the desktop on screen (MilkyWay's dead-window check closes it, as before).
static void DMMSWMWCloseQuitAway(NSString *b) {
    if (DMActiveEngine() != DMEngineMilkyWay || !b.length) return;
    for (UIView *st in DMAerialStagesAll()) {
        if (![DMStageBundle(st) isEqualToString:b] || ![objc_getAssociatedObject(st, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ quit: its MilkyWay window on another desktop closes (no record keeps it away now)", b]);
        DMMSWMWCloseGone(st);
    }
}
// A window of the desktop on screen whose app iPadOS closed (b's record is there, its window is not): opened again as a window at its place (a
// normal launch, never an empty frame). afterMWClose: MilkyWay's own close of its grey window is on its way (DMMSWMWCloseGone).
static void DMMSWRelaunchAt(NSString *b, BOOL afterMWClose) {
    CGRect f = gMSWWinFrame[b] ? CGRectFromString(gMSWWinFrame[b]) : CGRectNull;
    if (!gMSWRelaunching) gMSWRelaunching = [NSMutableDictionary dictionary];
    gMSWRelaunching[b] = @(CACurrentMediaTime() + 8.0);
    BOOL placed = !CGRectIsNull(f) && f.size.width > 100 && f.size.height > 100;
    DMEngine e = DMActiveEngine();
    // (the window is this desktop's still -- the Mac Switcher kept it while its app was gone: its place is the app's remembered frame on every
    //  engine, which Zetsu's and MilkyWay4's adoption and Aerial's cascade (3.0 and 5.x, DMAerialOpeningFor) open it at. Only Zetsu and MilkyWay4
    //  had it: Aerial's opened at a new window's place, the app's exit having forgotten where its window was)
    if (placed) { if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary]; gLastWindowFrames[b] = [NSValue valueWithCGRect:f]; }
    if (e == DMEngineZetsu || e == DMEngineMilkyWay) {
        // (Zetsu / MilkyWay4: the engine's own launch makes the window, placed at its frame when it appears -- the place it is given as the app's
        //  remembered frame, which their adoption takes. DMLaunchIntoTile is Aerial's: under Zetsu nothing opened, iPad 2 7 Oct.)
        if (e == DMEngineZetsu) DMZetsuLaunch(b);
        else if (afterMWClose) { NSString *bb = [b copy]; DMMSWAfter(0.4, ^{ DMLaunchAsWindow(bb); }); }   // (once MilkyWay's close is through)
        else DMLaunchAsWindow(b);
    } else if (placed) DMLaunchIntoTile(b, f); else DMOpenApp(b);
}
// A window whose app iPadOS closed while its desktop was away: opened again as a window at its place (a normal launch, never an empty frame).
static void DMMSWRelaunchClosed(void) {
    NSInteger cur = DMMSWCurId();
    NSMutableSet *alive = [NSMutableSet set];
    // (MilkyWay4: an away window of the coming desktop whose app is gone is closed here and its app opens again below. Minimized ones stay as they are.)
    BOOL mw = DMActiveEngine() == DMEngineMilkyWay;
    NSMutableSet<NSString *> *deadMW = [NSMutableSet set];
    NSSet *running = nil;
    for (UIView *st in DMAerialStagesAll()) {
        NSString *b = DMStageBundle(st);
        if (!b.length) continue;
        if (mw && gMSWWinDesk[b].integerValue == cur && [objc_getAssociatedObject(st, kMSWAwayKey) boolValue] && !DMMSWMinimizedByUs(st) && DMMSWMWAppGone(st, b, &running)) {
            DMLog([NSString stringWithFormat:@"[macswitcher] %@'s MilkyWay window kept no app while its desktop was away (closed by iPadOS): closed, its app opens again", b]);
            DMMSWMWCloseGone(st);
            [deadMW addObject:b];
            continue;
        }
        [alive addObject:b];
    }
    for (NSString *b in gMSWWinDesk.allKeys) {
        if (gMSWWinDesk[b].integerValue != cur || [alive containsObject:b] || !DMSMKeyIsApp(b)) continue;   // (a Stage Manager window's key "<bundle>|<scene>" is no app to open)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ was closed while its desktop was away: opened again as a window at %@", b, gMSWWinFrame[b] ?: NSStringFromCGRect(CGRectNull)]);
        DMMSWRelaunchAt(b, [deadMW containsObject:b]);
    }
}
// Settings > Dock > Position moved the Dock (StatusBar.x DMDockPositionMoved; code review 1.8.2, 6): what is kept of the other desktops follows it. Aerial,
// Zetsu, MilkyWay4: the place each away window has now (the slide draws it there, DMMSWDeskPicture), and the place a window whose app iPadOS closed
// meanwhile opens again at (DMMSWRelaunchAt), kept out of the Dock as the windows are (Stage Manager fits a plan as it is asked, DMSMPlanFitted). Every
// engine: Finder's windows there are laid out for the new desktop, as the ones on screen are (DMNativeLayoutForDesktop).
static void DMMSWDockMovedRecords(void) {
    NSInteger cur = DMMSWCurId();
    if (!DMSMEngine() && gMSWWinFrame.count) {
        NSMutableDictionary<NSString *, UIView *> *alive = [NSMutableDictionary dictionary];
        for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length) alive[b] = st; }
        CGRect usable = DMLayoutFrame(@"fill");   // (the engine's own frame for the desktop, as the records are its frames)
        for (NSString *b in [gMSWWinFrame allKeys]) {
            NSNumber *d = gMSWWinDesk[b];
            if (!d || d.integerValue == cur) continue;
            CGRect f = CGRectFromString(gMSWWinFrame[b]);
            CGRect t = alive[b] ? alive[b].frame : CGRectIsNull(usable) ? f : MSBDDockSideKeepOut(f, usable, MSBDDockKeepMove);
            if (CGRectIsNull(t) || CGRectIsEmpty(t) || CGRectEqualToRect(t, f)) continue;
            gMSWWinFrame[b] = NSStringFromCGRect(t); gMSWDesksDirty = YES;
        }
    }
    if (gMSWAwayNatives.count) {
        CGRect desk = DMNativeDesktop();
        for (DMNativeWindow *w in gMSWAwayNatives) DMNativeLayoutOneForDesktop(w, desk);
    }
    if (gMSWDesksDirty) DMMSWSave();
}

// ==== the Spaces slide: how a desktop switch looks (every engine) ===============================================================================
// As on a Mac, the desktop that is left and the one that comes lie side by side and move together: with the fingers while a side swipe is held
// (the tracker, DMMSWTrack* in the gestures section), then on a spring that starts at the fingers' speed and never overshoots. A switch without a
// gesture (a tap in the Mac Switcher's strip, "+", opening an app whose window is on another desktop) is the same slide from rest. Reduce Motion:
// a cross-fade, nothing follows the fingers.
// Both desktops are PICTURES in our layer window: the left one's (taken when the gesture began, when the Mac Switcher opened, or now) and the
// coming one's (as it was left -- its thumbnail -- or drawn from its parts, DMMSWDeskPicture). A picture is one layer the render server moves; the
// committed spring plays on in the render server while SpringBoard's main thread does the switch's work under the slide (the first build slid live
// portals of every window and did the work between frames of the slide). Once the slide has landed and the live screen under it is drawn still
// (each engine says when: DMMSWWhenDrawn here, the stage wait in MacSwitcherSM.h), the slide fades to it.
static UIView *gMSWSlRoot;            // the slide's root in our layer window (turned with the screen); nil: no slide
static UIView *gMSWSlStrip;           // the pictures side by side, moved as one: its x translation is the slide's offset
static UIView *gMSWSlOld;             // the left desktop's picture (at the strip's x 0)
static UIView *gMSWSlSide[2];         // the pictures beside it: [0] the desktop on the left (at -W), [1] the one on the right (at +W)
static NSMutableArray<UIView *> *gMSWSlPortals;   // the live parts of pictures drawn from parts (let go with the slide)
static CGFloat gMSWSlW = 0;           // how far one desktop is from the next on the strip: the screen's width
static NSUInteger gMSWSlGen = 0, gMSWSlFinGen = 0;   // which slide / which ending a late completion belongs to
static UIView *gMSWOpenShot;          // the screen as it was when the Mac Switcher opened: the left desktop's picture for a switch from its strip
static const void *kMSWSharedKey = &kMSWSharedKey;   // (a picture that wants the shared windows' portals)
static const void *kMSWDrawnKey = &kMSWDrawnKey;     // (a desktop's kept picture drawn from its parts: wants the shared windows again at every slide)
static const void *kMSWNotKeptKey = &kMSWNotKeptKey;   // (a left picture never kept as its desktop's thumbnail: drawn from parts, DMMSWLeftFromParts / DMMSWSwEnd)
static NSInteger gMSWOpenShotId = 0;
static NSUInteger gMSWOpenShotGen = 0; // (which opening a picture on its way belongs to: a late one of an earlier opening, or one taken before a drop, is dropped)
static void DMMSWOpenShotDrop(void) { gMSWOpenShot = nil; gMSWOpenShotGen++; }
static UIView *gMSWLiftPic;           // the screen as it was when the last side-swipe-able gesture began (until a switch takes it, or 2 s)
static CFTimeInterval gMSWLiftPicAt = 0;
static NSInteger gMSWLiftPicId = 0;
static NSUInteger gMSWTrackPicGen = 0;   // (which gesture a picture on its way belongs to: counted at each gesture's start, the gestures section)
static NSUInteger gMSWLiftPicGen = 0; // (which gesture it belongs to: gMSWTrackPicGen then)
static BOOL DMMSWGestureAlive(id gesture);   // (the gestures section: still held)
static __weak id gMSWLiftPicGesture;  // (that gesture: kept while it is still held -- a hold that opens the view may last more than 2.5 s)
static BOOL gMSWLiftPicMenu = NO;     // (a menu of ours was on the screen as it was asked for: it is in it, StatusBar.x DMMenusOfOursShown; 1.8.8.2 B71 review)
static int gMSWTrack = 0;             // the tracker (gestures section): 0 idle, 1 armed (a gesture began), 2 the slide follows the fingers, 3 lifted
static BOOL gMSWTrackCommit = NO;     // (the tracker hands its slide to the switch it starts: DMMSWSwitchRun / DMMSWSMSwitch take that slide)
static NSInteger gMSWPendingSide = 0; // a side swipe that ended while a switch was still on its way: its desktop comes right after
static NSString *gMSWPendingLaunch = nil;   // (an app opened while a desktop was sliding in: opened right after it, DMMSWRunPendingLaunch / DMMSWLaunchSwitches)
static BOOL gMSWPendingLaunchTap = NO;      // (that launch was an icon tap: gIconTapLaunch for it when it runs)
static const CGFloat kMSWSlideOmega = 20.0;   // the spring (critically damped): from rest, done to the eye in ~0.38 s, within 1 pt in ~0.49 s
static BOOL gMSWSlFresh = NO;         // (the slide's window was shown in this very frame: its first motion waits one frame, DMMSWSlFinish)
static CFTimeInterval gMSWSlQuietAt = 0;   // (when the ending slide has 97% of its way behind it: the switch's own work goes there, DMMSWSwitchRun)
static const NSTimeInterval kMSWRevealFade = 0.15, kMSWViewFade = 0.18;
static UIView *DMMSWDeskPicture(NSUInteger i, CGRect b);   // (below DMMSWComposedDesktop: the coming desktop's picture)
static UIView *DMMSWLeftFromParts(UIView *fsPic, UIView *fsSrc);   // (below DMMSWDeskPicture: the desktop on the screen drawn from its parts)
static void DMMSWSlShared(UIView *pic);                    // (below it: a picture drawn from parts gets the shared windows, live)
static void DMMSWTrackTick(void);                          // (the gestures section: a followed gesture that ended without its end)
// More desktops on the strip than the two beside the left one: a slide that a swipe or a Control-arrow sent on further while it ran (the running
// switch, DMMSWSwRedirect) gets the next desktop's picture at its place, k screens from the left desktop (k = its place minus the left one's).
static NSMutableDictionary<NSNumber *, UIView *> *gMSWSlMore;
static NSMutableDictionary<NSNumber *, NSNumber *> *gMSWSlPlaces;   // (the running switch, below: slot -> the desktop place whose picture is there)
// The spring the strip is on now (DMMSWSlFinishTo): a redirect starts the next one where it is, at the speed it has there -- no jump, no stop.
static CFTimeInterval gMSWSlSpT0 = 0;   // when it began (media time; 0: none running)
static CGFloat gMSWSlSpE0 = 0, gMSWSlSpU0 = 0, gMSWSlSpW = 0;   // its distance from the end then, its speed along x then, its omega
static BOOL gMSWSlSpFade = NO;          // (Reduce Motion: a cross-fade, nothing moves)
static __weak UIView *gMSWSlFadeTop;    // (Reduce Motion: the picture that shows now -- the clip on top, opaque --; the next one fades in over it)

@interface DMMSWSlideDelegate : NSObject <CAAnimationDelegate>
@property (nonatomic, copy) void (^done)(void);
@end
@implementation DMMSWSlideDelegate
- (void)animationDidStop:(CAAnimation *)anim finished:(BOOL)flag { void (^d)(void) = self.done; self.done = nil; if (d) d(); }
@end

// A picture on the strip at r: in a clip of that size, scaled to fill it from its centre (one taken in the other orientation still covers it).
static void DMMSWSlPut(UIView *pic, CGRect r) {
    UIView *clip = [[UIView alloc] initWithFrame:r];
    clip.clipsToBounds = YES; clip.userInteractionEnabled = NO; clip.backgroundColor = [UIColor blackColor];
    clip.layer.allowsGroupOpacity = !DMTestFlag("/tmp/msw-nogroupop");   // (Reduce Motion fades a clip in over the other: as one picture, see DMMSWSlBegin)
    [pic removeFromSuperview];
    pic.transform = CGAffineTransformIdentity; pic.alpha = 1;
    CGSize s = pic.bounds.size;
    CGFloat k = MAX(r.size.width / MAX(1.0, s.width), r.size.height / MAX(1.0, s.height));
    if (fabs(k - 1.0) > 0.001) pic.transform = CGAffineTransformMakeScale(k, k);
    pic.center = CGPointMake(r.size.width / 2.0, r.size.height / 2.0);
    [clip addSubview:pic];
    [gMSWSlStrip addSubview:clip];
}
// Gone at once: the pictures go back to whoever keeps them (thumbnails), the portals are let go, the layer window hides (unless the view is up).
static void DMMSWSlDrop(void) {
    if (!gMSWSlRoot) return;
    gMSWSlGen++;
    [gMSWSlStrip.layer removeAllAnimations];
    UIView *pics[3] = { gMSWSlOld, gMSWSlSide[0], gMSWSlSide[1] };
    for (int i = 0; i < 3; i++) if (pics[i]) { [pics[i] removeFromSuperview]; pics[i].transform = CGAffineTransformIdentity; pics[i].alpha = 1; }
    for (UIView *p in gMSWSlMore.allValues) { [p removeFromSuperview]; p.transform = CGAffineTransformIdentity; p.alpha = 1; }
    for (UIView *p in gMSWSlPortals) DMMSWPortalLetGo(p);
    gMSWSlPortals = nil; gMSWSlMore = nil; gMSWSlPlaces = nil; gMSWSlSpT0 = 0; gMSWSlSpFade = NO;
    [gMSWSlRoot removeFromSuperview];
    gMSWSlRoot = nil; gMSWSlStrip = nil; gMSWSlOld = nil; gMSWSlSide[0] = gMSWSlSide[1] = nil;
    if (!gMSWOpen) gMSWWindow.hidden = YES;
    DMMSWSessionEndSoon();
}
// The layer window shown -- measured on the M1, the render server drew no frame for ~13 ms after the window came up in the frame the motion began
// in; so a gesture that may become a slide shows it (empty, touches going through) when it begins, and a slide from rest starts moving a frame
// after its window is up (gMSWSlFresh).
static BOOL DMMSWLayerUp(BOOL interactive) {
    UIWindow *w = DMMSWLayer();
    if (!w) return NO;
    w.userInteractionEnabled = interactive;
    if (w.hidden) { w.hidden = NO; gMSWSlFresh = YES; DMMSWAsync(^{ gMSWSlFresh = NO; }); }
    return YES;
}
// The slide comes up: the left desktop's picture covers the screen; the pictures of the desktops on its left and right (nil: none) wait beside it.
static BOOL DMMSWSlBegin(UIView *old, UIView *leftPic, UIView *rightPic) {
    UIWindow *w = DMMSWLayer();
    if (!w || !old) return NO;
    DMMSWSlDrop();
    DMMSWLayerUp(YES);
    UIView *host = w.rootViewController.view ?: w;
    UIView *root = [UIView new];
    root.userInteractionEnabled = YES;                 // (touches wait until the slide is over)
    root.backgroundColor = [UIColor blackColor];       // (what shows past the last desktop, under the rubber band)
    // (faded as ONE picture: SpringBoard's layers do not composite a subtree as a group by default -- the reveal's fade showed the black backgrounds
    //  under the pictures through them, the screen dipping ~35% darker mid-fade on every switch; K-1 / K-3, M1 8 Oct)
    root.layer.allowsGroupOpacity = !DMTestFlag("/tmp/msw-nogroupop");
    [host insertSubview:root atIndex:0];               // (under the Mac Switcher's view while that fades away)
    DMMSWTurnIn(w, root);
    CGRect b = root.bounds;
    UIView *strip = [[UIView alloc] initWithFrame:b];
    strip.userInteractionEnabled = NO;
    [root addSubview:strip];
    gMSWSlRoot = root; gMSWSlStrip = strip; gMSWSlW = b.size.width; gMSWSlGen++;
    gMSWSlOld = old; DMMSWSlPut(old, b);
    gMSWSlFadeTop = old.superview;   // (Reduce Motion: it shows; the coming one fades in over it)
    if (leftPic && leftPic != old) { gMSWSlSide[0] = leftPic; DMMSWSlPut(leftPic, CGRectOffset(b, -gMSWSlW, 0)); }
    if (rightPic && rightPic != old && rightPic != leftPic) { gMSWSlSide[1] = rightPic; DMMSWSlPut(rightPic, CGRectOffset(b, gMSWSlW, 0)); }
    DMMSWSlShared(old);   // (only a picture drawn from parts takes them: the left desktop drawn from its parts, DMMSWLeftFromParts)
    if (gMSWSlSide[0]) DMMSWSlShared(gMSWSlSide[0]);
    if (gMSWSlSide[1]) DMMSWSlShared(gMSWSlSide[1]);
    DMMSWRecTrack(strip);
    return YES;
}
// (DMMSWSpringTime / DMMSWSpringQuiet / DMMSWSpringE / DMMSWSpringU: the critically damped spring's settling time, slow tail, position and
//  speed -- MSWSlideMath.h)
static CGFloat DMMSWSlOffsetNow(void) {
    CALayer *pl = gMSWSlStrip.layer.presentationLayer;
    return pl ? pl.transform.m41 : gMSWSlStrip.transform.tx;
}
static void DMMSWSlSetOffset(CGFloat o) {
    if (!gMSWSlStrip) return;
    gMSWSlStrip.transform = CGAffineTransformMakeTranslation(o, 0);   // (outside an animation block: a UIView change is not animated)
}
// The picture k screens from the left desktop's on the strip (0: the left desktop's own, -1 / +1 the ones beside it), or nil.
static UIView *DMMSWSlPicAt(NSInteger k) {
    if (k == 0) return gMSWSlOld;
    if (k == -1 || k == 1) return gMSWSlSide[k > 0 ? 1 : 0];
    return gMSWSlMore[@(k)];
}
// The slide's speed along x now (points per second), read from its spring's equation (critically damped: e(t) = (e0 + (u0 + w e0) t) e^-wt, so
// e'(t) = (u0 - w (u0 + w e0) t) e^-wt); 0 when nothing moves.
static CGFloat DMMSWSlSpeedNow(void) {
    if (!gMSWSlStrip || gMSWSlSpT0 <= 0 || gMSWSlSpFade) return 0;
    double t = CACurrentMediaTime() - gMSWSlSpT0;
    if (t < 0) return gMSWSlSpU0;   // (it begins a frame later: still its start)
    double u = DMMSWSpringU(gMSWSlSpE0, gMSWSlSpU0, gMSWSlSpW, t);
    return isfinite(u) ? (CGFloat)u : 0;
}
// The slide goes to the desktop k screens from the left one: +1 = the desktop on the right comes (the strip moves left by a screen), -1 = the
// one on the left, 0 = back; further after a redirect (DMMSWSwRedirect puts that desktop's picture on the strip first). v: the speed along x it
// starts with (points per second): the fingers' at a lift, the running slide's for a redirect, so the desktop neither jumps nor stops. A
// critically damped spring overshoots only when it starts towards its end faster than omega x the distance; such a start gets a stiffer spring
// instead (it lands sooner, still without overshoot). Reduce Motion: the coming picture fades in over the one that shows, nothing moves.
static CGFloat gMSWSlMaxAway = 900.0;   // (how fast the slide may start away from its end: a lift's flick back a short way; a redirect's turn more)
static void DMMSWSlFinishTo(NSInteger k, CGFloat v, void (^landed)(void)) {
    UIView *strip = gMSWSlStrip;
    if (!strip) { if (landed) landed(); return; }
    NSUInteger gen = gMSWSlGen, fin = ++gMSWSlFinGen;
    void (^land)(void) = ^{ if (gen != gMSWSlGen || fin != gMSWSlFinGen) return; gMSWSlSpT0 = 0; DMMSWMark(@"slide end"); if (landed) landed(); };
    UIView *in = DMMSWSlPicAt(k);
    if (k && !in) { k = 0; in = gMSWSlOld; }
    CGFloat target = -k * gMSWSlW;
    if (MSBReduceMotion()) {   // (a cross-fade: the coming picture's clip on top, fading in over what shows now; one that shows already: no change)
        [strip.layer removeAllAnimations];
        strip.transform = CGAffineTransformIdentity;
        gMSWSlSpT0 = 0; gMSWSlSpFade = YES;
        UIView *inClip = in.superview;
        if (!inClip || inClip == gMSWSlFadeTop) { land(); return; }
        inClip.frame = strip.bounds;
        [inClip.layer removeAllAnimations];
        inClip.alpha = 0;
        [strip bringSubviewToFront:inClip];
        gMSWSlFadeTop = inClip;
        DMMSWMark(@"slide start (cross-fade)");
        gMSWSlQuietAt = CACurrentMediaTime() + kMSBRMDuration * 0.7;
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{ inClip.alpha = 1; } completion:^(BOOL f) { land(); }];
        return;
    }
    gMSWSlSpFade = NO;
    CGFloat from = DMMSWSlOffsetNow(), d = target - from;
    [strip.layer removeAnimationForKey:@"msw.slide"]; [strip.layer removeAnimationForKey:@"msw.catch"];
    strip.transform = CGAffineTransformMakeTranslation(target, 0);
    gMSWSlQuietAt = CACurrentMediaTime();
    if (fabs(d) < 0.5) { gMSWSlSpT0 = 0; land(); return; }
    CGFloat toward = v * (d > 0 ? 1.0 : -1.0);   // (> 0: the fingers were moving towards the end)
    CGFloat omega = kMSWSlideOmega;
    if (toward > 0) omega = MIN(42.0, MAX(omega, toward / (0.9 * fabs(d))));
    else toward = MAX(toward, -gMSWSlMaxAway);   // (moving away from it: a short way on, then back -- never flung)
    CASpringAnimation *a = [CASpringAnimation animationWithKeyPath:@"transform.translation.x"];
    a.mass = 1.0; a.stiffness = omega * omega; a.damping = 2.0 * omega;
    a.initialVelocity = toward / fabs(d);        // (in distances per second, as Core Animation's springs take it)
    a.fromValue = @(from); a.toValue = @(target);
    a.duration = DMMSWSpringTime(from - target, toward * (d > 0 ? 1.0 : -1.0), omega);   // (the speed the spring starts with, along x)
    BOOL fresh = gMSWSlFresh;
    if (fresh) { a.beginTime = [strip.layer convertTime:CACurrentMediaTime() fromLayer:nil] + 1.0 / 120.0; a.fillMode = kCAFillModeBackwards; }   // (the window came up this frame)
    gMSWSlQuietAt = CACurrentMediaTime() + (fresh ? 1.0 / 120.0 : 0) + DMMSWSpringQuiet(from - target, toward * (d > 0 ? 1.0 : -1.0), omega);
    gMSWSlSpT0 = CACurrentMediaTime() + (fresh ? 1.0 / 120.0 : 0); gMSWSlSpE0 = from - target; gMSWSlSpU0 = toward * (d > 0 ? 1.0 : -1.0); gMSWSlSpW = omega;
    DMMSWSlideDelegate *dl = [DMMSWSlideDelegate new];
    dl.done = land;
    a.delegate = dl;
    [strip.layer addAnimation:a forKey:@"msw.slide"];
    [CATransaction flush];   // (to the render server now: SpringBoard's own work in this turn -- a gesture's end runs ~50 ms -- must not hold the start back)
    DMMSWMark([NSString stringWithFormat:@"slide start (to %+ld, %.0f -> %.0f pt, %.0f pt/s, omega %.1f, %.0f ms%@)", (long)k, from, target, v, omega, a.duration * 1000.0, gMSWSlFresh ? @", a frame after its window" : @""]);
}
static void DMMSWSlFinish(NSInteger side, CGFloat v, void (^landed)(void)) { DMMSWSlFinishTo(side, v, landed); }   // (one desktop either way, or back)
// The slide has landed and the live screen under it is drawn: the slide fades to it and goes.
static void DMMSWSlReveal(NSTimeInterval fade, void (^done)(void)) {
    UIView *root = gMSWSlRoot;
    if (!root) { if (done) done(); return; }
    NSUInteger gen = gMSWSlGen;
    DMMSWMark(@"reveal");
    root.userInteractionEnabled = NO;
    [UIView animateWithDuration:fade delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ root.alpha = 0; } completion:^(BOOL f) {
        if (gen == gMSWSlGen) DMMSWSlDrop();
        DMMSWMark(@"revealed");
        if (done) done();
    }];
}

// No picture of the coming desktop (Stage Manager: a desktop not seen since the respring): once the live screen shows the coming desktop, live
// portals of the screen's windows take the place of its picture beside the left one, and the slide goes there.
static void DMMSWSlLive(NSInteger side, CGFloat v, void (^done)(void)) {
    if (!gMSWSlRoot || !side) { DMMSWSlDrop(); if (done) done(); return; }
    CGRect b = gMSWSlRoot.bounds;
    UIView *fresh = [[UIView alloc] initWithFrame:b];
    fresh.backgroundColor = [UIColor blackColor]; fresh.userInteractionEnabled = NO;
    for (UIWindow *sw in DMMSWScreenWindows()) {
        CGRect r = CGRectNull;
        UIView *p = DMMSWPortalInPlace(sw, gMSWSlRoot, fresh, &r);
        if (!p) continue;
        [gMSWPortals removeObjectIdenticalTo:p];
        if (!CGRectEqualToRect(CGRectIntegral(CGRectInset(r, 0.5, 0.5)), CGRectIntegral(CGRectInset(b, 0.5, 0.5)))) { DMMSWPortalLetGo(p); continue; }
        if (!gMSWSlPortals) gMSWSlPortals = [NSMutableArray array];
        [gMSWSlPortals addObject:p];
    }
    int k = side > 0 ? 1 : 0;
    if (gMSWSlSide[k]) { [gMSWSlSide[k].superview removeFromSuperview]; [gMSWSlSide[k] removeFromSuperview]; gMSWSlSide[k].transform = CGAffineTransformIdentity; }
    gMSWSlSide[k] = fresh;
    DMMSWSlPut(fresh, CGRectOffset(b, side * gMSWSlW, 0));
    DMMSWSlFinish(side, v, ^{ DMMSWSlDrop(); if (done) done(); });
}

// The left desktop's picture for a switch: the one from when the Mac Switcher opened (a switch from its strip -- a picture taken now would have to
// wait for the screen to be drawn again without the view, ~80 ms of SpringBoard's main thread on the M1), the one from the start of the gesture
// (the card SpringBoard moved during the gesture is not in it), or the screen now.
// The screen as it is drawn now WITHOUT the Mac Switcher's own window: UIKit's -[UIScreen _snapshotExcludingWindows:withRect:] (checked; 15.6.1:
// @@:@{CGRect}), the call -snapshotViewAfterScreenUpdates: is built on. The desktop under the open view, e.g. once a window was dragged away from
// it (the picture from when the view opened still shows that window). nil when UIKit has no such call.
// The windows such a picture leaves out: ours -- and SpringBoard's root scene window (UIRootSceneWindow, level 0; 16.7.7, 17.5.1, 18.5). SpringBoard's
// own window scene stands in it, so the render server draws our window a second time through it: from the window's own context, so blown up to
// pixels and without the view's turn (this window class stays upright while the iPad lies in landscape), behind the apps' windows. The bar, the Dock
// and the windows of that picture were right, and between them stood pieces of the open Mac Switcher -- a turned tile of the strip looked like a
// portrait desktop --: kept as the left desktop's tile and shown again as the cover while that desktop came back (KT, iPadOS 18.5, 25 Dec; 17.5.1
// at the first try). Every other window is in UIKit's list itself (it draws the listed ones: kCASnapshotModeIncludeContextList).
static NSArray<UIWindow *> *DMMSWPicSkip(UIScreen *s) {
    NSMutableArray<UIWindow *> *skip = [NSMutableArray array];
    if (gMSWWindow) [skip addObject:gMSWWindow];
    Class root = DMTestFlag("/tmp/msw-rootscene") ? Nil : objc_getClass("UIRootSceneWindow");   // (debug: that window in it, as before)
    if (root) for (UIWindow *w in DMAllWindows()) if ([w isKindOfClass:root] && w.screen == s) [skip addObject:w];
    return skip;
}
static BOOL DMMSWOpenShotWithoutViewOK(void);   // (UIKit has the call: looked up once, with the open picture below -- 245c, review 250 F-7)
static UIView *DMMSWScreenWithoutView(void) {
    UIScreen *s = DMMSWScreen();   // (the display the view is on)
    if (!DMMSWOpenShotWithoutViewOK()) return nil;
    UIView *v = nil;
    @try { v = ((id (*)(id, SEL, id, CGRect))objc_msgSend)(s, NSSelectorFromString(@"_snapshotExcludingWindows:withRect:"), DMMSWPicSkip(s), s.bounds); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] screen picture without the view threw %@", e]); v = nil; }
    return [v isKindOfClass:[UIView class]] ? v : nil;
}
// The left desktop's picture kept from the view's opening or the gesture's start (nil: none fits -- DMMSWSwitchRun asks for the screen then).
static UIView *DMMSWLeftPictureKept(BOOL wasOpen, NSString **src) {
    CGSize screen = DMMSWScreen().bounds.size;
    UIView *pic = nil;
    if (wasOpen && gMSWOpenShot && gMSWOpenShotId == DMMSWCurId() && CGSizeEqualToSize(gMSWOpenShot.bounds.size, screen)) { pic = gMSWOpenShot; *src = @"when the Mac Switcher opened"; }
    else if (!wasOpen && gMSWLiftPic && CACurrentMediaTime() - gMSWLiftPicAt < 2.0 && gMSWLiftPicId == DMMSWCurId() && CGSizeEqualToSize(gMSWLiftPic.bounds.size, screen)) { pic = gMSWLiftPic; *src = @"when the gesture began"; }
    DMMSWOpenShotDrop(); gMSWLiftPic = nil;
    return pic;
}
// The screen now, the waiting way (only where no picture can be asked without waiting): with the view open, the screen under it, and where UIKit gives
// none, that desktop drawn from its parts, never kept as its tile (a plain picture of the screen has the view itself in it).
static UIView *DMMSWLeftPictureNow(BOOL wasOpen, NSString **src) {
    UIView *pic = nil;
    if (wasOpen) {
        pic = DMMSWScreenWithoutView();
        *src = pic ? @"now, without the view" : @"drawn from its parts (no picture without the view)";
        if (!pic) { pic = DMMSWDeskPicture(gMSWCur, DMMSWScreen().bounds); if (pic) objc_setAssociatedObject(pic, kMSWNotKeptKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return pic;
    }
    DMMSWSpanBegin(); pic = [DMMSWScreen() snapshotViewAfterScreenUpdates:NO]; DMMSWSpanEnd(@"left picture (the screen now)"); *src = @"now";
    return pic;
}
// Stage Manager's switch (MacSwitcherSM.h): the kept picture, else the screen now the waiting way -- as before (the iPad 2's path is not changed here).
static UIView *DMMSWLeftPicture(BOOL wasOpen) {
    NSString *src = nil;
    UIView *pic = DMMSWLeftPictureKept(wasOpen, &src);
    if (!pic) pic = DMMSWLeftPictureNow(wasOpen, &src);
    DMMSWMark([NSString stringWithFormat:@"left picture: %@", src]);
    return pic;
}
// The Mac Switcher's view, open when a switch starts from it: it fades away over the slide instead of vanishing (its thumbnails stay live until it
// is gone: the windows change under the slide only after it, DMMSWSwitchRun).
static void DMMSWCloseUnderSlide(void) {
    DMMSWDropFinishNow();
    DMMSWDragReset();   // (a drag in the view goes with it)
    UIView *vr = gMSWRoot;
    NSArray *portals = gMSWPortals;
    gMSWPortals = nil; gMSWTiles = nil; gMSWHilite = nil; gMSWRoot = nil;
    gMSWStrip = nil; gMSWStripPortals = nil; gMSWDeskClips = nil; gMSWDeskLabels = nil; gMSWPlusView = nil;
    gMSWOpen = NO; gMSWClosing = NO; gMSWTurnAt = 0;
    [gMSWQuitHere removeAllObjects];   // (the apps quit from this view: their marks end with it, as in DMMSWTeardown -- kept, the next view over such an
                                       //  app stayed at a Home by the gesture or that app quitting by itself; 1.8.8.4 review)
    for (UIGestureRecognizer *g in [vr.gestureRecognizers copy]) [vr removeGestureRecognizer:g];
    DMMSWFocus(NO);
    DMMenuKeyboardOrder();
    if (!vr) return;
    vr.userInteractionEnabled = NO;
    // (the view fades over the slide as one picture, see DMMSWSlBegin -- not over the live blur: a blur inside a group drawn off screen sees
    //  nothing behind the group and went flat for the fade; that background is used only when the wallpaper can't be read. 1.4.1 logic test L-3)
    vr.layer.allowsGroupOpacity = !DMTestFlag("/tmp/msw-nogroupop") && ![objc_getAssociatedObject(vr, kMSWLiveBlurKey) boolValue];
    [vr.superview bringSubviewToFront:vr];
    [UIView animateWithDuration:kMSWViewFade delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ vr.alpha = 0; } completion:^(BOOL f) {
        for (UIView *p in portals) DMMSWPortalLetGo(p);
        [vr removeFromSuperview];
        DMLog([NSString stringWithFormat:@"[macswitcher] closed under the slide: %lu portals let go", (unsigned long)portals.count]);
    }];
}

// ---- a full-screen app's change under the slide, without SpringBoard's animations (F8, 7 Oct) ----
// A switch that sends the left desktop's full-screen app Home, or opens the coming desktop's again, did it the way a user does: a simulated Home
// press (DMMinimize: -[SpringBoard _simulateHomeButtonPressWithCompletion:]) and a launch (DMOpenFullScreen). Both play SpringBoard's own ~0.5 s
// animations: unseen under the slide, yet their set-up held the main thread 25-47 ms at the slide's start (frames of 43-125 ms, the M1's F8
// measurements) and the reveal waited 0.2-0.3 s after the landing for them to end. As nothing of them can be seen under the slide, the same
// workspace transitions are asked for, as SpringBoard itself builds them -- read on the M1 (debug probe /tmp/msw-wsprobe): the Home press asks
// SBMainWorkspace for a request whose application context's activating entity is an SBHomeScreenEntity, a launch for one with the app's scene
// entity in the primary layout role (-requestTransitionWithBuilder:) -- with the animation off (-setAnimationDisabled:YES). (A context asking only
// for the Home Screen's environment mode was taken, yet left the app in front and the Home Screen half shown.) One transition when both happen:
// the left app goes, the coming one comes. Each class and method is type-checked once; anything missing, a request SpringBoard does not take, or
// one that has not changed the front app when the slide has landed (DMMSWSwChange): the animated way, as before (also with the debug flag
// /tmp/msw-animfs, for comparisons).
static int gMSWQuietOK = -1;
static BOOL DMMSWQuietOK(void) {
    if (gMSWQuietOK >= 0) return gMSWQuietOK;
    // (read and verified on iPadOS 15.6.1, the M1 -- SpringBoard's own requests with the debug probe, the switches measured. 16 and 17 keep the
    //  animated way until the same is read there: then this line lets them in)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 15) { gMSWQuietOK = 0; DMLog(@"[macswitcher] a full-screen app's change under the slide: the animated way (without animation only on iPadOS 15 so far)"); return NO; }
    NSMutableArray *missing = [NSMutableArray array];
    Class ws = objc_getClass("SBMainWorkspace"), rq = objc_getClass("SBMainWorkspaceTransitionRequest"), cx = objc_getClass("SBWorkspaceApplicationSceneTransitionContext");
    Class en = objc_getClass("SBDeviceApplicationSceneEntity"), ac = objc_getClass("SBApplicationController"), he = objc_getClass("SBHomeScreenEntity");
    Method wsShared = ws ? class_getClassMethod(ws, NSSelectorFromString(@"sharedInstance")) : NULL, acShared = ac ? class_getClassMethod(ac, NSSelectorFromString(@"sharedInstance")) : NULL;
    if (!wsShared || ![DMMSWBareTypes(method_getTypeEncoding(wsShared)) isEqualToString:@"@@:"] || !DMMSWHasMethod(ws, @"requestTransitionWithBuilder:", @"B@:@?")) [missing addObject:@"-[SBMainWorkspace requestTransitionWithBuilder:]"];
    if (!DMMSWHasMethod(rq, @"modifyApplicationContext:", @"v@:@?") || !DMMSWHasMethod(rq, @"setEventLabel:", @"v@:@")) [missing addObject:@"the request's -modifyApplicationContext: / -setEventLabel:"];
    if (!DMMSWHasMethod(cx, @"setAnimationDisabled:", @"v@:B")) [missing addObject:@"-setAnimationDisabled:"];
    if (!DMMSWHasMethod(cx, @"setActivatingEntity:", @"v@:@")) [missing addObject:@"-setActivatingEntity:"];
    if (!DMMSWHasMethod(he, @"init", @"@@:") || ![he isSubclassOfClass:objc_getClass("SBWorkspaceEntity")]) [missing addObject:@"SBHomeScreenEntity"];
    if (!DMMSWHasMethod(cx, @"setEntity:forLayoutRole:", @"v@:@q")) [missing addObject:@"-setEntity:forLayoutRole:"];
    if (!DMMSWHasMethod(en, @"initWithApplicationForMainDisplay:", @"@@:@")) [missing addObject:@"-[SBDeviceApplicationSceneEntity initWithApplicationForMainDisplay:]"];
    if (!acShared || ![DMMSWBareTypes(method_getTypeEncoding(acShared)) isEqualToString:@"@@:"] || !DMMSWHasMethod(ac, @"applicationWithBundleIdentifier:", @"@@:@")) [missing addObject:@"SBApplicationController"];
    gMSWQuietOK = missing.count == 0;
    DMLog(gMSWQuietOK ? @"[macswitcher] a full-screen app's change under the slide: without SpringBoard's animations (workspace transitions with the animation off)"
                      : [NSString stringWithFormat:@"[macswitcher] a full-screen app's change under the slide: the animated way (missing here: %@)", [missing componentsJoinedByString:@", "]]);
    return gMSWQuietOK;
}
static BOOL DMMSWQuietOn(void) { return DMMSWQuietOK() && !DMTestFlag("/tmp/msw-animfs"); }
static NSString *gMSWQuietAsked;   // (what the last windows change asked for without animation: an app, @"" for the Home Screen, nil nothing)
static BOOL gMSWChangeAskedWS = NO;   // (the last windows change asked SpringBoard for a workspace transition: a full-screen app sent Home or opened)
// One workspace transition without animation: the app `open` full screen in front, or (nil) the Home Screen. YES: SpringBoard took it.
static BOOL DMMSWQuietTransition(NSString *open, NSString *why) {
    if (!DMMSWQuietOn()) return NO;
    id entity = nil, home = nil;
    if (!open.length) {
        @try { home = ((id (*)(id, SEL))objc_msgSend)([objc_getClass("SBHomeScreenEntity") alloc], @selector(init)); } @catch (id e) { home = nil; }
        if (!home) { DMLog(@"[macswitcher] the Home Screen: no entity for it -- the animated way"); return NO; }
    } else {
        id app = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), open);
        @try { entity = app ? ((id (*)(id, SEL, id))objc_msgSend)([objc_getClass("SBDeviceApplicationSceneEntity") alloc], NSSelectorFromString(@"initWithApplicationForMainDisplay:"), app) : nil; } @catch (id e) { entity = nil; }
        if (!entity) { DMLog([NSString stringWithFormat:@"[macswitcher] %@: no scene entity for it -- the animated way", open]); return NO; }
    }
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    __block BOOL wrote = NO;
    BOOL taken = NO;
    CFTimeInterval t0 = CACurrentMediaTime();
    void (^builder)(id) = ^(id req) {
        ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"setEventLabel:"), @"MacSwitcherDesktopSwitch");
        ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"modifyApplicationContext:"), ^(id ctx) {
            @try {
                if (entity) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, NSSelectorFromString(@"setEntity:forLayoutRole:"), entity, 1);   // (as a launch: the primary role)
                else ((void (*)(id, SEL, id))objc_msgSend)(ctx, NSSelectorFromString(@"setActivatingEntity:"), home);   // (as the Home press: the Home Screen activating)
                ((void (*)(id, SEL, BOOL))objc_msgSend)(ctx, NSSelectorFromString(@"setAnimationDisabled:"), YES);
                wrote = YES;
            } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] the transition's context refused: %@", e.reason]); }
        });
    };
    gForceFullScreenLaunch = YES;   // (our own launch hooks leave the app full screen, should one see it)
    @try { taken = ((BOOL (*)(id, SEL, id))objc_msgSend)(ws, NSSelectorFromString(@"requestTransitionWithBuilder:"), builder); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] the workspace refused the transition: %@", e.reason]); taken = NO; }
    gForceFullScreenLaunch = NO;
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ without animation (%@): %@ (%.1f ms)", open ? [NSString stringWithFormat:@"%@ full screen", open] : @"the Home Screen", why,
        taken && wrote ? @"taken" : [NSString stringWithFormat:@"NOT taken (taken %d, written %d) -- the animated way", taken, wrote], (CACurrentMediaTime() - t0) * 1000]);
    return taken && wrote;
}

// The windows change under the slide (Aerial, Zetsu, MilkyWay4 / no engine): the left desktop's full-screen app stays there (Home now, opened again with its
// desktop), the keyboard and Finder's windows let go, Fit to Window per desktop, then every window where its record says. Returns the app that
// is to be full screen on the coming desktop (nil: none).
static NSString *DMMSWChangeDesktop(NSUInteger from, NSUInteger to) {
    NSInteger fromId = gMSWDesks[from].integerValue, toId = gMSWDesks[to].integerValue;
    SBApplication *front = DMFrontApp();
    NSString *leaving = nil;   // (the left desktop's full-screen app, sent Home at the end without animation -- with the coming one's, one transition)
    gMSWQuietAsked = nil; gMSWChangeAskedWS = NO;
    if (front && DMFullScreenAppInFront() && !DMSwitcherVisible() && [front bundleIdentifier].length) {
        NSString *fb = [front bundleIdentifier];
        gMSWFullScreen[[@(fromId) stringValue]] = fb;
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full screen on %@: it stays there", fb, DMMSWDeskName(from)]);
        // (an app full screen here has no window anywhere -- iPadOS's own App Switcher, a card of a window away on another desktop, gave it the full
        //  screen and Aerial took its window away -- so its window record goes: kept, it opened the app again as a window on that desktop, whose
        //  full-screen record here then took it back, to and fro at every switch, M1 7 Oct)
        BOOL hasWindow = NO;
        for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:fb]) { hasWindow = YES; break; }
        if (gMSWWinDesk[fb] && !hasWindow) {
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full screen now: its window record of desktop id %@ is forgotten", fb, gMSWWinDesk[fb]]);
            [gMSWWinDesk removeObjectForKey:fb]; [gMSWWinFrame removeObjectForKey:fb]; [gMSWWinShots removeObjectForKey:fb];
        }
        if (DMMSWQuietOn()) leaving = fb;   // (Home without animation, at the end)
        else DMMinimize();                  // (the animated way, where it always was)
        gMSWChangeAskedWS = YES;
    }
    if (gNativeActive) DMNativeSetActive(nil);
    DMResignWindowedKeyboards(nil);
    CGSize screen = [UIScreen mainScreen].bounds.size;
    if (!gMSWLeftSize) gMSWLeftSize = [NSMutableDictionary dictionary];
    gMSWLeftSize[[@(fromId) stringValue]] = NSStringFromCGSize(screen);
    // Fit to Window per desktop (owner's decision): the left desktop keeps its group, the new one's comes back
    if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];
    gMSWFit[[@(fromId) stringValue]] = @{@"group": [gFitGroup copy] ?: @[], @"slots": [gFitSlots copy] ?: @{}, @"free": [gFreeWindows allObjects] ?: @[], @"fitOn": @(DMFitEnabled())};
    NSDictionary *fit = gMSWFit[[@(toId) stringValue]];
    [gMSWFit removeObjectForKey:[@(toId) stringValue]];
    gFitGroup = [NSMutableArray array]; gFitSlots = [NSMutableDictionary dictionary]; [gFreeWindows removeAllObjects];
    if ([fit[@"group"] isKindOfClass:[NSArray class]]) for (id b in fit[@"group"]) if ([b isKindOfClass:[NSString class]]) [gFitGroup addObject:b];
    if ([fit[@"slots"] isKindOfClass:[NSDictionary class]]) for (id b in fit[@"slots"]) if ([b isKindOfClass:[NSString class]] && [fit[@"slots"][b] isKindOfClass:[NSString class]]) gFitSlots[b] = fit[@"slots"][b];
    if ([fit[@"free"] isKindOfClass:[NSArray class]]) for (id b in fit[@"free"]) if ([b isKindOfClass:[NSString class]]) { if (!gFreeWindows) gFreeWindows = [NSMutableSet set]; [gFreeWindows addObject:b]; }
    gMSWCur = to;
    DMMSWMark(@"change: full screen, keyboard, Fit saved");
    DMMSWRelaunchClosed();   // (before DMMSWApply, which forgets the current desktop's records without a window)
    gMSWSwitching = NO; DMMSWApply(); gMSWSwitching = YES;
    DMMSWMark(@"change: windows applied");
    // (Fit to Window switched on while this desktop was away -- its arrangement was kept with Fit off, so it names no window, or only one dragged
    //  here since: its other windows join its tiles now, up to Fit's four, as the desktop on screen's did when Fit came on. Kept, a window dragged
    //  here filled the desktop over the window already there, 1.4 logic test)
    if (DMFitEnabled() && ![fit[@"fitOn"] boolValue]) {
        NSMutableArray<NSString *> *joined = [NSMutableArray array];
        for (UIView *st in DMAerialStagesAll()) {
            NSString *b = DMStageBundle(st);
            if (gFitGroup.count >= 4) break;
            if (!b.length || gMSWWinDesk[b].integerValue != toId || [gFitGroup containsObject:b] || [gFreeWindows containsObject:b] || !DMStageTakesPartInFit(st)) continue;
            [gFitGroup addObject:b]; [joined addObject:b];
        }
        if (joined.count) {
            if (gFitGroup.count >= 2) DMAssignDefaultSlots();
            DMLog([NSString stringWithFormat:@"[macswitcher] Fit to Window came on while %@ was away: %@ join%@ its tiles", DMMSWDeskName(to), [joined componentsJoinedByString:@", "], joined.count == 1 ? @"s" : @""]);
        }
    }
    // (Fit to Window's own rule: a tiled window left alone fills the space -- one whose other tiles went while its desktop was away. A window dragged
    //  alone onto "+" or onto an empty desktop is given "fill" by DMMSWFitMove (it kept the quarter it had, F4 7 Oct). A window that was opened
    //  alone there and never tiled has no tile: it keeps its size, as with Stage Manager (it filled the desktop after a switch away and back, 24 Oct))
    if (DMFitEnabled() && gFitGroup.count == 1 && gFitSlots[gFitGroup[0]] && ![gFitSlots[gFitGroup[0]] isEqualToString:@"fill"]) gFitSlots = [@{ gFitGroup[0]: @"fill" } mutableCopy];
    NSString *leftAt = gMSWLeftSize[[@(toId) stringValue]];
    if (leftAt && !CGSizeEqualToSize(CGSizeFromString(leftAt), screen) && CGSizeFromString(leftAt).width > 1) {   // (turned while away: its windows are arranged
        CGSize was = CGSizeFromString(leftAt);                                                                    //  for the new shape, as a turn arranges the shown ones)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ was left at %@, the screen is %@ now: its windows are arranged for the turn", DMMSWDeskName(to), leftAt, NSStringFromCGSize(screen)]);
        DMLayoutNoteHold(2.4);   // (the layouts its windows had when it was left are what the turn puts back: TurnPlace.h, 1.7.4)
        DMMSWAsync(^{ DMRelayoutForOrientation(was, [UIScreen mainScreen].bounds.size); });   // (its Fit group is tiled again there)
    } else if (DMFitEnabled() && gFitGroup.count >= 1 && gFitSlots[gFitGroup[0]]) {   // (its Fit group, tiled again for the screen as it is; a filling one fills)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@'s Fit to Window group (%@) tiled again", DMMSWDeskName(to), [gFitGroup componentsJoinedByString:@", "]]);
        gMoveKeepsOrder = YES; DMApplyGroupSlots(nil); gMoveKeepsOrder = NO;
    }
    NSString *fs = gMSWFullScreen[[@(toId) stringValue]];
    if (fs) {
        [gMSWFullScreen removeObjectForKey:[@(toId) stringValue]];
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ was full screen on %@: opened again", fs, DMMSWDeskName(to)]);
        gMSWChangeAskedWS = YES;
        if (DMMSWQuietTransition(fs, leaving ? [NSString stringWithFormat:@"%@ goes with the same transition", leaving] : @"its desktop came")) gMSWQuietAsked = fs;
        else DMOpenFullScreen(fs);
        DMMSWMark(@"change: the coming full-screen app asked for");
    } else if (leaving) {
        if (DMMSWQuietTransition(nil, [NSString stringWithFormat:@"%@ stays on the left desktop", leaving])) gMSWQuietAsked = @"";
        else DMMinimize();
        DMMSWMark(@"change: the Home Screen asked for");
    }
    DMMSWSave();
    DM_FEATURE_MARK("mac-switcher-desktops");
    return fs;
}

// SpringBoard is between transitions: its workspace has no transaction running (the -currentTransaction it keeps, checked once), no switcher shows.
static BOOL DMMSWSpringBoardIdle(void) {
    if (DMSwitcherVisible()) return NO;
    static int has = -1;
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    if (has < 0 && ws) { has = DMMSWHasMethod(object_getClass(ws), @"currentTransaction", @"@@:"); DMLog([NSString stringWithFormat:@"[macswitcher] SpringBoard's workspace transaction %@", has ? @"is watched for the reveal" : @"cannot be asked: the reveal waits for still frames only"]); }
    return has <= 0 || DMCall(ws, @"currentTransaction") == nil;
}
// What the live screen under the slide shows now, as far as it can move: the front app, Aerial's layer, the current desktop's windows, Finder's
// windows and the full-screen app's view -- where they are drawn (presentation layers) and how opaque. The same string 3 frames running = still.
static NSString *DMMSWDrawnState(UIView *fsView) {
    NSMutableString *s = [NSMutableString stringWithFormat:@"%@|", [DMFrontApp() bundleIdentifier] ?: @"-"];
    void (^add)(UIView *) = ^(UIView *v) {
        CALayer *pl = v.layer.presentationLayer ?: v.layer;
        [s appendFormat:@"%.0f,%.0f,%.0f,%.0f,%.2f,%d;", pl.position.x, pl.position.y, pl.bounds.size.width, pl.bounds.size.height, pl.opacity, v.hidden];
    };
    UIWindow *al = DMActiveEngine() != DMEngineNone ? DMWindowLayer() : nil;
    if (al) add(al);
    for (UIView *st in DMAerialStages()) add(st);
    for (DMNativeWindow *w in gNativeWindows) add(w);
    if (fsView.window) add(fsView);
    return s;
}
// Aerial hides its whole layer while SpringBoard's switcher is up (a gesture shows it for a moment) and shows it again afterwards: when the desktop
// has windows to show, its layer must be up again. MilkyWay4's layer and Zetsu's windows (each one a window of its own) are faded out for the
// switcher the same way by us (DMZetsuSwitcherCheck): faded in again too.
static BOOL DMMSWWindowsShown(void) {
    DMEngine e = DMActiveEngine();
    if (e != DMEngineAerial && e != DMEngineMilkyWay && e != DMEngineZetsu) return YES;
    BOOL any = NO;
    for (UIView *st in DMAerialStages()) {
        if (st.hidden || DMStageMinimized(st)) continue;
        any = YES;
        if (e != DMEngineZetsu) break;
        CALayer *zl = st.layer.presentationLayer ?: st.layer;
        if (zl.opacity < 0.95) return NO;
    }
    if (e == DMEngineZetsu) return YES;
    UIWindow *l = any ? DMWindowLayer() : nil;
    if (!l) return YES;
    CALayer *pl = l.layer.presentationLayer ?: l.layer;
    return !l.hidden && pl.opacity > 0.95;
}
// Waits (each frame, at most 1.2 s after the slide landed) until the live screen is drawn still with what the coming desktop shows -- its
// full-screen app in front (wantFront), or none -- and SpringBoard is idle; then `then` (how: "drawn" or "not settled"). gone (may be nil): the
// wait is over without `then` (a redirect gave the slide another aim, whose own wait ends it).
static void DMMSWWhenDrawn(NSString *wantFront, BOOL (^landed)(void), BOOL (^gone)(void), void (^then)(NSString *how)) {
    __block NSString *before = nil;
    __block int still = 0, frames = 0;
    __block CFTimeInterval landedAt = 0;
    __block UIView *fsView = nil;
    __block void (^poll)(void);
    void (^p)(void) = ^{
        if (gone && gone()) { poll = nil; return; }
        frames++;
        BOOL frontOK = wantFront ? ([[DMFrontApp() bundleIdentifier] isEqualToString:wantFront] && DMFullScreenAppInFront()) : !DMFullScreenAppInFront();
        if (wantFront && frontOK && !fsView) fsView = DMMSWFullScreenView(wantFront, NO);
        NSString *now = DMMSWDrawnState(fsView);
        still = [now isEqualToString:before] ? still + 1 : 0;
        before = now;
        BOOL l = landed();
        if (l && !landedAt) landedAt = CACurrentMediaTime();
        BOOL ready = l && frontOK && still >= 3 && DMMSWSpringBoardIdle() && DMMSWWindowsShown();
        if (!ready && !(landedAt && CACurrentMediaTime() - landedAt > 1.2)) { DMMSWAfter(1.0 / 120.0, poll); return; }
        poll = nil;
        then(ready ? [NSString stringWithFormat:@"drawn after %d frames", frames] : [NSString stringWithFormat:@"not settled after %d frames (front %@, still %d, idle %d, windows shown %d): shown anyway", frames, frontOK ? @"ok" : @"not yet", still, DMMSWSpringBoardIdle(), DMMSWWindowsShown()]);
    };
    poll = p;
    DMMSWAsync(poll);
}

// The switch to the desktop at place `to`: the slide (begun by the fingers -- the tracker --, or here from rest) goes there at speed v; a frame
// later the windows change under it (after the Mac Switcher's view has faded, when it was open); once the slide has landed and the live screen
// is drawn still, the slide fades to it. The left desktop's picture becomes its thumbnail.
static NSUInteger gMSWSwRun = 0;   // (the switch from rest: counted at its start and when it is given up -- a left picture still on its way then brings nothing, DMMSWGiveUpSwitch)
static void DMMSWSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void));
static void DMMSWSwitchGo(NSUInteger to, NSString *why, CGFloat v, void (^done)(void), BOOL fromGesture, CFTimeInterval t0, UIView *old);
static void DMMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void)) { DMMSWSwitchRun(to, why, 0, done); }
static void DMMSWSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void)) {
    DMMSWDropFinishNow();   // (a window dropped in the view a moment ago leaves the screen first)
    if (DMSMEngine() && DMMSWDesktopsHere()) { DMMSWSMSwitchRun(to, why, v, done); return; }   // (Stage Manager: its stages swap, MacSwitcherSM.h)
    BOOL fromGesture = gMSWTrackCommit && gMSWSlRoot != nil;
    if (!DMMSWDesktopsHere() || to >= gMSWDesks.count || to == gMSWCur || gMSWSwitching || gMSWTrack == 2 || (gMSWTrack == 3 && !fromGesture)) {
        DMLog([NSString stringWithFormat:@"[macswitcher] no switch to %lu (%@): %@", (unsigned long)to, why, gMSWSwitching || gMSWTrack ? @"a slide is on its way" : @"no such desktop here"]);
        if (done) done();
        return;
    }
    DMDesktopTypingEnd(@"a desktop switch");   // (1.8.8.1: a name or a sticky note being typed ends first, its typing kept)
    gMSWSwitching = YES;
    NSUInteger run = ++gMSWSwRun;
    CFTimeInterval t0 = CACurrentMediaTime();
    DMMSWRecBegin([NSString stringWithFormat:@"switch (%@)", why]);
    DMMSWMark(@"switch");
    if (fromGesture) { DMMSWSwitchGo(to, why, v, done, YES, t0, gMSWSlOld); return; }
    // the left desktop's picture: kept from the view's opening or the gesture's start; else the screen now, asked without waiting (F5) -- the slide
    // comes up when it is in (typically 5-20 ms; SpringBoard's main thread stays free meanwhile), drawn from its parts if it takes over 0.3 s
    NSString *src = nil;
    UIView *kept = DMMSWLeftPictureKept(gMSWOpen, &src);
    if (kept) { DMMSWMark([NSString stringWithFormat:@"left picture: %@", src]); DMMSWSwitchGo(to, why, v, done, NO, t0, kept); return; }
    // (the view open and no picture of the desktop under it kept: a window was dragged away in the view, and the view's opening picture showed it
    //  still. On iPadOS 15 a picture of the screen taken now has the view itself in it -- our window is drawn through SBRootSceneWindow, which every
    //  picture of the screen draws (found with K-1, M1 8 Oct): it became that desktop's thumbnail and its windows' pictures. So the left desktop is
    //  drawn from its parts (DMMSWLeftFromParts): its full-screen app's own picture, asked without waiting -- the slide comes up when it is in, at
    //  most 0.3 s --, its wallpaper, the shared windows live, its windows' parts of the opening picture. 16 to 18 draw the windows their list names
    //  only: UIKit's picture without the view and without that window, DMMSWPicSkip.)
    if (gMSWOpen && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15 && !DMTestFlag("/tmp/msw-nopartsleft")) {
        NSString *whyCopy = [why copy];
        __block BOOL went = NO;
        SBApplication *front = DMFrontApp();
        NSString *fb = front && DMFullScreenAppInFront() ? [front bundleIdentifier] : nil;
        if (fb && [[gMSWFullScreen allValues] containsObject:fb]) fb = nil;   // (dragged to another desktop in the view: it goes Home when it lands)
        UIView *fsv = fb ? DMMSWFullScreenView(fb, NO) : nil;
        if (fsv) fsv = DMMSWFullScreenWithBar(fsv);   // (with the menu bar SpringBoard draws beside the app's scene)
        void (^go)(UIView *, NSString *) = ^(UIView *fsPic, NSString *how) {
            if (went) return;
            went = YES;
            if (run != gMSWSwRun) return;   // (given up meanwhile: the Mac Switcher went off)
            DMMSWMark([NSString stringWithFormat:@"left picture: drawn from its parts (the view is open; %@)", how]);
            DMMSWSwitchGo(to, whyCopy, v, done, NO, t0, DMMSWLeftFromParts(fsPic, fsPic ? fsv : nil));
        };
        if (fsv && DMMSWPictureAsync(fsv, ^(UIView *pic, double ms) { go(pic, pic ? [NSString stringWithFormat:@"the full-screen app's picture in %.1f ms", ms] : @"the full-screen app's picture not drawn"); })) {
            DMMSWAfter(0.3, ^{ go(nil, @"the full-screen app's picture not in within 0.3 s"); });
            return;
        }
        go(nil, fb ? @"no picture of its full-screen app could be asked" : @"no full-screen app");
        return;
    }
    if (DMMSWAsyncScreenOn() && DMMSWAsyncPicturesOK()) {
        __block BOOL went = NO;
        NSString *whyCopy = [why copy];
        void (^go)(UIView *, NSString *) = ^(UIView *pic, NSString *how) {
            if (went) return;
            went = YES;
            if (run != gMSWSwRun) return;   // (given up meanwhile: the Mac Switcher went off)
            if (!pic) pic = DMMSWDeskPicture(gMSWCur, [UIScreen mainScreen].bounds);   // (its wallpaper and what every desktop shows: drawn from its parts)
            DMMSWMark([NSString stringWithFormat:@"left picture: %@", how]);
            DMMSWSwitchGo(to, whyCopy, v, done, NO, t0, pic);
        };
        BOOL asked = DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
            go(pic, pic ? [NSString stringWithFormat:@"now, asked without waiting (%.1f ms)", ms] : @"not drawn: drawn from its parts");
        });
        if (asked) {
            DMMSWAfter(0.3, ^{ if (!went) DMLog(@"[macswitcher] the screen's picture did not come within 0.3 s: the left desktop slides drawn from its parts"); go(nil, @"none within 0.3 s: drawn from its parts"); });
            return;
        }
    }
    UIView *now = DMMSWLeftPictureNow(gMSWOpen, &src);
    DMMSWMark([NSString stringWithFormat:@"left picture: %@", src]);
    DMMSWSwitchGo(to, why, v, done, NO, t0, now);
}
// ---- the running switch (Aerial, Zetsu, MilkyWay4 / no engine): where it started and where it goes now ----
// A side swipe or a Control-arrow made while it runs gives it another aim at once (DMMSWSwRedirect): as on a Mac the slide goes on from where it
// is, at the speed it has, to the next desktop that way -- or back --, and the windows change under it for that aim: once, straight from the
// desktop on screen, when the change had not happened yet; else again, from the desktop it had changed to. An aim's change, landing and reveal
// belong to it (gMSWSwGen): a redirect leaves those of the aim before doing nothing.
// The strip's pictures are kept by slot -- k screens from the left desktop's -- with the desktop place each shows (gMSWSlPlaces): a switch from
// the strip to a desktop further away slides one screen, so a redirect is taken only where the next desktop's slot is free or holds it already;
// else (and for a switch with its own follow-up: a launch, a remove) the desktop comes right after, as before. Stage Manager's switch is re-aimed
// the same way by MacSwitcherSM.h (DMMSWSMRedirect).
static NSUInteger gMSWSwFrom = 0, gMSWSwTo = 0;   // the desktop places it started from (slot 0) and goes to now
static NSInteger gMSWSwToSlot = 0;                // the slot of the one it goes to
static NSInteger gMSWSwFromId = 0;
static UIView *gMSWSwOld;                         // the left desktop's picture (its thumbnail at the end; nil: none -- it was not left)
static NSUInteger gMSWSwGen = 0;                  // the aim
static BOOL gMSWSwLanded = NO, gMSWSwRevealing = NO, gMSWSwRedirectable = NO, gMSWSwChanged = NO;
static NSInteger gMSWSwQueued = 0;                // (Reduce Motion: sides asked for while a cross-fade runs -- each next fade starts when one ends)
static NSString *gMSWSwWhy;
static CFTimeInterval gMSWSwT0 = 0;
static BOOL gMSWSwFromGesture = NO;
static void (^gMSWSwDone)(void);
static NSUInteger gMSWSwRedirects = 0;
static CFTimeInterval gMSWSwViewGoneAt = 0;       // (when the Mac Switcher's view, fading over the slide, is gone: no windows change before, any aim)
static void DMMSWSwChange(NSUInteger gen, CFTimeInterval since);
static void DMMSWSwWait(NSUInteger gen, NSString *fs, NSString *quiet, BOOL retry, NSString *head, CFTimeInterval t3);
static void DMMSWSwEnd(void);
// The app opened while the desktop slid in (DMMSWLaunchSwitches): now, by the launch's own path -- its desktop, its window, or a launch. Every
// ending of a slide runs it (the slide's end, a dropped switch, a slide end that threw): only the slide's end did, so after the others it stayed
// queued and opened at the end of the NEXT slide, maybe minutes later (1.4.5 logic test F1).
static void DMMSWRunPendingLaunch(NSString *why) {
    NSString *launch = gMSWPendingLaunch; BOOL tap = gMSWPendingLaunchTap;
    gMSWPendingLaunch = nil; gMSWPendingLaunchTap = NO;
    if (!launch.length) return;
    DMMSWAsync(^{
        DMLog([NSString stringWithFormat:@"[macswitcher] %@, opened while the desktop slid in: now (%@)", launch, why]);
        BOOL was = gIconTapLaunch; gIconTapLaunch = tap;
        BOOL opened = DMWindowedLaunch(launch);
        gIconTapLaunch = was;
        if (!opened) DMOpenFullScreen(launch);
    });
}
static BOOL DMMSWSwRedirect(NSInteger side, CGFloat v, NSString *why);
// The picture of the desktop at `place`, put at slot k if that slot is empty (a redirect's next desktop). nil: none.
static UIView *DMMSWSlEnsurePic(NSInteger k, NSUInteger place) {
    UIView *have = DMMSWSlPicAt(k);
    if (have || !gMSWSlStrip || place >= gMSWDesks.count) return have;
    UIView *pic = DMMSWDeskPicture(place, DMMSWScreen().bounds);
    if (!pic) return nil;
    if (k == -1 || k == 1) gMSWSlSide[k > 0 ? 1 : 0] = pic;
    else { if (!gMSWSlMore) gMSWSlMore = [NSMutableDictionary dictionary]; gMSWSlMore[@(k)] = pic; }
    DMMSWSlPut(pic, CGRectOffset(gMSWSlRoot.bounds, k * gMSWSlW, 0));
    DMMSWSlShared(pic);
    if (!gMSWSlPlaces) gMSWSlPlaces = [NSMutableDictionary dictionary];
    gMSWSlPlaces[@(k)] = @(place);
    return pic;
}
static void DMMSWSlSetPlace(NSInteger k, NSUInteger place) { if (!gMSWSlPlaces) gMSWSlPlaces = [NSMutableDictionary dictionary]; gMSWSlPlaces[@(k)] = @(place); }
// The picture on the strip of the desktop at `place` (the left desktop's own: the switch's start picture), or nil.
static UIView *DMMSWSlPicOfPlace(NSUInteger place) {
    if (place == gMSWSwFrom && gMSWSwOld) return gMSWSwOld;
    for (NSNumber *k in gMSWSlPlaces) if (gMSWSlPlaces[k].unsignedIntegerValue == place) return DMMSWSlPicAt(k.integerValue);
    return nil;
}
// The slide on to the aim (gMSWSwToSlot / gMSWSwTo) at speed v, its landing, and when its windows change: once the slide is in its slow tail
// (measured on the M1, the main thread's commit of the change cost the render server a frame, and a frame missed at the start of the slide is a
// ~70 pt jump, in the tail a few points); never before the Mac Switcher's view has faded, as its thumbnails show the windows live. A full-screen
// app that comes with the desktop is asked for at once -- it is drawn by its app, which needs the time --; one that only goes Home is a change
// like the windows' (without animation: one quiet transition, F8). Without the quiet transitions both start at once, as before (the animated
// Home press and launch take ~0.5 s of their own). Nothing to change (back where it is): only the wait for the landing.
static void DMMSWSwAim(CGFloat v, BOOL wasOpen) {
    NSUInteger gen = gMSWSwGen;
    DMMSWSlFinishTo(gMSWSwToSlot, v, ^{
        if (gen != gMSWSwGen) return;
        gMSWSwLanded = YES;
        if (gMSWSwQueued) { NSInteger s = gMSWSwQueued > 0 ? 1 : -1; gMSWSwQueued -= s; DMMSWSwRedirect(s, 0, @"asked during the cross-fade"); }
    });
    double delay = 0;
    if (gMSWCur != gMSWSwTo) {
        NSInteger toId = gMSWDesks[gMSWSwTo].integerValue;
        BOOL comes = gMSWFullScreen[[@(toId) stringValue]] != nil, goes = DMFrontApp() && DMFullScreenAppInFront();
        double tail = MAX(0.0, gMSWSlQuietAt - CACurrentMediaTime());
        delay = DMMSWQuietOn() ? (comes ? 0 : tail) : ((comes || goes) ? 0 : tail);
#if DEBUG
        if (DMTestFlag("/tmp/msw-change-early")) delay = 0;                     // (debug comparisons: every change a frame after the start,
        if (DMTestFlag("/tmp/msw-change-tail") && (comes || goes)) delay = tail; //  or a full-screen app's in the slow tail too)
#endif
    }
    if (wasOpen) gMSWSwViewGoneAt = CACurrentMediaTime() + kMSWViewFade;
    delay = MAX(delay, MAX(1.0 / 60.0, gMSWSwViewGoneAt - CACurrentMediaTime()));   // (a redirect right after a tap in the strip waits for the view too)
    DMMSWAfter(delay, ^{ DMMSWSwChange(gen, CACurrentMediaTime()); });
}
// The switch itself, the left desktop's picture in hand (old; from the gesture: the slide that follows the fingers is up already).
static void DMMSWSwitchGo(NSUInteger to, NSString *why, CGFloat v, void (^done)(void), BOOL fromGesture, CFTimeInterval t0, UIView *old) {
    if (to >= gMSWDesks.count || to == gMSWCur) {   // (cannot happen while gMSWSwitching holds the desktops; kept safe)
        DMLog([NSString stringWithFormat:@"[macswitcher] switch to %lu (%@) dropped: that desktop is not there now", (unsigned long)to, why]);
        DMMSWSlDrop(); gMSWSwitching = NO; if (gMSWTrack == 3) gMSWTrack = 0;
        if (done) done();
        DMMSWRunPendingLaunch(@"the switch was dropped");
        return;
    }
    NSUInteger from = gMSWCur;
    BOOL wasOpen = gMSWOpen;
    if (!fromGesture) {
        UIView *in = DMMSWDeskPicture(to, [UIScreen mainScreen].bounds);
        if (wasOpen) DMMSWCloseUnderSlide();
        if (!DMMSWSlBegin(old, to < from ? in : nil, to > from ? in : nil)) DMLog(@"[macswitcher] the slide could not come up: the switch goes on without it");
        DMMSWSlSetPlace(0, from); if (in) DMMSWSlSetPlace(to > from ? 1 : -1, to);
    }
    gMSWSwFrom = from; gMSWSwTo = to; gMSWSwToSlot = to > from ? 1 : -1; gMSWSwFromId = DMMSWCurId(); gMSWSwOld = old; gMSWSwGen++;
    gMSWSwLanded = gMSWSwRevealing = gMSWSwChanged = NO; gMSWSwRedirectable = done == nil; gMSWSwDone = done; gMSWSwWhy = why; gMSWSwT0 = t0;
    gMSWSwFromGesture = fromGesture; gMSWSwRedirects = 0; gMSWSwQueued = 0;
    DMMSWMark([NSString stringWithFormat:@"slide set up (%.1f ms after the switch)", (CACurrentMediaTime() - t0) * 1000]);
    DMMSWSwAim(v, wasOpen);
}
// The followed side swipe went back: the slide springs back to where it began -- an aim of its own (a swipe or a Control-arrow on the way sends it
// on, as on a Mac) --, and goes once SpringBoard's own "stay" has settled under it.
static void DMMSWSwBack(CGFloat v) {
    gMSWSwitching = YES;
    gMSWSwFrom = gMSWSwTo = gMSWCur; gMSWSwToSlot = 0; gMSWSwFromId = DMMSWCurId(); gMSWSwOld = gMSWSlOld; gMSWSwGen++;
    gMSWSwLanded = gMSWSwRevealing = gMSWSwChanged = NO; gMSWSwRedirectable = YES; gMSWSwDone = nil; gMSWSwWhy = @"side swipe"; gMSWSwT0 = CACurrentMediaTime();
    gMSWSwFromGesture = YES; gMSWSwRedirects = 0; gMSWSwQueued = 0;
    DMMSWSwAim(v, NO);
}
// The aim's windows change (none when it is back where it is), then the wait for the landing and the live screen drawn still, then the reveal.
static void DMMSWSwChange(NSUInteger gen, CFTimeInterval since) {
    if (gen != gMSWSwGen || !gMSWSwitching) return;
    // (the change of a redirected switch whose change before asked for a workspace transition -- a full-screen app sent Home or opened -- waits
    //  while SpringBoard still runs one, at most 0.4 s: SpringBoard runs one transition after another; a gesture's own end needs no wait)
    if (gMSWCur != gMSWSwTo && gMSWSwChanged && gMSWChangeAskedWS && !DMMSWSpringBoardIdle() && CACurrentMediaTime() - since < 0.4) {
        DMMSWAfter(1.0 / 120.0, ^{ DMMSWSwChange(gen, since); });
        return;
    }
    NSUInteger at = gMSWCur, to = gMSWSwTo;
    NSString *fs = nil;
    CFTimeInterval t2 = CACurrentMediaTime(), t3 = t2;
    if (at != to) {
        DMMSWSpanBegin();   // (debug, /tmp/msw-span: the main thread from here to 120 ms after the windows change)
        UIView *leftPic = DMMSWSlPicOfPlace(at);   // (one drawn from its parts: its windows' pictures come out of the view's opening picture, gMSWCutShot)
        if ([objc_getAssociatedObject(leftPic, kMSWNotKeptKey) boolValue] && gMSWCutShot && gMSWCutShotId == gMSWDesks[at].integerValue) leftPic = gMSWCutShot;
        DMMSWCutOutsFrom(leftPic, gMSWDesks[at].integerValue);   // (the leaving windows' pictures: cut out of their desktop's picture)
        gMSWSwInChange = YES;
        fs = DMMSWChangeDesktop(at, to);
        gMSWSwInChange = NO; gMSWSwChanged = YES;
        gMSWFreshPics = nil;
        t3 = CACurrentMediaTime();
        DMMSWMark([NSString stringWithFormat:@"windows changed (%.1f ms)", (t3 - t2) * 1000]);
        DMMSWAfter(0.001, ^{ DMMSWMark(@"after the change's commit"); });
        DMMSWAfter(0.12, ^{ DMMSWSpanEnd(@"the windows change and 120 ms after it"); });
    } else fs = DMFullScreenAppInFront() ? [DMFrontApp() bundleIdentifier] : nil;   // (back where it is: what is in front stays)
    NSString *head;
    if (gMSWSwFrom == to) head = [NSString stringWithFormat:@"[macswitcher] %@ back to %@ (%@%@)", gMSWSwWhy, DMMSWDeskName(to), gMSWSwRedirects ? [NSString stringWithFormat:@"%lu redirect(s), ", (unsigned long)gMSWSwRedirects] : @"", at != to ? @"windows changed back" : @"nothing changed"];
    else head = [NSString stringWithFormat:@"[macswitcher] %@ -> %@ (%@%@): %@, windows %.1f ms (%.0f ms after the start)", DMMSWDeskName(gMSWSwFrom), DMMSWDeskName(to), gMSWSwWhy,
        gMSWSwRedirects ? [NSString stringWithFormat:@", %lu redirect(s)", (unsigned long)gMSWSwRedirects] : @"", gMSWSwFromGesture ? @"slide from the fingers" : @"pictures + slide", (t3 - t2) * 1000, (t2 - gMSWSwT0) * 1000];
    DMMSWSwWait(gen, fs, at != to ? gMSWQuietAsked : nil, NO, head, t3);
}
// The wait for the landing and the live screen drawn still, then the reveal. A transition asked for without animation (quiet: the app it opened, @""
// for the Home Screen) that has not changed the front app by then gets the animated way, and one more wait.
static void DMMSWSwWait(NSUInteger gen, NSString *fs, NSString *quiet, BOOL retry, NSString *head, CFTimeInterval t3) {
    DMMSWWhenDrawn(fs, ^BOOL{ return gMSWSwLanded || !gMSWSlRoot; }, ^BOOL{ return gen != gMSWSwGen; }, ^(NSString *how) {
        BOOL frontOK = fs ? ([[DMFrontApp() bundleIdentifier] isEqualToString:fs] && DMFullScreenAppInFront()) : !DMFullScreenAppInFront();
        if (!frontOK && quiet && !retry && gMSWSlRoot) {
            DMLog([NSString stringWithFormat:@"[macswitcher] the transition without animation has not changed the front app (%@ in front): %@ the animated way", [DMFrontApp() bundleIdentifier] ?: @"none", fs ? [NSString stringWithFormat:@"%@ opened", fs] : @"the Home Screen asked for"]);
            if (fs) DMOpenFullScreen(fs); else DMMinimize();
            DMMSWSwWait(gen, fs, quiet, YES, head, t3);
            return;
        }
        gMSWSwRevealing = YES;
        DMMSWSlReveal(kMSWRevealFade, ^{ if (gen == gMSWSwGen) DMMSWSwEnd(); });   // (given up while it fades -- the Mac Switcher went off --: it ended there)
        DMLog([NSString stringWithFormat:@"%@: %@ %.0f ms after the windows%@", head, how, (CACurrentMediaTime() - t3) * 1000, retry ? @" (after the animated way)" : @""]);
    });
}
// Pictures cost the render server's memory: on an iPad with less than 4 GB (the iPad 2, 2 GB: a whole-screen picture is ~12.6 MB of backboardd's)
// only the desktop left last keeps its pictures -- the screen's and its windows' --, as Stage Manager's desktops do there (MacSwitcherSM.h
// DMMSWSMTrimPictures); an older desktop is drawn from its parts (wallpaper, window places, app icons) in the strip and for the slide. Measured on the
// iPad 2 with Zetsu: the pictures of 2 desktops and 2 windows were ~49 MB of backboardd, every desktop kept its picture (7 Oct). 4 GB and more:
// every desktop keeps its picture, as before.
static void DMMSWTrimPictures(NSInteger keepId) {
    if (DMSMEngine() || [NSProcessInfo processInfo].physicalMemory >= 3.5e9) return;
    NSMutableArray<NSNumber *> *dropped = [NSMutableArray array];
    for (NSNumber *did in [gMSWShots allKeys]) if (did.integerValue != keepId) { [gMSWShots removeObjectForKey:did]; [gMSWShotSet removeObjectForKey:did]; [dropped addObject:did]; }
    NSUInteger wins = 0;
    for (NSString *b in [gMSWWinShots allKeys]) { NSNumber *d = gMSWWinDesk[b]; if (d && d.integerValue != keepId) { [gMSWWinShots removeObjectForKey:b]; wins++; } }
    if (dropped.count || wins) DMLog([NSString stringWithFormat:@"[macswitcher] pictures kept for the desktop left last (less than 4 GB); let go: desktop(s) %@, %lu window picture(s)", dropped.count ? [dropped componentsJoinedByString:@", "] : @"none", (unsigned long)wins]);
}
// The slide has faded to the live screen: the left desktop's picture is its thumbnail (when it was left), the desktop on screen is drawn live; then
// the switch's own follow-up and a side swipe that waited.
static void DMMSWSwEnd(void) {
    NSInteger fromId = gMSWSwFromId, toId = DMMSWCurId();
    UIView *old = gMSWSwOld;
    BOOL notKept = old && [objc_getAssociatedObject(old, kMSWNotKeptKey) boolValue];
    if (notKept && fromId != toId) [gMSWShots removeObjectForKey:@(fromId)];   // (it left drawn from its parts: so is its next visit)
    if (old && fromId != toId && !notKept) {   // (the left desktop's thumbnail, with the windows it showed)
        if (!gMSWShots) gMSWShots = [NSMutableDictionary dictionary];
        if (!gMSWShotSet) gMSWShotSet = [NSMutableDictionary dictionary];
        gMSWShots[@(fromId)] = old; gMSWShotSet[@(fromId)] = DMMSWWindowSet(fromId);
    }
    [gMSWShots removeObjectForKey:@(toId)];   // (the current one is drawn live)
    // (the windows of the desktop on screen keep no pictures -- a redirected switch kept those of a desktop shown under the slide for a moment, to be
    //  cut out again should it be left at once)
    for (NSString *b in [gMSWWinShots allKeys]) if (gMSWWinDesk[b].integerValue == toId) [gMSWWinShots removeObjectForKey:b];
    if (fromId != toId) DMMSWTrimPictures(fromId);
    if (fromId == toId) gMSWLiftPic = nil;
    gMSWSwOld = nil; gMSWSlPlaces = nil; DMMSWCutLetGo();
    gMSWSwitching = NO; gMSWSwRevealing = NO;
    if (gMSWTrack == 3) gMSWTrack = 0;
    DMMSWRecEndAfter(0.5);
    void (^done)(void) = gMSWSwDone; gMSWSwDone = nil;
    if (done) done();
    NSInteger pend = gMSWPendingSide; gMSWPendingSide = 0;   // (a side swipe that ended on the way and could not redirect: its desktop now)
    if (pend && (NSInteger)gMSWCur + pend >= 0 && (NSInteger)gMSWCur + pend < (NSInteger)gMSWDesks.count) {
        DMLog(@"[macswitcher] the side swipe made on the way: its desktop comes now");
        DMMSWSwitchRun((NSUInteger)((NSInteger)gMSWCur + pend), @"side swipe made on the way", 0, nil);
    }
    DMMSWRunPendingLaunch(@"the slide ended");   // (an app opened on the way)
}
// A side swipe or a Control-arrow while the switch runs: the slide goes on from where it is to the next desktop that way (or back), at once. NO:
// not here (Stage Manager, a switch with its own follow-up, a far switch with a desktop between, the reveal already fading) -- the caller then
// keeps it for right after (gMSWPendingSide).
static BOOL DMMSWSwRedirect(NSInteger side, CGFloat v, NSString *why) {
    if (DMSMEngine()) return DMMSWSMRedirect(side, v, why);   // (Stage Manager's switch has its own aim: MacSwitcherSM.h)
    if (!side || !gMSWSwitching || !gMSWSlRoot || !gMSWSwRedirectable || gMSWSwRevealing || gMSWTrack == 1 || gMSWTrack == 2) return NO;
    NSInteger to = (NSInteger)gMSWSwTo + side, k = gMSWSwToSlot + side;
    if (to < 0 || to >= (NSInteger)gMSWDesks.count) {
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ while sliding to %@: no desktop on that side, it slides on", why, DMMSWDeskName(gMSWSwTo)]);
        return YES;
    }
    NSNumber *there = gMSWSlPlaces[@(k)];
    if (there && there.integerValue != to) return NO;   // (that slot shows another desktop: a far switch from the strip)
    if (gMSWSlSpFade && !gMSWSwLanded) { gMSWSwQueued += side; DMLog([NSString stringWithFormat:@"[macswitcher] %@ during the cross-fade: the next one starts when it ends", why]); return YES; }
    if (!DMMSWSlEnsurePic(k, (NSUInteger)to)) return NO;
    // (the speed: the slide's own where it is -- no jump in its motion; moving the other way it turns back on the spring --, or the fingers' when
    //  they flicked that way faster)
    CGFloat now = DMMSWSlSpeedNow(), dir = side > 0 ? -1.0 : 1.0, vv = (v * dir > 0 && v * dir > now * dir) ? v : now;
    gMSWSwGen++; gMSWSwTo = (NSUInteger)to; gMSWSwToSlot = k; gMSWSwLanded = NO; gMSWSwRedirects++;
    DMMSWRecBegin([NSString stringWithFormat:@"redirect (%@)", why]);
    DMMSWMark([NSString stringWithFormat:@"redirect to %@ (slot %+ld, slide at %.0f pt, %.0f pt/s)", DMMSWDeskName((NSUInteger)to), (long)k, DMMSWSlOffsetNow(), vv]);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ while the slide runs: on to %@ (the windows are on %@, the slide at %.0f pt, %.0f pt/s)", why, DMMSWDeskName((NSUInteger)to), DMMSWDeskName(gMSWCur), DMMSWSlOffsetNow(), vv]);
    DM_FEATURE_MARK("mac-switcher-redirect");
    gMSWSlMaxAway = 3000.0;   // (a slide sent back the other way turns on its spring, ~80 pt further at most, as a Mac's does -- no stop and jump)
    DMMSWSwAim(vv, NO);
    gMSWSlMaxAway = 900.0;
    return YES;
}
// A Control-arrow towards no desktop: the screen gives way a little and comes back, as a Mac's does (nothing with Reduce Motion, or while a slide
// or the view is up). The screen's picture is asked without waiting; the bump plays when it is in, on our layer window (a switch asked meanwhile
// takes the slide over).
static void DMMSWBump(NSInteger side) {
    if (!side || gMSWSwitching || gMSWSlRoot || gMSWOpen || MSBReduceMotion() || !DMMSWAsyncScreenOn() || !DMMSWIsMain()) return;   // (the picture without waiting is the iPad's screen's)
    DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
        if (!pic || gMSWSwitching || gMSWSlRoot || gMSWOpen || !DMMSWSlBegin(pic, nil, nil)) return;
        UIView *strip = gMSWSlStrip; NSUInteger gen = gMSWSlGen;
        CGFloat d = side > 0 ? -44.0 : 44.0;   // (the strip moves left for the desktop on the right that is not there)
        DMMSWSlSetOffset(0);
        [UIView animateWithDuration:0.11 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ strip.transform = CGAffineTransformMakeTranslation(d, 0); } completion:^(BOOL f) {
            if (gen != gMSWSlGen) return;
            [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:1.0 initialSpringVelocity:0 options:0 animations:^{ strip.transform = CGAffineTransformIdentity; } completion:^(BOOL g) { if (gen == gMSWSlGen) DMMSWSlDrop(); }];
        }];
    });
}
// A side swipe or a Control-arrow: the desktop on that side -- at once from where the slide is when one runs (DMMSWSwRedirect), else a switch.
static void DMMSWSideRequest(NSInteger side, CGFloat v, NSString *why) {
    if (gMSWSwitching || gMSWSlRoot) {
        if (DMMSWSwRedirect(side, v, why)) return;
        gMSWPendingSide = side;
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ while a desktop is still sliding in: its desktop comes next", why]);
        return;
    }
    NSInteger to = (NSInteger)gMSWCur + side;
    if (to >= 0 && to < (NSInteger)gMSWDesks.count) { DMMSWSwitchRun((NSUInteger)to, why, v, nil); return; }
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: no desktop on that side", why]);
    if ([why hasPrefix:@"Control-"]) DMMSWBump(side);   // (a swipe's own rubber band shows it already)
}
// A new desktop at the end of the strip, not shown yet ("+" then goes there; a window dropped on "+" only goes there itself). The first one beyond
// Desktop 1 records the windows there are on Desktop 1 -- the engine's and our own (Finder, TextEdit: open or minimized; with one desktop they
// have no record, and "+" goes to the new desktop at once, where DMMSWApply would have recorded them: Finder's window went to Desktop 2 while
// the app windows stayed, M1 report 27 Oct). Its id, or 0 (the Mac Switcher is off, or already the most).
static NSInteger DMMSWMakeDesktop(void) {
    if (!DMMSWDesktopsHere() || gMSWDesks.count >= kMSWMaxDesks) return 0;
    NSInteger nid = DMMSWNewDeskId();
    if (gMSWDesks.count == 1 && DMMSWIsMain()) {   // (the engines' and Finder's windows are the iPad's)
        NSNumber *first = gMSWDesks.firstObject ?: @1;
        gMSWWinDesk = gMSWWinDesk ?: [NSMutableDictionary dictionary];
        for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length) gMSWWinDesk[b] = first; }
        for (DMNativeWindow *w in [gNativeWindows copy]) {
            NSNumber *d = objc_getAssociatedObject(w, kMSWNativeDeskKey);
            if (!d || ![gMSWDesks containsObject:d]) objc_setAssociatedObject(w, kMSWNativeDeskKey, first, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    if (gMSWDesks.count == 1 && DMSMEngine()) DMMSWSMRecordFirst();   // (Stage Manager: the engine's desktop stage, MacSwitcherSM.h)
    // (a new desktop starts with nothing of an earlier desktop that had its id: a removed one's screen size, picture, Fit group or full-screen app
    //  -- the size made the new desktop "turned while away" on its first visit, iPad 2 7 Oct; DMMSWRemoveDesktop clears them too, this covers the
    //  state saved by builds before that)
    NSString *nk = [@(nid) stringValue];
    [gMSWLeftSize removeObjectForKey:nk]; [gMSWFit removeObjectForKey:nk]; [gMSWFullScreen removeObjectForKey:nk]; [gMSWShots removeObjectForKey:@(nid)]; [gMSWShotSet removeObjectForKey:@(nid)];
    DMMSWDeskAdded(nid);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ made", DMMSWDeskName(gMSWDesks.count - 1)]);
    return nid;
}
static void DMMSWAddDesktop(void) {
    if (!DMMSWDesktopsHere()) { DMLog(@"[macswitcher] \"+\": the Mac Switcher is off"); return; }
    if (gMSWDesks.count >= kMSWMaxDesks) { DMLog(@"[macswitcher] \"+\": already the most desktops"); return; }
    if (!DMMSWMakeDesktop()) return;
    DMLog([NSString stringWithFormat:@"[macswitcher] \"+\": %@ made", DMMSWDeskName(gMSWDesks.count - 1)]);
    DMMSWSave();
    DMMSWSwitchTo(gMSWDesks.count - 1, @"+", nil);
}
static void DMMSWRebuildOpen(void);
static BOOL gMSWRemovingCurrent = NO;   // (the desktop being removed was the one on screen: its windows are shown on the neighbour it slid to)
static void DMMSWRemoveDesktop(NSUInteger i) {
    if (i == 0 || i >= gMSWDesks.count || gMSWSwitching) return;   // (Desktop 1 stays)
    if (i == gMSWCur) {   // (the desktop on screen: the neighbour slides in first, then it goes -- never again from the completion: a refused switch looped)
        DMMSWSwitchTo(i - 1, @"its desktop is removed", ^{
            if (gMSWCur == i || i >= gMSWDesks.count) { DMLog(@"[macswitcher] the desktop on screen was not removed: the slide to its neighbour did not happen"); return; }
            gMSWRemovingCurrent = YES; DMMSWRemoveDesktop(i); gMSWRemovingCurrent = NO;
        });
        return;
    }
    NSUInteger nb = i - 1;
    NSNumber *rid = gMSWDesks[i], *nid = gMSWDesks[nb];
    NSUInteger moved = 0;
    for (NSString *b in gMSWWinDesk.allKeys) if ([gMSWWinDesk[b] isEqual:rid]) { gMSWWinDesk[b] = nid; moved++; }
    for (NSString *b in gMSWAsideDesk.allKeys) if ([gMSWAsideDesk[b] isEqual:rid]) gMSWAsideDesk[b] = nid;
    for (DMNativeWindow *w in [gMSWAwayNatives arrayByAddingObjectsFromArray:gNativeWindows ?: @[]]) if ([objc_getAssociatedObject(w, kMSWNativeDeskKey) isEqual:rid]) { objc_setAssociatedObject(w, kMSWNativeDeskKey, nid, OBJC_ASSOCIATION_RETAIN_NONATOMIC); moved++; }
    NSString *fs = gMSWFullScreen[rid.stringValue];
    if (fs && !gMSWFullScreen[nid.stringValue]) gMSWFullScreen[nid.stringValue] = fs;
    [gMSWFullScreen removeObjectForKey:rid.stringValue];
    [gMSWFit removeObjectForKey:rid.stringValue];   // (its windows join the neighbour untiled)
    [gMSWLeftSize removeObjectForKey:rid.stringValue];   // (a later desktop with this id is not "turned while away")
    [gMSWShots removeObjectForKey:rid];
    [gMSWDesks removeObjectAtIndex:i];
    if (gMSWCur > i) gMSWCur--;
    DMLog([NSString stringWithFormat:@"[macswitcher] desktop %ld removed: %lu windows moved to %@", (long)rid.integerValue, (unsigned long)moved, DMMSWDeskName(nb)]);
    // (Stage Manager: shown together when the neighbour is on screen, MacSwitcherSM.h -- before the records go with the last but one desktop: the
    //  merge reads them, and found none, so removing Desktop 2 of two sent the iPad 2 to the Home Screen)
    if (DMSMEngine()) DMMSWSMMerged(nb);
    if (gMSWDesks.count == 1) DMMSWClearMine();   // (one desktop: no records needed -- this display's; another display's stay, 1.8.7)
    DMMSWApply();
    DMMSWSave();
    DMMSWRebuildOpen();
}
// An app's windows, for MSWAppDesk.h (Aerial, Zetsu, MilkyWay4: one window per app, recorded by app): its window -- on the desktop on screen, or
// away on its record's desktop --, each other desktop's full-screen app left there, and the record of a window whose app iPadOS closed while its
// desktop was away (no window). Each @{k, d, t} plus "kind" (w / f / c); t ranks them as this has always looked: a window, then a full-screen app,
// then a closed one.
static NSArray<NSDictionary *> *DMMSWAppWindows(NSString *b) {
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    if (!b.length) return out;
    NSInteger cur = DMMSWCurId();
    BOOL hasStage = NO;
    for (UIView *st in DMAerialStagesAll()) {
        if (![DMStageBundle(st) isEqualToString:b]) continue;
        hasStage = YES;
        if ([objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;   // (on its way out: the launch goes on as a launch, as DMSurfaceWindowForApp has it)
        NSNumber *d = [objc_getAssociatedObject(st, kMSWAwayKey) boolValue] ? gMSWWinDesk[b] : @(cur);
        if (d && [gMSWDesks containsObject:d]) [out addObject:@{@"k": b, @"d": d, @"t": @3, @"kind": @"w"}];
    }
    for (NSString *k in gMSWFullScreen) if ([gMSWFullScreen[k] isEqualToString:b] && [gMSWDesks containsObject:@(k.integerValue)]) [out addObject:@{@"k": b, @"d": @(k.integerValue), @"t": @2, @"kind": @"f"}];
    NSNumber *r = gMSWWinDesk[b];
    if (!hasStage && r && r.integerValue != cur && [gMSWDesks containsObject:r]) [out addObject:@{@"k": b, @"d": r, @"t": @1, @"kind": @"c"}];   // (closed by iPadOS while away)
    return out;
}
// The place of the desktop an app's window -- or its remembered full-screen app -- is on, when that is another desktop and none of the app's is on
// the desktop on screen (MSWAppDesk.h); NSNotFound otherwise.
static NSUInteger DMMSWElsewhereIndex(NSString *b) {
    if (!DMMSWMulti() || DMSMEngine() || gRestoringWindows || !b.length) return NSNotFound;
    NSArray<NSDictionary *> *wins = DMMSWAppWindows(b);
    NSUInteger pick = NSNotFound;
    if (DMMSWAppDeskDecide(wins, DMMSWCurId(), b, YES, &pick) != DMMSWAppDeskGo || pick == NSNotFound) return NSNotFound;
    NSUInteger i = [gMSWDesks indexOfObject:wins[pick][@"d"]];
    return i == gMSWCur ? NSNotFound : i;
}
// Fit to Window per desktop (Aerial, Zetsu, MilkyWay4): a window brought from another desktop (DMMSWBringHere) leaves that desktop's tiles -- they
// close up there as when a tiled window closes (DMMSWFitWithout) -- and takes part here as a window opening here does (DMCascadeStage's rule, which
// the Stage Manager engine's Fit tick has for a window joining its stage too): every open window here that is not free takes part, the tiled ones
// first; four or more open: a regular window over them; two side by side: the side question (*askLeft / *askRight -- asked once the window shows,
// DMPromptForSide; the tiles stay until the answer); otherwise in front, the default tiles for the new count; alone: its own size (no tile, as a
// window opened alone). Free on its desktop (No Fit): free here too. join NO: a window that opens again (its app was closed) -- only out of that
// desktop's tiles (and free here when it was free there); its new window takes part as any new window does. YES when this desktop's tiles changed
// (DMApplyGroupSlots).
static BOOL DMMSWFitBringHere(NSString *b, NSInteger fromId, BOOL join, NSString **askLeft, NSString **askRight) {
    NSString *fk = [@(fromId) stringValue];
    NSDictionary *was = [gMSWFit[fk] isKindOfClass:[NSDictionary class]] ? gMSWFit[fk] : nil;
    BOOL wasFree = [was[@"free"] isKindOfClass:[NSArray class]] && [was[@"free"] containsObject:b];
    NSDictionary *nf = DMMSWFitWithout(was, b);
    if (nf) gMSWFit[fk] = nf;
    if (!DMFitEnabled()) return NO;
    if (wasFree) { if (!gFreeWindows) gFreeWindows = [NSMutableSet set]; [gFreeWindows addObject:b]; return NO; }
    if (!join) return NO;
    NSMutableArray<NSString *> *group = [NSMutableArray array], *loose = [NSMutableArray array];
    // (this desktop's minimized tiled windows keep their tiles and come back into them -- 1.8.8 H2, KT's decision A, as a window that opens here
    //  meets them (DMCascadeStage) and as our Stage Manager engine's tick keeps them for a window joining its stage (DMSMFitKeptAway). They went at
    //  every window brought here: the H2-H5 review, finding 3)
    for (NSString *x in gFitGroup) if (![x isEqualToString:b] && DMFitKeepsTile(DMStageForBundle(x))) [group addObject:x];
    // (the regular windows over the tiles here, newest -- front -- first: they join with it while there is room, a No Fit one not counted -- the
    //  rule of a window that opens, FitPlan.h MSBDFitWhenOneOpens, as DMCascadeStage and the Stage Manager engine's Fit tick have it)
    for (UIView *s in DMAerialStages().reverseObjectEnumerator) {
        NSString *x = DMStageBundle(s);
        if (x.length && ![x isEqualToString:b] && ![group containsObject:x] && ![loose containsObject:x] && DMStageTakesPartInFit(s)) [loose addObject:x];
    }
    // (every tiled window here minimized: it keeps its size, on its own, and joins them when one comes back -- or a new set with the regular windows
    //  on screen --, as a window that opens here: DMFitOpensBesideMinimized)
    UIView *bst = nil;
    for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:b]) { bst = s; break; }
    if (DMFitOpensBesideMinimized(bst, b, group, loose)) {
        gFitGroup = group;
        DMFitWatchSync();   // (the closure check: the group as it is now)
        DMLog([NSString stringWithFormat:@"[fit] %@ came from another desktop: the tiled windows here are minimized, it keeps its size", b]);
        return NO;
    }
    NSArray<NSString *> *joined = MSBDFitWhenOneOpens(b, group, loose);
    if (!joined) {
        gFitGroup = group;
        DMLog([NSString stringWithFormat:@"[fit] %@ came from another desktop: four windows take part here already, it is a regular window over them", b]);
        return NO;
    }
    group = [joined mutableCopy];
    [group removeObject:b];   // (the others: it goes in front of them below)
    for (NSString *x in loose) [gFitSlots removeObjectForKey:x];   // (a regular window joins as a new one)
    if (group.count == 2 && askLeft && askRight && !(gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue])) {   // (as DMCascadeStage asks a third window)
        // (both halves on screen, as DMCascadeStage counts them: with one minimized it takes the first tile, the others keep their places -- 1.8.8 H2)
        BOOL both = DMStageTakesPartInFit(DMStageForBundle(group[0])) && DMStageTakesPartInFit(DMStageForBundle(group[1]));
        NSString *s0 = both ? DMSlotNameForFrame(DMStageForBundle(group[0]).frame) : nil, *s1 = both ? DMSlotNameForFrame(DMStageForBundle(group[1]).frame) : nil;
        NSString *l = [s0 isEqualToString:@"left"] ? group[0] : ([s1 isEqualToString:@"left"] ? group[1] : nil);
        NSString *r = [s0 isEqualToString:@"right"] ? group[0] : ([s1 isEqualToString:@"right"] ? group[1] : nil);
        if (l && r) {
            gFitGroup = group;
            *askLeft = l; *askRight = r;
            DMLog([NSString stringWithFormat:@"[fit] %@ came from another desktop next to two tiled windows: which side, asked once it shows", b]);
            return NO;
        }
    }
    [group insertObject:b atIndex:0];
    gFitGroup = group;
    DMFitWatchSync();   // (the closure check: the group as it is now)
    if (group.count < 2) { DMLog([NSString stringWithFormat:@"[fit] %@ came from another desktop: alone here, it keeps its size", b]); return NO; }
    DMAssignTilesKeepingPlaces(b);   // (it takes the first tile, newest first; the windows here keep their places as far as they can -- FitPlan.h)
    DMLog([NSString stringWithFormat:@"[fit] %@ came from another desktop: %lu windows tiled here (%@ first)", b, (unsigned long)group.count, b]);
    return YES;
}
// A window brought from a desktop left at another screen shape (the iPad turned while that desktop was away): placed for this one while it is still
// hidden, as a turn places a window (DMRelayoutForOrientation) -- where it was the last time the screen had this shape, else the same relative
// place and size, inside the desktop.
static void DMMSWFitTurned(UIView *st, NSInteger fromId) {
    NSString *leftAt = gMSWLeftSize[[@(fromId) stringValue]];
    CGSize screen = [UIScreen mainScreen].bounds.size;
    if (!st || !leftAt.length || CGSizeFromString(leftAt).width <= 1 || CGSizeEqualToSize(CGSizeFromString(leftAt), screen)) return;
    CGRect usable = DMLayoutFrame(@"fill");
    if (CGRectIsNull(usable)) return;
    NSValue *saved = [objc_getAssociatedObject(st, kStageByOrientKey) objectForKey:DMOrientKey()];
    NSValue *was = objc_getAssociatedObject(st, kStageIntentKey), *fromSize = objc_getAssociatedObject(st, kStageIntentSizeKey);
    usable = DMBehindDockTurnArea(DMStageBundle(st), usable);   // (a window the user left behind the Dock: down to the screen's bottom, as a turn keeps it -- 1.8.7.5)
    CGRect f = DMFitInto(saved ? saved.CGRectValue : DMScaleFrame(was ? was.CGRectValue : st.frame, fromSize ? fromSize.CGSizeValue : CGSizeFromString(leftAt), screen), usable);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@'s desktop was left at %@, the screen is %@ now: its window is placed at %@", DMStageBundle(st), leftAt, NSStringFromCGSize(screen), NSStringFromCGRect(f)]);
    gStageFrameBypass = YES; st.frame = f; gStageFrameBypass = NO;
    DMSetStageIntent(st, f);
}
// 1.7.1 item 5 (KT): the app's window comes to the desktop on screen -- MSWAppDesk.h's Bring (Go to the App's Desktop off). w: the window that
// comes (DMMSWAppWindows). Its record moves here, its tiles with it (DMMSWFitBringHere), its away state ends (DMMSWApply: shown, keyboard focus
// let go). NO: it is a window of this desktop now, and the launch's own window path brings it forward as it brings any -- DMSurfaceWindowForApp,
// Aerial's icon tap: restored when it was minimized there, over a full-screen app if needed. YES: done here -- a full-screen app left on that
// desktop opens full screen here (that desktop shows its windows when it comes), a window whose app iPadOS closed opens again here at its place.
static BOOL DMMSWBringHere(NSString *b, NSDictionary *w) {
    NSInteger fromId = [w[@"d"] integerValue];
    NSString *kind = w[@"kind"], *from = DMMSWDeskName([gMSWDesks indexOfObject:@(fromId)]), *here = DMMSWDeskName(gMSWCur);
    DM_FEATURE_MARK("mac-switcher-bring-here");
    if ([kind isEqualToString:@"f"]) {
        [gMSWFullScreen removeObjectForKey:[@(fromId) stringValue]];
        DMMSWSave();
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: it was full screen on %@ -- it comes to %@, full screen", b, from, here]);
        DMOpenFullScreen(b);
        return YES;
    }
    gMSWWinDesk[b] = @(DMMSWCurId()); gMSWDesksDirty = YES;
    UIView *st = nil;
    if ([kind isEqualToString:@"w"]) for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:b]) { st = s; break; }
    BOOL gone = st && DMActiveEngine() == DMEngineMilkyWay && !DMMSWMinimizedByUs(st) && DMMSWMWAppGone(st, b, NULL);
    if (!st || gone) {   // (no window: its app was closed by iPadOS while that desktop was away -- opened again here, at its place)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: iPadOS closed it while %@ was away -- it opens again on %@, at its place", b, from, here]);
        DMMSWFitBringHere(b, fromId, NO, NULL, NULL);
        if (gone) DMMSWMWCloseGone(st);
        DMMSWSave();
        DMMSWRelaunchAt(b, gone);
        return YES;
    }
    DMMSWFitTurned(st, fromId);   // (left at another screen shape)
    NSString *askL = nil, *askR = nil;
    BOOL tiled = DMMSWFitBringHere(b, fromId, YES, &askL, &askR);
    DMMSWApply();   // (back: shown -- one we minimized stays so until the launch restores it --, its keyboard focus let go)
    if (tiled) { gMoveKeepsOrder = YES; DMApplyGroupSlots(st); gMoveKeepsOrder = NO; }   // (it straight into its tile, the others close up)
    if (askL && askR) {   // (after the launch's own path has brought it forward)
        NSString *bb = [b copy];
        DMMSWAsync(^{ if (DMStageForBundle(bb) == st) DMPromptForSide(st, bb, askL, askR); });
    }
    DMMSWSave();
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: its window was on %@ -- it comes to %@ (Go to the App's Desktop is off)", b, from, here]);
    return NO;
}
// (StatusBar.x, SBMainWorkspace's open requests: an app opened by Spotlight, a link, a notification or LaunchServices whose window is on another
//  desktop takes the window path, which brings its desktop; it was "left alone" and opened full screen on the current desktop, its window still
//  recorded on the other one -- found on the M1, 4 Oct)
static BOOL DMMSWWindowElsewhere(NSString *b) { return DMMSWElsewhereIndex(b) != NSNotFound; }
// Launching an app (StatusBar.x DMSurfaceWindowForApp, Aerial's icon tap): its window, or its full-screen app, on another desktop (and none of its
// on this one) -> MSWAppDesk.h: the window comes here (DMMSWBringHere), or with Go to the App's Desktop on that desktop comes, as on a Mac (the
// only way before 1.7.1: KT, 30 Oct, "it should come up on whichever desktop I am on"). YES: the launch is taken (a switch, or done here); NO: the
// launch's own path goes on -- for a window brought here, that path brings it forward.
MSBD_INTERNAL BOOL MSBDMemoryLaunchWaits(NSString *bid);   // MSBDSystemUtilities.m
static BOOL DMMSWLaunchSwitches(NSString *b) {
    if (!DMMSWMulti() || gRestoringWindows || !b.length || DMSMEngine()) return NO;
    NSString *bc = [b copy];
    // (a desktop is sliding in: the launch runs right after the slide, by the launch's own path -- its window's desktop, its window, or a launch. Run
    //  now, it "showed" a window kept hidden on its desktop -- Zetsu, MilkyWay4 --, opened the app again on the desktop being left -- Aerial --, or
    //  raised its window on the desktop being left just before that desktop went: the Dock tap did not bring the app, 1.4.5)
    BOOL tap = gIconTapLaunch;
    if (gMSWSwitching) {
        gMSWPendingLaunch = bc; gMSWPendingLaunchTap = tap;
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened while a desktop slides in: it comes right after the slide", b]);
        return YES;
    }
    if (MSBDMemoryLaunchWaits(b)) return NO;   // (quit a moment ago: its window on another desktop is going, the app opens anew on this one)
    NSArray<NSDictionary *> *wins = DMMSWAppWindows(b);
    NSUInteger pick = NSNotFound;
    DMMSWAppDeskWay way = DMMSWAppDeskDecide(wins, DMMSWCurId(), b, gMSWGoToAppDesk, &pick);
    NSUInteger i = pick == NSNotFound ? NSNotFound : [gMSWDesks indexOfObject:wins[pick][@"d"]];
    if (way == DMMSWAppDeskStay || i == NSNotFound || i == gMSWCur) return NO;
    if (way == DMMSWAppDeskBring) return DMMSWBringHere(bc, wins[pick]);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: it is on %@, which comes", b, DMMSWDeskName(i)]);
    // (its window comes to the front there, as the launch asked, by the launch's own window path on every engine: restored when it was minimized there,
    //  over a full-screen app if needed. Aerial had only a tap's raise, DMRaiseStageForBundle: a minimized window stayed minimized, 1.4.5. A switch
    //  that did not happen -- refused on the way -- brings nothing here: asking again from here went round and round, the switch refused each time)
    NSUInteger to = i;
    DMMSWSwitchTo(i, @"launch", ^{
        if (gMSWCur != to) { if (gMSWSwitching) { gMSWPendingLaunch = bc; gMSWPendingLaunchTap = tap; } else DMLog([NSString stringWithFormat:@"[macswitcher] %@: its desktop did not come -- the launch is left", bc]); return; }
        DMSurfaceWindowForApp(bc);
    });
    return YES;
}
// The flat entries of the model in use's desktops go -- its window records with their frames, full-screen apps, sizes, Fit and pictures; for the
// iPad's also those of no model (stale ones: 1.8.6 cleared every entry) and the other engines' records aside --; another display's stay (1.8.7).
static void DMMSWClearMine(void) {
    DMMSWModel *me = DMMSWM();
    BOOL (^mine)(id) = ^BOOL(id d) { DMMSWModel *o = MSWDispOwner(d, gMSWMain, gMSWModels); return o == me || (!o && me == gMSWMain); };
    for (NSString *k in [gMSWWinDesk.allKeys copy]) if (mine(gMSWWinDesk[k])) [gMSWWinDesk removeObjectForKey:k];
    for (NSString *k in [gMSWWinFrame.allKeys copy]) if (!gMSWWinDesk[k] || mine(gMSWWinDesk[k])) [gMSWWinFrame removeObjectForKey:k];
    for (NSMutableDictionary *d in @[gMSWFullScreen ?: @{}.mutableCopy, gMSWFit ?: @{}.mutableCopy, gMSWLeftSize ?: @{}.mutableCopy])
        for (NSString *k in [d.allKeys copy]) if (mine(@(k.integerValue))) [d removeObjectForKey:k];
    for (NSNumber *k in [gMSWShots.allKeys copy]) if (mine(k)) { [gMSWShots removeObjectForKey:k]; [gMSWShotSet removeObjectForKey:k]; }
    if (me == gMSWMain) { [gMSWAsideDesk removeAllObjects]; [gMSWAsideFrame removeAllObjects]; }
}
// Settings off (or the self-check): everything on Desktop 1 again (what it had is kept first, DMMSWKeepForLater below). The iPad's: another
// display's desktops stay as they are, in the desktops file, for when it is on again (1.8.7).
static void DMMSWCollapse(void) {
    if (!gMSWDesks) return;
    DMMSWForMain();
    if (gMSWDesks.count > 1) DMLog(@"[macswitcher] one desktop again: every window on Desktop 1");
    gMSWDesks = [NSMutableArray arrayWithObject:@1]; gMSWCur = 0;
    DMMSWClearMine();
    DMMSWApply();
    DMMSWSave();
}

// Settings off keeps the desktops for later, on again brings them back (1.5.2 item 14, KT: a feature turned off and on again gives back what it had,
// as the engine settings do). Off, the Mac Switcher is one desktop as before (DMMSWCollapse); what it had is kept first, in its own file
// (DMMSWKeptPath): the desktops, the windows on each with their places, each desktop's full-screen app, the screen size it was left at and its Fit
// to Window arrangement -- the desktop on screen's own too, live until then. Nothing is kept with one desktop.
static void DMMSWKeepForLater(void) {
    DMMSWForMain();   // (the iPad's: another display's session was ended first, DMMSWEndOtherDisplay)
    NSString *path = DMMSWKeptPath();
    if (gMSWDesks.count < 2) {
        if (gMSWKept || [[NSFileManager defaultManager] fileExistsAtPath:path]) { gMSWKept = nil; [[NSFileManager defaultManager] removeItemAtPath:path error:nil]; }
        return;
    }
    NSString *cur = [@(DMMSWCurId()) stringValue];
    NSMutableDictionary *fit = [NSMutableDictionary dictionary];
    for (NSString *k in gMSWFit) fit[k] = gMSWFit[k];
    if (DMSMEngine()) fit[cur] = @{@"smslots": [gSMFitSlots copy] ?: @{}, @"smfree": [gSMFreeWindows allObjects] ?: @[]};   // (as DMMSWSMLeave keeps it)
    else fit[cur] = @{@"group": [gFitGroup copy] ?: @[], @"slots": [gFitSlots copy] ?: @{}, @"free": [gFreeWindows allObjects] ?: @[], @"fitOn": @(DMFitEnabled())};   // (as a switch away)
    NSMutableDictionary *st = [@{@"desktops": [gMSWDesks copy], @"current": @(DMMSWCurId()), @"windows": [gMSWWinDesk copy] ?: @{}, @"frames": [gMSWWinFrame copy] ?: @{},
                                 @"fullscreen": [gMSWFullScreen copy] ?: @{}, @"leftSizes": [gMSWLeftSize copy] ?: @{}, @"fit": fit} mutableCopy];
    if (gMSWAsideDesk.count) { st[@"asideWindows"] = [gMSWAsideDesk copy]; st[@"asideFrames"] = [gMSWAsideFrame copy] ?: @{}; }   // (another engine's windows, MSWEngineRecords.h: code review 1.8.1.1, finding 4)
    gMSWKept = st;
    BOOL ok = [st writeToFile:path atomically:YES];
    DM_FEATURE_MARK("mac-switcher-desktops-kept");
    DMLog([NSString stringWithFormat:@"[macswitcher] kept for when the Mac Switcher is on again: desktops %@, current %@, %lu window records%@", [gMSWDesks componentsJoinedByString:@","],
           DMMSWDeskName(gMSWCur), (unsigned long)gMSWWinDesk.count, ok ? @"" : @" -- the kept file could not be written (kept in this run only)"]);
}
// On again: the kept desktops come back (read once, the file goes) -- what of them, MSWKept.h MSWKeptBringBack; gathered here: what is there now.
// A quit through the tweak already went from the kept file (DMMSWKeptForget); the check here catches every other way a window went. The desktops
// file already holding several desktops (written meanwhile) wins: the kept copy goes.
// On at SpringBoard's start (DMMSWApplyPref from its constructor, gDMInCtor): once the main queue runs -- this asks for the screen, which is never
// done from a constructor (StatusBar.x gDMInCtor, GitHub #16) --, and as the start it is (start): the engine as the constructor read it, nothing
// told and no stage or window read, as in the constructor (none was there yet). So every kept window comes back and the tick applies the desktops,
// as when this ran in the constructor (1.8.7.5), and SpringBoard's stages are not asked while it starts (review of the #16 fix, F1: at the first
// main-queue turn they can be half restored). The engine is read in the constructor only where it was read before: a kept copy, one desktop.
// Mac test: tools/test-ctornouikit.sh (c).
static void DMMSWBringBackAt(BOOL start, BOOL startSM);
static void DMMSWBringBack(void) {
    if (gDMInCtor) {
        NSDictionary *st = gMSWKept ?: [NSDictionary dictionaryWithContentsOfFile:DMMSWKeptPath()];
        BOOL sm = [st isKindOfClass:[NSDictionary class]] && gMSWDesks.count <= 1 && DMSMEngine();
        DMMSWAsync(^{ if (gMSWOn) DMMSWBringBackAt(YES, sm); });
        return;
    }
    DMMSWBringBackAt(NO, NO);
}
static void DMMSWBringBackAt(BOOL start, BOOL startSM) {
    if (!DMMSWForMain()) return;   // (the iPad's, at the switch's on: no session runs then)
    NSString *path = DMMSWKeptPath();
    NSDictionary *st = gMSWKept;
    BOOL file = [[NSFileManager defaultManager] fileExistsAtPath:path];
    if (!st && file) st = [NSDictionary dictionaryWithContentsOfFile:path];
    gMSWKept = nil;
    if (file) [[NSFileManager defaultManager] removeItemAtPath:path error:nil];   // (read once, also when it could not be read)
    if (![st isKindOfClass:[NSDictionary class]]) return;
    if (gMSWDesks.count > 1) {
        DMLog([NSString stringWithFormat:@"[macswitcher] the desktops file has %lu desktops already: they stay, the kept ones are dropped", (unsigned long)gMSWDesks.count]);
        return;
    }
    // (what is there now, to leave out what went meanwhile -- told by the engine's own state, never by a clock: Stage Manager, its stages as
    //  SpringBoard has them (DMMSWSMAlive: NO while they can't be read); Aerial / Zetsu / MilkyWay4, the window restore over (gWindowSaveOn: set
    //  once the restore has finished or found nothing to bring back -- an engine that comes up late keeps it off meanwhile, up to ~39 s). Not
    //  told: every kept window and full-screen app comes back, and the usual rules forget a closed one later -- Stage Manager's tick, a window in
    //  no stage; the other engines, one of the current desktop without a window. Logic test L2)
    BOOL sm = start ? startSM : DMSMEngine(), told = NO;
    NSMutableSet<NSString *> *aliveKeys = [NSMutableSet set], *aliveApps = [NSMutableSet set];
    NSMutableArray<NSArray<NSString *> *> *stages = [NSMutableArray array];
    NSMutableArray<NSString *> *windowApps = [NSMutableArray array];
    NSUInteger front = NSNotFound;
    if (!start) {   // (SpringBoard's start: nothing read, not told -- DMMSWBringBack)
        if (sm) front = DMMSWSMStagesNow(stages);
        else for (UIView *s in DMAerialStagesAll()) { NSString *b = DMStageBundle(s); if (b.length && ![windowApps containsObject:b]) [windowApps addObject:b]; }
        if (sm) told = DMMSWSMAlive(aliveKeys, aliveApps);
        else if (gWindowSaveOn && !gRestoringWindows) { [aliveApps addObjectsFromArray:windowApps]; told = YES; }
    }
    // (what the user quit meanwhile, by what records a quit: the prewarm quit set -- our red light, Force Quit and the App Switcher's swipe-up;
    //  kept across a respring; each of those quits also takes the app out of the kept copy as it happens, DMMSWKeptForget, the swipe-up since
    //  audit M9 of 1.8.7.2 -- together with the app not running now. Not running alone is no quit: a
    //  respring, a reboot or memory pressure while off end apps too, and those come back as before. Logic test L1, recheck R1)
    NSSet<NSString *> *running = told ? DMLiveRunningBundleIDs() : nil;
    NSSet<NSString *> *quit = gPrewarmQuitSet ? [NSSet setWithArray:gPrewarmQuitSet] : nil;
    NSDictionary *r = MSWKeptBringBack(st, sm, told, aliveKeys, aliveApps, stages, front, sm ? [DMSMMinimizedSet() allObjects] : @[], windowApps,
                                       running, quit, NSStringFromCGSize([UIScreen mainScreen].bounds.size), kMSWMaxDesks);
    if (!r) return;
    // (1.8.7: another display's entries stay as they are -- its desktops were never collapsed)
    NSMutableDictionary *ow = [NSMutableDictionary dictionary], *of = [NSMutableDictionary dictionary], *ofs = [NSMutableDictionary dictionary], *ols = [NSMutableDictionary dictionary], *ofit = [NSMutableDictionary dictionary];
    BOOL (^other)(id) = ^BOOL(id d) { DMMSWModel *o = MSWDispOwner(d, gMSWMain, gMSWModels); return o && o != gMSWMain; };
    for (NSString *k in gMSWWinDesk) if (other(gMSWWinDesk[k])) { ow[k] = gMSWWinDesk[k]; if (gMSWWinFrame[k]) of[k] = gMSWWinFrame[k]; }
    for (NSString *k in gMSWFullScreen) if (other(@(k.integerValue))) ofs[k] = gMSWFullScreen[k];
    for (NSString *k in gMSWLeftSize) if (other(@(k.integerValue))) ols[k] = gMSWLeftSize[k];
    for (NSString *k in gMSWFit) if (other(@(k.integerValue))) ofit[k] = gMSWFit[k];
    gMSWDesks = [r[@"desktops"] mutableCopy]; gMSWCur = [r[@"current"] unsignedIntegerValue];
    gMSWWinDesk = [r[@"windows"] mutableCopy]; gMSWWinFrame = [r[@"frames"] mutableCopy];
    gMSWFullScreen = [r[@"fullscreen"] mutableCopy]; gMSWLeftSize = [r[@"leftSizes"] mutableCopy]; gMSWFit = [r[@"fit"] mutableCopy];
    [gMSWWinDesk addEntriesFromDictionary:ow]; [gMSWWinFrame addEntriesFromDictionary:of]; [gMSWFullScreen addEntriesFromDictionary:ofs]; [gMSWLeftSize addEntriesFromDictionary:ols]; [gMSWFit addEntriesFromDictionary:ofit];
    MSWAsideRead(st, gMSWAsideDesk, gMSWAsideFrame);   // (a desktop that is gone by then: DMMSWRecordsBeforeRestore leaves its entries out)
    for (NSString *b in r[@"gone"]) for (NSString *dk in [gMSWFit allKeys]) { NSDictionary *x = DMMSWFitWithout(gMSWFit[dk], b); if (x) gMSWFit[dk] = x; }   // (their tiles close up)
    for (NSNumber *k in [gMSWShots.allKeys copy]) if (!other(k)) { [gMSWShots removeObjectForKey:k]; [gMSWShotSet removeObjectForKey:k]; }
    gMSWDesksDirty = YES;
    NSDictionary<NSString *, NSNumber *> *fresh = r[@"fresh"];
    NSMutableArray<NSString *> *freshNames = [NSMutableArray array];
    for (NSString *k in fresh) [freshNames addObject:[NSString stringWithFormat:@"%@ -> %@", DMSMKeyText(k), DMMSWDeskName([gMSWDesks indexOfObject:fresh[k]])]];
    NSMutableArray<NSString *> *gone = [NSMutableArray array];   // (each named with why when it was made full screen with green meanwhile)
    NSArray *madeFull = [st[@"madeFullScreen"] isKindOfClass:[NSArray class]] ? st[@"madeFullScreen"] : @[];
    for (NSString *b in r[@"gone"]) [gone addObject:[madeFull containsObject:b] && ![quit containsObject:b] ? [b stringByAppendingString:@" (made full screen)"] : b];
    DMLog([NSString stringWithFormat:@"[macswitcher] the desktops kept when the Mac Switcher went off are back: %@, current %@; %@ window records back, %@, %@",
           [gMSWDesks componentsJoinedByString:@","], DMMSWDeskName(gMSWCur), r[@"back"],
           !told ? @"closed windows not told yet (the windows or stages not back yet: all kept, the usual rules forget a closed one)" : (gone.count ? [NSString stringWithFormat:@"left out (closed or quit meanwhile): %@", [gone componentsJoinedByString:@", "]] : @"none closed or quit meanwhile"),
           fresh.count ? [NSString stringWithFormat:@"new since: %@", [freshNames componentsJoinedByString:@", "]] : @"none new since"]);
    DM_FEATURE_MARK("mac-switcher-desktops-back");
    if (told) DMMSWApply();   // (Aerial / Zetsu / MilkyWay4: the other desktops' windows go away now; at a start the tick does it)
    DMMSWSave();
}

// A window without a picture, where it is (f): a dark card with its app's icon (nil: too small to show).
static UIView *DMMSWIconCard(NSString *bundle, CGRect f) {
    if (f.size.width < 40.0 || f.size.height < 40.0) return nil;
    if ([MSBDSystemHiddenApps() containsObject:bundle]) return nil;   // (D54: a hidden app has no card either)
    UIView *card = [[UIView alloc] initWithFrame:f];
    card.userInteractionEnabled = NO;
    card.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.92];
    card.layer.cornerRadius = 10.0; card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor; card.layer.borderWidth = 1.0;
    UIImage *icon = DMAppIcon(bundle);
    if (icon) {
        CGFloat side = MIN(96.0, MIN(f.size.width, f.size.height) * 0.4);
        UIImageView *iv = [[UIImageView alloc] initWithImage:icon];
        iv.frame = CGRectMake((f.size.width - side) / 2.0, (f.size.height - side) / 2.0, side, side);
        [card addSubview:iv];
    }
    return card;
}
// An away desktop drawn from its parts, when its picture is stale (windows moved onto it by a remove, or one closed while away): the wallpaper
// and each of its windows' own pictures at their places, back to front. b: the screen in root coordinates.
static UIView *DMMSWComposedDesktop(NSInteger did, CGRect b) {
    DMMSWDropProtectedPictures();
    if (DMSMEngine()) return DMMSWSMComposedDesktop(did, b);   // (Stage Manager: its window cards' pictures, MacSwitcherSM.h)
    DMMSWWallLazy();
    UIView *c = [[UIView alloc] initWithFrame:b];
    c.backgroundColor = [UIColor blackColor];
    c.clipsToBounds = YES;
    DMMSWWallView(c, NO);   // (the wallpaper, following a change of our Desktop Picture while it shows)
    NSUInteger n = 0, icons = 0;
    for (UIView *st in DMAerialStagesAll()) {
        NSString *b2 = DMStageBundle(st);
        if (!b2.length || gMSWWinDesk[b2].integerValue != did || DMStageMinimized(st)) continue;
        UIView *pic = gMSWWinShots[b2];
        if (pic && !DMMSWPicTrueOn(pic, did)) pic = nil;   // (a window that covered part of it left that desktop: an icon card instead of its picture)
        CGRect f = gMSWWinFrame[b2] ? CGRectFromString(gMSWWinFrame[b2]) : st.frame;
        if (pic) {
            [pic removeFromSuperview];
            pic.transform = CGAffineTransformIdentity;
            pic.frame = f;
            pic.tag = 0x4D53;   // (a window's picture: over the shared windows' portals, DMMSWSlShared)
            [c addSubview:pic];
            n++;
            continue;
        }
        // (no picture of it yet -- hidden since a respring, not seen since, or let go under memory pressure: its place, a dark card with its app's
        //  icon, as the Stage Manager desktops draw it; a desktop that a window was dropped on showed that window alone)
        UIView *card = DMMSWIconCard(b2, f);
        if (!card) continue;
        card.tag = 0x4D53;
        [c addSubview:card];
        icons++;
    }
    objc_setAssociatedObject(c, kMSWDrawnKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (kept as its thumbnail: DMMSWDeskPicture asks for the shared windows at each slide)
    DMLog([NSString stringWithFormat:@"[macswitcher] desktop %ld's thumbnail drawn from its wallpaper, %lu window pictures and %lu app icons (its picture was out of date)", (long)did, (unsigned long)n, (unsigned long)icons]);
    return c;
}
// The coming desktop's picture for the slide: as it was left (its thumbnail), while its windows are the same and the screen has its shape. Else it
// is drawn from its parts: its wallpaper, what every desktop shows alike -- the Home Screen, the Dock, the menu bar --, live (portals of their
// windows, made once the slide is up: DMMSWSlShared), and its windows' own pictures where they were (when it was left in this shape). Stage
// Manager: its own pictures (MacSwitcherSM.h); none yet: the wallpaper.
static UIView *DMMSWDeskPicture(NSUInteger i, CGRect b) {
    DMMSWDropProtectedPictures();
    if (i >= gMSWDesks.count) return nil;
    NSInteger did = gMSWDesks[i].integerValue;
    UIView *pic = DMSMEngine() ? DMMSWSMDeskPicture(did, b) : nil;
    NSString *left = gMSWLeftSize[[@(did) stringValue]];
    BOOL sameShape = !left || CGSizeEqualToSize(CGSizeFromString(left), b.size);
    if (!DMSMEngine()) {
        UIView *shot = gMSWShots[@(did)];
        if (shot && sameShape && CGSizeEqualToSize(shot.bounds.size, b.size) && [gMSWShotSet[@(did)] isEqualToArray:DMMSWWindowSet(did)]) pic = shot;
        // (kept but drawn from its parts -- a window dropped on it in the view, moved onto it by a remove, closed while it was away
        //  (DMMSWComposedDesktop) --: the Home Screen, the Dock and the menu bar come live on every slide, under its windows, as on a desktop drawn
        //  from its parts here below; they were missing in the slide and popped in at the reveal, 1.4.2 -- the same as Stage Manager's, item 2)
        if (pic && [objc_getAssociatedObject(pic, kMSWDrawnKey) boolValue] && !DMTestFlag("/tmp/msw-drawnshared-old")) objc_setAssociatedObject(pic, kMSWSharedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (pic) return pic;
    DMMSWWallLazy();
    UIView *c = [[UIView alloc] initWithFrame:b];
    c.backgroundColor = [UIColor blackColor]; c.clipsToBounds = YES; c.userInteractionEnabled = NO;
    DMMSWWallView(c, NO);
    objc_setAssociatedObject(c, kMSWSharedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSUInteger n = 0, cards = 0;
    if (sameShape && !DMSMEngine())
        for (UIView *st in DMAerialStagesAll()) {
            NSString *b2 = DMStageBundle(st);
            if (!b2.length || gMSWWinDesk[b2].integerValue != did || DMStageMinimized(st)) continue;
            UIView *wp = gMSWWinShots[b2];
            if (wp && !DMMSWPicTrueOn(wp, did)) wp = nil;
            CGRect f = gMSWWinFrame[b2] ? CGRectFromString(gMSWWinFrame[b2]) : st.frame;
            UIView *holder = wp ? [[UIView alloc] initWithFrame:f] : DMMSWIconCard(b2, f);   // (no picture of it -- since a respring, or let go
            if (!holder) continue;                                                          //  under memory pressure --: its app icon card, as the strip)
            holder.tag = 0x4D53;   // (a window's picture: over the shared windows' portals)
            if (wp) { [wp removeFromSuperview]; wp.transform = CGAffineTransformIdentity; wp.frame = holder.bounds; [holder addSubview:wp]; n++; } else cards++;
            [c addSubview:holder];
        }
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ for the slide: drawn from its parts (%@wallpaper, %lu window pictures, %lu app icon cards%@)", DMMSWDeskName(i), gMSWWallContents ? @"" : @"no ", (unsigned long)n, (unsigned long)cards, sameShape ? @"" : @"; it was left in the other orientation"]);
    return c;
}
// The desktop on the screen drawn from its parts, for a switch from the open view when no picture of it is kept (DMMSWSwitchRun: a window was
// dragged away in the view, and no picture of the screen taken now can leave the view out on iPadOS 15). As the coming desktop's parts
// (DMMSWDeskPicture): its full-screen app's picture (fsPic, asked just before), its wallpaper, what every desktop shows alike live (DMMSWSlShared),
// and its windows where they are, back to front -- each one's part of the view's opening picture (gMSWCutShot); one that a window dragged away
// since covered in part gets its app icon card instead (that part would show the window that went). Native windows in their layer's place: just
// above the engine's windows while one is active, else behind them. Never kept as the desktop's thumbnail (kMSWNotKeptKey, DMMSWSwEnd): its next
// visit is drawn from its parts too.
static UIView *DMMSWLeftFromParts(UIView *fsPic, UIView *fsSrc) {
    CGRect b = [UIScreen mainScreen].bounds;
    UIScreen *scr = [UIScreen mainScreen];
    NSInteger did = DMMSWCurId();
    DMMSWWallLazy();
    UIView *c = [[UIView alloc] initWithFrame:b];
    c.backgroundColor = [UIColor blackColor]; c.clipsToBounds = YES; c.userInteractionEnabled = NO;
    DMMSWWallView(c, NO);
    objc_setAssociatedObject(c, kMSWSharedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(c, kMSWNotKeptKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (fsPic && fsSrc) {   // (where its scene view is on the screen, turned as it is; over the Home Screen: the shared windows go under it)
        CGRect fb = fsSrc.bounds;
        CGPoint o = [fsSrc convertPoint:fb.origin toCoordinateSpace:scr.coordinateSpace];
        CGPoint x = [fsSrc convertPoint:CGPointMake(fb.origin.x + 100.0, fb.origin.y) toCoordinateSpace:scr.coordinateSpace];
        CGPoint m = [fsSrc convertPoint:CGPointMake(CGRectGetMidX(fb), CGRectGetMidY(fb)) toCoordinateSpace:scr.coordinateSpace];
        CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0;
        if (k > 0.01) {
            fsPic.transform = CGAffineTransformIdentity;
            fsPic.bounds = CGRectMake(0, 0, fb.size.width, fb.size.height);
            fsPic.center = m;
            fsPic.transform = CGAffineTransformScale(CGAffineTransformMakeRotation(atan2(x.y - o.y, x.x - o.x)), k, k);
            fsPic.tag = DMTestFlag("/tmp/msw-fsportals-old") ? 0x4D53 : 0x4D54;   // (the full-screen app's picture: the shared windows above apps go over it, DMMSWSlShared)
            [c addSubview:fsPic];
        } else fsPic = nil;
    }
    UIView *shot = gMSWCutShot && gMSWCutShotId == did && CGSizeEqualToSize(gMSWCutShot.bounds.size, b.size) ? gMSWCutShot : nil;
    __block NSUInteger n = 0, cards = 0, none = 0;
    void (^place)(UIView *, NSString *, NSString *) = ^(UIView *w, NSString *key, NSString *bundle) {
        CGRect r = [w convertRect:w.bounds toCoordinateSpace:scr.coordinateSpace];
        UIView *cut = shot && DMMSWCutTrue(key, did) ? DMMSWCutOut(shot, r) : nil;   // (the window's whole size, its part on the screen in it)
        if (cut) cut.frame = r;
        UIView *pic = cut ?: (bundle ? DMMSWIconCard(bundle, r) : nil);
        if (!pic) { none++; return; }
        pic.tag = 0x4D53; pic.userInteractionEnabled = NO;   // (a window's picture: over the shared windows' portals)
        if (cut) n++; else cards++;
        [c addSubview:pic];
    };
    NSMutableArray<UIView *> *natives = [NSMutableArray array];   // (this desktop's, on the screen, back to front)
    for (DMNativeWindow *w in gNativeWindows) {
        NSNumber *d = objc_getAssociatedObject(w, kMSWNativeDeskKey);
        if (!w.hidden && w.superview && (!d || d.integerValue == did)) [natives addObject:w];
    }
    BOOL nativesFront = gNativeLayer && gNativeLayer.windowLevel > kNWBackLevel + 0.01;
    if (!nativesFront) for (UIView *w in natives) place(w, DMMSWNativeCutKey(w), nil);
    for (UIView *st in DMAerialStagesAll()) {
        NSString *b2 = DMStageBundle(st);
        if (!b2.length || st.hidden || st.alpha < 0.05 || DMStageMinimized(st) || [objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) continue;
        NSNumber *d = gMSWWinDesk[b2];
        if (d && d.integerValue != did) continue;   // (a window dragged to another desktop that has not landed yet: not this desktop's)
        place(st, b2, b2);
    }
    if (nativesFront) for (UIView *w in natives) place(w, DMMSWNativeCutKey(w), nil);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ leaves drawn from its parts (the view is open, its opening picture shows a window dragged away): %@%@wallpaper, %lu window pictures from the opening picture, %lu app icon cards%@",
        DMMSWDeskName(gMSWCur), fsPic ? @"its full-screen app's picture, " : @"", gMSWWallContents ? @"" : @"no ", (unsigned long)n, (unsigned long)cards, none ? [NSString stringWithFormat:@", %lu native window(s) left out (a dragged one covered them)", (unsigned long)none] : (shot ? @"" : @" (no opening picture)")]);
    return c;
}
// A picture drawn from parts gets the shared windows live, under its window pictures -- once the slide's root is on screen (portals are placed
// through the screen's coordinates).
// A full-screen app's picture in it (tag 0x4D54, DMMSWLeftFromParts): the shared windows that are above apps -- the menu bar, the Dock -- go over
// that picture (under the windows' pictures), the ones behind apps (the Home Screen) under it. All went under it: the leaving picture of a desktop
// with a full-screen app lost its menu bar (b6ba9a0's branch; 1.4.1 logic test L-2).
static void DMMSWSlShared(UIView *pic) {
    if (![objc_getAssociatedObject(pic, kMSWSharedKey) boolValue] || !gMSWSlRoot) return;
    objc_setAssociatedObject(pic, kMSWSharedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIView *v in [pic.subviews copy]) if (v.tag == 0x4D55) [v removeFromSuperview];   // (a kept picture drawn from parts: the last slide's holders, their portals let go)
    UIView *firstWin = nil, *fsApp = nil;
    for (UIView *v in pic.subviews) { if (v.tag == 0x4D53 && !firstWin) firstWin = v; if (v.tag == 0x4D54 && !fsApp) fsApp = v; }
    CGRect b = gMSWSlRoot.bounds;
    for (UIWindow *w in DMMSWScreenWindows()) {
        NSString *cn = NSStringFromClass([w class]);
        if (DMMSWOurOrEngineWindow(w) || [cn isEqualToString:@"SBMainSwitcherWindow"] || ([cn hasPrefix:@"_SBWallpaper"] && gMSWWallContents)) continue;
        UIView *holder = [[UIView alloc] initWithFrame:b];
        holder.userInteractionEnabled = NO;
        holder.tag = 0x4D55;   // (a shared window's place in the picture)
        CGRect r = CGRectNull;
        // (SpringBoard's own status bar while a full-screen app is in front: transparent (alpha 0) -- the menu bar on the screen is the one drawn in
        //  that app's switcher page --, so a desktop drawn from its parts had no menu bar in the slide and it popped in at the reveal (M1 9 Oct, an
        //  arriving desktop drawn from its parts after Tips full screen). Such a picture gets the bar itself, whose portal does not take its alpha.
        //  Not a picture with a full-screen app's own picture in it: that one carries the app's menu bar, DMMSWFullScreenWithBar. Debug
        //  /tmp/msw-sharedbar-old = before.)
        UIView *src = w, *bar = nil;
        if (!fsApp && DMSBIsBarWindowName(cn) && !DMTestFlag("/tmp/msw-sharedbar-old")) {
            Class barClass = NSClassFromString(DMSBName("UIStatusBar_Modern"));
            for (UIView *v in w.subviews) if (barClass && [v isKindOfClass:barClass]) { bar = v; break; }
            if (bar && !bar.hidden && bar.alpha < 0.01) src = bar; else bar = nil;
        }
        UIView *p = DMMSWPortalInPlace(src, gMSWSlRoot, holder, &r);
        if (!p) continue;
        [gMSWPortals removeObjectIdenticalTo:p];
        if (bar ? !CGRectContainsRect(CGRectInset(b, -0.5, -0.5), r) : !CGRectEqualToRect(CGRectIntegral(CGRectInset(r, 0.5, 0.5)), CGRectIntegral(CGRectInset(b, 0.5, 0.5)))) {
#if DEBUG
            if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[mswshared] %@ (level %.0f) left out: it lands at %@", cn, w.windowLevel, NSStringFromCGRect(r)]);
#endif
            DMMSWPortalLetGo(p); continue;
        }
        if (!gMSWSlPortals) gMSWSlPortals = [NSMutableArray array];
        [gMSWSlPortals addObject:p];
        BOOL underApp = fsApp && w.windowLevel <= UIWindowLevelNormal + 0.5;
        if (underApp) [pic insertSubview:holder belowSubview:fsApp];   // (behind apps: under the full-screen app)
        else if (firstWin) [pic insertSubview:holder belowSubview:firstWin]; else [pic addSubview:holder];
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[mswshared] %@ (level %.0f)%@: %@", cn, w.windowLevel, bar ? @" -- its status bar, transparent on the screen (a full-screen app in front), opaque here" : @"",
            underApp ? @"under the full-screen app's picture" : (fsApp ? @"over the full-screen app's picture" : (firstWin ? @"under the window pictures" : @"on top"))]);
#endif
    }
}

// The strip's places for `count` desktops (and "+" while there is room for another and withPlus): each desktop's tile (appended to rects), "+"
// (CGRectNull: none) and, returned, the strip's height. b: the root's bounds.
static CGFloat DMMSWStripLayout(CGRect b, NSUInteger count, BOOL withPlus, NSMutableArray<NSValue *> *rects, CGRect *plus) {
    CGFloat stripH = MIN(150.0, MAX(96.0, b.size.height * 0.15)), labelH = kMSWStripLabelH;
    CGFloat thumbH = stripH - labelH - 22.0, thumbW = thumbH * b.size.width / b.size.height;
    BOOL hasPlus = withPlus && count < kMSWMaxDesks;
    NSUInteger n = MAX((NSUInteger)1, count), tiles = n + (hasPlus ? 1 : 0);
    CGFloat gap = kMSWStripGap;
    if (tiles * thumbW + (tiles - 1) * gap > b.size.width - 40.0) { CGFloat k = (b.size.width - 40.0 - (tiles - 1) * gap) / (tiles * thumbW); thumbW *= k; thumbH *= k; }
    CGFloat x0 = (b.size.width - (tiles * thumbW + (tiles - 1) * gap)) / 2.0;
    for (NSUInteger i = 0; i < n; i++) [rects addObject:[NSValue valueWithCGRect:CGRectIntegral(CGRectMake(x0 + i * (thumbW + gap), 12.0, thumbW, thumbH))]];
    if (plus) *plus = hasPlus ? CGRectIntegral(CGRectMake(x0 + n * (thumbW + gap), 12.0, thumbW, thumbH)) : CGRectNull;
    return stripH;
}
// The strip: the desktops (the current one live, the others as they were left) and "+". Made for root (on screen; b its bounds) and returned
// (the caller adds it); its places and views are kept in gMSWDeskRects / gMSWDeskClips / gMSWDeskLabels / gMSWXViews / gMSWPlusRect.
static UIView *DMMSWBuildStrip(UIView *root, CGRect b) {
    DMMSWDropProtectedPictures();   // (built again while the view is open: a window that landed on a desktop is in that desktop's picture)
    NSMutableArray<NSValue *> *rects = [NSMutableArray array];
    CGRect plusRect = CGRectNull;
    // (desktops with every engine: DMMSWDesktopsHere is NO only while the Mac Switcher is off -- the desktop on screen alone then, and no "+")
    BOOL desks = DMMSWDesktopsHere();
    CGFloat stripH = DMMSWStripLayout(b, desks ? gMSWDesks.count : 1, desks, rects, &plusRect), labelH = kMSWStripLabelH;
    UIView *strip = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, stripH)];
    strip.userInteractionEnabled = NO;
    NSUInteger n = rects.count;
    gMSWDeskRects = [NSMutableArray array]; gMSWXViews = [NSMutableArray array];
    gMSWDeskClips = [NSMutableArray array]; gMSWDeskLabels = [NSMutableArray array]; gMSWStripPortals = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        CGRect r = [rects[i] CGRectValue];
        [gMSWDeskRects addObject:rects[i]];
        UIView *clip = [[UIView alloc] initWithFrame:r];
        clip.clipsToBounds = YES; clip.layer.cornerRadius = 6.0; clip.backgroundColor = [UIColor blackColor];
        BOOL current = i == MIN(gMSWCur, n - 1);
        if (current) {
            clip.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.9].CGColor; clip.layer.borderWidth = 2.0;
            UIView *desk = [[UIView alloc] initWithFrame:b];
            // (308, KT's iPadOS 18.5 recording 17 Dec, iPadOS 18.5: as the view closed, this thumbnail turned into iPadOS's own wallpaper -- dark blue --
            //  and stayed after the other two had faded. Its live copy of the wallpaper window holds PosterBoard's poster, a hosted layer, and
            //  our Desktop Picture over it: the poster did not take the fading strip's opacity (drawn at full strength while the strip went to 0),
            //  our picture did, so the poster came through and outlived the fade (the lab's recording on iPadOS 18.5, 17 Dec). The wallpaper here is
            //  now the view's own picture of it (the background's, DMMSWWallpaperBackground: ours, or iPadOS's as shown), as a desktop drawn from
            //  its parts has it on a slide (DMMSWSlShared leaves that window out the same way); the other windows stay live. The iPad's view
            //  only, and only while it has that picture (another display's has none; nor the live blur). Debug /tmp/msw-livewall-old = before.)
            BOOL ownWall = gMSWWallContents && DMMSWIsMain() && !DMTestFlag("/tmp/msw-livewall-old");
            if (ownWall) DMMSWWallView(desk, NO);
            for (UIWindow *sw in DMMSWScreenWindows()) {
                if (ownWall && [NSStringFromClass([sw class]) hasPrefix:@"_SBWallpaper"]) continue;
                CGRect pr = CGRectNull;
                UIView *p = DMMSWPortalInPlace(sw, root, desk, &pr);
                // (a Zetsu window is a window of its own the size of the app's window: it lands where it is on the screen -- left out, the current
                //  desktop's tile showed no windows under Zetsu)
                if (p && !DMIsZetsuWindow(sw) && !CGRectEqualToRect(CGRectIntegral(CGRectInset(pr, 0.5, 0.5)), CGRectIntegral(CGRectInset(b, 0.5, 0.5)))) {
                    DMLog([NSString stringWithFormat:@"[macswitcher] the desktop's thumbnail leaves out %@: it lands at %@, not on the screen", NSStringFromClass([sw class]), NSStringFromCGRect(pr)]);
                    [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p);
                } else if (p) [gMSWStripPortals addObject:p];
            }
            desk.transform = CGAffineTransformMakeScale(r.size.width / b.size.width, r.size.height / b.size.height);
            desk.center = CGPointMake(r.size.width / 2.0, r.size.height / 2.0);
            [clip addSubview:desk];
        } else {
            NSNumber *did = gMSWDesks.count > i ? gMSWDesks[i] : nil;
            UIView *shot = did ? gMSWShots[did] : nil;
            // (Stage Manager: a picture taken while the iPad stood the other way is drawn again too, as on the slide, DMMSWSMDeskPicture)
            BOOL otherShape = shot && DMSMEngine() && !CGSizeEqualToSize(shot.bounds.size, b.size);
            if (did && (!shot || otherShape || ![gMSWShotSet[did] isEqualToArray:DMMSWWindowSet(did.integerValue)]) && (shot || DMMSWWindowSet(did.integerValue).count)) shot = DMMSWComposedDesktop(did.integerValue, b);   // (stale or none)
            // (its wallpaper, below, taken now if no view took it yet, as the slide takes it: another display's view takes none -- its background is
            //  the live blur -- and its empty desktop not seen since the start was black, iPad 2 over AirPlay d27)
            if (!shot && !gMSWWallContents) DMMSWWallLazy();
            if (shot) {   // (as it was left: scaled to fill the tile)
                [shot removeFromSuperview];
                shot.transform = CGAffineTransformIdentity;
                CGSize ss = shot.bounds.size;
                CGFloat k = MAX(r.size.width / MAX(1.0, ss.width), r.size.height / MAX(1.0, ss.height));
                shot.transform = CGAffineTransformMakeScale(k, k);
                shot.center = CGPointMake(r.size.width / 2.0, r.size.height / 2.0);
                [clip addSubview:shot];
            } else DMMSWWallView(clip, YES);   // (not seen since the respring: its wallpaper, filling the tile)
        }
        [strip addSubview:clip];
        [gMSWDeskClips addObject:clip];
        UILabel *dl = DMMSWLabel(DMMSWDeskName(i), 12.0, UIFontWeightMedium);
        dl.frame = CGRectMake(CGRectGetMinX(r) - 20, CGRectGetMaxY(r) + kMSBDMSWStripLabelTop, r.size.width + 40, labelH);
        [strip addSubview:dl];
        [gMSWDeskLabels addObject:dl];
        // the remove button (not on Desktop 1): shown while the pointer is over the desktop, or after a held finger
        UIView *x = [[UIView alloc] initWithFrame:CGRectMake(CGRectGetMinX(r) - 9, CGRectGetMinY(r) - 9, 22, 22)];
        x.backgroundColor = [UIColor colorWithWhite:0.25 alpha:0.95]; x.layer.cornerRadius = 11.0;
        x.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor; x.layer.borderWidth = 1.0;
        UILabel *xl = DMMSWLabel(@"×", 16.0, UIFontWeightSemibold); xl.frame = x.bounds; [x addSubview:xl];
        x.hidden = YES;
        [strip addSubview:x];
        [gMSWXViews addObject:i == 0 ? (id)[NSNull null] : x];
    }
    gMSWDeskRect = [gMSWDeskRects[MIN(gMSWCur, n - 1)] CGRectValue];
    gMSWPlusRect = plusRect; gMSWPlusView = nil;
    if (!CGRectIsNull(gMSWPlusRect)) {
        UIView *plus = [[UIView alloc] initWithFrame:gMSWPlusRect];
        plus.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14];
        plus.layer.cornerRadius = 6.0;
        plus.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.25].CGColor; plus.layer.borderWidth = 1.0;
        UILabel *plusLabel = DMMSWLabel(@"+", gMSWPlusRect.size.height * 0.45, UIFontWeightLight);
        plusLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
        plusLabel.frame = plus.bounds;
        [plus addSubview:plusLabel];
        [strip addSubview:plus];
        gMSWPlusView = plus;
    }
    gMSWStrip = strip; gMSWStripH = stripH;
    return strip;
}
#if MSBD_EXT15   // (the strip of the external display's own desktops, Ext15Overview.h: this one's places, tiles, names, remove buttons and "+")
UIView *MSBExt15DeskStrip(CGRect b, NSUInteger count, NSUInteger now, void (^fill)(NSUInteger i, UIView *desk), NSMutableArray<NSValue *> *rects, CGRect *plus) {
    CGFloat stripH = DMMSWStripLayout(b, count, YES, rects, plus);
    UIView *strip = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, stripH)];
    strip.userInteractionEnabled = NO;
    for (NSUInteger i = 0; i < rects.count; i++) {
        CGRect r = rects[i].CGRectValue;
        UIView *clip = [[UIView alloc] initWithFrame:r];
        clip.tag = kMSBDStripTile + (NSInteger)i; clip.clipsToBounds = YES; clip.layer.cornerRadius = 6.0; clip.backgroundColor = [UIColor blackColor];
        if (i == now) { clip.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.9].CGColor; clip.layer.borderWidth = 2.0; }
        UIView *desk = [[UIView alloc] initWithFrame:b];
        fill(i, desk);
        desk.transform = CGAffineTransformMakeScale(r.size.width / b.size.width, r.size.height / b.size.height);
        desk.center = CGPointMake(r.size.width / 2.0, r.size.height / 2.0);
        [clip addSubview:desk]; [strip addSubview:clip];
        UILabel *dl = DMMSWLabel(DMMSWDeskName(i), 12.0, UIFontWeightMedium);
        dl.tag = kMSBDStripName + (NSInteger)i; dl.frame = CGRectMake(CGRectGetMinX(r) - 20, CGRectGetMaxY(r) + kMSBDMSWStripLabelTop, r.size.width + 40, kMSWStripLabelH);
        [strip addSubview:dl];
        if (!i) continue;   // (Desktop 1 stays)
        UIView *x = [[UIView alloc] initWithFrame:CGRectMake(CGRectGetMinX(r) - 9, CGRectGetMinY(r) - 9, 22, 22)];
        x.tag = kMSBDStripRemove + (NSInteger)i; x.backgroundColor = [UIColor colorWithWhite:0.25 alpha:0.95]; x.layer.cornerRadius = 11.0;
        x.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor; x.layer.borderWidth = 1.0; x.hidden = YES;
        UILabel *xl = DMMSWLabel(@"\u00D7", 16.0, UIFontWeightSemibold); xl.frame = x.bounds; [x addSubview:xl];
        [strip addSubview:x];
    }
    if (CGRectIsNull(*plus)) return strip;
    UIView *pv = [[UIView alloc] initWithFrame:*plus];
    pv.tag = kMSBDStripPlus; pv.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14]; pv.layer.cornerRadius = 6.0;
    pv.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.25].CGColor; pv.layer.borderWidth = 1.0;
    UILabel *pl = DMMSWLabel(@"+", plus->size.height * 0.45, UIFontWeightLight);
    pl.textColor = [UIColor colorWithWhite:1 alpha:0.6]; pl.frame = pv.bounds; [pv addSubview:pl];
    [strip addSubview:pv];
    return strip;
}
UIView *MSBExt15Portal(UIView *source) { UIView *p = DMMSWPortal(source); if (p) [gMSWPortals removeObjectIdenticalTo:p]; return p; }
void MSBExt15PortalLetGo(UIView *portal) { DMMSWPortalLetGo(portal); }
#endif
// A window's thumbnail made ready to show: its portal holder, its title under it (round corners for a full-screen app: its portal fills inner).
static CGRect DMMSWLabelFrame(DMMSWTile *t) { return CGRectMake(t.layoutRect.origin.x - 10, CGRectGetMaxY(t.layoutRect) + 6.0, t.layoutRect.size.width + 20, 18.0); }
static void DMMSWTileCorners(DMMSWTile *t, CGRect shownAt) {
    if (t.kind == DMMSWKindFullScreen && shownAt.size.width > 1) { t.inner.layer.cornerRadius = 10.0 * t.sourceRect.size.width / shownAt.size.width; t.inner.layer.masksToBounds = YES; }
}
static void DMMSWSetUpTile(DMMSWTile *t, CGRect b) {
    DMMSWTileCorners(t, t.layoutRect);
    t.frame = b; t.userInteractionEnabled = NO;
    [t addSubview:t.inner];
    t.label = DMMSWLabel(t.title, 13.0, UIFontWeightMedium);
    t.label.frame = DMMSWLabelFrame(t);
    [t addSubview:t.label];
}

static void DMMSWBuild(BOOL animated) {
    UIView *root = DMMSWBuildRoot();
    CGRect b = root.bounds;

    UIView *back = root.subviews.firstObject;

    // the strip: the desktops (the current one live, the others as they were left) and "+"
    UIView *strip = DMMSWBuildStrip(root, b);
    [root addSubview:strip];
    CGFloat stripH = gMSWStripH;

    // the windows
    gMSWTitleH = 26.0;
    gMSWArea = CGRectMake(40.0, stripH + 24.0, b.size.width - 80.0, b.size.height - stripH - 24.0 - 36.0);
    gMSWTiles = [DMMSWCollect(root) mutableCopy];
    DMMSWArrange(gMSWTiles, gMSWArea, gMSWTitleH);
    for (DMMSWTile *t in gMSWTiles) {
        DMMSWSetUpTile(t, b);
        [root addSubview:t];
    }
    gMSWHilite = [UIView new];
    gMSWHilite.userInteractionEnabled = NO; gMSWHilite.hidden = YES;
    gMSWHilite.layer.borderColor = [UIColor colorWithRed:0.25 green:0.55 blue:1.0 alpha:1.0].CGColor; gMSWHilite.layer.borderWidth = 3.0; gMSWHilite.layer.cornerRadius = 8.0;
    [root addSubview:gMSWHilite];

    if (!gMSWTarget) gMSWTarget = [DMMSWTarget new];
    [root addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:gMSWTarget action:@selector(tap:)]];
    [root addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:gMSWTarget action:@selector(hover:)]];
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:gMSWTarget action:@selector(hold:)];
    hold.minimumPressDuration = 0.5;
    hold.delegate = gMSWTarget;
    [root addGestureRecognizer:hold];
    // a window's thumbnail dragged onto another desktop (the drag section): a finger, or the pointer's click-and-drag (indirect pointer touches)
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:gMSWTarget action:@selector(pan:)];
    pan.maximumNumberOfTouches = 1;
    pan.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypeIndirect), @(UITouchTypeIndirectPointer), @(UITouchTypePencil)];
    pan.delegate = gMSWTarget;
    [root addGestureRecognizer:pan];
    // Swipe Up to Quit by trackpad: two fingers swiped up over a thumbnail, as in the App Switcher (scroll events only, never a touch). Continuous
    // scrolls only, a trackpad's or a Magic Mouse's swipe: a mouse wheel's notches (discrete) do nothing in the view, as before 1.8.6 (with every
    // scroll type a few notches down over a thumbnail quit its app)
    UIPanGestureRecognizer *scroll = [[UIPanGestureRecognizer alloc] initWithTarget:gMSWTarget action:@selector(scroll:)];
    scroll.allowedTouchTypes = @[];
    if ([scroll respondsToSelector:@selector(setAllowedScrollTypesMask:)]) scroll.allowedScrollTypesMask = UIScrollTypeMaskContinuous;
    scroll.delegate = gMSWTarget;
    [root addGestureRecognizer:scroll];
    gMSWScrollPanGR = scroll;
    gMSWAllX = NO;

    // in: the windows fly from where they are to their places, the strip comes down, the background fades in
    for (DMMSWTile *t in gMSWTiles) { DMMSWPlace(t.inner, t.sourceRect, animated ? t.sourceRect : t.layoutRect); t.label.alpha = animated ? 0 : 1; }
    if (!animated) return;
    back.alpha = 0; strip.transform = CGAffineTransformMakeTranslation(0, -stripH);
    if (MSBReduceMotion()) { strip.transform = CGAffineTransformIdentity; strip.alpha = 0; }
    MSBAnimate(0.36, 0, 0.88, UIViewAnimationOptionCurveEaseOut, ^{
        back.alpha = 1; strip.transform = CGAffineTransformIdentity; strip.alpha = 1;
        for (DMMSWTile *t in gMSWTiles) { DMMSWPlace(t.inner, t.sourceRect, t.layoutRect); t.label.alpha = 1; }
    }, nil);
}

// Lets every portal go and drops the content (the window stays).
static NSUInteger DMMSWDropContent(void) {
    DMMSWDropFinishNow();   // (a dropped window still on its way: it leaves the screen now, while its thumbnail's portal is still there for its picture)
    DMMSWDragReset();   // (a drag in the view goes with it: its thumbnail's portal is let go below)
    for (UIView *p in gMSWPortals) DMMSWPortalLetGo(p);
    NSUInteger n = gMSWPortals.count;
    gMSWPortals = nil;
    gMSWTiles = nil;
    gMSWHilite = nil;
    gMSWStrip = nil; gMSWStripPortals = nil; gMSWDeskClips = nil; gMSWDeskLabels = nil; gMSWPlusView = nil;
    for (UIGestureRecognizer *g in [gMSWRoot.gestureRecognizers copy]) [gMSWRoot removeGestureRecognizer:g];
    [gMSWRoot removeFromSuperview];
    gMSWRoot = nil;
    return n;
}
static void DMMSWTeardown(void) {
    DMMSWCutLetGo();
    NSUInteger n = DMMSWDropContent();
    DMMSWOpenShotDrop();   // (closed without a switch: the picture goes)
    if (!gMSWSlRoot) gMSWWindow.hidden = YES;
    gMSWOpen = NO; gMSWClosing = NO; gMSWTurnAt = 0;
    [gMSWQuitHere removeAllObjects];
    DMMSWFocus(NO);
    DMMenuKeyboardOrder();   // (a windowed app's keyboard goes back to its level)
    DMLog([NSString stringWithFormat:@"[macswitcher] closed: %lu portals let go%@", (unsigned long)n, DMMSWIsMain() ? @"" : [NSString stringWithFormat:@" (%@)", DMMSWM().key]]);
    DMMSWSessionEndSoon();
}
static BOOL DMMSWIsOpen(void) { return gMSWOpen; }

static CFTimeInterval gMSWGestureAt = 0;   // (a gesture just opened the view: SpringBoard's own switcher is still on its way back for a moment)
static BOOL DMMSWGestureGrace(void) { return CACurrentMediaTime() - gMSWGestureAt < 1.5; }

// ==== sessions on a display (1.8.7 commit 15; design section 7: one session at a time, on the display it was asked from) =========================
// A session: the view open or closing, a switch, a slide, a gesture followed, a drop landing. The model in use changes only while none runs: a request
// for another display's Mac Switcher then waits until it ends (logged; the tick takes it), and a step of the iPad's that reads its desktops (a launch's
// join, SpringBoard's own transitions, the tick, Spotlight, Command-Tab) runs on the iPad's model -- with another display's session running it is left
// to the engine's own way as with one desktop, and the tick records what it did afterwards (DMMSWForMain).
static BOOL DMMSWSessionIdle(void) { return !gMSWOpen && !gMSWClosing && !gMSWSwitching && !gMSWSlRoot && !gMSWTrack && !gMSWDropping && !gMSWDragTile && !gMSWDropFinish; }
// The model of a display's screen (nil or the iPad's: the iPad's), made the first time that display's Mac Switcher is asked for (make: its Desktop 1
// gets the next id; at most 8 other displays, the one used longest ago forgotten). nil: no model to have (a screen with no key, the engine not Stage Manager).
static DMMSWModel *DMMSWModelOfScreen(UIScreen *s, BOOL make) {
    DMMSWM();
    if (!s || s == [UIScreen mainScreen]) return gMSWMain;
    NSString *k = DMDispKeyOfScreen(s);
    if (!k.length) return nil;
    if (!gMSWModels) gMSWModels = [NSMutableDictionary dictionary];
    DMMSWModel *m = gMSWModels[k];
    if (m || !make) return m;
    m = MSWDispNewModel(k, MSWDispAllIds(gMSWMain, gMSWModels), &gMSWNextDesk, [[NSDate date] timeIntervalSince1970]);
    if (!m) return nil;
    gMSWModels[k] = m;
    for (NSString *gone in MSWDispTrim(gMSWModels, k, kMSWDispMaxDisplays, gMSWWinDesk)) DMLog([NSString stringWithFormat:@"[macswitcher] more than %lu other displays: %@'s desktops forgotten (used longest ago, plain ones first)", (unsigned long)kMSWDispMaxDisplays, gone]);
    DMLog([NSString stringWithFormat:@"[macswitcher] desktops for %@ made: Desktop 1 is %@", k, m->desks.firstObject]);
    DMMSWSave();
    return m;
}
// The model in use becomes m (only between sessions). Another display's needs its screen connected and its layer window; the iPad's layer window is
// hidden while it is not in use, and the other way round.
static BOOL DMMSWUse(DMMSWModel *m, NSString *why) {
    if (!m) return NO;
    if (m == DMMSWM()) { if (!m || m == gMSWMain) gMSWWindow = gMSWMainWindow; return YES; }
    if (!DMMSWSessionIdle()) { DMLog([NSString stringWithFormat:@"[macswitcher] %@: %@'s Mac Switcher is busy -- not now", why ?: @"?", DMMSWIsMain() ? @"the iPad" : DMMSWM().key]); return NO; }
    if (m != gMSWMain && !DMMSWScreenOf(m)) { DMLog([NSString stringWithFormat:@"[macswitcher] %@: %@ is not connected", why ?: @"?", m.key]); return NO; }
    if (gMSWWindow && !gMSWWindow.hidden) gMSWWindow.hidden = YES;
    gMSWModel = m;
    if (m == gMSWMain) gMSWWindow = gMSWMainWindow;
    else { m.lastSeen = [[NSDate date] timeIntervalSince1970]; gMSWWindow = nil; DMMSWLayer(); }
    return YES;
}
// The iPad's desktops for a step of the iPad's: YES with the iPad's model in use (made so when no session runs), NO while another display's runs.
static BOOL DMMSWForMain(void) { return DMMSWIsMain() || DMMSWUse(gMSWMain, @"a step of the iPad's"); }
// A session ended: the iPad's model in use again (a moment later, so the step that ended it finishes on its own model first).
static void DMMSWSessionEndSoon(void) {
    if (DMMSWIsMain()) return;
    DMMSWAsyncWith(nil, ^{ if (!DMMSWIsMain() && DMMSWSessionIdle()) DMMSWUse(gMSWMain, @"the session on another display ended"); });
}
// A session on another display ends at once (its display went, or the Mac Switcher went off): the view, the slide and the switch go -- a switch's
// later steps find their aim given up (DMMSWSMAbort) --, the iPad's model in use. Its desktops stay.
static void DMMSWTeardown(void);
static void DMMSWSMAbort(void);   // (MacSwitcherSM.h)
static void DMMSWEndOtherDisplay(NSString *why) {
    if (DMMSWIsMain()) return;
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: the Mac Switcher on %@ ends now", why, DMMSWM().key ?: @"another display"]);
    if (gMSWOpen) DMMSWTeardown();
    DMMSWSlDrop();
    if (gMSWSwitching) DMMSWSMAbort();
    gMSWSwitching = NO; gMSWTrack = 0;
    gMSWPendingSide = 0;   // (a second swipe made there on the way is not the iPad's: its next switch went one desktop too far, 691)
    DMMSWSave();   // (a window just dropped on another desktop: its own save comes a moment later, for the model in use then, and wrote nothing)
    if (gMSWWindow) gMSWWindow.hidden = YES;
    gMSWModel = gMSWMain; gMSWWindow = gMSWMainWindow;
}
// The Mac Switcher went off: the iPad's running switch ends at once, before its desktops become one (1.8.7.3, audit L81). The slide goes and its
// aim is given up -- the other engines' (gMSWSwGen; a left picture still on its way, gMSWSwRun) and Stage Manager's (DMMSWSMAbort) --, so its
// change, its wait and its reveal's end do nothing; what it was to do after it (its follow-up, a side request made on the way) goes with it; an
// app opened on the way opens now. Left running, its change read the desktop places it began with in the one desktop left: gMSWDesks[1] raised
// NSRangeException in DMMSWChangeDesktop (DMMSWSMAimChange with Stage Manager) and SpringBoard crashed.
static void DMMSWGiveUpSwitch(NSString *why) {
    if (gMSWSwitching) {
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ during a switch: the switch ends here", why]);
        DMMSWSlDrop();
        gMSWSwRun++; gMSWSwGen++;
        DMMSWSMAbort();
        gMSWSwOld = nil; gMSWSwDone = nil; gMSWSwRedirectable = gMSWSwRevealing = NO; DMMSWCutLetGo();
        gMSWSwitching = NO;
    }
    gMSWPendingSide = 0; gMSWSwQueued = 0;
    DMMSWRunPendingLaunch(why);
}
// Another display's layer window went with its display: a session on it ends at once (nothing of it can be seen or finished there).
static void DMMSWTVLayerGone(NSArray<UIWindow *> *gone) {
    if (!gMSWWindow || [gone indexOfObjectIdenticalTo:gMSWWindow] == NSNotFound || DMMSWIsMain()) return;
    DMMSWEndOtherDisplay(@"its display went");
}
// Forget This Display (Settings > Displays) and the registry's 9th: a display no longer remembered in the displays domain (no "<key>/info")
// and not connected loses its desktops here too (MSWDispForget). Only while the per-display settings keep the registry (their master switch on).
static void DMMSWForgetGone(void) {
    if (!gMSWModels.count || !gDMDispLayerOn) return;
    CFStringRef dom = CFSTR(MSBD_DISP_DOMAIN);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSArray *keys = CFBridgingRelease(CFPreferencesCopyKeyList(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if (![keys isKindOfClass:[NSArray class]]) return;
    NSSet *keySet = [NSSet setWithArray:keys];
    BOOL changed = NO;
    for (NSString *k in [gMSWModels.allKeys copy]) {
        if ([keySet containsObject:[k stringByAppendingString:@MSBD_DISP_INFO_SUFFIX]] || DMMSWScreenOf(gMSWModels[k]) || gMSWModels[k] == DMMSWM()) continue;
        NSArray *ids = MSWDispForget(gMSWModels, k, gMSWWinDesk, gMSWWinFrame, @[gMSWFullScreen ?: [NSMutableDictionary dictionary], gMSWFit ?: [NSMutableDictionary dictionary], gMSWLeftSize ?: [NSMutableDictionary dictionary]]);
        for (NSNumber *n in ids) { [gMSWShots removeObjectForKey:n]; [gMSWShotSet removeObjectForKey:n]; }
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ is no longer remembered: its %lu desktop(s) forgotten", k, (unsigned long)ids.count]);
        changed = YES;
    }
    if (changed) DMMSWSave();
}
static void DMMSWWatchDisplays(void) {
    static BOOL once = NO; static int token = 0;
    if (once) return;
    once = YES;
    notify_register_dispatch(MSBD_DISP_NOTIFY, &token, dispatch_get_main_queue(), ^(int t) { DMMSWForgetGone(); });
}
// The other display's desktop screen (SpringBoard's window scene there, with a display key), nil with the iPad alone (iPadOS drives one other display).
static UIScreen *DMMSWOtherScreen(void) {
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
            if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen && ((UIWindowScene *)sc).screen != [UIScreen mainScreen] && DMDispKeyOfScreen(((UIWindowScene *)sc).screen)) return ((UIWindowScene *)sc).screen;
    } @catch (NSException *e) {}
    return nil;
}
// 1.8.7 commit 16: the display the Mac Switcher's keys act on (Control-Up / Left / Right; MSWDisplays.h MSWDispKeysOnOther): a session's display; else the
// display of the scene with the keyboard focus (SpringBoard's keyboard focus controller's -externalSceneWithFocus, its window's card on which screen);
// else the display the pointer was on last (PointerRegion.h: its hovers on each display's system gestures window); else the iPad. Stage Manager only
// (another display has no desktops of its own otherwise). nil: the iPad. *why: which of them decided.
static UIScreen *DMMSWKeysScreen(NSString **why) {
    UIScreen *other = DMSMEngine() ? DMMSWOtherScreen() : nil;
    int session = DMMSWSessionIdle() ? -1 : (DMMSWIsMain() ? 0 : 1), focus = -1;
    NSString *fk = nil;
    if (other && session < 0) {
        id kfc = DMKeyboardFocusController();
        id focused = nil; NSString *ident = nil;
        @try { focused = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc, @"externalSceneWithFocus") : nil; ident = focused ? [focused valueForKey:@"identifier"] : nil; } @catch (id e) { focused = nil; }
        NSString *b = DMBundleOfSceneID(focused);
        fk = b.length && [ident isKindOfClass:[NSString class]] ? DMSMKeyMake(b, ident) : nil;
        UIView *card = fk ? DMSMCardFor(fk) : nil;
        if (!card && b.length) card = DMSMCardFor(b);   // (windows told apart by app: the app's)
        UIScreen *cs = card.window.screen;
        if (cs) focus = cs == [UIScreen mainScreen] ? 0 : 1;
    }
    BOOL onOther = MSWDispKeysOnOther(session, focus, DMPtrOtherDisplayAt(), gDMPtrAnyAt, other != nil);
    if (why) *why = !other ? @"the iPad alone" : session >= 0 ? @"the session's display" : focus >= 0 ? [NSString stringWithFormat:@"the keyboard focus (%@)", DMSMKeyText(fk) ?: @"?"]
                  : onOther ? @"the pointer was there last" : @"the iPad (no focus, the pointer last on the iPad)";
    if (session >= 0) return session == 1 ? DMMSWScreen() : nil;
    return onOther ? other : nil;
}
// A request for another display's view while a session runs: kept, and opened by the tick once none runs (one at a time, the last asked).
static DMMSWModel *gMSWPendingOpen; static NSString *gMSWPendingWhy; static CFTimeInterval gMSWPendingAt = 0;
static void DMMSWOpenNow(NSString *why);
// The Mac Switcher asked for on a display (nil: the iPad). Another display's needs the Stage Manager engine (the other engines' windows never reach
// it, tv-parity-audit row 30): with another engine, the iPad's opens.
static void DMMSWOpenOn(UIScreen *s, NSString *why) {
#if MSBD_EXT15
    if (DM_EXT15 && !DMMSWIsOpen() && MSBExt15MacSwitcherAsked(why)) return;   // (the iPadOS 15 desktop on an external display, with the pointer on it: its own overview)
#endif
    DMMSWM();
    if (s && s != [UIScreen mainScreen] && !DMSMEngine()) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ on another display: its desktops need the Stage Manager engine -- the iPad's opens", why]); s = nil; }
    DMMSWModel *m = gMSWOn ? DMMSWModelOfScreen(s, YES) : gMSWMain;
    if (!m) { DMLog([NSString stringWithFormat:@"[macswitcher] not opened (%@): that display has no key to keep desktops by", why]); return; }
    if (m != DMMSWM()) {
        if (!DMMSWSessionIdle()) {
            gMSWPendingOpen = m; gMSWPendingWhy = [why copy]; gMSWPendingAt = CACurrentMediaTime();
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ on %@: the Mac Switcher on %@ is still busy -- it opens there when that ends", why, m == gMSWMain ? @"the iPad" : m.key, DMMSWIsMain() ? @"the iPad" : DMMSWM().key]);
            return;
        }
        if (!DMMSWUse(m, why)) return;
    }
    if (m != gMSWMain) DM_FEATURE_MARK("msw-tv");
    DMMSWOpenNow(why);
}
static void DMMSWOpen(NSString *why) { DMMSWOpenOn(nil, why); }
// (245, 1.9.0, the 230 audits: where no picture can be asked without waiting (iPadOS 16-18: DMMSWAsyncPicturesOK), the view's picture of the
//  desktop under it is taken once the opening's spring has ended -- UIKit's waiting picture held SpringBoard's main thread before the view's first
//  frame (iPadOS 16, 17 and 18 iPads: the first opening frame came 95-400 ms after the key). Taken then without the view's window (DMMSWScreenWithoutView:
//  the portals leave their windows shown, the desktop under the view is as it was), never while a gesture, a drag, a drop or a slide runs (it would
//  hold their frames: asked again a moment later, a few times). Its one use there is a switch from the strip: one before the picture is in takes the
//  screen then, as when none is kept. The iPad's screen only: another display's keeps its picture from before the view shows. Debug
//  /tmp/msw-openshot-now = before. NO: the caller takes it now.)
static BOOL DMMSWOpenShotWithoutViewOK(void) {
    static int has = -1;
    if (has < 0) has = DMMSWHasMethod([UIScreen class], @"_snapshotExcludingWindows:withRect:", @"@@:@{CGRect={CGPoint=dd}{CGSize=dd}}");
    return has > 0;
}
// (245c, review 250 F-3 / F-5: nor while the screen turns -- seen by the tick (gMSWTurnAt) or not yet (DMMSWTurnedSinceBuilt): mid-turn the engine's
//  windows are not turned yet, the picture would keep them so, and UIKit's waiting picture then held SpringBoard while backboardd turned the scenes --,
//  while the trackpad's two-finger swipe carries a thumbnail (gMSWScrollTile), or while a menu of ours (DMMenusOfOursShown) or the Stage Manager
//  notice (DMMSWSMNoticeShown) is over the view: their windows are above the view's, so the picture without the view's window had them in it.)
static BOOL DMMSWSMNoticeShown(void);   // (MacSwitcherSM.h's notice, below)
static void DMMSWOpenShotTry(NSUInteger gen, NSInteger did, int left) {
    if (gen != gMSWOpenShotGen || !gMSWOpen || gMSWClosing || gMSWSwitching || gMSWOpenShot || DMMSWCurId() != did || gMSWOpenShotId != did) return;   // (a later opening, a drop of the picture, the view gone or going, another desktop)
    if (gMSWTrack || gMSWDragTile || gMSWDropping || gMSWDropFinish || gMSWSlRoot || gMSWScrollTile || gMSWTurnAt > 0 || DMMSWTurnedSinceBuilt() || DMMenusOfOursShown() || DMMSWSMNoticeShown()) {
        if (left > 0) DMMSWAfter(0.3, ^{ DMMSWOpenShotTry(gen, did, left - 1); });
        else DMLog(@"[macswitcher] the view's picture of the desktop under it: none (the view stayed busy) -- a switch from the strip takes the screen then");
        return;
    }
    CFTimeInterval t0 = CACurrentMediaTime();
    UIView *pic = DMMSWScreenWithoutView();
    if (pic) gMSWOpenShot = pic;
    DMLog([NSString stringWithFormat:@"[macswitcher] the view's picture of the desktop under it: %@ after the opening (%.1f ms, the waiting way)", pic ? @"in" : @"not drawn", (CACurrentMediaTime() - t0) * 1000.0]);
}
static BOOL DMMSWOpenShotLater(NSUInteger gen, NSInteger did) {
#if DEBUG
    if (DMTestFlag("/tmp/msw-openshot-now")) return NO;
#endif
    // (245c, review 250 F-4: iPadOS 16-18 only. On iPadOS 15 the picture without the view's window still has the view in it once it is shown --
    //  our window is drawn through SBRootSceneWindow, DMMSWSwitchRun --: where its picture without waiting is not asked there, the waiting one is
    //  taken now, before the view shows, as before 245.)
    if (!DMMSWIsMain() || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || !DMMSWOpenShotWithoutViewOK()) return NO;
    // (DMMSWBuild's opening: 0.36 s spring, 0.22 s with Reduce Motion, started after the view is built in this same turn -- its first frame came up
    //  to ~150 ms after this call on an iPadOS 16 iPad -- then a margin: one picture of five fell on the spring's last frame at +0.12 s, 14 Dec. A timer,
    //  not a block for the next turn: a block queued now kept the run loop from committing the opening before SpringBoard's own queued work)
    double settle = (MSBReduceMotion() ? kMSBRMDuration : 0.36) + 0.40;
    DMMSWAfter(settle, ^{ DMMSWOpenShotTry(gen, did, 6); });
    return YES;
}
// (245c, review 250 F-3: the screen turns while the view is open -- DMMSWTick. A picture of the desktop under the view taken before it, of
//  another shape than the screen now, can be of no more use (a switch from the strip takes one of the screen's shape only, DMMSWLeftPictureKept;
//  iPadOS 15's drag-away cut parts out of it, gMSWCutShot): it goes now, not with the view. A half turn keeps it (the same desktop, the same
//  shape). One still to come waits for the turn to settle, DMMSWOpenShotTry.)
static void DMMSWOpenShotTurned(void) {
    if (!gMSWOpenShot || CGSizeEqualToSize(gMSWOpenShot.bounds.size, DMMSWScreen().bounds.size)) return;
    DMLog(@"[macswitcher] the screen turned: the view's picture of the desktop under it is of the other shape -- let go");
    DMMSWOpenShotDrop();
}
// (245b, 1.9.0, the 230 audits: the opening view goes to the render server at once, as the close's spring does (DMMSWClose). Left to the run
//  loop, its commit came after the work SpringBoard had queued for the same moment -- the keyboard focus, the menus --: the opening's first frame
//  then waited 55-70 ms after the view was built on an iPadOS 16 iPad (committed 55-98 ms after the key, the view built in 11-18 ms) and
//  100-1000 ms on an iPadOS 17 iPad in 4 openings of 10; flushed, it is committed 12-27 ms after the key. Debug
//  /tmp/msw-open-atcommit = before.)
static void DMMSWOpenFlush(void) {
    if (DMTestFlag("/tmp/msw-open-atcommit")) return;
    [CATransaction flush];
}
static void DMMSWOpenNow(NSString *why) {
    DM_FEATURE_MARK("mac-switcher");
    if (!gMSWOn) { DMLog([NSString stringWithFormat:@"[macswitcher] not opened (%@): switched off", why]); return; }
    if (DMMSWIsOpen()) { if (!gMSWClosing) DMMSWClose(nil, YES); return; }   // (opened again while open: it closes, like the Mission Control key)
    if (DMGARefuses([NSString stringWithFormat:@"the Mac Switcher (%@)", why])) return;   // (Guided Access keeps the iPad in one app: no other desktop, no other window -- 1.3.7, audit M-7)
    if ((DMSwitcherVisible() && !DMMSWGestureGrace()) || DMCoverSheetShown() || gMSWSwitching || gMSWTrack >= 2) { DMLog(@"[macswitcher] not opened: the App Switcher or the Lock Screen is up, or a desktop is sliding in"); return; }
    UIWindow *w = DMMSWLayer();
    if (!w) return;
    DMMSWDropProtectedPictures();
    // (1.8.8.1: a name or a sticky note being typed ends first, its typing kept: the view's layer is above the typing window, its keyboard would be under it)
    DMDesktopTypingEnd(@"the Mac Switcher opens");
    // (1.8.8.2 B71: every menu of ours goes as the view opens, as Mission Control closes an open menu on a Mac: a menu, panel or question, and the
    //  Downloads stack's panel. Before, nothing closed them: opened by keys or the Home button, the view came under the menu, which stayed open after
    //  it. One that was open is still fading in a picture of the screen taken now: the view keeps none then, as with the strip, below)
    BOOL menuOut = DMCloseMenusForSwitcher(@"the Mac Switcher");
    // (a strip a swipe brought out goes first: the view shows the desktops' windows, StatusBar.x. No picture of the desktop is kept from a moment the
    //  strip was out, the gesture's start included: it would show the strip and the stage pushed aside for it, review 1.8.4.4 L7. A switch from the
    //  view takes the screen under the view then, as when no picture is kept)
    BOOL stripOut = DMSMStripPresentationEnd(@"the Mac Switcher opens");
    // (the desktop under the view, as a picture: the left desktop's for a switch from the strip -- the one from the start of the gesture that
    //  opens the view when there is one, as SpringBoard's card moved after it; else the screen now, before the view is drawn: a cheap picture)
    //  F5: the screen picture is asked for without waiting (DMMSWScreenPictureAsync, our window left out) -- UIKit's waiting one once held
    //  SpringBoard 3.7 s when the view opened during an app's cold launch; the view opens at once and the picture is there long before a tap in
    //  the strip can use it (else that switch takes the screen without the view, DMMSWLeftPicture)
    // (only for the gesture's own opening: a keyboard, Home double press or accessibility opening within 2 s of a gesture took that gesture's start
    //  picture -- the screen before the gesture --, and since K-1 that picture exists with one desktop too; 1.4.1 logic test L-4. Debug
    //  /tmp/msw-liftany = before.)
    BOOL byGesture = DMMSWGestureGrace() || DMTestFlag("/tmp/msw-liftany");
    BOOL liftable = byGesture && gMSWLiftPic && gMSWLiftPicId == DMMSWCurId() && (CACurrentMediaTime() - gMSWLiftPicAt < 2.0 || (DMMSWGestureGrace() && gMSWLiftPicGen == gMSWTrackPicGen));
    // (1.8.8.2 B71 review: nor the gesture's start picture when a menu of ours was on the screen at that start: it is in that picture, closed since
    //  or not. The tick closes it for iPadOS's App Switcher, which comes up during the hold on iPadOS 15, and the stack's own watch the panel. The
    //  screen now is SpringBoard's return from the hold there (K-1): none then either)
    BOOL liftMenu = liftable && gMSWLiftPicMenu;
    BOOL noPicture = stripOut || menuOut || liftMenu;   // (1.8.8.2 B71: as with the strip, none from the moment a menu of ours was open: it fades in that picture)
    BOOL lift = !noPicture && liftable;
    DMMSWOpenShotDrop();
    gMSWOpenShotId = DMMSWCurId();
    // (opened by the hold: the picture from the gesture's start, taken before SpringBoard moved anything (DMMSWTrackBegin / DMMSWStartPicture) --
    //  the screen now is SpringBoard's own return from the hold still on screen (the Home Screen zoomed, K-1). It belongs to the gesture that opened
    //  the view whatever its age: a hold may last more than 2 s.)
#if DEBUG
    if (DMMSWGestureGrace()) DMLog([NSString stringWithFormat:@"[macswitcher] opened by the hold: the desktop's picture %@", lift ? @"from the gesture's start" : (stripOut ? @"none, the strip was out" : menuOut ? @"none, a menu of ours was open" : liftMenu ? @"none, a menu of ours was open at its start" : @"none from its start: the screen now")]);
#endif
    if (lift) gMSWOpenShot = gMSWLiftPic;
    else if (!noPicture) {
        NSUInteger gen = gMSWOpenShotGen;
        NSInteger did = DMMSWCurId();
        BOOL asked = DMMSWAsyncScreenOn() && DMMSWIsMain() && DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
            BOOL use = pic && gen == gMSWOpenShotGen && gMSWOpen && DMMSWCurId() == did;
            if (use) gMSWOpenShot = pic;
            DMLog([NSString stringWithFormat:@"[macswitcher] the view's picture of the desktop under it: %@ after %.1f ms (asked without waiting)", !pic ? @"not drawn" : use ? @"in" : @"no longer needed", ms]);
        });
        if (!asked && !DMMSWOpenShotLater(gen, did)) {   // (another display: its screen the waiting way -- the picture without waiting is read for the iPad's screen only)
            // (without our window: the screen's picture is drawn at the commit, after the window below is shown and the view built in it -- the
            //  TV's Desktop 1 kept the Mac Switcher itself as its thumbnail at "+", iPad 2 over AirPlay d27)
            DMMSWSpanBegin();
            gMSWOpenShot = DMMSWScreenWithoutView();   // (none: none kept -- a plain picture would have the view in it)
            DMMSWSpanEnd(@"the view's open picture (the screen now)");
        }
    }
    gMSWLiftPic = nil;
    w.userInteractionEnabled = YES;
    w.hidden = NO;
    [w layoutIfNeeded];
    gMSWOpen = YES;
    DMMSWFocus(YES);
    DMMenuKeyboardOrder();   // (a windowed app's keyboard steps under the view, as under a menu)
    DMMSWBuild(YES);
    DMMSWOpenFlush();
    DMLog([NSString stringWithFormat:@"[macswitcher] open (%@): %lu windows, %lu portals, root %@", why, (unsigned long)gMSWTiles.count, (unsigned long)gMSWPortals.count, NSStringFromCGSize(gMSWBuiltSize)]);
}
// Brings the picked window forward (as a click on it would).
static void DMMSWBringForward(DMMSWTile *t) {
    switch (t.kind) {
        case DMMSWKindNative: {
            DMNativeWindow *w = t.native;
            if (w && [gNativeWindows containsObject:w]) [w show];
            break;
        }
        case DMMSWKindStage:
        case DMMSWKindFullScreen:
            if (gNativeActive) DMNativeSetActive(nil);   // (an app's window comes forward: the native windows step back)
            if (!t.bundle.length) break;
            // A pick is what a Dock tap on that app does, on every engine (KT, 1.5.2: "do what aligns with our functions"):
            //  - Stage Manager: in front of its stage, a full-screen window card too (DMSMBringToFront: DMSMAddToStage's step for an app already in
            //    the stage);
            //  - a window: what opening the app does, that engine's own raise, over a full-screen app too (DMSurfaceWindowForApp: DMWindowedLaunch's
            //    first step);
            //  - the full-screen app with windows over it: in front of them, the windows behind it (DMBringFullScreenAppForward: the icon tap's step).
            // The pick used DMRaiseStageForBundle, a TAP's follow-up (a tap inside a window, or on the part of the full-screen app showing around the
            // windows): Zetsu raises a window on its own tap and MilkyWay has no Aerial raise, so a picked window stayed where it was (M1 7 Oct); on
            // Aerial a picked window stayed behind a full-screen app in front (M1 15.6.1, 26 Oct); and a picked full-screen app only took the menu
            // bar, the windows staying over it, on every engine but Stage Manager (26 Oct, item 12). The tap's follow-up is left for a pick with
            // nothing to bring (that app already in front: its menu bar).
            if (DMSMEngine()) DMSMBringToFront(t.bundle);
            else if (t.kind == DMMSWKindStage && DMActiveEngine() != DMEngineNone && DMSurfaceWindowForApp(t.bundle)) {}
            else if (t.kind == DMMSWKindFullScreen && DMBringFullScreenAppForward(t.bundle)) DM_FEATURE_MARK("mac-switcher-pick-full-screen-forward");
            else DMRaiseStageForBundle(t.bundle);
            break;
    }
    DMLog([NSString stringWithFormat:@"[macswitcher] picked %@ (%@)", t.title, t.kind == DMMSWKindNative ? @"native window" : t.kind == DMMSWKindStage ? @"window" : @"full-screen app"]);
}
static void DMMSWClose(DMMSWTile *pick, BOOL animated) {
    if (!DMMSWIsOpen() || gMSWClosing) return;
    DMMSWDragAbort();   // (closed mid-drag -- Esc, Home, the App Switcher --: the window goes back among the others and closes with them)
    gMSWClosing = YES;
    if (!animated || !gMSWRoot || gMSWTurnAt > 0) { if (pick) DMMSWBringForward(pick); gMSWHilite.hidden = YES; DMMSWTeardown(); return; }
    // (245, 1.9.0, the 230 audits: the close's spring goes to the render server FIRST and the pick's bring-forward runs after it. The pick is
    //  SpringBoard's own work (its app-to-app transaction, the Stage Manager request): ~150 ms of the main thread on an iPadOS 18 iPad Pro, ~220 ms on an iPadOS 16 iPad,
    //  ~300 ms on an iPadOS 17 iPad with Stage Manager, and it ran before the spring was even made: the view stood still that long (iPadOS 16: no frame for 221 ms;
    //  17 -> 57 fps now). Committed first, the spring moves at the tap while SpringBoard works, the window comes forward under it as it fades. Its cost
    //  seen on the iPadOS 17 iPad (A10X, 120 Hz): SpringBoard's commit of that switch lands mid-close, one 55-67 ms frame (245 report, F1b open). Debug
    //  /tmp/msw-pick-first = before.)
    // (245c, 1.9.0, review 250 F-1: the pick runs in this same turn, right after the flush -- the spring is on the render server already and moves
    //  while SpringBoard works. 245 queued it for the next turn, and whatever came in between ran first: another display's end, the switch going
    //  off, the screen going off, Guided Access, a quit, an engine change, another app brought forward by the user -- the older pick then came after
    //  them (on the iPad's screen for a display that had gone, an app the user had left in front again). In this turn nothing comes in between: the
    //  order of every event stays as before 245. Debug /tmp/msw-pick-async = 245's next turn.)
    BOOL pickFirst = NO, pickNextTurn = NO;
#if DEBUG
    pickFirst = DMTestFlag("/tmp/msw-pick-first");
    pickNextTurn = DMTestFlag("/tmp/msw-pick-async");
#endif
    if (pick && pickFirst) DMMSWBringForward(pick);
    gMSWHilite.hidden = YES;
    if (pick) [gMSWRoot bringSubviewToFront:pick];
    UIView *root = gMSWRoot;
    // (308, KT's iPadOS 18.5 recording 17 Dec: the desktops' thumbnails stayed as fading squares over the desktop after it was back. Everything faded in
    //  place together, and the background is the desktop's own picture: at a third of its opacity the desktop under it already reads as back,
    //  while the thumbnails at the same third still show over it -- 130-200 ms of squares at the top (the lab's 120 fps recording, iPadOS 18.5, 17 Dec).
    //  The strip now goes back up as it came down (DMMSWBuild: from -its height), as the Spaces bar does on a Mac, so it has left the top of the
    //  screen by the time the desktop shows. With Reduce Motion it fades only, as it came in. Debug /tmp/msw-close-old = before.)
    UIView *strip = gMSWStrip;
    CGFloat stripUp = strip && strip.superview == root && !MSBReduceMotion() && !DMTestFlag("/tmp/msw-close-old") ? gMSWStripH : 0;
    MSBAnimate(0.3, 0, 0.92, UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState, ^{
        for (UIView *v in root.subviews) if (![v isKindOfClass:[DMMSWTile class]]) v.alpha = 0;
        if (stripUp > 0) strip.transform = CGAffineTransformMakeTranslation(0, -stripUp);
        for (DMMSWTile *t in gMSWTiles) { DMMSWPlace(t.inner, t.sourceRect, t.sourceRect); t.label.alpha = 0; }
    }, ^(BOOL f) { if (gMSWRoot == root) DMMSWTeardown(); });
    if (pick && !pickFirst) {
        [CATransaction flush];   // (the spring to the render server now, before SpringBoard's work for the pick holds the main thread)
        if (pickNextTurn) DMMSWAsync(^{ DMMSWBringForward(pick); });
        else DMMSWBringForward(pick);
    }
}
static DMMSWTile *DMMSWTileAt(CGPoint p) {
    for (DMMSWTile *t in [gMSWTiles reverseObjectEnumerator]) if (CGRectContainsPoint(CGRectInset(t.layoutRect, -4, -4), p)) return t;
    return nil;
}
static void DMMSWPlusTapped(void) {
    DMLog(@"[macswitcher] \"+\" tapped");
    DMMSWAddDesktop();
}
static NSInteger DMMSWDeskAt(CGPoint p) {
    for (NSUInteger i = 0; i < gMSWDeskRects.count; i++) if (CGRectContainsPoint(CGRectInset([gMSWDeskRects[i] CGRectValue], -6, -6), p)) return (NSInteger)i;
    return -1;
}
static NSInteger DMMSWXAt(CGPoint p) {   // a shown remove button under p
    for (NSUInteger i = 0; i < gMSWXViews.count; i++) {
        UIView *x = gMSWXViews[i];
        if ([x isKindOfClass:[UIView class]] && !x.hidden && CGRectContainsPoint(CGRectInset(x.frame, -8, -8), p)) return (NSInteger)i;
    }
    return -1;
}
static void DMMSWShowX(NSInteger only) {   // only: that desktop's (-1 none), or all with gMSWAllX
    for (NSUInteger i = 0; i < gMSWXViews.count; i++) { UIView *x = gMSWXViews[i]; if ([x isKindOfClass:[UIView class]]) x.hidden = !(gMSWAllX || (NSInteger)i == only); }
}
static void DMMSWRebuildOpen(void) {   // (the open view laid out again in place: a desktop was removed)
    if (!gMSWOpen || gMSWClosing) return;
    DMMSWDropContent();
    DMMSWBuild(NO);
}
static void DMMSWTapped(UITapGestureRecognizer *g) {
    if (gMSWClosing || gMSWSwitching || gMSWDragTile || gMSWDropping || g.state != UIGestureRecognizerStateEnded) return;   // (another finger's tap while a window is dragged: nothing)
    CGPoint p = [g locationInView:gMSWRoot];
    NSInteger xi = DMMSWXAt(p);
    if (xi > 0) { DMLog([NSString stringWithFormat:@"[macswitcher] remove button of %@ tapped", DMMSWDeskName(xi)]); DMMSWRemoveDesktop((NSUInteger)xi); return; }
    if (!CGRectIsNull(gMSWPlusRect) && CGRectContainsPoint(gMSWPlusRect, p)) { DMMSWPlusTapped(); return; }
    NSInteger di = DMMSWDeskAt(p);
    if (di >= 0 && (NSUInteger)di != gMSWCur && DMMSWMulti()) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ tapped: switching", DMMSWDeskName(di)]); DMMSWSwitchTo((NSUInteger)di, @"strip", nil); return; }
    DMMSWTile *t = DMMSWTileAt(p);
    if (t) { DMMSWClose(t, YES); return; }
    DMLog(di >= 0 ? @"[macswitcher] the current desktop tapped: closed" : @"[macswitcher] a tap on empty space: closed");
    DMMSWClose(nil, YES);
}
static void DMMSWHover(UIHoverGestureRecognizer *g) {
    if (gMSWClosing || !gMSWHilite || gMSWDragTile) return;   // (a window being dragged has its own highlight: the desktop it would go to)
    CGPoint p = [g locationInView:gMSWRoot];
    BOOL gone = g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled;
    DMMSWTile *t = gone ? nil : DMMSWTileAt(p);
    NSInteger di = gone ? -1 : DMMSWDeskAt(p);
    if (di < 0 && !gone) { NSInteger xi = DMMSWXAt(p); if (xi > 0) di = xi; }   // (on its remove button, which reaches outside the tile)
    DMMSWShowX(di);
    CGRect r = t ? t.layoutRect : (di >= 0 ? [gMSWDeskRects[di] CGRectValue] : CGRectNull);
    gMSWHilite.hidden = CGRectIsNull(r);
    if (!CGRectIsNull(r)) { gMSWHilite.frame = CGRectInset(r, -4, -4); [gMSWRoot bringSubviewToFront:gMSWHilite]; }
}
static void DMMSWHold(UILongPressGestureRecognizer *g) {
    if (g.state != UIGestureRecognizerStateBegan || gMSWClosing) return;
    if (DMMSWDeskAt([g locationInView:gMSWRoot]) < 0) return;
    gMSWAllX = YES;
    DMMSWShowX(-1);
    DMLog(@"[macswitcher] a desktop held: the remove buttons show");
}

// ==== a window dragged onto another desktop (as in Mission Control on a Mac) ====
// Press on a window's thumbnail and move: it lifts and follows the finger or the pointer (the other thumbnails stay); near the strip it gets
// small, as on a Mac, so it fits on a desktop there. Over another desktop that desktop is highlighted; let go there and the window goes to that
// desktop -- it leaves this view (the others close up), lands where it is in that desktop's picture in the strip, and the current desktop stays
// current (no slide). Over "+" or the empty end of the strip: a new desktop holding that window. Anywhere else (its own desktop too) it goes back
// to its place. A tap still picks a window: the drag begins only once the finger or pointer has moved past UIKit's pan threshold (~10 points), so
// a tap that wobbles a little is still a tap; a finger held on a window may still drag it (the remove buttons' hold is the strip's only).
// The move is engine-neutral (records, Fit to Window per desktop, pictures: DMMSWMoveRecords / DMMSWMoveFinish). Aerial, Zetsu, MilkyWay4 / no engine take the window off the screen
// as a switch does (DMMSWApply: hidden, its app in the background, keyboard focus held off). Stage Manager moves it out of the desktop's stage
// (MacSwitcherSM.h DMMSWSMMoveRecord / DMMSWSMMoveFinish); a desktop there holds as many windows as a stage can (DMSMWindowCap(): 7 on 16.7.7), and
// a full desktop does what MacSwitcherSM.h DMMSWSMAtCap says -- today it refuses the drop with a short shake (macOS has no limit to imitate; "no
// room" changes nothing). A full-screen app can be dragged too: it becomes that desktop's full-screen app -- opened full screen
// when that desktop comes, as a full-screen app left on a desktop is -- and this desktop shows what is behind it (its windows, or the Home
// Screen) once the view closes; a desktop that keeps a full-screen app already refuses another (one per desktop). Zetsu and MilkyWay4 move it as
// Aerial does (their windows are away the same way: hidden, the app in the background, keyboard focus held off).
static NSUInteger gMSWDragIndex = 0;     // the dragged thumbnail's place in gMSWTiles (it goes back there)
static CGPoint gMSWDragGrab;             // where it was taken, as a part of the thumbnail (0..1 each way): kept under the finger
static CGPoint gMSWDragAt;               // the finger / pointer now (root coordinates)
static CGFloat gMSWDragSize = 1.0;       // its size, a part of its thumbnail's (lifted 1.04, small near the strip), eased each frame
static CGFloat gMSWDragLift = 0;         // 0..1: its shadow, eased in
static CGRect gMSWDragRect;              // where it is drawn now
static NSInteger gMSWDragTarget = -2;    // the target highlighted now (kMSWDropNone: none)
static NSInteger gMSWDragUnder = -2;     // what is under the finger now (a target it may be refused by: asked again only when this changes -- with
                                         //  Stage Manager the full-desktop check reads its stages, not for every movement)
static CFTimeInterval gMSWDragFrameAt = 0;
static CADisplayLink *gMSWDragLink;
static UIView *gMSWDragShadow;           // its shadow while lifted
static UIView *gMSWDropHilite;           // the highlight on the desktop (or "+") it would go to

static BOOL DMMSWDragAllowed(DMMSWTile *t) {
    if (!t || !gMSWOn || !gMSWOpen || gMSWClosing || gMSWSwitching || gMSWDropping || gMSWDragTile || gMSWTurnAt > 0 || !gMSWRoot || gMSWTrack >= 2) return NO;
    if (!DMMSWDesktopsHere()) return NO;
    return t.kind == DMMSWKindNative ? t.native != nil : t.bundle.length > 0;
}
static BOOL DMMSWDragMayBegin(UIPanGestureRecognizer *g) {
    if (!gMSWRoot) return NO;
    CGPoint p = [g locationInView:gMSWRoot], tr = [g translationInView:gMSWRoot];   // (where the finger went down: the pan reports past its threshold)
    return DMMSWDragAllowed(DMMSWTileAt(CGPointMake(p.x - tr.x, p.y - tr.y)));
}
static BOOL DMMSWHoldMayBegin(UILongPressGestureRecognizer *g) {
    return gMSWRoot && !gMSWDragTile && !gMSWDropping && DMMSWDeskAt([g locationInView:gMSWRoot]) >= 0;
}
// What a window let go at p goes to: a desktop's place (its tile, 6 pt round it, and its name under it: MSWFlick.h MSBDMSWDropOnDesk -- 1.8.6,
// a slow drag let go on the name went back to its place), kMSWDropNew ("+", or the strip's empty end right of the last desktop), or kMSWDropNone.
static NSInteger DMMSWDropTargetAt(CGPoint p) {
    if (!gMSWDeskRects.count || p.y > gMSWStripH + 4.0) return kMSWDropNone;
    for (NSUInteger i = 0; i < gMSWDeskRects.count; i++) {
        CGRect r = [gMSWDeskRects[i] CGRectValue];
        if (MSBDMSWDropOnDesk(p.x, p.y, CGRectGetMinX(r), CGRectGetMinY(r), CGRectGetMaxX(r), CGRectGetMaxY(r))) return (NSInteger)i;
    }
    if (CGRectIsNull(gMSWPlusRect)) return kMSWDropNone;
    return p.x > CGRectGetMaxX([gMSWDeskRects.lastObject CGRectValue]) + 6.0 ? kMSWDropNew : kMSWDropNone;
}
// Why the window can't go to that target: nil = it can; @"" = no target there (it goes back to its place); a reason = refused (a short shake).
static NSString *DMMSWDropRefusal(DMMSWTile *t, NSInteger target) {
    if (!t || target == kMSWDropNone) return @"";
    if (target == kMSWDropNew) return gMSWDesks.count >= kMSWMaxDesks ? @"there are the most desktops already" : nil;
    if (target < 0 || target >= (NSInteger)gMSWDesks.count || target == (NSInteger)gMSWCur) return @"";
    NSInteger did = gMSWDesks[target].integerValue;
    if (DMSMEngine()) return t.kind != DMMSWKindNative && DMMSWSMDropRefused(did) ? [NSString stringWithFormat:@"%@ holds %lu windows already (Stage Manager's most)", DMMSWDeskName(target), (unsigned long)DMSMWindowCap()] : nil;   // (full: MacSwitcherSM.h DMMSWSMAtCap)
    if (t.kind == DMMSWKindFullScreen && gMSWFullScreen[[@(did) stringValue]]) return [NSString stringWithFormat:@"%@ keeps a full-screen app already", DMMSWDeskName(target)];
    return nil;
}
// The highlight on the target (the hover highlight's blue), or none; "+" lights up too.
static void DMMSWDropHighlight(NSInteger target) {
    if (!gMSWRoot) return;
    CGRect r = target >= 0 && target < (NSInteger)gMSWDeskRects.count ? [gMSWDeskRects[target] CGRectValue] : (target == kMSWDropNew ? gMSWPlusRect : CGRectNull);
    BOOL show = !CGRectIsNull(r);
    if (!gMSWDropHilite) {
        UIView *nh = [UIView new];
        nh.userInteractionEnabled = NO; nh.alpha = 0;
        nh.layer.borderColor = [UIColor colorWithRed:0.25 green:0.55 blue:1.0 alpha:1.0].CGColor; nh.layer.borderWidth = 3.0; nh.layer.cornerRadius = 9.0;
        nh.backgroundColor = [UIColor colorWithRed:0.25 green:0.55 blue:1.0 alpha:0.18];
        gMSWDropHilite = nh;
    }
    UIView *h = gMSWDropHilite;
    if (gMSWDragTile.superview == gMSWRoot) [gMSWRoot insertSubview:h belowSubview:gMSWDragTile];   // (over the strip, under the window)
    else if (h.superview != gMSWRoot) [gMSWRoot addSubview:h];
    if (show && h.alpha < 0.01) h.frame = CGRectInset(r, -5, -5);
    UIView *plus = gMSWPlusView;
    [UIView animateWithDuration:0.14 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{
        if (show) h.frame = CGRectInset(r, -5, -5);
        h.alpha = show ? 1 : 0;
        plus.backgroundColor = [UIColor colorWithWhite:1 alpha:target == kMSWDropNew ? 0.32 : 0.14];
    } completion:nil];
}
// One frame of the drag: the thumbnail where the finger is (the place it was taken at stays under it), its size eased toward what it should be
// there -- lifted a little; in reach of the strip small enough to sit on one of its desktops, as a Mac shrinks a window dragged to its Spaces.
static void DMMSWDragFrame(void) {
    DMMSWTile *t = gMSWDragTile;
    if (!t || !gMSWRoot) return;
    CFTimeInterval now = CACurrentMediaTime();
    double dt = gMSWDragFrameAt > 0 ? MIN(0.05, MAX(0.0, now - gMSWDragFrameAt)) : 1.0 / 120.0;
    gMSWDragFrameAt = now;
    CGRect home = t.layoutRect;
    CGFloat thumbW = gMSWDeskRects.count ? [gMSWDeskRects.firstObject CGRectValue].size.width : 120.0;
    CGFloat small = MIN(1.04, thumbW * 0.62 / MAX(1.0, home.size.width));
    CGFloat reach = gMSWArea.origin.y + 70.0, top = gMSWStripH * 0.5;
    CGFloat near = MAX(0.0, MIN(1.0, (reach - gMSWDragAt.y) / MAX(1.0, reach - top)));
    near = near * near * (3.0 - 2.0 * near);
    CGFloat want = 1.04 + (small - 1.04) * near, k = 1.0 - exp(-dt / 0.05);
    gMSWDragSize += (want - gMSWDragSize) * k;
    gMSWDragLift += (1.0 - gMSWDragLift) * k;
    CGSize sz = CGSizeMake(home.size.width * gMSWDragSize, home.size.height * gMSWDragSize);
    CGRect r = CGRectMake(gMSWDragAt.x - gMSWDragGrab.x * sz.width, gMSWDragAt.y - gMSWDragGrab.y * sz.height, sz.width, sz.height);
    gMSWDragRect = r;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    DMMSWPlace(t.inner, t.sourceRect, r);
    DMMSWTileCorners(t, r);
    UIView *sh = gMSWDragShadow;
    if (sh) {
        sh.frame = r;
        sh.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:sh.bounds cornerRadius:MIN(10.0, r.size.width * 0.03)].CGPath;
        sh.layer.shadowOpacity = 0.45 * gMSWDragLift;
    }
    [CATransaction commit];
}
static void DMMSWDragTargetUpdate(void) {
    NSInteger target = DMMSWDropTargetAt(gMSWDragAt);
    if (target == gMSWDragUnder) return;
    gMSWDragUnder = target;
    if (DMMSWDropRefusal(gMSWDragTile, target)) target = kMSWDropNone;   // (only a desktop it can go to lights up)
    if (target == gMSWDragTarget) return;
    gMSWDragTarget = target;
    DMMSWDropHighlight(target);
}
static void DMMSWDragStart(DMMSWTile *t, CGPoint start, CGPoint now) {
    NSUInteger i = [gMSWTiles indexOfObjectIdenticalTo:t];
    if (i == NSNotFound) return;
    gMSWDragIndex = i;
    [gMSWTiles removeObjectAtIndex:i];
    gMSWDragTile = t;
    CGRect home = t.layoutRect;
    gMSWDragGrab = CGPointMake(MAX(0.0, MIN(1.0, (start.x - home.origin.x) / MAX(1.0, home.size.width))), MAX(0.0, MIN(1.0, (start.y - home.origin.y) / MAX(1.0, home.size.height))));
    gMSWDragAt = now; gMSWDragSize = 1.0; gMSWDragLift = 0; gMSWDragRect = home; gMSWDragTarget = kMSWDropNone; gMSWDragUnder = kMSWDropNone; gMSWDragFrameAt = 0;
    [gMSWRoot bringSubviewToFront:t];
    gMSWHilite.hidden = YES;
    if (!gMSWAllX) DMMSWShowX(-1);
    UIView *sh = [[UIView alloc] initWithFrame:home];   // (its shadow: a lifted window)
    sh.userInteractionEnabled = NO;
    sh.layer.shadowColor = [UIColor blackColor].CGColor; sh.layer.shadowOffset = CGSizeMake(0, 10); sh.layer.shadowRadius = 18.0; sh.layer.shadowOpacity = 0;
    [t insertSubview:sh belowSubview:t.inner];
    gMSWDragShadow = sh;
    UILabel *label = t.label;
    [UIView animateWithDuration:0.15 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{ label.alpha = 0; } completion:nil];
    [gMSWDragLink invalidate];
    gMSWDragLink = [CADisplayLink displayLinkWithTarget:gMSWTarget selector:@selector(dragFrame:)];
    gMSWDragLink.preferredFrameRateRange = CAFrameRateRangeMake(kMSBDLinkMinHz, 120, 120);   // (80-120 Hz while a thumbnail is dragged, 1.8.9.7 MotionFeel.h)
    [gMSWDragLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMMSWDragFrame();
    DMLog([NSString stringWithFormat:@"[macswitcher] dragging %@ (%@, by %@)", t.title, t.kind == DMMSWKindNative ? @"native window" : t.kind == DMMSWKindStage ? @"window" : @"full-screen app",
        gMSWDragPointer ? @"the pointer" : gMSWDragTouchType == UITouchTypeDirect ? @"a finger" : [NSString stringWithFormat:@"touch type %ld", (long)gMSWDragTouchType]]);
}
// Back to its place among the others (let go over no desktop, its own desktop, or refused).
static void DMMSWDragHome(void) {
    DMMSWTile *t = gMSWDragTile;
    if (!t) return;
    gMSWDragTile = nil;
    [gMSWDragLink invalidate]; gMSWDragLink = nil;
    if (gMSWTiles) [gMSWTiles insertObject:t atIndex:MIN(gMSWDragIndex, gMSWTiles.count)];
    UIView *sh = gMSWDragShadow; gMSWDragShadow = nil;
    CGRect home = t.layoutRect;
    DMMSWTileCorners(t, home);
    MSBAnimate(0.34, 0, 0.84, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
        DMMSWPlace(t.inner, t.sourceRect, home);
        sh.frame = home; sh.alpha = 0;
        t.label.alpha = 1;
    }, ^(BOOL f) { [sh removeFromSuperview]; });
}
// The view closes (or is laid out again) mid-drag: the window is put back among the others at once, without a drop.
static void DMMSWDragAbort(void) {
    DMMSWTile *t = gMSWDragTile;
    if (!t) return;
    gMSWDragTile = nil;
    [gMSWDragLink invalidate]; gMSWDragLink = nil;
    [gMSWDragShadow removeFromSuperview]; gMSWDragShadow = nil;
    gMSWDropHilite.alpha = 0; gMSWDragTarget = kMSWDropNone;
    if (gMSWTiles) [gMSWTiles insertObject:t atIndex:MIN(gMSWDragIndex, gMSWTiles.count)];
    t.label.alpha = 1;
    DMLog(@"[macswitcher] the view closes mid-drag: the window goes back among the others");
}
static void DMMSWDragReset(void) {   // (the view's content goes: nothing of a drag is left)
    [gMSWDragLink invalidate]; gMSWDragLink = nil;
    gMSWDragTile = nil; gMSWDragShadow = nil; gMSWDropping = NO; gMSWDragTarget = kMSWDropNone; gMSWScrollTile = nil; gMSWScrollPanGR = nil;
    [gMSWDropHilite removeFromSuperview]; gMSWDropHilite = nil;
}
// A refused drop: the desktop shakes its head (Reduce Motion: its border flashes red once instead).
static void DMMSWShake(NSInteger target) {
    UIView *v = target >= 0 && target < (NSInteger)gMSWDeskClips.count ? gMSWDeskClips[target] : (target == kMSWDropNew ? gMSWPlusView : nil);
    if (!v) return;
    if (MSBReduceMotion()) {
        UIView *flash = [[UIView alloc] initWithFrame:CGRectInset(v.frame, -4, -4)];
        flash.userInteractionEnabled = NO;
        flash.layer.borderColor = [UIColor colorWithRed:1.0 green:0.3 blue:0.3 alpha:1.0].CGColor; flash.layer.borderWidth = 3.0; flash.layer.cornerRadius = 9.0;
        [v.superview addSubview:flash];
        [UIView animateWithDuration:0.5 delay:0.1 options:UIViewAnimationOptionCurveEaseIn animations:^{ flash.alpha = 0; } completion:^(BOOL f) { [flash removeFromSuperview]; }];
        return;
    }
    CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    a.values = @[@0, @-10, @9, @-7, @5, @-3, @0]; a.duration = 0.42; a.additive = YES;
    [v.layer addAnimation:a forKey:@"msw.shake"];
}

// ---- the thumbnail's picture: a still copy of what its portal shows, where the window is (root coordinates) ----
static UIView *DMMSWTilePortal(DMMSWTile *t) {
    for (UIView *v in t.inner.subviews) if ([gMSWPortals indexOfObjectIdenticalTo:v] != NSNotFound) return v;
    return nil;
}
// For the desktop it is dropped on (its picture in the strip), taken when it has landed, before the window leaves the screen. Stage Manager: the card
// with our title bar above it (MacSwitcherSM.h). nil: nothing to draw.
static UIView *DMMSWTilePicture(DMMSWTile *t) {
    if (!t.source || !gMSWRoot) return nil;
    if (DMSMEngine() && t.kind != DMMSWKindNative) {
        CGRect r = CGRectNull;
        UIView *pic = DMMSWSMCardPicture(t.source, &r);
        if (!pic || CGRectIsNull(r)) return nil;
        pic.userInteractionEnabled = NO;
        pic.frame = [gMSWRoot convertRect:r fromCoordinateSpace:DMMSWScreen().coordinateSpace];
        return pic;
    }
    UIView *portal = DMMSWTilePortal(t);
    if (!portal) return nil;
    UIView *pic = [t.source snapshotViewAfterScreenUpdates:NO];
    if (!pic) return nil;
    pic.userInteractionEnabled = NO;
    pic.bounds = portal.bounds; pic.center = portal.center; pic.transform = portal.transform;   // (placed as the portal is: through the screen, turned if its window is)
    return pic;
}

// ---- the move itself (engine-neutral) ----
// The Home Screen comes under the open view (a full-screen app went to another desktop): the same simulated press as Minimize, which the Home
// button's handlers (MacSwitcherButton.h) do not take for the user's -- the view stays open.
static void DMMSWFocusAgain(NSString *why);
static void DMMSWOwnHome(void) {
    gMSWOwnHomeAt = CACurrentMediaTime();
    DMMinimize();
    gMSWOwnHomeAt = CACurrentMediaTime();
    DMMSWFocusAgain(@"a full-screen app went to another desktop");
}
// The view's keyboard focus again after a Home of ours under the open view (1.8.7, A12Z d39 with the 4K TV): a drop that leaves the iPad's desktop
// empty goes Home for real (MacSwitcherSM.h DMMSWSMMoveFinish -> DMMSWSMShowDesk, or DMMSWOwnHome above). With an app open on another display,
// iPadOS's Home then gives the keyboard focus to that display's scene (kbfocus: "external scene with focus" com.apple.tips) although the lock the
// view took at its open is still held, and Esc went to the TV's app: the view stayed open (a click or Control-Up still closed it). The lock was
// taken once, before SpringBoard's Home re-chose the focus. Once that Home's transition is over (no workspace transaction, at most 2 s), a new lock
// is taken and then the old one given back, so SpringBoard holds the focus again for as long as the view stays open (no moment without one).
// With the iPad alone the new lock changes nothing. Not taken when the view is closing or closed (DMMSWFocus(NO) gave its lock back).
// Since 1.9.3 only where the view's lock is not the App Switcher's own (iPadOS 15 to 17, unchanged there): DMMSWFocus above has why.
static void DMMSWFocusAgain(NSString *why) {
    if (!gMSWOpen || gMSWClosing || !gMSWFocusLock) return;
    if (gMSWFocusLasts) return;   // (iPadOS 18: the App Switcher's lock holds through that Home, a second one is never needed)
    __block int tries = 0;
    __block void (^step)(void);
    void (^s)(void) = ^{
        if (!gMSWOpen || gMSWClosing || !gMSWFocusLock) { step = nil; return; }
        if (DMSMWorkspaceBusy() && ++tries < 8) { DMMSWAfter(0.25, step); return; }
        step = nil;
        NSString *how = nil;
        id lock = MSBDFocusLock(gMSWWindow.windowScene, @"MacStatusBar Mac Switcher", &how);
        if (!lock) { DMLog([NSString stringWithFormat:@"[macswitcher] keyboard focus after our Home (%@): no new lock, the open's kept", why]); return; }
        id old = gMSWFocusLock; gMSWFocusLock = lock;
        MSBDFocusUnlock(old);
        DMLog([NSString stringWithFormat:@"[macswitcher] keyboard focus to SpringBoard again after our Home (%@): %@ (the %@ call)", why, NSStringFromClass([lock class]), how ?: @"?"]);
    };
    step = s;
    DMMSWAfter(0.25, step);
}
// Fit to Window per desktop (Aerial, Zetsu, MilkyWay4 / no engine): the window leaves this desktop's tiles and the rest close up -- as when a tiled window closes
// (FitPlan.h, DMWatchFitClosures' rule: one fills the space, the others keep their places) --, and it takes a place in the other desktop's tiles: in
// front (newest first) while there are fewer than four, tiled there when that desktop comes (DMMSWChangeDesktop); a free window (No Fit) stays
// free there. YES when this desktop's windows were tiled again (their thumbnails move).
static BOOL DMMSWFitMove(NSString *b, NSInteger toId) {
    BOOL wasFree = [gFreeWindows containsObject:b], wasTiled = [gFitGroup containsObject:b], retiled = NO;
    [gFreeWindows removeObject:b];
    if (wasTiled) {
        DMFitGroupForget(b);
        // (the windows on screen close the tiles up, and the minimized ones keep theirs for their return unless one window is left on screen -- the
        //  rule of every close-up, StatusBar.x DMFitLeftAtCloseUp (FitPlan.h). The minimized ones went: the H2-H5 review, finding 3)
        NSMutableArray<NSString *> *left = DMFitLeftAtCloseUp(gFitGroup);
        gFitGroup = left;
        if (DMFitEnabled() && left.count) {
            gFitSlots = [MSBDFitPlanKeepingPlaces(left, gFitSlots) mutableCopy];   // (one fills, the others keep their places -- the plan Stage Manager's drag takes too)
            gMoveKeepsOrder = YES; DMApplyGroupSlots(nil); gMoveKeepsOrder = NO;
            retiled = YES;
            DMLog([NSString stringWithFormat:@"[fit] %@ went to another desktop: %lu window(s) left here, tiled again to fill the space", b, (unsigned long)left.count]);
        }
        DMFitWatchSync();   // (the closure check must not take the window that left for a closed one and tile the rest a second time)
    }
    if (!DMFitEnabled()) return retiled;
    NSString *k = [@(toId) stringValue];
    NSDictionary *fit = gMSWFit[k];
    NSMutableArray<NSString *> *group = [NSMutableArray array], *free = [NSMutableArray array];
    if ([fit[@"group"] isKindOfClass:[NSArray class]]) for (id x in fit[@"group"]) if ([x isKindOfClass:[NSString class]] && ![x isEqualToString:b]) [group addObject:x];
    if ([fit[@"free"] isKindOfClass:[NSArray class]]) for (id x in fit[@"free"]) if ([x isKindOfClass:[NSString class]] && ![x isEqualToString:b]) [free addObject:x];
    if (wasFree) [free addObject:b];
    else if (group.count < 4) [group insertObject:b atIndex:0];
    NSMutableDictionary<NSString *, NSString *> *slots = [NSMutableDictionary dictionary];
    // (it joins in front: the first tile, the windows there keeping their places, and alone there it fills -- Fit's rule, the plan Stage Manager's
    //  DMMSWSMFitJoin takes. No Fit, or four tiles there already: that desktop's arrangement stays as it was, as there)
    if ([group containsObject:b]) {   // (FitPlan.h: b is new there)
        NSMutableDictionary *had = [fit[@"slots"] isKindOfClass:[NSDictionary class]] ? [fit[@"slots"] mutableCopy] : [NSMutableDictionary dictionary];
        [had removeObjectForKey:b];
        [slots addEntriesFromDictionary:MSBDFitPlanKeepingPlaces(group, had)];
    }
    else if ([fit[@"slots"] isKindOfClass:[NSDictionary class]]) for (NSString *x in group) if ([fit[@"slots"][x] isKindOfClass:[NSString class]]) slots[x] = fit[@"slots"][x];
    if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];
    gMSWFit[k] = @{@"group": group, @"slots": slots, @"free": free, @"fitOn": fit[@"fitOn"] ?: @NO};   // (made with Fit off there: its windows join when it comes)
    return retiled;
}
// What the desktop a window went to needs for its new picture (DMMSWDeskTakesWindow): whether its picture as it was left was still true before the
// move, and whether a picture drawn from its parts shows the window by itself.
typedef struct { BOOL shotOK, drawnHasIt; } DMMSWMoveInfo;
// A window dragged away in the open view: every window it covered in part keeps that part of it in the view's opening picture (gMSWCutShot), so
// their pictures from it name it (gMSWCutSpoiled): true only on a desktop where it is too. The engine's windows behind it are the ones before it
// in DMAerialStagesAll (back to front). Native windows have their own layer, in front of the engine's windows or behind them: they count as
// covering every window they overlap, and as covered by every one -- an app icon card at worst, never a window that has gone.
static void DMMSWCutSpoil(UIView *gone, NSString *goneKey) {
    if (!gMSWCutShot || !gone || !goneKey.length) return;
    UIScreen *scr = [UIScreen mainScreen];
    CGRect g = [gone convertRect:gone.bounds toCoordinateSpace:scr.coordinateSpace];
    if (!gMSWCutSpoiled) gMSWCutSpoiled = [NSMutableDictionary dictionary];
    __block NSUInteger n = 0;
    void (^spoil)(NSString *, UIView *) = ^(NSString *key, UIView *w) {
        if (!key.length || [key isEqualToString:goneKey] || !CGRectIntersectsRect(g, [w convertRect:w.bounds toCoordinateSpace:scr.coordinateSpace])) return;
        NSMutableSet *set = gMSWCutSpoiled[key] ?: [NSMutableSet set];
        [set addObject:goneKey]; gMSWCutSpoiled[key] = set; n++;
    };
    for (UIView *st in DMAerialStagesAll()) {
        if (st == gone) break;   // (the ones in front of it: not covered by it)
        if (st.hidden || [objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) continue;
        spoil(DMStageBundle(st), st);
    }
    for (DMNativeWindow *w in gNativeWindows) if (w != gone && !w.hidden) spoil(DMMSWNativeCutKey(w), w);
    if (n) DMLog([NSString stringWithFormat:@"[macswitcher] %@ covered part of %lu window(s) in the view's opening picture: their pictures from it name it", goneKey, (unsigned long)n]);
}
// A drop happens in two steps, so that nothing holds the thumbnail back when the finger lifts (measured on the M1: three pictures of the window
// taken at the lift -- ~35 ms, ~4 ms and ~29 ms -- held the frame for 93 ms before the thumbnail flew):
//  1. at the lift (DMMSWMoveRecords): the records -- the window belongs to that desktop now (saved), Fit to Window per desktop --, and the
//     thumbnail flies at once, its portal live: the window itself stays on the screen under the opaque view until it has landed (gMSWDropHold);
//  2. when it has landed (DMMSWMoveFinish; at once when the view goes or a switch starts first): the window's picture for its new desktop, then
//     the window leaves the screen -- Aerial / no engine: away, as a switch takes it (DMMSWApply); a full-screen app: Home under the view;
//     Stage Manager: out of this desktop's stage (DMMSWSMMoveFinish) -- and that desktop's picture shows it.
// Moves the thumbnail's window to the desktop at place `to` (gMSWDesks.count: a new desktop at the end, made here). The current desktop stays.
// Returns that desktop's id, or 0 (nothing moved); *retiled: this desktop's windows were tiled again (Fit to Window).
static NSInteger DMMSWMoveRecords(DMMSWTile *t, NSUInteger to, BOOL *retiled, DMMSWMoveInfo *info) {
    if (retiled) *retiled = NO;
    if (info) *info = (DMMSWMoveInfo){ NO, NO };
    if (!t || !DMMSWDesktopsHere() || (to < gMSWDesks.count && to == gMSWCur)) return 0;
    CGRect bounds = gMSWRoot ? gMSWRoot.bounds : DMMSWScreen().bounds;
    NSInteger toId = to < gMSWDesks.count ? gMSWDesks[to].integerValue : 0;
    UIView *shot = toId ? gMSWShots[@(toId)] : nil;   // (that desktop's picture as it was left: still true until now? read before the records change)
    BOOL shotOK = shot && [gMSWShotSet[@(toId)] isEqualToArray:DMMSWWindowSet(toId)] && CGSizeEqualToSize(shot.bounds.size, bounds.size);
    BOOL fresh = !toId;
    if (fresh) toId = DMMSWMakeDesktop();   // (dropped on "+": a new desktop, not shown)
    if (!toId) return 0;
    NSUInteger ti = [gMSWDesks indexOfObject:@(toId)];
    NSNumber *key = @(toId);
    NSString *bundle = t.bundle;
    BOOL drawnHasIt = NO;   // (a picture drawn from parts -- DMMSWComposedDesktop -- shows the window already)
    switch (t.kind) {
        case DMMSWKindNative:
            if (!t.native) { if (fresh) { [gMSWDesks removeObject:key]; if (gMSWDesks.count == 1) [gMSWWinDesk removeAllObjects]; } return 0; }   // (nothing moved: the desktop made for it goes again)
            objc_setAssociatedObject(t.native, kMSWNativeDeskKey, key, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            gMSWDropHoldNative = t.native;
            break;
        case DMMSWKindStage:
        case DMMSWKindFullScreen:
            if (DMSMEngine()) {   // (Stage Manager: a card of the desktop's stage, full size or not -- MacSwitcherSM.h)
                DMMSWSMMoveRecord(bundle, toId);
                drawnHasIt = YES;
            } else if (t.kind == DMMSWKindFullScreen) {   // (that desktop's full-screen app, opened full screen when it comes; here: Home when it lands)
                if (!gMSWFullScreen) gMSWFullScreen = [NSMutableDictionary dictionary];
                gMSWFullScreen[key.stringValue] = bundle;
            } else {
                gMSWWinDesk[bundle] = key;
                gMSWDropHold = bundle;
                BOOL r = DMMSWFitMove(bundle, toId);
                if (retiled) *retiled = r;
                drawnHasIt = YES;
            }
            break;
    }
    gMSWDesksDirty = YES;
    DMMSWSave();
    if (info) *info = (DMMSWMoveInfo){ shotOK, drawnHasIt };
    if (gMSWOpenShot && !DMSMEngine() && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15) {   // (its other windows' pictures, see
        DMMSWCutLetGo(); gMSWCutShot = gMSWOpenShot; gMSWCutShotId = gMSWOpenShotId;                                    //  gMSWCutShot; where DMMSWSwitchRun
    }                                                                                                                    //  draws the left desktop from parts)
    if (gMSWCutShot && gMSWCutShotId == DMMSWCurId()) DMMSWCutSpoil(t.kind == DMMSWKindNative ? t.native : t.kind == DMMSWKindStage ? t.source : nil, t.kind == DMMSWKindNative ? DMMSWNativeCutKey(t.native) : bundle);
    DMMSWOpenShotDrop();   // (this desktop's picture from when the view opened shows the window still: a switch from the strip takes the screen anew)
    DM_FEATURE_MARK("mac-switcher-drag-to-desktop");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ dragged to %@%@: it is there now; %@ stays the current desktop", t.title ?: bundle, DMMSWDeskName(ti), fresh ? @" (a new desktop)" : @"", DMMSWDeskName(gMSWCur)]);
    return toId;
}
static void DMMSWDeskTakesWindow(NSInteger toId, UIView *pic, DMMSWMoveInfo info);
// asked: the window's picture asked for at the drop without waiting (F5) -- a view, NSNull when it was asked but is not in (the view went or a
// switch started first: no picture then), nil when it was not asked (Stage Manager, or no such call here: the waiting pictures, as before).
static UIView *DMMSWPicCopy(UIView *pic) {   // (another view showing the same picture: its slot lives while any of them does)
    UIView *c = [[UIView alloc] initWithFrame:pic.bounds];
    c.userInteractionEnabled = NO;
    c.layer.contents = pic.layer.contents;
    id h = objc_getAssociatedObject(pic, kMSWSlotKey);
    if (h) objc_setAssociatedObject(c, kMSWSlotKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return c;
}
static UIView *DMMSWPicAsPortal(UIView *pic, DMMSWTile *t) {   // (placed as the thumbnail's portal is: through the screen, turned if its window is)
    UIView *portal = DMMSWTilePortal(t);
    if (!pic || !portal) return nil;
    UIView *c = DMMSWPicCopy(pic);
    c.bounds = portal.bounds; c.center = portal.center; c.transform = portal.transform;
    return c;
}
static void DMMSWMoveFinish(DMMSWTile *t, NSInteger toId, DMMSWMoveInfo info, id asked) {
    CFTimeInterval t0 = CACurrentMediaTime();
    // the window's pictures, while it is still on the screen: for its new desktop's picture, for the resting thumbnail (its window leaves the screen
    // now -- a portal of a hidden window shows nothing, of a full-screen app its way Home -- and it fades out), and the away window's own (DMMSWApply
    // would take it again otherwise). F5: one picture asked for at the drop without waiting, shown three times (the waiting ones held the landing
    // 20-130 ms -- 131 ms measured on the M1 7 Oct)
    BOOL showing = t.superview && t.superview == gMSWRoot;
    UIView *pic = nil, *still = nil, *awayPic = nil;
    NSString *how = @"";
    if (!asked) {
        pic = DMMSWTilePicture(t);
        still = showing ? DMMSWTilePicture(t) : nil;
        awayPic = (t.kind == DMMSWKindStage && !DMSMEngine() && t.bundle.length && !t.source.hidden) ? [t.source snapshotViewAfterScreenUpdates:NO] : nil;
    } else if ([asked isKindOfClass:[UIView class]]) {
        pic = DMMSWPicAsPortal(asked, t);   // (the portal's place in its holder is the window's in root coordinates: as DMMSWTilePicture's)
        still = showing ? DMMSWPicAsPortal(asked, t) : nil;
        awayPic = (t.kind == DMMSWKindStage && t.bundle.length) ? DMMSWPicCopy(asked) : nil;
        how = @" (asked at the drop, without waiting)";
    } else how = @" (none: not in when the landing had to go on)";
    if (still) { UIView *portal = DMMSWTilePortal(t); [t.inner addSubview:still]; if (portal) { [gMSWPortals removeObjectIdenticalTo:portal]; DMMSWPortalLetGo(portal); } }
    if (awayPic) { if (!gMSWWinShots) gMSWWinShots = [NSMutableDictionary dictionary]; gMSWWinShots[t.bundle] = awayPic; }
    CFTimeInterval t1 = CACurrentMediaTime();
    gMSWDropHold = nil; gMSWDropHoldNative = nil;
    if (t.kind != DMMSWKindNative && DMSMEngine()) DMMSWSMMoveFinish(t.bundle, toId);
    else if (t.kind == DMMSWKindFullScreen) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ is %@'s full-screen app now: Home here", t.bundle, DMMSWDeskName([gMSWDesks indexOfObject:@(toId)])]); DMMSWOwnHome(); }
    DMMSWApply();   // (the window goes from the screen: hidden, its picture and place kept, its keyboard focus held off; Stage Manager: the native ones)
    CFTimeInterval t2 = CACurrentMediaTime();
    DMMSWSave();
    DMMSWDeskTakesWindow(toId, pic, info);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ landed: picture %.1f ms%@, off the screen %.1f ms, its desktop's picture %.1f ms", t.title, (t1 - t0) * 1000, how, (t2 - t1) * 1000, (CACurrentMediaTime() - t2) * 1000]);
}
static void DMMSWDropFinishNow(void) { dispatch_block_t f = gMSWDropFinish; gMSWDropFinish = nil; if (f) f(); }

// The desktop the window went to gets a picture that shows it (its tile in the strip, and its picture for a slide there): its picture as it was left
// with the window's picture over it where the window is, or drawn from its parts (wallpaper and its windows' pictures, the window among them).
// pic: the window's still picture in root coordinates (or nil). Made when the dropped window lands (the old picture stays in its tile meanwhile).
static void DMMSWDeskTakesWindow(NSInteger toId, UIView *pic, DMMSWMoveInfo info) {
    if (!toId || ![gMSWDesks containsObject:@(toId)] || toId == DMMSWCurId()) return;
    NSNumber *key = @(toId);
    CGRect bounds = gMSWRoot ? gMSWRoot.bounds : DMMSWScreen().bounds;
    if (!gMSWShots) gMSWShots = [NSMutableDictionary dictionary];
    if (!gMSWShotSet) gMSWShotSet = [NSMutableDictionary dictionary];
    if (!gMSWShots[key]) info.shotOK = NO;   // (let go for want of memory while the window flew: drawn from its parts then, not the window alone on black, 695)
    UIView *base = info.shotOK ? gMSWShots[key] : DMMSWComposedDesktop(toId, bounds);
    if (!info.shotOK && base && !DMTestFlag("/tmp/msw-drawnshared-old")) {
        // (drawn from its parts: the window goes in among its windows' pictures, and that picture itself is kept -- marked drawn, its window pictures
        //  tagged --, so a slide to the desktop puts the Home Screen, the Dock and the menu bar under them, live: DMMSWDeskPicture / DMMSWSlShared)
        if (pic && !info.drawnHasIt) { [pic removeFromSuperview]; pic.tag = 0x4D53; [base addSubview:pic]; }
        gMSWShots[key] = base; gMSWShotSet[key] = DMMSWWindowSet(toId);
        return;
    }
    UIView *c = [[UIView alloc] initWithFrame:bounds];
    c.clipsToBounds = YES; c.userInteractionEnabled = NO; c.backgroundColor = [UIColor blackColor];
    if (base) {
        [base removeFromSuperview];
        base.transform = CGAffineTransformIdentity;
        base.center = CGPointMake(CGRectGetMidX(c.bounds), CGRectGetMidY(c.bounds));
        [c addSubview:base];
    }
    if (pic && (info.shotOK || !info.drawnHasIt)) { [pic removeFromSuperview]; [c addSubview:pic]; }
    gMSWShots[key] = c; gMSWShotSet[key] = DMMSWWindowSet(toId);
}

// ---- the view follows ----
// The window thumbnails laid out again where they are (one went away): they slide to their new places.
static void DMMSWLayOutTiles(void) {
    if (!gMSWRoot) return;
    DMMSWArrange(gMSWTiles, gMSWArea, gMSWTitleH);
    for (DMMSWTile *t in gMSWTiles) DMMSWTileCorners(t, t.layoutRect);
    NSArray<DMMSWTile *> *tiles = [gMSWTiles copy];
    MSBAnimate(0.36, 0, 0.86, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
        for (DMMSWTile *t in tiles) { DMMSWPlace(t.inner, t.sourceRect, t.layoutRect); t.label.frame = DMMSWLabelFrame(t); }
    }, nil);
}
static NSString *DMMSWTileKey(DMMSWTile *t) { return t.kind == DMMSWKindNative ? [NSString stringWithFormat:@"native %p", t.native] : (t.bundle ?: @"?"); }
// Whether a thumbnail shows a window of the current desktop (one dragged away can still be on screen for a moment: Stage Manager asks for the
// desktop's stage a frame later, a full-screen app is on its way Home).
static BOOL DMMSWTileHere(DMMSWTile *t) {
    if (!DMMSWMulti()) return YES;
    NSInteger cur = DMMSWCurId();
    if (t.kind == DMMSWKindNative) { NSNumber *d = t.native ? objc_getAssociatedObject(t.native, kMSWNativeDeskKey) : nil; return !d || d.integerValue == cur; }
    if (!t.bundle.length) return YES;
    NSNumber *d = gMSWWinDesk[t.bundle];
    if (!d && DMSMEngine() && !DMSMKeyIsApp(t.bundle)) d = gMSWWinDesk[DMSMKeyBundle(t.bundle)];   // (Stage Manager: a tile is a window's key; a record by app stands for its windows, MacSwitcherSM.h)
    if (DMSMEngine() || t.kind == DMMSWKindStage) return !d || d.integerValue == cur;
    for (NSString *k in gMSWFullScreen) if ([gMSWFullScreen[k] isEqualToString:t.bundle] && k.integerValue != cur) return NO;
    return YES;
}
// The window thumbnails made again from the screen (their windows moved: Fit to Window tiled them again, or Stage Manager laid its stage out
// anew): each slides from where its old thumbnail was to its new place.
static void DMMSWRecollect(void) {
    if (!gMSWOpen || gMSWClosing || !gMSWRoot || gMSWTurnAt > 0 || gMSWDragTile) return;
    NSMutableDictionary<NSString *, NSValue *> *was = [NSMutableDictionary dictionary];
    for (DMMSWTile *t in gMSWTiles) {
        was[DMMSWTileKey(t)] = [NSValue valueWithCGRect:t.layoutRect];
        UIView *p = DMMSWTilePortal(t);
        if (p) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); }
        [t removeFromSuperview];
    }
    NSMutableArray<DMMSWTile *> *tiles = [NSMutableArray array];
    for (DMMSWTile *t in DMMSWCollect(gMSWRoot)) {
        if (DMMSWTileHere(t)) { [tiles addObject:t]; continue; }
        UIView *p = DMMSWTilePortal(t);
        if (p) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); }
    }
    DMMSWArrange(tiles, gMSWArea, gMSWTitleH);
    CGRect b = gMSWRoot.bounds;
    for (DMMSWTile *t in tiles) {
        DMMSWSetUpTile(t, b);
        if (gMSWHilite.superview == gMSWRoot) [gMSWRoot insertSubview:t belowSubview:gMSWHilite]; else [gMSWRoot addSubview:t];
        NSValue *from = was[DMMSWTileKey(t)];
        if (from) { DMMSWPlace(t.inner, t.sourceRect, from.CGRectValue); t.label.frame = CGRectMake(from.CGRectValue.origin.x - 10, CGRectGetMaxY(from.CGRectValue) + 6.0, from.CGRectValue.size.width + 20, 18.0); }
        else { DMMSWPlace(t.inner, t.sourceRect, t.layoutRect); t.alpha = 0; }
    }
    gMSWTiles = tiles;
    MSBAnimate(0.36, 0, 0.86, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
        for (DMMSWTile *t in tiles) { DMMSWPlace(t.inner, t.sourceRect, t.layoutRect); t.label.frame = DMMSWLabelFrame(t); t.alpha = 1; }
    }, nil);
    DMLog([NSString stringWithFormat:@"[macswitcher] the view's windows made again: %lu", (unsigned long)tiles.count]);
}
// The strip laid out again in place: a desktop made by a drop on "+" (`added`: its place, else -1) or a desktop's new picture. The tiles slide to
// their new places; the new desktop's tile comes in after newDelay (once the window flying to it is there).
static void DMMSWStripRefresh(NSInteger added, NSTimeInterval newDelay) {
    if (!gMSWRoot || !gMSWStrip || gMSWClosing) return;
    UIView *old = gMSWStrip;
    NSArray<NSValue *> *oldRects = [gMSWDeskRects copy];
    CGRect oldPlus = gMSWPlusRect;
    NSArray<UIView *> *oldPortals = gMSWStripPortals;
    UIView *strip = DMMSWBuildStrip(gMSWRoot, gMSWRoot.bounds);
    [gMSWRoot insertSubview:strip aboveSubview:old];
    [old removeFromSuperview];
    for (UIView *p in oldPortals) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); }
    if (gMSWAllX) DMMSWShowX(-1);
    CGAffineTransform (^from)(CGRect, CGRect) = ^CGAffineTransform(CGRect was, CGRect now) {   // (the move that puts a view laid out at `now` back at `was`)
        CGAffineTransform m = CGAffineTransformMakeTranslation(CGRectGetMidX(was) - CGRectGetMidX(now), CGRectGetMidY(was) - CGRectGetMidY(now));
        return now.size.width > 0 && fabs(was.size.width - now.size.width) > 0.5 ? CGAffineTransformScale(m, was.size.width / now.size.width, was.size.width / now.size.width) : m;
    };
    NSMutableArray<UIView *> *moving = [NSMutableArray array];
    for (NSUInteger i = 0; i < gMSWDeskClips.count; i++) {
        UIView *clip = gMSWDeskClips[i], *label = gMSWDeskLabels[i];
        UIView *x = [gMSWXViews[i] isKindOfClass:[UIView class]] ? gMSWXViews[i] : nil;
        if ((NSInteger)i == added) {   // (the new desktop: comes in once the window is in it; newDelay < 0: hidden until it is)
            clip.alpha = 0; label.alpha = 0;
            if (newDelay < 0) continue;
            if (!MSBReduceMotion()) clip.transform = CGAffineTransformMakeScale(0.9, 0.9);
            [UIView animateWithDuration:0.18 delay:newDelay options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{ clip.alpha = 1; label.alpha = 1; clip.transform = CGAffineTransformIdentity; } completion:nil];
            continue;
        }
        if (i >= oldRects.count) continue;
        CGRect was = [oldRects[i] CGRectValue], now = [gMSWDeskRects[i] CGRectValue];
        if (CGRectEqualToRect(was, now)) continue;
        CGAffineTransform m = from(was, now);
        clip.transform = m; label.transform = m; x.transform = m;
        [moving addObjectsFromArray:x ? @[clip, label, x] : @[clip, label]];
    }
    if (gMSWPlusView && !CGRectIsNull(oldPlus) && !CGRectEqualToRect(oldPlus, gMSWPlusRect)) { gMSWPlusView.transform = from(oldPlus, gMSWPlusRect); [moving addObject:gMSWPlusView]; }
    if (moving.count) MSBAnimate(0.32, 0, 0.9, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction, ^{ for (UIView *v in moving) v.transform = CGAffineTransformIdentity; }, nil);
}
// Let go over a desktop it can go to: the window goes there (DMMSWMoveRecords at once, DMMSWMoveFinish once landed), its thumbnail flies -- its
// portal live, nothing is done before it starts -- to where the window is in that desktop's picture, rests there while the window's picture is
// taken and the window leaves the screen, and fades out as the desktop's picture takes it; the others close up.
static void DMMSWDrop(DMMSWTile *t, NSInteger target) {
    NSUInteger oldCount = gMSWDesks.count, to = target == kMSWDropNew ? oldCount : (NSUInteger)target;
    CFTimeInterval t0 = CACurrentMediaTime();
    BOOL retiled = NO;
    DMMSWMoveInfo info;
    NSInteger toId = DMMSWMoveRecords(t, to, &retiled, &info);
    if (!toId) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ could not be moved: back to its place", t.title]); DMMSWDragHome(); return; }
    CFTimeInterval t1 = CACurrentMediaTime();
    to = [gMSWDesks indexOfObject:@(toId)];
    BOOL added = gMSWDesks.count > oldCount, rm = MSBReduceMotion();
    gMSWDragTile = nil; gMSWDropping = YES;
    UIView *sh = gMSWDragShadow; gMSWDragShadow = nil;
    NSMutableArray<NSValue *> *rects = [NSMutableArray array];
    DMMSWStripLayout(gMSWRoot.bounds, gMSWDesks.count, YES, rects, NULL);   // (a drop: only where desktops are)
    CGRect tile = to < rects.count ? [rects[to] CGRectValue] : gMSWDragRect;
    CGFloat k = tile.size.width / MAX(1.0, gMSWRoot.bounds.size.width);
    CGRect into = CGRectMake(tile.origin.x + t.sourceRect.origin.x * k, tile.origin.y + t.sourceRect.origin.y * k, t.sourceRect.size.width * k, t.sourceRect.size.height * k);
    // F5: the window's picture for the landing, asked for now without waiting -- it is still on the screen, held there until it has landed (Stage
    // Manager's cards: the waiting picture, as before)
    __block UIView *dropPic = nil;
    __block BOOL dropPicIn = NO;
    BOOL dropPicAsked = (t.kind == DMMSWKindNative || !DMSMEngine()) && t.source && DMMSWAsyncPicsOn() && DMMSWPictureAsync(t.source, ^(UIView *pic, double ms) {
        dropPic = pic; dropPicIn = YES;
        DMMSWMark([NSString stringWithFormat:@"drop picture in (%.0f ms)", ms]);
    });
    gMSWDropFinish = ^{   // (once landed -- or at once when the view goes or a switch starts first)
        DMMSWMoveFinish(t, toId, info, !dropPicAsked ? nil : (dropPic ?: (id)[NSNull null]));
        if (DMSMEngine() && t.kind != DMMSWKindNative)   // (Stage Manager lays its stage out anew a moment later: the thumbnails follow)
            DMMSWAfter(1.0, ^{ if (gMSWOpen && !gMSWClosing && !gMSWDropping && !gMSWDragTile) DMMSWRecollect(); });
    };
    [UIView animateWithDuration:rm ? kMSBRMDuration : 0.3 delay:0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        if (rm) t.alpha = 0;   // (Reduce Motion: it fades where it is)
        else { DMMSWPlace(t.inner, t.sourceRect, into); DMMSWTileCorners(t, into); sh.frame = into; }
        sh.alpha = 0;
    } completion:^(BOOL f) {
        [sh removeFromSuperview];
        void (^landed)(void) = ^{
            DMMSWDropFinishNow();   // (the window's picture, then it leaves the screen: the thumbnail rests on its desktop meanwhile)
            if (!gMSWRoot || t.superview != gMSWRoot) { [t removeFromSuperview]; gMSWDropping = NO; return; }   // (the view closed meanwhile)
            CFTimeInterval s0 = CACurrentMediaTime();
            DMMSWStripRefresh(added ? (NSInteger)to : -1, 0);   // (its desktop's picture shows it now; a new desktop's tile comes in)
            DMLog([NSString stringWithFormat:@"[macswitcher] the strip shows it: %.1f ms", (CACurrentMediaTime() - s0) * 1000]);
            [UIView animateWithDuration:0.12 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{ t.alpha = 0; } completion:^(BOOL f2) {
                [t removeFromSuperview];
                gMSWDropping = NO;
            }];
        };
        if (!dropPicAsked || dropPicIn || !gMSWDropFinish) { landed(); return; }
        // (its picture is not in yet: the thumbnail rests where it landed -- the main thread free -- until it is, at most 0.25 s more)
        CFTimeInterval w0 = CACurrentMediaTime();
        __block void (^poll)(void);
        void (^p)(void) = ^{
            if (dropPicIn || !gMSWDropFinish || CACurrentMediaTime() - w0 > 0.25) { poll = nil; landed(); return; }
            DMMSWAfter(1.0 / 120.0, poll);
        };
        poll = p;
        DMMSWAsync(poll);
    }];
    [CATransaction flush];   // (the flight to the render server now)
    if (added) DMMSWStripRefresh((NSInteger)to, -1);   // (the tiles make room for the new desktop; its tile shows once the window is in it)
    if (retiled) DMMSWRecollect(); else DMMSWLayOutTiles();     // (the others close up: Fit to Window tiled this desktop's windows again -- new places)
    DMLog([NSString stringWithFormat:@"[macswitcher] drop: records %.1f ms, the view %.1f ms", (t1 - t0) * 1000, (CACurrentMediaTime() - t1) * 1000]);
}
static void DMMSWDragEnd(CGPoint p, BOOL cancelled) {
    DMMSWTile *t = gMSWDragTile;
    if (!t) return;
    gMSWDragAt = p;
    DMMSWDragFrame();
    [gMSWDragLink invalidate]; gMSWDragLink = nil;
    NSInteger target = cancelled ? kMSWDropNone : DMMSWDropTargetAt(p);
    NSString *no = DMMSWDropRefusal(t, target);
    gMSWDragTarget = kMSWDropNone;
    DMMSWDropHighlight(kMSWDropNone);
    if (no) {
        if (no.length) { DMMSWShake(target); DMLog([NSString stringWithFormat:@"[macswitcher] %@ let go on %@: refused (%@), back to its place", t.title, target == kMSWDropNew ? @"\"+\"" : DMMSWDeskName((NSUInteger)target), no]); }
        else DMLog([NSString stringWithFormat:@"[macswitcher] %@ let go %@: back to its place", t.title, cancelled ? @"(the drag was cancelled)" : target >= 0 ? @"on its own desktop" : @"over no desktop"]);
        DMMSWDragHome();
        return;
    }
    DMMSWDrop(t, target);
}
// ---- Swipe Up to Quit (1.8.6, KT 10 Nov): a window flicked up in the view quits its app, as the App Switcher's swipe-up does ----
// The rule (when a flick quits, when a drag moves) is MSWFlick.h's. The quit is our Force Quit (StatusBar.x DMForceQuitBundle): the app ends as the
// App Switcher ends it, its desktop records, Fit arrangement and kept file go (DMMSWForgetApp), and every window of the app goes with it. Our own
// windows (Finder, Activity Monitor: native) are no app of their own to quit: never by a flick.
__attribute__((noinline)) static BOOL DMMSWFlickable(DMMSWTile *t) { return gMSWSwipeQuit && t && t.kind != DMMSWKindNative && t.bundle.length > 0; }
// The thumbnail flies off the top from where it is now; the app's other thumbnails in the view fade; the others close up; then the quit. The view
// stays open, on every engine and iPadOS (1.8.8.4, KT 24 Nov, iPadOS 18.5: "when the window is swiped up i abruptly end up on the home screen,
// without actually understanding whether the app quit or not ... doesn't match the [iPadOS 15.6.1] behavior"):
//  - the flight and the close-up go to the render server at once, and the quit comes once the thumbnail has flown: with the Stage Manager
//    engine the quit first closes the app's windows with Stage Manager's own Close, which held SpringBoard's main thread 70 to 85 ms, and this
//    turn's animations waited for it (bursts on iPadOS 18.5: the thumbnail stood still 0.1 to 0.2 s where the finger let go, then flew; on 15.6.1,
//    Aerial's close holds nothing); and the thumbnail's portal is live, so what iPadOS then does with the window -- taken away, its close in its
//    place -- showed in the flying thumbnail (a full-screen app's went blank for a frame mid-flight). The app's end is under the open view;
//  - the app is one the view quit (gMSWQuitHere): when it was the app in front -- with the Stage Manager engine a desktop's front window's app
//    (16, 17, 18), with any engine a full-screen app's thumbnail -- the Home Screen its end brings is the view's own and does not close the view
//    (MacSwitcherButton.h DMMSWHomeTick). It closed it at once, without its fade, and iPadOS's own close of the window into its Dock icon showed,
//    then the Home Screen; Aerial's windows (iPadOS 15.6.1) are never the app in front, so its view always stayed.
__attribute__((noinline)) static void DMMSWFlickQuit(DMMSWTile *t, NSString *how) {
    if (!t || !gMSWRoot) return;
    // (its app: a Stage Manager thumbnail names its window by its key, "<bundle>|<scene>" (MacSwitcherSM.h), and that key quit no app -- only the
    //  flicked window closed, the app ran on, its other thumbnails stayed and the quit records were filed under the key: audit M8 of 1.8.7.2)
    NSString *b = DMSMKeyBundle(t.bundle);
    [gMSWTiles removeObjectIdenticalTo:t];
    NSMutableArray<DMMSWTile *> *others = [NSMutableArray array];
    for (DMMSWTile *o in [gMSWTiles copy]) if (o.kind != DMMSWKindNative && [DMSMKeyBundle(o.bundle) isEqualToString:b]) { [others addObject:o]; [gMSWTiles removeObjectIdenticalTo:o]; }
    DMMSWOpenShotDrop();   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows the app's window still -- one still to come is
                           //  not taken mid-flight either)
    CGRect at = [t.inner convertRect:t.inner.bounds toView:gMSWRoot];
    CGFloat up = CGRectGetMaxY(at) + 60.0;
    UIView *label = t.label;
    double flight = MSBReduceMotion() ? 0.15 : 0.28;
    [UIView animateWithDuration:flight delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState animations:^{
        if (!MSBReduceMotion()) t.transform = CGAffineTransformTranslate(t.transform, 0, -up);
        t.alpha = 0; label.alpha = 0;
        for (DMMSWTile *o in others) { o.alpha = 0; o.label.alpha = 0; }
    } completion:^(BOOL f) {
        [t removeFromSuperview]; [label removeFromSuperview];
        for (DMMSWTile *o in others) { [o.label removeFromSuperview]; [o removeFromSuperview]; }
    }];
    DMMSWLayOutTiles();
    DM_FEATURE_MARK("mac-switcher-swipe-up-quit");
    DMLog([NSString stringWithFormat:@"[macswitcher] swipe up to quit: %@ (%@)%@", b, how, others.count ? [NSString stringWithFormat:@", its %lu other window(s) in the view too", (unsigned long)others.count] : @""]);
#if DEBUG
    if (DMTestFlag("/tmp/msw-quitold")) {   // (test: as before 1.8.8.4 -- the quit at once, the flight waiting for its work; its Home closes the view)
        CFTimeInterval q0 = CACurrentMediaTime();
        DMForceQuitBundle(b);
        DMLog([NSString stringWithFormat:@"[macswitcher] swipe up to quit (msw-quitold): the quit at once, %.0f ms of the main thread before the flight", (CACurrentMediaTime() - q0) * 1000.0]);
        return;
    }
#endif
    [CATransaction flush];   // (the flight and the close-up to the render server now)
    if (!gMSWQuitHere) gMSWQuitHere = [NSMutableSet set];
    [gMSWQuitHere addObject:b];
    DMMSWAfter(flight, ^{   // (the quit once the thumbnail has flown, whatever the view does meanwhile)
#if DEBUG
        CFTimeInterval q0 = CACurrentMediaTime();
#endif
        DMForceQuitBundle(b);
#if DEBUG
        DMLog([NSString stringWithFormat:@"[macswitcher] swipe up to quit: %@ quit after the flight, %.0f ms of the main thread", b, (CACurrentMediaTime() - q0) * 1000.0]);
#endif
    });
}
// A flick let go at p is on a desktop or on "+" in the strip (a drag let go there moves): each desktop's drop target (MSWFlick.h MSBDMSWDropOnDesk:
// its tile, 6 pt round it, its name) and "+"'s tile the same way. Nothing wider: the drop's own "+" target runs on to the screen's right edge, and so
// did the band this used before (1.8.7.2, KT 14 Nov, A12Z: a flick up of the right-hand window never quit -- "it works on the M1", where the windows
// sit lower and the same flick ends under the strip).
static BOOL DMMSWFlickOverDesks(CGPoint p) {
    for (NSValue *v in gMSWDeskRects) {
        CGRect r = v.CGRectValue;
        if (MSBDMSWDropOnDesk(p.x, p.y, CGRectGetMinX(r), CGRectGetMinY(r), CGRectGetMaxX(r), CGRectGetMaxY(r))) return YES;
    }
    CGRect plus = gMSWPlusRect;
    return !CGRectIsNull(plus) && MSBDMSWDropOnDesk(p.x, p.y, CGRectGetMinX(plus), CGRectGetMinY(plus), CGRectGetMaxX(plus), CGRectGetMaxY(plus));
}
// The drag's lift: YES when it was a flick that quit (MSWFlick.h), NO for today's drop or way back.
__attribute__((noinline)) static BOOL DMMSWFlickEnd(UIPanGestureRecognizer *g) {
    DMMSWTile *t = gMSWDragTile;
    if (!DMMSWFlickable(t) || !gMSWRoot) return NO;
    CGPoint p = [g locationInView:gMSWRoot], v = [g velocityInView:gMSWRoot], tr = [g translationInView:gMSWRoot];
    CFTimeInterval now = CACurrentMediaTime();
    MSBDMSWFlick f = { .held = gMSWFlickDownAt > 0 && gMSWFlickBeganAt >= gMSWFlickDownAt ? gMSWFlickBeganAt - gMSWFlickDownAt : 9.0,
                       .duration = gMSWFlickDownAt > 0 ? now - gMSWFlickDownAt : 9.0, .vx = v.x, .vy = v.y, .dx = tr.x, .dy = tr.y,
                       .overDesk = DMMSWFlickOverDesks(p), .pointer = gMSWDragPointer };
    if (!MSBDMSWFlickQuits(f)) {
        if (f.vy < -400 && f.dy < -30) DMLog([NSString stringWithFormat:@"[macswitcher] %@ went up but is no flick to quit (held %.2f s, %.2f s, speed %.0f,%.0f, rise %.0f%@%@): a drag", t.title, f.held, f.duration, f.vx, f.vy, -f.dy, f.overDesk ? @", over the desktops" : @"", f.pointer ? @", the pointer" : @""]);
        return NO;
    }
    gMSWDragTile = nil;
    [gMSWDragLink invalidate]; gMSWDragLink = nil;
    [gMSWDragShadow removeFromSuperview]; gMSWDragShadow = nil;
    gMSWDragTarget = kMSWDropNone; DMMSWDropHighlight(kMSWDropNone);
    DMMSWFlickQuit(t, [NSString stringWithFormat:@"a flick: held %.2f s, %.2f s, speed %.0f pt/s up", f.held, f.duration, -f.vy]);
    return YES;
}
// The trackpad: two fingers swiped up over a thumbnail carry it up (the App Switcher's way); far enough or flicked: quit; else back to its place.
// Its movement in the screen's own up and across (1.8.7.2, KT 14 Nov, A12Z 18.5 in landscape: Swipe Up to Quit by trackpad never quit -- an up swipe
// read -263,-13 pt in the view, across, so it went back to its place). A scroll's translation and velocity come already in the screen's orientation
// (read on the A12Z in landscape: in the window 13,-263 for an up swipe, though this layer's window stays portrait on 16 and later); asked for in the
// view, UIKit turns them once more by the turn DMMSWTurnIn gives the view. So they are read in the window, as they come. On 15 (the window turns with
// the screen, the view is not turned), in portrait and on another display's layer (never turned) both readings are the same.
static CGPoint DMMSWScrollVector(UIPanGestureRecognizer *g, BOOL velocity) {
    return velocity ? [g velocityInView:nil] : [g translationInView:nil];
}
__attribute__((noinline)) static BOOL DMMSWScrollMayBegin(UIPanGestureRecognizer *g) {
    if (!gMSWRoot || !gMSWOpen || gMSWClosing || gMSWSwitching || gMSWDropping || gMSWDragTile || gMSWScrollTile || gMSWTurnAt > 0) return NO;
    return DMMSWFlickable(DMMSWTileAt([g locationInView:gMSWRoot]));
}
__attribute__((noinline)) static void DMMSWScrollPan(UIPanGestureRecognizer *g) {
    if (!gMSWRoot) return;
    switch (g.state) {
        case UIGestureRecognizerStateBegan: {
            DMMSWTile *t = DMMSWTileAt([g locationInView:gMSWRoot]);
            if (!DMMSWFlickable(t)) return;
            gMSWScrollTile = t; gMSWScrollTop = 0.0;
            DMLog([NSString stringWithFormat:@"[macswitcher] two-finger swipe over %@ begins", t.title]);
            [gMSWRoot bringSubviewToFront:t];
            gMSWHilite.hidden = YES;
            break;
        }
        case UIGestureRecognizerStateChanged: {
            DMMSWTile *t = gMSWScrollTile;
            if (!t) return;
            CGFloat dy = MIN(0.0, DMMSWScrollVector(g, NO).y); gMSWScrollTop = MIN(gMSWScrollTop, dy);
            t.transform = CGAffineTransformMakeTranslation(0, dy);
            t.label.alpha = MAX(0.0, 1.0 + dy / 60.0);
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed: {
            DMMSWTile *t = gMSWScrollTile;
            gMSWScrollTile = nil;
            if (!t) return;
            CGPoint tr = DMMSWScrollVector(g, NO), v = DMMSWScrollVector(g, YES);
#if DEBUG
            { CGPoint rw = [g translationInView:nil], rr = [g translationInView:gMSWRoot]; DMLog([NSString stringWithFormat:@"[macswitcher] two-finger swipe read: window %.0f,%.0f (used), the view's (UIKit) %.0f,%.0f", rw.x, rw.y, rr.x, rr.y]); }
#endif
            if (g.state == UIGestureRecognizerStateEnded && [gMSWTiles indexOfObjectIdenticalTo:t] != NSNotFound && MSBDMSWScrollQuits(tr.x, tr.y, MIN(gMSWScrollTop, tr.y), v.y, t.layoutRect.size.height)) {
                DMMSWFlickQuit(t, [NSString stringWithFormat:@"the trackpad's two-finger swipe: up %.0f pt, %.0f pt/s", -tr.y, -v.y]);
                return;
            }
            DMLog([NSString stringWithFormat:@"[macswitcher] two-finger swipe over %@ let go (%@): %.0f,%.0f pt, %.0f pt/s up: back to its place", t.title, g.state == UIGestureRecognizerStateEnded ? @"ended" : @"cancelled", tr.x, tr.y, -v.y]);
            UILabel *l = t.label;
            CGFloat v0 = g.state == UIGestureRecognizerStateEnded ? (CGFloat)MSBDSpringVelocity(v.y, -t.transform.ty) : 0.0;   // (the fingers' speed back down, 1.8.9.7 MotionFeel.h)
            MSBAnimateWithVelocity(0.34, 0, 0.84, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ t.transform = CGAffineTransformIdentity; l.alpha = 1; }, nil);
            break;
        }
        default: break;
    }
}
static void DMMSWDragPan(UIPanGestureRecognizer *g) {
    switch (g.state) {
        case UIGestureRecognizerStateBegan: {
            if (!gMSWRoot) return;
            CGPoint now = [g locationInView:gMSWRoot], tr = [g translationInView:gMSWRoot];
            CGPoint start = CGPointMake(now.x - tr.x, now.y - tr.y);
            DMMSWTile *t = DMMSWTileAt(start);
            gMSWFlickBeganAt = CACurrentMediaTime();
            if (DMMSWDragAllowed(t)) DMMSWDragStart(t, start, now);
            break;
        }
        case UIGestureRecognizerStateChanged:
            if (!gMSWDragTile || !gMSWRoot) return;
            gMSWDragAt = [g locationInView:gMSWRoot];
            DMMSWDragTargetUpdate();
            DMMSWDragFrame();
            break;
        case UIGestureRecognizerStateEnded:
            if (gMSWDragTile && gMSWRoot && DMMSWFlickEnd(g)) break;   // (Swipe Up to Quit: a flick up, not a drag)
            if (gMSWDragTile && gMSWRoot) DMMSWDragEnd([g locationInView:gMSWRoot], NO);
            break;
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
            if (gMSWDragTile) DMMSWDragEnd(gMSWDragAt, YES);
            break;
        default:
            break;
    }
}

// ---- memory: the kept pictures go under memory pressure (audit M-5) ----
// Each desktop left keeps its picture (its thumbnail in the strip, the slide's picture of it) and each window that went away keeps one (cut out of
// its desktop's picture, or its own): render-server images of the screen's size -- ~16 MB each on the M1 (docs/native-engine-notes.md 18(f)) --,
// held by backboardd for as long as SpringBoard runs. When the system warns of memory pressure (UIKit's memory warning, and the kernel's pressure
// level through a dispatch memory-pressure source: warning or critical) they are let go -- the ones a slide or the open view shows right now stay
// with that view until it goes -- and are made again when needed: a desktop without its picture is drawn from its parts (its wallpaper, its
// windows' pictures or their app icons: DMMSWComposedDesktop / DMMSWDeskPicture), and its picture is taken again the next time it is left.
static void DMMSWSMFreePictures(void);   // (MacSwitcherSM.h: Stage Manager's own -- the Home Screen's picture of an empty desktop)
static NSUInteger gMSWFreedTimes = 0;
static void DMMSWFreePictures(NSString *why) {
    NSUInteger desks = gMSWShots.count, wins = gMSWWinShots.count;
    BOOL lift = gMSWLiftPic != nil && !gMSWLiftPic.superview, open = gMSWOpenShot != nil && !gMSWOpen;
    [gMSWShots removeAllObjects]; [gMSWShotSet removeAllObjects]; [gMSWWinShots removeAllObjects];
    if (lift) gMSWLiftPic = nil;
    if (open) DMMSWOpenShotDrop();
    DMMSWSMFreePictures();
    gMSWFreedTimes++;
    DM_FEATURE_MARK("mac-switcher-memory-pressure");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: pictures let go -- %lu desktop(s), %lu window(s)%@%@ (drawn again when needed)", why, (unsigned long)desks, (unsigned long)wins, lift ? @", the gesture's" : @"", open ? @", the view's" : @""]);
}
static void DMMSWWatchMemory(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMMSWFreePictures(@"UIKit's memory warning"); }];
    static dispatch_source_t src;
    src = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0, DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL, dispatch_get_main_queue());
    if (!src) { DMLog(@"[macswitcher] no memory-pressure source here: UIKit's memory warning only"); return; }
    dispatch_source_set_event_handler(src, ^{ unsigned long level = dispatch_source_get_data(src); DMMSWFreePictures((level & DISPATCH_MEMORYPRESSURE_CRITICAL) ? @"memory pressure (critical)" : @"memory pressure (warning)"); });
    dispatch_resume(src);
}

// ---- iPadOS's own App Switcher, this once (Apple menu > Show App Switcher) ----
// Owner's design (4 Oct; replaces 3 Oct's, where the row switched the Mac Switcher off -- found confusing): the row opens iPadOS's App Switcher ONE
// time and the Mac Switcher stays on; nothing is written. From the request until that switcher has gone, every takeover stands aside so it shows,
// is used and closes the way iPadOS has it (a swipe up, the Home button, a card picked, a hold inside it): the hold's fly-in and lift
// (DMMSWGesturesOn), the desktop slide's tracker (armed only with the gestures on), the completion safety net and the Home button's double press
// (MacSwitcherButton.h). Then the next hold or double press is the Mac Switcher's again. The stock switcher never comes by itself: only this request
// lets it through, and only until it has closed.
static CFTimeInterval gMSWStockAskedAt = 0;   // (the menu asked for iPadOS's switcher: the takeovers stand aside from then until it has gone)
static BOOL gMSWStockSeen = NO;               // (it has come up)
static int gMSWStockGoneTicks = 0;            // (ticks without it since it came up: two in a row = gone, a one-tick gap in its state never ends it)
static BOOL DMMSWStockOnce(void) { return gMSWStockAskedAt > 0; }
static void DMMSWStockEnd(NSString *why) {
    gMSWStockAskedAt = 0; gMSWStockSeen = NO; gMSWStockGoneTicks = 0;
    DMLog([NSString stringWithFormat:@"[macswitcher] iPadOS's App Switcher (from the menu) %@: the hold and the Home button's double press are the Mac Switcher's again", why]);
}
// The tick (DMMSWTick): when it came up, and when it has gone (or never came: the request was not taken, 2 s).
static void DMMSWStockTick(void) {
    if (!gMSWStockAskedAt) return;
    if (DMSwitcherVisible()) {
        gMSWStockGoneTicks = 0;
        if (!gMSWStockSeen) { gMSWStockSeen = YES; DMLog([NSString stringWithFormat:@"[macswitcher] iPadOS's App Switcher is up (from the menu, %.0f ms after the request): it is iPadOS's until it closes", (CACurrentMediaTime() - gMSWStockAskedAt) * 1000]); }
        return;
    }
    if (gMSWStockSeen) { if (++gMSWStockGoneTicks >= 2) DMMSWStockEnd(@"has closed"); }
    else if (CACurrentMediaTime() - gMSWStockAskedAt > 2.0) DMMSWStockEnd(@"did not come up");
}

// The tick (StatusBar.x's watcher): the view goes when the App Switcher or the Lock Screen comes up or the switch goes off; a turn lays it out again.
// A turn: the thumbnails go at once (measured mid-turn they came out sideways: the engine's windows turn after the screen does) and the view is
// laid out again once the screen has kept its shape for 0.8 s.
static void DMMSWKeysRefresh(void);
static void DMMSWSMApplyDisplays(void);   // (MacSwitcherSM.h: the other displays' records follow what they show)
static void DMMSWDeskShotsDrop(void) { [gMSWShots removeAllObjects]; [gMSWShotSet removeAllObjects]; }
static void DMMSWStyleWatch(void) {   // (Light / Dark switched: the kept pictures of the other desktops and their windows are in the old one, 702)
    static UIUserInterfaceStyle last = UIUserInterfaceStyleUnspecified;
    UIUserInterfaceStyle now = [UIScreen mainScreen].traitCollection.userInterfaceStyle;
    if (now == last || gMSWSwitching) return;
    BOOL first = last == UIUserInterfaceStyleUnspecified;
    last = now;
    if (!first && (gMSWShots.count || gMSWWinShots.count)) DMMSWFreePictures(@"Light / Dark switched");
}
static void DMMSWTick(void) {
    DMMSWStyleWatch();
    DMMSWStockTick();   // (iPadOS's own App Switcher asked for from the menu: is it still up)
    DMMSWKeysRefresh();   // (the Control-arrows SpringBoard is to get: registered again when that changes)
    // (1.8.7: no session runs -- the iPad's model in use again; a display's view asked for while one ran opens now, if asked within 5 s)
    if (DMMSWSessionIdle()) {
        if (!DMMSWIsMain()) DMMSWUse(gMSWMain, @"the session on another display ended");
        DMMSWModel *p = gMSWPendingOpen; NSString *why = gMSWPendingWhy;
        gMSWPendingOpen = nil; gMSWPendingWhy = nil;
        if (p && gMSWOn && CACurrentMediaTime() - gMSWPendingAt < 5.0 && DMMSWUse(p, why)) { DMMSWOpenNow([NSString stringWithFormat:@"%@, asked while busy", why]); return; }
    }
    if (!gMSWSwitching && DMMSWIsMain()) DMMSWApply();   // (desktops: cheap with one desktop and nothing away; the iPad's, while no other display's session runs)
    if (DMMSWSessionIdle() && DMSMEngine()) DMMSWSMApplyDisplays();   // (1.8.7: each other display's desktops, while no session runs)
    if (gMSWTrack) DMMSWTrackTick();
    if (gMSWLiftPic && !gMSWLiftPic.superview && CACurrentMediaTime() - gMSWLiftPicAt > 2.5 && !DMMSWGestureAlive(gMSWLiftPicGesture)) gMSWLiftPic = nil;   // (nothing took the gesture's picture)
    if (!gMSWOpen || gMSWClosing) return;
    if (!gMSWOn || (DMSwitcherVisible() && !DMMSWGestureGrace()) || DMCoverSheetShown()) { DMLog(@"[macswitcher] the App Switcher / Lock Screen came up or the switch went off: closed"); DMMSWClose(nil, NO); return; }
    CFTimeInterval now = CACurrentMediaTime();
    if (DMMSWTurnedSinceBuilt()) {
#if DEBUG
        if (DMTestFlag("/tmp/msw-oldturn")) {   // (test: the first build's behaviour, laid out again at once, mid-turn -- the 3 Oct stall hunt)
            DMLog(@"[macswitcher] (msw-oldturn) the screen turned: laid out again at once");
            DMMSWDropContent(); DMMSWBuild(NO);
            return;
        }
#endif
        if (!gMSWTurnAt) DMLog([NSString stringWithFormat:@"[macswitcher] the screen is turning: %lu thumbnails let go until it settles", (unsigned long)DMMSWDropContent()]);
        else DMMSWDropContent();
        gMSWTurnAt = now;
        DMMSWOpenShotTurned();   // (245c: the view's picture of the desktop under it, of the screen before the turn)
        DMMSWBuildRoot();   // (the background alone meanwhile; its size is the new one)
        return;
    }
    if (gMSWTurnAt && now - gMSWTurnAt > 0.8) {
        gMSWTurnAt = 0;
        DMMSWDropContent();
        DMMSWBuild(NO);
        DMLog([NSString stringWithFormat:@"[macswitcher] the screen has turned: laid out again (%lu windows, root %@)", (unsigned long)gMSWTiles.count, NSStringFromCGSize(gMSWBuiltSize)]);
    }
}
// The screen went off (StatusBar.x, DMCloseOverlaysForScreenOff).
static void DMMSWScreenOff(void) { if (DMMSWIsOpen()) { DMLog(@"[macswitcher] the screen went off: closed"); DMMSWClose(nil, NO); } }

// ---- iPadOS's own App Switcher, on purpose (Apple menu > Show App Switcher) ----
// iPadOS 15: SBMainSwitcherViewController -toggleMainSwitcherNoninteractivelyWithSource:animated:; 16/17: the coordinator's per-scene call; 18: the
// main scene's switcher controller's -toggleMainSwitcherWithSource:animated: (StatusBar.x DMToggleMainSwitcher18). Only opened when no switcher is
// showing (it is a toggle). YES when it was asked.
static BOOL DMMSWAppSwitcherAvailable(void) {
    if (DMMSWHasMethod(objc_getClass("SBMainSwitcherViewController"), @"toggleMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) return YES;
    if (DMMSWHasMethod(objc_getClass("SBMainSwitcherControllerCoordinator"), @"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:", @"B@:qB@")) return YES;
    return DMToggleMainSwitcher18(NO, 1, NULL);
}
static BOOL DMMSWShowAppSwitcher(void) {
    if (DMSwitcherVisible()) { DMLog(@"[macswitcher] Show App Switcher: it is already showing"); return NO; }
    // (this once, the Mac Switcher stays on: the takeovers stand aside until it has gone -- DMMSWStockOnce, above; set before the request, so a
    //  gesture or press already under way while it opens is iPadOS's too)
    if (DMMSWIsOpen()) DMMSWClose(nil, NO);   // (a window dropped onto another desktop still landing finishes first, DMMSWDropContent)
    gMSWStockAskedAt = CACurrentMediaTime(); gMSWStockSeen = NO; gMSWStockGoneTicks = 0;
    DM_FEATURE_MARK("mac-switcher-stock-once");
    DMLog(@"[macswitcher] Show App Switcher: iPadOS's own switcher this once, the Mac Switcher stays on");
    BOOL ok = NO;
    @try {
        Class vc = objc_getClass("SBMainSwitcherViewController");
        if (DMMSWHasMethod(vc, @"toggleMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) {
            id c = DMSwitcherController();
            if ([c isKindOfClass:vc]) ok = ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(c, NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:"), 1, YES);
        } else if (DMMSWHasMethod(objc_getClass("SBMainSwitcherControllerCoordinator"), @"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:", @"B@:qB@")) {
            id co = DMSwitcherController();
            id scene = DMStatusBarWindow().windowScene;
            if ([co isKindOfClass:objc_getClass("SBMainSwitcherControllerCoordinator")] && [scene isKindOfClass:[UIWindowScene class]])
                ok = ((BOOL (*)(id, SEL, long long, BOOL, id))objc_msgSend)(co, NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:"), 1, YES, scene);
        } else DMToggleMainSwitcher18(YES, 1, &ok);   // (iPadOS 18)
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] Show App Switcher failed: %@", e]); ok = NO; }
    DMLog([NSString stringWithFormat:@"[macswitcher] Show App Switcher: %@", ok ? @"asked" : @"not possible here"]);
    if (!ok) DMMSWStockEnd(@"was not asked for");
    return ok;
}

// 1.8.7 commit 16: the App Switcher of another display (the TV's Apple menu): that display's own -- 16 / 17 the coordinator's per-scene call with its
// window scene, 18 its scene's own switcher controller (-toggleMainSwitcherWithSource:animated:, as DMToggleMainSwitcher18 asks the iPad's; the TV's
// switcher controller is there, the S3 reading). Each call's shape checked; none there: the row is disabled. nil: the iPad's, as before.
static id DMMSWSwitcherOf(UIScreen *s, SEL *how) {   // (the object to ask and its toggle, for another display's scene)
    UIWindowScene *scene = s ? DMSceneLayerSceneOf(s) : nil;
    if (!scene) return nil;
    Class co = objc_getClass("SBMainSwitcherControllerCoordinator");
    if (DMMSWHasMethod(co, @"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:", @"B@:qB@")) { id c = DMSwitcherController(); if ([c isKindOfClass:co]) { *how = NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:"); return c; } return nil; }
    id coord = DMSMCoordinator();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (!coord || ![coord respondsToSelector:forScene] || !DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return nil;
    id ctl = nil; @try { ctl = ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene); } @catch (id e) { ctl = nil; }
    if (!ctl || !DMMSWHasMethod(object_getClass(ctl), @"toggleMainSwitcherWithSource:animated:", @"B@:qB")) return nil;
    *how = NSSelectorFromString(@"toggleMainSwitcherWithSource:animated:");
    return ctl;
}
static BOOL DMMSWAppSwitcherAvailableOn(UIScreen *s) {
    if (!s || s == [UIScreen mainScreen]) return DMMSWAppSwitcherAvailable();
    SEL how = NULL;
    return DMSMEngine() && DMMSWSwitcherOf(s, &how) != nil;
}
static BOOL DMMSWShowAppSwitcherOn(UIScreen *s) {
    if (!s || s == [UIScreen mainScreen]) return DMMSWShowAppSwitcher();
    if (DMSwitcherVisible()) { DMLog(@"[macswitcher] Show App Switcher (the other display): an App Switcher is already showing"); return NO; }
    SEL how = NULL;
    id target = DMSMEngine() ? DMMSWSwitcherOf(s, &how) : nil;
    if (!target) { DMLog(@"[macswitcher] Show App Switcher (the other display): not possible there"); return NO; }
    if (DMMSWIsOpen()) DMMSWClose(nil, NO);
    gMSWStockAskedAt = CACurrentMediaTime(); gMSWStockSeen = NO; gMSWStockGoneTicks = 0;   // (this once iPadOS's own: the takeovers stand aside, as on the iPad)
    DM_FEATURE_MARK("msw-tv-stock-once");
    BOOL ok = NO;
    @try {
        if (how == NSSelectorFromString(@"toggleMainSwitcherWithSource:animated:")) ok = ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(target, how, 1, YES);
        else ok = ((BOOL (*)(id, SEL, long long, BOOL, id))objc_msgSend)(target, how, 1, YES, DMSceneLayerSceneOf(s));
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] Show App Switcher (the other display) failed: %@", e]); ok = NO; }
    DMLog([NSString stringWithFormat:@"[macswitcher] Show App Switcher on the other display (%@): %@", NSStringFromSelector(how), ok ? @"asked" : @"not taken"]);
    if (!ok) DMMSWStockEnd(@"was not asked for");
    return ok;
}

// ---- iPadOS's own App Switcher never comes by another way while the Mac Switcher is on (audit M-4) ----
// The gestures and the Home button's double press are taken over at their source (above; MacSwitcherButton.h). Every other way asks SpringBoard's
// switcher controller directly: AssistiveTouch's App Switcher (its menu or a custom action), Back Tap, Voice Control's "Open App Switcher" and
// Switch Control (through the accessibility server, -[AXSpringBoardServerHelper openAppSwitcherWithServerInstance:]) and the keyboard's shortcut
// (-[SpringBoard _handleOpenAppSwitcherShortcut:], Globe-Up). They end in the controller's noninteractive toggle / activate -- iPadOS 15:
// SBMainSwitcherViewController's; 16 / 17: SBMainSwitcherControllerCoordinator's and the per-display SBSwitcherController's toggle --, taken over
// here: the Mac Switcher opens instead (or closes, as a second press of the same key does). They go through unchanged with the Mac Switcher off,
// while iPadOS's switcher asked for from the Apple menu is on its way or up (DMMSWStockOnce: the one deliberate way in), while a switcher shows
// already (a toggle then closes it, as always) and on the Lock Screen.
#if DEBUG
static NSString *DMMSWProbeStackN(int n);   // (debug, below)
#endif
static BOOL DMMSWGesturesOn(void);   // (the gestures section: the switch on, not on the Lock Screen, not iPadOS's switcher this once)
static BOOL DMMSWStockAskTakenOver(NSString *how) {
    if (!DMMSWGesturesOn() || DMSwitcherVisible()) return NO;
    DM_FEATURE_MARK("mac-switcher-stock-paths");
#if DEBUG
    DMLog([NSString stringWithFormat:@"[macswitcher] %@: the Mac Switcher instead of iPadOS's App Switcher%@", how, DMTestFlag("/tmp/msw-wsprobe") ? DMMSWProbeStackN(12) : @""]);
#endif
    NSString *h = [how copy];
    DMMSWAsync(^{ DMMSWOpen(h); });   // (after the caller's own handling: a toggle, as the Home button's double press)
    return YES;
}
static BOOL (*o_MSWSwToggle)(id, SEL, long long, BOOL), (*o_MSWSwActivate)(id, SEL, long long, BOOL), (*o_MSWSwToggleScene)(id, SEL, long long, BOOL, id);
static BOOL (*o_MSWSwToggleDisplay)(id, SEL, long long, BOOL), (*o_MSWSwActivateCo)(id, SEL, long long, BOOL);
static BOOL DMMSWSwToggle(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (toggle, source %lld)", source]) || o_MSWSwToggle(self, _cmd, source, animated); }
static BOOL DMMSWSwActivate(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (activate, source %lld)", source]) || o_MSWSwActivate(self, _cmd, source, animated); }
static BOOL DMMSWSwToggleScene(id self, SEL _cmd, long long source, BOOL animated, id scene) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (toggle, source %lld)", source]) || o_MSWSwToggleScene(self, _cmd, source, animated, scene); }
static BOOL DMMSWSwToggleDisplay(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (a display's toggle, source %lld)", source]) || o_MSWSwToggleDisplay(self, _cmd, source, animated); }
static BOOL DMMSWSwActivateCo(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (activate, source %lld)", source]) || o_MSWSwActivateCo(self, _cmd, source, animated); }
// (iPadOS 18: the per-scene SBSwitcherController's -toggleMainSwitcherWithSource:animated: / -activateMainSwitcherWithSource:animated:, B28@0:8q16B24
//  on 18.5 -- the noninteractive ones above are gone there)
static BOOL (*o_MSWSwToggle18)(id, SEL, long long, BOOL), (*o_MSWSwActivate18)(id, SEL, long long, BOOL);
static BOOL DMMSWSwToggle18(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (a scene's toggle, source %lld)", source]) || o_MSWSwToggle18(self, _cmd, source, animated); }
static BOOL DMMSWSwActivate18(id self, SEL _cmd, long long source, BOOL animated) { return DMMSWStockAskTakenOver([NSString stringWithFormat:@"the App Switcher asked for (a scene's activate, source %lld)", source]) || o_MSWSwActivate18(self, _cmd, source, animated); }
static NSString *gMSWDiagStock = @"-";   // (which of them were hooked: the diagnostic record)
static void DMMSWHookStockPaths(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class vc = objc_getClass("SBMainSwitcherViewController"), co = objc_getClass("SBMainSwitcherControllerCoordinator"), sc = objc_getClass("SBSwitcherController");
    NSMutableArray *in = [NSMutableArray array];
    if (DMMSWHasMethod(vc, @"toggleMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) { MSHookMessageEx(vc, NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:"), (IMP)DMMSWSwToggle, (IMP *)&o_MSWSwToggle); [in addObject:@"vc-toggle"]; }
    if (DMMSWHasMethod(vc, @"activateMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) { MSHookMessageEx(vc, NSSelectorFromString(@"activateMainSwitcherNoninteractivelyWithSource:animated:"), (IMP)DMMSWSwActivate, (IMP *)&o_MSWSwActivate); [in addObject:@"vc-activate"]; }
    if (DMMSWHasMethod(co, @"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:", @"B@:qB@")) { MSHookMessageEx(co, NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:"), (IMP)DMMSWSwToggleScene, (IMP *)&o_MSWSwToggleScene); [in addObject:@"co-toggle"]; }
    if (DMMSWHasMethod(co, @"activateMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) { MSHookMessageEx(co, NSSelectorFromString(@"activateMainSwitcherNoninteractivelyWithSource:animated:"), (IMP)DMMSWSwActivateCo, (IMP *)&o_MSWSwActivateCo); [in addObject:@"co-activate"]; }
    if (DMMSWHasMethod(sc, @"toggleMainSwitcherNoninteractivelyWithSource:animated:", @"B@:qB")) { MSHookMessageEx(sc, NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:"), (IMP)DMMSWSwToggleDisplay, (IMP *)&o_MSWSwToggleDisplay); [in addObject:@"sc-toggle"]; }
    else if (DMMSWHasMethod(sc, @"toggleMainSwitcherWithSource:animated:", @"B@:qB")) {   // (iPadOS 18: the renamed per-scene calls; asked only where the noninteractive one is gone)
        MSHookMessageEx(sc, NSSelectorFromString(@"toggleMainSwitcherWithSource:animated:"), (IMP)DMMSWSwToggle18, (IMP *)&o_MSWSwToggle18); [in addObject:@"sc-toggle18"];
        if (DMMSWHasMethod(sc, @"activateMainSwitcherWithSource:animated:", @"B@:qB")) { MSHookMessageEx(sc, NSSelectorFromString(@"activateMainSwitcherWithSource:animated:"), (IMP)DMMSWSwActivate18, (IMP *)&o_MSWSwActivate18); [in addObject:@"sc-activate18"]; }
    }
    gMSWDiagStock = in.count ? [in componentsJoinedByString:@"+"] : @"none";
    DMLog([NSString stringWithFormat:@"[macswitcher] iPadOS's App Switcher asked for directly (accessibility, keyboard): %@", in.count ? [NSString stringWithFormat:@"the Mac Switcher instead (%@)", gMSWDiagStock] : @"no switcher toggle of the expected kind here -- those ways stay iPadOS's"]);
}

// ---- keys: Esc closes (SpringBoard's own key handler: UIKeyCommands in its windows never fire, see NativeWindow.h) ----
static void (*o_MSWPressesBegan)(id, SEL, NSSet *, UIPressesEvent *);
static void DMMSWPressesBegan(id self, SEL _cmd, NSSet<UIPress *> *presses, UIPressesEvent *event) {
    static BOOL inside = NO;
#if DEBUG
    if (DMTestFlag("/tmp/msw-keylog")) for (UIPress *p in presses) DMLog(DMKeyLogHides(p) ? @"[mswkey] SpringBoard press: a typed key (a text input has the typing)" : [NSString stringWithFormat:@"[mswkey] SpringBoard press: key 0x%lx modifiers 0x%llx \"%@\" (view open %d)", (long)p.key.keyCode, (unsigned long long)p.key.modifierFlags, p.key.charactersIgnoringModifiers, gMSWOpen]);
#endif
    if (!inside && gMSWOpen && !gMSWClosing) {
        inside = YES;
        BOOL esc = NO;
        for (UIPress *p in presses) if (p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) esc = YES;
        if (esc) DMLog(@"[macswitcher] Esc: closed");
        if (esc) DMMSWClose(nil, YES);
        inside = NO;
        if (esc) return;
    }
    o_MSWPressesBegan(self, _cmd, presses, event);
}
// ---- Control-arrows, as on a Mac (a hardware keyboard): Control-Left / Control-Right bring the desktop on that side with the same slide -- pressed
// while a slide runs, it goes on from where it is (DMMSWSideRequest) --, Control-Up opens the Mac Switcher (pressed again: closes it, as Mission
// Control's key does). They are key commands of SpringBoard's own, next to its system shortcuts (-[SpringBoard keyCommands]: Command-Tab,
// Command-Space, Globe-H ...). Left / Right only while there is more than one desktop (with one, the keys stay the app's: a terminal's word
// jumps, a text field's line start / end); Up while the Mac Switcher is on. None while iPadOS's own switcher is asked for from the Apple menu, on
// the Lock Screen, with the Mac Switcher off, or while Settings records a shortcut (so the recorder gets them: review 1.8.7). One that one of
// your own shortcuts is on is yours (1.8.7, common/KeyboardChords.h): left out of the list, its own key command or the app's check has it.
static NSArray *(*o_MSWKeyCommands)(id, SEL);
static NSArray<UIKeyCommand *> *gMSWKeyCmds;   // Control-Left, Control-Right, Control-Up
// What the key commands offer now: 0 none, 1 Control-Up, 2 all three. One answer for SpringBoard's -keyCommands (DMMSWKeyCommands) and the
// registration refresh (DMMSWKeysRefresh): none while iPadOS's own switcher is up by a way the Mac Switcher did not take over -- e.g. opened during
// a Guided Access session that has ended since: a Control-arrow switched the desktops under it (1.4 logic test); the hook still listed the arrows
// then and a re-registration by UIKit delivered one (the re-check). DMMSWOpen stands aside the same way.
// 1.8.7: the desktops Control-Left / Control-Right switch now (MSWDisplays.h MSWDispArrowsOn): the keys' display's (DMMSWKeysScreen) with two or
// more; another display's with one, between sessions: the iPad's with two or more, as 1.8.6 switched the iPad's whichever display the app with the
// keyboard was on; else none -- the keys are not offered and stay the app's. They were offered while any display had two desktops and then taken
// from the app for nothing on a display with one (the TV's one desktop with the iPad's two: 1.8.6 switched the iPad's; 1.8.7 review). *on: the
// other display's screen when its desktops are the ones (nil: the iPad's); *why: the keys' rule's answer.
static DMMSWModel *DMMSWArrowsModel(UIScreen **onOut, NSString **why) {
    UIScreen *on = DMMSWKeysScreen(why);
    DMMSWModel *om = on && DMSMEngine() && DMMSWDesktopsHere() ? DMMSWModelOfScreen(on, NO) : nil;
    int a = MSWDispArrowsOn(on != nil, DMMSWSessionIdle(), om ? om->desks.count : 0, DMMSWDesktopsHere() ? gMSWMain->desks.count : 0);
    if (onOut) *onOut = a == 1 ? on : nil;
    if (a == 0 && on && why) *why = [NSString stringWithFormat:@"%@; one desktop there: the iPad's", *why ?: @"?"];
    return a == 1 ? om : a == 0 ? gMSWMain : nil;
}
static int DMMSWKeysWanted(void) {
    if (!DMMSWGesturesOn() || (DMSwitcherVisible() && !DMMSWGestureGrace())) return 0;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15DeskArrows()) return 2;   // (the external display's own desktops)
#endif
    return DMMSWArrowsModel(NULL, NULL) ? 2 : 1;
}
// Control-Left (0), -Right (1), -Up (2): one of your own shortcuts is on it.
static BOOL DMMSWKeyYours(NSUInteger i) {
    static const long usages[3] = { kMSBDCSHIDLeft, kMSBDCSHIDRight, kMSBDCSHIDUp };
    return i < 3 && MSBDKCYoursTakes(&gKCYours, usages[i], kMSBDModControl);
}
static int DMMSWKeysYoursBits(void) { return (DMMSWKeyYours(0) ? 1 : 0) | (DMMSWKeyYours(1) ? 2 : 0) | (DMMSWKeyYours(2) ? 4 : 0); }
static NSArray *DMMSWKeyCommands(id self, SEL _cmd) {
    NSArray *orig = o_MSWKeyCommands(self, _cmd);
    int want = gMSWKeyCmds.count == 3 ? DMMSWKeysWanted() : 0;
    if (!want || DMCSRecording()) return orig;
    NSMutableArray *all = [NSMutableArray arrayWithArray:[orig isKindOfClass:[NSArray class]] ? orig : @[]];
    if (want == 2) { if (!DMMSWKeyYours(0)) [all addObject:gMSWKeyCmds[0]]; if (!DMMSWKeyYours(1)) [all addObject:gMSWKeyCmds[1]]; }
    if (!DMMSWKeyYours(2)) [all addObject:gMSWKeyCmds[2]];
    return all;
}
// SpringBoard gets the keys its key commands name, whichever app has the keyboard, because UIKit registers that list with backboardd
// (-[UIApplication _updateSerializableKeyCommandsForResponder:], read on the M1: the responder chain's key commands -> BKSHIDEventKeyCommandsRegistration
// per deferring environment, -registerKeyCommands:) -- only when its first responder changes. So the list stayed as it was registered: back to one
// desktop, Control-Left / Control-Right still went to SpringBoard and no app got them (M1 7 Oct). When what we offer changes (DMMSWTick, 4 times a
// second: the desktops, the switch, the Lock Screen, iPadOS's switcher this once) the registration is made again (a nil responder: always).
static int gMSWKeysOffered = -1;   // (0 none, 1 Control-Up, 2 all three; with the ones yours have, DMMSWKeysYoursBits, from bit 4; bit 8: Settings records)
static void DMMSWKeysRefresh(void) {
    if (gMSWKeyCmds.count != 3) return;
    int want = DMMSWKeysWanted() | (DMMSWKeysYoursBits() << 4) | (DMCSRecording() ? 1 << 8 : 0);
    if (want == gMSWKeysOffered) return;
    gMSWKeysOffered = want;   // (also the first look: the hook may have come after UIKit's first registration at start)
    UIApplication *app = [UIApplication sharedApplication];
    SEL upd = NSSelectorFromString(@"_updateSerializableKeyCommandsForResponder:");
    if (!DMMSWHasMethod(object_getClass(app), @"_updateSerializableKeyCommandsForResponder:", @"v@:@")) return;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(app, upd, nil); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] the key commands' registration refused: %@", e.reason]); return; }
    DMLog([NSString stringWithFormat:@"[macswitcher] key commands registered again: %@%@", (want & 256) ? @"none (Settings records a shortcut)" : (want & 15) == 2 ? @"Control-Left / Control-Right / Control-Up" : (want & 15) == 1 ? @"Control-Up" : @"none",
                                     !(want & 256) && (want >> 4) ? [NSString stringWithFormat:@" (but yours: %d)", want >> 4] : @""]);
}
static void DMMSWControlKey(id self, SEL _cmd, id sender) {
    NSString *name = NSStringFromSelector(_cmd);
    NSInteger side = [name isEqualToString:@"dm_mswControlLeft:"] ? -1 : [name isEqualToString:@"dm_mswControlRight:"] ? 1 : 0;
    NSString *key = side < 0 ? @"Control-Left" : side > 0 ? @"Control-Right" : @"Control-Up";
    if (!DMMSWGesturesOn() || DMCSRecording()) return;   // (Settings records a shortcut: a registration not yet made again)
    if (DMMSWKeyYours(side < 0 ? 0 : side > 0 ? 1 : 2)) return;   // (one of your own shortcuts: its key command runs it; a registration not yet made again)
    if (DMSwitcherVisible() && !DMMSWGestureGrace()) { DMLog([NSString stringWithFormat:@"[macswitcher] %@: iPadOS's App Switcher is up -- nothing switches under it", key]); return; }
    DM_FEATURE_MARK("mac-switcher-control-keys");
#if MSBD_EXT15
    if (DM_EXT15 && side && MSBExt15DeskArrows()) { MSBExt15DeskStep(side, key); return; }   // (the pointer is on the external display: its own desktops)
#endif
    // (1.8.7: on the display the keys are for -- the session's, the keyboard focus's, the pointer's last, else the iPad's: DMMSWKeysScreen;
    //  Control-Left / Right: the desktops DMMSWArrowsModel gives -- that display's with two or more, else the iPad's with two or more)
    NSString *why = nil;
    if (!side) {
        UIScreen *on = DMMSWKeysScreen(&why);
        if (on) DM_FEATURE_MARK("msw-tv-keys");
        DMLog([NSString stringWithFormat:@"[macswitcher] Control-Up: the Mac Switcher%@", on ? [NSString stringWithFormat:@" on the other display (%@)", why] : @""]); DMMSWOpenOn(on, @"Control-Up"); return;
    }
    UIScreen *on = nil;
    DMMSWModel *m = DMMSWArrowsModel(&on, &why);
    if (!m) { DMMSWKeysRefresh(); return; }   // (no desktops for them now -- the focus or the pointer moved since they were offered: offered again, the app's)
    if (on) DM_FEATURE_MARK("msw-tv-keys");
    if (m != DMMSWM() && !DMMSWUse(m, key)) return;
    if (on) DMLog([NSString stringWithFormat:@"[macswitcher] %@ on the other display (%@)", key, why]);
    else if ([why rangeOfString:@"; one desktop there"].location != NSNotFound) DMLog([NSString stringWithFormat:@"[macswitcher] %@ on the iPad (%@)", key, why]);
    if (gMSWOpen && gMSWSwitching) return;   // (the view is fading over a slide already)
    DMMSWSideRequest(side, 0, side < 0 ? @"Control-Left" : @"Control-Right");
}
static void DMMSWHookKeys(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard");
    if (DMMSWHasMethod(sb, @"pressesBegan:withEvent:", @"v@:@@")) MSHookMessageEx(sb, @selector(pressesBegan:withEvent:), (IMP)DMMSWPressesBegan, (IMP *)&o_MSWPressesBegan);
    else DMLog(@"[macswitcher] SpringBoard's key handler differs: Esc is not hooked");
    if (DMMSWHasMethod(sb, @"keyCommands", @"@@:")) {
        NSArray *sels = @[@"dm_mswControlLeft:", @"dm_mswControlRight:", @"dm_mswControlUp:"], *inputs = @[UIKeyInputLeftArrow, UIKeyInputRightArrow, UIKeyInputUpArrow];
        NSMutableArray *cmds = [NSMutableArray array];
        for (NSUInteger i = 0; i < sels.count; i++) {
            class_addMethod(sb, NSSelectorFromString(sels[i]), (IMP)DMMSWControlKey, "v@:@");
            UIKeyCommand *c = [UIKeyCommand keyCommandWithInput:inputs[i] modifierFlags:UIKeyModifierControl action:NSSelectorFromString(sels[i])];
            SEL prio = NSSelectorFromString(@"setWantsPriorityOverSystemBehavior:");   // (iPadOS 15+: before a text field's own arrow handling)
            if ([c respondsToSelector:prio]) ((void (*)(id, SEL, BOOL))objc_msgSend)(c, prio, YES);
            if (c) [cmds addObject:c];
        }
        gMSWKeyCmds = cmds;
        MSHookMessageEx(sb, @selector(keyCommands), (IMP)DMMSWKeyCommands, (IMP *)&o_MSWKeyCommands);
        DMLog(@"[macswitcher] Control-Left / Control-Right / Control-Up: SpringBoard's key commands");
    } else DMLog(@"[macswitcher] SpringBoard has no key commands of its own here: no Control-arrows");
}

// ==== the gestures ====
// SpringBoard decides what a bottom-edge swipe, a four-finger swipe and a trackpad swipe mean -- all one pipeline, the probes below showed --
// through SBHomeGestureSwitcherModifier (destination 0 stay, 1 previous app, 2 next app, 3 App Switcher, 4 Home). Two things make a difference
// (found by reading SpringBoard on this device, 3 Oct; round 1 only touched the lift-off and so the App Switcher still flew in and a side swipe
// still switched apps):
//  1. The stock App Switcher's cards fly in DURING the hold, before any lift-off hook can act: the modifier goes into multitasking
//     (_inMultitasking) once -_hasPausedEnoughForFlyIn says so, and its cards come in. That state is SpringBoard's own and stays so -- it is
//     part of its decision (DMMSWVisible) --; while the feature is on, only what the gesture drags is drawn in multitasking, so no stock card
//     ever spreads. The destination the gesture ends at is computed by a SEPARATE object (SBHomeGestureFinalDestinationSwitcherModifier) and
//     reaches 3, which we act on.
//  2. A destination becomes an action in ONE place: -[SBHomeGestureSwitcherModifier _responseForActivatingFinalDestination:], which builds the
//     SBSwitcherTransitionRequest -- the App Switcher for 3, the PREVIOUS/NEXT APP'S LAYOUT for 1/2 (so a side swipe switches apps through the
//     request's app layout, not its environment mode: rewriting the mode alone, as round 1 did, left the app switch in place). Here that method
//     is given 0 (stay on the current layout: the app returns to where it was) for the destinations we take over, so SpringBoard never opens its
//     App Switcher and never switches app, and our own view / desktop slide runs instead.
//  - 3 (App Switcher): our Mac Switcher opens -- exactly where iPadOS would open its App Switcher, by SpringBoard's own speed and pause rule,
//    with Reduce Motion too (KT 3 Nov, 1.8.0: like the App Switcher; 1.7.8's hold rule and 1.7.9's Reduce Motion pause check are gone);
//  - 1 / 2 (side swipe) with more than one desktop: the desktop on that side slides in (none on that side: nothing happens); with one desktop,
//    the stock previous / next app, untouched;
//  - 0 and 4 (Home) are never touched; Control Center, Notification Center, Reachability and Slide Over are other recognisers, never here.
// Kill switch: the Settings switch is asked for every gesture (and, in debug builds only, the test flag /tmp/msb-noswitcher, DMTestFlag): off,
// SpringBoard's own behaviour goes through unchanged.
static CFTimeInterval gMSWTookOverAt = 0;   // (a gesture was just taken over: the completion safety net watches for a moment afterwards)
static __weak id gMSWHomeMod;               // (the gesture's home gesture modifier: SpringBoard's live final destination, for the tracker)
static BOOL gMSWTrackEnding = NO;          // (the followed gesture is ending: its lift-off activation is ours, "stay")
// (and while iPadOS's own App Switcher asked for from the Apple menu is opening or up: its swipes, holds and lifts are iPadOS's, DMMSWStockOnce)
// (a Guided Access session too: it keeps the iPad in one app and stops SpringBoard's own ways out -- its gestures, switcher, Home -- but knows
//  nothing of ours: the Mac Switcher's hold, side swipe, Control-arrows and the App Switcher paths it takes over stand aside, so the gestures are
//  SpringBoard's again, which Guided Access holds back. 1.3.7, audit M-7)
static BOOL DMMSWGesturesOn(void) { return gMSWOn && !DMTestFlag("/tmp/msb-noswitcher") && !DMCoverSheetShown() && !DMMSWStockOnce() && !MSBDGuidedAccessActive(); }
// Root cause 1: the stock cards in the hold. SpringBoard's multitasking (its fly-in, at a pause or a sharp slow-down) is part of its decision:
// once in, the swipe ends in the App Switcher however the finger goes on (15.6.1: a hold, then a flick up at 2400 pt/s; the final destination
// modifier said Home), so the Mac Switcher leaves that state alone -- 1.4 to 1.8.0 told SpringBoard the finger never paused, and those swipes
// went Home (mswnative, 4 Nov: 7 of 8 such rows, none with the Mac Switcher off). While the gesture is ours and in multitasking, the switcher
// draws only the app layout the gesture drags (its _selectedAppLayout, none over the Home Screen), so iPadOS's other cards never come in; a
// side swipe before that (the previous app's card coming in) is drawn as Apple has it.
static id (*o_MSWVisible)(id, SEL);
static Ivar gMSWMultiIv, gMSWSelIv;   // (SBHomeGestureSwitcherModifier's _inMultitasking, _selectedAppLayout: types checked, DMMSWHookGestures)
#if DEBUG
static void DMMSWProbeFlyIn(id modifier, BOOL stock);   // (the probes, below: when SpringBoard's own rule flies its cards in)
#endif
static id DMMSWVisible(id self, SEL _cmd) {
    gMSWHomeMod = self;
    id v = o_MSWVisible(self, _cmd);
    if (!*((const BOOL *)((const char *)(__bridge const void *)self + ivar_getOffset(gMSWMultiIv))) || !DMMSWGesturesOn() || ![v isKindOfClass:[NSSet class]]) return v;
    id dragged = object_getIvar(self, gMSWSelIv);
    return dragged && [(NSSet *)v containsObject:dragged] ? [NSSet setWithObject:dragged] : [NSSet set];
}
// Root cause 2: the one place a final destination becomes a transition request. The taken-over destinations are given 0 (stay); our action runs.
// With Reduce Motion on, SpringBoard runs the home gesture through SBReduceMotionHomeGestureSwitcherModifier instead (iPad 2, 16.7.7: Reduce Motion
// is on there, the hooks above never ran, and the stock App Switcher came up on a hold): its own -_responseForActivatingFinalDestination: (no
// fly-in there: the gesture goes to the App Switcher the moment it pauses) is taken over the same way, by the same code.
// The same hook serves Home Minimizes Windows (1.7.9, HomeAway.h), with the Mac Switcher on or off: SpringBoard's own activation is reached
// through a trampoline (DMMSWActOrig...) that sees the destination SpringBoard is finally given (after the takeover's "stay"), so a 4 there is
// the user's Home lift. Installed once by whichever needs it first (DMMSWHookActivation); the Mac Switcher's takeover acts only once its own
// hooks are in too (gMSWGestHooked: the fly-in, the completion's safety net).
static id (*o_MSWActivate)(id, SEL, long long), (*o_MSWActivateRM)(id, SEL, long long), (*o_MSWActivateCE)(id, SEL, long long);
static BOOL gMSWActHooked = NO, gMSWGestHooked = NO;
static id DMMSWActOrig(id self, SEL _cmd, long long dest) { if (dest == 4) DMHomeAwayLift(); return o_MSWActivate(self, _cmd, dest); }
static id DMMSWActOrigRM(id self, SEL _cmd, long long dest) { if (dest == 4) DMHomeAwayLift(); return o_MSWActivateRM(self, _cmd, dest); }
static id DMMSWActOrigCE(id self, SEL _cmd, long long dest) { if (dest == 4) DMHomeAwayLift(); return o_MSWActivateCE(self, _cmd, dest); }
static id DMMSWActivateWith(id self, SEL _cmd, long long dest, id (*orig)(id, SEL, long long));
static id DMMSWActivate(id self, SEL _cmd, long long dest) { return DMMSWActivateWith(self, _cmd, dest, DMMSWActOrig); }
static id DMMSWActivateRM(id self, SEL _cmd, long long dest) { return DMMSWActivateWith(self, _cmd, dest, DMMSWActOrigRM); }
// iPadOS 17+ with Stage Manager on: the home gesture's decisions are SBContinuousExposeHomeGestureSwitcherModifier's own -- a sibling of
// SBHomeGestureSwitcherModifier (both SBGestureSwitcherModifier), not a subclass, with the same two methods and types (17.5.1 probe) -- so the hold
// opened Stage Manager's App Switcher instead of the Mac Switcher there (17.5.1, TrollPad, our Stage Manager engine; on 16.7.7 the home gesture
// went through SBHomeGestureSwitcherModifier with Stage Manager on too). Taken over the same way, by the same code; its cards are still kept away
// the 1.4 way, told the finger never paused (not yet measured against stock on 17 / 18 as the home gesture's were in 1.8.0).
// (308, KT's iPadOS 18.5 recording 17 Dec: opened by the swipe up and hold over an empty desktop, an iPadOS card sat parked, clipped, by the
//  left edge for the whole hold (a black and a teal one in KT's recording, the recent app's in the lab's 120 fps recordings), and the Mac
//  Switcher opened over it at the lift. Told the finger never paused, the modifier still goes into its App Switcher state by its other rule --
//  an acceleration dip early in the swipe (-hasSeenAccelerationDipForAppSwitcher, read by its -_preventPositioningCardsOffscreenForFlatBottomEdgeSwipe)
//  --, which stops keeping the recent stages' cards fully off the screen: they wait by the edge for the fly-in, a strip of them on the screen,
//  and with no fly-in they stayed there. Now, while the gesture is ours, a card of the modifier that lies mostly off the screen (under half of
//  its -frameForIndex: inside its -containerViewBounds) and is not the stage the finger drags is drawn fully transparent (its
//  -opacityForLayoutRole:inAppLayout:atIndex: 0, as Stage Manager's hidden strip, StageManager.x DMSMStripOpacity): a card waiting by the edge
//  is never seen, the desktop's own stage (on the screen) and the dragged one are drawn as before. Nothing else is changed or asked: its set
//  and its frames stay SpringBoard's (taken out of the set, the card still came through its super's set). With no recent app SpringBoard
//  ends the gesture at its dip by itself and no card comes (iPadOS's own empty-switcher rule, seen in the lab's recordings). A sideways
//  swipe with one desktop is iPadOS's previous / next app: its neighbour slides in as Apple has it (way 2, decided once per gesture after
//  kMSWCEWayTravel pt). Debug /tmp/msw-ce-cards = before.)
static double (*o_MSWOpacityCE)(id, SEL, long long, id, unsigned long long);
static Ivar gMSWSelIvCE, gMSWTransIvCE;            // (its _selectedAppLayout, _translation: types checked, DMMSWHookGestures)
static const void *kMSWCEWayKey = &kMSWCEWayKey;   // (the gesture's way, once decided: the modifier lives for one gesture)
static const double kMSWCEWayTravel = 25.0;
// (332, review 329 308-F2: the display the gesture began on decides, as at the lift -- DMMSWActivateWith: a sideways swipe on another display is
//  ours with two or more desktops THERE, else iPadOS's previous / next app there, whatever the iPad has)
static UIScreen *gMSWGestureScreen; static CFTimeInterval gMSWGestureScreenAt = 0;   // (the display of the gesture that began last: DMMSWGestureScreen)
static long long DMMSWFinalDestinationOf(id modifier);
static BOOL DMMSWCEOneDesktop(void) {   // (one desktop where the gesture began: a sideways swipe is iPadOS's previous / next app)
    UIScreen *gs = gMSWGestureScreen && CACurrentMediaTime() - gMSWGestureScreenAt < 20.0 ? gMSWGestureScreen : nil;
    if (!gs) return !DMMSWMulti();
    DMMSWModel *gm = DMMSWModelOfScreen(gs, NO);
    return !(gm && gm->desks.count >= 2);
}
static int DMMSWCEWay(id mod) {   // 0 not decided yet, 1 up, 2 sideways (|x| > |y| when the swipe has gone kMSWCEWayTravel pt)
    NSNumber *was = objc_getAssociatedObject(mod, kMSWCEWayKey);
    if (was) return was.intValue;
    CGPoint t = CGPointZero;
    memcpy(&t, (const char *)(__bridge const void *)mod + ivar_getOffset(gMSWTransIvCE), sizeof t);
    if (!isfinite(t.x) || !isfinite(t.y) || hypot(t.x, t.y) < kMSWCEWayTravel) return 0;
    int way = fabs(t.x) > fabs(t.y) ? 2 : 1;
    objc_setAssociatedObject(mod, kMSWCEWayKey, @(way), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return way;
}
// How much of the card at index i lies on the screen (0..1): the part of its frame inside the switcher's container, as the modifier has both.
static double DMMSWCEShown(id mod, unsigned long long i) {
    static SEL fs, cs; if (!fs) { fs = NSSelectorFromString(@"frameForIndex:"); cs = NSSelectorFromString(@"containerViewBounds"); }
    Class k = object_getClass(mod);   // (each method's own code called with its type: a CGRect comes back the same way on every architecture)
    CGRect f = ((CGRect (*)(id, SEL, unsigned long long))class_getMethodImplementation(k, fs))(mod, fs, i), c = ((CGRect (*)(id, SEL))class_getMethodImplementation(k, cs))(mod, cs);
    if (!(f.size.width >= 1.0 && f.size.height >= 1.0) || !(c.size.width >= 1.0 && c.size.height >= 1.0)) return 1.0;   // (nothing to judge: drawn)
    CGRect in = CGRectIntersection(f, c);
    return CGRectIsNull(in) ? 0.0 : (in.size.width * in.size.height) / (f.size.width * f.size.height);
}
// A card drawn now: the gesture is not ours, or it is the stage the finger drags, or at least half of it is on the screen.
static BOOL DMMSWCEDrawn(id mod, id al, unsigned long long i) {
    if (!al || !DMMSWGesturesOn() || DMTestFlag("/tmp/msw-ce-cards")) return YES;
    // (one desktop, a sideways swipe: iPadOS's previous / next app, its neighbour as Apple has it. 332, review 329 308-F1: also once SpringBoard
    //  takes the gesture for its previous / next app -- its current final destination 1 or 2, as DMMSWActivateWith reads it at the lift --: a
    //  thumb's arc that went up first, decided 'up' at 25 pt, kept the neighbour hidden until half of it was on the screen)
    if (DMMSWCEOneDesktop()) { long long fd = DMMSWFinalDestinationOf(mod); if (DMMSWCEWay(mod) == 2 || fd == 1 || fd == 2) return YES; }
    id dragged = object_getIvar(mod, gMSWSelIvCE);
    if (dragged && [al isEqual:dragged]) return YES;
    return DMMSWCEShown(mod, i) >= 0.5;
}
static double DMMSWOpacityCE(id self, SEL _cmd, long long role, id al, unsigned long long i) {
    gMSWHomeMod = self;
    double o = o_MSWOpacityCE(self, _cmd, role, al, i);
    if (o <= 0.0 || DMMSWCEDrawn(self, al, i)) return o;
#if DEBUG
    static __weak id lastMod; static __weak id lastAl;
    if ((lastMod != self || lastAl != al) && DMTestFlag("/tmp/macstatusbar-debug")) { lastMod = self; lastAl = al; DMLog([NSString stringWithFormat:@"[mswprobe] Stage Manager's home gesture: a card waiting by the edge (%.0f%% on the screen) drawn transparent (Apple's opacity %.2f)", DMMSWCEShown(self, i) * 100.0, o]); }
#endif
    return 0.0;
}
static BOOL (*o_MSWFlyInCE)(id, SEL);
static BOOL DMMSWFlyInCE(id self, SEL _cmd) {
    gMSWHomeMod = self;
#if DEBUG
    BOOL stock = o_MSWFlyInCE(self, _cmd);
    DMMSWProbeFlyIn(self, stock);
    return DMMSWGesturesOn() ? NO : stock;
#else
    return DMMSWGesturesOn() ? NO : o_MSWFlyInCE(self, _cmd);
#endif
}
static id DMMSWActivateCE(id self, SEL _cmd, long long dest) { return DMMSWActivateWith(self, _cmd, dest, DMMSWActOrigCE); }
// The gesture's final destination as the modifier has it (its -currentFinalDestination, checked), or -1.
static long long DMMSWFinalDestinationOf(id modifier) {
    return modifier && DMMSWHasMethod(object_getClass(modifier), @"currentFinalDestination", @"q@:") ? ((long long (*)(id, SEL))objc_msgSend)(modifier, NSSelectorFromString(@"currentFinalDestination")) : -1;
}
// Which way the fingers went, read as a Mac reads a swipe between desktops: from SpringBoard's own judgement of the gesture's sideways motion, its
// final destination. SpringBoard makes it previous (1) when the motion went left (negative x velocity -- or translation, for a low arc) and next
// (2) when it went right, the other way round with a right-to-left language (read in -[SBHomeGestureFinalDestinationSwitcherModifier] on 15.6.1;
// measured on the M1: the bottom edge, four fingers and the trackpad's three, with and without Reduce Motion, all 1 = left; iPad 2: 1 = left).
// The modifier's _translation is no source: it is how far SpringBoard's card follows the fingers, and it stays 0 when no card can follow that way
// (measured: every swipe to the left that starts on the Home Screen, bottom edge, four fingers and trackpad alike) -- read as travel, a 0 said
// "not to the right" whichever way the fingers went, and was right only where it happened to fall on a swipe to the left.
static BOOL DMMSWFingersWentRight(id modifier, long long dest) {
    BOOL rtl = NO;
    if (modifier && DMMSWHasMethod(object_getClass(modifier), @"isRTLEnabled", @"B@:")) rtl = ((BOOL (*)(id, SEL))objc_msgSend)(modifier, NSSelectorFromString(@"isRTLEnabled"));
    else rtl = [UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    return (dest == 2) != rtl;
}
#if DEBUG
// The card's sideways offset of the gesture (the modifier's _translation, read where it is a CGPoint), or NAN -- debug probe only (0 when no card follows).
static CGFloat DMMSWGestureTravelX(id modifier) {
    Ivar iv = modifier ? class_getInstanceVariable(object_getClass(modifier), "_translation") : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || strncmp(t, "{CGPoint", 8) != 0) return NAN;
    CGPoint p; memcpy(&p, (const char *)(__bridge const void *)modifier + ivar_getOffset(iv), sizeof p);
    return isfinite(p.x) ? p.x : NAN;
}
#endif
// ---- the side swipe follows the fingers (the Spaces slide's tracker) ----
// With more than one desktop, every bottom-edge, four-finger and trackpad gesture is watched from its start, through the gesture manager's
// -fluidSwitcherGestureTransaction:didBeginGesture: / didUpdateGesture: / didEndGesture:, whose SBFluidSwitcherGesture carries the event SpringBoard
// itself reads: the fingers' translation and velocity in its switcher's view (the screen as the user sees it), touch and trackpad alike.
//  - it begins: the screen's picture is taken -- the left desktop for the slide, before SpringBoard has moved anything;
//  - the fingers go sideways (more sideways than up, past a few points; or SpringBoard already reads a side swipe): the slide comes up from that
//    point, without a jump, and follows them 1:1; from then on SpringBoard is not told the gesture's updates (its own response, the card that
//    follows the finger, stays where it was, under the slide);
//  - at an outer desktop the slide gives way with resistance (a rubber band) and goes back;
//  - the fingers lift: past half a screen, or a flick that way -- the switch, at the fingers' speed (DMMSWSwitchRun); else back. SpringBoard is told
//    "stay" (DMMSWActivateWith), whatever it would have done.
// A gesture that goes up instead (Home, a hold for the Mac Switcher) is never touched; its picture serves a switch or the view that follows it.
// Nothing is watched with one desktop, with Reduce Motion (a cross-fade at the lift instead), while the view is open, or with /tmp/msw-notrack
// (a test flag, debug builds only: the side swipe then slides at the lift, as before).
static UIView *gMSWTrackPic;             // the picture taken when the gesture began
static CGPoint gMSWTrackStart;           // the gesture's translation then
static CGFloat gMSWTrackZero = 0;        // its x when the slide came up (the slide starts there, at no offset)
static CGFloat gMSWTrackV = 0;           // the fingers' x speed, last seen (points per second)
static CGFloat gMSWTrackLastX = NAN; static CFTimeInterval gMSWTrackMovedAt = 0;   // (where and when the fingers last moved)
static CFTimeInterval gMSWTrackAt = 0, gMSWTrackSince = 0;   // the last event; when the slide came up
static double gMSWTrackArmMs = 0;        // (what the picture at the gesture's start cost SpringBoard's main thread, for the log)
static __weak id gMSWTrackGesture;       // the gesture followed
static SEL sMSWGestureEvent, sMSWTranslation, sMSWVelocity, sMSWType;
// The fingers' translation and velocity, as SpringBoard's gesture has them (its event; each class checked once). NO: this SpringBoard has none.
static BOOL DMMSWGestureMotion(id gesture, CGPoint *tr, CGPoint *ve) {
    static Class gc = Nil, ec = Nil;
    static BOOL gok = NO, tok = NO, vok = NO;
    if (!gesture) return NO;
    if (!sMSWGestureEvent) { sMSWGestureEvent = NSSelectorFromString(@"gestureEvent"); sMSWTranslation = NSSelectorFromString(@"translationInContainerView"); sMSWVelocity = NSSelectorFromString(@"velocityInContainerView"); sMSWType = NSSelectorFromString(@"type"); }
    if (object_getClass(gesture) != gc) { gc = object_getClass(gesture); gok = DMMSWHasMethod(gc, @"gestureEvent", @"@@:"); }
    id ev = gok ? ((id (*)(id, SEL))objc_msgSend)(gesture, sMSWGestureEvent) : nil;
    if (!ev) return NO;
    if (object_getClass(ev) != ec) {
        ec = object_getClass(ev);
        tok = DMMSWHasMethod(ec, @"translationInContainerView", @"{CGPoint=dd}@:"); vok = DMMSWHasMethod(ec, @"velocityInContainerView", @"{CGPoint=dd}@:");
        DMLog([NSString stringWithFormat:@"[macswitcher] gesture event %@: translation %d, velocity %d", NSStringFromClass(ec), tok, vok]);
    }
    if (!tok) return NO;
    *tr = ((CGPoint (*)(id, SEL))objc_msgSend)(ev, sMSWTranslation);
    if (ve) *ve = vok ? ((CGPoint (*)(id, SEL))objc_msgSend)(ev, sMSWVelocity) : CGPointMake(NAN, NAN);
    return isfinite(tr->x) && isfinite(tr->y);
}
static long long DMMSWGestureTypeOf(id gesture) {   // (1: the bottom edge, four fingers and the trackpad's swipes -- every one of ours)
    static Class gc = Nil; static BOOL ok = NO;
    if (!gesture) return -1;
    if (object_getClass(gesture) != gc) { gc = object_getClass(gesture); ok = DMMSWHasMethod(gc, @"type", @"q@:"); }
    if (!sMSWType) sMSWType = NSSelectorFromString(@"type");
    return ok ? ((long long (*)(id, SEL))objc_msgSend)(gesture, sMSWType) : -1;
}
static BOOL DMMSWGestureAlive(id gesture) {   // (still held: its state is not ended / cancelled / failed, when it says)
    static Class gc = Nil; static BOOL ok = NO;
    if (!gesture) return NO;
    if (object_getClass(gesture) != gc) { gc = object_getClass(gesture); ok = DMMSWHasMethod(gc, @"state", @"q@:"); }
    if (!ok) return YES;
    long long st = ((long long (*)(id, SEL))objc_msgSend)(gesture, NSSelectorFromString(@"state"));
    return st < 3;
}
static CGFloat DMMSWRubber(CGFloat a, CGFloat d) { return (1.0 - 1.0 / (a * 0.55 / d + 1.0)) * d; }   // (UIKit's rubber band: gives less and less)
// The slide's offset for the fingers' travel since it came up: 1:1 towards a desktop that is there; with resistance where there is none, and past
// a whole screen.
static CGFloat DMMSWTrackOffset(CGFloat raw) {
    CGFloat W = gMSWSlW > 1.0 ? gMSWSlW : [UIScreen mainScreen].bounds.size.width, a = fabs(raw), o;
    BOOL has = raw > 0 ? gMSWCur > 0 : gMSWCur + 1 < gMSWDesks.count;   // (the strip moving right shows the desktop on the left. The desktops say so, as at the lift: DMMSWTrackDecide)
    if (DMTestFlag("/tmp/msw-picdecide")) has = gMSWSlSide[raw > 0 ? 0 : 1] != nil;   // (debug: by the pictures, as before)
    if (!has) o = DMMSWRubber(a, W * 0.25);
    else o = a <= W ? a : W + DMMSWRubber(a - W, W * 0.25);
    return raw < 0 ? -o : o;
}
static void DMMSWTrackSpeed(CGPoint ve) { if (isfinite(ve.x)) gMSWTrackV = ve.x; }
static void DMMSWTrackMoved(CGPoint tr) { if (!isfinite(gMSWTrackLastX) || fabs(tr.x - gMSWTrackLastX) > 0.01) { gMSWTrackLastX = tr.x; gMSWTrackMovedAt = CACurrentMediaTime(); } }
// The fingers' speed at the lift. A finger that rests sends no updates (SpringBoard's recognisers report no still touches), so the last speed seen
// is stale after a pause: measured on the M1, a drag that stopped 150 ms before the lift still said 531 pt/s and counted as a flick. So the speed
// fades to nothing 20-50 ms after the last movement, as a finger's does.
static CGFloat DMMSWTrackLiftSpeed(void) {
    double idle = CACurrentMediaTime() - gMSWTrackMovedAt;
    if (gMSWTrackMovedAt <= 0 || idle >= 0.05) return 0;
    return idle <= 0.02 ? gMSWTrackV : gMSWTrackV * (0.05 - idle) / 0.03;
}
static void DMMSWTrackDisarm(void);
#if DEBUG
static void DMMSWRecEvent(id gesture, NSString *tag);   // (the frame recording, at the end of this file)
static void DMMSWRecordEvent(id gesture, NSString *tag) { DMMSWRecEvent(gesture, tag); }
#else
static inline void DMMSWRecordEvent(id gesture, NSString *tag) {}
#endif
// ---- a side swipe made while a slide runs takes it (as on a Mac): the slide stops under the fingers where it is and follows them from there, over
// the desktops on either side; at the lift it goes on to the desktop the fingers chose (the nearest one, or the next one a flick points to) -- the
// running switch's new aim (DMMSWSwAim), its windows changing under it as for a redirect. Only a switch that can be redirected (DMMSWSwRedirect's
// rules) and a strip that holds the desktops in their order (a switch from the strip to a desktop further away does not: its side swipe comes at the
// lift, DMMSWSideRequest). ----
static BOOL gMSWTrackGrab = NO;       // (the followed gesture took a running slide)
static CGFloat gMSWTrackGrabBase = 0; // (the slide's offset when the fingers took it)
static BOOL DMMSWSlInOrder(void) {    // (every picture on the strip is the desktop k places from the left one's)
    for (NSNumber *k in gMSWSlPlaces) if (gMSWSlPlaces[k].integerValue != (NSInteger)gMSWSwFrom + k.integerValue) return NO;
    return gMSWSlPlaces.count > 0;
}
static BOOL DMMSWGrabbable(void) {   // (Stage Manager's switch: its own aim, MacSwitcherSM.h DMMSWSMCanTake)
    return gMSWSwitching && gMSWSlRoot && gMSWSlStrip && (DMSMEngine() ? DMMSWSMCanTake() : (gMSWSwRedirectable && !gMSWSwRevealing)) && !gMSWSlSpFade && !MSBReduceMotion() && !gMSWOpen
        && DMMSWMulti() && DMMSWGesturesOn() && DMMSWSlInOrder() && !DMTestFlag("/tmp/msw-notrack") && !DMTestFlag("/tmp/msw-nograb");
}
// The offset for the fingers on a taken slide: 1:1 between the outer desktops, with resistance past them.
static CGFloat DMMSWGrabOffset(CGFloat raw) {
    CGFloat W = gMSWSlW > 1.0 ? gMSWSlW : [UIScreen mainScreen].bounds.size.width;
    CGFloat hi = gMSWSwFrom * W, lo = -((CGFloat)gMSWDesks.count - 1.0 - gMSWSwFrom) * W;   // (the first desktop's offset, the last one's)
    if (raw > hi) return hi + DMMSWRubber(raw - hi, W * 0.25);
    if (raw < lo) return lo - DMMSWRubber(lo - raw, W * 0.25);
    return raw;
}
static void DMMSWGrabPictures(CGFloat o) {   // (the pictures around where the slide is: a desktop the fingers may bring into view)
    CGFloat W = gMSWSlW > 1.0 ? gMSWSlW : 1.0;
    NSInteger k = (NSInteger)floor(-o / W);
    for (NSInteger j = k - 1; j <= k + 2; j++) { NSInteger place = (NSInteger)gMSWSwFrom + j; if (place >= 0 && place < (NSInteger)gMSWDesks.count) DMMSWSlEnsurePic(j, (NSUInteger)place); }
}
// The fingers take the running slide (the gesture went sideways): it stops where it is; the aim it had is given up (its landing, change and reveal
// do nothing; the windows stay where its change, if any, put them).
static BOOL DMMSWTrackGrabEngage(CGFloat x) {
    if (!DMMSWGrabbable()) return NO;
    CGFloat o = DMMSWSlOffsetNow();
    [gMSWSlStrip.layer removeAnimationForKey:@"msw.slide"]; [gMSWSlStrip.layer removeAnimationForKey:@"msw.catch"];
    gMSWSlFinGen++; gMSWSlSpT0 = 0;
    if (DMSMEngine()) DMMSWSMTaken(); else { gMSWSwGen++; gMSWSwLanded = NO; }
    gMSWTrackGrabBase = o; gMSWTrackZero = gMSWTrackStart.x; gMSWTrack = 2; gMSWTrackSince = CACurrentMediaTime();
    // (SpringBoard reads the first sideways motion late -- its first update carries 20-70 pt --: the slide takes the whole travel at once and an
    //  additive animation takes that much back over 0.15 s, as when a slide comes up, so it neither jumps nor lags the fingers)
    CGFloat travel = x - gMSWTrackZero, to = DMMSWGrabOffset(o + travel);
    DMMSWGrabPictures(to);
    DMMSWSlSetOffset(to);
    if (fabs(to - o) > 0.5) {
        CABasicAnimation *c = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
        c.additive = YES; c.fromValue = @(o - to); c.toValue = @0; c.duration = 0.15;
        c.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [gMSWSlStrip.layer addAnimation:c forKey:@"msw.catch"];
    }
    DM_FEATURE_MARK("mac-switcher-take-slide");
    DMMSWMark([NSString stringWithFormat:@"slide taken by the fingers at %.0f pt", o]);
    DMLog([NSString stringWithFormat:@"[macswitcher] side swipe while the slide runs: the fingers take it at %.0f pt (it was going to %@, the windows are on %@)", o, DMMSWDeskName(DMSMEngine() ? DMMSWSMAimPlace() : gMSWSwTo), DMMSWDeskName(gMSWCur)]);
    return YES;
}
// Where a taken slide goes at the lift: the nearest desktop, or the next one the way a flick points (450 pt/s and more), never past the outer ones.
static NSInteger DMMSWGrabDecide(CGFloat o, CGFloat v) {
    return (NSInteger)DMMSWGrabSlot(o, gMSWSlW, v, -(long)gMSWSwFrom, (long)gMSWDesks.count - 1 - (long)gMSWSwFrom);   // (MSWSlideMath.h)
}
static void DMMSWGrabFinish(NSInteger k, CGFloat v) {
    gMSWTrackGrab = NO; gMSWTrackPic = nil; gMSWTrackGesture = nil;
    if (DMSMEngine()) { DMMSWSMTakenLift(k, v); return; }   // (Stage Manager's switch: its own aim)
    NSUInteger place = (NSUInteger)((NSInteger)gMSWSwFrom + k);
    if (place >= gMSWDesks.count || !DMMSWSlEnsurePic(k, place)) { k = 0; place = gMSWSwFrom; }
    gMSWSwTo = place; gMSWSwToSlot = k; gMSWSwLanded = NO; gMSWSwRedirects++;
    DMMSWMark([NSString stringWithFormat:@"lifted (a taken slide): to %@ (slot %+ld, %.0f pt/s)", DMMSWDeskName(place), (long)k, v]);
    gMSWSlMaxAway = 3000.0; DMMSWSwAim(v, NO); gMSWSlMaxAway = 900.0;
}
// The view a gesture can open (the hold) shows the desktop it left -- and "+" or a tap in its strip slides that desktop away and keeps that picture
// as its thumbnail. Its picture is the screen as it was when the gesture began, before SpringBoard moved anything (DMMSWOpen's "lift"): the screen
// once the hold has ended is SpringBoard's own return still on screen (iPadOS 15: the Home Screen zoomed out, the app's card shrunk). With more than
// one desktop the tracker takes that picture; with one desktop, or with Reduce Motion, nothing did, so the first trip back to a desktop left by "+"
// slid in the zoomed Home Screen and faded it into the real one (K-1, M1 8 Oct). Taken without waiting (iPadOS 15 only: there SpringBoard's return
// is still on screen when the view opens; on 16 the hold ends before SpringBoard's switcher comes up -- iPad 2, Stage Manager: no difference).
static void DMMSWStartPicture(id gesture) {
    if (!gMSWOn || !DMMSWGesturesOn() || gMSWOpen || gMSWSwitching || gMSWSlRoot || DMMSWGestureTypeOf(gesture) != 1 || !DMMSWAsyncScreenOn() || !DMMSWAsyncPicturesOK()) return;
#if DEBUG
    if (DMTestFlag("/tmp/msw-nostartpic")) return;   // (debug comparison: no picture at the start with one desktop, as before)
#endif
    NSUInteger tgen = ++gMSWTrackPicGen;
    NSInteger did = DMMSWCurId();
    CFTimeInterval t = CACurrentMediaTime();
    __weak id g = gesture;
    BOOL ours = DMMenusOfOursShown();   // (1.8.8.2 B71 review: a menu of ours on the screen now is in the picture asked for now)
    DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
        if (!pic || tgen != gMSWTrackPicGen || DMMSWCurId() != did || gMSWOpen) return;   // (a later gesture's, another desktop now, or the view opened at once)
        gMSWLiftPic = pic; gMSWLiftPicAt = t; gMSWLiftPicId = did; gMSWLiftPicGen = tgen; gMSWLiftPicGesture = g; gMSWLiftPicMenu = ours;
    });
}
static void DMMSWTrackBegin(id gesture) {
    gMSWTrackV = 0;
    if (gMSWTrack < 2) gMSWHomeMod = nil;   // (this gesture's modifier is seen again in DMMSWVisible / DMMSWActivateWith)
    if (gMSWTrack == 2) return;   // (the fingers move a slide already)
    if (gMSWTrack == 1) DMMSWTrackDisarm();
    if (DMMSWGrabbable() && DMMSWGestureTypeOf(gesture) == 1) {   // (a slide on its way: the fingers may take it, once they go sideways)
        CGPoint tr, ve;
        if (!DMMSWGestureMotion(gesture, &tr, &ve)) return;
        gMSWTrack = 1; gMSWTrackGrab = YES; gMSWTrackGesture = gesture; gMSWTrackStart = tr; gMSWTrackAt = CACurrentMediaTime();
        gMSWTrackLastX = NAN; DMMSWTrackMoved(tr); DMMSWTrackSpeed(ve);
        DMMSWMark(@"armed (the running slide can be taken)");
        return;
    }
    if (gMSWTrack == 3) return;   // (a slide on its way that cannot be taken: a side swipe this gesture ends with comes at the lift, DMMSWSideRequest)
    if (!DMMSWMulti() || !DMMSWGesturesOn() || MSBReduceMotion() || gMSWOpen || gMSWSwitching || gMSWSlRoot || DMTestFlag("/tmp/msw-notrack")) { DMMSWStartPicture(gesture); return; }
    if (DMMSWGestureTypeOf(gesture) != 1) return;
    CGPoint tr, ve;
    if (!DMMSWGestureMotion(gesture, &tr, &ve)) return;
    CFTimeInterval t = CACurrentMediaTime();
    // (the screen as drawn now: SpringBoard has not moved anything yet. F5: asked without waiting -- the slide comes up only once it is in, at a
    //  later update of the gesture; UIKit's waiting picture held every gesture's start 4-10 ms, and could hold it seconds)
    gMSWTrackPic = nil;
    NSUInteger tgen = ++gMSWTrackPicGen;
    NSInteger did = DMMSWCurId();
    BOOL ours = DMMenusOfOursShown();   // (1.8.8.2 B71 review: a menu of ours on the screen now is in the picture asked for now)
    BOOL asked = DMMSWAsyncScreenOn() && DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
        if (!pic || tgen != gMSWTrackPicGen) return;   // (a later gesture's, or none)
        if (gMSWTrack == 1) gMSWTrackPic = pic;
        if (DMMSWCurId() == did) { gMSWLiftPic = pic; gMSWLiftPicAt = t; gMSWLiftPicId = did; gMSWLiftPicGen = tgen; gMSWLiftPicGesture = gesture; gMSWLiftPicMenu = ours; }
        gMSWTrackArmMs = ms;
        DMMSWMark([NSString stringWithFormat:@"the gesture's picture is in (%.1f ms, asked without waiting)", ms]);
    });
    if (!asked) {
        DMMSWSpanBegin();
        gMSWTrackPic = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
        DMMSWSpanEnd(@"the gesture's start picture (the screen now)");
        gMSWTrackArmMs = (CACurrentMediaTime() - t) * 1000.0;
        if (!gMSWTrackPic) return;
        gMSWLiftPic = gMSWTrackPic; gMSWLiftPicAt = t; gMSWLiftPicId = DMMSWCurId(); gMSWLiftPicGen = tgen; gMSWLiftPicGesture = gesture; gMSWLiftPicMenu = ours;
    }
    gMSWTrack = 1; gMSWTrackGesture = gesture; gMSWTrackStart = tr; gMSWTrackAt = t;
    gMSWTrackLastX = NAN; DMMSWTrackMoved(tr);
    DMMSWTrackSpeed(ve);
    DMMSWLayerUp(NO);   // (empty, touches going through: if the gesture becomes a slide, its window is up already)
    DMMSWMark([NSString stringWithFormat:@"armed (%.1f ms on the main thread)", (CACurrentMediaTime() - t) * 1000.0]);
}
static void DMMSWTrackDisarm(void) {   // (the gesture did not become a slide: its picture stays for a switch or the view; the empty window goes)
    BOOL grab = gMSWTrackGrab;
    gMSWTrack = grab && gMSWSwitching ? 3 : 0; gMSWTrackGesture = nil; gMSWTrackPic = nil; gMSWTrackGrab = NO;   // (armed on a running slide: it runs on)
    if (gMSWWindow && !gMSWSlRoot && !gMSWOpen) gMSWWindow.hidden = YES;
    gMSWWindow.userInteractionEnabled = YES;
}
static BOOL DMMSWTrackEngage(CGFloat x) {
    CGRect b = [UIScreen mainScreen].bounds;
    CFTimeInterval t = CACurrentMediaTime();
    UIView *left = gMSWCur > 0 ? DMMSWDeskPicture(gMSWCur - 1, b) : nil;
    UIView *right = gMSWCur + 1 < gMSWDesks.count ? DMMSWDeskPicture(gMSWCur + 1, b) : nil;
    if (!DMMSWSlBegin(gMSWTrackPic, left, right)) return NO;
    DMMSWSlSetPlace(0, gMSWCur); if (left) DMMSWSlSetPlace(-1, gMSWCur - 1); if (right) DMMSWSlSetPlace(1, gMSWCur + 1);   // (the desktops beside: a switch's redirect knows them)
    if (!DMTestFlag("/tmp/msw-onehome") && !DMTestFlag("/tmp/msw-picdecide")) {   // (a desktop that is there has its picture on the strip, or the slide would run onto nothing)
        if (gMSWCur > 0) (void)DMMSWSlEnsurePic(-1, gMSWCur - 1);
        if (gMSWCur + 1 < gMSWDesks.count) (void)DMMSWSlEnsurePic(1, gMSWCur + 1);
    }
    gMSWTrackZero = gMSWTrackStart.x; gMSWTrack = 2; gMSWTrackSince = t;
    // (SpringBoard reads the first sideways motion late -- its first update already carries 20-70 pt -- so the slide starts at the whole travel
    //  and an additive animation takes that much back at the start, decaying to nothing in 0.15 s: no jump, and the desktop is under the fingers
    //  1:1 from then on, not that far behind them)
    CGFloat o = DMMSWTrackOffset(x - gMSWTrackZero);
    DMMSWSlSetOffset(o);
    if (fabs(o) > 0.5) {
        CABasicAnimation *c = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
        c.additive = YES; c.fromValue = @(-o); c.toValue = @0; c.duration = 0.15;
        c.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [gMSWSlStrip.layer addAnimation:c forKey:@"msw.catch"];
    }
    DM_FEATURE_MARK("mac-switcher-spaces-tracking");
    DMMSWMark([NSString stringWithFormat:@"slide follows the fingers (set up %.1f ms)", (CACurrentMediaTime() - t) * 1000.0]);
    DMLog([NSString stringWithFormat:@"[macswitcher] side swipe on %@: the slide follows the fingers (%@ on the left, %@ on the right; picture at the start %.1f ms, slide set up %.1f ms)", DMMSWDeskName(gMSWCur),
        left ? DMMSWDeskName(gMSWCur - 1) : @"nothing", right ? DMMSWDeskName(gMSWCur + 1) : @"nothing", gMSWTrackArmMs, (CACurrentMediaTime() - t) * 1000.0]);
    return YES;
}
// One update of the gesture: the slide comes up when the fingers go sideways, and follows them. YES: SpringBoard is not told this update.
static BOOL DMMSWTrackUpdate(id gesture) {
    CGPoint tr, ve;
    if (!DMMSWGestureMotion(gesture, &tr, &ve)) return NO;
    gMSWTrackAt = CACurrentMediaTime();
    DMMSWTrackSpeed(ve);
    DMMSWTrackMoved(tr);
    CGFloat dx = tr.x - gMSWTrackStart.x, dy = tr.y - gMSWTrackStart.y;
    if (gMSWTrack == 1) {
        long long fd = DMMSWFinalDestinationOf(gMSWHomeMod);
        BOOL sideways = fabs(dx) >= 16.0 && fabs(dx) >= fabs(dy), sbSide = (fd == 1 || fd == 2) && fabs(dx) >= 10.0 && fabs(dx) >= 0.5 * fabs(dy);
        if (!(sideways || sbSide) || fabs(dy) > 150.0) return NO;
        if (gMSWTrackGrab) { if (!DMMSWTrackGrabEngage(tr.x)) { DMMSWTrackDisarm(); return NO; } }
        else {
            if (!gMSWTrackPic) { static int told = 0; if (told++ < 20) DMLog(@"[macswitcher] side swipe: the gesture's picture is not in yet, the slide comes up at a later update"); return NO; }
            if (!DMMSWTrackEngage(tr.x)) { gMSWTrack = 0; return NO; }
        }
    }
    if (gMSWTrack != 2) return NO;
    if (gMSWTrackGrab) { CGFloat o = DMMSWGrabOffset(gMSWTrackGrabBase + (tr.x - gMSWTrackZero)); DMMSWGrabPictures(o); DMMSWSlSetOffset(o); }
    else DMMSWSlSetOffset(DMMSWTrackOffset(tr.x - gMSWTrackZero));
    return !DMTestFlag("/tmp/msw-nofreeze");   // (debug comparison: SpringBoard keeps responding under the slide)
}
// Where the lifted slide goes: past half a screen (unless the fingers flicked back), or a flick that way; at an outer desktop, back.
static NSInteger DMMSWTrackDecide(CGFloat o, CGFloat v) {
    NSInteger side = o < 0 ? 1 : -1;   // (the strip moved left: the desktop on the right was coming)
    if (fabs(o) < 6.0 && fabs(v) >= 600.0) side = v < 0 ? 1 : -1;   // (a flick that had hardly started: its way)
    NSInteger to = (NSInteger)gMSWCur + side;
    if (to < 0 || to >= (NSInteger)gMSWDesks.count) return 0;   // (no desktop that way: the desktops say so, not their pictures -- one without a picture is there too)
    if (DMTestFlag("/tmp/msw-picdecide") && !gMSWSlSide[side > 0 ? 1 : 0]) return 0;   // (debug: by the pictures, as before)
    CGFloat along = side > 0 ? -v : v;   // (> 0: still moving that way)
    if (fabs(o) >= 0.5 * gMSWSlW && along > -450.0) return side;
    if (along >= 450.0 && (fabs(o) >= 6.0 || fabs(v) >= 600.0)) return side;
    return 0;
}
static void DMMSWTrackFinish(NSInteger side, CGFloat v) {
    gMSWTrackPic = nil; gMSWTrackGesture = nil;
    if (side) {
        DMMSWMark([NSString stringWithFormat:@"lifted: to the desktop on the %@ (%.0f pt/s)", side > 0 ? @"right" : @"left", v]);
        gMSWTrackCommit = YES;
        DMMSWSwitchRun((NSUInteger)((NSInteger)gMSWCur + side), side > 0 ? @"swipe left" : @"swipe right", v, nil);
        gMSWTrackCommit = NO;
        if (!gMSWSwitching) { DMLog(@"[macswitcher] the switch did not start: the slide goes back"); DMMSWTrackFinish(0, v); }
        return;
    }
    // back: the slide springs back (an aim of the running switch: a swipe or a Control-arrow on the way sends it on); it goes once SpringBoard's own
    // "stay" has settled under it
    DMMSWMark([NSString stringWithFormat:@"lifted: back (%.0f pt/s)", v]);
    DMMSWSwBack(v);
}
static void (*o_MSWGBegin)(id, SEL, id, id), (*o_MSWGUpdate)(id, SEL, id, id), (*o_MSWGEnd)(id, SEL, id, id);
// ---- a pointer push from another display (1.8.7, the iPad 2's AirPlay B pass, row 6.6): with the TV above the iPad, one push down from the TV's
// bottom carried on across the iPad and past its bottom edge, where iPadOS read its pointer gesture (the indirect bottom-edge pan) and our Mac Switcher
// opened. A gesture that is that pan and began within a moment of the pointer's last sight on another display (PointerRegion.h, common/PointerRegion.h
// MSBDPtrArrivedFromOther) is not ours: nothing of ours runs at its lift and SpringBoard is told "stay" (DMMSWActivateWith). Finger, four-finger and
// trackpad swipes are never this pan. Read from the gesture manager's own pan (its ivar, checked): where it is not there, every gesture is as before. ----
static __weak id gMSWFromOther;                // the gesture that came from another display
static CFTimeInterval gMSWFromOtherAt = 0, gMSWFromOtherEnd = 0;   // when it began; when it ended (0: not yet)
static BOOL DMMSWPointerPush(id manager) {   // (the gesture beginning is iPadOS's pointer push at the iPad's bottom edge: its indirect pan, began or changed)
    static Class ivc = Nil; static Ivar iv = NULL;
    Class c = object_getClass(manager);
    if (c != ivc) {
        ivc = c; iv = class_getInstanceVariable(c, "_indirectBottomEdgePanGestureRecognizer");
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!t || t[0] != '@') iv = NULL;
    }
    id g = iv ? object_getIvar(manager, iv) : nil;
    if (![g isKindOfClass:[UIGestureRecognizer class]]) return NO;
    // (the pan of another display's own gesture manager -- a push at the TV's bottom edge with the pointer there -- is that display's: it never
    //  came from another display. Its hovers kept "last seen on another display" fresh, and the TV's push opened nothing; 1.8.7 review)
    UIScreen *on = ((UIGestureRecognizer *)g).view.window.screen;
    if (on && on != [UIScreen mainScreen]) return NO;
    UIGestureRecognizerState st = ((UIGestureRecognizer *)g).state;
    return st == UIGestureRecognizerStateBegan || st == UIGestureRecognizerStateChanged;
}
static BOOL DMMSWFromOtherNow(void) {   // (the lift of that gesture: still held, or ended a moment ago)
    if (gMSWFromOtherAt <= 0) return NO;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gMSWFromOtherAt > 20.0) { gMSWFromOtherAt = 0; return NO; }
    id g = gMSWFromOther;
    return gMSWFromOtherEnd > 0 ? now - gMSWFromOtherEnd < 0.5 : (g ? DMMSWGestureAlive(g) : now - gMSWFromOtherAt < 5.0);
}
// 1.8.7 commit 16: the display a switcher gesture is SpringBoard's on -- the window scene whose own switcher (the coordinator's per-scene controller,
// or its content view controller) holds this gesture manager in one of its object ivars, read as raw pointers (nothing retained). A touch on the
// iPad's screen is the iPad's manager's; a trackpad's three-finger swipe is whichever display SpringBoard hands it to. nil: the iPad's (also when
// nothing is found: as before). Stage Manager with another display only.
// (gMSWGestureScreen, gMSWGestureScreenAt: the display of the gesture that began last, declared with the home gesture's cards above, DMMSWCEOneDesktop)
static BOOL DMMSWHolds(id o, id manager) {
    for (Class c = object_getClass(o); c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned n = 0; Ivar *ivs = class_copyIvarList(c, &n);
        BOOL hit = NO;
        for (unsigned i = 0; i < n && !hit; i++) {
            const char *t = ivar_getTypeEncoding(ivs[i]);
            if (!t || t[0] != '@') continue;
            void *p = *(void **)((char *)(__bridge void *)o + ivar_getOffset(ivs[i]));
            if (p == (__bridge void *)manager) hit = YES;
        }
        free(ivs);
        if (hit) return YES;
    }
    return NO;
}
static UIScreen *DMMSWGestureScreen(id manager) {
    UIScreen *other = DMSMEngine() ? DMMSWOtherScreen() : nil;
    if (!manager || !other) return nil;
    id coord = DMSMCoordinator();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (!coord || ![coord respondsToSelector:forScene] || !DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return nil;
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)sc).screen != other) continue;
            id ctl = ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, sc);
            id cvc = [ctl respondsToSelector:NSSelectorFromString(@"contentViewController")] ? DMCall(ctl, @"contentViewController") : nil;
            if ((ctl && DMMSWHolds(ctl, manager)) || (cvc && DMMSWHolds(cvc, manager))) return other;
        }
    } @catch (NSException *e) {}
    return nil;
}
#if MSBD_EXT15
static int gMSWExt15Gesture; static CFTimeInterval gMSWExt15At;   // (the gesture that began last: 1 = a swipe while the pointer was on the iPadOS 15 desktop's display, 2 = the pointer's push there)
#endif
static void DMMSWGBegin(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
    if (!inside) {
        inside = YES;
        CFTimeInterval now = CACurrentMediaTime();
        gMSWGestureScreen = DMMSWGesturesOn() ? DMMSWGestureScreen(self) : nil; gMSWGestureScreenAt = now;
        if (gMSWGestureScreen) DMLog(@"[macswitcher] a switcher gesture on the other display: its own Mac Switcher at the lift (not followed by a slide)");
        // (only a push the iPad's own gesture manager reads: one SpringBoard gives another display is that display's, gMSWGestureScreen)
        BOOL other = !gMSWGestureScreen && DMMSWGesturesOn() && MSBDPtrArrivedFromOther(DMPtrOtherDisplayAt(), now) && DMMSWPointerPush(self);
        if (other) {
            gMSWFromOther = gesture; gMSWFromOtherAt = now; gMSWFromOtherEnd = 0;
            DMLog([NSString stringWithFormat:@"[macswitcher] a pointer push at the bottom edge %.0f ms after the pointer left another display: it came from there, not ours", (now - DMPtrOtherDisplayAt()) * 1000.0]);
        }
        // (1.8.7: a touch on the iPad's screen is the iPad's -- its desktops in use, made so between sessions; while another display's session runs it is not followed)
#if MSBD_EXT15
        // (the pointer is on the iPadOS 15 desktop's display: the trackpad's swipe is that display's, no slide of the iPad's desktops. 2: a push of the pointer, nobody's)
        gMSWExt15Gesture = DM_EXT15 && MSBExt15PointerOnTV() ? (DMMSWPointerPush(self) ? 2 : 1) : 0; gMSWExt15At = now;
        if (gMSWExt15Gesture) other = YES;
        if (gMSWExt15Gesture == 1) { CGPoint tr, ve; MSBExt15DeskSwipe(0, DMMSWGestureMotion(gesture, &tr, &ve) ? tr : CGPointZero); }
#endif
        if (!other && !gMSWGestureScreen && DMMSWForMain()) @try { DMMSWTrackBegin(gesture); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] tracker begin threw %@", e]); gMSWTrack = 0; }
        if (gMSWTrack == 1) { DMMSWRecBegin(@"gesture (followed)"); DMMSWRecordEvent(gesture, @"B"); }
        inside = NO;
    }
    o_MSWGBegin(self, _cmd, transaction, gesture);
}
static void DMMSWGUpdate(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
#if MSBD_EXT15
    if (DM_EXT15 && gMSWExt15Gesture == 1) { CGPoint tr, ve; if (DMMSWGestureMotion(gesture, &tr, &ve) && MSBExt15DeskSwipe(1, tr)) return; }   // (the external display's desktops follow the fingers)
#endif
    if (inside || (gMSWTrack != 1 && gMSWTrack != 2) || gesture != gMSWTrackGesture) { o_MSWGUpdate(self, _cmd, transaction, gesture); return; }
    inside = YES;
    BOOL swallow = NO;
    @try { swallow = DMMSWTrackUpdate(gesture); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] tracker update threw %@", e]); swallow = NO; }
    DMMSWRecordEvent(gesture, swallow ? @"S" : @"U");
    inside = NO;
    if (!swallow) o_MSWGUpdate(self, _cmd, transaction, gesture);
}
static void DMMSWGEnd(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
#if MSBD_EXT15
    if (DM_EXT15 && !inside && gMSWExt15Gesture == 1) {
        CGPoint tr, ve; BOOL have = DMMSWGestureMotion(gesture, &tr, &ve);
        if (MSBExt15DeskSwipe(2, have ? tr : CGPointMake(NAN, NAN))) {   // (they went to one of them: SpringBoard is told "stay", as for a slide of the iPad's)
            gMSWExt15Gesture = 0; inside = gMSWTrackEnding = YES;
            o_MSWGEnd(self, _cmd, transaction, gesture);
            inside = gMSWTrackEnding = NO;
            return;
        }
    }
#endif
    if (gesture && gesture == gMSWFromOther && gMSWFromOtherAt > 0) gMSWFromOtherEnd = CACurrentMediaTime();   // (its lift comes now: DMMSWFromOtherNow)
    if (inside || (gMSWTrack != 1 && gMSWTrack != 2) || gesture != gMSWTrackGesture) { o_MSWGEnd(self, _cmd, transaction, gesture); return; }
    inside = YES;
    DMMSWRecordEvent(gesture, @"E");
    CGPoint tr, ve;
    BOOL have = DMMSWGestureMotion(gesture, &tr, &ve);
    if (have) { DMMSWTrackSpeed(ve); DMMSWTrackMoved(tr); }
    if (gMSWTrack == 1) {   // (it never went sideways: SpringBoard's own end -- a side swipe it reads at the lift still slides, from this gesture's picture)
        DMMSWTrackDisarm();
        inside = NO;
        o_MSWGEnd(self, _cmd, transaction, gesture);
        return;
    }
    if (gMSWTrackGrab) {   // (a taken slide: on to the desktop the fingers chose)
        CGFloat o = have ? DMMSWGrabOffset(gMSWTrackGrabBase + (tr.x - gMSWTrackZero)) : gMSWSlStrip.transform.tx, v = DMMSWTrackLiftSpeed();
        DMMSWSlSetOffset(o);
        NSInteger k = DMMSWGrabDecide(o, v);
        gMSWTrack = 3;
        DMLog([NSString stringWithFormat:@"[macswitcher] the taken slide lifted at %.0f pt (%.0f pt/s, %.0f ms after the fingers took it): to %@", o, v, (CACurrentMediaTime() - gMSWTrackSince) * 1000.0, DMMSWDeskName((NSUInteger)MAX(0, (NSInteger)gMSWSwFrom + k))]);
        @try { DMMSWGrabFinish(k, v); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] taken slide end threw %@", e]); DMMSWSlDrop(); gMSWTrack = 0; gMSWSwitching = NO; DMMSWRunPendingLaunch(@"the taken slide's end threw"); }
        [CATransaction flush];
        gMSWTrackEnding = YES;   // (SpringBoard is told "stay" for this gesture, as for any followed one)
        o_MSWGEnd(self, _cmd, transaction, gesture);
        gMSWTrackEnding = NO;
        inside = NO;
        return;
    }
    if (have) DMMSWSlSetOffset(DMMSWTrackOffset(tr.x - gMSWTrackZero));
    CGFloat o = gMSWSlStrip.transform.tx, v = DMMSWTrackLiftSpeed();
    NSInteger side = DMMSWTrackDecide(o, v);
    gMSWTrack = 3;
    DMLog([NSString stringWithFormat:@"[macswitcher] side swipe lifted at %.0f pt (%.0f pt/s, %.0f ms after the slide came up): %@", o, v, (CACurrentMediaTime() - gMSWTrackSince) * 1000.0,
        side ? [NSString stringWithFormat:@"to the desktop on the %@", side > 0 ? @"right" : @"left"] : @"back"]);
    @try { DMMSWTrackFinish(side, v); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] tracker end threw %@", e]); DMMSWSlDrop(); gMSWTrack = 0; gMSWSwitching = NO; DMMSWRunPendingLaunch(@"the side swipe's end threw"); }
    [CATransaction flush];   // (the spring to the render server before SpringBoard's own end, ~50 ms of its main thread, runs)
    gMSWTrackEnding = YES;   // (SpringBoard ends its gesture now -- its lift-off activation runs inside this call -- and is told "stay", DMMSWActivateWith)
    o_MSWGEnd(self, _cmd, transaction, gesture);
    gMSWTrackEnding = NO;
    inside = NO;
}
// The tick: a followed gesture that ended without an end (its gesture gone, or no longer held) goes back; one armed for long is let go.
static void DMMSWTrackTick(void) {
    CFTimeInterval now = CACurrentMediaTime();
    if (gMSWTrack == 2 && (!DMMSWGestureAlive(gMSWTrackGesture) || now - gMSWTrackSince > 20.0) && now - gMSWTrackAt > 0.5) {
        gMSWTrack = 3;
        if (gMSWTrackGrab) { DMLog(@"[macswitcher] the gesture that took the slide ended without its end: it goes to the nearest desktop"); DMMSWGrabFinish(DMMSWGrabDecide(gMSWSlStrip.transform.tx, 0), 0); return; }
        DMLog(@"[macswitcher] the followed gesture ended without its end: the slide goes back");
        DMMSWTrackFinish(0, 0);
    } else if (gMSWTrack == 1 && (!DMMSWGestureAlive(gMSWTrackGesture) || now - gMSWTrackAt > 6.0)) {
        DMMSWTrackDisarm();
    }
}
static id DMMSWActivateWith(id self, SEL _cmd, long long dest, id (*orig)(id, SEL, long long)) {
    static BOOL inside = NO;
    static CFTimeInterval lastAct = 0;
    // (Reduce Motion's modifier ends a side swipe by activating 0 itself -- "stay": with Reduce Motion iPadOS does not switch apps from the
    //  bottom edge -- while its final destination says 1 / 2, previous / next layout by a fast bottom swipe: that is the side swipe we take)
    long long eff = dest;
    if (dest == 0 && orig == DMMSWActOrigRM) { long long fd = DMMSWFinalDestinationOf(self); if (fd == 1 || fd == 2) eff = fd; }
    if (!inside) DMMSWMark([NSString stringWithFormat:@"lift: activating %lld (final %lld)", dest, eff]);
#if DEBUG
    if (!inside && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[mswprobe] activating destination %lld (final %lld, travel x %.0f, fingers went %@, %@)", dest, eff, DMMSWGestureTravelX(self),
        eff == 1 || eff == 2 ? (DMMSWFingersWentRight(self, eff) ? @"right" : @"left") : @"-", NSStringFromClass(object_getClass(self))]);
    if (!inside) DMSMTestBarRefreshSoon("/tmp/msb-test-barrefresh", @"the gesture's lift");
#endif
    if (!inside) gMSWHomeMod = self;
    if (!inside && gMSWTrackEnding) {   // (the slide follows this gesture: SpringBoard stays where it is, whatever it would have done -- the slide ends it)
        gMSWTookOverAt = CACurrentMediaTime();
        inside = YES;
        id r = orig(self, _cmd, 0);
        inside = NO;
        DMLog([NSString stringWithFormat:@"[macswitcher] gesture ended on %lld while the slide follows it: stay", eff]);
        return r;
    }
#if MSBD_EXT15
    // (the trackpad's swipe with the pointer on the iPadOS 15 desktop's display: up opens or closes its overview, sideways changes its desktop; the iPad stays as it is)
    if (!inside && gMSWExt15Gesture && eff >= 1 && eff <= 4 && gMSWGestHooked && DMMSWGesturesOn() && CACurrentMediaTime() - gMSWExt15At < 20.0) {
        BOOL up = gMSWExt15Gesture == 1 && eff >= 3;
        NSInteger side = gMSWExt15Gesture == 1 && eff < 3 ? (DMMSWFingersWentRight(self, eff) ? -1 : 1) : 0;   // (a flick the desktops did not follow)
        gMSWExt15Gesture = 0; gMSWTookOverAt = CACurrentMediaTime();
        inside = YES;
        id r = orig(self, _cmd, 0);
        inside = NO;
        DMLog([NSString stringWithFormat:@"[macswitcher] gesture ended on %lld with the pointer on the external display: stay%@", eff, up ? @", its overview" : @""]);
        if (up) DMMSWAsync(^{ DMMSWOpenOn(nil, @"the trackpad's swipe up"); });
        if (side) DMMSWAsync(^{ MSBExt15DeskStep(side, @"the trackpad's flick"); });
        return r;
    }
#endif
    // (1.8.7: a pointer push that came from another display is not the user's gesture on the iPad, whatever iPadOS made of it -- nothing of ours,
    //  no App Switcher, no app switch and no Home (row 6.6, iPad 2 over the cable on d39: such a push ended on Home took the iPad Home and Home
    //  Minimizes Windows minimized Tips): SpringBoard is told stay. 4 is never given in its place, nor is Home Minimizes Windows' lift run)
    if (!inside && eff >= 1 && eff <= 4 && gMSWGestHooked && DMMSWGesturesOn() && DMMSWFromOtherNow()) {
        gMSWFromOtherAt = 0;
        inside = YES;
        id r = orig(self, _cmd, 0);
        inside = NO;
        DMLog([NSString stringWithFormat:@"[macswitcher] gesture ended on %lld from a pointer that came from another display: stay, nothing opened", eff]);
        return r;
    }
    if (inside || (eff != 3 && eff != 1 && eff != 2) || !gMSWGestHooked || !DMMSWGesturesOn()) return orig(self, _cmd, dest);   // (gMSWGestHooked: hooked for Home Minimizes Windows alone, no takeover)
    dispatch_block_t act = nil;
    // (1.8.7: a gesture SpringBoard gave another display -- its own Mac Switcher there, its own desktops: DMMSWGestureScreen at the gesture's start)
    UIScreen *gs = gMSWGestureScreen && CACurrentMediaTime() - gMSWGestureScreenAt < 20.0 ? gMSWGestureScreen : nil;
    DMMSWModel *gm = gs ? DMMSWModelOfScreen(gs, NO) : nil;
    if (eff == 3 && gs) act = ^{ gMSWGestureAt = CACurrentMediaTime(); DM_FEATURE_MARK("msw-tv-gesture"); DMMSWOpenOn(gs, @"the App Switcher gesture on the other display"); };
    else if (gs) {
        if (gm && gm->desks.count >= 2) {
            BOOL fingerRight = DMMSWFingersWentRight(self, eff);
            NSInteger side = fingerRight ? -1 : 1;
            act = ^{ if (gm != DMMSWM() && !DMMSWUse(gm, @"a side swipe on the other display")) return; DM_FEATURE_MARK("msw-tv-gesture"); DMMSWSideRequest(side, 0, fingerRight ? @"swipe right (the other display)" : @"swipe left (the other display)"); };
        }
    }
    else if (eff == 3) act = ^{ gMSWGestureAt = CACurrentMediaTime(); DMMSWOpen(@"the App Switcher gesture"); };
    else if (DMMSWForMain() && DMMSWMulti()) {   // (the iPad's desktops, 1.8.7)
        // (which way, as on a Mac -- the desktop follows the fingers: moving left brings the desktop on the right, moving right the one on the left;
        //  touch and trackpad alike, DMMSWFingersWentRight). A side swipe the slide did not follow (a quick flick, Reduce Motion, the tracker off)
        // slides from rest at the fingers' speed; one made while a switch is still on its way sends that slide on at once (DMMSWSideRequest).
        BOOL fingerRight = DMMSWFingersWentRight(self, eff);
        NSInteger side = fingerRight ? -1 : 1;
        CGFloat v = MSBReduceMotion() ? 0 : DMMSWTrackLiftSpeed();
        act = ^{ DMMSWSideRequest(side, v, fingerRight ? @"swipe right" : @"swipe left"); };
    }
    if (!act) return orig(self, _cmd, dest);   // (1/2 with one desktop: the stock previous / next app)
    gMSWTookOverAt = CACurrentMediaTime();
    inside = YES;
    id r = orig(self, _cmd, 0);   // (0: stay on the current layout -- no App Switcher, no app switch)
    inside = NO;
    if (CACurrentMediaTime() - lastAct > 0.4) {   // (one action per gesture, should this fire more than once)
        lastAct = CACurrentMediaTime();
        DM_FEATURE_MARK("mac-switcher-gestures");
        DMLog([NSString stringWithFormat:@"[macswitcher] gesture ended on %lld: stay instead, ours runs", eff]);
        DMMSWAsync(act);
    }
    return r;
}
// Safety net (iPadOS 15: the gesture manager's completion; 16: the coordinator's): a gesture-initiated request that still asks for the App Switcher
// (mode 2) within a moment of a takeover is made a request without an environment change. With the remap above this never fires; it guards an
// unforeseen path only.
static void (*o_MSWComplete15)(id, SEL, id);
static void DMMSWComplete15(id self, SEL _cmd, id request) {
    static BOOL inside = NO;
    if (!inside && gMSWTookOverAt > 0 && CACurrentMediaTime() - gMSWTookOverAt < 0.6 && !DMMSWStockOnce()) {   // (never the menu's own stock switcher)
        inside = YES;
        @try {
            if (DMMSWHasMethod(object_getClass(request), @"unlockedEnvironmentMode", @"q@:") && ((long long (*)(id, SEL))objc_msgSend)(request, NSSelectorFromString(@"unlockedEnvironmentMode")) == 2
                && DMMSWHasMethod(object_getClass(request), @"setUnlockedEnvironmentMode:", @"v@:q")) {
                ((void (*)(id, SEL, long long))objc_msgSend)(request, NSSelectorFromString(@"setUnlockedEnvironmentMode:"), 0);
                DMLog(@"[macswitcher] safety net: a completion still asked for the App Switcher -> made a request without a change");
            }
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] completion check threw %@", e]); }
        inside = NO;
    }
    o_MSWComplete15(self, _cmd, request);
}
static NSString *gMSWDiagGestures = @"-";   // (untested iPadOS: which gesture hooks went on, for the StatusBar diagnostic record, DMMSWDiagLine)
// The lift's activation on each home gesture modifier that has it, once: the Mac Switcher's gestures (DMMSWHookGestures) and Home Minimizes
// Windows (StatusBar.x DMHomeAwayApplyPref) both ask for it; only the exact type is hooked, each class on its own.
static void DMMSWHookActivation(void) {
    if (gMSWActHooked) return;
    Class c = objc_getClass("SBHomeGestureSwitcherModifier");
    if (!DMMSWHasMethod(c, @"_responseForActivatingFinalDestination:", @"@@:q")) { DMLog(@"[macswitcher] the gesture's lift is not as expected here: it stays iPadOS's own"); return; }
    gMSWActHooked = YES;
    MSHookMessageEx(c, NSSelectorFromString(@"_responseForActivatingFinalDestination:"), (IMP)DMMSWActivate, (IMP *)&o_MSWActivate);
    Class rm = objc_getClass("SBReduceMotionHomeGestureSwitcherModifier");   // (Reduce Motion's own home gesture, DMMSWActivateRM)
    if (DMMSWHasMethod(rm, @"_responseForActivatingFinalDestination:", @"@@:q"))
        MSHookMessageEx(rm, NSSelectorFromString(@"_responseForActivatingFinalDestination:"), (IMP)DMMSWActivateRM, (IMP *)&o_MSWActivateRM);
    Class ce = objc_getClass("SBContinuousExposeHomeGestureSwitcherModifier");   // (Stage Manager's own home gesture, iPadOS 17+: DMMSWActivateCE)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17 && DMMSWHasMethod(ce, @"_hasPausedEnoughForFlyIn", @"B@:")
        && DMMSWHasMethod(ce, @"_responseForActivatingFinalDestination:", @"@@:q"))
        MSHookMessageEx(ce, NSSelectorFromString(@"_responseForActivatingFinalDestination:"), (IMP)DMMSWActivateCE, (IMP *)&o_MSWActivateCE);
    DMLog([NSString stringWithFormat:@"[macswitcher] the gesture's lift hooked (home gesture%@%@)", o_MSWActivateRM ? @", Reduce Motion's" : @"", o_MSWActivateCE ? @", Stage Manager's" : @""]);
}
static void DMMSWHookGestures(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBHomeGestureSwitcherModifier");
    Class gm = objc_getClass("SBFluidSwitcherGestureManager"), co = objc_getClass("SBMainSwitcherControllerCoordinator");
    BOOL ok15 = DMMSWHasMethod(gm, @"completeGestureWithTransitionRequest:", @"v@:@"), ok16 = DMMSWHasMethod(co, @"handleTransitionRequestForGestureComplete:", @"v@:@");
    // (iPadOS 17 -- 17.0.3 headers, 17.6.1 code, and 18.2 --: -handleTransitionRequestForGestureComplete: is the gesture MANAGER's, the coordinator
    //  has none. Asked only where neither of the two above is there, so 15/16 keep exactly the path they had.)
    BOOL okGM = !ok15 && !ok16 && DMMSWHasMethod(gm, @"handleTransitionRequestForGestureComplete:", @"v@:@");
    Ivar multi = c ? class_getInstanceVariable(c, "_inMultitasking") : NULL, dragged = c ? class_getInstanceVariable(c, "_selectedAppLayout") : NULL;
    BOOL cards = DMMSWHasMethod(c, @"visibleAppLayouts", @"@@:") && multi && !strcmp(ivar_getTypeEncoding(multi), "B") && dragged && ivar_getTypeEncoding(dragged)[0] == '@';
    BOOL dest = DMMSWHasMethod(c, @"_responseForActivatingFinalDestination:", @"@@:q");
    if (!dest || !cards || (!ok15 && !ok16 && !okGM)) {
        gMSWDiagGestures = [NSString stringWithFormat:@"none(cards%d,dest%d,done0)", cards, dest];
        DMLog(@"[macswitcher] the gesture hooks are not as expected here: the gestures stay iPadOS's own");
        return;
    }
    gMSWMultiIv = multi; gMSWSelIv = dragged;
    MSHookMessageEx(c, NSSelectorFromString(@"visibleAppLayouts"), (IMP)DMMSWVisible, (IMP *)&o_MSWVisible);
    DMMSWHookActivation();   // (the lift: also Home Minimizes Windows' -- in already when that came first)
    if (ok15) MSHookMessageEx(gm, NSSelectorFromString(@"completeGestureWithTransitionRequest:"), (IMP)DMMSWComplete15, (IMP *)&o_MSWComplete15);
    else if (ok16) MSHookMessageEx(co, NSSelectorFromString(@"handleTransitionRequestForGestureComplete:"), (IMP)DMMSWComplete15, (IMP *)&o_MSWComplete15);
    else MSHookMessageEx(gm, NSSelectorFromString(@"handleTransitionRequestForGestureComplete:"), (IMP)DMMSWComplete15, (IMP *)&o_MSWComplete15);
    gMSWGestHooked = YES;   // (the takeover: DMMSWActivateWith)
    gMSWDiagGestures = ok15 ? @"cards,dest,done:gm15" : ok16 ? @"cards,dest,done:co16" : @"cards,dest,done:gm17";
    DMLog(@"[macswitcher] gesture hook installed (iPadOS's cards kept out of its multitasking, destination remapped at the source)");
    // the side swipe that follows the fingers (the tracker): the gesture manager's begin / update / end of each gesture
    if (DMMSWHasMethod(gm, @"fluidSwitcherGestureTransaction:didBeginGesture:", @"v@:@@") && DMMSWHasMethod(gm, @"fluidSwitcherGestureTransaction:didUpdateGesture:", @"v@:@@")
        && DMMSWHasMethod(gm, @"fluidSwitcherGestureTransaction:didEndGesture:", @"v@:@@")) {
        MSHookMessageEx(gm, NSSelectorFromString(@"fluidSwitcherGestureTransaction:didBeginGesture:"), (IMP)DMMSWGBegin, (IMP *)&o_MSWGBegin);
        MSHookMessageEx(gm, NSSelectorFromString(@"fluidSwitcherGestureTransaction:didUpdateGesture:"), (IMP)DMMSWGUpdate, (IMP *)&o_MSWGUpdate);
        MSHookMessageEx(gm, NSSelectorFromString(@"fluidSwitcherGestureTransaction:didEndGesture:"), (IMP)DMMSWGEnd, (IMP *)&o_MSWGEnd);
        gMSWDiagGestures = [gMSWDiagGestures stringByAppendingString:@",track"];
        DMLog(@"[macswitcher] side swipes followed by the fingers (gesture updates hooked)");
    } else DMLog(@"[macswitcher] the gesture manager's updates are not as expected here: side swipes slide at the lift only");
    // (Reduce Motion's own home gesture: its lift hooked by DMMSWHookActivation -- its modifier ends a swipe at the pause it reads, the finger
    //  still down, and the Mac Switcher opens there as its App Switcher would)
    if (o_MSWActivateRM) DMLog(@"[macswitcher] gesture hook installed for Reduce Motion's home gesture too");
    else DMLog(@"[macswitcher] Reduce Motion's home gesture is not as expected here: with Reduce Motion on, the gestures stay iPadOS's own");
    Class ce =objc_getClass("SBContinuousExposeHomeGestureSwitcherModifier");   // (Stage Manager's own home gesture, iPadOS 17+: DMMSWActivateCE)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17 && DMMSWHasMethod(ce, @"_hasPausedEnoughForFlyIn", @"B@:")
        && DMMSWHasMethod(ce, @"_responseForActivatingFinalDestination:", @"@@:q")) {
        MSHookMessageEx(ce, NSSelectorFromString(@"_hasPausedEnoughForFlyIn"), (IMP)DMMSWFlyInCE, (IMP *)&o_MSWFlyInCE);   // (its lift: DMMSWHookActivation)
        gMSWDiagGestures = [gMSWDiagGestures stringByAppendingString:@",ce17"];
        DMLog(@"[macswitcher] gesture hook installed for Stage Manager's home gesture too (iPadOS 17+)");
        // (308: no card waiting by the edge is drawn while the gesture is ours, DMMSWOpacityCE -- only where its three methods and the two ivars
        //  are as read on 18.5; else as before, and the diagnostic line says so)
        Ivar cs = class_getInstanceVariable(ce, "_selectedAppLayout"), ct = class_getInstanceVariable(ce, "_translation");
        if (cs && ivar_getTypeEncoding(cs)[0] == '@' && ct && !strncmp(ivar_getTypeEncoding(ct), "{CGPoint=", 9)   // (read on 18.5: {CGPoint="x"d"y"d})
            && DMMSWHasMethod(ce, @"opacityForLayoutRole:inAppLayout:atIndex:", @"d@:q@Q")
            && DMMSWHasMethod(ce, @"frameForIndex:", @"{CGRect={CGPoint=dd}{CGSize=dd}}@:Q") && DMMSWHasMethod(ce, @"containerViewBounds", @"{CGRect={CGPoint=dd}{CGSize=dd}}@:")) {
            gMSWSelIvCE = cs; gMSWTransIvCE = ct;
            MSHookMessageEx(ce, NSSelectorFromString(@"opacityForLayoutRole:inAppLayout:atIndex:"), (IMP)DMMSWOpacityCE, (IMP *)&o_MSWOpacityCE);
            gMSWDiagGestures = [gMSWDiagGestures stringByAppendingString:@",cecards"];
            DMLog(@"[macswitcher] Stage Manager's home gesture: no iPadOS card waiting by the edge is drawn while the gesture is ours");
        } else DMLog(@"[macswitcher] Stage Manager's home gesture's cards are not as expected here: its cards are drawn as before");
    }
}
// The StatusBar diagnostic record's Mac Switcher line (untested iPadOS: StatusBar.x DMSBDiagFlush). Compact, no spaces: on, self-check, the
// gesture hooks and which completion they found, the App Switcher toggle, and the desktops. Names and numbers only.
static NSString *DMMSWDiagLine(void) {
    return [NSString stringWithFormat:@"msw on%d,check%d,gest:%@,appsw%d,stock:%@,desks%lu", gMSWOn, DMMSWSelfCheck(), gMSWDiagGestures, DMMSWAppSwitcherAvailable(), gMSWDiagStock, (unsigned long)gMSWDesks.count];
}

// Settings > Status Bar > Mac Switcher (DMLoadPrefs).
static void DMMSWApplyPref(BOOL want) {
    BOOL on = want && DMMSWOSOK() && DMMSWSelfCheck();
    if (on == gMSWOn) return;
    gMSWOn = on;
    DMLog([NSString stringWithFormat:@"[macswitcher] Mac Switcher %@", on ? @"on" : @"off"]);
    if (on) { DMMSWHookKeys(); DMMSWHookGestures(); DMMSWHookStockPaths(); DMMSWWatchMemory(); DMMSWLoad(); DMMSWBringBack(); DMMSWWatchDisplays(); }   // (the desktops kept at the last off, item 14)
    if (!on) DMMSWAsync(^{
        if (gMSWOn) return;   // (on again before this ran: nothing to take down -- collapsed now, the desktops just loaded would go)
        DMMSWDropFinishNow();
        DMMSWEndOtherDisplay(@"the Mac Switcher went off");   // (1.8.7: a session on another display ends at once; the iPad's model in use)
        DMMSWGiveUpSwitch(@"the Mac Switcher went off");      // (the iPad's running switch ends too, before its desktops become one: audit L81)
        if (DMMSWIsOpen()) DMMSWClose(nil, NO);
        if (gMSWTrack) { DMMSWSlDrop(); gMSWTrack = 0; gMSWTrackPic = nil; }   // (a slide following the fingers goes with the switch)
        gMSWLiftPic = nil; DMMSWOpenShotDrop();
        DMMSWKeepForLater();   // (what it has, kept for when it is on again: 1.5.2 item 14)
        DMMSWCollapse();
    });
}

#if DEBUG
// ==== probes (debug builds only, read-only): what SpringBoard decides during the bottom-edge gestures ====
// Logged as "[mswprobe] ...": the gesture type and the recogniser it came from, each change of the final destination (Home / App Switcher /
// arc swipe ...), the hold moment (the App Switcher's fly-in), the destination at the end and the environment mode the transition goes to.
// Every hook checks the method's type encoding first and only reads; a re-entered call goes straight to the original.
static CFTimeInterval gMSWProbeBegan = 0;
static long long gMSWProbeDest = LLONG_MIN, gMSWProbeType = LLONG_MIN;
static BOOL gMSWProbeHold = NO;
static void *gMSWProbeFDInst[4]; static long long gMSWProbeFDLast[4];   // (each final-destination modifier's own last answer: two of them answer)
static int DMMSWProbeMs(void) { return gMSWProbeBegan > 0 ? (int)((CACurrentMediaTime() - gMSWProbeBegan) * 1000.0) : -1; }
// The decision's inputs as SpringBoard has them (read-only, each ivar's type checked): the destination modifier's velocity and translation, its
// adaptive thresholds (the App Switcher's pause speed, Home's minimum speed) and acceleration dip, and the gesture modifier's hold count (frames the
// finger held still while lifting would open the App Switcher).
static long long DMMSWIvarQ(id o, const char *name);   // (below)
static double DMMSWProbeIvarD(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || strcmp(t, "d")) return NAN;
    double v; memcpy(&v, (const char *)(__bridge const void *)o + ivar_getOffset(iv), sizeof v); return v;
}
static CGPoint DMMSWProbeIvarP(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || strncmp(t, "{CGPoint", 8)) return CGPointMake(NAN, NAN);
    CGPoint v; memcpy(&v, (const char *)(__bridge const void *)o + ivar_getOffset(iv), sizeof v); return v;
}
static int DMMSWProbeIvarB(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || strcmp(t, "B")) return -1;
    return *((const char *)(__bridge const void *)o + ivar_getOffset(iv)) ? 1 : 0;
}
static NSString *DMMSWProbeState(id fd) {
    id hg = gMSWHomeMod;
    if (!fd && hg) { Ivar iv = class_getInstanceVariable(object_getClass(hg), "_finalDestinationModifier"); if (iv && ivar_getTypeEncoding(iv)[0] == '@') fd = object_getIvar(hg, iv); }
    CGPoint v = DMMSWProbeIvarP(fd, "_velocity"), tr = DMMSWProbeIvarP(fd, "_translation");
    return [NSString stringWithFormat:@"v %.0f,%.0f tr %.0f,%.0f pauseThr %.0f homeMinV %.0f dip %d hold %lld multi %d", v.x, v.y, tr.x, tr.y,
        DMMSWProbeIvarD(fd, "_adaptivePauseVelocityThresholdForAppSwitcher"), DMMSWProbeIvarD(fd, "_adaptiveMinimumYVelocityForHome"),
        DMMSWProbeIvarB(fd, "_hasSeenAccelerationDipForAppSwitcher"), DMMSWIvarQ(hg, "_gestureHoldTimer"), DMMSWProbeIvarB(hg, "_inMultitasking")];
}
static long long gMSWProbeHoldMax = 0; static int gMSWProbeFlyMs = -1;
static void DMMSWProbeFlyIn(id modifier, BOOL stock) {   // (each display frame of a home gesture: SpringBoard's own fly-in rule, asked)
    static BOOL inside = NO;
    if (inside) return;
    inside = YES;
    long long h = DMMSWIvarQ(modifier, "_gestureHoldTimer");
    if (h != LLONG_MIN && h > gMSWProbeHoldMax) gMSWProbeHoldMax = h;
    if (stock && gMSWProbeFlyMs < 0) {
        gMSWProbeFlyMs = DMMSWProbeMs();
        DMLog([NSString stringWithFormat:@"[mswprobe] STOCK FLY-IN (paused enough) at +%d ms: %@", gMSWProbeFlyMs, DMMSWProbeState(nil)]);
    }
    inside = NO;
}

// ==== measurement: a frame recording of a desktop switch or a gesture (armed while /tmp/msw-rec exists) ====
// From a gesture's or a switch's start to a moment after it is over, every display frame of SpringBoard's main thread is one line "t dt rs x a":
// t ms since the start, dt the gap since the frame before (a main-thread stall is a long one), rs how many frames the render server (backboardd)
// drew meanwhile (CARenderServerGetFrameCounter -- a committed animation is played there on its own, so a main-thread stall need not cost one of
// its frames), x / a the tracked view's on-screen translation and opacity (presentation layer). Gesture events ("U t tx ty vx vy lx ly fd") and
// marks ("M t name") go in between. At the end everything is appended to /tmp/msw-rec.log and one summary line goes to the debug log: main
// frames, slow ones (over 1.5 periods), the longest gap and where, and while the slide ran (marks "slide ..." .. "slide end") the render server's
// frames against the display's. Nothing is written per frame.
@interface DMMSWRecTarget : NSObject
- (void)tick:(CADisplayLink *)l;
@end
static CADisplayLink *gMSWRecLink;
static DMMSWRecTarget *gMSWRecTarget;
static CFTimeInterval gMSWRecT0, gMSWRecPrev, gMSWRecStopAt;
static uint32_t gMSWRecRS;
static NSMutableString *gMSWRecLines, *gMSWRecMarks;
static NSString *gMSWRecWhy;
static int gMSWRecNo, gMSWRecFrames, gMSWRecSlow, gMSWRecEvents;
static double gMSWRecMaxGap, gMSWRecMaxAt, gMSWRecPeriod = 8.333, gMSWRecSlideDisp, gMSWRecSlideRend, gMSWRecSlideMaxGap;
static BOOL gMSWRecInSlide, gMSWRecNoRS;
static __weak UIView *gMSWRecView, *gMSWRecCard;
static uint32_t DMMSWRecRS(void) {
    if (gMSWRecNoRS) return 0;   // (/tmp/msw-rec-nors: no render-server frame count -- that call waits on the server, and a busy server stalls the recorder's frames)
    static uint32_t (*fn)(mach_port_t); static BOOL tried;
    if (!tried) { tried = YES; fn = (uint32_t (*)(mach_port_t))dlsym(RTLD_DEFAULT, "CARenderServerGetFrameCounter"); }
    return fn ? fn(MACH_PORT_NULL) : 0;
}
static double DMMSWRecT(void) { return (CACurrentMediaTime() - gMSWRecT0) * 1000.0; }
static void DMMSWRecFinish(void) {
    [gMSWRecLink invalidate]; gMSWRecLink = nil;
    NSString *sum = [NSString stringWithFormat:@"[mswrec] #%d %@: %.0f ms, %d main frames (period %.2f ms), %d slow (> 1.5 periods), longest %.1f ms at +%.0f; slide: render %.0f of %.0f display frames (%.0f dropped), longest main gap in it %.1f ms; %d events; marks:%@",
        gMSWRecNo, gMSWRecWhy, DMMSWRecT(), gMSWRecFrames, gMSWRecPeriod, gMSWRecSlow, gMSWRecMaxGap, gMSWRecMaxAt, gMSWRecSlideRend, gMSWRecSlideDisp, MAX(0.0, gMSWRecSlideDisp - gMSWRecSlideRend), gMSWRecSlideMaxGap, gMSWRecEvents, gMSWRecMarks];
    DMLog(sum);
    NSString *all = [NSString stringWithFormat:@"# %@\n%@", sum, gMSWRecLines];
    gMSWRecLines = nil; gMSWRecMarks = nil;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        FILE *f = fopen("/tmp/msw-rec.log", "a");
        if (f) { fputs(all.UTF8String, f); fclose(f); }
    });
}
@implementation DMMSWRecTarget
- (void)tick:(CADisplayLink *)l {
    if (!gMSWRecLines) { [l invalidate]; return; }
    CFTimeInterval now = l.timestamp;
    uint32_t rs = DMMSWRecRS(), drs = rs - gMSWRecRS;
    gMSWRecRS = rs;
    double period = (l.targetTimestamp - l.timestamp) * 1000.0;
    if (period > 3.0 && period < 40.0) gMSWRecPeriod = period;
    double dt = gMSWRecPrev > 0 ? (now - gMSWRecPrev) * 1000.0 : 0, t = (now - gMSWRecT0) * 1000.0;
    gMSWRecPrev = now;
    if (dt > 0) {
        gMSWRecFrames++;
        if (dt > gMSWRecPeriod * 1.5) gMSWRecSlow++;
        if (dt > gMSWRecMaxGap) { gMSWRecMaxGap = dt; gMSWRecMaxAt = t; }
        if (gMSWRecInSlide) { gMSWRecSlideDisp += MAX(1.0, round(dt / gMSWRecPeriod)); gMSWRecSlideRend += drs; gMSWRecSlideMaxGap = MAX(gMSWRecSlideMaxGap, dt); }
    }
    [gMSWRecLines appendFormat:@"%.1f %.1f %u", t, dt, drs];
    UIView *v = gMSWRecView;
    if (v.window) { CALayer *pl = v.layer.presentationLayer ?: v.layer; [gMSWRecLines appendFormat:@" x%.1f a%.2f", pl.transform.m41, pl.opacity]; }
    UIView *c = gMSWRecCard;
    if (c.window) {   // (the stock visuals: where SpringBoard draws the full-screen app's scene view now)
        CALayer *pl = c.layer.presentationLayer ?: c.layer, *wl = c.window.layer.presentationLayer ?: c.window.layer;
        CGRect r = [pl convertRect:pl.bounds toLayer:wl];
        [gMSWRecLines appendFormat:@" card %.0f,%.0f %.0fx%.0f", r.origin.x, r.origin.y, r.size.width, r.size.height];
    }
    UIWindow *al = DMActiveEngine() == DMEngineAerial ? DMWindowLayer() : nil;
    if (al) [gMSWRecLines appendFormat:@" aw%d/%.2f", al.hidden, (al.layer.presentationLayer ?: al.layer).opacity];
    [gMSWRecLines appendString:@"\n"];
    if (CACurrentMediaTime() >= gMSWRecStopAt) DMMSWRecFinish();
}
@end
static void DMMSWRecBegin(NSString *why) {
    if (!DMTestFlag("/tmp/msw-rec")) return;
    if (gMSWRecLines) {   // (one recording: a switch that a gesture started is part of the gesture's)
        gMSWRecWhy = [gMSWRecWhy stringByAppendingFormat:@" + %@", why];
        gMSWRecStopAt = MAX(gMSWRecStopAt, CACurrentMediaTime() + 6.0);
        return;
    }
    gMSWRecNo++; gMSWRecWhy = why;
    gMSWRecNoRS = DMTestFlag("/tmp/msw-rec-nors");
    gMSWRecLines = [NSMutableString string]; gMSWRecMarks = [NSMutableString string];
    gMSWRecT0 = CACurrentMediaTime(); gMSWRecPrev = 0; gMSWRecStopAt = gMSWRecT0 + 6.0; gMSWRecRS = DMMSWRecRS();
    gMSWRecFrames = gMSWRecSlow = gMSWRecEvents = 0; gMSWRecMaxGap = gMSWRecMaxAt = gMSWRecSlideDisp = gMSWRecSlideRend = gMSWRecSlideMaxGap = 0;
    gMSWRecInSlide = NO; gMSWRecView = nil; gMSWRecCard = nil;
    if (DMTestFlag("/tmp/msw-rec-card")) { SBApplication *front = DMFrontApp(); if (front && DMFullScreenAppInFront()) gMSWRecCard = DMMSWFullScreenView([front bundleIdentifier], NO); }
    if (!gMSWRecTarget) gMSWRecTarget = [DMMSWRecTarget new];
    gMSWRecLink = [CADisplayLink displayLinkWithTarget:gMSWRecTarget selector:@selector(tick:)];
    if ([gMSWRecLink respondsToSelector:@selector(setPreferredFrameRateRange:)]) gMSWRecLink.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    [gMSWRecLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
static void DMMSWRecMark(NSString *mark) {
    if (!gMSWRecLines || !mark) return;
    double t = DMMSWRecT();
    [gMSWRecLines appendFormat:@"M %.1f %@\n", t, mark];
    [gMSWRecMarks appendFormat:@" %@ +%.0f;", mark, t];
    if ([mark hasPrefix:@"slide end"]) gMSWRecInSlide = NO;
    else if ([mark hasPrefix:@"slide"]) gMSWRecInSlide = YES;
}
static void DMMSWRecEndAfter(double seconds) { if (gMSWRecLines) gMSWRecStopAt = CACurrentMediaTime() + seconds; }
static void DMMSWRecTrack(UIView *v) { if (gMSWRecLines) gMSWRecView = v; }
static CGPoint DMMSWPointOf(id o, NSString *sel) {   // (a CGPoint getter, read only when it is one)
    if (!o || !DMMSWHasMethod(object_getClass(o), sel, @"{CGPoint=dd}@:")) return CGPointMake(NAN, NAN);
    return ((CGPoint (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(sel));
}
// One gesture event into the recording (tag B / U / E: begin, update, end), as SpringBoard's gesture has it.
static void DMMSWRecEvent(id gesture, NSString *tag) {
    if (!gMSWRecLines) return;
    id ev = gesture && DMMSWHasMethod(object_getClass(gesture), @"gestureEvent", @"@@:") ? DMCall(gesture, @"gestureEvent") : nil;
    static BOOL told = NO;
    if (!told && ev) {
        told = YES;
        DMLog([NSString stringWithFormat:@"[mswrec] gesture event class %@: translation %d velocity %d location %d phase %d", NSStringFromClass([ev class]),
            DMMSWHasMethod(object_getClass(ev), @"translationInContainerView", @"{CGPoint=dd}@:"), DMMSWHasMethod(object_getClass(ev), @"velocityInContainerView", @"{CGPoint=dd}@:"),
            DMMSWHasMethod(object_getClass(ev), @"locationInContainerView", @"{CGPoint=dd}@:"), DMMSWHasMethod(object_getClass(ev), @"phase", @"q@:")]);
    }
    CGPoint tr = DMMSWPointOf(ev, @"translationInContainerView"), ve = DMMSWPointOf(ev, @"velocityInContainerView"), lo = DMMSWPointOf(ev, @"locationInContainerView");
    gMSWRecEvents++;
    [gMSWRecLines appendFormat:@"%@ %.1f %.1f %.1f %.0f %.0f %.1f %.1f %lld\n", tag, DMMSWRecT(), tr.x, tr.y, ve.x, ve.y, lo.x, lo.y, gMSWProbeDest];
}
static NSString *DMMSWIvarNameOf(id owner, id value) {
    unsigned n = 0; Ivar *list = class_copyIvarList(object_getClass(owner), &n);
    NSString *name = nil;
    for (unsigned i = 0; i < n && !name; i++) {
        const char *t = ivar_getTypeEncoding(list[i]);
        if (t && t[0] == '@' && object_getIvar(owner, list[i]) == value) name = @(ivar_getName(list[i]));
    }
    free(list);
    return name ?: @"?";
}
static long long (*o_MSWGestureType)(id, SEL, id);
static long long DMMSWProbeGestureType(id self, SEL _cmd, UIGestureRecognizer *g) {
    static BOOL inside = NO;
    long long t = o_MSWGestureType(self, _cmd, g);
    if (inside) return t;
    inside = YES;
    static __weak id lastG; static long long lastT = LLONG_MIN; static CFTimeInterval lastAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (g != lastG || t != lastT || now - lastAt > 1.0) {
        lastG = g; lastT = t; lastAt = now;
        NSUInteger touches = [g isKindOfClass:[UIGestureRecognizer class]] ? g.numberOfTouches : 0;
        DMLog([NSString stringWithFormat:@"[mswprobe] gesture type %lld from %@ (%@, state %ld, touches %lu)", t, DMMSWIvarNameOf(self, g), NSStringFromClass([g class]), [g isKindOfClass:[UIGestureRecognizer class]] ? (long)g.state : -1L, (unsigned long)touches]);
    }
    inside = NO;
    return t;
}
static long long DMMSWGestureFieldQ(id gesture, NSString *sel) {
    return DMMSWHasMethod(object_getClass(gesture), sel, @"q@:") ? ((long long (*)(id, SEL))objc_msgSend)(gesture, NSSelectorFromString(sel)) : LLONG_MIN;
}
static void (*o_MSWDidBegin)(id, SEL, id, id);
static void DMMSWProbeDidBegin(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
    if (inside) { o_MSWDidBegin(self, _cmd, transaction, gesture); return; }
    inside = YES;
    gMSWProbeBegan = CACurrentMediaTime(); gMSWProbeDest = LLONG_MIN; gMSWProbeHold = NO; gMSWProbeHoldMax = 0; gMSWProbeFlyMs = -1;
    memset(gMSWProbeFDInst, 0, sizeof gMSWProbeFDInst);
    gMSWProbeType = DMMSWGestureFieldQ(gesture, @"type");
    DMMSWRecBegin([NSString stringWithFormat:@"gesture type %lld", gMSWProbeType]);
    DMMSWMark(@"gesture begin");
    DMMSWRecEvent(gesture, @"B");
    DMLog([NSString stringWithFormat:@"[mswprobe] BEGIN gesture type %lld, transaction %@", gMSWProbeType, NSStringFromClass([transaction class])]);
    inside = NO;
    o_MSWDidBegin(self, _cmd, transaction, gesture);
}
static void (*o_MSWDidEnd)(id, SEL, id, id);
static void DMMSWProbeDidEnd(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
    if (!inside) { inside = YES;
    DMMSWRecEvent(gesture, @"E");
    DMMSWMark(@"gesture end");
    DMMSWRecEndAfter(1.6);
    DMLog([NSString stringWithFormat:@"[mswprobe] END gesture type %lld after %d ms: last final destination %lld, hold %d, stock fly-in %d ms, hold frames max %lld; at the end %@", DMMSWGestureFieldQ(gesture, @"type"), DMMSWProbeMs(), gMSWProbeDest, gMSWProbeHold, gMSWProbeFlyMs, gMSWProbeHoldMax, DMMSWProbeState(nil)]);
    inside = NO; }
    o_MSWDidEnd(self, _cmd, transaction, gesture);
}
// (measurement: each update of the gesture -- its event's translation, velocity and place, as SpringBoard reads them -- into the running recording)
static void (*o_MSWDidUpdate)(id, SEL, id, id);
static void DMMSWProbeDidUpdate(id self, SEL _cmd, id transaction, id gesture) {
    static BOOL inside = NO;
    if (!inside && !gMSWTrack) { inside = YES; DMMSWRecEvent(gesture, @"U"); inside = NO; }   // (a followed gesture's updates are recorded by the tracker)
    o_MSWDidUpdate(self, _cmd, transaction, gesture);
}
static long long (*o_MSWFinalDest)(id, SEL);
static long long DMMSWProbeFinalDest(id self, SEL _cmd) {
    static BOOL inside = NO;
    long long d = o_MSWFinalDest(self, _cmd);
    if (inside) return d;
    int slot = -1;
    for (int i = 0; i < 4 && slot < 0; i++) if (gMSWProbeFDInst[i] == (__bridge void *)self) slot = i;
    if (slot < 0) { for (int i = 0; i < 4 && slot < 0; i++) if (!gMSWProbeFDInst[i]) slot = i; if (slot < 0) slot = 0; gMSWProbeFDInst[slot] = (__bridge void *)self; gMSWProbeFDLast[slot] = LLONG_MIN; }
    if (d == gMSWProbeFDLast[slot]) return d;
    inside = YES;
    gMSWProbeFDLast[slot] = d;
    gMSWProbeDest = d;
    id reason = DMMSWHasMethod(object_getClass(self), @"finalDestinationReason", @"@@:") ? ((id (*)(id, SEL))objc_msgSend)(self, NSSelectorFromString(@"finalDestinationReason")) : nil;
    DMLog([NSString stringWithFormat:@"[mswprobe] final destination -> %lld at +%d ms (reason %@) [FD %p] %@", d, DMMSWProbeMs(), [reason isKindOfClass:[NSString class]] ? reason : NSStringFromClass([reason class]), self, DMMSWProbeState(self)]);
    inside = NO;
    return d;
}
static BOOL (*o_MSWPaused)(id, SEL);
static BOOL DMMSWProbePaused(id self, SEL _cmd) {
    static BOOL inside = NO;
    BOOL y = o_MSWPaused(self, _cmd);
    if (inside) return y;
    inside = YES;
    DMMSWProbeFlyIn(self, y);   // (each display frame of a home gesture: SpringBoard's own answer, its hold count)
    if (y && !gMSWProbeHold) { gMSWProbeHold = YES; DMLog([NSString stringWithFormat:@"[mswprobe] HOLD (paused enough for the fly-in) at +%d ms, final destination %lld", DMMSWProbeMs(), gMSWProbeDest]); }
    inside = NO;
    return y;
}
static NSString *DMMSWProbeChain(id m) {   // (the modifier's parents up to the root, and the root's delegate)
    NSMutableString *c = [NSMutableString string];
    id top = m;
    for (int i = 0; i < 8 && m; i++) { [c appendFormat:@"%@%@", i ? @" < " : @"", NSStringFromClass([m class])]; top = m; m = DMCall(m, @"parentModifier"); }
    id del = DMCall(top, @"delegate");
    [c appendFormat:@" | delegate %@ %p", del ? NSStringFromClass([del class]) : @"-", del];
    return c;
}
static long long DMMSWIvarQ(id o, const char *name) {   // (a long long ivar, read only when it is one)
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return t && !strcmp(t, "q") ? *(long long *)((uint8_t *)(__bridge void *)o + ivar_getOffset(iv)) : LLONG_MIN;
}
static id (*o_MSWEndResponse)(id, SEL, id, long long);
static id DMMSWProbeEndResponse(id self, SEL _cmd, id event, long long dest) {
    static BOOL inside = NO;
    if (!inside) { inside = YES;
        id sel = nil; Ivar iv = class_getInstanceVariable(object_getClass(self), "_selectedAppLayout"); if (iv && ivar_getTypeEncoding(iv)[0] == '@') sel = object_getIvar(self, iv);
        DMLog([NSString stringWithFormat:@"[mswprobe] gesture end event: final destination %lld at +%d ms [HG %p start mode %lld, selected %@] %@", dest, DMMSWProbeMs(), self, DMMSWIvarQ(self, "_startingEnvironmentMode"), sel ? DMCall(sel, @"succinctDescription") : @"-", DMMSWProbeChain(self)]);
        inside = NO; }
    id r = o_MSWEndResponse(self, _cmd, event, dest);
    if (!inside) { inside = YES; DMLog([NSString stringWithFormat:@"[mswprobe]   -> response %@", r ? DMCall(r, @"succinctDescription") ?: NSStringFromClass([r class]) : @"nil"]); inside = NO; }
    return r;
}
static void (*o_MSWComplete)(id, SEL, id);
static void DMMSWProbeComplete(id self, SEL _cmd, id request) {
    static BOOL inside = NO;
    if (inside) { o_MSWComplete(self, _cmd, request); return; }
    inside = YES;
    long long mode = DMMSWHasMethod(object_getClass(request), @"unlockedEnvironmentMode", @"q@:") ? ((long long (*)(id, SEL))objc_msgSend)(request, NSSelectorFromString(@"unlockedEnvironmentMode")) : LLONG_MIN;
    DMLog([NSString stringWithFormat:@"[mswprobe] complete: transition request to environment mode %lld (%@) at +%d ms: %@%@", mode, NSStringFromClass([request class]), DMMSWProbeMs(), DMCall(request, @"succinctDescription"), DMTestFlag("/tmp/msw-stack") ? DMProbeStack() : @""]);
    inside = NO;
    o_MSWComplete(self, _cmd, request);
}
static id (*o_MSWRMEnd)(id, SEL, id);
static id DMMSWProbeRMEnd(id self, SEL _cmd, id event) {   // (Reduce Motion's home gesture: what its end does -- the response it returns)
    static BOOL inside = NO;
    id r = o_MSWRMEnd(self, _cmd, event);
    if (inside) return r;
    inside = YES;
    NSString *d = [[r description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    DMLog([NSString stringWithFormat:@"[mswprobe] Reduce Motion gesture end at +%d ms: destination %lld, response %@", DMMSWProbeMs(), DMMSWGestureFieldQ(self, @"currentFinalDestination"), d.length > 600 ? [d substringToIndex:600] : d]);
    inside = NO;
    return r;
}
static void DMMSWProbeHook(const char *cls, NSString *sel, NSString *types, IMP repl, IMP *orig) {
    Class c = objc_getClass(cls);
    if (!DMMSWHasMethod(c, sel, types)) { DMLog([NSString stringWithFormat:@"[mswprobe] not hooked: -[%s %@] missing or not %@", cls, sel, types]); return; }
    MSHookMessageEx(c, NSSelectorFromString(sel), repl, orig);
}
// ---- (debug, /tmp/msw-wsprobe) workspace transitions: every request SpringBoard executes (one line) and who asked -- what a Home press, a launch
// and the keyboard's / accessibility's App Switcher ask for (F8, M-4) ----
static NSString *DMMSWProbeStackN(int n) {
    NSMutableString *m = [NSMutableString string]; NSArray *ra = [NSThread callStackReturnAddresses];
    for (NSUInteger i = 1; i < MIN(ra.count, (NSUInteger)n + 1); i++) [m appendFormat:@"\n  %@", DMNearestObjCMethod((uintptr_t)ptrauth_strip((void *)[ra[i] unsignedLongValue], ptrauth_key_asia))];
    return m;
}
static BOOL (*o_MSWWSExec)(id, SEL, id, unsigned long long, id);
static BOOL DMMSWProbeWSExec(id self, SEL _cmd, id req, unsigned long long opts, id validator) {
    BOOL on = DMTestFlag("/tmp/msw-wsprobe");
    if (on) {
        NSString *d = [[req description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
        while ([d rangeOfString:@"  "].location != NSNotFound) d = [d stringByReplacingOccurrencesOfString:@"  " withString:@" "];
        DMLog([NSString stringWithFormat:@"[mswws] execute (options %llu): %@%@", opts, d.length > 4000 ? [d substringToIndex:4000] : d, DMMSWProbeStackN(14)]);
    }
    CFTimeInterval t = CACurrentMediaTime();
    BOOL r = o_MSWWSExec(self, _cmd, req, opts, validator);
    if (on) DMLog([NSString stringWithFormat:@"[mswws] -> %d (%.1f ms)", r, (CACurrentMediaTime() - t) * 1000]);
    return r;
}
static void (*o_MSWOpenSwShortcut)(id, SEL, id), (*o_MSWExposeShortcut)(id, SEL, id);
static void DMMSWProbeOpenSwShortcut(id self, SEL _cmd, id arg) {
    if (DMTestFlag("/tmp/msw-wsprobe")) DMLog([NSString stringWithFormat:@"[mswws] the keyboard's App Switcher shortcut (%@)%@", arg, DMMSWProbeStackN(8)]);
    o_MSWOpenSwShortcut(self, _cmd, arg);
}
static void DMMSWProbeExposeShortcut(id self, SEL _cmd, id arg) {
    if (DMTestFlag("/tmp/msw-wsprobe")) DMLog([NSString stringWithFormat:@"[mswws] the keyboard's App Expose shortcut (%@)%@", arg, DMMSWProbeStackN(8)]);
    o_MSWExposeShortcut(self, _cmd, arg);
}
static void DMMSWInstallProbes(void) {
    static BOOL done = NO;
    if (done || DMCtorSkip("mswprobe")) return;
    done = YES;
    DMMSWProbeHook("SBFluidSwitcherGestureManager", @"_gestureTypeForGestureRecognizer:", @"q@:@", (IMP)DMMSWProbeGestureType, (IMP *)&o_MSWGestureType);
    DMMSWProbeHook("SBFluidSwitcherGestureManager", @"fluidSwitcherGestureTransaction:didBeginGesture:", @"v@:@@", (IMP)DMMSWProbeDidBegin, (IMP *)&o_MSWDidBegin);
    DMMSWProbeHook("SBFluidSwitcherGestureManager", @"fluidSwitcherGestureTransaction:didEndGesture:", @"v@:@@", (IMP)DMMSWProbeDidEnd, (IMP *)&o_MSWDidEnd);
    DMMSWProbeHook("SBFluidSwitcherGestureManager", @"fluidSwitcherGestureTransaction:didUpdateGesture:", @"v@:@@", (IMP)DMMSWProbeDidUpdate, (IMP *)&o_MSWDidUpdate);
    DMMSWProbeHook("SBHomeGestureFinalDestinationSwitcherModifier", @"currentFinalDestination", @"q@:", (IMP)DMMSWProbeFinalDest, (IMP *)&o_MSWFinalDest);
    DMMSWProbeHook("SBHomeGestureSwitcherModifier", @"_hasPausedEnoughForFlyIn", @"B@:", (IMP)DMMSWProbePaused, (IMP *)&o_MSWPaused);
    DMMSWProbeHook("SBHomeGestureSwitcherModifier", @"_responseForSBEventGestureEndWithEvent:finalDestination:", @"@@:@q", (IMP)DMMSWProbeEndResponse, (IMP *)&o_MSWEndResponse);
    if (DMMSWHasMethod(objc_getClass("SBFluidSwitcherGestureManager"), @"completeGestureWithTransitionRequest:", @"v@:@"))   // (iPadOS 15)
        DMMSWProbeHook("SBFluidSwitcherGestureManager", @"completeGestureWithTransitionRequest:", @"v@:@", (IMP)DMMSWProbeComplete, (IMP *)&o_MSWComplete);
    else if (DMMSWHasMethod(objc_getClass("SBMainSwitcherControllerCoordinator"), @"handleTransitionRequestForGestureComplete:", @"v@:@"))   // (iPadOS 16, as first read)
        DMMSWProbeHook("SBMainSwitcherControllerCoordinator", @"handleTransitionRequestForGestureComplete:", @"v@:@", (IMP)DMMSWProbeComplete, (IMP *)&o_MSWComplete);
    else DMMSWProbeHook("SBFluidSwitcherGestureManager", @"handleTransitionRequestForGestureComplete:", @"v@:@", (IMP)DMMSWProbeComplete, (IMP *)&o_MSWComplete);   // (iPadOS 17: the gesture manager's)
    DMMSWProbeHook("SBReduceMotionHomeGestureSwitcherModifier", @"_updateForGestureDidEndWithEvent:", @"@@:@", (IMP)DMMSWProbeRMEnd, (IMP *)&o_MSWRMEnd);
    DMMSWProbeHook("SBMainWorkspace", @"_executeTransitionRequest:options:validator:", @"B@:@Q@?", (IMP)DMMSWProbeWSExec, (IMP *)&o_MSWWSExec);
    DMMSWProbeHook("SpringBoard", @"_handleOpenAppSwitcherShortcut:", @"v@:@", (IMP)DMMSWProbeOpenSwShortcut, (IMP *)&o_MSWOpenSwShortcut);
    DMMSWProbeHook("SpringBoard", @"_handleActivateAppExposeKeyShortcut:", @"v@:@", (IMP)DMMSWProbeExposeShortcut, (IMP *)&o_MSWExposeShortcut);
    DMLog(@"[mswprobe] gesture probes installed");
}

// ---- debug test tool mswpath_<kind>_<x,y>_<x,y,ms[,ease]>...: a finger path sent from a background thread at the touch screen's own 120 Hz ----
// For timing the tracking, the touches must not depend on SpringBoard's main thread: the dragedge_ / dragmulti_ / dragpad_ steps are dispatched on
// it, and a busy main thread bunches them up, as a real finger never is. kind: e = one finger from the bottom edge (event-mask 0x800, as dragedge_),
// t = one plain finger, m<N> = N fingers side by side (70 pt apart), p<N> = N fingers on the hardware keyboard's trackpad (0..1 of its surface).
// The first waypoint is where the fingers go down (screen points as the user sees the screen; trackpad 0..1); each next one is reached in ms
// (ease 0 linear, 1 slowing down, 2 speeding up, 3 both); the same point again is a rest (the fingers stay down at a true zero velocity). The
// fingers lift at the last point.
// (DMTrackpadSenderID and DMPadTouchN declared MSBD_INTERNAL in MSBDDebugTriggers.h)
static void DMMSWRawTouch(const double *fx, const double *fy, int n, DMTouchPhase phase, uint32_t extraMask) {   // (fingers at native 0..1 places)
    static void *(*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void *(*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void (*append)(void *, void *, uint32_t) = NULL;
    static void (*setInt)(void *, uint32_t, int) = NULL;
    static void (*setFloat)(void *, uint32_t, double) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*sysDispatch)(HIDClientRef2, void *) = NULL;
    static HIDClientRef2 client = NULL;
    static uint64_t sender = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{   // (first called on the main thread, by the set-up in DMMSWPath)
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(iokit, "IOHIDEventCreateDigitizerEvent"); createFinger = dlsym(iokit, "IOHIDEventCreateDigitizerFingerEvent");
        append = dlsym(iokit, "IOHIDEventAppendEvent"); setInt = dlsym(iokit, "IOHIDEventSetIntegerValue"); setFloat = dlsym(iokit, "IOHIDEventSetFloatValue");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID"); sysDispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) client = create(kCFAllocatorDefault);
        sender = DMTouchscreenSenderID(client);
    });
    if (!createHand || !createFinger || !append || !client || !sysDispatch || n < 1 || n > 5 || phase == DMTouchWarm) return;
    uint32_t mask; BOOL down;
    switch (phase) {
        case DMTouchDown: mask = 0x2 | 0x20; down = YES; break;
        case DMTouchMove: mask = 0x4 | 0x40; down = YES; break;
        default:          mask = 0x2 | 0x20; down = NO;  break;
    }
    mask |= extraMask;
    double cx = 0, cy = 0;
    for (int i = 0; i < n; i++) { cx += fx[i] / n; cy += fy[i] / n; }
    uint64_t now = mach_absolute_time();
    void *hand = createHand(kCFAllocatorDefault, now, 3, 0, 0, mask, 0, cx, cy, 0, 0, 0, NO, down, 0);
    if (!hand) return;
    if (setInt) setInt(hand, 0xb0019, 1);   // (display integrated: the touch screen)
    for (int i = 0; i < n; i++) {
        void *finger = createFinger(kCFAllocatorDefault, now, 2 + (uint32_t)i, 2 + (uint32_t)i, mask, fx[i], fy[i], 0, down ? 0.5 : 0, 0, down, down, 0);
        if (!finger) continue;
        if (setFloat) { setFloat(finger, 0xb0014, 0.04); setFloat(finger, 0xb0015, 0.04); }
        append(hand, finger, 0);
        CFRelease(finger);
    }
    if (setSender) setSender(hand, sender);
    sysDispatch(client, hand);
    CFRelease(hand);
}
// The pointer, as the hardware keyboard's trackpad moves it: relative pointer events sent AS the trackpad (its HID service's registry ID -- measured
// on the M1: backboardd moves the pointer by exactly the event's amount along the screen's axes as the user sees them); where backboardd has the
// pointer (BKSMousePointerService, the display's native portrait points). No click: a button inside a relative event begins a pointer touch that
// its release never ends (docs/ios15-second-desktop.md, a test-harness trap only a respring clears -- msw42's first pointer drag began, followed
// the pointer onto Desktop 2 and stayed held), and the trackpad's own button in an injected digitizer event is no click either (msw43: it came as
// a plain indirect trackpad touch). A real pointer drag reaches the view as SpringBoard's pointer touches (type 0, _isPointerTouch) -- the path
// the injected finger drags take.
static void DMMSWPointerEvent(uint64_t sender, double dx, double dy, uint32_t buttons) {
    static void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t, uint32_t) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*sysDispatch)(HIDClientRef2, void *) = NULL;
    static HIDClientRef2 client = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        mk = dlsym(iokit, "IOHIDEventCreateRelativePointerEvent"); setSender = dlsym(iokit, "IOHIDEventSetSenderID"); sysDispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) client = create(kCFAllocatorDefault);
    });
    if (!mk || !sysDispatch || !client) return;
    void *ev = mk(kCFAllocatorDefault, mach_absolute_time(), dx, dy, 0, buttons, 0);
    if (!ev) return;
    if (setSender && sender) setSender(ev, sender);
    sysDispatch(client, ev);
    CFRelease(ev);
}
static CGPoint DMMSWPointerNative(void) {
    id svc = DMCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
    if (!svc || !DMMSWHasMethod(object_getClass(svc), @"globalPointerPosition", @"{CGPoint=dd}@:")) return CGPointMake(NAN, NAN);
    return ((CGPoint (*)(id, SEL))objc_msgSend)(svc, NSSelectorFromString(@"globalPointerPosition"));
}
static CGPoint DMMSWNativeToScreen(CGPoint n, long orientation, CGSize native) {   // (the inverse of DMScreenToNative)
    switch (orientation) {
        case 3:  return CGPointMake(n.y, native.width - n.x);
        case 4:  return CGPointMake(native.height - n.y, n.x);
        case 2:  return CGPointMake(native.width - n.x, native.height - n.y);
        default: return n;
    }
}
// mswpath_h_...: the pointer hovers along the path (no button): to the first point, then at 120 Hz, each step aiming at the path's point from where
// backboardd has the pointer now (closed loop: pointer acceleration cannot pull it off the path).
static void DMMSWPointerPath(NSArray<NSValue *> *pts) {
    uint64_t sender = DMTrackpadSenderID();
    if (!sender || pts.count < 2) { DMLog(@"[mswpath] no trackpad (or no path): no pointer to drag"); return; }
    CGSize screen = [UIScreen mainScreen].bounds.size, native = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
    long orient = DMRealInterfaceOrientation();
    NSUInteger count = pts.count;
    DMLog([NSString stringWithFormat:@"[mswpath] pointer: %lu steps (%.0f ms), hovering from %@ (trackpad sender 0x%llx)", (unsigned long)count, (count - 1) * 1000.0 / 120.0, NSStringFromCGPoint([pts[0] CGPointValue]), sender]);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        mach_timebase_info_data_t tb; mach_timebase_info(&tb);
        const double step = 1000.0 / 120.0;
        CGPoint (^where)(void) = ^CGPoint {
            __block CGPoint n = CGPointMake(NAN, NAN);
            dispatch_sync(dispatch_get_main_queue(), ^{ n = DMMSWPointerNative(); });
            return DMMSWNativeToScreen(n, orient, native);
        };
        void (^toward)(CGPoint, uint32_t) = ^(CGPoint want, uint32_t buttons) {
            CGPoint at = where();
            double dx = want.x - at.x, dy = want.y - at.y;
            if (!isfinite(dx) || !isfinite(dy)) { dx = 0; dy = 0; }
            DMMSWPointerEvent(sender, MAX(-80.0, MIN(80.0, dx)), MAX(-80.0, MIN(80.0, dy)), buttons);
        };
        CGPoint first = [pts[0] CGPointValue];
        for (int i = 0; i < 60; i++) {   // (onto the first point, no button: at most 0.5 s)
            CGPoint at = where();
            if (hypot(first.x - at.x, first.y - at.y) < 1.0) break;
            toward(first, 0);
            usleep(8333);
        }
        CGPoint startAt = where();
        uint64_t t0 = mach_absolute_time();
        for (NSUInteger i = 1; i < count; i++) {
            mach_wait_until(t0 + (uint64_t)(i * step * 1e6 * tb.denom / tb.numer));
            toward([pts[i] CGPointValue], 0);
        }
        usleep(40000);
        CGPoint endAt = where();
        DMMSWAsyncWith(nil, ^{ DMLog([NSString stringWithFormat:@"[mswpath] pointer hovered from %@ to %@ (the path: %@ -> %@)", NSStringFromCGPoint(startAt), NSStringFromCGPoint(endAt), NSStringFromCGPoint(first), NSStringFromCGPoint([pts.lastObject CGPointValue])]); });
    });
}
static void DMMSWPath(NSString *spec) {
    NSArray<NSString *> *q = [spec componentsSeparatedByString:@"_"];
    if (q.count < 3) { DMLog(@"[mswpath] usage: mswpath_<e|t|mN|pN|h>_<x,y>_<x,y,ms[,ease]>... (h: the pointer hovering)"); return; }
    NSString *kind = q[0];
    BOOL pad = [kind hasPrefix:@"p"], edge = [kind isEqualToString:@"e"];
    int fingers = ([kind hasPrefix:@"m"] || pad) ? MAX(1, MIN(5, [[kind substringFromIndex:1] intValue])) : 1;
    // the path, one point per 120 Hz step
    NSMutableArray<NSValue *> *pts = [NSMutableArray array];
    NSArray *first = [q[1] componentsSeparatedByString:@","];
    CGPoint at = CGPointMake([first[0] doubleValue], [first.count > 1 ? first[1] : @"0" doubleValue]);
    [pts addObject:[NSValue valueWithCGPoint:at]];
    const double step = 1000.0 / 120.0;
    for (NSUInteger i = 2; i < q.count; i++) {
        NSArray *w = [q[i] componentsSeparatedByString:@","];
        if (w.count < 3) continue;
        CGPoint to = CGPointMake([w[0] doubleValue], [w[1] doubleValue]);
        int ease = w.count > 3 ? [w[3] intValue] : 0, n = MAX(1, (int)lround([w[2] doubleValue] / step));
        for (int k = 1; k <= n; k++) {
            double s = (double)k / n;
            if (ease == 1) s = 1.0 - (1.0 - s) * (1.0 - s);
            else if (ease == 2) s = s * s;
            else if (ease == 3) s = s < 0.5 ? 2 * s * s : 1.0 - 2 * (1.0 - s) * (1.0 - s);
            [pts addObject:[NSValue valueWithCGPoint:CGPointMake(at.x + (to.x - at.x) * s, at.y + (to.y - at.y) * s)]];
        }
        at = to;
    }
    NSUInteger count = pts.count;
    if ([kind isEqualToString:@"h"]) { DMMSWPointerPath(pts); return; }   // (the pointer hovering, screen points)
    DMLog([NSString stringWithFormat:@"[mswpath] %@: %lu steps (%.0f ms), %d finger(s)%@", kind, (unsigned long)count, (count - 1) * step, fingers, pad ? @" on the trackpad" : edge ? @" from the bottom edge" : @""]);
    if (pad) {
        uint64_t sender = DMTrackpadSenderID();
        if (!sender) { DMLog(@"[mswpath] no trackpad: nothing sent"); return; }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
            mach_timebase_info_data_t tb; mach_timebase_info(&tb);
            uint64_t t0 = mach_absolute_time();
            for (NSUInteger i = 0; i < count; i++) {
                mach_wait_until(t0 + (uint64_t)(i * step * 1e6 * tb.denom / tb.numer));
                CGPoint c = [pts[i] CGPointValue], p[5];
                for (int f = 0; f < fingers; f++) p[f] = CGPointMake(MIN(1.0, MAX(0.0, c.x + (f - (fingers - 1) / 2.0) * 0.12)), MIN(1.0, MAX(0.0, c.y)));
                DMPadTouchN(sender, p, fingers, i == 0 ? DMTouchDown : DMTouchMove);
                if (i == count - 1) { mach_wait_until(mach_absolute_time() + (uint64_t)(step * 1e6 * tb.denom / tb.numer)); DMPadTouchN(sender, p, fingers, DMTouchUp); }
            }
        });
        return;
    }
    // touch: every finger's place in the screen's native 0..1 space, worked out here on the main thread (UIKit), sent from the background
    CGSize screen = [UIScreen mainScreen].bounds.size, native = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
    long orient = DMRealInterfaceOrientation();
    NSMutableData *fxy = [NSMutableData dataWithLength:count * fingers * 2 * sizeof(double)];
    double *v = fxy.mutableBytes;
    for (NSUInteger i = 0; i < count; i++) {
        CGPoint c = [pts[i] CGPointValue];
        for (int f = 0; f < fingers; f++) {
            CGPoint n = DMScreenToNative(CGPointMake(c.x + (f - (fingers - 1) / 2.0) * 70.0, c.y), orient, native);
            v[(i * fingers + f) * 2] = n.x / native.width; v[(i * fingers + f) * 2 + 1] = n.y / native.height;
        }
    }
    uint32_t extra = edge ? 0x800 : 0;
    DMMSWRawTouch(NULL, NULL, 0, DMTouchUp, 0);   // (the one-time set-up, here on the main thread)
    DMSysTouchReady(^{
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
            const double *vv = fxy.bytes;
            mach_timebase_info_data_t tb; mach_timebase_info(&tb);
            uint64_t t0 = mach_absolute_time();
            double fx[5], fy[5];
            for (NSUInteger i = 0; i < count; i++) {
                mach_wait_until(t0 + (uint64_t)(i * step * 1e6 * tb.denom / tb.numer));
                for (int f = 0; f < fingers; f++) { fx[f] = vv[(i * fingers + f) * 2]; fy[f] = vv[(i * fingers + f) * 2 + 1]; }
                DMMSWRawTouch(fx, fy, fingers, i == 0 ? DMTouchDown : DMTouchMove, extra);
            }
            mach_wait_until(mach_absolute_time() + (uint64_t)(step * 1e6 * tb.denom / tb.numer));
            DMMSWRawTouch(fx, fy, fingers, DMTouchUp, extra);
            usleep(120000);
            DMMSWRawTouch(fx, fy, fingers, DMTouchUp, extra);   // (a second lift, as DMSysTouchSecondUp: a lone lift does nothing)
        });
    });
}

// ---- debug triggers: msw_open / msw_close / msw_pick_<n> / msw_plus / msw_state / msw_appswitcher / mswfind / mswportal_<1|0> ----
static UIWindow *gMSWProbeWindow;
static UIView *gMSWProbeRoot, *gMSWProbePortal;
static BOOL DMMSWTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"msw_open"]) DMMSWOpen(@"trigger");
    else if ([cmd isEqualToString:@"msw_tv_open"]) {   // msw_tv_open: the Mac Switcher on the TV (as its Apple menu's row)
        UIScreen *tv = DMMSWOtherScreen();
        if (!tv) DMLog(@"[macswitcher] msw_tv_open: no other display"); else DMMSWOpenOn(tv, @"trigger (the TV)");
    }
    else if ([cmd isEqualToString:@"msw_keys_display"]) {   // msw_keys_display: the display the Mac Switcher's keys act on now, and why (DMMSWKeysScreen; read only)
        NSString *why = nil; UIScreen *on = DMMSWKeysScreen(&why);
        DMLog([NSString stringWithFormat:@"[macswitcher] the keys act on %@ (%@); pointer last on the other display %.1f s ago, on any %.1f s ago", on ? @"the other display" : @"the iPad", why,
               DMPtrOtherDisplayAt() > 0 ? CACurrentMediaTime() - DMPtrOtherDisplayAt() : -1.0, gDMPtrAnyAt > 0 ? CACurrentMediaTime() - gDMPtrAnyAt : -1.0]);
    }
    else if ([cmd isEqualToString:@"msw_tv_appswitcher"]) DMMSWShowAppSwitcherOn(DMMSWOtherScreen());   // msw_tv_appswitcher: the TV's Apple menu's Show App Switcher
    else if ([cmd isEqualToString:@"msw_tv_desks"]) {   // msw_tv_desks: every display's desktops, the model in use, and the TV's desktops' windows (read with its model, between sessions)
        NSMutableString *o = [NSMutableString stringWithFormat:@"[macswitcher] models: in use %@, idle %d, next id %ld; iPad %@ (current %@)", DMMSWM().key, DMMSWSessionIdle(), (long)gMSWNextDesk,
            [gMSWMain->desks componentsJoinedByString:@","], @(MSWDispCurId(gMSWMain))];
        for (NSString *k in gMSWModels) {
            DMMSWModel *m = gMSWModels[k];
            [o appendFormat:@"\n  %@: %@ (current %@, last used %.0f, connected %d)", k, [m->desks componentsJoinedByString:@","], @(MSWDispCurId(m)), m.lastSeen, DMMSWScreenOf(m) != nil];
            if (!DMMSWScreenOf(m) || !DMMSWSessionIdle() || !DMMSWIsMain()) continue;
            gMSWModel = m;
            @try {
                id shown = DMMSWSMShownOn(DMMSWIdentity());
                for (NSNumber *d in m->desks) {
                    NSMutableArray *names = [NSMutableArray array];
                    for (NSArray *w in DMMSWSMDeskWindows(d.integerValue)) [names addObject:DMSMKeyText(w[3])];
                    [o appendFormat:@"\n    %@ (%@): %@", DMMSWDeskName([m->desks indexOfObject:d]), d, names.count ? [names componentsJoinedByString:@", "] : @"no window"];
                }
                NSMutableArray *sh = [NSMutableArray array]; for (id it in DMSMStageItemsMap(shown)) [sh addObject:DMSMKeyText(DMSMItemKey(it))];
                [o appendFormat:@"\n    shows %@", shown ? [sh componentsJoinedByString:@", "] : @"its empty desktop"];
            } @finally { gMSWModel = gMSWMain; }
        }
        for (NSString *b in gMSWWinDesk) { DMMSWModel *own = MSWDispOwner(gMSWWinDesk[b], gMSWMain, gMSWModels); if (own && own != gMSWMain) [o appendFormat:@"\n  record %@ -> %@ (%@)", DMSMKeyText(b), gMSWWinDesk[b], own.key]; }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"mswwall"]) {   // mswwall: the wallpaper view the Mac Switcher takes its picture from, and that picture's layer (debug)
        UIImageView *ours = DMWPDesktopPictureView();   // (our Desktop Picture first, as the switcher takes it)
        UIView *wall = ours ?: DMMSWWallpaperView(), *iv = ours ?: (wall ? DMMSWWallpaperImageView(wall) : nil);
        id c = iv.layer.contents;
        NSString *kind = !c ? @"none" : (CFGetTypeID((__bridge CFTypeRef)c) == CGImageGetTypeID() ? [NSString stringWithFormat:@"CGImage %zux%zu", CGImageGetWidth((__bridge CGImageRef)c), CGImageGetHeight((__bridge CGImageRef)c)] : NSStringFromClass([c class]));
        NSMutableString *m = [NSMutableString stringWithFormat:@"[mswwall] wall %@ image view %@ %@ bounds %@ contents %@ rect %@ gravity %@ scale %.1f", NSStringFromClass([wall class]), NSStringFromClass([iv class]),
            NSStringFromCGRect(iv ? [iv convertRect:iv.bounds toView:nil] : CGRectNull), NSStringFromCGRect(iv.bounds), kind, NSStringFromCGRect(iv.layer.contentsRect), iv.layer.contentsGravity, iv.layer.contentsScale];
        for (NSString *k in @[@"contentsTransform", @"contentsOrientation", @"contentsFlipped"]) { id v = nil; @try { v = [iv.layer valueForKey:k]; } @catch (NSException *e) { v = @"(no such key)"; } [m appendFormat:@" %@=%@", k, v]; }
        for (UIView *x = iv; x && x != wall.window; x = x.superview) if (!CGAffineTransformIsIdentity(x.transform) || !CATransform3DIsIdentity(x.layer.sublayerTransform)) [m appendFormat:@" | %@ transform %@", NSStringFromClass([x class]), NSStringFromCGAffineTransform(x.transform)];
        DMLog(m);
    }
    else if ([cmd isEqualToString:@"msw_close"]) DMMSWClose(nil, YES);
    else if ([cmd hasPrefix:@"msw_pickapp_"]) {   // msw_pickapp_<bundle>: what a tap on that app's thumbnail does (its first one; on the Stage Manager engine
                                                  // a thumbnail names its window's key, "<bundle>|..."): DMMSWClose with that tile, as DMMSWTapped
        NSString *b = [cmd substringFromIndex:12];
        DMMSWTile *hit = nil;
        for (DMMSWTile *t in gMSWTiles) if ([t.bundle isEqualToString:b] || [t.bundle hasPrefix:[b stringByAppendingString:@"|"]]) { hit = t; break; }
        if (hit) DMMSWClose(hit, YES); else DMLog([NSString stringWithFormat:@"[macswitcher] msw_pickapp: no thumbnail of %@ (%lu thumbnails, open %d)", b, (unsigned long)gMSWTiles.count, gMSWOpen]);
    }
    else if ([cmd hasPrefix:@"msw_pick_"]) {
        NSInteger i = [[cmd substringFromIndex:9] integerValue];
        if (i >= 0 && i < (NSInteger)gMSWTiles.count) DMMSWClose(gMSWTiles[i], YES); else DMLog(@"[macswitcher] msw_pick: no such tile");
    }
    else if ([cmd isEqualToString:@"msw_plus"]) DMMSWPlusTapped();
    else if ([cmd hasPrefix:@"msw_move_"]) {   // msw_move_<tile>_<desktop place | new>: what a drag of that thumbnail onto that desktop (or "+") does, without the drag
        NSArray *a = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        NSInteger i = a.count ? [a[0] integerValue] : -1;
        CGRect onto = a.count < 2 ? CGRectNull : [a[1] isEqualToString:@"new"] ? gMSWPlusRect : ([a[1] integerValue] >= 0 && [a[1] integerValue] < (NSInteger)gMSWDeskRects.count ? [gMSWDeskRects[[a[1] integerValue]] CGRectValue] : CGRectNull);
        if (!gMSWOpen || i < 0 || i >= (NSInteger)gMSWTiles.count || CGRectIsNull(onto)) DMLog(@"[macswitcher] msw_move: no such thumbnail or desktop (or the view is closed)");
        else if (!DMMSWDragAllowed(gMSWTiles[i])) DMLog(@"[macswitcher] msw_move: no drag here now (the Mac Switcher off, a slide, a turn, or a drag on its way)");
        else { DMMSWTile *t = gMSWTiles[i]; CGPoint c = CGPointMake(CGRectGetMidX(t.layoutRect), CGRectGetMidY(t.layoutRect)); DMMSWDragStart(t, c, c); DMMSWDragEnd(CGPointMake(CGRectGetMidX(onto), CGRectGetMidY(onto)), NO); }
    }
    else if ([cmd hasPrefix:@"msw_desk_"]) DMMSWSwitchTo((NSUInteger)[[cmd substringFromIndex:9] integerValue], @"trigger", nil);   // msw_desk_<place from 0>
    else if ([cmd hasPrefix:@"msw_remove_"]) DMMSWRemoveDesktop((NSUInteger)[[cmd substringFromIndex:11] integerValue]);
    else if ([cmd isEqualToString:@"msw_tiles"]) {   // msw_tiles: each thumbnail's place in the view and the strip's desktops (Swipe Up to Quit's rows: where to put a finger)
        NSMutableString *o = [NSMutableString stringWithFormat:@"[macswitcher] tiles open %d swipe-quit %d strip %.0f", gMSWOpen, gMSWSwipeQuit, gMSWStripH];
        for (NSUInteger i = 0; i < gMSWTiles.count; i++) { DMMSWTile *t = gMSWTiles[i]; [o appendFormat:@"\n  tile %lu %@ kind %ld %@", (unsigned long)i, t.bundle ?: @"(native)", (long)t.kind, NSStringFromCGRect(t.layoutRect)]; }
        for (NSUInteger i = 0; i < gMSWDeskRects.count; i++) [o appendFormat:@"\n  desk %lu %@", (unsigned long)i, NSStringFromCGRect([gMSWDeskRects[i] CGRectValue])];
        [o appendFormat:@"\n  plus %@", NSStringFromCGRect(gMSWPlusRect)];
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"msw_desks"]) {
        NSMutableString *o = [NSMutableString stringWithFormat:@"[macswitcher] desktops %@ current %@ (id %ld), away stages %lu, away native %lu, switching %d", [gMSWDesks componentsJoinedByString:@","], DMMSWDeskName(gMSWCur), (long)DMMSWCurId(), (unsigned long)gMSWAwayCount, (unsigned long)gMSWAwayNatives.count, gMSWSwitching];
        for (NSString *b in gMSWWinDesk) [o appendFormat:@"\n  %@ -> %@", b, gMSWWinDesk[b]];
        for (NSString *b in gMSWAsideDesk) [o appendFormat:@"\n  put aside %@ -> %@", b, gMSWAsideDesk[b]];
        if (gMSWKeysCopied) [o appendString:@"\n  this stay gave the apps their copies"];
        for (NSString *k in gMSWFullScreen) [o appendFormat:@"\n  full screen on id %@: %@", k, gMSWFullScreen[k]];
        for (UIView *st in DMAerialStagesAll()) [o appendFormat:@"\n  stage %@ hidden %d away %d minimized %d", DMStageBundle(st), st.hidden, [objc_getAssociatedObject(st, kMSWAwayKey) boolValue], DMStageMinimized(st)];
        {   // (the desktops kept while the Mac Switcher is off, item 14: in this run, else the file)
            NSDictionary *kept = gMSWKept ?: [NSDictionary dictionaryWithContentsOfFile:DMMSWKeptPath()];
            NSDictionary *kw = [kept[@"windows"] isKindOfClass:[NSDictionary class]] ? kept[@"windows"] : nil;
            if (!kept) [o appendString:@"\n  kept for later: none"];
            else {
                [o appendFormat:@"\n  kept for later (%@): desktops %@, current id %@", gMSWKept ? @"this run" : @"file", [kept[@"desktops"] isKindOfClass:[NSArray class]] ? [kept[@"desktops"] componentsJoinedByString:@","] : @"?", kept[@"current"]];
                for (NSString *k in kw) [o appendFormat:@"\n    kept %@ -> %@", k, kw[k]];
            }
        }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"msw_appswitcher"]) DMMSWShowAppSwitcher();
    else if ([cmd isEqualToString:@"mswkeys"]) {   // mswkeys: SpringBoard's key commands now (input, modifiers, action) -- the Control-arrows among them (read-only)
        NSMutableString *o = [NSMutableString stringWithString:@"[mswkey] SpringBoard's key commands:"];
        NSArray *cmds = [[UIApplication sharedApplication] keyCommands];
        for (UIKeyCommand *c in cmds) if ([c isKindOfClass:[UIKeyCommand class]]) [o appendFormat:@"\n  %@ mod 0x%lx -> %@%@", [c.input stringByReplacingOccurrencesOfString:@"\x1b" withString:@"<esc>"], (long)c.modifierFlags, NSStringFromSelector(c.action), c.discoverabilityTitle.length ? [NSString stringWithFormat:@" (%@)", c.discoverabilityTitle] : @""];
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"mswax_switcher"]) {   // mswax_switcher: what AssistiveTouch / Back Tap / Voice Control / Switch Control's "App Switcher" asks SpringBoard for (M-4 test)
        Class h = objc_getClass("AXSpringBoardServerHelper");
        Method sm = h ? class_getClassMethod(h, NSSelectorFromString(@"sharedServerHelper")) : NULL;
        id helper = sm ? ((id (*)(id, SEL))objc_msgSend)(h, NSSelectorFromString(@"sharedServerHelper")) : nil;
        Method om = helper ? class_getInstanceMethod(object_getClass(helper), NSSelectorFromString(@"openAppSwitcherWithServerInstance:")) : NULL;
        NSString *enc = om ? DMMSWBareTypes(method_getTypeEncoding(om)) : nil;
        DMLog([NSString stringWithFormat:@"[mswax] accessibility helper %@, -openAppSwitcherWithServerInstance: %@", helper ? @"found" : @"NOT found", enc ?: @"missing"]);
        if ([enc isEqualToString:@"v@:@"]) ((void (*)(id, SEL, id))objc_msgSend)(helper, NSSelectorFromString(@"openAppSwitcherWithServerInstance:"), nil);
        else if ([enc isEqualToString:@"B@:@"]) ((BOOL (*)(id, SEL, id))objc_msgSend)(helper, NSSelectorFromString(@"openAppSwitcherWithServerInstance:"), nil);
    }
    else if ([cmd isEqualToString:@"mswmem"]) DMMSWFreePictures(@"trigger (as on memory pressure)");   // mswmem: what memory pressure does (M-5 test)
    else if ([cmd isEqualToString:@"mswmemwarn"]) [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidReceiveMemoryWarningNotification object:[UIApplication sharedApplication]];   // mswmemwarn: UIKit's memory warning, as posted
    else if ([cmd hasPrefix:@"mswside_"]) DMMSWSideRequest([[cmd substringFromIndex:8] integerValue] < 0 ? -1 : 1, 0, @"trigger");   // mswside_<-1|1>: a side swipe's / Control-arrow's request (redirects a running slide)
    else if ([cmd hasPrefix:@"mswquiet_"]) {   // mswquiet_<bundle|home>: one workspace transition without animation, as a switch asks (F8 test)
        NSString *a = [cmd substringFromIndex:9];
        DMMSWQuietTransition([a isEqualToString:@"home"] ? nil : a, @"trigger");
    }
    else if ([cmd hasPrefix:@"mswcut_"]) {   // mswcut_<n>: the screen's picture (without waiting), the n-th current window cut out of it, shown in the probe corner for 6 s (F5)
        NSArray<UIView *> *st = DMAerialStages();
        NSInteger i = [[cmd substringFromIndex:7] integerValue];
        UIView *src = i >= 0 && i < (NSInteger)st.count ? st[i] : nil;
        if (!src) { DMLog(@"[mswpic] no such window"); return YES; }
        CGRect r = [src convertRect:src.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
        DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], ^(UIView *pic, double ms) {
            UIView *c = pic ? DMMSWCutOut(pic, r) : nil;
            DMLog([NSString stringWithFormat:@"[mswpic] cut-out of %@ at %@: %@ (screen picture %.1f ms)", DMStageBundle(src), NSStringFromCGRect(r), c ? NSStringFromCGRect(c.bounds) : @"none", ms]);
            if (!c) return;
            if (!gMSWProbeWindow) {
                gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
                gMSWProbeWindow.userInteractionEnabled = NO; gMSWProbeWindow.backgroundColor = [UIColor clearColor];
            }
            gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.25;
            gMSWProbeWindow.hidden = NO;
            UIView *root = [UIView new];
            [gMSWProbeWindow addSubview:root];
            DMMSWTurnIn(gMSWProbeWindow, root);
            CGFloat k = MIN(420.0 / MAX(1, c.bounds.size.width), 300.0 / MAX(1, c.bounds.size.height));
            c.transform = CGAffineTransformMakeScale(k, k);
            c.center = CGPointMake(root.bounds.size.width - 230, root.bounds.size.height - 170);
            c.layer.borderColor = [UIColor magentaColor].CGColor; c.layer.borderWidth = 3.0 / k;
            [root addSubview:c];
            DMMSWAfter(6.0, ^{ [root removeFromSuperview]; gMSWProbeWindow.hidden = YES; });
        });
    }
    else if ([cmd isEqualToString:@"mswpics"] || [cmd isEqualToString:@"mswopenshot"] || [cmd hasPrefix:@"mswshot_"]) {   // mswpics: the screen's picture asked without waiting (our window left out);
        // mswopenshot: the open view's picture of the desktop under it -- each shown in the probe corner (over the view) for 6 s (F5)
        void (^show)(UIView *, double) = ^(UIView *pic, double ms) {
            DMLog([NSString stringWithFormat:@"[mswpic] screen: %@ after %.1f ms", pic ? NSStringFromCGRect(pic.bounds) : @"none", ms]);
            if (!pic) return;
            if (!gMSWProbeWindow) {
                gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
                gMSWProbeWindow.userInteractionEnabled = NO; gMSWProbeWindow.backgroundColor = [UIColor clearColor];
            }
            gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.25;   // (over the Mac Switcher's view)
            gMSWProbeWindow.hidden = NO;
            UIView *root = [UIView new];
            [gMSWProbeWindow addSubview:root];
            DMMSWTurnIn(gMSWProbeWindow, root);
            [pic removeFromSuperview];
            UIView *holder = [[UIView alloc] initWithFrame:pic.bounds];
            [holder addSubview:pic]; pic.transform = CGAffineTransformIdentity; pic.frame = holder.bounds;
            CGFloat k = MIN(460.0 / MAX(1, pic.bounds.size.width), 330.0 / MAX(1, pic.bounds.size.height));
            holder.transform = CGAffineTransformMakeScale(k, k);
            holder.center = CGPointMake(root.bounds.size.width - 250, root.bounds.size.height - 185);
            holder.layer.borderColor = [UIColor greenColor].CGColor; holder.layer.borderWidth = 3.0 / k;
            [root addSubview:holder];
            DMMSWAfter(6.0, ^{ [root removeFromSuperview]; gMSWProbeWindow.hidden = YES; });
        };
        if ([cmd isEqualToString:@"mswopenshot"]) { UIView *o = gMSWOpenShot; if (!o) DMLog(@"[mswpic] no open picture"); else { UIView *copy = [[UIView alloc] initWithFrame:o.bounds]; copy.layer.contents = o.layer.contents; if (!copy.layer.contents) { DMLog(@"[mswpic] the open picture has no plain contents (a UIKit picture): not shown"); } else show(copy, 0); } return YES; }
        if ([cmd hasPrefix:@"mswshot_"]) {   // mswshot_<desktop id>: that desktop's kept picture (its thumbnail, and the slide's picture of it) in the probe corner for 6 s
            NSInteger did = [[cmd substringFromIndex:8] integerValue];
            UIView *o = gMSWShots[@(did)];
            if (!o) { DMLog([NSString stringWithFormat:@"[mswpic] desktop %ld: no kept picture (drawn from its parts)", (long)did]); return YES; }
            UIView *copy = [[UIView alloc] initWithFrame:o.bounds]; copy.layer.contents = o.layer.contents;
            DMLog([NSString stringWithFormat:@"[mswpic] desktop %ld's kept picture: %@, %@, %lu window(s) then", (long)did, NSStringFromCGRect(o.bounds), copy.layer.contents ? @"plain contents" : @"a UIKit picture (not shown)", (unsigned long)gMSWShotSet[@(did)].count]);
            if (copy.layer.contents) show(copy, 0);
            return YES;
        }
        BOOL asked = DMMSWScreenPictureAsync(gMSWWindow ? @[gMSWWindow] : @[], show);
        DMLog([NSString stringWithFormat:@"[mswpic] screen picture %@", asked ? @"asked" : @"could not be asked"]);
    }
    else if ([cmd hasPrefix:@"mswswwatch_"]) {   // mswswwatch_<ms>: every 50 ms for <ms>, SpringBoard's switcher windows -- hidden, alpha, the opacity drawn now, how many of
        // their layers have animations running -- and SpringBoard's idle reading (K-1: what is still on screen when the slide's reveal uncovers it)
        double ms = MAX(100.0, [[cmd substringFromIndex:11] doubleValue]);
        CFTimeInterval t0 = CACurrentMediaTime();
        __block void (^tick)(void);
        tick = ^{
            NSMutableString *o = [NSMutableString stringWithFormat:@"[swwatch] +%.0f idle %d switcher %d:", (CACurrentMediaTime() - t0) * 1000.0, DMMSWSpringBoardIdle(), DMSwitcherVisible()];
            for (UIWindow *w in DMAllWindows()) {
                NSString *cn = NSStringFromClass([w class]);
                if (![cn containsString:@"Switcher"] && ![cn containsString:@"HomeScreen"]) continue;
                NSInteger anim = 0, layers = 0; CGFloat minOp = 1.0;
                NSMutableArray<CALayer *> *stack = [NSMutableArray arrayWithObject:w.layer];
                while (stack.count && layers < 4000) {
                    CALayer *l = stack.lastObject; [stack removeLastObject]; layers++;
                    if (l.animationKeys.count) anim++;
                    CALayer *pl = l.presentationLayer; if (pl && pl.opacity < minOp && l.sublayers.count) minOp = pl.opacity;
                    if (l.sublayers) [stack addObjectsFromArray:l.sublayers];
                }
                CALayer *wp = w.layer.presentationLayer ?: w.layer;
                [o appendFormat:@" %@ hidden %d alpha %.2f drawn %.2f, %ld/%ld animating", cn, w.hidden, w.alpha, wp.opacity, (long)anim, (long)layers];
            }
            DMLog(o);
            if ((CACurrentMediaTime() - t0) * 1000.0 < ms) DMMSWAfter(0.05, tick);
            else tick = nil;
        };
        tick();
    }
    else if ([cmd isEqualToString:@"mswctx"]) {   // mswctx: the screen's visible windows in the order a screen picture lists them (class, level, context id), and the
        // render server's snapshot modes this iPadOS has (K-1: which windows a picture "without our window" really leaves out)
        NSArray *wins = ((id (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)([UIWindow class], NSSelectorFromString(@"allWindowsIncludingInternalWindows:onlyVisibleWindows:forScreen:"), YES, YES, [UIScreen mainScreen]);
        NSMutableString *o = [NSMutableString stringWithFormat:@"[mswctx] %lu visible windows (ours %p, level %.1f):", (unsigned long)wins.count, gMSWWindow, gMSWWindow.windowLevel];
        for (UIWindow *w in wins) {
            id c = DMCall(w.layer, @"context");
            uint32_t cid = c ? ((uint32_t (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(@"contextId")) : 0;
            [o appendFormat:@"\n  %@ level %.1f context %u%@", NSStringFromClass([w class]), w.windowLevel, cid, w == gMSWWindow ? @" (OURS)" : @""];
        }
        for (NSString *k in @[@"kCASnapshotModeStopAfterContextList", @"kCASnapshotModeExcludeContextList", @"kCASnapshotModeIncludeContextList", @"kCASnapshotModeLayer", @"kCASnapshotModeDisplay", @"kCASnapshotContextList", @"kCASnapshotExcludeContextList", @"kCASnapshotIncludeContextList"])
            [o appendFormat:@"\n  %@ = %@", k, DMMSWSnapConst(k.UTF8String) ?: @"(none)"];
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"mswwithout"]) {   // mswwithout: UIKit's own picture of the screen without our window (DMMSWScreenWithoutView, waiting), in the probe corner for 6 s
        CFTimeInterval t0 = CACurrentMediaTime();
        UIView *pic = DMMSWScreenWithoutView();
        DMLog([NSString stringWithFormat:@"[mswpic] UIKit's screen without our window: %@ (%.1f ms)", pic ? NSStringFromCGRect(pic.bounds) : @"none", (CACurrentMediaTime() - t0) * 1000.0]);
        if (pic) {
            if (!gMSWProbeWindow) {
                gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
                gMSWProbeWindow.userInteractionEnabled = NO; gMSWProbeWindow.backgroundColor = [UIColor clearColor];
            }
            gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.25; gMSWProbeWindow.hidden = NO;
            UIView *root = [UIView new]; [gMSWProbeWindow addSubview:root]; DMMSWTurnIn(gMSWProbeWindow, root);
            UIView *holder = [[UIView alloc] initWithFrame:pic.bounds]; [holder addSubview:pic]; pic.frame = holder.bounds;
            CGFloat k = MIN(460.0 / MAX(1, pic.bounds.size.width), 330.0 / MAX(1, pic.bounds.size.height));
            holder.transform = CGAffineTransformMakeScale(k, k); holder.center = CGPointMake(root.bounds.size.width - 250, root.bounds.size.height - 185);
            holder.layer.borderColor = [UIColor magentaColor].CGColor; holder.layer.borderWidth = 3.0 / k;
            [root addSubview:holder];
            DMMSWAfter(6.0, ^{ [root removeFromSuperview]; gMSWProbeWindow.hidden = YES; });
        }
    }
    else if ([cmd hasPrefix:@"mswburst_"]) {   // mswburst_<n>_<every ms>[_<delay ms>]: n pictures of the whole screen (nothing left out, asked without waiting -- the
        // main thread is not held, a slide keeps its timing), one every <every> ms from <delay> ms on; then shown side by side in the probe window for 12 s
        // with their times (K-1: what a trip between desktops shows, frame by frame)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        NSInteger n = q.count > 0 ? MIN(12, MAX(1, [q[0] integerValue])) : 8;
        double every = q.count > 1 ? MAX(8.0, [q[1] doubleValue]) : 60.0, delay = q.count > 2 ? MAX(0.0, [q[2] doubleValue]) : 0.0;
        NSMutableArray *pics = [NSMutableArray array], *times = [NSMutableArray array];
        for (NSInteger i = 0; i < n; i++) { [pics addObject:[NSNull null]]; [times addObject:@0]; }
        for (UIView *older in [gMSWProbeWindow.subviews copy]) [older removeFromSuperview];   // (an earlier grid is never in these pictures)
        gMSWProbeWindow.hidden = YES;
        __block NSInteger left = n;
        CFTimeInterval t0 = CACurrentMediaTime();
        void (^showAll)(void) = ^{
            if (!gMSWProbeWindow) {
                gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
                gMSWProbeWindow.userInteractionEnabled = NO; gMSWProbeWindow.backgroundColor = [UIColor clearColor];
            }
            gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.25;
            gMSWProbeWindow.hidden = NO;
            UIView *root = [UIView new];
            [gMSWProbeWindow addSubview:root];
            DMMSWTurnIn(gMSWProbeWindow, root);
            root.backgroundColor = [UIColor blackColor];
            CGSize b = root.bounds.size;
            NSInteger cols = n <= 4 ? n : (n + 1) / 2, rows = n <= 4 ? 1 : 2;
            CGFloat cw = b.width / cols, ch = b.height / rows;
            for (NSInteger i = 0; i < n; i++) {
                UIView *pic = pics[i] == [NSNull null] ? nil : pics[i];
                CGRect cell = CGRectMake((i % cols) * cw, (i / cols) * ch, cw, ch);
                UIView *holder = [[UIView alloc] initWithFrame:CGRectInset(cell, 3, 3)];
                holder.clipsToBounds = YES; holder.layer.borderColor = [UIColor greenColor].CGColor; holder.layer.borderWidth = 1.0;
                if (pic) {
                    [pic removeFromSuperview];
                    CGFloat k = MIN(holder.bounds.size.width / MAX(1, pic.bounds.size.width), holder.bounds.size.height / MAX(1, pic.bounds.size.height));
                    pic.transform = CGAffineTransformMakeScale(k, k);
                    pic.center = CGPointMake(holder.bounds.size.width / 2.0, holder.bounds.size.height / 2.0);
                    [holder addSubview:pic];
                }
                UILabel *l = DMMSWLabel([NSString stringWithFormat:@"%ld: %.0f ms", (long)i, [times[i] doubleValue]], 12.0, UIFontWeightBold);
                l.frame = CGRectMake(4, 4, 120, 16); l.textAlignment = NSTextAlignmentLeft;
                [holder addSubview:l];
                [root addSubview:holder];
            }
            for (UIView *older in [gMSWProbeWindow.subviews copy]) if (older != root) [older removeFromSuperview];   // (only the newest grid)
            DMLog([NSString stringWithFormat:@"[mswburst] %ld pictures shown (times %@ ms)", (long)n, [times componentsJoinedByString:@","]]);
            DMMSWAfter(12.0, ^{ [root removeFromSuperview]; if (!gMSWProbeWindow.subviews.count) gMSWProbeWindow.hidden = YES; });
        };
        for (NSInteger i = 0; i < n; i++) {
            DMMSWAfter((delay + i * every) / 1000.0, ^{
                double at = (CACurrentMediaTime() - t0) * 1000.0;
                BOOL asked = DMMSWScreenPictureAsync(@[], ^(UIView *pic, double ms) {
                    if (pic) pics[i] = pic;
                    times[i] = @(at);
                    if (--left == 0) showAll();
                });
                if (!asked && --left == 0) showAll();
            });
        }
        DMLog([NSString stringWithFormat:@"[mswburst] %ld pictures, every %.0f ms from %.0f ms", (long)n, every, delay]);
    }
    else if ([cmd hasPrefix:@"mswpic_"]) {   // mswpic_<n>: a picture of the n-th current window asked without waiting (F5); shown in the probe corner for 6 s
        NSArray<UIView *> *st = DMAerialStages();
        NSInteger i = [[cmd substringFromIndex:7] integerValue];
        UIView *src = i >= 0 && i < (NSInteger)st.count ? st[i] : nil;
        if (!src) { DMLog(@"[mswpic] no such window"); return YES; }
        NSString *b = DMStageBundle(src);
        CFTimeInterval t0 = CACurrentMediaTime();
        BOOL asked = DMMSWPictureAsync(src, ^(UIView *pic, double ms) {
            DMLog([NSString stringWithFormat:@"[mswpic] %@: %@ after %.1f ms", b, pic ? [NSString stringWithFormat:@"picture %@ contents %@", NSStringFromCGRect(pic.bounds), NSStringFromClass([pic.layer.contents class])] : @"none", ms]);
            if (!pic) return;
            if (!gMSWProbeWindow) {
                gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
                gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.5; gMSWProbeWindow.userInteractionEnabled = NO; gMSWProbeWindow.backgroundColor = [UIColor clearColor];
            }
            gMSWProbeWindow.hidden = NO;
            UIView *root = [UIView new];
            [gMSWProbeWindow addSubview:root];
            DMMSWTurnIn(gMSWProbeWindow, root);
            CGFloat k = MIN(420.0 / MAX(1, pic.bounds.size.width), 300.0 / MAX(1, pic.bounds.size.height));
            pic.transform = CGAffineTransformMakeScale(k, k);
            pic.center = CGPointMake(root.bounds.size.width - 230, root.bounds.size.height - 170);
            pic.layer.borderColor = [UIColor greenColor].CGColor; pic.layer.borderWidth = 3.0 / k;
            [root addSubview:pic];
            DMMSWAfter(6.0, ^{ [root removeFromSuperview]; gMSWProbeWindow.hidden = YES; DMLog(@"[mswpic] probe picture removed"); });
        });
        DMLog([NSString stringWithFormat:@"[mswpic] %@: %@ (%.2f ms on the main thread)", b, asked ? @"asked" : @"could not be asked", (CACurrentMediaTime() - t0) * 1000]);
    }
    else if ([cmd hasPrefix:@"mswpath_"]) DMMSWPath([cmd substringFromIndex:8]);   // (measurement: a finger path at a steady 120 Hz, see DMMSWPath)
    else if ([cmd isEqualToString:@"msworig"]) {   // msworig: where the original code behind our gesture hooks is (for reading it in a disassembly; read-only)
        NSDictionary *o = @{ @"_hasPausedEnoughForFlyIn (probe)": [NSValue valueWithPointer:(void *)o_MSWPaused], @"visibleAppLayouts (fix)": [NSValue valueWithPointer:(void *)o_MSWVisible],
                             @"_responseForActivatingFinalDestination: (fix)": [NSValue valueWithPointer:(void *)o_MSWActivate], @"_responseForSBEventGestureEndWithEvent:finalDestination: (probe)": [NSValue valueWithPointer:(void *)o_MSWEndResponse],
                             @"FD currentFinalDestination (probe)": [NSValue valueWithPointer:(void *)o_MSWFinalDest],
                             @"completion (fix)": [NSValue valueWithPointer:(void *)o_MSWComplete15], @"completion (probe)": [NSValue valueWithPointer:(void *)o_MSWComplete],
                             @"didBegin": [NSValue valueWithPointer:(void *)o_MSWDidBegin], @"didEnd": [NSValue valueWithPointer:(void *)o_MSWDidEnd], @"gestureType": [NSValue valueWithPointer:(void *)o_MSWGestureType] };
        NSMutableString *out = [NSMutableString stringWithString:@"[msworig]"];
        for (NSString *k in o) {
            void *p = ptrauth_strip([o[k] pointerValue], ptrauth_key_function_pointer);
            Dl_info d; memset(&d, 0, sizeof d); if (p) dladdr(p, &d);
            [out appendFormat:@"\n  %@: %p (%s)", k, p, d.dli_fname ? strrchr(d.dli_fname, '/') + 1 : "-"];
        }
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"msw_state"]) {
        NSMutableString *s = [NSMutableString stringWithFormat:@"[macswitcher] state: on %d, open %d, window %@ level %.1f hidden %d, root %@, portals %lu, desk %@, plus %@", gMSWOn, DMMSWIsOpen(), gMSWWindow ? NSStringFromClass([gMSWWindow class]) : @"-", gMSWWindow.windowLevel, gMSWWindow.hidden, gMSWRoot ? NSStringFromCGRect(gMSWRoot.bounds) : @"-", (unsigned long)gMSWPortals.count, NSStringFromCGRect(gMSWDeskRect), NSStringFromCGRect(gMSWPlusRect)];
        NSUInteger i = 0;
        for (DMMSWTile *t in gMSWTiles) {
            CGRect onScreen = gMSWRoot ? [gMSWRoot convertRect:t.layoutRect toCoordinateSpace:[UIScreen mainScreen].coordinateSpace] : CGRectNull;
            [s appendFormat:@"\n  %lu: %@ (%ld) from %@ -> %@ (screen %@)", (unsigned long)i++, t.title, (long)t.kind, NSStringFromCGRect(t.sourceRect), NSStringFromCGRect(t.layoutRect), NSStringFromCGRect(onScreen)];
        }
        for (NSUInteger d = 0; gMSWRoot && d < gMSWDeskRects.count; d++)   // (the strip, in screen points as the user sees them: where to drag to)
            [s appendFormat:@"\n  desktop %lu: screen %@", (unsigned long)d, NSStringFromCGRect([gMSWRoot convertRect:[gMSWDeskRects[d] CGRectValue] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])];
        if (gMSWRoot && !CGRectIsNull(gMSWPlusRect)) [s appendFormat:@"\n  plus: screen %@", NSStringFromCGRect([gMSWRoot convertRect:gMSWPlusRect toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])];
        DMLog(s);
    }
    else if ([cmd isEqualToString:@"mswrow"] || [cmd isEqualToString:@"mswrow_close"]) {   // mswrow[_close]: what a gesture ended in -- iPadOS's main App Switcher
                                                                                            // up, the Mac Switcher open, the front app -- then (_close) closes it
        BOOL sw = DMMainSwitcherVisible(), msw = DMMSWIsOpen();
        DMLog([NSString stringWithFormat:@"[mswrow] App Switcher %d, Mac Switcher %d, front %@", sw, msw, [DMFrontApp() bundleIdentifier] ?: @"-"]);
        if ([cmd hasSuffix:@"_close"]) { if (msw) DMMSWClose(nil, NO); if (sw) DMCloseStockSwitcher(); }
    }
    else if ([cmd isEqualToString:@"mswfind"]) {
        SBApplication *front = DMFrontApp();
        DMLog([NSString stringWithFormat:@"[macswitcher] front %@, full screen in front %d", [front bundleIdentifier], DMFullScreenAppInFront()]);
        UIView *v = DMMSWFullScreenView([front bundleIdentifier], YES);
        DMLog([NSString stringWithFormat:@"[macswitcher] full-screen view: %@", v ? [NSString stringWithFormat:@"%@ %p", NSStringFromClass([v class]), v] : @"none"]);
    }
    else if ([cmd hasPrefix:@"mswportal_"]) {   // the portal probe: one live portal of the front window in the bottom-right corner
        if (gMSWProbePortal) DMMSWPortalLetGo(gMSWProbePortal);
        gMSWProbePortal = nil;
        [gMSWProbeRoot removeFromSuperview]; gMSWProbeRoot = nil;
        gMSWProbeWindow.hidden = YES;
        NSString *arg = [cmd substringFromIndex:10];
        if ([arg isEqualToString:@"0"]) { DMLog(@"[mswprobe] portal probe removed"); return YES; }
        UIView *src = nil;
        if (![arg isEqualToString:@"1"]) for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:arg] && !w.hidden) src = w;   // (mswportal_<window class>)
        if (!src) src = gNativeActive ?: DMTopStage();
        SBApplication *front = DMFrontApp();
        if (!src && front && DMFullScreenAppInFront()) src = DMMSWFullScreenView([front bundleIdentifier], NO);
        if (!src) for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) src = w;
        if (!DMMSWSelfCheck() || !src) { DMLog(@"[mswprobe] portal probe: nothing to show"); return YES; }
        if (!gMSWProbeWindow) {
            gMSWProbeWindow = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPortalProbe");
            gMSWProbeWindow.windowLevel = kMenuWindowLevel - 0.5;
            gMSWProbeWindow.userInteractionEnabled = NO;   // (touches go to the windows below)
            gMSWProbeWindow.backgroundColor = [UIColor clearColor];
        }
        gMSWProbeWindow.hidden = NO;
        UIView *root = [UIView new];
        [gMSWProbeWindow addSubview:root];
        gMSWProbeRoot = root;
        DMMSWTurnIn(gMSWProbeWindow, root);
        UIView *inner = [[UIView alloc] initWithFrame:root.bounds];
        CGRect r = CGRectNull;
        UIView *p = DMMSWPortalInPlace(src, root, inner, &r);
        gMSWProbePortal = p;
        CGRect slot = CGRectMake(root.bounds.size.width - 340, root.bounds.size.height - 300, 320, 220);
        CGFloat s = MIN(slot.size.width / MAX(1, r.size.width), slot.size.height / MAX(1, r.size.height));
        CGRect to = CGRectMake(CGRectGetMaxX(slot) - r.size.width * s, CGRectGetMaxY(slot) - r.size.height * s, r.size.width * s, r.size.height * s);
        [root addSubview:inner];
        if (p) DMMSWPlace(inner, r, to);
        UIView *frame = [[UIView alloc] initWithFrame:CGRectInset(to, -2, -2)];
        frame.layer.borderColor = [UIColor redColor].CGColor; frame.layer.borderWidth = 2;
        [root addSubview:frame];
        DMLog([NSString stringWithFormat:@"[mswprobe] portal probe: %@ of %@ %p (window %@), on screen %@ -> shown at %@; portal layer %@", p ? NSStringFromClass([p class]) : @"NO portal", NSStringFromClass([src class]), src, NSStringFromClass([src.window class]), NSStringFromCGRect(r), NSStringFromCGRect(to), p ? NSStringFromClass([DMCall(p, @"portalLayer") class]) : @"-"]);
        [gMSWPortals removeObjectIdenticalTo:p];   // (not the open view's)
    }
    else return NO;
    return YES;
}
#endif

// ==== WindowCards.h (moved from statusbar/WindowCards.h) =======================================================================================
// WindowCards.h -- iPadOS's App Switcher cards for the engines' windows (1.7.0, engine parity with Stage Manager), included by StatusBar.x after
// MacSwitcher.h. KT, 28 Oct: "in stage manager the windowed apps appear in the app switcher since they are recognized as real apps ... can we make
// it so they behave the same way". Every app that has a window of Aerial, Zetsu or MilkyWay4 has its card, as a Stage Manager window has: a tap
// on it brings that window forward (DMCardTakes, 1.5.2 item 11), a swipe up quits the app (SpringBoard's own quit) and its window closes (each
// engine closes the window of an app that is gone; MilkyWay4's by DMMilkyWayCloseDeadWindows).
// Why the windows had none (M1 15.6.1, swtrace_ and the code read on the device): SpringBoard adds a card only from its main layout state's
// transitions -- -[SBMainSwitcherViewController _addAppLayoutToFront:removeAppLayout:], called from the switcher animation's start
// (SBUISwitcherAnimationController) and from -layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:. The engines show the app's
// scene in a window of their own, outside that state, with no such transition: an app opened straight into a window (Dock, Home Screen, Spotlight,
// the Go menu, the restore after a respring) had no card on any engine; one opened full screen first kept the card it got then.
// The fix tells SpringBoard's model, the place the cards live -- no list of ours: -[SBMainSwitcherViewController addAppLayoutForDisplayItem:
// completion:] is SpringBoard's own entry for an app scene that gets a card without becoming the layout state. Read on 15.6.1: when no card holds
// the display item, it builds the same one-app layout a full-screen app's card is (-[SBAppLayout initWithItemsForLayoutRoles:@{1: item}
// configuration:1 environment:1]) and inserts it first with -_insertAppLayout:atIndex:0 modelMutationBlock:^{ [model addToFront:] } completion:
// (the switcher's own insertion: animated while it shows, saved with the others). The display item is SpringBoard's own for the window's scene
// (+[SBDisplayItem applicationDisplayItemWithBundleIdentifier:sceneIdentifier:]), so the card is the one a full-screen open of that scene finds.
// The window in front is the most recent app, as a full-screen app is when its transition ends: its card goes first with -_addAppLayoutToFront:,
// SpringBoard's own call for that (also its switcher's "bring to front"), never while a switcher shows or a workspace transaction runs (a gesture,
// an app switch: -[SBWorkspace currentTransaction]), so the list never changes under a running switcher animation.
// The card's picture: below (SpringBoard's own picture of the window's scene). Kill switch /tmp/msb-nowincards (debug builds).
// iPadOS 16+ (read on 17.5.1, 29 Oct): the switcher lives in SBMainSwitcherControllerCoordinator, one SBSwitcherController per screen. The same
// entry is the coordinator's -addAppLayoutForDisplayItem:windowScene:completion:, the same code as 15's but for one screen: a card already holds the
// item = only the completion; else -[SBAppLayout initWithItemsForLayoutRoles:@{1: item} configuration:1 environment:1 preferredDisplayOrdinal:] (the
// ordinal of that screen's layout state), inserted first by -_insertAppLayout:atIndex:0 contentViewController:<that screen's switcher's>
// modelMutationBlock:completion:. -_addAppLayoutToFront: and -recentAppLayouts are the coordinator's, of 15's shapes; the scene handle the picture is
// saved to comes from the screen's SBSwitcherController (-_deviceApplicationSceneHandleForDisplayItem:, the view controller's on 15). On 17.5.1 the
// windows had no card before this either (Aerial 5.1: a window opened straight and one restored after a respring; Zetsu 1.6.6: the same).
// 16.7.7 (iPad 2, 29 Oct): the same calls of the same shapes; the windows had no card before this either (Aerial 5.1: restored after a respring).
// 18.5 (A12Z, 29 Oct): the same calls of the same shapes (the add call's code: a card holding the item = only the completion, else the one-app
// layout, configuration 1, environment 1, the screen's ordinal, inserted at 0; -_addAppLayoutToFront: the same tail call), and the same picture calls.
// Opened on the versions where it was read and checked on the engines (MSBDWinCardOSChecked): 15 to 18.
#include "WindowCardPlan.h"

static const void *kWinCardAskedKey = &kWinCardAskedKey;   // per window: NSNumber, how many times SpringBoard was asked for its card
static const void *kWinCardAskedAtKey = &kWinCardAskedAtKey;   // per window: NSNumber, when (CACurrentMediaTime)
static const void *kWinCardPicturedKey = &kWinCardPicturedKey;   // per window: its card has a picture of ours
static const void *kWinCardPicAtKey = &kWinCardPicAtKey;   // per window: @[when its card's picture was taken (CACurrentMediaTime), its shape then]
static NSMutableDictionary<NSString *, NSNumber *> *gWinCardFrontAt;   // app -> when its window was last the one in front (DMWinCardsTick)
static BOOL DMWinCardsOff(void) { return DMTestFlag("/tmp/msb-nowincards"); }
// (a window's shape for its picture: the screen's orientation and the window's size -- a picture of another shape is not current,
//  MSBDWinCardPictureCurrent)
static NSString *DMWinCardShape(UIView *stage) {
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
    return [NSString stringWithFormat:@"%ld %@", o, NSStringFromCGSize(stage.bounds.size)];
}
static void DMWinCardTaken(UIView *stage) {   // (its card's picture is of now: ours taken, or SpringBoard's adopted)
    objc_setAssociatedObject(stage, kWinCardPicturedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kWinCardPicAtKey, @[@(CACurrentMediaTime()), DMWinCardShape(stage)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DMWinCardAdoptInstall(void);   // (below: SpringBoard's own pictures of the windows' scenes become their cards')
static void DMWinCardBarsInstall(void);   // (below: a window's card keeps its title bar)
// (an app being quit -- our red light, Force Quit, Activity Monitor's Quit (DMForceQuitBundle: Aerial's own close animation leaves no
//  kStageClosingKey), or gone by itself: its window shows a moment longer, but nothing of it is pictured or adopted -- iPad 2 16.7.7, a red-light
//  quit: SpringBoard's suspend picture of the dying app was placed, then "did not keep its window's picture" as it ended)
static BOOL DMWinCardAppGoing(NSString *b) { return DMAppQuitRecently(b) || DMAppJustExited(b); }
static BOOL gWinCardScened = NO;   // YES: 16+'s coordinator, whose add call takes the window's screen (-addAppLayoutForDisplayItem:windowScene:completion:)
// The switcher with SpringBoard's calls as read on 15.6.1 / 17.5.1 (nil: not here, or of another shape -- nothing is asked, the cards stay iPadOS's).
static id DMWinCardSwitcher(void) {
    static int checked = -1;
    if (checked == 0) return nil;
    BOOL anyOS = DMTestFlag("/tmp/msb-wincards-anyos");   // (debug: try the same calls on a version not checked yet)
    NSInteger major = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    if (!anyOS && !MSBDWinCardOSChecked(major)) { if (checked < 0) DMLog([NSString stringWithFormat:@"[wincard] iPadOS %ld: windows' App Switcher cards stay as iPadOS has them (not checked on this iPadOS yet)", (long)major]); checked = 0; return nil; }
    id sw = DMSwitcherController();
    if (!sw) return nil;   // (not made yet: asked again later)
    if (checked == 1) return sw;
    Class di = objc_getClass("SBDisplayItem");
    Method dm = di ? class_getClassMethod(di, NSSelectorFromString(@"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:")) : NULL;
    BOOL scened = ![sw isKindOfClass:objc_getClass("SBMainSwitcherViewController")];   // (15: the view controller; 16+: the coordinator, DMSwitcherController)
    BOOL ok = dm && [DMSMSigOfMethod(dm) isEqualToString:DMSMExpect(@encode(id), @encode(id), @encode(id), NULL)]
        && (scened ? DMSMSigOK(sw, NSSelectorFromString(@"addAppLayoutForDisplayItem:windowScene:completion:"), DMSMExpect(@encode(void), @encode(id), @encode(id), @encode(id), NULL), "addAppLayoutForDisplayItem:windowScene:completion:")
                     && DMSMSigOK(sw, NSSelectorFromString(@"switcherControllerForWindowScene:"), DMSMSigObjObj(), "switcherControllerForWindowScene:")
                   : DMSMSigOK(sw, NSSelectorFromString(@"addAppLayoutForDisplayItem:completion:"), DMSMExpect(@encode(void), @encode(id), @encode(id), NULL), "addAppLayoutForDisplayItem:completion:"))
        && DMSMSigOK(sw, NSSelectorFromString(@"_addAppLayoutToFront:"), DMSMExpect(@encode(void), @encode(id), NULL), "_addAppLayoutToFront:")
        && DMSMSigOK(sw, NSSelectorFromString(@"recentAppLayouts"), DMSMExpect(@encode(id), NULL), "recentAppLayouts");
    checked = ok ? 1 : 0;
    gWinCardScened = ok && scened;
    if (ok) { DMInitSwitcherLog(); DMWinCardAdoptInstall(); DMWinCardBarsInstall(); }   // (the switcher's environment events: the cards' pictures as iPadOS's App Switcher comes, DMWinCardsSwitcherComing; SpringBoard's own pictures of the windows: DMWinCardAdopt; the cards' title bars)
    DMLog(ok ? [NSString stringWithFormat:@"[wincard] every window gets its App Switcher card (SpringBoard's own add and bring-to-front calls are here: %@)", scened ? @"the coordinator's, per screen" : @"the switcher view controller's"]
             : @"[wincard] SpringBoard's add / bring-to-front calls are not as read on 15.6.1 / 17.5.1: windows' App Switcher cards stay as iPadOS has them");
    return ok ? sw : nil;
}
// 16+: the screen whose switcher gets the window's card -- the window's own, when SpringBoard's coordinator has a switcher for it, else the iPad's own
// screen's (nil: neither has one: nothing is asked). Its switcher controller in *switcher (the one with the scene handles and the picture cache).
// 15 has one switcher: nil scene, *switcher = the view controller.
static UIWindowScene *DMWinCardWindowScene(id sw, UIView *stage, id *switcher) {
    if (switcher) *switcher = gWinCardScened ? nil : sw;
    if (!gWinCardScened || !sw) return nil;
    UIWindow *w = [stage isKindOfClass:[UIWindow class]] ? (UIWindow *)stage : stage.window;   // (a Zetsu window is a UIWindow; Aerial's and MilkyWay's stages are views in one)
    UIWindowScene *own = w.windowScene, *main = MSBDMainWindowScene();
    for (UIWindowScene *sc in @[own ?: (id)[NSNull null], main ?: (id)[NSNull null]]) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        id c = nil;
        @try { c = ((id (*)(id, SEL, id))objc_msgSend)(sw, NSSelectorFromString(@"switcherControllerForWindowScene:"), sc); } @catch (NSException *e) { c = nil; }
        if (c) { if (switcher) *switcher = c; return sc; }
    }
    return nil;
}
// The switcher's cards in their order (0 = most recent), each as its apps' bundle identifiers; layouts: the same cards (SBAppLayout).
static NSArray<NSArray<NSString *> *> *DMWinCardList(id sw, NSArray **layouts) {
    NSMutableArray *out = [NSMutableArray array];
    id list = sw ? ((id (*)(id, SEL))objc_msgSend)(sw, NSSelectorFromString(@"recentAppLayouts")) : nil;
    if (![list isKindOfClass:[NSArray class]]) { if (layouts) *layouts = @[]; return out; }
    for (id l in (NSArray *)list) {
        NSMutableArray *bs = [NSMutableArray array];
        id items = [l respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(l, @"allItems") : nil;
        if ([items isKindOfClass:[NSArray class]]) for (id it in (NSArray *)items) { NSString *b = DMSMItemBundle(it); if (b.length) [bs addObject:b]; }
        [out addObject:bs];
    }
    if (layouts) *layouts = list;
    return out;
}
// The window's scene: the one its view shows (Aerial, MilkyWay4), else the app's scene SpringBoard last updated for it, else FrontBoard's foreground
// one (a Zetsu window has no view that names its scene: DMStageScene answers nil there, M1 par07).
static id DMWinCardScene(UIView *stage, NSString *b) {
    id sc = DMStageScene(stage, b);
    if (!sc) sc = DMSceneForBundle(b);
    if (!sc) sc = DMFrontBoardSceneForBundle(b);
    return sc;
}
static NSString *DMWinCardSceneID(UIView *stage, NSString *b) {   // (the window's scene: "sceneID:<bundle>-default" / "-<UUID>")
    id sc = DMWinCardScene(stage, b);
    NSString *sid = nil; @try { sid = sc ? [sc valueForKey:@"identifier"] : nil; } @catch (id e) { sid = nil; }
    return [sid isKindOfClass:[NSString class]] && [sid hasPrefix:@"sceneID:"] ? sid : nil;
}
static void DMWinCardAsk(id sw, UIView *stage, NSString *b, NSString *sid, NSString *why) {
    id item = nil;
    @try { item = ((id (*)(id, SEL, id, id))objc_msgSend)((id)objc_getClass("SBDisplayItem"), NSSelectorFromString(@"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:"), b, sid); }
    @catch (NSException *e) { item = nil; }
    if (!item) { DMLog([NSString stringWithFormat:@"[wincard] %@: no display item for %@", b, sid]); return; }
    UIWindowScene *screen = DMWinCardWindowScene(sw, stage, NULL);   // (16+: the screen whose switcher takes the card; 15: none)
    if (gWinCardScened && !screen) { DMLog([NSString stringWithFormat:@"[wincard] %@: no switcher for its window's screen: not asked", b]); return; }
    NSInteger n = [objc_getAssociatedObject(stage, kWinCardAskedKey) integerValue] + 1;
    objc_setAssociatedObject(stage, kWinCardAskedKey, @(n), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kWinCardAskedAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *bb = [b copy];
    void (^done)(BOOL, BOOL) = ^(BOOL finished, BOOL other) { if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wincard] %@: SpringBoard's insertion done (%d %d)", bb, finished, other]); };
    @try {
        if (gWinCardScened) ((void (*)(id, SEL, id, id, id))objc_msgSend)(sw, NSSelectorFromString(@"addAppLayoutForDisplayItem:windowScene:completion:"), item, screen, done);
        else ((void (*)(id, SEL, id, id))objc_msgSend)(sw, NSSelectorFromString(@"addAppLayoutForDisplayItem:completion:"), item, done);
    }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wincard] %@: SpringBoard's add failed: %@", b, e.reason]); return; }
    DM_FEATURE_MARK("window-app-switcher-card");
    DMLog([NSString stringWithFormat:@"[wincard] %@ has a window and no App Switcher card (%@): SpringBoard's own card asked for its scene %@", b, why, [sid substringFromIndex:8]]);
    __weak UIView *ws = stage;   // (its picture once the card is in: the next turn of the run loop)
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s2 = ws; extern BOOL DMWinCardPictureFlag(UIView *, NSString *); if (s2) DMWinCardPictureFlag(s2, bb); });
}
// SpringBoard in a workspace transaction (an app switch, a switcher gesture, the App Switcher coming or going): no list change then.
static BOOL DMWinCardBusy(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL t = NSSelectorFromString(@"currentTransaction");
    if (![ws respondsToSelector:t] || !DMSMSigOK(ws, t, DMSMExpect(@encode(id), NULL), "currentTransaction")) return YES;   // (cannot tell: wait)
    return ((id (*)(id, SEL))objc_msgSend)(ws, t) != nil;
}
// ---- the card's picture ----
// SpringBoard pictures an app when it leaves the screen (its suspend snapshot: the scene's own capture, -[FBScene createSnapshotWithContext:] and
// -[FBSceneSnapshot capture], saved by -[SBDeviceApplicationSceneHandle saveSuspendSnapshot:]), and a card shows the newest picture whose reference
// size is the full screen's (-[SBAppSwitcherSnapshotImageCache _loadSnapshotForRequest:withDisplayItem:inAppLayout:] asks the scene handle for the
// best snapshot of that size). A window's app never leaves the screen and its scene is the window's size, so there was no picture the card could
// use: the card stayed black (M1 15.6.1: Tips, Settings, App Store windows; 1.5.2's cards of windows too) or showed a full-screen picture from long
// before. So the window's scene is pictured the same way, and the picture says where the app's content lies in a full screen -- the reference size
// the screen's, the content frame the window's content fitted into it (-setReferenceSize:, -setContentFrame:; SpringBoard places a picture
// that is smaller than its card by that frame: -[SBAppSwitcherReusableSnapshotView _snapshotImageFrameForCacheEntry:]). When the card is made, when
// its window leaves the front, and whenever iPadOS's App Switcher comes up while the picture is not current (the windows' content then, as the
// full-screen app's card shows its content then; one window per turn of the run loop, DMWinCardsSwitcherComing).
typedef NS_ENUM(NSInteger, DMWinPicMode) { DMWinPicFit = 0, DMWinPicPlace = 1, DMWinPicFill = 2, DMWinPicRaw = 3, DMWinPicOff = 4 };
static DMWinPicMode DMWinCardPicMode(void) {
#if DEBUG
    NSString *m = [[NSString stringWithContentsOfFile:@"/tmp/msb-wincard-pic" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];   // (debug: place / fill / raw / off, to compare)
    if ([m isEqualToString:@"place"]) return DMWinPicPlace;
    if ([m isEqualToString:@"fill"]) return DMWinPicFill;
    if ([m isEqualToString:@"raw"]) return DMWinPicRaw;
    if ([m isEqualToString:@"off"]) return DMWinPicOff;
#endif
    return DMWinPicFit;
}
static id DMWinCardItem(id sw, NSString *b) {   // (the card's display item of this app: a one-app card's)
    NSArray *layouts = nil; NSArray<NSArray<NSString *> *> *cards = DMWinCardList(sw, &layouts);
    for (NSUInteger i = 0; i < cards.count && i < layouts.count; i++) {
        if (cards[i].count != 1 || ![cards[i].firstObject isEqualToString:b]) continue;
        id items = DMCall(layouts[i], @"allItems");
        return [items isKindOfClass:[NSArray class]] ? [(NSArray *)items firstObject] : nil;
    }
    return nil;
}
// owner: the switcher that has the scene handles and the picture cache (15: the view controller; 16+: the screen's SBSwitcherController).
static BOOL DMWinCardPicOK(id owner, id handle, id scene) {   // (every call the picture makes, of the shape read on 15.6.1 / 17.5.1)
    static int ok = -1;
    if (ok >= 0) return ok;
    if (!owner || !handle || !scene) return NO;   // (asked again with all three)
    Class xs = objc_getClass("XBApplicationSnapshot"), fs = objc_getClass("FBSceneSnapshot");
    Method rs = xs ? class_getInstanceMethod(xs, NSSelectorFromString(@"setReferenceSize:")) : NULL, cf = xs ? class_getInstanceMethod(xs, NSSelectorFromString(@"setContentFrame:")) : NULL;
    Method cap = fs ? class_getInstanceMethod(fs, NSSelectorFromString(@"capture")) : NULL;
    ok = DMSMSigOK(owner, NSSelectorFromString(@"_deviceApplicationSceneHandleForDisplayItem:"), DMSMExpect(@encode(id), @encode(id), NULL), "_deviceApplicationSceneHandleForDisplayItem:")
      && DMSMSigOK(handle, NSSelectorFromString(@"saveSuspendSnapshot:"), DMSMExpect(@encode(void), @encode(id), NULL), "saveSuspendSnapshot:")
      && DMSMSigOK(handle, NSSelectorFromString(@"mostRecentSceneSnapshotsForScale:launchingOrientation:"), DMSMExpect(@encode(id), @encode(double), @encode(long long), NULL), "mostRecentSceneSnapshotsForScale:launchingOrientation:")
      && DMSMSigOK(scene, NSSelectorFromString(@"snapshotContext"), DMSMExpect(@encode(id), NULL), "snapshotContext")
      && DMSMSigOK(scene, NSSelectorFromString(@"createSnapshotWithContext:"), DMSMExpect(@encode(id), @encode(id), NULL), "createSnapshotWithContext:")
      && cap && [DMSMSigOfMethod(cap) isEqualToString:DMSMExpect(@encode(BOOL), NULL)]
      && rs && [DMSMSigOfMethod(rs) isEqualToString:DMSMExpect(@encode(void), @encode(CGSize), NULL)]
      && cf && [DMSMSigOfMethod(cf) isEqualToString:DMSMExpect(@encode(void), @encode(CGRect), NULL)];
    if (!ok) DMLog(@"[wincard] SpringBoard's picture calls are not as read on 15.6.1 / 17.5.1: windows' cards keep the picture SpringBoard has");
    return ok;
}
// A rect of the screen (the interface's points) in the screen's fixed portrait space, as SpringBoard's pictures are kept (DMScreenToNative's turn).
static CGRect DMWinCardPortraitRect(CGRect r, long o, CGSize portrait) {
    CGPoint a = r.origin, b = CGPointMake(CGRectGetMaxX(r), CGRectGetMaxY(r));
    CGPoint pa = DMScreenToNative(a, o, portrait), pb = DMScreenToNative(b, o, portrait);
    return CGRectMake(MIN(pa.x, pb.x), MIN(pa.y, pb.y), fabs(pb.x - pa.x), fabs(pb.y - pa.y));
}
// SpringBoard keeps the picture a few moments after -saveSuspendSnapshot: returns (its manifest's queue) and lets a suspend picture go 5 s after it
// was taken (-[SBApplication saveSuspendSnapshot:forSceneHandle:] -setExpirationDate: now + 5 s: it is the picture of an app leaving the screen
// until the app's own one comes, M1 15.6.1). A window's app never sends one of its own, so ours is kept until the next one replaces it (each
// App Switcher coming takes a new one unless it is current; SpringBoard's next suspend picture of the app -- full screen, leaving the screen --
// removes it as it removes its own older ones). The same for SpringBoard's own suspend picture of a window's scene that becomes its card's on 18
// (DMWinCardAdopt): its 5 s are that same wait for the app's own picture, which a window's scene never gets in a card's shape (the app pictures its
// scene at the window's size; the card asks for the screen's) -- at SpringBoard's 5 s it was gone 5 s after it was taken and nothing was left for
// the card (18.5 trace, 4826e12). Asked again every 0.1 s for 1.5 s until it is there; then the card's cache is told.
static double DMWinCardPicLife(void) {
#if DEBUG
    double d = [[NSString stringWithContentsOfFile:@"/tmp/msb-wincard-life" encoding:NSUTF8StringEncoding error:nil] doubleValue];
    if (d > 0) return d;
#endif
    return 1800.0;
}
static id DMWinCardContentOf(id owner) {   // (that switcher's content view controller: the cards' picture cache is its)
    SEL cv = NSSelectorFromString(@"contentViewController");
    return [owner respondsToSelector:cv] && DMSMSigOK(owner, cv, DMSMSigObj(), "contentViewController") ? ((id (*)(id, SEL))objc_msgSend)(owner, cv) : nil;
}
// The picture's orientation. SpringBoard keeps a scene's picture under the scene's own interface orientation (-[SBApplication saveSuspendSnapshot:
// forSceneHandle:] makes the XBApplicationSnapshot of the scene snapshot, and saves it only while the scene's settings and its client agree on the
// orientation), and a card asks for the screen's (-[SBAppSwitcherSnapshotImageCache _loadSnapshotForRequest:withDisplayItem:inAppLayout:]:
// -_orientationForAppLayout:, then -bestSnapshotWithImageName:...launchingOrientation:). Not always the same: on 16.7.7 an Aerial 5.1 window's
// scene is a portrait scene (1) in Aerial's turned window while the screen is landscape (3) (iPad 2, 29 Oct). Looked up under the screen's
// orientation ours was not found ("did not keep its window's picture"), kept the scene's size as its reference size and the card stayed black;
// found under the scene's but left at 1, the card drew it a quarter turned (sideways). So ours is looked up under the scene's orientation (sceneO)
// and given the screen's (-setInterfaceOrientation:): upright and current. The image itself needs no change (it is as the window shows it, with
// the imageOrientation 0 SpringBoard's own pictures have). Where the two agree (15's windows) nothing changes. Debug /tmp/msb-wincard-noturn:
// the orientation left as SpringBoard kept it, to compare.
static void DMWinCardPlacePicture(id owner, id handle, id item, NSString *b, CGSize sceneSize, CGRect content, CGSize portrait, long o, long sceneO, CFTimeInterval t0, int tries, NSString *why) {
    NSUInteger placed = 0;
    @try {
        id list = ((id (*)(id, SEL, double, long long))objc_msgSend)(handle, NSSelectorFromString(@"mostRecentSceneSnapshotsForScale:launchingOrientation:"), [UIScreen mainScreen].scale, (long long)sceneO);
        NSDate *since = [NSDate dateWithTimeIntervalSinceNow:-(CACurrentMediaTime() - t0) - 1.0];
        for (id x in ([list isKindOfClass:[NSArray class]] ? list : @[])) {   // (ours: just saved, of the scene's own size)
            CGSize rsz = [[x valueForKey:@"referenceSize"] CGSizeValue]; NSString *name = [x valueForKey:@"name"]; NSDate *made = [x valueForKey:@"creationDate"];
            if (![name isEqual:@"SBSuspendSnapshot"] || fabs(rsz.width - sceneSize.width) > 0.5 || fabs(rsz.height - sceneSize.height) > 0.5 || ![made isKindOfClass:[NSDate class]] || [made compare:since] == NSOrderedAscending) continue;
            NSMutableArray *all = [NSMutableArray arrayWithObject:x];
            id variants = [x respondsToSelector:NSSelectorFromString(@"variants")] ? DMCall(x, @"variants") : nil;
            if ([variants isKindOfClass:[NSArray class]]) [all addObjectsFromArray:variants];
            for (id v in all) {
                ((void (*)(id, SEL, CGSize))objc_msgSend)(v, NSSelectorFromString(@"setReferenceSize:"), portrait);
                ((void (*)(id, SEL, CGRect))objc_msgSend)(v, NSSelectorFromString(@"setContentFrame:"), content);
                if ([v respondsToSelector:NSSelectorFromString(@"setExpirationDate:")]) ((void (*)(id, SEL, id))objc_msgSend)(v, NSSelectorFromString(@"setExpirationDate:"), [NSDate dateWithTimeIntervalSinceNow:DMWinCardPicLife()]);
                SEL so = NSSelectorFromString(@"setInterfaceOrientation:");
                if (sceneO != o && !DMTestFlag("/tmp/msb-wincard-noturn") && DMSMSigOK(v, so, DMSMExpect(@encode(void), @encode(long long), NULL), "setInterfaceOrientation:")) {
                    ((void (*)(id, SEL, long long))objc_msgSend)(v, so, (long long)o);
                    DM_FEATURE_MARK("window-app-switcher-card-picture-turned");
                }
            }
            placed++;
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wincard] %@: its picture could not be placed: %@", b, e.reason]); return; }
    if (!placed) {
        if (tries >= 15) { DMLog([NSString stringWithFormat:@"[wincard] %@: SpringBoard did not keep its window's picture (%@)", b, why]); return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMWinCardPlacePicture(owner, handle, item, b, sceneSize, content, portrait, o, sceneO, t0, tries + 1, why); });
        return;
    }
    id cc = DMWinCardContentOf(owner);
    id cache = [cc respondsToSelector:NSSelectorFromString(@"snapshotCache")] ? DMCall(cc, @"snapshotCache") : nil;
    SEL rl = NSSelectorFromString(@"reloadSnapshotForDisplayItem:");
    if (cache && DMSMSigOK(cache, rl, DMSMExpect(@encode(void), @encode(id), NULL), "reloadSnapshotForDisplayItem:")) ((void (*)(id, SEL, id))objc_msgSend)(cache, rl, item);
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wincard] %@: its picture is the card's now (%.0f ms after it was taken, %lu kept; scene orientation %ld, screen %ld)", b, (CACurrentMediaTime() - t0) * 1000.0, (unsigned long)placed, sceneO, o]);
}
// Where a picture of the window's scene (sf: the scene's size) goes in its card: the screen as the reference (portrait), the window's content fitted
// into it (content), the screen's orientation (o) and the scene's own (sceneO, the one SpringBoard keeps the picture under).
static void DMWinCardPlacement(UIView *stage, id scene, CGSize sf, DMWinPicMode mode, CGRect *content, CGSize *portrait, long *o, long *sceneO) {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    *portrait = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
    *o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
    *sceneO = *o;   // (the orientation SpringBoard keeps the picture under: the scene's own, DMWinCardPlacePicture)
    @try { id st = DMCall(scene, @"settings"); SEL io = NSSelectorFromString(@"interfaceOrientation"); if (st && DMSMSigOK(st, io, DMSMExpect(@encode(long long), NULL), "interfaceOrientation")) *sceneO = (long)((long long (*)(id, SEL))objc_msgSend)(st, io); } @catch (NSException *e) { *sceneO = *o; }
    if (*sceneO < 1 || *sceneO > 4) *sceneO = *o;
    *content = CGRectMake(0, 0, sf.width, sf.height);
    if (mode == DMWinPicFit) {   // (the window's content as large as the card allows, its own shape kept, in the middle)
        double k = MIN(portrait->width / sf.width, portrait->height / sf.height);
        CGSize z = CGSizeMake(round(sf.width * k), round(sf.height * k));
        *content = CGRectMake(round((portrait->width - z.width) / 2.0), round((portrait->height - z.height) / 2.0), z.width, z.height);
    } else if (mode == DMWinPicFill) *content = CGRectMake(0, 0, portrait->width, portrait->height);
    else if (mode == DMWinPicPlace) *content = DMWinCardPortraitRect([stage convertRect:stage.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace], *o, *portrait);
}
static BOOL gWinCardSaving = NO;   // (our own -saveSuspendSnapshot: is running: SpringBoard's own pictures are adopted below, ours are placed here)
static BOOL DMWinCardPicture(UIView *stage, NSString *b, NSString *why) {
    DMWinPicMode mode = DMWinCardPicMode();
    if (mode == DMWinPicOff || !stage || !b.length) return NO;
    if (!MSBDAppPictureAllowed(b)) return NO;   // (D54: none is taken of an app locked or hidden with Face ID; its card shows what iPadOS shows of it)
    id sw = DMWinCardSwitcher();
    id item = sw ? DMWinCardItem(sw, b) : nil;
    id owner = nil; DMWinCardWindowScene(sw, stage, &owner);   // (the switcher of the window's screen: 15's view controller, 16+'s SBSwitcherController)
    SEL hs = NSSelectorFromString(@"_deviceApplicationSceneHandleForDisplayItem:");
    id handle = item && [owner respondsToSelector:hs] ? ((id (*)(id, SEL, id))objc_msgSend)(owner, hs, item) : nil;
    id scene = DMWinCardScene(stage, b);
    if (!item || !handle || !scene || !DMWinCardPicOK(owner, handle, scene)) return NO;
    CFTimeInterval t0 = CACurrentMediaTime();
    id ctx = DMCall(scene, @"snapshotContext");
    id shot = nil; BOOL captured = NO; CGRect sf = CGRectZero;
    @try {
        shot = ctx ? ((id (*)(id, SEL, id))objc_msgSend)(scene, NSSelectorFromString(@"createSnapshotWithContext:"), ctx) : nil;
        captured = shot && ((BOOL (*)(id, SEL))objc_msgSend)(shot, NSSelectorFromString(@"capture"));
        sf = [[ctx valueForKey:@"frame"] CGRectValue];
    } @catch (NSException *e) { captured = NO; }
    if (!captured || sf.size.width < 50.0 || sf.size.height < 50.0) { if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wincard] %@: its window's picture could not be taken (%@)", b, why]); return NO; }
    gWinCardSaving = YES;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(handle, NSSelectorFromString(@"saveSuspendSnapshot:"), shot); } @finally { gWinCardSaving = NO; }
    CGRect content; CGSize portrait; long o, sceneO;
    DMWinCardPlacement(stage, scene, sf.size, mode, &content, &portrait, &o, &sceneO);
    if (mode != DMWinPicRaw) DMWinCardPlacePicture(owner, handle, item, b, sf.size, content, portrait, o, sceneO, t0, 0, why);
    DM_FEATURE_MARK("window-app-switcher-card-picture");
    DMLog([NSString stringWithFormat:@"[wincard] %@: its window pictured for its card (%@): scene %@, to be shown in %@ of the card, %.1f ms", b, why, NSStringFromCGSize(sf.size), NSStringFromCGRect(content), (CACurrentMediaTime() - t0) * 1000.0]);
    return YES;
}
// SpringBoard's own picture of a window's scene. iPadOS 18 (A12Z 18.5, Aerial 5.1, 29 Oct): as iPadOS's App Switcher comes, SpringBoard takes the
// windows' scenes into the background for a moment (Clock's window: will resign active, did enter background, and in the foreground again 7 ms
// later), and pictures each one as it leaves the screen -- -[SBApplication saveSuspendSnapshot:forSceneHandle:] deletes the scene's older suspend
// pictures (ours, taken as the switcher came) and saves its own of the scene's size, under the scene's orientation (portrait in the landscape
// screen), for 5 s. The card, asking for the screen's orientation, found nothing and showed the app's launch picture (contentType
// GeneratedDefault, the bars without content) -- on 15-17 the windows' scenes stayed in the foreground, so ours was never replaced. So SpringBoard's
// own picture of a scene that has an engine's window becomes its card's picture as ours does (DMWinCardPlacePicture: the screen as the reference,
// the window fitted into it, the screen's orientation, the longer life): it is the window as it left the screen, as a full-screen app's card is.
// Our own saves go through the same method and are left to DMWinCardPicture (gWinCardSaving).
static void DMWinCardAdopt(NSString *b, id handle) {
    DMWinPicMode mode = DMWinCardPicMode();
    if (mode == DMWinPicOff || mode == DMWinPicRaw || !b.length || !handle || DMWinCardsOff() || DMSMEngine() || DMActiveEngine() == DMEngineNone || DMWinCardAppGoing(b)) return;
    if (!MSBDAppPictureAllowed(b)) return;   // (D54: SpringBoard's own picture of a locked or hidden app goes after its 5 s, not after our 30 min)
    UIView *stage = nil;
    for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:b] && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue]) { stage = st; break; }
    id sw = stage ? DMWinCardSwitcher() : nil;
    id item = sw ? DMWinCardItem(sw, b) : nil;   // (only an app whose window has its one-app card)
    id owner = nil; DMWinCardWindowScene(sw, stage, &owner);
    id scene = item ? DMWinCardScene(stage, b) : nil;
    id ctx = scene ? DMCall(scene, @"snapshotContext") : nil;
    CGRect sf = CGRectZero; @try { sf = ctx ? [[ctx valueForKey:@"frame"] CGRectValue] : CGRectZero; } @catch (NSException *e) { sf = CGRectZero; }
    if (!item || !owner || !scene || sf.size.width < 50.0 || sf.size.height < 50.0 || !DMWinCardPicOK(owner, handle, scene)) return;
    CGRect content; CGSize portrait; long o, sceneO;
    DMWinCardPlacement(stage, scene, sf.size, mode, &content, &portrait, &o, &sceneO);
    DMWinCardPlacePicture(owner, handle, item, b, sf.size, content, portrait, o, sceneO, CACurrentMediaTime(), 0, @"SpringBoard pictured its window");
    DMWinCardTaken(stage);
    DM_FEATURE_MARK("window-app-switcher-card-picture-adopted");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wincard] %@: SpringBoard pictured its window's scene itself: that picture is the card's (scene %@, shown in %@)", b, NSStringFromCGSize(sf.size), NSStringFromCGRect(content)]);
}
static void (*o_WinCardSBSave)(id, SEL, id, id);
static void DMWinCardSBSave(id self, SEL _cmd, id snapshot, id handle) {   // -[SBApplication saveSuspendSnapshot:forSceneHandle:]
    o_WinCardSBSave(self, _cmd, snapshot, handle);
    if ([NSThread isMainThread] && gWinCardSaving) return;   // (ours: DMWinCardPicture places it -- its save runs on the main thread, inside the flag)
    NSString *b = [self respondsToSelector:@selector(bundleIdentifier)] ? [self bundleIdentifier] : nil;
    if (![b isKindOfClass:[NSString class]]) return;
    id h = handle; NSString *bb = [b copy];
    // (whether the app has a window is asked on the main thread: it walks the engines' views, and nothing says SpringBoard saves on that thread.
    //  A full-screen app leaving the screen: SpringBoard's picture as it is. SpringBoard's manifest keeps the picture a moment later:
    //  DMWinCardPlacePicture waits for it)
    dispatch_async(dispatch_get_main_queue(), ^{ if (DMHasWindowFor(bb)) DMWinCardAdopt(bb, h); });
}
static void DMWinCardAdoptInstall(void) {   // (once, where the cards are on: DMWinCardSwitcher)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBApplication");
    SEL sel = sel_registerName("saveSuspendSnapshot:forSceneHandle:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(id), NULL)]) {
        DMLog([NSString stringWithFormat:@"[wincard] SpringBoard's suspend picture call is %s here: its own pictures of the windows stay as it saves them", m ? method_getTypeEncoding(m) : "not there"]);
        return;
    }
    MSHookMessageEx(c, sel, (IMP)DMWinCardSBSave, (IMP *)&o_WinCardSBSave);
    DMLog(@"[wincard] SpringBoard's own pictures of the windows' scenes become their cards' pictures");
}
// (a new card's picture: an app that is still starting has nothing to picture yet -- Clock's cold start in a MilkyWay4 window, M1 par05 -- so it is
//  tried again each second, three times)
static void DMWinCardPictureNew(UIView *stage, NSString *b, int tries) {
    if (!stage) return;   // (the window went meanwhile; a Zetsu window is a UIWindow of its own, with no superview)
    if (DMWinCardPicture(stage, b, tries ? @"its card is new, the app has started" : @"its card is new")) { DMWinCardTaken(stage); return; }
    if (tries >= 3) return;
    __weak UIView *ws = stage; NSString *bb = [b copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *s2 = ws; if (s2 && ![objc_getAssociatedObject(s2, kWinCardPicturedKey) boolValue]) DMWinCardPictureNew(s2, bb, tries + 1); });
}
MSBD_PUBLISHED_EXPORT BOOL DMWinCardPictureFlag(UIView *stage, NSString *b) { DMWinCardPictureNew(stage, b, 0); return YES; }
// iPadOS's App Switcher is coming (a switcher transition to its environment, 2): every window that is showing gets a picture of now for its card,
// and each one never pictured. Not inside SpringBoard's transition event, where they were all taken at once (review of 1.7.0): each one is the
// scene rendered and saved, 2-8 ms a window with SpringBoard calm and far more under an animation (33 ms in the switcher's closing one, 158 ms
// under our Mac Switcher's), so a few windows held the switcher's start back. The event only works out which (MSBDWinCardPictureOrder: not a
// picture that is still current -- taken since the window was last in front, at this orientation and size, under 5 s ago) and in which order
// (the window in front first: its card is the switcher's first); they are then taken one per turn of the main run loop, while the App Switcher is
// coming or up. Gone meanwhile: the rest is left (the tick pictures the window that leaves the front; the next coming the others). Each picture
// still reaches its card ~110 ms after it is taken (SpringBoard's manifest), within the switcher's coming, as before. Once per coming (the event
// comes several times).
static NSPointerArray *gWinCardPicQueue;   // (this coming's windows still to picture, weakly: a window that closes meanwhile is left out)
static BOOL gWinCardPicStepping = NO;
// ---- a window's card keeps its title bar (1.8.1 item 7) ----
// A card shows SpringBoard's picture of the app's scene, which has no title bar: the engines' title bars are ours, outside the scene. So the cards had
// none, and the bars came back with the windows on the way out (KT, 4 Nov; Stage Manager's own cards: DMSMChrome). The card gets one of its own above
// its picture, in the picture's scale, with the window's lights (colored on the active window's), as a window keeps its title bar in Mission Control on
// a Mac. It lies in the card, above the picture's clipping; it takes no touch. Debug /tmp/msb-wincards-nobar: none, as before.
@interface DMWinCardBar : UIView
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, weak) UIImageView *picture;
@property (nonatomic) CGFloat pictureRadius;
@end
@implementation DMWinCardBar
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        self.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        NSMutableArray *dots = [NSMutableArray array];
        for (int i = 0; i < 3; i++) {
            UIView *dot = DMMakeLightDot(i, NO, NULL);
            dot.center = CGPointMake(4.0 + kLightCell * (i + 0.5), kStageBarHeight / 2.0);   // (where a window has them: DMAerial5Lights)
            [self addSubview:dot]; [dots addObject:dot];
        }
        __weak DMWinCardBar *weakSelf = self;
        DMLightGroupAttach(self, @[], dots, ^NSString *{ return weakSelf.bundle; });
    }
    return self;
}
@end
static const void *kWinCardBarKey = &kWinCardBarKey;
static const void *kWinCardBarLayoutKey = &kWinCardBarLayoutKey;   // (the card's layout the last answer was for, and when)
static UIImageView *DMWinCardPictureView(UIView *card) {   // (the picture a card shows: the image in SpringBoard's snapshot view that is not hidden)
    Class sc = objc_getClass("SBSwitcherSnapshotImageView");
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:card];
    for (int n = 0; todo.count && n < 120; n++) {
        UIView *v = todo.firstObject; [todo removeObjectAtIndex:0];
        if (v.hidden || [v isKindOfClass:[DMWinCardBar class]]) continue;
        if (sc && [v isKindOfClass:sc]) {
            NSMutableArray<UIView *> *in = [NSMutableArray arrayWithObject:v];
            for (int m = 0; in.count && m < 16; m++) {
                UIView *x = in.firstObject; [in removeObjectAtIndex:0];
                if ([x isKindOfClass:[UIImageView class]] && !x.hidden && ((UIImageView *)x).image) return (UIImageView *)x;
                [in addObjectsFromArray:x.subviews];
            }
            continue;
        }
        [todo addObjectsFromArray:v.subviews];
    }
    return nil;
}
static void DMWinCardBarShapePicture(DMWinCardBar *bar, UIImageView *picture, BOOL under) {   // (under the bar the picture has no rounded top corners)
    if (!picture) return;
    picture.layer.maskedCorners = under ? kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner : kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
}
static NSHashTable<DMWinCardBar *> *gWinCardBars;   // (every card's bar, weakly: all hidden at once as the App Switcher goes)
static void DMWinCardBarsHideAll(void) {
    for (DMWinCardBar *bar in [gWinCardBars allObjects]) if (!bar.hidden) { bar.hidden = YES; DMWinCardBarShapePicture(bar, bar.picture, NO); }
}
static void DMWinCardBarSync(UIView *card) {
    DMWinCardBar *bar = objc_getAssociatedObject(card, kWinCardBarKey);
    NSString *b = nil;
    // (only while iPadOS's App Switcher shows: WindowCardPlan.h MSBDWinCardBarShown -- the card of a full-screen app kept it, a line at the top)
    if (MSBDWinCardBarShown(gEnvMode) && !DMSMEngine() && DMActiveEngine() != DMEngineNone && !DMWinCardsOff() && !DMTestFlag("/tmp/msb-wincards-nobar") && [card respondsToSelector:NSSelectorFromString(@"appLayout")]) {
        // (every layout of the card, every frame of its animation: its app is asked again only for another layout, or after half a second)
        id layout = DMCall(card, @"appLayout");
        NSArray *was = objc_getAssociatedObject(card, kWinCardBarLayoutKey);
        CFTimeInterval now = CACurrentMediaTime();
        if (was.count == 3 && (__bridge void *)layout == [was[0] pointerValue] && now - [was[1] doubleValue] < 0.5) b = [was[2] length] ? was[2] : nil;
        else {
            b = DMCardWindowApp(card);
            objc_setAssociatedObject(card, kWinCardBarLayoutKey, @[[NSValue valueWithPointer:(__bridge void *)layout], @(now), b ?: @""], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    UIImageView *picture = b.length ? (bar.picture && bar.picture.window == card.window && !bar.picture.hidden && bar.picture.image ? bar.picture : DMWinCardPictureView(card)) : nil;
    if (!picture || picture.bounds.size.width < 50.0) {
        if (bar && !bar.hidden) { bar.hidden = YES; DMWinCardBarShapePicture(bar, bar.picture, NO); }
        return;
    }
    if (!bar) {
        bar = [[DMWinCardBar alloc] initWithFrame:CGRectMake(0, 0, 100.0, kStageBarHeight)];
        objc_setAssociatedObject(card, kWinCardBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gWinCardBars) gWinCardBars = [NSHashTable weakObjectsHashTable];
        [gWinCardBars addObject:bar];
        DM_FEATURE_MARK("window-app-switcher-card-bar");
    }
    if (picture != bar.picture) { DMWinCardBarShapePicture(bar, bar.picture, NO); bar.picture = picture; }
    if (bar.superview != card) [card addSubview:bar];
    if (card.subviews.lastObject != bar) [card bringSubviewToFront:bar];
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    if (bar.hidden || ![bar.bundle isEqualToString:b]) {
        bar.hidden = NO; bar.bundle = b;
        bar.backgroundColor = dark ? [UIColor colorWithWhite:0.19 alpha:1.0] : [UIColor colorWithWhite:0.91 alpha:1.0];   // (the windows' title bars')
        [objc_getAssociatedObject(bar, kLightGroupKey) apply];
    }
    DMWinCardBarShapePicture(bar, picture, YES);
    CGRect pic = [picture convertRect:picture.bounds toView:card];
    double s, cx, cy; CGFloat w = picture.bounds.size.width;
    MSBDWinCardBarPlace(pic.origin.x, pic.origin.y, pic.size.width, w, kStageBarHeight, &s, &cx, &cy);
    [UIView performWithoutAnimation:^{
        bar.bounds = CGRectMake(0, 0, w, kStageBarHeight);
        bar.layer.cornerRadius = picture.layer.cornerRadius;
        bar.layer.cornerCurve = picture.layer.cornerCurve;
        bar.transform = CGAffineTransformMakeScale(s, s);
        bar.center = CGPointMake(cx, cy);
    }];
}
static void (*o_WinCardLayout)(id, SEL);
static void DMWinCardLayout(id self, SEL _cmd) { o_WinCardLayout(self, _cmd); DMWinCardBarSync((UIView *)self); }
static void (*o_WinCardSnapLayout)(id, SEL);
static void DMWinCardSnapLayout(id self, SEL _cmd) { o_WinCardSnapLayout(self, _cmd); DMWinCardBarSync((UIView *)self); }
static void DMWinCardBarsInstall(void) {   // (once, where the cards are on: DMWinCardSwitcher)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class a = objc_getClass("SBFluidSwitcherItemContainer"), c = objc_getClass("SBReusableSnapshotItemContainer");   // (the second overrides -layoutSubviews without passing through the first)
    if (a) MSHookMessageEx(a, @selector(layoutSubviews), (IMP)DMWinCardLayout, (IMP *)&o_WinCardLayout);
    if (c) MSHookMessageEx(c, @selector(layoutSubviews), (IMP)DMWinCardSnapLayout, (IMP *)&o_WinCardSnapLayout);
}
static void DMWinCardBarsTick(void) {   // (the picture a card shows changes without a layout of the card: each 0.2 s tick while the App Switcher shows)
    if (gEnvMode != 2) return;
    id vc = DMMainSwitcherContent();
    id vis = [vc respondsToSelector:NSSelectorFromString(@"visibleItemContainers")] ? DMCall(vc, @"visibleItemContainers") : nil;
    NSArray *conts = [vis isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)vis allValues] : ([vis isKindOfClass:[NSArray class]] ? vis : @[]);
    for (UIView *c in conts) if ([c isKindOfClass:[UIView class]]) DMWinCardBarSync(c);
}
static void DMWinCardBarsSoon(int left) {   // (as the App Switcher comes its cards get their pictures over its first moments: about each frame for 0.6 s, then the tick)
    if (gEnvMode != 2 || left <= 0) return;
    DMWinCardBarsTick();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.033 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMWinCardBarsSoon(left - 1); });
}
static void DMWinCardsPictureStep(void) {
    UIView *st = nil;
    while (!st && gWinCardPicQueue.count) { st = (__bridge UIView *)[gWinCardPicQueue pointerAtIndex:0]; [gWinCardPicQueue removePointerAtIndex:0]; }
    if (!st || gEnvMode != 2 || DMWinCardsOff()) { gWinCardPicQueue = nil; gWinCardPicStepping = NO; return; }   // (done, or the App Switcher went)
    NSString *b = DMStageBundle(st);
    if (b.length && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue] && !DMWinCardAppGoing(b) && DMWinCardPicture(st, b, @"the App Switcher comes")) DMWinCardTaken(st);
    dispatch_async(dispatch_get_main_queue(), ^{ DMWinCardsPictureStep(); });   // (the next window: the next turn of the run loop)
}
static void DMWinCardsSwitcherComing(long long mode) {
    static CFTimeInterval last = 0;
    if (!MSBDWinCardBarShown(mode)) DMWinCardBarsHideAll();   // (the App Switcher goes: its cards' bars go with it, also the card of the app it opens)
    if (mode != 2 || DMSMEngine() || DMActiveEngine() == DMEngineNone || DMWinCardsOff()) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 1.0) return;
    last = now;
    if (!DMWinCardSwitcher()) return;
    DMWinCardBarsSoon(18);
    NSArray<UIView *> *stages = DMAerialStagesAll();   // (back to front)
    NSUInteger n = stages.count;
    if (!n) return;
    NSString *front = [DMActiveApp() bundleIdentifier];
    if (!front.length || !DMHasWindowFor(front)) front = nil;   // (a full-screen app or Home in front: the windows front to back)
    MSBDWinCardPicWindow *w = calloc(n, sizeof *w); NSUInteger *order = calloc(n, sizeof *order);
    if (!w || !order) { free(w); free(order); return; }
    for (NSUInteger i = 0; i < n; i++) {
        UIView *st = stages[i]; NSString *b = DMStageBundle(st);
        NSArray *at = objc_getAssociatedObject(st, kWinCardPicAtKey);
        w[i].hasApp = b.length > 0;
        w[i].showing = !st.hidden && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kMSWAwayKey) boolValue];
        w[i].pictured = [objc_getAssociatedObject(st, kWinCardPicturedKey) boolValue];
        w[i].current = at.count == 2 && b.length && MSBDWinCardPictureCurrent([at[0] doubleValue], [gWinCardFrontAt[b] doubleValue], now, at[1], DMWinCardShape(st));
        w[i].front = front && [b isEqualToString:front];
    }
    NSUInteger k = MSBDWinCardPictureOrder(w, n, order);
    gWinCardPicQueue = [NSPointerArray weakObjectsPointerArray];
    for (NSUInteger j = 0; j < k; j++) [gWinCardPicQueue addPointer:(__bridge void *)stages[order[j]]];
    free(w); free(order);
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wincard] the App Switcher comes: %lu of %lu window(s) to picture, one per turn (in front: %@)", (unsigned long)k, (unsigned long)n, front ?: @"no window"]);
    if (k && !gWinCardPicStepping) { gWinCardPicStepping = YES; dispatch_async(dispatch_get_main_queue(), ^{ DMWinCardsPictureStep(); }); }
}
// Each 0.2 s tick (DMSyncWindowsForLibraryBody): a window whose app has no card gets SpringBoard's (once; again after 5 s at most twice if the card
// went while the window stayed), and the front window's card goes first once the front has held for 0.5 s. The switcher's list is read only when
// the windows changed, every 2 s anyway, or when the front window changed (0.46 ms a tick when it was read every time, M1 par08).
static void DMWinCardsTick(void) {
    if (DMSMEngine() || DMActiveEngine() == DMEngineNone || DMWinCardsOff()) return;
    DMWinCardBarsTick();
    NSArray<UIView *> *stages = DMAerialStagesAll();   // (every desktop's windows: a Stage Manager desktop's windows are cards too)
    static NSString *lastFront = nil, *picPending = nil; static CFTimeInterval frontSince = 0, lastScan = 0; static BOOL frontDone = NO, scanDue = YES;
    static NSArray *lastStages = nil;
    if (!stages.count) { lastFront = nil; picPending = nil; lastStages = nil; return; }
    CFTimeInterval now = CACurrentMediaTime();
    if (![stages isEqualToArray:lastStages ?: @[]]) { lastStages = [stages copy]; scanDue = YES; }   // (a window came or went: views compare by identity)
    if (now - lastScan > 2.0) scanDue = YES;
    // the window in front (read every tick: it is what the status bar shows anyway)
    SBApplication *app = DMActiveApp();
    NSString *front = [app bundleIdentifier];
    if (!front.length || !DMHasWindowFor(front)) front = nil;   // (a full-screen app in front: SpringBoard's own transition put it first)
    if (front && !DMSwitcherVisible()) {   // (in use, so its card's picture is no longer current: MSBDWinCardPictureCurrent; not under the App Switcher)
        if (!gWinCardFrontAt) gWinCardFrontAt = [NSMutableDictionary dictionary];
        gWinCardFrontAt[front] = @(now);
    }
    if (![front ?: @"" isEqualToString:lastFront ?: @""]) { if (lastFront.length) picPending = lastFront; lastFront = [front copy]; frontSince = now; frontDone = NO; }
    BOOL frontDue = front && !frontDone && now - frontSince >= 0.5;
    if (!scanDue && !frontDue && !(picPending.length && now - frontSince >= 1.0)) return;
    id sw = DMWinCardSwitcher();
    if (!sw) return;
    // (asked only while no switcher shows and no transaction runs, and only for an app that runs: an app quit from its card leaves a MilkyWay4
    //  window for a moment, until DMMilkyWayCloseDeadWindows closes it -- asked for then, it got a card again with no app behind it, M1 par04)
    BOOL calm = !DMSwitcherVisible() && !DMWinCardBusy() && !gMSWOpen && !gMSWClosing;   // (and not under our Mac Switcher: a picture taken while it closed cost 158 ms, M1 par09)
    NSArray *layouts = nil;
    NSArray<NSArray<NSString *> *> *cards = DMWinCardList(sw, &layouts);
    if (scanDue && calm) {
        scanDue = NO; lastScan = now;
        NSSet<NSString *> *running = DMLiveRunningBundleIDs();
        for (UIView *st in stages) {
            NSString *b = DMStageBundle(st);
            if (!b.length) { scanDue = YES; continue; }   // (not ready: the next tick)
            NSInteger asked = [objc_getAssociatedObject(st, kWinCardAskedKey) integerValue];
            double at = [objc_getAssociatedObject(st, kWinCardAskedAtKey) doubleValue];
            BOOL mayAsk = asked == 0 || (asked < 3 && now - at > 5.0);
            BOOL closing = [objc_getAssociatedObject(st, kStageClosingKey) boolValue];
            if (MSBDWinCardHasCard(b, cards) || !mayAsk || closing) continue;
            if ([MSBDSystemHiddenApps() containsObject:b]) continue;   // (D54: iPadOS keeps an app hidden with Face ID out of its App Switcher)
            if (![running containsObject:b]) { scanDue = YES; continue; }   // (still starting, or quit with its window still going: asked again)
            NSString *sid = DMWinCardSceneID(st, b);
            if (!MSBDWinCardShouldAsk(b, NO, closing, sid != nil, cards)) { scanDue = YES; continue; }   // (no scene yet: the next tick)
            DMWinCardAsk(sw, st, b, sid, asked ? @"its card went while the window stayed" : @"opened as a window");
            cards = DMWinCardList(sw, &layouts);   // (one card per app: a second window of the app is not asked again)
        }
    }
    // (the window that was in front: its card's picture is its look as it was left, as a full-screen app's is when it leaves the screen -- taken
    //  once SpringBoard is calm, not inside the App Switcher's closing animation: 33 ms there once, M1 par06; never for an app just quit)
    if (picPending.length && calm && now - frontSince >= 1.0) {   // (once the new front has held a second: no picture inside a window's own animation)
        NSString *was = picPending; picPending = nil;
        BOOL quit = [gPrewarmQuitSet containsObject:was] || DMAppJustExited(was);
        for (UIView *st in (quit ? @[] : stages)) if ([DMStageBundle(st) isEqualToString:was] && !st.hidden && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue] && MSBDWinCardHasCard(was, cards)) {
            if (DMWinCardPicture(st, was, @"its window left the front")) DMWinCardTaken(st);
            break;
        }
    }
    if (!frontDue) return;
    MSBDWinCardFront plan = MSBDWinCardFrontPlan(front, cards, !calm && DMSwitcherVisible(), !calm);
    if (plan == MSBDWinCardFrontWait) return;
    frontDone = YES;
    if (plan != MSBDWinCardFrontMove) return;
    id layout = nil;
    for (NSUInteger i = 0; i < cards.count && i < layouts.count; i++) if (cards[i].count == 1 && [cards[i].firstObject isEqualToString:front]) { layout = layouts[i]; break; }
    if (!layout) return;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(sw, NSSelectorFromString(@"_addAppLayoutToFront:"), layout); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wincard] %@: bringing its card first failed: %@", front, e.reason]); return; }
    DM_FEATURE_MARK("window-app-switcher-card-front");
    DMLog([NSString stringWithFormat:@"[wincard] %@'s window is in front: its App Switcher card goes first (as a full-screen app's does)", front]);
}

#if DEBUG
// wincards: the switcher's cards as SpringBoard has them (each layout's apps, scene ids, configuration, environment) and every window with its ask
// count -- read-only. wincard_<bundle>: ask SpringBoard for that window's card now. wincardinfo_<bundle>: the card's snapshots as SpringBoard
// would show them (the scene handle's most recent snapshots, the switcher's cache entries). wincardsnap_<bundle>: the window's scene pictured
// the way SpringBoard does it for a suspending app (-[FBScene createSnapshotWithContext:] + -capture, -[SBDeviceApplicationSceneHandle
// saveSuspendSnapshot:]) and the switcher's cache told (-reloadSnapshotForDisplayItem:).
static id DMWinCardItemFor(NSString *b, id *layoutOut) {
    id sw = DMSwitcherController();
    NSArray *layouts = nil; NSArray<NSArray<NSString *> *> *cards = DMWinCardList(sw, &layouts);
    for (NSUInteger i = 0; i < cards.count && i < layouts.count; i++) {
        if (![cards[i] containsObject:b]) continue;
        id items = DMCall(layouts[i], @"allItems");
        for (id it in ([items isKindOfClass:[NSArray class]] ? items : @[])) if ([DMSMItemBundle(it) isEqualToString:b]) { if (layoutOut) *layoutOut = layouts[i]; return it; }
    }
    return nil;
}
// (debug: the visible card of an app in iPadOS's App Switcher -- the main switcher's item container whose layout's first app it is -- or nil)
static UIView *DMWinCardContainerOf(NSString *b) {
    id sw = DMSwitcherController(), vc = nil;
    @try {
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        UIWindowScene *scene = MSBDMainWindowScene();
        id sc = scene && [sw respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(sw, forScene, scene) : sw;
        vc = [sc respondsToSelector:NSSelectorFromString(@"contentViewController")] ? DMCall(sc, @"contentViewController") : nil;
    } @catch (NSException *e) { vc = nil; }
    id vis = [vc respondsToSelector:NSSelectorFromString(@"visibleItemContainers")] ? DMCall(vc, @"visibleItemContainers") : nil;
    NSArray *conts = [vis isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)vis allValues] : ([vis isKindOfClass:[NSArray class]] ? vis : @[]);
    for (id c in conts) {
        if (![c isKindOfClass:[UIView class]] || ![c respondsToSelector:NSSelectorFromString(@"appLayout")]) continue;
        id items = DMCall(DMCall(c, @"appLayout"), @"allItems");
        if ([items isKindOfClass:[NSArray class]] && [items count] && [DMSMItemBundle([items firstObject]) isEqualToString:b]) return c;
    }
    return nil;
}
static void DMWinCardTreeLog(UIView *v, int depth, NSMutableString *s) {
    if (!v || depth > 14) return;
    CGAffineTransform t = v.transform;
    [s appendFormat:@"\n%*s%@ %p frame %@ bounds %@ hidden %d alpha %.2f clips %d%@", depth * 2, "", NSStringFromClass([v class]), v, NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), v.hidden, v.alpha, v.clipsToBounds,
        CGAffineTransformIsIdentity(t) ? @"" : [NSString stringWithFormat:@" transform %@", NSStringFromCGAffineTransform(t)]];
    if ([v isKindOfClass:[UIImageView class]]) { UIImage *im = ((UIImageView *)v).image; [s appendFormat:@" image %@", im ? NSStringFromCGSize(im.size) : @"none"]; }
    for (UIView *sub in v.subviews) DMWinCardTreeLog(sub, depth + 1, s);
}
static BOOL DMWinCardTrigger(NSString *cmd) {
    if ([cmd hasPrefix:@"wincardtree_"]) {   // wincardtree_<bundle>: that app's card in iPadOS's App Switcher, its view tree with frames (read-only)
        NSString *b = [cmd substringFromIndex:12];
        UIView *c = DMWinCardContainerOf(b);
        NSMutableString *s = [NSMutableString stringWithFormat:@"[wincard] tree of %@'s card: %@", b, c ? [NSString stringWithFormat:@"on screen %@", NSStringFromCGRect([c convertRect:c.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])] : @"no visible card"];
        DMWinCardTreeLog(c, 0, s);
        DMLog(s);
        return YES;
    }
    if ([cmd isEqualToString:@"wincards"]) {
        id sw = DMSwitcherController();
        NSArray *layouts = nil; DMWinCardList(sw, &layouts);
        NSMutableString *s = [NSMutableString stringWithFormat:@"[wincards] %lu card(s) in %@ (busy %d, switcher up %d)", (unsigned long)layouts.count, NSStringFromClass([sw class]), DMWinCardBusy(), DMSwitcherVisible()];
        NSUInteger i = 0;
        for (id l in layouts) {
            long long conf = [l respondsToSelector:NSSelectorFromString(@"configuration")] ? ((long long (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"configuration")) : -1;
            long long env = [l respondsToSelector:NSSelectorFromString(@"environment")] ? ((long long (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"environment")) : -1;
            [s appendFormat:@"\n  %lu %@ %p configuration %lld environment %lld:", (unsigned long)i++, NSStringFromClass([l class]), l, conf, env];
            for (id it in (DMCall(l, @"allItems") ?: @[])) {
                long long ty = [it respondsToSelector:NSSelectorFromString(@"type")] ? ((long long (*)(id, SEL))objc_msgSend)(it, NSSelectorFromString(@"type")) : -1;
                [s appendFormat:@" [%@ uid %@ type %lld]", DMSMItemBundle(it), DMSMItemUid(it), ty];
            }
        }
        for (UIView *st in DMAerialStagesAll()) {
            NSString *b = DMStageBundle(st);
            [s appendFormat:@"\n  window %@ %@ asked %ld scene %@ min %d hidden %d", NSStringFromClass([st class]), b, (long)[objc_getAssociatedObject(st, kWinCardAskedKey) integerValue], DMWinCardSceneID(st, b), DMStageMinimized(st), st.hidden];
        }
        DMLog(s);
        return YES;
    }
    if ([cmd hasPrefix:@"wincard_"]) {
        NSString *b = [cmd substringFromIndex:8];
        id sw = DMWinCardSwitcher();
        UIView *st = nil; for (UIView *s2 in DMAerialStagesAll()) if ([DMStageBundle(s2) isEqualToString:b]) { st = s2; break; }
        NSString *sid = st ? DMWinCardSceneID(st, b) : nil;
        if (!sw || !st || !sid) { DMLog([NSString stringWithFormat:@"[wincard] wincard_%@: switcher %d window %d scene %@", b, sw != nil, st != nil, sid]); return YES; }
        DMWinCardAsk(sw, st, b, sid, @"debug trigger");
        return YES;
    }
    if ([cmd hasPrefix:@"wincardinfo_"] || [cmd hasPrefix:@"wincardsnap_"]) {
        BOOL snap = [cmd hasPrefix:@"wincardsnap_"];
        NSString *b = [cmd substringFromIndex:12];
        id layout = nil, item = DMWinCardItemFor(b, &layout);
        id sw = DMMainSwitcherController();   // (the scene handles: 15's view controller, 16+'s SBSwitcherController of the iPad's own screen)
        SEL hs = NSSelectorFromString(@"_deviceApplicationSceneHandleForDisplayItem:");
        id handle = item && [sw respondsToSelector:hs] ? ((id (*)(id, SEL, id))objc_msgSend)(sw, hs, item) : nil;
        id content = DMMainSwitcherContent();
        id cache = [content respondsToSelector:NSSelectorFromString(@"snapshotCache")] ? DMCall(content, @"snapshotCache") : nil;
        NSMutableString *s = [NSMutableString stringWithFormat:@"[wincard] %@ %@: item %@ handle %@ cache %@", snap ? @"snap" : @"info", b, item ? DMSMItemUid(item) : @"none", handle ? NSStringFromClass([handle class]) : @"none", cache ? NSStringFromClass([cache class]) : @"none"];
        SEL mr = NSSelectorFromString(@"mostRecentSceneSnapshotsForScale:launchingOrientation:");
        if ([handle respondsToSelector:mr]) {
            long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
            [s appendFormat:@"\n  screen orientation %ld", o];
            for (long oo = 1; oo <= 4; oo++) {   // (every orientation: a window's scene may have another one than the screen, 16.7.7's Aerial windows)
                id list = ((id (*)(id, SEL, double, long long))objc_msgSend)(handle, mr, [UIScreen mainScreen].scale, (long long)oo);
                [s appendFormat:@"\n  most recent snapshots (orientation %ld): %lu", oo, (unsigned long)([list respondsToSelector:@selector(count)] ? [list count] : 0)];
                for (id x in ([list isKindOfClass:[NSArray class]] ? list : @[])) {
                    NSMutableString *p = [NSMutableString string];
                    for (NSString *k in @[@"name", @"referenceSize", @"contentFrame", @"interfaceOrientation", @"imageOrientation", @"creationDate", @"expirationDate", @"contentType", @"fullScreen", @"imageScale", @"variantID"]) { id v = nil; @try { v = [x valueForKey:k]; } @catch (id e) { v = @"?"; } [p appendFormat:@" %@=%@", k, v]; }
                    [s appendFormat:@"\n    %@ %p%@", NSStringFromClass([x class]), x, p];
                }
            }
        }
        @try { id cached = [cache valueForKey:@"_cachedSnapshots"]; [s appendFormat:@"\n  cache: %@", [[[cached description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] substringToIndex:MIN((NSUInteger)1500, [[cached description] length])]]; } @catch (id e) {}
        if (snap) {
            id scene = DMSceneForBundle(b);
            id ctx = [scene respondsToSelector:NSSelectorFromString(@"snapshotContext")] ? DMCall(scene, @"snapshotContext") : nil;
            id shot = ctx && [scene respondsToSelector:NSSelectorFromString(@"createSnapshotWithContext:")] ? ((id (*)(id, SEL, id))objc_msgSend)(scene, NSSelectorFromString(@"createSnapshotWithContext:"), ctx) : nil;
            BOOL captured = shot && [shot respondsToSelector:NSSelectorFromString(@"capture")] ? ((BOOL (*)(id, SEL))objc_msgSend)(shot, NSSelectorFromString(@"capture")) : NO;
            CGRect cf = CGRectZero; @try { cf = [[ctx valueForKey:@"frame"] CGRectValue]; } @catch (id e) {}
            [s appendFormat:@"\n  picture: scene %@ context frame %@ snapshot %@ captured %d", scene ? @"yes" : @"no", NSStringFromCGRect(cf), shot ? NSStringFromClass([shot class]) : @"none", captured];
            if (captured && handle && [handle respondsToSelector:NSSelectorFromString(@"saveSuspendSnapshot:")]) {
                ((void (*)(id, SEL, id))objc_msgSend)(handle, NSSelectorFromString(@"saveSuspendSnapshot:"), shot);
                [s appendString:@" saved as the suspend snapshot"];
                if ([cache respondsToSelector:NSSelectorFromString(@"reloadSnapshotForDisplayItem:")]) { ((void (*)(id, SEL, id))objc_msgSend)(cache, NSSelectorFromString(@"reloadSnapshotForDisplayItem:"), item); [s appendString:@", cache told"]; }
            }
        }
        DMLog(s);
        return YES;
    }
    return NO;
}
#endif

// ==== RecentStrip.h (moved from statusbar/RecentStrip.h) =======================================================================================
// RecentStrip.h: the Recent Windows Strip (1.8.8.2 F29, reworked in 1.8.8.4), included by StatusBar.x after WindowCards.h. KT, 20 Nov: "We can
// make it a 1.8.8.2 feature, and it can be like on macos"; 24 Nov: "lets fix the side strip on os15", "Make it fully integrated with all parts of
// the os system". The windows of the desktop that are off it (minimized, sent to the strip, swapped out) wait at its side as small pictures, most
// recent first, as with Stage Manager on a Mac: a minimize flies into its slot; a tap or click on a card brings that window back out of its card
// and the window in front flies into the slot the card leaves (a swap); the Dock icon, Command-Tab, the App Switcher, Spotlight or a notification
// bring a waiting window back with no swap, out of its card too. Aerial, Zetsu and MilkyWay4 (their windows are our engine code's stages,
// DMAerialStages, one per app), on iPadOS 15 (common/RecentStripRule.h MSBDRecentStripOS: the pictures without SpringBoard waiting are read there
// only). Settings > Windows & Multitasking > Recent Windows Strip (recentStrip, off unless switched on since 1.8.8.2.1). The rules are
// common/RecentStripRule.h (Mac test tools/test-recentstrip.sh).
//  - The list is not kept by hand: it is this desktop's windows our minimize hid (kStageHiddenKey; MilkyWay4's kMinimizedKey), each with the time it
//    went in on the window itself (and in the windows' state file, so a respring keeps the order), plus a kept card for a waiting window whose app
//    iPadOS ended. A window found minimized with no time is seeded: older than any real one, in the stage order.
//  - The flights are our minimize's and our restore's own (StatusBar.x DMMinimizeAnimate, DMRestoreAnimate): DMMinimizedTransform asks the strip
//    first (DMRStripFlightRect), so every minimize and every way back, on every engine, goes through it.
//  - No timer and no poll of its own: DMRStripTick rides the 0.2 s window watcher (DMSyncWindowsForLibraryBody) and returns after a signature of
//    what it reads while nothing changed (nothing at rest); a minimize, a way back, a pick and a window drag lay the strip out at once (a window
//    dragged over the cards puts it aside in the same frame; dragged to its edge, it comes out with a slot open; let go there, the window goes in). The pointer comes from one hover recognizer on SpringBoard's system gestures window of the iPad (PointerRegion.h's
//    DMPtrHoverRecognizer: it only watches), there only while the strip has stepped aside with a trackpad or mouse attached.
//  - Still pictures, never a portal (a portal has the render server draw the window again in every frame): the render server's picture of the
//    window's layer at the card's size, from a background queue (MacSwitcher.h's lookups, queue and slot holder), taken right before a window goes
//    in, and 0.6 s after a window left the front (the windows behind in a burst keep that one). One layer per picture, its corners on that layer.
//  - Our window (the Mac Switcher's window class) just above the windows' level; only the cards take touches.
//  - A crash in this file or its rules turns the switch off (tools/crashmap-rules.txt, recentStrip).
#include "../common/RecentStripRule.h"
#include "../common/RestoreGuard.h"   // (another display's desktop after a start: its mark)
#import <UIKit/UIGestureRecognizerSubclass.h>

static BOOL gRStripPref = NO;   // Settings > Windows & Multitasking > Recent Windows Strip (recentStrip): off unless switched on (DMLoadPrefs; 1.8.8.2.1)
@class DMRStripCard;
static void DMRStripPick(DMRStripCard *card, BOOL shift, NSString *how);
static void DMRStripKeysTake(BOOL take);
static BOOL DMRStripHandleWanted(void);
static UIWindow *gRStripWindow;                                  // our window, made the first time the strip shows; hidden while it is
static UIView *gRStripRoot;                                      // its content, turned with the screen (DMRStripTurnIn only)
static UIView *gRStripSlide;                                     // the cards, the whole of gRStripRoot (each card slides in and out by itself: DMRStripShowAs)
static unsigned gRStripLayouts, gRStripTicks, gRStripWorkTicks, gRStripPicsTaken;   // (the debug trigger rstrip says them)
static NSArray<NSString *> *gRStripList;                         // the windows off this desktop, most recent first (an engine window's key: its app)
static NSArray<NSString *> *gRStripItems;                        // the cards shown now, in order: the first of the list, as many as fit
static NSDictionary<NSString *, UIView *> *gRStripStageOf;       // (the last look: key -> its window)
static BOOL gRStripAnyShown, gRStripCalmNow, gRStripFrontNow;    // (the last look: a window on screen; nothing over the windows; the windows in front)
static int gRStripFit;                                           // (the last layout: how many cards fit the desktop's height)
static BOOL gRStripHomeBand = NO;                                // the Home Screen keeps the strip's band free (DMRStripHomeBandStep): with every window minimized it shows there
static double gRStripHomeRoom = 0;                               // ... the band's width the Home Screen keeps now (0 none), on gRStripHomeRight's side
static BOOL gRStripHomeRight = NO;
static int gRStripWaiting = 0;                                   // ... the windows waiting in the strip at the last look (the band is kept only while there is one)
static unsigned gRStripBandHandOns = 0;                          // (how many times a band or its end was handed on: the debug trigger rstrip says it)
static BOOL gRStripActive = NO;                                  // YES while the strip has run or handed a band since its last reset
static NSMutableDictionary<NSString *, UIView *> *gRStripPics;   // key -> its window's picture (a view of a render server slot), card size
static NSMutableDictionary<NSString *, NSNumber *> *gRStripPicAt;    // key -> when it was taken
static NSMutableDictionary<NSString *, NSNumber *> *gRStripPicDue;   // key -> when its picture after leaving the front is due
static NSMutableSet<NSString *> *gRStripPicAsking;               // asked, the answer not here yet
static NSMutableDictionary<NSString *, DMRStripCard *> *gRStripCards;   // key -> its card
static NSMutableDictionary<NSString *, NSDictionary *> *gRStripGhosts;  // key -> {at, why, place}: a waiting window whose app iPadOS ended
static NSMutableDictionary<NSString *, NSDictionary *> *gRStripGone;    // key -> {at, why, place, since}: a waiting window that just went, decided soon
static NSDictionary<NSString *, NSDictionary *> *gRStripLastSeen;      // (the last look: the list's windows, {at, why, place})
static NSMutableDictionary<NSString *, NSValue *> *gRStripLeaving;      // key -> its card's place on the screen: a picked window on its way out of it
static NSMutableDictionary<NSString *, NSNumber *> *gRStripLeavingAt;
static NSMutableDictionary<NSString *, NSDictionary *> *gRStripRelaunch;   // key -> {due, place}: its app opens again at its place (MilkyWay4's grey window closed first)
static MSBDRStripShow gRStripShown = MSBDRStripHidden;
static int gRStripReveal = 0;                                    // MSBDRStripReveal: none, the pointer at the edge, the Window menu, the handle, a flight
static CFTimeInterval gRStripTouchedAt = 0, gRStripPointerOutAt = 0, gRStripLastPickAt = -100;
static BOOL gRStripMayRevealNow = NO;                            // (the last look: the strip stepped aside with something to show)
static MSBDRRect gRStripBand, gRStripSpan;
static BOOL gRStripRight = NO;
static NSString *gRStripLayoutSig;
static NSString *gRStripFront = @"";                             // the app whose window was in front at the last look ("" none)
static NSString *gRStripBurstFront;                              // a burst (Minimize All, Home) under way: the window in front at its start
static BOOL gRStripBursting = NO;                                // ... between DMRStripBurstBeginForViews and DMRStripBurstEnd
static UIHoverGestureRecognizer *gRStripSysHover;
static __weak UIWindow *gRStripSysHoverWindow;
static UIView *gRStripHighlight;                                 // the band's soft highlight while a window drag is over the drop zone
static __weak UIView *gRStripDragWin;                            // the window being dragged by hand now (its title bar: every engine's, our own windows')
static CGRect gRStripDragFrom;                                   // ... its engine frame as the drag began: a window dropped into the strip comes back there
static MSBDRRect gRStripDragBand; static BOOL gRStripDragRight;  // ... the drop zone's band as the drag began
static CGSize gRStripDragScreen;                                 // ... for this shape of the screen (a turn during the drag: the new shape's band)
static BOOL gRStripDragCovers = NO;                              // ... it lay over the cards at its last move
static __weak UIGestureRecognizer *gRStripDragG;                 // ... its recognizer: the drag lives as long as this one tracks its touch (DMRStripDragLetGo)
static CFTimeInterval gRStripDragAt;                             // ... when it last moved
static BOOL gRStripDropTarget = NO;                              // a window drag is over the drop zone: out over the windows, a slot open at the top
static int gRStripGapAt = -1;                                    // the slot open among the cards (-1 none)
static __weak UIView *gRStripDropTakenWin; static CFTimeInterval gRStripDropTakenAt;   // (the last drop taken: the same drag's second end call skips its snap too)
@class DMRStripDrag;
static DMRStripDrag *gRStripCardDrag;                            // a card dragged out now (its proxy follows the touch)
static NSString *gRStripDraggingKey;                             // ... its window's key: out of the list's layout while it is dragged (the gap closes);
                                                                 //     its card stays (DMRStripCardGoes) and the strip counts it (DMRStripDragHolds)
static id gRStripFocusLock;                                      // the keyboard's focus held while Window > Show Recent Windows brought the strip out
static NSDictionary<NSString *, NSArray<DMNativeWindow *> *> *gRStripGroups;   // our own windows in it: their app's card -> its windows, most recent first
static UIView *gRStripHandle, *gRStripHandleTouch;               // the finger's handle at the edge while the strip has stepped aside (no trackpad or mouse)
static int gRStripKeySel = -1;                                   // ... the card the keys selected (-1 none)
// On a window (an engine's stage, Zetsu's window, MilkyWay4's window):
static const void *kRStripAtKey = &kRStripAtKey;           // NSNumber: when it went into the strip (seconds since 2001, so a respring keeps it)
static const void *kRStripWhyKey = &kRStripWhyKey;         // NSNumber: why (MSBDRStripWhy)
static const void *kRStripPendingKey = &kRStripPendingKey; // @[at, why]: a swap, a burst or a respring's restore sets it before the minimize, which takes it
static const void *kRStripDelayKey = &kRStripDelayKey;     // NSNumber: a burst's flight starts this much later (Minimize All, Home)
static const void *kRStripPlaceKey = &kRStripPlaceKey;     // NSValue: its engine frame as it went in (where a kept card's app opens again)
static const void *kRStripReturnKey = &kRStripReturnKey;   // NSValue: a window dropped into the strip goes back to this engine frame once hidden
static const void *kRStripGoingKey = &kRStripGoingKey;     // (one of our own windows on its way into the strip: its flight under way, it is hidden at the end)

static BOOL DMRStripOn(void) {
    if (!gRStripPref || gStockBar) return NO;
    DMEngine e = DMActiveEngine();
    if (e != DMEngineAerial && e != DMEngineZetsu && e != DMEngineMilkyWay) return NO;   // (Stage Manager and windowing off: DMEngineNone)
    static int os = -1;
    if (os < 0) os = MSBDRecentStripOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion) ? 1 : 0;
    return os && DMMSWAsyncPicturesOK();
}
static double DMRStripClock(void) { return CFAbsoluteTimeGetCurrent(); }
// The app of the window in front now ("" none): the engine's top window on screen, as the tick's own look has it.
static NSString *DMRStripFrontNow(void) {
    BOOL stageEngine = DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu;
    UIView *top = stageEngine ? DMTopStage() : DMTopWindow();
    NSString *b = top ? (stageEngine ? DMStageBundle(top) : [(AXWindowView *)top bundleIdentifier]) : nil;
    return [b isKindOfClass:[NSString class]] && b.length ? b : @"";
}
static BOOL DMRStripStageOnScreen(UIView *st) {
    return st && !st.hidden && st.alpha > 0.05 && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue];
}
static MSBDRRect DMRStripRectOf(CGRect r) { return (MSBDRRect){ r.origin.x, r.origin.y, r.size.width, r.size.height }; }
static CGRect DMRStripCGRect(MSBDRRect r) { return CGRectMake(r.x, r.y, r.w, r.h); }

// ---- which windows wait in it, and since when ----
// Our own windows (Finder, TextEdit, Activity Monitor, Display Settings: DMNativeWindow) wait in it too, one card per app (its key "native:<app>"),
// up to 3 pictures stacked and a count over 3 (KT's choice: a pick brings them all, the most recent in front). Their pictures by window ("nw:<window>").
static NSString *DMRStripNativeKey(DMNativeWindow *w) { return [@"native:" stringByAppendingString:w.appName.length ? w.appName : @"Window"]; }
static BOOL DMRStripIsNativeKey(NSString *k) { return [k hasPrefix:@"native:"]; }
static NSString *DMRStripNativePicKey(DMNativeWindow *w) { return w ? [NSString stringWithFormat:@"nw:%p", w] : @""; }
// One of our own windows minimized on another of the Mac Switcher's desktops: the Mac Switcher keeps a minimized one in Finder's list wherever it is
// (MacSwitcher.h, kMSWNativeDeskKey: the desktop it was on), so it waits in that desktop's strip only (a pick here showed it, and the Mac Switcher
// then took it away to its own desktop at once; review of 1.8.8.4). No desk noted, or one desktop: this one's.
static BOOL DMRStripNativeAway(DMNativeWindow *w) {
    if (!w || !DMMSWForMain() || !DMMSWMulti()) return NO;
    NSNumber *d = objc_getAssociatedObject(w, kMSWNativeDeskKey);
    return [d isKindOfClass:[NSNumber class]] && d.integerValue != DMMSWCurId();
}
static BOOL DMRStripHiddenByUs(UIView *st) {   // (our minimize hid it: Aerial's and Zetsu's kStageHiddenKey, MilkyWay4's kMinimizedKey, our own windows' minimize)
    if (!st) return NO;
    if ([st isKindOfClass:[DMNativeWindow class]]) return st.hidden && ((DMNativeWindow *)st).dm_wasMinimized;
    Class mw = objc_getClass("AXWindowView");
    if (mw && [st isKindOfClass:mw]) return DMWindowMinimized(st);
    return [objc_getAssociatedObject(st, kStageHiddenKey) boolValue];
}
static BOOL DMRStripBurstPending(UIView *st) { return objc_getAssociatedObject(st, kRStripDelayKey) && objc_getAssociatedObject(st, kRStripPendingKey); }
static BOOL DMRStripOffDesktop(UIView *st) {   // (in the strip: hid by us -- or a burst's window whose flight is still to come --, not on its way out, of this desktop)
    return st && MSBDRStripIsOff(DMRStripHiddenByUs(st) || DMRStripBurstPending(st), [objc_getAssociatedObject(st, kStageClosingKey) boolValue],
                                 [objc_getAssociatedObject(st, kStageGoingFullKey) boolValue], [objc_getAssociatedObject(st, kMSWAwayKey) boolValue]);
}
static BOOL DMRStripEntryOf(UIView *st, double *at, int *why) {
    NSNumber *t = st ? objc_getAssociatedObject(st, kRStripAtKey) : nil;
    if (![t isKindOfClass:[NSNumber class]]) return NO;
    if (at) *at = t.doubleValue;
    if (why) *why = [objc_getAssociatedObject(st, kRStripWhyKey) intValue];
    return YES;
}
static void DMRStripSetEntry(UIView *st, double at, int why) {
    if (!st) return;
    objc_setAssociatedObject(st, kRStripAtKey, @(at), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kRStripWhyKey, @(why), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DMRStripClearEntry(UIView *st) {
    if (!st) return;
    objc_setAssociatedObject(st, kRStripAtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kRStripWhyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kRStripPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kRStripDelayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kRStripPlaceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGRect DMRStripPlaceNow(UIView *st) {   // (its engine frame: where it comes back -- the place kept for a minimized one, else where it is)
    NSValue *intent = st ? objc_getAssociatedObject(st, kStageIntentKey) : nil;
    CGRect f = intent ? intent.CGRectValue : (st ? st.frame : CGRectNull);
    return CGRectIsNull(f) || f.size.width < 150.0 || f.size.height < 150.0 ? (st ? st.frame : CGRectNull) : f;
}
static NSValue *DMRStripPlaceOf(UIView *st) {
    NSValue *p = st ? objc_getAssociatedObject(st, kRStripPlaceKey) : nil;
    return p ?: [NSValue valueWithCGRect:DMRStripPlaceNow(st)];
}

// ---- the pictures ----
// v's picture at k of its size (its points times the screen's scale times k), handed to done on the main thread: a view of that size showing it,
// or nil. MacSwitcher.h DMMSWPictureAsync's request (read on 15.6.1) with the scale in its transform, so the server draws a card's size, not the
// window's. NO: nothing was asked.
static BOOL DMRStripPictureAsync(UIView *v, double k, void (^done)(UIView *pic, double ms)) {
    if (!v || !done || k <= 0.0 || !DMMSWAsyncPicturesOK()) return NO;
    CALayer *l = v.layer;
    id ctx = DMCall(l, @"context");
    if (!ctx) return NO;
    if ([l respondsToSelector:NSSelectorFromString(@"hasBeenCommitted")] && !((BOOL (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"hasBeenCommitted"))) return NO;
    uint32_t cid = ((uint32_t (*)(id, SEL))objc_msgSend)(ctx, NSSelectorFromString(@"contextId"));
    CGRect b = v.bounds;
    if (!cid || b.size.width < 1 || b.size.height < 1) return NO;
    double s = [UIScreen mainScreen].scale * k;
    CGSize px = CGSizeMake(ceil(b.size.width * s), ceil(b.size.height * s)), pt = CGSizeMake(b.size.width * k, b.size.height * k);
    CATransform3D t = CATransform3DConcat(CATransform3DMakeTranslation(-b.origin.x, -b.origin.y, 0), CATransform3DMakeScale(s, s, 1));
    id name = DMCall([UIScreen mainScreen], @"_name");
    NSMutableDictionary *opts = [NSMutableDictionary dictionary];
    opts[gMSWSnapKeyMode] = gMSWSnapModeLayer;
    if ([name isKindOfClass:[NSString class]]) opts[gMSWSnapKeyName] = name;
    opts[gMSWSnapKeyCtx] = @(cid);
    opts[gMSWSnapKeyLayer] = @((unsigned long long)(uintptr_t)(__bridge void *)l);
    opts[gMSWSnapKeyTransform] = [NSValue valueWithCATransform3D:t];
    if (gMSWSnapKeyReuse) opts[gMSWSnapKeyReuse] = @YES;
    if (gMSWSnapKeyIgnoreAX) opts[gMSWSnapKeyIgnoreAX] = @YES;
    CFTimeInterval t0 = CACurrentMediaTime();
    UIView *keep = v;   // (the layer stays alive until the server has drawn it)
    dispatch_async(DMMSWPicQueue(), ^{
        uint32_t slot = 0; BOOL ok = NO;
        @try { slot = ((uint32_t (*)(id, SEL, CGSize, BOOL))objc_msgSend)(ctx, NSSelectorFromString(@"createImageSlot:hasAlpha:"), px, YES); } @catch (id e) { slot = 0; }
        if (slot) { opts[gMSWSnapKeyDest] = @(slot); ok = gMSWSnapFn(MACH_PORT_NULL, opts); }
        dispatch_async(dispatch_get_main_queue(), ^{
            (void)keep;
            double ms = (CACurrentMediaTime() - t0) * 1000.0;
            DMMSWSlotHolder *h = nil;
            if (slot) { h = [DMMSWSlotHolder new]; h.context = ctx; h.slot = slot; }
            id contents = ok ? ((id (*)(id, SEL, unsigned int))objc_msgSend)(objc_getClass("CAContext"), NSSelectorFromString(@"objectForSlot:"), slot) : nil;
            if (!contents) { done(nil, ms); return; }   // (h goes: its slot is deleted)
            UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, pt.width, pt.height)];
            pic.userInteractionEnabled = NO;
            pic.layer.contents = contents;
            objc_setAssociatedObject(pic, kMSWSlotKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            done(pic, ms);
        });
    });
    return YES;
}
static void DMRStripCardRefresh(NSString *k);   // (below, with the cards)
// (1.9.4: a card shows no picture of an app locked or hidden with Face ID, only its icon: iPadOS asks before it shows the app. None is asked for, one
//  that comes late is not kept, and one of an app locked since goes before its card is drawn -- and from a card already there, DMRStripTick.)
static BOOL DMRStripPicAllowed(NSString *k) { return [k hasPrefix:@"nw:"] || MSBDAppPictureAllowed(DMSMKeyBundle(k) ?: k); }   // (nw: a window of ours)
static void DMRStripPicForget(NSString *k) { [gRStripPics removeObjectForKey:k]; [gRStripPicAt removeObjectForKey:k]; }
static void DMRStripPicture(UIView *stage, NSString *k, NSString *why) {
    if (!stage || !k.length || [gRStripPicAsking containsObject:k] || DMTestFlag("/tmp/msb-rstrip-nopics")) return;
    if (!DMRStripPicAllowed(k)) { DMRStripPicForget(k); return; }
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGRect bb = stage.bounds;
    double scale = MSBDRStripPicScale(bb.size.width, bb.size.height, MSBDRStripCardW(sc.width, sc.height), MSBDRStripCardH(sc.width, sc.height));
    if (scale <= 0.0) return;
    if (!gRStripPicAsking) gRStripPicAsking = [NSMutableSet set];
    [gRStripPicAsking addObject:k];
    NSString *k2 = [k copy], *why2 = [why copy];
    BOOL asked = DMRStripPictureAsync(stage, scale, ^(UIView *pic, double ms) {
        [gRStripPicAsking removeObject:k2];
        if (!pic) { static int told = 0; if (told++ < 3) DMLog([NSString stringWithFormat:@"[recentstrip] %@: no picture of its window (%@, %.1f ms)", k2, why2, ms]); return; }
        if (!DMRStripOn() || !DMRStripPicAllowed(k2)) return;
        if (!gRStripPics) gRStripPics = [NSMutableDictionary dictionary];
        if (!gRStripPicAt) gRStripPicAt = [NSMutableDictionary dictionary];
        UIView *old = gRStripPics[k2];
        gRStripPics[k2] = pic; gRStripPicAt[k2] = @(CACurrentMediaTime());
        gRStripPicsTaken++;
        DM_FEATURE_MARK("recent-strip-picture");
        if (ms > 30.0 || DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[recentstrip] %@: its window pictured (%@): %.1f ms, %.0f x %.0f pt", k2, why2, ms, pic.bounds.size.width, pic.bounds.size.height]);
        DMRStripCardRefresh(k2);   // (the card shows the new one before the old one's slot goes with it)
        (void)old;
    });
    if (!asked) [gRStripPicAsking removeObject:k];
}
// A card with no picture yet: its app's icon on a card tinted from the icon's own colour (one 1 x 1 render of the icon, kept per app), not grey.
// Our own apps' card icon: a symbol on a tile in its app's colour (they have no home screen icon to read here), one image per app.
static UIImage *DMRStripNativeIcon(NSString *app) {
    static NSMutableDictionary<NSString *, UIImage *> *icons;
    if (!icons) icons = [NSMutableDictionary dictionary];
    if (icons[app ?: @""]) return icons[app ?: @""];
    NSDictionary *look = @{ @"Finder": @[@"face.smiling.fill", [UIColor colorWithRed:0.16 green:0.52 blue:0.96 alpha:1]], @"TextEdit": @[@"doc.text.fill", [UIColor colorWithWhite:0.55 alpha:1]],
                            @"Activity Monitor": @[@"waveform.path.ecg", [UIColor colorWithWhite:0.18 alpha:1]], @"Display Settings": @[@"display", [UIColor colorWithRed:0.20 green:0.42 blue:0.90 alpha:1]] };
    NSArray *l = look[app ?: @""] ?: @[@"macwindow", [UIColor colorWithWhite:0.45 alpha:1]];
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(52, 52) format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [(UIColor *)l[1] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 2, 48, 48) cornerRadius:11] fill];
        UIImage *sym = [[UIImage systemImageNamed:l[0] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightSemibold]] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (sym) [sym drawInRect:CGRectMake(26 - sym.size.width / 2.0, 26 - sym.size.height / 2.0, sym.size.width, sym.size.height)];
    }];
    if (img) icons[app ?: @""] = img;
    return img;
}
static NSMutableDictionary<NSString *, UIColor *> *gDMRStripTints;   // (key -> its card's tint; emptied on a theme engine's refresh)
static UIColor *DMRStripIconTint(NSString *b, UIImage *icon) {
    if (!gDMRStripTints) gDMRStripTints = [NSMutableDictionary dictionary];
    UIColor *c = b.length ? gDMRStripTints[b] : nil;
    if (c) return c;
    c = [UIColor colorWithWhite:0.86 alpha:1.0];
    CGImageRef img = icon.CGImage;
    if (img) {
        unsigned char px[4] = { 0, 0, 0, 0 };
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = cs ? CGBitmapContextCreate(px, 1, 1, 8, 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast) : NULL;
        if (cs) CGColorSpaceRelease(cs);
        if (ctx) {
            CGContextSetInterpolationQuality(ctx, kCGInterpolationMedium);
            CGContextDrawImage(ctx, CGRectMake(0, 0, 1, 1), img);
            CGContextRelease(ctx);
            double a = px[3] / 255.0;
            if (a > 0.05) {   // (the icon's mean colour, lightened as an empty window's card would look)
                double r = MIN(1.0, px[0] / 255.0 / a), g = MIN(1.0, px[1] / 255.0 / a), bl = MIN(1.0, px[2] / 255.0 / a);
                c = [UIColor colorWithRed:0.55 + 0.45 * r green:0.55 + 0.45 * g blue:0.55 + 0.45 * bl alpha:1.0];
            }
        }
    }
    if (b.length) gDMRStripTints[b] = c;
    return c;
}

// ---- the cards ----
@interface DMRStripCard : UIView
@property (nonatomic, copy) NSString *key;          // the window it stands for (an engine window: its app)
@property (nonatomic, copy) NSString *bundle;       // its app
@property (nonatomic, strong) UIView *lift;         // what the hover, the press and the settle scale (the card's own transform is its slide in and out)
@property (nonatomic, strong) UIView *shadow;       // the picture's shadow, by a path (no offscreen pass)
@property (nonatomic, strong) UIView *pic;          // the picture: its own layer's contents, its corners on that layer (no sublayer under the mask)
@property (nonatomic, strong) UIImageView *icon;    // the app's icon over the picture's lower left corner
@property (nonatomic) CGRect picRect;               // the picture's place in the card
@property (nonatomic) MSBDRRect screenRect;         // ... and on the screen, as laid out (a flight's end, a restore's start)
@property (nonatomic) CFTimeInterval settledAt;     // no pick before this: a card that came in takes none until it has landed and settled
@property (nonatomic) BOOL landing;                 // a window flies into it: hidden until the flight lands
@property (nonatomic) BOOL going;                   // on its way out (its window back on the desktop)
@property (nonatomic) BOOL hovering, pressed;       // the pointer over it; a finger or a click down on it
@property (nonatomic) BOOL fingerDown;              // ... a finger's (it rises a little at the hold's time: its menu on release, a drag if it moves on)
@property (nonatomic, strong) NSArray<UIView *> *stack;   // a group's pictures behind the front one (our own windows, up to 2 more)
@property (nonatomic, strong) UILabel *badge;       // ... and its count over 3
@end
static void DMRStripLiftTo(DMRStripCard *c);
static void DMRStripCardMenu(DMRStripCard *c, NSString *how);
@implementation DMRStripCard
- (BOOL)accessibilityActivate { DMRStripPick(self, NO, @"VoiceOver's activate"); return YES; }   // (as a tap: a swap)
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    self.pressed = YES; self.fingerDown = touches.anyObject.type != UITouchTypeIndirectPointer && (event.buttonMask & UIEventButtonMaskSecondary) == 0;
    DMRStripLiftTo(self);
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [super touchesEnded:touches withEvent:event]; self.pressed = NO; self.fingerDown = NO; DMRStripLiftTo(self); }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [super touchesCancelled:touches withEvent:event]; self.pressed = NO; self.fingerDown = NO; DMRStripLiftTo(self); }
@end
// The card's lift (the rules' motion numbers, a spring, from where it is): pressed, 0.96; the pointer over it, 1.05 and 2 pt up with a 5 degree
// tilt toward the desktop and a larger shadow (as on a Mac); else flat. Reduce Motion: no tilt, no rise (the scale's fade). A finger down: 0.96 at
// once, then at the hold's time a small rise (ready: its menu on release, a drag if it moves on) -- one animation of the lift, from where it is,
// so the press and the rise never replace each other (review of 1.8.8.4: the press recogniser's delayed rise and the card's own press were two
// animations of the same transform, the later one taking the other's place, and the release jumped to the end of whichever was left).
static void DMRStripLiftTo(DMRStripCard *c) {
    if (!c || c.going || c.landing) return;
    BOOL up = c.hovering && !c.pressed, rm = MSBReduceMotion();
    CATransform3D t = CATransform3DIdentity;
    if (c.pressed) t = CATransform3DMakeScale(kMSBDRStripPressScale, kMSBDRStripPressScale, 1);
    else if (up) {
        t.m34 = -1.0 / 500.0;
        if (!rm) t = CATransform3DTranslate(t, 0, -kMSBDRStripHoverLift, 0);
        if (!rm) t = CATransform3DRotate(t, (gRStripRight ? 1.0 : -1.0) * kMSBDRStripHoverTilt * M_PI / 180.0, 0, 1, 0);   // (its inner edge back: it turns toward the desktop)
        t = CATransform3DScale(t, kMSBDRStripHoverScale, kMSBDRStripHoverScale, 1);
    }
    if (c.pressed && c.fingerDown && !rm) {
        CATransform3D ready = CATransform3DMakeScale(kMSBDRStripHoldScale, kMSBDRStripHoldScale, 1);
        double total = kMSBDRStripHold + kMSBDRStripHoldRise;
        [UIView animateKeyframesWithDuration:total delay:0 options:UIViewKeyframeAnimationOptionBeginFromCurrentState | UIViewKeyframeAnimationOptionAllowUserInteraction animations:^{
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:kMSBDRStripPressIn / total animations:^{ c.lift.transform3D = t; }];
            [UIView addKeyframeWithRelativeStartTime:kMSBDRStripHold / total relativeDuration:kMSBDRStripHoldRise / total animations:^{ c.lift.transform3D = ready; }];
        } completion:nil];
    } else MSBAnimate(kMSBDRStripHoverTime, 0, kMSBDRStripHoverDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ c.lift.transform3D = t; }, nil);
    CALayer *sl = c.shadow.layer;
    CGFloat want = up ? kMSBDRStripHoverShadow : kMSBDRStripShadow;
    if (fabs(sl.shadowRadius - want) > 0.01) {   // (a layer property: its own animation, from where it is drawn now)
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"shadowRadius"];
        a.fromValue = @(sl.presentationLayer ? sl.presentationLayer.shadowRadius : sl.shadowRadius); a.toValue = @(want);
        a.duration = rm ? kMSBRMDuration : kMSBDRStripHoverTime; a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        sl.shadowRadius = want;
        [sl addAnimation:a forKey:@"shadowRadius"];
    }
}
static void DMRStripPick(DMRStripCard *card, BOOL shift, NSString *how);
static void DMRStripTouched(void) { gRStripTouchedAt = CACurrentMediaTime(); gRStripPointerOutAt = 0; }
// A card's press: one recognizer for a finger and a pointer, from the touch going down (the rules' MSBDRStripPressFor decides: a tap, the menu on a
// held finger's release, a drag after any hold), with the pointer's secondary click (two fingers on a trackpad) and the keyboard's Shift and
// Control read at the press.
@interface DMRStripPress : UIGestureRecognizer
@property (nonatomic) CGPoint down, last, prev;            // in the strip's content (the screen as it is turned)
@property (nonatomic) CFTimeInterval downAt, lastAt, prevAt;
@property (nonatomic) BOOL pointer, secondary;
@property (nonatomic) UIKeyModifierFlags mods;
@property (nonatomic, weak) UITouch *finger;               // (the one that has the card: a second one took it along and let it go, 693)
@end
@implementation DMRStripPress
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    if (self.state != UIGestureRecognizerStatePossible || touches.count != 1) { if (self.state == UIGestureRecognizerStatePossible) self.state = UIGestureRecognizerStateFailed; return; }
    UITouch *t = self.finger = touches.anyObject;
    self.pointer = t.type == UITouchTypeIndirectPointer;
    self.secondary = (event.buttonMask & UIEventButtonMaskSecondary) != 0;
    self.mods = self.modifierFlags;
    CGPoint p = [t locationInView:gRStripRoot];
    self.down = self.last = self.prev = p; self.downAt = self.lastAt = self.prevAt = t.timestamp;
    self.state = UIGestureRecognizerStateBegan;
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesMoved:touches withEvent:event];
    UITouch *t = self.finger;
    if (!t || ![touches containsObject:t] || self.state == UIGestureRecognizerStatePossible) return;
    self.prev = self.last; self.prevAt = self.lastAt;
    self.last = [t locationInView:gRStripRoot]; self.lastAt = t.timestamp;
    self.state = UIGestureRecognizerStateChanged;
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesEnded:touches withEvent:event];
    UITouch *t = self.finger;
    if (t && ![touches containsObject:t]) return;
    if (t) { self.prev = self.last; self.prevAt = self.lastAt; self.last = [t locationInView:gRStripRoot]; self.lastAt = t.timestamp; }
    self.state = self.state == UIGestureRecognizerStatePossible ? UIGestureRecognizerStateFailed : UIGestureRecognizerStateEnded;
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesCancelled:touches withEvent:event];
    if (self.finger && ![touches containsObject:self.finger]) return;
    self.state = self.state == UIGestureRecognizerStatePossible ? UIGestureRecognizerStateFailed : UIGestureRecognizerStateCancelled;
}
@end
// A card dragged out: its proxy (the card's picture, lifted) follows the touch, the grab point kept under it.
@interface DMRStripDrag : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) UIView *holder, *pic;        // the proxy: its shadow by a path, its picture rounded on its own layer
@property (nonatomic) double gx, gy, cw, ch, ww, wh;       // the grab point's share of the card; the card's picture's size; its window's
@end
@implementation DMRStripDrag
@end
@interface DMRStripTarget : NSObject
+ (instancetype)shared;
- (void)press:(DMRStripPress *)g;
- (void)handleTap:(UITapGestureRecognizer *)g;
- (void)handlePan:(UIPanGestureRecognizer *)g;
- (void)hover:(UIHoverGestureRecognizer *)g;
- (void)sysHover:(UIHoverGestureRecognizer *)g;
- (void)memoryWarning:(NSNotification *)n;
@end
static void DMRStripSysHoverSeen(UIHoverGestureRecognizer *g);
static void DMRStripMemoryWarning(void);
static void DMRStripPressed(DMRStripPress *g);
static void DMRStripHandleReveal(NSString *why);
@implementation DMRStripTarget
+ (instancetype)shared { static DMRStripTarget *t; static dispatch_once_t once; dispatch_once(&once, ^{ t = [DMRStripTarget new]; }); return t; }
- (void)press:(DMRStripPress *)g { DMRStripPressed(g); }
- (void)handleTap:(UITapGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateEnded) DMRStripHandleReveal(@"a tap on the handle"); }
- (void)handlePan:(UIPanGestureRecognizer *)g {   // (a swipe from the edge toward the desktop)
    if (g.state != UIGestureRecognizerStateChanged && g.state != UIGestureRecognizerStateEnded) return;
    CGFloat dx = [g translationInView:g.view.superview].x;
    if (gRStripRight ? dx < -12.0 : dx > 12.0) DMRStripHandleReveal(@"a swipe from the handle");
}
- (void)hover:(UIHoverGestureRecognizer *)g {   // (the card under the pointer lifts and turns a little toward the desktop, as on a Mac)
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    DMRStripCard *c = [g.view isKindOfClass:[DMRStripCard class]] ? (DMRStripCard *)g.view : nil;
    if (inside) DMRStripTouched();
    if (!c || c.hovering == inside) return;
    c.hovering = inside;
    DMRStripLiftTo(c);
}
- (void)sysHover:(UIHoverGestureRecognizer *)g { DMRStripSysHoverSeen(g); }
- (void)memoryWarning:(NSNotification *)n { DMRStripMemoryWarning(); }
@end
static void DMRStripTick(void);
static void DMRStripRevealEnd(NSString *why);
// A touch going down outside the cards and the handle while the Window menu or the handle brought the strip out: the reveal ends (as a click on the
// desktop on a Mac), on the next turn of the main queue -- never inside the hit test. The touch itself goes on to what is under. (The design's "a tap
// outside" end, missing until the review of 1.8.8.4: under VoiceOver or Switch Control, which never end a reveal by time, it stayed out over the
// windows until a pick or Escape.)
static void DMRStripTapOutside(void) {
    static BOOL queued = NO;
    if (queued || (gRStripReveal != MSBDRStripRevealMenu && gRStripReveal != MSBDRStripRevealHandle)) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        queued = NO;
        if (gRStripReveal != MSBDRStripRevealMenu && gRStripReveal != MSBDRStripRevealHandle) return;
        DMRStripRevealEnd(@"a tap outside");
        DMRStripTick();
    });
}
static UIView *DMRStripWindowHit(id self, SEL _cmd, CGPoint p, UIEvent *e) {   // (only a card takes a touch: between them it goes on to what is under)
    if (gRStripHandleTouch && !gRStripHandleTouch.hidden && gRStripHandleTouch.superview) {   // (stepped aside: the handle's small touch area alone)
        CGPoint q = [(UIView *)self convertPoint:p toView:gRStripHandleTouch];
        if ([gRStripHandleTouch pointInside:q withEvent:e]) return gRStripHandleTouch;
    }
    if (gRStripShown == MSBDRStripHidden || !gRStripRoot) return nil;
    for (DMRStripCard *c in gRStripCards.allValues) {
        if (c.hidden || c.alpha < 0.05 || !c.superview || c.going || c.landing) continue;
        CGPoint q = [(UIView *)self convertPoint:p toView:c];
        if ([c pointInside:q withEvent:e]) return c;
    }
    if (e && e.type == UIEventTypeTouches && gRStripReveal) DMRStripTapOutside();   // (a touch, not the pointer's hover or a scroll)
    return nil;
}
static UIWindow *DMRStripEnsureWindow(void) {
    if (gRStripWindow) return gRStripWindow;
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
        if (!base || ![base instancesRespondToSelector:initRole]) return nil;
        Class sub = objc_getClass("MSBRecentStripWindow");
        if (!sub) {
            sub = objc_allocateClassPair(base, "MSBRecentStripWindow", 0);
            if (!sub) return nil;
            class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMRStripWindowHit, "@@:{CGPoint=dd}@");
            objc_registerClassPair(sub);
        }
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarRecentStrip");
        DMSnapInvalidate();
        w.backgroundColor = [UIColor clearColor];
        w.hidden = YES;
        UIView *root = [[UIView alloc] initWithFrame:w.bounds];
        root.backgroundColor = [UIColor clearColor];
        [w addSubview:root];
        UIView *slide = [[UIView alloc] initWithFrame:root.bounds];
        slide.backgroundColor = [UIColor clearColor];
        [root addSubview:slide];
        UIView *hl = [[UIView alloc] initWithFrame:CGRectZero];   // (the band's highlight for a window drag over the drop zone, behind the cards)
        hl.userInteractionEnabled = NO; hl.alpha = 0.0; hl.layer.cornerRadius = 12.0;
        if (@available(iOS 13.0, *)) hl.layer.cornerCurve = kCACornerCurveContinuous;
        [slide addSubview:hl];
        UIView *handle = [[UIView alloc] initWithFrame:CGRectZero];   // (the finger's handle: a slim tab at the edge, its touch area a little larger)
        handle.userInteractionEnabled = NO; handle.hidden = YES; handle.alpha = 0.0;
        handle.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.55]; handle.layer.cornerRadius = kMSBDRStripHandleW / 2.0;
        handle.layer.shadowColor = [UIColor blackColor].CGColor; handle.layer.shadowOpacity = 0.25; handle.layer.shadowRadius = 2.0; handle.layer.shadowOffset = CGSizeZero;
        [root addSubview:handle];
        UIView *touch = [[UIView alloc] initWithFrame:CGRectZero];
        touch.backgroundColor = [UIColor clearColor]; touch.hidden = YES;
        touch.isAccessibilityElement = YES; touch.accessibilityLabel = @"Recent Windows Strip"; touch.accessibilityHint = @"Shows the recent windows"; touch.accessibilityTraits = UIAccessibilityTraitButton;
        [touch addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:[DMRStripTarget shared] action:@selector(handleTap:)]];
        [touch addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:[DMRStripTarget shared] action:@selector(handlePan:)]];
        [root addSubview:touch];
        gRStripWindow = w; gRStripRoot = root; gRStripSlide = slide; gRStripHighlight = hl; gRStripHandle = handle; gRStripHandleTouch = touch;
        DMLog([NSString stringWithFormat:@"[recentstrip] window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[recentstrip] window failed: %@", e]); gRStripWindow = nil; gRStripRoot = nil; gRStripSlide = nil; }
    return gRStripWindow;
}
// The content's bounds and turn: the screen as it is seen now (this window class turns with the screen on 15; the turn is read, as the Mac
// Switcher's DMMSWTurnIn reads it). The root's transform is the turn and nothing else: each card slides in and out by its own transform inside the
// slide (DMRStripShowAs), so the turn never undoes a step aside.
static void DMRStripCardDragReturn(NSString *why, BOOL gone);
static void DMRStripTurnIn(void) {
    UIWindow *l = gRStripWindow; UIView *root = gRStripRoot, *slide = gRStripSlide;
    if (!l || !root || !slide) return;
    UIScreen *on = [UIScreen mainScreen];
    CGSize screen = on.bounds.size, win = l.bounds.size;
    id<UICoordinateSpace> scr = on.coordinateSpace;
    CGPoint o = [l convertPoint:CGPointZero toCoordinateSpace:scr], x = [l convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    CGFloat angle = hypot(x.x - o.x, x.y - o.y) > 50.0 ? -round(atan2(x.y - o.y, x.x - o.x) / M_PI_2) * M_PI_2 : 0;
    BOOL turned = fabs(angle) > 0.01;
    CGRect want = CGRectMake(0, 0, turned ? screen.width : win.width, turned ? screen.height : win.height);
    if (CGRectEqualToRect(root.bounds, want) && CGAffineTransformEqualToTransform(root.transform, turned ? CGAffineTransformMakeRotation(angle) : CGAffineTransformIdentity)) return;
    root.transform = CGAffineTransformIdentity;
    root.bounds = want;
    root.center = CGPointMake(win.width / 2.0, win.height / 2.0);
    root.transform = turned ? CGAffineTransformMakeRotation(angle) : CGAffineTransformIdentity;
    slide.bounds = CGRectMake(0, 0, want.size.width, want.size.height);
    slide.center = CGPointMake(want.size.width / 2.0, want.size.height / 2.0);
    gRStripLayoutSig = nil;
    if (gRStripCardDrag) DMRStripCardDragReturn(@"the iPad turned", NO);   // (a turn cuts a card drag short: back to its slot in the new layout)
}
// A theme engine's refresh (SnowBoard's refreshComplete): the strip's app icons and tints are asked again; the cards stay where they are.
static void DMRStripThemeRefreshed(void) {
    for (DMRStripCard *c in gRStripCards.allValues) {
        if (!c.key.length || DMRStripIsNativeKey(c.key)) continue;
        UIImage *img = DMAppIcon(c.key);
        if (!img) continue;
        c.icon.image = img;
        c.pic.backgroundColor = DMRStripIconTint(c.key, img);
    }
}
static void DMRStripThemeWatch(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    static BOOL watching = NO;
    if (watching) return;
    watching = YES;
    notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), ^(int t) {
        if (gDMRStripTints) [gDMRStripTints removeAllObjects];
        DMRStripThemeRefreshed();
    });
}
static void DMRStripCloseCard(NSString *k);
static DMRStripCard *DMRStripCardFor(NSString *k) {
    DMRStripThemeWatch();
    if (!gRStripCards) gRStripCards = [NSMutableDictionary dictionary];
    DMRStripCard *c = gRStripCards[k];
    if (c) return c;
    c = [[DMRStripCard alloc] initWithFrame:CGRectZero];
    c.key = k; c.bundle = k;
    c.backgroundColor = [UIColor clearColor];
    c.exclusiveTouch = YES;   // (one card at a time: a second finger on another card is not taken)
    c.lift = [[UIView alloc] initWithFrame:CGRectZero];
    c.lift.userInteractionEnabled = NO;
    [c addSubview:c.lift];
    c.shadow = [[UIView alloc] initWithFrame:CGRectZero];
    c.shadow.userInteractionEnabled = NO;
    CALayer *sl = c.shadow.layer;
    sl.shadowColor = [UIColor blackColor].CGColor; sl.shadowOpacity = 0.32; sl.shadowRadius = kMSBDRStripShadow; sl.shadowOffset = CGSizeMake(0, 3);
    [c.lift addSubview:c.shadow];
    UIImage *img = DMRStripIsNativeKey(k) ? DMRStripNativeIcon([k substringFromIndex:7]) : DMAppIcon(k);
    if (DMRStripIsNativeKey(k)) {   // (a group's stack behind its front picture, and its count)
        NSMutableArray *st = [NSMutableArray array];
        for (int i = 0; i < kMSBDRStripStackMax - 1; i++) {
            UIView *b = [[UIView alloc] initWithFrame:CGRectZero];
            b.userInteractionEnabled = NO; b.hidden = YES;
            b.layer.cornerRadius = 7.0; b.layer.masksToBounds = YES; b.layer.contentsGravity = kCAGravityResize;
            b.backgroundColor = [UIColor colorWithWhite:0.80 alpha:1.0];
            [c.lift addSubview:b]; [st addObject:b];
        }
        c.stack = st;
        UILabel *n = [[UILabel alloc] initWithFrame:CGRectZero];
        n.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold]; n.textColor = [UIColor whiteColor]; n.textAlignment = NSTextAlignmentCenter;
        n.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55]; n.layer.cornerRadius = 9.0; n.layer.masksToBounds = YES; n.hidden = YES;
        c.badge = n;
    }
    c.pic = [[UIView alloc] initWithFrame:CGRectZero];
    c.pic.userInteractionEnabled = NO;
    CALayer *pl = c.pic.layer;
    pl.cornerRadius = 7.0; pl.masksToBounds = YES; pl.contentsGravity = kCAGravityResize;
    if (@available(iOS 13.0, *)) pl.cornerCurve = kCACornerCurveContinuous;
    c.pic.backgroundColor = DMRStripIconTint(k, img);   // (seen only while there is no picture: the layer's contents cover it)
    [c.lift addSubview:c.pic];
    c.icon = [[UIImageView alloc] initWithImage:img];
    c.icon.userInteractionEnabled = NO;
    c.icon.contentMode = UIViewContentModeScaleAspectFit;
    [c.lift addSubview:c.icon];
    if (c.badge) [c.lift addSubview:c.badge];
    DMRStripTarget *t = [DMRStripTarget shared];
    DMRStripPress *press = [[DMRStripPress alloc] initWithTarget:t action:@selector(press:)];
    press.cancelsTouchesInView = NO; press.delaysTouchesBegan = NO; press.delaysTouchesEnded = NO;
    [c addGestureRecognizer:press];
    [c addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:t action:@selector(hover:)]];
    // (a file, text or picture dragged from an app and held over the card: UIKit's own spring loading brings its window back with no swap, so the
    //  drag's source stays on the desktop, KT's choice; the drop then goes into the window itself)
    [c addInteraction:[[UISpringLoadedInteraction alloc] initWithActivationHandler:^(UISpringLoadedInteraction *i, id<UISpringLoadedInteractionContext> ctx) {
        DMRStripCard *x = [i.view isKindOfClass:[DMRStripCard class]] ? (DMRStripCard *)i.view : nil;
        if (x) { DM_FEATURE_MARK("recent-strip-spring-load"); DMRStripPick(x, YES, @"a drag held over it"); }
    }]];
    // (VoiceOver, Switch Control, Full Keyboard Access: a button, its window's name, and the card's menu's actions)
    NSString *name = DMRStripIsNativeKey(k) ? MSBDShownOwnApp([k substringFromIndex:7]) : (DMCall(DMProxyForBundle(k), @"localizedName") ?: k);
    c.isAccessibilityElement = YES;
    c.accessibilityLabel = [NSString stringWithFormat:@"%@ window, in the strip", name];
    c.accessibilityTraits = UIAccessibilityTraitButton;
    __weak DMRStripCard *wc = c;
    c.accessibilityCustomActions = @[
        [[UIAccessibilityCustomAction alloc] initWithName:@"Bring Back" actionHandler:^BOOL(UIAccessibilityCustomAction *a) { DMRStripCard *x = wc; if (x) DMRStripPick(x, YES, @"VoiceOver's Bring Back"); return x != nil; }],
        [[UIAccessibilityCustomAction alloc] initWithName:@"Close Window" actionHandler:^BOOL(UIAccessibilityCustomAction *a) { DMRStripCard *x = wc; if (x) DMRStripCloseCard(x.key); return x != nil; }] ];
    gRStripCards[k] = c;
    return c;
}
// A card's picture: the window's picture as its picture layer's contents (none yet: the tinted card with the icon).
static void DMRStripCardPicture(DMRStripCard *c) {
    NSArray<DMNativeWindow *> *members = DMRStripIsNativeKey(c.key) ? gRStripGroups[c.key] : nil;
    if (!members && gRStripPics[c.key] && !DMRStripPicAllowed(c.key)) DMRStripPicForget(c.key);
    UIView *p = gRStripPics[members ? DMRStripNativePicKey(members.firstObject) : c.key];
    id contents = p.layer.contents;
    if (c.pic.layer.contents != contents) c.pic.layer.contents = contents;
    if (!members) return;
    NSUInteger n = members.count;
    for (NSUInteger i = 0; i < c.stack.count; i++) {   // (the ones behind: lower and smaller, the rules' stack)
        UIView *b = c.stack[i];
        b.hidden = i + 1 >= (NSUInteger)MSBDRStripStackShown((int)n);
        if (b.hidden) continue;
        b.frame = DMRStripCGRect(MSBDRStripStackRect(DMRStripRectOf(c.picRect), (int)i + 1));
        b.layer.contents = gRStripPics[DMRStripNativePicKey(members[i + 1])].layer.contents;
        [c.lift insertSubview:b belowSubview:(i ? c.stack[i - 1] : c.pic)];
    }
    c.badge.hidden = !MSBDRStripStackBadge((int)n);
    if (!c.badge.hidden) {
        c.badge.text = [NSString stringWithFormat:@"%lu", (unsigned long)n];
        c.badge.frame = CGRectMake(CGRectGetMaxX(c.picRect) - 22.0, CGRectGetMinY(c.picRect) - 6.0, 26.0, 18.0);
    }
    c.accessibilityLabel = [NSString stringWithFormat:n == 1 ? @"%@, %lu window, in the strip" : @"%@, %lu windows, in the strip", MSBDShownOwnApp([c.key substringFromIndex:7]), (unsigned long)n];
}
static void DMRStripCardPlace(DMRStripCard *c, MSBDRRect r) {
    CGFloat icon = 26.0;
    CGRect pr = DMRStripCGRect(r);
    CGRect ir = CGRectMake(CGRectGetMinX(pr) - 6.0, CGRectGetMaxY(pr) - icon + 8.0, icon, icon);   // (the app's icon over the picture's lower left corner)
    CGRect all = CGRectUnion(pr, ir);
    c.bounds = CGRectMake(0, 0, all.size.width, all.size.height);   // (bounds and centre: right whatever its slide's transform is now)
    c.center = CGPointMake(CGRectGetMidX(all), CGRectGetMidY(all));
    c.screenRect = r;
    c.picRect = CGRectOffset(pr, -all.origin.x, -all.origin.y);
    c.lift.bounds = c.bounds; c.lift.center = CGPointMake(all.size.width / 2.0, all.size.height / 2.0);
    c.shadow.frame = c.picRect;
    c.shadow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:c.shadow.bounds cornerRadius:7.0].CGPath;
    c.pic.frame = c.picRect;
    c.icon.frame = CGRectOffset(ir, -all.origin.x, -all.origin.y);
    BOOL hc = UIAccessibilityDarkerSystemColorsEnabled();   // (Increase Contrast: a 1 pt outline, drawn by the picture's own layer)
    c.pic.layer.borderWidth = hc ? 1.0 : 0.0;
    if (hc) c.pic.layer.borderColor = [UIColor colorWithWhite:[UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? 1.0 : 0.0 alpha:0.45].CGColor;
    DMRStripCardPicture(c);
}
static void DMRStripCardRefresh(NSString *k) {   // (a picture came: its card shows it; one of our own windows': its app's card, in its stack)
    if ([k hasPrefix:@"nw:"]) { for (NSString *ck in gRStripGroups) { DMRStripCard *g = gRStripCards[ck]; if (g) DMRStripCardPicture(g); } return; }
    DMRStripCard *c = gRStripCards[k];
    if (c) DMRStripCardPicture(c);
}
static void DMRStripDropProtected(void) {   // (an app locked while its card shows a picture: the card keeps its icon)
    for (NSString *k in gRStripPics.allKeys) if (!DMRStripPicAllowed(k)) { DMRStripPicForget(k); DMRStripCardRefresh(k); }
}
// The strip's offset of a card while away: past its side's edge (Reduce Motion: a fade, with the tiny scale).
static CGAffineTransform DMRStripAway(void) {
    if (MSBReduceMotion()) return CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale);
    CGFloat d = gRStripBand.w + 24.0;
    return CGAffineTransformMakeTranslation(gRStripRight ? d : -d, 0);
}
// A card leaves (its window comes back, or it fell past the cap, or its window closed): into the window's flight (a short fade as the window
// grows out of it) or shrinking away; the others close the gap at the next layout. Not the card being dragged out: its view carries the press
// recogniser that drives the drag (DMRStripPress), and taken off the window UIKit cancels it at once -- the drag returned inside its own begin, so
// no card could ever be dragged out (1.8.8.4's first device pass, iPadOS 15.6.1, Aerial). It stays, hidden, out of the layout, until the drag ends: then the drag's
// end (DMRStripCardDragEnd, DMRStripCardDragReturn) lays the strip out again and it goes, or comes back to its slot.
static void DMRStripCardGoes(NSString *k, BOOL intoWindow) {
    DMRStripCard *c = gRStripCards[k];
    if (!c || (gRStripCardDrag && [k isEqualToString:gRStripDraggingKey ?: @""])) return;
    [gRStripCards removeObjectForKey:k];
    c.going = YES;
    if (!c.superview || c.alpha < 0.01 || gRStripShown == MSBDRStripHidden) { [c removeFromSuperview]; return; }
    MSBAnimate(intoWindow ? 0.15 : 0.18, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{
        c.alpha = 0.0;
        c.lift.transform = intoWindow ? CGAffineTransformMakeScale(1.08, 1.08) : CGAffineTransformMakeScale(0.8, 0.8);
    }, ^(BOOL f) { [c removeFromSuperview]; });
}
// A window flies into this card: hidden until it lands, then shown where it landed (its fade in with the flight's last part, from the flight's own
// delay), with a small settle (DMRStripLanded).
static void DMRStripCardLanding(DMRStripCard *c, double delay) {
    c.landing = YES;
    c.settledAt = CACurrentMediaTime() + delay + 0.36 + kMSBDRStripSettle;
    c.transform = CGAffineTransformIdentity;   // (it does not slide in with the others: the flight brings it)
    c.alpha = 0.0;
    c.lift.transform = CGAffineTransformMakeScale(kMSBDRStripSettleScale, kMSBDRStripSettleScale);
    MSBAnimate(0.16, delay + 0.20, 0, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ c.alpha = 1.0; }, nil);
}
// The cards for items, at the rules' places (sig: what they are laid out for; the same: nothing is done). New ones come in (scale and fade, 40 ms
// apart) unless a flight brings them; moved ones spring to their places; ones not in items any more go.
static void DMRStripLayoutCards(NSArray<NSString *> *items, NSDictionary<NSString *, UIView *> *stageOf, CGSize sc, MSBDRRect usable, BOOL animated) {
    int n = (int)MIN(items.count, (NSUInteger)kMSBDRStripMax);
    double aspect[kMSBDRStripMax]; MSBDRRect cards[kMSBDRStripMax];
    // (and the card a drag holds out of the layout, if any: when the drag ends the layout is done again and that card goes or comes back to its
    //  slot -- with the same cards left, the same signature would keep a held card, hidden, after its window came back)
    NSMutableString *sig = [NSMutableString stringWithFormat:@"%.0fx%.0f %.0f,%.0f,%.0f,%.0f %d gap %d held %@", sc.width, sc.height, usable.x, usable.y, usable.w, usable.h, gRStripRight, gRStripGapAt, gRStripCardDrag ? gRStripDraggingKey : @"-"];
    for (int i = 0; i < n; i++) {
        NSString *k = items[(NSUInteger)i];
        UIView *st = stageOf[k] ?: gRStripGroups[k].firstObject;
        NSValue *keptPlace = gRStripGhosts[k][@"place"] ?: gRStripGone[k][@"place"];
        CGRect place = st ? DMRStripPlaceOf(st).CGRectValue : (keptPlace ? keptPlace.CGRectValue : CGRectNull);
        if (st && DMActiveEngine() == DMEngineAerial && ![st isKindOfClass:[DMNativeWindow class]]) { CGRect w = DMSnapWindowOfFrame(st, place); if (!CGRectIsNull(w)) place = w; }   // (the window as drawn: Aerial 5's stage has margins)
        aspect[i] = place.size.height > 1.0 ? place.size.width / place.size.height : 0.0;
        [sig appendFormat:@" %@:%.2f:%lu", k, aspect[i], (unsigned long)gRStripGroups[k].count];   // (a group's count: its stack)
    }
    // (the same signature counts only while each of these cards is still in the strip: a window that came back took its card along, and with nothing
    //  laid out since -- it was the last one, or something lay over the windows -- its new card was never put in: invisible, its place kept free)
    BOOL allIn = YES;
    for (int i = 0; i < n && allIn; i++) allIn = gRStripCards[items[(NSUInteger)i]].superview == gRStripSlide;
    if (allIn && [sig isEqualToString:gRStripLayoutSig ?: @""]) return;
    gRStripLayoutSig = [sig copy];
    gRStripLayouts++;
    MSBDRRect gapRect = { 0, 0, 0, 0 };
    n = MSBDRStripLayoutGap(sc.width, sc.height, usable, gRStripRight, n, aspect, gRStripGapAt, &gRStripBand, cards, &gapRect);
    gRStripSpan = MSBDRStripCardsSpan(gRStripBand, cards, n);
    if (gRStripGapAt >= 0 && gapRect.h > 0) {   // (the open slot counts as the cards' part: a window over it covers it)
        double top = n ? MIN(gRStripSpan.y, gapRect.y - 8.0) : gapRect.y - 8.0, bottom = n ? MAX(MSBDRMaxY(gRStripSpan), MSBDRMaxY(gapRect) + 10.0) : MSBDRMaxY(gapRect) + 10.0;
        gRStripSpan = (MSBDRRect){ gRStripBand.x, top, gRStripBand.w, bottom - top };
    }
    NSMutableSet<NSString *> *keep = [NSMutableSet set];
    int fresh = 0;
    for (int i = 0; i < n; i++) {
        NSString *k = items[(NSUInteger)i];
        [keep addObject:k];
        DMRStripCard *c = DMRStripCardFor(k);
        MSBDRRect r = cards[i];
        BOOL isNew = c.superview != gRStripSlide;
        if (isNew) {
            [gRStripSlide addSubview:c];
            DMRStripCardPlace(c, r);
            c.transform = gRStripShown == MSBDRStripHidden ? DMRStripAway() : CGAffineTransformIdentity;
            if (c.landing) { c.alpha = 0.0; continue; }   // (its flight shows it)
            if (!animated || gRStripShown == MSBDRStripHidden) { c.alpha = 1.0; c.settledAt = 0; continue; }
            c.alpha = 0.0; c.lift.transform = CGAffineTransformMakeScale(0.85, 0.85);
            c.settledAt = CACurrentMediaTime() + fresh * kMSBDRStripInsertStep + kMSBDRStripSettle;
            MSBAnimate(kMSBDRStripMoveTime, fresh * kMSBDRStripInsertStep, kMSBDRStripInsertDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
                c.alpha = 1.0; c.lift.transform = CGAffineTransformIdentity;
            }, nil);
            fresh++;
            continue;
        }
        if (fabs(c.screenRect.x - r.x) < 0.5 && fabs(c.screenRect.y - r.y) < 0.5 && fabs(c.screenRect.w - r.w) < 0.5 && fabs(c.screenRect.h - r.h) < 0.5) continue;
        if (animated) MSBAnimate(kMSBDRStripMoveTime, 0, kMSBDRStripMoveDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMRStripCardPlace(c, r); }, nil);
        else DMRStripCardPlace(c, r);
    }
    for (NSString *k in [gRStripCards allKeys]) if (![keep containsObject:k]) DMRStripCardGoes(k, NO);
    gRStripItems = [items subarrayWithRange:NSMakeRange(0, (NSUInteger)n)];
    NSMutableArray *ax = [NSMutableArray array];   // (VoiceOver, Switch Control, Full Keyboard Access: the strip is a container of its cards, top to bottom)
    for (NSString *k in gRStripItems) if (gRStripCards[k]) [ax addObject:gRStripCards[k]];
    gRStripSlide.accessibilityElements = ax;
}

// ---- the list now, and the strip laid out for it ----
// This desktop's windows off it, by their entry times (a window with none is seeded), and the kept cards (and the ones being decided);
// stageOf: key -> its window; anyShown: a window of the engine is on screen.
static NSArray<NSString *> *DMRStripCollect(NSDictionary<NSString *, UIView *> **stageOfOut, BOOL *anyShownOut) {
    NSArray<UIView *> *stages = DMAerialStages();
    NSMutableArray<NSString *> *off = [NSMutableArray arrayWithCapacity:stages.count];
    NSMutableDictionary<NSString *, NSNumber *> *at = [NSMutableDictionary dictionaryWithCapacity:stages.count];
    NSMutableDictionary<NSString *, UIView *> *stageOf = [NSMutableDictionary dictionaryWithCapacity:stages.count];
    BOOL anyShown = NO; int seed = 0;
    for (UIView *st in [stages reverseObjectEnumerator]) {   // (from the front one back)
        NSString *k = DMStageBundle(st);
        if (!k.length || stageOf[k]) continue;
        stageOf[k] = st;
        if (DMRStripStageOnScreen(st)) anyShown = YES;
        if (!DMRStripOffDesktop(st) || gRStripLeaving[k] || [k isEqualToString:gRStripDraggingKey ?: @""]) continue;
        double t = 0; int why = 0;
        if (!DMRStripEntryOf(st, &t, &why)) {
            NSArray *p = objc_getAssociatedObject(st, kRStripPendingKey);   // (a burst's window: its time is set, its flight not here yet)
            if (p.count == 2) t = [p[0] doubleValue];
            else {   // (found minimized: before the switch went on, by a respring with no time saved; older than every real one, in the stage order)
                t = MSBDRStripEntryAt(MSBDRStripWhySeeded, DMRStripClock(), NAN, seed);
                DMRStripSetEntry(st, t, MSBDRStripWhySeeded);
            }
        }
        seed++;
        [off addObject:k]; at[k] = @(t);
    }
    // (our own windows of this desktop in it, or on their way in: one card per app, its time its most recent window's)
    NSMutableDictionary<NSString *, NSMutableArray<DMNativeWindow *> *> *groups = [NSMutableDictionary dictionary];
    for (DMNativeWindow *nw in gNativeWindows) {
        BOOL going = objc_getAssociatedObject(nw, kRStripGoingKey) != nil;
        if (!going && (!nw.hidden || !nw.dm_wasMinimized)) { if (!nw.hidden && nw.superview && nw.alpha > 0.05) anyShown = YES; continue; }
        if (DMRStripNativeAway(nw)) continue;   // (minimized on another of the Mac Switcher's desktops: that desktop's strip, as the engines' windows)
        double t = 0; int why = 0;
        if (!DMRStripEntryOf(nw, &t, &why)) { t = MSBDRStripEntryAt(MSBDRStripWhySeeded, DMRStripClock(), NAN, seed++); DMRStripSetEntry(nw, t, MSBDRStripWhySeeded); }
        NSString *k = DMRStripNativeKey(nw);
        if (gRStripLeaving[k]) continue;
        // (a card dragged out: out of the list as the engines' windows are, but its windows kept in its group -- its drop shows them, and with none
        //  found the drop took them for gone, the window never came out and the held card stayed hidden in its slot: review of the 1.8.8.4 fix round)
        if (!groups[k]) { groups[k] = [NSMutableArray array]; if (![k isEqualToString:gRStripDraggingKey ?: @""]) [off addObject:k]; }
        [groups[k] addObject:nw];
        if (!at[k] || at[k].doubleValue < t) at[k] = @(t);
    }
    for (NSString *k in groups) [groups[k] sortUsingComparator:^NSComparisonResult(DMNativeWindow *a, DMNativeWindow *b) { double x = 0, y = 0; DMRStripEntryOf(a, &x, NULL); DMRStripEntryOf(b, &y, NULL); return x > y ? NSOrderedAscending : (x < y ? NSOrderedDescending : NSOrderedSame); }];
    gRStripGroups = groups;
    for (NSDictionary<NSString *, NSDictionary *> *kept in @[gRStripGone ?: @{}, gRStripGhosts ?: @{}])
        for (NSString *k in kept) if (!stageOf[k] && !gRStripLeaving[k] && !at[k] && ![k isEqualToString:gRStripDraggingKey ?: @""]) { [off addObject:k]; at[k] = kept[k][@"at"] ?: @(kMSBDRStripSeedAt); }
    if (stageOfOut) *stageOfOut = stageOf;
    if (anyShownOut) *anyShownOut = anyShown;
    return MSBDRStripList(off, at);
}
// iPadOS's Today View on the Home Screen (slid in over page 1, or kept there: Home Screen & Dock > Keep on Home Screen) lies at the left, where the
// strip is with the Dock not at Left: the strip keeps off it, as off the App Library. SpringBoard's own answers, each asked only where it has
// one with a BOOL's type (the Home Screen's icon manager and its root folder view; a device row reads which ones 15.6.1 has).
static BOOL DMRStripBoolGetter(Class c, SEL s) {   // (c has a BOOL getter s)
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && (t[0] == 'B' || t[0] == 'c') && !strcmp(t + 1, "16@0:8");
}
static BOOL DMRStripTodayShown(void) {   // (each class's getters looked up once: nothing allocated or looked up again at rest)
    static Class mc = Nil, rc = Nil; static BOOL mok[2], rok[2]; static SEL ms[2], rs[2];
    if (!ms[0]) { ms[0] = NSSelectorFromString(@"isOverlayTodayViewVisible"); ms[1] = NSSelectorFromString(@"isTodayOverlayPresented");
                  rs[0] = NSSelectorFromString(@"isSidebarEffectivelyVisible"); rs[1] = NSSelectorFromString(@"isSidebarVisible"); }
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    if (mgr && object_getClass(mgr) != mc) { mc = object_getClass(mgr); for (int i = 0; i < 2; i++) mok[i] = DMRStripBoolGetter(mc, ms[i]); }
    for (int i = 0; mgr && i < 2; i++) if (mok[i] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, ms[i])) return YES;
    id rfv = mgr ? DMCall(DMCall(mgr, @"rootFolderController"), @"rootFolderView") : nil;
    if (rfv && object_getClass(rfv) != rc) { rc = object_getClass(rfv); for (int i = 0; i < 2; i++) rok[i] = DMRStripBoolGetter(rc, rs[i]); }
    for (int i = 0; rfv && i < 2; i++) if (rok[i] && ((BOOL (*)(id, SEL))objc_msgSend)(rfv, rs[i])) return YES;
    return NO;
}
// Edit Home Screen (jiggle mode) on: SpringBoard's icon manager asked as Desktop.h's DMDesktopEditing asks it -- the strip's own copy, so a crash in
// it is the strip's (the crash map: recentStrip), never the desktop icons'.
static BOOL DMRStripHomeEditing(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    return [im respondsToSelector:@selector(isEditing)] && ((BOOL (*)(id, SEL))objc_msgSend)(im, @selector(isEditing));
}
// Nothing of the system's or ours over the windows (the window cards' and the menus' readings).
static BOOL DMRStripCalm(void) {
    if (!DMScreenOnAndUnlocked() || DMSwitcherVisible() || gMSWOpen || gMSWClosing || !DMMSWSessionIdle()) return NO;
    if (gWindowsHiddenForLibrary || gHomeMenuOpen || gDockMenuOpen || gSoftKeyboardH >= 100.0) return NO;
    if (DMActiveEngine() == DMEngineZetsu && gZetsuHiddenForSwitcherFlag) return NO;
    if (DMActiveEngine() == DMEngineMilkyWay && gMilkyWayHiddenForSwitcher) return NO;
    if (MSBDGuidedAccessActive() || DMLibraryVisible() || DMSpotlightShown() || DMCoverSheetShown()) return NO;
    if (DMRStripHomeEditing()) return NO;   // (Edit Home Screen, jiggle mode: the icons dragged to the edge are not under the cards; the band stays, review of 1.8.8.4)
    if (MSBDRStripTodayKeepsOff(!gRStripRight && DMRStripTodayShown(), gRStripRight)) return NO;   // (the Today View at its side: the strip keeps off its widgets)
    return YES;
}
static void DMRStripWatchMemory(void) {   // (once: a memory warning lets go of the pictures no card shows, DMRStripMemoryWarning)
    static BOOL on = NO;
    if (on) return;
    on = YES;
    [[NSNotificationCenter defaultCenter] addObserver:[DMRStripTarget shared] selector:@selector(memoryWarning:) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
}
// A card dragged out holds the strip while its drag lives: it counts as one of the strip's (out of the list and its layout: the gap closes), so
// the last card dragged out does not leave the strip with nothing to show -- stepping aside cuts a card drag short (DMRStripShowAs).
static BOOL DMRStripDragHolds(void) { return gRStripCardDrag != nil; }
// The list read again and the cards laid out for it (YES: laid out; NO: nothing to show, or the strip cannot show now: the cards stay as they were).
static void DMRStripHomeBandStep(void);
static BOOL DMRStripRelayout(BOOL animated) {
    NSDictionary<NSString *, UIView *> *stageOf = nil; BOOL anyShown = NO;
    gRStripList = DMRStripCollect(&stageOf, &anyShown);
    gRStripStageOf = stageOf; gRStripAnyShown = anyShown;
    gRStripWaiting = (int)gRStripList.count + (DMRStripDragHolds() ? 1 : 0);   // (a card dragged out is out of the list and still the strip's)
    DMRStripHomeBandStep();   // (the Home Screen's band follows the list at once, where it changes: the first window in, the last one out)
    gRStripCalmNow = (gRStripList.count || gRStripDropTarget || DMRStripDragHolds()) && DMRStripCalm();   // (nothing in it, no window dragged to it and no card dragged out: nothing more is read)
    gRStripFrontNow = gRStripCalmNow && DMDesiredWindowLevel() > 10.0;   // (above the apps: not behind a full-screen app, as DMWindowsInFront)
    if (!gRStripCalmNow || !gRStripFrontNow) {
        if (!gRStripList.count && gRStripCards.count) { for (NSString *k in [gRStripCards allKeys]) DMRStripCardGoes(k, NO); gRStripItems = @[]; gRStripLayoutSig = nil; }
        return NO;
    }
    CGSize sc = [UIScreen mainScreen].bounds.size;
    // (the desktop below the menu bar and above the Dock: read again for a new screen shape, a Dock change, or once a second)
    static CGRect u; static CGSize uFor; static unsigned uDock = ~0u, uPlace = ~0u; static CFTimeInterval uAt = -10;
    CFTimeInterval now = CACurrentMediaTime();
    if (!CGSizeEqualToSize(uFor, sc) || uDock != gDMDockGen || uPlace != gDMDockPlaceGen || now - uAt > 1.0) { u = DMUsableArea(); uFor = sc; uDock = gDMDockGen; uPlace = gDMDockPlaceGen; uAt = now; }
    MSBDRRect usable = DMRStripRectOf(u);
    gRStripRight = MSBDRStripOnRight(DMDockSideNow(sc) == MSBDDockLeft);
    gRStripFit = MSBDRStripFit(sc.width, sc.height, usable);
    NSArray<NSString *> *items = MSBDRStripShown(gRStripList, (NSUInteger)gRStripFit);
    if ((!items.count && !gRStripDropTarget && !DMRStripDragHolds()) || !DMRStripEnsureWindow()) return NO;
    DMRStripTurnIn();
    DMRStripLayoutCards(items, stageOf, sc, usable, animated);
    DMRStripWatchMemory();
    return gRStripItems.count > 0 || gRStripDropTarget || DMRStripDragHolds();
}

// ---- the Home Screen's band ----
// While the strip has a card (the switch on, the strip able to run, a window waiting in it), every Home Screen page keeps the band free on the
// strip's side (KT 12 Dec, "Would it not be better for the icons to settle back when the strip doesn't show tho?": the first window in, the icons
// step aside; the last one out, they come back; before, the band was kept the whole time the switch was on, also with no card): each page's icon
// list is placed beside it by the Dock part's page frame hook (dock/Dock.x MSBDHomeStripRoom, through dlsym: two-sided with a side Dock's room, the
// layout's shape kept, Edit Home Screen's buttons off it too); with the Dock part not loaded, by our own same hook (never both). The desktop's files
// and sticky notes are shown beside it (Desktop.h -dm_area), their saved places untouched (SpringBoard's and a layout tweak's saved icon places are
// never written either: only the lists' frames move). The pages are placed again, with the strip's own spring, only when the strip fills or
// empties, the switch, the side or the band's width changes: never per card, never as the strip steps aside under a window (the rules'
// MSBDRStripBandStep). With the strip empty the step reads nothing (no band asked for, none handed on).
static IMP gRStripTwinListFrameOrig, gRStripTwinLayoutOrig;
static BOOL gRStripTwinHooked = NO, gRStripTwinAsking = NO;
static CGRect DMRStripTwinListFrame(id self, SEL _cmd, CGRect page, unsigned long long index) {   // (our own hook of the pages' list frames: the band alone)
    CGRect f = ((CGRect (*)(id, SEL, CGRect, unsigned long long))gRStripTwinListFrameOrig)(self, _cmd, page, index);
    if (!(gRStripHomeRoom > 0.0) || gRStripTwinAsking || ([(UIView *)self window] && [(UIView *)self window].screen != [UIScreen mainScreen])) return f;
    SEL at = NSSelectorFromString(@"iconListViewAtIndex:"), ins = NSSelectorFromString(@"layoutInsetsForOrientation:"), lo = NSSelectorFromString(@"layoutOrientation");
    if (![self respondsToSelector:at]) return f;
    gRStripTwinAsking = YES;   // (nothing below may come back here)
    UIView *list = ((id (*)(id, SEL, unsigned long long))objc_msgSend)(self, at, index);
    if (![list respondsToSelector:ins]) list = ((id (*)(id, SEL, unsigned long long))objc_msgSend)(self, at, 0);   // (a page not made yet: the first page's layout)
    Method m = [list isKindOfClass:[UIView class]] ? class_getInstanceMethod(object_getClass(list), ins) : NULL;
    BOOL known = m && !strcmp(method_getTypeEncoding(m) ?: "", "{UIEdgeInsets=dddd}24@0:8q16");
    UIEdgeInsets i = UIEdgeInsetsZero;
    if (known) {
        long long o = [list respondsToSelector:lo] ? ((long long (*)(id, SEL))objc_msgSend)(list, lo) : 1;
        i = ((UIEdgeInsets (*)(id, SEL, long long))objc_msgSend)(list, ins, o >= 1 && o <= 4 ? o : 1);
    }
    gRStripTwinAsking = NO;
    if (!known) return f;
    double fl = 0, fr = 0;
    MSBDDockSideHomeFree(i.left, i.right, [(UIView *)self effectiveUserInterfaceLayoutDirection] == UIUserInterfaceLayoutDirectionRightToLeft, &fl, &fr);
    return MSBDHomeListFrameTwoSided(f, MSBDDockBottom, 0.0, gRStripHomeRight, gRStripHomeRoom, fl, fr);
}
// (... and Edit Home Screen's buttons off the band, from SpringBoard's own frame each time: the frame it last had from SpringBoard is kept, as the
//  Dock part's DMDockSideHomeEditButtons keeps it, so with the band gone a button is given back its own place -- a layout of SpringBoard's that
//  leaves the button alone had kept it the band's width over, review of 1.8.8.4 -- and a layout that leaves it alone never moves it twice)
static const void *kRStripTwinButtonBase = &kRStripTwinButtonBase, *kRStripTwinButtonSet = &kRStripTwinButtonSet;
static void DMRStripTwinLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gRStripTwinLayoutOrig)(self, _cmd);
    UIView *rfv = self; CGSize b = rfv.bounds.size;
    BOOL band = gRStripHomeRoom > 0.0;
    for (NSString *k in @[@"widgetButton", @"doneButton"]) {
        UIView *v = DMCall(rfv, k);
        if (![v isKindOfClass:[UIView class]] || v.superview != rfv) continue;
        NSValue *set = objc_getAssociatedObject(v, kRStripTwinButtonSet), *base = objc_getAssociatedObject(v, kRStripTwinButtonBase);
        if (!band && !set) continue;   // (never moved by us: nothing to give back)
        CGRect apple = set && base && CGRectEqualToRect(v.frame, set.CGRectValue) ? base.CGRectValue : v.frame;   // (moved by us and left so: SpringBoard's is the kept one)
        CGRect f = apple;
        if (band && !gRStripHomeRight && CGRectGetMinX(f) < gRStripHomeRoom) f.origin.x += gRStripHomeRoom;
        else if (band && gRStripHomeRight && CGRectGetMaxX(f) > b.width - gRStripHomeRoom) f.origin.x -= gRStripHomeRoom;
        if (CGRectEqualToRect(f, v.frame)) continue;
        objc_setAssociatedObject(v, kRStripTwinButtonBase, [NSValue valueWithCGRect:apple], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kRStripTwinButtonSet, [NSValue valueWithCGRect:f], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.frame = f;
    }
}
static BOOL DMRStripTwinHook(void) {
    if (gRStripTwinHooked) return YES;
    static BOOL tried = NO;
    if (tried) return NO;
    tried = YES;
    Class rv = objc_getClass("SBRootFolderView");
    SEL lfs = NSSelectorFromString(@"_iconListFrameForPageRect:atIndex:"), lays = NSSelectorFromString(@"_layoutSubviews");
    Method lf = rv ? class_getInstanceMethod(rv, lfs) : NULL, lay = rv ? class_getInstanceMethod(rv, lays) : NULL;
    if (!lf || strcmp(method_getTypeEncoding(lf) ?: "", "{CGRect={CGPoint=dd}{CGSize=dd}}56@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16Q48")) {
        DMLog(@"[recentstrip] the Home Screen's page frames are not as expected here: its icons stay where they are (the strip steps aside on the Home Screen)");
        return NO;
    }
    MSHookMessageEx(rv, lfs, (IMP)DMRStripTwinListFrame, &gRStripTwinListFrameOrig);
    if (lay && !strcmp(method_getTypeEncoding(lay) ?: "", "v16@0:8")) MSHookMessageEx(rv, lays, (IMP)DMRStripTwinLayout, &gRStripTwinLayoutOrig);
    gRStripTwinHooked = YES;
    DM_FEATURE_MARK("recent-strip-home-twin");
    DMLog(@"[recentstrip] the Dock part is not loaded: the Home Screen's band by our own page frame hook");
    return YES;
}
// Our own hook's pages placed again for a band that came or went (SpringBoard's own pass for them, as the Dock part's DMDockSideHomeRelayout: the
// desktop's files and notes, marked to be placed again, are laid out in the same pass): on the next turn of the main queue, never inside a
// flight's or a layout's own pass (a minimize asks the strip from its flight's set-up), once for any number of changes in one turn (a swap's
// picked window out and the front one in: no move at all), with the strip's own spring (its cards making room; the Dock part's pages take the same
// numbers, DockSide.h kMSBDHomeBandMoveTime / Damp; Reduce Motion: its short ease).
static void DMRStripTwinRelayout(void) {
    static BOOL pending = NO;
    if (pending) return;
    pending = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        pending = NO;
        UIView *rfv = DMCall(DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"rootFolderController"), @"rootFolderView");
        SEL upd = NSSelectorFromString(@"_updateIconListFrames");
        Method m = [rfv isKindOfClass:[UIView class]] ? class_getInstanceMethod(object_getClass(rfv), upd) : NULL;
        if (!m || strcmp(method_getTypeEncoding(m) ?: "", "v16@0:8")) return;
        MSBAnimate(kMSBDRStripMoveTime, 0, kMSBDRStripMoveDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            ((void (*)(id, SEL))objc_msgSend)(rfv, upd);
            [rfv setNeedsLayout]; [rfv layoutIfNeeded];
        }, nil);
    });
}
// Asked as the list is read (DMRStripRelayout: a minimize, a way back, a pick, a drag, the tick's look) and each tick (a few numbers: a band that
// waits for the Dock part, a turn, a new side): the band's width and side as the strip's cards, the switch, the screen and the Dock say now; a
// change is handed on once. Nothing is read while no band is wanted and none was handed on (an empty strip, the switch off).
__attribute__((noinline)) static void DMRStripHomeBandStep(void) {
    BOOL on = DMRStripOn();
    static double handed = 0.0; static BOOL handedRight = NO;   // (what was handed on last, kept or not: asked once per change; 0: no band)
    if (MSBDRStripBandIdle(MSBDRStripBandWanted(on, gRStripWaiting), handed)) return;   // (nothing waiting in it, or off, and no band handed on: nothing read or handed)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    BOOL right = MSBDRStripOnRight(DMDockSideNow(sc) == MSBDDockLeft);
    double room = MSBDRStripBandStep(on, gRStripWaiting, sc.width, sc.height, right, handed, handedRight);
    if (room < 0.0) return;   // (as handed on last)
    static BOOL endNow = NO, endAsked = NO;   // (the band's end is decided on the next turn of the main queue: a swap takes the picked window out of the
    if (!(room > 0.0) && !endNow) {          //  list and puts the front one in within one turn, so the icons never move for it; its coming is at once)
        if (!endAsked) { endAsked = YES; dispatch_async(dispatch_get_main_queue(), ^{ endAsked = NO; endNow = YES; DMRStripHomeBandStep(); endNow = NO; }); }
        return;
    }
    static int (*dockRoom)(double, int) = NULL; static int asked = 0;
    if (!dockRoom && asked < 40) { asked++; dockRoom = (int (*)(double, int))dlsym(RTLD_DEFAULT, "MSBDHomeStripRoom"); }   // (the Dock part: loaded after us at a start)
    if (!dockRoom && room > 0.0 && asked < 40 && !gRStripTwinHooked) return;   // (the Dock part may still come: asked again at the next tick, 8 s at most)
    BOOL kept = NO;
    if (dockRoom) kept = dockRoom(room, right) != 0;
    else if (room > 0.0 ? DMRStripTwinHook() : gRStripTwinHooked) { gRStripHomeRoom = room; gRStripHomeRight = right; DMRStripTwinRelayout(); kept = room > 0.0; }
    gRStripHomeRoom = room; gRStripHomeRight = right; handed = room; handedRight = right;
    gRStripHomeBand = kept && room > 0.0;
    gRStripBandHandOns++;
    if (gRStripHomeBand) { gRStripActive = YES; DM_FEATURE_MARK("recent-strip-home-band"); }
    DMLog([NSString stringWithFormat:@"[recentstrip] the Home Screen %@ (%@; %d waiting)", gRStripHomeBand ? [NSString stringWithFormat:@"keeps a band of %.0f pt free at its %@", room, right ? @"right" : @"left"] : @"keeps no band",
           dockRoom ? @"the Dock part's page frames" : gRStripTwinHooked ? @"our own page frames" : @"no page frames to place", gRStripWaiting]);
    if (gDesktop) [gDesktop dm_placeAgain];   // (the desktop's files and notes beside it, or back: in the pages' pass)
}
// The desktop's free area beside the band (Desktop.h -dm_area; the band on the screen, the desktop's view being the screen's): as it is with none.
// Its side from the screen as it is now, as the pages take theirs from their own shape (a turn with the Dock at Left places the files once; the
// side of the band's last step was the old shape's for one pass, review of 1.8.8.4).
__attribute__((noinline)) static CGRect DMRStripHomeAreaBeside(CGRect area) {
    if (!gRStripHomeBand || !(gRStripHomeRoom > 0.0) || CGRectIsNull(area)) return area;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    BOOL right = MSBDRStripOnRight(DMDockSideNow(sc) == MSBDDockLeft);
    MSBDRRect band = { right ? sc.width - gRStripHomeRoom : 0.0, 0.0, gRStripHomeRoom, sc.height };
    return DMRStripCGRect(MSBDRStripAreaBeside(DMRStripRectOf(area), band, right));
}
__attribute__((noinline)) static BOOL DMRStripHomeBandOn(void) { return gRStripHomeBand && gRStripHomeRoom > 0.0; }

// ---- showing and stepping aside ----
static void DMRStripSysHoverUpdate(BOOL want);
static void DMRStripCardDragReturn(NSString *why, BOOL gone);
// Out from the edge (a spring, the cards 25 ms apart top to bottom) or aside past it (ease in, all at once); with Reduce Motion a fade.
static void DMRStripShowAs(MSBDRStripShow show, NSString *why) {
    MSBDRStripShow was = gRStripShown;
    if (show == was) return;
    gRStripShown = show;
    // (a hide cuts a card drag short first, before the cards that step aside are gathered: the card the drag held comes back to its slot and steps
    //  aside with the others -- gathered first, it stayed out, shown, while the window stayed up for the handle: review of the 1.8.8.4 fix round)
    if (show == MSBDRStripHidden) { if (gRStripCardDrag) DMRStripCardDragReturn([NSString stringWithFormat:@"the strip steps aside: %@", why], NO); }
    UIWindow *w = gRStripWindow;
    NSMutableArray<DMRStripCard *> *cards = [NSMutableArray array];
    for (NSString *k in gRStripItems) { DMRStripCard *c = gRStripCards[k]; if (c.superview == gRStripSlide) [cards addObject:c]; }
    if (show == MSBDRStripHidden) {
        DMRStripKeysTake(NO);
        if (!w || w.hidden) return;
        DMLog([NSString stringWithFormat:@"[recentstrip] steps aside (%@)", why]);
        if (!cards.count) { if (!DMRStripHandleWanted()) w.hidden = YES; return; }
        __block NSUInteger left = cards.count;
        for (DMRStripCard *c in cards)
            MSBAnimate(kMSBDRStripAsideTime, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{ c.transform = DMRStripAway(); if (MSBReduceMotion()) c.alpha = 0.0; }, ^(BOOL f) {
                if (--left || gRStripShown != MSBDRStripHidden) return;
                if (!DMRStripHandleWanted()) w.hidden = YES;   // (the handle alone keeps it up)
                if (!w.hidden && MSBReduceMotion()) return;   // (faded, not moved off the screen: they stay faded while the handle keeps the window up)
                for (DMRStripCard *x in cards) if (!x.landing && !x.going) x.alpha = 1.0;
            });
        return;
    }
    DM_FEATURE_MARK("recent-strip-shown");
    gRStripActive = YES;
    DMLog([NSString stringWithFormat:@"[recentstrip] %@ (%@): %@", show == MSBDRStripOverWindows ? @"comes out over the windows" : @"shows on the desktop", why, [gRStripItems componentsJoinedByString:@", "]]);
    if (!w) return;
    CGFloat level = DMDesiredWindowLevel() + 0.5;   // (just above the windows: over every engine window, under the Dock's floor, Finder and our menus)
    if (fabs(w.windowLevel - level) > 0.01) w.windowLevel = level;
    if (was == MSBDRStripHidden && w.hidden) for (DMRStripCard *c in cards) if (!c.landing) { c.transform = DMRStripAway(); if (MSBReduceMotion()) c.alpha = 0.0; }
    w.hidden = NO;
    if (was != MSBDRStripHidden) return;   // (on the desktop to over the windows, or back: it is out already)
    int i = 0;
    for (DMRStripCard *c in cards) {
        if (c.landing) continue;   // (its flight brings it)
        MSBAnimate(kMSBDRStripShowTime, MSBDRStripStaggerAt(i++), kMSBDRStripShowDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            c.transform = CGAffineTransformIdentity;
            if (!c.going) c.alpha = 1.0;
        }, nil);
    }
}
static void DMRStripKeysTake(BOOL take);
// The finger's handle (KT's choice): shown by the rules (stepped aside with cards, no trackpad or mouse attached), at the strip's edge centred on the
// cards, its touch area the rules' (20 pt at the edge, the handle's height and 22 pt above and below: an app's own edge swipe elsewhere stays the
// app's). While it shows the strip's window stays up for it alone.
static BOOL DMRStripHandleWanted(void) { return MSBDRStripHandleShown(gRStripMayRevealNow && gRStripShown == MSBDRStripHidden && gRStripItems.count > 0, gDMPointerAttached); }
static void DMRStripHandleUpdate(void) {
    UIView *h = gRStripHandle, *t = gRStripHandleTouch;
    if (!h || !t) return;
    BOOL want = DMRStripHandleWanted();
    if (want) {
        CGSize sc = gRStripRoot.bounds.size;
        h.frame = DMRStripCGRect(MSBDRStripHandleRect(sc.width, gRStripSpan, gRStripRight));
        t.frame = DMRStripCGRect(MSBDRStripHandleTouch(sc.width, gRStripSpan, gRStripRight));
        if (h.hidden) { h.hidden = NO; t.hidden = NO; gRStripWindow.hidden = NO; DM_FEATURE_MARK("recent-strip-handle"); MSBAnimate(0.25, 0, 0, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState, ^{ h.alpha = 1.0; }, nil); }
        return;
    }
    if (h.hidden) return;
    t.hidden = YES;
    MSBAnimate(0.15, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{ h.alpha = 0.0; }, ^(BOOL f) {
        if (DMRStripHandleWanted()) return;
        h.hidden = YES;
        if (gRStripShown == MSBDRStripHidden) gRStripWindow.hidden = YES;
    });
}
static void DMRStripRevealEnd(NSString *why) {
    if (!gRStripReveal) return;
    DMLog([NSString stringWithFormat:@"[recentstrip] its reveal ends (%@)", why]);
    gRStripReveal = 0; gRStripPointerOutAt = 0;
    DMRStripKeysTake(NO);
}
// Everything of it goes (switched off, another engine, the strip's iPadOS left): the window hidden, the cards, pictures and kept cards let go.
static void DMRStripReset(NSString *why) {
    if (gRStripWindow && !gRStripWindow.hidden) DMLog([NSString stringWithFormat:@"[recentstrip] off (%@)", why]);
    gRStripShown = MSBDRStripHidden; gRStripReveal = 0; gRStripMayRevealNow = NO;
    gRStripWindow.hidden = YES;
    for (DMRStripCard *c in gRStripCards.allValues) [c removeFromSuperview];
    [gRStripCards removeAllObjects]; [gRStripPics removeAllObjects]; [gRStripPicAt removeAllObjects]; [gRStripPicDue removeAllObjects];
    [gRStripGhosts removeAllObjects]; [gRStripGone removeAllObjects]; [gRStripLeaving removeAllObjects]; [gRStripLeavingAt removeAllObjects]; [gRStripRelaunch removeAllObjects];
    gRStripList = nil; gRStripItems = nil; gRStripStageOf = nil; gRStripLastSeen = nil; gRStripLayoutSig = nil; gRStripFront = @""; gRStripWaiting = 0;
    gRStripDragWin = nil; gRStripDropTarget = NO; gRStripGapAt = -1; gRStripHighlight.alpha = 0.0;
    [gRStripCardDrag.holder removeFromSuperview]; gRStripCardDrag = nil; gRStripDraggingKey = nil;
    gRStripHandle.hidden = YES; gRStripHandle.alpha = 0.0; gRStripHandleTouch.hidden = YES;
    DMRStripKeysTake(NO);
    DMRStripSysHoverUpdate(NO);
}

// ---- a window going in, and coming back out ----
// Our minimize, before its flag is set and its flight starts (StatusBar.x DMMinimizeStage, DMMinimizeWindow: the yellow light, Command-M, the app
// menu, Window > Minimize and Move to Strip, Minimize All, Home, a title bar double tap, Aerial's chip caught): its entry (a swap's, a burst's or a
// respring's set before, else now), its place, and its picture right before it goes (MSBDRStripPicAtEntry: what you saw when you sent it).
__attribute__((noinline)) static void DMRStripWillMinimize(UIView *stage) {
    if (!stage || !DMRStripOn()) return;
    gRStripActive = YES;
    NSString *k = DMStageBundle(stage);
    if (!k.length) return;
    NSArray *p = objc_getAssociatedObject(stage, kRStripPendingKey);
    double at = DMRStripClock(); int why = MSBDRStripWhyMinimized;
    if (p.count == 2 && isfinite([p[0] doubleValue])) { at = [p[0] doubleValue]; why = [p[1] intValue]; }
    objc_setAssociatedObject(stage, kRStripPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMRStripSetEntry(stage, at, why);
    objc_setAssociatedObject(stage, kRStripPlaceKey, [NSValue valueWithCGRect:DMRStripPlaceNow(stage)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gRStripGhosts removeObjectForKey:k]; [gRStripGone removeObjectForKey:k];
    if (stage.hidden || stage.alpha < 0.05) return;   // (not on screen: a respring's restore -- an icon card until it is seen once)
    BOOL burst = objc_getAssociatedObject(stage, kRStripDelayKey) != nil;
    NSNumber *t = gRStripPicAt[k];
    if (!MSBDRStripPicAtEntry(gRStripPics[k] != nil, t ? CACurrentMediaTime() - t.doubleValue : 1e9, burst, !burst || [k isEqualToString:gRStripBurstFront ?: @""])) return;
    DMRStripPicture(stage, k, burst ? @"it goes in with the others" : @"it goes in");
}
// The cover: a full-screen app behind the windows lies over the whole edge; a window (as drawn) or one of ours over the cards' part of it.
static BOOL DMRStripCoveredNow(BOOL laid) {
    BOOL covered = laid && DMFrontApp() != nil && DMFullScreenAppInFront();
    for (UIView *st in gRStripStageOf.allValues) {
        if (covered || !laid) break;
        if (!DMRStripStageOnScreen(st)) continue;
        CGRect w = DMSnapWindowOf(st);   // (the drawn window: Aerial's stage is wider by its margins, 1.8.8.2 f29 R5)
        if (!CGRectIsNull(w) && MSBDRStripCovers(gRStripSpan, DMRStripRectOf(w))) covered = YES;
    }
    if (!covered && laid && gNativeLayer && !gNativeLayer.hidden) {
        id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
        for (DMNativeWindow *nw in gNativeWindows) if (!nw.hidden && nw.superview && nw.alpha > 0.05 && MSBDRStripCovers(gRStripSpan, DMRStripRectOf([nw convertRect:nw.bounds toCoordinateSpace:scr]))) { covered = YES; break; }
    }
    return covered;
}
// The card's place on the screen as laid out (a flight's end or start).
static CGRect DMRStripCardScreenRect(DMRStripCard *c) { return c ? DMRStripCGRect(c.screenRect) : CGRectNull; }
// A window coming back grows out of its card: one on the screen, landed and seen. A card being dragged out waits hidden in its old slot, under the
// others' new places: a Dock tap on its app meanwhile grew the window out of there (B106).
static BOOL DMRStripGrowsFromCard(DMRStripCard *c) { return MSBDRStripGrowsOut(c && c.superview && !c.going && c.alpha > 0.01, gRStripShown != MSBDRStripHidden, c.landing); }
// The place of a minimize's or a way back's flight (StatusBar.x DMMinimizedTransform asks this first, for both): a window going into the strip
// flies into the slot it takes in the list as it is now (laid out at once, the others making room; past the cap into the last slot, *faded); a
// window coming back grows out of its card when the card is on the screen. CGRectNull: its Dock icon, as before (the switch off, the strip
// unable to show: something over the windows, the windows behind a full-screen app).
__attribute__((noinline)) static CGRect DMRStripFlightRect(UIView *window, BOOL *faded) {
    if (faded) *faded = NO;
    if (!window || !DMRStripOn()) return CGRectNull;
    NSString *k = DMStageBundle(window);
    if (!k.length) return CGRectNull;
    if (!DMRStripOffDesktop(window)) {   // (coming back: our minimize's flag is off already)
        NSValue *r = gRStripLeaving[k];
        [gRStripLeaving removeObjectForKey:k]; [gRStripLeavingAt removeObjectForKey:k];
        DMRStripCard *c = gRStripCards[k];
        if (!r && DMRStripGrowsFromCard(c)) r = [NSValue valueWithCGRect:DMRStripCardScreenRect(c)];
        DMRStripCardGoes(k, r != nil);
        DMRStripClearEntry(window);
        DMRStripRelayout(YES);   // (the gap closes with a spring)
        if (r) DM_FEATURE_MARK("recent-strip-back-from-card");
        return r ? r.CGRectValue : CGRectNull;
    }
    DMRStripCard *mine = gRStripCards[k];
    if (!mine) { mine = DMRStripCardFor(k); mine.landing = YES; }   // (its card is made for the flight: the layout leaves it hidden, the landing shows it)
    if (gRStripBursting)   // (a burst: the cards of its windows still to fly are made hidden too, so none shows before its own flight brings it)
        for (UIView *st in DMAerialStages()) if (DMRStripBurstPending(st)) { NSString *bk = DMStageBundle(st); if (bk.length && !gRStripCards[bk]) DMRStripCardFor(bk).landing = YES; }
    BOOL laid = DMRStripRelayout(gRStripShown != MSBDRStripHidden);
    // (with no window left on the desktop the strip shows only on a Home Screen that keeps its band free: else the Dock icon, as before)
    if (!laid || !MSBDRStripFliesIn(YES, gRStripCalmNow, gRStripFrontNow) || (!gRStripAnyShown && !gRStripHomeBand)) {
        if (mine.landing && mine.superview != gRStripSlide) { mine.landing = NO; [gRStripCards removeObjectForKey:k]; }
        else if (mine.landing) mine.landing = NO;
        return CGRectNull;
    }
    NSUInteger slot = [gRStripList indexOfObject:k];
    if (slot == NSNotFound) return CGRectNull;
    BOOL past = NO;
    int at = MSBDRStripFlightSlot(slot, gRStripFit, &past);
    if (at < 0 || (NSUInteger)at >= gRStripItems.count) return CGRectNull;
    DMRStripCard *c = gRStripCards[gRStripItems[(NSUInteger)at]];
    if (!c) return CGRectNull;
    if (faded) *faded = past;
    double delay = [objc_getAssociatedObject(window, kRStripDelayKey) doubleValue];
    if (!past) DMRStripCardLanding(c, delay);
    else if (mine.landing) mine.landing = NO;
    // (the strip shows for the landing: on its own where nothing covers it; stepped aside under a window, out for the landing and then aside again,
    //  the Flight reveal)
    MSBDRStripState s = { 1, (int)gRStripItems.count, gRStripCalmNow, gRStripFrontNow, gRStripAnyShown, DMRStripCoveredNow(YES), gRStripReveal != 0, gRStripHomeBand, 0 };
    if (MSBDRStripMayReveal(s) && !gRStripReveal) {
        gRStripReveal = MSBDRStripRevealFlight; s.revealed = 1;
        gRStripTouchedAt = CACurrentMediaTime() + delay + 0.36;   // (the peek lasts kMSBDRStripFlightShow from the landing)
    }
    MSBDRStripShow show = MSBDRStripShowFor(s);
    if (show != MSBDRStripHidden) DMRStripShowAs(show, @"a window flies in");
    DM_FEATURE_MARK("recent-strip-flight-in");
    return DMRStripCardScreenRect(c);
}
// Our own window's minimize and way back (NativeWindow.h -minimize, -show ask this first): going in, its entry (a swap's or a drag's set before,
// else now), its picture, and the place of its app's card it flies into (a new card hidden until it lands; one already there takes it into its
// stack); coming back, its app's card's place when on the screen (the card stays while others of its app wait there). Screen points; CGRectNull:
// the Dock's Finder icon, as before (the switch off, the strip unable to show).
__attribute__((noinline)) static CGRect DMRStripNativeFlight(DMNativeWindow *w, BOOL into) {
    if (!w || !DMRStripOn()) return CGRectNull;
    NSString *k = DMRStripNativeKey(w);
    if (!into) {
        objc_setAssociatedObject(w, kRStripGoingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSValue *r = gRStripLeaving[k];   // (a pick of its card: every window of it grows out of it; the mark lapses by itself)
        DMRStripCard *c = gRStripCards[k];
        if (!r && DMRStripGrowsFromCard(c)) r = [NSValue valueWithCGRect:DMRStripCardScreenRect(c)];
        NSUInteger others = 0;
        for (DMNativeWindow *o in gRStripGroups[k]) if (o != w && DMRStripHiddenByUs(o)) others++;
        if (!others) DMRStripCardGoes(k, r != nil);   // (its app's last one: the card goes into it)
        DMRStripClearEntry(w);
        [gRStripPics removeObjectForKey:DMRStripNativePicKey(w)];
        DMRStripRelayout(YES);
        return r ? r.CGRectValue : CGRectNull;
    }
    NSArray *p = objc_getAssociatedObject(w, kRStripPendingKey);
    double at = DMRStripClock(); int why = MSBDRStripWhyMinimized;
    if (p.count == 2 && isfinite([p[0] doubleValue])) { at = [p[0] doubleValue]; why = [p[1] intValue]; }
    objc_setAssociatedObject(w, kRStripPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMRStripSetEntry(w, at, why);
    objc_setAssociatedObject(w, kRStripGoingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *pk = DMRStripNativePicKey(w);
    NSNumber *t = gRStripPicAt[pk];
    if (!w.hidden && w.alpha > 0.05 && MSBDRStripPicAtEntry(gRStripPics[pk] != nil, t ? CACurrentMediaTime() - t.doubleValue : 1e9, NO, YES)) DMRStripPicture(w, pk, @"it goes in");
    DMRStripCard *mine = gRStripCards[k];
    BOOL fresh = !mine;
    if (fresh) { mine = DMRStripCardFor(k); mine.landing = YES; }
    BOOL laid = DMRStripRelayout(gRStripShown != MSBDRStripHidden);
    if (!laid || !MSBDRStripFliesIn(YES, gRStripCalmNow, gRStripFrontNow) || (!gRStripAnyShown && !gRStripHomeBand)) {
        if (fresh && mine.superview != gRStripSlide) [gRStripCards removeObjectForKey:k];
        mine.landing = NO;
        return CGRectNull;   // (it still goes in: its card shows once the strip can)
    }
    NSUInteger slot = [gRStripList indexOfObject:k];
    BOOL past = NO;
    int at2 = slot == NSNotFound ? -1 : MSBDRStripFlightSlot(slot, gRStripFit, &past);
    DMRStripCard *c = at2 >= 0 && (NSUInteger)at2 < gRStripItems.count ? gRStripCards[gRStripItems[(NSUInteger)at2]] : nil;
    if (!c) { mine.landing = NO; return CGRectNull; }
    if (!past && c == mine && fresh) DMRStripCardLanding(c, 0.0); else mine.landing = NO;
    MSBDRStripState s = { 1, (int)gRStripItems.count, gRStripCalmNow, gRStripFrontNow, gRStripAnyShown, DMRStripCoveredNow(YES), gRStripReveal != 0, gRStripHomeBand, 0 };
    if (MSBDRStripMayReveal(s) && !gRStripReveal) { gRStripReveal = MSBDRStripRevealFlight; s.revealed = 1; gRStripTouchedAt = CACurrentMediaTime() + 0.36; }
    MSBDRStripShow show = MSBDRStripShowFor(s);
    if (show != MSBDRStripHidden) DMRStripShowAs(show, @"one of our windows flies in");
    DM_FEATURE_MARK("recent-strip-native-in");
    return DMRStripCardScreenRect(c);
}
// ... and its flight landed (its window hidden): its card shows, a window dropped in goes back to where it was before the drag.
__attribute__((noinline)) static void DMRStripNativeLanded(DMNativeWindow *w) {
    if (!w) return;
    objc_setAssociatedObject(w, kRStripGoingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!DMRStripOn()) return;
    NSValue *back = objc_getAssociatedObject(w, kRStripReturnKey);
    if (back) { objc_setAssociatedObject(w, kRStripReturnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); w.frame = DMNativeClamp(back.CGRectValue, w.minSize); }
    DMRStripCard *c = gRStripCards[DMRStripNativeKey(w)];
    if (c.landing) {
        c.landing = NO; c.settledAt = CACurrentMediaTime() + 0.12;
        MSBAnimate(kMSBDRStripShowTime, 0, kMSBDRStripShowDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ c.alpha = 1.0; c.lift.transform = CGAffineTransformIdentity; }, nil);
    } else if (c) DMRStripCardPicture(c);   // (into a card already there: its stack)
    if (gRStripReveal == MSBDRStripRevealFlight) gRStripTouchedAt = CACurrentMediaTime();
    DMRStripRelayout(gRStripShown != MSBDRStripHidden);
}
// A burst's flight starts this much later (Minimize All, Home: 30 ms apart, the one in front last). Asked once by its flight.
__attribute__((noinline)) static double DMRStripFlightDelay(UIView *window) {
    NSNumber *d = window ? objc_getAssociatedObject(window, kRStripDelayKey) : nil;
    if (!d) return 0.0;
    objc_setAssociatedObject(window, kRStripDelayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return DMRStripOn() && isfinite(d.doubleValue) && d.doubleValue > 0.0 ? MIN(d.doubleValue, 1.0) : 0.0;
}
// A window dropped into the strip, now hidden: back at its engine frame from before the drag (the engine's own setter, no animation; Aerial 5's
// remembered state with it), so it comes back there, as on a Mac. Its tile and its place are as they were.
static void DMRStripPutBack(UIView *st, CGRect f) {
    if (!st || CGRectIsNull(f) || f.size.width < 150.0 || f.size.height < 150.0 || !DMRStripHiddenByUs(st)) return;
    Class zc = objc_getClass("ZetsuWindow");
    if (zc && [st isKindOfClass:zc]) [UIView performWithoutAnimation:^{ st.frame = f; }];
    else {
        if (DMActiveEngine() == DMEngineAerial) DMAerial5SyncState(st, f);
        [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(st, f); [st layoutIfNeeded]; }];
    }
    DMSetStageIntent(st, f);
    objc_setAssociatedObject(st, kRStripPlaceKey, [NSValue valueWithCGRect:f], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMSaveWindowState();
}
// The flight of our minimize has landed (StatusBar.x: its window hidden): the card it flew into shows there with a small settle.
__attribute__((noinline)) static void DMRStripLanded(UIView *window) {
    if (!window || !DMRStripOn()) return;
    NSValue *back = objc_getAssociatedObject(window, kRStripReturnKey);
    if (back) { objc_setAssociatedObject(window, kRStripReturnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); DMRStripPutBack(window, back.CGRectValue); }
    DMRStripCard *c = gRStripCards[DMStageBundle(window) ?: @""];
    if (c.landing) {
        c.landing = NO;
        c.settledAt = CACurrentMediaTime() + 0.12;
        MSBAnimate(kMSBDRStripShowTime, 0, kMSBDRStripShowDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ c.alpha = 1.0; c.lift.transform = CGAffineTransformIdentity; }, nil);
    }
    if (gRStripReveal == MSBDRStripRevealFlight) gRStripTouchedAt = CACurrentMediaTime();
}
// Minimize All and Home Minimizes Windows (MSBDWindowMinimize.x DMMinimizeAllWindowsOn): every window it takes gets its time first, back to front (the one in
// front newest), and its flight's delay, so each flies into its slot of the final list, 30 ms apart. Returns them for DMRStripBurstEnd.
__attribute__((noinline)) static NSArray<UIView *> *DMRStripBurstBeginForViews(NSArray<UIView *> *taking) {
    if (!DMRStripOn() || taking.count < 2) return nil;   // (one window: a single minimize)
    NSArray<UIView *> *out = [taking copy];
    gRStripBurstFront = [DMRStripFrontNow() copy]; gRStripBursting = YES;
    double now = DMRStripClock();
    for (NSUInteger i = 0; i < out.count; i++) {
        objc_setAssociatedObject(out[i], kRStripPendingKey, @[@(MSBDRStripBurstAt(now, (int)i)), @(MSBDRStripWhyMinimized)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(out[i], kRStripDelayKey, @(MSBDRStripBurstDelay((int)i)), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DM_FEATURE_MARK("recent-strip-burst");
    return out;
}
__attribute__((noinline)) static void DMRStripBurstEnd(NSArray<UIView *> *burst) {
    for (UIView *w in burst) {   // (a window the loop did not take after all: no burst entry left on it)
        if (DMRStripHiddenByUs(w)) continue;
        objc_setAssociatedObject(w, kRStripPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(w, kRStripDelayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    gRStripBurstFront = nil; gRStripBursting = NO;
}

static void DMRStripMinimizeNow(UIView *w) {   // (our minimize, the engine's way; our own windows' own)
    if ([w isKindOfClass:[DMNativeWindow class]]) { [(DMNativeWindow *)w minimize]; return; }
    Class mwc = objc_getClass("AXWindowView");
    if (mwc && [w isKindOfClass:mwc]) DMMinimizeWindow(w); else DMMinimizeStage(w);
}
// ---- a window dragged by hand over it ----
// The touch of a gesture on the iPad's screen (a window's title bar drag: every engine's, our own windows').
__attribute__((noinline)) static CGPoint DMRStripTouchOnScreen(UIGestureRecognizer *g) {
    UIView *v = g.view;
    if (!v || !(v.window || [v isKindOfClass:[UIWindow class]])) return CGPointMake(NAN, NAN);
    UIScreen *scr = (v.window ?: (UIWindow *)v).screen ?: [UIScreen mainScreen];
    if (scr != [UIScreen mainScreen]) return CGPointMake(NAN, NAN);   // (the strip is the iPad's)
    return [v convertPoint:[g locationInView:v] toCoordinateSpace:scr.coordinateSpace];
}
static BOOL DMRStripCanJoin(UIView *w) {   // (a window that can wait in the strip: an engine's of this desktop, or one of ours, on screen, not on its way out)
    if ([w isKindOfClass:[DMNativeWindow class]]) return ((DMNativeWindow *)w).minimizable && !w.hidden && w.superview && [gNativeWindows containsObject:(DMNativeWindow *)w];   // (174: one with no minimize never waits there)
    return w && DMStageBundle(w).length && !DMRStripHiddenByUs(w) && ![objc_getAssociatedObject(w, kStageClosingKey) boolValue]
        && ![objc_getAssociatedObject(w, kStageGoingFullKey) boolValue] && ![objc_getAssociatedObject(w, kMSWAwayKey) boolValue];
}
static MSBDRStripShow DMRStripApplyShow(BOOL laid, BOOL covered, NSString *why);
// The drop zone's state: out over the windows with a slot open at the top and the band's soft highlight (cards or none), or back as the rules say.
static void DMRStripSetDropTarget(BOOL on) {
    if (on == gRStripDropTarget) return;
    gRStripDropTarget = on; gRStripGapAt = on ? 0 : -1;
    if (on) DM_FEATURE_MARK("recent-strip-drop-target");
    BOOL laid = DMRStripRelayout(YES);
    UIView *hl = gRStripHighlight;
    if (hl && on) {
        BOOL dark = [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark, solid = UIAccessibilityIsReduceTransparencyEnabled() || UIAccessibilityDarkerSystemColorsEnabled();
        hl.backgroundColor = [UIColor colorWithWhite:dark ? 1.0 : 0.0 alpha:solid ? (dark ? 0.26 : 0.18) : (dark ? 0.10 : 0.07)];   // (light or dark, a solid one for Reduce Transparency or Increase Contrast)
        hl.frame = CGRectInset(DMRStripCGRect(gRStripBand), 6.0, 8.0);
        [hl.superview sendSubviewToBack:hl];
    }
    if (hl) MSBAnimate(kMSBDRStripMoveTime, 0, kMSBDRStripMoveDamp, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ hl.alpha = on ? 1.0 : 0.0; }, nil);
    DMRStripApplyShow(laid, DMRStripCoveredNow(laid), on ? @"a window dragged to its edge" : @"the window dragged away from its edge");
}
// A drag that never told its end (its window or its recognizer went meanwhile) is let go, and so is a drop zone held open with no drag any more: the
// strip stayed out with its slot open until the next window drag (B103).
__attribute__((noinline)) static void DMRStripDragLetGo(CFTimeInterval now) {
    UIGestureRecognizer *g = gRStripDragG;
    BOOL moving = g && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);
    if (gRStripDragWin && MSBDRStripDragOver(moving, now - gRStripDragAt)) gRStripDragWin = nil;
    if (!gRStripDragWin && gRStripDropTarget) DMRStripSetDropTarget(NO);
}
// A window's drag by hand (StatusBar.x: Zetsu's title bar, MilkyWay4's title bar, Aerial's drags through DMAerialGestureAfter, Aerial 5's
// -dragTrace: and -areaDrag:; NativeWindow.h: our own windows), at every state with its recognizer (its touch on the screen read here, after the
// switch's test). Over the cards: the strip steps aside
// in that same frame; at its edge (the drop zone, the rules'): it comes out with a slot open at the top, also with no card; let go there: the
// window goes into the strip from where it was let go, and back to where it was before the drag once hidden (YES: the site then leaves its snap,
// Behind the Dock, the title bar's record and its place alone). Any other drop: NO, the drop it always was. Off: one test per move.
__attribute__((noinline)) static BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state) {
    if (!gRStripPref || !win || !DMRStripOn()) return NO;
    CGPoint p = DMRStripTouchOnScreen(g);
    CFTimeInterval now = CACurrentMediaTime();
    BOOL end = state == UIGestureRecognizerStateEnded || state == UIGestureRecognizerStateCancelled || state == UIGestureRecognizerStateFailed;
    if (end && win == gRStripDropTakenWin && now - gRStripDropTakenAt < 0.5) return state == UIGestureRecognizerStateEnded;   // (the same drop's second end call)
    if (state == UIGestureRecognizerStateBegan || (!end && !gRStripDragWin)) {
        gRStripDragWin = win; gRStripDragFrom = DMRStripPlaceNow(win); gRStripDragCovers = NO;
        // (one of ours: -dm_move: has moved it by the pan's own start already -- it keeps no engine's place --, so where it was at the touch: the
        //  frame less the pan's way, the landing's clamp as at the start; it came back 10 pt off where it was before the drag, review of 1.8.8.4)
        if ([win isKindOfClass:[DMNativeWindow class]] && [g isKindOfClass:[UIPanGestureRecognizer class]] && win.superview) {
            CGPoint t = [(UIPanGestureRecognizer *)g translationInView:win.superview];
            if (isfinite(t.x) && isfinite(t.y)) gRStripDragFrom = CGRectOffset(win.frame, -t.x, -t.y);
        }
        gRStripDragScreen = CGSizeZero;   // (its band just below)
    }
    if (gRStripDragWin != win) return NO;
    // (the drop zone for the screen as it is: a turn during the drag gives the new shape's band, and its side -- with the Dock at Left the strip goes
    //  to the other edge --; before, the zone stayed the old shape's until the drag ended, review of 1.8.8.4)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    if (!CGSizeEqualToSize(sc, gRStripDragScreen)) {
        gRStripDragScreen = sc;
        gRStripDragRight = MSBDRStripOnRight(DMDockSideNow(sc) == MSBDDockLeft);
        gRStripDragBand = MSBDRStripBand(sc.width, sc.height, DMRStripRectOf(DMUsableArea()), gRStripDragRight);
    }
    gRStripDragAt = now; gRStripDragG = g;
    BOOL joins = DMRStripCanJoin(win);
    BOOL inZone = joins && isfinite(p.x) && isfinite(p.y) && MSBDRStripInDropZone(p.x, p.y, gRStripDragBand, gRStripDragRight);
    if (!end) {
        if (inZone != gRStripDropTarget) { DMRStripSetDropTarget(inZone); return NO; }
        if (inZone) return NO;
        // (over the cards: aside now, not at the next tick; off them again: back as the rules say; the window as drawn, ours as it is)
        CGRect w = [win isKindOfClass:[DMNativeWindow class]] ? (win.superview ? [win.superview convertRect:win.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace] : CGRectNull) : DMSnapWindowOf(win);
        BOOL covers = gRStripItems.count && !CGRectIsNull(w) && MSBDRStripCovers(gRStripSpan, DMRStripRectOf(w));
        if (covers != gRStripDragCovers) { gRStripDragCovers = covers; DMRStripApplyShow(gRStripItems.count > 0, covers || DMRStripCoveredNow(gRStripItems.count > 0), covers ? @"a window dragged over it" : @"the window dragged off it"); }
        return NO;
    }
    gRStripDragWin = nil;
    BOOL take = state == UIGestureRecognizerStateEnded && MSBDRStripDropTakes(inZone, DMRStripCalm() && DMDesiredWindowLevel() > 10.0, joins);
    if (!take) { DMRStripSetDropTarget(NO); return NO; }
    // (into the strip from where it was let go, into the slot open at the top; back to where it was before the drag once hidden)
    gRStripDropTarget = NO; gRStripGapAt = -1;   // (the flight's layout puts its card where the slot was)
    if (gRStripHighlight) MSBAnimate(kMSBDRStripMoveTime, 0, kMSBDRStripMoveDamp, UIViewAnimationOptionBeginFromCurrentState, ^{ gRStripHighlight.alpha = 0.0; }, nil);
    objc_setAssociatedObject(win, kRStripPendingKey, @[@(DMRStripClock()), @(MSBDRStripWhyDragged)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(win, kRStripReturnKey, [NSValue valueWithCGRect:gRStripDragFrom], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gRStripDropTakenWin = win; gRStripDropTakenAt = now;
    DM_FEATURE_MARK("recent-strip-drag-in");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@ dropped on the strip: it goes in (back at %@ when it comes out)", [win isKindOfClass:[DMNativeWindow class]] ? DMRStripNativeKey((DMNativeWindow *)win) : DMStageBundle(win), NSStringFromCGRect(gRStripDragFrom)]);
    DMRStripMinimizeNow(win);
    return YES;
}

// ---- a pick ----
// The window in front for a swap: the focused one (the active window, Command-M's: DMKeepCoveredActive), with the windows in front. Our own window
// focused (Finder, TextEdit...): *ours (it does not wait in the strip yet: a pick then only brings back).
static UIView *DMRStripFrontWindow(BOOL *ours) {
    if (ours) *ours = NO;
    DMNativeWindow *nw = DMNativeActiveApp();
    if (nw) { if (ours) *ours = YES; return nw; }   // (our own window focused: it waits in the strip too)
    if (!DMWindowsInFront()) return nil;
    BOOL stageEngine = DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu;
    return DMKeepCoveredActive(stageEngine ? DMTopStage() : DMTopWindow());
}
// A kept card's app, or MilkyWay4's grey window's: opened again as a window at its place, the engine's own way (the Mac Switcher's relaunch).
static void DMRStripRelaunchNow(NSString *b, CGRect f) {
    BOOL placed = !CGRectIsNull(f) && f.size.width > 100.0 && f.size.height > 100.0;
    DMEngine e = DMActiveEngine();
    DMLog([NSString stringWithFormat:@"[recentstrip] %@: its app opens again as a window at %@", b, placed ? NSStringFromCGRect(f) : @"its usual place"]);
    if (e == DMEngineZetsu || e == DMEngineMilkyWay) {
        if (placed) { if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary]; gLastWindowFrames[b] = [NSValue valueWithCGRect:f]; }
        if (e == DMEngineZetsu) DMZetsuLaunch(b); else DMLaunchAsWindow(b);
    } else if (placed) DMLaunchIntoTile(b, f);
    else DMOpenApp(b);
}
// A tap or click on a card (shift: Shift held): its window comes back out of its card to its place and comes to the front, and the window in front
// flies into the slot the card leaves (a swap, the rules' MSBDRStripPickSwaps: not with Shift, not with no window in front). One pick at a time,
// none before a card has settled (MSBDRStripPickTakes).
static void DMRStripPick(DMRStripCard *card, BOOL shift, NSString *how) {
    NSString *k = card.key;
    if (!k.length || gRStripShown == MSBDRStripHidden || !card.superview || card.going || card.landing) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (!MSBDRStripPickTakes(now, card.settledAt, gRStripLastPickAt)) { static int told = 0; if (told++ < 6) DMLog([NSString stringWithFormat:@"[recentstrip] %@ on %@ not taken (a pick just before, or the card still settling)", how, k]); return; }
    gRStripLastPickAt = now;
    DMRStripTouched();
    NSDictionary *kept = gRStripGhosts[k] ?: gRStripGone[k];
    NSArray<DMNativeWindow *> *members = DMRStripIsNativeKey(k) ? [gRStripGroups[k] copy] : nil;   // (our own windows: the whole app's)
    UIView *st = kept || members ? members.firstObject : gRStripStageOf[k];
    if (!kept && !members && (!st || ![DMAerialStages() containsObject:st])) st = DMStageForBundle(k);
    if (!kept && !st) return;
    BOOL ours = NO;
    UIView *front = DMRStripFrontWindow(&ours);
    BOOL frontJoins = front && !DMRStripOffDesktop(front) && ![objc_getAssociatedObject(front, kStageClosingKey) boolValue] && ![objc_getAssociatedObject(front, kStageGoingFullKey) boolValue];
    if ([front isKindOfClass:[DMNativeWindow class]]) frontJoins = DMRStripCanJoin(front) && ![members containsObject:(DMNativeWindow *)front];
    BOOL swaps = MSBDRStripPickSwaps(YES, shift, front != nil, frontJoins, front == st);
    double pickedAt = NAN; int pickedWhy = 0;
    if (kept) pickedAt = [kept[@"at"] doubleValue]; else DMRStripEntryOf(st, &pickedAt, &pickedWhy);
    // (the picked one leaves the list now -- Aerial 5 may show it only once its own restore is over --, its card's place kept for its flight)
    if (!gRStripLeaving) gRStripLeaving = [NSMutableDictionary dictionary];
    if (!gRStripLeavingAt) gRStripLeavingAt = [NSMutableDictionary dictionary];
    gRStripLeaving[k] = [NSValue valueWithCGRect:DMRStripCardScreenRect(card)]; gRStripLeavingAt[k] = @(now);
    if (gRStripReveal == MSBDRStripRevealMenu || gRStripReveal == MSBDRStripRevealFlight) DMRStripRevealEnd(@"a pick");
    DM_FEATURE_MARK("recent-strip-pick");
    if (swaps) DM_FEATURE_MARK("recent-strip-swap");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@ on %@ (slot %lu): %@", how, k, (unsigned long)[gRStripItems indexOfObject:k],
           swaps ? [NSString stringWithFormat:@"it comes back, %@ takes its slot", [front isKindOfClass:[DMNativeWindow class]] ? DMRStripNativeKey((DMNativeWindow *)front) : DMStageBundle(front)] : @"it comes back"]);
    if (gNativeActive && !members) DMNativeSetActive(nil);   // (an app's window comes forward: our own windows step back, as the Mac Switcher's pick)
    if (members) {   // (our own windows: all of the app's come back, out of the card, the most recent last so it is in front -- KT's choice)
        for (DMNativeWindow *nw in [members reverseObjectEnumerator]) [nw show];
    } else if (kept) {   // (a kept card: its app opens again at its place)
        [gRStripGhosts removeObjectForKey:k]; [gRStripGone removeObjectForKey:k];
        [gRStripPics removeObjectForKey:k]; [gRStripPicAt removeObjectForKey:k];
        DMRStripCardGoes(k, NO);
        DMRStripRelaunchNow(k, [kept[@"place"] CGRectValue]);
    } else if (DMActiveEngine() == DMEngineMilkyWay && DMMSWMWAppGone(st, k, NULL)) {   // (MilkyWay4 kept the window of an app iPadOS ended: grey; closed, its app opens again)
        CGRect place = DMRStripPlaceOf(st).CGRectValue;
        DMLog([NSString stringWithFormat:@"[recentstrip] %@'s MilkyWay window kept no app (iPadOS ended it): closed, its app opens again", k]);
        DMRStripCardGoes(k, NO);
        DMMSWMWCloseGone(st);
        if (!gRStripRelaunch) gRStripRelaunch = [NSMutableDictionary dictionary];
        gRStripRelaunch[k] = @{ @"due": @(now + 0.4), @"place": [NSValue valueWithCGRect:place] };   // (once MilkyWay's close is through: the next ticks)
    } else if (!DMSurfaceWindowForApp(k)) DMRaiseStageForBundle(k);   // (what a Dock tap on that app does: shown again, that engine's own raise)
    if (swaps) {   // (the window in front into the slot the card leaves: the picked card's time, so it lands exactly there)
        objc_setAssociatedObject(front, kRStripPendingKey, @[@(MSBDRStripEntryAt(MSBDRStripWhySwapped, DMRStripClock(), pickedAt, 0)), @(MSBDRStripWhySwapped)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMRStripMinimizeNow(front);
    }
    DMRStripRelayout(YES);
}

// ---- a card dragged out, its menu, its keys ----
// A card's window placed hidden at an engine frame (a drag out's drop: the engine's own setter, no animation; Aerial 5's remembered state with
// it), then shown by the way back every window takes (DMSurfaceWindowForApp), growing out of the card where it was let go.
static void DMRStripPlaceHidden(UIView *st, CGRect f) {
    if (!st || CGRectIsNull(f) || f.size.width < 150.0 || f.size.height < 150.0) return;
    Class zc = objc_getClass("ZetsuWindow");
    if (zc && [st isKindOfClass:zc]) [UIView performWithoutAnimation:^{ st.frame = f; }];
    else {
        if (DMActiveEngine() == DMEngineAerial) DMAerial5SyncState(st, f);
        [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(st, f); [st layoutIfNeeded]; }];
    }
    DMSetStageIntent(st, f);
    objc_setAssociatedObject(st, kRStripPlaceKey, [NSValue valueWithCGRect:f], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// The proxy's place for the touch at p: the rules' size for how far past the band it is, the grab point under the touch.
static void DMRStripDragFollow(CGPoint p) {
    DMRStripDrag *d = gRStripCardDrag;
    if (!d) return;
    CGRect u = DMUsableArea();
    double w = d.cw, h = d.ch;
    MSBDRStripProxySize(d.cw, d.ch, d.ww, d.wh, DMRStripRectOf(u), MSBDRStripPastBand(p.x, gRStripBand, gRStripRight), &w, &h);
    d.holder.bounds = CGRectMake(0, 0, w, h);
    d.holder.center = CGPointMake(p.x - d.gx * w + w / 2.0, p.y - d.gy * h + h / 2.0);
    d.pic.frame = d.holder.bounds;
    d.holder.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:d.holder.bounds cornerRadius:7.0].CGPath;
}
// A drag out begins (the rules' press: moved past the finger's or the pointer's slop, also after a hold): the card lifts out as its proxy, the
// others close its gap.
static void DMRStripCardDragBegin(DMRStripCard *c, DMRStripPress *g) {
    NSString *k = c.key;
    if (!k.length || gRStripCardDrag || c.landing || c.going || gRStripShown == MSBDRStripHidden || !gRStripRoot) return;
    UIView *st = gRStripStageOf[k] ?: gRStripGroups[k].firstObject;
    NSDictionary *kept = gRStripGhosts[k] ?: gRStripGone[k];
    if (!st && !kept) return;
    CGRect place = st ? DMRStripPlaceOf(st).CGRectValue : [kept[@"place"] CGRectValue];
    CGRect drawn = [st isKindOfClass:[DMNativeWindow class]] ? place : st ? DMSnapWindowOfFrame(st, place) : place;
    if (CGRectIsNull(drawn) || drawn.size.width < 50.0) drawn = CGRectMake(0, 0, 600, 420);
    CGRect pr = DMRStripCardScreenRect(c);
    DMRStripDrag *d = [DMRStripDrag new];
    d.key = k; d.cw = pr.size.width; d.ch = pr.size.height; d.ww = drawn.size.width; d.wh = drawn.size.height;
    d.gx = pr.size.width > 1 ? MAX(0.0, MIN(1.0, (g.down.x - pr.origin.x) / pr.size.width)) : 0.5;
    d.gy = pr.size.height > 1 ? MAX(0.0, MIN(1.0, (g.down.y - pr.origin.y) / pr.size.height)) : 0.5;
    UIView *holder = [[UIView alloc] initWithFrame:pr];
    holder.userInteractionEnabled = NO;
    holder.layer.shadowColor = [UIColor blackColor].CGColor; holder.layer.shadowOpacity = 0.36; holder.layer.shadowRadius = kMSBDRStripLiftShadow; holder.layer.shadowOffset = CGSizeMake(0, 6);
    UIView *pic = [[UIView alloc] initWithFrame:holder.bounds];
    pic.userInteractionEnabled = NO;
    pic.layer.cornerRadius = 7.0; pic.layer.masksToBounds = YES; pic.layer.contentsGravity = kCAGravityResize;
    if (@available(iOS 13.0, *)) pic.layer.cornerCurve = kCACornerCurveContinuous;
    pic.layer.contents = c.pic.layer.contents; pic.backgroundColor = c.pic.backgroundColor;
    if (!pic.layer.contents) {   // (no picture yet: the tinted card with its app's icon in the middle)
        UIImageView *ic = [[UIImageView alloc] initWithImage:c.icon.image];
        ic.contentMode = UIViewContentModeScaleAspectFit; ic.userInteractionEnabled = NO;
        ic.frame = CGRectMake(0, 0, 40, 40);
        ic.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        ic.center = CGPointMake(pr.size.width / 2.0, pr.size.height / 2.0);
        [pic addSubview:ic];
    }
    [holder addSubview:pic];
    [gRStripRoot addSubview:holder];
    d.holder = holder; d.pic = pic;
    gRStripCardDrag = d; gRStripDraggingKey = [k copy];
    c.alpha = 0.0;
    DMRStripDragFollow(g.last);
    MSBAnimate(kMSBDRStripHoverTime, 0, kMSBDRStripHoverDamp, UIViewAnimationOptionBeginFromCurrentState, ^{ holder.transform = CGAffineTransformMakeScale(kMSBDRStripLiftScale, kMSBDRStripLiftScale); }, nil);
    DMRStripTouched();
    DMRStripRelayout(YES);   // (the gap closes with a spring)
    DM_FEATURE_MARK("recent-strip-drag-out");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@'s card dragged out (%@)", k, g.pointer ? @"the pointer" : @"a finger"]);
}
// Back to its slot (let go in the band, or the drag cut short: a turn, a lock, the App Switcher, the strip going aside): the proxy flies back,
// the card shows there again. gone: its window went meanwhile (its app quit): the proxy shrinks and fades, nothing comes back.
static void DMRStripCardDragReturn(NSString *why, BOOL gone) {
    DMRStripDrag *d = gRStripCardDrag;
    if (!d) return;
    gRStripCardDrag = nil; gRStripDraggingKey = nil;
    UIView *holder = d.holder;
    DMLog([NSString stringWithFormat:@"[recentstrip] %@'s card back to its slot (%@)", d.key, why]);
    if (gone) {
        MSBAnimate(0.18, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{ holder.alpha = 0.0; holder.transform = CGAffineTransformMakeScale(0.6, 0.6); }, ^(BOOL f) { [holder removeFromSuperview]; });
        DMRStripRelayout(YES);
        DMRStripCard *left = gRStripCards[d.key];   // (its card still in the strip after all -- the card the drag held, hidden: shown again, never left hidden)
        if (left && !left.going) { left.landing = NO; left.alpha = 1.0; }
        return;
    }
    DMRStripCard *c = gRStripCards[d.key];
    if (!c) { c = DMRStripCardFor(d.key); c.landing = YES; }
    BOOL laid = DMRStripRelayout(YES);
    c = gRStripCards[d.key];
    if (!laid || !c || c.superview != gRStripSlide) { [holder removeFromSuperview]; if (c) { c.landing = NO; c.alpha = 1.0; } return; }
    c.landing = YES; c.alpha = 0.0;
    CGRect to = DMRStripCardScreenRect(c);
    MSBAnimate(kMSBDRStripMoveTime, 0, kMSBDRStripMoveDamp, UIViewAnimationOptionBeginFromCurrentState, ^{
        holder.transform = CGAffineTransformIdentity; holder.bounds = CGRectMake(0, 0, to.size.width, to.size.height); holder.center = CGPointMake(CGRectGetMidX(to), CGRectGetMidY(to));
        d.pic.frame = holder.bounds;
    }, ^(BOOL f) {
        [holder removeFromSuperview];
        DMRStripCard *x = gRStripCards[d.key];
        if (x) { x.landing = NO; x.alpha = 1.0; x.settledAt = CACurrentMediaTime(); }
    });
}
// Let go: back in the band, or the window comes back where it was let go (the rules' frame: the grab point under the drop, a throw's landing point,
// kept as our windows are, then snapped as a move by hand), out of the card, at the front, with no swap (the Mac's add). A move by hand: Fit to
// Window's tiles let it go, its place is kept there.
static void DMRStripCardDragEnd(DMRStripPress *g) {
    DMRStripDrag *d = gRStripCardDrag;
    if (!d) return;
    CGPoint p = g.last;
    double dt = g.lastAt - g.prevAt, vx = 0, vy = 0;
    if (dt > 0.004 && dt < 0.1) { vx = (g.last.x - g.prev.x) / dt; vy = (g.last.y - g.prev.y) / dt; }
    double ox = p.x, oy = p.y;
    if (hypot(vx, vy) > 400.0) MSBDRStripFlickTo(p.x, p.y, vx, vy, &ox, &oy);   // (thrown: where its speed takes it)
    if (MSBDRStripDropsBack(ox, gRStripBand, gRStripRight)) { DMRStripCardDragReturn(@"let go in the band", NO); return; }
    NSString *k = d.key;
    NSDictionary *kept = gRStripGhosts[k] ?: gRStripGone[k];
    NSArray<DMNativeWindow *> *members = DMRStripIsNativeKey(k) ? [gRStripGroups[k] copy] : nil;
    if (members) {   // (our own windows: the most recent where it is let go, kept as our windows are; the others at their places; all back, it in front)
        DMNativeWindow *top = members.firstObject;
        if (!top || !DMRStripHiddenByUs(top)) { DMRStripCardDragReturn(@"its windows went meanwhile", YES); return; }
        CGRect drawn = DMRStripCGRect(MSBDRStripDropFrame(d.ww, d.wh, d.gx, d.gy, ox, oy, DMRStripRectOf(DMUsableArea())));
        CGRect from = [d.holder.superview convertRect:d.holder.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
        gRStripCardDrag = nil; gRStripDraggingKey = nil;
        UIView *holder = d.holder;
        if (gNativeRotator) top.frame = DMNativeClamp([gNativeRotator convertRect:drawn fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace], top.minSize);
        if (!gRStripLeaving) gRStripLeaving = [NSMutableDictionary dictionary];
        if (!gRStripLeavingAt) gRStripLeavingAt = [NSMutableDictionary dictionary];
        gRStripLeaving[k] = [NSValue valueWithCGRect:from]; gRStripLeavingAt[k] = @(CACurrentMediaTime());
        DM_FEATURE_MARK("recent-strip-drag-out-drop");
        for (DMNativeWindow *nw in [members reverseObjectEnumerator]) [nw show];
        MSBAnimate(kMSBDRStripPlaceFade, 0, 0, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState, ^{ holder.alpha = 0.0; }, ^(BOOL f) { [holder removeFromSuperview]; });
        DMRStripRelayout(YES);
        return;
    }
    UIView *st = kept ? nil : DMStageForBundle(k);
    if (!kept && (!st || !DMRStripHiddenByUs(st))) { DMRStripCardDragReturn(@"its window went meanwhile", YES); return; }
    MSBDRRect desk = DMRStripRectOf(DMUsableArea());
    CGRect drawn = DMRStripCGRect(MSBDRStripDropFrame(d.ww, d.wh, d.gx, d.gy, ox, oy, desk));
    if (st) drawn = DMSnapEngineWindow(st, drawn, MSBDSnapMove);   // (lines up with what is near, kept out of a side Dock: a move by hand's end)
    CGRect engine = st ? DMSnapEngineFrameFor(st, drawn) : (DMActiveEngine() == DMEngineAerial ? DMA5StageFromWindow(drawn) : drawn);   // (a kept card: the engine's frame for it)
    CGRect from = [d.holder.superview convertRect:d.holder.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    gRStripCardDrag = nil; gRStripDraggingKey = nil;
    UIView *holder = d.holder;
    DM_FEATURE_MARK("recent-strip-drag-out-drop");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@'s card let go at {%.0f, %.0f}: its window comes back at %@", k, ox, oy, NSStringFromCGRect(drawn)]);
    if (kept) {   // (a kept card: its app opens again there)
        [gRStripGhosts removeObjectForKey:k]; [gRStripGone removeObjectForKey:k];
        DMRStripCardGoes(k, NO);
        DMRStripRelaunchNow(k, engine);
    } else {
        DMRStripPlaceHidden(st, engine);
        DMFitGroupForget(k);   // (a move by hand: no longer tiled, as a hand move of a tiled window)
        DMTitleRecordMovedView(st);
        if (!gRStripLeaving) gRStripLeaving = [NSMutableDictionary dictionary];
        if (!gRStripLeavingAt) gRStripLeavingAt = [NSMutableDictionary dictionary];
        gRStripLeaving[k] = [NSValue valueWithCGRect:from]; gRStripLeavingAt[k] = @(CACurrentMediaTime());   // (the window grows out of the card where it was let go)
        if (gNativeActive) DMNativeSetActive(nil);
        if (!DMSurfaceWindowForApp(k)) DMRaiseStageForBundle(k);
        DMRememberStageFrame(st);
        DMSaveWindowState();
    }
    MSBAnimate(kMSBDRStripPlaceFade, 0, 0, UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState, ^{ holder.alpha = 0.0; }, ^(BOOL f) { [holder removeFromSuperview]; });
    DMRStripRelayout(YES);
}
// A card pressed (DMRStripPress): the rules' tap, menu or drag; a secondary click, two fingers on a trackpad or Control click: the menu; Shift: back
// with no swap. A finger held still: the card rises a little at the hold's time, ready (its menu on release, a drag if it moves on): the card's
// own press, DMRStripLiftTo, one animation of its lift; the release springs back from where it is drawn (no jump to an animation's end).
static void DMRStripPressed(DMRStripPress *g) {
    DMRStripCard *c = [g.view isKindOfClass:[DMRStripCard class]] ? (DMRStripCard *)g.view : nil;
    if (!c) return;
    double held = g.lastAt - g.downAt, moved = hypot(g.last.x - g.down.x, g.last.y - g.down.y);
    // (another card's finger while one is dragged out: that drag went over to it, was dropped where it was lifted, or was called off, 682)
    if (gRStripCardDrag && ![c.key isEqualToString:gRStripCardDrag.key]) { if (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged) { c.pressed = NO; c.fingerDown = NO; DMRStripLiftTo(c); } return; }
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            DMRStripTouched();
            return;
        case UIGestureRecognizerStateChanged:
            if (gRStripCardDrag) { DMRStripDragFollow(g.last); return; }
            if (!g.secondary && MSBDRStripPressFor(held, moved, NO, g.pointer) == MSBDRStripPressDrag) { [c.lift.layer removeAllAnimations]; c.lift.transform = CGAffineTransformIdentity; DMRStripCardDragBegin(c, g); }
            return;
        case UIGestureRecognizerStateEnded: {
            c.pressed = NO; c.fingerDown = NO; DMRStripLiftTo(c);
            if (gRStripCardDrag) { DMRStripCardDragEnd(g); return; }
            MSBDRStripPress kind = MSBDRStripPressFor(held, moved, YES, g.pointer);
            if (g.secondary || (g.mods & UIKeyModifierControl)) kind = MSBDRStripPressMenu;
            if (kind == MSBDRStripPressMenu) DMRStripCardMenu(c, g.secondary ? @"a secondary click" : (g.mods & UIKeyModifierControl) ? @"a Control click" : @"a held finger");
            else if (kind == MSBDRStripPressTap) { BOOL shift = (g.mods & UIKeyModifierShift) != 0; DMRStripPick(c, shift, shift ? @"a Shift tap or click" : @"a tap or click"); }
            return;
        }
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
            c.pressed = NO; c.fingerDown = NO; DMRStripLiftTo(c);
            if (gRStripCardDrag) DMRStripCardDragReturn(@"the touch was cancelled", NO);
            return;
        default: return;
    }
}
// Immediate purge when the user quits an app from anywhere (App menu Quit, Command-Q, Force Quit, Dock Quit, red close button, Mac Switcher):
// drops kept ghost cards, pending gone entries, cached pictures, and any live card in the Recent Windows Strip without waiting for an exit callback.
static void DMRStripForgetQuitApp(NSString *k) {
    if (!k.length || DMRStripIsNativeKey(k)) return;
    BOOL had = (gRStripGhosts[k] != nil) || (gRStripGone[k] != nil) || (gRStripCards[k] != nil);
    [gRStripGhosts removeObjectForKey:k];
    [gRStripGone removeObjectForKey:k];
    [gRStripPics removeObjectForKey:k];
    [gRStripPicAt removeObjectForKey:k];
    for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:k]) DMRStripClearEntry(st);
    if (gRStripCards[k]) DMRStripCardGoes(k, NO);
    if (had && gRStripWindow && !gRStripWindow.hidden) DMRStripRelayout(YES);
}

// Close Window from the card's menu or VoiceOver: the window's red light's own way (DMForceQuitBundle: the window closes, the app ends -- the
// user's quit, so its card goes); a kept card is let go.
static void DMRStripCloseCard(NSString *k) {
    if (!k.length) return;
    DM_FEATURE_MARK("recent-strip-close");
    if (gRStripGhosts[k] || gRStripGone[k]) { [gRStripGhosts removeObjectForKey:k]; [gRStripGone removeObjectForKey:k]; [gRStripPics removeObjectForKey:k]; DMRStripCardGoes(k, NO); DMRStripRelayout(YES); return; }
    DMLog([NSString stringWithFormat:@"[recentstrip] Close Window on %@'s card", k]);
    if (DMRStripIsNativeKey(k)) { for (DMNativeWindow *nw in [gRStripGroups[k] copy]) [nw close]; DMRStripRelayout(YES); return; }   // (our own windows: each closes)
    DMForceQuitBundle(k);
}
// The card's menu (a held finger's release, a secondary click, two fingers on a trackpad, Control click): ours, beside the card, with the menus'
// keys and VoiceOver (DMMakeBarMenuPanel, DMAXMenuPanel): Bring Back (no swap), Close Window.
static void DMRStripCardMenu(DMRStripCard *c, NSString *how) {
    if (!c.key.length || gRStripShown == MSBDRStripHidden || c.landing || c.going) return;
    if (!gMenuWindow && !DMCtorSkip("menuwin")) DMCreateMenuWindow();   // (our menus' window, as every menu of ours: above the strip)
    UIView *host = gMenuWindow ? DMMenuHost() : nil;
    if (!host || DMGARefuses(@"menu")) return;
    NSString *k = [c.key copy], *name = DMRStripIsNativeKey(k) ? MSBDShownOwnApp([k substringFromIndex:7]) : (DMCall(DMProxyForBundle(k), @"localizedName") ?: k);
    NSArray<DMNativeWindow *> *members = DMRStripIsNativeKey(k) ? [gRStripGroups[k] copy] : nil;
    NSMutableArray *items = [NSMutableArray arrayWithObject:[[DMRow alloc] initWithTitle:members.count > 1 ? @"Bring Back All" : @"Bring Back" enabled:YES handler:DMCloseThen(^{ DMRStripCard *x = gRStripCards[k]; if (x) DMRStripPick(x, YES, @"the card's Bring Back"); })]];
    if (members.count > 1) {   // (each of its windows by name: back alone, no swap, as a Mac's pile's pick)
        [items addObject:[NSNull null]];
        for (DMNativeWindow *nw in members) {
            __weak DMNativeWindow *wnw = nw;
            [items addObject:[[DMRow alloc] initWithTitle:nw.title.length ? nw.title : name enabled:YES handler:DMCloseThen(^{ DMNativeWindow *x = wnw; if (x && DMRStripHiddenByUs(x)) { DM_FEATURE_MARK("recent-strip-pile-pick"); [x show]; } })]];
        }
        [items addObject:[NSNull null]];
    }
    [items addObject:[[DMRow alloc] initWithTitle:members.count > 1 ? @"Close Windows" : @"Close Window" enabled:YES handler:DMCloseThen(^{ DMRStripCloseCard(k); })]];
    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    CGRect anchor = [host convertRect:DMRStripCardScreenRect(c) fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    UIView *panel = DMMakeBarMenuPanel(items, host, anchor);
    CGRect pf = panel.frame, hb = host.bounds;
    pf.origin.x = gRStripRight ? CGRectGetMinX(anchor) - pf.size.width - 8.0 : CGRectGetMaxX(anchor) + 8.0;   // (beside the card, on the desktop's side)
    pf.origin.y = MAX(CGRectGetMinY(hb) + 4.0, MIN(CGRectGetMinY(anchor), CGRectGetMaxY(hb) - pf.size.height - 4.0));
    panel.frame = pf;
    [o addSubview:panel];
    DMAXMenuPanel(panel, [NSString stringWithFormat:@"%@ window", name]);
    panel.alpha = 0.0;
    [UIView animateWithDuration:0.10 animations:^{ panel.alpha = 1.0; }];
    DMRStripTouched();
    DM_FEATURE_MARK("recent-strip-card-menu");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@'s card menu (%@)", k, how]);
}
// The keys while Window > Show Recent Windows brought the strip out (the keyboard's focus held for it, as for our own windows: FocusLock.h): Up and
// Down move the selection (the rules' MSBDRStripKeyStep, an accent ring on the card), Return picks it (a swap), Escape ends the reveal. From
// SpringBoard's own presses (StatusBar.x DMOverlayPressesBegan).
static void DMRStripKeySelShow(void) {
    for (NSUInteger i = 0; i < gRStripItems.count; i++) {
        DMRStripCard *c = gRStripCards[gRStripItems[i]];
        if (!c) continue;
        BOOL sel = (int)i == gRStripKeySel && gRStripFocusLock, hc = UIAccessibilityDarkerSystemColorsEnabled();
        c.pic.layer.borderWidth = sel ? 3.0 : (hc ? 1.0 : 0.0);
        if (sel) c.pic.layer.borderColor = [UIColor systemBlueColor].CGColor;
        else if (hc) c.pic.layer.borderColor = [UIColor colorWithWhite:[UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? 1.0 : 0.0 alpha:0.45].CGColor;
    }
}
static void DMRStripKeysTake(BOOL take) {
    if (take == (gRStripFocusLock != nil)) return;
    if (take) {
        if (!DMHardwareKeyboardAttached() || !gRStripWindow.windowScene) return;
        DMInstallOverlayEsc();   // (SpringBoard's presses: where the strip's keys are read)
        NSString *how = nil;
        gRStripFocusLock = MSBDFocusLock(gRStripWindow.windowScene, @"MacStatusBar Recent Windows Strip", &how);
        gRStripKeySel = -1;
        DMLog([NSString stringWithFormat:@"[recentstrip] the keys: %@", gRStripFocusLock ? @"Up, Down, Return, Escape" : @"no focus to hold"]);
    } else {
        id l = gRStripFocusLock; gRStripFocusLock = nil; gRStripKeySel = -1;
        MSBDFocusUnlock(l);
        DMRStripKeySelShow();
    }
}
__attribute__((noinline)) static BOOL DMRStripKeys(NSSet<UIPress *> *presses) {
    if (!gRStripFocusLock || gRStripReveal != MSBDRStripRevealMenu) return NO;
    for (UIPress *p in presses) {
        UIKeyboardHIDUsage code = p.key.keyCode;
        if (code == UIKeyboardHIDUsageKeyboardDownArrow || code == UIKeyboardHIDUsageKeyboardUpArrow) {
            gRStripKeySel = MSBDRStripKeyStep(gRStripKeySel, (int)gRStripItems.count, code == UIKeyboardHIDUsageKeyboardDownArrow ? 1 : -1);
            DMRStripTouched(); DMRStripKeySelShow();
            return YES;
        }
        if (code == UIKeyboardHIDUsageKeyboardReturnOrEnter || code == UIKeyboardHIDUsageKeypadEnter) {
            DMRStripCard *c = gRStripKeySel >= 0 && gRStripKeySel < (int)gRStripItems.count ? gRStripCards[gRStripItems[(NSUInteger)gRStripKeySel]] : nil;
            if (c) DMRStripPick(c, NO, @"Return");
            return YES;
        }
        if (code == UIKeyboardHIDUsageKeyboardEscape) { DMRStripRevealEnd(@"Escape"); DMRStripTick(); return YES; }
    }
    return NO;
}

// ---- a waiting window whose window went, and the switch turned off ----
// A window of the list that went since the last look (no window of its app on any desktop, not back on this one): its card waits
// kMSBDRStripGoneWait, then stays as a kept card when iPadOS ended its app (memory, a time-out), or goes (the user's quit, a crash: StatusBar.x's exit
// notes). A kept card goes once its app has a window again or is open full screen.
static void DMRStripGoneStep(CFTimeInterval now) {
    NSMutableDictionary<NSString *, NSDictionary *> *seen = [NSMutableDictionary dictionary];
    for (NSString *k in gRStripList) {
        UIView *st = gRStripStageOf[k]; double at = 0; int why = 0;
        if (st && DMRStripEntryOf(st, &at, &why)) seen[k] = @{ @"at": @(at), @"why": @(why), @"place": DMRStripPlaceOf(st) };
    }
    NSSet<NSString *> *anywhere = nil;
    for (NSString *k in gRStripLastSeen) {
        if (seen[k] || gRStripStageOf[k] || gRStripGone[k] || gRStripGhosts[k] || gRStripLeaving[k]) continue;   // (still here, back on the desktop, picked)
        if (!anywhere) { NSMutableSet *a = [NSMutableSet set]; for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length) [a addObject:b]; } anywhere = a; }
        if ([anywhere containsObject:k]) continue;   // (its window is on another desktop now)
        NSMutableDictionary *g = [gRStripLastSeen[k] mutableCopy]; g[@"since"] = @(now);
        if (!gRStripGone) gRStripGone = [NSMutableDictionary dictionary];
        gRStripGone[k] = g;
    }
    gRStripLastSeen = seen;
    NSString *fullScreen = [DMFrontApp() bundleIdentifier] ?: @"";
    for (NSDictionary<NSString *, NSDictionary *> *set in @[gRStripGone ?: @{}, gRStripGhosts ?: @{}]) {
        for (NSString *k in [set allKeys]) {
            BOOL quit = [gAppsEndedByQuit containsObject:k], crashed = [gAppsEndedInCrash containsObject:k];
            BOOL back = gRStripStageOf[k] != nil || [k isEqualToString:fullScreen];
            double since = set == gRStripGone ? now - [set[k][@"since"] doubleValue] : 1e9;
            MSBDRStripGone step = MSBDRStripGoneStep(since, [gAppsQuitting containsObject:k], quit, crashed, back);
            if (step == MSBDRStripGoneWait || (step == MSBDRStripGoneKeep && set == gRStripGhosts)) continue;
            NSDictionary *g = set[k];
            [gRStripGone removeObjectForKey:k]; [gRStripGhosts removeObjectForKey:k];
            if (step == MSBDRStripGoneKeep) {
                if (!gRStripGhosts) gRStripGhosts = [NSMutableDictionary dictionary];
                gRStripGhosts[k] = @{ @"at": g[@"at"] ?: @(kMSBDRStripSeedAt), @"why": g[@"why"] ?: @(MSBDRStripWhySeeded), @"place": g[@"place"] ?: [NSValue valueWithCGRect:CGRectNull] };
                DM_FEATURE_MARK("recent-strip-kept-card");
                DMLog([NSString stringWithFormat:@"[recentstrip] %@: its window went while it waited (its app ended by iPadOS): its card stays, a pick opens it again", k]);
                continue;
            }
            if (!back) { [gRStripPics removeObjectForKey:k]; [gRStripPicAt removeObjectForKey:k]; }
            DMLog([NSString stringWithFormat:@"[recentstrip] %@: its card goes (%@)", k, back ? @"its app has a window again" : crashed ? @"its app crashed" : @"the app was quit"]);
        }
    }
}
// Settings: the switch turned off (StatusBar.x DMLoadPrefs, before it takes the new value). The windows of this desktop that went in by a swap
// or a drag come back to the desktop (behind the window in front, each out of its card), the ones the user minimized stay minimized (their Dock
// icons bring them back). Every window's entry goes, on every desktop (the state file carries none).
__attribute__((noinline)) static void DMRStripSwitchedOff(void) {
    if (gDMInCtor) return;   // (never inside a constructor: the prefs' first load runs there, the strip never on before it; no UIKit there)
    if (!DMRStripOn()) return;
    NSUInteger back = 0;
    for (UIView *st in [DMAerialStages() copy]) {
        double at = 0; int why = 0;
        if (!DMRStripEntryOf(st, &at, &why) || !DMRStripOffDesktop(st) || !MSBDRStripBackAtOff(why)) continue;
        NSString *b = DMStageBundle(st);
        back++;
        DMFitShownAgain(b);   // (the tiles laid out with it first, as any way back of a minimized window, 1.8.8 H2)
        Class mwc = objc_getClass("AXWindowView");
        if (mwc && [st isKindOfClass:mwc]) { objc_setAssociatedObject(st, kMinimizedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); DMRestoreAnimate(st); }
        else DMRestoreStage(st);
    }
    for (DMNativeWindow *nw in [gNativeWindows copy]) {   // (our own windows the same way)
        double at = 0; int why = 0;
        BOOL backNow = DMRStripEntryOf(nw, &at, &why) && DMRStripHiddenByUs(nw) && MSBDRStripBackAtOff(why);
        DMRStripClearEntry(nw);
        if (backNow) { back++; [nw show]; }
    }
    for (UIView *st in DMAerialStagesAll()) DMRStripClearEntry(st);
    DMLog([NSString stringWithFormat:@"[recentstrip] switched off: %lu window(s) that went in by a swap or a drag back on the desktop, the minimized ones stay minimized", (unsigned long)back]);
    DMRStripReset(@"switched off");
}
// The windows' state file (StatusBar.x DMSaveWindowState: a minimized window's entry, so a respring keeps the order; nothing with the switch off)
// and its way back (DMRestoreStep: before the restore minimizes the window again, as its pending entry).
__attribute__((noinline)) static NSDictionary *DMRStripSavedEntry(UIView *st) {
    double at = 0; int why = 0;
    if (!DMRStripOn() || !DMRStripEntryOf(st, &at, &why) || !isfinite(at)) return nil;
    return @{ @"stripAt": @(at), @"stripWhy": @(why) };
}
__attribute__((noinline)) static void DMRStripRestoreEntry(UIView *st, NSDictionary *saved) {
    double at = 0; int why = 0;
    if (!st || !DMRStripOn() || ![saved isKindOfClass:[NSDictionary class]] || !MSBDRStripSavedEntry(saved[@"stripAt"], saved[@"stripWhy"], &at, &why)) return;
    objc_setAssociatedObject(st, kRStripPendingKey, @[@(at), @(why)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSDictionary<NSString *, NSArray<NSString *> *> *DMRStripGroupPics(void) {   // (our own windows' cards: each one's windows' picture keys, most recent first)
    NSMutableDictionary<NSString *, NSArray<NSString *> *> *g = [NSMutableDictionary dictionaryWithCapacity:gRStripGroups.count];
    for (NSString *k in gRStripGroups) {
        NSMutableArray<NSString *> *keys = [NSMutableArray array];
        for (DMNativeWindow *w in gRStripGroups[k]) [keys addObject:DMRStripNativePicKey(w)];
        g[k] = keys;
    }
    return g;
}
static void DMRStripMemoryWarning(void) {   // (the pictures no card shows go; their cards come back with the icon until pictured again)
    NSSet<NSString *> *shown = MSBDRStripPicsFor(gRStripItems ?: @[], gRStripItems.count, DMRStripGroupPics());   // (a card of our own windows: its stack's)
    NSUInteger n = 0;
    for (NSString *k in [gRStripPics allKeys]) if (![shown containsObject:k]) { [gRStripPics removeObjectForKey:k]; [gRStripPicAt removeObjectForKey:k]; n++; }
    if (n) DMLog([NSString stringWithFormat:@"[recentstrip] a memory warning: %lu picture(s) no card shows let go", (unsigned long)n]);
}

// ---- the step ----
static BOOL DMRStripAssistive(void) { return DMAXRunning(); }   // (VoiceOver, Switch Control, Full Keyboard Access: no reveal ends by time)
// What the step reads, as one number (the rules' MSBDRStripSigMix): the screen, the Dock, the menu bar's line, the windows' level, the calm, the
// front app, the strip's own state, and each window's place, size, shown and hidden marks, ours too. No allocation of its own: the windows are the
// watcher's list of this tick (DMAerialStages, kept for the tick on Aerial and MilkyWay4).
static uint64_t DMRStripRestSig(void) {
    uint64_t h = 1469598103934665603ull;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    h = MSBDRStripSigMix(h, ((uint64_t)llround(sc.width * 4.0) << 32) ^ (uint64_t)llround(sc.height * 4.0));
    h = MSBDRStripSigMix(h, ((uint64_t)gDMDockGen << 32) ^ (uint64_t)gDMDockPlaceGen);
    h = MSBDRStripSigMix(h, ((uint64_t)llround(DMTopLimit() * 4.0) << 32) ^ (uint64_t)llround(DMDesiredWindowLevel() * 4.0));
    h = MSBDRStripSigMix(h, (uint64_t)(DMRStripCalm() ? 1 : 0) | ((uint64_t)gRStripShown << 1) | ((uint64_t)gRStripDropTarget << 3) | ((uint64_t)gDMPointerAttached << 4)
                            | ((uint64_t)(gNativeLayer && !gNativeLayer.hidden) << 5) | ((uint64_t)gRStripReveal << 6) | ((uint64_t)gRStripHomeBand << 10));
    h = MSBDRStripSigMix(h, (uint64_t)(uintptr_t)(__bridge void *)DMFrontApp());
    h = MSBDRStripSigMix(h, (uint64_t)DMMSWCurId());   // (the Mac Switcher's desktop: our own minimized windows wait in their own desktop's strip)
    for (UIView *st in DMAerialStages()) {
        CGRect f = st.frame;
        h = MSBDRStripSigMix(h, (uint64_t)(uintptr_t)(__bridge void *)st);
        h = MSBDRStripSigMix(h, ((uint64_t)(llround(f.origin.x) & 0xffff) << 48) ^ ((uint64_t)(llround(f.origin.y) & 0xffff) << 32) ^ ((uint64_t)(llround(f.size.width) & 0xffff) << 16) ^ (uint64_t)(llround(f.size.height) & 0xffff));
        h = MSBDRStripSigMix(h, (uint64_t)(st.hidden ? 1 : 0) | (st.alpha > 0.05 ? 2 : 0) | (DMStageMinimized(st) ? 4 : 0) | (DMRStripHiddenByUs(st) ? 8 : 0)
                                | ([objc_getAssociatedObject(st, kStageClosingKey) boolValue] ? 16 : 0) | (objc_getAssociatedObject(st, kRStripAtKey) ? 32 : 0));
    }
    for (DMNativeWindow *nw in gNativeWindows) {
        CGRect f = nw.frame;
        h = MSBDRStripSigMix(h, ((uint64_t)(llround(f.origin.x) & 0xffff) << 48) ^ ((uint64_t)(llround(f.origin.y) & 0xffff) << 32) ^ ((uint64_t)(llround(f.size.width) & 0xffff) << 16) ^ (uint64_t)(llround(f.size.height) & 0xffff));
        h = MSBDRStripSigMix(h, (uint64_t)(nw.hidden ? 1 : 0) | (nw.alpha > 0.05 ? 2 : 0) | (nw.dm_wasMinimized ? 4 : 0) | (objc_getAssociatedObject(nw, kRStripAtKey) ? 8 : 0));
    }
    return h;
}
// The rules' answer for what the last look read (laid: cards or a drop target laid out; covered: the cover now), applied at once: the tick's, a
// drag's, a flight's.
static MSBDRStripShow DMRStripApplyShow(BOOL laid, BOOL covered, NSString *why) {
    MSBDRStripState s = { 1, laid ? (int)gRStripItems.count + (DMRStripDragHolds() ? 1 : 0) : 0, gRStripCalmNow, gRStripFrontNow, gRStripAnyShown, covered, gRStripReveal != 0, gRStripHomeBand, gRStripDropTarget };   // (a card dragged out counts)
    gRStripMayRevealNow = MSBDRStripMayReveal(s);
    MSBDRStripShow show = MSBDRStripShowFor(s);
    DMRStripShowAs(show, why ?: (!gRStripList.count && !gRStripDropTarget ? @"nothing to show" : !gRStripCalmNow ? @"something is over the windows" : !gRStripFrontNow ? @"the windows are behind a full-screen app"
                                : !laid ? @"nothing to show" : gRStripDropTarget ? @"a window dragged to its edge" : !gRStripAnyShown ? @"no window on screen" : covered && !gRStripReveal ? @"a window covers it"
                                : gRStripReveal == MSBDRStripRevealPointer ? @"the pointer at the edge" : gRStripReveal == MSBDRStripRevealMenu ? @"Window > Show Recent Windows"
                                : gRStripReveal == MSBDRStripRevealFlight ? @"a window flew in" : @"the desktop is free"));
    return show;
}
static BOOL DMRStripTickNeeded(void) { return MSBDRStripTickNeeded(DMRStripOn(), gRStripActive); }
__attribute__((noinline)) static void DMRStripTick(void) {
    if (!DMRStripOn()) {
        if (gRStripActive) {
            gRStripWaiting = 0;   // (switched off: the band goes, and a strip switched on again starts from its own look)
            DMRStripHomeBandStep();
            if ((gRStripWindow && !gRStripWindow.hidden) || gRStripCards.count || gRStripPics.count || gRStripGhosts.count || gRStripSysHover) DMRStripReset(@"switched off, or not this engine");
            if (!gRStripHomeBand && !(gRStripHomeRoom > 0.0)) gRStripActive = NO;
        }
        return;
    }
    gRStripActive = YES;
    if (gRStripDragWin || gRStripDropTarget) DMRStripDragLetGo(CACurrentMediaTime());   // (before the rest's test: with its last window gone too)
    gRStripTicks++;
    BOOL none = !DMWindowWorkNeeded() && !gRStripGhosts.count && !gRStripGone.count && !gNativeWindows.count;
    if (none) gRStripWaiting = 0;   // (no window at all: none waits in it)
    DMRStripHomeBandStep();   // (the Home Screen's band: a few numbers while it has a card or a band to take away, nothing read while empty; handed on only when it changes)
    if (none) { gRStripStageOf = nil; DMRStripShowAs(MSBDRStripHidden, @"no window"); DMRStripSysHoverUpdate(NO); return; }
    CFTimeInterval now = CACurrentMediaTime();
    static CFTimeInterval lockedAt = 0;   // (with the strip on screen and a picture in it, every 2 s; nothing on iPadOS 15 to 17, which lock no app)
    if (gRStripPics.count && gRStripShown != MSBDRStripHidden && now - lockedAt > 2.0 && MSBDHACanLock()) { lockedAt = now; DMRStripDropProtected(); }
    // (nothing at rest: the look is skipped while nothing it reads changed and nothing time-bound waits -- the rules' MSBDRStripTickWorks)
    static uint64_t lastSig = 0;
    uint64_t sig = DMRStripRestSig();
    // (a reveal is time-bound only as the rules' MSBDRStripRevealTimed say: a pointer held in the band, or the Window menu's or the handle's under
    //  VoiceOver or Switch Control, waits for an event -- the step rests meanwhile; before, every tick worked for as long as the pointer stayed there)
    BOOL menuLike = gRStripReveal == MSBDRStripRevealMenu || gRStripReveal == MSBDRStripRevealHandle;
    BOOL timed = MSBDRStripRevealTimed(gRStripReveal, gRStripPointerOutAt > 0, menuLike && DMRStripAssistive()) || gRStripPointerOutAt > 0 || gRStripGone.count || gRStripPicDue.count
                 || gRStripLeavingAt.count || gRStripRelaunch.count || gRStripDragWin || gRStripCardDrag;
    if (!MSBDRStripTickWorks(sig != lastSig, timed)) return;
    lastSig = sig;
    gRStripWorkTicks++;
    for (NSString *k in [gRStripLeavingAt allKeys]) if (now - [gRStripLeavingAt[k] doubleValue] > 1.5) { [gRStripLeaving removeObjectForKey:k]; [gRStripLeavingAt removeObjectForKey:k]; }   // (a pick that did not take)
    for (NSString *k in [gRStripRelaunch allKeys]) if (now >= [gRStripRelaunch[k][@"due"] doubleValue]) { CGRect f = [gRStripRelaunch[k][@"place"] CGRectValue]; [gRStripRelaunch removeObjectForKey:k]; DMRStripRelaunchNow(k, f); }
    BOOL laid = DMRStripRelayout(gRStripShown != MSBDRStripHidden);
    DMRStripGoneStep(now);
    // the picture of a window that left the front (a burst pictures only the one in front: the windows behind keep this one)
    NSString *front = DMRStripFrontNow(), *was = gRStripFront;
    if (![front isEqualToString:was]) {
        if (was.length && DMRStripStageOnScreen(gRStripStageOf[was])) { if (!gRStripPicDue) gRStripPicDue = [NSMutableDictionary dictionary]; gRStripPicDue[was] = @(now + 0.6); }
        gRStripFront = [front copy];
    }
    BOOL calmForPic = !DMSwitcherVisible() && !gMSWOpen && !gMSWClosing && DMMSWSessionIdle() && !DMWinCardBusy();
    for (NSString *k in [gRStripPicDue allKeys]) {
        if ([gRStripPicDue[k] doubleValue] > now) continue;
        UIView *st = gRStripStageOf[k];
        if (st && !calmForPic) continue;   // (asked again at the next tick)
        [gRStripPicDue removeObjectForKey:k];
        if (DMRStripStageOnScreen(st) && ![k isEqualToString:front]) DMRStripPicture(st, k, @"it left the front");
    }
    // (pictures kept: the list's cards and 3 more down it, and the 6 newest of windows on screen, for a burst; none of a window that went)
    if (gRStripPics.count > (NSUInteger)kMSBDRStripMax) {
        NSMutableArray<NSString *> *onScreen = [NSMutableArray array];
        for (NSString *k in gRStripPics) if (DMRStripStageOnScreen(gRStripStageOf[k])) [onScreen addObject:k];
        [onScreen sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [gRStripPicAt[b] compare:gRStripPicAt[a] ?: @0]; }];
        NSSet<NSString *> *recent = [NSSet setWithArray:[onScreen subarrayWithRange:NSMakeRange(0, MIN(onScreen.count, (NSUInteger)kMSBDRStripMax))]];
        NSSet<NSString *> *cards = MSBDRStripPicsFor(gRStripList, gRStripItems.count + kMSBDRStripPicKeepMore, DMRStripGroupPics());   // (a card of our own windows: its stack's)
        for (NSString *k in [gRStripPics allKeys]) {
            if ([cards containsObject:k] || [recent containsObject:k]) continue;
            [gRStripPics removeObjectForKey:k]; [gRStripPicAt removeObjectForKey:k];
        }
    }
    BOOL covered = DMRStripCoveredNow(laid);
    // the reveals' ends (the rules': the pointer's, the Window menu's, a flight's peek)
    if (gRStripReveal && MSBDRStripRevealEnds(gRStripReveal, now - gRStripTouchedAt, gRStripPointerOutAt > 0 ? now - gRStripPointerOutAt : 0, DMRStripAssistive()))
        DMRStripRevealEnd(gRStripReveal == MSBDRStripRevealPointer ? @"the pointer moved away" : gRStripReveal == MSBDRStripRevealFlight ? @"the window landed" : @"untouched for 6 s");
    if (gRStripReveal == MSBDRStripRevealPointer && !gDMPointerAttached) DMRStripRevealEnd(@"the pointer went");
    if (gRStripReveal && (!gRStripCalmNow || !gRStripFrontNow || !laid)) DMRStripRevealEnd(@"the windows went, or something came over them");
    MSBDRStripShow show = DMRStripApplyShow(laid, covered, nil);
    DMRStripHandleUpdate();
    if (show != MSBDRStripHidden && gRStripWindow && !gRStripWindow.hidden) {   // (the windows' level moved: a full-screen app came or went)
        CGFloat level = DMDesiredWindowLevel() + 0.5;
        if (fabs(gRStripWindow.windowLevel - level) > 0.01) gRStripWindow.windowLevel = level;
    }
    DMRStripSysHoverUpdate(gDMPointerAttached && (gRStripMayRevealNow || gRStripReveal == MSBDRStripRevealPointer));
}

// ---- the pointer ----
// The pointer's place from SpringBoard's system gestures window of the iPad (every pointer move on that display reaches it): at the strip's edge
// while it stepped aside, it comes out; past the band, its reveal ends a moment later. Only while wanted: a trackpad or mouse attached and the
// strip stepped aside with something to show, or out by the pointer.
static void DMRStripSysHoverSeen(UIHoverGestureRecognizer *g) {
    UIView *v = g.view;
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    CFTimeInterval now = CACurrentMediaTime();
    if (!inside) { if (gRStripReveal == MSBDRStripRevealPointer && !gRStripPointerOutAt) gRStripPointerOutAt = now; return; }
    UIScreen *s = [UIScreen mainScreen];
    CGPoint p = [v convertPoint:[g locationInView:v] toCoordinateSpace:s.coordinateSpace];
    if (gRStripReveal == MSBDRStripRevealPointer) {
        if (MSBDRStripPointerLeft(p.x, gRStripBand, gRStripRight)) { if (!gRStripPointerOutAt) gRStripPointerOutAt = now; }
        else gRStripPointerOutAt = 0;
        return;
    }
    if (!gRStripMayRevealNow || !MSBDRStripPointerAtEdge(p.x, s.bounds.size.width, gRStripRight)) return;
    if (p.y < gRStripSpan.y - 40.0 || p.y > MSBDRMaxY(gRStripSpan) + 40.0) return;   // (at the edge beside the cards, not in the corners)
    gRStripReveal = MSBDRStripRevealPointer; gRStripPointerOutAt = 0;
    DM_FEATURE_MARK("recent-strip-reveal-pointer");
    DMLog(@"[recentstrip] the pointer at the edge: the strip comes out");
    DMRStripTick();
}
static void DMRStripSysHoverUpdate(BOOL want) {
    UIWindow *w = gRStripSysHoverWindow;
    if (want && gRStripSysHover && w && !w.hidden) return;
    if (!want) {
        if (gRStripSysHover) { [gRStripSysHover.view removeGestureRecognizer:gRStripSysHover]; gRStripSysHover = nil; gRStripSysHoverWindow = nil; }
        return;
    }
    if (gRStripSysHover) { [gRStripSysHover.view removeGestureRecognizer:gRStripSysHover]; gRStripSysHover = nil; }
    for (UIWindow *x in DMAllWindows()) {
        if (x.screen != [UIScreen mainScreen] || ![NSStringFromClass([x class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
        UIHoverGestureRecognizer *h = [[DMPtrHoverRecognizer alloc] initWithTarget:[DMRStripTarget shared] action:@selector(sysHover:)];
        h.cancelsTouchesInView = NO; h.delaysTouchesBegan = NO; h.delaysTouchesEnded = NO;
        [x addGestureRecognizer:h];
        gRStripSysHover = h; gRStripSysHoverWindow = x;
        return;
    }
    static BOOL told = NO;   // (said once)
    if (!told) { told = YES; DMLog(@"[recentstrip] no system gestures window on the iPad's screen: the pointer at the edge cannot bring the strip out (Window > Show Recent Windows can)"); }
}

// ---- the Window menu's rows ----
// The handle tapped or swiped toward the desktop: the strip comes out over the windows (the rules' end: 6 s untouched, never while VoiceOver or
// Switch Control run).
static void DMRStripHandleReveal(NSString *why) {
    if (!DMRStripOn() || !gRStripMayRevealNow) return;
    gRStripReveal = MSBDRStripRevealHandle; DMRStripTouched();
    DM_FEATURE_MARK("recent-strip-reveal-handle");
    DMLog([NSString stringWithFormat:@"[recentstrip] %@: the strip comes out", why]);
    DMRStripTick();
}
// Window > Show Recent Windows: offered while the strip has stepped aside with something to show.
__attribute__((noinline)) static BOOL DMRStripMenuOffered(void) { return DMRStripOn() && gRStripMayRevealNow && gRStripItems.count > 0; }
__attribute__((noinline)) static void DMRStripMenuReveal(void) {
    if (!DMRStripOn() || !gRStripMayRevealNow) return;
    gRStripReveal = MSBDRStripRevealMenu; DMRStripTouched();
    DM_FEATURE_MARK("recent-strip-reveal-menu");
    DMLog(@"[recentstrip] Window > Show Recent Windows: the strip comes out");
    DMRStripTick();
    if (gRStripReveal == MSBDRStripRevealMenu) DMRStripKeysTake(YES);   // (Up, Down, Return, Escape)
}
// Window > Move to Strip: the window in front into the strip (with the switch on that is what Command-M and the yellow light do: DMMinimizeActiveApp),
// offered while a window of the engine is focused in front.
__attribute__((noinline)) static BOOL DMRStripMoveOffered(void) { BOOL ours = NO; return DMRStripOn() && DMRStripFrontWindow(&ours) != nil; }

// ---- debug (rstrip: the state, read-only; rstrip_reveal: as the Window menu's row; rstrip_edge: as the pointer at the edge; rstrip_pick_<n>: a
// tap on the nth card; rstrip_shiftpick_<n>: the same with Shift) ----
__attribute__((noinline)) static BOOL DMRStripTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"rstrip"]) {
        NSMutableString *t = [NSMutableString stringWithFormat:@"[rstrip] on %d (pref %d), shown %d, reveal %d, may reveal %d, front %@, list %@, items %@, band {%.0f, %.0f, %.0f, %.0f}, cards' part {%.0f, %.0f, %.0f, %.0f}, right %d, entries",
            DMRStripOn(), gRStripPref, (int)gRStripShown, gRStripReveal, gRStripMayRevealNow, gRStripFront.length ? gRStripFront : @"none", [gRStripList componentsJoinedByString:@" "],
            [gRStripItems componentsJoinedByString:@" "], gRStripBand.x, gRStripBand.y, gRStripBand.w, gRStripBand.h, gRStripSpan.x, gRStripSpan.y, gRStripSpan.w, gRStripSpan.h, gRStripRight];
        double clock = DMRStripClock();
        for (NSString *k in gRStripList) { double at = 0; int why = 0; if (DMRStripEntryOf(gRStripStageOf[k], &at, &why)) [t appendFormat:@" %@ %.1f s ago (why %d)", k, clock - at, why]; }
        [t appendFormat:@"; kept cards %@, deciding %@; pictures", [gRStripGhosts.allKeys componentsJoinedByString:@" "], [gRStripGone.allKeys componentsJoinedByString:@" "]];
        for (NSString *k in gRStripPics) [t appendFormat:@" %@ %.0fx%.0f %.0f s", k, gRStripPics[k].bounds.size.width, gRStripPics[k].bounds.size.height, CACurrentMediaTime() - [gRStripPicAt[k] doubleValue]];
        [t appendFormat:@"; window %@ level %.1f hidden %d; system hover %@; ticks %u, work ticks %u, layouts %u, pictures taken %u", gRStripWindow ? @"made" : @"none", gRStripWindow.windowLevel, gRStripWindow.hidden,
            gRStripSysHover ? @"on" : @"off", gRStripTicks, gRStripWorkTicks, gRStripLayouts, gRStripPicsTaken];
        [t appendFormat:@"; home band %d room %.0f right %d, waiting %d, band hand-ons %u", gRStripHomeBand, gRStripHomeRoom, gRStripHomeRight, gRStripWaiting, gRStripBandHandOns];
        DMLog(t);
        return YES;
    }
    if ([cmd isEqualToString:@"rstrip_reveal"]) { DMRStripMenuReveal(); return YES; }
    if ([cmd isEqualToString:@"rstrip_edge"]) {
        if (gRStripMayRevealNow) { gRStripReveal = MSBDRStripRevealPointer; gRStripPointerOutAt = 0; DMLog(@"[rstrip] as the pointer at the edge"); DMRStripTick(); }
        else DMLog(@"[rstrip] the strip has not stepped aside: nothing to bring out");
        return YES;
    }
    BOOL shift = [cmd hasPrefix:@"rstrip_shiftpick_"];
    if ([cmd hasPrefix:@"rstrip_pick_"] || shift) {
        NSInteger i = [[cmd substringFromIndex:shift ? 17 : 12] integerValue];
        NSString *k = i >= 0 && i < (NSInteger)gRStripItems.count ? gRStripItems[(NSUInteger)i] : nil;
        DMRStripCard *c = k ? gRStripCards[k] : nil;
        if (c) DMRStripPick(c, shift, shift ? @"the debug Shift pick" : @"the debug pick"); else DMLog([NSString stringWithFormat:@"[rstrip] no card %ld", (long)i]);
        return YES;
    }
    return NO;
}

// ==== MacSwitcherButton.h (moved from statusbar/MacSwitcherButton.h) =================================================================================
// MacSwitcherButton.h -- the Home button with the Mac Switcher on (iPads with a Home button, like the iPad Pro 9.7"), included into StatusBar.x
// right after MacSwitcher.h. The owner's rule: iPadOS's own App Switcher never appears while the Mac Switcher is on, and Home stays Home.
//  - A DOUBLE press opens the Mac Switcher (or closes it when it is open) instead of iPadOS's App Switcher: SpringBoard's own double-press handler
//    (SBUIController), taken over only while the Mac Switcher is on, nothing is over the screen (Lock Screen, Control Center) and iPadOS's
//    switcher is not already showing or asked for from the Apple menu (a press then closes it, as always).
//  - A SINGLE press while the view is open closes the view first; SpringBoard then does what it always does (the Home Screen).
//  - Home by any other way while the view is open (the Home gesture, an app quitting): the view goes too (DMMSWHomeTick), as iPadOS's switcher
//    goes when the Home Screen comes.
// Every hook is installed only on a method whose exact type encoding matches (DMMSWHasMethod), has a re-entry guard, and asks the Settings switch
// at each press (debug builds also the test flag /tmp/msb-noswitcher, as the gestures do).

static BOOL DMMSWButtonOff(void) { return !gMSWOn || DMTestFlag("/tmp/msb-noswitcher"); }
static NSString *gMSWDiagButton = @"-";   // (untested iPadOS: which Home button handlers were hooked, for the StatusBar diagnostic record)
static CFTimeInterval gMSWDoubleAt = 0;   // (the last double press we took: a single press right after it never closes the view it opens)
// A double press: the Mac Switcher instead (YES), or SpringBoard's own (NO).
static BOOL DMMSWHomeDoubleTakesOver(void) {
    static BOOL inside = NO;
    if (inside || DMMSWButtonOff() || DMCoverSheetShown() || DMControlCenterActive() || DMSwitcherVisible() || DMMSWStockOnce()) return NO;   // (iPadOS's switcher up or asked for from the menu: its press)
    inside = YES;
    gMSWDoubleAt = CACurrentMediaTime();
    DM_FEATURE_MARK("mac-switcher-home-button");
    DMLog(@"[macswitcher] Home button double press: the Mac Switcher, not iPadOS's App Switcher");
    dispatch_async(dispatch_get_main_queue(), ^{ DMMSWOpen(@"Home button double press"); });   // (after SpringBoard's button handling: a toggle)
    inside = NO;
    return YES;
}
// A single press: the open view closes first, then SpringBoard's own press (Home).
// (gMSWOwnHomeAt: the Home Screen asked for by the Mac Switcher itself while its view stays open -- a full-screen app dragged onto another desktop
//  goes Home through the same simulated press, MacSwitcher.h DMMSWOwnHome; that press is not the user's and does not close the view)
static void DMMSWHomeSingle(void) {
    static BOOL inside = NO;
    if (inside || DMMSWButtonOff() || !DMMSWIsOpen() || gMSWClosing || CACurrentMediaTime() - gMSWDoubleAt < 0.6 || CACurrentMediaTime() - gMSWOwnHomeAt < 1.0) return;
    inside = YES;
    DMLog(@"[macswitcher] Home button: the view closes (the Home press goes on)");
    DMMSWClose(nil, NO);
    inside = NO;
}

// ---- the hooks: one replacement per signature the handler has had (iPadOS 15: ...WithSourceType:; 16: ...ForWindowScene:(withSourceType:)) ----
// (a single press is also Home Minimizes Windows' Home -- HomeAway.h, StatusBar.x DMHomeAwayPress --, with the Mac Switcher on or off: what is
//  over the screen is read before SpringBoard's press handling, which closes it; not Cmd-H's press, the same one: StatusBar.x DMHomeFromKeys)
static BOOL (*o_MSWDoubleSceneSource)(id, SEL, id, long long);
static BOOL DMMSWDoubleSceneSource(id self, SEL _cmd, id scene, long long source) { return DMMSWHomeDoubleTakesOver() ? YES : o_MSWDoubleSceneSource(self, _cmd, scene, source); }
static BOOL (*o_MSWDoubleScene)(id, SEL, id);
static BOOL DMMSWDoubleScene(id self, SEL _cmd, id scene) { return DMMSWHomeDoubleTakesOver() ? YES : o_MSWDoubleScene(self, _cmd, scene); }
static BOOL (*o_MSWDoubleSource)(id, SEL, long long);
static BOOL DMMSWDoubleSource(id self, SEL _cmd, long long source) { return DMMSWHomeDoubleTakesOver() ? YES : o_MSWDoubleSource(self, _cmd, source); }
static BOOL (*o_MSWDoublePlain)(id, SEL);
static BOOL DMMSWDoublePlain(id self, SEL _cmd) { return DMMSWHomeDoubleTakesOver() ? YES : o_MSWDoublePlain(self, _cmd); }
static BOOL (*o_MSWSingleSceneSource)(id, SEL, id, long long);
static BOOL DMMSWSingleSceneSource(id self, SEL _cmd, id scene, long long source) { BOOL c = DMHomeAwayPressCovered(); DMMSWHomeSingle(); BOOL r = o_MSWSingleSceneSource(self, _cmd, scene, source); DMHomeAwayPress(r, c); return r; }
static BOOL (*o_MSWSingleScene)(id, SEL, id);
static BOOL DMMSWSingleScene(id self, SEL _cmd, id scene) { BOOL c = DMHomeAwayPressCovered(); DMMSWHomeSingle(); BOOL r = o_MSWSingleScene(self, _cmd, scene); DMHomeAwayPress(r, c); return r; }
static BOOL (*o_MSWSingleSource)(id, SEL, long long);
static BOOL DMMSWSingleSource(id self, SEL _cmd, long long source) { BOOL c = DMHomeAwayPressCovered(); DMMSWHomeSingle(); BOOL r = o_MSWSingleSource(self, _cmd, source); DMHomeAwayPress(r, c); return r; }
// (iPadOS 16.7.7: the source type is unsigned, B@:@Q -- read on the iPad 2)
static BOOL (*o_MSWDoubleSceneSourceU)(id, SEL, id, unsigned long long);
static BOOL DMMSWDoubleSceneSourceU(id self, SEL _cmd, id scene, unsigned long long source) { return DMMSWHomeDoubleTakesOver() ? YES : o_MSWDoubleSceneSourceU(self, _cmd, scene, source); }
static BOOL (*o_MSWSingleSceneSourceU)(id, SEL, id, unsigned long long);
static BOOL DMMSWSingleSceneSourceU(id self, SEL _cmd, id scene, unsigned long long source) { BOOL c = DMHomeAwayPressCovered(); DMMSWHomeSingle(); BOOL r = o_MSWSingleSceneSourceU(self, _cmd, scene, source); DMHomeAwayPress(r, c); return r; }
// (iPadOS 15.6.1: the single press is -handleHomeButtonSinglePressUpWithSourceType: with an unsigned source, B@:Q -- read on the M1; our own
//  Minimize reaches it through -[SpringBoard _simulateHomeButtonPressWithCompletion:])
static BOOL (*o_MSWSingleSourceU)(id, SEL, unsigned long long);
static BOOL DMMSWSingleSourceU(id self, SEL _cmd, unsigned long long source) { BOOL c = DMHomeAwayPressCovered(); DMMSWHomeSingle(); BOOL r = o_MSWSingleSourceU(self, _cmd, source); DMHomeAwayPress(r, c); return r; }

// Installed once, when the Mac Switcher or Home Minimizes Windows is first switched on (off: every replacement goes straight to SpringBoard's own).
// Each found handler is hooked (a variant can forward to another: the guards make that one action); none found = the presses stay iPadOS's own,
// logged.
static void DMMSWHookHomeButton(void) {
    static BOOL done = NO;
    if (done || (!gMSWOn && !gHomeMinimizes)) return;
    done = YES;
    Class ui = objc_getClass("SBUIController");
    typedef struct { const char *sel; const char *types; IMP repl; IMP *orig; } DMMSWButtonHook;
    DMMSWButtonHook hooks[] = {
        { "handleHomeButtonDoublePressDownForWindowScene:withSourceType:", "B@:@q", (IMP)DMMSWDoubleSceneSource, (IMP *)&o_MSWDoubleSceneSource },
        { "handleHomeButtonDoublePressDownForWindowScene:withSourceType:", "B@:@Q", (IMP)DMMSWDoubleSceneSourceU, (IMP *)&o_MSWDoubleSceneSourceU },
        { "handleHomeButtonDoublePressDownForWindowScene:", "B@:@", (IMP)DMMSWDoubleScene, (IMP *)&o_MSWDoubleScene },
        { "handleHomeButtonDoublePressDownWithSourceType:", "B@:q", (IMP)DMMSWDoubleSource, (IMP *)&o_MSWDoubleSource },
        { "handleHomeButtonDoublePressDown", "B@:", (IMP)DMMSWDoublePlain, (IMP *)&o_MSWDoublePlain },
        { "handleHomeButtonSinglePressUpForWindowScene:withSourceType:", "B@:@q", (IMP)DMMSWSingleSceneSource, (IMP *)&o_MSWSingleSceneSource },
        { "handleHomeButtonSinglePressUpForWindowScene:withSourceType:", "B@:@Q", (IMP)DMMSWSingleSceneSourceU, (IMP *)&o_MSWSingleSceneSourceU },
        { "handleHomeButtonSinglePressUpForWindowScene:", "B@:@", (IMP)DMMSWSingleScene, (IMP *)&o_MSWSingleScene },
        { "handleHomeButtonSinglePressUpWithSourceType:", "B@:q", (IMP)DMMSWSingleSource, (IMP *)&o_MSWSingleSource },
        { "handleHomeButtonSinglePressUpWithSourceType:", "B@:Q", (IMP)DMMSWSingleSourceU, (IMP *)&o_MSWSingleSourceU },
    };
    NSMutableArray *in = [NSMutableArray array], *other = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(hooks) / sizeof(hooks[0]); i++) {
        NSString *sel = @(hooks[i].sel);
        Method m = ui ? class_getInstanceMethod(ui, NSSelectorFromString(sel)) : NULL;
        if (!m) continue;
        if (!DMMSWHasMethod(ui, sel, @(hooks[i].types))) { [other addObject:sel]; continue; }
        MSHookMessageEx(ui, NSSelectorFromString(sel), hooks[i].repl, hooks[i].orig);
        [in addObject:sel];
    }
    [other removeObjectsInArray:in];   // (the same selector is listed once per signature it has had)
    other = [[NSOrderedSet orderedSetWithArray:other].array mutableCopy];
    for (NSUInteger i = 0; i < other.count; i++) other[i] = [NSString stringWithFormat:@"%@ (%s)", other[i], method_getTypeEncoding(class_getInstanceMethod(ui, NSSelectorFromString(other[i])))];
    {   // (diagnostics: each hooked handler by its short name -- "double", "doubleScene", ... -- and how many were left alone)
        NSMutableArray *shortNames = [NSMutableArray array];
        for (NSString *sel in in) [shortNames addObject:[[[sel stringByReplacingOccurrencesOfString:@"handleHomeButton" withString:@""] stringByReplacingOccurrencesOfString:@"PressDown" withString:@""]
                                                         stringByReplacingOccurrencesOfString:@"PressUp" withString:@""]];
        gMSWDiagButton = [NSString stringWithFormat:@"%@/other%lu", shortNames.count ? [shortNames componentsJoinedByString:@","] : @"none", (unsigned long)other.count];
    }
    DMLog([NSString stringWithFormat:@"[macswitcher] Home button: %@%@", in.count ? [NSString stringWithFormat:@"hooked %@", [in componentsJoinedByString:@", "]] : @"no handler of the expected kind (the presses stay iPadOS's own)",
        other.count ? [NSString stringWithFormat:@"; left alone (another signature): %@", [other componentsJoinedByString:@", "]] : @""]);
}

// The tick (StatusBar.x, after DMMSWTick): the view goes when the Home Screen comes by any other way (the Home gesture, the app quitting by itself)
// -- it was opened over an app that is no longer in front. Not when the app last in front was quit from the view itself (Swipe Up to Quit,
// MacSwitcher.h DMMSWFlickQuit): that Home is the view's own, the view stays (MSWFlick.h MSBDMSWHomeCloses). After it the view is as one opened
// over the Home Screen until the next of its own windows comes in front -- one in the view, or one quit from it whose quit is on its way --: then
// as one opened over that window, so a Home by another way, or that app quitting by itself, closes it again (1.8.8.4 review: with a tick that saw
// no app in front between the quit app and the next window, the view stayed at every later Home; an app of another display's coming in front
// is none of the view's). Read every tick only while the view is open. (tools/test-mswquithome.sh runs this function through state sequences)
static void DMMSWHomeTick(void) {
    static BOOL wasOpen = NO, rebase = NO;
    static NSString *frontAtOpen = nil, *lastFront = nil;
    BOOL open = DMMSWIsOpen() && !gMSWClosing;
    if (!open) { wasOpen = NO; rebase = NO; frontAtOpen = nil; lastFront = nil; return; }
    NSString *front = [DMFrontApp() bundleIdentifier];
    if (!wasOpen) { wasOpen = YES; frontAtOpen = front; lastFront = front; return; }
    if (rebase && front.length) {   // (after a quit's own Home: the next of the view's own windows in front)
        BOOL mine = [gMSWQuitHere containsObject:front];
        for (DMMSWTile *t in gMSWTiles) if (!mine && [DMSMKeyBundle(t.bundle) isEqualToString:front]) mine = YES;
        if (mine) { frontAtOpen = front; rebase = NO; }
    }
    NSString *was = lastFront;   // (the app seen in front last, before this tick)
    if (front.length) lastFront = front;
    BOOL own = CACurrentMediaTime() - gMSWOwnHomeAt < 3.0;   // (the Mac Switcher sent the app Home itself)
    BOOL quitHere = was.length && [gMSWQuitHere containsObject:was];
    if (MSBDMSWHomeCloses(frontAtOpen.length > 0, front.length > 0, gMSWSwitching, own, quitHere)) {
        DMLog([NSString stringWithFormat:@"[macswitcher] the Home Screen came (%@ is no longer in front): the view closes", frontAtOpen]);
        DMMSWClose(nil, NO);
        return;
    }
    if (own) { frontAtOpen = front; return; }   // (the view stays)
    if (frontAtOpen.length && !front.length && !gMSWSwitching && quitHere) {
        DM_FEATURE_MARK("mac-switcher-quit-keeps-view");
        DMLog([NSString stringWithFormat:@"[macswitcher] the Home Screen came: %@, in front, was quit from the view -- its Home, the view stays", was]);
        frontAtOpen = nil; rebase = YES;   // (as a view opened over the Home Screen, until the next of its windows comes in front)
        DMMSWFocusAgain(@"the app in front was quit from the view");   // (that Home re-chose the keyboard focus: the view takes it again)
    }
}

// ==== MacSwitcherSM.h (moved from statusbar/MacSwitcherSM.h) =====================================================================================
// MacSwitcherSM.h -- Mac Switcher desktops with the Stage Manager engine (iPadOS 16), included into StatusBar.x after the engine's code (it uses
// its stages, title bars and checked requests). MacSwitcher.h keeps the view, the strip, the slide and the records; with Stage Manager as the
// engine its desktop functions hand over to the ones here (each such place is one line there, "DMSMEngine()").
// A desktop = one Stage Manager stage (Apple's own group of windows, research section 2): its windows are records, window -> desktop id
// (gMSWWinDesk, shared with MacSwitcher.h). Each window by its KEY (SMWindowKey.h: "<bundle>|<scene identifier>" -- two windows of one app are two
// windows, on one desktop or on two; M-2, 1.3.9); a record by app (the bundle alone: an older build's, or where windows can't be told apart, the
// engine's DMSMPerWindow off) stands for the app's windows (DMMSWSMRecordOf) until the tick records each window by its own key. The window
// lists below are @[stage, item, attributes, key] (the bundle: DMSMKeyBundle). Stage Manager swaps stages itself and keeps the left stage's apps alive as long as memory allows; an
// app iPadOS closes meanwhile stays in its stage (Apple keeps the window and its snapshot) and is launched again when the stage is asked for --
// a normal relaunch, never an empty frame.
//  - switch: the windows of the desktop are asked for together in one workspace transition (the engine's checked plan, DMSMRequestOn); an empty
//    desktop is the Home Screen (the left stage stays hidden, as Stage Manager hides it for Home);
//  - a launch (DMSMJoinDesktop) joins the CURRENT desktop's windows -- the engine used to join the most recent stage, which may be another
//    desktop's -- and an app whose window is on another desktop brings that desktop, with the slide (DMMSWSMJoin);
//  - a desktop holds as many windows as a Stage Manager stage can: one per window role SpringBoard has (DMSMWindowCap(), SMRoles.h -- 7 on 16.7.7
//    since 1.3.6, 4 before). What happens when one more window comes to a FULL desktop is decided in one place, DMMSWSMAtCap below (decided on
//    6 Oct 2026): an app opened there opens on a new desktop by itself with a short notice (DMMSWSMNotice), nothing on the full desktop changes;
//    where no new desktop can be made (the most desktops), or windows are merged by a remove, the oldest are minimized (open again from the
//    Dock); a window dragged onto a full desktop is refused;
//  - the full-screen app is one of its stage's windows (the engine's full screen lives inside the stage): it travels with its desktop;
//  - remove (x): the windows go to the left neighbour; still in their own stage until that desktop is shown, then asked for together (at most a
//    full desktop's worth, the oldest minimized);
//  - Fit to Window per desktop (its arrangement and its free windows); saved across a respring (the records in MacSwitcher.h's desktops file,
//    the stages by Stage Manager itself); Settings off = one desktop again (the windows stay where they are: the engine's own join from then on),
//    its desktops kept and back when it is on again (MacSwitcher.h DMMSWKeepForLater / DMMSWBringBack, 1.5.2 item 14).
// Every private call goes through the engine's checked wrappers (SMEngineAPI.h) and the calls above; nothing new of Apple's is called here.

static CFTimeInterval gMSWSMQuietUntil = 0;   // (just switched: the tick does not take the stage in front for "a desktop came up by itself" yet)
static UIWindow *gMSWSMNoteWindow;            // (the notice: a window that takes no touches)
static UIView *gMSWSMNoteRoot;
static BOOL DMMSWSMNoticeShown(void) { return gMSWSMNoteRoot != nil; }   // (on the screen, fading in or out: over the view, DMMSWOpenShotTry)
// iPadOS 17+ (untested there, Enable Anyway): what the desktops did, a line of the StageManager diagnostics record for Report a Problem
// (StatusBar.x DMSM17DiagWrite; numbers only). 0 switches, 1 desktops whose windows could not be asked for (the Home Screen instead), 2 windows
// opened on a new desktop because theirs was full, 3 windows minimized at a full desktop, 4 the last switch's length in ms. (Which Home button
// handlers were hooked: the StatusBar record's msw home line, MacSwitcherButton.h gMSWDiagButton.)
static unsigned gMSWSMDiag[5];
static NSString *DMMSWSMDiagLine(void) {
    return [NSString stringWithFormat:@"desktops %lu (on %lu, up to %lu windows each): switches %u (last %u ms), refused %u, opened on a new desktop (full) %u, minimized (full) %u",
        (unsigned long)gMSWDesks.count, (unsigned long)gMSWCur + 1, (unsigned long)DMSMWindowCap(), gMSWSMDiag[0], gMSWSMDiag[4], gMSWSMDiag[1], gMSWSMDiag[2], gMSWSMDiag[3]];
}

// The window cards shown on the iPad's screen now, one per window (DMSMCardKey: two windows of one app are two cards): every card the engine has
// seen (gSMCards, DMSMChrome -- with or without our title bar: a card that is full screen from its first layout never gets one, and the view left
// the full-screen app out), shown as far as UIKit knows.
static BOOL DMMSWSMShown(UIView *v) {
    for (UIView *x = v; x; x = x.superview) if (x.hidden || x.alpha < 0.05) return NO;
    return v.window != nil;
}
static NSArray<UIView *> *DMMSWSMVisibleCards(void) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (UIView *card in gSMCards.allObjects) {
        NSString *k = DMSMCardKey(card);
        if (!k.length || [seen containsObject:k] || card.window.screen != DMMSWScreen() || !DMMSWSMShown(card)) continue;   // (the display of the desktops in use)
        [seen addObject:k];
        [out addObject:card];
    }
    return out;
}
// The desktop a window is recorded on: its own key's record, else its app's (a record by app stands for the app's windows -- an older build's,
// or made while windows were told apart by app). nil: recorded nowhere.
static NSNumber *DMMSWSMRecordOf(NSString *k) {
    if (!k.length) return nil;
    NSNumber *d = gMSWWinDesk[k];
    if (!d && !DMSMKeyIsApp(k)) d = gMSWWinDesk[DMSMKeyBundle(k)];
    return d;
}
// (a window list entry and a key name the same window: that very window, or by app when one of the two is an app key)
static BOOL DMMSWSMSameWindow(NSString *a, NSString *b) { return DMSMKeyCovers(a, b) || DMSMKeyCovers(b, a); }
// The window cards as they are DRAWN right now (presentation layers, the whole way up): place and opacity of each. Unchanged for a few frames =
// Stage Manager has finished bringing a stage in (or taking it away for the Home Screen: then no card is left).
static NSString *DMMSWSMCardsDrawn(void) {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (UIView *card in gSMCards.allObjects) {
        NSString *b = DMSMCardKey(card);
        if (!b.length || !card.window || card.window.hidden || card.window.screen != DMMSWScreen()) continue;
        CALayer *pl = card.layer.presentationLayer ?: card.layer;
        BOOL hidden = NO; float a = 1.0f;
        for (UIView *x = card; x; x = x.superview) { if (x.hidden) hidden = YES; CALayer *xl = x.layer.presentationLayer ?: x.layer; a *= xl.opacity; }
        if (hidden || a < 0.01f) continue;
        CGRect f = [pl convertRect:pl.bounds toLayer:nil];
        if (!CGRectIntersectsRect(CGRectInset(f, 1.0, 1.0), card.window.layer.bounds)) continue;   // (off the screen: a leaving stage's card on its way out can't be seen)
        [parts addObject:[NSString stringWithFormat:@"%@ %.0f %.0f %.0f %.0f %.2f", b, f.origin.x, f.origin.y, f.size.width, f.size.height, a]];
    }
    [parts sortUsingSelector:@selector(compare:)];
    return [parts componentsJoinedByString:@" | "];
}

// A desktop's windows now: every window (not minimized) of a stage on the iPad's own screen that is recorded on that desktop (DMMSWSMRecordOf),
// newest first, each @[stage, item, attributes, key]. Usually all in one stage; after a remove the ones from the removed desktop are in a stage of
// their own until the desktop is shown.
static NSArray<NSArray *> *DMMSWSMDeskWindows(NSInteger did) {
    NSMutableArray<NSArray *> *out = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (id al in DMSMRecentStages()) {
        if (!DMMSWStageHere(al)) continue;   // (a stage of the display whose desktops are in use: the iPad's, or another display's, 1.8.7)
        NSDictionary *m = DMSMStageItemsMap(al);
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k.length || [seen containsObject:k] || DMSMIsMinimized(k) || DMMSWSMRecordOf(k).integerValue != did) continue;
            [seen addObject:k];
            [out addObject:@[al, it, m[it], k]];
        }
    }
    [out sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
        long long ta = DMSMAttrTimeOr(a[2], 0), tb = DMSMAttrTimeOr(b[2], 0);
        return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
    }];
    return out;
}

// The plan that shows windows together as one stage (DMSMRequestOn / DMSMWritePlan): at most a full desktop (DMSMWindowCap(), one window per
// window role). wins: newest first (DMMSWSMDeskWindows); extra: @[entity, attributes, key] of a window that joins them in front (a launch), or
// nil. Each window by its own scene (DMSMEntityForStageItem: two windows of one app named as one scene twice is the plan DMSMPlanValid refuses). The windows beyond the cap, oldest, go to *leftOut. Roles: a window keeps its own when it is one a window may take (1 primary, 2 side, 5-9
// additional sides on 16.7.7, SMRoles.h) and still free; the others get the first free one; role 1 is never left empty. nil when a part is missing
// (then nothing is asked). (Careful with windows of the stage ON SCREEN: one moved to another role here must not have its old role emptied by the
// same whole-stage request -- Stage Manager drops the window with the emptied role, 4 Oct; a window that leaves the stage on screen goes by Stage
// Manager's own Minimize instead, DMMSWSMMoveFinish.)
static NSArray<NSArray *> *DMMSWSMPlan(NSArray<NSArray *> *wins, NSArray *extra, NSMutableArray<NSString *> *leftOut) {
    NSUInteger cap = (NSUInteger)DMSMWindowCap(), room = extra ? cap - 1 : cap;
    NSArray *kept = wins.count > room ? [wins subarrayWithRange:NSMakeRange(0, room)] : wins;
    for (NSUInteger i = room; i < wins.count; i++) [leftOut addObject:wins[i][3]];
    NSSet<NSNumber *> *allowed = DMSMNewWindowRoles();
    NSMutableSet<NSNumber *> *used = [NSMutableSet set];
    NSMutableArray<NSMutableArray *> *rows = [NSMutableArray array];
    for (NSArray *w in kept) {
        long long r = 0;
        if (!DMSMStageRoleOfItem(w[0], w[1], &r) || ![allowed containsObject:@(r)] || [used containsObject:@(r)]) r = 0;
        if (r) [used addObject:@(r)];
        id e = DMSMEntityForStageItem(w[0], w[1]);   // (that window's own scene, in its own stage)
        if (!e) return nil;
        [rows addObject:[@[e, @(r), w[2]] mutableCopy]];
    }
    if (extra) [rows addObject:[@[extra[0], @0, extra[1]] mutableCopy]];
    BOOL anyFree = NO;
    for (NSMutableArray *row in rows) if ([row[1] longLongValue] == 0) anyFree = YES;
    if (!anyFree && rows.count && ![used containsObject:@1]) { [used removeObject:rows[0][1]]; rows[0][1] = @1; [used addObject:@1]; }   // (a stage needs its primary)
    for (NSMutableArray *row in rows) {
        if ([row[1] longLongValue] != 0) continue;
        long f = (long)DMSMFirstFreeRole(used);   // (the first free window role of SpringBoard's own role table, SMRoles.h -- added to used)
        if (!f) return nil;
        row[1] = @(f);
    }
    NSMutableArray *out = [NSMutableArray array];
    for (NSMutableArray *row in rows) [out addObject:[row copy]];
    return out;
}

// ---- a FULL desktop: as many windows as a stage holds (DMSMWindowCap(): one per window role SpringBoard has -- 7 on 16.7.7) ----
// What happens when one more window comes to a desktop that is already full (decided on 6 Oct 2026: it opens on a new desktop, with a short
// notice). Every path that can meet the cap asks here, so the answer lives in this one function. (1.3.6 moved the cap from four to SpringBoard's
// own seven; SpringBoard's own transitions get the launches' answer -- before, they left the oldest window out silently, and of the wrong desktop
// when the most recent stage was another desktop's):
//  - DMMSWSMCapOpen: an app or window opened onto the full desktop -- a launch (Home Screen, Dock, Spotlight, a link, our menus: DMMSWSMJoin) or
//    SpringBoard's own transition (the App Switcher's card, Cmd-Tab, Stage Manager's drag from the Dock: DMMSWSMAskedFull). Answers NewDesktop
//    (it opens on a new desktop by itself, which comes; a short notice says why; nothing on the full desktop changes) or MinimizeOldest (it
//    joins; the desktop's oldest window is minimized -- it opens again from the Dock -- and a notice says so). Today: a new desktop, the oldest
//    minimized only at the most desktops (kMSWMaxDesks) -- and, with one desktop, for a window that was minimized from it (it comes back there).
//  - DMMSWSMCapMerge: a removed desktop's windows shown with its neighbour's, more than one desktop holds: MinimizeOldest only (today).
//  - DMMSWSMCapDrop: a window dragged onto a full desktop in the view: Refuse (today: the thumbnail shakes and goes back) or MinimizeOldest (it
//    goes there; that desktop's oldest window is minimized, said by a notice).
//  - DMMSWSMCapBring (1.7.1): an app opened onto the full desktop whose window is on another desktop, which would come here (MSWAppDesk.h's Bring):
//    ItsDesktop (today: its window stays where it is and its desktop comes, as with Go to the App's Desktop on; a short notice says why -- the
//    window has a desktop with room already) or MinimizeOldest (it comes; the oldest window here is minimized, said by a notice).
// minimizedOne: the window was minimized and there is one desktop (DMMSWSMCapOpen only).
typedef NS_ENUM(int, DMMSWSMCapCase) { DMMSWSMCapOpen, DMMSWSMCapMerge, DMMSWSMCapDrop, DMMSWSMCapBring };
typedef NS_ENUM(int, DMMSWSMCapWay) { DMMSWSMCapNewDesktop, DMMSWSMCapMinimizeOldest, DMMSWSMCapRefuse, DMMSWSMCapItsDesktop };
static DMMSWSMCapWay DMMSWSMAtCap(DMMSWSMCapCase what, BOOL minimizedOne) {
    switch (what) {
        case DMMSWSMCapOpen:
            if (minimizedOne) return DMMSWSMCapMinimizeOldest;
            return gMSWDesks.count < kMSWMaxDesks ? DMMSWSMCapNewDesktop : DMMSWSMCapMinimizeOldest;
        case DMMSWSMCapMerge: return DMMSWSMCapMinimizeOldest;
        case DMMSWSMCapDrop: return DMMSWSMCapRefuse;
        case DMMSWSMCapBring: return DMMSWSMCapItsDesktop;
    }
    return DMMSWSMCapMinimizeOldest;
}
// (the desktop's name and the cap, for the notices: "Desktop 1 holds up to 7 windows")
static NSString *DMMSWSMHoldsUpTo(NSString *desk) {
    return [NSString stringWithFormat:@"%@ holds up to %lu windows", desk ?: @"A desktop", (unsigned long)DMSMWindowCap()];
}

// ---- the notice (a window opened on a new desktop because its desktop was full, or the oldest minimized) ----
// A small dark label under the menu bar for three seconds, in a window of its own that takes no touches (the same window class and verified
// initializer as the view's layer, DMMSWLayer), just under our menu window.
// (1.8.7 commit 16: on another display, a window of ours in its scene at the same level, SceneLayer.h -- under the TV's bar, at the TV's bar size)
static id DMMSWSMNoticeHit(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return nil; }   // (it takes no touches)
static void DMMSWSMNotice(NSString *text) {
    if (!text.length || !DMMSWSelfCheck()) return;
    BOOL main = DMMSWIsMain();
    UIWindow *tvw = main ? nil : DMSceneLayer(DMMSWScreen(), @"mswnotice", kMenuWindowLevel - 0.4, (DMSceneLayerKind){ "MSBSceneMacSwitcherNoticeWindow", (IMP)DMMSWSMNoticeHit, NULL, "macswitcher" }, nil);
    if (!main && !tvw) { DMLog([NSString stringWithFormat:@"[macswitcher] notice (no window on the other display): %@", text]); return; }
    @try {
        if (main && !gMSWSMNoteWindow) {
            UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([objc_getClass("SBMainScreenActiveInterfaceOrientationWindow") alloc], NSSelectorFromString(@"initWithRole:debugName:"), @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarMacSwitcherNotice");
            w.windowLevel = kMenuWindowLevel - 0.4;   // (over the Mac Switcher's view, under our menus)
            w.userInteractionEnabled = NO;            // (touches go on to what is under it)
            w.backgroundColor = [UIColor clearColor];
            gMSWSMNoteWindow = w;
            DMSnapInvalidate();
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[macswitcher] notice window failed: %@", e]); return; }
    UIWindow *w = main ? gMSWSMNoteWindow : tvw;
    if (!main) w.userInteractionEnabled = NO;
    [gMSWSMNoteRoot removeFromSuperview];
    w.hidden = NO;
    UIView *root = [UIView new];
    root.userInteractionEnabled = NO;
    [w addSubview:root];
    DMMSWTurnIn(w, root);
    gMSWSMNoteRoot = root;
    UILabel *l = DMMSWLabel(text, 13.0, UIFontWeightMedium);
    l.numberOfLines = 2;
    l.layer.shadowOpacity = 0;
    CGFloat maxW = MIN(520.0, root.bounds.size.width - 40.0);
    CGSize s = [l sizeThatFits:CGSizeMake(maxW - 28.0, 60.0)];
    UIVisualEffectView *pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    // (14 pt under where the menu bar is: a 24 pt bar at Small, as before; the bar's own height at Medium and Large -- Menu Bar Size, 1.7.3)
    CGFloat barH = main ? MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight()) : DMTVBarHeight();   // (another display: its own bar's height, 1.8.7)
    pill.frame = CGRectIntegral(CGRectMake((root.bounds.size.width - MIN(maxW, s.width + 28.0)) / 2.0, barH + 14.0, MIN(maxW, s.width + 28.0), s.height + 16.0));
    pill.layer.cornerRadius = 10.0; pill.layer.cornerCurve = kCACornerCurveContinuous; pill.clipsToBounds = YES;
    l.frame = CGRectInset(pill.bounds, 14.0, 8.0);
    [pill.contentView addSubview:l];
    [root addSubview:pill];
    pill.alpha = 0;
    MSBAnimate(0.2, 0, 1.0, 0, ^{ pill.alpha = 1; }, nil);
    DMLog([NSString stringWithFormat:@"[macswitcher] notice: %@", text]);
    DMMSWAfter(3.2, ^{
        if (gMSWSMNoteRoot != root) return;
        MSBAnimate(0.3, 0, 1.0, 0, ^{ pill.alpha = 0; }, ^(BOOL f) {
            if (gMSWSMNoteRoot != root) return;
            [root removeFromSuperview]; gMSWSMNoteRoot = nil;
            w.hidden = YES;
        });
    });
}
// Windows left out of a full desktop (DMMSWSMAtCap's MinimizeOldest): minimized (so no launch counts them as a desktop of their own) and said.
// desk: the desktop's name, or nil with one desktop. Only with the Mac Switcher on (off: the engine's own behaviour, unchanged).
static void DMMSWSMLeftOut(NSArray<NSString *> *keys, NSString *desk) {   // (keys: each window's own -- SMWindowKey.h)
    if (!gMSWOn || !keys.count) return;
    gMSWSMDiag[3] += (unsigned)keys.count;   // (iPadOS 17 diagnostics)
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *k in keys) { DMSMSetMinimized(k, YES); [names addObject:DMMSWAppName(DMSMKeyBundle(k))]; }
    NSString *who = [names componentsJoinedByString:@", "];
    DMLog([NSString stringWithFormat:@"[macswitcher] %lu windows at most on %@: %@ minimized", (unsigned long)DMSMWindowCap(), desk ?: @"the desktop", who]);
    DMMSWSMNotice([NSString stringWithFormat:@"%@: %@ %@ minimized.", DMMSWSMHoldsUpTo(desk), who, names.count == 1 ? @"was" : @"were"]);
}

// 1.8.7 (the Mac Switcher on the TV): the stage another display shows now, read from that display's own switcher -- its window scene's
// SBSwitcherController (the coordinator's -switcherControllerForWindowScene:), whose layout state has its own environment and stage (S3 reading: the
// TV at its empty desktop is environment 1 with no stage, every stage kept). nil at that desktop, or when it can't be read; the iPad's as always.
// (DMSMFrontStageOnDisplay answers the most recent stage there, which a display keeps while it shows its empty desktop.)
static id DMMSWSMShownOn(id identity) {
    if (!identity || DMSMIsMainIdentity(identity)) return DMSMShownMainStage();
    id coord = DMSMCoordinator();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (!coord || ![coord respondsToSelector:forScene] || !DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return nil;
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]] || ![DMSMIdentityOfScreen(((UIWindowScene *)sc).screen) isEqual:identity]) continue;
            id ctl = ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, sc);
            id cvc = [ctl respondsToSelector:NSSelectorFromString(@"contentViewController")] ? DMCall(ctl, @"contentViewController") : nil;
            id lc = [cvc respondsToSelector:NSSelectorFromString(@"layoutContext")] ? DMCall(cvc, @"layoutContext") : nil;
            id state = [lc respondsToSelector:NSSelectorFromString(@"layoutState")] ? DMCall(lc, @"layoutState") : nil;
            long long env = 0; id shown = nil;
            if (!state || !DMSMHomeStateOf(state, &env, &shown) || env == 1 || !shown) return nil;
            for (id al in DMSMRecentStages()) if (al == shown || [al isEqual:shown]) return al;   // (the recent stages' own object)
            return nil;
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] another display's shown stage: %@", e.reason]); }
    return nil;
}
// (1.8.8.2) Another display's settled layout state names a stage that is no longer one of Stage Manager's (taken out of the model while shown there).
// SpringBoard cannot begin a transition from that state: it raised inside its own transition ("Trying to add an icon overlay but the item container for
// this app layout doesn't exist"), and the transition it had begun never finished -- every later transition, every app launch anywhere, waited behind
// it until a SpringBoard restart (the TV desktop's last window, iPadOS 18.5, twice). YES: so named; NO: not, or not readable.
// DMMSWSMStateStage: the stage that state names in an application environment (nil: at its empty desktop, none, or not readable).
static id DMMSWSMStateStage(id identity) {
    id coord = DMSMCoordinator();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (!identity || !coord || ![coord respondsToSelector:forScene] || !DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return nil;
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]] || ![DMSMIdentityOfScreen(((UIWindowScene *)sc).screen) isEqual:identity]) continue;
            id ctl = ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, sc);
            id cvc = [ctl respondsToSelector:NSSelectorFromString(@"contentViewController")] ? DMCall(ctl, @"contentViewController") : nil;
            id lc = [cvc respondsToSelector:NSSelectorFromString(@"layoutContext")] ? DMCall(cvc, @"layoutContext") : nil;
            id state = [lc respondsToSelector:NSSelectorFromString(@"layoutState")] ? DMCall(lc, @"layoutState") : nil;
            long long env = 0; id named = nil;
            if (!state || !DMSMHomeStateOf(state, &env, &named) || env == 1) return nil;
            return named;
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] another display's state: %@", e.reason]); }
    return nil;
}
static BOOL DMMSWSMStateNamesGone(id identity) {
    id named = DMMSWSMStateStage(identity);
    if (!named) return NO;
    for (id al in DMSMRecentStages()) if (al == named || [al isEqual:named]) return NO;
    return YES;
}
// 1.8.7 (the Mac Switcher on the TV): another display's empty desktop -- a transition on THAT display with every window role it has set to the empty
// workspace entity (role 1 too; the S3 reading, tvdesk_empty_a): the display's switcher goes to environment 1, its own empty desktop (its wallpaper,
// bar and Dock), and every stage of it stays whole in Stage Manager's model, for the desktop it belongs to. Ours (marked: our own join leaves it as
// written). NO when nothing could be asked. Never from a state that names a stage no longer in the model (above: nothing is asked then).
// gMSWSMEmptyTaken: SpringBoard took the last request (also when NO came back because its context was not written yet: a transition in flight
// before it, so it is still to come -- 1.8.8.2: the TV desktop's last window keeps its stage until that transition is over, DMSMTVEmptyFirst).
static BOOL gMSWSMEmptyTaken = NO;
static BOOL DMMSWSMRequestEmpty(id identity, NSString *why) {
    gMSWSMEmptyTaken = NO;
    if (!identity || DMSMIsMainIdentity(identity)) return NO;
    if (DMMSWSMStateNamesGone(identity)) {
        DMLog([NSString stringWithFormat:@"[smhome] another display's empty desktop (%@): not asked (that display's state names a stage no longer in the model)", why ?: @"?"]);
        return NO;
    }
    id empty = DMSMEmptyEntity();
    id cfg = nil;
    for (UIScreen *sc in DMDispScreens()) {
        id c = [sc respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(sc, @"displayConfiguration") : nil;
        if (c && [DMCall(c, @"identity") isEqual:identity]) cfg = c;
    }
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL sel = NSSelectorFromString(@"requestTransitionWithOptions:displayConfiguration:builder:");
    if (!empty || !cfg || !ws || ![ws respondsToSelector:sel] || !DMSMSigOK(ws, sel, DMSMSigRequestOnDisplay(), "requestTransitionWithOptions:displayConfiguration:builder:")) {
        DMLog([NSString stringWithFormat:@"[smhome] another display's empty desktop (%@): not asked (empty entity %d, display %d)", why ?: @"?", empty != nil, cfg != nil]);
        return NO;
    }
    NSMutableArray<NSNumber *> *roles = [NSMutableArray arrayWithObjects:@1, @2, @4, nil];   // (every window role SpringBoard has, SMRoles.h: 3 is no window's)
    size_t nr = 0; const long long *list = DMSMRepairRoleList(&nr);
    for (size_t i = 0; i < nr; i++) if (list[i] != 3 && ![roles containsObject:@(list[i])]) [roles addObject:@(list[i])];
    __block BOOL built = NO, wrote = NO;
    void (^builder)(id) = ^(id req) {
        built = YES;
        SEL lab = NSSelectorFromString(@"setEventLabel:"), mod = NSSelectorFromString(@"modifyApplicationContext:");
        if (![req respondsToSelector:lab] || !DMSMSigOK(req, lab, DMSMSigVoidObj(), "setEventLabel:")) return;
        if (![req respondsToSelector:mod] || !DMSMSigOK(req, mod, DMSMSigVoidObj(), "modifyApplicationContext:")) return;
        ((void (*)(id, SEL, id))objc_msgSend)(req, lab, @"MSBDDisplayEmptyDesktop");
        ((void (*)(id, SEL, id))objc_msgSend)(req, mod, ^(id ctx) {
            if (!DMSMCtxCanWrite(ctx)) return;
            SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
            @try {
                for (NSNumber *r in roles) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, empty, r.longLongValue);
                DMSMCtxMarkOurs(ctx);
                wrote = YES;
            } @catch (NSException *x) { DMLog([NSString stringWithFormat:@"[smhome] another display's empty desktop: a write raised %@", x.reason]); }
        });
    };
    @try {
        BOOL taken = ((BOOL (*)(id, SEL, unsigned long long, id, id))objc_msgSend)(ws, sel, 0ULL, cfg, builder);
        gMSWSMEmptyTaken = taken;
        DMLog([NSString stringWithFormat:@"[smhome] another display's empty desktop (%@): taken %d, built %d, written %d (roles %@ empty)", why ?: @"?", taken, built, wrote, [roles componentsJoinedByString:@","]]);
        if (taken) DM_FEATURE_MARK("msw-tv-empty-desktop");
        return taken && (!built || wrote);
    } @catch (NSException *e) { DMSMAPIFail(@"another display's empty desktop", e.reason ?: @"exception"); return NO; }
}
// ---- the records follow what is on screen (MacSwitcher.h DMMSWApply, every tick; cheap: twice a second at most) ----
//  - a window that appears in the stage in front and is in no record joins that stage's desktop (the current one, normally);
//  - the stage in front belonging to another desktop (it came up by another way: Stage Manager's own, a respring) makes that desktop current;
//  - several desktops' windows in the stage in front (should not happen: launches are joined here) are the current desktop's from then on;
//  - a record whose window is in no stage any more (closed, quit) is forgotten; the app records in the file at the first tick are another engine's windows' first: put aside (MSWEngineRecords.h).
static CFTimeInterval gMSWSMFirstTick = 0;
static void DMMSWSMArrive(NSInteger toId);
// (1.8.7: the same for each other display's desktops, with its model in use -- DMMSWSMApplyDisplays: the stage it shows (its own switcher's, nil at
//  its empty desktop) in place of the iPad's in front, its stages only, and the records of its own desktops only: a record of another model's
//  desktop is that model's tick's -- a window that went to the other display (Move to Other Display, an unplug) is in no stage of its old one and
//  is forgotten there, and joins the display it is on now from the stage it shows, MSWDispRecordFate. Fit to Window and the records put aside are
//  the iPad's.)
static id DMMSWSMShownHere(void) { return DMMSWSMShownOn(DMMSWIdentity()); }   // (another display's: the stage it shows now, nil: its empty desktop)
static NSMutableDictionary<NSString *, NSString *> *gMSWSMWinScreen;   // window key -> the screen's size when its place (gMSWWinFrame) was noted
static void DMMSWSMApply(void) {
    if (!DMMSWMulti()) return;
    BOOL main = DMMSWIsMain();
    if (main) {   // (once per start, before anything of this start can write an app's record: MSWEngineRecords.h)
        static BOOL asideDone = NO;
        if (!asideDone) {
            asideDone = YES;
            NSUInteger n = DMSMPerWindow() ? MSWRecordsPutAside(gMSWWinDesk, gMSWWinFrame, gMSWAsideDesk, gMSWAsideFrame) : 0;
            if (n) { gMSWDesksDirty = YES; DMLog([NSString stringWithFormat:@"[macswitcher] %lu app record(s) in the desktops file put aside for their engine", (unsigned long)n]); }
        }
    }
    CFTimeInterval now = CACurrentMediaTime();
    DMMSWModel *model = DMMSWM();   // (its own pace and its own "seen twice", MSWDisplays.h)
    if (!gMSWSMFirstTick) gMSWSMFirstTick = now;
    if (now - model->tickLast < 0.5 || gMSWSwitching || now < gMSWSMQuietUntil) return;
    model->tickLast = now;
    NSInteger cur = DMMSWCurId();
    BOOL dirty = NO;
    id front = main ? (!DMSwitcherVisible() && !DMCoverSheetShown() && !gMSWOpen ? DMSMIPadStageShown() : nil)   // (the iPad's own: nil at its Home Screen, a TV app in front or not)
                    : (!DMCoverSheetShown() && !gMSWOpen ? DMMSWSMShownHere() : nil);
    if (front) {
        NSDictionary *m = DMSMStageItemsMap(front);
        NSMutableSet<NSNumber *> *desks = [NSMutableSet set];
        NSMutableArray<NSString *> *unrecorded = [NSMutableArray array];
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k.length || DMSMIsMinimized(k)) continue;
            NSNumber *d = DMMSWSMRecordOf(k);
            if (d && [gMSWDesks containsObject:d]) [desks addObject:d]; else [unrecorded addObject:k];
        }
        NSNumber *other = desks.count == 1 && [desks.anyObject integerValue] != cur ? desks.anyObject : nil;
        if (other) {   // (seen twice in a row: not a stage passing by in a transition)
            if (![model->tickPending isEqual:other]) { model->tickPending = other; model->tickPendingSeen = 1; return; }
            if (++model->tickPendingSeen < 2) return;
            NSUInteger i = [gMSWDesks indexOfObject:other];
            DMLog([NSString stringWithFormat:@"[macswitcher] %@'s stage came up by itself: it is the current desktop%@", DMMSWDeskName(i), main ? @"" : [NSString stringWithFormat:@" (%@)", model.key]]);
            if (main) {
                if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];
                gMSWFit[[@(cur) stringValue]] = @{@"smslots": [gSMFitSlots copy] ?: @{}, @"smfree": [gSMFreeWindows allObjects] ?: @[]};
            }
            gMSWCur = i; cur = other.integerValue; dirty = YES;
            DMMSWSMArrive(cur);
            [gMSWShots removeObjectForKey:other];
        }
        model->tickPending = nil;
        if (desks.count > 1) {
            for (id it in m) { NSString *k = DMSMItemKey(it); if (k.length && !DMSMIsMinimized(k) && DMMSWSMRecordOf(k).integerValue != cur) { gMSWWinDesk[k] = @(cur); dirty = YES; } }
            DMLog([NSString stringWithFormat:@"[macswitcher] windows of several desktops in the stage in front: all on %@ now", DMMSWDeskName(gMSWCur)]);
        }
        NSNumber *to = desks.count == 1 ? desks.anyObject : @(cur);
        for (NSString *k in unrecorded) {
            gMSWWinDesk[k] = to; dirty = YES;
            DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window joins %@%@", DMSMKeyText(k), DMMSWDeskName([gMSWDesks indexOfObject:to]), main ? @"" : [NSString stringWithFormat:@" (%@)", model.key]]);
        }
    } else model->tickPending = nil;
    // closed windows are forgotten (not in the first seconds after a respring: the stages may not be read back yet); a record by app (an older
    // build's) goes to each of the app's windows by its own key, then the app's record goes (two windows of the app can then be on two desktops)
    // (... nor in the first seconds after a display was connected: its stages are not there yet either, and every window of its desktops was forgotten as
    //  it came back; and a display with no stage at all says nothing about its windows, but for those that stand on another one now, 691)
    NSArray *recent = DMSMRecentStages();
    if (recent.count && now - MAX(gMSWSMFirstTick, main ? 0.0 : model->connectedAt) > 20.0) {
        NSMutableSet<NSString *> *alive = [NSMutableSet set], *aliveApps = [NSMutableSet set];
        NSMutableArray<NSString *> *windows = [NSMutableArray array];
        for (id al in recent) {
            if (!DMMSWStageHere(al)) continue;
            for (id it in DMSMStageItemsMap(al)) {
                NSString *k = DMSMItemKey(it);
                if (!k.length || [alive containsObject:k]) continue;
                [alive addObject:k]; [aliveApps addObject:DMSMKeyBundle(k)]; [windows addObject:k];
            }
        }
        for (NSString *k in windows) {
            if (DMSMKeyIsApp(k) || gMSWWinDesk[k] || !gMSWWinDesk[DMSMKeyBundle(k)]) continue;
            if (MSWDispRecordFate(gMSWWinDesk[DMSMKeyBundle(k)], model, gMSWMain, gMSWModels, YES) == MSWDispFateNotMine) continue;   // (another display's app record)
            gMSWWinDesk[k] = gMSWWinDesk[DMSMKeyBundle(k)]; dirty = YES;
            DMLog([NSString stringWithFormat:@"[macswitcher] %@: recorded by its own window now (its app's record of %@)", DMSMKeyText(k), gMSWWinDesk[k]]);
        }
        NSMutableSet<NSString *> *elsewhere = nil;   // (a display with no stage: only what stands on another one has left it)
        if (!main && !alive.count) { elsewhere = [NSMutableSet set]; for (id al in recent) for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) [elsewhere addObject:k]; } }
        for (NSString *k in gMSWWinDesk.allKeys) {
            MSWDispFate own = MSWDispRecordFate(gMSWWinDesk[k], model, gMSWMain, gMSWModels, [alive containsObject:k]);
            if (own != MSWDispFateForget || (elsewhere && ![elsewhere containsObject:k])) continue;   // (that window -- or, told apart by app, that app's window -- is there; or the record is another display's)
            // (a window's record while windows are told apart by app this time -- DMSMPerWindow off: the window keys are their apps' -- goes to its app's
            //  record when the app is there, instead of being forgotten with its desktop)
            MSWSMRecordFate fate = MSWSMRecordFateOf(k, DMSMPerWindow(), aliveApps);
            if (fate == MSWSMRecordToApp && !gMSWWinDesk[DMSMKeyBundle(k)]) { gMSWWinDesk[DMSMKeyBundle(k)] = gMSWWinDesk[k]; if (gMSWWinFrame[k]) { gMSWWinFrame[DMSMKeyBundle(k)] = gMSWWinFrame[k]; if (gMSWSMWinScreen[k]) gMSWSMWinScreen[DMSMKeyBundle(k)] = gMSWSMWinScreen[k]; } }
            if (fate == MSWSMRecordClosed && !gMSWAsideDesk[k]) DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window is in no stage%@ any more (closed%@): its record is forgotten", DMSMKeyText(k), main ? @"" : @" of that display", main ? @"" : @" or moved to another display"]);
            [gMSWWinDesk removeObjectForKey:k]; [gMSWWinFrame removeObjectForKey:k]; [gMSWWinShots removeObjectForKey:k];
            dirty = YES;
        }
    }
    if (dirty) DMMSWSave();
}
// Each other display's desktops follow what it shows (the tick, while no session runs): its model in use for the pass, the iPad's again after.
// A display's current desktop comes back after a start or when it connects, as the iPad's does after a start (SMHome.h DMSMRestoreDesktopTick): it
// comes up at its empty desktop with every stage kept (S3), so its current desktop's windows are asked for once -- after the iPad's own (gSMRestoreDone),
// 3 s into its connection, only while it shows no stage (a window opened there meanwhile is what it shows), within 60 s of that or of the iPad's own
// (the later of the two: that one waits for the unlock, however long the iPad stays locked after a start; until 1.9.5 the display stayed empty); behind the same
// crash-loop guard as the iPad's (common/RestoreGuard.h 2, with a mark of its own, taken away 20 s later: a crash meanwhile leaves it out once).
static NSString *DMMSWSMShowDesk(NSInteger did, NSString *why);   // (below)
__attribute__((visibility("hidden"))) int DMSMRestoreMarkLook(const char *mark, int *ends);   // (MSBDStageDesktops.x)
__attribute__((visibility("hidden"))) extern BOOL gSMRestoreTimedOut;                         // (the same)
// One mark for every other display. From this SpringBoard's first request on, a mark that is there is its own and says nothing (after 1.9.5; before,
// a second display, or one unplugged and plugged in again within the 20 s, stayed empty). What a start leaves out, it leaves out for a minute, as
// long as a display's desktop is asked for: which of two displays' windows crashed is not known.
static int gMSWTVAsked, gMSWTVEnds;        // (this start's requests; what its mark says)
static CFTimeInterval gMSWTVLeftOutAt;
static CFTimeInterval gMSWTVFreeAt;        // (the iPad's own desktop is through: a display's can be asked for from here on)
static int DMMSWSMBackSays(CFTimeInterval now) {
    if (gMSWTVAsked) return MSBDRestoreGo;
    if (gMSWTVLeftOutAt && now - gMSWTVLeftOutAt < 60.0) return MSBDRestoreSkip;
    int ends = 0, says = DMSMRestoreMarkLook(MSBD_TV_RESTORE_MARK, &ends);
    if (says == MSBDRestoreSkip) gMSWTVLeftOutAt = now; else gMSWTVEnds = ends + 1;
    return says;
}
static BOOL DMMSWSMBringBackOn(DMMSWModel *m, CFTimeInterval now) {
    if (!gMSWTVFreeAt && gSMRestoreDone) gMSWTVFreeAt = gSMRestoreTimedOut ? 1.0 : now;   // (given up after 20 min of use: nothing opens by itself any more)
    if (m->broughtBack || !gSMRestoreDone || !m->connectedAt || now - m->connectedAt < 3.0) return NO;
    if (now - MAX(m->connectedAt, gMSWTVFreeAt) > 60.0) { m->broughtBack = YES; return NO; }
    if (DMMSWSMShownHere()) { m->broughtBack = YES; return NO; }   // (it shows a stage already: as it is)
    NSArray<NSArray *> *cw = DMMSWSMDeskWindows(DMMSWCurId());
    if (!cw.count) return NO;   // (its stages not read back yet: the next tick)
    int says = DMMSWSMBackSays(now);
    if (says == MSBDRestoreWait) return NO;   // (the last start ended while it came back: a crash's report can still come, until 8 s)
    m->broughtBack = YES;
    if (says == MSBDRestoreSkip) { DMLog([NSString stringWithFormat:@"[macswitcher] %@'s desktop is not brought back: SpringBoard crashed while one came back the last time", m.key]); return YES; }
    MSBDRestoreMarkWrite(MSBD_TV_RESTORE_MARK, gMSWTVEnds);
    int mine = ++gMSWTVAsked;
    DMMSWAfter(20.0, ^{ if (mine == gMSWTVAsked) { unlink(MSBD_TV_RESTORE_MARK); gMSWTVEnds = 0; } });   // (the last one asked for takes it away)
    NSString *front = DMMSWSMShowDesk(DMMSWCurId(), @"after the start or the connect");
    if (front) DM_FEATURE_MARK("msw-tv-desktop-back");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ connected or SpringBoard started: %@'s %lu window(s) %@", m.key, DMMSWDeskName(gMSWCur), (unsigned long)cw.count, front ? @"come back" : @"could not be asked for"]);
    return YES;
}
static void DMMSWSMApplyDisplays(void) {
    if (!gMSWOn || !gMSWModels.count || !DMMSWIsMain()) return;
    CFTimeInterval now = CACurrentMediaTime();
    for (NSString *k in [gMSWModels.allKeys copy]) {
        DMMSWModel *m = gMSWModels[k];
        if (m && !DMMSWScreenOf(m)) { m->connectedAt = 0; m->broughtBack = NO; continue; }   // (not connected: its records stay; it comes back when it connects)
        if (!m) continue;
        if (!m->connectedAt) m->connectedAt = now;
        if (m->desks.count < 2) { m->broughtBack = YES; continue; }   // (one desktop: nothing to follow, nothing of ours to bring back)
        gMSWModel = m;
        @try { if (!DMMSWSMBringBackOn(m, now)) DMMSWSMApply(); } @finally { gMSWModel = gMSWMain; }
    }
}

// The first "+": the windows of the desktop the engine had (the most recent stage on the iPad with a window that is not minimized) and the
// minimized ones become Desktop 1's. Older stages are apps without a window (they join the desktop they are opened on).
static void DMMSWSMRecordFirst(void) {
    if (!gMSWWinDesk) gMSWWinDesk = [NSMutableDictionary dictionary];
    // (1.8.7: another display's first "+" -- the stage it shows is its Desktop 1's (nothing at its empty desktop); minimized windows are the iPad's)
    NSNumber *first = gMSWDesks.firstObject ?: @1;
    id shown = DMMSWIsMain() ? nil : DMMSWSMShownHere();
    for (id al in DMSMRecentStages()) {
        if (!DMMSWStageHere(al) || (!DMMSWIsMain() && al != shown && ![al isEqual:shown])) continue;
        NSMutableArray *ks = [NSMutableArray array];
        for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length && !DMSMIsMinimized(k)) [ks addObject:k]; }
        if (!ks.count) continue;
        for (NSString *k in ks) gMSWWinDesk[k] = first;
        break;
    }
    if (DMMSWIsMain()) for (NSString *k in DMSMMinimizedSet()) gMSWWinDesk[k] = @1;   // (each by its key; an older entry by app stands for the app's windows)
    NSMutableArray *names = [NSMutableArray array]; for (NSString *k in gMSWWinDesk) if ([gMSWWinDesk[k] isEqual:first]) [names addObject:DMSMKeyText(k)];   // (this display's Desktop 1's only)
    DMLog([NSString stringWithFormat:@"[macswitcher] Desktop 1's windows%@: %@", DMMSWIsMain() ? @"" : [NSString stringWithFormat:@" (%@)", DMMSWM().key], names.count ? [names componentsJoinedByString:@", "] : @"none"]);
}

// The Mac Switcher on again (MacSwitcher.h DMMSWBringBack, 1.5.2 item 14). What is there now: every window of a stage on the iPad's own screen and
// every minimized one, by key (keys) and by app (apps). NO when the stages can't be read (then nothing is left out).
static BOOL DMMSWSMAlive(NSMutableSet<NSString *> *keys, NSMutableSet<NSString *> *apps) {
    NSArray *recent = DMSMRecentStages();
    if (!recent) return NO;
    for (id al in recent) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) { [keys addObject:k]; [apps addObject:DMSMKeyBundle(k)]; } }
    }
    for (NSString *k in DMSMMinimizedSet()) { [keys addObject:k]; [apps addObject:DMSMKeyBundle(k)]; }
    return YES;
}
// ... and the stages on the iPad's own screen now, each as the keys of its windows that are not minimized (added to stages, most recent first), and
// the place of the stage on screen among them (NSNotFound: none -- the Home Screen, the App Switcher). MSWKept.h decides from them where the
// windows new since the off go and which desktop is current.
static NSUInteger DMMSWSMStagesNow(NSMutableArray<NSArray<NSString *> *> *stages) {
    id front = !DMSwitcherVisible() ? DMSMIPadStageShown() : nil;
    NSUInteger at = NSNotFound;
    for (id al in DMSMRecentStages()) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        NSMutableArray<NSString *> *keys = [NSMutableArray array];
        for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length && !DMSMIsMinimized(k) && ![keys containsObject:k]) [keys addObject:k]; }
        if (front && at == NSNotFound && [al isEqual:front]) at = stages.count;
        [stages addObject:keys];
    }
    return at;
}

// Asks for a desktop's windows together (its stage, in front; its newest window in front of the others). Returns the window expected in front
// (its key), nil when the desktop has no window (the Home Screen is asked for instead, if an app is in front).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID);   // (372: MSBDWebAppDock.m, silent restore/join)
static NSString *DMMSWSMShowDesk(NSInteger did, NSString *why) {
    NSArray *wins = DMMSWSMDeskWindows(did);
    NSMutableArray *kept = [NSMutableArray array];   // (372: a web app whose profile was last used with a newer web engine is not brought back)
    for (NSArray *w in wins) {
        NSString *b = w.count > 1 ? DMSMItemBundle(w[1]) : nil;
        if (b.length && MSBDWebAppEngineBlocksOpenSilent(b)) { DMLog([NSString stringWithFormat:@"[macswitcher] %@: not brought back: its profile was last used with a newer web engine", b]); continue; }
        [kept addObject:w];
    }
    wins = kept;
    NSUInteger i = [gMSWDesks indexOfObject:@(did)];
    // (1.8.7, another display: an empty desktop is that display's own empty state -- its switcher at environment 1 with every stage kept (S3) --
    //  asked for by a transition on that display with every window role empty, DMMSWSMRequestEmpty; its stages stay whole for their desktops)
    if (!DMMSWIsMain() && !wins.count) {
        if (DMMSWSMShownHere()) {
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ has no window: %@'s empty desktop", DMMSWDeskName(i), DMMSWM().key]);
            if (!DMMSWSMRequestEmpty(DMMSWIdentity(), why)) { DMLog(@"[macswitcher] the empty desktop could not be asked for: the windows stay"); gMSWSMDiag[1]++; }
        }
        return nil;
    }
    if (!wins.count) {
        // (a real Home: since 1.3.8 a plain Home keeps the desktop's windows on screen (SMHome.h's rule) -- the left desktop's windows would stay on
        //  the empty one; ours is labelled as our own and goes Home with them, SMHome.h DMSMGoHomeForReal)
        if (DMSMIPadStageShown()) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ has no window: the Home Screen", DMMSWDeskName(i)]); DMSMGoHomeForReal(@"an empty Mac Switcher desktop"); }
        return nil;
    }
    NSMutableArray *left = [NSMutableArray array];
    NSArray *plan = DMMSWSMPlan(wins, nil, left);
    id identity = DMMSWIdentity();   // (the display whose desktops are in use: its stages are asked for there)
    if (!plan || !DMSMRequestOnWhole(identity, @"MSBDDesktop", plan, DMSMNewWindowRoles(), plan.firstObject[0])) {
        // (never the left desktop's windows under the new desktop's name: the Home Screen; its windows stay in their stage, recorded on it, and
        //  come back with the next app opened there -- DMMSWSMJoin writes them into that launch)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@'s windows could not be asked for (%@): the Home Screen instead", DMMSWDeskName(i), why]);
        gMSWSMDiag[1]++; DMSM17DiagSoon();   // (iPadOS 17 diagnostics)
        if (!DMMSWIsMain()) { if (DMMSWSMShownHere()) DMMSWSMRequestEmpty(identity, why); return nil; }   // (another display: its empty desktop)
        if (DMSMIPadStageShown()) DMSMGoHomeForReal(@"a Mac Switcher desktop whose windows could not be asked for");
        return nil;
    }
    NSMutableArray *names = [NSMutableArray array]; for (NSArray *w in wins) if (![left containsObject:w[3]]) [names addObject:DMSMKeyText(w[3])];
    DMLog([NSString stringWithFormat:@"[macswitcher] %@'s windows asked for (%@): %@", DMMSWDeskName(i), why, [names componentsJoinedByString:@", "]]);
    // (more windows than a desktop holds -- a remove's merge: DMMSWSMAtCap(DMMSWSMCapMerge) answers MinimizeOldest, the one way this path has)
    DMMSWSMLeftOut(left, DMMSWDeskName(i));
    return wins.firstObject[3];
}

// A window card's still picture with our title bar above it, and where the two are on the screen (UIScreen's coordinate space).
static UIView *DMMSWSMCardPicture(UIView *card, CGRect *onScreen) {
    id<UICoordinateSpace> scr = (card.window.screen ?: DMMSWScreen()).coordinateSpace;   // (its own display's)
    CGRect r = [card convertRect:card.bounds toCoordinateSpace:scr];
    UIView *pic = [card snapshotViewAfterScreenUpdates:NO];
    UIView *bar = DMSMCardHasBar(card) ? objc_getAssociatedObject(card, kSMBarKey) : nil;
    if (bar) {   // (the window with its title bar: the card's picture alone was stretched over both in a drawn-again thumbnail)
        // (1.8.8.4: where the bar is drawn -- slid down with the menu bar over a window at the top edge, it is in the card's picture already: one bar)
        CGRect br = [card convertRect:CGRectMake(0, -kSMBarH + DMAutoHideSMSlideDrawn(bar), card.bounds.size.width, kSMBarH) toCoordinateSpace:scr], u = CGRectUnion(r, br);
        UIView *both = [[UIView alloc] initWithFrame:CGRectMake(0, 0, u.size.width, u.size.height)];
        UIView *barPic = [bar snapshotViewAfterScreenUpdates:NO];
        if (barPic) { barPic.frame = CGRectOffset(br, -u.origin.x, -u.origin.y); [both addSubview:barPic]; }
        if (pic) { pic.frame = CGRectOffset(r, -u.origin.x, -u.origin.y); [both addSubview:pic]; }
        pic = both.subviews.count ? both : nil; r = u;
    }
    if (onScreen) *onScreen = r;
    return pic;
}
// Leaving a desktop: each of its windows' pictures and places (its thumbnail is drawn from them when its windows change while away) and its Fit to
// Window arrangement; arriving: that desktop's arrangement back.
static void DMMSWSMNoteWinScreen(NSString *k) {
    if (!gMSWSMWinScreen) gMSWSMWinScreen = [NSMutableDictionary dictionary];
    for (NSString *o in [gMSWSMWinScreen allKeys]) if (!gMSWWinFrame[o]) [gMSWSMWinScreen removeObjectForKey:o];
    if (k.length) gMSWSMWinScreen[k] = NSStringFromCGSize(DMMSWScreen().bounds.size);
}
// A window of an away desktop (a row of DMMSWSMDeskWindows) for that desktop's drawn picture: where it was when it was left, while the screen has
// that shape; after a turn where Stage Manager's model has it, which fits every hidden stage to the new shape (DMSMFitHiddenStages). *turned: its
// kept picture shows the other shape. A place read from the file (no shape noted since the restart) counts while it is on the screen. A window that has
// not been left yet -- opened since its desktop came, or put on a desktop while that one was away -- has no place noted: the model's. Null: none known.
static CGRect DMMSWSMPlaceIn(NSArray *w, CGRect b, BOOL *turned) {
    NSString *f = gMSWWinFrame[w[3]], *s = gMSWSMWinScreen[w[3]];
    CGRect was = f.length ? CGRectFromString(f) : CGRectNull;
    BOOL same = f.length && (s ? CGSizeEqualToSize(CGSizeFromString(s), b.size) : CGRectContainsRect(b, was));
    *turned = !same;
    if (same) return was;
    CGRect now = DMSMAttrsFullScreen(w[2]) ? b : DMSMWindowFrameOfAttrs(w[2], b.size);
    return CGRectIsNull(now) ? was : now;
}
static void DMMSWSMLeave(NSInteger fromId) {
    if (!gMSWWinShots) gMSWWinShots = [NSMutableDictionary dictionary];
    for (UIView *card in DMMSWSMVisibleCards()) {
        NSString *k = DMSMCardKey(card);   // (each window by its key: two windows of one app have two pictures and places)
        CGRect r = CGRectNull;
        UIView *pic = DMMSWSMCardPicture(card, &r);
        if (pic) gMSWWinShots[k] = pic;
        gMSWWinFrame[k] = NSStringFromCGRect(r);
        DMMSWSMNoteWinScreen(k);
    }
    gMSWDesksDirty = YES;
    if (!DMMSWIsMain()) return;   // (Fit to Window's tiles are the iPad's)
    if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];
    gMSWFit[[@(fromId) stringValue]] = @{@"smslots": [gSMFitSlots copy] ?: @{}, @"smfree": [gSMFreeWindows allObjects] ?: @[]};
}
static void DMMSWSMArrive(NSInteger toId) {
    if (!DMMSWIsMain()) return;   // (Fit to Window's tiles are the iPad's: another display's desktop brings none)
    NSDictionary *fit = gMSWFit[[@(toId) stringValue]];
    [gMSWFit removeObjectForKey:[@(toId) stringValue]];
    gSMFitSlots = nil; [gSMFreeWindows removeAllObjects];
    NSDictionary *slots = fit[@"smslots"];
    if ([slots isKindOfClass:[NSDictionary class]] && slots.count) {
        gSMFitSlots = [NSMutableDictionary dictionary];
        for (id b in slots) if ([b isKindOfClass:[NSString class]] && [slots[b] isKindOfClass:[NSString class]]) gSMFitSlots[b] = slots[b];
    }
    NSArray *free = fit[@"smfree"];
    if ([free isKindOfClass:[NSArray class]]) for (id b in free) if ([b isKindOfClass:[NSString class]]) { if (!gSMFreeWindows) gSMFreeWindows = [NSMutableSet set]; [gSMFreeWindows addObject:b]; }
}

// Pictures cost the render server's memory (backboardd: a whole-screen picture is ~12.6 MB on the iPad 2; 8 desktops took it from 28 to 151 MB, and
// iPadOS then began closing processes for memory). So full pictures -- the screen and each of its windows -- are kept only for the desktop(s)
// left last (the ones a switch most likely goes back to: one on an iPad with less than 4 GB, two with more); an older desktop is drawn in the strip from its windows' places (wallpaper + each
// window's app icon, DMMSWSMComposedDesktop) and slides in live. The desktop on screen keeps none (they are taken again when it is left).
static NSMutableDictionary<NSNumber *, NSNumber *> *gMSWSMLeftAt;   // desktop id -> when it was left
static void DMMSWSMTrimPictures(NSInteger currentId) {
    for (NSString *k in [gMSWWinShots allKeys]) if (DMMSWSMRecordOf(k).integerValue == currentId) [gMSWWinShots removeObjectForKey:k];
    NSArray<NSNumber *> *byAge = [[gMSWShots allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        double ta = gMSWSMLeftAt[a].doubleValue, tb = gMSWSMLeftAt[b].doubleValue;
        return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
    }];
    // (one picture on an iPad with less than 4 GB -- the one to go back to --, two with more: measured on the iPad 2 (2 GB), the two pictures, a
    //  window's and the Home Screen's were ~37 MB of the render server's memory, given back when they were let go)
    NSUInteger keep = [NSProcessInfo processInfo].physicalMemory >= 3.5e9 ? 2 : 1;
    NSMutableArray *dropped = [NSMutableArray array];
    for (NSUInteger i = keep; i < byAge.count; i++) {
        NSNumber *did = byAge[i];
        [gMSWShots removeObjectForKey:did]; [gMSWShotSet removeObjectForKey:did];
        for (NSString *k in [gMSWWinShots allKeys]) if ([DMMSWSMRecordOf(k) isEqual:did]) [gMSWWinShots removeObjectForKey:k];
        [dropped addObject:did];
    }
    if (dropped.count) DMLog([NSString stringWithFormat:@"[macswitcher] pictures kept for the %lu desktop(s) left last; let go: desktop %@", (unsigned long)keep, [dropped componentsJoinedByString:@", "]]);
}

// The arriving desktop's picture, for the slide: as it was left while its windows are still the same, else drawn from its windows' pictures; an
// empty desktop is the Home Screen, which every desktop shares (the last picture of it, from whichever desktop showed it). nil = none yet (a
// desktop not seen since the respring): the slide then waits for the live desktop.
// (the Home Screen as last left: the picture of any empty desktop, and what is behind a drawn desktop's windows -- each display's own, 1.8.7: its
//  model's, MSWDisplays.h; another display's empty desktop is its wallpaper with its bar and Dock)
#define gMSWSMHomeShot (DMMSWM()->homeShot)
static UIView *DMMSWSMHomeBackdrop(CGRect b);
static BOOL DMMSWSMHomeBackdropOK(CGRect b);
static void DMMSWSMFreePictures(void) { gMSWMain->homeShot = nil; for (NSString *k in gMSWModels) gMSWModels[k]->homeShot = nil; }   // (memory pressure, MacSwitcher.h DMMSWFreePictures: an empty desktop slides in live until it is left again)
// A picture view is in one place at a time: one that is on the slide's strip already -- the left desktop's own, or another slot's: the same desktop
// asked for again by a re-aim or the fingers' take, two empty desktops sharing the Home Screen's -- is given as a picture of it; moving it left its
// first slot black (1.4.1 logic test H-1: a far switch's own picture taken for the fingers' slot beside it).
static UIView *DMMSWSMNotOnStrip(UIView *pic) {
    if (pic && gMSWSlStrip && [pic isDescendantOfView:gMSWSlStrip]) return [pic snapshotViewAfterScreenUpdates:NO];
    return pic;
}
static UIView *DMMSWSMDeskPicture(NSInteger did, CGRect b) {
    DMMSWDropProtectedPictures();
    UIView *shot = gMSWShots[@(did)];
    NSArray *set = DMMSWWindowSet(did);
    // (a picture taken while the iPad stood the other way is not that desktop now: it slid in portrait on an iPad lying in landscape, zoomed to fill
    //  the screen, and turned right at the reveal -- KT, iPadOS 18.5, 25 Dec. The other engines never took one, DMMSWDeskPicture. Drawn from its
    //  windows then; the picture is kept for when the iPad stands that way again)
    if (shot && CGSizeEqualToSize(shot.bounds.size, b.size) && [gMSWShotSet[@(did)] isEqualToArray:set]) {
        // (a kept picture drawn from its windows without the Home Screen's picture -- a window landed on that desktop, MacSwitcher.h
        //  DMMSWDeskTakesWindow --: the shared windows again at this slide, as when it was drawn)
        if ([objc_getAssociatedObject(shot, kMSWDrawnKey) boolValue] && !DMTestFlag("/tmp/msw-sm-noshared")) objc_setAssociatedObject(shot, kMSWSharedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return DMMSWSMNotOnStrip(shot);
    }
    // (a desktop with windows and no picture as it was left -- one desktop keeps its pictures on an iPad under 4 GB (DMMSWSMTrimPictures), none
    //  after a respring --: drawn from its windows, each one's picture where it is kept, else its place as a card with its app's icon, over the
    //  Home Screen as last left or the wallpaper (DMMSWSMComposedDesktop), as the other engines draw such a desktop from its parts
    //  (MacSwitcher.h DMMSWDeskPicture). It slid in live before, and a live slide can be neither re-aimed nor taken by the fingers -- 1.4.1
    //  logic test H-2. Debug /tmp/msw-sm-nodrawn = before.)
    NSArray *wins = DMMSWSMDeskWindows(did);
    if (wins.count) {
        if (DMTestFlag("/tmp/msw-sm-nodrawn")) {
            NSUInteger have = 0; for (NSArray *w in wins) if (gMSWWinShots[w[3]]) have++;
            return have && (gMSWWallContents || DMMSWSMHomeBackdropOK(b)) ? DMMSWSMComposedDesktop(did, b) : nil;
        }
        return DMMSWSMComposedDesktop(did, b);
    }
    // (an empty desktop: the Home Screen as last left; none yet -- a respring, or let go under memory pressure --: nil, and the shared picture
    //  draws it, the wallpaper with the Home Screen, the Dock and the menu bar live, MacSwitcher.h DMMSWDeskPicture)
    // (each empty desktop a view of its own on that picture, DMMSWSMHomeBackdrop -- none when it was taken while the iPad stood the other way, as above,
    //  or cannot be shared. The picture itself went to both sides of a desktop between two empty ones: a view is in one place, the slide gave it to the
    //  left one, the right one stood without a picture, and a followed swipe to it went back every time -- KT, iPadOS 18.5, 25 Dec: seven in a row)
    // (debug /tmp/msw-onehome: that one picture again, as before)
    return DMTestFlag("/tmp/msw-onehome") ? DMMSWSMNotOnStrip(gMSWSMHomeShot) : DMMSWSMHomeBackdrop(b);
}
// The switch, with a Mac's slide. Measured on the iPad 2 (3 Oct): asking Stage Manager for a desktop's stage blocks SpringBoard's main thread
// for ~0.4 s (it sets up the whole transition at once) and the cards then settle within a few frames -- a slide started after that left the
// screen frozen for ~0.7 s first. So the slide is started FIRST, with the arriving desktop's picture: a committed animation is played by the
// render server while the main thread is busy. A frame later, under it, the stage is asked for (or the Home Screen); once the window cards are
// drawn still (and the slide is over) the cover fades to the live screen. No picture of the arriving desktop yet: the left desktop's picture
// covers the screen until the live desktop is drawn, then slides away over it.
// launching: the window whose launch brings this desktop (its key; the launch's own transition asks for the stage, DMMSWSMJoin), or nil.
// v: the fingers' speed when a side swipe brings the desktop (0 from rest). The slide is the shared one (MacSwitcher.h, DMMSWSlBegin / Finish /
// Reveal): begun by the fingers already (the tracker), or here with the arriving desktop's picture.
// A side swipe or a Control-arrow while the slide runs gives it another aim (DMMSWSMRedirect), as with the other engines (MacSwitcher.h
// DMMSWSwRedirect): the slide goes on from where it is, at the speed it has, to the next desktop that way -- or back --, and under the cover
// Stage Manager is asked for that desktop's stage instead; a desktop only passed is never revealed (its Fit arrangement is kept, no pictures are
// taken of it). An aim's change, wait and reveal belong to it (gMSWSMAimGen): an older aim's wait ends doing nothing. Not for a launch's switch
// (its transition asks for the stage), a switch with its own follow-up (a remove), a live slide (no picture to go on with), Reduce Motion's
// cross-fade, or once the reveal began: the desktop then comes right after, as before (gMSWPendingSide).
static NSInteger gMSWSMQueued = 0;           // (Reduce Motion: side requests made during the cross-fade, taken one by one at each switch's end, H-4)
static NSUInteger gMSWSMAimGen = 0;          // (the aim)
static NSUInteger gMSWSMAimTo = 0;           // the desktop place it goes to now
static NSInteger gMSWSMAimSlot = 0;          // that desktop's picture's slot on the strip (screens from the left desktop's)
static BOOL gMSWSMAimRedirectable = NO, gMSWSMAimSlid = NO, gMSWSMAimHasPic = NO;
static BOOL gMSWSMSwChanged = NO;            // (a stage was asked for in this switch already: a redirect leaves that desktop again first)
static NSUInteger gMSWSMSwRedirects = 0;
// what the whole switch keeps from its start
static NSUInteger gMSWSMSwFrom = 0;
static NSInteger gMSWSMSwFromId = 0;
static UIView *gMSWSMSwOld;
static BOOL gMSWSMSwLeftHome = NO;
static CFTimeInterval gMSWSMSwT0 = 0, gMSWSMSwT1 = 0;
static CGFloat gMSWSMSwV = 0;
static NSString *gMSWSMSwWhy, *gMSWSMSwLaunching;
static void (^gMSWSMSwDone)(void);
static void DMMSWSMAimChange(NSUInteger gen);
static void DMMSWSMSwitch(NSUInteger to, NSString *why, NSString *launching, CGFloat v, void (^done)(void)) {
    BOOL fromGesture = gMSWTrackCommit && gMSWSlRoot != nil;
    if (to >= gMSWDesks.count || to == gMSWCur || gMSWSwitching || gMSWTrack == 2 || (gMSWTrack == 3 && !fromGesture)) { if (done) done(); return; }
    DMDesktopTypingEnd(@"a desktop switch");   // (1.8.8.1: a name or a sticky note being typed ends first, also for a switch not made from the view)
    DMSMStripPresentationEnd(@"a desktop slides in");   // (a strip a swipe brought out goes before the stages change: StatusBar.x)
    gMSWSwitching = YES;
    gMSWSMQuietUntil = CACurrentMediaTime() + 5.0;   // (DMMSWSMApply stays out of it until the slide is over)
    CFTimeInterval t0 = CACurrentMediaTime();
    DMMSWRecBegin([NSString stringWithFormat:@"switch (%@, Stage Manager)", why]);   // (debug measurement, /tmp/msw-rec: a followed gesture's recording is named)
    DMMSWMark(@"switch");
    NSUInteger from = gMSWCur;
    NSInteger fromId = DMMSWCurId(), toId = gMSWDesks[to].integerValue;
    BOOL wasOpen = gMSWOpen, leftHome = DMMSWIsMain() ? DMFrontApp() == nil : DMMSWSMShownHere() == nil;   // (another display: its empty desktop)
    UIView *old = gMSWSlOld, *pic = gMSWSlSide[to > from ? 1 : 0];
    if (!fromGesture) {
        old = DMMSWLeftPicture(wasOpen);
        // (the arriving desktop's picture: Stage Manager's own -- as it was left, or drawn from its windows -- else the shared one, the wallpaper with
        //  the Home Screen live for an empty desktop not seen since a respring (MacSwitcher.h DMMSWDeskPicture): every switch is a picture slide that
        //  a side request can re-aim and the fingers can take; 1.4.1 logic test H-2. Debug /tmp/msw-sm-nodrawn = before: Stage Manager's own only.)
        pic = old ? (DMTestFlag("/tmp/msw-sm-nodrawn") ? DMMSWSMDeskPicture(toId, DMMSWScreen().bounds) : DMMSWDeskPicture(to, DMMSWScreen().bounds)) : nil;
        if (wasOpen) DMMSWCloseUnderSlide();
        DMMSWSlBegin(old, to < from ? pic : nil, to > from ? pic : nil);
    }
    gMSWSMSwFrom = from; gMSWSMSwFromId = fromId; gMSWSMSwOld = old; gMSWSMSwLeftHome = leftHome; gMSWSMSwT0 = t0; gMSWSMSwV = v;
    gMSWSwFrom = from;   // (the shared strip's left desktop: the fingers' take of the running slide reads it, MacSwitcher.h DMMSWGrabOffset / Decide / Pictures)
    gMSWSMSwWhy = why; gMSWSMSwLaunching = launching; gMSWSMSwDone = done; gMSWSMSwChanged = NO; gMSWSMSwRedirects = 0;
    NSUInteger gen = ++gMSWSMAimGen;
    gMSWSMAimTo = to; gMSWSMAimSlot = to > from ? 1 : -1; gMSWSMAimSlid = NO; gMSWSMAimHasPic = pic != nil;
    gMSWSMAimRedirectable = pic && gMSWSlRoot && !launching && !done;
    if (gMSWSlRoot) {   // (which desktop each slot shows: a redirect goes on only where the next slot is free or shows that desktop)
        DMMSWSlSetPlace(0, from);
        if (fromGesture || DMTestFlag("/tmp/msw-sm-oldplaces")) {   // (the tracker's own slide: the desktops on either side)
            if (gMSWSlSide[0] && from > 0) DMMSWSlSetPlace(-1, from - 1);
            if (gMSWSlSide[1] && from + 1 < gMSWDesks.count) DMMSWSlSetPlace(1, from + 1);
        } else if (pic) DMMSWSlSetPlace(to > from ? 1 : -1, to);
        // (any other switch has the ARRIVING desktop's picture beside the left one, also for a far switch -- as MacSwitcher.h DMMSWSwitchGo marks it. It
        //  was marked as the neighbour's: a far switch (the strip, D3 -> D1) then looked like a slide in desktop order, the fingers took it and the
        //  slot for D1 two screens away took D1's picture from the slot beside -- black there --, and the lift landed on the wrong desktop; 1.4.1
        //  logic test H-1. Now a far switch is taken by no fingers (DMMSWSMCanTake: not in order), its side swipe comes at the lift, as with the other
        //  engines. Debug /tmp/msw-sm-oldplaces = before.)
    }
    if (pic) DMMSWSlFinish(to > from ? 1 : -1, v, ^{ if (gen == gMSWSMAimGen) gMSWSMAimSlid = YES; });   // (committed with this turn of the run loop, before the stage is asked for)
    gMSWSMSwT1 = CACurrentMediaTime();
    if (launching) DMMSWSMAimChange(gen);   // (inside the launch's transition: the stage is the launch's own)
    else DMMSWAfter((wasOpen ? kMSWViewFade : 1.0 / 60.0), ^{ DMMSWSMAimChange(gen); });   // (a frame later, under the slide -- after the Mac Switcher's view has faded over it, when it was open)
}
// The switch is over (the reveal is done): the left desktop's picture is its thumbnail; the new one is drawn live.
static void DMMSWSMSwitchEnd(NSInteger toId) {
    UIView *old = gMSWSMSwOld;
    NSInteger fromId = gMSWSMSwFromId;
    void (^done)(void) = gMSWSMSwDone;
    CFTimeInterval t0 = gMSWSMSwT0;
    gMSWSMSwOld = nil; gMSWSMSwDone = nil; gMSWSMSwLaunching = nil; gMSWSMAimRedirectable = NO;
    if (old && fromId != toId && [objc_getAssociatedObject(old, kMSWNotKeptKey) boolValue]) [gMSWShots removeObjectForKey:@(fromId)];   // (drawn from its parts, DMMSWLeftPictureNow: so is its tile)
    else if (old && fromId != toId) {
        if (!gMSWShots) gMSWShots = [NSMutableDictionary dictionary];
        if (!gMSWShotSet) gMSWShotSet = [NSMutableDictionary dictionary];
        if (!gMSWSMLeftAt) gMSWSMLeftAt = [NSMutableDictionary dictionary];
        gMSWShots[@(fromId)] = old; gMSWShotSet[@(fromId)] = DMMSWWindowSet(fromId); gMSWSMLeftAt[@(fromId)] = @(CACurrentMediaTime());
    }
    [gMSWShots removeObjectForKey:@(toId)];
    DMMSWSMTrimPictures(toId);
    gMSWSwitching = NO;
    if (gMSWTrack == 3) gMSWTrack = 0;
    gMSWSMQuietUntil = CACurrentMediaTime() + 1.0;
    DMMSWRecEndAfter(0.5);
    gMSWSMDiag[0]++; gMSWSMDiag[4] = (unsigned)MIN(99999.0, (CACurrentMediaTime() - t0) * 1000.0); DMSM17DiagSoon();   // (iPadOS 17 diagnostics)
    if (done) done();
    // (a side swipe or a Control-arrow made while this switch ran that could not re-aim it: its desktop comes now; it was kept in
    //  gMSWPendingSide and only an Aerial switch's end took it, so here it was lost, or came at a later switch)
    NSInteger pend = gMSWPendingSide; gMSWPendingSide = 0;
    // (the side requests made while this switch ran: under Reduce Motion every one counted (gMSWSMQueued, H-4), else the one kept for right after
    //  (pend); one desktop at a time -- the rest waits for the next switch's end. A request towards no desktop is dropped.)
    NSInteger q = gMSWSMQueued + pend; gMSWSMQueued = 0;
    if (q) {
        NSInteger step = q > 0 ? 1 : -1, to = (NSInteger)gMSWCur + step;
        if (to >= 0 && to < (NSInteger)gMSWDesks.count) {
            gMSWSMQueued = q - step;
            DMLog(gMSWSMQueued ? [NSString stringWithFormat:@"[macswitcher] the side swipe made on the way: its desktop comes now (Stage Manager; %ld more after it)", (long)labs(gMSWSMQueued)]
                               : @"[macswitcher] the side swipe made on the way: its desktop comes now (Stage Manager)");
            DMMSWSMSwitch((NSUInteger)to, @"side swipe made on the way", nil, 0, nil);
            if (!gMSWSwitching) gMSWSMQueued = 0;   // (it could not start: nothing waits on it)
        }
    }
}
// (MacSwitcher.h DMMSWEndOtherDisplay and DMMSWGiveUpSwitch: a switch on a display that went, or the Mac Switcher going off meanwhile -- its aim
//  given up, so its change, its wait and its reveal's end do nothing; the slide is gone already)
static void DMMSWSMAbort(void) {
    gMSWSMAimGen++; gMSWSMAimRedirectable = NO; gMSWSMSwOld = nil; gMSWSMSwDone = nil; gMSWSMSwLaunching = nil; gMSWSMQueued = 0;
    gMSWSMQuietUntil = CACurrentMediaTime() + 1.0;
}
// The aim's change: the stage of the desktop it goes to is asked for under the slide (the left desktop is left first: its windows' pictures, still
// the ones under the cover, and its arrangement; a desktop a redirect only passed keeps its arrangement, no pictures), then the wait for its window
// cards to be drawn still, then the reveal.
static void DMMSWSMAimChange(NSUInteger gen) {
    if (gen != gMSWSMAimGen || !gMSWSwitching) return;   // (re-aimed before this ran: the newer aim's change runs instead)
    CFTimeInterval t2 = CACurrentMediaTime();
    NSUInteger to = gMSWSMAimTo, from = gMSWSMSwFrom;
    NSInteger toId = gMSWDesks[to].integerValue;
    if (!gMSWSMSwChanged) {
        DMMSWSMLeave(gMSWSMSwFromId);   // (its windows' pictures: still the ones under the cover)
        if (gMSWSMSwLeftHome && gMSWSMSwOld && ![objc_getAssociatedObject(gMSWSMSwOld, kMSWNotKeptKey) boolValue]) gMSWSMHomeShot = gMSWSMSwOld;
    } else {
        if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];   // (only passed: its arrangement as it came, nothing of it was drawn for it)
        gMSWFit[[@(DMMSWCurId()) stringValue]] = @{@"smslots": [gSMFitSlots copy] ?: @{}, @"smfree": [gSMFreeWindows allObjects] ?: @[]};
        gMSWDesksDirty = YES;
    }
    gMSWSMSwChanged = YES;
    gMSWCur = to;
    DMMSWSMArrive(toId);
    if (DMMSWIsMain()) {   // (Finder's windows: the left desktop's away, the new one's back -- the iPad's; another display has none of them)
        if (gNativeActive) DMNativeSetActive(nil);
        gMSWSwitching = NO; DMMSWApply(); gMSWSwitching = YES;
    }
    NSString *want = gMSWSMSwLaunching ?: DMMSWSMShowDesk(toId, gMSWSMSwRedirects ? @"redirect" : gMSWSMSwWhy);
    DMMSWSave();
    DM_FEATURE_MARK("mac-switcher-desktops-sm");
    CFTimeInterval t3 = CACurrentMediaTime();
    DMMSWMark([NSString stringWithFormat:@"stage asked (%.1f ms)", (t3 - t2) * 1000]);
    // (Stage Manager has drawn the new desktop: its stage in front holding that window (or the Home Screen), and the window cards standing
    //  still for 3 frames -- the model names the stage before its cards are in place. At most 1.2 s.)
    __block int frames = 0, settled = 0;
    __block BOOL fitDone = NO;
    __block NSString *drawnBefore = nil;
    __block void (^wait)(void);
    BOOL hasPic = gMSWSMAimHasPic;
    void (^w)(void) = ^{
        if (gen != gMSWSMAimGen) { wait = nil; return; }   // (re-aimed: the newer aim waits for its own desktop)
        frames++;
        BOOL there;
        id shown = DMMSWIsMain() ? DMSMIPadStageShown() : DMMSWSMShownHere();   // (the stage the display shows: the iPad's own, another's own)
        if (want) {
            there = NO;
            if (shown) for (id it in DMSMStageItemsMap(shown)) if (DMMSWSMSameWindow(DMSMItemKey(it), want)) there = YES;
        } else there = shown == nil;
        NSString *drawn = DMMSWSMCardsDrawn();
        if (there && [drawn isEqualToString:drawnBefore]) settled++; else settled = 0;
        drawnBefore = drawn;
        BOOL slideOver = !hasPic || gMSWSMAimSlid || !gMSWSlRoot;
#if DEBUG
        if (DMTestFlag("/tmp/msw-sm-drawlog")) DMLog([NSString stringWithFormat:@"[mswdraw] +%.0f ms frame %d there %d settled %d slide over %d: %@", (CACurrentMediaTime() - t3) * 1000, frames, there, settled, slideOver, drawn.length ? drawn : @"-"]);
#endif
        // (Fit to Window: the arriving desktop is tiled under the cover once its stage is drawn -- the tick did it after the reveal, and a desktop
        //  that was not tiled yet jumped into its tiles in front of the user; then the cards settle again)
        if (settled >= 3 && !fitDone && frames < 60 && DMFitEnabled() && DMMSWIsMain()) {
            fitDone = YES; settled = 0; drawnBefore = nil;
            gMSWSwitching = NO; DMSMFitTick(NO); gMSWSwitching = YES;
        }
        if ((settled < 3 || !slideOver) && frames < 72) { DMMSWAfter(1.0 / 60.0, wait); return; }
        wait = nil;
        gMSWSMAimRedirectable = NO;   // (the reveal begins: a side swipe from now on brings the next desktop right after)
        CFTimeInterval t4 = CACurrentMediaTime();
        DMMSWMark([NSString stringWithFormat:@"cards drawn (%d frames)", frames]);
        void (^end)(void) = ^{ if (gen == gMSWSMAimGen) DMMSWSMSwitchEnd(toId); };   // (given up on the way -- DMMSWSMAbort --: it ended there)
        if (hasPic) DMMSWSlReveal(kMSWRevealFade, end);   // (the picture has slid in: the live screen shows through)
        else DMMSWSlLive(to > from ? 1 : -1, gMSWSMSwV, end);   // (no picture of it: the live desktop, drawn now, slides in)
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ -> %@ (%@, Stage Manager, %@%@): cover%@ %.1f ms, stage asked %.1f ms (%.0f ms after the start), drawn after %d frames (%.0f ms%@); drawn: %@",
            DMMSWDeskName(from), DMMSWDeskName(to), gMSWSMSwWhy, hasPic ? @"picture slide" : @"live slide", gMSWSMSwRedirects ? [NSString stringWithFormat:@", %lu redirect(s)", (unsigned long)gMSWSMSwRedirects] : @"",
            hasPic ? @" + slide" : @"", (gMSWSMSwT1 - gMSWSMSwT0) * 1000, (t3 - t2) * 1000, (t3 - gMSWSMSwT0) * 1000, frames, (t4 - t3) * 1000,
            settled >= 3 ? @"" : @", not settled: went on anyway", drawnBefore.length ? drawnBefore : @"no window"]);
    };
    wait = w;
    DMMSWAsync(wait);
}
// The fingers take the running slide (MacSwitcher.h DMMSWTrackGrabEngage: a side swipe made while it runs, Reduce Motion off), as with the other
// engines: it stops under them and follows them over the desktops on either side; at the lift it goes on to the desktop they chose -- the switch's
// new aim, that desktop's stage asked for under the cover (a desktop only passed keeps its arrangement). Only where a re-aim may happen.
static BOOL DMMSWSMCanTake(void) {
    if (!gMSWSMAimRedirectable) return NO;
    for (NSNumber *k in gMSWSlPlaces) if (gMSWSlPlaces[k].integerValue != (NSInteger)gMSWSMSwFrom + k.integerValue) return NO;   // (the strip in desktop order)
    return gMSWSlPlaces.count > 0;
}
static NSUInteger DMMSWSMAimPlace(void) { return gMSWSMAimTo; }
static void DMMSWSMTaken(void) {   // (the aim it had is given up: its landing and wait do nothing; the stage its change asked for stays until the lift)
    gMSWSMAimGen++; gMSWSMAimSlid = NO;
    gMSWSMQuietUntil = CACurrentMediaTime() + 20.0;   // (the fingers may hold it a while: the tick stays out until the lift's aim is in)
    DM_FEATURE_MARK("mac-switcher-take-slide-sm");
}
static void DMMSWSMTakenLift(NSInteger k, CGFloat v) {
    NSUInteger place = (NSUInteger)((NSInteger)gMSWSMSwFrom + k);
    if (place >= gMSWDesks.count || !DMMSWSlEnsurePic(k, place)) { k = 0; place = gMSWSMSwFrom; }
    NSUInteger gen = ++gMSWSMAimGen;
    gMSWSMAimTo = place; gMSWSMAimSlot = k; gMSWSMAimSlid = NO; gMSWSMAimHasPic = YES; gMSWSMSwRedirects++;
    gMSWSMQuietUntil = CACurrentMediaTime() + 5.0;
    DMMSWMark([NSString stringWithFormat:@"lifted (a taken slide): to %@ (slot %+ld, %.0f pt/s)", DMMSWDeskName(place), (long)k, v]);
    gMSWSlMaxAway = 3000.0;
    DMMSWSlFinishTo(k, v, ^{ if (gen == gMSWSMAimGen) gMSWSMAimSlid = YES; });
    gMSWSlMaxAway = 900.0;
    // (the chosen desktop's stage under the cover -- the one asked for already when the fingers took it, again -- a frame later, as every stage
    //  this switch asks for: the lift runs inside SpringBoard's own end of the gesture, and a stage asked for in there made SpringBoard's switcher
    //  fail its own assertion at that end -- -[SBFluidSwitcherViewController handleFluidSwitcherGestureManager:didEndGesture:], iPad 2 crash
    //  21:32:57 on the first build of this)
    DMMSWAfter(1.0 / 60.0, ^{ DMMSWSMAimChange(gen); });
}
// A side swipe or a Control-arrow while the switch runs (MacSwitcher.h DMMSWSideRequest via DMMSWSwRedirect): the slide's new aim. NO = it
// cannot be re-aimed now (the desktop comes right after, gMSWPendingSide).
static BOOL DMMSWSMRedirect(NSInteger side, CGFloat v, NSString *why) {
    if (!side || !gMSWSwitching || !gMSWSlRoot || !gMSWSMAimRedirectable || gMSWTrack == 1 || gMSWTrack == 2) return NO;
    if (MSBReduceMotion() && !DMTestFlag("/tmp/msw-sm-noqueue")) {
        // (a cross-fade: one desktop after the other, as the other engines' cross-fades -- and every request counts: each is taken in turn when the
        //  running switch ends (DMMSWSMSwitchEnd), as MacSwitcher.h queues them during its cross-fade (gMSWSwQueued). Only the last one was kept
        //  (gMSWPendingSide), so three quick presses moved one desktop; 1.4.1 logic test H-4. Debug /tmp/msw-sm-noqueue = before.)
        NSInteger to = (NSInteger)gMSWSMAimTo + gMSWSMQueued + side;
        if (to < 0 || to >= (NSInteger)gMSWDesks.count) {
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ during the cross-fade: no desktop on that side (Stage Manager)", why]);
            return YES;
        }
        gMSWSMQueued += side;
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ during the cross-fade: the next one starts when it ends (Stage Manager, %+ld waiting)", why, (long)gMSWSMQueued]);
        return YES;
    }
    if (MSBReduceMotion()) return NO;
    NSInteger to = (NSInteger)gMSWSMAimTo + side, k = gMSWSMAimSlot + side;
    if (to < 0 || to >= (NSInteger)gMSWDesks.count) {
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ while sliding to %@: no desktop on that side, it slides on", why, DMMSWDeskName(gMSWSMAimTo)]);
        return YES;
    }
    NSNumber *there = gMSWSlPlaces[@(k)];
    if (there && there.integerValue != to) return NO;   // (that slot shows another desktop)
    // (its picture beside the slide: Stage Manager's own or the shared one -- there always is one now, H-2; a picture already on the strip is given
    //  as a picture of it, H-1)
    if (!DMMSWSlPicAt(k) && !DMMSWSlEnsurePic(k, (NSUInteger)to)) return NO;
    // (the speed: the slide's own where it is -- no jump in its motion; moving the other way it turns back on the spring --, or the fingers' when
    //  they flicked that way faster)
    CGFloat now = DMMSWSlSpeedNow(), dir = side > 0 ? -1.0 : 1.0, vv = (v * dir > 0 && v * dir > now * dir) ? v : now;
    NSUInteger gen = ++gMSWSMAimGen;
    BOOL changed = gMSWSMSwChanged;
    gMSWSMAimTo = (NSUInteger)to; gMSWSMAimSlot = k; gMSWSMAimSlid = NO; gMSWSMAimHasPic = YES; gMSWSMSwRedirects++;
    gMSWSMQuietUntil = CACurrentMediaTime() + 5.0;
    DMMSWRecBegin([NSString stringWithFormat:@"redirect (%@)", why]);
    DMMSWMark([NSString stringWithFormat:@"redirect to %@ (slot %+ld, slide at %.0f pt, %.0f pt/s)", DMMSWDeskName((NSUInteger)to), (long)k, DMMSWSlOffsetNow(), vv]);
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ while the slide runs: on to %@ (Stage Manager; %@, the slide at %.0f pt, %.0f pt/s)", why, DMMSWDeskName((NSUInteger)to),
        changed ? [NSString stringWithFormat:@"%@'s stage was asked for, it is left again", DMMSWDeskName(gMSWCur)] : @"no stage asked for yet", DMMSWSlOffsetNow(), vv]);
    DM_FEATURE_MARK("mac-switcher-redirect-sm");
    gMSWSlMaxAway = 3000.0;   // (a slide sent back the other way turns on its spring, ~80 pt further at most, as a Mac's does -- no stop and jump)
    DMMSWSlFinishTo(k, vv, ^{ if (gen == gMSWSMAimGen) gMSWSMAimSlid = YES; });
    gMSWSlMaxAway = 900.0;
    // (the stage the slide was going to is asked for already: the new one's a frame later -- never from inside the call that asked, which can be
    //  SpringBoard's own end of a swipe (DMMSWSideRequest at the lift): a stage asked for in there fails SpringBoard's assertion at that end, see
    //  DMMSWSMTakenLift; else the first aim's change, waiting its frame (or the Mac Switcher's view fading away), finds itself re-aimed and does
    //  nothing -- this aim's runs after that same wait)
    DMMSWAfter((changed ? 1.0 / 60.0 : kMSWViewFade), ^{ DMMSWSMAimChange(gen); });
    return YES;
}
static void DMMSWSMSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void)) { DMMSWSMSwitch(to, why, nil, v, done); }

// A desktop removed (MacSwitcher.h DMMSWRemoveDesktop): its windows are recorded on the neighbour now; shown together at once when that is the
// desktop on screen with a window in front, else when it is shown next. The desktop that was on screen itself: its windows are shown on the
// neighbour it slid to even when that one had none (the Home Screen) -- they went with the slide and stayed away until something opened there
// (iPad 2, 4 Oct: App Store's desktop removed next to an empty one; on a Mac, and with our other engines, the windows stay in sight).
static void DMMSWSMMerged(NSUInteger into) {
    BOOL front = DMMSWIsMain() ? DMFrontApp() != nil : DMMSWSMShownHere() != nil;   // (the display whose desktops are in use shows a stage)
    if (into != gMSWCur || (!front && !gMSWRemovingCurrent) || (DMMSWIsMain() && DMSwitcherVisible())) return;
    DMMSWSMShowDesk(DMMSWCurId(), @"a desktop was removed");
}

// A window on another desktop (not minimized): its launch brings that desktop (DMSMAddToStage leaves it to the launch; SMDesktop.h's
// DMSMDeskOnOtherDesktop: SpringBoard's stage request for it is that desktop's switch). k: the window's key; an app key (an icon tap, which knows
// only the app) -- the app's windows: elsewhere only when none of them is on the current desktop (then the app's newest window brings its desktop;
// a window of the app here comes forward as before).
static BOOL DMMSWSMElsewhere(NSString *k) {
    if (!DMMSWMulti() || !DMSMEngine() || !k.length) return NO;
    NSInteger cur = DMMSWCurId();
    BOOL away = NO;
    for (NSNumber *d in gMSWDesks)
        for (NSArray *w in DMMSWSMDeskWindows(d.integerValue)) {
            if (!DMMSWSMSameWindow(w[3], k)) continue;
            if (d.integerValue == cur) return NO;
            away = YES;
        }
    return away;
}

// ---- a window dragged onto another desktop in the Mac Switcher (MacSwitcher.h: DMMSWMoveRecords when the finger lifts, DMMSWMoveFinish when the
// thumbnail has landed) ----
// A desktop holds as many windows as a stage can (DMSMWindowCap()); a window dragged onto a FULL one does what DMMSWSMAtCap(DMMSWSMCapDrop)
// says -- today the drop is refused (MacSwitcher.h shakes it; macOS has no such limit, so the closest Mac-like answer is "no room there": nothing
// changes). Otherwise, when the finger lifts, the window is recorded on that desktop (the tick stays out of it); when its thumbnail has landed, its
// picture and place are kept for that desktop's picture and it leaves this desktop's stage the way Stage Manager takes a window out of a stage
// itself (none left: the Home Screen). The window then waits in a stage of its own, as every window of a desktop that is not shown does, until its
// desktop comes (DMMSWSMShowDesk asks for them all together then, the window among them). Fit to Window: it leaves this desktop's arrangement (the
// engine's Fit tick tiles the rest again) and is placed in the other desktop's when that desktop comes (DMMSWSMSwitch's Fit pass).
static BOOL DMMSWSMDeskFull(NSInteger did) { return DMMSWSMDeskWindows(did).count >= DMSMWindowCap(); }
static BOOL DMMSWSMDropRefused(NSInteger did) { return DMMSWSMDeskFull(did) && DMMSWSMAtCap(DMMSWSMCapDrop, NO) == DMMSWSMCapRefuse; }
// Fit to Window per desktop: the window joins the other desktop's arrangement in front -- the first tile for the new count, the windows tiled there
// keeping their places (FitPlan.h) --, tiled when that desktop comes (its arrangement then covers exactly its windows: the engine's Fit tick keeps
// it) -- as the other engines do (DMMSWFitMove). Without this the arriving desktop asked "Where should ... go?" for it as for a third window opened
// there (iPad 2, 4 Oct, sm27); a window put on a desktop by hand is not one. A window left out of Fit (No Fit) stays out of it there. The order of
// the windows already tiled there: their slots' order.
// Four tiles there already (Fit's own four: a desktop may hold more windows than that since 1.3.6): it is a regular window over them, the four
// keep their places -- the other engines' rule (DMMSWFitMove; SMFitPlan.h's DMSMFitFourKept when that desktop comes).
static void DMMSWSMFitJoin(NSString *b, NSInteger toId) {   // (b: the window's key -- Fit's slots are kept by window key, M-2)
    if (!DMFitEnabled() || !b.length) return;
    NSString *k = [@(toId) stringValue];
    NSDictionary *st = [gMSWFit[k] isKindOfClass:[NSDictionary class]] ? gMSWFit[k] : nil;
    NSDictionary *was = [st[@"smslots"] isKindOfClass:[NSDictionary class]] ? st[@"smslots"] : @{};
    NSMutableArray *free = [st[@"smfree"] isKindOfClass:[NSArray class]] ? [st[@"smfree"] mutableCopy] : [NSMutableArray array];
    NSMutableArray<NSString *> *group = [NSMutableArray array];
    if (was.count) {   // (its arrangement as left: in its slots' order)
        NSArray *names = DMDefaultSlotNames(MIN((NSUInteger)4, was.count));
        NSArray *keys = [[was allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
            NSUInteger ix = [names indexOfObject:was[x]], iy = [names indexOfObject:was[y]];
            return ix < iy ? NSOrderedAscending : (ix > iy ? NSOrderedDescending : [x compare:y]);
        }];
        for (NSString *o in keys) if ([o isKindOfClass:[NSString class]] && ![o isEqualToString:b] && ![free containsObject:o]) [group addObject:o];
    } else for (NSArray *w in DMMSWSMDeskWindows(toId)) if (![w[3] isEqualToString:b] && ![free containsObject:w[3]]) [group addObject:w[3]];   // (newest first)
    NSMutableDictionary *slots = [NSMutableDictionary dictionary];
    if (DMSMKeySetHas(gSMFreeWindows, b)) { if (![free containsObject:b]) [free addObject:b]; for (NSString *o in group) if (was[o]) slots[o] = was[o]; }
    else if (group.count < 4) {
        [group insertObject:b atIndex:0];
        // (its only tiled window: it fills that desktop when it comes -- Fit's own rule, as with the other engines (MacSwitcher.h DMMSWChangeDesktop:
        //  "one window fills the space"); it kept the tile it had on its old desktop, 1.4 logic test, iPad 2 7 Oct)
        NSMutableDictionary *had = [was mutableCopy];
        [had removeObjectForKey:b];   // (new there: its tile on the other desktop is no place here)
        [slots addEntriesFromDictionary:MSBDFitPlanKeepingPlaces(group, had)];
    } else {   // (Fit's four tiles taken there: its arrangement stays as it is)
        DMLog([NSString stringWithFormat:@"[macswitcher] Fit to Window on %@: four windows are tiled there already, %@ is a regular window over them", DMMSWDeskName([gMSWDesks indexOfObject:@(toId)]), DMSMKeyText(b)]);
        return;
    }
    if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];
    gMSWFit[k] = @{@"smslots": slots, @"smfree": free};
    NSString *what = [free containsObject:b] ? @"stays free (No Fit)" : [slots[b] isEqualToString:@"fill"] ? @"is its only tiled window: it fills the space there" : slots[b] ? [NSString stringWithFormat:@"joins in front (%lu tiles)", (unsigned long)slots.count] : @"is its only window (no tiles)";
    DMLog([NSString stringWithFormat:@"[macswitcher] Fit to Window on %@: %@ %@", DMMSWDeskName([gMSWDesks indexOfObject:@(toId)]), DMSMKeyText(b), what]);
}
// Fit to Window per desktop, a window brought from another desktop to the one on screen (1.7.1, DMMSWSMJoin / DMMSWSMAskedBringHere): it leaves
// that desktop's arrangement, whose other tiles close up, each keeping its place, as when a tiled window leaves (FitPlan.h -- the other engines'
// DMMSWFitWithout), and here it is a window that joins the stage on screen (the engine's Fit tick tiles the new set); left out of Fit there (No
// Fit), it is left out here too.
static void DMMSWSMFitBringHere(NSString *k, NSInteger fromId) {   // (k: the window's key)
    NSString *fk = [@(fromId) stringValue];
    NSDictionary *st = [gMSWFit[fk] isKindOfClass:[NSDictionary class]] ? gMSWFit[fk] : nil;
    if (!st || !k.length) return;
    NSDictionary *was = [st[@"smslots"] isKindOfClass:[NSDictionary class]] ? st[@"smslots"] : @{};
    NSMutableArray *free = [st[@"smfree"] isKindOfClass:[NSArray class]] ? [st[@"smfree"] mutableCopy] : [NSMutableArray array];
    BOOL wasFree = [free containsObject:k];
    [free removeObject:k];
    NSDictionary *slots = was;
    if (was[k]) {
        NSArray *names = DMDefaultSlotNames(MIN((NSUInteger)4, was.count));
        NSMutableArray<NSString *> *left = [NSMutableArray array];
        for (NSString *o in [[was allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
            NSUInteger ix = [names indexOfObject:was[x]], iy = [names indexOfObject:was[y]];
            return ix < iy ? NSOrderedAscending : (ix > iy ? NSOrderedDescending : [x compare:y]);
        }]) if ([o isKindOfClass:[NSString class]] && ![o isEqualToString:k]) [left addObject:o];
        slots = MSBDFitPlanKeepingPlaces(left, was);
    }
    gMSWFit[fk] = @{@"smslots": slots, @"smfree": free};
    if (wasFree && DMFitEnabled()) { if (!gSMFreeWindows) gSMFreeWindows = [NSMutableSet set]; [gSMFreeWindows addObject:k]; }
    [gSMFitLoose removeObject:k];   // (a regular window over that desktop's tiles is a window that opens here: it joins while there is room, FitPlan.h)
}
static void DMMSWSMMoveRecord(NSString *b, NSInteger toId) {   // (b: the dragged window's key -- the view's tile for a card, DMMSWSMCollect)
    if (!b.length || ![gMSWDesks containsObject:@(toId)]) return;
    // (a full desktop took the drop: what DMMSWSMAtCap says -- refused before it gets here today; MinimizeOldest: that desktop's oldest window)
    NSArray<NSArray *> *there = DMMSWSMDeskWindows(toId);
    if (there.count >= DMSMWindowCap() && DMMSWSMAtCap(DMMSWSMCapDrop, NO) == DMMSWSMCapMinimizeOldest) {
        NSMutableArray<NSString *> *out = [NSMutableArray array];
        for (NSUInteger i = DMSMWindowCap() - 1; i < there.count; i++) [out addObject:there[i][3]];   // (newest first: the oldest from the cap on)
        DMMSWSMLeftOut(out, DMMSWDeskName([gMSWDesks indexOfObject:@(toId)]));
    }
    gMSWWinDesk[b] = @(toId);
    DMMSWSMFitJoin(b, toId);
    gMSWSMQuietUntil = CACurrentMediaTime() + 3.0;   // (the tick leaves the records alone while this desktop's stage changes)
}
static void DMMSWSMMoveFinish(NSString *b, NSInteger toId) {
    if (!DMSMEngine() || !b.length || ![gMSWDesks containsObject:@(toId)] || toId == DMMSWCurId()) return;
    NSUInteger ti = [gMSWDesks indexOfObject:@(toId)];
    for (UIView *card in DMMSWSMVisibleCards()) {
        if (![DMSMCardKey(card) isEqualToString:b]) continue;
        CGRect r = CGRectNull;
        UIView *pic = DMMSWSMCardPicture(card, &r);
        if (!gMSWWinShots) gMSWWinShots = [NSMutableDictionary dictionary];
        if (pic) gMSWWinShots[b] = pic;
        if (!CGRectIsNull(r)) { gMSWWinFrame[b] = NSStringFromCGRect(r); DMMSWSMNoteWinScreen(b); }
        break;
    }
    // Fit to Window: a tiled window leaving closes up the tiles left here as a tiled window closing does -- one fills the space, the others keep
    // their places (FitPlan.h, the plan DMMSWFitMove takes with the other engines). The engine's Fit tick lays them out once the window has left
    // the stage: their arrangement covers exactly the windows left, so it is kept and applied (one window: SMFitTick's "fills" rule).
    // Before, only the window's own slot went: the others kept their old tiles -- one of two tiled windows dragged away left the other at its half,
    // three left two quarters with the half empty (1.4 logic test, iPad 2 7 Oct; Aerial / Zetsu / MilkyWay4 re-tiled).
    BOOL wasTiled = gSMFitSlots[b] != nil;
    [gSMFitSlots removeObjectForKey:b]; DMSMKeySetRemove(gSMFreeWindows, b);
    if (wasTiled && DMFitEnabled()) {
        NSDictionary *map = DMSMStageItemsMap(DMSMFrontStage());
        NSDictionary<NSString *, NSString *> *was = [gSMFitSlots copy];
        NSMutableArray *items = [NSMutableArray array];
        NSMutableSet<NSString *> *full = [NSMutableSet set];
        // (a window of this stage that is full screen now keeps its place in the arrangement: it comes back to a tile -- 1.4 logic test L-2: the plan
        //  left it out and it lost the tile it kept for its return)
        for (id it in map) {
            NSString *k = DMSMItemKey(it);
            if (!k.length || [k isEqualToString:b] || !gSMFitSlots[k] || DMSMKeySetHas(gSMFreeWindows, k)) continue;
            [items addObject:it];
            if (DMSMAttrsFullScreen(map[it])) [full addObject:k];
        }
        [items sortUsingComparator:^NSComparisonResult(id x, id y) {   // (newest first, as the Fit tick orders a desktop's windows)
            long long tx = DMSMAttrTimeOr(map[x], 0), ty = DMSMAttrTimeOr(map[y], 0);
            return tx > ty ? NSOrderedAscending : (tx < ty ? NSOrderedDescending : NSOrderedSame);
        }];
        NSMutableArray<NSString *> *left = [NSMutableArray array];
        for (id it in items) [left addObject:DMSMItemKey(it)];
        // (the arrangement's minimized windows keep their tiles for their return, unless one window is left on screen: FitPlan.h's close-up rule, as
        //  the other engines' DMMSWFitMove. A minimized window waits in a hidden stage of its own, so the front stage's items left it out and its tile
        //  went -- 1.8.8 H2, KT's decision A; the H2-H5 review, finding 3)
        if (MSBDFitMinimizedStayAtCloseUp(items.count - full.count)) [left addObjectsFromArray:DMSMFitMinimizedIn(left, was)];
        NSMutableDictionary<NSString *, NSString *> *plan = left.count ? [MSBDFitPlanKeepingPlaces(left, was) mutableCopy] : nil;
        for (NSString *k in full) {   // (its own tile when the new arrangement has it -- a quarter it had counts as its half in two halves --, by a swap)
            NSString *want = was[k], *now = plan[k];
            if (!want.length || !now.length || [want isEqualToString:now]) continue;
            if (plan.count == 2 && ![plan.allValues containsObject:want]) want = [want hasSuffix:@"left"] ? @"left" : ([want hasSuffix:@"right"] ? @"right" : want);
            NSString *other = nil;
            for (NSString *o in plan) if (![o isEqualToString:k] && [plan[o] isEqualToString:want]) other = o;
            if (other && ![full containsObject:other]) { plan[other] = now; plan[k] = want; }
        }
        gSMFitSlots = plan;
        if (left.count) DMLog([NSString stringWithFormat:@"[fit] %@ went to another desktop: %lu window(s) left here, tiled again to fill the space (Stage Manager)", DMSMKeyText(b), (unsigned long)left.count]);
    }
    gMSWSMQuietUntil = CACurrentMediaTime() + 3.0;
    NSInteger cur = DMMSWCurId();
    NSString *why = [NSString stringWithFormat:@"%@ went to %@", DMSMKeyText(b), DMMSWDeskName(ti)];
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ dragged to %@ (Stage Manager): it leaves this desktop's stage", DMSMKeyText(b), DMMSWDeskName(ti)]);
    // (a frame later: changing a stage holds SpringBoard's main thread ~0.4 s on the iPad 2; the thumbnail's fade, committed in this turn of the
    //  run loop, plays on in the render server meanwhile)
    DMMSWAfter(1.0 / 60.0, ^{
        if (DMMSWCurId() != cur || gMSWSwitching) return;   // (a switch came first: it asks for the stages itself)
        // Other windows stay: the window is taken out of the stage by Stage Manager's own Minimize (removeFromSet) -- without our minimize's
        // bookkeeping, it is no minimized window -- and the stage on screen keeps the others, re-roled by Stage Manager itself. Not a whole-stage
        // request for the others: when the window that left was the stage's primary (role 1), that plan had to move another window into role 1
        // and empty its old role in the same request, and Stage Manager dropped that window from the new stage along with the emptied role
        // (iPad 2, 4 Oct: Clock dragged off {Clock 1, Tips 2, Settings 5} left Settings alone; Tips stayed behind in Clock's stage). No window
        // left: the Home Screen under the open view, which stays (a desktop's last window minimized would bring up an older hidden stage).
        if (DMMSWSMDeskWindows(cur).count) {
            id vc = DMSMTopAffordanceFor(b);
            id act = vc ? DMCall(vc, @"removeFromSetAction") : nil;
            if ([act isKindOfClass:[UIAction class]]) {
                DMLog([NSString stringWithFormat:@"[macswitcher] %@ taken out of %@'s stage (Stage Manager's own Minimize, not a minimized window): the others stay", DMSMKeyText(b), DMMSWDeskName([gMSWDesks indexOfObject:@(cur)])]);
                // (which window leaves, in which role: Apple's Minimize keeps the window of the highest role where it was -- on a desktop of seven
                //  the role repair takes it out, and keeps every other window, only when it knows; SMLimit.h DMSMRepairRoles, as DMSMWindowAction)
                DMSMNoteRemoving(b, DMSMStageOf(b));
                DMSMRunAction(act, vc);
                DMMSWSave();
                return;
            }
            DMLog([NSString stringWithFormat:@"[macswitcher] %@: no Minimize of its own found -- this desktop's other windows are asked for without it", DMSMKeyText(b)]);
        }
        gMSWOwnHomeAt = CACurrentMediaTime();   // (no window left: the Home Screen comes under the open view, which stays)
        DMMSWSMShowDesk(cur, why);
        gMSWOwnHomeAt = CACurrentMediaTime();
        DMMSWFocusAgain(why);   // (that Home re-chooses the keyboard focus: the view takes it again, 1.8.7)
        DMMSWSave();
    });
}

#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
// One full-screen app at a time on a desktop (SMOneFullScreen.h): the window keep arrives full screen, so every other full-screen window among the
// desktop's windows (w = @[stage, item, attributes, key], from every stage they come from -- DMMSWSMDeskWindows lists the recent stages') leaves, as
// the engine sends one away (DMSMDismissOtherFullScreen, once per stage that holds one).
static void DMMSWSMDismissOtherFullScreen(NSArray<NSArray *> *wins, NSString *keep) {
    NSMutableArray *stages = [NSMutableArray array];
    for (NSArray *w in wins) {
        if (w.count < 4 || !DMSMAttrsFullScreen(w[2]) || DMSMKeyCovers(keep, w[3])) continue;
        BOOL seen = NO;
        for (id st in stages) if (st == w[0] || [st isEqual:w[0]]) { seen = YES; break; }
        if (!seen) [stages addObject:w[0]];
    }
    for (id st in stages) DMSMDismissOtherFullScreen(st, keep);
}
#endif
// A launch that starts from the Home Screen: the layout state its transition starts from is the Home Screen's (environment 1: no stage on screen),
// what DMSMJoinDesktop's own "from the Home Screen" reads (StatusBar.x). NO when it cannot be read: the join as before.
static BOOL DMMSWSMLaunchFromHome(id ctx) {
    SEL pls = NSSelectorFromString(@"previousLayoutState");
    if (![ctx respondsToSelector:pls] || !DMSMSigOK(ctx, pls, DMSMSigObj(), "previousLayoutState")) return NO;
    long long env = 0; id shown = nil;
    return DMSMHomeStateOf(((id (*)(id, SEL))objc_msgSend)(ctx, pls), &env, &shown) && env == 1;
}
// A launch (DMSMJoinDesktop: the transition context of an app opened without layout roles) with the Mac Switcher on. Written here:
//  - the app's window is on another desktop: that desktop's windows, the app in front -- its stage comes, and the strip slides to it;
//  - the current desktop is full (DMSMWindowCap() windows: as many as a stage holds) and the app is not one of them: what DMMSWSMAtCap says --
//    today the app opens on a NEW desktop, which comes with the slide (nothing on the full desktop changes; a short notice says why); at the most
//    desktops the oldest window is minimized instead (DMMSWSMLeftOut);
//  - otherwise the app joins the CURRENT desktop's windows (an empty desktop: a stage of its own, as the engine opens a first window).
// With one desktop only the full case is ours (the rest is the engine's own join). YES: handled (written, or left to Stage Manager on purpose);
// NO: the engine's own join. Every part is checked before anything is written (DMSMPlanValid), as in the engine's own join.
static BOOL DMMSWSMJoin(id ctx, id act, NSString *key) {   // (key: the window opened -- StatusBar.x DMSMJoinDesktop: DMSMEntityKey(act), else its app)
    NSString *bundle = DMSMKeyBundle(key);
    if (!gMSWOn || !DMSMEngine() || !DMMSWDesktopsHere() || !bundle.length) return NO;
    if (!DMMSWMulti()) {   // (one desktop: the engine's desktop is the most recent stage on the iPad with a window that is not minimized)
        NSUInteger n = 0; BOOL inIt = NO;
        for (id al in DMSMRecentStages()) {
            if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
            for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length && !DMSMIsMinimized(k)) { n++; if (DMMSWSMSameWindow(k, key)) inIt = YES; } }
            if (n) break;
        }
        if (n < DMSMWindowCap() || inIt || !gMSWDesks.count) return NO;   // (room on the desktop, or the window is on it: the engine's own join)
        // (full: a new desktop only when DMMSWSMAtCap says so -- else the engine's own join leaves the oldest out, minimized and said: DMSMJoinDesktop
        //  hands its left-out windows to DMMSWSMLeftOut)
        if (DMMSWSMAtCap(DMMSWSMCapOpen, DMSMIsMinimized(key)) != DMMSWSMCapNewDesktop) return NO;
        DMMSWSMRecordFirst();   // (Desktop 1 = these windows, as at the first "+")
    }
    BOOL wasMinimized = DMSMIsMinimized(key);
    DMSMSetMinimized(key, NO);   // (opened again: no longer a minimized window -- a window of the desktop it was minimized on, decided below as any is)
    NSInteger cur = DMMSWCurId(), target = cur;
    NSArray<NSArray *> *wins = nil;
    NSString *fullNote = nil;
    NSArray *src = nil;   // (1.7.1: the window that comes here from its desktop, @[stage, item, attributes, key] as DMMSWSMDeskWindows lists it)
    NSInteger srcFrom = 0;
    // (the window on another desktop -- a window key names that very window; an app key the app's newest window, as the Dock's click activates the
    //  app on a Mac: one of its windows on the current desktop keeps it here, DMMSWSMElsewhere. Where it opens is MSWAppDesk.h's answer (1.7.1, KT:
    //  "it should come up on whichever desktop I am on"): that window comes HERE, in front, at its own place and size -- full screen it stays full
    //  screen --, the rest of its desktop stays there (Bring); with Go to the App's Desktop on, its desktop comes with the window in front (Go), the
    //  only way before. A full desktop here: DMMSWSMAtCap(DMMSWSMCapBring) -- today its desktop comes, with a notice.)
    // (1.7.4 item 1: a minimized window too -- the window of the desktop it was minimized on, as with Aerial, Zetsu and MilkyWay4 (DMMSWAppWindows
    //  lists their minimized windows with their desktops): with Go to the App's Desktop on, that desktop comes with the window in front; off, it
    //  comes here at its own place. It always came here, also with the switch on. Unmarked above, it is among its desktop's windows.)
    if (!gMSWSwitching && DMMSWSMElsewhere(key)) {
        NSMutableArray<NSDictionary *> *cands = [NSMutableArray array];
        NSMutableArray<NSArray *> *found = [NSMutableArray array];   // (each candidate's @[its window, its desktop's windows])
        for (NSNumber *d in gMSWDesks) {
            NSArray *there = DMMSWSMDeskWindows(d.integerValue);
            for (NSArray *w in there) { [cands addObject:@{@"k": w[3], @"d": d, @"t": @(DMSMAttrTimeOr(w[2], 0))}]; [found addObject:@[w, there]]; }
        }
        NSUInteger pick = NSNotFound;
        DMMSWAppDeskWay way = DMMSWAppDeskDecide(cands, cur, key, gMSWGoToAppDesk, &pick);
        NSInteger from = pick != NSNotFound ? [cands[pick][@"d"] integerValue] : 0;
        if (way == DMMSWAppDeskBring && DMMSWSMDeskWindows(cur).count >= DMSMWindowCap() && DMMSWSMAtCap(DMMSWSMCapBring, NO) == DMMSWSMCapItsDesktop) {
            way = DMMSWAppDeskGo;
            fullNote = [NSString stringWithFormat:@"%@: %@ stays on %@.", DMMSWSMHoldsUpTo(DMMSWDeskName(gMSWCur)), DMMSWAppName(bundle), DMMSWDeskName([gMSWDesks indexOfObject:@(from)])];
            DM_FEATURE_MARK("mac-switcher-bring-here-full");
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full (%lu windows): %@ stays on %@, which comes", DMMSWDeskName(gMSWCur), (unsigned long)DMSMWindowCap(), DMSMKeyText(key), DMMSWDeskName([gMSWDesks indexOfObject:@(from)])]);
        }
        if (way == DMMSWAppDeskGo) { target = from; wins = found[pick][1]; }
        else if (way == DMMSWAppDeskBring) { src = found[pick][0]; srcFrom = from; }
    }
    if (!wins) wins = DMMSWSMDeskWindows(cur);
    NSArray *mine = src;   // (the window itself: the one brought here, or among them -- that very window, or the app's newest; wins are newest first)
    if (!mine) for (NSArray *w in wins) if ([w[3] isEqualToString:key]) { mine = w; break; }
    if (!mine) for (NSArray *w in wins) if (DMMSWSMSameWindow(w[3], key)) { mine = w; break; }
    // From the Home Screen (nothing on screen) the app opens ALONE on the current desktop, as with one desktop (DMSMJoinDesktop's "from the Home
    // Screen"): the desktop's other windows -- recorded here, not minimized, and not on screen either: they went with a Home SpringBoard made as it
    // builds it, or SpringBoard started again and the desktop was not brought back -- stay away as minimized windows, back from the Dock or with
    // their own app. Joined, they came back with the app: Settings opened from the Dock brought back the window it had shared its stage with
    // (SMLaunchAlone.h DMMSWFromHomeAway; iPadOS 16.6, 21 Dec). The app's own other desktop still comes whole (the target is not the current
    // desktop then), and another display's desktops are as before.
    {
        NSInteger mi = -1;
        for (NSUInteger i = 0; i < wins.count; i++) if (wins[i] == mine) { mi = (NSInteger)i; break; }
        NSIndexSet *away = DMMSWFromHomeAway(DMMSWSMLaunchFromHome(ctx), target == cur && DMMSWIsMain(), wins.count, mi);
        if (away.count) {
            NSMutableArray<NSString *> *names = [NSMutableArray array];
            for (NSUInteger i = 0; i < wins.count; i++) if ([away containsIndex:i]) { DMSMSetMinimized(wins[i][3], YES); [names addObject:DMSMKeyText(wins[i][3])]; }
            wins = mi >= 0 ? @[wins[(NSUInteger)mi]] : @[];
            DM_FEATURE_MARK("sm-launch-from-home-alone");
            DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened from the Home Screen (nothing on screen): %lu window(s) of %@ that were not on screen stay away, minimized (%@)", DMSMKeyText(key), (unsigned long)names.count, DMMSWDeskName(gMSWCur), [names componentsJoinedByString:@", "]]);
        }
    }
    // (the desktop is full and the window not on it: DMMSWSMAtCap -- a new desktop for it; otherwise (MinimizeOldest) the plan below leaves the
    //  oldest out, minimized and said)
    if (!mine && wins.count >= DMSMWindowCap() && !gMSWSwitching && DMMSWSMAtCap(DMMSWSMCapOpen, NO) == DMMSWSMCapNewDesktop) {
        NSInteger nid = DMMSWNewDeskId();
        DMMSWDeskAdded(nid);
        fullNote = [NSString stringWithFormat:@"%@: %@ opened on %@.", DMMSWSMHoldsUpTo(DMMSWDeskName(gMSWCur)), DMMSWAppName(bundle), DMMSWDeskName(gMSWDesks.count - 1)];
        gMSWSMDiag[2]++;   // (iPadOS 17 diagnostics)
        DM_FEATURE_MARK("mac-switcher-sm-full-new-desktop");
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full (%lu windows): %@ opens on a new desktop, %@", DMMSWDeskName(gMSWCur), (unsigned long)wins.count, DMSMKeyText(key), DMMSWDeskName(gMSWDesks.count - 1)]);
        target = nid; wins = @[];
    }
    NSUInteger ti = [gMSWDesks indexOfObject:@(target)];
    BOOL windowed = DMWindowedLaunchOn();
    id on = DMMSWIsMain() ? nil : DMMSWIdentity();   // (1.8.7: another display's launch -- its Window Size and Open at Fill, its desktop's room)
    long long newest = 0;
    for (NSArray *w in wins) newest = MAX(newest, DMSMAttrTimeOr(w[2], 0));
    NSMutableArray *others = [NSMutableArray arrayWithCapacity:wins.count];
    for (NSArray *w in wins) {
        if (w == mine) continue;
        NSString *ob = w.count > 1 ? DMSMItemBundle(w[1]) : nil;
        if (ob.length && MSBDWebAppEngineBlocksOpenSilent(ob)) continue;   // (372: do not re-launch a blocked web app when another app joins)
        [others addObject:w];
    }
    // (the window as SpringBoard opens it: the launch names the window it opens (act); where that is the app's newest window recorded here under
    //  its own key, the record follows the window -- a launch by app (no scene of its own yet) names the app)
    NSString *rec = mine && !DMSMKeyIsApp(mine[3]) ? mine[3] : key;
    id attrs = nil;
    BOOL written = NO;
    NSMutableArray<NSString *> *left = [NSMutableArray array];
    NSUInteger with = 0;
    if (mine) attrs = DMSMAttrWithLastInteractionTime(mine[2], newest + 1) ?: mine[2];   // (its own place, in front)
    // (an empty desktop -- a new one, or a full desktop's app opening on a new one: as Open Apps as Windows says, a window or full screen, never at
    //  whatever Stage Manager remembered -- the same as the engine's own join, DMSMJoinDesktop: a window remembered from the other orientation came
    //  back 379 x 921 pt in the 649 pt landscape desktop, past the screen's bottom edge, 1.3.2 logic test)
    else if (!others.count) attrs = DMSMJoinAttributesOn(key, nil, windowed, 0, nil, on);
    else attrs = DMSMJoinAttributesOn(key, others.firstObject[2], windowed, (long)newest, others.firstObject[0], on);
    if (attrs) {
        NSArray *plan = DMSMPlanFitted(on, DMMSWSMPlan(others, @[act, attrs, key], left));   // (every window inside the desktop as it is now, SMFit.h)
        NSString *why = nil;
        if (!plan || !DMSMPlanValid(plan, DMSMNewWindowRoles(), &why)) DMSMAPIFail(@"Mac Switcher desktop launch", [NSString stringWithFormat:@"%@: plan refused, context left as it was (%@)", DMSMKeyText(key), why ?: @"a part missing"]);
        else if (!DMSMWritePlan(ctx, plan, act)) DMLog([NSString stringWithFormat:@"[macswitcher] %@: writing the plan failed (a stage of its own)", DMSMKeyText(key)]);
        else { written = YES; with = plan.count - 1; DMSMCtxClearOtherRoles(ctx, plan); }   // (the plan is the desktop's whole stage: a launch from another stage on screen kept its extra windows)
    } else DMLog([NSString stringWithFormat:@"[macswitcher] %@ opens on %@ as Stage Manager opens it (a stage of its own)", DMSMKeyText(key), DMMSWDeskName(ti)]);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
    // (full screen it arrives -- a new window opened full screen, or a window back with its own full-screen attributes: brought from another desktop,
    //  or minimized on this one when another app went full screen (two full-screen windows in one stage, no lights) -- one full-screen app at
    //  a time, every other one of the desktop leaves)
    if (written && others.count && MSBDSMJoinArrivesFullScreen(mine != nil, windowed, attrs && DMSMAttrsFullScreen(attrs))) {
        if (mine && !src) DM_FEATURE_MARK("sm-one-full-screen");
        DMMSWSMDismissOtherFullScreen(others, rec);
    }
#else
    if (written && !windowed && !mine && others.count) DMSMDismissOtherFullScreen(others.firstObject[0], key);
    if (written && src && others.count && DMSMAttrsFullScreen(src[2])) DMSMDismissOtherFullScreen(others.firstObject[0], rec);   // (full screen it comes: one full-screen app at a time)
#endif
    // (refused: Stage Manager's own launch -- its last stage, the window's desktop, which the tick follows -- and the tick records where its window
    //  lands; a window to bring here is left recorded where it is)
    if (!written && (others.count || src)) return YES;
    gMSWWinDesk[rec] = @(target);
    if (src) {
        DMMSWSMFitBringHere(rec, srcFrom);
        gMSWSMQuietUntil = CACurrentMediaTime() + 1.0;   // (the tick lets SpringBoard's transition land first)
        DM_FEATURE_MARK("mac-switcher-bring-here");
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: its window was on %@ -- it comes to %@ (Go to the App's Desktop is off)", DMSMKeyText(rec), DMMSWDeskName([gMSWDesks indexOfObject:@(srcFrom)]), DMMSWDeskName(ti)]);
    }
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ %@ %@ (%lu window(s) with it)", DMSMKeyText(rec), target != cur ? @"is on" : (src ? @"comes to" : mine ? @"comes forward on" : @"joins"), DMMSWDeskName(ti), (unsigned long)with]);
    DMMSWSMLeftOut(left, DMMSWDeskName(ti));
    if (fullNote) DMMSWSMNotice(fullNote);
    if (target != cur) {
        if (!fullNote) DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened: it is on %@%@, which comes", DMSMKeyText(rec), DMMSWDeskName(ti), wasMinimized ? @" (minimized there)" : @""]);
        if (wasMinimized) DM_FEATURE_MARK("mac-switcher-sm-minimized-go");
        DMMSWSMSwitch(ti, fullNote ? @"desktop full" : @"launch", rec, 0, nil);
    } else DMMSWSave();
    return YES;
}
// 1.8.7 commit 15: a launch on another display (StatusBar.x DMSMJoinDesktop, a TV launch) with desktops of its own -- the same as the iPad's (DMMSWSMJoin):
// it joins that display's current desktop (an empty one: a stage of its own, and leaving it asks the kept stages whole), an app whose window is on
// another desktop of that display brings it there or goes to it (Go to the App's Desktop), a full desktop opens a new one. Run with that display's
// model in use (made so: no session may be running); a switch it starts keeps it until it ends (DMMSWSessionEndSoon). NO: the TV's own join (one
// desktop, no model, a session running, Stage Manager not the engine).
static DMMSWModel *DMMSWModelOfIdentity(id identity) {
    if (!identity || DMSMIsMainIdentity(identity)) return gMSWMain;
    for (NSString *k in gMSWModels) { UIScreen *s = DMMSWScreenOf(gMSWModels[k]); if (s && [DMSMIdentityOfScreen(s) isEqual:identity]) return gMSWModels[k]; }
    return nil;
}
static BOOL DMMSWSMJoinOn(id identity, id ctx, id act, NSString *key) {
    if (!gMSWOn || !DMSMEngine() || DMSMIsMainIdentity(identity)) return NO;
    DMMSWModel *m = DMMSWModelOfIdentity(identity);
    if (!m || m->desks.count < 2) return NO;   // (one desktop there: the TV's own join, as 1.8.6)
    if (!DMMSWUse(m, @"a launch on another display")) return NO;
    BOOL r = DMMSWSMJoin(ctx, act, key);
    if (DMMSWSessionIdle()) DMMSWUse(gMSWMain, @"the launch on another display joined");
    if (r) DM_FEATURE_MARK("msw-tv-launch");
    return r;
}
// Another display with desktops of its own (two or more): its model, read between sessions only (nil otherwise).
static DMMSWModel *DMMSWSMDesksOn(id identity) {
    if (!gMSWOn || !DMSMEngine() || DMSMIsMainIdentity(identity) || !DMMSWIsMain() || !DMMSWSessionIdle()) return nil;
    DMMSWModel *m = DMMSWModelOfIdentity(identity);
    return m && m->desks.count >= 2 ? m : nil;
}
static BOOL DMMSWSMTVDesktops(id identity) { return DMMSWSMDesksOn(identity) != nil; }
// SpringBoard's own transition on such a display (SMDesktop.h DMSMJoinStageAsked: Command-Tab, the App Switcher's card there): left as SpringBoard built
// it when it brings a stage of another desktop of that display -- that desktop's own, which then comes up and the tick makes it current, as with
// the iPad's "came up by itself" -- or when the current desktop there is empty (a stage of its own, which the tick records on it); YES then. NO: it
// joins the current desktop's stage on screen there, as 1.8.6 joined the TV's desktop.
static BOOL DMMSWSMAskedLeaveOn(id identity, NSArray<NSString *> *keys) {
    DMMSWModel *m = DMMSWSMDesksOn(identity);
    if (!m || !keys.count) return NO;
    BOOL leave = NO;
    gMSWModel = m;
    @try {
        NSInteger cur = DMMSWCurId();
        for (NSString *k in keys) { NSNumber *d = DMMSWSMRecordOf(k); if (d && d.integerValue != cur && [gMSWDesks containsObject:d]) leave = YES; }
        if (!DMMSWSMDeskWindows(cur).count) leave = YES;
        if (leave) DMLog([NSString stringWithFormat:@"[macswitcher] SpringBoard's own transition on %@ (%@): left as built -- %@", m.key, [keys componentsJoinedByString:@", "],
                          DMMSWSMDeskWindows(cur).count ? @"a stage of another of its desktops comes" : @"its current desktop is empty"]);
    } @finally { gMSWModel = gMSWMain; }
    if (leave) DM_FEATURE_MARK("msw-tv-asked");
    return leave;
}
// Is the window (or app) on another desktop of the display it opens on (the icon's display: the iPad or another one with desktops of its own)? Then
// the launch brings it (DMMSWSMJoin / DMMSWSMJoinOn), not the add to the stage in front.
static BOOL DMMSWSMElsewhereFor(id identity, NSString *key) {
    if (DMSMIsMainIdentity(identity)) return DMMSWForMain() && DMMSWSMElsewhere(key);
    DMMSWModel *m = DMMSWModelOfIdentity(identity);
    if (!m || m->desks.count < 2 || !DMMSWSessionIdle()) return NO;
    DMMSWModel *was = gMSWModel;
    gMSWModel = m;
    BOOL r = NO;
    @try { r = DMMSWSMElsewhere(key); } @finally { gMSWModel = was; }
    return r;
}

// ---- SpringBoard's own transitions with the Mac Switcher on (SMDesktop.h DMSMJoinStageAsked: a transition whose layout roles SpringBoard set
//      itself -- the App Switcher's card, Cmd-Tab, Stage Manager's drag from the Dock) ----
// They join the CURRENT desktop, as a launch does (DMMSWSMJoin), and leave none of its windows out while it has room. The engine's own desktop --
// the most recent stage with a window -- can be another desktop's (the one left last, while the current one is empty or behind the Home Screen) or
// only part of the current one (after a remove its windows are in two stages until it is shown): a window opened that way joined the wrong
// desktop, and the 4-window rule left the oldest out. The current desktop's windows here: the ones recorded on it (DMMSWSMDeskWindows) and the
// windows of the stage on screen recorded nowhere yet (the tick records them on that desktop within half a second, DMMSWSMApply), newest first,
// each @[stage, item, attributes, key]. nil = the engine's own desktop: the Mac Switcher off, one desktop, or a stage on screen that holds
// another desktop's window (the records are not settled: the tick makes that desktop current, "came up by itself"; until then the stage on
// screen is the desktop).
static NSArray<NSArray *> *DMMSWSMAskedDeskWindows(void) {
    if (!gMSWOn || !DMSMEngine() || !DMMSWForMain() || !DMMSWMulti()) return nil;   // (the iPad's desktops: SpringBoard's own transitions on the iPad, 1.8.7)
    NSInteger cur = DMMSWCurId();
    NSMutableArray<NSArray *> *wins = [DMMSWSMDeskWindows(cur) mutableCopy];
    id front = DMSMIPadStageShown();   // (the stage the iPad shows: none at its Home Screen, whatever app is in front on another display)
    if (front) {
        NSMutableSet<NSString *> *have = [NSMutableSet set];
        for (NSArray *w in wins) [have addObject:w[3]];
        NSDictionary *m = DMSMStageItemsMap(front);
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k.length || DMSMIsMinimized(k) || [have containsObject:k]) continue;
            NSNumber *d = DMMSWSMRecordOf(k);
            if (d && [gMSWDesks containsObject:d] && d.integerValue != cur) {
                DMLog([NSString stringWithFormat:@"[macswitcher] SpringBoard's own transition: the stage on screen holds %@ of %@ -- the desktop on screen joins", DMSMKeyText(k), DMMSWDeskName([gMSWDesks indexOfObject:d])]);
                return nil;
            }
            [have addObject:k];
            [wins addObject:@[front, it, m[it], k]];
        }
        [wins sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
            long long ta = DMSMAttrTimeOr(a[2], 0), tb = DMSMAttrTimeOr(b[2], 0);
            return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
        }];
    }
    return wins;
}
// SpringBoard's own transition joined the current desktop (DMSMJoinStageAsked wrote it): its new windows are recorded there at once, as a launch's
// are (the tick would within half a second), and the windows a full desktop left out (DMMSWSMAtCap: MinimizeOldest) are minimized and said.
// left: nil or empty when none. (The Mac Switcher off: nothing -- DMMSWSMLeftOut only acts with it on.)
static void DMMSWSMAskedJoined(NSArray<NSString *> *fresh, NSArray<NSString *> *left) {
    if (gMSWOn && DMSMEngine() && DMMSWForMain() && DMMSWMulti()) {
        NSInteger cur = DMMSWCurId();
        NSMutableArray *names = [NSMutableArray array];
        for (NSString *k in fresh) { gMSWWinDesk[k] = @(cur); [names addObject:DMSMKeyText(k)]; }   // (each window by its key -- an app key where windows are told apart by app)
        DM_FEATURE_MARK("mac-switcher-sm-asked-joins-current");
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ joined %@ (SpringBoard's own transition)", [names componentsJoinedByString:@", "], DMMSWDeskName(gMSWCur)]);
        DMMSWSave();
    }
    DMMSWSMLeftOut(left, DMMSWMulti() ? DMMSWDeskName(gMSWCur) : nil);
}
// The current desktop is empty (the Home Screen) and SpringBoard's own transition shows a stage of windows of no other desktop (a minimized
// window's card, an app dragged from the Dock): left as SpringBoard built it -- that stage IS the current desktop now. Its windows are recorded on
// it and are no longer minimized ones; without this the tick took a minimized window's old record for "its desktop came up by itself" and moved
// to that desktop, where a launch brings a minimized window to the CURRENT one (DMMSWSMJoin).
static void DMMSWSMAskedOnEmpty(NSArray<NSString *> *keys) {   // (keys: the windows SpringBoard's transition shows)
    if (!gMSWOn || !DMSMEngine() || !DMMSWForMain() || !DMMSWMulti() || !keys.count) return;
    NSInteger cur = DMMSWCurId();
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *k in keys) { gMSWWinDesk[k] = @(cur); DMSMSetMinimized(k, NO); [names addObject:DMSMKeyText(k)]; }
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ opened on %@, which had no window (SpringBoard's own transition)", [names componentsJoinedByString:@", "], DMMSWDeskName(gMSWCur)]);
    DMMSWSave();
}
// SpringBoard's own transition would leave windows of a FULL desktop out (DMSMDeskJoinPlan keeps the newest, room for the new ones): what
// DMMSWSMAtCap says, as for a launch. NewDesktop: the new windows open on a new desktop of their own -- the context rewritten as that desktop's
// whole stage (every other role emptied: nothing of the full desktop comes with them), which the Mac Switcher follows as current, as when a stage
// comes up by itself (SpringBoard's own animation shows it: no slide) -- YES. MinimizeOldest: NO -- the join goes on and DMMSWSMAskedJoined
// minimizes and says the windows it leaves out. Also NO when anything is refused (then the join as planned). asked: SpringBoard's roles, @[role,
// entity] each (put back if a write fails); askedEntity: key (and bundle) -> its entity; fresh / front: the new windows' keys (SMDesktop.h: by app
// when the decision compared apps) and the one SpringBoard is activating among them.
static BOOL DMMSWSMAskedFull(id ctx, NSArray<NSArray *> *asked, NSArray<NSString *> *fresh, NSDictionary<NSString *, id> *askedEntity, id identity, NSString *front) {
    if (!gMSWOn || !DMSMEngine() || !DMMSWDesktopsHere() || !fresh.count || gMSWSwitching || !DMMSWForMain() || !gMSWDesks.count) return NO;
    BOOL minimizedOne = !DMMSWMulti() && fresh.count == 1 && DMSMIsMinimized(fresh.firstObject);
    if (DMMSWSMAtCap(DMMSWSMCapOpen, minimizedOne) != DMMSWSMCapNewDesktop) return NO;
    BOOL windowed = DMWindowedLaunchOn();
    NSMutableArray<NSString *> *order = [fresh mutableCopy];   // (the window in front last: the newest interaction time)
    if (front && [order containsObject:front]) { [order removeObject:front]; [order addObject:front]; }
    NSMutableArray<NSArray *> *plan = [NSMutableArray array];
    NSMutableSet<NSNumber *> *used = [NSMutableSet set];
    id frontEntity = nil;
    long t = 0;
    for (NSString *b in order) {
        id e = askedEntity[b] ?: DMSMNewEntity(DMSMKeyBundle(b), identity);
        id a = DMSMJoinAttributes(b, nil, windowed, t++, nil);   // (as on an empty desktop: its own last window, else the default one; full screen as Open Apps as Windows says)
        long long r = DMSMFirstFreeRole(used);
        if (!e || !a || !r) { DMLog([NSString stringWithFormat:@"[macswitcher] %@ could not be planned for a new desktop: it joins the full desktop instead", DMSMKeyText(b)]); return NO; }
        [plan addObject:@[e, @(r), a]];
        frontEntity = e;
    }
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *bad = nil;
    if (!DMSMPlanValid(toWrite, DMSMNewWindowRoles(), &bad)) { DMSMAPIFail(@"Mac Switcher: a full desktop's new desktop", [NSString stringWithFormat:@"plan refused, it joins the full desktop instead (%@)", bad]); return NO; }
    if (!DMSMCtxCanWrite(ctx)) return NO;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    void (^putBack)(void) = ^{ for (NSArray *a in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, a[1], [a[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *a in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [a[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"Mac Switcher: a full desktop's new desktop", [NSString stringWithFormat:@"unsetting SpringBoard's roles: %@ (put back)", x.reason ?: @"exception"]); return NO; }
    if (!DMSMWritePlan(ctx, toWrite, frontEntity)) { putBack(); DMLog(@"[macswitcher] writing a full desktop's new desktop failed: SpringBoard's roles put back, it joins the full desktop instead"); return NO; }
    DMSMCtxClearOtherRoles(ctx, toWrite);   // (a whole stage of its own: the full desktop's windows stay in theirs)
    // (the records: the new desktop holds the new windows -- with one desktop, Desktop 1 is recorded first, as at the first "+")
    if (!DMMSWMulti()) DMMSWSMRecordFirst();
    NSInteger fromId = DMMSWCurId(), nid = DMMSWNewDeskId();
    NSString *fromName = DMMSWDeskName(gMSWCur);
    DMMSWDeskAdded(nid);
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSString *b in fresh) { gMSWWinDesk[b] = @(nid); DMSMSetMinimized(b, NO); [names addObject:DMMSWAppName(DMSMKeyBundle(b))]; }
    if (!gMSWFit) gMSWFit = [NSMutableDictionary dictionary];   // (the left desktop's Fit arrangement kept, as when a stage comes up by itself)
    gMSWFit[[@(fromId) stringValue]] = @{@"smslots": [gSMFitSlots copy] ?: @{}, @"smfree": [gSMFreeWindows allObjects] ?: @[]};
    gMSWCur = gMSWDesks.count - 1;
    DMMSWSMArrive(nid);
    gMSWSMQuietUntil = CACurrentMediaTime() + 1.0;   // (the tick lets SpringBoard's transition land first)
    DMMSWSave();
    gMSWSMDiag[2] += (unsigned)fresh.count;   // (iPadOS 17 diagnostics)
    DM_FEATURE_MARK("mac-switcher-sm-asked-full-new-desktop");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full: %@ open%@ on a new desktop, %@ (SpringBoard's own transition)", fromName, [names componentsJoinedByString:@", "], fresh.count == 1 ? @"s" : @"", DMMSWDeskName(gMSWCur)]);
    DMMSWSMNotice([NSString stringWithFormat:@"%@: %@ opened on %@.", DMMSWSMHoldsUpTo(fromName), [names componentsJoinedByString:@", "], DMMSWDeskName(gMSWCur)]);
    return YES;
}

// SpringBoard's own transition asks for a window of another desktop -- an App Switcher card: the roles it set name that window's stage, which is
// that desktop's switch (SMDesktop.h DMSMJoinStageAsked, DMSMJoinOtherDesk). 1.7.1, as a launch (DMMSWSMJoin, MSWAppDesk.h): with Go to the App's
// Desktop off, that window comes to the desktop on screen instead -- in front, at its own place and size (full screen it stays full screen) --, and
// the rest of its stage stays on its desktop. The window: the one the transition activates, else the one window it asks for (16.7.7: an App
// Switcher card activates none and names its stage's windows; a card of several windows is that desktop's stage, picked as a whole -- it comes,
// as before). (Command-Tab is a launch on 16.7.7, no roles: DMMSWSMJoin.) The context becomes the desktop's whole stage, as for a full desktop's
// new desktop (DMMSWSMAskedFull): SpringBoard's roles unset, our plan written, every other role emptied; a write that fails puts SpringBoard's roles
// back. YES: written. NO: left as SpringBoard built it, that desktop comes (the switch on, a minimized window, a full desktop here --
// DMMSWSMAtCap(DMMSWSMCapBring) --, the desktop on screen not settled, something unreadable). askedW / askedEntity: DMSMJoinStageAsked's.
static BOOL DMMSWSMAskedBringHere(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSDictionary<NSString *, id> *askedEntity, id identity) {
    if (!gMSWOn || !DMSMEngine() || gMSWGoToAppDesk || gMSWSwitching || !DMMSWForMain() || !DMMSWMulti()) return NO;
    id act = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
    if (!DMSMIsEntity(act) && askedW.count == 1) act = askedEntity[askedW.firstObject[@"w"]];   // (the one window an App Switcher card names)
    NSString *bundle = DMSMIsEntity(act) ? DMCall(DMCall(act, @"application"), @"bundleIdentifier") : nil;
    if (![bundle isKindOfClass:[NSString class]] || !bundle.length) return NO;
    NSString *key = DMSMEntityKey(act) ?: bundle;   // (the window: its scene)
    if (DMSMIsMinimized(key) || !DMMSWSMElsewhere(key)) return NO;
    NSInteger cur = DMMSWCurId();
    NSMutableArray<NSDictionary *> *cands = [NSMutableArray array];
    NSMutableArray<NSArray *> *found = [NSMutableArray array];
    for (NSNumber *d in gMSWDesks) for (NSArray *w in DMMSWSMDeskWindows(d.integerValue)) { [cands addObject:@{@"k": w[3], @"d": d, @"t": @(DMSMAttrTimeOr(w[2], 0))}]; [found addObject:w]; }
    NSUInteger pick = NSNotFound;
    if (DMMSWAppDeskDecide(cands, cur, key, NO, &pick) != DMMSWAppDeskBring || pick == NSNotFound) return NO;
    NSArray *src = found[pick];
    NSInteger from = [cands[pick][@"d"] integerValue];
    NSString *fromName = DMMSWDeskName([gMSWDesks indexOfObject:@(from)]), *hereName = DMMSWDeskName(gMSWCur);
    NSArray<NSArray *> *here = DMMSWSMAskedDeskWindows();   // (the desktop on screen's windows, newest first; nil: not settled)
    if (!here) return NO;
    if (here.count >= DMSMWindowCap() && DMMSWSMAtCap(DMMSWSMCapBring, NO) == DMMSWSMCapItsDesktop) {
        DM_FEATURE_MARK("mac-switcher-bring-here-full");
        DMLog([NSString stringWithFormat:@"[macswitcher] %@ is full (%lu windows): %@ stays on %@, which comes (SpringBoard's own transition)", hereName, (unsigned long)DMSMWindowCap(), DMSMKeyText(key), fromName]);
        DMMSWSMNotice([NSString stringWithFormat:@"%@: %@ stays on %@.", DMMSWSMHoldsUpTo(hereName), DMMSWAppName(bundle), fromName]);
        return NO;
    }
    long long newest = 0;
    for (NSArray *w in here) newest = MAX(newest, DMSMAttrTimeOr(w[2], 0));
    id attrs = DMSMAttrWithLastInteractionTime(src[2], newest + 1) ?: src[2];   // (its own place, in front)
    NSMutableArray<NSString *> *left = [NSMutableArray array];
    NSArray<NSArray *> *plan = DMSMPlanFitted(identity, DMMSWSMPlan(here, @[act, attrs, key], left));   // (every window inside the desktop as it is now)
    NSString *bad = nil;
    if (!plan || !DMSMPlanValid(plan, DMSMNewWindowRoles(), &bad)) { DMSMAPIFail(@"Mac Switcher: a window brought here (SpringBoard's own transition)", [NSString stringWithFormat:@"%@: plan refused, its desktop comes (%@)", DMSMKeyText(key), bad ?: @"a part missing"]); return NO; }
    if (!DMSMCtxCanWrite(ctx)) return NO;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    void (^putBack)(void) = ^{ for (NSArray *a in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, a[1], [a[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *a in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [a[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"Mac Switcher: a window brought here (SpringBoard's own transition)", [NSString stringWithFormat:@"unsetting SpringBoard's roles: %@ (put back)", x.reason ?: @"exception"]); return NO; }
    if (!DMSMWritePlan(ctx, plan, act)) { putBack(); DMLog([NSString stringWithFormat:@"[macswitcher] %@: writing the plan failed -- SpringBoard's roles put back, %@ comes", DMSMKeyText(key), fromName]); return NO; }
    DMSMCtxClearOtherRoles(ctx, plan);   // (the desktop's whole stage: nothing of the window's own stage comes with it)
    NSString *rec = !DMSMKeyIsApp(src[3]) ? src[3] : key;
    DMSMSetMinimized(rec, NO);
    gMSWWinDesk[rec] = @(cur);
    DMMSWSMFitBringHere(rec, from);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
    if (here.count && DMSMAttrsFullScreen(src[2])) DMMSWSMDismissOtherFullScreen(here, rec);   // (full screen it comes: one full-screen app at a time, from every stage of the desktop)
#else
    if (here.count && DMSMAttrsFullScreen(src[2])) DMSMDismissOtherFullScreen(here.firstObject[0], rec);   // (full screen it comes: one full-screen app at a time)
#endif
    gMSWSMQuietUntil = CACurrentMediaTime() + 1.0;   // (the tick lets SpringBoard's transition land first)
    DMMSWSave();
    DM_FEATURE_MARK("mac-switcher-bring-here");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ asked for (SpringBoard's own transition): its window was on %@ -- it comes to %@ (Go to the App's Desktop is off; %lu window(s) with it)", DMSMKeyText(rec), fromName, hereName, (unsigned long)(plan.count - 1)]);
    DMMSWSMLeftOut(left, hereName);
    return YES;
}

// ---- the view's thumbnails: the current desktop's windows are Stage Manager's window cards (our title bar on top of each), back to front ----
static NSArray *DMMSWSMCollect(UIView *root) {
    NSMutableArray<DMMSWTile *> *out = [NSMutableArray array];
    id shown = DMMSWIsMain() ? DMSMIPadStageShown() : DMMSWSMShownHere();   // (another display's: the stage it shows, 1.8.7)
    NSDictionary *m = shown ? DMSMStageItemsMap(shown) : nil;   // (the Home Screen: the desktop's stage is hidden, no window shows)
    NSMutableDictionary<NSString *, NSNumber *> *order = [NSMutableDictionary dictionary];   // (window key -> its interaction time)
    for (id it in m) { NSString *k = DMSMItemKey(it); if (k.length) order[k] = @(DMSMAttrTimeOr(m[it], 0)); }
    NSMutableArray<UIView *> *cards = [NSMutableArray array];
    for (UIView *card in DMMSWSMVisibleCards()) if (order[DMSMCardKey(card)]) [cards addObject:card];   // (not in the front stage: a card of another stage on its way out)
    [cards sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        long long ta = order[DMSMCardKey(a)].longLongValue, tb = order[DMSMCardKey(b)].longLongValue;
        return ta < tb ? NSOrderedAscending : (ta > tb ? NSOrderedDescending : NSOrderedSame);
    }];
    for (UIView *card in cards) {
        NSString *k = DMSMCardKey(card);
        DMMSWTile *t = [DMMSWTile new];
        BOOL full = DMSMCardIsFullSize(card);
        // (a tile names its window by its KEY (MacSwitcher.h t.bundle): a pick brings that very window forward, a drag moves that window only --
        //  two windows of one app are two tiles; the title is its app's name)
        t.kind = full ? DMMSWKindFullScreen : DMMSWKindStage; t.source = card; t.title = DMMSWAppName(DMSMKeyBundle(k)); t.bundle = k;
        t.inner = [[UIView alloc] initWithFrame:root.bounds];
        t.inner.userInteractionEnabled = NO;
        CGRect r = CGRectNull;
        if (!DMMSWPortalInPlace(card, root, t.inner, &r) || CGRectIsNull(r) || r.size.width < 20.0 || r.size.height < 20.0) {
            for (UIView *p in [t.inner.subviews copy]) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); }
            continue;
        }
        if (!full && DMSMCardHasBar(card)) r = CGRectUnion(r, [card convertRect:CGRectMake(0, -kSMBarH, card.bounds.size.width, kSMBarH) toView:root]);   // (the title bar is part of the window: drawn by the portal, it sits above the card)
        t.sourceRect = r;
        [out addObject:t];
    }
    if (gNativeLayer && !gNativeLayer.hidden && DMMSWIsMain())   // (Finder's windows over them, as in MacSwitcher.h's own collect -- the iPad's)
        for (DMNativeWindow *w in [gNativeWindows copy]) {
            if (w.hidden || !w.superview || w.alpha < 0.05) continue;
            DMMSWTile *t = [DMMSWTile new];
            t.kind = DMMSWKindNative; t.source = w; t.title = w.title.length ? w.title : (MSBDShownOwnApp(w.appName) ?: @"Window"); t.native = w;
            t.inner = [[UIView alloc] initWithFrame:root.bounds];
            t.inner.userInteractionEnabled = NO;
            CGRect r = CGRectNull;
            if (!DMMSWPortalInPlace(w, root, t.inner, &r) || CGRectIsNull(r) || r.size.width < 20.0 || r.size.height < 20.0) {
                for (UIView *p in [t.inner.subviews copy]) { [gMSWPortals removeObjectIdenticalTo:p]; DMMSWPortalLetGo(p); }
                continue;
            }
            t.sourceRect = r;
            [out addObject:t];
        }
    return out;
}

// The Home Screen as last left (gMSWSMHomeShot) as a picture of its own, for behind a desktop's windows: a new view showing the same contents (a
// picture view is in one place at a time, and an empty desktop's slide picture is the original). nil when it has no contents to share (a picture
// drawn by its sublayers) or the screen has another shape now: then the wallpaper, as before.
static CALayer *DMMSWSMHomeBackdropSource(CGRect b) {   // (the layer holding the Home Screen picture's contents, nil when none to share)
    UIView *h = gMSWSMHomeShot;
    if (!h || !CGSizeEqualToSize(h.bounds.size, b.size)) return nil;
    if (h.layer.contents) return h.layer;
    for (CALayer *l in h.layer.sublayers) if (l.contents && CGRectEqualToRect(CGRectIntegral(l.frame), CGRectIntegral(h.layer.bounds))) return l;
    return nil;
}
static BOOL DMMSWSMHomeBackdropOK(CGRect b) { return DMMSWSMHomeBackdropSource(b) != nil; }
static UIView *DMMSWSMHomeBackdrop(CGRect b) {
    UIView *h = gMSWSMHomeShot;
    CALayer *src = DMMSWSMHomeBackdropSource(b);
    if (!src) return nil;
    UIView *v = [[UIView alloc] initWithFrame:b];
    v.userInteractionEnabled = NO;
    v.layer.contents = src.contents; v.layer.contentsRect = src.contentsRect; v.layer.contentsGravity = src.contentsGravity; v.layer.contentsScale = src.contentsScale;
    // (an image slot of the render server's: kept alive while any view shows it, MacSwitcher.h. iPadOS 16 and later: the slot is the picture view's own --
    //  UIKit's snapshot view --, so that view is kept as long as this one: two empty desktops beside each other both show it, and it can be replaced or
    //  let go under memory pressure in between)
    objc_setAssociatedObject(v, kMSWSlotKey, objc_getAssociatedObject(h, kMSWSlotKey) ?: h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return v;
}
// An away desktop drawn from its parts (its picture is stale: windows moved onto it by a remove, or one closed while away): what is behind the
// windows -- the Home Screen as last left (since 1.3.5 every Stage Manager desktop has the Home Screen behind its windows, sm-desktop), else the
// wallpaper -- and its windows' pictures at their places, back to front.
static UIView *DMMSWSMComposedDesktop(NSInteger did, CGRect b) {
    DMMSWDropProtectedPictures();
    UIView *c = [[UIView alloc] initWithFrame:b];
    c.backgroundColor = [UIColor blackColor];
    c.clipsToBounds = YES;
    DMMSWWallLazy();   // (the wallpaper, read once: right after a respring nothing had asked for it yet -- a drawn desktop had nothing behind its windows)
    UIView *home = DMMSWSMHomeBackdrop(b);
    if (home) { [c addSubview:home]; DM_FEATURE_MARK("mac-switcher-sm-home-behind"); }
    else {
        DMMSWWallView(c, NO);   // (the wallpaper as the other engines' desktops drawn from their parts take it, MacSwitcher.h: it follows a change of
                                //  our Desktop Picture while it shows, and iPadOS 17's poster is turned as shown, contentsTransform)
        // (no picture of the Home Screen to put behind the windows -- since a respring, or let go under memory pressure --: the Home Screen, the
        //  Dock and the menu bar come in live on the slide, under the windows' pictures (MacSwitcher.h DMMSWSlShared, tag 0x4D53 below), as on an
        //  empty desktop without that picture and on the other engines' desktops drawn from their parts (DMMSWDeskPicture). They were missing in
        //  the slide and popped in at the reveal, 1.4.1 logic test; more often since H-2 drew every such desktop. Debug /tmp/msw-sm-noshared = before.)
        if (!DMTestFlag("/tmp/msw-sm-noshared")) {
            objc_setAssociatedObject(c, kMSWSharedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(c, kMSWDrawnKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (kept after a window lands on it: asked again at each slide)
        }
    }
    NSUInteger n = 0, icons = 0;
    for (NSArray *w in [DMMSWSMDeskWindows(did) reverseObjectEnumerator]) {
        UIView *pic = gMSWWinShots[w[3]];
        BOOL turned = NO;
        CGRect r = DMMSWSMPlaceIn(w, b, &turned);
        if (CGRectIsNull(r) || CGRectIsEmpty(r)) continue;
        if (pic && !turned) {   // (taken in the other shape: stretched, its app's icon instead)
            [pic removeFromSuperview];
            pic.transform = CGAffineTransformIdentity;
            pic.frame = r;
            pic.tag = 0x4D53;   // (a window's picture: over the shared windows' portals)
            [c addSubview:pic];
            n++;
            continue;
        }
        // (no picture kept: the window's place, a dark card with its app's icon -- what is on that desktop, at a glance)
        UIView *card = [[UIView alloc] initWithFrame:r];
        card.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.92];
        card.layer.cornerRadius = 10.0; card.layer.cornerCurve = kCACornerCurveContinuous;
        card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor; card.layer.borderWidth = 1.0;
        UIImage *icon = DMAppIcon(DMSMKeyBundle(w[3]));
        if (icon) {
            CGFloat side = MIN(96.0, MIN(r.size.width, r.size.height) * 0.4);
            UIImageView *iv = [[UIImageView alloc] initWithImage:icon];
            iv.frame = CGRectMake((r.size.width - side) / 2.0, (r.size.height - side) / 2.0, side, side);
            [card addSubview:iv];
        }
        card.tag = 0x4D53;   // (its place: over the shared windows' portals too)
        [c addSubview:card];
        icons++;
    }
    DMLog([NSString stringWithFormat:@"[macswitcher] desktop %ld's thumbnail drawn from %@, %lu window pictures and %lu app icons", (long)did,
        home ? @"the Home Screen" : [NSString stringWithFormat:@"%@ (the Home Screen, the Dock and the menu bar live on a slide)", gMSWWallContents ? @"its wallpaper" : @"nothing behind"], (unsigned long)n, (unsigned long)icons]);
    return c;
}

#if DEBUG
// ---- debug triggers: mswsm_desks (every desktop's windows as Stage Manager has them), mswsm_note (the notice), mswsm_cap (the full-desktop answers) ----
static BOOL DMMSWSMTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"mswsm_desks"]) {
        NSMutableString *o = [NSMutableString stringWithFormat:@"[macswitcher] SM desktops %@ current %@ (id %ld), switching %d, front app %@, minimized %@",
            [gMSWDesks componentsJoinedByString:@","], DMMSWDeskName(gMSWCur), (long)DMMSWCurId(), gMSWSwitching, [DMFrontApp() bundleIdentifier] ?: @"-", [[DMSMMinimizedSet() allObjects] componentsJoinedByString:@","] ?: @"-"];
        for (NSNumber *d in gMSWDesks) {
            NSMutableArray *names = [NSMutableArray array];
            for (NSArray *w in DMMSWSMDeskWindows(d.integerValue)) [names addObject:[NSString stringWithFormat:@"%@ (t %lld, policy %ld, stage %p)", DMSMKeyText(w[3]), DMSMAttrTimeOr(w[2], 0), DMSMPolicyOf(w[2]), w[0]]];
            [o appendFormat:@"\n  %@: %@", DMMSWDeskName([gMSWDesks indexOfObject:d]), names.count ? [names componentsJoinedByString:@", "] : @"no window"];
        }
        for (NSString *b in gMSWWinDesk) [o appendFormat:@"\n  record %@ -> %@", DMSMKeyText(b), gMSWWinDesk[b]];
        NSUInteger k = 0;
        for (id al in DMSMRecentStages()) {
            if (k++ >= 8) break;
            NSMutableArray *bs = [NSMutableArray array];
            for (id it in DMSMStageItemsMap(al)) [bs addObject:[NSString stringWithFormat:@"%@/%lld", DMSMKeyText(DMSMItemKey(it)), DMSMRoleOr(al, it, -1)]];
            [o appendFormat:@"\n  stage %p%@: %@", al, DMSMIsMainIdentity(DMSMStageDisplayIdentity(al)) ? @"" : @" (other display)", [bs componentsJoinedByString:@", "]];
        }
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"mswsm_watch_"]) {   // mswsm_watch_<ms>: the window cards as drawn, every frame for <ms>, each change logged (I-5: what shows after a switch)
        __block int left = MAX(1, MIN(600, [[cmd substringFromIndex:12] intValue] * 60 / 1000));
        __block NSString *before = nil;
        CFTimeInterval t0 = CACurrentMediaTime();
        __block void (^step)(void);
        void (^s)(void) = ^{
            NSString *now = DMMSWSMCardsDrawn();
            if (![now isEqualToString:before]) DMLog([NSString stringWithFormat:@"[mswwatch] +%.0f ms: %@", (CACurrentMediaTime() - t0) * 1000, now.length ? now : @"-"]);
            before = now;
            if (--left > 0) DMMSWAfter(1.0 / 60.0, step);
            else { DMLog([NSString stringWithFormat:@"[mswwatch] done after %.0f ms", (CACurrentMediaTime() - t0) * 1000]); step = nil; }
        };
        step = s;
        DMMSWAsync(step);
    }
    else if ([cmd hasPrefix:@"mswsm_note"]) DMMSWSMNotice([NSString stringWithFormat:@"%@: Clock was minimized.", DMMSWSMHoldsUpTo(@"Desktop 2")]);
    else if ([cmd isEqualToString:@"mswsm_cap"])   // (the full-desktop answers, DMMSWSMAtCap: 0 a new desktop, 1 the oldest minimized, 2 refused, 3 its own desktop comes)
        DMLog([NSString stringWithFormat:@"[macswitcher] a desktop holds up to %lu windows; full: open %d (minimized, one desktop %d), merge %d, drop %d, bring %d", (unsigned long)DMSMWindowCap(),
            DMMSWSMAtCap(DMMSWSMCapOpen, NO), DMMSWSMAtCap(DMMSWSMCapOpen, YES), DMMSWSMAtCap(DMMSWSMCapMerge, NO), DMMSWSMAtCap(DMMSWSMCapDrop, NO), DMMSWSMAtCap(DMMSWSMCapBring, NO)]);
    else if ([cmd isEqualToString:@"mswsm_pics"] || [cmd isEqualToString:@"mswsm_drop"]) {   // the pictures kept (and mswsm_drop: all let go, to measure their memory)
        DMLog([NSString stringWithFormat:@"[macswitcher] pictures: %lu desktops (%@), %lu windows, Home %d", (unsigned long)gMSWShots.count, [[gMSWShots allKeys] componentsJoinedByString:@","], (unsigned long)gMSWWinShots.count, gMSWSMHomeShot != nil]);
        if ([cmd isEqualToString:@"mswsm_drop"]) { [gMSWShots removeAllObjects]; [gMSWShotSet removeAllObjects]; [gMSWWinShots removeAllObjects]; gMSWSMHomeShot = nil; DMLog(@"[macswitcher] pictures: all let go"); }
    }
    else return NO;
    return YES;
}
#endif

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDMacSwitcher.h) ============================================================
MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppKeysOnly(void) { return DMMSWAppKeysOnly(); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWAppName(NSString *bundle) { return DMMSWAppName(bundle); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppSwitcherAvailable(void) { return DMMSWAppSwitcherAvailable(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppSwitcherAvailableOn(UIScreen *s) { return DMMSWAppSwitcherAvailableOn(s); }
MSBD_INTERNAL void MSBDMSW_DMMSWApplyPref(BOOL want) { DMMSWApplyPref(want); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWBareTypes(const char *enc) { return DMMSWBareTypes(enc); }
MSBD_INTERNAL void MSBDMSW_DMMSWClose(DMMSWTile *pick, BOOL animated) { DMMSWClose(pick, animated); }
MSBD_INTERNAL NSInteger MSBDMSW_DMMSWCurId(void) { return DMMSWCurId(); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWDeskName(NSUInteger i) { return DMMSWDeskName(i); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWDiagLine(void) { return DMMSWDiagLine(); }
MSBD_INTERNAL void MSBDMSW_DMMSWDockMovedRecords(void) { DMMSWDockMovedRecords(); }
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWElsewhereIndex(NSString *b) { return DMMSWElsewhereIndex(b); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWForMain(void) { return DMMSWForMain(); }
MSBD_INTERNAL void MSBDMSW_DMMSWForgetApp(NSString *b) { DMMSWForgetApp(b); }
MSBD_INTERNAL UIView *MSBDMSW_DMMSWFullScreenView(NSString *bundle, BOOL logAll) { return DMMSWFullScreenView(bundle, logAll); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWGesturesOn(void) { return DMMSWGesturesOn(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWHasMethod(Class c, NSString *sel, NSString *types) { return DMMSWHasMethod(c, sel, types); }
MSBD_INTERNAL void MSBDMSW_DMMSWHomeTick(void) { DMMSWHomeTick(); }
MSBD_INTERNAL void MSBDMSW_DMMSWHookActivation(void) { DMMSWHookActivation(); }
MSBD_INTERNAL void MSBDMSW_DMMSWHookHomeButton(void) { DMMSWHookHomeButton(); }
#if DEBUG
MSBD_INTERNAL void MSBDMSW_DMMSWInstallProbes(void) { DMMSWInstallProbes(); }
#endif
MSBD_INTERNAL BOOL MSBDMSW_DMMSWIsOpen(void) { return DMMSWIsOpen(); }
MSBD_INTERNAL void MSBDMSW_DMMSWKeptMadeFullScreen(NSString *b, BOOL full) { DMMSWKeptMadeFullScreen(b, full); }
MSBD_INTERNAL void MSBDMSW_DMMSWKeysRefresh(void) { DMMSWKeysRefresh(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWLaunchSwitches(NSString *b) { return DMMSWLaunchSwitches(b); }
MSBD_INTERNAL DMMSWModel *MSBDMSW_DMMSWM(void) { return DMMSWM(); }
MSBD_INTERNAL void MSBDMSW_DMMSWMWCloseQuitAway(NSString *b) { DMMSWMWCloseQuitAway(b); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWMulti(void) { return DMMSWMulti(); }
MSBD_INTERNAL void MSBDMSW_DMMSWNewStage(UIView *stage, NSString *b) { DMMSWNewStage(stage, b); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWOSOK(void) { return DMMSWOSOK(); }
MSBD_INTERNAL void MSBDMSW_DMMSWOpen(NSString *why) { DMMSWOpen(why); }
MSBD_INTERNAL void MSBDMSW_DMMSWOpenOn(UIScreen *s, NSString *why) { DMMSWOpenOn(s, why); }
MSBD_INTERNAL void MSBDMSW_DMMSWOurWallChanged(void) { DMMSWOurWallChanged(); }
MSBD_INTERNAL void MSBDMSW_DMMSWPurgeOpenTiles(NSString *b) { DMMSWPurgeOpenTiles(b); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWQuietTransition(NSString *open, NSString *why) { return DMMSWQuietTransition(open, why); }
MSBD_INTERNAL void MSBDMSW_DMMSWRecordsBeforeRestore(NSArray<NSString *> *savedApps) { DMMSWRecordsBeforeRestore(savedApps); }
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWSMAimPlace(void) { return DMMSWSMAimPlace(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAlive(NSMutableSet<NSString *> *keys, NSMutableSet<NSString *> *apps) { return DMMSWSMAlive(keys, apps); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMApply(void) { DMMSWSMApply(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedBringHere(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSDictionary<NSString *, id> *askedEntity, id identity) { return DMMSWSMAskedBringHere(ctx, asked, askedW, askedEntity, identity); }
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSW_DMMSWSMAskedDeskWindows(void) { return DMMSWSMAskedDeskWindows(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedFull(id ctx, NSArray<NSArray *> *asked, NSArray<NSString *> *fresh, NSDictionary<NSString *, id> *askedEntity, id identity, NSString *front) { return DMMSWSMAskedFull(ctx, asked, fresh, askedEntity, identity, front); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMAskedJoined(NSArray<NSString *> *fresh, NSArray<NSString *> *left) { DMMSWSMAskedJoined(fresh, left); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedLeaveOn(id identity, NSArray<NSString *> *keys) { return DMMSWSMAskedLeaveOn(identity, keys); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMAskedOnEmpty(NSArray<NSString *> *keys) { DMMSWSMAskedOnEmpty(keys); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMCanTake(void) { return DMMSWSMCanTake(); }
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMCardPicture(UIView *card, CGRect *onScreen) { return DMMSWSMCardPicture(card, onScreen); }
MSBD_INTERNAL NSArray *MSBDMSW_DMMSWSMCollect(UIView *root) { return DMMSWSMCollect(root); }
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMComposedDesktop(NSInteger did, CGRect b) { return DMMSWSMComposedDesktop(did, b); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMDeskFull(NSInteger did) { return DMMSWSMDeskFull(did); }
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMDeskPicture(NSInteger did, CGRect b) { return DMMSWSMDeskPicture(did, b); }
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSW_DMMSWSMDeskWindows(NSInteger did) { return DMMSWSMDeskWindows(did); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWSMDiagLine(void) { return DMMSWSMDiagLine(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMDropRefused(NSInteger did) { return DMMSWSMDropRefused(did); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMElsewhere(NSString *k) { return DMMSWSMElsewhere(k); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMElsewhereFor(id identity, NSString *key) { return DMMSWSMElsewhereFor(identity, key); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMJoin(id ctx, id act, NSString *key) { return DMMSWSMJoin(ctx, act, key); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMJoinOn(id identity, id ctx, id act, NSString *key) { return DMMSWSMJoinOn(identity, ctx, act, key); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMLeftOut(NSArray<NSString *> *keys, NSString *desk) { DMMSWSMLeftOut(keys, desk); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMMerged(NSUInteger into) { DMMSWSMMerged(into); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMMoveFinish(NSString *b, NSInteger toId) { DMMSWSMMoveFinish(b, toId); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMMoveRecord(NSString *b, NSInteger toId) { DMMSWSMMoveRecord(b, toId); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMRecordFirst(void) { DMMSWSMRecordFirst(); }
MSBD_INTERNAL NSNumber *MSBDMSW_DMMSWSMRecordOf(NSString *k) { return DMMSWSMRecordOf(k); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMRedirect(NSInteger side, CGFloat v, NSString *why) { return DMMSWSMRedirect(side, v, why); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMRequestEmpty(id identity, NSString *why) { return DMMSWSMRequestEmpty(identity, why); }
MSBD_INTERNAL NSString *MSBDMSW_DMMSWSMShowDesk(NSInteger did, NSString *why) { return DMMSWSMShowDesk(did, why); }
MSBD_INTERNAL id MSBDMSW_DMMSWSMShownOn(id identity) { return DMMSWSMShownOn(identity); }
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWSMStagesNow(NSMutableArray<NSArray<NSString *> *> *stages) { return DMMSWSMStagesNow(stages); }
MSBD_INTERNAL id MSBDMSW_DMMSWSMStateStage(id identity) { return DMMSWSMStateStage(identity); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void)) { DMMSWSMSwitchRun(to, why, v, done); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMTVDesktops(id identity) { return DMMSWSMTVDesktops(identity); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMTaken(void) { DMMSWSMTaken(); }
MSBD_INTERNAL void MSBDMSW_DMMSWSMTakenLift(NSInteger k, CGFloat v) { DMMSWSMTakenLift(k, v); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMTrigger(NSString *cmd) { return DMMSWSMTrigger(cmd); }
#endif
MSBD_INTERNAL UIScreen *MSBDMSW_DMMSWScreen(void) { return DMMSWScreen(); }
MSBD_INTERNAL void MSBDMSW_DMMSWScreenOff(void) { DMMSWScreenOff(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWShowAppSwitcher(void) { return DMMSWShowAppSwitcher(); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWShowAppSwitcherOn(UIScreen *s) { return DMMSWShowAppSwitcherOn(s); }
MSBD_INTERNAL BOOL MSBDMSW_DMMSWStockOnce(void) { return DMMSWStockOnce(); }
MSBD_INTERNAL void MSBDMSW_DMMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void)) { DMMSWSwitchTo(to, why, done); }
MSBD_INTERNAL void MSBDMSW_DMMSWTick(void) { DMMSWTick(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMMSWTrigger(NSString *cmd) { return DMMSWTrigger(cmd); }
#endif
MSBD_INTERNAL BOOL MSBDMSW_DMMSWWindowElsewhere(NSString *b) { return DMMSWWindowElsewhere(b); }
MSBD_INTERNAL NSArray<UIView *> *MSBDMSW_DMRStripBurstBeginForViews(NSArray<UIView *> *taking) { return DMRStripBurstBeginForViews(taking); }
MSBD_INTERNAL void MSBDMSW_DMRStripBurstEnd(NSArray<UIView *> *burst) { DMRStripBurstEnd(burst); }
MSBD_INTERNAL double MSBDMSW_DMRStripFlightDelay(UIView *window) { return DMRStripFlightDelay(window); }
MSBD_INTERNAL CGRect MSBDMSW_DMRStripFlightRect(UIView *window, BOOL *faded) { return DMRStripFlightRect(window, faded); }
MSBD_INTERNAL void MSBDMSW_DMRStripForgetQuitApp(NSString *k) { DMRStripForgetQuitApp(k); }
MSBD_INTERNAL CGRect MSBDMSW_DMRStripHomeAreaBeside(CGRect area) { return DMRStripHomeAreaBeside(area); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripHomeBandOn(void) { return DMRStripHomeBandOn(); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripKeys(NSSet<UIPress *> *presses) { return DMRStripKeys(presses); }
MSBD_INTERNAL void MSBDMSW_DMRStripLanded(UIView *window) { DMRStripLanded(window); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripMenuOffered(void) { return DMRStripMenuOffered(); }
MSBD_INTERNAL void MSBDMSW_DMRStripMenuReveal(void) { DMRStripMenuReveal(); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripMoveOffered(void) { return DMRStripMoveOffered(); }
MSBD_INTERNAL CGRect MSBDMSW_DMRStripNativeFlight(DMNativeWindow *w, BOOL into) { return DMRStripNativeFlight(w, into); }
MSBD_INTERNAL void MSBDMSW_DMRStripNativeLanded(DMNativeWindow *w) { DMRStripNativeLanded(w); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripOn(void) { return DMRStripOn(); }
MSBD_INTERNAL void MSBDMSW_DMRStripRestoreEntry(UIView *st, NSDictionary *saved) { DMRStripRestoreEntry(st, saved); }
MSBD_INTERNAL NSDictionary *MSBDMSW_DMRStripSavedEntry(UIView *st) { return DMRStripSavedEntry(st); }
MSBD_INTERNAL void MSBDMSW_DMRStripSwitchedOff(void) { DMRStripSwitchedOff(); }
MSBD_INTERNAL void MSBDMSW_DMRStripTick(void) { DMRStripTick(); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripTickNeeded(void) { return DMRStripTickNeeded(); }
MSBD_INTERNAL void MSBDMSW_DMRStripWillMinimize(UIView *stage) { DMRStripWillMinimize(stage); }
MSBD_INTERNAL int MSBDMSW_DMRStripSide(void) {   // (the screen's side that is the strip's now: 0 none, 1 left, 2 right -- no tile by dragging there, FB05)
    if (!gRStripPref || !DMRStripOn()) return 0;
    return MSBDRStripOnRight(DMDockSideNow([UIScreen mainScreen].bounds.size) == MSBDDockLeft) ? 2 : 1;
}
MSBD_INTERNAL CGRect MSBDMSW_DMRStripPlaceNow(UIView *st) { return DMRStripPlaceNow(st); }
MSBD_INTERNAL BOOL MSBDMSW_DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state) { return DMRStripWindowDrag(win, g, state); }
MSBD_INTERNAL BOOL MSBDMSW_DMWinCardBusy(void) { return DMWinCardBusy(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMRStripTrigger(NSString *cmd) { return DMRStripTrigger(cmd); }
MSBD_INTERNAL BOOL MSBDMSW_DMWinCardTrigger(NSString *cmd) { return DMWinCardTrigger(cmd); }
#endif
MSBD_INTERNAL void MSBDMSW_DMWinCardsSwitcherComing(long long mode) { DMWinCardsSwitcherComing(mode); }
MSBD_INTERNAL void MSBDMSW_DMWinCardsTick(void) { DMWinCardsTick(); }
MSBD_INTERNAL __typeof__(gMSWAwayNatives) *MSBDMSW_gMSWAwayNatives_ref(void) { return &gMSWAwayNatives; }
MSBD_INTERNAL __typeof__(gMSWDiagButton) *MSBDMSW_gMSWDiagButton_ref(void) { return &gMSWDiagButton; }
MSBD_INTERNAL __typeof__(gMSWFullScreen) *MSBDMSW_gMSWFullScreen_ref(void) { return &gMSWFullScreen; }
MSBD_INTERNAL __typeof__(gMSWGoToAppDesk) *MSBDMSW_gMSWGoToAppDesk_ref(void) { return &gMSWGoToAppDesk; }
MSBD_INTERNAL __typeof__(gMSWOn) *MSBDMSW_gMSWOn_ref(void) { return &gMSWOn; }
MSBD_INTERNAL __typeof__(gMSWOpen) *MSBDMSW_gMSWOpen_ref(void) { return &gMSWOpen; }
MSBD_INTERNAL __typeof__(gMSWSMEmptyTaken) *MSBDMSW_gMSWSMEmptyTaken_ref(void) { return &gMSWSMEmptyTaken; }
MSBD_INTERNAL __typeof__(gMSWSwipeQuit) *MSBDMSW_gMSWSwipeQuit_ref(void) { return &gMSWSwipeQuit; }
MSBD_INTERNAL __typeof__(gMSWSwitching) *MSBDMSW_gMSWSwitching_ref(void) { return &gMSWSwitching; }
MSBD_INTERNAL __typeof__(gMSWTrackEnding) *MSBDMSW_gMSWTrackEnding_ref(void) { return &gMSWTrackEnding; }
MSBD_INTERNAL __typeof__(gMSWWinDesk) *MSBDMSW_gMSWWinDesk_ref(void) { return &gMSWWinDesk; }
MSBD_INTERNAL __typeof__(gRStripPref) *MSBDMSW_gRStripPref_ref(void) { return &gRStripPref; }
MSBD_INTERNAL __typeof__(kMSWNativeDeskKey) *MSBDMSW_kMSWNativeDeskKey_ref(void) { return &kMSWNativeDeskKey; }
