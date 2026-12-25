// MSBDMacSwitcher.h -- the Mac Switcher module's interface to the rest of MacStatusBarCore (Wave 1 M13: MSBDMacSwitcher.m).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDMSW_<name>, at the end of MSBDMacSwitcher.m);
// in the core TU the macros below keep the old names. Module types and macros the core uses live here.
// (behaviour-preserving move from the 1.8.9.5.1 + Wave 0 + M15 sources, Wave 1 M13)
#pragma once
#include "../common/CrossPartAPI.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"   // (their helpers are the module's: the core needs their types only)
#ifndef MSBD_MSW_MODULE_TU
#define MSBD_MSW_DISPLAYS_NO_IMPL 1   // (the core sees DMMSWModel's interface only: its @implementation is the module's, in MSBDMacSwitcher.m)
#endif
#include "MSWDisplays.h"   // (the module's rule header: types the core uses)
#include "MSWEngineRecords.h"   // (the module's rule header: types the core uses)
#pragma clang diagnostic pop
@class DMMSWTile;
@class DMNativeWindow;   // (the core's native window class: MSBDCoreInternal.h declares it for modules, StatusBar.x defines it)

#define gMSWDesks (DMMSWM()->desks)   // the desktops' ids of the model in use, in strip order
#define gMSWCur (DMMSWM()->cur)       // its current desktop's place

MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppKeysOnly(void);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWAppName(NSString *bundle);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppSwitcherAvailable(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWAppSwitcherAvailableOn(UIScreen *s);
MSBD_INTERNAL void MSBDMSW_DMMSWApplyPref(BOOL want);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWBareTypes(const char *enc);
MSBD_INTERNAL void MSBDMSW_DMMSWClose(DMMSWTile *pick, BOOL animated);
MSBD_INTERNAL NSInteger MSBDMSW_DMMSWCurId(void);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWDeskName(NSUInteger i);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWDiagLine(void);
MSBD_INTERNAL void MSBDMSW_DMMSWDockMovedRecords(void);
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWElsewhereIndex(NSString *b);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWForMain(void);
MSBD_INTERNAL void MSBDMSW_DMMSWForgetApp(NSString *b);
MSBD_INTERNAL UIView *MSBDMSW_DMMSWFullScreenView(NSString *bundle, BOOL logAll);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWGesturesOn(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWHasMethod(Class c, NSString *sel, NSString *types);
MSBD_INTERNAL void MSBDMSW_DMMSWHomeTick(void);
MSBD_INTERNAL void MSBDMSW_DMMSWHookActivation(void);
MSBD_INTERNAL void MSBDMSW_DMMSWHookHomeButton(void);
#if DEBUG
MSBD_INTERNAL void MSBDMSW_DMMSWInstallProbes(void);
#endif
MSBD_INTERNAL BOOL MSBDMSW_DMMSWIsOpen(void);
MSBD_INTERNAL void MSBDMSW_DMMSWKeptMadeFullScreen(NSString *b, BOOL full);
MSBD_INTERNAL void MSBDMSW_DMMSWKeysRefresh(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWLaunchSwitches(NSString *b);
MSBD_INTERNAL DMMSWModel *MSBDMSW_DMMSWM(void);
MSBD_INTERNAL void MSBDMSW_DMMSWMWCloseQuitAway(NSString *b);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWMulti(void);
MSBD_INTERNAL void MSBDMSW_DMMSWNewStage(UIView *stage, NSString *b);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWOSOK(void);
MSBD_INTERNAL void MSBDMSW_DMMSWOpen(NSString *why);
MSBD_INTERNAL void MSBDMSW_DMMSWOpenOn(UIScreen *s, NSString *why);
MSBD_INTERNAL void MSBDMSW_DMMSWOurWallChanged(void);
MSBD_INTERNAL void MSBDMSW_DMMSWPurgeOpenTiles(NSString *b);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWQuietTransition(NSString *open, NSString *why);
MSBD_INTERNAL void MSBDMSW_DMMSWRecordsBeforeRestore(NSArray<NSString *> *savedApps);
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWSMAimPlace(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAlive(NSMutableSet<NSString *> *keys, NSMutableSet<NSString *> *apps);
MSBD_INTERNAL void MSBDMSW_DMMSWSMApply(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedBringHere(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSDictionary<NSString *, id> *askedEntity, id identity);
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSW_DMMSWSMAskedDeskWindows(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedFull(id ctx, NSArray<NSArray *> *asked, NSArray<NSString *> *fresh, NSDictionary<NSString *, id> *askedEntity, id identity, NSString *front);
MSBD_INTERNAL void MSBDMSW_DMMSWSMAskedJoined(NSArray<NSString *> *fresh, NSArray<NSString *> *left);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMAskedLeaveOn(id identity, NSArray<NSString *> *keys);
MSBD_INTERNAL void MSBDMSW_DMMSWSMAskedOnEmpty(NSArray<NSString *> *keys);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMCanTake(void);
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMCardPicture(UIView *card, CGRect *onScreen);
MSBD_INTERNAL NSArray *MSBDMSW_DMMSWSMCollect(UIView *root);
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMComposedDesktop(NSInteger did, CGRect b);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMDeskFull(NSInteger did);
MSBD_INTERNAL UIView *MSBDMSW_DMMSWSMDeskPicture(NSInteger did, CGRect b);
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSW_DMMSWSMDeskWindows(NSInteger did);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWSMDiagLine(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMDropRefused(NSInteger did);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMElsewhere(NSString *k);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMElsewhereFor(id identity, NSString *key);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMJoin(id ctx, id act, NSString *key);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMJoinOn(id identity, id ctx, id act, NSString *key);
MSBD_INTERNAL void MSBDMSW_DMMSWSMLeftOut(NSArray<NSString *> *keys, NSString *desk);
MSBD_INTERNAL void MSBDMSW_DMMSWSMMerged(NSUInteger into);
MSBD_INTERNAL void MSBDMSW_DMMSWSMMoveFinish(NSString *b, NSInteger toId);
MSBD_INTERNAL void MSBDMSW_DMMSWSMMoveRecord(NSString *b, NSInteger toId);
MSBD_INTERNAL void MSBDMSW_DMMSWSMRecordFirst(void);
MSBD_INTERNAL NSNumber *MSBDMSW_DMMSWSMRecordOf(NSString *k);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMRedirect(NSInteger side, CGFloat v, NSString *why);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMRequestEmpty(id identity, NSString *why);
MSBD_INTERNAL NSString *MSBDMSW_DMMSWSMShowDesk(NSInteger did, NSString *why);
MSBD_INTERNAL id MSBDMSW_DMMSWSMShownOn(id identity);
MSBD_INTERNAL NSUInteger MSBDMSW_DMMSWSMStagesNow(NSMutableArray<NSArray<NSString *> *> *stages);
MSBD_INTERNAL id MSBDMSW_DMMSWSMStateStage(id identity);
MSBD_INTERNAL void MSBDMSW_DMMSWSMSwitchRun(NSUInteger to, NSString *why, CGFloat v, void (^done)(void));
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMTVDesktops(id identity);
MSBD_INTERNAL void MSBDMSW_DMMSWSMTaken(void);
MSBD_INTERNAL void MSBDMSW_DMMSWSMTakenLift(NSInteger k, CGFloat v);
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMTrigger(NSString *cmd);
#endif
MSBD_INTERNAL UIScreen *MSBDMSW_DMMSWScreen(void);
MSBD_INTERNAL void MSBDMSW_DMMSWScreenOff(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWShowAppSwitcher(void);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWShowAppSwitcherOn(UIScreen *s);
MSBD_INTERNAL BOOL MSBDMSW_DMMSWStockOnce(void);
MSBD_INTERNAL void MSBDMSW_DMMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void));
MSBD_INTERNAL void MSBDMSW_DMMSWTick(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMMSWTrigger(NSString *cmd);
#endif
MSBD_INTERNAL BOOL MSBDMSW_DMMSWWindowElsewhere(NSString *b);
MSBD_INTERNAL NSArray<UIView *> *MSBDMSW_DMRStripBurstBeginForViews(NSArray<UIView *> *taking);
MSBD_INTERNAL void MSBDMSW_DMRStripBurstEnd(NSArray<UIView *> *burst);
MSBD_INTERNAL double MSBDMSW_DMRStripFlightDelay(UIView *window);
MSBD_INTERNAL CGRect MSBDMSW_DMRStripFlightRect(UIView *window, BOOL *faded);
MSBD_INTERNAL void MSBDMSW_DMRStripForgetQuitApp(NSString *k);
MSBD_INTERNAL CGRect MSBDMSW_DMRStripHomeAreaBeside(CGRect area);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripHomeBandOn(void);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripKeys(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDMSW_DMRStripLanded(UIView *window);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripMenuOffered(void);
MSBD_INTERNAL void MSBDMSW_DMRStripMenuReveal(void);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripMoveOffered(void);
MSBD_INTERNAL CGRect MSBDMSW_DMRStripNativeFlight(DMNativeWindow *w, BOOL into);
MSBD_INTERNAL void MSBDMSW_DMRStripNativeLanded(DMNativeWindow *w);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripOn(void);
MSBD_INTERNAL void MSBDMSW_DMRStripRestoreEntry(UIView *st, NSDictionary *saved);
MSBD_INTERNAL NSDictionary *MSBDMSW_DMRStripSavedEntry(UIView *st);
MSBD_INTERNAL void MSBDMSW_DMRStripSwitchedOff(void);
MSBD_INTERNAL void MSBDMSW_DMRStripTick(void);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripTickNeeded(void);
MSBD_INTERNAL void MSBDMSW_DMRStripWillMinimize(UIView *stage);
MSBD_INTERNAL int MSBDMSW_DMRStripSide(void);
MSBD_INTERNAL CGRect MSBDMSW_DMRStripPlaceNow(UIView *st);
MSBD_INTERNAL BOOL MSBDMSW_DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);
MSBD_INTERNAL BOOL MSBDMSW_DMWinCardBusy(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSW_DMRStripTrigger(NSString *cmd);
MSBD_INTERNAL BOOL MSBDMSW_DMWinCardTrigger(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDMSW_DMWinCardsSwitcherComing(long long mode);
MSBD_INTERNAL void MSBDMSW_DMWinCardsTick(void);
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> * __strong (*MSBDMSW_gMSWAwayNatives_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMSW_gMSWDiagButton_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDMSW_gMSWFullScreen_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWGoToAppDesk_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWOn_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWOpen_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWSMEmptyTaken_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWSwipeQuit_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWSwitching_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gMSWTrackEnding_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDMSW_gMSWWinDesk_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSW_gRStripPref_ref(void));
MSBD_INTERNAL const void * (*MSBDMSW_kMSWNativeDeskKey_ref(void));

#ifndef MSBD_MSW_MODULE_TU
#define DMMSWAppKeysOnly MSBDMSW_DMMSWAppKeysOnly
#define DMMSWAppName MSBDMSW_DMMSWAppName
#define DMMSWAppSwitcherAvailable MSBDMSW_DMMSWAppSwitcherAvailable
#define DMMSWAppSwitcherAvailableOn MSBDMSW_DMMSWAppSwitcherAvailableOn
#define DMMSWApplyPref MSBDMSW_DMMSWApplyPref
#define DMMSWBareTypes MSBDMSW_DMMSWBareTypes
#define DMMSWClose MSBDMSW_DMMSWClose
#define DMMSWCurId MSBDMSW_DMMSWCurId
#define DMMSWDeskName MSBDMSW_DMMSWDeskName
#define DMMSWDiagLine MSBDMSW_DMMSWDiagLine
#define DMMSWDockMovedRecords MSBDMSW_DMMSWDockMovedRecords
#define DMMSWElsewhereIndex MSBDMSW_DMMSWElsewhereIndex
#define DMMSWForMain MSBDMSW_DMMSWForMain
#define DMMSWForgetApp MSBDMSW_DMMSWForgetApp
#define DMMSWFullScreenView MSBDMSW_DMMSWFullScreenView
#define DMMSWGesturesOn MSBDMSW_DMMSWGesturesOn
#define DMMSWHasMethod MSBDMSW_DMMSWHasMethod
#define DMMSWHomeTick MSBDMSW_DMMSWHomeTick
#define DMMSWHookActivation MSBDMSW_DMMSWHookActivation
#define DMMSWHookHomeButton MSBDMSW_DMMSWHookHomeButton
#if DEBUG
#define DMMSWInstallProbes MSBDMSW_DMMSWInstallProbes
#endif
#define DMMSWIsOpen MSBDMSW_DMMSWIsOpen
#define DMMSWKeptMadeFullScreen MSBDMSW_DMMSWKeptMadeFullScreen
#define DMMSWKeysRefresh MSBDMSW_DMMSWKeysRefresh
#define DMMSWLaunchSwitches MSBDMSW_DMMSWLaunchSwitches
#define DMMSWM MSBDMSW_DMMSWM
#define DMMSWMWCloseQuitAway MSBDMSW_DMMSWMWCloseQuitAway
#define DMMSWMulti MSBDMSW_DMMSWMulti
#define DMMSWNewStage MSBDMSW_DMMSWNewStage
#define DMMSWOSOK MSBDMSW_DMMSWOSOK
#define DMMSWOpen MSBDMSW_DMMSWOpen
#define DMMSWOpenOn MSBDMSW_DMMSWOpenOn
#define DMMSWOurWallChanged MSBDMSW_DMMSWOurWallChanged
#define DMMSWPurgeOpenTiles MSBDMSW_DMMSWPurgeOpenTiles
#define DMMSWQuietTransition MSBDMSW_DMMSWQuietTransition
#define DMMSWRecordsBeforeRestore MSBDMSW_DMMSWRecordsBeforeRestore
#define DMMSWSMAimPlace MSBDMSW_DMMSWSMAimPlace
#define DMMSWSMAlive MSBDMSW_DMMSWSMAlive
#define DMMSWSMApply MSBDMSW_DMMSWSMApply
#define DMMSWSMAskedBringHere MSBDMSW_DMMSWSMAskedBringHere
#define DMMSWSMAskedDeskWindows MSBDMSW_DMMSWSMAskedDeskWindows
#define DMMSWSMAskedFull MSBDMSW_DMMSWSMAskedFull
#define DMMSWSMAskedJoined MSBDMSW_DMMSWSMAskedJoined
#define DMMSWSMAskedLeaveOn MSBDMSW_DMMSWSMAskedLeaveOn
#define DMMSWSMAskedOnEmpty MSBDMSW_DMMSWSMAskedOnEmpty
#define DMMSWSMCanTake MSBDMSW_DMMSWSMCanTake
#define DMMSWSMCardPicture MSBDMSW_DMMSWSMCardPicture
#define DMMSWSMCollect MSBDMSW_DMMSWSMCollect
#define DMMSWSMComposedDesktop MSBDMSW_DMMSWSMComposedDesktop
#define DMMSWSMDeskFull MSBDMSW_DMMSWSMDeskFull
#define DMMSWSMDeskPicture MSBDMSW_DMMSWSMDeskPicture
#define DMMSWSMDeskWindows MSBDMSW_DMMSWSMDeskWindows
#define DMMSWSMDiagLine MSBDMSW_DMMSWSMDiagLine
#define DMMSWSMDropRefused MSBDMSW_DMMSWSMDropRefused
#define DMMSWSMElsewhere MSBDMSW_DMMSWSMElsewhere
#define DMMSWSMElsewhereFor MSBDMSW_DMMSWSMElsewhereFor
#define DMMSWSMJoin MSBDMSW_DMMSWSMJoin
#define DMMSWSMJoinOn MSBDMSW_DMMSWSMJoinOn
#define DMMSWSMLeftOut MSBDMSW_DMMSWSMLeftOut
#define DMMSWSMMerged MSBDMSW_DMMSWSMMerged
#define DMMSWSMMoveFinish MSBDMSW_DMMSWSMMoveFinish
#define DMMSWSMMoveRecord MSBDMSW_DMMSWSMMoveRecord
#define DMMSWSMRecordFirst MSBDMSW_DMMSWSMRecordFirst
#define DMMSWSMRecordOf MSBDMSW_DMMSWSMRecordOf
#define DMMSWSMRedirect MSBDMSW_DMMSWSMRedirect
#define DMMSWSMRequestEmpty MSBDMSW_DMMSWSMRequestEmpty
#define DMMSWSMShowDesk MSBDMSW_DMMSWSMShowDesk
#define DMMSWSMShownOn MSBDMSW_DMMSWSMShownOn
#define DMMSWSMStagesNow MSBDMSW_DMMSWSMStagesNow
#define DMMSWSMStateStage MSBDMSW_DMMSWSMStateStage
#define DMMSWSMSwitchRun MSBDMSW_DMMSWSMSwitchRun
#define DMMSWSMTVDesktops MSBDMSW_DMMSWSMTVDesktops
#define DMMSWSMTaken MSBDMSW_DMMSWSMTaken
#define DMMSWSMTakenLift MSBDMSW_DMMSWSMTakenLift
#if DEBUG
#define DMMSWSMTrigger MSBDMSW_DMMSWSMTrigger
#endif
#define DMMSWScreen MSBDMSW_DMMSWScreen
#define DMMSWScreenOff MSBDMSW_DMMSWScreenOff
#define DMMSWShowAppSwitcher MSBDMSW_DMMSWShowAppSwitcher
#define DMMSWShowAppSwitcherOn MSBDMSW_DMMSWShowAppSwitcherOn
#define DMMSWStockOnce MSBDMSW_DMMSWStockOnce
#define DMMSWSwitchTo MSBDMSW_DMMSWSwitchTo
#define DMMSWTick MSBDMSW_DMMSWTick
#if DEBUG
#define DMMSWTrigger MSBDMSW_DMMSWTrigger
#endif
#define DMMSWWindowElsewhere MSBDMSW_DMMSWWindowElsewhere
#define DMRStripBurstBeginForViews MSBDMSW_DMRStripBurstBeginForViews
#define DMRStripBurstEnd MSBDMSW_DMRStripBurstEnd
#define DMRStripFlightDelay MSBDMSW_DMRStripFlightDelay
#define DMRStripFlightRect MSBDMSW_DMRStripFlightRect
#define DMRStripForgetQuitApp MSBDMSW_DMRStripForgetQuitApp
#define DMRStripHomeAreaBeside MSBDMSW_DMRStripHomeAreaBeside
#define DMRStripHomeBandOn MSBDMSW_DMRStripHomeBandOn
#define DMRStripKeys MSBDMSW_DMRStripKeys
#define DMRStripLanded MSBDMSW_DMRStripLanded
#define DMRStripMenuOffered MSBDMSW_DMRStripMenuOffered
#define DMRStripMenuReveal MSBDMSW_DMRStripMenuReveal
#define DMRStripMoveOffered MSBDMSW_DMRStripMoveOffered
#define DMRStripNativeFlight MSBDMSW_DMRStripNativeFlight
#define DMRStripNativeLanded MSBDMSW_DMRStripNativeLanded
#define DMRStripOn MSBDMSW_DMRStripOn
#define DMRStripRestoreEntry MSBDMSW_DMRStripRestoreEntry
#define DMRStripSavedEntry MSBDMSW_DMRStripSavedEntry
#define DMRStripSwitchedOff MSBDMSW_DMRStripSwitchedOff
#define DMRStripTick MSBDMSW_DMRStripTick
#define DMRStripTickNeeded MSBDMSW_DMRStripTickNeeded
#define DMRStripWillMinimize MSBDMSW_DMRStripWillMinimize
#define DMRStripWindowDrag MSBDMSW_DMRStripWindowDrag
#define DMRStripSide MSBDMSW_DMRStripSide
#define DMRStripPlaceNow MSBDMSW_DMRStripPlaceNow
#define DMWinCardBusy MSBDMSW_DMWinCardBusy
#if DEBUG
#define DMRStripTrigger MSBDMSW_DMRStripTrigger
#define DMWinCardTrigger MSBDMSW_DMWinCardTrigger
#endif
#define DMWinCardsSwitcherComing MSBDMSW_DMWinCardsSwitcherComing
#define DMWinCardsTick MSBDMSW_DMWinCardsTick
#define gMSWAwayNatives (*MSBDMSW_gMSWAwayNatives_ref())
#define gMSWDiagButton (*MSBDMSW_gMSWDiagButton_ref())
#define gMSWFullScreen (*MSBDMSW_gMSWFullScreen_ref())
#define gMSWGoToAppDesk (*MSBDMSW_gMSWGoToAppDesk_ref())
#define gMSWOn (*MSBDMSW_gMSWOn_ref())
#define gMSWOpen (*MSBDMSW_gMSWOpen_ref())
#define gMSWSMEmptyTaken (*MSBDMSW_gMSWSMEmptyTaken_ref())
#define gMSWSwipeQuit (*MSBDMSW_gMSWSwipeQuit_ref())
#define gMSWSwitching (*MSBDMSW_gMSWSwitching_ref())
#define gMSWTrackEnding (*MSBDMSW_gMSWTrackEnding_ref())
#define gMSWWinDesk (*MSBDMSW_gMSWWinDesk_ref())
#define gRStripPref (*MSBDMSW_gRStripPref_ref())
#define kMSWNativeDeskKey (*MSBDMSW_kMSWNativeDeskKey_ref())
#endif
