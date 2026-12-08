// PreviewDecode.h -- 1.8.9.7: the size Quick Look's picture is decoded at (statusbar/Finder.h, DMQuickLookWindow; plain C, Mac-tested by
// tools/test-previewdecode.sh).
// Before: every photo was decoded at 2048 px on its long edge (2048 x 1536 x 4 bytes = 12.6 MB for a 4:3 photo) whatever the window's size;
// the window opens at 680 x 560 pt, 1360 px on a 2x screen. Now: at the pixels the window can show -- its longer side times the screen's
// scale, which no picture fitted into it can exceed --, at least 512 and never more than 2048 (the most it ever was: a window larger than
// that shows what it showed before). A window made larger (a resize, Maximize, a screen with a higher scale) decodes it again at its new size
// once it settles; a picture whose own size is below what was asked is already whole and is not decoded again.
#pragma once
#include <math.h>
#define kMSBDPreviewDecodeMin 512.0
#define kMSBDPreviewDecodeMax 2048.0
// The long edge to decode at, in pixels, for a view w x h points on a screen of the given scale. Not laid out yet (no size): 2048, as before.
static inline double MSBDPreviewDecodePx(double w, double h, double scale) {
    double m = (w > h ? w : h) * (scale > 0 ? scale : 1.0);
    if (!(m > 0)) return kMSBDPreviewDecodeMax;
    m = ceil(m - 1e-6);
    return m < kMSBDPreviewDecodeMin ? kMSBDPreviewDecodeMin : m > kMSBDPreviewDecodeMax ? kMSBDPreviewDecodeMax : m;
}
// What a finished decode stands for: the size asked, or -- the picture came back smaller than asked (a photo smaller than that) -- the most,
// so nothing larger is ever asked again for it.
static inline double MSBDPreviewDecodedPx(double askedPx, double gotLongEdge) {
    return gotLongEdge > 0 && gotLongEdge < askedPx - 0.5 ? kMSBDPreviewDecodeMax : askedPx;
}
// Decode again: the window now wants more pixels than the picture has.
static inline int MSBDPreviewRedecode(double decodedPx, double wantPx) { return wantPx > decodedPx + 0.5; }
