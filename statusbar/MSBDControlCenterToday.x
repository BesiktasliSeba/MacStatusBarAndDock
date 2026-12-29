// MSBDControlCenterToday.x -- Wave 2 M06 mechanical extraction from StatusBar.x + 7 Control Center / Banner headers.
#define MSBD_CC_MODULE_TU 1
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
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
#import "../common/VersionGate.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/FocusLock.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#include "../common/DisplayPrefs.h"
#include "../common/HiddenApps.h"   // (what an app hidden with Face ID plays is not in the media tile)
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/MacCardLook.h"
#include "../common/BannerActions.h"
#include "../common/Composing.h"
#include "../common/AppIconClip.h"
#include "../common/DockSide.h"
#include "../common/PixelGrid.h"
#import "../common/CrashExplain.h"
#import "../common/UpdateCheck.h"
#import "MSBDCoreInternal.h"
#import "MSBDSystemMenus.h"
#import "MSBDMacSwitcher.h"
#import "MSBDControlCenterToday.h"

static const CGFloat kDividerH = 1.0;

@interface UIWindow (DMPrivateEarlyCC)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface SBControlCenterController : NSObject
- (UIGestureRecognizer *)statusBarPullGestureRecognizer;
@end

// Intra-module forward declarations (formerly in StatusBar.x above CCPanel.h)
static BOOL DMCCPanelWanted(void);
static BOOL DMCC18PanelWanted(void);
static BOOL DMCCPanelOn(void);
static BOOL DMCCPanelLeavesDesktop(void);
static BOOL DMCCPanelOwnView(UIView *v);
static BOOL DMCCPanelRoomForModule(NSString *mid, int w, int h, BOOL *room, NSString **why);
static void DMCCTWiFiListChanged(void);
static BOOL DMCCTWiFiPageShown(void);
static void DMCCTMakeTiles(void);
static BOOL DMCC18TilesAreOurs(void);
static BOOL DMCC18AppleModuleOpen(NSString *mid);
static void DMCC18PageClose(BOOL animated);
static void DMCC18PageResized(void);
static void DMCCTPanelWillPresent(void);
static void DMCCTPanelDidDismiss(void);
static void DMCCTScreenOff(void);
static void DMBannerScreenOff(void);
static void DMBannerTick(void);
static dispatch_block_t DMCCTCloseThen(dispatch_block_t action);
static void DMTodayGiveBack(NSString *why);
static BOOL DMCCPanelEscape(NSSet<UIPress *> *presses);
static BOOL DMCC18PanelEscape(NSSet<UIPress *> *presses);

// ---- windows survive a respring (BigSurCenter height fix) ----
// BigSurCenter's Control Center is a 370 x 794 panel that slides down at the right, nearly the height of the screen. Its content view sits in a
// plain container that BigSurCenter moves by changing its frame; scaling that container from its top right corner makes the whole panel
// smaller while its slide animation and its touches (UIKit maps them through the scale) keep working.
static CGFloat gCCPanelTop = 20.0;   // where the panel rests below the top of the screen (learned from its frame; it slides in from above)
// (Menu Bar Size, 1.7.3: the panel rests 20 pt down, right under iOS's own bar; under the taller bar of Medium and Large its top sat inside the bar,
//  over its lower 10 / 17 pt (iPad 2, device pass). Drawn that much lower -- as much as the bar grew, MenuBarSize.h MSBDCCPanelShift --, it keeps
//  today's place against the bar. Small: 0, as before.)
static CGFloat DMCCPanelShift(void) { return MSBDCCPanelShift(gDMBarSize, DMMenuBarHeight(), DMMenuBarStockHeight()); }
static void DMScalePanelView(UIView *panel) {
    if (!panel || panel.bounds.size.width < 100.0) return;
    if (panel.frame.origin.y >= 0.0) gCCPanelTop = panel.frame.origin.y;
    // Only what is DRAWN inside the container is scaled (sublayerTransform), from its top right corner. The container keeps its own size.
    CGFloat k = gCCScale, down = DMCCPanelShift();
    CGSize s = panel.bounds.size;
    CATransform3D want = CATransform3DIdentity;
    if (k < 0.999) want = CATransform3DTranslate(CATransform3DMakeScale(k, k, 1.0), s.width * (1.0 - k) / (2.0 * k), -s.height * (1.0 - k) / (2.0 * k), 0.0);
    if (down > 0.0) want = CATransform3DConcat(want, CATransform3DMakeTranslation(0.0, down, 0.0));   // (then down by the bar's growth; UIKit maps touches through it as through the scale)
    if (!CATransform3DEqualToTransform(panel.layer.sublayerTransform, want)) panel.layer.sublayerTransform = want;
    if (!CGAffineTransformIsIdentity(panel.transform)) panel.transform = CGAffineTransformIdentity;
}
static void DMScaleControlCenterPanel(UIView *content) { DMScalePanelView(content.superview); }
// BigSurCenter works out its panel height as (the toggle grid's position converted into a view ABOVE the panel) + (the grid's content height) + 20,
// capped to the screen. With the panel scaled, that converted position shrinks (20 + 550 x 0.82 instead of 570), so the height came out 736
// instead of 794 and the last row of modules (memory readout, QR, translator, sidebar toggle) was cut off. Rather than fight the conversion,
// the height is corrected where BigSurCenter stores it: setiPadHeight: gets the true value, and the constraint call that follows it (which would
// write the short value back) is sent to a throw-away constraint.
@interface SCContentViewController : UIViewController @end
static BOOL gSwallowHeightConstraint = NO;
static CGFloat gCorrectedPanelHeight = 0.0;
static NSLayoutConstraint *gDummyHeightConstraint = nil;
%group BSCHeightFix
%hook SCContentViewController
- (void)setiPadHeight:(CGFloat)h {
    UIView *panel = self.view;
    if (gCCScale < 0.999 && panel && !CATransform3DIsIdentity(panel.layer.sublayerTransform)) {
        UICollectionView *grid = nil;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:panel];
        while (stack.count && !grid) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([v isKindOfClass:[UICollectionView class]] && v.bounds.size.width > 300.0 && v.bounds.size.width < 340.0) grid = (UICollectionView *)v;
            else [stack addObjectsFromArray:v.subviews];
        }
        if (grid) {
            // The grid's true position inside the panel: frames ignore transforms, so add them up (a convertRect: into the panel would include the scale).
            CGFloat gridY = 0.0;
            for (UIView *v = grid; v && v != panel; v = v.superview) { gridY += v.frame.origin.y; if (v.superview && v.superview != panel) gridY -= v.superview.bounds.origin.y; }
            CGRect r = CGRectMake(0.0, gridY, 0.0, 0.0);
            CGRect screen = [UIScreen mainScreen].bounds;
            // BigSurCenter caps the panel to the screen; drawn at this scale the panel needs 1/scale as much height to fill the same room, so the whole
            // grid (all three rows) fits instead of its last row being cut off at the bottom.
            // (BigSurCenter adds the panel's own 20 pt offset on top of that, leaving 40 pt under the last row; 20 pt matches the margin at the sides.)
            // (Menu Bar Size: drawn lower under a taller bar, DMCCPanelShift -- that much less room under it)
            CGFloat wanted = MIN(r.origin.y + grid.contentSize.height + 20.0, (MIN(screen.size.width, screen.size.height) - 40.0 - DMCCPanelShift()) / gCCScale);
            if (wanted > h + 0.5) {
                DMLog([NSString stringWithFormat:@"[bsc] panel height %.1f corrected to %.1f", h, wanted]);
                h = wanted; gCorrectedPanelHeight = wanted; gSwallowHeightConstraint = YES;
            }
        }
    }
    %orig(h);
}
- (NSLayoutConstraint *)heightConstraint {
    NSLayoutConstraint *c = %orig;
    if (!gSwallowHeightConstraint) return c;
    gSwallowHeightConstraint = NO;   // this is the call right after setiPadHeight: - it is about to be given the short height
    if (c && fabs(c.constant - gCorrectedPanelHeight) > 0.5) c.constant = gCorrectedPanelHeight;
    if (!gDummyHeightConstraint) gDummyHeightConstraint = [[UIView new].heightAnchor constraintEqualToConstant:0.0];
    return gDummyHeightConstraint;
}
%end
%end
static BOOL gBSCHeightFixHooked = NO;
static void DMTryHookBigSurCenter(int attempt) {
    if (gBSCHeightFixHooked) return;
    if (objc_getClass("SCContentViewController")) {
        gBSCHeightFixHooked = YES;
        %init(BSCHeightFix);
        DMLog(@"[bsc] height fix installed");
    } else if (attempt < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookBigSurCenter(attempt + 1); });
    }
}
// ==== SECTION: CCStyleSB.h ====
// CCStyleSB.h -- Control Center Style in SpringBoard (1.8.0 item 3; common/CCStyle.h, CCStyleNow.h): the style chosen and the style in force
// (BigSurCenter while its classes are loaded, whatever is chosen), published for Settings (kMSBDCCStyleState: the Control Center group's note,
// "BigSurCenter stays loaded until you respring" / "loads after a respring"), and at the start whether the root helper has a switch to make --
// BigSurCenter loaded although another style is chosen, or chosen and installed but not loaded --: then the start's respring question waits for
// the helper's word and is asked only when the helper really changed what loads (DMCheckEngineWarnings, as for the engines). Our own Control Center
// (CCPanel.h) asks the same: DMCCStyleChosenNow, DMCCStyleInForceNow. Read at the start and at each change of our settings, never per opening.
// Included once by StatusBar.x, after the BigSurCenter helpers.
#include "../common/CCStyleNow.h"

static int gDMCCStyleChosen = kMSBDCCStyleNone;   // (the rule's style at the last look: the start, then each change of the stored style)
static int gDMCCStyleStored = -1;                 // (the stored style it was worked out from)
static uint64_t gDMCCStylePublished = 0;
// BigSurCenter's classes are loaded in this SpringBoard (its panel's controller, as the BigSurCenter helpers above find it).
static BOOL DMCCStyleBSCLoaded(void) { return objc_getClass("SCMainViewController") != Nil; }
// The style looked at again, and SpringBoard's word for Settings set (only when it changed).
static void DMCCStyleLook(NSString *why) {
    BOOL installed = NO; int verdict = 0;
    gDMCCStyleStored = MSBDCCStyleStoredFor(kCFPreferencesCurrentUser);
    int chosen = MSBDCCStyleNowFor(kCFPreferencesCurrentUser, NO, &installed, &verdict);
    BOOL loaded = DMCCStyleBSCLoaded();
    int inForce = MSBDCCStyleInForce(chosen, loaded);
    uint64_t state = MSBDCCStyleStateMake(inForce, loaded);
    BOOL changed = chosen != gDMCCStyleChosen || state != gDMCCStylePublished;
    gDMCCStyleChosen = chosen;
    if (state != gDMCCStylePublished) {
        static int token = 0;
        if (!token && notify_register_check(kMSBDCCStyleState, &token) != NOTIFY_STATUS_OK) token = 0;
        if (token && notify_set_state(token, state) == NOTIFY_STATUS_OK) gDMCCStylePublished = state;
    }
    if (changed) DMLog([NSString stringWithFormat:@"[ccstyle] %@: chosen %s, in force %s (stored %s; BigSurCenter installed %d, loaded %d; our Control Center's check %d)", why,
        MSBDCCStyleName(chosen), MSBDCCStyleName(inForce), MSBDCCStyleValue(gDMCCStyleStored) ?: "never set", installed, loaded, verdict]);
}
// The chosen style now: worked out again when the stored one changed since (one preference read), as our settings' notification may come to a
// caller before the look below.
static int DMCCStyleChosenNow(void) {
    if (!gDMCCStyleChosen || MSBDCCStyleStoredFor(kCFPreferencesCurrentUser) != gDMCCStyleStored) DMCCStyleLook(@"asked");
    return gDMCCStyleChosen;
}
__attribute__((unused)) static int DMCCStyleInForceNow(void) { return MSBDCCStyleInForce(DMCCStyleChosenNow(), DMCCStyleBSCLoaded()); }   // (our own Control Center, CCPanel.h)
// At the start: a switch for the root helper to make (BigSurCenter loaded though another style is chosen, or chosen and installed but not loaded).
static BOOL DMCCStyleSwitchDue(void) {
    if (MSBDCCStyleLoadsBigSurCenter(DMCCStyleChosenNow())) return !DMCCStyleBSCLoaded() && MSBDCCBigSurCenterInstalled(NO);
    return DMCCStyleBSCLoaded();
}
// The respring question's words for it, once the helper has made the switch (how: "Choicy" or "iCleaner Pro").
static NSString *DMCCStyleSwitchText(NSString *how) {
    int chosen = DMCCStyleChosenNow();
    if (MSBDCCStyleLoadsBigSurCenter(chosen)) return [NSString stringWithFormat:@"BigSurCenter is your Control Center Style, so it is now switched on in %@ and loads after a respring.", how];
    return [NSString stringWithFormat:@"Your Control Center Style is %s, so BigSurCenter is now switched off in %@ and stops loading after a respring.", MSBDCCStyleName(chosen), how];
}
// Our settings changed: looked at again when the stored style did (one preference read; a burst of changes -- a slider being dragged -- is one look,
// 0.3 s after its first). What else the rule reads changes only with a respring that makes it real.
static void DMCCStylePrefsChanged(CFNotificationCenterRef c, void *o, CFNotificationName n, const void *obj, CFDictionaryRef info) {
    static BOOL pending = NO;
    if (pending) return;
    pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        pending = NO;
        if (MSBDCCStyleStoredFor(kCFPreferencesCurrentUser) != gDMCCStyleStored) DMCCStyleLook(@"our settings changed");
    });
}
// %ctor, with either status bar style: followed from the start, and looked at again once SpringBoard is up (and by the tick, DMTickBody), so
// Settings never reads an earlier SpringBoard's word.
static void DMCCStyleInit(void) {
    DM_FEATURE_MARK("cc-style");
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, DMCCStylePrefsChanged, CFSTR("com.besiktasliseba.macstatusbar/prefsChanged"), NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    DMCCStyleLook(@"start");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCCStyleLook(@"SpringBoard up"); });
}
// ==== END SECTION: CCStyleSB.h ====
// ==== SECTION: BannerStyleSB.h ====
// BannerStyleSB.h -- Banner Style in SpringBoard (1.8.0 item 2; common/BannerStyle.h, BannerStyleNow.h): the style chosen and the style in force
// (Destra while it is loaded and was switched on in its own settings when it loaded -- it applies its switch at its load, its page offers the
// respring --, whatever is chosen), published for Settings (kMSBDBannerStyleState: the Notifications group's note, "Destra stays loaded until you
// respring" / "loads after a respring"), and at the start whether the root helper has a switch to make -- Destra loaded although another style is
// chosen, or chosen and installed but not loaded --: then the start's respring question waits for the helper's word and is asked only when the
// helper really changed what loads (DMCheckEngineWarnings, as for the engines and BigSurCenter). Our banners (StatusBar.x's Mac-style notification
// banners) show only while Mac is in force (DMBannersOn), and their hooks go in only while Destra is not the style: with Destra chosen nothing of
// ours touches a banner (a pick of Mac or iPadOS puts them in then, at once).
// A pick that changes what should load while SpringBoard runs asks the root helper at once, so the next respring (Destra's own Respring button too)
// comes up with only the chosen banners and no second question.
// Looked at at the start and at each change of our settings, never per banner. Destra's own settings decide nothing here since a never-set style
// is ours whatever Destra's switch says (KT 3 Nov): the style in force counts its switch as it was when Destra loaded. Included once by
// StatusBar.x, after CCStyleSB.h.
#include "../common/BannerStyleNow.h"

static void DMBannersInit(void);   // (StatusBar.x's Mac-style notification banners: their hooks)
static BOOL DMBannersOn(void);     // (... and whether they show now: the debug trigger bannerstyle_state)
static int gDMBannerChosen = kMSBDBannerNone;            // (the rule's style at the last look: the start, then each change)
static int gDMBannerInForce = kMSBDBannerNone;           // (... and the one in force then: DMBannersOn)
static int gDMBannerDestraOnAtLoad = -1;                 // (Destra's own switch as it was when Destra loaded -- read at the first look that found it loaded)
static int gDMBannerStored = -1, gDMBannerLegacy = -1;   // (the stored style and the old Mac-Style Banners switch it was worked out from)
static uint64_t gDMBannerPublished = 0;
static BOOL gDMBannerHooksAllowed = NO;                  // (DMBannerStyleInit: our banners may be hooked in this SpringBoard -- debug: /tmp/msb-ctorskip "banners")
// Destra's library is loaded in this SpringBoard (a library never unloads: once seen, it stays so).
static BOOL DMBannerDestraLoaded(void) {
    static BOOL seen = NO;
    if (!seen) seen = MSBDTweakPresent("MacOSNotifications", YES);
    return seen;
}
// The style looked at again, SpringBoard's word for Settings set (only when it changed), and our banners hooked once Destra is not the style.
static void DMBannerStyleLook(NSString *why) {
    BOOL installed = NO, ownOn = NO;
    gDMBannerStored = MSBDBannerStyleStoredFor(kCFPreferencesCurrentUser);
    gDMBannerLegacy = MSBDBannerLegacyFor(kCFPreferencesCurrentUser);
    int chosen = MSBDBannerStyleNowFor(kCFPreferencesCurrentUser, NO, &installed, &ownOn);
    BOOL loaded = DMBannerDestraLoaded();
    if (loaded && gDMBannerDestraOnAtLoad < 0) gDMBannerDestraOnAtLoad = ownOn;
    int inForce = MSBDBannerInForce(chosen, loaded, loaded && gDMBannerDestraOnAtLoad == 1);
    uint64_t state = MSBDBannerStateMake(inForce, loaded);
    BOOL changed = chosen != gDMBannerChosen || state != gDMBannerPublished;
    if (gDMBannerChosen != kMSBDBannerNone && installed && MSBDBannerLoadsDestra(chosen) != MSBDBannerLoadsDestra(gDMBannerChosen))
        notify_post("com.besiktasliseba.msb.engines.apply");   // (Destra to load or not from the next start: the helper, now -- sshtoggled ApplyEngines)
    gDMBannerChosen = chosen; gDMBannerInForce = inForce;
    if (state != gDMBannerPublished) {
        static int token = 0;
        if (!token && notify_register_check(kMSBDBannerStyleState, &token) != NOTIFY_STATUS_OK) token = 0;
        if (token && notify_set_state(token, state) == NOTIFY_STATUS_OK) gDMBannerPublished = state;
    }
    if (gDMBannerHooksAllowed && !MSBDBannerLoadsDestra(chosen)) DMBannersInit();   // (once; Mac and iPadOS switch while running: DMBannersOn)
    if (changed) DMLog([NSString stringWithFormat:@"[bannerstyle] %@: chosen %s, in force %s (stored %s, old switch %s; Destra installed %d, its own switch %d, loaded %d)", why,
        MSBDBannerStyleName(chosen), MSBDBannerStyleName(inForce), MSBDBannerStyleValue(gDMBannerStored) ?: "never set",
        gDMBannerLegacy == kMSBDBannerNone ? "never set" : gDMBannerLegacy == kMSBDBannerMac ? "on" : "off", installed, ownOn, loaded]);
}
// The chosen style now, and the one in force (worked out at the start and at each change of our settings or Destra's: DMBannersOn asks for every
// banner).
static int DMBannerStyleChosenNow(void) {
    if (!gDMBannerChosen) DMBannerStyleLook(@"asked");
    return gDMBannerChosen;
}
static int DMBannerStyleInForceNow(void) {
    if (!gDMBannerChosen) DMBannerStyleLook(@"asked");
    return gDMBannerInForce;
}
// At the start: a switch for the root helper to make (Destra loaded though another style is chosen, or chosen and installed but not loaded).
static BOOL DMBannerStyleSwitchDue(void) {
    if (MSBDBannerLoadsDestra(DMBannerStyleChosenNow())) return !DMBannerDestraLoaded() && MSBDDestraInstalled(NO);
    return DMBannerDestraLoaded();
}
// The respring question's words for it, once the helper has made the switch (how: "Choicy" or "iCleaner Pro").
static NSString *DMBannerStyleSwitchText(NSString *how) {
    int chosen = DMBannerStyleChosenNow();
    if (MSBDBannerLoadsDestra(chosen)) return [NSString stringWithFormat:@"Destra is your Banner Style, so it is now switched on in %@ and loads after a respring.", how];
    return [NSString stringWithFormat:@"Your Banner Style is %s, so Destra is now switched off in %@ and stops loading after a respring.", MSBDBannerStyleName(chosen), how];
}
// Our settings changed: looked at again when the stored style or the old switch did (a burst of changes -- a slider being dragged -- is one look,
// 0.3 s after its first).
static void DMBannerStyleChanged(void) {
    static BOOL pending = NO;
    if (pending) return;
    pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        pending = NO;
        if (MSBDBannerStyleStoredFor(kCFPreferencesCurrentUser) != gDMBannerStored || MSBDBannerLegacyFor(kCFPreferencesCurrentUser) != gDMBannerLegacy)
            DMBannerStyleLook(@"our settings changed");
    });
}
static void DMBannerStylePrefsChanged(CFNotificationCenterRef c, void *o, CFNotificationName n, const void *obj, CFDictionaryRef info) { DMBannerStyleChanged(); }
// %ctor, with either status bar style (StockBar.h too): followed from the start, and looked at again once SpringBoard is up (and by the tick,
// DMTickBody), so Settings never reads an earlier SpringBoard's word. hooks: our banners may go in (not skipped by the debug bisect).
static void DMBannerStyleInit(BOOL hooks) {
    static BOOL done; if (done) return; done = YES;
    DM_FEATURE_MARK("banner-style");
    gDMBannerHooksAllowed = hooks;
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, DMBannerStylePrefsChanged, CFSTR("com.besiktasliseba.macstatusbar/prefsChanged"), NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    DMBannerStyleLook(@"start");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMBannerStyleLook(@"SpringBoard up"); });
}
// ==== END SECTION: BannerStyleSB.h ====
// ---- Control Center resource tile ------------------------------------------------------------------------------------------------------
// MemoryMagic's module prints two 15 pt lines ("Free RAM: 12480 MB", "Used RAM: 3223 MB") that are far wider than BigSurCenter's 75 pt tile and get
// cut off there. Its two labels are hidden and this tile is drawn in their place, in BigSurCenter's tile or iPadOS's own (DMEnclosingTile): the
// available RAM (our own number, below) and the CPU load.
#include "../common/SystemStats.h"   // (the numbers, the same as RAM & CPU's -- our own Control Center module, ccmodule/)
#include "../common/CCModuleList.h"   // (MSBDCCInPlaceOf: RAM & CPU in Memory Magic's place, the tile's tap -- DMOfferRAMCPU below)
static double DMCPULoad(void) {   // 0...1 since the previous call, or -1 when there is no earlier sample to compare with
    static MSBDCPUTicks last; static BOOL have = NO; static CFTimeInterval lastTime = 0;
    MSBDCPUTicks now;
    if (!MSBDCPUTicksNow(&now)) return -1.0;
    CFTimeInterval t = CACurrentMediaTime();
    double load = have && t - lastTime < 4.0 ? MSBDCPULoadBetween(last, now, NULL, NULL) : -1.0;   // (an old sample would be an average over a long gap)
    last = now; have = YES; lastTime = t;
    return load;
}
// Available RAM in MB (common/SystemStats.h: the free pages + Cached Files, Activity Monitor's definition, as RAM & CPU's tile), 0 if
// unknown.
static double DMAvailableRAM(void) {
    MSBDMemory m;
    return MSBDMemoryNow(&m) ? (double)(m.available >> 20) : 0.0;
}
// Where a tile lays its lines out. Pressed and held, a Control Center module is "expanded": iPadOS moves its container to the press point at the
// module's preferred expanded size, which MemoryMagic leaves at 0 x 0 (read on 17.5.1 without BigSurCenter: CCUIContentModuleContentContainerView
// {{804, 494}, {0, 0}}). Laid out in that, the lines came out 20 points wide ("RAM...", "1..."). MemoryMagic's own text floats there, centred on
// the press point; ours does the same, at the size the tile last had (else the 2 x 1 tile of iPadOS's own Control Center, 153 x 69 on the 17.5).
// A real tile is never that small (BigSurCenter's is 75 points), so a real one is laid out exactly as before.
static CGRect DMTileContentBox(CGRect bounds, CGSize *last) {
    if (bounds.size.width >= 40.0 && bounds.size.height >= 30.0) { *last = bounds.size; return bounds; }
    CGSize s = last->width > 0.0 ? *last : CGSizeMake(153.0, 69.0);
    return CGRectMake(CGRectGetMidX(bounds) - s.width / 2.0, CGRectGetMidY(bounds) - s.height / 2.0, s.width, s.height);
}
// A tap on this tile did nothing (KT, the M1, 1.6.1): the tile is Memory Magic's module, which has no action of its own (BigSurCenter opens a module
// only on a press and hold, and so does iPadOS's own Control Center for a module like this one), yet since 1.6.0 it looks exactly like RAM & CPU's
// tile, whose tap opens its panel. RAM & CPU, our own module, is what this tile stood in for before 1.6.0, so a tap here offers it in Memory Magic's
// place: Control Center closes (our alerts never come over it), and "Use RAM & CPU" puts RAM & CPU where Memory Magic was in the user's list of
// controls (MSBDCCInPlaceOf), the list Settings > Control Center edits (CCSupport keeps it in its own file), as that page would. Memory Magic stays
// installed. iPadOS's own Control Center shows the change at once; BigSurCenter reads the list only when SpringBoard starts, so there SpringBoard
// restarts (our Respring, with its VPN check). Offered only where that list can be changed this way (15-17) and RAM & CPU loads.
static id DMCCSettingsProvider(void) {   // (CCSModuleSettingsProvider: its three methods checked by their types, as on 15.6.1; nil where not)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18) return nil;   // (18 keeps its controls another way)
    Class c = objc_getClass("CCSModuleSettingsProvider");
    Method sm = c ? class_getClassMethod(c, NSSelectorFromString(@"sharedProvider")) : NULL;
    Method gm = c ? class_getInstanceMethod(c, NSSelectorFromString(@"orderedUserEnabledModuleIdentifiers")) : NULL;
    Method tm = c ? class_getInstanceMethod(c, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:")) : NULL;
    if (!sm || !gm || !tm || strcmp(method_getTypeEncoding(sm) ?: "", "@16@0:8") || strcmp(method_getTypeEncoding(gm) ?: "", "@16@0:8")
        || strcmp(method_getTypeEncoding(tm) ?: "", "v24@0:8@16")) return nil;
    return ((id (*)(id, SEL))objc_msgSend)((id)c, method_getName(sm));
}
// The user's list with RAM & CPU in Memory Magic's place; nil when there is nothing to offer: no such list, no Memory Magic in it, or RAM & CPU
// would not load (not there, or the crash guard's step 1b has it off).
static NSArray *DMRAMCPUInPlaceList(id provider) {
    if (!provider || MSBDCCModuleSkipped() || access([kMSBDCCModuleDir stringByAppendingPathComponent:@"MacRAMCPU.bundle/Info.plist"].fileSystemRepresentation, F_OK) != 0) return nil;
    return MSBDCCInPlaceOf(((id (*)(id, SEL))objc_msgSend)(provider, NSSelectorFromString(@"orderedUserEnabledModuleIdentifiers")), kMSBDMemoryMagicID);
}
static void DMRespringOnceSaved(NSURL *file, int tries) {   // (BigSurCenter: the list on disk first -- the provider saves it on a queue of its own)
    NSDictionary *d = file ? [NSDictionary dictionaryWithContentsOfURL:file] : nil;
    BOOL saved = [d[@"module-identifiers"] isKindOfClass:[NSArray class]] && [d[@"module-identifiers"] containsObject:kMSBDCCModuleID];
    if (!saved && tries < 20) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRespringOnceSaved(file, tries + 1); }); return; }
    DMLog([NSString stringWithFormat:@"[ramcpu-offer] %@ (%@): respring for BigSurCenter", saved ? @"saved" : @"not seen in the file after 2 s", file.path ?: @"no file"]);
    DMRespringChecked();
}
static void DMUseRAMCPUInPlace(void) {
    id provider = DMCCSettingsProvider();
    NSArray *list = DMRAMCPUInPlaceList(provider);
    if (!list) { DMLog(@"[ramcpu-offer] nothing to change any more"); return; }
    ((void (*)(id, SEL, id))objc_msgSend)(provider, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:"), list);
    DMLog([NSString stringWithFormat:@"[ramcpu-offer] RAM & CPU put in Memory Magic's place (%lu controls)", (unsigned long)list.count]);
    if (!objc_getClass("SCContentViewController")) return;   // (iPadOS's own Control Center: shown at once)
    Class pc = objc_getClass("CCSModuleSettingsProvider");
    Method fm = class_getClassMethod(pc, NSSelectorFromString(@"_configurationFileURL"));   // (CCSupport's own file, where it is installed)
    id file = fm && !strcmp(method_getTypeEncoding(fm) ?: "", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)((id)pc, method_getName(fm)) : nil;
    DMRespringOnceSaved([file isKindOfClass:[NSURL class]] ? file : nil, 0);
}
// Asked once (KT, 1.7.0): "Not Now" is kept in our preferences -- an update or a reinstall keeps them (the package's removal leaves them) -- and a tap
// on the tile then offers nothing again, as Memory Magic's own tile does nothing. (Use RAM & CPU leaves no Memory Magic tile to tap.)
static BOOL DMRAMCPUOfferDeclined(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("ramcpuOfferDeclined"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL declined = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return declined;
}
static UIWindow *gRAMCPUOfferWindow;
static void DMShowRAMCPUOffer(int tries) {
    if (gRAMCPUOfferWindow) return;
    if (DMControlCenterActive() || MSBDAlertBusy(nil)) {   // (Control Center still closing, or another alert of ours is up)
        if (tries < 20) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMShowRAMCPUOffer(tries + 1); });
        return;
    }
    if (MSBDAlertLockedOrCovered()) return;
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
    gRAMCPUOfferWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Use RAM & CPU Here?"
        message:[NSString stringWithFormat:@"This tile is Memory Magic's, with MacStatusBar&Dock's numbers drawn on it, so a tap can't open details. RAM & CPU, MacStatusBar&Dock's own control, shows the same numbers in the same place, and a tap opens its details. Memory Magic stays installed.%@",
            objc_getClass("SCContentViewController") ? @" SpringBoard restarts to show it." : @""]
        preferredStyle:UIAlertControllerStyleAlert];
    void (^close)(NSString *) = ^(NSString *how) {
        if (!gRAMCPUOfferWindow) return;
        gRAMCPUOfferWindow.hidden = YES; gRAMCPUOfferWindow = nil;
        DMLog([NSString stringWithFormat:@"[ramcpu-offer] closed: %@", how]);
    };
    [a addAction:[UIAlertAction actionWithTitle:@"Not Now" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        CFPreferencesSetValue(CFSTR("ramcpuOfferDeclined"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        close(@"Not Now (kept: not asked again)");
    }]];
    UIAlertAction *use = [UIAlertAction actionWithTitle:@"Use RAM & CPU" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { close(@"Use RAM & CPU"); DMUseRAMCPUInPlace(); }];
    [a addAction:use];
    a.preferredAction = use;
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ gRAMCPUOfferWindow = nil; DMLog(@"[ramcpu-offer] put away: locked"); });
    DMLog(@"[ramcpu-offer] shown");
}
static void DMOfferRAMCPU(void) {   // (a tap on the tile drawn over Memory Magic's)
    if (gRAMCPUOfferWindow || DMGARefuses(@"RAM & CPU in Memory Magic's place")) return;
    if (DMRAMCPUOfferDeclined()) { DMLog(@"[ramcpu-offer] tap: not asked again (Not Now before)"); return; }
    BOOL fake = NO;
#if DEBUG
    fake = DMTestFlag("/tmp/msb-ccoffer-fake");   // (tests without Memory Magic: the offer shows as for its tile; Use RAM & CPU then finds nothing to change)
#endif
    if (!fake && !DMRAMCPUInPlaceList(DMCCSettingsProvider())) { DMLog(@"[ramcpu-offer] tap: nothing to offer (no list to change, no Memory Magic in it, or RAM & CPU would not load)"); return; }
    DM_FEATURE_MARK("cc-memorymagic-offer");
    id cc = DMControlCenterController();
    SEL dismiss = NSSelectorFromString(@"dismissAnimated:");
    if ([cc respondsToSelector:dismiss]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, dismiss, YES);
    DMLog(@"[ramcpu-offer] tap on Memory Magic's tile: Control Center closes, then the offer");
    DMShowRAMCPUOffer(0);
}
// ---- RAM & CPU in Control Center by itself, where there is room (1.7.7 item 8; the rules and the marker: common/CCAutoAdd.h) ---------------------
// Looked at once per version, the first time Control Center opens and closes after SpringBoard starts with a version that has not looked yet (a
// new install, the first start after an update): measured while it shows, laid out (its objects are not asked before SpringBoard makes them),
// decided once it has closed. Added as Settings > Control Center's + adds a control: through Control Center's settings provider, at the end of the
// user's list -- Control Center saves it in its own file (Apple's, or CCSupport's) and lays it out itself. 15-17 (DMCCSettingsProvider); 18 only
// marks a tile that is there already (DMCCAutoAdd18Look).
#include "../common/CCAutoAdd.h"
static int gCCAutoAdd;         // 0: nothing more this run; 1: looked at when Control Center closes; 2: added, the provider's list not saying so yet
static BOOL gCCAutoAddDidAdd;  // (RAM & CPU added in the current close: survives a synchronous DMCCAutoAddConfirm clearing gCCAutoAdd to 0)
static int gCCAutoAddCalc;     // (1.9.0, 274: the same for the Calculator control, after RAM & CPU's look)
static int gCCAutoAddUntold;   // (closes whose measures could not be told this run: after 3, not again until the next start)
static id DMCCAutoAddPref(NSString *key) {
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)key, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return v ? CFBridgingRelease(v) : nil;
}
static void DMCCAutoAddMark(NSString *key, NSString *value) {   // (nil: taken away -- tests only)
    CFPreferencesSetValue((__bridge CFStringRef)key, (__bridge CFStringRef)value, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// A method of that exact type (an object's, or a class's own for a class), an object ivar of that exact type: Control Center's private objects are
// only asked what they answer as on 15.6.1, 16.7.7 and 17.5.1; anything else: not told.
static BOOL DMCCTypes(id target, NSString *sel, const char *types) {
    Method m = !target ? NULL : object_isClass(target) ? class_getClassMethod((Class)target, NSSelectorFromString(sel)) : class_getInstanceMethod(object_getClass(target), NSSelectorFromString(sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && !strcmp(t, types);
}
static id DMCCGet(id target, NSString *sel) { return DMCCTypes(target, sel, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(target, NSSelectorFromString(sel)) : nil; }
static id DMCCIvarOf(id obj, const char *name, const char *type) {
    Ivar iv = obj ? class_getInstanceVariable(object_getClass(obj), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return t && !strcmp(t, type) ? object_getIvar(obj, iv) : nil;
}
typedef struct { unsigned long long w, h; } DMCCLayoutSize;           // (CCUILayoutSize: columns, rows)
typedef struct { unsigned long long x, y, w, h; } DMCCLayoutRect;     // (CCUILayoutRect: its point, its size)
#define kDMCCLayoutSizeType "{CCUILayoutSize=QQ}"
#define kDMCCLayoutRectType "{CCUILayoutRect={CCUILayoutPoint=QQ}{CCUILayoutSize=QQ}}"
// Apple's Control Center (15-17): with RAM & CPU (2 x 1, as the module says, ccmodule/) at the end of Control Center's order -- where its own sort
// puts the end of the user's list --, packed by a position provider of Control Center's own class with the very packing rules of each orientation's
// provider; every control's place and size compared, the rows counted; then what one more row adds (the grid's own frame for the next row) and the
// overlay's content, insets and height. Only while Apple's grid is what shows (not hidden by BigSurCenter or another Control Center).
// (1.9.0, 274: for any of our controls -- `mid` at its size `w` x `h`: RAM & CPU 2 x 1, the Calculator 1 x 1)
static BOOL DMCCMeasureAppleFor(MSBDCCAppleGrid *g, NSString *mid, unsigned long long w, unsigned long long h, NSString **why) {
#define DMCC_UNTOLD(...) do { if (why) *why = [NSString stringWithFormat:__VA_ARGS__]; return NO; } while (0)
    memset(g, 0, sizeof *g);
    if (DMCCPanelOn()) DMCC_UNTOLD(@"our own Control Center shows: Apple's grid under it is empty");   // (the panel is measured instead: DMCCAutoAddMeasureNow)
    Class ppc = objc_getClass("CCUIControlCenterPositionProvider");
    id overlay = DMCCGet(DMControlCenterController(), @"viewController"), cvc = ppc ? DMCCGet(overlay, @"moduleCollectionViewController") : nil;   // (the overlay's own grid)
    if (![cvc isKindOfClass:[UIViewController class]] || ![(UIViewController *)cvc isViewLoaded]) DMCC_UNTOLD(@"no grid of Control Center's made");
    UIView *lv = DMCCGet(cvc, @"moduleCollectionView");
    if (![lv isKindOfClass:[UIView class]] || !lv.window) DMCC_UNTOLD(@"its grid view is not in a window");
    for (UIView *v = lv; v && ![v isKindOfClass:[UIWindow class]]; v = v.superview) if (v.hidden) DMCC_UNTOLD(@"Apple's grid is hidden (%@): another Control Center shows", NSStringFromClass([v class]));
    id pp = DMCCIvarOf(cvc, "_portraitPositionProvider", "@\"CCUIControlCenterPositionProvider\""), lp = DMCCIvarOf(cvc, "_landscapePositionProvider", "@\"CCUIControlCenterPositionProvider\"");
    id settings = DMCCIvarOf(cvc, "_settingsManager", "@\"CCUIModuleSettingsManager\"");
    NSDictionary *placed = DMCCIvarOf(pp, "_rectByIdentifier", "@\"NSDictionary\"");
    SEL rectSel = NSSelectorFromString(@"layoutRectForIdentifier:"), sizeSel = NSSelectorFromString(@"layoutSize"), sortSel = NSSelectorFromString(@"sortModuleIdentifiers:forInterfaceOrientation:");
    SEL valueSel = NSSelectorFromString(@"ccui_valueWithLayoutSize:"), frameSel = NSSelectorFromString(@"frameForLayoutRect:");
    if (!pp || !lp || !settings || ![placed isKindOfClass:[NSDictionary class]] || !placed.count
        || !DMCCTypes(pp, @"layoutRectForIdentifier:", kDMCCLayoutRectType "24@0:8@16") || !DMCCTypes(pp, @"layoutSize", kDMCCLayoutSizeType "16@0:8")
        || !DMCCTypes(pp, @"regenerateRectsWithOrderedIdentifiers:orderedSizes:", "v32@0:8@16@24") || !DMCCTypes(settings, @"sortModuleIdentifiers:forInterfaceOrientation:", "@32@0:8@16q24")
        || !DMCCTypes([NSValue class], @"ccui_valueWithLayoutSize:", "@32@0:8" kDMCCLayoutSizeType "16") || !DMCCTypes(lv, @"frameForLayoutRect:", "{CGRect={CGPoint=dd}{CGSize=dd}}48@0:8" kDMCCLayoutRectType "16")
        || !class_getInstanceMethod(ppc, NSSelectorFromString(@"initWithPackingRules:")) || strcmp(method_getTypeEncoding(class_getInstanceMethod(ppc, NSSelectorFromString(@"initWithPackingRules:"))) ?: "", "@24@0:8@16"))
        DMCC_UNTOLD(@"Control Center's packing is not as on 15.6.1-17.5.1");
    NSArray *ordered = ((id (*)(id, SEL, id, long long))objc_msgSend)(settings, sortSel, placed.allKeys, 1);
    if (![ordered isKindOfClass:[NSArray class]] || ordered.count != placed.count || [ordered containsObject:mid]) DMCC_UNTOLD(@"its order of the controls is not told");
    DMCCLayoutRect (*rectOf)(id, SEL, id) = (DMCCLayoutRect (*)(id, SEL, id))objc_msgSend;
    DMCCLayoutSize (*sizeOf)(id, SEL) = (DMCCLayoutSize (*)(id, SEL))objc_msgSend;
    id (*value)(id, SEL, DMCCLayoutSize) = (id (*)(id, SEL, DMCCLayoutSize))objc_msgSend;
    g->othersStay = YES;
    for (id provider in @[pp, lp]) {
        NSArray *rules = DMCCIvarOf(provider, "_packingRules", "@\"NSArray\"");
        if (![rules isKindOfClass:[NSArray class]] || !rules.count) DMCC_UNTOLD(@"no packing rules");
        NSMutableArray *sizes = [NSMutableArray arrayWithCapacity:ordered.count + 1];
        for (NSString *mid in ordered) { DMCCLayoutRect r = rectOf(provider, rectSel, mid); [sizes addObject:value([NSValue class], valueSel, (DMCCLayoutSize){r.w, r.h})]; }
        [sizes addObject:value([NSValue class], valueSel, (DMCCLayoutSize){w, h})];
        id sim = ((id (*)(id, SEL, id))objc_msgSend)([ppc alloc], NSSelectorFromString(@"initWithPackingRules:"), rules);
        if (!sim) DMCC_UNTOLD(@"no position provider made");
        ((void (*)(id, SEL, id, id))objc_msgSend)(sim, NSSelectorFromString(@"regenerateRectsWithOrderedIdentifiers:orderedSizes:"), [ordered arrayByAddingObject:mid], sizes);
        for (NSString *mid in ordered) { DMCCLayoutRect a = rectOf(provider, rectSel, mid), b = rectOf(sim, rectSel, mid); if (memcmp(&a, &b, sizeof a)) g->othersStay = NO; }
        DMCCLayoutRect ours = rectOf(sim, rectSel, mid);
        DMCCLayoutSize now = sizeOf(provider, sizeSel), with = sizeOf(sim, sizeSel);
        if (ours.w != w || ours.h != h || with.w != now.w) g->othersStay = NO;   // (ours not placed at its size, or the grid grew sideways)
        g->rowsNow = MAX(g->rowsNow, now.h); g->rowsWith = MAX(g->rowsWith, with.h);
    }
    if (!g->rowsNow) DMCC_UNTOLD(@"an empty grid");
    CGRect (*frameOf)(id, SEL, DMCCLayoutRect) = (CGRect (*)(id, SEL, DMCCLayoutRect))objc_msgSend;
    g->rowPitch = CGRectGetMaxY(frameOf(lv, frameSel, (DMCCLayoutRect){0, g->rowsNow, 1, 1})) - CGRectGetMaxY(frameOf(lv, frameSel, (DMCCLayoutRect){0, g->rowsNow - 1, 1, 1}));
    // the overlay: Control Center scrolls when its content and insets are taller than it (-_scrollViewIsScrollable, 15.6.1); on iPad its insets are its
    // header in both orientations (-[CCUIOverlayStatusBarPresentationProvider _edgeInsetsForContentSize:...]) and it fills the screen
    UIScrollView *sv = DMCCGet(overlay, @"overlayScrollView");
    if (![sv isKindOfClass:[UIScrollView class]] || !sv.window) DMCC_UNTOLD(@"Control Center's overlay not found");
    CGSize screen = sv.window.screen.bounds.size;
    if (fabs(sv.bounds.size.width - screen.width) > 1.0 || fabs(sv.bounds.size.height - screen.height) > 1.0) DMCC_UNTOLD(@"its overlay is %.0f x %.0f, not the screen's size", sv.bounds.size.width, sv.bounds.size.height);
    g->contentNow = sv.contentSize.height; g->insets = sv.contentInset.top + sv.contentInset.bottom;
    g->heights[0] = MAX(screen.width, screen.height); g->heights[1] = MIN(screen.width, screen.height);
    return YES;
}
static BOOL DMCCMeasureApple(MSBDCCAppleGrid *g, NSString **why) { return DMCCMeasureAppleFor(g, kMSBDCCModuleID, 2, 1, why); }   // (RAM & CPU, 2 x 1)
// BigSurCenter (15/16): its grid of square tiles in its panel (SCMainViewController > SCContentViewController > SCTogglesCollectionViewController),
// as laid out: the tiles, how many to a row, one row more, what the grid needs of the panel (BigSurCenter's own sum: the grid's top + its content +
// 20, the top without our Control Center Size's scale, as BSCHeightFix takes it) and the height the panel can grow to (BigSurCenter's limit, or
// BSCHeightFix's while the panel is scaled).
static BOOL DMCCMeasureBSC(MSBDCCBSCGrid *g, NSString **why) {
    memset(g, 0, sizeof *g);
    Class mc = objc_getClass("SCMainViewController");
    id content = DMCCGet(DMCCGet(mc, @"sharedController"), @"contentViewController");
    UICollectionView *grid = DMCCGet(DMCCGet(content, @"togglesCollectionViewController"), @"collectionView");
    UIView *panel = [content isKindOfClass:[UIViewController class]] && [(UIViewController *)content isViewLoaded] ? ((UIViewController *)content).view : nil;
    if (!mc) DMCC_UNTOLD(@"no BigSurCenter");
    if (![grid isKindOfClass:[UICollectionView class]] || !panel || !grid.window || grid.bounds.size.width < 1.0 || grid.numberOfSections < 1) DMCC_UNTOLD(@"BigSurCenter's grid is not laid out");
    for (UIView *v = grid; v && ![v isKindOfClass:[UIWindow class]]; v = v.superview) if (v.hidden) DMCC_UNTOLD(@"BigSurCenter's panel is hidden (%@)", NSStringFromClass([v class]));
    UICollectionViewLayout *layout = grid.collectionViewLayout;
    NSInteger n = [grid numberOfItemsInSection:0];
    if (n < 1) DMCC_UNTOLD(@"BigSurCenter's grid is empty");
    CGRect first = [layout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]].frame;
    NSInteger columns = 0;
    while (columns < n && fabs([layout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:columns inSection:0]].frame.origin.y - first.origin.y) < 0.5) columns++;
    double pitch = columns < n ? [layout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:columns inSection:0]].frame.origin.y - first.origin.y
                 : [layout isKindOfClass:[UICollectionViewFlowLayout class]] ? first.size.height + ((UICollectionViewFlowLayout *)layout).minimumLineSpacing : 0.0;
    double top = 0.0;   // (frames ignore transforms: added up, as BSCHeightFix does)
    for (UIView *v = grid; v && v != panel; v = v.superview) { top += v.frame.origin.y; if (v.superview && v.superview != panel) top -= v.superview.bounds.origin.y; }
    CGRect screen = [UIScreen mainScreen].bounds;
    BOOL scaled = gCCScale < 0.999 && !CATransform3DIsIdentity(panel.layer.sublayerTransform);
    g->tiles = (unsigned long)n; g->columns = (unsigned long)columns; g->rowPitch = pitch;
    g->needNow = top + layout.collectionViewContentSize.height + 20.0;
    g->cap = scaled ? (MIN(screen.size.width, screen.size.height) - 40.0 - DMCCPanelShift()) / gCCScale : MIN(screen.size.width, screen.size.height) - 40.0;
    return YES;
}
// Memory Magic's tile shows RAM & CPU's numbers: its module loads (CCSupport's folder) and this part draws over it whenever it shows, in either
// status bar style (DMUpdateStatsTiles).
static BOOL DMCCMemoryMagicTileOurs(void) { return access(kMSBDCCAutoAddMemoryMagicBundle, F_OK) == 0; }
static BOOL DMCCRAMCPULoads(void) {   // (in Control Center's repository now: MacCCGrabber says so)
    BOOL (*registered)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, kMSBDCCRAMCPURegisteredFn);
    return registered && registered() && !MSBDCCModuleSkipped();
}
static void DMCCAutoAddConfirm(int tries) {   // (the provider saves on a queue of its own: marked once its list has RAM & CPU)
    NSArray *now = DMCCGet(DMCCSettingsProvider(), @"orderedUserEnabledModuleIdentifiers");
    if ([now isKindOfClass:[NSArray class]] && [now containsObject:kMSBDCCModuleID]) {
        DMCCAutoAddMark(kMSBDCCAutoAddDone, @"added"); gCCAutoAdd = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] in the list at %lu of %lu: marked added (never again on this iPad)", (unsigned long)[now indexOfObject:kMSBDCCModuleID] + 1, (unsigned long)now.count]);
        return;
    }
    if (tries < 16) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCCAutoAddConfirm(tries + 1); }); return; }
    gCCAutoAdd = 0;
    DMLog(@"[ccautoadd] not in the provider's list 4 s later: not marked (the next start looks again)");
}
// The room, measured while Control Center shows (BigSurCenter hides its panel once it has closed, and only what shows tells): 1.5 s after it starts
// to present, when it is laid out (BigSurCenter's height pass ends ~0.7 s in), if it is still up. Kept for the close that follows.
static BOOL gCCAutoAddMeasured, gCCAutoAddTold, gCCAutoAddRoom, gCCAutoAddBSC;
static NSString *gCCAutoAddWhy, *gCCAutoAddKind;
static NSArray *gCCAutoAddStartList;   // (the user's list as SpringBoard started: BigSurCenter lays out that one until the next start)
static void DMCCAutoAddMeasureNow(NSString *when) {
    MSBDCCAppleGrid ag; MSBDCCBSCGrid bg; NSString *why = nil, *untold = nil;
    if (DMCCPanelOn()) {   // (our own Control Center shows -- never next to BigSurCenter --: its panel, by its rules; Apple's grid under it is empty)
        BOOL room = NO, told = DMCCPanelRoomForModule(kMSBDCCModuleID, 2, 1, &room, &why);
#if DEBUG
        if (told && room && DMTestFlag("/tmp/msb-ccadd-noroom")) { room = NO; why = [why stringByAppendingString:@" -- no room by the debug flag /tmp/msb-ccadd-noroom"]; }   // (tests)
#endif
        DMLog([NSString stringWithFormat:@"[ccautoadd] %@: our Control Center: %@%@", when, told ? @"" : @"room not told: ", why]);
        gCCAutoAddMeasured = YES; gCCAutoAddTold = told; gCCAutoAddRoom = told && room; gCCAutoAddBSC = NO; gCCAutoAddWhy = why; gCCAutoAddKind = @"our Control Center";
        return;
    }
    BOOL told = DMCCMeasureBSC(&bg, &why), room = NO, bsc = told;   // (BigSurCenter first: where its panel is laid out and showing, it is what Control Center shows)
    NSString *kind = @"BigSurCenter's grid";
    if (told) {
        room = MSBDCCBSCGridRoom(bg, &why);
        DMLog([NSString stringWithFormat:@"[ccautoadd] %@: BigSurCenter's grid: %lu tiles, %lu to a row, needs %.1f, row %.1f, grows to %.1f", when, bg.tiles, bg.columns, bg.needNow, bg.rowPitch, bg.cap]);
    } else {
        untold = why;
        if ((told = DMCCMeasureApple(&ag, &why))) {
            kind = @"Control Center's grid"; room = MSBDCCAppleGridRoom(ag, &why);
            DMLog([NSString stringWithFormat:@"[ccautoadd] %@: Control Center's grid: rows %llu, with ours %llu, others stay %d, content %.1f, row %.1f, insets %.1f, heights %.0f / %.0f",
                when, ag.rowsNow, ag.rowsWith, ag.othersStay, ag.contentNow, ag.rowPitch, ag.insets, ag.heights[0], ag.heights[1]]);
        } else { why = [NSString stringWithFormat:@"%@; %@", untold, why]; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: room not told: %@", when, why]); }
    }
#if DEBUG
    if (told && room && DMTestFlag("/tmp/msb-ccadd-noroom")) { room = NO; why = [why stringByAppendingString:@" -- no room by the debug flag /tmp/msb-ccadd-noroom"]; }   // (tests)
#endif
    gCCAutoAddMeasured = YES; gCCAutoAddTold = told; gCCAutoAddRoom = room; gCCAutoAddBSC = bsc; gCCAutoAddWhy = why; gCCAutoAddKind = kind;
}
// The look itself, when Control Center has closed: is it due (not done, no "no room" for this version), what do the user's lists say, does RAM & CPU
// load, and was there room while it showed.
static void DMCCAutoAddDecide(NSString *when) {
    gCCAutoAddDidAdd = NO;
    if (gCCAutoAdd != 1) return;
    id provider = DMCCSettingsProvider();
    if (!provider) { gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: no list of controls as on 15-17: nothing", when]); return; }
    NSString *version = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);
    if (!version.length) { DMLog([NSString stringWithFormat:@"[ccautoadd] %@: the package's version not read yet: at the next close", when]); return; }
    if (!MSBDCCAutoAddDue(DMCCAutoAddPref(kMSBDCCAutoAddDone), DMCCAutoAddPref(kMSBDCCAutoAddNoRoom), version)) { gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: not due (done, or no room for %@)", when, version]); return; }
    NSArray *enabled = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers"), *disabled = DMCCGet(provider, @"userDisabledModuleIdentifiers");
    if (![enabled isKindOfClass:[NSArray class]] || ![disabled isKindOfClass:[NSArray class]]) { gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: the lists are not told: nothing", when]); return; }
    MSBDCCListState state = MSBDCCAutoAddListState(enabled, disabled, DMCCMemoryMagicTileOurs());
    if (state != kMSBDCCListAbsent) {
        DMCCAutoAddMark(kMSBDCCAutoAddDone, MSBDCCAutoAddDoneReason(state)); gCCAutoAdd = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] %@: %@: marked done, never added", when, state == kMSBDCCListThere ? @"RAM & CPU is in Control Center already"
            : state == kMSBDCCListRemoved ? @"RAM & CPU was taken out before (a disabled control)" : @"Memory Magic's tile is there with RAM & CPU's numbers drawn over it"]);
        return;
    }
    if (!DMCCRAMCPULoads()) { gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: RAM & CPU is not in Control Center's repository this run: not added (the next start looks again)", when]); return; }
    BOOL measured = gCCAutoAddMeasured, told = measured && gCCAutoAddTold;
    NSString *why = measured ? gCCAutoAddWhy : @"Control Center closed before it was measured";
    gCCAutoAddMeasured = NO;   // (one presentation's measure, one look)
    if (!told) {
        if (measured && ++gCCAutoAddUntold >= 3) gCCAutoAdd = 0;   // (measures that could not tell: 3 at most this run; a quick look in and out does not count)
        DMLog([NSString stringWithFormat:@"[ccautoadd] %@: room not told (%@): not added%@", when, why, gCCAutoAdd ? @", looked at again at the next close" : @" (the next start looks again)"]);
        return;
    }
    // BigSurCenter reads the list only at SpringBoard's start: a list changed since (controls added in Settings) is not the grid that was measured,
    // and the add could make its panel scroll after the next respring (1.7.7 code review, part two) -- told at the next start instead
    if (gCCAutoAddBSC && ![enabled isEqualToArray:gCCAutoAddStartList]) {
        gCCAutoAdd = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] %@: the list changed since SpringBoard's start (BigSurCenter shows the start's): not added, looked at again at the next start", when]);
        return;
    }
    if (!gCCAutoAddRoom) { DMCCAutoAddMark(kMSBDCCAutoAddNoRoom, version); gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] %@: no room in %@ (%@): not added; looked at again after an update", when, gCCAutoAddKind, why]); return; }
    DM_FEATURE_MARK("cc-ramcpu-autoadd");
    ((void (*)(id, SEL, id))objc_msgSend)(provider, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:"), MSBDCCAutoAddList(enabled));
    gCCAutoAdd = 2; gCCAutoAddDidAdd = YES;
    DMLog([NSString stringWithFormat:@"[ccautoadd] %@: room in %@ (%@): RAM & CPU added at the end of the list (%lu controls)%@", when, gCCAutoAddKind, why, (unsigned long)enabled.count + 1,
        gCCAutoAddBSC ? @"; BigSurCenter shows it from SpringBoard's next start" : @""]);
    DMCCAutoAddConfirm(0);
}
// 18: a tile of RAM & CPU in the layout marks the iPad (a later version's add then never puts it back after the user takes it out); nothing is added.
static void DMCCAutoAdd18Look(void) {
    if (DMCCAutoAddPref(kMSBDCCAutoAddDone)) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSData *d = [NSData dataWithContentsOfFile:kMSBDCCAutoAdd18LayoutFile];
        id layout = d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:NULL] : nil;
        BOOL ours = [layout isKindOfClass:[NSDictionary class]] && MSBDCCAutoAddLayoutHasOurs(layout, 0);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (ours && !DMCCAutoAddPref(kMSBDCCAutoAddDone)) DMCCAutoAddMark(kMSBDCCAutoAddDone, @"there");
            DMLog([NSString stringWithFormat:@"[ccautoadd] 18: %@", ours ? @"RAM & CPU is in Control Center's layout: marked done" : layout ? @"not in the layout: nothing added on 18 in this version" : @"no layout read"]);
        });
    });
}
// ---- Calculator in Control Center by itself, where there is room (1.9.0 item 274; the rules and its markers: common/CCAutoAdd.h) -------------
// The same look as RAM & CPU's, for our Calculator's launch control (1 x 1, 15-17 only), after it: measured at the same presentation (our Control
// Center by its rules, BigSurCenter's grid, Apple's grid -- whichever shows), decided at the same close unless RAM & CPU was just added there (the
// layout it joins is then measured again at the next presentation). Its own markers; nothing of the user's moved; never after the user took it out.
static BOOL gCCAutoAddCalcMeasured, gCCAutoAddCalcTold, gCCAutoAddCalcRoom, gCCAutoAddCalcBSC;
static NSString *gCCAutoAddCalcWhy, *gCCAutoAddCalcKind;
static int gCCAutoAddCalcUntold;
static BOOL DMCCCalcLoads(void) {   // (in Control Center's repository now -- MacCCGrabber says so: our Calculator registered, 15-17, not off by step 1b)
    NSArray *(*registered)(void) = (NSArray *(*)(void))dlsym(RTLD_DEFAULT, kMSBDCCRegisteredControlsFn);
    NSArray *ids = registered ? registered() : nil;
    return [ids isKindOfClass:[NSArray class]] && [ids containsObject:kMSBDCCCalculatorModuleID];
}
static void DMCCAutoAddCalcMeasureNow(NSString *when) {
    MSBDCCAppleGrid ag; MSBDCCBSCGrid bg; NSString *why = nil, *untold = nil, *kind = nil;
    BOOL told = NO, room = NO, bsc = NO;
    if (DMCCPanelOn()) { told = DMCCPanelRoomForModule(kMSBDCCCalculatorModuleID, 1, 1, &room, &why); room = told && room; kind = @"our Control Center"; }
    else if ((told = DMCCMeasureBSC(&bg, &why))) { bsc = YES; kind = @"BigSurCenter's grid"; room = MSBDCCBSCGridRoom(bg, &why); }   // (a tile, as RAM & CPU's)
    else {
        untold = why;
        if ((told = DMCCMeasureAppleFor(&ag, kMSBDCCCalculatorModuleID, 1, 1, &why))) {
            kind = @"Control Center's grid"; room = MSBDCCAppleGridRoom(ag, &why);
            DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: Control Center's grid: rows %llu, with it %llu, others stay %d, content %.1f, row %.1f, insets %.1f, heights %.0f / %.0f",
                when, ag.rowsNow, ag.rowsWith, ag.othersStay, ag.contentNow, ag.rowPitch, ag.insets, ag.heights[0], ag.heights[1]]);
        } else why = [NSString stringWithFormat:@"%@; %@", untold, why];
    }
#if DEBUG
    if (told && room && DMTestFlag("/tmp/msb-ccadd-noroom")) { room = NO; why = [why stringByAppendingString:@" -- no room by the debug flag /tmp/msb-ccadd-noroom"]; }   // (tests)
#endif
    DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: %@: %@%@", when, kind ?: @"nothing measured", told ? (room ? @"room: " : @"no room: ") : @"room not told: ", why]);
    gCCAutoAddCalcMeasured = YES; gCCAutoAddCalcTold = told; gCCAutoAddCalcRoom = told && room; gCCAutoAddCalcBSC = bsc; gCCAutoAddCalcWhy = why; gCCAutoAddCalcKind = kind;
}
static void DMCCAutoAddCalcConfirm(int tries) {   // (as RAM & CPU's: marked once the provider's list has it)
    NSArray *now = DMCCGet(DMCCSettingsProvider(), @"orderedUserEnabledModuleIdentifiers");
    if ([now isKindOfClass:[NSArray class]] && [now containsObject:kMSBDCCCalculatorModuleID]) {
        DMCCAutoAddMark(kMSBDCCAutoAddCalcDone, @"added"); gCCAutoAddCalc = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator in the list at %lu of %lu: marked added (never again on this iPad)", (unsigned long)[now indexOfObject:kMSBDCCCalculatorModuleID] + 1, (unsigned long)now.count]);
        return;
    }
    if (tries < 16) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCCAutoAddCalcConfirm(tries + 1); }); return; }
    gCCAutoAddCalc = 0;
    DMLog(@"[ccautoadd] calculator not in the provider's list 4 s later: not marked (the next start looks again)");
}
static void DMCCAutoAddCalcDecide(NSString *when) {
    if (gCCAutoAddCalc != 1) return;
    id provider = DMCCSettingsProvider();
    if (!provider) { gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: no list of controls as on 15-17: nothing", when]); return; }
    NSString *version = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);
    if (!version.length) { DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: the package's version not read yet: at the next close", when]); return; }
    if (!MSBDCCAutoAddDue(DMCCAutoAddPref(kMSBDCCAutoAddCalcDone), DMCCAutoAddPref(kMSBDCCAutoAddCalcNoRoom), version)) { gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: not due (done, or no room for %@)", when, version]); return; }
    NSArray *enabled = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers"), *disabled = DMCCGet(provider, @"userDisabledModuleIdentifiers");
    if (![enabled isKindOfClass:[NSArray class]] || ![disabled isKindOfClass:[NSArray class]]) { gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: the lists are not told: nothing", when]); return; }
    MSBDCCListState state = MSBDCCAutoAddListStateOf(kMSBDCCCalculatorModuleID, enabled, disabled, NO);
    if (state != kMSBDCCListAbsent) {
        DMCCAutoAddMark(kMSBDCCAutoAddCalcDone, MSBDCCAutoAddDoneReason(state)); gCCAutoAddCalc = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: %@: marked done, never added", when, state == kMSBDCCListThere ? @"it is in Control Center already" : @"it was taken out before (a disabled control)"]);
        return;
    }
    if (!DMCCCalcLoads()) { gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: not in Control Center's repository this run: not added (the next start looks again)", when]); return; }
    BOOL measured = gCCAutoAddCalcMeasured, told = measured && gCCAutoAddCalcTold;
    NSString *why = measured ? gCCAutoAddCalcWhy : @"Control Center closed before it was measured";
    gCCAutoAddCalcMeasured = NO;   // (one presentation's measure, one look)
    if (!told) {
        if (measured && ++gCCAutoAddCalcUntold >= 3) gCCAutoAddCalc = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: room not told (%@): not added%@", when, why, gCCAutoAddCalc ? @", looked at again at the next close" : @" (the next start looks again)"]);
        return;
    }
    if (gCCAutoAddCalcBSC && ![enabled isEqualToArray:gCCAutoAddStartList]) {   // (BigSurCenter shows the start's list: as RAM & CPU's)
        gCCAutoAddCalc = 0;
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: the list changed since SpringBoard's start (BigSurCenter shows the start's): not added, looked at again at the next start", when]);
        return;
    }
    if (!gCCAutoAddCalcRoom) { DMCCAutoAddMark(kMSBDCCAutoAddCalcNoRoom, version); gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: no room in %@ (%@): not added, it waits in Settings > Control Center; looked at again after an update", when, gCCAutoAddCalcKind, why]); return; }
    DM_FEATURE_MARK("cc-calc-autoadd");
    ((void (*)(id, SEL, id))objc_msgSend)(provider, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:"), MSBDCCAutoAddListWith(enabled, kMSBDCCCalculatorModuleID));
    gCCAutoAddCalc = 2;
    DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: room in %@ (%@): added at the end of the list (%lu controls)%@", when, gCCAutoAddCalcKind, why, (unsigned long)enabled.count + 1,
        gCCAutoAddCalcBSC ? @"; BigSurCenter shows it from SpringBoard's next start" : @""]);
    DMCCAutoAddCalcConfirm(0);
}
// A close: RAM & CPU's look, then the Calculator's (CCAutoAdd.h MSBDCCAutoAddCalcDecidesNow).
static void DMCCAutoAddClosed(NSString *when) {
    BOOL ramLooked = gCCAutoAdd == 1;
    gCCAutoAddDidAdd = NO;
    if (ramLooked) DMCCAutoAddDecide(when);
    BOOL ramAdded = ramLooked && gCCAutoAddDidAdd;
    if (gCCAutoAddCalc != 1) return;
    if (!MSBDCCAutoAddCalcDecidesNow(YES, ramLooked, ramAdded)) {
        gCCAutoAddCalcMeasured = NO;
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator %@: RAM & CPU was just added: the Calculator looks at the next close, measured with it", when]);
        return;
    }
    DMCCAutoAddCalcDecide(when);
}
%group CCAutoAddWatch
%hook SBControlCenterController
- (void)_willPresent {
    %orig;
    gCCAutoAddMeasured = NO; gCCAutoAddCalcMeasured = NO;   // (one presentation's measure: RAM & CPU's and the Calculator's)
    if (gCCAutoAdd != 1 && gCCAutoAddCalc != 1) return;
    __weak id cc = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id me = cc;
        if ((gCCAutoAdd != 1 && gCCAutoAddCalc != 1) || (DMCCTypes(me, @"isPresented", "B16@0:8") && !((BOOL (*)(id, SEL))objc_msgSend)(me, NSSelectorFromString(@"isPresented")))) return;   // (closed again meanwhile)
        NSString *version = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);   // (not due -- no room for this version: nothing measured, nothing more this run)
        if (gCCAutoAdd == 1 && version.length && !MSBDCCAutoAddDue(DMCCAutoAddPref(kMSBDCCAutoAddDone), DMCCAutoAddPref(kMSBDCCAutoAddNoRoom), version)) { gCCAutoAdd = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] not due (done, or no room for %@)", version]); }
        if (gCCAutoAddCalc == 1 && version.length && !MSBDCCAutoAddDue(DMCCAutoAddPref(kMSBDCCAutoAddCalcDone), DMCCAutoAddPref(kMSBDCCAutoAddCalcNoRoom), version)) { gCCAutoAddCalc = 0; DMLog([NSString stringWithFormat:@"[ccautoadd] calculator not due (done, or no room for %@)", version]); }
        if (gCCAutoAdd == 1) DMCCAutoAddMeasureNow(@"Control Center open");
        if (gCCAutoAddCalc == 1) DMCCAutoAddCalcMeasureNow(@"Control Center open");
    });
}
- (void)_didDismiss {
    %orig;
    if (gCCAutoAdd == 1 || gCCAutoAddCalc == 1) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCCAutoAddClosed(@"Control Center closed"); });
}
%end
%end
static void DMCCAutoAddInit(void) {   // (SpringBoard's start, either status bar style)
    BOOL ram = !DMCCAutoAddPref(kMSBDCCAutoAddDone), calc = MSBD_CC_CALCULATOR_SHIPPED && !DMCCAutoAddPref(kMSBDCCAutoAddCalcDone);   // (the Calculator's hold switch: CCModuleList.h)
    if (!ram && !calc) return;   // (done for good, both: nothing hooked)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18) {   // (the Calculator control is 15-17's only: 18 has Apple's)
        if (ram) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCCAutoAdd18Look(); });
        return;
    }
    Class c = objc_getClass("SBControlCenterController");
    if (!c || !class_getInstanceMethod(c, NSSelectorFromString(@"_willPresent")) || !class_getInstanceMethod(c, NSSelectorFromString(@"_didDismiss"))) { DMLog(@"[ccautoadd] no -_willPresent / -_didDismiss on Control Center's controller here: not looked at"); return; }
    gCCAutoAdd = ram ? 1 : 0; gCCAutoAddCalc = calc ? 1 : 0;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (the list BigSurCenter took at this start)
        NSArray *list = DMCCGet(DMCCSettingsProvider(), @"orderedUserEnabledModuleIdentifiers");
        gCCAutoAddStartList = [list isKindOfClass:[NSArray class]] ? [list copy] : nil;
    });
    static BOOL hooked = NO;
    if (!hooked) { hooked = YES; %init(CCAutoAddWatch); }
}
#if DEBUG
static void DMCCAutoAddReport(void) {   // (ccadd: everything the look would weigh, now; read-only)
    NSString *version = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);
    id done = DMCCAutoAddPref(kMSBDCCAutoAddDone), noRoom = DMCCAutoAddPref(kMSBDCCAutoAddNoRoom), provider = DMCCSettingsProvider();
    NSArray *enabled = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers"), *disabled = DMCCGet(provider, @"userDisabledModuleIdentifiers");
    DMLog([NSString stringWithFormat:@"[ccautoadd] report: done %@, no room %@, version %@: due %d, this run %d; provider %@: %lu controls, RAM & CPU at %ld, Memory Magic at %ld, RAM & CPU disabled %d; Memory Magic's tile ours %d; RAM & CPU loads %d; state %d",
        done ?: @"-", noRoom ?: @"-", version ?: @"?", MSBDCCAutoAddDue(done, noRoom, version), gCCAutoAdd, provider ? NSStringFromClass([provider class]) : @"none", (unsigned long)enabled.count,
        [enabled containsObject:kMSBDCCModuleID] ? (long)[enabled indexOfObject:kMSBDCCModuleID] : -1L, [enabled containsObject:kMSBDMemoryMagicID] ? (long)[enabled indexOfObject:kMSBDMemoryMagicID] : -1L,
        [disabled containsObject:kMSBDCCModuleID], DMCCMemoryMagicTileOurs(), DMCCRAMCPULoads(), MSBDCCAutoAddListState(enabled, disabled, DMCCMemoryMagicTileOurs())]);
    MSBDCCAppleGrid ag; MSBDCCBSCGrid bg; NSString *why = nil;
    { BOOL room = NO; if (DMCCPanelRoomForModule(kMSBDCCModuleID, 2, 1, &room, &why)) DMLog([NSString stringWithFormat:@"[ccautoadd] report: our Control Center: room %d (%@)", room, why]); }
    if (DMCCMeasureApple(&ag, &why)) {
        BOOL room = MSBDCCAppleGridRoom(ag, &why);
        DMLog([NSString stringWithFormat:@"[ccautoadd] report: Control Center's grid: rows %llu, with ours %llu, others stay %d, content %.1f, row %.1f, insets %.1f, heights %.0f / %.0f: room %d (%@)",
            ag.rowsNow, ag.rowsWith, ag.othersStay, ag.contentNow, ag.rowPitch, ag.insets, ag.heights[0], ag.heights[1], room, why]);
    } else DMLog([NSString stringWithFormat:@"[ccautoadd] report: Control Center's grid not told: %@", why]);
    if (DMCCMeasureBSC(&bg, &why)) {
        BOOL room = MSBDCCBSCGridRoom(bg, &why);
        DMLog([NSString stringWithFormat:@"[ccautoadd] report: BigSurCenter's grid: %lu tiles, %lu to a row, needs %.1f, row %.1f, grows to %.1f: room %d (%@)", bg.tiles, bg.columns, bg.needNow, bg.rowPitch, bg.cap, room, why]);
    } else DMLog([NSString stringWithFormat:@"[ccautoadd] report: BigSurCenter's grid not told: %@", why]);
}
static void DMCCAutoAddRects(void) {   // (ccadd_rects: every control's place in Apple's grid, each orientation's packing: before and after an add, read-only)
    id cvc = DMCCGet(DMCCGet(DMControlCenterController(), @"viewController"), @"moduleCollectionViewController");
    for (NSString *name in @[@"_portraitPositionProvider", @"_landscapePositionProvider"]) {
        id pp = DMCCIvarOf(cvc, name.UTF8String, "@\"CCUIControlCenterPositionProvider\"");
        NSDictionary *placed = DMCCIvarOf(pp, "_rectByIdentifier", "@\"NSDictionary\"");
        if (!placed || !DMCCTypes(pp, @"layoutRectForIdentifier:", kDMCCLayoutRectType "24@0:8@16") || !DMCCTypes(pp, @"layoutSize", kDMCCLayoutSizeType "16@0:8")) { DMLog([NSString stringWithFormat:@"[ccautoadd] rects: %@ not found", name]); continue; }
        DMCCLayoutRect (*rectOf)(id, SEL, id) = (DMCCLayoutRect (*)(id, SEL, id))objc_msgSend;
        DMCCLayoutSize size = ((DMCCLayoutSize (*)(id, SEL))objc_msgSend)(pp, NSSelectorFromString(@"layoutSize"));
        NSMutableArray *rows = [NSMutableArray array];
        for (NSString *mid in [placed.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
            DMCCLayoutRect r = rectOf(pp, NSSelectorFromString(@"layoutRectForIdentifier:"), mid);
            [rows addObject:[NSString stringWithFormat:@"%@ %llu,%llu %llux%llu", [mid componentsSeparatedByString:@"."].lastObject, r.x, r.y, r.w, r.h]];
        }
        DMLog([NSString stringWithFormat:@"[ccautoadd] rects %@ (%llu x %llu): %@", name, size.w, size.h, [rows componentsJoinedByString:@"; "]]);
    }
}
// (tests: the user's list changed the way Settings > Control Center changes it -- its - and its + --, through the same provider)
static void DMCCAutoAddTestList(NSString *mid, BOOL add) {
    id provider = DMCCSettingsProvider();
    NSArray *enabled = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers");
    if (![enabled isKindOfClass:[NSArray class]] || !mid.length || [enabled containsObject:mid] == add) { DMLog([NSString stringWithFormat:@"[ccautoadd] test: %@ %@: nothing to change", add ? @"add" : @"remove", mid]); return; }
    NSMutableArray *list = [enabled mutableCopy];
    if (add) [list addObject:mid]; else [list removeObject:mid];
    ((void (*)(id, SEL, id))objc_msgSend)(provider, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:"), list);
    DMLog([NSString stringWithFormat:@"[ccautoadd] test: %@ %@ (%lu controls now)", add ? @"added" : @"took out", mid, (unsigned long)list.count]);
}
// (1.9.0, 274 tests, through ccp_ triggers: ccp_calc_report -- the Calculator's marker, lists and repository now, read-only; ccp_calc_reset -- its
//  markers taken away, looked at again from the next presentation; ccp_calc_now -- measured now (Control Center open) and decided; ccp_calc_remove /
//  ccp_calc_list -- taken out / put back as Settings' - and + do)
static void DMCCAutoAddCalcDebug(NSString *cmd) {
    if ([cmd isEqualToString:@"ccp_calc_report"]) {
        NSString *version = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);
        id done = DMCCAutoAddPref(kMSBDCCAutoAddCalcDone), noRoom = DMCCAutoAddPref(kMSBDCCAutoAddCalcNoRoom), provider = DMCCSettingsProvider();
        NSArray *enabled = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers"), *disabled = DMCCGet(provider, @"userDisabledModuleIdentifiers");
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator report: done %@, no room %@, version %@: due %d, this run %d; %lu controls, at %ld, disabled %d; loads %d; state %d; ram this run %d",
            done ?: @"-", noRoom ?: @"-", version ?: @"?", MSBDCCAutoAddDue(done, noRoom, version), gCCAutoAddCalc, (unsigned long)enabled.count,
            [enabled containsObject:kMSBDCCCalculatorModuleID] ? (long)[enabled indexOfObject:kMSBDCCCalculatorModuleID] : -1L, [disabled containsObject:kMSBDCCCalculatorModuleID],
            DMCCCalcLoads(), MSBDCCAutoAddListStateOf(kMSBDCCCalculatorModuleID, enabled, disabled, NO), gCCAutoAdd]);
    } else if ([cmd isEqualToString:@"ccp_calc_reset"]) {
        DMCCAutoAddMark(kMSBDCCAutoAddCalcDone, nil); DMCCAutoAddMark(kMSBDCCAutoAddCalcNoRoom, nil); gCCAutoAddCalcUntold = 0; DMCCAutoAddInit();
        DMLog(@"[ccautoadd] calculator test: markers taken away, looked at at the next presentation");
    } else if ([cmd isEqualToString:@"ccp_calc_now"]) { DMCCAutoAddInit(); gCCAutoAddCalcUntold = 0; DMCCAutoAddCalcMeasureNow(@"ccp_calc_now"); DMCCAutoAddCalcDecide(@"ccp_calc_now"); }
    else if ([cmd isEqualToString:@"ccp_calc_remove"]) DMCCAutoAddTestList(kMSBDCCCalculatorModuleID, NO);
    else if ([cmd isEqualToString:@"ccp_calc_list"]) DMCCAutoAddTestList(kMSBDCCCalculatorModuleID, YES);
    else if ([cmd isEqualToString:@"ccp_calc_where"]) {   // (where the Calculator control shows now -- for a real tap; read-only)
        Class mc = NSClassFromString(@"MSBDCalculatorModule");
        NSMutableArray *found = [NSMutableArray array];
        NSMutableArray<UIView *> *todo = [NSMutableArray array];
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
            if ([sc isKindOfClass:[UIWindowScene class]]) for (UIWindow *w in ((UIWindowScene *)sc).windows) if (!w.hidden && ![todo containsObject:w]) [todo addObject:w];
        UIView *ccView = DMCCGet(DMCCGet(DMControlCenterController(), @"viewController"), @"view");   // (Control Center's own window, if no scene lists it)
        if ([ccView isKindOfClass:[UIView class]] && ccView.window && ![todo containsObject:ccView.window]) [todo addObject:ccView.window];
        for (NSUInteger i = 0; i < todo.count && i < 20000; i++) {
            UIView *v = todo[i];
            UIResponder *r = v.nextResponder;
            if (mc && [r isKindOfClass:[UIViewController class]] && ((UIViewController *)r).view == v && [r respondsToSelector:NSSelectorFromString(@"module")]) {
                id m = ((id (*)(id, SEL))objc_msgSend)(r, NSSelectorFromString(@"module"));
                if ([m isKindOfClass:mc] && v.window) {
                    UIScreen *sc = v.window.screen;
                    CGRect inScreen = [v convertRect:v.bounds toCoordinateSpace:sc.coordinateSpace];
                    [found addObject:[NSString stringWithFormat:@"%@ in %@: screen %.0f,%.0f %.0fx%.0f (centre %.0f,%.0f), alpha %.2f, hidden %d", NSStringFromClass([r class]), NSStringFromClass([v.window class]),
                        inScreen.origin.x, inScreen.origin.y, inScreen.size.width, inScreen.size.height, CGRectGetMidX(inScreen), CGRectGetMidY(inScreen), v.alpha, v.hidden]];
                }
            }
            [todo addObjectsFromArray:v.subviews];
        }
        DMLog([NSString stringWithFormat:@"[ccautoadd] calculator where: %@", found.count ? [found componentsJoinedByString:@"; "] : @"not shown"]);
    }
}
#endif
@interface DMStatsTile : UIView <UIGestureRecognizerDelegate>
- (void)setAvailableMB:(double)available cpu:(double)cpu;
@end
@implementation DMStatsTile {
    UILabel *_ramCaption, *_ramValue, *_cpuCaption, *_cpuValue;
    UIView *_divider;
    CGSize _lastSize;   // (DMTileContentBox)
    // The tap is the tile's -- on the view this is drawn in, not on this one: the module's own view can come back over this one (after a press and
    // hold BigSurCenter put Memory Magic's view on top again, and a tap reached that view only; M1 15.6.1).
    UITapGestureRecognizer *_tap;
    CFTimeInterval _touchAt;   // (the tap's finger down: held longer, the host's press and hold has the touch)
}
- (UILabel *)labelWithFont:(UIFont *)font alpha:(CGFloat)alpha text:(NSString *)text {
    UILabel *l = [UILabel new]; l.font = font; l.textColor = [UIColor colorWithWhite:1.0 alpha:alpha]; l.text = text;
    l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.7;
    [self addSubview:l]; return l;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        // (a tap: DMOfferRAMCPU; the press and hold stays the host's -- BigSurCenter's or Control Center's recognizers are on the views above)
        _tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tapped:)];
        _tap.delegate = self; _tap.cancelsTouchesInView = NO;
        UIFont *cap = [UIFont systemFontOfSize:7.5 weight:UIFontWeightSemibold], *val = [UIFont monospacedDigitSystemFontOfSize:16.0 weight:UIFontWeightSemibold];
        _ramCaption = [self labelWithFont:cap alpha:0.55 text:@"RAM AVAILABLE"]; _ramValue = [self labelWithFont:val alpha:1.0 text:@"–"];
        _cpuCaption = [self labelWithFont:cap alpha:0.55 text:@"CPU USED"]; _cpuValue = [self labelWithFont:val alpha:1.0 text:@"–"];
        _divider = [UIView new]; _divider.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14]; [self addSubview:_divider];
        // (VoiceOver: one element with both numbers, as RAM & CPU's own tile reads -- its lines were read one by one, the CPU caption skipped:
        //  16.7.7, 1.8.0 P4 -- and a double tap does what a tap does: the offer, while there is one)
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = @"RAM and CPU";
    }
    return self;
}
- (BOOL)dm_offers { return !DMRAMCPUOfferDeclined() && DMRAMCPUInPlaceList(DMCCSettingsProvider()) != nil; }   // (what a tap does now: DMOfferRAMCPU's own conditions)
- (UIAccessibilityTraits)accessibilityTraits { return [self dm_offers] ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText; }
- (NSString *)accessibilityHint { return [self dm_offers] ? @"Offers RAM & CPU in this tile's place." : nil; }
- (BOOL)accessibilityActivate { if (![self dm_offers]) return NO; DMOfferRAMCPU(); return YES; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect box = DMTileContentBox(self.bounds, &_lastSize);
    CGFloat w = box.size.width - 20.0, x = box.origin.x + 10.0, y = box.origin.y, h = box.size.height, half = (h - 12.0) / 2.0;
    _ramCaption.frame = CGRectMake(x, y + 7.0, w, 10.0);
    _ramValue.frame = CGRectMake(x, y + 16.0, w, 18.0);
    _divider.frame = CGRectMake(x, y + 7.0 + half + 0.5, w, 0.5);
    _cpuCaption.frame = CGRectMake(x, y + 7.0 + half + 5.0, w, 10.0);
    _cpuValue.frame = CGRectMake(x, y + 7.0 + half + 14.0, w, 18.0);
}
- (void)setAvailableMB:(double)available cpu:(double)cpu {
    _ramValue.text = available > 0.0 ? [NSString stringWithFormat:@"%.1f GB", available / 1024.0] : @"–";
    _cpuValue.text = cpu >= 0.0 ? [NSString stringWithFormat:@"%d%%", (int)lround(cpu * 100.0)] : @"–";
    self.accessibilityValue = available > 0.0 && cpu >= 0.0 ? [NSString stringWithFormat:@"%@ of RAM available, %@ of the CPU used", _ramValue.text, _cpuValue.text] : nil;
}
- (void)willMoveToSuperview:(UIView *)s { [super willMoveToSuperview:s]; [_tap.view removeGestureRecognizer:_tap]; }
- (void)didMoveToSuperview { [super didMoveToSuperview]; [self.superview addGestureRecognizer:_tap]; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch { _touchAt = CACurrentMediaTime(); return YES; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other { return YES; }   // (never in the host's way)
- (void)dm_tapped:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    // (held as long as the host's press and hold takes -- the shortest one on the tile or above it, BigSurCenter's or Control Center's: that one had the touch)
    CFTimeInterval limit = 0.45;
    for (UIView *v = g.view; v; v = v.superview) for (UIGestureRecognizer *r in v.gestureRecognizers)
        if ([r isKindOfClass:[UILongPressGestureRecognizer class]] && r.enabled) limit = MIN(limit, MAX(0.2, ((UILongPressGestureRecognizer *)r).minimumPressDuration));
    if (CACurrentMediaTime() - _touchAt >= limit) return;
    DMOfferRAMCPU();
}
@end
@interface DMUptimeTile : UIView
- (void)setDays:(long)d hours:(long)h minutes:(long)m seconds:(long)sec;
@end
@implementation DMUptimeTile {
    UILabel *_caption, *_value, *_detail;
    CGSize _lastSize;   // (DMTileContentBox)
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        _caption = [UILabel new]; _caption.text = @"UPTIME"; _caption.font = [UIFont systemFontOfSize:8.0 weight:UIFontWeightSemibold]; _caption.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
        _value = [UILabel new]; _value.font = [UIFont monospacedDigitSystemFontOfSize:16.0 weight:UIFontWeightSemibold]; _value.textColor = [UIColor whiteColor]; _value.text = @"–";
        _detail = [UILabel new]; _detail.font = [UIFont monospacedDigitSystemFontOfSize:10.5 weight:UIFontWeightMedium]; _detail.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
        for (UILabel *l in @[_caption, _value, _detail]) { l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.7; [self addSubview:l]; }
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect box = DMTileContentBox(self.bounds, &_lastSize);
    CGFloat w = box.size.width - 20.0, x = box.origin.x + 10.0, top = box.origin.y + (box.size.height - 47.0) / 2.0;
    _caption.frame = CGRectMake(x, top, w, 10.0);
    _value.frame = CGRectMake(x, top + 10.0, w, 20.0);
    _detail.frame = CGRectMake(x, top + 32.0, w, 14.0);
}
- (void)setDays:(long)d hours:(long)h minutes:(long)m seconds:(long)sec {
    // the two biggest units are the headline, the rest ticks underneath
    if (d > 0) { _value.text = [NSString stringWithFormat:@"%ldd %ldh", d, h]; _detail.text = [NSString stringWithFormat:@"%ldm %lds", m, sec]; }
    else if (h > 0) { _value.text = [NSString stringWithFormat:@"%ldh %ldm", h, m]; _detail.text = [NSString stringWithFormat:@"%lds", sec]; }
    else { _value.text = [NSString stringWithFormat:@"%ldm %lds", m, sec]; _detail.text = @""; }
}
@end
// The module's tile a label is in: BigSurCenter's module view (SCModuleContentView), or -- iPadOS's own Control Center, without BigSurCenter --
// the module's content container (CCUIContentModuleContentContainerView: the tile's own area, the module's view inside it; read on 17.5.1:
// label < its stack < the module's root view < this container, 153 x 69 for MemoryMagic's 2 x 1 tile). Only BigSurCenter's was looked for, so
// without it the labels stayed and no tile of ours came (1.6.0: MemoryMagic's own "Free RAM / Used RAM" on a 17.5 without BigSurCenter).
// stockToo NO: BigSurCenter's only -- the uptime text is its uptime module's (none in iPadOS's own Control Center); any stock module whose label
// reads like "12m 30s" would have been covered by an uptime tile (1.6.0 code review).
// With BigSurCenter installed iPadOS's own Control Center is still made, behind BigSurCenter's panel: a label there gets no tile (it was an
// invisible second tile, redrawn every tick -- 1.6.0, the 15 parity check).
static UIView *DMEnclosingTile(UIView *v, BOOL stockToo) {
    static int bsc = -1;
    if (bsc < 0 || !bsc) bsc = objc_getClass("SCModuleContentView") != nil;   // (BigSurCenter loads after us: looked for until it is there)
    for (NSString *want in stockToo && !bsc ? @[@"SCModuleContentView", @"CCUIContentModuleContentContainerView"] : @[@"SCModuleContentView"])   // (BigSurCenter's first, wherever it is: as before)
        for (UIView *x = v; x; x = x.superview) if ([NSStringFromClass([x class]) isEqualToString:want]) return x;
    return nil;
}
// The uptime module keeps its "3d 8h 48m 8s" text in a zero-height container that only shows once the module is pressed and expanded; the collapsed
// tile is blank. The module's label is hidden and an uptime tile is drawn instead, read from the module's own text so both always agree.
// The module leaves out units that are zero ("4d 17m 39s" at four days and 17 minutes), so the text is read token by token.
static BOOL DMParseUptimeText(NSString *text, long *d, long *h, long *m, long *sec) {
    if (text.length < 2 || text.length > 24) return NO;
    int tokens = 0;
    *d = *h = *m = *sec = 0;
    for (NSString *tok in [text componentsSeparatedByString:@" "]) {
        if (tok.length < 2) return NO;
        unichar unit = [tok characterAtIndex:tok.length - 1];
        NSScanner *sc = [NSScanner scannerWithString:[tok substringToIndex:tok.length - 1]];
        long long n = 0;
        if (![sc scanLongLong:&n] || !sc.atEnd) return NO;
        if (unit == 'd') *d = (long)n; else if (unit == 'h') *h = (long)n; else if (unit == 'm') *m = (long)n; else if (unit == 's') *sec = (long)n; else return NO;
        tokens++;
    }
    return tokens >= 2 && [text hasSuffix:@"s"];
}
static void DMUpdateUptimeTiles(NSArray<UILabel *> *labels) {
    for (UILabel *l in labels) {
        if ([l.superview isKindOfClass:[DMUptimeTile class]]) continue;   // (never our own labels)
        UIView *tile = DMEnclosingTile(l, NO);
        if (!tile) continue;
        long d = 0, h = 0, m = 0, sec = 0;
        if (!DMParseUptimeText(l.text, &d, &h, &m, &sec)) continue;
        l.hidden = YES;
        DMUptimeTile *up = nil;
        for (UIView *sub in tile.subviews) if ([sub isKindOfClass:[DMUptimeTile class]]) up = (DMUptimeTile *)sub;
        if (!up) { up = [[DMUptimeTile alloc] initWithFrame:tile.bounds]; up.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; [tile addSubview:up]; }
        [up setDays:d hours:h minutes:m seconds:sec];
    }
}
static void DMUpdateStatsTiles(NSArray<UILabel *> *ramLabels) {
    static double cpu = -1.0, available = 0.0; static CFTimeInterval lastSample = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - lastSample >= 1.0) { lastSample = now; cpu = DMCPULoad(); available = DMAvailableRAM(); }
    NSMutableDictionary<NSValue *, NSMutableArray *> *byTile = [NSMutableDictionary dictionary];
    for (UILabel *l in ramLabels) {
        UIView *tile = DMEnclosingTile(l, YES);
        if (!tile) continue;
        l.hidden = YES;   // MemoryMagic only ever sets the text, so this stays
        NSValue *key = [NSValue valueWithNonretainedObject:tile];
        if (!byTile[key]) byTile[key] = [NSMutableArray array];
        [byTile[key] addObject:l];
    }
    for (NSValue *key in byTile) {
        UIView *tile = key.nonretainedObjectValue;
        DMStatsTile *stats = nil;
        for (UIView *sub in tile.subviews) if ([sub isKindOfClass:[DMStatsTile class]]) stats = (DMStatsTile *)sub;
        if (!stats) { stats = [[DMStatsTile alloc] initWithFrame:tile.bounds]; stats.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; [tile addSubview:stats]; }
        [stats setAvailableMB:available cpu:cpu];
    }
}
// The first time Control Center is opened after a respring, BigSurCenter builds its panel, which stalls the pull-down for ~70 ms. So it is
// built once, invisibly, a while after start (only on the Home Screen with nothing else going on): the window is transparent, the panel is
// shown and put away without animation, and the window is made visible again. A guard file keeps a crash from repeating on every start.
// The scale is applied from OUTSIDE BigSurCenter, after its own layout, never from inside it: applying it while BigSurCenter lays the panel out made
// it compute a shorter panel and drop a whole row of modules (the memory readout among them).
static __weak UIWindow *gCCWindow = nil;   // SpringBoard's Control Center window, once seen (its setHidden: hook)
static void DMApplyControlCenterScale(void) {
    // (watcher plan step 3: nothing to do while Control Center is not showing -- the tick used to walk every window to find that out)
    UIWindow *cc = gCCWindow;
    if (cc && cc.hidden) return;
    // (perf: the whole Control Center view tree -- thousands of views -- was walked on every tick. The panels and the RAM/uptime labels found by
    // a walk are kept and re-used; the tree is walked again when Control Center is shown again (gCCWalkDue), its window changes size (a turn),
    // one of the kept views has left the window, or 2 s have passed (a module added while it is open). The scale and the live tiles are still
    // applied on every tick.)
    static NSHashTable<UIView *> *panels, *ramTable, *uptimeTable; static __weak UIWindow *walkedWindow; static CGSize walkedSize; static CFTimeInterval walkedAt = 0;
    extern BOOL gCCWalkDue;
    for (UIWindow *w in cc ? @[cc] : DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"] || w.hidden) continue;
        CFTimeInterval now = CACurrentMediaTime();
        BOOL stale = gCCWalkDue || !panels || walkedWindow != w || !CGSizeEqualToSize(walkedSize, w.bounds.size) || now - walkedAt >= 2.0;
        if (!stale) for (NSHashTable *t in @[panels, ramTable, uptimeTable]) for (UIView *v in t) if (v.window != w) { stale = YES; break; }
        if (stale) {
            gCCWalkDue = NO; walkedWindow = w; walkedSize = w.bounds.size; walkedAt = now;
            panels = [NSHashTable weakObjectsHashTable]; ramTable = [NSHashTable weakObjectsHashTable]; uptimeTable = [NSHashTable weakObjectsHashTable];
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                if ([v isKindOfClass:[DMUptimeTile class]] || [v isKindOfClass:[DMStatsTile class]]) continue;   // (our own tiles: their "58m 0s" line read as the module's text hid our labels)
                if (DMCCPanelOwnView(v)) continue;   // (our own Control Center's Mac tiles and pages: their names are not modules' text; Apple's adopted modules are walked)
                [stack addObjectsFromArray:v.subviews];
                if ([NSStringFromClass([v class]) isEqualToString:@"SCContentView"]) [panels addObject:v];
                else if ([v isKindOfClass:[UILabel class]]) {
                    NSString *t = ((UILabel *)v).text;
                    if ([t hasPrefix:@"Used RAM"] || [t hasPrefix:@"Free RAM"]) [ramTable addObject:v];
                    else { long d, h, m, sec; if (DMParseUptimeText(t, &d, &h, &m, &sec)) [uptimeTable addObject:v]; }
                }
            }
        }
        if (!gStockBar) for (UIView *v in panels.allObjects) DMScaleControlCenterPanel(v);   // (stock status bar: the tiles only, see StockCCTiles)
        NSArray *ramLabels = ramTable.allObjects, *uptimeLabels = uptimeTable.allObjects;
        if (ramLabels.count) DMUpdateStatsTiles(ramLabels);
        if (uptimeLabels.count) DMUpdateUptimeTiles(uptimeLabels);
    }
}
MSBD_PUBLISHED_EXPORT BOOL gCCWalkDue = YES;
@interface SBControlCenterWindow : UIWindow
@end
// (gStartupBegan: bridged from StatusBar.x via MSBDCCCore_gStartupBegan_ref)
%group MSBDControlCenterMain
%hook SBControlCenterWindow
- (void)setHidden:(BOOL)hidden {
    %orig;
    gCCWindow = (UIWindow *)self;
    { extern BOOL gCCWalkDue; gCCWalkDue = YES; }   // (shown or hidden: the next scale pass finds its views again)
    gCCWindowSeen = YES;   // SpringBoard has made Control Center itself: DMControlCenterActive may ask its controller from now on
    // Debug only: who shows Control Center? (the owner sees it come down and go away by itself after resprings on both iPads; on the iPad 2 the pre-build
    // above never runs, so something else does it.) Logs the caller chain of the first 12 shows after each start.
    if (!hidden && DMTestFlag("/tmp/macstatusbar-debug")) {
        static int shown = 0;
        if (shown++ < 12) {
            NSArray *stack = [NSThread callStackSymbols];
            NSMutableArray *frames = [NSMutableArray array];
            for (NSUInteger i = 1; i < stack.count && frames.count < 14; i++) {
                NSMutableArray *parts = [NSMutableArray array];
                for (NSString *part in [stack[i] componentsSeparatedByString:@" "]) if (part.length) [parts addObject:part];
                if (parts.count >= 4) [frames addObject:[NSString stringWithFormat:@"%@ %@", parts[1], [[parts subarrayWithRange:NSMakeRange(3, parts.count - 3)] componentsJoinedByString:@" "]]];
            }
            DMLog([NSString stringWithFormat:@"[ccshow] Control Center window shown (%.1f s after start): %@", CACurrentMediaTime() - gStartupBegan, [frames componentsJoinedByString:@" < "]]);
        }
    }
    if (!hidden && !DMTestFlag("/tmp/macstatusbar-nobsc")) dispatch_async(dispatch_get_main_queue(), ^{ DMApplyControlCenterScale(); });   // after the layout of this run loop turn
    // Bug (reported): the SSH icon can clash with Control Center's own icons for a while after Control Center opens or closes, especially right after a
    // respring. Same cause and same fix as the rotation case in DMWatchOrientation above: dm_layoutLogo measures the CURRENT frames of the stock status
    // icons every time it runs, and those are still animating into place for a few tenths of a second around a Control Center transition, so a layout
    // pass that lands mid-transition catches a stale/in-between position. One more forced pass once it has had a moment to settle fixes it without
    // waiting on whatever else would eventually ask for a layout pass.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
}
%end
%end
// Stock status bar (StockBar.h): the full run's tick is not there, but the MemoryMagic RAM/CPU tile and the uptime tile still need drawing (else the RAM
// text spills out of its tile and the uptime tile is blank). Only while Control Center is showing: a 0.5 s timer from its presentation to its
// dismissal, nothing at all otherwise. BigSurCenter's panel is not scaled here (the Control Center Size row stays hidden in stock mode).
// Neither iPadOS 15 nor 16 reliably calls the Control Center window's -setHidden: (M1 and iPad 2, 2026-09-26), so the controller's own
// -_willPresent / -_didDismiss (hooked only where both exist) start and stop it; the window hook stays for systems that do call it, and the timer
// stops itself once the controller says Control Center is neither presented nor visible (so a missed dismissal never leaves it running).
static NSTimer *gStockCCTimer;
static BOOL DMStockCCShowing(void) {
    id cc = DMControlCenterController();
    if (cc) {
        SEL pd = NSSelectorFromString(@"isPresentedOrDismissing");
        if ([cc respondsToSelector:pd] && ((BOOL (*)(id, SEL))objc_msgSend)(cc, pd)) return YES;
        return [DMBoolStr(cc, @"isPresented") isEqualToString:@"Y"] || [DMBoolStr(cc, @"isVisible") isEqualToString:@"Y"];
    }
    UIWindow *w = gCCWindow;
    return w && !w.hidden;
}
static void DMStockCCTiles(BOOL shown) {
    BOOL was = gStockCCTimer != nil;
    [gStockCCTimer invalidate]; gStockCCTimer = nil;
    if (!shown) { if (was) DMLog(@"[stock] Control Center tiles: timer stopped (hidden or dismissed)"); return; }
    { extern BOOL gCCWalkDue; gCCWalkDue = YES; }   // (the next pass finds the labels again)
    dispatch_async(dispatch_get_main_queue(), ^{ DMApplyControlCenterScale(); });   // (after this run loop turn's layout)
    __block int notShowing = 0; CFTimeInterval began = CACurrentMediaTime();
    gStockCCTimer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        if (!DMStockCCShowing()) {   // (twice in a row, and not in the first second: a pull-down still starting counts as showing)
            if (++notShowing >= 2 && CACurrentMediaTime() - began > 1.0) { [gStockCCTimer invalidate]; gStockCCTimer = nil; DMLog(@"[stock] Control Center tiles: timer stopped (Control Center closed)"); }
            return;
        }
        notShowing = 0;
        DMApplyControlCenterScale();
    }];
    gStockCCTimer.tolerance = 0.1;
    [[NSRunLoop mainRunLoop] addTimer:gStockCCTimer forMode:NSRunLoopCommonModes];
    DMLog(@"[stock] Control Center tiles: timer started (Control Center showing)");
}
%group StockCCTiles
%hook SBControlCenterWindow
- (void)setHidden:(BOOL)hidden {
    %orig;
    gCCWindow = (UIWindow *)self;
    { extern BOOL gCCWalkDue; gCCWalkDue = YES; }
    if (hidden || !gStockCCTimer) DMStockCCTiles(!hidden);
}
%end
%end
%group StockCCTilesController
%hook SBControlCenterController
- (void)_willPresent {
    %orig;
    if (!gStockCCTimer) DMStockCCTiles(YES);
}
- (void)_didDismiss {
    %orig;
    DMStockCCTiles(NO);
}
%end
%end
// (layering audit F13) Full mode: DMControlCenterActive only asks Control Center's controller once SpringBoard has made Control Center itself, and
// that was only learned from the window's -setHidden:, which iPadOS 15/16 do not reliably call (see above): then menus did not close for Control
// Center, the keep-bar logic was off and the welcome/crash notice did not know it was up. The controller's own -_willPresent (the same hook the
// stock mode uses) marks it too; it only runs when SpringBoard presents Control Center, so nothing is created early.
%group CCPresentSeen
%hook SBControlCenterController
- (void)_willPresent {
    %orig;
    MSBDIdleWakeAll();
    if (!gCCWindowSeen) DMLog(@"[cc] Control Center presented (controller): its state is asked from now on");
    gCCWindowSeen = YES;
    DMBattCCLight(YES);   // (our menu bar's Control Center icon lit while it is open: BatteryMenu.h)
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccstack")) {   // (battmenu_ccstack_1: who presents Control Center -- a click on the status icons, the Control Center icon)
        DMLog(@"[ccstack] Control Center presenting, called from:");
        NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 16; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    }
#endif
}
%end
%end
%group CCIconLight
%hook SBControlCenterController
- (void)_didDismiss {
    %orig;
    MSBDIdleWakeAll();
    DMBattCCLight(NO);
}
%end
%end
static void DMCCPresentSeenInit(void) {
    Class c = objc_getClass("SBControlCenterController");
    if (c && class_getInstanceMethod(c, NSSelectorFromString(@"_willPresent"))) %init(CCPresentSeen);
    if (c && class_getInstanceMethod(c, NSSelectorFromString(@"_didDismiss"))) %init(CCIconLight);   // (else the tick's look puts the light out: DMTickBody)
}
static void DMStockCCTilesInit(void) {
    if (objc_getClass("SBControlCenterWindow")) %init(StockCCTiles);
    Class c = objc_getClass("SBControlCenterController");
    if (c && class_getInstanceMethod(c, NSSelectorFromString(@"_willPresent")) && class_getInstanceMethod(c, NSSelectorFromString(@"_didDismiss"))) %init(StockCCTilesController);
    else DMLog(@"[stock] Control Center tiles: no -_willPresent/-_didDismiss here, the window's -setHidden: only");
}
static BOOL gCCPrewarmed = NO;
static void DMPrewarmControlCenter(int attempt) {
    if (gCCPrewarmed) return;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) return;   // only verified on iPadOS 15: on 16 the pre-built panel showed (Control Center pulled down by itself after a respring)
    // OFF by default now (requested: "sometimes the Control Center comes down randomly, then goes away very fast, mainly after resprings" -- on the M1 the
    // log shows this pre-build running 14 s after the respring; the transparent window still flashes the panel). Saving ~70 ms on the first pull-down
    // isn't worth a visible flash. Opt back in for testing with /tmp/macstatusbar-prewarm.
    if (!DMTestFlag("/tmp/macstatusbar-prewarm")) return;
    const char *guard = "/tmp/macstatusbar-prewarm-guard";
    struct stat st;
    if (attempt == 0 && stat(guard, &st) == 0 && difftime(time(NULL), st.st_mtime) < 60.0) { DMLog(@"[prewarm] skipped: the previous start ended right after a pre-build"); return; }
    id lockMgr = DMSBManager("SBLockScreenManager");
    BOOL locked = [lockMgr respondsToSelector:NSSelectorFromString(@"isUILocked")] && ((BOOL (*)(id, SEL))objc_msgSend)(lockMgr, NSSelectorFromString(@"isUILocked"));
    if (DMFrontApp() || locked || DMControlCenterActive() || DMTopStage() || gOverlay) {   // not a quiet moment: try again shortly
        if (attempt < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPrewarmControlCenter(attempt + 1); });
        return;
    }
    id cc = DMControlCenterController();
    SEL present = NSSelectorFromString(@"presentAnimated:"), dismiss = NSSelectorFromString(@"dismissAnimated:");
    if (![cc respondsToSelector:present] || ![cc respondsToSelector:dismiss]) return;
    UIWindow *ccWindow = nil;
    for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) ccWindow = w;
    gCCPrewarmed = YES;
    FILE *g = fopen(guard, "w"); if (g) fclose(g);
    DMLog(@"[prewarm] building the Control Center panel invisibly");
    ccWindow.alpha = 0.0;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, present, NO);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, dismiss, NO);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ccWindow.alpha = 1.0;
            DMLog(@"[prewarm] done");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(guard); });
        });
    });
}

// ==== SECTION: CCPanel.h ====
// CCPanel.h -- our own Control Center: the panel (1.8.0 P2; plans/control-center-1.8.0.md, plans/control-center.md "Spike (phase 1)"), iPadOS
// 15-17 with Control Center Style Mac: the style common/CCStyle.h's rule gives (P1, CCStyleSB.h's DMCCStyleChosenNow), so "mac" stored (Mac is
// never the default: everyone keeps the Control Center they have, KT 3 Nov), and this file's check passed on this build. Any other
// style ("stock", "bigsurcenter", or false, which the crash guard writes after our Control Center crashed SpringBoard: tools/crashmap-rules.txt
// "controlcenter") is iPadOS's own Control Center, exactly as before: nothing of this file is hooked then.
// Included once by StatusBar.x, after the menus' look (DMMakeBlur, DMSystemInterfaceStyle), the Control Center helpers (DMCCTypes, DMCCGet,
// gCCWindowSeen, DMControlCenterController) and Control Center Style (CCStyleSB.h).
//
// Where it lives: inside Apple's own Control Center view controller (CCUIModularControlCenterOverlayViewController, in SBControlCenterWindow), as
// BigSurCenter's panel does. Apple still presents and dismisses Control Center, so every way iPadOS opens it shows ours (the status bar pull, the
// top right edge swipe, a click on the status icons, our menu bar's Control Center icon, the Lock Screen, -presentAnimated:), and iPadOS's look is
// just not building ours. Our host view (full screen, on top of Apple's views in the overlay's view) holds the panel; Apple's full-screen backdrop
// is hidden while ours shows (behind one of Apple's modules opened expanded a backdrop of ours of the same material shows, as stock), Apple's grid
// and header stay, empty, under it: nothing of them shows (the header's status bar copy is held at alpha 0, DMCCPHeaderBarAway; its background is
// transparent).
// The rules from the spike (17.5, 30 Oct):
//  1. Containment: each of Apple's module containers moves into our panel WITH its controller (out of Apple's grid controller, into our panel's
//     controller, a child of Apple's overlay). Closing an expanded module re-adds the container controller to the parent it had with UIKit's
//     hierarchy check; with Apple's grid still the parent and the view in our panel, SpringBoard aborted (cc03). The same check wants the view
//     first: a controller is added only under the controller its view is in (DMCCPAdopt, DMCCPGiveBack). DMCCPCheck reads it (debug).
//  2. Apple's grid and header stay: their dismissal recognizers live there (a tap outside, a swipe up outside); hiding them took the dismissal
//     with them (cc02).
//  3. Built when Apple builds it (1.5-2.6 s after start: the overlay's -viewDidLoad, then -moduleCollectionViewController:didAdd... per module),
//     laid out while hidden, sizes from Apple's own grid rects (CCSupport's included), plain frames (common/CCLayout.h, Mac-tested). Nothing of
//     ours asks for Control Center before SpringBoard made it.
// iPadOS's look back while running (Mac -> iPadOS, or BigSurCenter loaded late: DMCCPGiveBack) is a start's: what the panel changed on Apple's
// own objects -- the backdrop's hidden flag, the header's status bar alpha, each container's place among Apple's grid's views, its hidden flag
// and Apple's presentation values on its views -- was kept as Apple had it (or as Apple asked for it since) when ours first changed it, and is
// handed back so (common/CCGiveBack.h; 1.8.0 regression F1: the header's status icons row stayed hidden until the next respring).
// Everything Apple's is asked through the checked table below (DMCCPCheckAPI: class, method, type encoding, instance variable), all or nothing:
// one row missing or of another shape and nothing is hooked, Control Center stays iPadOS's, and the verdict says why (common/CCMacCheck.h, for
// Settings and Report a Problem). Optional rows only take their part away (the motion's join with Apple's spring, our tiles opening Apple's
// expanded views, a swipe on Apple's tiles, the room made under Apple's sensor indicator and the step back for its list of apps -- 15 has no list).
// The indicator's own reads differ between 15 and 16 / 17 and are checked where they are read (DMCCPSensorNow): one not there, and the panel
// stays under the bar as before P4 (it covers the indicator then).
// Performance: nothing runs while Control Center is closed (no timer, no observer; the tiles read their states once after Apple's build, hidden);
// at a presentation the tiles get their state once (tileWillPresent) and Apple's order and sizes are compared with the last layout's; each
// presentation step adds one animation to Apple's own batch; a turn, a module list change (Apple's adds of one pass: DMCCPLayoutSoon) or a reorder
// lays the panel out once.
// The tile interface (the Mac tiles drawn by us: Connectivity, Display, Sound, Now Playing -- CCTiles.h, P3): DMCCTile below. A tile that could
// not be made leaves a placeholder there; a tap on one opens the Apple module it stands for, expanded, out of our tile.
// With the rest of SpringBoard (P4): Esc closes it, an open page goes back first (DMCCPanelEscape, from SpringBoard's press hook: Control Center's
// window has the keys while it shows); the menu bar's Control Center icon shows while ours is the style, Battery Menu off too (DMCCPanelWanted),
// and is lit while it is open (BatteryMenu.h); RAM & CPU's add by itself measures the panel (DMCCPanelRoomForModule) and the walks over Control
// Center's labels skip our views (DMCCPanelOwnView); the panel hangs under Apple's sensor indicator when that shows (DMCCPSensorLook).
#include "../common/CCLayout.h"     // (where every tile goes, the panel's place and motion -- plain C, tools/test-cclayout.sh)
#include "../common/CCMacCheck.h"   // (the self-check's verdict for Settings: MSBD_CC_CHECK_KEY)
#include "../common/CCGiveBack.h"   // (Apple's values kept and handed back with iPadOS's look -- plain C, tools/test-ccgiveback.sh)
#include "../common/Diag.h"         // (the check's record on untested iPadOS builds: MSBDDiagWrite "ControlCenter")

#define kDMCCPOverlay "CCUIModularControlCenterOverlayViewController"
#define kDMCCPGrid "CCUIModuleCollectionViewController"
#define kDMCCPContainerVC "CCUIContentModuleContainerViewController"
#define kDMCCPContainerView "CCUIContentModuleContainerView"
#define kDMCCPProvider "CCUIOverlayStatusBarPresentationProvider"   // (the iPad's: Apple's +_presentationProviderForDevice, 15.6.1 / 16.7.7 / 17.5.1)
#define kDMCCPRectType "{CGRect={CGPoint=dd}{CGSize=dd}}"

// ---- the style -----------------------------------------------------------------------------------------------------------------------------
// Mac when Control Center Style's rule gives Mac (common/CCStyle.h, as SpringBoard reads it: CCStyleSB.h, looked at again when the stored style
// changed): the check's verdict it reads is the one DMCCPanelInit published at this start, before its first look. False is the crash guard's "back
// to stock" (iPadOS's).
static BOOL DMCCPStyleIsMac(void) { return DMCCStyleChosenNow() == kMSBDCCStyleMac; }
// Another Control Center in SpringBoard: BigSurCenter's panel lives in the same overlay. Ours never goes in next to it (P1's exclusivity table
// keeps only the chosen one loaded; this is the last word in SpringBoard).
static BOOL DMCCPOtherCC(void) { return objc_getClass("SCMainViewController") != Nil; }

// ---- the tile interface (P3) ---------------------------------------------------------------------------------------------------------------
// A Mac tile drawn by us. Its place is its role's in the Mac section (CCLayout.h: Connectivity 2 x 2, the wide Display / Sound / Now Playing);
// the Apple modules it stands for (CCLayout.h MSBDCCRoleForModule) stay adopted but hidden at its frame, so Apple's expanded view of one grows out
// of this tile (DMCCPanelExpandModule). Its view is made once, when the panel is built; it is laid out by the panel (tileLayoutInBounds:scale:).
@protocol DMCCTile <NSObject>
- (int)tileRole;                  // MSBDCCRoleTile... (CCLayout.h)
- (NSString *)tileID;             // e.g. "mac.connectivity" (logs, triggers): unique, never a module's identifier (DMCCPanelAddTile)
- (UIView *)tileView;
@optional
- (void)tileLayoutInBounds:(CGRect)bounds scale:(CGFloat)scale;   // its frame changed; scale: Menu Bar Size's (1, 1.125, 1.25) for our text and symbols
- (void)tileWillPresent;          // Control Center is about to show: the state marked dirty while it was closed goes in now (nothing runs closed)
- (void)tileDidDismiss;           // closed: stop what tileWillPresent started (a scan, a timer)
- (void)tileLockedChanged:(BOOL)locked;   // the Lock Screen's Control Center: rows needing Settings or our menu window are disabled
- (UIView *)tileDetailViewForWidth:(CGFloat)width;   // a detail page in place of the tiles (its frame's height is the page's), or nil: none
- (NSString *)tileDetailTitle;    // the page's title on its back row
- (BOOL)tileDetailNeedsUnlock;    // the page needs Settings or our menu window: not opened while locked
- (void)tileDetailDidClose;
@end

// ---- state ---------------------------------------------------------------------------------------------------------------------------------
static BOOL gCCPSupported = NO;   // 15-17, the API check passed (DMCCPanelInit)
static BOOL gCCPHooked = NO;      // our hooks are in (Mac was chosen at the start, or since)
static BOOL gCCPOn = NO;          // the panel is in force: Apple's containers are adopted as Apple builds them, the panel shows
static BOOL gCCPPending = NO;     // a style change waits for Control Center to close (DMCCPApplyStyle)
static unsigned gCCPPendingGen = 0;   // (its look a second later: the latest one only)
static BOOL gCCPUpdating = NO, gCCPJoined = NO;   // (inside Apple's presentation step; our motion went into Apple's batch for it)
static BOOL gCCPLocked = NO;      // the Lock Screen's Control Center (at the last presentation)
// Control Center shows: from its controller's -_willPresent to its -_didDismiss (our hooks). Our hooks of Apple's views read this, never
// DMControlCenterActive: Apple calls them inside -[SBControlCenterController init] too (the overlay's -viewDidDisappear: updates its header's
// sensor status), and asking the controller there re-enters its +sharedInstance's dispatch_once: SpringBoard trapped at its start (M1 15.6.1,
// 1.8.0~i11, twice, then started without tweaks).
static BOOL gCCPShown = NO;
static __weak UIViewController *gCCPOverlay, *gCCPGrid;
@class DMCCPPanelController, DMCCPHostView, DMCCPPanelView;
static DMCCPPanelController *gCCPVC;   // our panel's controller: a child of Apple's overlay controller; Apple's adopted containers are ITS children
static DMCCPHostView *gCCPHost;        // its view: full screen, on top of Apple's views
static DMCCPPanelView *gCCPPanel;      // the panel
static UIVisualEffectView *gCCPMaterial;
static UIView *gCCPDim;               // our backdrop behind an expanded module (DMCCPMakeDim)
static UIScrollView *gCCPScroll;       // the panel's content: our tiles and Apple's containers (it scrolls only when taller than the room)
static NSMutableDictionary<NSString *, UIView *> *gCCPContainers;              // module identifier -> Apple's container view, adopted
static NSMapTable<UIViewController *, NSString *> *gCCPByVC;                   // container controller -> module identifier (weak keys)
static NSMapTable<NSString *, UIViewController *> *gCCPVCOf;                   // module identifier -> its container controller (weak values)
static NSMutableArray<NSString *> *gCCPOrder;                                  // Apple's order of building them: the user's own
static NSMutableDictionary<NSString *, NSValue *> *gCCPFrames;                 // module identifier or tile ID -> its frame in the content
static NSMutableSet<NSString *> *gCCPHidden;                                   // the stand-ins, hidden at their Mac tile's frame
static NSHashTable<UIGestureRecognizer *> *gCCPBlocking;                       // Apple's modules' blocking gestures (a slider's drag): our swipe waits for them
static NSMutableArray<id<DMCCTile>> *gCCPTiles;
static MSBDCCMetrics gCCPMetrics;      // Apple's module unit and spacing on this iPad, our margin
static CGRect gCCPSensor;              // Apple's sensor indicator in the header while it shows (screen points; empty: none) -- the panel hangs under it
static BOOL gCCPSensorList = NO;       // Apple's list of the apps that used a sensor is open (a tap on the indicator): the panel steps back
static BOOL gCCPSensorDue = NO;        // (looked at in the presentation's first step: the header has its presented layout from then on)
static double gCCPBuildMs = 0;         // our time inside Apple's build (adoption, layout): the perf notes
static NSString *gCCPExpanded;         // the module whose expanded view is open
static id<DMCCTile> gCCPDetailTile; static UIView *gCCPDetail;   // the detail page shown in place of the tiles
static __weak UIScrollView *gCCPDetailScroll; static __weak UIView *gCCPDetailPage;   // (its scroll view and the tile's page in it)
static int gCCPEngine = -1;            // the window engine at the last layout (CCLayout.h kMSBDCCEngine...: Apple's Stage Manager spot)
// Settings' Control Center Size (controlCenterScale: StatusBar.x DMLoadPrefs reads it; CCLayout.h MSBDCCSize: never set 1) and the size the panel
// was laid out at (our tiles read it, CCTiles.h DMCCTSize).
static BOOL gCCPSizeStored = NO; static double gCCPSizeValue = 1.0;
static double gCCPSize = 1.0;
static NSMutableArray<NSString *> *gCCPCheckOptional;           // the optional rows missing here (their parts left out)
// Apple's own values the panel replaced, handed back by DMCCPGiveBack (CCGiveBack.h): the backdrop ours hid (it showed: shown again), each header
// whose status bar alpha ours holds at 0 (Apple's value kept on it, DMCCPAppleBarOf), each adopted container as Apple had it (DMCCPAppleKeep, in
// the order of the moves).
static __weak UIView *gCCPHidBackdrop;
static NSHashTable<UIView *> *gCCPAppleBarHeaders;
@class DMCCPAppleKeep;
static NSMutableArray<DMCCPAppleKeep *> *gCCPAppleKeeps;
static void DMCCPLayout(NSString *why);
static void DMCCPPlace(UIView *cv, CGRect f, double size);
static void DMCCPSensorLook(NSString *why, BOOL animated);
static void DMCCPSetWanted(BOOL want);
static void DMCCPApplyStyle(NSString *why);
static void DMCCPanelCloseDetail(BOOL animated);
static UIView *DMCCPBackdrop(void);

// ---- the API table -------------------------------------------------------------------------------------------------------------------------
// Every method we hook, call or read, with the type encoding read on 15.6.1 (M1, research disassembly + runtime), 16.7.7 (iPad 2, its dyld
// cache read on the Mac, 3 Nov; live on the iPad 2 in P4, the same) and 17.5.1 (the spike, and this build's own check; P4's sensor rows are named
// in 17.5.1's disassembly, their shapes read live on 15.6.1 and 16.7.7 only: elsewhere the part goes in only where they match). 15 keeps
// -willRemove... and -didClose... on the base class CCUIModularControlCenterViewController: class_getInstanceMethod finds them there, and
// MSHookMessageEx hooks them on the overlay class.
static void (*o_DMCCPViewDidLoad)(id, SEL);
static void (*o_DMCCPDidAdd)(id, SEL, id, id);
static void (*o_DMCCPWillRemove)(id, SEL, id, id);
static void (*o_DMCCPWillOpen)(id, SEL, id, id);
static void (*o_DMCCPDidClose)(id, SEL, id, id);
static void (*o_DMCCPDidFinish)(id, SEL, id, id);
static void (*o_DMCCPUpdate)(id, SEL, id, id);
static BOOL (*o_DMCCPTapBegin)(id, SEL, id);
static CGRect (*o_DMCCPCompact)(id, SEL, id);
static void (*o_DMCCPWillPresent)(id, SEL);
static void (*o_DMCCPDidDismiss)(id, SEL);
static id (*o_DMCCPBatch)(id, SEL, id, id);
static void (*o_DMCCPSensorUpdate)(id, SEL);
static void (*o_DMCCPSensorListOpen)(id, SEL);
static void (*o_DMCCPSensorListClose)(id, SEL);
static void (*o_DMCCPHeaderBarAlpha)(id, SEL, double);
static UIView *(*o_DMCCPHeaderHit)(id, SEL, CGPoint, UIEvent *);
static void DMCCPViewDidLoad(id self, SEL _cmd);
static void DMCCPDidAdd(id self, SEL _cmd, id grid, id containerVC);
static void DMCCPWillRemove(id self, SEL _cmd, id grid, id containerVC);
static void DMCCPWillOpen(id self, SEL _cmd, id grid, id module);
static void DMCCPDidClose(id self, SEL _cmd, id grid, id module);
static void DMCCPDidFinish(id self, SEL _cmd, id grid, id module);
static void DMCCPUpdate(id self, SEL _cmd, id state, id completion);
static BOOL DMCCPTapBegin(id self, SEL _cmd, id gr);
static CGRect DMCCPCompact(id self, SEL _cmd, id containerVC);
static void DMCCPWillPresentHook(id self, SEL _cmd);
static void DMCCPGiveBack(NSString *why);
static void DMCCPDidDismissHook(id self, SEL _cmd);
static id DMCCPBatch(id self, SEL _cmd, id state, id previous);
static void DMCCPSensorUpdate(id self, SEL _cmd);
static void DMCCPSensorListOpen(id self, SEL _cmd);
static void DMCCPSensorListClose(id self, SEL _cmd);
static void DMCCPHeaderBarAlpha(id self, SEL _cmd, double a);
static UIView *DMCCPHeaderHit(id self, SEL _cmd, CGPoint p, UIEvent *e);
// A row's part: core rows (all or nothing), or an optional part that is only left out without its rows.
enum { kDMCCPCore = 0, kDMCCPPartJoin, kDMCCPPartSensor, kDMCCPPartSensorList, kDMCCPPartFinish };
typedef struct { const char *cls, *sel, *enc; void *fn; void **orig; int part; const char *what; } DMCCPHookRow;
static DMCCPHookRow kDMCCPHooks[] = {
    { kDMCCPOverlay, "viewDidLoad", "v16@0:8", (void *)DMCCPViewDidLoad, (void **)&o_DMCCPViewDidLoad, kDMCCPCore, "the panel built with Apple's Control Center" },
    { kDMCCPOverlay, "moduleCollectionViewController:didAddModuleContainerViewController:", "v32@0:8@16@24", (void *)DMCCPDidAdd, (void **)&o_DMCCPDidAdd, kDMCCPCore, "a module adopted as Apple builds it" },
    { kDMCCPOverlay, "moduleCollectionViewController:willRemoveModuleContainerViewController:", "v32@0:8@16@24", (void *)DMCCPWillRemove, (void **)&o_DMCCPWillRemove, kDMCCPCore, "a module let go" },
    { kDMCCPOverlay, "moduleCollectionViewController:willOpenExpandedModule:", "v32@0:8@16@24", (void *)DMCCPWillOpen, (void **)&o_DMCCPWillOpen, kDMCCPCore, "an expanded module opens" },
    { kDMCCPOverlay, "moduleCollectionViewController:didCloseExpandedModule:", "v32@0:8@16@24", (void *)DMCCPDidClose, (void **)&o_DMCCPDidClose, kDMCCPCore, "it closed" },
    { kDMCCPOverlay, "moduleCollectionViewController:didFinishInteractionWithModule:", "v32@0:8@16@24", (void *)DMCCPDidFinish, (void **)&o_DMCCPDidFinish, kDMCCPPartFinish, "a module Apple held (a press, its expanded view) goes where the panel laid it out meanwhile" },
    { kDMCCPOverlay, "_updatePresentationForTransitionState:withCompletionHander:", "v32@0:8@16@?24", (void *)DMCCPUpdate, (void **)&o_DMCCPUpdate, kDMCCPCore, "every presentation step" },
    { kDMCCPOverlay, "_dismissalTapGestureRecognizerShouldBegin:", "B24@0:8@16", (void *)DMCCPTapBegin, (void **)&o_DMCCPTapBegin, kDMCCPCore, "a tap in our panel is not outside" },
    { kDMCCPGrid, "compactModeFrameForContentModuleContainerViewController:", kDMCCPRectType "24@0:8@16", (void *)DMCCPCompact, (void **)&o_DMCCPCompact, kDMCCPCore, "expanded views from our tiles" },
    { "SBControlCenterController", "_willPresent", "v16@0:8", (void *)DMCCPWillPresentHook, (void **)&o_DMCCPWillPresent, kDMCCPCore, "Control Center about to show" },
    { "SBControlCenterController", "_didDismiss", "v16@0:8", (void *)DMCCPDidDismissHook, (void **)&o_DMCCPDidDismiss, kDMCCPCore, "Control Center closed" },
    { kDMCCPProvider, "animationBatchForTransitionState:previousTransitionState:", "@32@0:8@16@24", (void *)DMCCPBatch, (void **)&o_DMCCPBatch, kDMCCPPartJoin, "the panel moves in Apple's own spring" },
    { kDMCCPOverlay, "_updateSensorActivityStatusForHeaderPocketView", "v16@0:8", (void *)DMCCPSensorUpdate, (void **)&o_DMCCPSensorUpdate, kDMCCPPartSensor, "the panel makes room for Apple's sensor indicator" },
    { "CCUIHeaderPocketView", "setStatusBarAlpha:", "v24@0:8d16", (void *)DMCCPHeaderBarAlpha, (void **)&o_DMCCPHeaderBarAlpha, kDMCCPPartSensor, "the header's copy of the status icons stays hidden (the panel under the indicator would show it)" },
    { "CCUIHeaderPocketView", "hitTest:withEvent:", "@40@0:8{CGPoint=dd}16@32", (void *)DMCCPHeaderHit, (void **)&o_DMCCPHeaderHit, kDMCCPPartSensor, "a touch over our menu bar is not the sensor indicator's (its touch area reached our Control Center icon)" },
    { kDMCCPOverlay, "willOpenExpandedSensorAttributionViewController", "v16@0:8", (void *)DMCCPSensorListOpen, (void **)&o_DMCCPSensorListOpen, kDMCCPPartSensorList, "the panel steps back for Apple's list of the apps using a sensor" },
    { kDMCCPOverlay, "didCloseExpandedSensorAttributionViewController", "v16@0:8", (void *)DMCCPSensorListClose, (void **)&o_DMCCPSensorListClose, kDMCCPPartSensorList, "the panel back when that list closed" },
};
// The calls (instance methods unless meta) and instance variables ("ivar": any object type, checked by class when read).
typedef struct { const char *cls, *sel, *enc; BOOL meta, optional, ivar; const char *what; } DMCCPNeedRow;
static const DMCCPNeedRow kDMCCPNeeds[] = {
    { kDMCCPOverlay, "_handleDismissalPanGestureRecognizer:", "v24@0:8@16", NO, NO, NO, "a swipe up on the panel dismisses (Apple's own pan dismissal)" },
    { kDMCCPOverlay, "presentationState", NULL, NO, NO, NO, "the swipe only once presented (its type: Q or q)" },
    { kDMCCPOverlay, "_backgroundView", NULL, NO, NO, YES, "Apple's full-screen backdrop (hidden while ours shows)" },
    { kDMCCPGrid, "_layoutOptions", NULL, NO, NO, YES, "Apple's module unit and spacing" },
    { kDMCCPGrid, "moduleViewForIdentifier:", "@24@0:8@16", NO, NO, NO, "a module's container view" },
    { kDMCCPGrid, "moduleCollectionView", "@16@0:8", NO, NO, NO, "Apple's grid view" },
    { kDMCCPGrid, "layoutView:layoutRectForSubview:", "{CCUILayoutRect={CCUILayoutPoint=QQ}{CCUILayoutSize=QQ}}32@0:8@16@24", NO, NO, NO, "Apple's size of a module" },
    { kDMCCPGrid, "bs_presentationContextDefiningViewController", "@16@0:8", NO, NO, NO, "where an expanded view is framed" },
    { kDMCCPContainerVC, "moduleIdentifier", "@16@0:8", NO, NO, NO, "a module's identifier" },
    { kDMCCPContainerVC, "isExpanded", "B16@0:8", NO, NO, NO, "a module expanded" },
    { kDMCCPContainerVC, "topLevelBlockingGestureRecognizers", "@16@0:8", NO, YES, NO, "a swipe on Apple's tiles waits for their own gestures" },
    { kDMCCPContainerVC, "expandModule", "v16@0:8", NO, YES, NO, "our tiles open Apple's expanded views" },
    { kDMCCPContainerView, "moduleIdentifier", "@16@0:8", NO, NO, NO, "a container view's module" },
    { "CCUILayoutOptions", "itemEdgeSize", "d16@0:8", NO, NO, NO, "Apple's module unit" },
    { "CCUILayoutOptions", "itemSpacing", "d16@0:8", NO, NO, NO, "Apple's module spacing" },
    { "CCUIOverlayTransitionState", "presentationProgress", "d16@0:8", NO, NO, NO, "the presentation's progress" },
    { "CCUIOverlayTransitionState", "isInteractive", "B16@0:8", NO, NO, NO, "a finger pull" },
    { "SBControlCenterController", "dismissAnimated:", "v20@0:8B16", NO, NO, NO, "Control Center put away" },
    { "SBControlCenterController", "viewController", "@16@0:8", NO, NO, NO, "Apple's overlay (a style change while running)" },
    { kDMCCPOverlay, "moduleCollectionViewController", "@16@0:8", NO, NO, NO, "Apple's grid (a style change while running)" },
    { kDMCCPProvider, "_baseC2AnimationParametersForTransitionState:", "@24@0:8@16", YES, YES, NO, "Apple's spring for a step" },
    { "CCUIAnimationBatch", "addAnimation:", "v24@0:8@16", NO, YES, NO, "our animation in Apple's batch" },
    { "CCUIAnimation", "animationWithParameters:animations:", "@32@0:8@16@?24", YES, YES, NO, "an animation of Apple's kind" },
    { kDMCCPGrid, "_updateModuleControllers", "v16@0:8", NO, YES, NO, "a module's own size change (Uptime's Module Size) reaches Apple's grid through ours" },
    { kDMCCPGrid, "_settingsManager", NULL, NO, YES, YES, "the user's order now (a reorder in Settings while running)" },
    { "CCUIModuleSettingsManager", "sortModuleIdentifiers:forInterfaceOrientation:", "@32@0:8@16q24", NO, YES, NO, "the user's order now (a reorder in Settings while running)" },
    { "CCUIHeaderPocketView", "statusBarAlpha", "d16@0:8", NO, YES, NO, "the header's own status bar alpha, handed back with iPadOS's look (the room made for the sensor indicator)" },
};
static BOOL gCCPHaveJoin = NO, gCCPHaveExpand = NO, gCCPHaveBlocking = NO, gCCPHaveOrder = NO, gCCPHaveUpdate = NO;   // (the optional parts: all their rows here)
static BOOL gCCPHaveSensor = NO, gCCPHaveSensorList = NO, gCCPHaveFinish = NO;
static BOOL DMCCPHookPartHere(int part) {   // (an optional hook goes in only with all of its part's rows; core rows always)
    return part == kDMCCPCore || (part == kDMCCPPartJoin && gCCPHaveJoin) || (part == kDMCCPPartSensor && gCCPHaveSensor) || (part == kDMCCPPartSensorList && gCCPHaveSensorList) || (part == kDMCCPPartFinish && gCCPHaveFinish);
}
static NSString *DMCCPRowName(const char *cls, const char *sel, BOOL meta, BOOL ivar) { return ivar ? [NSString stringWithFormat:@"%s.%s", cls, sel] : [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', cls, sel]; }
// One row: nil when it is there as expected, else why not.
static NSString *DMCCPRowProblem(const char *cls, const char *sel, const char *enc, BOOL meta, BOOL ivar) {
    Class c = objc_getClass(cls);
    if (!c) return @"class missing";
    if (ivar) {
        Ivar iv = class_getInstanceVariable(c, sel);
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!t) return @"missing";
        return t[0] == '@' ? nil : [NSString stringWithFormat:@"is %s, not an object", t];
    }
    Method m = meta ? class_getClassMethod(c, sel_registerName(sel)) : class_getInstanceMethod(c, sel_registerName(sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t) return @"missing";
    if (!enc) return (!strcmp(t, "Q16@0:8") || !strcmp(t, "q16@0:8")) ? nil : [NSString stringWithFormat:@"is %s", t];   // (presentationState: either integer)
    return strcmp(t, enc) ? [NSString stringWithFormat:@"is %s, we use %s", t, enc] : nil;
}
// The whole table: the rows that fail (core: nothing is hooked then); optionalMissing gets the optional ones that do.
// debug /tmp/msb-ccp-simulate-missing: one core row pretends to be missing (the all-or-nothing path, Settings' greyed row).
static NSArray<NSString *> *DMCCPCheckAPI(NSMutableArray<NSString *> *optionalMissing, NSUInteger *checked) {
    NSMutableArray *bad = [NSMutableArray array];
    BOOL join = YES, expand = YES, blocking = YES, order = YES, update = YES, sensor = YES, sensorList = YES, finish = YES;
    NSUInteger n = 0;
    for (size_t i = 0; i < sizeof(kDMCCPHooks) / sizeof(kDMCCPHooks[0]); i++) {
        n++;
        NSString *p = DMCCPRowProblem(kDMCCPHooks[i].cls, kDMCCPHooks[i].sel, kDMCCPHooks[i].enc, NO, NO);
        if (!p) continue;
        NSString *line = [NSString stringWithFormat:@"%@ %@ (%s)", DMCCPRowName(kDMCCPHooks[i].cls, kDMCCPHooks[i].sel, NO, NO), p, kDMCCPHooks[i].what];
        int part = kDMCCPHooks[i].part;
        if (part == kDMCCPCore) { [bad addObject:line]; continue; }
        [optionalMissing addObject:line];
        if (part == kDMCCPPartJoin) join = NO; else if (part == kDMCCPPartSensor) sensor = NO; else if (part == kDMCCPPartFinish) finish = NO; else sensorList = NO;
    }
    for (size_t i = 0; i < sizeof(kDMCCPNeeds) / sizeof(kDMCCPNeeds[0]); i++) {
        const DMCCPNeedRow *r = &kDMCCPNeeds[i];
        n++;
        NSString *p = DMCCPRowProblem(r->cls, r->sel, r->enc, r->meta, r->ivar);
        if (!p) continue;
        NSString *line = [NSString stringWithFormat:@"%@ %@ (%s)", DMCCPRowName(r->cls, r->sel, r->meta, r->ivar), p, r->what];
        if (!r->optional) { [bad addObject:line]; continue; }
        [optionalMissing addObject:line];
        if (!strcmp(r->sel, "expandModule")) expand = NO;
        else if (!strcmp(r->sel, "topLevelBlockingGestureRecognizers")) blocking = NO;
        else if (!strcmp(r->sel, "_settingsManager") || !strcmp(r->sel, "sortModuleIdentifiers:forInterfaceOrientation:")) order = NO;
        else if (!strcmp(r->sel, "_updateModuleControllers")) update = NO;
        else if (!strcmp(r->sel, "statusBarAlpha")) sensor = NO;   // (the header's copy is held at 0 only where Apple's own value can be handed back)
        else join = NO;
    }
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccp-simulate-missing")) [bad addObject:@"-[CCUIModularControlCenterOverlayViewController viewDidLoad] missing (SIMULATED, debug)"];
#endif
    gCCPHaveJoin = join; gCCPHaveExpand = expand; gCCPHaveBlocking = blocking; gCCPHaveOrder = order; gCCPHaveUpdate = update;
    gCCPHaveSensor = sensor; gCCPHaveSensorList = sensorList && sensor;   // (the list's step back goes with the room made for the indicator)
    gCCPHaveFinish = finish;
    if (checked) *checked = n;
    return bad;
}
// The verdict for Settings and Report a Problem (CCMacCheck.h), written only when it changed.
static void DMCCPPublishVerdict(BOOL ok, NSString *reason, NSArray *details, NSArray *optional) {
    NSMutableDictionary *v = [NSMutableDictionary dictionary];
    v[@"build"] = MSBDOSBuild() ?: @"";
    v[@"os"] = [[NSProcessInfo processInfo] operatingSystemVersionString] ?: @"";
    v[@"ok"] = @(ok);
    if (reason) v[@"reason"] = reason;
    if (details.count) v[@"details"] = details.count > 16 ? [details subarrayWithRange:NSMakeRange(0, 16)] : details;
    if (optional.count) v[@"optional"] = optional.count > 8 ? [optional subarrayWithRange:NSMakeRange(0, 8)] : optional;
    id cur = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_CC_CHECK_KEY, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([cur isEqual:v]) return;
    CFPreferencesSetValue(MSBD_CC_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static NSString *DMCCPOSLabel(void) {   // ("iPadOS 17.5.1 (21F90)": the verdict's words)
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    return [NSString stringWithFormat:@"iPadOS %ld.%ld.%ld (%@)", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion, MSBDOSBuild() ?: @"?"];
}
// The hooks, all or nothing (the optional one only with its rows), tried once: a second try would hook again the rows that went in, and their
// originals would then be our own functions (a loop). One that did not go in: the panel stays off this run (the rows that went in only pass
// through: gCCPOn stays NO) and the verdict says so. Called on the main thread: at the start, or when Mac is chosen while running.
static BOOL DMCCPInstallHooks(void) {
    static BOOL tried = NO;
    if (gCCPHooked) return YES;
    if (!gCCPSupported || tried) return NO;
    tried = YES;
    int count = 0;
    for (size_t i = 0; i < sizeof(kDMCCPHooks) / sizeof(kDMCCPHooks[0]); i++) {
        if (!DMCCPHookPartHere(kDMCCPHooks[i].part)) continue;
        MSHookMessageEx(objc_getClass(kDMCCPHooks[i].cls), sel_registerName(kDMCCPHooks[i].sel), (IMP)kDMCCPHooks[i].fn, (IMP *)kDMCCPHooks[i].orig);
        count++;
    }
    for (size_t i = 0; i < sizeof(kDMCCPHooks) / sizeof(kDMCCPHooks[0]); i++) {   // (each went in: its original kept)
        if (!DMCCPHookPartHere(kDMCCPHooks[i].part)) continue;
        if (*kDMCCPHooks[i].orig) continue;
        NSString *line = [NSString stringWithFormat:@"-[%s %s] did not take our hook (%s)", kDMCCPHooks[i].cls, kDMCCPHooks[i].sel, kDMCCPHooks[i].what];
        DMLog([NSString stringWithFormat:@"[ccpanel] the hook on -[%s %s] did not go in: the panel stays off", kDMCCPHooks[i].cls, kDMCCPHooks[i].sel]);
        gCCPSupported = NO;
        DMCCPPublishVerdict(NO, [NSString stringWithFormat:@"%@: a system method our Control Center uses did not take its hook", DMCCPOSLabel()], @[line], gCCPCheckOptional);
        return NO;
    }
    gCCPHooked = YES;
    DMLog([NSString stringWithFormat:@"[ccpanel] hooks in (%d; Apple's spring %@; room for the sensor indicator %d, its list %d)", count, gCCPHaveJoin ? @"joined" : @"not here: our own", gCCPHaveSensor, gCCPHaveSensorList]);
    return YES;
}

// ---- small readers -------------------------------------------------------------------------------------------------------------------------
static NSString *DMCCPModuleID(id obj) {   // (a container controller's or a container view's module identifier; checked by the table)
    id m = obj && DMCCTypes(obj, @"moduleIdentifier", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(obj, @selector(moduleIdentifier)) : nil;
    return [m isKindOfClass:[NSString class]] ? m : nil;
}
static id DMCCPIvarObject(id obj, const char *name) {   // (an object ivar the table found, read once at a build or a layout -- never per frame)
    Ivar iv = obj ? class_getInstanceVariable(object_getClass(obj), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return t && t[0] == '@' ? object_getIvar(obj, iv) : nil;
}
// The user's order now: Apple's own sort (its settings manager's, the one its grid is packed with; DMCCMeasureApple asks it the same way). The
// modules come in that order when Apple builds them, but a reorder in Settings while running moves no container (Apple only packs its grid
// again): sorted at each layout and each presentation. YES when ours changed; nothing changes unless Apple answers the same modules.
static BOOL DMCCPSyncOrder(void) {
    if (!gCCPHaveOrder || gCCPOrder.count < 2) return NO;
    id sm = DMCCIvarOf(gCCPGrid, "_settingsManager", "@\"CCUIModuleSettingsManager\"");
    if (!sm || !DMCCTypes(sm, @"sortModuleIdentifiers:forInterfaceOrientation:", "@32@0:8@16q24")) return NO;
    NSArray *sorted = ((id (*)(id, SEL, id, long long))objc_msgSend)(sm, NSSelectorFromString(@"sortModuleIdentifiers:forInterfaceOrientation:"), [gCCPOrder copy], (long long)UIInterfaceOrientationPortrait);
    if (![sorted isKindOfClass:[NSArray class]] || sorted.count != gCCPOrder.count || [sorted isEqualToArray:gCCPOrder]) return NO;
    if (![[NSSet setWithArray:sorted] isEqualToSet:[NSSet setWithArray:gCCPOrder]]) return NO;
    [gCCPOrder setArray:sorted];
    return YES;
}
static UIView *DMCCPBackdrop(void) {   // (Apple's full-screen material behind its modules)
    id v = DMCCPIvarObject(gCCPOverlay, "_backgroundView");
    return [v isKindOfClass:[UIView class]] ? v : nil;
}
// Apple's backdrop while our panel shows: hidden (nothing of it drawn). Shown again, hidden or transparent before, Apple's material did not draw
// behind an expanded module (17.5.1, p01-p03: unhidden at alpha 1 with its weighting 1, still nothing), so our own backdrop takes that part
// (DMCCPMakeDim). Apple's comes back with iPadOS's look (DMCCPGiveBack): shown again if ours hid it. Its alpha is never ours: Apple's
// presentation sets it (the iPad's backdrop takes its weighting as its alpha, -backdropViewShouldUseAlphaTransformer).
static void DMCCPBackdropAway(void) {
    UIView *back = DMCCPBackdrop();
    if (back && !back.hidden) { back.hidden = YES; gCCPHidBackdrop = back; }
}
static BOOL DMCCPExpandedNow(UIViewController *vc) { return vc && DMCCTypes(vc, @"isExpanded", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(vc, @selector(isExpanded)); }
// Which adopted module an expansion is (Apple hands over the module itself, not its container: no identifier on it on 17.5.1): its own, else the
// adopted container that is expanded, else "?" (it still counts as one open).
static NSString *DMCCPExpandedID(id module) {
    NSString *mid = DMCCPModuleID(module);
    if (mid) return mid;
    for (NSString *m in gCCPOrder) if (DMCCPExpandedNow([gCCPVCOf objectForKey:m])) return m;
    return @"?";
}
static double DMCCPProgress(id state) {
    return state && DMCCTypes(state, @"presentationProgress", "d16@0:8") ? ((double (*)(id, SEL))objc_msgSend)(state, NSSelectorFromString(@"presentationProgress")) : 1.0;
}
static BOOL DMCCPInteractive(id state) { return state && DMCCTypes(state, @"isInteractive", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(state, NSSelectorFromString(@"isInteractive")); }
static long long DMCCPPresentationState(void) {   // (Apple's own: 0 closed and 3 going away take no dismissal tap, -_dismissalTapGestureRecognizerShouldBegin:)
    UIViewController *ov = gCCPOverlay;
    SEL s = NSSelectorFromString(@"presentationState");
    if (!ov || !(DMCCTypes(ov, @"presentationState", "Q16@0:8") || DMCCTypes(ov, @"presentationState", "q16@0:8"))) return -1;
    return ((long long (*)(id, SEL))objc_msgSend)(ov, s);
}
static BOOL DMCCPLockedNow(void) { return DMLockUp(DMSBManager("SBLockScreenManager")); }
static BOOL DMCCPRTL(void) { return [UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft; }   // (the bar is mirrored then)
// Apple's grid size of one module (units), as its own layout places it: its active position provider's rect (CCSupport's sizes included).
static BOOL DMCCPAppleSize(NSString *mid, int *w, int *h) {
    UIViewController *g = gCCPGrid;
    UIView *cv = gCCPContainers[mid];
    SEL lr = NSSelectorFromString(@"layoutView:layoutRectForSubview:");
    UIView *grid = g ? DMCCGet(g, @"moduleCollectionView") : nil;
    if (!g || !cv || !grid || !DMCCTypes(g, @"layoutView:layoutRectForSubview:", "{CCUILayoutRect={CCUILayoutPoint=QQ}{CCUILayoutSize=QQ}}32@0:8@16@24")) return NO;
    DMCCLayoutRect r = ((DMCCLayoutRect (*)(id, SEL, id, id))objc_msgSend)(g, lr, grid, cv);
    if (r.w < 1 || r.h < 1 || r.w > kMSBDCCCols || r.h > 4) return NO;   // (not placed by Apple yet: told again at the settle pass)
    *w = (int)r.w; *h = (int)r.h;
    return YES;
}
// Apple's module unit and spacing (CCUILayoutOptions, the grid's): an adopted tile keeps Apple's size, our grid takes its pitch.
static BOOL DMCCPReadMetrics(void) {
    id o = DMCCPIvarObject(gCCPGrid, "_layoutOptions");
    if (!o || !DMCCTypes(o, @"itemEdgeSize", "d16@0:8") || !DMCCTypes(o, @"itemSpacing", "d16@0:8")) return NO;
    MSBDCCMetrics m = { ((double (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(@"itemEdgeSize")), ((double (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(@"itemSpacing")), kMSBDCCPad };
    if (!MSBDCCMetricsSane(m)) return NO;
    gCCPMetrics = m;
    return YES;
}
static CGFloat DMCCPScale(void) { return MSBDMenuBarSizeScale(gDMBarSize); }
// Apple's sensor indicator in Control Center's header (the camera, the microphone or the location in use: a pill right under the status bar, over the
// status icons -- where the panel hangs; P4, it lay under the panel): 16 / 17 the header's compact attribution control while the header
// -isDisplayingSensorStatus, at the frame the header gives it (-compactModeFrameForSensorView); 15 its -sensorStatusView (CCUISensorStatusView,
// -isDisplayingSensorStatus). Read while Control Center is closed, the header's layout is its dismissed one (the indicator 5 pt lower, 16.7.7):
// the presentation's first step reads it again (DMCCPUpdate). In the overlay's space -- the screen's --, worked out from the layers' positions and
// bounds up to the overlay's view (not frames: Apple's presentation moves the header with a transform). Empty when none shows or it cannot be read.
static CGPoint DMCCPOriginIn(UIView *v, UIView *top) {   // (where v's bounds origin lies in top, without the transforms on the way)
    CGPoint o = CGPointZero;
    for (UIView *x = v; x && x != top; x = x.superview) {
        CALayer *l = x.layer;
        o.x += l.position.x - l.anchorPoint.x * l.bounds.size.width - (x.superview ? x.superview.bounds.origin.x : 0);
        o.y += l.position.y - l.anchorPoint.y * l.bounds.size.height - (x.superview ? x.superview.bounds.origin.y : 0);
    }
    return o;
}
static CGRect DMCCPSensorNow(BOOL layOut) {
    UIView *ov = gCCPOverlay.viewIfLoaded, *hp = DMCCPIvarObject(gCCPOverlay, "_headerPocketView");
    if (!ov || ![hp isKindOfClass:[UIView class]] || ![hp isDescendantOfView:ov]) return CGRectZero;
    if (layOut) [hp layoutIfNeeded];   // (just after Apple changed it: the header places it at its next layout -- now)
    SEL disp = NSSelectorFromString(@"isDisplayingSensorStatus");
    CGRect r = CGRectZero;
    if (DMCCTypes(hp, @"sensorStatusView", "@16@0:8")) {   // (15)
        UIView *sv = DMCCGet(hp, @"sensorStatusView");
        if (![sv isKindOfClass:[UIView class]] || sv.hidden || ![sv isDescendantOfView:hp] || !DMCCTypes(sv, @"isDisplayingSensorStatus", "B16@0:8") || !((BOOL (*)(id, SEL))objc_msgSend)(sv, disp)) return CGRectZero;
        CGPoint o = DMCCPOriginIn(sv, ov);
        r = CGRectMake(o.x, o.y, sv.bounds.size.width, sv.bounds.size.height);
    } else {   // (16, 17)
        UIView *sv = DMCCPIvarObject(hp, "_compactSensorAttributionControl");
        if (![sv isKindOfClass:[UIView class]] || sv.hidden || !DMCCTypes(hp, @"isDisplayingSensorStatus", "B16@0:8") || !((BOOL (*)(id, SEL))objc_msgSend)(hp, disp)) return CGRectZero;
        if (DMCCTypes(hp, @"compactModeFrameForSensorView", kDMCCPRectType "16@0:8")) {   // (in the header's space)
            CGRect c = ((CGRect (*)(id, SEL))objc_msgSend)(hp, NSSelectorFromString(@"compactModeFrameForSensorView"));
            CGPoint o = DMCCPOriginIn(hp, ov);
            r = CGRectMake(o.x + c.origin.x - hp.bounds.origin.x, o.y + c.origin.y - hp.bounds.origin.y, c.size.width, c.size.height);
        } else if ([sv isDescendantOfView:hp]) {   // (else where the control lies, through the layers as on 15)
            CGPoint o = DMCCPOriginIn(sv, ov);
            r = CGRectMake(o.x, o.y, sv.bounds.size.width, sv.bounds.size.height);
        }
    }
    return isfinite(r.origin.x) && isfinite(r.origin.y) && r.size.width >= 1 && r.size.height >= 1 ? r : CGRectZero;
}
// Control Center's header shows its own copy of the status icons right under the bar (Apple's presented look: a row under its sensor indicator).
// Under our panel that row is covered -- until the panel moves down under the indicator, where it peeked out between the two (16.7.7, P4). Our
// menu bar shows the icons, so the header's copy stays at alpha 0 while the panel is Control Center: the header's -setStatusBarAlpha: (its
// -_updateAlpha then gives the copy that alpha) gets 0 from us, at each presentation's start (DMCCPHeaderBarAway) and whenever Apple sets it
// meanwhile (the hook below), as keepbar keeps Control Center's UIStatusBar copies at 0. On the iPad Apple sets it ONCE, in -[CCUIHeaderPocketView
// initWithFrame:] (1.0; only the iPhone's slide-up provider animates it with its progress: 15.6.1's code), so nothing of Apple's ever sets it
// again: Apple's value -- read before ours first goes in, or the one Apple asked for since -- is kept on the header and handed back with
// iPadOS's look (DMCCPGiveBack; without it iPadOS's status icons row stayed hidden until the next respring, 1.8.0 regression F1).
static char kDMCCPAppleBarKey;
static MSBDCCApple DMCCPAppleBarOf(UIView *hp) {   // (Apple's status bar alpha kept on this header, CCGiveBack.h)
    MSBDCCApple k = { 0, 0.0 };
    NSValue *v = hp ? objc_getAssociatedObject(hp, &kDMCCPAppleBarKey) : nil;
    if ([v isKindOfClass:[NSValue class]]) [v getValue:&k size:sizeof k];
    return k;
}
static void DMCCPAppleBarSet(UIView *hp, MSBDCCApple k) {
    if (!hp) return;
    objc_setAssociatedObject(hp, &kDMCCPAppleBarKey, k.kept ? [NSValue valueWithBytes:&k objCType:@encode(MSBDCCApple)] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gCCPAppleBarHeaders) gCCPAppleBarHeaders = [NSHashTable weakObjectsHashTable];
    if (k.kept) [gCCPAppleBarHeaders addObject:hp]; else [gCCPAppleBarHeaders removeObject:hp];
}
static void DMCCPHeaderBarAlpha(id self, SEL _cmd, double a) {
    BOOL ours = gCCPOn && ((UIView *)gCCPHost).superview;   // (our host: the view below)
    MSBDCCApple k = DMCCPAppleBarOf(self);
    if (ours || k.kept) { MSBDCCKeepAsked(&k, a); DMCCPAppleBarSet(self, k); }   // (what Apple asks for is Apple's: the value handed back)
    o_DMCCPHeaderBarAlpha(self, _cmd, ours ? 0.0 : a);
}
// Apple's header gives its sensor indicator a touch area 20 pt beyond its frame on every side (its -hitTest:withEvent:; 16.7.7's x 803 to 883 for
// the pill, 18.5's code the same) and lays it out under its own, lower status bar: over our taller menu bar that area took the tap on our Control
// Center icon, which opened Apple's list of the apps instead of closing Control Center (1.8.0 regression iPad 2, finding 3; 1.8.1 item 12). While
// the panel shows, a touch over our bar is the header's own (a tap outside it, as without the indicator); a touch on the indicator itself below the
// bar stays the indicator's. The indicator: 15's -sensorStatusView, 16 / 17's compact attribution control (DMCCPSensorNow's reads).
static UIView *DMCCPHeaderHit(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    UIView *r = o_DMCCPHeaderHit(self, _cmd, p, e);
    if (!r || r == self || !gCCPOn || !((UIView *)gCCPHost).superview) return r;
    UIView *sv = DMCCTypes(self, @"sensorStatusView", "@16@0:8") ? DMCCGet(self, @"sensorStatusView") : DMCCPIvarObject(self, "_compactSensorAttributionControl");
    if (![sv isKindOfClass:[UIView class]] || ![r isDescendantOfView:sv]) return r;
    UIView *top = gCCPOverlay.viewIfLoaded;   // (the overlay's space: the screen's, where our bar's height counts from its top)
    return MSBDCCOverOurBar([(UIView *)self convertPoint:p toView:top].y, DMMenuBarHeight()) ? self : r;
}
static void DMCCPHeaderBarAway(void) {   // (at once, before Apple's next step: Apple's own setter, so the hook above never takes our 0 for Apple's)
    UIView *hp = DMCCPIvarObject(gCCPOverlay, "_headerPocketView");
    if (!gCCPHaveSensor || !o_DMCCPHeaderBarAlpha || ![hp isKindOfClass:[UIView class]] || !DMCCTypes(hp, @"statusBarAlpha", "d16@0:8")) return;
    MSBDCCApple k = DMCCPAppleBarOf(hp);
    if (!k.kept) {   // (Apple's own value now -- once kept, what the header has is ours)
        MSBDCCKeepBefore(&k, ((double (*)(id, SEL))objc_msgSend)(hp, NSSelectorFromString(@"statusBarAlpha")));
        DMCCPAppleBarSet(hp, k);
    }
    o_DMCCPHeaderBarAlpha(hp, NSSelectorFromString(@"setStatusBarAlpha:"), 0.0);
}
// The panel's frame for a width and a content height: under our bar at the screen's side (CCLayout.h), below Apple's sensor indicator while that
// shows over the panel's column.
// (Settings > Dock > Position: beside a Dock at that side of the screen it keeps out of the Dock as the Today panel and the banners do, its edge on the Dock's side
//  10 pt inside the desktop -- it lay over a Right Dock's upper half, M1 F3 / 17.5 F2, 1.8.2.2; at the bottom and on a TV as before. The span it was laid out in is
//  kept, and a presentation after the Dock moved or changed lays it out again: DMCCPanelWillPresent)
static MSBDPanelSpan DMCCPSpanNow(void) {
    UIView *host = (UIView *)gCCPHost; CGSize screen = host.bounds.size;   // (the host: full screen, below)
    int side = (!host.window || host.window.screen == [UIScreen mainScreen]) && CGSizeEqualToSize(screen, [UIScreen mainScreen].bounds.size) ? DMDockSideNow(screen) : MSBDDockBottom;
    return MSBDDockSideSpanWithin(screen.width, side, side ? DMUsableArea() : CGRectNull, kMSBDCCSideMargin);
}
static MSBDPanelSpan gCCPLaidSpan = { -1.0, -1.0 };
static CGRect DMCCPFrame(CGFloat width, CGFloat contentH) {
    CGRect s = gCCPSensor; CGSize screen = ((UIView *)gCCPHost).bounds.size;   // (the host: full screen, below)
    MSBDPanelSpan span = DMCCPSpanNow();
    return MSBDCCPanelFrameUnderWithin(screen.width, screen.height, DMMenuBarHeight(), width, contentH, DMCCPRTL(), s.origin.x, s.origin.y, s.size.width, s.size.height, span.lo, span.hi);
}

// ---- our views -----------------------------------------------------------------------------------------------------------------------------
// The panel's controller: Apple's container controllers become ITS children while their views are in its view (rule 1). Appearance stays
// Apple's: its grid forwards it to its modules by hand from its own table (-childViewControllersForAppearancePropagation), so this one forwards
// nothing.
// It is the overlay's last child (DMCCPEnsurePanel adds it after Apple's grid), and modules made for Apple's Control Center take that child for
// Apple's grid: Uptime's Module Size control saves the size, then sends Apple's -_updateModuleControllers, unchecked, to its expanded view's
// presentingViewController.childViewControllers.lastObject (Apple's overlay's), so Apple's grid reads the modules' sizes again (CCSupport's
// runtime ones). Ours did not answer it: "unrecognized selector", SpringBoard aborted, twice in a row, Safe Mode (M1 15.6.1, 1.8.2;
// plans/v1821-uptime.md). So it answers there as Apple's grid: that call goes on to Apple's grid and the panel is laid out at Apple's new sizes
// (the tile's new size at once, as on stock), and a call only Apple's grid answers goes to it (one no one answers still raises).
@interface DMCCPPanelController : UIViewController
@end
@implementation DMCCPPanelController
- (BOOL)shouldAutomaticallyForwardAppearanceMethods { return NO; }
- (void)_updateModuleControllers {
    UIViewController *g = gCCPGrid;
    BOOL apple = gCCPHaveUpdate && g && DMCCTypes(g, @"_updateModuleControllers", "v16@0:8");
    if (apple) ((void (*)(id, SEL))objc_msgSend)(g, _cmd);
    DMLog([NSString stringWithFormat:@"[ccpanel] a module asked for Apple's grid's update (-_updateModuleControllers): %@", apple ? @"passed on to it" : @"not on this iPadOS"]);
    DMCCPLayout(@"a module's size changed");   // (an expanded module's own place too: Apple's close goes to its new frame, DMCCPCompact)
}
- (id)forwardingTargetForSelector:(SEL)s {
    // (only Apple's grid's own questions and actions: a setter of its (-setDelegate:, -setModuleCollectionView: ...) sent to us by a module that took us for
    //  the grid would rewire Apple's grid quietly, so it raises as before. Code review 1.8.2.1, 1)
    UIViewController *g = gCCPGrid;
    return g && ![NSStringFromSelector(s) hasPrefix:@"set"] && [g respondsToSelector:s] ? g : [super forwardingTargetForSelector:s];
}
@end
// The host: full screen on top of Apple's views. A touch outside the panel is not ours (Apple's grid and header take it: a tap outside, a swipe
// up). With Apple's backdrop hidden, a fully transparent SpringBoard region over an app sent the touch to the app (and the tap did not close
// Control Center): its layer is hit-tested as opaque, which routes the touch here -- the render server goes by that, not by a fill (the 2 % tint
// our menus use cost every opening 3-4 long frames on iPadOS 18, P5 spike, 3 Nov; no fill on 15-17 too: DMCCPMakeViews). While one of Apple's
// modules is expanded, nothing of the panel takes a touch (the expanded view and Apple's dismissal have them).
@interface DMCCPHostView : UIView
@end
@implementation DMCCPHostView {
    CGSize _laidFor;
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (gCCPExpanded) return nil;
    UIView *hit = [super hitTest:p withEvent:e];
    return hit == self ? nil : hit;
}
- (void)layoutSubviews {   // (a turn, the overlay's first size: the panel laid out again; nothing when the size did not change)
    [super layoutSubviews];
    if (CGSizeEqualToSize(self.bounds.size, _laidFor)) return;
    _laidFor = self.bounds.size;
    DMCCPLayout(@"its screen's size");
    if (gCCPHaveSensor && gCCPShown) dispatch_async(dispatch_get_main_queue(), ^{ DMCCPSensorLook(@"its screen's size", NO); });   // (Apple's indicator's place after the turn)
}
@end
// The panel: our material, the scrolling content (our tiles, Apple's adopted containers), the detail page when one is open, and the swipe up
// that hands over to Apple's own dismissal pan (-_handleDismissalPanGestureRecognizer: with our recognizer: Apple's handler reads only its state,
// translation and velocity, 15.6.1). Like Apple's own dismissal pans it waits for the modules' own blocking gestures (a slider's drag stays the
// slider's: -topLevelBlockingGestureRecognizers, as Apple's -_setupPanGestureFailureRequirements uses them) and only starts once Control Center is
// presented, upwards.
@interface DMCCPPanelView : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIPanGestureRecognizer *swipe;
@end
static void DMCCPanelDismiss(void);
@implementation DMCCPPanelView
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.accessibilityIdentifier = @"MSBDControlCenterPanel";
        self.layer.shadowColor = [[UIColor blackColor] CGColor];
        self.layer.shadowOpacity = 0.25; self.layer.shadowRadius = 18.0; self.layer.shadowOffset = CGSizeMake(0, 8);
        _swipe = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_swipe:)];
        _swipe.maximumNumberOfTouches = 1; _swipe.delegate = self;
        [self addGestureRecognizer:_swipe];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    gCCPMaterial.frame = b;
    if (gCCPScroll.superview == self) gCCPScroll.frame = b;
    if (gCCPDetail.superview == self) DMCCPPlace(gCCPDetail, b, gCCPSize);   // (an open page: laid out at size 1, drawn at the panel's size)
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:gCCPMaterial.layer.cornerRadius].CGPath;
}
- (BOOL)accessibilityPerformEscape {   // (VoiceOver's escape: a detail page goes back, else Control Center closes -- as Esc does)
    if (gCCPDetail) DMCCPanelCloseDetail(YES);
    else DMCCPanelDismiss();
    return YES;
}
- (void)dm_swipe:(UIPanGestureRecognizer *)g {
    UIViewController *ov = gCCPOverlay;
    if (!ov || !DMCCTypes(ov, @"_handleDismissalPanGestureRecognizer:", "v24@0:8@16")) return;
    if (g.state == UIGestureRecognizerStateBegan) DMLog(@"[ccpanel] a swipe up on the panel: handed to Apple's dismissal");
    ((void (*)(id, SEL, id))objc_msgSend)(ov, NSSelectorFromString(@"_handleDismissalPanGestureRecognizer:"), g);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g != _swipe) return YES;
    if (gCCPDetail || gCCPExpanded) return NO;   // (a detail page keeps its own touches; an expanded module is Apple's)
    long long st = DMCCPPresentationState();
    if (st == 0 || st == 3 || st < 0) return NO;   // (as Apple's own dismissal tap: not closed, not already going away)
    CGPoint v = [_swipe velocityInView:self];
    return v.y < 0 && fabs(v.y) > fabs(v.x);
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)other {
    if (g != _swipe) return NO;
    if ([gCCPBlocking containsObject:other]) return YES;   // (Apple's modules' own: a slider drag)
    return other == gCCPScroll.panGestureRecognizer && gCCPScroll.scrollEnabled;   // (a panel taller than the room scrolls first)
}
@end

// The panel's content. When it scrolls (taller than the room), its pan waits for the modules' own blocking gestures (a slider's drag stays the
// slider's), as Apple's own Control Center scroll view does (-_setupPanGestureFailureRequirements). (The scroll view is its pan's delegate.)
@interface DMCCPScrollView : UIScrollView
@end
@implementation DMCCPScrollView
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)other {
    if (g == self.panGestureRecognizer && [gCCPBlocking containsObject:other]) return YES;
    if (![UIScrollView instancesRespondToSelector:_cmd]) return NO;
    struct objc_super sup = { self, [UIScrollView class] };
    return ((BOOL (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(&sup, _cmd, g, other);
}
@end

// ---- placeholders (until P3's Mac tiles) ---------------------------------------------------------------------------------------------------
// An empty Mac-style tile: a rounded platter, a symbol and a title. A tap opens the Apple module it stands for, expanded, out of this tile (the
// module's container is adopted and hidden at this tile's frame): nothing is lost meanwhile.
@interface DMCCPPlaceholderTile : NSObject <DMCCTile>
- (instancetype)initWithRole:(int)role tileID:(NSString *)tid title:(NSString *)title symbol:(NSString *)symbol module:(NSString *)mid;
@end
static BOOL DMCCPanelExpandModule(NSString *mid);
static void DMCCPanelOpenDetail(id<DMCCTile> tile);
static void DMCC18PageOpen(id<DMCCTile> tile);   // (iPadOS 18: CC18Tiles.h)
@implementation DMCCPPlaceholderTile {
    int _role; NSString *_id, *_title, *_symbol, *_module;
    UIView *_view; UIImageView *_icon; UILabel *_label;
}
- (instancetype)initWithRole:(int)role tileID:(NSString *)tid title:(NSString *)title symbol:(NSString *)symbol module:(NSString *)mid {
    if ((self = [super init])) { _role = role; _id = tid; _title = title; _symbol = symbol; _module = mid; }
    return self;
}
- (int)tileRole { return _role; }
- (NSString *)tileID { return _id; }
- (UIView *)tileView {
    if (_view) return _view;
    _view = [UIView new];
    _view.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.10] : [UIColor colorWithWhite:0.0 alpha:0.05];
    }];
    _view.layer.cornerCurve = kCACornerCurveContinuous;
    _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:_symbol]];
    _icon.tintColor = [UIColor labelColor]; _icon.contentMode = UIViewContentModeScaleAspectFit;
    _label = [UILabel new]; _label.text = _title; _label.textColor = [UIColor labelColor]; _label.textAlignment = NSTextAlignmentLeft;
    [_view addSubview:_icon]; [_view addSubview:_label];
    _view.isAccessibilityElement = YES; _view.accessibilityLabel = _title; _view.accessibilityTraits = UIAccessibilityTraitButton;
    _view.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;   // (our content stays English, left to right: our menus' rule)
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tapped:)];
    [_view addGestureRecognizer:t];
    return _view;
}
- (void)tileLayoutInBounds:(CGRect)b scale:(CGFloat)scale {   // (at the panel's size, gCCPSize, as the Mac tiles)
    CGFloat z = gCCPSize > 0.0 && gCCPSize <= 1.0 ? gCCPSize : 1.0;
    _view.layer.cornerRadius = MIN(18.0, round(gCCPMetrics.unit * 0.26)) * z;
    CGFloat sym = round(17.0 * scale) * z, pad = 12.0 * z;
    _label.font = [UIFont systemFontOfSize:13.0 * scale * z weight:UIFontWeightSemibold];
    _icon.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:sym weight:UIImageSymbolWeightSemibold];
    _icon.frame = CGRectMake(pad, (b.size.height > 100 ? pad : (b.size.height - sym - 4) / 2.0), sym + 4, sym + 4);
    CGFloat lx = CGRectGetMaxX(_icon.frame) + 8.0;
    _label.frame = CGRectMake(lx, _icon.frame.origin.y, MAX(0, b.size.width - lx - pad), sym + 4);
}
- (void)dm_tapped:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    BOOL opened = _module && DMCCPanelExpandModule(_module);
    DMLog([NSString stringWithFormat:@"[ccpanel] placeholder %@ tapped: %@", _id, opened ? [NSString stringWithFormat:@"Apple's %@ opened from it", _module] : @"nothing to open"]);
}
- (UIView *)tileDetailViewForWidth:(CGFloat)width {   // (the detail page's mechanism, for P3: an empty page with its title)
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, width, 120)];
    l.text = _title; l.textAlignment = NSTextAlignmentCenter; l.textColor = [UIColor secondaryLabelColor];
    l.font = [UIFont systemFontOfSize:14.0 * DMCCPScale()];
    return l;
}
- (NSString *)tileDetailTitle { return _title; }
@end
static void DMCCPAddPlaceholders(void) {
    if (gCCPTiles.count >= 4) return;
    BOOL have[MSBDCCRoleTileNowPlaying + 1] = { NO };
    for (id<DMCCTile> t in gCCPTiles) { int r = [t tileRole]; if (r >= 0 && r <= MSBDCCRoleTileNowPlaying) have[r] = YES; }
    if (!have[MSBDCCRoleTileConnectivity]) [gCCPTiles addObject:[[DMCCPPlaceholderTile alloc] initWithRole:MSBDCCRoleTileConnectivity tileID:@"mac.connectivity" title:@"Wi-Fi" symbol:@"wifi" module:@"com.apple.control-center.ConnectivityModule"]];
    if (!have[MSBDCCRoleTileDisplay]) [gCCPTiles addObject:[[DMCCPPlaceholderTile alloc] initWithRole:MSBDCCRoleTileDisplay tileID:@"mac.display" title:@"Display" symbol:@"sun.max.fill" module:@"com.apple.control-center.DisplayModule"]];
    if (!have[MSBDCCRoleTileSound]) [gCCPTiles addObject:[[DMCCPPlaceholderTile alloc] initWithRole:MSBDCCRoleTileSound tileID:@"mac.sound" title:@"Sound" symbol:@"speaker.wave.2.fill" module:@"com.apple.mediaremote.controlcenter.audio"]];
    if (!have[MSBDCCRoleTileNowPlaying]) [gCCPTiles addObject:[[DMCCPPlaceholderTile alloc] initWithRole:MSBDCCRoleTileNowPlaying tileID:@"mac.nowplaying" title:@"Not Playing" symbol:@"play.fill" module:@"com.apple.mediaremote.controlcenter.nowplaying"]];
}
// A tile's own drag (a slider's): one of the panel's blocking gestures -- the swipe up and the content's scroll wait for it, as for Apple's modules.
static void DMCCPanelAddBlocking(UIGestureRecognizer *g) { if (g) { if (!gCCPBlocking) gCCPBlocking = [NSHashTable weakObjectsHashTable]; [gCCPBlocking addObject:g]; } }
// P3's way in: a tile of a role (or of an identifier) replaces the one there (its view moves into the panel; the layout runs once). One without
// an identifier or a view is not taken (the layout keys its frame by the identifier).
__attribute__((unused)) static void DMCCPanelAddTile(id<DMCCTile> tile) {
    NSString *tid = [tile tileID];
    if (![tid isKindOfClass:[NSString class]] || !tid.length || ![[tile tileView] isKindOfClass:[UIView class]]) { DMLog(@"[ccpanel] a tile without an identifier or a view: not added"); return; }
    if (!gCCPTiles) gCCPTiles = [NSMutableArray array];
    for (NSUInteger i = 0; i < gCCPTiles.count; i++) if ([gCCPTiles[i] tileRole] == [tile tileRole] || [[gCCPTiles[i] tileID] isEqual:tid]) { [[gCCPTiles[i] tileView] removeFromSuperview]; [gCCPTiles removeObjectAtIndex:i]; i--; }
    [gCCPTiles addObject:tile];
    if (gCCPScroll) { [gCCPScroll addSubview:[tile tileView]]; DMCCPLayout(@"a tile added"); }
}

// ---- building it ---------------------------------------------------------------------------------------------------------------------------
// Behind one of Apple's modules opened expanded: a backdrop of ours over the whole screen, of Apple's own Control Center material where this
// iPadOS has it (+[CCUIControlCenterMaterialView _controlCenterBackgroundRecipe] for +[MTMaterialView materialViewWithRecipe:]), else a dark blur.
// It lies in our host under the panel: Apple presents expanded views above the overlay's view (a transition view of their own, 17.5.1), so it is
// behind them. Transparent otherwise (nothing drawn).
static UIView *DMCCPMakeDim(void) {
    Class mt = objc_getClass("MTMaterialView"), cc = objc_getClass("CCUIControlCenterMaterialView");
    UIView *v = nil;
    if (mt && cc && DMCCTypes(cc, @"_controlCenterBackgroundRecipe", "q16@0:8") && DMCCTypes(mt, @"materialViewWithRecipe:", "@24@0:8q16")) {
        long long recipe = ((long long (*)(id, SEL))objc_msgSend)((id)cc, NSSelectorFromString(@"_controlCenterBackgroundRecipe"));
        id m = ((id (*)(id, SEL, long long))objc_msgSend)((id)mt, NSSelectorFromString(@"materialViewWithRecipe:"), recipe);
        if ([m isKindOfClass:[UIView class]]) v = m;
    }
    if (!v) v = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    DMLog([NSString stringWithFormat:@"[ccpanel] our backdrop: %@", NSStringFromClass([v class])]);
    v.userInteractionEnabled = NO;
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.alpha = 0.0;
    return v;
}
static void DMCCPMakeViews(void) {
    if (gCCPVC) return;
    gCCPContainers = [NSMutableDictionary dictionary]; gCCPFrames = [NSMutableDictionary dictionary]; gCCPHidden = [NSMutableSet set];
    gCCPByVC = [NSMapTable weakToStrongObjectsMapTable]; gCCPVCOf = [NSMapTable strongToWeakObjectsMapTable]; gCCPOrder = [NSMutableArray array];
    gCCPBlocking = [NSHashTable weakObjectsHashTable];
    if (!gCCPTiles) gCCPTiles = [NSMutableArray array];
    gCCPVC = [DMCCPPanelController new];
    gCCPHost = [[DMCCPHostView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    gCCPHost.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    gCCPHost.backgroundColor = [UIColor clearColor];   // (no fill: the opaque hit-testing below routes a touch here, DMCCPHostView)
    SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
    if ([gCCPHost.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(gCCPHost.layer, opaque, YES);
    gCCPHost.alpha = 0.0;   // (Apple's presentation brings it in: DMCCPBatch / DMCCPUpdate)
    gCCPVC.view = gCCPHost;
    gCCPDim = DMCCPMakeDim();
    gCCPDim.frame = gCCPHost.bounds;
    [gCCPHost addSubview:gCCPDim];
    gCCPPanel = [[DMCCPPanelView alloc] initWithFrame:CGRectMake(0, 0, 345, 200)];
    gCCPMaterial = DMMakeBlur(22.0);   // (our menus' material, rounded as macOS's Control Center)
    gCCPMaterial.userInteractionEnabled = NO;
    [gCCPPanel addSubview:gCCPMaterial];
    gCCPScroll = [DMCCPScrollView new];
    gCCPScroll.backgroundColor = [UIColor clearColor]; gCCPScroll.clipsToBounds = YES; gCCPScroll.layer.cornerRadius = 22.0; gCCPScroll.layer.cornerCurve = kCACornerCurveContinuous;
    gCCPScroll.showsHorizontalScrollIndicator = NO; gCCPScroll.alwaysBounceVertical = NO; gCCPScroll.scrollEnabled = NO;
    gCCPScroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [gCCPPanel addSubview:gCCPScroll];
    [gCCPHost addSubview:gCCPPanel];
    DMCCTMakeTiles();   // (our Mac tiles, CCTiles.h; a role none of them took gets its placeholder)
    DMCCPAddPlaceholders();
    for (id<DMCCTile> t in gCCPTiles) [gCCPScroll addSubview:[t tileView]];
}
// Our controller under Apple's overlay controller, our host on top of its views (made once; joins again if its view was made again).
static void DMCCPEnsurePanel(UIViewController *overlay) {
    if (!overlay || !overlay.isViewLoaded) return;
    DMCCPMakeViews();
    @try {
        if (gCCPVC.parentViewController != overlay) {
            if (gCCPVC.parentViewController) { [gCCPVC willMoveToParentViewController:nil]; [gCCPVC removeFromParentViewController]; }
            [overlay addChildViewController:gCCPVC];
            [overlay.view addSubview:gCCPHost];
            [gCCPVC didMoveToParentViewController:overlay];
        } else if (gCCPHost.superview != overlay.view) [overlay.view addSubview:gCCPHost];
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ccpanel] our controller could not join %@: %@", NSStringFromClass([overlay class]), e.reason]); }
    gCCPHost.frame = overlay.view.bounds;
    if (overlay.view.subviews.lastObject != gCCPHost) [overlay.view bringSubviewToFront:gCCPHost];
    gCCPOverlay = overlay;
}
// Apple's presented look on an adopted container: a container Apple has presented and put away keeps its dismissal's look as its own values --
// the container view moved toward the status bar (its transform), its inner wrapper transparent -- until Apple's next presentation sets them
// again, and Apple's presentation only walks its own grid: every tile was invisible in our panel after iPadOS's look had shown once and Mac was
// chosen again (17.5.1, p01: the transform and an alpha of 0 read on each container). The views from the container view down to its
// controller's view get what Apple's presentation leaves them at, once Control Center is presented: no transform, opaque. Apple's own values
// are kept (DMCCPAppleKeep) and handed back with iPadOS's look: Apple's next presentation animates from its own dismissal's look, as on stock
// (a presentation without a finger goes to its presented state in one animated step, from what the views have: -presentAnimated:
// withCompletionHandler:'s block, 15.6.1).
// One adopted container as Apple had it, for DMCCPGiveBack: the view it was in and the views before it there (put back in the reverse order of the
// moves, each right after the last of those that is back: Apple's order whole again, CCGiveBack.h MSBDCCPutBackAt), its hidden flag, and each
// transform and alpha DMCCPPresentedLook replaced on its views (Apple's last dismissal's look, or as Apple built them).
@interface DMCCPAppleKeep : NSObject
@property (nonatomic, weak) UIView *cv, *home;
@property (nonatomic, weak) UIViewController *vc;
@property (nonatomic, strong) NSPointerArray *before;   // (weak: Apple's views, and containers ours took later)
@property (nonatomic) BOOL hidden;
@property (nonatomic, strong) NSMapTable<UIView *, NSValue *> *transforms;   // (weak keys: Apple's views)
@property (nonatomic, strong) NSMapTable<UIView *, NSNumber *> *alphas;
@end
@implementation DMCCPAppleKeep
@end
static DMCCPAppleKeep *DMCCPAppleKeepOf(UIView *cv) {
    if (cv) for (DMCCPAppleKeep *k in gCCPAppleKeeps) if (k.cv == cv) return k;
    return nil;
}
static void DMCCPAppleKeepDrop(UIView *cv) { DMCCPAppleKeep *k = DMCCPAppleKeepOf(cv); if (k) [gCCPAppleKeeps removeObjectIdenticalTo:k]; }
static void DMCCPPresentedLook(UIView *cv, UIViewController *containerVC, DMCCPAppleKeep *keep) {
    UIView *inner = containerVC.viewIfLoaded;
    if (!cv || ![inner isDescendantOfView:cv]) return;
    for (UIView *v = inner.superview; v; v = v.superview) {
        if (!CGAffineTransformIsIdentity(v.transform)) {
            if (keep && ![keep.transforms objectForKey:v]) [keep.transforms setObject:[NSValue valueWithCGAffineTransform:v.transform] forKey:v];
            v.transform = CGAffineTransformIdentity;
        }
        if (v.alpha != 1.0) {
            if (keep && ![keep.alphas objectForKey:v]) [keep.alphas setObject:@(v.alpha) forKey:v];
            v.alpha = 1.0;
        }
        if (v == cv) break;
    }
}
// Apple's own transform and alpha on a container's views again, where they are still the ones DMCCPPresentedLook set (else Apple set its own since).
static void DMCCPAppleLookBack(DMCCPAppleKeep *k) {
    for (UIView *v in k.transforms.keyEnumerator.allObjects) if (CGAffineTransformIsIdentity(v.transform)) v.transform = [[k.transforms objectForKey:v] CGAffineTransformValue];
    for (UIView *v in k.alphas.keyEnumerator.allObjects) if (MSBDCCStillOurs(v.alpha, 1.0)) v.alpha = [[k.alphas objectForKey:v] doubleValue];
}
// One of Apple's containers into our panel, with its controller (rule 1), as Apple built it (or, when Mac was chosen while running, as it was).
static void DMCCPAdopt(UIViewController *overlay, UIViewController *grid, UIViewController *containerVC, NSString *why) {
    CFTimeInterval t0 = CACurrentMediaTime();
    NSString *mid = DMCCPModuleID(containerVC);
    UIView *cv = nil;
    if (mid && DMCCTypes(grid, @"moduleViewForIdentifier:", "@24@0:8@16")) {   // (the grid's own table: the same view -compactModeFrame... reads)
        id v = ((id (*)(id, SEL, id))objc_msgSend)(grid, NSSelectorFromString(@"moduleViewForIdentifier:"), mid);
        if ([v isKindOfClass:objc_getClass(kDMCCPContainerView)]) cv = v;
    }
    if (!cv) for (UIView *v = containerVC.viewIfLoaded.superview; v; v = v.superview) if ([v isKindOfClass:objc_getClass(kDMCCPContainerView)]) { cv = v; break; }
    if (!mid || !cv) { DMLog([NSString stringWithFormat:@"[ccpanel] NOT adopted (%@): %@, identifier %@, container view %@ -- it stays in Apple's grid", why, NSStringFromClass([containerVC class]), mid, cv]); return; }
    gCCPGrid = grid;
    DMCCPEnsurePanel(overlay);
    if (!gCCPVC || gCCPVC.parentViewController != overlay) return;
    // Rule 1, the view first and then its controller: UIKit adds a child only under the controller its view is already in (with the controller
    // first, every add threw "child view controller ... should have parent view controller ... but requested parent is ...", 17.5.1 p09). A
    // controller that cannot move takes its view back to Apple's grid, where it was, so the two are never apart (the cc03 abort).
    UIView *home = cv.superview;
    NSArray<UIView *> *before = home.subviews;   // (Apple's views as Apple has them: what the give-back puts this one back after)
    NSUInteger at = home ? [before indexOfObjectIdenticalTo:cv] : NSNotFound;
    BOOL appleHidden = cv.hidden;
    [gCCPScroll insertSubview:cv atIndex:0];   // (under our tiles: a hidden stand-in never covers the tile it stands under)
    @try {
        if (containerVC.parentViewController != gCCPVC) {
            [containerVC willMoveToParentViewController:nil];
            [containerVC removeFromParentViewController];
            [gCCPVC addChildViewController:containerVC];
            [containerVC didMoveToParentViewController:gCCPVC];
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ccpanel] %@: its controller could not move to ours (%@)", mid, e.reason]); }
    if (containerVC.parentViewController != gCCPVC) {
        if (home) { if (at < home.subviews.count) [home insertSubview:cv atIndex:at]; else [home addSubview:cv]; } else [cv removeFromSuperview];
        if (!containerVC.parentViewController) { @try { [grid addChildViewController:containerVC]; [containerVC didMoveToParentViewController:grid]; } @catch (NSException *e) {} }
        DMLog([NSString stringWithFormat:@"[ccpanel] NOT adopted (%@): %@ stays in Apple's grid (its controller is %@'s)", why, mid, NSStringFromClass([containerVC.parentViewController class])]);
        return;
    }
    UIView *old = gCCPContainers[mid];
    if (old && old != cv) {   // (a new container for a module whose old one Apple did not tell us it removed: the old one out of our panel)
        UIViewController *oldVC = [gCCPVCOf objectForKey:mid];
        if (old.superview == gCCPScroll) [old removeFromSuperview];
        if (oldVC && oldVC != containerVC) {
            if (oldVC.parentViewController == gCCPVC) { [oldVC willMoveToParentViewController:nil]; [oldVC removeFromParentViewController]; }
            [gCCPByVC removeObjectForKey:oldVC];
        }
        DMCCPAppleKeepDrop(old);   // (Apple's grid never gets it back)
        DMLog([NSString stringWithFormat:@"[ccpanel] %@: a new container in place of the old one", mid]);
    }
    // Apple's own, for the give-back: where it was among Apple's views, its hidden flag (a container already ours keeps what its first move kept).
    DMCCPAppleKeep *keep = DMCCPAppleKeepOf(cv);
    if (!keep && home && home != gCCPScroll) {
        keep = [DMCCPAppleKeep new];
        keep.cv = cv; keep.vc = containerVC; keep.home = home; keep.hidden = appleHidden;
        keep.before = [NSPointerArray weakObjectsPointerArray];
        for (NSUInteger i = 0; at != NSNotFound && i < at && i < before.count; i++) [keep.before addPointer:(__bridge void *)before[i]];
        keep.transforms = [NSMapTable weakToStrongObjectsMapTable]; keep.alphas = [NSMapTable weakToStrongObjectsMapTable];
        if (!gCCPAppleKeeps) gCCPAppleKeeps = [NSMutableArray array];
        [gCCPAppleKeeps addObject:keep];
    }
    DMCCPPresentedLook(cv, containerVC, keep);   // (before our layout sets its frame: a frame under a transform is not what it says)
    gCCPContainers[mid] = cv;
    [gCCPByVC setObject:mid forKey:containerVC];
    [gCCPVCOf setObject:containerVC forKey:mid];
    if (![gCCPOrder containsObject:mid]) [gCCPOrder addObject:mid];
    if (gCCPHaveBlocking && DMCCTypes(containerVC, @"topLevelBlockingGestureRecognizers", "@16@0:8")) {
        NSArray *b = ((id (*)(id, SEL))objc_msgSend)(containerVC, NSSelectorFromString(@"topLevelBlockingGestureRecognizers"));
        if ([b isKindOfClass:[NSArray class]]) for (id r in b) if ([r isKindOfClass:[UIGestureRecognizer class]]) [gCCPBlocking addObject:r];
    }
    double ms = (CACurrentMediaTime() - t0) * 1000.0; gCCPBuildMs += ms;
    DMLog([NSString stringWithFormat:@"[ccpanel] adopted %@ (%@, %.2f ms)", mid, why, ms]);
}
// Laid out once Apple's own sizes are current: 0.4 s after the last module Apple built (its position providers are updated after the modules are
// made: at adoption RAM & CPU's CCSupport size was not known yet, spike), and laid out right away while Control Center is hidden, so the first
// pull finds every tile in place.
// One layout after Apple's adds of one pass (it adds every module of a build or a list change in one turn of the main run loop): once, not per
// module.
static void DMCCPLayout(NSString *why);
static BOOL gCCPLayoutSoon = NO;
static void DMCCPLayoutSoon(void) {
    if (gCCPLayoutSoon) return;
    gCCPLayoutSoon = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ gCCPLayoutSoon = NO; DMCCPLayout(@"modules added"); });
}
static unsigned gCCPSettleGen = 0;
static void DMCCPSettleSoon(void) {
    unsigned gen = ++gCCPSettleGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gen != gCCPSettleGen || !gCCPOn || !gCCPPanel) return;
        CFTimeInterval t0 = CACurrentMediaTime();
        DMCCPLayout(@"settled");
        BOOL hidden = !gCCPHost.window || gCCPHost.window.hidden;
        if (hidden) { [gCCPHost layoutIfNeeded]; [gCCPPanel layoutIfNeeded]; for (UIView *v in gCCPScroll.subviews) { [v setNeedsLayout]; [v layoutIfNeeded]; } }
        double ms = (CACurrentMediaTime() - t0) * 1000.0; gCCPBuildMs += ms;
        DMLog([NSString stringWithFormat:@"[ccpanel] settled: %lu modules, %lu tiles laid out %@ in %.2f ms (ours in Apple's build %.2f ms in all)", (unsigned long)gCCPContainers.count,
            (unsigned long)gCCPTiles.count, hidden ? @"while hidden" : @"on screen", ms, gCCPBuildMs]);
        // The tiles read their states once now, hidden: the first reads after a start are slow ones (the iPad 2, 16.7.7: Connectivity's 7-8 ms,
        // Bluetooth's alone 2.5-5, the first presentation's 14-16 ms in all, later ones 1-5 ms; P4), and the first pull should not pay them.
        // Each presentation still reads them (tileWillPresent): this only warms what they read.
        static BOOL warmed = NO;
        if (!warmed && hidden) {
            warmed = YES;
            CFTimeInterval tw = CACurrentMediaTime();
            for (id<DMCCTile> t in gCCPTiles) if ([(id)t respondsToSelector:@selector(tileWillPresent)]) [t tileWillPresent];
            DMLog([NSString stringWithFormat:@"[ccpanel] the tiles' first reads done while hidden: %.2f ms", (CACurrentMediaTime() - tw) * 1000.0]);
        }
    });
}
// The window engine for Apple's Stage Manager spot (CCLayout.h MSBDCCLeftOut): another engine of ours (Aerial, Zetsu, MilkyWay: our Stage Manager
// guard holds that button then), the Stage Manager engine, or none of ours (windowing off: iPadOS's own Stage Manager is the user's).
static int DMCCPEngineKind(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccp-engine-other")) return kMSBDCCEngineOther;   // (tests: as with Aerial, Zetsu or MilkyWay, without switching the user's engine)
#endif
    if (!DMWindowingEnabled()) return kMSBDCCEngineNone;
    if (DMSMEnginePicked()) return kMSBDCCEngineStageManager;
    return DMActiveEngine() != DMEngineNone || DMPlainEngineLoaded() ? kMSBDCCEngineOther : kMSBDCCEngineNone;
}
// The layout: Apple's sizes and pitch in, CCLayout.h's frames out, the views put there. Never during a pull: at build, at a turn, at a module
// list change, at a presentation only when something changed while closed (the bar's height, the user's order; Apple's sensor indicator, read in
// the presentation's first step, before anything shows).
static CGFloat gCCPLaidBar = 0;
static NSString *gCCPLaidSizes;    // (Apple's size of each module at the last layout, in its order: DMCCPSizesNow)
static BOOL gCCPLaidSkipped = NO;  // (a container was Apple's at the last layout -- expanded --: laid out again when it is back)
static NSString *DMCCPSizesNow(void) {
    NSMutableString *sig = [NSMutableString string];
    for (NSString *mid in gCCPOrder) { if (!gCCPContainers[mid]) continue; int w = 0, h = 0; DMCCPAppleSize(mid, &w, &h); [sig appendFormat:@"%d.%d,", w, h]; }
    return sig;
}
// The panel's tiles for CCLayout.h: Apple's adopted containers in the user's order at Apple's sizes, then our Mac tiles. items: room for every
// module and tile; ids (optional): each item's module identifier or tile; sig (optional): Apple's sizes in order (DMCCPSizesNow's form).
static int DMCCPFillItems(MSBDCCItem *items, NSMutableArray *ids, NSMutableString *sig) {
    int k = 0;
    for (NSString *mid in gCCPOrder) {
        if (!gCCPContainers[mid]) continue;
        MSBDCCItem *it = &items[k];
        it->role = MSBDCCRoleForModule(mid.UTF8String, &it->standsFor, &it->firstRow);
        it->order = k; it->w = it->h = 1;
        it->leftOut = MSBDCCLeftOut(it->role, gCCPEngine);
        int w = 0, h = 0;
        if (DMCCPAppleSize(mid, &w, &h)) { it->w = w; it->h = h; }
        [sig appendFormat:@"%d.%d,", w, h];
        [ids addObject:mid]; k++;
    }
    for (id<DMCCTile> t in gCCPTiles) {
        if (![[t tileID] isKindOfClass:[NSString class]]) continue;   // (DMCCPanelAddTile takes none such; one that lost its identifier is left out)
        MSBDCCItem *it = &items[k]; it->role = [t tileRole]; it->order = -1; it->w = it->h = 1; [ids addObject:t]; k++;
    }
    return k;
}
// Apple's container at its frame in the panel: at size 1 the frame itself; smaller, Apple's own size drawn at the panel's size (CCLayout.h
// MSBDCCPlaceAt: its bounds Apple's, a scale about its middle) -- the module lays itself out as Apple made it, a touch goes through the scale, and
// its expanded view grows out of the place it shows at (-compactModeFrame..., DMCCPCompact: the frame at the size).
static void DMCCPPlace(UIView *cv, CGRect f, double size) {
    if (size >= 0.999) {
        if (!CGAffineTransformIsIdentity(cv.transform)) cv.transform = CGAffineTransformIdentity;
        if (!CGRectEqualToRect(cv.frame, f)) cv.frame = f;
        return;
    }
    MSBDCCPlaced p = MSBDCCPlaceAt(f, size);
    CGAffineTransform t = CGAffineTransformMakeScale(p.scale, p.scale);
    if (!CGRectEqualToRect(cv.bounds, p.bounds)) cv.bounds = p.bounds;
    if (!CGPointEqualToPoint(cv.center, p.center)) cv.center = p.center;
    if (!CGAffineTransformEqualToTransform(cv.transform, t)) cv.transform = t;
}
// The panel's own look at the size: its corners (22 pt at 1, as macOS's Control Center) and its shadow.
static void DMCCPChrome(double size) {
    CGFloat r = 22.0 * size;
    if (fabs(gCCPMaterial.layer.cornerRadius - r) > 0.01) { gCCPMaterial.layer.cornerRadius = r; gCCPScroll.layer.cornerRadius = r; [gCCPPanel setNeedsLayout]; }
    gCCPPanel.layer.shadowRadius = 18.0 * size; gCCPPanel.layer.shadowOffset = CGSizeMake(0, 8.0 * size);
}
static void DMCCPLayout(NSString *why) {
    if (!gCCPOn || !gCCPPanel || !gCCPHost.superview) return;
    if (!DMCCPReadMetrics()) { DMLog([NSString stringWithFormat:@"[ccpanel] layout (%@): Apple's module unit not told yet", why]); return; }
    CFTimeInterval t0 = CACurrentMediaTime();
    DMCCPSyncOrder();
    gCCPEngine = DMCCPEngineKind();
    NSUInteger n = gCCPOrder.count + gCCPTiles.count;
    MSBDCCItem *items = calloc(MAX(n, 1), sizeof(MSBDCCItem));
    NSMutableArray *ids = [NSMutableArray array];
    NSMutableString *sig = [NSMutableString string];
    int k = DMCCPFillItems(items, ids, sig);
    gCCPLaidSizes = sig;
    MSBDCCResult r = MSBDCCLayout(items, k, gCCPMetrics);
    double size = MSBDCCSize(gCCPSizeStored, gCCPSizeValue);   // (Control Center Size: every frame and the panel's size at it; 1 as before)
    MSBDCCScaleLayout(items, k, &r, size);
    gCCPSize = size;
    DMCCPChrome(size);
    gCCPLaidBar = DMMenuBarHeight(); gCCPLaidSpan = DMCCPSpanNow();
    CGRect pf = DMCCPFrame(r.width, r.contentHeight);
    CGAffineTransform keep = gCCPPanel.transform; gCCPPanel.transform = CGAffineTransformIdentity;
    if (!gCCPDetail) gCCPPanel.frame = pf;
    else gCCPPanel.frame = CGRectMake(pf.origin.x, pf.origin.y, pf.size.width, gCCPPanel.bounds.size.height);
    gCCPPanel.transform = keep;
    gCCPPanel.autoresizingMask = DMCCPRTL() ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin;
    gCCPScroll.contentSize = CGSizeMake(r.width, r.contentHeight);
    gCCPScroll.scrollEnabled = r.contentHeight > pf.size.height + 0.5;
    [gCCPFrames removeAllObjects]; [gCCPHidden removeAllObjects];
    gCCPLaidSkipped = NO;
    CGFloat scale = DMCCPScale();
    for (int i = 0; i < k; i++) {
        id who = ids[i];
        BOOL isTile = ![who isKindOfClass:[NSString class]];
        NSString *key = isTile ? [(id<DMCCTile>)who tileID] : who;
        if (![key isKindOfClass:[NSString class]]) continue;
        if (items[i].col < 0 && !items[i].hidden) {   // (no room: not shown)
            if (isTile) [(id<DMCCTile>)who tileView].hidden = YES;
            else if (gCCPContainers[key].superview == gCCPScroll) gCCPContainers[key].hidden = YES;   // (Apple's while expanded: not touched)
            continue;
        }
        gCCPFrames[key] = [NSValue valueWithCGRect:items[i].frame];
        if (isTile) {
            UIView *v = [(id<DMCCTile>)who tileView];
            v.hidden = NO;
            if (!CGRectEqualToRect(v.frame, items[i].frame)) v.frame = items[i].frame;
            if ([(id)who respondsToSelector:@selector(tileLayoutInBounds:scale:)]) [(id<DMCCTile>)who tileLayoutInBounds:v.bounds scale:scale];
            [gCCPScroll bringSubviewToFront:v];
            continue;
        }
        UIView *cv = gCCPContainers[key];
        if (items[i].hidden) [gCCPHidden addObject:key];
        if (cv.superview != gCCPScroll) { gCCPLaidSkipped = YES; continue; }   // (expanded, or on its way: Apple's for now, not even its hidden flag)
        cv.hidden = items[i].hidden;   // (a stand-in: hidden at its Mac tile's frame)
        SEL ig = NSSelectorFromString(@"ignoreFrameUpdates");
        if (DMCCTypes(cv, @"ignoreFrameUpdates", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(cv, ig)) { gCCPLaidSkipped = YES; continue; }   // (Apple holds its frame: placed when Apple lets go, DMCCPDidFinish)
        DMCCPPlace(cv, items[i].frame, size);
    }
    // (assistive features read the panel in its order on the screen, row by row: CCLayout.h MSBDCCAXOrder)
    int *ax = calloc(MAX(k, 1), sizeof(int));
    int na = MSBDCCAXOrder(items, k, ax);
    NSMutableArray *els = [NSMutableArray array];
    for (int a = 0; a < na; a++) {
        id who = ids[ax[a]];
        UIView *v = [who isKindOfClass:[NSString class]] ? gCCPContainers[who] : [(id<DMCCTile>)who tileView];
        if (v.superview == gCCPScroll) [els addObject:v];
    }
    gCCPScroll.accessibilityElements = els;
    free(ax);
    free(items);
    double ms = (CACurrentMediaTime() - t0) * 1000.0;
    DMLog([NSString stringWithFormat:@"[ccpanel] layout (%@): %d tiles (%d placed, %lu stand-ins hidden), %d rows, unit %.1f gap %.1f, size %.2f, panel %@, content %.0f, %.2f ms", why, k, r.placed,
        (unsigned long)gCCPHidden.count, r.rows, gCCPMetrics.unit, gCCPMetrics.gap, size, NSStringFromCGRect(pf), r.contentHeight, ms]);
}

// ---- the hooks -----------------------------------------------------------------------------------------------------------------------------
// BigSurCenter loaded after our start (its panel lives in the same overlay): ours steps back before Apple fills its grid, and whatever was
// adopted goes back to Apple's. YES when it did.
static BOOL DMCCPOtherCCNow(void) {
    if (!gCCPOn || !DMCCPOtherCC()) return NO;
    DMCCPGiveBack(@"BigSurCenter is loaded");
    DMCCPSetWanted(NO);   // (the menu bar's Control Center icon: Battery Menu's again)
    return YES;
}
static void DMCCPViewDidLoad(id self, SEL _cmd) {
    DMCCPOtherCCNow();
    CFTimeInterval t0 = CACurrentMediaTime();
    o_DMCCPViewDidLoad(self, _cmd);
    if (!gCCPOn) return;
    DMCCPEnsurePanel(self);
    DMCCPBackdropAway();
    DMCCPLayout(@"Control Center built");
    double ms = (CACurrentMediaTime() - t0) * 1000.0;
    DMLog([NSString stringWithFormat:@"[ccpanel] Apple's Control Center built %.1f s after start: its -viewDidLoad %.1f ms with ours, %lu modules adopted in it", DMProcessAge(), ms, (unsigned long)gCCPContainers.count]);
}
static void DMCCPDidAdd(id self, SEL _cmd, id grid, id containerVC) {
    o_DMCCPDidAdd(self, _cmd, grid, containerVC);
    if (!gCCPOn || DMCCPOtherCCNow()) return;
    DMCCPAdopt(self, grid, containerVC, @"Apple built it");
    DMCCPLayoutSoon();
    DMCCPSettleSoon();
}
static void DMCCPWillRemove(id self, SEL _cmd, id grid, id containerVC) {
    NSString *mid = gCCPOn ? [gCCPByVC objectForKey:containerVC] : nil;
    o_DMCCPWillRemove(self, _cmd, grid, containerVC);   // (Apple takes the container away -- its view and its controller, under any parent)
    if (!mid) return;
    UIView *cv = gCCPContainers[mid];
    if (cv.superview == gCCPScroll) [cv removeFromSuperview];
    DMCCPAppleKeepDrop(cv);   // (Apple's grid does not get it back: Apple removed it)
    [gCCPContainers removeObjectForKey:mid]; [gCCPByVC removeObjectForKey:containerVC]; [gCCPVCOf removeObjectForKey:mid]; [gCCPOrder removeObject:mid];
    DMLog([NSString stringWithFormat:@"[ccpanel] let go of %@ (Apple removed it)", mid]);
    DMCCPLayout(@"a module removed");
}
// One of Apple's modules opens expanded (a hold, a tap on one that opens so, our tile's tap): our material and tiles step back and our backdrop of
// Apple's material (DMCCPMakeDim) shows behind it, as on stock; Apple fades its other modules itself (adopted ones included). Back when it closed.
static void DMCCPExpandedLookSet(BOOL expanded) {
    gCCPMaterial.alpha = expanded ? 0.0 : 1.0;
    gCCPPanel.layer.shadowOpacity = expanded ? 0.0 : 0.25;
    for (id<DMCCTile> t in gCCPTiles) [t tileView].alpha = expanded ? 0.0 : 1.0;
    gCCPDim.alpha = expanded ? 1.0 : 0.0;
}
static void DMCCPExpandedLook(BOOL expanded) {
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.3 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ DMCCPExpandedLookSet(expanded); } completion:nil];
}
static void DMCCPWillOpen(id self, SEL _cmd, id grid, id module) {
    o_DMCCPWillOpen(self, _cmd, grid, module);
    if (!gCCPOn || self != gCCPOverlay) return;
    NSString *mid = DMCCPExpandedID(module);
    gCCPExpanded = mid;
    DMCCPExpandedLook(YES);
    DMLog([NSString stringWithFormat:@"[ccpanel] %@ opens expanded%@", mid, [gCCPHidden containsObject:mid] ? @" (from its Mac tile)" : @""]);
}
// At Control Center Size under 1, Apple's close sizes the module's own view to the compact frame it asked us for -- the frame at the panel's size,
// in the space it presented in -- and puts it back into a container that keeps Apple's own size under our scale: smaller twice over (17.5.1,
// 1.8.0~a02: Screen Mirroring's view 54.9 pt in its 69 pt container). Each view from the module's own up to the container fills its parent again,
// as at size 1 (there the compact frame is Apple's own size). The view comes back after Apple's -didCloseExpandedModule: (it was still in
// UIKit's transition view then, a03; back ~19 ms later through the main queue, a04): looked at once the run loop has finished this turn, right
// before Core Animation commits it (an observer of the run loop's wait, ordered before the commit's), so the frame drawn shows it filled, and
// again every 30 ms for a moment while it is not back. YES when the view is back (filled or as it should be).
static BOOL DMCCPContentFill(NSString *mid) {
    UIView *cv = mid ? gCCPContainers[mid] : nil, *inner = [gCCPVCOf objectForKey:mid].viewIfLoaded;
    if (!cv || !inner || ![inner isDescendantOfView:cv]) return NO;
    for (UIView *v = inner; v && v != cv; v = v.superview) {
        CGRect want = v.superview.bounds; want.origin = CGPointZero;
        if (!CGAffineTransformIsIdentity(v.transform) || CGRectEqualToRect(v.frame, want)) continue;   // (one Apple keeps transformed is its own)
        DMLog([NSString stringWithFormat:@"[ccpanel] %@: %@ back at %@ (was %@)", mid, NSStringFromClass([v class]), NSStringFromCGRect(want), NSStringFromCGRect(v.frame)]);
        v.frame = want;
    }
    return YES;
}
static void DMCCPContentFillSoon(NSString *mid, int tries) {
    dispatch_block_t look = ^{ if (!DMCCPContentFill(mid) && tries > 0 && gCCPOn && !gCCPExpanded) DMCCPContentFillSoon(mid, tries - 1); };
    if (tries < 10) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.03 * NSEC_PER_SEC)), dispatch_get_main_queue(), look); return; }
    CFRunLoopObserverRef o = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting, false, 1999999, ^(CFRunLoopObserverRef ob, CFRunLoopActivity a) { look(); });   // (one turn: not repeating)
    if (!o) { dispatch_async(dispatch_get_main_queue(), look); return; }
    CFRunLoopAddObserver(CFRunLoopGetMain(), o, kCFRunLoopCommonModes);
    CFRelease(o);
}
static void DMCCPDidClose(id self, SEL _cmd, id grid, id module) {
    o_DMCCPDidClose(self, _cmd, grid, module);
    if (!gCCPOn || self != gCCPOverlay) return;
    NSString *mid = gCCPExpanded ?: DMCCPExpandedID(module);   // (the one that was open: told at its opening)
    gCCPExpanded = nil;
    DMCCPExpandedLook(NO);
    DMLog([NSString stringWithFormat:@"[ccpanel] %@ closed", mid ?: @"the expanded module"]);
#if DEBUG
    { UIView *cv = mid ? gCCPContainers[mid] : nil, *inner = mid ? [gCCPVCOf objectForKey:mid].viewIfLoaded : nil;
      if (cv) DMLog([NSString stringWithFormat:@"[ccpanel] %@ back from Apple: frame %@ bounds %@ scale %.3f in %@; its controller's view %@ in %@ %@", mid, NSStringFromCGRect(cv.frame), NSStringFromCGRect(cv.bounds), cv.transform.a,
          NSStringFromClass([cv.superview class]), NSStringFromCGRect(inner.frame), NSStringFromClass([inner.superview class]), NSStringFromCGRect(inner.superview.frame)]); }
#endif
    if (gCCPSize < 0.999 && !DMCCPContentFill(mid)) DMCCPContentFillSoon(mid, 10);
    // (laid out again when a layout passed it while it was Apple's, and at Control Center Size under 1: the container as Apple's own size again)
    if (gCCPLaidSkipped || gCCPSize < 0.999) DMCCPLayout(@"an expanded module back");
}
// Apple lets go of a module's container: the end of a press on it or of its expanded view (-[CCUIModuleCollectionViewController contentModule
// ContainerViewController:didFinishInteractionWithModule:] clears the container's ignoreFrameUpdates, then tells its delegate; after a close that
// is right after -didCloseExpandedModule:, in the same call, 15.6.1). A layout that passed it while Apple held its frame -- a module's own size
// change while it was expanded (Uptime's Module Size): its new frame kept, the other tiles moved -- left it at its old frame, under its new
// neighbours (16.7.7, 1.8.2.1~u01: Uptime 142 pt wide at 1x1, under the tile after it). Now it goes where that layout put it, and Apple's own
// -layoutSubviews of the container fills it again at that size.
static void DMCCPDidFinish(id self, SEL _cmd, id grid, id module) {
    if (o_DMCCPDidFinish) o_DMCCPDidFinish(self, _cmd, grid, module);   // (code review 1.8.2.1, 2)
    if (!gCCPOn || self != gCCPOverlay || !gCCPLaidSkipped) return;
    DMCCPLayout(@"Apple let go of a module");
}
// Apple's sensor indicator (DMCCPSensorNow): looked at in a presentation's first step (DMCCPUpdate: the header has its presented layout then; laid out
// at once, nothing shows yet -- an animation there would slide the panel in as Control Center comes, and its transform is Apple's drop then), after a
// turn while it shows (DMCCPHostView), and when Apple updates its header's sensor status while it shows (-_updateSensorActivityStatusForHeaderPocket
// View: an app began or stopped using one; read while closed, the header's layout is the dismissed one). When it comes or goes over the panel's
// column the panel moves down under it, or back up: in one animation then (an open page keeps to the room under it, DMCCPanelDetailResized).
static void DMCCPanelDetailResized(void);
static void DMCCPSensorLook(NSString *why, BOOL animated) {
    if (!gCCPOn || !gCCPPanel || !gCCPHaveSensor) return;
    CGRect now = DMCCPSensorNow(YES);
    if (CGRectEqualToRect(CGRectIntegral(now), CGRectIntegral(gCCPSensor))) return;
    gCCPSensor = now;
    DMLog([NSString stringWithFormat:@"[ccpanel] Apple's sensor indicator %@ (%@): the panel %@", CGRectIsEmpty(now) ? @"gone" : NSStringFromCGRect(now), why, CGRectIsEmpty(now) ? @"back under the bar" : @"under it"]);
    if (animated) [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ DMCCPLayout(why); [gCCPPanel layoutIfNeeded]; } completion:nil];
    else [UIView performWithoutAnimation:^{ DMCCPLayout(why); }];
    if (gCCPDetail) DMCCPanelDetailResized();   // (a page open: its height for the room under the panel's new top)
}
static void DMCCPSensorUpdate(id self, SEL _cmd) {
    o_DMCCPSensorUpdate(self, _cmd);
    if (!gCCPOn || self != gCCPOverlay || !gCCPShown) return;   // (closed: the next presentation's first step looks)
    dispatch_async(dispatch_get_main_queue(), ^{ if (gCCPShown) DMCCPSensorLook(@"Apple updated it", gCCPHost.layer.presentationLayer.opacity > 0.01); });
}
// A tap on the indicator opens Apple's list of the apps that used a sensor in its header's own full-screen view, under our panel: the panel steps
// back while it is open (touches there are Apple's then: a hidden view takes none), and comes back when it closes or Control Center does.
static void DMCCPSensorListLook(BOOL open) {
    gCCPSensorList = open;
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ gCCPPanel.alpha = open ? 0.0 : 1.0; } completion:nil];
}
static void DMCCPSensorListOpen(id self, SEL _cmd) {
    o_DMCCPSensorListOpen(self, _cmd);
    if (!gCCPOn || self != gCCPOverlay) return;
    DMLog(@"[ccpanel] Apple's list of the apps using a sensor opens: the panel steps back");
    DMCCPSensorListLook(YES);
}
static void DMCCPSensorListClose(id self, SEL _cmd) {
    o_DMCCPSensorListClose(self, _cmd);
    if (!gCCPOn || self != gCCPOverlay || !gCCPSensorList) return;
    long long st = DMCCPPresentationState();
    if (st == 0 || st == 3) { gCCPSensorList = NO; return; }   // (closed with Control Center, or as it goes away: the panel stays out until -_didDismiss puts it back)
    DMLog(@"[ccpanel] that list closed: the panel is back");
    DMCCPSensorListLook(NO);
}
// Expanded views grow out of our tiles and close back into them: Apple frames them from this (its grid would answer the module's old place).
// A hidden stand-in answers its Mac tile's frame.
static CGRect DMCCPCompact(id self, SEL _cmd, id containerVC) {
    CGRect apple = o_DMCCPCompact(self, _cmd, containerVC);
    if (!gCCPOn) return apple;
    NSString *mid = [gCCPByVC objectForKey:containerVC];
    NSValue *f = mid ? gCCPFrames[mid] : nil;
    if (!f || !gCCPScroll.window) return apple;
    UIViewController *pc = DMCCGet(self, @"bs_presentationContextDefiningViewController");
    UIView *to = pc.viewIfLoaded ?: gCCPScroll.window;
    return [gCCPScroll convertRect:f.CGRectValue toView:to];
}
// A tap in our panel is not a tap outside Control Center (Apple only asks its own grid and header).
static BOOL DMCCPTapBegin(id self, SEL _cmd, id gr) {
    BOOL r = o_DMCCPTapBegin(self, _cmd, gr);
    UIView *p = gCCPPanel;
    if (r && gCCPOn && p.window && !gCCPExpanded && !gCCPSensorList && [gr isKindOfClass:[UIGestureRecognizer class]] && [p pointInside:[(UIGestureRecognizer *)gr locationInView:p] withEvent:nil]) return NO;
    return r;
}
// The panel's motion for one presentation step: it fades with Apple's progress and drops a few points into place (MSBDCCMotion), in the very
// spring Apple runs its own step with -- our animation goes into Apple's batch (DMCCPBatch) --, or, where that is not here, a short spring of
// our own (the spike's).
static void DMCCPApplyMotion(double progress) {
    double alpha = 1, dy = 0;
    MSBDCCMotion(progress, MSBReduceMotion(), &alpha, &dy);
    gCCPHost.alpha = alpha;
    gCCPPanel.transform = CGAffineTransformMakeTranslation(0, dy);
}
static id DMCCPBatch(id self, SEL _cmd, id state, id previous) {
    id batch = o_DMCCPBatch(self, _cmd, state, previous);
    if (!gCCPOn || !gCCPUpdating || !batch || !gCCPHost) return batch;
    Class pc = object_getClass(self);
    id params = DMCCTypes(pc, @"_baseC2AnimationParametersForTransitionState:", "@24@0:8@16") ? ((id (*)(id, SEL, id))objc_msgSend)((id)pc, NSSelectorFromString(@"_baseC2AnimationParametersForTransitionState:"), state) : nil;
    Class ac = objc_getClass("CCUIAnimation");
    if (!params || !ac || !DMCCTypes(batch, @"addAnimation:", "v24@0:8@16")) return batch;
    double progress = DMCCPProgress(state);
    id anim = ((id (*)(id, SEL, id, id))objc_msgSend)((id)ac, NSSelectorFromString(@"animationWithParameters:animations:"), params, ^{ DMCCPApplyMotion(progress); });
    if (!anim) return batch;
    ((void (*)(id, SEL, id))objc_msgSend)(batch, NSSelectorFromString(@"addAnimation:"), anim);
    gCCPJoined = YES;
    return batch;
}
static void DMCCPUpdate(id self, SEL _cmd, id state, id completion) {
    BOOL ours = gCCPOn && self == gCCPOverlay && gCCPHost;
    gCCPUpdating = ours; gCCPJoined = NO;
    o_DMCCPUpdate(self, _cmd, state, completion);
    gCCPUpdating = NO;
    if (ours && gCCPSensorDue) { gCCPSensorDue = NO; DMCCPSensorLook(@"Control Center presenting", NO); }   // (Apple's header has its presented layout now)
    if (!ours || gCCPJoined) return;
    double progress = DMCCPProgress(state);   // (not joined: our own motion, the spike's spring; a finger pull follows at once)
    if (DMCCPInteractive(state) || [UIView inheritedAnimationDuration] > 0) DMCCPApplyMotion(progress);
    else [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:1.0 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                          animations:^{ DMCCPApplyMotion(progress); } completion:nil];
}
// A module container Apple's grid holds that didAdd could not adopt then (its container view was not made yet, or no didAdd arrived) is adopted
// here at each presentation, before order sync and layout. Same child walk as DMCCPBuildLive; falls back to the overlay's grid getter when
// gCCPGrid has not been recorded yet. YES when at least one container was adopted.
static BOOL DMCCPPickUpContainers(void) {
    UIViewController *ov = gCCPOverlay;
    if (!gCCPOn || !ov) return NO;
    id grid = gCCPGrid ?: DMCCGet(ov, @"moduleCollectionViewController");
    if (![grid isKindOfClass:objc_getClass(kDMCCPGrid)]) return NO;
    BOOL picked = NO;
    for (UIViewController *vc in [[(UIViewController *)grid childViewControllers] copy]) {
        if (![vc isKindOfClass:objc_getClass(kDMCCPContainerVC)] || [gCCPByVC objectForKey:vc]) continue;
        DMCCPAdopt(ov, grid, vc, @"Apple's grid at the presentation");
        if ([gCCPByVC objectForKey:vc]) picked = YES;
    }
    return picked;
}
// Control Center about to show: what changed while it was closed goes in now, once (nothing of ours runs while it is closed).
static void DMCCPWillPresent(void) {
    UIViewController *ov = gCCPOverlay;
    if (!ov.isViewLoaded || !gCCPHost) return;
    if (gCCPHost.superview != ov.view || ov.view.subviews.lastObject != gCCPHost) DMCCPEnsurePanel(ov);   // (Apple added a view of its own on top since)
    DMCCPBackdropAway();
    DMCCPHeaderBarAway();
    gCCPPanel.overrideUserInterfaceStyle = DMSystemInterfaceStyle();   // (Settings > Display & Brightness, as our menus)
    BOOL picked = DMCCPPickUpContainers();
    BOOL reordered = DMCCPSyncOrder();   // (a reorder in Settings since the last layout)
    BOOL resized = !reordered && ![DMCCPSizesNow() isEqualToString:gCCPLaidSizes ?: @""];   // (a module of another size now: CCSupport's)
#if DEBUG
    CFTimeInterval te = CACurrentMediaTime();
#endif
    BOOL engine = DMCCPEngineKind() != gCCPEngine;   // (Apple's Stage Manager spot follows the window engine)
#if DEBUG
    double engineMs = (CACurrentMediaTime() - te) * 1000.0;
#endif
    gCCPSensorDue = gCCPHaveSensor;   // (Apple's sensor indicator: looked at in the first presentation step, DMCCPUpdate)
    MSBDPanelSpan span = DMCCPSpanNow();
    BOOL dock = fabs(span.lo - gCCPLaidSpan.lo) > 0.25 || fabs(span.hi - gCCPLaidSpan.hi) > 0.25;   // (a side Dock moved or changed since: the panel keeps out of it)
    if (picked || reordered || resized || engine || dock || fabs(DMMenuBarHeight() - gCCPLaidBar) > 0.25)
        DMCCPLayout(picked ? @"a module adopted at the presentation" : reordered ? @"the user's order changed" : resized ? @"a module's size changed" : engine ? @"the window engine changed" : dock ? @"the Dock beside it" : @"the bar's height known");
    if (picked) DMCCPSettleSoon();
    BOOL locked = DMCCPLockedNow();
    BOOL lockChanged = locked != gCCPLocked; gCCPLocked = locked;
    DMCCTPanelWillPresent();
#if DEBUG
    CFTimeInterval tt = CACurrentMediaTime();
#endif
    for (id<DMCCTile> t in gCCPTiles) {
        if (lockChanged && [(id)t respondsToSelector:@selector(tileLockedChanged:)]) [t tileLockedChanged:locked];
        if ([(id)t respondsToSelector:@selector(tileWillPresent)]) [t tileWillPresent];
    }
#if DEBUG
    DMLog([NSString stringWithFormat:@"[ccpanel] about to show: the window engine %.2f ms, the tiles %.2f ms", engineMs, (CACurrentMediaTime() - tt) * 1000.0]);
#endif
}
// A Light / Dark switch while Control Center shows: the panel's own style was set only as it presented (DMCCPWillPresent), so the panel and
// Apple's modules in it kept the old one until Control Center was closed and opened again -- and on 15-17 the Dark Mode button itself is in
// Apple's Display module, inside our panel. The watcher's tick, while Control Center is up, brings the panel to the system's at once (the
// first tick after the switch); the same style does nothing.
static void DMCCPStyleFollow(void) {
    if (!gCCPOn || !gCCPShown || !gCCPPanel) return;
    UIUserInterfaceStyle now = DMSystemInterfaceStyle();
    if (gCCPPanel.overrideUserInterfaceStyle == now) return;
    gCCPPanel.overrideUserInterfaceStyle = now;
    DMLog([NSString stringWithFormat:@"[ccpanel] appearance now %@ while it shows: the panel follows", now == UIUserInterfaceStyleDark ? @"dark" : @"light"]);
}
static void DMCCPWillPresentHook(id self, SEL _cmd) {
    o_DMCCPWillPresent(self, _cmd);
    gCCPShown = YES;
    if (!gCCPOn) return;
#if DEBUG
    CFTimeInterval t0 = CACurrentMediaTime();
#endif
    DMCCPWillPresent();
#if DEBUG
    DMLog([NSString stringWithFormat:@"[ccpanel] about to show: ours %.2f ms (order, sizes, bar, lock, tiles)", (CACurrentMediaTime() - t0) * 1000.0]);   // (the presentation's start: its cost)
#endif
}
static void DMCCPDidDismissHook(id self, SEL _cmd) {
    o_DMCCPDidDismiss(self, _cmd);
    gCCPShown = NO;
    if (gCCPOn) {
        if (gCCPExpanded) {   // (an expansion that ended without Apple's -didCloseExpandedModule:: nothing is open once Control Center has closed)
            DMLog([NSString stringWithFormat:@"[ccpanel] %@ still counted as expanded at the close: reset", gCCPExpanded]);
            gCCPExpanded = nil; DMCCPExpandedLookSet(NO);
        }
        if (gCCPDetail) DMCCPanelCloseDetail(NO);
        gCCPSensorList = NO;   // (Apple's sensor list was open as Control Center closed, or closed as it went away: the panel back for the next time)
        if (gCCPPanel.alpha != 1.0) gCCPPanel.alpha = 1.0;
        for (id<DMCCTile> t in gCCPTiles) if ([(id)t respondsToSelector:@selector(tileDidDismiss)]) [t tileDidDismiss];
        DMCCTPanelDidDismiss();   // (a page's row that closed Control Center: its action now, CCTiles.h)
    }
    if (gCCPPending) dispatch_async(dispatch_get_main_queue(), ^{ DMCCPApplyStyle(@"Control Center closed"); });
}

// ---- the tiles' calls ----------------------------------------------------------------------------------------------------------------------
// Apple's expanded view of an adopted module, opened out of its tile (ours for a stand-in): -[CCUIContentModuleContainerViewController
// expandModule], what a hold on it does. NO when it cannot (not adopted, already open, not on this iPadOS).
static BOOL DMCCPanelExpandModule(NSString *mid) {
    if (DMCC18TilesAreOurs()) return DMCC18AppleModuleOpen(mid);   // (iPadOS 18: CC18Tiles.h)
    UIViewController *vc = mid ? [gCCPVCOf objectForKey:mid] : nil;
    if (!gCCPOn || !gCCPHaveExpand || !vc || gCCPExpanded || DMCCPExpandedNow(vc) || !DMCCTypes(vc, @"expandModule", "v16@0:8")) return NO;
    ((void (*)(id, SEL))objc_msgSend)(vc, NSSelectorFromString(@"expandModule"));
    return YES;
}
__attribute__((unused)) static BOOL DMCCPanelLocked(void) { return gCCPLocked; }
static void DMCCPanelDismiss(void) {   // (Apple's own animated dismissal)
    id cc = DMControlCenterController();
    if (DMCCTypes(cc, @"dismissAnimated:", "v20@0:8B16")) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, @selector(dismissAnimated:), YES);
}
// A page coming or going in place of the tiles takes the assistive features with it (P4, the live passes, 15.6.1): VoiceOver moves to the page's
// back row and back to the tile (a screen change); the tiles under an open page are no one's while it shows -- Full Keyboard Access's focus
// had stayed on the hidden chevron that opened the page; now its next key goes on in the page's rows, and after the page near its tile.
static void DMCCPAXMoveTo(UIView *v, BOOL pageOpen) {
    gCCPScroll.accessibilityElementsHidden = pageOpen;
    gCCPScroll.userInteractionEnabled = !pageOpen;
    if (v) DMAXScreenChanged(v);   // (only while an assistive feature runs)
}
// A detail page in place of the tiles (P3's pages): its height is worked out first (MSBDCCDetailHeight), then one animation changes the panel's
// height and cross-fades the tiles out and the page in; a back row (a chevron and the page's title) closes it. A page that needs Settings or our
// menu window is not opened on the Lock Screen.
static void DMCCPanelCloseDetail(BOOL animated) {
    if (DMCC18TilesAreOurs()) { DMCC18PageClose(animated); return; }   // (iPadOS 18: CC18Tiles.h)
    UIView *page = gCCPDetail; id<DMCCTile> tile = gCCPDetailTile;
    if (!page) return;
    gCCPDetail = nil; gCCPDetailTile = nil;
    // (its place without the lift of a dismissal, DMCCPApplyMotion: read with it, the panel stood 8 pt higher after each close with a page open)
    CGAffineTransform keep = gCCPPanel.transform; gCCPPanel.transform = CGAffineTransformIdentity;
    CGRect f = gCCPPanel.frame; gCCPPanel.transform = keep;
    f.size.height = MIN(gCCPScroll.contentSize.height, DMCCPFrame(f.size.width, gCCPScroll.contentSize.height).size.height);
    void (^go)(void) = ^{ page.alpha = 0.0; gCCPScroll.alpha = 1.0; gCCPPanel.bounds = CGRectMake(0, 0, f.size.width, f.size.height); gCCPPanel.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f)); [gCCPPanel layoutIfNeeded]; };
    if (animated) [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:go completion:^(BOOL d) { [page removeFromSuperview]; }];
    else go();
    DMCCPAXMoveTo(animated ? [tile tileView] : nil, NO);   // (not animated: Control Center has closed, no one to move)
    if (!animated) [page removeFromSuperview];
    if ([(id)tile respondsToSelector:@selector(tileDetailDidClose)]) [tile tileDetailDidClose];
}
// The open page's height changed (the tile filled it again: a scan's results, a device that connected): the panel follows in one animation, its top
// where it is; the page scrolls when it is taller than the room.
static void DMCCPanelDetailResized(void) {
    if (DMCC18TilesAreOurs()) { DMCC18PageResized(); return; }   // (iPadOS 18: CC18Tiles.h)
    UIView *d = gCCPDetail, *page = gCCPDetailPage; UIScrollView *s = gCCPDetailScroll;
    if (!d || !page || !s || !gCCPPanel) return;
    CGFloat w = gCCPPanel.bounds.size.width, headerH = MSBDMenuRowScaled(gDMBarSize, 36.0), z = gCCPSize;
    CGRect room = DMCCPFrame(w, 1.0e6);
    CGFloat h = MSBDCCDetailHeightAt(page.frame.size.height, headerH, kMSBDCCPad, room.size.height, gCCPMetrics.unit, z), wU = w / z, hU = h / z;   // (the page's own space: size 1)
    CGRect f = gCCPPanel.frame;
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
        gCCPPanel.bounds = CGRectMake(0, 0, f.size.width, h); gCCPPanel.center = CGPointMake(CGRectGetMidX(f), f.origin.y + h / 2.0);
        s.frame = CGRectMake(kMSBDCCPad, kMSBDCCPad + headerH, wU - 2 * kMSBDCCPad, hU - headerH - 2 * kMSBDCCPad);
        [gCCPPanel layoutIfNeeded];
    } completion:nil];
    s.contentSize = page.frame.size; s.scrollEnabled = page.frame.size.height > s.bounds.size.height + 0.5;
    DMLog([NSString stringWithFormat:@"[ccpanel] %@'s page now %.0f pt", [gCCPDetailTile tileID], h]);
}
static void DMCCPanelOpenDetail(id<DMCCTile> tile) {
    if (DMCC18TilesAreOurs()) { DMCC18PageOpen(tile); return; }   // (iPadOS 18: CC18Tiles.h)
    if (!gCCPOn || !gCCPPanel || !tile || gCCPDetail || gCCPExpanded || ![(id)tile respondsToSelector:@selector(tileDetailViewForWidth:)]) return;
    if (gCCPLocked && [(id)tile respondsToSelector:@selector(tileDetailNeedsUnlock)] && [tile tileDetailNeedsUnlock]) { DMLog([NSString stringWithFormat:@"[ccpanel] %@'s page needs the iPad unlocked", [tile tileID]]); return; }
    // (at Control Center Size under 1 the page is laid out at size 1 -- the panel's width over the size, w here -- and drawn at the size: its rows
    //  are the menus' own; DMCCPPlace in the panel's layout)
    CGFloat pw = gCCPPanel.bounds.size.width, z = gCCPSize, w = pw / z, scale = DMCCPScale(), headerH = MSBDMenuRowScaled(gDMBarSize, 36.0);
    UIView *page = [tile tileDetailViewForWidth:w - 2 * kMSBDCCPad];
    if (!page) return;
    CGRect room = DMCCPFrame(pw, 1.0e6);
    CGFloat hp = MSBDCCDetailHeightAt(page.frame.size.height, headerH, kMSBDCCPad, room.size.height, gCCPMetrics.unit, z), h = hp / z;   // (hp the panel's, h the page's own)
    UIView *d = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
    d.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    back.frame = CGRectMake(kMSBDCCPad - 4, kMSBDCCPad, w - 2 * kMSBDCCPad, headerH);
    back.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [back setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15.0 * scale weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    NSString *title = [(id)tile respondsToSelector:@selector(tileDetailTitle)] ? [tile tileDetailTitle] : nil;
    [back setTitle:[@" " stringByAppendingString:title ?: @""] forState:UIControlStateNormal];
    back.titleLabel.font = [UIFont systemFontOfSize:15.0 * scale weight:UIFontWeightSemibold];
    back.tintColor = [UIColor labelColor];
    back.accessibilityLabel = title.length ? [NSString stringWithFormat:@"Back from %@", title] : @"Back";
    [back addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCCPanelCloseDetail(YES); }] forControlEvents:UIControlEventTouchUpInside];
    [d addSubview:back];
    UIScrollView *s = [[UIScrollView alloc] initWithFrame:CGRectMake(kMSBDCCPad, kMSBDCCPad + headerH, w - 2 * kMSBDCCPad, h - headerH - 2 * kMSBDCCPad)];
    s.contentSize = page.frame.size; s.alwaysBounceVertical = NO; s.scrollEnabled = page.frame.size.height > s.bounds.size.height + 0.5;
    [s addSubview:page];
    [d addSubview:s];
    gCCPDetailScroll = s; gCCPDetailPage = page;
    d.alpha = 0.0;
    [gCCPPanel addSubview:d];
    DMCCPPlace(d, gCCPPanel.bounds, z);   // (where the panel's layout keeps it: its own space at size 1, drawn at the size)
    gCCPDetail = d; gCCPDetailTile = tile;
    CGRect f = gCCPPanel.frame;
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
        gCCPScroll.alpha = 0.0; d.alpha = 1.0;
        gCCPPanel.bounds = CGRectMake(0, 0, f.size.width, hp); gCCPPanel.center = CGPointMake(CGRectGetMidX(f), f.origin.y + hp / 2.0);
        [gCCPPanel layoutIfNeeded];
    } completion:nil];
    DMCCPAXMoveTo(back, YES);
    DMLog([NSString stringWithFormat:@"[ccpanel] %@'s page open (%.0f pt, size %.2f)", [tile tileID], hp, z]);
}

// ---- turning it on and off -----------------------------------------------------------------------------------------------------------------
// Control Center's overlay as SpringBoard made it, nil before. Asking makes nothing, at any time: the controller's lookup never makes it (common/SBShared.h, 1.8.0.1) and
// -viewController only reads its variable (read on 15.6.1 and 18.5). It was refused for SpringBoard's first 8 s while Control Center's window had not been seen, from when asking
// could make Control Center: a change to Mac there, with Apple's -viewDidLoad over before our hooks went in, was in force with nothing built, and every later look stopped at
// want == gCCPOn until the next respring (review 1.8.0.1, 1.8.1 item 16). So gCCPOn means: applied, or to be applied by our hooks as Apple builds it (DMCCPApplyStyle).
static UIViewController *DMCCPFindOverlay(void) {
    if (gCCPOverlay) return gCCPOverlay;
    id ov = DMCCGet(DMControlCenterController(), @"viewController");
    return [ov isKindOfClass:objc_getClass(kDMCCPOverlay)] ? ov : nil;
}
// Mac chosen while Control Center is built already: Apple's containers come into our panel as they are (Apple's grid's children, in its order).
static void DMCCPBuildLive(UIViewController *ov) {
    id grid = DMCCGet(ov, @"moduleCollectionViewController");
    if (![grid isKindOfClass:objc_getClass(kDMCCPGrid)]) { DMLog(@"[ccpanel] Apple's grid not found: built at the next start"); return; }
    DMCCPEnsurePanel(ov);
    DMCCPBackdropAway();
    for (UIViewController *vc in [[(UIViewController *)grid childViewControllers] copy]) if ([vc isKindOfClass:objc_getClass(kDMCCPContainerVC)]) DMCCPAdopt(ov, grid, vc, @"Mac chosen");
    gCCPGrid = grid;
    DMCCPLayout(@"Mac chosen");
    DMCCPSettleSoon();
}
// iPadOS chosen while running: every container back into Apple's grid with its controller (as -_setupAndAddModuleViewControllerToHierarchy: put
// it there), each as Apple had it (DMCCPAppleKeep: its place among the grid's views, its hidden flag, Apple's values on its views), the backdrop
// and the header's status bar alpha as Apple had them, our views out: iPadOS's look is a start's (CCGiveBack.h). Apple's own layout places the
// containers again (-ccui_setFramePreservingTransform:, a transform of Apple's kept); its bookkeeping never knew they had left.
static void DMCCPGiveBack(NSString *why) {
    UIViewController *grid = gCCPGrid, *ov = gCCPOverlay;
    UIView *home = DMCCGet(grid, @"moduleCollectionView");   // (Apple's layout view: its grid lays out and animates only its subviews)
    if (![home isKindOfClass:[UIView class]]) home = grid.viewIfLoaded;
    int n = 0, kept = 0, bars = 0;
    if (gCCPDetail) DMCCPanelCloseDetail(NO);
    gCCPExpanded = nil; DMCCPExpandedLookSet(NO);
    gCCPSensorList = NO; gCCPPanel.alpha = 1.0; gCCPSensor = CGRectZero;
    // (every adopted container with what its move kept, in the order of the moves; one without -- never so -- goes at the end of Apple's view)
    NSMutableArray<DMCCPAppleKeep *> *keeps = [NSMutableArray array];
    NSArray *adopted = gCCPContainers.allValues;
    for (DMCCPAppleKeep *k in gCCPAppleKeeps) if (k.cv && [adopted indexOfObjectIdenticalTo:k.cv] != NSNotFound) [keeps addObject:k];
    for (NSString *mid in gCCPOrder) {
        UIView *cv = gCCPContainers[mid];
        if (!cv || [keeps indexOfObjectPassingTest:^BOOL(DMCCPAppleKeep *k, NSUInteger i, BOOL *stop) { return k.cv == cv; }] != NSNotFound) continue;
        DMCCPAppleKeep *k = [DMCCPAppleKeep new]; k.cv = cv; k.vc = [gCCPVCOf objectForKey:mid];
        [keeps addObject:k];
    }
    // The views first, then their controllers (UIKit adds a child only under the controller its view is in, as DMCCPAdopt): the views in the
    // reverse order of their moves, each right after the last of the views that came before it (Apple's order whole again); the controllers in the
    // order Apple had them.
    for (DMCCPAppleKeep *k in keeps.reverseObjectEnumerator) {
        UIView *cv = k.cv;
        if (!cv || !k.vc || !home) continue;
        if (!CGAffineTransformIsIdentity(cv.transform)) cv.transform = CGAffineTransformIdentity;   // (drawn at Control Center Size: its bounds are Apple's own size)
        cv.hidden = k.hidden;
        NSArray<UIView *> *now = home.subviews;
        long nPrev = k.home == home ? (long)k.before.count : 0, at = (long)now.count;
        if (nPrev > 0) {
            long *prevAt = calloc((size_t)nPrev, sizeof(long));
            for (long i = 0; i < nPrev; i++) { UIView *p = (__bridge UIView *)[k.before pointerAtIndex:(NSUInteger)i]; NSUInteger x = p ? [now indexOfObjectIdenticalTo:p] : NSNotFound; prevAt[i] = x == NSNotFound ? -1 : (long)x; }
            at = MSBDCCPutBackAt(prevAt, nPrev);
            free(prevAt);
        } else if (k.home == home) at = 0;   // (first among Apple's views when it was taken)
        [home insertSubview:cv atIndex:(NSUInteger)at];
    }
    for (DMCCPAppleKeep *k in keeps) {
        UIView *cv = k.cv; UIViewController *vc = k.vc;
        if (!cv || !vc || !home) continue;
        @try {
            if (vc.parentViewController != grid) { [vc willMoveToParentViewController:nil]; [vc removeFromParentViewController]; [grid addChildViewController:vc]; [vc didMoveToParentViewController:grid]; }
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ccpanel] %@: its controller could not go back (%@)", DMCCPModuleID(vc) ?: @"?", e.reason]); }
        if (vc.parentViewController != grid) {   // (it keeps its view with ours, out of sight until the next start: the two are never apart, the cc03 abort)
            [gCCPScroll addSubview:cv];
            if (!vc.parentViewController) { @try { [gCCPVC addChildViewController:vc]; [vc didMoveToParentViewController:gCCPVC]; } @catch (NSException *e) {} }
            kept++; continue;
        }
        DMCCPAppleLookBack(k);   // (Apple's next presentation starts from Apple's own values, as on stock)
        n++;
    }
    [home setNeedsLayout]; [grid.viewIfLoaded setNeedsLayout];
    [gCCPContainers removeAllObjects]; [gCCPByVC removeAllObjects]; [gCCPVCOf removeAllObjects]; [gCCPOrder removeAllObjects]; [gCCPFrames removeAllObjects]; [gCCPHidden removeAllObjects];
    [gCCPAppleKeeps removeAllObjects];
    // Apple's backdrop shown again if ours hid it (its alpha is Apple's presentation's); each header's status bar alpha as Apple had it or asked for
    // it -- through Apple's own setter: on the iPad nothing of Apple's sets it again.
    UIView *back = gCCPHidBackdrop;
    if (back.hidden) back.hidden = NO;
    gCCPHidBackdrop = nil;
    for (UIView *hp in gCCPAppleBarHeaders.allObjects) {
        MSBDCCApple k = DMCCPAppleBarOf(hp);
        double a = 1.0;
        if (MSBDCCGiveBack(&k, &a) && o_DMCCPHeaderBarAlpha) { o_DMCCPHeaderBarAlpha(hp, NSSelectorFromString(@"setStatusBarAlpha:"), a); bars++; }
        DMCCPAppleBarSet(hp, k);
    }
    gCCPDim.alpha = 0.0;
    @try { [gCCPVC willMoveToParentViewController:nil]; [gCCPHost removeFromSuperview]; [gCCPVC removeFromParentViewController]; } @catch (NSException *e) {}
    gCCPOn = NO;
    DMLog([NSString stringWithFormat:@"[ccpanel] iPadOS's Control Center back (%@): %d modules given back to Apple's grid (%@)%@, %@%@", why, n, home == grid.viewIfLoaded ? @"its view" : NSStringFromClass([home class]),
        kept ? [NSString stringWithFormat:@", %d kept: their controllers could not go back", kept] : @"", bars ? @"the header's status icons at Apple's alpha" : @"no header's alpha to give back", ov ? @"" : @" (no overlay)"]);
}
// Ours is the style in force, or will be once Control Center has closed (the hooks in, or still to try): the menu bar's Control Center icon shows
// then even with Battery Menu off (KT 3 Nov, BatteryMenu.h DMBattCCLayout), so the bar is laid out again when this changes.
static BOOL gCCPWant = NO;
static void DMCCPSetWanted(BOOL want) {
    want = want && gCCPSupported;
    if (want == gCCPWant) return;
    gCCPWant = want;
    DMLog([NSString stringWithFormat:@"[ccpanel] our Control Center %@: the menu bar's Control Center icon %@", want ? @"is the style" : @"is not the style", want ? @"shows" : @"shows with Battery Menu only"]);
    dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; });
}
// The style in force, applied while Control Center is closed (an open one keeps its look until it closes: DMCCPDidDismissHook). Mac needs the
// check passed and no other Control Center loaded; the hooks go in the first time Mac is chosen and stay (they only act while it is).
static BOOL gCCPInConstructor = NO;   // (the start's look: SpringBoard's launch has not begun, nothing is asked of it: DMCCPanelInit)
static void DMCCPApplyStyle(NSString *why) {
    BOOL want = gCCPSupported && DMCCPStyleIsMac() && !DMCCPOtherCC();
    DMCCPSetWanted(want);
    if (want == gCCPOn) { gCCPPending = NO; return; }
    if (DMControlCenterActive()) {   // (applied once Control Center has closed: our -_didDismiss hook, and a look a second later -- no hook before Mac was ever chosen here, and right after its close Control Center can still answer that it shows)
        if (!gCCPPending) DMLog([NSString stringWithFormat:@"[ccpanel] style %@ (%@): when Control Center closes", want ? @"Mac" : @"iPadOS", why]);
        gCCPPending = YES;
        unsigned gen = ++gCCPPendingGen;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCCPPending && gen == gCCPPendingGen) DMCCPApplyStyle(@"Control Center closed"); });
        return;
    }
    gCCPPending = NO;
    if (!want) { DMCCPGiveBack(why); return; }
    if (!DMCCPInstallHooks()) { DMCCPSetWanted(NO); return; }
    DM_FEATURE_MARK("cc-mac");
    gCCPOn = YES;
    UIViewController *ov = gCCPInConstructor ? nil : DMCCPFindOverlay();
    if (ov.isViewLoaded) DMCCPBuildLive(ov);   // (else built with Apple's: our -viewDidLoad and -didAdd... hooks)
    DMLog([NSString stringWithFormat:@"[ccpanel] style Mac (%@)%@", why, ov.isViewLoaded ? @": Apple's modules adopted now" : @": built when Apple builds Control Center"]);
}
static void DMCCPPrefsChanged(void) {
    if (!gCCPSupported) return;
    DMCCPApplyStyle(@"the preference changed");
    // Control Center Size moved (Settings' slider, while it is dragged): laid out again at once -- for the next opening, or in one animation while
    // Control Center shows.
    if (!gCCPOn || fabs(MSBDCCSize(gCCPSizeStored, gCCPSizeValue) - gCCPSize) < 1e-6) return;
    if (gCCPDetail) DMCCPanelCloseDetail(NO);   // (a page is laid out at its opening's size)
    if (gCCPShown && !gCCPExpanded) [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ DMCCPLayout(@"Control Center Size"); [gCCPPanel layoutIfNeeded]; } completion:nil];
    else [UIView performWithoutAnimation:^{ DMCCPLayout(@"Control Center Size"); }];
}
// Control Center's own status bar copies (its header's) are not dressed as our menu bar while the panel shows: they stay hidden behind it
// (keepbar), and dressing them cost ~40 ms of every open on 15-17 (spike samples). StatusBar.x DMBarCopyIsCCDuplicate.
static BOOL DMCCPanelOwnsCCBars(void) { return gCCPOn && gCCPHost.superview != nil; }
// Esc on a hardware keyboard while the panel shows (StatusBar.x's -[SpringBoard pressesBegan:withEvent:] hook, DMOverlayPressesBegan): as
// VoiceOver's escape (DMCCPPanelView -accessibilityPerformEscape), an open page goes back, else Control Center closes. Esc alone; YES when taken.
static BOOL DMCCPanelEscape(NSSet<UIPress *> *presses) {
    if (!gCCPOn || !gCCPHost.window || !DMControlCenterActive()) return NO;
    for (UIPress *p in presses) {
        if (p.key.keyCode != UIKeyboardHIDUsageKeyboardEscape || (p.key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate | UIKeyModifierShift))) continue;
        DM_FEATURE_MARK("esc-closes-cc");
        DMLog([NSString stringWithFormat:@"[ccpanel] Esc: %@", gCCPDetail ? @"the page goes back" : @"Control Center closes"]);
        if (gCCPDetail) DMCCPanelCloseDetail(YES); else DMCCPanelDismiss();
        return YES;
    }
    return NO;
}
// ---- for the rest of SpringBoard (StatusBar.x's declarations) ----
static BOOL DMCCPanelWanted(void) { return gCCPWant || DMCC18PanelWanted(); }   // (18: CC18Shape.h)
static BOOL DMCCPanelOn(void) { return DMCCPanelOwnsCCBars(); }
// Control Center up with our panel leaves the desktop behind the menu bar: Apple's full-screen backdrop is hidden while the panel shows, ours of
// Apple's material (DMCCPMakeDim) only shows behind a module opened expanded, and the panel covers neither the bar nor the desktop under it. So
// the bar's text still goes by what is behind it (DesktopWallpaper.h DMWPBarBackdrop): only iPadOS's own Control Center, or a module opened
// expanded, hands it to iPadOS (1.8.7.5, CCMAC: KT's white at 0.36 over a light Desktop Picture took iPadOS's white text, for Control Center's
// dark material, while our panel was open). iPadOS 18: CC18Shape.h.
static BOOL DMCC18LeavesDesktop(void);
static BOOL DMCCPanelLeavesDesktop(void) { return (DMCCPanelOwnsCCBars() && !gCCPExpanded) || DMCC18LeavesDesktop(); }
// RAM & CPU put in Control Center by itself (StatusBar.x DMCCAutoAddMeasureNow, 1.7.7 item 8) while the panel is Control Center: the room by the
// panel's own rules (CCLayout.h MSBDCCRoomForOne; Apple's grid under the panel is empty). NO (with why) when it cannot be told; *room the answer.
static BOOL DMCCPanelRoomForModule(NSString *mid, int w, int h, BOOL *room, NSString **why) {
    *room = NO;
    if (!DMCCPanelOn() || !gCCPHost.window) { if (why) *why = @"our Control Center is not laid out on the screen"; return NO; }
    if (!DMCCPReadMetrics()) { if (why) *why = @"Apple's module unit not told yet"; return NO; }
    NSUInteger n = gCCPOrder.count + gCCPTiles.count;
    if (n > 250) { if (why) *why = @"more modules than the panel lays out"; return NO; }
    MSBDCCItem *items = calloc(n + 1, sizeof(MSBDCCItem));
    int k = DMCCPFillItems(items, nil, nil);
    MSBDCCItem extra; memset(&extra, 0, sizeof extra);
    extra.role = MSBDCCRoleForModule(mid.UTF8String, &extra.standsFor, &extra.firstRow);
    extra.w = w; extra.h = h; extra.leftOut = MSBDCCLeftOut(extra.role, gCCPEngine);
    CGSize sz = gCCPHost.bounds.size;
    double need = 0, roomH = 0;
    *room = MSBDCCRoomForOneAt(items, k, extra, gCCPMetrics, gCCPSize, MIN(sz.width, sz.height), DMMenuBarHeight(), &need, &roomH, NULL);   // (at Control Center Size)
    free(items);
    if (why) *why = [NSString stringWithFormat:@"%.0f pt with it, %.0f pt of room under the bar on the screen's shorter side%@", need, roomH, *room ? @"" : @": it would scroll"];
    return YES;
}
// Ours among Control Center's views: a Mac tile's view, the open page, our backdrop and material (Apple's adopted containers are Apple's). The
// label walks over Control Center's window (StatusBar.x DMApplyControlCenterScale: Memory Magic's lines, the uptime module's text) skip them: a
// network's, a device's or a track's name that reads like "Free RAM" or "12m 30s" is ours, not a module's.
static BOOL DMCCPanelOwnView(UIView *v) {
    if (!gCCPOn || !v) return NO;
    if (v == gCCPDetail || v == gCCPDim || v == gCCPMaterial) return YES;
    for (id<DMCCTile> t in gCCPTiles) if ([t tileView] == v) return YES;
    return NO;
}

// ---- the start -----------------------------------------------------------------------------------------------------------------------------
// %ctor, before Apple builds Control Center (1.5 s after start): the check on 15-17 (its verdict for Settings whatever the style), then the
// hooks only if Mac is chosen. iPadOS 18: nothing (1.8.0 ships Mac on 15-17; CCMacCheck.h answers "not supported" there).
static void DMCCPanelInit(void) {
    NSInteger major = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    if (major < 15 || major > 17) return;
    CFTimeInterval t0 = CACurrentMediaTime();
    gCCPCheckOptional = [NSMutableArray array];
    NSUInteger checked = 0;
    NSArray<NSString *> *bad = DMCCPCheckAPI(gCCPCheckOptional, &checked);
    gCCPSupported = bad.count == 0;
    NSString *reason = gCCPSupported ? nil : [NSString stringWithFormat:@"%@: %lu of the system methods our Control Center uses are missing or different", DMCCPOSLabel(), (unsigned long)bad.count];
    DMCCPPublishVerdict(gCCPSupported, reason, bad, gCCPCheckOptional);
    if (MSBDDiagEnabled()) MSBDDiagWrite(@"ControlCenter", [NSString stringWithFormat:@"check: %@ (%lu rows)%@%@\n", gCCPSupported ? @"ok" : reason, (unsigned long)checked,
        bad.count ? [@"\nfailed: " stringByAppendingString:[bad componentsJoinedByString:@"; "]] : @"", gCCPCheckOptional.count ? [@"\noptional missing: " stringByAppendingString:[gCCPCheckOptional componentsJoinedByString:@"; "]] : @""]);
    DMLog([NSString stringWithFormat:@"[ccpanel] API check: %@ (%lu rows, %.2f ms)%@", gCCPSupported ? @"passed" : reason, (unsigned long)checked, (CACurrentMediaTime() - t0) * 1000.0,
        gCCPCheckOptional.count ? [NSString stringWithFormat:@"; optional missing: %@", [gCCPCheckOptional componentsJoinedByString:@"; "]] : @""]);
    for (NSString *l in bad) DMLog([@"[ccpanel]   " stringByAppendingString:l]);
    if (!gCCPSupported) return;
    if (DMCCPOtherCC()) DMLog(@"[ccpanel] BigSurCenter is loaded: ours stays off");
    gCCPInConstructor = YES;
    DMCCPApplyStyle(@"start");
    gCCPInConstructor = NO;
}

#if DEBUG
// ---- debug read-outs and triggers (ccp_*) --------------------------------------------------------------------------------------------------
static NSString *DMCCPGestures(UIView *v) {
    NSMutableArray *o = [NSMutableArray array];
    for (UIGestureRecognizer *g in v.gestureRecognizers) [o addObject:[NSString stringWithFormat:@"%@%@", NSStringFromClass([g class]), g.enabled ? @"" : @"(off)"]];
    return o.count ? [o componentsJoinedByString:@","] : @"-";
}
static void DMCCPTree(void) {   // ccp_tree: the overlay's views two levels down (class, frame, hidden, alpha, touches, recognizers), read-only
    UIViewController *ov = DMCCPFindOverlay();
    if (!ov.isViewLoaded) { DMLog(@"[ccpanel] tree: no overlay yet"); return; }
    DMLog([NSString stringWithFormat:@"[ccpanel] tree: overlay %@ view %@ hidden %d, window %@ level %.0f", NSStringFromClass([ov class]), NSStringFromCGRect(ov.view.frame), ov.view.hidden,
        NSStringFromClass([ov.view.window class]), ov.view.window.windowLevel]);
    for (UIView *v in ov.view.subviews) {
        NSString *extra = @"";
        if ([v isKindOfClass:[UIScrollView class]]) extra = [NSString stringWithFormat:@" content %@ offset %@ inset %@ scroll %d", NSStringFromCGSize(((UIScrollView *)v).contentSize),
            NSStringFromCGPoint(((UIScrollView *)v).contentOffset), NSStringFromUIEdgeInsets(((UIScrollView *)v).contentInset), ((UIScrollView *)v).scrollEnabled];
        DMLog([NSString stringWithFormat:@"[ccpanel]   %@ %@ hidden %d alpha %.2f touches %d gestures %@%@", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.hidden, v.alpha, v.userInteractionEnabled, DMCCPGestures(v), extra]);
        for (UIView *s in v.subviews) DMLog([NSString stringWithFormat:@"[ccpanel]     %@ %@ hidden %d alpha %.2f touches %d gestures %@ (%lu subviews)", NSStringFromClass([s class]), NSStringFromCGRect(s.frame), s.hidden, s.alpha,
            s.userInteractionEnabled, DMCCPGestures(s), (unsigned long)s.subviews.count]);
    }
    id lo = DMCCPIvarObject(gCCPGrid ?: DMCCGet(ov, @"moduleCollectionViewController"), "_layoutOptions");
    UIView *back = DMCCPIvarObject(ov, "_backgroundView");
    double weighting = DMCCTypes(back, @"weighting", "d16@0:8") ? ((double (*)(id, SEL))objc_msgSend)(back, NSSelectorFromString(@"weighting")) : -1;
    DMLog([NSString stringWithFormat:@"[ccpanel] tree: layout options %@, backdrop %@ hidden %d alpha %.2f weighting %.2f", lo, NSStringFromClass([back class]), back.hidden, back.alpha, weighting]);
}
static void DMCCPState(void) {   // ccp_state: the panel, its tiles and their frames
    DMLog([NSString stringWithFormat:@"[ccpanel] state: supported %d hooked %d on %d pending %d style-mac %d, overlay %@, panel %@ host alpha %.2f in %@, %lu modules, %lu tiles, expanded %@, page %@, locked %d, build %.2f ms",
        gCCPSupported, gCCPHooked, gCCPOn, gCCPPending, DMCCPStyleIsMac(), NSStringFromClass([gCCPOverlay class]), gCCPPanel ? NSStringFromCGRect(gCCPPanel.frame) : @"-", gCCPHost.alpha,
        NSStringFromClass([gCCPHost.superview class]), (unsigned long)gCCPContainers.count, (unsigned long)gCCPTiles.count, gCCPExpanded ?: @"-", [gCCPDetailTile tileID] ?: @"-", gCCPLocked, gCCPBuildMs]);
    int ccCopies = 0, dressed = 0;   // (Control Center's own status bar copies, and those dressed as our menu bar: none while ours shows, DMCCPanelOwnsCCBars)
    for (UIView *fg in gAllBarCopies.allObjects) {
        if (![NSStringFromClass([fg.window class]) isEqualToString:@"SBControlCenterWindow"]) continue;
        ccCopies++;
        if (objc_getAssociatedObject(fg, kLogoKey)) dressed++;
    }
    DMLog([NSString stringWithFormat:@"[ccpanel] state: Control Center's own status bar copies %d, dressed as our menu bar %d", ccCopies, dressed]);
    for (NSString *mid in gCCPOrder) {
        UIView *cv = gCCPContainers[mid];
        CGRect scr = cv.window ? [cv convertRect:cv.bounds toCoordinateSpace:cv.window.screen.coordinateSpace] : CGRectZero;
        int w = 0, h = 0; DMCCPAppleSize(mid, &w, &h);
        UIView *inner = [gCCPVCOf objectForKey:mid].viewIfLoaded;
        DMLog([NSString stringWithFormat:@"[ccpanel]   %@: %dx%d, frame %@ (screen centre %.0f,%.0f, on the screen %.1f x %.1f; bounds %@, scale %.3f; its controller's view %@ in %@)%@ in %@", mid, w, h, NSStringFromCGRect(cv.frame),
            CGRectGetMidX(scr), CGRectGetMidY(scr), scr.size.width, scr.size.height, NSStringFromCGRect(cv.bounds), cv.transform.a, NSStringFromCGRect(inner.frame), NSStringFromClass([inner.superview class]),
            [gCCPHidden containsObject:mid] ? @" HIDDEN stand-in" : @"", NSStringFromClass([cv.superview class])]);
    }
    for (id<DMCCTile> t in gCCPTiles) {
        UIView *v = [t tileView];
        CGRect scr = v.window ? [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace] : CGRectZero;
        DMLog([NSString stringWithFormat:@"[ccpanel]   tile %@: frame %@ (screen centre %.0f,%.0f)", [t tileID], NSStringFromCGRect(v.frame), CGRectGetMidX(scr), CGRectGetMidY(scr)]);
    }
}
static void DMCCPCheck(void) {   // ccp_check: UIKit's own containment rule for every adopted module (its parent = the controller nearest its view)
    int ok = 0, n = 0;
    SEL near = NSSelectorFromString(@"_viewControllerForAncestor");
    for (UIViewController *vc in gCCPByVC.keyEnumerator.allObjects) {
        n++;
        UIView *sup = vc.viewIfLoaded.superview;
        id nearest = [sup respondsToSelector:near] ? ((id (*)(id, SEL))objc_msgSend)(sup, near) : nil;
        BOOL good = vc.parentViewController == gCCPVC && nearest == gCCPVC && [vc.viewIfLoaded isDescendantOfView:gCCPPanel];
        if (good) ok++;
        else DMLog([NSString stringWithFormat:@"[ccpanel] check %@: parent %@, nearest %@, in our panel %d -- NOT CONSISTENT", [gCCPByVC objectForKey:vc], NSStringFromClass([vc.parentViewController class]),
            NSStringFromClass([nearest class]), [vc.viewIfLoaded isDescendantOfView:gCCPPanel]]);
    }
    DMLog([NSString stringWithFormat:@"[ccpanel] check: %d of %d modules consistent; our controller's parent %@", ok, n, NSStringFromClass([gCCPVC.parentViewController class])]);
}
// ccp_layers_<module>: one adopted container's views four levels down -- class, frame, hidden, alpha, the layer's opacity (model and on screen),
// a transform that is not the identity, running animations -- for a module that is in our panel but does not draw (read-only)
static void DMCCPLayers(NSString *mid) {
    UIView *root = gCCPContainers[mid];
    if (!root) { DMLog([NSString stringWithFormat:@"[ccpanel] layers: %@ not adopted", mid]); return; }
    NSMutableArray *todo = [NSMutableArray arrayWithObject:@[root, @0]];
    int n = 0;
    while (todo.count && n < 40) {
        NSArray *e = todo.firstObject; [todo removeObjectAtIndex:0];
        UIView *v = e[0]; int depth = [e[1] intValue];
        CALayer *l = v.layer, *pl = l.presentationLayer;
        DMLog([NSString stringWithFormat:@"[ccpanel] layers %@%@ %@ hidden %d alpha %.2f opacity %.2f/%.2f%@%@%@", [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0], NSStringFromClass([v class]),
            NSStringFromCGRect(v.frame), v.hidden, v.alpha, l.opacity, pl ? pl.opacity : -1.0, CATransform3DIsIdentity(l.transform) ? @"" : @" TRANSFORM", l.animationKeys.count ? [@" anim " stringByAppendingString:[l.animationKeys componentsJoinedByString:@","]] : @"",
            l.mask ? @" MASK" : @""]);
        n++;
        if (depth < 4) for (UIView *c in v.subviews) [todo addObject:@[c, @(depth + 1)]];
    }
}
static void DMCCPAPIReport(void) {   // ccp_api: every row of the table as this iPadOS has it
    for (size_t i = 0; i < sizeof(kDMCCPHooks) / sizeof(kDMCCPHooks[0]); i++) {
        Class c = objc_getClass(kDMCCPHooks[i].cls); Method m = c ? class_getInstanceMethod(c, sel_registerName(kDMCCPHooks[i].sel)) : NULL;
        DMLog([NSString stringWithFormat:@"[ccpanel] api hook %@ %s%s", DMCCPRowName(kDMCCPHooks[i].cls, kDMCCPHooks[i].sel, NO, NO), m ? method_getTypeEncoding(m) : "MISSING", kDMCCPHooks[i].part != kDMCCPCore ? " (optional)" : ""]);
    }
    for (size_t i = 0; i < sizeof(kDMCCPNeeds) / sizeof(kDMCCPNeeds[0]); i++) {
        const DMCCPNeedRow *r = &kDMCCPNeeds[i]; Class c = objc_getClass(r->cls);
        const char *t = NULL;
        if (r->ivar) { Ivar iv = c ? class_getInstanceVariable(c, r->sel) : NULL; t = iv ? ivar_getTypeEncoding(iv) : NULL; }
        else { Method m = c ? (r->meta ? class_getClassMethod(c, sel_registerName(r->sel)) : class_getInstanceMethod(c, sel_registerName(r->sel))) : NULL; t = m ? method_getTypeEncoding(m) : NULL; }
        DMLog([NSString stringWithFormat:@"[ccpanel] api %@ %s%s", DMCCPRowName(r->cls, r->sel, r->meta, r->ivar), t ?: "MISSING", r->optional ? " (optional)" : ""]);
    }
}
// ccp_gap_<s>: every frame's interval for s seconds, summed up at the end (late = over 1.5 frames): the spike's measure, no log while it runs.
@interface DMCCPGapWatch : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval last, start, until;
@property (nonatomic) int frames, late, missed; @property (nonatomic) double worst, nominal;
@property (nonatomic, strong) NSMutableArray<NSString *> *lates;
@end
@implementation DMCCPGapWatch
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = l.timestamp;
    double nominal = l.targetTimestamp - l.timestamp;
    if (nominal > 0.001) self.nominal = nominal;
    if (self.last > 0) {
        double dt = now - self.last;
        self.frames++;
        if (self.nominal > 0 && dt > self.nominal * 1.5) {
            self.late++; self.missed += (int)lround(dt / self.nominal) - 1;
            if (self.lates.count < 40) [self.lates addObject:[NSString stringWithFormat:@"%.0f:%.1f", (now - self.start) * 1000.0, dt * 1000.0]];
        }
        self.worst = MAX(self.worst, dt);
    }
    self.last = now;
    if (CACurrentMediaTime() > self.until) {
        [l invalidate];
        DMLog([NSString stringWithFormat:@"[ccgap] done: %d frames at %.1f ms, %d late (%d missed), worst %.1f ms; late at ms:interval %@", self.frames, self.nominal * 1000.0, self.late, self.missed,
            self.worst * 1000.0, [self.lates componentsJoinedByString:@" "]]);
    }
}
@end
static DMCCPGapWatch *gCCPGap;
static void DMCCPGapStart(double secs) {
    gCCPGap = [DMCCPGapWatch new];
    gCCPGap.lates = [NSMutableArray array];
    gCCPGap.start = CACurrentMediaTime(); gCCPGap.until = gCCPGap.start + MAX(0.3, MIN(10.0, secs));
    gCCPGap.link = [CADisplayLink displayLinkWithTarget:gCCPGap selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gCCPGap.link.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    DMLog([NSString stringWithFormat:@"[ccgap] start (%.1f s, panel on %d)", secs, gCCPOn]);
    [gCCPGap.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
// ccp_header: Apple's header over the panel -- its status bar copy, the grabber line, the chevron, the sensor indicator (the camera, microphone and
// location use) -- where each is on the screen and whether it shows, next to our panel's frame (read-only)
static NSString *DMCCPScreenRect(UIView *v) {
    if (![v isKindOfClass:[UIView class]]) return @"-";
    CGRect r = v.window ? [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace] : CGRectNull;
    return [NSString stringWithFormat:@"%@ %@ hidden %d alpha %.2f (shown %.2f)", NSStringFromClass([v class]), NSStringFromCGRect(r), v.hidden, v.alpha, DMEffectiveAlpha(v)];
}
static void DMCCPHeader(void) {
    UIViewController *ov = DMCCPFindOverlay();
    UIView *hp = DMCCPIvarObject(ov, "_headerPocketView");
    if (![hp isKindOfClass:[UIView class]]) { DMLog(@"[ccpanel] header: no header pocket view"); return; }
    DMLog([NSString stringWithFormat:@"[ccpanel] header: %@; our panel %@", DMCCPScreenRect(hp), gCCPPanel.window ? NSStringFromCGRect([gCCPPanel convertRect:gCCPPanel.bounds toCoordinateSpace:gCCPPanel.window.screen.coordinateSpace]) : @"-"]);
    for (NSString *name in @[@"_headerLineView", @"_headerChevronView", @"_compactSensorAttributionControl", @"_statusBar", @"_headerBackgroundView", @"_statusLabelView", @"_sensorAttributionExpandedWrapperView", @"_customBackgroundView"])
        DMLog([NSString stringWithFormat:@"[ccpanel] header %@: %@", name, DMCCPScreenRect(DMCCPIvarObject(hp, name.UTF8String))]);
    int showing = DMCCTypes(hp, @"isDisplayingSensorStatus", "B16@0:8") ? ((BOOL (*)(id, SEL))objc_msgSend)(hp, NSSelectorFromString(@"isDisplayingSensorStatus")) : -1;
    CGRect compact = DMCCTypes(hp, @"compactModeFrameForSensorView", kDMCCPRectType "16@0:8") ? ((CGRect (*)(id, SEL))objc_msgSend)(hp, NSSelectorFromString(@"compactModeFrameForSensorView")) : CGRectNull;
    Ivar iv = class_getInstanceVariable(object_getClass(hp), "_sensorAttributionEdgeInsets");
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    UIEdgeInsets ins = UIEdgeInsetsZero;
    if (t && !strncmp(t, "{UIEdgeInsets=", 14)) memcpy(&ins, (uint8_t *)(__bridge void *)hp + ivar_getOffset(iv), sizeof ins);
    DMLog([NSString stringWithFormat:@"[ccpanel] header: sensor status shown %d, compact frame %@ (header space), sensor insets %@; the overlay's leading status bar %@", showing, NSStringFromCGRect(compact),
        t ? NSStringFromUIEdgeInsets(ins) : @"?", DMCCPScreenRect(DMCCPIvarObject(ov, "_compactLeadingStatusBar"))]);
}
// ccp_keys: who has the hardware keyboard now (SpringBoard's keyboard focus: the app scene holding it, or none) -- read-only
static void DMCCPKeys(void) {
    id kfc = DMKeyboardFocusController();
    id scene = MSBDFocusHas(kfc, NSSelectorFromString(@"externalSceneWithFocus"), @"@@:") ? DMCall(kfc, @"externalSceneWithFocus") : nil;
    UIWindow *key = nil;
    for (UIWindow *w in DMAllWindows()) if (w.isKeyWindow) { key = w; break; }
    DMLog([NSString stringWithFormat:@"[ccpanel] keys: hardware keyboard %d, focus controller %@, the app scene with the focus %@ (%@), SpringBoard's key window %@ level %.0f, Control Center up %d, panel on %d, an assistive feature %d",
        DMHardwareKeyboardAttached(), kfc ? NSStringFromClass([kfc class]) : @"-", scene ? NSStringFromClass([scene class]) : @"none", DMBundleOfSceneID(scene) ?: @"-", key ? NSStringFromClass([key class]) : @"-", key.windowLevel,
        DMControlCenterActive(), DMCCPanelOn(), DMAXRunning()]);
}
// ccp_focus: what the assistive features have in focus now -- VoiceOver's (or Switch Control's) element, the focus system's item in Control Center's
// window (Full Keyboard Access moves that one) -- with its label and frame on the screen (read-only)
static NSString *DMCCPFocusName(id f) {
    if (!f) return @"none";
    NSString *label = [f respondsToSelector:@selector(accessibilityLabel)] ? [f accessibilityLabel] : nil;
    CGRect r = [f respondsToSelector:@selector(accessibilityFrame)] ? [f accessibilityFrame] : CGRectNull;
    return [NSString stringWithFormat:@"%@ \"%@\" %@%@", NSStringFromClass([f class]), label ?: @"", NSStringFromCGRect(r), [f isKindOfClass:[UIView class]] && [(UIView *)f isDescendantOfView:gCCPPanel] ? @" (in our panel)" : @""];
}
static void DMCCPFocus(void) {
    id vo = UIAccessibilityFocusedElement(UIAccessibilityNotificationVoiceOverIdentifier) ?: UIAccessibilityFocusedElement(UIAccessibilityNotificationSwitchControlIdentifier);
    UIWindow *ccw = gCCPHost.window;
    id item = nil;
    if (ccw) { UIFocusSystem *fs = [UIFocusSystem focusSystemForEnvironment:ccw]; item = fs.focusedItem; }
    DMLog([NSString stringWithFormat:@"[ccpanel] focus: VoiceOver %d %@; focus system in %@: %@; an assistive feature %d", UIAccessibilityIsVoiceOverRunning(), DMCCPFocusName(vo),
        ccw ? NSStringFromClass([ccw class]) : @"no window", DMCCPFocusName(item), DMAXRunning()]);
}
// ccp_vol: the media volume as the Sound tile reads it, exactly (to put it back after a test; read-only)
static void DMCCPVolume(void) {
    id av = DMCCTypes(objc_getClass("AVSystemController"), @"sharedAVSystemController", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(objc_getClass("AVSystemController"), NSSelectorFromString(@"sharedAVSystemController")) : nil;
    float v = -1; NSString *name = nil;
    BOOL ok = av && DMCCTypes(av, @"getActiveCategoryVolume:andName:", "B32@0:8^f16^@24") && ((BOOL (*)(id, SEL, float *, NSString **))objc_msgSend)(av, NSSelectorFromString(@"getActiveCategoryVolume:andName:"), &v, &name);
    DMLog([NSString stringWithFormat:@"[ccpanel] volume: %@ %.6f (%@)", ok ? @"read" : @"not read", v, name ?: @"-"]);
}
// ccp_axescape: VoiceOver's escape (its two-finger scrub) as UIKit hands it on: -accessibilityPerformEscape to the element in VoiceOver's focus, then
// to each view above it until one takes it
static void DMCCPAXEscape(void) {
    id f = UIAccessibilityFocusedElement(UIAccessibilityNotificationVoiceOverIdentifier);
    NSString *answered = @"nobody";
    for (id v = f; v; v = [v isKindOfClass:[UIView class]] ? [(UIView *)v superview] : nil) if ([v accessibilityPerformEscape]) { answered = NSStringFromClass([v class]); break; }
    DMLog([NSString stringWithFormat:@"[ccpanel] VoiceOver's escape from %@: taken by %@", f ? NSStringFromClass([f class]) : @"no focus", answered]);
}
// ccp_dump_<name>: Apple's Control Center as it is now, into /tmp/msb-ccp-dump-<name>.txt (read-only) -- every view of Apple's overlay (ours left
// out; a module's own views four levels under its container: deeper is its content) with its frame, size, transform, alpha, hidden flag, touches
// and recognizers, a material's weighting; the header's own alphas; the grid's controllers and views in their order, the overlay's controllers;
// Control Center's status bar copies (dressed as our bar or not, held or not); what the panel keeps of Apple's. iPadOS's look after a live switch
// compared line for line with a start's (1.8.0 regression F1).
static void DMCCPDumpView(UIView *v, int depth, int below, NSMutableString *out, int *n) {
    if (!v || v == (UIView *)gCCPHost || *n > 2000) return;
    (*n)++;
    NSMutableString *l = [NSMutableString stringWithFormat:@"%@%@ f%@ b%@", [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0], NSStringFromClass([v class]),
        NSStringFromCGRect(v.frame), NSStringFromCGSize(v.bounds.size)];
    if (!CGAffineTransformIsIdentity(v.transform)) [l appendFormat:@" t%@", NSStringFromCGAffineTransform(v.transform)];
    else if (!CATransform3DIsIdentity(v.layer.transform)) [l appendString:@" t3D"];
    [l appendFormat:@" a%.3f h%d", v.alpha, v.hidden];
    if (fabs(v.layer.opacity - v.alpha) > 0.0005) [l appendFormat:@" o%.3f", v.layer.opacity];
    if (!v.userInteractionEnabled) [l appendString:@" noTouch"];
    if (v.clipsToBounds) [l appendString:@" clip"];
    if (DMCCTypes(v, @"weighting", "d16@0:8")) [l appendFormat:@" weighting %.3f", ((double (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"weighting"))];
    NSString *mid = [v isKindOfClass:objc_getClass(kDMCCPContainerView)] ? DMCCPModuleID(v) : nil;
    if (mid) [l appendFormat:@" module %@", mid];
    for (UIGestureRecognizer *g in v.gestureRecognizers) [l appendFormat:@" g:%@%@", NSStringFromClass([g class]), g.enabled ? @"" : @"(off)"];
    [out appendFormat:@"%@\n", l];
    if (mid) below = 0; else if (below >= 0) below++;
    if (below >= 4) return;
    for (UIView *s in v.subviews) DMCCPDumpView(s, depth + 1, below, out, n);
}
static void DMCCPDump(NSString *name) {
    UIViewController *ov = DMCCPFindOverlay();
    NSMutableString *out = [NSMutableString stringWithFormat:@"dump %@: style-mac %d on %d hooked %d shown %d presentationState %lld\n", name, DMCCPStyleIsMac(), gCCPOn, gCCPHooked, gCCPShown, DMCCPPresentationState()];
    if (!ov.isViewLoaded) { [out appendString:@"no overlay yet\n"]; }
    else {
        UIViewController *grid = gCCPGrid ?: DMCCGet(ov, @"moduleCollectionViewController");
        UIView *home = DMCCGet(grid, @"moduleCollectionView"), *hp = DMCCPIvarObject(ov, "_headerPocketView");
        NSMutableArray *a = [NSMutableArray array];
        for (UIViewController *c in ov.childViewControllers) [a addObject:NSStringFromClass([c class])];
        [out appendFormat:@"overlay children: %@\n", [a componentsJoinedByString:@" "]];
        [a removeAllObjects]; for (UIViewController *c in grid.childViewControllers) [a addObject:DMCCPModuleID(c) ?: NSStringFromClass([c class])];
        [out appendFormat:@"grid children: %@\n", [a componentsJoinedByString:@" "]];
        [a removeAllObjects]; for (UIView *s in home.subviews) [a addObject:DMCCPModuleID(s) ?: NSStringFromClass([s class])];
        [out appendFormat:@"grid views (%@): %@\n", NSStringFromClass([home class]), [a componentsJoinedByString:@" "]];
        for (NSString *g in @[@"statusBarAlpha", @"contentAlphaMultiplier", @"chevronAlpha", @"sensorStatusViewAlpha"])
            if (DMCCTypes(hp, g, "d16@0:8")) [out appendFormat:@"header %@ %.3f\n", g, ((double (*)(id, SEL))objc_msgSend)(hp, NSSelectorFromString(g))];
        UIView *back = DMCCPIvarObject(ov, "_backgroundView");   // (this overlay's: gCCPOverlay is set only once the panel has been on)
        [out appendFormat:@"backdrop %@ hidden %d alpha %.3f\n", NSStringFromClass([back class]), back.hidden, back.alpha];
        int n = 0;
        DMCCPDumpView(ov.view, 0, -1, out, &n);
        [out appendFormat:@"(%d views)\n", n];
    }
    for (UIView *fg in gAllBarCopies.allObjects) {   // (Control Center's status bar copies: the header's, inside CCUIStatusBar, and the full-width one)
        if (![NSStringFromClass([fg.window class]) isEqualToString:@"SBControlCenterWindow"]) continue;
        BOOL inHeader = NO; for (UIView *v = fg.superview; v; v = v.superview) if ([NSStringFromClass([v class]) isEqualToString:@"CCUIStatusBar"]) { inHeader = YES; break; }
        UIView *modern = fg.superview.superview;
        [out appendFormat:@"bar copy %@: frame %@ alpha %.3f shown %.3f hidden %d, dressed %d held %d, its bar %@ alpha %.3f\n", inHeader ? @"in the header" : @"full width", NSStringFromCGRect(fg.frame), fg.alpha, DMEffectiveAlpha(fg),
            fg.hidden, objc_getAssociatedObject(fg, kLogoKey) != nil, [objc_getAssociatedObject(fg, kHoldKey) boolValue], NSStringFromClass([modern class]), modern.alpha];
    }
    [out appendFormat:@"kept: backdrop %d, headers %lu, containers %lu\n", gCCPHidBackdrop != nil, (unsigned long)gCCPAppleBarHeaders.allObjects.count, (unsigned long)gCCPAppleKeeps.count];
    for (UIView *h in gCCPAppleBarHeaders.allObjects) { MSBDCCApple k = DMCCPAppleBarOf(h); [out appendFormat:@"kept: a header's status bar alpha %.3f (kept %d)\n", k.apple, k.kept]; }
    for (DMCCPAppleKeep *k in gCCPAppleKeeps) [out appendFormat:@"kept: %@ after %lu views in %@, hidden %d, %lu transforms, %lu alphas\n", DMCCPModuleID(k.cv) ?: @"?", (unsigned long)k.before.count, NSStringFromClass([k.home class]), k.hidden,
        (unsigned long)k.transforms.count, (unsigned long)k.alphas.count];
    NSString *path = [NSString stringWithFormat:@"/tmp/msb-ccp-dump-%@.txt", name];
    BOOL ok = [out writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    DMLog([NSString stringWithFormat:@"[ccpanel] dump %@: %@ (%lu lines)", name, ok ? path : @"NOT written", (unsigned long)[out componentsSeparatedByString:@"\n"].count - 1]);
}
static void DMCCPDebugTrigger(NSString *cmd) {
    if ([cmd hasPrefix:@"ccp_calc_"]) DMCCAutoAddCalcDebug(cmd);   // (1.9.0, 274: the Calculator control's look)
    else if ([cmd isEqualToString:@"ccp_state"]) DMCCPState();
    else if ([cmd hasPrefix:@"ccp_dump_"]) DMCCPDump([cmd substringFromIndex:9]);
    else if ([cmd isEqualToString:@"ccp_axescape"]) DMCCPAXEscape();
    else if ([cmd isEqualToString:@"ccp_focus"]) DMCCPFocus();
    else if ([cmd isEqualToString:@"ccp_vol"]) DMCCPVolume();
    else if ([cmd isEqualToString:@"ccp_header"]) DMCCPHeader();
    else if ([cmd isEqualToString:@"ccp_keys"]) DMCCPKeys();
    else if ([cmd isEqualToString:@"ccp_tree"]) DMCCPTree();
    else if ([cmd isEqualToString:@"ccp_check"]) DMCCPCheck();
    else if ([cmd isEqualToString:@"ccp_api"]) DMCCPAPIReport();
    else if ([cmd isEqualToString:@"ccp_apply"]) DMCCPApplyStyle(@"debug");
    else if ([cmd hasPrefix:@"ccp_gap_"]) DMCCPGapStart([[cmd substringFromIndex:8] doubleValue]);
    else if ([cmd isEqualToString:@"ccp_open"] || [cmd isEqualToString:@"ccp_close"]) {   // (Apple's own present / dismiss, as our Control Center icon calls them)
        id cc = DMControlCenterController();
        SEL s = NSSelectorFromString([cmd hasSuffix:@"_open"] ? @"presentAnimated:" : @"dismissAnimated:");
        if (DMCCTypes(cc, NSStringFromSelector(s), "v20@0:8B16")) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, s, YES);
        DMLog([NSString stringWithFormat:@"[ccpanel] %@ through %@", cmd, cc ? NSStringFromClass([cc class]) : @"no controller"]);
    }
    else if ([cmd hasPrefix:@"ccp_expand_"]) { NSString *mid = [cmd substringFromIndex:11]; DMLog([NSString stringWithFormat:@"[ccpanel] expand %@: %d", mid, DMCCPanelExpandModule(mid)]); }
    else if ([cmd hasPrefix:@"ccp_detail_"]) {
        NSString *tid = [cmd substringFromIndex:11];
        for (id<DMCCTile> t in gCCPTiles) if ([[t tileID] isEqualToString:tid]) DMCCPanelOpenDetail(t);
    }
    else if ([cmd isEqualToString:@"ccp_back"]) DMCCPanelCloseDetail(YES);
    else if ([cmd hasPrefix:@"ccp_layers_"]) DMCCPLayers([cmd substringFromIndex:11]);
    else if ([cmd hasPrefix:@"ccp_first_"]) {   // ccp_first_<module>: that module first in the user's list, as a drag in Settings (tests: a reorder while running)
        NSString *mid = [cmd substringFromIndex:10];
        id provider = DMCCSettingsProvider();
        NSArray *list = DMCCGet(provider, @"orderedUserEnabledModuleIdentifiers");
        if (![list isKindOfClass:[NSArray class]] || ![list containsObject:mid]) { DMLog([NSString stringWithFormat:@"[ccpanel] first %@: not in the user's list", mid]); return; }
        NSMutableArray *m = [list mutableCopy]; [m removeObject:mid]; [m insertObject:mid atIndex:0];
        ((void (*)(id, SEL, id))objc_msgSend)(provider, NSSelectorFromString(@"setAndSaveOrderedUserEnabledModuleIdentifiers:"), m);
        DMLog([NSString stringWithFormat:@"[ccpanel] first %@: the user's list now starts %@", mid, [[m subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)4, m.count))] componentsJoinedByString:@", "]]);
    }
}
#endif
// ==== END SECTION: CCPanel.h ====
// ==== SECTION: CCTiles.h ====
// CCTiles.h -- our own Control Center's Mac tiles (1.8.0 P3; plans/control-center-1.8.0.md 1.1, 2.4-2.7): Connectivity (Airplane Mode, Wi-Fi,
// Bluetooth), Display, Sound and Now Playing, drawn by us in the panel through its tile interface (CCPanel.h DMCCTile), in place of P2's
// placeholders, with their detail pages. Included once by StatusBar.x, right after CCPanel.h. Where its parts go: common/CCTileLogic.h (plain C,
// tools/test-cctiles.sh).
//  - Connectivity (2 x 2): a row each for Airplane Mode, Wi-Fi and Bluetooth (KT 3 Nov: Airplane Mode in AirDrop's place, at the top). Its round
//    button switches it (Airplane Mode as Control Center's own button does, AppSupport's RadiosPreferences, its button Apple's orange when on;
//    Wi-Fi as the Wi-Fi menu's switch does, WiFiMenu.h DMWiFiSetPower; Bluetooth as Settings' switch, BluetoothManager.framework). The rest of
//    Wi-Fi's and Bluetooth's rows opens their page: Wi-Fi's is the Wi-Fi menu's own rows (DMWiFiMenuItems, scanning only while the page is open;
//    a row closes Control Center first, DMCloseThen asks DMRowsHost), Bluetooth's the switch, the paired devices (a tap connects or disconnects)
//    and Bluetooth Settings…; Airplane Mode has no page (nor in Apple's module). A hold opens Apple's own Connectivity module expanded (AirDrop,
//    Personal Hotspot), out of the tile.
//  - Display (4 x 1): the brightness, set the way the brightness keys set it (SpringBoard's SBDisplayBrightnessController, BrightnessKey.x), read
//    from UIScreen; its chevron or a hold opens Apple's Display module expanded from the tile (Dark Mode, Night Shift, True Tone).
//  - Sound (4 x 1): the media volume (AVSystemController's active category, as the volume buttons change it); its chevron opens our Sound page,
//    the Audio menu's own rows (DMAudioMenuItems) with Sound Settings…; a hold opens Apple's volume module expanded.
//  - Now Playing (4 x 1): MediaRemote's now playing title, artist and artwork (decoded off the main thread), play / pause and next; a tap elsewhere
//    on it opens Apple's Now Playing module expanded from the tile.
// Every private class and call is asked through a table of the type encodings read on 15.6.1 and 17.5.1 (DMCCTCheck): a part whose rows are not
// all there falls back (a Bluetooth page with only its Settings row, a greyed slider whose chevron and hold still open Apple's module, ...);
// none of it can end SpringBoard. Nothing runs while Control Center is closed: the system's notifications only mark a tile's state as old, and it is read once at
// the next presentation (tileWillPresent); scans and observers that keep a page current run only while it is open; the screen going off closes
// Control Center and stops them (DMCCTScreenOff). Logs never name a network, a device or a track: a short hash or a count.
// Assistive features: each part is one element with its name, its value and what using it does (a Connectivity row switches, its "Show Details"
// action opens its page; the sliders are adjustable, 1/16 a step; the player's buttons), and the panel reads them in its order on the screen.
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
#include <os/lock.h>
#include "../common/CCTileLogic.h"

static BOOL gCCTShown = NO;          // Control Center is presented (tileWillPresent to tileDidDismiss): while not, the observers only mark states old
static NSMutableArray<dispatch_block_t> *gCCTAfterClose;   // (a row's action that waits for Control Center to have closed: DMCCTCloseThen)
static unsigned gCCTAfterCloseGen = 0;
#if DEBUG
static int gCCTFakeBT = 0;           // (tests: cct_btfake_<n> -- 1 off, 2 on with no device, 3 on with two made-up devices, one connected; 0 the real state)
static int gCCTFakeAirplane = -1;    // (tests: cct_apfake_<0|1> -- shown off / on, a tap changes only this, the radio is never asked; -1 the real state)
static int gCCTFakeNow = 0;          // (tests: cct_npfake_<n> -- 1 a made-up track playing, 2 paused; the buttons only log. 0 the real state)
#endif

// ---- the API table ---------------------------------------------------------------------------------------------------------------------------
// What the tiles ask, with the types read on 15.6.1 (M1) and 17.5.1 (17.5): the same there (1.8.0 P3 probe, 3 Nov; RadiosPreferences' rows from
// 17.5.1's own cache, 3 Nov, and the build's table on both). Each part is usable only with all of its rows (DMCCTCheck, at the panel's build: the
// frameworks are loaded then; one missing is opened once, never earlier).
typedef struct { const char *cls, *sel, *enc; BOOL meta; int part; } DMCCTNeedRow;
enum { kDMCCTPartBT = 0, kDMCCTPartBTDevices, kDMCCTPartAirplane, kDMCCTPartBright, kDMCCTPartVolume, kDMCCTParts };
static const DMCCTNeedRow kDMCCTNeeds[] = {
    { "BluetoothManager", "sharedInstance", "@16@0:8", YES, kDMCCTPartBT },
    { "BluetoothManager", "available", "B16@0:8", NO, kDMCCTPartBT },
    { "BluetoothManager", "powered", "B16@0:8", NO, kDMCCTPartBT },
    { "BluetoothManager", "enabled", "B16@0:8", NO, kDMCCTPartBT },
    { "BluetoothManager", "setPowered:", "B20@0:8B16", NO, kDMCCTPartBT },
    { "BluetoothManager", "setEnabled:", "B20@0:8B16", NO, kDMCCTPartBT },
    { "BluetoothManager", "pairedDevices", "@16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothManager", "connectedDevices", "@16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothDevice", "name", "@16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothDevice", "address", "@16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothDevice", "connected", "B16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothDevice", "connect", "v16@0:8", NO, kDMCCTPartBTDevices },
    { "BluetoothDevice", "disconnect", "v16@0:8", NO, kDMCCTPartBTDevices },
    { "RadiosPreferences", "initWithQueue:", "@24@0:8@16", NO, kDMCCTPartAirplane },
    { "RadiosPreferences", "airplaneMode", "B16@0:8", NO, kDMCCTPartAirplane },
    { "RadiosPreferences", "setAirplaneMode:", "v20@0:8B16", NO, kDMCCTPartAirplane },
    { "RadiosPreferences", "refresh", "v16@0:8", NO, kDMCCTPartAirplane },
    { "RadiosPreferences", "setDelegate:", "v24@0:8@16", NO, kDMCCTPartAirplane },
    { "SBDisplayBrightnessController", "setBrightnessLevel:animated:", "B24@0:8f16B20", NO, kDMCCTPartBright },
    { "AVSystemController", "sharedAVSystemController", "@16@0:8", YES, kDMCCTPartVolume },
    { "AVSystemController", "getActiveCategoryVolume:andName:", "B32@0:8^f16^@24", NO, kDMCCTPartVolume },
    { "AVSystemController", "setActiveCategoryVolumeTo:", "B20@0:8f16", NO, kDMCCTPartVolume },
};
static BOOL gCCTPart[kDMCCTParts];
// MediaRemote (Now Playing): C functions, looked up once.
typedef void (*DMCCTMRInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*DMCCTMRPlayingFn)(dispatch_queue_t, void (^)(Boolean));
typedef void (*DMCCTMRRegisterFn)(dispatch_queue_t);
typedef Boolean (*DMCCTMRSendFn)(uint32_t, CFDictionaryRef);
typedef void (*DMCCTMRDisplayIDFn)(dispatch_queue_t, void (^)(CFStringRef));
static struct { DMCCTMRInfoFn info; DMCCTMRPlayingFn playing; DMCCTMRRegisterFn reg; DMCCTMRSendFn send; DMCCTMRDisplayIDFn app; BOOL ok; } gCCTMR;
static NSString *gCCTMRInfoNote, *gCCTMRPlayingNote, *gCCTMRAppNote, *gCCTVolumeNote;   // (the notifications' names, from the frameworks' own constants)
enum { kDMCCTMRTogglePlayPause = 2, kDMCCTMRNextTrack = 4 };
static NSString *DMCCTFrameworkString(const char *framework, const char *symbol) {   // (an exported NSString constant, nil where it is not)
    void *h = dlopen(framework, RTLD_LAZY | RTLD_NOLOAD) ?: dlopen(framework, RTLD_LAZY);
    void **p = h ? dlsym(h, symbol) : NULL;
    id s = p ? (__bridge id)*p : nil;
    return [s isKindOfClass:[NSString class]] ? s : nil;
}
static BOOL DMCCTRowOK(const DMCCTNeedRow *r) {
    Class c = objc_getClass(r->cls);
    Method m = !c ? NULL : r->meta ? class_getClassMethod(c, sel_registerName(r->sel)) : class_getInstanceMethod(c, sel_registerName(r->sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && !strcmp(t, r->enc);
}
// Once, at the panel's build (CCPanel.h DMCCPMakeViews, when Apple builds Control Center: its Connectivity module has loaded BluetoothManager and
// AppSupport by then; a framework not loaded yet is opened here, at that time only).
static void DMCCTCheck(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    if (!objc_getClass("BluetoothManager")) dlopen("/System/Library/PrivateFrameworks/BluetoothManager.framework/BluetoothManager", RTLD_LAZY);
    if (!objc_getClass("RadiosPreferences")) dlopen("/System/Library/PrivateFrameworks/AppSupport.framework/AppSupport", RTLD_LAZY);
    if (!objc_getClass("AVSystemController")) dlopen("/System/Library/PrivateFrameworks/Celestial.framework/Celestial", RTLD_LAZY);
    for (int p = 0; p < kDMCCTParts; p++) gCCTPart[p] = YES;
    NSMutableArray *missing = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(kDMCCTNeeds) / sizeof(kDMCCTNeeds[0]); i++) {
        if (DMCCTRowOK(&kDMCCTNeeds[i])) continue;
        gCCTPart[kDMCCTNeeds[i].part] = NO;
        [missing addObject:[NSString stringWithFormat:@"%c[%s %s]", kDMCCTNeeds[i].meta ? '+' : '-', kDMCCTNeeds[i].cls, kDMCCTNeeds[i].sel]];
    }
    if (!gCCTPart[kDMCCTPartBT]) gCCTPart[kDMCCTPartBTDevices] = NO;
    void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    gCCTMR.info = mr ? (DMCCTMRInfoFn)dlsym(mr, "MRMediaRemoteGetNowPlayingInfo") : NULL;
    gCCTMR.playing = mr ? (DMCCTMRPlayingFn)dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") : NULL;
    gCCTMR.reg = mr ? (DMCCTMRRegisterFn)dlsym(mr, "MRMediaRemoteRegisterForNowPlayingNotifications") : NULL;
    gCCTMR.send = mr ? (DMCCTMRSendFn)dlsym(mr, "MRMediaRemoteSendCommand") : NULL;
    gCCTMR.app = mr ? (DMCCTMRDisplayIDFn)dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationDisplayID") : NULL;
    const char *mrPath = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote";
    gCCTMRInfoNote = DMCCTFrameworkString(mrPath, "kMRMediaRemoteNowPlayingInfoDidChangeNotification");
    gCCTMRPlayingNote = DMCCTFrameworkString(mrPath, "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification");
    gCCTMRAppNote = DMCCTFrameworkString(mrPath, "kMRMediaRemoteNowPlayingApplicationDidChangeNotification");
    gCCTMR.ok = gCCTMR.info && gCCTMR.playing && gCCTMR.reg && gCCTMR.send && gCCTMRInfoNote && gCCTMRPlayingNote;
    if (!gCCTMR.ok) [missing addObject:@"MediaRemote's now playing functions"];
    gCCTVolumeNote = DMCCTFrameworkString("/System/Library/PrivateFrameworks/Celestial.framework/Celestial", "AVSystemController_SystemVolumeDidChangeNotification");   // ("SystemVolumeDidChange" on 15 and 17)
    DMLog([NSString stringWithFormat:@"[cctiles] API: Airplane Mode %d, Bluetooth %d (devices %d), brightness %d, volume %d (its notification %@), now playing %d%@", gCCTPart[kDMCCTPartAirplane],
        gCCTPart[kDMCCTPartBT], gCCTPart[kDMCCTPartBTDevices], gCCTPart[kDMCCTPartBright], gCCTPart[kDMCCTPartVolume], gCCTVolumeNote ?: @"none", gCCTMR.ok,
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
}

// ---- shared look ---------------------------------------------------------------------------------------------------------------------------
static UIColor *DMCCTPlatterColor(void) {   // (a tile on the panel's material, as P2's placeholders and macOS's tiles)
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.10] : [UIColor colorWithWhite:0.0 alpha:0.05];
    }];
}
static UIColor *DMCCTOffCircleColor(void) {   // (a round button that is off)
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.09];
    }];
}
static UIView *DMCCTPlatter(void) {
    UIView *v = [UIView new];
    v.backgroundColor = DMCCTPlatterColor();
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;   // (our content stays English, left to right: our menus' rule)
    return v;
}
// The panel's size (Settings' Control Center Size, CCPanel.h gCCPSize; CCLayout.h MSBDCCSize): a tile lays its parts out at its frame's own size
// (its bounds over the size) and puts them, its text and its symbols at the size -- drawn at it, never a picture made smaller.
static CGFloat DMCCTSize(void) { return gCCPSize > 0.0 && gCCPSize <= 1.0 ? gCCPSize : 1.0; }
static CGRect DMCCTAt(CGRect r) { return MSBDCCScaleRect(r, DMCCTSize()); }
static CGFloat DMCCTCorner(void) { return MIN(18.0, round(gCCPMetrics.unit * 0.26)) * DMCCTSize(); }
// Bluetooth's rune, drawn (SF Symbols has none), as a template image for a round button, cached by height.
static UIImage *DMCCTBluetoothGlyph(CGFloat height) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    if (!cache) { cache = [NSMutableDictionary dictionary]; MSBDOnMemoryPressure(^{ [cache removeAllObjects]; }); }
    NSString *key = [NSString stringWithFormat:@"%.1f", height];
    if (cache[key]) return cache[key];
    if (cache.count >= 16) [cache removeAllObjects];
    CGFloat H = height, W = ceil(H * 0.62);
    UIImage *img = [MSBDStandardImageRenderer(CGSizeMake(W, H)) imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIColor blackColor] setStroke];
        UIBezierPath *p = [UIBezierPath bezierPath];
        CGFloat lw = MAX(1.4, H * 0.11), cx = W / 2.0, l = lw / 2.0 + W * 0.06, r = W - lw / 2.0 - W * 0.06;
        [p moveToPoint:CGPointMake(l, H * 0.73)];
        [p addLineToPoint:CGPointMake(r, H * 0.29)]; [p addLineToPoint:CGPointMake(cx, lw / 2.0)]; [p addLineToPoint:CGPointMake(cx, H - lw / 2.0)];
        [p addLineToPoint:CGPointMake(r, H * 0.71)]; [p addLineToPoint:CGPointMake(l, H * 0.27)];
        p.lineWidth = lw; p.lineJoinStyle = kCGLineJoinRound; p.lineCapStyle = kCGLineCapRound;
        [p stroke];
    }];
    img = [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    cache[key] = img;
    return img;
}
// A symbol at a size, made once (the first making of a symbol reads it from the system's glyphs: 7 ms of a first presentation on the 17.5 for the
// speaker's waves, 1.8.0~t05): the same image every time after, so a view given it again changes nothing.
static UIImage *DMCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    if (!cache) { cache = [NSMutableDictionary dictionary]; MSBDOnMemoryPressure(^{ [cache removeAllObjects]; }); }
    NSString *key = [NSString stringWithFormat:@"%@/%.1f/%ld", name, pt, (long)w];
    UIImage *img = cache[key];
    if (!img) {
        if (cache.count >= 64) [cache removeAllObjects];
        img = [UIImage systemImageNamed:name withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt weight:w]];
        if (img) cache[key] = img;
    }
    return img;
}

// ---- rows that close Control Center (DMCloseThen, StatusBar.x) -----------------------------------------------------------------------------
// A row of a page (a menu's own row: Wi-Fi's networks, Settings links) closes Control Center instead of a menu, and its action runs once Apple's
// dismissal is done (-_didDismiss: DMCCTPanelDidDismiss) -- our password sheet, Settings: our menu window lies under Control Center's, and Settings
// would open behind it. A close that never comes (Control Center already on its way away) runs them a second later.
static void DMCCTRunAfterClose(NSString *why) {
    NSArray<dispatch_block_t> *todo = gCCTAfterClose;
    gCCTAfterClose = nil;
    if (!todo.count) return;
    DMLog([NSString stringWithFormat:@"[cctiles] %lu row action(s) after Control Center closed (%@)", (unsigned long)todo.count, why]);
    for (dispatch_block_t b in todo) b();
}
static dispatch_block_t DMCCTCloseThen(dispatch_block_t action) {
    dispatch_block_t a = [action copy];
    return ^{
        if (!gCCTAfterClose) gCCTAfterClose = [NSMutableArray array];
        if (a) [gCCTAfterClose addObject:a];
        unsigned gen = ++gCCTAfterCloseGen;
        DMLog(@"[cctiles] a row of a page: Control Center closes first");
        DMCCPanelDismiss();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gen == gCCTAfterCloseGen) DMCCTRunAfterClose(@"no close seen in 1 s"); });
    };
}
// The rows of a page, made by a menu's own builder with DMCloseThen closing Control Center (and, on the Lock Screen, the rows that need Settings
// or our menu window greyed: DMRowsHostLocked).
static NSArray *DMCCTRows(NSArray *(^builder)(void)) {
    int was = gDMRowsHost;
    gDMRowsHost = DMCCPanelLocked() ? kDMRowsHostCCLocked : kDMRowsHostCC;
    NSArray *items = builder();
    gDMRowsHost = was;
    return items;
}

// ---- a page: a menu's rows in the panel --------------------------------------------------------------------------------------------------
// Rows as the menus have them (DMRow, DMSliderRow, switch rows; NSNull a divider), each its menu height (DMPanelItemHeight), without the menu's
// material (the panel has its own). Filled again in place when what it shows changed (the page's height follows: DMCCPanelDetailResized).
@interface DMCCTPageView : UIView
- (void)dm_fill:(NSArray *)items;
@end
@implementation DMCCTPageView
- (void)dm_fill:(NSArray *)items {
    for (UIView *v in [self.subviews copy]) [v removeFromSuperview];
    CGFloat w = self.bounds.size.width, y = 0;
    for (id it in items) {
        CGFloat rh = DMPanelItemHeight(it);
        if (it == [NSNull null]) {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(8.0, y + (rh - kDividerH) / 2.0, w - 16.0, kDividerH)];
            line.backgroundColor = DMMenuDividerColor();
            [self addSubview:line];
        } else {
            UIView *row = it;
            row.frame = CGRectMake(0, y, w, rh);
            [self addSubview:row];
        }
        y += rh;
    }
    CGRect f = self.frame; f.size.height = y; self.frame = f;
    DMForceLeftToRight(self, 0);   // (our rows stay left to right in a right-to-left language, as the menus)
}
@end
static DMCCTPageView *DMCCTPageMake(NSArray *items, CGFloat width) {
    DMCCTPageView *p = [[DMCCTPageView alloc] initWithFrame:CGRectMake(0, 0, width, 1)];
    [p dm_fill:items];
    return p;
}
// A switch row of ours ("Bluetooth"), as the Wi-Fi menu's first row.
@interface DMCCTSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@implementation DMCCTSwitchRow
- (instancetype)initWithTitle:(NSString *)title on:(BOOL)on enabled:(BOOL)enabled onChange:(void (^)(BOOL))onChange {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _label = [UILabel new];
    _label.text = title; _label.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightSemibold]; _label.textColor = [UIColor labelColor];
    _label.isAccessibilityElement = NO;   // (the switch carries the name)
    [self addSubview:_label];
    _toggle = [UISwitch new];
    _toggle.accessibilityLabel = title; _toggle.on = on; _toggle.enabled = enabled; _toggle.onTintColor = [UIColor systemBlueColor];
    _toggle.transform = CGAffineTransformMakeScale(0.72, 0.72);
    void (^change)(BOOL) = [onChange copy];
    __weak UISwitch *weakToggle = _toggle;
    [_toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakToggle && change) change(weakToggle.on); }] forControlEvents:UIControlEventValueChanged];
    [self addSubview:_toggle];
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(gDMBarSize, kWiFiSwitchRowH); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = self.toggle.bounds.size;
    self.toggle.center = CGPointMake(self.bounds.size.width - 12.0 - s.width * 0.72 / 2.0, self.bounds.size.height / 2.0);
    self.label.frame = CGRectMake(16.0, 0.0, self.bounds.size.width - 32.0 - s.width * 0.72, self.bounds.size.height);
}
@end

// ---- Wi-Fi's state (WiFiMenu.h: SpringBoard's own cached values) -----------------------------------------------------------------------
static BOOL DMCCTWiFiPageShown(void);
static void DMCCTWiFiToggle(void) {
#if DEBUG
    if (gWiFiFakeState) { gWiFiFakeState = gWiFiFakeState == 1 ? 3 : 1; DMLog([NSString stringWithFormat:@"[cctiles] Wi-Fi button (test state now %d): nothing switched", gWiFiFakeState]); DMWiFiListChanged(); return; }
#endif
    DMWiFiSetPower(!DMWiFiPowered());   // (the Wi-Fi menu's own switch: real on / off, as Settings' -- not Control Center's "until tomorrow")
}

// ---- Bluetooth (BluetoothManager.framework: Settings' Bluetooth switch and its device list) ------------------------------------------------
// The manager is SpringBoard's own (it shows Bluetooth in the status bar): +sharedInstance, asked only once our panel exists. Its daemon attaches
// after a start (-available NO until then: "Unavailable").
#if DEBUG
@interface DMCCTFakeDevice : NSObject
@property (nonatomic, copy) NSString *name, *address;
@property (nonatomic) BOOL connected;
@end
@implementation DMCCTFakeDevice
@end
static NSArray *gCCTFakeDevices;
#endif
static id DMCCTBT(void) {
    if (!gCCTPart[kDMCCTPartBT]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("BluetoothManager"), NSSelectorFromString(@"sharedInstance"));
}
static BOOL DMCCTBTBool(NSString *sel) { id bt = DMCCTBT(); return bt && ((BOOL (*)(id, SEL))objc_msgSend)(bt, NSSelectorFromString(sel)); }
static BOOL DMCCTBTAvailable(void) {
#if DEBUG
    if (gCCTFakeBT) return YES;
#endif
    return DMCCTBTBool(@"available");
}
static BOOL DMCCTBTPowered(void) {
#if DEBUG
    if (gCCTFakeBT) return gCCTFakeBT >= 2;
#endif
    return DMCCTBTBool(@"powered");
}
static NSArray *DMCCTBTDevices(BOOL connectedOnly) {   // (paired, the connected ones first, then by name)
#if DEBUG
    if (gCCTFakeBT) {
        if (gCCTFakeBT < 3) return @[];
        if (!gCCTFakeDevices) {
            DMCCTFakeDevice *a = [DMCCTFakeDevice new]; a.name = @"Test Headphones"; a.address = @"00:00:00:00:00:01"; a.connected = YES;
            DMCCTFakeDevice *b = [DMCCTFakeDevice new]; b.name = @"Test Keyboard With A Very Long Name"; b.address = @"00:00:00:00:00:02";
            gCCTFakeDevices = @[a, b];
        }
        return connectedOnly ? [gCCTFakeDevices filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"connected == YES"]] : gCCTFakeDevices;
    }
#endif
    id bt = DMCCTBT();
    if (!bt || !gCCTPart[kDMCCTPartBTDevices]) return @[];
    NSArray *list = ((id (*)(id, SEL))objc_msgSend)(bt, NSSelectorFromString(connectedOnly ? @"connectedDevices" : @"pairedDevices"));
    if (![list isKindOfClass:[NSArray class]]) return @[];
    Class dc = objc_getClass("BluetoothDevice");
    NSMutableArray *out = [NSMutableArray array];
    for (id d in list) if ([d isKindOfClass:dc]) [out addObject:d];
    return [out sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
        BOOL ca = ((BOOL (*)(id, SEL))objc_msgSend)(a, @selector(connected)), cb = ((BOOL (*)(id, SEL))objc_msgSend)(b, @selector(connected));
        if (ca != cb) return ca ? NSOrderedAscending : NSOrderedDescending;
        NSString *na = DMCall(a, @"name"), *nb = DMCall(b, @"name");
        return [([na isKindOfClass:[NSString class]] ? na : @"") localizedCaseInsensitiveCompare:[nb isKindOfClass:[NSString class]] ? nb : @""];
    }];
}
static BOOL DMCCTBTDeviceConnected(id d) {
#if DEBUG
    if ([d isKindOfClass:[DMCCTFakeDevice class]]) return ((DMCCTFakeDevice *)d).connected;
#endif
    return ((BOOL (*)(id, SEL))objc_msgSend)(d, @selector(connected));
}
static NSString *DMCCTBTDeviceName(id d) { id n = DMCall(d, @"name"); return [n isKindOfClass:[NSString class]] && [n length] ? MSBDShotBTName(n) : @"Unnamed Device"; }
static void DMCCTStateChanged(int what);
static void DMCCTBTSetPower(BOOL on) {
#if DEBUG
    if (gCCTFakeBT) { gCCTFakeBT = on ? 3 : 1; DMLog([NSString stringWithFormat:@"[cctiles] Bluetooth switched %@ (test state %d): nothing switched", on ? @"on" : @"off", gCCTFakeBT]); DMCCTStateChanged(kMSBDCCTRowBluetooth); return; }
#endif
    id bt = DMCCTBT();
    if (!bt) return;
    // (Settings' switch: the user's setting and the radio's power, as Bluetooth switches elsewhere do it -- not Control Center's "until tomorrow")
    BOOL e = ((BOOL (*)(id, SEL, BOOL))objc_msgSend)(bt, NSSelectorFromString(@"setEnabled:"), on);
    BOOL p = ((BOOL (*)(id, SEL, BOOL))objc_msgSend)(bt, NSSelectorFromString(@"setPowered:"), on);
    DMLog([NSString stringWithFormat:@"[cctiles] Bluetooth switched %@ (enabled %d, powered %d)", on ? @"on" : @"off", e, p]);
}
static void DMCCTBTConnect(id d, BOOL connect) {
#if DEBUG
    if ([d isKindOfClass:[DMCCTFakeDevice class]]) { ((DMCCTFakeDevice *)d).connected = connect; DMLog([NSString stringWithFormat:@"[cctiles] test device %@ %@: nothing sent", DMWiFiTag(DMCCTBTDeviceName(d)), connect ? @"connected" : @"disconnected"]); DMCCTStateChanged(kMSBDCCTRowBluetooth); return; }
#endif
    DMLog([NSString stringWithFormat:@"[cctiles] Bluetooth device %@: %@", DMWiFiTag(DMCCTBTDeviceName(d)), connect ? @"connect" : @"disconnect"]);
    ((void (*)(id, SEL))objc_msgSend)(d, connect ? @selector(connect) : @selector(disconnect));
}

// ---- Airplane Mode (AppSupport's RadiosPreferences: what Control Center's own Airplane Mode button uses) ---------------------------------------
// As Apple's Connectivity module does it (CCUIConnectivityAirplaneViewController, read in 17.5.1's own cache, 3 Nov): one RadiosPreferences made
// with a serial queue (-initWithQueue:) and every call on that queue; while Control Center shows it tells of a change (-refresh, then
// -setDelegate:, its -airplaneModeChanged on that queue) and is asked once, while closed it tells nothing (-setDelegate: nil); the round button
// sets -setAirplaneMode: to the opposite of what shows (RadiosPreferences itself mirrors it to a paired watch where that is on, as for Apple's
// button). The queue is the tiles' own (DMCCTQueue): no call into configd on SpringBoard's main thread. The row shows the last answer.
@protocol DMCCTRadios <NSObject>   // (RadiosPreferences' calls we make, with kDMCCTNeeds' types: declared for ARC's init ownership)
- (id)initWithQueue:(dispatch_queue_t)queue;
- (BOOL)airplaneMode;
- (void)setAirplaneMode:(BOOL)on;
- (void)refresh;
- (void)setDelegate:(id)delegate;
@end
@interface DMCCTAirplaneDelegate : NSObject
@end
static dispatch_queue_t DMCCTQueue(void);
static id<DMCCTRadios> gCCTRadios;        // (our queue only)
static DMCCTAirplaneDelegate *gCCTAirplaneDelegate;
static int gCCTAirplaneOn = -1;           // (the last answer, the main thread's: -1 none yet, 0 off, 1 on)
static void DMCCTAirplaneRead(NSString *why);
// (it answers only what it implements: -airplaneModeChanged, the one delegate method Apple's own button has -- CCUIConnectivityAirplaneViewController,
//  17.5.1's cache. It used to answer every selector with a no-argument void signature and drop the message: a call that returns a value would have
//  read garbage, and an unknown one never raised -- code review 1.8.0, 10)
@implementation DMCCTAirplaneDelegate
- (void)airplaneModeChanged { DMCCTAirplaneRead(@"it changed"); }
@end
static id<DMCCTRadios> DMCCTRadiosNow(void) {   // (our queue only: made the first time, kept)
    if (gCCTRadios || !gCCTPart[kDMCCTPartAirplane]) return gCCTRadios;
    @try {
        gCCTRadios = [(id<DMCCTRadios>)[objc_getClass("RadiosPreferences") alloc] initWithQueue:DMCCTQueue()];
        if (gCCTRadios && !gCCTAirplaneDelegate) gCCTAirplaneDelegate = [DMCCTAirplaneDelegate new];
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode's preferences not made: %@", e.reason]); gCCTRadios = nil; }
    DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode's preferences %@", gCCTRadios ? @"made" : @"NOT made"]);
    return gCCTRadios;
}
static int DMCCTAirplaneState(void) {   // (-1 not known)
#if DEBUG
    if (gCCTFakeAirplane >= 0) return gCCTFakeAirplane;
#endif
    return gCCTPart[kDMCCTPartAirplane] ? gCCTAirplaneOn : -1;
}
// An answer, on the main thread: the row shows it at once while Control Center shows, else at the next presentation.
static void DMCCTConnShow(void);
static void DMCCTAirplaneGot(int on, NSString *why) {
    if (on == gCCTAirplaneOn) return;
    gCCTAirplaneOn = on;
    DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode %@ (%@)", on ? @"on" : @"off", why]);
    DMCCTConnShow();
}
static void DMCCTAirplaneRead(NSString *why) {   // (any thread: asked on our queue)
    if (!gCCTPart[kDMCCTPartAirplane]) return;
    dispatch_async(DMCCTQueue(), ^{
        id<DMCCTRadios> p = DMCCTRadiosNow();
        if (!p) return;
        int on = [p airplaneMode] ? 1 : 0;
        dispatch_async(dispatch_get_main_queue(), ^{ DMCCTAirplaneGot(on, why); });
    });
}
// Control Center shows: told of a change from now on (what changed while it was closed first: -refresh) and asked once (Apple's
// -startObservingStateChanges and -_updateState); closed: told nothing (its -stopObservingStateChanges).
static void DMCCTAirplaneWatch(BOOL watch) {
    if (!gCCTPart[kDMCCTPartAirplane]) return;
    dispatch_async(DMCCTQueue(), ^{
        id<DMCCTRadios> p = DMCCTRadiosNow();
        if (!p) return;
        if (!watch) { [p setDelegate:nil]; return; }
        [p refresh];
        [p setDelegate:gCCTAirplaneDelegate];
        int on = [p airplaneMode] ? 1 : 0;
        dispatch_async(dispatch_get_main_queue(), ^{ DMCCTAirplaneGot(on, @"Control Center shows"); });
    });
}
// The round button (Apple's -_toggleState): the opposite of what shows, shown at once; the answer follows (its delegate tells, and it is asked again).
static void DMCCTAirplaneSet(BOOL on) {
#if DEBUG
    if (gCCTFakeAirplane >= 0) { gCCTFakeAirplane = on ? 1 : 0; DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode %@ (test state): nothing switched", on ? @"on" : @"off"]); DMCCTConnShow(); return; }
#endif
    if (!gCCTPart[kDMCCTPartAirplane] || gCCTAirplaneOn < 0) return;
    DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode switched %@", on ? @"on" : @"off"]);
    gCCTAirplaneOn = on ? 1 : 0;
    dispatch_async(DMCCTQueue(), ^{
        id<DMCCTRadios> p = DMCCTRadiosNow();
        if (!p) return;
        [p setAirplaneMode:on];
        int now = [p airplaneMode] ? 1 : 0;
        dispatch_async(dispatch_get_main_queue(), ^{ DMCCTAirplaneGot(now, @"switched"); });
    });
}

// ---- the brightness and the volume -------------------------------------------------------------------------------------------------------
static id gCCTBrightCtl;
static double DMCCTBrightness(void) { return [UIScreen mainScreen].brightness; }
static void DMCCTSetBrightness(double v) {
    if (!gCCTPart[kDMCCTPartBright]) return;
    if (!gCCTBrightCtl) gCCTBrightCtl = [objc_getClass("SBDisplayBrightnessController") new];
    ((BOOL (*)(id, SEL, float, BOOL))objc_msgSend)(gCCTBrightCtl, NSSelectorFromString(@"setBrightnessLevel:animated:"), (float)MSBDCCTClamp01(v), NO);
}
// The volume: asked and set on a queue of ours, never on the main thread (each is a call into mediaserverd: 7.8 ms on the 17.5, 1.8.0~t01), so a
// presentation shows the last level known (the system's own notification, or the last answer) and asks again behind it; a slider's drag sends
// only its latest value, one call at a time.
static dispatch_queue_t DMCCTQueue(void);
static double gCCTVolume = -1;           // (the last level known; -1 none yet)
static double gCCTVolumeWant = -1;       // (a level to send; -1 none waiting)
static BOOL gCCTVolumeSending = NO;
static id DMCCTAV(void) { return gCCTPart[kDMCCTPartVolume] ? ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("AVSystemController"), NSSelectorFromString(@"sharedAVSystemController")) : nil; }
static double DMCCTVolumeNow(BOOL *ok) {   // (our queue only)
    id av = DMCCTAV(); float v = 0; NSString *name = nil;
    BOOL got = av && ((BOOL (*)(id, SEL, float *, NSString **))objc_msgSend)(av, NSSelectorFromString(@"getActiveCategoryVolume:andName:"), &v, &name);
    if (ok) *ok = got;
    return got ? v : 0.0;
}
static void DMCCTVolumeAsk(void (^done)(double v, BOOL ok)) {
    dispatch_async(DMCCTQueue(), ^{
        BOOL ok = NO; double v = DMCCTVolumeNow(&ok);
        dispatch_async(dispatch_get_main_queue(), ^{ if (ok) gCCTVolume = v; if (done) done(v, ok); });
    });
}
static double DMCCTVolume(BOOL *ok) { if (ok) *ok = gCCTVolume >= 0; return gCCTVolume >= 0 ? gCCTVolume : 0.0; }
static os_unfair_lock gCCTVolumeLock = OS_UNFAIR_LOCK_INIT;   // (gCCTVolumeWant and gCCTVolumeSending, between the main thread and our queue)
static void DMCCTSetVolume(double v) {
    double want = MSBDCCTClamp01(v);
    gCCTVolume = want;
    os_unfair_lock_lock(&gCCTVolumeLock);
    BOOL start = !gCCTVolumeSending;
    gCCTVolumeWant = want;
    if (start) gCCTVolumeSending = YES;
    os_unfair_lock_unlock(&gCCTVolumeLock);
    if (!start) return;   // (the call under way sends this one next)
    dispatch_async(DMCCTQueue(), ^{
        for (;;) {
            os_unfair_lock_lock(&gCCTVolumeLock);
            double next = gCCTVolumeWant; gCCTVolumeWant = -1;
            if (next < 0) gCCTVolumeSending = NO;
            os_unfair_lock_unlock(&gCCTVolumeLock);
            if (next < 0) return;
            id av = DMCCTAV();
            if (av) ((BOOL (*)(id, SEL, float))objc_msgSend)(av, NSSelectorFromString(@"setActiveCategoryVolumeTo:"), (float)next);
        }
    });
}

// ---- the slider (Display, Sound) -----------------------------------------------------------------------------------------------------------
// macOS's: a capsule track, the white fill up to a white knob as tall as the track, a symbol at its leading end. A drag moves it by the distance
// moved (the knob does not jump), a tap sets it where tapped. Its drag is one of the panel's blocking gestures: the panel's swipe up and its scroll
// wait for it. For assistive features it is one adjustable element (its tile's name, the value in per cent, 1/16 a step) with a Show Details action.
@interface DMCCTSlider : UIView <UIGestureRecognizerDelegate>
@property (nonatomic) double value;
@property (nonatomic, readonly) BOOL tracking;
@property (nonatomic, copy) void (^onChange)(double value, BOOL done);
@property (nonatomic, copy) NSString *axName;
@property (nonatomic, copy) void (^onDetails)(void);
@property (nonatomic, strong) UIImageView *symbolView;
@property (nonatomic, strong) UIPanGestureRecognizer *drag;
- (void)dm_setValue:(double)v;
@end
@implementation DMCCTSlider {
    UIView *_track, *_fill, *_knob;
    double _startValue;
    BOOL _tracking;
}
- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    _track = [UIView new]; _fill = [UIView new]; _knob = [UIView new];
    _track.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.10];
    }];
    _fill.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.96];
    _knob.backgroundColor = [UIColor whiteColor];
    _knob.layer.shadowColor = [UIColor blackColor].CGColor; _knob.layer.shadowOpacity = 0.28; _knob.layer.shadowRadius = 2.0; _knob.layer.shadowOffset = CGSizeMake(0, 0.5);
    for (UIView *v in @[_track, _fill, _knob]) { v.userInteractionEnabled = NO; v.layer.cornerCurve = kCACornerCurveCircular; [self addSubview:v]; }
    _track.clipsToBounds = YES; [_fill removeFromSuperview]; [_track addSubview:_fill];
    _symbolView = [UIImageView new]; _symbolView.contentMode = UIViewContentModeCenter; _symbolView.userInteractionEnabled = NO;
    [self addSubview:_symbolView];   // (above the knob: at the low end the symbol sits in it, as macOS's)
    _drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_drag:)]; _drag.delegate = self; _drag.maximumNumberOfTouches = 1;
    [self addGestureRecognizer:_drag];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tap:)];
    [self addGestureRecognizer:tap];
    self.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    self.isAccessibilityElement = YES;
    return self;
}
- (BOOL)tracking { return _tracking; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    _track.frame = b; _track.layer.cornerRadius = b.size.height / 2.0;
    _knob.bounds = CGRectMake(0, 0, b.size.height, b.size.height); _knob.layer.cornerRadius = b.size.height / 2.0;
    CGSize s = _symbolView.image.size;
    _symbolView.frame = CGRectMake(b.size.height * 0.30, (b.size.height - s.height) / 2.0, MAX(s.width, 1), s.height);
    [self dm_place];
}
- (void)dm_place {
    CGRect b = self.bounds;
    double d = b.size.height, kx = MSBDCCTSliderKnobX(_value, 0, b.size.width, d);
    _knob.center = CGPointMake(kx, b.size.height / 2.0);
    _fill.frame = CGRectMake(0, 0, MIN(b.size.width, kx + d / 2.0), b.size.height);
    _fill.layer.cornerRadius = d / 2.0;
    BOOL covered = kx + d / 2.0 > _symbolView.frame.origin.x;   // (the white fill or knob under the symbol: dark, else on the track: the label's)
    _symbolView.tintColor = covered ? [UIColor colorWithWhite:0.0 alpha:0.55] : [UIColor secondaryLabelColor];
}
- (void)dm_setValue:(double)v {   // (from the system: not while a finger moves it)
    if (_tracking) return;
    _value = MSBDCCTClamp01(v);
    [self dm_place];
}
- (void)dm_set:(double)v done:(BOOL)done {
    _value = MSBDCCTClamp01(v);
    [self dm_place];
    if (self.onChange) self.onChange(_value, done);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g != _drag) return YES;
    CGPoint v = [_drag velocityInView:self];
    return fabs(v.x) >= fabs(v.y);   // (sideways: the slider's; up or down: the panel's swipe and scroll)
}
- (void)dm_drag:(UIPanGestureRecognizer *)g {
    CGFloat w = self.bounds.size.width, d = self.bounds.size.height;
    if (g.state == UIGestureRecognizerStateBegan) { _tracking = YES; _startValue = _value; }
    double v = MSBDCCTSliderDragged(_startValue, [g translationInView:self].x, 0, w, d);
    BOOL end = g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed;
    if (end) _tracking = NO;
    [self dm_set:v done:end];
}
- (void)dm_tap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    [self dm_set:MSBDCCTSliderValueAt([g locationInView:self].x, 0, self.bounds.size.width, self.bounds.size.height) done:YES];
}
- (NSString *)accessibilityLabel { return self.axName; }
- (NSString *)accessibilityValue { return [NSString stringWithFormat:@"%d%%", MSBDCCTPercent(_value)]; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitAdjustable; }
- (void)accessibilityIncrement { [self dm_set:MSBDCCTSliderStep(_value, 1, 16) done:YES]; }
- (void)accessibilityDecrement { [self dm_set:MSBDCCTSliderStep(_value, 0, 16) done:YES]; }
- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions {
    if (!self.onDetails) return nil;
    __weak DMCCTSlider *weakSelf = self;
    return @[[[UIAccessibilityCustomAction alloc] initWithName:@"Show Details" actionHandler:^BOOL(UIAccessibilityCustomAction *a) { if (weakSelf.onDetails) weakSelf.onDetails(); return YES; }]];
}
@end

// ---- the tiles: shared ---------------------------------------------------------------------------------------------------------------------
@interface DMCCTTile : NSObject <DMCCTile>
@property (nonatomic) int role;
@property (nonatomic, copy) NSString *tid;
@property (nonatomic, strong) UIView *view;
@property (nonatomic) BOOL old;      // its state changed while Control Center was closed: read at the next presentation
@property (nonatomic) BOOL locked;
@property (nonatomic) CGFloat scale;
- (void)dm_refresh;                  // its state read and shown (at a presentation, and while it shows when something changed)
@end
@implementation DMCCTTile
- (int)tileRole { return _role; }
- (NSString *)tileID { return _tid; }
- (UIView *)tileView { return _view; }
- (void)dm_refresh {}
// Read at each presentation: SpringBoard's own cached Wi-Fi values, BluetoothManager's, Airplane Mode's last answer (asked again then, off the main
// thread), the brightness and the volume change without a word to us now and then (Auto-Brightness, another app); Now Playing only when told it
// changed (its answer comes from mediaremoted).
- (void)tileWillPresent { [self dm_refresh]; _old = NO; }
- (void)tileLockedChanged:(BOOL)locked { _locked = locked; }
@end
static NSHashTable<DMCCTTile *> *gCCTTiles;   // (ours, weak: CCPanel.h's gCCPTiles holds them)
static DMCCTTile *DMCCTTileOf(int role) { for (DMCCTTile *t in gCCTTiles) if (t.role == role) return t; return nil; }
// (15-17: one tile of a role. 18: one per module instance -- CC18Tiles.h --, the gallery's preview of it too: each is told)
static NSArray<DMCCTTile *> *DMCCTTilesOf(int role) { NSMutableArray *a = [NSMutableArray array]; for (DMCCTTile *t in gCCTTiles) if (t.role == role) [a addObject:t]; return a; }

// ---- Connectivity --------------------------------------------------------------------------------------------------------------------------
// A row: its round button (the switch), its name, its line and, with a page, a chevron; a tap on the button switches, a tap elsewhere opens its
// page -- a row without a page (Airplane Mode) takes only its button's touches, as Apple's. One assistive element: "Wi-Fi", "On, <network>", a
// button that switches; its Show Details action opens the page ("Airplane Mode", "On": no action).
@interface DMCCTConnRow : UIControl
@property (nonatomic) int kind;
@property (nonatomic, strong) UIView *circle;
@property (nonatomic, strong) UIImageView *glyph, *chevron;
@property (nonatomic, strong) UILabel *title, *line;
@property (nonatomic) BOOL on, usable;
@property (nonatomic) MSBDCCTConnRow frames;
@property (nonatomic, copy) void (^onToggle)(void);
@property (nonatomic, copy) void (^onDetails)(void);
@end
@implementation DMCCTConnRow {
    BOOL _inCircle;
}
- (instancetype)initWithKind:(int)kind {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _kind = kind; _usable = YES;
    _circle = [UIView new]; _circle.userInteractionEnabled = NO;
    _glyph = [UIImageView new]; _glyph.contentMode = UIViewContentModeCenter; _glyph.userInteractionEnabled = NO;
    _title = [UILabel new]; _title.text = kind == kMSBDCCTRowAirplane ? @"Airplane Mode" : kind == kMSBDCCTRowWiFi ? @"Wi-Fi" : @"Bluetooth";
    _title.adjustsFontSizeToFitWidth = YES; _title.minimumScaleFactor = 0.75;   // (the block's names share one size, MSBDCCTTextFit: this only below its floor)
    _line = [UILabel new]; _line.lineBreakMode = NSLineBreakByTruncatingTail;
    _chevron = [UIImageView new]; _chevron.contentMode = UIViewContentModeCenter; _chevron.userInteractionEnabled = NO;
    _chevron.hidden = !MSBDCCTRowHasPage(kind);
    for (UIView *v in @[_circle, _title, _line, _chevron]) [self addSubview:v];
    [_circle addSubview:_glyph];
    [self addTarget:self action:@selector(dm_up:forEvent:) forControlEvents:UIControlEventTouchUpInside];
    self.isAccessibilityElement = YES;
    return self;
}
// Its parts: f at size 1 in the block's space (MSBDCCTConnLayout), put at the panel's size s; k Menu Bar Size's scale, fit the names' and lines'
// share of their size (MSBDCCTTextFit).
- (void)dm_layoutWith:(MSBDCCTConnRow)f scale:(CGFloat)k fit:(CGFloat)fit size:(CGFloat)s {
    _frames = f;
    CGFloat y0 = f.row.origin.y;
    _circle.frame = MSBDCCScaleRect(CGRectOffset(f.circle, 0, -y0), s); _circle.layer.cornerRadius = _circle.frame.size.width / 2.0;
    _glyph.frame = _circle.bounds;
    _title.frame = MSBDCCScaleRect(CGRectOffset(f.title, 0, -y0), s); _line.frame = MSBDCCScaleRect(CGRectOffset(f.line, 0, -y0), s);
    _chevron.frame = MSBDCCScaleRect(CGRectOffset(f.chevron, 0, -y0), s);
    _title.font = [UIFont systemFontOfSize:round(13.0 * k) * fit * s weight:UIFontWeightSemibold];
    _line.font = [UIFont systemFontOfSize:round(11.0 * k) * MSBDCCTLineFit(fit) * s];
    _chevron.image = MSBDCCTRowHasPage(_kind) ? DMCCTSymbol(@"chevron.right", round(9.0 * k) * s, UIImageSymbolWeightSemibold) : nil;
    CGFloat gh = round(f.circle.size.height * 0.5) * s;
    _glyph.image = _kind == kMSBDCCTRowBluetooth ? DMCCTBluetoothGlyph(gh) : DMCCTSymbol(_kind == kMSBDCCTRowAirplane ? @"airplane" : @"wifi", round(gh * 0.82), UIImageSymbolWeightSemibold);
    [self dm_look];
}
- (void)dm_look {
    UIColor *onColor = MSBDCCTRowTint(_kind) == kMSBDCCTTintOrange ? [UIColor systemOrangeColor] : [UIColor systemBlueColor];   // (Airplane Mode: Apple's orange)
    _circle.backgroundColor = _on ? onColor : DMCCTOffCircleColor();
    _glyph.tintColor = _on ? [UIColor whiteColor] : [UIColor labelColor];
    _title.textColor = [UIColor labelColor]; _line.textColor = [UIColor secondaryLabelColor]; _chevron.tintColor = [UIColor tertiaryLabelColor];
    self.alpha = self.highlighted ? 0.6 : 1.0;
}
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; [self dm_look]; }
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {   // (a row without a page: only its button, the rest of it is the block's -- a hold there)
    if (MSBDCCTRowHasPage(_kind)) return [super pointInside:p withEvent:e];
    return CGRectContainsPoint(CGRectInset(_circle.frame, -6.0, -6.0), p);
}
- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    CGRect c = CGRectInset(_circle.frame, -6.0, -6.0);
    _inCircle = CGRectContainsPoint(c, [t locationInView:self]);
    return [super beginTrackingWithTouch:t withEvent:e];
}
- (void)dm_up:(id)sender forEvent:(UIEvent *)e {
    DMLog([NSString stringWithFormat:@"[cctiles] %@ row tapped (%@)", _title.text, _inCircle ? @"its button" : @"its page"]);
    if (_inCircle) { if (self.onToggle) self.onToggle(); }
    else if (self.onDetails) self.onDetails();
}
- (NSString *)accessibilityLabel { return _title.text; }
- (NSString *)accessibilityValue { return _line.text.length ? (_on && _kind == kMSBDCCTRowWiFi ? [NSString stringWithFormat:@"On, %@", _line.text] : _line.text) : nil; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitButton | (_usable ? 0 : UIAccessibilityTraitNotEnabled); }
- (NSString *)accessibilityHint { return [NSString stringWithFormat:@"Switches %@ on or off.", _title.text]; }
- (BOOL)accessibilityActivate { if (!_usable || !self.onToggle) return NO; self.onToggle(); return YES; }
- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions {
    if (!self.onDetails) return nil;   // (no page)
    __weak DMCCTConnRow *weakSelf = self;
    return @[[[UIAccessibilityCustomAction alloc] initWithName:@"Show Details" actionHandler:^BOOL(UIAccessibilityCustomAction *a) { if (weakSelf.onDetails) weakSelf.onDetails(); return weakSelf.onDetails != nil; }]];
}
@end

@interface DMCCTConnectivityTile : DMCCTTile
@property (nonatomic, strong) NSArray<DMCCTConnRow *> *rows;
@property (nonatomic) int page;                 // the page open (or about to): a row's kind; -1 none
@property (nonatomic, strong) DMCCTPageView *pageView;
@property (nonatomic, copy) NSString *pageSig;  // (what the open page shows: filled again only when this changes)
- (void)dm_openPage:(int)kind;
- (void)dm_pageChanged;
@end
static __weak DMCCTConnectivityTile *gCCTConn;
static BOOL gCCTPageRebuildDue = NO;
static unsigned gCCTChanged = 0;   // (what changed since the last look, 1 << a row's kind: its page is made again only then)
static void DMCCTWiFiPageItems(NSArray **itemsOut, NSString **sigOut) {
    __block NSString *sig = nil;
    *itemsOut = DMCCTRows(^NSArray *{ return DMWiFiMenuItems(&sig); });
    *sigOut = sig;
}
// A device's row: DMRow logs the tapped row's title; a device's name never goes to the log (a short hash, as a network's).
@interface DMCCTDeviceRow : DMRow
@end
@implementation DMCCTDeviceRow
- (void)fire:(id)sender forEvent:(UIEvent *)event {
    DMLog([NSString stringWithFormat:@"[row] device row tapped %@", DMWiFiTag(self.label.text)]);
    if (self.handler) self.handler();
}
@end
// Bluetooth's page: the switch, the paired devices (connected ones ticked; a tap connects or disconnects, the page stays), Bluetooth Settings….
static NSArray *DMCCTBTPageItems(NSString **sigOut) {
    NSMutableArray *items = [NSMutableArray array];
    NSMutableString *sig = [NSMutableString string];
    BOOL powered = DMCCTBTPowered(), avail = DMCCTBTAvailable();
    if (gCCTPart[kDMCCTPartBT]) [items addObject:[[DMCCTSwitchRow alloc] initWithTitle:@"Bluetooth" on:powered enabled:avail onChange:^(BOOL on) { DMCCTBTSetPower(on); }]];   // (without the manager: only Settings' row)
    [sig appendFormat:@"p%d%d|", powered, avail];
    NSArray *devices = powered ? DMCCTBTDevices(NO) : @[];
    if (devices.count) {
        [items addObject:[NSNull null]];
        [items addObject:[[DMWiFiHeaderRow alloc] initWithTitle:@"Devices"]];
        for (id d in devices) {
            BOOL c = DMCCTBTDeviceConnected(d);
            NSString *name = DMCCTBTDeviceName(d);
            DMRow *r = [[DMCCTDeviceRow alloc] initWithTitle:name enabled:YES handler:^{ DMCCTBTConnect(d, !DMCCTBTDeviceConnected(d)); }];
            r.checked = c;
            [items addObject:r];
            [sig appendFormat:@"%@%d|", name, c];
        }
    } else if (powered && !gCCTPart[kDMCCTPartBTDevices]) [sig appendString:@"nodev|"];
    if (items.count) [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Bluetooth Settings…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=Bluetooth", @"bluetooth settings"); })]];
    if (sigOut) *sigOut = sig;
    return items;
}
@implementation DMCCTConnectivityTile
- (instancetype)init {
    if (!(self = [super init])) return nil;
    self.role = MSBDCCRoleTileConnectivity; self.tid = @"mac.connectivity"; self.page = -1;
    self.view = DMCCTPlatter();
    NSMutableArray *rows = [NSMutableArray array];
    __weak DMCCTConnectivityTile *weakSelf = self;
    for (int k = 0; k < kMSBDCCTRows; k++) {
        DMCCTConnRow *r = [[DMCCTConnRow alloc] initWithKind:k];
        r.onToggle = ^{ [weakSelf dm_toggle:k]; };
        if (MSBDCCTRowHasPage(k)) r.onDetails = ^{ [weakSelf dm_openPage:k]; };
        [self.view addSubview:r];
        [rows addObject:r];
    }
    self.rows = rows;
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_hold:)];
    hold.minimumPressDuration = 0.45;
    [self.view addGestureRecognizer:hold];
    return self;
}
// Laid out at size 1 (the tile's bounds over the panel's size) and put at the size; the three names at the one size that fits the longest
// (MSBDCCTTextFit: measured at their own size, 13 pt x k).
- (void)tileLayoutInBounds:(CGRect)b scale:(CGFloat)k {
    self.scale = k;
    self.view.layer.cornerRadius = DMCCTCorner();
    CGFloat s = DMCCTSize();
    double w = b.size.width / s, h = b.size.height / s;
    MSBDCCTConnRow f[kMSBDCCTRows];
    MSBDCCTConnLayout(w, h, k, 1.0, f);
    double natural[kMSBDCCTRows];
    UIFont *font = [UIFont systemFontOfSize:round(13.0 * k) weight:UIFontWeightSemibold];
    for (int i = 0; i < kMSBDCCTRows; i++) natural[i] = ceil([self.rows[i].title.text sizeWithAttributes:@{ NSFontAttributeName: font }].width);
    double fit = MSBDCCTTextFit(natural, f);
    if (fit < 1.0) MSBDCCTConnLayout(w, h, k, fit, f);
    for (int i = 0; i < kMSBDCCTRows; i++) { self.rows[i].frame = DMCCTAt(f[i].row); [self.rows[i] dm_layoutWith:f[i] scale:k fit:fit size:s]; }
#if DEBUG
    DMLog([NSString stringWithFormat:@"[cctiles] Connectivity laid out: %.0f x %.0f at size %.2f, the names at %.2f of %.0f pt (Airplane Mode %.0f pt for %.0f)", b.size.width, b.size.height, s, fit, round(13.0 * k),
        f[kMSBDCCTRowAirplane].title.size.width, natural[kMSBDCCTRowAirplane]]);
#endif
}
- (void)dm_hold:(UILongPressGestureRecognizer *)g {   // (Apple's own Connectivity module expanded: AirDrop, Cellular, Personal Hotspot, Airplane Mode)
    if (g.state != UIGestureRecognizerStateBegan) return;
    BOOL opened = DMCCPanelExpandModule(@"com.apple.control-center.ConnectivityModule");
    DMLog([NSString stringWithFormat:@"[cctiles] Connectivity held: Apple's module %@", opened ? @"opened from it" : @"not there"]);
}
- (void)dm_refresh {
    CFTimeInterval t0 = CACurrentMediaTime();
    DMCCTConnRow *a = self.rows[kMSBDCCTRowAirplane], *w = self.rows[kMSBDCCTRowWiFi], *b = self.rows[kMSBDCCTRowBluetooth];
    int ap = DMCCTAirplaneState();   // (the last answer: no call here, CCTiles.h's Airplane Mode)
    int al = MSBDCCTAirplaneLine(ap >= 0, ap == 1);
    a.on = al == 1; a.usable = al != 3;
    a.line.text = al == 1 ? @"On" : al == 0 ? @"Off" : @"Unavailable";
    CFTimeInterval ta = CACurrentMediaTime();
    BOOL pw = DMWiFiPowered(), as = pw && DMWiFiAssociated();
    NSString *net = as ? DMWiFiCurrentName() : nil;
    CFTimeInterval tw = CACurrentMediaTime();
    int wl = MSBDCCTWiFiLine(pw, as, net.length > 0);
    w.on = pw; w.usable = YES;
    w.line.text = wl == 2 ? MSBDShotWiFiName(net) : wl == 1 ? @"Not Connected" : @"Off";
    int bl = MSBDCCTBluetoothLine(gCCTPart[kDMCCTPartBT] && DMCCTBTAvailable(), DMCCTBTPowered());
    b.on = bl == 1; b.usable = bl != 3;
    b.line.text = bl == 1 ? @"On" : bl == 0 ? @"Off" : @"Unavailable";
    CFTimeInterval tb = CACurrentMediaTime();
    for (DMCCTConnRow *r in self.rows) [r dm_look];
    CFTimeInterval tr = CACurrentMediaTime();
    unsigned changed = gCCTChanged; gCCTChanged = 0;
    if (self.page >= 0 && self.pageView && (changed & (1u << self.page))) [self dm_pageChanged];   // (a page follows a change of its own kind only)
#if DEBUG
    static NSString *lastSig;   // (logged when what it shows changed: a log line costs more than the reads, debug builds)
    NSString *sig = [NSString stringWithFormat:@"%d%d%d%@%@", ap, pw, as, DMWiFiTag(net), b.line.text];
    if (![sig isEqualToString:lastSig]) {
        lastSig = sig;
        DMLog([NSString stringWithFormat:@"[cctiles] Connectivity: Airplane Mode %@, Wi-Fi %d/%d %@, Bluetooth %@ (%.2f ms, its rows %.2f: Airplane Mode %.2f, Wi-Fi %.2f, Bluetooth %.2f)", a.line.text, pw, as, DMWiFiTag(net), b.line.text,
            (CACurrentMediaTime() - t0) * 1000.0, (tr - t0) * 1000.0, (ta - t0) * 1000.0, (tw - ta) * 1000.0, (tb - tw) * 1000.0]);
    }
#else
    (void)t0; (void)tr; (void)tw; (void)tb; (void)ta;
#endif
}
- (void)dm_toggle:(int)k {
    if (k == kMSBDCCTRowAirplane) {
        int now = DMCCTAirplaneState();
        if (now < 0) {   // (not read on this iPadOS, or not yet: Apple's own button, in its module)
            BOOL opened = DMCCPanelExpandModule(@"com.apple.control-center.ConnectivityModule");
            DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode not known here: Apple's Connectivity %@", opened ? @"opened instead" : @"not there"]);
            return;
        }
        DMCCTAirplaneSet(!now);
    } else if (k == kMSBDCCTRowWiFi) DMCCTWiFiToggle();
    else {
        if (!gCCTPart[kDMCCTPartBT]) { [self dm_openPage:k]; return; }   // (no switch of ours here: the page's Settings row)
        if (DMCCTBTAvailable()) DMCCTBTSetPower(!DMCCTBTPowered());
    }
    [self dm_refresh];
}
- (void)dm_openPage:(int)kind {
    if (!MSBDCCTRowHasPage(kind) || gCCPDetail || gCCPExpanded) return;   // (a row without one; a page or one of Apple's expanded modules is open: one at a time)
    if (kind == kMSBDCCTRowWiFi && !(gWiFiMenuOn && DMWiFiSupported())) {   // (the Wi-Fi menu switched off, or its list not here: Apple's own module)
        BOOL opened = DMCCPanelExpandModule(@"com.apple.control-center.ConnectivityModule");
        DMLog([NSString stringWithFormat:@"[cctiles] Wi-Fi page: the Wi-Fi Menu is off here, Apple's Connectivity %@", opened ? @"opened instead" : @"not there"]);
        return;
    }
    self.page = kind;
    gCCTConn = self;   // (the tile with the page: the scan's watchdog and the list's changes ask it)
    DMCCPanelOpenDetail(self);
    if (!self.pageView) self.page = -1;   // (not opened: a module expanded, another page open)
}
- (UIView *)tileDetailViewForWidth:(CGFloat)width {
    NSArray *items = nil; NSString *sig = nil;
    if (self.page == kMSBDCCTRowWiFi) {
        DMWiFiListController();   // (made at the first page, as at the first menu: its cached results show at once)
        if (!gWiFiListing.records.count && [DMCall(gWiFiList, @"networks") isKindOfClass:[NSSet class]]) gWiFiListing.records = [DMCall(gWiFiList, @"networks") allObjects];
        gWiFiMenuOrder = nil; gWiFiLastOrder = nil;
        DMCCTWiFiPageItems(&items, &sig);
        gWiFiMenuOrder = [gWiFiLastOrder mutableCopy] ?: [NSMutableArray array];   // (the rows keep the order they opened in, as the menu's)
    } else if (self.page == kMSBDCCTRowBluetooth) items = DMCCTRows(^NSArray *{ NSString *s = nil; NSArray *i = DMCCTBTPageItems(&s); self.pageSig = s; return i; });
    if (!items) return nil;
    if (sig) self.pageSig = sig;
    self.pageView = DMCCTPageMake(items, width);
    if (self.page == kMSBDCCTRowWiFi) {
        DMWiFiStartScanning();   // (the watchdog keeps it only while the page shows, DMCCTWiFiPageShown, and 30 s at most)
        DMWiFiLogMenu(@"opened in Control Center");
    }
    DMLog([NSString stringWithFormat:@"[cctiles] %@ page made (%lu rows, %.0f pt)", [self tileDetailTitle], (unsigned long)items.count, self.pageView.frame.size.height]);
    return self.pageView;
}
- (NSString *)tileDetailTitle { return self.page == kMSBDCCTRowWiFi ? @"Wi-Fi" : @"Bluetooth"; }
- (BOOL)tileDetailNeedsUnlock { return NO; }   // (each page works on the Lock Screen; its rows that need Settings or our menu window are greyed there)
- (void)tileDetailDidClose {
    if (self.page == kMSBDCCTRowWiFi) { DMWiFiStopScanning(@"Control Center's Wi-Fi page closed"); gWiFiMenuOrder = nil; }
    self.page = -1; self.pageView = nil; self.pageSig = nil;
}
// What the open page shows changed (a scan's results, the switch, a device): filled again in place when its rows would differ.
- (void)dm_pageChanged {
    DMCCTPageView *pv = self.pageView;
    if (!pv.window || self.page < 0) return;
    NSArray *items = nil; __block NSString *sig = nil;
    CFTimeInterval t0 = CACurrentMediaTime();
    if (self.page == kMSBDCCTRowWiFi) {
        if (!gWiFiScanning && DMWiFiPowered() && CACurrentMediaTime() - gWiFiOpenedAt < 30.0) DMWiFiStartScanning();   // (Wi-Fi switched on from the page: the scan starts now)
        DMCCTWiFiPageItems(&items, &sig);
    } else if (self.page == kMSBDCCTRowBluetooth) items = DMCCTRows(^NSArray *{ NSString *s = nil; NSArray *i = DMCCTBTPageItems(&s); sig = s; return i; });
    else return;
    CFTimeInterval t1 = CACurrentMediaTime();
    if ([sig isEqualToString:self.pageSig]) { DMLog([NSString stringWithFormat:@"[cctiles] %@ page as it was (its rows made in %.2f ms)", [self tileDetailTitle], (t1 - t0) * 1000.0]); return; }
    self.pageSig = sig;
    CGFloat was = pv.frame.size.height;
    [pv dm_fill:items];
    CFTimeInterval t2 = CACurrentMediaTime();
    if (fabs(pv.frame.size.height - was) > 0.5) DMCCPanelDetailResized();
    DMLog([NSString stringWithFormat:@"[cctiles] %@ page updated (%lu rows: made %.2f ms, put in %.2f ms, the panel's height %.2f ms)", [self tileDetailTitle], (unsigned long)items.count,
        (t1 - t0) * 1000.0, (t2 - t1) * 1000.0, (CACurrentMediaTime() - t2) * 1000.0]);
}
- (void)tileDidDismiss { self.page = -1; }
@end
static BOOL DMCCTWiFiPageShown(void) { DMCCTConnectivityTile *c = gCCTConn; return c.page == kMSBDCCTRowWiFi && c.pageView.window != nil; }
// WiFiMenu.h's DMWiFiListChanged (the list, SpringBoard's Wi-Fi state): the open Wi-Fi page follows (at most once per 0.3 s, as the menu), the
// Connectivity row too while Control Center shows; closed, it only marks the tile's state old.
static void DMCCTWiFiListChanged(void) { DMCCTStateChanged(kMSBDCCTRowWiFi); }
// Airplane Mode's answer (its row has no page): shown at once while Control Center shows; closed, at the next presentation.
static void DMCCTConnShow(void) {
    for (DMCCTTile *c in DMCCTTilesOf(MSBDCCRoleTileConnectivity)) {
        if (!gCCTShown) { c.old = YES; continue; }
        [c dm_refresh];
    }
}
static void DMCCTStateChanged(int what) {   // (what: a row's kind, CCTileLogic.h kMSBDCCTRow... -- the Connectivity tile)
    NSArray<DMCCTTile *> *conn = DMCCTTilesOf(MSBDCCRoleTileConnectivity);
    if (!conn.count) return;
    if (!gCCTShown) { for (DMCCTTile *c in conn) c.old = YES; return; }
    gCCTChanged |= 1u << what;
    if (gCCTPageRebuildDue) return;
    gCCTPageRebuildDue = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gCCTPageRebuildDue = NO;
        if (!gCCTShown) return;
        unsigned changed = gCCTChanged;   // (each tile takes it once: the one with a page follows it)
        for (DMCCTTile *c in DMCCTTilesOf(MSBDCCRoleTileConnectivity)) { gCCTChanged = changed; [c dm_refresh]; }
    });
}

// ---- Display and Sound -------------------------------------------------------------------------------------------------------------------
static NSArray *DMCC18DisplayRows(void);   // (iPadOS 18: Display's page, CC18Tiles.h)
// A wide tile: its title and chevron above the slider. Display's chevron and hold: Apple's Display module expanded from the tile; Sound's chevron:
// our Sound page, its hold Apple's volume module expanded.
@interface DMCCTWideTile : DMCCTTile
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) UIImageView *chevronGlyph;
@property (nonatomic, strong) UIControl *chevron;   // (its touch area, larger than the glyph)
@property (nonatomic, strong) DMCCTSlider *slider;
@property (nonatomic, copy) NSString *module;   // the Apple module it stands for (its expanded view)
@property (nonatomic) BOOL usable;
@property (nonatomic, strong) DMCCTPageView *pageView;
@property (nonatomic, copy) NSString *pageSig;
@property (nonatomic) CFTimeInterval lastSet;
@property (nonatomic) int loggedPercent;   // (debug: the last level logged)
@property (nonatomic) BOOL warmed;         // (Sound: its four speakers made at the layout)
@end
@implementation DMCCTWideTile
- (instancetype)initWithRole:(int)role {
    if (!(self = [super init])) return nil;
    BOOL display = role == MSBDCCRoleTileDisplay;
    self.role = role; self.tid = display ? @"mac.display" : @"mac.sound";
    self.module = display ? @"com.apple.control-center.DisplayModule" : @"com.apple.mediaremote.controlcenter.audio";
    self.usable = gCCTPart[display ? kDMCCTPartBright : kDMCCTPartVolume];
    self.view = DMCCTPlatter();
    _title = [UILabel new]; _title.text = display ? @"Display" : @"Sound"; _title.textColor = [UIColor labelColor]; _title.isAccessibilityElement = NO;
    [self.view addSubview:_title];
    _chevronGlyph = [UIImageView new]; _chevronGlyph.contentMode = UIViewContentModeCenter; _chevronGlyph.userInteractionEnabled = NO; _chevronGlyph.tintColor = [UIColor secondaryLabelColor];
    [self.view addSubview:_chevronGlyph];
    _chevron = [UIControl new];
    _chevron.isAccessibilityElement = NO;   // (the slider's Show Details action stands for it)
    _chevron.accessibilityLabel = [_title.text stringByAppendingString:@" Details"];   // (Full Keyboard Access focuses the control itself: its name)
    __weak DMCCTWideTile *weakSelf = self;
    [_chevron addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [weakSelf dm_details]; }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_chevron];
    _slider = [DMCCTSlider new];
    _slider.axName = _title.text;
    _slider.onChange = ^(double v, BOOL done) { [weakSelf dm_slid:v done:done]; };
    _slider.onDetails = ^{ [weakSelf dm_details]; };
    [self.view addSubview:_slider];
    DMCCPanelAddBlocking(_slider.drag);
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_hold:)];
    hold.minimumPressDuration = 0.45;
    [self.view addGestureRecognizer:hold];
    return self;
}
- (BOOL)dm_display { return self.role == MSBDCCRoleTileDisplay; }
- (void)tileLayoutInBounds:(CGRect)b scale:(CGFloat)k {   // (laid out at size 1, put at the panel's size: DMCCTSize)
    self.scale = k;
    self.view.layer.cornerRadius = DMCCTCorner();
    CGFloat s = DMCCTSize();
    MSBDCCTWideLayout L = MSBDCCTWideFrames(b.size.width / s, b.size.height / s, k);
    _title.frame = DMCCTAt(L.title); _title.font = [UIFont systemFontOfSize:round(13.0 * k) * s weight:UIFontWeightSemibold];
    _chevronGlyph.frame = DMCCTAt(L.chevron); _chevronGlyph.image = DMCCTSymbol(@"chevron.right", round(10.0 * k) * s, UIImageSymbolWeightSemibold);
    _chevron.frame = DMCCTAt(L.chevronHit);
    _slider.frame = DMCCTAt(L.slider);
    [self dm_symbol];
}
- (void)dm_symbol {
    CGFloat pt = MAX(8.0, round(_slider.bounds.size.height * 0.5));
    NSArray<NSString *> *speakers = @[@"speaker.slash.fill", @"speaker.wave.1.fill", @"speaker.wave.2.fill", @"speaker.wave.3.fill"];
    if (![self dm_display] && !self.warmed && _slider.bounds.size.height > 0) {   // (all four made at the layout, while the panel is hidden: none at a presentation)
        self.warmed = YES;
        for (NSString *n in speakers) (void)DMCCTSymbol(n, pt, UIImageSymbolWeightSemibold);
    }
    NSString *name = [self dm_display] ? @"sun.max.fill" : speakers[MSBDCCTVolumeWaves(_slider.value)];
    UIImage *img = DMCCTSymbol(name, pt, UIImageSymbolWeightSemibold);
    if (_slider.symbolView.image != img) { _slider.symbolView.image = img; [_slider setNeedsLayout]; }
}
- (void)dm_refresh {
    CFTimeInterval t0 = CACurrentMediaTime();
    BOOL ok = YES;
    double v = [self dm_display] ? DMCCTBrightness() : DMCCTVolume(&ok);
    if (![self dm_display] && gCCTPart[kDMCCTPartVolume]) {   // (the level known now; asked again off the main thread, the slider follows)
        __weak DMCCTWideTile *weakSelf = self;
        DMCCTVolumeAsk(^(double now, BOOL fine) { DMCCTWideTile *me = weakSelf; if (!me || !fine || me.slider.tracking || CACurrentMediaTime() - me.lastSet < 0.4) return; [me.slider dm_setValue:now]; [me dm_symbol]; });
        ok = YES;
    }
    if (!ok) self.usable = NO;
    _slider.userInteractionEnabled = self.usable;
    _slider.alpha = self.usable ? 1.0 : 0.45;
    [_slider dm_setValue:v];
    [self dm_symbol];
#if DEBUG
    if (MSBDCCTPercent(v) != self.loggedPercent) { self.loggedPercent = MSBDCCTPercent(v); DMLog([NSString stringWithFormat:@"[cctiles] %@: %d%% (%.2f ms)", self.tid, MSBDCCTPercent(v), (CACurrentMediaTime() - t0) * 1000.0]); }
#else
    (void)t0;
#endif
}
- (void)dm_slid:(double)v done:(BOOL)done {
    if (!self.usable) return;
#if DEBUG
    CFTimeInterval t0 = CACurrentMediaTime();
#endif
    if ([self dm_display]) DMCCTSetBrightness(v);
    else DMCCTSetVolume(v);
#if DEBUG
    static int logged = 0; if (logged++ < 6) DMLog([NSString stringWithFormat:@"[cctiles] %@ set on the main thread: %.2f ms", self.tid, (CACurrentMediaTime() - t0) * 1000.0]);
#endif
    self.lastSet = CACurrentMediaTime();
    [self dm_symbol];
    if (done) DMLog([NSString stringWithFormat:@"[cctiles] %@ set to %d%%", self.tid, MSBDCCTPercent(v)]);
}
- (void)dm_hold:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan || _slider.tracking) return;
    if (DMCC18TilesAreOurs()) { [self dm_details]; return; }   // (iPadOS 18: its page; Apple's module is no tile of the Mac layout)
    BOOL opened = DMCCPanelExpandModule(self.module);
    DMLog([NSString stringWithFormat:@"[cctiles] %@ held: Apple's %@ %@", self.tid, self.module, opened ? @"opened from it" : @"not there"]);
}
- (void)dm_details {
    if (![self dm_display] || DMCC18TilesAreOurs()) { DMCCPanelOpenDetail(self); return; }   // (Sound's page; iPadOS 18: Display's too, CC18Tiles.h)
    BOOL opened = DMCCPanelExpandModule(self.module);
    DMLog([NSString stringWithFormat:@"[cctiles] Display's details: Apple's module %@", opened ? @"opened from it" : @"not there, Settings"]);
    if (!opened && !DMCCPanelLocked()) DMCCTCloseThen(^{ DMOpenURL(@"prefs:root=DISPLAY", @"display settings"); })();
}
// Sound's page: the Audio menu's rows (Audio Mixing, the apps that play), Sound Settings…; as the open menu, its rows are those of when it
// opened (an app's row follows whether it can be adjusted: DMAudioRefreshOpenRows).
- (NSArray *)dm_pageItems:(NSString **)sigOut {
    if ([self dm_display]) return DMCCTRows(^NSArray *{ return DMCC18DisplayRows(); });   // (iPadOS 18 only: tileDetailViewForWidth:)
    __block NSUInteger n = 0;
    NSArray *items = DMCCTRows(^NSArray *{
        NSMutableArray *it = [DMAudioMenuItems(&n) mutableCopy];
        [it addObject:[NSNull null]];
        [it addObject:[[DMRow alloc] initWithTitle:@"Sound Settings…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=Sounds", @"sound settings"); })]];
        return it;
    });
    if (sigOut) *sigOut = [NSString stringWithFormat:@"%d|%@", DMMixAudioOn(), [DMAudioCandidateBundleIDs() componentsJoinedByString:@","]];
    return items;
}
- (UIView *)tileDetailViewForWidth:(CGFloat)width {
    if ([self dm_display] && !DMCC18TilesAreOurs()) return nil;
    NSString *sig = nil;
    NSArray *items = [self dm_pageItems:&sig];
    self.pageSig = sig;
    self.pageView = DMCCTPageMake(items, width);
    DMLog([NSString stringWithFormat:@"[cctiles] %@ page made (%lu rows)", [self tileDetailTitle], (unsigned long)items.count]);
    return self.pageView;
}
- (NSString *)tileDetailTitle { return [self dm_display] ? @"Display" : @"Sound"; }
- (void)tileDetailDidClose { self.pageView = nil; self.pageSig = nil; }
@end
// The system changed the brightness or the volume while Control Center shows (the keys, Auto-Brightness, another app): the slider follows,
// unless a finger is on it; closed, the tile is only marked old (it is read at each presentation anyway).
static void DMCCTLevelChanged(int role, double v, BOOL known) {
    for (DMCCTWideTile *t in (NSArray<DMCCTWideTile *> *)DMCCTTilesOf(role)) {
        if (CACurrentMediaTime() - t.lastSet < 0.4) continue;   // (our own set coming back)
        if (role == MSBDCCRoleTileSound) {   // (asked; the answer kept for the next presentation, shown now if Control Center shows)
            __weak DMCCTWideTile *weak = t;
            DMCCTVolumeAsk(^(double now, BOOL fine) { DMCCTWideTile *me = weak; if (fine && gCCTShown && me && !me.slider.tracking) { [me.slider dm_setValue:now]; [me dm_symbol]; } });
            continue;
        }
        if (!gCCTShown) { t.old = YES; continue; }
        [t.slider dm_setValue:known ? v : DMCCTBrightness()];
        [t dm_symbol];
    }
}

// ---- Now Playing -------------------------------------------------------------------------------------------------------------------------
// The artwork, the title and the artist (CCTileLogic.h MSBDCCTNowLines), play / pause and next. MediaRemote's answers come on a queue of ours;
// the artwork is decoded there (never on the main thread) and only when it is another picture (MediaRemote's artwork identifier, else its size).
@interface DMCCTNowPlayingTile : DMCCTTile
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *title, *line;
@property (nonatomic, strong) UIButton *play, *next;
@property (nonatomic, strong) UIControl *info;
@property (nonatomic) BOOL playing, hasApp, fetched;
@property (nonatomic, copy) NSString *artKey;
@property (nonatomic) unsigned gen;
@end
static dispatch_queue_t DMCCTQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.cctiles", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0)); });
    return q;
}
static UIImage *DMCCTArtPlaceholder(CGFloat side) {
    UIImage *n = DMCCTSymbol(@"music.note", round(side * 0.42), UIImageSymbolWeightMedium);
    return [n imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
}
@implementation DMCCTNowPlayingTile
- (instancetype)init {
    if (!(self = [super init])) return nil;
    self.role = MSBDCCRoleTileNowPlaying; self.tid = @"mac.nowplaying";
    self.view = DMCCTPlatter();
    _info = [UIControl new];
    _info.isAccessibilityElement = YES; _info.accessibilityTraits = UIAccessibilityTraitButton;
    _info.accessibilityHint = @"Opens the player.";
    __weak DMCCTNowPlayingTile *weakSelf = self;
    [_info addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [weakSelf dm_open]; }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_info];
    _art = [UIImageView new]; _art.contentMode = UIViewContentModeCenter; _art.clipsToBounds = YES; _art.layer.cornerRadius = 6.0; _art.layer.cornerCurve = kCACornerCurveContinuous;
    _art.backgroundColor = DMCCTOffCircleColor(); _art.userInteractionEnabled = NO;
    _title = [UILabel new]; _line = [UILabel new];
    for (UILabel *l in @[_title, _line]) { l.lineBreakMode = NSLineBreakByTruncatingTail; l.userInteractionEnabled = NO; l.isAccessibilityElement = NO; }
    for (UIView *v in @[_art, _title, _line]) [_info addSubview:v];
    _play = [UIButton buttonWithType:UIButtonTypeSystem]; _next = [UIButton buttonWithType:UIButtonTypeSystem];
    for (UIButton *b in @[_play, _next]) { b.tintColor = [UIColor labelColor]; [self.view addSubview:b]; }
    _next.accessibilityLabel = @"Next Track";
    [_play addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [weakSelf dm_send:kDMCCTMRTogglePlayPause]; }] forControlEvents:UIControlEventTouchUpInside];
    [_next addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [weakSelf dm_send:kDMCCTMRNextTrack]; }] forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_hold:)];
    hold.minimumPressDuration = 0.45;
    [_info addGestureRecognizer:hold];
    [self dm_show:nil line:nil art:nil artKey:nil app:NO playing:NO];
    return self;
}
- (void)tileLayoutInBounds:(CGRect)b scale:(CGFloat)k {   // (laid out at size 1, put at the panel's size: DMCCTSize)
    self.scale = k;
    self.view.layer.cornerRadius = DMCCTCorner();
    CGFloat s = DMCCTSize();
    MSBDCCTNowLayout L = MSBDCCTNowFrames(b.size.width / s, b.size.height / s, k);
    _info.frame = DMCCTAt(L.info);
    _art.frame = DMCCTAt(L.art); _title.frame = DMCCTAt(L.title); _line.frame = DMCCTAt(L.line);
    _art.layer.cornerRadius = 6.0 * s;
    _play.frame = DMCCTAt(L.play); _next.frame = DMCCTAt(L.next);
    _title.font = [UIFont systemFontOfSize:round(13.0 * k) * s weight:UIFontWeightSemibold];
    _line.font = [UIFont systemFontOfSize:round(12.0 * k) * s];
    [self dm_buttons];
    if (!self.artKey) _art.image = DMCCTArtPlaceholder(_art.frame.size.height);
}
- (void)dm_buttons {
    CGFloat pt = round(19.0 * (self.scale > 0 ? self.scale : 1.0)) * DMCCTSize();
    [_play setImage:DMCCTSymbol(self.playing ? @"pause.fill" : @"play.fill", pt, UIImageSymbolWeightSemibold) forState:UIControlStateNormal];
    [_next setImage:DMCCTSymbol(@"forward.fill", pt, UIImageSymbolWeightSemibold) forState:UIControlStateNormal];
    _play.accessibilityLabel = self.playing ? @"Pause" : @"Play";
    _play.enabled = _next.enabled = self.hasApp;
    _play.alpha = _next.alpha = self.hasApp ? 1.0 : 0.35;
}
- (void)dm_show:(NSString *)title line:(NSString *)line art:(UIImage *)art artKey:(NSString *)artKey app:(BOOL)app playing:(BOOL)playing {
    self.hasApp = app; self.playing = playing;
    _title.text = title.length ? title : @"Not Playing";
    _line.text = line;
    _title.textColor = title.length ? [UIColor labelColor] : [UIColor secondaryLabelColor];
    _line.textColor = [UIColor secondaryLabelColor];
    if (![artKey isEqual:self.artKey] || (!art && self.artKey)) {
        self.artKey = art ? artKey : nil;
        _art.image = art ?: DMCCTArtPlaceholder(MAX(_art.bounds.size.height, 30.0));
        _art.contentMode = art ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;   // (the note at its own size in the middle; a picture fills the square)
    }
    _info.accessibilityLabel = @"Now Playing";
    _info.accessibilityValue = title.length ? (line.length ? [NSString stringWithFormat:@"%@, %@", title, line] : title) : @"Not Playing";
    [self dm_buttons];
}
// Read once now (a presentation, or a change while it shows): MediaRemote's info and whether it plays, on our queue; the app's name only when the
// title needs it; the artwork decoded there when it is another one. Shown on the main thread; an older answer than the last asked is dropped.
- (void)dm_refresh {
#if DEBUG
    if (gCCTFakeNow) {
        static UIImage *fake;
        if (!fake) fake = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(120, 120)] imageWithActions:^(UIGraphicsImageRendererContext *c) {
            [[UIColor systemIndigoColor] setFill]; UIRectFill(CGRectMake(0, 0, 120, 120)); [[UIColor systemPinkColor] setFill]; UIRectFill(CGRectMake(0, 60, 120, 60));
        }];
        [self dm_show:@"Test Track With A Long Title" line:@"Test Artist" art:fake artKey:@"fake" app:YES playing:gCCTFakeNow == 1];
        return;
    }
#endif
    if (!gCCTMR.ok) return;
    self.fetched = YES;
    unsigned gen = ++self.gen;
    __weak DMCCTNowPlayingTile *weakSelf = self;
    CFTimeInterval t0 = CACurrentMediaTime();
    NSString *haveKey = self.artKey;
    dispatch_async(DMCCTQueue(), ^{ gCCTMR.playing(DMCCTQueue(), ^(Boolean playing) {
        gCCTMR.info(DMCCTQueue(), ^(CFDictionaryRef infoRef) {
            NSDictionary *said = [(__bridge NSDictionary *)infoRef copy];
            void (^use)(BOOL) = ^(BOOL secret) {   // (secret: an app hidden with Face ID plays, 680: its title, its picture and its name stay with it, as in the bar)
            NSDictionary *info = secret ? nil : said;
            NSString *title = [info[@"kMRMediaRemoteNowPlayingInfoTitle"] isKindOfClass:[NSString class]] ? info[@"kMRMediaRemoteNowPlayingInfoTitle"] : nil;
            NSString *artist = [info[@"kMRMediaRemoteNowPlayingInfoArtist"] isKindOfClass:[NSString class]] ? info[@"kMRMediaRemoteNowPlayingInfoArtist"] : nil;
            NSString *album = [info[@"kMRMediaRemoteNowPlayingInfoAlbum"] isKindOfClass:[NSString class]] ? info[@"kMRMediaRemoteNowPlayingInfoAlbum"] : nil;
            NSData *data = [info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] isKindOfClass:[NSData class]] ? info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] : nil;
            id ident = info[@"kMRMediaRemoteNowPlayingInfoArtworkIdentifier"];
            NSString *key = data ? ([ident isKindOfClass:[NSString class]] ? ident : [NSString stringWithFormat:@"%lu.%lu", (unsigned long)data.length, (unsigned long)data.hash]) : nil;
            UIImage *art = nil;
            if (data && ![key isEqual:haveKey]) {   // (another picture: decoded here, at the size it shows)
                UIImage *full = [UIImage imageWithData:data];
                art = [full imageByPreparingThumbnailOfSize:CGSizeMake(128, 128)] ?: full;
            }
            void (^show)(NSString *) = ^(NSString *appName) {
                int f = 0, s = 0;
                MSBDCCTNowLines(appName.length > 0 || info.count > 0, title.length > 0, artist.length > 0, album.length > 0, &f, &s);
                NSString *l1 = f == 1 ? title : f == 4 ? appName : nil;
                NSString *l2 = s == 2 ? artist : s == 3 ? album : s == 4 ? appName : nil;
                BOOL app = info.count > 0 || appName.length > 0;
                dispatch_async(dispatch_get_main_queue(), ^{
                    DMCCTNowPlayingTile *me = weakSelf;
                    if (!me || gen != me.gen) return;
                    UIImage *a = art ?: ([key isEqual:me.artKey] ? me.art.image : nil);
                    [me dm_show:l1 line:l2 art:a artKey:key app:app playing:playing && !secret];
                    DMLog([NSString stringWithFormat:@"[cctiles] Now Playing: app %d, playing %d, title %lu chars, artwork %@ (%.1f ms after asking)", app, playing, (unsigned long)l1.length,
                        art ? @"decoded" : key ? @"the same" : @"none", (CACurrentMediaTime() - t0) * 1000.0]);
                });
            };
            if (secret || title.length || !gCCTMR.app) { show(nil); return; }
            gCCTMR.app(DMCCTQueue(), ^(CFStringRef bid) {   // (no title: the app's name stands in)
                NSString *name = bid ? DMCall(DMProxyForBundle((__bridge NSString *)bid), @"localizedName") : nil;
                show([name isKindOfClass:[NSString class]] ? name : nil);
            });
            };
            NSSet<NSString *> *hidden = gCCTMR.app ? MSBDSystemHiddenApps() : nil;
            if (!hidden.count) { use(NO); return; }
            gCCTMR.app(DMCCTQueue(), ^(CFStringRef bid) { use([hidden containsObject:(__bridge NSString *)bid ?: @""]); });
        });
    }); });   // (even MediaRemote's first ask goes through our queue: its connection to mediaremoted is made on the calling thread)
}
- (void)dm_send:(uint32_t)cmd {
    DMLog([NSString stringWithFormat:@"[cctiles] Now Playing: %@", cmd == kDMCCTMRNextTrack ? @"next" : @"play / pause"]);
#if DEBUG
    if (gCCTFakeNow) { if (cmd == kDMCCTMRTogglePlayPause) gCCTFakeNow = gCCTFakeNow == 1 ? 2 : 1; DMLog(@"[cctiles] (test state: nothing sent)"); [self dm_refresh]; return; }
#endif
    if (!gCCTMR.ok || !self.hasApp) return;
    gCCTMR.send(cmd, NULL);
}
- (void)dm_open {
    BOOL opened = DMCCPanelExpandModule(@"com.apple.mediaremote.controlcenter.nowplaying");
    DMLog([NSString stringWithFormat:@"[cctiles] Now Playing tapped: Apple's player %@", opened ? @"opened from it" : @"not there"]);
}
- (void)dm_hold:(UILongPressGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateBegan) [self dm_open]; }
- (void)tileWillPresent { if (self.old || !self.fetched || self.hasApp) [self dm_refresh]; self.old = NO; }   // (asked again whenever it names an app: nothing tells that the app was hidden with Face ID meanwhile, 698)
@end

// ---- the tiles' life ---------------------------------------------------------------------------------------------------------------------
static void DMCCTMarkOld(int role) {
    for (DMCCTTile *t in DMCCTTilesOf(role)) {
        if (!gCCTShown) { t.old = YES; continue; }
        [t dm_refresh];
    }
}
// The system's notifications, once (at the panel's build): they only mark a tile's state old while Control Center is closed.
static void DMCCTObserve(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    void (^conn)(NSNotification *) = ^(NSNotification *n) { dispatch_async(dispatch_get_main_queue(), ^{ DMCCTStateChanged(kMSBDCCTRowWiFi); }); };
    for (NSString *n in @[@"SBWifiManagerLinkDidChangeNotification", @"SBWifiManagerPowerStateDidChangeNotification"]) [nc addObserverForName:n object:nil queue:nil usingBlock:conn];
    if (gCCTPart[kDMCCTPartBT])
        for (NSString *n in @[@"BluetoothPowerChangedNotification", @"BluetoothAvailabilityChangedNotification", @"BluetoothDeviceConnectSuccessNotification",
                              @"BluetoothDeviceDisconnectSuccessNotification", @"BluetoothConnectionStatusChangedNotification", @"BluetoothPairedStatusChangedNotification",
                              @"BluetoothDeviceUnpairedNotification"])
            [nc addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMCCTStateChanged(kMSBDCCTRowBluetooth); }); }];
    // (the volume's own notification names one category's level, not always the active one: the active level is asked again, off the main thread,
    //  so the next presentation shows it at once -- one ask per change of the volume, which only a person or an app makes)
    if (gCCTVolumeNote) [nc addObserverForName:gCCTVolumeNote object:nil queue:nil usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ DMCCTLevelChanged(MSBDCCRoleTileSound, 0, NO); });
    }];
    [nc addObserverForName:UIScreenBrightnessDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ DMCCTLevelChanged(MSBDCCRoleTileDisplay, 0, NO); });
    }];
    if (gCCTMR.ok) {
        gCCTMR.reg(dispatch_get_main_queue());
        for (NSString *n in @[gCCTMRInfoNote, gCCTMRPlayingNote, gCCTMRAppNote ?: gCCTMRInfoNote])
            [nc addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMCCTMarkOld(MSBDCCRoleTileNowPlaying); }); }];
    }
}
// CCPanel.h's DMCCPMakeViews, when Apple builds Control Center: our tiles in place of the placeholders (a tile that cannot be made leaves its
// placeholder, which opens Apple's module).
static void DMCCTMakeTiles(void) {
    DMCCTCheck();
    if (!gCCTTiles) gCCTTiles = [NSHashTable weakObjectsHashTable];
    DMCCTConnectivityTile *c = [DMCCTConnectivityTile new];
    gCCTConn = c;
    NSArray<DMCCTTile *> *tiles = @[c, [[DMCCTWideTile alloc] initWithRole:MSBDCCRoleTileDisplay], [[DMCCTWideTile alloc] initWithRole:MSBDCCRoleTileSound], [DMCCTNowPlayingTile new]];
    for (DMCCTTile *t in tiles) { [gCCTTiles addObject:t]; t.old = YES; DMCCPanelAddTile(t); }
    DMCCTObserve();
    DMCCTBT();   // (made now, while Control Center is built and hidden: a first presentation's ms otherwise)
    DMCCTAirplaneRead(@"the panel's build");   // (Airplane Mode's preferences made and asked once, on our queue: the first presentation shows it)
    if (gCCTPart[kDMCCTPartVolume]) DMCCTVolumeAsk(nil);
    DM_FEATURE_MARK("cc-mac-tiles");
    DMLog([NSString stringWithFormat:@"[cctiles] %lu Mac tiles made", (unsigned long)tiles.count]);
}
// iPadOS 18 (CC18Tiles.h): a tile of a role for a module's host, as many as Control Center makes module instances (the gallery's previews too); what
// the panel's build does here, once, at the first one (Control Center's build, hidden).
static DMCCTTile *DMCCTMakeTileForRole(int role) {
    DMCCTCheck();
    if (!gCCTTiles) gCCTTiles = [NSHashTable weakObjectsHashTable];
    DMCCTTile *t = nil;
    if (role == MSBDCCRoleTileConnectivity) { DMCCTConnectivityTile *c = [DMCCTConnectivityTile new]; if (!gCCTConn) gCCTConn = c; t = c; }
    else if (role == MSBDCCRoleTileDisplay || role == MSBDCCRoleTileSound) t = [[DMCCTWideTile alloc] initWithRole:role];
    else if (role == MSBDCCRoleTileNowPlaying) t = [DMCCTNowPlayingTile new];
    if (!t) return nil;
    [gCCTTiles addObject:t]; t.old = YES;
    static BOOL first = YES;
    if (first) {
        first = NO;
        DMCCTObserve();
        DMCCTBT();
        DMCCTAirplaneRead(@"the first tile on 18");
        if (gCCTPart[kDMCCTPartVolume]) DMCCTVolumeAsk(nil);
        DM_FEATURE_MARK("cc-mac-tiles-18");
    }
    return t;
}
// Control Center about to show (CCPanel.h, before each tile's tileWillPresent) and closed (after each one's tileDidDismiss).
static void DMCCTPanelWillPresent(void) { gCCTShown = YES; DMCCTAirplaneWatch(YES); }
static void DMCCTPanelDidDismiss(void) {
    gCCTShown = NO;
    DMCCTAirplaneWatch(NO);
    if (gWiFiScanning && !gWiFiPanel.window) DMWiFiStopScanning(@"Control Center closed");   // (never past Control Center; a menu of the bar keeps its own)
    DMCCTRunAfterClose(@"Control Center closed");
    MSBDReclaimHeapSoon();
}
// The screen went off (StatusBar.x DMCloseOverlaysForScreenOff): Control Center goes away with it; nothing of ours keeps going meanwhile.
static void DMCCTScreenOff(void) {
    DMBannerScreenOff();   // (a banner's menu and a reply being typed end too)
    if (!gCCTTiles.count) return;
    if (gWiFiScanning && !gWiFiPanel.window) DMWiFiStopScanning(@"the screen went off");
    if (gCCTShown) DMLog(@"[cctiles] the screen went off while Control Center showed");
}

#if DEBUG
// ---- debug read-outs and triggers (cct_*) --------------------------------------------------------------------------------------------------
// The selectors one of Apple's methods sends, read-only (cct_api: what Apple's own Airplane Mode button calls on this iPadOS; 17.5.1's cache:
// -_toggleState sends -setAirplaneMode: to its RadiosPreferences in a block on its queue, its invoke right after the method): its first n
// instructions decoded for an ADRP and an LDR or ADD that load a selector (a selector reference, or the selector itself), and for calls into a
// selector stub (objc_msgSend$...: its first two instructions load it). Every read goes through vm_read_overwrite; a word is a selector only
// when the runtime's own one for its text is that very word.
static BOOL DMCCTPeek(uintptr_t a, void *buf, size_t n) { vm_size_t got = 0; return vm_read_overwrite(mach_task_self(), (vm_address_t)a, n, (vm_address_t)buf, &got) == KERN_SUCCESS && got == n; }
static NSString *DMCCTSelAt(uintptr_t v) {
    char b[96] = {0};
    if (!v || !DMCCTPeek(v, b, sizeof b - 1)) return nil;
    size_t n = strnlen(b, sizeof b - 1);
    if (n == 0 || n >= sizeof b - 1) return nil;
    for (size_t i = 0; i < n; i++) if ((unsigned char)b[i] < 0x20 || (unsigned char)b[i] > 0x7e) return nil;
    return (uintptr_t)sel_getName(sel_getUid(b)) == v ? @(b) : nil;   // (a selector is its uniqued name)
}
static NSString *DMCCTSelsOf(Class cls, NSString *selName, int n) {
    Method m = cls ? class_getInstanceMethod(cls, NSSelectorFromString(selName)) : NULL;
    if (!m) return @" (no such method)";
    uintptr_t pc = (uintptr_t)ptrauth_strip((void *)method_getImplementation(m), ptrauth_key_asia);
    uint32_t code[128];
    n = MIN(n, 128);
    if (!DMCCTPeek(pc, code, n * 4)) return @" (unreadable)";
    uintptr_t page[32] = {0};
    NSMutableOrderedSet *seen = [NSMutableOrderedSet orderedSet];
    for (int i = 0; i < n; i++) {
        uint32_t c = code[i]; uintptr_t at = pc + 4 * i;
        if ((c & 0x9F000000) == 0x90000000) {   // adrp
            int64_t imm = (int64_t)((((c >> 5) & 0x7FFFF) << 2) | ((c >> 29) & 3)); if (imm & (1 << 20)) imm -= 1 << 21;
            page[c & 31] = (at & ~(uintptr_t)0xFFF) + (uintptr_t)(imm << 12);
        } else if ((c & 0xFFC00000) == 0xF9400000 && page[(c >> 5) & 31]) {   // ldr x, [x, #imm]: a selector reference
            uintptr_t slot = page[(c >> 5) & 31] + ((c >> 10) & 0xFFF) * 8, v = 0;
            NSString *sel = DMCCTPeek(slot, &v, 8) ? DMCCTSelAt(v) : nil;
            if (sel) [seen addObject:sel];
        } else if ((c & 0xFF800000) == 0x91000000 && page[(c >> 5) & 31]) {   // add x, x, #imm: a selector itself
            NSString *sel = DMCCTSelAt(page[(c >> 5) & 31] + ((c >> 10) & 0xFFF));
            if (sel) [seen addObject:sel];
        } else if ((c & 0xFC000000) == 0x94000000 || (c & 0xFC000000) == 0x14000000) {   // bl / b: a selector stub's selector
            int64_t imm = c & 0x3FFFFFF; if (imm & (1 << 25)) imm -= 1 << 26;
            uintptr_t t = at + (uintptr_t)(imm * 4); uint32_t st[2];
            if (!DMCCTPeek(t, st, 8) || (st[0] & 0x9F000000) != 0x90000000 || (st[0] & 31) != 1 || (st[1] & 0xFFC00000) != 0xF9400000) continue;
            int64_t si = (int64_t)((((st[0] >> 5) & 0x7FFFF) << 2) | ((st[0] >> 29) & 3)); if (si & (1 << 20)) si -= 1 << 21;
            uintptr_t slot = (t & ~(uintptr_t)0xFFF) + (uintptr_t)(si << 12) + ((st[1] >> 10) & 0xFFF) * 8, v = 0;
            NSString *sel = DMCCTPeek(slot, &v, 8) ? DMCCTSelAt(v) : nil;
            if (sel) [seen addObject:sel];
        }
    }
    return seen.count ? [@" " stringByAppendingString:[seen.array componentsJoinedByString:@", "]] : @" (none found)";
}
static NSString *DMCCTColorText(UIColor *c, UITraitCollection *tc) {   // ("rgb(255,159,10)": a colour as it resolves there)
    CGFloat r = 0, g = 0, b = 0, a = 0;
    UIColor *x = tc ? [c resolvedColorWithTraitCollection:tc] : c;
    if (![x getRed:&r green:&g blue:&b alpha:&a]) return @"rgb(?)";
    return [NSString stringWithFormat:@"rgb(%.0f,%.0f,%.0f)%@", r * 255.0, g * 255.0, b * 255.0, a < 0.999 ? [NSString stringWithFormat:@" a%.2f", a] : @""];
}
static void DMCCTAPIReport(void) {   // cct_api: every row as this iPadOS has it, and the parts in force
    for (size_t i = 0; i < sizeof(kDMCCTNeeds) / sizeof(kDMCCTNeeds[0]); i++) {
        const DMCCTNeedRow *r = &kDMCCTNeeds[i]; Class c = objc_getClass(r->cls);
        Method m = !c ? NULL : r->meta ? class_getClassMethod(c, sel_registerName(r->sel)) : class_getInstanceMethod(c, sel_registerName(r->sel));
        DMLog([NSString stringWithFormat:@"[cctiles] api %c[%s %s] %s (we use %s)%@", r->meta ? '+' : '-', r->cls, r->sel, m ? method_getTypeEncoding(m) : "MISSING", r->enc, DMCCTRowOK(r) ? @"" : @" -- NOT AS EXPECTED"]);
    }
    Class apc = objc_getClass("CCUIConnectivityAirplaneViewController");   // (Apple's own button: loaded with its Connectivity module)
    NSMutableString *iv = [NSMutableString string];
    unsigned ni = 0; Ivar *ivs = apc ? class_copyIvarList(apc, &ni) : NULL;
    for (unsigned i = 0; i < ni; i++) [iv appendFormat:@" %s %s", ivar_getName(ivs[i]), ivar_getTypeEncoding(ivs[i]) ?: ""];
    free(ivs);
    DMLog([NSString stringWithFormat:@"[cctiles] api: Apple's Airplane Mode button %@:%@; -_toggleState sends%@; -buttonTapped: sends%@", apc ? NSStringFromClass(apc) : @"not loaded", iv.length ? iv : @" (no ivars)",
        DMCCTSelsOf(apc, @"_toggleState", 96), DMCCTSelsOf(apc, @"buttonTapped:", 32)]);
    CFTimeInterval ta0 = CACurrentMediaTime();
    __block int ap = -1; __block BOOL made = NO;
    if (gCCTPart[kDMCCTPartAirplane]) dispatch_sync(DMCCTQueue(), ^{ id<DMCCTRadios> p = DMCCTRadiosNow(); made = p != nil; if (p) ap = [p airplaneMode] ? 1 : 0; });   // (debug: read-only)
    DMLog([NSString stringWithFormat:@"[cctiles] api: RadiosPreferences made %d, -airplaneMode %d (%.2f ms on our queue, asked from the main thread), shown %d", made, ap, (CACurrentMediaTime() - ta0) * 1000.0, gCCTAirplaneOn]);
    Method bc = class_getInstanceMethod(objc_getClass("SBDisplayBrightnessController"), NSSelectorFromString(@"setBrightnessLevel:animated:"));
    DMLog([NSString stringWithFormat:@"[cctiles] api: brightness set %s; MediaRemote %d; volume note %@; BluetoothManager made %d", bc ? method_getTypeEncoding(bc) : "MISSING", gCCTMR.ok, gCCTVolumeNote, DMCCTBT() != nil]);
}
static void DMCCTState(void) {   // cct_state: what each tile shows (names hashed)
    DMCCTConnectivityTile *c = gCCTConn;
    for (DMCCTConnRow *r in c.rows) DMLog([NSString stringWithFormat:@"[cctiles] state %@: on %d usable %d line %@ frame %@", r.title.text, r.on, r.usable,
        r.kind == kMSBDCCTRowWiFi ? DMWiFiTag(r.line.text) : r.line.text, NSStringFromCGRect(r.frame)]);
    NSArray *devs = DMCCTBTDevices(NO);
    NSUInteger con = 0; for (id d in devs) if (DMCCTBTDeviceConnected(d)) con++;
    DMLog([NSString stringWithFormat:@"[cctiles] state Bluetooth: available %d powered %d, %lu paired, %lu connected; Airplane Mode %d (answer %d, test state %d); page %d", DMCCTBTAvailable(), DMCCTBTPowered(),
        (unsigned long)devs.count, (unsigned long)con, DMCCTAirplaneState(), gCCTAirplaneOn, gCCTFakeAirplane, c.page]);
    for (DMCCTConnRow *r in c.rows) DMLog([NSString stringWithFormat:@"[cctiles] state %@: circle %@ %@, font %.2f / %.2f pt, chevron %d", r.title.text, NSStringFromCGRect(r.circle.frame), DMCCTColorText(r.circle.backgroundColor, r.circle.traitCollection),
        r.title.font.pointSize, r.line.font.pointSize, !r.chevron.hidden]);
    for (int role = MSBDCCRoleTileDisplay; role <= MSBDCCRoleTileSound; role++) {
        DMCCTWideTile *t = (DMCCTWideTile *)DMCCTTileOf(role);
        DMLog([NSString stringWithFormat:@"[cctiles] state %@: slider %d%% usable %d, system %d%%, frame %@", t.tid, MSBDCCTPercent(t.slider.value), t.usable,
            MSBDCCTPercent(role == MSBDCCRoleTileDisplay ? DMCCTBrightness() : DMCCTVolume(NULL)), NSStringFromCGRect(t.slider.frame)]);
    }
    DMCCTNowPlayingTile *n = (DMCCTNowPlayingTile *)DMCCTTileOf(MSBDCCRoleTileNowPlaying);
    DMLog([NSString stringWithFormat:@"[cctiles] state Now Playing: app %d playing %d, title %lu chars, artwork %d; shown %d", n.hasApp, n.playing, (unsigned long)n.title.text.length, n.artKey != nil, gCCTShown]);
}
static void DMCCTAXDump(UIView *v, int depth, int *count) {   // cct_ax: the panel's elements in VoiceOver's order (names hashed where they are a network's)
    if (!v || depth > 12 || *count > 80) return;
    if (v.isAccessibilityElement) {
        (*count)++;
        BOOL names = ([v isKindOfClass:[DMCCTConnRow class]] && ((DMCCTConnRow *)v).kind != kMSBDCCTRowAirplane) || ([v isKindOfClass:[UIControl class]] && ![v isKindOfClass:[DMCCTConnRow class]]);   // (a network's or a track's name in the value: hashed; Airplane Mode's On / Off is none)
        DMLog([NSString stringWithFormat:@"[cctiles] ax %d: %@ \"%@\" value \"%@\" traits 0x%llx actions %lu", *count, NSStringFromClass([v class]), v.accessibilityLabel, names && ![v isKindOfClass:[DMCCTSlider class]] ? DMWiFiTag(v.accessibilityValue) : v.accessibilityValue,
            (unsigned long long)v.accessibilityTraits, (unsigned long)v.accessibilityCustomActions.count]);
        return;
    }
    NSArray *kids = v.accessibilityElements.count ? v.accessibilityElements : v.subviews;
    for (id k in kids) if ([k isKindOfClass:[UIView class]] && !((UIView *)k).hidden && ((UIView *)k).alpha > 0.01) DMCCTAXDump(k, depth + 1, count);
}
static BOOL DMCCTDebugTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"cct_api"]) { DMCCTAPIReport(); return YES; }
    if ([cmd isEqualToString:@"cct_state"]) { DMCCTState(); return YES; }
    if ([cmd isEqualToString:@"cct_rowtime"]) {   // what a page's rows cost to make: plain rows, network rows, the Wi-Fi menu's whole builder, the records' own answers
        CFTimeInterval t0 = CACurrentMediaTime();
        for (int i = 0; i < 15; i++) (void)[[DMRow alloc] initWithTitle:@"Row" enabled:YES handler:^{}];
        CFTimeInterval t1 = CACurrentMediaTime();
        for (int i = 0; i < 15; i++) (void)[[DMWiFiNetworkRow alloc] initWithName:@"Row" secure:YES bars:3 handler:^{}];
        CFTimeInterval t2 = CACurrentMediaTime();
        NSString *sig = nil; NSArray *items = DMWiFiMenuItems(&sig);
        CFTimeInterval t3 = CACurrentMediaTime();
        int known = 0; for (id r in DMWiFiRecords()) known += DMWiFiRecKnown(r);
        CFTimeInterval t4 = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[cctiles] rows: 15 plain %.2f ms, 15 network %.2f ms, the Wi-Fi builder (%lu items) %.2f ms, %lu records' known %.2f ms (%d)", (t1 - t0) * 1000.0, (t2 - t1) * 1000.0,
            (unsigned long)items.count, (t3 - t2) * 1000.0, (unsigned long)DMWiFiRecords().count, (t4 - t3) * 1000.0, known]);
        return YES;
    }
    if ([cmd isEqualToString:@"cct_ax"]) { int n = 0; DMCCTAXDump(gCCPScroll, 0, &n); DMLog([NSString stringWithFormat:@"[cctiles] ax: %d elements", n]); return YES; }
    if ([cmd hasPrefix:@"cct_btfake_"]) { gCCTFakeBT = [[cmd substringFromIndex:11] intValue]; gCCTFakeDevices = nil; DMLog([NSString stringWithFormat:@"[cctiles] Bluetooth test state %d", gCCTFakeBT]); DMCCTStateChanged(kMSBDCCTRowBluetooth); return YES; }
    if ([cmd hasPrefix:@"cct_apfake_"]) {   // cct_apfake_<-1|0|1>: Airplane Mode shown off / on (look only: the radio is never asked), -1 the real state again
        int v = [[cmd substringFromIndex:11] intValue]; gCCTFakeAirplane = v == 0 || v == 1 ? v : -1;
        DMLog([NSString stringWithFormat:@"[cctiles] Airplane Mode test state %d", gCCTFakeAirplane]); DMCCTConnShow(); return YES;
    }
    if ([cmd hasPrefix:@"cct_npfake_"]) { gCCTFakeNow = [[cmd substringFromIndex:11] intValue]; DMLog([NSString stringWithFormat:@"[cctiles] Now Playing test state %d", gCCTFakeNow]); DMCCTMarkOld(MSBDCCRoleTileNowPlaying); return YES; }
    if ([cmd hasPrefix:@"cct_page_"]) {   // cct_page_<wifi|bt|ap|sound>: a page opens as its row's tap or the chevron opens it (Airplane Mode has none)
        NSString *k = [cmd substringFromIndex:9];
        if ([k isEqualToString:@"sound"]) DMCCPanelOpenDetail(DMCCTTileOf(MSBDCCRoleTileSound));
        else [gCCTConn dm_openPage:[k isEqualToString:@"wifi"] ? kMSBDCCTRowWiFi : [k isEqualToString:@"bt"] ? kMSBDCCTRowBluetooth : kMSBDCCTRowAirplane];
        return YES;
    }
    if ([cmd hasPrefix:@"cct_tap_"]) {   // cct_tap_<wifi|bt|ap>: its round button, ONLY on a test state (a real radio is never switched from a trigger)
        NSString *k = [cmd substringFromIndex:8];
        int kind = [k isEqualToString:@"wifi"] ? kMSBDCCTRowWiFi : [k isEqualToString:@"bt"] ? kMSBDCCTRowBluetooth : kMSBDCCTRowAirplane;
        BOOL fake = kind == kMSBDCCTRowWiFi ? gWiFiFakeState != 0 : kind == kMSBDCCTRowBluetooth ? gCCTFakeBT != 0 : gCCTFakeAirplane >= 0;
        if (!fake) { DMLog(@"[cctiles] cct_tap_ refused: no test state set (it would switch the radio)"); return YES; }
        [gCCTConn dm_toggle:kind];
        return YES;
    }
    if ([cmd hasPrefix:@"cct_level_"]) {   // cct_level_<display|sound>_<0..1>: the slider moved there, as a drag ends (the real brightness / volume)
        NSArray *p = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        DMCCTWideTile *t = (DMCCTWideTile *)DMCCTTileOf([p[0] isEqualToString:@"display"] ? MSBDCCRoleTileDisplay : MSBDCCRoleTileSound);
        if (p.count == 2 && t) { [t.slider dm_setValue:[p[1] doubleValue]]; [t dm_slid:t.slider.value done:YES]; }
        return YES;
    }
    if ([cmd hasPrefix:@"cct_axstep_"]) {   // cct_axstep_<display|sound>_<up|down>: VoiceOver's swipe on the slider
        NSArray *p = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        DMCCTWideTile *t = (DMCCTWideTile *)DMCCTTileOf([p[0] isEqualToString:@"display"] ? MSBDCCRoleTileDisplay : MSBDCCRoleTileSound);
        if (p.count == 2 && t) { if ([p[1] isEqualToString:@"up"]) [t.slider accessibilityIncrement]; else [t.slider accessibilityDecrement]; DMLog([NSString stringWithFormat:@"[cctiles] %@ ax step: %@", t.tid, t.slider.accessibilityValue]); }
        return YES;
    }
    if ([cmd hasPrefix:@"cct_np_"]) {   // cct_np_<play|next>: the player's buttons, ONLY on a test state (never KT's music)
        if (!gCCTFakeNow) { DMLog(@"[cctiles] cct_np_ refused: no test state set"); return YES; }
        [(DMCCTNowPlayingTile *)DMCCTTileOf(MSBDCCRoleTileNowPlaying) dm_send:[cmd hasSuffix:@"next"] ? kDMCCTMRNextTrack : kDMCCTMRTogglePlayPause];
        return YES;
    }
    if ([cmd hasPrefix:@"cct_details_"]) {   // cct_details_<display|sound>: the chevron
        DMCCTWideTile *t = (DMCCTWideTile *)DMCCTTileOf([[cmd substringFromIndex:12] isEqualToString:@"display"] ? MSBDCCRoleTileDisplay : MSBDCCRoleTileSound);
        [t dm_details];
        return YES;
    }
    if ([cmd isEqualToString:@"cct_nowopen"]) { [(DMCCTNowPlayingTile *)DMCCTTileOf(MSBDCCRoleTileNowPlaying) dm_open]; return YES; }
    if ([cmd hasPrefix:@"cct_row_"]) {   // cct_row_<n>: the open page's n-th row used (its action, as a tap); a network's row only with test networks (wififake_)
        int n = [[cmd substringFromIndex:8] intValue], i = 0;
        UIView *page = gCCPDetail;
        NSMutableArray *rows = [NSMutableArray array];
        NSMutableArray *todo = [NSMutableArray arrayWithObject:page ?: [UIView new]];
        while (todo.count) { UIView *v = todo.firstObject; [todo removeObjectAtIndex:0]; if ([v isKindOfClass:[DMRow class]]) [rows addObject:v]; else [todo addObjectsFromArray:v.subviews]; }
        DMRow *r = n >= 0 && n < (int)rows.count ? rows[n] : nil;
        int kind = gCCTConn.page;
        BOOL network = [r isKindOfClass:[DMWiFiNetworkRow class]], settings = [r.label.text hasSuffix:@"Settings…"] || [r.label.text isEqualToString:@"Other Networks…"];
        BOOL real = !settings && ((network && !gWiFiFake) || (kind == kMSBDCCTRowBluetooth && !gCCTFakeBT));
        for (DMRow *x in rows) DMLog([NSString stringWithFormat:@"[cctiles] row %d: %@%@%@", i++, DMWiFiTag(x.label.text), x.checked ? @" (ticked)" : @"", x.enabled ? @"" : @" (greyed)"]);
        if (!r || real) { DMLog([NSString stringWithFormat:@"[cctiles] cct_row_%d: %@", n, r ? @"refused (it would join a network or switch a device: use a test state)" : @"no such row"]); return YES; }
        DMLog([NSString stringWithFormat:@"[cctiles] row %d used", n]);
        [r sendActionsForControlEvents:UIControlEventTouchUpInside];
        return YES;
    }
    return NO;
}
#endif
// ==== END SECTION: CCTiles.h ====
// ==== SECTION: CC18Shape.h ====
// CC18Shape.h -- our own Control Center on iPadOS 18 (Control Center Style Mac; 1.8.0 P5b, plans/control-center-1.8.0.md 1.3; the P5 spike's path
// (b), plans/control-center-evidence/p5-18/; KT 3 Nov ~16:10): Apple's own 18 Control Center re-shaped into the Mac panel. On 18 every tile --
// Apple's modules and the WidgetKit controls alike -- is a SpringBoardHome icon view on Apple's paging controller's icon lists, which Apple tears
// down and builds again as its pages scroll, drags and resizes in edit mode and takes out of its parent for an expansion: adopting them into a
// panel of ours (15-17, CCPanel.h) would be an icon engine of our own (the spike's NO-GO for path (a)). So the tiles stay Apple's, in Apple's
// grid, and the grid is told where to go:
//  - one answer: -[CCUIOverlayStatusBarPresentationProvider _edgeInsetsForContentSize:withinBounds:contentEdgeInsets:orientation:], the insets
//    Apple lays its grid out with (common/CCLayout.h MSBDCC18Insets, Mac-tested): the tiles under our menu bar at the screen's right (left in a
//    right-to-left language), where the 15-17 panel's are. Everything of Apple's that follows the grid's place follows by itself: the
//    presentation's module motion, expanded modules out of their tiles and back, edit mode, the gallery, the controls, the pages;
//  - our material behind the tiles (the panel: our menus' material, kept dark -- Apple's 18 content is white on dark in both appearances),
//    Apple's + (edit) and power buttons in its top row (KT: shown, working as on stock -- Apple's own buttons, moved into our row with their
//    targets; a hold there is the button's own, never edit mode's), Apple's page dots beside it (KT: shown) on a capsule of our material (Apple
//    draws them white for its own backdrop); a tap on the panel's empty places is not a tap outside; Apple's full-screen backdrop and its header
//    (the status bar copy, its labels, the chevron) hidden while the panel shows -- our menu bar stays visible over Control Center;
//  - Apple's look back behind one of its modules opened expanded (its backdrop, our material and row away) and while editing (Apple's insets,
//    header, backdrop and dots: edit mode, the gallery and the controls stay Apple's, KT);
//  - the render server's routing: where SpringBoard's window draws nothing a touch goes to the app beneath (with Apple's backdrop hidden a tap
//    outside the panel reached the app, Control Center stayed open): a full-screen layer hit-tested as opaque, with no fill (a 2 % fill cost every
//    opening 3-4 more long frames than stock on the A12Z, the spike's measure), brings it back to Apple's own dismissal;
//  - our material, row and the dots' capsule fade with Apple's presentation progress; while the pages scroll the panel stays and takes the next
//    page's height once they rest; on the Lock Screen it hangs under our bar as everywhere (our bar's locked look is drawn there: SpringBoard's
//    status bar window over the Cover Sheet, the status icons on its band);
//  - Apple's page dots beside the panel wherever Apple places them: each of its placements (its layout, a presentation step, its own handling
//    of a touch on them) is turned into ours as Apple makes it; and a pull opens the panel on its page wherever it starts -- Apple's pull goes
//    on into its paging when the finger, past the full presentation, is in the dots' area, which beside the panel lay under our status icons;
//    nothing goes on past the full presentation in the panel (Apple shrank its pages about the screen's middle as a paging hint and
//    rubber-banded its tiles down: they slid out of the panel while the finger kept pulling);
//  - Esc on a hardware keyboard goes one level back (what Apple presents closes: an expanded module, the sensor list, edit mode), else
//    Control Center closes -- as the 15-17 panel's page and close;
//  - Apple's sensor attribution (the camera or microphone in use: "Camera" with its dots, a tap opens Apple's list of the apps) in the panel's
//    top row between + and power, as macOS shows what uses them at the top of its Control Center: Apple's header then shows, with nothing of its
//    own but that control, and takes no touch but the control's within the row (an optional part of the table: without it, 1.8.0's panel).
// Everything Apple's is asked through the checked table below (class, method, type encoding, instance variable), all or nothing: one row missing or
// of another shape and nothing is hooked, Control Center stays iPadOS's, and the verdict says why (common/CCMacCheck.h's record, the one CCPanel.h
// writes on 15-17: Settings' Style page, Report a Problem). Mac only when it is the style (common/CCStyle.h as SpringBoard reads it, CCStyleSB.h:
// "mac" stored); false (the crash guard's: tools/crashmap-rules.txt "controlcenter") or any other style is iPadOS's own Control Center, untouched.
// Performance: nothing runs while Control Center is closed; each presentation step sets two alphas in Apple's own animation; our part of Apple's
// layout is a walk over the page's icon views (0.2-0.3 ms in a debug build, the spike).
// Included once by StatusBar.x, after CCPanel.h (its verdict's writer, the style's reader, DMCCPRTL, DMCCPLockedNow).
#include "../common/CCLayout.h"     // (the insets, the panel, its top row and the dots beside it -- plain C, tools/test-cclayout.sh)
#include "../common/CCMacCheck.h"   // (the verdict's record: MSBD_CC_CHECK_KEY)
#include "../common/IdlePulse.h"   // (the slack of a look at rest: MSBD_IDLE_SLACK)
#include "../common/CC18MacLayout.h" // (the Mac panel's own layout of tiles, 1.8.1 item 1)
#include "../common/Diag.h"

#define kDMCC18Main "CCUIMainViewController"
#define kDMCC18Paging "CCUIPagingViewController"
#define kDMCC18Provider "CCUIOverlayStatusBarPresentationProvider"   // (the iPad's: +[CCUIMainViewController _presentationProviderForDevice], 18.5)
#define kDMCC18Header "CCUIHeaderPocketView"
#define kDMCC18Folder "_TtC15ControlCenterUI22IconListRootFolderView"   // (ControlCenterUI.IconListRootFolderView: Control Center's pages' root folder view)
#define kDMCC18RectT "{CGRect={CGPoint=dd}{CGSize=dd}}"
#define kDMCC18InsetsT "{UIEdgeInsets=dddd}"

// ---- state ---------------------------------------------------------------------------------------------------------------------------------
static BOOL gCC18Supported = NO;   // iPadOS 18, the API check passed (DMCC18Init)
static BOOL gCC18Hooked = NO;      // our hooks are in (Mac was chosen at the start, or since); they only act while gCC18On
static BOOL gCC18On = NO;          // the Mac shape is in force
static BOOL gCC18Pending = NO;     // a style change waits for Control Center to close (DMCC18ApplyStyle)
static unsigned gCC18PendingGen = 0;
static BOOL gCC18Want = NO;        // ours is the style (or will be once Control Center has closed): the menu bar's Control Center icon (BatteryMenu.h)
static BOOL gCC18Shown = NO;       // Control Center shows: its controller's -_willPresent to its -_didDismiss (our hooks; never asked of the controller here)
static BOOL gCC18Editing = NO;     // Apple's edit mode: Apple's whole look while it lasts
static BOOL gCC18Expanded = NO;    // one of Apple's modules is open expanded: Apple's backdrop behind it, our material and row away
static __weak UIViewController *gCC18Main;   // the main screen's CCUIMainViewController (the one shaped)
static UIView *gCC18Material;      // the panel: our material (a blur in a shadowed view) behind Apple's tiles
static UIVisualEffectView *gCC18Blur;
static UIView *gCC18Route;         // the routing layer (full screen, no fill, hit-tested as opaque)
static UIView *gCC18Row;           // the panel's top row: Apple's + and power buttons, moved in
static UIVisualEffectView *gCC18DotsPill;   // our material behind Apple's page dots beside the panel (they are white for Apple's backdrop, hidden here)
static __weak UIView *gCC18Edit, *gCC18Power;      // Apple's buttons while they are in our row ...
static __weak UIView *gCC18ButtonsHome;            // ... the header they came from, and where in it
static NSUInteger gCC18EditAt = NSNotFound, gCC18PowerAt = NSNotFound;
static BOOL gCC18HidBack = NO, gCC18HidHeader = NO;   // what the shape hid (only that is shown again)
static NSHashTable<UIView *> *gCC18HidHeaderParts;    // (the header's own views hidden while it shows only its sensor control: shown again)
static NSURL *gCC18AppleDesired;                      // (Apple's own desired-state file, seen when the store changes: put back with its layout)
static BOOL gCC18HaveSensor = NO;                     // Apple's sensor attribution rows passed: its control in the panel (DMCC18HeaderLook)
static BOOL gCC18HaveTiles = NO;                      // the Mac layout's rows passed: Apple's grid reads the Mac panel's own layout of tiles (DMCC18StoreInit)
static BOOL gCC18HavePull = NO;                       // the pull's rows passed: nothing past the full presentation in the panel (DMCC18PullState)
static BOOL gCC18HaveEsc = NO;                        // Esc's rows passed: one level back or Control Center closes (DMCC18PanelEscape)
static CGPoint gCC18DotsApple, gCC18DotsOurs;            // Apple's page dots: where Apple had them, where we put them (Apple's place back with its look)
static CGRect gCC18DotsAppleBounds;                      // (and the size Apple gave them)
static BOOL gCC18DotsMoved = NO;
static __weak UIView *gCC18Dots;                         // (the page control placed: its setters' hooks know it)
static BOOL gCC18PlacingDots = NO;                       // (our own writes of its place: they pass those hooks)
#if DEBUG
static int gCC18InStep = 0, gCC18InFolder = 0, gCC18InLayoutViews = 0, gCC18InMainLayout = 0;   // (the dots' trace: which of Apple's calls we are in)
#endif
static CGRect gCC18Grid;           // the grid's columns and rows as our insets placed them (the main view's space); empty: not answered yet
static double gCC18PanelTop = 0;   // the panel's top there
static BOOL gCC18GridRTL = NO;
static double gCC18LaidBar = -1;   // (the bar's height our last answer was worked out for: laid out again when it changes)
static unsigned gCC18SettleGen = 0;
static NSMutableArray<NSString *> *gCC18CheckOptional;
static void DMCC18Views(NSString *why);
static void DMCC18Relayout(NSString *why);
static void DMCC18ApplyStyle(NSString *why);
static BOOL DMCC18PanelWanted(void) { return gCC18Want; }

// ---- the API table -------------------------------------------------------------------------------------------------------------------------
// Every method we hook, call or read, with the type encoding read on 18.5 (22F76, the A12Z: the spike's c18_api, plans/control-center-evidence/
// p5-18/hook-table-18.5.txt, and this build's own check).
static UIEdgeInsets (*o_DMCC18Insets)(id, SEL, CGSize, CGRect, UIEdgeInsets, long long);
static void (*o_DMCC18LayoutViews)(id, SEL);
static void (*o_DMCC18MainLayout)(id, SEL);
static void (*o_DMCC18Update)(id, SEL, id, id);
static void (*o_DMCC18Editing)(id, SEL, id, BOOL);
static void (*o_DMCC18WillExpand)(id, SEL, id, id);
static void (*o_DMCC18DidClose)(id, SEL, id, id);
static void (*o_DMCC18DidScroll)(id, SEL, id);
static void (*o_DMCC18WillPresent)(id, SEL);
static void (*o_DMCC18DidDismiss)(id, SEL);
static void (*o_DMCC18HeaderLayout)(id, SEL);
static BOOL (*o_DMCC18TapBegin)(id, SEL, id);
static BOOL (*o_DMCC18EditPressBegin)(id, SEL, id);
static void (*o_DMCC18FolderLayout)(id, SEL);
static void (*o_DMCC18Continue)(id, SEL, CGPoint);
static void (*o_DMCC18ExtendArea)(id, SEL, BOOL);
static void (*o_DMCC18DotsSetCenter)(id, SEL, CGPoint);
static void (*o_DMCC18DotsSetBounds)(id, SEL, CGRect);
static void (*o_DMCC18DotsSetFrame)(id, SEL, CGRect);
static id (*o_DMCC18PullState)(id, SEL, unsigned long long, BOOL, CGPoint);
static CGRect (*o_DMCC18SensorFrame)(id, SEL);
static UIView *(*o_DMCC18HeaderHit)(id, SEL, CGPoint, UIEvent *);
static id (*o_DMCC18StoreInit)(id, SEL, NSURL *, NSURL *);
static UIEdgeInsets DMCC18Insets(id self, SEL _cmd, CGSize size, CGRect bounds, UIEdgeInsets edge, long long orientation);
static void DMCC18LayoutViews(id self, SEL _cmd);
static void DMCC18MainLayout(id self, SEL _cmd);
static void DMCC18Update(id self, SEL _cmd, id state, id completion);
static void DMCC18Editing(id self, SEL _cmd, id paging, BOOL editing);
static void DMCC18WillExpand(id self, SEL _cmd, id paging, id vc);
static void DMCC18DidClose(id self, SEL _cmd, id paging, id vc);
static void DMCC18DidScroll(id self, SEL _cmd, id scrollView);
static void DMCC18WillPresentHook(id self, SEL _cmd);
static void DMCC18DidDismissHook(id self, SEL _cmd);
static void DMCC18HeaderLayout(id self, SEL _cmd);
static BOOL DMCC18TapBegin(id self, SEL _cmd, id gr);
static BOOL DMCC18EditPressBegin(id self, SEL _cmd, id gr);
static void DMCC18FolderLayout(id self, SEL _cmd);
static void DMCC18Continue(id self, SEL _cmd, CGPoint location);
static void DMCC18ExtendArea(id self, SEL _cmd, BOOL extend);
static void DMCC18DotsSetCenter(id self, SEL _cmd, CGPoint c);
static void DMCC18DotsSetBounds(id self, SEL _cmd, CGRect b);
static void DMCC18DotsSetFrame(id self, SEL _cmd, CGRect f);
static id DMCC18PullState(id self, SEL _cmd, unsigned long long type, BOOL interactive, CGPoint translation);
static CGRect DMCC18SensorFrame(id self, SEL _cmd);
static UIView *DMCC18HeaderHit(id self, SEL _cmd, CGPoint p, UIEvent *e);
static id DMCC18StoreInit(id self, SEL _cmd, NSURL *current, NSURL *desired);
static void DMCC18TilesWillPresent(void);   // (CC18Tiles.h)
static void DMCC18TilesDidDismiss(void);
static BOOL DMCC18PagePanelEscape(void);
static void DMCC18PageFollowsPanel(void);
enum { kDMCC18Core = 0, kDMCC18PartSensor, kDMCC18PartTiles, kDMCC18PartPull, kDMCC18PartEsc };   // (a part's rows not there: that part only is left out -- the rest of the panel goes on)
typedef struct { const char *cls, *sel, *enc; void *fn; void **orig; const char *what; int part; } DMCC18HookRow;
static DMCC18HookRow kDMCC18Hooks[] = {
    { kDMCC18Provider, "_edgeInsetsForContentSize:withinBounds:contentEdgeInsets:orientation:", kDMCC18InsetsT "104@0:8{CGSize=dd}16" kDMCC18RectT "32" kDMCC18InsetsT "64q96",
      (void *)DMCC18Insets, (void **)&o_DMCC18Insets, "where Apple lays its grid out (the Mac panel's place)" },
    { kDMCC18Provider, "layoutViews", "v16@0:8", (void *)DMCC18LayoutViews, (void **)&o_DMCC18LayoutViews, "Apple's layout of Control Center: our material, row and the dots after it" },
    { kDMCC18Main, "viewWillLayoutSubviews", "v16@0:8", (void *)DMCC18MainLayout, (void **)&o_DMCC18MainLayout, "the main view's layout (the same)" },
    { kDMCC18Main, "_updatePresentationForTransitionState:withCompletionHander:", "v32@0:8@16@?24", (void *)DMCC18Update, (void **)&o_DMCC18Update, "every presentation step: our material fades with it" },
    { kDMCC18Main, "pagingViewController:editingDidChange:", "v28@0:8@16B24", (void *)DMCC18Editing, (void **)&o_DMCC18Editing, "edit mode: Apple's whole look" },
    { kDMCC18Main, "pagingViewController:willExpand:", "v32@0:8@16@24", (void *)DMCC18WillExpand, (void **)&o_DMCC18WillExpand, "a module opens expanded: Apple's backdrop behind it" },
    { kDMCC18Main, "pagingViewController:didClose:", "v32@0:8@16@24", (void *)DMCC18DidClose, (void **)&o_DMCC18DidClose, "it closed: the panel back" },
    { kDMCC18Main, "scrollViewDidScroll:", "v24@0:8@16", (void *)DMCC18DidScroll, (void **)&o_DMCC18DidScroll, "the pages scroll: the next page's height once they rest" },
    { "SBControlCenterController", "_willPresent", "v16@0:8", (void *)DMCC18WillPresentHook, (void **)&o_DMCC18WillPresent, "Control Center about to show (the Lock Screen's place)" },
    { "SBControlCenterController", "_didDismiss", "v16@0:8", (void *)DMCC18DidDismissHook, (void **)&o_DMCC18DidDismiss, "Control Center closed (a style change waiting)" },
    { kDMCC18Header, "layoutSubviews", "v16@0:8", (void *)DMCC18HeaderLayout, (void **)&o_DMCC18HeaderLayout, "Apple's + and power buttons kept in our row" },
    { kDMCC18Main, "_dismissalTapGestureRecognizerShouldBegin:", "B24@0:8@16", (void *)DMCC18TapBegin, (void **)&o_DMCC18TapBegin, "a tap in our panel is not a tap outside" },
    { kDMCC18Main, "_editingLongPressGestureRecognizerShouldBegin:", "B24@0:8@16", (void *)DMCC18EditPressBegin, (void **)&o_DMCC18EditPressBegin, "a hold on the + or power button in our row is not edit mode's" },
    { kDMCC18Folder, "layoutSubviews", "v16@0:8", (void *)DMCC18FolderLayout, (void **)&o_DMCC18FolderLayout, "Apple's page dots placed again beside the panel after Apple places them" },
    { kDMCC18Main, "_evaluatePresentationContinuationIntoPagingWithLocation:", "v32@0:8{CGPoint=dd}16", (void *)DMCC18Continue, (void **)&o_DMCC18Continue, "a pull goes on into Apple's paging: not in the panel (it opens on its page)" },
    { kDMCC18Folder, "setShouldExtendAreaForPagingContinuation:", "v20@0:8B16", (void *)DMCC18ExtendArea, (void **)&o_DMCC18ExtendArea, "the area Apple makes for that while a pull lasts: none in the panel" },
    { "SBIconListPageControl", "setCenter:", "v32@0:8{CGPoint=dd}16", (void *)DMCC18DotsSetCenter, (void **)&o_DMCC18DotsSetCenter, "Apple places its page dots: beside the panel at once" },
    { "SBIconListPageControl", "setBounds:", "v48@0:8" kDMCC18RectT "16", (void *)DMCC18DotsSetBounds, (void **)&o_DMCC18DotsSetBounds, "(the same, their size)" },
    { "SBIconListPageControl", "setFrame:", "v48@0:8" kDMCC18RectT "16", (void *)DMCC18DotsSetFrame, (void **)&o_DMCC18DotsSetFrame, "(the same, their frame)" },
    { kDMCC18Provider, "transitionStateForType:interactive:translation:", "@44@0:8Q16B24{CGPoint=dd}28", (void *)DMCC18PullState, (void **)&o_DMCC18PullState, "a pull's transition state: nothing past the full presentation in the panel (Apple's paging hint and rubber band took the tiles out of it)", kDMCC18PartPull },
    { kDMCC18Header, "compactModeFrameForSensorView", kDMCC18RectT "16@0:8", (void *)DMCC18SensorFrame, (void **)&o_DMCC18SensorFrame, "Apple's sensor attribution in the panel's top row", kDMCC18PartSensor },
    { kDMCC18Header, "hitTest:withEvent:", "@40@0:8{CGPoint=dd}16@32", (void *)DMCC18HeaderHit, (void **)&o_DMCC18HeaderHit, "the header takes only its sensor control's touches in the panel's row", kDMCC18PartSensor },
    { "SBIconModelPropertyListFileStore", "initWithIconStateURL:desiredIconStateURL:", "@32@0:8@16@24", (void *)DMCC18StoreInit, (void **)&o_DMCC18StoreInit, "the Mac panel's own layout of tiles (Apple's file untouched)", kDMCC18PartTiles },
};
// The calls and reads (instance methods; "ivar": any object type, checked by class when read).
typedef struct { const char *cls, *sel, *enc; BOOL ivar; const char *what; BOOL meta; int part; } DMCC18NeedRow;   // (meta: a class method)
static const DMCC18NeedRow kDMCC18Needs[] = {
    { "SBControlCenterController", "viewController", "@16@0:8", NO, "Apple's Control Center (a style change while running)" },
    { kDMCC18Main, "pagingViewController", "@16@0:8", NO, "Apple's pages" },
    { kDMCC18Main, "overlayBackgroundView", "@16@0:8", NO, "Apple's full-screen backdrop (hidden while the panel shows)" },
    { kDMCC18Main, "overlayHeaderView", "@16@0:8", NO, "Apple's header (hidden while the panel shows)" },
    { kDMCC18Main, "overlayPageControl", "@16@0:8", NO, "Apple's page dots (beside the panel)" },
    { kDMCC18Main, "isEditing", "B16@0:8", NO, "edit mode (a style change while editing)" },
    { kDMCC18Main, "_presentationProvider", NULL, YES, "Apple's layout (laid out again for a style change)" },
    { kDMCC18Provider, "viewProvider", "@16@0:8", NO, "the provider's Control Center" },
    { kDMCC18Paging, "currentIconlistView", "@16@0:8", NO, "the page that shows (the panel's height)" },
    { kDMCC18Paging, "scrollView", "@16@0:8", NO, "the pages' scroll view (the panel stays while they scroll)" },
    { "SBIconView", "icon", "@16@0:8", NO, "the tiles are SpringBoardHome icon views" },
    { kDMCC18Header, "editButton", "@16@0:8", NO, "Apple's + button (in the panel's top row)" },
    { kDMCC18Header, "powerButton", "@16@0:8", NO, "Apple's power button (in the panel's top row)" },
    { "CCUIOverlayTransitionState", "presentationProgress", "d16@0:8", NO, "the presentation's progress" },
    { "CCUIOverlayTransitionState", "isInteractive", "B16@0:8", NO, "a finger pull" },
    { "CCUIOverlayTransitionState", "progress", "d16@0:8", NO, "a pull's progress (at most the full presentation in the panel)", NO, kDMCC18PartPull },
    { "CCUIOverlayTransitionState", "pagingProgress", "d16@0:8", NO, "a pull's paging part past the full presentation (none in the panel)", NO, kDMCC18PartPull },
    { "CCUIOverlayTransitionState", "stateWithType:interactive:progress:pagingProgress:", "@44@0:8Q16B24d28d36", NO, "(Apple's own factory of a transition state: the pull's, made again)", YES, kDMCC18PartPull },
    { kDMCC18Main, "canDismissPresentedContent", "B16@0:8", NO, "Esc: content Apple presents (an expanded module, the sensor list, edit mode: it closes first)", NO, kDMCC18PartEsc },
    { kDMCC18Main, "dismissPresentedContentAnimated:completion:", "v28@0:8B16@?20", NO, "Esc: Apple's own closing of it", NO, kDMCC18PartEsc },
    { "SBControlCenterController", "dismissAnimated:", "v20@0:8B16", NO, "Esc: Control Center closes (Apple's own animated dismissal)", NO, kDMCC18PartEsc },
    { kDMCC18Header, "isDisplayingSensorStatus", "B16@0:8", NO, "Apple's sensor attribution shows (the camera or microphone in use)", NO, kDMCC18PartSensor },
    { kDMCC18Header, "compactSensorAttributionControl", "@16@0:8", NO, "its control (in the panel's top row)", NO, kDMCC18PartSensor },
    { kDMCC18Paging, "iconModel", "@16@0:8", NO, "Apple's model of the tiles (the layout that goes with the style)", NO, kDMCC18PartTiles },
    { "SBHIconModel", "store", "@16@0:8", NO, "the file it reads and saves", NO, kDMCC18PartTiles },
    { "SBHIconModel", "setStore:", "v24@0:8@16", NO, "(the other style's file)", NO, kDMCC18PartTiles },
    { "SBHIconModel", "layout", "v16@0:8", NO, "(read again from it, as Apple's reset to the default layout)", NO, kDMCC18PartTiles },
    { "SBHIconModel", "saveIconStateIfNeeded", "B16@0:8", NO, "(the file it leaves saved)", NO, kDMCC18PartTiles },
    { "SBHIconModel", "isIconStateDirty", "B16@0:8", NO, "(... and clean)", NO, kDMCC18PartTiles },
    { "SBHIconModel", "rootFolder", "@16@0:8", NO, "(the tiles' root folder)", NO, kDMCC18PartTiles },
    { "SBFolder", "addFolderObserver:", "v24@0:8@16", NO, "(Control Center follows the new root folder)", NO, kDMCC18PartTiles },
    { "SBFolder", "removeFolderObserver:", "v24@0:8@16", NO, "(... off the old one)", NO, kDMCC18PartTiles },
    { "SBRootFolder", "setDelegate:", "v24@0:8@16", NO, "(... its delegate too)", NO, kDMCC18PartTiles },
    { "SBIconModelPropertyListFileStore", "currentIconStateURL", "@16@0:8", NO, "(which file a store has)", NO, kDMCC18PartTiles },
    { "SBIconModelPropertyListFileStore", "desiredIconStateURL", "@16@0:8", NO, "(and its desired state's)", NO, kDMCC18PartTiles },
    { "CALayer", "setHitTestsAsOpaque:", "v20@0:8B16", NO, "the routing layer (a tap outside closes Control Center, never reaches the app)" },
};
static NSString *DMCC18RowProblem(const char *cls, const char *sel, const char *enc, BOOL ivar, BOOL meta) {
    Class c = objc_getClass(cls);
    if (!c) return @"class missing";
    if (ivar) {
        Ivar iv = class_getInstanceVariable(c, sel);
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!t) return @"missing";
        return t[0] == '@' ? nil : [NSString stringWithFormat:@"is %s, not an object", t];
    }
    Method m = meta ? class_getClassMethod(c, sel_registerName(sel)) : class_getInstanceMethod(c, sel_registerName(sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t) return @"missing";
    return strcmp(t, enc) ? [NSString stringWithFormat:@"is %s, we use %s", t, enc] : nil;
}
// The whole table: the rows that fail (nothing is hooked then). debug /tmp/msb-cc18-simulate-missing: one row pretends to be missing (the
// all-or-nothing path, the Style page's greyed row).
static NSArray<NSString *> *DMCC18CheckAPI(NSUInteger *checked) {
    NSMutableArray *bad = [NSMutableArray array];
    NSUInteger n = 0;
    BOOL sensor = YES, tiles = YES, pull = YES, esc = YES;
    for (size_t i = 0; i < sizeof(kDMCC18Hooks) / sizeof(kDMCC18Hooks[0]); i++) {
        n++;
        NSString *p = DMCC18RowProblem(kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel, kDMCC18Hooks[i].enc, NO, NO);
        if (!p) continue;
        NSString *line = [NSString stringWithFormat:@"-[%s %s] %@ (%s)", kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel, p, kDMCC18Hooks[i].what];
        if (kDMCC18Hooks[i].part == kDMCC18PartSensor) { sensor = NO; [gCC18CheckOptional addObject:line]; }
        else if (kDMCC18Hooks[i].part == kDMCC18PartTiles) { tiles = NO; [gCC18CheckOptional addObject:line]; }
        else if (kDMCC18Hooks[i].part == kDMCC18PartPull) { pull = NO; [gCC18CheckOptional addObject:line]; }
        else if (kDMCC18Hooks[i].part == kDMCC18PartEsc) { esc = NO; [gCC18CheckOptional addObject:line]; }
        else [bad addObject:line];
    }
    for (size_t i = 0; i < sizeof(kDMCC18Needs) / sizeof(kDMCC18Needs[0]); i++) {
        const DMCC18NeedRow *r = &kDMCC18Needs[i];
        n++;
        NSString *p = DMCC18RowProblem(r->cls, r->sel, r->enc, r->ivar, r->meta);
        if (!p) continue;
        NSString *line = [NSString stringWithFormat:@"%@ %@ (%s)", r->ivar ? [NSString stringWithFormat:@"%s.%s", r->cls, r->sel] : [NSString stringWithFormat:@"%c[%s %s]", r->meta ? '+' : '-', r->cls, r->sel], p, r->what];
        if (r->part == kDMCC18PartSensor) { sensor = NO; [gCC18CheckOptional addObject:line]; }
        else if (r->part == kDMCC18PartTiles) { tiles = NO; [gCC18CheckOptional addObject:line]; }
        else if (r->part == kDMCC18PartPull) { pull = NO; [gCC18CheckOptional addObject:line]; }
        else if (r->part == kDMCC18PartEsc) { esc = NO; [gCC18CheckOptional addObject:line]; }
        else [bad addObject:line];
    }
    gCC18HaveSensor = sensor; gCC18HaveTiles = tiles; gCC18HavePull = pull; gCC18HaveEsc = esc;
#if DEBUG
    if (DMTestFlag("/tmp/msb-cc18-simulate-missing")) [bad addObject:@"-[CCUIOverlayStatusBarPresentationProvider layoutViews] missing (SIMULATED, debug)"];
    if (DMTestFlag("/tmp/msb-cc18-simulate-nopull")) { gCC18HavePull = NO; [gCC18CheckOptional addObject:@"-[CCUIOverlayStatusBarPresentationProvider transitionStateForType:interactive:translation:] missing (SIMULATED, debug)"]; }
    if (DMTestFlag("/tmp/msb-cc18-simulate-noesc")) { gCC18HaveEsc = NO; [gCC18CheckOptional addObject:@"-[CCUIMainViewController canDismissPresentedContent] missing (SIMULATED, debug)"]; }
#endif
    if (checked) *checked = n;
    return bad;
}
// The hooks, all or nothing, tried once (a second try would hook again the rows that went in: their originals would be our own functions). One
// that did not take its hook: the shape stays off this run (the rows that went in only pass through) and the verdict says so. Main thread: at
// the start, or when Mac is chosen while running.
static BOOL DMCC18HookLeftOut(int part) {   // (Esc's part has no hook: its calls ask gCC18HaveEsc)
    return (part == kDMCC18PartSensor && !gCC18HaveSensor) || (part == kDMCC18PartTiles && !gCC18HaveTiles) || (part == kDMCC18PartPull && !gCC18HavePull);
}
static BOOL DMCC18InstallHooks(void) {
    static BOOL tried = NO;
    if (gCC18Hooked) return YES;
    if (!gCC18Supported || tried) return NO;
    tried = YES;
    int count = 0;
    for (size_t i = 0; i < sizeof(kDMCC18Hooks) / sizeof(kDMCC18Hooks[0]); i++) {
        if (DMCC18HookLeftOut(kDMCC18Hooks[i].part)) continue;
        MSHookMessageEx(objc_getClass(kDMCC18Hooks[i].cls), sel_registerName(kDMCC18Hooks[i].sel), (IMP)kDMCC18Hooks[i].fn, (IMP *)kDMCC18Hooks[i].orig);
        count++;
    }
    for (size_t i = 0; i < sizeof(kDMCC18Hooks) / sizeof(kDMCC18Hooks[0]); i++) {
        if (*kDMCC18Hooks[i].orig || DMCC18HookLeftOut(kDMCC18Hooks[i].part)) continue;
        DMLog([NSString stringWithFormat:@"[cc18] the hook on -[%s %s] did not go in: the Mac shape stays off", kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel]);
        gCC18Supported = NO;
        DMCCPPublishVerdict(NO, [NSString stringWithFormat:@"%@: a system method our Control Center uses did not take its hook", DMCCPOSLabel()],
                            @[[NSString stringWithFormat:@"-[%s %s] did not take our hook (%s)", kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel, kDMCC18Hooks[i].what]], gCC18CheckOptional);
        return NO;
    }
    gCC18Hooked = YES;
    DMLog([NSString stringWithFormat:@"[cc18] hooks in (%d; Apple's sensor attribution in the panel %d, the Mac layout %d, the pull's end %d, Esc %d)", count, gCC18HaveSensor, gCC18HaveTiles, gCC18HavePull, gCC18HaveEsc]);
    return YES;
}

// ---- small readers -------------------------------------------------------------------------------------------------------------------------
// The main screen's Control Center: a CCUIMainViewController whose view is on the iPad's own screen (or not in a window yet). Learned from Apple's
// own calls into our hooks (never by asking the scene's controller there: Apple calls them inside the controller's own build, P4's i11 trap).
static UIViewController *DMCC18MainIfOurs(id vc) {
    static Class main; if (!main) main = objc_getClass(kDMCC18Main);
    if (!vc || ![vc isKindOfClass:main]) return nil;
    UIViewController *m = vc;
    UIWindow *w = m.viewIfLoaded.window;
    if (w && w.screen != [UIScreen mainScreen]) return nil;
    if (gCC18Main != m) gCC18Main = m;
    return m;
}
// ... or, outside Apple's calls (a style change while running, SpringBoard's first seconds too), the main scene's controller's as SpringBoard made it, nil before. Asking makes
// nothing: the scene, its delegate, its context and -viewController only read theirs (18.5). As CCPanel.h's DMCCPFindOverlay (1.8.1 item 16): gCC18On means applied, or to be
// applied as Apple builds it: Apple's -viewDidLoad makes the tiles' store (our hook picks the file then, DMCC18StoreInit), so a loaded view is the live steps, any other Apple's build.
static UIViewController *DMCC18FindMain(void) {
    if (gCC18Main) return gCC18Main;
    return DMCC18MainIfOurs(DMCCGet(DMControlCenterController(), @"viewController"));
}
static UIView *DMCC18ViewOf(id owner, NSString *getter) { id v = DMCCGet(owner, getter); return [v isKindOfClass:[UIView class]] ? v : nil; }
static double DMCC18Progress(id state) { return state && DMCCTypes(state, @"presentationProgress", "d16@0:8") ? ((double (*)(id, SEL))objc_msgSend)(state, NSSelectorFromString(@"presentationProgress")) : 1.0; }
static BOOL DMCC18Interactive(id state) { return state && DMCCTypes(state, @"isInteractive", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(state, NSSelectorFromString(@"isInteractive")); }
// The bar the panel hangs under: our menu bar (the Lock Screen's too: its locked look is drawn there).
static double DMCC18PanelTopNow(void) { return MSBDCC18PanelTop(DMMenuBarHeight()); }
// A right-to-left language (the bar is mirrored then: the panel at the left). Debug: /tmp/msb-cc18-rtl mirrors our side of it in any language
// (the panel's place, its top row, the dots), to see it on a device without changing its language; Apple's own content stays as it is then.
static BOOL DMCC18RTL(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-cc18-rtl")) return YES;
#endif
    return DMCCPRTL();
}
// The page that shows: its icon views (SpringBoardHome's), and the height they take from its first row in the page's own space (the same while
// the pages scroll; their model frames: the presentation's per-module transforms are not in them).
static double DMCC18RowsHeight(UIViewController *m) {
    UIView *list = DMCC18ViewOf(DMCCGet(m, @"pagingViewController"), @"currentIconlistView");
    static Class iconView; if (!iconView) iconView = objc_getClass("SBIconView");
    double top = INFINITY, bottom = -INFINITY;
    for (UIView *v in list.subviews) {
        if (!iconView || ![v isKindOfClass:iconView] || v.hidden) continue;
        CGSize b = v.bounds.size;
        top = fmin(top, v.center.y - b.height / 2.0); bottom = fmax(bottom, v.center.y + b.height / 2.0);
    }
    return isfinite(top) && isfinite(bottom) && bottom > top ? bottom - top : 0.0;
}

// ---- our views -----------------------------------------------------------------------------------------------------------------------------
// The routing layer: only the render server's routing (hit-tested as opaque, no fill); UIKit's touches go to Apple's views under it.
@interface DMCC18RouteView : UIView
@end
@implementation DMCC18RouteView
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e { return nil; }
@end
// The top row: Apple's buttons take their touches; the row itself none (a touch on it is the panel's: Apple's dismissal tap is not asked for it,
// as the material under the tiles takes none either -- the routing layer under the panel sends it to Apple's views, which do nothing there).
@interface DMCC18RowView : UIView
@end
@implementation DMCC18RowView
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e { UIView *hit = [super hitTest:p withEvent:e]; return hit == self ? nil : hit; }
@end
static void DMCC18MakeViews(void) {
    if (gCC18Material) return;
    gCC18Route = [DMCC18RouteView new];
    gCC18Route.backgroundColor = [UIColor clearColor];
    gCC18Route.isAccessibilityElement = NO; gCC18Route.accessibilityElementsHidden = YES;
    SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
    if ([gCC18Route.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(gCC18Route.layer, opaque, YES);
    gCC18Material = [UIView new];   // (the shadow; the blur inside it clips to its corners)
    gCC18Material.userInteractionEnabled = NO; gCC18Material.accessibilityElementsHidden = YES;
    gCC18Material.layer.shadowColor = [[UIColor blackColor] CGColor];
    gCC18Material.layer.shadowOpacity = 0.25; gCC18Material.layer.shadowRadius = 18.0; gCC18Material.layer.shadowOffset = CGSizeMake(0, 8);
    gCC18Blur = DMMakeBlur(22.0);   // (our menus' material, rounded as the 15-17 panel)
    // Dark in both appearances: Apple's 18 tiles, its + and power buttons and page dots are white on its own darkening material in Light Mode
    // too (stock does not recolour them); on our light material the buttons' white glyphs all but vanished (A12Z, Light Mode).
    gCC18Blur.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    gCC18Blur.userInteractionEnabled = NO;
    gCC18Blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [gCC18Material addSubview:gCC18Blur];
    gCC18Row = [DMCC18RowView new];
    gCC18Row.backgroundColor = [UIColor clearColor];
    // Apple's page dots are white on its darkening backdrop; beside the panel, over a light window, they all but vanished (A12Z, Light Mode): a
    // capsule of the panel's material, dark as it, behind them (MSBDCC18DotsPillFrame).
    gCC18DotsPill = DMMakeBlur(kMSBDCC18DotsMaxW / 2.0);
    gCC18DotsPill.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    gCC18DotsPill.userInteractionEnabled = NO; gCC18DotsPill.accessibilityElementsHidden = YES;
}
static void DMCC18SetMaterialFrame(CGRect f) {
    if (CGRectEqualToRect(gCC18Material.frame, f)) return;
    gCC18Material.frame = f;
    gCC18Blur.frame = gCC18Material.bounds;
    gCC18Material.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:gCC18Material.bounds cornerRadius:22.0].CGPath;
}
// Apple's + and power buttons into our row (they keep their targets: the header's own actions run, as on stock), and back. A button laid out by
// Auto Layout is left where it is (its constraints would go with the move): the row then shows without it, and the log says so.
static BOOL DMCC18Movable(UIView *b, UIView *home) {
    if (!b || !b.translatesAutoresizingMaskIntoConstraints) return NO;
    for (NSLayoutConstraint *c in home.constraints) if (c.firstItem == b || c.secondItem == b) return NO;
    return YES;
}
static void DMCC18ButtonsIn(UIView *header) {
    UIView *edit = DMCC18ViewOf(header, @"editButton"), *power = DMCC18ViewOf(header, @"powerButton");
    for (UIView *b in @[edit ?: (id)[NSNull null], power ?: (id)[NSNull null]]) {
        if (![b isKindOfClass:[UIView class]] || b.superview == gCC18Row) continue;
        if (b.superview != header || !DMCC18Movable(b, header)) {
            static BOOL told = NO;
            if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[cc18] %@ not moved into the panel's row (%@)", NSStringFromClass([b class]), b.superview != header ? @"not in Apple's header" : @"laid out by constraints"]); }
            continue;
        }
        NSUInteger at = [header.subviews indexOfObjectIdenticalTo:b];
        if (b == edit) { gCC18Edit = b; gCC18EditAt = at; } else { gCC18Power = b; gCC18PowerAt = at; }
        gCC18ButtonsHome = header;
        [gCC18Row addSubview:b];
    }
}
static void DMCC18ButtonsBack(void) {   // (in the reverse order of their moves: each place was read with the one moved before it already out)
    UIView *home = gCC18ButtonsHome;
    for (int k = 1; k >= 0; k--) {
        UIView *b = k == 0 ? gCC18Edit : gCC18Power;
        NSUInteger at = k == 0 ? gCC18EditAt : gCC18PowerAt;
        if (!b || b.superview != gCC18Row) continue;
        if (home) { if (at != NSNotFound && at <= home.subviews.count) [home insertSubview:b atIndex:at]; else [home addSubview:b]; }
        else [b removeFromSuperview];
    }
    gCC18Edit = nil; gCC18Power = nil; gCC18EditAt = gCC18PowerAt = NSNotFound;
    [home setNeedsLayout];
}
static void DMCC18PlaceButtons(void) {
    CGRect panel = gCC18Material.frame;
    if (!gCC18Row.superview || CGRectIsEmpty(panel)) return;
    CGRect row = CGRectMake(panel.origin.x, panel.origin.y, panel.size.width, kMSBDCCPad + kMSBDCC18TopRow);
    if (!CGRectEqualToRect(gCC18Row.frame, row)) gCC18Row.frame = row;
    CGRect inRow = CGRectMake(0, 0, panel.size.width, panel.size.height);
    for (UIView *b in @[gCC18Edit ?: (id)[NSNull null], gCC18Power ?: (id)[NSNull null]]) {
        if (![b isKindOfClass:[UIView class]] || b.superview != gCC18Row) continue;
        CGSize s = b.bounds.size;
        CGRect e, p;
        MSBDCC18TopRowFrames(inRow, s.width, s.height, DMCC18RTL(), &e, &p);
        CGRect f = b == gCC18Edit ? e : p;
        CGPoint c = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
        if (!CGPointEqualToPoint(b.center, c)) b.center = c;   // (the center: Apple's presentation may give the buttons a transform of its own)
    }
}
// Apple's page dots beside the panel (they stay Apple's: its own taps and its own look), our material's capsule behind them (in the main view, as the
// panel: it shows only while they do -- Apple shows none for a single page).
static void DMCC18PlaceDotsPill(UIView *dots, CGPoint c, double w, double h) {
    if (!gCC18DotsPill.superview) return;
    BOOL show = dots.window && !dots.hidden;
    if (gCC18DotsPill.hidden == show) gCC18DotsPill.hidden = !show;
    CGRect f = MSBDCC18DotsPillFrame(c, w, h);
    if (!CGRectIsEmpty(f) && !CGRectEqualToRect(gCC18DotsPill.frame, f)) gCC18DotsPill.frame = f;
}
static void DMCC18PlaceDots(UIViewController *m) {
    UIView *dots = DMCC18ViewOf(m, @"overlayPageControl");
    if (!dots.superview || CGRectIsEmpty(gCC18Material.frame)) { if (gCC18DotsPill && !gCC18DotsPill.hidden) gCC18DotsPill.hidden = YES; return; }
    if (dots != gCC18Dots) { gCC18Dots = dots; gCC18DotsMoved = NO; }   // (another control of Apple's: placed for the first time)
    CGRect b = dots.bounds;
    double w = MSBDCC18DotsWidth(b.size.width);
    CGPoint c = MSBDCC18DotsCenter(gCC18Material.frame, gCC18Grid, w, b.size.height, m.view.bounds.size.width, gCC18GridRTL);
    DMCC18PlaceDotsPill(dots, c, w, b.size.height);
    c = [m.view convertPoint:c toView:dots.superview];
    if (fabs(dots.center.x - c.x) <= 0.25 && fabs(dots.center.y - c.y) <= 0.25 && fabs(b.size.width - w) <= 0.25) return;
    if (!gCC18DotsMoved) { gCC18DotsApple = dots.center; gCC18DotsAppleBounds = b; }   // (Apple's place: where they are now; its later ones its setters' hooks keep)
    gCC18PlacingDots = YES;
    if (fabs(b.size.width - w) > 0.25) dots.bounds = CGRectMake(b.origin.x, b.origin.y, w, b.size.height);
    dots.center = c; gCC18DotsOurs = c; gCC18DotsMoved = YES;
    gCC18PlacingDots = NO;
}
static void DMCC18DotsBack(UIViewController *m) {   // (iPadOS's look or edit mode: where Apple had them, unless Apple has placed them again since)
    UIView *dots = DMCC18ViewOf(m, @"overlayPageControl");
    gCC18PlacingDots = YES;
    if (gCC18DotsMoved && dots && CGPointEqualToPoint(dots.center, gCC18DotsOurs)) { dots.bounds = gCC18DotsAppleBounds; dots.center = gCC18DotsApple; }
    gCC18PlacingDots = NO;
    gCC18DotsMoved = NO;
}
// The panel is the shape in force (DMCC18Views's rule): Mac, not editing, Apple's grid answered into its place.
static BOOL DMCC18PanelInForce(void) { return gCC18On && !gCC18Editing && !CGRectIsEmpty(gCC18Grid); }
// Apple's header in the panel: hidden (its status bar copy and labels: our bar shows; its + and power are in our row) -- unless it shows Apple's
// sensor attribution (the camera or microphone in use): then the header shows with nothing of its own but that control, which sits in our top
// row (DMCC18SensorFrame); its other views are hidden and remembered (shown again with Apple's look). Apple's list of the apps opens from the
// control in a full-screen view of its own over the panel, not in the header (18.5).
static BOOL DMCC18SensorShows(UIView *header) {
    return gCC18HaveSensor && header && DMCCTypes(header, @"isDisplayingSensorStatus", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(header, NSSelectorFromString(@"isDisplayingSensorStatus"));
}
static void DMCC18HeaderLook(UIView *header) {
    if (!header) return;
    if (!DMCC18SensorShows(header)) {
        if (!header.hidden) { header.hidden = YES; gCC18HidHeader = YES; }
        return;
    }
    UIView *control = DMCC18ViewOf(header, @"compactSensorAttributionControl");
    if (!gCC18HidHeaderParts) gCC18HidHeaderParts = [NSHashTable weakObjectsHashTable];
    for (UIView *v in header.subviews) if (v != control && !v.hidden) { v.hidden = YES; [gCC18HidHeaderParts addObject:v]; }
    if (header.hidden && gCC18HidHeader) { header.hidden = NO; gCC18HidHeader = NO; }   // (only a header the shape hid: one Apple hid stays so)
}
static void DMCC18HeaderPartsBack(UIView *header) {
    BOOL any = gCC18HidHeaderParts.count > 0;
    for (UIView *v in gCC18HidHeaderParts.allObjects) if (v.hidden) v.hidden = NO;
    [gCC18HidHeaderParts removeAllObjects];
    if (any) [header setNeedsLayout];   // (its control back at Apple's place: our answer stands only while the panel does)
}
// The sensor control's place in our row, in the header's space: centred between Apple's + and power (as they sit in the row, DMCC18PlaceButtons),
// on their middle, at Apple's size or narrower (CCLayout.h MSBDCC18SensorFrame). Empty: no row, or no room.
static CGRect DMCC18SensorRect(UIView *header, CGSize apple) {
    if (!gCC18Row.superview || !header || !gCC18Edit || !gCC18Power) return CGRectZero;
    CGRect panel = gCC18Material.frame, e, pw;
    CGRect inRow = CGRectMake(0, 0, panel.size.width, panel.size.height);
    MSBDCC18TopRowFrames(inRow, gCC18Edit.bounds.size.width, gCC18Edit.bounds.size.height, DMCC18RTL(), &e, &pw);
    CGRect band = CGRectMake(0, kMSBDCCPad, panel.size.width, kMSBDCC18TopRow);
    CGRect f = MSBDCC18SensorFrame(band, e, pw, apple.width, apple.height);
    return CGRectIsEmpty(f) ? CGRectZero : [gCC18Row convertRect:f toView:header];
}
// After Apple's layout of its header: the control at our place (Apple's layout may place it without asking for its frame; its centre and size --
// Apple's presentation may give it a transform of its own, as the buttons).
static void DMCC18PlaceSensor(UIView *header) {
    UIView *control = DMCC18ViewOf(header, @"compactSensorAttributionControl");
    if (!control || control.superview != header || !DMCC18SensorShows(header)) return;
    CGRect f = DMCC18SensorRect(header, control.bounds.size);
    if (CGRectIsEmpty(f)) return;
    CGPoint c = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
    if (fabs(control.bounds.size.width - f.size.width) > 0.25) control.bounds = CGRectMake(control.bounds.origin.x, control.bounds.origin.y, f.size.width, control.bounds.size.height);
    if (fabs(control.center.x - c.x) > 0.25 || fabs(control.center.y - c.y) > 0.25) control.center = c;
}
// The panel's views as the style, edit mode and an expansion want them -- after Apple's every layout, and when one of them changes.
static void DMCC18Views(NSString *why) {
    UIViewController *m = gCC18Main;
    if (!m.isViewLoaded) return;
    UIView *back = DMCC18ViewOf(m, @"overlayBackgroundView"), *header = DMCC18ViewOf(m, @"overlayHeaderView");
    BOOL mac = gCC18On && !gCC18Editing && !CGRectIsEmpty(gCC18Grid);
    if (!mac) {
        if (gCCPDetail) DMCCPanelCloseDetail(NO);   // (the grid has no place in the panel any more, or edit mode came: never a page left floating with the material gone, CC18Tiles.h)
        BOOL had = gCC18Material.superview || gCC18Route.superview || gCC18Row.superview || gCC18HidBack || gCC18HidHeader || gCC18HidHeaderParts.count;
        if (gCC18Edit || gCC18Power) DMCC18ButtonsBack();
        [gCC18Material removeFromSuperview]; [gCC18Route removeFromSuperview]; [gCC18Row removeFromSuperview]; [gCC18DotsPill removeFromSuperview];
        if (gCC18HidBack) { back.hidden = NO; gCC18HidBack = NO; }
        if (gCC18HidHeader) { header.hidden = NO; gCC18HidHeader = NO; }
        DMCC18HeaderPartsBack(header);
        DMCC18DotsBack(m);
        if (had) DMLog([NSString stringWithFormat:@"[cc18] Apple's look (%@)", why]);
        return;
    }
    DMCC18MakeViews();
    UIView *v = m.view;
    if (gCC18Route.superview != v) [v insertSubview:gCC18Route atIndex:0];
    if (!CGRectEqualToRect(gCC18Route.frame, v.bounds)) gCC18Route.frame = v.bounds;
    if (gCC18Material.superview != v) {
        if (back.superview == v) [v insertSubview:gCC18Material aboveSubview:back]; else [v insertSubview:gCC18Material aboveSubview:gCC18Route];
        gCC18Material.alpha = gCC18Expanded ? 0.0 : (gCC18Shown ? 1.0 : 0.0);   // (closed: Apple's presentation brings it in, DMCC18Update)
    }
    if (gCC18DotsPill.superview != v) { [v insertSubview:gCC18DotsPill aboveSubview:gCC18Material]; gCC18DotsPill.alpha = gCC18Material.alpha; }   // (under Apple's dots: they are in its pages' view, above)
    if (gCC18Row.superview != v) {
        if (header.superview == v) [v insertSubview:gCC18Row aboveSubview:header]; else [v addSubview:gCC18Row];
        gCC18Row.alpha = gCC18Material.alpha;
    }
    UIScrollView *sv = [DMCCGet(DMCCGet(m, @"pagingViewController"), @"scrollView") isKindOfClass:[UIScrollView class]] ? DMCCGet(DMCCGet(m, @"pagingViewController"), @"scrollView") : nil;
    BOOL scrolling = sv && (sv.isDragging || sv.isDecelerating);
    if (gCCPDetail) DMCC18PageFollowsPanel();   // (one of our pages keeps its own height, wherever the grid is now: CC18Tiles.h)
    else if (!scrolling || CGRectIsEmpty(gCC18Material.frame)) DMCC18SetMaterialFrame(MSBDCC18PanelFrame(gCC18Grid, gCC18PanelTop, DMCC18RowsHeight(m)));   // (scrolling: the panel stays, DMCC18DidScroll)
    if (header) DMCC18ButtonsIn(header);
    DMCC18PlaceButtons();
    DMCC18PlaceDots(m);

    if (back && !back.hidden && !gCC18Expanded) { back.hidden = YES; gCC18HidBack = YES; }
    DMCC18HeaderLook(header);
    if (header) DMCC18PlaceSensor(header);
}
// Apple's own layout again (its insets asked again: ours or Apple's), then our views -- a style change, a lock state or bar height the last
// answer was not worked out for, edit mode's end.
static void DMCC18Relayout(NSString *why) {
    UIViewController *m = gCC18Main;
    if (!m.isViewLoaded) return;
    if (!gCC18On || gCC18Editing) gCC18Grid = CGRectZero;   // (Apple's insets now: none of ours stands)
    [m.view setNeedsLayout]; [m.view layoutIfNeeded];
    id prov = DMCCIvarOf(m, "_presentationProvider", "@\"<CCUIOverlayPresentationProvider>\"");
    if (DMCCTypes(prov, @"layoutViews", "v16@0:8")) ((void (*)(id, SEL))objc_msgSend)(prov, NSSelectorFromString(@"layoutViews"));
    DMCC18Views(why);
    DMLog([NSString stringWithFormat:@"[cc18] laid out again (%@): Mac %d, grid %@, panel %@", why, gCC18On && !gCC18Editing, NSStringFromCGRect(gCC18Grid), gCC18Material.superview ? NSStringFromCGRect(gCC18Material.frame) : @"-"]);
}

// ---- the hooks -----------------------------------------------------------------------------------------------------------------------------
// Where Apple puts its grid: these insets around the content's size (CCLayout.h). Only for our Control Center, with the Mac shape on and not
// editing; Apple's answer otherwise, and wherever ours would not fit.
// (the panel's trailing margin from the screen's edge: kMSBDCCSideMargin, or beside a Dock at that side the Dock's room and the Today panel's margin. The margin
//  of the last answer is kept: a presentation after the Dock moved or changed lays the grid out again, DMCC18WillPresentHook)
static double gCC18LaidMargin = -1;
static CGSize gCC18LaidSize = {0, 0}; static BOOL gCC18LaidRTL = NO;   // (what that margin was worked out for: the presentation asks again for the same, code review 1.8.2.2, 5)
static double DMCC18MarginFor(CGSize size, BOOL rtl) {
    CGSize scr = [UIScreen mainScreen].bounds.size;
    int side = fabs(size.width - scr.width) < 0.5 && fabs(size.height - scr.height) < 0.5 ? DMDockSideNow(scr) : MSBDDockBottom;
    if (!side) return kMSBDCCSideMargin;
    MSBDPanelSpan span = MSBDDockSideSpanWithin(size.width, side, DMUsableArea(), kMSBDCCSideMargin);
    return fmax(kMSBDCCSideMargin, rtl ? span.lo : size.width - span.hi);
}
static UIEdgeInsets DMCC18Insets(id self, SEL _cmd, CGSize size, CGRect bounds, UIEdgeInsets edge, long long orientation) {
    UIEdgeInsets r = o_DMCC18Insets(self, _cmd, size, bounds, edge, orientation);
    if (!gCC18On || gCC18Editing) return r;
    UIViewController *m = DMCC18MainIfOurs(DMCCGet(self, @"viewProvider"));
    if (!m) return r;
    double top = DMCC18PanelTopNow();
    MSBDCCInsets e = { edge.top, edge.left, edge.bottom, edge.right }, out;
    BOOL rtl = DMCC18RTL();
    // (Settings > Dock > Position: beside a Dock at the panel's side of the screen its edge stays 10 pt inside the desktop, as the Today panel's and 15-17's panel's,
    //  DMCCPFrame -- it covered 13 of a Right Dock's 19 icons, A12Z F3, 1.8.2.2; at the bottom kMSBDCCSideMargin as before)
    double margin = DMCC18MarginFor(bounds.size, rtl);
    if (!MSBDCC18InsetsMargin(size.width, size.height, bounds.size.width, bounds.size.height, e, MSBDCC18TilesTop(top), rtl, margin, &out)) {
        static BOOL told = NO;
        if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[cc18] the panel does not fit: content %@ in %@ (Apple's place)", NSStringFromCGSize(size), NSStringFromCGRect(bounds)]); }
        gCC18Grid = CGRectZero;
        return r;
    }
    CGRect g = MSBDCC18GridRect(size.width, size.height, e, out);
    gCC18Grid = CGRectOffset(g, bounds.origin.x, bounds.origin.y);
    gCC18PanelTop = top + bounds.origin.y; gCC18GridRTL = rtl;
    gCC18LaidBar = DMMenuBarHeight(); gCC18LaidMargin = margin; gCC18LaidSize = bounds.size; gCC18LaidRTL = rtl;
    return UIEdgeInsetsMake(out.top, out.left, out.bottom, out.right);
}
static void DMCC18LayoutViews(id self, SEL _cmd) {
#if DEBUG
    gCC18InLayoutViews++;
#endif
    o_DMCC18LayoutViews(self, _cmd);
#if DEBUG
    gCC18InLayoutViews--;
#endif
    if (!gCC18On && !gCC18Material.superview && !gCC18HidBack && !gCC18HidHeader) return;
    if (!DMCC18MainIfOurs(DMCCGet(self, @"viewProvider"))) return;
    DMCC18Views(@"Apple's layout");
}
static void DMCC18MainLayout(id self, SEL _cmd) {
#if DEBUG
    gCC18InMainLayout++;
#endif
    o_DMCC18MainLayout(self, _cmd);
#if DEBUG
    gCC18InMainLayout--;
#endif
    if (!gCC18On && !gCC18Material.superview) return;
    if (DMCC18MainIfOurs(self)) DMCC18Views(@"the main view's layout");
}
// A presentation step: our material and row fade with Apple's progress, in Apple's own animation for the step (a finger pull follows at once).
// Apple places its page dots again during an interactive pull (at Apple's place by the screen's edge, under the panel's corner: A12Z 18.5, k04):
// beside the panel again after each step.
static void DMCC18Update(id self, SEL _cmd, id state, id completion) {
#if DEBUG
    gCC18InStep++;
#endif
    o_DMCC18Update(self, _cmd, state, completion);
#if DEBUG
    gCC18InStep--;
#endif
    if (!gCC18On || self != gCC18Main || !gCC18Material.superview) return;
    if (!gCC18Editing) DMCC18PlaceDots(gCC18Main);
    if (gCC18Expanded) return;
    double a = fmax(0.0, fmin(1.0, DMCC18Progress(state)));
    void (^go)(void) = ^{ gCC18Material.alpha = a; gCC18Row.alpha = a; gCC18DotsPill.alpha = a; };
    if ([UIView inheritedAnimationDuration] > 0 || DMCC18Interactive(state)) go();
    else [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.3 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:go completion:nil];
}
// Edit mode is Apple's whole look (its place for the grid -- Apple's edit transition lays the grid out again and asks the insets: Apple's while
// editing --, its header, backdrop and dots); the panel comes back with the transition out of it (ours asked again).
static void DMCC18Editing(id self, SEL _cmd, id paging, BOOL editing) {
    BOOL ours = gCC18On && DMCC18MainIfOurs(self);
    if (ours) {
        gCC18Editing = editing;
        DMLog([NSString stringWithFormat:@"[cc18] edit mode %@: %@", editing ? @"on" : @"off", editing ? @"Apple's look" : @"the panel back"]);
        if (editing) DMCC18Views(@"edit mode");
    }
    o_DMCC18Editing(self, _cmd, paging, editing);
    if (ours && !editing) DMCC18Views(@"edit mode over");
}
// One of Apple's modules opens expanded: Apple's own backdrop behind it (a cross-fade) and our material and row away, as stock; back when it closed.
static void DMCC18ExpandedLook(BOOL expanded) {
    UIView *back = DMCC18ViewOf(gCC18Main, @"overlayBackgroundView");
    gCC18Expanded = expanded;
    if (!gCC18On || gCC18Editing || !gCC18Material.superview) return;
    NSTimeInterval d = MSBReduceMotion() ? 0.2 : 0.25;
    if (expanded && gCC18HidBack && back) { gCC18HidBack = NO; [UIView transitionWithView:back duration:d options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ back.hidden = NO; } completion:nil]; }
    if (!expanded && back && !back.hidden) { gCC18HidBack = YES; [UIView transitionWithView:back duration:d options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ back.hidden = YES; } completion:nil]; }
    gCC18Row.userInteractionEnabled = !expanded;
    [UIView animateWithDuration:d delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ gCC18Material.alpha = expanded ? 0.0 : 1.0; gCC18Row.alpha = expanded ? 0.0 : 1.0; gCC18DotsPill.alpha = expanded ? 0.0 : 1.0; } completion:nil];
}
// Control Center closing or opening with an expansion still counted (it ended without Apple's -didClose:): nothing is open then; the panel
// transparent until the presentation brings it in, Apple's backdrop hidden again.
static void DMCC18ExpandedReset(void) {
    UIView *back = DMCC18ViewOf(gCC18Main, @"overlayBackgroundView");
    gCC18Expanded = NO;
    gCC18Row.userInteractionEnabled = YES;
    if (!gCC18On || gCC18Editing || !gCC18Material.superview) return;
    gCC18Material.alpha = 0.0; gCC18Row.alpha = 0.0; gCC18DotsPill.alpha = 0.0;
    if (back && !back.hidden) { back.hidden = YES; gCC18HidBack = YES; }
}
static void DMCC18WillExpand(id self, SEL _cmd, id paging, id vc) {
    o_DMCC18WillExpand(self, _cmd, paging, vc);
    if (gCC18On && self == gCC18Main) DMCC18ExpandedLook(YES);
}
static void DMCC18DidClose(id self, SEL _cmd, id paging, id vc) {
    o_DMCC18DidClose(self, _cmd, paging, vc);
    if (gCC18On && self == gCC18Main) DMCC18ExpandedLook(NO);
}
// The pages scroll (the main controller is their scroll view's delegate): the panel stays where it is; once they rest it takes the page's height
// (Apple names the page that shows after the scroll).
static void DMCC18DidScroll(id self, SEL _cmd, id scrollView) {
    o_DMCC18DidScroll(self, _cmd, scrollView);
    if (!gCC18On || self != gCC18Main || !gCC18Material.superview) return;
    unsigned gen = ++gCC18SettleGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIScrollView *sv = [scrollView isKindOfClass:[UIScrollView class]] ? scrollView : nil;
        if (gen != gCC18SettleGen || !gCC18On || gCC18Editing || gCCPDetail || !gCC18Material.superview || (sv && (sv.isDragging || sv.isDecelerating))) return;
        CGRect f = MSBDCC18PanelFrame(gCC18Grid, gCC18PanelTop, DMCC18RowsHeight(gCC18Main));
        if (CGRectEqualToRect(f, gCC18Material.frame) || CGRectIsEmpty(f)) return;
        [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
            DMCC18SetMaterialFrame(f); DMCC18PlaceButtons(); DMCC18PlaceDots(gCC18Main);
        } completion:nil];
    });
}
// Control Center about to show: the bar's height our answer was worked out for (known only once a bar was read after the start); an expansion
// that ended without Apple's -didClose: (nothing is open at a presentation).
static void DMCC18WillPresentHook(id self, SEL _cmd) {
    o_DMCC18WillPresent(self, _cmd);
    gCC18Shown = YES;
    DMCC18TilesWillPresent();
    if (!gCC18On || !gCC18Main.isViewLoaded) return;
    if (gCC18Expanded) DMCC18ExpandedReset();
    if (fabs(DMMenuBarHeight() - gCC18LaidBar) > 0.25 || CGRectIsEmpty(gCC18Grid)) DMCC18Relayout(@"the bar's height");
    // (a side Dock moved or changed since: the margin asked again for the grid's bounds it was worked out for. Asked for the screen's size, a grid not as big as the
    //  screen -- its margin the bottom's, 8 -- differed every time, and Control Center was laid out again at every opening; code review 1.8.2.2, 5)
    else if (fabs(DMCC18MarginFor(gCC18LaidSize, gCC18LaidRTL) - gCC18LaidMargin) > 0.25) DMCC18Relayout(@"the Dock beside it");
    // (laid out in the other turn of the screen -- portrait, then opened in landscape beside a side Dock --: the margin of the old size says nothing of the side, so
    //  it is laid out again for this one; only for a laid size that is the screen turned, never at every opening; with a side Dock only, code review 1.8.2.2,
    //  second pass 6)
    else if (DMDockSideNow([UIScreen mainScreen].bounds.size) && CGSizeEqualToSize(gCC18LaidSize, CGSizeMake([UIScreen mainScreen].bounds.size.height, [UIScreen mainScreen].bounds.size.width))
             && !CGSizeEqualToSize(gCC18LaidSize, [UIScreen mainScreen].bounds.size)) DMCC18Relayout(@"the screen turned since, the Dock beside it");
    else DMCC18Views(@"about to show");
}
static void DMCC18DidDismissHook(id self, SEL _cmd) {
    o_DMCC18DidDismiss(self, _cmd);
    gCC18Shown = NO;
    if (gCCPDetail) DMCCPanelCloseDetail(NO);   // (one of our pages open as it closed: CC18Tiles.h)
    DMCC18TilesDidDismiss();
    if (gCC18On && gCC18Expanded) DMCC18ExpandedReset();
    if (gCC18Pending) dispatch_async(dispatch_get_main_queue(), ^{ DMCC18ApplyStyle(@"Control Center closed"); });
}
// Apple's header laid out again (it places its buttons then): ours stay in our row, at their places.
static void DMCC18HeaderLayout(id self, SEL _cmd) {
    o_DMCC18HeaderLayout(self, _cmd);
    if (!gCC18On || gCC18Editing || !gCC18Row.superview || self != DMCC18ViewOf(gCC18Main, @"overlayHeaderView")) return;
    DMCC18ButtonsIn(self);
    DMCC18PlaceButtons();
    DMCC18HeaderLook(self);   // (Apple's sensor attribution came or went: the header lays itself out then)
    DMCC18PlaceSensor(self);
}
// Apple's own place for its sensor control (Apple's header lays it out there; the list of the apps opens from it): in the panel, our top row's
// middle (DMCC18SensorRect), at Apple's size or narrower; Apple's elsewhere.
static CGRect DMCC18SensorFrame(id self, SEL _cmd) {
    CGRect r = o_DMCC18SensorFrame(self, _cmd);
    if (!DMCC18PanelInForce() || !gCC18Row.superview || self != DMCC18ViewOf(gCC18Main, @"overlayHeaderView")) return r;
    CGRect f = DMCC18SensorRect(self, r.size);
    return CGRectIsEmpty(f) ? r : f;
}
// The header's touches in the panel: its sensor control's, within our top row (Apple gives it 20 pt more on every side, which here reached into the
// first row of tiles); nothing else of the header's (it shows nothing else: its touches go on to the tiles and the panel below it, as when it is
// hidden). With Apple's sensor indicator, a tap on our menu bar's Control Center icon then closes Control Center (1.8.1 item 12, on 18).
static UIView *DMCC18HeaderHit(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    UIView *r = o_DMCC18HeaderHit(self, _cmd, p, e);
    if (!r || !DMCC18PanelInForce() || !gCC18Row.superview || self != DMCC18ViewOf(gCC18Main, @"overlayHeaderView")) return r;
    UIView *control = DMCC18ViewOf(self, @"compactSensorAttributionControl");
    return MSBDCC18SensorTouch(control && [r isDescendantOfView:control], p, [gCC18Row convertRect:gCC18Row.bounds toView:self]) ? r : nil;
}

// A tap in our panel (on the material between Apple's tiles, the top row's empty part) is not a tap outside Control Center: Apple takes a tap on
// its grid's empty places as one (as 15-17's panel, CCPanel.h DMCCPTapBegin; a Mac's panel stays open too).
static BOOL DMCC18TapBegin(id self, SEL _cmd, id gr) {
    BOOL r = o_DMCC18TapBegin(self, _cmd, gr);
    if (!r || !gCC18On || gCC18Editing || gCC18Expanded || self != gCC18Main || !gCC18Material.superview || ![gr isKindOfClass:[UIGestureRecognizer class]]) return r;
    return [gCC18Material pointInside:[(UIGestureRecognizer *)gr locationInView:gCC18Material] withEvent:nil] ? NO : r;
}

// A hold on Apple's + or power button in our row: the button's own (power: Apple's power-off slider after a hold), never edit mode's long press
// too -- Apple's own check keeps its header out of edit mode's hold; the buttons are not in the header while they are in our row (it went into
// edit mode under the power-off slider, A12Z 18.5; stock: the slider only).
static BOOL DMCC18EditPressBegin(id self, SEL _cmd, id gr) {
    BOOL r = o_DMCC18EditPressBegin(self, _cmd, gr);
    if (!r || !gCC18On || gCC18Editing || self != gCC18Main || !gCC18Row.superview || ![gr isKindOfClass:[UIGestureRecognizer class]]) return r;
    return [gCC18Row pointInside:[(UIGestureRecognizer *)gr locationInView:gCC18Row] withEvent:nil] ? NO : r;
}
// Apple's page dots are placed by its pages' root folder view at its own layout, after the main view's (an interactive pull, edit mode's end, a
// turn): beside our panel again right after it.
static void DMCC18FolderLayout(id self, SEL _cmd) {
#if DEBUG
    gCC18InFolder++;
#endif
    o_DMCC18FolderLayout(self, _cmd);
#if DEBUG
    gCC18InFolder--;
#endif
    if (!gCC18On || gCC18Editing || !gCC18Material.superview || ![(UIView *)self isDescendantOfView:gCC18Main.viewIfLoaded]) return;
    DMCC18PlaceDots(gCC18Main);
}
// ... and from its own handling of a touch on them (touch down and up: a tap on the dots beside the panel put them back at Apple's place by the
// screen's edge, and the page did not change -- A12Z 18.5), and from anywhere else: each of Apple's placements of the dots (their -setCenter:,
// -setBounds:, -setFrame:) is turned into ours as Apple makes it while the panel shows, and kept as Apple's place for its look. Our own writes
// pass (DMCC18PlaceDots, DMCC18DotsBack); every other page control is left alone.
static void DMCC18DotsPlacedByApple(NSString *what) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-cc18-dotstrace")) DMLog([NSString stringWithFormat:@"[cc18] dots %@ (%.1f, %.1f): in a step %d, Apple's layout %d, the main layout %d, the folder's %d, editing %d", what, gCC18DotsApple.x, gCC18DotsApple.y, gCC18InStep, gCC18InLayoutViews, gCC18InMainLayout, gCC18InFolder, gCC18Editing]);
#endif
    if (!gCC18Editing && gCC18Material.superview) DMCC18PlaceDots(gCC18Main);
}
static void DMCC18DotsSetCenter(id self, SEL _cmd, CGPoint c) {
    o_DMCC18DotsSetCenter(self, _cmd, c);
    if (gCC18PlacingDots || !gCC18On || self != gCC18Dots) return;
    gCC18DotsApple = c;
    DMCC18DotsPlacedByApple(@"setCenter:");
}
static void DMCC18DotsSetBounds(id self, SEL _cmd, CGRect b) {
    o_DMCC18DotsSetBounds(self, _cmd, b);
    if (gCC18PlacingDots || !gCC18On || self != gCC18Dots) return;
    gCC18DotsAppleBounds = b;
    DMCC18DotsPlacedByApple(@"setBounds:");
}
static void DMCC18DotsSetFrame(id self, SEL _cmd, CGRect f) {
    o_DMCC18DotsSetFrame(self, _cmd, f);
    if (gCC18PlacingDots || !gCC18On || self != gCC18Dots) return;
    gCC18DotsApple = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f)); gCC18DotsAppleBounds = CGRectMake(0, 0, f.size.width, f.size.height);
    DMCC18DotsPlacedByApple(@"setFrame:");
}
// A pull that goes past the full presentation goes on into Apple's paging when its finger is in the page dots' area (read on 18.5: the finger's
// place hit-tests Apple's page control, -canBeginPagingAtLocation:inView:; then Apple hands the pull's touches to the control, which scrubs the
// pages). Not in the panel: it opens on its page wherever the pull starts. Beside the panel the dots' area lay under our status icons (x 1004 to
// 1032 on the A12Z: our Wi-Fi icon), so only a pull starting there went on into the pages -- and left the dots at Apple's place by the screen's
// edge, its touch handling's (1.8.0 regression F1); one from the battery or the top right corner never did.
static void DMCC18Continue(id self, SEL _cmd, CGPoint location) {
    if (DMCC18PanelInForce() && self == gCC18Main) return;
    o_DMCC18Continue(self, _cmd, location);
}
// ... and the area Apple makes for that while a pull lasts: its page control enlarged over the rows from the screen's leading edge
// (-setShouldExtendAreaForPagingContinuation:, 2712 x 510.5 pt on the A12Z), which our placement took for the dots' own frame (their capsule
// 510.5 pt tall beside the panel through every pull). None in the panel: the dots keep their own frame.
static void DMCC18ExtendArea(id self, SEL _cmd, BOOL extend) {
    if (extend && DMCC18PanelInForce() && [(UIView *)self isDescendantOfView:gCC18Main.viewIfLoaded]) extend = NO;
    o_DMCC18ExtendArea(self, _cmd, extend);
}
// ... and nothing past the full presentation in the panel: Apple's provider makes a transition state for each step of a finger pull, and past
// the full presentation gives it a paging part (-pagingProgress, 0 to 1: how far the finger has gone on towards the page dots; read on 18.5), by
// which Apple shrinks its pages as a paging hint (-_addPageContentTransformAnimationsToBatch:transitionState:: their scale to 0.8 and alpha to
// 0.7, about the screen's middle), and its progress goes on past 1, by which Apple's module views rubber-band down (-_transformForTransitionState:
// rubberBandingHeight:, less as the paging part grows). In the panel the grid sits at the right under our bar: its tiles slid left and down out
// of the panel while the finger kept pulling and came back when it lifted (cc18dots' finding; without the paging part the rubber band alone took
// them out of the panel's bottom). A presentation step's state is made again there by Apple's own factory with the step's type and finger, its
// progress at most 1 and no paging part, as the 15-17 panel's motion stops at the full presentation (Apple's continuation into its paging then
// ends at its own first test as well). Dismissal steps and iPadOS's own Control Center keep Apple's.
#define kDMCC18PresentType 1ULL   // (Apple's transition type of a presentation: its provider gives only those states a paging part, 18.5)
static id DMCC18PullState(id self, SEL _cmd, unsigned long long type, BOOL interactive, CGPoint translation) {
    id s = o_DMCC18PullState(self, _cmd, type, interactive, translation);
    if (!s || !DMCC18PanelInForce() || !DMCC18MainIfOurs(DMCCGet(self, @"viewProvider"))) return s;
    double progress = ((double (*)(id, SEL))objc_msgSend)(s, NSSelectorFromString(@"progress")), paging = ((double (*)(id, SEL))objc_msgSend)(s, NSSelectorFromString(@"pagingProgress"));
    if (!MSBDCC18PullState(1, type == kDMCC18PresentType, &progress, &paging)) return s;
    id plain = ((id (*)(id, SEL, unsigned long long, BOOL, double, double))objc_msgSend)(objc_getClass("CCUIOverlayTransitionState"),
        NSSelectorFromString(@"stateWithType:interactive:progress:pagingProgress:"), type, interactive, progress, paging);
    return plain ?: s;
}

// Esc on a hardware keyboard while the panel shows (StatusBar.x's -[SpringBoard pressesBegan:withEvent:] hook, DMOverlayPressesBegan, after the
// 15-17 panel's DMCCPanelEscape): Control Center's window has no first responder on 18, so Esc reaches SpringBoard as on 15-17 and went nowhere
// (A12Z 18.5). One level back, as the 15-17 panel's page goes back first: what Apple counts as content it presents -- a module open expanded (a
// UIKit presentation of its container on 18), the sensor list, edit mode, its gallery: -canDismissPresentedContent, read on 18.5 -- closes by
// Apple's own -dismissPresentedContentAnimated:completion:, else Control Center closes (Apple's own animated dismissal, the 15-17 panel's).
// Anything else presented over Control Center keeps the key. Esc alone; YES when taken.
static BOOL DMCC18PanelEscape(NSSet<UIPress *> *presses) {
    UIViewController *m = gCC18Main;
    if (!gCC18On || !gCC18Shown || !m.viewIfLoaded.window || !DMControlCenterActive()) return NO;
    for (UIPress *p in presses) {
        if (p.key.keyCode != UIKeyboardHIDUsageKeyboardEscape || (p.key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate | UIKeyModifierShift))) continue;
        if (DMCC18PagePanelEscape()) { DM_FEATURE_MARK("esc-closes-cc-18"); DMLog(@"[cc18] Esc: the page goes back"); return YES; }   // (one of our pages, CC18Tiles.h)
        if (!gCC18HaveEsc) return NO;   // (its rows not as read, another 18.x: Apple's handling of the key, as before 1.8.1; an optional part of the table)
        BOOL content = DMCCTypes(m, @"canDismissPresentedContent", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"canDismissPresentedContent"));
        int step = MSBDCC18EscStep(content, m.presentedViewController != nil);
        if (step == kMSBDCC18EscNone) return NO;
        DM_FEATURE_MARK("esc-closes-cc-18");
        DMLog([NSString stringWithFormat:@"[cc18] Esc: %@", step == kMSBDCC18EscClosePresented ? @"one level back (Apple's presented content closes)" : @"Control Center closes"]);
        if (step == kMSBDCC18EscClosePresented && DMCCTypes(m, @"dismissPresentedContentAnimated:completion:", "v28@0:8B16@?20"))
            ((void (*)(id, SEL, BOOL, id))objc_msgSend)(m, NSSelectorFromString(@"dismissPresentedContentAnimated:completion:"), YES, nil);
        else DMCCPanelDismiss();
        return YES;
    }
    return NO;
}

// ---- the Mac panel's own layout of tiles (1.8.1 item 1; common/CC18MacLayout.h) ------------------------------------------------------------------
// While Mac is the style Apple's grid reads and saves a file of its own: made once from the user's layout, our Mac tiles at the top in place of the
// Apple tiles they stand for; iPadOS's file is never touched (edit mode and the gallery save into the store the model has). Made with the data-protection
// class Apple's own layout has (none: SpringBoard reads it before a first unlock). Any failure: Apple's file, and Mac as 1.8.0.
static NSURL *DMCC18MacLayoutURL(void) {
    NSString *mac = kMSBDCC18MacLayoutFile;
    NSData *d = [NSData dataWithContentsOfFile:mac];
    NSDictionary *have = d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil] : nil;
    NSArray *(*registered)(void) = (NSArray *(*)(void))dlsym(RTLD_DEFAULT, kMSBDCCRegisteredControlsFn);
    NSArray *controls = registered ? registered() : nil;
    BOOL sshInstalled = access(kMSBDSSHDaemon, F_OK) == 0;
    if (!MSBDCC18MacLayoutReadable(have, controls, sshInstalled)) { DMLog(@"[cc18] the Mac layout stays unread: a module of ours is not in the repository"); return nil; }
    int step = MSBDCC18MacFileStep(d || [[NSFileManager defaultManager] fileExistsAtPath:mac], have);
    if (step == kMSBDCC18MacFileUse) return [NSURL fileURLWithPath:mac];
    if (step == kMSBDCC18MacFileAppleForNow) { DMLog(@"[cc18] the Mac layout is there but could not be read or does not parse: Apple's file for now, nothing written over it"); return nil; }
    if (!MSBDCC18MacLayoutMayBeMade(controls, sshInstalled)) { DMLog(@"[cc18] the Mac layout is not made now: RAM & CPU or SSH is off (the crash guard), its tile would be lost: Apple's file for that while"); return nil; }
    d = [NSData dataWithContentsOfFile:kMSBDCC18AppleLayoutFile];
    NSDictionary *state = d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil] : nil;
    NSDictionary *made = MSBDCC18MacLayoutFrom(state, 8, ^NSString *{ return [NSUUID UUID].UUIDString; });
    NSData *out = made ? [NSPropertyListSerialization dataWithPropertyList:made format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] : nil;
    BOOL ok = out && [out writeToFile:mac options:NSDataWritingAtomic | NSDataWritingFileProtectionNone error:nil];
    DMLog([NSString stringWithFormat:@"[cc18] the Mac layout %@ from the user's (%lu pages)", ok ? @"made" : @"NOT made: Apple's file stays", (unsigned long)[made[@"iconLists"] count]]);
    return ok ? [NSURL fileURLWithPath:mac] : nil;
}
static BOOL gCC18MacLayoutInForce = NO;   // (Apple's grid has the Mac layout now)
__attribute__((visibility("default"))) BOOL MSBDCCMacLayoutInForce(void) { return gCC18MacLayoutInForce; }   // (kMSBDCCMacLayoutInForceFn: "Add a Control" offers our Mac tiles only then, CCModuleRegister.h)
static id DMCC18StoreInit(id self, SEL _cmd, NSURL *current, NSURL *desired) {
    if (gCC18On && gCC18HaveTiles && [current isKindOfClass:[NSURL class]] && [current.path isEqualToString:kMSBDCC18AppleLayoutFile]) {
        NSURL *mac = DMCC18MacLayoutURL();
        if (mac) { gCC18AppleDesired = desired; current = mac; desired = [NSURL fileURLWithPath:kMSBDCC18MacDesiredFile]; gCC18MacLayoutInForce = YES; DMLog(@"[cc18] Control Center's tiles read the Mac layout"); }
    }
    return o_DMCC18StoreInit(self, _cmd, current, desired);
}
// A style change while Control Center exists, in Apple's own steps for a layout changed under a live Control Center (-[CCUIPagingViewController resetToDefaultLayout],
// 18.5): the model saves where it is and must be clean (-layout saves too: what is unsaved would go to the other file), gets the other file, Control Center leaves the
// root folder, the model lays out again (-layout: a new root folder from the store; -reloadIcons only reloads its icons), Control Center takes the new root folder, its
// controller shows it. Nothing started when a part of that is not there.
static void DMCC18LayoutFollowsStyle(UIViewController *m) {
    if (!gCC18HaveTiles || !o_DMCC18StoreInit || !m.isViewLoaded) return;
    UIViewController *paging = DMCCGet(m, @"pagingViewController");
    id model = DMCCGet(paging, @"iconModel");
    Class storeClass = objc_getClass("SBIconModelPropertyListFileStore");
    id store = DMCCGet(model, @"store"), root = DMCCGet(model, @"rootFolder");
    if (!model || !root || !storeClass || ![store isKindOfClass:storeClass]) return;
    NSURL *now = DMCCGet(store, @"currentIconStateURL");
    NSURL *want = gCC18On ? DMCC18MacLayoutURL() : nil;
    if (!want) want = [NSURL fileURLWithPath:kMSBDCC18AppleLayoutFile];
    if ([now.path isEqualToString:want.path]) return;
    UIViewController *folders = nil;
    for (UIViewController *c in paging.childViewControllers) if (DMCCTypes(c, @"setFolder:", "v24@0:8@16")) { folders = c; break; }
    if (!folders) { DMLog(@"[cc18] the layout stays: no root folder controller here"); return; }
    ((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"saveIconStateIfNeeded"));
    if (((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"isIconStateDirty"))) { DMLog(@"[cc18] the layout stays: not saved"); return; }
    if ([now.path isEqualToString:kMSBDCC18AppleLayoutFile]) gCC18AppleDesired = DMCCGet(store, @"desiredIconStateURL");
    NSURL *desired = [want.path isEqualToString:kMSBDCC18MacLayoutFile] ? [NSURL fileURLWithPath:kMSBDCC18MacDesiredFile] : gCC18AppleDesired;
    id fresh = o_DMCC18StoreInit([storeClass alloc], NSSelectorFromString(@"initWithIconStateURL:desiredIconStateURL:"), want, desired);
    if (!fresh) return;
    void (*send)(id, SEL, id) = (void (*)(id, SEL, id))objc_msgSend;
    send(root, NSSelectorFromString(@"setDelegate:"), nil);
    send(root, NSSelectorFromString(@"removeFolderObserver:"), paging);
    send(model, NSSelectorFromString(@"setStore:"), fresh);
    gCC18MacLayoutInForce = [want.path isEqualToString:kMSBDCC18MacLayoutFile];
    ((void (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"layout"));
    id newRoot = DMCCGet(model, @"rootFolder");
    send(newRoot, NSSelectorFromString(@"addFolderObserver:"), paging);
    send(newRoot, NSSelectorFromString(@"setDelegate:"), paging);
    send(folders, NSSelectorFromString(@"setFolder:"), newRoot);
    DMLog([NSString stringWithFormat:@"[cc18] Control Center's tiles now read %@", want.lastPathComponent]);
}

// ---- turning it on and off -----------------------------------------------------------------------------------------------------------------
static void DMCC18SetWanted(BOOL want) {
    want = want && gCC18Supported;
    if (want == gCC18Want) return;
    gCC18Want = want;
    DMLog([NSString stringWithFormat:@"[cc18] our Control Center %@: the menu bar's Control Center icon %@", want ? @"is the style" : @"is not the style", want ? @"shows" : @"shows with Battery Menu only"]);
    dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; });
}
// The style in force, applied while Control Center is closed (an open one keeps its look until it closes: DMCC18DidDismissHook, and a look a
// second later -- no hook before Mac was ever chosen). The hooks go in the first time Mac is chosen and stay (they act only while it is). Mac
// steps aside while another Control Center is loaded, as on 15-17 (CCPanel.h DMCCPOtherCC: BigSurCenter until the respring that keeps it out --
// both reshaped the same Control Center; code review 1.8.0, 11).
static BOOL gCC18InConstructor = NO;   // (the start's look: SpringBoard's launch has not begun, nothing is asked of it: DMCC18Init)
static void DMCC18ApplyStyle(NSString *why) {
    BOOL want = gCC18Supported && DMCCStyleChosenNow() == kMSBDCCStyleMac && !DMCCPOtherCC();
    DMCC18SetWanted(want);
    if (want == gCC18On) { gCC18Pending = NO; return; }
    if (gCC18Hooked ? gCC18Shown : DMControlCenterActive()) {
        if (!gCC18Pending) DMLog([NSString stringWithFormat:@"[cc18] style %@ (%@): when Control Center closes", want ? @"Mac" : @"iPadOS", why]);
        gCC18Pending = YES;
        unsigned gen = ++gCC18PendingGen;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCC18Pending && gen == gCC18PendingGen) DMCC18ApplyStyle(@"Control Center closed"); });
        return;
    }
    gCC18Pending = NO;
    if (want && !DMCC18InstallHooks()) { DMCC18SetWanted(NO); return; }
    gCC18On = want;
    if (want) DM_FEATURE_MARK("cc-mac-18");
    UIViewController *m = gCC18InConstructor ? nil : DMCC18FindMain();
    gCC18Editing = m.isViewLoaded && DMCCTypes(m, @"isEditing", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"isEditing"));
    if (m.isViewLoaded) DMCC18LayoutFollowsStyle(m);
    if (m.isViewLoaded) DMCC18Relayout(want ? @"Mac chosen" : @"iPadOS chosen");   // (else at Apple's build: our insets are asked then)
    DMLog([NSString stringWithFormat:@"[cc18] style %@ (%@)%@", want ? @"Mac" : @"iPadOS", why, m.isViewLoaded ? @"" : @": at Apple's build"]);
}
static void DMCC18PrefsChanged(void) { if (gCC18Supported) DMCC18ApplyStyle(@"the preference changed"); }
// Control Center's own status bar copies are not dressed as our menu bar while the panel shows: its header is hidden then, our bar shows.
static BOOL DMCC18OwnsCCBars(void) { return gCC18On && !gCC18Editing && gCC18Material.superview != nil; }
// The panel leaves the desktop behind the menu bar (CCPanel.h DMCCPanelLeavesDesktop): Apple's backdrop is hidden while it shows; it comes back
// behind a module opened expanded and in edit mode (Apple's whole look).
static BOOL DMCC18LeavesDesktop(void) { return DMCC18OwnsCCBars() && !gCC18Expanded; }

// ---- the start -----------------------------------------------------------------------------------------------------------------------------
// %ctor, before Apple builds Control Center (7 s after the start on the A12Z): the check on 18 (its verdict for Settings whatever the style), then
// the hooks only if Mac is chosen. Not on other majors (15-17: CCPanel.h; after 18: never read).
static void DMCC18Init(void) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 18) return;
    CFTimeInterval t0 = CACurrentMediaTime();
    gCC18CheckOptional = [NSMutableArray array];
    NSUInteger checked = 0;
    NSArray<NSString *> *bad = DMCC18CheckAPI(&checked);
    gCC18Supported = bad.count == 0;
    NSString *reason = gCC18Supported ? nil : [NSString stringWithFormat:@"%@: %lu of the system methods our Control Center uses are missing or different", DMCCPOSLabel(), (unsigned long)bad.count];
    DMCCPPublishVerdict(gCC18Supported, reason, bad, gCC18CheckOptional);
    if (MSBDDiagEnabled()) MSBDDiagWrite(@"ControlCenter", [NSString stringWithFormat:@"check (18): %@ (%lu rows)%@\n", gCC18Supported ? @"ok" : reason, (unsigned long)checked,
        bad.count ? [@"\nfailed: " stringByAppendingString:[bad componentsJoinedByString:@"; "]] : @""]);
    DMLog([NSString stringWithFormat:@"[cc18] API check: %@ (%lu rows, %.2f ms)", gCC18Supported ? @"passed" : reason, (unsigned long)checked, (CACurrentMediaTime() - t0) * 1000.0]);
    for (NSString *l in bad) DMLog([@"[cc18]   " stringByAppendingString:l]);
    if (!gCC18Supported) return;
    gCC18InConstructor = YES;
    DMCC18ApplyStyle(@"start");
    gCC18InConstructor = NO;
}

#if DEBUG
// ---- debug read-outs and triggers (c18m_*) -------------------------------------------------------------------------------------------------
static NSString *DMCC18ColorName(UIColor *c) {
    if (!c) return @"-";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) { CGFloat w = 0; if ([c getWhite:&w alpha:&a]) return [NSString stringWithFormat:@"w%.2f/a%.2f", w, a]; return [c description]; }
    return [NSString stringWithFormat:@"rgb(%.0f,%.0f,%.0f)/a%.2f", r * 255, g * 255, b * 255, a];
}
static NSString *DMCC18ScreenRect(UIView *v) {
    if (![v isKindOfClass:[UIView class]]) return @"-";
    CGRect r = v.window ? [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace] : CGRectNull;
    return [NSString stringWithFormat:@"%@ %@ h%d a%.2f", NSStringFromClass([v class]), CGRectIsNull(r) ? @"(no window)" : NSStringFromCGRect(r), v.hidden, v.alpha];
}
// c18m_state: the shape, its views and Apple's pieces it moves
static void DMCC18State(void) {
    UIViewController *m = DMCC18FindMain();
    UIView *header = DMCC18ViewOf(m, @"overlayHeaderView"), *dots = DMCC18ViewOf(m, @"overlayPageControl"), *back = DMCC18ViewOf(m, @"overlayBackgroundView");
    DMLog([NSString stringWithFormat:@"[cc18] state: supported %d hooked %d on %d pending %d want %d shown %d editing %d expanded %d locked %d; bar %.1f (stock %.1f), panel top %.1f, grid %@, rtl %d",
        gCC18Supported, gCC18Hooked, gCC18On, gCC18Pending, gCC18Want, gCC18Shown, gCC18Editing, gCC18Expanded, DMCCPLockedNow(), DMMenuBarHeight(), DMMenuBarStockHeight(), gCC18PanelTop, NSStringFromCGRect(gCC18Grid), gCC18GridRTL]);
    DMLog([NSString stringWithFormat:@"[cc18] state: material %@; row %@; route %@", DMCC18ScreenRect(gCC18Material.superview ? gCC18Material : nil), DMCC18ScreenRect(gCC18Row.superview ? gCC18Row : nil), DMCC18ScreenRect(gCC18Route.superview ? gCC18Route : nil)]);
    DMLog([NSString stringWithFormat:@"[cc18] state: + %@ in %@; power %@ in %@", DMCC18ScreenRect(DMCC18ViewOf(header, @"editButton")), NSStringFromClass([DMCC18ViewOf(header, @"editButton").superview class]),
        DMCC18ScreenRect(DMCC18ViewOf(header, @"powerButton")), NSStringFromClass([DMCC18ViewOf(header, @"powerButton").superview class])]);
    UIPageControl *pc = [dots isKindOfClass:[UIPageControl class]] ? (UIPageControl *)dots : nil;
    DMLog([NSString stringWithFormat:@"[cc18] state: dots %@ in %@ (their capsule %@), page %ld of %ld; backdrop %@; header %@; rows on this page %.1f", DMCC18ScreenRect(dots), NSStringFromClass([dots.superview class]),
        DMCC18ScreenRect(gCC18DotsPill.superview ? gCC18DotsPill : nil), pc ? (long)pc.currentPage : -1L, pc ? (long)pc.numberOfPages : -1L, DMCC18ScreenRect(back), DMCC18ScreenRect(header), m ? DMCC18RowsHeight(m) : -1]);
    DMLog([NSString stringWithFormat:@"[cc18] state: sensor part %d, attribution shows %d, its control %@ (Apple's place %@), the header's own views hidden by us %lu", gCC18HaveSensor, DMCC18SensorShows(header),
        DMCC18ScreenRect(DMCC18ViewOf(header, @"compactSensorAttributionControl")), gCC18HaveSensor && o_DMCC18SensorFrame && header ? NSStringFromCGRect(o_DMCC18SensorFrame(header, NSSelectorFromString(@"compactModeFrameForSensorView"))) : @"-", (unsigned long)gCC18HidHeaderParts.count]);
}
// c18m_header: Apple's header's views (frames, hidden, alpha, constraints on them, Auto Layout) and its edge insets, read-only
static void DMCC18Header(void) {
    UIView *h = DMCC18ViewOf(DMCC18FindMain(), @"overlayHeaderView");
    if (!h) { DMLog(@"[cc18] header: none"); return; }
    UIEdgeInsets ei = DMCCTypes(h, @"edgeInsets", kDMCC18InsetsT "16@0:8") ? ((UIEdgeInsets (*)(id, SEL))objc_msgSend)(h, NSSelectorFromString(@"edgeInsets")) : UIEdgeInsetsMake(-1, -1, -1, -1);
    DMLog([NSString stringWithFormat:@"[cc18] header %@ bounds %@ transform %@ edgeInsets %@ constraints %lu", DMCC18ScreenRect(h), NSStringFromCGRect(h.bounds), NSStringFromCGAffineTransform(h.transform), NSStringFromUIEdgeInsets(ei), (unsigned long)h.constraints.count]);
    for (UIView *s in h.subviews) {
        int n = 0; for (NSLayoutConstraint *c in h.constraints) if (c.firstItem == s || c.secondItem == s) n++;
        DMLog([NSString stringWithFormat:@"[cc18]   %@ frame %@ autoresizing->constraints %d, constraints with the header %d, own %lu, transform %@", DMCC18ScreenRect(s), NSStringFromCGRect(s.frame), s.translatesAutoresizingMaskIntoConstraints, n, (unsigned long)s.constraints.count,
            NSStringFromCGAffineTransform(s.transform)]);
    }
    for (UIView *b in @[gCC18Edit ?: (id)[NSNull null], gCC18Power ?: (id)[NSNull null]]) if ([b isKindOfClass:[UIView class]]) DMLog([NSString stringWithFormat:@"[cc18]   (in our row) %@ frame %@ transform %@", DMCC18ScreenRect(b), NSStringFromCGRect(b.frame), NSStringFromCGAffineTransform(b.transform)]);
}
// c18m_tree_<depth>: the main controller's views (class, screen frame, hidden, alpha, touches, recognizers), read-only
static void DMCC18TreeOf(UIView *v, int depth, int max, int *n) {
    if (!v || *n > 500) return;
    (*n)++;
    NSMutableArray *g = [NSMutableArray array]; for (UIGestureRecognizer *r in v.gestureRecognizers) [g addObject:NSStringFromClass([r class])];
    DMLog([NSString stringWithFormat:@"[cc18] tree %@%@ t%d g:%@", [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0], DMCC18ScreenRect(v), v.userInteractionEnabled, g.count ? [g componentsJoinedByString:@","] : @"-"]);
    if (depth < max) for (UIView *s in v.subviews) DMCC18TreeOf(s, depth + 1, max, n);
}
// c18m_tint: the colours of Apple's Connectivity buttons as drawn now -- each round button (its class, the controller it belongs to, selected or
// not) with the colours in its views (background, tint, a layer's fill) -- on 15-17 too (any Control Center window; our own tiles' circles as
// well): Airplane Mode's on-state is Apple's orange, not the blue of Wi-Fi (KT 3 Nov). Read-only.
static UIViewController *DMCC18OwnerVC(UIView *v) {
    SEL near = NSSelectorFromString(@"_viewControllerForAncestor");
    for (UIView *x = v; x; x = x.superview) { id r = [x respondsToSelector:near] ? ((id (*)(id, SEL))objc_msgSend)(x, near) : nil; if (r) return r; }
    return nil;
}
static void DMCC18ColorsUnder(UIView *v, int depth, NSMutableArray *out) {
    if (!v || depth > 6 || out.count > 40) return;
    NSMutableArray *c = [NSMutableArray array];
    if (v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.01) [c addObject:[@"bg " stringByAppendingString:DMCC18ColorName(v.backgroundColor)]];
    if (v.layer.backgroundColor && CGColorGetAlpha(v.layer.backgroundColor) > 0.01) [c addObject:[@"layer " stringByAppendingString:DMCC18ColorName([UIColor colorWithCGColor:v.layer.backgroundColor])]];
    if ([v isKindOfClass:[UIImageView class]] || [v isKindOfClass:objc_getClass("CCUICAPackageView") ?: [UIImageView class]]) [c addObject:[@"tint " stringByAppendingString:DMCC18ColorName(v.tintColor)]];
    for (CALayer *l in v.layer.sublayers) if (l.backgroundColor && CGColorGetAlpha(l.backgroundColor) > 0.01 && out.count < 40) [c addObject:[NSString stringWithFormat:@"sublayer %@ %@", NSStringFromClass([l class]), DMCC18ColorName([UIColor colorWithCGColor:l.backgroundColor])]];
    if (c.count) [out addObject:[NSString stringWithFormat:@"%@%@ %@", [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0], NSStringFromClass([v class]), [c componentsJoinedByString:@", "]]];
    for (UIView *s in v.subviews) if (!s.hidden && s.alpha > 0.01) DMCC18ColorsUnder(s, depth + 1, out);
}
static void DMCC18Tint(BOOL fakeAirplane, BOOL fakeOn) {
    int found = 0;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            NSString *cls = NSStringFromClass([v class]);
            if ([cls isEqualToString:@"DMCCTConnRow"]) {   // (our own Connectivity rows on 15-17: Airplane Mode Apple's orange when on, Wi-Fi and Bluetooth macOS's blue)
                UIView *circle = [v valueForKey:@"circle"]; UILabel *title = [v valueForKey:@"title"];
                DMLog([NSString stringWithFormat:@"[cc18] tint: our %@ row at %@: circle %@", title.text, DMCC18ScreenRect(v), DMCC18ColorName(circle.backgroundColor)]);
                found++; continue;
            }
            BOOL round = [cls containsString:@"RoundButton"] && ![cls containsString:@"Labeled"];
            if (!round) { for (UIView *s in v.subviews) [todo addObject:s]; continue; }
            UIViewController *vc = DMCC18OwnerVC(v);
            NSString *owner = NSStringFromClass([vc class]);
            BOOL selected = [v isKindOfClass:[UIControl class]] && ((UIControl *)v).selected;
            if (fakeAirplane && [owner containsString:@"Airplane"] && [v isKindOfClass:[UIControl class]]) {   // (the button's look only: no action is sent, the radio is never asked)
                ((UIControl *)v).selected = fakeOn; selected = fakeOn;
                DMLog([NSString stringWithFormat:@"[cc18] tint: %@'s button shown %@ (its look only: no action, the radio untouched)", owner, fakeOn ? @"on" : @"as it was"]);
            }
            NSMutableArray *colors = [NSMutableArray array];
            DMCC18ColorsUnder(v, 0, colors);
            DMLog([NSString stringWithFormat:@"[cc18] tint: %@ of %@ selected %d at %@: %@", cls, owner, selected, DMCC18ScreenRect(v), [colors componentsJoinedByString:@" | "]]);
            found++;
        }
    }
    DMLog([NSString stringWithFormat:@"[cc18] tint: %d round buttons in Control Center's windows", found]);
}
// c18m_ax: the accessibility elements of Control Center's window in the order assistive features walk them (an element's own, or a container's
// -accessibilityElements / its elements by index, else its subviews in order; hidden views and hidden elements skipped), with label, value,
// traits and frame -- Apple's + and power buttons must be among them while they are in our row; our material and routing layer never (read-only)
static void DMCC18AXWalk(id e, int depth, NSMutableArray *out) {
    if (!e || depth > 40 || out.count > 200) return;
    if ([e isKindOfClass:[UIView class]]) { UIView *v = e; if (v.hidden || v.alpha < 0.01 || v.accessibilityElementsHidden) return; }
    if ([e respondsToSelector:@selector(isAccessibilityElement)] && [e isAccessibilityElement]) {
        CGRect f = [e respondsToSelector:@selector(accessibilityFrame)] ? [e accessibilityFrame] : CGRectNull;
        [out addObject:[NSString stringWithFormat:@"%@ \"%@\" value \"%@\" traits 0x%llx %@", NSStringFromClass([e class]), [e accessibilityLabel] ?: @"", [e accessibilityValue] ?: @"", (unsigned long long)[e accessibilityTraits], NSStringFromCGRect(f)]];
        return;
    }
    NSArray *els = [e respondsToSelector:@selector(accessibilityElements)] ? [e accessibilityElements] : nil;
    if (els.count) { for (id c in els) DMCC18AXWalk(c, depth + 1, out); return; }
    NSInteger n = [e respondsToSelector:@selector(accessibilityElementCount)] ? [e accessibilityElementCount] : 0;
    if (n > 0 && n != NSNotFound) { for (NSInteger i = 0; i < n && i < 200; i++) DMCC18AXWalk([e accessibilityElementAtIndex:i], depth + 1, out); return; }
    if ([e isKindOfClass:[UIView class]]) for (UIView *sub in ((UIView *)e).subviews) DMCC18AXWalk(sub, depth + 1, out);
}
static void DMCC18AX(void) {
    UIViewController *m = DMCC18FindMain();
    if (!m.viewIfLoaded.window) { DMLog(@"[cc18] ax: Control Center is not in a window"); return; }
    NSMutableArray *out = [NSMutableArray array];
    DMCC18AXWalk(m.view, 0, out);
    NSMutableString *s = [NSMutableString stringWithFormat:@"[cc18] ax: %lu elements in Control Center's main view (VoiceOver %d)", (unsigned long)out.count, UIAccessibilityIsVoiceOverRunning()];
    for (NSUInteger i = 0; i < out.count; i++) [s appendFormat:@"\n  %2lu %@", (unsigned long)i + 1, out[i]];
    DMLog(s);
}
static void DMCC18DebugTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"c18m_state"]) DMCC18State();
    else if ([cmd isEqualToString:@"c18m_ax"]) DMCC18AX();
    else if ([cmd isEqualToString:@"c18m_header"]) DMCC18Header();
    else if ([cmd hasPrefix:@"c18m_tree"]) { UIViewController *m = DMCC18FindMain(); int n = 0; if (m.isViewLoaded) DMCC18TreeOf(m.view, 0, cmd.length > 10 ? [[cmd substringFromIndex:10] intValue] : 3, &n); else DMLog(@"[cc18] tree: no Control Center yet"); }
    else if ([cmd isEqualToString:@"c18m_tint"]) DMCC18Tint(NO, NO);
    else if ([cmd isEqualToString:@"c18m_fakeair_1"] || [cmd isEqualToString:@"c18m_fakeair_0"]) DMCC18Tint(YES, [cmd hasSuffix:@"_1"]);
    else if ([cmd isEqualToString:@"c18m_relayout"]) DMCC18Relayout(@"debug");
    else if ([cmd hasPrefix:@"c18m_turnsim_"]) {   // c18m_turnsim_<dx|none>: what a turn does to an open page: the grid dx points further on (none: no place left for it), our views as after Apple's layout; c18m_relayout: the grid back
        NSString *arg = [cmd substringFromIndex:13];
        gCC18Grid = [arg isEqualToString:@"none"] ? CGRectZero : CGRectOffset(gCC18Grid, arg.doubleValue, 0);
        DMCC18Views(@"a turn simulated");
        DMLog([NSString stringWithFormat:@"[cc18] a turn simulated: grid %@, material %@ on the view %d, page %@", NSStringFromCGRect(gCC18Grid), NSStringFromCGRect(gCC18Material.frame), gCC18Material.superview != nil, gCCPDetail ? NSStringFromCGRect(gCCPDetail.frame) : @"closed"]);
    }
    else if ([cmd isEqualToString:@"c18m_layout"]) {   // the file Apple's model has, the model's page sizes (read-only)
        UIViewController *m = DMCC18FindMain(); id model = DMCCGet(DMCCGet(m, @"pagingViewController"), @"iconModel"), store = DMCCGet(model, @"store");
        DMLog([NSString stringWithFormat:@"[cc18] layout: model %@, store %@, file %@, desired %@", model ? NSStringFromClass([model class]) : @"-", store ? NSStringFromClass([store class]) : @"-", [DMCCGet(store, @"currentIconStateURL") path], [DMCCGet(store, @"desiredIconStateURL") path]]);
    }
    else if ([cmd isEqualToString:@"c18m_layout_forget"]) { [[NSFileManager defaultManager] removeItemAtPath:kMSBDCC18MacLayoutFile error:nil]; DMLog(@"[cc18] the Mac layout file removed"); }
    else if ([cmd isEqualToString:@"c18m_layout_follow"]) DMCC18LayoutFollowsStyle(DMCC18FindMain());
    else if ([cmd isEqualToString:@"c18m_apply"]) DMCC18ApplyStyle(@"debug");
    else if ([cmd isEqualToString:@"c18m_api"]) {
        for (size_t i = 0; i < sizeof(kDMCC18Hooks) / sizeof(kDMCC18Hooks[0]); i++) DMLog([NSString stringWithFormat:@"[cc18] api hook -[%s %s]: %@", kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel, DMCC18RowProblem(kDMCC18Hooks[i].cls, kDMCC18Hooks[i].sel, kDMCC18Hooks[i].enc, NO, NO) ?: @"as expected"]);
        for (size_t i = 0; i < sizeof(kDMCC18Needs) / sizeof(kDMCC18Needs[0]); i++) DMLog([NSString stringWithFormat:@"[cc18] api %s %s: %@", kDMCC18Needs[i].cls, kDMCC18Needs[i].sel, DMCC18RowProblem(kDMCC18Needs[i].cls, kDMCC18Needs[i].sel, kDMCC18Needs[i].enc, kDMCC18Needs[i].ivar, kDMCC18Needs[i].meta) ?: @"as expected"]);
    }
    else if ([cmd isEqualToString:@"c18m_open"] || [cmd isEqualToString:@"c18m_close"]) {   // (Apple's own present / dismiss, as our Control Center icon calls them)
        id cc = DMControlCenterController();
        SEL s = NSSelectorFromString([cmd hasSuffix:@"_open"] ? @"presentAnimated:" : @"dismissAnimated:");
        if (DMCCTypes(cc, NSStringFromSelector(s), "v20@0:8B16")) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, s, YES);
        DMLog([NSString stringWithFormat:@"[cc18] %@ through %@", cmd, cc ? NSStringFromClass([cc class]) : @"no controller"]);
    }
    else if ([cmd hasPrefix:@"c18m_expand_"]) {   // c18m_expand_<module>: Apple's own expansion of a tile's module (as a hold)
        UIViewController *m = DMCC18FindMain();
        if (DMCCTypes(m, @"expandModuleWithIdentifier:", "v24@0:8@16")) ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"expandModuleWithIdentifier:"), [cmd substringFromIndex:12]);
    }
    else if ([cmd isEqualToString:@"c18m_edit_1"] || [cmd isEqualToString:@"c18m_edit_0"]) {   // (Apple's own edit mode, as a long press asks for it)
        UIViewController *m = DMCC18FindMain();
        if (DMCCTypes(m, @"setEditing:", "v20@0:8B16")) ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setEditing:"), [cmd hasSuffix:@"_1"]);
    }
}
#endif
// ==== END SECTION: CC18Shape.h ====
// ==== SECTION: CC18Tiles.h ====
// CC18Tiles.h -- our Mac tiles on iPadOS 18 (1.8.1 item 1, plans/cc18tiles-1.8.1.md): Connectivity, Display, Sound and Now Playing as Control Center's own
// modules in Apple's grid. Each module (ccmodule/MSBDMacTileModule.h, a bundle of its own) asks this part for its content view controller (MSBDCCMacTileHost,
// found with dlsym); the tile in it is CCTiles.h's, the 15-17 panel's own drawing and state. Apple's container gives the tile its place at the grid's size and
// draws the platter behind it. A tile's page (Wi-Fi's, Bluetooth's, Sound's) opens in the panel in place of the tiles, as on 15-17 (DMCC18PageOpen); the
// panel's calls of CCTiles.h come here through CCPanel.h's (DMCC18TilesAreOurs). Nothing runs while Control Center is closed: as on 15-17, a tile's state is
// read at the presentation (DMCC18TilesWillPresent), and its observers only mark it old. Included once by StatusBar.x, after CC18Shape.h.
static BOOL gCC18TilesMade = NO;   // (a module of ours asked for its host: the tiles' calls are ours, on 18 only)
static BOOL DMCC18TilesAreOurs(void) { return gCC18TilesMade; }

// Control Center about to show / closed: Apple's calls on each module's host, and (Mac) SBControlCenterController's (CC18Shape.h): whichever comes first.
static void DMCC18TilesWillPresent(void) {
    if (!gCC18TilesMade || gCCTShown) return;
    BOOL locked = DMCCPLockedNow(), changed = locked != gCCPLocked;
    gCCPLocked = locked;
    DMCCTPanelWillPresent();
    for (DMCCTTile *t in gCCTTiles.allObjects) { if (changed) [t tileLockedChanged:locked]; [t tileWillPresent]; }
}
static void DMCC18TilesDidDismiss(void) {
    if (!gCC18TilesMade || !gCCTShown) return;
    for (DMCCTTile *t in gCCTTiles.allObjects) if ([t respondsToSelector:@selector(tileDidDismiss)]) [t tileDidDismiss];
    DMCCTPanelDidDismiss();
}

// ---- a module's content view controller ---------------------------------------------------------------------------------------------------------
@protocol CCUIContentModuleContentViewController <NSObject>   // (Control Center's own, by name, as ccmodule/MSBDRAMCPUModule.m declares it)
- (CGFloat)preferredExpandedContentHeight;
@end
@interface DMCC18TileHost : UIViewController <CCUIContentModuleContentViewController>
@property (nonatomic) int role;
@property (nonatomic, strong) DMCCTTile *tile;
@property (nonatomic) long long gridSizeClass;   // (Control Center tells it: its frame follows)
@property (nonatomic) BOOL stateRead;
@end
@implementation DMCC18TileHost
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;   // (18's tiles sit on a dark material in both appearances; the tile's colours follow this)
    self.tile = DMCCTMakeTileForRole(self.role);
    UIView *v = [self.tile tileView];
    if (!v) return;
    v.backgroundColor = [UIColor clearColor];   // (Apple's container draws the platter)
    [self.view addSubview:v];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIView *v = [self.tile tileView];
    if (!v || CGRectIsEmpty(self.view.bounds)) return;
    v.frame = self.view.bounds;
    // (its state once, the first time it is on a window: a tile added from the gallery, the gallery's own preview -- Apple tells the modules Control Center is gone while its sheet shows,
    //  so no presentation tells these)
    if (!self.stateRead && self.view.window) { self.stateRead = YES; if (self.tile.old) [self.tile tileWillPresent]; }
    if ([self.tile respondsToSelector:@selector(tileLayoutInBounds:scale:)]) [(id<DMCCTile>)self.tile tileLayoutInBounds:v.bounds scale:1.0];   // (Apple's tiles keep their size: no Menu Bar Size scale here)
}
- (void)setGridSizeClass:(long long)c { _gridSizeClass = c; [self.view setNeedsLayout]; }
// (Control Center's content module view controller, its calls on 18.5 as for RAM & CPU: no expansion of its own -- a page opens in the panel)
- (CGFloat)preferredExpandedContentHeight { return 0.0; }
- (BOOL)shouldBeginTransitionToExpandedContentModule { return NO; }
- (BOOL)shouldExpandModuleOnTouch:(id)touch { return NO; }
- (BOOL)providesOwnPlatter { return NO; }
- (void)controlCenterWillPresent { DMCC18TilesWillPresent(); }
- (void)controlCenterDidDismiss { DMCC18TilesDidDismiss(); }
@end
__attribute__((visibility("default"))) UIViewController *MSBDCCMacTileHost(int kind) {   // (kMSBDCCMacTileHostFn: the bundles' order, MSBD_MAC_TILE_ROLE)
    static const int roles[] = { MSBDCCRoleTileConnectivity, MSBDCCRoleTileDisplay, MSBDCCRoleTileSound, MSBDCCRoleTileNowPlaying };
    if (kind < 0 || kind > 3 || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 18) return nil;
    gCC18TilesMade = YES;
    DMCC18TileHost *h = [DMCC18TileHost new];
    h.role = roles[kind];
#if DEBUG
    DMLog([NSString stringWithFormat:@"[cc18tiles] a host for tile %d", kind]);
#endif
    return h;
}

// ---- Apple's module expanded (a hold, the Display tile's chevron) -------------------------------------------------------------------------------
// Its tile on the page shown: Apple's own expansion (Control Center expands only what it displays). On another page (a full page of the user's, as Connectivity's and
// Now Playing's are by default): that page shown. NO when the layout has no tile of it.
static id DMCC18ListOfModule(NSString *mid) {
    id root = DMCCGet(DMCCGet(DMCCGet(gCC18Main, @"pagingViewController"), @"iconModel"), @"rootFolder");
    for (id list in DMCCGet(root, @"lists"))
        for (id icon in DMCCGet(list, @"icons"))
            if ([DMCCGet(DMCCGet(icon, @"activeDataSource"), @"moduleIdentifier") isEqual:mid]) return list;
    return nil;
}
static BOOL DMCC18AppleModuleOpen(NSString *mid) {
    UIViewController *m = gCC18Main;
    if (!mid || !m.isViewLoaded || !DMCCTypes(m, @"expandModuleWithIdentifier:", "v24@0:8@16")) return NO;
    id paging = DMCCGet(m, @"pagingViewController"), list = DMCC18ListOfModule(mid);
    UIView *folder = DMCC18ViewOf(paging, @"currentIconlistView");
    while (folder && !DMCCTypes(folder, @"pageIndexForIconListModel:", "q24@0:8@16")) folder = folder.superview;
    BOOL opened = NO;
    if (list && folder && DMCCTypes(folder, @"currentPageIndex", "q16@0:8") && DMCCTypes(folder, @"setCurrentPageIndex:animated:", "B28@0:8q16B24")) {
        long long page = ((long long (*)(id, SEL, id))objc_msgSend)(folder, NSSelectorFromString(@"pageIndexForIconListModel:"), list);   // (its own numbering: not the list's place)
        if (page != ((long long (*)(id, SEL))objc_msgSend)(folder, NSSelectorFromString(@"currentPageIndex")))
            opened = ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(folder, NSSelectorFromString(@"setCurrentPageIndex:animated:"), page, YES);
        else {
            ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"expandModuleWithIdentifier:"), mid);
            opened = DMCCTypes(paging, @"expandedModuleCount", "q16@0:8") && ((long long (*)(id, SEL))objc_msgSend)(paging, NSSelectorFromString(@"expandedModuleCount")) > 0;
        }
    }
#if DEBUG
    DMLog([NSString stringWithFormat:@"[cc18tiles] Apple's %@ %@", mid, opened ? @"shown" : list ? @"not opened" : @"not in the layout"]);
#endif
    return opened;
}

// ---- Display's page ---------------------------------------------------------------------------------------------------------------------------------
// 15-17's chevron opens Apple's Display module expanded (Dark Mode, Night Shift, True Tone) from the tile; on 18 Control Center expands only what it displays and Apple's module
// is no tile of the Mac layout. So these three rows, as macOS's Display page has them, each set as that module's own buttons set them (-[CCUIDisplayBackgroundViewController
// _toggleStyleMode / _setNightShiftEnabled: / _toggleTrueTone], 18.5: the arbiter's toggle, -setEnabled:withOption: 3, -setEnabled:), each only where its shape is as read here.
typedef struct { BOOL active, enabled, sunSchedulePermitted; int mode; struct { struct { int hour, minute; } from, to; } schedule; unsigned long long disableFlags; BOOL available; } DMCC18BlueLight;
static id DMCC18BrightnessClient(const char *cls) {   // (CoreBrightness: loaded with SpringBoard, its clients made once each, as Apple's module keeps its own)
    static NSMutableDictionary *made;
    if (!made) made = [NSMutableDictionary dictionary];
    NSString *k = @(cls);
    if (!made[k]) { Class c = objc_getClass(cls); id o = c ? [c new] : nil; if (o) made[k] = o; }
    return made[k];
}
static NSArray *DMCC18DisplayRows(void) {
    NSMutableArray *rows = [NSMutableArray array];
    Class arbiterClass = objc_getClass("UIUserInterfaceStyleArbiter");
    id arbiter = [(id)arbiterClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)arbiterClass, @selector(sharedInstance)) : nil;
    if (DMCCTypes(arbiter, @"currentStyle", "q16@0:8") && DMCCTypes(arbiter, @"toggleCurrentStyle", "v16@0:8")) {
        BOOL dark = ((long long (*)(id, SEL))objc_msgSend)(arbiter, NSSelectorFromString(@"currentStyle")) == UIUserInterfaceStyleDark;
        [rows addObject:[[DMCCTSwitchRow alloc] initWithTitle:@"Dark Mode" on:dark enabled:YES onChange:^(BOOL on) {
            if ((((long long (*)(id, SEL))objc_msgSend)(arbiter, NSSelectorFromString(@"currentStyle")) == UIUserInterfaceStyleDark) != on) ((void (*)(id, SEL))objc_msgSend)(arbiter, NSSelectorFromString(@"toggleCurrentStyle"));
            DMLog([NSString stringWithFormat:@"[cc18tiles] Dark Mode %d", on]);
        }]];
    }
    id night = DMCC18BrightnessClient("CBBlueLightClient");
    if (DMCCTypes(night, @"supported", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(night, NSSelectorFromString(@"supported"))
        && DMCCTypes(night, @"getBlueLightStatus:", "B24@0:8^{?=BBBi{?={?=ii}{?=ii}}QB}16") && DMCCTypes(night, @"setEnabled:withOption:", "B24@0:8B16i20")) {
        DMCC18BlueLight st; memset(&st, 0, sizeof(st));
        if (((BOOL (*)(id, SEL, DMCC18BlueLight *))objc_msgSend)(night, NSSelectorFromString(@"getBlueLightStatus:"), &st))
            [rows addObject:[[DMCCTSwitchRow alloc] initWithTitle:@"Night Shift" on:st.enabled enabled:YES onChange:^(BOOL on) {
                BOOL ok = ((BOOL (*)(id, SEL, BOOL, int))objc_msgSend)(night, NSSelectorFromString(@"setEnabled:withOption:"), on, 3);
                DMLog([NSString stringWithFormat:@"[cc18tiles] Night Shift %d: %d", on, ok]);
            }]];
    }
    id tone = DMCC18BrightnessClient("CBAdaptationClient");
    if (DMCCTypes(tone, @"supported", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(tone, NSSelectorFromString(@"supported"))
        && DMCCTypes(tone, @"getEnabled", "B16@0:8") && DMCCTypes(tone, @"setEnabled:", "B20@0:8B16")) {
        BOOL on = ((BOOL (*)(id, SEL))objc_msgSend)(tone, NSSelectorFromString(@"getEnabled"));
        BOOL usable = !DMCCTypes(tone, @"available", "B16@0:8") || ((BOOL (*)(id, SEL))objc_msgSend)(tone, NSSelectorFromString(@"available"));
        [rows addObject:[[DMCCTSwitchRow alloc] initWithTitle:@"True Tone" on:on enabled:usable onChange:^(BOOL now) {
            BOOL ok = ((BOOL (*)(id, SEL, BOOL))objc_msgSend)(tone, NSSelectorFromString(@"setEnabled:"), now);
            DMLog([NSString stringWithFormat:@"[cc18tiles] True Tone %d: %d", now, ok]);
        }]];
    }
    if (rows.count) [rows addObject:[NSNull null]];
    [rows addObject:[[DMRow alloc] initWithTitle:@"Display Settings…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=DISPLAY", @"display settings"); })]];
    return rows;
}

// ---- a page in the panel (CCPanel.h's DMCCPanelOpenDetail's look; gCCPDetail: the open page, as there) -------------------------------------------------
// In place of the tiles: Apple's list of the page hidden (the scroll view stays: its recognizers are Apple's tap outside), our row and the dots away, the
// panel at the page's height, a back row over the page's rows; closed by the back row, Esc, or Control Center closing.
static void DMCC18PageChrome(BOOL open, BOOL animated) {
    UIViewController *m = gCC18Main;
    id paging = DMCCGet(m, @"pagingViewController");
    UIView *list = DMCC18ViewOf(paging, @"currentIconlistView"), *dots = DMCC18ViewOf(m, @"overlayPageControl"), *header = DMCC18ViewOf(m, @"overlayHeaderView");
    UIScrollView *sv = [DMCCGet(paging, @"scrollView") isKindOfClass:[UIScrollView class]] ? DMCCGet(paging, @"scrollView") : nil;
    void (^go)(void) = ^{ CGFloat a = open ? 0.0 : 1.0; list.alpha = a; dots.alpha = a; gCC18DotsPill.alpha = a; gCC18Row.alpha = a; if (!header.hidden) header.alpha = a; };
    sv.scrollEnabled = !open;
    if (animated) go(); else [UIView performWithoutAnimation:go];
}
static CGFloat DMCC18PageHeight(CGFloat pageH, CGFloat headerH) {
    UIView *v = gCC18Main.viewIfLoaded;
    return MSBDCCDetailHeightAt(pageH, headerH, kMSBDCCPad, v.bounds.size.height - gCC18PanelTop - kMSBDCCBottomMargin, 66.0, 1.0);
}
static void DMCC18PageOpen(id<DMCCTile> tile) {
    UIViewController *m = gCC18Main;
    if (!tile || gCCPDetail || !gCC18On || !gCC18Shown || gCC18Editing || gCC18Expanded || !gCC18Material.superview || !m.isViewLoaded || ![(id)tile respondsToSelector:@selector(tileDetailViewForWidth:)]) return;
    if (gCCPLocked && [(id)tile respondsToSelector:@selector(tileDetailNeedsUnlock)] && [tile tileDetailNeedsUnlock]) return;
    CGRect f = gCC18Material.frame;
    CGFloat w = f.size.width, headerH = MSBDMenuRowScaled(gDMBarSize, 36.0), scale = DMCCPScale();
    UIView *page = [tile tileDetailViewForWidth:w - 2 * kMSBDCCPad];
    if (!page) return;
    CGFloat h = DMCC18PageHeight(page.frame.size.height, headerH);
    UIView *d = [[UIView alloc] initWithFrame:CGRectMake(f.origin.x, f.origin.y, w, h)];
    d.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    back.frame = CGRectMake(kMSBDCCPad - 4, kMSBDCCPad, w - 2 * kMSBDCCPad, headerH);
    back.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [back setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15.0 * scale weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    NSString *title = [(id)tile respondsToSelector:@selector(tileDetailTitle)] ? [tile tileDetailTitle] : nil;
    [back setTitle:[@" " stringByAppendingString:title ?: @""] forState:UIControlStateNormal];
    back.titleLabel.font = [UIFont systemFontOfSize:15.0 * scale weight:UIFontWeightSemibold];
    back.tintColor = [UIColor whiteColor];   // (the panel's material is dark on 18 in both appearances)
    back.accessibilityLabel = title.length ? [NSString stringWithFormat:@"Back from %@", title] : @"Back";
    [back addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCC18PageClose(YES); }] forControlEvents:UIControlEventTouchUpInside];
    [d addSubview:back];
    UIScrollView *s = [[UIScrollView alloc] initWithFrame:CGRectMake(kMSBDCCPad, kMSBDCCPad + headerH, w - 2 * kMSBDCCPad, h - headerH - 2 * kMSBDCCPad)];
    s.contentSize = page.frame.size; s.alwaysBounceVertical = NO; s.scrollEnabled = page.frame.size.height > s.bounds.size.height + 0.5;
    [s addSubview:page];
    [d addSubview:s];
    d.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    d.alpha = 0.0;
    [m.view addSubview:d];
    gCCPDetail = d; gCCPDetailTile = tile; gCCPDetailScroll = s; gCCPDetailPage = page;
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
        DMCC18PageChrome(YES, YES);
        d.alpha = 1.0;
        DMCC18SetMaterialFrame(CGRectMake(f.origin.x, f.origin.y, w, h));
    } completion:nil];
    DMCCPAXMoveTo(back, YES);
    DM_FEATURE_MARK("cc-mac-tile-page-18");
    DMLog([NSString stringWithFormat:@"[cc18tiles] %@'s page open (%.0f pt)", [tile tileID], h]);
}
static void DMCC18PageClose(BOOL animated) {
    UIView *d = gCCPDetail; id<DMCCTile> tile = gCCPDetailTile;
    if (!d) return;
    gCCPDetail = nil; gCCPDetailTile = nil; gCCPDetailScroll = nil; gCCPDetailPage = nil;
    CGRect f = MSBDCC18PanelFrame(gCC18Grid, gCC18PanelTop, DMCC18RowsHeight(gCC18Main));
    void (^go)(void) = ^{   // (the row and the dots with the panel's height and place, which may have moved under the page: DMCC18PageFollowsPanel)
        DMCC18PageChrome(NO, YES); d.alpha = 0.0;
        if (!CGRectIsEmpty(f)) { DMCC18SetMaterialFrame(f); DMCC18PlaceButtons(); DMCC18PlaceDots(gCC18Main); }
    };
    if (animated) [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:go completion:^(BOOL done) { [d removeFromSuperview]; }];
    else { [UIView performWithoutAnimation:go]; [d removeFromSuperview]; }
    if ([(id)tile respondsToSelector:@selector(tileDetailDidClose)]) [tile tileDetailDidClose];
    DMLog([NSString stringWithFormat:@"[cc18tiles] %@'s page closed", [tile tileID]]);
}
// The grid moved with a page open (the screen turned: Apple laid its grid out again, DMCC18Views): the page and the material go with the panel, at the page's height for the room there; no
// panel to follow, or one of another width: the page closes. From landscape to portrait the old frame lay past the screen's edge: an empty Control Center, the tiles' list at alpha 0, the page off screen.
static void DMCC18PageFollowsPanel(void) {
    UIView *d = gCCPDetail, *page = gCCPDetailPage; UIScrollView *s = gCCPDetailScroll;
    if (!d || !page || !s) return;
    CGFloat headerH = MSBDMenuRowScaled(gDMBarSize, 36.0), h = DMCC18PageHeight(page.frame.size.height, headerH);
    CGRect f;
    if (!MSBDCC18PageFrame(MSBDCC18PanelFrame(gCC18Grid, gCC18PanelTop, 0.0), d.bounds.size.width, h, &f)) {
        DMLog([NSString stringWithFormat:@"[cc18tiles] %@'s page: the panel has no place for it now (grid %@): closed", [gCCPDetailTile tileID], NSStringFromCGRect(gCC18Grid)]);
        DMCC18PageClose(NO);
        return;
    }
    if (CGRectEqualToRect(d.frame, f) && CGRectEqualToRect(gCC18Material.frame, f)) return;
    DMCC18SetMaterialFrame(f);
    d.frame = f;
    s.frame = CGRectMake(kMSBDCCPad, kMSBDCCPad + headerH, f.size.width - 2 * kMSBDCCPad, f.size.height - headerH - 2 * kMSBDCCPad);
    s.scrollEnabled = page.frame.size.height > s.bounds.size.height + 0.5;
    DMLog([NSString stringWithFormat:@"[cc18tiles] %@'s page goes with the panel: %@", [gCCPDetailTile tileID], NSStringFromCGRect(f)]);
}
// (Esc: DMCC18PanelEscape)
static BOOL DMCC18PagePanelEscape(void) { if (!gCCPDetail) return NO; DMCC18PageClose(YES); return YES; }
static void DMCC18PageResized(void) {
    UIView *d = gCCPDetail, *page = gCCPDetailPage; UIScrollView *s = gCCPDetailScroll;
    if (!d || !page || !s) return;
    CGFloat headerH = MSBDMenuRowScaled(gDMBarSize, 36.0), w = d.bounds.size.width, h = DMCC18PageHeight(page.frame.size.height, headerH);
    CGRect f = gCC18Material.frame;
    [UIView animateWithDuration:MSBReduceMotion() ? 0.2 : 0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
        DMCC18SetMaterialFrame(CGRectMake(f.origin.x, f.origin.y, f.size.width, h));
        d.frame = CGRectMake(f.origin.x, f.origin.y, w, h);
        s.frame = CGRectMake(kMSBDCCPad, kMSBDCCPad + headerH, w - 2 * kMSBDCCPad, h - headerH - 2 * kMSBDCCPad);
    } completion:nil];
    s.contentSize = page.frame.size; s.scrollEnabled = page.frame.size.height > s.bounds.size.height + 0.5;
}
// ==== END SECTION: CC18Tiles.h ====
#if DEBUG
// ==== SECTION: CCProbe.h ====
// CCProbe.h -- DEBUG BUILDS ONLY (included under #if DEBUG): read-only walkers for Control Center, run only when a test asks for them (the
// ivpath_, protomethods_, ccopen_, ccsizes and ccsettings triggers). Nothing here is hooked.
// (Until 1.7.1 this file also hooked Control Center at every start of a debug build -- its module repositories, 18's "Add a Control" gallery, the
// module icon elements and instances, and CCUIGridSizeClassForSBHIconGridSizeClass -- for the 1.6.0 RAM & CPU module research, which is done
// (common/CCModuleRegister.h). The last of those hooks passed one argument to a function that takes two, and iPadOS 18 dropped the tiles of
// Control Center's full-page modules -- KT's Now Playing and Connectivity pages, A12Z, 30 Oct. Debug builds run on KT's iPads, so the hooks went.)
static NSString *DMCCPShort(id o, NSUInteger max) {
    NSString *d = [o description] ?: @"(nil)";
    d = [[d componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
    return d.length > max ? [[d substringToIndex:max] stringByAppendingString:@"..."] : d;
}
static id DMCCPIvar(id obj, NSString *name) {   // (an object ivar by its exact name, nil when there is none or it is not an object)
    if (!obj) return nil;
    for (Class c = object_getClass(obj); c; c = class_getSuperclass(c)) {
        Ivar iv = class_getInstanceVariable(c, name.UTF8String);
        if (!iv) continue;
        const char *t = ivar_getTypeEncoding(iv);
        if (!t || t[0] != '@') return nil;
        return object_getIvar(obj, iv);
    }
    return nil;
}
// ivpath_<Class>|<ivar or getter>.<...>: walk from the class's sharedInstance (or the class) by exact ivar names, else zero-argument getters
static void DMCCProbeIvarPath(NSString *spec) {
    NSArray *q = [spec componentsSeparatedByString:@"|"];
    Class c = objc_getClass([q.firstObject UTF8String]);
    id o = c && [(id)c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)c, @selector(sharedInstance)) : (id)c;
    NSMutableString *out = [NSMutableString stringWithFormat:@"[ivpath] %@ = %@", q.firstObject, o ? NSStringFromClass(object_getClass(o)) : @"nil"];
    for (NSString *step in q.count > 1 ? [q[1] componentsSeparatedByString:@"."] : @[]) {
        if (!o) break;
        id next = DMCCPIvar(o, step);
        if (!next && [o respondsToSelector:NSSelectorFromString(step)]) {
            NSMethodSignature *sig = [o methodSignatureForSelector:NSSelectorFromString(step)];
            if (sig.numberOfArguments == 2 && sig.methodReturnType[0] == '@') next = ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(step));
        }
        o = next;
        [out appendFormat:@" .%@ -> %@", step, o ? NSStringFromClass(object_getClass(o)) : @"nil"];
    }
    if (o) [out appendFormat:@": %@", DMCCPShort(o, 1500)];
    DMLog(out);
}
static void DMCCProbeOpen(BOOL show) {   // (18: Control Center through its coordinator; SBControlCenterController has no shared instance there)
    id co = DMCall(objc_getClass("SBControlCenterCoordinator"), @"sharedInstance");
    SEL s = NSSelectorFromString(show ? @"presentAnimated:" : @"dismissAnimated:");
    if ([co respondsToSelector:s]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(co, s, YES); DMLog([NSString stringWithFormat:@"[ccprobe] Control Center %@ through %@", show ? @"shown" : @"put away", NSStringFromClass([co class])]); }
    else DMLog(@"[ccprobe] no Control Center coordinator");
}
// protomethods_<Protocol>: every method a protocol declares (required / optional, instance / class), read-only
static void DMCCProbeProtocol(NSString *name) {
    Protocol *p = objc_getProtocol(name.UTF8String);
    if (!p) { DMLog([NSString stringWithFormat:@"[protomethods] %@: no such protocol", name]); return; }
    NSMutableString *out = [NSMutableString stringWithFormat:@"[protomethods] %@:", name];
    for (int req = 1; req >= 0; req--) for (int inst = 1; inst >= 0; inst--) {
        unsigned n = 0; struct objc_method_description *m = protocol_copyMethodDescriptionList(p, req, inst, &n);
        for (unsigned i = 0; i < n; i++) [out appendFormat:@" %@%s%s(%s)", req ? @"" : @"?", inst ? "-" : "+", sel_getName(m[i].name), m[i].types ?: ""];
        free(m);
    }
    unsigned pc = 0; Protocol * __unsafe_unretained *ps = protocol_copyProtocolList(p, &pc);
    for (unsigned i = 0; i < pc; i++) [out appendFormat:@" <%s>", protocol_getName(ps[i])];
    free(ps);
    DMLog(out);
}
// ccsizes: every module instance Control Center has made: its class, its 18 grid size classes (supportedGridSizeClasses, a bit mask) and its
// prototype layout size; and the grid size class its content view controller has now
static void DMCCProbeSizes(void) {
    id co = DMCall(objc_getClass("SBControlCenterCoordinator"), @"sharedInstance");
    id cc = DMCCPIvar(co, @"_embeddedDisplayControlCenterController");
    id vc = DMCCPIvar(cc, @"_viewController");
    id mgr = DMCCPIvar(vc, @"_moduleInstanceManager");
    NSArray *instances = [mgr respondsToSelector:NSSelectorFromString(@"moduleInstances")] ? DMCall(mgr, @"moduleInstances") : nil;
    if ([instances isKindOfClass:[NSSet class]]) instances = [(NSSet *)instances allObjects];
    if ([instances isKindOfClass:[NSDictionary class]]) instances = [(NSDictionary *)instances allValues];
    DMLog([NSString stringWithFormat:@"[ccsizes] manager %@: %lu instances", mgr ? NSStringFromClass([mgr class]) : @"none", (unsigned long)instances.count]);
    for (id inst in instances) {
        id meta = [inst respondsToSelector:NSSelectorFromString(@"metadata")] ? DMCall(inst, @"metadata") : nil;
        id mod = [inst respondsToSelector:NSSelectorFromString(@"module")] ? DMCall(inst, @"module") : nil;
        NSString *mid = [meta respondsToSelector:NSSelectorFromString(@"moduleIdentifier")] ? DMCall(meta, @"moduleIdentifier") : @"?";
        SEL sg = NSSelectorFromString(@"supportedGridSizeClasses");
        NSString *mask = [mod respondsToSelector:sg] ? [NSString stringWithFormat:@"0x%llx", (unsigned long long)((unsigned long (*)(id, SEL))objc_msgSend)(mod, sg)] : @"-";
        struct { unsigned long w, h; } proto = {0, 0};
        SEL ps = NSSelectorFromString(@"prototypeModuleSize");
        if ([inst respondsToSelector:ps]) {
            NSMethodSignature *sig = [inst methodSignatureForSelector:ps];
            if (sig.methodReturnLength == sizeof(proto)) {
                NSInvocation *iv = [NSInvocation invocationWithMethodSignature:sig]; iv.selector = ps; [iv invokeWithTarget:inst]; [iv getReturnValue:&proto];
            }
        }
        id cvc = [mod respondsToSelector:@selector(contentViewController)] ? [mod performSelector:@selector(contentViewController)] : nil;
        SEL gs = NSSelectorFromString(@"gridSizeClass");
        NSString *grid = [cvc respondsToSelector:gs] ? [NSString stringWithFormat:@"%ld", ((long (*)(id, SEL))objc_msgSend)(cvc, gs)] : @"-";
        DMLog([NSString stringWithFormat:@"[ccsizes] %@ (%@): supported %@, prototype %lux%lu, content %@ grid %@", mid, mod ? NSStringFromClass([mod class]) : @"-", mask, proto.w, proto.h, cvc ? NSStringFromClass([cvc class]) : @"-", grid]);
    }
}
// ccsettings: Control Center's module settings (CCUIModuleSettingsManager -moduleSettingsForModuleIdentifier:) for a few modules, ours among them
static void DMCCProbeSettings(void) {
    id co = DMCall(objc_getClass("SBControlCenterCoordinator"), @"sharedInstance");
    id vc = DMCCPIvar(DMCCPIvar(co, @"_embeddedDisplayControlCenterController"), @"_viewController");
    id sm = DMCCPIvar(vc, @"_moduleSettingsManager");
    SEL q = NSSelectorFromString(@"moduleSettingsForModuleIdentifier:");
    for (NSString *mid in @[@"com.besiktasliseba.macstatusbaranddock.ramcpu", @"com.apple.FocusUIModule", @"com.apple.control-center.FlashlightModule", @"jp.dcsyhi.cczetsu", @"com.apple.control-center.MuteModule"]) {
        id s = [sm respondsToSelector:q] ? ((id (*)(id, SEL, id))objc_msgSend)(sm, q, mid) : nil;
        id g = [s respondsToSelector:NSSelectorFromString(@"gridSizeClass")] ? DMCall(s, @"gridSizeClass") : nil;
        DMLog([NSString stringWithFormat:@"[ccsettings] %@: %@ grid %@ (%p) container %@", mid, s ? NSStringFromClass([s class]) : @"nil", g, (__bridge void *)g,
            [s respondsToSelector:NSSelectorFromString(@"moduleContainerBundleIdentifier")] ? DMCall(s, @"moduleContainerBundleIdentifier") : @"-"]);
    }
    void *sw = dlsym(RTLD_DEFAULT, "CCUIIconGridSizeClassSmallWide");
    DMLog([NSString stringWithFormat:@"[ccsettings] exported CCUIIconGridSizeClassSmallWide %@", sw ? [NSString stringWithFormat:@"%@ (%p)", *(__unsafe_unretained NSString **)sw, (__bridge void *)*(__unsafe_unretained NSString **)sw] : @"not found"]);
}
// ==== END SECTION: CCProbe.h ====
#endif

// ---- Today View from the status bar clock (2026-09-24) ----
// Tapping the time or date in our status bar (finger or pointer) brings the Today View (the widgets) down from the top of the screen, like
// macOS's Notification Center from its clock: the Cover Sheet is presented already turned to its Today page (-[CSCoverSheetViewController
// activateTodayViewWithCompletion:] first, then -[SBCoverSheetPresentationManager setCoverSheetPresented:animated:withCompletion:], so it slides
// down showing the widgets, over apps and windows alike). Tapping the clock again puts it away (so does the usual swipe up / Home gesture); when it
// goes away its page is turned back, so the ordinary pull-down from the top still shows notifications. The Home Screen's own Today View (a right
// swipe on the first page) is switched off at the same time (-[SBRootFolderController setLeadingCustomViewPageHidden:YES], the same thing the
// "Today View on Home Screen" option of iPadOS 15 changes; the same class exists on iPadOS 16). A swipe down from the right edge still opens
// Control Center only (nothing of that is touched). Settings > Mac Status Bar > Clock > Clock Opens Today View (on by default).
static BOOL gClockOpensToday = YES;
static BOOL gTodayOpenedByClock = NO;
static void DMApplyHomeScreenTodayPage(void) {
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    id rfc = DMCall(DMCall(ic, @"iconManager"), @"rootFolderController");
    SEL setHidden = NSSelectorFromString(@"setLeadingCustomViewPageHidden:"), isHidden = NSSelectorFromString(@"isLeadingCustomViewPageHidden");
    if (![rfc respondsToSelector:setHidden] || ![rfc respondsToSelector:isHidden]) {
        static BOOL told = NO;
        if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[today] no root folder controller to hide the Home Screen Today View on (icon manager %@, controller %@)", DMCall(ic, @"iconManager"), rfc]); }
        return;
    }
    BOOL now = ((BOOL (*)(id, SEL))objc_msgSend)(rfc, isHidden);
    // Only a page that is there is hidden. iPadOS 18.5 (A12Z) has no leading page at all (-[SBRootFolderView leadingCustomView] nil, no leading
    // custom view controllers: the Today View is the overlay there, as on 16), and then the page reads "not hidden" for good: Apple's
    // -[SBRootFolderView setLeadingCustomViewPageHidden:] returns before keeping the flag when it has no leading view, so we asked again every
    // 2.6 s for as long as SpringBoard ran. (No -leadingCustomView getter: asked as before.)
    id rfv = DMCall(rfc, @"rootFolderView");
    SEL lv = NSSelectorFromString(@"leadingCustomView");
    BOOL hasPage = ![rfv respondsToSelector:lv] || ((id (*)(id, SEL))objc_msgSend)(rfv, lv) != nil;
    { static BOOL told = NO; if (!told) { told = YES; SEL tv = NSSelectorFromString(@"isTodayViewPageHidden");
        DMLog([NSString stringWithFormat:@"[today] root folder controller %@: leading page hidden %d, today page hidden %d, leading page there %d", NSStringFromClass([rfc class]), now, [rfc respondsToSelector:tv] ? ((BOOL (*)(id, SEL))objc_msgSend)(rfc, tv) : -1, hasPage]); } }
    // Only a page WE hid is ever given back: on iPadOS 16 (and 15 without "Keep on Home Screen") the system itself keeps that page hidden (the
    // Today View is an overlay there, see the allowsHomeScreenOverlay hook), and asking for it back with the switch off never stuck -- we
    // re-asked every 2.6 s (iPad 2 cross-test).
    static BOOL weHid = NO;
    if (gClockOpensToday && !now && hasPage) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(rfc, setHidden, YES); weHid = YES;
        DMLog(@"[today] Home Screen Today View page hidden (the clock opens the Today View)");
    } else if (!gClockOpensToday && now && weHid) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(rfc, setHidden, NO); weHid = NO;
        DMLog(@"[today] Home Screen Today View page back");
    }
}
// ---- Notifications in the Today panel (2026-09-27) ----
// A "Notifications" box at the top of our Today panel (Settings > Status Bar > Clock > Notifications in Today View, on by default): the
// notifications iOS holds as delivered, the same ones the Cover Sheet's list holds (CSCoverSheetViewController > CSMainPageContentViewController >
// CSCombinedListViewController > NCNotificationStructuredListViewController > NCNotificationMasterList: its section lists' allNotificationRequests),
// in one flat list, newest first. They are read again when the panel opens and on every tick while it is open; nothing of ours is kept. The box is
// an arranged view at the top of the borrowed Today View's widget column (a UIStackView), so it scrolls with the widgets as one page and the
// widgets slide when it grows, shrinks, comes or goes; it leaves the column before the Today View is given back (DMTodayGiveBack). A row's tap runs
// the notification's default action, a swipe left (or Clear in the header, for all) asks iOS to clear it -- both through NCNotificationDispatcher,
// with the Cover Sheet's own destination (CSNotificationDispatcher), the way the Cover Sheet's list asks.
static BOOL gTodayNotifications = YES;
static const NSUInteger kTNCollapsedRows = 5;
static const CGFloat kTNHeaderH = 40.0, kTNMoreH = 40.0, kTNPad = 12.0, kTNIcon = 30.0;
@interface DMTNRow : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) id request;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, strong) UIView *slide;        // the row's content: the card that follows the finger
@property (nonatomic, strong) UIView *clearBack;    // the rounded Clear pill a partial swipe to the left shows (macOS's swipe action)
@property (nonatomic, strong) UIView *xButton;      // the round close mark a pointer shows at the top-left corner (macOS)
@property (nonatomic) CGFloat openOffset;           // 0, or where the card rests while its Clear pill is shown
@property (nonatomic, strong) UIView *card;         // the card's own face: none at rest (the list's look), shown while it moves off its place
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UIView *separator;
@property (nonatomic) BOOL leaving;
@end
@interface DMTNTarget : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
static UIView *gTNBox = nil;                 // (held while the panel is open)
static UIView *gTNBack = nil, *gTNHeader = nil, *gTNMore = nil;
static UILabel *gTNMoreLabel = nil;
static NSLayoutConstraint *gTNHeight = nil;
static NSMutableDictionary<NSString *, DMTNRow *> *gTNRows = nil;
static __weak UIStackView *gTNStack = nil;
static __weak UIView *gTNPanel = nil, *gTNToday = nil;
static CGFloat gTNMaxH = 0.0, gTNSkip = 0.0;
static BOOL gTNExpanded = NO, gTNBusy = NO, gTNAgain = NO, gTNKeepMore = NO;   // (gTNKeepMore: Show more/less keeps its row where the finger is)
static NSString *gTNSig = nil;
static __weak id gTNListVC = nil;   // the Cover Sheet's notification list controller (its Focus filter)
static NSMutableDictionary<NSString *, NSDate *> *gTNGone = nil;   // cleared by us: kept out for a moment while the list catches up
static NSString *DMTNStr(id o, NSString *k) { id v = DMCall(o, k); return ([v isKindOfClass:[NSString class]] && [(NSString *)v length]) ? v : nil; }
static NSMapTable *gTNInfo = nil;   // request (weak) -> its key, date, whether it is one of our test notifications, shown or not, when that was decided
static NSString *DMTNKeyFresh(id r) { return [NSString stringWithFormat:@"%@|%@", DMTNStr(r, @"sectionIdentifier") ?: @"", DMTNStr(r, @"notificationIdentifier") ?: [NSString stringWithFormat:@"%p", r]]; }
static NSString *DMTNKey(id r) { NSArray *i = [gTNInfo objectForKey:r]; return i ? i[0] : DMTNKeyFresh(r); }
static BOOL DMTNIsTest(id r) { return [DMTNStr(r, @"sectionIdentifier") isEqualToString:@"com.apple.Preferences"] && [DMTNStr(DMCall(r, @"content"), @"title") hasPrefix:@"MSB Test"]; }
static id DMTNGet(id o, NSString *k) {   // a getter, or the instance variable of that name when there is no getter
    if (!o) return nil;
    if ([o respondsToSelector:NSSelectorFromString(k)]) return DMCall(o, k);
    id v = nil; @try { v = [o valueForKey:k]; } @catch (id e) { v = nil; }
    return v;
}
static __weak id gTNMaster = nil;   // (found once: the Cover Sheet keeps it for SpringBoard's life)
static id DMTNMasterList(void) {
    id have = gTNMaster;
    if (have && gTNListVC) return have;
    id cs = DMCall(DMSBManager("SBCoverSheetPresentationManager"), @"coverSheetViewController");
    id list = DMTNGet(DMTNGet(DMTNGet(cs, @"mainPageContentViewController"), @"combinedListViewController"), @"structuredListViewController");
    gTNListVC = list;
    id ml = DMTNGet(list, @"masterList");
    // (iPadOS 18: NCNotificationMasterList is gone; the controller's -listModel is its successor, NCNotificationRootList, with the same section
    //  lists -- notificationSections, incomingSectionList, historySectionList, ... upcomingDigestSectionList)
    Class rl = objc_getClass("NCNotificationRootList");
    if (!ml && rl && [list respondsToSelector:NSSelectorFromString(@"listModel")]) { id m = DMCall(list, @"listModel"); if ([m isKindOfClass:rl]) ml = m; }
    gTNMaster = ml;
    return ml;
}
// Only real, delivered notifications (calls & special items): the call UI, media controls and Live Activities are not notification requests
// at all; what could still be in the lists is held out here -- a request that presents full screen (a ringing alarm or timer), one iOS does
// not deliver to the Notification Center / Lock Screen / Cover Sheet, one the list's own Focus filter hides, and a persistent one (it stays on
// the Lock Screen until acted on). Missed calls, time-sensitive and critical notifications are ordinary requests: shown like any other.
static BOOL DMTNShows(id r, id ml) {
    id o = DMCall(r, @"options");
    SEL fs = NSSelectorFromString(@"requestsFullScreenPresentation"), ps = NSSelectorFromString(@"lockScreenPersistence");
    if ([o respondsToSelector:fs] && ((BOOL (*)(id, SEL))objc_msgSend)(o, fs)) return NO;
    if ([o respondsToSelector:ps] && ((unsigned long long (*)(id, SEL))objc_msgSend)(o, ps) != 0) return NO;
    NSSet *d = DMCall(r, @"requestDestinations");
    if ([d isKindOfClass:[NSSet class]] && d.count && ![d containsObject:@"BulletinDestinationNotificationCenter"] && ![d containsObject:@"BulletinDestinationLockScreen"] && ![d containsObject:@"BulletinDestinationCoverSheet"]) return NO;
    SEL filt = NSSelectorFromString(@"notificationMasterList:shouldFilterNotificationRequest:");
    SEL filt18 = NSSelectorFromString(@"notificationRootList:shouldFilterNotificationRequest:");   // (iPadOS 18's name: the root list's delegate call -- 18.5 asks its own delegate, the Focus)
    if ([gTNListVC respondsToSelector:filt]) { if (((BOOL (*)(id, SEL, id, id))objc_msgSend)(gTNListVC, filt, ml, r)) return NO; }
    else if (ml && [gTNListVC respondsToSelector:filt18] && DMSMSigOK(gTNListVC, filt18, DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL), "notificationRootList:shouldFilterNotificationRequest:")
             && ((BOOL (*)(id, SEL, id, id))objc_msgSend)(gTNListVC, filt18, ml, r)) return NO;
    return YES;
}
// (the requests are immutable -- a change is a new request -- so what is read from one is kept with it: each tick only looks it up. Whether it
// is shown is decided again after 5 s: a Focus change can change it.)
static NSArray *DMTNInfoFor(id r, id ml, NSDate *now) {
    if (!gTNInfo) gTNInfo = [NSMapTable weakToStrongObjectsMapTable];
    NSArray *i = [gTNInfo objectForKey:r];
    if (i && [now timeIntervalSinceDate:i[4]] < 5.0) return i;
    NSDate *d = DMCall(r, @"timestamp");
    i = @[i ? i[0] : DMTNKeyFresh(r), [d isKindOfClass:[NSDate class]] ? d : [NSDate distantPast], @(DMTNIsTest(r)), @(DMTNShows(r, ml)), now];
    [gTNInfo setObject:i forKey:r];
    return i;
}
// THE SOURCE: the delivered notifications themselves, as SpringBoard's notification source holds them -- NCBulletinNotificationSource (the
// bridge between the bulletin server and NCNotificationDispatcher; SpringBoard -notificationDispatcher -notificationSource) keeps every delivered
// bulletin's notification request in -uuidsToRequests until the bulletin is withdrawn or cleared, on iOS 15 and 16 alike. It is what the Cover
// Sheet, Notification Center and banners are all fed from, so what a Lock Screen tweak does to the Cover Sheet's own list (a grouping tweak takes
// the requests out of it) does not change it, and it is complete from SpringBoard's start (Notification Center need not have been opened). The
// dictionary lives on the source's own queue: it is copied there (asynchronously: nothing waits on that queue) and the copy is used on the main
// thread. Without it (another iOS), the Cover Sheet's list is read as before.
static NSArray *gTNSnap = nil;          // the last copy of the source's requests (nil: no source here / not read yet)
static BOOL gTNFetching = NO, gTNFetchAgain = NO, gTNNoSource = NO;
static void DMTNRefresh(BOOL animated);
static id DMTNSource(dispatch_queue_t *queue) {
    id src = DMCall(DMCall([UIApplication sharedApplication], @"notificationDispatcher"), @"notificationSource");
    if (!src || ![src respondsToSelector:NSSelectorFromString(@"uuidsToRequests")]) return nil;
    Ivar qi = class_getInstanceVariable([src class], "_queue");
    id q = qi ? object_getIvar(src, qi) : nil;
    if (!q) return nil;
    if (queue) *queue = (dispatch_queue_t)q;
    return src;
}
static void DMTNFetch(void) {   // (main thread) a fresh copy of the source's requests; the box follows when it comes
    if (gTNFetching) { gTNFetchAgain = YES; return; }
    dispatch_queue_t q = NULL;
    id src = DMTNSource(&q);
    if (!src) {
        if (!gTNNoSource) { gTNNoSource = YES; gTNSnap = nil; DMLog(@"[tn] SpringBoard's notification source not found here: the Cover Sheet's list is read instead"); }
        DMTNRefresh(YES);
        return;
    }
    gTNFetching = YES;
    dispatch_async(q, ^{
        NSArray *vals = nil;
        @try { id d = ((id (*)(id, SEL))objc_msgSend)(src, NSSelectorFromString(@"uuidsToRequests")); if ([d isKindOfClass:[NSDictionary class]]) vals = [[(NSDictionary *)d allValues] copy]; }
        @catch (NSException *e) { vals = nil; }
        dispatch_async(dispatch_get_main_queue(), ^{
            gTNFetching = NO;
            static int told = -1;
            if (told != (vals != nil)) { told = (vals != nil); DMLog([NSString stringWithFormat:@"[tn] notification source %@", vals ? @"read (the delivered notifications)" : @"NOT readable: the Cover Sheet's list is read instead"]); }
            gTNSnap = vals;
            if (gTNFetchAgain) { gTNFetchAgain = NO; DMTNFetch(); return; }
            DMTNRefresh(YES);
        });
    });
}
static NSArray *DMTNRequests(void) {
    id ml = DMTNMasterList();
    static int told = -1;
    if (told != (ml != nil)) { told = (ml != nil); DMLog([NSString stringWithFormat:@"[tn] the Cover Sheet's notification list %@", ml ? @"found" : @"NOT found"]); }
    if (!ml && !gTNSnap) return @[];
    NSMutableArray *lists = [NSMutableArray array];
    if (gTNSnap) [lists addObject:gTNSnap];
    else {
        id secs = DMCall(ml, @"notificationSections");
        if ([secs isKindOfClass:[NSArray class]]) [lists addObjectsFromArray:secs];
        for (NSString *k in @[@"prominentIncomingSectionList", @"incomingSectionList", @"historySectionList", @"missedSectionList", @"persistentSectionList", @"highlightedSectionList"]) {
            id l = DMCall(ml, k);
            if (l && ![lists containsObject:l]) [lists addObject:l];
        }
    }
    NSMutableSet *skip = [NSMutableSet set];   // (not delivered yet: a scheduled summary still to come -- known from the Cover Sheet's list, when it has one)
    for (NSString *k in @[@"upcomingDigestSectionList", @"upcomingMissedSectionList"]) {
        id l = DMCall(ml, k);
        if (!l) continue;
        [lists removeObjectIdenticalTo:l];
        NSArray *rs = DMCall(l, @"allNotificationRequests");
        if ([rs isKindOfClass:[NSArray class]]) for (id r in rs) [skip addObject:DMTNKey(r)];
    }
    NSDate *now = [NSDate date];
    for (NSString *k in gTNGone.allKeys) if (fabs([now timeIntervalSinceDate:gTNGone[k]]) > 4.0) [gTNGone removeObjectForKey:k];   // (fabs: the clock set back since, 699)
    BOOL testOnly = DMTestFlag("/tmp/msb-tn-testonly");   // (tests: only our own test notifications, never the owner's)
    NSMutableDictionary *byKey = [NSMutableDictionary dictionary];
    for (id l in lists) {
        NSArray *rs = [l isKindOfClass:[NSArray class]] ? l : DMCall(l, @"allNotificationRequests");
        if (![rs isKindOfClass:[NSArray class]]) continue;
        for (id r in rs) {
            NSArray *info = DMTNInfoFor(r, ml, now);
            NSString *k = info[0];
            if (byKey[k] || [skip containsObject:k] || gTNGone[k]) continue;
            if (testOnly && ![info[2] boolValue]) continue;
            if (![info[3] boolValue]) continue;
            byKey[k] = r;
        }
    }
    return [byKey.allValues sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
        NSDate *da = [gTNInfo objectForKey:a][1] ?: [NSDate distantPast], *db = [gTNInfo objectForKey:b][1] ?: [NSDate distantPast];
        return [db compare:da];
    }];
}
static BOOL DMTNHidesPreview(id r) {   // Settings > Notifications > Show Previews (and the app's own): 0 always, 1 when unlocked (our panel opens unlocked only), 2 never
    id opts = DMCall(r, @"options");
    SEL s = NSSelectorFromString(@"contentPreviewSetting");
    return [opts respondsToSelector:s] && ((unsigned long long (*)(id, SEL))objc_msgSend)(opts, s) == 2;
}
static NSString *DMTNAgo(NSDate *d) {
    if (![d isKindOfClass:[NSDate class]]) return @"";
    NSTimeInterval s = -[d timeIntervalSinceNow];
    if (s < 60.0) return @"now";
    if (s < 3600.0) return [NSString stringWithFormat:@"%dm ago", (int)(s / 60.0)];
    if (s < 86400.0) return [NSString stringWithFormat:@"%dh ago", (int)(s / 3600.0)];
    NSCalendar *cal = [NSCalendar currentCalendar];
    if ([cal isDateInYesterday:d]) return @"Yesterday";
    static NSDateFormatter *f; if (!f) { f = [NSDateFormatter new]; [f setLocalizedDateFormatFromTemplate:@"dMMM"]; }
    return [f stringFromDate:d];
}
static id DMTNDispatcher(void) { return DMCall(DMCall([UIApplication sharedApplication], @"notificationDispatcher"), @"dispatcher"); }
static id DMTNDestination(id disp) {   // the Cover Sheet's own destination (what its list is to the dispatcher)
    NSDictionary *d = DMCall(DMCall(disp, @"destinationsRegistry"), @"destinations");
    if (![d isKindOfClass:[NSDictionary class]]) return nil;
    for (id x in d.allValues) if ([NSStringFromClass([x class]) isEqualToString:@"CSNotificationDispatcher"]) return x;
    for (id x in d.allValues) if ([NSStringFromClass([x class]) isEqualToString:@"SBNotificationCenterDestination"]) return x;   // (no Cover Sheet destination: Notification Center's)
    return nil;
}
static void DMTNRefresh(BOOL animated);
static void DMTNClear(NSArray *reqs, NSString *why) {
    if (!reqs.count) return;
    id disp = DMTNDispatcher(), dest = DMTNDestination(disp);
    SEL s = NSSelectorFromString(@"destination:requestsClearingNotificationRequests:");
    if (!dest || ![disp respondsToSelector:s]) { DMLog([NSString stringWithFormat:@"[tn] cannot clear here (dispatcher %@, destination %@)", NSStringFromClass([disp class]), NSStringFromClass([dest class])]); return; }
    if (!gTNGone) gTNGone = [NSMutableDictionary dictionary];
    for (id r in reqs) gTNGone[DMTNKey(r)] = [NSDate date];
    @try { ((void (*)(id, SEL, id, id))objc_msgSend)(disp, s, dest, [NSSet setWithArray:reqs]); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[tn] clearing refused (%@)", e.reason]); }
    DMLog([NSString stringWithFormat:@"[tn] %@: %lu notification(s) cleared", why, (unsigned long)reqs.count]);
    DMTNRefresh(YES);
}
static void DMTNOpen(id r) {
    id disp = DMTNDispatcher(), dest = DMTNDestination(disp), action = DMCall(r, @"defaultAction");
    SEL s = NSSelectorFromString(@"destination:executeAction:forNotificationRequest:requestAuthentication:withParameters:completion:");
    BOOL ran = NO;
    if (action && dest && [disp respondsToSelector:s]) {
        @try { ((void (*)(id, SEL, id, id, id, BOOL, id, id))objc_msgSend)(disp, s, dest, action, r, NO, @{}, nil); ran = YES; }
        @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[tn] the default action was refused (%@)", e.reason]); }
    }
    if (!ran) {   // (no action of its own, or no dispatcher: the app opens)
        NSString *b = DMTNStr(r, @"sectionIdentifier");
        SEL l = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
        if (b && [[UIApplication sharedApplication] respondsToSelector:l]) ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)([UIApplication sharedApplication], l, b, NO);
    }
    DMLog([NSString stringWithFormat:@"[tn] row tapped: %@%@", ran ? @"its default action run" : @"its app opened", DMTNIsTest(r) ? [@" -- " stringByAppendingString:DMTNStr(DMCall(r, @"content"), @"title")] : @""]);
    DMCloseOverlay();
}
// The box's look is the widgets' own: their material (copied from the one behind the widget column, MTMaterialView's recipe and configuration)
// and their corner radius.
static CGFloat gTNRadius = 20.0;
static UIView *DMTNPlatter(UIStackView *column) {
    UIView *src = nil;
    for (UIView *list in column.arrangedSubviews) if ([list isKindOfClass:objc_getClass("SBIconListView")])
        for (UIView *u in list.subviews) if ([NSStringFromClass([u class]) isEqualToString:@"MTMaterialView"]) { src = u; break; }
    for (UIView *list in column.arrangedSubviews) if ([list isKindOfClass:objc_getClass("SBIconListView")]) {   // (a widget's corner radius)
        NSMutableArray *st = [NSMutableArray arrayWithArray:list.subviews]; int n = 0;
        while (st.count && n++ < 200) {
            UIView *u = st.firstObject; [st removeObjectAtIndex:0];
            if ([u isKindOfClass:objc_getClass("SBIconView")] || [u.superview isKindOfClass:objc_getClass("SBIconView")] || u.layer.cornerRadius > 4.0) {
                if (u.layer.cornerRadius > 4.0 && u.bounds.size.width > 60.0) { gTNRadius = u.layer.cornerRadius; st = nil; break; }
            }
            [st addObjectsFromArray:u.subviews];
        }
    }
    UIView *bg = nil;
    Class mt = objc_getClass("MTMaterialView");
    SEL make = NSSelectorFromString(@"materialViewWithRecipe:"), makeNamed = NSSelectorFromString(@"materialViewWithRecipeNamed:"), rs = NSSelectorFromString(@"recipe");
    NSString *name = DMTNStr(src, @"recipeName");
    long long recipe = [src respondsToSelector:rs] ? ((long long (*)(id, SEL))objc_msgSend)(src, rs) : 0;
    @try {
        if (src && recipe > 0 && [mt respondsToSelector:make]) bg = ((id (*)(id, SEL, long long))objc_msgSend)(mt, make, recipe);
        else if (src && name && [mt respondsToSelector:makeNamed]) bg = ((id (*)(id, SEL, id))objc_msgSend)(mt, makeNamed, name);
    } @catch (id e) { bg = nil; }
    { static BOOL told = NO; if (!told && src) { told = YES; DMLog([NSString stringWithFormat:@"[tn] the widgets' material: recipe %lld, name %@, mask %d, alpha %.2f -> %@; corners %.1f", recipe, name, src.layer.mask != nil || src.maskView != nil, src.alpha, NSStringFromClass([bg class]), gTNRadius]); } }
    if (![bg isKindOfClass:[UIView class]]) {
        bg = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
        static BOOL told = NO; if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[tn] box material: a system material (the widgets' was not found: %@), corners %.1f", NSStringFromClass([src class]), gTNRadius]); }
    }
    bg.userInteractionEnabled = NO;
    return bg;
}
static UILabel *DMTNLabel(CGFloat size, UIFontWeight w, UIColor *c) {
    UILabel *l = [UILabel new]; l.font = [UIFont systemFontOfSize:size weight:w]; l.textColor = c; l.lineBreakMode = NSLineBreakByTruncatingTail;
    return l;
}
static NSString *DMTNAppName(NSString *bundle) {
    id app = [DMCall(objc_getClass("SBApplicationController"), @"sharedInstance") respondsToSelector:NSSelectorFromString(@"applicationWithBundleIdentifier:")] ?
        ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bundle) : nil;
    return DMTNStr(app, @"displayName") ?: bundle;
}
static DMTNRow *DMTNMakeRow(id r, CGFloat W) {
    id content = DMCall(r, @"content");
    NSString *bundle = DMTNStr(r, @"sectionIdentifier") ?: @"";
    NSString *app = DMTNStr(content, @"header") ?: DMTNAppName(bundle);
    BOOL hidden = DMTNHidesPreview(r);
    // Title and subtitle both, as iOS shows them (a WhatsApp group: the group in one, the sender in the other -- with only the title it looked like
    // a direct message): "title · subtitle" on the top line.
    NSString *title = nil;
    if (!hidden) {
        NSString *t = DMTNStr(content, @"title"), *st = DMTNStr(content, @"subtitle");
        title = (t.length && st.length && ![t isEqualToString:st]) ? [NSString stringWithFormat:@"%@ · %@", t, st] : (t.length ? t : st);
    }
    NSString *body = hidden ? @"Notification" : DMTNStr(content, @"message");
    if (!title && !body) body = @"Notification";
    id icon = DMCall(content, @"icon");
    if (![icon isKindOfClass:[UIImage class]]) { NSArray *icons = DMCall(content, @"icons"); icon = [icons isKindOfClass:[NSArray class]] ? icons.firstObject : nil; }
    if (![icon isKindOfClass:[UIImage class]]) icon = DMAppIcon(bundle);
    DMTNRow *row = [[DMTNRow alloc] initWithFrame:CGRectMake(0, 0, W, 60)];
    row.request = r; row.key = DMTNKey(r); row.date = DMCall(r, @"timestamp");
    row.clipsToBounds = YES;
    // (clearing as on a Mac -- KT, 24 Oct: the card follows the finger over a background that stays put, no table-cell red; a partial swipe to the
    //  left shows one rounded Clear pill in our menus' look, a pointer shows a round close mark at the card's top-left corner)
    UILabel *cl = DMTNLabel(13, UIFontWeightSemibold, [UIColor labelColor]); cl.text = @"Clear"; [cl sizeToFit];
    CGFloat pw = ceil(cl.bounds.size.width) + 28.0, ph = 30.0;
    UIView *back = [[UIView alloc] initWithFrame:CGRectMake(W - kTNPad - pw, 0, pw, ph)];
    back.backgroundColor = [UIColor tertiarySystemFillColor]; back.layer.cornerRadius = ph / 2.0; back.layer.cornerCurve = kCACornerCurveContinuous;
    back.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    back.alpha = 0.0; back.isAccessibilityElement = NO;
    cl.frame = back.bounds; cl.textAlignment = NSTextAlignmentCenter; cl.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [back addSubview:cl];
    [back addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"pillTap:")]];
    [row addSubview:back]; row.clearBack = back;
    UIView *slide = [[UIView alloc] initWithFrame:row.bounds]; slide.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [row addSubview:slide]; row.slide = slide;
    {   // (moved off its place the row is a card of its own, over the pill: the pill shows only where the card has uncovered it)
        UIView *card = [[UIView alloc] initWithFrame:CGRectInset(slide.bounds, 6.0, 3.0)];
        card.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        card.backgroundColor = [[UIColor systemBackgroundColor] colorWithAlphaComponent:0.92];
        card.layer.cornerRadius = 12.0; card.layer.cornerCurve = kCACornerCurveContinuous;
        card.layer.shadowColor = [UIColor blackColor].CGColor; card.layer.shadowOpacity = 0.12; card.layer.shadowRadius = 8.0; card.layer.shadowOffset = CGSizeMake(0, 2);
        card.alpha = 0.0; card.userInteractionEnabled = NO;
        [slide addSubview:card]; row.card = card;
    }
    CGFloat x0 = kTNPad + kTNIcon + 10.0, tw = W - x0 - kTNPad, y = 10.0;
    UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(kTNPad, 11.0, kTNIcon, kTNIcon)];
    iv.accessibilityIgnoresInvertColors = YES;
    iv.image = icon; iv.contentMode = UIViewContentModeScaleAspectFit; MSBDAppIconClipLayer(iv.layer, kTNIcon, 7.0);   // (the stock corner, or the icon theme engine's shape: common/AppIconClip.h)
    [slide addSubview:iv];
    UILabel *tl = DMTNLabel(12, UIFontWeightRegular, [UIColor secondaryLabelColor]); tl.text = DMTNAgo(row.date); [tl sizeToFit];
    CGFloat tlw = MIN(tl.bounds.size.width + 2.0, tw * 0.45);
    tl.frame = CGRectMake(W - kTNPad - tlw, y, tlw, 16.0); tl.textAlignment = NSTextAlignmentRight;
    [slide addSubview:tl]; row.timeLabel = tl;
    UILabel *al = DMTNLabel(12, UIFontWeightMedium, [UIColor secondaryLabelColor]); al.text = app;
    al.frame = CGRectMake(x0, y, tw - tlw - 6.0, 16.0);
    [slide addSubview:al];
    y += 17.0;
    if (title) {
        UILabel *ttl = DMTNLabel(14, UIFontWeightSemibold, [UIColor labelColor]); ttl.text = title;
        ttl.frame = CGRectMake(x0, y, tw, 18.0); [slide addSubview:ttl]; y += 18.0;
    }
    if (body) {
        UILabel *bl = DMTNLabel(14, UIFontWeightRegular, title ? [UIColor secondaryLabelColor] : [UIColor labelColor]); bl.text = body; bl.numberOfLines = 2;
        CGFloat h = MIN(ceil([bl sizeThatFits:CGSizeMake(tw, CGFLOAT_MAX)].height), ceil(bl.font.lineHeight * 2.0) + 1.0);
        bl.frame = CGRectMake(x0, y, tw, MAX(18.0, h)); [slide addSubview:bl]; y += MAX(18.0, h);
    }
    CGFloat h = MAX(y + 10.0, 11.0 + kTNIcon + 11.0);
    row.frame = CGRectMake(0, 0, W, h);
    row.card.frame = CGRectInset(CGRectMake(0, 0, W, h), 6.0, 3.0);
    row.card.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:row.card.bounds cornerRadius:12.0].CGPath;
    back.center = CGPointMake(back.center.x, h / 2.0);
    {   // the pointer's close mark (hidden until a pointer hovers the card; a click clears it)
        UIButton *x = [UIButton buttonWithType:UIButtonTypeCustom];
        x.frame = CGRectMake(4.0, 4.0, 20.0, 20.0);
        x.backgroundColor = [UIColor secondarySystemBackgroundColor]; x.layer.cornerRadius = 10.0;
        CGFloat tnHair = MSBDPixelHairline(MSBDScreenScaleForView(gTNBox ?: gTNToday));
        x.layer.borderWidth = tnHair; x.layer.borderColor = [UIColor separatorColor].CGColor;
        UIImageSymbolConfiguration *xc = [UIImageSymbolConfiguration configurationWithPointSize:8.0 weight:UIImageSymbolWeightBold];
        [x setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:xc] forState:UIControlStateNormal];
        x.tintColor = [UIColor secondaryLabelColor]; x.alpha = 0.0; x.accessibilityLabel = @"Clear";
        [x addTarget:[DMTNTarget shared] action:NSSelectorFromString(@"xTap:") forControlEvents:UIControlEventTouchUpInside];
        [slide addSubview:x]; row.xButton = x;
        UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"rowHover:")];
        [row addGestureRecognizer:hover];
    }
    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(kTNPad, 0, W - 2.0 * kTNPad, MSBDPixelHairline(MSBDScreenScaleForView(gTNBox ?: gTNToday)))];
    sep.backgroundColor = [UIColor separatorColor]; sep.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [row addSubview:sep]; row.separator = sep;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"rowTap:")];
    [row addGestureRecognizer:tap];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"rowPan:")];
    pan.delegate = row; [row addGestureRecognizer:pan];
    row.accessibilityLabel = MSBDAXJoin(@[app ?: @"", title ?: @"", body ?: @""]);   // (the row as one element: what it shows; its age is the value -- 1.3.7)
    return row;
}
// The box fits the widget column's new height into the panel (at most the room it had when it opened); called inside the animations, so the
// panel's edge moves with the widgets.
static void DMTNFitPanel(void) {
    UIView *panel = gTNPanel, *v = gTNToday; UIStackView *col = gTNStack;
    if (!panel || !v || !col) return;
    [v layoutIfNeeded];
    CGFloat want = col.bounds.size.height + 24.0;
    CGRect pf = panel.frame; pf.size.height = MIN(gTNMaxH, MAX(120.0, want));
    if (fabs(pf.size.height - panel.frame.size.height) < 0.5) return;
    panel.frame = pf;
    if (!(v.autoresizingMask & UIViewAutoresizingFlexibleHeight)) { CGRect vf = v.frame; vf.size.height = pf.size.height + gTNSkip; v.frame = vf; }
    [v layoutIfNeeded];
}
static void DMTNRefresh(BOOL animated) {
    UIView *box = gTNBox;
    if (!box) return;
    if (gTNBusy) { gTNAgain = YES; return; }
    CFTimeInterval tr0 = CACurrentMediaTime();
    NSArray *reqs = gTodayNotifications ? DMTNRequests() : @[];
    if (DMTestFlag("/tmp/msb-tn-prof")) { static double sum = 0; static int n = 0; sum += CACurrentMediaTime() - tr0; if (++n == 40) { DMLog([NSString stringWithFormat:@"[tn] reading the list: %.2f ms each", sum / n * 1000.0]); sum = 0; n = 0; } }
    NSMutableArray *keys = [NSMutableArray array];
    for (id r in reqs) [keys addObject:DMTNKey(r)];
    NSString *sig = [NSString stringWithFormat:@"%d|%@", gTNExpanded && reqs.count > kTNCollapsedRows, [keys componentsJoinedByString:@","]];
    for (DMTNRow *row in gTNRows.allValues) { NSString *t = DMTNAgo(row.date); if (![row.timeLabel.text isEqualToString:t]) row.timeLabel.text = t; }
    if ([sig isEqualToString:gTNSig]) return;
    BOOL first = gTNSig == nil;
    gTNSig = sig;
    CGFloat W = box.bounds.size.width > 100.0 ? box.bounds.size.width : gTNStack.bounds.size.width;
    if (reqs.count <= kTNCollapsedRows) gTNExpanded = NO;   // (the newest 5; more behind "Show N more")
    NSUInteger shown = gTNExpanded ? reqs.count : MIN(reqs.count, kTNCollapsedRows);
    NSMutableDictionary *next = [NSMutableDictionary dictionary];
    NSMutableArray *fresh = [NSMutableArray array], *order = [NSMutableArray array];
    for (NSUInteger i = 0; i < shown; i++) {
        id r = reqs[i]; NSString *k = keys[i];
        DMTNRow *row = gTNRows[k];
        if (!row || row.leaving) { row = DMTNMakeRow(r, W); [fresh addObject:row]; }
        next[k] = row; [order addObject:row];
    }
    NSMutableArray *gone = [NSMutableArray array];
    for (NSString *k in gTNRows) if (!next[k]) [gone addObject:gTNRows[k]];
    gTNRows = next;
    CGFloat y = kTNHeaderH;
    NSMutableArray *frames = [NSMutableArray array];
    for (DMTNRow *row in order) { [frames addObject:[NSValue valueWithCGRect:CGRectMake(0, y, W, row.bounds.size.height)]]; y += row.bounds.size.height; }
    BOOL more = reqs.count > kTNCollapsedRows;
    gTNMoreLabel.text = gTNExpanded ? @"Show less" : [NSString stringWithFormat:@"Show %lu more", (unsigned long)(reqs.count - shown)];
    CGRect moreFrame = CGRectMake(0, y, W, kTNMoreH);
    CGFloat H = y + (more ? kTNMoreH : 0.0) + 4.0;
    BOOL show = reqs.count > 0, wasShown = !box.hidden;
    UIScrollView *list = [gTNStack.superview isKindOfClass:[UIScrollView class]] ? (UIScrollView *)gTNStack.superview : nil;
    CGFloat newOffset = NAN;
    if (gTNKeepMore && list && more) {   // (the list moves by what the box lost or gained above that row, within its range)
        CGFloat was = [gTNMore convertPoint:CGPointZero toView:list].y, will = [box convertPoint:moreFrame.origin toView:list].y;
        CGFloat top = -list.adjustedContentInset.top, grow = H - box.bounds.size.height;
        CGFloat maxY = MAX(top, list.contentSize.height + grow + list.adjustedContentInset.bottom - list.bounds.size.height);
        newOffset = MIN(MAX(list.contentOffset.y - (was - will), top), maxY);
    }
    gTNKeepMore = NO;
    for (DMTNRow *row in fresh) {   // (new rows start where they will be, clear)
        NSUInteger i = [order indexOfObjectIdenticalTo:row];
        row.frame = [frames[i] CGRectValue]; row.alpha = 0.0; [box addSubview:row];
    }
    if (!wasShown || first) { gTNMore.frame = moreFrame; gTNMore.alpha = more ? 1.0 : 0.0; }
    void (^apply)(void) = ^{
        for (NSUInteger i = 0; i < order.count; i++) { DMTNRow *row = order[i]; row.frame = [frames[i] CGRectValue]; row.alpha = 1.0; row.separator.alpha = 1.0; }
        for (DMTNRow *row in gone) row.alpha = 0.0;
        gTNMore.frame = moreFrame; gTNMore.alpha = more ? 1.0 : 0.0; gTNMore.userInteractionEnabled = more;
        if (show) { gTNHeight.constant = H; box.hidden = NO; box.alpha = 1.0; }
        else { box.hidden = YES; box.alpha = 0.0; }
        DMTNFitPanel();
        if (!isnan(newOffset)) list.contentOffset = CGPointMake(list.contentOffset.x, newOffset);
    };
    void (^done)(BOOL) = ^(BOOL f) {
        for (DMTNRow *row in gone) [row removeFromSuperview];
        UIView *v = gTNToday; v.userInteractionEnabled = YES;
        gTNBusy = NO;
        if (gTNAgain) { gTNAgain = NO; dispatch_async(dispatch_get_main_queue(), ^{ DMTNRefresh(YES); }); }   // (anything that changed meanwhile, animated too)
    };
    DMLog([NSString stringWithFormat:@"[tn] %lu notification(s), %lu shown%@ (%lu new, %lu gone): box %@", (unsigned long)reqs.count, (unsigned long)shown, more ? (gTNExpanded ? @", expanded" : @", collapsed") : @"", (unsigned long)fresh.count, (unsigned long)gone.count, show ? [NSString stringWithFormat:@"%.0f pt", H] : @"hidden"]);
    if (!animated || first) {
        [UIView performWithoutAnimation:^{ apply(); [gTNToday layoutIfNeeded]; }];
        done(YES);
        return;
    }
    if (show && !wasShown) { [UIView performWithoutAnimation:^{ gTNHeight.constant = H; box.alpha = 0.0; }]; }
    gTNBusy = YES;
    gTNToday.userInteractionEnabled = NO;   // (no taps on a widget or row while they move)
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[tn] animating (reduce motion %d, inside an animation %d)", MSBReduceMotion(), [UIView inheritedAnimationDuration] > 0.0]);
    // (a spring, as macOS closes up its list: the rows below a cleared card and the widgets under the box move together; Reduce Motion: a fade)
    MSBAnimate(0.55, 0.0, 0.9, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionOverrideInheritedDuration | UIViewAnimationOptionOverrideInheritedCurve, ^{ apply(); [gTNToday layoutIfNeeded]; }, done);
}
static UIView *DMTNMakeBox(UIStackView *column, CGFloat W) {
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, 100)];
    box.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *bg = DMTNPlatter(column);
    box.layer.cornerRadius = gTNRadius; box.layer.cornerCurve = kCACornerCurveContinuous; box.clipsToBounds = YES;
    bg.frame = box.bounds; bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [box addSubview:bg]; gTNBack = bg;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, kTNHeaderH)]; header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UILabel *hl = DMTNLabel(15, UIFontWeightSemibold, [UIColor labelColor]); hl.text = @"Notifications";
    hl.accessibilityTraits = UIAccessibilityTraitHeader;   // (1.3.7, audit M-3: a heading; Clear and Show more read as buttons)
    hl.frame = CGRectMake(kTNPad, 0, W - 2.0 * kTNPad - 70.0, kTNHeaderH); [header addSubview:hl];
    UIView *clear = [[UIView alloc] initWithFrame:CGRectMake(W - 76.0, 0, 76.0, kTNHeaderH)]; clear.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    UILabel *cl = DMTNLabel(14, UIFontWeightMedium, [UIColor secondaryLabelColor]); cl.text = @"Clear"; cl.textAlignment = NSTextAlignmentRight;
    cl.accessibilityTraits = UIAccessibilityTraitButton; cl.accessibilityHint = @"Clears all notifications.";
    cl.frame = CGRectMake(0, 0, 76.0 - kTNPad, kTNHeaderH); [clear addSubview:cl];
    [clear addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"clearAll:")]];
    [header addSubview:clear];
    [box addSubview:header]; gTNHeader = header;
    UIView *more = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, kTNMoreH)]; more.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(kTNPad, 0, W - 2.0 * kTNPad, MSBDPixelHairline(MSBDScreenScaleForView(column)))];
    sep.backgroundColor = [UIColor separatorColor]; sep.autoresizingMask = UIViewAutoresizingFlexibleWidth; [more addSubview:sep];
    UILabel *ml = DMTNLabel(14, UIFontWeightMedium, [UIColor systemBlueColor]); ml.frame = CGRectMake(kTNPad, 0, W - 2.0 * kTNPad, kTNMoreH);
    ml.accessibilityTraits = UIAccessibilityTraitButton;
    [more addSubview:ml]; gTNMoreLabel = ml;
    [more addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:[DMTNTarget shared] action:NSSelectorFromString(@"moreTap:")]];
    more.alpha = 0.0;
    [box addSubview:more]; gTNMore = more;
    gTNHeight = [box.heightAnchor constraintEqualToConstant:100.0];
    gTNHeight.priority = 999; gTNHeight.active = YES;
    return box;
}
// The source is copied only when something changed -- every delivered, changed, withdrawn or cleared notification goes through
// NCNotificationDispatcher's post/modify/withdraw (and the Cover Sheet's list's insert/modify/remove, where it has one) -- and every 2 s while the
// panel is open anyway (the times, a Focus change). Kept up to date while the panel is closed too (only on a change: a copy costs well under
// 1 ms), so the box is right the moment the panel opens. Without the hooks (another iOS), the panel's tick reads it every 2 s and at once when
// the panel opens.
static BOOL gTNDirty = YES, gTNHooked = NO, gTNSoon = NO;
static void DMTNChanged(void) {   // (any thread) a notification came, changed or went: a fresh copy shortly (a burst -- a respring's -- is one copy)
    gTNDirty = YES;
    if (gTNSoon) return;
    gTNSoon = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gTNSoon = NO;
        if (!gTodayNotifications || !gTNDirty) return;
        gTNDirty = NO;
        DMTNFetch();
    });
}
%group DMTNWatch
%hook NCNotificationMasterList
- (void)insertNotificationRequest:(id)r {
    %orig;
    DMTNChanged();
}
- (void)removeNotificationRequest:(id)r {
    %orig;
    DMTNChanged();
}
- (void)modifyNotificationRequest:(id)r {
    %orig;
    DMTNChanged();
}
%end
%end
%group DMTNDispatch
%hook NCNotificationDispatcher
- (void)postNotificationWithRequest:(id)r {
    %orig;
    DMTNChanged();
}
- (void)modifyNotificationWithRequest:(id)r {
    %orig;
    DMTNChanged();
}
- (void)withdrawNotificationWithRequest:(id)r {
    %orig;
    DMTNChanged();
}
%end
%end
static BOOL DMTNHas(Class c, NSArray *names) {
    for (NSString *m in names) { Method x = c ? class_getInstanceMethod(c, NSSelectorFromString(m)) : NULL; if (!x || method_getNumberOfArguments(x) != 3) return NO; }
    return c != nil;
}
static void DMTNWatchInit(void) {
    BOOL list = DMTNHas(objc_getClass("NCNotificationMasterList"), @[@"insertNotificationRequest:", @"removeNotificationRequest:", @"modifyNotificationRequest:"]);
    BOOL disp = DMTNHas(objc_getClass("NCNotificationDispatcher"), @[@"postNotificationWithRequest:", @"modifyNotificationWithRequest:", @"withdrawNotificationWithRequest:"]);
    if (list) %init(DMTNWatch);
    if (disp) %init(DMTNDispatch);
    gTNHooked = disp;
    DMLog([NSString stringWithFormat:@"[tn] watching the notifications: dispatcher %@, Cover Sheet list %@", disp ? @"yes" : @"NO (read every 2 s)", list ? @"yes" : @"no"]);
}
static void DMTNTick(void) {   // (the Today watcher, while the panel is open)
    static CFTimeInterval last = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 2.0 - MSBD_IDLE_SLACK) return;   // (a change is copied at once by DMTNChanged; this is the safety net)
    last = now;
    gTNDirty = NO;
    DMTNFetch();
}
// Called by DMOpenTodayPanel once the Today View is in the panel, before the panel's height is measured (the box counts in it).
static void DMTNInstall(UIView *column) {
    if (!gTodayNotifications || gTNBox || ![column isKindOfClass:[UIStackView class]]) return;
    UIStackView *stack = (UIStackView *)column;
    CGFloat W = stack.bounds.size.width;
    for (UIView *u in stack.arrangedSubviews) if ([u isKindOfClass:objc_getClass("SBIconListView")] && u.bounds.size.width > 100.0) W = MIN(W, u.bounds.size.width);
    if (W < 100.0) return;
    UIView *box = DMTNMakeBox(stack, W);
    box.hidden = YES;
    @try { [stack insertArrangedSubview:box atIndex:0]; }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[tn] the box could not join the widget column (%@)", e.reason]); return; }
    NSLayoutConstraint *w = [box.widthAnchor constraintEqualToConstant:W]; w.priority = 999; w.active = YES;
    gTNBox = box; gTNStack = stack; gTNRows = [NSMutableDictionary dictionary]; gTNSig = nil; gTNExpanded = NO; gTNBusy = NO; gTNAgain = NO;
    box.frame = CGRectMake(0, 0, W, 100);
    DMTNRefresh(NO);
    [stack layoutIfNeeded];
    DMTNFetch();   // (a fresh copy anyway -- the one kept may be from before the switch was turned on; the box follows in a moment if it differs)
}
static void DMTNAttach(UIView *panel, UIView *todayView, CGFloat maxH, CGFloat skip) {
    if (!gTNBox) return;
    gTNPanel = panel; gTNToday = todayView; gTNMaxH = maxH; gTNSkip = skip;
}
// Before the Today View goes back (DMTodayGiveBack): the box leaves SpringBoard's column, which is then exactly as it was.
static void DMTNRemove(void) {
    UIView *box = gTNBox;
    if (!box) return;
    UIStackView *s = gTNStack;
    [box.layer removeAllAnimations];
    @try { [s removeArrangedSubview:box]; } @catch (id e) {}
    [box removeFromSuperview];
    gTNBox = nil; gTNRows = nil; gTNHeader = nil; gTNMore = nil; gTNMoreLabel = nil; gTNBack = nil; gTNHeight = nil; gTNSig = nil;
    gTNBusy = NO; gTNAgain = NO; gTNExpanded = NO;
    UIView *v = gTNToday; v.userInteractionEnabled = YES;
    @try { [s setNeedsLayout]; [s.superview layoutIfNeeded]; [s layoutIfNeeded]; } @catch (id e) {}   // (the column's own frames as they were, at once)
}
@implementation DMTNRow
// Assistive features (1.3.7, audit M-3): a notification is one element -- app, title and text as the label, its age as the value --; using it opens
// it, as a tap does, and its action "Clear" is the swipe to the left.
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityValue { return self.timeLabel.text; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitButton; }
- (BOOL)accessibilityActivate {
    if (gTNBusy || self.leaving || !self.request) return NO;
    self.slide.backgroundColor = [[UIColor labelColor] colorWithAlphaComponent:0.08];
    DMTNOpen(self.request);
    return YES;
}
- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions {
    __weak DMTNRow *weakSelf = self;
    return @[[[UIAccessibilityCustomAction alloc] initWithName:@"Clear" actionHandler:^BOOL(UIAccessibilityCustomAction *a) {
        DMTNRow *row = weakSelf; id r = row.request;
        if (!row || !r || gTNBusy || row.leaving) return NO;
        row.leaving = YES;
        DMTNClear(@[r], @"cleared (assistive feature)");
        return YES;
    }]];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {   // (a sideways swipe, either way; up and down scroll the panel)
    if (![g isKindOfClass:[UIPanGestureRecognizer class]]) return YES;
    if (gTNBusy || self.leaving) return NO;
    CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:self];
    return fabs(v.x) > fabs(v.y) * 1.2;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return [g isKindOfClass:[UIPanGestureRecognizer class]] && [other.view isKindOfClass:[UIScrollView class]] && other == ((UIScrollView *)other.view).panGestureRecognizer;
}
@end
// ---- clearing a notification as on a Mac (KT, 24 Oct 2026) ----
// The card follows the finger 1:1 (past half its width with some resistance) over the box's background, which stays put; let go past a third of
// its width, or flicked, it slides off that way while fading and the rows below close up with a spring -- the widgets under the box move in the
// same animation (DMTNRefresh). A short drag springs back; a partial swipe to the left that stops leaves one rounded Clear pill showing (a tap on it
// clears, a tap on the card or a swipe back closes it). A pointer shows a round close mark at the card's top-left corner. Reduce Motion: fades.
static const CGFloat kTNPillInset = 12.0;
static CGFloat DMTNReveal(DMTNRow *row) { return row.clearBack.bounds.size.width + 2.0 * kTNPillInset; }
static void DMTNRowSetOffset(DMTNRow *row, CGFloat x, BOOL rubber) {
    CGFloat W = MAX(1.0, row.bounds.size.width), lim = W * 0.5;
    if (rubber && fabs(x) > lim) x = (x < 0 ? -1.0 : 1.0) * (lim + (fabs(x) - lim) * 0.3);   // (resistance past half the width)
    row.slide.transform = CGAffineTransformMakeTranslation(x, 0);
    row.card.alpha = MIN(1.0, fabs(x) / 16.0);
    CGFloat p = x < 0 ? MIN(1.0, MAX(0.0, (-x - 16.0) / 56.0)) : 0.0;   // (the pill comes in as the card uncovers it)
    row.clearBack.alpha = p;
    row.clearBack.transform = CGAffineTransformMakeScale(0.85 + 0.15 * p, 0.85 + 0.15 * p);
    row.separator.alpha = fabs(x) > 1.0 ? 0.0 : 1.0;
}
// (a spring back to rest, or to the pill; `v`: the finger's sideways speed as it let go -- the spring starts with it, 1.8.9.7 MotionFeel.h)
static void DMTNRowSettleV(DMTNRow *row, CGFloat to, CGFloat v) {
    CGFloat from = row.slide.transform.tx;
    row.openOffset = to;
    MSBAnimateWithVelocity(0.42, 0.0, 0.82, (CGFloat)MSBDSpringVelocity(v, to - from), UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMTNRowSetOffset(row, to, NO); }, nil);
}
static void DMTNRowSettle(DMTNRow *row, CGFloat to) { DMTNRowSettleV(row, to, 0.0); }
static void DMTNCloseOpenRows(DMTNRow *except) {
    for (DMTNRow *r in gTNRows.allValues) if (r != except && !r.leaving && fabs(r.openOffset) > 0.5) DMTNRowSettle(r, 0.0);
}
static void DMTNSwipeAway(DMTNRow *row, CGFloat dir, CGFloat velocity, NSString *why) {
    if (!row || row.leaving) return;
    row.leaving = YES;
    id r = row.request;
    void (^done)(BOOL) = ^(BOOL f) { DMTNClear(@[r], why); };
    if (MSBReduceMotion()) {   // (Reduce Motion: the card fades where it is)
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ row.slide.alpha = 0.0; row.clearBack.alpha = 0.0; row.separator.alpha = 0.0; } completion:done];
        return;
    }
    CGFloat W = row.bounds.size.width, at = row.slide.transform.tx, to = dir * (W + 24.0);
    NSTimeInterval d = MIN(0.28, MAX(0.16, fabs(to - at) / MAX(fabs(velocity), 1200.0)));
    // (the rows below start closing up while the card is still on its way out, as on a Mac -- waiting for its end left an empty gap of ~0.1 s)
    __block BOOL cleared = NO;
    void (^clearNow)(BOOL) = ^(BOOL f) { if (cleared) return; cleared = YES; done(f); };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d * 0.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ clearNow(YES); });
    [UIView animateWithDuration:d delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState animations:^{
        row.slide.transform = CGAffineTransformMakeTranslation(to, 0);
        row.slide.alpha = 0.0; row.clearBack.alpha = 0.0; row.separator.alpha = 0.0;
    } completion:clearNow];
}
@implementation DMTNTarget
+ (instancetype)shared { static DMTNTarget *t; static dispatch_once_t once; dispatch_once(&once, ^{ t = [DMTNTarget new]; }); return t; }
- (void)rowTap:(UITapGestureRecognizer *)g {
    DMTNRow *row = (DMTNRow *)g.view;
    if (g.state != UIGestureRecognizerStateEnded || gTNBusy || row.leaving || ![row isKindOfClass:[DMTNRow class]]) return;
    if (fabs(row.openOffset) > 0.5) { DMTNRowSettle(row, 0.0); return; }   // (its Clear pill showing: a tap on the card closes it)
    DMTNCloseOpenRows(nil);
    row.slide.backgroundColor = [[UIColor labelColor] colorWithAlphaComponent:0.08];
    DMTNOpen(row.request);
}
- (void)pillTap:(UITapGestureRecognizer *)g {
    DMTNRow *row = (DMTNRow *)g.view.superview;
    if (g.state != UIGestureRecognizerStateEnded || gTNBusy || ![row isKindOfClass:[DMTNRow class]]) return;
    DMTNSwipeAway(row, -1.0, 0.0, @"cleared (Clear)");
}
- (void)xTap:(UIButton *)b {
    DMTNRow *row = nil;
    for (UIView *u = b.superview; u && !row; u = u.superview) if ([u isKindOfClass:[DMTNRow class]]) row = (DMTNRow *)u;
    if (!row || gTNBusy) return;
    DMTNSwipeAway(row, 1.0, 0.0, @"cleared (close mark)");
}
- (void)rowHover:(UIHoverGestureRecognizer *)g {
    DMTNRow *row = (DMTNRow *)g.view;
    if (![row isKindOfClass:[DMTNRow class]]) return;
    BOOL on = (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) && !row.leaving;
    if ((row.xButton.alpha > 0.5) == on) return;
    MSBAnimate(0.15, 0.0, 0.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ row.xButton.alpha = on ? 1.0 : 0.0; }, nil);
}
- (void)rowPan:(UIPanGestureRecognizer *)g {
    DMTNRow *row = (DMTNRow *)g.view;
    if (![row isKindOfClass:[DMTNRow class]] || row.leaving) return;
    CGFloat W = row.bounds.size.width, x = row.openOffset + [g translationInView:row].x;
    if (g.state == UIGestureRecognizerStateBegan) DMTNCloseOpenRows(row);
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) { [row.slide.layer removeAllAnimations]; DMTNRowSetOffset(row, x, YES); return; }
    CGFloat v = [g velocityInView:row].x;
    BOOL ended = g.state == UIGestureRecognizerStateEnded;
    BOOL flick = fabs(v) > 700.0 && (v < 0) == (x < 0) && fabs(x) > 12.0;
    if (ended && (fabs(x) > W / 3.0 || flick)) { DMTNSwipeAway(row, x < 0 ? -1.0 : 1.0, v, @"swiped away"); return; }
    CGFloat reveal = DMTNReveal(row);
    DMTNRowSettleV(row, (ended && x < -0.6 * reveal && v < 250.0) ? -reveal : 0.0, ended ? v : 0.0);   // (stopped part-way to the left: the pill stays; else back)
}
- (void)clearAll:(UITapGestureRecognizer *)g {   // (the header's Clear: every card slides off to the right one after the other, then the box goes)
    if (g.state != UIGestureRecognizerStateEnded || gTNBusy) return;
    NSArray *reqs = DMTNRequests();
    NSArray *rows = [gTNRows.allValues sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : NSOrderedDescending; }];
    if (!rows.count) { DMTNClear(reqs, @"Clear"); return; }
    BOOL rm = MSBReduceMotion();
    for (DMTNRow *row in rows) row.leaving = YES;
    NSUInteger i = 0;
    for (DMTNRow *row in rows) {
        CGFloat W = row.bounds.size.width;
        BOOL last = ++i == rows.count;
        [UIView animateWithDuration:rm ? kMSBRMDuration : 0.24 delay:rm ? 0.0 : 0.045 * (i - 1) options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState animations:^{
            if (!rm) row.slide.transform = CGAffineTransformMakeTranslation(W + 24.0, 0);
            row.slide.alpha = 0.0; row.separator.alpha = 0.0;
        } completion:^(BOOL f) { if (last) DMTNClear(reqs, @"Clear"); }];
    }
}
- (void)moreTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded || gTNBusy) return;
    gTNExpanded = !gTNExpanded;
    gTNKeepMore = !gTNExpanded;   // (Show more opens downwards from where it is; Show less keeps its row under the finger)
    DMLog([NSString stringWithFormat:@"[tn] %@", gTNExpanded ? @"Show more" : @"Show less"]);
    DMTNRefresh(YES);
}
@end
#if DEBUG
// (tests) our own test notifications: published through SpringBoard's bulletin server for Settings (com.apple.Preferences), titled "MSB Test n",
// withdrawn again by tnwithdraw; their ids are kept in /tmp/msb-tn-testids so a respring does not strand them.
static __weak id gTNServer = nil;
%group DMTNServerA
%hook BBServer
- (id)initWithQueue:(id)q {
    id s = %orig;
    if (s) gTNServer = s;
    return s;
}
%end
%end
%group DMTNServerB
%hook BBServer
- (id)initWithQueue:(id)q dataProviderManager:(id)a syncService:(id)b dismissalSyncCache:(id)c observerListener:(id)d conduitListener:(id)e settingsListener:(id)f {
    id s = %orig;
    if (s) gTNServer = s;
    return s;
}
%end
%end
static void DMTNTestInit(void) {
    Class c = objc_getClass("BBServer");
    if (c && class_getInstanceMethod(c, @selector(initWithQueue:))) %init(DMTNServerA);
    if (c && class_getInstanceMethod(c, NSSelectorFromString(@"initWithQueue:dataProviderManager:syncService:dismissalSyncCache:observerListener:conduitListener:settingsListener:"))) %init(DMTNServerB);
}
static dispatch_queue_t DMTNServerQueue(id srv) {
    Ivar qi = srv ? class_getInstanceVariable([srv class], "_queue") : NULL;
    id q = qi ? object_getIvar(srv, qi) : nil;
    return q;
}
static BOOL gTNTestLong = NO;   // (tnpost_..._long: a long message, as long chat messages or mails bring)
static void DMTNTestPost(int n, unsigned long long dest, long long persistence) {
    id srv = gTNServer; dispatch_queue_t q = DMTNServerQueue(srv);
    if (!srv || !q) { DMLog([NSString stringWithFormat:@"[tntest] no bulletin server (%@) or queue", srv]); return; }
    static int counter = 0;
    NSString *idsPath = @"/tmp/msb-tn-testids";
    for (int i = 0; i < n; i++) {
        int num = ++counter;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id b = [objc_getClass("BBBulletin") new];
            NSString *pid = [@"msbtest-" stringByAppendingString:[[NSUUID UUID] UUIDString]];
            @try {
                [b setValue:@"com.apple.Preferences" forKey:@"sectionID"];
                [b setValue:pid forKey:@"bulletinID"]; [b setValue:pid forKey:@"recordID"]; [b setValue:pid forKey:@"publisherBulletinID"];
                [b setValue:[NSString stringWithFormat:@"MSB Test %d", num] forKey:@"title"];
                [b setValue:gTNTestLong ? [NSString stringWithFormat:@"Test notification %d from MacStatusBar&Dock with a long message. It goes on for several sentences, the way a long chat message or the start of a mail does, so the banner has far more text than fits in it. Every word here is only test text. The end of the message comes here, after many lines.", num]
                                        : [NSString stringWithFormat:@"Test notification %d from MacStatusBar&Dock: a preview long enough to need a second line in the box.", num] forKey:@"message"];
                [b setValue:[NSDate date] forKey:@"date"];
                [b setValue:[NSDate date] forKey:@"lastInterruptDate"];
                id act = ((id (*)(id, SEL, id, id))objc_msgSend)(objc_getClass("BBAction"), NSSelectorFromString(@"actionWithLaunchBundleID:callblock:"), @"com.apple.Preferences", nil);
                if (act) [b setValue:act forKey:@"defaultAction"];
                [b setValue:@YES forKey:@"clearable"];
                if (persistence >= 0) [b setValue:@(persistence) forKey:@"lockScreenPersistence"];
            } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[tntest] bulletin setup refused (%@)", e.reason]); return; }
            NSString *old = [NSString stringWithContentsOfFile:idsPath encoding:NSUTF8StringEncoding error:nil] ?: @"";
            [[old stringByAppendingFormat:@"%@\n", pid] writeToFile:idsPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            dispatch_async(q, ^{ ((void (*)(id, SEL, id, unsigned long long))objc_msgSend)(srv, NSSelectorFromString(@"publishBulletin:destinations:"), b, dest); });
            DMLog([NSString stringWithFormat:@"[tntest] posted MSB Test %d (destinations %llu)", num, dest]);
        });
    }
}
static void DMTNTestWithdraw(void) {
    id srv = gTNServer; dispatch_queue_t q = DMTNServerQueue(srv);
    NSString *idsPath = @"/tmp/msb-tn-testids";
    NSArray *ids = [[NSString stringWithContentsOfFile:idsPath encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@"\n"];
    int n = 0;
    SEL byID = NSSelectorFromString(@"withdrawBulletinID:");   // (iOS 15: a bulletin published straight to the server is only found by its bulletin ID)
    // (iPadOS 18.5 has only the forms with shouldSync: -- the two-argument ones are gone, and calling one unasked would crash SpringBoard:
    //  each form is asked for first)
    SEL byID18 = NSSelectorFromString(@"withdrawBulletinID:shouldSync:"), byPub = NSSelectorFromString(@"withdrawBulletinRequestsWithPublisherBulletinID:forSectionID:");
    SEL byPub18 = NSSelectorFromString(@"withdrawBulletinRequestsWithPublisherBulletinID:shouldSync:forSectionID:");
    if (srv && q) for (NSString *pid in ids) if (pid.length) { n++; dispatch_async(q, ^{
        if ([srv respondsToSelector:byID]) ((void (*)(id, SEL, id))objc_msgSend)(srv, byID, pid);
        else if ([srv respondsToSelector:byID18]) ((void (*)(id, SEL, id, BOOL))objc_msgSend)(srv, byID18, pid, NO);
        if ([srv respondsToSelector:byPub]) ((void (*)(id, SEL, id, id))objc_msgSend)(srv, byPub, pid, @"com.apple.Preferences");
        else if ([srv respondsToSelector:byPub18]) ((void (*)(id, SEL, id, BOOL, id))objc_msgSend)(srv, byPub18, pid, NO, @"com.apple.Preferences");
    }); }
    unlink(idsPath.UTF8String);
    // (and any test notification still in the list, by the Cover Sheet's own clearing)
    NSMutableArray *left = [NSMutableArray array];
    id ml = DMTNMasterList(); (void)ml;
    BOOL was = gTodayNotifications; gTodayNotifications = YES;
    for (id r in DMTNRequests()) if (DMTNIsTest(r)) [left addObject:r];
    gTodayNotifications = was;
    DMLog([NSString stringWithFormat:@"[tntest] withdrew %d test notification(s); %lu still listed", n, (unsigned long)left.count]);
}
static void DMTNTestInfo(void) {
    NSArray *all = DMTNRequests();
    int tests = 0; for (id r in all) if (DMTNIsTest(r)) tests++;
    NSMutableString *m = [NSMutableString stringWithFormat:@"[tninfo] %lu listed (%d ours), box %@ hidden %d alpha %.2f, panel %@, column %@, list content %.0f offset %.0f, expanded %d busy %d",
        (unsigned long)all.count, tests, gTNBox ? NSStringFromCGRect(gTNBox.frame) : @"-", gTNBox.hidden, gTNBox.alpha, NSStringFromCGRect(gTNPanel.frame), NSStringFromCGRect(gTNStack.frame),
        [gTNStack.superview isKindOfClass:[UIScrollView class]] ? ((UIScrollView *)gTNStack.superview).contentSize.height : -1.0, [gTNStack.superview isKindOfClass:[UIScrollView class]] ? ((UIScrollView *)gTNStack.superview).contentOffset.y : -1.0, gTNExpanded, gTNBusy];
    NSArray *rows = [gTNRows.allValues sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : NSOrderedDescending; }];
    for (DMTNRow *row in rows) {
        CGRect s = [row convertRect:row.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
        [m appendFormat:@"\n  row %@ screen %@%@", NSStringFromCGRect(row.frame), NSStringFromCGRect(s), DMTNIsTest(row.request) ? [@" " stringByAppendingString:DMTNStr(DMCall(row.request, @"content"), @"title")] : @""];
    }
    if (gTNMore) [m appendFormat:@"\n  more %@ screen %@ alpha %.2f '%@'", NSStringFromCGRect(gTNMore.frame), NSStringFromCGRect([gTNMore convertRect:gTNMore.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace]), gTNMore.alpha, gTNMoreLabel.text];
    if (gTNHeader) [m appendFormat:@"\n  header screen %@", NSStringFromCGRect([gTNHeader convertRect:gTNHeader.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])];
    for (UIView *u in gTNStack.arrangedSubviews) [m appendFormat:@"\n  column item %@ %@%@", NSStringFromClass([u class]), NSStringFromCGRect(u.frame), u.hidden ? @" hidden" : @""];
    DMLog(m);
}
static NSString *DMTNFlags(id r) {   // (tests) a request's delivery flags -- no content
    id o = DMCall(r, @"options");
    BOOL (*b)(id, SEL) = (BOOL (*)(id, SEL))objc_msgSend; unsigned long long (*q)(id, SEL) = (unsigned long long (*)(id, SEL))objc_msgSend;
    #define TNB(k) ([o respondsToSelector:NSSelectorFromString(k)] ? (int)b(o, NSSelectorFromString(k)) : -1)
    #define TNQ(k) ([o respondsToSelector:NSSelectorFromString(k)] ? (long long)q(o, NSSelectorFromString(k)) : -1)
    NSSet *dests = DMCall(r, @"requestDestinations");
    NSString *f = [NSString stringWithFormat:@"fullscreen %d persist %lld prio %lld preview %lld hideClear %d dismissAuto %d addLS %d interruption %lld critical %d collapsed %d dests %@",
        TNB(@"requestsFullScreenPresentation"), TNQ(@"lockScreenPersistence"), TNQ(@"lockScreenPriority"), TNQ(@"contentPreviewSetting"), TNB(@"hideClearActionInList"), TNB(@"dismissAutomatically"), TNB(@"addToLockScreenWhenUnlocked"),
        [r respondsToSelector:@selector(interruptionLevel)] ? (long long)q(r, @selector(interruptionLevel)) : -1, [r respondsToSelector:NSSelectorFromString(@"isCriticalAlert")] ? (int)b(r, NSSelectorFromString(@"isCriticalAlert")) : -1,
        [r respondsToSelector:NSSelectorFromString(@"isCollapsedNotification")] ? (int)b(r, NSSelectorFromString(@"isCollapsedNotification")) : -1,
        [dests isKindOfClass:[NSSet class]] ? [[dests.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@"+"] : @"-"];
    #undef TNB
    #undef TNQ
    return f;
}
static void DMTNTestSource(void) {   // (tests) counts only: the source, what the box would show, the bulletin server, the Cover Sheet's list
    dispatch_queue_t q = NULL; id src = DMTNSource(&q);
    id srv = gTNServer; dispatch_queue_t sq = DMTNServerQueue(srv);
    BOOL was = gTodayNotifications; gTodayNotifications = YES;
    NSUInteger shown = DMTNRequests().count, tests = 0; for (id r in DMTNRequests()) if (DMTNIsTest(r)) tests++;
    gTodayNotifications = was;
    NSUInteger csn = 0; id ml = DMTNMasterList();
    id secs = DMCall(ml, @"notificationSections"); if ([secs isKindOfClass:[NSArray class]]) for (id l in secs) csn += [DMCall(l, @"allNotificationRequests") count];
    long axn = -1;   // (the Lock Screen grouping tweak Axon, when installed: how many requests it holds -- a count)
    { Class ac = objc_getClass("AXNManager"); SEL si = NSSelectorFromString(@"sharedInstance"); id am = (ac && [ac respondsToSelector:si]) ? ((id (*)(id, SEL))objc_msgSend)(ac, si) : nil;
      Ivar ri = am ? class_getInstanceVariable([am class], "_notificationRequests") : NULL; id d = ri ? object_getIvar(am, ri) : nil;
      if ([d isKindOfClass:[NSDictionary class]]) { axn = 0; for (id v in [(NSDictionary *)d allValues]) if ([v respondsToSelector:@selector(count)]) axn += [v count]; } }
    NSString *head = [NSString stringWithFormat:@"[tnsrc] copy %@, box would show %lu (%lu ours), Cover Sheet list %lu, Axon %ld", gTNSnap ? [NSString stringWithFormat:@"%lu", (unsigned long)gTNSnap.count] : @"none", (unsigned long)shown, (unsigned long)tests, (unsigned long)csn, axn];
    if (!src || !sq) { DMLog([head stringByAppendingFormat:@"; source %@ server %@", src ? @"yes" : @"no", srv ? @"yes" : @"no"]); return; }
    dispatch_async(q, ^{
        NSUInteger n = [((id (*)(id, SEL))objc_msgSend)(src, NSSelectorFromString(@"uuidsToRequests")) count];
        dispatch_async(sq, ^{
            Ivar bi = class_getInstanceVariable([srv class], "_bulletinsByID");
            NSUInteger b = bi ? [object_getIvar(srv, bi) count] : 0;
            DMLog([head stringByAppendingFormat:@"; source now %lu; bulletin server %lu bulletins", (unsigned long)n, (unsigned long)b]);
        });
    });
}
static void DMTNTestProbe(void) {   // (tests) which of the master list's lists hold how many requests, the flags our own test notifications carry, and how often each flag set occurs overall (counts only)
    id ml = DMTNMasterList();
    NSMutableString *m = [NSMutableString stringWithString:@"[tnprobe] lists:"];
    for (NSString *k in @[@"notificationSections", @"prominentIncomingSectionList", @"incomingSectionList", @"historySectionList", @"missedSectionList", @"persistentSectionList", @"highlightedSectionList", @"upcomingDigestSectionList", @"upcomingMissedSectionList", @"_notificationSectionListsForEnumeration"]) {
        id l = DMTNGet(ml, k);
        if ([l isKindOfClass:[NSArray class]]) { NSUInteger n = 0; for (id x in l) n += [DMCall(x, @"allNotificationRequests") count]; [m appendFormat:@" %@=[%lu lists, %lu]", k, (unsigned long)[l count], (unsigned long)n]; }
        else [m appendFormat:@" %@=%@", k, l ? [NSString stringWithFormat:@"%lu", (unsigned long)[DMCall(l, @"allNotificationRequests") count]] : @"-"];
    }
    NSCountedSet *hist = [NSCountedSet set]; NSMutableArray *others = [NSMutableArray array]; NSString *base = @""; int hidden = 0;
    id slvc = DMTNGet(DMTNGet(DMTNGet(DMCall(DMSBManager("SBCoverSheetPresentationManager"), @"coverSheetViewController"), @"mainPageContentViewController"), @"combinedListViewController"), @"structuredListViewController");
    SEL fs = NSSelectorFromString(@"notificationMasterList:shouldFilterNotificationRequest:");
    if (![slvc respondsToSelector:fs]) fs = NSSelectorFromString(@"notificationRootList:shouldFilterNotificationRequest:");   // (iPadOS 18)
    BOOL was = gTodayNotifications; gTodayNotifications = YES;
    for (id l in [DMTNGet(ml, @"notificationSections") arrayByAddingObjectsFromArray:@[]]) for (id r in DMCall(l, @"allNotificationRequests")) {
        NSString *f = DMTNFlags(r);
        if ([slvc respondsToSelector:fs]) f = [f stringByAppendingFormat:@" filtered %d", ((BOOL (*)(id, SEL, id, id))objc_msgSend)(slvc, fs, ml, r)];
        if (!DMTNShows(r, ml)) hidden++;
        if (DMTNIsTest(r)) { [m appendFormat:@"\n  test %@: %@ -> %@", DMTNStr(DMCall(r, @"content"), @"title"), f, DMTNShows(r, ml) ? @"shown" : @"held out"]; if (!base.length) base = f; }
        else [others addObject:f];
    }
    gTodayNotifications = was;
    // the owner's notifications: only how many differ from our test notification in each flag (counts, nothing else)
    NSArray *bt = [base componentsSeparatedByString:@" "];
    for (NSString *f in others) { NSArray *t = [f componentsSeparatedByString:@" "]; for (NSUInteger i = 0; i + 1 < MIN(t.count, bt.count); i += 2) if (![t[i + 1] isEqualToString:bt[i + 1]]) [hist addObject:t[i]]; }
    [m appendFormat:@"\n  held out in all: %d", hidden];
    [m appendFormat:@"\n  others: %lu; differing from the test notification in:", (unsigned long)others.count];
    for (NSString *k in hist) [m appendFormat:@" %@ x%lu", k, (unsigned long)[hist countForObject:k]];
    DMLog(m);
}
#endif
// ---- the Today View as a drop-down panel (requested: it drops from the clock like our menus; no Cover Sheet, no slide from the side) ----
// Unlocked, a clock tap BORROWS SpringBoard's own Home Screen Today View (-[SBIconController homeScreenTodayViewController]: the real, live widgets,
// nothing new is created) into a panel in our menu window, under the clock, with the menus' look and fade. Every way the panel goes (the clock again,
// a tap outside, another menu, an app opening, the Home gesture, the Lock Screen, a turn, SpringBoard wanting its Today View) gives the view back to
// exactly where it was (DMTodayGiveBack; a 1 s watchdog in DMWatchTodayView too). On the Lock Screen the Cover Sheet's own Today page is used as
// before (DMToggleTodayView): nothing there can unlock.
static UIViewController *gTodayVC = nil;           // borrowed while non-nil
static __weak UIViewController *gTodayOldParent = nil;   // the controller it was a child of (the Home Screen sidebar), while borrowed
static BOOL gTodayOldTAMIC = YES;                  // its translatesAutoresizingMaskIntoConstraints before it was borrowed
static NSArray<NSLayoutConstraint *> *gTodayOldConstraints = nil;   // the constraints that tied it into its old place (removed with it, put back with it)
// In the sidebar the Today View is placed with Auto Layout (no autoresizing mask), so in our panel it collapsed to its smallest size (8 x 0: an
// empty panel), and the constraints that held it in the sidebar are dropped by UIKit when it leaves. So: the constraints tying it to its old place
// are kept, it is sized by frame while borrowed, and both come back with it.
static void DMTodayRememberPlacement(UIView *v) {
    gTodayOldTAMIC = v.translatesAutoresizingMaskIntoConstraints;
    NSMutableArray *keep = [NSMutableArray array];
    for (UIView *a = v.superview; a; a = a.superview)
        for (NSLayoutConstraint *c in a.constraints) if (c.firstItem == v || c.secondItem == v) [keep addObject:c];
    gTodayOldConstraints = keep.count ? [keep copy] : nil;
}
static void DMTodayRestorePlacement(UIView *v) {
    @try {
        v.translatesAutoresizingMaskIntoConstraints = gTodayOldTAMIC;
        if (gTodayOldConstraints.count && v.superview) {
            NSMutableArray *ok = [NSMutableArray array];   // (only constraints whose other view is still in the same tree)
            for (NSLayoutConstraint *c in gTodayOldConstraints) {
                id other = c.firstItem == v ? c.secondItem : c.firstItem;
                UIView *ov = [other isKindOfClass:[UIView class]] ? other : ([other respondsToSelector:@selector(owningView)] ? [other owningView] : nil);
                if (!other || (ov && ov.window == v.window)) [ok addObject:c];
            }
            [NSLayoutConstraint activateConstraints:ok];
            DMLog([NSString stringWithFormat:@"[today] %lu of %lu layout constraints of its old place put back", (unsigned long)ok.count, (unsigned long)gTodayOldConstraints.count]);
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[today] its old layout could not be put back (%@)", e.reason]); }
    gTodayOldConstraints = nil; gTodayOldTAMIC = YES;
}
// Giving it back: a child of its old parent again BEFORE its view goes back under the parent's view (so the view hierarchy and the controller
// hierarchy agree at every step), then didMoveToParentViewController: once the view is in place.
static UIViewController *DMTodayRejoinParentBegin(UIViewController *vc) {
    UIViewController *parent = gTodayOldParent;
    gTodayOldParent = nil;
    if (!parent || !vc || vc.parentViewController) return nil;
    @try { [parent addChildViewController:vc]; return parent; }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[today] the Today View's controller could not rejoin %@ (%@)", NSStringFromClass([parent class]), e.reason]); }
    return nil;
}
static void DMTodayRejoinParentEnd(UIViewController *vc, UIViewController *parent) {
    if (!parent) return;
    @try { [vc didMoveToParentViewController:parent]; DMLog([NSString stringWithFormat:@"[today] the Today View's controller is a child of %@ again", NSStringFromClass([parent class])]); }
    @catch (NSException *e) {}
}
static __weak UIView *gTodayOldSuper = nil;
static NSUInteger gTodayOldIndex = 0;
static CGRect gTodayOldFrame;
static UIViewAutoresizing gTodayOldMask;
static __weak UIView *gTodayOverlay = nil, *gTodayPanel = nil;
static CGSize gTodayScreen;
// (gLastFront: bridged from StatusBar.x via MSBDCCCore_gLastFront_ref)
static NSString *gTodayFront = nil;   // the app in front when it opened (an app opening from a widget, or going home, closes the panel)
static int gTodayHeaderWas = -1;   // the Today View's big date header: hidden in our panel (the clock is right above it), given back as it was
static NSArray<UIView *> *gTodayHidden = nil;
static const void *kTodayScrollKey = &kTodayScrollKey;   // (a list we switched scrolling on for: switched back off when given back)
static __weak UIScrollView *gTodayList = nil;
// 1.7.2 item 10 (17.5: the Batteries widget over Screen Time by ~45 pt; on the iPad 2 two widgets on one place): the Today View piles the widgets that
// run past the bottom of what it shows into a deck at that edge (SBTodayIconListLayoutDelegate, measured in its container view, the Today View
// itself): the widget that crosses the edge squeezed, the next ones folded up under it at 0.96-0.97, unfolding as the list scrolls. That is for the
// sidebar's full-height column, whose bottom is the screen's. In our drop-down panel the Today View is the panel's height (553 pt on the iPad 2 in
// landscape, 984 on the 17.5 in portrait), so the deck sat over the widgets above it. While borrowed, the layout measures in the widgets' own column
// (the Today View's stack view, as tall as all of them): nothing runs past its bottom, the widgets are a plain list that scrolls in the panel. The
// layout's own container comes back with the view (DMTodayGiveBack).
static __weak UIView *gTodayLayoutContainer = nil;   // (the layout's own container while borrowed)
static BOOL gTodayLayoutSwitched = NO;
static id DMTodayListLayout(UIViewController *vc) {
    id d = DMCall(vc, @"listLayoutDelegate");
    Class c = d ? object_getClass(d) : Nil;
    return (DMMSWHasMethod(c, @"setContainerView:", @"v@:@") && DMMSWHasMethod(c, @"containerView", @"@@:") && DMMSWHasMethod(c, @"iconListView", @"@@:")) ? d : nil;
}
static void DMTodayLayoutIn(UIViewController *vc, UIView *container) {
    id d = DMTodayListLayout(vc);
    if (!d || !container) return;
    ((void (*)(id, SEL, id))objc_msgSend)(d, NSSelectorFromString(@"setContainerView:"), container);
    UIView *list = DMCall(d, @"iconListView");
    SEL now = NSSelectorFromString(@"layoutIconsNow");
    if ([list respondsToSelector:now]) ((void (*)(id, SEL))objc_msgSend)(list, now);
}
static void DMTodayGiveBack(NSString *why) {
    UIViewController *vc = gTodayVC;
    if (!vc) return;
    DMTNRemove();   // (our notifications box leaves the widget column first)
    gTodayVC = nil;
    UIView *v = vc.view, *old = gTodayOldSuper;
    if (gTodayLayoutSwitched) { gTodayLayoutSwitched = NO; DMTodayLayoutIn(vc, gTodayLayoutContainer ?: v); gTodayLayoutContainer = nil; }   // (1.7.2 item 10: its own container again)
    [vc beginAppearanceTransition:NO animated:NO];
    if (gTodayHeaderWas == 1 && [vc respondsToSelector:NSSelectorFromString(@"setHeaderVisible:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(vc, NSSelectorFromString(@"setHeaderVisible:"), YES);
    gTodayHeaderWas = -1;
    for (UIView *h in gTodayHidden) h.hidden = NO;
    UIScrollView *tl = gTodayList; if ([objc_getAssociatedObject(tl, kTodayScrollKey) boolValue]) { tl.scrollEnabled = NO; objc_setAssociatedObject(tl, kTodayScrollKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    gTodayHidden = nil;
    UIViewController *rejoined = DMTodayRejoinParentBegin(vc);
    @try {   // (SpringBoard's own view going home: a refused move must never abort SpringBoard; the view is left detached then, as with no place of its own)
        [v removeFromSuperview];
        v.autoresizingMask = gTodayOldMask;
        v.frame = gTodayOldFrame;
        if (old) [old insertSubview:v atIndex:MIN(gTodayOldIndex, old.subviews.count)];
        DMTodayRestorePlacement(v);
    } @catch (NSException *e) {
        DMLog([NSString stringWithFormat:@"[today] UIKit refused to give the Today View back (%@: %@): left detached", e.name, e.reason]);
        @try { [v removeFromSuperview]; } @catch (NSException *e2) {}
    }
    @try { [vc endAppearanceTransition]; } @catch (NSException *e3) {}
    DMTodayRejoinParentEnd(vc, rejoined);
    UIView *panel = gTodayPanel; [panel removeFromSuperview];
    DMLog([NSString stringWithFormat:@"[today] Today View given back (%@)%@", why, old ? @"" : @" (it had no place of its own)"]);
    if (DMTestFlag("/tmp/msb-today-trace")) DMLog([NSString stringWithFormat:@"[today] given back from: %@", [[[NSThread callStackSymbols] subarrayWithRange:NSMakeRange(1, MIN((NSUInteger)10, [NSThread callStackSymbols].count - 1))] componentsJoinedByString:@" | "]]);
}
// The panel keeps every touch that reaches it: a view passes touches it does not handle up to its next responder, and that is the catch-all
// UIControl behind it -- a drag in the widget list that did not scroll (iPad 2: content barely taller than the panel) ended as the catch-all's
// "tap outside" and closed the panel.
@interface DMTouchSinkView : UIView
@end
@implementation DMTouchSinkView
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
@end
// (and the catch-all only closes for a touch that really began outside the panel: the borrowed controller's responder chain can lead past the
// panel -- a child view controller answers to its parent, which is SpringBoard's -- so the sink alone did not catch every case on iPadOS 16)
@interface DMTodayOutsideTap : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)tapped:(UIControl *)c event:(UIEvent *)e;
- (void)widgetTap:(UITapGestureRecognizer *)g;
@end
@implementation DMTodayOutsideTap
+ (instancetype)shared { static DMTodayOutsideTap *t; static dispatch_once_t once; dispatch_once(&once, ^{ t = [DMTodayOutsideTap new]; }); return t; }
- (void)tapped:(UIControl *)c event:(UIEvent *)e {
    UIView *panel = gTodayPanel;
    UITouch *t = [[e allTouches] anyObject];
    if (panel && t && CGRectContainsPoint(panel.bounds, [t locationInView:panel])) return;
    if (panel && t && t.view && [t.view isDescendantOfView:panel]) return;
    DMCloseOverlay();
}
// A tap on a widget opens its app (iOS 15/16 widgets have no buttons of their own): the panel goes like a menu after its row is picked. The app may
// already be in front (a window), so there is not always a change of front app to notice. Long presses (edit, the widget's menu) and scrolls
// are not taps.
- (void)widgetTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded || !gTodayVC) return;
    UIView *v = gTodayVC.view;
    UIView *hit = [v hitTest:[g locationInView:v] withEvent:nil];
    BOOL onWidget = NO;
    for (UIView *u = hit; u && u != v; u = u.superview) if ([u isKindOfClass:[UIControl class]]) return;   // (a button: Edit, Show More... do their own thing)
    for (UIView *u = hit; u && u != v; u = u.superview) if ([NSStringFromClass([u class]) rangeOfString:@"Icon"].location != NSNotFound || [NSStringFromClass([u class]) rangeOfString:@"Widget"].location != NSNotFound) { onWidget = YES; break; }
    if (!onWidget) return;
    DMLog([NSString stringWithFormat:@"[today] widget tapped (%@): the panel goes", NSStringFromClass([hit class])]);
    UIView *o = gOverlay;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gTodayVC && gOverlay == o) DMCloseOverlay(); });   // (this panel, not one opened since)
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
#if DEBUG
static NSString *DMNearestObjCMethod(uintptr_t a) {   // (debug) the Objective-C method whose code holds this address (stripped images)
    Dl_info info; if (!dladdr((void *)a, &info) || !info.dli_fname) return @"?";
    unsigned int n = 0; const char **names = objc_copyClassNamesForImage(info.dli_fname, &n);
    uintptr_t best = 0; NSString *bestName = nil;
    for (unsigned int i = 0; i < n; i++) {
        Class c = objc_getClass(names[i]); if (!c) continue;
        for (int meta = 0; meta < 2; meta++) {
            Class k = meta ? object_getClass(c) : c; unsigned int mc = 0; Method *ms = class_copyMethodList(k, &mc);
            for (unsigned int j = 0; j < mc; j++) {
                uintptr_t imp = (uintptr_t)ptrauth_strip((void *)method_getImplementation(ms[j]), ptrauth_key_function_pointer);
                if (imp <= a && imp > best) { best = imp; bestName = [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', names[i], sel_getName(method_getName(ms[j]))]; }
            }
            free(ms);
        }
    }
    free(names);
    const char *img = strrchr(info.dli_fname, '/');
    return [NSString stringWithFormat:@"%s %@ +%lu", img ? img + 1 : info.dli_fname, bestName ?: @"?", (unsigned long)(a - best)];
}
static NSString *DMProbeStack(void) {
    NSMutableString *m = [NSMutableString string]; NSArray *ra = [NSThread callStackReturnAddresses];
    for (NSUInteger i = 1; i < MIN(ra.count, (NSUInteger)7); i++) [m appendFormat:@"\n  %@", DMNearestObjCMethod((uintptr_t)ptrauth_strip((void *)[ra[i] unsignedLongValue], ptrauth_key_asia))];
    return m;
}
static BOOL gTodayProbeOn = NO;
%group TodayOffsetProbe   // (debug, todayrec_: who moves the borrowed Today list by a big jump)
%hook UIScrollView
- (void)setContentOffset:(CGPoint)p {
    CGFloat was = self.contentOffset.y;
    %orig;
    if (gTodayProbeOn && self == gTodayList && (fabs(p.y - was) > 150.0 || (p.y == 0.0 && fabs(was) > 3.0))) DMLog([NSString stringWithFormat:@"[todayrec] JUMP setContentOffset %.1f -> %.1f%@", was, p.y, DMProbeStack()]);
}
- (void)setBounds:(CGRect)b {
    CGFloat was = self.bounds.origin.y;
    %orig;
    if (gTodayProbeOn && self == gTodayList && (fabs(b.origin.y - was) > 150.0 || (b.origin.y == 0.0 && fabs(was) > 3.0))) DMLog([NSString stringWithFormat:@"[todayrec] JUMP setBounds %.1f -> %.1f%@", was, b.origin.y, DMProbeStack()]);
}
%end
%end
static void DMInitTodayOffsetProbe(void) { static BOOL done = NO; if (done) return; done = YES; %init(TodayOffsetProbe); }
#endif
// The borrowed Today View's list must keep its own scroll position. SBTodayViewController, on every layout of its view
// (-viewWillLayoutSubviews -> -_updateScrollViewContentInset), puts the list back at -lastRootSideBarContentOffset (where the list was last
// left as the Home Screen's side bar) unless a setContentOffset:animated: is running. A fast flick back to the top overshoots, its bounce
// lays the view out, and the list jumped back to that saved offset (the end of the list) and ran up again: the "scroll loop" (measured with
// todayrec_: offset -23 -> 447 twice in 0.4 s). While the view is in our panel the list's offset from before that call is put back (unless
// the call really changed the list's insets, which our panel never does); the saved value and everything else are left alone (making the
// getter return the live offset instead also changed the header spacing: a 120 pt gap came and went at the top).
%group TodayKeepOffset
%hook SBTodayViewController
- (void)_updateScrollViewContentInset {
    UIScrollView *l = (gTodayVC && (id)self == (id)gTodayVC) ? gTodayList : nil;
    CGPoint before = l ? l.contentOffset : CGPointZero; UIEdgeInsets insets = l ? l.adjustedContentInset : UIEdgeInsetsZero;
    %orig;
    if (l && gTodayList == l && UIEdgeInsetsEqualToEdgeInsets(insets, l.adjustedContentInset) && fabs(l.contentOffset.y - before.y) > 0.5) {
        static int told = 0;
        if (told < 3 && DMTestFlag("/tmp/macstatusbar-debug")) { told++; DMLog([NSString stringWithFormat:@"[today] SpringBoard moved the panel's list %.1f -> %.1f on a layout: kept at %.1f", before.y, l.contentOffset.y, before.y]); }
        // (put back inside the list's valid range only: a negative offset lays the view out again, and holding one against SpringBoard's
        // restore looped layouts forever (SpringBoard hung). Also a loop breaker: a bounce lays out once a frame (8 ms at 120 Hz); more than
        // 12 put-backs within 50 ms can only be a layout loop, and SpringBoard then gets its way.)
        static CFTimeInterval winStart = 0; static int inWin = 0;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - winStart > 0.05) { winStart = now; inWin = 0; }
        if (++inWin > 12) { if (inWin == 13) DMLog(@"[today] panel list: layout loop broken (SpringBoard keeps moving it)"); return; }
        // (and a loop inside ONE layout pass -- the main thread never gets back to its run loop, each round too slow for the 50 ms count: seen on
        // the M1 with a tall notifications box, SpringBoard putting the list back to its saved offset on every round, SpringBoard hung. The count
        // is reset once the main queue runs again; a bounce lays the view out once a frame, i.e. once a turn, so a third put-back before that can only be such a loop, and SpringBoard gets its way.)
        static int inTurn = 0; static BOOL turnReset = NO;
        if (!turnReset) { turnReset = YES; dispatch_async(dispatch_get_main_queue(), ^{ inTurn = 0; turnReset = NO; }); }
        if (++inTurn > 2) { if (inTurn == 3) DMLog(@"[today] panel list: layout loop inside one pass broken (SpringBoard keeps moving it)"); return; }
        // (layering audit #9: a slower ping-pong, one put-back a frame, never reaches 12 in 50 ms. Put-backs while the list is at rest -- not
        // dragged, tracked or decelerating/bouncing, i.e. nobody is scrolling it -- are counted over one second: more than 30 means SpringBoard
        // keeps moving it, so it gets its way for 2 s. A user's flick and its bounce are never counted.)
        static CFTimeInterval longStart = 0, pausedUntil = 0; static int inLong = 0;
        if (now < pausedUntil) return;
        if (!l.dragging && !l.tracking && !l.decelerating) {
            if (now - longStart > 1.0) { longStart = now; inLong = 0; }
            if (++inLong > 30) { pausedUntil = now + 2.0; inLong = 0; DMLog(@"[today] panel list: kept being moved at rest (slow layout loop): not held for 2 s"); return; }
        }
        CGFloat top = -l.adjustedContentInset.top, maxY = MAX(top, l.contentSize.height + l.adjustedContentInset.bottom - l.bounds.size.height);
        l.contentOffset = CGPointMake(before.x, MIN(MAX(before.y, top), maxY));
    }
}
%end
%end
// The date header's visibility is left alone while the Today View is in our panel (its header views are hidden there; given back, it is shown
// again as it was). SpringBoard updates it from scrolling (-_updateHeaderVisibility), and on the M1 (15.6.1, landscape) with a tall
// notifications box, from ~590 pt down every update relaid the view out, which put the list back to the side bar's saved offset (0), which
// updated the header again: a layout loop inside one pass that hung SpringBoard (measured: with the update skipped the list scrolls through
// smoothly, with it the loop broke every time).
%group TodayKeepHeader
%hook SBTodayViewController
- (void)_updateHeaderVisibility {
    if (gTodayVC && (id)self == (id)gTodayVC) return;
    %orig;
}
%end
%end
static void DMTodayKeepOffsetInit(void) {
    Class c = objc_getClass("SBTodayViewController");
    Method hm = c ? class_getInstanceMethod(c, NSSelectorFromString(@"_updateHeaderVisibility")) : NULL;
    if (hm && method_getNumberOfArguments(hm) == 2) %init(TodayKeepHeader);
    else DMLog(@"[today] -[SBTodayViewController _updateHeaderVisibility] not found here: the header is not held");
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@"_updateScrollViewContentInset")) : NULL;
    if (!m || method_getNumberOfArguments(m) != 2) { DMLog(@"[today] -[SBTodayViewController _updateScrollViewContentInset] not found here: the panel's list offset is not held"); return; }
    %init(TodayKeepOffset);
}
static BOOL DMOpenTodayPanel(UIButton *clockBtn) {
    id icc = DMCall(objc_getClass("SBIconController"), @"sharedInstance");   // (iPadOS 15: -homeScreenTodayViewController; 16: -todayViewController)
    UIViewController *vc = [icc respondsToSelector:NSSelectorFromString(@"homeScreenTodayViewController")] ? DMCall(icc, @"homeScreenTodayViewController") : DMCall(icc, @"todayViewController");
    if (![vc isKindOfClass:[UIViewController class]]) { DMLog(@"[today] no Home Screen Today View to borrow: the Cover Sheet way"); return NO; }
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    SEL overlaySel = NSSelectorFromString(@"isTodayOverlayPresented");
    if ([ic respondsToSelector:overlaySel] && ((BOOL (*)(id, SEL))objc_msgSend)(ic, overlaySel)) { DMLog(@"[today] the Home Screen's own Today View is showing: not borrowed"); return NO; }
    UIView *v = vc.view;
    if (v.window && !v.window.hidden && DMEffectiveAlpha(v) > 0.05) { DMLog(@"[today] the Today View is on screen somewhere: not borrowed"); return NO; }
    UIView *fg = clockBtn.superview;
    UIView *host = fg ? DMHostFor(fg) : nil;
    if (!host) return NO;
    UIControl *o = DMMakeOverlay(host, 0.0);
    [o addTarget:[DMTodayOutsideTap shared] action:@selector(tapped:event:) forControlEvents:UIControlEventTouchUpInside];
    gOverlayTitle = clockBtn;   // (a menu title tapped now switches to that menu)
    CGRect anchor = DMConvertToHost(fg, clockBtn.frame, host);
    CGFloat W = 380.0, top = CGRectGetMaxY(anchor) + 2.0;
    CGFloat hostW = MSBDCoreMenuHostWidth(host), hostH = MSBDCoreMenuHostHeight(host);   // (iPadOS 15: the menu window keeps the size of before a turn until it is shown, 649)
    BOOL portrait = hostW < hostH;
    CGFloat dockTop = CGRectGetMaxY(DMUsableArea());   // (the Dock's top, measured: its height differs between iPads)
    if (dockTop < top + 150.0 || dockTop > hostH) dockTop = hostH - (portrait ? 110.0 : 96.0);
    if (DMIsExtMenuHost(host)) dockTop = hostH - 96.0;   // (on an external display: that display's height, not the iPad's Dock)
    CGFloat maxH = MIN(dockTop - top - 10.0, hostH * 0.72);   // (clear of the Dock, with a margin; a bit smaller than all the room: the owner)
    // (it hangs from the clock's right end; a right-to-left language: the clock is at the left end, the panel hangs from its left edge. With the Dock at a side it
    //  keeps out of it as it keeps above a Dock at the bottom, common/DockSide.h: before, its right part lay over the top of a Right Dock, A12Z 18.5)
    MSBDPanelSpan span = MSBDDockSidePanelSpan(hostW, DMIsExtMenuHost(host) ? MSBDDockBottom : DMDockSideNow([UIScreen mainScreen].bounds.size), DMUsableArea());   // (the side DMUsableArea reads)
    CGFloat x = MSBDPanelHungX(anchor.origin.x, CGRectGetMaxX(anchor), W, span, DMBarRTL(fg));
    UIView *panel = [[DMTouchSinkView alloc] initWithFrame:CGRectMake(x, top, W, maxH)];
    panel.accessibilityLabel = @"Notifications and widgets"; panel.accessibilityContainerType = UIAccessibilityContainerTypeSemanticGroup;   // (assistive features: the group's name, as the clock's hint says)
    panel.layer.shadowColor = [[UIColor blackColor] CGColor]; panel.layer.shadowOpacity = 0.35; panel.layer.shadowRadius = 16.0; panel.layer.shadowOffset = CGSizeMake(0, 8);
    // The look of our Control Center panel: its thin dark blur with a dark tint in Dark Mode (light in Light Mode), 14 pt corners, a hairline
    // edge; the widgets' own tiles sit on it like Control Center's modules.
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    blur.layer.cornerRadius = 14.0; blur.layer.cornerCurve = kCACornerCurveContinuous; blur.clipsToBounds = YES;
    blur.layer.borderWidth = 0.5; blur.layer.borderColor = [[UIColor colorWithWhite:1.0 alpha:0.14] CGColor];
    UIView *tint = [[UIView alloc] initWithFrame:blur.bounds];
    tint.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; tint.userInteractionEnabled = NO;
    tint.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:0.0 alpha:0.28] : [UIColor colorWithWhite:1.0 alpha:0.18];
    }];
    [blur.contentView addSubview:tint];
    blur.frame = panel.bounds; blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [panel addSubview:blur];
    [o addSubview:panel];
    // borrow
    gTodayOldSuper = v.superview; gTodayOldIndex = v.superview ? [v.superview.subviews indexOfObject:v] : 0; gTodayOldFrame = v.frame; gTodayOldMask = v.autoresizingMask;
    gTodayVC = vc; gTodayOverlay = o; gTodayPanel = panel; gTodayScreen = [UIScreen mainScreen].bounds.size;
    gTodayFront = [[DMFrontApp() bundleIdentifier] copy] ?: @"";   // (the full-screen app, or none: windows coming and going do not count)
    // UIKit refuses to move a view controller's view under a view whose controller isn't its parent when it judges the hierarchy inconsistent
    // (iPad 2, iOS 16, landscape, 26 Sep: an Objective-C exception here aborted SpringBoard -> Safe Mode). That must never take SpringBoard
    // down: if the move is refused, the Today View goes back where it was, our panel is removed, and the tap simply does nothing.
    // WHY it was refused (iPad 2, 26 Sep, reproduced): once the Home Screen's own Today View has been swiped in (from the first page), SpringBoard
    // keeps SBTodayViewController as a CHILD of its sidebar (SBHRootSidebarController > SBHomeScreenOverlayViewController > ...), and UIKit
    // throws UIViewControllerHierarchyInconsistency when a child controller's view is put under a view that does not belong to its parent. Before
    // that swipe the controller has no parent and the move is fine -- which is why it failed only sometimes. So, the way UIKit's containment asks
    // for: the controller leaves its parent while it is borrowed (willMoveToParentViewController:nil + removeFromParentViewController) and is
    // added back to the same parent, in the same place, when it is given back (DMTodayGiveBack).
    UIViewController *oldParent = vc.parentViewController;
    if (oldParent) {
        @try {
            [vc willMoveToParentViewController:nil];
            [vc removeFromParentViewController];
            gTodayOldParent = oldParent;
            DMLog([NSString stringWithFormat:@"[today] the Today View's controller is a child of %@: taken out of it while borrowed", NSStringFromClass([oldParent class])]);
        } @catch (NSException *e) {
            DMLog([NSString stringWithFormat:@"[today] the Today View's controller could not leave %@ (%@)", NSStringFromClass([oldParent class]), e.reason]);
        }
    }
    [vc beginAppearanceTransition:YES animated:NO];
    UIView *oldSuper = v.superview; NSUInteger oldIndex = oldSuper ? [oldSuper.subviews indexOfObject:v] : 0;
    CGRect oldFrame = v.frame; UIViewAutoresizing oldMask = v.autoresizingMask; CGAffineTransform oldTransform = v.transform;
    DMTodayRememberPlacement(v);
    BOOL moved = NO;
    @try {
        [v removeFromSuperview];
        v.translatesAutoresizingMaskIntoConstraints = YES;
        v.transform = CGAffineTransformIdentity;
        v.frame = blur.contentView.bounds; v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [blur.contentView addSubview:v];
        moved = YES;
    } @catch (NSException *e) {
        DMLog([NSString stringWithFormat:@"[today] UIKit refused to move the Today View (%@: %@): put back, the panel is not opened", e.name, e.reason]);
    }
    if (!moved) {
        UIViewController *rejoined = DMTodayRejoinParentBegin(vc);
        @try {
            [v removeFromSuperview];
            v.transform = oldTransform; v.frame = oldFrame; v.autoresizingMask = oldMask;
            if (oldSuper) { if (oldIndex < oldSuper.subviews.count) [oldSuper insertSubview:v atIndex:oldIndex]; else [oldSuper addSubview:v]; }
            DMTodayRestorePlacement(v);
        } @catch (NSException *e2) { DMLog(@"[today] could not put the Today View back either: left detached"); }
        @try { [vc endAppearanceTransition]; } @catch (NSException *e3) {}
        DMTodayRejoinParentEnd(vc, rejoined);
        gTodayVC = nil; gTodayOverlay = nil; gTodayPanel = nil; gTodayOldSuper = nil;
        DMRemoveOverlayNow();   // (our overlay and its state go, as when any menu closes)
        [o removeFromSuperview];
        return YES;   // (handled: no Cover Sheet fallback, which is the Lock Screen on iPadOS 15)
    }
    [vc endAppearanceTransition];
    {   // (1.7.2 item 10: the widgets as a plain list in our panel -- the layout measures in their own column, see DMTodayListLayout)
        id d = DMTodayListLayout(vc);
        Ivar si = d ? class_getInstanceVariable(object_getClass(vc), "_stackView") : NULL;
        const char *st = si ? ivar_getTypeEncoding(si) : NULL;
        UIView *column = (st && st[0] == '@') ? object_getIvar(vc, si) : nil;
        if (d && [column isKindOfClass:[UIView class]] && [column isDescendantOfView:v]) {
            gTodayLayoutContainer = DMCall(d, @"containerView");
            DMTodayLayoutIn(vc, column);
            gTodayLayoutSwitched = YES;
            DM_FEATURE_MARK("today-panel-plain-list");
            DMLog(@"[today] the widgets are a plain list in the panel (the layout measures in their own column)");
        }
    }
    {   // (the render server hands a touch to the window whose layers are there; clear and blurred layers do not count: flagged, or touches on
        // the panel's clear parts went through to the windows below)
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        for (UIView *u in @[panel, blur, blur.contentView, v]) if ([u.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(u.layer, opaque, YES);
    }
    SEL isHV = NSSelectorFromString(@"isHeaderVisible"), setHV = NSSelectorFromString(@"setHeaderVisible:");
    gTodayHeaderWas = -1;
    if ([vc respondsToSelector:isHV] && [vc respondsToSelector:setHV]) {
        gTodayHeaderWas = ((BOOL (*)(id, SEL))objc_msgSend)(vc, isHV);
        if (gTodayHeaderWas) ((void (*)(id, SEL, BOOL))objc_msgSend)(vc, setHV, NO);
    }
    NSMutableArray *hid = [NSMutableArray array];   // the header views themselves (the date above the widgets), hidden while ours
    for (NSString *k in @[@"dateHeaderView", @"headerContainerView"]) {
        UIView *h = nil; @try { h = [vc valueForKey:k]; } @catch (id e) {}
        if ([h isKindOfClass:[UIView class]] && !h.hidden) { h.hidden = YES; [hid addObject:h]; }
    }
    gTodayHidden = hid;
    DMLog([NSString stringWithFormat:@"[today] header visible was %d; %lu header views hidden", gTodayHeaderWas, (unsigned long)hid.count]);
    [v layoutIfNeeded];
    // height: to the content (the widget list's scroll view), at most the room above the Dock
    UIScrollView *list = nil;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:v];
    while (stack.count && !list) { UIView *u = stack.firstObject; [stack removeObjectAtIndex:0]; if ([u isKindOfClass:[UIScrollView class]] && u.bounds.size.height > 100.0) list = (UIScrollView *)u; else [stack addObjectsFromArray:u.subviews]; }
    if (list) {   // width: the widgets' own column plus a small even inset (no empty sides)
        UIView *column = nil;
        for (UIView *u in list.subviews) if (u.bounds.size.width > 100.0 && u.bounds.size.height > 100.0 && !u.hidden && (!column || u.bounds.size.width > column.bounds.size.width)) column = u;
        DMTNInstall(column);   // (the notifications box, at the top of the column: measured with it below)
        if (gTNBox) [v layoutIfNeeded];
        // The widgets' own list inside the column gives the width: the column (a stack view) can still carry the Home Screen sidebar's width
        // (467 pt, centred) until SpringBoard's next layout pass narrows it to the list's 300 pt (M1, iPadOS 15, 26 Sep: scrolled in portrait,
        // then opened in landscape -> the panel stayed 380 pt wide with empty sides). The list sits at the same place in both states.
        UIView *widgets = column;
        for (UIView *u in column.subviews) if ([u isKindOfClass:objc_getClass("SBIconListView")] && !u.hidden && u.bounds.size.width > 100.0 && u.bounds.size.width < widgets.bounds.size.width) widgets = u;
        CGFloat colW = widgets.bounds.size.width, inset = 12.0;
        if (colW > 100.0) {
            // (the Today View keeps its own width -- its layout centres the column in it -- and is moved left inside the panel, which clips it: the
            // column then sits in the panel with the inset on both sides. A narrower column narrows the panel first. The move no longer depends on
            // the narrowing: on iPadOS 17 the widgets' list is 356 pt, the panel's room is 380, and the Today View's own layout put the column 64 pt
            // in, so its right part -- the box's Clear, the widgets' right edges -- was cut off at the screen's edge, 17.5.1, 24 Oct)
            CGFloat colX = [widgets.superview convertPoint:widgets.frame.origin toView:v].x;
            CGRect pf = panel.frame; CGFloat right = CGRectGetMaxX(pf);
            v.autoresizingMask = UIViewAutoresizingFlexibleHeight;
            if (colW + 2.0 * inset < pf.size.width - 1.0) {
                pf.size.width = colW + 2.0 * inset;
                if (!DMBarRTL(fg)) pf.origin.x = MAX(span.lo, right - pf.size.width);   // (it hangs from the clock: its right edge stays; right-to-left the clock is at the left end and the left edge stays)
                panel.frame = pf;
            }
            if (fabs(v.frame.origin.x + colX - inset) > 0.5) { CGRect vf = v.frame; vf.origin.x = inset - colX; v.frame = vf; }   // (colX is in the Today View's own space)
        }
        // height: the column from its top (the space left for the hidden date header is skipped: the Today View is moved up inside the panel, like
        // the sideways move above) plus the inset below, at most maxH
        CGFloat colY = column ? [column.superview convertPoint:column.frame.origin toView:v].y : 0.0;
        CGFloat skip = MAX(0.0, colY - 12.0);
        CGFloat want = column ? column.bounds.size.height + 24.0 : list.contentSize.height + list.adjustedContentInset.top + list.adjustedContentInset.bottom + list.frame.origin.y;
        CGRect pf = panel.frame; pf.size.height = MIN(maxH, MAX(120.0, want)); panel.frame = pf;
        if (skip > 0.5) {
            v.autoresizingMask = UIViewAutoresizingNone;
            CGRect vf = v.frame; vf.origin.y = -skip; vf.size.height = pf.size.height + skip; v.frame = vf;
            [v layoutIfNeeded];
        }
        DMTNAttach(panel, v, maxH, skip > 0.5 ? skip : 0.0);
    }
    UITapGestureRecognizer *wt = [[UITapGestureRecognizer alloc] initWithTarget:[DMTodayOutsideTap shared] action:@selector(widgetTap:)];
    wt.cancelsTouchesInView = NO; wt.delaysTouchesEnded = NO; wt.delegate = (id)[DMTodayOutsideTap shared];
    [panel addGestureRecognizer:wt];
    panel.alpha = 0.0;
    [UIView animateWithDuration:0.10 animations:^{ panel.alpha = 1.0; }];
    DMLog([NSString stringWithFormat:@"[today] clock tapped: Today View dropped down in our panel %@ (list %@ content %.0f, scroll %d interaction %d pan %d, frame %@, bounces %d)", NSStringFromCGRect(panel.frame), NSStringFromClass([list class]), list.contentSize.height, list.scrollEnabled, list.userInteractionEnabled, list.panGestureRecognizer.enabled, NSStringFromCGRect(list.frame), list.alwaysBounceVertical]);
    gTodayList = list;
    if (list && !list.scrollEnabled) { list.scrollEnabled = YES; objc_setAssociatedObject(list, kTodayScrollKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); gTodayList = list; }
    return YES;
}
static void DMToggleTodayView(void);
static void DMToggleTodayViewFrom(UIButton *clockBtn) {
    if (gTodayVC) { DMCloseOverlay(); return; }
    if (DMGARefuses(@"Today View")) return;   // (notifications and widgets: not while Guided Access keeps the iPad in one app)
    id lm = DMSBManager("SBLockScreenManager");
    id mgr = DMSBManager("SBCoverSheetPresentationManager");
    BOOL csShown = [mgr respondsToSelector:NSSelectorFromString(@"isVisible")] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, NSSelectorFromString(@"isVisible"));
    if (!DMLockUp(lm) && !csShown && !DMTestFlag("/tmp/msb-today-stock")) {
        if (!clockBtn) for (UIView *fg in gCopies.allObjects) {   // (the trigger: the clock of the bar on screen)
            UIButton *b = objc_getAssociatedObject(fg, kClockButtonKey);
            if (fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5 && b && !b.hidden && b.bounds.size.width > 10.0) clockBtn = b;
        }
        if (gOverlay) DMCloseOverlay();
        if (clockBtn && DMOpenTodayPanel(clockBtn)) return;
        // iPadOS 15: bringing the Cover Sheet down from code while unlocked LOCKS the iPad, even with the "put away since the respring" flag
        // set (M1, 26 Sep: the clock tapped while the App Switcher was up, no panel could open, and the fallback below ended on the Lock Screen).
        // So when our panel can't open there, the tap does nothing. (iPadOS 16 keeps the Cover Sheet way: the flag is enough there.)
        if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}]) { DMLog(@"[today] the Today panel could not open here: nothing done (on iPadOS 15 the Cover Sheet from code would lock the iPad)"); return; }
    }
    DMToggleTodayView();
}
static void DMToggleTodayView(void) {
    if (DMGARefuses(@"Today View (Cover Sheet)")) return;
    id mgr = DMSBManager("SBCoverSheetPresentationManager");
    SEL present = NSSelectorFromString(@"setCoverSheetPresented:animated:withCompletion:");
    if (![mgr respondsToSelector:present]) return;
    BOOL shown = [mgr respondsToSelector:NSSelectorFromString(@"isVisible")] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, NSSelectorFromString(@"isVisible"));
    id cs = DMCall(mgr, @"coverSheetViewController");
    SEL activate = NSSelectorFromString(@"activateTodayViewWithCompletion:");
    if (shown && gTodayOpenedByClock) { ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(mgr, present, NO, YES, nil); DMLog(@"[today] clock tapped: Today View put away"); return; }
    if (shown) {
        // The Cover Sheet is already down and NOT ours (the Lock Screen, or the user's own pull-down): the clock only turns it between the
        // widgets and the notifications. Putting it away here would be an unlock (with no passcode, a tap on the Lock Screen clock opened the iPad).
        SEL isToday = NSSelectorFromString(@"isShowingTodayView"), deactivate = NSSelectorFromString(@"deactivateTodayViewWithCompletion:");
        BOOL today = [cs respondsToSelector:isToday] && ((BOOL (*)(id, SEL))objc_msgSend)(cs, isToday);
        SEL s = today ? deactivate : activate;
        if ([cs respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(cs, s, nil);
        DMLog([NSString stringWithFormat:@"[today] clock tapped on a Cover Sheet that was already down: %@", today ? @"back to the notifications" : @"turned to the widgets"]);
        return;
    }
    // After a respring with no passcode we skip the Lock Screen, so SpringBoard still thinks the Cover Sheet has never been put away since the
    // keybag lock; bringing it down from code then counted as LOCKING the iPad (iPadOS 16: the apps went to the background and a 25 s Lock
    // Screen sleep timer started, the screen went off). A finger pull-down sets this flag first; we do the same, only while really unlocked.
    {
        id lockMgr = DMSBManager("SBLockScreenManager");
        SEL hasSel = NSSelectorFromString(@"hasBeenDismissedSinceKeybagLock"), setSel = NSSelectorFromString(@"setHasBeenDismissedSinceKeybagLock:");
        BOOL uiLocked = DMLockUp(lockMgr);
        if (!uiLocked && [mgr respondsToSelector:hasSel] && [mgr respondsToSelector:setSel] && !((BOOL (*)(id, SEL))objc_msgSend)(mgr, hasSel)) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(mgr, setSel, YES);
            DMLog(@"[today] the Cover Sheet had not been put away since the respring: marked as put away (so it opens as Notification Center, not as a lock)");
        }
    }
    // iPadOS 15: the Today View is a page of the Cover Sheet, turned to before it comes down. iPadOS 16: it is an overlay
    // (-_isTodayViewOverlayShowing) that only comes up properly (the clock and notifications blurred away behind the widgets, like the stock
    // right swipe) when it is activated AFTER the Cover Sheet is down; activated before, the widgets were drawn sharp over the notifications
    // and the overlay never counted as showing (iPad 2 cross-test).
    BOOL overlayStyle = NO;
    if (@available(iOS 16.0, *)) overlayStyle = YES;
    if (!overlayStyle && [cs respondsToSelector:activate]) ((void (*)(id, SEL, id))objc_msgSend)(cs, activate, nil);
    gTodayOpenedByClock = YES;
    ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(mgr, present, YES, YES, !overlayStyle ? nil : ^{
        id cs2 = DMCall(DMSBManager("SBCoverSheetPresentationManager"), @"coverSheetViewController");
        if (gTodayOpenedByClock && [cs2 respondsToSelector:activate]) ((void (*)(id, SEL, id))objc_msgSend)(cs2, activate, nil);
    });
    DMLog([NSString stringWithFormat:@"[today] clock tapped: Today View brought down (today page %d)", [cs respondsToSelector:activate]]);
}
static void DMWatchTodayView(void) {   // (every tick) once the Today View we opened has gone, the Cover Sheet's page is turned back
    if (gTodayVC) {   // the borrowed Today View: given back when its panel has gone or anything else takes over
        id lm = DMSBManager("SBLockScreenManager");
        UIView *o = gTodayOverlay, *panel = gTodayPanel;
        NSString *why = nil;
        if (!o || gOverlay != o || !panel.window) why = @"its panel is gone";
        else if (DMLockUp(lm)) why = @"the Lock Screen or Cover Sheet";
        else if (!CGSizeEqualToSize(gTodayScreen, [UIScreen mainScreen].bounds.size)) why = @"the screen turned";
        else if (gTodayVC.view.superview && ![gTodayVC.view isDescendantOfView:panel]) why = @"SpringBoard took it back";
        else if (![([DMFrontApp() bundleIdentifier] ?: @"") isEqualToString:gTodayFront ?: @""]) why = @"a full-screen app opened or went away";
        id im = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
        BOOL editing = [im respondsToSelector:@selector(isEditing)] && ((BOOL (*)(id, SEL))objc_msgSend)(im, @selector(isEditing));
        if (!why && editing) {   // editing the widgets (Edit, or a long press's Edit Home Screen): done in SpringBoard's own Today View, where it belongs
            DMTodayGiveBack(@"widget editing");
            if (gOverlay == o && o) DMCloseOverlay();
            DMMinimizeAllWindowsOn([UIScreen mainScreen]);   // (the iPad's windows go down to the Dock, so its Home Screen's Today View is in view)
            SEL present = NSSelectorFromString(@"presentTodayOverlayForIconManager:");
            id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
            if ([ic respondsToSelector:present]) ((void (*)(id, SEL, id))objc_msgSend)(ic, present, im);
            DMLog(@"[today] widget editing: the Home Screen's own Today View opened for it");
        }
        if (!why && !editing && gTodayVC) DMTNTick();   // (notifications that came or went while the panel is open)
        if (why) { DMTodayGiveBack(why); if (gOverlay == o && o) DMCloseOverlay(); }
    }
    if (!gTodayOpenedByClock) return;
    id mgr = DMSBManager("SBCoverSheetPresentationManager");
    if ([mgr respondsToSelector:NSSelectorFromString(@"isVisible")] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, NSSelectorFromString(@"isVisible"))) return;
    gTodayOpenedByClock = NO;
    id cs = DMCall(mgr, @"coverSheetViewController");
    SEL deactivate = NSSelectorFromString(@"deactivateTodayViewWithCompletion:");
    if ([cs respondsToSelector:deactivate]) ((void (*)(id, SEL, id))objc_msgSend)(cs, deactivate, nil);
    DMLog(@"[today] Today View gone: the Cover Sheet is back on its notifications page");
}

// ---- Stage Manager engine notice: Home Screen Today View overlay ----
// The Home Screen's own Today View (a right swipe on the first page): on iPadOS 15 without "Keep on Home Screen" it is not a page of the icon
// list (SBRootFolderController reports that page hidden already) but an overlay (SBHomeScreenOverlayController) that SpringBoard only allows
// while -[SBIconController allowsHomeScreenOverlay] says so. While the clock opens the Today View it says no, so the swipe does nothing (like on
// a Mac, where the widgets come from the clock). The App Library is a different overlay and is not affected.
@interface SBIconController : UIViewController
@end
%group MSBDControlCenterMain
%hook SBIconController
- (BOOL)allowsHomeScreenOverlay {
    return gClockOpensToday ? NO : %orig;
}
%end
%end


// ===== Mac-style notification banners (M1 pipeline task 3, 2026-09-24; our own clean-room replacement for "Destra") =================================
// The system banner is kept (so tapping it, long-pressing it for actions/reply, and the system's own security when locked all stay exactly as
// they are); only where it sits and how it moves and looks change, macOS-style:
//  - top right, just below our status bar, 360 pt wide (BNContentViewController decides a banner's frame: _presentedFrameForViewController:... and
//    _dismissedFrame...; we move those frames), sliding in from and out to the right instead of dropping from the top;
//  - swipe it to the right to dismiss it (our own pan; the system's vertical drag is left alone for vertical drags);
//  - with a pointer: hovering shows a Close (x) button at its top-left corner and a button at its top right: the notification's one action by its
//    name, or Options with a menu of them (BannerActions.h, 1.9.6); a reply is typed in the banner itself; a secondary click has the app's rows (mute,
//    its notification settings). A finger's long press opens iPadOS's larger view, as before;
//  - a slightly smaller macOS corner radius and a hairline edge.
// Only notification banners are touched (their view controller is an NCNotification... one), never the other system banners/HUDs.
// Settings > Status Bar > Notifications > Banner Style: Mac (1.8.0, BannerStyleSB.h: Mac and iPadOS switch live; with Destra chosen, not hooked).
@interface BNContentViewController : UIViewController
- (id)_presentableForGestureInView:(UIView *)view;
- (void)_dismissPresentable:(id)presentable withReason:(NSString *)reason animated:(BOOL)animated userInfo:(id)userInfo;
@end
MSBD_INTERNAL UIView *MSBDMenu_DMMakeFitPanel(NSArray *items, CGFloat room);   // (MSBDMenuWindow.x: a menu's rows on its panel)
// (Banner Style, 1.8.0: Mac in force -- worked out at the start and at each change, BannerStyleSB.h; Destra still loaded and switched on, until the
//  respring that stops it loading, is in force: ours steps aside, both at once squeezed every banner)
static BOOL DMBannersOn(void) { return DMBannerStyleInForceNow() == kMSBDBannerMac; }
static BOOL DMIsNotificationBannerVC(id vc);
// a banner, not the full-screen actions platter a long press (or Options) opens from it: that one keeps the system's own frame
static BOOL DMIsBannerFrame(id vc, CGRect systemFrame, CGRect cb) { return DMIsNotificationBannerVC(vc) && systemFrame.size.height < cb.size.height * 0.6 && systemFrame.size.width < cb.size.width; }
static BOOL DMIsNotificationBannerVC(id vc) {
    for (UIViewController *c = vc; c; c = c.childViewControllers.firstObject) if ([NSStringFromClass([c class]) hasPrefix:@"NCNotification"]) return YES;
    return [NSStringFromClass([vc class]) hasPrefix:@"NCNotification"];
}
static const CGFloat kDMBannerWidth = 360;   // (10 pt from the screen's edge, common/DockSide.h kMSBDBannerScreenMargin)
// 8 pt under our status bar: 24 + 8 at Small (a Home-button iPad's 20 pt bar too, as before), the bar's own height + 8 at Medium and Large (1.7.3)
static CGFloat DMBannerTop(void) { return MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight()) + 8.0; }
// (a right-to-left language: mirrored -- top left, in from and out to the left, a leftward swipe, the Close button at the top right -- as the
//  clock and its Today panel are at the left end of the menu bar there, 1.3.3)
static BOOL DMBannerRTL(void) { static int v = -1; if (v < 0) v = [UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft; return v == 1; }
// (Settings > Dock > Position: with the Dock at a side a banner keeps out of it as the Today panel does, common/DockSide.h MSBDBannerX -- before, it lay over the
//  top of a Right Dock. On the iPad's own screen, a container of its size; at the bottom, in portrait and elsewhere 10 pt from the screen's edge, as before)
static CGRect DMBannerPresentedFrame(CGRect stock, CGRect cb) {
    CGSize main = [UIScreen mainScreen].bounds.size;
    int side = fabs(cb.size.width - main.width) < 0.5 && fabs(cb.size.height - main.height) < 0.5 ? DMDockSideNow(main) : MSBDDockBottom;
    double w = 0;
    double x = MSBDBannerX(cb.size.width, side, side ? DMUsableArea() : CGRectNull, kDMBannerWidth, DMBannerRTL(), &w);
    return CGRectMake(CGRectGetMinX(cb) + x, CGRectGetMinY(cb) + DMBannerTop(), w, stock.size.height);
}
static CGRect DMBannerDismissedFrame(CGRect stock, CGRect cb) {
    CGRect p = DMBannerPresentedFrame(stock, cb);
    p.origin.x = DMBannerRTL() ? CGRectGetMinX(cb) - p.size.width - 24 : CGRectGetMaxX(cb) + 24;   // off the right edge (the shadow too); the left one mirrored
    return p;
}
static BNContentViewController *DMBannerContentController(UIView *v) {
    for (UIResponder *r = v; r; r = r.nextResponder) if ([r isKindOfClass:objc_getClass("BNContentViewController")]) return (BNContentViewController *)r;
    return nil;
}
static void DMBannerDismissWithReason(UIView *bannerView, BOOL animated, NSString *reason);
static void DMBannerDismiss(UIView *bannerView, BOOL animated) { DMBannerDismissWithReason(bannerView, animated, @"BNBannerRevocationReasonDragDismissal"); }
static void DMBannerDismissWithReason(UIView *bannerView, BOOL animated, NSString *reason) {
    BNContentViewController *c = DMBannerContentController(bannerView);
    id presentable = [c respondsToSelector:@selector(_presentableForGestureInView:)] ? [c _presentableForGestureInView:bannerView] : nil;
    DMLog([NSString stringWithFormat:@"[banner] dismiss (%@): controller %@ presentable %@", animated ? @"animated" : @"after the swipe", c ? @"yes" : @"no", presentable ? NSStringFromClass([presentable class]) : @"none"]);
    if (presentable && [c respondsToSelector:@selector(_dismissPresentable:withReason:animated:userInfo:)]) [c _dismissPresentable:presentable withReason:reason animated:animated userInfo:nil];
}
static BOOL DMInBannerWindow(UIView *v) {
#if MSBD_EXT15
    // (the iPadOS 15 desktop on an external display: a banner there lives in that desktop's own window, Ext15Desktop.m XBannerViewTo; the Today panel's
    //  rows there are the same class of view, with no banner controller above them)
    if (DM_EXT15 && MSBExt15IsTVView(v)) return DMBannerContentController(v) != nil;
#endif
    return [NSStringFromClass([v.window class]) isEqualToString:@"SBBannerWindow"];
}
#if MSBD_EXT15
static BOOL DMOnlyNotificationBanners(UIViewController *banners, id asked) {   // (the banner asked about, and every other one that is up)
    if (!DMIsNotificationBannerVC(asked)) return NO;
    for (UIViewController *c in banners.childViewControllers) if (c.viewIfLoaded.window && !DMIsNotificationBannerVC(c)) return NO;
    return YES;
}
#endif

// The notification's own actions on a banner (1.9.6; common/BannerActions.h has the rules).
// Why the Options button showed iPadOS's larger view and no actions (read in 16.7.7's, 17.5.1's and 18.5's UserNotificationsUIKit): the actions
// are the menu of that view's interaction, and -_presentLongLookForScrollAnimated:completion:, which our button called, brings the view alone.
// Now they are read from the notification (what that menu is made of: the static content provider's -currentActions) and run through the calls
// iPadOS's own menu and reply field use: -contentProvider:performAction:animated:, and for a typed text -_askDelegateToExecuteAction:withParameters:
// animated:. Unlocking, starting the app in the background or opening it stays iPadOS's. While our menu is open or a reply is typed, the banner is
// held as under a finger (the banner destination's -notificationViewControllerWillBeginUserInteraction:): it does not go, a second one waits.
// What is typed is never logged, nor what an action or a notification says.
@interface DMBannerGoneView : UIView   // (in the banner, and in its menu: says when that one has left the screen, whoever took it away)
@property (nonatomic, copy) dispatch_block_t gone;
@end
@implementation DMBannerGoneView
- (void)didMoveToWindow { [super didMoveToWindow]; if (!self.window && self.gone) self.gone(); }
@end
@interface DMBannerRow : DMRow   // (a menu row of a notification: red when its action deletes something; its name never in the log)
@property (nonatomic, assign) BOOL destructive;
@property (nonatomic, copy) dispatch_block_t picked;   // (at once, before the menu closes)
@end
@implementation DMBannerRow
- (void)refresh {
    [super refresh];
    if (self.destructive && self.enabled && self.highlightView.hidden) self.label.textColor = [UIColor systemRedColor];
}
- (void)setDestructive:(BOOL)d { _destructive = d; [self refresh]; }
- (void)fire:(id)sender forEvent:(UIEvent *)event {
    if (self.enabled && self.picked) self.picked();
    NSString *name = self.label.text;
    self.label.text = @"(an action of the notification)";   // (what DMRow logs; back before anything is drawn)
    [super fire:sender forEvent:event];                      // (its blink and all: as in our other menus)
    self.label.text = name;
}
@end
@interface DMBannerReplyField : UITextField
@property (nonatomic, copy) dispatch_block_t onEscape;
@end
@implementation DMBannerReplyField
- (NSArray<UIKeyCommand *> *)keyCommands {   // (Return is the field's own return key = Send)
    if (MSBDComposing(self)) return @[];   // (Esc takes the unfinished word back: the input method's)
    UIKeyCommand *esc = [UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(dm_escape)];
    esc.wantsPriorityOverSystemBehavior = YES;
    return @[esc];
}
- (void)dm_escape { if (self.onEscape) self.onEscape(); }
// (a hardware keyboard's Esc comes to SpringBoard's text fields as a press only: its key command is never asked for, 17.5.1)
- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {
    if (!MSBDComposing(self)) for (UIPress *p in presses) if (p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape && !(p.key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate | UIKeyModifierShift))) { [self dm_escape]; return; }
    [super pressesBegan:presses withEvent:event];
}
- (BOOL)accessibilityPerformEscape { [self dm_escape]; return YES; }
@end
static NSString *DMBannerSystemKey(NSArray<NSString *> *names) {   // (the first of these constants of iPadOS's that is there)
    for (NSString *n in names) { __unsafe_unretained NSString **p = (__unsafe_unretained NSString **)dlsym(RTLD_DEFAULT, n.UTF8String); if (p && [*p isKindOfClass:[NSString class]]) return *p; }
    return nil;
}
static NSString *DMBannerTypedTextKey(void) { return DMBannerSystemKey(@[@"kBBResponseContextUserResponseInfoTypedTextKey", @"UIUserNotificationActionResponseTypedTextKey"]); }
static BOOL DMBannerBool(id o, NSString *name) { SEL s = NSSelectorFromString(name); return MSBDFocusHas(o, s, @"B@:") && ((BOOL (*)(id, SEL))objc_msgSend)(o, s); }

@interface DMBannerHelper : NSObject <UIGestureRecognizerDelegate, UITextFieldDelegate>
@property (nonatomic, weak) UIView *banner;
@property (nonatomic, strong) UIButton *closeButton, *optionsButton;
@property (nonatomic, assign) BOOL hovered;
@property (nonatomic, assign) int kind;                       // (BannerActions.h: what the button is now)
@property (nonatomic, assign) CFTimeInterval secondaryAt;     // (when a secondary click went down on the banner; 0: never)
@property (nonatomic, assign) CFTimeInterval lookedAt;        // (when the button's name was last read from the notification)
@property (nonatomic, copy) NSString *saw;                    // (what the notification said then)
@property (nonatomic, assign) CFTimeInterval changedAt;       // (when it was seen to say something else; 0: never)
@property (nonatomic, assign) CFTimeInterval ranAt;           // (when an action of it was run after which it goes; 0: never)
@property (nonatomic, weak) UIView *menu;                     // (the catch-all our menu lies on, while it is open)
@property (nonatomic, strong) UIView *replyBox;               // (while a reply is typed)
@property (nonatomic, strong) DMBannerReplyField *field;
@property (nonatomic, strong) UIButton *sendButton;
@property (nonatomic, strong) id replyAction, keysLock, holdTarget, holdVC;
@property (nonatomic, weak) UIWindow *previousKey;
@property (nonatomic, copy) NSString *front;                  // (the app in front when the field took the keys)
@property (nonatomic, assign) BOOL cornersDue;
@property (nonatomic, assign) BOOL picking;                   // (a row of its menu is picked and has not run yet: the banner stays held)
@property (nonatomic, assign) int waits;                      // (counts the times its field got or gave back the keys: the wait of the last time counts)
@property (nonatomic, copy) NSString *said;                   // (what the notification said when its menu or its reply field opened)
- (void)endAll:(NSString *)why;
@end
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void);           // (StatusBar.x: the app in front, a window's too)
MSBD_INTERNAL void MSBDKeyboardDockWatch(void);                  // (MSBDDesktopNotes.m: our keyboard on the screen is watched, the Dock goes under it)
MSBD_INTERNAL BOOL MSBDCoreSpotlightShown(void);
MSBD_INTERNAL BOOL MSBDCoreSwitcherVisible(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWIsOpen(void);                    // (MSBDMacSwitcher.m: the Mac Switcher is up)
MSBD_INTERNAL void MSBDMenu_DMInstallOverlayEsc(void);           // (MSBDMenuWindow.x: once)
MSBD_INTERNAL BOOL MSBDNativePointOnKeyboardOf(CGPoint p, UIScreen *screen);   // (MSBDNativeWindowFinder.m: SpringBoard's own on-screen keyboard is there, or its edit menu)
static __weak DMBannerHelper *gDMBannerTyping;   // (the banner a reply is typed in)
static __weak DMBannerHelper *gDMBannerMenuOf;   // (the banner whose menu is open)
static BOOL gDMBannerTicking;
static void DMBannerTickStart(void) {   // (a look every 0.25 s of its own while a menu or a reply is open: with Use Stock Status Bar no other tick runs)
    if (gDMBannerTicking) return;
    gDMBannerTicking = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMBannerTick(); });
}
static void DMBannerScreenOff(void) {
    [gDMBannerTyping endAll:@"the screen went off"];
    [gDMBannerMenuOf endAll:@"the screen went off"];
}
// The room its reply field needs in a banner's frame (vc: the banner's own controller).
static CGFloat DMBannerReplyRoom(UIViewController *vc) {
    UIView *b = gDMBannerTyping.banner, *v = vc.viewIfLoaded;
    return b && v && [b isDescendantOfView:v] ? kMSBDBannerReplyHeight : 0.0;
}
@implementation DMBannerHelper
- (UIButton *)roundButton:(NSString *)symbol title:(NSString *)title {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    UIVisualEffectView *fx = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    fx.userInteractionEnabled = NO; fx.clipsToBounds = YES; fx.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [b addSubview:fx]; [b sendSubviewToBack:fx];
    if (symbol) {   // (a plain image view above the blur: a system button's own image view ended up under it)
        UIImageView *iv = [[UIImageView alloc] initWithImage:[[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightBold]] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
        iv.tintColor = [UIColor labelColor]; iv.contentMode = UIViewContentModeCenter; iv.userInteractionEnabled = NO;
        iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [b addSubview:iv];
    }
    if (title) { [b setTitle:title forState:UIControlStateNormal]; b.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium]; }
    b.tintColor = [UIColor labelColor];
    b.layer.borderWidth = 0.5; b.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    b.alpha = 0;
    return b;
}
- (void)install:(UIView *)banner {
    self.banner = banner;
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)];
    pan.delegate = self; pan.cancelsTouchesInView = YES;
    [banner addGestureRecognizer:pan];
    UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:self action:@selector(hover:)];
    [banner addGestureRecognizer:hover];
    self.closeButton = [self roundButton:@"xmark" title:nil];
    [self.closeButton addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    self.optionsButton = [self roundButton:nil title:@"Options"];
    self.optionsButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.optionsButton addTarget:self action:@selector(options) forControlEvents:UIControlEventTouchUpInside];
    [banner addSubview:self.closeButton]; [banner addSubview:self.optionsButton];
    DMBannerGoneView *gone = [[DMBannerGoneView alloc] initWithFrame:CGRectZero];
    gone.hidden = YES; gone.userInteractionEnabled = NO;
    __weak DMBannerHelper *ws = self;
    gone.gone = ^{ [ws endAll:@"the banner went away"]; };
    [banner addSubview:gone];
    [self refreshButton];
    [self layout];
}
// Laid out anew is also a banner whose app has put another notification into it, perhaps with the same button.
- (void)seeChange {
    if (!self.saw || [[self says] isEqualToString:self.saw]) return;
    self.changedAt = CACurrentMediaTime();
    [self refreshButton];
}
- (void)layout {
    UIView *b = self.banner; if (!b) return;
    [self seeChange];
    self.closeButton.frame = CGRectMake(DMBannerRTL() ? b.bounds.size.width - 13 : -7, -7, 20, 20);
    for (UIView *sv in self.closeButton.subviews) sv.frame = self.closeButton.bounds;
    self.closeButton.layer.cornerRadius = 10; ((UIView *)self.closeButton.subviews.firstObject).layer.cornerRadius = 10;
    CGSize t = [self.optionsButton.titleLabel sizeThatFits:CGSizeMake(200, 20)];
    t.width = MIN(t.width, kMSBDBannerOneTitleMax);
    self.optionsButton.frame = CGRectMake(DMBannerRTL() ? 8 : b.bounds.size.width - t.width - 20 - 8, 8, t.width + 20, 22);
    self.optionsButton.layer.cornerRadius = 11; for (UIView *v in self.optionsButton.subviews) if ([v isKindOfClass:[UIVisualEffectView class]]) v.layer.cornerRadius = 11;
    if (self.replyBox) [self layoutReply];
    [b bringSubviewToFront:self.closeButton]; [b bringSubviewToFront:self.optionsButton];
}
- (void)hover:(UIHoverGestureRecognizer *)g {
    BOOL show = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan || (show && CACurrentMediaTime() - self.lookedAt > 0.5)) [self refreshButton];   // (a banner still on its way in, or changed by its app, gets its right name while the pointer moves on it)
    self.hovered = show;
    [self layout];
    [self showButtons];
}
- (void)showButtons {   // (the button whose menu is open stays; while a reply is typed Send has its place)
    BOOL menu = self.menu != nil, reply = self.replyBox != nil;
    [UIView animateWithDuration:0.15 animations:^{
        self.closeButton.alpha = self.hovered || menu ? 1 : 0;
        self.optionsButton.alpha = (self.hovered || menu) && !reply && self.kind != kMSBDBannerButtonNone ? 1 : 0;
    }];
}
- (void)close { DMBannerDismiss(self.banner, YES); }
- (BOOL)ranJustNow { return MSBDBannerRanJustNow(self.ranAt > 0 ? CACurrentMediaTime() - self.ranAt : -1.0); }
- (double)sinceSecondary { return self.secondaryAt > 0 ? CACurrentMediaTime() - self.secondaryAt : -1.0; }
- (UIViewController *)shortLook {
    for (UIResponder *r = self.banner; r; r = r.nextResponder) if ([r isKindOfClass:objc_getClass("NCNotificationShortLookViewController")]) return (UIViewController *)r;
    return nil;
}
- (id)request { return DMCall([self shortLook], @"notificationRequest"); }
// iPadOS shows this notification's text now (Show Previews, the iPad unlocked, the app not locked: iPadOS 18).
- (BOOL)contentShown {
    UIViewController *vc = [self shortLook];
    id options = DMCall([self request], @"options");
    SEL ps = NSSelectorFromString(@"contentPreviewSetting");
    long long setting = MSBDFocusHas(options, ps, @"q@:") || MSBDFocusHas(options, ps, @"Q@:") ? ((long long (*)(id, SEL))objc_msgSend)(options, ps) : -1;
    return MSBDBannerContentShown(setting, [self unlocked], DMBannerBool(vc, @"_isLockedByAppProtection"));
}
- (int)unlocked {   // (1 yes, 0 no, -1 not known)
    id to = DMCall([self shortLook], @"delegate");
    SEL auth = NSSelectorFromString(@"_isDeviceAuthenticated");
    return MSBDFocusHas(to, auth, @"B@:") ? ((BOOL (*)(id, SEL))objc_msgSend)(to, auth) : -1;
}
// What it says now. An app may change a notification that is on the screen: then an action picked or words typed for the old one must not go to the new
// one unseen (an app that keeps one notification for all its chats).
- (NSString *)says {
    id c = DMCall([self request], @"content");
    NSMutableArray *all = [NSMutableArray array];
    for (NSString *k in @[@"header", @"title", @"subtitle", @"message"]) { id v = DMCall(c, k); [all addObject:[v isKindOfClass:[NSString class]] ? v : @""]; }
    id thread = DMCall([self request], @"threadIdentifier"); [all addObject:[thread isKindOfClass:[NSString class]] ? thread : @""];
    return [all componentsJoinedByString:@"\n"];
}
// The notification's actions, in their order: what iPadOS's own menu of the larger view is made of.
- (NSArray *)actions {
    id now = DMCall(DMCall([self shortLook], @"staticContentProvider"), @"currentActions") ?: DMCall([self request], @"defaultEnvironmentActions");
    NSMutableArray *out = [NSMutableArray array];
    if ([now isKindOfClass:[NSArray class]]) for (id a in (NSArray *)now) {
        NSString *t = DMCall(a, @"title");
        if ([t isKindOfClass:[NSString class]] && t.length && ![out containsObject:a]) [out addObject:a];
    }
    return out;
}
static BOOL DMBannerTextInput(id action) {   // (behavior 1: a text goes with it, UNTextInputNotificationAction)
    SEL s = NSSelectorFromString(@"behavior");
    return (MSBDFocusHas(action, s, @"q@:") || MSBDFocusHas(action, s, @"Q@:")) && ((long long (*)(id, SEL))objc_msgSend)(action, s) == 1;
}
static BOOL DMBannerStays(id action) {   // (an action after which its notification stays, by iPadOS's own word)
    SEL s = NSSelectorFromString(@"shouldDismissNotification");
    return MSBDFocusHas(action, s, @"B@:") && !((BOOL (*)(id, SEL))objc_msgSend)(action, s);
}
// The larger view has more than the banner: a picture or a film, or text the banner has no room for.
static BOOL DMBannerCutsText(UIView *v, int depth) {
    if (depth > 8 || v.hidden) return NO;
    if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text.length > 20 && v.bounds.size.width > 40)
        return [(UILabel *)v textRectForBounds:CGRectMake(0, 0, v.bounds.size.width, 10000) limitedToNumberOfLines:0].size.height > v.bounds.size.height + 2.0;
    for (UIView *s in v.subviews) if (![s isKindOfClass:[UIControl class]] && DMBannerCutsText(s, depth + 1)) return YES;
    return NO;
}
- (BOOL)moreToSee { return DMBannerBool([self request], @"hasAttachments") || DMBannerBool(self.banner, @"isTruncatingSecondaryText") || DMBannerCutsText(self.banner, 0); }
- (void)refreshButton {
    self.lookedAt = CACurrentMediaTime(); self.saw = [self says];
    BOOL shown = [self contentShown];
    NSArray *actions = shown ? [self actions] : @[];
    NSString *one = actions.count == 1 ? DMCall(actions.firstObject, @"title") : nil;
    double w = one ? ceil([one sizeWithAttributes:@{ NSFontAttributeName: self.optionsButton.titleLabel.font }].width) : 0;
    self.kind = MSBDBannerButton((int)actions.count, shown, shown && [self moreToSee], w);
    NSString *t = self.kind == kMSBDBannerButtonOne ? one : self.kind == kMSBDBannerButtonShow ? @"Show" : @"Options";
    if (![[self.optionsButton titleForState:UIControlStateNormal] isEqualToString:t]) [UIView performWithoutAnimation:^{ [self.optionsButton setTitle:t forState:UIControlStateNormal]; [self.optionsButton layoutIfNeeded]; }];
    self.optionsButton.userInteractionEnabled = self.kind != kMSBDBannerButtonNone;   // (a click there opens the app, as on the rest of the banner)
}
- (void)options {
    if (self.menu) { DMCloseOverlay(); return; }
    if ([self ranJustNow]) return;
    int was = self.kind; NSString *name = [self.optionsButton titleForState:UIControlStateNormal], *saw = self.saw;
    [self refreshButton];
    // (the app has put another notification in its place under the pointer: it is read first, the next click runs it. A menu opens all the same, its rows are read there)
    BOOL other = ![self.saw isEqualToString:saw ?: @""] || (self.changedAt > 0 && CACurrentMediaTime() - self.changedAt < kMSBDBannerReadGap);
    if (self.kind != was || ![[self.optionsButton titleForState:UIControlStateNormal] isEqualToString:name] || (other && self.kind == kMSBDBannerButtonOne)) {
        DMLog(@"[banner] another notification stands there now: shown, nothing run");
        [self layout]; [self showButtons];
        return;
    }
    DMLog([NSString stringWithFormat:@"[banner] its button: %@", @[@"nothing", @"Show", @"its one action", @"the menu"][self.kind]]);
    NSArray *actions = self.kind == kMSBDBannerButtonOne || self.kind == kMSBDBannerButtonOptions ? [self actions] : nil;
    if (self.kind == kMSBDBannerButtonShow) { [self show]; return; }
    self.said = [self says];
    if (self.kind == kMSBDBannerButtonOne) { [self run:actions.firstObject]; return; }
    if (!actions.count) return;
    NSMutableArray *rows = [NSMutableArray array];
    __weak DMBannerHelper *ws = self;
    for (id a in actions) {
        DMBannerRow *r = [[DMBannerRow alloc] initWithTitle:DMCall(a, @"title") enabled:YES handler:DMCloseThen(^{ DMBannerHelper *h = ws; [h run:a]; [h picked]; })];
        r.destructive = DMBannerBool(a, @"isDestructiveAction");
        r.picked = ^{ ws.picking = YES; };
        if (DMBannerRTL()) r.label.textAlignment = NSTextAlignmentRight;   // (the app's own words: our menus' rows are left-to-right)
        [rows addObject:r];
    }
    {   // (iPadOS's larger view, always, as the button of 1.9.5.2 led to it: a picture, text the banner cuts off, or an app's own view, which nothing here tells of)
        DMBannerRow *r = [[DMBannerRow alloc] initWithTitle:@"Show" enabled:YES handler:DMCloseThen(^{ DMBannerHelper *h = ws; [h show]; [h picked]; })];
        r.picked = ^{ ws.picking = YES; };
        if (DMBannerRTL()) r.label.textAlignment = NSTextAlignmentRight;
        [rows addObject:[NSNull null]]; [rows addObject:r];
    }
    UIView *host = [self menuHost];
    [self openMenu:rows under:[self.optionsButton convertRect:self.optionsButton.bounds toView:host] atPoint:NO];
}
// iPadOS's larger view, whole: with its menu of actions, as a tap opens it for a notification without an app to open (trigger 4). Asks for the unlock itself.
- (void)show {
    UIViewController *vc = [self shortLook];
    SEL s = NSSelectorFromString(@"presentLongLookAnimated:trigger:completion:");
    self.hovered = NO; [self showButtons];   // (the banner stays under it, dimmed)
    if (MSBDFocusHas(vc, s, @"v@:Bq@?")) ((void (*)(id, SEL, BOOL, long long, id))objc_msgSend)(vc, s, YES, 4, nil);
    else DMLog(@"[banner] the larger view cannot be asked for here");
}
- (void)run:(id)action {
    UIViewController *vc = [self shortLook];
    if (!action || !vc || !self.banner.window || ![self contentShown]) { DMLog(@"[banner] an action picked, but its banner has gone: not run"); return; }
    if (![[self says] isEqualToString:self.said ?: @""]) { DMLog(@"[banner] an action picked, but the notification says something else now: not run"); return; }
    if (DMBannerTextInput(action)) { [self reply:action]; return; }
    if ([self ranJustNow]) return;
    SEL s = NSSelectorFromString(@"contentProvider:performAction:animated:");
    if (!MSBDFocusHas(vc, s, @"v@:@@B")) { DMLog(@"[banner] an action cannot be run here: the larger view instead"); [self show]; return; }
    DM_FEATURE_MARK("banner-action");
    if (!DMBannerStays(action)) self.ranAt = CACurrentMediaTime();   // (one whose notification stays may be clicked again)
    ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(vc, s, DMCall(vc, @"staticContentProvider"), action, YES);
    if (!DMBannerStays(action)) [self leaveSoon];
}
- (void)picked {   // (the picked row has run, or was refused: what it did not take over is given back)
    self.picking = NO;
    if (!self.replyBox && !self.menu) { [self keys:NO]; [self hold:NO]; }
}
// (after an action the banner goes, as after a click on it; iPadOS may have taken it away already)
- (void)leaveSoon {
    __weak UIView *v = self.banner;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (v.window) DMBannerDismissWithReason(v, YES, @"dismissOverlays"); });
}
// (held, and the keys)
- (void)hold:(BOOL)on {
    if (on == (self.holdTarget != nil)) return;
    if (on) {
        UIViewController *vc = [self shortLook]; id to = DMCall(vc, @"delegate");
        SEL s = NSSelectorFromString(@"notificationViewControllerWillBeginUserInteraction:");
        if (!MSBDFocusHas(to, s, @"v@:@")) { DMLog([NSString stringWithFormat:@"[banner] cannot be held (its delegate: %@)", NSStringFromClass([to class])]); return; }
        self.holdTarget = to; self.holdVC = vc;
        ((void (*)(id, SEL, id))objc_msgSend)(to, s, vc);
    } else {
        id to = self.holdTarget, vc = self.holdVC; self.holdTarget = nil; self.holdVC = nil;
        SEL s = NSSelectorFromString(@"notificationViewControllerDidEndUserInteraction:");
        if (MSBDFocusHas(to, s, @"v@:@")) ((void (*)(id, SEL, id))objc_msgSend)(to, s, vc);
    }
}
- (void)keys:(BOOL)on {
    if (!on) { MSBDFocusUnlock(self.keysLock); self.keysLock = nil; return; }
    if (self.keysLock || (!self.replyBox && !DMHardwareKeyboardAttached())) return;   // (a menu without a hardware keyboard: nothing to take, and an app's own keyboard on the screen stays)
    UIWindowScene *mine = self.banner.window.windowScene, *there = nil;   // (16 and 17: a lock counts on the display in use only, so on both: FocusLock.h)
    if (mine.screen && mine.screen != [UIScreen mainScreen]) { self.keysLock = MSBDFocusLockIn(mine, @"MacStatusBar banner", NULL); return; }   // (a banner on another display: on 18 only the iPad's own scene counts, so that one is named as the iPad's, 706)
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) if ([sc isKindOfClass:[UIWindowScene class]] && sc != mine && ((UIWindowScene *)sc).screen && ((UIWindowScene *)sc).screen != mine.screen) { there = (UIWindowScene *)sc; break; }
    self.keysLock = MSBDFocusLockOnDisplay(there, mine, @"MacStatusBar banner", NULL);
}
// (the menu)
// In the banners' own window, over the banner (the menu window of the bar lies under it).
- (UIView *)menuHost { UIWindow *w = self.banner.window; return w.rootViewController.viewIfLoaded ?: w; }
- (void)openMenu:(NSArray *)rows under:(CGRect)at atPoint:(BOOL)point {
    UIView *host = [self menuHost];
    if (!host || !rows.count || self.replyBox) return;
    DM_FEATURE_MARK("banner-menu");
    MSBDMenu_DMInstallOverlayEsc();   // (there already, but with Use Stock Status Bar)
    UIControl *o = DMMakeOverlay(host, 0.0);
    o.frame = host.bounds;
    // (which process a click goes to is decided from what is seen under it: DMMakeOverlayFor does this for the bar's own menu window)
    o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.02];
    SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
    if ([o.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(o.layer, opaque, YES);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    CGFloat longest = 0;
    for (id r in rows) if ([r isKindOfClass:[DMRow class]]) longest = MAX(longest, ceil([((DMRow *)r).label sizeThatFits:CGSizeMake(CGFLOAT_MAX, 30)].width));
    CGFloat top = CGRectGetMaxY(at) + (point ? 2.0 : 4.0);
    UIView *panel = MSBDMenu_DMMakeFitPanel(rows, host.bounds.size.height - top - 12.0);
    CGRect f = panel.frame;
    CGFloat w = MSBDBannerMenuWidth(longest, f.size.width, MIN(kMSBDBannerMenuMax, host.bounds.size.width - 12.0));
    if (w != f.size.width) [self widen:panel rows:rows to:w];
    f.size.width = w;
    BOOL rtl = DMBannerRTL();
    f.origin = CGPointMake(point ? MSBDBannerMenuX(at.origin.x, at.origin.x, w, host.bounds.size.width, !rtl) : MSBDBannerMenuX(CGRectGetMinX(at), CGRectGetMaxX(at), w, host.bounds.size.width, rtl), top);
    [o addSubview:panel];
    CGFloat ax = MAX(0.0, MIN(1.0, (CGRectGetMidX(at) - f.origin.x) / w));   // (it grows out of the button, or the click)
    panel.layer.anchorPoint = CGPointMake(ax, 0.0);
    panel.bounds = CGRectMake(0, 0, w, f.size.height); panel.center = CGPointMake(f.origin.x + ax * w, f.origin.y);
    DMBannerGoneView *gone = [[DMBannerGoneView alloc] initWithFrame:CGRectZero];
    gone.hidden = YES;
    __weak DMBannerHelper *ws = self; __weak UIView *wo = o;
    gone.gone = ^{ DMBannerHelper *h = ws; if (h && (!h.menu || h.menu == wo)) [h menuGone]; };
    [o addSubview:gone];
    self.menu = o; gDMBannerMenuOf = self;
    DMBannerTickStart();
    [self hold:YES];
    [self keys:YES];
    [self showButtons];
    if (MSBReduceMotion()) { panel.alpha = 0.0; [UIView animateWithDuration:kMSBRMDuration animations:^{ panel.alpha = 1.0; }]; return; }
    panel.transform = CGAffineTransformMakeScale(0.82, 0.70); panel.alpha = 0.0;
    [UIView animateWithDuration:kMSBDFadeTime * 0.7 animations:^{ panel.alpha = 1.0; }];
    MSBAnimateSpring(kMSBDSpringArrive, 0, UIViewAnimationOptionAllowUserInteraction, ^{ panel.transform = CGAffineTransformIdentity; }, nil);
}
- (void)widen:(UIView *)panel rows:(NSArray *)rows to:(CGFloat)w {   // (the panel, the blur it is drawn on, its rows and the lines between them)
    CGFloat was = panel.bounds.size.width;
    UIView *in = nil;
    for (id r in rows) if ([r isKindOfClass:[UIView class]] && (in = ((UIView *)r).superview)) break;
    CGRect f = panel.frame; f.size.width = w; panel.frame = f;
    for (UIView *v in panel.subviews) { CGRect g = v.frame; g.size.width = w; v.frame = g; }
    if ([in isKindOfClass:[UIScrollView class]]) { CGRect g = in.frame; g.size.width = w; in.frame = g; ((UIScrollView *)in).contentSize = CGSizeMake(w, ((UIScrollView *)in).contentSize.height); }
    for (UIView *v in in.subviews) { CGRect g = v.frame; if (g.size.width < was - 30.0 || g.size.width >= w) continue; g.size.width += w - was; v.frame = g; }
}
- (void)menuGone {
    self.menu = nil;
    if (gDMBannerMenuOf == self) gDMBannerMenuOf = nil;
    if (!self.replyBox && !self.picking) { [self keys:NO]; [self hold:NO]; }
    if (self.picking) {   // (the row runs a moment later; should it never, the banner is let go all the same)
        __weak DMBannerHelper *ws = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (ws.picking) [ws picked]; });
    }
    [self showButtons];
}
// The app's own rows (a secondary click on the banner, as Control-click on a Mac): mute it for an hour or for today, its notification settings.
// (SpringBoard gets it as a finger's touch whose event has the button, and UIKit gives such a touch to no tap recognizer: DMBannerPress, below)
- (void)secondaryAt:(CGPoint)p { self.secondaryAt = CACurrentMediaTime(); [self appRowsAt:p]; }
- (void)appRowsAt:(CGPoint)p {
    if (self.menu || self.replyBox || self.picking || !DMBannersOn() || [self unlocked] == 0) return;   // (nobody mutes an app of a locked iPad)
    NSString *section = DMCall([self request], @"topLevelSectionIdentifier") ?: DMCall([self request], @"sectionIdentifier");
    if (![section isKindOfClass:[NSString class]] || !section.length) { DMLog(@"[banner] a secondary click: its app is not known"); return; }
    id to = DMCall([self shortLook], @"delegate");
    SEL mute = NSSelectorFromString(@"notificationManagementViewPresenter:setMuted:untilDate:forSectionIdentifier:threadIdentifier:");
    NSMutableArray *rows = [NSMutableArray array];
    if (MSBDFocusHas(to, mute, @"v@:@B@@@")) {   // (what iPadOS's own Mute sheet asks for; not as we know it on some iPadOS: no such rows)
        for (NSNumber *today in @[@NO, @YES]) [rows addObject:[[DMRow alloc] initWithTitle:today.boolValue ? @"Mute for Today" : @"Mute for 1 Hour" enabled:YES handler:DMCloseThen(^{
            DM_FEATURE_MARK("banner-mute");
            DMLog([NSString stringWithFormat:@"[banner] its app muted %@", today.boolValue ? @"for today" : @"for 1 hour"]);
            ((void (*)(id, SEL, id, BOOL, id, id, id))objc_msgSend)(to, mute, nil, YES, MSBDBannerMuteUntil(today.boolValue, [NSDate date], [NSCalendar currentCalendar]), section, nil);
            [self leaveSoon];
        })]];
        [rows addObject:[NSNull null]];
    }
    [rows insertObject:[[DMRow alloc] initWithTitle:@"Show" enabled:YES handler:DMCloseThen(^{ [self show]; })] atIndex:0]; [rows insertObject:[NSNull null] atIndex:1];   // (iPadOS's larger view, also where the button is the only action)
    [rows addObject:[[DMRow alloc] initWithTitle:@"Notification Settings…" enabled:YES handler:DMCloseThen(^{ DMOpenURL(MSBDBannerSettingsLink(section), @"banner"); [self leaveSoon]; })]];
    CGPoint at = [self.banner convertPoint:p toView:[self menuHost]];
    [self openMenu:rows under:CGRectMake(at.x, at.y, 0, 0) atPoint:YES];
}
// (a reply, typed in the banner)
- (void)reply:(id)action {
    UIWindow *win = self.banner.window;
    if (self.replyBox || !win || ![self contentShown]) return;
    if (!DMBannerTypedTextKey() || !MSBDFocusHas([self shortLook], NSSelectorFromString(@"_askDelegateToExecuteAction:withParameters:animated:"), @"v@:@@B")) {
        DMLog(@"[banner] a typed text cannot be sent from here: the larger view instead"); [self show]; return;
    }
    DM_FEATURE_MARK("banner-reply");
    [gDMBannerTyping endAll:@"another banner"];
    self.replyAction = action;
    NSDictionary *words = DMCall(action, @"behaviorParameters");
    if (![words isKindOfClass:[NSDictionary class]]) words = nil;
    NSString *titleKey = DMBannerSystemKey(@[@"UNNotificationActionTextInputButtonTitleKey", @"UIUserNotificationTextInputActionButtonTitleKey"]), *holderKey = DMBannerSystemKey(@[@"UNNotificationActionTextInputPlaceholderKey"]);
    NSString *send = titleKey ? words[titleKey] : nil, *holder = holderKey ? words[holderKey] : nil;
    UIView *box = [UIView new];
    DMBannerReplyField *f = [DMBannerReplyField new];
    f.font = [UIFont systemFontOfSize:13.0]; f.textColor = [UIColor labelColor];
    f.placeholder = [holder isKindOfClass:[NSString class]] ? holder : nil;
    f.accessibilityLabel = DMCall(action, @"title");
    f.backgroundColor = [UIColor tertiarySystemFillColor]; f.layer.cornerRadius = 7.0; f.layer.cornerCurve = kCACornerCurveContinuous;
    f.layer.borderWidth = 0.5; f.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 1)]; f.leftViewMode = UITextFieldViewModeAlways;
    f.rightView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 1)]; f.rightViewMode = UITextFieldViewModeAlways;
    f.returnKeyType = UIReturnKeySend; f.enablesReturnKeyAutomatically = YES; f.delegate = self;
    __weak DMBannerHelper *ws = self;
    f.onEscape = ^{ [ws endReply:@"Esc"]; };
    [f addTarget:self action:@selector(typed) forControlEvents:UIControlEventEditingChanged];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:[send isKindOfClass:[NSString class]] && send.length ? send : @"Send" forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold]; b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.backgroundColor = [UIColor systemBlueColor]; b.layer.cornerRadius = 7.0; b.layer.cornerCurve = kCACornerCurveContinuous;
    [b addTarget:self action:@selector(send) forControlEvents:UIControlEventTouchUpInside];
    [box addSubview:f]; [box addSubview:b];
    self.replyBox = box; self.field = f; self.sendButton = b;
    [self.banner addSubview:box];
    gDMBannerTyping = self;
    self.said = [self says];
    DMBannerTickStart();
    [self typed];
    [self hold:YES];
    [UIView performWithoutAnimation:^{ [self layoutReply]; }];
    box.transform = MSBReduceMotion() ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, -14); box.alpha = 0.0;
    [UIView animateWithDuration:kMSBDFadeTime animations:^{ box.alpha = 1.0; }];
    [self grow];
    [self showButtons];
    self.previousKey = nil;
    [self takeKeys];
    BOOL first = [f becomeFirstResponder];
    DMLog([NSString stringWithFormat:@"[banner] a reply is typed in it (window key %d, field first %d, held %d)", win.isKeyWindow, first, self.holdTarget != nil]);
}
// The keys: the field's while one types in it. A touch elsewhere (the app under the banner, the Dock, the desktop), another app in front or another
// text field gives them back, as a click elsewhere does on a Mac: else what is typed for the app would land here, and Return would send it. Words
// typed so far stay in the field, unsent; a touch on it takes the keys again, a swipe or the close button puts the banner away. An empty field goes.
- (void)takeKeys {
    UIWindow *win = self.banner.window;
    if (!win) return;
    if (!win.isKeyWindow) for (UIWindow *w in DMAllWindows()) if (w.isKeyWindow) { self.previousKey = w; break; }
    self.waits++;
    [self hold:YES];
    [self keys:YES];
    if (!win.isKeyWindow) [win makeKeyWindow];
    self.front = [MSBDCoreActiveApp() bundleIdentifier] ?: @"";
    MSBDKeyboardDockWatch();   // (the Dock goes under a docked keyboard, and its keys count as the banner's: DMDesktopOwnKeyboard asks MSBDCC_DMBannerTyping)
}
- (void)giveKeys {
    UIWindow *back = self.previousKey, *win = self.banner.window;
    self.previousKey = nil;   // (given back once: closed later, the banner took them from the field one types in by then)
    [self keys:NO];
    if (self.replyBox) [self letGoLater];
    if (win && !win.isKeyWindow) return;   // (somebody else has them already: a switcher's window)
    if (back && !back.hidden && !back.isKeyWindow) [back makeKeyWindow];
}
// (words wait in the field and nobody types: while the banner is held every later one, of any app, waits behind it. So it is held for a while only --
//  long enough to look something up in the app --, then it is iPadOS's again, which takes it away in its own time)
- (void)letGoLater {
    int mine = ++self.waits;
    __weak DMBannerHelper *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDBannerWordsWait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMBannerHelper *h = ws;
        if (!h.replyBox || h.waits != mine) return;
        DMLog(@"[banner] nobody types in it any more: not held, the next banners come");
        [h hold:NO];
    });
}
- (void)keysBack:(NSString *)why {
    if (!self.replyBox || (!self.keysLock && !self.field.isFirstResponder)) return;
    if (!MSBDBannerCanSend(self.field.text)) { [self endReply:why]; return; }
    DMLog([NSString stringWithFormat:@"[banner] the keys go back (%@), the words stay in the field", why]);
    [self.field resignFirstResponder];
    [self giveKeys];
}
- (void)textFieldDidBeginEditing:(UITextField *)f { if (f == self.field && self.replyBox) [self takeKeys]; }
- (void)textFieldDidEndEditing:(UITextField *)f { if (f == self.field && self.replyBox) [self giveKeys]; }
- (BOOL)takes:(UITouch *)t {   // (on the banner, its close button at the corner, or the on-screen keyboard)
    UIWindow *w = self.banner.window;
    UIScreen *mine = w.screen ?: [UIScreen mainScreen], *its = t.window.screen ?: [UIScreen mainScreen];
    if (!w) return NO;
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:its.coordinateSpace] : [t locationInView:nil];
    if (MSBDNativePointOnKeyboardOf(p, its)) return YES;   // (its keyboard can stand on the other display than the banner, 706)
    if (mine != its) return NO;
    CGRect r = [self.banner convertRect:CGRectInset(self.banner.bounds, -10, -10) toCoordinateSpace:mine.coordinateSpace];
    return CGRectContainsPoint(r, p);
}
- (void)layoutReply {
    CGRect b = self.banner.bounds; CGFloat h = kMSBDBannerReplyFieldH, w = b.size.width - 24.0;
    CGFloat sw = MAX(54.0, MIN(120.0, ceil([self.sendButton.titleLabel sizeThatFits:CGSizeMake(200, h)].width) + 22.0));
    self.replyBox.bounds = CGRectMake(0, 0, w, h);
    self.replyBox.center = CGPointMake(b.size.width / 2.0, b.size.height - 12.0 - h / 2.0);
    BOOL rtl = DMBannerRTL();
    self.field.frame = CGRectMake(rtl ? sw + 8.0 : 0.0, 0, w - sw - 8.0, h);
    self.sendButton.frame = CGRectMake(rtl ? 0.0 : w - sw, 0, sw, h);
    [self.banner bringSubviewToFront:self.replyBox];
}
// The banner grows by the field's room, or shrinks again: iPadOS asks for every banner's frame anew (our _presentedFrameForViewController:... gives it).
- (void)grow {
    BNContentViewController *c = DMBannerContentController(self.banner);
    UIViewController *mine = nil;
    for (UIViewController *x in c.childViewControllers) if (x.viewIfLoaded && [self.banner isDescendantOfView:x.view]) { mine = x; break; }
    if (!mine) { DMLog(@"[banner] its size cannot change here"); return; }
    UIView *b = self.banner;
    [self live:[self platter] depth:0];
    MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{
        [c preferredContentSizeDidChangeForChildContentContainer:mine];
        [c.view setNeedsLayout]; [c.view layoutIfNeeded]; [b layoutIfNeeded];
        if (self.replyBox) { self.replyBox.transform = CGAffineTransformIdentity; [self layoutReply]; }
        [self card];
    }, ^(BOOL f) { [self card]; });
}
// The card's look again at its new size: iPadOS gives what fills the card its own, larger corner then, inside our edge (17.5.1).
- (UIView *)platter { for (UIView *v in self.banner.subviews) if ([NSStringFromClass([v class]) isEqualToString:@"PLPlatterView"]) return v; return nil; }
- (void)card {
    UIView *p = [self platter];
    if (!p || !DMBannersOn()) return;
    SEL set = @selector(setCornerRadius:);
    if ([p respondsToSelector:set]) ((void (*)(id, SEL, CGFloat))objc_msgSend)(p, set, MSBD_CARD_RADIUS + 0.01);   // (the same number again would change nothing in it)
    MSBDMacCardApply(p, self.banner.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark, NO);
    [self fill:p of:p.bounds.size depth:0];
}
// iPadOS 17 puts a still picture of itself in place of what fills the card once the banner stands (17.5.1), corners and all, and a picture made for
// the old size is stretched as the banner grows. So the fill is live again before its size changes.
- (void)live:(UIView *)v depth:(int)depth {
    SEL set = NSSelectorFromString(@"setContentReplacedWithSnapshot:");
    for (UIView *s in v.subviews) {
        if (DMBannerBool(s, @"isContentReplacedWithSnapshot") && MSBDFocusHas(s, set, @"v@:B")) ((void (*)(id, SEL, BOOL))objc_msgSend)(s, set, NO);
        if (depth < 2) [self live:s depth:depth + 1];
    }
}
- (void)corners { UIView *p = [self platter]; if (p && DMBannersOn()) [self fill:p of:p.bounds.size depth:0]; }
- (void)cornersSoon {   // (what fills the card is made, or laid out, after our turn: once more as this layout is over)
    if (self.cornersDue) return;
    self.cornersDue = YES;
    __weak DMBannerHelper *ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{ ws.cornersDue = NO; [ws corners]; });
}
- (void)fill:(UIView *)v of:(CGSize)size depth:(int)depth {
    for (UIView *s in v.subviews) {
        if (fabs(s.bounds.size.width - size.width) > 1.0 || fabs(s.bounds.size.height - size.height) > 1.0) continue;
        if (s.layer.cornerRadius > 0.5 && fabs(s.layer.cornerRadius - MSBD_CARD_RADIUS) > 0.1) { s.layer.cornerRadius = MSBD_CARD_RADIUS; s.layer.cornerCurve = kCACornerCurveContinuous; }
        if (depth < 3) [self fill:s of:size depth:depth + 1];
    }
}
- (void)typed {
    BOOL can = MSBDBannerCanSend(self.field.text);
    self.sendButton.enabled = can; self.sendButton.alpha = can ? 1.0 : 0.45;
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [self send]; return NO; }
- (void)send {
    NSString *text = [self.field.text copy], *key = DMBannerTypedTextKey();
    id action = self.replyAction; UIViewController *vc = [self shortLook];
    if (!MSBDBannerCanSend(text) || !action || !vc || !key) return;
    if (![self contentShown] || [self unlocked] == 0) { [self endReply:@"its text is hidden now"]; return; }   // (locked meanwhile: nothing is sent from under the lock)
    NSString *now = [self says];
    if (![now isEqualToString:self.said ?: @""]) {   // (the app has changed it meanwhile: the new words are looked at first, the next Send sends)
        self.said = now;
        DMLog(@"[banner] not sent: the notification says something else now");
        self.field.layer.borderColor = [UIColor systemOrangeColor].CGColor; self.field.layer.borderWidth = 1.5;
        if (!MSBReduceMotion()) { self.replyBox.transform = CGAffineTransformMakeTranslation(9, 0); MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{ self.replyBox.transform = CGAffineTransformIdentity; }, nil); }
        return;
    }
    DMLog(@"[banner] the reply is sent");
    ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(vc, NSSelectorFromString(@"_askDelegateToExecuteAction:withParameters:animated:"), action, @{ key: text }, YES);
    BOOL stays = DMBannerStays(action);
    [self endReply:@"sent"];
    if (!stays) [self leaveSoon];
}
- (void)endReply:(NSString *)why {
    UIView *box = self.replyBox;
    if (!box) return;
    DMLog([NSString stringWithFormat:@"[banner] the reply field closes (%@)", why]);
    if (gDMBannerTyping == self) gDMBannerTyping = nil;
    self.field.delegate = nil; self.field.onEscape = nil;
    [self.field resignFirstResponder];
    self.field.text = nil;   // (what was typed goes with the field)
    self.replyBox = nil; self.field = nil; self.sendButton = nil; self.replyAction = nil;
    [self giveKeys]; self.previousKey = nil;
    [self hold:NO];
    if (!self.banner.window) { [box removeFromSuperview]; return; }
    [UIView animateWithDuration:kMSBDFadeTime animations:^{ box.alpha = 0.0; if (!MSBReduceMotion()) box.transform = CGAffineTransformMakeTranslation(0, -14); } completion:^(BOOL f) { [box removeFromSuperview]; }];
    [self grow];
    [self showButtons];
}
- (void)endAll:(NSString *)why {
    self.picking = NO;
    [self endReply:why];
    if (self.menu && self.menu == gOverlay) DMCloseOverlay();
    if (self.menu) [self menuGone];
    [self keys:NO]; [self hold:NO];
}
#if DEBUG
- (void)radii:(UIView *)v depth:(int)depth into:(NSMutableString *)out {
    [out appendFormat:@" %d:%@ %.0fx%.0f r%.2f", depth, NSStringFromClass([v class]), v.bounds.size.width, v.bounds.size.height, v.layer.cornerRadius];
    if (depth < 3) for (UIView *s in v.subviews) [self radii:s depth:depth + 1 into:out];
}
#endif
#if DEBUG
- (void)debugCorners {   // (the layers that fill the card: their size, corner, mask and any corner picture)
    NSMutableString *out = [NSMutableString string]; UIView *p = [self platter];
    NSMutableArray *todo = [NSMutableArray array]; if (p) [todo addObject:@[p.layer, @0]];
    while (todo.count) {
        CALayer *l = todo.firstObject[0]; int d = [todo.firstObject[1] intValue]; [todo removeObjectAtIndex:0];
        if (fabs(l.bounds.size.width - p.bounds.size.width) > 70.0) continue;
        id cc = nil, ce = nil; @try { cc = [l valueForKey:@"cornerContents"]; ce = [l valueForKey:@"cornerContentsCenter"]; } @catch (id e) {}
        [out appendFormat:@"\n %d:%@ %.0fx%.0f shown %.0fx%.0f r%.2f shown %.2f %@ clips %d mask %@ contents %d corner %@ %@ anim %@", d, NSStringFromClass([l class]), l.bounds.size.width, l.bounds.size.height, l.presentationLayer.bounds.size.width, l.presentationLayer.bounds.size.height,
         l.cornerRadius, l.presentationLayer.cornerRadius, l.cornerCurve, l.masksToBounds, l.mask ? NSStringFromClass([l.mask class]) : @"-", l.contents != nil, cc ? @"picture" : @"-", ce ?: @"", [l.animationKeys componentsJoinedByString:@","] ?: @"-"];
        if (d < 4) for (CALayer *c in l.sublayers) [todo addObject:@[c, @(d + 1)]];
    }
    DMLog([@"[banner] corners:" stringByAppendingString:out]);
}
#endif
- (void)debugState {   // (counts and frames only: never a name or a text)
#if DEBUG
    NSMutableString *r = [NSMutableString string]; UIView *p = [self platter]; if (p) [self radii:p depth:0 into:r];
    DMLog([NSString stringWithFormat:@"[banner] card:%@", r]);
#endif
    DMLog([NSString stringWithFormat:@"[banner] state: button %d (%lu actions, text shown %d), menu %d, reply %d (%lu letters, first %d, window key %d), held %d, keys %d, banner %@, delegate %@", self.kind, (unsigned long)[self actions].count, [self contentShown],
           self.menu != nil, self.replyBox != nil, (unsigned long)self.field.text.length, self.field.isFirstResponder, self.banner.window.isKeyWindow, self.holdTarget != nil, self.keysLock != nil,
           NSStringFromCGRect([self.banner convertRect:self.banner.bounds toView:nil]), NSStringFromClass([DMCall([self shortLook], @"delegate") class])]);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (![g isKindOfClass:[UIPanGestureRecognizer class]] || !DMBannersOn() || self.menu || self.field.isFirstResponder) return NO;   // (a banner one types in stays where it is)
    CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:self.banner];
    return (DMBannerRTL() ? v.x < 0 : v.x > 0) && fabs(v.x) > fabs(v.y) * 1.2;   // rightward swipes only (leftward, right-to-left); vertical drags stay the system's
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return NO; }
- (void)pan:(UIPanGestureRecognizer *)g {
    UIView *b = self.banner; if (!b) return;
    CGFloat dir = DMBannerRTL() ? -1.0 : 1.0;   // (the way out: right, or left in a right-to-left language)
    CGFloat tx = MAX(0, dir * [g translationInView:b.superview].x);
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) { b.transform = CGAffineTransformMakeTranslation(dir * tx, 0); b.alpha = MAX(0.3, 1 - tx / 400.0); return; }
    CGFloat vx = dir * [g velocityInView:b.superview].x;
    if (g.state == UIGestureRecognizerStateEnded && (tx > 90 || vx > 600)) {
        BOOL rm = MSBReduceMotion();   // (Reduce Motion: it fades where the finger left it instead of sliding out -- 1.3.3, audit L-5)
        [UIView animateWithDuration:rm ? kMSBRMDuration : 0.2 delay:0 options:rm ? UIViewAnimationOptionCurveEaseInOut : UIViewAnimationOptionCurveEaseIn animations:^{ if (!rm) b.transform = CGAffineTransformMakeTranslation(dir * (b.bounds.size.width + 60), 0); b.alpha = 0; }
                         completion:^(BOOL f) { DMBannerDismiss(b, NO); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ b.transform = CGAffineTransformIdentity; b.alpha = 1; }); }];
    } else {
        CGFloat v0 = g.state == UIGestureRecognizerStateEnded ? (CGFloat)MSBDSpringVelocity(dir * vx, -dir * tx) : 0.0;   // (the finger's speed back towards its place, 1.8.9.7)
        MSBAnimateWithVelocity(0.3, 0, 0.8, v0, 0, ^{ b.transform = CGAffineTransformIdentity; b.alpha = 1; }, nil);   // (Reduce Motion: eases back, no bounce)
    }
}
@end
static const void *kDMBannerHelperKey = &kDMBannerHelperKey;
static DMBannerHelper *DMBannerHelperIn(UIView *v, int depth) {   // (v: a banner's own view or one around it)
    DMBannerHelper *h = v ? objc_getAssociatedObject(v, kDMBannerHelperKey) : nil;
    if (!h && v && depth < 6) for (UIView *s in v.subviews) if ((h = DMBannerHelperIn(s, depth + 1))) break;
    return h;
}
// Does this banner keep a touch from iPadOS now? (MSBDBannerKeepsTouch)
static BOOL DMBannerKeeps(id shortLook) {
    DMBannerHelper *h = DMBannersOn() ? DMBannerHelperIn(((UIViewController *)shortLook).viewIfLoaded, 0) : nil;
    return h && MSBDBannerKeepsTouch(h.menu != nil || h.picking, h.replyBox != nil, [h sinceSecondary]);
}
static DMBannerHelper *DMBannerHelperAt(UIView *v, UITouch *t, int depth) {   // (the banner under that touch: two can be there while one leaves)
    DMBannerHelper *h = v ? objc_getAssociatedObject(v, kDMBannerHelperKey) : nil;
    if (h) return [h.banner pointInside:[t locationInView:h.banner] withEvent:nil] ? h : nil;
    if (v && depth < 12) for (UIView *s in v.subviews.reverseObjectEnumerator) if ((h = DMBannerHelperAt(s, t, depth + 1))) return h;
    return nil;
}
// A press that begins on a banner with the secondary button, or with the first one and Control held: its app's rows, as the button goes down (as on a
// Mac). A finger has no button. Asked for every touch event of SpringBoard's, before iPadOS sees it; a finger's ends at the first line.
__attribute__((noinline)) static void DMBannerPress(UIEvent *e) {
    UIEventButtonMask b = e.buttonMask;
    if (!b || !((b & UIEventButtonMaskSecondary) || (e.modifierFlags & UIKeyModifierControl)) || !DMBannersOn()) return;
    for (UITouch *t in e.allTouches) {
        if (t.phase != UITouchPhaseBegan || ![NSStringFromClass([t.window class]) isEqualToString:@"SBBannerWindow"]) continue;
        DMBannerHelper *h = DMBannerHelperAt(t.window, t, 0);
        if (!h || h.menu || h.replyBox) return;
        if (!(b & UIEventButtonMaskSecondary)) for (UIButton *b2 in @[h.closeButton, h.optionsButton]) if (b2.alpha > 0.1 && !b2.hidden && b2.userInteractionEnabled && [b2 pointInside:[t locationInView:b2] withEvent:nil]) return;   // (Control and the main button on one of its own buttons: that button; the secondary one never presses them)
        [h secondaryAt:[t locationInView:h.banner]];
        return;
    }
}
// A touch that begins while a reply is typed (SpringBoard's gesture window sees those in apps too, first): elsewhere, and the keys go back.
__attribute__((noinline)) static void DMBannerTouchElsewhere(UIEvent *e) {
    DMBannerHelper *h = gDMBannerTyping;
    if (!h) return;
    for (UITouch *t in e.allTouches) if (t.phase == UITouchPhaseBegan && t.type != UITouchTypeIndirect) {   // (indirect: two fingers scroll on a trackpad)
        if (![h takes:t]) [h keysBack:@"a touch elsewhere"];
        return;
    }
}
static void DMBannerTick(void) {   // (what ends a menu or a reply, or takes the keys, without a touch: the lock, another style, Command-Tab, Spotlight)
    gDMBannerTicking = NO;
    DMBannerHelper *h = gDMBannerTyping;
    if (!h && !gDMBannerMenuOf) return;
    NSString *why = DMLockUp(DMSBManager("SBLockScreenManager")) || MSBDCoreCoverSheetShown() ? @"locked" : !DMBannersOn() ? @"another banner style" : nil;
    if (why) { [gDMBannerMenuOf endAll:why]; [gDMBannerTyping endAll:why]; return; }
    if (h.keysLock) {
        if (![[MSBDCoreActiveApp() bundleIdentifier] ?: @"" isEqualToString:h.front ?: @""]) [h keysBack:@"another app came to the front"];
        else if (MSBDCoreSpotlightShown()) [h keysBack:@"Spotlight is up"];
        else if (MSBDMSW_DMMSWIsOpen() || MSBDCoreSwitcherVisible()) [h keysBack:@"a switcher is up"];
    }
    DMBannerTickStart();
}
// Does no drag put this banner away now? A menu of a banner lies over all of them. A reply holds its own banner alone, and only while one types in it: with
// words that wait it goes by a flick up like any other, and a call, Siri or AirPods beside it keep every drag of their own.
static BOOL DMBannerBusy(UIGestureRecognizer *g) {
    UIView *menu = gDMBannerMenuOf.banner, *typing = gDMBannerTyping.field.isFirstResponder ? gDMBannerTyping.banner : nil;
    if (menu.window && menu.window == g.view.window) return YES;
    return typing.window && typing.window == g.view.window && CGRectContainsPoint(typing.bounds, [g locationInView:typing]);
}
static void DMBannerDebug(NSString *what) {
    DMBannerHelper *h = nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBBannerWindow"]) continue;
        NSMutableArray *st = [NSMutableArray arrayWithObject:w];
        while (st.count && !h) { UIView *v = st.lastObject; [st removeLastObject]; h = objc_getAssociatedObject(v, kDMBannerHelperKey); [st addObjectsFromArray:v.subviews]; }
    }
    // (only a banner a test posted itself, by its app or its own id: a debug word never opens, runs or answers a person's own notification)
    NSString *app = DMCall([h request], @"sectionIdentifier"), *ident = DMCall([h request], @"notificationIdentifier");
    BOOL test = ([app isKindOfClass:[NSString class]] && [app hasPrefix:@"local.msbd."]) || ([ident isKindOfClass:[NSString class]] && [ident containsString:@"msbtnote-"]);
    NSRange cut = [what rangeOfString:@"_"];   // (type_<text>: what is typed stays out of the log)
    DMLog([NSString stringWithFormat:@"[banner] debug %@: %@", cut.length ? [what substringToIndex:cut.location] : what, !h ? @"no banner on screen" : test ? @"a test's banner found" : @"a banner that is no test's: nothing done"]);
    if (!test) return;
    if ([what isEqualToString:@"close"]) [h close];
    else if ([what isEqualToString:@"options"]) { if (!h.hovered) [h refreshButton]; [h options]; }
    else if ([what isEqualToString:@"hover"]) { [h refreshButton]; h.hovered = YES; [h layout]; [h showButtons]; }
    else if ([what isEqualToString:@"rows"]) [h appRowsAt:CGPointMake(CGRectGetMidX(h.banner.bounds), CGRectGetMidY(h.banner.bounds))];
    else if ([what isEqualToString:@"state"]) [h debugState];
#if DEBUG
    else if ([what isEqualToString:@"corners"]) [h debugCorners];
    else if ([what isEqualToString:@"card"]) [h card];
    else if ([what isEqualToString:@"hold"]) [h hold:YES];       // (no other banner takes its place, so a test's click cannot land on one)
    else if ([what isEqualToString:@"letgo"]) [h hold:NO];
    else if ([what isEqualToString:@"send"]) [h.sendButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    else if ([what isEqualToString:@"esc"]) { if (h.field) [h.field dm_escape]; else if (h.menu) DMCloseOverlay(); }
    else if ([what hasPrefix:@"type_"]) [h.field insertText:[what substringFromIndex:5]];
    else if ([what hasPrefix:@"row"]) {                          // (row0 ...: that row of its open menu, as a tap)
        NSMutableArray *rows = [NSMutableArray array], *todo = [NSMutableArray arrayWithObject:h.menu ?: [UIView new]];
        while (todo.count) { UIView *v = todo.firstObject; [todo removeObjectAtIndex:0]; if ([v isKindOfClass:[DMRow class]]) [rows addObject:v]; else [todo addObjectsFromArray:v.subviews]; }
        NSUInteger n = (NSUInteger)[[what substringFromIndex:3] integerValue];
        if (n < rows.count) [(DMRow *)rows[n] sendActionsForControlEvents:UIControlEventTouchUpInside]; else DMLog([NSString stringWithFormat:@"[banner] no such row (%lu rows)", (unsigned long)rows.count]);
    }
#endif
}

%group MacBanners
%hook BNContentViewController
- (CGRect)_presentedFrameForViewController:(id)vc withContainerBounds:(CGRect)cb {
#if MSBD_EXT15
    if (DM_EXT15) { MSBExt15BannerWillPresent(DMOnlyNotificationBanners(self, vc)); cb = MSBExt15BannerContainer(cb); }   // (the iPadOS 15 TV desktop: a notification shows on the display the user works on, any other banner on the iPad)
    CGRect r = %orig(vc, cb);
#else
    CGRect r = %orig;
#endif
    if (!DMBannersOn() || !DMIsBannerFrame(vc, r, cb)) return r;
    CGRect f = DMBannerPresentedFrame(r, cb);
    // the system measured the banner for its own (wider) width: measure it again for ours, so a third line of text is not cut off
    SEL measure = NSSelectorFromString(@"preferredContentSizeWithPresentationSize:containerSize:");
    CGSize fit = [vc respondsToSelector:measure] ? ((CGSize (*)(id, SEL, CGSize, CGSize))objc_msgSend)(vc, measure, CGSizeMake(f.size.width, cb.size.height), cb.size) : CGSizeZero;
#if DEBUG
    static CFTimeInterval lastLog; if (CACurrentMediaTime() - lastLog > 1.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[banner] frame %@ (system %@, measured %@)", NSStringFromCGRect(f), NSStringFromCGRect(r), NSStringFromCGSize(fit)]); }
#endif
    if (fit.height > f.size.height && fit.height < 400) f.size.height = ceil(fit.height);
    f.size.height += DMBannerReplyRoom(vc);   // (a reply is typed in it: room for the field, under its text)
    return f;
}
- (CGRect)_dismissedFrameForViewController:(id)vc withContainerBounds:(CGRect)cb {
#if MSBD_EXT15
    if (DM_EXT15) cb = MSBExt15BannerContainer(cb);
    CGRect r = %orig(vc, cb);
#else
    CGRect r = %orig;
#endif
    if (!DMBannersOn() || !DMIsBannerFrame(vc, r, cb)) return r;
    return DMBannerDismissedFrame(r, cb);
}
- (CGRect)_dismissedFrameWithPaddingForViewController:(id)vc withContainerBounds:(CGRect)cb {
#if MSBD_EXT15
    if (DM_EXT15) cb = MSBExt15BannerContainer(cb);
    CGRect r = %orig(vc, cb);
#else
    CGRect r = %orig;
#endif
    if (!DMBannersOn() || !DMIsBannerFrame(vc, r, cb)) return r;
    return DMBannerDismissedFrame(r, cb);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {   // a rightward swipe is ours (DMBannerHelper), not the system's drag
    if (DMBannersOn() && [g isKindOfClass:[UIPanGestureRecognizer class]]) {
        if (DMBannerBusy(g)) return NO;
        CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:g.view];
        // (only on a notification banner: other banners -- an incoming call, Siri, AirPods -- keep every drag of their own)
        BOOL onNotification = NO;
        for (UIView *h = [g.view hitTest:[g locationInView:g.view] withEvent:nil]; h && h != g.view; h = h.superview)
            if ([NSStringFromClass([h class]) isEqualToString:@"NCNotificationShortLookView"]) { onNotification = YES; break; }
        if (onNotification && v.x > 0 && fabs(v.x) > fabs(v.y) * 1.2) return NO;
    }
    return %orig;
}
- (void)_dismissPresentable:(id)presentable withReason:(NSString *)reason animated:(BOOL)animated userInfo:(id)userInfo {
#if DEBUG
    DMLog([NSString stringWithFormat:@"[banner] system dismissal: reason %@ animated %d presentable %@", reason, animated, NSStringFromClass([presentable class])]);
#endif
    %orig;
}
%end
%hook NCNotificationShortLookViewController
- (unsigned long long)_maximumNumberOfSecondaryTextLinesForProvidedStaticContent {   // banners: up to 4 lines of text, like macOS (the system stops at 2)
    unsigned long long n = %orig;
    if (!DMBannersOn() || n >= 4) return n;
    id dg = [(id)self respondsToSelector:@selector(delegate)] ? ((id (*)(id, SEL))objc_msgSend)((id)self, @selector(delegate)) : nil;   // a banner's is SpringBoard's banner destination
    return [NSStringFromClass([dg class]) containsString:@"BannerDestination"] ? 4 : n;
}
// (a banner whose menu is open or that is being typed in, and the click that opens its rows: the app does not open, nor iPadOS's larger view)
- (void)_handleTapOnView:(id)recognizer {
    if (DMBannerKeeps(self)) return;
    %orig;
}
- (BOOL)expandedPlatterInteractionManager:(id)manager shouldBeginInteractionWithTouchAtLocation:(CGPoint)at {
    if (DMBannerKeeps(self)) return NO;
    return %orig;
}
- (BOOL)clickPresentationInteractionManager:(id)manager shouldBeginInteractionWithTouchAtLocation:(CGPoint)at {
    if (DMBannerKeeps(self)) return NO;
    return %orig;
}
%end
// The banners' window takes the keys only while a reply is typed in one of ours.
%hook SBBannerWindow
- (BOOL)_canBecomeKeyWindow {
    UIWindow *typing = gDMBannerTyping.banner.window;
    if (typing && typing == (UIWindow *)self) return YES;
    return %orig;
}
%end
// A banner tapped while apps open as windows: the app opens in a window, which (unlike a full-screen launch) does not make SpringBoard put its
// overlays away, so the banner used to stay up until its timer. It is put away like after a full-screen launch.
%hook NCNotificationViewController
- (void)_executeDefaultAction:(BOOL)animated {
    %orig;
    id dg = [(id)self respondsToSelector:@selector(delegate)] ? ((id (*)(id, SEL))objc_msgSend)((id)self, @selector(delegate)) : nil;
    if (!DMBannersOn() || ![NSStringFromClass([dg class]) containsString:@"BannerDestination"]) return;
    __weak UIView *v = ((UIViewController *)self).viewIfLoaded;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (v.window) DMBannerDismissWithReason(v, YES, @"dismissOverlays"); });
}
%end
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches) {
        DMBannerTouchElsewhere(event);
        DMBannerPress(event);
    }
    %orig;
}
%end
%hook NCNotificationShortLookView
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (!DMInBannerWindow(v)) return;
    DMBannerHelper *h = objc_getAssociatedObject(v, kDMBannerHelperKey);
    if (!DMBannersOn()) { h.closeButton.hidden = YES; h.optionsButton.hidden = YES; return; }
    if (!h) { h = [DMBannerHelper new]; objc_setAssociatedObject(v, kDMBannerHelperKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [h install:v]; }
    h.closeButton.hidden = NO; h.optionsButton.hidden = NO;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(v)) { h.optionsButton.hidden = YES; MSBExt15Sharpen(v); }   // (its platter is SpringBoard's own presentation, made for the iPad's display; the text at the desktop's own scale)
#endif
    [h layout];
    // macOS look: a 14 pt continuous corner and a hairline edge on the platter (the material and the shadow stay the system's)
    // (the look is common/MacCardLook.h's, shared with Mac Lock Screen's Mac-Style Cards, 1.8.9: the same card on the Lock Screen)
    for (UIView *sub in v.subviews) if ([NSStringFromClass([sub class]) isEqualToString:@"PLPlatterView"])
        MSBDMacCardApply(sub, v.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark, NO);
    [h corners]; [h cornersSoon];   // (16.7.7 gives what fills a card its own, larger corner: a second line inside our edge)
}
%end
%end
static void DMBannersInit(void) { static BOOL done; if (done) return; done = YES; %init(MacBanners); }
#if MSBD_EXT15
// (Ext15Desktop.m XBannerHover: what the cursor of the iPadOS 15 desktop's display is on in a banner there; nil: nothing)
void MSBExt15BannerHover(UIView *under) {
    static __weak DMBannerHelper *lit;
    DMBannerHelper *h = nil, *old = lit;
    for (UIView *v = under; v && !h; v = v.superview) h = objc_getAssociatedObject(v, kDMBannerHelperKey);
    if (h == old) return;
    lit = h;
    [h layout];
    [UIView animateWithDuration:0.15 animations:^{ old.closeButton.alpha = 0; h.closeButton.alpha = 1; }];
}
#endif
// ===== end Mac-style notification banners ============================================================================================================


// ---- banners for apps whose windows are all minimized (engine-independent; SpringBoard's side, no engine hooked) ----
// iOS asks an app in the foreground what to do with its own notification (-[UNSApplicationLauncher willPresentNotification:forBundleIdentifier:
// withCompletionHandler:]); most apps answer "nothing", so no banner. A window minimized to the Dock keeps its app in the foreground (Aerial 5.0 insists
// on that), so its notifications vanished. When every window of the app is minimized and it is not the full-screen app, the app is not asked: the
// answer is "banner, list, sound, badge" -- exactly what a background app gets -- and our Mac-style banner shows as usual.
@interface UNSApplicationLauncher : NSObject
@end
%group MSBDControlCenterMain
%hook UNSApplicationLauncher
- (void)willPresentNotification:(id)notification forBundleIdentifier:(NSString *)bundleID withCompletionHandler:(id)handler {
    // (this runs on the notification server's own queue, not the main thread: nothing of SpringBoard's is asked here -- a first version called
    // DMFrontApp() and crashed SpringBoard -- only the snapshot the main thread keeps, DMSyncMinimizedScenes)
    BOOL minimizedOnly = NO;
    if (bundleID.length && handler) { @synchronized (gMinimizedOnlyLock) { minimizedOnly = [gMinimizedOnlyApps containsObject:bundleID]; } }
    if (!minimizedOnly) {
        %orig;
        return;
    }
    DMLog([NSString stringWithFormat:@"[banner] %@: its windows are minimized: shown like a background app's notification", bundleID]);
    ((void (^)(unsigned long))handler)(16 | 8 | 2 | 1);   // banner | list | sound | badge
}
%end
%end

// ---- M06 cross-TU bridges (Wave 2 M06) ----
MSBD_INTERNAL void MSBDControlCenterMainHooksInit(void) {
    %init(MSBDControlCenterMain);
}
MSBD_INTERNAL void MSBDCC_DMApplyControlCenterScale(void) { DMApplyControlCenterScale(); }
MSBD_INTERNAL void MSBDCC_DMApplyHomeScreenTodayPage(void) { DMApplyHomeScreenTodayPage(); }
#if DEBUG
MSBD_INTERNAL double MSBDCC_DMAvailableRAM(void) { return DMAvailableRAM(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMBannerDebug(NSString *what) { DMBannerDebug(what); }
#endif
MSBD_INTERNAL void MSBDCC_DMBannerStyleInit(BOOL hooks) { DMBannerStyleInit(hooks); }
MSBD_INTERNAL void MSBDCC_DMBannerStyleLook(NSString *why) { DMBannerStyleLook(why); }
MSBD_INTERNAL BOOL MSBDCC_DMBannerStyleSwitchDue(void) { return DMBannerStyleSwitchDue(); }
MSBD_INTERNAL NSString * MSBDCC_DMBannerStyleSwitchText(NSString *how) { return DMBannerStyleSwitchText(how); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMBannersOn(void) { return DMBannersOn(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCC18DebugTrigger(NSString *cmd) { DMCC18DebugTrigger(cmd); }
#endif
MSBD_INTERNAL void MSBDCC_DMCC18Init(void) { DMCC18Init(); }
MSBD_INTERNAL BOOL MSBDCC_DMCC18OwnsCCBars(void) { return DMCC18OwnsCCBars(); }
MSBD_INTERNAL BOOL MSBDCC_DMCC18PanelEscape(NSSet<UIPress *> *presses) { return DMCC18PanelEscape(presses); }
MSBD_INTERNAL void MSBDCC_DMCC18PrefsChanged(void) { DMCC18PrefsChanged(); }
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddDecide(NSString *when) { DMCCAutoAddDecide(when); }
#endif
MSBD_INTERNAL void MSBDCC_DMCCAutoAddInit(void) { DMCCAutoAddInit(); }
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddMark(NSString *key, NSString *value) { DMCCAutoAddMark(key, value); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddMeasureNow(NSString *when) { DMCCAutoAddMeasureNow(when); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddRects(void) { DMCCAutoAddRects(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddReport(void) { DMCCAutoAddReport(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddTestList(NSString *mid, BOOL add) { DMCCAutoAddTestList(mid, add); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCPDebugTrigger(NSString *cmd) { DMCCPDebugTrigger(cmd); }
#endif
MSBD_INTERNAL void MSBDCC_DMCCPPrefsChanged(void) { DMCCPPrefsChanged(); }
MSBD_INTERNAL void MSBDCC_DMCCPStyleFollow(void) { DMCCPStyleFollow(); }
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelEscape(NSSet<UIPress *> *presses) { return DMCCPanelEscape(presses); }
MSBD_INTERNAL void MSBDCC_DMCCPanelInit(void) { DMCCPanelInit(); }
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelLeavesDesktop(void) { return DMCCPanelLeavesDesktop(); }
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelOwnsCCBars(void) { return DMCCPanelOwnsCCBars(); }
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelWanted(void) { return DMCCPanelWanted(); }
MSBD_INTERNAL void MSBDCC_DMCCPresentSeenInit(void) { DMCCPresentSeenInit(); }
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeIvarPath(NSString *spec) { DMCCProbeIvarPath(spec); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeOpen(BOOL show) { DMCCProbeOpen(show); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeProtocol(NSString *name) { DMCCProbeProtocol(name); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeSettings(void) { DMCCProbeSettings(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeSizes(void) { DMCCProbeSizes(); }
#endif
#if DEBUG
MSBD_INTERNAL id MSBDCC_DMCCSettingsProvider(void) { return DMCCSettingsProvider(); }
#endif
MSBD_INTERNAL void MSBDCC_DMCCStyleInit(void) { DMCCStyleInit(); }
MSBD_INTERNAL void MSBDCC_DMCCStyleLook(NSString *why) { DMCCStyleLook(why); }
MSBD_INTERNAL BOOL MSBDCC_DMCCStyleSwitchDue(void) { return DMCCStyleSwitchDue(); }
MSBD_INTERNAL NSString * MSBDCC_DMCCStyleSwitchText(NSString *how) { return DMCCStyleSwitchText(how); }
MSBD_INTERNAL dispatch_block_t MSBDCC_DMCCTCloseThen(dispatch_block_t action) { return DMCCTCloseThen(action); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMCCTDebugTrigger(NSString *cmd) { return DMCCTDebugTrigger(cmd); }
#endif
MSBD_INTERNAL NSString * MSBDCC_DMCCTFrameworkString(const char *framework, const char *symbol) { return DMCCTFrameworkString(framework, symbol); }
MSBD_INTERNAL void MSBDCC_DMCCTScreenOff(void) { DMCCTScreenOff(); }
MSBD_INTERNAL UIImage * MSBDCC_DMCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w) { return DMCCTSymbol(name, pt, w); }
MSBD_INTERNAL void MSBDCC_DMCCTWiFiListChanged(void) { DMCCTWiFiListChanged(); }
MSBD_INTERNAL BOOL MSBDCC_DMCCTWiFiPageShown(void) { return DMCCTWiFiPageShown(); }
#if DEBUG
MSBD_INTERNAL double MSBDCC_DMCPULoad(void) { return DMCPULoad(); }
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_DMEnclosingTile(UIView *v, BOOL stockToo) { return DMEnclosingTile(v, stockToo); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMInitTodayOffsetProbe(void) { DMInitTodayOffsetProbe(); }
#endif
#if DEBUG
MSBD_INTERNAL NSString * MSBDCC_DMNearestObjCMethod(uintptr_t a) { return DMNearestObjCMethod(a); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMOfferRAMCPU(void) { DMOfferRAMCPU(); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMOpenTodayPanel(UIButton *clockBtn) { return DMOpenTodayPanel(clockBtn); }
#endif
MSBD_INTERNAL void MSBDCC_DMPrewarmControlCenter(int attempt) { DMPrewarmControlCenter(attempt); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDCC_DMProbeStack(void) { return DMProbeStack(); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray * MSBDCC_DMRAMCPUInPlaceList(id provider) { return DMRAMCPUInPlaceList(provider); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMRAMCPUOfferDeclined(void) { return DMRAMCPUOfferDeclined(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMScaleControlCenterPanel(UIView *content) { DMScaleControlCenterPanel(content); }
#endif
MSBD_INTERNAL void MSBDCC_DMStockCCTilesInit(void) { DMStockCCTilesInit(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMTNIsTest(id r) { return DMTNIsTest(r); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray * MSBDCC_DMTNRequests(void) { return DMTNRequests(); }
#endif
#if DEBUG
MSBD_INTERNAL CGFloat MSBDCC_DMTNReveal(DMTNRow *row) { return DMTNReveal(row); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNRowSettle(DMTNRow *row, CGFloat to) { DMTNRowSettle(row, to); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNSwipeAway(DMTNRow *row, CGFloat dir, CGFloat velocity, NSString *why) { DMTNSwipeAway(row, dir, velocity, why); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestInfo(void) { DMTNTestInfo(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestInit(void) { DMTNTestInit(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestPost(int n, unsigned long long dest, long long persistence) { DMTNTestPost(n, dest, persistence); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestProbe(void) { DMTNTestProbe(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestSource(void) { DMTNTestSource(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestWithdraw(void) { DMTNTestWithdraw(); }
#endif
MSBD_INTERNAL void MSBDCC_DMTNWatchInit(void) { DMTNWatchInit(); }
MSBD_INTERNAL void MSBDCC_DMTodayGiveBack(NSString *why) { DMTodayGiveBack(why); }
MSBD_INTERNAL void MSBDCC_DMTodayKeepOffsetInit(void) { DMTodayKeepOffsetInit(); }
MSBD_INTERNAL void MSBDCC_DMToggleTodayViewFrom(UIButton *clockBtn) { DMToggleTodayViewFrom(clockBtn); }
MSBD_INTERNAL void MSBDCC_DMTryHookBigSurCenter(int attempt) { DMTryHookBigSurCenter(attempt); }
MSBD_INTERNAL void MSBDCC_DMWatchTodayView(void) { DMWatchTodayView(); }
MSBD_INTERNAL BOOL MSBDCC_DMBannerTyping(void) { return gDMBannerTyping.keysLock != nil; }   // (a reply is typed in a banner now: its keyboard is ours)
MSBD_INTERNAL BOOL *MSBDCC_gCCPSizeStored_ref(void) { return &gCCPSizeStored; }
MSBD_INTERNAL double *MSBDCC_gCCPSizeValue_ref(void) { return &gCCPSizeValue; }
MSBD_INTERNAL BOOL *MSBDCC_gClockOpensToday_ref(void) { return &gClockOpensToday; }
MSBD_INTERNAL BOOL *MSBDCC_gTodayNotifications_ref(void) { return &gTodayNotifications; }
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gCCAutoAddUntold_ref(void) { return &gCCAutoAddUntold; }
#endif
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gDMBannerChosen_ref(void) { return &gDMBannerChosen; }
#endif
#if DEBUG
MSBD_INTERNAL uint64_t *MSBDCC_gDMBannerPublished_ref(void) { return &gDMBannerPublished; }
#endif
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gDMCCStyleChosen_ref(void) { return &gDMCCStyleChosen; }
#endif
#if DEBUG
MSBD_INTERNAL uint64_t *MSBDCC_gDMCCStylePublished_ref(void) { return &gDMCCStylePublished; }
#endif
#if DEBUG
MSBD_INTERNAL UIView * __strong *MSBDCC_gTNBox_ref(void) { return &gTNBox; }
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_gTNPanel_get(void) { return gTNPanel; }
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, DMTNRow *> * __strong *MSBDCC_gTNRows_ref(void) { return &gTNRows; }
#endif
#if DEBUG
MSBD_INTERNAL UIStackView * MSBDCC_gTNStack_get(void) { return gTNStack; }
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDCC_gTNTestLong_ref(void) { return &gTNTestLong; }
#endif
#if DEBUG
MSBD_INTERNAL UIScrollView * MSBDCC_gTodayList_get(void) { return gTodayList; }
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_gTodayPanel_get(void) { return gTodayPanel; }
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDCC_gTodayProbeOn_ref(void) { return &gTodayProbeOn; }
#endif
#if DEBUG
MSBD_INTERNAL UIViewController * __strong *MSBDCC_gTodayVC_ref(void) { return &gTodayVC; }
#endif
