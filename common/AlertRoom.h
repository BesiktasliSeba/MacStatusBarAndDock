// common/AlertRoom.h -- the keyboard's room under a text-field alert of ours in a turned SpringBoard (370): plain C on CoreGraphics, the rule
// common/AlertQueue.h's alert window runs in SpringBoard. Mac test tools/test-alertroom.sh.
//
// UIKit keeps an alert with a text field above the keyboard (_UIKeyboardLayoutAlignmentView inside the alert's view): it takes each keyboard
// notification's frame (UIKeyboardFrameEndUserInfoKey, and Begin) and converts it into the alert's view with the window's
// convertRect:fromCoordinateSpace: from the screen's coordinateSpace, the turned interface's space. In a turned SpringBoard the frame does not
// always come in that space: SpringBoard's scene stays in the screen's fixed portrait space (B75, 1.8.8.2), and in landscape a docked keyboard
// shown or turned with the interface comes in the scene's space (logged on iPadOS 17.5.1, 12.9-inch, both landscapes: {543, 0, 481, 1366} for
// {0, 543, 1366, 481}). Read as the turned space it is a full-height side strip whose top is 0: no room above it, the alert is squeezed to
// no height and pushed up past the screen's top edge (only its buttons show, under our menu bar, and they take no taps). Other frames do come
// in the turned space: a floating keyboard, one docked by dragging it down, and every frame upside down (a half turn).
// The rule: one keyboard notification's frames are in one space. Its End frame (else its Begin frame) tells which: a frame that does not fit
// the turned screen as given, but fits it once taken from the scene's space, is in the scene's space. A frame that fits both ways or neither
// tells nothing, and nothing changes (UIKit's own reading, as in 1.9.0.1). Only frames a notification brought, only while the two spaces
// disagree (portrait and apps: UIKit's own conversion, unchanged). Every other rect is untouched.
#ifndef MSBD_ALERT_ROOM_H
#define MSBD_ALERT_ROOM_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

static inline int MSBDAlertRectFinite(CGRect r) {
    return isfinite(r.origin.x) && isfinite(r.origin.y) && isfinite(r.size.width) && isfinite(r.size.height);
}
// Is `r` (a rect UIKit converts) the keyboard frame `seen` (one a keyboard notification brought to the window)? The same four numbers within a
// hundredth of a point; never for a rect that is not a number or has no size (UIKit's CGRectZero for "no keyboard" is UIKit's to read).
static inline int MSBDAlertKeyboardFrameIs(CGRect seen, CGRect r) {
    if (!MSBDAlertRectFinite(seen) || !MSBDAlertRectFinite(r) || seen.size.width <= 0.0 || seen.size.height <= 0.0) return 0;
    return fabs(seen.origin.x - r.origin.x) <= 0.01 && fabs(seen.origin.y - r.origin.y) <= 0.01
        && fabs(seen.size.width - r.size.width) <= 0.01 && fabs(seen.size.height - r.size.height) <= 0.01;
}
// Do two spaces agree? A rect taken from one into the other comes back where it was (half a point either way); the probe is uneven and at the
// origin, so a quarter turn, a half turn and a shift all move it (the same test as EditMenuRoom.h's).
static inline CGRect MSBDAlertSpaceProbe(void) { return CGRectMake(0.0, 0.0, 10.0, 20.0); }
static inline int MSBDAlertSpacesAgree(CGRect probe, CGRect back) {
    return fabs(back.origin.x - probe.origin.x) <= 0.5 && fabs(back.origin.y - probe.origin.y) <= 0.5
        && fabs(back.size.width - probe.size.width) <= 0.5 && fabs(back.size.height - probe.size.height) <= 0.5;
}
// Does `r` lie inside `bounds` (half a point either way) and have a size? A keyboard frame where the keyboard is on the screen does.
static inline int MSBDAlertRectFits(CGRect r, CGRect bounds) {
    if (!MSBDAlertRectFinite(r) || !MSBDAlertRectFinite(bounds) || r.size.width <= 0.0 || r.size.height <= 0.0) return 0;
    return CGRectGetMinX(r) >= CGRectGetMinX(bounds) - 0.5 && CGRectGetMinY(r) >= CGRectGetMinY(bounds) - 0.5
        && CGRectGetMaxX(r) <= CGRectGetMaxX(bounds) + 0.5 && CGRectGetMaxY(r) <= CGRectGetMaxY(bounds) + 0.5;
}
// Which space is a keyboard frame in? `asGiven` is the frame read as the turned space, `fromScene` the same numbers taken from the scene's space
// into the turned space, `screen` the turned screen's bounds. 1: the scene's (it fits only from there); 0: the turned space (it fits only as
// given); -1: cannot tell (it fits both ways, as a half turn's frames and some small ones do, or neither, as a keyboard off the screen does).
static inline int MSBDAlertKeyboardFrameSpace(CGRect asGiven, CGRect fromScene, CGRect screen) {
    int a = MSBDAlertRectFits(asGiven, screen), b = MSBDAlertRectFits(fromScene, screen);
    return a == b ? -1 : b;
}
// One notification's frames: the End frame tells, else the Begin frame. 1 the scene's space, 0 the turned space, -1 cannot tell.
static inline int MSBDAlertNotificationSpace(int endSpace, int beginSpace) { return endSpace >= 0 ? endSpace : beginSpace; }
// Frames of no height right after the docked keyboard (1.9.2; logged on iPadOS 16.7.7, 9.7-inch, both landscapes): after the docked keyboard's
// frame in the scene's space UIKit sends two more frames, {0, 1024, 768, 0} and {0, 768, 1024, 0}, 7 to 290 ms later, with no "will hide",
// while the keyboard stays docked. Read as they are they say "no keyboard": UIKit's alert sat in the middle of the screen, behind the docked
// keyboard (only its title showed). So a frame of no height (a width and no height, or a height and no width; never CGRectZero, never one
// that is not a number) that a notification brings within MSBD_ALERT_SLIVER_S of the docked keyboard's frame in the scene's space stands for that
// keyboard. Later than that, from "will hide" on, or after a keyboard in the turned space (a floating one) it is UIKit's own reading, as before.
// Where the frames come from: another app, whose field had the keyboard before (UIKeyboardIsLocalUserInfoKey is no). At every turn it sends its own
// "will hide", "will show" and frames of no height, 7 ms after our docked keyboard or 0.8 s after it (16.6, 11-inch). While the docked keyboard is
// this app's own, none of that is about it: no message of another app ends it, and the other app's frame of no height stands for it at any time.
#define MSBD_ALERT_SLIVER_S 0.5
static inline int MSBDAlertRectIsSliver(CGRect r) {
    if (!MSBDAlertRectFinite(r)) return 0;
    return (r.size.width >= 1.0 && fabs(r.size.height) <= 0.01) || (r.size.height >= 1.0 && fabs(r.size.width) <= 0.01);
}
// Does the no-height frame `r`, brought `sinceDocked` seconds after the docked keyboard's frame `docked` (in the scene's space), stand for it?
// `ofAnother`: the docked keyboard is this app's own and the frame is about another app's.
static inline int MSBDAlertSliverStandsIn(CGRect r, CGRect docked, double sinceDocked, int ofAnother) {
    return MSBDAlertRectIsSliver(r) && MSBDAlertRectFinite(docked) && docked.size.width > 0.0 && docked.size.height > 0.0
        && sinceDocked >= 0.0 && (ofAnother || sinceDocked <= MSBD_ALERT_SLIVER_S);
}
// The same four numbers within a hundredth of a point (for frames of no height: MSBDAlertKeyboardFrameIs takes only frames with a size).
static inline int MSBDAlertSameRect(CGRect a, CGRect b) {
    return MSBDAlertRectFinite(a) && MSBDAlertRectFinite(b) && fabs(a.origin.x - b.origin.x) <= 0.01 && fabs(a.origin.y - b.origin.y) <= 0.01
        && fabs(a.size.width - b.size.width) <= 0.01 && fabs(a.size.height - b.size.height) <= 0.01;
}
// The room UIKit leaves for the alert above the keyboard in a container of height `containerH` (the keyboard's frame in the container): from the
// container's top to the keyboard's top, none when the keyboard's top is at or above the top, the whole height when it is below. For the Mac test.
static inline double MSBDAlertRoomAbove(CGRect kbInContainer, double containerH) {
    if (!MSBDAlertRectFinite(kbInContainer) || kbInContainer.size.width <= 0.0 || kbInContainer.size.height <= 0.0) return containerH;
    double top = CGRectGetMinY(kbInContainer);
    return top <= 0.0 ? 0.0 : (top >= containerH ? containerH : top);
}
#endif
