// ArchiveChannel.h -- Finder's end of the way to msbdarchive (common/ArchiveRule.h, ArchiveFrames.h): one MSBDArchJob is one archive listed, unpacked or
// made. Foundation only: the Mac test (tools/test-archivehelper.sh) runs this very code against the real helper. All blocks come on the main queue.
#pragma once
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <notify.h>
#include <signal.h>
#include <sys/stat.h>
#include "../common/ArchiveFrames.h"
#include "../common/Asked.h"
#include "../common/DriveEject.h"

@interface MSBDArchJob : NSObject
@property (copy) void (^progress)(unsigned long long done, unsigned long long total, NSUInteger items, NSString *name);   // (total 0: not known)
@property (copy) void (^entries)(NSArray<NSArray *> *rows);                                                               // ([index, name, kind, size, date, locked])
@property (copy) void (^password)(BOOL again, void (^answer)(NSString *));                                                // (nil: cancelled)
@property (copy) void (^big)(unsigned long long unpacked, unsigned long long packed, NSUInteger items, void (^answer)(BOOL));
@property (copy) void (^ended)(int code, NSString *detail, NSDictionary *end);                                            // (always, once)
@property (readonly) BOOL cancelled;
@property (readonly) NSString *rid;   // (names its folder: MSBDArchFolder()/<rid>, or on a drive .msbd-expand-<rid>. Alive until letGo)
- (instancetype)initWithJob:(NSDictionary *)job;   // (its "stage" and "out" may be set before start: -set:to:)
- (void)set:(NSString *)key to:(id)value;
- (void)whenEnded:(void (^)(int code, NSString *detail, NSDictionary *end))block;   // (ended; it may hold the job: it is let go once it has run)
- (void)start;
- (void)letGo;        // (its folder is no longer needed: after ended, once what was unpacked is in its place)
- (void)cancel;       // (ended follows: at once when the helper listens, within 3 s when it does not)
- (void)stopWithin:(double)seconds;   // (SpringBoard goes in a moment: cancelled, and waited for on this thread -- never the main one's queue, which ended needs. After it nothing of the helper's writes any more)
@end

#ifndef MSBD_ARCH_TEST
#define MSBD_ARCH_FROM_ROOT YES   // (only the one the root helper started hears a job)
static NSString *MSBDArchFolder(void) { return @kMSBDArchiveFolder; }
static const char *MSBDArchHelper(void) { return kMSBDArchiveHelperPath; }
// Asks the root helper to start msbdarchive for this id. NO: that helper is not there.
static BOOL MSBDArchAsk(NSString *rid) {
    if (!MSBDEjectHelperRunning()) return NO;
    NSDictionary *req = @{ @"id": rid, @"at": @(NSDate.date.timeIntervalSince1970) };
    if (!MSBDAskedPut(kMSBDAskArchive, (__bridge CFDictionaryRef)req)) return NO;
    notify_post(kMSBDArchiveRequestName);
    return YES;
}
static void MSBDArchAskNoMore(NSString *rid) { MSBDAskedTakeBack(kMSBDAskArchive, (__bridge CFStringRef)rid); }   // (nobody came)
#else   // (the Mac tests give their own; there is no root in them)
#define MSBD_ARCH_FROM_ROOT NO
extern NSString *MSBDArchFolder(void);
extern const char *MSBDArchHelper(void);
extern BOOL MSBDArchAsk(NSString *rid);
extern void MSBDArchAskNoMore(NSString *rid);
#endif
#ifndef MSBD_ARCH_WAIT
#define MSBD_ARCH_WAIT 12   // (seconds for the helper to come)
#endif
static NSString *MSBDArchNewID(void) {
    uint8_t b[16]; arc4random_buf(b, sizeof b); NSMutableString *s = [NSMutableString string];
    for (int i = 0; i < 16; i++) [s appendFormat:@"%02x", b[i]];
    return s;
}
// Our folder in Caches: mobile's alone. Made again when it is anything else than that.
static BOOL MSBDArchReady(void) {
    const char *p = MSBDArchFolder().fileSystemRepresentation; struct stat st;
    if (lstat(p, &st) == 0 && !S_ISDIR(st.st_mode) && st.st_uid == geteuid()) unlink(p);
    if (lstat(p, &st) != 0) { if (mkdir(p, 0700) != 0 && errno != EEXIST) return NO; if (lstat(p, &st) != 0) return NO; }
    if (!S_ISDIR(st.st_mode) || st.st_uid != geteuid()) return NO;
    return (st.st_mode & 0777) == 0700 || chmod(p, 0700) == 0;
}
static NSMutableSet<NSString *> *gArchLive;   // (ids of jobs that run, under @synchronized: their files are not leftovers)
// What a SpringBoard that ended in the middle left behind: sockets and half unpacked folders of jobs that no longer run.
static BOOL MSBDArchIsLive(NSString *rid) { @synchronized (NSFileManager.class) { return [gArchLive containsObject:rid]; } }
static void MSBDArchSweep(void) {
    NSFileManager *fm = NSFileManager.defaultManager; NSString *dir = MSBDArchFolder();
    for (NSString *n in [fm contentsOfDirectoryAtPath:dir error:nil]) {
        BOOL live = NO;
        @synchronized (NSFileManager.class) { for (NSString *i in gArchLive) if ([n hasPrefix:[i substringToIndex:16]]) live = YES; }
        if (!live) [fm removeItemAtPath:[dir stringByAppendingPathComponent:n] error:nil];
    }
}

@implementation MSBDArchJob { NSDictionary *_job; NSString *_rid; int _fd; pid_t _pid; _Atomic BOOL _cancel, _done; NSObject *_lock, *_out; NSString *_note; }
- (instancetype)initWithJob:(NSDictionary *)job { if ((self = [super init])) { _job = [job copy]; _fd = -1; _lock = [NSObject new]; _out = [NSObject new]; _rid = MSBDArchNewID(); @synchronized (NSFileManager.class) { if (!gArchLive) gArchLive = [NSMutableSet set]; [gArchLive addObject:_rid]; } } return self; }
- (void)set:(NSString *)key to:(id)value { NSMutableDictionary *d = [_job mutableCopy]; d[key] = value; _job = d; }
- (void)letGo { @synchronized (NSFileManager.class) { [gArchLive removeObject:_rid]; } }
- (NSString *)rid { return _rid; }
- (void)whenEnded:(void (^)(int, NSString *, NSDictionary *))block { self.ended = block; }
- (BOOL)cancelled { return _cancel; }
- (void)start {
    static dispatch_queue_t one; static dispatch_once_t t;
    dispatch_once(&t, ^{ one = dispatch_queue_create("msbd.finder.archive.start", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0)); });
    // (the way to it one at a time: there is one place for the request. The work itself runs beside each other)
    dispatch_async(one, ^{ @autoreleasepool {
        static BOOL swept; if (!swept && MSBDArchReady()) { swept = YES; MSBDArchSweep(); }
        int why = [self connect];
        if (why) { [self finish:why detail:_note end:nil]; return; }
        NSThread *th = [[NSThread alloc] initWithTarget:self selector:@selector(run) object:nil]; th.name = @"msbd.finder.archive"; th.qualityOfService = NSQualityOfServiceUserInitiated; [th start];
    } });
}
- (int)connect {   // (0: the helper is on the line and has its job)
    if (_cancel) return MSBD_ARCH_CANCELLED;
    struct sockaddr_un a; if (!MSBDArchReady() || !MSBDArchSocketAt(MSBDArchFolder().fileSystemRepresentation, _rid.UTF8String, &a)) return MSBD_ARCH_WRITE;
    int l = socket(AF_UNIX, SOCK_STREAM, 0); if (l < 0) return MSBD_ARCH_WRITE;
    fcntl(l, F_SETFD, FD_CLOEXEC); fcntl(l, F_SETFL, O_NONBLOCK); unlink(a.sun_path);   // (looked at every 20 ms: iPadOS 15 refuses SpringBoard poll)
    if (bind(l, (struct sockaddr *)&a, sizeof a) != 0 || chmod(a.sun_path, 0600) != 0 || listen(l, 2) != 0) { close(l); unlink(a.sun_path); return MSBD_ARCH_WRITE; }
    int fd = -1, came = 0; NSDictionary *hello = nil; BOOL asked = MSBDArchAsk(_rid);
    if (asked) for (CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + MSBD_ARCH_WAIT; fd < 0 && !_cancel && CFAbsoluteTimeGetCurrent() < until; ) {
        int c = accept(l, NULL, NULL); if (c < 0) { usleep(20000); continue; }
        came++; fcntl(c, F_SETFL, 0);   // (it has the listener's flag: its messages are waited for)
        uid_t u = (uid_t)-1; gid_t g; pid_t pid = 0; struct timeval lim = { 5, 0 };
        fcntl(c, F_SETFD, FD_CLOEXEC); setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &lim, sizeof lim); int on = 1; setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on);
        if (getpeereid(c, &u, &g) == 0 && u == geteuid() && MSBDArchPeerIs(c, MSBDArchHelper(), MSBD_ARCH_FROM_ROOT, &pid) && [(hello = MSBDArchReceive(c))[@"id"] isEqual:_rid]) {
            struct timeval never = { 0, 0 }; setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &never, sizeof never); fd = c; _pid = pid;
        } else close(c);
    }
    close(l); unlink(a.sun_path);
    if (fd < 0) { _note = !asked ? @"not asked, the root helper isn't there" : came ? @"one came, and one end or the other did not take it" : @"asked, nobody came"; MSBDArchAskNoMore(_rid); return _cancel ? MSBD_ARCH_CANCELLED : MSBD_ARCH_NOHELPER; }
    @synchronized (_lock) { _fd = fd; }
    if (!MSBDArchSend(fd, _job)) { [self hangUp]; return MSBD_ARCH_GONE; }
    _job = nil;   // (a password in it is not kept)
    if (_cancel) [self cancel];
    return 0;
}
- (void)hangUp { @synchronized (_lock) { if (_fd >= 0) close(_fd); _fd = -1; } }
// (a helper that stands still reads nothing, and a write can wait for it for ever: never while _lock is held, which ending it needs. One at a time)
- (void)say:(NSDictionary *)m {
    @synchronized (_out) {
        int fd; @synchronized (_lock) { fd = _fd >= 0 ? fcntl(_fd, F_DUPFD_CLOEXEC, 0) : -1; }
        if (fd >= 0) { MSBDArchSend(fd, m); close(fd); }
    }
}
- (void)cancel {
    _cancel = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [self say:@{ @"cancel": @1 }]; });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        // (while its end of the line is open the process is still that one: its number can't have gone to another)
        @synchronized (self->_lock) { if (self->_fd >= 0 && !self->_done && self->_pid > 1) { kill(self->_pid, SIGKILL); shutdown(self->_fd, SHUT_RDWR); } }
    });
}
- (void)stopWithin:(double)seconds {
    [self cancel];
    for (CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + seconds; !_done && CFAbsoluteTimeGetCurrent() < until; ) usleep(20000);
    @synchronized (_lock) { if (_fd >= 0 && !_done && _pid > 1) { kill(_pid, SIGKILL); shutdown(_fd, SHUT_RDWR); } }   // (as -cancel's last step, sooner)
}
- (void)run {
    int fd = _fd; NSDictionary *end = nil; NSUInteger rows = 0, letters = 0;
    for (;;) @autoreleasepool {
        NSDictionary *m = MSBDArchReceive(fd); if (!m) break;
        NSString *ev = MSBDArchGet(m, @"ev", NSString.class);
        if ([ev isEqualToString:@"end"]) { end = m; break; }
        #define NUM(k) [MSBDArchGet(m, k, NSNumber.class) unsignedLongLongValue]
        if ([ev isEqualToString:@"prog"]) { unsigned long long d = NUM(@"done"), t = NUM(@"total"), n = NUM(@"n"); NSString *name = MSBDArchGet(m, @"name", NSString.class); dispatch_async(dispatch_get_main_queue(), ^{ if (self.progress && !self->_done) self.progress(d, t, (NSUInteger)n, name); }); }
        else if ([ev isEqualToString:@"entries"]) {
            NSArray *e = MSBDArchRows(m[@"e"]);
            for (NSArray *r in e) letters += [r[1] length];
            if ((rows += e.count) > MSBD_ARCH_SHOWN || letters > (32u << 20)) { end = @{ @"code": @(MSBD_ARCH_LONG) }; break; }   // (it keeps to that itself; should it not, it is hung up on)
            dispatch_async(dispatch_get_main_queue(), ^{ if (self.entries && e.count && !self->_cancel) self.entries(e); });
        }
        else if ([ev isEqualToString:@"pass"]) {
            BOOL again = NUM(@"again") != 0;
            dispatch_async(dispatch_get_main_queue(), ^{
                void (^answer)(NSString *) = ^(NSString *p) { if (!p.length) [self cancel]; else dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [self say:@{ @"pass": p }]; }); };
                if (self.password && !self->_cancel) self.password(again, answer); else answer(nil);
            });
        } else if ([ev isEqualToString:@"big"]) {
            unsigned long long u = NUM(@"un"), k = NUM(@"pk"), n = NUM(@"n");
            dispatch_async(dispatch_get_main_queue(), ^{
                void (^answer)(BOOL) = ^(BOOL go) { if (!go) [self cancel]; else dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [self say:@{ @"go": @1 }]; }); };
                if (self.big && !self->_cancel) self.big(u, k, (NSUInteger)n, answer); else answer(NO);
            });
        }
        #undef NUM
    }
    int code = end ? [MSBDArchGet(end, @"code", NSNumber.class) intValue] : MSBD_ARCH_GONE;
    [self finish:_cancel && code != MSBD_ARCH_OK ? MSBD_ARCH_CANCELLED : code detail:MSBDArchGet(end ?: @{}, @"detail", NSString.class) end:end];
}
- (void)finish:(int)code detail:(NSString *)detail end:(NSDictionary *)end {
    @synchronized (_lock) { _done = YES; }
    [self hangUp]; _job = nil;   // (it may never have been sent: no password stays)
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.ended) self.ended(code, detail, end);
        self.progress = nil; self.entries = nil; self.password = nil; self.big = nil; self.ended = nil;
    });
}
@end
