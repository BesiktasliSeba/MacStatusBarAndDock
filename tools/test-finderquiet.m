// test-finderquiet.m -- what a job of Finder's shows, asks or says while it works (statusbar/FinderProgress.h, FinderArchive.h; direct-linked, Mac Catalyst,
// Finder's real windows): the progress window never takes the keys, never ends a field or a sheet, never changes which window is active, until it is touched.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <unistd.h>
#include <signal.h>
#include <execinfo.h>

#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativeActive (*MSBDNativeActivePtr())
id FQBegin(NSString *title); void FQEnd(id task); void FQNobody(void); void FQAsk(id task, DMFinderWindow *w, NSString *title, void (^answer)(NSString *)); void FQBig(id task, DMFinderWindow *w, void (^answer)(BOOL)); void FQSays(dispatch_block_t say); DMFinderWindow *FQOps(void); void FQDock(void);   // (in the .sh: appended to the file under test)

static int gFail = 0;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFail++; }
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
static BOOL PumpUntil(double s, BOOL (^there)(void)) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (!there() && end.timeIntervalSinceNow > 0) Pump(0.02); return there(); }

// The typing: which field has it. (In a program without an application AppKit's keyboard helpers end it, so nothing of UIKit's own is asked.)
static __weak UITextField *gTyped; static int gEnds, gChanges;
static BOOL FBecome(UITextField *self, SEL _cmd) { gTyped = self; return YES; }
static BOOL FIs(UITextField *self, SEL _cmd) { return self && gTyped == self; }
static BOOL FResign(UITextField *self, SEL _cmd) { if (gTyped == self) gTyped = nil; return YES; }
static BOOL WEnd(UIView *self, SEL _cmd, BOOL force) { gEnds++; if (gTyped && [gTyped isDescendantOfView:self]) gTyped = nil; return YES; }
@interface FQApp : NSObject @end
@implementation FQApp - (NSString *)bundleIdentifier { return @"com.example.app"; } @end
@interface FQTouch : NSObject { @public BOOL pointer; UIWindow *win; } @end
@implementation FQTouch
- (UITouchType)type { return UITouchTypeDirect; } - (UIWindow *)window { return win; } - (UIView *)view { return win; } - (NSUInteger)tapCount { return 1; }
- (CGPoint)locationInView:(UIView *)v { return CGPointMake(300, 300); } - (BOOL)_isPointerTouch { return pointer; }
@end

static DMNativeWindow *Progress(void) { for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:NSClassFromString(@"DMProgressWindow")] && !w.hidden) return w; return nil; }
static DMNativeSheet *SheetIn(DMNativeWindow *w) { for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]] && (((DMNativeSheet *)v).then || ((DMNativeSheet *)v).cancelled)) return (DMNativeSheet *)v; return nil; }
static NSString *Title(DMNativeSheet *s) { NSMutableArray *q = [NSMutableArray array]; if (s) [q addObject:s]; while (q.count) { UIView *v = q[0]; [q removeObjectAtIndex:0]; if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text.length) return ((UILabel *)v).text; [q addObjectsFromArray:v.subviews]; } return @""; }
static DMFinderWindow *Window(CGFloat x) {
    DMFinderWindow *w = [[DMFinderWindow alloc] initWithTitle:@"Folder" frame:CGRectMake(x, 60, 640, 460)]; [w show];
    w.onActiveChanged = ^(DMNativeWindow *k, BOOL on) { gChanges++; }; return w;
}
static UITextField *Name(DMNativeWindow *w) { UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(20, 80, 200, 20)]; [w.contentView addSubview:f]; [f becomeFirstResponder]; return f; }   // (a new name being typed in a list)
static DMNativeWindow *Said(void) { for (DMNativeWindow *w in gNativeWindows) if ([w isMemberOfClass:DMNativeWindow.class] && SheetIn(w)) return w; return nil; }   // (a small window with a message, no Finder window)
static NSError *Oops(void) { return [NSError errorWithDomain:@"Finder" code:1 userInfo:@{NSLocalizedDescriptionKey: @"It went wrong."}]; }
static void Rest(DMNativeWindow *w) { DMNativeSheet *s = SheetIn(w); if (s) [s performSelector:@selector(dm_cancel)]; Pump(0.4); }

static void Crashed(int sig) { void *f[40]; int n = backtrace(f, 40); backtrace_symbols_fd(f, n, 1); signal(sig, SIG_DFL); raise(sig); }

int main(void) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0); signal(SIGSEGV, Crashed); signal(SIGABRT, Crashed); signal(SIGBUS, Crashed); signal(SIGTRAP, Crashed); signal(SIGILL, Crashed);
        gMSBDTestFinderAlwaysWritable = YES;
        gNativeWindows = [NSMutableArray array];
        gNativeLayer = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gNativeRotator = [[UIView alloc] initWithFrame:gNativeLayer.bounds]; [gNativeLayer addSubview:gNativeRotator];
        *MSBDFinderOnPtr() = YES;
        class_replaceMethod([UITextField class], @selector(becomeFirstResponder), (IMP)FBecome, "B@:"); class_replaceMethod([UITextField class], @selector(isFirstResponder), (IMP)FIs, "B@:");
        class_replaceMethod([UITextField class], @selector(resignFirstResponder), (IMP)FResign, "B@:"); class_replaceMethod([DMNativeWindow class], @selector(endEditing:), (IMP)WEnd, "B@:B");
        FQApp *app = [FQApp new];

        DMFinderWindow *a = Window(40), *b = Window(200); [a activate]; Pump(0.4); gChanges = 0; gEnds = 0;
        Check(gNativeActive == a && !Progress(), @"two Finder windows, the first one active");

        // ---- a name is typed while a job works
        UITextField *f = Name(a); id t = FQBegin(@"Copying “big”");
        BOOL shown = PumpUntil(4, ^BOOL { return Progress() != nil; }); Pump(0.3);
        Check(shown && gNativeActive == a && gChanges == 0 && gEnds == 0 && gTyped == f, [NSString stringWithFormat:@"a job longer than a second shows its window; the active one stays that, the name goes on being typed (shown %d, changes %d, ends %d)", shown, gChanges, gEnds]);
        Check(shown && gNativeWindows.lastObject == Progress() && Progress().superview.subviews.lastObject == Progress(), @"... it is on top of the others");
        FQEnd(t); Pump(0.4);
        Check(!Progress() && gNativeActive == a && gChanges == 0 && gEnds == 0 && gTyped == f, [NSString stringWithFormat:@"the job ends, its window goes: the same (changes %d, ends %d)", gChanges, gEnds]);

        // ---- the user goes on to an app while the job works
        t = FQBegin(@"Copying “big”"); PumpUntil(4, ^BOOL { return Progress() != nil; }); [f removeFromSuperview]; gTyped = nil; FQNobody(); gMSBDStubActiveApp = app; gChanges = 0;
        FQEnd(t); Pump(0.4);
        Check(!Progress() && gNativeActive == nil && gChanges == 0, @"an app is in front when the job ends: no window of Finder's comes before it");
        t = FQBegin(@"Copying “big”"); Pump(1.5); Check(!Progress() && gNativeActive == nil, @"a job begun behind an app shows no window"); FQEnd(t);
        [a fail:Oops() what:@"Copy"]; Pump(0.3);
        Check(SheetIn(a) && gNativeActive == nil && gChanges == 0, @"a job fails while an app is in front: its window says so, the app keeps the keys"); Rest(a);
        __block NSString *got = nil; __block int answers = 0; void (^answer)(NSString *) = ^(NSString *p) { got = p; answers++; };
        t = FQBegin(@"Expanding “x.zip”"); FQAsk(t, a, @"Password 1", answer); Pump(0.5);
        Check(SheetIn(a).field && gNativeActive == nil && gChanges == 0 && !gTyped, @"a password is asked for while an app is in front: the question is there, the app keeps the keys"); Rest(a); FQEnd(t); Pump(0.3);
        gMSBDStubActiveApp = nil;

        // ---- a password is typed
        [a activate]; Pump(0.2); gChanges = 0; answers = 0; t = FQBegin(@"Expanding “x.zip”"); FQAsk(t, a, @"Password 2", answer); Pump(0.3); UITextField *pass = SheetIn(a).field;
        BOOL begun = pass && gTyped == pass; Pump(2.4);
        Check(begun && gTyped == pass && gNativeActive == a && !Progress(), [NSString stringWithFormat:@"a password being typed keeps the keys, however long it takes; the progress window waits (began %d)", begun]);
        // (answered: the next question a moment later, while the first sheet is still fading out)
        pass.text = @"secret"; [SheetIn(a) performSelector:@selector(dm_ok)]; FQAsk(t, a, @"Password 3", answer); Pump(0.2);
        Check(answers == 1 && [got isEqualToString:@"secret"] && [Title(SheetIn(a)) isEqualToString:@"Password 3"] && gTyped && gTyped == SheetIn(a).field && !Progress(), @"asked again at once: in the same window, with the keys"); 
        [SheetIn(a) performSelector:@selector(dm_ok)]; Check(PumpUntil(4, ^BOOL { return Progress() != nil; }) && gNativeActive == a, @"answered: now the progress window comes"); FQEnd(t); Pump(0.4);

        // (stopped by its x while the question is up)
        answers = 0; t = FQBegin(@"Expanding “x.zip”"); FQAsk(t, a, @"Password 8", answer); Pump(0.3); BOOL up = SheetIn(a) != nil; [t performSelector:@selector(dm_stop)]; Pump(0.4);
        Check(up && !SheetIn(a) && answers == 1 && !got, @"the job is stopped while its password is asked for: the question goes with it"); FQEnd(t); Pump(0.4);

        // ---- a question while a new name is typed in that very window
        f = Name(a); gEnds = 0; answers = 0; t = FQBegin(@"Expanding “y.zip”"); FQAsk(t, a, @"Password 4", answer); Pump(1.0);
        Check(gTyped == f && gEnds == 0 && !SheetIn(a) && !answers, @"a password is needed while a name is typed there: the question waits");
        [f resignFirstResponder]; [f removeFromSuperview];
        Check(PumpUntil(2, ^BOOL { return SheetIn(a).field != nil; }) && gTyped == SheetIn(a).field, @"... and comes when the name is done"); Rest(a); Check(answers == 1 && !got, @"... Cancel answers it"); FQEnd(t); Pump(0.4);
        // (a name typed in another window: what a job says in its own does not end it)
        [b activate]; f = Name(b); gChanges = 0; gEnds = 0; [a fail:Oops() what:@"Copy"]; Pump(0.3);
        Check(SheetIn(a) && gNativeActive == b && gTyped == f && gEnds == 0, @"a job fails in one window while a name is typed in another: the typing goes on"); Rest(a); [f removeFromSuperview]; gTyped = nil;

        // ---- which window is next
        [a activate]; [b activate]; t = FQBegin(@"Copying “big”"); PumpUntil(4, ^BOOL { return Progress() != nil; }); [b close]; Pump(0.3);
        Check(Progress() && gNativeActive == a, @"the active window is closed: the next Finder window is active, not the progress window on top"); 
        [Progress() activate]; Check(gNativeActive == Progress(), @"the progress window is touched: it is active"); FQEnd(t); Pump(0.4); Check(!Progress() && gNativeActive == a, @"... and when it goes, the window behind it is");

        // ---- asked for where no Finder window stands (the Dock's Downloads, the desktop, Quick Look): the person waits for the question
        FQNobody(); gMSBDStubActiveApp = app; answers = 0; t = FQBegin(@"Expanding “x.zip”"); FQAsk(t, nil, @"Password 5", answer); Pump(0.4);
        Check(SheetIn(Progress()).field && gNativeActive == Progress() && gTyped == SheetIn(Progress()).field, @"opened from the Dock over an app: the password's question comes in front, with the keys");
        [SheetIn(Progress()) performSelector:@selector(dm_ok)]; FQAsk(t, nil, @"Password 6", answer); Pump(0.4);
        Check(answers == 1 && gNativeActive == Progress() && gTyped && [gTyped isDescendantOfView:Progress()], @"... a wrong one is asked for again there, with the keys"); Rest(Progress()); FQEnd(t); Pump(0.4);
        FQNobody(); __block int bigs = 0; t = FQBegin(@"Expanding “x.zip”"); FQBig(t, nil, ^(BOOL y) { bigs++; }); Pump(0.4);
        Check(SheetIn(Progress()) && gNativeActive == Progress(), @"... an archive that is unusually large: its question comes in front too"); Rest(Progress()); Check(bigs == 1, @"... Cancel answers it"); FQEnd(t); Pump(0.4);
        [a activate]; t = FQBegin(@"Expanding “x.zip”"); FQBig(t, a, ^(BOOL y) {}); Pump(0.4); Check(SheetIn(Progress()) && gNativeActive == a, @"with its Finder window open: on top, the active window stays that"); Rest(Progress()); FQEnd(t); Pump(0.4);
        // (something else was done meanwhile: it stays behind, and a tap on Finder in the Dock leads to it)
        for (int i = 0; i < 3; i++) {
            f = nil; gTyped = nil; FQNobody(); gMSBDStubActiveApp = app; if (i == 2) { [a activate]; f = Name(a); }
            t = FQBegin(@"Expanding “x.zip”"); if (i == 0) [t setValue:@(CACurrentMediaTime() - 9) forKey:@"began"]; if (i == 1) gMSBDStubActiveApp = [FQApp new];
            DMNativeWindow *on = gNativeActive; UITextField *had = gTyped; FQAsk(t, nil, @"Password 7", answer); Pump(0.3); NSString *what = @[@"a password is needed much later", @"... or in another app by now", @"... or while a name is typed"][i];
            Check(SheetIn(Progress()).field && gNativeActive == on && gTyped == had, [what stringByAppendingString:@": the question takes nothing"]);
            [f removeFromSuperview]; if (f) gTyped = nil;
            if (i == 1) [Progress() dm_minimizeNow];
            FQDock(); Pump(0.3); Check(Progress() && gNativeActive == Progress() && gTyped == SheetIn(Progress()).field, i == 1 ? @"... put away with its question: a tap on Finder in the Dock brings it back" : @"... a tap on Finder in the Dock leads to it, with the keys"); Rest(Progress()); FQEnd(t); Pump(0.4);
        }
        gMSBDStubActiveApp = nil;

        // ---- a job with no window to speak in (the desktop's, the Downloads stack's, its window closed) while the user is elsewhere (817)
        for (int i = 0; i < 4; i++) {
            FQNobody(); gTyped = nil; f = nil; gMSBDStubActiveApp = i == 0 ? app : nil; gMSBDStubKeysLocked = i == 1; if (i == 2) { [a activate]; f = Name(a); }
            DMNativeWindow *on = gNativeActive; UITextField *had = gTyped; gChanges = 0; int laid = gMSBDStubOverlays; __block int oks = 0;
            FQSays(^{ [FQOps() sheetTitle:@"Copy didn't work" message:@"It went wrong." field:nil action:nil destructive:NO then:^(NSString *x) { oks++; }]; }); Pump(0.3);
            NSString *when = @[@"in an app", @"at the Lock Screen", @"typing a name in a Finder window", @"on the desktop"][i]; DMNativeWindow *s = Said();
            if (i == 3) { Check(!s && gMSBDStubOverlays == laid + 1, @"a job without a window fails, the user is on the desktop: the dialog, as before"); break; }
            Check(gMSBDStubOverlays == laid && gNativeActive == on && gTyped == had && gChanges == 0, [NSString stringWithFormat:@"a job without a window fails, the user is %@: nothing comes over that, the keys stay (dialogs %d)", when, gMSBDStubOverlays - laid]);
            Check([Title(SheetIn(s)) isEqualToString:@"Copy didn't work"], @"... it stands in a small window of Finder's behind it"); [SheetIn(s) performSelector:@selector(dm_ok)]; Pump(0.4);
            Check(s && oks == 1 && ![gNativeWindows containsObject:s], @"... OK answers it, and the window goes"); [f removeFromSuperview]; gTyped = nil; gMSBDStubKeysLocked = NO;
        }
        gMSBDStubActiveApp = nil;

        // ---- a question for a progress window that lies behind another window, or is on its way into the Dock (817)
        [a activate]; t = FQBegin(@"Copying “big”"); PumpUntil(4, ^BOOL { return Progress() != nil; }); [a activate]; [a.superview bringSubviewToFront:a]; [gNativeWindows removeObjectIdenticalTo:a]; [gNativeWindows addObject:a]; Pump(0.3);
        BOOL behind = Progress().superview.subviews.lastObject != Progress(); bigs = 0; id u = FQBegin(@"Expanding “x.zip”"); FQBig(u, a, ^(BOOL y) { bigs++; }); Pump(0.4);
        Check(behind && SheetIn(Progress()) && Progress().superview.subviews.lastObject == Progress() && gNativeActive == a, [NSString stringWithFormat:@"the progress window lies behind Finder's (%d): its question brings it on top, the active window stays that", behind]); Rest(Progress()); FQEnd(u); Pump(0.3);
        DMNativeWindow *pw = Progress(); pw.dm_wasMinimized = YES; bigs = 0; u = FQBegin(@"Expanding “x.zip”"); FQBig(u, a, ^(BOOL y) { bigs++; });   // (as -minimize leaves it for the 0.36 s of its flight)
        BOOL landing = pw.dm_wasMinimized; if (landing) [pw dm_minimizeNow]; Pump(0.4);
        Check(!landing && !pw.hidden && SheetIn(pw), @"... on its way into the Dock: the question brings it back"); Rest(pw); FQEnd(u); FQEnd(t); Pump(0.4);
        for (DMNativeWindow *w in [gNativeWindows copy]) if ([w isKindOfClass:DMFinderWindow.class] && w != a && w != b) [w close];
        a.hidden = YES; BOOL bWas = [gNativeWindows containsObject:b]; if (bWas) b.hidden = YES; NSArray *put = [gNativeWindows copy]; [gNativeWindows removeObjectsInArray:@[a, b]];
        t = FQBegin(@"Copying “big”"); PumpUntil(4, ^BOOL { return Progress() != nil; }); pw = Progress(); [pw dm_minimizeNow]; Pump(0.2); NSUInteger had = gNativeWindows.count; FQDock(); Pump(0.3);
        Check(pw && !pw.hidden && gNativeActive == pw && gNativeWindows.count == had, @"the progress window is all of Finder's that is in the Dock: a tap on Finder brings it back, no new window"); FQEnd(t); Pump(0.4);
        for (DMNativeWindow *w in put) if (![gNativeWindows containsObject:w] && (w == a || w == b)) [gNativeWindows addObject:w]; a.hidden = NO; [a activate]; Pump(0.2);

        // ---- stopped while its question waits for a name being typed (817)
        f = Name(a); gEnds = 0; answers = 0; got = @"none yet"; t = FQBegin(@"Compressing"); FQAsk(t, a, @"Password 9", answer); Pump(0.1); atomic_store((_Atomic int *)((char *)(__bridge void *)t + ivar_getOffset(class_getInstanceVariable([t class], "stop"))), 1); Pump(0.8);
        Check(!SheetIn(a) && gTyped == f && gEnds == 0 && answers == 1 && !got, [NSString stringWithFormat:@"a job is stopped while its question waits for a name being typed: no question, the name goes on being typed (answers %d)", answers]);
        Rest(a); [f removeFromSuperview]; gTyped = nil; FQEnd(t); Pump(0.3);

        // ---- a mouse is no finger (its click reaches SpringBoard as a direct touch)
        UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:nil action:NULL]; hold.name = @"dm.finder.drag"; FQTouch *touch = [FQTouch new]; touch->win = gNativeLayer; BOOL was[2];
        for (int i = 0; i < 2; i++) { touch->pointer = i; [(id<UIGestureRecognizerDelegate>)a gestureRecognizer:hold shouldReceiveTouch:(UITouch *)touch]; was[i] = [[a valueForKey:@"fingerDown"] boolValue]; }
        Check(was[0] && !was[1], [NSString stringWithFormat:@"a finger's press is one, a mouse's or trackpad's is not (%d, %d)", was[0], was[1]]);

        printf("test-finderquiet: %d failed\n", gFail);
        return gFail ? 1 : 0;
    }
}
