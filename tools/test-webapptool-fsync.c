// Mac test only (test-webapptool.sh; 563): loaded into msbdwebapp by the flows that ask which files it flushes to the disk. Each fsync is written to
// $MSBDWA_FSYNC_LOG as "path <tab> file number <tab> change time in ns <tab> size", the file as it is at that moment; one whose path ends in
// $MSBDWA_FSYNC_FAIL fails with EIO, as on a broken disk.
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/param.h>
#include <sys/stat.h>
#include <unistd.h>
static int logged_fsync(int fd) {
    char path[MAXPATHLEN] = "";
    struct stat st;
    const char *log = getenv("MSBDWA_FSYNC_LOG"), *no = getenv("MSBDWA_FSYNC_FAIL");
    if (fcntl(fd, F_GETPATH, path) != 0 || fstat(fd, &st) != 0) return fsync(fd);
    size_t n = strlen(path), m = no ? strlen(no) : 0;
    if (m && n >= m && strcmp(path + n - m, no) == 0) { errno = EIO; return -1; }
    int r = fsync(fd);
    if (r == 0 && log) {
        char line[MAXPATHLEN + 80];
        int k = snprintf(line, sizeof line, "%s\t%llu\t%lld\t%lld\n", path, (unsigned long long)st.st_ino,
                         (long long)st.st_mtimespec.tv_sec * 1000000000LL + st.st_mtimespec.tv_nsec, (long long)st.st_size);
        int out = open(log, O_WRONLY | O_APPEND | O_CREAT, 0644);
        if (out >= 0) { if (write(out, line, (size_t)k) != k) r = -1; close(out); }
    }
    return r;
}
__attribute__((used)) static const struct { const void *a, *b; } kInterpose[] __attribute__((section("__DATA,__interpose"))) = { { (const void *)logged_fsync, (const void *)fsync } };
