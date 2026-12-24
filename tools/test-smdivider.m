// Split View's divider on a Stage Manager stage (1.9.4, P24): one finger at the middle of the seam between two windows side by side began Split View's own
// resize, and the iPad ended on the Home Screen. The real gate (statusbar/MSBDStageManager.x, cut out by test-smdivider.sh) with SpringBoard's as read on 18.5.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
static int gRun, gBad;
static void Expect(BOOL ok, NSString *what) { gRun++; if (!ok) gBad++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static BOOL gEngine, gDebug; static int gAppleAsked, gSaid;
static BOOL DMSMFree(void) { return gEngine; }
static BOOL DMTestFlag(const char *p) { return gDebug; }
static void DMLog(NSString *s) { if ([s containsString:@"Split View's divider"]) gSaid++; }
static NSCountedSet *gMarks;
#define DM_FEATURE_MARK(x) [gMarks addObject:@x]
@interface Touch : NSObject @property CGPoint at; @end
@implementation Touch @end
// SpringBoard's own (-[SBFluidSwitcherGestureManager _shouldSceneResizeGesture:receiveTouch:]): the environment is an app's, one app has the side role, and the
// touch is in the box at the seam's middle, 44 x 84 pt. Which window engine shows the two is never asked.
static CGRect gPrimary, gSide;
static BOOL Apple(id self, SEL _cmd, id g, id touch) {
    gAppleAsked++;
    if (CGRectIsEmpty(gSide)) return NO;
    CGFloat seam = (CGRectGetMaxX(gPrimary) + CGRectGetMinX(gSide)) / 2.0;
    return CGRectContainsPoint(CGRectMake(seam - 22.0, CGRectGetMidY(gPrimary) - 42.0, 44.0, 84.0), ((Touch *)touch).at);
}
#include "smdivider-gen.h"

int main(void) {
    @autoreleasepool {
        o_SMDividerTouch = Apple; gMarks = [NSCountedSet set];
        gPrimary = CGRectMake(6, 30, 584, 700); gSide = CGRectMake(596, 30, 584, 700);
        Touch *seam = [Touch new], *title = [Touch new], *inside = [Touch new];
        seam.at = CGPointMake(593, 380); title.at = CGPointMake(300, 44); inside.at = CGPointMake(300, 380);

        gEngine = NO;
        Expect(DMSMDividerTouch(nil, NULL, nil, seam) && gAppleAsked == 1, @"Split View (no stage of ours): a finger on the divider resizes, as Apple has it");
        Expect(!DMSMDividerTouch(nil, NULL, nil, inside) && gAppleAsked == 2, @"  ... a finger inside a window: Apple's answer");
        gEngine = YES;
        Expect(!DMSMDividerTouch(nil, NULL, nil, seam), @"two windows of a stage side by side: a finger between them never begins Split View's resize");
        Expect(!DMSMDividerTouch(nil, NULL, nil, title) && !DMSMDividerTouch(nil, NULL, nil, inside), @"  ... nor one on a title bar or in a window");
        Expect([gMarks countForObject:@"sm-no-divider-resize"] == 3, @"  ... each marked as used");
        gSaid = 0; gDebug = YES;
        DMSMDividerTouch(nil, NULL, nil, seam); DMSMDividerTouch(nil, NULL, nil, inside);
#if DEBUG
        Expect(gSaid == 1, @"a test build's log names the touch Split View would have taken, and only that one");
#else
        Expect(gSaid == 0, @"a release build logs nothing");
#endif
        gEngine = NO; gDebug = NO;
        Expect(DMSMDividerTouch(nil, NULL, nil, seam), @"the engine switched off again: Apple's answer");
        printf("%d checks, %d failed\n", gRun, gBad);
    }
    return gBad;
}
