// common/DownloadsStackStyle.h -- Settings > Dock > Downloads > Stack Style, the tweak's own Downloads stack (a list with
// search, sources and download progress; the default, kept for its usability) or a Mac one (the Mac's fan or grid, the newest items piled on the
// Dock icon), ported from an earlier Mac-style Dock's Downloads panel and picture. Both styles show the
// same items (dock/Downloads.m DMScan, newest first by Date Added) and the same download progress (dock/DownloadProgress.h).
// The rules here are plain C: tools/test-dlstackstyle.sh runs them on the Mac (C11, ASan + UBSan) and made-to-fail copies of them.
#pragma once
#include <math.h>
#include <string.h>

#define MSBD_DL_STYLE_KEY "downloadsStackStyle"   // (com.besiktasliseba.dockmagnification: "tweak" or "mac"; never set = "tweak")
enum { MSBD_DL_STYLE_TWEAK = 0, MSBD_DL_STYLE_MAC = 1 };
// The hold switch. 1.8.9.5 switched Stack Style off (0): the first open after a Downloads From change could show the old layout of the Mac style's
// fan or grid. 1.8.9.6 fixes that at its three causes and ships it again (1): Downloads From's rows post MSBD_DL_SOURCES_NOTIFY (the warm list is read
// again, the folders watched again), the warm list keeps the Downloads From settings it was read with and never opens the stack under others
// (dock/Downloads.m DMDLWarmUsable), and an open fan or grid takes the shape its new count calls for (MSBDDLMacRebuild).
// 0 = switched off and hidden: the row and its words are out of the Dock's settings page (Root.plist, so out of the Settings search too), every
// stored value reads as the tweak's own (a stored "mac" is left as it is, never rewritten), so the Mac style's fan, grid and pile never run
// (dock/Downloads.m: their entry points test this constant, their feature markers are compiled out and listed in tools/held-features.txt).
// 1 = the feature as built, its row in Root.plist. This constant is the only switch.
#define MSBD_DL_STYLE_SHIPPED 1
// Settings > Dock > Downloads From (Safari, Other Apps) post this: the stack's warm list is read again and its folders watched again at once.
#define MSBD_DL_SOURCES_NOTIFY "com.besiktasliseba.dockmagnification/downloadsSourcesChanged"
// The stored choice as built: "mac", anything else (never set included) = the tweak's own.
static inline int MSBDDLStyleRule(const char *v) { return v && !strcmp(v, "mac") ? MSBD_DL_STYLE_MAC : MSBD_DL_STYLE_TWEAK; }
// The style in effect: the stored choice where Stack Style ships; while it is switched off, the tweak's own for every stored value.
static inline int MSBDDLStyleFromPref(const char *v) { return MSBD_DL_STYLE_SHIPPED ? MSBDDLStyleRule(v) : MSBD_DL_STYLE_TWEAK; }

// ---- What the Mac style opens: macOS's View Content As Automatic. A fan for a few items out of a bottom Dock; a grid for more, for none (it says
// "No Items"), and beside a side Dock (a fan rises out of a bottom Dock; macOS gives a side Dock the grid).
enum { MSBD_DL_VIEW_FAN = 1, MSBD_DL_VIEW_GRID = 2 };
#define MSBD_DL_FAN_MAX 9
static inline int MSBDDLMacView(unsigned long count, int sideDock) {
    return (!sideDock && count >= 1 && count <= MSBD_DL_FAN_MAX) ? MSBD_DL_VIEW_FAN : MSBD_DL_VIEW_GRID;
}

// ---- The fan: the items rise out of the stack one above the other, the newest lowest, bending to the right as they rise (the mini's curve,
// k * i * i), each name in a dark pill at the icon's left, "Open in Finder" on top. Item i (0 the newest) sits `step` points above item i - 1.
#define MSBD_DL_FAN_STEP 56.0      // (points from one item to the next: a 48 pt picture and its gap)
#define MSBD_DL_FAN_ICON 48.0
#define MSBD_DL_FAN_CURVE 0.9      // (points to the right per item squared: 9 items lean 58 pt at the top)
// How many items fit above the stack in `room` points (the top row is Open in Finder): at most MSBD_DL_FAN_MAX, at least 1 when any room.
static inline int MSBDDLFanFit(double room, double step) {
    if (!(step > 0.0) || !(room >= step * 2.0)) return room >= step ? 1 : 0;
    int n = (int)floor(room / step) - 1;
    return n < 1 ? 1 : n > MSBD_DL_FAN_MAX ? MSBD_DL_FAN_MAX : n;
}
// Item i's picture centre from the stack's top centre: right by the curve, up by i + 1/2 steps (y grows downwards: negative is up).
static inline void MSBDDLFanSlot(int i, double step, double curve, double *dx, double *dy) {
    if (i < 0) i = 0;
    if (dx) *dx = round(curve * (double)i * (double)i);
    if (dy) *dy = -((double)i + 0.5) * step;
}
// The whole fan moved left so its rightmost picture keeps `margin` points from the screen's right edge (a stack at the Dock's right end), and
// right so its leftmost label keeps them from the left edge. 0 when it fits. (rightmost / leftmost: the fan's edges where it would sit)
static inline double MSBDDLFanShift(double leftmost, double rightmost, double screenW, double margin) {
    if (rightmost > screenW - margin) return (screenW - margin) - rightmost;
    if (leftmost < margin) return margin - leftmost;
    return 0.0;
}

// ---- The grid: a panel of the items' pictures with their names under them, macOS's look; columns by the count (a square-ish block, 3 to 5 wide),
// at most `maxRows` rows on the screen before it scrolls.
#define MSBD_DL_GRID_CELL_W 96.0
#define MSBD_DL_GRID_CELL_H 102.0
#define MSBD_DL_GRID_ICON 56.0
static inline int MSBDDLGridCols(unsigned long count) {
    int c = (int)ceil(sqrt((double)(count ? count : 1)));
    return c < 3 ? 3 : c > 5 ? 5 : c;
}
static inline int MSBDDLGridRowsShown(unsigned long count, int cols, int maxRows) {
    if (cols < 1) cols = 1;
    int rows = count ? (int)((count + (unsigned long)cols - 1) / (unsigned long)cols) : 1;
    if (maxRows < 1) maxRows = 1;
    return rows < maxRows ? rows : maxRows;
}
// Items came or went while the Mac stack is open (1.8.9.6): 1 = it is built again in the shape the new count calls for -- a fan that becomes a grid
// (none, or more than nine) or the other way round, or a grid whose columns or rows shown change (its panel and arrow sized for the new count);
// 0 = the same shape, only its items filled in again. view / cols / rows: what is open (cols and rows: the grid's, as built); maxRows: the grid's
// limit on this screen, as built.
static inline int MSBDDLMacRebuild(int view, int cols, int rows, unsigned long count, int sideDock, int maxRows) {
    int want = MSBDDLMacView(count, sideDock);
    if (want != view) return 1;
    if (want != MSBD_DL_VIEW_GRID) return 0;
    int c = MSBDDLGridCols(count);
    return c != cols || MSBDDLGridRowsShown(count, c, maxRows) != rows;
}

// ---- The Dock icon as a stack (macOS's Display as Stack): the newest items' pictures piled up, at most three, the newest on top and straight, the
// ones under it a little turned (the mini's -7 / +8 degrees). k 0 is the newest.
#define MSBD_DL_PILE_MAX 3
static inline int MSBDDLPileCount(unsigned long count) { return count > MSBD_DL_PILE_MAX ? MSBD_DL_PILE_MAX : (int)count; }
static inline double MSBDDLPileAngleDeg(int k) { return k <= 0 ? 0.0 : k == 1 ? -7.0 : 8.0; }

// ---- Smoothness: the tweak's search field waits for a pause in the typing before it lists again, and the rows
// of items it showed before are used again (never rebuilt per key).
#define MSBD_DL_SEARCH_PAUSE_MS 120
#define MSBD_DL_ROW_POOL_MAX 100   // (rows kept for re-use while the panel is open: the shown ones and up to this many in all)
// A pending search runs only when no key came after it (serial: the count of edits when it was asked for; now: the count now).
static inline int MSBDDLSearchPauseFires(unsigned long serial, unsigned long now) { return serial == now; }
