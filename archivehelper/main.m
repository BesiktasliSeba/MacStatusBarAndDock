// main.m -- msbdarchive: unpacks, lists and makes archives for Finder, in a process of its own (why: common/ArchiveRule.h).
//
//   msbdarchive <id>        started by the root helper (sshtoggled) with the id of Finder's request: starts itself once more, on its own, and returns
//   msbdarchive --job <id>  gives up root for good (mobile), connects to Finder's socket and does the one job it is told there
//
// From then on it has no more rights than any program of mobile's, can start no other process, leaves no core file, and ends when Finder closes the
// socket. What it reads was written by a stranger: a fault in a reader ends this process and nothing else, and Finder clears the folder away.
#import <Foundation/Foundation.h>
#import "../common/ArchiveFrames.h"
#include "Engine.h"
#include <dirent.h>
#include <fcntl.h>
#include <grp.h>
#include <mach/mach.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <stdatomic.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <sys/time.h>

#ifdef MSBD_ARCH_TEST      // (the Mac test: another folder, and the user who runs it)
static const char *Folder(void) { return getenv("MSBD_ARCH_FOLDER") ?: "/nowhere"; }
static const char *Finder(void) { return getenv("MSBD_ARCH_PEER") ?: "/nowhere"; }
#define USER_ID getuid()
#define GROUP_ID getgid()
#else
static const char *Folder(void) { return kMSBDArchiveFolder; }
static const char *Finder(void) { return "/System/Library/CoreServices/SpringBoard.app/SpringBoard"; }
#define USER_ID 501
#define GROUP_ID 501
#endif
extern char **environ;

static int gSock = -1;
static _Atomic int gStop = 0;                 // (Cancel, or Finder is gone)
static _Atomic int gMemory = 0;               // (over the limit)
static pthread_mutex_t gLock = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t gCame = PTHREAD_COND_INITIALIZER;
static NSDictionary *gReply;                  // (the last answer: a password, or go on)
static pthread_mutex_t gOut = PTHREAD_MUTEX_INITIALIZER;
static void Send(NSDictionary *m) { pthread_mutex_lock(&gOut); BOOL ok = MSBDArchSend(gSock, m); pthread_mutex_unlock(&gOut); if (!ok) gStop = 1; }

static void *Reader(void *x) {
    (void)x;
    for (;;) @autoreleasepool {
        NSDictionary *m = MSBDArchReceive(gSock);
        pthread_mutex_lock(&gLock);
        if (!m || m[@"cancel"]) gStop = 1; else gReply = m;
        pthread_cond_broadcast(&gCame); pthread_mutex_unlock(&gLock);
        if (gStop) break;
    }
    // (the work looks at gStop many times a second. A reader that hangs in one step does not: then this is the end, and Finder clears the folder)
    sleep(3); _exit(3);
}
static NSDictionary *Answer(NSString *key) {   // (waits for Finder's answer; nil: cancelled)
    NSDictionary *r = nil;
    pthread_mutex_lock(&gLock);
    while (!gStop && !gReply[key]) pthread_cond_wait(&gCame, &gLock);
    if (!gStop) r = gReply;
    gReply = nil;
    pthread_mutex_unlock(&gLock);
    return r;
}
static uint64_t Footprint(void) {
    task_vm_info_data_t i; mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    return task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n) == KERN_SUCCESS ? i.phys_footprint : 0;
}
// A dictionary can be as large as its archive says. A quarter of the iPad's memory, 1 GB at most, and 256 MB on an iPad with 3 GB or less: past it the
// work stops by itself, before iPadOS starts to end the apps that are open.
static uint64_t Most(uint64_t ram) { return ram <= (3ull << 30) ? MIN(ram / 4, 256ull << 20) : MIN(ram / 4, 1ull << 30); }
static void *Watch(void *x) {
    (void)x; uint64_t ram = 0; size_t n = sizeof ram; if (sysctlbyname("hw.memsize", &ram, &n, NULL, 0) != 0) ram = 2ull << 30;
    uint64_t most = Most(ram);
#ifdef MSBD_ARCH_TEST
    if (getenv("MSBD_ARCH_MOST")) most = strtoull(getenv("MSBD_ARCH_MOST"), NULL, 10);
#endif
    for (;; usleep(50000)) {
        uint64_t now = Footprint();
        if (now > most) gMemory = 1;
        if (now > most + most / 2) { @autoreleasepool { Send(@{ @"ev": @"end", @"code": @(MSBD_ARCH_MEMORY) }); } _exit(4); }
    }
    return NULL;
}

// ---- the engine's questions --------------------------------------------------------------------------------------------------------------------
static int Halt(void *c) { (void)c; return gStop || gMemory; }
static int Tick(void *c, uint64_t done, uint64_t total, uint32_t items, const char *name) {
    (void)c; if (gStop || gMemory) return 1;
    static struct timeval last; struct timeval now; gettimeofday(&now, NULL);
    double since = (double)(now.tv_sec - last.tv_sec) + (double)(now.tv_usec - last.tv_usec) / 1e6;
    if (since >= 0 && since < 0.1) return 0;
    last = now;
    @autoreleasepool { Send(@{ @"ev": @"prog", @"done": @(done), @"total": @(total), @"n": @(items), @"name": (name ? @(name) : nil) ?: @"" }); }
    return gStop;
}
static char *Pass(void *c, int again) {
    (void)c;
    @autoreleasepool {
        Send(@{ @"ev": @"pass", @"again": @(again) });
        NSString *p = MSBDArchGet(Answer(@"pass"), @"pass", NSString.class);
        return p.length ? strdup(p.UTF8String) : NULL;
    }
}
static int Big(void *c, uint64_t un, uint64_t pk, uint32_t n) {
    (void)c;
    @autoreleasepool { Send(@{ @"ev": @"big", @"un": @(un), @"pk": @(pk), @"n": @(n) }); return [MSBDArchGet(Answer(@"go"), @"go", NSNumber.class) boolValue]; }
}
static NSMutableArray *gRows;
static void Entry(void *c, uint32_t i, const char *name, int kind, uint64_t size, int64_t mtime, int locked) {
    (void)c;
    @autoreleasepool {
        NSString *s = @(name); if (s) [gRows addObject:@[ @(i), s, @(kind), @(size), @(mtime), @(locked) ]];
        if (gRows.count >= 500) { Send(@{ @"ev": @"entries", @"e": gRows }); [gRows removeAllObjects]; }
    }
}

// The folder Finder made for this job: named with this job's id where such folders are, no link, empty. Anything else is not written into, nor cleared.
static int Stage(NSString *path, const char *rid, MAResult *r) {
    const char *p = path.fileSystemRepresentation; int fd = -1, n = 0;
    if (!MSBDArchStageFits(p, Folder(), rid)) { r->code = MSBD_ARCH_WRITE; snprintf(r->detail, sizeof r->detail, "not this job's folder"); return -1; }
    if (!strcmp(strrchr(p, '/') + 1, rid)) {   // (in our own folder, which Run() has looked at)
        int up = open(Folder(), O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); fd = up >= 0 ? openat(up, rid, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) : -1;
        if (up >= 0) { int e2 = errno; close(up); errno = e2; }
    } else fd = open(p, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC);   // (on a drive: no link anywhere on the way)
    int look = fd >= 0 ? openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC) : -1; DIR *d = look >= 0 ? fdopendir(look) : NULL; struct dirent *e;
    if (d) { while ((e = readdir(d))) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) n++; closedir(d); }
    if (d && !n) return fd;
    r->code = MSBD_ARCH_WRITE; snprintf(r->detail, sizeof r->detail, "the folder: %s", n ? "not empty" : strerror(errno));
    if (!d && look >= 0) close(look);
    if (fd >= 0) close(fd);
    return -1;
}
// Every open of a path Finder gives rests on O_NOFOLLOW_ANY, and a kernel that didn't know it would pass over it without a word: asked first, with one of
// the system's own links. No: nothing is read.
static BOOL KernelKnows(void) {
    const char *own[] = { "/var", "/etc", "/tmp" }; struct stat st;
    for (int i = 0; i < 3; i++) if (lstat(own[i], &st) == 0 && S_ISLNK(st.st_mode)) { int fd = open(own[i], O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC); if (fd >= 0) close(fd); return fd < 0 && errno == ELOOP; }
    return NO;
}
static void Job(NSDictionary *job, const char *rid) {
    if (!KernelKnows()) { Send(@{ @"ev": @"end", @"code": @(MSBD_ARCH_READ), @"detail": @"this iPadOS follows links" }); return; }
    MAHooks h = { NULL, Halt, Tick, Pass, Big, Entry }; __block MAResult r; memset(&r, 0, sizeof r);
    NSString *op = MSBDArchGet(job, @"op", NSString.class), *path = MSBDArchGet(job, @"path", NSString.class), *stage = MSBDArchGet(job, @"stage", NSString.class);
    NSArray *langs = MSBDArchGet(job, @"langs", NSArray.class); NSData *pick = MSBDArchGet(job, @"pick", NSData.class); NSString *strip = MSBDArchGet(job, @"strip", NSString.class);
    const char *lang[6]; int lc = 0; for (id l in langs) if ([l isKindOfClass:NSString.class] && lc < 6) lang[lc++] = strdup([l UTF8String]);
    MAJob j = { .path = path.fileSystemRepresentation, .stage = -1, .langs = lang, .langCount = lc, .room = [MSBDArchGet(job, @"room", NSNumber.class) unsignedLongLongValue],
                .pick = pick.length ? pick.bytes : NULL, .pickCount = (uint32_t)(pick.length / 4), .strip = strip.length ? strip.UTF8String : NULL };
    if ([op isEqualToString:@"list"] && path.length) {
        gRows = [NSMutableArray array]; MAList(&j, &h, &r);
        if (gRows.count) Send(@{ @"ev": @"entries", @"e": gRows });
    } else if ([op isEqualToString:@"unpack"] && path.length && stage.length) {
        j.stage = Stage(stage, rid, &r);
        if (j.stage >= 0) MAUnpack(&j, &h, &r);
    } else if ([op isEqualToString:@"pack"]) {
        NSArray *items = MSBDArchGet(job, @"items", NSArray.class); NSString *out = MSBDArchGet(job, @"out", NSString.class), *pass = MSBDArchGet(job, @"pass", NSString.class);
        const char **list = calloc(items.count + 1, sizeof *list); int n = 0;
        for (id i in items) if ([i isKindOfClass:NSString.class] && [i isAbsolutePath] && list) list[n++] = strdup([i fileSystemRepresentation]);
        char *secret = pass.length ? strdup(pass.UTF8String) : NULL;
        if (!list || !n || !out.length || !stage.length || (pass.length && !secret)) r.code = MSBD_ARCH_READ;
        else if ((j.stage = Stage(stage, rid, &r)) >= 0) MAPack(list, n, j.stage, out.fileSystemRepresentation, [MSBDArchGet(job, @"tgz", NSNumber.class) boolValue], secret, j.room, &h, &r);
        if (secret) { memset_s(secret, strlen(secret), 0, strlen(secret)); free(secret); }
    } else r.code = MSBD_ARCH_READ;
    if (gMemory && r.code) r.code = MSBD_ARCH_MEMORY;
    Send(@{ @"ev": @"end", @"code": @(r.code), @"detail": @(r.detail) ?: @"", @"n": @(r.items), @"skipped": @(r.skipped), @"bytes": @(r.bytes), @"top": @(r.top) });
}

static int Run(const char *rid) {
    struct rlimit none = { 0, 0 }, files = { 1024, 1024 }; setrlimit(RLIMIT_CORE, &none); setrlimit(RLIMIT_NOFILE, &files);
    // (the way from the root helper: its rights end here, before a single byte of anybody else's is read)
    if (geteuid() == 0) {
        gid_t g = GROUP_ID;
        if (setgroups(1, &g) != 0 || setgid(GROUP_ID) != 0 || setuid(USER_ID) != 0) return 5;
    }
    if (getuid() != USER_ID || geteuid() != USER_ID || getgid() != GROUP_ID || getegid() != GROUP_ID || (USER_ID != 0 && (setuid(0) == 0 || setgid(0) == 0))) return 5;
#ifndef MSBD_ARCH_TEST
    setrlimit(RLIMIT_NPROC, &none);
#endif
    setpriority(PRIO_DARWIN_PROCESS, 0, 0); signal(SIGPIPE, SIG_IGN); umask(022);
    setenv("HOME", "/var/mobile", 0); chdir("/");
    struct sockaddr_un a; struct stat st; uid_t u = 0; gid_t g = 0;
    if (lstat(Folder(), &st) != 0 || !S_ISDIR(st.st_mode) || st.st_uid != USER_ID || (st.st_mode & 077) || !MSBDArchSocketAt(Folder(), rid, &a)) return 6;
    gSock = socket(AF_UNIX, SOCK_STREAM, 0); if (gSock < 0) return 7;
    fcntl(gSock, F_SETFD, FD_CLOEXEC);
    if (connect(gSock, (struct sockaddr *)&a, sizeof a) != 0 || getpeereid(gSock, &u, &g) != 0 || u != USER_ID || !MSBDArchPeerIs(gSock, Finder(), NO, NULL)) return 7;
    if (!MSBDArchSend(gSock, @{ @"ev": @"hello", @"id": @(rid) })) return 7;
    NSDictionary *job = MSBDArchReceive(gSock); if (!job) return 8;
    pthread_t t; pthread_create(&t, NULL, Reader, NULL); pthread_create(&t, NULL, Watch, NULL);
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INITIATED, 0);
    Job(job, rid);
    return 0;
}
// (356's finding, for this helper too: started by an adaptive launchd job a child gets the background class, and no thread of it ever leaves that. 5 MB a
//  second on one iPad. So the job starts as a standard daemon. SPI, spawn_private.h; weak: missing, it starts as before)
extern int posix_spawnattr_setprocesstype_np(posix_spawnattr_t *attr, const int type) __attribute__((weak_import));
#define DAEMON_STANDARD 0x00000100   // (POSIX_SPAWN_PROC_TYPE_DAEMON_STANDARD)
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 3 && !strcmp(argv[1], "--job") && MSBDArchIsID(argv[2])) _exit(Run(argv[2]));   // (_exit: the threads still stand in their reads)
        if (argc != 2 || !MSBDArchIsID(argv[1])) { fprintf(stderr, "msbdarchive: only for Finder\n"); return 2; }
        // The root helper runs its helpers with a time limit and waits for them: the job goes on by itself, in a session of its own.
        posix_spawnattr_t at; posix_spawnattr_init(&at); posix_spawnattr_setflags(&at, POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT);
        if (posix_spawnattr_setprocesstype_np) posix_spawnattr_setprocesstype_np(&at, DAEMON_STANDARD);
        posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
        for (int i = 0; i < 3; i++) posix_spawn_file_actions_addopen(&fa, i, "/dev/null", i ? O_WRONLY : O_RDONLY, 0);
#ifdef MSBD_ARCH_TEST
        char self[PATH_MAX]; snprintf(self, sizeof self, "%s", argv[0]);
#else
        char self[] = kMSBDArchiveHelperPath;
#endif
        char *av[] = { "msbdarchive", "--job", argv[1], NULL }, *none[] = { NULL }; pid_t p = 0; int rc;
#ifdef MSBD_ARCH_TEST
        rc = posix_spawn(&p, self, &fa, &at, av, environ); (void)none;
#else
        rc = posix_spawn(&p, self, &fa, &at, av, none);
#endif
        if (rc) { printf("error: %s\n", strerror(rc)); return 1; }
        printf("ok\n");
        return 0;
    }
}
