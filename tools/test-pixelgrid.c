// test-pixelgrid.c -- Mac unit test of common/PixelGrid.h and common/MenuArrow.h (1.8.9.4):
// 1/scale layout-time snapping across @1x external displays, @2x/@3x Retina panels, and non-integer
// Display Zoom scales (5/3, 7/3), plus resting-transform guards and NaN/Inf safety.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "../common/PixelGrid.h"
#include "../common/MenuArrow.h"

static int gChecks = 0, gFails = 0;

static void Check(int ok, const char *what) {
    gChecks++;
    if (ok) printf("PASS  %s\n", what);
    else { gFails++; printf("FAIL  %s\n", what); }
}

static double FracPx(double pt, double scale) {
    double px = pt * scale;
    return fabs(px - round(px));
}

int main(void) {
    const double scales[5] = { 1.0, 2.0, 3.0, 5.0 / 3.0, 7.0 / 3.0 };
    const double liveSamples[] = {
        -15.37511066, 0.0, 0.95619428, 1.45619428, 4.16852031, 10.75,
        11.97663695, 29.94036274, 32.1152, 44.91238856, 70.57661060,
        104.8775, 433.81244467, 705.76610601, 892.68718985, 964.11927452, 1292.62488934
    };
    const int nSamples = (int)(sizeof(liveSamples) / sizeof(liveSamples[0]));

    // 1. Coordinate rounding & max shift <= 0.5 / scale across all 5 scales
    int allGridOK = 1, allShiftOK = 1;
    for (int si = 0; si < 5; si++) {
        double sc = scales[si];
        for (int i = 0; i < nSamples; i++) {
            double v = liveSamples[i];
            double r = MSBDPixelRound(v, sc);
            if (FracPx(r, sc) > 1e-6) allGridOK = 0;
            if (fabs(r - v) > 0.5 / sc + 1e-9) allShiftOK = 0;
        }
    }
    Check(allGridOK, "MSBDPixelRound lands on 0.000 px fractional error across @1x, @2x, @3x, 5/3x and 7/3x");
    Check(allShiftOK, "MSBDPixelRound shift never exceeds 0.5 / scale (< 0.5 pt on @2x/@3x/More Space, <= 0.5 pt on @1x)");

    // 2. Live menu-bar Large 37 pt title y = 10.75 pt (21.50 px half-pixel split on @2x) and logo y = 4.1685 pt
    Check(fabs(MSBDPixelRound(10.75, 2.0) - 11.0) < 1e-9 && FracPx(MSBDPixelRound(10.75, 2.0), 2.0) < 1e-9,
          "Menu bar Large title y=10.75 pt (21.50 px half-pixel) snaps to 11.0 pt (22 px) on @2x");
    Check(fabs(MSBDPixelRound(4.16852031, 2.0) - 4.0) < 1e-9,
          "Menu bar Apple logo y=4.1685 pt (8.34 px) snaps to 4.0 pt (8 px) on @2x");

    // 3. MSBDPixelSnapRect preserves integer widths/heights on integer scales (unlike CGRectIntegral) while snapping all 4 edges on every scale
    int rectOK = 1;
    for (int si = 0; si < 5; si++) {
        double sc = scales[si];
        CGRect raw = CGRectMake(29.94036, 433.81244, 620.0, 460.0);
        CGRect sn = MSBDPixelSnapRect(raw, sc);
        if (fabs(sc - round(sc)) < 1e-9) {
            if (fabs(sn.size.width - 620.0) > 1e-9 || fabs(sn.size.height - 460.0) > 1e-9) rectOK = 0;
        } else {
            if (fabs(sn.size.width - 620.0) > 0.5 / sc + 1e-9 || fabs(sn.size.height - 460.0) > 0.5 / sc + 1e-9) rectOK = 0;
        }
        if (FracPx(sn.origin.x, sc) > 1e-6 || FracPx(sn.origin.y, sc) > 1e-6) rectOK = 0;
        if (FracPx(CGRectGetMaxX(sn), sc) > 1e-6 || FracPx(CGRectGetMaxY(sn), sc) > 1e-6) rectOK = 0;
        // Fractional size case (Dock platter) also keeps both min and max edges on grid and within 0.5/sc
        CGRect plat = MSBDPixelSnapRect(CGRectMake(29.94036, 1292.62489, 964.11927, 70.57661), sc);
        if (FracPx(plat.origin.x, sc) > 1e-6 || FracPx(plat.origin.y, sc) > 1e-6 ||
            FracPx(plat.size.width, sc) > 1e-6 || FracPx(plat.size.height, sc) > 1e-6 ||
            FracPx(CGRectGetMaxX(plat), sc) > 1e-6 || FracPx(CGRectGetMaxY(plat), sc) > 1e-6) rectOK = 0;
    }
    Check(rectOK, "MSBDPixelSnapRect puts min/max edges on 1/scale without CGRectIntegral width inflation");

    // 4. MSBDPixelSnapOrigin keeps exact 1 pt divider width while snapping origin
    CGRect div = MSBDPixelSnapOrigin(CGRectMake(892.68719, 11.97664, 1.0, 46.5), 2.0);
    Check(fabs(div.origin.x - 892.5) < 1e-9 && fabs(div.origin.y - 12.0) < 1e-9 && fabs(div.size.width - 1.0) < 1e-9,
          "MSBDPixelSnapOrigin snaps Dock divider origin to 1/scale while keeping 1 pt line width");

    // 5. MSBDPixelSnapCenterForSize lands resulting frame origin (center - size/2) on 1/scale even for odd sizes on @1x
    int centerOK = 1;
    const double oddSizes[][2] = { { 98.0, 95.0 }, { 85.0, 91.0 }, { 480.0, 636.0 } };
    for (int si = 0; si < 5; si++) {
        double sc = scales[si];
        for (int k = 0; k < 3; k++) {
            CGSize sz = CGSizeMake(MSBDPixelRound(oddSizes[k][0], sc), MSBDPixelRound(oddSizes[k][1], sc));
            CGPoint rawC = CGPointMake(81.1152, 152.3775);
            CGPoint snC = MSBDPixelSnapCenterForSize(rawC, sz, sc);
            double ox = snC.x - sz.width * 0.5, oy = snC.y - sz.height * 0.5;
            if (FracPx(ox, sc) > 1e-6 || FracPx(oy, sc) > 1e-6) centerOK = 0;
            if (fabs(snC.x - rawC.x) > 0.5 / sc + 1e-9 || fabs(snC.y - rawC.y) > 0.5 / sc + 1e-9) centerOK = 0;
        }
    }
    Check(centerOK, "MSBDPixelSnapCenterForSize lands frame origin on 1/scale even for odd cell sizes (98x95, 85x91) on @1x");

    // 6. MSBDPixelHairline & MSBDEffectiveScaleFromOutput for @1x external TV vs @2x/@3x Retina
    Check(fabs(MSBDPixelHairline(1.0) - 1.0) < 1e-9 &&
          fabs(MSBDPixelHairline(2.0) - 0.5) < 1e-9 &&
          fabs(MSBDPixelHairline(3.0) - (1.0 / 3.0)) < 1e-9 &&
          fabs(MSBDPixelHairline(5.0 / 3.0) - 0.6) < 1e-9,
          "MSBDPixelHairline gives 1 physical pixel across @1x (1.0 pt), @2x (0.5 pt), @3x (0.333 pt) and 5/3x (0.6 pt)");
    Check(fabs(MSBDEffectiveScaleFromOutput(2.0, CGSizeMake(1920, 1080), CGSizeMake(1920, 1080)) - 1.0) < 1e-9 &&
          fabs(MSBDEffectiveScaleFromOutput(2.0, CGSizeMake(1920, 1080), CGSizeMake(3840, 2160)) - 2.0) < 1e-9 &&
          fabs(MSBDEffectiveScaleFromOutput(2.0, CGSizeMake(1366, 1024), CGSizeZero) - 2.0) < 1e-9,
          "MSBDEffectiveScaleFromOutput detects 2:1 downsampled 1080p TV (1.0 px/pt) while keeping native 4K @2x at 2.0");
    Check(fabs(MSBDEffectiveScaleFromOutput(2.0, CGSizeMake(1080, 1920), CGSizeMake(1920, 1080)) - 1.0) < 1e-9 &&
          fabs(MSBDEffectiveScaleFromOutput(2.0, CGSizeMake(1080, 1920), CGSizeMake(3840, 2160)) - 2.0) < 1e-9,
          "  ... the same for a display that stands upright (Rotation, 1.9.5): its desktop is upright, its mode still lies");

    // 7. MSBDTransformIsResting: true for identity & 90/180/270 deg turns; false for magnification, 0.8x switch, 45 deg grip
    Check(MSBDTransformIsResting(CGAffineTransformIdentity) &&
          MSBDTransformIsResting(CGAffineTransformMakeTranslation(12.5, -4.0)) &&
          MSBDTransformIsResting(CGAffineTransformMakeRotation(M_PI_2)) &&
          MSBDTransformIsResting(CGAffineTransformMakeRotation(-M_PI_2)) &&
          MSBDTransformIsResting(CGAffineTransformMakeRotation(M_PI)),
          "MSBDTransformIsResting accepts identity, translation and 90/180/270 deg screen/side-Dock turns");
    Check(!MSBDTransformIsResting(CGAffineTransformMakeScale(1.05, 1.05)) &&
          !MSBDTransformIsResting(CGAffineTransformMakeScale(0.6605, 0.6605)) &&
          !MSBDTransformIsResting(CGAffineTransformMakeScale(0.8, 0.8)) &&
          !MSBDTransformIsResting(CGAffineTransformMakeRotation(M_PI_4)) &&
          !MSBDTransformIsResting(CGAffineTransformMake(NAN, 0, 0, 1, 0, 0)),
          "MSBDTransformIsResting rejects Dock hover magnification (1.05x), scaled containers, 45 deg grips and NaN");

    // 8. MenuArrow multi-scale helpers
    int dir = 0;
    CGRect m1x = MSBDArrowMenuFrameScaled(CGRectMake(595.5, 306.5, 250, 457), CGRectMake(798, 771.5, 47.5, 47.5),
                                          CGRectMake(8, 38, 1904, 1000), kMSBDArrowHeight, kMSBDArrowTipGap, 1.0, &dir);
    CGRect m3x = MSBDArrowMenuFrameScaled(CGRectMake(595.5, 306.5, 250, 457), CGRectMake(798.1, 771.4, 47.5, 47.5),
                                          CGRectMake(8, 38, 1904, 1000), kMSBDArrowHeight, kMSBDArrowTipGap, 3.0, &dir);
    Check(FracPx(m1x.origin.x, 1.0) < 1e-6 && FracPx(m1x.origin.y, 1.0) < 1e-6 &&
          FracPx(m3x.origin.x, 3.0) < 1e-6 && FracPx(m3x.origin.y, 3.0) < 1e-6,
          "MSBDArrowMenuFrameScaled snaps menu callouts to 1/scale on @1x and @3x");

    // 9. NaN / Inf / Null / invalid-scale safety
    Check(isnan(MSBDPixelRound(NAN, 2.0)) && isinf(MSBDPixelRound(INFINITY, 2.0)) &&
          CGRectIsNull(MSBDPixelSnapRect(CGRectNull, 2.0)) &&
          CGRectIsInfinite(MSBDPixelSnapRect(CGRectInfinite, 2.0)) &&
          fabs(MSBDPixelRound(10.75, 0.0) - 11.0) < 1e-9 &&
          fabs(MSBDPixelRound(10.75, -3.0) - 11.0) < 1e-9 &&
          fabs(MSBDPixelRound(10.75, NAN) - 11.0) < 1e-9,
          "NaN, Inf, CGRectNull, CGRectInfinite and invalid scales handled without UB");

    printf("test-pixelgrid: %d/%d checks passed\n", gChecks - gFails, gChecks);
    return gFails ? 1 : 0;
}
