// test-dockzoom.m -- a window's zoom into an icon of a magnified Dock (dock/Dock.x, 1.9.4, 526), on real layers: DMZoomStandPlace as it stands in Dock.x
// (tools/test-dockzoom.sh cuts it out into zoomstand.inc), against iPadOS's own match-move.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include "zoomstand.inc"
static int fails = 0;
static void Near(const char *what, double got, double want, double by) { if (fabs(got - want) <= by) printf("  ok    %s\n", what); else { printf("  WRONG %s: %.2f, wanted %.2f\n", what, got, want); fails++; } }
static void Yes(const char *what, int ok) { if (ok) printf("  ok    %s\n", what); else { printf("  WRONG %s\n", what); fails++; } }
static double Off(CGPoint a, CGPoint b) { return hypot(a.x - b.x, a.y - b.y); }
int main(void) { @autoreleasepool {
    // the Dock's window, its list, one icon (76 pt view at 622, 995 on a screen of 768 x 1024), turned on its head as a Dock's list may be: UIKit's y runs down
    CGPoint middle = { 384, 512 };
    CALayer *window = [CALayer layer], *list = [CALayer layer], *icon = [CALayer layer];
    window.geometryFlipped = NO; window.bounds = CGRectMake(0, 0, 768, 1024); window.anchorPoint = CGPointZero; window.position = CGPointZero;
    list.bounds = CGRectMake(0, 0, 700, 48); list.anchorPoint = CGPointZero; list.position = CGPointMake(32, 971);
    icon.bounds = CGRectMake(0, 0, 76, 76); icon.position = CGPointMake(590, 24);
    [window addSublayer:list]; [list addSublayer:icon];
    CALayer *stand = [CALayer layer]; [icon addSublayer:stand];
    double scales[] = { 1.0, 1.05, 1.11, 1.49, 2.0 };
    for (int i = 0; i < 5; i++) {
        double s = scales[i];
        CGPoint d = i ? CGPointMake(3.5, -7.5) : CGPointZero;   // (the wave moves the icon as well)
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        icon.affineTransform = CGAffineTransformMake(s, 0, 0, s, d.x, d.y);
        [CATransaction commit];
        DMZoomStandPlace(stand, icon);
        CGPoint c = [icon convertPoint:CGPointMake(38, 38) toLayer:window];   // (the icon as it is drawn)
        CGPoint p = CGPointMake(middle.x - c.x + 38, middle.y - c.y + 38);     // (iPadOS's source point: the screen's middle in the icon's space, the scale forgotten)
        CGPoint own = [icon convertPoint:p toLayer:window], ours = [stand convertPoint:p toLayer:window];
        char t[160];
        // what is drawn at the icon's place in the switcher's view lands as far from the icon as the view's middle is from the screen's
        snprintf(t, sizeof t, "scale %.2f: with the stand-in the window ends on the icon", s); Near(t, Off(ours, middle), 0.0, 0.01);
        snprintf(t, sizeof t, "  ... iPadOS's own is off by the scale's part of the way to the screen's middle"); Near(t, Off(own, middle), (s - 1.0) * Off(c, middle), 0.01);
    }
    Yes("  ... at 1.49 that is more than 200 pt (seen: 240)", 0.49 * Off([icon.superlayer convertPoint:icon.position toLayer:window], middle) > 200);
    // the pointer moves on during the zoom: the icon shrinks and goes back to its place; the window stays on it, 1:1
    [CATransaction begin]; [CATransaction setDisableActions:YES]; icon.affineTransform = CGAffineTransformMake(1.49, 0, 0, 1.49, 3.5, -7.5); [CATransaction commit];
    DMZoomStandPlace(stand, icon);
    CGPoint c0 = [icon convertPoint:CGPointMake(38, 38) toLayer:window], p = CGPointMake(middle.x - c0.x + 38, middle.y - c0.y + 38);
    double worst = 0, size = 0;
    for (int k = 0; k <= 20; k++) {
        double f = 1.0 - k / 20.0;
        [CATransaction begin]; [CATransaction setDisableActions:YES]; icon.affineTransform = CGAffineTransformMake(1 + 0.49 * f, 0, 0, 1 + 0.49 * f, 3.5 * f - 20 * (1 - f), -7.5 * f); [CATransaction commit];
        DMZoomStandPlace(stand, icon);
        CGPoint c = [icon convertPoint:CGPointMake(38, 38) toLayer:window], now = [stand convertPoint:p toLayer:window];
        worst = fmax(worst, Off(CGPointMake(now.x - middle.x, now.y - middle.y), CGPointMake(c.x - c0.x, c.y - c0.y)));
        CGRect r = [stand convertRect:stand.bounds toLayer:window]; size = fmax(size, fmax(fabs(r.size.width - 76), fabs(r.size.height - 76)));
    }
    Near("the pointer moves on: the window goes exactly where the icon goes", worst, 0.0, 0.01);
    Near("  ... and the stand-in never takes the icon's scale", size, 0.0, 0.01);
    // odd shapes
    [CATransaction begin]; [CATransaction setDisableActions:YES]; icon.affineTransform = CGAffineTransformMake(0, 0, 0, 0, 0, 0); [CATransaction commit];
    DMZoomStandPlace(stand, icon);
    Yes("an icon scaled to nothing: no broken numbers", isfinite(stand.affineTransform.a) && isfinite(stand.position.x));
    printf(fails ? "%d WRONG\n" : "all right\n", fails);
    return fails ? 1 : 0;
} }
