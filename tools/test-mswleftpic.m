// test-mswleftpic.m -- the picture of the desktop under the open Mac Switcher has no Mac Switcher in it (KT, iPadOS 18.5, 25 Dec 2026: a desktop came
// in "in portrait" first on an iPad in landscape, and its tile in the strip showed the same). The real functions are cut out of
// statusbar/MSBDMacSwitcher.m by test-mswleftpic.sh (leftpic-real.inc). The screen is played as iPadOS 16 to 18 drew it on the iPads (17.5.1, 25 Dec):
// a picture draws the windows it lists, bottom first, and SpringBoard's root scene window draws our own window once more, blown up and unturned.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
static int gFails = 0, gN = 0;
static void Check(BOOL ok, NSString *what) { gN++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void DMLog(NSString *s) { (void)s; }
static BOOL DMTestFlag(const char *f) { (void)f; return NO; }
static void DMMSWSpanBegin(void) { }
static void DMMSWSpanEnd(NSString *s) { (void)s; }

@class UIScreen;
@interface UIView : NSObject @property (nonatomic, strong) NSArray<NSString *> *drawn; @end   // (a picture: what is drawn in it, bottom first)
@implementation UIView @end
@interface UIWindow : UIView @property (nonatomic, copy) NSString *name; @property (nonatomic, weak) UIScreen *screen; @end
@implementation UIWindow @end
@interface UIRootSceneWindow : UIWindow @end
@implementation UIRootSceneWindow @end
@interface SBRootSceneWindow : UIRootSceneWindow @end   // (SpringBoard's: a class of its own under UIKit's)
@implementation SBRootSceneWindow @end
static UIWindow *gMSWWindow; static NSMutableArray<UIWindow *> *gWindows;
static NSArray<UIWindow *> *DMAllWindows(void) { return gWindows; }
static int gPlain, gPlainWaiting, gParts; static BOOL gThrow, gNil, gHas;
@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds;
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after;
- (id)_snapshotExcludingWindows:(id)skip withRect:(CGRect)r;
@end
@implementation UIScreen
- (UIView *)draw:(NSArray *)skip {
    NSMutableArray *a = [NSMutableArray array];
    for (UIWindow *w in gWindows) {
        if (w.screen != self || [skip containsObject:w]) continue;
        [a addObject:w.name];
        if ([w isKindOfClass:[UIRootSceneWindow class]] && gMSWWindow.screen == self) [a addObject:@"the switcher once more"];
    }
    UIView *v = [UIView new]; v.drawn = a; return v;
}
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after { gPlain++; if (after) gPlainWaiting++; return [self draw:@[]]; }
- (id)_snapshotExcludingWindows:(id)skip withRect:(CGRect)r {
    (void)r;
    if (gThrow) [NSException raise:@"Test" format:@"refused"];
    return gNil ? nil : [self draw:skip];
}
@end
static UIScreen *gScr, *gTV;
static UIScreen *DMMSWScreen(void) { return gScr; }
static BOOL DMMSWOpenShotWithoutViewOK(void) { return gHas; }
static const void *kMSWNotKeptKey = &kMSWNotKeptKey;
static NSUInteger gMSWCur = 1; static NSUInteger gAskedDesk;
static UIView *DMMSWDeskPicture(NSUInteger i, CGRect b) { gParts++; gAskedDesk = i; UIView *v = [UIView new]; v.drawn = @[[NSString stringWithFormat:@"desktop %lu from its parts %gx%g", (unsigned long)i + 1, b.size.width, b.size.height]]; return v; }

#include "leftpic-real.inc"

static UIWindow *Win(Class c, NSString *name, UIScreen *s) { UIWindow *w = [c new]; w.name = name; w.screen = s; [gWindows addObject:w]; return w; }
static void Reset(BOOL open) {
    gPlain = gPlainWaiting = gParts = 0; gThrow = gNil = NO; gHas = YES; gMSWWindow = nil; gWindows = [NSMutableArray array];
    Win([UIWindow class], @"wallpaper", gScr); Win([UIWindow class], @"home", gScr); Win([SBRootSceneWindow class], @"root", gScr);
    Win([UIWindow class], @"windows", gScr); Win([UIWindow class], @"dock", gScr); Win([UIWindow class], @"bar", gScr);
    if (open) gMSWWindow = Win([UIWindow class], @"the switcher", gScr);
    Win([UIWindow class], @"TV wallpaper", gTV); Win([SBRootSceneWindow class], @"TV root", gTV);
}
static BOOL NotKept(UIView *v) { return [objc_getAssociatedObject(v, kMSWNotKeptKey) boolValue]; }
static BOOL Clean(UIView *v) { for (NSString *n in v.drawn) if ([n hasPrefix:@"the switcher"]) return NO; return YES; }
int main(void) { @autoreleasepool {
    gScr = [UIScreen new]; gScr.bounds = CGRectMake(0, 0, 1366, 1024); gTV = [UIScreen new]; gTV.bounds = CGRectMake(0, 0, 1920, 1080);
    NSArray *desk = @[@"wallpaper", @"home", @"windows", @"dock", @"bar"];
    NSString *src = nil; UIView *p;

    Reset(YES); p = DMMSWLeftPictureNow(YES, &src);
    Check(p && Clean(p), [NSString stringWithFormat:@"the view open: no Mac Switcher in the desktop's picture (drawn: %@)", [p.drawn componentsJoinedByString:@", "]]);
    Check([p.drawn isEqualToArray:desk], @"  ... wallpaper, Home Screen, the apps' windows, the Dock and the bar all in it, in their order");
    Check(!NotKept(p) && gPlain == 0 && gParts == 0, @"  ... a picture of the screen, so it may be kept as the desktop's tile");
    p = DMMSWScreenWithoutView();
    Check([p.drawn isEqualToArray:desk], @"the picture taken once the view stands (its own call) is the same");

    Reset(YES); UIScreen *ipad = gScr; UIWindow *msw = gMSWWindow; msw.screen = gTV; gScr = gTV; p = DMMSWLeftPictureNow(YES, &src);
    Check([p.drawn isEqualToArray:@[@"TV wallpaper"]], [NSString stringWithFormat:@"the view on another display: that display's picture without it (drawn: %@)", [p.drawn componentsJoinedByString:@", "]]);
    Check(DMMSWPicSkip(gTV).count == 2 && DMMSWPicSkip(ipad).count == 2, @"  ... only that display's root scene window is left out with our own");
    gScr = ipad;

    Reset(NO); p = DMMSWLeftPictureNow(NO, &src);
    Check(gPlain == 1 && gPlainWaiting == 0 && gParts == 0 && Clean(p), @"the view closed: the plain picture of the screen, not waiting for a drawing");
    Check(DMMSWPicSkip(gScr).count == 1, @"  ... no window of ours: nothing but the root scene window in the list, no exception");

    for (int how = 0; how < 3; how++) {
        Reset(YES); gHas = how != 0; gNil = how == 1; gThrow = how == 2;
        NSString *w = @[@"UIKit has no such call", @"UIKit gives none", @"UIKit throws"][how];
        p = DMMSWLeftPictureNow(YES, &src);
        Check(p && Clean(p) && gPlain == 0, [NSString stringWithFormat:@"%@, the view open: never the plain picture of the screen (the view is in it) (drawn: %@)", w, [p.drawn componentsJoinedByString:@", "]]);
        Check(gParts == 1 && gAskedDesk == gMSWCur && [p.drawn.firstObject hasSuffix:@"1366x1024"], @"  ... the desktop on screen drawn from its parts, as large as the screen");
        Check(NotKept(p), @"  ... and marked: never kept as its tile");
    }
    printf("%s: %d checks, %d failed\n", gFails ? "test-mswleftpic FAILED" : "test-mswleftpic", gN, gFails);
    return gFails ? 1 : 0;
} }
