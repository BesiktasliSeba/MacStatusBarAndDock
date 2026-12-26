// HandInto.h -- a file handed to an app: a copy put into a folder of the app's own (Open With: Documents/Inbox; a drag, Share: tmp/msb-drop/<number>), and
// what is left there taken away again. What stands below the app's container is the app's to arrange: a link in the place of such a folder would have the
// copy land, or something removed, where it leads. So the way goes down one folder at a time, through the one above it and never through a link, and the
// copy is put there through the last one. Plain C; the Mac test is tools/test-handinto.sh. Used by MSBDNativeWindowFinder.m and Ext15Desktop.m.
#pragma once
#include <TargetConditionals.h>
#include <copyfile.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/clonefile.h>
#include <sys/stat.h>
#include <unistd.h>

// The folder root/sub, held open: a descriptor, or -1 and errno (ELOOP, ENOTDIR: a link, a file). make: what is missing below root is made.
static int MSBDWayInto(const char *root, const char *sub, int make) {
    int fd = open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); char way[PATH_MAX], *at = way, *one;
    if (fd < 0 || strlcpy(way, sub, sizeof way) >= sizeof way) { if (fd >= 0) { close(fd); errno = ENAMETOOLONG; } return -1; }
    while (fd >= 0 && (one = strsep(&at, "/"))) {
        if (!*one) continue;
        int in = -1, k = EINVAL;
        if (strcmp(one, ".") && strcmp(one, "..")) {
            const int how = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;
            in = openat(fd, one, how); k = errno;
            if (in < 0 && k == ENOENT && make && (mkdirat(fd, one, 0755) == 0 || errno == EEXIST)) { in = openat(fd, one, how); k = errno; }
        }
        close(fd); fd = in; errno = k;
    }
    return fd;
}
// What is handed over goes by its real path as it was when the user chose it: with a link on the way by now it is not that item any more.
static int MSBDHandReal(const char *real, char p[PATH_MAX]) {
    char jb[PATH_MAX]; const char *rest = real;
    if (!strncmp(real, "/var/jb/", 8) && realpath("/var/jb", jb)) rest = real + 7;   // (the jailbreak's files are spelled by their link)
#if TARGET_OS_OSX || TARGET_OS_MACCATALYST   // (the tests' own folder on a Mac)
    else if (!strncmp(real, "/tmp/", 5)) strlcpy(jb, "/private", sizeof jb);
#endif
    else strlcpy(jb, !strncmp(real, "/var/", 5) || !strncmp(real, "/etc/", 5) ? "/private" : "", sizeof jb);
    if (snprintf(p, PATH_MAX, "%s%s", jb, rest) >= PATH_MAX) { errno = ENAMETOOLONG; return -1; }
    return 0;
}
static int MSBDHandOpen(const char *real) {   // (a file; an alias is none)
    char p[PATH_MAX]; struct stat st; if (MSBDHandReal(real, p) != 0) return -1;
    int fd = open(p, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK | O_CLOEXEC);   // (O_NOFOLLOW beside it is an error)
    if (fd >= 0 && (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode))) { close(fd); errno = EINVAL; return -1; }
    return fd;
}
// A folder to hand over, all at once: an instant copy of it under its own name in `into`, which no app can reach, to be zipped there in peace.
// 0 or errno (ENOTDIR: an alias by now, or a file; EXDEV, ENOTSUP: another volume, where there is no such copy).
static int MSBDHandFolder(const char *real, int into) {
    char p[PATH_MAX], *leaf; struct stat st; if (MSBDHandReal(real, p) != 0) return errno;
    if (!(leaf = strrchr(p, '/')) || leaf == p || !leaf[1]) return EINVAL;
    *leaf++ = 0;
    int up = open(p, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC); if (up < 0) return errno;
    int k = clonefileat(up, leaf, into, leaf, CLONE_NOFOLLOW) == 0 ? 0 : errno;
    close(up);
    if (!k && (fstatat(into, leaf, &st, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISDIR(st.st_mode))) { unlinkat(into, leaf, 0); k = ENOTDIR; }
    return k;
}
// Into the folder under a name that is free there: 0 or errno. clone: an instant copy, on one volume only; else its bytes.
static int MSBDHandPut(int file, int folder, const char *name, int clone) {
    int err = 0;
    if (clone) { if (fclonefileat(file, folder, name, CLONE_NOFOLLOW) != 0) return errno; }   // (without it a link under that name is followed, and the file made where it leads)
    else {
        int out = openat(folder, name, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600); if (out < 0) return errno;
        if (lseek(file, 0, SEEK_SET) != 0 || fcopyfile(file, out, NULL, COPYFILE_ALL) != 0) err = errno ? errno : EIO;
        close(out);
        if (err) { unlinkat(folder, name, 0); return err; }
    }
    fchmodat(folder, name, 0644, AT_SYMLINK_NOFOLLOW);
    return 0;
}
// An item there and all that is in it, taken away: 0 or errno. A link goes itself; an app that nests its folders without end is left alone.
static int MSBDHandClear(int folder, const char *name, int level) {
    struct stat st; if (fstatat(folder, name, &st, AT_SYMLINK_NOFOLLOW) != 0) return errno;
    if (!S_ISDIR(st.st_mode)) return unlinkat(folder, name, 0) == 0 ? 0 : errno;
    int fd = level < 16 ? openat(folder, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) : (errno = ELOOP, -1); if (fd < 0) return errno;
    DIR *d = fdopendir(fd); if (!d) { int k = errno; close(fd); return k; }
    for (int again = 1, n = 0; again && n < 1000; n++) {   // (a folder read while its items go may leave some out; an app that keeps filling it is left alone)
        again = 0; rewinddir(d);
        for (struct dirent *e; (e = readdir(d)); ) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..") && MSBDHandClear(fd, e->d_name, level + 1) == 0) again = 1;
    }
    closedir(d);
    return unlinkat(folder, name, AT_REMOVEDIR) == 0 ? 0 : errno;
}
