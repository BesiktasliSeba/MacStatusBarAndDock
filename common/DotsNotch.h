// DotsNotch.h: the menu titles go on past iPadOS's multitasking dots, as a MacBook's menu titles go on past its camera housing (1.8.9.7).
// Only where the dots really are in the bar: no window engine (stock multitasking), so iPadOS shows its three dots at the top middle of each
// app, over our bar. Each dots view in the bar is a zone the titles do not enter: its middle, the larger of its own half width and the touch
// area the bar leaves to it (kMSBDDotsTouchHalf each side, DMPointOnOneDots), and a title gap each side. A title that would reach into a zone
// starts right after it instead, and the titles after it follow as usual; what then no longer fits is left out as it always is. No zone (no
// dots in the bar, every engine user): the titles exactly as before.
// Plain C: tools/test-dotsnotch.sh runs its numbers on the Mac. x and widths in the bar's leading coordinates (right to left: mirrored by the caller).
#ifndef MSBD_DOTS_NOTCH_H
#define MSBD_DOTS_NOTCH_H

#define kMSBDNotchMax 4            // (Split View's two apps, a Slide Over app over them: three; one more for a moment while one goes)
#define kMSBDDotsTouchHalf 36.0    // (the touch area each side of the dots' middle that the status bar's hit test leaves to them)

typedef struct { int n; double lo[kMSBDNotchMax], hi[kMSBDNotchMax]; } MSBDNotch;   // (the zones, by where they start)

// One dots view's zone (mid: its middle; halfW: half its width; gap: the title gap at this Menu Bar Size).
static inline void MSBDNotchAdd(MSBDNotch *z, double mid, double halfW, double gap) {
    if (!z || z->n < 0 || z->n >= kMSBDNotchMax || mid != mid || halfW != halfW || gap != gap) return;
    double h = (halfW > kMSBDDotsTouchHalf ? halfW : kMSBDDotsTouchHalf) + (gap > 0.0 ? gap : 0.0);
    int i = z->n;
    while (i > 0 && z->lo[i - 1] > mid - h) { z->lo[i] = z->lo[i - 1]; z->hi[i] = z->hi[i - 1]; i--; }
    z->lo[i] = mid - h; z->hi[i] = mid + h; z->n++;
}

// Where a title w wide that would start at x starts: right after each zone it would reach into (no zone: x).
static inline double MSBDNotchSkip(const MSBDNotch *z, double x, double w) {
    if (!z) return x;
    for (int i = 0; i < z->n && i < kMSBDNotchMax; i++) if (x < z->hi[i] && x + w > z->lo[i]) x = z->hi[i];
    return x;
}

// How far the app's own name, starting at x, may go towards end (702): not over more than 45 % of the room, though always `least`, so that one long name leaves
// every menu after it its place; and not into the dots' zone while it can stop before it, or it started past the dots with an empty bar on their left. A name
// that fits is never cut: this is only a limit. Dots too close for that (the larger half of a Split View): the name goes on behind them, and
// its limit is counted from there: held to its 45 % from before them it had no place on either side, and its menu went with it.
static inline double MSBDBarNameEnd(const MSBDNotch *z, double x, double end, double least) {
    double room = (end - x) * 0.45, e = x + (room > least ? room : least);
    if (e > end) e = end;
    if (z) for (int i = 0; i < z->n && i < kMSBDNotchMax; i++) {
        if (x >= z->hi[i] || e <= z->lo[i]) continue;
        if (z->lo[i] - x >= least) { e = z->lo[i]; continue; }
        x = z->hi[i]; room = (end - x) * 0.45; e = x + (room > least ? room : least);
        if (e > end) e = end;
    }
    return x + (double)(long long)((e - x) * 2.0) / 2.0;   // (whole half points: a fraction put the next touch area a sixth of a point into the name's)
}

// Where a run of n titles ends, the first starting at x and each a gap after the one before, every one past the zones.
static inline double MSBDNotchRunEnd(const MSBDNotch *z, double x, const double *w, int n, double gap) {
    double end = x;
    for (int i = 0; i < n; i++) {
        double s = MSBDNotchSkip(z, i ? end + gap : x, w[i]);
        end = s + w[i];
    }
    return end;
}

// The dots' say in whether the date shows (common/BarEnds.h MSBDBarDateShows, a title gap added there): as if the titles ended a title gap before
// the end of the dots' own touch area. In a narrow half of Split View the Search and Control Center icons lay over the dots with the date there.
// leadNoDate: where the right end starts without the date; dots it covers even then ask for nothing. No dots: 0.
static inline double MSBDNotchDateEnd(const MSBDNotch *z, double leadNoDate, double gap) {
    double e = 0.0;
    for (int i = 0; z && i < z->n && i < kMSBDNotchMax; i++)
        if ((z->lo[i] + z->hi[i]) / 2.0 < leadNoDate && z->hi[i] - 2.0 * gap > e) e = z->hi[i] - 2.0 * gap;
    return e;
}

// Whether one of our own status icons, w wide from x on, has to go because of the dots (a bar without the time, Split View's second half: 320 pt wide
// on a 768 pt iPad, where the icons reach the middle). One that is tapped keeps out of the touch area, which is the dots'; one that only shows
// something (the mute icon) may stand in the outer half of it: the dots themselves are 11 pt each side of their middle. gap: the zones' title gap.
static inline int MSBDNotchTakesIcon(const MSBDNotch *z, double x, double w, double gap, int tapped) {
    double in = gap + (tapped ? 0.0 : kMSBDDotsTouchHalf / 2.0);
    for (int i = 0; z && i < z->n && i < kMSBDNotchMax; i++) if (x < z->hi[i] - in && x + w > z->lo[i] + in) return 1;
    return 0;
}

#endif
