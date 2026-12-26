// test-webappcontainers.m -- iPad Storage's look for the web apps' containers (common/WebAppSizes.h, MSBDWAContainers), for test-webappcontainers.sh (656):
// root reads a file in each app's own container there, so what an app puts in its place is never followed, waited for or taken whole.
#import <Foundation/Foundation.h>
#ifndef WAS_H
#define WAS_H "../common/WebAppSizes.h"
#endif
#import WAS_H
static int fails;
static void Check(NSString *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; fflush(stdout); }
static NSString *gDir;
static NSString *Box(int n) { NSString *p = [gDir stringByAppendingPathComponent:[NSString stringWithFormat:@"00000000-0000-0000-0000-%012d", n]]; [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil]; return p; }
static NSString *Meta(NSString *box) { return [box stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]; }
static NSDictionary *Says(NSString *ident) { return @{ @"MCMMetadataIdentifier": ident, @"MCMMetadataUUID": @"x" }; }
int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        NSString *root = @(argv[1]); gDir = [root stringByAppendingPathComponent:@"Application"];
        NSString *A = @"local.webapp.0123456789abcdef", *B = @"local.webapp.0123456789abcdef.Helper", *C = @"local.webapp.fedcba9876543210";
        NSSet *want = [NSSet setWithObjects:A, B, C, nil];
        NSDictionary *(^look)(void) = ^NSDictionary *{ return MSBDWAContainers(root, @"Application", want); };
        NSString *a = Box(1), *a2 = Box(2), *b = Box(3), *other = Box(4), *none = Box(5);
        [Says(A) writeToFile:Meta(a) atomically:NO]; [Says(B) writeToFile:Meta(b) atomically:NO]; [Says(@"com.example.other") writeToFile:Meta(other) atomically:NO];
        [[NSPropertyListSerialization dataWithPropertyList:Says(A) format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] writeToFile:Meta(a2) atomically:NO];
        [@"no property list" writeToFile:Meta(none) atomically:NO encoding:NSUTF8StringEncoding error:nil]; Box(6);
        NSDictionary *f = look();
        Check(@"the web apps' containers are found, both kinds of property list, others left out", f.count == 2 && [[NSSet setWithArray:f[A]] isEqual:([NSSet setWithObjects:a, a2, nil])] && [f[B] isEqual:@[b]]);
        // what an app can put in its own container, or a program of mobile's beside them
        NSString *outside = [root stringByAppendingPathComponent:@"outside.plist"]; [Says(C) writeToFile:outside atomically:NO];
        NSString *l = Box(10); symlink(outside.fileSystemRepresentation, Meta(l).fileSystemRepresentation);
        Check(@"a link in place of the file: not followed", !look()[C]);
        unlink(Meta(l).fileSystemRepresentation);
        NSString *far = [root stringByAppendingPathComponent:@"far"]; [[NSFileManager defaultManager] createDirectoryAtPath:far withIntermediateDirectories:YES attributes:nil error:nil]; [Says(C) writeToFile:Meta(far) atomically:NO];
        NSString *lb = [gDir stringByAppendingPathComponent:@"00000000-0000-0000-0000-000000000011"]; symlink(far.fileSystemRepresentation, lb.fileSystemRepresentation);
        Check(@"a link in place of the container: not followed", !look()[C]);
        unlink(lb.fileSystemRepresentation);
        NSString *odd = [gDir stringByAppendingPathComponent:@"not a container"]; [[NSFileManager defaultManager] createDirectoryAtPath:odd withIntermediateDirectories:YES attributes:nil error:nil]; [Says(C) writeToFile:Meta(odd) atomically:NO];
        Check(@"a folder that is no container by its name: left out", !look()[C]);
        NSMutableDictionary *big = [Says(C) mutableCopy]; big[@"x"] = [@"" stringByPaddingToLength:1100000 withString:@"y" startingAtIndex:0]; [big writeToFile:Meta(l) atomically:NO];
        Check(@"a file of over 1 MB: not taken", !look()[C]);
        [Says(C) writeToFile:Meta(l) atomically:NO]; Check(@"the plain file there: found", [look()[C] isEqual:@[l]]);
        unlink(Meta(l).fileSystemRepresentation); mkfifo(Meta(l).fileSystemRepresentation, 0644);
        __block BOOL back = NO; dispatch_semaphore_t s = dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_global_queue(0, 0), ^{ NSDictionary *g = look(); back = g.count == 2 && !g[C]; dispatch_semaphore_signal(s); });
        Check(@"a FIFO in place of the file: not waited for, the others are found", dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC)) == 0 && back);
        printf(fails ? "test-webappcontainers: %d FAILED\n" : "test-webappcontainers: all rows pass\n", fails);
        fflush(stdout); _exit(fails ? 1 : 0);   // (a look that waits on the FIFO is left behind)
    }
}
