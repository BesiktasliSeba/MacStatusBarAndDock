// SpotlightGuard.h -- the guard of our three additions to Apple's Spotlight (Tweak Settings Pages, Actions, Windows): which ends of the Spotlight app
// count, when the three are switched off, and what Settings says then. One file for SpringBoard (MSBDSystemUtilities.m), the Status Bar page
// (MSBRootListController.m) and the Mac test (tools/test-spotguard.m).
//  - With one of the three on, our code runs in the Spotlight app. When that app fails twice within ten minutes while it is on the screen, the three
//    are switched off, so that Spotlight itself keeps working.
//  - Up to 1.9.4 every end of the Spotlight app on the screen counted (SpotlightUI's call for "the scene is gone" does not say why). iPadOS also
//    ends that app with nothing wrong in it: when memory is short (its limit is a soft one, 300 MB in front, 55 MB behind: it goes first), or killed
//    by another part of the system. Two such ends and the three switches were off for no reason the user could see (GitHub #30). Now only a failure
//    of the app itself counts: a crash, or the watchdog's end of an app that no longer answers.
//  - A failure while Spotlight is closing does not count either: the user is done with it, iPadOS starts the app again, and the next search works.
//    Another tweak's change to what Spotlight does as it closes can fail there every single time (GitHub #30: eleven crashes in an hour, all in the
//    app's own "about to close" step, our code not among them); that is no reason to take our three away.
//  - They also stayed without effect until the next respring when switched on again, and nothing said why they were off. Now one line under them says
//    it, only while the guard has them off, and switching one on again works at once.
#ifndef MSBD_SPOTLIGHT_GUARD_H
#define MSBD_SPOTLIGHT_GUARD_H
#import <Foundation/Foundation.h>
#include "../statusbar/SwitcherStale.h"   // (MSBDExitStatusIsCrash: the fault signals)

#define MSBD_SPOT_GUARD_KEY    "spotlightGuardOff"   // (stored true while the guard has the three off; taken away as soon as one is on again)
#define MSBD_SPOT_GUARD_NOTIFY "com.besiktasliseba.macstatusbar.spotlight.guard"   // (the guard just acted: an open Status Bar page follows)
#define MSBD_SPOT_GUARD_TEXT   "Tweak Settings Pages, Actions and Windows are off because Spotlight quit unexpectedly twice. You can turn them on again."
static const double kMSBDSpotGuardWindow = 600.0;   // (seconds: two failures within it)
static const double kMSBDSpotClosingFor = 2.0;      // (seconds after "about to close" or "closed" that still belong to it)

// An end of the Spotlight app by its exit status (the kernel's exit reason: namespace and code, xnu's sys/reason.h). A failure of the app itself: a
// fault signal, the watchdog (FrontBoard's "no longer answers"), or a fault the system reports under a namespace of its own (code signing 3, dyld 6,
// the Objective-C runtime 8, libSystem 18, a guarded resource 23, a pointer that fails its check 28). Everything else is not: memory (1), a kill or
// a quit, a time-out in the background, the app's own exit, and a status that could not be read (0, 0).
static inline BOOL MSBDSpotEndIsFault(unsigned domain, unsigned long long code) {
    switch (domain) {
        case 3: case 6: case 8: case 18: case 23: case 28: return YES;
        case 10: return (uint32_t)code == 0x8badf00dU;
        default: return MSBDExitStatusIsCrash(domain, code);
    }
}
// Whether the app was in front when it ended, by FrontBoard's own note in the exit (FBProcessExitContext.stateBeforeExiting, an FBProcessState): 1 yes,
// 0 no, -1 not said. Spotlight is not only a window of its own: the Home Screen, the Today View and the Lock Screen show the same app.
static inline int MSBDSpotEndWasInFront(id context) {
    SEL state = NSSelectorFromString(@"stateBeforeExiting"), front = NSSelectorFromString(@"isForeground");
    id st = [context respondsToSelector:state] ? ((id (*)(id, SEL))objc_msgSend)(context, state) : nil;
    return [st respondsToSelector:front] ? (((BOOL (*)(id, SEL))objc_msgSend)(st, front) ? 1 : 0) : -1;
}
// Whether Spotlight was closing: what SpringBoard last told the app to be (SpotlightUI's presentation intent: 1 about to open, 2 open, 3 about to close,
// 4 closed; the app's own switch on it, the same on 16.3.1 and 16.6), told at `told`, and no earlier than the app last came up (`cameUp`; seconds on one
// clock, 0: never). An older "closed" says nothing about a Spotlight that has come up since; nothing told: not closing, the failure counts.
// `lastClosing`: when it was last told to close. When the app crashes there, iPadOS starts it again and tells the new one "open" at once, 10 ms after
// the crash on 16.6, and "closed" a second later: whichever is heard first, the end or that "open", the crash belongs to the closing.
static inline BOOL MSBDSpotIntentCloses(unsigned long long intent) { return intent == 3 || intent == 4; }
static inline BOOL MSBDSpotClosing(unsigned long long intent, double told, double cameUp, double lastClosing, double now) {
    if (lastClosing > 0.0 && now - lastClosing < kMSBDSpotClosingFor) return YES;
    return MSBDSpotIntentCloses(intent) && told > 0.0 && told >= cameUp;
}
// A failure on the screen at `now` (seconds on one clock); *first: the one before it (0: none). YES: the second within ten minutes, the guard acts.
static inline BOOL MSBDSpotGuardFault(double *first, double now) {
    if (*first <= 0.0 || now - *first > kMSBDSpotGuardWindow) { *first = now; return NO; }
    *first = 0.0;   // (counted anew once a switch is on again)
    return YES;
}
// Whether Settings says it: the guard switched the three off and none of them is on again.
static inline BOOL MSBDSpotGuardBool(NSString *key, CFStringRef domain) {
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)v);
    if (v) CFRelease(v);
    return on;
}
static inline BOOL MSBDSpotGuardSays(CFStringRef domain) {
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!MSBDSpotGuardBool(@MSBD_SPOT_GUARD_KEY, domain)) return NO;
    for (NSString *k in @[@"spotlightActions", @"spotlightWindows", @"spotlightTweakSettings"]) if (MSBDSpotGuardBool(k, domain)) return NO;
    return YES;
}

#endif
