// test-ext15edges.c -- see test-ext15edges.sh. A window of the iPadOS 15 desktop on an external display dragged by its edges and corners:
// common/TVWindowEdges.h, run on the Mac.
#include <stdio.h>
#include "TVWindowEdges.h"
#include "../statusbar/WindowMinSize.h"

static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)
static bool Is(CGRect a, CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return fabs(a.origin.x - x) < 0.001 && fabs(a.origin.y - y) < 0.001 && fabs(a.size.width - w) < 0.001 && fabs(a.size.height - h) < 0.001; }
static bool At(CGPoint a, CGFloat x, CGFloat y) { return fabs(a.x - x) < 0.001 && fabs(a.y - y) < 0.001; }

int main(void) {
    const CGFloat ks[3] = { 1, 1.5, 2 };   // (a 2560 x 1440 display, a 4K one, Larger Text there)
    int middle = 1, edges = 1, corners = 1, beside = 1, round = 1;
    for (int i = 0; i < 3; i++) {
        CGFloat k = ks[i]; CGRect f = CGRectMake(300 * k, 200 * k, 900 * k, 600 * k);
        #define S(X, Y) MSBDTVEdgeSides(f, CGPointMake((X) * k, (Y) * k), k)   // (in points of the desktop)
        if (S(750, 500) || S(304, 500) || S(1196, 500) || S(750, 204) || S(750, 796) || S(311, 211) || S(1189, 789)) middle = 0;
        if (S(300, 500) != 1 || S(296.5, 500) != 1 || S(302.5, 500) != 1 || S(1200, 500) != 2 || S(1203.5, 500) != 2 || S(750, 200) != 4 || S(750, 196.5) != 4 || S(750, 800) != 8 || S(750, 803.5) != 8) edges = 0;
        if (S(300, 200) != 5 || S(1200, 200) != 6 || S(300, 800) != 9 || S(1200, 800) != 10 || S(313, 200) != 5 || S(300, 213) != 5 || S(1187, 800) != 10 || S(1200, 787) != 10 || S(296.5, 803.5) != 9) corners = 0;
        if (S(295, 500) || S(1205, 500) || S(750, 195) || S(750, 805) || S(295, 200) || S(1205, 805)) beside = 0;
        if (S(303.5, 203.5) != 5 || S(1196.5, 203.5) != 6 || S(303.5, 796.5) != 9 || S(1196.5, 796.5) != 10) round = 0;   // (where the 12 pt round corner is seen)
        #undef S
    }
    CHECK(middle, "press: inside the window, its title strip and its app too, no side is taken");
    CHECK(edges, "press: each edge, a little outside and a little inside, at every scale");
    CHECK(corners, "press: near an edge's end it is the corner");
    CHECK(beside, "press: beside the window nothing is taken");
    CHECK(round, "press: the round corner a person sees is the corner");

    // a drag, in a 4K display's pixels (1.5 a point): the sides that are not dragged stand still
    CGRect f = CGRectMake(600, 300, 1200, 900), a; CGSize min = CGSizeMake(kMSBDWindowMinWidth * 1.5, (kMSBDWindowMinAppHeight + kMSBDWindowBarHeight) * 1.5);
    a = MSBDTVEdgeDragged(f, 1, CGPointMake(-150, 70), min, 36); CHECK(Is(a, 450, 300, 1350, 900), "drag: the left edge");
    a = MSBDTVEdgeDragged(f, 2, CGPointMake(-150, 70), min, 36); CHECK(Is(a, 600, 300, 1050, 900), "drag: the right edge");
    a = MSBDTVEdgeDragged(f, 4, CGPointMake(-150, 70), min, 36); CHECK(Is(a, 600, 370, 1200, 830), "drag: the top edge");
    a = MSBDTVEdgeDragged(f, 8, CGPointMake(-150, 70), min, 36); CHECK(Is(a, 600, 300, 1200, 970), "drag: the bottom edge");
    a = MSBDTVEdgeDragged(f, 1 | 4, CGPointMake(30, -60), min, 36); CHECK(Is(a, 630, 240, 1170, 960), "drag: the top left corner, the bottom right one stands still");
    a = MSBDTVEdgeDragged(f, 2 | 8, CGPointMake(30, -60), min, 36); CHECK(Is(a, 600, 300, 1230, 840), "drag: the bottom right corner, the top left one stands still");
    a = MSBDTVEdgeDragged(f, 1 | 4, CGPointMake(5000, 5000), min, 36); CHECK(Is(a, 1800 - min.width, 1200 - min.height, min.width, min.height), "drag: it stops at the smallest window, and does not push the other corner");
    a = MSBDTVEdgeDragged(f, 2 | 8, CGPointMake(-5000, -5000), min, 36); CHECK(Is(a, 600, 300, min.width, min.height), "drag: the same from the other corner");
    a = MSBDTVEdgeDragged(f, 4, CGPointMake(0, -5000), min, 36); CHECK(Is(a, 600, 36, 1200, 1164), "drag: the top edge stops at the menu bar");
    a = MSBDTVEdgeDragged(f, 1 | 8, CGPointZero, min, 36); CHECK(Is(a, 600, 300, 1200, 900), "drag: no way moved, nothing changed (a drag cut short)");

    // let go: the size goes to whole video pixels
    CGRect desk = CGRectMake(0, 36, 3840, 1980);
    CHECK(At(MSBDTVEdgeLands(CGRectMake(450, 300, 1350, 900), CGSizeMake(1344, 900), 1, desk, 1.5), 456, 300), "let go: dragged by the left edge, the right one stands still");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 300, 1050, 900), CGSizeMake(1056, 900), 2, desk, 1.5), 600, 300), "let go: dragged by the right edge, the left one stands still");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 370, 1200, 830), CGSizeMake(1200, 834), 4, desk, 1.5), 600, 366), "let go: dragged by the top edge, the bottom one stands still");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 300, 1230, 970), CGSizeMake(1224, 972), 10, desk, 1.5), 600, 300), "let go: dragged by the bottom right corner, the top left one stands still");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(0, 300, 1350, 900), CGSizeMake(1344, 900), 1, desk, 1.5), 0, 300), "let go: the left edge at the desktop's left edge stays there");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 300, 3240, 900), CGSizeMake(3240 - 9, 900), 2, desk, 1.5), 609, 300), "let go: the right edge at the desktop's right edge stays there");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 36, 1200, 1164), CGSizeMake(1200, 1158), 4, desk, 1.5), 600, 36), "let go: the top edge at the menu bar stays there");
    CHECK(At(MSBDTVEdgeLands(CGRectMake(600, 300, 1200, 1716), CGSizeMake(1200, 1710), 8, desk, 1.5), 600, 306), "let go: the bottom edge above the Dock stays there");
    return fails;
}
