// test-ext15move.m -- see test-ext15move.sh. An app's window moves between the iPad and an external display on iPadOS 15: its size changes in a step of
// its own, before its display. The real functions (one-move.inc) run here against a made-up scene that keeps every update.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#include <stdio.h>
@interface Settings : NSObject
@property (nonatomic) CGRect frame;
@end
@implementation Settings
@end
static NSMutableArray<NSValue *> *gUpdates;   // the frame each update gave
static BOOL XUpdateScene(id scene, void (^edit)(id m)) { edit(scene); [gUpdates addObject:[NSValue valueWithRect:NSRectFromCGRect([(Settings *)scene frame])]]; return YES; }
#include "one-move.inc"
static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)
static BOOL Is(CGRect r, double x, double y, double w, double h) { return CGRectEqualToRect(r, CGRectMake(x, y, w, h)); }
int main(void) {
    @autoreleasepool {
        gUpdates = [NSMutableArray array];
        // the measured case: the left half of an iPad on its side (594 x 714 to the eye, {714, 594} in the scene's portrait coordinates) to a wide window
        CHECK(Is(XSizeStepFrame(CGRectMake(66, 0, 714, 594), 3, CGSizeMake(1216, 636)), 66, 0, 636, 1216), "an iPad on its side: the new size, turned, where the window was");
        CHECK(Is(XSizeStepFrame(CGRectMake(66, 0, 714, 594), 4, CGSizeMake(1216, 636)), 66, 0, 636, 1216), "  ... and on its other side");
        CHECK(Is(XSizeStepFrame(CGRectMake(0, 60, 417, 1100), 1, CGSizeMake(1216, 636)), 0, 60, 1216, 636), "an upright iPad: the new size as it is");
        CHECK(Is(XSizeStepFrame(CGRectMake(0, 0, 1216, 636), 1, CGSizeMake(594, 714)), 0, 0, 594, 714), "the way back, on the external display");
        CHECK(CGRectIsNull(XSizeStepFrame(CGRectMake(66, 0, 636, 1216), 3, CGSizeMake(1216, 636))), "the same size to the eye: no step of its own");
        CHECK(CGRectIsNull(XSizeStepFrame(CGRectZero, 1, CGSizeMake(1216, 636))) && CGRectIsNull(XSizeStepFrame(CGRectMake(0, 0, 594, 714), 1, CGSizeZero)), "no size to start from, or none to go to: no step");
        Settings *scene = [Settings new]; scene.frame = CGRectMake(66, 0, 714, 594);
        XSizeStep(scene, scene.frame, 3, CGSizeMake(1216, 636));
        CHECK(gUpdates.count == 1 && Is(NSRectToCGRect(gUpdates[0].rectValue), 66, 0, 636, 1216), "the step is one scene update of its own");
        XSizeStep(scene, scene.frame, 3, CGSizeMake(1216, 636));
        CHECK(gUpdates.count == 1, "nothing to change: no update");
    }
    return fails != 0;
}
