// test-lockstill.m -- built by test-lockstill.sh with the functions of macsettings/MacLockScreen.x that ask for a still picture of the wallpaper and keep
// the answer, cut out as they are, and the keeping of common/MacLockBackdrop.h. The wallpaper, the screen and iPadOS's answer are this program's own.
// One Run() is one SpringBoard run; the kept file is a file of the test's.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "../common/MacLockBackdrop.h"
#undef MLS_POSTER_CAP_FILE
#define MLS_POSTER_CAP_FILE "poster-cap.plist"
#define MLS_CAP_NOTIFY "test.cap"
#define UIApplicationDidFinishLaunchingNotification @"test.launched"

@interface UIImage : NSObject { @public CGImageRef _cg; } @property (nonatomic, readonly) CGImageRef CGImage; + (UIImage *)imageWithContentsOfFile:(NSString *)p; @end
@implementation UIImage - (CGImageRef)CGImage { return _cg; } + (UIImage *)imageWithContentsOfFile:(NSString *)p { (void)p; return nil; } @end
@interface UIApplication : NSObject + (id)sharedApplication; @end
@implementation UIApplication + (id)sharedApplication { return @"app"; } @end
typedef NSObject UIView;

enum { kMLBackWallpaper = 0, kMLBackBlurred = 1, kMLBackDesktop = 2 };
static struct { BOOL enabled; int background; } gS;
static int gOS;
static BOOL gLit;                 // the screen is on
static UIImage *gStill;           // what iPadOS answers (nil: nothing)
static NSString *gPoster;
static int gAsked, gStateWritten, gPosted;
static double gClock;
static BOOL gNoStill, gStillRead, gBackdropMaking;
static int gStillFailures;
static double gBackdropMakingAt, gBackdropHashCheckedAt;
static NSMutableSet *gEmptyKeys;
static UIImage *gBackdropImage; static NSString *gBackdropKeyShown; static uint64_t gBackdropHashShown;
#define MLLog(...) do { } while (0)
#define CACurrentMediaTime() gClock
#define notify_post(n) (gPosted++)
#define dispatch_async(q, ...) (__VA_ARGS__)()
static NSString *MLOSBuildString(void) { return @"21F90"; }
static BOOL MLBacklightScreenIsOn(void) { return gLit; }
static id MLWallpaperController(void) { return @"wc"; }
static id MLIvar(id o, const char *n) { (void)o; (void)n; return gPoster; }
static NSString *MLPosterSource(id c) { return c; }
static id MLObjCall(id o, SEL s) { (void)o; (void)s; return nil; }
static int MLArgInt(void *m, unsigned i) { (void)m; (void)i; return 0; }
static NSString *MLDesktopPicturePath(void) { return nil; }
static void MLWriteState(void) { gStateWritten++; }
static UIView *MLCoverView(void) { return nil; }
static void MLLayoutCoverParts(UIView *cv) { (void)cv; }
static void MLBackdropStore(UIImage *img, NSString *key, BOOL landscape, CGSize still, uint64_t h) { (void)img; (void)key; (void)landscape; (void)still; (void)h; }
static UIImage *MLBlurred(UIImage *src, CGSize screen, BOOL contrast, BOOL *empty) { (void)screen; (void)contrast; *empty = MLStillImageEmpty(src.CGImage); return *empty ? nil : src; }
static void MLFetchLockStill17(id wc, void (^finish)(UIImage *img)) { (void)wc; gAsked++; finish(gStill); }
#include "real.inc"

static CGImageRef Picture(int grey) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(NULL, 64, 64, 8, 256, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    CGContextSetRGBFillColor(c, grey / 255.0, grey / 255.0, grey / 255.0, 1); CGContextFillRect(c, CGRectMake(0, 0, 64, 64));
    CGImageRef i = CGBitmapContextCreateImage(c); CGContextRelease(c);
    return i;
}
static UIImage *Good(void) { UIImage *i = [UIImage new]; i->_cg = Picture(140); return i; }
static UIImage *Black(void) { UIImage *i = [UIImage new]; i->_cg = Picture(0); return i; }
static int Kept(void) { BOOL known = NO, ok = MLPosterCapLoadAt(@MLS_POSTER_CAP_FILE, @"21F90", gPoster, &known); return known ? ok : -1; }   // (-1: nothing kept)
static void Run(void) {   // (a new SpringBoard: only the file is left)
    gNoStill = gStillRead = gBackdropMaking = gProbingPosterCap = NO; gStillFailures = 0; gEmptyKeys = nil; gBackdropImage = nil; gBackdropKeyShown = nil;
#ifndef LST_OLD
    gPosterCapAskedAgain = nil;
#endif
    gAsked = gStateWritten = gPosted = 0; gClock += 1000;
}
static void Appear(void) { gClock += 60; MLProbePosterCap17IfNeeded(); }                                          // (the Lock Screen comes: Settings' question)
static void Make(void) { gClock += 60; MLBackdropMake([NSString stringWithFormat:@"key %f", gClock], YES, CGSizeMake(100, 100), NO); }   // (... and Blurred's picture)
static int gFail;
#define CHECK(c, t) do { BOOL ok_ = (c); printf("%s  %s\n", ok_ ? "PASS" : "FAIL", t); if (!ok_) gFail++; } while (0)

int main(void) {
    @autoreleasepool {
        unlink(MLS_POSTER_CAP_FILE);
        gOS = 17; gS.enabled = YES; gS.background = kMLBackWallpaper; gPoster = @"poster A"; gLit = YES;
        printf("-- a \"no still picture\" that was kept (7b)\n");
        Run(); gStill = nil; Appear(); Appear(); Appear();
        CHECK(Kept() == 0 && gAsked == 1, "no picture with the screen on: kept, not asked again at every Lock Screen of this run");
        Run(); gStill = Good(); Appear();
        CHECK(Kept() == 1 && gAsked == 1 && gPosted == 1, "the next SpringBoard run asks once more: the picture is there now, and Settings hears it");
        Appear(); Appear(); Run(); Appear();
        CHECK(Kept() == 1 && gAsked == 0, "... a kept yes is not asked again, in no run");
        gPoster = @"poster B"; Run(); gStill = nil; Appear(); Run(); Appear(); Appear();
        CHECK(Kept() == 0 && gAsked == 1, "a wallpaper that really gives none: asked once in each run, no more");
        gPoster = @"poster C"; Appear();
        CHECK(gAsked == 2 && Kept() == 0, "another wallpaper in the same run: asked at once");

        printf("-- the screen off (7b)\n");
        gPoster = @"poster D"; Run(); gLit = NO; gStill = nil; Appear();
        CHECK(Kept() == -1, "no picture with the screen off: no answer, nothing kept");
        gLit = YES; gStill = Good(); Appear();
        CHECK(Kept() == 1, "... the next Lock Screen with the screen on asks again: yes");
        gPoster = @"poster E"; Run(); gLit = NO; Appear();
        CHECK(Kept() == 1, "a picture that comes with the screen off counts all the same");
        gPoster = @"poster F"; gS.background = kMLBackBlurred; Run(); gLit = NO; gStill = nil; Make();
        CHECK(Kept() == -1, "Blurred's own picture missing with the screen off: nothing kept");
        gStill = Black(); Make();
        CHECK(Kept() == -1, "... a black one with the screen off: nothing kept");
        gLit = YES; Make();
        CHECK(Kept() == 0, "... a black one with the screen on: kept as no");

        printf("-- three misses, then a picture (7c)\n");
        for (gOS = 16; gOS <= 18; gOS += 2) {
            char t[200];
            Run(); gStill = nil; Make(); Make();
            BOOL two = !gNoStill; Make();
            snprintf(t, sizeof t, "iPadOS %d: three misses in a row: Blurred is not offered (as before), two do nothing", gOS); CHECK(two && gNoStill && gStateWritten == 1, t);
            gStill = Good(); Make();
            snprintf(t, sizeof t, "iPadOS %d: the next picture: offered again at once, no respring", gOS); CHECK(!gNoStill && gStateWritten == 2 && gStillRead == (gOS >= 17), t);
            Make(); Make();
            snprintf(t, sizeof t, "iPadOS %d: nothing written while it stays so", gOS); CHECK(gStateWritten == 2, t);
            gStill = nil; Make(); Make();
            BOOL still = !gNoStill; Make();
            snprintf(t, sizeof t, "iPadOS %d: three new misses are needed to take it away again", gOS); CHECK(still && gNoStill, t);
        }
        unlink(MLS_POSTER_CAP_FILE);
    }
    return gFail ? 1 : 0;
}
