// test-webappunload.m -- Mac test of SpringBoard's background unloading rule for web apps (common/WebAppUnload.h, 1.9.0 WA4 / L3b): the state
// the fork's site mode publishes (the same fixed values its own Mac test, tools/sitemode/test-unloadstate.sh in the fork, encodes), the minutes
// by the iPad's memory, every "never" of the rule, the time it becomes due, the memory warning's shorter wait and its least recently used order.
// 289c (the first WA4 device rows): media counts while it PLAYS (a paused now playing app does not hold it forever) with a short grace after it stops, and
// a window that is minimized (or on another desktop) is not on screen on any engine, though Aerial keeps its app in the foreground.
#import <Foundation/Foundation.h>
#ifdef WU_HEADER   // (test-webappunload.sh: a made-to-fail copy of WebAppUnload.h)
#include WU_HEADER
#else
#include "../common/WebAppUnload.h"
#endif
void MSBDWebAppUnloadNoteFront(NSString *bundleID) { (void)bundleID; }

static int fails = 0, checks = 0;
static void ok(const char *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what); } }
// The rule with every fact spelled out: raw, pid, process in the foreground, windows (kMSBDWAWindows*), now playing (kMSBDWANowPlaying*), task
// running, Keep Running in the record, media stopped at; then now, after, pressure, due, why.
static MSBDWAUnloadVerdict V(uint64_t raw, int pid, BOOL fg, int windows, int np, int task, BOOL keep, double stopped,
                             double now, double after, BOOL pressure, double *due, const char **why) {
    MSBDWebAppFacts f = { raw, pid, fg, windows, np, task, keep, stopped };
    return MSBDWebAppUnloadVerdictFor(&f, now, after, pressure, due, why);
}
// The facts as 289b's rule took them (on screen = the process state, no engine window, now playing = playing, nothing stopped).
static MSBDWAUnloadVerdict V0(uint64_t raw, int pid, BOOL onScreen, BOOL nowPlaying, int task, BOOL keep, double now, double after, BOOL pressure, double *due, const char **why) {
    return V(raw, pid, onScreen, kMSBDWAWindowsNone, nowPlaying ? kMSBDWANowPlayingPlaying : kMSBDWANowPlayingNo, task, keep, 0, now, after, pressure, due, why);
}

int main(void) {
    @autoreleasepool {
        // the fork's fixed values (SiteModeUnloadState: shown pid 4321; hidden at 1,800,000,000 s; every busy reason, pid 99999)
        const uint64_t shown = 0x000000000010E101ULL, hidden = 0x6B49D2000010E103ULL, busy = 0x6B49D20001869F1FULL;
        MSBDWebAppState s = MSBDWebAppStateFrom(hidden);
        ok("state: hidden decodes to valid + hidden, pid 4321, 1,800,000,000 s", s.flags == (kMSBDWAStateValid | kMSBDWAStateHidden) && s.pid == 4321 && s.hiddenSince == 1800000000u);
        s = MSBDWebAppStateFrom(shown);
        ok("state: shown decodes to valid only, pid 4321, no time", s.flags == kMSBDWAStateValid && s.pid == 4321 && s.hiddenSince == 0);
        s = MSBDWebAppStateFrom(busy);
        ok("state: busy decodes to keep + media + download, pid 99999", (s.flags & kMSBDWAStateBusy) == kMSBDWAStateBusy && s.pid == 99999);
        ok("names match the fork's", !strcmp(kMSBDWebAppStatePrefix, "com.besiktasliseba.msbd.webapp.state.") && !strcmp(kMSBDWebAppStateChanged, "com.besiktasliseba.msbd.webapp.statechanged"));

        // minutes by memory (iPads with 2, 4, 6, 8 and 16 GB)
        const unsigned long long GB = 1073741824ULL;
        ok("2 GB: 10 min", MSBDWebAppUnloadAfter(2 * GB - 100 * 1048576ULL) == 600 && MSBDWebAppUnloadAfter(2 * GB) == 600);
        ok("4 GB: 20 min", MSBDWebAppUnloadAfter(4 * GB - 200 * 1048576ULL) == 1200 && MSBDWebAppUnloadAfter(4 * GB) == 1200);
        ok("6 GB, 8 GB, 16 GB: 30 min", MSBDWebAppUnloadAfter(6 * GB) == 1800 && MSBDWebAppUnloadAfter(8 * GB) == 1800 && MSBDWebAppUnloadAfter(16 * GB) == 1800);
        ok("Settings' text", [MSBDWebAppUnloadAfterText(4 * GB) isEqualToString:@"20 minutes"]);

        // the verdict
        const double t0 = 1800000000.0, after = 1200;
        double due = -1; const char *why = NULL;
        ok("hidden 19 min: later, due at hidden + 20 min", V0(hidden, 4321, NO, NO, 0, NO, t0 + 1140, after, NO, &due, &why) == MSBDWAUnloadLater && due == t0 + 1200);
        ok("hidden 20 min: now", V0(hidden, 4321, NO, NO, 0, NO, t0 + 1200, after, NO, &due, &why) == MSBDWAUnloadNow);
        ok("task state unknown (-1) does not hold it back", V0(hidden, 4321, NO, NO, -1, NO, t0 + 1300, after, NO, NULL, NULL) == MSBDWAUnloadNow);
        ok("never: not running", V0(hidden, 0, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: no state published (an older app layer)", V0(0, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: the state without its valid flag", V0(hidden & ~(uint64_t)kMSBDWAStateValid, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: an earlier process's state (another pid)", V0(hidden, 4322, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: on screen (SpringBoard), even if the app says hidden", V0(hidden, 4321, YES, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: shown (the app says)", V0(shown, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: hidden flag without a time", V0(shown | kMSBDWAStateHidden, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: Keep Running (the app's flag)", V0(hidden | kMSBDWAStateKeep, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("never: Keep Running (the record, before the app restarted)", V0(hidden, 4321, NO, NO, 0, YES, t0 + 9999, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        // (a passing reason -- media, a download, a process still running -- is not "never": decided again kMSBDWebAppBusyRecheck later)
        ok("not now: media playing (the app's flag): again in 5 min", V0(hidden | kMSBDWAStateMedia, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 9999 + 300);
        ok("not now: SpringBoard's now playing app: again in 5 min", V0(hidden, 4321, NO, YES, 0, NO, t0 + 9999, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 9999 + 300);
        ok("not now: a download runs: again in 5 min", V0(hidden | kMSBDWAStateDownload, 4321, NO, NO, 0, NO, t0 + 9999, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 9999 + 300);
        ok("not now: still running in the background (audio, a call, a task): again in 5 min", V0(hidden, 4321, NO, NO, 1, NO, t0 + 9999, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 9999 + 300);
        ok("not now, but hidden 1 min only: the later of the two times", V0(hidden | kMSBDWAStateMedia, 4321, NO, NO, 0, NO, t0 + 60, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 1200);
        ok("never under a memory warning either: on screen; busy is not now", V0(hidden, 4321, YES, NO, 0, NO, t0 + 9999, after, YES, NULL, NULL) == MSBDWAUnloadNo
           && V0(busy, 99999, NO, NO, 0, NO, t0 + 9999, after, YES, NULL, NULL) != MSBDWAUnloadNow);
        ok("memory warning: hidden 31 s: now", V0(hidden, 4321, NO, NO, 0, NO, t0 + 31, after, YES, &due, NULL) == MSBDWAUnloadNow && due == t0 + 30);
        ok("memory warning: hidden 10 s: not yet", V0(hidden, 4321, NO, NO, 0, NO, t0 + 10, after, YES, NULL, NULL) == MSBDWAUnloadLater);
        ok("a reason is always given", V0(hidden, 4321, NO, NO, 1, NO, t0, after, NO, NULL, &why) == MSBDWAUnloadLater && why && strlen(why));

        // 289c finding 1 (289b-A6): the now playing app counts as media only while it plays, and for a short grace after it stops
        const double t = t0 + 9999;
        ok("now playing and playing: not now, again in 5 min", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPlaying, 0, NO, 0, t, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t + 300);
        ok("now playing but PAUSED (iPadOS keeps it the now playing app): unloaded", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPaused, 0, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadNow && !strcmp(why, "hidden long enough"));
        ok("paused 10 s ago: not yet, due when the 60 s grace ends", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPaused, 0, NO, t - 10, t, after, NO, &due, &why) == MSBDWAUnloadLater && due == t + 50 && strstr(why, "media stopped"));
        ok("paused 61 s ago: unloaded", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPaused, 0, NO, t - 61, t, after, NO, NULL, NULL) == MSBDWAUnloadNow);
        ok("the app's own media flag gone 5 s ago (not the now playing app): the grace too", V(hidden, 4321, NO, 0, kMSBDWANowPlayingNo, 0, NO, t - 5, t, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t + 55);
        ok("grace over, hidden 1 min only: the hidden time decides", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPaused, 0, NO, t0 + 10, t0 + 120, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 1200);
        ok("the app's own media flag plays on although SpringBoard says paused: not now", V(hidden | kMSBDWAStateMedia, 4321, NO, 0, kMSBDWANowPlayingPaused, 0, NO, 0, t, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t + 300);
        ok("playing state not readable, process suspended: plays nothing", V(hidden, 4321, NO, 0, kMSBDWANowPlayingUnknown, 0, NO, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadNow);
        ok("playing state not readable, process running or unknown: not now", V(hidden, 4321, NO, 0, kMSBDWANowPlayingUnknown, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadLater && strstr(why, "not readable")
           && V(hidden, 4321, NO, 0, kMSBDWANowPlayingUnknown, -1, NO, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadLater);
        ok("a paused app whose process still runs: held by the running rule, not as media", V(hidden, 4321, NO, 0, kMSBDWANowPlayingPaused, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadLater && strstr(why, "runs in the background"));
        ok("media stopped at: playing -> 0, the first look after -> now, then kept",
           MSBDWebAppMediaStoppedAt(YES, NO, 5, t) == 0 && MSBDWebAppMediaStoppedAt(NO, YES, 0, t) == t && MSBDWebAppMediaStoppedAt(NO, NO, t - 30, t) == t - 30 && MSBDWebAppMediaStoppedAt(NO, NO, 0, t) == 0);
        ok("media now: the flag, playing, or not readable unless suspended", MSBDWebAppMediaNow(kMSBDWAStateMedia, 0, 0) && MSBDWebAppMediaNow(0, kMSBDWANowPlayingPlaying, 0)
           && !MSBDWebAppMediaNow(0, kMSBDWANowPlayingPaused, 1) && !MSBDWebAppMediaNow(0, kMSBDWANowPlayingNo, 1) && !MSBDWebAppMediaNow(0, kMSBDWANowPlayingUnknown, 0) && MSBDWebAppMediaNow(0, kMSBDWANowPlayingUnknown, -1));

        // 289c finding 2: a minimized window is not on screen on any engine (Aerial keeps its app in the foreground)
        ok("Aerial: every window minimized, process in the foreground, the app hidden: unloaded", V(hidden, 4321, YES, kMSBDWAWindowsHidden, 0, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadNow && !strcmp(why, "hidden long enough"));
        ok("Aerial: minimized, hidden 19 min: later, due at hidden + 20 min", V(hidden, 4321, YES, kMSBDWAWindowsHidden, 0, 1, NO, 0, t0 + 1140, after, NO, &due, NULL) == MSBDWAUnloadLater && due == t0 + 1200);
        ok("Aerial: minimized but the app says shown (its engine keeps it in front): never, and the reason says why", V(shown, 4321, YES, kMSBDWAWindowsHidden, 0, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadNo && strstr(why, "minimized"));
        ok("Aerial: minimized under a memory warning: the 30 s rule", V(hidden, 4321, YES, kMSBDWAWindowsHidden, 0, 1, NO, 0, t0 + 31, after, YES, NULL, NULL) == MSBDWAUnloadNow);
        ok("Aerial: minimized but playing: not now", V(hidden, 4321, YES, kMSBDWAWindowsHidden, kMSBDWANowPlayingPlaying, 1, NO, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadLater);
        ok("Aerial: minimized, Keep Running: never", V(hidden, 4321, YES, kMSBDWAWindowsHidden, 0, 1, YES, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("a window of it on screen: never, whatever the process state", V(hidden, 4321, NO, kMSBDWAWindowsShown, 0, 0, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadNo && strstr(why, "on screen")
           && V(hidden, 4321, YES, kMSBDWAWindowsShown, 0, 1, NO, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadNo);
        ok("no window, process in the foreground (full screen, no engine): on screen", V(hidden, 4321, YES, kMSBDWAWindowsNone, 0, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadNo && !strcmp(why, "on screen"));
        ok("Zetsu / MilkyWay4: minimized and in the background (it stuck): its running still counts", V(hidden, 4321, NO, kMSBDWAWindowsHidden, 0, 1, NO, 0, t, after, NO, NULL, &why) == MSBDWAUnloadLater && strstr(why, "runs in the background")
           && V(hidden, 4321, NO, kMSBDWAWindowsHidden, 0, 0, NO, 0, t, after, NO, NULL, NULL) == MSBDWAUnloadNow);
        ok("engine holds: only foreground + every window off screen", MSBDWebAppEngineHoldsForeground(&(MSBDWebAppFacts){ hidden, 4321, YES, kMSBDWAWindowsHidden, 0, 1, NO, 0 })
           && !MSBDWebAppEngineHoldsForeground(&(MSBDWebAppFacts){ hidden, 4321, NO, kMSBDWAWindowsHidden, 0, 1, NO, 0 })
           && !MSBDWebAppEngineHoldsForeground(&(MSBDWebAppFacts){ hidden, 4321, YES, kMSBDWAWindowsNone, 0, 1, NO, 0 }));

        // the memory warning's order: hidden longest first, then by id
        NSArray *order = MSBDWebAppPressureOrder(@[ @{ @"id": @"local.webapp.cccccccccccccccc", @"since": @300 }, @{ @"id": @"local.webapp.aaaaaaaaaaaaaaaa", @"since": @100 },
                                                   @{ @"id": @"local.webapp.bbbbbbbbbbbbbbbb", @"since": @300 }, @{ @"since": @50 } ]);
        ok("memory warning: least recently used first, ties by id, entries without an id skipped",
           [order isEqual:@[@"local.webapp.aaaaaaaaaaaaaaaa", @"local.webapp.bbbbbbbbbbbbbbbb", @"local.webapp.cccccccccccccccc"]]);

        printf("test-webappunload: %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
