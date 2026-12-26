// archive-oldkernel.h -- Mac tests on a Mac older than macOS 12 only (archive-lib.sh puts it in front of every file there, never part of the tweak): that
// kernel refuses fstatat's AT_SYMLINK_NOFOLLOW_ANY (EINVAL), which iPadOS 15 and later know. The same answer the long way: the folder opened with no link
// on its way, then the item itself, a link not followed.
#pragma once
#include <sys/stat.h>
#include <fcntl.h>
#include <limits.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
__attribute__((unused)) static int MSBDOldKernelStatAt(int at, const char *p, struct stat *st, int flags) {
    if (!(flags & AT_SYMLINK_NOFOLLOW_ANY)) return fstatat(at, p, st, flags);
    char up[PATH_MAX]; const char *leaf = strrchr(p, '/'); size_t n = leaf ? (size_t)(leaf - p) : 0;
    if (n >= sizeof up) { errno = ENAMETOOLONG; return -1; }
    memcpy(up, p, n); up[n] = 0; if (!leaf) strcpy(up, "."); else if (!n) strcpy(up, "/");
    int d = openat(at, up, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC); if (d < 0) return -1;
    int r = fstatat(d, !leaf ? p : leaf[1] ? leaf + 1 : ".", st, AT_SYMLINK_NOFOLLOW), e = errno; close(d); errno = e; return r;
}
#define fstatat MSBDOldKernelStatAt
