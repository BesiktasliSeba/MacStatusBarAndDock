// test-handinto.c -- common/HandInto.h: a copy put into an app's own folder and taken away again, with links in every place the app could put one.
#include "../common/HandInto.h"
#include <sys/xattr.h>
static int gPass, gFail;
static void Row(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (ok) gPass++; else gFail++; }
static void Put(const char *p, const char *t) { int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0600); (void)!write(fd, t, strlen(t)); close(fd); }
static int Is(const char *p, const char *t) { char b[64] = ""; int fd = open(p, O_RDONLY); if (fd < 0) return 0; ssize_t n = read(fd, b, 63); close(fd); return n == (ssize_t)strlen(t) && !strcmp(b, t); }
static int There(const char *p) { struct stat st; return lstat(p, &st) == 0; }
static int In(const char *p) { int n = 0; DIR *d = opendir(p); if (!d) return -1; for (struct dirent *e; (e = readdir(d)); ) if (e->d_name[0] != '.') n++; closedir(d); return n; }
int main(int argc, char **argv) {
    char w[PATH_MAX]; if (argc < 2 || chdir(argv[1]) || !realpath(".", w)) return 2;
    mkdir("app", 0755); mkdir("app/tmp", 0755); mkdir("out", 0755); mkdir("mine", 0755); Put("mine/a.txt", "mine"); setxattr("mine/a.txt", "x.tag", "1", 1, 0, 0);
    char src[PATH_MAX + 32]; snprintf(src, sizeof src, "%s/mine/a.txt", w);
    int way = MSBDWayInto("app", "tmp/msb-drop/7", 1), file = MSBDHandOpen(src); char v[4] = ""; struct stat st = { 0 };
    Row(way >= 0 && file >= 0 && MSBDHandPut(file, way, "a.txt", 1) == 0 && Is("app/tmp/msb-drop/7/a.txt", "mine"), "a file handed over: an instant copy in the app's folder, which is made");
    stat("app/tmp/msb-drop/7/a.txt", &st); Row((st.st_mode & 0777) == 0644 && getxattr("app/tmp/msb-drop/7/a.txt", "x.tag", v, 3, 0, 0) == 1, "  ... the app may read it, and it has its tags");
    Row(MSBDHandPut(file, way, "b.txt", 0) == 0 && Is("app/tmp/msb-drop/7/b.txt", "mine"), "  ... and a real copy, as from a drive");
    Put("app/tmp/msb-drop/7/c.txt", "theirs"); Row(MSBDHandPut(file, way, "c.txt", 1) == EEXIST && MSBDHandPut(file, way, "c.txt", 0) == EEXIST && Is("app/tmp/msb-drop/7/c.txt", "theirs"), "never over what is there");
    symlink("../../../../out/new.txt", "app/tmp/msb-drop/7/d.txt"); Row(MSBDHandPut(file, way, "d.txt", 1) != 0 && MSBDHandPut(file, way, "d.txt", 0) != 0 && In("out") == 0, "a link under the file's own name: nothing is made where it leads");
    if (lstat("/etc", &st) == 0 && S_ISLNK(st.st_mode) && access("/etc/hosts", R_OK) == 0) {   // (not so in every closed test place)
        int etc = MSBDHandOpen("/etc/hosts"), var = MSBDHandOpen("/etc/nothing here"); Row(etc >= 0 && var < 0, "a file of the system's in /etc, which is a link itself"); if (etc >= 0) close(etc);
    } else printf("SKIP  /etc is no link here, or has no hosts\n");
    // the folder's place: a link at every step of the way
    static const char *const at[] = { "app/tmp/msb-drop/7", "app/tmp/msb-drop", "app/tmp" }, *const to[] = { "../../../out", "../../out", "../out" };
    mkdir("out/7", 0755); mkdir("out/msb-drop", 0755); mkdir("out/msb-drop/7", 0755); Put("out/7/keep", "k"); Put("out/msb-drop/7/keep", "k"); Put("out/keep", "k");
    for (int i = 0; i < 3; i++) {
        char away[64]; snprintf(away, sizeof away, "app/away%d", i); rename(at[i], away); symlink(to[i], at[i]); errno = 0;
        int bad = MSBDWayInto("app", "tmp/msb-drop/7", 1), k = errno; char what[128]; snprintf(what, sizeof what, "%s is a link: no way in", at[i]); Row(bad < 0 && (k == ELOOP || k == ENOTDIR), what); if (bad >= 0) { MSBDHandPut(file, bad, "lost.txt", 1); close(bad); }
        int up = MSBDWayInto("app", i == 2 ? "." : i ? "tmp" : "tmp/msb-drop", 0); (void)up; if (up >= 0) close(up);
        snprintf(what, sizeof what, "  ... held before: the copy is in the app's own folder"); char n[16]; snprintf(n, sizeof n, "held%d", i); Row(MSBDHandPut(file, way, n, 1) == 0 && In("out") == 3 && In("out/7") == 1 && In("out/msb-drop/7") == 1, what);
        unlink(at[i]); rename(away, at[i]);
    }
    Row(MSBDWayInto("app", "tmp/../../out", 1) < 0 && MSBDWayInto("app", "tmp/./x", 1) < 0, "no \"..\" and no \".\" on the way");
    symlink("app", "applink"); Row(MSBDWayInto("applink", "tmp", 0) < 0 && MSBDWayInto("app", "nothing/here", 0) < 0 && !There("app/nothing"), "the container itself is no link; only what is asked for is made");
    // what is handed over is the file that was chosen
    rename("mine", "mine.away"); symlink("out", "mine"); Put("out/a.txt", "private"); int other = MSBDHandOpen(src); Row(other < 0, "its folder swapped for a link: not opened"); if (other >= 0) close(other);
    unlink("mine"); rename("mine.away", "mine"); symlink("../out/a.txt", "mine/l"); mkfifo("mine/p", 0600); snprintf(src, sizeof src, "%s/mine/l", w); int l = MSBDHandOpen(src); snprintf(src, sizeof src, "%s/mine/p", w); alarm(5); int p = MSBDHandOpen(src); alarm(0);
    Row(l < 0 && p < 0, "a link by now, or a pipe: not opened, and nobody waits");
    // a folder: an instant copy of our own
    mkdir("into", 0755); mkdir("mine/F", 0755); mkdir("mine/F/sub", 0755); Put("mine/F/sub/z", "zz"); symlink("../../out/keep", "mine/F/inside"); int into = open("into", O_RDONLY | O_DIRECTORY);
    snprintf(src, sizeof src, "%s/mine/F", w); struct stat ls = { 0 }; Row(MSBDHandFolder(src, into) == 0 && Is("into/F/sub/z", "zz") && lstat("into/F/inside", &ls) == 0 && S_ISLNK(ls.st_mode), "a folder to zip: a copy of our own, the links in it stay links");
    Put("mine/F/sub/z", "other"); Row(Is("into/F/sub/z", "zz"), "  ... what happens to the folder later is not in it"); MSBDHandClear(into, "F", 0);
    rename("mine/F", "mine/G"); symlink("../out", "mine/F"); int k1 = MSBDHandFolder(src, into); Row(k1 != 0 && !There("into/F"), "  ... a link in its place by now: said, nothing copied"); unlink("mine/F"); rename("mine/G", "mine/F"); if (!k1) unlink("into/F");
    rename("mine", "mine.away"); symlink("out", "mine"); mkdir("out/F", 0755); int k2 = MSBDHandFolder(src, into); Row(k2 != 0 && !There("into/F"), "  ... its folder a link by now: said, nothing copied"); unlink("mine"); rename("mine.away", "mine"); rmdir("out/F");
    snprintf(src, sizeof src, "%s/mine/a.txt", w); Row(MSBDHandFolder(src, into) == ENOTDIR && In("into") == (k2 ? 0 : 1), "  ... a file is no folder"); close(into);
    // taken away again
    mkdir("app/tmp/msb-drop/7/sub", 0755); Put("app/tmp/msb-drop/7/sub/x", "x"); symlink("../../../../out", "app/tmp/msb-drop/7/linked"); for (int i = 0; i < 300; i++) { char n[64]; snprintf(n, sizeof n, "app/tmp/msb-drop/7/f%d", i); Put(n, "f"); }
    int all = MSBDWayInto("app", "tmp/msb-drop", 0); Row(MSBDHandClear(all, "7", 0) == 0 && !There("app/tmp/msb-drop/7") && Is("out/keep", "k") && Is("out/7/keep", "k"), "cleared: 300 files, a folder and a link in it; what the link leads to stays");
    symlink("../../../out/7", "app/tmp/msb-drop/7"); Row(MSBDHandClear(all, "7", 0) == 0 && !There("app/tmp/msb-drop/7") && Is("out/7/keep", "k"), "a link in the place of the folder: the link goes, what it leads to stays");
    int deep = all, first = -1; for (int i = 0; i < 40; i++) { mkdirat(deep, "d", 0755); int in = openat(deep, "d", O_RDONLY | O_DIRECTORY); if (i) close(deep); else first = in; deep = in; } (void)first; close(deep);
    Row(MSBDHandClear(all, "d", 0) != 0 && There("app/tmp/msb-drop/d"), "folders without end: left alone"); close(all);
    printf("test-handinto: %d rows, %d failed\n", gPass + gFail, gFail); return gFail ? 1 : 0;
}
