// SPDX-License-Identifier: GPL-3.0-or-later
// DriveIconDraw.h: pure-vector CoreGraphics + CoreText disk pictures in two styles (Settings > Desktop > Disk Icon
// Style, common/DriveIconStyle.h): Modern (macOS Tahoe) and Classic (macOS Sequoia and earlier), each as the internal
// disk ("iPad"), an external disk and removable media (USB sticks, SD cards). Our own drawings from their look.
//
// Shared across MacStatusBar&Dock (iPadOS 15-18, @2x/@3x, 16-512 pt) and an iOS 9 port (armv7, @1x).
// Draws 100% original vector geometry in CoreGraphics; uses the system SF font's U+F8FF Apple glyph
// (matching StatusBar.x's menu bar Apple menu) with an optical-ink bounding-box transform.

#ifndef MSBD_DRIVE_ICON_DRAW_H
#define MSBD_DRIVE_ICON_DRAW_H

#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>

static inline void MSBDDriveAddStadiumPath(CGMutablePathRef p, CGRect r) {
    CGFloat rad = MIN(r.size.width, r.size.height) * 0.5;
    CGPathAddRoundedRect(p, NULL, r, rad, rad);
}

// Extruded vertical stadium cylinder: rounded top corners of radius topR, straight vertical sides
// down to capMidY, and bottom half of the horizontal stadium at y1 = r.origin.y + r.size.height.
static inline CGPathRef MSBDDriveCreateBodyPath(CGRect body, CGFloat topR, CGFloat capR) {
    CGFloat x0 = CGRectGetMinX(body), x1 = CGRectGetMaxX(body);
    CGFloat y0 = CGRectGetMinY(body), y1 = CGRectGetMaxY(body);
    CGFloat capMidY = y1 - capR;
    topR = MIN(topR, MIN(body.size.width * 0.5, (capMidY - y0) * 0.5));

    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, x0, capMidY);
    CGPathAddLineToPoint(p, NULL, x0, y0 + topR);
    CGPathAddArcToPoint(p, NULL, x0, y0, x0 + topR, y0, topR);
    CGPathAddLineToPoint(p, NULL, x1 - topR, y0);
    CGPathAddArcToPoint(p, NULL, x1, y0, x1, y0 + topR, topR);
    CGPathAddLineToPoint(p, NULL, x1, capMidY);
    CGPathAddArcToPoint(p, NULL, x1, y1, x1 - capR, y1, capR);
    CGPathAddLineToPoint(p, NULL, x0 + capR, y1);
    CGPathAddArcToPoint(p, NULL, x0, y1, x0, capMidY, capR);
    CGPathCloseSubpath(p);
    return p;
}

// Cached unit-height (+Y downward) Apple logo CGPathRef from system SF font U+F8FF (same glyph source
// as StatusBar.x DMLogoInkAt100 / menu bar Apple menu). Centered at (0, 0) with height == 1.0.
static inline CGPathRef MSBDDriveAppleLogoUnitPath(void) {
    static CGPathRef sUnitPath = NULL;
    static dispatch_once_t sOnce;
    dispatch_once(&sOnce, ^{
        CTFontRef base = CTFontCreateUIFontForLanguage(kCTFontUIFontSystem, 100.0, NULL);
        if (!base) base = CTFontCreateWithName(CFSTR(".SFUI-Semibold"), 100.0, NULL);
        if (!base) base = CTFontCreateWithName(CFSTR("HelveticaNeue"), 100.0, NULL);
        if (!base) return;
        UniChar ch = 0xF8FF;
        CFStringRef str = CFStringCreateWithCharacters(kCFAllocatorDefault, &ch, 1);
        CTFontRef drawn = str ? CTFontCreateForString(base, str, CFRangeMake(0, 1)) : NULL;
        if (str) CFRelease(str);
        CGGlyph glyph = 0;
        if (drawn && CTFontGetGlyphsForCharacters(drawn, &ch, &glyph, 1)) {
            CGPathRef raw = CTFontCreatePathForGlyph(drawn, glyph, NULL);
            if (raw) {
                CGRect bb = CGPathGetPathBoundingBox(raw);
                if (!CGRectIsEmpty(bb) && bb.size.height > 1.0) {
                    CGFloat invH = 1.0 / bb.size.height;
                    CGFloat midX = CGRectGetMidX(bb), midY = CGRectGetMidY(bb);
                    // Flip Y because CoreText glyph paths are +Y upward while UIKit/icon contexts are +Y downward.
                    CGAffineTransform tr = CGAffineTransformIdentity;
                    tr = CGAffineTransformScale(tr, invH, -invH);
                    tr = CGAffineTransformTranslate(tr, -midX, -midY);
                    sUnitPath = CGPathCreateCopyByTransformingPath(raw, &tr);
                }
                CGPathRelease(raw);
            }
        }
        if (drawn) CFRelease(drawn);
        CFRelease(base);
    });
    return sUnitPath;
}

static inline void MSBDDriveDrawRecessedCutout(CGContextRef c, CGColorSpaceRef cs, CGRect r, CGFloat bevelDy, BOOL oval) {
    CGFloat rx = oval ? r.size.width * 0.5 : MIN(r.size.width, r.size.height) * 0.5;
    CGFloat ry = oval ? r.size.height * 0.5 : rx;

    // Bright silver lower-lip bevel catchlight (distinctive machined rim in reference)
    CGContextSaveGState(c);
    CGRect rimRect = CGRectOffset(r, 0.0, bevelDy);
    CGMutablePathRef rimPath = CGPathCreateMutable();
    if (oval) CGPathAddEllipseInRect(rimPath, NULL, rimRect);
    else CGPathAddRoundedRect(rimPath, NULL, rimRect, rx, ry);
    CGContextAddPath(c, rimPath);
    CGFloat rimCol[4] = { 0.96, 0.97, 0.98, 0.88 };
    CGContextSetFillColorSpace(c, cs);
    CGContextSetFillColor(c, rimCol);
    CGContextFillPath(c);
    CGPathRelease(rimPath);
    CGContextRestoreGState(c);

    // Deep dark recessed port interior
    CGContextSaveGState(c);
    CGMutablePathRef inPath = CGPathCreateMutable();
    if (oval) CGPathAddEllipseInRect(inPath, NULL, r);
    else CGPathAddRoundedRect(inPath, NULL, r, rx, ry);
    CGContextAddPath(c, inPath);
    CGContextClip(c);
    CGFloat portComp[8] = {
        0.025, 0.030, 0.038, 1.0,
        0.095, 0.102, 0.115, 1.0
    };
    CGGradientRef pg = CGGradientCreateWithColorComponents(cs, portComp, NULL, 2);
    CGContextDrawLinearGradient(c, pg, CGPointMake(0, CGRectGetMinY(r)), CGPointMake(0, CGRectGetMaxY(r)), 0);
    CGGradientRelease(pg);
    CGPathRelease(inPath);
    CGContextRestoreGState(c);
}

// Modern macOS silver anodized aluminium internal drive ("iPad" / "Macintosh HD" look).
// Coordinate system: (0,0) top-left, +Y downward, canvas s x s pt.
static inline void MSBDDriveIconDrawInternal(CGContextRef c, CGFloat s) {
    if (!c || s < 12.0) return;
    CGContextSaveGState(c);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextSetFillColorSpace(c, cs);
    CGContextSetStrokeColorSpace(c, cs);

    CGFloat w = s * 0.745;
    CGFloat h = s * 0.865;
    CGFloat x0 = (s - w) * 0.5;
    CGFloat y0 = s * 0.055;
    CGRect body = CGRectMake(x0, y0, w, h);

    CGFloat capH = w * 0.184;
    CGFloat capR = capH * 0.5;
    CGFloat topR = w * 0.112;
    CGFloat capY0 = CGRectGetMaxY(body) - capH;

    CGPathRef bodyPath = MSBDDriveCreateBodyPath(body, topR, capR);

    // 1. Soft ambient + contact drop shadow
    if (s >= 20.0) {
        CGContextSaveGState(c);
        CGFloat shCol[4] = { 0.0, 0.0, 0.0, 0.25 };
        CGColorRef shCG = CGColorCreate(cs, shCol);
        CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.024), s * 0.046, shCG);
        CGColorRelease(shCG);
        CGFloat baseFill[4] = { 0.78, 0.79, 0.81, 1.0 };
        CGContextSetFillColor(c, baseFill);
        CGContextAddPath(c, bodyPath);
        CGContextFillPath(c);
        CGContextRestoreGState(c);
    }

    // 2. Upper anodized silver aluminium shell with cylindrical left/right specular ridges
    CGContextSaveGState(c);
    CGContextAddPath(c, bodyPath);
    CGContextClip(c);

    CGFloat cylLocs[11] = { 0.000, 0.018, 0.046, 0.092, 0.190, 0.500, 0.810, 0.908, 0.954, 0.982, 1.000 };
    CGFloat cylComp[44] = {
        0.590, 0.600, 0.618, 1.0,
        0.835, 0.843, 0.856, 1.0,
        0.962, 0.966, 0.974, 1.0,   // left cylindrical specular highlight
        0.806, 0.812, 0.824, 1.0,   // subtle curved inner dip
        0.844, 0.850, 0.860, 1.0,
        0.832, 0.838, 0.848, 1.0,   // matte anodized center face
        0.820, 0.826, 0.838, 1.0,
        0.790, 0.796, 0.808, 1.0,   // subtle curved inner dip
        0.954, 0.958, 0.966, 1.0,   // right cylindrical specular highlight
        0.815, 0.823, 0.836, 1.0,
        0.560, 0.570, 0.588, 1.0
    };
    CGGradientRef cylGrad = CGGradientCreateWithColorComponents(cs, cylComp, cylLocs, 11);
    CGContextDrawLinearGradient(c, cylGrad, CGPointMake(x0, 0), CGPointMake(x0 + w, 0), 0);
    CGGradientRelease(cylGrad);

    // Gentle vertical lighting falloff from top edge to bottom seam
    CGFloat vLocs[4] = { 0.0, 0.22, 0.76, 1.0 };
    CGFloat vComp[16] = {
        1.0, 1.0, 1.0, 0.19,
        1.0, 1.0, 1.0, 0.02,
        0.0, 0.0, 0.0, 0.02,
        0.0, 0.0, 0.0, 0.09
    };
    CGGradientRef vGrad = CGGradientCreateWithColorComponents(cs, vComp, vLocs, 4);
    CGContextDrawLinearGradient(c, vGrad, CGPointMake(0, y0), CGPointMake(0, capY0), 0);
    CGGradientRelease(vGrad);

    // Crisp top specular rim catchlight
    CGContextSaveGState(c);
    CGMutablePathRef topRim = CGPathCreateMutable();
    CGPathMoveToPoint(topRim, NULL, x0 + topR * 0.25, y0 + MAX(0.45, s * 0.005));
    CGPathAddLineToPoint(topRim, NULL, x0 + w - topR * 0.25, y0 + MAX(0.45, s * 0.005));
    CGContextAddPath(c, topRim);
    CGContextSetLineWidth(c, MAX(0.85, s * 0.011));
    CGContextSetLineCap(c, kCGLineCapRound);
    CGFloat topRimCol[4] = { 1.0, 1.0, 1.0, 0.88 };
    CGContextSetStrokeColor(c, topRimCol);
    CGContextStrokePath(c);
    CGPathRelease(topRim);
    CGContextRestoreGState(c);

    // 3. Embossed mid-grey Apple logo (SF font U+F8FF) optically centered on upper aluminium face
    CGPathRef unitApple = MSBDDriveAppleLogoUnitPath();
    if (unitApple) {
        CGFloat appleH = h * 0.395;
        CGFloat cx = x0 + w * 0.502;
        CGFloat cy = y0 + (capY0 - y0) * 0.488;
        CGAffineTransform atr = CGAffineTransformMakeTranslation(cx, cy);
        atr = CGAffineTransformScale(atr, appleH, appleH);
        CGPathRef applePath = CGPathCreateCopyByTransformingPath(unitApple, &atr);
        if (applePath) {
            CGRect abb = CGPathGetPathBoundingBox(applePath);

            // Subtle lower-edge white bevel catchlight on embossed logo
            if (s >= 24.0) {
                CGContextSaveGState(c);
                CGAffineTransform btr = CGAffineTransformMakeTranslation(0.0, MAX(0.5, s * 0.0055));
                CGPathRef bevPath = CGPathCreateCopyByTransformingPath(applePath, &btr);
                if (bevPath) {
                    CGContextAddPath(c, bevPath);
                    CGFloat bevCol[4] = { 1.0, 1.0, 1.0, 0.42 };
                    CGContextSetFillColor(c, bevCol);
                    CGContextFillPath(c);
                    CGPathRelease(bevPath);
                }
                CGContextRestoreGState(c);
            }

            // Smooth vertical mid-grey anodized fill inside Apple glyph
            CGContextSaveGState(c);
            CGContextAddPath(c, applePath);
            CGContextClip(c);
            CGFloat aComp[8] = {
                0.665, 0.672, 0.684, 1.0,
                0.552, 0.560, 0.572, 1.0
            };
            CGGradientRef aGrad = CGGradientCreateWithColorComponents(cs, aComp, NULL, 2);
            CGContextDrawLinearGradient(c, aGrad, CGPointMake(0, CGRectGetMinY(abb)), CGPointMake(0, CGRectGetMaxY(abb)), 0);
            CGGradientRelease(aGrad);
            CGContextRestoreGState(c);

            CGPathRelease(applePath);
        }
    }

    // 4. Crisp upper-shell lip highlight right above the recessed bottom stadium
    {
        CGRect lipRect = CGRectMake(x0 + s * 0.004, capY0 - MAX(0.6, s * 0.007), w - s * 0.008, capH);
        CGMutablePathRef lipPath = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(lipPath, lipRect);
        CGContextAddPath(c, lipPath);
        CGContextSetLineWidth(c, MAX(0.75, s * 0.0095));
        CGFloat lipCol[4] = { 0.98, 0.985, 0.995, 0.78 };
        CGContextSetStrokeColor(c, lipCol);
        CGContextStrokePath(c);
        CGPathRelease(lipPath);
    }

    // 5. Recessed bottom stadium end-cap inside dark precision seam
    CGRect seamRect = CGRectMake(x0 + MAX(0.4, s * 0.004), capY0, w - 2.0 * MAX(0.4, s * 0.004), capH);
    CGMutablePathRef seamPath = CGPathCreateMutable();
    MSBDDriveAddStadiumPath(seamPath, seamRect);
    CGFloat seamCol[4] = { 0.10, 0.11, 0.125, 1.0 };
    CGContextSetFillColor(c, seamCol);
    CGContextAddPath(c, seamPath);
    CGContextFillPath(c);
    CGPathRelease(seamPath);

    CGFloat seamW = s < 32.0 ? MAX(0.4, s * 0.0105) : MAX(0.65, s * 0.0105);   // (small sizes: a thin seam, the face stays light)
    CGRect faceRect = CGRectInset(seamRect, seamW, seamW);
    if (faceRect.size.width > 4.0 && faceRect.size.height > 1.0) {
        CGMutablePathRef facePath = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(facePath, faceRect);

        CGContextSaveGState(c);
        CGContextAddPath(c, facePath);
        CGContextClip(c);
        CGFloat fComp[8] = {
            0.675, 0.682, 0.695, 1.0,
            0.520, 0.528, 0.542, 1.0
        };
        CGGradientRef fGrad = CGGradientCreateWithColorComponents(cs, fComp, NULL, 2);
        CGContextDrawLinearGradient(c, fGrad, CGPointMake(0, CGRectGetMinY(faceRect)), CGPointMake(0, CGRectGetMaxY(faceRect)), 0);
        CGGradientRelease(fGrad);

        // Inner top highlight rim of recessed stadium plate
        CGContextAddPath(c, facePath);
        CGContextSetLineWidth(c, MAX(0.6, s * 0.008));
        CGFloat fRim[4] = { 0.92, 0.93, 0.95, 0.52 };
        CGContextSetStrokeColor(c, fRim);
        CGContextStrokePath(c);

        // Left horizontal pill slot + 3 right circular/oval ports (matching reference)
        if (s >= 24.0) {   // (below 24 pt the ports would only darken the band)
            CGFloat fw = faceRect.size.width, fh = faceRect.size.height;
            CGFloat fx = CGRectGetMinX(faceRect), fmidY = CGRectGetMidY(faceRect) + fh * 0.03;
            CGFloat bevDy = MAX(0.4, s * 0.0055);
            CGFloat slotH = MAX(1.2, fh * 0.37);
            CGRect slotR = CGRectMake(fx + fw * 0.048, fmidY - slotH * 0.5, fw * 0.278, slotH);
            MSBDDriveDrawRecessedCutout(c, cs, slotR, bevDy, NO);

            CGFloat portW = MAX(1.2, fw * 0.068);
            CGFloat portH = slotH;
            const CGFloat portXs[3] = { 0.720, 0.812, 0.904 };
            for (int i = 0; i < 3; i++) {
                CGFloat px = fx + fw * portXs[i] - portW * 0.5;
                CGRect pr = CGRectMake(px, fmidY - portH * 0.5, portW, portH);
                MSBDDriveDrawRecessedCutout(c, cs, pr, bevDy, YES);
            }
        }

        CGContextRestoreGState(c);
        CGPathRelease(facePath);
    }

    // Subtle outer hairline around entire body for crispness on light wallpapers
    CGContextAddPath(c, bodyPath);
    CGContextSetLineWidth(c, MAX(0.5, s * 0.006));
    CGFloat borderCol[4] = { 0.30, 0.31, 0.33, 0.28 };
    CGContextSetStrokeColor(c, borderCol);
    CGContextStrokePath(c);

    CGContextRestoreGState(c);   // end bodyPath clip
    CGPathRelease(bodyPath);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

// ---------------------------------------------------------------------------------------------------------------
// Shared pieces of the newer pictures (1.8.9.3: Disk Icon Style, External Disks and removable media as on a Mac).

static inline void MSBDDriveSetRGB(CGContextRef c, CGFloat r, CGFloat g, CGFloat b, CGFloat a, int stroke) {
    CGFloat col[4] = { r, g, b, a };
    if (stroke) CGContextSetStrokeColor(c, col); else CGContextSetFillColor(c, col);
}

static inline void MSBDDriveLinear(CGContextRef c, CGColorSpaceRef cs, const CGFloat *comp, const CGFloat *locs, size_t n,
                                   CGPoint a, CGPoint b, int extend) {
    CGGradientRef g = CGGradientCreateWithColorComponents(cs, comp, locs, n);
    if (!g) return;
    CGContextDrawLinearGradient(c, g, a, b, extend ? (kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation) : 0);
    CGGradientRelease(g);
}

// The body of the Modern (macOS Tahoe) disk pictures: the same upright box as the internal disk, a plain base band
// (no ports) with a small white light on its right. edge/hi/face: the box's colour across (dark rim, highlight, face);
// lift: white laid over the right part of the face (the two-tone of the external disk); band: the base band's colour.
typedef struct {
    CGFloat edge[3], hi[3], face[3], faceLow[3];
    CGFloat lift;
    CGFloat band0[3], band1[3];
    CGFloat border[4];
} MSBDDriveModernLook;

typedef struct { CGFloat x0, y0, w, h, capY0, capH; } MSBDDriveModernGeom;

static inline MSBDDriveModernGeom MSBDDriveModernGeometry(CGFloat s) {
    MSBDDriveModernGeom g;
    g.w = s * 0.745; g.h = s * 0.865; g.x0 = (s - g.w) * 0.5; g.y0 = s * 0.055;
    g.capH = g.w * 0.184; g.capY0 = g.y0 + g.h - g.capH;
    return g;
}

// Draws the box up to (not including) its emblem; the body path is left as the clip. Returns the body path (release it).
static inline CGPathRef MSBDDriveModernShellBegin(CGContextRef c, CGColorSpaceRef cs, CGFloat s, const MSBDDriveModernLook *k, MSBDDriveModernGeom g) {
    CGRect body = CGRectMake(g.x0, g.y0, g.w, g.h);
    CGPathRef bodyPath = MSBDDriveCreateBodyPath(body, g.w * 0.112, g.capH * 0.5);
    if (s >= 20.0) {
        CGContextSaveGState(c);
        CGFloat shCol[4] = { 0.0, 0.0, 0.0, 0.25 };
        CGColorRef shCG = CGColorCreate(cs, shCol);
        CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.024), s * 0.046, shCG);
        CGColorRelease(shCG);
        MSBDDriveSetRGB(c, k->face[0], k->face[1], k->face[2], 1.0, 0);
        CGContextAddPath(c, bodyPath);
        CGContextFillPath(c);
        CGContextRestoreGState(c);
    }
    CGContextSaveGState(c);   // (restored by MSBDDriveModernShellEnd)
    CGContextAddPath(c, bodyPath);
    CGContextClip(c);

    // The box across: rounded sides (dark rim, a highlight just inside), a flat face.
    CGFloat locs[9] = { 0.000, 0.016, 0.042, 0.095, 0.500, 0.905, 0.958, 0.984, 1.000 };
    CGFloat comp[36];
    const CGFloat *seq[9] = { k->edge, k->hi, k->hi, k->face, k->face, k->face, k->hi, k->hi, k->edge };
    for (int i = 0; i < 9; i++) {
        CGFloat m = (i == 1 || i == 7) ? 0.5 : 0.0;   // (between rim and highlight)
        for (int j = 0; j < 3; j++) comp[i * 4 + j] = m > 0.0 ? (k->edge[j] + k->hi[j]) * 0.5 : seq[i][j];
        comp[i * 4 + 3] = 1.0;
    }
    MSBDDriveLinear(c, cs, comp, locs, 9, CGPointMake(g.x0, 0), CGPointMake(g.x0 + g.w, 0), 1);

    // Down the face: the lower part in faceLow (a soft change of colour, as the Tahoe boxes have).
    {
        CGFloat vl[2] = { 0.0, 1.0 };
        CGFloat vc[8] = { k->faceLow[0], k->faceLow[1], k->faceLow[2], 0.0,
                          k->faceLow[0], k->faceLow[1], k->faceLow[2], 0.55 };
        CGContextSaveGState(c);
        CGContextClipToRect(c, CGRectMake(g.x0 + g.w * 0.095, g.y0, g.w * 0.81, g.capY0 - g.y0));
        MSBDDriveLinear(c, cs, vc, vl, 2, CGPointMake(0, g.y0 + (g.capY0 - g.y0) * 0.15), CGPointMake(0, g.capY0), 1);
        CGContextRestoreGState(c);
    }
    // The two-tone: the right part of the face a shade lighter, a clean vertical edge.
    if (k->lift > 0.0) {
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, k->lift, 0);
        CGContextFillRect(c, CGRectMake(g.x0 + g.w * 0.535, g.y0, g.w * 0.465, g.capY0 - g.y0));
    }
    // Light from above.
    {
        CGFloat vl[3] = { 0.0, 0.25, 1.0 };
        CGFloat vc[12] = { 1.0, 1.0, 1.0, 0.16,   1.0, 1.0, 1.0, 0.0,   0.0, 0.0, 0.0, 0.06 };
        MSBDDriveLinear(c, cs, vc, vl, 3, CGPointMake(0, g.y0), CGPointMake(0, g.capY0), 0);
    }
    // Top rim catchlight.
    {
        CGFloat topR = g.w * 0.112;
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, g.x0 + topR * 0.25, g.y0 + MAX(0.45, s * 0.005));
        CGContextAddLineToPoint(c, g.x0 + g.w - topR * 0.25, g.y0 + MAX(0.45, s * 0.005));
        CGContextSetLineWidth(c, MAX(0.85, s * 0.011));
        CGContextSetLineCap(c, kCGLineCapRound);
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.8, 1);
        CGContextStrokePath(c);
    }
    return bodyPath;
}

static inline void MSBDDriveModernShellEnd(CGContextRef c, CGColorSpaceRef cs, CGFloat s, const MSBDDriveModernLook *k, MSBDDriveModernGeom g, CGPathRef bodyPath) {
    (void)cs;
    // The face's lower edge, just above the band.
    {
        CGRect lipRect = CGRectMake(g.x0 + s * 0.004, g.capY0 - MAX(0.6, s * 0.007), g.w - s * 0.008, g.capH);
        CGMutablePathRef lip = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(lip, lipRect);
        CGContextAddPath(c, lip);
        CGContextSetLineWidth(c, MAX(0.75, s * 0.0095));
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.62, 1);
        CGContextStrokePath(c);
        CGPathRelease(lip);
    }
    // The base band: one light piece with a thin seam, a white light on the right.
    CGRect band = CGRectMake(g.x0 + MAX(0.4, s * 0.004), g.capY0, g.w - 2.0 * MAX(0.4, s * 0.004), g.capH);
    CGMutablePathRef bandPath = CGPathCreateMutable();
    MSBDDriveAddStadiumPath(bandPath, band);
    MSBDDriveSetRGB(c, k->band1[0] * 0.62, k->band1[1] * 0.62, k->band1[2] * 0.62, 1.0, 0);
    CGContextAddPath(c, bandPath);
    CGContextFillPath(c);
    CGPathRelease(bandPath);
    CGFloat seam = MAX(0.55, s * 0.0075);
    CGRect faceR = CGRectInset(band, seam, seam);
    if (faceR.size.width > 4.0 && faceR.size.height > 2.0) {
        CGMutablePathRef fp = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(fp, faceR);
        CGContextSaveGState(c);
        CGContextAddPath(c, fp);
        CGContextClip(c);
        CGFloat bl[3] = { 0.0, 0.45, 1.0 };
        CGFloat bc[12] = { k->band0[0], k->band0[1], k->band0[2], 1.0,
                           (k->band0[0] + k->band1[0]) * 0.5, (k->band0[1] + k->band1[1]) * 0.5, (k->band0[2] + k->band1[2]) * 0.5, 1.0,
                           k->band1[0], k->band1[1], k->band1[2], 1.0 };
        MSBDDriveLinear(c, cs, bc, bl, 3, CGPointMake(0, CGRectGetMinY(faceR)), CGPointMake(0, CGRectGetMaxY(faceR)), 1);
        // (a soft top highlight on the band)
        CGContextAddPath(c, fp);
        CGContextSetLineWidth(c, MAX(0.6, s * 0.008));
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.55, 1);
        CGContextStrokePath(c);
        // The light: a small white dot near the right end.
        CGFloat fh = faceR.size.height;
        CGFloat lr = MAX(0.8, fh * 0.13);
        CGFloat lx = CGRectGetMinX(faceR) + faceR.size.width * 0.905, ly = CGRectGetMidY(faceR) + fh * 0.04;
        if (s >= 32.0) {
            CGFloat gc[4] = { 1.0, 1.0, 1.0, 0.85 };
            CGColorRef glow = CGColorCreate(cs, gc);
            CGContextSetShadowWithColor(c, CGSizeZero, lr * 1.6, glow);
            CGColorRelease(glow);
        }
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 1.0, 0);
        CGContextFillEllipseInRect(c, CGRectMake(lx - lr, ly - lr, lr * 2.0, lr * 2.0));
        CGContextRestoreGState(c);
        CGPathRelease(fp);
    }
    CGContextAddPath(c, bodyPath);
    CGContextSetLineWidth(c, MAX(0.5, s * 0.006));
    CGContextSetStrokeColor(c, k->border);
    CGContextStrokePath(c);
    CGContextRestoreGState(c);   // (the clip from MSBDDriveModernShellBegin)
}

// An emblem pressed into the face: a light edge just below it, then the ink.
static inline void MSBDDrivePressedFill(CGContextRef c, CGPathRef p, CGFloat s, const CGFloat ink[4], CGFloat lightAlpha) {
    if (s >= 24.0 && lightAlpha > 0.0) {
        CGAffineTransform t = CGAffineTransformMakeTranslation(0.0, MAX(0.5, s * 0.0055));
        CGPathRef lp = CGPathCreateCopyByTransformingPath(p, &t);
        if (lp) {
            CGContextAddPath(c, lp);
            MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, lightAlpha, 0);
            CGContextFillPath(c);
            CGPathRelease(lp);
        }
    }
    CGContextAddPath(c, p);
    CGContextSetFillColor(c, ink);
    CGContextFillPath(c);
}

// Modern (macOS Tahoe) external disk: a golden-yellow box, its face in two tones, a USB-C plug pressed into it, a
// light base band with a white light. Our own drawing from the look of macOS Tahoe's external disk (no Apple file).
static inline void MSBDDriveIconDrawExternal(CGContextRef c, CGFloat s) {
    if (!c || s < 12.0) return;
    CGContextSaveGState(c);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextSetFillColorSpace(c, cs);
    CGContextSetStrokeColorSpace(c, cs);
    MSBDDriveModernGeom g = MSBDDriveModernGeometry(s);
    MSBDDriveModernLook k = {
        .edge = { 0.80, 0.52, 0.04 }, .hi = { 1.00, 0.86, 0.36 }, .face = { 0.985, 0.735, 0.085 }, .faceLow = { 0.99, 0.70, 0.10 },
        .lift = 0.20,
        .band0 = { 0.90, 0.90, 0.91 }, .band1 = { 0.72, 0.72, 0.74 },
        .border = { 0.50, 0.32, 0.02, 0.35 }
    };
    CGPathRef bodyPath = MSBDDriveModernShellBegin(c, cs, s, &k, g);

    // The USB-C plug: its metal tip, the grip, the cable narrowing away.
    {
        CGFloat cx = g.x0 + g.w * 0.5, faceH = g.capY0 - g.y0;
        CGFloat tipW = g.w * 0.088, tipH = faceH * 0.075, tipY = g.y0 + faceH * 0.205;
        CGFloat gripW = g.w * 0.142, gripH = faceH * 0.235, gripY = tipY + tipH;
        CGFloat cabY = gripY + gripH, cabH = faceH * 0.235, cabW0 = g.w * 0.042, cabW1 = g.w * 0.020;
        CGMutablePathRef p = CGPathCreateMutable();
        CGFloat tr = MIN(tipW, tipH) * 0.28;
        CGPathAddRoundedRect(p, NULL, CGRectMake(cx - tipW * 0.5, tipY, tipW, tipH + tr), tr, tr);
        CGFloat gr = gripW * 0.24;
        CGPathAddRoundedRect(p, NULL, CGRectMake(cx - gripW * 0.5, gripY, gripW, gripH), gr, gr);
        CGPathMoveToPoint(p, NULL, cx - cabW0 * 0.5, cabY - gr);
        CGPathAddLineToPoint(p, NULL, cx + cabW0 * 0.5, cabY - gr);
        CGPathAddLineToPoint(p, NULL, cx + cabW1 * 0.5, cabY + cabH - cabW1 * 0.5);
        CGPathAddArcToPoint(p, NULL, cx + cabW1 * 0.5, cabY + cabH, cx, cabY + cabH, cabW1 * 0.5);
        CGPathAddArcToPoint(p, NULL, cx - cabW1 * 0.5, cabY + cabH, cx - cabW1 * 0.5, cabY + cabH - cabW1 * 0.5, cabW1 * 0.5);
        CGPathCloseSubpath(p);
        CGFloat ink[4] = { 0.86, 0.50, 0.06, 0.82 };
        MSBDDrivePressedFill(c, p, s, ink, 0.30);
        CGPathRelease(p);
    }
    MSBDDriveModernShellEnd(c, cs, s, &k, g, bodyPath);
    CGPathRelease(bodyPath);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

// Modern (macOS Tahoe) removable media (USB sticks, SD cards): a light silver box with a ring and a down arrow pressed
// into it, the same light base band.
static inline void MSBDDriveIconDrawRemovable(CGContextRef c, CGFloat s) {
    if (!c || s < 12.0) return;
    CGContextSaveGState(c);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextSetFillColorSpace(c, cs);
    CGContextSetStrokeColorSpace(c, cs);
    MSBDDriveModernGeom g = MSBDDriveModernGeometry(s);
    MSBDDriveModernLook k = {
        .edge = { 0.66, 0.67, 0.69 }, .hi = { 0.985, 0.985, 0.99 }, .face = { 0.925, 0.928, 0.935 }, .faceLow = { 0.90, 0.905, 0.915 },
        .lift = 0.0,
        .band0 = { 0.88, 0.88, 0.89 }, .band1 = { 0.70, 0.70, 0.72 },
        .border = { 0.35, 0.36, 0.38, 0.30 }
    };
    CGPathRef bodyPath = MSBDDriveModernShellBegin(c, cs, s, &k, g);
    {
        CGFloat cx = g.x0 + g.w * 0.5, faceH = g.capY0 - g.y0, cy = g.y0 + faceH * 0.47;
        CGFloat R = g.w * 0.205, lw = MAX(1.0, g.w * 0.034);
        CGMutablePathRef p = CGPathCreateMutable();
        CGPathAddEllipseInRect(p, NULL, CGRectMake(cx - R, cy - R, R * 2.0, R * 2.0));
        CGPathMoveToPoint(p, NULL, cx, cy - R * 0.50);
        CGPathAddLineToPoint(p, NULL, cx, cy + R * 0.46);
        CGPathMoveToPoint(p, NULL, cx - R * 0.36, cy + R * 0.10);
        CGPathAddLineToPoint(p, NULL, cx, cy + R * 0.48);
        CGPathAddLineToPoint(p, NULL, cx + R * 0.36, cy + R * 0.10);
        CGPathRef stroked = CGPathCreateCopyByStrokingPath(p, NULL, lw, kCGLineCapRound, kCGLineJoinRound, 10.0);
        if (stroked) {
            CGFloat ink[4] = { 0.70, 0.705, 0.72, 1.0 };
            MSBDDrivePressedFill(c, stroked, s, ink, 0.75);
            CGPathRelease(stroked);
        }
        CGPathRelease(p);
    }
    MSBDDriveModernShellEnd(c, cs, s, &k, g, bodyPath);
    CGPathRelease(bodyPath);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

// ---------------------------------------------------------------------------------------------------------------
// Classic pictures (the disk icons of macOS Sequoia and earlier): our own drawings from their look, never Apple's files.

// A rounded quadrilateral (corners in order), each corner rounded by its radius.
static inline CGPathRef MSBDDriveCreateRoundQuad(const CGPoint p[4], const CGFloat r[4]) {
    CGMutablePathRef q = CGPathCreateMutable();
    CGPoint m = CGPointMake((p[3].x + p[0].x) * 0.5, (p[3].y + p[0].y) * 0.5);
    CGPathMoveToPoint(q, NULL, m.x, m.y);
    for (int i = 0; i < 4; i++) {
        const CGPoint a = p[i], b = p[(i + 1) % 4];
        CGPathAddArcToPoint(q, NULL, a.x, a.y, b.x, b.y, r[i]);
    }
    CGPathCloseSubpath(q);
    return q;
}

// The classic portable drive (external disk in gold, removable media in silver): its top seen from the front and
// above, rounded sides, a grey front plate in a dark rim with a green light.
typedef struct {
    CGFloat edge[3], hi[3], top[3], bottom[3];
    CGFloat border[4];
} MSBDDrivePortableLook;

static inline void MSBDDriveDrawPortable(CGContextRef c, CGFloat s, const MSBDDrivePortableLook *k) {
    if (!c || s < 12.0) return;
    CGContextSaveGState(c);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextSetFillColorSpace(c, cs);
    CGContextSetStrokeColorSpace(c, cs);

    const CGFloat backY = s * 0.075, frontY = s * 0.865, plateY0 = s * 0.775, plateY1 = s * 0.925;
    const CGPoint quad[4] = { { s * 0.150, backY }, { s * 0.850, backY }, { s * 0.945, frontY }, { s * 0.055, frontY } };
    const CGFloat radii[4] = { s * 0.080, s * 0.080, s * 0.040, s * 0.040 };
    CGPathRef body = MSBDDriveCreateRoundQuad(quad, radii);
    CGRect plate = CGRectMake(s * 0.040, plateY0, s * 0.920, plateY1 - plateY0);
    CGMutablePathRef platePath = CGPathCreateMutable();
    MSBDDriveAddStadiumPath(platePath, plate);

    if (s >= 20.0) {   // (one soft shadow under body and plate)
        CGContextSaveGState(c);
        CGFloat shCol[4] = { 0.0, 0.0, 0.0, 0.30 };
        CGColorRef shCG = CGColorCreate(cs, shCol);
        CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.022), s * 0.040, shCG);
        CGColorRelease(shCG);
        CGContextSetFillColor(c, (CGFloat[4]){ k->top[0], k->top[1], k->top[2], 1.0 });
        CGContextBeginTransparencyLayer(c, NULL);
        CGContextAddPath(c, body); CGContextFillPath(c);
        CGContextAddPath(c, platePath); CGContextFillPath(c);
        CGContextEndTransparencyLayer(c);
        CGContextRestoreGState(c);
    }

    // The top: its colour down the face, the rounded sides as bands along the slanted edges.
    CGContextSaveGState(c);
    CGContextAddPath(c, body);
    CGContextClip(c);
    {
        CGFloat l[3] = { 0.0, 0.55, 1.0 };
        CGFloat cc[12] = { k->top[0], k->top[1], k->top[2], 1.0,
                           (k->top[0] + k->bottom[0]) * 0.5, (k->top[1] + k->bottom[1]) * 0.5, (k->top[2] + k->bottom[2]) * 0.5, 1.0,
                           k->bottom[0], k->bottom[1], k->bottom[2], 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 3, CGPointMake(0, backY), CGPointMake(0, plateY0), 1);
    }
    for (int side = 0; side < 2; side++) {   // (0 left, 1 right)
        CGPoint a = side ? quad[1] : quad[0], b = side ? quad[2] : quad[3];
        CGFloat dx = b.x - a.x, dy = b.y - a.y, len = sqrt(dx * dx + dy * dy);
        if (len <= 0.0) continue;
        CGFloat nx = dy / len, ny = -dx / len;   // (a normal pointing into the face)
        if (side) { nx = -nx; ny = -ny; }
        CGPoint mid = CGPointMake((a.x + b.x) * 0.5, (a.y + b.y) * 0.5);
        CGFloat band = s * 0.145;
        CGFloat l[5] = { 0.0, 0.07, 0.20, 0.45, 1.0 };
        CGFloat cc[20] = { k->edge[0], k->edge[1], k->edge[2], 1.0,
                           k->edge[0], k->edge[1], k->edge[2], 0.75,
                           k->hi[0], k->hi[1], k->hi[2], 0.85,
                           k->hi[0], k->hi[1], k->hi[2], 0.18,
                           k->hi[0], k->hi[1], k->hi[2], 0.0 };
        MSBDDriveLinear(c, cs, cc, l, 5, mid, CGPointMake(mid.x + nx * band, mid.y + ny * band), 0);
    }
    {   // (the back edge catches the light)
        CGFloat l[3] = { 0.0, 0.35, 1.0 };
        CGFloat cc[12] = { 1.0, 1.0, 1.0, 0.40,   1.0, 1.0, 1.0, 0.10,   1.0, 1.0, 1.0, 0.0 };
        MSBDDriveLinear(c, cs, cc, l, 3, CGPointMake(0, backY), CGPointMake(0, backY + s * 0.09), 0);
    }
    CGContextAddPath(c, body);
    CGContextSetLineWidth(c, MAX(0.5, s * 0.008));
    CGContextSetStrokeColor(c, k->border);
    CGContextStrokePath(c);
    CGContextRestoreGState(c);

    // The front plate: a dark rim, the grey plate, its top lit, the green light near the right end.
    CGContextAddPath(c, platePath);
    MSBDDriveSetRGB(c, 0.13, 0.135, 0.15, 1.0, 0);
    CGContextFillPath(c);
    CGFloat rim = s < 32.0 ? MAX(0.45, s * 0.03) : MAX(0.7, s * 0.0115);   // (small sizes: a thin rim, the plate stays grey)
    CGRect inner = CGRectInset(plate, rim, rim);
    if (inner.size.width > 4.0 && inner.size.height > 0.8) {
        CGMutablePathRef ip = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(ip, inner);
        CGContextSaveGState(c);
        CGContextAddPath(c, ip);
        CGContextClip(c);
        CGFloat l[4] = { 0.0, 0.18, 0.62, 1.0 };
        CGFloat cc[16] = { 0.90, 0.905, 0.91, 1.0,   0.79, 0.795, 0.80, 1.0,   0.70, 0.705, 0.715, 1.0,   0.58, 0.585, 0.60, 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 4, CGPointMake(0, CGRectGetMinY(inner)), CGPointMake(0, CGRectGetMaxY(inner)), 1);
        // (brushed across: a faint lighter middle)
        CGFloat hl[3] = { 0.0, 0.5, 1.0 };
        CGFloat hc[12] = { 0.0, 0.0, 0.0, 0.10,   1.0, 1.0, 1.0, 0.10,   0.0, 0.0, 0.0, 0.12 };
        MSBDDriveLinear(c, cs, hc, hl, 3, CGPointMake(CGRectGetMinX(inner), 0), CGPointMake(CGRectGetMaxX(inner), 0), 1);
        CGContextAddPath(c, ip);
        CGContextSetLineWidth(c, MAX(0.6, s * 0.009));
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.55, 1);
        CGContextStrokePath(c);
        CGFloat lr = s >= 24.0 ? MAX(0.9, inner.size.height * 0.135) : 0.0;   // (no light below 24 pt: it would fill the plate)
        CGFloat lx = CGRectGetMinX(inner) + inner.size.width * 0.915, ly = CGRectGetMidY(inner) + inner.size.height * 0.05;
        if (lr > 0.0) {
            if (s >= 32.0) {
                CGFloat gc[4] = { 0.30, 1.0, 0.25, 0.9 };
                CGColorRef glow = CGColorCreate(cs, gc);
                CGContextSetShadowWithColor(c, CGSizeZero, lr * 1.5, glow);
                CGColorRelease(glow);
            }
            MSBDDriveSetRGB(c, 0.10, 0.55, 0.08, 1.0, 0);
            CGContextFillEllipseInRect(c, CGRectMake(lx - lr, ly - lr, lr * 2.0, lr * 2.0));
            CGContextSetShadowWithColor(c, CGSizeZero, 0.0, NULL);
            CGFloat gl[2] = { 0.0, 1.0 };
            CGFloat gcc[8] = { 0.55, 1.0, 0.45, 1.0,   0.12, 0.78, 0.10, 1.0 };
            CGContextSaveGState(c);
            CGContextAddEllipseInRect(c, CGRectMake(lx - lr * 0.8, ly - lr * 0.8, lr * 1.6, lr * 1.6));
            CGContextClip(c);
            MSBDDriveLinear(c, cs, gcc, gl, 2, CGPointMake(0, ly - lr), CGPointMake(0, ly + lr), 1);
            CGContextRestoreGState(c);
        }
        CGContextRestoreGState(c);
        CGPathRelease(ip);
    }
    CGPathRelease(platePath);
    CGPathRelease(body);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

static inline void MSBDDriveIconDrawClassicExternal(CGContextRef c, CGFloat s) {
    MSBDDrivePortableLook k = {
        .edge = { 0.62, 0.36, 0.00 }, .hi = { 1.00, 0.86, 0.34 },
        .top = { 0.92, 0.58, 0.02 }, .bottom = { 0.99, 0.75, 0.12 },
        .border = { 0.45, 0.25, 0.0, 0.45 }
    };
    MSBDDriveDrawPortable(c, s, &k);
}

static inline void MSBDDriveIconDrawClassicRemovable(CGContextRef c, CGFloat s) {
    MSBDDrivePortableLook k = {
        .edge = { 0.36, 0.37, 0.41 }, .hi = { 0.93, 0.95, 0.98 },
        .top = { 0.66, 0.69, 0.74 }, .bottom = { 0.84, 0.90, 0.96 },
        .border = { 0.25, 0.26, 0.30, 0.45 }
    };
    MSBDDriveDrawPortable(c, s, &k);
}

// The classic internal hard disk: an aluminium top plate seen from the front and above (six star screws, the arm's
// groove around the round platter, a black label with a warning triangle), a darker base with a vent grille.
// The plate's own coordinates (u across, v back to front, both 0..1) are placed on its quadrilateral.
typedef struct { CGFloat backY, frontY, backL, backR, frontL, frontR; } MSBDDriveQuad;

static inline CGPoint MSBDDriveQuadAt(const MSBDDriveQuad *q, CGFloat u, CGFloat v) {
    CGFloat l = q->backL + (q->frontL - q->backL) * v, r = q->backR + (q->frontR - q->backR) * v;
    return CGPointMake(l + (r - l) * u, q->backY + (q->frontY - q->backY) * v);
}

// Adds to p the plate-space ellipse arc (centre cu,cv, radii ru,rv) from angle a0 to a1 (radians, 0 = right, pi/2 =
// toward the front), as short lines (steps per full turn), each point placed on the plate.
static inline void MSBDDriveQuadArc(CGMutablePathRef p, const MSBDDriveQuad *q, CGFloat cu, CGFloat cv, CGFloat ru, CGFloat rv,
                                    CGFloat a0, CGFloat a1, int stepsPerTurn, int moveFirst) {
    int n = (int)ceil(fabs(a1 - a0) / (2.0 * M_PI) * stepsPerTurn);
    if (n < 2) n = 2;
    for (int i = 0; i <= n; i++) {
        CGFloat a = a0 + (a1 - a0) * i / n;
        CGPoint pt = MSBDDriveQuadAt(q, cu + ru * cos(a), cv + rv * sin(a));
        if (i == 0 && moveFirst) CGPathMoveToPoint(p, NULL, pt.x, pt.y);
        else CGPathAddLineToPoint(p, NULL, pt.x, pt.y);
    }
}

static inline void MSBDDriveQuadLine(CGMutablePathRef p, const MSBDDriveQuad *q, CGFloat u, CGFloat v) {
    CGPoint pt = MSBDDriveQuadAt(q, u, v);
    CGPathAddLineToPoint(p, NULL, pt.x, pt.y);
}

// A plate-space rounded rectangle placed on the plate.
static inline CGPathRef MSBDDriveCreateQuadRoundRect(const MSBDDriveQuad *q, CGFloat u0, CGFloat v0, CGFloat u1, CGFloat v1, CGFloat ru, CGFloat rv) {
    CGMutablePathRef p = CGPathCreateMutable();
    MSBDDriveQuadArc(p, q, u0 + ru, v0 + rv, ru, rv, M_PI, 1.5 * M_PI, 48, 1);
    MSBDDriveQuadArc(p, q, u1 - ru, v0 + rv, ru, rv, 1.5 * M_PI, 2.0 * M_PI, 48, 0);
    MSBDDriveQuadArc(p, q, u1 - ru, v1 - rv, ru, rv, 0.0, 0.5 * M_PI, 48, 0);
    MSBDDriveQuadArc(p, q, u0 + ru, v1 - rv, ru, rv, 0.5 * M_PI, M_PI, 48, 0);
    CGPathCloseSubpath(p);
    return p;
}

// A short white title in bold on the label (CoreText, upright in a +Y-down context).
static inline void MSBDDriveDrawLabelText(CGContextRef c, const char *text, CGFloat x, CGFloat baseline, CGFloat size) {
    if (!text || !text[0] || size < 3.0) return;
    CTFontRef f = CTFontCreateUIFontForLanguage(kCTFontUIFontEmphasizedSystem, size, NULL);
    if (!f) return;
    CFStringRef str = CFStringCreateWithCString(kCFAllocatorDefault, text, kCFStringEncodingUTF8);
    if (str) {
        const void *keys[2] = { kCTFontAttributeName, kCTForegroundColorFromContextAttributeName };
        const void *vals[2] = { f, kCFBooleanTrue };
        CFDictionaryRef attrs = CFDictionaryCreate(kCFAllocatorDefault, keys, vals, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
        CFAttributedStringRef as = attrs ? CFAttributedStringCreate(kCFAllocatorDefault, str, attrs) : NULL;
        CTLineRef line = as ? CTLineCreateWithAttributedString(as) : NULL;
        if (line) {
            CGContextSaveGState(c);
            CGContextSetTextMatrix(c, CGAffineTransformMakeScale(1.0, -1.0));
            CGContextSetTextPosition(c, x, baseline);
            CTLineDraw(line, c);
            CGContextRestoreGState(c);
            CFRelease(line);
        }
        if (as) CFRelease(as);
        if (attrs) CFRelease(attrs);
        CFRelease(str);
    }
    CFRelease(f);
}

static inline void MSBDDriveDrawStarScrew(CGContextRef c, CGColorSpaceRef cs, CGPoint at, CGFloat r, CGFloat squash, CGFloat s) {
    CGRect head = CGRectMake(at.x - r, at.y - r * squash, r * 2.0, r * 2.0 * squash);
    // (a dark ring, the domed head, the star)
    MSBDDriveSetRGB(c, 0.30, 0.32, 0.35, 0.85, 0);
    CGContextFillEllipseInRect(c, CGRectInset(head, -MAX(0.3, r * 0.14), -MAX(0.3, r * 0.14) * squash));
    CGContextSaveGState(c);
    CGContextAddEllipseInRect(c, head);
    CGContextClip(c);
    CGFloat l[2] = { 0.0, 1.0 };
    CGFloat cc[8] = { 0.94, 0.95, 0.96, 1.0,   0.60, 0.62, 0.66, 1.0 };
    MSBDDriveLinear(c, cs, cc, l, 2, CGPointMake(head.origin.x, head.origin.y), CGPointMake(CGRectGetMaxX(head), CGRectGetMaxY(head)), 1);
    CGContextRestoreGState(c);
    if (s < 48.0) return;
    CGMutablePathRef star = CGPathCreateMutable();
    for (int i = 0; i < 12; i++) {
        CGFloat a = -M_PI / 2.0 + i * M_PI / 6.0;
        CGFloat rr = (i % 2 == 0) ? r * 0.62 : r * 0.30;
        CGFloat x = at.x + rr * cos(a), y = at.y + rr * sin(a) * squash;
        if (i == 0) CGPathMoveToPoint(star, NULL, x, y); else CGPathAddLineToPoint(star, NULL, x, y);
    }
    CGPathCloseSubpath(star);
    CGContextAddPath(c, star);
    MSBDDriveSetRGB(c, 0.16, 0.17, 0.19, 1.0, 0);
    CGContextFillPath(c);
    CGPathRelease(star);
}

static inline void MSBDDriveIconDrawClassicInternal(CGContextRef c, CGFloat s) {
    if (!c || s < 12.0) return;
    CGContextSaveGState(c);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextSetFillColorSpace(c, cs);
    CGContextSetStrokeColorSpace(c, cs);

    const MSBDDriveQuad q = { s * 0.045, s * 0.800, s * 0.128, s * 0.872, s * 0.072, s * 0.928 };   // (macOS's own proportions: ~8 % each side)
    const CGPoint corners[4] = { { q.backL, q.backY }, { q.backR, q.backY }, { q.frontR, q.frontY }, { q.frontL, q.frontY } };
    const CGFloat radii[4] = { s * 0.058, s * 0.058, s * 0.050, s * 0.050 };
    CGPathRef plate = MSBDDriveCreateRoundQuad(corners, radii);
    const CGFloat baseY0 = q.frontY - s * 0.02, baseY1 = s * 0.962;
    CGRect base = CGRectMake(s * 0.082, baseY0, s * 0.836, baseY1 - baseY0);
    CGPathRef basePath = CGPathCreateWithRoundedRect(base, s * 0.045, s * 0.045, NULL);

    if (s >= 20.0) {   // (one soft shadow for plate and base)
        CGContextSaveGState(c);
        CGFloat shCol[4] = { 0.0, 0.0, 0.0, 0.30 };
        CGColorRef shCG = CGColorCreate(cs, shCol);
        CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.022), s * 0.040, shCG);
        CGColorRelease(shCG);
        CGContextBeginTransparencyLayer(c, NULL);
        MSBDDriveSetRGB(c, 0.6, 0.62, 0.65, 1.0, 0);
        CGContextAddPath(c, basePath); CGContextFillPath(c);
        CGContextAddPath(c, plate); CGContextFillPath(c);
        CGContextEndTransparencyLayer(c);
        CGContextRestoreGState(c);
    }

    // The base: grey feet left and right, a dark hollow between them with the vent grille.
    CGContextSaveGState(c);
    CGContextAddPath(c, basePath);
    CGContextClip(c);
    {
        CGFloat l[2] = { 0.0, 1.0 };
        CGFloat cc[8] = { 0.20, 0.21, 0.23, 1.0,   0.36, 0.37, 0.40, 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 2, CGPointMake(0, baseY0), CGPointMake(0, baseY1), 1);
    }
    for (int side = 0; side < 2; side++) {
        CGFloat fx0 = side ? s * 0.738 : s * 0.082, fx1 = side ? s * 0.918 : s * 0.262;
        CGRect foot = CGRectMake(fx0, baseY0, fx1 - fx0, baseY1 - baseY0 - s * 0.012);
        CGPathRef fp = CGPathCreateWithRoundedRect(foot, s * 0.045, s * 0.045, NULL);
        CGContextSaveGState(c);
        CGContextAddPath(c, fp);
        CGContextClip(c);
        CGFloat l[4] = { 0.0, 0.30, 0.62, 1.0 };
        CGFloat cc[16] = { 0.46, 0.47, 0.50, 1.0,   0.80, 0.81, 0.84, 1.0,   0.72, 0.73, 0.76, 1.0,   0.44, 0.45, 0.48, 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 4, CGPointMake(fx0, 0), CGPointMake(fx1, 0), 1);
        CGContextRestoreGState(c);
        CGPathRelease(fp);
    }
    {   // the grille: light fins with dark gaps, lit from above
        int fins = 8;
        CGFloat gx0 = s * 0.458, gx1 = s * 0.716, fy0 = baseY0 + s * 0.022, fy1 = baseY1 - s * 0.022;
        CGFloat pitch = (gx1 - gx0) / fins, fw = pitch * 0.48;
        for (int i = 0; i < fins; i++) {
            CGRect fin = CGRectMake(gx0 + pitch * i + (pitch - fw) * 0.5, fy0, fw, fy1 - fy0);
            CGContextSaveGState(c);
            CGContextClipToRect(c, fin);
            CGFloat l[2] = { 0.0, 1.0 };
            CGFloat cc[8] = { 0.70, 0.71, 0.74, 1.0,   0.42, 0.43, 0.46, 1.0 };
            MSBDDriveLinear(c, cs, cc, l, 2, CGPointMake(0, fy0), CGPointMake(0, fy1), 1);
            CGContextRestoreGState(c);
        }
    }
    {   // the bottom lip
        CGRect lip = CGRectMake(s * 0.092, baseY1 - s * 0.018, s * 0.816, s * 0.016);
        CGPathRef lp = CGPathCreateWithRoundedRect(lip, lip.size.height * 0.5, lip.size.height * 0.5, NULL);
        CGContextAddPath(c, lp);
        MSBDDriveSetRGB(c, 0.62, 0.63, 0.66, 1.0, 0);
        CGContextFillPath(c);
        CGPathRelease(lp);
    }
    CGContextRestoreGState(c);

    // The plate's thickness: its front edge, a lighter band just under the face.
    {
        CGAffineTransform down = CGAffineTransformMakeTranslation(0.0, s * 0.020);
        CGPathRef edge = CGPathCreateCopyByTransformingPath(plate, &down);
        if (edge) {
            CGContextSaveGState(c);
            CGContextAddPath(c, edge);
            CGContextClip(c);
            CGFloat l[2] = { 0.0, 1.0 };
            CGFloat cc[8] = { 0.80, 0.82, 0.85, 1.0,   0.56, 0.58, 0.62, 1.0 };
            MSBDDriveLinear(c, cs, cc, l, 2, CGPointMake(0, q.frontY - s * 0.02), CGPointMake(0, q.frontY + s * 0.02), 1);
            CGContextRestoreGState(c);
            CGPathRelease(edge);
        }
    }

    // The face: brushed aluminium, lighter at the back left.
    CGContextSaveGState(c);
    CGContextAddPath(c, plate);
    CGContextClip(c);
    {
        CGFloat l[3] = { 0.0, 0.5, 1.0 };
        CGFloat cc[12] = { 0.84, 0.865, 0.895, 1.0,   0.765, 0.795, 0.83, 1.0,   0.70, 0.73, 0.77, 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 3, CGPointMake(q.backL, q.backY), CGPointMake(q.frontR, q.frontY), 1);
    }
    if (s >= 96.0) {   // (the brushing: faint lines across, a fixed pattern)
        unsigned int seed = 0x2F6Bu;
        CGFloat step = MAX(1.0, s / 300.0);
        CGContextSetLineWidth(c, step * 0.6);
        for (CGFloat y = q.backY; y < q.frontY; y += step) {
            seed = seed * 1103515245u + 12345u;
            CGFloat a = ((seed >> 16) & 0xFF) / 255.0;
            MSBDDriveSetRGB(c, a > 0.5 ? 1.0 : 0.0, a > 0.5 ? 1.0 : 0.0, a > 0.5 ? 1.0 : 0.0, 0.035 * fabs(a - 0.5) * 2.0 + 0.01, 1);
            CGContextBeginPath(c);
            CGContextMoveToPoint(c, 0.0, y);
            CGContextAddLineToPoint(c, s, y);
            CGContextStrokePath(c);
        }
    }

    // The arm's groove: a "d" around the platter, its stem up the right to the label's raised pad.
    const CGFloat cu = 0.49, cv = 0.60, ru = 0.375, rv = 0.32;
    const CGFloat stemL = 0.68, stemR = cu + ru, padL = 0.165, padT = 0.045, padB = 0.228;
    const CGFloat ae = 2.0 * M_PI - acos((stemL - cu) / ru);   // (where the circle meets the stem's left edge)
    CGMutablePathRef groove = CGPathCreateMutable();
    {
        const CGFloat cr = 0.022, cvr = 0.028;   // (corner radii, across and back to front)
        MSBDDriveQuadArc(groove, &q, padL + cr, padT + cvr, cr, cvr, M_PI, 1.5 * M_PI, 48, 1);
        MSBDDriveQuadArc(groove, &q, stemR - cr, padT + cvr, cr, cvr, 1.5 * M_PI, 2.0 * M_PI, 48, 0);
        MSBDDriveQuadLine(groove, &q, stemR, cv);
        MSBDDriveQuadArc(groove, &q, cu, cv, ru, rv, 0.0, ae, 160, 0);
        MSBDDriveQuadLine(groove, &q, stemL, padB + cvr);
        MSBDDriveQuadArc(groove, &q, stemL - cr, padB + cvr, cr, cvr, 0.0, -0.5 * M_PI, 48, 0);
        MSBDDriveQuadArc(groove, &q, padL + cr, padB - cvr, cr, cvr, 0.5 * M_PI, M_PI, 48, 0);
        CGPathCloseSubpath(groove);
    }
    {
        CGFloat gw = MAX(0.6, s * 0.0095);
        CGAffineTransform lit = CGAffineTransformMakeTranslation(s * 0.003, s * 0.0045);
        CGPathRef litPath = CGPathCreateCopyByTransformingPath(groove, &lit);
        CGContextSetLineJoin(c, kCGLineJoinRound);
        if (litPath) {
            CGContextAddPath(c, litPath);
            CGContextSetLineWidth(c, gw);
            MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.80, 1);
            CGContextStrokePath(c);
            CGPathRelease(litPath);
        }
        CGContextAddPath(c, groove);
        CGContextSetLineWidth(c, gw);
        MSBDDriveSetRGB(c, 0.30, 0.32, 0.36, 0.85, 1);
        CGContextStrokePath(c);
    }
    CGPathRelease(groove);

    // The platter: a raised disc in a ring.
    {
        const CGFloat pu = 0.495, pv = 0.625, pr = 0.158, prv = 0.13;
        CGMutablePathRef ring = CGPathCreateMutable();
        MSBDDriveQuadArc(ring, &q, pu, pv, pr * 1.13, prv * 1.13, 0.0, 2.0 * M_PI, 160, 1);
        CGPathCloseSubpath(ring);
        CGMutablePathRef disc = CGPathCreateMutable();
        MSBDDriveQuadArc(disc, &q, pu, pv, pr, prv, 0.0, 2.0 * M_PI, 160, 1);
        CGPathCloseSubpath(disc);
        CGFloat gw = MAX(0.5, s * 0.0065);
        CGAffineTransform lit = CGAffineTransformMakeTranslation(s * 0.002, s * 0.004);
        CGPathRef litRing = CGPathCreateCopyByTransformingPath(ring, &lit);
        if (litRing) { CGContextAddPath(c, litRing); CGContextSetLineWidth(c, gw); MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.75, 1); CGContextStrokePath(c); CGPathRelease(litRing); }
        CGContextAddPath(c, ring); CGContextSetLineWidth(c, gw); MSBDDriveSetRGB(c, 0.32, 0.34, 0.38, 0.8, 1); CGContextStrokePath(c);
        // (the disc's edge, darker toward the front, then its face)
        CGAffineTransform down = CGAffineTransformMakeTranslation(0.0, s * 0.008);
        CGPathRef edge = CGPathCreateCopyByTransformingPath(disc, &down);
        if (edge) { CGContextAddPath(c, edge); MSBDDriveSetRGB(c, 0.52, 0.55, 0.60, 1.0, 0); CGContextFillPath(c); CGPathRelease(edge); }
        CGContextSaveGState(c);
        CGContextAddPath(c, disc);
        CGContextClip(c);
        CGRect bb = CGPathGetBoundingBox(disc);
        CGFloat l[2] = { 0.0, 1.0 };
        CGFloat cc[8] = { 0.90, 0.92, 0.945, 1.0,   0.74, 0.77, 0.81, 1.0 };
        MSBDDriveLinear(c, cs, cc, l, 2, CGPointMake(bb.origin.x, bb.origin.y), CGPointMake(CGRectGetMaxX(bb), CGRectGetMaxY(bb)), 1);
        CGContextRestoreGState(c);
        CGContextAddPath(c, disc); CGContextSetLineWidth(c, MAX(0.5, s * 0.004)); MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.55, 1); CGContextStrokePath(c);
        CGPathRelease(disc);
        CGPathRelease(ring);
    }

    // The label: black, on the raised pad; a title, a rule, a warning triangle (our own short text, no Apple wording).
    {
        const CGFloat lu0 = 0.192, lv0 = 0.068, lu1 = 0.652, lv1 = 0.188;
        CGPathRef label = MSBDDriveCreateQuadRoundRect(&q, lu0, lv0, lu1, lv1, 0.012, 0.016);
        CGContextAddPath(c, label);
        MSBDDriveSetRGB(c, 0.055, 0.058, 0.065, 1.0, 0);
        CGContextFillPath(c);
        CGContextAddPath(c, label);
        CGContextSetLineWidth(c, MAX(0.4, s * 0.003));
        MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.30, 1);
        CGContextStrokePath(c);
        CGPathRelease(label);
        if (s >= 28.0) {
            CGPoint o = MSBDDriveQuadAt(&q, lu0, lv0), xr = MSBDDriveQuadAt(&q, lu1, lv0), yb = MSBDDriveQuadAt(&q, lu0, lv1);
            CGFloat lw = xr.x - o.x, lh = yb.y - o.y;
            CGContextSaveGState(c);
            // (the label's own frame: x along its back edge, y down its left edge)
            CGAffineTransform t = CGAffineTransformMake((xr.x - o.x) / lw, (xr.y - o.y) / lw, (yb.x - o.x) / lh, (yb.y - o.y) / lh, o.x, o.y);
            CGContextConcatCTM(c, t);
            MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 1.0, 0);
            if (s >= 48.0) MSBDDriveDrawLabelText(c, "iPad", lw * 0.045, lh * 0.36, lh * 0.27);
            CGContextFillRect(c, CGRectMake(lw * 0.045, lh * 0.45, lw * 0.64, MAX(0.5, lh * 0.035)));
            if (s >= 96.0) {   // (fine print, as bars: no words)
                const CGFloat lens[3] = { 0.52, 0.56, 0.47 };
                MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.42, 0);
                for (int i = 0; i < 3; i++) CGContextFillRect(c, CGRectMake(lw * 0.045, lh * (0.57 + 0.13 * i), lw * lens[i], lh * 0.055));
            }
            // the warning triangle, its exclamation mark
            CGFloat tcx = lw * 0.855, tcy = lh * 0.53, ts = lh * 0.62;
            CGMutablePathRef tri = CGPathCreateMutable();
            CGPoint ta = CGPointMake(tcx, tcy - ts * 0.48), tb = CGPointMake(tcx + ts * 0.56, tcy + ts * 0.44), tc = CGPointMake(tcx - ts * 0.56, tcy + ts * 0.44);
            CGFloat tr = ts * 0.10;
            CGPathMoveToPoint(tri, NULL, (ta.x + tc.x) * 0.5, (ta.y + tc.y) * 0.5);
            CGPathAddArcToPoint(tri, NULL, ta.x, ta.y, tb.x, tb.y, tr);
            CGPathAddArcToPoint(tri, NULL, tb.x, tb.y, tc.x, tc.y, tr);
            CGPathAddArcToPoint(tri, NULL, tc.x, tc.y, ta.x, ta.y, tr);
            CGPathCloseSubpath(tri);
            MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 1.0, 0);
            CGContextAddPath(c, tri);
            CGContextFillPath(c);
            CGPathRelease(tri);
            MSBDDriveSetRGB(c, 0.055, 0.058, 0.065, 1.0, 0);
            CGFloat bw = ts * 0.10;
            CGPathRef bar = CGPathCreateWithRoundedRect(CGRectMake(tcx - bw * 0.5, tcy - ts * 0.20, bw, ts * 0.38), bw * 0.5, bw * 0.5, NULL);
            CGContextAddPath(c, bar); CGContextFillPath(c); CGPathRelease(bar);
            CGContextFillEllipseInRect(c, CGRectMake(tcx - bw * 0.6, tcy + ts * 0.24, bw * 1.2, bw * 1.2));
            CGContextRestoreGState(c);
        }
    }

    // Six star screws: the back corners, the middle of each side, the front corners.
    {
        const CGFloat su[6] = { 0.072, 0.912, 0.064, 0.925, 0.060, 0.932 };
        const CGFloat sv[6] = { 0.058, 0.058, 0.460, 0.460, 0.928, 0.928 };
        CGFloat r = MAX(0.9, s * 0.0175);
        if (s >= 24.0) for (int i = 0; i < 6; i++) MSBDDriveDrawStarScrew(c, cs, MSBDDriveQuadAt(&q, su[i], sv[i]), r, 0.82, s);
    }

    // The plate's rim: lit inside, a fine dark outline.
    CGContextAddPath(c, plate);
    CGContextSetLineWidth(c, MAX(0.8, s * 0.012));
    MSBDDriveSetRGB(c, 1.0, 1.0, 1.0, 0.55, 1);
    CGContextStrokePath(c);
    CGContextRestoreGState(c);
    CGContextAddPath(c, plate);
    CGContextSetLineWidth(c, MAX(0.5, s * 0.005));
    MSBDDriveSetRGB(c, 0.25, 0.27, 0.30, 0.55, 1);
    CGContextStrokePath(c);

    CGPathRelease(basePath);
    CGPathRelease(plate);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

// One entry for every surface: the picture for a drive's kind in the chosen style (common/DriveIconStyle.h).
static inline void MSBDDriveIconDraw(CGContextRef c, CGFloat s, int kind, int style) {
    if (style == 1) {
        if (kind == 0) MSBDDriveIconDrawClassicInternal(c, s);
        else if (kind == 2) MSBDDriveIconDrawClassicRemovable(c, s);
        else MSBDDriveIconDrawClassicExternal(c, s);
    } else {
        if (kind == 0) MSBDDriveIconDrawInternal(c, s);
        else if (kind == 2) MSBDDriveIconDrawRemovable(c, s);
        else MSBDDriveIconDrawExternal(c, s);
    }
}

#endif // MSBD_DRIVE_ICON_DRAW_H
