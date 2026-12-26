// test-linkat.m -- links read and made in a held folder without readlinkat and symlinkat, which iPadOS 15 refuses SpringBoard (common/LinkAt.h), and the
// debug trigger that tries every new system call once (common/CallsTry.h): on a Mac all of them are allowed.
#import <Foundation/Foundation.h>
static void (*gStep)(void);
#define MSBD_LINK_STEP() (gStep ? gStep() : (void)0)
#include "../common/CallsTry.h"
static int bad, rows; static void Row(int ok, const char *w) { rows++; printf("%s  %s\n", ok ? "PASS" : "FAIL", w); if (!ok) bad++; }
static int Count(const char *d) { DIR *k = opendir(d); int n = 0; for (struct dirent *e; k && (e = readdir(k)); ) n += e->d_name[0] != '.'; if (k) closedir(k); return n; }
static BOOL Leads(const char *p, const char *to) { char b[PATH_MAX] = ""; ssize_t n = readlink(p, b, sizeof b - 1); return n == (ssize_t)strlen(to) && !strcmp(b, to); }
static int All(const char *d) { DIR *k = opendir(d); int n = 0; for (struct dirent *e; k && (e = readdir(k)); ) n += strcmp(e->d_name, ".") && strcmp(e->d_name, "..") && strcmp(e->d_name, ".fseventsd") && strcmp(e->d_name, ".Trashes"); if (k) closedir(k); return n; }
static void Swap(void) { rename("mine", "away"); symlink("theirs", "mine"); }
// (the held folder's place is taken by a link to a folder that has one of the same name ready: what is made by the path lands there)
static char gTrap[PATH_MAX];
static void Trap(void) {
    DIR *k = opendir("held"); for (struct dirent *e; k && (e = readdir(k)); ) if (!strncmp(e->d_name, ".msbd-link-", 11)) snprintf(gTrap, sizeof gTrap, "trap/%s", e->d_name);
    if (k) closedir(k);
    mkdir("trap", 0755); mkdir(gTrap, 0755); rename("held", "heldnow"); symlink("trap", "held");
}
int main(int argc, char **argv) { @autoreleasepool {
    if (argc < 2 || chdir(argv[1]) != 0) return 2;
    char b[PATH_MAX], own[PATH_MAX]; mkdir("own", 0700); realpath("own", own); mkdir("mine", 0755); mkdir("theirs", 0755); symlink("a/longer way", "mine/l"); symlink("private word", "theirs/l"); close(open("mine/f", O_CREAT | O_WRONLY, 0644));
    int up = open("mine", O_RDONLY | O_DIRECTORY);
    memset(b, 0, sizeof b); Row(MSBDLinkRead(up, "l", b, sizeof b) == 12 && !strcmp(b, "a/longer way"), "a link read");
    memset(b, 0, sizeof b); Row(MSBDLinkReadHeld(up, "l", b, sizeof b) == 12 && !strcmp(b, "a/longer way"), "  ... the second way: the same");
    Row(MSBDLinkReadHeld(up, "f", b, sizeof b) < 0 && errno == EINVAL, "a file is no link"); Row(MSBDLinkReadHeld(up, "nothing", b, sizeof b) < 0 && errno == ENOENT, "nothing there: said");
    gStep = Swap; ssize_t n = MSBDLinkReadHeld(up, "l", b, sizeof b); int k = errno; gStep = NULL;
    Row(n < 0 && k == EBUSY, "the folder swapped for a link in the middle: what stands there now is not taken for it");
    // (the folder is held: it is called "away" now, and "mine" leads to theirs)
    memset(b, 0, sizeof b); Row(MSBDLinkReadHeld(up, "l", b, sizeof b) == 12 && !strcmp(b, "a/longer way"), "swapped before: the held folder's own link is read");
    Row(MSBDLinkMakeOwn("to/here", up, "new", own) == 0 && Leads("away/new", "to/here") && Count("theirs") == 1, "a link made the second way: in the held folder, not where its name leads now");
    Row(MSBDLinkMake("to/here", up, "new1", own) == 0 && Leads("away/new1", "to/here"), "  ... and the first way");
    Row(MSBDLinkMakeOwn("else", up, "new", own) < 0 && errno == EEXIST && Leads("away/new", "to/here"), "a name that is taken: said, and what is there stays");
    Row(Count("own") == 0, "nothing is left in our own folder");
    int dev = open("/dev", O_RDONLY | O_DIRECTORY); Row(MSBDLinkMakeOwn("x", dev, "msbd-test", own) < 0, "a disk nothing can be made on: said, none is made"); close(dev);
    // another disk (argv[2]: one the test has made; none: the rows that need it are said to be left out)
    if (argc > 2) {
        int far = open(argv[2], O_RDONLY | O_DIRECTORY); char at[PATH_MAX]; snprintf(at, sizeof at, "%s/new", argv[2]); int had = All(argv[2]);
        Row(MSBDLinkMakeOwn("to/here", far, "new", own) == 0 && Leads(at, "to/here"), "a folder on another disk (a drive): the link is made there all the same, as up to 1.9.5.2");
        Row(All(argv[2]) == had + 1 && Count("own") == 0, "  ... and nothing else is left there, nor in our own folder");
        Row(MSBDLinkMakeOwn("else", far, "new", own) < 0 && errno == EEXIST && Leads(at, "to/here") && All(argv[2]) == had + 1, "  ... a name that is taken there: said, and what is there stays"); close(far);
    } else printf("      no other disk: three rows left out\n");
    mkdir("held", 0755); int hd = open("held", O_RDONLY | O_DIRECTORY);
    Row(MSBDLinkMakeBeside("to/here", hd, "one") == 0 && Leads("held/one", "to/here") && All("held") == 1, "made beside its place: there, and only it");
    Row(MSBDLinkMakeBeside("else", hd, "one") < 0 && errno == EEXIST && Leads("held/one", "to/here") && All("held") == 1, "  ... its name taken: said, and what is there stays");
    gStep = Trap; n = MSBDLinkMakeBeside("to/here", hd, "two"); k = errno; gStep = NULL;
    Row(n < 0 && k == EBUSY && access("heldnow/two", F_OK) != 0 && lstat("heldnow/two", &(struct stat){0}) != 0, "the folder swapped for a link in the middle: none is made in the held one"); Row(All(gTrap) == 0 && All("trap") == 1, "  ... and what landed elsewhere is taken away again"); close(hd);
    char lead[PATH_MAX]; snprintf(lead, sizeof lead, "%s/../lead", own); symlink("own", "lead");
    Row(MSBDLinkMakeOwn("x", up, "new2", lead) < 0 && access("away/new2", F_OK) != 0, "our own folder is a link: none is made"); Row(MSBDLinkMakeOwn("x", up, "new2", NULL) < 0, "no folder of our own: none is made");
    // the trigger
    mkdir("calls", 0700); NSMutableArray *said = [NSMutableArray array]; char calls[PATH_MAX]; realpath("calls", calls); int failed = MSBDCallsTry(@(calls), ^(NSString *l) { [said addObject:l]; });
    for (NSString *l in said) if ([l containsString:@"FAILED"]) printf("      %s\n", l.UTF8String);
    printf("      %d calls tried\n", (int)said.count - 1); Row(!failed && said.count > 55 && Count("calls") == 0, "fdo_calls: every call the code needs works here, and nothing is left");
    printf("test-linkat: %d rows, %d failed\n", rows, bad); return bad ? 1 : 0;
} }
