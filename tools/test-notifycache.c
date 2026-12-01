// test-notifycache.c: common/NotifyCache.h against this Mac's own notifyd (1.8.9.3). A word is read when its writer's note
// comes, never when it is used: a kept read sends no Mach message (task_info TASK_EVENTS_INFO), notify_get_state sends one; the word follows
// every set + post (its own name, or a separate note as the Mac pointer's "changed"); a change made between opening and watching is not lost;
// a word whose note is not watched still reads notifyd each time (the old way). NOTIFYCACHE_H: another copy of the header (made-to-fail).
#ifndef NOTIFYCACHE_H
#define NOTIFYCACHE_H "../common/NotifyCache.h"
#endif
#include NOTIFYCACHE_H
#include <mach/mach.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int fails;
static void Check(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static uint64_t Sent(void) {
    task_events_info_data_t e; mach_msg_type_number_t n = TASK_EVENTS_INFO_COUNT;
    return task_info(mach_task_self(), TASK_EVENTS_INFO, (task_info_t)&e, &n) == KERN_SUCCESS ? (uint64_t)e.messages_sent : 0;
}
// messages sent by n calls of read (task_info's own message taken off)
static double MessagesPer(int n, uint64_t (^read)(void)) {
    uint64_t c0 = Sent(), c1 = Sent();
    for (int i = 0; i < n; i++) (void)read();
    uint64_t m = Sent();
    double per = ((double)(m - c1) - (double)(c1 - c0)) / n;
    return per < 0 ? 0 : per;
}
static void SetAndPost(int writer, const char *name, uint64_t v, const char *note) { notify_set_state(writer, v); notify_post(note ? note : name); }
// the handlers run on q; wait until the word shows want (or 2 s)
static int WaitFor(MSBDNotifyWord *w, uint64_t want) {
    for (int i = 0; i < 400; i++) { if (MSBDNotifyWordValue(w) == want) return 1; usleep(5000); }
    return 0;
}

int main(void) {
    char a[96], b[96], note[96], c[96];
    snprintf(a, sizeof a, "com.besiktasliseba.test.notifycache.a.%d", getpid());
    snprintf(b, sizeof b, "com.besiktasliseba.test.notifycache.b.%d", getpid());
    snprintf(note, sizeof note, "com.besiktasliseba.test.notifycache.changed.%d", getpid());
    snprintf(c, sizeof c, "com.besiktasliseba.test.notifycache.c.%d", getpid());
    dispatch_queue_t q = dispatch_queue_create("notifycache.test", DISPATCH_QUEUE_SERIAL);
    int wa = 0, wb = 0, wc = 0;   // (the writer's tokens: SpringBoard's on the iPad)
    notify_register_check(a, &wa); notify_register_check(b, &wb); notify_register_check(c, &wc);

    // 1. a word watched on its own name
    notify_set_state(wa, 5);
    __block int calls = 0; __block uint64_t seen = 0;
    static MSBDNotifyWord A;   // (static: the blocks below use the word itself, not a copy)
    Check(MSBDNotifyWordWatch(&A, a, NULL, q, ^(uint64_t v) { calls++; seen = v; }) == 1 && A.token && A.watched, "a word: opened and its note watched");
    Check(MSBDNotifyWordValue(&A) == 5, "a word: read once the note is watched (5)");
    double kept = MessagesPer(2000, ^uint64_t { return MSBDNotifyWordLive(&A); });
    double live = MessagesPer(200, ^uint64_t { uint64_t v = 0; notify_get_state(A.token, &v); return v; });
    printf("      measured: kept read %.3f messages, notify_get_state %.3f messages a call\n", kept, live);
    Check(kept == 0.0, "a kept read sends no message to notifyd");
    Check(live >= 0.99, "notify_get_state sends one (the cost the word saves)");
    SetAndPost(wa, a, 9, NULL);
    Check(WaitFor(&A, 9), "the writer sets and posts: the word follows (9)");
    usleep(20000);
    Check(calls >= 1 && seen == 9, "the handler is told, with the value read");
    notify_set_state(wa, 11);   // (set, not posted: the word keeps what it read, by design)
    usleep(50000);
    Check(MSBDNotifyWordValue(&A) == 9, "a set without a post is not seen (only a posting writer may use a word)");
    notify_post(a);
    Check(WaitFor(&A, 11), "...and is at the post (11)");

    // 2. words read at a separate note (the Mac pointer: three states, one "changed" note)
    notify_set_state(wb, 1); notify_set_state(wc, 4);
    static MSBDNotifyWord B, C;
    Check(MSBDNotifyWordOpen(&B, b) && MSBDNotifyWordOpen(&C, c), "two words opened");
    int nt = 0;
    int ok = notify_register_dispatch(note, &nt, q, ^(int t) { (void)t; MSBDNotifyWordRead(&B); MSBDNotifyWordRead(&C); }) == NOTIFY_STATUS_OK;
    B.watched = C.watched = ok;
    MSBDNotifyWordRead(&B); MSBDNotifyWordRead(&C);
    Check(ok && MSBDNotifyWordLive(&B) == 1 && MSBDNotifyWordLive(&C) == 4, "read once the note is watched (1, 4)");
    notify_set_state(wb, 0); notify_set_state(wc, 2); notify_post(note);
    Check(WaitFor(&B, 0) && WaitFor(&C, 2), "both set, the note posted: both follow (0, 2)");
    Check(MessagesPer(2000, ^uint64_t { return MSBDNotifyWordLive(&B) + MSBDNotifyWordLive(&C); }) == 0.0, "their kept reads send no message");

    // 3. a change between opening and watching is not lost
    char d[96]; snprintf(d, sizeof d, "com.besiktasliseba.test.notifycache.d.%d", getpid());
    int wd = 0; notify_register_check(d, &wd); notify_set_state(wd, 1);
    static MSBDNotifyWord D;
    MSBDNotifyWordOpen(&D, d);
    SetAndPost(wd, d, 2, NULL);   // (before the watch: its post goes to no one)
    MSBDNotifyWordWatch(&D, d, NULL, q, NULL);
    Check(MSBDNotifyWordValue(&D) == 2, "a change made before the watch began is read (2)");

    // 4. not watched: read from notifyd each time, as before
    static MSBDNotifyWord E;
    MSBDNotifyWordOpen(&E, a);
    Check(!E.watched && MSBDNotifyWordLive(&E) == 11, "a word whose note is not watched reads notifyd (11)");
    Check(MessagesPer(200, ^uint64_t { return MSBDNotifyWordLive(&E); }) >= 0.99, "...one message a read, the old way");
    notify_set_state(wa, 12);
    Check(MSBDNotifyWordLive(&E) == 12, "...and so sees a set without a post (12)");

    // 5. registrations with notifyd: a word watched on its own name costs what one notify_register_dispatch costs (it is read through that
    //    token), a word read at a separate note one check token more (the token numbers each registration takes, counted between two markers)
    char m1[96], m2[96], m3[96], g[96], h[96], gn[96];
    snprintf(m1, sizeof m1, "com.besiktasliseba.test.notifycache.m1.%d", getpid()); snprintf(m2, sizeof m2, "com.besiktasliseba.test.notifycache.m2.%d", getpid());
    snprintf(m3, sizeof m3, "com.besiktasliseba.test.notifycache.m3.%d", getpid()); snprintf(g, sizeof g, "com.besiktasliseba.test.notifycache.g.%d", getpid());
    snprintf(h, sizeof h, "com.besiktasliseba.test.notifycache.h.%d", getpid()); snprintf(gn, sizeof gn, "com.besiktasliseba.test.notifycache.gn.%d", getpid());
    int k0 = 0, k1 = 0, k2 = 0, k3 = 0, plain = 0;
    notify_register_check(m1, &k0);
    notify_register_dispatch(gn, &plain, q, ^(int t) { (void)t; });
    notify_register_check(m2, &k1);
    static MSBDNotifyWord G, H;
    MSBDNotifyWordWatch(&G, g, NULL, q, NULL);
    notify_register_check(m3, &k2);
    char gn2[96]; snprintf(gn2, sizeof gn2, "com.besiktasliseba.test.notifycache.gn2.%d", getpid());   // (a note not watched here yet)
    MSBDNotifyWordWatch(&H, h, gn2, q, NULL);
    int k4 = 0; notify_register_check(m1, &k4); k3 = k4;
    int dispatchCost = k1 - k0 - 1, ownCost = k2 - k1 - 1, noteCost = k3 - k2 - 1;
    printf("      token numbers taken: a dispatch registration %d, a word on its own name %d, a word at another note %d\n", dispatchCost, ownCost, noteCost);
    Check(ownCost == dispatchCost && G.watched && G.token, "a word watched on its own name: one registration (read through it)");
    Check(noteCost == dispatchCost + 1 && H.watched && H.token, "a word at another note: its check token and the watch");
    notify_set_state(G.token, 21); notify_post(g);
    Check(WaitFor(&G, 21) && MessagesPer(500, ^uint64_t { return MSBDNotifyWordLive(&G); }) == 0.0, "...and it still follows its posts, with no message per read (21)");

    // 6. a word never opened (no token): 0, no message, no crash
    static MSBDNotifyWord F;
    Check(MSBDNotifyWordLive(&F) == 0 && MSBDNotifyWordRead(&F) == 0 && MSBDNotifyWordValue(NULL) == 0 && !MSBDNotifyWordOpen(NULL, a), "a word without a token is 0");

    printf("test-notifycache: %s (%d failed)\n", fails ? "FAILED" : "all pass", fails);
    return fails ? 1 : 0;
}
