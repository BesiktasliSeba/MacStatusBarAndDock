// SPDX-License-Identifier: GPL-3.0-or-later
// DriveIconDraw.h: pure-vector CoreGraphics + CoreText Modern macOS internal ("iPad") and external
// ("External Disks") drive icons.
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

    CGFloat seamW = MAX(0.65, s * 0.0105);
    CGRect faceRect = CGRectInset(seamRect, seamW, seamW);
    if (faceRect.size.width > 4.0 && faceRect.size.height > 2.0) {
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

// Modern macOS warm anodized amber/orange external drive ("External Disks" look), sharing the
// exact 3D extruded stadium enclosure geometry with embossed white USB trident emblem.
static inline void MSBDDriveIconDrawExternal(CGContextRef c, CGFloat s) {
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

    if (s >= 20.0) {
        CGContextSaveGState(c);
        CGFloat shCol[4] = { 0.0, 0.0, 0.0, 0.26 };
        CGColorRef shCG = CGColorCreate(cs, shCol);
        CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.024), s * 0.046, shCG);
        CGColorRelease(shCG);
        CGFloat baseFill[4] = { 0.85, 0.46, 0.06, 1.0 };
        CGContextSetFillColor(c, baseFill);
        CGContextAddPath(c, bodyPath);
        CGContextFillPath(c);
        CGContextRestoreGState(c);
    }

    CGContextSaveGState(c);
    CGContextAddPath(c, bodyPath);
    CGContextClip(c);

    // Cylindrical warm gold-orange anodized aluminium gradient
    CGFloat cylLocs[9] = { 0.000, 0.045, 0.095, 0.220, 0.500, 0.780, 0.905, 0.955, 1.000 };
    CGFloat cylComp[36] = {
        0.72, 0.36, 0.03, 1.0,
        1.00, 0.78, 0.30, 1.0,   // left gold specular ridge
        0.94, 0.55, 0.09, 1.0,
        0.97, 0.62, 0.13, 1.0,
        0.96, 0.59, 0.11, 1.0,   // center warm orange-gold face
        0.95, 0.56, 0.10, 1.0,
        0.91, 0.51, 0.08, 1.0,
        1.00, 0.76, 0.28, 1.0,   // right gold specular ridge
        0.68, 0.33, 0.02, 1.0
    };
    CGGradientRef cylGrad = CGGradientCreateWithColorComponents(cs, cylComp, cylLocs, 9);
    CGContextDrawLinearGradient(c, cylGrad, CGPointMake(x0, 0), CGPointMake(x0 + w, 0), 0);
    CGGradientRelease(cylGrad);

    CGFloat vLocs[3] = { 0.0, 0.45, 1.0 };
    CGFloat vComp[12] = {
        1.0, 0.95, 0.75, 0.22,
        0.0, 0.00, 0.00, 0.00,
        0.35, 0.10, 0.00, 0.22
    };
    CGGradientRef vGrad = CGGradientCreateWithColorComponents(cs, vComp, vLocs, 3);
    CGContextDrawLinearGradient(c, vGrad, CGPointMake(0, y0), CGPointMake(0, capY0), 0);
    CGGradientRelease(vGrad);

    // Top specular rim
    {
        CGMutablePathRef topRim = CGPathCreateMutable();
        CGPathMoveToPoint(topRim, NULL, x0 + topR * 0.25, y0 + MAX(0.45, s * 0.005));
        CGPathAddLineToPoint(topRim, NULL, x0 + w - topR * 0.25, y0 + MAX(0.45, s * 0.005));
        CGContextAddPath(c, topRim);
        CGContextSetLineWidth(c, MAX(0.85, s * 0.011));
        CGContextSetLineCap(c, kCGLineCapRound);
        CGFloat topRimCol[4] = { 1.0, 0.96, 0.84, 0.78 };
        CGContextSetStrokeColor(c, topRimCol);
        CGContextStrokePath(c);
        CGPathRelease(topRim);
    }

    // Embossed white/cream USB trident symbol centered on upper face
    {
        CGFloat cx = x0 + w * 0.5;
        CGFloat faceH = capY0 - y0;
        CGFloat topY = y0 + faceH * 0.24;
        CGFloat botY = y0 + faceH * 0.77;
        CGFloat lw = MAX(1.1, s * 0.028);
        CGFloat armX = w * 0.145;
        CGFloat midY = (topY + botY) * 0.53;

        CGContextSaveGState(c);
        if (s >= 24.0) {
            CGFloat shCol[4] = { 0.42, 0.16, 0.0, 0.35 };
            CGColorRef shCG = CGColorCreate(cs, shCol);
            CGContextSetShadowWithColor(c, CGSizeMake(0.0, s * 0.008), s * 0.010, shCG);
            CGColorRelease(shCG);
        }
        CGFloat gCol[4] = { 1.0, 0.98, 0.94, 0.95 };
        CGContextSetStrokeColor(c, gCol);
        CGContextSetFillColor(c, gCol);
        CGContextSetLineWidth(c, lw);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextSetLineJoin(c, kCGLineJoinRound);

        // Central stem
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, cx, botY - s * 0.038);
        CGContextAddLineToPoint(c, cx, topY + s * 0.042);
        CGContextStrokePath(c);

        // Base circle
        CGFloat br = MAX(1.2, s * 0.038);
        CGContextFillEllipseInRect(c, CGRectMake(cx - br, botY - br * 2.0, br * 2.0, br * 2.0));

        // Top arrow head
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, cx, topY);
        CGContextAddLineToPoint(c, cx - s * 0.046, topY + s * 0.060);
        CGContextAddLineToPoint(c, cx + s * 0.046, topY + s * 0.060);
        CGContextClosePath(c);
        CGContextFillPath(c);

        // Left & right branches
        CGContextSetLineWidth(c, lw * 0.88);
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, cx, midY + s * 0.062);
        CGContextAddLineToPoint(c, cx - armX, midY - s * 0.008);
        CGContextAddLineToPoint(c, cx - armX, midY - s * 0.062);
        CGContextMoveToPoint(c, cx, midY + s * 0.028);
        CGContextAddLineToPoint(c, cx + armX, midY - s * 0.036);
        CGContextAddLineToPoint(c, cx + armX, midY - s * 0.082);
        CGContextStrokePath(c);

        CGFloat nr = MAX(1.0, s * 0.027);
        CGContextFillEllipseInRect(c, CGRectMake(cx - armX - nr, midY - s * 0.062 - nr * 2.0, nr * 2.0, nr * 2.0));
        CGContextFillRect(c, CGRectMake(cx + armX - nr, midY - s * 0.082 - nr * 2.0, nr * 2.0, nr * 2.0));
        CGContextRestoreGState(c);
    }

    // Upper-shell lip highlight above recessed bottom stadium
    {
        CGRect lipRect = CGRectMake(x0 + s * 0.004, capY0 - MAX(0.6, s * 0.007), w - s * 0.008, capH);
        CGMutablePathRef lipPath = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(lipPath, lipRect);
        CGContextAddPath(c, lipPath);
        CGContextSetLineWidth(c, MAX(0.75, s * 0.0095));
        CGFloat lipCol[4] = { 1.0, 0.90, 0.65, 0.70 };
        CGContextSetStrokeColor(c, lipCol);
        CGContextStrokePath(c);
        CGPathRelease(lipPath);
    }

    // Recessed warm bronze-amber bottom stadium end-cap with USB-C port + status LED
    CGRect seamRect = CGRectMake(x0 + MAX(0.4, s * 0.004), capY0, w - 2.0 * MAX(0.4, s * 0.004), capH);
    CGMutablePathRef seamPath = CGPathCreateMutable();
    MSBDDriveAddStadiumPath(seamPath, seamRect);
    CGFloat seamCol[4] = { 0.22, 0.09, 0.01, 1.0 };
    CGContextSetFillColor(c, seamCol);
    CGContextAddPath(c, seamPath);
    CGContextFillPath(c);
    CGPathRelease(seamPath);

    CGFloat seamW = MAX(0.65, s * 0.0105);
    CGRect faceRect = CGRectInset(seamRect, seamW, seamW);
    if (faceRect.size.width > 4.0 && faceRect.size.height > 2.0) {
        CGMutablePathRef facePath = CGPathCreateMutable();
        MSBDDriveAddStadiumPath(facePath, faceRect);

        CGContextSaveGState(c);
        CGContextAddPath(c, facePath);
        CGContextClip(c);
        CGFloat fComp[8] = {
            0.78, 0.40, 0.05, 1.0,
            0.58, 0.27, 0.02, 1.0
        };
        CGGradientRef fGrad = CGGradientCreateWithColorComponents(cs, fComp, NULL, 2);
        CGContextDrawLinearGradient(c, fGrad, CGPointMake(0, CGRectGetMinY(faceRect)), CGPointMake(0, CGRectGetMaxY(faceRect)), 0);
        CGGradientRelease(fGrad);

        CGFloat fw = faceRect.size.width, fh = faceRect.size.height;
        CGFloat fx = CGRectGetMinX(faceRect), fmidY = CGRectGetMidY(faceRect) + fh * 0.03;
        CGFloat slotH = MAX(1.2, fh * 0.36);
        CGRect usbC = CGRectMake(fx + fw * 0.36, fmidY - slotH * 0.5, fw * 0.28, slotH);
        MSBDDriveDrawRecessedCutout(c, cs, usbC, MAX(0.4, s * 0.0055), NO);

        CGFloat ledR = MAX(0.9, fh * 0.12);
        CGFloat ledCol[4] = { 1.0, 0.97, 0.90, 0.92 };
        CGContextSetFillColor(c, ledCol);
        CGContextFillEllipseInRect(c, CGRectMake(fx + fw * 0.84 - ledR, fmidY - ledR, ledR * 2.0, ledR * 2.0));

        CGContextRestoreGState(c);
        CGPathRelease(facePath);
    }

    CGContextAddPath(c, bodyPath);
    CGContextSetLineWidth(c, MAX(0.5, s * 0.006));
    CGFloat borderCol[4] = { 0.45, 0.20, 0.02, 0.32 };
    CGContextSetStrokeColor(c, borderCol);
    CGContextStrokePath(c);

    CGContextRestoreGState(c);
    CGPathRelease(bodyPath);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(c);
}

#endif // MSBD_DRIVE_ICON_DRAW_H
