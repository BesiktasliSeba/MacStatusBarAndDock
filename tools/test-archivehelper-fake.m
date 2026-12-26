// test-archivehelper-fake.m -- see test-archivehelper.sh: a stand-in for msbdarchive that misbehaves as FAKE says.
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <spawn.h>
#include <sys/wait.h>
#include "../common/ArchiveFrames.h"
int main(int c, char **v) { @autoreleasepool {
    const char *how = getenv("FAKE") ?: ""; if (c < 2) return 1;
    if (strcmp(how, "becomes") && fork()) return 0;   // (as the real one: the first returns at once)
    struct sockaddr_un a; MSBDArchSocketAt(getenv("MSBD_ARCH_FOLDER"), v[1], &a); int s = socket(AF_UNIX, SOCK_STREAM, 0); signal(SIGPIPE, SIG_IGN); alarm(40);
    if (connect(s, (struct sockaddr *)&a, sizeof a)) return 2;
    if (!strcmp(how, "becomes")) {
        pid_t kid = fork(); if (!kid) { sleep(3); MSBDArchSend(s, @{ @"child": @(getpid()) }); sleep(30); _exit(0); }
        posix_spawnattr_t at; posix_spawnattr_init(&at); posix_spawnattr_setflags(&at, POSIX_SPAWN_SETEXEC | POSIX_SPAWN_START_SUSPENDED); char *av[] = { "msbdarchive", NULL }, *none[] = { NULL };
        posix_spawn(NULL, getenv("FAKE_REAL"), NULL, &at, av, none); return 3;
    }
    MSBDArchSend(s, @{ @"ev": @"hello", @"id": @(v[1]) }); if (!MSBDArchReceive(s)) return 4;
    NSArray *good = @[ @0, @"good", @0, @1, @2, @0 ];
    if (!strcmp(how, "rows")) {
        MSBDArchSend(s, @{ @"ev": @"entries", @"e": @[ @7, @"no row", @{}, @[], @[ @0, @5, @0, @1, @2, @0 ], @[ @0, @"x", @0, @1, @2 ], @[ @"0", @"x", @0, @1, @2, @0 ], @[ @0, [@"" stringByPaddingToLength:5000 withString:@"x" startingAtIndex:0], @0, @1, @2, @0 ], good ] });
        MSBDArchSend(s, @{ @"ev": @"entries", @"e": @"no list" }); MSBDArchSend(s, @{ @"ev": @"end", @"code": @0 });
    } else if (!strcmp(how, "flood")) { NSMutableArray *m = [NSMutableArray array]; for (int i = 0; i < 1000; i++) [m addObject:good]; while (MSBDArchSend(s, @{ @"ev": @"entries", @"e": m })) ; }
    else { NSData *d = [NSPropertyListSerialization dataWithPropertyList:@{ @"ev": @"end", @"code": @0 } format:NSPropertyListXMLFormat_v1_0 options:0 error:nil]; uint32_t n = (uint32_t)d.length; MSBDArchAll(s, &n, 4, YES); MSBDArchAll(s, (void *)d.bytes, n, YES); }
    sleep(1); return 0;
} }
