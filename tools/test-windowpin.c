// test-windowpin.c -- Pure-C logic tests for WindowPin.h (1.8.9.2).
// Covers T1 (eligibility), T2 (multi-pin z-order + independent active keyboard focus),
// T3 (minimize retention vs close/quit/fullscreen auto-unpin + App Switcher env reset),
// T4 (per-display & Mac Switcher desktop isolation), and T5 (native window layer cutout math).
#include <stdio.h>
#include <string.h>
#include "../common/WindowPin.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

int main(void) {
    // T1: Eligibility
    CHECK(MSBDPinCanPin(1, 0, 0, 0) == 1, "T1a: normal windowed app can be pinned");
    CHECK(MSBDPinCanPin(1, 1, 0, 0) == 0, "T1b: full-screen app cannot be pinned");
    CHECK(MSBDPinCanPin(0, 0, 0, 0) == 0, "T1c: empty Home Screen cannot be pinned");
    CHECK(MSBDPinCanPin(1, 0, 1, 0) == 0, "T1d: minimized window cannot be newly pinned");
    CHECK(MSBDPinCanPin(1, 0, 0, 1) == 0, "T1e: Guided Access blocks pinning");

    // T2: Z-order partition & independent keyboard focus with multiple pinned windows
    MSBDPinState st;
    MSBDPinInit(&st);
    CHECK(MSBDPinToggle(&st, "scene:A", 0, 0, 1, 0, 0, 0) == 1, "T2a: pin window A");
    CHECK(MSBDPinIsPinned(&st, "scene:A") == 1, "T2b: A is pinned");

    // Suppose user clicks unpinned C: focus order back-to-front is [B, A, C] (C is newest/focused!)
    const char *in1[3] = { "scene:B", "scene:A", "scene:C" };
    const char *vis1[3] = { NULL, NULL, NULL };
    const char *focus1 = NULL;
    MSBDPinPartitionOrder(&st, in1, 3, 0, 0, vis1, &focus1);
    CHECK(focus1 && strcmp(focus1, "scene:C") == 0, "T2c: clicking C behind pinned A gives C active keyboard focus");
    CHECK(strcmp(vis1[0], "scene:B") == 0 && strcmp(vis1[1], "scene:C") == 0 && strcmp(vis1[2], "scene:A") == 0,
          "T2d: visual z-order keeps pinned A on top [B, C, A] while C is above B");

    // Now pin B as well -> [C, A, B] visually!
    CHECK(MSBDPinToggle(&st, "scene:B", 0, 0, 1, 0, 0, 0) == 1, "T2e: pin second window B");
    const char *in2[3] = { "scene:A", "scene:C", "scene:B" };
    MSBDPinPartitionOrder(&st, in2, 3, 0, 0, vis1, &focus1);
    CHECK(strcmp(vis1[0], "scene:C") == 0 && strcmp(vis1[1], "scene:A") == 0 && strcmp(vis1[2], "scene:B") == 0,
          "T2f: multi-pin visual order [C, A, B]");

    // Click A -> touch bumps A above B among pinned windows, focus becomes A
    MSBDPinTouch(&st, "scene:A");
    const char *in3[3] = { "scene:C", "scene:B", "scene:A" };
    MSBDPinPartitionOrder(&st, in3, 3, 0, 0, vis1, &focus1);
    CHECK(strcmp(focus1, "scene:A") == 0 && strcmp(vis1[1], "scene:B") == 0 && strcmp(vis1[2], "scene:A") == 0,
          "T2g: clicking pinned A raises A above pinned B");

    // Unpin A -> B stays pinned on top!
    CHECK(MSBDPinToggle(&st, "scene:A", 0, 0, 1, 0, 0, 0) == 0, "T2h: toggle A unpins A");
    MSBDPinPartitionOrder(&st, in3, 3, 0, 0, vis1, &focus1);
    CHECK(MSBDPinIsPinned(&st, "scene:A") == 0 && MSBDPinIsPinned(&st, "scene:B") == 1 && strcmp(vis1[2], "scene:B") == 0,
          "T2i: unpinning A leaves B pinned at top");

    // T3: Minimize keeps pin; full-screen / close / quit clears pin; Stage Manager zPosition NEVER exceeds 0
    MSBDPinOnLifecycle(&st, "scene:B", 0, 0, 1 /* didMinimize */);
    CHECK(MSBDPinIsPinned(&st, "scene:B") == 1, "T3a: minimizing a pinned window remembers its pin for Dock restore");
    CHECK(MSBDPinStageManagerZPosition(&st, "scene:B", 0, 0, 3) == 0.0, "T3b: env==3 keeps zPosition == 0.0 (never behind perspective camera)");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:B", 0, 0, 3) >= 1, "T3b2: env==3 gives positive Stage Manager pin rank for subview bring-to-front");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:B", 0, 0, 2) == 0 && MSBDPinStageManagerZPosition(&st, "scene:B", 0, 0, 2) == 0.0,
          "T3c: App Switcher env==2 resets pin rank & zPosition to 0");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:B", 0, 0, 1) == 0 && MSBDPinStageManagerZPosition(&st, "scene:B", 0, 0, 1) == 0.0,
          "T3d: Home Screen env==1 resets pin rank & zPosition to 0");
    CHECK(MSBDPinSafeStagePlaneZ(0.0, -0.0005) == 0.0 && MSBDPinSafeStagePlaneZ(5010.0, -0.0005) == 0.0 && MSBDPinSafeStagePlaneZ(-2.0, -0.0005) == -2.0,
          "T3d2: MSBDPinSafeStagePlaneZ clamps positive/out-of-range z under perspective m34 < 0");

    MSBDPinOnLifecycle(&st, "scene:B", 0, 1 /* didEnterFullScreen */, 0);
    CHECK(MSBDPinIsPinned(&st, "scene:B") == 0, "T3e: entering full-screen auto-unpins window");

    MSBDPinAdd(&st, "app:com.apple.calculator", 0, 0);
    MSBDPinRemoveForBundle(&st, "com.apple.calculator");
    CHECK(MSBDPinIsPinned(&st, "app:com.apple.calculator") == 0, "T3f: app quit/close prunes matching pinned key");

    // T6: Exact bundle boundary matching (SHOULD-FIX-7: closing com.foo.app must NEVER unpin com.foo.app.pro or native:*)
    MSBDPinInit(&st);
    MSBDPinAdd(&st, "stage:com.foo.app", 0, 0);
    MSBDPinAdd(&st, "com.foo.app|sceneID:com.foo.app-default", 0, 0);
    MSBDPinAdd(&st, "scene:com.foo.app:win2", 0, 0);
    MSBDPinAdd(&st, "stage:com.foo.app.pro", 0, 0);
    MSBDPinAdd(&st, "com.foo.app2|sceneID:com.foo.app2-default", 0, 0);
    MSBDPinAdd(&st, "native:0x100200", 0, 0);
    CHECK(MSBDPinRemoveForBundle(&st, "com.foo.app") == 3, "T6a: closing com.foo.app removes all 3 of its window/stage keys");
    CHECK(MSBDPinIsPinned(&st, "stage:com.foo.app.pro") == 1 && MSBDPinIsPinned(&st, "com.foo.app2|sceneID:com.foo.app2-default") == 1,
          "T6b: sibling prefix bundles (com.foo.app.pro, com.foo.app2) remain pinned");
    CHECK(MSBDPinIsPinned(&st, "native:0x100200") == 1, "T6c: native session pin key unaffected by app close");

    // T4: Per-display & per-desktop isolation
    MSBDPinInit(&st);
    MSBDPinAdd(&st, "scene:safari-ext", 1 /* external display */, 0);
    MSBDPinAdd(&st, "scene:notes-d0", 0 /* built-in */, 0 /* Desktop 1 */);
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:notes-d0", 0, 0, 3) >= 1 && MSBDPinStageManagerZPosition(&st, "scene:notes-d0", 0, 0, 3) == 0.0,
          "T4a: Notes floats via pin rank on Desktop 0 with zPosition == 0.0");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:notes-d0", 0, 1, 3) == 0, "T4b: Notes does NOT bleed onto Desktop 1");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:safari-ext", 0, 0, 3) == 0, "T4c: external display pin isolated from built-in display");
    CHECK(MSBDPinStageManagerPinRank(&st, "scene:safari-ext", 1, 0, 3) >= 1, "T4d: external display pin active on display 1");

    // T5: NativeWindow layer cutout geometry
    MSBDPinRect finderR = { 100, 100, 600, 400 };
    MSBDPinRect pinnedCalcOverlap = { 500, 80, 260, 360 };
    MSBDPinRect pinnedCalcApart = { 750, 80, 220, 320 };
    CHECK(MSBDPinNativeLayerNeedsCutout(&finderR, 1, &pinnedCalcOverlap, 1) == 1, "T5a: overlapping Finder & pinned app needs cutout mask");
    CHECK(MSBDPinNativeLayerNeedsCutout(&finderR, 1, &pinnedCalcApart, 1) == 0, "T5b: non-overlapping Finder needs no mask (zero offscreen pass)");

    // T7: Pinned native window typing focus ownership (NEW-SHOULD-FIX-1)
    MSBDPinNativeKeyFocus kfTyping = MSBDPinDecideNativeKeyFocus(1, 0);
    CHECK(kfTyping.hostLayerTakesKey == 1 && kfTyping.keyCatcherTakesFirstResponder == 0,
          "T7a: active text view/field in pinned native window keeps hostLayer (gNativePinnedLayer) as keyWindow without gNativeKeys stealing focus");
    MSBDPinNativeKeyFocus kfPlain = MSBDPinDecideNativeKeyFocus(0, 0);
    CHECK(kfPlain.hostLayerTakesKey == 0 && kfPlain.keyCatcherTakesFirstResponder == 1,
          "T7b: non-typing native window gives keyCatcher firstResponder on gNativeLayer");
    MSBDPinNativeKeyFocus kfModal = MSBDPinDecideNativeKeyFocus(0, 1);
    CHECK(kfModal.hostLayerTakesKey == 0 && kfModal.keyCatcherTakesFirstResponder == 0,
          "T7c: modal presentedViewController prevents gNativeKeys from stealing firstResponder");

    // T8: the engines' pinned stages of one parent, ascending rank, already at the end of its subviews in that order (1.8.9.4): nothing moved
    long one[1] = { 4 };
    CHECK(MSBDPinTailInOrder(NULL, 0, 3) == 1, "T8a: no pinned stage in the parent: nothing to move");
    CHECK(MSBDPinTailInOrder(one, 1, 5) == 1, "T8b: the one pinned stage is the last subview: nothing to move");
    one[0] = 2;
    CHECK(MSBDPinTailInOrder(one, 1, 5) == 0, "T8c: the one pinned stage under another subview: brought up");
    long two[2] = { 3, 4 };
    CHECK(MSBDPinTailInOrder(two, 2, 5) == 1, "T8d: two pinned stages last, lower rank under higher: nothing to move (no swap every tick)");
    two[0] = 4; two[1] = 3;
    CHECK(MSBDPinTailInOrder(two, 2, 5) == 0, "T8e: two pinned stages last but the higher rank under the lower: put in order");
    two[0] = 1; two[1] = 4;
    CHECK(MSBDPinTailInOrder(two, 2, 5) == 0, "T8f: one of two pinned stages under an unpinned one: brought up");
    two[0] = -1; two[1] = 4;
    CHECK(MSBDPinTailInOrder(two, 2, 5) == 0, "T8g: a pinned stage not found among the subviews: not called in order");
    long three[3] = { 0, 1, 2 };
    CHECK(MSBDPinTailInOrder(three, 3, 2) == 0, "T8h: more pinned stages than subviews: not called in order");
    CHECK(MSBDPinTailInOrder(three, 3, 3) == 1, "T8i: only pinned stages, in rank order: nothing to move");

    // T9: Pinned windows kept over the Home Screen when Home Minimizes Windows runs (MSBDPinKeepsAtHome)
    MSBDPinInit(&st);
    MSBDPinAdd(&st, "stage:com.apple.mobilenotes", 0 /* built-in */, 0 /* Desktop 0 */);
    MSBDPinAdd(&st, "stage:com.apple.safari", 1 /* external TV */, 0);
#if MSBD_PIN_HOME_SHIPPED
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.mobilenotes", 0, 0, 0) == 1, "T9a: pinned on current display and desktop stays at Home");
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.mobilenotes", 0, 1, 0) == 0, "T9b: pinned on another Mac Switcher desktop is not active here");
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.safari", 0, 0, 0) == 0, "T9c: pinned on external TV display is not counted on built-in display");
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.safari", 1, 0, 0) == 1, "T9d: pinned on external display matches display 1");
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.mobilenotes", 0, 0, 1 /* pinHomeSkipped */) == 0, "T9e: crash guard skip on pinHome disables Home exemption while keeping pin");
    CHECK(MSBDPinIsPinned(&st, "stage:com.apple.mobilenotes") == 1, "T9f: pinHome skip leaves Pin Window itself intact");
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.calculator", 0, 0, 0) == 0, "T9g: unpinned window minimizes at Home");
    CHECK(MSBDPinKeepsAtHome(NULL, "stage:com.apple.mobilenotes", 0, 0, 0) == 0 && MSBDPinKeepsAtHome(&st, "", 0, 0, 0) == 0, "T9h: null/empty inputs return 0");
#else
    CHECK(MSBDPinKeepsAtHome(&st, "stage:com.apple.mobilenotes", 0, 0, 0) == 0 &&
          MSBDPinKeepsAtHome(&st, "stage:com.apple.safari", 1, 0, 0) == 0,
          "T9hold: MSBD_PIN_HOME_SHIPPED=0 disables pinned-at-Home everywhere");
#endif

    if (gFails == 0) {
        printf("PASS: test-windowpin (%d checks)\n", gChecks);
        return 0;
    }
    printf("FAIL: test-windowpin (%d/%d failed)\n", gFails, gChecks);
    return 1;
}
