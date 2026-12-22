// tools/test-alertroom-objc.m: Mac Catalyst test of common/AlertQueue.h's alert window (370): the real MSBDMakeAlertWindow and its
// MSBDAlertHostWindow, in a stand-in turned SpringBoard: the screen's coordinateSpace is the turned interface's, the window scene's space is the
// screen's fixed portrait space (B75). Checks:
//   - a keyboard notification whose frames are in the scene's space (the docked keyboard in landscape; End and Begin, the private and the public
//     notifications; the numbers logged on iPadOS 17.5.1) is converted from there: the docked keyboard lands at the screen's bottom edge and
//     leaves the alert its room (the 1.9.0.1 conversion leaves none) in both landscapes;
//   - frames that come in the turned space (a keyboard docked by dragging it down, a small floating one, every frame upside down) and every other
//     rect (a caret, the alert itself, the menu bar, a rect that is not a number, CGRectZero) are UIKit's own conversion;
//   - portrait (the two spaces agree), another screen, or a plain UIWindow: UIKit's own conversion;
//   - UIKit's own computation (the alert's _UIKeyboardLayoutAlignmentView, Mac Catalyst's UIKitCore, run when present): it converts with the
//     window's convertRect:fromCoordinateSpace: from screen.coordinateSpace; a plain window leaves no room, ours puts the keyboard at the bottom edge;
//   - frames of no height right after the docked keyboard (1.9.2; the numbers logged on iPadOS 16.7.7): within MSBD_ALERT_SLIVER_S, with no
//     "will hide", they stand for that keyboard (also in UIKit's own computation); later, from "will hide" on, after a keyboard in the turned
//     space, a point off, CGRectZero, or in portrait: UIKit's own;
//   - the class is made once, and an alert window goes away with its alert (no observer keeps it).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include <math.h>
#include <unistd.h>
#include "../common/AlertQueue.h"
#ifndef MSBD_ALERT_SLIVER_S
#define MSBD_ALERT_SLIVER_S 0.5   // (a tree without the 1.9.2 rule: the same wait)
#endif

// UIKit's own computation of the room under an alert (the alert's _UIKeyboardLayoutAlignmentView; private, present in Mac Catalyst's UIKitCore).
@interface NSObject (ARUIKit)
+ (CGRect)_frameInBoundsForKeyboardFrame:(CGRect)r inView:(UIView *)v;
@end
static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static BOOL same(CGRect a, CGRect b) {
    return fabs(a.origin.x - b.origin.x) < 0.01 && fabs(a.origin.y - b.origin.y) < 0.01 && fabs(a.size.width - b.size.width) < 0.01 && fabs(a.size.height - b.size.height) < 0.01;
}

// A coordinate space given by its transform into the screen's fixed portrait space.
@interface ARSpace : NSObject <UICoordinateSpace>
@property (nonatomic) CGAffineTransform toFixed;
@property (nonatomic) CGRect spaceBounds;
@end
@implementation ARSpace
- (CGRect)bounds { return self.spaceBounds; }
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id<UICoordinateSpace>)s {
    if ((id)s == self || ![(id)s isKindOfClass:[ARSpace class]]) return r;
    return CGRectApplyAffineTransform(CGRectApplyAffineTransform(r, self.toFixed), CGAffineTransformInvert(((ARSpace *)s).toFixed));
}
- (CGRect)convertRect:(CGRect)r fromCoordinateSpace:(id<UICoordinateSpace>)s {
    if ((id)s == self || ![(id)s isKindOfClass:[ARSpace class]]) return r;
    return [s convertRect:r toCoordinateSpace:self];
}
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id<UICoordinateSpace>)s { return [self convertRect:CGRectMake(p.x, p.y, 0, 0) toCoordinateSpace:s].origin; }
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(id<UICoordinateSpace>)s { return [self convertRect:CGRectMake(p.x, p.y, 0, 0) fromCoordinateSpace:s].origin; }
@end
// The window scene stand-in: only its coordinateSpace is read.
@interface ARScene : NSObject
@property (nonatomic, strong) ARSpace *space;
@end
@implementation ARScene
- (id<UICoordinateSpace>)coordinateSpace { return self.space; }
@end

static ARSpace *gIface, *gFixed;   // the screen's coordinateSpace (turned interface) and the scene's (fixed portrait)
static ARScene *gScene;
static id gWinScreen;
static id gLastSpace;
static BOOL gSceneOn;   // (the stand-in world only while the checks run: UIKit's own window set-up and tear-down see the real one)
static IMP gRealScene, gRealConvert, gRealScreen, gRealBounds, gRealCoord;
static CGRect gScreenBounds;
// Another screen (a TV) whose space is the same as the iPad's: only "is it the iPad's own screen" keeps it out.
@interface ARScreen : NSObject
@end
@implementation ARScreen
- (id<UICoordinateSpace>)coordinateSpace { return gIface; }
@end

// UIWindow's own conversion in the stand-in: from either space into the window (= the turned interface).
static CGRect test_winConvert(id self, SEL cmd, CGRect r, id<UICoordinateSpace> space) {
    if (!gSceneOn) return ((CGRect (*)(id, SEL, CGRect, id<UICoordinateSpace>))gRealConvert)(self, cmd, r, space);
    gLastSpace = space;
    return [(id<UICoordinateSpace>)space convertRect:r toCoordinateSpace:gIface];
}
static id test_winScreen(id self, SEL cmd) { return gSceneOn ? gWinScreen : ((id (*)(id, SEL))gRealScreen)(self, cmd); }
static id test_winScene(id self, SEL cmd) { return gSceneOn ? gScene : ((id (*)(id, SEL))gRealScene)(self, cmd); }
static CGRect test_scrBounds(id self, SEL cmd) { return gSceneOn ? gScreenBounds : ((CGRect (*)(id, SEL))gRealBounds)(self, cmd); }
static id test_scrCoord(id self, SEL cmd) { return gSceneOn ? gIface : ((id (*)(id, SEL))gRealCoord)(self, cmd); }

// The world: the interface `w` x `h`, turned by `turn` from the fixed portrait screen (0 portrait, 1 and 3 the two landscapes, 2 upside down).
static void world(int turn, CGFloat w, CGFloat h) {
    gScreenBounds = CGRectMake(0, 0, w, h);
    gIface = [ARSpace new]; gIface.spaceBounds = gScreenBounds;
    if (turn == 1) gIface.toFixed = (CGAffineTransform){ 0, 1, -1, 0, h, 0 };
    else if (turn == 2) gIface.toFixed = (CGAffineTransform){ -1, 0, 0, -1, w, h };
    else if (turn == 3) gIface.toFixed = (CGAffineTransform){ 0, -1, 1, 0, 0, w };
    else gIface.toFixed = CGAffineTransformIdentity;
    gFixed = [ARSpace new]; gFixed.toFixed = CGAffineTransformIdentity;
    gFixed.spaceBounds = (turn == 1 || turn == 3) ? CGRectMake(0, 0, h, w) : CGRectMake(0, 0, w, h);
    gScene = [ARScene new]; gScene.space = gFixed;
}
// The frame a keyboard notification carries in SpringBoard: the interface rect in the scene's (fixed) space.
static CGRect inScene(CGRect iface) { return [gIface convertRect:iface toCoordinateSpace:gFixed]; }
static void post(NSString *name, CGRect beginIface, CGRect endIface) {
    [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil userInfo:@{
        UIKeyboardFrameBeginUserInfoKey: [NSValue valueWithCGRect:inScene(beginIface)], UIKeyboardFrameEndUserInfoKey: [NSValue valueWithCGRect:inScene(endIface)] }];
}
static void postRaw(NSString *name, CGRect begin, CGRect end) {   // (the numbers as given: logged frames, frames in the turned space)
    [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil userInfo:@{
        UIKeyboardFrameBeginUserInfoKey: [NSValue valueWithCGRect:begin], UIKeyboardFrameEndUserInfoKey: [NSValue valueWithCGRect:end] }];
}
static void postOther(NSString *name, CGRect begin, CGRect end) {   // (another app's keyboard: "is local" no)
    [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil userInfo:@{ UIKeyboardIsLocalUserInfoKey: @NO,
        UIKeyboardFrameBeginUserInfoKey: [NSValue valueWithCGRect:begin], UIKeyboardFrameEndUserInfoKey: [NSValue valueWithCGRect:end] }];
}
static NSString *privName(void) {
    NSString * const *p = (NSString * const *)dlsym(RTLD_DEFAULT, "UIKeyboardPrivateWillChangeFrameNotification");
    return p && *p ? *p : @"UIKeyboardPrivateWillChangeFrameNotification";
}

int main(void) { @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);   // (a crash keeps the lines before it)
    gRealBounds = method_setImplementation(class_getInstanceMethod([UIScreen class], @selector(bounds)), (IMP)test_scrBounds);
    gRealCoord = method_setImplementation(class_getInstanceMethod([UIScreen class], @selector(coordinateSpace)), (IMP)test_scrCoord);
    gRealConvert = method_setImplementation(class_getInstanceMethod([UIWindow class], @selector(convertRect:fromCoordinateSpace:)), (IMP)test_winConvert);
    gRealScreen = method_setImplementation(class_getInstanceMethod([UIWindow class], @selector(screen)), (IMP)test_winScreen);
    gRealScene = method_setImplementation(class_getInstanceMethod([UIWindow class], @selector(windowScene)), (IMP)test_winScene);
    gWinScreen = [UIScreen mainScreen];
    const double alertH = 147.5, barH = 24.0;   // (the Rename alert with its field, logged on iPadOS 17.5.1: 370; our menu bar)

    Class k = MSBDAlertWindowClass();
    CHECK(k != [UIWindow class] && k == MSBDAlertWindowClass() && !strcmp(class_getName(k), "MSBDAlertHostWindow"), "one MSBDAlertHostWindow class, made once");

    __weak UIWindow *gone = nil;
    @autoreleasepool {
        world(3, 1194, 834);
        UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
        gone = w;
        gSceneOn = YES;
        CHECK([w isKindOfClass:k] && [w.accessibilityIdentifier isEqualToString:MSBD_ALERT_ID], "MSBDMakeAlertWindow makes a marked MSBDAlertHostWindow");

        struct { int turn; CGFloat w, h; const char *name; } worlds[] = { { 3, 1194, 834, "11-inch landscape (turn 3)" }, { 1, 1194, 834, "11-inch landscape (turn 1)" },
                                                                          { 3, 1366, 1024, "12.9-inch landscape" }, { 1, 1024, 768, "9.7-inch landscape" } };
        for (unsigned i = 0; i < sizeof(worlds) / sizeof(worlds[0]); i++) {
            world(worlds[i].turn, worlds[i].w, worlds[i].h);
            CGFloat W = worlds[i].w, H = worlds[i].h, kbH = W > H ? 398 : 320;
            CGRect docked = CGRectMake(0, H - kbH, W, kbH), below = CGRectMake(0, H, W, kbH);
            // UIKit's own conversion of the scene's frame (1.9.0.1): no room
            CGRect raw = [gIface convertRect:inScene(docked) toCoordinateSpace:gIface];
            CHECK(MSBDAlertRoomAbove(raw, H) < alertH + barH, "%s: the 1.9.0.1 reading of the docked keyboard leaves no room (%.0f)", worlds[i].name, MSBDAlertRoomAbove(raw, H));
            post(privName(), below, docked);
            CGRect got = [w convertRect:inScene(docked) fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gFixed && same(got, docked), "%s: the docked keyboard from the private notification lands at the bottom edge", worlds[i].name);
            CHECK(MSBDAlertRoomAbove(got, H) >= alertH + barH, "%s: the whole alert fits above it, below the menu bar (room %.0f)", worlds[i].name, MSBDAlertRoomAbove(got, H));
            CGRect gotBegin = [w convertRect:inScene(below) fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gFixed && same(gotBegin, below), "%s: its Begin frame (below the screen) too", worlds[i].name);
            CGRect floating = CGRectMake(W / 2 - 160, H / 2 - 130, 320, 260);
            post(UIKeyboardWillChangeFrameNotification, docked, floating);
            CHECK(same([w convertRect:inScene(floating) fromCoordinateSpace:gIface], floating) && gLastSpace == (id)gFixed, "%s: a floating keyboard (public notification)", worlds[i].name);
            post(UIKeyboardWillHideNotification, docked, below);
            CHECK(same([w convertRect:inScene(below) fromCoordinateSpace:gIface], below), "%s: the keyboard going away ends below the screen", worlds[i].name);
            // frames that come in the turned space: UIKit's own (a keyboard docked by dragging it down, a small floating one)
            CGRect dragged = docked, small = CGRectMake(2.337890625, H - 147.181552, 334, 54);
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, dragged);
            CHECK(same([w convertRect:dragged fromCoordinateSpace:gIface], dragged) && gLastSpace == (id)gIface, "%s: a docked keyboard whose frame comes in the turned space is UIKit's own", worlds[i].name);
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, small);
            CHECK(same([w convertRect:small fromCoordinateSpace:gIface], small) && gLastSpace == (id)gIface, "%s: a small floating keyboard in the turned space is UIKit's own", worlds[i].name);
            postRaw(UIKeyboardWillHideNotification, small, CGRectZero);   // (as logged: the floating keyboard going away ends in CGRectZero)
            CHECK(same([w convertRect:small fromCoordinateSpace:gIface], small) && gLastSpace == (id)gIface, "%s: the small floating keyboard going away is UIKit's own", worlds[i].name);
            // anything else: UIKit's own
            CGRect caret = CGRectMake(500, 200, 2, 20), alert = CGRectMake(W / 2 - 135, 300, 270, alertH), bar = CGRectMake(0, 0, W, barH);
            CHECK(same([w convertRect:caret fromCoordinateSpace:gIface], caret) && gLastSpace == (id)gIface, "%s: a caret is UIKit's own", worlds[i].name);
            CHECK(same([w convertRect:alert fromCoordinateSpace:gIface], alert) && gLastSpace == (id)gIface, "%s: the alert's own rect is UIKit's own", worlds[i].name);
            CHECK(same([w convertRect:bar fromCoordinateSpace:gIface], bar) && gLastSpace == (id)gIface, "%s: the menu bar is UIKit's own", worlds[i].name);
            [w convertRect:CGRectOffset(inScene(docked), 1, 0) fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "%s: a rect a point off the keyboard's frame is UIKit's own", worlds[i].name);
            [w convertRect:inScene(docked) fromCoordinateSpace:gFixed];
            CHECK(gLastSpace == (id)gFixed, "%s: a conversion from another space is left as asked", worlds[i].name);
        }
        // UIKit's own computation (Mac Catalyst's UIKitCore): it converts the notification's frame with the window's
        // convertRect:fromCoordinateSpace: from screen.coordinateSpace. A plain window: no room; ours: the keyboard at the bottom edge.
        Class K = objc_getClass("_UIKeyboardLayoutAlignmentView");
        if (K && [K respondsToSelector:@selector(_frameInBoundsForKeyboardFrame:inView:)]) {
            world(3, 1194, 834);
            CGRect docked = CGRectMake(0, 436, 1194, 398);
            gSceneOn = NO;
            UIWindow *pw = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            w.frame = CGRectMake(0, 0, 1194, 834);
            UIView *pc = [[UIView alloc] initWithFrame:pw.bounds], *oc = [[UIView alloc] initWithFrame:w.bounds];
            [pw addSubview:pc]; [w addSubview:oc];
            gSceneOn = YES;
            post(privName(), CGRectMake(0, 834, 1194, 398), docked);
            CGRect plainKB = [(id)K _frameInBoundsForKeyboardFrame:inScene(docked) inView:pc];
            CGRect oursKB = [(id)K _frameInBoundsForKeyboardFrame:inScene(docked) inView:oc];
            CHECK(MSBDAlertRoomAbove(plainKB, 834) < alertH + barH, "UIKit's own computation, a plain window: no room for the alert (keyboard %s)", NSStringFromCGRect(plainKB).UTF8String);
            CHECK(same(oursKB, docked) && MSBDAlertRoomAbove(oursKB, 834) >= alertH + barH, "UIKit's own computation, our alert window: the keyboard at the bottom edge, room %.0f (keyboard %s)",
                  MSBDAlertRoomAbove(oursKB, 834), NSStringFromCGRect(oursKB).UTF8String);
            gSceneOn = NO;
            [oc removeFromSuperview]; pw.hidden = YES; pw = nil;
            gSceneOn = YES;
        } else printf("note: no _UIKeyboardLayoutAlignmentView in this UIKit: UIKit's own computation not run\n");
        // the numbers logged on iPadOS 17.5.1 (12.9-inch, 370): in each landscape the docked keyboard's frame comes in the scene's space; a keyboard
        // docked by dragging a floating one down comes in the turned space, and so does a small floating one
        struct { int turn; CGRect seen; } logged[] = { { 1, { { 0, 0 }, { 481, 1366 } } }, { 3, { { 543, 0 }, { 481, 1366 } } } };
        for (unsigned i = 0; i < sizeof(logged) / sizeof(logged[0]); i++) {
            world(logged[i].turn, 1366, 1024);
            CGRect want = CGRectMake(0, 543, 1366, 481), fl = CGRectMake(2.337890625, 876.81844802342607, 334, 54);
            postRaw(UIKeyboardWillShowNotification, CGRectZero, logged[i].seen);
            CGRect got = [w convertRect:logged[i].seen fromCoordinateSpace:gIface];
            CHECK(same(got, want) && MSBDAlertRoomAbove(got, 1024) >= alertH + barH, "17.5.1 numbers, turn %d: %s comes to %s (room %.0f)", logged[i].turn,
                  NSStringFromCGRect(logged[i].seen).UTF8String, NSStringFromCGRect(got).UTF8String, MSBDAlertRoomAbove(got, 1024));
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, want);
            CGRect kept = [w convertRect:want fromCoordinateSpace:gIface];
            CHECK(same(kept, want) && gLastSpace == (id)gIface, "17.5.1 numbers, turn %d: the dragged-down keyboard {0, 543, 1366, 481} is UIKit's own", logged[i].turn);
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, fl);
            [w convertRect:fl fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "17.5.1 numbers, turn %d: the small floating keyboard is UIKit's own", logged[i].turn);
        }
        // upside down (a half turn): the frames come in the turned space (17.5.1: {0, 981, 1024, 385}); they fit both ways, so UIKit's own
        world(2, 1024, 1366);
        CGRect ud = CGRectMake(0, 981, 1024, 385);
        postRaw(UIKeyboardWillShowNotification, CGRectMake(0, 1366, 1024, 385), ud);
        CGRect gotUD = [w convertRect:ud fromCoordinateSpace:gIface];
        CHECK(same(gotUD, ud) && gLastSpace == (id)gIface && MSBDAlertRoomAbove(gotUD, 1366) >= alertH + barH, "upside down: the keyboard's frame is UIKit's own (room %.0f)", MSBDAlertRoomAbove(gotUD, 1366));
        // portrait: the spaces agree, UIKit's own
        world(0, 834, 1194);
        CGRect pDocked = CGRectMake(0, 1194 - 320, 834, 320);
        post(privName(), CGRectMake(0, 1194, 834, 320), pDocked);
        CHECK(same([w convertRect:pDocked fromCoordinateSpace:gIface], pDocked) && gLastSpace == (id)gIface, "portrait: the spaces agree, UIKit's own conversion");
        [w convertRect:logged[1].seen fromCoordinateSpace:gIface];   // (kept in landscape above; the iPad turned to portrait with the alert up)
        CHECK(gLastSpace == (id)gIface, "portrait after landscape: a frame kept in landscape is UIKit's own once the spaces agree");
        // the numbers logged on iPadOS 16.7.7 (9.7-inch, 1.9.1.1 RC 5, F1): in each landscape the docked keyboard's frame comes in the scene's space,
        // then two frames of no height with no "will hide" ({0, 1024, 768, 0} and {0, 768, 1024, 0}, 7 to 290 ms later) while the keyboard stays
        // docked; read as they are, UIKit's alert sat in the middle behind the keyboard. Right after the docked keyboard they stand for it.
        struct { int turn; CGRect seen, below; } logged16[] = { { 1, { { 0, 0 }, { 408, 1024 } }, { { 0, 1024 }, { 408, 1024 } } },
                                                                { 3, { { 360, 0 }, { 408, 1024 } }, { { 360, 1024 }, { 408, 1024 } } } };
        const CGRect sliverA = CGRectMake(0, 1024, 768, 0), sliverB = CGRectMake(0, 768, 1024, 0), want16 = CGRectMake(0, 360, 1024, 408);
        for (unsigned i = 0; i < sizeof(logged16) / sizeof(logged16[0]); i++) {
            world(logged16[i].turn, 1024, 768);
            CGRect seen = logged16[i].seen;
            postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            CGRect got = [w convertRect:seen fromCoordinateSpace:gIface];
            CHECK(same(got, want16) && gLastSpace == (id)gFixed, "16.7.7 numbers, turn %d: the docked keyboard %s comes to %s", logged16[i].turn,
                  NSStringFromCGRect(seen).UTF8String, NSStringFromCGRect(got).UTF8String);
            // (Begin as UIKit gives it, the frame before; and CGRectZero, a Begin that tells nothing)
            postRaw(UIKeyboardWillChangeFrameNotification, i ? CGRectZero : seen, sliverA);
            postRaw(UIKeyboardWillChangeFrameNotification, i ? CGRectZero : sliverA, sliverB);
            for (int s = 0; s < 2; s++) {
                CGRect sl = s ? sliverB : sliverA, g = [w convertRect:sl fromCoordinateSpace:gIface];
                CHECK(same(g, want16) && gLastSpace == (id)gFixed && MSBDAlertRoomAbove(g, 768) >= alertH + barH,
                      "16.7.7 numbers, turn %d: the no-height frame %s right after it stands for the docked keyboard: %s (room %.0f)", logged16[i].turn,
                      NSStringFromCGRect(sl).UTF8String, NSStringFromCGRect(g).UTF8String, MSBDAlertRoomAbove(g, 768));
            }
            if (i == 0 && K && [K respondsToSelector:@selector(_frameInBoundsForKeyboardFrame:inView:)]) {   // (UIKit's own computation)
                gSceneOn = NO;
                w.frame = CGRectMake(0, 0, 1024, 768);
                UIView *oc = [[UIView alloc] initWithFrame:w.bounds];
                [w addSubview:oc];
                gSceneOn = YES;
                CGRect kb = [(id)K _frameInBoundsForKeyboardFrame:sliverB inView:oc];
                CHECK(same(kb, want16) && MSBDAlertRoomAbove(kb, 768) >= alertH + barH, "16.7.7 numbers, UIKit's own computation, our alert window: the no-height frame gives the docked keyboard, room %.0f (keyboard %s)",
                      MSBDAlertRoomAbove(kb, 768), NSStringFromCGRect(kb).UTF8String);
                gSceneOn = NO;
                [oc removeFromSuperview];
                gSceneOn = YES;
            }
            [w convertRect:CGRectOffset(sliverB, 1, 0) fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: a rect a point off the no-height frame is UIKit's own", logged16[i].turn);
            [w convertRect:CGRectZero fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: CGRectZero is still UIKit's own", logged16[i].turn);
            postRaw(UIKeyboardWillChangeFrameNotification, seen, CGRectZero);
            [w convertRect:CGRectZero fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: CGRectZero brought right after the docked keyboard is still UIKit's own", logged16[i].turn);
            // the keyboard going away: from "will hide" on, a no-height frame is UIKit's own (also the ones seen before, and one "will hide" brings)
            postRaw(UIKeyboardWillHideNotification, seen, logged16[i].below);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: after \"will hide\" the no-height frame seen before is UIKit's own", logged16[i].turn);
            postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postRaw(UIKeyboardWillHideNotification, seen, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: a no-height frame \"will hide\" brings is UIKit's own", logged16[i].turn);
            postRaw(UIKeyboardWillChangeFrameNotification, seen, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: a no-height frame after \"will hide\" with no docked keyboard since is UIKit's own", logged16[i].turn);
            // another app's keyboard (a minimized window with a focused field) going away at the turn: not ours, which stays docked
            for (int s = 0; s < 2; s++) {   // (its "will hide" first, then the frames; and only its "will hide")
                postRaw(UIKeyboardWillHideNotification, seen, logged16[i].below);
                postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
                postOther(UIKeyboardWillHideNotification, sliverA, sliverB);
                if (s == 0) postOther(UIKeyboardWillChangeFrameNotification, sliverB, sliverA);
                CGRect sl = s == 0 ? sliverA : sliverB, g = [w convertRect:sl fromCoordinateSpace:gIface];
                CHECK(same(g, want16) && gLastSpace == (id)gFixed, "16.7.7 numbers, turn %d: %s stands for the docked keyboard: %s", logged16[i].turn,
                      s == 0 ? "a no-height frame after another app's \"will hide\"" : "a no-height frame another app's \"will hide\" brings", NSStringFromCGRect(g).UTF8String);
            }
            // ... however late it comes (16.6, 11-inch, turn 3: 0.8 s after the docked keyboard), and a frame with a size of its own changes nothing here
            usleep((useconds_t)((MSBD_ALERT_SLIVER_S + 0.15) * 1e6));
            postOther(UIKeyboardWillShowNotification, sliverA, sliverA);
            CHECK(same([w convertRect:sliverA fromCoordinateSpace:gIface], want16) && gLastSpace == (id)gFixed, "16.6: another app's no-height frame %.2f s after our docked keyboard stands for it, turn %d",
                  MSBD_ALERT_SLIVER_S + 0.15, logged16[i].turn);
            postOther(UIKeyboardWillChangeFrameNotification, CGRectZero, CGRectMake(200, 300, 700, 260));   // (fits only as given: the turned space)
            postOther(UIKeyboardWillShowNotification, sliverA, sliverB);
            CHECK(same([w convertRect:sliverB fromCoordinateSpace:gIface], want16) && gLastSpace == (id)gFixed, "16.6: ... also after another app's floating keyboard, turn %d", logged16[i].turn);
            postRaw(UIKeyboardWillHideNotification, seen, logged16[i].below);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: ... until our own \"will hide\"", logged16[i].turn);
            // another app's docked keyboard: its own "will hide" ends it, and nothing stands for it late
            postOther(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postOther(UIKeyboardWillHideNotification, seen, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "another app's docked keyboard goes with its own \"will hide\", turn %d", logged16[i].turn);
            postOther(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            usleep((useconds_t)((MSBD_ALERT_SLIVER_S + 0.15) * 1e6));
            postOther(UIKeyboardWillChangeFrameNotification, seen, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "a no-height frame long after another app's docked keyboard is UIKit's own, turn %d", logged16[i].turn);
            postOther(UIKeyboardWillHideNotification, seen, logged16[i].below);
            // another app's docked keyboard, then ours: ours counts
            postOther(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postOther(UIKeyboardWillHideNotification, seen, sliverB);
            CHECK(same([w convertRect:sliverB fromCoordinateSpace:gIface], want16) && gLastSpace == (id)gFixed, "our docked keyboard after another app's: the other app's \"will hide\" does not end it, turn %d", logged16[i].turn);
            postRaw(UIKeyboardWillHideNotification, seen, logged16[i].below);
            // a keyboard in the turned space in between (a floating one): UIKit's own
            postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postRaw(UIKeyboardWillChangeFrameNotification, seen, CGRectMake(200, 300, 700, 260));   // (fits only as given: the turned space)
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: a no-height frame after a floating keyboard is UIKit's own", logged16[i].turn);
            // later than MSBD_ALERT_SLIVER_S after the docked keyboard: UIKit's own (also for a no-height frame that stood for it before)
            postRaw(UIKeyboardWillChangeFrameNotification, logged16[i].below, seen);
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gFixed, "16.7.7 numbers, turn %d: (set-up) the no-height frame stands for the docked keyboard", logged16[i].turn);
            usleep((useconds_t)((MSBD_ALERT_SLIVER_S + 0.15) * 1e6));
            postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, sliverB);
            [w convertRect:sliverB fromCoordinateSpace:gIface];
            CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, turn %d: a no-height frame %.2f s after the docked keyboard is UIKit's own", logged16[i].turn, MSBD_ALERT_SLIVER_S + 0.15);
            postRaw(UIKeyboardWillHideNotification, seen, logged16[i].below);
        }
        // portrait (the spaces agree): a no-height frame right after the docked keyboard is UIKit's own
        world(0, 768, 1024);
        post(UIKeyboardWillChangeFrameNotification, CGRectMake(0, 1024, 768, 313), CGRectMake(0, 711, 768, 313));
        postRaw(UIKeyboardWillChangeFrameNotification, CGRectZero, sliverA);
        [w convertRect:sliverA fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "16.7.7 numbers, portrait: a no-height frame is UIKit's own");
        postRaw(UIKeyboardWillHideNotification, CGRectMake(0, 711, 768, 313), CGRectMake(0, 1024, 768, 313));
        // not a number, no size
        world(3, 1194, 834);
        [w convertRect:CGRectMake(NAN, 0, 398, 1194) fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "a rect that is not a number is UIKit's own");
        postRaw(privName(), CGRectZero, inScene(CGRectMake(0, 436, 1194, 398)));   // (as UIKit posts a keyboard coming up: Begin is CGRectZero)
        [w convertRect:CGRectZero fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "CGRectZero (no keyboard) is UIKit's own");
        // another screen (a TV): UIKit's own
        CGRect docked = CGRectMake(0, 436, 1194, 398);
        post(privName(), CGRectMake(0, 834, 1194, 398), docked);
        gWinScreen = [ARScreen new];
        [w convertRect:inScene(docked) fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "a window on another screen: UIKit's own");
        gWinScreen = [UIScreen mainScreen];
        // no window scene: UIKit's own
        ARScene *keep = gScene; gScene = nil;
        [w convertRect:inScene(docked) fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "a window without a scene: UIKit's own");
        gScene = keep;
        // a plain window (not ours) keeps UIKit's conversion
        gSceneOn = NO;
        UIWindow *plain = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        gSceneOn = YES;
        [plain convertRect:inScene(docked) fromCoordinateSpace:gIface];
        CHECK(gLastSpace == (id)gIface, "a window that is not ours: UIKit's own");
        gSceneOn = NO;
        plain = nil;
        w.hidden = YES;
        w = nil;
    }
    CHECK(gone == nil, "the alert window goes away with its alert (no observer keeps it)");
    printf("test-alertroom-objc: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
} }
