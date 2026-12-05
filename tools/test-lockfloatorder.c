// test-lockfloatorder.c -- Mac C11 logic and sequence tests for common/MacLockFloatOrder.h:
//  1. Cold Lock Screen wake: CoverSheet unhides the floating layer before our async backdrop arrives;
//  2. Warm-cache Lock Screen wakes (10 consecutive cycles): our backdrop loads synchronously inside -viewWillAppear: while
//     SBCoverSheetPresentationManager.wallpaperFloatingLayerHidden is still true, then CoverSheet calls -setWallpaperFloatingLayerHidden:NO
//     50-150 ms later -> our hook records sbHidden = false, keeps the floating layer hidden without a single visible frame, and restores cleanly;
//  3. Out-of-band unhide recovery: if pm ever became false without going through -setWallpaperFloatingLayerHidden:, the next MLFloatWantHide
//     (layout or wake) re-hides it and refreshes the depth check;
//  4. Live setting switch off (Blurred -> Wallpaper while locked after a warm wake): restores SpringBoard's underlying false so the poster's depth
//     effect comes back immediately;
//  5. CoverSheet hiding the floating layer itself while our backdrop is up (Today / Camera / modal): sbHidden tracks true, no redundant depth check,
//     and give-back leaves pm true;
//  6. Re-entrancy (inOurSet), dismissal guard, null safety, and review finding 13 (never overwriting a non-our false at give-back).
#include <stdio.h>
#include <string.h>
#include LOCKFLOAT_HEADER

static int gChecks = 0, gFails = 0;
#define CHECK(cond, ...) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } \
} while (0)

// Models SBCoverSheetPresentationManager's real setter: early-returns if _wallpaperFloatingLayerHidden == hidden,
// else stores _wallpaperFloatingLayerHidden = hidden and updates the CoverSheet floating-layer replica's visibility.
typedef struct {
    bool ivarHidden;
    bool replicaDrawn;
    int overlayUpdates;
    bool hookInstalled;
    bool dismissing;
    int depthCheckRefreshes;
    MLFloatState fl;
} FakeCoverSheet;

static void FakePMRawSet(FakeCoverSheet *cs, bool hidden) {
    if (cs->ivarHidden == hidden) return;
    cs->ivarHidden = hidden;
    cs->replicaDrawn = !hidden;
    cs->overlayUpdates++;
}

static void FakeSendSetHidden(FakeCoverSheet *cs, bool hidden) {
    if (!cs->hookInstalled) {
        FakePMRawSet(cs, hidden);
        return;
    }
    bool pass = hidden;
    bool held = MLFloatOnSBSet(&cs->fl, cs->dismissing, hidden, &pass);
    FakePMRawSet(cs, pass);
    if (held) cs->depthCheckRefreshes++;
}

static void FakeOurFloatLayer(FakeCoverSheet *cs, bool hide) {
    if (hide) {
        bool needCall = false;
        if (!MLFloatWantHide(&cs->fl, cs->dismissing, cs->ivarHidden, &needCall)) return;
        if (needCall) {
            cs->fl.inOurSet = true;
            FakeSendSetHidden(cs, true);
            cs->fl.inOurSet = false;
        }
        cs->depthCheckRefreshes++;
    } else {
        bool restore = false, needCall = false;
        if (!MLFloatGiveBack(&cs->fl, cs->ivarHidden, &restore, &needCall)) return;
        if (needCall) {
            cs->fl.inOurSet = true;
            FakeSendSetHidden(cs, restore);
            cs->fl.inOurSet = false;
        }
    }
}

static void FakeInitUnlocked(FakeCoverSheet *cs, bool hookInstalled) {
    memset(cs, 0, sizeof(*cs));
    cs->ivarHidden = true;       // unlocked: Lock Screen floating layer is hidden
    cs->replicaDrawn = false;
    cs->hookInstalled = hookInstalled;
}

int main(void) {
    // 1. Cold wake: CoverSheet unhides floating layer first (+80 ms), async blur arrives (+170 ms)
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, true);
        // CoverSheet transition unhides floating layer before our async blur finishes
        FakeSendSetHidden(&cs, false);
        CHECK(!cs.ivarHidden && cs.replicaDrawn, "cold wake pre-blur: CoverSheet unhid floating layer");
        // Async blur finishes -> MLLayoutCoverParts -> MLFloatLayer(true)
        FakeOurFloatLayer(&cs, true);
        CHECK(cs.fl.oursHidden && !cs.fl.sbHidden && !cs.fl.inOurSet, "cold wake: oursHidden=1, sbHidden=0, inOurSet=0");
        CHECK(cs.ivarHidden && !cs.replicaDrawn && cs.depthCheckRefreshes == 1, "cold wake: floating layer hidden, replica not drawn");
        // Repeated layout pass while already hidden is a no-op
        int prevUpdates = cs.overlayUpdates, prevRefreshes = cs.depthCheckRefreshes;
        FakeOurFloatLayer(&cs, true);
        CHECK(cs.overlayUpdates == prevUpdates && cs.depthCheckRefreshes == prevRefreshes, "cold wake steady layout: zero extra calls or refreshes");
        // Unlock: viewWillDisappear sets dismissing=true, gives back (restores false), then CoverSheet dismissal sets true
        cs.dismissing = true;
        FakeOurFloatLayer(&cs, false);
        CHECK(!cs.fl.oursHidden && !cs.ivarHidden && cs.replicaDrawn, "cold wake dismissal start: restored false cleanly");
        FakeSendSetHidden(&cs, true);
        cs.dismissing = false;
        CHECK(cs.ivarHidden && !cs.replicaDrawn, "cold wake unlocked end: back to unlocked hidden state");
    }

    // 2. Warm-cache wakes: 10 consecutive lock -> sync load in viewWillAppear -> CoverSheet unhide -> depth check -> unlock cycles
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, true);
        for (int w = 1; w <= 10; w++) {
            int updatesAtStart = cs.overlayUpdates;
            // t = 0 ms: viewWillAppear loads cached PNG synchronously while ivarHidden is still true!
            FakeOurFloatLayer(&cs, true);
            CHECK(cs.fl.oursHidden && cs.fl.sbHidden && cs.ivarHidden && !cs.replicaDrawn,
                  "warm wake %d at viewWillAppear: oursHidden=1, initial sbHidden=1, replica not drawn", w);
            // t = +80 ms: CoverSheet presentation calls setWallpaperFloatingLayerHidden:NO
            int refBefore = cs.depthCheckRefreshes;
            FakeSendSetHidden(&cs, false);
            CHECK(cs.fl.oursHidden && !cs.fl.sbHidden, "warm wake %d after CoverSheet unhide: oursHidden=1, sbHidden updated to 0", w);
            CHECK(cs.ivarHidden && !cs.replicaDrawn, "warm wake %d: floating layer stayed hidden (0 drawn frames)", w);
            CHECK(cs.overlayUpdates == updatesAtStart, "warm wake %d: setter early-returned without unhiding overlay", w);
            CHECK(cs.depthCheckRefreshes == refBefore + 1, "warm wake %d: depth check refreshed after CoverSheet unhide", w);
            // t = +120 ms: viewDidAppear / layoutSubviews runs again -> no-op
            FakeOurFloatLayer(&cs, true);
            CHECK(cs.ivarHidden && !cs.replicaDrawn && cs.fl.oursHidden, "warm wake %d at viewDidAppear: still hidden", w);
            // Screen-off -> screen-on wake while staying locked, where CoverSheet asks setWallpaperFloatingLayerHidden:NO again
            FakeSendSetHidden(&cs, false);
            FakeOurFloatLayer(&cs, true);
            CHECK(cs.ivarHidden && !cs.replicaDrawn && cs.fl.oursHidden && !cs.fl.sbHidden,
                  "warm wake %d screen-on re-wake: still hidden", w);
            // Unlock
            cs.dismissing = true;
            FakeOurFloatLayer(&cs, false);
            CHECK(!cs.fl.oursHidden && !cs.ivarHidden && cs.replicaDrawn, "warm wake %d unlock start: depth effect given back (0)", w);
            FakeSendSetHidden(&cs, true);
            cs.dismissing = false;
            CHECK(cs.ivarHidden && !cs.replicaDrawn, "warm wake %d unlock complete: back to unlocked state", w);
        }
    }

    // 3. Out-of-band unhide recovery (e.g. without MLFloatWatch hook, layout / wake repairs our hold)
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, false);
        FakeOurFloatLayer(&cs, true);
        CHECK(cs.fl.oursHidden && cs.fl.sbHidden, "fallback path initial hold");
        // CoverSheet unhides without MLFloatWatch
        FakeSendSetHidden(&cs, false);
        CHECK(!cs.ivarHidden && cs.replicaDrawn, "without hook: CoverSheet unhid replica");
        // Next layout / viewDidAppear / MLWake calls MLFloatLayer(true) -> repairs hold!
        int refBefore = cs.depthCheckRefreshes;
        FakeOurFloatLayer(&cs, true);
        CHECK(cs.ivarHidden && !cs.replicaDrawn && cs.fl.oursHidden && !cs.fl.sbHidden && cs.depthCheckRefreshes == refBefore + 1,
              "fallback path repair: MLFloatWantHide re-hid floating layer and updated sbHidden=0");
    }

    // 4. Live setting switch off (Blurred -> Wallpaper while on the Lock Screen after a warm wake)
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, true);
        FakeOurFloatLayer(&cs, true);       // viewWillAppear warm load (ivarHidden was true)
        FakeSendSetHidden(&cs, false);      // CoverSheet presentation wanted floating layer visible
        // User switches Background from Blurred to Wallpaper while Lock Screen is shown (not dismissing)
        FakeOurFloatLayer(&cs, false);
        CHECK(!cs.fl.oursHidden && !cs.ivarHidden && cs.replicaDrawn,
              "live switch to Wallpaper after warm wake: floating layer restored to visible immediately");
    }

    // 5. CoverSheet hides floating layer itself while our backdrop is up (Today view / Camera / modal)
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, true);
        FakeOurFloatLayer(&cs, true);
        FakeSendSetHidden(&cs, false);      // main page: CoverSheet wanted visible
        int refBefore = cs.depthCheckRefreshes;
        FakeSendSetHidden(&cs, true);       // swipe to Today: CoverSheet itself wants hidden
        CHECK(cs.fl.oursHidden && cs.fl.sbHidden && cs.ivarHidden && cs.depthCheckRefreshes == refBefore,
              "CoverSheet own hide while backdrop up: sbHidden=1 recorded, no redundant depth check");
        // Backdrop dropped while on Today -> give-back leaves ivarHidden == true!
        FakeOurFloatLayer(&cs, false);
        CHECK(!cs.fl.oursHidden && cs.ivarHidden && !cs.replicaDrawn,
              "give-back while CoverSheet wants hidden: leaves floating layer hidden");
    }

    // 6. Dismissal guard, re-entrancy, double give-back, null guards, and review finding 13
    {
        FakeCoverSheet cs;
        FakeInitUnlocked(&cs, true);
        cs.dismissing = true;
        FakeOurFloatLayer(&cs, true);
        CHECK(!cs.fl.oursHidden, "dismissing=1: MLFloatWantHide refuses to claim hold");
        FakeSendSetHidden(&cs, false);
        CHECK(!cs.ivarHidden && cs.replicaDrawn, "dismissing=1: MLFloatOnSBSet never blocks CoverSheet");

        cs.dismissing = false;
        FakeOurFloatLayer(&cs, true);       // ivarHidden was false -> now true, sbHidden=false
        // Simulate external reset to false before give-back (review finding 13): when sbHidden was true, do not overwrite false with true
        cs.fl.sbHidden = true;
        cs.ivarHidden = false;
        bool restore = false, needCall = true;
        CHECK(MLFloatGiveBack(&cs.fl, cs.ivarHidden, &restore, &needCall) && restore && !needCall,
              "review finding 13: when pm is already false and sbHidden was true, needCall is false");
        CHECK(!MLFloatGiveBack(&cs.fl, true, &restore, &needCall) && !needCall, "idempotent second give-back returns false");

        bool dummy = true;
        CHECK(!MLFloatWantHide(NULL, false, false, &dummy) && !dummy, "NULL state safe in MLFloatWantHide");
        CHECK(!MLFloatOnSBSet(NULL, false, false, &dummy) && !dummy, "NULL state safe in MLFloatOnSBSet");
        CHECK(!MLFloatGiveBack(NULL, true, &restore, &needCall) && !restore && !needCall, "NULL state safe in MLFloatGiveBack");
    }

    printf("test-lockfloatorder: %d/%d checks passed\n", gChecks - gFails, gChecks);
    return gFails ? 1 : 0;
}
