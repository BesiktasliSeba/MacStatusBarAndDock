// test-a5edgememory.m -- Mac test of when Aerial 5's remembered frame of a window at a screen side is set to where the window is
// (statusbar/A5EdgeMemory.h, used by MSBDLegacyEngines.x DMAerial5Watch). 385: the Calculator at the left side (x -6, the Mac shape's margin)
// was remembered at x 0 by Aerial, and every switch slid it 6 pt right and back. A5E_HEADER: another copy of the header (the made-to-fail copies).
#import <Foundation/Foundation.h>
#ifdef A5E_HEADER
#include A5E_HEADER
#else
#include "../statusbar/A5EdgeMemory.h"
#endif
static int fails = 0, checks = 0;
static void Expect(const char *what, int got, int want) {
    checks++;
    if (!!got != !!want) { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); }
    else printf("PASS  %s\n", what);
}
int main(void) {
    @autoreleasepool {
        CGSize land = CGSizeMake(1194, 834), port = CGSizeMake(1024, 1366);
        CGRect calc = CGRectMake(-6, 30, 606, 733.5), tips = CGRectMake(594, 30, 606, 733.5);
        // (as measured in landscape on 15.6.1: the Calculator at its place, x -6; Tips at the right half, 6 pt past the right side)
        Expect("385, landscape: the Calculator at its place 6 pt past the left side: Aerial's memory set to it", MSBDA5EdgeKeepsMemory(calc, calc, land, 6), 1);
        Expect("the window at the right half, 6 pt past the right side: set too", MSBDA5EdgeKeepsMemory(tips, tips, land, 6), 1);
        Expect("17.5 portrait: Translate at the left, x -6: set", MSBDA5EdgeKeepsMemory(CGRectMake(-6, 37, 521, 1239), CGRectMake(-6, 37, 521, 1239), port, 6), 1);
        Expect("float rounding of the frame (a quarter point): still its place", MSBDA5EdgeKeepsMemory(calc, CGRectMake(-5.75, 30.25, 606, 733.5), land, 6), 1);
        // (not at its place: left as it is -- the put-back comes first, the memory with it)
        Expect("pulled back to x 0 by Aerial (not at its place): not set from this frame", MSBDA5EdgeKeepsMemory(calc, CGRectMake(0, 30, 606, 733.5), land, 6), 0);
        Expect("another size (a resize under way): not set", MSBDA5EdgeKeepsMemory(calc, CGRectMake(-6, 30, 640, 733.5), land, 6), 0);
        Expect("moved down (a drag): not set", MSBDA5EdgeKeepsMemory(calc, CGRectMake(-6, 80, 606, 733.5), land, 6), 0);
        // (inside the screen, or far past a side: Aerial's own business, as before)
        Expect("a window inside the screen: nothing set (Aerial keeps its own memory, as before)", MSBDA5EdgeKeepsMemory(CGRectMake(200, 100, 600, 500), CGRectMake(200, 100, 600, 500), land, 6), 0);
        Expect("at x 0 exactly: nothing set", MSBDA5EdgeKeepsMemory(CGRectMake(0, 30, 600, 700), CGRectMake(0, 30, 600, 700), land, 6), 0);
        Expect("dragged far past the left side by hand (300 pt): nothing set", MSBDA5EdgeKeepsMemory(CGRectMake(-300, 100, 600, 500), CGRectMake(-300, 100, 600, 500), land, 6), 0);
        Expect("far past the right side by hand: nothing set", MSBDA5EdgeKeepsMemory(CGRectMake(900, 100, 600, 500), CGRectMake(900, 100, 600, 500), land, 6), 0);
        Expect("a window smaller than Aerial's smallest state (150 pt): nothing set", MSBDA5EdgeKeepsMemory(CGRectMake(-6, 30, 120, 300), CGRectMake(-6, 30, 120, 300), land, 6), 0);
        Expect("no margin (not the Mac shape): nothing set", MSBDA5EdgeKeepsMemory(calc, calc, land, 0), 0);
    }
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
