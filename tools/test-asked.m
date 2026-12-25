// test-asked.m: how the root helper is asked (common/Asked.h, SSHSwitch.h's MSBDSSHAsk and the helper's own reader, Asked and SSHWanted cut out of
// macsettings/sshtoggled/main.m), the place moved into a stand-in folder by test-asked.sh. Returns the number of rows that failed.
#import <Foundation/Foundation.h>
#include <notify.h>
#include <signal.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <unistd.h>
static NSMutableDictionary *gPrefs; static NSMutableArray *gSaid;
static CFPropertyListRef TCopy(CFStringRef k) { id v = gPrefs[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
static void TSet(CFStringRef k, CFPropertyListRef v) { gPrefs[(__bridge NSString *)k] = (__bridge id)v; [gSaid addObject:[@"settings " stringByAppendingString:(__bridge NSString *)k]]; }
static BOOL Standing(void);
static uint32_t TPost(const char *n) { [gSaid addObject:[NSString stringWithFormat:@"%s, the wish %s", n, Standing() ? "there" : "missing"]]; return 0; }
#define CFPreferencesSynchronize(d, u, h) ((void)(d), true)
#define CFPreferencesCopyValue(k, d, u, h) TCopy(k)
#define CFPreferencesSetValue(k, v, d, u, h) TSet(k, v)
#define notify_post(n) TPost(n)
#include "SSHSwitch.h"
static BOOL Standing(void) { return MSBDAskedWaiting(kMSBDAskSSH); }
#define kMSBDEjectDomain "msbd.test"
static BOOL AsMobile(BOOL (^work)(void));
#include "taken.h"
static BOOL AsMobile(BOOL (^work)(void)) { return work(); }
static int bad;
#define ROW(ok, ...) do { int ok_ = (ok); printf("%s  ", ok_ ? "PASS" : "FAIL"); printf(__VA_ARGS__); printf("\n"); bad += !ok_; } while (0)
static NSArray *in(void) { return [[NSFileManager defaultManager] contentsOfDirectoryAtPath:@kMSBDAskedDir error:nil] ?: @[]; }
static int put(NSDictionary *d) { return MSBDAskedPut("eject", (__bridge CFDictionaryRef)d); }
static NSDictionary *take(uid_t who) { return CFBridgingRelease(MSBDAskedTake("eject", who)); }
#define P kMSBDAskedDir "/eject"
static double now(void) { return [[NSDate date] timeIntervalSince1970]; }
static int wish(NSDictionary *d) { return MSBDAskedSSHWish((__bridge CFDictionaryRef)d, 1000.0); }
int main(void) { @autoreleasepool {
    gPrefs = [NSMutableDictionary dictionary]; gSaid = [NSMutableArray array]; uid_t me = getuid(); struct stat st, sd; signal(SIGXFSZ, SIG_IGN); alarm(60);
    NSFileManager *fm = [NSFileManager defaultManager]; NSString *other = [@kMSBDAskedParent stringByDeletingLastPathComponent];
    NSDictionary *q = @{@"id": @"a", @"volume": @"/x", @"at": @12.5}, *q2 = @{@"id": @"b", @"volume": @"/y", @"at": @13};
    ROW(!MSBDAskedWaiting("eject") && !take(me), "nobody asked: nothing there");
    ROW(put(q) && stat(kMSBDAskedDir, &sd) == 0 && (sd.st_mode & 07777) == 0700 && lstat(P, &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & 07777) == 0600 && in().count == 1, "asked: one file, the folder made, both the user's alone (%o, %o)", sd.st_mode & 07777, st.st_mode & 07777);
    ROW(MSBDAskedWaiting("eject") && !MSBDAskedWaiting("webapp"), "it waits in its own place");
    NSDictionary *got = take(me); ROW([got isEqual:q] && !MSBDAskedWaiting("eject") && in().count == 0, "the helper reads it as it was asked, and it is gone");
    ROW(!take(me), "the same post again: nothing to act on");
    put(q); put(q2); ROW([take(me) isEqual:q2] && in().count == 0, "asked twice before the helper looked: the last one");
    ROW(put(q) && !take(me + 1) && in().count == 0, "a file that is not the user's: not read, gone");
    NSString *secret = [other stringByAppendingPathComponent:@"secret"]; [[NSPropertyListSerialization dataWithPropertyList:q format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] writeToFile:secret atomically:NO];
    symlink(secret.fileSystemRepresentation, P); ROW(!take(me) && in().count == 0 && [fm fileExistsAtPath:secret], "a link in its place: not followed, gone, what it named untouched");
    link(secret.fileSystemRepresentation, P); ROW(!take(me) && in().count == 0 && [fm fileExistsAtPath:secret], "a second name of another file: not read, gone, the file untouched");
    mkfifo(P, 0600); double from = CFAbsoluteTimeGetCurrent(); got = take(me); ROW(!got && CFAbsoluteTimeGetCurrent() - from < 1 && in().count == 0, "a pipe in its place holds nobody up");
    [[NSMutableData dataWithLength:kMSBDAskedMax + 1] writeToFile:@P atomically:NO]; BOOL big = !take(me); [NSData.data writeToFile:@P atomically:NO]; BOOL none = !take(me);
    [@"no list" writeToFile:@P atomically:NO encoding:NSUTF8StringEncoding error:nil]; BOOL odd = !take(me); [@[@1] writeToFile:@P atomically:NO]; ROW(big && none && odd && !take(me) && in().count == 0, "too large, empty, no property list, no dictionary: refused, gone");
    ROW(!put(@{@"id": [@"" stringByPaddingToLength:kMSBDAskedMax withString:@"x" startingAtIndex:0]}) && in().count == 0, "a question too large is not put there");
    struct rlimit full, small; getrlimit(RLIMIT_FSIZE, &full); small = full; small.rlim_cur = 10; put(q); setrlimit(RLIMIT_FSIZE, &small); int two = put(q2); setrlimit(RLIMIT_FSIZE, &full);
    ROW(!two && in().count == 1 && [take(me) isEqual:q], "no room: said so, the one before stays whole, no half file");
    put(q); MSBDAskedTakeBack("eject", CFSTR("b")); BOOL left = MSBDAskedWaiting("eject"); MSBDAskedTakeBack("eject", CFSTR("a")); ROW(left && !MSBDAskedWaiting("eject"), "no answer came: taken back, never another one's");
    // SSH
    ROW(wish(@{@"on": @YES, @"at": @990}) == 1 && wish(@{@"on": @NO, @"at": @1000}) == 0 && wish(@{@"on": @YES, @"at": @1004}) == 1, "SSH's wish: on, off");
    ROW(wish(nil) == -1 && wish(@{@"on": @YES}) == -1 && wish(@{@"at": @1000}) == -1 && wish(@{@"on": @1, @"at": @1000}) == -1 && wish(@{@"on": @YES, @"at": @"1000"}) == -1, "none, or not one of ours: nothing is switched");
    ROW(wish(@{@"on": @YES, @"at": @939}) == -1 && wish(@{@"on": @YES, @"at": @1006}) == -1 && wish(@{@"on": @YES, @"at": @(NAN)}) == -1, "older than a minute, or from the future: nothing is switched");
    [gSaid removeAllObjects]; MSBDSSHAsk(1); ROW(gSaid.count == 2 && [gSaid.lastObject isEqual:@kMSBDSSHAskNote ", the wish there"] && [gPrefs[@"sshWanted"] isEqual:@YES], "a switch: the wish put there first, then the post; the setting still written for a version before");
    ROW(SSHWanted() == 1 && SSHWanted() == -1, "the helper acts on it once"); gPrefs[@"sshWanted"] = @YES; ROW(SSHWanted() == -1, "the setting alone switches nothing"); MSBDSSHAsk(0); ROW(SSHWanted() == 0, "and off");
    [gSaid removeAllObjects]; [gPrefs removeAllObjects]; setrlimit(RLIMIT_FSIZE, &small); MSBDSSHAsk(1); setrlimit(RLIMIT_FSIZE, &full);
    BOOL posted = NO; for (NSString *s in gSaid) posted |= [s hasPrefix:@kMSBDSSHAskNote]; ROW(!posted && !Standing() && in().count == 0, "a wish that can't be put there: the helper is not asked");
    // the helper's reader with one asked by the version before
    BOOL old = YES; put(q); gPrefs[@"ejectRequest"] = q2; got = Asked("eject", CFSTR("ejectRequest"), &old); ROW([got isEqual:q] && !old, "the helper: the place first");
    got = Asked("eject", CFSTR("ejectRequest"), &old); ROW([got isEqual:q2] && old && !gPrefs[@"ejectRequest"], "one of the version before: taken away, and known as that");
    ROW(!Asked("eject", CFSTR("ejectRequest"), &old) && !old, "then nothing more"); (void)now;
    printf("%d row(s) failed\n", bad); return bad;
} }
