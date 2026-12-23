// test-appiconformat.c -- Mac test of common/AppIconFormat.h (1.9.3, E33): which of SpringBoard's app icon sizes is asked for, by the size
// the icon is shown at. Run by test-appiconformat.sh.
#include <stdio.h>
#include "../common/AppIconFormat.h"
static int fails = 0, checks = 0;
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
int main(void) {
    Int("the formats: 0 the small icon (Settings' rows), 2 the Home Screen's", kMSBDAppIconSmallFormat == 0 && kMSBDAppIconHomeFormat == 2, 1);
    Int("Finder's list rows, 18 pt -> the small icon", MSBDAppIconFormatFor(18.0), 0);
    Int("the Live Activity pill at the bar's usual scale (13 pt) -> the small icon", MSBDAppIconFormatFor(13.0), 0);
    Int("an app's icon on its folder in Finder's icon view (56 pt folder: 20.1 pt) -> the small icon", MSBDAppIconFormatFor(56.0 * 92.0 / 256.0), 0);
    Int("29 pt, the small icon's own size -> the small icon", MSBDAppIconFormatFor(29.0), 0);
    Int("29.01 pt -> the Home Screen's (never drawn larger than it is)", MSBDAppIconFormatFor(29.01), 2);
    Int("Force Quit's rows and notification rows, 30 pt -> the Home Screen's, as before", MSBDAppIconFormatFor(30.0), 2);
    Int("the Live Activity card, 36 pt -> the Home Screen's, as before", MSBDAppIconFormatFor(36.0), 2);
    Int("Finder's icon view, 56 pt -> the Home Screen's, as before", MSBDAppIconFormatFor(56.0), 2);
    Int("the About panel, 72 pt -> the Home Screen's, as before", MSBDAppIconFormatFor(72.0), 2);
    Int("no size (0) -> the Home Screen's, as before", MSBDAppIconFormatFor(0.0), 2);
    Int("a negative size -> the Home Screen's, as before", MSBDAppIconFormatFor(-5.0), 2);
    {   // every size from 0.5 to 200 pt: the small icon exactly up to 29 pt
        int bad = 0;
        for (int t = 1; t <= 400; t++) { double pt = t * 0.5; if (MSBDAppIconFormatFor(pt) != (pt <= 29.0 ? 0 : 2)) bad++; }
        Int("0.5 to 200 pt in half points: the small icon up to 29 pt, the Home Screen's above", bad, 0);
    }
    Int("a small icon 29 pt wide shown at 18 pt is kept", MSBDAppIconSmallKept(29.0, 18.0), 1);
    Int("... shown at 29 pt is kept", MSBDAppIconSmallKept(29.0, 29.0), 1);
    Int("a small icon narrower than shown (20 pt at 22 pt) is not kept: the Home Screen's is asked for", MSBDAppIconSmallKept(20.0, 22.0), 0);
    Int("no small icon (0 pt wide) is not kept", MSBDAppIconSmallKept(0.0, 18.0), 0);
    printf("%s: %d/%d\n", fails ? "test-appiconformat FAILED" : "test-appiconformat: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
