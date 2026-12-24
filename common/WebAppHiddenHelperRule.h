// WebAppHiddenHelperRule.h -- Web Apps (497, 505): a hidden web app gives back its graphics helper's memory and keeps its page. The rule: who
// may, when, and when never. Foundation and libc only, so the Mac test (tools/test-webapphiddenhelper.sh) runs this very code. Its two users:
// the web app's side (appbridge/WebAppStill.m: the still picture, the state) and SpringBoard's (statusbar/MSBDWebAppUnload.m: the ending).
// ONE hold switch, MSBD_WEBAPP_HELPER_ENDS: 0 = SpringBoard never tells a web app that it may keep a still picture, so no web app keeps one,
// says anything or loses its helper.
//
//  - What was measured (23 Dec 2026, published 1.9.2, a test web app on Wikipedia's main page; iPadOS 16.6 11 inch and 17.5.1 12.9 inch):
//    a hidden web app gives nothing back. iPadOS suspends its three processes 1 to 5 s after it hides and their memory stays as it was
//    (288 to 292 MB; 113 parent, 109 to 114 graphics helper, 65 content), none of it marked as "may be taken". With the graphics helper ended
//    while the web app is suspended it holds 178 MB (170 on the 12.9 inch, of 328). On the way back the same parent and content process carry
//    on -- the page, its sign-in and its text never left memory --, a new helper starts by itself and draws. But the window shows a BLANK
//    picture for about 0.25 s first (filmed at the screen's own rate, twice; the control has none): iPadOS does not hold the last picture.
//  - So the web app shows a still picture of its own page from the moment it hides until the page itself has painted through the new helper (0.1 s
//    after that; without the page's word 1 s after the helper's first picture, at the latest 5 s after the way back). The picture is iPadOS's
//    own copy of what stood on the glass (snapshotViewAfterScreenUpdates:NO); one drawn by us is white wherever the helper draws. It costs
//    8 to 30 MB in the display server while the web app is hidden, given back with the picture.
//  - What the way back costs: the page stands still behind its picture for 0.3 to 2 s (the older the iPad the longer). So a helper goes only when
//    the web app has been hidden for a minute; when iPadOS says that memory is short, as soon as it is suspended.
//  - The engine's own limits (Gecko 162.0 and 162.0.2 the same, gfx/ipc/GPUProcessManager.cpp, read as text):
//      * a helper's end costs nothing only when the engine calls the helper stable: 30 s old and 10 pictures drawn. A younger helper's end
//        counts against it: after seven in a row the engine draws in software for the rest of the run (gfxPlatform::FallbackFromAcceleration),
//        after seven more it uses no helper at all (fullscreen video is then black: 358a). Here: never before kMSBDWAHelperMinAge, which is twice
//        the engine's time; and one picture is enough (layers.gpu-process.stable.frame-threshold, tools/stage-webapps.py): a short look at a
//        still page draws fewer than 10;
//      * while the web app runs, the engine notices its helper's end at once and starts a new one (also in the background): nothing is
//        saved. So the web app never ends its own helper. SpringBoard does, and only once iPadOS has suspended the web app; the engine then
//        notices on the way back.
//  - Never: a web app locked or hidden with iPadOS 18's own lock (no still picture of it is ever made; a lock another tweak puts on an app is not
//    known here); while a video shows or media plays, a call or a recording runs, a file chooser is open, a download runs, or a page draws live 3D
//    (its drawing would be lost with the helper); a web app that says nothing about its helper (an older app bridge); a web app whose window engine
//    keeps it running while minimised (it is not suspended, so a new helper would start at once).
//  - Only when memory is short (505b): while the iPad is locked or its screen is off -- the web app in front stands there as hidden like any other,
//    nobody uses the freed memory then, and the page would stand still after every unlock; with Keep Running in Background on; and in the first
//    minute after its media stopped (Play in Control Center must not wait for a new helper).
//  - What a lost helper takes with it (505, read in the engine's source: gfx.canvas.accelerated is on for iPadOS, CanvasRenderingContext2D
//    OnRemoteCanvasLost, ClientWebGLContext OnContextLoss): the contents of EVERY canvas of the page, 2D as well as 3D -- a drawing, a chart, a
//    board --, and nothing brings them back but the page itself. So "live 3D" means any canvas in the page, its frames and its shadow trees. The
//    page's side answers that when the web app hides (webapps/cookies/WebAppsPacer.sys.mjs, WebAppsPages); no answer, or an unsure one: kept.
//  - Not seen by the page's side, so not known to be safe: a canvas that is in no document, one handed to a worker (OffscreenCanvas), WebGPU
//    without a canvas in the page.
//  - Device rows, 23 Dec 2026 on iPadOS 16.6, 16.7 and 17.5: films of the way back with 0 blank pictures; ten hides in a row, each with a new
//    helper, page and place kept; a video in full screen after ten endings; a playing video, a 3D canvas and a young helper left alone.
//    Open: iPadOS 15 and 18.
#pragma once
#import <Foundation/Foundation.h>
#include <stdint.h>
#include <math.h>

#ifndef MSBD_WEBAPP_HELPER_ENDS
#define MSBD_WEBAPP_HELPER_ENDS 1
#endif

// SpringBoard tells each web app whether it may keep a still picture of its page: 1 under this prefix + its bundle id (0, or nobody there to
// say it: no). Asked by the web app when it hides, so a web app that was locked or protected since keeps none.
#define kMSBDWebAppStillAllowedPrefix  "com.besiktasliseba.msbd.webapp.still."

// What the web app says about its graphics helper: one 64-bit state under kMSBDWebAppHelperStatePrefix + its bundle id, with
// kMSBDWebAppHelperStateChanged posted when it changes. Bits 0-7 flags, 8-31 the helper's pid, 32-63 when that helper started (seconds since
// 1970). The web app's own pid and its hidden time are in its unload state (common/WebAppUnload.h); both are read together.
#define kMSBDWebAppHelperStatePrefix   "com.besiktasliseba.msbd.webapp.helper."
#define kMSBDWebAppHelperStateChanged  "com.besiktasliseba.msbd.webapp.helperchanged"

enum {
    kMSBDWAHelperValid   = 1 << 0,   // the web app publishes this state and covers its window with a still picture when it hides
    kMSBDWAHelperStill   = 1 << 1,   // the still picture is in place now (taken when it hid)
    kMSBDWAHelper3D      = 1 << 2,   // a page draws into a canvas (live 3D or 2D)
    kMSBDWAHelperVideo   = 1 << 3,   // a video shows or plays (also in Picture in Picture)
    kMSBDWAHelperCapture = 1 << 4,   // a call or a recording: the microphone or the camera is in use
    kMSBDWAHelperUpload  = 1 << 5,   // a file chooser is open
};
static const uint8_t kMSBDWAHelperBusy = kMSBDWAHelper3D | kMSBDWAHelperVideo | kMSBDWAHelperCapture | kMSBDWAHelperUpload;

static const double kMSBDWAHelperMinAge = 60.0;        // (the engine's own "stable" is 30 s; a helper younger than this is never ended)
static const double kMSBDWAHelperHiddenFirst = 60.0;   // (hidden this long first. A new helper takes 0.6 to 2 s to draw, and the page stands still for that time: a
                                                       //  look at another app and back never pays it)
static const double kMSBDWAHelperHiddenShort = 8.0;    // (iPadOS says that memory is short: only until the window's way out is over and iPadOS has suspended it)
static const double kMSBDWAHelperRecheck = 5.0;        // (not suspended yet: looked at again this much later)
static const double kMSBDWAHelperCoverRecheck = 30.0;  // (the Cover Sheet is down with the screen on: that goes, or the screen does)
static const double kMSBDWAHelperStopAsking = 30.0;    // (still not suspended this long after that time: no more looks until its state changes)
static const double kMSBDWAStillAfterPicture = 1.0;    // (the still picture goes this long after the new helper's first picture)
static const double kMSBDWAStillAfterPainted = 0.1;    // (sooner when the page itself says that a paint of it reached the screen after that)
static const double kMSBDWAStillLongest = 5.0;         // (and at the latest this long after the way back, whatever is there then)

typedef struct { uint8_t flags; int32_t pid; uint32_t startedAt; } MSBDWebAppHelperState;
static inline MSBDWebAppHelperState MSBDWebAppHelperStateFrom(uint64_t raw) {
    MSBDWebAppHelperState s;
    s.flags = (uint8_t)(raw & 0xFF);
    s.pid = (int32_t)((raw >> 8) & 0xFFFFFF);
    s.startedAt = (uint32_t)(raw >> 32);
    return s;
}
static inline uint64_t MSBDWebAppHelperStateRaw(uint8_t flags, int32_t pid, double startedAt) {
    if (pid <= 0 || pid > 0xFFFFFF || !isfinite(startedAt) || startedAt < 1 || startedAt > 4294967295.0) return 0;   // (nothing sane to say)
    return (uint64_t)flags | ((uint64_t)(uint32_t)pid << 8) | ((uint64_t)(uint32_t)startedAt << 32);
}

// ---- the page's answer ------------------------------------------------------------------------------------------------------------------------
// The engine's start-up script asks every frame of the web app when it hides and leaves the answer in this environment variable of the web app's
// own process: "<when, ms since 1970>:<bits>" (decimal). Bits: 1 a canvas, 2 a video, 4 a camera / microphone / call; 8 not sure (a frame did not
// answer). An answer from before this hide counts as none; so does anything that does not read exactly like one.
#define kMSBDWAPagesEnvName "MSBD_WEBAPP_PAGES"
enum { kMSBDWAPageCanvas = 1, kMSBDWAPageVideo = 2, kMSBDWAPageCapture = 4, kMSBDWAPageUnsure = 8 };
static const double kMSBDWAPagesEarliest = 2.0;   // (the engine hears of the hide a moment before the app's own note of it)
static const double kMSBDWAPagesLongest = 2.5;    // (asked for this long after the hide; then: no answer)
static inline BOOL MSBDWebAppPagesAnswer(const char *text, double hidAt, int *bits) {
    if (!text || !isfinite(hidAt) || hidAt <= 0) return NO;
    double ms = 0; int digits = 0, b = 0, bdigits = 0;
    const char *p = text;
    for (; *p >= '0' && *p <= '9' && digits < 15; p++, digits++) ms = ms * 10 + (*p - '0');
    if (digits < 12 || *p++ != ':') return NO;
    for (; *p >= '0' && *p <= '9' && bdigits < 3; p++, bdigits++) b = b * 10 + (*p - '0');
    if (!bdigits || *p || b > 15) return NO;
    if (ms / 1000.0 < hidAt - kMSBDWAPagesEarliest) return NO;   // (an earlier hide's)
    if (bits) *bits = b;
    return YES;
}

// On the way back the pages say when a paint of theirs has reached the screen, in the same way: "<ms since 1970>" of the last one, "" before it.
#define kMSBDWAPaintedEnvName "MSBD_WEBAPP_PAINTED"
static inline double MSBDWebAppPagesPainted(const char *text) {   // (seconds since 1970; 0: none)
    if (!text) return 0;
    double ms = 0; int digits = 0;
    const char *p = text;
    for (; *p >= '0' && *p <= '9' && digits < 15; p++, digits++) ms = ms * 10 + (*p - '0');
    return digits >= 12 && !*p ? ms / 1000.0 : 0;
}

// ---- the web app's side -----------------------------------------------------------------------------------------------------------------
// What the web app knows when its window hides.
typedef struct {
    BOOL protectedApp;    // locked or hidden with iPadOS 18's own lock (SpringBoard's word: kMSBDWebAppStillAllowedPrefix)
    BOOL live3D, video, capture, upload;
    int32_t helperPid;    // its graphics helper (<= 0: none known)
    double helperStartedAt;
} MSBDWebAppHideFacts;
// May a still picture of the page be made and shown when the window hides? Never of a protected web app: its picture is not ours to keep.
// (A busy web app still gets its still picture -- it costs little and hurts nothing --, but its state says busy, so its helper stays.)
static inline BOOL MSBDWebAppMayShowStill(const MSBDWebAppHideFacts *f) { return f && !f->protectedApp && f->helperPid > 0; }
// The state it publishes (`stillShown`: the picture is really in place).
static inline uint64_t MSBDWebAppHelperStateFor(const MSBDWebAppHideFacts *f, BOOL stillShown) {
    if (!f || f->protectedApp) return 0;   // (a protected web app says nothing: SpringBoard then never touches its helper)
    uint8_t flags = kMSBDWAHelperValid;
    if (stillShown && MSBDWebAppMayShowStill(f)) flags |= kMSBDWAHelperStill;
    if (f->live3D) flags |= kMSBDWAHelper3D;
    if (f->video) flags |= kMSBDWAHelperVideo;
    if (f->capture) flags |= kMSBDWAHelperCapture;
    if (f->upload) flags |= kMSBDWAHelperUpload;
    return MSBDWebAppHelperStateRaw(flags, f->helperPid, f->helperStartedAt);
}
// On the way back: may the still picture go now?
//   cameBackAt       when the window came back (seconds; the same clock as now)
//   helperSame       the helper that was there when the window hid is still there (it was never ended): there is nothing to wait for
//   firstPictureAt   when the new helper's first picture came (0: none yet)
static inline BOOL MSBDWebAppStillMayGo(double now, double cameBackAt, BOOL helperSame, double firstPictureAt, double paintedAt) {
    if (!isfinite(now) || !isfinite(cameBackAt) || cameBackAt <= 0 || now < cameBackAt) return NO;
    if (helperSame) return YES;
    if (firstPictureAt > 0 && isfinite(firstPictureAt)) {
        if (now - firstPictureAt >= kMSBDWAStillAfterPicture) return YES;
        if (isfinite(paintedAt) && paintedAt > firstPictureAt && now - paintedAt >= kMSBDWAStillAfterPainted) return YES;
    }
    return now - cameBackAt >= kMSBDWAStillLongest;   // (no new picture ever came: a still picture left for good would be worse than what is there)
}

// The still picture over a page that has another size now (the iPad turned, the window resized, another screen): how much it is enlarged so that it
// fills the page in its own proportions, from the top left, the rest cut at the page's edges. 1: as it was taken; 0: a size that is none.
static inline double MSBDWebAppStillScale(double pictureW, double pictureH, double pageW, double pageH) {
    if (!(pictureW >= 1) || !(pictureH >= 1) || !(pageW >= 1) || !(pageH >= 1) || !isfinite(pictureW + pictureH + pageW + pageH)) return 0;
    if (fabs(pictureW - pageW) < 0.5 && fabs(pictureH - pageH) < 0.5) return 1;
    return MAX(pageW / pictureW, pageH / pictureH);
}

// ---- SpringBoard's side ------------------------------------------------------------------------------------------------------------------
// (AfterUnlock: everything else says yes; decided again once the iPad is unlocked with its screen on, no timer until then)
typedef enum { MSBDWAHelperKeep = 0, MSBDWAHelperLater = 1, MSBDWAHelperEndNow = 2, MSBDWAHelperAfterUnlock = 3 } MSBDWAHelperVerdict;

// One running web app's facts at a decision.
typedef struct {
    uint64_t helperRaw;     // its helper state (0: none)
    BOOL appHidden;         // its unload state is valid, of this process, and says hidden
    double hiddenSince;     // from that state (seconds since 1970)
    BOOL appBusy;           // from that state, or SpringBoard's own facts: media plays, a download runs
    BOOL onScreen;          // a window of it is on screen, or a scene of it is in the foreground and its engine does not merely hold it there
    int taskRunning;        // 1 its process runs, 0 iPadOS has suspended it, -1 unknown
    BOOL protectedApp;      // locked or hidden with iPadOS 18's own lock (SpringBoard's own knowledge, whatever the web app says)
    BOOL helperIsIts;       // a process with the state's pid runs AND its executable lies inside this web app's bundle (checked by the caller)
    double lastEndedAt;     // when SpringBoard last ended a helper of this web app (0: never)
    BOOL memoryShort;       // iPadOS's memory pressure stands at warning or worse
    BOOL keepRunning;       // Keep Running in Background is on (its state's flag, or its record entry)
    double mediaUntil;      // its media stopped: it counts as busy until then (seconds since 1970; 0: nothing played lately)
    int lock;               // kMSBDWALock*: may somebody be using the iPad now?
} MSBDWebAppHelperFacts;
// Locked, or the screen off: nobody. The Cover Sheet alone (Notification Center, or the Lock Screen of an iPad without a passcode, which is not
// "locked" to SpringBoard): somebody may be back any second.
enum { kMSBDWALockNo = 0, kMSBDWALockCover = 1, kMSBDWALockLocked = 2 };
static inline int MSBDWebAppLockNow(BOOL uiLocked, BOOL screenOff, BOOL coverSheet) {
    return uiLocked || screenOff ? kMSBDWALockLocked : coverSheet ? kMSBDWALockCover : kMSBDWALockNo;
}

// *dueAt: when to look again (Later); *why: the reason, for the log.
static inline MSBDWAHelperVerdict MSBDWebAppHelperVerdictFor(const MSBDWebAppHelperFacts *f, double now, double *dueAt, const char **why) {
#define MSBD_WH(v, text) do { if (why) *why = text; return v; } while (0)
    if (dueAt) *dueAt = 0;
    if (!f || !isfinite(now)) MSBD_WH(MSBDWAHelperKeep, "nothing known");
    MSBDWebAppHelperState s = MSBDWebAppHelperStateFrom(f->helperRaw);
    if (f->protectedApp) MSBD_WH(MSBDWAHelperKeep, "a locked or protected app");
    if (!(s.flags & kMSBDWAHelperValid) || s.pid <= 0 || !s.startedAt) MSBD_WH(MSBDWAHelperKeep, "says nothing about its helper (an older app bridge)");
    if (f->onScreen) MSBD_WH(MSBDWAHelperKeep, "on screen");
    if (!f->appHidden || !(f->hiddenSince > 0)) MSBD_WH(MSBDWAHelperKeep, "shown");
    if (!(s.flags & kMSBDWAHelperStill)) MSBD_WH(MSBDWAHelperKeep, "no still picture in place (the way back would show a blank)");
    if (s.flags & kMSBDWAHelper3D) MSBD_WH(MSBDWAHelperKeep, "a page draws into a canvas (live 3D or 2D)");
    if (s.flags & kMSBDWAHelperVideo) MSBD_WH(MSBDWAHelperKeep, "a video shows");
    if (s.flags & kMSBDWAHelperCapture) MSBD_WH(MSBDWAHelperKeep, "a call or a recording runs");
    if (s.flags & kMSBDWAHelperUpload) MSBD_WH(MSBDWAHelperKeep, "a file chooser is open");
    if (f->appBusy) MSBD_WH(MSBDWAHelperKeep, "media plays or a download runs");
    if (!f->helperIsIts) MSBD_WH(MSBDWAHelperKeep, "its helper is not there (or the pid is another program's)");
    if (f->keepRunning && !f->memoryShort) MSBD_WH(MSBDWAHelperKeep, "Keep Running is on");
    // (the passing reasons: looked at again when they are over)
    double hiddenLong = f->hiddenSince + (f->memoryShort ? kMSBDWAHelperHiddenShort : kMSBDWAHelperHiddenFirst);
    double due = MAX(hiddenLong, (double)s.startedAt + kMSBDWAHelperMinAge);
    if (f->lastEndedAt > 0 && isfinite(f->lastEndedAt)) due = MAX(due, f->lastEndedAt + kMSBDWAHelperMinAge);
    if (!f->memoryShort && f->mediaUntil > now && f->mediaUntil > due && isfinite(f->mediaUntil)) {
        if (dueAt) *dueAt = f->mediaUntil;
        MSBD_WH(MSBDWAHelperLater, "its media stopped a moment ago");
    }
    if (now < due) {
        if (dueAt) *dueAt = due;
        MSBD_WH(MSBDWAHelperLater, now < (double)s.startedAt + kMSBDWAHelperMinAge ? "its helper is too young (the engine would count its end against it)"
                                   : now < hiddenLong ? "hidden a moment ago" : "a helper of it was ended a moment ago");
    }
    if (f->taskRunning != 0) {   // (running, or not known: the engine would notice at once and start a new helper)
        // (iPadOS suspends a hidden app within seconds or not at all -- sound, a task, a window engine that keeps it running --: asked a
        // few more times, then left alone until its state changes. No timer runs on.)
        if (now - hiddenLong > kMSBDWAHelperStopAsking) MSBD_WH(MSBDWAHelperKeep, "hidden but kept running (a task of it, or its window engine)");
        if (dueAt) *dueAt = now + kMSBDWAHelperRecheck;
        MSBD_WH(MSBDWAHelperLater, f->taskRunning == 1 ? "still running (the engine would start a new helper at once)" : "whether it is suspended is not known");
    }
    if (!f->memoryShort && f->lock == kMSBDWALockLocked) MSBD_WH(MSBDWAHelperAfterUnlock, "the iPad is locked or its screen is off");
    if (!f->memoryShort && f->lock != kMSBDWALockNo) {
        if (dueAt) *dueAt = now + kMSBDWAHelperCoverRecheck;
        MSBD_WH(MSBDWAHelperLater, "the Cover Sheet is down");
    }
    MSBD_WH(MSBDWAHelperEndNow, "hidden and suspended, its helper is old enough, a still picture is in place");
#undef MSBD_WH
}
