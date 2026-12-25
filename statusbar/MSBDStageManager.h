// MSBDStageManager.h -- Internal module interface for Wave 2 M08 (MSBDStageManager.x).
// Covers the Stage Manager windowing engine, checked API layer, desktop/home/card/resize rules, and title-bar chrome.
#pragma once

#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif

#import "MSBDCoreInternal.h"
#include "MSBDPublishedExports.h"

@class SBAppSwitcherPageView;

typedef void (*MSBDStageModelChangedFn)(void);
typedef BOOL (*MSBDStageShowHandlesCardFn)(UIView *);

#ifndef MSBD_DMENGINE_DECLARED
#define MSBD_DMENGINE_DECLARED 1
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
#endif

#ifndef MSBD_DMSMATTRIBUTEDSIZE_DECLARED
#define MSBD_DMSMATTRIBUTEDSIZE_DECLARED 1
typedef struct { CGSize normalizedSize; CGRect referenceBounds; long long type; } DMSMAttributedSize;
#endif

#ifndef MSBD_KSMBARH_DECLARED
#define MSBD_KSMBARH_DECLARED 1
static const CGFloat kSMBarH = 24.0;
static const CGFloat kSMCornerR = 10.0;
#endif

#ifndef MSBD_STAGE_MODULE_TU
@interface SBAppSwitcherPageView : UIView
- (void)setMaskedCorners:(unsigned long long)m;
- (unsigned long long)maskedCorners;
@end
@interface DMSMTitleBar : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, weak) UIView *card;
@end
#endif

// ---- Named %group initializer for M08's former ungrouped hook (FBApplicationProcess, called from StatusBar.x %ctor mainhooks) ----
MSBD_INTERNAL void MSBDStageManagerMainHooksInit(void);

// ---- Module -> Core entry points (MSBDStage_*) ----
MSBD_INTERNAL void MSBDStage_DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged);
MSBD_INTERNAL void MSBDStage_DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated);
MSBD_INTERNAL CGFloat MSBDStage_DMAutoHideSMSlideDrawn(UIView *bar);
MSBD_INTERNAL BOOL MSBDStage_DMAutoHideSMPressHolds(void);
MSBD_INTERNAL BOOL MSBDStage_DMCallCompletion(id block);
MSBD_INTERNAL BOOL MSBDStage_DMAnswerOpenOnceRunning(id block, NSString *bundleID);
MSBD_INTERNAL void MSBDStage_DMCheckAerialNote(void);
MSBD_INTERNAL void MSBDStage_DMCheckSMEngineNotice(void);
MSBD_INTERNAL void MSBDStage_DMCheckStageManagerNote(void);
MSBD_INTERNAL NSString * MSBDStage_DMFinderICleanAfterBlocker(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMNewWindowsFillFor(id identity);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMPlainEngineLoaded(void);
MSBD_INTERNAL void MSBDStage_DMSM17DiagSoon(void);
MSBD_INTERNAL void MSBDStage_DMSMAPIFail(NSString *what, NSString *why);
MSBD_INTERNAL BOOL MSBDStage_DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block);
MSBD_INTERNAL void MSBDStage_DMSMAppSizeForgetPlace(NSString *bundle);
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout);
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDStage_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrCenter(id attrs, CGPoint *out);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrSystemManaged(id attrs, BOOL *out);
#endif
MSBD_INTERNAL long long MSBDStage_DMSMAttrTimeOr(id attrs, long long dflt);
MSBD_INTERNAL id MSBDStage_DMSMAttrWithLastInteractionTime(id attrs, long long t);
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL CGRect MSBDStage_DMSMWindowFrameOfAttrs(id attrs, CGSize scr);
MSBD_INTERNAL void MSBDStage_DMSMBarsForEnvironment(long long mode);
MSBD_INTERNAL void MSBDStage_DMSMBarsSettleSoon(NSString *why);
MSBD_INTERNAL void MSBDStage_DMSMBringToFront(NSString *key);
MSBD_INTERNAL NSString * MSBDStage_DMSMCardBundle(UIView *card);
MSBD_INTERNAL UIView * MSBDStage_DMSMCardFor(NSString *key);
MSBD_INTERNAL BOOL MSBDStage_DMSMCardGoesHome(UIView *card);
MSBD_INTERNAL BOOL MSBDStage_DMSMCardHasBar(UIView *card);
MSBD_INTERNAL BOOL MSBDStage_DMSMCardInSwitcher(UIView *card);
MSBD_INTERNAL BOOL MSBDStage_DMSMCardIsFullSize(UIView *card);
MSBD_INTERNAL NSString * MSBDStage_DMSMCardKey(UIView *card);
MSBD_INTERNAL UIView * MSBDStage_DMSMCardOfView(UIView *v);
MSBD_INTERNAL void MSBDStage_DMSMCardsSwitcherEnv(long long mode);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMCardsTrigger(NSString *cmd);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMCfgBounds(id cfg, CGRect *out);
#endif
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMCheckAPIFull(NSString *simulate, NSUInteger *checked, NSArray<NSString *> **optional, NSArray<NSString *> **featuresOff, BOOL *rowPassed, NSDictionary<NSString *, NSString *> **variants, double *sizedThreshold);
#endif
MSBD_INTERNAL void MSBDStage_DMSMCheckReadOnly(void);
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMChrome(UIView *card);
#endif
MSBD_INTERNAL void MSBDStage_DMSMChromeOnTop(UIView *card, UIView *bar);
MSBD_INTERNAL id MSBDStage_DMSMCoordinator(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMCtxCanWrite(id ctx);
MSBD_INTERNAL void MSBDStage_DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan);
MSBD_INTERNAL void MSBDStage_DMSMCtxMarkOurs(id ctx);
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDebugBars(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDebugPtrState(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDeskDebugFloor(void);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMDeskIsFaded(void);
MSBD_INTERNAL void MSBDStage_DMSMDeskOutsideTouch(void);
MSBD_INTERNAL void MSBDStage_DMSMDeskSyncFade(void);
MSBD_INTERNAL void MSBDStage_DMSMDismissOtherFullScreen(id stage, NSString *keep);
MSBD_INTERNAL UIView * MSBDStage_DMSMDockIconViewFor(NSString *bundle);
MSBD_INTERNAL BOOL MSBDStage_DMSMDockOwnsKeyboard(void);
MSBD_INTERNAL UIView * MSBDStage_DMSMDockViewForTarget(void);
MSBD_INTERNAL id MSBDStage_DMSMEmptyEntity(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMEngine(void);
MSBD_INTERNAL void MSBDStage_DMSMEngineInit(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMEnginePicked(void);
MSBD_INTERNAL id MSBDStage_DMSMEntityForStageItem(id stage, id item);
MSBD_INTERNAL NSString * MSBDStage_DMSMEntityKey(id entity);
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMEntityUid(id e);
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMExpect(const char *ret, ...);
MSBD_INTERNAL long long MSBDStage_DMSMFirstFreeRole(NSSet<NSNumber *> *used);
MSBD_INTERNAL NSSet<NSString *> * MSBDStage_DMSMFitClosedKeys(id<NSFastEnumeration> keys, NSSet<NSString *> *present, NSSet<NSString *> *pending);
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMFitDebugState(void);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMPreZoomHas(NSString *key);
MSBD_INTERNAL void MSBDStage_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places);
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMFitMinimizedIn(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots);
#if DEBUG
MSBD_INTERNAL CGSize MSBDStage_DMSMFitSizeInPoints(CGSize normalized, CGRect reference, long long type, CGSize screen);
#endif
MSBD_INTERNAL void MSBDStage_DMSMFitTick(BOOL force);
MSBD_INTERNAL double MSBDStage_DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed);
MSBD_INTERNAL BOOL MSBDStage_DMSMFree(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMFrontIsFullScreen(void);
MSBD_INTERNAL id MSBDStage_DMSMFrontStage(void);
MSBD_INTERNAL id MSBDStage_DMSMFrontStageOnDisplay(id identity);
MSBD_INTERNAL void MSBDStage_DMSMFullScreenActiveEnd(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenBundle(void);
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenKey(void);
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMFullScreenKeyIn(id stage);
MSBD_INTERNAL BOOL MSBDStage_DMSMGestureLive(void);
MSBD_INTERNAL void MSBDStage_DMSMGoHomeForReal(NSString *why);
MSBD_INTERNAL void MSBDStage_DMSMGrabberAlphaOurs(UIView *g, CGFloat a);
MSBD_INTERNAL id MSBDStage_DMSMHomeCurrentState(void);
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMHomeDebug(void);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMHomeStateOf(id state, long long *env, id *stage);
MSBD_INTERNAL id MSBDStage_DMSMHomeSwitcherController(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMHomeUILocked(void);
MSBD_INTERNAL void MSBDStage_DMSMHookBottomInsets17(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMHookNotForThisOS(const char *cls, const char *sel);
#if DEBUG
MSBD_INTERNAL NSArray<NSValue *> * MSBDStage_DMSMHookedIMPs(void);
#endif
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate);
#endif
MSBD_INTERNAL id MSBDStage_DMSMIPadStageShown(void);
MSBD_INTERNAL id MSBDStage_DMSMIdentityOfScreen(UIScreen *sc);
MSBD_INTERNAL BOOL MSBDStage_DMSMInFullScreenCard(UIView *v);
MSBD_INTERNAL BOOL MSBDStage_DMSMIsEntity(id e);
MSBD_INTERNAL BOOL MSBDStage_DMSMIsMainIdentity(id identity);
MSBD_INTERNAL BOOL MSBDStage_DMSMIsMinimized(NSString *key);
MSBD_INTERNAL BOOL MSBDStage_DMSMIsStage(id s);
MSBD_INTERNAL NSString * MSBDStage_DMSMItemBundle(id item);
MSBD_INTERNAL id MSBDStage_DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_INTERNAL BOOL MSBDStage_DMSMItemInFront(NSDictionary *map, id item, long long *newest);
MSBD_INTERNAL NSString * MSBDStage_DMSMItemKey(id item);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMItemPosition(id item, CGPoint *out);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMItemSize(id item, CGSize *out);
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMItemUid(id item);
MSBD_INTERNAL id MSBDStage_DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage);
MSBD_INTERNAL id MSBDStage_DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity);
MSBD_INTERNAL CGRect MSBDStage_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL int MSBDStage_DMSMLayoutGen(void);
#if DEBUG
MSBD_INTERNAL int MSBDStage_DMSMLayoutGenFor(NSString *simulate);
#endif
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMLayoutName(int gen);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMLimitDebug(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMLogCorners(void);
#endif
MSBD_INTERNAL void MSBDStage_DMSMMainBarChanged(UIView *fg);
MSBD_INTERNAL UIView * MSBDStage_DMSMMainBarOn(UIScreen *scr, UIView *strip);
MSBD_INTERNAL CGFloat MSBDStage_DMSMMinWindowWidth(CGSize screen);
MSBD_INTERNAL void MSBDStage_DMSMMinimizeUnpinnedForHome(NSString *why);
MSBD_INTERNAL void MSBDStage_DMSMMinimizedLook(void);
MSBD_INTERNAL void MSBDStage_DMSMSeenLook(BOOL now);
MSBD_INTERNAL void MSBDStage_DMSMClosedLook(NSString *app);
MSBD_INTERNAL void MSBDStage_DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why);
MSBD_INTERNAL NSMutableSet<NSString *> * MSBDStage_DMSMMinimizedSet(void);
MSBD_INTERNAL id MSBDStage_DMSMNewEntity(NSString *bundle, id identity);
MSBD_INTERNAL NSSet<NSNumber *> * MSBDStage_DMSMNewWindowRoles(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMNormEncoding(const char *e);
MSBD_INTERNAL void MSBDStage_DMSMNoteRemoving(NSString *key, id stage);
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> * MSBDStage_DMSMOpenWindowFrames(void);
#if DEBUG
MSBD_INTERNAL CGRect MSBDStage_DMSMOpeningFrameIn(NSString *bundle, CGRect u, CGSize scr, id identity, BOOL *atFill);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMOpensAtOwnSize(NSString *key);
#endif
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMOtherWays(NSDictionary<NSString *, NSString *> *variants);
#endif
MSBD_INTERNAL SBAppSwitcherPageView * MSBDStage_DMSMPageViewOf(UIView *card);
MSBD_INTERNAL BOOL MSBDStage_DMSMPerWindow(void);
MSBD_INTERNAL void MSBDStage_DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show);
MSBD_INTERNAL NSArray<NSArray *> * MSBDStage_DMSMPlanFitted(id identity, NSArray<NSArray *> *plan);
MSBD_INTERNAL BOOL MSBDStage_DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why);
MSBD_INTERNAL long MSBDStage_DMSMPolicyOf(id attrs);
#if DEBUG
MSBD_INTERNAL long long MSBDStage_DMSMPolicyOr(id attrs, long long dflt);
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * MSBDStage_DMSMPreZoomPlaces(void);
#endif
MSBD_INTERNAL NSArray * MSBDStage_DMSMRecentStages(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMRedLight(NSString *key);
MSBD_INTERNAL const long long * MSBDStage_DMSMRepairRoleList(size_t *n);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestOnWhole(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity);
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates);
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestWindow(NSString *key, id attrs, long policy);
MSBD_INTERNAL long long MSBDStage_DMSMRoleOr(id stage, id item, long long dflt);
MSBD_INTERNAL BOOL MSBDStage_DMSMScreenInSwitcher(UIScreen *screen);
MSBD_INTERNAL BOOL MSBDStage_DMSMSetFullScreenInStage(NSString *key, BOOL front);
MSBD_INTERNAL void MSBDStage_DMSMSetMinimized(NSString *key, BOOL on);
MSBD_INTERNAL BOOL MSBDStage_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size);
MSBD_INTERNAL void MSBDStage_DMSMShownByGesture(NSSet<NSString *> *keys);
MSBD_INTERNAL id MSBDStage_DMSMShownMainStage(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_INTERNAL NSString * MSBDStage_DMSMSigObj(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMSigObjObj(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMSigOfMethod(Method m);
MSBD_INTERNAL NSString * MSBDStage_DMSMSigRequestOnDisplay(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMSigTime(void);
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMSigVoidLong(void);
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMSigVoidObj(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMSlotNameForFrameIn(CGRect f, id stage);
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at);
#endif
#if DEBUG
MSBD_INTERNAL NSArray * MSBDStage_DMSMSpaceItems(id space);
#endif
MSBD_INTERNAL void MSBDStage_DMSMSpreadFit(int tries);
MSBD_INTERNAL id MSBDStage_DMSMStageDisplayIdentity(id stage);
MSBD_INTERNAL NSDictionary * MSBDStage_DMSMStageItemsMap(id stage);
MSBD_INTERNAL BOOL MSBDStage_DMSMStageManagerOnNow(void);
MSBD_INTERNAL id MSBDStage_DMSMStageOf(NSString *key);
MSBD_INTERNAL BOOL MSBDStage_DMSMStageRoleOfItem(id stage, id item, long long *out);
MSBD_INTERNAL BOOL MSBDStage_DMSMStageShownOnDisplay(id al, id identity);
MSBD_INTERNAL BOOL MSBDStage_DMSMStandInRun(void);
MSBD_INTERNAL NSString * MSBDStage_DMSMStatePath(void);
MSBD_INTERNAL void MSBDStage_DMSMStateWrite(void);
MSBD_INTERNAL void MSBDStage_DMSMStripClearSlowEnd(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMStripHidden(UIView *strip);
MSBD_INTERNAL BOOL MSBDStage_DMSMStripHoldsBack(NSString *what, dispatch_block_t act);
MSBD_INTERNAL BOOL MSBDStage_DMSMStripIsMenuBar(UIView *strip);
MSBD_INTERNAL BOOL MSBDStage_DMSMStripPresentationEnd(NSString *why);
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMStripStateText(void);
#endif
MSBD_INTERNAL void MSBDStage_DMSMSwipeHookInstall(void);
MSBD_INTERNAL void MSBDStage_DMSMSyncKeyboardDockLevel(void);
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMTestBarRefreshSoon(const char *flag, NSString *moment);
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit);
MSBD_INTERNAL BOOL MSBDStage_DMSMTitleBarDragTouch(id manager, UIGestureRecognizer *g, UITouch *t);
MSBD_INTERNAL BOOL MSBDStage_DMSMToggleZoom(NSString *key);
MSBD_INTERNAL BOOL MSBDStage_DMSMTurnSettling(void);
MSBD_INTERNAL CGRect MSBDStage_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_INTERNAL CGRect MSBDStage_DMSMUsableAreaForStage(id stage, CGSize *screenOut);
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowAction(NSString *key, NSString *name);
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowBundles(void);
MSBD_INTERNAL size_t MSBDStage_DMSMWindowCap(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowDragLeavesTouch(id manager, UIGestureRecognizer *g, UITouch *t);
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowKeys(void);
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMWindowKeysOn(UIScreen *screen);
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowsBehindFullScreen(void);
MSBD_INTERNAL void MSBDStage_DMSMWindowsForward(BOOL forward);
MSBD_INTERNAL id MSBDStage_DMSMWorkingStage(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMWorkspaceBusy(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity);
#if DM_LOCK_BYPASS
MSBD_INTERNAL void MSBDStage_DMSkipLockTick(int n);
#endif
MSBD_INTERNAL void MSBDStage_DMSnapForgetSMFront(void);
MSBD_INTERNAL id MSBDStage_DMSwitcherDefaults(void);
MSBD_INTERNAL BOOL MSBDStage_DMSwitcherEnvOfView(UIView *v, long long *env);
MSBD_INTERNAL id MSBDStage_DMSwitcherObjCall(id obj, NSString *name);
MSBD_INTERNAL void MSBDStage_DMSyncWindowFade(void);
MSBD_INTERNAL void MSBDStage_DMSyncWindowsForLibraryBody(void);
MSBD_INTERNAL void MSBDStage_DMToggleWindowsForward(void);
#if DEBUG
MSBD_INTERNAL int MSBDStage_DMWindowSizeChoiceFor(id identity);
#endif

// ---- Module -> Core shared state accessors ----
MSBD_INTERNAL MSBDStageModelChangedFn *MSBDStage_gDMSMModelChanged_ref(void);
MSBD_INTERNAL BOOL *MSBDStage_gMilkyWayHiddenForSwitcher_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMBars_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMCards_ref(void);
MSBD_INTERNAL BOOL *MSBDStage_gSMCheckDone_ref(void);
MSBD_INTERNAL BOOL *MSBDStage_gSMCheckOK_ref(void);
MSBD_INTERNAL NSString * __strong *MSBDStage_gSMFullActive_ref(void);
MSBD_INTERNAL BOOL *MSBDStage_gSMRestoreDone_ref(void);
MSBD_INTERNAL const CGFloat *MSBDStage_kSM17MinWindowHeight_ref(void);
MSBD_INTERNAL char *MSBDStage_kSMGrabberAppleAlphaKey_ref(void);
MSBD_INTERNAL char *MSBDStage_kSMGripLKey_ref(void);
MSBD_INTERNAL char *MSBDStage_kSMGripRKey_ref(void);
#if DEBUG
MSBD_INTERNAL NSMutableArray<NSArray *> * __strong *MSBDStage_gSMAfterGesture_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIWindow * __strong *MSBDStage_gSMConsentWindow_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStage_gSMEngineNoticeForce_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * __strong *MSBDStage_gSMFitSlotsBeforeFull_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStage_gSMFitWentFull_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStage_gSMGestureHooked_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMGestureTxs_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, id> * __strong *MSBDStage_gSMPreZoom_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * __strong *MSBDStage_gSMPreZoomPlaces_ref(void);
#endif

// ---- Core -> Module bridges (MSBDStageCore_*) ----
MSBD_INTERNAL DMEngine MSBDStageCore_DMActiveEngine(void);
MSBD_INTERNAL NSArray<UIView *> * MSBDStageCore_DMAerialStagesAll(void);
MSBD_INTERNAL NSArray<UIWindow *> * MSBDStageCore_DMAllWindows(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMAppNeedsFullScreen(NSString *bundleID);
MSBD_INTERNAL int MSBDStageCore_DMAppSizeOf(NSString *bundle);
MSBD_INTERNAL void MSBDStageCore_DMApplyControlCenterScale(void);
MSBD_INTERNAL void MSBDStageCore_DMApplyWindowLevel(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMAutoHideLayout(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMButtonPointerEffects(void);
MSBD_INTERNAL id MSBDStageCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL CGFloat MSBDStageCore_DMCenterTopFor(CGSize screen);
MSBD_INTERNAL void MSBDStageCore_DMCloseMenuIfOrientationStale(void);
MSBD_INTERNAL void MSBDStageCore_DMCloseOverlay(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMControlCenterActive(void);
MSBD_INTERNAL void MSBDStageCore_DMCoverSheetPutAway(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDStageCore_DMCoverSheetShown(void);
MSBD_INTERNAL NSArray<NSString *> * MSBDStageCore_DMDefaultSlotNames(NSUInteger n);
MSBD_INTERNAL BOOL MSBDStageCore_DMDesktopTypingNow(void);
MSBD_INTERNAL void MSBDStageCore_DMDismissLibraryForWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDStageCore_DMDismissSpotlightSoon(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHideAnyTakenOn(void);
MSBD_INTERNAL void MSBDStageCore_DMDockAutoHideSMPass(void);
MSBD_INTERNAL void MSBDStageCore_DMDockAutoHideSMTick(BOOL smOn);
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHides(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesForIdentity(id identity);
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesOn(UIScreen *s);
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesOnSize(CGSize size);
MSBD_INTERNAL void MSBDStageCore_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts);
MSBD_INTERNAL int MSBDStageCore_DMDockRoomNow(void);
MSBD_INTERNAL int MSBDStageCore_DMDockRoomSaved(void);
MSBD_INTERNAL CGRect MSBDStageCore_DMDockSideDesktopOf(CGSize shape, int side);
MSBD_INTERNAL int MSBDStageCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL CGRect MSBDStageCore_DMDockTargetFor(NSString *bundle, NSString **what);
MSBD_INTERNAL BOOL MSBDStageCore_DMFitEnabled(void);
MSBD_INTERNAL void MSBDStageCore_DMForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL SBApplication * MSBDStageCore_DMFrontApp(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMGARefuses(NSString *what);
MSBD_INTERNAL BOOL MSBDStageCore_DMHasHomeIcon(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDStageCore_DMHasWindowFor(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeAdaptMinimizes(int *pointer);
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFolderOpenNow(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFolderShowing(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFromKeys(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeIsOurs(void);
MSBD_INTERNAL NSString * MSBDStageCore_DMIconViewApp(id iconView);
MSBD_INTERNAL void MSBDStageCore_DMInitSwitcherLog(void);
MSBD_INTERNAL id MSBDStageCore_DMKBSceneForApp(NSString *app);
MSBD_INTERNAL BOOL MSBDStageCore_DMKBUserFocusRequest(id kfc, id scene, NSString *why);
MSBD_INTERNAL void MSBDStageCore_DMKeepKeyboardFocusOnWindowAfterTurn(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMRemoteKeyboardRects(CGRect *f, CGRect *g);
MSBD_INTERNAL void MSBDStageCore_DMKeyboardFocusBehindWindows(void);
MSBD_INTERNAL id MSBDStageCore_DMKeyboardFocusController(void);
MSBD_INTERNAL void MSBDStageCore_DMKeyboardFocusFollowsFrontWindow(void);
MSBD_INTERNAL CGRect MSBDStageCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL BOOL MSBDStageCore_DMLibraryVisible(void);
MSBD_INTERNAL DMLightGroup * MSBDStageCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void));
MSBD_INTERNAL void MSBDStageCore_DMLightGroupsRefresh(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMLockUp(id mgr);
MSBD_INTERNAL id MSBDStageCore_DMMainSwitcherContent(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMMainSwitcherVisible(void);
MSBD_INTERNAL UIView * MSBDStageCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut);
MSBD_INTERNAL UIView * MSBDStageCore_DMMakeResizeGrip(void);
MSBD_INTERNAL CGFloat MSBDStageCore_DMMenuBarHeight(void);
MSBD_INTERNAL UIView * MSBDStageCore_DMMenuHost(void);
MSBD_INTERNAL void MSBDStageCore_DMMinimize(void);
MSBD_INTERNAL NSUInteger MSBDStageCore_DMMinimizeAllWindowsOn(UIScreen *screen);
MSBD_INTERNAL void MSBDStageCore_DMNativeTick(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMNewOS(void);
MSBD_INTERNAL void MSBDStageCore_DMNoteAppQuitting(NSString *bid);
MSBD_INTERNAL void MSBDStageCore_DMOpenApp(NSString *bundleID);
MSBD_INTERNAL void MSBDStageCore_DMOpenStatusBarSettings(uint32_t target);
MSBD_INTERNAL void MSBDStageCore_DMOpenURL(NSString *urlString, NSString *tag);
MSBD_INTERNAL NSString * MSBDStageCore_DMOriginName(id origin);
MSBD_INTERNAL BOOL MSBDStageCore_DMPinHomeSkipped(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMPinKeyKeepsAtHomeOnMain(NSString *pk);
MSBD_INTERNAL void MSBDStageCore_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
MSBD_INTERNAL void MSBDStageCore_DMPlaceKeyboardPill(void);
MSBD_INTERNAL void MSBDStageCore_DMPrewarmQuitAdd(NSString *bundleID);
MSBD_INTERNAL double MSBDStageCore_DMProcessAge(void);
MSBD_INTERNAL void MSBDStageCore_DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side));
MSBD_INTERNAL long MSBDStageCore_DMRealInterfaceOrientation(void);
MSBD_INTERNAL void MSBDStageCore_DMRefitTopDone(int part);
MSBD_INTERNAL BOOL MSBDStageCore_DMRefitTopWanted(int part);
MSBD_INTERNAL void MSBDStageCore_DMReleaseStatusBarCopy(UIView *fg);
MSBD_INTERNAL UIColor * MSBDStageCore_DMResizeGripColor(BOOL dark);
MSBD_INTERNAL UIColor * MSBDStageCore_DMResizeGripColorFor(NSString *bundleID, BOOL dark);
MSBD_INTERNAL Class MSBDStageCore_DMSBClass(const char *uikitName);
MSBD_INTERNAL id MSBDStageCore_DMSBManager(const char *cls);
MSBD_INTERNAL NSString * MSBDStageCore_DMSBName(const char *uikitName);
MSBD_INTERNAL BOOL MSBDStageCore_DMSBUseSTUI(void);
MSBD_INTERNAL void MSBDStageCore_DMSMRoomWaitLift(void);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * MSBDStageCore_DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes);
MSBD_INTERNAL UIScreen * MSBDStageCore_DMSMScreenOfSize(CGSize size);
MSBD_INTERNAL NSString * MSBDStageCore_DMSMShapeKey(CGSize s);
MSBD_INTERNAL BOOL MSBDStageCore_DMSMSpotlightHolds(void);
MSBD_INTERNAL void MSBDStageCore_DMSMTurnForget(NSSet<NSString *> *keys, NSString *why);
MSBD_INTERNAL void MSBDStageCore_DMSMTurnForgetOpening(NSString *opening);
MSBD_INTERNAL void MSBDStageCore_DMInstallAppExitForget(void);
MSBD_INTERNAL void MSBDStageCore_DMAppExitPlacesTick(void);
MSBD_INTERNAL NSSet<NSString *> * MSBDStageCore_DMLiveRunningBundleIDs(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gAppExitedAt_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * MSBDStageCore_DMSMTurnLayouts(void);
MSBD_INTERNAL void MSBDStageCore_DMSMWatchTurn(void);
MSBD_INTERNAL NSSet<NSString *> * MSBDStageCore_DMSMWindowKeysIn(NSArray *stages);
MSBD_INTERNAL BOOL MSBDStageCore_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL void MSBDStageCore_DMShowResizeHandlesFollow(void);
MSBD_INTERNAL void MSBDStageCore_DMShowResizeHandlesSyncSMCards(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMShowResizeHandlesTickNeeded(void);
MSBD_INTERNAL CGRect MSBDStageCore_DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area);
MSBD_INTERNAL void MSBDStageCore_DMSnapInvalidate(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMSnapOff(void);
MSBD_INTERNAL UIScreen * MSBDStageCore_DMSnapScreenOf(UIView *v);
MSBD_INTERNAL BOOL MSBDStageCore_DMSpotlightShown(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMSpotlightShownOn(UIWindowScene *scene);
MSBD_INTERNAL NSString * MSBDStageCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL id MSBDStageCore_DMSwitcherController(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMSwitcherVisible(void);
MSBD_INTERNAL UIUserInterfaceStyle MSBDStageCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL CGFloat MSBDStageCore_DMTVBarHeight(void);
MSBD_INTERNAL int MSBDStageCore_DMTVBarSizeNow(void);
MSBD_INTERNAL void MSBDStageCore_DMTitleTapAttach(UIView *bar, int kind);
MSBD_INTERNAL CGFloat MSBDStageCore_DMTopLimit(void);
MSBD_INTERNAL void MSBDStageCore_DMUpdateFocusCatchers(void);
MSBD_INTERNAL CGRect MSBDStageCore_DMUsableArea(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchBarOverHidingApp(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchDockChanges(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchFitClosures(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchFitToggle(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchGuidedAccess(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchLock(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchOrientation(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchSofaScore(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchSwitcher(void);
MSBD_INTERNAL void MSBDStageCore_DMWatchZetsu(void);
MSBD_INTERNAL NSString * MSBDStageCore_DMWelcomeBlocker(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWelcomePref(CFStringRef key);
MSBD_INTERNAL void MSBDStageCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value);
MSBD_INTERNAL UIWindow * MSBDStageCore_DMWindowLayer(void);
MSBD_INTERNAL void MSBDStageCore_DMWindowPinOnBundleClosed(NSString *bundle);
MSBD_INTERNAL void MSBDStageCore_DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowWorkNeeded(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowedLaunchOn(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowingEnabled(void);
MSBD_INTERNAL NSArray<UIWindow *> * MSBDStageCore_DMZetsuAllWindows(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gAerialNotePending_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gAllBarCopies_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gCopies_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gDMBarSize_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gDMDockAutoHideTaken_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gDMDockPosition_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gDMHoldOwnAlpha_ref(void);
MSBD_INTERNAL CGFloat *MSBDStageCore_gDMMenuBarH_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gDMScreenOff_ref(void);
MSBD_INTERNAL MSBDStageShowHandlesCardFn *MSBDStageCore_gDMShowHandlesSMCardFn_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gDMSnapDepth_ref(void);
MSBD_INTERNAL id __strong *MSBDStageCore_gDMSnapSMShown_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gDMSnapSMShownKnown_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gDMWindowsRoomPending_ref(void);
MSBD_INTERNAL NSString * __strong *MSBDStageCore_gEnginePref_ref(void);
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gEngineWarningWindow_ref(void);
MSBD_INTERNAL long long *MSBDStageCore_gEnvMode_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gForceFullScreenLaunch_ref(void);
MSBD_INTERNAL MSBDHomeFolderState *MSBDStageCore_gHomeFolder_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gHomeMenuOpen_ref(void);
MSBD_INTERNAL double *MSBDStageCore_gLibraryFadeIn_ref(void);
MSBD_INTERNAL double *MSBDStageCore_gLibraryFadeOut_ref(void);
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gMenuWindow_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gNewWindowsFill_ref(void);
MSBD_INTERNAL UIView * __strong *MSBDStageCore_gOverlay_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gRestoringWindows_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMAppleHandles_ref(void);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMBehindDock_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMDockHeightBySize_ref(void);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMFitLoose_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMFitPending_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBDStageCore_gSMFitSlots_ref(void);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMFreeWindows_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gSMIPadDesktopScope_ref(void);
MSBD_INTERNAL CGRect *MSBDStageCore_gSMKeyboardFrame_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMKeyboardShown_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, UIView *> * __strong *MSBDStageCore_gSMMinPictures_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMMinWidthBySize_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gSMRetopPending_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMRetopTries_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMStripSwipe_ref(void);
MSBD_INTERNAL CFTimeInterval *MSBDStageCore_gSMTurnAt_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> * __strong *MSBDStageCore_gSMTurnFrames_ref(void);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * __strong *MSBDStageCore_gSMTurnLayoutWritten_ref(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong *MSBDStageCore_gSMTurnPlaced_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMTurnStartSettled_ref(void);
MSBD_INTERNAL unsigned *MSBDStageCore_gSMTurns_ref(void);
MSBD_INTERNAL NSMutableDictionary * __strong *MSBDStageCore_gSidePromptCtx_ref(void);
MSBD_INTERNAL CFTimeInterval *MSBDStageCore_gSwitcherEventAt_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gTintGrips_ref(void);
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gWelcomeWindow_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gWindowSizeChoice_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gWindowsHiddenForLibrary_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gWindowsPinnedForward_ref(void);
MSBD_INTERNAL const void * MSBDStageCore_kA5GripBLKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kA5GripBRKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kHoldKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kHoldWantAlphaKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kLightGroupKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kLogoKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kMWGripKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kNoClockLayoutKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kSMBarKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kStageGripBLKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kStageGripBRKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kZetsuGripLKey(void);
MSBD_INTERNAL const void * MSBDStageCore_kZetsuGripRKey(void);
#if DEBUG
MSBD_INTERNAL int *MSBDStageCore_gDMDockHideTVTest_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStageCore_gDMRefitTopAgain_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL long long *MSBDStageCore_gDMSMDisplayHomeMode_ref(void);
#endif

#ifndef MSBD_STAGE_MODULE_TU
#define DMAutoHideSMRetop MSBDStage_DMAutoHideSMRetop
#define DMAutoHideSMSlideBars MSBDStage_DMAutoHideSMSlideBars
#define DMAutoHideSMSlideDrawn MSBDStage_DMAutoHideSMSlideDrawn
#define DMAutoHideSMPressHolds MSBDStage_DMAutoHideSMPressHolds
#define DMCallCompletion MSBDStage_DMCallCompletion
#define DMAnswerOpenOnceRunning MSBDStage_DMAnswerOpenOnceRunning
#define DMCheckAerialNote MSBDStage_DMCheckAerialNote
#define DMCheckSMEngineNotice MSBDStage_DMCheckSMEngineNotice
#define DMCheckStageManagerNote MSBDStage_DMCheckStageManagerNote
#define DMFinderICleanAfterBlocker MSBDStage_DMFinderICleanAfterBlocker
#if DEBUG
#define DMNewWindowsFillFor MSBDStage_DMNewWindowsFillFor
#endif
#define DMPlainEngineLoaded MSBDStage_DMPlainEngineLoaded
#define DMSM17DiagSoon MSBDStage_DMSM17DiagSoon
#define DMSMAPIFail MSBDStage_DMSMAPIFail
#define DMSMAfterTVEmptyHolds MSBDStage_DMSMAfterTVEmptyHolds
#define DMSMAppSizeForgetPlace MSBDStage_DMSMAppSizeForgetPlace
#define DMSMApplyLayouts MSBDStage_DMSMApplyLayouts
#define DMSMApplyLayoutsIn MSBDStage_DMSMApplyLayoutsIn
#define DMSMApplyPlacesIn MSBDStage_DMSMApplyPlacesIn
#define DMSMApplyPlacesMarkedIn MSBDStage_DMSMApplyPlacesMarkedIn
#if DEBUG
#define DMSMAttrAttributedSize MSBDStage_DMSMAttrAttributedSize
#endif
#if DEBUG
#define DMSMAttrCenter MSBDStage_DMSMAttrCenter
#endif
#if DEBUG
#define DMSMAttrSystemManaged MSBDStage_DMSMAttrSystemManaged
#endif
#define DMSMAttrTimeOr MSBDStage_DMSMAttrTimeOr
#define DMSMAttrWithLastInteractionTime MSBDStage_DMSMAttrWithLastInteractionTime
#define DMSMAttrsFullScreen MSBDStage_DMSMAttrsFullScreen
#define DMSMWindowFrameOfAttrs MSBDStage_DMSMWindowFrameOfAttrs
#define DMSMBarsForEnvironment MSBDStage_DMSMBarsForEnvironment
#define DMSMBarsSettleSoon MSBDStage_DMSMBarsSettleSoon
#define DMSMBringToFront MSBDStage_DMSMBringToFront
#define DMSMCardBundle MSBDStage_DMSMCardBundle
#define DMSMCardFor MSBDStage_DMSMCardFor
#define DMSMCardGoesHome MSBDStage_DMSMCardGoesHome
#define DMSMCardHasBar MSBDStage_DMSMCardHasBar
#define DMSMCardInSwitcher MSBDStage_DMSMCardInSwitcher
#define DMSMCardIsFullSize MSBDStage_DMSMCardIsFullSize
#define DMSMCardKey MSBDStage_DMSMCardKey
#define DMSMCardOfView MSBDStage_DMSMCardOfView
#define DMSMCardsSwitcherEnv MSBDStage_DMSMCardsSwitcherEnv
#if DEBUG
#define DMSMCardsTrigger MSBDStage_DMSMCardsTrigger
#endif
#if DEBUG
#define DMSMCfgBounds MSBDStage_DMSMCfgBounds
#endif
#if DEBUG
#define DMSMCheckAPIFull MSBDStage_DMSMCheckAPIFull
#endif
#define DMSMCheckReadOnly MSBDStage_DMSMCheckReadOnly
#if DEBUG
#define DMSMChrome MSBDStage_DMSMChrome
#endif
#define DMSMChromeOnTop MSBDStage_DMSMChromeOnTop
#define DMSMCoordinator MSBDStage_DMSMCoordinator
#define DMSMCtxCanWrite MSBDStage_DMSMCtxCanWrite
#define DMSMCtxClearOtherRoles MSBDStage_DMSMCtxClearOtherRoles
#define DMSMCtxMarkOurs MSBDStage_DMSMCtxMarkOurs
#if DEBUG
#define DMSMDebugBars MSBDStage_DMSMDebugBars
#endif
#if DEBUG
#define DMSMDebugPtrState MSBDStage_DMSMDebugPtrState
#endif
#if DEBUG
#define DMSMDeskDebugFloor MSBDStage_DMSMDeskDebugFloor
#endif
#define DMSMDeskIsFaded MSBDStage_DMSMDeskIsFaded
#define DMSMDeskOutsideTouch MSBDStage_DMSMDeskOutsideTouch
#define DMSMDeskSyncFade MSBDStage_DMSMDeskSyncFade
#define DMSMDismissOtherFullScreen MSBDStage_DMSMDismissOtherFullScreen
#define DMSMDockIconViewFor MSBDStage_DMSMDockIconViewFor
#define DMSMDockOwnsKeyboard MSBDStage_DMSMDockOwnsKeyboard
#define DMSMDockViewForTarget MSBDStage_DMSMDockViewForTarget
#define DMSMEmptyEntity MSBDStage_DMSMEmptyEntity
#define DMSMEngine MSBDStage_DMSMEngine
#define DMSMEngineInit MSBDStage_DMSMEngineInit
#define DMSMEnginePicked MSBDStage_DMSMEnginePicked
#define DMSMEntityForStageItem MSBDStage_DMSMEntityForStageItem
#define DMSMEntityKey MSBDStage_DMSMEntityKey
#if DEBUG
#define DMSMEntityUid MSBDStage_DMSMEntityUid
#endif
#define DMSMExpect MSBDStage_DMSMExpect
#define DMSMFirstFreeRole MSBDStage_DMSMFirstFreeRole
#define DMSMFitClosedKeys MSBDStage_DMSMFitClosedKeys
#if DEBUG
#define DMSMFitDebugState MSBDStage_DMSMFitDebugState
#endif
#define DMSMPreZoomHas MSBDStage_DMSMPreZoomHas
#define DMSMFitHiddenStages MSBDStage_DMSMFitHiddenStages
#define DMSMFitMinimizedIn MSBDStage_DMSMFitMinimizedIn
#if DEBUG
#define DMSMFitSizeInPoints MSBDStage_DMSMFitSizeInPoints
#endif
#define DMSMFitTick MSBDStage_DMSMFitTick
#define DMSMForceQuitWindows MSBDStage_DMSMForceQuitWindows
#define DMSMFree MSBDStage_DMSMFree
#define DMSMFrontIsFullScreen MSBDStage_DMSMFrontIsFullScreen
#define DMSMFrontStage MSBDStage_DMSMFrontStage
#define DMSMFrontStageOnDisplay MSBDStage_DMSMFrontStageOnDisplay
#define DMSMFullScreenActiveEnd MSBDStage_DMSMFullScreenActiveEnd
#define DMSMFullScreenBundle MSBDStage_DMSMFullScreenBundle
#if DEBUG
#define DMSMFullScreenKey MSBDStage_DMSMFullScreenKey
#endif
#define DMSMFullScreenKeyIn MSBDStage_DMSMFullScreenKeyIn
#define DMSMGestureLive MSBDStage_DMSMGestureLive
#define DMSMGoHomeForReal MSBDStage_DMSMGoHomeForReal
#define DMSMGrabberAlphaOurs MSBDStage_DMSMGrabberAlphaOurs
#define DMSMHomeCurrentState MSBDStage_DMSMHomeCurrentState
#if DEBUG
#define DMSMHomeDebug MSBDStage_DMSMHomeDebug
#endif
#define DMSMHomeStateOf MSBDStage_DMSMHomeStateOf
#define DMSMHomeSwitcherController MSBDStage_DMSMHomeSwitcherController
#define DMSMHomeUILocked MSBDStage_DMSMHomeUILocked
#define DMSMHookBottomInsets17 MSBDStage_DMSMHookBottomInsets17
#define DMSMHookNotForThisOS MSBDStage_DMSMHookNotForThisOS
#if DEBUG
#define DMSMHookedIMPs MSBDStage_DMSMHookedIMPs
#endif
#if DEBUG
#define DMSMHooksNotInstalled MSBDStage_DMSMHooksNotInstalled
#endif
#define DMSMIPadStageShown MSBDStage_DMSMIPadStageShown
#define DMSMIdentityOfScreen MSBDStage_DMSMIdentityOfScreen
#define DMSMInFullScreenCard MSBDStage_DMSMInFullScreenCard
#define DMSMIsEntity MSBDStage_DMSMIsEntity
#define DMSMIsMainIdentity MSBDStage_DMSMIsMainIdentity
#define DMSMIsMinimized MSBDStage_DMSMIsMinimized
#define DMSMIsStage MSBDStage_DMSMIsStage
#define DMSMItemBundle MSBDStage_DMSMItemBundle
#define DMSMItemFor MSBDStage_DMSMItemFor
#define DMSMItemInFront MSBDStage_DMSMItemInFront
#define DMSMItemKey MSBDStage_DMSMItemKey
#if DEBUG
#define DMSMItemPosition MSBDStage_DMSMItemPosition
#endif
#if DEBUG
#define DMSMItemSize MSBDStage_DMSMItemSize
#endif
#define DMSMItemUid MSBDStage_DMSMItemUid
#define DMSMJoinAttributes MSBDStage_DMSMJoinAttributes
#define DMSMJoinAttributesOn MSBDStage_DMSMJoinAttributesOn
#define DMSMLayoutFrameIn MSBDStage_DMSMLayoutFrameIn
#define DMSMLayoutGen MSBDStage_DMSMLayoutGen
#if DEBUG
#define DMSMLayoutGenFor MSBDStage_DMSMLayoutGenFor
#endif
#if DEBUG
#define DMSMLayoutName MSBDStage_DMSMLayoutName
#endif
#if DEBUG
#define DMSMLimitDebug MSBDStage_DMSMLimitDebug
#endif
#if DEBUG
#define DMSMLogCorners MSBDStage_DMSMLogCorners
#endif
#define DMSMMainBarChanged MSBDStage_DMSMMainBarChanged
#define DMSMMainBarOn MSBDStage_DMSMMainBarOn
#define DMSMMinWindowWidth MSBDStage_DMSMMinWindowWidth
#define DMSMMinimizeUnpinnedForHome MSBDStage_DMSMMinimizeUnpinnedForHome
#define DMSMMinimizedLook MSBDStage_DMSMMinimizedLook
#define DMSMSeenLook MSBDStage_DMSMSeenLook
#define DMSMClosedLook MSBDStage_DMSMClosedLook
#define DMSMClosedPlaceForgetApp MSBDStage_DMSMClosedPlaceForgetApp
#define DMSMMinimizedSet MSBDStage_DMSMMinimizedSet
#define DMSMNewEntity MSBDStage_DMSMNewEntity
#define DMSMNewWindowRoles MSBDStage_DMSMNewWindowRoles
#define DMSMNormEncoding MSBDStage_DMSMNormEncoding
#define DMSMNoteRemoving MSBDStage_DMSMNoteRemoving
#define DMSMOpenWindowFrames MSBDStage_DMSMOpenWindowFrames
#if DEBUG
#define DMSMOpeningFrameIn MSBDStage_DMSMOpeningFrameIn
#endif
#if DEBUG
#define DMSMOpensAtOwnSize MSBDStage_DMSMOpensAtOwnSize
#endif
#if DEBUG
#define DMSMOtherWays MSBDStage_DMSMOtherWays
#endif
#define DMSMPageViewOf MSBDStage_DMSMPageViewOf
#define DMSMPerWindow MSBDStage_DMSMPerWindow
#define DMSMPlaceGrips MSBDStage_DMSMPlaceGrips
#define DMSMPlanFitted MSBDStage_DMSMPlanFitted
#define DMSMPlanValid MSBDStage_DMSMPlanValid
#define DMSMPolicyOf MSBDStage_DMSMPolicyOf
#if DEBUG
#define DMSMPolicyOr MSBDStage_DMSMPolicyOr
#endif
#if DEBUG
#define DMSMPreZoomPlaces MSBDStage_DMSMPreZoomPlaces
#endif
#define DMSMRecentStages MSBDStage_DMSMRecentStages
#define DMSMRedLight MSBDStage_DMSMRedLight
#define DMSMRepairRoleList MSBDStage_DMSMRepairRoleList
#if DEBUG
#define DMSMRequestDisplayHome MSBDStage_DMSMRequestDisplayHome
#endif
#define DMSMRequestOnWhole MSBDStage_DMSMRequestOnWhole
#define DMSMRequestStageOrderAs MSBDStage_DMSMRequestStageOrderAs
#define DMSMRequestWindow MSBDStage_DMSMRequestWindow
#define DMSMRoleOr MSBDStage_DMSMRoleOr
#define DMSMScreenInSwitcher MSBDStage_DMSMScreenInSwitcher
#define DMSMSetFullScreenInStage MSBDStage_DMSMSetFullScreenInStage
#define DMSMSetMinimized MSBDStage_DMSMSetMinimized
#define DMSMSetWindowGeometry MSBDStage_DMSMSetWindowGeometry
#define DMSMShownByGesture MSBDStage_DMSMShownByGesture
#define DMSMShownMainStage MSBDStage_DMSMShownMainStage
#define DMSMSigOK MSBDStage_DMSMSigOK
#define DMSMSigObj MSBDStage_DMSMSigObj
#define DMSMSigObjObj MSBDStage_DMSMSigObjObj
#define DMSMSigOfMethod MSBDStage_DMSMSigOfMethod
#define DMSMSigRequestOnDisplay MSBDStage_DMSMSigRequestOnDisplay
#define DMSMSigTime MSBDStage_DMSMSigTime
#if DEBUG
#define DMSMSigVoidLong MSBDStage_DMSMSigVoidLong
#endif
#define DMSMSigVoidObj MSBDStage_DMSMSigVoidObj
#define DMSMSlotNameForFrameIn MSBDStage_DMSMSlotNameForFrameIn
#if DEBUG
#define DMSMSnapMoveTarget MSBDStage_DMSMSnapMoveTarget
#endif
#if DEBUG
#define DMSMSpaceItems MSBDStage_DMSMSpaceItems
#endif
#define DMSMSpreadFit MSBDStage_DMSMSpreadFit
#define DMSMStageDisplayIdentity MSBDStage_DMSMStageDisplayIdentity
#define DMSMStageItemsMap MSBDStage_DMSMStageItemsMap
#define DMSMStageManagerOnNow MSBDStage_DMSMStageManagerOnNow
#define DMSMStageOf MSBDStage_DMSMStageOf
#define DMSMStageRoleOfItem MSBDStage_DMSMStageRoleOfItem
#define DMSMStageShownOnDisplay MSBDStage_DMSMStageShownOnDisplay
#define DMSMStandInRun MSBDStage_DMSMStandInRun
#define DMSMStatePath MSBDStage_DMSMStatePath
#define DMSMStateWrite MSBDStage_DMSMStateWrite
#define DMSMStripClearSlowEnd MSBDStage_DMSMStripClearSlowEnd
#define DMSMStripHidden MSBDStage_DMSMStripHidden
#define DMSMStripHoldsBack MSBDStage_DMSMStripHoldsBack
#define DMSMStripIsMenuBar MSBDStage_DMSMStripIsMenuBar
#define DMSMStripPresentationEnd MSBDStage_DMSMStripPresentationEnd
#if DEBUG
#define DMSMStripStateText MSBDStage_DMSMStripStateText
#endif
#define DMSMSwipeHookInstall MSBDStage_DMSMSwipeHookInstall
#define DMSMSyncKeyboardDockLevel MSBDStage_DMSMSyncKeyboardDockLevel
#if DEBUG
#define DMSMTestBarRefreshSoon MSBDStage_DMSMTestBarRefreshSoon
#endif
#define DMSMTitleBarAtScreenPoint MSBDStage_DMSMTitleBarAtScreenPoint
#define DMSMTitleBarDragTouch MSBDStage_DMSMTitleBarDragTouch
#define DMSMToggleZoom MSBDStage_DMSMToggleZoom
#define DMSMTurnSettling MSBDStage_DMSMTurnSettling
#define DMSMUsableAreaForIdentity MSBDStage_DMSMUsableAreaForIdentity
#define DMSMUsableAreaForStage MSBDStage_DMSMUsableAreaForStage
#define DMSMWindowAction MSBDStage_DMSMWindowAction
#define DMSMWindowBundles MSBDStage_DMSMWindowBundles
#define DMSMWindowCap MSBDStage_DMSMWindowCap
#define DMSMWindowDragLeavesTouch MSBDStage_DMSMWindowDragLeavesTouch
#define DMSMWindowKeys MSBDStage_DMSMWindowKeys
#define DMSMWindowKeysOn MSBDStage_DMSMWindowKeysOn
#define DMSMWindowsBehindFullScreen MSBDStage_DMSMWindowsBehindFullScreen
#define DMSMWindowsForward MSBDStage_DMSMWindowsForward
#define DMSMWorkingStage MSBDStage_DMSMWorkingStage
#define DMSMWorkspaceBusy MSBDStage_DMSMWorkspaceBusy
#define DMSMWritePlan MSBDStage_DMSMWritePlan
#if DM_LOCK_BYPASS
#define DMSkipLockTick MSBDStage_DMSkipLockTick
#endif
#define DMSnapForgetSMFront MSBDStage_DMSnapForgetSMFront
#define DMSwitcherDefaults MSBDStage_DMSwitcherDefaults
#define DMSwitcherEnvOfView MSBDStage_DMSwitcherEnvOfView
#define DMSwitcherObjCall MSBDStage_DMSwitcherObjCall
#define DMSyncWindowFade MSBDStage_DMSyncWindowFade
#define DMSyncWindowsForLibraryBody MSBDStage_DMSyncWindowsForLibraryBody
#define DMToggleWindowsForward MSBDStage_DMToggleWindowsForward
#if DEBUG
#define DMWindowSizeChoiceFor MSBDStage_DMWindowSizeChoiceFor
#endif
#define gDMSMModelChanged (*MSBDStage_gDMSMModelChanged_ref())
#define gMilkyWayHiddenForSwitcher (*MSBDStage_gMilkyWayHiddenForSwitcher_ref())
#define gSMBars (*MSBDStage_gSMBars_ref())
#define gSMCards (*MSBDStage_gSMCards_ref())
#define gSMCheckDone (*MSBDStage_gSMCheckDone_ref())
#define gSMCheckOK (*MSBDStage_gSMCheckOK_ref())
#define gSMFullActive (*MSBDStage_gSMFullActive_ref())
#define gSMRestoreDone (*MSBDStage_gSMRestoreDone_ref())
#define kSM17MinWindowHeight (*MSBDStage_kSM17MinWindowHeight_ref())
#define kSMGrabberAppleAlphaKey (*MSBDStage_kSMGrabberAppleAlphaKey_ref())
#define kSMGripLKey (*MSBDStage_kSMGripLKey_ref())
#define kSMGripRKey (*MSBDStage_kSMGripRKey_ref())
#if DEBUG
#define gSMAfterGesture (*MSBDStage_gSMAfterGesture_ref())
#endif
#if DEBUG
#define gSMConsentWindow (*MSBDStage_gSMConsentWindow_ref())
#endif
#if DEBUG
#define gSMEngineNoticeForce (*MSBDStage_gSMEngineNoticeForce_ref())
#endif
#if DEBUG
#define gSMFitSlotsBeforeFull (*MSBDStage_gSMFitSlotsBeforeFull_ref())
#endif
#if DEBUG
#define gSMFitWentFull (*MSBDStage_gSMFitWentFull_ref())
#endif
#if DEBUG
#define gSMGestureHooked (*MSBDStage_gSMGestureHooked_ref())
#endif
#if DEBUG
#define gSMGestureTxs (*MSBDStage_gSMGestureTxs_ref())
#endif
#if DEBUG
#define gSMPreZoom (*MSBDStage_gSMPreZoom_ref())
#endif
#if DEBUG
#define gSMPreZoomPlaces (*MSBDStage_gSMPreZoomPlaces_ref())
#endif
#else /* MSBD_STAGE_MODULE_TU */
#define DMActiveEngine MSBDStageCore_DMActiveEngine
#define DMAerialStagesAll MSBDStageCore_DMAerialStagesAll
#define DMAllWindows MSBDStageCore_DMAllWindows
#define DMAppNeedsFullScreen MSBDStageCore_DMAppNeedsFullScreen
#define DMAppSizeOf MSBDStageCore_DMAppSizeOf
#define DMApplyControlCenterScale MSBDStageCore_DMApplyControlCenterScale
#define DMApplyWindowLevel MSBDStageCore_DMApplyWindowLevel
#define DMAutoHideLayout MSBDStageCore_DMAutoHideLayout
#define DMButtonPointerEffects MSBDStageCore_DMButtonPointerEffects
#define DMCall MSBDStageCore_DMCall
#define DMCenterTopFor MSBDStageCore_DMCenterTopFor
#define DMCloseMenuIfOrientationStale MSBDStageCore_DMCloseMenuIfOrientationStale
#define DMCloseOverlay MSBDStageCore_DMCloseOverlay
#define DMControlCenterActive MSBDStageCore_DMControlCenterActive
#define DMCoverSheetPutAway MSBDStageCore_DMCoverSheetPutAway
#define DMCoverSheetShown MSBDStageCore_DMCoverSheetShown
#define DMDefaultSlotNames MSBDStageCore_DMDefaultSlotNames
#define DMDesktopTypingNow MSBDStageCore_DMDesktopTypingNow
#define DMDismissLibraryForWindow MSBDStageCore_DMDismissLibraryForWindow
#define DMDismissSpotlightSoon MSBDStageCore_DMDismissSpotlightSoon
#define DMDockAutoHideAnyTakenOn MSBDStageCore_DMDockAutoHideAnyTakenOn
#define DMDockAutoHideSMPass MSBDStageCore_DMDockAutoHideSMPass
#define DMDockAutoHideSMTick MSBDStageCore_DMDockAutoHideSMTick
#define DMDockAutoHides MSBDStageCore_DMDockAutoHides
#define DMDockAutoHidesForIdentity MSBDStageCore_DMDockAutoHidesForIdentity
#define DMDockAutoHidesOn MSBDStageCore_DMDockAutoHidesOn
#define DMDockAutoHidesOnSize MSBDStageCore_DMDockAutoHidesOnSize
#define DMDockPositionMoved MSBDStageCore_DMDockPositionMoved
#define DMDockRoomNow MSBDStageCore_DMDockRoomNow
#define DMDockRoomSaved MSBDStageCore_DMDockRoomSaved
#define DMDockSideDesktopOf MSBDStageCore_DMDockSideDesktopOf
#define DMDockSideNow MSBDStageCore_DMDockSideNow
#define DMDockTargetFor MSBDStageCore_DMDockTargetFor
#define DMFitEnabled MSBDStageCore_DMFitEnabled
#define DMForceQuitBundle MSBDStageCore_DMForceQuitBundle
#define DMFrontApp MSBDStageCore_DMFrontApp
#define DMGARefuses MSBDStageCore_DMGARefuses
#define DMHardwareKeyboardAttached MSBDCoreHardwareKeyboardAttached
#define DMHasHomeIcon MSBDStageCore_DMHasHomeIcon
#define DMHasWindowFor MSBDStageCore_DMHasWindowFor
#define DMHomeAdaptMinimizes MSBDStageCore_DMHomeAdaptMinimizes
#define DMHomeFolderOpenNow MSBDStageCore_DMHomeFolderOpenNow
#define DMHomeFolderShowing MSBDStageCore_DMHomeFolderShowing
#define DMHomeFromKeys MSBDStageCore_DMHomeFromKeys
#define DMHomeIsOurs MSBDStageCore_DMHomeIsOurs
#define DMIconViewApp MSBDStageCore_DMIconViewApp
#define DMInitSwitcherLog MSBDStageCore_DMInitSwitcherLog
#define DMKBSceneForApp MSBDStageCore_DMKBSceneForApp
#define DMKBUserFocusRequest MSBDStageCore_DMKBUserFocusRequest
#define DMKeepKeyboardFocusOnWindowAfterTurn MSBDStageCore_DMKeepKeyboardFocusOnWindowAfterTurn
#define DMRemoteKeyboardRects MSBDStageCore_DMRemoteKeyboardRects
#define DMKeyboardFocusBehindWindows MSBDStageCore_DMKeyboardFocusBehindWindows
#define DMKeyboardFocusController MSBDStageCore_DMKeyboardFocusController
#define DMKeyboardFocusFollowsFrontWindow MSBDStageCore_DMKeyboardFocusFollowsFrontWindow
#define DMLayoutFrameInArea MSBDStageCore_DMLayoutFrameInArea
#define DMLibraryVisible MSBDStageCore_DMLibraryVisible
#define DMLightGroupAttach MSBDStageCore_DMLightGroupAttach
#define DMLightGroupsRefresh MSBDStageCore_DMLightGroupsRefresh
#define DMLockUp MSBDStageCore_DMLockUp
#define DMMainSwitcherContent MSBDStageCore_DMMainSwitcherContent
#define DMMainSwitcherVisible MSBDStageCore_DMMainSwitcherVisible
#define DMMakeLightDot MSBDStageCore_DMMakeLightDot
#define DMMakeResizeGrip MSBDStageCore_DMMakeResizeGrip
#define DMMenuBarHeight MSBDStageCore_DMMenuBarHeight
#define DMMenuHost MSBDStageCore_DMMenuHost
#define DMMinimize MSBDStageCore_DMMinimize
#define DMMinimizeAllWindowsOn MSBDStageCore_DMMinimizeAllWindowsOn
#define DMNativeTick MSBDStageCore_DMNativeTick
#define DMNewOS MSBDStageCore_DMNewOS
#define DMNoteAppQuitting MSBDStageCore_DMNoteAppQuitting
#define DMOpenApp MSBDStageCore_DMOpenApp
#define DMOpenStatusBarSettings MSBDStageCore_DMOpenStatusBarSettings
#define DMOpenURL MSBDStageCore_DMOpenURL
#define DMOriginName MSBDStageCore_DMOriginName
#define DMPinHomeSkipped MSBDStageCore_DMPinHomeSkipped
#define DMPinKeyKeepsAtHomeOnMain MSBDStageCore_DMPinKeyKeepsAtHomeOnMain
#define DMPinSyncBarButton MSBDStageCore_DMPinSyncBarButton
#define DMPlaceKeyboardPill MSBDStageCore_DMPlaceKeyboardPill
#define DMPrewarmQuitAdd MSBDStageCore_DMPrewarmQuitAdd
#define DMProcessAge MSBDStageCore_DMProcessAge
#define DMPromptForSideApply MSBDStageCore_DMPromptForSideApply
#define DMRealInterfaceOrientation MSBDStageCore_DMRealInterfaceOrientation
#define DMRefitTopDone MSBDStageCore_DMRefitTopDone
#define DMRefitTopWanted MSBDStageCore_DMRefitTopWanted
#define DMReleaseStatusBarCopy MSBDStageCore_DMReleaseStatusBarCopy
#define DMResizeGripColor MSBDStageCore_DMResizeGripColor
#define DMResizeGripColorFor MSBDStageCore_DMResizeGripColorFor
#define DMSBClass MSBDStageCore_DMSBClass
#define DMSBManager MSBDStageCore_DMSBManager
#define DMSBName MSBDStageCore_DMSBName
#define DMSBUseSTUI MSBDStageCore_DMSBUseSTUI
#define DMSMRoomWaitLift MSBDStageCore_DMSMRoomWaitLift
#define DMSMRoomWaitMerged MSBDStageCore_DMSMRoomWaitMerged
#define DMSMScreenOfSize MSBDStageCore_DMSMScreenOfSize
#define DMSMShapeKey MSBDStageCore_DMSMShapeKey
#define DMSMSpotlightHolds MSBDStageCore_DMSMSpotlightHolds
#define DMSMTurnForget MSBDStageCore_DMSMTurnForget
#define DMSMTurnForgetOpening MSBDStageCore_DMSMTurnForgetOpening
#define DMInstallAppExitForget MSBDStageCore_DMInstallAppExitForget
#define DMAppExitPlacesTick MSBDStageCore_DMAppExitPlacesTick
#define DMLiveRunningBundleIDs MSBDStageCore_DMLiveRunningBundleIDs
#define gAppExitedAt (*MSBDStageCore_gAppExitedAt_ref())
#define DMSMTurnLayouts MSBDStageCore_DMSMTurnLayouts
#define DMSMWatchTurn MSBDStageCore_DMSMWatchTurn
#define DMSMWindowKeysIn MSBDStageCore_DMSMWindowKeysIn
#define DMScreenOnAndUnlocked MSBDStageCore_DMScreenOnAndUnlocked
#define DMShowResizeHandlesFollow MSBDStageCore_DMShowResizeHandlesFollow
#define DMShowResizeHandlesSyncSMCards MSBDStageCore_DMShowResizeHandlesSyncSMCards
#define DMShowResizeHandlesTickNeeded MSBDStageCore_DMShowResizeHandlesTickNeeded
#define DMSnapFrameFor MSBDStageCore_DMSnapFrameFor
#define DMSnapInvalidate MSBDStageCore_DMSnapInvalidate
#define DMSnapOff MSBDStageCore_DMSnapOff
#define DMSnapScreenOf MSBDStageCore_DMSnapScreenOf
#define DMSpotlightShown MSBDStageCore_DMSpotlightShown
#define DMSpotlightShownOn MSBDStageCore_DMSpotlightShownOn
#define DMStageBundle MSBDStageCore_DMStageBundle
#define DMSwitcherController MSBDStageCore_DMSwitcherController
#define DMSwitcherVisible MSBDStageCore_DMSwitcherVisible
#define DMSystemInterfaceStyle MSBDStageCore_DMSystemInterfaceStyle
#define DMTVBarHeight MSBDStageCore_DMTVBarHeight
#define DMTVBarSizeNow MSBDStageCore_DMTVBarSizeNow
#define DMTitleTapAttach MSBDStageCore_DMTitleTapAttach
#define DMTopLimit MSBDStageCore_DMTopLimit
#define DMUpdateFocusCatchers MSBDStageCore_DMUpdateFocusCatchers
#define DMUsableArea MSBDStageCore_DMUsableArea
#define DMWatchBarOverHidingApp MSBDStageCore_DMWatchBarOverHidingApp
#define DMWatchDockChanges MSBDStageCore_DMWatchDockChanges
#define DMWatchFitClosures MSBDStageCore_DMWatchFitClosures
#define DMWatchFitToggle MSBDStageCore_DMWatchFitToggle
#define DMWatchGuidedAccess MSBDStageCore_DMWatchGuidedAccess
#define DMWatchLock MSBDStageCore_DMWatchLock
#define DMWatchOrientation MSBDStageCore_DMWatchOrientation
#define DMWatchSofaScore MSBDStageCore_DMWatchSofaScore
#define DMWatchSwitcher MSBDStageCore_DMWatchSwitcher
#define DMWatchZetsu MSBDStageCore_DMWatchZetsu
#define DMWelcomeBlocker MSBDStageCore_DMWelcomeBlocker
#define DMWelcomePref MSBDStageCore_DMWelcomePref
#define DMWelcomeSetPref MSBDStageCore_DMWelcomeSetPref
#define DMWindowLayer MSBDStageCore_DMWindowLayer
#define DMWindowPinOnBundleClosed MSBDStageCore_DMWindowPinOnBundleClosed
#define DMWindowPinOnKeyLifecycle MSBDStageCore_DMWindowPinOnKeyLifecycle
#define DMWindowWorkNeeded MSBDStageCore_DMWindowWorkNeeded
#define DMWindowedLaunchOn MSBDStageCore_DMWindowedLaunchOn
#define DMWindowingEnabled MSBDStageCore_DMWindowingEnabled
#define DMZetsuAllWindows MSBDStageCore_DMZetsuAllWindows
#define gAerialNotePending (*MSBDStageCore_gAerialNotePending_ref())
#define gAllBarCopies (*MSBDStageCore_gAllBarCopies_ref())
#define gCopies (*MSBDStageCore_gCopies_ref())
#define gDMBarSize (*MSBDStageCore_gDMBarSize_ref())
#define gDMDockAutoHideTaken (*MSBDStageCore_gDMDockAutoHideTaken_ref())
#define gDMDockPosition (*MSBDStageCore_gDMDockPosition_ref())
#define gDMHoldOwnAlpha (*MSBDStageCore_gDMHoldOwnAlpha_ref())
#define gDMMenuBarH (*MSBDStageCore_gDMMenuBarH_ref())
#define gDMScreenOff (*MSBDStageCore_gDMScreenOff_ref())
#define gDMShowHandlesSMCardFn (*MSBDStageCore_gDMShowHandlesSMCardFn_ref())
#define gDMSnapDepth (*MSBDStageCore_gDMSnapDepth_ref())
#define gDMSnapSMShown (*MSBDStageCore_gDMSnapSMShown_ref())
#define gDMSnapSMShownKnown (*MSBDStageCore_gDMSnapSMShownKnown_ref())
#define gDMWindowsRoomPending (*MSBDStageCore_gDMWindowsRoomPending_ref())
#define gEnginePref (*MSBDStageCore_gEnginePref_ref())
#define gEngineWarningWindow (*MSBDStageCore_gEngineWarningWindow_ref())
#define gEnvMode (*MSBDStageCore_gEnvMode_ref())
#define gForceFullScreenLaunch (*MSBDStageCore_gForceFullScreenLaunch_ref())
#define gHomeFolder (*MSBDStageCore_gHomeFolder_ref())
#define gHomeMenuOpen (*MSBDStageCore_gHomeMenuOpen_ref())
#define gLibraryFadeIn (*MSBDStageCore_gLibraryFadeIn_ref())
#define gLibraryFadeOut (*MSBDStageCore_gLibraryFadeOut_ref())
#define gMenuWindow (*MSBDStageCore_gMenuWindow_ref())
#define gNewWindowsFill (*MSBDStageCore_gNewWindowsFill_ref())
#define gOverlay (*MSBDStageCore_gOverlay_ref())
#define gRestoringWindows (*MSBDStageCore_gRestoringWindows_ref())
#define gSMAppleHandles (*MSBDStageCore_gSMAppleHandles_ref())
#define gSMBehindDock (*MSBDStageCore_gSMBehindDock_ref())
#define gSMDockHeightBySize (*MSBDStageCore_gSMDockHeightBySize_ref())
#define gSMFitLoose (*MSBDStageCore_gSMFitLoose_ref())
#define gSMFitPending (*MSBDStageCore_gSMFitPending_ref())
#define gSMFitSlots (*MSBDStageCore_gSMFitSlots_ref())
#define gSMFreeWindows (*MSBDStageCore_gSMFreeWindows_ref())
#define gSMIPadDesktopScope (*MSBDStageCore_gSMIPadDesktopScope_ref())
#define gSMKeyboardFrame (*MSBDStageCore_gSMKeyboardFrame_ref())
#define gSMKeyboardShown (*MSBDStageCore_gSMKeyboardShown_ref())
#define gSMMinPictures (*MSBDStageCore_gSMMinPictures_ref())
#define gSMMinWidthBySize (*MSBDStageCore_gSMMinWidthBySize_ref())
#define gSMRetopPending (*MSBDStageCore_gSMRetopPending_ref())
#define gSMRetopTries (*MSBDStageCore_gSMRetopTries_ref())
#define gSMStripSwipe (*MSBDStageCore_gSMStripSwipe_ref())
#define gSMTurnAt (*MSBDStageCore_gSMTurnAt_ref())
#define gSMTurnFrames (*MSBDStageCore_gSMTurnFrames_ref())
#define gSMTurnLayoutWritten (*MSBDStageCore_gSMTurnLayoutWritten_ref())
#define gSMTurnPlaced (*MSBDStageCore_gSMTurnPlaced_ref())
#define gSMTurnStartSettled (*MSBDStageCore_gSMTurnStartSettled_ref())
#define gSMTurns (*MSBDStageCore_gSMTurns_ref())
#define gSidePromptCtx (*MSBDStageCore_gSidePromptCtx_ref())
#define gSwitcherEventAt (*MSBDStageCore_gSwitcherEventAt_ref())
#define gTintGrips (*MSBDStageCore_gTintGrips_ref())
#define gWelcomeWindow (*MSBDStageCore_gWelcomeWindow_ref())
#define gWindowSizeChoice (*MSBDStageCore_gWindowSizeChoice_ref())
#define gWindowsHiddenForLibrary (*MSBDStageCore_gWindowsHiddenForLibrary_ref())
#define gWindowsPinnedForward (*MSBDStageCore_gWindowsPinnedForward_ref())
#define kA5GripBLKey (MSBDStageCore_kA5GripBLKey())
#define kA5GripBRKey (MSBDStageCore_kA5GripBRKey())
#define kHoldKey (MSBDStageCore_kHoldKey())
#define kHoldWantAlphaKey (MSBDStageCore_kHoldWantAlphaKey())
#define kLightGroupKey (MSBDStageCore_kLightGroupKey())
#define kLogoKey (MSBDStageCore_kLogoKey())
#define kMWGripKey (MSBDStageCore_kMWGripKey())
#define kNoClockLayoutKey (MSBDStageCore_kNoClockLayoutKey())
#define kSMBarKey (MSBDStageCore_kSMBarKey())
#define kStageGripBLKey (MSBDStageCore_kStageGripBLKey())
#define kStageGripBRKey (MSBDStageCore_kStageGripBRKey())
#define kZetsuGripLKey (MSBDStageCore_kZetsuGripLKey())
#define kZetsuGripRKey (MSBDStageCore_kZetsuGripRKey())
#if DEBUG
#define gDMDockHideTVTest (*MSBDStageCore_gDMDockHideTVTest_ref())
#endif
#if DEBUG
#define gDMRefitTopAgain (*MSBDStageCore_gDMRefitTopAgain_ref())
#endif
#if DEBUG
#define gDMSMDisplayHomeMode (*MSBDStageCore_gDMSMDisplayHomeMode_ref())
#endif
#endif /* !MSBD_STAGE_MODULE_TU */
