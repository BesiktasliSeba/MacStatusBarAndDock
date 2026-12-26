// SelectRule.h -- where the arrow keys take the selection in a Finder window, as on a Mac: the list by one, the icons by one sideways and by a row up
// and down; Shift grows or shrinks the selection from where it began; Option with Up or Down goes to the first or the last item. Home, End and the
// Page keys only scroll. Plain C, Mac-tested (tools/test-findernames.sh).
#pragma once

enum { MSBD_GO_UP = 1, MSBD_GO_DOWN, MSBD_GO_LEFT, MSBD_GO_RIGHT, MSBD_GO_FIRST, MSBD_GO_LAST };

// The item the key goes to, from `lead` (-1: nothing selected yet) among `count`, `columns` to a row (icons 1). It stays inside: at an end it is `lead`.
static inline long MSBDSelectGo(int go, int icons, long columns, long lead, long count) {
    if (count <= 0) return -1;
    if (columns < 1 || !icons) columns = 1;
    if (go == MSBD_GO_FIRST) return 0;
    if (go == MSBD_GO_LAST) return count - 1;
    int back = go == MSBD_GO_UP || go == MSBD_GO_LEFT;
    if (lead < 0 || lead >= count) return back ? count - 1 : 0;   // (nothing selected: Down starts at the top, Up at the end)
    long by = go == MSBD_GO_UP ? -columns : go == MSBD_GO_DOWN ? columns : back ? -1 : 1, to = lead + by;
    if (to < 0) return by == -1 ? 0 : lead;
    if (to >= count) return icons && go == MSBD_GO_DOWN && lead / columns < (count - 1) / columns ? count - 1 : by == 1 ? count - 1 : lead;   // (down onto a short last row: its last item)
    return to;
}
// Shift: everything from the anchor to the new lead is selected, nothing else. first / last: the range, both ends in it.
static inline void MSBDSelectRange(long anchor, long lead, long *first, long *last) {
    if (anchor < 0) anchor = lead;
    *first = anchor < lead ? anchor : lead;
    *last = anchor < lead ? lead : anchor;
}
// How far a Page key or Home / End scrolls: the new offset, kept inside. A page leaves a little of the last one to read on from.
enum { MSBD_SCROLL_HOME = 1, MSBD_SCROLL_END, MSBD_SCROLL_PAGE_UP, MSBD_SCROLL_PAGE_DOWN };
static inline double MSBDScrollTo(int key, double at, double page, double top, double bottom, double keep) {
    double step = page - keep > 1 ? page - keep : page;
    double to = key == MSBD_SCROLL_HOME ? top : key == MSBD_SCROLL_END ? bottom : key == MSBD_SCROLL_PAGE_UP ? at - step : at + step;
    if (to > bottom) to = bottom;
    if (to < top) to = top;
    return to;
}
