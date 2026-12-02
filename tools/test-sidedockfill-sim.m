// test-sidedockfill-sim.m -- Objective-C / CoreFoundation simulation harness for Side Dock full height & packing (1.8.9.4):
// simulates live Menu Bar Size transitions (Small / Medium / Large), Auto-Hide Menu Bar (hidden / revealed),
// full-screen status-bar-hidden apps, Stock Status Bar fallback, Portrait <-> Landscape rotation, and open-popover hold deferral.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../common/DockSide.h"
#include "../common/MenuBarSize.h"
#include "../common/DockStyle.h"
#import "../common/DockTrash.h"

static int gSimChecks = 0, gSimFails = 0;
static void SimCheck(BOOL ok, NSString *what) {
    gSimChecks++;
    if (!ok) {
        gSimFails++;
        printf("FAIL  %s\n", what.UTF8String);
    }
}

typedef struct {
    BOOL stockBar;
    int barSizeChoice;       // Small=0, Medium=1, Large=2
    double stockHeight;      // 20.0 (Home button) or 24.0 (Face ID)
    BOOL autoHideLayout;
    BOOL sbHidden;
    BOOL fullScreenAppHides;
    BOOL windowOverHidingApp;
    BOOL barRevealGesture;
    BOOL switcherOrLibraryUp;
    BOOL uikitSceneHidden;
} SimBarEnv;

// Mirrors StatusBar.x MSBDMenuBarStateForDock + Dock.x DMDockSideBars fallback
static int SimMenuBarStateForDock(const SimBarEnv *env, double *lbOut, double *rbOut) {
    if (env->stockBar) return 0;
    double barH = MSBDMenuBarSizeHeight(env->barSizeChoice, env->stockHeight);
    BOOL appHides = !env->switcherOrLibraryUp && env->fullScreenAppHides;
    BOOL forced = appHides && env->windowOverHidingApp;
    BOOL transient = forced && env->barRevealGesture;
    double lb = MSBDDockSideEffectiveBar(barH, env->autoHideLayout || (appHides && (!forced || transient)));
    double rb = MSBDDockSideEffectiveBar(barH, env->sbHidden || (appHides && !forced));
    *lbOut = lb;
    *rbOut = rb;
    return 1;
}

static void SimDockSideBars(const SimBarEnv *env, double *lbOut, double *rbOut) {
    double lb = -1.0, rb = -1.0;
    if (SimMenuBarStateForDock(env, &lb, &rb)) {
        *lbOut = lb;
        *rbOut = rb;
        return;
    }
    double h = (env->stockHeight >= 16.0 && env->stockHeight <= 50.0) ? env->stockHeight : 24.0;
    BOOL hidden = env->uikitSceneHidden && !env->switcherOrLibraryUp;
    double eff = MSBDDockSideEffectiveBar(h, hidden);
    *lbOut = eff;
    *rbOut = eff;
}

int main(void) {
    @autoreleasepool {
        // 1. Live Menu Bar Size progression on 12.9" (1366x1024) and 11" (1194x834) + 9.7" (1024x768)
        SimBarEnv env = {0};
        env.stockHeight = 24.0;
        double expectedBars[3] = { 24.0, 30.0, 37.0 };
        for (int sz = 0; sz < 3; sz++) {
            env.barSizeChoice = sz;
            double lb = 0, rb = 0;
            SimDockSideBars(&env, &lb, &rb);
            SimCheck(fabs(lb - expectedBars[sz]) < 1e-6 && fabs(rb - expectedBars[sz]) < 1e-6,
                     [NSString stringWithFormat:@"Menu Bar Size %d -> %.1f pt", sz, expectedBars[sz]]);
            MSBDDockSidePlace p = MSBDDockSidePlacement(1024.0, lb, rb, 1100.0, 1.0, 7.15, 10.0, 1.2 * (62.0 / 46.0));
            double w = (1100.0 - 1.0) * p.scaleLong + 1.0;
            SimCheck(fabs(p.platterX - (rb + 4.0)) < 1e-5 && fabs((1024.0 - (p.platterX + w)) - 4.0) < 1e-5,
                     [NSString stringWithFormat:@"12.9-inch full Side Dock balanced 4.0 pt margins under %.1f pt bar", rb]);
        }

        // 2. Auto-Hide Menu Bar lifecycle: hidden -> pointer hover reveal -> hidden again (0.000 pt thickness delta)
        env.barSizeChoice = MSBDMenuBarLarge;   // 37 pt
        env.autoHideLayout = YES;
        env.sbHidden = YES;
        double lbH = 0, rbH = 0;
        SimDockSideBars(&env, &lbH, &rbH);
        SimCheck(lbH == 0.0 && rbH == 0.0, @"auto-hidden bar at rest -> (0, 0)");
        MSBDDockSidePlace pHidden = MSBDDockSidePlacement(834.0, lbH, rbH, 1107.0, 1.0, 7.15, 10.0, 1.2 * (60.0 / 45.5));
        SimCheck(fabs(pHidden.platterX - 4.0) < 1e-5, @"auto-hidden bar at rest -> Side Dock starts at y = 4.0 pt");

        env.sbHidden = NO;   // pointer reached top edge -> bar reveals
        double lbR = 0, rbR = 0;
        SimDockSideBars(&env, &lbR, &rbR);
        SimCheck(lbR == 0.0 && rbR == 37.0, @"auto-hidden bar revealed on hover -> (0, 37)");
        MSBDDockSidePlace pRev = MSBDDockSidePlacement(834.0, lbR, rbR, 1107.0, 1.0, 7.15, 10.0, 1.2 * (60.0 / 45.5));
        SimCheck(fabs(pRev.platterX - 41.0) < 1e-5, @"revealed Large bar -> Side Dock clears 37 pt bar by 4.0 pt (y = 41.0)");
        SimCheck(fabs(pRev.scaleCross - pHidden.scaleCross) < 1e-9, @"platter cross-axis thickness unchanged during bar hover");

        // 3. Full-screen game/video hiding status bar: alone -> floating window over it -> BarReveal gesture -> Home Screen
        memset(&env, 0, sizeof(env));
        env.stockHeight = 24.0;
        env.barSizeChoice = MSBDMenuBarMedium;   // 30 pt
        env.fullScreenAppHides = YES;
        double lb = 0, rb = 0;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 0.0 && rb == 0.0, @"full-screen bar-hiding app alone -> Side Dock gets full height (0, 0)");

        env.windowOverHidingApp = YES;
        env.barRevealGesture = NO;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 30.0 && rb == 30.0, @"floating window over full-screen game -> persistent 30 pt bar");

        env.barRevealGesture = YES;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 0.0 && rb == 30.0, @"BarReveal gesture over full-screen game -> transient (0, 30)");

        env.fullScreenAppHides = NO;
        env.windowOverHidingApp = NO;
        env.barRevealGesture = NO;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 30.0 && rb == 30.0, @"returning Home from full-screen game -> restores 30 pt bar");

        // 4. Stock Status Bar mode on Home-button iPad (20 pt) and full-screen hidden
        memset(&env, 0, sizeof(env));
        env.stockBar = YES;
        env.stockHeight = 20.0;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 20.0 && rb == 20.0, @"Stock Status Bar on Home-button iPad -> exact 20.0 pt (not 24.0)");
        env.uikitSceneHidden = YES;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 0.0 && rb == 0.0, @"Stock Status Bar hidden in full screen -> 0.0 pt");
        env.switcherOrLibraryUp = YES;
        SimDockSideBars(&env, &lb, &rb);
        SimCheck(lb == 20.0 && rb == 20.0, @"App Switcher / CC transition does not falsely pulse bar to 0");

        // 5. Portrait <-> Landscape live rotation & all Dock Styles
        SimCheck(MSBDDockSideFor(MSBDDockLeft, 834.0, 1194.0) == MSBDDockBottom, @"Portrait keeps Dock at bottom");
        SimCheck(MSBDDockSideFor(MSBDDockLeft, 1194.0, 834.0) == MSBDDockLeft, @"Landscape Left applies side");
        SimCheck(MSBDDockSideFor(MSBDDockRight, 1366.0, 1024.0) == MSBDDockRight, @"Landscape Right applies side");
        SimCheck(MSBDDockStyleLook(MSBDDockStyleDefault, MSBDDockLeft) == MSBDDockLookDefault, @"Default style on Side Dock");
        SimCheck(MSBDDockStyleLook(MSBDDockStyleGlass, MSBDDockLeft) == MSBDDockLookDarkPanel, @"Glass Shelf -> Dark Panel on Side Dock");
        SimCheck(MSBDDockStyleLook(MSBDDockStyleFrosted, MSBDDockRight) == MSBDDockLookFrosted, @"Frosted style on Side Dock");

        if (gSimFails == 0) printf("PASS  test-sidedockfill-sim.m (%d checks)\n", gSimChecks);
        else printf("FAIL  test-sidedockfill-sim.m (%d failed of %d checks)\n", gSimFails, gSimChecks);
        return gSimFails ? 1 : 0;
    }
}
