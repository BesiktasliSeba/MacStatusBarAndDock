#include <stdio.h>
#include <string.h>
#include "../common/QuitPurge.h"

static int checks = 0, fails = 0;
static void Check(const char *name, bool ok) {
    checks++;
    if (!ok) {
        fails++;
        printf("FAIL: %s\n", name);
    }
}

int main(void) {
    // 1. Minimize / Hide / OS jetsam never purges switcher cards or our window lists
    MSBDQuitPurgeDecision minD = MSBDQuitPurgePlan(false, true, true, 2, 1);
    Check("minimize or hide keeps App Switcher cards and all window lists intact",
          !minD.purgeOurLists && !minD.goHomeFirst && !minD.usePerDisplayItemDelete && !minD.useLegacyBundleDelete);

    // 2. Per-display-item removal on iPadOS 15-18 (solo card + shared Stage Manager / Split View stage)
    MSBDQuitPurgeDecision soloD = MSBDQuitPurgePlan(true, true, false, 1, 0);
    Check("windowed user quit with solo card deletes via -deleteAppLayoutForDisplayItem: without going Home first",
          soloD.purgeOurLists && !soloD.goHomeFirst && soloD.usePerDisplayItemDelete && !soloD.useLegacyBundleDelete);

    MSBDQuitPurgeDecision sharedD = MSBDQuitPurgePlan(true, true, false, 1, 1);
    Check("user quit with both a solo card and a shared stage uses per-item delete instead of bailing out",
          sharedD.purgeOurLists && sharedD.usePerDisplayItemDelete && !sharedD.useLegacyBundleDelete);

    // 3. Foreground non-windowed app goes Home first so transitionDidEnd cannot re-add a ghost card at index 0
    MSBDQuitPurgeDecision fgD = MSBDQuitPurgePlan(true, true, true, 1, 0);
    Check("foreground non-windowed user quit goes Home first and purges lists",
          fgD.purgeOurLists && fgD.goHomeFirst && fgD.usePerDisplayItemDelete);

    // 4. Legacy fallback when -deleteAppLayoutForDisplayItem: is absent still protects shared multi-item stages
    MSBDQuitPurgeDecision legSolo = MSBDQuitPurgePlan(true, false, false, 1, 0);
    MSBDQuitPurgeDecision legShared = MSBDQuitPurgePlan(true, false, false, 0, 1);
    Check("fallback bundle delete runs for solo layouts only and skips shared stages",
          legSolo.useLegacyBundleDelete && !legShared.useLegacyBundleDelete);

    // 5. Post-transition re-insertion purge
    Check("transition completion re-adding a recently quit app while off-screen triggers immediate re-purge",
          MSBDQuitShouldPurgeAfterTransition(10.4, 15.0, false, true));
    Check("transition completion when user already reopened the app on screen leaves the new layout intact",
          !MSBDQuitShouldPurgeAfterTransition(10.4, 15.0, true, true));
    Check("transition completion after the quit window expired or with no card in recents is a no-op",
          !MSBDQuitShouldPurgeAfterTransition(16.0, 15.0, false, true) &&
          !MSBDQuitShouldPurgeAfterTransition(10.4, 15.0, false, false));

    // 6. Command-Q matching vs Control-Command-Q (Lock Screen) and custom shortcuts
    Check("Command-Q (HID 0x14 + Command alone) matches user quit",
          MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand, false, false));
    Check("Control-Command-Q (Lock Screen), Shift-Command-Q, Option-Command-Q, and Globe-Command-Q never quit",
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand | kMSBDQuitModControl, false, false) &&
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand | kMSBDQuitModShift, false, false) &&
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand | kMSBDQuitModOption, false, false) &&
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand | kMSBDQuitModGlobe, false, false));
    Check("custom shortcut on Command-Q or active shortcut recording overrides built-in Command-Q",
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand, true, false) &&
          !MSBDQuitCmdQMatches(kMSBDQuitHIDQ, "q", kMSBDQuitModCommand, false, true));

    // 7. VM and remote-desktop viewers keep Command-Q for the remote/guest session while normal apps quit
    Check("VM and remote-desktop viewers keep Command-Q for guest session",
          MSBDQuitAppKeepsCmdQ("com.utmapp.UTM") &&
          MSBDQuitAppKeepsCmdQ("com.edovia.screens5") &&
          MSBDQuitAppKeepsCmdQ("com.p5sys.jump") &&
          MSBDQuitAppKeepsCmdQ("com.example.virtual"));
    Check("regular apps do not keep Command-Q from user quit",
          !MSBDQuitAppKeepsCmdQ("com.apple.tips") &&
          !MSBDQuitAppKeepsCmdQ("com.apple.mobilenotes") &&
          !MSBDQuitAppKeepsCmdQ("com.apple.mobilesafari"));

    // 8. Fail-closed kMSBDQuitYoursState notify word when MacStatusBar is off / Stock Status Bar mode vs active
    Check("unwritten 0 state (MacStatusBar off or Stock Status Bar) never lets AppBridge swallow Command-Q",
          !MSBDQuitAppBridgeMayForwardCmdQ(0ULL) &&
          !MSBDQuitAppBridgeMayForwardCmdQ(MSBDQuitStateWord(false, false)) &&
          !MSBDQuitAppBridgeMayForwardCmdQ(MSBDQuitStateWord(true, true)) &&
          MSBDQuitAppBridgeMayForwardCmdQ(MSBDQuitStateWord(true, false)));

    // 9. What a quit does to its app is the quit instance's own (Relaunch, 1.8.9.5)
    Check("the quit acts while it is open and the app has no process (a card SpringBoard put back)",
          MSBDQuitActsOnApp(true, 100, 0) && MSBDQuitActsOnApp(true, 0, 0));
    Check("the quit acts while the process that was quit is still there",
          MSBDQuitActsOnApp(true, 100, 100));
    Check("the quit never acts once the app was opened again, whatever its process",
          !MSBDQuitActsOnApp(false, 100, 0) && !MSBDQuitActsOnApp(false, 100, 100) && !MSBDQuitActsOnApp(false, 100, 200) && !MSBDQuitActsOnApp(false, 0, 0) && !MSBDQuitActsOnApp(false, -1, 200));
    Check("the quit never acts on a new process (a launch we did not see)",
          !MSBDQuitActsOnApp(true, 100, 200) && !MSBDQuitActsOnApp(true, 0, 200));
    Check("the quit never acts on a process that is starting (a process record, no pid yet)",
          !MSBDQuitActsOnApp(true, 100, -1) && !MSBDQuitActsOnApp(true, 0, -1));
    Check("an app that was only starting when it was quit is still ended (known by no pid)",
          MSBDQuitActsOnApp(true, -1, 200) && MSBDQuitActsOnApp(true, -1, -1) && MSBDQuitActsOnApp(true, -1, 0));

    Check("an open ends the quit when the app has no process, or another one, or one that is starting",
          MSBDQuitEndsAtOpen(100, 0) && MSBDQuitEndsAtOpen(100, 200) && MSBDQuitEndsAtOpen(100, -1) && MSBDQuitEndsAtOpen(0, 0) && MSBDQuitEndsAtOpen(0, 200) && MSBDQuitEndsAtOpen(-1, 0));
    Check("an open never ends the quit while the process that was quit still runs (the kill is still to come)",
          !MSBDQuitEndsAtOpen(100, 100));
    Check("an app that was only starting when it was quit: an open while something of it runs or starts does not end the quit",
          !MSBDQuitEndsAtOpen(-1, 200) && !MSBDQuitEndsAtOpen(-1, -1));

    // 10. Relaunch = a whole quit, then an open
    Check("relaunch waits for the exit first, whatever the window",
          MSBDRelaunchNextStep(false, true) == MSBDRelaunchWaitsForExit && MSBDRelaunchNextStep(false, false) == MSBDRelaunchWaitsForExit);
    Check("relaunch waits for the engine's old window after the exit",
          MSBDRelaunchNextStep(true, true) == MSBDRelaunchWaitsForWindow);
    Check("relaunch opens when the process has ended and no window of it is left",
          MSBDRelaunchNextStep(true, false) == MSBDRelaunchOpens);

    // 11. Order of operations, simulated in 10 ms ticks: a windowed (or full-screen) app is relaunched, quit only, reopened by hand, launched
    //     by the system unseen, or opened (in front) again before its kill, over a range of engine teardown, exit and spawn times.
    {
        static const int winGone[] = { -1, 0, 15, 45, 150, 190, 400 };   // when the engine has let its old window go (-1: full screen, no window)
        static const int exitAfter[] = { -25, 5, 10, 40, 300 };          // the process ends this long after the kill (below 0: with its window's close, before the kill)
        static const int spawn[] = { 0, 10, 30, 60 };                    // the new process appears this long after the open
        int runs = 0, badOrder = 0, sceneTaken = 0, notOpened = 0, twice = 0, ghost = 0, openedOverRunning = 0, newKilled = 0, notKilled = 0;
        for (int mode = 0; mode < 5; mode++)   // 0 Relaunch, 1 Quit only, 2 Quit then the user's own open, 3 Quit then a launch we do not see,
                                               // 4 Quit, and the app opened (or in front) again 100 ms before its kill
        for (unsigned wi = 0; wi < sizeof(winGone) / sizeof(winGone[0]); wi++)
        for (unsigned ei = 0; ei < sizeof(exitAfter) / sizeof(exitAfter[0]); ei++)
        for (unsigned si = 0; si < sizeof(spawn) / sizeof(spawn[0]); si++) {
            runs++;
            const int W = winGone[wi], windowed = W >= 0, killAt = windowed ? 30 : 0;
            if (exitAfter[ei] < 0 && !windowed) continue;   // (only a window's close can end the app before the kill)
            int exitAt = killAt + exitAfter[ei], killed = 0;
            const int oldPid = 100, newPid = 200;
            int quitOpen = 1, quitPid = oldPid;        // DMForceQuitBundle: the quit's instance
            int oldCard = 1, newCard = 0;              // App Switcher cards: the quit instance's, the next instance's
            int pending = mode == 0, waiting = 0, opens = 0, openAt = -1, exitSeen = 0;
            int userOpenAt = mode == 2 ? exitAt + 12 : (mode == 4 && windowed ? killAt - 10 : -1), sysOpenAt = mode == 3 ? exitAt + 12 : -1;
            int openedWhileRunning = 0;
            for (int t = 0; t <= 700; t++) {
                // (the app's process as SpringBoard has it: the old pid, the new one, -1 while the new one starts, 0 none)
                int oldRunning = t < exitAt, newRunning = openAt >= 0 && t >= openAt + spawn[si];
                int pidNow = oldRunning ? oldPid : (newRunning ? newPid : (openAt >= 0 ? -1 : 0));
                int windowLeft = windowed && t < W;
                if (t == killAt) {                                    // the kill, with the first removal
                    if (MSBDQuitActsOnApp(quitOpen, quitPid, pidNow)) { killed = 1; oldCard = 0; if (newCard) { newCard = 0; newKilled++; } }
                }
                if (t == killAt + 10 && openAt < 0) oldCard = 1;      // SpringBoard puts the card back (what the second removal is for)
                int doOpen = 0;
                if (t == exitAt) exitSeen = 1;
                if (pending && t == exitAt + 18) { pending = 0; MSBDRelaunchStep st = MSBDRelaunchNextStep(true, windowLeft); if (st == MSBDRelaunchOpens) doOpen = 1; else if (st == MSBDRelaunchWaitsForWindow) waiting = 1; }
                else if (pending && t == 220) { pending = 0; MSBDRelaunchStep st = MSBDRelaunchNextStep(pidNow == 0, windowLeft); if (st == MSBDRelaunchOpens) doOpen = 1; else if (st == MSBDRelaunchWaitsForWindow) waiting = 1; }
                else if (waiting && t % 20 == 0) { MSBDRelaunchStep st = MSBDRelaunchNextStep(true, windowLeft); if (st == MSBDRelaunchOpens) { waiting = 0; doOpen = 1; } }
                if (doOpen) {
                    if (oldRunning) openedOverRunning++;
                    if (oldRunning || windowLeft) badOrder++;
                    if (opens++) twice++;
                }
                if (doOpen || t == userOpenAt) {                                                         // DMOpenApp: DMQuitOpenedAgain
                    if (MSBDQuitEndsAtOpen(quitPid, pidNow)) quitOpen = 0;
                    if (oldRunning) openedWhileRunning = 1;                  // (the instance that was quit, in front again: no new one)
                    else { openAt = t; oldCard = 0; newCard = 1; }
                }
                if (t == sysOpenAt) { openAt = t; oldCard = 0; newCard = 1; }                             // a launch we do not see: no DMQuitOpenedAgain
                // the late clean-up: the second removal 0.6 s after the kill, and a transition's end inside the purge window (kill + 1.2 s here)
                if (t == killAt + 60 || t == killAt + 120) {
                    newRunning = openAt >= 0 && t >= openAt + spawn[si];
                    pidNow = oldRunning ? oldPid : (newRunning ? newPid : (openAt >= 0 ? -1 : 0));
                    if (MSBDQuitActsOnApp(quitOpen, quitPid, pidNow)) { if (newCard) { newCard = 0; sceneTaken++; } oldCard = 0; }
                }
            }
            (void)exitSeen;
            if (mode == 1 && !killed) notKilled++;                         // Quit only: the kill always runs
            if (openedWhileRunning && !killed) notKilled++;                // ... and so it does for an app in front again before it
            if (mode == 0 && exitAfter[ei] < 190 && !opens) notOpened++;   // (an app whose quit took over 2.2 s is left as it is: not counted)
            if (mode == 1 && oldCard) ghost++;                             // Quit only: the card SpringBoard put back must be gone
        }
        Check("order: Relaunch never opens the app while its old process runs", openedOverRunning == 0);
        Check("order: Relaunch opens only after the exit AND after the engine's old window has gone", badOrder == 0);
        Check("order: Relaunch opens the app once the quit is over, and only once", notOpened == 0 && twice == 0);
        Check("order: no late removal takes the card (and scene) of the reopened instance: Relaunch, the user's open, an unseen launch", sceneTaken == 0);
        Check("order: a plain Quit still loses the card SpringBoard put back", ghost == 0);
        Check("order: the kill never ends the instance opened again before it (the app ended with its window's close)", newKilled == 0);
        Check("order: a Quit always runs its kill, also for an app opened (in front) again before it", notKilled == 0);
        Check("order: the simulation ran its whole grid", runs == 5 * 7 * 5 * 4);
    }

    printf("test-quitpurge: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
