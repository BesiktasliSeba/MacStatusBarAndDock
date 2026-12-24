// Mac test: with Window Size at Default, a window
// Aerial 3.0 opens by itself (an icon tap: nothing of ours asked for it, its own size) opens in the middle place, as every other engine's new window
// (Aerial 5.x, Zetsu, MilkyWay4, our Stage Manager engine). From 1.8.0 to 1.8.7.9 Aerial 3.0 kept its own frame at Default: DMCascadeStage's
// a3Sized held Window Size's Default (and New Windows Open at Fill off) out, so only Small, Large and Fill moved it.
// The real decision -- MSBDLegacyEngines.x DMCascadeStage's a3Sized line and the branch line after it -- is cut out by test-aerial3default.sh into
// a3-real.inc and runs here against the tweak's own names, on every input: the Aerial flavor (3.0, 5.x, none), the engine in use, Window Size,
// New Windows Open at Fill, a last place of ours, a launch into its tile after the side question. Where the window then goes (the opening frame,
// the middle place at Default) is the same code for 3.0 and 5.x: the .sh's site checks.
#import <Foundation/Foundation.h>
#include "WindowSize.h"

typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;   // (StatusBar.x's, as it is)
static int gAerialFlavor = -1;   // (StatusBar.x: -1 not checked yet, 0 unusable, 3 = Aerial 3.0, 5 = Aerial 5.x)
static DMEngine gEngine = DMEngineNone;
static DMEngine DMActiveEngine(void) { return gEngine; }
static int gWindowSizeChoice = MSBDWindowSizeDefault;
static BOOL gNewWindowsFill = NO;
static NSMutableDictionary<NSString *, NSValue *> *gLastWindowFrames;

// YES: the window Aerial opened by itself is moved to where a new window opens (or to where we last had it). The two real lines, then "return YES".
static BOOL DMCascadeMovesAerialOwn(NSString *me, BOOL preLaunched) {
#include "a3-real.inc"
    return NO;
}

static int fails = 0, passes = 0;
static void check(BOOL ok, const char *what) { if (ok) passes++; else fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

static const int kFlavors[] = { 3, 5, 0, -1 };
static const DMEngine kEngines[] = { DMEngineAerial, DMEngineZetsu, DMEngineMilkyWay, DMEngineNone };
static const int kSizes[] = { MSBDWindowSizeDefault, MSBDWindowSizeSmall, MSBDWindowSizeLarge };

static BOOL moves(int flavor, DMEngine e, int size, BOOL fill, BOOL last, BOOL pre) {
    gAerialFlavor = flavor; gEngine = e; gWindowSizeChoice = size; gNewWindowsFill = fill;
    gLastWindowFrames = [NSMutableDictionary dictionary];
    if (last) gLastWindowFrames[@"com.apple.Notes"] = [NSValue valueWithPointer:"a frame"];   // (only whether one is held is read)
    gLastWindowFrames[@"com.apple.Maps"] = [NSValue valueWithPointer:"another app's"];       // (another app's place counts for nothing)
    return DMCascadeMovesAerialOwn(@"com.apple.Notes", pre);
}

int main(void) {
    @autoreleasepool {
        // The report: Aerial 3.0, Window Size at Default, Open at Fill off, an icon tap (no last place of ours, not launched into a tile).
        check(moves(3, DMEngineAerial, MSBDWindowSizeDefault, NO, NO, NO),
              "the report: Aerial 3.0 at Window Size Default (Open at Fill off), an icon tap's window -- moved to where a new window opens, the middle place, as on every engine");
        BOOL every = YES, parity = YES, oldKept = YES, lastMoved = YES, preKept = YES, a5same = YES, others = YES, none = YES;
        for (int s = 0; s < 3; s++) for (int f = 0; f < 2; f++) {
            every &= moves(3, DMEngineAerial, kSizes[s], f, NO, NO);
            // (1.8.0-1.8.7.9's rule for the cases it moved already: Small, Large, Fill)
            if (kSizes[s] != MSBDWindowSizeDefault || f) oldKept &= moves(3, DMEngineAerial, kSizes[s], f, NO, NO);
            for (int p = 0; p < 2; p++) {
                for (int l = 0; l < 2; l++) parity &= moves(3, DMEngineAerial, kSizes[s], f, l, p) == moves(5, DMEngineAerial, kSizes[s], f, l, p);
                lastMoved &= moves(3, DMEngineAerial, kSizes[s], f, YES, p) == !p;   // (to where we last had it, as 5.x's)
                for (int fl = 0; fl < 4; fl++) for (int e = 0; e < 4; e++) for (int l = 0; l < 2; l++) {
                    if (p) preKept &= !moves(kFlavors[fl], kEngines[e], kSizes[s], f, l, YES);
                    if (kFlavors[fl] == 5) a5same &= moves(5, kEngines[e], kSizes[s], f, l, p) == !p;   // (1.8.7.9's 5.x: always, but for a tile launch)
                    if (kFlavors[fl] == 3 && kEngines[e] != DMEngineAerial) others &= !moves(3, kEngines[e], kSizes[s], f, l, p);
                    if (kFlavors[fl] <= 0) none &= !moves(kFlavors[fl], kEngines[e], kSizes[s], f, l, p);
                }
            }
        }
        check(every, "Aerial 3.0 with no last place of ours: moved at every Window Size (Small, Default, Large) and with Open at Fill on or off -- Default is no exception");
        check(parity, "  ... the same answer as Aerial 5.x's at every Window Size, Open at Fill and tile launch, with a last place of ours or none (engine parity)");
        check(oldKept, "unchanged: Small, Large and Open at Fill move it, as from 1.8.0 to 1.8.7.9");
        check(lastMoved, "with a last place of ours it is moved too -- to that place, as 5.x's (it stayed as Aerial 3.0 opened it, review P2-4)");
        check(preKept, "unchanged: a window launched into its tile after the side question (preLaunched) is never moved here, on any engine or flavor");
        check(a5same, "unchanged: Aerial 5.x at every input as in 1.8.7.9 (moved, but for a tile launch)");
        check(others, "unchanged: Aerial 3.0 installed with another engine in use (Zetsu, MilkyWay4, none) -- this branch moves nothing of theirs");
        check(none, "unchanged: no working Aerial (flavor 0, or not checked yet) -- nothing moved here");
    }
    printf("test-aerial3default.m: %d passed, %d failed\n", passes, fails);
    return fails > 99 ? 99 : fails;
}
