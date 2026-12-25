// Mac test of a window that moves between two displays with the Stage Manager engine (statusbar/SMDisplayMove.h, tools/test-smdisplaymove.sh):
// the shipped functions (cut out of the module by the script) run on stand-ins of SpringBoard's classes, and SpringBoard's own rule of 16.6
// (-[SBToAppsWorkspaceTransaction _willBegin]) is asked about what they wrote: to - from has to stand in one layout of the other display.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "../statusbar/SMDisplayMove.h"
#define MSBD_STAGE_MODULE_SHARED static
#define DM_FEATURE_MARK(x) (void)(gMark = @x)
static NSString *gMark = nil;
static NSMutableArray<NSString *> *gLog;
static void DMLog(NSString *s) { [gLog addObject:s]; }
static void DMSMAPIFail(NSString *what, NSString *why) { DMLog([NSString stringWithFormat:@"API %@: %@", what, why]); }
static BOOL gRefuse = NO;
static NSString *gRefuseSel = nil;
static BOOL DMSMSigOK(id o, SEL s, NSString *want, const char *what) { (void)o; (void)want; (void)what; return !(gRefuse && [NSStringFromSelector(s) isEqualToString:gRefuseSel]); }
static NSString *DMSMSigObj(void) { return @""; }
static NSString *DMSMSigBool(void) { return @""; }
static NSString *DMSMSigTime(void) { return @""; }
static NSString *DMSMSigObjLong(void) { return @""; }
static const long long kRoles[] = {1, 2, 5, 6, 7, 8, 9};
static const long long *DMSMRepairRoleList(size_t *n) { *n = 7; return kRoles; }
#if DEBUG
static int gSMSimulateWriteFail = -1;
#endif

// ---- SpringBoard's classes, as far as the functions ask them ----
@interface Win : NSObject @property (copy) NSString *uniqueIdentifier; @end
@implementation Win @end
@interface State : NSObject @property (strong) NSMutableDictionary<NSNumber *, Win *> *els; - (id)elementWithRole:(long long)r; @end
@implementation State - (id)elementWithRole:(long long)r { return self.els[@(r)]; } @end
@interface Req : NSObject @property long long source; @end
@implementation Req @end
@interface Req18 : Req @property BOOL isCrossingDisplays; @end
@implementation Req18 @end
@interface Ctx : NSObject
@property (strong) id request; @property (strong) State *previousLayoutState; @property (strong) NSMutableDictionary<NSNumber *, id> *roles;
- (void)setEntity:(id)e forLayoutRole:(long long)r; - (void)setRequestedLayoutAttributes:(id)a forEntity:(id)e;
@end
@implementation Ctx
- (void)setEntity:(id)e forLayoutRole:(long long)r { if (!self.roles) self.roles = [NSMutableDictionary dictionary]; if (e) self.roles[@(r)] = e; else [self.roles removeObjectForKey:@(r)]; }
- (void)setRequestedLayoutAttributes:(id)a forEntity:(id)e { (void)a; (void)e; }
@end
static id DMCall(id o, NSString *s) { return ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(s)); }
static BOOL DMSMIsEntity(id e) { return [e isKindOfClass:[Win class]]; }
static BOOL DMSMCtxCanWrite(id c) { return [c isKindOfClass:[Ctx class]]; }
static void DMSMCtxMarkOurs(id c) { (void)c; }
static void DMSMCtxMarkFrontmost(id c, id e) { (void)c; (void)e; }

#include CUT   // (the shipped functions)

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; if (fails < 40) { printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } } while (0)
static Win *W(NSString *u) { Win *w = [Win new]; w.uniqueIdentifier = u; return w; }
static State *S(NSArray<NSString *> *us) { State *s = [State new]; s.els = [NSMutableDictionary dictionary]; int i = 0; for (NSString *u in us) s.els[@(kRoles[i++])] = W(u); return s; }
static Ctx *C(id req, NSArray<NSString *> *before) { Ctx *c = [Ctx new]; c.request = req; c.previousLayoutState = before ? S(before) : nil; c.roles = [NSMutableDictionary dictionary]; return c; }
static Req *R16(long long src) { Req *r = [Req new]; r.source = src; return r; }
static Req18 *R18(BOOL crosses, long long src) { Req18 *r = [Req18 new]; r.isCrossingDisplays = crosses; r.source = src; return r; }
// SpringBoard's own rule: YES = the transition begins, NO = "How did you get here?".
static BOOL Lives(Ctx *c, NSSet<NSString *> *otherDisplay) {
    BOOL crosses = [c.request isKindOfClass:[Req18 class]] ? [(Req18 *)c.request isCrossingDisplays] : [(Req *)c.request source] == 62;
    if (!crosses) return YES;
    NSMutableSet *moving = [NSMutableSet set];
    for (id e in c.roles.allValues) if (DMSMIsEntity(e)) [moving addObject:[e uniqueIdentifier]];
    for (Win *w in c.previousLayoutState.els.allValues) [moving removeObject:w.uniqueIdentifier];
    return [moving isSubsetOfSet:otherDisplay];
}
static NSSet<NSString *> *Q(NSString *names) { return [NSSet setWithArray:[names componentsSeparatedByString:@" "]]; }
static NSArray *Asked(NSString *u) { NSMutableArray *a = [NSMutableArray array]; [a addObject:@[@1, W(u)]]; for (int i = 1; i < 7; i++) [a addObject:@[@(kRoles[i]), [NSNull null]]]; return a; }
static NSMutableArray<NSArray *> *Wins(NSArray<NSString *> *us) { NSMutableArray *o = [NSMutableArray array]; for (NSString *u in us) [o addObject:@[@"stage", W(u), @"attrs", u]]; return o; }
static NSArray<NSArray *> *Plan(NSArray<NSString *> *us) { NSMutableArray *o = [NSMutableArray array]; int i = 0; for (NSString *u in us) [o addObject:@[W(u), @(kRoles[i++]), @"attrs"]]; return o; }

// The join as DMSMJoinStageAsked has it, in short: which desktop windows stay with the asked one, the plan written, else SpringBoard's own.
static BOOL Join(Ctx *c, NSString *moved, NSArray<NSString *> *desk) {
    NSArray *asked = Asked(moved);
    for (NSArray *a in asked) [c setEntity:DMSMIsEntity(a[1]) ? a[1] : nil forLayoutRole:[a[0] longLongValue]];   // (as SpringBoard built it)
    NSSet<NSString *> *may = DMSMMoveMay(c, asked);
    NSMutableArray<NSArray *> *wins = Wins(desk);
    if (may && !DMSMMoveInSight(wins, may)) return NO;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSArray *w in wins) [names addObject:w[3]];
    [names addObject:moved];
    for (NSArray *a in asked) [c setEntity:nil forLayoutRole:[a[0] longLongValue]];
    if (DMSMWritePlan(c, Plan(names), nil)) return YES;
    for (NSArray *a in asked) [c setEntity:DMSMIsEntity(a[1]) ? a[1] : nil forLayoutRole:[a[0] longLongValue]];
    return NO;
}
static NSSet<NSString *> *Named(Ctx *c) { NSMutableSet *s = [NSMutableSet set]; for (id e in c.roles.allValues) if (DMSMIsEntity(e)) [s addObject:[e uniqueIdentifier]]; return s; }

int main(void) {
    @autoreleasepool {
        gLog = [NSMutableArray array];
        // 1. The rule alone.
        CHECK(DMSMMoveIs(-1, 62) && !DMSMMoveIs(-1, 61) && !DMSMMoveIs(-1, 0) && !DMSMMoveIs(-1, -1), "16: source 62 only");
        CHECK(DMSMMoveIs(1, 0) && !DMSMMoveIs(0, 62), "a request that says it itself is believed, whatever its source");
        NSArray *ab = @[@"a", @"b"], *ax = @[@"a", @"x"], *none = @[@"a", @""];
        CHECK(!DMSMMoveStray(ab, Q(@"a b c")), "all of them known");
        CHECK([DMSMMoveStray(ax, Q(@"a")) isEqualToString:@"x"], "the stranger named");
        CHECK(DMSMMoveStray(none, Q(@"a b")) != nil, "a window without an identifier is not taken for a known one");
        // 2. The report: the app alone on the other display, a desktop window of another app out of sight (the Home Screen in front).
        for (int v = 0; v < 2; v++) {
            id req = v ? (id)R18(YES, 0) : (id)R16(62);
            NSSet *tv = [NSSet setWithObject:@"a"];
            Ctx *c = C(req, @[]);
            BOOL joined = Join(c, @"a", @[@"c"]);
            CHECK(Lives(c, tv), "%s: moved to the iPad with the desktop out of sight: SpringBoard lives", v ? "18" : "16");
            CHECK(!joined && [Named(c) isEqualToSet:tv], "  the window comes alone, as SpringBoard built it");
            // the desktop in sight: the window joins it, as every other window does.
            c = C(req, @[@"c"]);
            joined = Join(c, @"a", @[@"c"]);
            CHECK(Lives(c, tv) && joined && [Named(c) isEqualToSet:Q(@"a c")], "%s: the desktop in sight: joined, SpringBoard lives", v ? "18" : "16");
            // a desktop of three, one of them in another stage: the two in sight stay, the third is left where it is.
            c = C(req, @[@"c", @"d"]);
            joined = Join(c, @"a", @[@"c", @"e", @"d"]);
            CHECK(Lives(c, tv) && joined && [Named(c) isEqualToSet:Q(@"a c d")], "%s: only the desktop's windows in sight stay with it", v ? "18" : "16");
            // the layout before could not be read: as SpringBoard built it.
            c = C(req, nil);
            joined = Join(c, @"a", @[@"c"]);
            CHECK(Lives(c, tv) && !joined, "%s: no layout to read: as SpringBoard built it", v ? "18" : "16");
            gRefuse = YES; gRefuseSel = @"uniqueIdentifier";
            c = C(req, @[@"c"]);
            joined = Join(c, @"a", @[@"c"]);
            CHECK(!joined && Lives(c, tv), "%s: identifiers that cannot be read: as SpringBoard built it", v ? "18" : "16");
            gRefuse = NO;
        }
        // 3. Any other way into the plan writer (the Mac Switcher's, a card's, the Home rule's) is stopped at the write itself.
        {
            NSArray *ca = Plan(@[@"c", @"a"]);
            Ctx *c = C(R16(62), @[]);
            (void)DMSMMoveMay(c, Asked(@"a"));
            gMark = nil;
            CHECK(!DMSMWritePlan(c, ca, nil) && c.roles.count == 0, "a plan with a stranger is refused before the first write");
            CHECK([gMark isEqualToString:@"sm-display-move-alone"] && [gLog.lastObject containsString:@"c"], "  said, with its name");
            CHECK(DMSMWritePlan(c, Plan(@[@"a"]), nil) && c.roles.count == 1, "the moved window alone can be written");
            c = C(R16(62), @[@"c"]);   // (nobody noted what was asked for: only what was in sight)
            CHECK(DMSMWritePlan(c, Plan(@[@"c"]), nil) && !DMSMWritePlan(c, ca, nil), "nothing asked for noted: only the windows in sight");
        }
        // 4. Every other request is as it was: nothing is filtered, nothing refused.
        for (int v = 0; v < 3; v++) {
            Ctx *c = C(v == 0 ? (id)R16(11) : v == 1 ? (id)R18(NO, 62) : nil, @[]);
            CHECK(DMSMMoveMay(c, Asked(@"a")) == nil, "no move between displays (%d)", v);
            BOOL joined = Join(c, @"a", @[@"c", @"d"]);
            CHECK(joined && Named(c).count == 3, "the join as before (%d)", v);
        }
        // 5. Sweep: windows of two displays, some of the desktop's out of sight; SpringBoard never ends, and what was in sight stays.
        srandom(62);
        int joins = 0, alone = 0, oldEnds = 0;
        for (int n = 0; n < 20000; n++) {
            @autoreleasepool {
                [gLog removeAllObjects];
                NSMutableArray *desk = [NSMutableArray array], *before = [NSMutableArray array];
                int nd = (int)(random() % 6);
                for (int i = 0; i < nd; i++) { NSString *u = [NSString stringWithFormat:@"w%d", i]; [desk addObject:u]; if (random() % 2) [before addObject:u]; }
                if (random() % 4 == 0) [before addObject:@"other"];
                id req = random() % 2 ? (id)R16(62) : (id)R18(YES, random() % 100);
                NSSet *tv = [NSSet setWithArray:random() % 2 ? @[@"a"] : @[@"a", @"b"]];
                Ctx *c = C(req, before);
                BOOL joined = Join(c, @"a", desk);
                CHECK(Lives(c, tv), "sweep %d: SpringBoard lives", n);
                NSMutableSet *want = [NSMutableSet setWithArray:desk]; [want intersectSet:[NSSet setWithArray:before]]; [want addObject:@"a"];
                CHECK([Named(c) isEqualToSet:want], "sweep %d: the desktop's windows in sight and the moved one", n);
                if (joined) joins++; else alone++;
                Ctx *old = C(req, before); int i = 0; for (NSString *u in desk) [old setEntity:W(u) forLayoutRole:kRoles[i++]]; [old setEntity:W(@"a") forLayoutRole:kRoles[i]];
                if (!Lives(old, tv)) oldEnds++;
            }
        }
        CHECK(joins > 4000 && alone > 2000 && oldEnds > 8000, "the sweep met both (%d joined, %d alone) and the old join ends SpringBoard in %d", joins, alone, oldEnds);
        printf("test-smdisplaymove: %d passed, %d failed (the join of before ends SpringBoard in %d of 20000)\n", passes, fails, oldEnds);
    }
    return fails ? 1 : 0;
}
