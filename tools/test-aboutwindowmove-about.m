// test-aboutwindowmove-about.m -- Direct-linked Mac Catalyst run of the REAL About This iPad code (statusbar/MSBDSystemMenus.m, 174 / 1.8.9.9):
// Apple menu > About This iPad opens it as a window of its own (DMAboutWindow, DMAboutOpenAsWindow) when the native windows' host is there, and
// as 1.8.9.8's panel over the windows when it is not; chosen again it comes forward, or replaces one of another style or on another desktop.
// The native windows' base is MSBDNativeTestStubs.m's stand-in (MSBD_STUB_M05_ONLY). Built by tools/test-aboutwindowmove.sh.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <signal.h>
#include <unistd.h>
#include <execinfo.h>

static int gFails, gPasses;
static const char *gStep = "start";
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gPasses++; else gFails++; }
static NSMutableArray<NSString *> *gLog;
static void TLog(NSString *s) { [gLog addObject:s ?: @""]; }
static BOOL TLogged(NSString *s) { for (NSString *l in gLog) if ([l containsString:s]) return YES; return NO; }
static void TCrashed(int sig) {
    void *f[48]; int n = backtrace(f, 48);
    fprintf(stderr, "CRASH signal %d in step: %s\n", sig, gStep);
    backtrace_symbols_fd(f, n, 2);
    _exit(99);
}
static NSArray<DMNativeWindow *> *TAboutWindows(void) {
    NSMutableArray *a = [NSMutableArray array];
    for (DMNativeWindow *w in gMSBDStubNativeWindows) if ([NSStringFromClass([w class]) isEqualToString:@"DMAboutWindow"]) [a addObject:w];
    return a;
}
static UIView *TPanelWin(void) { UIView *o = gMSBDStubOverlayView; return o.subviews.lastObject; }
static BOOL TClose(CGFloat a, CGFloat b) { return fabs(a - b) < 1.0; }

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    signal(SIGSEGV, TCrashed); signal(SIGBUS, TCrashed); signal(SIGILL, TCrashed); signal(SIGTRAP, TCrashed); signal(SIGABRT, TCrashed);
    @autoreleasepool {
        gLog = [NSMutableArray array];
        gMSBDStubLogHook = TLog;
        UIView *menuHost = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        CGRect desk = gMSBDStubUsableArea;

        gStep = "the class";
        Class A = NSClassFromString(@"DMAboutWindow"), P = NSClassFromString(@"DMAboutParts");
        Check(A && P && [A isSubclassOfClass:[DMNativeWindow class]], @"DMAboutWindow is one of the native windows (DMNativeWindow)");
        Check([A instancesRespondToSelector:NSSelectorFromString(@"dm_handleKey:")] && [A instancesRespondToSelector:@selector(accessibilityPerformEscape)],
              @"  ... it has keys of its own (Esc, Command-W, Command-M, Classic's Command-1...5) and the assistive escape");

        gStep = "no native windows' host: the panel";
        gMSBDStubNativeHost = nil;
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        UIView *pw = TPanelWin();
        Check(TLogged(@"[about] as the panel over the windows: no native windows' layer") && pw && pw.accessibilityViewIsModal && TClose(pw.frame.size.width, 280.0)
              && TClose(CGRectGetMidX(pw.frame), 683.0) && pw.frame.origin.y >= 32.0,
              @"no host for the native windows: 1.8.9.8's panel, centred in the overlay, modal for assistive features, 280 wide (Modern)");
        Check(pw.autoresizingMask == (UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin),
              @"  ... its margins flexible, as before");
        *MSBDAboutStyleClassicPtr() = YES;
        [gLog removeAllObjects];
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        pw = TPanelWin();
        Check(pw && TClose(pw.frame.size.width, 580.0) && pw.accessibilityViewIsModal && pw.frame.origin.y >= 30.0, @"  ... Classic: the 580 wide panel, as before");
        *MSBDAboutStyleClassicPtr() = NO;

        gStep = "a host: the window";
        gMSBDStubNativeHost = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gMSBDStubNativeWindows = [NSMutableArray array]; gMSBDStubAwayNatives = [NSMutableArray array];
        gMSBDStubOverlayView = [[UIView alloc] initWithFrame:menuHost.bounds];   // (the Apple menu, open)
        [gLog removeAllObjects];
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        NSArray *abouts = TAboutWindows();
        DMNativeWindow *w = abouts.firstObject;
        Check(abouts.count == 1 && w.superview == gMSBDStubNativeHost && gMSBDStubOverlayView == nil && TLogged(@"[about] opened as a window (Modern)"),
              @"with the native windows' host: one About This iPad window, on the desktop; the Apple menu closed");
        Check(w && !w.resizable && !w.minimizable && w.movableByWindowBackground && w.drawsOwnFrame && [w.title isEqualToString:@"About This iPad"] && [w.appName isEqualToString:@"Finder"],
              @"  ... no resize, no minimize, moved by its background, its own frame; the menu bar's app \"Finder\"");
        Check(TClose(w.bounds.size.width, 280.0) && CGSizeEqualToSize(w.minSize, w.bounds.size), @"  ... 280 wide (Modern), its least size its own (the windows' 420 x 260 would have widened it)");
        Check(TClose(CGRectGetMidX(w.frame), CGRectGetMidX(desk)) && w.frame.origin.y >= CGRectGetMinY(desk) && TClose(CGRectGetMidY(w.frame), CGRectGetMidY(desk)),
              @"  ... centred on the desktop, below the menu bar");
        UIView *drawn = w.subviews.lastObject;
        Check(drawn && CGRectEqualToRect(drawn.frame, w.bounds) && !drawn.accessibilityViewIsModal && [w dm_titleArea] && [[w dm_titleArea] isDescendantOfView:drawn],
              @"  ... the drawn window fills it, not modal (a window among the others), its top the title area");
        Check(drawn.layer.shadowOpacity > 0.25f && w.layer.shadowOpacity == 0.0f, @"  ... its own shadow (1.8.9.8's), none of the base's");

        gStep = "the red light";
        id parts = [(id)w valueForKey:@"parts"];
        UIView *red = [parts valueForKey:@"redDot"];
        if (w.onActiveChanged) w.onActiveChanged(w, NO);
        UIColor *off = red.backgroundColor;
        if (w.onActiveChanged) w.onActiveChanged(w, YES);
        UIColor *on = red.backgroundColor;
        Check(red && ![off isEqual:on] && [on isEqual:[UIColor systemRedColor]], @"inactive: its red light grey; active again: red (macOS)");

        gStep = "chosen again";
        int acts = gMSBDStubNativeActivations;
        gMSBDStubOverlayView = [[UIView alloc] initWithFrame:menuHost.bounds];
        [gLog removeAllObjects];
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        Check(TAboutWindows().count == 1 && TAboutWindows().firstObject == w && gMSBDStubNativeActivations == acts + 1 && gMSBDStubNativeActive == w && gMSBDStubOverlayView == nil
              && TLogged(@"[about] already open on this desktop: brought forward"), @"chosen again on its desktop: the same window comes forward (one window, as on a Mac)");

        gStep = "moved, then the style changes";
        w.frame = CGRectOffset(w.frame, -150, 60);
        *MSBDAboutStyleClassicPtr() = YES;
        [gLog removeAllObjects];
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        DMNativeWindow *c = TAboutWindows().firstObject;
        Check(TAboutWindows().count == 1 && c != w && w.superview == nil && TLogged(@"the open one is of the other style: closed, a new one") && TLogged(@"[about] opened as a window (Classic)"),
              @"the style changed meanwhile: the open one closes, a new one of the chosen style");
        Check(TClose(c.bounds.size.width, 580.0) && TClose(CGRectGetMidX(c.frame), CGRectGetMidX(desk)), @"  ... Classic: 580 wide, centred on the desktop");

        gStep = "Classic: the close light";
        __block int closed = 0;
        c.onClose = ^(DMNativeWindow *x) { (void)x; closed++; };
        UIButton *closeB = nil;
        NSMutableArray *todo = c ? [NSMutableArray arrayWithObject:c] : [NSMutableArray array];
        while (todo.count && !closeB) { UIView *v = todo.lastObject; [todo removeLastObject]; if ([v isKindOfClass:[UIButton class]] && [v.accessibilityLabel isEqualToString:@"Close"]) closeB = (UIButton *)v; [todo addObjectsFromArray:v.subviews]; }
        [closeB sendActionsForControlEvents:UIControlEventTouchUpInside];
        Check(closeB && closed == 1 && c.superview == nil && TAboutWindows().count == 0, @"its red light closes the window (not the menu overlay)");

        gStep = "away on another desktop";
        *MSBDAboutStyleClassicPtr() = NO;
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        DMNativeWindow *a = TAboutWindows().firstObject;
        if (a) { [gMSBDStubNativeWindows removeObjectIdenticalTo:a]; [a removeFromSuperview]; [gMSBDStubAwayNatives addObject:a]; }   // (the Mac Switcher took it away)
        [gLog removeAllObjects];
        MSBDSystemMenusOpenAboutThisIPad(menuHost);
        DMNativeWindow *b = TAboutWindows().firstObject;
        Check(b && b != a && TAboutWindows().count == 1 && ![gMSBDStubAwayNatives containsObject:a] && TLogged(@"the open one is on another desktop: closed there, a new one here"),
              @"open on another desktop: that one closes (never back with its desktop), a new one here");

        gStep = "the escape";
        __block int closedB = 0;
        b.onClose = ^(DMNativeWindow *x) { (void)x; closedB++; };
        BOOL esc = [b accessibilityPerformEscape];
        Check(esc && closedB == 1 && TAboutWindows().count == 0, @"the assistive escape closes it");
    }
    printf("test-aboutwindowmove-about: %d passed, %d failed\n", gPasses, gFails);
    return gFails ? 1 : 0;
}
