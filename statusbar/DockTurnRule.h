// DockTurnRule.h -- whether SpringBoard's own "app transition" Dock assertion is left out of an app opening or closing (MSBDWindowCore.x's
// EngineDockTurn group). Plain C, so the Mac test (tools/test-dockturn.c) runs this very rule.
// -[SBToAppsWorkspaceTransaction transactionWillBeginLayoutTransition:] (SpringBoard.framework 0x18704, 16.6) sends the Dock away (an
// SBFloatingDockBehaviorAssertion: progress 0, level 10 "app transition", the transaction's class as its reason) for the whole transition
// whenever it expects the screen to turn on the way: between two apps when the layouts' orientations differ; between the Home Screen and an
// app when SpringBoard's active orientation is not the one for the device's orientation (-interfaceOrientationForCurrentDeviceOrientation:).
// That guess is wrong whenever the two disagree with nothing turning: after a respring SpringBoard starts in portrait (its boot orientation)
// and turns only at a new reading of the sensor, while the device's orientation it reads stays the last one known (landscape). Every app
// opening and closing then slid the Dock off the screen and back (264b, KT 14 Dec ~22:00, M2 iPadOS 16.6: 85 pt down and up, from +0.7 s to
// +2.2 s of each click; layouts 1 -> 1, active 1, the device's 3). Apple's own Stage Manager hides the Dock in an app anyway, so the slide
// shows only with our engines, which keep the Dock there like a Mac.
// Our engines: the transition keeps the Dock unless the screen really turns -- the previous and the new layout's orientations differ, or the
// new one is not the screen's (SpringBoard's active orientation). A full-screen app still hides the Dock: that is the in-app Dock rule
// (MSBDStageManager.x -shouldConfigureInAppDockHiddenAssertion), not this transition's.
// 264c (review 268, 15 Dec): B3 -- only with the Stage Manager engine, the engine the slide and the fix were measured with (16.6 native, and
// 16.7.7, 17.5.1, 18.5 through TrollPad); MilkyWay4, Zetsu and Aerial (and iPadOS 15: no Stage Manager engine before 16) keep SpringBoard's transition as in
// 1.8.9.13. B2 -- a transition to a layout that holds a full-screen window keeps SpringBoard's Dock-away assertion: the Dock leaves with the zoom to
// full screen and the in-app rule keeps it away, as before. B1 -- only an assertion made without a completion is made without the Dock: nothing
// can wait on an answer from a Dock controller that is not there (SpringBoard 16.6 passes none at this call; another iPadOS that passes one gets
// SpringBoard's own assertion).
#ifndef MSBD_DOCK_TURN_RULE_H
#define MSBD_DOCK_TURN_RULE_H

// engineOn: the Stage Manager engine is on (DMSMEngine; 264c B3). fromOrientation / toOrientation: the transition's previous and new layout states'
// -interfaceOrientation; activeOrientation: SpringBoard's -activeInterfaceOrientation (UIInterfaceOrientation 1-4; 0 or anything else = not
// readable: SpringBoard decides). toFullScreen: the new layout's stage holds a full-screen window (264c B2).
static inline int MSBDDockTurnLeavesDock(int engineOn, long fromOrientation, long toOrientation, long activeOrientation, int toFullScreen) {
    if (!engineOn || toFullScreen) return 0;
    if (fromOrientation < 1 || fromOrientation > 4 || toOrientation < 1 || toOrientation > 4 || activeOrientation < 1 || activeOrientation > 4) return 0;
    return fromOrientation == toOrientation && toOrientation == activeOrientation;
}
// The assertion made while such a transition begins is the transaction's own when it sends the Dock away (progress 0) for the reason the
// transaction gives (its class's name) and hands no completion (264c B1); anything else made then (another level, a Dock brought in, one with a
// completion) is SpringBoard's as before.
static inline int MSBDDockTurnIsTransitionAway(int inTransition, double progress, int reasonIsTransaction, int hasCompletion) {
    return inTransition && progress <= 0.0 && reasonIsTransaction && !hasCompletion;
}

#endif
