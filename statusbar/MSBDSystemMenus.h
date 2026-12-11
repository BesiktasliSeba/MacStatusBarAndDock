// MSBDSystemMenus.h -- Internal module interface for M05 SystemMenus (Wave 1).
// Covers right-side menu bar status items, popovers, Audio mixing & Mute icon, Live Activities, and Modern/Classic About This iPad.
#pragma once

#import "MSBDCoreInternal.h"
#include "../common/BatteryMenu.h"
#include "../common/LiveActivities.h"
#include "../common/AirPodsMenu.h"       // (MSBDAirPodsMenuOn, MSBD_AIRPODS_MENU_KEY: StatusBar.x's prefs load; AirPodsMenu.h included it)
#include "../common/AboutClassicRule.h"  // (MSBDAboutStyleIsClassic: StatusBar.x's prefs load; AboutClassic.h included it)

extern int proc_name(int pid, void *buffer, uint32_t buffersize);   // (libproc, not in the iOS SDK: the audio code's and StatusBar.x's debug-only now-playing line: StatusBar.x declared it with the audio code, now in the module)
@class DMLABars, DMAXButton, DMWiFiListing, DMWiFiHeaderRow, DMWiFiNetworkRow, DMLAPill;   // (their @interfaces: MSBDSystemMenusClasses.h)


#ifndef MSBD_CORE_MONOLITH_TU   // (StatusBar.x imports the classes itself where WiFiMenu.h was: after its own DMRow and DMAXButton)
#import "MSBDSystemMenusClasses.h"
#endif

static const CGFloat kWiFiSwitchRowH = 34.0;

// ---- Primary Module Interface (design-statusbar-modules.md Section 2.2 M05) ----
MSBD_INTERNAL void MSBDSystemMenusOpenWiFi(UIButton *btn);
MSBD_INTERNAL void MSBDSystemMenusOpenBattery(UIButton *btn);
MSBD_INTERNAL void MSBDSystemMenusOpenAirPods(UIButton *btn);
MSBD_INTERNAL void MSBDSystemMenusOpenAudio(UIButton *btn);
MSBD_INTERNAL void MSBDSystemMenusOpenAboutThisIPad(UIView *host);
MSBD_INTERNAL void MSBDSystemMenusLogAboutState(void);   // (174: the About window's state in the log -- the debug trigger "aboutstate")
MSBD_INTERNAL void MSBDSystemMenusOpenAboutApp(UIView *host, SBApplication *app);
MSBD_INTERNAL void MSBDAudioRepublishSaved(void);

// Cross-part global exports (CrossPartAPI.h: default visibility preserved for 1.8.9.5.1 parity)
BOOL DMAudioInCall(NSString *bid);
BOOL DMAudioIsSourceMuted(NSString *bid);

// ---- Explicit encapsulated state accessors (replacing 12 former shared statics) ----
MSBD_INTERNAL BOOL *MSBDAboutStyleClassicPtr(void);
MSBD_INTERNAL BOOL *MSBDAudioTabShownPtr(void);
MSBD_INTERNAL BOOL *MSBDAudioCheckNowPtr(void);
MSBD_INTERNAL id __strong *MSBDRingerControlPtr(void);
MSBD_INTERNAL UIView *MSBDWiFiPanelGet(void);
MSBD_INTERNAL BOOL *MSBDWiFiScanningPtr(void);
MSBD_INTERNAL CFTimeInterval *MSBDWiFiOpenedAtPtr(void);
MSBD_INTERNAL id MSBDWiFiListGet(void);
MSBD_INTERNAL DMWiFiListing *MSBDWiFiListingGet(void);
MSBD_INTERNAL NSMutableArray<NSString *> *__strong *MSBDWiFiMenuOrderPtr(void);
MSBD_INTERNAL NSArray<NSString *> *__strong *MSBDWiFiLastOrderPtr(void);
MSBD_INTERNAL const void *MSBDLAPillsKey(void);
#if DEBUG
MSBD_INTERNAL int *MSBDWiFiFakeStatePtr(void);
MSBD_INTERNAL NSArray *MSBDWiFiFakeGet(void);
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void);
MSBD_INTERNAL NSString *MSBDAudioSourceGet(void);
#endif

// ---- Subsystem entry points used by StatusBar.x & Control Center tiles ----
MSBD_INTERNAL void MSBDWiFiApplyPref(BOOL want);
MSBD_INTERNAL BOOL MSBDWiFiOSOK(void);
MSBD_INTERNAL BOOL MSBDWiFiSupported(void);
MSBD_INTERNAL BOOL MSBDWiFiPowered(void);
MSBD_INTERNAL void MSBDWiFiSetPower(BOOL on);
MSBD_INTERNAL BOOL MSBDWiFiAssociated(void);
MSBD_INTERNAL NSString *MSBDWiFiCurrentName(void);
MSBD_INTERNAL NSString *MSBDWiFiDiagLine(void);
MSBD_INTERNAL NSString *MSBDWiFiTag(NSString *ssid);
MSBD_INTERNAL CGFloat MSBDWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k);
MSBD_INTERNAL void MSBDWiFiRefreshIcon(UIView *fg);
MSBD_INTERNAL void MSBDWiFiMenuGone(NSString *why);
MSBD_INTERNAL id MSBDWiFiListController(void);
MSBD_INTERNAL NSArray *MSBDWiFiRecords(void);
MSBD_INTERNAL BOOL MSBDWiFiRecKnown(id r);
MSBD_INTERNAL NSArray *MSBDWiFiMenuItems(NSString **signatureOut);
MSBD_INTERNAL void MSBDWiFiStartScanning(void);
MSBD_INTERNAL void MSBDWiFiStopScanning(NSString *why);
MSBD_INTERNAL void MSBDWiFiListChanged(void);
MSBD_INTERNAL void MSBDWiFiLogMenu(NSString *what);

MSBD_INTERNAL void MSBDBattApplyPref(BOOL on);
MSBD_INTERNAL MSBDBattRightSide MSBDBattCCLayout(UIView *fg, BOOL rtl, CGFloat clockEdge, CGFloat midY, UIFont *timeFont, CGFloat k, BOOL spot, CGFloat spotW, CGFloat spotSlop, CGFloat gap);
MSBD_INTERNAL void MSBDBattCCLight(BOOL lit);
MSBD_INTERNAL void MSBDBattOpenControlCenter(UIButton *btn);
MSBD_INTERNAL void MSBDBattMenuGone(NSString *why);
MSBD_INTERNAL void MSBDBattLayoutButton(UIView *fg, CGFloat left, CGFloat k);
MSBD_INTERNAL void MSBDBattLockLayout(UIView *fg);
MSBD_INTERNAL Class MSBDBattItemClass(void);
MSBD_INTERNAL void MSBDBattHoldBar(UIView *fg);
MSBD_INTERNAL BOOL MSBDBattHoldTakes(id battery, long long *state);
MSBD_INTERNAL void MSBDBattInsideApplyPref(BOOL on);
MSBD_INTERNAL void MSBDBattInsideBar(UIView *fg);
MSBD_INTERNAL BOOL MSBDBattInsideBarOurs(UIView *fg);
MSBD_INTERNAL void MSBDBattInsideLeftToIOS(UIView *fg);
MSBD_INTERNAL void MSBDBattInsideLockLayout(UIView *fg, BOOL wasOurs);
MSBD_INTERNAL BOOL MSBDBattInsideNumberIn(UIView *fg);

MSBD_INTERNAL void MSBDAirPodsApplyPref(BOOL on);
MSBD_INTERNAL void MSBDAirPodsLayoutButton(UIView *fg, CGFloat left, CGFloat k);
MSBD_INTERNAL CGFloat MSBDAirPodsLayoutOwnIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k);
MSBD_INTERNAL void MSBDAirPodsLockLayout(UIView *fg);
MSBD_INTERNAL void MSBDAirPodsMenuGone(NSString *why);

MSBD_INTERNAL void MSBDLAApplyPrefs(BOOL on, BOOL np, BOOL timers, BOOL calls, BOOL apps);
MSBD_INTERNAL CGFloat MSBDLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k);
MSBD_INTERNAL void MSBDLAHidePills(UIView *fg);
MSBD_INTERNAL void MSBDLAMenuGone(NSString *why);
MSBD_INTERNAL void MSBDLAOpenCard(DMLAPill *pill);
MSBD_INTERNAL DMLAPill *MSBDLAPillAt(UIView *fg, CGPoint p);
MSBD_INTERNAL BOOL MSBDLAPillsEdge(UIView *fg, UIWindow *w, BOOL rtl, CGFloat *edge);
MSBD_INTERNAL void MSBDLAScreenOn(void);

MSBD_INTERNAL NSString *MSBDPackageVersionLookup(NSString *package);
MSBD_INTERNAL NSString *MSBDJailbreakTitleNow(void);
MSBD_INTERNAL NSString *MSBDJailbreakAfterRestartNow(void);

MSBD_INTERNAL BOOL MSBDMixAudioOn(void);
MSBD_INTERNAL void MSBDWatchAudioPlaying(void);
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioCandidateBundleIDs(void);
MSBD_INTERNAL NSArray *MSBDAudioMenuItems(NSUInteger *countOut);
MSBD_INTERNAL void MSBDAudioRefreshOpenRows(void);
MSBD_INTERNAL void MSBDAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged);
MSBD_INTERNAL float MSBDAudioVolumeForBundle(NSString *bid);
MSBD_INTERNAL int MSBDAudioVolumeToken(NSString *bid);
MSBD_INTERNAL void MSBDSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit);

MSBD_INTERNAL BOOL MSBDMuteIconWanted(void);
MSBD_INTERNAL UIImageView *MSBDMuteIcon(UIView *fg, CGFloat k);
MSBD_INTERNAL void MSBDRingerChanged(BOOL muted, NSString *why);
MSBD_INTERNAL int MSBDRingerMutedState(void);
MSBD_INTERNAL void MSBDReadRingerState(void);
MSBD_INTERNAL CGFloat MSBDWiFiIconHeightForScale(CGFloat k);
MSBD_INTERNAL UIImage *MSBDMuteGlyphForHeight(CGFloat iconH);

#if DEBUG
MSBD_INTERNAL BOOL MSBDWiFiTrigger(NSString *cmd);
MSBD_INTERNAL BOOL MSBDBattTrigger(NSString *cmd);
MSBD_INTERNAL BOOL MSBDAPTrigger(NSString *cmd);
MSBD_INTERNAL void MSBDAPFakeBarItem(NSString *args);
MSBD_INTERNAL void MSBDAPFakeBarRecheck(UIView *bar);
MSBD_INTERNAL BOOL MSBDLATrigger(NSString *cmd);
#endif

#ifndef MSBD_SYSTEMMENUS_TU
#define gAboutStyleClassic (*MSBDAboutStyleClassicPtr())
#define gAudioTabShown (*MSBDAudioTabShownPtr())
#define gDMAudioCheckNow (*MSBDAudioCheckNowPtr())
#define gRingerControl (*MSBDRingerControlPtr())
#define gWiFiPanel (MSBDWiFiPanelGet())
#define gWiFiScanning (*MSBDWiFiScanningPtr())
#define gWiFiOpenedAt (*MSBDWiFiOpenedAtPtr())
#define gWiFiList (MSBDWiFiListGet())
#define gWiFiListing (MSBDWiFiListingGet())
#define gWiFiMenuOrder (*MSBDWiFiMenuOrderPtr())
#define gWiFiLastOrder (*MSBDWiFiLastOrderPtr())
#define kLAPillsKey (MSBDLAPillsKey())
#if DEBUG
#define gWiFiFakeState (*MSBDWiFiFakeStatePtr())
#define gWiFiFake (MSBDWiFiFakeGet())
#define gAudioPlayingBundleIDs (MSBDAudioPlayingBundleIDsGet())
#define gDMAudioSource (MSBDAudioSourceGet())
#endif

static inline void DMOpenWiFiMenu(UIButton *btn) { MSBDSystemMenusOpenWiFi(btn); }
static inline void DMOpenBatteryMenu(UIButton *btn) { MSBDSystemMenusOpenBattery(btn); }
static inline void DMOpenAirPodsMenu(UIButton *btn) { MSBDSystemMenusOpenAirPods(btn); }
static inline void DMOpenAudioMenu(UIButton *btn) { MSBDSystemMenusOpenAudio(btn); }
static inline void DMShowAbout(UIView *host) { MSBDSystemMenusOpenAboutThisIPad(host); }
static inline void DMShowAppAbout(UIView *host, SBApplication *app) { MSBDSystemMenusOpenAboutApp(host, app); }

static inline void DMWiFiApplyPref(BOOL want) { MSBDWiFiApplyPref(want); }
static inline BOOL DMWiFiOSOK(void) { return MSBDWiFiOSOK(); }
static inline BOOL DMWiFiSupported(void) { return MSBDWiFiSupported(); }
static inline BOOL DMWiFiPowered(void) { return MSBDWiFiPowered(); }
static inline void DMWiFiSetPower(BOOL on) { MSBDWiFiSetPower(on); }
static inline BOOL DMWiFiAssociated(void) { return MSBDWiFiAssociated(); }
static inline NSString *DMWiFiCurrentName(void) { return MSBDWiFiCurrentName(); }
static inline NSString *DMWiFiDiagLine(void) { return MSBDWiFiDiagLine(); }
static inline NSString *DMWiFiTag(NSString *ssid) { return MSBDWiFiTag(ssid); }
static inline CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return MSBDWiFiLayoutIcon(fg, left, midY, k); }
static inline void DMWiFiRefreshIcon(UIView *fg) { MSBDWiFiRefreshIcon(fg); }
static inline void DMWiFiMenuGone(NSString *why) { MSBDWiFiMenuGone(why); }
static inline id DMWiFiListController(void) { return MSBDWiFiListController(); }
static inline NSArray *DMWiFiRecords(void) { return MSBDWiFiRecords(); }
static inline BOOL DMWiFiRecKnown(id r) { return MSBDWiFiRecKnown(r); }
static inline NSArray *DMWiFiMenuItems(NSString **signatureOut) { return MSBDWiFiMenuItems(signatureOut); }
static inline void DMWiFiStartScanning(void) { MSBDWiFiStartScanning(); }
static inline void DMWiFiStopScanning(NSString *why) { MSBDWiFiStopScanning(why); }
static inline void DMWiFiListChanged(void) { MSBDWiFiListChanged(); }
static inline void DMWiFiLogMenu(NSString *what) { MSBDWiFiLogMenu(what); }
static inline CGFloat DMWiFiIconHeight(CGFloat k) { return MSBDWiFiIconHeightForScale(k); }

static inline void DMBattApplyPref(BOOL on) { MSBDBattApplyPref(on); }
static inline MSBDBattRightSide DMBattCCLayout(UIView *fg, BOOL rtl, CGFloat clockEdge, CGFloat midY, UIFont *timeFont, CGFloat k, BOOL spot, CGFloat spotW, CGFloat spotSlop, CGFloat gap) { return MSBDBattCCLayout(fg, rtl, clockEdge, midY, timeFont, k, spot, spotW, spotSlop, gap); }
static inline void DMBattCCLight(BOOL lit) { MSBDBattCCLight(lit); }
static inline void DMBattOpenControlCenter(UIButton *btn) { MSBDBattOpenControlCenter(btn); }
static inline void DMBattMenuGone(NSString *why) { MSBDBattMenuGone(why); }
static inline void DMBattLayoutButton(UIView *fg, CGFloat left, CGFloat k) { MSBDBattLayoutButton(fg, left, k); }
static inline void DMBattLockLayout(UIView *fg) { MSBDBattLockLayout(fg); }
static inline Class DMBattItemClass(void) { return MSBDBattItemClass(); }
static inline void DMBattHoldBar(UIView *fg) { MSBDBattHoldBar(fg); }
static inline BOOL DMBattHoldTakes(id battery, long long *state) { return MSBDBattHoldTakes(battery, state); }
static inline void DMBattInsideApplyPref(BOOL on) { MSBDBattInsideApplyPref(on); }
static inline void DMBattInsideBar(UIView *fg) { MSBDBattInsideBar(fg); }
static inline BOOL DMBattInsideBarOurs(UIView *fg) { return MSBDBattInsideBarOurs(fg); }
static inline void DMBattInsideLeftToIOS(UIView *fg) { MSBDBattInsideLeftToIOS(fg); }
static inline void DMBattInsideLockLayout(UIView *fg, BOOL wasOurs) { MSBDBattInsideLockLayout(fg, wasOurs); }
static inline BOOL DMBattInsideNumberIn(UIView *fg) { return MSBDBattInsideNumberIn(fg); }

static inline void DMAirPodsApplyPref(BOOL on) { MSBDAirPodsApplyPref(on); }
static inline void DMAirPodsLayoutButton(UIView *fg, CGFloat left, CGFloat k) { MSBDAirPodsLayoutButton(fg, left, k); }
static inline CGFloat DMAirPodsLayoutOwnIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return MSBDAirPodsLayoutOwnIcon(fg, left, midY, k); }
static inline void DMAirPodsLockLayout(UIView *fg) { MSBDAirPodsLockLayout(fg); }
static inline void DMAirPodsMenuGone(NSString *why) { MSBDAirPodsMenuGone(why); }

#define DMLAApplyPrefs MSBDLAApplyPrefs
static inline CGFloat DMLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return MSBDLALayoutPills(fg, left, midY, k); }
static inline void DMLAHidePills(UIView *fg) { MSBDLAHidePills(fg); }
static inline void DMLAMenuGone(NSString *why) { MSBDLAMenuGone(why); }
static inline void DMLAOpenCard(DMLAPill *pill) { MSBDLAOpenCard(pill); }
static inline DMLAPill *DMLAPillAt(UIView *fg, CGPoint p) { return MSBDLAPillAt(fg, p); }
static inline BOOL DMLAPillsEdge(UIView *fg, UIWindow *w, BOOL rtl, CGFloat *edge) { return MSBDLAPillsEdge(fg, w, rtl, edge); }
static inline void DMLAScreenOn(void) { MSBDLAScreenOn(); }

static inline NSString *DMPackageVersion(NSString *package) { return MSBDPackageVersionLookup(package); }
static inline NSString *DMJailbreakTitle(void) { return MSBDJailbreakTitleNow(); }
static inline NSString *DMJailbreakAfterRestart(void) { return MSBDJailbreakAfterRestartNow(); }

static inline BOOL DMMixAudioOn(void) { return MSBDMixAudioOn(); }
static inline void DMWatchAudioPlaying(void) { MSBDWatchAudioPlaying(); }
static inline NSArray<NSString *> *DMAudioCandidateBundleIDs(void) { return MSBDAudioCandidateBundleIDs(); }
static inline NSArray *DMAudioMenuItems(NSUInteger *countOut) { return MSBDAudioMenuItems(countOut); }
static inline void DMAudioRefreshOpenRows(void) { MSBDAudioRefreshOpenRows(); }
static inline void DMAudioRepublishSaved(void) { MSBDAudioRepublishSaved(); }
static inline void DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged) { MSBDAudioSingleSourceUpdate(playing, mixingJustChanged); }
static inline float DMAudioVolumeForBundle(NSString *bid) { return MSBDAudioVolumeForBundle(bid); }
static inline int DMAudioVolumeToken(NSString *bid) { return MSBDAudioVolumeToken(bid); }
static inline void DMSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit) { MSBDSetAudioVolumeAndNotify(bid, value, commit); }

static inline BOOL DMMuteIconWanted(void) { return MSBDMuteIconWanted(); }
static inline UIImageView *DMMuteIcon(UIView *fg, CGFloat k) { return MSBDMuteIcon(fg, k); }
static inline UIImage *DMMuteGlyph(CGFloat iconH) { return MSBDMuteGlyphForHeight(iconH); }
static inline void DMRingerChanged(BOOL muted, NSString *why) { MSBDRingerChanged(muted, why); }
static inline int DMRingerMutedState(void) { return MSBDRingerMutedState(); }
static inline void DMReadRingerState(void) { MSBDReadRingerState(); }

#if DEBUG
static inline BOOL DMWiFiTrigger(NSString *cmd) { return MSBDWiFiTrigger(cmd); }
static inline BOOL DMBattTrigger(NSString *cmd) { return MSBDBattTrigger(cmd); }
static inline BOOL DMAPTrigger(NSString *cmd) { return MSBDAPTrigger(cmd); }
static inline void DMAPFakeBarItem(NSString *args) { MSBDAPFakeBarItem(args); }
static inline void DMAPFakeBarRecheck(UIView *bar) { MSBDAPFakeBarRecheck(bar); }
static inline BOOL DMLATrigger(NSString *cmd) { return MSBDLATrigger(cmd); }
#endif
#endif /* !MSBD_SYSTEMMENUS_TU */

#ifdef MSBD_M05_UNIT_TEST
// Direct-linking unit-test seams for M05 tests on Mac Catalyst
MSBD_INTERNAL void MSBDTestSetBattFakeServices(NSDictionary *smart, NSDictionary *pmu, NSDictionary *iops, double *nowPtr);
MSBD_INTERNAL void MSBDTestBattResetService(void);
MSBD_INTERNAL NSArray *MSBDTestBattMenuItems(NSString **sigOut);
MSBD_INTERNAL NSString *MSBDTestBattAXValue(void);
MSBD_INTERNAL int MSBDTestBattFromNow(void);
MSBD_INTERNAL void MSBDTestBattWhyNote(void);
MSBD_INTERNAL void MSBDTestBattInsideOne(UIView *v, BOOL shown);
MSBD_INTERNAL void MSBDTestBattHoldEveryBar(void);
MSBD_INTERNAL void MSBDTestSetAPFakeClasses(const char *btMgr, const char *btDev, const char *bcDev);
#endif
