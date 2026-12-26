// test-halfbars.m -- Mac test of the bars of Split View's halves and of a Slide Over window (no window engine). iPadOS gives the time to the first
// half only; the second half's bar and a Slide Over window's have none. The functions as built, cut out by test-halfbars.sh into halfbars-gen.h,
// run with stand-ins for UIKit:
//  H  statusbar/MSBDBarLook.x "one clock while two status bars crossfade": the clock is never given to a bar that has no time. Until 1.9.2 it was,
//     and then no bar on the screen showed one: after the halves changed places, and over the app behind a Slide Over window.
//  T  DMTitlesKeepClear with the real DMDotsNotchFor: a bar without the time keeps no title over iPadOS's dots or status icons, and has them back
//     where there is room.
//  W  DMLayoutWithoutClock: the bar that was the first half has status icons after the halves changed places, and our Wi-Fi, VPN and SSH icons show
//     beside them. Until 1.9.4 they stayed hidden, as the first half's layout had left them, and iPadOS's own Wi-Fi item is left out of our bars.
//     In a narrow half none of them lies on the dots, and none that is tapped in the dots' touch area.
//  E  common/DotsNotch.h MSBDNotchDateEnd with common/BarEnds.h: the date gives way where the right end would lie over the dots.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <float.h>
#include "../common/BarEnds.h"
static int fails = 0;
static void Expect(BOOL ok, NSString *what) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- UIKit stand-ins (Core Animation's names given our own classes: the Mac's are loaded too) ----
#define CALayer HBLayer
#define CADisplayLink HBDisplayLink
@interface CALayer : NSObject @property (nonatomic) float opacity; - (CALayer *)presentationLayer; @end
@implementation CALayer - (CALayer *)presentationLayer { return nil; } @end
@interface HBSpace : NSObject @end
@implementation HBSpace @end
@interface UIScreen : NSObject + (UIScreen *)mainScreen; @property (nonatomic, strong) HBSpace *coordinateSpace; @end
@implementation UIScreen
- (instancetype)init { if ((self = [super init])) _coordinateSpace = [HBSpace new]; return self; }
+ (UIScreen *)mainScreen { static UIScreen *s; return s ?: (s = [UIScreen new]); }
@end
@class UIWindow;
@interface UIView : NSObject
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSArray<UIView *> *subviews;
@property (nonatomic, strong) CALayer *layer;
@property (nonatomic) BOOL hidden, rtl, needsLayout;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) CGRect bounds, frame;
@property (nonatomic) CGPoint at;   // (its top left corner on the screen)
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic) CGAffineTransform transform;
+ (void)animateWithDuration:(double)d delay:(double)w options:(NSUInteger)o animations:(void (^)(void))a completion:(void (^)(BOOL))c;
- (CGPoint)center;
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v;
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v;
- (void)bringSubviewToFront:(UIView *)v;
- (void)setNeedsLayout;
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(HBSpace *)s;
- (CGRect)convertRect:(CGRect)r fromCoordinateSpace:(HBSpace *)s;
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(HBSpace *)s;
@end
@interface UIWindow : UIView @property (nonatomic, strong) UIScreen *screen; @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _layer = [CALayer new]; self.alpha = 1.0; _transform = CGAffineTransformIdentity; } return self; }
+ (void)animateWithDuration:(double)d delay:(double)w options:(NSUInteger)o animations:(void (^)(void))a completion:(void (^)(BOOL))c { a(); }
- (CGPoint)center { return CGPointMake(CGRectGetMidX(_frame), CGRectGetMidY(_frame)); }
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v { return CGRectOffset(r, _frame.origin.x + _transform.tx, _frame.origin.y); }   // (a region's items, in its bar)
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v { return CGPointMake(p.x + _frame.origin.x + _transform.tx, p.y + _frame.origin.y); }
- (void)bringSubviewToFront:(UIView *)v {}
- (void)setAlpha:(CGFloat)a { _alpha = a; _layer.opacity = (float)a; }
- (void)setNeedsLayout { _needsLayout = YES; }
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(HBSpace *)s { return CGRectOffset(r, _at.x, _at.y); }
- (CGRect)convertRect:(CGRect)r fromCoordinateSpace:(HBSpace *)s { return CGRectOffset(r, -_at.x, -_at.y); }
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(HBSpace *)s { return CGPointMake(p.x - _at.x, p.y - _at.y); }
@end
@implementation UIWindow @end
#define UIViewAnimationOptionBeginFromCurrentState 0
@interface UIImage : NSObject @property (nonatomic) CGSize size; @end
@implementation UIImage @end
@interface UIImageView : UIView @property (nonatomic, strong) UIImage *image; @end
@implementation UIImageView @end
typedef UIView UIButton;
typedef NSObject UIColor;
@interface SBTopAffordanceDotsView : UIView @end
@implementation SBTopAffordanceDotsView @end
@interface CADisplayLink : NSObject
@property (nonatomic, strong) id target; @property (nonatomic) SEL sel;
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s;
- (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m;
- (void)invalidate;
@end
static CADisplayLink *gLink = nil;
@implementation CADisplayLink
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s { CADisplayLink *l = [CADisplayLink new]; l.target = t; l.sel = s; gLink = l; return l; }
- (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m {}
- (void)invalidate { if (gLink == self) gLink = nil; }
@end
static CFTimeInterval gNow = 100.0;
static CFTimeInterval CACurrentMediaTime(void) { return gNow; }

// ---- what the cut functions use ----
#define KEY(n) static const void *n = &n;
KEY(kDateProxyKey) KEY(kSpotIconKey) KEY(kSpotButtonKey) KEY(kClockSuppressedKey) KEY(kTimeKey)
KEY(kAppLabelKey) KEY(kAppButtonKey) KEY(kAppPillKey) KEY(kFileLabelKey) KEY(kFileButtonKey) KEY(kFilePillKey) KEY(kEditLabelKey) KEY(kEditButtonKey) KEY(kEditPillKey)
KEY(kViewLabelKey) KEY(kViewButtonKey) KEY(kViewPillKey) KEY(kGoLabelKey) KEY(kGoButtonKey) KEY(kGoPillKey) KEY(kWinLabelKey) KEY(kWinButtonKey) KEY(kWinPillKey)
KEY(kDispLabelKey) KEY(kDispButtonKey) KEY(kDispPillKey) KEY(kAudioLabelKey) KEY(kAudioButtonKey) KEY(kAudioPillKey)
KEY(kStripPrevIconKey) KEY(kStripPrevButtonKey) KEY(kStripNextIconKey) KEY(kStripNextButtonKey)
static char gAMLabelKeys[7], gAMButtonKeys[7], gAMPillKeys[7];
static NSHashTable *gCopies = nil, *gDotsViews = nil;
static UIView *gDotsAffordance = nil;
static BOOL gLocked = NO;
static const CGFloat kTitleGap = 16.0;
static void DMLog(NSString *s) {}
static BOOL DMTestFlag(const char *p) { return NO; }
// (which views are icons is common/BarStatusIcon.h's, tested in test-barstatusicon.sh; here every shown view of 1 pt or more is one)
static Protocol *MSBDBarItemProtocolIn(UIView *region) { (void)region; return nil; }
static NSUInteger MSBDBarIconCount(UIView *region, Protocol *item) { return region.subviews.count; }
static BOOL DMStatusIconShown(UIView *v, Protocol *item) { return !v.hidden && v.alpha >= 0.05 && v.bounds.size.width >= 1.0; }
static BOOL DMSMEngine(void) { return NO; }
static BOOL DMBarLockedNow(void) { return gLocked; }
static UIView *DMLeadingContainer(UIView *fg) { return objc_getAssociatedObject(fg, kTimeKey) ? fg : nil; }   // (a region with text in it: only where iPadOS gives the time)
static UIView *DMFirstStringView(UIView *c) { return objc_getAssociatedObject(c, kTimeKey); }
static CGRect DMBarRect(UIView *fg, BOOL rtl, CGRect r) { if (rtl) r.origin.x = fg.bounds.size.width - CGRectGetMaxX(r); return r; }
#define MSBD_MENU_BAR_SHARED static
KEY(kLogoKey) KEY(kBarLookLockedKey) KEY(kClockButtonKey) KEY(kSpotLockHidKey) KEY(kTrailShiftKey) KEY(kPill16KBIconKey) KEY(kPill16KBButtonKey) KEY(kPill16MicIconKey) KEY(kPill16MicButtonKey)
KEY(kWiFiIconKey) KEY(kWiFiButtonKey) KEY(kVPNIconKey) KEY(kVPNButtonKey) KEY(kSSHIconKey) KEY(kSSHButtonKey) KEY(kMuteIconKey) KEY(kMemMenuIconKey) KEY(kMemMenuButtonKey)
static BOOL gWiFiMenuOn = YES, gVPNActive = NO, gSSHActive = NO, gMuted = NO;
static void DMShowTimeProxy(UIView *fg, BOOL on) {}
static BOOL DMBarRTL(UIView *fg) { return fg.rtl; }
static CGFloat DMBarItemScale(UIView *fg) { return 1.0; }
static CGFloat DMBarCopyHeight(UIView *fg) { return fg.bounds.size.height; }
static void DMBattLockLayout(UIView *fg) {}
static void DMAirPodsLockLayout(UIView *fg) {}
static void DMLAHidePills(UIView *fg) {}
static void DMReadRingerState(void) {}
static UIImageView *DMMuteIcon(UIView *fg, CGFloat k) { return objc_getAssociatedObject(fg, kMuteIconKey); }
static BOOL DMMuteIconWanted(void) { return gMuted; }
static UIColor *DMBarItemColor(UIView *fg, UIView *time) { return nil; }
static void DMApplyBarItemColor(UIView *fg, UIColor *c, BOOL time) {}
static CGFloat DMBarLead(UIView *fg, BOOL rtl, CGRect r) { return DMBarRect(fg, rtl, r).origin.x; }
static CGRect DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { r = DMBarRect(fg, rtl, r); r.origin.y = round(r.origin.y); return r; }
static CGFloat DMBarShiftOf(BOOL rtl, CGAffineTransform t) { return rtl ? -t.tx : t.tx; }
static CGAffineTransform DMBarShift(BOOL rtl, CGFloat x) { return CGAffineTransformMakeTranslation(rtl ? -x : x, 0); }
#define MSBD_BAR_TOP(bar, y) round(y)
static void DMWiFiRefreshIcon(UIView *fg) {}
static CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {   // (MSBDSystemMenus.m's: 14 x 10 pt here)
    UIView *i = objc_getAssociatedObject(fg, kWiFiIconKey), *b = objc_getAssociatedObject(fg, kWiFiButtonKey);
    if (!gWiFiMenuOn || left == CGFLOAT_MAX) { i.hidden = b.hidden = YES; return left; }
    left -= 8.0 * k + 14; i.frame = DMBarSnapRect(fg, fg.rtl, CGRectMake(left, midY - 5, 14, 10)); b.frame = DMBarRect(fg, fg.rtl, CGRectMake(left - 6 * k, 0, 14 + 12 * k, 24));
    i.hidden = b.hidden = NO; return left;
}
#include "halfbars-gen.h"

// ---- H: the clock ----
static UIView *Bar(double w, BOOL time) {
    UIView *fg = [UIView new]; fg.bounds = CGRectMake(0, 0, w, 24);
    fg.window = [UIWindow new]; fg.window.screen = [UIScreen mainScreen];
    const void *keys[] = { kDateProxyKey, kSpotIconKey, kSpotButtonKey };
    for (int i = 0; i < 3; i++) objc_setAssociatedObject(fg, keys[i], [UIView new], OBJC_ASSOCIATION_RETAIN);
    if (time) { UIView *t = [UIView new]; t.bounds = CGRectMake(0, 0, 40, 18); objc_setAssociatedObject(fg, kTimeKey, t, OBJC_ASSOCIATION_RETAIN); }
    [gCopies addObject:fg];
    return fg;
}
static void GiveTime(UIView *fg, BOOL time) {   // (iPadOS adds the time to a bar or takes it away: a new label each time)
    UIView *t = nil;
    if (time) { t = [UIView new]; t.bounds = CGRectMake(0, 0, 40, 18); }
    objc_setAssociatedObject(fg, kTimeKey, t, OBJC_ASSOCIATION_RETAIN);
}
static void Turn(void) { gNow += 1.0 / 60; if (gLink) [(DMClockBalancer *)gLink.target frame:gLink]; }
static void Run(double s) { for (double e = gNow + s; gNow < e;) { DMStartClockBalanceIfNeeded(); for (int i = 0; i < 15; i++) Turn(); } }   // (the 0.25 s watcher, the frames between)
static BOOL Shows(UIView *fg) {   // (the date, the Search icon and the time: a bar without the time draws none, whatever its views' opacity)
    UIView *t = objc_getAssociatedObject(fg, kTimeKey);
    return t && t.alpha > 0.5 && ((UIView *)objc_getAssociatedObject(fg, kDateProxyKey)).alpha > 0.5 && ((UIView *)objc_getAssociatedObject(fg, kSpotIconKey)).alpha > 0.5;
}
static void Fresh(void) { DMClockBalanceRestore(); gCopies = [NSHashTable hashTableWithOptions:NSHashTableWeakMemory | NSPointerFunctionsObjectPointerPersonality]; }
static void ClockChecks(void) {
    int bad = 0, n = 0;
    for (int first = 0; first < 2; first++) for (int rest = 0; rest < 2; rest++) for (int round = 0; round < 8; round++) { @autoreleasepool {
        // the halves change places: both bars have the time for a moment, then only the one that is first now; first: which was, rest: at rest meanwhile
        Fresh();
        UIView *a = Bar(592, YES), *b = Bar(592, YES), *was = first ? b : a, *now = first ? a : b;
        now.alpha = 0.9; Run(0.1); now.alpha = 1.0; Run(rest ? 2.0 : 0.05);
        GiveTime(was, NO); Run(0.6);
        n++; if (!Shows(now)) bad++;
        GiveTime(was, YES); GiveTime(now, NO); Run(0.6);   // (and back)
        n++; if (!Shows(was)) bad++;
    } }
    Expect(!bad, [NSString stringWithFormat:@"H1 the halves of Split View change places: the bar with the time shows the clock and the Search icon within 0.6 s (%d of %d changes without)", bad, n]);
    bad = n = 0;
    for (int order = 0; order < 2; order++) for (int dim = 0; dim < 3; dim++) for (int round = 0; round < 4; round++) { @autoreleasepool {
        Fresh();
        UIView *x = Bar(order ? 375 : 1024, !order), *y = Bar(order ? 1024 : 375, order), *big = order ? y : x, *small = order ? x : y;
        if (dim) big.alpha = dim == 1 ? 0.9 : 0.4;   // (the app behind dimmed: the small window's bar is the more opaque one)
        Run(1.0);
        n++; if (!Shows(big) || Shows(small)) bad++;
    } }
    Expect(!bad, [NSString stringWithFormat:@"H2 a Slide Over window over an app: the app's bar keeps the clock (%d of %d without)", bad, n]);
    {   Fresh();
        UIView *l = Bar(592, YES), *r = Bar(592, NO), *s = Bar(375, NO); s.alpha = 1.0; l.alpha = 0.95; Run(1.0);
        Expect(Shows(l) && !Shows(r) && !Shows(s), @"H3 Split View with a Slide Over window: one clock, in the first half's bar"); }
    {   Fresh();
        UIView *a = Bar(1024, YES), *b = Bar(1024, YES); b.alpha = 0.3; Run(0.2);
        BOOL one = Shows(a) && !Shows(b); b.alpha = 1.0; a.alpha = 0.5; Run(0.2);
        Expect(one && Shows(b) && !Shows(a), @"H4 an app opening over another (both bars have the time): the more opaque one draws the clock, as before"); }
    {   Fresh();
        UIView *a = Bar(1024, NO), *b = Bar(375, NO); Run(1.0); GiveTime(a, YES); Run(0.6);
        Expect(Shows(a) && !Shows(b), @"H5 no bar has the time (the Lock Screen), then one gets it: that one draws the clock"); }
    {   Fresh();
        UIView *a = Bar(592, YES), *b = Bar(592, NO); (void)a; (void)b; Run(2.0);
        int frames = 0; for (int i = 0; i < 40; i++) { DMStartClockBalanceIfNeeded(); if (gLink) frames++; gNow += 0.25; }
        Expect(frames == 0, [NSString stringWithFormat:@"H6 two bars at rest: no display link runs (%d of 40 looks in 10 s started one)", frames]); }
    Fresh();
}

// ---- T: the titles of a bar without the time ----
static const char *kNames[] = { "Translate", "Edit", "View", "Go" };
static NSArray *Triples(void) { static NSArray *a; return a ?: (a = @[ @[[NSValue valueWithPointer:kAppLabelKey], [NSValue valueWithPointer:kAppButtonKey], [NSValue valueWithPointer:kAppPillKey]],
    @[[NSValue valueWithPointer:kEditLabelKey], [NSValue valueWithPointer:kEditButtonKey], [NSValue valueWithPointer:kEditPillKey]],
    @[[NSValue valueWithPointer:&gAMLabelKeys[0]], [NSValue valueWithPointer:&gAMButtonKeys[0]], [NSValue valueWithPointer:&gAMPillKeys[0]]],
    @[[NSValue valueWithPointer:kGoLabelKey], [NSValue valueWithPointer:kGoButtonKey], [NSValue valueWithPointer:kGoPillKey]] ]); }
static UIView *Part(UIView *fg, int title, int part) { return objc_getAssociatedObject(fg, [Triples()[title][part] pointerValue]); }
// An app's dots, `dots` from the leading end of a bar w wide at `at`.
static void Dots(double w, CGPoint at, double dots, BOOL rtl) {
    UIView *aff = [UIView new]; SBTopAffordanceDotsView *d = [SBTopAffordanceDotsView new];
    d.superview = aff; aff.subviews = @[d]; d.window = aff.window = [UIWindow new]; d.window.screen = [UIScreen mainScreen];
    d.bounds = CGRectMake(0, 0, 30, 6); d.at = CGPointMake(at.x + (rtl ? w - dots : dots) - 15, at.y + 11);
    if (!gDotsViews) gDotsViews = [NSHashTable hashTableWithOptions:NSHashTableStrongMemory | NSPointerFunctionsObjectPointerPersonality];
    [gDotsViews addObject:aff];
}
// A bar w wide at `at` with the four titles where a wide bar had them (starts; leading coordinates), its app's dots at `dots` from its leading end.
static UIView *TitleBar(double w, CGPoint at, const double *x, const double *tw, double dots, BOOL rtl) {
    UIView *fg = [UIView new]; fg.bounds = CGRectMake(0, 0, w, 24); fg.at = at;
    fg.window = [UIWindow new]; fg.window.screen = [UIScreen mainScreen];
    for (int i = 0; i < 4; i++) for (int p = 0; p < 3; p++) {
        UIView *v = [UIView new]; v.superview = fg; v.hidden = p == 2;
        v.frame = DMBarRect(fg, rtl, p ? CGRectMake(x[i] - 8, 0, tw[i] + 16, 24) : CGRectMake(x[i], 3, tw[i], 18));
        objc_setAssociatedObject(fg, [Triples()[i][p] pointerValue], v, OBJC_ASSOCIATION_RETAIN);
    }
    { UIView *w1 = [UIView new]; w1.superview = fg; w1.hidden = YES; w1.frame = CGRectMake(20, 3, 30, 18); objc_setAssociatedObject(fg, kWinLabelKey, w1, OBJC_ASSOCIATION_RETAIN); }   // (a title not in use)
    if (dots > 0) Dots(w, at, dots, rtl);
    return fg;
}
static NSString *Shown(UIView *fg) {
    NSMutableArray *a = [NSMutableArray array];
    for (int i = 0; i < 4; i++) {
        BOOL l = !Part(fg, i, 0).hidden, b = !Part(fg, i, 1).hidden;
        if (l != b) return @"a title and its button do not agree";
        if (!Part(fg, i, 2).hidden) return @"a highlight shows";
        if (l) [a addObject:@(kNames[i])];
    }
    if (!((UIView *)objc_getAssociatedObject(fg, kWinLabelKey)).hidden) return @"a title not in use shows";
    return [a componentsJoinedByString:@" "];
}
static void Clear(UIView *fg, BOOL rtl, double icons) { DMTitlesKeepClear(fg, rtl, icons, 1.0); }
static void T(NSString *what, UIView *fg, NSString *want) { NSString *s = Shown(fg); Expect([s isEqualToString:want], [NSString stringWithFormat:@"%@: \"%@\"%@", what, s, [s isEqualToString:want] ? @"" : [NSString stringWithFormat:@", expected \"%@\"", want]]); }
static void TitleChecks(void) {
    const double x[] = { 94, 173, 217, 266 }, tw[] = { 63, 26, 33, 18 };   // (Translate, Edit, View, Go as on the 11" in landscape)
    for (int rtl = 0; rtl < 2; rtl++) {
        NSString *r = rtl ? @", right to left" : @"";
        gDotsViews = nil;
        UIView *fg = TitleBar(504, CGPointMake(330, 0), x, tw, 252, rtl); Clear(fg, rtl, 440);
        T([@"T1 a half 504 pt wide, the dots at its middle" stringByAppendingString:r], fg, @"Translate Edit");
        Clear(fg, rtl, 440); T([@"T1 and at its next layout" stringByAppendingString:r], fg, @"Translate Edit");
        gDotsViews = nil;
        fg = TitleBar(375, CGPointMake(649, 0), x, tw, 187.5, rtl); Clear(fg, rtl, 290);
        T([@"T2 a narrow half (375 pt)" stringByAppendingString:r], fg, @"");
        gDotsViews = nil;
        fg = TitleBar(678, CGPointMake(688, 0), x, tw, 339, rtl); Clear(fg, rtl, 600);
        T([@"T3 a half with room for all" stringByAppendingString:r], fg, @"Translate Edit View Go");
        Clear(fg, rtl, 290); T([@"T4 the status icons reach Go" stringByAppendingString:r], fg, @"Translate Edit View");
        Clear(fg, rtl, 600); T([@"T5 the icons gone again: Go is back" stringByAppendingString:r], fg, @"Translate Edit View Go");
        gDotsViews = nil;
        fg = TitleBar(375, CGPointMake(480, 30), x, tw, 187.5, rtl); Clear(fg, rtl, CGFLOAT_MAX);
        T([@"T6 a Slide Over window's bar, 30 pt down the screen, no status icons" stringByAppendingString:r], fg, @"");
        UIView *big = TitleBar(1194, CGPointZero, x, tw, 597, rtl); Clear(big, rtl, 800);
        T([@"T7 the bar of the app behind it: the small window's dots are not in it" stringByAppendingString:r], big, @"Translate Edit View Go");
    }
    gDotsViews = nil;
    UIView *fg = TitleBar(504, CGPointMake(330, 0), x, tw, 0, NO); Clear(fg, NO, 440);
    T(@"T8 no dots in the bar (a window engine): the titles as they are", fg, @"Translate Edit View Go");
    Clear(fg, NO, 250); gLocked = YES; for (int i = 0; i < 4; i++) Part(fg, i, 0).hidden = Part(fg, i, 1).hidden = YES;
    Clear(fg, NO, 440); T(@"T9 locked: nothing comes back", fg, @"");
    gLocked = NO; Clear(fg, NO, 440); T(@"T9 unlocked, still without the time: not one title alone", fg, @"");
    gDotsViews = nil;
}

// ---- W: our icons beside the status icons of a bar without the time ----
static UIImageView *Icon(UIView *fg, const void *ik, const void *bk, double w, double h, CGRect at, BOOL shown) {
    UIImageView *i = [UIImageView new]; i.image = [UIImage new]; i.image.size = CGSizeMake(w, h); i.frame = at; i.hidden = !shown;
    objc_setAssociatedObject(fg, ik, i, OBJC_ASSOCIATION_RETAIN);
    if (bk) { UIView *b = [UIView new]; b.frame = CGRectInset(at, -6, 0); b.hidden = !shown; objc_setAssociatedObject(fg, bk, b, OBJC_ASSOCIATION_RETAIN); }
    return i;
}
static const void *const kOwn[4][2] = { { &kWiFiIconKey, &kWiFiButtonKey }, { &kVPNIconKey, &kVPNButtonKey }, { &kMuteIconKey, NULL }, { &kSSHIconKey, &kSSHButtonKey } };
static UIView *Own(UIView *fg, int i, int part) { return kOwn[i][part] ? objc_getAssociatedObject(fg, *(const void *const *)kOwn[i][part]) : nil; }
// A half w wide with status icons from `icons` on (leading; < 0: a region whose items do not show) and no time; ours as they were left (shown or hidden).
static UIView *IconBar(double w, double icons, BOOL rtl, BOOL shown) {
    UIView *fg = [UIView new]; fg.bounds = CGRectMake(0, 0, w, 24); fg.rtl = rtl; fg.window = [UIWindow new]; fg.window.screen = [UIScreen mainScreen];
    UIView *region = [UIView new], *batt = [UIView new], *air = [UIView new]; double lead = icons < 0 ? 400 : icons, rw = w - 10 - lead;
    region.frame = DMBarRect(fg, rtl, CGRectMake(lead, 0, rw, 24)); region.bounds = CGRectMake(0, 0, rw, 24);
    batt.frame = CGRectMake(rtl ? 0 : rw - 25, 6, 25, 12); air.frame = CGRectMake(rtl ? rw - 16 : 0, 5, 16, 14); batt.bounds = CGRectMake(0, 0, 25, 12); air.bounds = CGRectMake(0, 0, 16, 14);
    batt.hidden = air.hidden = icons < 0; region.subviews = @[batt, air]; fg.subviews = @[region];
    CGRect old = shown ? DMBarRect(fg, rtl, CGRectMake(120, 7, 14, 10)) : CGRectZero;
    Icon(fg, kWiFiIconKey, kWiFiButtonKey, 14, 10, old, shown); Icon(fg, kVPNIconKey, kVPNButtonKey, 22, 12, old, shown && gVPNActive);
    Icon(fg, kSSHIconKey, kSSHButtonKey, 17, 14, old, shown && gSSHActive); Icon(fg, kMuteIconKey, NULL, 12, 12, old, NO);
    objc_setAssociatedObject(fg, kLogoKey, @YES, OBJC_ASSOCIATION_RETAIN);
    return fg;
}
static NSString *IconsNow(UIView *fg) {   // ("wifi vpn mute ssh" as far as they show, from the status icons on; a place that lies on another or a button away from its icon is said)
    NSMutableArray *a = [NSMutableArray array]; const char *n[] = { "wifi", "vpn", "mute", "ssh" }; double end = fg.bounds.size.width;
    for (UIView *s in fg.subviews[0].subviews) if (!s.hidden) end = MIN(end, DMBarLead(fg, fg.rtl, [fg.subviews[0] convertRect:s.frame toView:fg]));
    for (int i = 0; i < 4; i++) {
        UIView *v = Own(fg, i, 0), *b = Own(fg, i, 1);
        if (b && v.hidden != b.hidden) return @"an icon and its button do not agree";
        if (v.hidden) continue;
        CGRect r = DMBarRect(fg, fg.rtl, v.frame), br = DMBarRect(fg, fg.rtl, b.frame);
        if (r.size.width < 1 || CGRectGetMaxX(r) > end - 7.5 || CGRectGetMaxX(r) < end - 40 || fabs(CGRectGetMidY(r) - 12) > 1) return [NSString stringWithFormat:@"%s at %.0f, the next begins at %.0f", n[i], r.origin.x, end];
        if (b && (fabs(CGRectGetMidX(br) - CGRectGetMidX(r)) > 0.5 || br.size.width < r.size.width + 11)) return @"a button beside its icon";
        end = r.origin.x; [a addObject:@(n[i])];
    }
    return [a componentsJoinedByString:@" "];
}
static void I(NSString *what, UIView *fg, NSString *want) { NSString *s = IconsNow(fg); Expect([s isEqualToString:want], [NSString stringWithFormat:@"%@: \"%@\"%@", what, s, [s isEqualToString:want] ? @"" : [NSString stringWithFormat:@", expected \"%@\"", want]]); }
static void IconChecks(void) {
    for (int rtl = 0; rtl < 2; rtl++) {
        NSString *r = rtl ? @", right to left" : @"";
        gSSHActive = YES; gVPNActive = NO;
        UIView *fg = IconBar(592, 520, rtl, NO); DMLayoutWithoutClock(fg);
        I([@"W1 the halves changed places, this bar has the status icons now: ours show" stringByAppendingString:r], fg, @"wifi ssh");
        DMLayoutWithoutClock(fg); I([@"W1 and at its next layout" stringByAppendingString:r], fg, @"wifi ssh");
        gVPNActive = YES; DMLayoutWithoutClock(fg); I([@"W2 a VPN connects while the bar stands so" stringByAppendingString:r], fg, @"wifi vpn ssh");
        gSSHActive = NO; DMLayoutWithoutClock(fg); I([@"W2 the SSH session ends" stringByAppendingString:r], fg, @"wifi vpn");
        gWiFiMenuOn = NO; DMLayoutWithoutClock(fg); I([@"W3 the Wi-Fi Menu is switched off" stringByAppendingString:r], fg, @"vpn");
        gWiFiMenuOn = YES; gSSHActive = YES;
        fg = IconBar(592, -1, rtl, YES); DMLayoutWithoutClock(fg);
        I([@"W4 a bar whose status icons do not show: ours have no place" stringByAppendingString:r], fg, @"");
        gVPNActive = NO; gMuted = YES;
        fg = IconBar(320, 228, rtl, NO); DMLayoutWithoutClock(fg); UIView *region = fg.subviews[0]; fg.subviews = @[];
        BOOL had = !Own(fg, 0, 0).hidden && !Own(fg, 2, 0).hidden && !Own(fg, 3, 0).hidden, laid = DMLayoutWithoutClock(fg); fg.subviews = @[region];
        Expect(had && !laid, @"W10 the half becomes a Slide Over window, a bar without that region"); I([@"W10 none of our icons on their own there" stringByAppendingString:r], fg, @"");
        fg = IconBar(1024, 900, rtl, YES); fg.subviews = @[]; gLocked = YES; DMLayoutWithoutClock(fg);
        Expect(!Own(fg, 0, 0).hidden && !Own(fg, 3, 0).hidden, [@"W10 locked, no region at this moment: left alone, as before" stringByAppendingString:r]); gLocked = NO; gMuted = NO;
        gLocked = YES;
        fg = IconBar(1024, 900, rtl, NO); DMLayoutWithoutClock(fg); I([@"W5 locked: an icon that was away stays away, as before" stringByAppendingString:r], fg, @"");
        fg = IconBar(1024, 900, rtl, YES); DMLayoutWithoutClock(fg); I([@"W5 locked: those that show close up, as before" stringByAppendingString:r], fg, @"wifi ssh");
        gLocked = NO;
        gMuted = YES; gDotsViews = nil; Dots(320, CGPointZero, 160, rtl);   // (the narrow half of a 768 pt iPad, the dots' touch area to 196)
        fg = IconBar(320, 228, rtl, NO); DMLayoutWithoutClock(fg);
        I([@"W8 a narrow half: the SSH icon would lie on the dots" stringByAppendingString:r], fg, @"wifi mute");
        gVPNActive = YES; DMLayoutWithoutClock(fg); I([@"W8 with a VPN: its icon would reach into the dots' touch area, the mute icon has room" stringByAppendingString:r], fg, @"wifi mute");
        gVPNActive = NO; fg = IconBar(320, 206, rtl, NO); DMLayoutWithoutClock(fg);
        I([@"W9 one status icon more: no Wi-Fi in the touch area" stringByAppendingString:r], fg, @"mute");
        fg = IconBar(320, 190, rtl, NO); DMLayoutWithoutClock(fg);
        I([@"W9 two more: nothing of ours on the dots" stringByAppendingString:r], fg, @"");
        gDotsViews = nil; fg = IconBar(320, 228, rtl, NO); DMLayoutWithoutClock(fg);
        I([@"W8 no dots in the bar: every icon" stringByAppendingString:r], fg, @"wifi mute ssh"); gMuted = NO;
        fg = IconBar(1024, 900, rtl, NO); objc_setAssociatedObject(fg, kBarLookLockedKey, @YES, OBJC_ASSOCIATION_RETAIN); DMLayoutWithoutClock(fg);
        I([@"W6 just unlocked, the locked look until the clock is back: as before" stringByAppendingString:r], fg, @"");
        fg = IconBar(592, 520, rtl, NO); objc_setAssociatedObject(fg, kLogoKey, nil, OBJC_ASSOCIATION_RETAIN); DMLayoutWithoutClock(fg);
        I([@"W7 a bar that is not ours has iPadOS's own Wi-Fi item: no second one" stringByAppendingString:r], fg, @"");
    }
    gSSHActive = NO;
}

// ---- E: the date and the dots in a narrow half that has the clock ----
static BOOL DateAfter(double w, double timeW, double dateW, double dots, BOOL shown) {   // (as -dm_layoutLogoBody asks; the right end: Search, Control Center, date, time)
    MSBDNotch z = { 0 }; if (dots > 0) MSBDNotchAdd(&z, dots, 15, kTitleGap);
    double without = w - 18 - timeW - 56, with = without - dateW - 10, titles = 81;
    return MSBDBarDateShows(1, shown, MAX(titles, MSBDNotchDateEnd(&z, without, kTitleGap)), with, kTitleGap);
}
static void DateChecks(void) {
    BOOL ok = YES;
    for (int shown = 0; shown < 2; shown++) ok = ok && !DateAfter(375, 36, 73, 187.5, shown) && !DateAfter(320, 36, 73, 160, shown) && !DateAfter(375, 62, 82, 187.5, shown);
    Expect(ok, @"E1 a narrow half (320, 375 pt; with seconds too): the date gives way to the dots, from either state");
    ok = YES;
    for (int shown = 0; shown < 2; shown++) for (double w = 530; w < 1400; w += 1) ok = ok && DateAfter(w, 62, 82, w / 2, shown) && (w < 560 || DateAfter(w - 60, 36, 73, w / 2 - 30, shown));
    Expect(ok, @"E2 every bar from 530 pt on (without seconds from 500): the date stays");
    ok = YES;
    for (int shown = 0; shown < 2; shown++) ok = ok && DateAfter(375, 36, 73, 0, shown) && DateAfter(1194, 62, 82, 1100, shown);
    Expect(ok, @"E3 no dots, or dots the right end covers with or without the date: the date stays");
    int turns = 0;
    for (double w = 300; w < 700; w += 0.25) { BOOL s = YES; for (int i = 0; i < 6; i++) { BOOL n = DateAfter(w, 62, 82, w / 2, s); if (i > 1 && n != s) turns++; s = n; } }
    Expect(turns == 0, [NSString stringWithFormat:@"E4 no width where the date comes and goes at every layout (%d)", turns]);
}

int main(void) { @autoreleasepool {
    ClockChecks(); TitleChecks(); IconChecks(); DateChecks();
    printf(fails ? "%d check(s) failed\n" : "all checks pass\n", fails);
    return fails > 97 ? 97 : fails;
} }
