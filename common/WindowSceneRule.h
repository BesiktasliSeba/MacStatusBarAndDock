/* WindowSceneRule.h -- pure C decision rules for which scene an Aerial / Zetsu / MilkyWay4 window hosts and when
 * FrontBoard scene transitions are kept in the foreground or held in the background (1.8.9.6).
 *
 * Root causes addressed:
 * 1. 1.8.9.4's background scene-update watchdog: DMStageScene cached kStageSceneKey without
 *    verifying that the scene or its _UIScenePresentationView remained valid and unreplaced, DMStageForBundle picked
 *    the oldest stage in subview order without skipping closing stages (kStageClosingKey / _isClosing /
 *    _isRemovingStage), and DMSceneIsStageScene compared pointers only (stageScene == scene). When FrontBoard
 *    replaced Settings' single scene ("sceneID:com.apple.Preferences-default") with a new FBScene object while the
 *    window still referenced the superseded one, the new current FBScene was let go to the background and every
 *    context-less foreground restore from Aerial was rewritten to background by DMHoldBackUnwantedForeground.
 * 2. 1.8.9.5 RC 1 regression (0b2de40c, reverted in 107525c3): matching scene identifiers unconditionally returned 1
 *    even for a superseded old FBScene object while the window's _UIScenePresentationView already hosted the new
 *    current FBScene (and DMKeepWindowedSettings vetoed context-less updates on scenes already in the background,
 *    such as Aerial's forceBackgrounded:NO step before setForeground:YES). Keeping the superseded FBScene foreground
 *    in a single-scene UIRequiresFullScreen app (Settings) starved the hosted FBSceneLayerManager of layers (9/9
 *    black returns on iPadOS 15).
 *
 * Hold switch: MSBD_WINDOW_SCENE_VETO_SHIPPED (1 = shipping 1.8.9.6 rule; 0 = 1.8.9.5.1 baseline).
 */
#ifndef MSBD_WINDOW_SCENE_RULE_H
#define MSBD_WINDOW_SCENE_RULE_H

#include <string.h>

#ifndef MSBD_WINDOW_SCENE_VETO_SHIPPED
#define MSBD_WINDOW_SCENE_VETO_SHIPPED 1
#endif

#if defined(__OBJC__) && !defined(MSBD_WSR_NO_ALWAYS_INLINE)
#define MSBD_WSR_FN static inline __attribute__((always_inline))
#else
#define MSBD_WSR_FN static inline
#endif

/* 1 when a window stage is active (not marked closing by us and not mid-close in Aerial). */
MSBD_WSR_FN int MSBDStageIsLiveWindow(int stageExists, int closingMark, int engineIsClosing, int engineIsRemoving) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    return stageExists && !closingMark && !engineIsClosing && !engineIsRemoving;
#else
    (void)engineIsClosing;
    (void)engineIsRemoving;
    return stageExists && !closingMark;
#endif
}

/* 1 when a scene read from a window's presentation/host view is live and hosted by a non-invalidated view. */
MSBD_WSR_FN int MSBDHostedViewSceneUsable(int sceneMatchesBundle, int sceneAlive, int viewInvalidated, int presenterInvalidated) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    return sceneMatchesBundle && sceneAlive && !viewInvalidated && !presenterInvalidated;
#else
    (void)sceneAlive;
    (void)viewInvalidated;
    (void)presenterInvalidated;
    return sceneMatchesBundle != 0;
#endif
}

/* sceneIsManagerCurrent / windowSceneIsManagerCurrent:
 *   1 = FBSceneManager -sceneWithIdentifier: returns this exact scene object;
 *   0 = FBSceneManager returns a DIFFERENT non-nil scene object for this identifier (this object was superseded);
 *  -1 = FBSceneManager could not be consulted or returned nil.
 * Returns 1 when `scene` counts as the window's own live scene, 0 when it is an extra or superseded scene. */
MSBD_WSR_FN int MSBDIsWindowsScene(int windowSceneKnown, int sameObject, int sceneIsManagerCurrent, int windowSceneIsManagerCurrent, const char *sceneID, const char *windowSceneID) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (sceneIsManagerCurrent == 0) return 0;
    if (!windowSceneKnown || sameObject) return 1;
    if (!sceneID || !windowSceneID || !sceneID[0] || strcmp(sceneID, windowSceneID) != 0) return 0;
    if (windowSceneIsManagerCurrent == 1) return 0;
    return windowSceneIsManagerCurrent == 0 || sceneIsManagerCurrent == 1;
#else
    (void)sceneIsManagerCurrent;
    (void)windowSceneIsManagerCurrent;
    (void)sceneID;
    (void)windowSceneID;
    return !windowSceneKnown || sameObject;
#endif
}

/* 1 when an incoming background settings update should be rewritten to keep the window's scene foreground. */
MSBD_WSR_FN int MSBDShouldVetoWindowBackground(int hasTransitionContext, int currentIsForeground, int incomingIsForeground, int screenOnAndUnlocked, int fullFrameGuardActive, int stageLive, int stageMinimized, int sceneAlive, int isWindowsScene) {
    if (incomingIsForeground || !screenOnAndUnlocked || fullFrameGuardActive) return 0;
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (!hasTransitionContext && !currentIsForeground) return 0;
#else
    (void)hasTransitionContext;
    (void)currentIsForeground;
#endif
    if (!stageLive || stageMinimized || !sceneAlive || !isWindowsScene) return 0;
    return 1;
}

/* 1 when a context-less foreground request on an already-backgrounded scene of a windowed app must be held back. */
MSBD_WSR_FN int MSBDShouldHoldBackWindowForeground(int hasTransitionContext, int currentIsForeground, int incomingIsForeground, int hasWindowOnAnyDesktop, int sceneAlive, int isWindowsScene) {
    if (hasTransitionContext || currentIsForeground || !incomingIsForeground || !hasWindowOnAnyDesktop) return 0;
    if (sceneAlive && isWindowsScene) return 0;
    return 1;
}

#endif
