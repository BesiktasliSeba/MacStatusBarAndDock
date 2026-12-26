// test-barends.m: the menu bar's two ends (1.8.8.1; the owner, 21 Nov: in portrait, on the smaller iPads, do the app's menus in the bar meet the right
// side?). The real code of the bar's layout, cut out of statusbar/StatusBar.x by test-barends.sh (region.inc: from the end of the traffic lights to
// the bar items' colour -- the menu titles, the date, the clock, the Spotlight and Control Center icons, the status icons' shift, our Wi-Fi, VPN,
// mute and SSH icons) with the real helpers it calls (DMLayoutTitle, DMAMTitleWidth, DMBattCCLayout, DMWiFiLayoutIcon, DMMuteIcon, DMVPNGlyph,
// DMDateString, DMTimeString, ...), run on the Mac (Mac Catalyst, the real UIKit and fonts) in a bar of each iPad's portrait width and each Menu Bar
// Size. iPadOS's own status icons are views of their real sizes: UIKit's status bar artwork on the Mac (the "Black_" images iPadOS's bar draws: a
// VPN badge read there is ours too, DMVPNGlyph), the Wi-Fi, cellular and battery views' sizes for the iPad's icon size, x the size's icon scale.
// Stand-ins: the app in front, its own menus, the switches, the menus' openers. Usage: t <mode> [dump file]; modes: table (the numbers), check.
// 1.8.8.2 (with F3, the AirPods menu): the right end's two buttons over iPadOS's own items are the real code too (AirPodsMenu.h's
// DMAirPodsLayoutButton, BatteryMenu.h's DMBattLayoutButton: buttons.inc), on iPadOS's bar as they read it (TBar: its regions' display items,
// each with its item and its view; SystemStatusUI's class names, 17 and 18, which the Mac has none of; 15/16's differ only in name): the AirPods item is
// the Bluetooth item's glyph and its headset battery, the battery item its percentage and its glyph. C9: no title's touch area meets one of
// the right end's; C10: the AirPods button over its whole item and the battery's over its own, after the layout, from either date state.
// TB_AP_GLYPH (test-barends.sh sets it where the tree's F3 covers the glyph alone: the 1.8.8.1.1 rework, DMAPBluetoothState): a fifth right
// end, iPadOS's AirPods item as its glyph alone (iPadOS 17/18's AirPods, no level), the first thing of it, the bar's data saying headphones.
// 1.8.8.2 (Scroll Menus That Don't Fit): statusbar/MenuStrip.h is the real code too (menustrip.inc, with common/MenuStrip.h), and every bar runs
// with the switch off (the checks above, the bar as the two ends' rule lays it out) and on (the same checks, and S1-S9 on the strip where that rule
// left the app's last menus out: every title reachable, whole and inside its room, ours fixed, the chevrons, the moves, none under an open menu,
// as before where it did not); S10 the same with no window engine, no Display and no Audio (Go then the strip's last title).
// 1.8.9.5 (the owner, 4 Dec: Safari on the 11" in landscape, its titles stopped at the middle, a wide empty gap before our Go): no half-bar cap, the
// titles use the room up to the right end (C2: where one is left out, the room left before the right end is less than the next one needs; no gap
// inside the menus wider than one title gap), the Live Activities' pills part of the right end (a stand-in pill with the most right end), and the
// strip's chevron right after its last title shown with ours right after it (S2), the strip's room ending there (S8, S11).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <CoreText/CoreText.h>
#include <float.h>
#define DEBUG 0
#include "BarEnds.h"                    // (the tree's, a made-to-fail copy, or empty: before 1.8.8.1 there is none)
#include "../common/MenuBarSize.h"
#include "../common/PixelGrid.h"
#include "../common/BatteryMenu.h"
#include "../common/AppMenuRules.h"
#include "../common/AirPodsMenu.h"
#include "../common/BarStatusIcon.h"    // (1.9.5.2: which views in the bar are status icons; the helpers of the pointer are none: test-barstatusicon.sh)
#include "DotsNotch.h"                   // (1.8.9.7: common/DotsNotch.h, or a made-to-fail copy: test-barends.sh)
#ifndef TB_AP_GLYPH
#define TB_AP_GLYPH 0
#endif
#define kNR (TB_AP_GLYPH ? 5 : 4)   // (the right ends: light, heavy, the most, the AirPods item first; with TB_AP_GLYPH its glyph alone first too)

// ---- stand-ins: SpringBoard's app, our button class, the switches and what the layout asks ----
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier, *displayName;
@end
@implementation SBApplication
@end
@interface DMAXButton : UIButton
@property (nonatomic, copy) NSString *(^axLabel)(void);
@property (nonatomic, copy) NSString *(^axValue)(void);
@end
@implementation DMAXButton
@end
static void DMLog(NSString *s) { (void)s; }
static BOOL DMButtonPointerEffects(void) { return NO; }
static CGFloat gK = 1.0, gBarH = 24.0;
static CGFloat DMBarItemScale(UIView *fg) { return gK; }
static CGFloat DMBarCopyHeight(UIView *fg) { return gBarH; }
static NSString *MSBDAXJoin(NSArray *a) { return [a componentsJoinedByString:@", "]; }
static NSString *MSBDAXWiFiDetails(BOOL a, NSInteger b, NSInteger c) { return @""; }
static BOOL gAMOn = YES, gFinderOn = YES, gShowSpotlight = YES, gClockOpensToday = YES, gVPNActive = NO, gSSHActive = NO, gAudioTabShown = NO, gBattMenuOn = YES;
static BOOL gAirPodsMenuOn = YES, gAPSourcesStarted = NO;
static BOOL gWiFiMenuOn = YES, gMuteOn = NO, gDispWanted = NO, gShowSeconds = YES, gMuteIconShown = NO, gCCIconLit = NO;
static NSString *gVPNConfigName = @"";
static CGFloat gStatusIconsLeft = 0;
static CGFloat gPill16IconsLead = 0;
static unsigned gDMLocaleGen = 0;
static NSLocale *gLocale; static NSDate *gNow;
static NSLocale *TLocale(void) { return gLocale; }
static NSDate *TNow(void) { return gNow; }
typedef enum { DMEngineNone = 0, DMEngineAerial = 1 } DMEngine;
static DMEngine gTEngine = DMEngineAerial;   // (windowing on: Window is one of our titles; S10: none, windowing off)
static BOOL gTNoExtras = NO;   // (S10: no display connected and nothing playing: neither Display nor Audio, Go our last title)
static DMEngine DMActiveEngine(void) { return gTEngine; }
static BOOL DMSMEngine(void) { return NO; }
static id DMNativeActiveApp(void) { return nil; }
static BOOL DMFinderNamedInBar(void) { return NO; }
static BOOL DMDispMenuWanted(void) { return gDispWanted; }
static BOOL DMCCPanelWanted(void) { return NO; }
static BOOL DMMuteIconWanted(void) { return gMuteOn; }
static void DMReadRingerState(void) {}
static BOOL DMSSHSessionActive(void) { return NO; }
static BOOL DMWiFiAssociated(void) { return YES; }
static NSInteger DMWiFiBars(void) { return 3; }
static BOOL DMWiFiPowered(void) { return YES; }
static NSString *DMWiFiCurrentName(void) { return @"net"; }
static NSArray<NSString *> *gAppMenus;
static NSString *gTFrontBundle = @"com.example.app";   // (the app in front: another one for S7b)
static void DMAMFrontSeen(SBApplication *app) {}
static void DMAMFrontSeenOn(SBApplication *app, int display) {}   // (B69, 1.8.8.2: each display's bar asks for its own app; unused before it)
static NSArray<NSString *> *DMAMTitlesToLay(UIView *fg, NSString *bundle) { return bundle.length ? gAppMenus : @[]; }
static void DMOpenAppMenu(UIButton *b) {} static void DMOpenAppOwnMenu(UIButton *b) {} static void DMOpenEditMenu(UIButton *b) {}
static void DMOpenGoMenu(UIButton *b) {} static void DMOpenWindowMenu(UIButton *b) {} static void DMDispMenuOpen(UIButton *b) {}
static void DMOpenAudioMenu(UIButton *b) {} static void DMOpenFinderFileMenu(UIButton *b) {} static void DMOpenFinderViewMenu(UIButton *b) {} static void DMFinderDesktopViewMenuOpen(UIButton *b) {}
static void DMOpenSpotlight(void) {} static void DMToggleTodayViewFrom(UIButton *b) {} static void DMOpenVPNMenu(UIButton *b) {}
static void DMOpenSSHMenu(UIButton *b) {} static void DMOpenWiFiMenu(UIButton *b) {} static void DMBattOpenControlCenter(UIButton *b) {}
static void DMBattInsideBar(UIView *fg) {}
static void DMBattHoldBar(UIView *fg) {}
static CGFloat DMLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k);   // (a stand-in pill, below: never before 12 pt past the middle, MSBDLARoom)
#define MSBD_BAR_TOP(bar, y) round(y)   // (Ext15Desktop.h, as on the iPad's own bar: an icon's top, in whole points)
static CGFloat DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *timeFont, CGFloat k) { return left; }   // (1.8.9.2's Memory Monitor
                                                                    //  item, MemoryMenu.h: off by default, where it returns left as it is)
static BOOL DMSBUseSTUI(void) { return YES; }   // (SystemStatusUI's names: the Mac has none of them, so the stand-ins below are the only ones)
static void DMAPCheck(void) {} static void DMAPStartSources(void) {} static void DMOpenAirPodsMenu(UIButton *b) {} static void DMOpenBatteryMenu(UIButton *b) {}
static BOOL gAPWatchStarted = YES; static int gAPHeadphonesOn = 0; static void DMAPWatchStart(void) {}   // (1.8.8.2: our own headphones icon, none here: no headphones)
static CFTimeInterval gAPHeadphonesSince = 0;   // (the review of 1.8.8.2: the wait after the headphones come)
static const void *kAirPodsIconKey = &kAirPodsIconKey;
static NSString *DMAPAXValue(void) { return @""; } static NSString *DMBattAXValue(void) { return @""; }
static void DMAMTitleTouchEnded(void) {}   // (F-7b: a title's touch ended: test-appmenushold)
// (Scroll Menus That Don't Fit, 1.8.8.2: its switch, set per pass; no menu open, unlocked, the iPad's own bar, no animation)
static BOOL gScrollMenus = NO;
static UIView *gOverlay = nil;
static int gStripCloses = 0;
static void DMCloseOverlay(void) { gStripCloses++; gOverlay = nil; }   // (one of our menus closed: S9)
static NSHashTable *gCopies = nil;
static BOOL DMBarLockedNow(void) { return NO; }
static UIScreen *DMExternalScreenOf(UIView *v) { return nil; }
static BOOL MSBReduceMotion(void) { return YES; }
static BOOL DMTestFlag(const char *path) { return NO; }
#define DM_FEATURE_MARK(name) do {} while (0)
#define KEY(n) static const void *n = &n;
KEY(kAppLabelKey) KEY(kAppButtonKey) KEY(kAppPillKey) KEY(kFileLabelKey) KEY(kFileButtonKey) KEY(kFilePillKey) KEY(kEditLabelKey) KEY(kEditButtonKey)
KEY(kEditPillKey) KEY(kViewLabelKey) KEY(kViewButtonKey) KEY(kViewPillKey) KEY(kGoLabelKey) KEY(kGoButtonKey) KEY(kGoPillKey) KEY(kWinLabelKey)
KEY(kWinButtonKey) KEY(kWinPillKey) KEY(kDispLabelKey) KEY(kDispButtonKey) KEY(kDispPillKey) KEY(kAudioLabelKey) KEY(kAudioButtonKey)
KEY(kAudioPillKey) KEY(kDateProxyKey) KEY(kClockButtonKey) KEY(kSpotIconKey) KEY(kSpotButtonKey) KEY(kSpotLockHidKey) KEY(kShiftedKey)
KEY(kTrailShiftKey) KEY(kClockShiftKey) KEY(kVPNIconKey) KEY(kVPNButtonKey) KEY(kSSHIconKey) KEY(kSSHButtonKey) KEY(kIconsStartKey)
KEY(kIconsRecheckKey) KEY(kIconsBornKey) KEY(kIconsSlowLookKey) KEY(kCCIconKey) KEY(kCCButtonKey) KEY(kCCPillKey) KEY(kWiFiIconKey) KEY(kWiFiButtonKey)
KEY(kMuteIconKey) KEY(kBarDateOffKey) KEY(kAMTitleButtonsKey) KEY(kAirPodsButtonKey) KEY(kBattButtonKey)
KEY(kStripStateKey) KEY(kStripHandlerKey) KEY(kStripPrevIconKey) KEY(kStripPrevButtonKey) KEY(kStripNextIconKey) KEY(kStripNextButtonKey) KEY(kBarLookLockedKey)
static BOOL gDMBarDateTurn = NO;
static char gAMLabelKeys[kMSBDAppMenuSlots], gAMButtonKeys[kMSBDAppMenuSlots], gAMPillKeys[kMSBDAppMenuSlots];
@interface UIView (TBarEnds)
- (void)dm_layoutLogoBody;
@end

// ---- iPadOS's bar as the buttons read it (as test-airpodsmenu.m's stand-in of the 17.6.1 / 18.2 SystemStatusUI decompiles) ----
@interface TStatusItem : NSObject
@end
@implementation TStatusItem
@end
@interface STUIStatusBarBatteryItem : TStatusItem
@end
@implementation STUIStatusBarBatteryItem
@end
@interface STUIStatusBarBluetoothItem : TStatusItem
@end
@implementation STUIStatusBarBluetoothItem
+ (NSString *)batteryDisplayIdentifier { return @"batteryDisplayIdentifier"; }
@end
@interface TDisplayItem : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) id item;
@property (nonatomic, strong) UIView *view;
@end
@implementation TDisplayItem
@end
@interface TRegion : NSObject
@property (nonatomic, copy) NSArray *displayItems;
@end
@implementation TRegion
@end
#if TB_AP_GLYPH
@interface TBTEntry : NSObject   // (the bar's merged data, as F3's DMAPBluetoothState reads it: -currentAggregatedData's -bluetoothEntry's -state)
@property (nonatomic) long long state;
@end
@implementation TBTEntry
@end
@interface TBarData : NSObject
@property (nonatomic, strong) TBTEntry *bluetoothEntry;
@end
@implementation TBarData
@end
#endif
@interface TBar : UIView
@property (nonatomic, strong) NSDictionary *regions;
@end
@implementation TBar
#if TB_AP_GLYPH
- (id)currentAggregatedData {   // (connected headphones, 2, as iPadOS gives them: AirPodsMenu.h MSBD_AP_BT_HEADPHONES)
    TBarData *d = [TBarData new]; d.bluetoothEntry = [TBTEntry new]; d.bluetoothEntry.state = MSBD_AP_BT_HEADPHONES; return d;
}
#endif
@end

static BOOL DMStatusIconShown(UIView *v, Protocol *item) __attribute__((unused));
static BOOL DMStatusIconShown(UIView *v, Protocol *item) { return MSBDBarIconShown(v, item); }   // (MSBDBarLook.x, its debug switch aside)
// ---- the real code (test-barends.sh cuts it out) ----
#include "consts.inc"
#include "helpers.inc"
#include "appmenus.inc"
#include "batt.inc"
#include "wifi.inc"
#include "late.inc"
// (a strip refused for its room: its numbers, for S0)
static int gStripRefused = 0;
#define MSBD_STRIP_REFUSED(fg, in) (gStripRefused = 1, gStripRefusedIn = *(in))
#include "MenuStripC.h"
static MSBDStripIn gStripRefusedIn;
#include "menustrip.inc"            // (statusbar/MenuStrip.h, its common/MenuStrip.h as MenuStripC.h: test-barends.sh)
// A scroll pan as UIKit hands one to the strip's handler (S11): its location, translation and state as given.
@interface TPan : UIPanGestureRecognizer
@property (nonatomic) CGPoint tLoc, tMove;
@end
@implementation TPan
- (CGPoint)locationInView:(UIView *)v { (void)v; return self.tLoc; }
- (CGPoint)translationInView:(UIView *)v { (void)v; return self.tMove; }
- (UIGestureRecognizerState)state { return UIGestureRecognizerStateChanged; }
@end
// A touch where the test puts it (S11c: what the strip's handler lets its recognizers receive), in the copy's own coordinates.
@interface TTouchAt : UITouch
@property (nonatomic) CGPoint tAt;
@end
@implementation TTouchAt
- (CGPoint)locationInView:(UIView *)v { (void)v; return self.tAt; }
@end

// (the copy as a view whose layout pass is ours, for the strip's own moves -- DMStripGo lays the copy out again by -layoutIfNeeded; only then)
static BOOL gTFGLayout = NO;
@interface TFG : UIView
@end
@implementation TFG
- (void)layoutSubviews { [super layoutSubviews]; if (gTFGLayout) [self dm_layoutLogoBody]; }
@end

// ---- one bar ----
typedef struct {
    double w; int size; int home;      // the bar's width (pt), Menu Bar Size 0 Default 1 Medium 2 Large, a Home-button iPad (a 20 pt bar at Default)
    int right;                         // the right end: 0 light, 1 heavy, 2 the most iPadOS 15-18 shows at once with ours, 3 the AirPods item first, 4 its glyph alone first (TB_AP_GLYPH)
    int left;                          // the titles: 0 Home Screen (Finder, Edit, Go, Window), 1 an app with 4 menus, 2 a full-screen app, its 7 menus, Display, Audio;
                                       //  1.8.9.5, the real sets as iPadOS's apps give them (as recorded for 1.8.8), a display connected: 3 Safari (File, View,
                                       //  History, Bookmarks, Tabs), 4 Maps (File, View, Bookmarks, Actions), 5 Settings (none of its own)
    int rtl, region, startOff;         // right to left; an item in iPadOS's other region in the right half; the copy starting with its date given up
    const char *locale;                // the date's and time's language and region
} TScene;
typedef struct { double rightLead, titlesEnd, leftEnd, half, dateW, room, timeLead, timeSlack; int dateShown, titles, oursCut, amShown; char names[400];
                 int stripOurs;                                                                // (Scroll Menus That Don't Fit: ours are titles of the strip)
                 double titleBtnEnd, rightBtnLead; const char *rightBtn;                      // (C9: the titles' touch areas' end, the right end's first touch area and whose)
                 int apItem, apBtn, apCovers, battBtn, battCovers, apOverBatt; double apA, apB, itemA, itemB;   // (C10: the two buttons over their items)
                 double visEnd, innerMin, innerMax; int inner, leftOut, pill; double need, nameCut; char nextName[40]; } TResult;   // (C2, 1.8.9.5: the room used, the gaps inside)
static TScene gS;
// The app's titles the bar lays out (309, KT 17 Dec: a View menu whatever is in front): with an app in front, one of ours where it has no View of
// its own (Settings), as MSBDBarLayout.x adds it (AppMenuRules.h MSBDAppMenuTitlesWithView); the Home Screen keeps the desktop's own View.
static NSArray<NSString *> *TWant(void) { return gS.left ? MSBDAppMenuTitlesWithView(gAppMenus) : gAppMenus; }
static double gLeftEnd;   // (where the left end stops without titles: the logo, or the traffic lights)
static UIView *gTrailing, *gContainer, *gTimeLabel, *gRegion;
static UIView *gAPGlyph, *gAPBatt, *gBattPct, *gBattBody;   // (iPadOS's AirPods item, its glyph and headset battery; the battery item's two views)
static TBar *gBar;
static UIView *DMTrailingContainer(UIView *fg) { return gTrailing; }
// (1.8.9.5: a Live Activity's pill with the most right end, 64 pt x k, placed as LiveActivities.h's DMLALayoutPills places its pills -- left of the
//  status icons and ours, 10 pt x k before them, only where the room from 12 pt x k past the middle holds it (MSBDLARoom) --; with the left half's
//  cap gone, the titles end a title gap before it: C1, C9)
#include "../common/LiveActivities.h"
@interface TLAPill : UIView
@end
@implementation TLAPill
@end
static const void *kTLAPillKey = &kTLAPillKey;
static CGFloat DMLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {
    UIView *p = objc_getAssociatedObject(fg, kTLAPillKey);
    if (!p) { p = [TLAPill new]; p.hidden = YES; [fg addSubview:p]; objc_setAssociatedObject(fg, kTLAPillKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    double w = 64.0 * k, end = left - round(10.0 * k);
    if (gS.right != 2 || left >= CGFLOAT_MAX || MSBDLARoom(end, fg.bounds.size.width, round(12.0 * k)) < w) { p.hidden = YES; return left; }
    CGFloat H = MIN(round(18.0 * k), DMBarCopyHeight(fg) - 4.0);
    p.frame = DMBarRect(fg, DMBarRTL(fg), CGRectMake(end - w, round(midY - H / 2.0), w, H));
    p.hidden = NO;
    return end - w;
}
#include "buttons.inc"
// (1.8.9.7: iPadOS's multitasking dots in the bar, as DMDotsNotchFor finds them on an iPad: none in every block but D -- every engine user's bar,
//  the dump compared before / after --; in D, set per bar: their middles in leading coordinates and the dots view's half width)
static int gTDotsN = 0; static double gTDotsMid[3], gTDotsHalf = 15.0;
static MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {
    MSBDNotch z; memset(&z, 0, sizeof z);
    for (int i = 0; i < gTDotsN; i++) MSBDNotchAdd(&z, gTDotsMid[i], gTDotsHalf, kTitleGap * k);
    return z;
}

static UIImage *TArt(NSString *n) { return ((id (*)(id, SEL, id))objc_msgSend)([UIImage class], NSSelectorFromString(@"kitImageNamed:"), [@"Black_" stringByAppendingString:n]); }
static CGSize TStatusSize(const char *cls, const char *sel, long bars) {   // (UIKit's status bar views' sizes for the iPad's icon size, 14)
    Class c = objc_getClass(cls); SEL s = sel_registerName(sel);
    if (!c || ![c respondsToSelector:s]) return CGSizeZero;
    if (bars) return ((CGSize (*)(id, SEL, long, long))objc_msgSend)(c, s, bars, 14);
    return ((CGSize (*)(id, SEL, long))objc_msgSend)(c, s, 14);
}
static UIFont *TBarFont(void) { return [UIFont systemFontOfSize:12.0 * gK weight:UIFontWeightMedium]; }
static UIView *TItem(double w, double h) { UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, h)]; return v; }
static UIView *TText(NSString *s) { UILabel *l = [UILabel new]; l.font = TBarFont(); l.text = s; [l sizeToFit]; return l; }
static UIView *TArtItem(NSString *n) { UIImage *i = TArt(n); return TItem(i ? i.size.width * gK : 12.0 * gK, i ? i.size.height * gK : 10.0 * gK); }
// iPadOS's status icons, leading to trailing, as its trailing region holds them (the stock Wi-Fi item is ours while Wi-Fi Menu is on: hidden).
// The AirPods item (iPadOS's Bluetooth item while it shows a headset's battery: F3's AirPods button goes over it) is two views, its glyph and the
// headset battery (10 x 5 pt x k, as test-airpodsmenu's world), right before the battery item's percentage and glyph. Level 3: the AirPods item is
// the first thing of the right end (Wi-Fi off with Wi-Fi Menu off, none of ours): its button is the right end's first touch area.
static UIView *TAirPods(NSMutableArray *a) { gAPGlyph = TArtItem(@"BTHeadphones"); [a addObject:gAPGlyph]; gAPBatt = TItem(10.0 * gK, 5.0 * gK); [a addObject:gAPBatt]; return gAPGlyph; }
static NSArray<UIView *> *TStatusIcons(int level) {
    NSMutableArray *a = [NSMutableArray array];
    CGSize batt = TStatusSize("_UIStatusBarBatteryView", "_batterySizeForIconSize:", 0), cell = TStatusSize("_UIStatusBarCellularSignalView", "_intrinsicContentSizeForNumberOfBars:iconSize:", 4);
    gAPGlyph = gAPBatt = nil;
    if (level == 2) {
        [a addObject:TArtItem(@"Location")]; [a addObject:TArtItem(@"Alarm")]; [a addObject:TItem(15.0 * gK, 10.0 * gK)];   // (a Focus glyph: Sleep's bed, wider than Do Not Disturb's moon)
        [a addObject:TArtItem(@"RotationLock")]; [a addObject:TArtItem(@"AirPlay")]; TAirPods(a); [a addObject:TArtItem(@"DataTypeiOSHotspot")];
        [a addObject:TText(@"Carrier Name")]; [a addObject:TItem(cell.width * gK, cell.height * gK)]; [a addObject:TText(@"5G")];
    } else if (level == 1) {
        [a addObject:TArtItem(@"Location")]; [a addObject:TArtItem(@"Alarm")]; [a addObject:TArtItem(@"QuietMode")]; [a addObject:TArtItem(@"RotationLock")]; TAirPods(a);
    } else if (level == 3) TAirPods(a);
    else if (level == 4) { gAPGlyph = TArtItem(@"BTHeadphones"); [a addObject:gAPGlyph]; }   // (the glyph alone, no headset battery: the bar's data says headphones, TBar)
    gBattPct = TText(@"100%"); [a addObject:gBattPct];
    gBattBody = TItem((batt.width + 2.5) * gK, batt.height * gK); [a addObject:gBattBody];   // (the body and its pin: 26.5 x 12 at Default, MenuBarSize.h)
    if (level == 2) [a addObject:TItem(6.0 * gK, 6.0 * gK)];   // (the camera / microphone dot)
    return a;
}
static TDisplayItem *TDI(NSString *ident, id item, UIView *v) { TDisplayItem *d = [TDisplayItem new]; d.identifier = ident; d.item = item; d.view = v; return d; }
static void TSetLocale(const char *l) { gLocale = [NSLocale localeWithLocaleIdentifier:@(l)]; gDMLocaleGen++; }

static UIView *TBuild(void) {
    gK = MSBDMenuBarSizeScale(gS.size);
    gBarH = gS.size ? MSBDMenuBarSizeHeight(gS.size, 0) : (gS.home ? 20.0 : 24.0);
    gVPNActive = gS.right == 2; gSSHActive = gS.right == 2; gMuteOn = gS.right == 1 || gS.right == 2; gWiFiMenuOn = gS.right < 3;
    gDispWanted = gS.left >= 2 && !gTNoExtras; gAudioTabShown = gS.left == 2 && !gTNoExtras;
    gAppMenus = gS.left == 2 ? @[@"File", @"View", @"Insert", @"Format", @"Arrange", @"Bookmarks", @"Help"] : gS.left == 1 ? @[@"File", @"View", @"History", @"Bookmarks"]
              : gS.left == 3 ? @[@"File", @"View", @"History", @"Bookmarks", @"Tabs"] : gS.left == 4 ? @[@"File", @"View", @"Bookmarks", @"Actions"] : @[];
    TSetLocale(gS.locale);
    double inset = gS.home ? 12.0 : 20.0;   // (the bar's own edge room, either end)
    gBar = [[TBar alloc] initWithFrame:CGRectMake(0, 0, gS.w, gBarH)];   // (the status bar; the copy, fg, its foreground view)
    UIView *fg = [[TFG alloc] initWithFrame:gBar.bounds]; [gBar addSubview:fg];
    for (int d = 0; d < 2; d++) { gStripBundle[d] = nil; gStripFirst[d] = nil; }   // (each bar from the strip's start)
    if (gS.rtl) gBar.semanticContentAttribute = fg.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    BOOL rtl = gS.rtl;
    // iPadOS's leading region: the time (its date label hidden: ours is drawn); its trailing region: the status icons, right-aligned, 6 pt apart
    gContainer = [[UIView alloc] initWithFrame:DMBarRect(fg, rtl, CGRectMake(inset, 0, gS.w / 2.0 - inset, gBarH))];
    gContainer.semanticContentAttribute = fg.semanticContentAttribute;
    UILabel *time = [UILabel new]; time.font = DMTabularFont(TBarFont()); time.text = DMTimeString(); [time sizeToFit];
    time.frame = DMBarRect(gContainer, rtl, CGRectMake(0, (gBarH - time.bounds.size.height) / 2.0, time.bounds.size.width, time.bounds.size.height));
    [gContainer addSubview:time]; gTimeLabel = time;
    if (gS.right == 2) {   // (screen recording: a red pill around the time, in the time's region -- the clock keeps the icons clear of it)
        UIView *pill = [[UIView alloc] initWithFrame:CGRectInset(time.frame, -6.0 * gK, 0)]; [gContainer addSubview:pill];
    }
    [fg addSubview:gContainer];
    gTrailing = [[UIView alloc] initWithFrame:DMBarRect(fg, rtl, CGRectMake(gS.w / 2.0, 0, gS.w / 2.0 - inset, gBarH))];
    NSArray<UIView *> *icons = TStatusIcons(gS.right);
    double x = gTrailing.bounds.size.width;
    for (UIView *v in [icons reverseObjectEnumerator]) {
        x -= v.bounds.size.width;
        v.frame = DMBarRect(gTrailing, rtl, CGRectMake(x, (gBarH - v.bounds.size.height) / 2.0, v.bounds.size.width, v.bounds.size.height));
        [gTrailing addSubview:v];
        x -= 6.0;
    }
    [fg addSubview:gTrailing];
    NSMutableArray *dis = [NSMutableArray array];   // (the trailing region's display items: the AirPods item's two, the battery's two, a plain item each other icon)
    STUIStatusBarBluetoothItem *bt = [STUIStatusBarBluetoothItem new]; STUIStatusBarBatteryItem *bi = [STUIStatusBarBatteryItem new];
    for (UIView *v in icons) {
        if (v == gAPGlyph) [dis addObject:TDI(@"defaultDisplayIdentifier", bt, v)];
        else if (v == gAPBatt) [dis addObject:TDI(@"batteryDisplayIdentifier", bt, v)];
        else if (v == gBattPct) [dis addObject:TDI(@"percentDisplayIdentifier", bi, v)];
        else if (v == gBattBody) [dis addObject:TDI(@"iconDisplayIdentifier", bi, v)];
        else [dis addObject:TDI(@"item", [TStatusItem new], v)];
    }
    TRegion *trailRegion = [TRegion new]; trailRegion.displayItems = dis;
    TRegion *otherRegion = [TRegion new]; otherRegion.displayItems = @[];
    gRegion = nil;
    if (gS.region) {   // (iPadOS's other region: a temporary item placed by iPadOS itself, 2 pt right of the bar's middle; ours never move it)
        UIView *reg = [[UIView alloc] initWithFrame:fg.bounds]; reg.userInteractionEnabled = NO;
        UIView *item = TItem(40.0 * gK, 12.0 * gK); item.frame = DMBarRect(fg, rtl, CGRectMake(gS.w / 2.0 + 2.0, (gBarH - 12.0 * gK) / 2.0, 40.0 * gK, 12.0 * gK));
        [reg addSubview:item]; [fg addSubview:reg]; gRegion = item;
        otherRegion.displayItems = @[TDI(@"item", [TStatusItem new], item)];
    }
    gBar.regions = @{ @"trailing": trailRegion, @"other": otherRegion };
    if (gS.startOff) objc_setAssociatedObject(fg, kBarDateOffKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return fg;
}

@implementation UIView (TBarEnds)
- (void)dm_layoutLogoBody {
    UIView *fg = self;
    BOOL rtl = DMBarRTL(fg);
    UIView *container = gContainer, *trailing = gTrailing, *timeLabel = gTimeLabel, *dateLabel = nil;
    UIFont *timeFont = TBarFont(), *tabular = DMTabularFont(timeFont);
    ((UILabel *)timeLabel).font = tabular; ((UILabel *)timeLabel).text = DMTimeString();
    CGFloat k = gK, barH = gBarH;
    CGFloat baseLeft = DMBarLead(fg, rtl, DMBarUntransformed(container));
    CGPoint timeCentre = [timeLabel.superview convertPoint:timeLabel.center toView:fg];
    BOOL locked = NO, lookWasLocked = NO;
    // (the logo as the layout sizes it, MenuBarSize.h; the traffic lights while an app is full screen)
    CGRect ink100; CGFloat logoSize = timeFont.pointSize + 3.5;
    if (DMLogoInkAt100(&ink100)) logoSize = MSBDMenuBarLogoInk(gS.size, barH, timeFont.pointSize) / (ink100.size.height / 100.0);
    UILabel *logo = [UILabel new]; logo.text = [NSString stringWithFormat:@"%C", (unichar)0xF8FF]; logo.font = [UIFont systemFontOfSize:logoSize weight:UIFontWeightSemibold]; [logo sizeToFit];
    CGRect lf = CGRectMake(baseLeft, 0, logo.bounds.size.width, logo.bounds.size.height);
    BOOL wantLights = gS.left == 2;
    CGRect lightsL = CGRectZero;
    CGFloat titlesStart = CGRectGetMaxX(lf) + kAppGap * k;
    if (wantLights) { lightsL = CGRectMake(CGRectGetMaxX(lf) + (kAppGap - 4.0) * k, 0, 20.0 * k * 3.0, barH); titlesStart = CGRectGetMaxX(lightsL) + (kAppGap - 4.0) * k; }
    gLeftEnd = wantLights ? CGRectGetMaxX(lightsL) - 4.0 * k : CGRectGetMaxX(lf);
    SBApplication *frontApp = nil;
    if (gS.left) { frontApp = [SBApplication new]; frontApp.bundleIdentifier = gTFrontBundle; frontApp.displayName = gS.left == 2 ? @"Microsoft PowerPoint" : gS.left == 4 ? @"Maps" : gS.left == 5 ? @"Settings" : @"Safari"; }
    NSString *appName = frontApp ? frontApp.displayName : @"Finder";
    UIScreen *barTV = nil;   // (B69, 1.8.8.2: the bar's TV, none: the iPad's own bar; unused before it)
#include "region.inc"
}
@end

// ---- what was laid out, in leading coordinates ----
static CGFloat TLead(UIView *fg, UIView *v) { CGRect r = [v.superview convertRect:v.frame toView:fg]; return DMBarLead(fg, DMBarRTL(fg), r); }
static CGFloat TTrail(UIView *fg, UIView *v) { CGRect r = [v.superview convertRect:v.frame toView:fg]; return DMBarTrail(fg, DMBarRTL(fg), r); }
static BOOL TShown(UIView *v) { return v && !v.hidden && v.alpha > 0.01 && v.bounds.size.width >= 1.0; }
static TResult TMeasure(UIView *fg) {
    TResult r; memset(&r, 0, sizeof r);
    r.rightLead = DBL_MAX; r.titlesEnd = 0; r.half = gS.w / 2.0 - 24.0;
    const void *titleKeys[] = { kAppLabelKey, kFileLabelKey, kEditLabelKey, kViewLabelKey, &gAMLabelKeys[0], &gAMLabelKeys[1], &gAMLabelKeys[2], &gAMLabelKeys[3],
                                &gAMLabelKeys[4], &gAMLabelKeys[5], &gAMLabelKeys[6], kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    NSMutableArray<UILabel *> *shown = [NSMutableArray array];
    for (unsigned i = 0; i < sizeof titleKeys / sizeof titleKeys[0]; i++) {
        UILabel *l = objc_getAssociatedObject(fg, titleKeys[i]);
        if (!TShown(l)) continue;
        r.titles++; r.titlesEnd = MAX(r.titlesEnd, TTrail(fg, l));
        [shown addObject:l];
    }
    [shown sortUsingComparator:^NSComparisonResult(UILabel *a, UILabel *b) { return TLead(fg, a) < TLead(fg, b) ? NSOrderedAscending : NSOrderedDescending; }];
    NSMutableArray *names = [NSMutableArray array];
    for (UILabel *l in shown) {
        CGFloat natural = ceil([l.text sizeWithAttributes:@{NSFontAttributeName: l.font}].width);
        [names addObject:[NSString stringWithFormat:@"%@%@", l.text, l.bounds.size.width + 0.5 < natural ? @"~" : @""]];   // (~: cut short)
    }
    for (unsigned i = 0; i < kMSBDAppMenuSlots; i++) if (TShown(objc_getAssociatedObject(fg, &gAMLabelKeys[i]))) r.amShown++;
    const void *ours[] = { kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    BOOL oursWanted[] = { YES, gTEngine != DMEngineNone, gDispWanted, gAudioTabShown };
    for (int i = 0; i < 4 && gS.left; i++) {
        if (!oursWanted[i]) continue;
        UILabel *l = objc_getAssociatedObject(fg, ours[i]);
        CGFloat natural = l.text ? ceil([l.text sizeWithAttributes:@{NSFontAttributeName: l.font ?: TBarFont()}].width) : 1e9;
        if (!TShown(l) || l.bounds.size.width + 0.5 < natural) r.oursCut = 1;
    }
    snprintf(r.names, sizeof r.names, "%s", [[names componentsJoinedByString:@","] UTF8String]);
    if (r.titles == 0) r.titlesEnd = 0;
    DMStripState *sw = objc_getAssociatedObject(fg, kStripStateKey);
    NSMutableArray<UIView *> *items = [NSMutableArray arrayWithArray:shown];
    {   // (the strip's chevrons end the titles too; with ours in the strip, the titles take its whole room, the same from every page)
        UIView *pi = objc_getAssociatedObject(fg, kStripPrevIconKey), *ni = objc_getAssociatedObject(fg, kStripNextIconKey);
        if (TShown(pi)) { r.titlesEnd = MAX(r.titlesEnd, TTrail(fg, pi)); [items addObject:pi]; }
        if (TShown(ni)) { r.titlesEnd = MAX(r.titlesEnd, TTrail(fg, ni)); [items addObject:ni]; }
        r.visEnd = r.titlesEnd;
        if (sw && sw->ours && r.titles) r.titlesEnd = MAX(r.titlesEnd, sw->in.end);
    }
    r.leftEnd = r.titles ? r.titlesEnd : gLeftEnd;
    if (sw && !sw->ours && r.titles) r.leftEnd = MAX(r.leftEnd, sw->stableEnd);   // (the date goes by the page that reaches furthest: MenuStrip.h)
    {   // (C2b: the gaps between the menus' items -- the app's name, the titles, the strip's chevrons -- in leading order)
        [items sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return TLead(fg, a) < TLead(fg, b) ? NSOrderedAscending : NSOrderedDescending; }];
        r.innerMin = 1e9; r.innerMax = -1e9;
        for (NSUInteger i = 1; i < items.count; i++) {
            double g = TLead(fg, items[i]) - TTrail(fg, items[i - 1]);
            r.innerMin = MIN(r.innerMin, g); r.innerMax = MAX(r.innerMax, g); r.inner++;
        }
    }
    {   // (C2a: something left out -- by the two ends' rule, or past the strip's page -- and the room the next item would need)
        CGFloat k = gK, gap = 16.0 * k, slack = 0.0, nextW = 0.0;
        const void *oursK[] = { kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
        BOOL oursW[] = { YES, gTEngine != DMEngineNone, gDispWanted, gAudioTabShown };
        for (int i = 0; i < 4 && gS.left && !(sw && sw->ours); i++) { UILabel *l = objc_getAssociatedObject(fg, oursK[i]); if (TShown(l)) slack += MAX(0.0, kTitleMinShown - l.bounds.size.width); }
        if (sw) {
            MSBDStripOut o = MSBDStripAt(&sw->in, sw->first);
            int nx = o.next ? sw->first + o.count : sw->first > 0 ? sw->first - 1 : -1;
            if (nx >= 0) { r.leftOut = 1; nextW = sw->in.w[nx]; snprintf(r.nextName, sizeof r.nextName, "%s", [sw.names[nx] UTF8String]); }
        } else if (gS.left && r.titles) {
            UIFont *f = TBarFont(); BOOL fileOut = NO;
            NSMutableSet *on = [NSMutableSet set]; for (UILabel *l in shown) [on addObject:l.text ?: @""];
            for (NSString *t in TWant()) if (![on containsObject:t]) { r.leftOut = 1; nextW = MAX(nextW, DMAMTitleWidth(t, f)); if ([t isEqualToString:@"File"]) fileOut = YES; snprintf(r.nextName, sizeof r.nextName, "%s", t.UTF8String); }
            for (int i = 0; i < 4; i++) {
                if (!oursW[i]) continue;
                UILabel *l = objc_getAssociatedObject(fg, oursK[i]);
                NSString *t = @[@"Go", @"Window", @"Display", @"Audio"][i];
                CGFloat nat = ceil([t sizeWithAttributes:@{NSFontAttributeName: l.font ?: [UIFont systemFontOfSize:f.pointSize weight:UIFontWeightRegular]}].width);   // (as the bar draws it)
                if (!TShown(l) || l.bounds.size.width + 0.5 < nat) { r.leftOut = 1; nextW = MAX(nextW, MAX(nat, kTitleMinShown)); snprintf(r.nextName, sizeof r.nextName, "%s", t.UTF8String); }
            }
            if (fileOut) nextW += gap + MAX(DMAMTitleWidth(@"Edit", f), kTitleMinShown);   // (File only with room for Edit after it: StatusBar.x)
        }
        r.need = gap + nextW + slack;
        UILabel *name = objc_getAssociatedObject(fg, kAppLabelKey);
        r.nameCut = TShown(name) ? MAX(0.0, name.intrinsicContentSize.width - name.bounds.size.width) : 0.0;
    }
    // the right end: every item of it that shows (ours and iPadOS's), the Live Activities' pills apart
    NSMutableArray<UIView *> *right = [NSMutableArray array];
    const void *rk[] = { kDateProxyKey, kSpotIconKey, kCCIconKey, kWiFiIconKey, kVPNIconKey, kMuteIconKey, kSSHIconKey };
    for (int i = 0; i < 7; i++) { UIView *v = objc_getAssociatedObject(fg, rk[i]); if (TShown(v)) [right addObject:v]; }
    [right addObject:gTimeLabel];
    for (UIView *v in gTrailing.subviews) if (TShown(v)) [right addObject:v];
    for (UIView *v in gContainer.subviews) if (TShown(v)) [right addObject:v];
    if (gRegion) [right addObject:gRegion];
    UIView *pillV = objc_getAssociatedObject(fg, kTLAPillKey); if (TShown(pillV)) [right addObject:pillV];
    for (UIView *v in right) r.rightLead = MIN(r.rightLead, TLead(fg, v));
    UILabel *date = objc_getAssociatedObject(fg, kDateProxyKey);
    r.dateShown = TShown(date);
    r.dateW = date ? date.bounds.size.width : 0;
    // the touch areas (C9): every title's button, every button of the right end (ours and the two over iPadOS's items)
    const void *titleBtns[] = { kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, &gAMButtonKeys[0], &gAMButtonKeys[1], &gAMButtonKeys[2], &gAMButtonKeys[3],
                                &gAMButtonKeys[4], &gAMButtonKeys[5], &gAMButtonKeys[6], kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey };
    r.titleBtnEnd = -DBL_MAX;
    for (unsigned i = 0; i < sizeof titleBtns / sizeof titleBtns[0]; i++) { UIView *b = objc_getAssociatedObject(fg, titleBtns[i]); if (TShown(b)) r.titleBtnEnd = MAX(r.titleBtnEnd, TTrail(fg, b)); }
    const void *chevs[] = { kStripPrevButtonKey, kStripNextButtonKey, kStripPrevIconKey, kStripNextIconKey };   // (the strip's chevrons: on the titles' side)
    for (int i = 0; i < 2; i++) { UIView *b = objc_getAssociatedObject(fg, chevs[i]); if (TShown(b)) r.titleBtnEnd = MAX(r.titleBtnEnd, TTrail(fg, b)); }
    const void *rightBtns[] = { kAirPodsButtonKey, kBattButtonKey, kWiFiButtonKey, kVPNButtonKey, kSSHButtonKey, kSpotButtonKey, kCCButtonKey, kClockButtonKey };
    const char *rightNames[] = { "AirPods", "battery", "Wi-Fi", "VPN", "SSH", "Spotlight", "Control Center", "clock" };
    r.rightBtnLead = DBL_MAX; r.rightBtn = "none";
    for (int i = 0; i < 8; i++) { UIView *b = objc_getAssociatedObject(fg, rightBtns[i]); if (TShown(b) && TLead(fg, b) < r.rightBtnLead) { r.rightBtnLead = TLead(fg, b); r.rightBtn = rightNames[i]; } }
    UIView *lap = objc_getAssociatedObject(fg, kTLAPillKey);   // (a Live Activity's pill: its card's touch area, DMLAPillAt)
    r.pill = TShown(lap);
    if (r.pill && TLead(fg, lap) < r.rightBtnLead) { r.rightBtnLead = TLead(fg, lap); r.rightBtn = "Live Activity"; }
    // the AirPods button and the battery's over their items (C10), in leading coordinates
    UIView *ap = objc_getAssociatedObject(fg, kAirPodsButtonKey), *bb = objc_getAssociatedObject(fg, kBattButtonKey);
    r.apItem = gAPGlyph != nil; r.apBtn = TShown(ap); r.battBtn = TShown(bb);
    if (r.apItem) { r.itemA = TLead(fg, gAPGlyph); r.itemB = TTrail(fg, gAPGlyph); }
    if (r.apItem && gAPBatt) { r.itemA = MIN(r.itemA, TLead(fg, gAPBatt)); r.itemB = MAX(r.itemB, TTrail(fg, gAPBatt)); }
    if (r.apBtn) { r.apA = TLead(fg, ap); r.apB = TTrail(fg, ap); }
    r.apCovers = r.apItem && r.apBtn && r.apA <= r.itemA + 1e-6 && r.apB >= r.itemB - 1e-6;
    r.battCovers = r.battBtn && TLead(fg, bb) <= MIN(TLead(fg, gBattPct), TLead(fg, gBattBody)) + 1e-6 && TTrail(fg, bb) >= MAX(TTrail(fg, gBattPct), TTrail(fg, gBattBody)) - 1e-6;
    r.apOverBatt = r.apBtn && r.battBtn && r.apB > TLead(fg, bb) + 1e-6 && r.apA < TTrail(fg, bb) - 1e-6;
    // (the time label's place, and how much wider than the label its slot is: the text's width rounded up, BarUnlock.h MSBDTimeLabelWidth)
    UILabel *tl = (UILabel *)gTimeLabel;
    r.timeLead = TLead(fg, tl);
    DMStripState *strip = objc_getAssociatedObject(fg, kStripStateKey); r.stripOurs = strip && strip->ours;
    r.timeSlack = MSBDTimeLabelWidth(tl.bounds.size.width, ceil([tl sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].width)) - tl.bounds.size.width;
    return r;
}
// every frame of ours and the status icons' places, for the before / after comparison and right to left (maskTime: the time label's width only,
// its place apart: C6)
static NSString *TFramesM(UIView *fg, BOOL maskTime) {
    NSMutableArray *rows = [NSMutableArray array], *views = [NSMutableArray array];
    for (UIView *v in fg.subviews) if (v != gContainer && v != gTrailing && (!gRegion || v != gRegion.superview)) [views addObject:v];
    [views addObjectsFromArray:gTrailing.subviews]; [views addObjectsFromArray:gContainer.subviews];
    for (UIView *v in views) {
        if (!TShown(v)) continue;
        NSString *what = [v isKindOfClass:[UILabel class]] ? ((UILabel *)v).text : NSStringFromClass([v class]);
        if (maskTime && v == gTimeLabel) [rows addObject:[NSString stringWithFormat:@"%@@T+%.2f", what, TTrail(fg, v) - TLead(fg, v)]];
        else [rows addObject:[NSString stringWithFormat:@"%@@%.2f+%.2f", what, TLead(fg, v), TTrail(fg, v) - TLead(fg, v)]];
    }
    [rows sortUsingSelector:@selector(compare:)];
    return [rows componentsJoinedByString:@" "];
}
static NSString *TFrames(UIView *fg) { return TFramesM(fg, NO); }

// (portrait: 744 the mini, 768 Air 2 / 9.7", 810 9th gen, 820 Air / 10th gen, 834 11" / 10.5", 1024 12.9"; landscape: 1133, 1180, 1194, 1366; a TV: 1920)
static const double kWidths[] = { 744, 768, 810, 820, 834, 1024, 1133, 1180, 1194, 1366, 1920 };
static int gVShown = 0, gVLand = 0, gVFails = 0, gVOff = 0, gVOffStrips = 0;   // (332: Settings' bars run again with Show Apps' Own Menus off; of them with a strip)   // (V, 309: Settings' bars with View of ours; those in landscape at Default; V checks failed)
#define kNW 11
#define kNPortrait 6
static int TRun(TScene s, TResult *out, NSString **frames, NSString **masked, int layouts) {
    gS = s;
    UIView *fg = TBuild();
    for (int i = 0; i < layouts; i++) [fg dm_layoutLogoBody];
    *out = TMeasure(fg);
    if (frames) *frames = TFrames(fg);
    if (masked) *masked = TFramesM(fg, YES);
    return 0;
}
static int gFails = 0, gTight = 0, gBand = 0, gAPBars = 0, gAPGlyphBars = 0, gPillBars = 0;
static double gTightGap = 1e9; static NSString *gTightAt;
// TB_ONLY (1.8.9.9): only the named blocks of the check, comma-separated: main (the bars, C1-C10 and S0-S9), S10, real (the real title sets),
// D (the multitasking dots), C6 (C6 / C8). A made-to-fail copy runs the block that must catch it instead of every bar before that block: each of
// those copies ran the whole matrix first, ~12 min each on the Intel Mac, and the full test never finished under a 2 h cap (until 1.8.9.9).
static int TBOnly(const char *blk) {
    const char *o = getenv("TB_ONLY");
    if (!o || !*o) return 1;
    size_t n = strlen(blk);
    for (const char *p = o; (p = strstr(p, blk)); p += n)
        if ((p == o || p[-1] == ',') && (p[n] == 0 || p[n] == ',')) return 1;
    return 0;
}
static void TCheck(BOOL ok, NSString *what) {   // (TB_FIRST: stop at the first failure -- the made-to-fail copies)
    if (ok) return;
    gFails++; if (gFails <= 40) printf("FAIL  %s\n", what.UTF8String);
    if (getenv("TB_FIRST")) { fflush(stdout); exit(1); }
}
// C2 (1.8.9.5, no half-bar cap; the owner, 4 Dec): (a) where a title is left out -- by the two ends' rule, or past the strip's page shown -- the
// room left before the right end is less than the next one needs (its width, a title gap, the room kept for ours past their own widths: one
// point of rounding); (b) no gap inside the menus (the app's name, the titles, the strip's chevrons) wider than one title gap, nor narrower (the
// labels on the pixel grid, a chevron's picture narrower than the room counted for it: up to 1.5 pt over, 1 under)
static int gC2LeftOut = 0, gC2Inner = 0; static double gC2MaxUnused = -1e9; static NSString *gC2MaxAt;
static void TC2(TResult r, double k, NSString *tag) {
    double gap = 16.0 * k, unused = r.rightLead - gap - r.visEnd;
    if (r.titles && r.leftOut) { gC2LeftOut++; if (unused > gC2MaxUnused) { gC2MaxUnused = unused; gC2MaxAt = tag; } }
    if (r.inner) gC2Inner++;
    TCheck(!r.titles || !r.leftOut || unused <= r.need + 1.0, [NSString stringWithFormat:@"C2 room left unused with %s left out: %@ (titles to %.1f, right end from %.1f: %.1f pt unused, the next needs %.1f) [%s]", r.nextName, tag, r.visEnd, r.rightLead, unused, r.need, r.names]);
    // C11 (1.9.5.3, 702 and its own fault): the app's name is cut only to give a menu its place: with all of them there whole it never stands cut beside
    // room it would have fitted into. (With iPadOS's dots in the bar it is cut to stay before them.)
    TCheck(r.nameCut <= 0.5 || r.leftOut || gDotsViews.count || unused + 0.5 < r.nameCut, [NSString stringWithFormat:@"C11 the app's name is cut by %.1f pt with %.1f pt free and every menu there: %@ [%s]", r.nameCut, unused, tag, r.names]);
    TCheck(r.inner == 0 || (r.innerMax <= gap + 1.5 && r.innerMin >= gap - 1.0), [NSString stringWithFormat:@"C2 a gap inside the menus is not one title gap: %@ (%.2f..%.2f, a title gap %.1f) [%s]", tag, r.innerMin, r.innerMax, gap, r.names]);
}

// ---- the strip (Scroll Menus That Don't Fit, 1.8.8.2): one bar with the switch on, where the two ends' rule left the app's last menus out ----
static int gStripBars = 0, gStripSame = 0, gStripNoRoom = 0, gStripPages = 0, gStripCut = 0, gStripOursBars = 0, gStripGoLast = 0, gStripGoPair = 0;
static double gStripNoRoomMax = 0; static NSString *gStripNoRoomAt;
static NSArray<UILabel *> *TStripShown(UIView *fg, BOOL ours) {   // (the strip's titles that show, in leading order: our Edit -- and ours with them in it -- and the app's own slots)
    NSMutableArray *a = [NSMutableArray array];
    const void *keys[] = { kEditLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    for (int i = 0; i < (ours ? 5 : 1); i++) { UILabel *e = objc_getAssociatedObject(fg, keys[i]); if (TShown(e)) [a addObject:e]; }
    for (unsigned i = 0; i < kMSBDAppMenuSlots; i++) { UILabel *l = objc_getAssociatedObject(fg, &gAMLabelKeys[i]); if (TShown(l)) [a addObject:l]; }
    [a sortUsingComparator:^NSComparisonResult(UILabel *x, UILabel *y) { return TLead(fg, x) < TLead(fg, y) ? NSOrderedAscending : NSOrderedDescending; }];
    return a;
}
static UIView *TButtonOf(UIView *fg, UILabel *l) {   // (a title's button, by its label)
    const void *lk[] = { kEditLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey }, *bk[] = { kEditButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey };
    for (int i = 0; i < 5; i++) if (l == objc_getAssociatedObject(fg, lk[i])) return objc_getAssociatedObject(fg, bk[i]);
    for (unsigned i = 0; i < kMSBDAppMenuSlots; i++) if (l == objc_getAssociatedObject(fg, &gAMLabelKeys[i])) return objc_getAssociatedObject(fg, &gAMButtonKeys[i]);
    return nil;
}
static NSString *TOursFrames(UIView *fg) {   // (Go, Window, Display, Audio: their labels' and buttons' places)
    const void *keys[] = { kGoLabelKey, kGoButtonKey, kWinLabelKey, kWinButtonKey, kDispLabelKey, kDispButtonKey, kAudioLabelKey, kAudioButtonKey };
    NSMutableString *m = [NSMutableString string];
    for (int i = 0; i < 8; i++) { UIView *v = objc_getAssociatedObject(fg, keys[i]); if (TShown(v)) [m appendFormat:@"%d@%.2f+%.2f ", i, TLead(fg, v), TTrail(fg, v) - TLead(fg, v)]; }
    return m;
}
static CGPoint TAtLead(UIView *fg, double lead) { return CGPointMake(DMBarRTL(fg) ? fg.bounds.size.width - lead : lead, fg.bounds.size.height / 2.0); }
static void TStripChecks(TScene s, NSString *tag, NSString *framesOff, TResult rOff) {
    gS = s; gScrollMenus = YES; gStripRefused = 0;
    UIView *fg = TBuild(); [fg dm_layoutLogoBody];
    NSString *framesOn = TFrames(fg);
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    int want = (int)TWant().count;
    BOOL leftOut = s.left && rOff.amShown < want;
    double k = MSBDMenuBarSizeScale(s.size), gap = 16.0 * k;
    // S4: where the two ends' rule left none of the app's menus out (or there are none), the bar is exactly as with the switch off
    if (!leftOut) { gStripSame++; TCheck(!st && [framesOn isEqualToString:framesOff], [NSString stringWithFormat:@"S4 the bar changed with the switch on where nothing was left out: %@\n   off %@\n   on  %@", tag, framesOff, framesOn]); return; }
    // S0: left out and no strip: only for too little room -- not even for the app's name (then none of its menus can show), or for a strip
    //  (common/MenuStrip.h MSBDStripRoomOK) -- counted and shown
    if (!st) {
        BOOL noName = !TShown(objc_getAssociatedObject(fg, kAppLabelKey));
        TCheck(noName || (gStripRefused && !MSBDStripRoomOK(&gStripRefusedIn)), [NSString stringWithFormat:@"S0 the app's menus left out with the switch on, and no strip: %@", tag]);
        gStripNoRoom++; double room = gStripRefusedIn.end - gStripRefusedIn.start;
        if (gStripRefused && room > gStripNoRoomMax) { gStripNoRoomMax = room; gStripNoRoomAt = tag; }
        return;
    }
    gStripBars++;
    MSBDStripIn in = st->in; NSArray<NSString *> *names = st.names; int n = in.n, last = MSBDStripLastFirst(&in);
    NSMutableArray *expect = [NSMutableArray array];
    if ([TWant() containsObject:@"File"]) [expect addObject:@"File"];
    [expect addObject:@"Edit"];
    for (NSString *t in TWant()) if (![t isEqualToString:@"File"]) [expect addObject:t];
    BOOL ours = st->ours;   // (no room beside ours: they are titles of the strip too)
    if (ours) { [expect addObject:@"Go"]; if (gTEngine != DMEngineNone) [expect addObject:@"Window"]; if (gDispWanted) [expect addObject:@"Display"]; if (gAudioTabShown) [expect addObject:@"Audio"]; }
    if (ours) { gStripOursBars++; if ([names.lastObject isEqualToString:@"Go"]) gStripGoLast++; }
    TCheck([names isEqualToArray:expect] && n == (int)expect.count, [NSString stringWithFormat:@"S1 the strip's titles are not File, Edit and the app's others in order: %@ (%@)", tag, [names componentsJoinedByString:@","]]);
    UILabel *app = objc_getAssociatedObject(fg, kAppLabelKey);
    TCheck(fabs(in.start - (TTrail(fg, app) + gap)) < 0.01, [NSString stringWithFormat:@"S2 the strip does not start a title gap after the app's name: %@", tag]);
    // S5: from its start the strip shows the titles the two ends' rule showed, less at most its last one (the chevron's room)
    int offShown = 0; for (NSString *t in [[NSString stringWithUTF8String:rOff.names] componentsSeparatedByString:@","]) if ([names containsObject:[t stringByReplacingOccurrencesOfString:@"~" withString:@""]]) offShown++;
    NSMutableSet *seen = [NSMutableSet set];
    int date0 = -1;
    for (int f = 0; f <= last; f++) {
        gStripBundle[0] = @"com.example.app"; gStripFirst[0] = f ? names[f] : nil;
        [fg dm_layoutLogoBody];
        DMStripState *now = objc_getAssociatedObject(fg, kStripStateKey);
        NSString *at = [NSString stringWithFormat:@"%@ first %d", tag, f];
        TCheck(now && now->first == f, [NSString stringWithFormat:@"S1 the strip does not start where asked: %@", at]);
        if (!now) return;
        NSArray<UILabel *> *shown = TStripShown(fg, ours);
        if (ours && f == last && now->count >= 2 && [names.lastObject isEqualToString:@"Go"]) gStripGoPair++;   // (S10: Go last on a page with another title)
        int cnt = (int)shown.count;
        TCheck(cnt >= 1 && cnt == now->count, [NSString stringWithFormat:@"S2 %d titles show, the strip says %d: %@", cnt, now->count, at]);
        if (f == 0 && !ours) TCheck(cnt >= offShown - 1, [NSString stringWithFormat:@"S5 from its start the strip shows %d titles, the rule showed %d: %@", cnt, offShown, at]);
        double prevEnd = -1e9, prevBtn = -1e9;
        UIView *pi = objc_getAssociatedObject(fg, kStripPrevIconKey), *pb = objc_getAssociatedObject(fg, kStripPrevButtonKey);
        UIView *ni = objc_getAssociatedObject(fg, kStripNextIconKey), *nb = objc_getAssociatedObject(fg, kStripNextButtonKey);
        // S3: a chevron before the titles exactly when there are titles before them, after them exactly when there are titles after them
        TCheck(TShown(pi) == (f > 0) && TShown(pb) == (f > 0), [NSString stringWithFormat:@"S3 the chevron before the titles %s: %@", TShown(pi) ? "shown at the start" : "missing", at]);
        TCheck(TShown(ni) == (f + cnt < n) && TShown(nb) == (f + cnt < n), [NSString stringWithFormat:@"S3 the chevron after the titles %s: %@", TShown(ni) ? "shown with nothing after" : "missing", at]);
        UIView *appBtn = objc_getAssociatedObject(fg, kAppButtonKey);
        prevBtn = TTrail(fg, appBtn);
        if (TShown(pi)) {
            TCheck(TLead(fg, pi) >= in.start - 0.01, [NSString stringWithFormat:@"S2 the chevron before the titles starts before the strip's room: %@", at]);
            TCheck(TLead(fg, pb) >= prevBtn - 1e-6, [NSString stringWithFormat:@"S2 the chevron's touch area meets the app's name's: %@", at]);
            prevEnd = TTrail(fg, pi); prevBtn = TTrail(fg, pb);
        }
        for (int j = 0; j < cnt; j++) {
            UILabel *l = shown[j]; UIView *b = TButtonOf(fg, l);
            NSString *t = l.text;
            TCheck([t isEqualToString:names[f + j]], [NSString stringWithFormat:@"S2 title %d is %@, not %@: %@", j, t, names[f + j], at]);
            [seen addObject:t];
            CGFloat natural = ceil([t sizeWithAttributes:@{NSFontAttributeName: l.font}].width);
            BOOL cut = l.bounds.size.width + 0.5 < natural;
            if (cut) gStripCut++;
            // (cut short only when it alone is wider than its room: the strip's own rule, on the widths it measures -- the same as natural here; review:
            //  the margin of 1 pt this had failed a title 0.2 pt too wide at 747 pt, S10's sweep)
            TCheck(!cut || (cnt == 1 && natural > in.end - in.start - 2.0 * (in.chev + in.gap) + 1e-6), [NSString stringWithFormat:@"S2 %@ cut short with room for it: %@", t, at]);
            TCheck(TLead(fg, l) >= in.start - 0.01 && TTrail(fg, l) <= in.end + 0.01, [NSString stringWithFormat:@"S2 %@ outside the strip's room (%.1f..%.1f, the room %.1f..%.1f): %@", t, TLead(fg, l), TTrail(fg, l), in.start, in.end, at]);
            if (prevEnd > -1e8) TCheck(TLead(fg, l) - prevEnd >= gap - 0.5, [NSString stringWithFormat:@"S2 %@ within a title gap of the item before it: %@", t, at]);
            TCheck(TLead(fg, b) >= prevBtn - 1e-6, [NSString stringWithFormat:@"S2 %@'s touch area meets the one before it: %@", t, at]);
            prevEnd = TTrail(fg, l); prevBtn = TTrail(fg, b);
        }
        if (TShown(ni)) {
            TCheck(TLead(fg, ni) - prevEnd >= gap - 0.5 && TTrail(fg, ni) <= in.end + 0.01, [NSString stringWithFormat:@"S2 the chevron after the titles is not between the last one and the strip's end: %@", at]);
            TCheck(TLead(fg, nb) >= prevBtn - 1e-6, [NSString stringWithFormat:@"S2 the chevron's touch area meets the last title's: %@", at]);
            prevEnd = TTrail(fg, ni); prevBtn = TTrail(fg, nb);
        }
        // ours (1.8.9.5, the owner, 4 Dec: the chevron after the last title, ours right after it): Go a title gap after the strip's last item -- the
        //  chevron after the titles, or the last title --, its touch area clear of that item's, the strip's room ending there (or titles of the
        //  strip: checked above)
        UILabel *go = objc_getAssociatedObject(fg, kGoLabelKey); UIView *goBtn = objc_getAssociatedObject(fg, kGoButtonKey);
        if (!ours) {
            double lastEnd = TShown(ni) ? TLead(fg, ni) + in.chev : prevEnd;
            TCheck(TShown(go) && TLead(fg, go) - prevEnd >= gap - 0.5 && TLead(fg, go) - prevEnd <= gap + 1.5 && fabs(now->shownEnd - lastEnd) <= 0.5 && TLead(fg, goBtn) >= prevBtn - 1e-6,
                   [NSString stringWithFormat:@"S2 Go not a title gap after the strip's last item (Go from %.1f, the last item to %.1f, the room to %.1f): %@", TShown(go) ? TLead(fg, go) : -1.0, prevEnd, now->shownEnd, at]);
        } else {   // (ours in the strip: Go shows exactly when the strip shows it)
            BOOL goIn = NO; for (UILabel *l in shown) if (l == go) goIn = YES;
            TCheck(TShown(go) == goIn, [NSString stringWithFormat:@"S2 Go shown outside the strip that holds it: %@", at]);
        }
        // the two ends' checks on this bar too (C1, C2, C9)
        TResult r = TMeasure(fg);
        double g2 = r.rightLead - r.titlesEnd;
        TCheck(g2 >= gap - 0.5 - 1e-6 && r.titleBtnEnd <= r.rightBtnLead + 1e-6 && (ours || !r.oursCut),
               [NSString stringWithFormat:@"S2 the strip's bar meets the right end or cuts one of ours: %@ (gap %.1f)", at, g2]);
        TC2(r, k, at);
        // S12 (1.8.9.5): the date the same on every page (ours move with the page; the date goes by the page that reaches furthest, MenuStrip.h)
        if (f == 0) date0 = r.dateShown;
        else TCheck(r.dateShown == date0, [NSString stringWithFormat:@"S12 the date %s on this page, not on the first: %@", r.dateShown ? "shows" : "is gone", at]);
        // S8: the strip's room is the strip's (iPadOS's region actions stay out of it), the app's name and Go are not
        TCheck(DMStripInRoom(fg, TAtLead(fg, (in.start + now->shownEnd) / 2.0)) && !DMStripInRoom(fg, TAtLead(fg, (TLead(fg, app) + TTrail(fg, app)) / 2.0))
               && (ours || !DMStripInRoom(fg, TAtLead(fg, (TLead(fg, go) + TTrail(fg, go)) / 2.0))), [NSString stringWithFormat:@"S8 the strip's room as DMStripInRoom reads it: %@", at]);
    }
    // S1: every title of the strip shows from one of its firsts
    TCheck((int)seen.count == n, [NSString stringWithFormat:@"S1 %d of %d titles reachable: %@ (%@)", (int)seen.count, n, tag, [[seen allObjects] componentsJoinedByString:@","]]);
    // S6: the moves, through the real code (the copy laid out again as DMStripGo does it): a page on until the end and back, a swipe, the wheel
    gStripBundle[0] = @"com.example.app"; gStripFirst[0] = nil; [fg dm_layoutLogoBody];
    gTFGLayout = YES;
    int pages = 0, guard = 0;
    for (;;) {
        DMStripState *a = objc_getAssociatedObject(fg, kStripStateKey);
        if (!a || a->first >= last || ++guard > n) break;
        int nextFirst = a->first + a->count;
        DMStripPage(fg, 1); pages++;
        DMStripState *b = objc_getAssociatedObject(fg, kStripStateKey);
        TCheck(b && b->first == MIN(nextFirst, last) && b->first > a->first, [NSString stringWithFormat:@"S6 a page on from %d went to %d: %@", a->first, b ? b->first : -1, tag]);
    }
    gStripPages += pages;
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == last, [NSString stringWithFormat:@"S6 the pages on do not reach the last first %d: %@", last, tag]);
    guard = 0;
    for (;;) {
        DMStripState *a = objc_getAssociatedObject(fg, kStripStateKey);
        if (!a || a->first <= 0 || ++guard > n) break;
        int before = a->first - 1;
        DMStripPage(fg, -1);
        DMStripState *b = objc_getAssociatedObject(fg, kStripStateKey);
        TCheck(b && b->first < a->first && b->first <= before && b->first + b->count > before, [NSString stringWithFormat:@"S6 a page back from %d went to %d: %@", a->first, b ? b->first : -1, tag]);
    }
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0, [NSString stringWithFormat:@"S6 the pages back do not reach the start: %@", tag]);
    DMStripMoved(fg, 0, -MSBDStripOffsetOf(&in, 1));   // (the fingers took the strip one title on)
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == MIN(1, last), [NSString stringWithFormat:@"S6 a swipe of one title did not move one title: %@", tag]);
    DMStripMoved(fg, 0, -1e5);
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == last, [NSString stringWithFormat:@"S6 a long swipe on does not end at the last first: %@", tag]);
    DMStripMoved(fg, last, 1e5);
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0, [NSString stringWithFormat:@"S6 a long swipe back does not end at the start: %@", tag]);
    DMStripWheel(fg, -3.0);
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == MIN(1, last), [NSString stringWithFormat:@"S6 a wheel's notch did not move one title on: %@", tag]);
    DMStripWheel(fg, 3.0);
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0, [NSString stringWithFormat:@"S6 a wheel's notch back did not move one title back: %@", tag]);
    TCheck([gStripFirst[0] length] == 0 && [gStripBundle[0] isEqualToString:@"com.example.app"], [NSString stringWithFormat:@"S6 the strip's place is not kept for its display and app: %@", tag]);
    // S9: one of our menus open on its screen (F-7): a chevron used then closes the menu and moves nothing (as a title used then: DMTitleTapWithMenuOpen),
    //  and a swipe, the wheel or a reveal leave the strip where it is; with the menu closed they move it again
    {
        int closes = gStripCloses;
        UIView *menu = [UIView new];
        gOverlay = menu; DMStripPage(fg, 1);
        TCheck(gStripCloses == closes + 1 && !gOverlay && ((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0,
               [NSString stringWithFormat:@"S9 a chevron used with a menu open did not close it, or moved the strip under it: %@", tag]);
        gOverlay = menu; DMStripPage(fg, -1);
        TCheck(gStripCloses == closes + 2 && ((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0, [NSString stringWithFormat:@"S9 the chevron before the titles with a menu open: %@", tag]);
        gOverlay = menu;
        DMStripMoved(fg, 0, -1e5); DMStripWheel(fg, -3.0); DMStripReveal(fg, names[n - 1]);
        TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0 && gOverlay == menu && gStripCloses == closes + 2,
               [NSString stringWithFormat:@"S9 a swipe, the wheel or a reveal moved the strip under an open menu: %@", tag]);
        gOverlay = nil;
        DMStripWheel(fg, -3.0);
        TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == MIN(1, last), [NSString stringWithFormat:@"S9 with the menu closed the wheel does not move the strip again: %@", tag]);
        DMStripWheel(fg, 3.0);
    }
    gTFGLayout = NO;
    // S7: another app in front: its own strip from the start
    gStripFirst[0] = names[last]; gStripBundle[0] = @"com.example.other";
    [fg dm_layoutLogoBody];
    TCheck(((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == 0 && gStripFirst[0] == nil, [NSString stringWithFormat:@"S7 another app's place kept for this one: %@", tag]);
    // S11 (1.8.8.2, seen on iPadOS 17.5.1): a trackpad's two-finger scroll through the strip's own handler. UIKit moves a scroll pan's location with
    //  its translation, as a finger's: (a) sideways over Go (its middle, and 7 pt past the strip's room where Go's button begins) with the location
    //  40 pt toward the strip already: never begins; (b) up and down over the strip (the location 40 pt off the bar): begins, and moves the strip
    //  (the larger of the two, as a Mac's vertical wheel moves a row); (c) sideways over the strip: begins, as before. (d) a mouse wheel's notch
    //  (its own pan, the location where the pointer is): up and down over the strip begins; over Go never (review: only the continuous scroll's
    //  location is moved by UIKit with its translation; the wheel's taken less its translation fell off the bar)
    if (!ours) {
        gTFGLayout = YES;   // (the copy laid out again as DMStripGo does it, S6)
        UIWindow *win = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, gS.w, 200)];
        [win addSubview:gBar];
        DMStripHandler *h = objc_getAssociatedObject(fg, kStripHandlerKey);
        UILabel *go = objc_getAssociatedObject(fg, kGoLabelKey);
        double dir = DMBarRTL(fg) ? -1.0 : 1.0;   // (a leading move in the copy's x)
        TPan *pan = [[TPan alloc] initWithTarget:nil action:nil], *wpan = [[TPan alloc] initWithTarget:nil action:nil];
        UIPanGestureRecognizer *realSwipe = h.swipe, *realWheel = h.wheel;
        h.swipe = pan; h.wheel = wpan;   // (the handler tells its pans apart by which they are)
        BOOL begins[4], wbegins[3];
        double se = ((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->shownEnd;   // (the strip's room's end: ours follow there, 1.8.9.5)
        double leads[2] = { (TLead(fg, go) + TTrail(fg, go)) / 2.0, se + 7.0 };
        for (int i = 0; i < 2; i++) {
            CGPoint at = TAtLead(fg, leads[i]);
            pan.tMove = CGPointMake(-40.0 * dir, 0); pan.tLoc = CGPointMake(at.x + pan.tMove.x, at.y);
            begins[i] = [h gestureRecognizerShouldBegin:pan];
        }
        CGPoint mid = TAtLead(fg, (in.start + se) / 2.0);
        pan.tMove = CGPointMake(0, -40.0); pan.tLoc = CGPointMake(mid.x, mid.y - 40.0);
        begins[2] = [h gestureRecognizerShouldBegin:pan];
        int beganWith = h.began;
        pan.tMove = CGPointMake(0, -1e5); [h moved:pan];
        DMStripState *v = objc_getAssociatedObject(fg, kStripStateKey);
        BOOL vertMoved = v && v->first == last && beganWith == 0;
        DMStripMoved(fg, last, 1e5);   // (back to the start)
        pan.tMove = CGPointMake(-40.0 * dir, 0); pan.tLoc = CGPointMake(mid.x + pan.tMove.x, mid.y);
        begins[3] = [h gestureRecognizerShouldBegin:pan];
        wpan.tMove = CGPointMake(0, -30.0); wpan.tLoc = mid; wbegins[0] = [h gestureRecognizerShouldBegin:wpan];
        wpan.tMove = CGPointMake(0, 30.0); wpan.tLoc = mid; wbegins[1] = [h gestureRecognizerShouldBegin:wpan];
        CGPoint goMid = TAtLead(fg, leads[0]);
        wpan.tMove = CGPointMake(0, -30.0); wpan.tLoc = goMid; wbegins[2] = [h gestureRecognizerShouldBegin:wpan];
        // S11b (1.8.8.3, seen on iPadOS 17.5.1): the pan's translation leaves out its first ~10 pt, so a sideways scroll beginning 7 pt past the
        //  room (at Go's button), read as its location less its translation, came out 3 pt inside the room and moved the strip. With the pointer
        //  over the copy (its hover), a scroll begins where the pointer is: never past the room; over the strip as before, the wheel too.
        BOOL hb[3];
        CGPoint past = TAtLead(fg, se + 7.0);
        pan.tMove = CGPointMake(-30.0 * dir, 0); pan.tLoc = CGPointMake(past.x - 40.0 * dir, past.y);
        h.pointerIn = YES; h.pointerAt = past; hb[0] = [h gestureRecognizerShouldBegin:pan];
        pan.tLoc = CGPointMake(mid.x - 40.0 * dir, mid.y); h.pointerAt = mid; hb[1] = [h gestureRecognizerShouldBegin:pan];
        wpan.tMove = CGPointMake(0, -30.0); wpan.tLoc = CGPointMake(mid.x, mid.y + 30.0); hb[2] = [h gestureRecognizerShouldBegin:wpan];
        h.pointerIn = NO; h.pointerAt = CGPointZero;
        // S11c (review 1.8.8.3): the copy's hover follows the pointer wherever it comes onto the copy -- a pointer that came on past the room's touch
        //  area (over Go, the clock) and stays there is where a scroll must be judged; the pans still take touches in the room only
        TTouchAt *tt = [TTouchAt new];
        CGPoint far = TAtLead(fg, se + 8.0 * MAX(1.0, ((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->k) + 12.0);
        tt.tAt = far;
        BOOL farOut = !DMStripInRoom(fg, far), hoverFar = [h gestureRecognizer:h.hover shouldReceiveTouch:tt], touchFar = [h gestureRecognizer:h.touch shouldReceiveTouch:tt];
        tt.tAt = mid;
        BOOL hoverMid = [h gestureRecognizer:h.hover shouldReceiveTouch:tt], touchMid = [h gestureRecognizer:h.touch shouldReceiveTouch:tt];
        h.swipe = realSwipe; h.wheel = realWheel;
        [gBar removeFromSuperview];
        gTFGLayout = NO;
        TCheck(h.hover && farOut && hoverFar && !touchFar && hoverMid && touchMid, [NSString stringWithFormat:@"S11c the copy's hover refused where the pointer comes onto the copy past the room (past its touch area %d: hover %d, the finger's pan %d; in the room: hover %d, pan %d): %@", farOut, hoverFar, touchFar, hoverMid, touchMid, tag]);
        TCheck(h.hover && !h.hover.cancelsTouchesInView && !h.hover.delaysTouchesBegan && !h.hover.delaysTouchesEnded, [NSString stringWithFormat:@"S11c the copy's hover holds back or cancels touches (cancels %d, delays began %d, ended %d): %@", h.hover.cancelsTouchesInView, h.hover.delaysTouchesBegan, h.hover.delaysTouchesEnded, tag]);
        TCheck(!hb[0] && hb[1] && hb[2], [NSString stringWithFormat:@"S11b with the pointer over the copy, a scroll is not judged where the pointer is (7 pt past the room, the pan's first 10 pt left out: began %d; over the strip %d; a wheel's notch there %d): %@", hb[0], hb[1], hb[2], tag]);
        TCheck(!begins[0] && !begins[1], [NSString stringWithFormat:@"S11 a scroll sideways over Go began the strip's scroll (Go's middle %d, 7 pt past the room %d): %@", begins[0], begins[1], tag]);
        TCheck(begins[2] && (vertMoved || last == 0), [NSString stringWithFormat:@"S11 a scroll up or down over the strip did not move it (began %d, moved %d): %@", begins[2], vertMoved, tag]);
        TCheck(begins[3], [NSString stringWithFormat:@"S11 a scroll sideways over the strip did not begin: %@", tag]);
        TCheck(wbegins[0] && wbegins[1] && !wbegins[2], [NSString stringWithFormat:@"S11 a mouse wheel's notch up or down over the strip did not begin, or over Go did (up %d, down %d, over Go %d): %@", wbegins[0], wbegins[1], wbegins[2], tag]);
    }
    // S7b (1.8.8.2, seen on iPadOS 17.5.1): this app's strip moved on, another app in front with no strip (no menus of its own: Clock), then this
    //  app again: from its start, as after another app with a strip. (309: Clock shows our View now; where that does not fit, a strip of Clock's own)
    {
        gStripBundle[0] = @"com.example.app"; gStripFirst[0] = last ? names[last] : nil; [fg dm_layoutLogoBody];
        BOOL moved = ((DMStripState *)objc_getAssociatedObject(fg, kStripStateKey))->first == last;
        NSArray<NSString *> *keep = gAppMenus;
        gAppMenus = @[]; gTFrontBundle = @"com.example.clock"; [fg dm_layoutLogoBody];
        DMStripState *mid = objc_getAssociatedObject(fg, kStripStateKey);   // (309: Clock shows our View; where it does not fit, a strip of Clock's own: Edit, View, ours)
        BOOL none = mid == nil || ([mid.bundle isEqualToString:@"com.example.clock"] && [mid.names containsObject:@"View"]);
        gAppMenus = keep; gTFrontBundle = @"com.example.app"; [fg dm_layoutLogoBody];
        DMStripState *back = objc_getAssociatedObject(fg, kStripStateKey);
        TCheck(moved && none && back && back->first == 0 && gStripFirst[0] == nil, [NSString stringWithFormat:@"S7b this app again after another with no strip: not from its start (first %d, moved %d, no strip %d): %@", back ? back->first : -1, moved, none, tag]);
    }
    // S7: the switch off: the bar as the two ends' rule lays it out, the chevrons gone
    gScrollMenus = NO; [fg dm_layoutLogoBody];
    TScene s2 = s; s2.startOff = [objc_getAssociatedObject(fg, kBarDateOffKey) boolValue];   // (as a bar laid out from the same date state)
    NSString *was = TFrames(fg); TResult r2; NSString *f2 = nil; TRun(s2, &r2, &f2, NULL, 1);
    TCheck(!objc_getAssociatedObject(fg, kStripStateKey) && [was isEqualToString:f2], [NSString stringWithFormat:@"S7 the switch turned off does not give the bar as before: %@", tag]);
    gScrollMenus = YES;
}

// ---- D (1.8.9.7): iPadOS's multitasking dots in the bar (no window engine, or Hide Multitasking Dots off): the titles go on past them, like a
// Mac's past its camera housing (common/DotsNotch.h). On one bar with the dots and the same bar without them: D1 no title, nor its touch area,
// within a dots zone / the dots' own touch area; D2 every title the same where the same titles show, up to the first dots; D3 the first title
// after the dots right at their zone's end, every other gap one title gap (no stop before the dots, no gap at the end); D4 C1, C5, C9 as
// everywhere; D5 the titles in their order; D6 a title left out only where it would not fit past the dots either (C2 with the dots).
static int gDBars = 0, gDSkips = 0, gDLeftOut = 0, gDSameSet = 0;
typedef struct { NSString *text; double lead, trail, blead, btrail; } TTitle;
static NSArray<NSValue *> *TTitles(UIView *fg) {   // (the shown titles, leading order: their labels and buttons)
    const void *lk[] = { kAppLabelKey, kFileLabelKey, kEditLabelKey, kViewLabelKey, &gAMLabelKeys[0], &gAMLabelKeys[1], &gAMLabelKeys[2], &gAMLabelKeys[3],
                         &gAMLabelKeys[4], &gAMLabelKeys[5], &gAMLabelKeys[6], kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    const void *bk[] = { kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, &gAMButtonKeys[0], &gAMButtonKeys[1], &gAMButtonKeys[2], &gAMButtonKeys[3],
                         &gAMButtonKeys[4], &gAMButtonKeys[5], &gAMButtonKeys[6], kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey };
    NSMutableArray<NSValue *> *a = [NSMutableArray array];
    for (unsigned i = 0; i < sizeof lk / sizeof lk[0]; i++) {
        UILabel *l = objc_getAssociatedObject(fg, lk[i]); UIView *b = objc_getAssociatedObject(fg, bk[i]);
        if (!TShown(l)) continue;
        TTitle t = { l.text, TLead(fg, l), TTrail(fg, l), b ? TLead(fg, b) : TLead(fg, l), b ? TTrail(fg, b) : TTrail(fg, l) };
        [a addObject:[NSValue valueWithBytes:&t objCType:@encode(TTitle)]];
    }
    [a sortUsingComparator:^NSComparisonResult(NSValue *x, NSValue *y) { TTitle p, q; [x getValue:&p]; [y getValue:&q]; return p.lead < q.lead ? NSOrderedAscending : NSOrderedDescending; }];
    return a;
}
static TTitle TT(NSArray<NSValue *> *a, NSUInteger i) { TTitle t; [a[i] getValue:&t]; return t; }
static void TDotsChecks(TScene s, NSString *tag, int nd, const double *mid, double half, TResult r0, NSArray<NSValue *> *t0) {
    double k = MSBDMenuBarSizeScale(s.size), gap = 16.0 * k, touch = MAX(half, kMSBDDotsTouchHalf);
    gTDotsN = nd; for (int i = 0; i < nd; i++) gTDotsMid[i] = mid[i]; gTDotsHalf = half;
    gS = s; UIView *fg = TBuild(); [fg dm_layoutLogoBody];
    TResult r = TMeasure(fg); NSArray<NSValue *> *t = TTitles(fg);
    { UIView *f2 = TBuild(); [f2 dm_layoutLogoBody]; NSString *a1 = TFrames(f2); [f2 dm_layoutLogoBody];
      TCheck([a1 isEqualToString:TFrames(f2)], [NSString stringWithFormat:@"D4 (C7) a second layout moved something: %@", tag]); }
    gTDotsN = 0;
    MSBDNotch z; memset(&z, 0, sizeof z); for (int i = 0; i < nd; i++) MSBDNotchAdd(&z, mid[i], half, gap);
    gDBars++;
    // D1: no title in a zone, no title's touch area in the dots' own
    for (NSUInteger i = 0; i < t.count; i++) {
        TTitle a = TT(t, i);
        for (int j = 0; j < z.n; j++) TCheck(a.trail <= z.lo[j] + 0.5 || a.lead >= z.hi[j] - 0.5,
            [NSString stringWithFormat:@"D1 a title in the dots' zone: %@ (%@ %.1f..%.1f, zone %.1f..%.1f) [%s]", tag, a.text, a.lead, a.trail, z.lo[j], z.hi[j], r.names]);
        for (int j = 0; j < nd; j++) TCheck(a.btrail <= mid[j] - touch + 0.5 || a.blead >= mid[j] + touch - 0.5,
            [NSString stringWithFormat:@"D1 a title's touch area in the dots' own: %@ (%@ %.1f..%.1f, the dots' %.1f..%.1f) [%s]", tag, a.text, a.blead, a.btrail, mid[j] - touch, mid[j] + touch, r.names]);
    }
    // D3: the first title after a zone at its end, every other gap one title gap (C2b's pixel slack)
    for (NSUInteger i = 1; i < t.count; i++) {
        TTitle a = TT(t, i - 1), b = TT(t, i);
        double zend = -1;
        for (int j = 0; j < z.n; j++) if (a.trail <= z.lo[j] + 0.5 && b.lead >= z.hi[j] - 0.5) zend = MAX(zend, z.hi[j]);
        if (zend >= 0) { gDSkips++; TCheck(fabs(b.lead - zend) <= 1.0, [NSString stringWithFormat:@"D3 the title after the dots not at their zone's end: %@ (%@ from %.1f, the zone ends %.1f) [%s]", tag, b.text, b.lead, zend, r.names]); }
        else TCheck(b.lead - a.trail <= gap + 1.5 && b.lead - a.trail >= gap - 1.0, [NSString stringWithFormat:@"D3 a gap inside the menus is not one title gap: %@ (%@ to %@: %.2f) [%s]", tag, a.text, b.text, b.lead - a.trail, r.names]);
    }
    // D2: where the same titles show, the ones before the first zone where they were
    NSMutableArray *n0 = [NSMutableArray array], *n1 = [NSMutableArray array];
    for (NSUInteger i = 0; i < t0.count; i++) [n0 addObject:TT(t0, i).text];
    for (NSUInteger i = 0; i < t.count; i++) [n1 addObject:TT(t, i).text];
    if ([n0 isEqualToArray:n1]) {
        gDSameSet++;
        for (NSUInteger i = 0; i < t.count; i++) {
            TTitle a = TT(t, i), b = TT(t0, i);
            if (z.n && a.trail > z.lo[0] + 0.5) break;
            TCheck(fabs(a.lead - b.lead) < 1e-6 && fabs(a.trail - b.trail) < 1e-6, [NSString stringWithFormat:@"D2 a title before the dots moved: %@ (%@ %.2f..%.2f, without the dots %.2f..%.2f)", tag, a.text, a.lead, a.trail, b.lead, b.trail]);
        }
    }
    // D4: C1, C5, C9
    TCheck(!r.titles || r.rightLead - r.titlesEnd >= gap - 0.5 - 1e-6, [NSString stringWithFormat:@"D4 (C1) the titles reach the right end: %@ (titles to %.1f, right end from %.1f) [%s]", tag, r.titlesEnd, r.rightLead, r.names]);
    TCheck(!r.oursCut || r.amShown == 0, [NSString stringWithFormat:@"D4 (C5) one of ours cut while %d of the app's own show: %@ [%s]", r.amShown, tag, r.names]);
    TCheck(!r.titles || r.titleBtnEnd <= r.rightBtnLead + 1e-6, [NSString stringWithFormat:@"D4 (C9) a title's touch area meets the %s button's: %@ [%s]", r.rightBtn, tag, r.names]);
    // D5: the titles in their order (the app's name, File, Edit, the app's others, Go, Window, Display, Audio)
    if (t.count) {
        NSMutableArray *order = [NSMutableArray arrayWithObject:TT(t, 0).text ?: @""];   // (the app's name first: never moved behind another title)
        if ([TWant() containsObject:@"File"]) [order addObject:@"File"];
        [order addObject:@"Edit"];
        for (NSString *m in TWant()) if (![m isEqualToString:@"File"]) [order addObject:m];
        [order addObjectsFromArray:@[@"Go", @"Window", @"Display", @"Audio"]];
        NSInteger last = -1; BOOL ok = YES;
        for (NSString *m in n1) { NSUInteger at = [order indexOfObject:m]; if (at == NSNotFound || (NSInteger)at <= last) { ok = NO; break; } last = (NSInteger)at; }
        TCheck(ok, [NSString stringWithFormat:@"D5 the titles out of their order: %@ [%s]", tag, r.names]);
    }
    // D6: C2 with the dots: a title left out only where it would not fit past them either. The app's first menu left out is laid out where it
    //  goes, in order: right after the last app title shown (File: right after the app's name, Edit after it), ours after it at the room the
    //  layout keeps for each (at least kTitleMinShown), every one past the zones. (Not "after the titles' end": a title put in before Go can
    //  reach into a zone that Go stayed clear of, and then Go and the ones after it go on past the zone too.) One of ours left out: ours go
    //  last, so after the titles' end, as C2.
    if (r.titles && r.leftOut) {
        gDLeftOut++;
        NSArray *oursNames = @[@"Go", @"Window", @"Display", @"Audio"];
        NSString *first = nil;
        for (NSString *m in TWant()) if (![n1 containsObject:m]) { first = m; break; }
        double from, end;
        if (first) {
            UIFont *f = TBarFont(); BOOL fileOut = [first isEqualToString:@"File"];
            double x = 0, w[10]; int n = 0;
            for (NSUInteger i = 0; i < t.count; i++) { TTitle a = TT(t, i); if ([oursNames containsObject:a.text] || (fileOut && i > 0)) break; x = a.trail; }
            w[n++] = DMAMTitleWidth(first, f);
            if (fileOut) w[n++] = MAX(DMAMTitleWidth(@"Edit", f), kTitleMinShown);
            BOOL want[] = { YES, gTEngine != DMEngineNone, gDispWanted, gAudioTabShown };
            for (int i = 0; i < 4; i++) if (want[i]) w[n++] = MAX(DMAMTitleWidth(oursNames[i], f), kTitleMinShown);
            from = MSBDNotchSkip(&z, x + gap, w[0]); end = MSBDNotchRunEnd(&z, x + gap, w, n, gap);
        } else { double w = r.need - gap; from = MSBDNotchSkip(&z, r.visEnd + gap, w); end = from + w; }
        TCheck(end > r.rightLead - gap - 1.0, [NSString stringWithFormat:@"D6 %s left out though it fits past the dots: %@ (it would go %.1f..%.1f, the titles after it to %.1f, right end from %.1f) [%s]", first ? first.UTF8String : r.nextName, tag, from, from + (first ? DMAMTitleWidth(first, TBarFont()) : r.need - gap), end, r.rightLead, r.names]);
    }
}
static void TDotsBlock(const char **locs, int quick) {
    int f0 = gFails, b0 = gDBars;
    for (int eng = 0; eng < 2; eng++) {   // (no window engine: Go our last title; an engine with Hide Multitasking Dots off: Window too)
        gTEngine = eng ? DMEngineAerial : DMEngineNone;
        for (int size = 0; size < 3; size++) for (int wi = 0; wi < kNW - 1; wi++) for (int right = 0; right < kNR; right++) for (int left = 1; left < 6; left++)
        for (int home = 0; home < 2 - quick; home++) for (int rtl = 0; rtl < 2; rtl++) { @autoreleasepool {
            TScene s = { kWidths[wi], size, home, right, left, rtl, 0, 0, locs[right] };
            gTDotsN = 0; gS = s; UIView *f0v = TBuild(); [f0v dm_layoutLogoBody]; TResult r0 = TMeasure(f0v); NSArray<NSValue *> *t0 = TTitles(f0v);
            double w = s.w;
            // (full screen: one app's dots at the middle; Split View halves, two thirds and one third either way; a Slide Over app on the right; a dots
            //  view wider than the touch area left to it)
            double lay[6][3] = { { w / 2 }, { w / 4, 3 * w / 4 }, { w / 3, 5 * w / 6 }, { w / 6, 2 * w / 3 }, { w / 2, w - 170 }, { w / 2 } };
            int nlay[6] = { 1, 2, 2, 2, 2, 1 }; double halves[6] = { 15, 15, 15, 15, 15, 45 };
            for (int li = 0; li < 6; li++) {
                if (li && (home || rtl) && li != 1) continue;   // (the other shapes left to right, no Home button: the same rule)
                NSString *tag = [NSString stringWithFormat:@"w %.0f size %d home %d right %d left %d rtl %d %s dots %d (%.0f%s)", s.w, size, home, right, left, rtl, eng ? "engine, dots on" : "no engine", li, lay[li][0], nlay[li] > 1 ? [[NSString stringWithFormat:@", %.0f", lay[li][1]] UTF8String] : ""];
                TDotsChecks(s, tag, nlay[li], lay[li], halves[li], r0, t0);
            }
            [CATransaction flush]; }
        }
    }
    gTEngine = DMEngineAerial; gTDotsN = 0; gTDotsHalf = 15.0;
    printf("%s  D the multitasking dots in the bar (no engine, or an engine with the dots on): %d bars (every iPad width x 3 sizes x %d right ends x 5 title sets x Home button or not x right to left; full screen, Split View, Slide Over), %d titles after the dots, %d with the same titles as without them, %d with a title left out: D1 nothing in the dots' zone or touch area, D2 nothing before them moved, D3 the title after them at their zone's end and one title gap elsewhere, D4 C1 C5 C9 C7, D5 the order, D6 nothing left out that fits past them\n",
           gFails > f0 ? "FAIL" : "PASS", gDBars - b0, kNR, gDSkips, gDSameSet, gDLeftOut);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *mode = argc > 1 ? argv[1] : "check";
        FILE *dump = argc > 2 ? fopen(argv[2], "w") : NULL;
        // the time: 10:58:58 PM (two hour digits, seconds on), a Wednesday in November (the widest English date of the year: below)
        NSDateComponents *c = [NSDateComponents new]; c.year = 2026; c.month = 11; c.day = 25; c.hour = 22; c.minute = 58; c.second = 58;
        gNow = [[NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian] dateFromComponents:c];
        if (!strcmp(mode, "dates")) {   // the widest date the bar's own format gives over a year, per language and region (at Default's 12 pt)
            gK = 1.0; UIFont *f = DMTabularFont(TBarFont());
            NSDate *keep = gNow; double best = 0; NSString *bestL = nil, *bestS = nil, *en = nil; double enW = 0;
            for (NSString *lid in [NSLocale availableLocaleIdentifiers]) {
                TSetLocale(lid.UTF8String);
                for (int d = 0; d < 366; d += 1) {
                    gNow = [keep dateByAddingTimeInterval:86400.0 * d];
                    NSString *t = DMDateString(); double w = [t sizeWithAttributes:@{NSFontAttributeName: f}].width;
                    if (w > best) { best = w; bestL = lid; bestS = t; }
                    if ([lid isEqualToString:@"en_US"] && w > enW) { enW = w; en = t; }
                }
            }
            gNow = keep;
            printf("widest date: %s \"%s\" %.1f pt; en_US \"%s\" %.1f pt\n", bestL.UTF8String, bestS.UTF8String, best, en.UTF8String, enW);
            return 0;
        }
        if (!strcmp(mode, "strips")) {   // the strip per width, size, right end and title set (left to right, no other region, from the date shown): the rule's titles, then the strip's
            const char *l0[] = { "en_US", "en_US", "zh_TW", "en_US", "en_US" };
            for (int size = 0; size < 3; size++) for (int wi = 0; wi < kNW; wi++) for (int right = 0; right < kNR; right++) for (int left = 1; left < 3; left++) for (int home = 0; home < 2; home++) {
                TScene s = { kWidths[wi], size, home, right, left, 0, 0, 0, l0[right] };
                gScrollMenus = NO; TResult r; NSString *f = nil; TRun(s, &r, &f, NULL, 1);
                gScrollMenus = YES; gStripRefused = 0; gS = s; UIView *fg = TBuild(); [fg dm_layoutLogoBody];
                DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
                NSMutableArray *sh = [NSMutableArray array]; for (UILabel *l in TStripShown(fg, st && st->ours)) [sh addObject:l.text];
                printf("%-5.0f %-7s home %d %-7s %-4s off [%s] | on %s\n", s.w, size == 0 ? "Default" : size == 1 ? "Medium" : "Large", home,
                       right == 0 ? "light" : right == 1 ? "heavy" : right == 2 ? "most" : right == 3 ? "airpods" : "glyph", left == 1 ? "app" : "full", r.names,
                       st ? [[NSString stringWithFormat:@"strip%s %.1f pt: %@ (%d of %d, last first %d)", st->ours ? " with ours" : "", st->in.end - st->in.start, [sh componentsJoinedByString:@","], st->count, st->in.n, MSBDStripLastFirst(&st->in)] UTF8String]
                          : gStripRefused ? [[NSString stringWithFormat:@"no room: %.1f pt", gStripRefusedIn.end - gStripRefusedIn.start] UTF8String] : (r.amShown < (int)TWant().count ? "none (no app name)" : "-"));
            }
            gScrollMenus = NO;
            return 0;
        }
        // (the clock's language: English (US) for the light and heavy right ends; for the most, Chinese (Taiwan), whose date and 12-hour time with
        //  seconds are the widest of iPadOS's own languages together, 163 pt at Default: "10\u670810\u65e5 \u9031\u65e5" and "\u4e0a\u534810:58:58")
        const char *locs[] = { "en_US", "en_US", "zh_TW", "en_US", "en_US" };
        int fails0 = 0;
        int quick = getenv("TB_QUICK") != NULL;   // (a short run while working on it: no Home button, no other region; never the test's verdict)
        for (int size = 0; size < (TBOnly("main") ? 3 : 0); size++) for (int wi = 0; wi < kNW; wi++) for (int right = 0; right < kNR; right++) for (int left = 0; left < 3; left++)
        for (int home = 0; home < 2 - quick; home++) for (int rtl = 0; rtl < 2; rtl++) for (int region = 0; region < 2 - quick; region++) for (int startOff = 0; startOff < 2; startOff++) { @autoreleasepool {   // (each bar its own pool: the harness kept every bar's autoreleased objects to its end)
            TScene s = { kWidths[wi], size, home, right, left, rtl, region, startOff, locs[right] };
            TResult rOff; NSString *frOff = nil;
            for (int sm = 0; sm < 2; sm++) {   // (Scroll Menus That Don't Fit off -- the bar as before, C3's dump -- and on)
            if (sm && !strcmp(mode, "table")) break;
            gScrollMenus = sm;
            TResult r; NSString *fr = nil; TRun(s, &r, &fr, NULL, 1);
            if (!sm) { rOff = r; frOff = fr; }
            double k = MSBDMenuBarSizeScale(size), gap = r.titles ? r.rightLead - r.titlesEnd : r.rightLead;
            NSString *tag = [NSString stringWithFormat:@"w %.0f size %d home %d right %d left %d rtl %d region %d from %s", s.w, size, home, right, left, rtl, region, startOff ? "off" : "on"];
            if (sm) tag = [tag stringByAppendingString:@" scroll on"];
            if (dump && !sm) fprintf(dump, "%s | lead %.2f titles %.2f gap %.2f date %d n %d dw %.2f [%s] | %s\n", tag.UTF8String, r.rightLead, r.titlesEnd, gap, r.dateShown, r.titles, r.dateW, r.names, fr.UTF8String);
            if (!strcmp(mode, "table")) {
                if (wi >= kNPortrait) { if (!rtl && !region && !startOff && !home && right == 2 && left == 2) printf("%-5.0f %-7s (landscape or a TV) most / full: right end from %7.1f, titles to %7.1f: gap %7.1f pt  date %s\n", s.w, size == 0 ? "Default" : size == 1 ? "Medium" : "Large", r.rightLead, r.titlesEnd, gap, r.dateShown ? "shown" : "GONE"); continue; }
                if (!rtl && !region && !startOff && (home ? (s.w == 768 || s.w == 810 || s.w == 834 || s.w == 1024) : (s.w == 744 || s.w == 820 || s.w == 834 || s.w == 1024)))
                    printf("%-5.0f %-7s %-6s %-5s right end from %7.1f, titles to %7.1f (half %6.1f): gap %7.1f pt  date %s  titles %s\n", s.w, size == 0 ? "Default" : size == 1 ? "Medium" : "Large",
                           right == 0 ? "light" : right == 1 ? "heavy" : right == 2 ? "most" : right == 3 ? "airpods" : "glyph", left == 0 ? "home" : left == 1 ? "app" : "full", r.rightLead, r.titlesEnd, r.half, gap, r.dateShown ? "shown" : "GONE", r.names);
                continue;
            }
            // C1: the two ends never meet: a title gap (16 pt x the size's scale; half a point of the date's slack) between the last title and the right end
            TCheck(!r.titles || gap >= 16.0 * k - 0.5 - 1e-6, [NSString stringWithFormat:@"C1 the titles reach the right end: %@ (titles to %.1f, right end from %.1f, gap %.1f)", tag, r.titlesEnd, r.rightLead, gap]);
            // C2: the titles use the room up to the right end, no gap inside them wider than a title gap (1.8.9.5: the left half's cap gone, D62)
            TC2(r, k, tag);
            if (r.pill && !sm) gPillBars++;
            // C4: the date goes only when the titles need its room (with it, they would reach the right end), and the time stays
            if (!r.dateShown && !region) TCheck(r.leftEnd + 16.0 * k > (r.rightLead - r.dateW - 10.0 * k) - 0.5 - 1e-6,
                                                [NSString stringWithFormat:@"C4 the date gone with room for it: %@ (titles or the logo / lights to %.1f, with the date the right end from %.1f)", tag, r.leftEnd, r.rightLead - r.dateW - 10.0 * k]);
            // (nothing of the left end left to give way -- no title, the date gone -- and the right end still within a title gap of the logo or the
            //  lights: the right end alone wider than the bar leaves; not this rule's to solve, counted and shown)
            if (!sm && !r.titles && !region && r.rightLead - r.leftEnd < 16.0 * k - 0.5) { gTight++; if (r.rightLead - r.leftEnd < gTightGap) { gTightGap = r.rightLead - r.leftEnd; gTightAt = tag; } }
            TCheck(TShown(gTimeLabel), [NSString stringWithFormat:@"C4 the time gone: %@", tag]);
            // C5: ours go last: one of ours cut or left out, then none of the app's own menus
            TCheck(!r.oursCut || r.amShown == 0 || r.stripOurs, [NSString stringWithFormat:@"C5 one of ours cut while %d of the app's own show: %@ [%s]", r.amShown, tag, r.names]);   // (ours in the strip: S1)
            // C9: no title's touch area meets one of the right end's (a title's button ends 8 pt x k past it; the AirPods and battery buttons start at
            //  most 2 pt x k before iPadOS's icons, ours 6 pt x k before theirs, the clock 4 pt x k: the title gap leaves room between any two)
            TCheck(!r.titles || r.titleBtnEnd <= r.rightBtnLead + 1e-6, [NSString stringWithFormat:@"C9 a title's touch area meets the %s button's: %@ (the titles' buttons to %.1f, the %s button from %.1f)", r.rightBtn, tag, r.titleBtnEnd, r.rightBtn, r.rightBtnLead]);
            // C10: the AirPods button over its whole item (F3) and the battery's over its own, after the layout from either date state (a date's turn
            //  moves the status icons: the buttons with them), the AirPods button never over the battery's; no AirPods button without the item
            TCheck(r.apItem ? r.apCovers : !r.apBtn, [NSString stringWithFormat:@"C10 the AirPods button not over its item: %@ (button %s%.1f..%.1f, item %.1f..%.1f)", tag, r.apBtn ? "" : "hidden ", r.apA, r.apB, r.itemA, r.itemB]);
            TCheck(r.battCovers && !r.apOverBatt, [NSString stringWithFormat:@"C10 the battery's button not over its item, or under the AirPods button: %@", tag]);
            if (r.apItem && !sm) gAPBars++;
            if (r.apItem && !gAPBatt && !sm) gAPGlyphBars++;
            // C7: a second layout changes nothing (the date does not switch back and forth)
            {
                UIView *fg = TBuild(); [fg dm_layoutLogoBody]; NSString *f1 = TFrames(fg); [fg dm_layoutLogoBody]; NSString *f2 = TFrames(fg);
                TCheck([f1 isEqualToString:f2], [NSString stringWithFormat:@"C7 a second layout moved something: %@", tag]);
            }
            if (sm) TStripChecks(s, tag, frOff, rOff);
            else fails0++;
            }
            gScrollMenus = NO;
            [CATransaction flush]; }   // (the bar's pool; Core Animation's implicit transaction committed too: no run loop runs here to commit it, and it kept every layer of every bar: 8 GB and more)
        }
        if (!strcmp(mode, "table")) return 0;
        // S10: no window engine, no display connected, nothing playing (Window, Display and Audio not ours to show, so where ours join the strip Go,
        //  19 pt at Default, is its last title): every bar with the switch on, S0-S9 on each (the main loop's numbers kept apart). The bars above, then
        //  every portrait width from 736 to 840 pt at Default: there the strip's last page held another title and Go, within 11 pt of the titles' end,
        //  and Go was hidden on every page (the review's find: DMLayoutTitle's least room is for a title cut short)
        if (TBOnly("S10")) {
            int f0 = gFails, n = 0, sb = gStripBars, ss = gStripSame, sn = gStripNoRoom, sp = gStripPages, sc = gStripCut, so = gStripOursBars, sg = gStripGoLast, sq = gStripGoPair;
            double snm = gStripNoRoomMax; NSString *sna = gStripNoRoomAt;
            gTEngine = DMEngineNone; gTNoExtras = YES;
            for (int pass = 0; pass < 2; pass++)
            for (int size = 0; size < (pass ? 1 : 3); size++) for (int wi = 0; wi < (pass ? 105 : kNW); wi++) for (int right = 0; right < kNR; right++) for (int left = 1; left < 3; left++)
            for (int home = 0; home < (pass ? 1 : 2); home++) for (int rtl = 0; rtl < (pass ? 1 : 2); rtl++) { @autoreleasepool {   // (each bar its own pool: the harness kept every bar's autoreleased objects to its end)
                TScene s = { pass ? 736.0 + wi : kWidths[wi], size, home, right, left, rtl, 0, 0, locs[right] };
                gScrollMenus = NO; TResult rOff; NSString *frOff = nil; TRun(s, &rOff, &frOff, NULL, 1);
                NSString *tag = [NSString stringWithFormat:@"w %.0f size %d home %d right %d left %d rtl %d, no window engine, scroll on", s.w, size, home, right, left, rtl];
                TStripChecks(s, tag, frOff, rOff); n++;
                [CATransaction flush]; }   // (the bar's pool; Core Animation's implicit transaction committed too: no run loop runs here to commit it, and it kept every layer of every bar: 8 GB and more)
            }
            gTEngine = DMEngineAerial; gTNoExtras = NO; gScrollMenus = NO;
            int strips = gStripBars - sb, withOurs = gStripOursBars - so, goLast = gStripGoLast - sg, goPair = gStripGoPair - sq;
            TCheck(goPair > 0, @"S10 no strip whose last page holds another title and Go: the case is not tested");
            printf("%s  S10 no window engine, no Display, no Audio: %d bars with the switch on, %d strips, %d with ours in them (%d with Go their last title, %d of them with another title on Go's page), S0-S9 on each\n",
                   gFails > f0 ? "FAIL" : "PASS", n, strips, withOurs, goLast, goPair);
            gStripBars = sb; gStripSame = ss; gStripNoRoom = sn; gStripPages = sp; gStripCut = sc; gStripOursBars = so; gStripGoLast = sg; gStripGoPair = sq; gStripNoRoomMax = snm; gStripNoRoomAt = sna;
        }
        // Real title sets (1.8.9.5): Safari's, Maps' and Settings' real title sets, a display connected (our Display title), on every width
        //  (each iPad in portrait and landscape, a TV) x Menu Bar Size x right end x Home button or not x right to left, the switch off and on: C1,
        //  C2 (the room used, no gap wider than a title gap), C5, C9, C10, C7, and S0-S11 on every strip; then the owner's case on its own: the 11"
        //  in landscape (1194 pt), Default, Safari in front
        if (TBOnly("real")) {
            int f0 = gFails, n = 0, strips0 = gStripBars, same0 = gStripSame;
            for (int left = 3; left < 6; left++) for (int size = 0; size < 3; size++) for (int wi = 0; wi < kNW; wi++) for (int right = 0; right < kNR; right++)
            for (int home = 0; home < 2 - quick; home++) for (int rtl = 0; rtl < 2; rtl++) { @autoreleasepool {
                TScene s = { kWidths[wi], size, home, right, left, rtl, 0, 0, locs[right] };
                double k = MSBDMenuBarSizeScale(size);
                gScrollMenus = NO; TResult rOff; NSString *frOff = nil; TRun(s, &rOff, &frOff, NULL, 1);
                NSString *tag = [NSString stringWithFormat:@"w %.0f size %d home %d right %d %s rtl %d", s.w, size, home, right, left == 3 ? "Safari" : left == 4 ? "Maps" : "Settings", rtl];
                for (int sm = 0; sm < 2; sm++) {
                    gScrollMenus = sm; TResult r; TRun(s, &r, NULL, NULL, 1);
                    NSString *t2 = sm ? [tag stringByAppendingString:@" scroll on"] : tag;
                    TCheck(!r.titles || r.rightLead - r.titlesEnd >= 16.0 * k - 0.5 - 1e-6, [NSString stringWithFormat:@"C1 the titles reach the right end: %@ (titles to %.1f, right end from %.1f)", t2, r.titlesEnd, r.rightLead]);
                    TC2(r, k, t2);
                    TCheck(!r.oursCut || r.amShown == 0 || r.stripOurs, [NSString stringWithFormat:@"C5 one of ours cut while %d of the app's own show: %@ [%s]", r.amShown, t2, r.names]);
                    TCheck(!r.titles || r.titleBtnEnd <= r.rightBtnLead + 1e-6, [NSString stringWithFormat:@"C9 a title's touch area meets the %s button's: %@", r.rightBtn, t2]);
                    TCheck((r.apItem ? r.apCovers : !r.apBtn) && r.battCovers && !r.apOverBatt, [NSString stringWithFormat:@"C10 the AirPods or battery button not over its item: %@", t2]);
                    { UIView *fg = TBuild(); [fg dm_layoutLogoBody]; NSString *a1 = TFrames(fg); [fg dm_layoutLogoBody]; TCheck([a1 isEqualToString:TFrames(fg)], [NSString stringWithFormat:@"C7 a second layout moved something: %@", t2]); }
                    if (sm) TStripChecks(s, t2, frOff, rOff);
                    if (sm && left == 5) {   // 332 (review 329 309-F1): Show Apps' Own Menus off -- no app's titles, View of ours alone -- lays the bar out as
                        //  Settings with the switch on (it has no titles of its own either): View in the strip where it does not fit, never left out
                        NSString *frOn = nil, *frAM = nil; TResult rOn, rAM;
                        TRun(s, &rOn, &frOn, NULL, 1);
                        gAMOn = NO; TRun(s, &rAM, &frAM, NULL, 1); gAMOn = YES;
                        gVOff++; if (strcmp(rOn.names, rAM.names) || ![frOn isEqualToString:frAM]) gVOffStrips++;
                        TCheck([frOn isEqualToString:frAM] && !strcmp(rOn.names, rAM.names), [NSString stringWithFormat:@"V 332 Show Apps' Own Menus off: not laid out as Settings with it on (View of ours left out of the strip?): %@ [%s] vs [%s]", t2, rAM.names, rOn.names]);
                    }
                    else {   // V (309, KT 17 Dec): a View menu whatever is in front -- Settings has none of its own: one of ours right after Edit; never two
                        int vf0 = gFails;
                        NSArray<NSString *> *nm = [@(r.names) componentsSeparatedByString:@","];
                        NSUInteger e = [nm indexOfObject:@"Edit"], v = [nm indexOfObject:@"View"], views = 0;
                        for (NSString *x in nm) if ([x hasPrefix:@"View"]) views++;
                        TCheck(views <= 1, [NSString stringWithFormat:@"V two View titles: %@ [%s]", t2, r.names]);
                        if (left == 5) {
                            TCheck(v == NSNotFound || (e != NSNotFound && v == e + 1), [NSString stringWithFormat:@"V Settings' View of ours not right after Edit: %@ [%s]", t2, r.names]);
                            if (wi >= kNPortrait && size == 0) { gVLand++; TCheck(v != NSNotFound, [NSString stringWithFormat:@"V Settings in landscape at Default without View: %@ [%s]", t2, r.names]); }
                            if (v != NSNotFound) gVShown++;
                        }
                        gVFails += gFails - vf0;
                    }
                    n++;
                }
                gScrollMenus = NO;
                [CATransaction flush]; }
            }
            // the owner's case (4 Dec): the 11" in landscape, Default, the light right end, Safari in front, a display connected
            TScene own = { 1194, 0, 0, 0, 3, 0, 0, 0, "en_US" };
            gScrollMenus = YES; TResult rm; TRun(own, &rm, NULL, NULL, 1); gScrollMenus = NO;
            TCheck(rm.amShown == 5 && !rm.leftOut && !rm.oursCut, [NSString stringWithFormat:@"real title sets: the 11\" in landscape, Safari in front: not every title shows (%s)", rm.names]);
            printf("%s  the real title sets (Safari, Maps, Settings; a display connected): %d bars, %d strips, %d as with the switch off; the 11\" in landscape at Default with Safari: %s (right end from %.1f, titles to %.1f, date %s)\n",
                   gFails > f0 ? "FAIL" : "PASS", n, gStripBars - strips0, gStripSame - same0, rm.names, rm.rightLead, rm.titlesEnd, rm.dateShown ? "shown" : "gone");
            printf("%s  V (309): Settings' View of ours right after Edit in %d bars (every one of the %d in landscape at Default), never two View titles\n", gVFails || !gVLand ? "FAIL" : "PASS", gVShown, gVLand);
            printf("%s  V (332, review 329 309-F1): Show Apps' Own Menus off lays View of ours out as Settings with it on, the strip included: %d bars with Scroll Menus on, %d different\n", gVOffStrips || !gVOff ? "FAIL" : "PASS", gVOff, gVOffStrips);
            gStripBars = strips0; gStripSame = same0;
        }
        if (TBOnly("D")) TDotsBlock(locs, quick);   // (D, 1.8.9.7: the multitasking dots in the bar)
        // C6: right to left, every frame mirrored; C8: from either date state the same bar after one layout
        for (int sm = 0; sm < (TBOnly("C6") ? 2 : 0); sm++)
        for (int size = 0; size < 3; size++) for (int wi = 0; wi < kNW; wi++) for (int right = 0; right < kNR; right++) for (int left = 0; left < 3; left++) for (int home = 0; home < 2 - quick; home++) { @autoreleasepool {   // (each bar its own pool: the harness kept every bar's autoreleased objects to its end)
            gScrollMenus = sm;
            TScene a = { kWidths[wi], size, home, right, left, 0, 0, 0, locs[right] }, b = a, o = a; b.rtl = 1; o.startOff = 1;
            TResult ra, rb, ro; NSString *fa, *fb, *fo, *ma, *mb; TRun(a, &ra, &fa, &ma, 1); TRun(b, &rb, &fb, &mb, 1); TRun(o, &ro, &fo, NULL, 1);
            NSString *tag = [NSString stringWithFormat:@"w %.0f size %d home %d right %d left %d%s", a.w, size, home, right, left, sm ? " scroll on" : ""];
            // (C6: every frame mirrored; the time label within its slot's slack: 1.8.8's own placing, unchanged here -- StatusBar.x DMShiftLabel puts
            //  the label's left edge where the slot starts, the slot as wide as the text rounded up, so right to left a label of a fractional width,
            //  85.5 pt at Medium on a 2x screen, sits that much toward the slot's other end)
            double dt = rb.timeLead - ra.timeLead, slack = MAX(ra.timeSlack, rb.timeSlack);
            TCheck([ma isEqualToString:mb] && fabs(dt) <= slack + 1e-6, [NSString stringWithFormat:@"C6 right to left is not the mirror: %@ (the time %.2f apart, its slot's slack %.2f)\n   ltr %@\n   rtl %@", tag, dt, slack, fa, fb]);
            // (C8: from either date state one layout gives the same bar; only within the date's half point either way (BarEnds.h MSBDBarDateShows,
            //  so it does not switch at every layout) does each state hold -- then the titles are the same from either and the date kept as it was)
            double k = MSBDMenuBarSizeScale(size), margin = ra.rightLead - (ra.leftEnd + 16.0 * k);
            BOOL band = ![fa isEqualToString:fo] && ra.dateShown && !ro.dateShown && margin >= -0.5 - 1e-6 && margin < 0.5 + 1e-6
                        && !strcmp(ra.names, ro.names) && ra.titlesEnd == ro.titlesEnd;
            if (band && !sm) gBand++;
            TCheck([fa isEqualToString:fo] || band, [NSString stringWithFormat:@"C8 one layout from the other date state gives another bar: %@ (the date's margin %.2f)\n   from on  %@\n   from off %@", tag, margin, fa, fo]);
            [CATransaction flush]; }   // (the bar's pool; Core Animation's implicit transaction committed too: no run loop runs here to commit it, and it kept every layer of every bar: 8 GB and more)
        }
        if (gBand) printf("NOTE  %d bars within the date's half point either way: each date state held, the titles the same from either (C8)\n", gBand);
        if (gTight) printf("NOTE  %d bars with no title left and the date gone where the right end still comes within a title gap of the logo or the traffic lights (closest %.1f pt: %s)\n", gTight, gTightGap, gTightAt.UTF8String);
        char glyph[80] = "";   // (TB_AP_GLYPH: how many of those show the AirPods item as its glyph alone)
        if (TB_AP_GLYPH) snprintf(glyph, sizeof glyph, ", %d of them its glyph alone", gAPGlyphBars);
        printf("C2: %d bars with a title left out (the most room left unused %.1f pt: %s), %d bars' gaps inside the menus checked; %d bars with a Live Activity's pill\n", gC2LeftOut, gC2MaxUnused, gC2MaxAt ? gC2MaxAt.UTF8String : "-", gC2Inner, gPillBars);
        printf("%s  %d bars (11 widths: 6 portrait, 4 landscape, a TV x 3 sizes x %d right ends x 3 title sets x Home button or not x right to left x from either date state, + iPadOS's other-region item): C1 never meet, C2 the room up to the right end used and no gap wider than a title gap, C4 the date only when needed and the time stays, C5 ours last, C9 no two touch areas meet, C10 the AirPods and battery buttons over their items (%d bars with the AirPods item%s), C7 a second layout the same; C6 mirrored, C8 one layout from either state\n",
               gFails ? "FAIL" : "PASS", fails0, kNR, gAPBars, glyph);
        gScrollMenus = NO;
        printf("%s  Scroll Menus That Don't Fit on, the same %d bars: C1-C10 as above, and where the two ends' rule left the app's menus out (%d bars) S1-S8: %d strips, every title reachable, whole and in the strip's room (S1, S2; %d first titles cut short, wider alone than the room), ours at one place, the chevrons (S3), from its start the rule's titles less at most one (S5), %d pages on and back, a swipe and the wheel (S6), another app and the switch off (S7), the room ours (S8), nothing moved under an open menu (S9); %d bars without a strip, too little room for one (S0, the widest %.1f pt: %s); %d bars as with the switch off (S4)\n",
               gFails ? "FAIL" : "PASS", fails0, gStripBars + gStripNoRoom, gStripBars, gStripCut, gStripPages, gStripNoRoom, gStripNoRoomMax, gStripNoRoomAt ? gStripNoRoomAt.UTF8String : "-", gStripSame);
        if (dump) fclose(dump);
        return gFails ? 1 : 0;
    }
}
