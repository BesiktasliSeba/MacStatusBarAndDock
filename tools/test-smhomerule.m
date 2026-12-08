// Mac test of the Stage Manager engine's Home rule (statusbar/SMHomeRule.h, the code StatusBar.x runs in -[SBWorkspaceApplicationSceneTransitionContext
// finalize] through SMHome.h): Home keeps the desktop's windows on screen, a full-screen window goes to the background, the rest closes up in role
// order, and everything that is not "leaving the desktop for the Home Screen" is left as SpringBoard built it. A random sweep checks the plan's
// invariants: each window role at most once, every role either kept or emptied, exactly the windowed windows kept, the newest in front, a plan
// planned again changes nothing. Run with the engine's four roles (1, 2, 5, 6) and with 16.7.7's seven (1, 2, 5-9). Also the App Switcher's
// bookkeeping (DMSMSwitcherNote) and the desktop choice (DMSMStageIsDesktop) of the 1.3.8 logic test fixes, the Home gesture's keep-still rule
// (DMSMHGKeepStill, 1.3.9).
#import <Foundation/Foundation.h>
#ifndef SMH_RULE_H   // (another copy of the rule: SMHOMERULE_H in tools/test-smhomerule.sh, e.g. the code before a fix)
#define SMH_RULE_H "../statusbar/SMHomeRule.h"
#endif
#include SMH_RULE_H

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static NSDictionary *W(NSString *ident, long long r, long long t, long long p) { return @{@"id": ident, @"r": @(r), @"t": @(t), @"p": @(p)}; }
static long long RoleOf(NSDictionary *plan, NSString *ident) { for (NSArray *k in plan[@"keep"]) if ([k[0] isEqualToString:ident]) return [k[1] longLongValue]; return -1; }
static NSSet *KeptIds(NSDictionary *plan) { NSMutableSet *s = [NSMutableSet set]; for (NSArray *k in plan[@"keep"]) [s addObject:k[0]]; return s; }

static BOOL Invariants(NSDictionary *plan, NSArray<NSDictionary *> *desk, const long long *roles, size_t n, NSString **bad) {
    NSMutableSet *used = [NSMutableSet set];
    for (NSArray *k in plan[@"keep"]) {
        long long r = [k[1] longLongValue];
        BOOL isRole = NO; for (size_t i = 0; i < n; i++) if (roles[i] == r) isRole = YES;
        if (!isRole) { *bad = [NSString stringWithFormat:@"role %lld not a window role", r]; return NO; }
        if ([used containsObject:@(r)]) { *bad = [NSString stringWithFormat:@"role %lld twice", r]; return NO; }
        [used addObject:@(r)];
    }
    for (NSNumber *r in plan[@"empty"]) {
        if ([used containsObject:r]) { *bad = [NSString stringWithFormat:@"role %@ kept and emptied", r]; return NO; }
        [used addObject:r];
    }
    if (used.count != n) { *bad = [NSString stringWithFormat:@"%lu roles covered of %zu", (unsigned long)used.count, n]; return NO; }
    BOOL primary = NO; for (NSArray *k in plan[@"keep"]) if ([k[1] longLongValue] == roles[0]) primary = YES;
    if (!primary) { *bad = @"no primary window"; return NO; }
    NSMutableSet *windowed = [NSMutableSet set], *full = [NSMutableSet set];
    long long newest = -1;
    for (NSDictionary *w in desk) {
        if ([w[@"p"] longLongValue] == 2) [full addObject:w[@"id"]];
        else { [windowed addObject:w[@"id"]]; newest = MAX(newest, [w[@"t"] longLongValue]); }
    }
    if (![KeptIds(plan) isEqualToSet:windowed]) { *bad = @"kept windows are not exactly the windowed ones"; return NO; }
    if (![[NSSet setWithArray:plan[@"away"]] isEqualToSet:full]) { *bad = @"away is not exactly the full-screen ones"; return NO; }
    long long frontT = -2; for (NSDictionary *w in desk) if ([w[@"id"] isEqualToString:plan[@"front"]]) frontT = [w[@"t"] longLongValue];
    if (frontT != newest) { *bad = [NSString stringWithFormat:@"front t %lld, newest %lld", frontT, newest]; return NO; }
    if ([plan[@"atHome"] boolValue] != (full.count == 0)) { *bad = @"atHome wrong"; return NO; }
    return YES;
}

static void Suite(const long long *roles, size_t n) {
    @autoreleasepool {
        printf("-- %zu window roles\n", n);
        NSString *why = nil;
        NSArray *desk = @[W(@"sceneID:com.apple.mobiletimer-default", roles[0], 10, 0), W(@"sceneID:com.apple.Preferences-default", roles[1], 12, 0),
                          W(@"sceneID:com.apple.Maps-default", roles[2], 11, 0)];
        // 1. Home from the desktop (application mode, its stage on screen): every window stays in its own role, the rest of the roles emptied, the
        //    newest in front, nothing leaves (the person is on the Home Screen already: its own Home press applies).
        NSDictionary *p = DMSMHomePlan(desk, roles, n, 0, 1, 3, YES, &why);
        CHECK(p != nil, "windows stay (%s)", why.UTF8String);
        CHECK(RoleOf(p, @"sceneID:com.apple.mobiletimer-default") == roles[0] && RoleOf(p, @"sceneID:com.apple.Preferences-default") == roles[1]
              && RoleOf(p, @"sceneID:com.apple.Maps-default") == roles[2], "each keeps its own role");
        CHECK([p[@"empty"] count] == n - 3, "the other %zu roles emptied (%lu)", n - 3, (unsigned long)[p[@"empty"] count]);
        CHECK([p[@"front"] isEqualToString:@"sceneID:com.apple.Preferences-default"], "the newest (Settings, t 12) in front");
        CHECK([p[@"atHome"] boolValue] && [p[@"away"] count] == 0, "nothing leaves, at Home");
        CHECK([why containsString:@"own roles"], "said: %s", why.UTF8String);
        //    requested environment 0 (none) is the same; the Home button's context asks for none.
        CHECK(DMSMHomePlan(desk, roles, n, 0, 0, 3, YES, &why) != nil, "requested environment 0 too");

        // 2. Everything that is not leaving the desktop for the Home Screen: left as SpringBoard built it.
        struct { int f; const char *name; } leave[] = {
            {DMSMHomeOurs, "our own"}, {DMSMHomeRealHome, "real Home"}, {DMSMHomeNotMain, "another display"}, {DMSMHomeBackground, "background"},
            {DMSMHomeLocked, "locked"}, {DMSMHomeRemoval, "removal"}, {DMSMHomeNotHome, "not the Home Screen"}, {DMSMHomeRolesSet, "roles set"},
        };
        for (size_t i = 0; i < sizeof leave / sizeof leave[0]; i++) {
            why = nil;
            CHECK(DMSMHomePlan(desk, roles, n, leave[i].f, 1, 3, YES, &why) == nil && why.length, "%s: left (%s)", leave[i].name, why.UTF8String);
            CHECK(DMSMHomePlan(desk, roles, n, leave[i].f | DMSMHomeSwitcherDesk, 1, 2, NO, &why) == nil, "%s from the switcher: left", leave[i].name);
        }
        CHECK(DMSMHomePlan(desk, roles, n, 0, 2, 3, YES, &why) == nil, "asks for the App Switcher: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, n, 0, 3, 3, YES, &why) == nil, "asks for an app: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, n, 0, 1, 1, NO, &why) == nil && [why containsString:@"already"], "from the Home Screen: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, n, 0, 1, 0, NO, &why) == nil, "start not known: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, n, 0, 1, 3, NO, &why) == nil, "a stage on screen that is not the desktop: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(@[], roles, n, 0, 1, 3, YES, &why) == nil, "empty desktop: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, 1, 0, 1, 3, YES, &why) == nil, "no roles: left");

        // 3. From the App Switcher: back to the desktop only when the switcher was opened from it.
        CHECK(DMSMHomePlan(desk, roles, n, 0, 1, 2, NO, &why) == nil && [why containsString:@"App Switcher"], "switcher not from the desktop: Home (%s)", why.UTF8String);
        p = DMSMHomePlan(desk, roles, n, DMSMHomeSwitcherDesk, 1, 2, NO, &why);
        CHECK(p && [p[@"keep"] count] == 3 && [p[@"atHome"] boolValue], "switcher opened from the desktop: back to its windows (%s)", why.UTF8String);

        // 4. A full-screen window in the primary role with windows behind it (Aerial's rule): it goes to the background, the others stay and close
        //    up in role order -- a stage always has its primary window; not "at Home" (the full-screen app was what showed).
        NSArray *withFull = @[W(@"full", roles[0], 20, 2), W(@"a", roles[1], 5, 0), W(@"b", roles[2], 7, 0)];
        p = DMSMHomePlan(withFull, roles, n, 0, 1, 3, YES, &why);
        CHECK(p != nil, "full screen + windows (%s)", why.UTF8String);
        CHECK([p[@"away"] isEqualToArray:@[@"full"]] && ![p[@"atHome"] boolValue], "the full-screen window leaves, not at Home");
        CHECK(RoleOf(p, @"a") == roles[0] && RoleOf(p, @"b") == roles[1] && RoleOf(p, @"full") == -1, "the rest close up: a %lld, b %lld", RoleOf(p, @"a"), RoleOf(p, @"b"));
        CHECK([p[@"front"] isEqualToString:@"b"], "the newest window left (b) in front");
        CHECK([p[@"empty"] count] == n - 2, "the roles left emptied");
        //    The full-screen window in a later role: the others keep the order of their roles.
        p = DMSMHomePlan(@[W(@"a", roles[0], 5, 0), W(@"full", roles[1], 20, 2), W(@"b", roles[2], 7, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && RoleOf(p, @"a") == roles[0] && RoleOf(p, @"b") == roles[1], "full screen in the side role: a %lld, b %lld", RoleOf(p, @"a"), RoleOf(p, @"b"));
        //    Only a full-screen window: Home as Apple has it.
        CHECK(DMSMHomePlan(@[W(@"full", roles[0], 20, 2)], roles, n, 0, 1, 3, YES, &why) == nil && [why containsString:@"full-screen"], "only full screen: Home (%s)", why.UTF8String);
        //    Two full-screen windows and one window (never ours to make, but read whole): both leave.
        p = DMSMHomePlan(@[W(@"f1", roles[0], 3, 2), W(@"f2", roles[1], 4, 2), W(@"w", roles[2], 1, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && [p[@"away"] count] == 2 && RoleOf(p, @"w") == roles[0], "two full-screen windows leave, the window takes the primary role");

        // 5. Two windows of one app (two scenes -- 1.3.6 logic test M-2: the engine told windows apart by app): both stay.
        p = DMSMHomePlan(@[W(@"sceneID:com.apple.freeform-default", roles[0], 1, 0), W(@"sceneID:com.apple.freeform-1A2B", roles[1], 2, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && [p[@"keep"] count] == 2, "two windows of one app both stay");

        // 6. What can't be read whole: left.
        CHECK(DMSMHomePlan(@[W(@"x", roles[0], 1, 0), W(@"x", roles[1], 2, 0)], roles, n, 0, 1, 3, YES, &why) == nil, "a window listed twice: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(@[@{@"id": @"x", @"r": @(roles[0])}], roles, n, 0, 1, 3, YES, &why) == nil, "a window not read whole: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(@[@{@"r": @(roles[0]), @"t": @1, @"p": @0}], roles, n, 0, 1, 3, YES, &why) == nil, "a window without an identifier: left");
        NSMutableArray *tooMany = [NSMutableArray array];
        for (size_t i = 0; i <= n; i++) [tooMany addObject:W([NSString stringWithFormat:@"w%zu", i], roles[i % n], (long long)i, 0)];
        CHECK(DMSMHomePlan(tooMany, roles, n, 0, 1, 3, YES, &why) == nil, "more windows than roles: left (%s)", why.UTF8String);

        // 7. Roles: own roles kept when they are window roles, once each, with the primary (a gap is fine); otherwise closed up.
        p = DMSMHomePlan(@[W(@"a", roles[0], 1, 0), W(@"c", roles[2], 2, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && RoleOf(p, @"a") == roles[0] && RoleOf(p, @"c") == roles[2], "a gap in the roles is kept (no window moves)");
        p = DMSMHomePlan(@[W(@"b", roles[1], 1, 0), W(@"c", roles[2], 2, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && RoleOf(p, @"b") == roles[0] && RoleOf(p, @"c") == roles[1], "no primary: closed up (%lld, %lld)", RoleOf(p, @"b"), RoleOf(p, @"c"));
        p = DMSMHomePlan(@[W(@"a", roles[0], 1, 0), W(@"odd", 3, 2, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && RoleOf(p, @"odd") == roles[1], "a non-window role (3): closed up (%lld)", RoleOf(p, @"odd"));
        p = DMSMHomePlan(@[W(@"a", roles[0], 1, 0), W(@"b", roles[0], 2, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK(p && RoleOf(p, @"a") == roles[0] && RoleOf(p, @"b") == roles[1], "one role twice: closed up");
        //    Front: a tie goes to the lower role.
        p = DMSMHomePlan(@[W(@"a", roles[0], 5, 0), W(@"b", roles[1], 5, 0)], roles, n, 0, 1, 3, YES, &why);
        CHECK([p[@"front"] isEqualToString:@"a"], "a tie in time: the lower role in front");

        // 7b. Home Minimizes Windows (DMSMHomeHide, 1.7.9): every Home the rule would keep the windows for takes them with it instead -- every
        //     window of the desktop, the full-screen ones too, nothing written (no keep, no roles) --; whatever it leaves as SpringBoard built it
        //     stays so.
        p = DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 3, YES, &why);
        NSArray *deskIds = @[@"sceneID:com.apple.mobiletimer-default", @"sceneID:com.apple.Preferences-default", @"sceneID:com.apple.Maps-default"];
        CHECK(p && [p[@"hide"] isEqualToArray:deskIds] && !p[@"keep"] && !p[@"empty"] && !p[@"front"], "hide: the desktop's windows go with Home, in its order, nothing kept (%s)", why.UTF8String);
        CHECK([why containsString:@"Home Minimizes Windows"], "hide: said (%s)", why.UTF8String);
        p = DMSMHomePlan(withFull, roles, n, DMSMHomeHide, 1, 3, YES, &why);
        CHECK(p && [p[@"hide"] count] == 3 && [p[@"hide"] containsObject:@"full"], "hide: a full-screen window and its windows all go");
        p = DMSMHomePlan(desk, roles, n, DMSMHomeHide | DMSMHomeSwitcherDesk, 1, 2, NO, &why);
        CHECK(p && [p[@"hide"] count] == 3, "hide: Home from the App Switcher opened from the desktop takes its windows too");
        CHECK(DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 2, NO, &why) == nil, "hide: a switcher not opened from the desktop: left (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(@[W(@"full", roles[0], 20, 2)], roles, n, DMSMHomeHide, 1, 3, YES, &why) == nil && [why isEqualToString:kDMSMHomeOnlyFullScreen], "hide: only a full-screen window: Home as Apple has it, as without (%s)", why.UTF8String);
        CHECK(DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 1, NO, &why) == nil, "hide: already on the Home Screen: left");
        CHECK(DMSMHomePlan(desk, roles, n, DMSMHomeHide, 2, 3, YES, &why) == nil, "hide: asks for the App Switcher: left");
        for (size_t i = 0; i < sizeof leave / sizeof leave[0]; i++)
            CHECK(DMSMHomePlan(desk, roles, n, leave[i].f | DMSMHomeHide, 1, 3, YES, &why) == nil, "hide, %s: left as SpringBoard built it", leave[i].name);
        CHECK(DMSMHomePlan(@[W(@"x", roles[0], 1, 0), W(@"x", roles[1], 2, 0)], roles, n, DMSMHomeHide, 1, 3, YES, &why) == nil, "hide: a window listed twice: left");

        // 7c. Pinned windows stay over the Home Screen when Home Minimizes Windows runs (1.8.9.6, DMSMHomePlanPinned):
#if MSBD_PIN_HOME_SHIPPED
        {
            // (a) Empty / nil pinned set -> exact 1.8.9.5 hide plan
            NSDictionary *p0 = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, [NSSet set], &why);
            NSDictionary *pBase = DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 3, YES, NULL);
            CHECK([p0 isEqualToDictionary:pBase], "pinHome: empty pinned set matches 1.8.9.5 hide plan byte-for-byte");

            // (b) Primary pinned + two unpinned: primary stays in roles[0], unpinned in hide, front omitted (keyboard to Home Screen)
            NSSet *pin0 = [NSSet setWithObject:@"sceneID:com.apple.mobiletimer-default"];
            p = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, pin0, &why);
            NSArray *wantHide0 = @[@"sceneID:com.apple.Preferences-default", @"sceneID:com.apple.Maps-default"];
            CHECK(p && [p[@"keep"] count] == 1 && RoleOf(p, @"sceneID:com.apple.mobiletimer-default") == roles[0]
                  && [p[@"hide"] isEqualToArray:wantHide0] && [p[@"empty"] count] == n - 1 && !p[@"front"] && [p[@"atHome"] boolValue],
                  "pinHome: pinned primary stays in roles[0], unpinned in hide, front nil (%s)", why.UTF8String);
            CHECK(!DMSMHomePressesAtHome(p, 3, NO) && DMSMHomePressesAtHome(p, 3, YES),
                  "pinHome: mixed keep+hide presses Home Screen only for an open folder looked at behind the windows");

            // (c) Non-primary window pinned (roles[2]): roles close up so pinned takes primary roles[0] (no blank primary slot)
            NSSet *pin2 = [NSSet setWithObject:@"sceneID:com.apple.Maps-default"];
            p = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, pin2, &why);
            NSArray *wantHide2 = @[@"sceneID:com.apple.mobiletimer-default", @"sceneID:com.apple.Preferences-default"];
            CHECK(p && [p[@"keep"] count] == 1 && RoleOf(p, @"sceneID:com.apple.Maps-default") == roles[0]
                  && [p[@"hide"] isEqualToArray:wantHide2] && [p[@"empty"] count] == n - 1 && !p[@"front"],
                  "pinHome: non-primary pinned closes up into primary roles[0] (%s)", why.UTF8String);

            // (d) Two non-primary pinned windows: close up in role order into roles[0], roles[1]
            NSSet *pin12 = [NSSet setWithArray:@[@"sceneID:com.apple.Preferences-default", @"sceneID:com.apple.Maps-default"]];
            p = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, pin12, &why);
            CHECK(p && [p[@"keep"] count] == 2 && RoleOf(p, @"sceneID:com.apple.Preferences-default") == roles[0]
                  && RoleOf(p, @"sceneID:com.apple.Maps-default") == roles[1]
                  && [p[@"hide"] isEqualToArray:@[@"sceneID:com.apple.mobiletimer-default"]] && !p[@"front"],
                  "pinHome: two non-primary pinned windows close up in role order");

            // (d2) Primary + third pinned while middle unpinned leaves: closes up gap into roles[0], roles[1]
            NSSet *pin02 = [NSSet setWithArray:@[@"sceneID:com.apple.mobiletimer-default", @"sceneID:com.apple.Maps-default"]];
            p = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, pin02, &why);
            CHECK(p && [p[@"keep"] count] == 2 && RoleOf(p, @"sceneID:com.apple.mobiletimer-default") == roles[0]
                  && RoleOf(p, @"sceneID:com.apple.Maps-default") == roles[1]
                  && [p[@"hide"] isEqualToArray:@[@"sceneID:com.apple.Preferences-default"]] && !p[@"front"],
                  "pinHome: primary + third pinned closes up gap when middle unpinned leaves");

            // (e) Every window on desktop pinned: own roles preserved (gap kept), no hide key, Home Screen gets its own press
            NSArray *gapDesk = @[W(@"pA", roles[0], 4, 0), W(@"pC", roles[2], 9, 0)];
            p = DMSMHomePlanPinned(gapDesk, roles, n, DMSMHomeHide, 1, 3, YES, [NSSet setWithArray:@[@"pA", @"pC"]], &why);
            CHECK(p && RoleOf(p, @"pA") == roles[0] && RoleOf(p, @"pC") == roles[2] && !p[@"hide"] && !p[@"front"] && [p[@"atHome"] boolValue],
                  "pinHome: all-pinned desktop keeps own roles without moving, hide omitted (%s)", why.UTF8String);
            CHECK(DMSMHomePressesAtHome(p, 3, NO) && DMSMHomePressesAtHome(p, 3, YES),
                  "pinHome: Home again with only pinned windows on screen gives the Home Screen its own press");

            // (f) Full-screen window + pinned window: full-screen goes in hide, pinned closes up to roles[0], not atHome
            NSArray *wantHideF = @[@"full", @"a"];
            p = DMSMHomePlanPinned(withFull, roles, n, DMSMHomeHide, 1, 3, YES, [NSSet setWithObject:@"b"], &why);
            CHECK(p && [p[@"keep"] count] == 1 && RoleOf(p, @"b") == roles[0]
                  && [p[@"hide"] isEqualToArray:wantHideF] && ![p[@"atHome"] boolValue] && !DMSMHomePressesAtHome(p, 3, YES),
                  "pinHome: full-screen + unpinned leave in hide, pinned closes up to roles[0], not atHome");

            // (g) Random sweep of DMSMHomePlanPinned with DMSMHomeHide
            for (int pi = 0; pi < 2500; pi++) {
                size_t cnt = 1 + (size_t)(drand48() * n);
                NSMutableArray *d = [NSMutableArray array];
                NSMutableSet *pins = [NSMutableSet set];
                BOOL anyPinWin = NO, anyWin = NO;
                for (size_t i = 0; i < cnt; i++) {
                    NSString *wid = [NSString stringWithFormat:@"pw%zu", i];
                    long long pol = drand48() < 0.15 ? 2 : 0;
                    if (pol != 2) {
                        anyWin = YES;
                        if (drand48() < 0.5) { [pins addObject:wid]; anyPinWin = YES; }
                    }
                    [d addObject:W(wid, roles[i % n], (long long)i, pol)];
                }
                NSDictionary *pp = DMSMHomePlanPinned(d, roles, n, DMSMHomeHide, 1, 3, YES, pins, &why);
                if (!anyWin) { CHECK(pp == nil, "pinHome sweep %d: full-screen only must be nil", pi); continue; }
                if (!anyPinWin) { CHECK(pp[@"hide"] && !pp[@"keep"], "pinHome sweep %d: 0 pinned must return pure hide", pi); continue; }
                CHECK(pp[@"keep"] && !pp[@"front"], "pinHome sweep %d: keep present and front nil", pi);
                BOOL hasPri = NO;
                NSMutableSet *cov = [NSMutableSet set];
                for (NSArray *kr in pp[@"keep"]) {
                    if ([kr[1] longLongValue] == roles[0]) hasPri = YES;
                    [cov addObject:kr[1]];
                }
                for (NSNumber *er in pp[@"empty"]) [cov addObject:er];
                CHECK(hasPri && cov.count == n, "pinHome sweep %d: primary filled and all %zu roles covered", pi, n);
            }
        }
#else
        {
            NSSet *pin0 = [NSSet setWithObject:@"sceneID:com.apple.mobiletimer-default"];
            NSDictionary *pHeld = DMSMHomePlanPinned(desk, roles, n, DMSMHomeHide, 1, 3, YES, pin0, &why);
            NSDictionary *pBase = DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 3, YES, NULL);
            CHECK([pHeld isEqualToDictionary:pBase], "pinHome hold=0: DMSMHomePlanPinned equals 1.8.9.5 hide plan");
        }
#endif

        // 8. Random sweep.
        srand48(1677 + (long)n);
        int sweeps = 0;
        for (int iter = 0; iter < 20000; iter++) {
            size_t count = 1 + (size_t)(drand48() * n);
            NSMutableArray *rolesLeft = [NSMutableArray array]; for (size_t i = 0; i < n; i++) [rolesLeft addObject:@(roles[i])];
            NSMutableArray *d = [NSMutableArray array];
            BOOL anyWindowed = NO;
            for (size_t i = 0; i < count; i++) {
                long long r;
                if (drand48() < 0.9 && rolesLeft.count) { NSUInteger k = (NSUInteger)(drand48() * rolesLeft.count); r = [rolesLeft[k] longLongValue]; [rolesLeft removeObjectAtIndex:k]; }
                else r = (long long)(drand48() * 12);   // (a stray role now and then)
                long long pol = drand48() < 0.15 ? 2 : (drand48() < 0.5 ? 0 : 1);
                if (pol != 2) anyWindowed = YES;
                [d addObject:W([NSString stringWithFormat:@"w%zu", i], r, (long long)(drand48() * 50), pol)];
            }
            NSDictionary *pl = DMSMHomePlan(d, roles, n, drand48() < 0.5 ? 0 : DMSMHomeSwitcherDesk, drand48() < 0.5 ? 0 : 1, 3, YES, &why);
            {   // (Home Minimizes Windows: every window of a desktop with a window goes, whatever its roles; a full-screen one alone is left)
                NSDictionary *ph = DMSMHomePlan(d, roles, n, DMSMHomeHide, 1, 3, YES, &why);
                NSMutableArray *ids = [NSMutableArray array]; for (NSDictionary *w in d) [ids addObject:w[@"id"]];
                CHECK(anyWindowed ? [ph[@"hide"] isEqualToArray:ids] : ph == nil, "sweep %d: hide takes exactly the desktop's windows (%s)", iter, why.UTF8String);
            }
            if (!anyWindowed) { CHECK(pl == nil, "sweep %d: only full screen must be left", iter); continue; }
            NSString *bad = nil;
            if (!pl) { CHECK(NO, "sweep %d: no plan (%s)", iter, why.UTF8String); continue; }
            BOOL ok = Invariants(pl, d, roles, n, &bad);
            CHECK(ok, "sweep %d: %s", iter, bad.UTF8String);
            if (!ok) continue;
            // planned again (the result as the desktop, nothing full screen any more): the same roles
            NSMutableArray *again = [NSMutableArray array];
            for (NSArray *k in pl[@"keep"]) { long long t = 0; for (NSDictionary *w in d) if ([w[@"id"] isEqualToString:k[0]]) t = [w[@"t"] longLongValue]; [again addObject:W(k[0], [k[1] longLongValue], t, 0)]; }
            NSDictionary *pl2 = DMSMHomePlan(again, roles, n, 0, 1, 3, YES, &why);
            BOOL same = pl2 != nil;
            for (NSArray *k in pl[@"keep"]) if (RoleOf(pl2, k[0]) != [k[1] longLongValue]) same = NO;
            CHECK(same, "sweep %d: planned again, the roles change", iter);
            sweeps++;
        }
        printf("   sweep: %d plans checked\n", sweeps);
    }
}

// The App Switcher's bookkeeping (DMSMSwitcherNote), by where SpringBoard went: every result / start / window combination against a table written
// out by hand, then the sequences seen on the iPad 2 (1.3.8 logic test H-1).
static void SwitcherNote(void) {
    const long long envs[] = {0, 1, 2, 3, 4};
    for (int i = 0; i < 5; i++) for (int j = 0; j < 5; j++) for (int w = 0; w < 2; w++) {
        long long res = envs[i], prev = envs[j];
        int want;
        if (res == 2) want = prev == 2 ? 0 : ((prev == 3 && w) ? 1 : -1);
        else if (res == 0) want = 0;
        else want = -1;
        for (NSString *label in @[@"FinalFluidSwitcherGestureAction", @"DismissSwitcherNoninteractive", @"SBSwitcherControllerEventLabelFollowupRotation-0", @"ActivateSpringBoard", @"SBFluidSwitcherGestureX", @"sbfluidswitchergesture", @""]) {
            int got = DMSMSwitcherNote(res, prev, (BOOL)w, label);
            CHECK(got == want, "switcher note: went to %lld from %lld (window %d, %s): %d, want %d", res, prev, w, label.UTF8String, got, want);
        }
        CHECK(DMSMSwitcherNote(res, prev, (BOOL)w, nil) == want, "switcher note: no label (%lld from %lld, window %d) as before", res, prev, w);
        CHECK(DMSMSwitcherNote(res, prev, (BOOL)w, @"SBFluidSwitcherGesture") == 0, "switcher note: a switcher gesture's first transition (%lld from %lld, window %d) keeps what is remembered", res, prev, w);
    }
    // sequences: 1 = remembered desk, applied as SMHome.h DMSMHomeNoteResult does
    struct { const char *name; long long steps[6][3]; int n; BOOL window; BOOL want; } seq[] = {   // (step: result, start, provisional)
        {"gesture into the switcher, then its follow-ups (FollowupRotation: no environment asked, still the switcher)", {{2, 3}, {2, 2}, {2, 2}}, 3, YES, YES},
        {"switcher toggle from the desktop", {{2, 3}}, 1, YES, YES},
        {"switcher from the desktop, then a card (application mode)", {{2, 3}, {3, 2}}, 2, YES, NO},
        {"switcher from the desktop, back to the desktop by the Home button inside it", {{2, 3}, {2, 2}, {3, 2}}, 3, YES, NO},
        {"switcher from the Home Screen", {{2, 1}, {2, 2}}, 2, YES, NO},
        {"switcher from a lone full-screen app (no window)", {{2, 3}, {2, 2}}, 2, NO, NO},
        {"switcher from the desktop, a result not readable in between", {{2, 3}, {0, 2}, {2, 2}}, 3, YES, YES},
        {"switcher from the desktop, then the Home Screen (the Home rule read it first), then a new switcher from Home", {{2, 3}, {1, 2}, {2, 1}}, 3, YES, NO},
        // (1.3.9 device pass: a swipe up inside the App Switcher -- SpringBoard's gesture transaction starts with a transition of its own, "3 from 2",
        //  label SBFluidSwitcherGesture; the Home the swipe ends in still starts from the App Switcher and must find the desktop remembered)
        {"switcher from the desktop, then a swipe up inside it (the gesture's first transition)", {{2, 3}, {3, 2, 1}}, 2, YES, YES},
        {"switcher from the desktop, a swipe inside it that ends on a card (application mode)", {{2, 3}, {3, 2, 1}, {3, 2}}, 3, YES, NO},
        {"Home gesture from the desktop: its first transition, then into the switcher", {{3, 3, 1}, {2, 3}}, 2, YES, YES},
    };
    for (size_t k = 0; k < sizeof seq / sizeof seq[0]; k++) {
        BOOL desk = NO;
        for (int st = 0; st < seq[k].n; st++) {
            int note = DMSMSwitcherNote(seq[k].steps[st][0], seq[k].steps[st][1], seq[k].window, seq[k].steps[st][2] ? @"SBFluidSwitcherGesture" : @"FinalFluidSwitcherGestureAction");
            if (note > 0) desk = YES; else if (note < 0) desk = NO;
        }
        CHECK(desk == seq[k].want, "switcher sequence: %s -> desk %d, want %d", seq[k].name, desk, seq[k].want);
    }
}

// The Home gesture's keep-still rule (DMSMHGKeepStill, 1.3.9): exhaustive over its yes/no inputs, the 0.3 s hold threshold at 60 and 120 frames a
// second (and an unknown rate), and the sideways test (|x| > |y| releases; equal or more vertical keeps).
static void HGKeepStill(void) {
    for (int o = 0; o < 2; o++) for (int sel = 0; sel < 2; sel++) for (int d = 0; d < 2; d++) {
        BOOL want = o && sel && d;
        CHECK(DMSMHGKeepStill((BOOL)o, (BOOL)sel, (BOOL)d, 0, 60, 1) == want, "keep still: over %d, selected %d, the desktop %d -> %d", o, sel, d, want);
    }
    CHECK(DMSMHGKeepStill(YES, YES, YES, 18, 60, 1), "60 fps: 18 hold frames (0.3 s) still keeps");
    CHECK(!DMSMHGKeepStill(YES, YES, YES, 19, 60, 1), "60 fps: 19 hold frames releases (the App Switcher)");
    CHECK(DMSMHGKeepStill(YES, YES, YES, 36, 120, 1) && !DMSMHGKeepStill(YES, YES, YES, 37, 120, 1), "120 fps: 36 keeps, 37 releases");
    CHECK(DMSMHGKeepStill(YES, YES, YES, 18, 0, 1) && !DMSMHGKeepStill(YES, YES, YES, 19, -1, 1), "an unknown frame rate counts as 60");
    CHECK(DMSMHGKeepStill(YES, YES, YES, -5, 60, 1), "a negative count (never seen) keeps");
    CHECK(DMSMHGKeepStill(YES, YES, YES, 0, 60, 0), "no way decided yet keeps");
    CHECK(DMSMHGKeepStill(YES, YES, YES, 0, 60, 1), "up keeps");
    CHECK(!DMSMHGKeepStill(YES, YES, YES, 0, 60, 2), "sideways along the bottom: Apple's");
    // (the way: decided once, after 25 pt of travel, and kept -- 1.4)
    CHECK(DMSMHGSwipeWay(0, 0, 0) == 0 && DMSMHGSwipeWay(15, -15, 0) == 0 && DMSMHGSwipeWay(-24.9, 0, 0) == 0, "under 25 pt: not decided");
    CHECK(DMSMHGSwipeWay(0, -25, 0) == 1 && DMSMHGSwipeWay(0, 120, 0) == 1, "up (or back down) from 25 pt");
    CHECK(DMSMHGSwipeWay(25, 0, 0) == 2 && DMSMHGSwipeWay(-300, -10, 0) == 2 && DMSMHGSwipeWay(41, -40, 0) == 2, "sideways (|x| > |y|) from 25 pt");
    CHECK(DMSMHGSwipeWay(40, -40, 0) == 1 && DMSMHGSwipeWay(-39, -40, 0) == 1, "diagonal, the vertical part as large or larger: up");
    CHECK(DMSMHGSwipeWay(-300, -10, 1) == 1 && DMSMHGSwipeWay(0, -400, 2) == 2, "a decided way stays, however the swipe curves");
    CHECK(DMSMHGSwipeWay(NAN, -100, 0) == 0 && DMSMHGSwipeWay(50, INFINITY, 0) == 1, "not a number: not decided; an infinite vertical part: up");
    {   // a curved swipe: up first, then far to the side -- kept still all the way (per frame it jumped to Apple's once |x| > |y|)
        int way = 0; BOOL jumped = NO;
        for (int i = 0; i <= 60; i++) {
            double ty = -10.0 * i, tx = i < 20 ? 0.0 : 30.0 * (i - 20);
            way = DMSMHGSwipeWay(tx, ty, way);
            if (!DMSMHGKeepStill(YES, YES, YES, 0, 60, way)) jumped = YES;
        }
        CHECK(way == 1 && !jumped, "a swipe that starts up and curves sideways keeps the windows still all the way");
        way = 0; BOOL kept = NO;
        for (int i = 0; i <= 60; i++) {
            double tx = 12.0 * i, ty = i < 10 ? 0.0 : -20.0 * (i - 10);
            way = DMSMHGSwipeWay(tx, ty, way);
            if (way && DMSMHGKeepStill(YES, YES, YES, 0, 60, way)) kept = YES;
        }
        CHECK(way == 2 && !kept, "a swipe that starts sideways and curves up stays Apple's all the way");
    }
}

// The desktop choice (DMSMStageIsDesktop): exhaustive over its inputs, and the cases of 1.3.8 logic test H-3.
// Edges the external tester's mutants found untested (1.3.8 RC1: E1, R1, P2): a negative requested environment, a single window role, a sizing policy
// above full screen's 2 (none exists today: such a window is kept as a window -- the safe side).
static void RuleEdges(void) {
    NSString *why = nil;
    const long long one[] = {1};
    const long long four[] = {1, 2, 5, 6};
    NSArray *desk = @[W(@"a", 1, 1, 0), W(@"b", 2, 2, 0)];
    CHECK(DMSMHomePlan(desk, four, 4, 0, -1, 3, YES, &why) == nil, "E1: requested environment -1 is left (%s)", why.UTF8String);
    CHECK(DMSMHomePlan(@[W(@"a", 1, 1, 0)], one, 1, 0, 1, 3, YES, &why) == nil && [why containsString:@"roles"], "R1: one window role only is left (%s)", why.UTF8String);
    NSDictionary *p = DMSMHomePlan(@[W(@"a", 1, 1, 0), W(@"odd", 2, 2, 3)], four, 4, 0, 1, 3, YES, &why);
    CHECK(p && [p[@"away"] count] == 0 && RoleOf(p, @"odd") == 2, "P2: sizing policy 3 stays a window");
}

static void StageIsDesktop(void) {
    for (int shown = 0; shown < 4; shown++) for (int w = 0; w < 2; w++) for (int on = 0; on < 2; on++) for (int asked = 0; asked < 2; asked++) {
        BOOL want = shown > 0 && (w || on || asked);
        CHECK(DMSMStageIsDesktop((NSUInteger)shown, (BOOL)w, (BOOL)on, (BOOL)asked) == want, "desktop choice: shown %d window %d on screen %d asked %d", shown, w, on, asked);
    }
    CHECK(!DMSMStageIsDesktop(1, NO, NO, NO), "H-3: a lone full-screen app sent Home is not the desktop (the next app opened, the restore)");
    CHECK(DMSMStageIsDesktop(1, NO, YES, NO), "a full-screen app on screen is joined over");
    CHECK(DMSMStageIsDesktop(1, NO, NO, YES), "a full-screen app asked for itself (its Dock icon, its card) is shown as it is");
    CHECK(DMSMStageIsDesktop(3, YES, NO, NO), "a desktop of windows not on screen (the Home Screen in front) is the desktop");
    CHECK(DMSMStageIsDesktop(2, YES, NO, NO), "windows with a full-screen one among them are a desktop");
    CHECK(!DMSMStageIsDesktop(0, YES, YES, YES), "no window that is not minimized: never the desktop");
}

// The desktop the App Switcher was opened from, after windows were closed in it (DMSMSwitcherDeskStage; A12Z 18.5, 1.7.1: Desktop 2 = Tips +
// Calculator, Calculator's card swiped up, a tap beside the cards went Home and Tips left the screen).
static void SwitcherDeskStage(void) {
    NSSet *ab = [NSSet setWithArray:@[@"tips", @"calc"]], *a = [NSSet setWithObject:@"tips"], *c = [NSSet setWithObject:@"clock"];
    NSSet *live = [NSSet setWithArray:@[@"tips", @"clock"]];
    CHECK(DMSMSwitcherDeskStage(ab, @[c, ab], [NSSet setWithArray:@[@"tips", @"calc", @"clock"]]) == 1, "the desktop as it was opened: its stage");
    CHECK(DMSMSwitcherDeskStage(ab, @[a, c], live) == 0, "Calculator closed in the App Switcher: the stage with Tips is the desktop");
    CHECK(DMSMSwitcherDeskStage(ab, @[c, a], live) == 1, "not the most recent stage: found where it is");
    CHECK(DMSMSwitcherDeskStage(ab, @[a, [NSSet setWithArray:@[@"calc", @"clock"]]], [NSSet setWithArray:@[@"tips", @"calc", @"clock"]]) == NSNotFound,
          "a remembered window in another stage now (not closed): not the desktop");
    CHECK(DMSMSwitcherDeskStage(ab, @[c], [NSSet setWithObject:@"clock"]) == NSNotFound, "every remembered window closed: no desktop");
    CHECK(DMSMSwitcherDeskStage([NSSet set], @[a], live) == NSNotFound && DMSMSwitcherDeskStage(nil, @[a], live) == NSNotFound, "nothing remembered");
    CHECK(DMSMSwitcherDeskStage([NSSet setWithArray:@[@"a", @"b", @"c"]], @[[NSSet setWithObject:@"d"], [NSSet setWithObject:@"a"]], [NSSet setWithArray:@[@"a", @"d"]]) == 1,
          "two of three closed: the one left");
    CHECK(DMSMSwitcherDeskStage(ab, @[c, a], [NSSet setWithArray:@[@"tips", @"calc", @"clock"]]) == NSNotFound,
          "a window still alive on another display: the stage with Tips alone is not the desktop");
    CHECK(DMSMSwitcherDeskStage(ab, @[a], nil) == NSNotFound && DMSMSwitcherDeskStage(ab, @[ab], nil) == 0, "no live set: the exact match only, as before 1.7.1");
}

// The Home Screen's own Home press after a Home (1.8.7.5, audit L43 of 1.8.7.2): with Home Minimizes Windows the windows go with Home, and a folder
// the person was looking at behind them closes with that one Home too (its own press, as with the other engines and with the switch off); with
// nothing of the Home Screen's open no press (it would go to the first page: the review of 1.8.7.5), nor for a folder left open behind an app.
// The hide plan's atHome, the one rule for both branches (DMSMHomePressesAtHome) and SMHome.h's hide branch itself, cut out by the script
// (SMH_HIDE_CUT), with stand-ins for what it calls: each window minimized, then DMSMHomeAfterKeep with the press or not; the folder's state as
// StatusBar.x keeps it (gHomeFolder, common/HomeFolderRule.h) and SpringBoard's answer (DMHomeFolderOpenNow) when the press runs.
#include "../common/HomeFolderRule.h"
static MSBDHomeFolderState gHomeFolder; static BOOL gFolderOpen;
static BOOL DMHomeFolderOpenNow(void) { return gFolderOpen; }
static int gAfterKeepCalls; static BOOL gAfterKeepArg; static NSMutableArray<NSString *> *gMinimized;
static void DMSMHomeAfterKeep(BOOL atHome) { gAfterKeepCalls++; gAfterKeepArg = atHome; }
static NSString *DMSMItemKey(id item) { return [item isKindOfClass:[NSString class]] ? item : nil; }
static void DMSMSetMinimized(NSString *key, BOOL on) { if (on) [gMinimized addObject:key]; }
static NSString *DMSMKeyText(NSString *key) { return key; }
static void DMLog(NSString *text) { (void)text; }
#define DM_FEATURE_MARK(name) do { } while (0)
#define dispatch_async(queue, ...) (__VA_ARGS__)()
static void HideBranch(NSDictionary *plan, long long prevEnv, NSDictionary *byId, BOOL folderShown, BOOL folderOpen) {   // (SMHome.h's branch for plan[@"hide"])
    NSString *what = @"test", *why = @"test";
    (void)what; (void)why;
    gAfterKeepCalls = 0; gAfterKeepArg = NO; gMinimized = [NSMutableArray array];
    gHomeFolder = (MSBDHomeFolderState){ folderShown || folderOpen, folderShown, 0 }; gFolderOpen = folderOpen;
#ifdef SMH_HIDE_CUT
#include SMH_HIDE_CUT
#endif
}
#undef dispatch_async
static BOOL PressAtHome(NSDictionary *plan, long long prevEnv, BOOL folderShown) {   // (the rule; a copy from before 1.8.7.5 has none)
#if SMH_PRESS_RULE == 3
    return DMSMHomePressesAtHome(plan, prevEnv, folderShown);
#elif SMH_PRESS_RULE == 2
    (void)folderShown; return DMSMHomePressesAtHome(plan, prevEnv);   // (1.8.7.5 before its review: no folder asked about)
#else
    (void)folderShown; return [plan[@"atHome"] boolValue] && prevEnv == 3;   // (SMHome.h before 1.8.7.5: "BOOL pressAtHome = atHome && prevEnv == 3;")
#endif
}
static void PressAtHomeAfter(const long long *roles, size_t n) {
    @autoreleasepool {
        printf("-- the Home Screen's own press after Home (%zu window roles)\n", n);
#if SMH_PRESS_RULE != 3
        CHECK(NO, "SMHomeRule.h has DMSMHomePressesAtHome(plan, prevEnv, folderShown) (the one rule for both branches)");
#endif
        NSString *why = nil;
        NSArray *desk = @[W(@"sceneID:com.apple.Preferences-default", roles[0], 10, 0), W(@"sceneID:com.apple.mobilenotes-default", roles[1], 12, 0)];
        NSArray *withFull = @[W(@"full", roles[0], 20, 2), W(@"a", roles[1], 5, 0)];
        NSDictionary *byId = @{@"sceneID:com.apple.Preferences-default": @"key:Preferences", @"sceneID:com.apple.mobilenotes-default": @"key:Notes", @"full": @"key:full", @"a": @"key:a"};
        // the rule itself, on keep plans (as before: the keep branch's atHome && from the desktop on screen, a folder or not)
        NSDictionary *p = DMSMHomePlan(desk, roles, n, 0, 1, 3, YES, &why);
        CHECK(PressAtHome(p, 3, NO) && PressAtHome(p, 3, YES), "keep: windows over the Home Screen: its own press, a folder or not (as before)");
        CHECK(!PressAtHome(DMSMHomePlan(withFull, roles, n, 0, 1, 3, YES, &why), 3, YES), "keep: a full-screen window among them: no press (as before)");
        CHECK(!PressAtHome(DMSMHomePlan(desk, roles, n, DMSMHomeSwitcherDesk, 1, 2, NO, &why), 2, YES), "keep: from the App Switcher: no press (as before)");
        // the hide plan says it too
        p = DMSMHomePlan(desk, roles, n, DMSMHomeHide, 1, 3, YES, &why);
        CHECK(p[@"hide"] && [p[@"atHome"] boolValue], "hide: windows over the Home Screen: the plan says at Home (L43)");
        CHECK(PressAtHome(p, 3, YES), "  ... a folder looked at behind the windows: the rule gives the Home Screen's own press");
        HideBranch(p, 3, byId, YES, YES);
        CHECK(gMinimized.count == 2 && [gMinimized containsObject:@"key:Preferences"] && [gMinimized containsObject:@"key:Notes"], "  ... SMHome.h's hide branch: each window minimized, as before");
        CHECK(gAfterKeepCalls == 1 && gAfterKeepArg, "  ... and then the Home Screen's own press: the folder closes with this one Home");
        CHECK(!PressAtHome(p, 3, NO), "  nothing of the Home Screen's open: no press (the Home Screen stays on its page, as Apple's Home from an app)");
        HideBranch(p, 3, byId, NO, NO);
        CHECK(gMinimized.count == 2 && gAfterKeepCalls == 1 && !gAfterKeepArg, "  ... the hide branch: both minimized, the menus closed, no press (no first page)");
        HideBranch(p, 3, byId, NO, YES);
        CHECK(gMinimized.count == 2 && gAfterKeepCalls == 1 && !gAfterKeepArg, "  a folder left open behind an app (not looked at): no press, it stays open as iPadOS keeps it");
        HideBranch(p, 3, byId, YES, NO);
        CHECK(gMinimized.count == 2 && gAfterKeepCalls == 1 && !gAfterKeepArg, "  the folder looked at has closed by the time the press would run: no press (no first page)");
        p = DMSMHomePlan(withFull, roles, n, DMSMHomeHide, 1, 3, YES, &why);
        CHECK(p[@"hide"] && ![p[@"atHome"] boolValue] && !PressAtHome(p, 3, YES), "hide: a full-screen window among them: not at Home, no press");
        HideBranch(p, 3, byId, YES, YES);
        CHECK(gMinimized.count == 2 && gAfterKeepCalls == 1 && !gAfterKeepArg, "  ... the hide branch: both minimized, the menus closed, no press (as before)");
        p = DMSMHomePlan(desk, roles, n, DMSMHomeHide | DMSMHomeSwitcherDesk, 1, 2, NO, &why);
        CHECK(p[@"hide"] && !PressAtHome(p, 2, YES), "hide: from the App Switcher opened from the desktop: no press");
        HideBranch(p, 2, byId, YES, YES);
        CHECK(gMinimized.count == 2 && gAfterKeepCalls == 1 && !gAfterKeepArg, "  ... the hide branch: both minimized, no press (as before)");
    }
}

int main(void) {
    const long long four[] = {1, 2, 5, 6};
    const long long seven[] = {1, 2, 5, 6, 7, 8, 9};
    Suite(four, 4);
    Suite(seven, 7);
    SwitcherNote();
    HGKeepStill();
    StageIsDesktop();
    RuleEdges();
    SwitcherDeskStage();
    PressAtHomeAfter(four, 4);
    PressAtHomeAfter(seven, 7);
    printf("test-smhomerule: %d checks, %d failed\n", passes + fails, fails);
    return fails ? 1 : 0;
}
