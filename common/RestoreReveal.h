// RestoreReveal.h -- the windows a restore brings back after a respring are shown together (MacStatusBar&Dock 1.8.9.8, task 163, KT 8 Dec: "after
// a respring the windows fly in one after another, first in a different shape, then morph into their real shape -- they should appear at once, as
// they were"). The rules in plain C (statusbar/MSBDWindowCore.x runs them, DMRestoreRevealWhenReady; tools/test-winrestore.c tests them).
//
// The restore asks for one app after the other, as soon as the window before it is there; each window is put at its saved place in the transaction
// that makes it and kept invisible. When every one is ready -- its app has drawn its first frame, no window that comes back minimized is still being
// put away -- for kMSBDRevealSettle (the drawn picture into the render server's frames), they are all shown in one frame. Not all ready
// kMSBDRevealWaitOut after the last window appeared (one put away still: kMSBDRevealWaitOutPending): the ready ones are shown, each other one on its
// own once its app has drawn, kMSBDRevealAloneMax at most after it was made invisible (never kept black, nor invisible, for long).
#ifndef MSBD_RESTORE_REVEAL_H
#define MSBD_RESTORE_REVEAL_H

#define kMSBDRevealSettle 0.1           // (s) every window ready this long: shown
#define kMSBDRevealWaitOut 4.0          // (s) after the last window appeared: the ready ones shown, the others on their own
#define kMSBDRevealWaitOutPending 6.0   // (s) the same while a minimized one is still being put away (that takes 0.9 s)
#define kMSBDRevealAloneMax 20.0        // (s) a window not ready by then is shown whatever it shows

enum { MSBDRevealWait = 0, MSBDRevealAll = 1, MSBDRevealReady = 2 };

// What the reveal does now. readyFor: how long every window has been ready (negative: not all are); sinceLast: since the last window appeared
// (no window appeared: any large value); pending: windows that come back minimized still being put away.
static inline int MSBDRestoreRevealNow(double readyFor, double sinceLast, int pending) {
    if (pending <= 0 && readyFor >= kMSBDRevealSettle) return MSBDRevealAll;
    if (sinceLast > (pending > 0 ? kMSBDRevealWaitOutPending : kMSBDRevealWaitOut)) return MSBDRevealReady;
    return MSBDRevealWait;
}

// A window left out of the reveal: shown on its own now? (ready: its app has drawn; veiledFor: since it was made invisible)
static inline int MSBDRestoreShowAlone(int ready, double veiledFor) { return ready || veiledFor > kMSBDRevealAloneMax; }

#endif
