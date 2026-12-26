// test-lockedpicture.m -- a picture we keep of a window never shows an app that is locked or hidden with Face ID (iPadOS 18, 1.9.4): the minimized
// window that grows out of the Dock (Stage Manager engine), the Mac Switcher's desktops and the Recent Windows Strip's cards. The real functions are cut
// out by test-lockedpicture.sh (locked-real.inc), the rule is the real common/HiddenApps.h with an iPadOS of the test's own; SpringBoard is the
// stand-ins below. Mac Catalyst.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
static const char *gClass = "APApplication"; static long gMajor = 18;
#define MSBD_HA_CLASS gClass
#define MSBD_HA_MAJOR gMajor
#include "../common/ShownWords.h"   // (a card's name)
#include "HiddenApps.h"   // (the tree's own)
#include "SMWindowKey.h"
#include "RecentStripRule.h"

static NSArray *gHidden, *gLocked; static BOOL gThrow;
@interface APApplication : NSObject
@end
@implementation APApplication
+ (NSArray *)hiddenApplications { return gHidden; }
+ (NSArray *)lockedApplications { if (gThrow) [NSException raise:@"x" format:@"y"]; return gLocked; }
@end
@interface TestAPOdd : NSObject   // (a list without its app's name, and no list of locked apps)
@end
@implementation TestAPOdd
+ (NSArray *)hiddenApplications { return @[@5]; }
@end

#define DM_FEATURE_MARK(name) do { } while (0)
#define MSBD_STAGE_MODULE_SHARED static
static void DMLog(NSString *s) { (void)s; }
static BOOL DMTestFlag(const char *f) { (void)f; return NO; }
// ---- the Stage Manager engine's side
static BOOL gSM = YES;
static BOOL DMSMEngine(void) { return gSM; }
static BOOL MSBReduceMotion(void) { return NO; }
static long DMRealInterfaceOrientation(void) { return 1; }
static UIView *gRoot; static int gDrawn;
static UIView *DMSMCardFor(NSString *k) { (void)k; return nil; }
static BOOL DMSMViewShown(UIView *v) { return v != nil; }
static UIView *DMSMScreenRootOf(UIView *c) { (void)c; return gRoot; }
static BOOL DMSMCardShownIn(UIView *c, UIView *r) { (void)c; (void)r; return NO; }
static UIWindow *DMSMDockWindowForPictures(void) { return nil; }
static CGRect DMDockTargetFor(NSString *b, NSString **what) { (void)b; if (what) *what = @"its icon"; return CGRectMake(500, 980, 40, 40); }
static CGRect DMSMDockPlaceOn(NSString *b, UIScreen *on) { (void)b; (void)on; return CGRectNull; }
static void DMSMPictureFills(UIView *k, CGSize s) { (void)k; (void)s; }
static BOOL DMSMGrowsAsGenie(UIView *k, CGRect to, CGRect target, UIView *r) { (void)k; (void)to; (void)target; (void)r; return NO; }   // (Scale Effect)
static CGRect DMSMGrowPlaceFor(UIView *k, UIView *c, UIView *r) { (void)k; (void)c; (void)r; return CGRectZero; }
static void DMSMGrowAnimate(UIView *k, CGRect to, NSTimeInterval d, BOOL first) { (void)k; (void)to; (void)d; (void)first; }
static void DMSMGrowWatch(NSString *k, UIView *keep, UIView *r, CFTimeInterval s, CFTimeInterval c) { (void)k; (void)keep; (void)r; (void)s; (void)c; gDrawn++; }
static UIView *gCut; static void MSBDGenieCut(UIView *w) { gCut = w; }
static BOOL DMSMIsMinimized(NSString *k) { (void)k; return YES; }
static NSMutableDictionary<NSString *, UIView *> *gSMMinPictures;
@interface KCard : UIView
@end
@implementation KCard
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after { (void)after; return [[UIView alloc] initWithFrame:self.bounds]; }
@end
// ---- the Mac Switcher's
static NSMutableDictionary<NSNumber *, UIView *> *gMSWShots; static NSMutableDictionary<NSNumber *, NSArray *> *gMSWShotSet; static NSMutableDictionary<NSString *, UIView *> *gMSWWinShots;
static NSMutableDictionary<NSString *, NSNumber *> *gMSWWinDesk; static NSMutableDictionary<NSString *, NSString *> *gMSWFullScreen;
static BOOL DMMSWAppKeysOnly(void) { return !gSM; }
static BOOL MSWRecordIsWindowHere(NSString *b, BOOL appsOnly) { return !appsOnly || [b rangeOfString:@"|"].location == NSNotFound; }
// ---- the App Switcher's cards of the windows (Aerial, Zetsu): SpringBoard's scene, its handle and its picture
typedef enum { DMWinPicOff = 0, DMWinPicRaw, DMWinPicPlaced } DMWinPicMode;
typedef enum { DMEngineNone = 0, DMEngineAerial } DMEngine;
static BOOL gWinCardSaving; static int gCaptured, gSaved, gPlaced; static const void *kStageClosingKey = &kStageClosingKey; static NSArray *gStages;
@interface TShot : NSObject
@end
@implementation TShot
- (BOOL)capture { gCaptured++; return YES; }
@end
@interface TSceneOwner : NSObject   // (the switcher, the handle, the scene and its context in one)
@property (nonatomic) CGRect frame;
@end
@implementation TSceneOwner
- (id)_deviceApplicationSceneHandleForDisplayItem:(id)i { (void)i; return self; }
- (id)snapshotContext { return self; }
- (id)createSnapshotWithContext:(id)c { (void)c; return [TShot new]; }
- (void)saveSuspendSnapshot:(id)s { (void)s; gSaved++; }
@end
static TSceneOwner *gOwner;
static id DMCall(id o, NSString *s) { return ((id (*)(id, SEL))[o methodForSelector:NSSelectorFromString(s)])(o, NSSelectorFromString(s)); }
static DMWinPicMode DMWinCardPicMode(void) { return DMWinPicPlaced; }
static id DMWinCardSwitcher(void) { return gOwner; }
static id DMWinCardItem(id sw, NSString *b) { (void)sw; return b; }
static UIWindowScene *DMWinCardWindowScene(id sw, UIView *st, id __strong *owner) { (void)sw; (void)st; if (owner) *owner = gOwner; return nil; }
static id DMWinCardScene(UIView *st, NSString *b) { (void)st; (void)b; return gOwner; }
static BOOL DMWinCardPicOK(id o, id h, id s) { (void)o; (void)h; (void)s; return YES; }
static void DMWinCardPlacement(UIView *st, id sc, CGSize sz, DMWinPicMode m, CGRect *c, CGSize *p, long *o, long *so) { (void)st; (void)sc; (void)m; *c = (CGRect){CGPointZero, sz}; *p = sz; *o = *so = 1; }
static void DMWinCardPlacePicture(id owner, id handle, id item, NSString *b, CGSize ss, CGRect c, CGSize p, long o, long so, CFTimeInterval t0, int tries, NSString *why) { gPlaced++; }
static BOOL DMWinCardsOff(void) { return NO; }
static DMEngine DMActiveEngine(void) { return DMEngineAerial; }
static BOOL DMWinCardAppGoing(NSString *b) { (void)b; return NO; }
static NSArray<UIView *> *DMAerialStagesAll(void) { return gStages; }
static NSString *DMStageBundle(UIView *v) { return v.accessibilityIdentifier; }
static void DMWinCardTaken(UIView *v) { (void)v; }
// ---- the strip's
@class DMNativeWindow;
@interface DMRStripCard : UIView
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) UIView *pic, *lift;
@property (nonatomic, strong) NSArray<UIView *> *stack;
@property (nonatomic, strong) UILabel *badge;
@property (nonatomic) CGRect picRect;
@end
@implementation DMRStripCard
@end
static NSMutableDictionary<NSString *, DMRStripCard *> *gRStripCards; static NSMutableDictionary<NSString *, UIView *> *gRStripPics; static NSMutableDictionary<NSString *, NSNumber *> *gRStripPicAt;
static NSMutableDictionary<NSString *, NSArray<DMNativeWindow *> *> *gRStripGroups; static NSMutableSet<NSString *> *gRStripPicAsking; static unsigned gRStripPicsTaken;
static BOOL DMRStripOn(void) { return YES; }
static BOOL DMRStripIsNativeKey(NSString *k) { return [k hasPrefix:@"native:"]; }
static NSString *DMRStripNativePicKey(DMNativeWindow *w) { return [NSString stringWithFormat:@"nw:%p", w]; }
static MSBDRRect DMRStripRectOf(CGRect r) { return (MSBDRRect){ r.origin.x, r.origin.y, r.size.width, r.size.height }; }
static CGRect DMRStripCGRect(MSBDRRect r) { return CGRectMake(r.x, r.y, r.w, r.h); }
static void (^gCome)(UIView *, double);
static BOOL DMRStripPictureAsync(UIView *v, double k, void (^done)(UIView *pic, double ms)) { (void)v; (void)k; gCome = done; return YES; }
static void DMRStripCardRefresh(NSString *k);
#include "locked-real.inc"

static int gFails;
static void Check(BOOL ok, NSString *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *const kApp = @"t.app", *const kKey = @"t.app|sceneID:t.app-default", *const kOther = @"t.other";
static void Lists(NSArray *hidden, NSArray *locked) { gHidden = hidden; gLocked = locked; MSBDHiddenAppsForget(); }
static UIView *Pic(void) { UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 90, 60)]; v.layer.contents = (id)[UIColor redColor].CGColor; return v; }
static void Minimize(void) {
    KCard *c = [[KCard alloc] initWithFrame:CGRectMake(100, 130, 400, 300)];
    DMSMKeepMinPicture(kKey, c, nil, c.frame, CGRectNull, c.frame, gRoot);
}
static BOOL Grows(void) {   // (the app's Dock icon tapped: is our picture drawn?)
    gDrawn = 0; [gSMGrowing removeAllObjects];
    DMSMGrowFromDockAtTap(kKey);
    return gDrawn == 1 && gSMGrowing[kKey].superview == gRoot;
}
static void Fresh(void) {
    gClass = "APApplication"; gMajor = 18; gThrow = NO; Lists(@[], @[]);
    gSMMinPictures = [NSMutableDictionary dictionary]; gSMGrowing = [NSMutableDictionary dictionary];
    for (UIView *v in gRoot.subviews.copy) [v removeFromSuperview];
    gSM = YES; gMSWWinDesk = [NSMutableDictionary dictionary]; gMSWFullScreen = [NSMutableDictionary dictionary];
    gMSWShots = [@{@1: Pic(), @2: Pic()} mutableCopy]; gMSWShotSet = [@{@1: @[kKey], @2: @[kOther]} mutableCopy]; gMSWWinShots = [@{kKey: Pic(), kOther: Pic()} mutableCopy];
    gRStripPics = [@{kApp: Pic(), kOther: Pic(), @"nw:1": Pic()} mutableCopy]; gRStripPicAt = [NSMutableDictionary dictionary]; gRStripPicAsking = [NSMutableSet set];
    gRStripCards = [NSMutableDictionary dictionary]; gRStripGroups = [NSMutableDictionary dictionary]; gCome = nil;
    for (NSString *k in @[kApp, kOther]) { DMRStripCard *c = [DMRStripCard new]; c.key = k; c.pic = [UIView new]; gRStripCards[k] = c; DMRStripCardPicture(c); }
}
static BOOL Shown(NSString *k) { return gRStripCards[k].pic.layer.contents != nil; }

int main(void) {
    @autoreleasepool {
        gRoot = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        // ---- nobody locks anything
        Fresh(); Minimize();
        Check(gSMMinPictures[kKey] && Grows(), @"an app that is not locked: its minimized window grows out of the Dock, as before");
        DMMSWDropProtectedPictures(); DMRStripDropProtected();
        Check(gMSWShots.count == 2 && gMSWWinShots.count == 2 && gRStripPics.count == 3 && Shown(kApp), @"  ... the Mac Switcher and the strip keep their pictures");
        // ---- asked back while the picture of the way in still flies (1.9.5.2): one picture of the window, not two that cross
        Fresh(); Minimize();
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 60, 40)]; [gRoot addSubview:box];
        NSHashTable *way = [NSHashTable weakObjectsHashTable]; [way addObject:box];
        objc_setAssociatedObject(gSMMinPictures[kKey], &kSMMinBoxKey, way, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        Check(Grows() && gCut == box && !box.superview, @"asked back while its picture goes into the Dock: that flight ends, the other begins");
        // ---- locked, then minimized
        for (int i = 0; i < 2; i++) {
            NSString *how = i ? @"hidden" : @"locked";
            Fresh(); Lists(i ? @[kApp] : @[], i ? @[] : @[kApp]); Minimize();
            Check(!gSMMinPictures[kKey] && !Grows(), [NSString stringWithFormat:@"an app %@ with Face ID: no picture of its minimized window is kept, none grows", how]);
        }
        // ---- minimized, then locked
        Fresh(); Minimize(); Lists(@[], @[kApp]);
        Check(gSMMinPictures[kKey] && !Grows() && !gSMMinPictures[kKey] && !gRoot.subviews.count, @"locked while its window is minimized: the kept picture goes and is not drawn");
        DMMSWDropProtectedPictures();
        Check(!gMSWShots[@1] && gMSWShots[@2] && !gMSWWinShots[kKey] && gMSWWinShots[kOther], @"  ... the Mac Switcher lets go of its window's picture and of its desktop's, no other's");
        DMRStripDropProtected();
        Check(!gRStripPics[kApp] && !Shown(kApp) && Shown(kOther) && gRStripPics[@"nw:1"], @"  ... its card in the strip goes back to the icon while it is shown; the others and our own windows stay");
        Fresh(); Lists(@[], @[kApp]); DMRStripCardPicture(gRStripCards[kApp]);
        Check(!gRStripPics[kApp] && !Shown(kApp), @"  ... and is not drawn again as the strip is laid out");
        // ---- full screen on a desktop that was left (Aerial, Zetsu, MilkyWay4, no engine): no window record, only its own (up to 1.9.5.2 nobody asked for it)
        void (^left)(void) = ^{   // (desktop 3 left with it full screen and a window of another app, desktop 4 with that app full screen: each picture kept with its set)
            Fresh(); gSM = NO; gMSWWinDesk = [@{kOther: @3} mutableCopy]; gMSWFullScreen = [@{@"3": kApp, @"4": kOther} mutableCopy];
            gMSWShots = [@{@3: Pic(), @4: Pic()} mutableCopy]; gMSWShotSet = [@{@3: DMMSWWindowSet(3), @4: DMMSWWindowSet(4)} mutableCopy];
        };
        left(); DMMSWDropProtectedPictures();
        Check(gMSWShots.count == 2 && [gMSWShotSet[@3] isEqual:DMMSWWindowSet(3)] && [gMSWShotSet[@4] isEqual:DMMSWWindowSet(4)], @"a desktop left with a full-screen app: its picture is kept and still its own");
        left(); Lists(@[], @[kApp]); DMMSWDropProtectedPictures();
        Check(!gMSWShots[@3] && gMSWShots[@4], @"  ... the app locked since: that desktop's picture goes, no other's");
        left(); Lists(@[kApp], @[]); DMMSWDropProtectedPictures();
        Check(!gMSWShots[@3] && gMSWShots[@4], @"  ... hidden since: the same");
        left(); [gMSWFullScreen removeObjectForKey:@"3"];
        Check(![gMSWShotSet[@3] isEqual:DMMSWWindowSet(3)] && [gMSWShotSet[@4] isEqual:DMMSWWindowSet(4)], @"  ... quit, or brought to another desktop: the picture that shows it is out of date (a ghost of it slid in)");
        left(); gSM = YES; [gMSWWinDesk removeAllObjects];
        Check(!DMMSWWindowSet(3).count, @"  ... with Stage Manager, whose records have its full-screen apps, an entry another engine left does not count");
        // ---- the App Switcher's card of a window (Aerial, Zetsu)
        for (int i = 0; i < 3; i++) {
            Fresh(); gSM = NO; Lists(i == 2 ? @[kApp] : @[], i == 1 ? @[kApp] : @[]);
            UIView *st = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 600, 400)]; st.accessibilityIdentifier = kApp; gStages = @[st];
            gOwner = [TSceneOwner new]; gOwner.frame = CGRectMake(0, 0, 600, 400);
            gCaptured = gSaved = gPlaced = 0; BOOL took = DMWinCardPicture(st, kApp, @"test"); int own = gPlaced;
            gPlaced = 0; DMWinCardAdopt(kApp, gOwner);
            if (!i) Check(took && gCaptured == 1 && gSaved == 1 && own == 1 && gPlaced == 1, @"the App Switcher's card of a window: pictured, and iPadOS's own picture kept for it, as before");
            else Check(!took && !gCaptured && !gSaved && !own && !gPlaced, [NSString stringWithFormat:@"  ... an app %@ with Face ID: no picture is taken, iPadOS's own is not kept for 30 minutes", i == 1 ? @"locked" : @"hidden"]);
        }
        // ---- the strip's own picture
        Fresh(); [gRStripPics removeObjectForKey:kApp]; Lists(@[], @[kApp]);
        DMRStripPicture([[UIView alloc] initWithFrame:CGRectMake(0, 0, 600, 400)], kApp, @"test");
        Check(!gCome && !gRStripPics[kApp], @"the strip asks for no picture of a locked app's window");
        Fresh(); [gRStripPics removeObjectForKey:kApp]; [gRStripCards removeObjectForKey:kApp];   // (on its way in: no card yet)
        DMRStripPicture([[UIView alloc] initWithFrame:CGRectMake(0, 0, 600, 400)], kApp, @"test");
        BOOL asked = gCome != nil; Lists(@[], @[kApp]); if (gCome) gCome(Pic(), 1);
        Check(asked && !gRStripPics[kApp], @"  ... and keeps none that comes after the app was locked");
        // ---- the lists can not be read
        const char *cl[] = { "TestAPGone", "TestAPOdd", "APApplication" }; NSString *say[] = { @"no such class", @"a list that is not as read", @"a list that throws" };
        for (int i = 0; i < 3; i++) {
            Fresh(); Minimize(); gClass = cl[i]; gThrow = i == 2; MSBDHiddenAppsForget();
            BOOL grew = Grows(); Minimize();
            DMMSWDropProtectedPictures(); DMRStripDropProtected();
            Check(!grew && !gSMMinPictures.count && !gMSWShots.count && !gMSWWinShots.count && !Shown(kApp) && !Shown(kOther) && gRStripPics.count == 1,
                  [NSString stringWithFormat:@"iPadOS 18, %@: every app counts as locked, no picture anywhere", say[i]]);
        }
        // ---- iPadOS 15 to 17
        for (long v = 15; v <= 17; v++) {
            Fresh(); gMajor = v; gClass = "TestAPGone"; MSBDHiddenAppsForget(); Minimize();
            BOOL grew = Grows(); DMMSWDropProtectedPictures(); DMRStripDropProtected();
            Check(grew && gMSWShots.count == 2 && gMSWWinShots.count == 2 && Shown(kApp), [NSString stringWithFormat:@"iPadOS %ld locks no app: all as before", v]);
        }
        printf("%d failed\n", gFails);
    }
    return gFails;
}
