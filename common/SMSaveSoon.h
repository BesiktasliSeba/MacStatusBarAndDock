// SMSaveSoon.h -- 163-SM (the update after 1.8.9.9): a window's place changed IN PLACE under our Stage Manager engine is written to SpringBoard's
// saved stages once the change has settled. SpringBoard writes its stages (SBRecentAppLayouts, the App Switcher's list, which holds each window's
// place) when that list changes, when its restart manager relaunches it (our Respring, sbreload) and at its start -- not when a window's place
// changes inside a stage: our title bar's drop and every placement request of ours (Fit to Window, Swap, the layouts, the window keys, the window
// API: DMSMSetWindowGeometry, DMSMApplyPlacesMarkedIn), Stage Manager's own window drag and resize (its gesture transactions). A SpringBoard that
// ended any other way (a SIGTERM / killall from a package script or the lab, a crash, Safe Mode, jetsam) came back with the places last written:
// the moved window jumped back (17.5.1 repro, 193b; design-1899-163sm-save-stages.md). The write is SpringBoard's own, type-checked
// (-[_recentAppLayoutsController _persistSynchronously], DMSMSaveStages, shipped for the start's bar re-fit since 1.7.2).
// When (this header, plain C; Mac test tools/test-smsavesoon.sh + .c): ONE write MSBD_SM_SAVE_QUIET s after the last change (a run of moves: one
// write after the last), never while a switcher gesture's transaction runs (the quiet counts from its end), never while locked or with the screen
// off (then as the user is back: the lock / screen notifications, a look every MSBD_SM_SAVE_LOCKED_LOOK s while the Lock Screen is on), and only
// with Stage Manager as our engine. Design: 163-SM (one hold for the item, Rule B).
#pragma once

#ifndef MSBD_SM_SAVE_ON_MOVE   // (hold switch, ONE for the item: 0 = 1.8.9.9 -- only the start's bar re-fit writes the stages; a moved window's
#define MSBD_SM_SAVE_ON_MOVE 1 //  place lives in SpringBoard's memory until its list next changes)
#endif

#define MSBD_SM_SAVE_QUIET 1.5          // (s of quiet after the last change, and after the last switcher gesture's end, before the write)
#define MSBD_SM_SAVE_GESTURE_LOOK 0.5   // (s between looks while a switcher gesture's transaction runs)
#define MSBD_SM_SAVE_GESTURE_MAX 30.0   // (a gesture still running this long after the change: no more looks; that gesture's end looks again)
#define MSBD_SM_SAVE_LOCKED_LOOK 2.0    // (s between looks while locked with the screen on; screen off: only the lock / screen notifications)

typedef enum {
    MSBDSMSaveNothing = 0,   // (nothing pending, the hold 0, or Stage Manager no longer our engine: the pending change is dropped)
    MSBDSMSaveWait,          // (look again after *wait s)
    MSBDSMSaveGestureEnd,    // (a gesture has run too long: no more looks; its end looks again)
    MSBDSMSaveWhenBack,      // (locked / screen off: look again as the user is back; *wait > 0: also a look then, the screen being on)
    MSBDSMSaveNow            // (write now)
} MSBDSMSaveStep;

// The step for a pending change. hold: MSBD_SM_SAVE_ON_MOVE; engine: Stage Manager is our engine now; gestureLive: a switcher gesture's transaction
// runs; unlocked: the screen on and not locked; screenOn: the screen on. Times in s of one monotonic clock: now, the last change (changedAt, 0 or
// less: none) and the last switcher gesture's end (gestureEndedAt, 0 or less: none).
static inline MSBDSMSaveStep MSBDSMSaveDecide(int hold, int engine, int gestureLive, int unlocked, int screenOn,
                                              double now, double changedAt, double gestureEndedAt, double *wait) {
    if (wait) *wait = 0.0;
    if (!hold || !engine || !(changedAt > 0.0)) return MSBDSMSaveNothing;
    if (gestureLive) {
        if (now - changedAt > MSBD_SM_SAVE_GESTURE_MAX) return MSBDSMSaveGestureEnd;
        if (wait) *wait = MSBD_SM_SAVE_GESTURE_LOOK;
        return MSBDSMSaveWait;
    }
    double from = gestureEndedAt > changedAt ? gestureEndedAt : changedAt;
    double left = MSBD_SM_SAVE_QUIET - (now - from);
    if (left > MSBD_SM_SAVE_QUIET) left = MSBD_SM_SAVE_QUIET;   // (a clock read before the change: never longer than the quiet)
    if (left > 0.0005) { if (wait) *wait = left; return MSBDSMSaveWait; }
    if (!unlocked) { if (wait) *wait = screenOn ? MSBD_SM_SAVE_LOCKED_LOOK : 0.0; return MSBDSMSaveWhenBack; }
    return MSBDSMSaveNow;
}
