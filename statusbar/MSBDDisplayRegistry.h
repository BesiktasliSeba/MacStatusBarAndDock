// MSBDDisplayRegistry.h -- the Display Registry & per-display layer module's interface to MacStatusBarCore (Wave 2 M03: MSBDDisplayRegistry.m).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDDisp_<name>, at the end of MSBDDisplayRegistry.m);
// in the core TU the macros below preserve the moved code's exact names.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M03)
#pragma once
#include "../common/CrossPartAPI.h"
#include "../common/DisplayInUse.h"
#include "../common/DisplayRowStore.h"

#ifndef SCENE_LAYER_KIND_DEFINED
#define SCENE_LAYER_KIND_DEFINED 1
typedef struct {
    const char *cls;   // (the window class, made once: a UIWindow subclass)
    IMP hitTest;       // (-hitTest:withEvent:, "@@:{CGPoint=dd}@": what of the window takes events; nil there passes them through)
    IMP axEscape;      // (-accessibilityPerformEscape, "B@:", or NULL)
    const char *tag;   // (its log lines: "[<tag>] ...")
} DMSceneLayerKind;
#endif

MSBD_INTERNAL void MSBDDisp_DMBarFrontForget(void);
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseBarAction(NSString *key);
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseFollow(void);
#if DEBUG
MSBD_INTERNAL id MSBDDisp_DMBarFrontInUseIdentity(void);
#endif
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontInUseKeepsKeys(UIWindowScene *screen);
MSBD_INTERNAL id MSBDDisp_DMBarFrontInUseStage(id first, int *way);
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseUser(id identity, NSString *why);
MSBD_INTERNAL void MSBDDisp_DMBarFrontLightTap(NSInteger which, NSString *key);
MSBD_INTERNAL void MSBDDisp_DMBarFrontMinimize(NSString *key);
MSBD_INTERNAL SBApplication *MSBDDisp_DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other);
MSBD_INTERNAL int MSBDDisp_DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native);
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontSkipped(void);
MSBD_INTERNAL UIScreen *MSBDDisp_DMBarFrontTV(void);
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVFills(UIScreen *tv);
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVForeign(UIScreen *tv);
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVBeside(NSString *bundle);
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVLight(UIScreen *tv, NSInteger which);
enum { kMSBDTVLeft = 0, kMSBDTVBack = 1, kMSBDTVStays = 2 };   // (how an app's way off the extended display it filled ended, DMBarFrontTVLeaveFirst)
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVLeaveFirst(NSString *bundle, void (^then)(int how));
MSBD_INTERNAL void MSBDDisp_DMBarFrontWhenActive(NSString *key, BOOL keys, dispatch_block_t action);
MSBD_INTERNAL NSString *MSBDDisp_DMBarFrontsSig(void);
MSBD_INTERNAL void MSBDDisp_DMCheckExtDisplayNotice(void);
#if DEBUG
MSBD_INTERNAL void MSBDDisp_DMDSBarHTrace(Class c, double stock, double answer);
#endif
MSBD_INTERNAL BOOL MSBDDisp_DMDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad);
MSBD_INTERNAL BOOL MSBDDisp_DMDispBoolForIdentity(id identity, const char *part, const char *key, BOOL ipad);
MSBD_INTERNAL UIScreen *MSBDDisp_DMDispDesktopScreen(NSString *display, NSArray<UIScreen *> *screens);
MSBD_INTERNAL void MSBDDisp_DMDispInit(void);
MSBD_INTERNAL void MSBDDisp_DMDisplayPresentInit(BOOL stock);
MSBD_INTERNAL NSString *MSBDDisp_DMDispKeyOfScreen(UIScreen *s);
MSBD_INTERNAL void MSBDDisp_DMDispMenuOpen(UIButton *btn);
MSBD_INTERNAL BOOL MSBDDisp_DMDispMenuWanted(void);
MSBD_INTERNAL double MSBDDisp_DMDispNumForKey(NSString *display, const char *part, const char *key, double ipad, double lo, double hi);
MSBD_INTERNAL void MSBDDisp_DMDispPanelClose(NSString *why);
MSBD_INTERNAL void MSBDDisp_DMDispPanelStyleFollow(void);
MSBD_INTERNAL BOOL MSBDDisp_DMDispPanelEscape(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDDisp_DMDispReload(void);
MSBD_INTERNAL NSArray<UIScreen *> *MSBDDisp_DMDispScreens(void);
MSBD_INTERNAL void MSBDDisp_DMDispSettingsInit(void);
MSBD_INTERNAL void MSBDDisp_DMDispSettingsOpenIPad(NSString *display);
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMDispSettingsTrigger(NSString *cmd);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMDispSpikeTrigger(NSString *cmd);
#endif
MSBD_INTERNAL id MSBDDisp_DMDispValueForIdentity(id identity, const char *part, const char *key, id ipad);
MSBD_INTERNAL BOOL MSBDDisp_DMExtMenuVisible(void);
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v);
MSBD_INTERNAL void MSBDDisp_DMHideExtMenuWindows(void);
MSBD_INTERNAL BOOL MSBDDisp_DMIsExtMenuHost(UIView *host);
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTake(UIView *barItem);
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTakeHost(UIView *host);
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTakeScreen(UIScreen *tv);
MSBD_INTERNAL void MSBDDisp_DMMoreSpaceInit(void);
MSBD_INTERNAL void MSBDDisp_DMTVTurnPlan(NSString *why);
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMTVTurnTrigger(NSString *cmd);
#endif
MSBD_INTERNAL UIWindow *MSBDDisp_DMSceneLayer(UIScreen *screen, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *));
MSBD_INTERNAL UIWindow *MSBDDisp_DMSceneLayerInScene(UIWindowScene *scene, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *));
MSBD_INTERNAL UIWindowScene *MSBDDisp_DMSceneLayerSceneOf(UIScreen *screen);
MSBD_INTERNAL NSMutableArray<UIWindow *> *MSBDDisp_DMSceneLayersOf(NSString *role);
MSBD_INTERNAL BOOL (*MSBDDisp_gDMDispLayerOn_ref(void));
#if DEBUG
MSBD_INTERNAL MSBDInUseState (*MSBDDisp_gDMInUse_ref(void));
#endif
MSBD_INTERNAL NSMutableArray<UIWindow *> * __strong (*MSBDDisp_gExtMenuWindows_ref(void));
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDDisp_gExtNoticeForce_ref(void));
#endif
MSBD_INTERNAL UIWindow * __strong (*MSBDDisp_gExtNoticeWindow_ref(void));

#ifndef MSBD_DISP_MODULE_TU
#define DMBarFrontForget MSBDDisp_DMBarFrontForget
#define DMBarFrontInUseBarAction MSBDDisp_DMBarFrontInUseBarAction
#define DMBarFrontInUseFollow MSBDDisp_DMBarFrontInUseFollow
#if DEBUG
#define DMBarFrontInUseIdentity MSBDDisp_DMBarFrontInUseIdentity
#endif
#define DMBarFrontInUseKeepsKeys MSBDDisp_DMBarFrontInUseKeepsKeys
#define DMBarFrontInUseStage MSBDDisp_DMBarFrontInUseStage
#define DMBarFrontInUseUser MSBDDisp_DMBarFrontInUseUser
#define DMBarFrontLightTap MSBDDisp_DMBarFrontLightTap
#define DMBarFrontMinimize MSBDDisp_DMBarFrontMinimize
#define DMBarFrontOfTitle MSBDDisp_DMBarFrontOfTitle
#define DMBarFrontOn MSBDDisp_DMBarFrontOn
#define DMBarFrontSkipped MSBDDisp_DMBarFrontSkipped
#define DMBarFrontTV MSBDDisp_DMBarFrontTV
#define DMBarFrontTVFills MSBDDisp_DMBarFrontTVFills
#define DMBarFrontTVForeign MSBDDisp_DMBarFrontTVForeign
#define DMBarFrontTVBeside MSBDDisp_DMBarFrontTVBeside
#define DMBarFrontTVLight MSBDDisp_DMBarFrontTVLight
#define DMBarFrontTVLeaveFirst MSBDDisp_DMBarFrontTVLeaveFirst
#define DMBarFrontWhenActive MSBDDisp_DMBarFrontWhenActive
#define DMBarFrontsSig MSBDDisp_DMBarFrontsSig
#define DMCheckExtDisplayNotice MSBDDisp_DMCheckExtDisplayNotice
#if DEBUG
#define DMDSBarHTrace MSBDDisp_DMDSBarHTrace
#endif
#define DMDispBool MSBDDisp_DMDispBool
#define DMDispBoolForIdentity MSBDDisp_DMDispBoolForIdentity
#define DMDispDesktopScreen MSBDDisp_DMDispDesktopScreen
#define DMDispInit MSBDDisp_DMDispInit
#define DMDisplayPresentInit MSBDDisp_DMDisplayPresentInit
#define DMDispKeyOfScreen MSBDDisp_DMDispKeyOfScreen
#define DMDispMenuOpen MSBDDisp_DMDispMenuOpen
#define DMDispMenuWanted MSBDDisp_DMDispMenuWanted
#define DMDispNumForKey MSBDDisp_DMDispNumForKey
#define DMDispPanelClose MSBDDisp_DMDispPanelClose
#define DMDispPanelStyleFollow MSBDDisp_DMDispPanelStyleFollow
#define DMDispPanelEscape MSBDDisp_DMDispPanelEscape
#define DMDispReload MSBDDisp_DMDispReload
#define DMDispScreens MSBDDisp_DMDispScreens
#define DMDispSettingsInit MSBDDisp_DMDispSettingsInit
#define DMDispSettingsOpenIPad MSBDDisp_DMDispSettingsOpenIPad
#if DEBUG
#define DMDispSettingsTrigger MSBDDisp_DMDispSettingsTrigger
#endif
#if DEBUG
#define DMDispSpikeTrigger MSBDDisp_DMDispSpikeTrigger
#endif
#define DMDispValueForIdentity MSBDDisp_DMDispValueForIdentity
#define DMExtMenuVisible MSBDDisp_DMExtMenuVisible
#define DMExternalScreenOf MSBDDisp_DMExternalScreenOf
#define DMHideExtMenuWindows MSBDDisp_DMHideExtMenuWindows
#define DMIsExtMenuHost MSBDDisp_DMIsExtMenuHost
#define DMMenuSizeTake MSBDDisp_DMMenuSizeTake
#define DMMenuSizeTakeHost MSBDDisp_DMMenuSizeTakeHost
#define DMMenuSizeTakeScreen MSBDDisp_DMMenuSizeTakeScreen
#define DMMoreSpaceInit MSBDDisp_DMMoreSpaceInit
#define DMTVTurnPlan MSBDDisp_DMTVTurnPlan
#if DEBUG
#define DMTVTurnTrigger MSBDDisp_DMTVTurnTrigger
#endif
#define DMSceneLayer MSBDDisp_DMSceneLayer
#define DMSceneLayerInScene MSBDDisp_DMSceneLayerInScene
#define DMSceneLayerSceneOf MSBDDisp_DMSceneLayerSceneOf
#define DMSceneLayersOf MSBDDisp_DMSceneLayersOf
#define gDMDispLayerOn (*MSBDDisp_gDMDispLayerOn_ref())
#if DEBUG
#define gDMInUse (*MSBDDisp_gDMInUse_ref())
#endif
#define gExtMenuWindows (*MSBDDisp_gExtMenuWindows_ref())
#if DEBUG
#define gExtNoticeForce (*MSBDDisp_gExtNoticeForce_ref())
#endif
#define gExtNoticeWindow (*MSBDDisp_gExtNoticeWindow_ref())
#endif
