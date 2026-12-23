// MSBDWindowCoreInternal.h -- what the window core module's own files share (MSBDWindowCore.x split into unit files after 1.8.9.8, moves only).
// Imported by MSBDWindowCore.x and its unit files only, after the same prelude: types, macros and Objective-C interfaces two files use,
// literal constants (each file folds them, as before), and the hidden (MSBD_WINDOW_CORE_SHARED) functions and variables one file defines for another.
#pragma once
#ifndef MSBD_WINDOW_CORE_TU
#error "MSBDWindowCoreInternal.h is the window core module's own (MSBDWindowCore.x and its unit files)"
#endif
// MSBD_WINDOW_CORE_SHARED: what was `static` in MSBDWindowCore.x and is now used by two of the module's files -- one definition, hidden
// (MSBD_INTERNAL: not exported, nm -gU as before). tools/m07view.py reads it back as `static` for the source checks.
#define MSBD_WINDOW_CORE_SHARED MSBD_INTERNAL
// ---- moved here from MSBDWindowCore.x unchanged: types, macros, interfaces and literal constants two files use ----
@interface DMBlockLink : NSObject   // a CADisplayLink that calls a block on every display frame until it returns NO (debug triggers)
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
@end
// ---- functions and variables one file defines for another (MSBD_WINDOW_CORE_SHARED) ----
MSBD_WINDOW_CORE_SHARED void DMForceQuitBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED void DMForceQuit(SBApplication *app);
MSBD_WINDOW_CORE_SHARED SBApplication *DMFrontApp(void);
MSBD_WINDOW_CORE_SHARED void DMOwnHome(void (^home)(void));
MSBD_WINDOW_CORE_SHARED void DMMinimize(void);
extern MSBD_WINDOW_CORE_SHARED int gAerialFlavor;
MSBD_WINDOW_CORE_SHARED SEL DMAerialSel(NSString *name);
MSBD_WINDOW_CORE_SHARED double DMProcessAge(void);
MSBD_WINDOW_CORE_SHARED BOOL DMNewOS(void);
MSBD_WINDOW_CORE_SHARED DMEngine DMActiveEngine(void);
MSBD_WINDOW_CORE_SHARED void DMSetFitEnabled(BOOL on);
MSBD_WINDOW_CORE_SHARED BOOL DMFitEnabled(void);
MSBD_WINDOW_CORE_SHARED BOOL DMWindowedLaunchOn(void);
MSBD_WINDOW_CORE_SHARED void DMSetWindowedLaunch(BOOL on);
MSBD_WINDOW_CORE_SHARED void DMLaunchAsWindow(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED BOOL DMSwitcherVisible(void);
MSBD_WINDOW_CORE_SHARED UIView *DMTopWindow(void);
MSBD_WINDOW_CORE_SHARED SBApplication *DMAppForBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED int DMAppPid(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED BOOL DMWindowsOwnStatusBar(void);
extern MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, DMWeakScene *> *gSceneByID;
extern MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSNumber *> *gSceneUpdateTime;
MSBD_WINDOW_CORE_SHARED BOOL DMSceneAlive(id scene);
MSBD_WINDOW_CORE_SHARED BOOL DMStageIsLiveWindow(UIView *stage);
MSBD_WINDOW_CORE_SHARED BOOL DMSceneIsStageScene(id scene, NSString *bundle);
MSBD_WINDOW_CORE_SHARED NSString *DMShortSceneID(id scene);
MSBD_WINDOW_CORE_SHARED void DMKeptForegroundStyle(id copy, id scene, NSString *app);
MSBD_WINDOW_CORE_SHARED id DMSceneForBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED id DMFrontBoardSceneForBundle(NSString *bundleID);
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
extern MSBD_WINDOW_CORE_SHARED NSString *gFullFrameGuardBundle;
extern MSBD_WINDOW_CORE_SHARED CFTimeInterval gFullFrameGuardUntil;
extern MSBD_WINDOW_CORE_SHARED NSString *gGoingFullBundle;
extern MSBD_WINDOW_CORE_SHARED CFTimeInterval gGoingFullUntil;
MSBD_WINDOW_CORE_SHARED double DMAerialCloseForQuit(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED BOOL DMScreenOnAndUnlocked(void);
MSBD_WINDOW_CORE_SHARED BOOL DMSettingsForeground(id settings);
MSBD_WINDOW_CORE_SHARED BOOL DMKeepFgShouldYield(id scene, NSString *sid, NSString *bundle);
MSBD_WINDOW_CORE_SHARED id DMKeepWindowedSettings(id scene, id settings, id context, NSString *path);
MSBD_WINDOW_CORE_SHARED id DMPortraitWindowSettings(id scene, id settings);
extern MSBD_WINDOW_CORE_SHARED int gSceneStackLogs;
MSBD_WINDOW_CORE_SHARED id DMSaneSceneSettings(id scene, id settings);
MSBD_WINDOW_CORE_SHARED id DMZetsuFlexSettings(id scene, id settings);
MSBD_WINDOW_CORE_SHARED id DMZetsuHoldBackWhileLocked(id scene, id settings, id context);
MSBD_WINDOW_CORE_SHARED id DMHoldBackUnwantedForeground(id scene, id settings, id context);
extern MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *gVetoFrameHolds;
MSBD_WINDOW_CORE_SHARED id DMWindowSettingsForApp(id scene, id settings);
MSBD_WINDOW_CORE_SHARED id DMWindowSettingsInScreenTerms(id scene, id settings);
MSBD_WINDOW_CORE_SHARED void DMVetoFrameHoldStart(id scene, NSString *sid, NSString *bundle, id current, id incoming);
MSBD_WINDOW_CORE_SHARED id DMVetoFrameHoldApply(id scene, id settings, NSString *sid);
MSBD_WINDOW_CORE_SHARED BOOL DMStormBrakeDrops(id scene, id settings, id context);
#if DEBUG
MSBD_WINDOW_CORE_SHARED void DMWatchSceneStorm(NSString *sid);
#endif
MSBD_WINDOW_CORE_SHARED BOOL DMSceneHookStandsAside(void);
MSBD_WINDOW_CORE_SHARED id DMKeepGoingFullForeground(id scene, id settings, id context);
MSBD_WINDOW_CORE_SHARED void DMGoingWindowStart(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED id DMKeepGoingWindowForeground(id scene, id settings, id context);
MSBD_WINDOW_CORE_SHARED void DMPassWindowFrameToShownScene(id scene, id settings);
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneFrame(id scene, CGRect frame);
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneForeground(id scene);
MSBD_WINDOW_CORE_SHARED BOOL DMSetAppForeground(NSString *bundleID, id scene, BOOL fg);
MSBD_WINDOW_CORE_SHARED BOOL DMMSWBundleAway(NSString *b);
MSBD_WINDOW_CORE_SHARED void DMSnapBegin(void);
MSBD_WINDOW_CORE_SHARED void DMSnapEnd(void);
MSBD_WINDOW_CORE_SHARED NSArray<UIWindow *> *DMAllWindows(void);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStages(void);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStagesAll(void);
MSBD_WINDOW_CORE_SHARED BOOL DMWindowWorkNeeded(void);
MSBD_WINDOW_CORE_SHARED id DMStageValue(UIView *stage, NSArray<NSString *> *keys);
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage);
MSBD_WINDOW_CORE_SHARED BOOL DMStageMinimized(UIView *stage);
MSBD_WINDOW_CORE_SHARED UIView *DMTopStageOn(UIScreen *screen);
MSBD_WINDOW_CORE_SHARED UIView *DMTopStage(void);
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID);
extern MSBD_WINDOW_CORE_SHARED BOOL gMoveKeepsOrder;
MSBD_WINDOW_CORE_SHARED void DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
MSBD_WINDOW_CORE_SHARED BOOL DMSnapOff(void);
MSBD_WINDOW_CORE_SHARED UIScreen *DMSnapScreenOf(UIView *v);
MSBD_WINDOW_CORE_SHARED CGRect DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
MSBD_WINDOW_CORE_SHARED BOOL DMBehindDockHas(NSString *bundle);
MSBD_WINDOW_CORE_SHARED void DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why);
MSBD_WINDOW_CORE_SHARED void DMBehindDockMoveEnded(UIView *st);
MSBD_WINDOW_CORE_SHARED void DMBehindDockPlacedByUs(UIView *v, NSString *why);
MSBD_WINDOW_CORE_SHARED void DMSnapMoveEndedV(UIView *st, CGPoint v);
MSBD_WINDOW_CORE_SHARED int DMDockSideNow(CGSize screen);
MSBD_WINDOW_CORE_SHARED int DMDockRoomNow(void);
MSBD_WINDOW_CORE_SHARED int DMDockRoomSaved(void);
MSBD_WINDOW_CORE_SHARED BOOL DMDockRoomChangedSinceSave(void);
MSBD_WINDOW_CORE_SHARED NSString *DMSMNewestKeyIn(id stage);
extern MSBD_WINDOW_CORE_SHARED double gDMDockSideStripHeld;
extern MSBD_WINDOW_CORE_SHARED MSBDDockStripState gDMDockStrip;
extern MSBD_WINDOW_CORE_SHARED double gDMDockSideStripUsed;
MSBD_WINDOW_CORE_SHARED CGRect DMUsableArea(void);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrame(NSString *name);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameWindow(NSString *name);
MSBD_WINDOW_CORE_SHARED CGFloat DMCenterTopFor(CGSize screen);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED BOOL DMAppSizesSkipped(void);
extern MSBD_WINDOW_CORE_SHARED BOOL gKeepCoveredInFront;
extern MSBD_WINDOW_CORE_SHARED int gTitleDoubleTap;
MSBD_WINDOW_CORE_SHARED CGRect DMNewWindowFrame(void);
extern MSBD_WINDOW_CORE_SHARED NSMutableArray<NSString *> *gFitGroup;
extern MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSString *> *gFitSlots;
MSBD_WINDOW_CORE_SHARED void DMFitGroupForget(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED NSString *DMSMWindowKeyOf(NSString *key);
MSBD_WINDOW_CORE_SHARED void DMSMFitLetGo(NSString *key);
MSBD_WINDOW_CORE_SHARED NSString *DMSlotNameForFrame(CGRect f);
MSBD_WINDOW_CORE_SHARED NSString *DMMirrorSlot(NSString *slot, BOOL horizontal);
extern MSBD_WINDOW_CORE_SHARED char kStageTurnPlacedKey;
MSBD_WINDOW_CORE_SHARED void DMWindowLayout(NSString *name);
MSBD_WINDOW_CORE_SHARED void DMSendToWindow(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED void DMOpenFullScreen(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED NSString *DMActiveBundleForLights(void);
extern MSBD_WINDOW_CORE_SHARED const void *kMWDotKey;
extern MSBD_WINDOW_CORE_SHARED const void *kMWRedKey;
extern MSBD_WINDOW_CORE_SHARED CFTimeInterval gLockingUntil;
MSBD_WINDOW_CORE_SHARED void DMDockSideThicknessChanged(double was, double now, int side);
MSBD_WINDOW_CORE_SHARED void DMRememberStageFrame(UIView *stage);
MSBD_WINDOW_CORE_SHARED void DMLayoutNoteHold(CFTimeInterval seconds);
MSBD_WINDOW_CORE_SHARED BOOL DMHardwareKeyboardAttached(void);
MSBD_WINDOW_CORE_SHARED id DMKeyboardHostOwningScene(UIView *host);
MSBD_WINDOW_CORE_SHARED void DMKeyboardFocusBehindWindows(void);
MSBD_WINDOW_CORE_SHARED BOOL DMHasWindowFor(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED BOOL DMSpotlightShown(void);
MSBD_WINDOW_CORE_SHARED BOOL DMLaunchWaitsForBack(BOOL heldLaunch);
MSBD_WINDOW_CORE_SHARED void DMHoldUntilBack(dispatch_block_t go);
MSBD_WINDOW_CORE_SHARED id DMMainSwitcherContent(void);
MSBD_WINDOW_CORE_SHARED BOOL DMMainSwitcherVisible(void);
MSBD_WINDOW_CORE_SHARED void DMCleanStaleSwitcherCards(id sw, NSString *reason);
MSBD_WINDOW_CORE_SHARED BOOL DMSwapAvailable(BOOL horizontal);
MSBD_WINDOW_CORE_SHARED void DMSwapWindows(BOOL horizontal);
MSBD_WINDOW_CORE_SHARED NSString *DMCurrentLayoutName(void);
MSBD_WINDOW_CORE_SHARED BOOL DMHalfQuarterAvailable(void);
MSBD_WINDOW_CORE_SHARED void DMSwapHalfWithQuarter(void);
MSBD_WINDOW_CORE_SHARED NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen);
MSBD_WINDOW_CORE_SHARED DMRow *DMMinimizeAllRowFor(UIView *barItem);
MSBD_WINDOW_CORE_SHARED __attribute__((noinline)) BOOL DMPinKeepsAtHome(id win);
MSBD_WINDOW_CORE_SHARED __attribute__((noinline)) void DMWindowPinOnBundleClosed(NSString *bundle);
MSBD_WINDOW_CORE_SHARED void DMKeepCoveredByHand(UIView *v);
MSBD_WINDOW_CORE_SHARED CGFloat DMOnScreenKeyboardHeight(void);
MSBD_WINDOW_CORE_SHARED void DMCornerGrabSync(void);
