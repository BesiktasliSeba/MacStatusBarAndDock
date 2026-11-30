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

    printf("test-quitpurge: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
