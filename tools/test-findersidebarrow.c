// test-findersidebarrow.c -- unit checks of common/FinderSidebarRow.h (220): every sidebar row's icon centred in one slot,
// every name on one edge, at @1x / @2x / @3x, left to right and right to left, with and without an Eject button.
// Built and run by tools/test-findersidebarrow.sh (-O2, ASan + UBSan, made-to-fail copies).
#include <stdio.h>
#include <math.h>
#include "../common/FinderSidebarRow.h"

static int fails = 0, checks = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

// The icons the sidebar shows (points, as UIKit reports them for 13 pt symbols; the drive pictures are 18 x 18).
static const struct { const char *what; double w, h; } kIcons[] = {
    { "Desktop (menubar.dock.rectangle)", 18.0, 14.0 }, { "On My iPad (ipad)", 14.0, 16.5 }, { "iCloud Drive (icloud)", 19.0, 13.0 },
    { "Downloads (arrow.down.circle)", 15.5, 15.5 }, { "Documents (doc)", 14.0, 16.0 }, { "App Documents (folder.badge.person.crop)", 19.5, 15.0 },
    { "Applications (square.grid.3x3)", 15.5, 14.5 }, { "Home (house)", 18.5, 15.5 }, { "iPad (internal drive picture)", 18.0, 18.0 },
    { "T7 (external drive picture)", 18.0, 18.0 }, { "Jailbreak (lock.open)", 16.5, 14.5 }, { "Trash (trash)", 14.5, 16.5 },
    { "iCleaner (sparkles)", 15.0, 16.5 },
};
#define NICONS (sizeof kIcons / sizeof kIcons[0])

int main(void) {
    const double scales[] = { 1.0, 2.0, 3.0, 5.0 / 3.0 };
    const double rowWs[] = { 200.0, 174.0 };   // (a row, and the same row ending before a 26 pt Eject button)
    for (unsigned si = 0; si < 4; si++) for (unsigned wi = 0; wi < 2; wi++) for (int rtl = 0; rtl < 2; rtl++) {
        double s = scales[si], rw = rowWs[wi];
        double tol = 0.5 / s + 1e-9;   // (pixel snapping moves a value by at most half a pixel)
        double c0 = 0, n0 = 0;
        for (unsigned i = 0; i < NICONS; i++) {
            MSBDSideRowFrames f = MSBDSideRowLayout(rw, 30.0, CGSizeMake(kIcons[i].w, kIcons[i].h), rtl, s);
            double cx = CGRectGetMidX(f.icon), nx = rtl ? CGRectGetMaxX(f.name) : CGRectGetMinX(f.name);
            double wantC = rtl ? rw - 20.0 : 20.0, wantN = rtl ? rw - 47.0 : 47.0;
            CHECK(fabs(cx - wantC) <= tol, "@%.2fx w%.0f rtl%d %s: icon centre %.3f, want %.3f", s, rw, rtl, kIcons[i].what, cx, wantC);
            CHECK(fabs(nx - wantN) < 1e-9, "@%.2fx w%.0f rtl%d %s: name edge %.3f, want %.3f", s, rw, rtl, kIcons[i].what, nx, wantN);
            CHECK(fabs(f.icon.size.width - kIcons[i].w) < 1e-9 && fabs(f.icon.size.height - kIcons[i].h) < 1e-9, "%s: drawn at its own size", kIcons[i].what);
            CHECK(fabs(CGRectGetMidY(f.icon) - 15.0) <= tol, "@%.2fx %s: icon centred in the row's height (%.3f)", s, kIcons[i].what, CGRectGetMidY(f.icon));
            CHECK(fabs(f.icon.origin.x * s - round(f.icon.origin.x * s)) < 1e-6 && fabs(f.icon.origin.y * s - round(f.icon.origin.y * s)) < 1e-6, "@%.2fx %s: icon on the pixel grid", s, kIcons[i].what);
            CHECK(f.name.origin.y == 0.0 && f.name.size.height == 30.0, "%s: the name is the row's height (centred by the label)", kIcons[i].what);
            CHECK(fabs(f.name.size.width - (rw - 47.0 - 8.0)) < 1e-9, "w%.0f: the name ends 8 pt before the row's end (%.3f)", rw, f.name.size.width);
            CHECK(rtl ? (CGRectGetMinX(f.icon) > CGRectGetMaxX(f.name)) : (CGRectGetMaxX(f.icon) < CGRectGetMinX(f.name)), "%s: the icon and the name do not overlap", kIcons[i].what);
            if (i == 0) { c0 = cx; n0 = nx; }
            CHECK(fabs(cx - c0) <= 2.0 * tol, "@%.2fx rtl%d %s: icon centre %.3f vs the first row's %.3f", s, rtl, kIcons[i].what, cx, c0);
            CHECK(nx == n0, "@%.2fx rtl%d %s: name edge %.3f vs the first row's %.3f", s, rtl, kIcons[i].what, nx, n0);
        }
    }
    // Too big an icon: scaled down into the slot, shape kept, still centred.
    MSBDSideRowFrames big = MSBDSideRowLayout(200.0, 30.0, CGSizeMake(40.0, 20.0), 0, 2.0);
    CHECK(fabs(big.icon.size.width - 20.0) < 1e-9 && fabs(big.icon.size.height - 10.0) < 1e-9, "a 40 x 20 icon is drawn 20 x 10 (%.2f x %.2f)", big.icon.size.width, big.icon.size.height);
    CHECK(fabs(CGRectGetMidX(big.icon) - 20.0) <= 0.25, "a 40 x 20 icon stays centred (%.3f)", CGRectGetMidX(big.icon));
    MSBDSideRowFrames tall = MSBDSideRowLayout(200.0, 30.0, CGSizeMake(10.0, 40.0), 0, 2.0);
    CHECK(fabs(tall.icon.size.height - 20.0) < 1e-9 && fabs(tall.icon.size.width - 5.0) < 1e-9, "a 10 x 40 icon is drawn 5 x 20 (%.2f x %.2f)", tall.icon.size.width, tall.icon.size.height);
    MSBDSideRowFrames low = MSBDSideRowLayout(200.0, 16.0, CGSizeMake(18.0, 18.0), 0, 2.0);
    CHECK(low.icon.size.height <= 16.0 + 1e-9 && low.icon.origin.y >= -1e-9, "a 16 pt row: the 18 pt icon fits it (%.2f at %.2f)", low.icon.size.height, low.icon.origin.y);
    // No icon / nonsense sizes: nothing drawn, the name still on its edge.
    const double bad[][2] = { { 0, 0 }, { -5, 10 }, { NAN, 10 }, { 10, INFINITY } };
    for (int i = 0; i < 4; i++) {
        MSBDSideRowFrames f = MSBDSideRowLayout(200.0, 30.0, CGSizeMake(bad[i][0], bad[i][1]), 0, 2.0);
        CHECK(f.icon.size.width == 0.0 && f.icon.size.height == 0.0 && f.name.origin.x == 47.0, "a %g x %g icon: none drawn, name at 47", bad[i][0], bad[i][1]);
    }
    // A row narrower than the name's edge (the sidebar being dragged narrow): no negative width.
    MSBDSideRowFrames thin = MSBDSideRowLayout(30.0, 30.0, CGSizeMake(18.0, 18.0), 0, 2.0);
    CHECK(thin.name.size.width == 0.0, "a 30 pt row: the name's width is 0, not negative (%.2f)", thin.name.size.width);
    MSBDSideRowFrames nan = MSBDSideRowLayout(NAN, NAN, CGSizeMake(18.0, 18.0), 0, NAN);
    CHECK(isfinite(nan.icon.origin.x) && isfinite(nan.icon.origin.y) && isfinite(nan.name.size.width), "a NaN row or scale gives finite frames");
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
