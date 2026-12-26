// test-finderprogress.c -- see test-finderprogress.sh.
#include "ProgressRule.h"
#include <string.h>
static int fails; static void ok(int g, const char *w, const char *s) { printf("%s  %s%s%s\n", g ? "PASS" : "FAIL", w, s ? ": " : "", s ? s : ""); if (!g) fails = 1; }
int main(void) {
    char t[64]; struct { double left; const char *say; } k[] = { { -1, "Estimating time remaining…" }, { 0.2, "About 5 seconds" }, { 6, "About 10 seconds" }, { 41, "About 45 seconds" }, { 58, "About a minute" }, { 100, "About 2 minutes" }, { 1800, "About 30 minutes" }, { 3500, "About an hour" }, { 7300, "About 2 hours" }, { 1e6, "More than a day" } };
    for (size_t i = 0; i < sizeof k / sizeof k[0]; i++) { MSBDEtaText(k[i].left, t, sizeof t); ok(!strcmp(t, k[i].say), "words", t); }
    MSBDEta e = { 0 }; double now = 100; unsigned long long d = 0, total = 1000000000;
    MSBDEtaFeed(&e, now, 0); ok(MSBDEtaLeft(&e, now, 0, total) < 0, "nothing is said at the start", NULL);
    for (int i = 0; i < 50; i++) { now += 0.2; d += 2000000; MSBDEtaFeed(&e, now, d); if (i == 5) ok(MSBDEtaLeft(&e, now, d, total) < 0, "  ... nor in the first two seconds", NULL); }
    double l = MSBDEtaLeft(&e, now, d, total); snprintf(t, sizeof t, "%.0f s", l); ok(fabs(l - 90) < 5, "10 MB a second, 900 MB to go", t);
    for (int i = 0; i < 5; i++) { now += 0.2; MSBDEtaFeed(&e, now, d); } l = MSBDEtaLeft(&e, now, d, total); snprintf(t, sizeof t, "%.0f s", l); ok(l > 0 && l < 180, "a pause of a second does not say hours", t);
    for (int i = 0; i < 200; i++) { now += 0.2; d += 400000; MSBDEtaFeed(&e, now, d); } l = MSBDEtaLeft(&e, now, d, total); snprintf(t, sizeof t, "%.0f s", l); ok(fabs(l - 410) < 25, "slower from now on: it follows", t);
    ok(MSBDEtaLeft(&e, now, d, 0) < 0 && MSBDEtaLeft(&e, now, d + total, total) < 0, "no total, or past it: nothing is said", NULL);
    MSBDEta z = { 0 }; MSBDEtaFeed(&z, 0, 5); MSBDEtaFeed(&z, 1, 3); ok(z.rate >= 0, "a number that goes back makes no negative speed", NULL);
    return fails;
}
