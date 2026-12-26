// QuitPurge.h -- pure rules for purging user-closed apps from SpringBoard's switcher model and our own window lists across all engines (iPadOS 15-18).
// Minimizing, hiding, going Home, or an OS background termination (jetsam, timeout) is never a user quit and keeps every card intact.
#ifndef MSBD_QUIT_PURGE_H
#define MSBD_QUIT_PURGE_H

#include "CommandKey.h"   // (which key a Command letter means in the layout in use, 770)
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    bool purgeOurLists;          // Mac Switcher records/tiles, Recent Windows Strip live + kept cards, Stage Manager hidden stages
    bool goHomeFirst;            // Foreground non-windowed app alone on screen: go Home before removing/killing so transitionDidEnd cannot re-add its card
    bool usePerDisplayItemDelete;// Remove each matching SBDisplayItem via -deleteAppLayoutForDisplayItem: (MSBDQuitTakesFromCard: no card with another live app)
    bool useLegacyBundleDelete;  // Fallback when -deleteAppLayoutForDisplayItem: is absent and no shared multi-item layout holds the app
} MSBDQuitPurgeDecision;

static inline MSBDQuitPurgeDecision MSBDQuitPurgePlan(bool isUserQuit,
                                                      bool hasDeleteForItem,
                                                      bool isForegroundNonWindowed,
                                                      bool othersOnScreen,
                                                      int matchingSoloLayouts,
                                                      int matchingSharedItems) {
    MSBDQuitPurgeDecision d = { false, false, false, false };
    if (!isUserQuit) return d;
    d.purgeOurLists = true;
    d.goHomeFirst = isForegroundNonWindowed && !othersOnScreen;   // (Split View, Slide Over: Home would take the other app off the screen too)
    if (hasDeleteForItem) {
        d.usePerDisplayItemDelete = (matchingSoloLayouts > 0 || matchingSharedItems > 0);
    } else if (matchingSharedItems <= 0) {
        d.useLegacyBundleDelete = true;
    }
    return d;
}

// Split View and Slide Over put several apps on the screen, also under the windows of Aerial, Zetsu and MilkyWay4. SpringBoard's front app is always the
// first half, whichever one is used: Command-Q quits the app that has the keyboard, as on a Mac. Nothing else changes: with a window of the engine in front,
// with one app on the screen, or when the keyboard is with none of them (SpringBoard, a panel), it is the front app.
static inline bool MSBDQuitKeysAppFirst(bool windowEngine, int appsOnScreen, bool keysAppOnScreen) {
    return !windowEngine && appsOnScreen > 1 && keysAppOnScreen;
}

// Without windowing two apps on the screen share ONE card of the App Switcher. Seen on 16.7.7: taking that card away ends both, and a half whose process
// ends sends the other one off the screen as well. Only the dots' own Close takes one half out: the other app fills the screen, the closed one is ended
// as the user's quit. So a quit of one of them closes its half first, and the kill waits until it is gone (kMSBDQuitHalfLooks looks, 0.1 s apart; then
// it is done as it would be without a Close, iPadOS 15: the other app goes on in the background).
#define kMSBDQuitHalfLooks 15
static inline bool MSBDQuitClosesHalfFirst(bool windowed, int appsOnScreen, bool appOnScreen) {
    return !windowed && appsOnScreen > 1 && appOnScreen;
}
static inline bool MSBDQuitHalfWaits(bool appOnScreen, int looksLeft) {
    return appOnScreen && looksLeft > 0;
}
// A card with other apps in it: taken away by one app's window it goes whole and every app of it ends, Split View's (16.7.7) and, with Stage Manager, a
// whole stage (16.6, 18.5: an app opened again just after its quit stood on it, and its neighbours were ended). A quit's own window has left the stage by
// its own Close before the kill. Such a card is left alone, whenever the removal comes -- it stays in the App Switcher, as for an app iPadOS ended --
// until the others are quit too (Force Quit All).
// othersInCard: its windows of other apps that were not quit.
static inline bool MSBDQuitTakesFromCard(int othersInCard) {
    return othersInCard <= 0;
}
// Does another app of the card count? Not while a quit of it is open (quitOpen), and not once it has ended by a quit or a crash: nothing of it is left to
// lose. One that runs counts, whatever its last end was, and so does one iPadOS ended (for memory): the user opens it again from the card.
// The stale-card clean-up asks the same: until 1.9.4 it took the shared card 15 to 30 s after one of the two was quit or crashed, and ended the other.
static inline bool MSBDQuitOtherCounts(bool quitOpen, bool running, bool endedByQuitOrCrash) {
    return !quitOpen && (running || !endedByQuitOrCrash);
}
// Slide Over put away at the screen's side: it is still in the layout, out of sight (Apple's SBFloatingConfigurationIsStashed, 15.6.1 to 16.7.7: 3 left, 4 right).
static inline bool MSBDQuitSlideOverParked(long long floatingConfiguration) {
    return floatingConfiguration == 3 || floatingConfiguration == 4;
}

// Command-Q (the key that types q; HID usage 0x14 where no letter of ours is on that key, CommandKey.h) with Command alone: never matches Control-Command-Q (Lock Screen), Shift-Command-Q, Option-Command-Q, or Globe-Command-Q.
#define kMSBDQuitFromAppNote "com.besiktasliseba.macstatusbar.cmdquit"
#define kMSBDQuitYoursState  "com.besiktasliseba.macstatusbar.cmdquit.yours"
#define kMSBDQuitHIDQ 0x14
#define kMSBDQuitModShift   (1ULL << 17)
#define kMSBDQuitModControl (1ULL << 18)
#define kMSBDQuitModOption  (1ULL << 19)
#define kMSBDQuitModCommand (1ULL << 20)
#define kMSBDQuitModGlobe   (1ULL << 23)
#define kMSBDQuitModMask    (kMSBDQuitModShift | kMSBDQuitModControl | kMSBDQuitModOption | kMSBDQuitModCommand | kMSBDQuitModGlobe)

static inline bool MSBDQuitCmdQMatches(long keyCode, const char *charsIgnoreMods, unsigned long long modifierFlags, bool customTakesCmdQ, bool isRecording) {
    if (customTakesCmdQ || isRecording) return false;
    if ((modifierFlags & kMSBDQuitModMask) != kMSBDQuitModCommand) return false;
    return MSBDCommandKey(keyCode, charsIgnoreMods) == kMSBDQuitHIDQ;
}

// Post-transition re-insertion check: when SpringBoard finishes a layout transition within the active quit window and the closed app is not part of the
// destination layout state, any card SpringBoard's -_addAppLayoutToFront:removeAppLayout: just re-added must be purged on the next main-queue turn.
static inline bool MSBDQuitShouldPurgeAfterTransition(double now, double purgeUntil, bool appInToLayoutState, bool appPresentInRecents) {
    if (purgeUntil <= 0.0 || now >= purgeUntil) return false;
    if (appInToLayoutState || !appPresentInRecents) return false;
    return true;
}

// What a quit does to its app -- the kill a moment after the window's own close, the second switcher removal 0.6 s after the kill, and the
// removal at the end of a layout transition while the quit's purge window is open -- belongs to the instance that was quit.
// -deleteAppLayoutForDisplayItem: ends in SpringBoard's scene destruction for the item (iPadOS 15.6.1:
// -_performSceneDestructionForModelRemovalResults:), so run against the card of the app's NEXT instance -- the user opened it again, or Relaunch
// did -- it took that instance's scene away under it: the relaunched app quit again, with the other window of its stage (Stage Manager, iPadOS
// 18.5), and with Aerial 5 SpringBoard aborted when Aerial let go of the new window's scene host, which was never invalidated ("Must be
// invalidated before deallocating", iPadOS 15.6.1).
// quitOpen: the app was quit by us and has not been opened again since; quitPid: its process when it was quit; pidNow: its process now -- a
// pid, 0: none, below 0: one that is starting (SpringBoard has a process record for the app from -_processWillLaunch: on, before the process has
// its pid). The quit acts while it is open and the app has no process at all, or still the one that was quit (one that was only starting when
// it was quit is known by no pid: any process is taken for it).
static inline bool MSBDQuitActsOnApp(bool quitOpen, int quitPid, int pidNow) {
    if (!quitOpen) return false;
    if (pidNow == 0 || quitPid < 0) return true;
    return quitPid > 0 && pidNow == quitPid;
}
// The app is opened, or comes to the front, while a quit of it is open: is that quit over? Only when the open makes, or shows, a later instance.
// While the process that was quit still runs the quit goes on (its kill comes a moment after its window's close; a window of the app in front
// for that moment is not "opened again"), as it always did. An app that was only starting when it was quit is known by no pid: whatever runs or
// starts is taken for it.
static inline bool MSBDQuitEndsAtOpen(int quitPid, int pidNow) {
    if (pidNow == 0) return true;
    if (quitPid > 0) return pidNow != quitPid;
    return quitPid == 0;
}

// Relaunch (Optimize Performance, the Memory menu) is a whole quit, then an open, in that order: the app is opened again only when nothing of
// the quit is left -- its process has ended, and its window engine has no window of it any more (the window closes with its engine's own close
// before the app is ended; a new window asked for while the old one was still on its way out met the engine's teardown of the old one).
typedef enum { MSBDRelaunchWaitsForExit = 0, MSBDRelaunchWaitsForWindow = 1, MSBDRelaunchOpens = 2 } MSBDRelaunchStep;
static inline MSBDRelaunchStep MSBDRelaunchNextStep(bool processEnded, bool engineWindowLeft) {
    if (!processEnded) return MSBDRelaunchWaitsForExit;
    if (engineWindowLeft) return MSBDRelaunchWaitsForWindow;
    return MSBDRelaunchOpens;
}

// An app opened again while the process its quit ended is still ending (the Dock clicked again at once): with Aerial the open waits until that end is
// over, then runs once, by Relaunch's own last step. When SpringBoard hears that a process has ended, Aerial 5.1 takes away the window it finds under
// the app's NAME. A window asked for before that was taken in the old one's place, with the new process's picture in it, and SpringBoard aborted as
// that window was let go ("Must be invalidated before deallocating", iPadOS 15.6.1: quit in full screen, the Dock clicked 1.3 s later, 3 ms before the
// process ended and 23 ms before SpringBoard heard of it).
// endingPid: the process a quit is ending, 0: none, noted from the quit until kMSBDEndSettleS after its end was heard (the time Relaunch leaves the
// engine too); sentAgo: seconds since; pidNow: the app's process as above. Never for a later instance, and no longer than kMSBDEndGiveUpS for a
// process that does not end.
#define kMSBDEndSettleS 0.18
#define kMSBDEndGiveUpS 10.0
static inline bool MSBDOpenWaitsForEnd(int endingPid, double sentAgo, int pidNow) {
    if (endingPid <= 0 || sentAgo >= kMSBDEndGiveUpS) return false;
    return pidNow == endingPid || pidNow == 0;
}

static inline char MSBDQuitLower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }

static inline bool MSBDQuitHasSubstrCI(const char *hay, const char *needle) {
    if (!hay || !needle || !*needle) return false;
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (needle[i] && p[i] && MSBDQuitLower(p[i]) == MSBDQuitLower(needle[i])) i++;
        if (!needle[i]) return true;
    }
    return false;
}

// Virtual machine and remote-desktop clients forward Command-Q to the remote/guest session rather than quitting the host viewer app.
static inline bool MSBDQuitAppKeepsCmdQ(const char *bundleID) {
    if (!bundleID || !*bundleID) return false;
    static const char *const kRemoteAndVMTokens[] = {
        ".virtual", "utmapp", "edovia.screens", "microsoft.rdc", "realvnc",
        "jumpdesktop", "p5sys.jump", "teamviewer", "nomachine", "moonlight",
        "anydesk", "parallels", "steamlink", "citrix", "vmware",
        "chromeremotedesktop", "shadow"
    };
    for (unsigned i = 0; i < sizeof(kRemoteAndVMTokens) / sizeof(kRemoteAndVMTokens[0]); i++) {
        if (MSBDQuitHasSubstrCI(bundleID, kRemoteAndVMTokens[i])) return true;
    }
    return false;
}

// Fail-closed notify state word for kMSBDQuitYoursState:
// Unwritten notifyd state is 0 (when MacStatusBar is disabled or in Stock Status Bar mode), so AppBridge forwards Command-Q
// ONLY when SpringBoard's MacStatusBar listener has published kMSBDQuitStateListening (bit 1) without kMSBDQuitStateCustomYours (bit 0).
#define kMSBDQuitStateCustomYours 1ULL
#define kMSBDQuitStateListening   2ULL

static inline uint64_t MSBDQuitStateWord(bool macBarListening, bool customTakesCmdQ) {
    if (!macBarListening) return 0ULL;
    return kMSBDQuitStateListening | (customTakesCmdQ ? kMSBDQuitStateCustomYours : 0ULL);
}

static inline bool MSBDQuitAppBridgeMayForwardCmdQ(uint64_t stateWord) {
    return stateWord == kMSBDQuitStateListening;
}

// Normalizes /private/var/... -> /var/... for proc_pidpath vs executableURL comparisons; never matches .appex bundles.
static inline const char *MSBDQuitNormExecPath(const char *path) {
    if (!path || !path[0]) return "";
    if (strncmp(path, "/private/var/", 13) == 0) return path + 8;
    return path;
}

static inline bool MSBDQuitOrphanExecMatches(const char *procPath, const char *appExecPath) {
    const char *a = MSBDQuitNormExecPath(procPath);
    const char *b = MSBDQuitNormExecPath(appExecPath);
    if (!a[0] || !b[0]) return false;
    if (strstr(a, ".appex/") != NULL || strstr(b, ".appex/") != NULL) return false;
    if (strstr(a, ".app/") == NULL) return false;
    return strcmp(a, b) == 0;
}

static inline bool MSBDQuitSameProcessInstance(int pid, int selfPid, unsigned uid, unsigned selfUid,
                                               long startSec, long startUsec, long wantSec, long wantUsec) {
    if (pid <= 1 || pid == selfPid || uid != selfUid) return false;
    return startSec == wantSec && startUsec == wantUsec;
}

#endif
