// WebAppUnload.h -- Web Apps (1.9.0, F9; webapps-build-plan.md WA4, layer L3b): SpringBoard unloads hidden web apps. Foundation and libc only, so
// the Mac test (tools/test-webappunload.sh) runs this very code; statusbar/MSBDWebAppUnload.m is SpringBoard's side, Settings > Web Apps shows
// the minutes.
//
//  - What it frees: each web app is a whole Gecko engine of its own (per-app engines; the shared engine of WA2 is not on this line), about
//    300-600 MB alive. A web app hidden for MSBDWebAppUnloadAfter's minutes (10 on a 2 GB iPad, 20 on 4 GB, 30 on 6 GB and more) is ended
//    by SpringBoard; on an iPadOS memory warning, hidden web apps go least recently used first (each hidden at least
//    kMSBDWebAppPressureMinHidden), one at a time until the warning is over. The app opens again where it was: the fork's site mode restores the
//    page from its saved session when its previous process ended while it was hidden (SITE_MODE.md, Background unloading).
//  - Who tells: the app itself. It publishes a 64-bit state under kMSBDWebAppStatePrefix + its bundle id and posts kMSBDWebAppStateChanged
//    (the fork's SiteModeUnloadState: bits 0-7 flags, 8-31 its pid, 32-63 the time it was hidden in seconds since 1970). An app that publishes
//    no valid state (an older app layer) is never unloaded; a state with another pid is an earlier process's and counts as none.
//  - Never unloaded: an app on screen, Keep Running on (the app's flag, or its record entry, so the switch counts at once); the app's own "hidden"
//    flag must be set. On screen (engine parity, 289c): a window of it on screen on any engine, or SpringBoard's process state in the foreground --
//    except an app whose every window is minimized or on another desktop: Aerial keeps such an app in the foreground, yet its window is not on
//    screen, as on a Mac (and as with no engine, Zetsu, MilkyWay4 and the Stage Manager engine, where its app goes to the background).
//  - Not now (decided again kMSBDWebAppBusyRecheck later, or when the app's state or the now playing app's playing changes): media PLAYING (the
//    app's flag, or SpringBoard's now playing app while it really plays -- not while it only stays the now playing app, paused: 289b-A6), and
//    for kMSBDWebAppMediaGrace after SpringBoard saw it stop, as a browser keeps a tab that has just played; a download running (the app's flag);
//    a process still running in the background (iPadOS lets it run for audio, a call, a task -- not counted where the engine keeps it running).
//  - Not while the iPad is locked or its screen is off (529): the web app in front stands there as hidden like any other, nobody uses the freed memory
//    then, and it would load anew after every unlock. The locked time does not count either: after the unlock a hidden web app has as long left as it
//    had when the iPad was locked. Under the Cover Sheet (Notification Center, or the Lock Screen of an iPad without a passcode) the time runs on, but
//    nothing is ended until it is up. A memory warning goes first: then the 30 s above count, locked or not. While memory stays short without a
//    new warning, one that was due already may go; the others wait for the unlock too, without a timer: their time stands still, so a timer set to
//    it would only find it as far away as before, again and again.
//  - Nothing at rest: SpringBoard starts listening only once a web app has been in front; no repeating timer (one dispatch_after to the next
//    app due); the memory warning comes through MemoryPressure.h's one lazy source.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#include <stdint.h>
#include <math.h>

#define kMSBDWebAppStatePrefix   "com.besiktasliseba.msbd.webapp.state."
#define kMSBDWebAppStateChanged  "com.besiktasliseba.msbd.webapp.statechanged"

enum {
    kMSBDWAStateValid    = 1 << 0,   // the app publishes this state and restores its page after an unload
    kMSBDWAStateHidden   = 1 << 1,   // in the background
    kMSBDWAStateKeep     = 1 << 2,   // its KeepRunning key is on
    kMSBDWAStateMedia    = 1 << 3,   // a page plays media
    kMSBDWAStateDownload = 1 << 4,   // a download runs
};
static const uint8_t kMSBDWAStateBusy = kMSBDWAStateKeep | kMSBDWAStateMedia | kMSBDWAStateDownload;
static const double kMSBDWebAppPressureMinHidden = 30.0;
static const double kMSBDWebAppBusyRecheck = 300.0;   // (a hidden app held back for a passing reason is decided again this much later)
static const double kMSBDWebAppMediaGrace = 60.0;     // (media stopped: the app is kept this much longer -- a pause, then play again from Control Center)
static const double kMSBDWebAppCoverRecheck = 30.0;   // (due, but the Cover Sheet is down with the screen on: that goes, or the screen does)

// Where SpringBoard's window engine has the app (statusbar/MSBDWindowState.x MSBDWindowAppPlacement): no window of an engine (the process state
// decides), a window of it on screen (or the app in front full screen), or windows of which none is on screen (all minimized or on another desktop).
enum { kMSBDWAWindowsNone = 0, kMSBDWAWindowsShown = 1, kMSBDWAWindowsHidden = 2 };
// SpringBoard's now playing app (SBMediaController): another app (or none), this app playing, this app paused or stopped, this app with its
// playing state not readable.
enum { kMSBDWANowPlayingNo = 0, kMSBDWANowPlayingPlaying = 1, kMSBDWANowPlayingPaused = 2, kMSBDWANowPlayingUnknown = 3 };

typedef struct { uint8_t flags; int32_t pid; uint32_t hiddenSince; } MSBDWebAppState;
static inline MSBDWebAppState MSBDWebAppStateFrom(uint64_t raw) {
    MSBDWebAppState s;
    s.flags = (uint8_t)(raw & 0xFF);
    s.pid = (int32_t)((raw >> 8) & 0xFFFFFF);
    s.hiddenSince = (uint32_t)(raw >> 32);
    return s;
}

// Seconds hidden before an unload, by the iPad's memory (bytes): 10 min up to 2.5 GB (the 2 GB iPads), 20 min up to 4.5 GB (4 GB), else 30 min.
static inline double MSBDWebAppUnloadAfter(unsigned long long physicalBytes) {
    double gb = (double)physicalBytes / 1073741824.0;
    return gb <= 2.5 ? 600.0 : (gb <= 4.5 ? 1200.0 : 1800.0);
}

// (AfterUnlock: hidden and may go some time, but the iPad is locked: decided again after the unlock, no timer until then)
typedef enum { MSBDWAUnloadNo = 0, MSBDWAUnloadLater = 1, MSBDWAUnloadNow = 2, MSBDWAUnloadAfterUnlock = 3 } MSBDWAUnloadVerdict;

// One running web app's facts at a decision (SpringBoard reads them; statusbar/MSBDWebAppUnload.m).
typedef struct {
    uint64_t raw;           // its published state (0: none)
    int runningPid;         // its process now (<= 0: not running)
    BOOL foreground;        // SpringBoard's process state: a scene of it is in the foreground
    int windows;            // kMSBDWAWindows*: where the window engine has it
    int nowPlaying;         // kMSBDWANowPlaying*
    int taskRunning;        // 1 its process runs (not suspended), 0 suspended, -1 unknown
    BOOL recordKeep;        // Keep Running in its record entry
    double mediaStoppedAt;  // when SpringBoard saw its media stop (seconds since 1970; 0: not since it last played, or never)
    BOOL locked;            // the iPad is locked or its screen is off
    BOOL cover;             // not that, but the Cover Sheet is down
    double lockedFor;       // how long the iPad was locked since the app hid (seconds: MSBDWebAppLockedSince)
    BOOL memoryShort;       // iPadOS says the memory is short: one that is due may go, locked or under the Cover Sheet
} MSBDWebAppFacts;

// The window engine keeps the app in the foreground although none of its windows is on screen (Aerial, a minimized window): its process state
// says nothing about where it is, nor its running about audio, a call or a task.
static inline BOOL MSBDWebAppEngineHoldsForeground(const MSBDWebAppFacts *f) { return f->foreground && f->windows == kMSBDWAWindowsHidden; }

// Media plays now: the app's own flag (a page of it plays), or SpringBoard's now playing app while it really plays. Its playing state not
// readable: playing unless its process is suspended (a suspended app plays nothing). taskRunning as in the facts (-1 where the engine holds it).
static inline BOOL MSBDWebAppMediaNow(uint8_t flags, int nowPlaying, int taskRunning) {
    if (flags & kMSBDWAStateMedia) return YES;
    if (nowPlaying == kMSBDWANowPlayingPlaying) return YES;
    if (nowPlaying == kMSBDWANowPlayingUnknown) return taskRunning != 0;
    return NO;
}

// Of the time since the app hid, what a lock that began at lockedAt and lasts until `until` took (seconds; lockedAt 0: not locked).
static inline double MSBDWebAppLockedSince(double hiddenSince, double lockedAt, double until) {
    if (!(lockedAt > 0) || !(hiddenSince > 0) || !isfinite(lockedAt + hiddenSince + until)) return 0;
    return MAX(0, until - MAX(hiddenSince, lockedAt));
}
// The locks since each web app hid. kept: bundle id -> [hidden since, seconds], the locks that are over, for that very hide (another hide: 0).
static inline double MSBDWebAppLockedFor(NSDictionary<NSString *, NSArray<NSNumber *> *> *kept, NSString *bid, double hiddenSince, double lockedAt, double now) {
    NSArray<NSNumber *> *k = kept[bid];
    return (k.count == 2 && k[0].doubleValue == hiddenSince ? k[1].doubleValue : 0) + MSBDWebAppLockedSince(hiddenSince, lockedAt, now);
}
// A lock is over: what is kept from now on. hidden: the running web apps, bundle id -> hidden since (0: shown); the others are forgotten.
static inline NSDictionary<NSString *, NSArray<NSNumber *> *> *MSBDWebAppLockOver(NSDictionary<NSString *, NSArray<NSNumber *> *> *kept, NSDictionary<NSString *, NSNumber *> *hidden, double lockedAt, double now) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *bid in hidden) {
        double since = hidden[bid].doubleValue, was = MSBDWebAppLockedFor(kept, bid, since, lockedAt, now);
        if (since > 0 && was > 0) out[bid] = @[@(since), @(was)];
    }
    return out;
}

// now: seconds since 1970; after: seconds hidden before an unload; pressure: a memory warning (kMSBDWebAppPressureMinHidden instead of `after`).
// *dueAt: when it becomes due (Later); *why: the reason.
static inline MSBDWAUnloadVerdict MSBDWebAppUnloadVerdictFor(const MSBDWebAppFacts *f, double now, double after, BOOL pressure, double *dueAt, const char **why) {
#define MSBD_WU(v, text) do { if (why) *why = text; return v; } while (0)
    if (dueAt) *dueAt = 0;
    MSBDWebAppState s = MSBDWebAppStateFrom(f->raw);
    if (f->runningPid <= 0) MSBD_WU(MSBDWAUnloadNo, "not running");
    if (!(s.flags & kMSBDWAStateValid)) MSBD_WU(MSBDWAUnloadNo, "publishes no state (an older app layer)");
    if (s.pid != f->runningPid) MSBD_WU(MSBDWAUnloadNo, "its state is an earlier process's");
    BOOL engineHolds = MSBDWebAppEngineHoldsForeground(f);
    if (f->windows == kMSBDWAWindowsShown) MSBD_WU(MSBDWAUnloadNo, "on screen (a window of it)");
    if (f->foreground && !engineHolds) MSBD_WU(MSBDWAUnloadNo, "on screen");
    if (!(s.flags & kMSBDWAStateHidden) || !s.hiddenSince)
        MSBD_WU(MSBDWAUnloadNo, engineHolds ? "shown (the app says so; its windows are minimized, its window engine keeps it in the foreground)" : "shown");
    if ((s.flags & kMSBDWAStateKeep) || f->recordKeep) MSBD_WU(MSBDWAUnloadNo, "Keep Running is on");
    if (!isfinite(after) || after < 0) after = 0;
    double due = (double)s.hiddenSince + (pressure ? kMSBDWebAppPressureMinHidden : after + (f->lockedFor > 0 && isfinite(f->lockedFor) ? f->lockedFor : 0));
    // (passing reasons: not now, and decided again kMSBDWebAppBusyRecheck later -- or when the app's state or the now playing app's playing
    //  changes, whichever comes first -- so an app that once played media or ran a task while hidden is still unloaded once it stops)
    double busyDue = MAX(due, now + kMSBDWebAppBusyRecheck);
    int task = engineHolds ? -1 : f->taskRunning;
    if (MSBDWebAppMediaNow(s.flags, f->nowPlaying, task)) {
        if (dueAt) *dueAt = busyDue;
        MSBD_WU(MSBDWAUnloadLater, (s.flags & kMSBDWAStateMedia) || f->nowPlaying == kMSBDWANowPlayingPlaying ? "plays media" : "plays media (its playing state not readable)");
    }
    double graceEnd = f->mediaStoppedAt > 0 && isfinite(f->mediaStoppedAt) ? f->mediaStoppedAt + kMSBDWebAppMediaGrace : 0;
    if (now < graceEnd) { if (dueAt) *dueAt = MAX(due, graceEnd); MSBD_WU(MSBDWAUnloadLater, "its media stopped a moment ago"); }
    if (s.flags & kMSBDWAStateDownload) { if (dueAt) *dueAt = busyDue; MSBD_WU(MSBDWAUnloadLater, "a download runs"); }
    if (task == 1) { if (dueAt) *dueAt = busyDue; MSBD_WU(MSBDWAUnloadLater, "runs in the background (audio, a call or a task)"); }
    if (f->locked && !pressure && !(f->memoryShort && now >= due)) MSBD_WU(MSBDWAUnloadAfterUnlock, "the iPad is locked or its screen is off");
    if (f->cover && !pressure && !f->memoryShort && now >= due) { if (dueAt) *dueAt = now + kMSBDWebAppCoverRecheck; MSBD_WU(MSBDWAUnloadLater, "the Cover Sheet is down"); }
    if (dueAt) *dueAt = due;
    if (now >= due) MSBD_WU(MSBDWAUnloadNow, pressure ? "hidden, memory is short" : "hidden long enough");
    MSBD_WU(MSBDWAUnloadLater, "hidden, not long enough yet");
#undef MSBD_WU
}

// SpringBoard's note of when an app's media stopped (MSBDWebAppUnload.m keeps one per app): playing now -> 0 (and it is remembered as playing);
// not playing now after it was seen playing -> now; else what it was.
static inline double MSBDWebAppMediaStoppedAt(BOOL playingNow, BOOL wasPlaying, double stoppedAt, double now) {
    if (playingNow) return 0;
    return wasPlaying ? now : stoppedAt;
}

// The order for a memory warning: the apps hidden longest first (least recently used), then by id. candidates: { id, since } dictionaries.
static inline NSArray<NSString *> *MSBDWebAppPressureOrder(NSArray<NSDictionary *> *candidates) {
    NSArray *sorted = [candidates sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        double x = [a[@"since"] doubleValue], y = [b[@"since"] doubleValue];
        if (x != y) return x < y ? NSOrderedAscending : NSOrderedDescending;
        return [a[@"id"] compare:b[@"id"]];
    }];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *d in sorted) if ([d[@"id"] isKindOfClass:[NSString class]]) [out addObject:d[@"id"]];
    return out;
}

// Settings' text: "10 minutes" / "20 minutes" / "30 minutes".
static inline NSString *MSBDWebAppUnloadAfterText(unsigned long long physicalBytes) {
    return [NSString stringWithFormat:TX(@"%d minutes"), (int)(MSBDWebAppUnloadAfter(physicalBytes) / 60.0)];
}

// SpringBoard's side (statusbar/MSBDWebAppUnload.m): the front app changed to `bundleID` (MSBDCoreInit.x's tick). A web app in front starts the
// unloading's listening, once; anything else returns at once.
#ifndef MSBD_WEBAPP_UNLOAD_API
#define MSBD_WEBAPP_UNLOAD_API __attribute__((visibility("hidden")))
#endif
MSBD_WEBAPP_UNLOAD_API void MSBDWebAppUnloadNoteFront(NSString *bundleID);
