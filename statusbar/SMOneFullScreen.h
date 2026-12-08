// SMOneFullScreen.h -- 1.8.9.6 (the missing window lights): one full-screen window per Stage Manager stage, and which one is "the"
// full-screen window when a stage holds two for a moment. Included by MSBDStageManager.x (M08) and MSBDMacSwitcher.m (M13); plain rules, the Mac test
// tools/test-smonefull.sh runs them and the as-built functions that use them.
// What went wrong (4 repros on iPadOS 17.5, then a read of the code): Notes full screen, then Safari full screen in the same stage (Notes leaves, minimized,
// keeping its full-screen attributes), then Notes opened again some other way than its icon (uiopen, Spotlight, a link) with two Mac Switcher desktops:
// DMMSWSMJoin brought Notes back WITH its full-screen attributes and wrote both into one stage -- the rule "one full-screen app at a time" was applied
// only to a new window opening full screen and to one brought from another desktop. Two full-screen windows in one stage; DMSMFullScreenKeyIn then
// returned whichever the stage's dictionary yielded first (Safari), so the bar took the front window (Notes) for a window with its own title bar
// (no lights in the bar) while Notes' card, full size, got no title bar: no lights anywhere until Home.
// The fix: (1) a window that arrives full screen -- new, or back with its own full-screen attributes, from this desktop or another -- sends every other
// full-screen window of the desktop away (each stage the desktop's windows come from, not only the first); the engine's own join does the same when a
// full-screen window already on the desktop comes forward; (2) the stage's full-screen window is the NEWEST of its full-screen windows (Stage Manager:
// newest = in front), so for the 0.35 s until the other one has left, and whenever another path leaves two, the bar and the card agree.
#pragma once
#import <Foundation/Foundation.h>

// Rule B hold switch: 0 = held (as 1.8.9.5: the first full-screen item in the stage's dictionary; the old join conditions).
#ifndef MSBD_SM_ONE_FULLSCREEN_SHIPPED
#define MSBD_SM_ONE_FULLSCREEN_SHIPPED 1
#endif

// Is a full-screen window with interaction time t and key k a better "the stage's full-screen window" than the best so far? Newer wins; the same time:
// the smaller key (never the dictionary's order). No best yet: yes.
static inline __attribute__((always_inline)) BOOL MSBDSMFullPickBetter(long long t, NSString *k, long long bestT, NSString *bestK) {
    if (!bestK) return YES;
    if (t != bestT) return t > bestT;
    return [k compare:bestK] == NSOrderedAscending;
}
// Does the window joining a desktop arrive full screen (so the desktop's other full-screen windows leave)? A new window (no record of its own) opened
// full screen (not as a window), or any window whose attributes in the plan are full screen -- one brought back from this desktop (minimized there,
// the missing-lights case) or from another one.
static inline __attribute__((always_inline)) BOOL MSBDSMJoinArrivesFullScreen(BOOL hasOwnRecord, BOOL windowed, BOOL attrsFullScreen) {
    return (!hasOwnRecord && !windowed) || attrsFullScreen;
}
