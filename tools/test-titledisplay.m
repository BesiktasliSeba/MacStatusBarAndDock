// test-titledisplay.m -- a double tap on the title bar of a window of ours on another display (652), for test-titledisplay.sh: the real DMTitleTapNative
// (statusbar/MSBDWindowChrome.x) with the shared rules (statusbar/TitleBarRule.h). The iPad has 1180 x 720 free, the display 1920 x 980.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../statusbar/WindowKeysRule.h"
#include "../statusbar/TitleBarRule.h"
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSString *S(CGRect r) { return [NSString stringWithFormat:@"%.0f,%.0f %.0fx%.0f", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
#define NSStringFromCGRect S
@interface NSValue (R) + (NSValue *)valueWithCGRect:(CGRect)r; - (CGRect)CGRectValue; @end
@implementation NSValue (R) + (NSValue *)valueWithCGRect:(CGRect)r { return [NSValue valueWithBytes:&r objCType:@encode(CGRect)]; } - (CGRect)CGRectValue { CGRect r; [self getValue:&r]; return r; } @end
@interface UIScreen : NSObject @property (nonatomic) CGRect bounds; + (UIScreen *)mainScreen; @end
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; if (!s) { s = [UIScreen new]; s.bounds = CGRectMake(0, 0, 1180, 820); } return s; } @end
@interface DMNativeWindow : NSObject @property (nonatomic) CGRect frame, restoreFrame; @property (nonatomic) CGSize minSize; @property (nonatomic, copy) NSString *title, *layoutName; @property (nonatomic, strong) NSValue *rec, *recAt, *tile; @property (nonatomic) BOOL tv; - (void)zoom; - (void)minimize; @end
@implementation DMNativeWindow - (void)zoom {} - (void)minimize {} @end
static int gTitleDoubleTap; static BOOL gDispDesk = YES; static int gScope;
#define DM_DISPDESK gDispDesk
static const CGRect kPad = {{0, 24}, {1180, 696}}, kTV = {{0, 24}, {1920, 956}};
static CGRect DMNativeDesktop(void) { return gScope > 0 ? kTV : kPad; }
static CGRect DMLayoutFrameInArea(NSString *n, CGRect a, CGSize s) { return a; }
static int MSBDDisplayWinScopeIn(DMNativeWindow *w) { if (!w.tv) return 0; gScope++; return 1; } static void MSBDDisplayWinScopeOut(int *i) { if (*i) gScope--; }
static BOOL MSBDDisplayWinPlace(DMNativeWindow *w, NSString *n) {   // (as MSBDNativeWindowDisplay.h: its own way back)
    if (!w.tv) return NO;
    if ([n isEqual:@"previous"]) { if (w.tile) w.frame = w.tile.CGRectValue; w.tile = nil; } else { w.tile = [NSValue valueWithCGRect:w.frame]; w.frame = kTV; } return YES;
}
static void DMNativeLayout(DMNativeWindow *w, NSString *n) { if (MSBDDisplayWinPlace(w, n)) return; w.rec = [NSValue valueWithCGRect:w.frame]; w.frame = kPad; w.recAt = [NSValue valueWithCGRect:w.frame]; }
static NSValue *DMTitleRecordHeldView(DMNativeWindow *w, CGRect now, NSString *who) { return w.rec && MSBDWinNear(now, w.recAt.CGRectValue) ? w.rec : nil; }
static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect f) { w.rec = nil; }
static void DMTitleRecordView(DMNativeWindow *w, CGRect now, CGRect to, CGRect fill, BOOL b) { w.rec = [NSValue valueWithCGRect:now]; w.recAt = [NSValue valueWithCGRect:to]; }
static void MSBAnimate(double a, double b, double c, int o, void (^x)(void), id d) { x(); }
enum { UIViewAnimationOptionCurveEaseOut = 0 };
static void DMLog(NSString *s) {}
#include "td-real.inc"
static DMNativeWindow *Win(BOOL tv) { DMNativeWindow *w = [DMNativeWindow new]; w.tv = tv; w.frame = CGRectMake(200, 100, 600, 400); w.minSize = CGSizeMake(300, 200); w.title = @"Finder"; return w; }
int main(void) { @autoreleasepool {
    CGRect was = CGRectMake(200, 100, 600, 400);
    gTitleDoubleTap = kMSBDTitleFill;
    DMNativeWindow *w = Win(NO); DMTitleTapNative(w, @"t"); Check(CGRectEqualToRect(w.frame, kPad), @"Fill on the iPad fills the iPad's desktop, as before"); DMTitleTapNative(w, @"t"); Check(CGRectEqualToRect(w.frame, was), @"  ... and a second double tap goes back, as before");
    w = Win(YES); DMTitleTapNative(w, @"t"); Check(CGRectEqualToRect(w.frame, kTV), [NSString stringWithFormat:@"Fill on the display fills the display's desktop (%@)", S(w.frame)]); DMTitleTapNative(w, @"t"); Check(CGRectEqualToRect(w.frame, was), [NSString stringWithFormat:@"  ... and a second double tap goes back (%@)", S(w.frame)]);
    gTitleDoubleTap = kMSBDTitleZoom;
    w = Win(NO); DMTitleTapNative(w, @"t"); Check(w.frame.size.height <= 696 && w.frame.size.height > 640, [NSString stringWithFormat:@"Zoom on the iPad: as large as it fits there, its shape kept, as before (%@)", S(w.frame)]);
    w = Win(YES); DMTitleTapNative(w, @"t"); Check(w.frame.size.height <= 956 && w.frame.size.height > 880, [NSString stringWithFormat:@"Zoom on the display: as large as it fits there (%@)", S(w.frame)]); DMTitleTapNative(w, @"t"); Check(CGRectEqualToRect(w.frame, was), [NSString stringWithFormat:@"  ... and back (%@)", S(w.frame)]);
    Check(gScope == 0, @"afterwards the iPad's desktop is meant again");
    printf(fails ? "test-titledisplay: %d FAILED\n" : "test-titledisplay: all rows pass\n", fails); return fails ? 1 : 0;
} }
