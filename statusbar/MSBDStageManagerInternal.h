// MSBDStageManagerInternal.h -- what the Stage Manager module's own files share (MSBDStageManager.x split into unit files after 1.8.9.9, moves only).
// Imported by MSBDStageManager.x and its unit files only, after the same prelude: types, macros and Objective-C interfaces two files use,
// literal constants (each file folds them, as before), and the hidden (MSBD_STAGE_MODULE_SHARED) functions and variables one file defines for another.
#pragma once
#ifndef MSBD_STAGE_MODULE_TU
#error "MSBDStageManagerInternal.h is the Stage Manager module's own (MSBDStageManager.x and its unit files)"
#endif
// MSBD_STAGE_MODULE_SHARED: what was `static` in MSBDStageManager.x and is now used by two of the module's files -- one definition, hidden
// (MSBD_INTERNAL: not exported, nm -gU as before). tools/m08view.py reads it back as `static` for the source checks.
#define MSBD_STAGE_MODULE_SHARED MSBD_INTERNAL
// ---- the rule headers more than one of the module's files use (their include lines, moved here from MSBDStageManager.x) ----
#pragma clang diagnostic push   // (static helpers a file does not call: not a warning, as for the prelude's own headers)
#pragma clang diagnostic ignored "-Wunused-function"
#include "SMFitPlan.h"     // (Fit to Window on a Stage Manager desktop of more than four windows: four tiles keep their places, sm-nolimit)
#include "SMClosedPlace.h" // (a window closed while its app runs opens again where it was; Mac test tools/test-closedplace.sh)
#include "SMFit.h"         // (where a Stage Manager window may go: sizes in points of their own reference, fitted into the desktop, 3 Oct; Mac test tools/test-smfit.sh)
#include "SMPastEdge.h"    // (a window let go partly past the screen's edges keeps that place, 1.8.8.3: the rule, plain C; Mac test tools/test-smpastedge.sh)
#include "SMHomeRule.h"    // (the Home rule and the desktop choice, plain Foundation: sm-free 4 Oct, 1.3.8 logic test fixes; Mac test tools/test-smhomerule.sh)
#include "SMFrontRule.h"   // (which window a finger's resize corner and a launch are for: covered spots, in front = newest alone; plain C, Mac test tools/test-smfront.sh)
#include "../common/SMSaveSoon.h"   // (163-SM: a window's place changed in place is written to SpringBoard's stages once settled: the rule, plain C; Mac test tools/test-smsavesoon.sh)
#pragma clang diagnostic pop
#define DMSM_SIG_LINK MSBD_STAGE_MODULE_SHARED   // (the DMSM_SIG getters: one getter and one cache per name, in the file that holds them)
// ---- SMRoles.h: defined once, in the file that owns it (MSBDStageDesktops.x: DMSM_ROLES_OWNER); the other files use it through these ----
#pragma clang diagnostic push   // (a copy a file does not use: not a warning, as for the prelude's own headers)
#pragma clang diagnostic ignored "-Wunused-const-variable"
#define DMSM_ROLES_MAX 16
#ifdef DMSM_ROLES_OWNER
#define DMSM_ROLES_LINK MSBD_STAGE_MODULE_SHARED
#endif
MSBD_STAGE_MODULE_SHARED size_t DMSMWindowCap(void);
MSBD_STAGE_MODULE_SHARED long long DMSMRoleTop(void);
MSBD_STAGE_MODULE_SHARED long long DMSMFirstFreeRole(NSSet<NSNumber *> *used);
MSBD_STAGE_MODULE_SHARED NSSet<NSNumber *> *DMSMWindowRoleSet(void);
MSBD_STAGE_MODULE_SHARED const long long *DMSMRepairRoleList(size_t *n);
#pragma clang diagnostic pop
// ---- SMGestureHold.h: defined once, in the file that owns it (MSBDStageModel.x: DMSM_GH_OWNER); the other files use it through these ----
#pragma clang diagnostic push   // (a copy a file does not use: not a warning, as for the prelude's own headers)
#pragma clang diagnostic ignored "-Wunused-const-variable"
#ifdef DMSM_GH_OWNER
#define DMSM_GH_LINK MSBD_STAGE_MODULE_SHARED
#endif
extern MSBD_STAGE_MODULE_SHARED NSHashTable *gSMGestureTxs;
extern MSBD_STAGE_MODULE_SHARED NSMutableSet<NSString *> *gSMGestureHeld;
extern MSBD_STAGE_MODULE_SHARED NSMutableArray<NSArray *> *gSMAfterGesture;
extern MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMGestureSince;
extern MSBD_STAGE_MODULE_SHARED BOOL gSMGestureHooked;
extern MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMGestureEndedAt;
MSBD_STAGE_MODULE_SHARED BOOL DMSMGTGetter(id t, SEL s, char ret);
#if DEBUG
extern MSBD_STAGE_MODULE_SHARED NSMutableArray *gSMGTStuck;
#endif
MSBD_STAGE_MODULE_SHARED void DMSMGestureWatchCap(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureLive(void);
MSBD_STAGE_MODULE_SHARED void DMSMGestureHold(id stage);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureHoldsStage(id stage);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureCtx(id ctx);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAfterGestureIsUsers(NSArray *w);
MSBD_STAGE_MODULE_SHARED void DMSMAfterGesture(NSString *what, dispatch_block_t block);
MSBD_STAGE_MODULE_SHARED void DMSMAfterGestureOnce(NSString *what, dispatch_block_t block);
MSBD_STAGE_MODULE_SHARED void DMSMAfterGestureUsers(NSString *what, dispatch_block_t block);
MSBD_STAGE_MODULE_SHARED void DMSMGestureFlushSoon(void);
#pragma clang diagnostic pop
// ---- moved here from MSBDStageManager.x unchanged: types, macros, interfaces and literal constants two files use ----
// (moved here from MSBDStageManager.x's SECTION: SMEngineAPI.h)
#if defined(__x86_64__)
#define DMSM_MSG_STRET objc_msgSend_stret   // (the Mac tests run on Intel: a struct over 16 bytes comes back through this entry point there; arm64 has one)
#else
#define DMSM_MSG_STRET objc_msgSend
#endif
enum { DMSMOffWait = 0, DMSMOffNow = 1, DMSMOffForget = 2 };   // (wait; cut back + switch off now; already off: only forget that it was ours)
enum { DMSMHandlerRun = 0, DMSMHandlerWait = 1, DMSMHandlerSkip = 2 };
typedef struct { NSArray *before; id lone; BOOL loneHidden; CGSize container; BOOL (*kept)(CGPoint, CGSize, CGSize, CGPoint *); int keptPast; BOOL (*dragged)(id, CGPoint *, CGSize, CGSize); } DMSM17Pass;
// (moved here from MSBDStageManager.x, outside its SECTION blocks)
@interface SBFluidSwitcherItemContainer : UIView
@end
@interface SBTopAffordanceDotsView : UIButton
@end
@interface SBReusableSnapshotItemContainer : UIView
@end
@interface DMSMTitleBar : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, copy) NSString *key;   // (its window: SMWindowKey.h -- the lights, the drag and the tap act on this window, M-2)
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) NSArray<UIButton *> *lights;
@property (nonatomic, weak) UIView *card;
// (1.8.8.3: where the finger or the pointer went down on the bar -- that touch, its window, the point in that window -- noted by the drag's
//  -gestureRecognizer:shouldReceiveTouch:; a second touch while it is down (downTwo); and the drag that follows it (-dm_pan:): its finger
//  (followTouch), where UIKit began the pan and the finger's way before that, in the card's superview; how much of that way is taken in (caught);
//  the finger's last point and the window's last way (lastAt, lastWay); and, once that finger is lifted while another goes on, the way from UIKit's
//  translation to the window's (handOff, handed))
@property (nonatomic, weak) UITouch *downTouch, *followTouch;
@property (nonatomic, weak) UIWindow *downWindow;
@property (nonatomic) CGPoint downAt, panBegan, panBefore, lastAt, lastWay, handOff;
@property (nonatomic) NSTimeInterval downStamp;
@property (nonatomic) CGFloat caught;
@property (nonatomic) BOOL downTwo, follows, handed;
@end
@interface SBAppSwitcherPageView : UIView
- (void)setMaskedCorners:(unsigned long long)m;
- (unsigned long long)maskedCorners;
@end
// ---- functions and variables one file defines for another (MSBD_STAGE_MODULE_SHARED) ----
MSBD_STAGE_MODULE_SHARED const long long *DMSMDataSymbolIn(void *p);
MSBD_STAGE_MODULE_SHARED void *DMSMCodeSymbolIn(void *p);
extern MSBD_STAGE_MODULE_SHARED NSMutableOrderedSet<NSString *> *gSMAPIFailures;
extern MSBD_STAGE_MODULE_SHARED BOOL gSMCheckOK;
extern MSBD_STAGE_MODULE_SHARED BOOL gSMCheckDone;
extern MSBD_STAGE_MODULE_SHARED NSString *gSMCheckReason;
MSBD_STAGE_MODULE_SHARED void DMSMAPIFail(NSString *what, NSString *why);
MSBD_STAGE_MODULE_SHARED NSString *DMSMNormEncoding(const char *e);
MSBD_STAGE_MODULE_SHARED NSString *DMSMExpect(const char *ret, ...);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigOfMethod(Method m);
MSBD_STAGE_MODULE_SHARED BOOL DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigTime(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigWithLong(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigObj(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigObjObj(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigObjObjObj(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigVoidObj(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigSetRole(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigObjLong(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigBool(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigRect(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigRequestOnDisplay(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigRequest(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigULongLong(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsAttrs(id a);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrLastInteractionTime(id attrs, long long *out);
MSBD_STAGE_MODULE_SHARED long long DMSMAttrTimeOr(id attrs, long long dflt);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrSizingPolicy(id attrs, long long *out);
MSBD_STAGE_MODULE_SHARED int DMSMEngineOffStep(double sinceSeen, BOOL msbOff, BOOL smOn, BOOL appInFront, NSUInteger frontWindows);
MSBD_STAGE_MODULE_SHARED int DMSMHandlerStep(BOOL known, BOOL ours, BOOL settingOn, BOOL uiOn, BOOL appMode, NSUInteger windows);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMOwnsStageUI;
MSBD_STAGE_MODULE_SHARED void DMSMNoteOwnStageUI(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMOwnsStageUIWith(BOOL engineNow, BOOL keyPresent);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMPostPass160;
MSBD_STAGE_MODULE_SHARED void DMSMCalc160Enter(void);
MSBD_STAGE_MODULE_SHARED void DMSMCalc160Exit(void);
MSBD_STAGE_MODULE_SHARED void DMSMPass160Begin(void);
MSBD_STAGE_MODULE_SHARED void DMSMPass160End(void);
MSBD_STAGE_MODULE_SHARED CGFloat DMSMShift160X(BOOL freePlacement, CGFloat asked, CGFloat own);
extern MSBD_STAGE_MODULE_SHARED int gSMPointSizes;
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrCenter(id attrs, CGPoint *out);
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithSize(id attrs, DMSMAttributedSize s);
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithCenter(id attrs, CGPoint c);
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithSizingPolicy(id attrs, long long p);
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithLastInteractionTime(id attrs, long long t);
extern MSBD_STAGE_MODULE_SHARED unsigned gSMPlacedByUser;
MSBD_STAGE_MODULE_SHARED id DMSMAttrPlacedByUser(id attrs);
MSBD_STAGE_MODULE_SHARED id DMSMAttrNew(void);
MSBD_STAGE_MODULE_SHARED id DMSMAttrWith(id attrs, DMSMAttributedSize s, CGPoint c, long long policy, long long time);
MSBD_STAGE_MODULE_SHARED id DMSMCoordinator(void);
MSBD_STAGE_MODULE_SHARED NSArray *DMSMRecentStages(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsStage(id s);
MSBD_STAGE_MODULE_SHARED NSDictionary *DMSMStageItemsMap(id stage);
MSBD_STAGE_MODULE_SHARED NSString *DMSMItemBundle(id item);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStageRoleOfItem(id stage, id item, long long *out);
MSBD_STAGE_MODULE_SHARED id DMSMStageDisplayIdentity(id stage);
MSBD_STAGE_MODULE_SHARED id DMSMStageWithAttrs(id stage, id attrs, id item);
MSBD_STAGE_MODULE_SHARED id DMSMSwitcherModel(void);
extern MSBD_STAGE_MODULE_SHARED void (*gDMSMModelChanged)(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMReplaceStage(id stage, id newStage);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsEntity(id e);
MSBD_STAGE_MODULE_SHARED id DMSMEntityForItem(id item, id identity);
MSBD_STAGE_MODULE_SHARED id DMSMCtxEntityForRole(id ctx, long long role, BOOL *ok);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCtxCanWrite(id ctx);
MSBD_STAGE_MODULE_SHARED void DMSMCtxMarkActivating(id ctx, id entity);
#if DEBUG
extern MSBD_STAGE_MODULE_SHARED int gSMSimulateWriteFail;
#endif
extern MSBD_STAGE_MODULE_SHARED char kSMOwnCtxKey;
MSBD_STAGE_MODULE_SHARED void DMSMCtxMarkOurs(id ctx);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCtxIsOurs(id ctx);
MSBD_STAGE_MODULE_SHARED BOOL DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity);
MSBD_STAGE_MODULE_SHARED NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked);   // (MSBDStageDesktops.x, SMDisplayMove.h: nil = no move between displays)
MSBD_STAGE_MODULE_SHARED void DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan);
MSBD_STAGE_MODULE_SHARED void DMSMCtxClearRolesExcept(id ctx, NSArray<NSArray *> *plan, NSSet<NSNumber *> *keep);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMRequestQuiet;
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlanEx(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole, NSSet<NSNumber *> *keepRoles);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlan(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMRequestDeferred;
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlanAct(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole, NSSet<NSNumber *> *keepRoles, BOOL activates);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigVoid(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigDouble(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigULL(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigSetCenter(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigCenterFor(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigSizeFor(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigMinGrid(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigVoidLong(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigVoidBool(void);
extern MSBD_STAGE_MODULE_SHARED int gSMLayoutGen;
MSBD_STAGE_MODULE_SHARED int DMSMLayoutGenFor(NSString *simulate);
MSBD_STAGE_MODULE_SHARED int DMSMLayoutGen(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMLayoutName(int gen);
MSBD_STAGE_MODULE_SHARED BOOL DMSMVariantIs(const char *group, const char *name);
extern MSBD_STAGE_MODULE_SHARED NSString *gSMRolesNote;
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMCheckAPILive(NSString *simulate, NSUInteger *checked);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRowPassed(const char *cls, const char *sel);
MSBD_STAGE_MODULE_SHARED BOOL DMSMPerWindow(void);
MSBD_STAGE_MODULE_SHARED NSArray<NSValue *> *DMSMHookedIMPs(void);
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate);
MSBD_STAGE_MODULE_SHARED const char *DMSMCornerRadiusSelector(void);
MSBD_STAGE_MODULE_SHARED void DMSMPublishVerdict(BOOL ok, NSString *reason, NSArray<NSString *> *details);
MSBD_STAGE_MODULE_SHARED void DMSMRecordRuntimeFailure(NSString *line);
MSBD_STAGE_MODULE_SHARED long long DMSMRoleOr(id stage, id item, long long dflt);
MSBD_STAGE_MODULE_SHARED long long DMSMPolicyOr(id attrs, long long dflt);
MSBD_STAGE_MODULE_SHARED id DMSMStageCutToPrimary(id stage, BOOL *unsupported);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsKind(id o, const char *cls);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRectSane(CGRect r);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgBounds(id cfg, CGRect *out);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgDock(id cfg, double *out);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgChamoisFlag(id cfg, NSString *name);
MSBD_STAGE_MODULE_SHARED DMSM17Pass DMSM17PassBegin(id space, BOOL haveContainer, CGRect container);
MSBD_STAGE_MODULE_SHARED int DMSM17PassEnd(DMSM17Pass *pass, CGRect area);
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigFrameForRole17(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWholeScreenFrame17(BOOL windowing, BOOL ourEngine, long long role, CGRect apple, CGRect bounds, NSUInteger windows, long long policy);
extern MSBD_STAGE_MODULE_SHARED const CGFloat kSM17MinWindowHeight;
extern MSBD_STAGE_MODULE_SHARED double gSMAppleGridLo[2];
MSBD_STAGE_MODULE_SHARED NSArray<NSNumber *> *DMSMFineGrid(NSArray *orig, CGFloat full, int axis);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCardIsFullSize(UIView *card);
MSBD_STAGE_MODULE_SHARED BOOL DMSMInFullScreenCard(UIView *v);
MSBD_STAGE_MODULE_SHARED UIView *DMSMMainBarOn(UIScreen *scr, UIView *strip);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripIsMenuBar(UIView *strip);
#if DEBUG
MSBD_STAGE_MODULE_SHARED void DMSMTestBarRefreshSoon(const char *flag, NSString *moment);
#endif
MSBD_STAGE_MODULE_SHARED BOOL DMSMEngine(void);
MSBD_STAGE_MODULE_SHARED NSMutableSet<NSString *> *DMSMMinimizedSet(void);
extern MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *gSMPreZoomPlaces;
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *DMSMPreZoomPlaces(void);
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *DMSMClosedPlaces(void);
MSBD_STAGE_MODULE_SHARED void DMSMClosedPlacesFirstLook(void);
MSBD_STAGE_MODULE_SHARED void DMSMPreZoomPrune(NSString *keep);
MSBD_STAGE_MODULE_SHARED void DMSMStateWrite(void);
MSBD_STAGE_MODULE_SHARED void DMAppSizeWriteSMPreZoom(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMinimized(NSString *key);
MSBD_STAGE_MODULE_SHARED void DMSMMinimizedDrop(NSSet<NSString *> *keys);
MSBD_STAGE_MODULE_SHARED void DMSMSetMinimized(NSString *key, BOOL on);
MSBD_STAGE_MODULE_SHARED void DMSMMinimizedLook(void);
MSBD_STAGE_MODULE_SHARED void DMSMShownByGesture(NSSet<NSString *> *keys);
MSBD_STAGE_MODULE_SHARED void DMSMMarkLeftOut(NSArray<NSString *> *keys, NSString *how);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStageShownOnDisplay(id al, id identity);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) id DMSMDesktopFor(id onScreen, NSSet<NSString *> *asked, NSMutableDictionary **windows, id identity);
MSBD_STAGE_MODULE_SHARED id DMSMStageShownBefore(id ctx);
extern MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, UIView *> *gSMGrowing;
MSBD_STAGE_MODULE_SHARED void DMSMHoldGrowingCard(UIView *card);
MSBD_STAGE_MODULE_SHARED BOOL DMSMViewShown(UIView *v);
MSBD_STAGE_MODULE_SHARED void DMSMGrowFromDockAtTap(NSString *key);
MSBD_STAGE_MODULE_SHARED void DMSMGrowFromDockAtTapForApp(NSString *bundle);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowAction(NSString *key, NSString *name);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowActionAs(NSString *key, NSString *name, BOOL users);
MSBD_STAGE_MODULE_SHARED id DMSMIdentityOfScreen(UIScreen *sc);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMainIdentity(id identity);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRedLight(NSString *key);
MSBD_STAGE_MODULE_SHARED id DMSMStageOf(NSString *key);
MSBD_STAGE_MODULE_SHARED id DMSMShownMainStage(void);
MSBD_STAGE_MODULE_SHARED id DMSMIPadStageShown(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIPadAtHome(void);
MSBD_STAGE_MODULE_SHARED id DMSMFrontStageOnDisplay(id identity);
MSBD_STAGE_MODULE_SHARED id DMSMNewEntity(NSString *bundle, id identity);
MSBD_STAGE_MODULE_SHARED NSString *DMSMItemKey(id item);
MSBD_STAGE_MODULE_SHARED NSString *DMSMEntityKey(id entity);
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardKey(UIView *card);
MSBD_STAGE_MODULE_SHARED id DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_STAGE_MODULE_SHARED id DMSMEntityForStageItem(id stage, id item);
extern MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gSMPastEdge;
MSBD_STAGE_MODULE_SHARED void DMSMPastEdgeGridNote(CGSize container, int axis, id list);
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeHeld(CGPoint c, CGSize s, CGSize scr);
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeKeepIn(CGPoint *cp, CGSize pts, CGSize scr, CGRect u);
MSBD_STAGE_MODULE_SHARED void DMSMPastEdgeMoved(CGRect was, CGRect now, CGSize scr);
MSBD_STAGE_MODULE_SHARED BOOL DMSMPastEdgeHeldAt(CGPoint c, CGSize s, CGSize scr, CGPoint *keep);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowDragLive(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppleDragNote(NSString *key, CGPoint *c, CGSize s, CGSize scr);
MSBD_STAGE_MODULE_SHARED void DMSMAppleDragBegins(CGPoint p, UIScreen *screen);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppleDragPass17(id item, CGPoint *p, CGSize z, CGSize container);
MSBD_STAGE_MODULE_SHARED NSArray<NSArray *> *DMSMPlanFitted(id identity, NSArray<NSArray *> *plan);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestOn(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity);
MSBD_STAGE_MODULE_SHARED NSSet<NSNumber *> *DMSMNewWindowRoles(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(NSString *bundle, UIView *from);
MSBD_STAGE_MODULE_SHARED id DMSMFrontStage(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestWindow(NSString *key, id attrs, long policy);
MSBD_STAGE_MODULE_SHARED void DMSMForgetApp(NSString *bundle);
MSBD_STAGE_MODULE_SHARED void DMSMSeenLook(BOOL now);
MSBD_STAGE_MODULE_SHARED void DMSMOpenRequestInstall(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMOpensAsWindow(NSString *key, BOOL windowed, BOOL minimized);
MSBD_STAGE_MODULE_SHARED id DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage);
MSBD_STAGE_MODULE_SHARED NSString *DMSMHomeTapLaunching(void);   // (MSBDStagePlacement.x: the app a Home Screen icon tap just handed to SpringBoard's launch, nil after 2 s)
MSBD_STAGE_MODULE_SHARED void DMSMDismissOtherFullScreen(id stage, NSString *keep);
MSBD_STAGE_MODULE_SHARED long DMSMPolicyOf(id attrs);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrsFullScreen(id attrs);
MSBD_STAGE_MODULE_SHARED NSString *DMSMFullScreenKey(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates);
MSBD_STAGE_MODULE_SHARED BOOL DMSMToggleZoom(NSString *key);
MSBD_STAGE_MODULE_SHARED BOOL DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size);
MSBD_STAGE_MODULE_SHARED void DMSMSaveStagesSoon(NSString *why);   // (163-SM, MSBDStagePlacement.x: a window's place changed in place -- the stages written once it has settled, SMSaveSoon.h)
MSBD_STAGE_MODULE_SHARED void DMSMSaveStagesLook(void);            // (163-SM: a switcher gesture ended -- a pending write looked at again)
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardBundle(UIView *card);
MSBD_STAGE_MODULE_SHARED BOOL DMSMItemInFront(NSDictionary *map, id item, long long *newest);
extern MSBD_STAGE_MODULE_SHARED NSString *gSMFullActive;
MSBD_STAGE_MODULE_SHARED void DMSMBringToFront(NSString *key);
extern MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMDragUntil;
extern MSBD_STAGE_MODULE_SHARED NSHashTable *gSMBars;
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsWindowDrag(id manager, UIGestureRecognizer *g);
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardFor(NSString *key);
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowKeys(void);
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMWindowBundles(void);
void DMSMRefreshBars(void);
extern MSBD_STAGE_MODULE_SHARED char kSMAppleCornersKey;
MSBD_STAGE_MODULE_SHARED UIView *DMSMCardOfView(UIView *v);
MSBD_STAGE_MODULE_SHARED BOOL DMSMCardHasBar(UIView *card);
MSBD_STAGE_MODULE_SHARED SBAppSwitcherPageView *DMSMPageViewOf(UIView *card);
MSBD_STAGE_MODULE_SHARED BOOL DMSMScreenPointOnMenuBar(CGPoint sp, UIScreen *screen);
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchOnMenuBar(UITouch *t);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureOnMenuBar(UIGestureRecognizer *g);
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchOnDock(UITouch *t);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureOnDock(UIGestureRecognizer *g);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureStartOnDock(UIGestureRecognizer *g);
extern MSBD_STAGE_MODULE_SHARED NSString *gSMFullActiveOver;
MSBD_STAGE_MODULE_SHARED NSString *DMSMFullScreenUnderWindows(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMGestureFullScreenOwn(UIGestureRecognizer *g);
MSBD_STAGE_MODULE_SHARED BOOL DMSMTouchFullScreenOwn(UITouch *t);
MSBD_STAGE_MODULE_SHARED void DMSMFullScreenActivate(NSString *key);
MSBD_STAGE_MODULE_SHARED void DMSMActivateOnTouch(UIEvent *event);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMBarFrontInUsePress(UIEvent *event);
MSBD_STAGE_MODULE_SHARED NSDictionary<NSString *, NSValue *> *DMSMOpenWindowFrames(void);
MSBD_STAGE_MODULE_SHARED CGFloat DMSMTopBarOf(CGSize size);
MSBD_STAGE_MODULE_SHARED CGRect DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_STAGE_MODULE_SHARED void DMSMFitAdoptRestored(NSArray<NSString *> *keys);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWorkspaceBusy(void);
MSBD_STAGE_MODULE_SHARED void DMSMBarsSettleSoon(NSString *why);
MSBD_STAGE_MODULE_SHARED void DMSMFitTick(BOOL force);
MSBD_STAGE_MODULE_SHARED void DMWindowedGripsFollow(void);
MSBD_STAGE_MODULE_SHARED void DMSMChrome(UIView *card);
MSBD_STAGE_MODULE_SHARED void DMSMJoinDesktop(id ctx);
MSBD_STAGE_MODULE_SHARED void DMSMPlacesInClose(id ctx);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMInIconTap;
MSBD_STAGE_MODULE_SHARED void DMSMLibraryLaunched(NSString *bundle);
MSBD_STAGE_MODULE_SHARED void DMSMLogIconTap(NSString *bundle, UIView *icon, NSString *how);
MSBD_STAGE_MODULE_SHARED BOOL DMSMFree(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripPresentationEnd(NSString *why);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripHoldsBack(NSString *what, dispatch_block_t act);
MSBD_STAGE_MODULE_SHARED void DMSMReapplyGrabbers(UIView *card);
MSBD_STAGE_MODULE_SHARED void DMSMDeskInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMDeskWatchEngine(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMDeskIsFaded(void);
MSBD_STAGE_MODULE_SHARED void DMSMDeskSyncFade(void);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked);
extern MSBD_STAGE_MODULE_SHARED unsigned gSMSpotKept;
MSBD_STAGE_MODULE_SHARED void DMSMSpotKeyboardInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMLimitInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMLimitTick(void);
extern MSBD_STAGE_MODULE_SHARED NSString *gSMRemovingId;
extern MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMRemovingAt;
MSBD_STAGE_MODULE_SHARED void DMSMNoteRemoving(NSString *key, id stage);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMSMRepairRoles(id ctx);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMSMDropGoneWindows(id ctx);
MSBD_STAGE_MODULE_SHARED void DMSMWatchRemovedApps(void);
#if DEBUG
MSBD_STAGE_MODULE_SHARED void DMSMHookOrientCheckDebug(void);
#endif
MSBD_STAGE_MODULE_SHARED NSString *DMSMRemovingNow(void);
MSBD_STAGE_MODULE_SHARED void DMSMPlacesInMinimize(id ctx, NSString *removedId);
MSBD_STAGE_MODULE_SHARED void DMDockRoomAfterStartSM(void);
MSBD_STAGE_MODULE_SHARED void DMSMGoHomeForReal(NSString *why);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppHasOneSize(NSString *bundle);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMHomeQuiet;
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeCanBeQuiet(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeStateOf(id state, long long *env, id *stage);
MSBD_STAGE_MODULE_SHARED id DMSMHomePrevState(id ctx);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMSMHomeNoteResult(id ctx);
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeUILocked(void);
MSBD_STAGE_MODULE_SHARED __attribute__((noinline)) void DMSMHomeKeepsDesktop(id ctx);
extern MSBD_STAGE_MODULE_SHARED BOOL gSMRestoreDone;
MSBD_STAGE_MODULE_SHARED id DMSMHomeCurrentState(void);
MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void);
MSBD_STAGE_MODULE_SHARED void DMSMHomeInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMRefitOldTopTick(void);
MSBD_STAGE_MODULE_SHARED void DMSMGestureHoldInstall(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMAfterHomeEnded(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMTVStageStillShown(id identity, id item);
MSBD_STAGE_MODULE_SHARED BOOL DMSMTVRecordFirst(id stage, id item, NSString *wk, NSString *name, BOOL users);
MSBD_STAGE_MODULE_SHARED void DMSMAfterTVEmpty(NSString *what, id identity, id item, void (^block)(BOOL ended));
MSBD_STAGE_MODULE_SHARED void DMSMAfterOurHome(NSString *what, id item, dispatch_block_t block);
MSBD_STAGE_MODULE_SHARED void DMSMAfterHomeInstall(void);
MSBD_STAGE_MODULE_SHARED NSSet *DMSMCardsHeld(void);
MSBD_STAGE_MODULE_SHARED void DMSMCardsInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMEdgesInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMTouchCornersInstall(void);
MSBD_STAGE_MODULE_SHARED void DMSMResizeAnchorInstall(int gen);
MSBD_STAGE_MODULE_SHARED void DMSM17DiagSoon(void);
MSBD_STAGE_MODULE_SHARED void DMSnapForgetSMFront(void);
NSString *DMSMFrontWindowKey(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMNewestKeyNow(void);
MSBD_STAGE_MODULE_SHARED void DMSMFullScreenActiveEnd(void);
id DMSMTopAffordanceFor(NSString *bundle);
void DMSMRunAction(UIAction *action, id sender);
