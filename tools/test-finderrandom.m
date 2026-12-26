// test-finderrandom.m -- nothing of the user's is ever lost: made-up trees, copied, moved, duplicated, put over others, into the Trash and back, undone
// and redone by Finder's own jobs (-dm_run:..., -dm_undo, -dm_redo of MSBDNativeWindowFinder.m) between disks of every kind, with a stop, a file that
// grows, one that comes and a disk that fills up at a random moment. After every step each file made is looked for by its words and its tags, with bare
// calls and in every place it may be. A run is one number: SEED=<n> does that one alone and tells what it did. test-finderrandom.sh.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#include <dirent.h>
#include <errno.h>
#include <execinfo.h>
#include <fcntl.h>
#include <signal.h>
#include <stdatomic.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/xattr.h>
#include <unistd.h>

@interface DMFinderWindow (Random)
- (void)dm_run:(NSString *)kind what:(NSString *)what paths:(NSArray<NSString *> *)paths into:(NSString *)dir undoable:(BOOL)undoable replace:(NSSet<NSString *> *)replace;
- (void)dm_undo;
- (void)dm_redo;
- (BOOL)dm_canUndo;
- (BOOL)dm_canRedo;
@end
DMFinderWindow *MSBDFinderOps(void); dispatch_queue_t MSBDTestFinderFileQueue(void);
int KOtherDisk(dev_t a, dev_t b); int KOtherDisk(dev_t a, dev_t b) { return a != b; }

static BOOL gTell; static unsigned long long gSeed, gState; static const char *gStep = "start"; static int gBad;
#define SAY(...) do { if (gTell) printf("      %s\n", [NSString stringWithFormat:__VA_ARGS__].UTF8String); } while (0)
static unsigned Rnd(unsigned n) { gState += 0x9e3779b97f4a7c15ULL; unsigned long long z = gState; z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL; z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL; return (unsigned)((z ^ (z >> 31)) % (n ?: 1)); }
static BOOL One(unsigned in) { return Rnd(in) == 0; }
static void Bad(NSString *w) { gBad++; printf("FAIL  seed %llu, %s: %s\n", gSeed, gStep, w.UTF8String); }

// ---- the places ------------------------------------------------------------------------------------------------------------------------------
static NSArray<NSString *> *gRoots, *gKinds; static NSString *gTrash;

// ---- what is there: every file's words and tags, by bare calls ----------------------------------------------------------------------------------
static unsigned long long Mix(unsigned long long h, const void *b, size_t n) { const uint8_t *p = b; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 0x100000001b3ULL; return h; }
static NSString *Tags(int fd) {   // (this test's own and a resource fork; the system adds some of its own)
    char *names = NULL; ssize_t n = flistxattr(fd, NULL, 0, 0); if (n <= 0) return @"";
    names = malloc((size_t)n); n = flistxattr(fd, names, (size_t)n, 0); NSMutableArray *a = [NSMutableArray array];
    for (ssize_t i = 0; i < n; i += (ssize_t)strlen(names + i) + 1) {
        const char *x = names + i; if (strncmp(x, "x.", 2) && strcmp(x, XATTR_RESOURCEFORK_NAME)) continue;
        ssize_t l = fgetxattr(fd, x, NULL, 0, 0, 0); void *v = malloc((size_t)MAX(l, (ssize_t)1)); l = fgetxattr(fd, x, v, (size_t)MAX(l, (ssize_t)0), 0, 0);
        [a addObject:[NSString stringWithFormat:@"%s=%zd:%016llx", x, l, Mix(0xcbf29ce484222325ULL, v, (size_t)MAX(l, (ssize_t)0))]]; free(v);
    }
    free(names); return [[a sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "];
}
static NSString *Words(int up, const char *leaf, struct stat *st) {   // ("F length:sum tags", "L target", "D"; nil: a drive's own tags file, or gone)
    if (fstatat(up, leaf, st, AT_SYMLINK_NOFOLLOW) != 0) return nil;
    if (S_ISDIR(st->st_mode)) return @"D";
    if (S_ISLNK(st->st_mode)) { char t[PATH_MAX]; ssize_t n = readlinkat(up, leaf, t, sizeof t - 1); if (n < 0) return @"L ?"; t[n] = 0; return [@"L " stringByAppendingString:@(t) ?: @"?"]; }
    int fd = openat(up, leaf, O_RDONLY | O_NOFOLLOW | O_CLOEXEC); BOOL shut = fd < 0 && errno == EACCES;
    if (shut) { fchmodat(up, leaf, 0600, 0); fd = openat(up, leaf, O_RDONLY | O_NOFOLLOW | O_CLOEXEC); }
    if (fd < 0) return [NSString stringWithFormat:@"F ? errno %d", errno];
    static uint8_t b[1 << 16]; unsigned long long h = 0xcbf29ce484222325ULL, all = 0; BOOL own = NO;
    for (ssize_t n; (n = read(fd, b, sizeof b)) > 0; all += (unsigned long long)n) { if (!all) own = n >= 4 && !memcmp(b, "\0\5\x16\7", 4); h = Mix(h, b, (size_t)n); }
    NSString *t = Tags(fd); close(fd); if (shut) fchmodat(up, leaf, st->st_mode & 07777, 0);
    if ((own || !all) && !strncmp(leaf, "._", 2)) return nil;   // (empty: a full drive could not write its tags; the test makes no empty file)
    return [NSString stringWithFormat:@"F %llu:%016llx %@", all, h, t];
}
static void Walk(int up, const char *leaf, NSString *path, NSMutableDictionary<NSString *, NSString *> *into) {
    struct stat st; NSString *w = Words(up, leaf, &st); if (!w) return;
    into[path] = w; if (![w isEqualToString:@"D"]) return;
    int fd = openat(up, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); DIR *d = fd >= 0 ? fdopendir(fd) : NULL; if (!d) { if (fd >= 0) close(fd); into[path] = @"D ?"; return; }
    NSMutableArray<NSData *> *names = [NSMutableArray array];
    for (struct dirent *e; (e = readdir(d)); ) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) [names addObject:[NSData dataWithBytes:e->d_name length:strlen(e->d_name) + 1]];
    for (NSData *n in names) @autoreleasepool { Walk(dirfd(d), n.bytes, [path stringByAppendingFormat:@"/%@", @((const char *)n.bytes) ?: @"?"], into); }
    closedir(d);
}
static NSMutableDictionary<NSString *, NSString *> *In(NSString *top) { NSMutableDictionary *m = [NSMutableDictionary dictionary]; Walk(AT_FDCWD, top.fileSystemRepresentation, top, m); return m; }
static void Wipe(int up, const char *leaf) {
    struct stat st; if (fstatat(up, leaf, &st, AT_SYMLINK_NOFOLLOW) != 0) return;
    if (!S_ISDIR(st.st_mode)) { unlinkat(up, leaf, 0); return; }
    fchmodat(up, leaf, 0700, 0); int fd = openat(up, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); if (fd < 0) return;
    for (int again = 0; again < 3; again++) {
        int f2 = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); DIR *d = f2 >= 0 ? fdopendir(f2) : NULL; if (!d) { if (f2 >= 0) close(f2); break; }
        NSMutableArray<NSData *> *names = [NSMutableArray array];
        for (struct dirent *e; (e = readdir(d)); ) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) [names addObject:[NSData dataWithBytes:e->d_name length:strlen(e->d_name) + 1]];
        closedir(d); if (!names.count) break;
        for (NSData *n in names) Wipe(fd, n.bytes);
    }
    close(fd); unlinkat(up, leaf, AT_REMOVEDIR);
}

// ---- a tree ------------------------------------------------------------------------------------------------------------------------------------
static unsigned gMade;
static NSString *Name(void) {
    NSString *base = @[@"a", @"note", @"Note", @"NOTE", @"r\u00e9sum\u00e9", @"re\u0301sume\u0301", @"\u0130stanbul \u015fi\u015fli", @"\u65e5\u672c\u8a9e", @"\U0001F9FF bead", @"two words", @"no-ext", @"x", @".hidden", @"a.b.c", @"sp ", @"a'b\"c", @"%d %s"][Rnd(17)];
    if (One(12)) base = [[@"" stringByPaddingToLength:20 + Rnd(200) withString:@"long name " startingAtIndex:0] stringByAppendingFormat:@"%u", Rnd(9)];
    NSString *n = One(3) ? base : [base stringByAppendingString:@[@".txt", @".TXT", @".bin", @".app", @".jpg"][Rnd(5)]];
    return One(6) ? [@"._" stringByAppendingString:n] : n;
}
static BOOL PutFile(int up, const char *leaf, size_t size) {   // (words that no other file has: its number, then a run of its own)
    int fd = openat(up, leaf, O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0644); if (fd < 0) return NO;
    uint8_t *b = malloc(size + 32); int n = snprintf((char *)b, 32, "words %llu-%u ", gSeed, ++gMade); unsigned long long x = gSeed * 1000003ULL + gMade;
    for (size_t i = 0; i < size; i++) { x = x * 6364136223846793005ULL + 1442695040888963407ULL; b[(size_t)n + i] = (uint8_t)(x >> 56); }
    BOOL ok = write(fd, b, size + (size_t)n) == (ssize_t)(size + (size_t)n);
    if (ok && One(3)) { char t[32]; int m = snprintf(t, sizeof t, "tag %u", gMade); fsetxattr(fd, "x.tag", t, (size_t)m, 0, 0); }
    if (ok && One(10)) { uint8_t big[3000]; memset(big, (int)gMade, sizeof big); fsetxattr(fd, "x.big", big, sizeof big, 0, 0); }
    if (ok && One(8)) fsetxattr(fd, XATTR_RESOURCEFORK_NAME, b, MIN(size + (size_t)n, (size_t)(1 + Rnd(90000))), 0, 0);
    if (ok && One(9)) fchmod(fd, One(3) ? 0000 : One(2) ? 0400 : 0755);
    struct timespec at[2] = { { 1700000000 + Rnd(9999), 0 }, { 1700000000 + Rnd(99999), 0 } }; if (One(2)) futimens(fd, at);
    free(b); close(fd); if (!ok) unlinkat(up, leaf, 0); return ok;
}
static void Fill(int fd, int level) {
    for (unsigned i = 0, n = Rnd(level ? 5 : 8); i < n; i++) @autoreleasepool {
        NSString *name = Name(); const char *l = name.fileSystemRepresentation;
        switch (Rnd(10)) {
            case 0: case 1: if (level < 3 && mkdirat(fd, l, 0755) == 0) {
                int in = openat(fd, l, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (in < 0) break;
                if (!One(4)) Fill(in, level + 1);
                if (One(4)) fsetxattr(in, "x.tag", "folder", 6, 0, 0);
                close(in);
            } break;
            case 2: { char t[64]; snprintf(t, sizeof t, One(2) ? "to nowhere %u" : "../%u", ++gMade); symlinkat(t, fd, l); } break;
            case 3: PutFile(fd, l, 0); break;
            case 4: PutFile(fd, l, 200000 + Rnd(500000)); break;
            default: PutFile(fd, l, Rnd(9000));
        }
        if (![name hasPrefix:@"._"] && One(5)) PutFile(fd, [@"._" stringByAppendingString:name].fileSystemRepresentation, Rnd(400));   // (one's own file beside it, of the name a drive uses for tags)
    }
}

// ---- what happens in the middle ------------------------------------------------------------------------------------------------------------------
enum { NOTHING, STOP_STACK, STOP_WINDOW, GROWS, COMES, FULL, WORDS }; static int gWhat; static _Atomic int gAt, gHappened; static NSString *gVictim, *gNew, *gFillRoot;
static NSString *gWas, *gNow, *gCame;   // (the words of the file that grew, before and after, and of the one that came)
static _Atomic int *gStackStop; static int gWatched;
static int DLWatched(const char *p) { (void)p; return gWatched; }
static uint64_t DLBegin(const char *n, const char *f, const char *p, int64_t t, _Atomic int *c) { (void)n; (void)f; (void)p; (void)t; gStackStop = c; return 7; }
static void DLUpdate(uint64_t t, int64_t d, int64_t a) { (void)t; (void)d; (void)a; }
static void DLEnd(uint64_t t, int s, const char *p) { (void)t; (void)s; (void)p; gStackStop = NULL; }
static UIView *gHost;
static UIButton *StopIn(UIView *v) { if ([v isKindOfClass:[UIButton class]] && [v.accessibilityLabel hasPrefix:@"Stop "]) return (UIButton *)v; for (UIView *s in v.subviews) { UIButton *b = StopIn(s); if (b) return b; } return nil; }
static void Touch(UIButton *b) {
    NSMutableArray *acts = [NSMutableArray array];
    [b enumerateEventHandlers:^(UIAction *a, id target, SEL s, UIControlEvents e, BOOL *stop) { (void)stop; if (!(e & UIControlEventTouchUpInside)) return;
        if (a) [acts addObject:^{ void (^run)(UIAction *) = [a valueForKey:@"handler"]; if (run) run(a); }]; else if (target) [acts addObject:^{ ((void (*)(id, SEL, id))[target methodForSelector:s])(target, s, b); }]; }];
    for (dispatch_block_t h in acts) h();
}
static void Ballast(NSString *root, unsigned long long leave) {   // (full but for `leave` bytes)
    int fd = open([root stringByAppendingPathComponent:@"ballast"].fileSystemRepresentation, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0600); if (fd < 0) return;
    static uint8_t z[1 << 16]; struct statfs fs;
    while (fstatfs(fd, &fs) == 0 && fs.f_bavail * (unsigned long long)fs.f_bsize > leave) { ssize_t n = write(fd, z, (size_t)MIN((unsigned long long)sizeof z, fs.f_bavail * (unsigned long long)fs.f_bsize - leave)); if (n <= 0) break; }
    fsync(fd); close(fd);
}
static void InTheMiddle(void) {   // (on the file queue, at every piece and at every file)
    if (gWhat == NOTHING || atomic_fetch_sub(&gAt, 1) != 1) return;
    struct stat st; atomic_store(&gHappened, 1);
    if (gWhat == STOP_STACK) { if (gStackStop) atomic_store(gStackStop, 1); }
    else if (gWhat == STOP_WINDOW) dispatch_async(dispatch_get_main_queue(), ^{ UIButton *b = StopIn(gHost); if (b) Touch(b); });
    else if (gWhat == GROWS) { int fd = open(gVictim.fileSystemRepresentation, O_WRONLY | O_APPEND | O_NOFOLLOW | O_CLOEXEC); if (fd >= 0) { (void)write(fd, "and more", 8); close(fd); gNow = Words(AT_FDCWD, gVictim.fileSystemRepresentation, &st); } }
    else if (gWhat == COMES) { if (PutFile(AT_FDCWD, gNew.fileSystemRepresentation, 50)) gCame = Words(AT_FDCWD, gNew.fileSystemRepresentation, &st); }
    else if (gWhat == FULL) Ballast(gFillRoot, gSeed ? Rnd(3) * 4096ULL : 0);
    else if (gWhat == WORDS) { int fd = open(gVictim.fileSystemRepresentation, O_WRONLY | O_TRUNC | O_NOFOLLOW | O_CLOEXEC); if (fd >= 0) { (void)write(fd, "my own words", 12); close(fd); } }
}

// ---- a run -------------------------------------------------------------------------------------------------------------------------------------
static NSMutableArray<NSString *> *gSaid;
static void Fail(id self, SEL _cmd, NSError *e, NSString *what) { (void)self; (void)_cmd; (void)what; [gSaid addObject:e.localizedDescription ?: @"?"]; }
static void Drain(void) {
    __block BOOL over = NO; __block int more = 2; __block dispatch_block_t go; dispatch_block_t first = ^{ if (more-- <= 0) { over = YES; return; } dispatch_async(MSBDTestFinderFileQueue(), ^{ dispatch_async(dispatch_get_main_queue(), go); }); }; go = first;
    go(); for (CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + 60; !over && CFAbsoluteTimeGetCurrent() < end; ) @autoreleasepool { [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.005]]; }
    if (!over) { Bad(@"the job does not end"); exit(1); }
    go = nil;
}
static NSString *Short(NSString *p, NSString *top) { return p.length > top.length && [p hasPrefix:top] ? [p substringFromIndex:top.length + 1] : p; }
static NSCountedSet *All(NSArray<NSString *> *tops, NSMutableDictionary *paths) { NSCountedSet *s = [NSCountedSet set]; for (NSString *t in tops) [In(t) enumerateKeysAndObjectsUsingBlock:^(NSString *p, NSString *w, BOOL *stop) { (void)stop; if (![w hasPrefix:@"D"] && ![p hasSuffix:@"/ballast"]) { [s addObject:w]; paths[w] = p; } }]; return s; }
static BOOL gAnyBroken, gTold;
static NSString *Bare(NSString *w) { return [w hasPrefix:@"F "] ? [[w componentsSeparatedByString:@" "] subarrayWithRange:NSMakeRange(0, 2)].lastObject : w; }
static BOOL WholeOneToo(NSString *w, NSDictionary *want, NSCountedSet *have) { for (NSString *x in want) if ([Bare(x) isEqualToString:Bare(w)] && [have containsObject:x]) return YES; return NO; }   // (a copy without its tags, the one that has them still there)
static void Look(NSString *step, NSMutableDictionary<NSString *, NSString *> *want, NSArray<NSString *> *tops) {   // (want: each file's words -> where it was made)
    gStep = step.UTF8String; NSMutableDictionary *at = [NSMutableDictionary dictionary]; NSCountedSet *have = All(tops, at);
    if (gNow) { if (gWas) [want removeObjectForKey:gWas]; want[gNow] = gVictim; } if (gCame) want[gCame] = gNew;
    if (gNow && gWas && [have containsObject:gWas] && ![have containsObject:gNow]) Bad([NSString stringWithFormat:@"“%@” grew while it was copied, and only the older one is left", gVictim.lastPathComponent]);
    if (gSaid.count) gTold = YES;
    int n = 0; for (NSString *w in want) if (![have containsObject:w] && !(gNow && [w isEqualToString:gNow])) { if (n++ < 4) Bad([NSString stringWithFormat:@"LOST: “%@” (%@)", want[w], w]); }
    if (gNow && ![have containsObject:gNow] && ![have containsObject:gWas ?: @""]) Bad(@"LOST: the file that grew");
    for (NSString *w in have) if (!want[w] && !(gWas && [w isEqualToString:gWas]) && !(gNow && [[at[w] lastPathComponent] isEqualToString:gVictim.lastPathComponent]) && !(gTold && WholeOneToo(w, want, have))) { if (n++ < 6) Bad([NSString stringWithFormat:@"half a file, or one without its tags: “%@” (%@)", at[w], w]); }
    if (n) gAnyBroken = YES;
    for (NSString *s in gSaid) SAY(@"%@: said “%@”", step, s);
}
static BOOL SameTree(NSDictionary *a, NSString *ta, NSDictionary *b, NSString *tb, NSString **why) {   // (all of a is in b, under the same names)
    NSMutableDictionary *m = [NSMutableDictionary dictionary]; [b enumerateKeysAndObjectsUsingBlock:^(NSString *p, NSString *w, BOOL *s) { (void)s; m[[p substringFromIndex:tb.length].precomposedStringWithCanonicalMapping] = w; }];
    for (NSString *p in a) { NSString *k = [p substringFromIndex:ta.length].precomposedStringWithCanonicalMapping; if (![m[k] isEqualToString:a[p]] && !(gNow && gWas && ([a[p] isEqualToString:gWas] || [a[p] isEqualToString:gNow]))) { *why = [NSString stringWithFormat:@"“%@”: %@ and not %@", k, m[k] ?: @"not there", a[p]]; return NO; } }
    return YES;
}
static void Run(DMFinderWindow *w, unsigned long long seed, int counts[4]) {
    gSeed = seed; gState = seed * 7919 + 13; gMade = 0; gWas = gNow = gCame = nil; gWhat = NOTHING; gAnyBroken = gTold = NO; atomic_store(&gHappened, 0); gStep = "making the tree";
    NSUInteger a = Rnd((unsigned)gRoots.count), b = One(5) ? a : Rnd((unsigned)gRoots.count);
    NSString *src = [gRoots[a] stringByAppendingFormat:@"/S%llu", seed], *dst = [gRoots[b] stringByAppendingFormat:@"/D%llu", seed]; Wipe(AT_FDCWD, src.fileSystemRepresentation); Wipe(AT_FDCWD, dst.fileSystemRepresentation); mkdir(src.fileSystemRepresentation, 0755); mkdir(dst.fileSystemRepresentation, 0755);
    NSArray<NSString *> *tops = @[src, dst, gTrash, [gRoots[a] stringByAppendingPathComponent:@".Trashes"], [gRoots[b] stringByAppendingPathComponent:@".Trashes"]]; tops = [NSOrderedSet orderedSetWithArray:tops].array;
    NSString *kind = @[@"move", @"move", @"move", @"copy", @"paste", @"duplicate", @"trash", @"trash"][Rnd(8)]; BOOL over = One(4) && ([kind isEqualToString:@"move"] || [kind isEqualToString:@"copy"] || [kind isEqualToString:@"paste"]);
    NSMutableArray<NSString *> *items = [NSMutableArray array];
    for (unsigned i = 0, n = 1 + Rnd(3); i < n; i++) {
        NSString *name = [NSString stringWithFormat:@"%u %@", i, [Name() stringByReplacingOccurrencesOfString:@"._" withString:@""]], *p = [src stringByAppendingPathComponent:name];
        if (One(4)) { if (!PutFile(AT_FDCWD, p.fileSystemRepresentation, Rnd(300000))) continue; }
        else { if (mkdir(p.fileSystemRepresentation, 0755) != 0) continue; int fd = open(p.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (fd >= 0) { Fill(fd, 0); close(fd); } if (One(8)) chmod(p.fileSystemRepresentation, 0555); }
        [items addObject:p]; if (One(7)) PutFile(AT_FDCWD, [src stringByAppendingPathComponent:[@"._" stringByAppendingString:name]].fileSystemRepresentation, Rnd(300));   // (one's own file beside an item that is moved alone)
        if (over) { NSString *q = [dst stringByAppendingPathComponent:name]; if (One(2)) PutFile(AT_FDCWD, q.fileSystemRepresentation, 2000); else if (mkdir(q.fileSystemRepresentation, 0755) == 0) { int fd = open(q.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (fd >= 0) { Fill(fd, 2); close(fd); } } }
    }
    if (!items.count) { Wipe(AT_FDCWD, src.fileSystemRepresentation); Wipe(AT_FDCWD, dst.fileSystemRepresentation); return; }
    NSMutableDictionary<NSString *, NSString *> *want = [NSMutableDictionary dictionary]; NSMutableDictionary *before = In(src), *there = In(dst); NSMutableArray<NSString *> *plain = [NSMutableArray array];
    for (NSDictionary *d in @[before, there]) for (NSString *p in d) if (![d[p] hasPrefix:@"D"]) want[d[p]] = p;
    for (NSString *p in [before.allKeys sortedArrayUsingSelector:@selector(compare:)]) if ([before[p] hasPrefix:@"F"] && access(p.fileSystemRepresentation, W_OK) == 0) [plain addObject:p];
    if (One(3)) gWhat = One(2) ? STOP_STACK : STOP_WINDOW; else if (One(3) && plain.count) { gWhat = GROWS; gVictim = plain[Rnd((unsigned)plain.count)]; gWas = before[gVictim]; } else if (One(4)) gWhat = COMES; else if (One(3) && b) gWhat = FULL;
    if (gWhat == COMES) { NSMutableArray *dirs = [NSMutableArray array]; for (NSString *p in [before.allKeys sortedArrayUsingSelector:@selector(compare:)]) if ([before[p] isEqualToString:@"D"] && ![p isEqualToString:src]) [dirs addObject:p]; gNew = [(dirs.count ? dirs[Rnd((unsigned)dirs.count)] : src) stringByAppendingPathComponent:One(2) ? @"._came just now" : @"came just now"]; }
    if (gWhat == FULL) { gFillRoot = gRoots[b]; if (One(2)) Ballast(gFillRoot, 4096ULL * (1 + Rnd(300))); }   // (little room from the beginning, or none from the middle on)
    gWatched = gWhat == STOP_STACK || One(4); atomic_store(&gAt, (int)(1 + Rnd((unsigned)want.count + 4)));
    SAY(@"%@%@ from %@ to %@, %lu items, %lu files; in the middle: %@", kind, over ? @" over others" : @"", gKinds[a], gKinds[b], (unsigned long)items.count, (unsigned long)want.count, @[@"nothing", @"the stack's x", @"the window's x", @"a file grows", @"a file comes", @"the disk fills up"][gWhat]);
    if (gTell) for (NSString *p in [before.allKeys sortedArrayUsingSelector:@selector(compare:)]) SAY(@"  %@  %@", Short(p, src), before[p]);
    BOOL dup = [kind isEqualToString:@"duplicate"], trash = [kind isEqualToString:@"trash"], leaves = [kind isEqualToString:@"move"] || trash;
    [gSaid removeAllObjects]; [w dm_run:kind what:@"Random" paths:items into:dup || trash ? nil : dst undoable:YES replace:over ? [NSSet setWithArray:items] : nil]; Drain();
    BOOL happened = atomic_load(&gHappened) != 0; int what = gWhat; gWhat = NOTHING; counts[0]++; if (happened) counts[1]++;
    Look(kind, want, tops); BOOL quiet = !gSaid.count && !(happened && (what == STOP_STACK || what == STOP_WINDOW)); NSString *why = nil;
    if (!quiet) counts[2]++;
    if (quiet && !over && !trash) for (NSString *p in items) {   // (nothing was said: then it is there, whole)
        NSString *made = dup ? nil : [dst stringByAppendingPathComponent:p.lastPathComponent]; if (!made) continue;
        NSMutableDictionary *part = [NSMutableDictionary dictionary]; for (NSString *q in before) if ([q isEqualToString:p] || [q hasPrefix:[p stringByAppendingString:@"/"]]) part[q] = before[q];
        if (!SameTree(part, p, In(made), made, &why)) { Bad([NSString stringWithFormat:@"told as done, and not whole there: %@", why]); gAnyBroken = YES; }
        struct stat st; if (leaves && lstat(p.fileSystemRepresentation, &st) == 0) { Bad([NSString stringWithFormat:@"told as moved, and still here: “%@”", p.lastPathComponent]); gAnyBroken = YES; }
    }
    if (!leaves && !SameTree(before, src, In(src), src, &why)) { Bad([NSString stringWithFormat:@"a copy changed what it was made from: %@", why]); gAnyBroken = YES; }
    unlink([gRoots[b] stringByAppendingPathComponent:@"ballast"].fileSystemRepresentation);
    if (!One(3) && [w dm_canUndo]) {
        [gSaid removeAllObjects]; [w dm_undo]; Drain(); counts[3]++; Look([kind stringByAppendingString:@", undone"], want, tops);
        if (quiet && !gSaid.count && leaves && !SameTree(before, src, In(src), src, &why)) { Bad([NSString stringWithFormat:@"undone, and not whole again: %@", why]); gAnyBroken = YES; }
        if (One(2) && [w dm_canRedo]) { [gSaid removeAllObjects]; [w dm_redo]; Drain(); Look([kind stringByAppendingString:@", redone"], want, tops); }
    }
    if (gAnyBroken && !gTell) printf("      (alone: SEED=%llu bash tools/test-finderrandom.sh)\n", seed);
    NSMutableArray *all = [tops mutableCopy]; for (NSString *t in all) { if (t == gTrash || [t hasSuffix:@".Trashes"]) { int fd = open(t.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (fd < 0) continue; for (NSString *p in In(t)) if ([p stringByDeletingLastPathComponent].length == t.length) Wipe(fd, p.lastPathComponent.fileSystemRepresentation); close(fd); } else Wipe(AT_FDCWD, t.fileSystemRepresentation); }
}
// ---- six trees by name, for what chance meets too seldom -------------------------------------------------------------------------
static NSString *Text(NSString *p) { char b[512]; int fd = open(p.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_CLOEXEC); ssize_t n = fd < 0 ? -1 : read(fd, b, sizeof b); if (fd >= 0) close(fd); return n < 0 ? nil : [[NSString alloc] initWithBytes:b length:(NSUInteger)n encoding:NSISOLatin1StringEncoding]; }
static void Put(NSString *p, NSString *t) { int fd = open(p.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644); if (fd >= 0) { (void)write(fd, t.UTF8String, strlen(t.UTF8String)); close(fd); } }
static void Named(DMFinderWindow *w) {
    NSArray<NSArray<NSString *> *> *rows = @[@[@"a copy says which name it left out", @"own", @"exfat", @"copy"], @[@"words put in the place of a tags file stay", @"exfat", @"fat", @"move"],
                                            @[@"a file that grew keeps its tags", @"exfat", @"own", @"move"], @[@"a drive that fills up with the tags: a copy says so, or there is none", @"own", @"fat", @"copy"],
                                            @[@"a stopped copy leaves nothing of itself", @"own", @"fat", @"copy"], @[@"a drive that fills up with the tags: a move leaves the file where it is", @"own", @"fat", @"move"]];
    gSeed = 0; gStep = "a named tree";
    for (NSUInteger i = 0; i < rows.count; i++) @autoreleasepool {
        NSArray<NSString *> *r = rows[i]; NSUInteger a = [gKinds indexOfObject:r[1]], b = [gKinds indexOfObject:r[2]]; if (a == NSNotFound || b == NSNotFound) { Bad(@"a disk is missing"); return; }
        NSString *s = [gRoots[a] stringByAppendingFormat:@"/N%lu", (unsigned long)i], *d = [gRoots[b] stringByAppendingFormat:@"/M%lu", (unsigned long)i], *box = [s stringByAppendingPathComponent:@"Box"];
        for (NSString *p in @[s, d, box]) mkdir(p.fileSystemRepresentation, 0755);
        NSString *y = [box stringByAppendingPathComponent:@"y.txt"], *beside = [box stringByAppendingPathComponent:@"._y.txt"], *copy = [d stringByAppendingPathComponent:@"Box"]; char tag[8] = "";
        Put(y, @"the text"); setxattr(y.fileSystemRepresentation, "x.tag", "blue", 4, 0, 0);
        if (i == 0) Put(beside, @"my own words");
        if (i == 3 || i == 5) { NSData *fork = [NSMutableData dataWithLength:90000]; setxattr(y.fileSystemRepresentation, XATTR_RESOURCEFORK_NAME, fork.bytes, fork.length, 0, 0); }
        if (i == 1 || i == 2 || i == 4) Put([box stringByAppendingPathComponent:@"z.txt"], @"after it");   // (while this one is copied it happens: y is there already, its tags file has not had its turn)
        gVictim = i == 1 ? beside : y; gFillRoot = gRoots[b]; gWhat = (int[]){ NOTHING, WORDS, GROWS, FULL, STOP_STACK, FULL }[i]; gWatched = i == 4; atomic_store(&gHappened, 0); atomic_store(&gAt, i >= 3 ? 1 : 2);
        [gSaid removeAllObjects]; [w dm_run:r[3] what:@"Named" paths:@[box] into:d undoable:NO replace:nil]; Drain(); gWhat = NOTHING;
        struct stat st; BOOL happened = i == 0 || atomic_load(&gHappened), ok = i == 0 ? gSaid.count == 1 && [Text([copy stringByAppendingPathComponent:@"y.txt"]) isEqualToString:@"the text"] && [Text(beside) isEqualToString:@"my own words"]
            : i == 1 ? [Text(beside) isEqualToString:@"my own words"] || [Text([copy stringByAppendingPathComponent:@"._y.txt"]) isEqualToString:@"my own words"]
            : i == 2 ? [Text(y) isEqualToString:@"the textand more"] && getxattr(y.fileSystemRepresentation, "x.tag", tag, sizeof tag, 0, 0) == 4
            : i == 4 ? lstat(copy.fileSystemRepresentation, &st) != 0 && [Text(y) isEqualToString:@"the text"]
            : gSaid.count == 1 && [Text(y) isEqualToString:@"the text"] && (i == 5 || lstat(copy.fileSystemRepresentation, &st) != 0 || [gSaid[0] containsString:@"y.txt"]) && getxattr(y.fileSystemRepresentation, XATTR_RESOURCEFORK_NAME, NULL, 0, 0, 0) == 90000;
        printf("%s  named: %s (%s%s)\n", ok && happened ? "PASS" : "FAIL", r[0].UTF8String, happened ? "" : "nothing happened in the middle; ", gSaid.count ? [gSaid componentsJoinedByString:@" / "].UTF8String : "nothing said"); if (!ok || !happened) gBad++;
        gVictim = gNow = nil; unlink([gRoots[b] stringByAppendingPathComponent:@"ballast"].fileSystemRepresentation); Wipe(AT_FDCWD, s.fileSystemRepresentation); Wipe(AT_FDCWD, d.fileSystemRepresentation);
    }
}
@interface RLayer : UIWindow @end
@implementation RLayer - (BOOL)isKeyWindow { return YES; } - (void)makeKeyWindow {} @end
static void Show(DMNativeWindow *self, SEL _cmd) { (void)_cmd; NSMutableArray *l = *MSBDNativeWindowsPtr(); if (![l containsObject:self]) [l addObject:self]; if (self.superview != gHost) [gHost addSubview:self]; self.hidden = NO; }
static void Crashed(int sig) { void *f[48]; int n = backtrace(f, 48); fprintf(stderr, "FAIL  CRASH signal %d, seed %llu, %s\n", sig, gSeed, gStep); backtrace_symbols_fd(f, n, 2); _exit(99); }

int main(int argc, char **argv) {   // (first seed, how many, then "kind=folder" for every disk; the first is the user's own, on this Mac's)
    setvbuf(stdout, NULL, _IONBF, 0); for (int s = 0, all[] = { SIGSEGV, SIGBUS, SIGILL, SIGTRAP, SIGABRT }; s < 5; s++) signal(all[s], Crashed);
    @autoreleasepool {
        if (argc < 4) return 2;
        NSMutableArray *roots = [NSMutableArray array], *kinds = [NSMutableArray array];
        for (int i = 3; i < argc; i++) { NSArray *p = [@(argv[i]) componentsSeparatedByString:@"="]; char real[PATH_MAX]; if (p.count != 2 || !realpath([p[1] fileSystemRepresentation], real)) { printf("FAIL  no folder: %s\n", argv[i]); return 2; } [kinds addObject:p[0]]; [roots addObject:@(real)]; }
        gRoots = roots; gKinds = kinds; gTrash = @KHOME "/.Trash"; mkdir(gTrash.fileSystemRepresentation, 0700); char real[PATH_MAX]; if (realpath(gTrash.fileSystemRepresentation, real)) gTrash = @(real);
        gSaid = [NSMutableArray array]; gMSBDTestFinderAlwaysWritable = YES; gMSBDTestCopiedFn = InTheMiddle; MSBDTestSetFinderDLHooks(DLWatched, DLBegin, DLUpdate, DLEnd);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(show)), (IMP)Show);
        method_setImplementation(class_getInstanceMethod([DMFinderWindow class], @selector(fail:what:)), (IMP)Fail);
        *MSBDNativeWindowsPtr() = [NSMutableArray array]; gMSBDTestSkipOpenWithIndex = YES; gMSBDTestDisableOpenWith = YES; gMSBDStubUsableArea = CGRectMake(0, 0, 1366, 1024); *MSBDFinderOnPtr() = YES;
        UIWindow *layer = [[RLayer alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; *MSBDNativeLayerPtr() = layer; gHost = [[UIView alloc] initWithFrame:layer.bounds]; *MSBDNativeRotatorPtr() = gHost;
        DMFinderWindow *w = MSBDFinderOps(); if (!w) { printf("FAIL  no Finder\n"); return 2; }
        unsigned long long first = strtoull(argv[1], NULL, 10); int n = atoi(argv[2]), counts[4] = { 0 }; gTell = n == 1; BOOL stopAtFirst = getenv("FIRST_ONLY") != NULL; if (!gTell) Named(w);
        for (int i = 0; i < n && !(gBad && stopAtFirst) && gBad < 40; i++) @autoreleasepool { Run(w, first + (unsigned long long)i, counts); }
        printf("      %d trees from seed %llu on; in %d of them something happened in the middle; %d ended with a word or a stop; %d undone\n", counts[0], first, counts[1], counts[2], counts[3]);
        printf("%s  every file of %d trees is where it was, where it went or in the Trash, whole and with its tags\n", gBad ? "FAIL" : "PASS", counts[0]);
        return gBad ? 1 : 0;
    }
}
