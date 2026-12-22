// Ext15Motion.h -- how things move on the iPadOS 15 desktop on an external display (part of statusbar/Ext15Desktop.m: included by that file only).
// The springs are common/MotionSprings.h's, the iPad's and this desktop's one table. What moves is only the picture: a view is at its new place at once
// (its frame, its alpha), and the way there is added to it and runs out. So whatever asks for a place meanwhile gets the right one, a movement that is
// turned round goes on from where it is seen, at the speed it has, and each ends exactly in its place. The render server draws them all: nothing of ours
// runs per frame, and nothing at rest.
// No spring for what is under the hand (the pointer, a window being dragged or resized, the Dock's wave), and no bounce for bars, text and alerts.
static const UIViewAnimationOptions kXMoves = UIViewAnimationOptionAllowUserInteraction;   // (UIKit adds such a movement to the one still running)
static const UIViewAnimationOptions kXTurns = UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState;   // (for transforms, which cannot be added up when their sizes are far apart)

static inline CGAffineTransform XScaledAbout(CGPoint centre, CGPoint about, CGFloat s) {   // (a view with this centre, made smaller or larger round another point)
    return CGAffineTransformMake(s, 0, 0, s, (1 - s) * (about.x - centre.x), (1 - s) * (about.y - centre.y));
}
// One number of a layer's place, `from` away from where it is and on its way to `to` away from there.
static inline CASpringAnimation *XAway(NSString *key, double from, double to, MSBDSpring s) {
    CASpringAnimation *a = [CASpringAnimation animationWithKeyPath:key];
    a.mass = 1; a.stiffness = MSBDSpringStiffness(s); a.damping = MSBDSpringDamping(s); a.duration = MSBDSpringSettle(s);
    a.fromValue = @(from); a.toValue = @(to); a.additive = YES;
    return a;
}
// A bar comes in over its edge of the display, or goes out over it. dy: from its place to out of sight. Calm, as a Mac's Dock.
static inline void XSlideEdge(UIView *v, CGFloat dy, BOOL show) {
    CALayer *l = v.layer, *seen = [l animationForKey:@"msbd.edge"] ? l.presentationLayer : nil;
    double at = seen ? seen.position.y - l.position.y : show ? dy : 0;   // (turned round on its way: from there)
    [UIView performWithoutAnimation:^{ v.alpha = show ? 1 : 0; }];
    CASpringAnimation *way = XAway(@"position.y", at, show ? 0 : dy, kMSBDSpringCalm);
    CABasicAnimation *stays = [CABasicAnimation animationWithKeyPath:@"opacity"];   // (it goes as it is, and is not there from the frame it is out)
    stays.fromValue = stays.toValue = @1; stays.duration = way.duration;
    CAAnimationGroup *g = [CAAnimationGroup animation]; g.animations = @[way, stays]; g.duration = way.duration;
    [l addAnimation:g forKey:@"msbd.edge"];
}
// A window let go in mid-move stays there, as on a Mac, but does not stop dead: it swings on by (dx, dy) and comes back.
static inline void XSwingOn(UIView *v, CGFloat dx, CGFloat dy) {
    double far = hypot(dx, dy);
    if (!(far >= 1) || MSBReduceMotion()) return;
    NSMutableArray *at = [NSMutableArray array]; double T = MSBDSpringSettle(kMSBDSpringLetGo); int n = 48;
    for (int i = 0; i <= n; i++) { double d = i < n ? MSBDDropAt(1, T * i / n) : 0; [at addObject:[NSValue valueWithCGPoint:CGPointMake(dx * d, dy * d)]]; }
    CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"position"];
    a.values = at; a.duration = T; a.additive = YES; a.calculationMode = kCAAnimationLinear;
    [v.layer addAnimation:a forKey:@"msbd.swing"];
}
