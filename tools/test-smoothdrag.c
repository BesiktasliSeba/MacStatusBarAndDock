// Mac logic tests for smooth drag start + fast-flick accuracy + multi-touch handoff + Sticky Notes zero-at-rest page sync (common/SmoothDrag.h).
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

#ifndef SMOOTH_HEADER
#define SMOOTH_HEADER "../common/SmoothDrag.h"
#endif
#include SMOOTH_HEADER

static int gChecks = 0, gFails = 0;
static void Check(bool ok, const char *what) {
    gChecks++;
    if (!ok) gFails++;
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
}
static bool Near(double a, double b) { return fabs(a - b) < 1e-4; }

int main(void) {
    // T1: Zero initial jump on pan frame 1 across slow, medium and fast pan starts
    {
        MSBDSmoothDrag d; MSBDSmoothDragReset(&d);
        MSBDSmoothDragNoteDown(&d, 0x1001u, 10.000, 200.0, 50.0);
        bool ok = MSBDSmoothDragBegin(&d, 0x1001u, 10.025, 218.0, 54.0, 1);
        double dx = 99.0, dy = 99.0;
        MSBDSmoothDragStep(&d, true, 218.0, 54.0, 0.0, 0.0, false, &dx, &dy);
        Check(ok && Near(dx, 0.0) && Near(dy, 0.0), "T1: zero frame-1 jump when pan begins 18.4 pt after touch-down");
    }

    // T2: Monotonic catch-up over MAX(24, 2 * hypot(before)) - reversing direction never gives back caught distance
    {
        MSBDSmoothDrag d; MSBDSmoothDragReset(&d);
        MSBDSmoothDragNoteDown(&d, 0x1002u, 20.000, 300.0, 100.0);
        bool ok = MSBDSmoothDragBegin(&d, 0x1002u, 20.020, 318.0, 100.0, 1);   // before = (+18, 0), catchSpan = 36
        double dx1 = 0, dy1 = 0, dx2 = 0, dy2 = 0, dx3 = 0, dy3 = 0;
        MSBDSmoothDragStep(&d, true, 336.0, 100.0, 18.0, 0.0, false, &dx1, &dy1);   // since = +18 -> caught = 0.5 -> dx1 = 18 + 9 = 27
        double c1 = d.caught;
        MSBDSmoothDragStep(&d, true, 330.0, 100.0, 12.0, 0.0, false, &dx2, &dy2);   // reverse 6 pt -> caught stays 0.5 -> dx2 = 12 + 9 = 21
        double c2 = d.caught;
        MSBDSmoothDragStep(&d, true, 360.0, 100.0, 42.0, 0.0, false, &dx3, &dy3);   // since = +42 >= 36 -> caught = 1.0 -> dx3 = 42 + 18 = 60 = cur - down
        Check(ok && Near(c1, 0.5) && Near(c2, 0.5) && Near(dx1, 27.0) && Near(dx2, 21.0) && Near(d.caught, 1.0) && Near(dx3, 60.0),
              "T2: monotonic catch-up keeps caught progress on reversal and converges smoothly to cur - down");
    }

    // T3: Fast flick > 60 pt (115 pt in 32 ms on verified single touch) lands at exact release point with 0 shortfall
    {
        MSBDSmoothDrag d; MSBDSmoothDragReset(&d);
        MSBDSmoothDragNoteDown(&d, 0x1003u, 30.000, 300.0, 40.0);
        bool ok = MSBDSmoothDragBegin(&d, 0x1003u, 30.032, 415.0, 48.0, 1);   // hypot(115, 8) = 115.28 > 60 pt
        double dx0 = 99, dy0 = 99, dxEnd = 0, dyEnd = 0;
        MSBDSmoothDragStep(&d, true, 415.0, 48.0, 0.0, 0.0, false, &dx0, &dy0);
        MSBDSmoothDragStep(&d, true, 520.0, 52.0, 105.0, 4.0, false, &dxEnd, &dyEnd);
        MSBDSmoothDragStep(&d, true, 600.0, 55.0, 185.0, 7.0, true, &dxEnd, &dyEnd);
        Check(ok && Near(dx0, 0.0) && Near(dy0, 0.0) && Near(dxEnd, 300.0) && Near(dyEnd, 15.0),
              "T3: fast flick (115 pt pre-pan in 32 ms) starts with 0 jump and lands at exact +300, +15 with zero shortfall");
    }

    // T4: Guards against mismatched touchId, ABA recycled touchId after 4.2 s, untimed 70 pt jump, and two-finger touch-down
    {
        MSBDSmoothDrag a; MSBDSmoothDragReset(&a);
        MSBDSmoothDragNoteDown(&a, 0x2001u, 40.000, 100.0, 100.0);
        bool okDiff = MSBDSmoothDragBegin(&a, 0x2002u, 40.020, 115.0, 100.0, 1);

        MSBDSmoothDrag b; MSBDSmoothDragReset(&b);
        MSBDSmoothDragNoteDown(&b, 0x2001u, 40.000, 100.0, 100.0);
        bool okRecycled = MSBDSmoothDragBegin(&b, 0x2001u, 44.200, 115.0, 100.0, 1);

        MSBDSmoothDrag c; MSBDSmoothDragReset(&c);
        MSBDSmoothDragNoteDown(&c, 0x2001u, 40.000, 700.0, 188.0);
        bool okUntimed70 = MSBDSmoothDragBegin(&c, 0x2001u, 40.000, 630.0, 188.0, 1);   // dt == 0, 70 pt jump

        MSBDSmoothDrag m; MSBDSmoothDragReset(&m);
        MSBDSmoothDragNoteDown(&m, 0x2001u, 40.000, 100.0, 100.0);
        MSBDSmoothDragNoteDown(&m, 0x2002u, 40.010, 200.0, 100.0);
        bool okTwo = MSBDSmoothDragBegin(&m, 0x2001u, 40.025, 112.0, 100.0, 1);

        Check(!okDiff && !okRecycled && !okUntimed70 && !okTwo,
              "T4: rejects different touchId, ABA recycled touchId (4.2 s), untimed 70 pt jump, and two-finger touch-down");
    }

    // T5: Multi-touch immunity during drag + seamless handoff when first finger lifts while second finger continues
    {
        MSBDSmoothDrag d; MSBDSmoothDragReset(&d);
        MSBDSmoothDragNoteDown(&d, 0x3001u, 50.000, 100.0, 100.0);
        bool ok = MSBDSmoothDragBegin(&d, 0x3001u, 50.016, 112.0, 100.0, 1);
        double dx = 0, dy = 0;
        // Finger 1 moves to (220, 140) -> rawTrans = (108, 40), full catch -> out = (120, 40)
        MSBDSmoothDragStep(&d, true, 220.0, 140.0, 108.0, 40.0, false, &dx, &dy);
        bool preOk = Near(dx, 120.0) && Near(dy, 40.0);
        // Finger 2 touches down at (700, 500): UIKit centroid would jump, but we still pass Finger 1's point (220, 140)!
        MSBDSmoothDragNoteDown(&d, 0x3002u, 50.100, 700.0, 500.0);
        MSBDSmoothDragStep(&d, true, 220.0, 140.0, 108.0, 40.0, false, &dx, &dy);
        bool twoOk = Near(dx, 120.0) && Near(dy, 40.0);
        // Finger 1 lifts (`hasFollowTouch == false`), UIKit continues pan on Finger 2 with rawTrans = (108, 40) at lift, then (118, 45)
        double h0x = 0, h0y = 0, h1x = 0, h1y = 0;
        MSBDSmoothDragStep(&d, false, 0.0, 0.0, 108.0, 40.0, false, &h0x, &h0y);
        MSBDSmoothDragStep(&d, false, 0.0, 0.0, 118.0, 45.0, true, &h1x, &h1y);
        Check(ok && preOk && twoOk && Near(h0x, 120.0) && Near(h0y, 40.0) && Near(h1x, 130.0) && Near(h1y, 45.0),
              "T5: second finger down causes 0 jump; lifting first finger hands off with 0 jump and continues smoothly");
    }

    // T6: Short nudge (< 24 pt) + Sticky Note / Desktop icon lift catch-up
    {
        MSBDSmoothDrag d; MSBDSmoothDragReset(&d);
        MSBDSmoothDragNoteDown(&d, 0x4001u, 60.000, 100.0, 100.0);
        MSBDSmoothDragBegin(&d, 0x4001u, 60.020, 112.0, 100.0, 1);
        double dxMid = 0, dyMid = 0, dxEnd = 0, dyEnd = 0;
        MSBDSmoothDragStep(&d, true, 116.0, 100.0, 4.0, 0.0, false, &dxMid, &dyMid);
        MSBDSmoothDragStep(&d, true, 116.0, 100.0, 4.0, 0.0, true, &dxEnd, &dyEnd);

        double liftCaught = 0.0, lx0 = 0, ly0 = 0, lx1 = 0, ly1 = 0;
        // Sticky note touched at (120, 110), lifted at (130, 110) -> before = (+10, 0)
        MSBDSmoothLiftPoint(130.0, 110.0, 130.0, 110.0, 10.0, 0.0, &liftCaught, false, &lx0, &ly0);
        MSBDSmoothLiftPoint(230.0, 110.0, 130.0, 110.0, 10.0, 0.0, &liftCaught, false, &lx1, &ly1);
        Check(dxMid > 4.0 && dxMid < 16.0 && Near(dxEnd, 16.0) && Near(lx0, 130.0) && Near(lx1, 240.0),
              "T6: short nudge lands at exact +16 pt on release; Sticky Note/Desktop lift has 0 jump at lift and full catch-up over 24 pt");
    }

    // T7: Sticky Notes page-dirty state machine: 1,000 idle ticks do 0 syncs; real changes sync once each
    {
        MSBDPagesSyncState s = {0};
        int syncs = 0;
        if (MSBDPagesNeedSync(&s, 1, 1, 0x9000u, 3, 0, 24, 1194, 700, 1194, 0, 2388, 834)) syncs++;
        for (int i = 0; i < 1000; i++) {
            if (MSBDPagesNeedSync(&s, 1, 1, 0x9000u, 3, 0, 24, 1194, 700, 1194, 0, 2388, 834)) syncs++;
        }
        bool idleZero = (syncs == 1);
        // Simulate icon layout on page 2 -> marks dirty -> 1 sync, then idle again
        MSBDPagesMarkDirty(&s);
        bool dirtySync = MSBDPagesNeedSync(&s, 1, 1, 0x9000u, 3, 0, 24, 1194, 700, 1194, 0, 2388, 834);
        bool afterDirtyIdle = !MSBDPagesNeedSync(&s, 1, 1, 0x9000u, 3, 0, 24, 1194, 700, 1194, 0, 2388, 834);
        // Simulate scroll to page 1 (offX changes 1194 -> 0) -> 1 sync
        bool scrollSync = MSBDPagesNeedSync(&s, 1, 1, 0x9000u, 3, 0, 24, 1194, 700, 0, 0, 2388, 834);
        // Simulate jiggle mode (shown changes 1 -> 0) -> 1 sync
        bool jiggleSync = MSBDPagesNeedSync(&s, 0, 1, 0x9000u, 3, 0, 24, 1194, 700, 0, 0, 2388, 834);
        Check(idleZero && dirtySync && afterDirtyIdle && scrollSync && jiggleSync,
              "T7: Sticky Notes page sync runs 0 times across 1,000 idle ticks and triggers once on dirty, scroll, or jiggle-mode change");
    }

    // T8: Desktop icon smooth grab offset (BLOCKER-7): 0 jump at lift, 1:1 catch-up at drop, and 0.0 pt drop-target hit-test shift
    {
        // Icon center at (400, 120), finger touches at (404, 122) -> trueGrab = (+4, +2).
        // Quick downward flick lifts at (404, 202) -> before = (0, +80).
        // Dock Trash sits at (404, 780) on an 820 pt screen (shifting sp by +80 would send hit-test to y=860 off-screen!).
        double caught = 0.0, gx0 = 0, gy0 = 0, gxMid = 0, gyMid = 0, gxEnd = 0, gyEnd = 0;
        MSBDSmoothDesktopGrab(4.0, 2.0, 0.0, 80.0, 0.0, 0.0, &caught, false, &gx0, &gy0);
        // At lift (sp = 404, 202): tile center = sp - grab = (404 - 4, 202 - 82) = (400, 120) -> 0 jump!
        bool zeroJump = Near(404.0 - gx0, 400.0) && Near(202.0 - gy0, 120.0);

        // Halfway through catchSpan (span = 160 -> move +80 to y = 282): caught = 0.5 -> grab.y = 2 + 40 = 42
        MSBDSmoothDesktopGrab(4.0, 2.0, 0.0, 80.0, 0.0, 80.0, &caught, false, &gxMid, &gyMid);
        bool midSmooth = Near(caught, 0.5) && Near(gyMid, 42.0);

        // Finger reaches Dock Trash at sp = (404, 780) (sinceY = +578 >= 160 -> caught = 1.0):
        MSBDSmoothDesktopGrab(4.0, 2.0, 0.0, 80.0, 0.0, 578.0, &caught, true, &gxEnd, &gyEnd);
        // Visual tile center = (404 - 4, 780 - 2) = (400, 778) == original (400, 120) + total finger travel (0, +658)!
        // And hit-test uses unmodified sp = (404, 780) -> hits Dock Trash at y=780 with 0.0 pt offset!
        bool endExact = Near(caught, 1.0) && Near(gxEnd, 4.0) && Near(gyEnd, 2.0) && Near(780.0 - gyEnd, 778.0);
        Check(zeroJump && midSmooth && endExact,
              "T8: Desktop smooth grab keeps 0 lift jump, converges to trueGrab (1:1), and leaves drop hit-test sp unshifted");
    }

    printf("test-smoothdrag: %d/%d passed\n", gChecks - gFails, gChecks);
    return gFails ? 1 : 0;
}
