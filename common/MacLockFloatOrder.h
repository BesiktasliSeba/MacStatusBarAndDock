// MacLockFloatOrder.h -- Lock Screen backdrop floating-layer hold and order rules on iPadOS 17 and later.
// Pure C11 (no UIKit, no Objective-C runtime), tested on the Mac by tools/test-lockfloatorder.sh.
//
// While unlocked, SBCoverSheetPresentationManager keeps wallpaperFloatingLayerHidden == true. On a warm-cache Lock Screen wake, our backdrop loads
// synchronously inside -viewWillAppear: while wallpaperFloatingLayerHidden is still true, and CoverSheet's presentation transition calls
// -setWallpaperFloatingLayerHidden:NO ~50-150 ms later to reveal the Lock Screen poster's floating layer. Without tracking SpringBoard's own wish
// separately from our hold, that later NO unhides the floating layer over our blurred backdrop and trips the depth stand-down check.
//
// State invariants:
//  - oursHidden: true while our backdrop holds the floating layer hidden (cleared at dismissal start, backdrop drop, or depth stand-down).
//  - sbHidden:   what SpringBoard itself last requested (or had before our hold), restored if needed when our hold ends.
//  - inOurSet:   true only around our own -setWallpaperFloatingLayerHidden: message send so our hook passes our own calls straight through.
#pragma once
#include <stdbool.h>

typedef struct {
    bool oursHidden;
    bool sbHidden;
    bool inOurSet;
} MLFloatState;

// Claim or repair our floating-layer hold when laying out an active backdrop.
// Returns true when our hold was newly established or re-applied after an unhide (caller runs the depth check).
static inline bool MLFloatWantHide(MLFloatState *st, bool dismissing, bool pmCurrentlyHidden, bool *outNeedCall) {
    if (outNeedCall) *outNeedCall = false;
    if (!st || dismissing) return false;
    if (!st->oursHidden) {
        st->sbHidden = pmCurrentlyHidden;
        st->oursHidden = true;
        if (outNeedCall) *outNeedCall = true;
        return true;
    }
    if (!pmCurrentlyHidden) {
        st->sbHidden = false;
        if (outNeedCall) *outNeedCall = true;
        return true;
    }
    return false;
}

// Intercept -[SBCoverSheetPresentationManager setWallpaperFloatingLayerHidden:] from SpringBoard.
// Records SpringBoard's underlying wish in sbHidden and keeps *outPassHidden == true while our hold is active.
// Returns true when SpringBoard asked to unhide (false) and our hold kept it hidden (caller refreshes the depth check).
static inline bool MLFloatOnSBSet(MLFloatState *st, bool dismissing, bool requestedHidden, bool *outPassHidden) {
    if (!st || dismissing || st->inOurSet || !st->oursHidden) {
        if (outPassHidden) *outPassHidden = requestedHidden;
        return false;
    }
    st->sbHidden = requestedHidden;
    if (outPassHidden) *outPassHidden = true;
    return !requestedHidden;
}

// Release our hold and decide whether SpringBoard's underlying state needs to be restored.
// Returns true if we held the floating layer hidden; *outNeedCall is true only while pm is still true and SpringBoard wanted false.
static inline bool MLFloatGiveBack(MLFloatState *st, bool pmCurrentlyHidden, bool *outRestoreVal, bool *outNeedCall) {
    if (outRestoreVal) *outRestoreVal = false;
    if (outNeedCall) *outNeedCall = false;
    if (!st || !st->oursHidden) return false;
    bool was = st->sbHidden;
    st->oursHidden = false;
    st->sbHidden = false;
    if (outRestoreVal) *outRestoreVal = was;
    if (outNeedCall) *outNeedCall = pmCurrentlyHidden && !was;
    return true;
}
