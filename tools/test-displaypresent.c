// test-displaypresent.c: when Settings' Displays row and page are there (common/DisplayPresent.h). Run by tools/test-displaypresent.sh, which also
// breaks the rule in five places and wants this test to fail for each. Exit 0 when every check passes.
#include <stdio.h>
#include "DisplayPresent.h"
static int fails, checks;
static void ok(int c, const char *what) { checks++; if (!c) fails++; printf("%s  %s\n", c ? "PASS" : "FAIL", what); }
int main(void) {
    MSBDDisplayPresence p = MSBDDisplayPresenceStart(0);
    ok(!p.there && MSBDDisplayPresenceLook(&p, 0, 100) == 0 && !p.there, "no display at the start: not there, no look asked for");
    ok(MSBDDisplayPresenceLook(&p, 1, 110) == 0 && p.there, "a display connects: there at once, no look asked for");
    ok(MSBDDisplayPresenceLook(&p, 2, 111) == 0 && MSBDDisplayPresenceLook(&p, 1, 112) == 0 && p.there, "one of two goes: still there");
    double again = MSBDDisplayPresenceLook(&p, 0, 200);
    ok(p.there && again > 2.9 && again <= 3.0, "the last one goes: still said, one look in 3 seconds");
    ok(MSBDDisplayPresenceLook(&p, 1, 201.2) == 0 && p.there && !p.away, "back after 1.2 s (another input): nothing changed");
    ok(MSBDDisplayPresenceLook(&p, 1, 203) == 0 && p.there, "the look asked for before finds it there: still there");
    again = MSBDDisplayPresenceLook(&p, 0, 300);
    double mid = MSBDDisplayPresenceLook(&p, 0, 302);
    ok(p.there && mid > 0.9 && mid < 1.1, "a second disconnect note after 2 s does not start the time again");
    ok(MSBDDisplayPresenceLook(&p, 0, 303) == 0 && !p.there, "3 s away: gone");
    ok(MSBDDisplayPresenceLook(&p, 0, 400) == 0 && !p.there, "and it stays gone, with no look asked for");
    MSBDDisplayPresenceLook(&p, 1, 500); MSBDDisplayPresenceLook(&p, 0, 501); MSBDDisplayPresenceLook(&p, 1, 502); MSBDDisplayPresenceLook(&p, 0, 503);
    ok(MSBDDisplayPresenceLook(&p, 0, 504.5) > 1.4 && p.there, "away twice: each time has its own 3 seconds");
    p = MSBDDisplayPresenceStart(1);
    again = MSBDDisplayPresenceLook(&p, 0, 50.5);
    ok(p.there && again > 2.9, "SpringBoard starts again with a display said: 3 s from its first look");
    ok(MSBDDisplayPresenceLook(&p, 1, 51.5) == 0 && p.there, "... its screen comes: the row never left");
    p = MSBDDisplayPresenceStart(1);
    MSBDDisplayPresenceLook(&p, 0, 50.5);
    ok(MSBDDisplayPresenceLook(&p, 0, 53.6) == 0 && !p.there, "... unplugged meanwhile: gone after 3 s");
    ok(MSBDDisplayRowWanted(1) && !MSBDDisplayRowWanted(0) && !MSBDDisplayRowWanted(2), "the row: there for the word 1 only (0: nothing said)");
    ok(MSBDDisplayRowChange(false, 1) == 1 && MSBDDisplayRowChange(true, 0) == -1, "the row comes and goes with the word");
    ok(MSBDDisplayRowChange(true, 1) == 0 && MSBDDisplayRowChange(false, 0) == 0, "as it is already: the list is left alone");
    ok(MSBDDisplayPageCloses(true, 0) && !MSBDDisplayPageCloses(true, 1), "the page closes when its display goes, not before");
    ok(!MSBDDisplayPageCloses(false, 0), "a page opened with no display (an old link) stays");
    printf("%s: %d checks, %d failed\n", fails ? "FAILED" : "OK", checks, fails);
    return fails != 0;
}
