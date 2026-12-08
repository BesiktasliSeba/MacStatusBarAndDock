// test-previewdecode.c -- Mac test of common/PreviewDecode.h (1.8.9.7): the size Quick Look's picture is decoded at. Run by
// test-previewdecode.sh.
#include <stdio.h>
#include "../common/PreviewDecode.h"
static int fails = 0, checks = 0;
static void Dbl(const char *what, double got, double want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %g, want %g)\n", what, got, want); } }
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
int main(void) {
    Dbl("the window as it opens, 680 x 560 pt on a 2x iPad -> 1360 px (was 2048)", MSBDPreviewDecodePx(680, 560, 2), 1360);
    Dbl("its content, 680 x 532 pt -> 1360 px", MSBDPreviewDecodePx(680, 532, 2), 1360);
    Dbl("a tall window, 400 x 900 pt -> its longer side: 1800 px", MSBDPreviewDecodePx(400, 900, 2), 1800);
    Dbl("the smallest window, 300 x 220 pt -> 600 px", MSBDPreviewDecodePx(300, 220, 2), 600);
    Dbl("a 3x screen, 680 x 560 pt -> 2040 px", MSBDPreviewDecodePx(680, 560, 3), 2040);
    Dbl("a TV at 1x, 680 x 560 pt -> 680 px", MSBDPreviewDecodePx(680, 560, 1), 680);
    Dbl("tiny, 100 x 80 pt at 2x -> at least 512 px", MSBDPreviewDecodePx(100, 80, 2), 512);
    Dbl("maximized on a 12.9 in iPad, 1366 x 1000 pt at 2x -> 2048 px, the most, as before (never more)", MSBDPreviewDecodePx(1366, 1000, 2), 2048);
    Dbl("fractional points round up (680.25 pt at 2x -> 1361 px)", MSBDPreviewDecodePx(680.25, 500, 2), 1361);
    Dbl("not laid out yet (0 x 0) -> 2048 px, as before", MSBDPreviewDecodePx(0, 0, 2), 2048);
    Dbl("no scale given (0) -> taken as 1x", MSBDPreviewDecodePx(700, 500, 0), 700);
    {   // never more than before, never less than the window shows (up to the cap)
        int bad = 0;
        for (int w = 1; w <= 1400; w += 7) for (int h = 1; h <= 1100; h += 11) for (int sc = 1; sc <= 3; sc++) {
            double px = MSBDPreviewDecodePx(w, h, sc), need = (w > h ? w : h) * sc;
            if (px > 2048 || px < 512 || (need <= 2048 && px < need)) bad++;
        }
        Int("every window from 1 to 1400 x 1100 pt at 1x-3x: 512..2048 px and never fewer than it shows (up to 2048)", bad, 0);
    }
    Dbl("a photo larger than asked comes back at the size asked: it stands for that size", MSBDPreviewDecodedPx(1360, 1360), 1360);
    Dbl("a photo smaller than asked (1000 px at 1360) is whole: never decoded again", MSBDPreviewDecodedPx(1360, 1000), 2048);
    Dbl("nothing came back (0): the size asked", MSBDPreviewDecodedPx(1360, 0), 1360);
    Int("the window grew to 1600 px over a 1360 px picture -> decoded again", MSBDPreviewRedecode(1360, 1600), 1);
    Int("the same size -> not again", MSBDPreviewRedecode(1360, 1360), 0);
    Int("smaller (a TV at 1x, or a smaller window) -> not again", MSBDPreviewRedecode(1360, 680), 0);
    Int("half a pixel more -> not again", MSBDPreviewRedecode(1360, 1360.4), 0);
    Int("a whole picture (2048) -> never again, whatever the window", MSBDPreviewRedecode(MSBDPreviewDecodedPx(1360, 1000), MSBDPreviewDecodePx(1366, 1024, 2)), 0);
    printf("%s: %d/%d\n", fails ? "test-previewdecode FAILED" : "test-previewdecode: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
