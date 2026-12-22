// test-ext15r8.m -- see test-ext15r8.sh. The iPadOS 15 desktop on an external display: opens between the TV and the iPad. The rules are cut out
// of statusbar/Ext15Desktop.m (one-r8.inc) and run on the Mac.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include "one-r8.inc"

static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)

int main(void) {
    @autoreleasepool {
        NSString *shelf = @"com.example.shelf", *player = @"com.example.shelf.player";
        // whose scene
        CHECK(XSceneIsOf(@"sceneID:com.example.shelf-default", shelf), "scene: the app's own main scene");
        CHECK(XSceneIsOf(@"com.example.shelf - AirPlay", shelf) && XSceneIsOf(@"com.example.shelf - AirPlay[2-3]", shelf), "scene: the app's own TV scene, both spellings");
        CHECK(!XSceneIsOf(@"sceneID:com.example.shelf.player-default", shelf), "scene: an app whose id only begins with this one's is another app");
        CHECK(!XSceneIsOf(@"com.example.shelf.player - AirPlay", shelf), "scene: nor is its TV scene this app's");
        CHECK(XSceneIsOf(@"sceneID:com.example.shelf.player-default", player), "scene: the longer id finds its own scene");
        CHECK(!XSceneIsOf(@"sceneID:org.com.example.shelf-default", shelf), "scene: an id that only ends with this one's is another app");
        CHECK(XSceneIsOf(@"sceneID:com.example.shelf.player-com.example.shelf-x", shelf), "scene: a whole name later in the text still counts");
        CHECK(!XSceneIsOf(@"sceneID:com.example.shelf-beta-default", shelf) && !XSceneIsOf(@"com.example.shelf-beta - AirPlay[2-3]", shelf)
              && !XSceneIsOf(@"sceneID:com.example.shelf-beta-6B29FC40-CA47-1067-B31D-00DD010662DA", shelf), "scene: an id that goes on after a hyphen is another app");
        CHECK(XSceneIsOf(@"sceneID:com.example.shelf-beta-default", @"com.example.shelf-beta") && XSceneIsOf(@"com.example.shelf-beta - AirPlay", @"com.example.shelf-beta"), "scene: an id with a hyphen finds its own scenes");
        CHECK(XSceneIsOf(@"sceneID:com.example.shelf-6B29FC40-CA47-1067-B31D-00DD010662DA", shelf), "scene: a second window's scene (a UUID) is the app's");
        CHECK(!XSceneIsOf(nil, shelf) && !XSceneIsOf(@"", shelf) && !XSceneIsOf(@"sceneID:x", @""), "scene: nothing is nobody's");
        CHECK(XSceneIsOwnTV(@"com.example.shelf - AirPlay[2-3]") && !XSceneIsOwnTV(@"sceneID:com.example.shelf-default"), "scene: which one is the app's own TV scene");
        // may an app on the TV open something: has, asks for this entitlement, on the TV, minimized, locked
        CHECK(XTVMayOpen(NO, YES, YES, NO, NO), "open: an app in sight on the TV may open a link or an app");
        CHECK(!XTVMayOpen(NO, YES, NO, NO, NO), "open: an app that is not on the TV keeps the system's no");
        CHECK(!XTVMayOpen(NO, NO, YES, NO, NO), "open: no other entitlement is ever given");
        CHECK(!XTVMayOpen(NO, YES, YES, YES, NO), "open: a minimized TV window is not in sight");
        CHECK(!XTVMayOpen(NO, YES, YES, NO, YES), "open: nothing while the iPad is locked");
        CHECK(XTVMayOpen(YES, NO, NO, YES, YES), "open: an entitlement the app has stays");
        // the route: desktop, target on the TV, opener on the TV, opener draws in its own TV scene, target has an iPad window, target can be a window
        CHECK(XTVOpenRoute(NO, YES, YES, NO, NO, YES) == 0, "route: no desktop, nothing changes");
        CHECK(XTVOpenRoute(YES, YES, NO, NO, NO, NO) == 1 && XTVOpenRoute(YES, YES, YES, YES, YES, YES) == 1, "route: an app that lives on the TV comes forward there");
        CHECK(XTVOpenRoute(YES, NO, YES, NO, NO, YES) == 2, "route: opened by an app on the TV, it opens on the TV");
        CHECK(XTVOpenRoute(YES, NO, YES, NO, NO, NO) == 2 && XTVOpenRoute(YES, NO, YES, YES, NO, NO) == 2, "route: so does a game started from its launcher there, however the launcher draws");
        CHECK(XTVOpenRoute(YES, NO, YES, NO, YES, YES) == 0, "route: its window on the iPad comes forward on the iPad");
        CHECK(XTVOpenRoute(YES, NO, YES, YES, NO, YES) == 0, "route: a link in a full-screen app of the iPad that draws on the TV opens a window on the iPad");
        CHECK(XTVOpenRoute(YES, NO, NO, NO, NO, YES) == 0 && XTVOpenRoute(YES, NO, NO, NO, NO, NO) == 0, "route: opened on the iPad, it opens on the iPad");
        // does the opener leave: it is on the TV, it goes back to the app that opened it, its picture is its own TV scene, route, it opened itself
        CHECK(XTVOpenerLeaves(YES, YES, NO, 1, NO), "opener: a game that goes back to its launcher on the TV leaves");
        CHECK(XTVOpenerLeaves(YES, YES, NO, 0, NO), "opener: also when the launcher comes forward the iPad's way");
        CHECK(XTVOpenerLeaves(YES, NO, YES, 1, NO), "opener: a full-screen app of the iPad leaves when an app on the TV takes over");
        CHECK(!XTVOpenerLeaves(YES, NO, NO, 1, NO), "opener: a window on the TV stays where it is");
        CHECK(!XTVOpenerLeaves(YES, NO, NO, 2, NO) && !XTVOpenerLeaves(YES, NO, YES, 0, NO), "opener: a launcher stays under the game it starts");
        CHECK(!XTVOpenerLeaves(YES, YES, YES, 1, YES) && !XTVOpenerLeaves(NO, YES, YES, 1, NO), "opener: not when it opens itself, not when it is not on the TV");
        // foreground: this is the scene shown on the TV, its window is put away, locked
        CHECK(XTVSceneForeground(YES, NO, NO) == 1 && XTVSceneForeground(NO, NO, NO) == 1, "away: a window on the TV keeps its app in the foreground, the app's other scenes too");
        CHECK(XTVSceneForeground(YES, YES, NO) == 0, "away: its window put away (in the Dock), the scene goes to the background");
        CHECK(XTVSceneForeground(NO, YES, NO) == -1, "away: the app's other scenes are iPadOS's business then");
        CHECK(XTVSceneForeground(YES, NO, YES) == -1 && XTVSceneForeground(YES, YES, YES) == -1, "away: locked, iPadOS decides");
        { int asked = 0; for (int t = 0; t < 600; t++) if (XTVAwayAgain(t)) asked++;   // (ten minutes of the 1 s look, an app something else keeps awake)
          CHECK(XTVAwayAgain(0) && XTVAwayAgain(1) && XTVAwayAgain(2) && !XTVAwayAgain(3) && !XTVAwayAgain(29) && XTVAwayAgain(30) && asked < 25, "away: three times, then a look now and then, not every second"); }
        // an own TV scene that has just left: when, now
        CHECK(XTVJustLeft(100, 100) && XTVJustLeft(100, 101) && XTVJustLeft(100, 102.9), "left: a game that went back is not picked up again while its scene still lives");
        CHECK(!XTVJustLeft(100, 103.1) && !XTVJustLeft(0, 1) && !XTVJustLeft(200, 100), "left: resumed later, or never left, it comes as always");
        // unplugged: who goes to the background, the lists back to front
        NSArray *yy = @[@YES, @YES], *yn = @[@YES, @NO], *ny = @[@NO, @YES];
        CHECK(XTVCovered(0, yy, yy) && !XTVCovered(1, yy, yy), "unplugged: a launcher under its game goes to the background, the game is opened on the iPad");
        CHECK(!XTVCovered(0, yy, yn), "unplugged: under a minimized game it is the launcher that is opened");
        CHECK(!XTVCovered(0, ny, yy) && !XTVCovered(0, yn, yy), "unplugged: windows are opened, and nothing hides under a window");
        CHECK(!XTVCovered(5, yy, yy), "unplugged: an app that is not on the list");
    }
    printf("== rules: %d failed\n", fails);
    return fails > 0;
}
