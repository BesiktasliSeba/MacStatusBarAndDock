// test-sidedockfill.c -- Strict C11 + ASan/UBSan test of Side Dock full height & packing (1.8.9.4, common/DockSide.h):
// full height below the live menu bar, balanced margins, magnification clearance, macOS-style tight side spacing,
// slight inner-edge extension within the 1.20 max-size rule, transient auto-hide hover stability, and full slot-packing sweep.
#include <stdio.h>
#include <stdlib.h>
#include "../common/DockSide.h"

typedef struct { double downloadsX, trashX, growth; int count; } MSBDDockEnd;
static MSBDDockEnd MSBDDockEndLayout(double first, double side, double spacing, double ownFirst, bool downloads, bool trash) {
    MSBDDockEnd e = { -1.0, -1.0, 0.0, 0 };
    double x = first;
    if (downloads) { e.downloadsX = x; e.growth += (e.count == 0 && ownFirst >= 0.0) ? ownFirst : side + spacing; e.count++; x += side + spacing; }
    if (trash) { e.trashX = x; e.growth += (e.count == 0 && ownFirst >= 0.0) ? ownFirst : side + spacing; e.count++; x += side + spacing; }
    return e;
}

static int gChecks = 0, gFails = 0;

static void Check(int cond, const char *msg) {
    gChecks++;
    if (!cond) {
        gFails++;
        printf("FAIL  %s\n", msg);
    }
}

static int Near(double a, double b, double eps) {
    return fabs(a - b) <= eps;
}

typedef struct {
    const char *name;
    double x, y, w, h;
} SimItem;

static CGRect MirrorRect(CGRect r, double w) {
    if (!CGRectIsEmpty(r) || r.size.height > 0.0) r.origin.x = w - r.origin.x - r.size.width;
    return r;
}

static void MirrorRaw(MSBDDockSideRawMetrics *m) {
    double w = m->platter.size.width;
    m->userList = MirrorRect(m->userList, w);
    m->recentsList = MirrorRect(m->recentsList, w);
    m->libraryIcon = MirrorRect(m->libraryIcon, w);
    m->divider = MirrorRect(m->divider, w);
    double t = m->padLeft;
    m->padLeft = m->padRight;
    m->padRight = t;
}

static MSBDDockSideRawMetrics MakeStock(int nu, int nr, bool showLib, double w0, double sp0, bool roundLib2x) {
    MSBDDockSideRawMetrics m;
    memset(&m, 0, sizeof(m));
    m.spacing = sp0;
    m.iconScale = w0 / 60.0;
    m.padTop = sp0;
    m.padBottom = sp0;
    m.padLeft = sp0;
    m.padRight = sp0;
    double h = w0 + 2.0 * sp0;
    double uw = nu > 0 ? sp0 + (double)nu * (w0 + sp0) : 0.0;
    m.userList = CGRectMake(0.0, 0.0, uw, h);
    m.divider = CGRectMake(uw, sp0 + 5.0, 1.0, w0 - 10.0);
    double rw = nr > 0 ? sp0 + (double)nr * (w0 + sp0) : 0.0;
    m.recentsList = CGRectMake(CGRectGetMaxX(m.divider) - 0.1, 0.0, rw, h);
    double libW = roundLib2x ? floor(w0 * 2.0) / 2.0 : w0;
    double libX = nr > 0 ? CGRectGetMaxX(m.recentsList) : CGRectGetMaxX(m.divider) + sp0;
    m.libraryIcon = showLib ? CGRectMake(libX, sp0, libW, libW) : CGRectMake(CGRectGetMaxX(m.recentsList), sp0, 0.0, libW);
    double end = showLib ? CGRectGetMaxX(m.libraryIcon) + sp0 : (nr > 0 ? CGRectGetMaxX(m.recentsList) : uw);
    m.platter = CGRectMake(400.0 - end / 2.0, 800.0, end, h);
    return m;
}

static int CmpItem(const void *a, const void *b) {
    double d = ((const SimItem *)a)->x - ((const SimItem *)b)->x;
    return d < 0.0 ? -1 : (d > 0.0 ? 1 : 0);
}

int main(void) {
    // 1. Full height & live menu bar sizes (Small 20/24, Medium 30, Large 37, Hidden 0)
    Check(Near(kMSBDDockSideEndMargin, 4.0, 1e-6), "end margin is 4.0 pt (macOS comfortable gap)");
    Check(Near(MSBDDockSideLength(1024.0, 24.0), 992.0, 1e-6), "12.9-inch Small 24 pt bar -> 992 pt");
    Check(Near(MSBDDockSideLength(1024.0, 30.0), 986.0, 1e-6), "12.9-inch Medium 30 pt bar -> 986 pt");
    Check(Near(MSBDDockSideLength(1024.0, 37.0), 979.0, 1e-6), "12.9-inch Large 37 pt bar -> 979 pt");
    Check(Near(MSBDDockSideLength(1024.0, 0.0), 1016.0, 1e-6), "12.9-inch hidden bar (0 pt) -> 1016 pt");
    Check(Near(MSBDDockSideLength(834.0, 24.0), 802.0, 1e-6), "11-inch Small 24 pt bar -> 802 pt");
    Check(Near(MSBDDockSideLength(834.0, 30.0), 796.0, 1e-6), "11-inch Medium 30 pt bar -> 796 pt");
    Check(Near(MSBDDockSideLength(834.0, 37.0), 789.0, 1e-6), "11-inch Large 37 pt bar -> 789 pt");
    Check(Near(MSBDDockSideLength(834.0, 0.0), 826.0, 1e-6), "11-inch hidden bar (0 pt) -> 826 pt");
    Check(Near(MSBDDockSideLength(768.0, 20.0), 740.0, 1e-6), "Home-button Small 20 pt bar -> 740 pt");

    // 2. Effective bar height helper (including NAN/INF/hidden)
    Check(Near(MSBDDockSideEffectiveBar(37.0, false), 37.0, 1e-6), "visible Large bar -> 37.0");
    Check(Near(MSBDDockSideEffectiveBar(37.0, true), 0.0, 1e-6), "hidden Large bar -> 0.0 (never clamped to 24)");
    Check(Near(MSBDDockSideEffectiveBar(0.0, false), 0.0, 1e-6), "0.0 bar -> 0.0 (never clamped to 24)");
    Check(Near(MSBDDockSideEffectiveBar(-5.0, false), 0.0, 1e-6), "negative bar -> 0.0");
    Check(Near(MSBDDockSideEffectiveBar(NAN, false), 0.0, 1e-6), "NAN bar -> 0.0");
    Check(Near(MSBDDockSideEffectiveBar(INFINITY, false), 0.0, 1e-6), "INF bar -> 0.0");

    // 3. Magnification headroom: zero resting shrinkage at normal mag (1.0..1.35), >= 2.0 pt clearance at extreme mag (2.0..3.0)
    {
        double H = 834.0, bar = 30.0, platterW = 1107.0, iconW = 45.5, endInset = 7.15;
        double fOff = MSBDDockSideRoomFor(H, bar, platterW, 1.0, endInset, 0.0);
        double f122 = MSBDDockSideRoomFor(H, bar, platterW, 1.0, endInset, (1.22 - 1.0) * iconW);
        double f135 = MSBDDockSideRoomFor(H, bar, platterW, 1.0, endInset, (1.35 - 1.0) * iconW);
        Check(Near(fOff, f122, 1e-9), "mag 1.22 wastes 0.0 pt of resting platter length");
        Check(Near(fOff, f135, 1e-9), "mag 1.35 wastes 0.0 pt of resting platter length");
        double wFull = (platterW - 1.0) * f122 + 1.0;
        double xFull = MSBDDockSidePlatterX(H, bar, wFull);
        Check(Near(xFull - bar, 4.0, 1e-6) && Near(H - (xFull + wFull), 4.0, 1e-6), "balanced 4.0 pt top and bottom margins at full height");

        double mags[3] = { 2.0, 2.5, 3.0 };
        for (int i = 0; i < 3; i++) {
            double mag = mags[i];
            double fM = MSBDDockSideRoomFor(H, bar, platterW, 1.0, endInset, (mag - 1.0) * iconW);
            double wM = (platterW - 1.0) * fM + 1.0;
            double xM = MSBDDockSidePlatterX(H, bar, wM);
            double topIconCenter = xM + (endInset + 0.5 * iconW) * fM;
            double botIconCenter = xM + wM - (endInset + 0.5 * iconW) * fM;
            double halfMag = 0.5 * mag * iconW * fM;
            Check(topIconCenter - halfMag >= bar + kMSBDDockSideMagClear - 0.02, "extreme mag top icon >= 2.0 pt clear of menu bar");
            Check(botIconCenter + halfMag <= H - kMSBDDockSideMagClear + 0.02, "extreme mag bottom icon >= 2.0 pt clear of bottom edge");
            Check(Near((topIconCenter - halfMag) - bar, H - (botIconCenter + halfMag), 1e-5), "extreme mag top and bottom clearances balanced");
        }
        // Non-finite guards
        Check(isfinite(MSBDDockSideRoomFor(NAN, 24.0, 800.0, 0.0, 7.0, 10.0)), "NAN screenHeight returns finite scale");
        Check(isfinite(MSBDDockSideRoomFor(834.0, 24.0, NAN, 0.0, 7.0, 10.0)), "NAN platterLength returns finite scale");
        Check(isfinite(MSBDDockSideRoomFor(834.0, 24.0, 0.0, 0.0, 7.0, 10.0)), "0 platterLength returns finite scale");
    }

    // 4. Icon size = min(height-limited, thickness-limited): slight boost (+6%), max-size cap (1.20), smooth 30-icon scaling (no 2.5 cliff)
    {
        double f085 = MSBDDockSideTargetScale(0.85, true, 1.05, 62.0, 46.0);
        double f120 = MSBDDockSideTargetScale(1.20, true, 1.05, 62.0, 46.0);
        Check(Near(f085, 0.85 * 1.06 * (62.0 / 46.0), 1e-6), "0.85 gets +6% slight inner-edge boost x refShare");
        Check(Near(f120, 1.20 * (62.0 / 46.0), 1e-6), "1.20 max is capped at 1.20 x refShare (never exceeds Bottom Dock max)");
        // Smoothness across 20..30 icons where refIconH / baseIconW crosses 2.5
        double prevIconPt = 999.0;
        for (int n = 10; n <= 30; n++) {
            double baseW = fmax(18.0, 62.0 - 2.2 * (double)(n - 10));   // crosses 62/2.5 = 24.8 around n = 27
            double ts = MSBDDockSideTargetScale(0.85, true, 1.15, 62.0, baseW);
            double iconPt = baseW * ts;
            Check(fabs(iconPt - prevIconPt) < 5.0 || prevIconPt > 900.0, "no cliff discontinuity across refShare = 2.5");
            prevIconPt = iconPt;
        }
        // Packing curve on 12.9-inch (1024, bar 24): show more apps at same size first, then shrink only when full
        double sizeAt6 = 0.0, sizeAt11 = 0.0, sizeAt19 = 0.0;
        for (int apps = 4; apps <= 20; apps++) {
            MSBDDockSideRawMetrics raw = MakeStock(apps, 3, true, 46.0, 13.0, false);
            Check(MSBDDockSideCompactRaw(&raw, 46.0, kMSBDDockSideSpacingShare, apps, 3), "compact succeeds across 4..20 apps");
            double ts = MSBDDockSideTargetScale(0.85, true, 1.25, 62.0, 46.0);
            MSBDDockSidePlace pl = MSBDDockSidePlacement(1024.0, 24.0, 24.0, raw.platter.size.width, 0.0, raw.spacing, 0.22 * 46.0, ts);
            double drawn = 46.0 * pl.scaleLong;
            if (apps == 4) sizeAt6 = drawn;
            if (apps == 11) sizeAt11 = drawn;
            if (apps == 19) sizeAt19 = drawn;
        }
        Check(Near(sizeAt6, sizeAt11, 1e-6), "4..11 user apps (+3 recents + Library = 15 items) keep exact same icon size first");
        Check(sizeAt19 < sizeAt11 && sizeAt19 > 37.0, "when full (23 items), shrinks smoothly while keeping >37 pt icons on 12.9-inch (vs 33 pt before)");
    }

    // 5. Quantitative gain on 11-inch landscape (21 items, 834 pt, 30 pt bar) and 12.9-inch landscape (19 items, 1024 pt, 37 pt bar)
    {
        // 11-inch: 13 user apps + 4 recents + Library + Finder + Downloads + Trash = 21 items
        MSBDDockSideRawMetrics s11 = MakeStock(13, 4, true, 45.5, 13.0, false);
        Check(MSBDDockSideCompactRaw(&s11, 45.5, kMSBDDockSideSpacingShare, 13, 4), "11-inch 21-item compact");
        double s11PlatterUnscaled = s11.platter.size.width + (45.5 + s11.spacing) + (2.0 * (45.5 + s11.spacing) + s11.spacing + 1.0);
        double s11Target = MSBDDockSideTargetScale(1.20, true, 1.06, 60.0, 45.5);
        MSBDDockSidePlace p11 = MSBDDockSidePlacement(834.0, 30.0, 30.0, s11PlatterUnscaled, 1.0, s11.spacing, 0.221 * 45.5, s11Target);
        double s11IconAfter = 45.5 * p11.scaleLong;
        double s11LenAfter = (s11PlatterUnscaled - 1.0) * p11.scaleLong + 1.0;
        Check(Near(s11LenAfter, 796.0, 0.05), "11-inch platter uses full 796.0 pt height (was 785.7 pt)");
        Check(s11IconAfter > 32.5, "11-inch 21-item icon grows from 28.5 pt to >32.5 pt (+15%+)");
        MSBDDockSidePlace p11Hidden = MSBDDockSidePlacement(834.0, 0.0, 0.0, s11PlatterUnscaled, 1.0, s11.spacing, 0.221 * 45.5, s11Target);
        Check(Near((s11PlatterUnscaled - 1.0) * p11Hidden.scaleLong + 1.0, 826.0, 0.05), "11-inch hidden bar uses full 826.0 pt height");

        // Transient auto-hide hover on 11-inch: layoutBar = 0, revealBar = 30
        MSBDDockSidePlace p11Hover = MSBDDockSidePlacement(834.0, 0.0, 30.0, s11PlatterUnscaled, 1.0, s11.spacing, 0.221 * 45.5, s11Target);
        Check(p11Hover.transientClamp, "11-inch full Dock marks transientClamp on auto-hide hover");
        Check(Near(p11Hover.scaleCross, p11Hidden.scaleCross, 1e-9), "11-inch transient hover keeps 0.000 pt platter thickness change (no window thrash)");
        Check(p11Hover.platterX >= 30.0 + kMSBDDockSideEndMargin - 0.01, "11-inch transient hover clears revealed 30 pt menu bar by >= 4.0 pt");

        // Short Dock on auto-hide hover: 0.0 pt vertical move, 0.0 pt scale change
        MSBDDockSidePlace pShortRest = MSBDDockSidePlacement(1024.0, 0.0, 0.0, 420.0, 0.0, 7.15, 10.0, 1.2);
        MSBDDockSidePlace pShortHover = MSBDDockSidePlacement(1024.0, 0.0, 37.0, 420.0, 0.0, 7.15, 10.0, 1.2);
        Check(Near(pShortRest.platterX, pShortHover.platterX, 1e-9) && Near(pShortRest.scaleLong, pShortHover.scaleLong, 1e-9),
              "short Side Dock does not bob when auto-hidden menu bar reveals");

        // Medium-tall Dock on auto-hide hover: slides clear without shrinking scaleLong or scaleCross
        MSBDDockSidePlace pMedRest = MSBDDockSidePlacement(1024.0, 0.0, 0.0, 800.0, 0.0, 7.15, 10.0, 1.2);   // w0 = 960, x0 = 32 < 37+4=41, 41+960=1001 <= 1020
        MSBDDockSidePlace pMedHover = MSBDDockSidePlacement(1024.0, 0.0, 37.0, 800.0, 0.0, 7.15, 10.0, 1.2);
        Check(!pMedHover.transientClamp && Near(pMedRest.scaleLong, pMedHover.scaleLong, 1e-9) && Near(pMedHover.platterX, 41.0, 1e-6),
              "medium-tall Side Dock slides to 41.0 pt without shrinking icons or platter thickness");
    }

    // 6. Exhaustive combinatorial layout sweep (Finder, LaunchpadLeft, Recents, Library on/off, Downloads, Trash, RTL, @2x rounding, transient hover)
    int comboCount = 0;
    int userCounts[5] = { 0, 1, 6, 13, 24 };
    int recCounts[3] = { 0, 1, 4 };
    for (int ui = 0; ui < 5; ui++)
    for (int ri = 0; ri < 3; ri++)
    for (int showLib = 0; showLib < 2; showLib++)
    for (int fin = 0; fin < 2; fin++)
    for (int lpl = 0; lpl < 2; lpl++)
    for (int dl = 0; dl < 2; dl++)
    for (int tr = 0; tr < 2; tr++)
    for (int rtl = 0; rtl < 2; rtl++)
    for (int r2x = 0; r2x < 2; r2x++) {
        int nu = userCounts[ui], nr = recCounts[ri];
        if (nu == 0 && nr == 0 && !showLib && !fin && !dl && !tr) continue;
        double w0 = 45.5, sp0 = 13.0;
        MSBDDockSideRawMetrics m = MakeStock(nu, nr, showLib != 0, w0, sp0, r2x != 0);
        if (rtl) MirrorRaw(&m);
        if (rtl) MirrorRaw(&m);   // normalized LTR in getMetrics:forBounds:
        double hiddenSide = (!showLib && m.libraryIcon.size.height >= 8.0) ? m.libraryIcon.size.height : 0.0;
        double stockW = m.libraryIcon.size.width >= 8.0 ? m.libraryIcon.size.width : (hiddenSide > 0.0 ? hiddenSide : w0);
        // Test both known counts and inferred (-1) counts!
        MSBDDockSideRawMetrics mInf = m;
        bool okKnown = MSBDDockSideCompactRaw(&m, stockW, kMSBDDockSideSpacingShare, nu, nr);
        bool okInf = (nu == 0 && nr == 0 && !showLib) ? true : MSBDDockSideCompactRaw(&mInf, stockW, kMSBDDockSideSpacingShare, -1, -1);
        if (!okKnown || !okInf) {
            Check(0, "MSBDDockSideCompactRaw failed on valid stock combination");
            continue;
        }
        // Replicate Dock.x slot placement in LTR
        CGRect finderSlot = CGRectZero;
        CGSize icon = m.libraryIcon.size.width >= 1.0 ? m.libraryIcon.size : CGSizeMake(stockW, stockW);
        if (fin) {
            double extra = icon.width + m.spacing;
            finderSlot = CGRectMake(m.userList.origin.x + m.spacing, m.userList.origin.y + (m.userList.size.height - icon.height) / 2.0, icon.width, icon.height);
            m.userList.origin.x += extra; m.divider.origin.x += extra; m.recentsList.origin.x += extra; m.libraryIcon.origin.x += extra;
            m.platter.size.width += extra; m.platter.origin.x -= extra / 2.0;
        }
        bool lpLeft = false;
        CGRect libEnd = m.libraryIcon;
        if (lpl && m.libraryIcon.size.width >= 8.0) {
            lpLeft = true;
            double extra = m.libraryIcon.size.width + m.spacing;
            double startX = finderSlot.size.width >= 1.0 ? CGRectGetMaxX(finderSlot) + m.spacing : m.userList.origin.x + m.spacing;
            libEnd.origin.x += extra;
            m.libraryIcon.origin.x = startX;
            m.userList.origin.x += extra; m.divider.origin.x += extra; m.recentsList.origin.x += extra;
        }
        CGRect slot = lpLeft ? libEnd : m.libraryIcon;
        bool wantEnd = dl || tr;
        double ownExtra = -1.0;
        if (!lpLeft && wantEnd && stockW > 0.0 && slot.size.width < 1.0) {
            double listsEnd = fmax(CGRectGetMaxX(m.userList), m.recentsList.size.width >= 1.0 ? CGRectGetMaxX(m.recentsList) : 0.0);
            double after = m.platter.size.width - listsEnd;
            if (isfinite(listsEnd) && listsEnd > 0.0 && isfinite(after) && after > -1.0) {
                slot = CGRectMake(listsEnd, m.userList.origin.y + (m.userList.size.height - stockW) / 2.0, stockW, stockW);
                ownExtra = fmax(stockW, stockW + m.spacing - fmax(0.0, after));
            }
        }
        bool endOn = wantEnd && slot.size.width >= 1.0;
        bool dlOn = endOn && dl, trOn = endOn && tr;
        MSBDDockEnd endL = MSBDDockEndLayout(slot.origin.x, slot.size.width, m.spacing, ownExtra, dlOn, trOn);
        CGRect nativeDiv = m.divider;
        double unscaledSp = m.spacing;
        bool hasRec = m.recentsList.size.width >= slot.size.width * 0.5;
        bool div2 = endOn && nativeDiv.size.width > 0.0 && nativeDiv.size.height > 1.0;
        if (endOn) {
            double extra = endL.growth + (div2 ? unscaledSp + nativeDiv.size.width : 0.0);
            if (!lpLeft) m.libraryIcon.origin.x += extra;
            m.platter.size.width += extra;
        }
        double ts = MSBDDockSideTargetScale(1.20, true, 1.15, 60.0, stockW);
        double lBar = (comboCount % 2) ? 0.0 : 30.0;
        MSBDDockSidePlace pl = MSBDDockSidePlacement(834.0, lBar, 30.0, m.platter.size.width, div2 ? 1.0 : 0.0, unscaledSp, 0.22 * stockW, ts);
        double f = pl.scaleLong, fCross = pl.scaleCross;
        CGRect gF = CGRectMake(finderSlot.origin.x * f, finderSlot.origin.y * fCross + finderSlot.size.height * (fCross - f) / 2.0, finderSlot.size.width * f, finderSlot.size.height * f);
        CGRect gD = dlOn ? CGRectMake(endL.downloadsX * f, slot.origin.y * fCross + slot.size.height * (fCross - f) / 2.0, slot.size.width * f, slot.size.height * f) : CGRectZero;
        CGRect gT = trOn ? CGRectMake(endL.trashX * f, slot.origin.y * fCross + slot.size.height * (fCross - f) / 2.0, slot.size.width * f, slot.size.height * f) : CGRectZero;
        CGRect gDiv2 = CGRectZero;
        if (div2) {
            double lineW = nativeDiv.size.width;
            double off = hasRec ? m.recentsList.origin.x * f - (nativeDiv.origin.x * f + lineW) : 0.0;
            if (fabs(off) > 2.0) off = 0.0;
            double pull = lineW - lineW * f + off;
            gDiv2 = CGRectMake(slot.origin.x * f, nativeDiv.origin.y * fCross + nativeDiv.size.height * (fCross - f) / 2.0, lineW, nativeDiv.size.height * f);
            if (dlOn) gD.origin.x += unscaledSp * f + lineW + off;
            if (trOn) gT.origin.x += unscaledSp * f + lineW + off;
            if (!lpLeft) m.libraryIcon.origin.x += pull / f;
            m.platter.size.width += pull / f;
        }
        m.userList = CGRectMake(m.userList.origin.x * f, m.userList.origin.y * fCross, m.userList.size.width * f, m.userList.size.height * fCross);
        m.recentsList = CGRectMake(m.recentsList.origin.x * f, m.recentsList.origin.y * fCross, m.recentsList.size.width * f, m.recentsList.size.height * fCross);
        m.libraryIcon = CGRectMake(m.libraryIcon.origin.x * f, m.libraryIcon.origin.y * fCross + m.libraryIcon.size.height * (fCross - f) / 2.0, m.libraryIcon.size.width * f, m.libraryIcon.size.height * f);
        m.divider = CGRectMake(m.divider.origin.x * f, m.divider.origin.y * fCross + m.divider.size.height * (fCross - f) / 2.0, m.divider.size.width, m.divider.size.height * f);
        double extraPadY = fCross > f ? stockW * (fCross - f) / 2.0 : 0.0;
        m.padTop = m.padTop * fCross + extraPadY; m.padBottom = m.padBottom * fCross + extraPadY;
        m.padLeft *= f; m.padRight *= f;
        double finalW = m.platter.size.width * f;
        m.platter = CGRectMake(MSBDDockSideFinalPlatterX(pl, 834.0, lBar, 30.0, finalW), 0.0, finalW, m.platter.size.height * fCross);
        m.spacing *= f;
        if (rtl) {
            double pw = m.platter.size.width;
            MirrorRaw(&m);
            if (gF.size.width > 0.0) gF = MirrorRect(gF, pw);
            if (gD.size.width > 0.0) gD = MirrorRect(gD, pw);
            if (gT.size.width > 0.0) gT = MirrorRect(gT, pw);
            if (gDiv2.size.height > 0.0) gDiv2 = MirrorRect(gDiv2, pw);
        }

        SimItem items[48];
        int ni = 0;
        double iw = w0 * f, sp = m.spacing, plH = m.platter.size.height;
        if (gF.size.width > 0.0) items[ni++] = (SimItem){ "finder", gF.origin.x, gF.origin.y, gF.size.width, gF.size.height };
        for (int i = 0; i < nu; i++) items[ni++] = (SimItem){ "app", m.userList.origin.x + m.padLeft + (double)i * (iw + sp), m.padTop, iw, iw };
        for (int j = 0; j < nr; j++) items[ni++] = (SimItem){ "rec", m.recentsList.origin.x + m.padLeft + (double)j * (iw + sp), m.padTop, iw, iw };
        if (m.libraryIcon.size.width >= 1.0) items[ni++] = (SimItem){ "lib", m.libraryIcon.origin.x, m.libraryIcon.origin.y, m.libraryIcon.size.width, m.libraryIcon.size.height };
        if (gD.size.width > 0.0) items[ni++] = (SimItem){ "dl", gD.origin.x, gD.origin.y, gD.size.width, gD.size.height };
        if (gT.size.width > 0.0) items[ni++] = (SimItem){ "tr", gT.origin.x, gT.origin.y, gT.size.width, gT.size.height };
        qsort(items, (size_t)ni, sizeof(SimItem), CmpItem);
        if (ni > 0) {
            if (items[0].x < -0.5 || (items[ni - 1].x + items[ni - 1].w) > m.platter.size.width + 0.5) Check(0, "item outside platter");
            for (int k = 0; k < ni; k++) {
                if (fabs((items[k].y + items[k].h / 2.0) - plH / 2.0) > 0.6) Check(0, "item off cross-axis centre");
                if (k > 0 && items[k].x - (items[k - 1].x + items[k - 1].w) < sp - 1.2) Check(0, "neighbouring items overlap or squeeze");
                if (gDiv2.size.width > 0.0 && gDiv2.origin.x < items[k].x + items[k].w - 0.2 && gDiv2.origin.x + gDiv2.size.width > items[k].x + 0.2)
                    Check(0, "divider2 overlaps an icon");
            }
        }
        if (m.platter.size.width > 0.5 && (m.platter.origin.x < 30.0 + kMSBDDockSideEndMargin - 0.25 || CGRectGetMaxX(m.platter) > 834.0 - kMSBDDockSideEndMargin + 0.25)) {
            printf("  detail: nu=%d nr=%d lib=%d fin=%d lpl=%d dl=%d tr=%d platter={%.2f, %.2f}\n", nu, nr, showLib, fin, lpl, dl, tr, m.platter.origin.x, m.platter.size.width);
            Check(0, "platter violates bar or bottom margin");
        }
        comboCount++;
    }
    Check(comboCount > 1500, "combinatorial sweep covered >1500 Side Dock configurations with 0 violations");

    if (gFails == 0) printf("PASS  test-sidedockfill.c (%d checks across %d configurations)\n", gChecks, comboCount);
    else printf("FAIL  test-sidedockfill.c (%d failed of %d checks)\n", gFails, gChecks);
    return gFails ? 1 : 0;
}
