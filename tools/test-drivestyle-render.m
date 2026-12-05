// test-drivestyle-render.m -- the six disk pictures of common/DriveIconDraw.h drawn on the Mac (CoreGraphics, +Y down as
// in UIKit) at 12..512 pt and 1x..3x: each draws inside its square, fills a sound part of it, is the same every time,
// differs from the other pictures, carries its own colours (so a swapped picture is caught), and draws nothing below
// 12 pt. Run by tools/test-drivestyle.sh (also under ASan + UBSan).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#include "../common/DriveIconStyle.h"
#include "../common/DriveIconDraw.h"

static int fails = 0, checks = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

typedef struct { int px; unsigned char *buf; } Pic;

static Pic Draw(int kind, int style, CGFloat pt, CGFloat scale) {
    Pic p; p.px = (int)lround(pt * scale);
    p.buf = calloc((size_t)p.px * (size_t)p.px * 4, 1);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(p.buf, (size_t)p.px, (size_t)p.px, 8, (size_t)p.px * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextTranslateCTM(c, 0, p.px);
    CGContextScaleCTM(c, scale, -scale);
    MSBDDriveIconDraw(c, pt, kind, style);
    CGContextRelease(c);
    CGColorSpaceRelease(cs);
    return p;
}

typedef struct { double cover, r, g, b; int cornerA; } Stats;

static Stats Measure(Pic p) {
    Stats s = { 0, 0, 0, 0, 0 };
    long n = 0, solid = 0;
    for (int i = 0; i < p.px * p.px; i++) {
        unsigned char a = p.buf[i * 4 + 3];
        if (a > 8) n++;   // (faint anti-aliasing at the edges is not drawing)
        if (a > 200) {   // (un-premultiply the solid pixels for the colour signature)
            s.r += p.buf[i * 4] * 255.0 / a; s.g += p.buf[i * 4 + 1] * 255.0 / a; s.b += p.buf[i * 4 + 2] * 255.0 / a;
            solid++;
        }
    }
    s.cover = (double)n / ((double)p.px * p.px);
    if (solid) { s.r /= solid; s.g /= solid; s.b /= solid; }
    s.cornerA = p.buf[3];
    return s;
}

static long Diff(Pic a, Pic b) {
    long d = 0;
    for (int i = 0; i < a.px * a.px * 4; i++) d += abs((int)a.buf[i] - (int)b.buf[i]);
    return d;
}

static const char *kNames[2][3] = { { "Modern internal", "Modern external", "Modern removable" }, { "Classic internal", "Classic external", "Classic removable" } };

int main(void) {
    @autoreleasepool {
        const CGFloat sizes[] = { 12, 16, 18, 24, 32, 48, 56, 64, 72, 96, 128, 256, 512 };
        const CGFloat scales[] = { 1, 2, 3 };
        for (int style = 0; style < 2; style++)
            for (int kind = 0; kind < 3; kind++)
                for (unsigned si = 0; si < sizeof sizes / sizeof sizes[0]; si++)
                    for (unsigned sc = 0; sc < 3; sc++) {
                        CGFloat pt = sizes[si];
                        if (pt * scales[sc] > 1100) continue;
                        Pic p = Draw(kind, style, pt, scales[sc]);
                        Stats st = Measure(p);
                        CHECK(st.cornerA < 16, "%s %.0f pt @%.0fx: the top-left corner stays clear (%d)", kNames[style][kind], pt, scales[sc], st.cornerA);
                        CHECK(st.cover > 0.45 && st.cover < 0.985, "%s %.0f pt @%.0fx: covers %.2f of its square", kNames[style][kind], pt, scales[sc], st.cover);
                        free(p.buf);
                    }

        // The same picture every time; each picture differs from every other one (64 pt @2x).
        Pic all[2][3];
        for (int style = 0; style < 2; style++)
            for (int kind = 0; kind < 3; kind++) {
                all[style][kind] = Draw(kind, style, 64, 2);
                Pic again = Draw(kind, style, 64, 2);
                CHECK(Diff(all[style][kind], again) == 0, "%s: drawn the same twice", kNames[style][kind]);
                free(again.buf);
            }
        long px4 = 128L * 128L * 4L;
        for (int a = 0; a < 6; a++)
            for (int b = a + 1; b < 6; b++) {
                long d = Diff(all[a / 3][a % 3], all[b / 3][b % 3]);
                CHECK(d > px4 * 8, "%s and %s differ clearly (%ld)", kNames[a / 3][a % 3], kNames[b / 3][b % 3], d);
            }

        // Each picture's colours (the solid pixels' mean): a swapped picture fails here.
        Stats m[2][3];
        for (int style = 0; style < 2; style++) for (int kind = 0; kind < 3; kind++) m[style][kind] = Measure(all[style][kind]);
        CHECK(m[0][1].r > 200 && m[0][1].g > 140 && m[0][1].b < 120 && m[0][1].r - m[0][1].b > 110, "Modern external is golden yellow (%.0f %.0f %.0f)", m[0][1].r, m[0][1].g, m[0][1].b);
        CHECK(m[1][1].r > 190 && m[1][1].g > 110 && m[1][1].b < 110 && m[1][1].r - m[1][1].b > 110, "Classic external is gold-orange (%.0f %.0f %.0f)", m[1][1].r, m[1][1].g, m[1][1].b);
        CHECK(m[0][2].r > 200 && fabs(m[0][2].r - m[0][2].b) < 20, "Modern removable is light silver (%.0f %.0f %.0f)", m[0][2].r, m[0][2].g, m[0][2].b);
        CHECK(m[1][2].b >= m[1][2].r && m[1][2].r > 140 && m[1][2].b - m[1][2].r < 50, "Classic removable is cool silver (%.0f %.0f %.0f)", m[1][2].r, m[1][2].g, m[1][2].b);
        CHECK(fabs(m[0][0].r - m[0][0].b) < 25 && m[0][0].r > 150, "Modern internal is neutral silver (%.0f %.0f %.0f)", m[0][0].r, m[0][0].g, m[0][0].b);
        CHECK(fabs(m[1][0].r - m[1][0].b) < 40 && m[1][0].b >= m[1][0].r - 5 && m[1][0].r > 120 && m[1][0].r < 215, "Classic internal is aluminium grey (%.0f %.0f %.0f)", m[1][0].r, m[1][0].g, m[1][0].b);
        // The classic internal disk has its black label near the top (a dark run of pixels in the upper fifth).
        {
            Pic p = all[1][0]; long dark = 0;
            for (int y = (int)(p.px * 0.06); y < (int)(p.px * 0.19); y++)
                for (int x = (int)(p.px * 0.25); x < (int)(p.px * 0.60); x++) {
                    unsigned char *q = p.buf + ((long)y * p.px + x) * 4;
                    if (q[3] > 200 && q[0] < 40 && q[1] < 40 && q[2] < 40) dark++;
                }
            CHECK(dark > 250, "Classic internal: the black label at the top (%ld dark pixels)", dark);
        }
        for (int style = 0; style < 2; style++) for (int kind = 0; kind < 3; kind++) free(all[style][kind].buf);

        // Below 12 pt nothing is drawn (the surfaces never ask; a mistake draws nothing rather than mush).
        for (int kind = 0; kind < 3; kind++) for (int style = 0; style < 2; style++) {
            Pic p = Draw(kind, style, 11, 2);
            CHECK(Measure(p).cover == 0.0, "%s: nothing below 12 pt", kNames[style][kind]);
            free(p.buf);
        }
        // A NULL context is refused.
        for (int kind = 0; kind < 3; kind++) for (int style = 0; style < 2; style++) MSBDDriveIconDraw(NULL, 64, kind, style);
        checks++;
    }
    printf("%s  test-drivestyle pictures: %d/%d checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
