// test-kbdockdrag.m -- the floating keyboard dragged to the bottom edge on Stage Manager, a hardware keyboard on: the Dock goes, as for any docked
// keyboard (iPadOS 16.7.7, 22 Dec: it stayed over the keyboard's bottom row, before 1.9.2 too). The real code of statusbar/MSBDStageManager.x (the
// keyboard's notices, the look at UIKit's record, the three switcher hooks), cut out by test-kbdockdrag.sh, with SpringBoard's own part as read on
// 16.7.7: -_keyboardDidUIPosition: asks for YES only at place 3; -_keyboardWillShow: / WillHide: ask only while no place was ever told; the flag is what
// was asked (an external display's switcher: NO). UIKit: an app's keyboard sends 3 docked, 0 floating, 2 off the screen, and SpringBoard's UIKit posts a
// changed place first, then changes its record; the show / hide / frame notices come after it, when they come.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#include "KeyboardDock.h"

static int passes, fails;
static void Expect(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (ok) passes++; else fails++; }
// the screen: the interface's space, and the fixed (portrait) one, a quarter turned in landscape
@interface TSpace : NSObject
@end
static CGSize gScreen = { 1024, 768 };
@implementation TSpace
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)to { return gScreen.width > gScreen.height ? CGRectMake(r.origin.y, r.origin.x, r.size.height, r.size.width) : r; }
@end
@interface UIScreen : NSObject
+ (instancetype)mainScreen;
@property (readonly) CGRect bounds;
@property (readonly) TSpace *fixedCoordinateSpace, *coordinateSpace;
@end
@implementation UIScreen
+ (instancetype)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; }
- (CGRect)bounds { return CGRectMake(0, 0, gScreen.width, gScreen.height); }
- (TSpace *)fixedCoordinateSpace { static TSpace *t; if (!t) t = [TSpace new]; return t; }
- (TSpace *)coordinateSpace { return self.fixedCoordinateSpace; }
@end
@interface NSValue (TRect)
@property (readonly) CGRect CGRectValue;
@end
@implementation NSValue (TRect)
- (CGRect)CGRectValue { return NSRectToCGRect(self.rectValue); }
@end
#define NSStringFromCGRect(r) NSStringFromRect(NSRectFromCGRect(r))
static NSString *const UIKeyboardFrameEndUserInfoKey = @"end", *const UIKeyboardWillChangeFrameNotification = @"TWillChangeFrame";
// our side
static BOOL gFree = YES, gSMKeyboardShown; static CGRect gSMKeyboardFrame; static uint32_t gSMKeyboardOwnsGen = 1;
static BOOL DMSMFree(void) { return gFree; }
static BOOL DMTestFlag(const char *p) { return NO; }
static void DMLog(NSString *s) { if (getenv("KB_LOG")) printf("      %s\n", s.UTF8String); }
#define DM_FEATURE_MARK(x) do {} while (0)
static void DMSMSyncKeyboardDockLevel(void) {}
// UIKit's record of the keyboard on the screen
static long gRecPlace; static BOOL gRecOn; static CGRect gRecRect;   // (its frame in the fixed space)
static int gReads;
__attribute__((unused)) static BOOL DMRemoteKeyboardRects(CGRect *f, CGRect *g) {
    gReads++;
    if (!gRecOn) return NO;
    *f = gRecRect; *g = [[UIScreen mainScreen].fixedCoordinateSpace convertRect:gRecRect toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    return YES;
}
// SpringBoard's switcher
@interface TSwitcher : NSObject
@property BOOL external, visible, hardware; @property long place;
- (void)_updateSoftwareKeyboardVisibleWithKeyboardShowing:(BOOL)showing;
- (void)_keyboardWillShow:(id)n;
- (void)_keyboardWillHide:(id)n;
@end
#include "kbdrag-real.inc"
@implementation TSwitcher
- (void)orig_update:(BOOL)showing { self.visible = self.external ? NO : (!self.place && showing) ? !self.hardware : (self.place != 0 && showing); }
- (void)orig_show:(id)n { if (!self.place) [self _updateSoftwareKeyboardVisibleWithKeyboardShowing:YES]; }
- (void)orig_hide:(id)n { if (!self.place) [self _updateSoftwareKeyboardVisibleWithKeyboardShowing:NO]; }
- (void)place:(long)p { self.place = p; [self _updateSoftwareKeyboardVisibleWithKeyboardShowing:p == 3]; }
#include "kbdrag-hooks.inc"
@end
static TSwitcher *gVC, *gTV;
static void Turn(void) { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.02, false); }
enum { NoNotice, Show, Hide, Frame };
static NSNotification *Note(CGRect end) { return [NSNotification notificationWithName:UIKeyboardWillChangeFrameNotification object:nil userInfo:@{ UIKeyboardFrameEndUserInfoKey: [NSValue valueWithRect:NSRectFromCGRect(end)] }]; }
// a keyboard's change arrives: the place first when it changed, then UIKit's record, then a notice if one comes
static void Change(long place, BOOL on, CGRect rect, int notice) {
    if (place != gRecPlace) for (TSwitcher *v in @[gVC, gTV]) [v place:place];
    gRecPlace = place; gRecOn = on; gRecRect = rect;
    if (notice == Show) for (TSwitcher *v in @[gVC, gTV]) [v _keyboardWillShow:Note(rect)];
    if (notice == Hide) for (TSwitcher *v in @[gVC, gTV]) [v _keyboardWillHide:Note(rect)];
    if (notice == Frame) [[NSNotificationCenter defaultCenter] postNotification:Note(rect)];
    Turn();
}
static BOOL DockHidden(void) { return MSBDKeyboardSMHidesDock(gVC.visible, gSMKeyboardShown, NO, 0, NO); }
static void Fresh(CGSize screen, BOOL hardware) {
    gScreen = screen; gRecPlace = 0; gRecOn = NO; gRecRect = CGRectZero; gFree = YES;
    if (gVC) { gRecPlace = 2; Change(2, NO, CGRectZero, Hide); }
    gRecPlace = 0;
    gVC = [TSwitcher new]; gTV = [TSwitcher new]; gTV.external = YES; gVC.hardware = gTV.hardware = hardware;
}

int main(void) { @autoreleasepool {
    CGSize port = { 768, 1024 }, land = { 1024, 768 };
    CGRect dockedP = { { 0, 700 }, { 768, 324 } }, floatP = { { 224, 640 }, { 320, 254 } }, barP = { { 0, 969 }, { 768, 55 } }, gone = { { 0, 1024 }, { 768, 0 } };
    CGRect dockedL = { { 360, 0 }, { 408, 1024 } }, floatL = { { 300, 300 }, { 254, 320 } };   // (the fixed space's readings)

    Fresh(port, YES);
    Change(2, NO, gone, Hide); Change(0, YES, floatP, NoNotice);
    Expect("a floating keyboard, a hardware keyboard on: the Dock stays", !DockHidden());
    Change(3, YES, dockedP, NoNotice);
    Expect("dragged down to dock, only its place told: the Dock goes", DockHidden());
    Expect("  ... and the keyboard's part of the screen is known (a touch there is the keyboard's, not the Dock's)", gSMKeyboardShown && CGRectEqualToRect(gSMKeyboardFrame, dockedP));
    Expect("  ... the TV's switcher keeps its Dock", !gTV.visible);
    Change(0, YES, floatP, NoNotice);
    Expect("lifted off the edge again, only its place told: the Dock is back, no keyboard area kept", !DockHidden() && !gSMKeyboardShown && CGRectIsEmpty(gSMKeyboardFrame));
    Change(3, YES, dockedP, NoNotice); Change(2, NO, gone, NoNotice);
    Expect("docked again, then put away with only its place told: back", !DockHidden() && !gSMKeyboardShown);
    Change(0, YES, floatP, NoNotice); Change(3, YES, dockedP, NoNotice); Change(2, NO, gone, Hide);
    Expect("docked again, then put away with a notice: back", !DockHidden() && !gSMKeyboardShown);

    Fresh(land, YES);
    Change(2, NO, CGRectZero, Hide); Change(0, YES, floatL, NoNotice); Change(3, YES, dockedL, NoNotice);
    Expect("landscape (the record in the fixed space): the Dock goes", DockHidden() && CGRectEqualToRect(gSMKeyboardFrame, CGRectMake(0, 360, 1024, 408)));

    Fresh(port, YES);
    Change(3, NO, CGRectZero, NoNotice);
    Expect("place 3 told with no keyboard on the screen (a window's focus after a respring): the Dock stays", !DockHidden() && !gSMKeyboardShown);
    Fresh(port, YES);
    Change(3, YES, barP, NoNotice);
    Expect("place 3 told for a hardware keyboard's bar: the Dock stays", !DockHidden() && !gSMKeyboardShown);

    Fresh(port, NO);
    Change(3, YES, dockedP, Show);
    Expect("an app's keyboard comes up as ever, place and notice: the Dock goes", DockHidden());
    int reads = gReads; Change(3, YES, dockedP, Frame); Change(3, YES, dockedP, Frame);
    Expect("  ... nothing more read while place and notices agree", DockHidden() && gReads == reads);
    for (TSwitcher *v in @[gVC, gTV]) [v place:0]; gRecRect = floatP; Turn();
    Expect("  ... a place that differs never takes back what a notice said (its own notice does)", gSMKeyboardShown && !DockHidden());
    Change(2, NO, gone, Hide);
    Expect("  ... put away: the Dock is back", !DockHidden() && !gSMKeyboardShown);

    Fresh(port, YES);
    gFree = NO; reads = gReads; Change(3, YES, dockedP, NoNotice);
    Expect("another window engine: Apple's own answer, nothing read", gVC.visible && !gSMKeyboardShown && gReads == reads);
    printf("%d checks, %d failed\n", passes + fails, fails);
    return fails;
} }
