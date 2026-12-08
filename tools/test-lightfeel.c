// test-lightfeel.c -- Mac test of common/LightFeel.h (1.8.9.7): the traffic lights' symbols fade, the finger's pill shadow is made again only when
// its size moved. Run by test-lightfeel.sh.
#include <stdio.h>
#include "../common/LightFeel.h"
static int fails = 0;
static void Near(const char *what, double got, double want) { if (fabs(got - want) < 1e-12) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %g, want %g)\n", what, got, want); } }
int main(void) {
#if !MSBD_FEEL_FB11_SHIPPED
    Near("held: no fade", MSBDLightGlyphFade(1, 0, 1), 0);
    Near("held: the shadow made every time", MSBDLightShadowStale(80, 30, 80, 30), 1);
    return fails ? 1 : 0;
#else
    Near("lit (a finger down, a pointer over the three): 0.10 s in", MSBDLightGlyphFade(1, 0, 1), 0.10);
    Near("unlit: 0.12 s out", MSBDLightGlyphFade(1, 1, 0), 0.12);
    Near("lit again while lit (a refresh: the active app changed): at once", MSBDLightGlyphFade(1, 1, 1), 0.0);
    Near("unlit while unlit (a refresh): at once", MSBDLightGlyphFade(1, 0, 0), 0.0);
    Near("a new set, shown lit: at once (nothing to fade from)", MSBDLightGlyphFade(0, 0, 1), 0.0);
    Near("a new set, shown unlit: at once", MSBDLightGlyphFade(0, 0, 0), 0.0);
    Near("any non-zero lit counts as lit (BOOL from a property)", MSBDLightGlyphFade(1, 0, 2), 0.10);
    Near("... and as the last state", MSBDLightGlyphFade(1, 5, 1), 0.0);
    Near("the pill's first layout: shadow made", MSBDLightShadowStale(0, 0, 82, 28), 1);
    Near("the same size: kept", MSBDLightShadowStale(82, 28, 82, 28), 0);
    Near("0.3 pt wider (a finger move): kept", MSBDLightShadowStale(82, 28, 82.3, 28), 0);
    Near("0.49 pt taller: kept", MSBDLightShadowStale(82, 28, 82, 28.49), 0);
    Near("0.5 pt wider: made again", MSBDLightShadowStale(82, 28, 82.5, 28), 1);
    Near("narrower by 2 pt: made again", MSBDLightShadowStale(84, 28, 82, 28), 1);
    Near("taller by 1 pt: made again", MSBDLightShadowStale(82, 28, 82, 29), 1);
    Near("a size that is not a number: made again (never kept wrong)", MSBDLightShadowStale(82, 28, NAN, 28), 1);
    Near("no last width (a pill opening or closing reset it): made", MSBDLightShadowStale(0, 28, 82, 28), 1);
    Near("no last height: made", MSBDLightShadowStale(82, 0, 82, 28), 1);
    // a finger slide across three lights (measured from common/LightMagnify.h: the pill grows 82 -> 91 pt): far fewer shadows than moves
    int made = 0, moves = 0; double lw = 0, lh = 0;
    for (double w = 81.8; w <= 91.3; w += 0.08, moves++) if (MSBDLightShadowStale(lw, lh, w, 30)) { made++; lw = w; lh = 30; }
    printf("%s  a 9.5 pt growth in %d moves made %d shadow paths\n", made <= 20 && moves >= 100 ? "PASS" : "FAIL", moves, made); if (!(made <= 20 && moves >= 100)) fails++;
    return fails ? 1 : 0;
#endif
}
