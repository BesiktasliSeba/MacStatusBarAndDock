// test-mswsides.m -- the pictures beside a Mac Switcher desktop with Stage Manager, and where a lifted side swipe goes (KT, iPadOS 18.5, 25 Dec 2026).
// The real functions are cut out of statusbar/MSBDMacSwitcher.m by test-mswsides.sh (msw-real.inc); what they ask of the rest is played here.
//  A. three desktops, the middle one with a window, an empty one on each side: both empty ones are drawn from the one kept picture of the Home
//     Screen. Each side has a picture of its own, and a flick either way goes there. Before: one view for both, the right side stood without one and
//     every followed swipe to the desktop on the right went back.
//  B. a picture taken while the iPad stood the other way is not used: not a desktop's own, not the Home Screen's; a window then stands where the
//     model has it for the shape of now, with its app's icon.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#define MSBD_INTERNAL static
#define DM_FEATURE_MARK(n) do { } while (0)
static int gFails = 0, gN = 0;
static void Check(BOOL ok, NSString *what) { gN++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void DMLog(NSString *s) { }
static BOOL DMTestFlag(const char *f) { return NO; }
static void DMMSWMark(NSString *s) { }

// ---- the state the real code keeps
@interface KModel : NSObject { @public UIView *homeShot; } @end
@implementation KModel @end
static KModel *gModel;
static KModel *DMMSWM(void) { return gModel; }
#define gMSWSMHomeShot (DMMSWM()->homeShot)
static const void *kMSWSharedKey = &kMSWSharedKey, *kMSWDrawnKey = &kMSWDrawnKey, *kMSWSlotKey = &kMSWSlotKey;
static NSMutableArray<NSNumber *> *gMSWDesks; static NSUInteger gMSWCur;
static NSMutableDictionary<NSString *, NSNumber *> *gMSWWinDesk; static NSMutableDictionary<NSString *, NSString *> *gMSWWinFrame, *gMSWLeftSize;
static NSMutableDictionary<NSString *, UIView *> *gMSWWinShots; static NSMutableDictionary<NSNumber *, UIView *> *gMSWShots; static NSMutableDictionary<NSNumber *, NSArray *> *gMSWShotSet;
static NSMutableDictionary<NSNumber *, NSNumber *> *gMSWSlPlaces; static NSMutableDictionary<NSNumber *, UIView *> *gMSWSlMore;
static UIView *gMSWSlRoot, *gMSWSlStrip, *gMSWSlOld, *gMSWSlSide[2], *gMSWSlFadeTop, *gMSWTrackPic;
static CGFloat gMSWSlW = 0, gMSWTrackZero = 0; static NSUInteger gMSWSlGen = 0; static CGPoint gMSWTrackStart;
static int gMSWTrack = 0; static CFTimeInterval gMSWTrackSince = 0; static double gMSWTrackArmMs = 0;
static id gMSWWallContents;
static UIWindow *gWin; static CGRect gScreen;   // (the screen as the iPad stands now)
static BOOL DMSMEngine(void) { return YES; }
@interface KScreen : NSObject @property (nonatomic) CGRect bounds; @end
@implementation KScreen @end
static KScreen *DMMSWScreen(void) { KScreen *s = [KScreen new]; s.bounds = gScreen; return s; }
static void DMMSWDropProtectedPictures(void) { }
static void DMMSWWallLazy(void) { }
static void DMMSWWallView(UIView *in, BOOL fill) { UIView *w = [[UIView alloc] initWithFrame:in.bounds]; w.tag = 77; [in addSubview:w]; }
static NSString *DMMSWDeskName(NSUInteger i) { return [NSString stringWithFormat:@"Desktop %lu", (unsigned long)i + 1]; }
static UIWindow *DMMSWLayer(void) { return gWin; }
static BOOL DMMSWLayerUp(BOOL interactive) { return YES; }
static void DMMSWTurnIn(UIWindow *w, UIView *root) { root.frame = gScreen; }
static void DMMSWSlDrop(void) { [gMSWSlRoot removeFromSuperview]; gMSWSlRoot = nil; gMSWSlStrip = nil; gMSWSlOld = nil; gMSWSlSide[0] = gMSWSlSide[1] = nil; gMSWSlPlaces = nil; gMSWSlMore = nil; }
static void DMMSWSlShared(UIView *pic) { }
static void DMMSWRecTrack(UIView *v) { }
static void DMMSWSlSetPlace(NSInteger k, NSUInteger place) { if (!gMSWSlPlaces) gMSWSlPlaces = [NSMutableDictionary dictionary]; gMSWSlPlaces[@(k)] = @(place); }
static UIImage *DMAppIcon(NSString *b) { return nil; }
static NSString *DMSMKeyBundle(NSString *k) { return [k componentsSeparatedByString:@"|"].firstObject; }
// (the other engines' parts of the shared picture: never asked for here)
static NSArray *DMAerialStagesAll(void) { return @[]; }
static NSString *DMStageBundle(UIView *v) { return nil; }
static BOOL DMStageMinimized(UIView *v) { return NO; }
static BOOL DMMSWPicTrueOn(UIView *p, NSInteger did) { return YES; }
static UIView *DMMSWIconCard(NSString *b, CGRect f) { return nil; }
// ---- Stage Manager's model: a desktop's windows (@[stage, item, attributes, key]); the attributes hold the window's frame in each shape
static NSMutableDictionary<NSNumber *, NSArray *> *gWins;
static NSArray<NSArray *> *DMMSWSMDeskWindows(NSInteger did) { return gWins[@(did)] ?: @[]; }
static NSArray *DMMSWWindowSet(NSInteger did) { NSMutableArray *a = [NSMutableArray array]; for (NSArray *w in DMMSWSMDeskWindows(did)) [a addObject:w[3]]; return [a sortedArrayUsingSelector:@selector(compare:)]; }
static BOOL DMSMAttrsFullScreen(id a) { return [a[@"full"] boolValue]; }
static CGRect DMSMWindowFrameOfAttrs(id a, CGSize scr) { NSString *f = a[scr.width > scr.height ? @"land" : @"port"]; return f ? CGRectFromString(f) : CGRectNull; }

#include "msw-real.inc"

static const CGRect kLand = {{0, 0}, {1366, 1024}}, kPort = {{0, 0}, {1024, 1366}};
static UIView *Pic(CGRect b) {   // (a kept picture: a view of the screen's size showing an image)
    UIView *v = [[UIView alloc] initWithFrame:b];
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 8), YES, 1); [[UIColor greenColor] setFill]; UIRectFill(CGRectMake(0, 0, 8, 8));
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    v.layer.contents = (__bridge id)i.CGImage;
    return v;
}
static NSString *const W1 = @"com.apple.tips|sceneID:com.apple.tips-default";
static void Reset(CGRect screen) {
    DMMSWSlDrop();
    gScreen = screen; gModel = [KModel new];
    gMSWDesks = [@[@1, @2, @3] mutableCopy]; gMSWCur = 1; gMSWTrack = 1; gMSWTrackStart = CGPointZero;
    gMSWWinDesk = [NSMutableDictionary dictionary]; gMSWWinFrame = [NSMutableDictionary dictionary]; gMSWWinShots = [NSMutableDictionary dictionary];
    gMSWShots = [NSMutableDictionary dictionary]; gMSWShotSet = [NSMutableDictionary dictionary]; gMSWLeftSize = [NSMutableDictionary dictionary];
    gWins = [@{@2: @[@[@"stage", @"item", @{@"land": @"{{100, 60}, {900, 700}}", @"port": @"{{40, 60}, {800, 900}}"}, W1]]} mutableCopy];
    gMSWTrackPic = Pic(screen);
}
static BOOL Engage(void) { return DMMSWTrackEngage(-30); }
static BOOL Shows(UIView *v, UIView *pic) { return v && pic.layer.contents && v.layer.contents == pic.layer.contents; }
static UIView *Window(UIView *desk) { for (UIView *v in desk.subviews) if (v.tag == 0x4D53) return v; return nil; }

int main(void) {
    @autoreleasepool {
        gWin = [[UIWindow alloc] initWithFrame:kLand];
        // ---- A
        Reset(kLand); gModel->homeShot = Pic(kLand);
        BOOL up = Engage();
        Check(up && gMSWSlSide[0] && gMSWSlSide[1] && gMSWSlSide[0] != gMSWSlSide[1], @"A: a desktop between two empty ones: the slide has a picture on each side, two views");
        Check(Shows(gMSWSlSide[0], gModel->homeShot) && Shows(gMSWSlSide[1], gModel->homeShot), @"A: both show the kept picture of the Home Screen");
        Check([gMSWSlSide[1] isDescendantOfView:gMSWSlStrip] && fabs([gMSWSlSide[1].superview frame].origin.x - 1366) < 1, @"A: the right one waits a screen to the right on the strip");
        Check(DMMSWTrackDecide(-60, -1500) == 1, @"A: a flick to the left goes to the desktop on the right");
        Check(DMMSWTrackDecide(60, 1500) == -1, @"A: a flick to the right goes to the desktop on the left");
        Check(DMMSWTrackDecide(-700, 0) == 1 && DMMSWTrackDecide(-300, 0) == 0, @"A: past half a screen it goes on, before that it goes back");
        Reset(kLand); UIView *x = Pic(kLand); gModel->homeShot = x; gMSWShots[@1] = x; gMSWShotSet[@1] = @[];   // (the left one was left last: its own picture IS the Home Screen's)
        up = Engage();
        Check(up && gMSWSlSide[0] == x && gMSWSlSide[1] && gMSWSlSide[1] != x && DMMSWTrackDecide(-60, -1500) == 1, @"A: the left one's own picture is the Home Screen's: the right one still has one, the flick goes there");
        Reset(kLand); x = Pic(kLand); gModel->homeShot = x; gMSWShots[@3] = x; gMSWShotSet[@3] = @[];
        up = Engage();
        Check(up && gMSWSlSide[0] && gMSWSlSide[1] == x && DMMSWTrackDecide(60, 1500) == -1 && DMMSWTrackDecide(-60, -1500) == 1, @"A: the same the other way round");
        Reset(kLand);   // (no picture of the Home Screen kept: the shared picture, one for each side)
        up = Engage();
        Check(up && gMSWSlSide[0] && gMSWSlSide[1] && gMSWSlSide[0] != gMSWSlSide[1] && [objc_getAssociatedObject(gMSWSlSide[1], kMSWSharedKey) boolValue] && DMMSWTrackDecide(-60, -1500) == 1,
              @"A: no picture of the Home Screen kept: both sides drawn with it live, the flick goes there");
        gMSWSlSide[1] = nil;
        Check(DMMSWTrackDecide(-60, -1500) == 1, @"A: a desktop that is there without a picture is gone to all the same");
        Check(DMMSWTrackOffset(-900) == -900 && DMMSWTrackDecide(DMMSWTrackOffset(-900), 0) == 1, @"A: ... and the slide follows the fingers to it 1:1, past half a screen too (632, F5)");
        Reset(kLand); x = Pic(kLand); gModel->homeShot = Pic(kLand); gMSWShots[@1] = x; gMSWShots[@3] = x; gMSWShotSet[@1] = gMSWShotSet[@3] = @[];   // (one view for both sides, whatever the reason)
        up = Engage();
        Check(up && gMSWSlSide[0] == x && gMSWSlSide[1] && gMSWSlSide[1] != x && [gMSWSlSide[1] isDescendantOfView:gMSWSlStrip], @"A: one kept view for both sides: the side left without one gets a picture of its own at once");
        Reset(kLand); gMSWCur = 2; Engage();
        Check(!gMSWSlSide[1] && DMMSWTrackDecide(-60, -1500) == 0 && DMMSWTrackDecide(60, 1500) == -1, @"A (counter): the last desktop: nothing on the right, the slide goes back; the left one is there");
        Check(fabs(DMMSWTrackOffset(-900)) < 0.25 * 1366 && DMMSWTrackOffset(900) == 900, @"A (counter): the last desktop: resistance towards the right, none towards the left");
        Reset(kLand); gMSWCur = 0; Engage();
        Check(!gMSWSlSide[0] && DMMSWTrackDecide(60, 1500) == 0 && DMMSWTrackDecide(-60, -1500) == 1, @"A (counter): the first desktop: nothing on the left");

        // ---- B
        Reset(kLand); gModel->homeShot = Pic(kPort);
        UIView *p = DMMSWDeskPicture(2, kLand);
        Check(p && !Shows(p, gModel->homeShot) && CGSizeEqualToSize(p.bounds.size, kLand.size) && [objc_getAssociatedObject(p, kMSWSharedKey) boolValue],
              @"B: an empty desktop, the Home Screen's picture taken in portrait, the iPad in landscape: not that picture, drawn in landscape with the Home Screen live");
        gScreen = kPort; p = DMMSWDeskPicture(2, kPort);
        Check(Shows(p, gModel->homeShot), @"B (counter): the iPad back in portrait: that picture again");
        Reset(kLand); UIView *shot = Pic(kPort); gMSWShots[@2] = shot; gMSWShotSet[@2] = DMMSWWindowSet(2); gMSWCur = 0;
        gMSWWinShots[W1] = Pic(CGRectMake(0, 0, 800, 900)); gScreen = kPort; gMSWWinFrame[W1] = @"{{40, 60}, {800, 900}}"; DMMSWSMNoteWinScreen(W1); gScreen = kLand;
        p = DMMSWDeskPicture(1, kLand);
        UIView *win = Window(p);
        Check(p && p != shot && CGSizeEqualToSize(p.bounds.size, kLand.size), @"B: a desktop with a window left in portrait, the iPad in landscape: not its portrait picture");
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(100, 60, 900, 700)), @"B: its window stands where Stage Manager has it in landscape");
        Check(win && win != gMSWWinShots[W1], @"B: not the window's portrait picture stretched: its app's icon card");
        Check(gMSWShots[@2] == shot, @"B: the portrait picture is kept for when the iPad stands that way again");
        gScreen = kPort;
        Check(DMMSWDeskPicture(1, kPort) == shot, @"B (counter): back in portrait: the picture as it was left");
        gMSWShots[@2] = nil; p = DMMSWDeskPicture(1, kPort); win = Window(p);
        Check(win == gMSWWinShots[W1] && CGRectEqualToRect(win.frame, CGRectMake(40, 60, 800, 900)), @"B (counter): drawn in the shape it was left in: the window's own picture where it was");
        gWins[@2] = @[@[@"stage", @"item", @{@"full": @YES}, W1]]; gScreen = kLand; p = DMMSWDeskPicture(1, kLand); win = Window(p);
        Check(win && CGRectEqualToRect(win.frame, kLand), @"B: a full-screen window: the whole screen in the new shape");
        Reset(kLand); gMSWWinFrame[W1] = @"{{100, 60}, {900, 700}}"; win = Window(DMMSWDeskPicture(1, kLand));
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(100, 60, 900, 700)), @"B: a place read from the file after a restart, on the screen: that place");
        gMSWWinFrame[W1] = @"{{40, 460}, {800, 900}}"; win = Window(DMMSWDeskPicture(1, kLand));
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(100, 60, 900, 700)), @"B: one from the file that is not on the screen in this shape: Stage Manager's");
        gWins[@2] = @[@[@"stage", @"item", @{}, W1]]; win = Window(DMMSWDeskPicture(1, kLand));
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(40, 460, 800, 900)), @"B: the model has no size for it: the place as noted, never none");
        [gMSWWinFrame removeAllObjects]; DMMSWSMNoteWinScreen(nil);
        Check(gMSWSMWinScreen.count == 0, @"B: the shapes noted go with the places");
        Reset(kLand); gMSWWinShots[W1] = nil; win = Window(DMMSWDeskPicture(1, kLand));
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(100, 60, 900, 700)), @"B: a window with no place noted (opened since its desktop came): where Stage Manager has it (632, F4)");
        gWins[@2] = @[@[@"stage", @"item", @{@"full": @YES}, W1]]; win = Window(DMMSWDeskPicture(1, kLand));
        Check(win && CGRectEqualToRect(win.frame, kLand), @"B: ... a full-screen one: the whole screen");
        gWins[@2] = @[@[@"stage", @"item", @{}, W1]]; p = DMMSWDeskPicture(1, kLand);
        Check(p && !Window(p), @"B: ... no place noted and none in the model: no card, the desktop is drawn all the same");
        __weak UIView *src = nil; UIView *copy = nil;
        @autoreleasepool { Reset(kLand); gModel->homeShot = Pic(kLand); src = gModel->homeShot; copy = DMMSWSMHomeBackdrop(kLand); gModel->homeShot = nil; }
        Check(copy && src && copy.layer.contents == src.layer.contents, @"B: the Home Screen's picture replaced or let go while a slide shows it: its view stays as long as the one that shows it (632, F3)");
        @autoreleasepool { copy = nil; }
        Check(!src, @"B: ... and goes with it");
        printf("%d checks, %d failed\n", gN, gFails);
    }
    return gFails ? 1 : 0;
}
