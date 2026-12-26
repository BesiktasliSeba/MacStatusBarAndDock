// MSBDInputRouter.h -- the Input Router, Pointer, Shortcuts & Window API module's interface to MacStatusBarCore (Wave 2 M10: MSBDInputRouter.x).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDInput_<name>, at the end of MSBDInputRouter.x);
// in the core TU the macros below preserve the moved code's exact names.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M10)
#pragma once
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#import "MSBDDebugTriggers.h"
#include "../common/CrossPartAPI.h"
#include "../common/PointerRegion.h"
#include "../common/PointerFade.h"
#include "../common/PointerShake.h"
#include "../common/MacResizeCursor.h"
#include "../common/ModifierTap.h"
#include "../common/ChoicePage.h"
#include "../common/CustomShortcutsRule.h"
#include "../common/InputDevices.h"
#include "WindowAPIRule.h"
#include "WindowKeysRule.h"

#ifndef HIDCLIENTREF_DEFINED
#define HIDCLIENTREF_DEFINED 1
typedef void *HIDClientRef;
#endif
#ifndef HID_KEY_A
#define HID_KEY_A 0x04
#define HID_KEY_C 0x06
#define HID_KEY_F 0x09
#define HID_KEY_V 0x19
#define HID_KEY_X 0x1B
#define HID_KEY_Z 0x1D
#define HID_LEFT_SHIFT 0xE1
#define HID_LEFT_COMMAND 0xE3
#endif
@class DMPtrHoverRecognizer;
#if DEBUG
void DMPointerAnimTestReset(void);
#endif

MSBD_INTERNAL void MSBDInput_MacPointerIconsInit(void);
MSBD_INTERNAL void MSBDInput_DMCSFrontChanged(void);
MSBD_INTERNAL void MSBDInput_DMCSKeyboardTick(void);
MSBD_INTERNAL BOOL MSBDInput_DMCSRecording(void);
MSBD_INTERNAL NSString *MSBDInput_DMClipboardSummary(void);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMCustomShortcutsDebug(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDInput_DMCustomShortcutsStart(void);
MSBD_INTERNAL BOOL MSBDInput_DMDownloadsPanelTakesEsc(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDInput_DMFolderBarInstall(void);
MSBD_INTERNAL void MSBDInput_DMHomeFolderTapInstall(void);
MSBD_INTERNAL void MSBDInput_DMHookIconTap17Common(void);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMKCYoursNone(void);
#endif
MSBD_INTERNAL void MSBDInput_DMKeyPilotOpenWatch(void);
#if DEBUG
MSBD_INTERNAL uint64_t MSBDInput_DMKeyboardSenderID(void);
#endif
MSBD_INTERNAL void MSBDInput_DMNativeHooksInit(void);
MSBD_INTERNAL void MSBDInput_DMNativeLayout(DMNativeWindow *w, NSString *name);
MSBD_INTERNAL void MSBDInput_DMNativeSysGesturesInit(void);
MSBD_INTERNAL void MSBDInput_DMPointerAnimSync(BOOL macPointer, NSString *why);
MSBD_INTERNAL void MSBDInput_DMPointerBridgeStart(void);
MSBD_INTERNAL void MSBDInput_DMPointerBridgeWake(void);
MSBD_INTERNAL void MSBDInput_DMPointerPullInit(void);
MSBD_INTERNAL void MSBDInput_DMPtrHoverSeen(UIHoverGestureRecognizer *g, BOOL learn);
MSBD_INTERNAL int MSBDInput_DMPtrIPadNative(CGPoint g, CGPoint *n);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMPtrInfo(void);
#endif
MSBD_INTERNAL CFTimeInterval MSBDInput_DMPtrOtherDisplayAt(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDInput_DMPtrShakeTrigger(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDInput_DMPtrStart(void);
MSBD_INTERNAL void MSBDInput_DMQuitInstallCmdQShortcut(void);
MSBD_INTERNAL void MSBDInput_DMQuitPublishCmdQYours(void);
MSBD_INTERNAL void MSBDInput_DMKeysLetGo(void);
MSBD_INTERNAL void MSBDInput_DMRZGripDrag(CGPoint p, UIScreen *s, UIGestureRecognizerState st);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMRZInfo(void);
#endif
MSBD_INTERNAL void MSBDInput_DMScrollTurnInit(void);
#if DEBUG
MSBD_INTERNAL long MSBDInput_DMScrollTurnOverridden(id self, SEL _cmd);
#endif
MSBD_INTERNAL void MSBDInput_DMScrollTurnWindowClass(Class sub);
MSBD_INTERNAL void MSBDInput_DMSendShortcut(uint32_t usage, BOOL shift);
MSBD_INTERNAL BOOL MSBDInput_DMSpringBoardTakesCmdQPresses(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDInput_DMSysTouch(CGPoint screenPoint, DMTouchPhase phase);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMSysTouchSecondUp(CGPoint p);
#endif
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordBehindSM(NSString *key);
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordBehindView(UIView *v);
MSBD_INTERNAL void MSBDInput_DMTitleRecordEngineTo(UIView *v, CGRect to);
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopSM(NSString *smKey, CGRect wasFrame, CGRect newFrame);
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopSMLayouts(NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSValue *> *wasFrames, id stage);
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame);
MSBD_INTERNAL NSValue *MSBDInput_DMTitleRecordHeldSM(NSString *key, CGRect now);
MSBD_INTERNAL NSValue *MSBDInput_DMTitleRecordHeldView(UIView *v, CGRect now, NSString *who);
MSBD_INTERNAL void MSBDInput_DMTitleRecordMovedSM(NSString *key);
MSBD_INTERNAL void MSBDInput_DMTitleRecordMovedView(UIView *v);
MSBD_INTERNAL void MSBDInput_DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to);
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordSMAny(void);
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMAt(NSString *key, id stage, CGRect to, CGRect fill);
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMPlan(NSDictionary *plan, id stage);
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMTo(NSString *key, id stage, CGRect to);
MSBD_INTERNAL void MSBDInput_DMTitleRecordSnapSettledSM(NSString *smKey, CGRect finalWindowFrame);
MSBD_INTERNAL void MSBDInput_DMTitleRecordSnapSettledView(UIView *v, CGRect finalFrame);
MSBD_INTERNAL void MSBDInput_DMTitleRecordView(UIView *v, CGRect now, CGRect to, CGRect fill, BOOL behindDock);
MSBD_INTERNAL uint64_t MSBDInput_DMTouchscreenSenderID(void *client);
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteActive(NSString *bundleID, NSString *smKey);
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteSM(NSString *key, id stage);
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteView(UIView *v, BOOL tiledNow, CGRect now);
MSBD_INTERNAL BOOL MSBDInput_DMWinTiledEngine(CGRect f);
MSBD_INTERNAL void MSBDInput_DMTileNote(UIView *v, CGRect before, CGRect to);
MSBD_INTERNAL void MSBDInput_DMTileNoteSM(NSString *key, id stage, CGRect before, CGRect to);
MSBD_INTERNAL CGRect MSBDInput_DMTileWasBefore(UIView *v, CGRect before);
MSBD_INTERNAL CGRect MSBDInput_DMTileWasBeforeSM(NSString *key, id stage, CGRect before);
MSBD_INTERNAL NSString *MSBDInput_DMWindowAPIBusyWhyPassing(BOOL *passing);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMWindowAPITestCall(NSString *what);
#endif
MSBD_INTERNAL void MSBDInput_DMWindowKeysApply(void);
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMWindowKeysDebug(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDInput_DMWindowKeysPublish(void);
MSBD_INTERNAL BOOL (*MSBDInput_gDMPointerAttached_ref(void));
MSBD_INTERNAL BOOL (*MSBDInput_gDMPtrAnimRemoving_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDInput_gDMPtrAnyAt_ref(void));
MSBD_INTERNAL MSBDPtrRegion (*MSBDInput_gDMPtrRegion_ref(void));
#if DEBUG
MSBD_INTERNAL IMP (*MSBDInput_gDMScrollTurnOwnOverridden_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL IMP (*MSBDInput_gDMScrollTurnOwnWindowOrient_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDInput_gDMScrollTurnTestOff_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL uint32_t (*MSBDInput_gDMSysTouchExtraMask_ref(void));
#endif
MSBD_INTERNAL uint32_t (*MSBDInput_gDMSysTouchIdentity_ref(void));
MSBD_INTERNAL uint32_t (*MSBDInput_gDMSysTouchIndex_ref(void));
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDInput_gDMSysTouchNativeZero_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL uint64_t (*MSBDInput_gSysTouchSenderOverride_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL CGVector (**MSBDInput_o_DMScrollDeltaToFixed_ref(void))(id, SEL, CGVector);
#endif

#ifndef MSBD_INPUT_MODULE_TU
#define DMCSFrontChanged MSBDInput_DMCSFrontChanged
#define DMCSKeyboardTick MSBDInput_DMCSKeyboardTick
#define DMCSRecording MSBDInput_DMCSRecording
#define DMClipboardSummary MSBDInput_DMClipboardSummary
#if DEBUG
#define DMCustomShortcutsDebug MSBDInput_DMCustomShortcutsDebug
#endif
#define DMCustomShortcutsStart MSBDInput_DMCustomShortcutsStart
#define DMDownloadsPanelTakesEsc MSBDInput_DMDownloadsPanelTakesEsc
#define DMFolderBarInstall MSBDInput_DMFolderBarInstall
#define DMHomeFolderTapInstall MSBDInput_DMHomeFolderTapInstall
#define DMHookIconTap17Common MSBDInput_DMHookIconTap17Common
#if DEBUG
#define DMKCYoursNone MSBDInput_DMKCYoursNone
#endif
#define DMKeyPilotOpenWatch MSBDInput_DMKeyPilotOpenWatch
#if DEBUG
#define DMKeyboardSenderID MSBDInput_DMKeyboardSenderID
#endif
#define DMNativeHooksInit MSBDInput_DMNativeHooksInit
#define DMNativeLayout MSBDInput_DMNativeLayout
#define DMNativeSysGesturesInit MSBDInput_DMNativeSysGesturesInit
#define DMPointerAnimSync MSBDInput_DMPointerAnimSync
#define DMPointerBridgeStart MSBDInput_DMPointerBridgeStart
#define DMPointerBridgeWake MSBDInput_DMPointerBridgeWake
#define DMPointerPullInit MSBDInput_DMPointerPullInit
#define DMPtrHoverSeen MSBDInput_DMPtrHoverSeen
#define DMPtrIPadNative MSBDInput_DMPtrIPadNative
#if DEBUG
#define DMPtrInfo MSBDInput_DMPtrInfo
#endif
#define DMPtrOtherDisplayAt MSBDInput_DMPtrOtherDisplayAt
#if DEBUG
#define DMPtrShakeTrigger MSBDInput_DMPtrShakeTrigger
#endif
#define DMPtrStart MSBDInput_DMPtrStart
#define DMQuitInstallCmdQShortcut MSBDInput_DMQuitInstallCmdQShortcut
#define DMQuitPublishCmdQYours MSBDInput_DMQuitPublishCmdQYours
#define DMKeysLetGo MSBDInput_DMKeysLetGo
#define DMRZGripDrag MSBDInput_DMRZGripDrag
#if DEBUG
#define DMRZInfo MSBDInput_DMRZInfo
#endif
#define DMScrollTurnInit MSBDInput_DMScrollTurnInit
#if DEBUG
#define DMScrollTurnOverridden MSBDInput_DMScrollTurnOverridden
#endif
#define DMScrollTurnWindowClass MSBDInput_DMScrollTurnWindowClass
#define DMSendShortcut MSBDInput_DMSendShortcut
#define DMSpringBoardTakesCmdQPresses MSBDInput_DMSpringBoardTakesCmdQPresses
#define DMSysTouch MSBDInput_DMSysTouch
#if DEBUG
#define DMSysTouchN MSBDInput_DMSysTouchN
#endif
#if DEBUG
#define DMSysTouchSecondUp MSBDInput_DMSysTouchSecondUp
#endif
#define DMTitleRecordBehindSM MSBDInput_DMTitleRecordBehindSM
#define DMTitleRecordBehindView MSBDInput_DMTitleRecordBehindView
#define DMTitleRecordEngineTo MSBDInput_DMTitleRecordEngineTo
#define DMTitleRecordFollowDesktopSM MSBDInput_DMTitleRecordFollowDesktopSM
#define DMTitleRecordFollowDesktopSMLayouts MSBDInput_DMTitleRecordFollowDesktopSMLayouts
#define DMTitleRecordFollowDesktopView MSBDInput_DMTitleRecordFollowDesktopView
#define DMTitleRecordHeldSM MSBDInput_DMTitleRecordHeldSM
#define DMTitleRecordHeldView MSBDInput_DMTitleRecordHeldView
#define DMTitleRecordMovedSM MSBDInput_DMTitleRecordMovedSM
#define DMTitleRecordMovedView MSBDInput_DMTitleRecordMovedView
#define DMTitleRecordNativeTo MSBDInput_DMTitleRecordNativeTo
#define DMTitleRecordSMAny MSBDInput_DMTitleRecordSMAny
#define DMTitleRecordSMAt MSBDInput_DMTitleRecordSMAt
#define DMTitleRecordSMPlan MSBDInput_DMTitleRecordSMPlan
#define DMTitleRecordSMTo MSBDInput_DMTitleRecordSMTo
#define DMTitleRecordSnapSettledSM MSBDInput_DMTitleRecordSnapSettledSM
#define DMTitleRecordSnapSettledView MSBDInput_DMTitleRecordSnapSettledView
#define DMTitleRecordView MSBDInput_DMTitleRecordView
#define DMTouchscreenSenderID MSBDInput_DMTouchscreenSenderID
#define DMWinPrevNoteActive MSBDInput_DMWinPrevNoteActive
#define DMWinPrevNoteSM MSBDInput_DMWinPrevNoteSM
#define DMWinPrevNoteView MSBDInput_DMWinPrevNoteView
#define DMWinTiledEngine MSBDInput_DMWinTiledEngine
#define DMTileNote MSBDInput_DMTileNote
#define DMTileNoteSM MSBDInput_DMTileNoteSM
#define DMTileWasBefore MSBDInput_DMTileWasBefore
#define DMTileWasBeforeSM MSBDInput_DMTileWasBeforeSM
#define DMWindowAPIBusyWhyPassing MSBDInput_DMWindowAPIBusyWhyPassing
#if DEBUG
#define DMWindowAPITestCall MSBDInput_DMWindowAPITestCall
#endif
#define DMWindowKeysApply MSBDInput_DMWindowKeysApply
#if DEBUG
#define DMWindowKeysDebug MSBDInput_DMWindowKeysDebug
#endif
#define DMWindowKeysPublish MSBDInput_DMWindowKeysPublish
#define gDMPointerAttached (*MSBDInput_gDMPointerAttached_ref())
#define gDMPtrAnimRemoving (*MSBDInput_gDMPtrAnimRemoving_ref())
#define gDMPtrAnyAt (*MSBDInput_gDMPtrAnyAt_ref())
#define gDMPtrRegion (*MSBDInput_gDMPtrRegion_ref())
#if DEBUG
#define gDMScrollTurnOwnOverridden (*MSBDInput_gDMScrollTurnOwnOverridden_ref())
#endif
#if DEBUG
#define gDMScrollTurnOwnWindowOrient (*MSBDInput_gDMScrollTurnOwnWindowOrient_ref())
#endif
#if DEBUG
#define gDMScrollTurnTestOff (*MSBDInput_gDMScrollTurnTestOff_ref())
#endif
#if DEBUG
#define gDMSysTouchExtraMask (*MSBDInput_gDMSysTouchExtraMask_ref())
#endif
#define gDMSysTouchIdentity (*MSBDInput_gDMSysTouchIdentity_ref())
#define gDMSysTouchIndex (*MSBDInput_gDMSysTouchIndex_ref())
#if DEBUG
#define gDMSysTouchNativeZero (*MSBDInput_gDMSysTouchNativeZero_ref())
#endif
#if DEBUG
#define gSysTouchSenderOverride (*MSBDInput_gSysTouchSenderOverride_ref())
#endif
#if DEBUG
#define o_DMScrollDeltaToFixed (*MSBDInput_o_DMScrollDeltaToFixed_ref())
#endif
#endif
