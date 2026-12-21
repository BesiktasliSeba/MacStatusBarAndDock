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
// The room UIKit leaves for the alert above the keyboard in a container of height `containerH` (the keyboard's frame in the container): from the
// container's top to the keyboard's top, none when the keyboard's top is at or above the top, the whole height when it is below. For the Mac test.
static inline double MSBDAlertRoomAbove(CGRect kbInContainer, double containerH) {
    if (!MSBDAlertRectFinite(kbInContainer) || kbInContainer.size.width <= 0.0 || kbInContainer.size.height <= 0.0) return containerH;
    double top = CGRectGetMinY(kbInContainer);
    return top <= 0.0 ? 0.0 : (top >= containerH ? containerH : top);
}
#endif
