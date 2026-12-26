// CallsTry.h -- debug builds and tests only: every system call that SpringBoard's code makes since 1.9.5.3 and did not make in 1.9.5.2 (read out of the two
// packages' import tables), each tried once in a folder made for it, and what the system said. iPadOS 15 refuses SpringBoard some (errno 1), and nothing in the
// code shows that. Trigger: fdo_calls, with a Finder window in front. A new call in Finder's code gets its line here.
#pragma once
#include <copyfile.h>
#include <dirent.h>
#include <poll.h>
#include <stdarg.h>
#include <sys/attr.h>
#include <sys/clonefile.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/xattr.h>
#include "ArchiveFrames.h"
#include "HandInto.h"
#include "LinkAt.h"

extern int proc_pidpath(int pid, void *buffer, uint32_t size);
typedef void (^MSBDCallSaid)(NSString *line);
static int gCallsBad;
static BOOL MSBDCallOne(MSBDCallSaid say, const char *name, BOOL ok, int err) {   // (err: errno right after the call)
    say(ok ? [NSString stringWithFormat:@"calls: %s ok", name] : [NSString stringWithFormat:@"calls: %s FAILED, errno %d (%s)", name, err, strerror(err)]);
    if (!ok) gCallsBad++;
    return ok;
}
#define T(name, what) ({ errno = 0; BOOL _ok = (what); int _e = errno; MSBDCallOne(say, name, _ok, _e); })
// root: a folder that is there and ours. One is made in it and taken away again, by exact names.
static int MSBDCallsTry(NSString *root, MSBDCallSaid say) {
    char at[PATH_MAX], p[PATH_MAX], buf[PATH_MAX]; struct stat st; gCallsBad = 0;
    snprintf(at, sizeof at, "%s/calls-%08x", root.fileSystemRepresentation, arc4random());
    if (!T("mkdir", mkdir(at, 0700) == 0)) return gCallsBad;
    int up = open(at, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); T("open a folder", up >= 0);
    // in a held folder
    struct attrlist want = { .bitmapcount = ATTR_BIT_MAP_COUNT, .volattr = ATTR_VOL_INFO | ATTR_VOL_CAPABILITIES }; struct { uint32_t length; vol_capabilities_attr_t can; } __attribute__((packed, aligned(4))) vol; memset(&vol, 0, sizeof vol);
    T("fgetattrlist", fgetattrlist(up, &want, &vol, sizeof vol, 0) == 0 && (vol.can.valid[VOL_CAPABILITIES_INTERFACES] & VOL_CAP_INT_EXTENDED_ATTR));
    T("mkdirat", mkdirat(up, "in", 0755) == 0);
    int in = openat(up, "in", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); T("openat a folder", in >= 0);
    int f = openat(up, "f", O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0600); T("openat O_CREAT O_EXCL", f >= 0); (void)write(f, "text", 4);
    T("fstatat", fstatat(up, "f", &st, AT_SYMLINK_NOFOLLOW) == 0);
    T("fchmod", fchmod(f, 0640) == 0);
    T("fchmodat", fchmodat(up, "f", 0644, 0) == 0);
    T("fchmodat, no link followed", fchmodat(up, "f", 0644, AT_SYMLINK_NOFOLLOW) == 0);
    T("futimens", futimens(f, NULL) == 0);
    T("lseek", lseek(f, 0, SEEK_SET) == 0);
    T("fsync", fsync(f) == 0);
    { int was = gCallsBad; T("fsync_volume_np (asked of a drive only)", ({ int r = fsync_volume_np(up, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT); if (r > 0) errno = r; r == 0; })); gCallsBad = was; }   // (the iPad's own storage may say that it has none)
    T("fsetxattr", fsetxattr(f, "x.calls", "1", 1, 0, 0) == 0);
    T("flistxattr", flistxattr(f, buf, sizeof buf, 0) >= 8); T("fgetxattr", fgetxattr(f, "x.calls", buf, sizeof buf, 0, 0) == 1);
    int g = openat(up, "g", O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
    T("fcopyfile", fcopyfile(f, g, NULL, COPYFILE_ALL) == 0);
    T("fcopyfile, what belongs to it", fcopyfile(f, g, NULL, COPYFILE_METADATA) == 0); if (g >= 0) close(g);
    T("clonefileat a file", clonefileat(up, "f", in, "c1", CLONE_NOFOLLOW) == 0);
    T("clonefileat a folder", clonefileat(up, "in", up, "in2", CLONE_NOFOLLOW) == 0);
    { int was = gCallsBad; T("fclonefileat (refused on 15: the plain copy takes over)", fclonefileat(f, in, "c2", CLONE_NOFOLLOW) == 0); gCallsBad = was; }
    T("renameat", renameat(in, "c1", up, "c1") == 0);
    T("renameatx_np RENAME_EXCL", renameatx_np(up, "c1", up, "c3", RENAME_EXCL) == 0);
    T("renameatx_np RENAME_SWAP", renameatx_np(up, "c3", up, "g", RENAME_SWAP) == 0);
    T("F_GETPATH", fcntl(up, F_GETPATH, buf) == 0);
    T("F_DUPFD_CLOEXEC", ({ int d = fcntl(up, F_DUPFD_CLOEXEC, 0); if (d >= 0) close(d); d >= 0; }));
    snprintf(p, sizeof p, "%s/f", buf); T("open O_NOFOLLOW_ANY", ({ int d = open(p, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC); if (d >= 0) close(d); d >= 0; }));
    T("fdopendir, readdir, rewinddir", ({ int d = openat(up, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); DIR *k = d >= 0 ? fdopendir(d) : NULL; BOOL y = k && readdir(k); if (k) { rewinddir(k); y = y && readdir(k); closedir(k); } y; }));
    // links: the two that iPadOS 15 refuses, what the code does instead, and its parts
    char own[PATH_MAX]; snprintf(own, sizeof own, "%s/own", at); mkdir(own, 0700);
    int before = gCallsBad;
    T("symlinkat (refused on 15)", symlinkat("f", up, "l1") == 0); T("readlinkat (refused on 15)", readlinkat(up, "l1", buf, sizeof buf) == 1);
    struct pollfd none = { up, POLLIN, 0 }; T("poll (refused on 15)", poll(&none, 1, 0) >= 0);
    gCallsBad = before;   // (nothing in SpringBoard rests on these)
    T("MSBDLinkMake", MSBDLinkMake("f", up, "l2", own) == 0); T("MSBDLinkMake, its second way", MSBDLinkMakeOwn("f", up, "l3", own) == 0);
    T("openat O_SYMLINK", ({ int d = openat(up, "l3", O_RDONLY | O_SYMLINK | O_CLOEXEC); if (d >= 0) close(d); d >= 0; }));
    T("MSBDLinkRead", MSBDLinkRead(up, "l3", buf, sizeof buf) == 1); T("MSBDLinkRead, its second way", MSBDLinkReadHeld(up, "l3", buf, sizeof buf) == 1);
    T("clonefileat a link", clonefileat(up, "l3", in, "l4", CLONE_NOFOLLOW) == 0);
    // the way to the archives' helper, with ourselves at the other end
    struct sockaddr_un a; memset(&a, 0, sizeof a); a.sun_family = AF_UNIX; snprintf(a.sun_path, sizeof a.sun_path, "%s/s", root.fileSystemRepresentation); unlink(a.sun_path);
    int l = socket(AF_UNIX, SOCK_STREAM, 0); T("socket", l >= 0); T("fcntl O_NONBLOCK", fcntl(l, F_SETFL, O_NONBLOCK) == 0);
    T("bind", bind(l, (struct sockaddr *)&a, sizeof a) == 0); T("chmod a socket", chmod(a.sun_path, 0600) == 0); T("listen", listen(l, 2) == 0);
    T("accept, nobody there", accept(l, NULL, NULL) < 0 && errno == EWOULDBLOCK);
    int c = socket(AF_UNIX, SOCK_STREAM, 0); T("connect (the test's own)", connect(c, (struct sockaddr *)&a, sizeof a) == 0);
    int s = accept(l, NULL, NULL); T("accept", s >= 0); fcntl(s, F_SETFL, 0);
    struct timeval lim = { 0, 200000 }, never = { 0, 0 }; int on = 1; uid_t u = (uid_t)-1; gid_t gr; pid_t who = 0;
    T("setsockopt SO_RCVTIMEO", setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &lim, sizeof lim) == 0); T("setsockopt SO_NOSIGPIPE", setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on) == 0);
    T("read ends at its time", read(s, buf, 1) < 0 && errno == EWOULDBLOCK); T("SO_RCVTIMEO off", setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &never, sizeof never) == 0);
    T("getpeereid", getpeereid(s, &u, &gr) == 0 && u == geteuid());
    char me[4 * PATH_MAX] = ""; T("proc_pidpath", proc_pidpath(getpid(), me, sizeof me) > 0);
    T("who is at the other end (LOCAL_PEERTOKEN, proc_pidpath_audittoken)", MSBDArchPeerIs(s, me, NO, &who) && who == getpid());
    struct msbd_proc_short ps; T("proc_pidinfo", proc_pidinfo(getpid(), MSBD_PROC_SHORTINFO, 0, &ps, (int)sizeof ps) == (int)sizeof ps);
    T("a message sent and received", MSBDArchSend(c, @{ @"id": @"x" }) && [MSBDArchReceive(s)[@"id"] isEqual:@"x"]);
    T("shutdown", shutdown(s, SHUT_RDWR) == 0);
    for (int i = 0, d[] = { s, c, l }; i < 3; i++) if (d[i] >= 0) close(d[i]);
    unlink(a.sun_path);
    // and all of it away
    T("unlinkat", unlinkat(up, "f", 0) == 0);
    for (NSString *n in @[@"g", @"c3", @"l1", @"l2", @"l3"]) unlinkat(up, n.fileSystemRepresentation, 0);
    for (NSString *n in @[@"c1", @"c2", @"l4"]) unlinkat(in, n.fileSystemRepresentation, 0);
    T("unlinkat AT_REMOVEDIR", unlinkat(up, "in", AT_REMOVEDIR) == 0);
    if (mkdirat(up, "in3", 0755) == 0) {   // (no call that can fail: does this system take a folder with nothing but a "._" file in it for empty? The code never asks it to)
        int in3 = openat(up, "in3", O_RDONLY | O_DIRECTORY | O_CLOEXEC), x = in3 < 0 ? -1 : openat(in3, "._x", O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0644); if (x >= 0) close(x);
        BOOL took = unlinkat(up, "in3", AT_REMOVEDIR) == 0; say([NSString stringWithFormat:@"calls: a folder with only a \"._\" file in it: %s", x < 0 ? "not tried" : took ? "taken for empty, the file is gone with it" : "not empty"]);
        if (!took) { if (in3 >= 0) unlinkat(in3, "._x", 0); unlinkat(up, "in3", AT_REMOVEDIR); }
        if (in3 >= 0) close(in3);
    }
    int in2 = openat(up, "in2", O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (in2 >= 0) { unlinkat(in2, "c1", 0); close(in2); } unlinkat(up, "in2", AT_REMOVEDIR); rmdir(own);
    if (f >= 0) close(f);
    if (in >= 0) close(in);
    if (up >= 0) close(up);
    T("nothing left behind", rmdir(at) == 0);
    say([NSString stringWithFormat:@"calls: done, %d that the code needs failed", gCallsBad]);
    return gCallsBad;
}
#undef T
