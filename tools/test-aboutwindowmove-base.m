// test-aboutwindowmove-base.m -- Direct-linked Mac Catalyst test of the native windows' base for a window of a fixed kind (174, 1.8.9.9):
// resizable / minimizable / movableByWindowBackground / drawsOwnFrame of DMNativeWindow (statusbar/MSBDNativeWindowFinder.m), About This iPad
// the first to use them. Built by tools/test-aboutwindowmove.sh.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <signal.h>
#include <unistd.h>
#include <execinfo.h>
#define gNativeLayer (*MSBDNativeLayerPtr())   // (the native windows' layer, as the core's other units reach it)

static int gFails, gPasses;
static const char *gStep = "start";
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gPasses++; else gFails++; }
static NSMutableArray<NSString *> *gLog;
static void TLog(NSString *s) { [gLog addObject:s ?: @""]; }
static BOOL TLogged(NSString *s) { for (NSString *l in gLog) if ([l containsString:s]) return YES; return NO; }

@interface TTouch : UITouch
@property (nonatomic) UITouchPhase tPhase; @property (nonatomic, weak) UIWindow *tWindow; @property (nonatomic, weak) UIView *tView; @property (nonatomic) CGPoint tAt;
@end
@implementation TTouch
- (UITouchPhase)phase { return _tPhase; } - (UIWindow *)window { return _tWindow; } - (UIView *)view { return _tView; } - (UITouchType)type { return UITouchTypeDirect; }
- (CGPoint)locationInView:(UIView *)v { return v ? [_tWindow convertPoint:_tAt toView:v] : _tAt; }
- (NSTimeInterval)timestamp { return 1.0; }
@end
static TTouch *TTouchOn(UIView *v) {
    TTouch *t = [TTouch new];
    t.tPhase = UITouchPhaseBegan; t.tWindow = gNativeLayer; t.tView = v; t.tAt = [v convertPoint:CGPointMake(2, 2) toView:nil];
    return t;
}

// (a window that draws its own frame and names its own title area, as About This iPad does)
@interface TOwnWindow : DMNativeWindow
@property (nonatomic, strong) UIView *top;
@end
@implementation TOwnWindow
- (UIView *)dm_titleArea { return self.top; }
@end

static id TIvar(id o, const char *name) { Ivar v = class_getInstanceVariable([DMNativeWindow class], name); return v ? object_getIvar(o, v) : nil; }
static void TCrashed(int sig) {
    void *f[48]; int n = backtrace(f, 48);
    fprintf(stderr, "CRASH signal %d in step: %s\n", sig, gStep);
    backtrace_symbols_fd(f, n, 2);
    _exit(99);
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    signal(SIGSEGV, TCrashed); signal(SIGBUS, TCrashed); signal(SIGILL, TCrashed); signal(SIGTRAP, TCrashed); signal(SIGABRT, TCrashed);
    @autoreleasepool {
        gLog = [NSMutableArray array];
        gMSBDStubLogHook = TLog;
        gNativeLayer = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];

        gStep = "a window as before";
        DMNativeWindow *plain = [[DMNativeWindow alloc] initWithTitle:@"Plain" frame:CGRectMake(100, 100, 600, 400)];
        [gNativeLayer addSubview:plain];
        [plain setNeedsLayout]; [plain layoutIfNeeded];
        UIView *gl = TIvar(plain, "_gripL"), *gr = TIvar(plain, "_gripR"), *chrome = TIvar(plain, "_chrome");
        Check(plain.resizable && plain.minimizable && !plain.movableByWindowBackground && !plain.drawsOwnFrame && [plain dm_titleArea] == nil,
              @"defaults: resizable, minimizable, not moved by its background, the base's own frame (every window before 174 as it was)");
        Check(gl && gr && !gl.hidden && !gr.hidden && chrome && !chrome.hidden && plain.layer.shadowOpacity > 0.3f,
              @"  ... both resize grips shown, the chrome and the base's shadow");
        Check(TIvar(plain, "_backgroundMove") == nil, @"  ... no background pan is added to it");
        Check([plain dm_takesPoint:CGPointMake(gl.frame.origin.x + 1, CGRectGetMaxY(gl.frame) - 1)], @"  ... the point of its grip just outside the window is its own");

        gStep = "a window of a fixed kind";
        TOwnWindow *w = [[TOwnWindow alloc] initWithTitle:@"About This iPad" frame:CGRectMake(200, 150, 280, 420)];
        w.minSize = CGSizeMake(280, 420);
        w.resizable = NO; w.minimizable = NO; w.drawsOwnFrame = YES; w.movableByWindowBackground = YES;
        UIView *body = [[UIView alloc] initWithFrame:w.bounds]; [w addSubview:body];
        w.top = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 280, 44)]; [body addSubview:w.top];
        UIView *inTop = [[UIView alloc] initWithFrame:CGRectMake(40, 4, 80, 30)]; [w.top addSubview:inTop];
        UIButton *closeB = [UIButton buttonWithType:UIButtonTypeCustom]; closeB.frame = CGRectMake(4, 4, 30, 30); [w.top addSubview:closeB];
        UIView *plainBg = [[UIView alloc] initWithFrame:CGRectMake(0, 60, 280, 100)]; [body addSubview:plainBg];
        UIButton *more = [UIButton buttonWithType:UIButtonTypeCustom]; more.frame = CGRectMake(90, 170, 100, 30); [body addSubview:more];
        UILabel *onMore = [[UILabel alloc] initWithFrame:CGRectMake(4, 4, 40, 20)]; [more addSubview:onMore];
        UITextView *tv = [[UITextView alloc] initWithFrame:CGRectMake(20, 210, 240, 40)]; tv.scrollEnabled = NO; [body addSubview:tv];
        UIScrollView *still = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 260, 280, 60)]; still.contentSize = CGSizeMake(280, 60); [body addSubview:still];
        UILabel *inStill = [[UILabel alloc] initWithFrame:CGRectMake(10, 10, 100, 20)]; [still addSubview:inStill];
        UIScrollView *scrolls = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 320, 280, 100)]; scrolls.contentSize = CGSizeMake(280, 300); [body addSubview:scrolls];
        UILabel *inScrolls = [[UILabel alloc] initWithFrame:CGRectMake(10, 10, 100, 20)]; [scrolls addSubview:inScrolls];
        [gNativeLayer addSubview:w];
        [w setNeedsLayout]; [w layoutIfNeeded];
        gl = TIvar(w, "_gripL"); gr = TIvar(w, "_gripR"); chrome = TIvar(w, "_chrome");
        Check(gl.hidden && gr.hidden, @"fixed size: no resize grips (hidden)");
        Check(![w dm_takesPoint:CGPointMake(gl.frame.origin.x + 1, CGRectGetMaxY(gl.frame) - 1)], @"  ... and the hidden grips' points outside the window are not its own");
        Check(chrome.hidden && w.layer.shadowOpacity == 0.0f, @"its own frame: the base's chrome (material, title bar, lights) and shadow not shown");

        gStep = "zoom and minimize";
        CGRect f0 = w.frame;
        [w zoom];
        Check(CGRectEqualToRect(w.frame, f0) && CGRectIsNull(w.restoreFrame) && TLogged(@"zoom asked, this window keeps its size"),
              @"-zoom (green, the Window menu, a title double-tap): nothing changes, logged");
        [w minimize];
        Check(!w.hidden && !w.dm_wasMinimized && CGAffineTransformIsIdentity(w.transform) && w.alpha == 1.0 && TLogged(@"minimize asked, this window has none"),
              @"-minimize (Command-M, the Window menu, Move to Strip, Minimize All, Home): nothing changes, logged");
        [w dm_minimizeNow];
        Check(!w.hidden && !w.dm_wasMinimized, @"-dm_minimizeNow: nothing changes");

        gStep = "the background pan";
        UIPanGestureRecognizer *bp = TIvar(w, "_backgroundMove");
        Check(bp && bp.view == w && bp.enabled && bp.maximumNumberOfTouches == 1 && bp.delegate == (id)w,
              @"moved by its background: one pan on the window itself, one finger, the window its delegate");
        Check([w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(plainBg)], @"  ... a touch on the background moves it");
        Check([w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(w.top)] && [w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(inTop)], @"  ... a touch on the title area (or a label in it) moves it");
        Check(![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(closeB)], @"  ... not from the red light (a control in the title area)");
        Check(![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(more)] && ![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(onMore)], @"  ... not from More Info... (a control, or its label)");
        Check(![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(tv)], @"  ... not from a text view (the fine print's links)");
        Check([w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(inStill)], @"  ... from content in a scroll view that does not scroll: moves");
        Check(![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(inScrolls)], @"  ... not from content that scrolls (it scrolls)");
        scrolls.scrollEnabled = NO;
        Check([w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(inScrolls)], @"  ... a scroll view with scrolling off is background again");
        UIScrollView *topScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(150, 0, 100, 44)]; topScroll.contentSize = CGSizeMake(400, 44); [w.top addSubview:topScroll];
        UIView *inTopScroll = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 20, 20)]; [topScroll addSubview:inTopScroll];
        Check([w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(inTopScroll)], @"  ... the title area always moves it, even over content that scrolls there");

        gStep = "switched back";
        w.movableByWindowBackground = NO;
        Check(TIvar(w, "_backgroundMove") == bp && !bp.enabled && ![w gestureRecognizer:bp shouldReceiveTouch:TTouchOn(plainBg)], @"movableByWindowBackground NO: the pan is off and takes no touch");
        w.resizable = YES; w.drawsOwnFrame = NO; [w setNeedsLayout]; [w layoutIfNeeded];
        Check(!gl.hidden && !gr.hidden && !chrome.hidden && w.layer.shadowOpacity > 0.3f, @"resizable again with the base's frame: grips, chrome and shadow back");
        w.resizable = NO; [w setNeedsLayout]; [w layoutIfNeeded];
        Check(gl.hidden && gr.hidden && !chrome.hidden, @"the base's frame but a fixed size: the chrome, no grips");
    }
    printf("test-aboutwindowmove-base: %d passed, %d failed\n", gPasses, gFails);
    return gFails ? 1 : 0;
}
