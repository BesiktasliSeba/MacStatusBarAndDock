// Mac test of statusbar/KeyboardDock.h (the code Desktop.h's keyboard watch runs). Frames are the ones iPadOS announced to SpringBoard on the
// A12Z (iPadOS 18.5, landscape 1366 x 1024; 1.6.0 logs) and the iPad 2 (16, landscape: {360, 0, 408, 1024} in the fixed space); g is what UIKit
// turns f into (the fixed portrait space to the interface's), given as logged. Run by test-kbdock.sh.
#include <stdio.h>
#include "../statusbar/KeyboardDock.h"

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static bool same(CGRect a, CGRect b) { return CGRectEqualToRect(a, b); }

int main(void) {
    CGSize land = CGSizeMake(1366, 1024), port = CGSizeMake(1024, 1366), ipad2 = CGSizeMake(1024, 768);
    // A12Z 18.5, landscape: the full keyboard (fixed space) and its interface frame
    CGRect fullF = CGRectMake(0, 0, 498, 1366), fullG = CGRectMake(0, 526, 1366, 498);
    CHECK(MSBDKeyboardNoteDocked(fullF, fullG, land), "full keyboard (fixed + interface) is docked");
    CHECK(same(MSBDKeyboardNoteOnScreen(fullF, fullG, land), fullG), "full keyboard: the interface frame is the one on the screen");
    // the hardware keyboard's bar (interface space) and the converted one that lies off the screen
    CGRect barF = CGRectMake(0, 952.5, 1366, 71.5), barG = CGRectMake(952.5, -342, 71.5, 1366);
    CHECK(!MSBDKeyboardNoteDocked(barF, barG, land), "the bar is not docked");
    CHECK(same(MSBDKeyboardNoteOnScreen(barF, barG, land), barF), "the bar's frame on the screen is f");
    // 18's "Show Keyboard": a 3 pt keyboard first
    CGRect threeF = CGRectMake(0, 1021, 1366, 3), threeG = CGRectMake(1021, -342, 3, 1366);
    CHECK(!MSBDKeyboardNoteDocked(threeF, threeG, land), "the 3 pt keyboard is not docked");
    CHECK(same(MSBDKeyboardNoteOnScreen(threeF, threeG, land), threeF), "the 3 pt keyboard is on the screen (as f)");
    // Esc ending a search: a frame change to below the screen, then the zero frame
    CGRect goingF = CGRectMake(0, 1024, 1366, 440), goingG = CGRectMake(1024, -342, 440, 1366);
    CHECK(!MSBDKeyboardNoteDocked(goingF, goingG, land), "a keyboard going below the screen is not docked (it counted for 3 ms in d5)");
    CHECK(same(MSBDKeyboardNoteOnScreen(goingF, goingG, land), CGRectZero), "a keyboard going below the screen has no frame on it");
    CGRect goneF = CGRectMake(0, 1024, 0, 0), goneG = CGRectMake(1024, 1024, 0, 0);
    CHECK(!MSBDKeyboardNoteDocked(goneF, goneG, land), "the zero frame is not docked");
    CHECK(same(MSBDKeyboardNoteOnScreen(goneF, goneG, land), CGRectZero), "the zero frame has no frame on the screen");
    // a keyboard half way down (animating): docked only while more than 150 pt of it shows
    CHECK(MSBDKeyboardRectDocked(CGRectMake(0, 800, 1366, 440), land), "224 pt of a keyboard on the screen: docked");
    CHECK(!MSBDKeyboardRectDocked(CGRectMake(0, 900, 1366, 440), land), "124 pt of a keyboard on the screen: not docked");
    // floating keyboard (not the whole width) and a split one: never docked
    CHECK(!MSBDKeyboardRectDocked(CGRectMake(400, 600, 320, 260), land), "a floating keyboard is not docked");
    CHECK(!MSBDKeyboardRectDocked(CGRectMake(0, 700, 683, 324), land), "half a split keyboard is not docked");
    // portrait (A12Z): a docked keyboard of 360 pt
    CHECK(MSBDKeyboardNoteDocked(CGRectMake(0, 1006, 1024, 360), CGRectMake(0, 1006, 1024, 360), port), "portrait docked keyboard");
    // iPad 2 (16), landscape: the fixed-space frame {360, 0, 408, 1024} (Desktop.h's note) turns into {0, 360, 1024, 408}
    CHECK(MSBDKeyboardNoteDocked(CGRectMake(360, 0, 408, 1024), CGRectMake(0, 360, 1024, 408), ipad2), "iPad 2 landscape keyboard (fixed space) is docked");
    CHECK(same(MSBDKeyboardNoteOnScreen(CGRectMake(360, 0, 408, 1024), CGRectMake(0, 360, 1024, 408), ipad2), CGRectMake(0, 360, 1024, 408)), "iPad 2: the interface frame is on the screen");
    // the Downloads panel's keyboard (MSBDKeyboardPanelFrame; 1.8.2.2, code review 4): the reading that shows a keyboard, its part on the screen
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(360, 0, 408, 1024), CGRectMake(0, 360, 1024, 408), ipad2), CGRectMake(0, 360, 1024, 408)), "panel, 16.7.7: the keyboard across the bottom, sent in the fixed space");
    CHECK(same(MSBDKeyboardPanelFrame(fullF, fullG, land), fullG), "panel, 18.5: the full keyboard, sent in the fixed space");
    CHECK(same(MSBDKeyboardPanelFrame(barF, barG, land), barF), "panel, 18.5: the hardware keyboard's bar, sent in the interface's (A12Z F9: read as the fixed space it was 342 pt above the screen)");
    CHECK(same(MSBDKeyboardPanelFrame(threeF, threeG, land), threeF), "panel, 18.5: the 3 pt keyboard, as before");
    CHECK(same(MSBDKeyboardPanelFrame(goingF, goingG, land), CGRectZero), "panel: a keyboard going below the screen is none");
    CHECK(same(MSBDKeyboardPanelFrame(goneF, goneG, land), CGRectZero), "panel: the zero frame is none");
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(0, 1024, 0, 0), CGRectMake(0, 1024, 0, 0), land), CGRectZero), "panel: 15.6.1's zero frame at the bottom is none");
    // a floating keyboard (320 x 250 in landscape) sent in the fixed space on 15-17: read in the interface's it is 250 x 320, also wholly on the screen
    CGRect floatF = CGRectMake(400, 204, 250, 320), floatG = CGRectMake(500, 400, 320, 250);
    CHECK(same(MSBDKeyboardNoteOnScreen(floatF, floatG, ipad2), floatF), "the Dock's floor rule takes the first reading on the screen (a floating keyboard is never docked there)");
    CHECK(same(MSBDKeyboardPanelFrame(floatF, floatG, ipad2), floatG), "panel, 16: a floating keyboard sent in the fixed space is the one wider than tall, not turned a quarter");
    // the same keyboard sent in the interface's space (18): the fixed reading of it is the turned one
    CGRect float18F = CGRectMake(600, 500, 320, 260), float18G = CGRectMake(500, 104, 260, 320);
    CHECK(same(MSBDKeyboardPanelFrame(float18F, float18G, land), float18F), "panel, 18: a floating keyboard sent in the interface's space");
    // a keyboard announced taller than it is shown (a hardware keyboard's bar as the full keyboard reaching below the screen): its part on the screen
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(713, 0, 313, 1024), CGRectMake(0, 713, 1024, 313), ipad2), CGRectMake(0, 713, 1024, 55)), "panel, 16: a keyboard reaching below the screen counts by its part on it (the bar's 55 pt)");
    CHECK(same(MSBDKeyboardNoteOnScreen(CGRectMake(713, 0, 313, 1024), CGRectMake(0, 713, 1024, 313), ipad2), CGRectZero), "  ... which the floor rule's reading leaves out");
    // an undocked keyboard across the width, above the bottom; portrait (the two spaces the same)
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(300, 0, 300, 1024), CGRectMake(0, 300, 1024, 300), ipad2), CGRectMake(0, 300, 1024, 300)), "panel, 16: an undocked keyboard, sent in the fixed space");
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(0, 1006, 1024, 360), CGRectMake(0, 1006, 1024, 360), port), CGRectMake(0, 1006, 1024, 360)), "panel: portrait, a docked keyboard");
    CHECK(same(MSBDKeyboardPanelFrame(CGRectMake(352, 700, 320, 250), CGRectMake(352, 416, 320, 250), port), CGRectMake(352, 416, 320, 250)), "panel: portrait upside down, a floating keyboard (both readings wider than tall): the fixed space's");
    CHECK(same(MSBDKeyboardPanelFrame(CGRectNull, CGRectNull, land), CGRectZero) && same(MSBDKeyboardPanelFrame(floatF, floatG, CGSizeZero), CGRectZero), "panel: nonsense gives none");
    // the decision
    CHECK(!MSBDKeyboardDockUnder(false, true, true, true, 0.0), "not our field: the Dock stays");
    CHECK(MSBDKeyboardDockUnder(true, true, true, false, 9.0), "the drawn keyboard is docked: under (no notification said so: 18's Show Keyboard)");
    CHECK(MSBDKeyboardDockUnder(true, false, true, true, 0.2), "announced docked a moment ago, not drawn yet: under");
    CHECK(!MSBDKeyboardDockUnder(true, false, true, true, 3.0), "announced docked long ago, the drawn keyboard is the bar now: back (shrunk without a notification)");
    CHECK(MSBDKeyboardDockUnder(true, false, false, true, 3.0), "announced docked, nothing drawn where we look: the announcement decides");
    CHECK(!MSBDKeyboardDockUnder(true, false, true, false, 0.2), "announced the bar: back");
    // the Dock's floor and our own field's input bar (M1 15.6.1, 1.6.0: levels measured with winlist)
    CHECK(MSBDOwnBarUnderDockFloor(true, 69, 1004, kMSBDDockFloorLevel), "Zetsu: Finder's search bar in keyboard windows at 1004 / 1005: the floor steps aside");
    CHECK(MSBDOwnBarUnderDockFloor(true, 71.5, 7, kMSBDDockFloorLevel), "an 18 bar (71.5 pt) under the floor: steps aside");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 69, 1035, kMSBDDockFloorLevel), "Aerial / MilkyWay4: Finder's keyboard windows at 1035, above the floor: nothing changes");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 69, 1036, kMSBDDockFloorLevel), "a name typed on the desktop over a raised Dock (rename window 1035): nothing changes");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 69, 1034, kMSBDDockFloorLevel), "keyboard windows at the floor's own level: not under it");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 3, 1004, kMSBDDockFloorLevel), "18's 3 pt placeholder is no bar");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 0, -1000, kMSBDDockFloorLevel), "no bar drawn: nothing changes");
    CHECK(!MSBDOwnBarUnderDockFloor(true, 428, 1004, kMSBDDockFloorLevel), "a full keyboard is the on-screen keyboard's rule, not this one");
    CHECK(!MSBDOwnBarUnderDockFloor(false, 69, 1004, kMSBDDockFloorLevel), "no hardware keyboard: no input bar");
    // the tidy pill's measure (15.6.1, 1.7.0 + 382d): another process's full keyboard (> 100 pt) OR wide Predictive / Shortcut bar (>= 20 pt, e.g.
    // Translate's 69 pt bar across the bottom) is drawn in the hosted keyboard window unseen by SpringBoard's own hosts, while the small corner pill
    // ([keyboard | mic]) announces zero-width {{-1, 1}, {0, 69}} -> remoteH == 0 (alone, moved); sub-20 pt placeholders stay 0.
    CHECK(MSBDKeyboardPillMeasure(0, 0) == 0, "no keyboard or zero-width small pill: the pill is alone");
    CHECK(MSBDKeyboardPillMeasure(0, 3) == 0 && MSBDKeyboardPillMeasure(0, 19.5) == 0, "sub-20 pt placeholder is not an input bar: pill stays alone");
    CHECK(MSBDKeyboardPillMeasure(0, 55) == 55 && MSBDKeyboardPillMeasure(0, 69) == 69, "another process's wide input / Predictive bar (55-69 pt): counted so the wide bar is left alone, never masked out");
    CHECK(MSBDKeyboardPillMeasure(0, 398) == 398, "Spotlight's full keyboard (another process): counted, the window is not tidied");
    CHECK(MSBDKeyboardPillMeasure(69, 0) == 69, "SpringBoard's own field's bar: as before");
    CHECK(MSBDKeyboardPillMeasure(420, 398) == 420, "both: the taller one");
    // 1.8.9.1: Stage Manager's in-app Dock stays on screen when the Dock is at Left (1) or Right (2), or when only a hardware keyboard bar / floating
    // keyboard is up (smDockedShown == false even if Apple's modifier flag is true)
    CHECK(MSBDKeyboardSMHidesDock(true, true, false, 0, false), "Stage Manager, bottom Dock + real docked keyboard: hides");
    CHECK(!MSBDKeyboardSMHidesDock(true, true, false, 1, false), "Stage Manager, left Dock + docked keyboard: stays on screen");
    CHECK(!MSBDKeyboardSMHidesDock(true, true, false, 2, false), "Stage Manager, right Dock + docked keyboard: stays on screen");
    CHECK(!MSBDKeyboardSMHidesDock(true, false, false, 0, false), "Stage Manager, hardware keyboard bar / floating keyboard (smDockedShown false): stays at bottom too");
    CHECK(!MSBDKeyboardSMHidesDock(true, false, false, 1, false), "Stage Manager, left Dock + hardware keyboard: stays on screen");
    CHECK(!MSBDKeyboardSMHidesDock(true, true, true, 0, false), "Stage Manager, the Dock's own search field: stays on screen");
    CHECK(MSBDKeyboardSMHidesDock(true, true, false, 1, true), "Stage Manager, another display (its Dock is at the bottom) + docked keyboard: hides there");
    // 1.8.9.1: our own fields' docked keyboard (Finder, TextEdit, desktop rename / sticky notes) never drops a left or right Dock under SBHomeScreenWindow (-2)
    CHECK(MSBDKeyboardOwnDockLevel(0, true, 6.0) == -3.0, "our field, bottom Dock: -3 under the Home Screen (covered by the bottom keyboard)");
    CHECK(MSBDKeyboardOwnDockLevel(1, true, 6.0) == 5.5, "our field, left Dock on Stage Manager (native layer 6.0): 5.5 above Home (-2) and switcher (5), under keyboard (7/8)");
    CHECK(MSBDKeyboardOwnDockLevel(2, true, 6.0) == 5.5, "our field, right Dock on Stage Manager: 5.5");
    CHECK(MSBDKeyboardOwnDockLevel(1, true, 1003.0) == 25.0, "our field, left Dock on Zetsu (native 1003, keyboard 1004): stays at 25 above Home, under keyboard");
    CHECK(MSBDKeyboardOwnDockLevel(2, true, 1034.0) == 25.0, "our field, right Dock on Aerial / MilkyWay4 (native 1034, keyboard 1035): stays at 25");
    CHECK(MSBDKeyboardOwnDockLevel(1, false, -2.0) == 25.0, "desktop rename / sticky note (1035, keyboard 1036), left Dock: stays at 25");
    // 1.8.9.1: Stage Manager unrotated portrait companion notification ({0, 616, 768, 408} -> {616, 0, 408, 768} on 1024 x 768)
    // is ignored so it cannot clobber gSMKeyboardShown, and Left/Right Dock steps to 5.5 under SBMedusaHostedKeyboardWindow (20.0)
    CHECK(MSBDKeyboardNoteForeignScene(CGRectMake(0, 616, 768, 408), CGRectMake(616, 0, 408, 768), ipad2), "portrait companion notification ({0,616,768,408}) is foreign-scene");
    CHECK(MSBDKeyboardNoteForeignScene(CGRectMake(0, 969, 768, 55), CGRectMake(969, 0, 55, 768), ipad2), "portrait companion bar ({0,969,768,55}) is foreign-scene");
    CHECK(!MSBDKeyboardNoteForeignScene(CGRectMake(360, 0, 408, 1024), CGRectMake(0, 360, 1024, 408), ipad2), "real landscape keyboard is not foreign-scene");
    CHECK(!MSBDKeyboardNoteForeignScene(goingF, goingG, land) && !MSBDKeyboardNoteForeignScene(goneF, goneG, land), "hide / zero frames are not foreign-scene");
    CHECK(!MSBDKeyboardNoteForeignScene(CGRectMake(0, 1006, 1024, 360), CGRectMake(0, 1006, 1024, 360), port), "portrait screen keyboard is not foreign-scene");
    CHECK(!MSBDKeyboardNoteForeignScene(floatF, floatG, ipad2), "floating keyboard is not foreign-scene");
    CHECK(MSBDKeyboardSMDockUnder(true, true, false, 1) && MSBDKeyboardSMDockUnder(true, true, false, 2), "Stage Manager docked app keyboard lowers Left/Right Dock to 5.5");
    CHECK(!MSBDKeyboardSMDockUnder(true, true, false, 0) && !MSBDKeyboardSMDockUnder(true, false, false, 1) && !MSBDKeyboardSMDockUnder(true, true, true, 1), "Stage Manager bottom Dock, non-docked keyboard, or Dock-owned keyboard does not use smKeyboard under");
    double both[2] = { 5.5, -3.0 }, smOnly[1] = { 5.5 };
    CHECK(MSBDDockUnderLowest(both, 2) == -3.0 && MSBDDockUnderLowest(smOnly, 1) == 5.5, "overlapping Dock-under reasons take the lowest (-3.0), then restore to 5.5 when iconMenu ends");
    // iPadOS 18.5 landscape: parked portrait UIInputSetHostView {{-440,0},{440,1024}} or {{1366,0},{440,1024}} intersects
    // {{0,0},{1366,1024}} in a zero-width line {{0,0},{0,1024}} where CGRectIsNull is false; MSBDKeyboardHostShownHeight uses CGRectIsEmpty -> 0
    CGRect landBounds = CGRectMake(0, 0, 1366, 1024), portBounds = CGRectMake(0, 0, 1024, 1366);
    CGRect edgeLeft = CGRectIntersection(CGRectMake(-440, 0, 440, 1024), landBounds);
    CGRect edgeRight = CGRectIntersection(CGRectMake(1366, 0, 440, 1024), landBounds);
    CGRect edgeBottom = CGRectIntersection(CGRectMake(0, 1366, 1024, 440), portBounds);
    CHECK(!CGRectIsNull(edgeLeft) && CGRectIsEmpty(edgeLeft) && MSBDKeyboardHostShownHeight(edgeLeft, 440, false, false, 1.0, false) == 0.0,
          "225c-F7: zero-width left-edge intersection {{0,0},{0,1024}} (non-null, empty) gives keyboardH 0, never latching 440");
    CHECK(MSBDKeyboardHostShownHeight(edgeRight, 440, false, false, 1.0, false) == 0.0 && MSBDKeyboardHostShownHeight(edgeBottom, 440, false, false, 1.0, false) == 0.0
          && MSBDKeyboardHostShownHeight(CGRectNull, 440, false, false, 1.0, false) == 0.0,
          "225c-F7: right-edge, bottom-edge and CGRectNull intersections all give 0");
    CGRect liveLand = CGRectIntersection(CGRectMake(0, 584, 1366, 440), landBounds);
    CHECK(MSBDKeyboardHostShownHeight(liveLand, 440, false, false, 1.0, false) == 440.0
          && MSBDKeyboardHostShownHeight(liveLand, 440, true, false, 1.0, false) == 0.0
          && MSBDKeyboardHostShownHeight(liveLand, 440, false, true, 1.0, false) == 0.0
          && MSBDKeyboardHostShownHeight(liveLand, 440, false, false, 0.005, false) == 0.0
          && MSBDKeyboardHostShownHeight(liveLand, 440, false, false, 1.0, true) == 0.0,
          "225c-F7: visible on-screen keyboard host gives 440; whole-screen container, hidden or faded host gives 0");
    printf("test-kbdock: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
