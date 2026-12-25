// Mac test of common/SceneDesktopRule.h: our desktop on an external display with the Stage Manager or the Zetsu engine (tools/test-scenedesktop.sh).
#include <stdio.h>
#include "SceneDesktopRule.h"

static int fails;
#define EXPECT(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)

static MSBDSceneDeskFacts on(void) { MSBDSceneDeskFacts f = { 16, 1, 1, 1, 1, 0 }; return f; }
static MSBDSceneDeskPoint at(void) { MSBDSceneDeskPoint p = { 0 }; p.onDisplay = 1; return p; }

int main(void) {
    // ---- when it is there ----
    MSBDSceneDeskFacts f = on(); int ok = MSBDSceneDeskWanted(&f);
    f.osMajor = 17; ok = ok && MSBDSceneDeskWanted(&f); f.osMajor = 18; ok = ok && MSBDSceneDeskWanted(&f);
    EXPECT(ok, "there on iPadOS 16, 17 and 18 with the engine, Finder and that display's switch on");
    f = on(); f.osMajor = 15; EXPECT(!MSBDSceneDeskWanted(&f), "never on iPadOS 15, which has its own");
    int off = 1;
    f = on(); f.scene = 0; off = off && !MSBDSceneDeskWanted(&f);
    f = on(); f.engine = 0; off = off && !MSBDSceneDeskWanted(&f);
    f = on(); f.finder = 0; off = off && !MSBDSceneDeskWanted(&f);
    f = on(); f.row = 0; off = off && !MSBDSceneDeskWanted(&f);
    f = on(); f.skipped = 1; off = off && !MSBDSceneDeskWanted(&f);
    EXPECT(off && !MSBDSceneDeskWanted(NULL), "not on a mirroring display, without the engine, without Finder, with its switch off, or turned off by the crash guard");

    // ---- the levels: SpringBoard's own there, read on 16.7.7 ----
    EXPECT(MSBD_SCENEDESK_LEVEL_DESKTOP > -3.0 && MSBD_SCENEDESK_LEVEL_DESKTOP < 0.0, "the desktop is over the wallpaper and under the scene's root");
    EXPECT(MSBDSceneDeskWindowLevel(0, 5.0) > MSBD_SCENEDESK_LEVEL_DESKTOP && MSBDSceneDeskWindowLevel(0, 5.0) < 0.0, "our windows behind the apps: over the desktop, under the stage");
    EXPECT(MSBDSceneDeskWindowLevel(1, 5.0) > 5.0 && MSBDSceneDeskWindowLevel(1, 5.0) < 10.0, "our windows in front: over the stage, under text effects, the Dock and the bar");

    // ---- what a press is for ----
    MSBDSceneDeskPoint p = at();
    EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceDesktop, "nothing there: the desktop");
    p.onDisplay = 0; p.oursThere = 1; EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceIPad, "a press on the iPad is the iPad's, whatever lies at that point there");
    p = at(); p.menuOpen = 1; p.oursThere = p.appThere = p.aboveTakes = 1; EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceMenu, "an open menu there takes every press");
    p = at(); p.overBar = 1; ok = MSBDSceneDeskPlace(&p) == kMSBDSDPlaceChrome; p = at(); p.aboveTakes = 1; p.oursThere = p.oursActive = 1;
    EXPECT(ok && MSBDSceneDeskPlace(&p) == kMSBDSDPlaceChrome, "the bar, the Dock and alerts are over our windows");
    p = at(); p.oursThere = 1; p.appThere = 1; p.oursActive = 1; EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceWindow, "our active window is in front of an app's");
    p.oursActive = 0; EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceApp, "... and behind it otherwise: the click is the app's");
    p.appThere = 0; EXPECT(MSBDSceneDeskPlace(&p) == kMSBDSDPlaceWindow, "our window behind, where no app's window covers it, takes a click");

    // ---- the active thing ----
    EXPECT(MSBDSceneDeskActiveAfter(kMSBDSDActiveApps, kMSBDSDPlaceWindow) == kMSBDSDActiveWindow && MSBDSceneDeskActiveAfter(kMSBDSDActiveWindow, kMSBDSDPlaceDesktop) == kMSBDSDActiveDesktop
           && MSBDSceneDeskActiveAfter(kMSBDSDActiveWindow, kMSBDSDPlaceApp) == kMSBDSDActiveApps && MSBDSceneDeskActiveAfter(kMSBDSDActiveDesktop, kMSBDSDPlaceIPad) == kMSBDSDActiveApps, "a press makes what it is on the active one");
    EXPECT(MSBDSceneDeskActiveAfter(kMSBDSDActiveWindow, kMSBDSDPlaceMenu) == kMSBDSDActiveWindow && MSBDSceneDeskActiveAfter(kMSBDSDActiveDesktop, kMSBDSDPlaceChrome) == kMSBDSDActiveDesktop, "the bar, the Dock and a menu change nothing");

    // ---- a window of ours opens where the user asked ----
    EXPECT(MSBDSceneDeskAsks(kMSBDSDPlaceDesktop) && MSBDSceneDeskAsks(kMSBDSDPlaceMenu) && MSBDSceneDeskAsks(kMSBDSDPlaceChrome) && MSBDSceneDeskAsks(kMSBDSDPlaceWindow) && !MSBDSceneDeskAsks(kMSBDSDPlaceApp) && !MSBDSceneDeskAsks(kMSBDSDPlaceIPad),
           "asked there: the desktop, a menu, the bar, the Dock and our windows there -- not an app's window, not the iPad");
    EXPECT(MSBDSceneDeskAskedOnIt(1, 0, 100.0, 100.2) && MSBDSceneDeskAskedOnIt(1, 0, 100.0, 101.5) && !MSBDSceneDeskAskedOnIt(1, 0, 100.0, 101.6), "... for a moment only");
    EXPECT(!MSBDSceneDeskAskedOnIt(0, 0, 100.0, 100.2) && !MSBDSceneDeskAskedOnIt(1, 1, 100.0, 100.2) && !MSBDSceneDeskAskedOnIt(1, 0, 0, 0.5) && !MSBDSceneDeskAskedOnIt(1, 0, 100.0, 99.0), "... never without that display, while locked, or before any press");

    // ---- a press on the bare desktop ----
    MSBDSceneDeskPress s = { 0 };
    EXPECT(MSBDSceneDeskPressMoved(&s, 50, 50) == kMSBDSDDoNothing && MSBDSceneDeskPressUp(&s, 0) == kMSBDSDDoNothing, "no press, no work");
    MSBDSceneDeskPressDown(&s, 100, 100);
    ok = MSBDSceneDeskPressMoved(&s, 102, 103) == kMSBDSDDoNothing;
    EXPECT(ok && MSBDSceneDeskPressUp(&s, 0) == kMSBDSDDoClick, "a press that hardly moves is a click");
    MSBDSceneDeskPressDown(&s, 100, 100);
    ok = MSBDSceneDeskPressMoved(&s, 105, 100) == kMSBDSDDoPress && s.x == 100 && s.y == 100; s.taken = 1;
    ok = ok && MSBDSceneDeskPressMoved(&s, 101, 100) == kMSBDSDDoDrag && MSBDSceneDeskPressMoved(&s, 300, 200) == kMSBDSDDoDrag;
    EXPECT(ok && MSBDSceneDeskPressUp(&s, 0) == kMSBDSDDoRelease && MSBDSceneDeskPressUp(&s, 0) == kMSBDSDDoNothing, "one that moves drags from where it came down, also back over that point, and lets go once");
    MSBDSceneDeskPressDown(&s, 100, 100); MSBDSceneDeskPressMoved(&s, 200, 100); s.taken = 1;
    EXPECT(MSBDSceneDeskPressUp(&s, 1) == kMSBDSDDoCancel, "a drag the system cuts off is given back, never let go where it stood");
    MSBDSceneDeskPressDown(&s, 100, 100); MSBDSceneDeskPressMoved(&s, 200, 100);
    ok = MSBDSceneDeskPressMoved(&s, 210, 100) == kMSBDSDDoNothing && MSBDSceneDeskPressUp(&s, 0) == kMSBDSDDoNothing;
    MSBDSceneDeskPressDown(&s, 100, 100);
    EXPECT(ok && MSBDSceneDeskPressUp(&s, 1) == kMSBDSDDoNothing, "a drag nothing took does nothing; a press cut off is no click");

    // ---- a key while SpringBoard has the keyboard for that display ----
    MSBDSceneDeskKey k = { .uikit = kMSBDSDUIKitAll, .field = kMSBDSDFieldLine, .code = 4, .letter = 'a' };
    ok = MSBDSceneDeskKeyTypes(&k); k.field = kMSBDSDFieldText; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 225; k.letter = 0; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 57; ok = ok && MSBDSceneDeskKeyTypes(&k);
    EXPECT(ok, "a letter, Shift and Caps Lock go to iPadOS, which types them into a name, a search or a note");
    k = (MSBDSceneDeskKey){ .uikit = kMSBDSDUIKitAll, .field = kMSBDSDFieldNone, .code = 4, .letter = 'a' }; ok = !MSBDSceneDeskKeyTypes(&k);
    k.field = kMSBDSDFieldText; k.uikit = 0; EXPECT(ok && !MSBDSceneDeskKeyTypes(&k) && !MSBDSceneDeskKeyTypes(NULL), "... never without a field, nor where UIKit would type into another window (iPadOS 18, the pointer on the iPad)");
    k = (MSBDSceneDeskKey){ .uikit = kMSBDSDUIKitAll, .field = kMSBDSDFieldLine, .code = 41 }; ok = !MSBDSceneDeskKeyTypes(&k); k.code = 40; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 82; ok = ok && !MSBDSceneDeskKeyTypes(&k); k.code = 80; ok = ok && MSBDSceneDeskKeyTypes(&k);
    k.field = kMSBDSDFieldText; k.code = 82; EXPECT(ok && MSBDSceneDeskKeyTypes(&k), "Esc ends the typing there, Up and Down from one line are the window's list; Return, Left, Right and a text's lines are iPadOS's");
    k = (MSBDSceneDeskKey){ .uikit = kMSBDSDUIKitText, .field = kMSBDSDFieldText, .code = 4, .letter = 'a' }; ok = MSBDSceneDeskKeyTypes(&k); k.letter = 0; k.code = 52; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 44; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 225; ok = ok && MSBDSceneDeskKeyTypes(&k);
    for (int c = 40; c <= 43; c++) { k.code = c; ok = ok && !MSBDSceneDeskKeyTypes(&k); }
    for (int c = 74; c <= 82; c++) { k.code = c; ok = ok && !MSBDSceneDeskKeyTypes(&k); }
    for (const int *c = (const int[]){ 57, 144, 145, 0 }; *c; c++) { k.code = *c; ok = ok && MSBDSceneDeskKeyTypes(&k); }   // (Caps Lock, Japanese and Korean)
    k.code = 88; ok = ok && !MSBDSceneDeskKeyTypes(&k); k.command = 1; k.letter = 'c'; k.code = 6; ok = ok && !MSBDSceneDeskKeyTypes(&k); k.command = 0; k.marked = 1; k.letter = 0; k.code = 40;
    EXPECT(ok && MSBDSceneDeskKeyTypes(&k), "the pointer rests on the iPad: letters, accents and Shift are still iPadOS's, Return, the arrows and Command keys ours (its key commands would be the iPad's), and a composition is its own to the end");
    k = (MSBDSceneDeskKey){ .uikit = kMSBDSDUIKitAll, .field = kMSBDSDFieldLine, .marked = 1, .code = 41 }; ok = MSBDSceneDeskKeyTypes(&k); k.code = 40; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 81; ok = ok && MSBDSceneDeskKeyTypes(&k);
    EXPECT(ok, "while it composes, Esc, Return and the arrows are the composition's");
    k = (MSBDSceneDeskKey){ .uikit = kMSBDSDUIKitAll, .field = kMSBDSDFieldText, .command = 1 }; ok = 1;
    for (const char *s1 = "acvxz"; *s1; s1++) { k.letter = *s1; ok = ok && MSBDSceneDeskKeyTypes(&k); }
    for (const char *s1 = "wfnsqtoi"; *s1; s1++) { k.letter = *s1; ok = ok && !MSBDSceneDeskKeyTypes(&k); }
    k.letter = 0; k.code = 42; ok = ok && MSBDSceneDeskKeyTypes(&k); k.code = 80; ok = ok && MSBDSceneDeskKeyTypes(&k); k.command = 0; k.control = 1; k.code = 44;
    EXPECT(ok && !MSBDSceneDeskKeyTypes(&k), "Command with A, C, V, X, Z, Delete and the arrows is the text's, any other the window's first; so is Control");
    MSBDSceneDeskKeysGiven g = { { 0 } };
    ok = !MSBDSceneDeskKeyGiven(&g, 4); MSBDSceneDeskKeyGive(&g, 4, 1); MSBDSceneDeskKeyGive(&g, 231, 1); ok = ok && MSBDSceneDeskKeyGiven(&g, 4) && MSBDSceneDeskKeyGiven(&g, 231) && !MSBDSceneDeskKeyGiven(&g, 5);
    MSBDSceneDeskKeyGive(&g, 4, 0); ok = ok && !MSBDSceneDeskKeyGiven(&g, 4) && MSBDSceneDeskKeyGiven(&g, 231); MSBDSceneDeskKeyGive(&g, -1, 1); MSBDSceneDeskKeyGive(&g, 256, 1);
    EXPECT(ok && !MSBDSceneDeskKeyGiven(&g, -1) && !MSBDSceneDeskKeyGiven(&g, 256), "a key iPadOS got is remembered until it is let go, each by itself");

    // ---- an app that comes to the front by itself ----
    EXPECT(MSBDSceneDeskAppCame(kMSBDSDActiveWindow, 1.0, 1, 0) && MSBDSceneDeskAppCame(kMSBDSDActiveDesktop, 1.0, 1, 0), "another app's window in front: ours step back");
    EXPECT(!MSBDSceneDeskAppCame(kMSBDSDActiveApps, 1.0, 1, 0) && !MSBDSceneDeskAppCame(kMSBDSDActiveWindow, 0.2, 1, 0) && !MSBDSceneDeskAppCame(kMSBDSDActiveWindow, 1.0, 0, 0) && !MSBDSceneDeskAppCame(kMSBDSDActiveWindow, 1.0, 1, 1),
           "not while an app is in front already, not in the moment ours came, not when nothing or the same window is in front");
    if (fails) printf("%d failed\n", fails);
    return fails != 0;
}
