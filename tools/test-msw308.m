// test-msw308.m -- see test-msw308.sh. The Stage Manager home gesture's cards (308, KT's iPadOS 18.5 recording 17 Dec): the real DMMSWCEWay,
// DMMSWCEShown, DMMSWCEDrawn and DMMSWOpacityCE, cut out of statusbar/MSBDMacSwitcher.m, run on the Mac against a stand-in of SpringBoard's
// modifier (SBContinuousExposeHomeGestureSwitcherModifier as read on iPadOS 18.5: a card per app layout, each with its -frameForIndex: in its
// -containerViewBounds, its -opacityForLayoutRole:inAppLayout:atIndex: Apple's 1). After the acceleration dip a recent stage's card waits by the
// left edge, mostly off the screen: while the gesture is ours it must not be drawn; the desktop's own stage and the dragged one must be. Built as
// a debug build (the debug flag /tmp/msw-ce-cards read) and as a release build (flags not read). Each check prints PASS / FAIL.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ---- stand-ins for what the cut code uses from elsewhere ----
static NSMutableSet<NSString *> *gFlags;
#if DEBUG
static BOOL DMTestFlag(const char *path) { return [gFlags containsObject:@(path)]; }
#else
static BOOL DMTestFlag(const char *path) { (void)path; return NO; }   // (as a release build has it: DMTestFlag(path) 0)
#endif
static NSMutableArray<NSString *> *gLog;
static void DMLog(NSString *s) { [gLog addObject:s]; }
static BOOL gOn = YES, gMulti = YES;
static BOOL DMMSWGesturesOn(void) { return gOn; }   // (the Mac Switcher on, its gestures not given back to iPadOS)
static BOOL DMMSWMulti(void) { return gMulti; }     // (more than one desktop)
static __weak id gMSWHomeMod;
// (332: the display a gesture began on -- another display's own desktops, DMMSWModelOfScreen --, as the cut code reads them)
@interface UIScreen : NSObject
@end
@implementation UIScreen
@end
@interface DMMSWModel : NSObject { @public NSMutableArray<NSNumber *> *desks; }
@end
@implementation DMMSWModel
@end
static DMMSWModel *gTVModel;   // (the other display's desktops; nil: none made there)
static DMMSWModel *DMMSWModelOfScreen(UIScreen *s, BOOL make) { (void)make; return s ? gTVModel : nil; }
static CFTimeInterval CACurrentMediaTime(void) { return 1000.0; }

// ---- SpringBoard's modifier, as read on iPadOS 18.5 ----
static NSArray *gLayouts;                 // (its app layouts, by index)
static NSArray<NSValue *> *gFrames;       // (each one's frame, by index)
static CGRect gContainer;                 // (the switcher's container: the screen)
@interface TCEModifier : NSObject {
@public
    BOOL _inMultitasking;
    id _selectedAppLayout;
    CGPoint _translation;
}
@end
@implementation TCEModifier
- (double)opacityForLayoutRole:(long long)role inAppLayout:(id)al atIndex:(unsigned long long)i { return 1.0; }
- (CGRect)frameForIndex:(unsigned long long)i { return i < gFrames.count ? NSRectToCGRect(gFrames[i].rectValue) : CGRectZero; }
- (CGRect)containerViewBounds { return gContainer; }
@end
// (332: the modifier with SpringBoard's own judgement of the gesture, -currentFinalDestination: 1 / 2 its previous / next app, 3 its App
//  Switcher, 0 stay; the plain stand-in above has none, as a modifier without it reads -1)
@interface TCEModifierFD : TCEModifier { @public long long _fd; }
@end
@implementation TCEModifierFD
- (long long)currentFinalDestination { return _fd; }
@end

#include "fd.inc"   // (332: DMMSWBareTypes, DMMSWHasMethod, DMMSWFinalDestinationOf, the real ones)
#include "ce.inc"   // (the real code: o_MSWOpacityCE, gMSWSelIvCE, gMSWTransIvCE, DMMSWCEWay, DMMSWCEShown, DMMSWCEDrawn, DMMSWOpacityCE)

static int fails = 0, checks = 0;
static void check(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSValue *R(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return [NSValue valueWithRect:NSMakeRect(x, y, w, h)]; }
static TCEModifier *Fresh(CGPoint t, id dragged) {
    gFlags = [NSMutableSet set]; gLog = [NSMutableArray array]; gOn = YES; gMulti = YES; gMSWGestureScreen = nil; gMSWGestureScreenAt = 0; gTVModel = nil;
    gContainer = CGRectMake(0, 0, 1366, 1024);
    // (KT's case after the dip: the recent stage's card waiting by the left edge -- 30 of its 280 pt on the screen -- and one fully off)
    gLayouts = @[@"recent stage 1", @"recent stage 2"];
    gFrames = @[R(-250, 300, 280, 210), R(-600, 300, 280, 210)];
    gMSWSelIvCE = class_getInstanceVariable([TCEModifier class], "_selectedAppLayout");
    gMSWTransIvCE = class_getInstanceVariable([TCEModifier class], "_translation");
    o_MSWOpacityCE = (double (*)(id, SEL, long long, id, unsigned long long))class_getMethodImplementation([TCEModifier class], @selector(opacityForLayoutRole:inAppLayout:atIndex:));
    TCEModifier *m = [TCEModifier new];
    m->_translation = t; m->_selectedAppLayout = dragged; m->_inMultitasking = YES;
    return m;
}
static NSSet *Drawn(TCEModifier *m) {   // (the cards SpringBoard draws: at an opacity above 0)
    NSMutableSet *d = [NSMutableSet set];
    for (unsigned long long i = 0; i < gLayouts.count; i++) if (DMMSWOpacityCE(m, @selector(opacityForLayoutRole:inAppLayout:atIndex:), 0, gLayouts[i], i) > 0) [d addObject:gLayouts[i]];
    return d;
}
static NSString *Names(NSSet *s) { return [[s.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "] ?: @""; }

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL debugBuild = NO;
#if DEBUG
        debugBuild = YES;
#endif
        // KT's case: an empty desktop, a recent app, three desktops, a swipe up and hold past the dip: its card waits by the left edge
        TCEModifier *m = Fresh(CGPointMake(0, -196), nil);
        NSSet *d = Drawn(m);
        check(d.count == 0, [NSString stringWithFormat:@"KT's case: the recent stage's card waiting by the left edge (11%% on the screen) and one fully off: none drawn (drawn: %@)", Names(d)]);
        check(gMSWHomeMod == m, @"  ... the modifier is the one the tracker reads (gMSWHomeMod)");
        // a desktop with windows: its stage, on the screen, is drawn; the card waiting by the edge is not
        m = Fresh(CGPointMake(0, -196), nil);
        gLayouts = @[@"the desktop's stage", @"recent stage 1"]; gFrames = @[R(40, 60, 1286, 900), R(-250, 300, 280, 210)];
        d = Drawn(m);
        check([d isEqualToSet:[NSSet setWithObject:@"the desktop's stage"]], [NSString stringWithFormat:@"windows on the desktop: its stage drawn, the card by the edge not (drawn: %@)", Names(d)]);
        // the stage the finger drags: drawn wherever it is (it shrinks and moves with the finger)
        m = Fresh(CGPointMake(0, -196), @"recent stage 1");
        d = Drawn(m);
        check([d isEqualToSet:[NSSet setWithObject:@"recent stage 1"]], [NSString stringWithFormat:@"the stage the finger drags: drawn even off the screen, the other not (drawn: %@)", Names(d)]);
        // half of it on the screen: drawn; just under half: not
        m = Fresh(CGPointMake(0, -196), nil);
        gFrames = @[R(-140, 300, 280, 210), R(-141, 300, 280, 210)];
        d = Drawn(m);
        check([d isEqualToSet:[NSSet setWithObject:@"recent stage 1"]], [NSString stringWithFormat:@"half of a card on the screen: drawn; just under half: not (drawn: %@)", Names(d)]);
        // nothing to judge (no frame, no container): drawn
        m = Fresh(CGPointMake(0, -196), nil); gContainer = CGRectZero;
        check(Drawn(m).count == 2, @"no container to judge by: drawn as Apple has it");
        m = Fresh(CGPointMake(0, -196), nil); gFrames = @[R(0, 0, 0, 0), R(-600, 300, 280, 210)];
        check([Drawn(m) isEqualToSet:[NSSet setWithObject:@"recent stage 1"]], @"a card with no frame: drawn as Apple has it (a fully-off one with a frame still not)");
        // the Mac Switcher's gestures off: Apple's
        m = Fresh(CGPointMake(0, -196), nil); gOn = NO;
        check(Drawn(m).count == 2, @"the Mac Switcher's gestures off: iPadOS's cards as Apple has them");
        // one desktop, a sideways swipe: iPadOS's previous / next app -- its neighbour slides in as Apple has it
        m = Fresh(CGPointMake(80, -10), nil); gMulti = NO;
        check(Drawn(m).count == 2, @"one desktop, a sideways swipe (iPadOS's previous / next app): its neighbours as Apple has them");
        m->_translation = CGPointMake(10, -200);
        check(Drawn(m).count == 2, @"  ... the way is decided once per gesture: a curve up later keeps it sideways");
        // one desktop, a swipe up: the cards by the edge not drawn
        m = Fresh(CGPointMake(-5, -120), nil); gMulti = NO;
        check(Drawn(m).count == 0, @"one desktop, a swipe up: none of the cards by the edge drawn");
        m->_translation = CGPointMake(300, -120);
        check(Drawn(m).count == 0, @"  ... decided up: a sideways drift later keeps it so");
        // not decided yet (under 25 pt): not drawn (decided later)
        m = Fresh(CGPointMake(3, -10), nil); gMulti = NO;
        check(Drawn(m).count == 0, @"one desktop, not 25 pt yet: the cards by the edge not drawn");
        m->_translation = CGPointMake(60, -5);
        check(Drawn(m).count == 2, @"  ... then sideways: Apple's from there on");
        // several desktops: a sideways swipe is ours (the desktops' slide): not drawn
        m = Fresh(CGPointMake(90, -5), nil); gMulti = YES;
        check(Drawn(m).count == 0, @"several desktops, a sideways swipe (the desktops' slide, ours): the cards by the edge not drawn");
        // 332 (review 329 308-F1): one desktop, a thumb's arc that goes up first: decided 'up' at 25 pt, then SpringBoard takes it for its previous /
        // next app -- its neighbour as Apple has it from then on; while SpringBoard says App Switcher or stay (the hold), still not drawn
        {
            TCEModifierFD *a = [TCEModifierFD new]; TCEModifier *f = Fresh(CGPointMake(-8, -24), nil); (void)f;
            a->_translation = CGPointMake(-8, -24); a->_inMultitasking = YES; gMulti = NO; a->_fd = 0;
            check(Drawn(a).count == 0, @"332 one desktop, an arc going up first (decided up at 25 pt), SpringBoard says stay: the cards by the edge not drawn");
            a->_translation = CGPointMake(-260, -60); a->_fd = 1;
            check(Drawn(a).count == 2, @"332 (308-F1)  ... then SpringBoard takes it for its previous app (final destination 1): its neighbours as Apple has them");
            a->_fd = 3;
            check(Drawn(a).count == 0, @"332  ... SpringBoard's App Switcher again (the hold): not drawn");
            a->_fd = 2; gMulti = YES;
            check(Drawn(a).count == 0, @"332  ... several desktops: a sideways swipe is ours whatever SpringBoard would do: not drawn");
        }
        // 332 (review 329 308-F2): the display the gesture began on decides, not the iPad's desktops (DMMSWActivateWith's rule at the lift)
        {
            m = Fresh(CGPointMake(80, -10), nil); gMulti = YES; gMSWGestureScreen = [UIScreen new]; gMSWGestureScreenAt = 999.0;
            gTVModel = [DMMSWModel new]; gTVModel->desks = [@[@1] mutableCopy];
            check(Drawn(m).count == 2, @"332 (308-F2) a sideways swipe on another display with ONE desktop there (the iPad has several): iPadOS's previous / next app, its neighbours as Apple has them");
            m = Fresh(CGPointMake(80, -10), nil); gMulti = NO; gMSWGestureScreen = [UIScreen new]; gMSWGestureScreenAt = 999.0;
            gTVModel = [DMMSWModel new]; gTVModel->desks = [@[@1, @2] mutableCopy];
            check(Drawn(m).count == 0, @"332 (308-F2) a sideways swipe on another display with two desktops there (the iPad has one): ours, the cards by the edge not drawn");
            m = Fresh(CGPointMake(80, -10), nil); gMulti = NO; gMSWGestureScreen = [UIScreen new]; gMSWGestureScreenAt = 970.0;
            gTVModel = [DMMSWModel new]; gTVModel->desks = [@[@1, @2] mutableCopy];
            check(Drawn(m).count == 2, @"332  ... that display's gesture 30 s old (not this one): the iPad's one desktop, as before");
        }
        // an opacity of 0 already: as it is
        m = Fresh(CGPointMake(0, -196), nil);
        check(DMMSWOpacityCE(m, @selector(opacityForLayoutRole:inAppLayout:atIndex:), 0, nil, 0) == 1.0, @"no app layout: Apple's opacity");
        // the debug flag: before (debug builds only)
        m = Fresh(CGPointMake(0, -196), nil); [gFlags addObject:@"/tmp/msw-ce-cards"];
        d = Drawn(m);
        if (debugBuild) check(d.count == 2, @"debug /tmp/msw-ce-cards: the cards by the edge drawn, as before 308");
        else check(d.count == 0, @"a release build does not read /tmp/msw-ce-cards");
        printf("%d checks, %d failed (%s build)\n", checks, fails, debugBuild ? "debug" : "release");
        return fails ? 1 : 0;
    }
}
