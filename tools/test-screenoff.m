// test-screenoff.m -- the screen goes off or the iPad locks while something of ours is open (677), for test-screenoff.sh: the watch of the Dock's Downloads
// stack (dock/Downloads.m) and the question about a new resolution (statusbar/MSBDDisplayRegistry.m), the real code.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <notify.h>
#include <dlfcn.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; fflush(stdout); }
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]]; }
static void DMLog(NSString *s) {}
static BOOL gLocked, gCover, gDark; static BOOL DMScreenOnAndUnlocked(void) { return !gLocked && !gDark; } static BOOL DMCoverSheetShown(void) { return gCover; }
// (what puts the question away besides the lock, 701)
static BOOL gCC, gGA; static BOOL DMControlCenterActive(void) { return gCC; } static BOOL DMSwitcherVisible(void) { return NO; } static BOOL MSBDWin_DMSpotlightShown(void) { return NO; } static BOOL MSBDGuidedAccessActive(void) { return gGA; }
@interface UIView : NSObject @property (nonatomic) CGRect bounds; @property (nonatomic, strong) UIView *window; @property (nonatomic, strong) id superview; @end @implementation UIView @end
@interface UIControl : UIView @end @implementation UIControl @end
@interface UILabel : UIView @property (nonatomic, copy) NSString *text; @end @implementation UILabel @end
// ---- the Downloads stack
static NSString *gFrontApp = @"app"; static NSString *DMDownloadsFrontBundle(void) { return gFrontApp; } static BOOL gMore; static BOOL DMDLMoreDisplays(void) { return gMore; } static BOOL DMDownloadsSwitcherVisible(void) { return NO; } static int gLooks; static BOOL DMDockReallyOnScreen(id w) { gLooks++; return YES; }   // (no passcode: SpringBoard says "not locked", the Dock is still there)
@interface DMDownloadsPanel : NSObject @property (nonatomic, strong) NSTimer *dockWatch; @property (nonatomic, strong) UIView *hostWindow, *panel; @property (nonatomic) BOOL dragLifted, dismissAfterDrag; @property (nonatomic, strong) id dragRow; @property (nonatomic) int closed; @property (nonatomic) CFTimeInterval openedAt; - (BOOL)frontOfItsTap; - (BOOL)isOpen; - (void)dismissAnimated:(BOOL)a; - (void)startDockWatch; @end
#include "so-dark.inc"
static int gBack; static void Back(CGPoint p, BOOL drop, BOOL copy) { if (!drop) gBack++; }
#define dlsym(h, n) (strcmp((n), "MSBDFinderDragEndAt") == 0 ? (void *)Back : NULL)
@implementation DMDownloadsPanel
- (void)dismissAnimated:(BOOL)a { if (self.dragLifted) { self.dismissAfterDrag = YES; return; } self.closed++; self.panel = nil; }   // (its first line is the real one's: test-screenoff.sh looks)
- (BOOL)isOpen { return self.panel != nil; }
- (BOOL)hostIsGone { return NO; }   // (a display that is unplugged: test-dlunplug)
#include "so-watch.inc"
@end
// ---- the question about a new resolution
#define MSBD_DISP_FLAT_MAX 200
#define MSBD_DISP_SCALE_PENDING_KEY "p"
#define MSBD_DISP_SCALE_KEEP_SECONDS 15
static UIView *gOverlay; static int gCards; static BOOL gReverted, gListed = YES;
static void DMCloseOverlay(void) { gOverlay.superview = nil; gOverlay = nil; }
static BOOL MSBDDispFlatKey(char *b, size_t n, const char *d, const char *p, const char *k) { return NO; } static NSDictionary *MSBDDispStoreAll(void) { return @{}; } static void DMMoreSpaceDropRecord(NSString *d, long at) {}
static void DMMoreSpaceApply(NSString *d, int o, BOOL b, void (^t)(BOOL, BOOL, unsigned long long, int)) { gReverted = YES; if (t) t(NO, gListed, 0, 0); } static BOOL MSBDDispScaleRevertDone(BOOL took, BOOL listed, unsigned long long c, int d, int e) { return took || listed; }
static BOOL MSBDDispScaleRevertsNow(BOOL a, long now, long asked) { return !a && now - asked >= MSBD_DISP_SCALE_KEEP_SECONDS; }
static UIControl *DMKeepCard(NSString *q, UILabel **l, void (^a)(BOOL)) { UIControl *c = [UIControl new]; c.superview = @"window"; *l = [UILabel new]; gOverlay = c; gCards++; return c; }
#include "so-ask.inc"
int main(void) { @autoreleasepool {
    int t = 0; notify_register_check(SO_NAME, &t); notify_set_state(t, 0);
    DMDownloadsPanel *p = [DMDownloadsPanel new]; p.panel = [UIView new]; [p startDockWatch]; Pump(0.4);
    Check(!p.closed && gLooks >= 2, @"the Downloads stack stays open while the screen is on, as before");
    notify_set_state(t, 1); Pump(0.3); int looks = gLooks; Pump(0.5);
    Check(p.closed == 1 && !p.dockWatch.valid && gLooks == looks, [NSString stringWithFormat:@"the screen goes off on an iPad without a passcode: it closes and nothing looks on (%d looks in half a second)", gLooks - looks]); [p.dockWatch invalidate];
    notify_set_state(t, 0); p = [DMDownloadsPanel new]; p.panel = [UIView new]; p.dragLifted = YES; [p startDockWatch]; Pump(0.2); notify_set_state(t, 1); Pump(0.3);
    Check(p.closed == 1 && gBack == 1 && !p.dragLifted, @"  ... also with an item of it on the finger: put back, not dropped (681)"); [p.dockWatch invalidate]; notify_cancel(t);
    {   // (664, P1x: the tap itself brings the iPad's app in front of the display's)
        int lit = 0; notify_register_check(SO_NAME, &lit); notify_set_state(lit, 0);
        void (^changed)(DMDownloadsPanel *) = ^(DMDownloadsPanel *q) { DMFrontAppChangedCallback(NULL, (__bridge void *)q, CFSTR("com.besiktasliseba.dockmagnification/frontAppChanged"), NULL, NULL); };
        DMDownloadsPanel *(^opens)(BOOL) = ^(BOOL more) { gMore = more; gFrontApp = @"the display's"; DMDownloadsPanel *q = [DMDownloadsPanel new]; q.panel = [UIView new]; [q startDockWatch]; Pump(0.2); return q; };
        p = opens(YES); gFrontApp = @"the iPad's"; changed(p); Pump(0.4); Check(!p.closed, @"coming from the display: the tap on the iPad's Downloads makes the iPad's app the one in front, the stack stays (P1x)");
        Pump(0.8); Check(!p.closed, @"  ... also later: the look has taken the new app as its own"); gFrontApp = @"another"; Pump(0.3); Check(p.closed == 1, @"  ... another app that comes forward after that closes it, as before");
        p = opens(YES); Pump(1.2); changed(p); Check(p.closed == 1, @"  ... and so does the bar's word after that time"); [p.dockWatch invalidate];
        p = opens(NO); gFrontApp = @"another"; changed(p); Check(p.closed == 1, @"the iPad alone: at once, as before"); [p.dockWatch invalidate];
        p = opens(NO); gFrontApp = @"another"; Pump(0.3); Check(p.closed == 1, @"  ... by its own look too"); [p.dockWatch invalidate];
        p = opens(YES); DMFrontAppChangedCallback(NULL, (__bridge void *)p, CFSTR("com.besiktasliseba.appbridge.anytouch"), NULL, NULL); Check(p.closed == 1, @"a touch in an app closes it at once, a display or not"); [p.dockWatch invalidate]; gMore = NO; gFrontApp = @"app"; notify_cancel(lit);
    }
    DMMoreSpaceAsk(@"display", 1); Check(gCards == 1, @"a new resolution: the question is there");
    DMCloseOverlay(); Pump(1.3); Check(gCards == 2, @"  ... and again when a menu had taken its place, as before");
    gDark = gLocked = YES; DMCloseOverlay(); Pump(1.4); Check(gCards == 2 && !gOverlay, [NSString stringWithFormat:@"the screen goes off: the question does not come back over the Lock Screen (%d)", gCards - 2]);
    gDark = gLocked = NO; gCover = YES; Pump(1.2); Check(gCards == 2, @"  ... nor over the Lock Screen of an iPad without a passcode");
    gCover = NO; Pump(1.3); Check(gCards == 3 && gOverlay, @"  ... unlocked in time: it is there again");
    gCC = YES; DMCloseOverlay(); Pump(1.4); BOOL cc = gCards == 3 && !gOverlay; gCC = NO; gGA = YES; Pump(1.2); Check(cc && gCards == 3 && !gOverlay, @"  ... Control Center opens, a Guided Access session begins: it does not come back over them");
    gGA = NO; Pump(1.3); Check(gCards == 4 && gOverlay, @"  ... and comes again after them");
    DMCloseOverlay(); gDark = gLocked = YES; int before = gCards; DMMoreSpaceAsk(@"display", 1); Pump(0.3); Check(gCards == before && !gOverlay, @"locked while the display was still changing: the first question does not come over the Lock Screen (681)");
    gDark = gLocked = NO; Pump(1.3); Check(gCards == before + 1 && gOverlay, @"  ... it comes with the unlock");
    gThere = NO; Pump(3.2); Check(gOverlay && !gReverted, @"the display is away for three seconds, as while it takes the new resolution: the question waits"); gThere = YES; Pump(1.2);
    DMCloseOverlay(); DMMoreSpaceAsk(@"display", 1); gReverted = NO; gThere = gListed = NO; Pump(6.4); Check(!gOverlay && gReverted, @"the display is unplugged: nobody is asked about it any more (691)");
    Check([gDMMoreSpaceStartReverts[@"display"][@"gone"] boolValue] && [gDMMoreSpaceStartReverts[@"display"][@"old"] intValue] == 1, @"  ... and its old resolution waits for it");
    gThere = gListed = YES; [gDMMoreSpaceStartReverts removeAllObjects]; DMMoreSpaceAsk(@"display", 1); Pump(0.2); [gDMMoreSpaceTimer fire]; Check(gOverlay && !gDMMoreSpaceStartReverts.count, @"  ... a question about a display that is there keeps its own 15 seconds");
    printf(fails ? "test-screenoff: %d FAILED\n" : "test-screenoff: all rows pass\n", fails); return fails ? 1 : 0;
} }
