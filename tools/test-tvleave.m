// test-tvleave.m -- the iPadOS 15 desktop on a display: what is open there when the pointer goes back to the iPad (statusbar/Ext15Desktop.m, the real
// functions cut out). Its Spotlight closes and gives the keys back; a file being dragged there is put back, not left on the cursor nor dropped.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdarg.h>

@interface UIView : NSObject
@property (nonatomic) CGFloat alpha; @property (nonatomic) CGPoint center; @property (nonatomic) BOOL hidden, userInteractionEnabled; @property (nonatomic, weak) UIView *superview;
- (void)removeFromSuperview; - (void)addSubview:(UIView *)v; - (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v;
+ (void)animateWithDuration:(double)d delay:(double)w options:(NSUInteger)o animations:(void (^)(void))a completion:(void (^)(BOOL))c;
@end
@implementation UIView
- (void)removeFromSuperview { self.superview = nil; }
- (void)addSubview:(UIView *)v { v.superview = self; }
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v { (void)v; return p; }
+ (void)animateWithDuration:(double)d delay:(double)w options:(NSUInteger)o animations:(void (^)(void))a completion:(void (^)(BOOL))c { (void)d; (void)w; (void)o; a(); if (c) c(YES); }
@end
@interface UIScreen : NSObject @property (nonatomic) CGRect bounds; + (instancetype)mainScreen; @end
@implementation UIScreen + (instancetype)mainScreen { static UIScreen *s; if (!s) { s = [UIScreen new]; s.bounds = CGRectMake(0, 0, 1194, 834); } return s; } @end
@interface UITextField : UIView @property (nonatomic, copy) NSString *text; - (void)resignFirstResponder; @end
@implementation UITextField - (void)resignFirstResponder {} @end
@interface Win : UIView @property (nonatomic, strong) id windowScene; @end
@implementation Win @end
@interface Lock : NSObject @property (nonatomic) BOOL gone; - (void)invalidate; @end
@implementation Lock - (void)invalidate { self.gone = YES; } @end
@interface MSBExt15TVApp : NSObject @property (nonatomic, strong) id box, scene; @end
@implementation MSBExt15TVApp @end
@interface Key : NSObject @property (nonatomic) long code; @property (nonatomic, copy) NSString *in; @end
@implementation Key - (long)_keyCode { return self.code; } - (BOOL)_isKeyDown { return YES; } - (NSString *)_modifiedInput { return self.in; } - (long)_modifierFlags { return 0; } @end
#define UIKeyModifierCommand (1 << 20)
#define UIViewAnimationOptionCurveEaseIn 0
#define kXTurns 0
#define kMSBDLeaveTime 0.1
#define kMSBDFadeTime 0.1
#define kMSBDSpringCalm 0
#define NSStringFromCGPoint(p) NSStringFromPoint(NSPointFromCGPoint(p))

typedef struct { BOOL down, begun, drags; } XPress;
static XPress gPress; static CGPoint gPressMoved; static BOOL gPressCancelled; static void XScrollDrop(void) {} static void XBannerLeft(NSString *why) { (void)why; }   // (test-tvscrollpress, test-ext15banner)
static BOOL gOnTV, gCarryAway, gLeaveUnderBar, gStayCarried, gTVLocked, gFileDrag; static CFTimeInterval gLeftAt, gVisitT0, gFDQueryAt; static int gVisitEvents, gVisitWarps, gVisitBridged, gVisitNotSent, gVisitHard, gFDProposal = -1;
static UIView *gShield, *gTVPanel, *gTVPanelScroll, *gTVRoot, *gTVCursor, *gFDTile, *gFDBadge, *gSpotResults; static Win *gTVWindow; static id gPanelFocusLock; static Lock *gSpotFocusLock; static UITextField *gSpotField; static NSArray *gSpotItems;
static NSString *gFDName, *gFDBundle, *gUnder; static CGPoint gTVCursorPos, gFDFrom; static NSMutableDictionary *gTVApps;
static NSMutableArray<NSString *> *gLog; static int gToApp, gOpened;
static void XL(NSString *f, ...) { (void)f; }
static NSString *XP(NSString *s) { return s; }
static double CACurrentMediaTime(void) { static double t; return t += 1; }
static CGFloat XPointerGain(void) { return 1; } static CGFloat XTVScale(void) { return 1; }
static void XPtrStatStop(void) {} static void XHoverOver(id a) { (void)a; } static void XLightsCursorGone(void) {} static void XOverviewEnd(NSString *w, BOOL a) { (void)w; (void)a; }
static void XOwnWindowsPointerGone(void) {} static void XChromePointerGone(void) {} static void XDockPointerGone(void) {} static void XCursor(BOOL a) { (void)a; } static void XSetPointerOnTV(BOOL a) { (void)a; }
static void XCarryAsk(int a, double x, double y) { (void)a; (void)x; (void)y; } static void XWarpGlobal(CGPoint p) { (void)p; } static CGPoint XInterfaceToGlobal(CGPoint p) { return p; }
static id MSBDFocusLock(id s, NSString *w, id *h) { (void)s; (void)w; (void)h; return [Lock new]; } static void MSBDFocusUnlock(id l) { [(Lock *)l invalidate]; }
static void MSBAnimate(double t, double d, double s, int o, void (^a)(void), void (^c)(BOOL)) { (void)t; (void)d; (void)s; (void)o; a(); if (c) c(YES); }
static void MSBAnimateSpring(int s, double d, int o, void (^a)(void), void (^c)(BOOL)) { (void)s; (void)d; (void)o; a(); if (c) c(YES); }
static BOOL MSBReduceMotion(void) { return NO; }
static void XPanelSeen(UIView *p, BOOL y) { (void)p; (void)y; } static void XPanelPose(UIView *p, BOOL y) { (void)p; (void)y; }
static NSString *XAppUnderCursor(CGPoint p, CGPoint *sp, CGFloat *k) { (void)p; (void)sp; (void)k; return gUnder; }
static BOOL XFDStage(NSString *b) { (void)b; return YES; } static void XFDSetBadge(int p) { (void)p; }
static void XFDSend(NSString *b, CGPoint p, int kind) { (void)p; [gLog addObject:[NSString stringWithFormat:@"%@ %d", b, kind]]; }
static void XBoxToFront(id b) { (void)b; } static void XFocusScene(id s, NSString *w) { (void)s; (void)w; }
static BOOL XPanelKey(id e) { (void)e; return NO; } enum { XLayerKey }; static BOOL XLayerTakes(int k, CGPoint p, id e) { (void)k; (void)p; (void)e; return NO; }
static void oHandleKey(id s, SEL c, id e) { (void)s; (void)c; (void)e; gToApp++; }
static void XSpotOpenSelected(void) { gOpened++; } static void XSpotSearch(NSString *t) { (void)t; } static void XSpotMove(int d) { (void)d; }
static void XClosePanel(NSString *why); static void XPanelKeys(void); static void XFileDragMove(BOOL end); void XSpotEnd(void);
__attribute__((unused)) static BOOL XFileDragActiveFwd(void) { return gFileDrag; }
static int gOtherDrags;
static void XDragMove(CGPoint t, BOOL end) { (void)t; if (gFileDrag) { XFileDragMove(end); return; } if (end) gOtherDrags += gPressCancelled ? 1 : 100; }   // (its first lines: a site check in the script)
#define dispatch_after(t, q, b) (void)(t)

#include "tvleave-real.inc"

static int gFail;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFail++; }
static void Type(NSString *s, long code) { Key *k = [Key new]; k.in = s; k.code = code; hHandleKey(nil, NULL, k); }
static void Fresh(NSString *panel) {
    gLog = [NSMutableArray array]; gToApp = gOpened = gOtherDrags = 0; gOnTV = YES; gTVLocked = NO; gPress = (XPress){NO, NO, NO}; gFileDrag = NO; gFDProposal = -1; gFDBundle = nil; gUnder = nil;
    gTVRoot = [UIView new]; gTVCursor = [UIView new]; gTVWindow = [Win new]; gSpotField = nil; gSpotFocusLock = nil; gPanelFocusLock = nil; gTVPanel = panel ? [UIView new] : nil; gTVPanel.alpha = 1;
    if (panel) objc_setAssociatedObject(gTVPanel, @selector(description), panel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([panel isEqualToString:@"spotlight"]) { gSpotField = [UITextField new]; gSpotFocusLock = [Lock new]; }
}
static void Drag(void) { gFileDrag = YES; gFDName = @"file"; gFDTile = [UIView new]; [gTVCursor addSubview:gFDTile]; gTVPanel.alpha = 0.35; gPress = (XPress){YES, YES, YES}; }

int main(void) {
    @autoreleasepool {
        gTVApps = [@{ @"notes": [MSBExt15TVApp new] } mutableCopy];
        Fresh(@"spotlight"); Lock *l = gSpotFocusLock; Type(@"a", 4);
        Check([gSpotField.text isEqualToString:@"a"] && gToApp == 0, @"Spotlight open on the display, the pointer there: a letter goes into its field, as before");
        XLeaveTV(0.5); Type(@"b", 5); Type(nil, 40);
        Check(l.gone && !gSpotField && !gTVPanel, @"the pointer back on the iPad: that Spotlight is closed, SpringBoard's keyboard focus given back");
        Check(gToApp == 2 && gOpened == 0, [NSString stringWithFormat:@"  ... what is typed then is the iPad's app's, Return opens nothing on the display (%d of 2 keys, %d opened)", gToApp, gOpened]);
        Fresh(@"downloads"); UIView *p = gTVPanel; XLeaveTV(0.5);
        Check(gTVPanel == p && gTVPanel.alpha == 1, @"another panel there (Downloads) stays open, as before");

        Fresh(@"downloads"); Drag(); UIView *tile = gFDTile; gUnder = @"notes"; gFDBundle = @"notes"; gFDProposal = 3; XLeaveTV(0.5);
        Check(!gFileDrag && !gFDTile && tile.superview == nil && gTVPanel.alpha == 1, @"a file dragged out of Downloads there as the pointer goes back: the drag ends, its picture goes, the panel is as it was");
        Check([gLog isEqual:@[@"notes 8"]], [NSString stringWithFormat:@"  ... the app under it is told that it left, never that it was dropped (%@)", [gLog componentsJoinedByString:@", "]]);
        Fresh(@"downloads"); Drag(); XLeaveTV(0.5); Check(!gFileDrag && !gLog.count, @"  ... and over nothing: nobody is told anything");
        Fresh(@"downloads"); Drag(); gUnder = @"notes"; gFDBundle = @"notes"; gFDProposal = 3; gPressCancelled = NO; XDragMove(CGPointZero, YES);
        Check([gLog isEqual:@[@"notes 7"]] && !gFileDrag, @"let go by hand over an app that takes it: dropped there, as before");
        Fresh(nil); gPress = (XPress){YES, YES, YES}; XLeaveTV(0.5); Check(gOtherDrags == 1, @"any other drag is cut short, as before");
        Fresh(nil); XLeaveTV(0.5); Check(gOtherDrags == 0 && !gOnTV, @"no press down: nothing is ended");
    }
    printf(gFail ? "test-tvleave: %d FAILED\n" : "test-tvleave: all pass\n", gFail);
    return gFail ? 1 : 0;
}
