// MedusaRule.h -- what SpringBoard is told when it asks whether an app can be resized (-[SBApplication isMedusaCapable]; MSBDWindowCore.x's
// EngineMedusa hook). Plain C, so the Mac test (tools/test-medusa.c) runs this very rule.
// SpringBoard answers NO for an app that declares UIRequiresFullScreen (Settings, Photo Booth, the iTunes Store, Measure, the Camera), and for others
// (264c, below). Then:
//  - MilkyWay4 / Zetsu as our engine: a smaller scene never reached the app's layout (Settings drew its full-screen layout clipped): every app counts
//    as resizable while one of them is the engine (the answer only matters when the app's process starts, before its window exists). Aerial gives
//    the same answer itself.
//  - The Stage Manager engine (264, KT 14 Dec, M2 iPadOS 16.6): Apple's own Stage Manager gives such an app a compatibility window -- the
//    full-screen scene drawn smaller (Settings at 0.845 in portrait), a size of its own that ignores our Dock, a place the system keeps (dragged
//    away, it goes back to the middle), full screen as its only other size (Fill and Zoom), and the keyboard drawn inside its scene. The other
//    iPads never showed it: TrollPad, installed on each of them (the 18.5 one too), answers this question in SpringBoard. The M2 is the first with
//    Apple's native Stage Manager and no TrollPad. Resizable for an app whose only reason for the NO is UIRequiresFullScreen (264c, below); an
//    app that only runs full screen (StatusBar.x DMAppNeedsFullScreen -- the fixed-axis games, Measure, the Camera before 18) keeps SpringBoard's answer.
//  - No engine of ours, or Aerial: SpringBoard's (or Aerial's) answer, unchanged.
// 264c (review 268 F1, 15 Dec): SpringBoard says NO for more than UIRequiresFullScreen -- an app without all four orientations on iPad (landscape or
// portrait only), an iPhone-only app (UIDeviceFamily without 2), an app without a launch storyboard / launch screen. 264 turned every such NO into
// YES with the Stage Manager engine (only DMAppNeedsFullScreen's fixed-axis games were kept), and TrollPad's own NO for landscape-only apps
// (TPForceEnableMedusaForLandscapeOnlyApps off) with it. Now the NO is turned only when UIRequiresFullScreen is the one condition the app's Info.plist
// misses (MSBDMedusaFlagIsOnlyReason): Settings, Photo Booth and the iTunes Store (all four orientations, iPad, a launch storyboard) as measured.
// Every other NO stays SpringBoard's (or TrollPad's), and so does an app whose Info.plist cannot be read (F4) or a question asked off the main thread (F5).
#ifndef MSBD_MEDUSA_RULE_H
#define MSBD_MEDUSA_RULE_H

// engine: StatusBar.x's DMEngine (0 none -- also while Stage Manager is the engine --, 1 MilkyWay4, 2 Aerial, 3 Zetsu). smEngine: the Stage
// Manager engine is on (DMSMEngine). canBeWindow: SpringBoard's NO comes from UIRequiresFullScreen alone and the app is not one that only runs full
// screen (DMAppNeedsFullScreen: the Camera before 18) -- only read when it matters: Stage Manager, answer NO.
enum { kMSBDMedusaEngineNone = 0, kMSBDMedusaEngineMilkyWay = 1, kMSBDMedusaEngineAerial = 2, kMSBDMedusaEngineZetsu = 3 };
static inline int MSBDMedusaAnswer(int orig, int engine, int smEngine, int canBeWindow) {
    if (engine == kMSBDMedusaEngineMilkyWay || engine == kMSBDMedusaEngineZetsu) return 1;
    if (!orig && smEngine && canBeWindow) return 1;
    return orig ? 1 : 0;
}
// Whether the hook must read the app's Info.plist at all (SpringBoard asks often: the read, cached per app, only when the answer depends on it).
static inline int MSBDMedusaNeedsAppCheck(int orig, int engine, int smEngine) {
    return !orig && smEngine && engine != kMSBDMedusaEngineMilkyWay && engine != kMSBDMedusaEngineZetsu;
}
// iPadOS's conditions for a resizable app (Split View and Stage Manager), from its Info.plist (the ~ipad keys first): requiresFull = UIRequiresFullScreen;
// orientMask = bit n set for UIInterfaceOrientation n (1 portrait, 2 upside down, 3 landscape right, 4 landscape left) in UISupportedInterfaceOrientations;
// ipad = UIDeviceFamily holds 2; launchScreen = UILaunchStoryboardName, UILaunchStoryboards (Mail's form) or UILaunchScreen. 1 when UIRequiresFullScreen
// is the only one missed -- and the app is one a person opens: hidden = SBAppTags "hidden" (view services, Setup, the Apple TV remote service, which
// the M2's census showed among the UIRequiresFullScreen apps) keeps SpringBoard's NO (not measured as windows: Apple's compatibility window, as in 1.8.9.13).
#define kMSBDMedusaAllOrientations 0x1E
static inline int MSBDMedusaFlagIsOnlyReason(int requiresFull, int orientMask, int ipad, int launchScreen, int hidden) {
    return requiresFull && (orientMask & kMSBDMedusaAllOrientations) == kMSBDMedusaAllOrientations && ipad && launchScreen && !hidden;
}

#endif
