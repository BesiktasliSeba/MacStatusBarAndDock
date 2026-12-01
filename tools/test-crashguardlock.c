// test-crashguardlock.c -- the crash guard's two files written by more than one thread and more than one image (common/CrashGuard.h): the verdict
// file (the loader's 8 s look and StatusBar's Aerial 5.0 check both judge fresh reports in SpringBoard, each image with its own copy of the guard's
// functions) and the record (rewritten whole by the guard, a cause line added by the 8 s look, "ran" / "shown" / "load" lines added by the notice
// and the loader). Built by tools/test-crashguardlock.sh: this file three times -- two "images" (GUARD_IMAGE=imgA / imgB: each its own copy of
// CrashGuard.h, as two dylibs have) and the test (no GUARD_IMAGE). Checks:
//  1. verdicts: 4 threads (2 per image) keep 5 verdicts each at once, 40 rounds: every one of the 20 is in the file after each round;
//  2. the record: a rewrite (a new crash's record, its cause) and the 8 s look's added cause line at once, 200 rounds: a cause line is only ever
//     added to the record whose cause it continues (the old read-then-append put one crash's line under another's);
//  3. the helper library is opened once per image (it was dlopen'ed again for every function looked up: one more reference each time).
// GUARD_OLD: the guard's API before the lock (no record helpers): parts 1 and 3 only, and part 2 with the old sequence (made to fail).
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <unistd.h>
#include <dlfcn.h>

#define CAT2(a, b) a##_##b
#define CAT(a, b) CAT2(a, b)

#ifdef GUARD_IMAGE
// A line added to the record takes its time here (a slow flash write): the time between the look's read of the record and its added line is
// wide, so a rewrite falls between the two whenever they are not one locked step (each image's fopen of the guard goes through this).
static FILE *SlowAppendFopen(const char *path, const char *mode) {
    if (mode[0] == 'a' && !strcmp(path, MSBD_GUARD_RECORD)) usleep(300);
    return fopen(path, mode);
}
#define fopen SlowAppendFopen
// And a file opened to be locked takes its time before the lock is asked for: a rename over it falls in between, so the lock must be taken on the
// file the path names after the lock (a lock on the replaced file is no lock at all).
#include <fcntl.h>
#include <stdarg.h>
static int SlowLockOpen(const char *path, int flags, ...) {
    va_list ap; va_start(ap, flags); int mode = (flags & O_CREAT) ? va_arg(ap, int) : 0; va_end(ap);
    int fd = open(path, flags, mode);
    if (!strcmp(path, MSBD_GUARD_VERDICTS) || !strcmp(path, MSBD_GUARD_RECORD)) usleep(300);
    return fd;
}
#define open(...) SlowLockOpen(__VA_ARGS__)
#include MSBD_TEST_GUARD_H
void CAT(GUARD_IMAGE, keep)(const char *name, int v) { MSBDGuardKeepVerdict(name, v, "blamed_word", "cause text\twhere (image)\t0 "); }
void *CAT(GUARD_IMAGE, helper)(const char *symbol) { return MSBDGuardHelper(symbol); }
// a new crash's record: its cause line is "cause <cause>"
void CAT(GUARD_IMAGE, record)(const char *cause) {
    memset(&gMSBDLastCrash, 0, sizeof gMSBDLastCrash);
    gMSBDLastCrash.t = 1; gMSBDLastCrash.verdict = 2;
    strlcpy(gMSBDLastCrash.path, "/x/SpringBoard-test.ips", sizeof gMSBDLastCrash.path);
    strlcpy(gMSBDLastCrash.blamed, "x", sizeof gMSBDLastCrash.blamed);
    snprintf(gMSBDLastCrash.cause, sizeof gMSBDLastCrash.cause, "%s\twhere\t0 ", cause);
    MSBDGuardWriteRecord(1, 1, NULL);
}
#ifndef GUARD_OLD
// the 8 s look's added line (MSBDGuardClassLook): "cause <now>" only under a record whose last cause is <first>
int CAT(GUARD_IMAGE, addcause)(const char *first, const char *now) { return MSBDGuardRecordAddCause(first, now); }
int CAT(GUARD_IMAGE, append)(const char *line) { return MSBDGuardRecordAppend(line); }
#endif
// the same as 1.8.9.2 did it: the record read, then the line appended -- each on its own (part 2's made-to-fail)
int CAT(GUARD_IMAGE, addcause_old)(const char *first, const char *now) {
    FILE *f = fopen(MSBD_GUARD_RECORD, "r");
    char rl[MSBD_GUARD_CAUSE_MAX + 16], last[MSBD_GUARD_CAUSE_MAX + 16] = ""; int start = 1, has = 0;
    while (f && fgets(rl, sizeof(rl), f)) {
        int whole = start;
        start = strchr(rl, '\n') != NULL;
        if (whole && start && strncmp(rl, "cause ", 6) == 0) { strlcpy(last, rl + 6, sizeof(last)); last[strcspn(last, "\r\n")] = 0; has = 1; }
    }
    if (f) fclose(f);
    if (has && strcmp(last, first) == 0 && (f = fopen(MSBD_GUARD_RECORD, "a"))) { fprintf(f, "cause %s\n", now); fclose(f); return 1; }
    return 0;
}
#else

void imgA_keep(const char *, int); void imgB_keep(const char *, int);
void *imgA_helper(const char *); void *imgB_helper(const char *);
void imgA_record(const char *); int imgB_addcause_old(const char *, const char *);
#ifndef GUARD_OLD
int imgB_addcause(const char *, const char *); int imgA_append(const char *);
#endif
static int fails, passes;
static int RecordHas(const char *s) {
    char buf[8192] = ""; FILE *f = fopen(MSBD_GUARD_RECORD, "r"); size_t n = f ? fread(buf, 1, sizeof buf - 1, f) : 0; if (f) fclose(f); buf[n] = 0;
    return strstr(buf, s) != NULL;
}
static void Expect(const char *what, int ok) { if (ok) passes++; else fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

// (macOS has no pthread barrier: a small one, so the threads of a round start together)
typedef struct { pthread_mutex_t m; pthread_cond_t c; int need, in, gen; } Barrier;
static Barrier gGo;
static void BarrierInit(Barrier *b, int n) { pthread_mutex_init(&b->m, NULL); pthread_cond_init(&b->c, NULL); b->need = n; b->in = 0; b->gen = 0; }
static void BarrierWait(Barrier *b) {
    pthread_mutex_lock(&b->m);
    int gen = b->gen;
    if (++b->in == b->need) { b->in = 0; b->gen++; pthread_cond_broadcast(&b->c); }
    else while (gen == b->gen) pthread_cond_wait(&b->c, &b->m);
    pthread_mutex_unlock(&b->m);
}
static void BarrierDestroy(Barrier *b) { pthread_mutex_destroy(&b->m); pthread_cond_destroy(&b->c); }
// ---- 1. the verdict file
typedef struct { int image, thread; } Who;
static void *Keeper(void *a) {
    Who *w = a; char name[64];
    BarrierWait(&gGo);
    for (int i = 0; i < 5; i++) {
        snprintf(name, sizeof name, "SpringBoard-img%d-t%d-%d.ips", w->image, w->thread, i);
        (w->image ? imgB_keep : imgA_keep)(name, 1);
    }
    return NULL;
}
static int VerdictLines(int *found) {   // how many of the 20 names are in the file
    FILE *f = fopen(MSBD_GUARD_VERDICTS, "r"); char line[2048]; int n = 0;
    memset(found, 0, 20 * sizeof(int));
    while (f && fgets(line, sizeof line, f)) {
        int im, t, i;
        if (sscanf(line, "SpringBoard-img%d-t%d-%d.ips", &im, &t, &i) == 3 && im >= 0 && im < 2 && t >= 0 && t < 2 && i >= 0 && i < 5) {
            int k = im * 10 + t * 5 + i;
            if (!found[k]) n++;
            found[k] = 1;
        }
    }
    if (f) fclose(f);
    return n;
}

// ---- 2. the record
static volatile int gRound;
static const char *LastCause(char *out, size_t n) {
    FILE *f = fopen(MSBD_GUARD_RECORD, "r"); char line[2048]; out[0] = 0;
    while (f && fgets(line, sizeof line, f)) if (!strncmp(line, "cause ", 6)) { strlcpy(out, line + 6, n); out[strcspn(out, "\n")] = 0; }
    if (f) fclose(f);
    return out;
}
typedef int (*AddFn)(const char *, const char *);
static AddFn gAdd;
static void *Writer(void *a) { char c[32]; BarrierWait(&gGo); usleep((useconds_t)(arc4random_uniform(1000))); snprintf(c, sizeof c, "crash-%d-new", gRound); imgA_record(c); return NULL; }
static void *Adder(void *a) {
    char first[64], now[96];
    snprintf(first, sizeof first, "crash-%d-old", gRound); snprintf(now, sizeof now, "%s (that class is in Other.dylib)", first);
    BarrierWait(&gGo);
    usleep((useconds_t)(arc4random_uniform(1000)));
    gAdd(first, now);
    return NULL;
}
// After a round: the record is the new crash's ("cause crash-N-new" first), and any cause line after it continues that crash, never the old one's.
static int RecordConsistent(int round) {
    FILE *f = fopen(MSBD_GUARD_RECORD, "r"); char line[2048], want[64]; int ok = 1, causes = 0;
    snprintf(want, sizeof want, "crash-%d-new", round);
    while (f && fgets(line, sizeof line, f)) {
        if (strncmp(line, "cause ", 6)) continue;
        causes++;
        if (strncmp(line + 6, want, strlen(want))) ok = 0;   // (a line of another crash in this record)
    }
    if (f) fclose(f);
    return ok && causes >= 1;
}
static int RecordRounds(AddFn add, int rounds) {   // how many rounds ended with a line of the old crash under the new one
    int bad = 0;
    gAdd = add;
    for (int r = 0; r < rounds; r++) {
        gRound = r;
        char c[32]; snprintf(c, sizeof c, "crash-%d-old", r);
        imgA_record(c);   // (the old crash's record, its cause the one the look asks about)
        pthread_t a, b;
        BarrierInit(&gGo, 2);
        pthread_create(&a, NULL, Writer, NULL); pthread_create(&b, NULL, Adder, NULL);
        pthread_join(a, NULL); pthread_join(b, NULL);
        BarrierDestroy(&gGo);
        if (!RecordConsistent(r)) bad++;
    }
    return bad;
}

int main(int argc, char **argv) {
    // ---- 1
    int lostRounds = 0, lostLines = 0, rounds = 40, found[20];
    for (int r = 0; r < rounds; r++) {
        unlink(MSBD_GUARD_VERDICTS);
        pthread_t th[4]; Who who[4];
        BarrierInit(&gGo, 4);
        for (int i = 0; i < 4; i++) { who[i] = (Who){ i / 2, i % 2 }; pthread_create(&th[i], NULL, Keeper, &who[i]); }
        for (int i = 0; i < 4; i++) pthread_join(th[i], NULL);
        BarrierDestroy(&gGo);
        int n = VerdictLines(found);
        if (n != 20) { lostRounds++; lostLines += 20 - n; }
    }
    printf("verdicts: %d of %d rounds lost lines (%d of %d lines lost)\n", lostRounds, rounds, lostLines, rounds * 20);
    Expect("verdicts: 4 threads in 2 images keep 20 at once: none lost (40 rounds)", lostLines == 0);
    // ---- 2
    int badOld = RecordRounds(imgB_addcause_old, 200);
    printf("record, read-then-append as before: %d of 200 rounds put the old crash's cause line under the new crash\n", badOld);
#ifndef GUARD_OLD
    int badNew = RecordRounds(imgB_addcause, 200);
    printf("record, MSBDGuardRecordAddCause: %d of 200 rounds\n", badNew);
    Expect("record: the 8 s look's cause line only ever continues its own crash (200 rounds with a rewrite at once)", badNew == 0);
    // (the helper's answer: added when the record tells that cause, not when it tells another or there is none)
    unlink(MSBD_GUARD_RECORD);
    Expect("record helper: nothing added without a record (and none made)", imgB_addcause("a", "b") == 0 && access(MSBD_GUARD_RECORD, F_OK) != 0);
    imgA_record("one");
    char last[256];
    Expect("record helper: added under the record whose last cause it continues", imgB_addcause("one", "one more") == 1 && !strcmp(LastCause(last, sizeof last), "one more"));
    Expect("record helper: not under another crash's", imgB_addcause("one", "again") == 0 && !strcmp(LastCause(last, sizeof last), "one more"));
    Expect("record append: a line added to the record there is", imgA_append("ran 1") == 1 && RecordHas("\nran 1\n"));
    unlink(MSBD_GUARD_RECORD);
    Expect("record append: no record, nothing added (none made)", imgA_append("ran 2") == 0 && access(MSBD_GUARD_RECORD, F_OK) != 0);
#endif
    // ---- 3 (the test helper library: GUARD_HELPER_LIB, built by the script)
    void *a = NULL;
    for (int i = 0; i < 1000; i++) { a = imgA_helper("MSBDTestHelperFn"); imgB_helper("MSBDTestHelperFn"); }
    int refs = 0;
    for (;;) {
        void *h = dlopen(MSBD_GUARD_BLAME_LIB, RTLD_NOW | RTLD_NOLOAD);
        if (!h) break;
        dlclose(h);   // (the NOLOAD open's own reference)
        dlclose(h);   // (one of the guard's)
        if (++refs > 5000) break;
    }
    printf("helper: found %d, %d reference(s) held after 2 x 1000 lookups in 2 images\n", a != NULL, refs);
    Expect("helper: the library opened once per image (2 references after 2000 lookups, not 2000)", a != NULL && refs == 2);
    printf("test-crashguardlock: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
#endif
