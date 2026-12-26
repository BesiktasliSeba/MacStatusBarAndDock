// OneHand.h -- a window of ours, or the note being typed in, is moved or resized by one hand at a time (693). Its title bar and its two corners share the frame
// they started from: a second finger on another of them while the first one pulls wrote that frame anew, and the window jumped to and fro between the two. The
// recognizer that began is the owner until it ends; another one that begins meanwhile is passed over, whole, to its end. (Included where UIKit is.)
#pragma once
static inline BOOL MSBDHandLive(UIGestureRecognizer *g) { return g && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged); }
// Does g move the window now? Asked first in its action, for every state; *owner is the window's own.
static inline BOOL MSBDOneHand(UIGestureRecognizer *g, UIGestureRecognizer * __weak *owner) {
    UIGestureRecognizer *o = *owner;
    if (g.state != UIGestureRecognizerStateBegan) return o == g;
    if (o != g && MSBDHandLive(o)) return NO;
    *owner = g;
    return YES;
}
