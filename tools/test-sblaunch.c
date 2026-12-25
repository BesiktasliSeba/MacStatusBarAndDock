// Mac test of which -[SpringBoard launchApplicationWithIdentifier:suspended:] calls open the app as every other launch does with a window engine
// (1.8.0 item 8, GitHub #10): statusbar/SBLaunchRule.h, which StatusBar.x DMSBLaunchOpensWindow asks. Run by test-sblaunch.sh, which also checks
// the hook as built.
#include <stdio.h>
#include <stdint.h>
#include "../statusbar/SBLaunchRule.h"

static int fails = 0, passes = 0;
// A stack of callers played through the walk: each caller's image path (the immediate caller first), its address a fake one the image is read from.
static const char *gImages[16];
static const char *FakeImageOf(const void *a) { uintptr_t i = (uintptr_t)a - 1; return i < 16 ? gImages[i] : NULL; }
static const char *Walk(const char *const *images, int n, const char *ours) {
    void *callers[16];
    for (int i = 0; i < n && i < 16; i++) { gImages[i] = images[i]; callers[i] = (void *)(uintptr_t)(i + 1); }
    return MSBDSBLaunchEngineCaller(callers, n, FakeImageOf, ours);
}
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

int main(void) {
    // the engines' own images (dladdr's paths on Dopamine and palera1n)
    CHECK(MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/Zetsu.dylib"), "Zetsu's own call (it builds its windows with it)");
    CHECK(MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/Aerial.dylib"), "Aerial's own call");
    CHECK(MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/MilkyWay4.dylib") && MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/MilkyWay3SubModule.dylib"), "MilkyWay4's own calls");
    CHECK(MSBDSBLaunchCallerIsEngine("/private/preboot/ABC/jb-XYZ/procursus/usr/lib/TweakInject/Zetsu.dylib"), "  ... wherever the jailbreak keeps it");
    CHECK(!MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/InstaLauncher.dylib"), "a launcher tweak is not an engine");
    CHECK(!MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib"), "our own code is not an engine (the Today View's rows)");
    CHECK(!MSBDSBLaunchCallerIsEngine("/System/Library/CoreServices/SpringBoard.app/SpringBoard"), "SpringBoard is not an engine");
    CHECK(!MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/NotZetsu.dylib") && !MSBDSBLaunchCallerIsEngine("/var/jb/usr/lib/TweakInject/Zetsu.dylib.bak"), "only the engines' own names, whole");
    CHECK(!MSBDSBLaunchCallerIsEngine(NULL) && !MSBDSBLaunchCallerIsEngine("") && !MSBDSBLaunchCallerIsEngine("Zetsu.dylib"), "no path: not an engine");
    // the rule
    const char *launcher = "/var/jb/usr/lib/TweakInject/InstaLauncher.dylib", *zetsu = "/var/jb/usr/lib/TweakInject/Zetsu.dylib";
    CHECK(MSBDSBLaunchToWindow(0, 0, 0, 0, 1, launcher), "a launcher's call with a window engine: as a launch (its window forward, or a new window)");
    CHECK(MSBDSBLaunchToWindow(0, 0, 0, 0, 1, NULL), "  ... a caller not known: the same");
    CHECK(!MSBDSBLaunchToWindow(1, 0, 0, 0, 1, launcher), "in the background (suspended): left as it is");
    CHECK(!MSBDSBLaunchToWindow(0, 1, 0, 0, 1, launcher), "our own full-screen launch: left as it is");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 0, 1, 1, launcher), "the Stage Manager engine: its own way (SMDesktop.h)");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 0, 0, 0, launcher), "no window engine: left as it is");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 0, 0, 1, zetsu), "Zetsu's own call: left as it is (a window being built)");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 1, 0, 1, launcher), "the Lock Screen or the Cover Sheet up: SpringBoard's own launch (it asks for the unlock or puts the Cover Sheet away first; 1.8.0 review 6)");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 1, 0, 1, NULL), "  ... a caller not known: the same");
    // the engine making the call, found up its callers (1.8.0 review 8): another tweak that hooks this call after ours and calls through puts
    // its own frame between the engine and us
    const char *other = "/var/jb/usr/lib/TweakInject/SomeLauncherHook.dylib", *other2 = "/var/jb/usr/lib/TweakInject/AnotherHook.dylib";
    const char *uikit = "/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore", *sb = "/System/Library/CoreServices/SpringBoard.app/SpringBoard";
    const char *objc = "/usr/lib/libobjc.A.dylib", *ours = "/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib", *aerial = "/var/jb/usr/lib/TweakInject/Aerial.dylib";
    CHECK(Walk((const char *[]){zetsu, uikit}, 2, ours) == zetsu, "Zetsu's own call, ours the only hook: Zetsu (the immediate caller, as before)");
    CHECK(Walk((const char *[]){other, zetsu, uikit}, 3, ours) == zetsu, "  ... another tweak's hook of the call between: still Zetsu's own call");
    CHECK(Walk((const char *[]){other, other2, zetsu}, 3, ours) == zetsu && Walk((const char *[]){NULL, zetsu}, 2, ours) == zetsu, "  ... two hooks between, or a hook's trampoline with no image: Zetsu");
    CHECK(Walk((const char *[]){other, aerial}, 2, ours) == aerial, "  ... Aerial's own the same");
    CHECK(!Walk((const char *[]){other, uikit, zetsu}, 3, ours), "a launcher's call from a tap (UIKit under it): not an engine's, whatever is further up (an engine's touch hook)");
    CHECK(!Walk((const char *[]){sb, zetsu}, 2, ours) && !Walk((const char *[]){other, objc, zetsu}, 3, ours), "  ... SpringBoard's own call, or iPadOS's code between: not an engine's");
    CHECK(!Walk((const char *[]){ours, zetsu}, 2, ours), "  ... our own call (the Today View's rows): ours, not the engine's above it");
    CHECK(!Walk((const char *[]){other, other, other, other, other, other, zetsu}, 7, ours) && kMSBDSBLaunchCallerDepth >= 3 && kMSBDSBLaunchCallerDepth <= 8,
          "  ... looked for in the first %d callers only", kMSBDSBLaunchCallerDepth);
    CHECK(!Walk((const char *[]){other}, 1, ours) && !Walk(NULL, 0, ours), "  ... no engine there, or no callers: none");
    CHECK(!MSBDSBLaunchToWindow(0, 0, 0, 0, 1, Walk((const char *[]){other, zetsu, uikit}, 3, ours)), "Zetsu's call through another tweak's hook: left to SpringBoard (its window being built, never surfaced)");
    CHECK(MSBDSBLaunchToWindow(0, 0, 0, 0, 1, Walk((const char *[]){other, uikit}, 2, ours)), "  ... a launcher's through another hook: as a launch (its window forward, or a new window)");
    // an open request from outside SpringBoard (SBMainWorkspace's hook: LaunchServices, links, Spotlight, notifications, AirDrop, the share sheet; 1.8.1 item 3)
    // A tap in Notification Center or on the Lock Screen: two calls (code review 1.8.1, 1): SpringBoard's own first, for the unlock, then ours
    CHECK(!MSBDSBOpenToWindow(0, 0, 1, 1, 1) && MSBDSBOpenToWindow(0, 0, 0, 1, 1), "the first call with the UI locked is SpringBoard's (for the unlock), the second, unlocked, with the Cover Sheet leaving, the window launch");
    CHECK(MSBDSBOpenToWindow(0, 0, 0, 1, 0), "an open request for an app with a window: its window comes forward");
    CHECK(MSBDSBOpenToWindow(0, 0, 0, 0, 1), "  ... an app that may open as a window (Open Apps as Windows): a new window");
    CHECK(!MSBDSBOpenToWindow(0, 0, 0, 0, 0), "  ... neither: SpringBoard's own open");
    CHECK(!MSBDSBOpenToWindow(0, 0, 1, 1, 0) && !MSBDSBOpenToWindow(0, 0, 1, 0, 1), "the Lock Screen or the Cover Sheet up: SpringBoard's own open (it asks for the unlock first), window or not -- the launch call's rule");
    CHECK(!MSBDSBOpenToWindow(1, 0, 0, 1, 1), "a launch in the background: SpringBoard's own (nothing comes forward)");
    CHECK(!MSBDSBOpenToWindow(0, 1, 0, 1, 1), "our own full-screen launch: SpringBoard's own");
    // a launch asked for on another display (1.9.5.2: an extended display's Dock, App Library, Spotlight; 458)
    CHECK(MSBDLaunchStaysOnItsDisplay(1, 1, 0), "tapped in the TV's Dock, no window on the iPad: it opens on the TV, SpringBoard's own launch");
    CHECK(!MSBDLaunchStaysOnItsDisplay(1, 1, 1), "  ... an app with a window on the iPad: that window comes forward, as before");
    CHECK(!MSBDLaunchStaysOnItsDisplay(1, 0, 0) && !MSBDLaunchStaysOnItsDisplay(1, 0, 1), "  ... tapped on the iPad: the window launch, as before");
    CHECK(!MSBDLaunchStaysOnItsDisplay(0, 1, 0), "  ... no window engine, the Stage Manager engine: as before (its own way)");
    // who asked (1.8.8.1 B67): only a background launch is no open; sharingd's request -- AirDrop's "open with", the share sheet's Open in <App>
    // ("from lsd on behalf of sharingd" on 15.6.1) -- is an open like any other, its file (the request's URL) handed to the window
    CHECK(MSBDOpenRequesterIsBackground("dasd") && MSBDOpenRequesterIsBackground("com.apple.dasd"), "Background App Refresh (dasd): a launch in the background");
    CHECK(!MSBDOpenRequesterIsBackground("sharingd") && !MSBDOpenRequesterIsBackground("com.apple.sharingd"), "sharingd (AirDrop, the share sheet's Open in <App>): NOT a background launch -- an open like any other");
    CHECK(MSBDSBOpenToWindow(MSBDOpenRequesterIsBackground("com.apple.sharingd"), 0, 0, 0, 1), "  ... so an app the share sheet opens (TrollStore with an .ipa) opens as a window, as from its Dock icon");
    CHECK(MSBDSBOpenToWindow(MSBDOpenRequesterIsBackground("sharingd"), 0, 0, 1, 0), "  ... and an app with a window that AirDrop opens: its window comes forward");
    CHECK(!MSBDOpenRequesterIsBackground("lsd") && !MSBDOpenRequesterIsBackground("uiopen") && !MSBDOpenRequesterIsBackground("com.apple.springboard") && !MSBDOpenRequesterIsBackground("com.apple.Spotlight") && !MSBDOpenRequesterIsBackground(NULL) && !MSBDOpenRequesterIsBackground(""),
          "  ... nor any other requester (LaunchServices, a shell's uiopen, SpringBoard, Spotlight), nor an unknown one");
    CHECK(!MSBDOpenRequesterIsBackground("dasdx") && !MSBDOpenRequesterIsBackground("com.apple.dasd.helper"), "  ... the name whole, not a part of it");
    // the Stage Manager engine: which open requests may wait for Fit's question for a third window (a Spotlight pick, a link; 1.8.1)
    // Fit's question closed by the screen going off (code review 1.8.1, 8)
    CHECK(MSBDFitLaunchWaitsForBack(1, 1, 1, 0), "the screen off as the question closes: the launch it holds waits for the user");
    CHECK(MSBDFitLaunchWaitsForBack(1, 0, 1, 0), "  ... on again but the user not back yet (the Lock Screen after a wake, no passcode: isUILocked may say no): waits");
    CHECK(MSBDFitLaunchWaitsForBack(1, 0, 0, 1), "  ... locked with the screen's notification still to come: waits");
    CHECK(!MSBDFitLaunchWaitsForBack(1, 0, 0, 0), "  ... answered with the user here: it starts");
    CHECK(!MSBDFitLaunchWaitsForBack(0, 1, 1, 1), "no launch held (a window already up): nothing waits, the arrangement is applied");
    CHECK(MSBDSMOpenMayAsk(0, 0, 0, 1, 0, 0, 0), "Stage Manager: an open request for a new window's app may wait for the question");
    CHECK(MSBDSMOpenMayAsk(MSBDOpenRequesterIsBackground("com.apple.sharingd"), 0, 0, 1, 0, 0, 0), "  ... sharingd's too (AirDrop, the share sheet's Open in <App>: held, the request keeps its file), as on the other engines (B67)");
    CHECK(!MSBDSMOpenMayAsk(1, 0, 0, 1, 0, 0, 0), "  ... not a launch in the background");
    CHECK(!MSBDSMOpenMayAsk(0, 1, 0, 1, 0, 0, 0), "  ... not our own full-screen launch");
    CHECK(!MSBDSMOpenMayAsk(0, 0, 1, 1, 0, 0, 0), "  ... not with the Lock Screen or the Cover Sheet up");
    CHECK(!MSBDSMOpenMayAsk(0, 0, 0, 0, 0, 0, 0), "  ... not an app without an icon (a service)");
    CHECK(!MSBDSMOpenMayAsk(0, 0, 0, 1, 1, 0, 0), "  ... not a full-screen-only app (no window: no tile)");
    CHECK(!MSBDSMOpenMayAsk(0, 0, 0, 1, 0, 1, 0), "  ... not an app already on the desktop (it comes forward)");
    CHECK(!MSBDSMOpenMayAsk(0, 0, 0, 1, 0, 0, 1), "  ... not an app with a window on another desktop (that desktop comes)");
    // the answer to an open request that became the window launch (16 Dec: NO to the requester although the app opened)
    CHECK(MSBDOpenAnswerNow(1, 0), "the opened app runs: answered at once");
    CHECK(!MSBDOpenAnswerNow(0, 0) && !MSBDOpenAnswerNow(0, kMSBDOpenAnswerLooks - 1), "  ... not started yet: the answer waits for its process");
    CHECK(MSBDOpenAnswerNow(1, 7), "  ... started meanwhile: answered then");
    CHECK(MSBDOpenAnswerNow(0, kMSBDOpenAnswerLooks) && kMSBDOpenAnswerLooks * kMSBDOpenAnswerEvery <= 3.001, "  ... never started (Fit's question still up): answered after 3 s all the same");
    printf("test-sblaunch: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
