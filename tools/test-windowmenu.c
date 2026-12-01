// test-windowmenu.c -- pure C11 unit and adversarial tests for common/WindowMenuRule.h (1.8.9.3: the Window menu shows only the rows that
// act when its bar has no app or window in front). Compiles cleanly under -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic and under
// -fsanitize=address,undefined. The real menu builder (StatusBar.x DMOpenWindowMenu) is run by tools/test-windowmenu-sim.m.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "WindowMenuRule.h"

static int gPass = 0, gFail = 0;

static void check(int ok, const char *what) {
    if (ok) {
        gPass++;
    } else {
        gFail++;
        fprintf(stderr, "FAIL: %s\n", what);
    }
}

enum { S = kMSBDWinMenuSeparator, A = kMSBDWinMenuRowActs, G = kMSBDWinMenuRowGreyed };

// The kinds kept, as a string ('-' separator, 'a' a row that acts, 'g' a greyed row), for exact comparisons.
static void kept(const int *kinds, int n, int onlyActing, char *out, int *shown) {
    int keep[128];
    int k = 0;
    for (int i = 0; i < 128; i++) keep[i] = 7;   // (every entry is written: none left at 7)
    *shown = MSBDWinMenuKeep(kinds, n, onlyActing, keep);
    for (int i = 0; i < n; i++) {
        if (keep[i] != 0 && keep[i] != 1) { out[k++] = '?'; continue; }
        if (keep[i]) out[k++] = kinds[i] == S ? '-' : (kinds[i] == A ? 'a' : 'g');
    }
    out[k] = 0;
}

static void test_state(void) {
    check(MSBDWinMenuOnlyActing(0, 0) == 1, "no app named by the bar, none of our windows active: only the rows that act");
    check(MSBDWinMenuOnlyActing(1, 0) == 0, "an app (a window or a full-screen app) named by the bar: every row, as before");
    check(MSBDWinMenuOnlyActing(0, 1) == 0, "one of our own windows (Finder, TextEdit) active: every row, as before");
    check(MSBDWinMenuOnlyActing(1, 1) == 0, "an app named and our window active: every row");
    check(MSBDWinMenuOnlyActing(5, 0) == 0 && MSBDWinMenuOnlyActing(0, -1) == 0, "any non-zero flag counts as set");
}

// The menus DMOpenWindowMenu builds today, per engine, as kinds (StatusBar.x order): the engines' top rows, then the layout sections each
// after a separator, then the swaps after a separator, then the window list after a separator.
static int build(int engine, int namesApp, int visible, int strip, int swap, int list, int *k) {
    // engine: 1 Aerial / MilkyWay4 / Zetsu (DMActiveEngine), 2 Stage Manager (DMSMEngine); namesApp: the bar names an app (layouts enabled)
    int n = 0;
    k[n++] = A;                        // Open Apps as Windows
    k[n++] = A;                        // Fit to Window
    k[n++] = visible ? A : G;          // Minimize All Windows
    if (engine == 2 && namesApp) k[n++] = A;   // Move to Other Display (a second display, the active app)
    if (namesApp && visible) k[n++] = A;       // Bring All to Front
    if (engine == 1 && namesApp && strip) k[n++] = A;   // Move to Strip
    if (engine == 1 && strip) k[n++] = A;      // Show Recent Windows
    for (int s = 0; s < 4; s++) {              // Fill Screen, Center | the halves | the quarters | Small, Large
        int rows = s == 0 ? 2 : (s == 3 ? 2 : 4);
        k[n++] = S;
        for (int r = 0; r < rows; r++) k[n++] = namesApp ? A : G;
    }
    k[n++] = S;                                // the swaps
    k[n++] = swap ? A : G; k[n++] = swap ? A : G; k[n++] = G;
    if (list && namesApp) { k[n++] = S; for (int i = 0; i < list; i++) k[n++] = A; }
    return n;
}

static void test_engine_menus(void) {
    int k[128], n, shown;
    char out[160];
    for (int engine = 1; engine <= 2; engine++) {
        const char *e = engine == 1 ? "Aerial / MilkyWay4 / Zetsu" : "Stage Manager";
        char what[256];
        // no windows: the two switches only (Open Apps as Windows, Fit to Window)
        n = build(engine, 0, 0, 0, 0, 0, k);
        kept(k, n, MSBDWinMenuOnlyActing(0, 0), out, &shown);
        snprintf(what, sizeof what, "%s, no window: Open Apps as Windows and Fit to Window only (got %s)", e, out);
        check(strcmp(out, "aa") == 0 && shown == 2, what);
        // no window in front, a window on another display (Minimize All Windows acts): the three rows, no separator
        n = build(engine, 0, 1, 0, 0, 0, k);
        kept(k, n, 1, out, &shown);
        snprintf(what, sizeof what, "%s, no window in front, windows elsewhere: Minimize All Windows kept (got %s)", e, out);
        check(strcmp(out, "aaa") == 0 && shown == 3, what);
        // ... and a swap that acts there: one separator between the two groups
        n = build(engine, 0, 1, 0, 1, 0, k);
        kept(k, n, 1, out, &shown);
        snprintf(what, sizeof what, "%s, no window in front, a swap that acts: one separator before the swaps (got %s)", e, out);
        check(strcmp(out, "aaa-aa") == 0 && shown == 5, what);
        // one window: every row as before (separators, greyed swaps)
        n = build(engine, 1, 1, 0, 0, 1, k);
        kept(k, n, MSBDWinMenuOnlyActing(1, 0), out, &shown);
        snprintf(what, sizeof what, "%s, one window: the whole menu as before (%d entries)", e, n);
        check((int)strlen(out) == n && strchr(out, 'g') != NULL && shown == n - 6, what);
    }
    // the strip (Aerial / MilkyWay4 / Zetsu): Show Recent Windows acts with no window
    n = build(1, 0, 0, 1, 0, 0, k);
    kept(k, n, 1, out, &shown);
    check(strcmp(out, "aaa") == 0 && shown == 3, "no window, the Recent Windows Strip stepped aside: Show Recent Windows kept");
    // a full-screen-only app in front: its layouts greyed, kept as before (the bar names it)
    n = build(1, 0, 1, 0, 0, 0, k);
    kept(k, n, MSBDWinMenuOnlyActing(1, 0), out, &shown);
    check((int)strlen(out) == n, "a full-screen-only app in front: every row kept, greyed layouts included");
    // parity: the same state gives the same rows on every engine
    {
        char o1[160], o2[160]; int s1, s2, k1[128], k2[128];
        int n1 = build(1, 0, 0, 0, 0, 0, k1), n2 = build(2, 0, 0, 0, 0, 0, k2);
        kept(k1, n1, 1, o1, &s1); kept(k2, n2, 1, o2, &s2);
        check(strcmp(o1, o2) == 0 && s1 == s2, "parity: no window, the same rows on Stage Manager as on the other engines");
    }
}

static void test_separators_and_edges(void) {
    int shown;
    char out[160];
    { int k[] = { S, A, S, S, A, S }; kept(k, 6, 1, out, &shown); check(strcmp(out, "a-a") == 0 && shown == 2, "leading, doubled and trailing separators dropped"); }
    { int k[] = { A, S, G, G, S, A }; kept(k, 6, 1, out, &shown); check(strcmp(out, "a-a") == 0, "a group with only greyed rows leaves one separator, not two"); }
    { int k[] = { A, G, A }; kept(k, 3, 1, out, &shown); check(strcmp(out, "aa") == 0 && shown == 2, "a greyed row inside a group goes, the group stays whole"); }
    { int k[] = { G, S, G, G }; kept(k, 4, 1, out, &shown); check(strcmp(out, "g-gg") == 0 && shown == 3, "no row that acts: the whole menu as before, never an empty one"); }
    { int k[] = { S, S }; kept(k, 2, 1, out, &shown); check(strcmp(out, "--") == 0 && shown == 0, "separators only (no row): kept as given, 0 rows"); }
    { int k[] = { G, S, A }; kept(k, 3, 0, out, &shown); check(strcmp(out, "g-a") == 0 && shown == 2, "not only-acting: every entry"); }
    { int k[] = { A, 9, -3, A }; kept(k, 4, 1, out, &shown); check(strcmp(out, "aa") == 0 && shown == 2, "an unknown kind counts as a row that does not act"); }
    { int k[] = { A }; int keep[1] = { 7 }; check(MSBDWinMenuKeep(NULL, 1, 1, keep) == 0 && keep[0] == 7, "no list: 0, nothing written"); check(MSBDWinMenuKeep(k, 1, 1, NULL) == 0, "no output: 0"); }
    { int k[] = { A }; int keep[1] = { 7 }; check(MSBDWinMenuKeep(k, 0, 1, keep) == 0 && keep[0] == 7 && MSBDWinMenuKeep(k, -4, 1, keep) == 0 && keep[0] == 7, "no entries or a negative count: 0, nothing written"); }
}

// Random menus: the properties hold for every one.
static void test_properties(void) {
    unsigned long long seed = 0x60F60ULL;
    int bad = 0, checked = 0;
    for (int round = 0; round < 20000; round++) {
        int k[64], keep[64], keep2[64], kk[64];
        seed = seed * 6364136223846793005ULL + 1442695040888963407ULL;
        int n = (int)((seed >> 33) % 40);
        int acts = 0, rows = 0;
        for (int i = 0; i < n; i++) {
            seed = seed * 6364136223846793005ULL + 1442695040888963407ULL;
            int r = (int)((seed >> 33) % 7);
            k[i] = r < 2 ? S : (r < 4 ? A : G);
            if (k[i] == A) acts++;
            if (k[i] != S) rows++;
        }
        for (int only = 0; only <= 1; only++) {
            checked++;
            int shown = MSBDWinMenuKeep(k, n, only, keep);
            if (!only || acts == 0) {
                for (int i = 0; i < n; i++) if (keep[i] != 1) { bad++; break; }
                if (shown != rows) bad++;
                continue;
            }
            int m = 0, sh = 0;
            for (int i = 0; i < n; i++) {
                if (keep[i] != 0 && keep[i] != 1) { bad++; break; }
                if (k[i] == A && !keep[i]) { bad++; break; }   // every row that acts is shown
                if (k[i] == G && keep[i]) { bad++; break; }    // no greyed row is
                if (keep[i]) { kk[m++] = k[i]; if (k[i] != S) sh++; }
            }
            if (sh != shown || shown != acts) bad++;
            if (m && (kk[0] == S || kk[m - 1] == S)) bad++;     // never first or last
            for (int i = 1; i < m; i++) if (kk[i] == S && kk[i - 1] == S) { bad++; break; }   // never two in a row
            // a separator kept exactly where the given menu had one between two rows that act
            int groups = 0, sepSeen = 0, any = 0, seps = 0;
            for (int i = 0; i < n; i++) {
                if (k[i] == S) { if (any) sepSeen = 1; continue; }
                if (k[i] != A) continue;
                if (!any || sepSeen) groups++;
                any = 1; sepSeen = 0;
            }
            for (int i = 0; i < m; i++) if (kk[i] == S) seps++;
            if (seps != groups - 1) bad++;
            // shown once more, the kept menu stays as it is
            if (MSBDWinMenuKeep(kk, m, 1, keep2) != shown) bad++;
            for (int i = 0; i < m; i++) if (keep2[i] != 1) { bad++; break; }
        }
    }
    char what[160];
    snprintf(what, sizeof what, "20000 random menus x 2 states (%d cases): rows that act kept in order, greyed ones gone, separators only between groups, stable", checked);
    check(bad == 0, what);
}

int main(void) {
    test_state();
    test_engine_menus();
    test_separators_and_edges();
    test_properties();
    if (gFail == 0) {
        printf("PASS  test-windowmenu.c (%d checks)\n", gPass);
        return 0;
    }
    fprintf(stderr, "FAIL  test-windowmenu.c (%d failed, %d passed)\n", gFail, gPass);
    return 1;
}
