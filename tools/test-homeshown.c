// test-homeshown.c: Home Minimizes Windows and Adapt to Trackpad & Mouse as Settings shows them (1.8.9.6 H68; plans/designs/H68-home-minimizes-adapted-state.md):
// 1. DMHomeAwayRowFor and DMHomeAdaptRowFor across every case of stored on / off x Adapt on / off x pointer yes / no x running yes / no.
// 2. Live pointer sequence (connect / disconnect).
// 3. Breadth-first reachability walk over all 9 stored states ({absent, off, on} x {absent, off, on}) x 2 fixed pointer states (0, 1) with running = 1:
//    tapping only enabled switches (each tap writes !shown of that row, as PSSwitchCell does) must reach every one of the 4 value pairs (HM 0/1 x Adapt 0/1)
//    from every starting state (proving no switch trap can ever occur).
// 4. With -DTEST_HELD_MODE=1 -DMSBD_HOME_SHOWN_SHIPPED=0: verifies the hold switch restores 1.8.9.5's exact row rules.
#include <stdio.h>
#ifndef HOMEAWAY_PATH
#define HOMEAWAY_PATH "../statusbar/HomeAway.h"
#endif
#include HOMEAWAY_PATH

#ifdef TEST_HELD_MODE
int main(void) {
    int fails = 0, cases = 0;
    for (int running = 0; running <= 1; running++)
    for (int stored = 0; stored <= 1; stored++)
    for (int adapt = 0; adapt <= 1; adapt++)
    for (int pointer = 0; pointer <= 1; pointer++) {
        DMHomeAwayRow r = DMHomeAwayRowFor(stored, adapt, pointer, running);
        DMHomeAdaptRow a = DMHomeAdaptRowFor(stored, adapt, pointer, running);
        int ok = (r.adapted == 0 && r.shown == stored && r.enabled == running && a.shown == adapt && a.enabled == (running && stored));
        cases++;
        if (!ok) {
            printf("FAIL  held mode running=%d stored=%d adapt=%d ptr=%d -> hm(%d,%d,%d) adapt(%d,%d)\n",
                   running, stored, adapt, pointer, r.shown, r.enabled, r.adapted, a.shown, a.enabled);
            fails++;
        }
    }
    printf("%s  held mode (MSBD_HOME_SHOWN_SHIPPED=0): %d/%d match 1.8.9.5\n", fails ? "FAIL" : "PASS", cases - fails, cases);
    return fails ? 1 : 0;
}
#else

// Stored key encoding for the reachability walk: 0 = stored false, 1 = stored true, 2 = absent (never set -> reads as 1, on).
static int effVal(int storedKey) { return storedKey != 0 ? 1 : 0; }

static int bfsReachAllFour(int startSHM, int startSAd, int pointer) {
    int vis[3][3] = {{0}};
    int qHM[9], qAd[9], head = 0, tail = 0;
    vis[startSHM][startSAd] = 1;
    qHM[tail] = startSHM; qAd[tail] = startSAd; tail++;
    while (head < tail) {
        int sHM = qHM[head], sAd = qAd[head]; head++;
        int hm = effVal(sHM), ad = effVal(sAd);
        DMHomeAwayRow rHM = DMHomeAwayRowFor(hm, ad, pointer, 1);
        DMHomeAdaptRow rAd = DMHomeAdaptRowFor(hm, ad, pointer, 1);
        if (rHM.enabled) {
            int nextSHM = !rHM.shown ? 1 : 0;   // PSSwitchCell writes !shown (explicit 0 or 1)
            if (!vis[nextSHM][sAd]) {
                vis[nextSHM][sAd] = 1;
                qHM[tail] = nextSHM; qAd[tail] = sAd; tail++;
            }
        }
        if (rAd.enabled) {
            int nextSAd = !rAd.shown ? 1 : 0;
            if (!vis[sHM][nextSAd]) {
                vis[sHM][nextSAd] = 1;
                qHM[tail] = sHM; qAd[tail] = nextSAd; tail++;
            }
        }
    }
    int pairs[2][2] = {{0}};
    for (int s1 = 0; s1 < 3; s1++)
    for (int s2 = 0; s2 < 3; s2++) {
        if (vis[s1][s2]) pairs[effVal(s1)][effVal(s2)] = 1;
    }
    return pairs[0][0] && pairs[0][1] && pairs[1][0] && pairs[1][1];
}

int main(void) {
    int fails = 0, cases = 0;
    for (int running = 0; running <= 1; running++)
    for (int stored = 0; stored <= 1; stored++)
    for (int adapt = 0; adapt <= 1; adapt++)
    for (int pointer = 0; pointer <= 1; pointer++) {
        DMHomeAwayRow r = DMHomeAwayRowFor(stored, adapt, pointer, running);
        DMHomeAdaptRow a = DMHomeAdaptRowFor(stored, adapt, pointer, running);
        int adapted = running && stored && adapt && pointer;
        int shown = adapted ? 0 : stored;
        int enabled = running && !adapted;
        int ok = r.adapted == adapted && r.shown == shown && r.enabled == enabled && a.shown == adapt && a.enabled == running;
        if (running && r.shown != DMHomeAwayOn(stored, adapt, pointer)) ok = 0;
        if (running && !stored && !(r.shown == 0 && r.enabled == 1 && r.adapted == 0)) ok = 0;
        if (!running && !(r.shown == stored && r.enabled == 0 && r.adapted == 0 && a.enabled == 0)) ok = 0;
        cases++;
        printf("%s  running %d, stored %s, Adapt %s, pointer %s -> HM %s%s%s | Adapt %s%s\n", ok ? "PASS" : "FAIL", running, stored ? "on " : "off",
               adapt ? "on " : "off", pointer ? "yes" : "no ", r.shown ? "ON" : "OFF", r.enabled ? "" : ", greyed", r.adapted ? ", footer line" : "",
               a.shown ? "ON" : "OFF", a.enabled ? "" : ", greyed");
        if (!ok) fails++;
    }
    int seq[] = {0, 1, 0, 1, 1, 0}, want[] = {1, 0, 1, 0, 0, 1};
    for (int i = 0; i < 6; i++) {
        DMHomeAwayRow r = DMHomeAwayRowFor(1, 1, seq[i], 1);
        int ok = r.shown == want[i] && r.enabled == want[i];
        printf("%s  stored on, Adapt on, pointer step %d = %s -> shows %s\n", ok ? "PASS" : "FAIL", i, seq[i] ? "connected" : "gone", r.shown ? "ON" : "OFF (greyed)");
        if (!ok) fails++;
        cases++;
    }
    const char *sNames[3] = {"off", "on", "absent"};
    for (int pointer = 0; pointer <= 1; pointer++)
    for (int sHM = 0; sHM < 3; sHM++)
    for (int sAd = 0; sAd < 3; sAd++) {
        int ok = bfsReachAllFour(sHM, sAd, pointer);
        cases++;
        printf("%s  reachability (pointer %s, start HM=%s Adapt=%s): all 4 value pairs reachable via enabled taps\n",
               ok ? "PASS" : "FAIL", pointer ? "yes" : "no ", sNames[sHM], sNames[sAd]);
        if (!ok) fails++;
    }
    printf("test-homeshown.c: %d/%d pass\n", cases - fails, cases);
    return fails ? 1 : 0;
}
#endif
