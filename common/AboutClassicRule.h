// AboutClassicRule.h -- Pure-C11 geometry, narrow-screen fit, OS version parser, storage bar math,
// and Monterey Light/Dark palette for Classic About This iPad (1.8.9.2).
#ifndef MSBD_ABOUT_CLASSIC_RULE_H
#define MSBD_ABOUT_CLASSIC_RULE_H

#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    double width, baseHeight, tallHeight, corner;
    double toolbarHeight, lightDiameter, lightFirstX, lightPitch, lightY;
    double segHeight, segMaxWidth;
    double emblemSize, leftColWidth;
    double buttonHeight, buttonBottomMargin;
} MSBDClassicAboutMetrics;

static const MSBDClassicAboutMetrics kMSBDClassicAboutMac = {
    580.0, 346.0, 376.0, 11.0,
    38.0, 12.0, 14.0, 20.0, 19.0,
    24.0, 356.0,
    126.0, 196.0,
    22.0, 16.0
};

typedef struct {
    double winWidth, winHeight;
    double lightsRight;
    double segLeft, segWidth, segTop;
    double leftColWidth, rightColLeft, rightColWidth;
    double specTop, specBottom;
    double buttonTop, buttonBottom;
    double scrollContentHeight;
} MSBDClassicAboutPlan;

static inline MSBDClassicAboutPlan MSBDClassicAboutFit(const MSBDClassicAboutMetrics *m, double hostW, double hostH, int specRows, int noteLines) {
    MSBDClassicAboutPlan p;
    memset(&p, 0, sizeof(p));
    double maxW = hostW > 344.0 ? (hostW - 24.0) : 320.0;
    p.winWidth = m->width < maxW ? m->width : maxW;
    if (p.winWidth < 320.0) p.winWidth = 320.0;

    double wantH = (specRows >= 8 || noteLines > 0) ? m->tallHeight : m->baseHeight;
    double maxH = hostH > 288.0 ? (hostH - 48.0) : 240.0;
    p.winHeight = wantH < maxH ? wantH : maxH;
    if (p.winHeight < 240.0) p.winHeight = 240.0;

    p.lightsRight = m->lightFirstX + 2.0 * m->lightPitch + m->lightDiameter * 0.5;
    double minSegLeft = p.lightsRight + 16.0;
    double maxSegAvail = p.winWidth - minSegLeft - 16.0;
    if (maxSegAvail < 160.0) maxSegAvail = 160.0;

    double wantSegW = m->segMaxWidth < maxSegAvail ? m->segMaxWidth : maxSegAvail;
    double centeredLeft = floor((p.winWidth - wantSegW) * 0.5);
    if (centeredLeft < minSegLeft) {
        // Shrink or shift right so segmented control never collides with traffic lights.
        double symAvail = p.winWidth - 2.0 * minSegLeft;
        if (symAvail >= 220.0) {
            p.segWidth = wantSegW < symAvail ? wantSegW : symAvail;
            p.segLeft = floor((p.winWidth - p.segWidth) * 0.5);
        } else {
            p.segLeft = minSegLeft;
            p.segWidth = p.winWidth - minSegLeft - 14.0;
        }
    } else {
        p.segWidth = wantSegW;
        p.segLeft = centeredLeft;
    }
    p.segTop = floor((m->toolbarHeight - m->segHeight) * 0.5);

    double scale = p.winWidth / m->width;
    p.leftColWidth = floor(m->leftColWidth * (scale < 1.0 ? (0.82 + 0.18 * scale) : 1.0));
    if (p.leftColWidth > p.winWidth * 0.38) p.leftColWidth = floor(p.winWidth * 0.38);
    p.rightColLeft = p.leftColWidth + 8.0;
    p.rightColWidth = p.winWidth - p.rightColLeft - 22.0;

    p.buttonTop = p.winHeight - m->buttonBottomMargin - m->buttonHeight;
    p.buttonBottom = p.buttonTop + m->buttonHeight;
    p.specTop = m->toolbarHeight + 78.0;
    p.specBottom = p.buttonTop - 12.0;
    if (p.specBottom < p.specTop + 40.0) p.specBottom = p.specTop + 40.0;

    int rows = specRows > 0 ? specRows : 0;
    int notes = noteLines > 0 ? noteLines : 0;
    p.scrollContentHeight = rows * 18.0 + (notes > 0 ? (6.0 + notes * 14.5) : 0.0) + 4.0;
    return p;
}

static inline double MSBDClassicStorageFraction(uint64_t totalBytes, uint64_t availBytes) {
    if (totalBytes == 0) return 0.0;
    if (availBytes >= totalBytes) return 0.0;
    uint64_t used = totalBytes - availBytes;
    double frac = (double)used / (double)totalBytes;
    if (!(frac >= 0.0)) return 0.0;
    if (frac > 1.0) return 1.0;
    return frac;
}

static inline void MSBDClassicParseOSVersion(const char *raw, int *outMajor, char *outVer, size_t verCap, char *outBuild, size_t buildCap) {
    if (outMajor) *outMajor = 0;
    if (outVer && verCap) outVer[0] = '\0';
    if (outBuild && buildCap) outBuild[0] = '\0';
    if (!raw || !*raw) return;

    while (*raw == ' ') raw++;
    int maj = 0;
    const char *p = raw;
    while (*p >= '0' && *p <= '9') {
        maj = maj * 10 + (*p - '0');
        p++;
    }
    if (outMajor) *outMajor = maj;

    const char *sp = strchr(raw, ' ');
    const char *lp = strchr(raw, '(');
    size_t vLen = sp ? (size_t)(sp - raw) : (lp ? (size_t)(lp - raw) : strlen(raw));
    if (outVer && verCap > 0) {
        if (vLen >= verCap) vLen = verCap - 1;
        memcpy(outVer, raw, vLen);
        outVer[vLen] = '\0';
    }
    if (lp && outBuild && buildCap > 0) {
        const char *rp = strchr(lp + 1, ')');
        size_t bLen = rp ? (size_t)(rp - (lp + 1)) : strlen(lp + 1);
        if (bLen >= buildCap) bLen = buildCap - 1;
        memcpy(outBuild, lp + 1, bLen);
        outBuild[bLen] = '\0';
    }
}

typedef struct { double r, g, b, a; } MSBDClassicRGBA;
typedef struct {
    MSBDClassicRGBA toolbar, body, divider, edge, primaryText, secondaryText, buttonFill, buttonBorder, buttonText;
} MSBDClassicPalette;

static const MSBDClassicPalette kMSBDClassicLight = {
    {236 / 255.0, 236 / 255.0, 236 / 255.0, 1.0}, // #ECECEC toolbar
    {246 / 255.0, 246 / 255.0, 246 / 255.0, 1.0}, // #F6F6F6 body
    {212 / 255.0, 212 / 255.0, 212 / 255.0, 1.0}, // #D4D4D4 toolbar hairline
    {198 / 255.0, 198 / 255.0, 202 / 255.0, 1.0}, // window edge
    { 34 / 255.0,  34 / 255.0,  34 / 255.0, 1.0}, // #222222 primary text
    { 96 / 255.0,  96 / 255.0, 100 / 255.0, 1.0}, // #606064 secondary text
    {255 / 255.0, 255 / 255.0, 255 / 255.0, 1.0}, // #FFFFFF Monterey push button
    {196 / 255.0, 196 / 255.0, 200 / 255.0, 1.0}, // button border
    { 30 / 255.0,  30 / 255.0,  30 / 255.0, 1.0}  // button text
};

static const MSBDClassicPalette kMSBDClassicDark = {
    { 45 / 255.0,  45 / 255.0,  45 / 255.0, 1.0}, // #2D2D2D toolbar
    { 30 / 255.0,  30 / 255.0,  30 / 255.0, 1.0}, // #1E1E1E body
    { 64 / 255.0,  64 / 255.0,  64 / 255.0, 1.0}, // #404040 toolbar hairline
    {255 / 255.0, 255 / 255.0, 255 / 255.0, 0.16},
    {236 / 255.0, 236 / 255.0, 238 / 255.0, 1.0}, // #ECECEE primary text
    {164 / 255.0, 164 / 255.0, 170 / 255.0, 1.0}, // #A4A4AA secondary text
    { 68 / 255.0,  68 / 255.0,  70 / 255.0, 1.0}, // #444446 dark push button
    { 92 / 255.0,  92 / 255.0,  96 / 255.0, 1.0},
    {240 / 255.0, 240 / 255.0, 242 / 255.0, 1.0}
};

static inline double MSBDClassicSRGBLin(double c) {
    return c <= 0.03928 ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4);
}

static inline double MSBDClassicLuminance(MSBDClassicRGBA c) {
    return 0.2126 * MSBDClassicSRGBLin(c.r) + 0.7152 * MSBDClassicSRGBLin(c.g) + 0.0722 * MSBDClassicSRGBLin(c.b);
}

static inline double MSBDClassicContrastRatio(MSBDClassicRGBA fg, MSBDClassicRGBA bg) {
    double l1 = MSBDClassicLuminance(fg), l2 = MSBDClassicLuminance(bg);
    double hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
}

// Style resolution: About This iPad ships ON by default in Modern style on both fresh installs
// and upgrades without a saved choice (prefValue == NULL or empty -> 0 = Modern; "classic" -> 1 = Classic).
static inline int MSBDAboutStyleIsClassic(const char *prefValue) {
    return (prefValue && strcmp(prefValue, "classic") == 0) ? 1 : 0;
}

#endif
