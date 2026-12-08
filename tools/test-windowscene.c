/* test-windowscene.c -- pure C logic and replay tests for common/WindowSceneRule.h (1.8.9.6). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../common/WindowSceneRule.h"

static int gFails = 0;
static int gQuiet = 0;

static void check(int cond, const char *what) {
    if (cond) {
        if (!gQuiet) printf("PASS  %s\n", what);
    } else {
        printf("FAIL  %s\n", what);
        gFails++;
    }
}

int main(int argc, char **argv) {
    gQuiet = (argc > 1 && strcmp(argv[1], "q") == 0);

#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    /* 1. Active stage rule (closing / removing stages never shadow a live replacement window). */
    check(MSBDStageIsLiveWindow(0, 0, 0, 0) == 0, "no stage -> not a live window");
    check(MSBDStageIsLiveWindow(1, 0, 0, 0) == 1, "active stage -> live window");
    check(MSBDStageIsLiveWindow(1, 1, 0, 0) == 0, "kStageClosingKey set (green / close) -> not live");
    check(MSBDStageIsLiveWindow(1, 0, 1, 0) == 0, "Aerial _isClosing ivar set -> not live");
    check(MSBDStageIsLiveWindow(1, 0, 0, 1) == 0, "Aerial _isRemovingStage ivar set -> not live");

    /* 2. Hosted presentation view usability. */
    check(MSBDHostedViewSceneUsable(1, 1, 0, 0) == 1, "live scene in live _UIScenePresentationView -> usable");
    check(MSBDHostedViewSceneUsable(0, 1, 0, 0) == 0, "scene of another bundle -> not usable");
    check(MSBDHostedViewSceneUsable(1, 0, 0, 0) == 0, "invalidated or exited scene -> not usable");
    check(MSBDHostedViewSceneUsable(1, 1, 1, 0) == 0, "invalidated _UIScenePresentationView (_invalidated=1) -> not usable");
    check(MSBDHostedViewSceneUsable(1, 1, 0, 1) == 0, "invalidated _UIScenePresenter (isInvalidated=1) -> not usable");

    /* 3. Scene identity & FrontBoard replacement rule (both 1.8.9.4 F-6 and 1.8.9.5 RC 1 0b2de40c). */
    const char *pref = "sceneID:com.apple.Preferences-default";
    const char *pref2 = "sceneID:com.apple.Preferences-default2";
    const char *mapsA = "sceneID:com.apple.Maps-B86633D9EBA7";
    const char *mapsB = "sceneID:com.apple.Maps-253ED59B";

    check(MSBDIsWindowsScene(0, 0, 1, -1, pref, NULL) == 1, "window scene not attached yet + scene is current -> counts as window scene");
    check(MSBDIsWindowsScene(0, 0, -1, -1, pref, NULL) == 1, "window scene unknown + manager unknown -> counts as window scene");
    check(MSBDIsWindowsScene(0, 0, 0, -1, pref, NULL) == 0, "window scene not attached yet + scene is superseded in FBSceneManager -> let go");

    check(MSBDIsWindowsScene(1, 1, 1, 1, pref, pref) == 1, "same live current FBScene object -> is window scene");
    check(MSBDIsWindowsScene(1, 1, -1, -1, pref, pref) == 1, "same live FBScene object (manager unknown) -> is window scene");
    check(MSBDIsWindowsScene(1, 1, 0, 0, pref, pref) == 0, "same object but superseded in FBSceneManager by a newer FBScene -> let go");

    /* 1.8.9.4 F-6 bug: window still references superseded P_old while FrontBoard's current scene is P_new. */
    check(MSBDIsWindowsScene(1, 0, 1, 0, pref, pref) == 1, "F-6 fix: P_new is FBSceneManager current while stage still held superseded P_old -> P_new IS window scene");
    check(MSBDIsWindowsScene(1, 0, -1, 0, pref, pref) == 1, "stage scene known superseded (0) + incoming not superseded -> counts as window scene");
    check(MSBDIsWindowsScene(1, 0, 1, -1, pref, pref) == 1, "incoming confirmed current (1) while stage scene manager state unknown -> counts as window scene");

    /* 1.8.9.5 RC 1 (0b2de40c) regression: stage ALREADY hosts current P_new, SpringBoard updates superseded P_old. */
    check(MSBDIsWindowsScene(1, 0, 0, 1, pref, pref) == 0, "RC 1 fix: stage hosts current P_new, superseded P_old arrives with same identifier -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, -1, 1, pref, pref) == 0, "RC 1 fix: stage hosts current P_new (1), duplicate object arrives -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, -1, -1, pref, pref) == 0, "RC 1 fix: unverified duplicate object against live hosted stageScene -> NOT window scene");

    /* Multi-scene apps (2026-09-25 rule) and malformed identifiers. */
    check(MSBDIsWindowsScene(1, 0, 1, 1, mapsB, mapsA) == 0, "multi-scene app (Maps extra scene with different identifier) -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, 1, 0, pref2, pref) == 0, "prefix-colliding identifier (-default2 vs -default) -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, 1, 0, NULL, pref) == 0, "NULL incoming identifier -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, 1, 0, pref, NULL) == 0, "NULL window identifier -> NOT window scene");
    check(MSBDIsWindowsScene(1, 0, 1, 0, "", "") == 0, "empty identifiers -> NOT window scene");

    /* 4. Background veto transition rule. */
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 0, 1, 1) == 1, "SpringBoard transition (ctx=1) sending live window scene to background -> VETO");
    check(MSBDShouldVetoWindowBackground(1, 0, 0, 1, 0, 1, 0, 1, 1) == 1, "SpringBoard transition (ctx=1, pre-updated current=0) on live window scene -> VETO");
    check(MSBDShouldVetoWindowBackground(0, 1, 0, 1, 0, 1, 0, 1, 1) == 1, "SBSuspendedWorkspaceTransaction retry (ctx=0, current=1 -> incoming=0) -> VETO");
    check(MSBDShouldVetoWindowBackground(0, 0, 0, 1, 0, 1, 0, 1, 1) == 0, "Aerial forceBackgrounded:NO on already-backgrounded scene (ctx=0, current=0, incoming=0) -> NO VETO");
    check(MSBDShouldVetoWindowBackground(1, 1, 1, 1, 0, 1, 0, 1, 1) == 0, "incoming already foreground -> no veto edit");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 0, 0, 1, 0, 1, 1) == 0, "screen locked or off -> no veto");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 1, 1, 0, 1, 1) == 0, "full-frame close guard active -> no veto");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 0, 0, 1, 1) == 0, "stage closing (_isClosing / kStageClosingKey) -> no veto");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 1, 1, 1) == 0, "stage minimized -> no veto");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 0, 0, 1) == 0, "scene ending -> no veto");
    check(MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 0, 1, 0) == 0, "not window scene (extra or superseded) -> no veto");

    /* 5. Unwanted-foreground hold-back rule. */
    check(MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 1, 1) == 0, "Aerial setForeground:YES (ctx=0) on window's live current scene -> allowed");
    check(MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 1, 0) == 1, "context-less foreground on extra or superseded scene -> HELD BACK");
    check(MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 0, 1) == 1, "context-less foreground on ending scene -> HELD BACK");
    check(MSBDShouldHoldBackWindowForeground(1, 0, 1, 1, 1, 0) == 0, "SpringBoard transition (ctx=1) -> never held back");
    check(MSBDShouldHoldBackWindowForeground(0, 1, 1, 1, 1, 0) == 0, "scene already foreground -> never held back");
    check(MSBDShouldHoldBackWindowForeground(0, 0, 1, 0, 1, 0) == 0, "app has no window -> never held back");

    /* 6. End-to-end round-trip replays. */
    {
        /* Replay A (1.8.9.4's background watchdog): stage still points at superseded P_old while P_new is FBSceneManager's current scene. */
        int pNewIsWin = MSBDIsWindowsScene(1, 0, 1, 0, pref, pref);
        int sbBgVetoed = MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 0, 1, pNewIsWin);
        int aerialWakeHeld = MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 1, pNewIsWin);
        check(pNewIsWin == 1 && sbBgVetoed == 1 && aerialWakeHeld == 0,
              "Replay A (1.8.9.4's background watchdog): P_new stays foreground and Aerial's foreground restore is never trapped");
    }
    {
        /* Replay B (a later 1.8.9.5 candidate): stage hosts current P_new; SpringBoard deactivates P_old; Aerial runs forceBackgrounded:NO then setForeground:YES on P_new. */
        int pOldIsWin = MSBDIsWindowsScene(1, 0, 0, 1, pref, pref);
        int pOldVetoed = MSBDShouldVetoWindowBackground(1, 1, 0, 1, 0, 1, 0, 1, pOldIsWin);
        int pOldHeldBack = MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 1, pOldIsWin);
        int pNewIsWin = MSBDIsWindowsScene(1, 1, 1, 1, pref, pref);
        int forceBgNoVetoed = MSBDShouldVetoWindowBackground(0, 0, 0, 1, 0, 1, 0, 1, pNewIsWin);
        int setFgYesHeld = MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, 1, pNewIsWin);
        check(pOldIsWin == 0 && pOldVetoed == 0 && pOldHeldBack == 1 &&
              pNewIsWin == 1 && forceBgNoVetoed == 0 && setFgYesHeld == 0,
              "Replay B (a later 1.8.9.5 candidate): superseded P_old deactivates cleanly, Aerial forceBackgrounded:NO passes untouched, P_new wakes cleanly");
    }
#else
    /* Hold switch = 0: exact 1.8.9.5.1 baseline behavior. */
    check(MSBDStageIsLiveWindow(1, 0, 1, 1) == 1, "HELD=0: engine _isClosing/_isRemovingStage ignored as in 1.8.9.5.1");
    check(MSBDStageIsLiveWindow(1, 1, 0, 0) == 0, "HELD=0: kStageClosingKey still marks stage not live");
    check(MSBDHostedViewSceneUsable(1, 0, 1, 1) == 1, "HELD=0: hosted view check reduces to bundle match");
    check(MSBDIsWindowsScene(0, 0, 0, 0, "sceneID:a-1", NULL) == 1, "HELD=0: unknown window scene -> 1");
    check(MSBDIsWindowsScene(1, 1, 0, 0, "sceneID:a-1", "sceneID:a-1") == 1, "HELD=0: same object -> 1");
    check(MSBDIsWindowsScene(1, 0, 1, 0, "sceneID:a-1", "sceneID:a-1") == 0, "HELD=0: different objects -> 0 (object-only baseline)");
    check(MSBDShouldVetoWindowBackground(0, 0, 0, 1, 0, 1, 0, 1, 1) == 1, "HELD=0: 3-arg veto ignores ctx/currentFg as in 1.8.9.5.1");
#endif

    return gFails ? 1 : 0;
}
