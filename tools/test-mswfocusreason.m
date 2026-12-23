// test-mswfocusreason.m -- the Mac Switcher's keyboard lock (1.9.3): Esc after a drop that empties the iPad's desktop with a TV
// app in front. Built by test-mswfocusreason.sh (Mac Catalyst) with the real common/FocusLock.h and the real DMMSWFocus and
// DMMSWFocusAgain (the second lock, iPadOS 15 to 17) cut out of statusbar/MSBDMacSwitcher.m (fr-real.inc).
//
// The keyboard focus between two displays is SpringBoard 18.5's own rule, read in its disassembly (scratchpad sb185.ann) and run here as a model:
//  - each display has a focus member; a SpringBoard lock adds its reason to that member's lock reasons (-[SBKeyboardFocusSceneController
//    springBoardFocusLockReasons] 0x1d89bc344: each held lock's reason into a set, which keeps the object already in it for an equal one), and its
//    policy is then SpringBoard's (-[SBSpringBoardFocusLockResolutionStage resolveKeyboardFocusPolicy:context:stop:], "preferSpringBoardFocus");
//  - a member's preferences (policy + reasons) are replaced only when not equal to the stored ones (-[SBKeyboardFocusCoalitionMember
//    updateCoalitionPreferencesWithReason:] 0x1d89ba79c, -[SBKeyboardFocusCoalitionMemberPreferences isEqual:] 0x1d8a1c8e4); reasons are equal by
//    name and strength (-[SBKeyboardFocusLockReason isEqual:] 0x1d8e8224c), newer by their time (-isMoreRecentThanReason: 0x1d8e824e8);
//  - a lock taken or given back makes the coalition choose with no member asking (the lock assertion's handler 0x1d904f070 ->
//    -[SBExclusiveMultiDisplayCoalition setNeedsArbitrationForReason:] 0x1d8e9b8fc); a display's own events make its member ask
//    (_requestPolicyReevaluationForReason: 0x1d89f9e4c -> -memberRequestsArbitration:forReason: 0x1d8e9b96c): the keyboard arbiter's suggestion
//    for its app (-[SBKeyboardFocusCoordinator _handleFocusSceneChange:fromArbiter:request:]), a scene leaving its foreground, the display becoming
//    the active one (the pointer or a touch there);
//  - the choice: -[SBEmbeddedChamoisKeyboardFocusCoalition updatePolicyForArbitrationRequestFromMember:reason:] 0x1d8d4471c (FRChamoisPick below).
// Lock reasons' strengths (their factories): +appSwitcher 2, +commandTab 2, +systemModalAlert 2, +controlCenter 2, +activeTransientOverlay 1.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include "FocusLock.h"

static int gFail = 0, gPass = 0;
#define CHECK(c, ...) do { if (c) { gPass++; printf("PASS  "); } else { gFail++; printf("FAIL  "); } printf(__VA_ARGS__); printf("\n"); } while (0)

// ---- SpringBoard's lock reason (18: factory reasons only) ----
static NSInteger gClock = 0;
@interface SBKeyboardFocusLockReason : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) NSInteger strength, stamp;
@end
@implementation SBKeyboardFocusLockReason
+ (instancetype)fr_reason:(NSString *)n strength:(NSInteger)s { SBKeyboardFocusLockReason *r = [self new]; r.name = n; r.strength = s; r.stamp = ++gClock; return r; }
+ (instancetype)activeTransientOverlay { return [self fr_reason:@"activeTransientOverlay" strength:1]; }
+ (instancetype)systemModalAlert { return [self fr_reason:@"systemModalAlert" strength:2]; }
+ (instancetype)controlCenter { return [self fr_reason:@"controlCenter" strength:2]; }
- (BOOL)isEqual:(id)o { if (![o isKindOfClass:[SBKeyboardFocusLockReason class]]) return NO; SBKeyboardFocusLockReason *r = o; return [r.name isEqualToString:self.name] && r.strength == self.strength; }
- (NSUInteger)hash { return self.name.hash; }
- (BOOL)isMoreRecentThanReason:(SBKeyboardFocusLockReason *)o { return self.stamp > o.stamp; }
@end
static id FRAppSwitcherIMP(id cls, SEL _cmd) { return [SBKeyboardFocusLockReason fr_reason:@"appSwitcher" strength:2]; }   // (added once the "gone" checks ran)

// ---- the model: one focus member per display, the coalition's choice ----
@class FRMember;
@interface FRLock : NSObject
@property (nonatomic, weak) FRMember *member;
@property (nonatomic, strong) id reason;
@property (nonatomic) BOOL valid;
@end
@interface FRPrefs : NSObject
@property (nonatomic, copy) NSString *policy;
@property (nonatomic, copy) NSSet *reasons;
@end
@implementation FRPrefs
- (BOOL)isEqual:(id)o { return [o isKindOfClass:[FRPrefs class]] && [[o policy] isEqualToString:self.policy] && [[o reasons] isEqualToSet:self.reasons]; }
- (NSUInteger)hash { return self.policy.hash; }
@end
@interface FRMember : NSObject
@property (nonatomic, copy) NSString *name, *app;   // the display, what it shows (its focus target while it holds no lock)
@property (nonatomic, strong) NSMutableArray<FRLock *> *held;
@property (nonatomic, strong) FRPrefs *prefs;
@property (nonatomic) BOOL hasFocus;
@end
@implementation FRMember
@end
static FRMember *gEmb, *gExt;   // the iPad's display, the TV's
static id gEmbScene, gExtScene;
static int gBacks;
static FRMember *FRMemberOf(id scene) { return scene == gExtScene ? gExt : gEmb; }
static FRPrefs *FRPrefsNow(FRMember *m) {
    FRPrefs *p = [FRPrefs new];
    NSMutableSet *s = [NSMutableSet set];
    for (FRLock *l in m.held) [s addObject:l.reason];
    p.reasons = s; p.policy = m.held.count ? @"SpringBoard" : m.app;
    return p;
}
static FRPrefs *FRUpdatePrefs(FRMember *m) { FRPrefs *now = FRPrefsNow(m); if (![now isEqual:m.prefs]) m.prefs = now; return m.prefs; }
static NSInteger FRStrength(FRPrefs *p) { NSInteger s = 0; for (SBKeyboardFocusLockReason *r in p.reasons) s = MAX(s, r.strength); return s; }
static SBKeyboardFocusLockReason *FRMostRecent(FRPrefs *p, NSInteger strength) {   // (+mostRecentReasonInSet:strength: 0x1d8e8255c: that strength exactly)
    SBKeyboardFocusLockReason *best = nil;
    for (SBKeyboardFocusLockReason *r in p.reasons) if (r.strength == strength && (!best || [r isMoreRecentThanReason:best])) best = r;
    return best;
}
static FRMember *FRChamoisPick(FRMember *requester) {
    FRMember *emb = gEmb, *ext = gExt;
    FRPrefs *extOld = ext.prefs, *embOld = emb.prefs;
    FRPrefs *extNew = FRUpdatePrefs(ext), *embNew = FRUpdatePrefs(emb);
    FRMember *focused = ext.hasFocus ? ext : emb;
    NSInteger se = FRStrength(embNew), sx = FRStrength(extNew);
    FRMember *req = requester;
    if (!req) {   // (0x1d8d44830: no member asked -- the one with the focus keeps it while it holds a strength-2 lock)
        req = focused;
        if ((focused == ext && sx == 2) || (focused == emb && se == 2)) return focused;
    }
    if (se == 2 && sx != 2) return emb;
    if (se != 2 && sx == 2) return ext;
    if (se == 2 && sx == 2) return [FRMostRecent(embNew, 2) isMoreRecentThanReason:FRMostRecent(extNew, 2)] ? emb : ext;   // (0x1d8d4486c)
    // (0x1d8d44908: no strength-2 lock: a strength-1 reason new since that display's last preferences wins, else the member that asked)
    SBKeyboardFocusLockReason *e = FRMostRecent(embNew, 1), *eOld = FRMostRecent(embOld, 1), *x = FRMostRecent(extNew, 1), *xOld = FRMostRecent(extOld, 1);
    if (eOld && [eOld isEqual:e] && ![e isMoreRecentThanReason:eOld]) e = nil;
    FRMember *pick = nil;
    if (xOld && [xOld isEqual:x] && ![x isMoreRecentThanReason:xOld]) pick = e ? emb : nil;   // (0x1d8d44a68)
    else if (e && x) pick = [e isMoreRecentThanReason:x] ? emb : ext;
    else if (e || x) pick = e ? emb : ext;
    return pick ?: req;   // (0x1d8d44a9c)
}
static void FRArbitrate(FRMember *requester) { FRMember *p = FRChamoisPick(requester); gEmb.hasFocus = p == gEmb; gExt.hasFocus = p == gExt; }
static void FRAsks(FRMember *m) { FRArbitrate(m); }   // (that display's member asks: its app's keyboard request, its scene leaving, the pointer there)
@implementation FRLock
- (void)invalidate { if (!self.valid) return; gBacks++; self.valid = NO; [self.member.held removeObject:self]; FRArbitrate(nil); }
@end
static FRLock *FRTake(FRMember *m, id reason) { FRLock *l = [FRLock new]; l.member = m; l.reason = reason; l.valid = YES; [m.held addObject:l]; FRArbitrate(nil); return l; }
// Where a hardware key goes now: SpringBoard (the view's Esc) or an app, on which display.
static NSString *FRKeys(void) { FRMember *f = gExt.hasFocus ? gExt : gEmb; return [NSString stringWithFormat:@"%@ on %@", FRUpdatePrefs(f).policy, f.name]; }

// ---- SpringBoard's workspace and its keyboard focus controller (18: the coordinator; 16/17 and 15: the string calls) ----
static id gKFC;
static id gLastReason; static NSString *gLastCall; static id gLastScene;
static int gTakes;   // locks taken (gBacks: given back)
@interface SBMainWorkspace : NSObject
@end
@implementation SBMainWorkspace
+ (instancetype)sharedInstance { static SBMainWorkspace *w; if (!w) w = [self new]; return w; }
- (id)keyboardFocusController { return gKFC; }
@end
@interface SBKeyboardFocusCoordinator : NSObject
@end
@implementation SBKeyboardFocusCoordinator
- (id)focusLockSpringBoardWindowScene:(id)scene forReason:(id)reason { gTakes++; gLastCall = @"18"; gLastReason = reason; gLastScene = scene; return FRTake(FRMemberOf(scene), reason); }
@end
@interface FRController16 : NSObject
@end
@implementation FRController16
- (id)lockFocusToSpringBoardWindowScene:(id)scene forReason:(id)reason { gTakes++; gLastCall = @"16"; gLastReason = reason; gLastScene = scene; FRLock *l = [FRLock new]; l.valid = YES; return l; }
@end
@interface FRController15 : NSObject
@end
@implementation FRController15
- (id)lockFocusToSpringBoardForReason:(id)reason { gTakes++; gLastCall = @"15"; gLastReason = reason; gLastScene = nil; FRLock *l = [FRLock new]; l.valid = YES; return l; }
@end

// ---- stand-ins for what the cut code reads ----
@interface DMFakeMSWWindow : NSObject
@property (nonatomic, strong) UIWindowScene *windowScene;
@end
@implementation DMFakeMSWWindow
@end
static DMFakeMSWWindow *gMSWWindow;
static BOOL gMSWOpen, gMSWClosing;
static NSMutableArray<NSString *> *gLog;
static void DMLog(NSString *s) { [gLog addObject:s ?: @""]; }
static BOOL DMSMWorkspaceBusy(void) { return NO; }
static NSMutableArray *gAfter;
static void DMMSWAfter(double seconds, dispatch_block_t b) { (void)seconds; [gAfter addObject:[b copy]]; }
static void FRDrain(void) { for (int i = 0; i < 100 && gAfter.count; i++) { dispatch_block_t b = gAfter.firstObject; [gAfter removeObjectAtIndex:0]; b(); } }
#include "fr-real.inc"
#ifndef FR_HAS_RETAKE
#define FR_HAS_RETAKE 0
#endif

// A fresh pair of displays: the iPad shows `ipadApp`, the TV `tvApp`; `tvFocused`: the TV's app had the keys (the user typed there last).
static void FRReset(NSString *ipadApp, NSString *tvApp, BOOL tvFocused) {
    gEmb = [FRMember new]; gEmb.name = @"the iPad"; gEmb.app = ipadApp; gEmb.held = [NSMutableArray array];
    gExt = [FRMember new]; gExt.name = @"the TV"; gExt.app = tvApp; gExt.held = [NSMutableArray array];
    gEmb.prefs = FRPrefsNow(gEmb); gExt.prefs = FRPrefsNow(gExt);
    gEmb.hasFocus = !tvFocused; gExt.hasFocus = tvFocused;
    gMSWFocusLock = nil; gMSWOpen = NO; gMSWClosing = NO; [gAfter removeAllObjects]; [gLog removeAllObjects];
    gKFC = [SBKeyboardFocusCoordinator new];
}
static void FROpenOn(id scene) { gMSWWindow.windowScene = (UIWindowScene *)scene; gMSWOpen = YES; DMMSWFocus(YES); }
static void FRClose(void) { gMSWClosing = YES; DMMSWFocus(NO); gMSWOpen = NO; gMSWClosing = NO; }
#if FR_HAS_RETAKE
static void FRRetake(void) { DMMSWFocusAgain(@"test"); FRDrain(); }   // (1.8.7's second lock after our Home: iPadOS 15 to 17)
#else
static void FRRetake(void) {}
#endif
// iPadOS 15 to 17: after a Home of ours the view takes a new lock, the same call and name, then gives the old one back, once each (as since 1.8.7).
#define SECOND_LOCK(os) do { int t = gTakes, b = gBacks; id held = gMSWFocusLock; FRRetake(); \
    CHECK(gTakes == t + 1 && gBacks == b + 1 && gMSWFocusLock && gMSWFocusLock != held && [(FRLock *)gMSWFocusLock valid] && [gLastReason isEqual:@"MacStatusBar Mac Switcher"], \
          os ": after a Home of ours the view's second lock, then the old one given back, as before (%d taken, %d given back)", gTakes - t, gBacks - b); } while (0)
static NSString *FROrderText(NSArray<FRMember *> *order) { NSMutableArray *t = [NSMutableArray array]; for (FRMember *m in order) [t addObject:m == gEmb ? @"iPad" : @"TV"]; return [t componentsJoinedByString:@", "]; }

int main(void) {
    @autoreleasepool {
        gLog = [NSMutableArray array]; gAfter = [NSMutableArray array];
        gMSWWindow = [DMFakeMSWWindow new];
        gEmbScene = [NSObject new]; gExtScene = [NSObject new];
        NSString *how = nil; id lock = nil;

        // -- the calls each iPadOS gets (common/FocusLock.h), +appSwitcher not there yet --
        FRReset(@"Settings", @"Tips", NO);
        FROpenOn(gEmbScene);
        CHECK([gLastCall isEqualToString:@"18"] && [[gLastReason name] isEqualToString:@"activeTransientOverlay"] && gMSWFocusLock != nil && gLastScene == gEmbScene,
              "18 with no +appSwitcher: the Mac Switcher still takes a lock, the overlays' reason (%s +%s)", gLastCall.UTF8String, [[gLastReason name] UTF8String]);
        FRClose();
        CHECK(MSBDFocusLock18Ready(), "18: the typed lock is ready (class lookups, unchanged)");
        Method m = class_getClassMethod([SBKeyboardFocusLockReason class], @selector(activeTransientOverlay));
        class_addMethod(object_getClass([SBKeyboardFocusLockReason class]), NSSelectorFromString(@"appSwitcher"), (IMP)FRAppSwitcherIMP, method_getTypeEncoding(m));

        FRReset(@"Settings", @"Tips", NO);
        lock = MSBDFocusLock((UIWindowScene *)gEmbScene, @"MacStatusBar Finder", &how);
        CHECK(lock && [[gLastReason name] isEqualToString:@"activeTransientOverlay"] && gLastScene == gEmbScene,
              "18: our overlays (menus, panels, Finder, a rename, Wi-Fi, Downloads: MSBDFocusLock) keep +activeTransientOverlay (+%s, how %s)", [[gLastReason name] UTF8String], how.UTF8String);
        MSBDFocusUnlock(lock);
        FROpenOn(gEmbScene);
        CHECK(gMSWFocusLock && [[gLastReason name] isEqualToString:@"appSwitcher"] && ((SBKeyboardFocusLockReason *)gLastReason).strength == 2 && gLastScene == gEmbScene,
              "18: the Mac Switcher takes iPadOS's App Switcher's reason, +appSwitcher, on its view's scene (+%s)", [[gLastReason name] UTF8String]);
        CHECK([gLog.lastObject containsString:@"(the 18 +appSwitcher call)"], "  ... and says so in its log (%s)", gLog.lastObject.UTF8String);
        { int t = gTakes, b = gBacks; id held = gMSWFocusLock; FRRetake(); CHECK(gTakes == t && gBacks == b && gMSWFocusLock == held, "  ... after a Home of ours no second lock (%d taken, %d given back)", gTakes - t, gBacks - b); }
        FRClose();
        CHECK(gMSWFocusLock == nil && gEmb.held.count == 0 && [gLog.lastObject isEqualToString:@"[macswitcher] keyboard focus given back"], "  ... and gives it back at the close");

        gKFC = [FRController16 new]; gLastCall = nil;
        FROpenOn(gEmbScene);
        CHECK([gLastCall isEqualToString:@"16"] && [gLastReason isEqual:@"MacStatusBar Mac Switcher"] && gLastScene == gEmbScene && gMSWFocusLock,
              "16/17: the Mac Switcher's string lock as before (%s \"%s\")", gLastCall.UTF8String, [[gLastReason description] UTF8String]);
        SECOND_LOCK("16/17");
        FRClose();
        lock = MSBDFocusLock((UIWindowScene *)gEmbScene, @"MacStatusBar Desktop", &how);
        CHECK([gLastCall isEqualToString:@"16"] && [gLastReason isEqual:@"MacStatusBar Desktop"] && [how isEqualToString:@"16"], "16/17: our overlays' string lock as before");
        gKFC = [FRController15 new]; gLastCall = nil;
        FROpenOn(gEmbScene);
        CHECK([gLastCall isEqualToString:@"15"] && [gLastReason isEqual:@"MacStatusBar Mac Switcher"] && gMSWFocusLock, "15: the Mac Switcher's string lock as before");
        SECOND_LOCK("15");
        FRClose();
        gKFC = nil;
        FROpenOn(gEmbScene);
        CHECK(gMSWFocusLock == nil && [gLog.lastObject containsString:@"no lock"], "no focus controller: no lock, no call (%s)", gLog.lastObject.UTF8String);
        FRClose();

        // -- the model against the device's evidence (release-1.8.7.md:841, the 1.8.7 regression notes "(2) a drop ... then Esc"): an overlay lock (what the
        //    Mac Switcher took up to 1.8.7.9) loses to the TV's next request, and a second one taken before the first is given back (d40) changes nothing --
        FRReset(@"Settings", @"Tips", YES);
        id l1 = FRTake(gEmb, [SBKeyboardFocusLockReason activeTransientOverlay]);
        NSString *k1 = FRKeys();
        gEmb.app = @"the Home Screen"; FRAsks(gExt);
        NSString *k2 = FRKeys();
        id l2 = FRTake(gEmb, [SBKeyboardFocusLockReason activeTransientOverlay]); [l1 invalidate];
        NSString *k3 = FRKeys();
        CHECK([k1 isEqualToString:@"SpringBoard on the iPad"] && [k2 isEqualToString:@"Tips on the TV"] && [k3 isEqualToString:@"Tips on the TV"],
              "model = the device: an overlay lock has the keys while new (%s), the TV's request after our Home takes them (%s), d40's second lock does not bring them back (%s)",
              k1.UTF8String, k2.UTF8String, k3.UTF8String);
        [l2 invalidate];
        FRReset(@"the Home Screen", @"Tips", YES);
        l1 = FRTake(gEmb, [SBKeyboardFocusLockReason activeTransientOverlay]); FRAsks(gExt);
        [l1 invalidate]; l2 = FRTake(gEmb, [SBKeyboardFocusLockReason activeTransientOverlay]);
        k3 = FRKeys();
        CHECK([k3 isEqualToString:@"SpringBoard on the iPad"], "model: a lock counts as new only when its reason was not there before (given back first, then taken: %s) -- an equal reason held all along is never new", k3.UTF8String);
        [l2 invalidate];

        // -- the reported case: the iPad's view open with Tips in front on the TV, a drop that empties the iPad's desktop goes Home under it, Esc --
        //    (which display asks after that Home is SpringBoard's: the iPad's as Settings leaves it, the TV's as Tips asks the keyboard arbiter for the
        //     keys; every order is run)
        NSArray<NSArray<NSString *> *> *orders = @[@[@"TV"], @[@"iPad", @"TV"], @[@"TV", @"iPad"], @[@"TV", @"iPad", @"TV"], @[@"iPad"]];
        for (NSArray<NSString *> *o in orders) {
            FRReset(@"Settings", @"Tips", YES);
            gKFC = [SBKeyboardFocusCoordinator new];
            FROpenOn(gEmbScene);
            NSString *open = FRKeys();
            gEmb.app = @"the Home Screen";
            NSMutableArray<FRMember *> *order = [NSMutableArray array];
            for (NSString *w in o) [order addObject:[w isEqualToString:@"TV"] ? gExt : gEmb];
            for (FRMember *a in order) FRAsks(a);
            FRRetake();
            NSString *after = FRKeys();
            CHECK([open isEqualToString:@"SpringBoard on the iPad"] && [after isEqualToString:@"SpringBoard on the iPad"],
                  "the iPad's view, Tips in front on the TV, our Home under it, then %s asks: Esc reaches the view (open: %s; after: %s)", FROrderText(order).UTF8String, open.UTF8String, after.UTF8String);
            FRClose();
            NSString *closed = FRKeys();
            FRAsks(gExt);
            CHECK(gEmb.held.count == 0 && ![closed hasPrefix:@"SpringBoard"] && [FRKeys() isEqualToString:@"Tips on the TV"],
                  "  ... closed: no lock left, the keys are the apps' again (%s; the TV asks: %s)", closed.UTF8String, FRKeys().UTF8String);
        }

        // -- the TV's own view: a drop that empties the TV's desktop (its empty desktop asked on the TV), Settings in front on the iPad --
        for (NSArray<NSString *> *o in @[@[@"iPad"], @[@"TV", @"iPad"], @[@"iPad", @"TV", @"iPad"]]) {
            FRReset(@"Settings", @"Tips", NO);
            FROpenOn(gExtScene);
            NSString *open = FRKeys();
            gExt.app = @"the TV's empty desktop";
            NSMutableArray<FRMember *> *order = [NSMutableArray array];
            for (NSString *w in o) [order addObject:[w isEqualToString:@"TV"] ? gExt : gEmb];
            for (FRMember *a in order) FRAsks(a);
            FRRetake();
            NSString *after = FRKeys();
            CHECK([open isEqualToString:@"SpringBoard on the TV"] && [after isEqualToString:@"SpringBoard on the TV"],
                  "the TV's view, Settings in front on the iPad, the TV's desktop emptied under it, then %s asks: Esc reaches the view (open: %s; after: %s)", FROrderText(order).UTF8String, open.UTF8String, after.UTF8String);
            FRClose();
        }

        // -- while the view is open: the pointer or a touch on the other display (it becomes the active one and asks) --
        FRReset(@"Settings", @"Tips", NO);
        FROpenOn(gEmbScene);
        FRAsks(gExt);
        CHECK([FRKeys() isEqualToString:@"SpringBoard on the iPad"], "the iPad's view open, the TV becomes the active display: the keys stay with the view until it closes, as with iPadOS's App Switcher (%s)", FRKeys().UTF8String);
        FRClose(); FRAsks(gExt);
        CHECK([FRKeys() isEqualToString:@"Tips on the TV"], "  ... closed: the TV's next request gives Tips the keys (%s)", FRKeys().UTF8String);

        // -- the TV's Control Center over the open view (a strength-2 lock of the TV's, newer, the TV asked: the swipe there), then closed --
        FRReset(@"Settings", @"Tips", NO);
        FROpenOn(gEmbScene);
        FRLock *cc = FRTake(gExt, [SBKeyboardFocusLockReason controlCenter]); FRAsks(gExt);
        NSString *withCC = FRKeys();
        [cc invalidate];
        CHECK([withCC isEqualToString:@"SpringBoard on the TV"] && [FRKeys() isEqualToString:@"SpringBoard on the iPad"],
              "the TV's Control Center over the open view has the keys (%s); closed, they come back to the view (%s)", withCC.UTF8String, FRKeys().UTF8String);
        FRClose();

        printf("%d passed, %d failed\n", gPass, gFail);
    }
    return gFail > 255 ? 255 : gFail;
}
