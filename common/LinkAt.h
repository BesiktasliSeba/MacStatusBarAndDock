// LinkAt.h -- a link read, and a link made, in a folder that is held open. iPadOS 15 refuses SpringBoard two calls for that, readlinkat and symlinkat
// ("deny(1) syscall-unix 473" and "474", EPERM; seen on 15.6.1, 16 to 18 allow them). So each has a second way here that keeps to the held folder too, and
// nothing else that runs in SpringBoard calls the two (tools/test-calls15.sh). Plain C; the Mac test is tools/test-linkat.sh.
#pragma once
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#ifndef MSBD_LINK_STEP
#define MSBD_LINK_STEP() (void)0   // (the test: somebody swaps the folder right now)
#endif

// The second way to read one: the link itself is held open, the kernel says where it is, it is read there -- and it counts only when it was that very link
// before and after, at the same place, with as many letters as the held one has. (EBUSY: something is being swapped there)
static ssize_t MSBDLinkReadHeld(int up, const char *leaf, char *to, size_t size) {
    int fd = openat(up, leaf, O_RDONLY | O_SYMLINK | O_NONBLOCK | O_CLOEXEC); if (fd < 0) return -1;
    char a[PATH_MAX] = "", b[PATH_MAX] = ""; struct stat own, now; ssize_t n = -1; int k = 0;
    if (fstat(fd, &own) != 0) k = errno;
    else if (!S_ISLNK(own.st_mode)) k = EINVAL;
    else if (fcntl(fd, F_GETPATH, a) != 0) k = errno;
    else if (MSBD_LINK_STEP(), (n = readlink(a, to, size)) < 0) k = errno;
    else if (lstat(a, &now) != 0 || now.st_dev != own.st_dev || now.st_ino != own.st_ino || fcntl(fd, F_GETPATH, b) != 0 || strcmp(a, b) || (off_t)n != own.st_size) k = EBUSY;
    close(fd); errno = k; return k ? -1 : n;
}
static ssize_t MSBDLinkRead(int up, const char *leaf, char *to, size_t size) {   // (as readlinkat: no end mark is written)
    ssize_t n = readlinkat(up, leaf, to, size);
    return n >= 0 || errno != EPERM ? n : MSBDLinkReadHeld(up, leaf, to, size);
}
// Made on another disk than our own folder (828; a folder with a link in it could not be copied to an APFS drive any more): in a folder made for this one link inside the
// held one, 0700 and held open too. The kernel says where that is, the link is made there by its path, and it counts only when it then lies in the held folder itself, as
// it was asked for; from there it goes under its name, which must be free. Whoever swapped a folder meanwhile gets nothing: what was made elsewhere is taken away again.
static int MSBDLinkMakeBeside(const char *target, int up, const char *leaf) {
    char dir[40], p[PATH_MAX] = "", at[PATH_MAX], is[PATH_MAX]; struct stat own, now; int k = 0;
    snprintf(dir, sizeof dir, ".msbd-link-%08x%08x", arc4random(), arc4random());
    if (mkdirat(up, dir, 0700) != 0) return -1;
    int in = openat(up, dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (in < 0) { k = errno; unlinkat(up, dir, AT_REMOVEDIR); errno = k; return -1; }
    if (fstat(in, &own) != 0 || fcntl(in, F_GETPATH, p) != 0) k = errno;
    else if (snprintf(at, sizeof at, "%s/link", p) >= (int)sizeof at) k = ENAMETOOLONG;
    else if (MSBD_LINK_STEP(), symlink(target, at) != 0) k = errno;
    else {
        ssize_t n = MSBDLinkRead(in, "link", is, sizeof is);
        if (n < 0 || (size_t)n != strlen(target) || memcmp(is, target, (size_t)n)) {   // (not in the held folder: its path leads somewhere else now)
            if (stat(p, &now) != 0 || now.st_dev != own.st_dev || now.st_ino != own.st_ino) unlink(at);
            k = EBUSY;
        } else k = renameatx_np(in, "link", up, leaf, RENAME_EXCL) == 0 ? 0 : errno;
        unlinkat(in, "link", 0);
    }
    close(in); unlinkat(up, dir, AT_REMOVEDIR); errno = k; return k ? -1 : 0;
}
// The second way to make one: in a folder of our own that no app can reach, and from there under its name, which must be free. EXDEV (the kernel's own
// answer): the held folder is on another disk, and there it is made beside its place.
static int MSBDLinkMakeOwn(const char *target, int up, const char *leaf, const char *own) {
    int k = ENOENT, in = own && *own ? open(own, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) : (errno = EPERM, -1); if (in < 0) return -1;
    for (int i = 0; i < 3 && k == ENOENT; i++) {   // (our folder is swept once in SpringBoard's life: then once more)
        char name[32], p[PATH_MAX]; snprintf(name, sizeof name, "link-%08x%08x", arc4random(), arc4random());
        if (snprintf(p, sizeof p, "%s/%s", own, name) >= (int)sizeof p) { k = ENAMETOOLONG; break; }
        if (symlink(target, p) != 0) { k = errno; break; }
        k = renameatx_np(in, name, up, leaf, RENAME_EXCL) == 0 ? 0 : errno;
        if (k) unlinkat(in, name, 0);
    }
    close(in);
    if (k == EXDEV) return MSBDLinkMakeBeside(target, up, leaf);
    errno = k; return k ? -1 : 0;
}
static int MSBDLinkMake(const char *target, int up, const char *leaf, const char *own) {   // (as symlinkat; own: that folder, 0700)
    return symlinkat(target, up, leaf) == 0 ? 0 : errno != EPERM ? -1 : MSBDLinkMakeOwn(target, up, leaf, own);
}
