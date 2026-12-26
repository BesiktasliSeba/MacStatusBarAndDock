// ArchiveFrames.h -- the messages between Finder and msbdarchive on their socket (common/ArchiveRule.h: how they find each other). Foundation only,
// shared by both ends, Mac-tested (tools/test-archivehelper.sh). One message: its length (4 bytes, little endian) and a binary property list.
//   Finder -> helper, first:  {op: list | unpack | pack, path, stage, langs, room, pick (uint32s), strip, items, out (a name in stage), tgz, pass}
//   Finder -> helper, later:  {pass: ...} | {go: 0/1} | {cancel: 1}
//   helper -> Finder:         {ev: hello} | {ev: entries, e: [[index, name, kind, size, date, locked]]} | {ev: prog, done, total, n, name}
//                             | {ev: pass, again} | {ev: big, un, pk, n} | {ev: end, code, detail, n, skipped, bytes, top}
#pragma once
#import <Foundation/Foundation.h>
#include <errno.h>
#include <sys/socket.h>
#include <mach/message.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <unistd.h>
#include "ArchiveRule.h"

static inline BOOL MSBDArchAll(int fd, void *b, size_t n, BOOL out) {
    for (char *p = b; n; ) {
        ssize_t k = out ? write(fd, p, n) : read(fd, p, n);
        if (k < 0 && errno == EINTR) continue;
        if (k <= 0) return NO;
        p += k; n -= (size_t)k;
    }
    return YES;
}
static inline BOOL MSBDArchSend(int fd, NSDictionary *m) {
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:m format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!d.length || d.length > MSBD_ARCH_FRAME_MAX) return NO;
    uint32_t n = CFSwapInt32HostToLittle((uint32_t)d.length);
    return MSBDArchAll(fd, &n, 4, YES) && MSBDArchAll(fd, (void *)d.bytes, d.length, YES);
}
static inline NSDictionary *MSBDArchReceive(int fd) {   // (nil: the other end is gone, or what came is no message)
    uint32_t n = 0;
    if (!MSBDArchAll(fd, &n, 4, NO)) return nil;
    n = CFSwapInt32LittleToHost(n);
    if (!n || n > MSBD_ARCH_FRAME_MAX) return nil;
    NSMutableData *d = [NSMutableData dataWithLength:n];
    if (!d || !MSBDArchAll(fd, d.mutableBytes, n, NO)) return nil;
    if (n < 8 || memcmp(d.bytes, "bplist00", 8)) return nil;   // (the one form both ends write: the readers for the others see nothing of a stranger's)
    id m = [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil];
    return [m isKindOfClass:NSDictionary.class] ? m : nil;
}
// The program at the other end of the line is this one (the same file, whatever path leads to it). Not known: no. Any program of mobile's may have the right
// user; only Finder may give msbdarchive work, and only msbdarchive may hear a password.
// The file alone does not say whose code speaks. A program that already runs outside iPadOS's sandbox as the user could start msbdarchive itself with a
// library of its own in it, or hand its end of the line to a child and then become msbdarchive (its number, and its token too, say msbdarchive from then
// on: the kernel looks them up when asked, tools/test-archivehelper.m shows it). fromRoot: it must have been root since it began to run and have given that
// up, as the one the root helper starts does. The kernel notes that, takes the note away at every start of a program, and nobody but root can come by it.
// The path is asked by the token: should the process become another program between the two questions, there is no path.
#define MSBD_PROC_SHORTINFO 13          // (sys/proc_info.h, which the iOS SDK leaves out: PROC_PIDT_SHORTBSDINFO, proc_bsdshortinfo, PROC_FLAG_PSUGID)
#define MSBD_PROC_WAS_ROOT  0x2000u
struct msbd_proc_short { uint32_t pid, ppid, pgid, status; char comm[16]; uint32_t flags; uint32_t uid, gid, ruid, rgid, svuid, svgid, rfu; };
extern int proc_pidinfo(int pid, int flavor, uint64_t arg, void *buffer, int size);
extern int proc_pidpath_audittoken(audit_token_t *token, void *buffer, uint32_t size);
static inline BOOL MSBDArchPeerIs(int fd, const char *program, BOOL fromRoot, pid_t *who) {
    char p[4 * 1024]; audit_token_t t; socklen_t n = sizeof t; struct stat a, b; memset(&t, 0, sizeof t);
    if (getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &t, &n) != 0 || n != sizeof t || (pid_t)t.val[5] <= 1) return NO;   // (val[5]: the number, bsm/libbsm.h)
    if (who) *who = (pid_t)t.val[5];
    struct msbd_proc_short s; memset(&s, 0, sizeof s);
    if (fromRoot && (proc_pidinfo((int)t.val[5], MSBD_PROC_SHORTINFO, 0, &s, (int)sizeof s) != (int)sizeof s || !(s.flags & MSBD_PROC_WAS_ROOT))) return NO;
    int k = proc_pidpath_audittoken(&t, p, sizeof p - 1); if (k <= 0 || k >= (int)sizeof p) return NO;
    p[k] = 0;
    return stat(p, &a) == 0 && stat(program, &b) == 0 && a.st_dev == b.st_dev && a.st_ino == b.st_ino;
}
static inline id MSBDArchGet(NSDictionary *m, NSString *k, Class c) { id v = m[k]; return [v isKindOfClass:c] ? v : nil; }
// The rows of a list as Finder uses them: [index, name, kind, size, date, locked], numbers but for the name. What is anything else is left out: the program
// that sends them reads what strangers wrote, and a row that is none would end SpringBoard.
static inline NSArray<NSArray *> *MSBDArchRows(id e) {
    if (![e isKindOfClass:NSArray.class]) return @[];
    NSMutableArray *out = [NSMutableArray array];
    for (NSArray *r in (NSArray *)e) {
        if (![r isKindOfClass:NSArray.class] || r.count != 6) continue;
        BOOL fine = YES; for (NSUInteger i = 0; i < 6; i++) if (![r[i] isKindOfClass:i == 1 ? NSString.class : NSNumber.class]) fine = NO;
        if (fine && [r[1] length] && [r[1] length] <= 4096) [out addObject:r];
    }
    return out;
}
static inline BOOL MSBDArchSocketAt(const char *folder, const char *rid, struct sockaddr_un *a) {
    memset(a, 0, sizeof *a); a->sun_family = AF_UNIX;
    // (a socket's path is short: 104 bytes at most. The folder's own name is 62 long, so the id is written with its first 16 digits)
    return snprintf(a->sun_path, sizeof a->sun_path, "%s/%.16s.s", folder, rid) < (int)sizeof a->sun_path;
}

// Finder's request to the root helper: an id and when, nothing else. No path and no argument reach root. A request older than this is dropped.
#define kMSBDArchiveRequestAge 20.0
static inline NSString *MSBDArchRequestFrom(id plist, NSTimeInterval now) {
    if (![plist isKindOfClass:NSDictionary.class] || [plist count] != 2) return nil;
    id i = plist[@"id"], at = plist[@"at"];
    if (![i isKindOfClass:NSString.class] || ![at isKindOfClass:NSNumber.class] || !MSBDArchIsID([i UTF8String])) return nil;
    double age = now - [at doubleValue];
    return age >= -5.0 && age <= kMSBDArchiveRequestAge ? i : nil;   // (not a number compares as no)
}
