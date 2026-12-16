// test-triggerdrops.m -- Mac test of the debug triggers' files (common/TriggerDrops.h, 289c): a new command in /tmp/macstatusbar-trigger is told
// by inode, nanosecond modification time and size (a rewrite within the same second runs too), and the drop folder runs each writer's file once,
// oldest first, skips dot files being written, forgets files that went, keeps to `max` a poll, and takes leftovers at the first poll as run.
#import <Foundation/Foundation.h>
#ifdef TD_HEADER   // (test-triggerdrops.sh: a made-to-fail copy of TriggerDrops.h)
#include TD_HEADER
#else
#include "../common/TriggerDrops.h"
#endif
#include <sys/time.h>

static int fails = 0, checks = 0;
static void ok(const char *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what); } }
static void put(NSString *path, NSString *text) { [text writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static void putAtomic(NSString *path, NSString *text) { [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
static void setTime(NSString *path, long sec, long nsec) {
    struct timespec ts[2] = { { sec, nsec }, { sec, nsec } };
    utimensat(AT_FDCWD, path.fileSystemRepresentation, ts, 0);
}
static NSArray<NSString *> *names(NSArray<NSString *> *paths) { NSMutableArray *o = [NSMutableArray array]; for (NSString *p in paths) [o addObject:p.lastPathComponent]; return o; }

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *root = argc > 1 ? @(argv[1]) : NSTemporaryDirectory();
        NSString *file = [root stringByAppendingPathComponent:@"macstatusbar-trigger"], *dir = [root stringByAppendingPathComponent:@"macstatusbar-trigger.d"];
        const long S = 1800000000;

        // the single file
        MSBDTriggerFileID last = { NO, 0, 0, 0, 0 };
        put(file, @"leftover\n");
        ok("first poll: a leftover file is taken as run", !MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, YES));
        ok("unchanged: nothing new", !MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        putAtomic(file, @"webunload_now\n"); setTime(file, S, 100);
        ok("a new command (written and renamed in): new", MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        ok("polled again: not new", !MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        put(file, @"webunload_now\n"); setTime(file, S, 200);   // (the same command again, in place, within the same second, same size)
        ok("the same second, written again in place: new (289c; was lost when compared by the second)", MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        putAtomic(file, @"webunload_now\n"); setTime(file, S, 200);   // (renamed in: a new inode, the very same time and size)
        ok("the very same time and size, but a new file: new", MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        put(file, @"webunload_pressure\n"); setTime(file, S, 200);   // (in place, the same time, another size)
        ok("the same time, another size: new", MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        [[NSFileManager defaultManager] removeItemAtPath:file error:nil];
        ok("gone: nothing to run", !MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));
        put(file, @"ncas\n");
        ok("back: new", MSBDTriggerFileIsNew(file.fileSystemRepresentation, &last, NO));

        // the drop folder
        NSMutableDictionary *run = [NSMutableDictionary dictionary];
        MSBDTriggerFileID dirID = { NO, 0, 0, 0, 0 };
        ok("no folder: nothing", MSBDTriggerDropsDue(dir, run, &dirID, YES, 16).count == 0);
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        put([dir stringByAppendingPathComponent:@"old-1"], @"leftover\n");
        ok("first poll: leftovers taken as run", MSBDTriggerDropsDue(dir, run, &dirID, YES, 16).count == 0 && run.count == 1);
        ok("quiet folder: nothing", MSBDTriggerDropsDue(dir, run, &dirID, NO, 16).count == 0);
        put([dir stringByAppendingPathComponent:@"laneB-1"], @"ncas\n"); setTime([dir stringByAppendingPathComponent:@"laneB-1"], S + 5, 0);
        put([dir stringByAppendingPathComponent:@"laneA-1"], @"webunload_now\n"); setTime([dir stringByAppendingPathComponent:@"laneA-1"], S + 5, 500);
        put([dir stringByAppendingPathComponent:@".laneA-2.tmp"], @"webunload_pressure\n");
        NSArray *due = names(MSBDTriggerDropsDue(dir, run, &dirID, NO, 16));
        ok("two writers in the same second: both run, oldest first; a dot file (being written) not", [due isEqual:@[@"laneB-1", @"laneA-1"]]);
        ok("run once: nothing more", MSBDTriggerDropsDue(dir, run, &dirID, NO, 16).count == 0);
        [[NSFileManager defaultManager] moveItemAtPath:[dir stringByAppendingPathComponent:@".laneA-2.tmp"] toPath:[dir stringByAppendingPathComponent:@"laneA-2"] error:nil];
        ok("renamed in: run", [names(MSBDTriggerDropsDue(dir, run, &dirID, NO, 16)) isEqual:@[@"laneA-2"]]);
        [[NSFileManager defaultManager] removeItemAtPath:[dir stringByAppendingPathComponent:@"laneB-1"] error:nil];
        ok("a file gone: forgotten", MSBDTriggerDropsDue(dir, run, &dirID, NO, 16).count == 0 && !run[@"laneB-1"]);
        put([dir stringByAppendingPathComponent:@"laneB-1"], @"ncas_state\n");
        ok("its name again, a new file: run", [names(MSBDTriggerDropsDue(dir, run, &dirID, NO, 16)) isEqual:@[@"laneB-1"]]);
        for (int i = 0; i < 20; i++) { NSString *p = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"burst-%02d", i]]; put(p, @"ncas\n"); setTime(p, S + 100 + i, 0); }
        NSArray *first = names(MSBDTriggerDropsDue(dir, run, &dirID, NO, 16)), *rest = names(MSBDTriggerDropsDue(dir, run, &dirID, NO, 16));
        ok("20 at once: 16 now, oldest first, the other 4 at the next poll", first.count == 16 && [first.firstObject isEqual:@"burst-00"] && [first.lastObject isEqual:@"burst-15"]
           && [rest isEqual:@[@"burst-16", @"burst-17", @"burst-18", @"burst-19"]]);
        ok("then quiet", MSBDTriggerDropsDue(dir, run, &dirID, NO, 16).count == 0);
        [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];
        ok("folder gone: nothing, all forgotten", MSBDTriggerDropsDue(dir, run, &dirID, NO, 16).count == 0 && run.count == 0);

        printf("test-triggerdrops: %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
