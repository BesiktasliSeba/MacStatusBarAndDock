// MSBDGenie.h -- the Genie (FB06 part B): how a window is minimized and comes back, for every place that does it. There is no setting for it.
// Each call says NO when the Genie is not to be used -- Reduce Motion, a place that makes no funnel, two windows on their way already, an iPad that
// does not draw it at 60 pictures a second just now, a system without the picture's bending, a crash in it before -- and has then changed nothing: the
// caller goes on with the Scale Effect. Main thread only.
#pragma once
#import <UIKit/UIKit.h>

// The window flies into its Dock place, or comes back out of it to where it stands. icon: that place, in space's coordinates; side: the Dock's side there
// (common/DockSide.h); space: a coordinate space that lies as the screen does (the screen's own, or a view as big as it). done: called once, after the
// flight or when MSBDGenieCut ends it at once (YES), or when it is turned round (NO); on the way in it hides the window, whose own frame, transform and
// opacity are never touched.
__attribute__((visibility("hidden"))) BOOL MSBDGenieIn(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL finished));
__attribute__((visibility("hidden"))) BOOL MSBDGenieOut(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL finished));
__attribute__((visibility("hidden"))) BOOL MSBDGenieReady(void);            // (whether a window minimized now would go this way: before work of its own for it)
__attribute__((visibility("hidden"))) BOOL MSBDGenieFlies(UIView *window);   // (on its way, either way)
__attribute__((visibility("hidden"))) void MSBDGenieCut(UIView *window);     // (at its end at once: the window shown flat, or put away)
// Minimize All Windows and Home put every window away at once: those go with the Scale Effect, as on a Mac's Hide. YES before the first, NO after the last.
__attribute__((visibility("hidden"))) void MSBDGenieRest(BOOL rest);
