// test-finderedit.m -- a Mac Finder's everyday file work in a real Finder window (Mac Catalyst, the module's own MSBDNativeWindowFinder.m), and its
// archives through the real msbdarchive. The files are real, in a folder of the test's own: test-finderedit.sh.
#import "MSBDNativeTestStubs.h"
#include "../common/ArchiveRule.h"
#import <objc/message.h>
#import <objc/runtime.h>
#include <execinfo.h>
#include <libproc.h>
#include <signal.h>
#include <spawn.h>
#include <sys/clonefile.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <sys/xattr.h>
#include <unistd.h>
extern char **environ;

@interface DMFinderWindow (EditTest)
- (void)open:(DMFinderItem *)it;
- (void)quickLook:(DMFinderItem *)it;
- (void)go:(NSString *)path;
- (void)load:(NSString *)path;
- (void)setItems:(NSArray *)items error:(NSError *)err;
- (void)refresh;
- (BOOL)hasSheet;
- (void)emptyTrash;
- (void)dm_undo;
- (void)newFolder;
- (void)dm_trashSelected;
- (void)dm_selectAll;
- (void)dm_renameAsked:(NSString *)path to:(NSString *)name;
- (void)dm_renamePairs:(NSArray *)pairs as:(int)as;
- (void)dm_renameSoon:(NSString *)path;
- (void)dm_showOriginalOf:(DMFinderItem *)it;
- (BOOL)dm_typed:(NSString *)c;
- (BOOL)dm_editInput:(NSString *)k flags:(UIKeyModifierFlags)m;
- (NSArray<NSString *> *)dm_selectedPaths;
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy;
- (void)dm_setIcons:(BOOL)icons;
- (void)dm_compressSelected;
@end
BOOL MSBDTestFinderIsArchive(NSString *path); dispatch_queue_t MSBDTestFinderFileQueue(void);
UIImage *MSBDTestFinderIcon(DMFinderItem *it, CGFloat side);
@interface NSObject (KEnded)
- (void)whenEnded:(id)b;
@end

void MSBDNativeBeforeRestart(void); void MSBDTestFinderGoesOn(void); DMFinderWindow *MSBDFinderOps(void); extern BOOL gMSBDStubKeysLocked;

static int gKFails, gKPasses; static const char *gKStep = "start";
static void KLastWords(void);   // (a failure: the module's own last log lines, and the sheet that stands there)
static void KCheck(BOOL ok, NSString *what) { printf("%s  %s: %s\n", ok ? "PASS" : "FAIL", gKStep, what.UTF8String); if (ok) gKPasses++; else { gKFails++; KLastWords(); } if (!ok && getenv("FIRST_ONLY")) _exit(1); }   // (an altered copy is caught at its first red row)
static BOOL KUntil(BOOL (^done)(void)) {   // (at most 40 s, for a busy Mac; 5 s once something failed: what follows a failure often waits in vain)
    for (CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + (gKFails ? 5 : 40); !done() && CFAbsoluteTimeGetCurrent() < end; ) @autoreleasepool { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
    return done();
}
static void KRest(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSString *KFile(NSString *dir, NSString *n) { return [dir stringByAppendingPathComponent:n]; }
static BOOL KThere(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static NSString *KRead(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil]; }
static void KPut(NSString *p, NSString *t) { [t writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static void KAge(NSString *p, double back) { struct timespec t[2] = { { time(NULL) - (long)back, 0 }, { time(NULL) - (long)back, 0 } }; utimensat(AT_FDCWD, p.fileSystemRepresentation, t, 0); }

// ---- played for the module: a second disk, a clone that is refused, the root helper --------------------------------------------------------------
static _Atomic int gKOther; int KOtherDisk(dev_t a, dev_t b) { return gKOther || a != b; }
static double gKSlow; static dispatch_semaphore_t gKHold; static _Atomic int gKHeld;
static int KNoClone(const char *s, const char *d, uint32_t f) {
    if (!gKOther) return -2;   // (the real one)
    if (gKSlow > 0) usleep((useconds_t)(gKSlow * 1e6));
    if (gKHold && strstr(s, "hold")) { atomic_store(&gKHeld, 1); dispatch_semaphore_wait(gKHold, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12 * NSEC_PER_SEC))); }
    errno = EXDEV; return -1;
}
static NSString *gKHelper;
NSString *MSBDArchFolder(void); NSString *MSBDArchFolder(void) { return @KHOME "/chan"; }
const char *MSBDArchHelper(void); const char *MSBDArchHelper(void) { return gKHelper.UTF8String ?: "/nowhere"; }
void MSBDArchAskNoMore(NSString *rid); void MSBDArchAskNoMore(NSString *rid) { (void)rid; }
BOOL MSBDArchAsk(NSString *rid); BOOL MSBDArchAsk(NSString *rid) {
    char *av[] = { (char *)gKHelper.UTF8String, (char *)rid.UTF8String, NULL }; pid_t p; int st = -1;
    if (!gKHelper || posix_spawn(&p, gKHelper.UTF8String, NULL, NULL, av, environ)) return NO;
    waitpid(p, &st, 0);
    return YES;
}

// The helpers that run (this test's own program, by its path); sig: sent to each.
static int KHelpers(int sig) {
    static pid_t all[8192]; char at[PROC_PIDPATHINFO_MAXSIZE], own[PATH_MAX]; int c = 0;
    if (!gKHelper || !realpath(gKHelper.fileSystemRepresentation, own)) return 0;
    for (int i = 0, n = proc_listpids(PROC_ALL_PIDS, 0, all, sizeof all) / (int)sizeof *all; i < n; i++)
        if (all[i] > 1 && proc_pidpath(all[i], at, sizeof at) > 0 && !strcmp(at, own)) { c++; if (sig) kill(all[i], sig); }
    return c;
}
static BOOL KHelpersGone(void) { for (int i = 0; i < 50; i++) { if (!KHelpers(0)) return YES; usleep(20000); } return NO; }

// ---- the window -------------------------------------------------------------------------------------------------------------------------------
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gClip (*MSBDFinderClipboardPtr())
static NSString *gKVictim; static void (*gKEndedWas)(id, SEL, id);
static NSString *gKSwap, *gKSwapTo; extern void (^MSBDTestArchBefore)(void);   // (a folder swapped for a link while the helper works)
static void KSwapNow(void) { if (!gKSwap) return; rename(gKSwap.fileSystemRepresentation, [gKSwap stringByAppendingString:@".away"].fileSystemRepresentation); symlink(gKSwapTo.fileSystemRepresentation, gKSwap.fileSystemRepresentation); gKSwap = nil; }
static NSArray *KIn(NSString *dir);
static int KFiles(void) { int n = 0; for (int i = 0; i < 256; i++) if (fcntl(i, F_GETFD) != -1) n++; return n; }   // (how many files this program has open)
static _Atomic int gKMost, gKWatch;   // (the most at one time, looked at all the while a job works)
static void KDo(id o, const char *what, id with) { SEL s = sel_registerName(what); if (with) ((void (*)(id, SEL, id))objc_msgSend)(o, s, with); else ((void (*)(id, SEL))objc_msgSend)(o, s); }
static void KSwizEnded(id self, SEL _cmd, void (^b)(int, NSString *, NSDictionary *)) {
    gKEndedWas(self, _cmd, ^(int c, NSString *d, NSDictionary *e) {
        if (gKVictim) for (NSString *n in KIn(MSBDArchFolder())) if (n.length == 32) { NSString *p = [MSBDArchFolder() stringByAppendingPathComponent:n]; rename(p.fileSystemRepresentation, [p stringByAppendingString:@".away"].fileSystemRepresentation); symlink(gKVictim.fileSystemRepresentation, p.fileSystemRepresentation); }
        if (!MSBDTestArchBefore) KSwapNow();
        b(c, d, e);
    });
}
static UIView *gKHost; static NSMutableArray<NSString *> *gKLog;
static void KLog(NSString *s) { @synchronized (gKLog) { [gKLog addObject:s ?: @""]; } }
@interface KLayer : UIWindow @end
@implementation KLayer - (BOOL)isKeyWindow { return YES; } - (void)makeKeyWindow {} @end
static void KSwizShow(DMNativeWindow *self, SEL _cmd) {
    (void)_cmd;
    if (![gNativeWindows containsObject:self]) [gNativeWindows addObject:self];
    if (self.superview != gKHost) [gKHost addSubview:self];
    self.hidden = NO; if (![self dm_comesLast]) *MSBDNativeActivePtr() = self;   // (the progress window comes without the keys: test-finderquiet)
}
static void KSwizActivate(DMNativeWindow *self, SEL _cmd) { (void)_cmd; *MSBDNativeActivePtr() = self; }
static NSString *gKListed; static NSUInteger gKLists; static void (*gKLoadWas)(id, SEL, NSString *), (*gKItemsWas)(id, SEL, NSArray *, NSError *);
static void KSwizLoad(DMFinderWindow *self, SEL _cmd, NSString *path) { gKListed = nil; gKLoadWas(self, _cmd, path); }
static void KSwizItems(DMFinderWindow *self, SEL _cmd, NSArray *items, NSError *e) { gKItemsWas(self, _cmd, items, e); gKListed = self.path; gKLists++; }
static DMFinderItem *KItem(DMFinderWindow *w, NSString *name) { for (DMFinderItem *it in [w msbd_testItems]) if ([it.name isEqualToString:name]) return it; return nil; }
static BOOL KShows(DMFinderWindow *w, NSString *folder, NSString *name) { return KUntil(^BOOL { return [w.path isEqualToString:folder] && [gKListed isEqualToString:folder] && (!name || KItem(w, name)); }); }
static BOOL KFresh(DMFinderWindow *w, NSString *name) { [w refresh]; return KShows(w, w.path, name); }
// (an item as the list has it now: while the folder is read again it can be gone for a moment, and nobody can open what is not there)
static DMFinderItem *KListed(DMFinderWindow *w, NSString *name) { __block DMFinderItem *it = nil; KUntil(^BOOL { if (!it) it = KItem(w, name); return it != nil; }); if (!it) KCheck(NO, [name stringByAppendingString:@" is in the list"]); return it; }
static void KOpen(DMFinderWindow *w, NSString *name) { DMFinderItem *it = KListed(w, name); if (it) [w open:it]; }
static void KLook(DMFinderWindow *w, NSString *name) { DMFinderItem *it = KListed(w, name); if (it) [w quickLook:it]; }
static void KSelect(DMFinderWindow *w, NSArray<NSString *> *names) { NSMutableArray *a = [NSMutableArray array]; for (NSString *n in names) { KFresh(w, n); [a addObject:KFile(w.path, n)]; } [w msbd_testSetSelection:a anchor:a.firstObject]; }
static NSArray *KSelected(DMFinderWindow *w) { return [[w dm_selectedPaths] valueForKey:@"lastPathComponent"]; }
static DMNativeSheet *KSheetIn(DMNativeWindow *w) { for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]] && (((DMNativeSheet *)v).then || ((DMNativeSheet *)v).cancelled)) return (DMNativeSheet *)v; return nil; }
static DMNativeSheet *KSheet(void) { for (DMNativeWindow *w in gNativeWindows) { DMNativeSheet *s = KSheetIn(w); if (s) return s; } return nil; }
static void KLabels(UIView *v, NSMutableArray *into) { if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text) [into addObject:((UILabel *)v).text]; for (UIView *s in v.subviews) KLabels(s, into); }
static NSString *KWords(UIView *v) { NSMutableArray *a = [NSMutableArray array]; if (v) KLabels(v, a); return [a componentsJoinedByString:@"\n"]; }
static BOOL KAsks(NSString *part) { return KUntil(^BOOL { return [KWords(KSheet()) containsString:part]; }); }
static UIButton *KButton(UIView *v, NSString *title) {
    if ([v isKindOfClass:[UIButton class]] && !v.hidden && [[(UIButton *)v titleForState:UIControlStateNormal] containsString:title]) return (UIButton *)v;
    for (UIView *s in v.subviews) { UIButton *b = KButton(s, title); if (b) return b; }
    return nil;
}
static void KTouch(UIButton *b) {
    if (!b || !b.enabled) return;
    NSMutableArray *acts = [NSMutableArray array];
    [b enumerateEventHandlers:^(UIAction *a, id target, SEL s, UIControlEvents e, BOOL *stop) { if (!(e & UIControlEventTouchUpInside)) return; if (a) [acts addObject:^{ void (^run)(UIAction *) = [a valueForKey:@"handler"]; if (run) run(a); }];   // (-sendAction: needs a running UIApplication)
        else if (target) [acts addObject:^{ ((void (*)(id, SEL, id))[target methodForSelector:s])(target, s, b); }]; }];
    for (dispatch_block_t h in acts) h();
}
static void KPress(NSString *title) { KTouch(KButton(KSheet(), title)); }
static void KNoSheet(void) { KUntil(^BOOL { for (DMNativeWindow *w in gNativeWindows) for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) return NO; return YES; }); }
static void KFields(UIView *v, NSMutableArray<UITextField *> *into) { if ([v isKindOfClass:[UITextField class]] && !v.hidden) [into addObject:(UITextField *)v]; for (UIView *s in v.subviews) KFields(s, into); }
static UISegmentedControl *KChoice(UIView *v, NSString *title) { if ([v isKindOfClass:[UISegmentedControl class]] && !v.hidden) for (NSUInteger i = 0; i < ((UISegmentedControl *)v).numberOfSegments; i++) if ([[(UISegmentedControl *)v titleForSegmentAtIndex:i] isEqualToString:title]) return (UISegmentedControl *)v; for (UIView *s in v.subviews) { UISegmentedControl *c = KChoice(s, title); if (c) return c; } return nil; }
static void KTell(UIControl *c, UIControlEvents e) { for (id t in c.allTargets) for (NSString *a in [c actionsForTarget:t forControlEvent:e]) ((void (*)(id, SEL, id))[t methodForSelector:NSSelectorFromString(a)])(t, NSSelectorFromString(a), c); }
static void KLastWords(void) { @synchronized (gKLog) { NSUInteger n = gKLog.count, k = MIN(n, (NSUInteger)4); for (NSString *l in [gKLog subarrayWithRange:NSMakeRange(n - k, k)]) printf("        log: %s\n", [l substringToIndex:MIN(l.length, (NSUInteger)200)].UTF8String); } NSString *t = KWords(KSheet()); if (t.length) printf("        sheet: %s\n", [t stringByReplacingOccurrencesOfString:@"\n" withString:@" / "].UTF8String); }
static DMNativeWindow *KProgress(void) { for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:NSClassFromString(@"DMProgressWindow")] && !w.hidden) return w; return nil; }
static NSArray *KIn(NSString *dir) { return [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil] sortedArrayUsingSelector:@selector(compare:)] ?: @[]; }
static UIButton *KStop(void) { NSMutableArray *q = [NSMutableArray array]; if (KProgress()) [q addObject:KProgress()]; while (q.count) { UIView *v = q[0]; [q removeObjectAtIndex:0]; if ([v isKindOfClass:[UIButton class]] && [v.accessibilityLabel hasPrefix:@"Stop "]) return (UIButton *)v; [q addObjectsFromArray:v.subviews]; } return nil; }
static void KCrashed(int sig) { void *f[48]; int n = backtrace(f, 48); fprintf(stderr, "FAIL  %s: the program ended here\nCRASH signal %d in step: %s\n", gKStep, sig, gKStep); backtrace_symbols_fd(f, n, 2); _exit(99); }

int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    signal(SIGSEGV, KCrashed); signal(SIGBUS, KCrashed); signal(SIGILL, KCrashed); signal(SIGTRAP, KCrashed); signal(SIGABRT, KCrashed);
    @autoreleasepool {
        BOOL many = argc > 1 && !strcmp(argv[1], "many"); if (argc > 1 && !many) gKHelper = @(argv[1]);
        NSFileManager *fm = [NSFileManager defaultManager]; NSString *home = @KHOME;
        setenv("MSBD_ARCH_FOLDER", MSBDArchFolder().UTF8String, 1);
        char me[4 * PATH_MAX] = ""; proc_pidpath(getpid(), me, sizeof me); setenv("MSBD_ARCH_PEER", me, 1);   // (this test plays SpringBoard for msbdarchive)
        NSString *group = [home stringByAppendingPathComponent:@"Containers/Shared/AppGroup/11111111-1111-1111-1111-111111111111"], *mine = [group stringByAppendingPathComponent:@"File Provider Storage"], *sub = KFile(mine, @"Sub"), *trash = KFile(home, @".Trash");
        [fm createDirectoryAtPath:sub withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:trash withIntermediateDirectories:YES attributes:nil error:nil];
        [@{@"MCMMetadataIdentifier": @"group.com.apple.FileProvider.LocalStorage"} writeToFile:[group stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"] atomically:YES];
        gKLog = [NSMutableArray array]; gMSBDStubLogHook = KLog; gMSBDTestClonefileFn = KNoClone;
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(show)), (IMP)KSwizShow);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(activate)), (IMP)KSwizActivate);
        gKLoadWas = (void (*)(id, SEL, NSString *))method_setImplementation(class_getInstanceMethod([DMFinderWindow class], @selector(load:)), (IMP)KSwizLoad);
        gKItemsWas = (void (*)(id, SEL, NSArray *, NSError *))method_setImplementation(class_getInstanceMethod([DMFinderWindow class], @selector(setItems:error:)), (IMP)KSwizItems);
        gKEndedWas = (void (*)(id, SEL, id))method_setImplementation(class_getInstanceMethod(NSClassFromString(@"MSBDArchJob"), @selector(whenEnded:)), (IMP)KSwizEnded);
        gNativeWindows = [NSMutableArray array];
        gMSBDTestSkipOpenWithIndex = YES; gMSBDTestDisableOpenWith = YES;
        gMSBDStubUsableArea = CGRectMake(0, 0, 1366, 1024);
        *MSBDFinderOnPtr() = YES;
        UIWindow *layer = [[KLayer alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; *MSBDNativeLayerPtr() = layer;
        gKHost = [[UIView alloc] initWithFrame:layer.bounds]; *MSBDNativeRotatorPtr() = gKHost;
        NSString *x = KFile(mine, @"x.txt"), *sx = KFile(sub, @"x.txt"), *y = KFile(mine, @"y.txt"), *sy = KFile(sub, @"y.txt");
        KPut(x, @"old x"); KPut(sx, @"new x"); KPut(y, @"old y"); KPut(sy, @"new y"); KAge(x, 100); KAge(y, 100);
        MSBDFinderOpenLegacy(mine, YES); DMFinderWindow *w = MSBDFinderFront(); w.frame = CGRectMake(100, 100, 900, 600);
        KCheck(KShows(w, mine, @"x.txt"), @"the test folder is shown");

        // (many selected, taken out by a job while the folder is listed again: the Home Screen ended there, an ordered set's array is the set itself)
        if (many) {   // (a run of its own: 400 files three times over)
        gKStep = "many selected";
        for (NSNumber *many in @[@17, @40, @400]) { @autoreleasepool {
            NSUInteger n = many.unsignedIntegerValue; NSString *from = KFile(mine, [NSString stringWithFormat:@"many %lu", n]), *to = [from stringByAppendingString:@" moved"]; NSUInteger before = KIn(trash).count;
            [fm createDirectoryAtPath:from withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:to withIntermediateDirectories:YES attributes:nil error:nil];
            for (NSUInteger i = 0; i < n; i++) KPut(KFile(from, [NSString stringWithFormat:@"f%03lu.txt", i]), @"x");
            BOOL (^lists)(NSUInteger) = ^BOOL(NSUInteger c) { return KUntil(^BOOL { [w refresh]; KRest(0.02); return [w msbd_testItems].count == c && KIn(from).count == c; }); };   // (listed again and again while the job works)
            [w go:from]; BOOL all = lists(n); [w dm_selectAll]; all = all && KSelected(w).count == n; [w dm_trashSelected];
            KCheck(all && lists(0) && KUntil(^BOOL { return KIn(trash).count == before + n; }) && !KSelected(w).count, [NSString stringWithFormat:@"%lu selected, Move to Trash, listed all the while: every one is there, none stays selected", n]);
            KUntil(^BOOL { return [[w dm_undoTitle] hasPrefix:@"Undo Move"] && [w dm_canUndo]; }); [w dm_undo];
            KCheck(lists(n) && KUntil(^BOOL { return KIn(trash).count == before; }), [NSString stringWithFormat:@"... Undo brings back all %lu", n]);
            KUntil(^BOOL { return [w dm_canRedo]; }); [w dm_selectAll]; [w dm_moveItems:[w dm_selectedPaths] to:to copy:NO];
            KCheck(lists(0) && KUntil(^BOOL { return KIn(to).count == n; }) && !KSelected(w).count, [NSString stringWithFormat:@"... and all %lu go to another folder", n]); KUntil(^BOOL { return [w dm_canUndo]; });
            // (one gone, half gone, by another window's hand)
            for (NSNumber *g in @[@1, @(n / 2)]) { [w go:to]; KUntil(^BOOL { return [w msbd_testItems].count == KIn(to).count; }); [w dm_selectAll]; NSUInteger had = KIn(to).count, gone = MIN(g.unsignedIntegerValue, had - 1);
                for (NSString *x in [KIn(to) subarrayWithRange:NSMakeRange(0, gone)]) unlink(KFile(to, x).fileSystemRepresentation);
                KUntil(^BOOL { [w refresh]; KRest(0.02); return [w msbd_testItems].count == had - gone; }); KCheck([[NSSet setWithArray:KSelected(w)] isEqualToSet:[NSSet setWithArray:KIn(to)]] && KSelected(w).count == had - gone, [NSString stringWithFormat:@"... %lu of %lu gone elsewhere: the rest stays selected", gone, had]); }
            [w go:mine]; KShows(w, mine, from.lastPathComponent); [fm removeItemAtPath:from error:nil]; [fm removeItemAtPath:to error:nil];
        } }
        // (iPadOS allows the Home Screen's program 2,560 open files, and each item's folders are held open while it goes: they are let go before the next
        //  item. 256 are allowed here, for up to 2,000 items; what is open is counted all the while)
        gKStep = "hundreds, few open files";
        struct rlimit few; getrlimit(RLIMIT_NOFILE, &few); few.rlim_cur = 256; setrlimit(RLIMIT_NOFILE, &few); KRest(0.3); int base = KFiles(); atomic_store(&gKWatch, 1);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{ while (atomic_load(&gKWatch)) { int now = KFiles(); if (now > atomic_load(&gKMost)) atomic_store(&gKMost, now); usleep(1500); } });
        void (^did)(BOOL, NSString *) = ^(BOOL ok, NSString *what) { int m = atomic_exchange(&gKMost, 0); KCheck(ok && m > 0 && m < base + 40 && !KSheet(), [NSString stringWithFormat:@"%@ (%d open before, %d at most)", what, base, m]); };
        BOOL (^holds)(NSString *, NSUInteger) = ^BOOL(NSString *d, NSUInteger c) { return KUntil(^BOOL { return KIn(d).count == c; }); };
        BOOL (^over)(NSString *) = ^BOOL(NSString *undo) { BOOL y = KUntil(^BOOL { return [[w dm_undoTitle] isEqualToString:undo] && [w dm_canUndo]; }); KRest(0.1); return y; };
        void (^shown)(NSString *, NSUInteger) = ^(NSString *d, NSUInteger c) { if (![w.path isEqualToString:d]) [w go:d]; KUntil(^BOOL { [w refresh]; KRest(0.05); return [w.path isEqualToString:d] && [w msbd_testItems].count == c; }); [w dm_selectAll]; };
        for (NSNumber *many in @[@700, @2000]) { @autoreleasepool {
            NSUInteger n = many.unsignedIntegerValue; NSString *from = KFile(mine, [NSString stringWithFormat:@"crowd %lu", n]), *to = [from stringByAppendingString:@" too"]; NSUInteger before = KIn(trash).count;
            [fm createDirectoryAtPath:from withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:to withIntermediateDirectories:YES attributes:nil error:nil];
            for (NSUInteger i = 0; i < n; i++) KPut(KFile(from, [NSString stringWithFormat:@"p%04lu.txt", i]), @"x");
            shown(from, n); atomic_store(&gKMost, 0); [w dm_moveItems:[w dm_selectedPaths] to:to copy:YES]; did(holds(to, n) && over(@"Undo Copy"), [NSString stringWithFormat:@"%lu copied", n]);
            [w dm_undo]; did(holds(to, 0) && holds(trash, before + n) && KUntil(^BOOL { return [w dm_canRedo]; }), @"... Undo: the copies go to the Trash"); KRest(0.1); [w dm_redo]; did(holds(to, n) && over(@"Undo Copy"), @"... Redo: they are there again");
            shown(from, n); [w dm_trashSelected]; did(holds(from, 0) && over(@"Undo Move to Trash"), @"... Move to Trash"); [w dm_undo]; did(holds(from, n) && KUntil(^BOOL { return [w dm_canRedo]; }), @"... and back"); KRest(0.1);
            if (n == 700) {
                shown(from, n); KDo(w, "dm_duplicateItems:", [w dm_selectedPaths]); did(holds(from, 2 * n) && over(@"Undo Duplicate"), @"Duplicate"); [w dm_undo]; did(holds(from, n) && KUntil(^BOOL { return [w dm_canRedo]; }), @"... Undo"); KRest(0.1);
                shown(from, n); KDo(w, "dm_makeAliases", nil); did(holds(from, 2 * n) && over(@"Undo Make Alias"), @"Make Alias"); [w dm_undo]; did(holds(from, n) && KUntil(^BOOL { return [w dm_canRedo]; }), @"... Undo"); KRest(0.1);
                NSMutableArray *names = [NSMutableArray array]; for (NSString *x in KIn(from)) [names addObject:@[KFile(from, x), KFile(from, [@"r" stringByAppendingString:x])]];
                [w dm_renamePairs:names as:0]; did(KUntil(^BOOL { return [KIn(from).lastObject hasPrefix:@"r"] && [KIn(from).firstObject hasPrefix:@"r"]; }) && over(@"Undo Rename"), @"Rename of all"); [w dm_undo]; did(KUntil(^BOOL { return [KIn(from).lastObject hasPrefix:@"p"] && [w dm_canRedo]; }), @"... Undo"); KRest(0.1);
                shown(from, n); KDo(w, "dm_groupSelected", nil); did(holds(from, 1) && holds(KFile(from, KIn(from).firstObject), n) && over(@"Undo New Folder with Selection"), @"New Folder with Selection"); ((void (*)(id, SEL, BOOL))objc_msgSend)(w, sel_registerName("dm_endRename:"), NO); [w dm_undo]; did(holds(from, n) && KUntil(^BOOL { return [w dm_canRedo]; }), @"... Undo"); KRest(0.1);
                shown(from, n); [w dm_trashSelected]; holds(from, 0); over(@"Undo Move to Trash"); NSMutableArray *gone = [NSMutableArray array]; for (NSString *x in KIn(trash)) if (getxattr(KFile(trash, x).fileSystemRepresentation, "com.besiktasliseba.finder.origin", NULL, 0, 0, XATTR_NOFOLLOW) > 0 && gone.count < n) [gone addObject:KFile(trash, x)];
                atomic_store(&gKMost, 0); NSUInteger lay = KIn(trash).count; KDo(w, "dm_putBackItems:", gone); did(holds(trash, lay - n) && over(@"Undo Put Back"), @"Put Back"); for (NSString *d in @[from, to]) for (NSString *x in KIn(d)) [fm removeItemAtPath:KFile(d, x) error:nil];   // (the folder made above is among them)
                for (NSUInteger i = 0; i < 2 * n; i++) KPut(KFile(trash, [NSString stringWithFormat:@"q%04lu", i]), @"q"); NSMutableArray *some = [NSMutableArray array]; for (NSUInteger i = 0; i < n; i++) [some addObject:KFile(trash, [NSString stringWithFormat:@"q%04lu", i])];
                lay = KIn(trash).count; KDo(w, "dm_deleteItems:", some); KAsks(@"immediately"); KPress(@"Delete"); did(holds(trash, lay - n), @"Delete Immediately"); [w go:trash]; KRest(0.3); [w emptyTrash]; KAsks(@"permanently erase"); KPress(@"Empty Trash"); did(holds(trash, 0), @"Empty Trash");
                // (folders in a folder; a job that is stopped; one item that can't be read)
                [w go:mine]; NSString *deep = KFile(mine, @"deep"), *copied = KFile(to, @"deep"); for (NSUInteger i = 0; i < n; i++) { NSString *d = KFile(deep, [NSString stringWithFormat:@"d%04lu", i]); [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(d, @"in.txt"), @"in"); }
                atomic_store(&gKMost, 0); gKOther = 1; [w dm_moveItems:@[deep] to:to copy:YES]; did(over(@"Undo Copy") && KIn(copied).count == n && KThere(KFile(copied, @"d0699/in.txt")), @"a folder with 700 folders in it, file by file"); gKOther = 0;
                [fm removeItemAtPath:copied error:nil]; [fm removeItemAtPath:deep error:nil]; for (NSUInteger i = 0; i < n; i++) KPut(KFile(from, [NSString stringWithFormat:@"p%04lu.txt", i]), @"x");
                shown(from, n); atomic_store(&gKMost, 0); gKOther = 1; gKSlow = 0.004; [w dm_moveItems:[w dm_selectedPaths] to:to copy:YES]; KUntil(^BOOL { return KStop() != nil; }); KTouch(KStop()); KUntil(^BOOL { return !KProgress(); }); gKSlow = 0; KRest(0.3); NSUInteger c = KIn(to).count;
                did(c > 0 && c < n && KIn(from).count == n && [w dm_canUndo], [NSString stringWithFormat:@"stopped in the middle (%lu of %lu): what is copied stays, nothing half", c, n]); [w dm_undo]; did(holds(to, 0), @"... Undo takes just those away"); KRest(0.2);
                NSString *shut = KFile(from, @"p0350.txt"); chmod(shut.fileSystemRepresentation, 0); shown(from, n); atomic_store(&gKMost, 0); [w dm_moveItems:[w dm_selectedPaths] to:to copy:YES]; BOOL said = KAsks(@"didn't work"); KPress(@"OK"); KNoSheet(); gKOther = 0; chmod(shut.fileSystemRepresentation, 0644);
                did(said && KIn(to).count == n - 1 && !KThere(KFile(to, @"p0350.txt")), @"one that can't be read: said, all the others are copied");
            }
            KRest(0.3); KCheck(KUntil(^BOOL { return KFiles() <= base + 4; }), [NSString stringWithFormat:@"... and nothing stays open (%d before, %d after)", base, KFiles()]);
            [w go:mine]; KRest(0.2); [fm removeItemAtPath:from error:nil]; [fm removeItemAtPath:to error:nil];
        } }
        atomic_store(&gKWatch, 0);
        printf("%d PASS, %d FAIL\n", gKPasses, gKFails); return gKFails ? 1 : 0;
        }

        if (!gKHelper) {
        gKStep = "selection"; NSString *late = KFile(mine, @"late.txt");
        [w dm_selectPathsWhenListed:@[late]]; KPut(late, @"l"); KFresh(w, @"late.txt"); KCheck(KUntil(^BOOL { return [[w dm_selectedPaths] isEqualToArray:@[late]]; }), @"what a job made is selected once it is listed"); unlink(late.fileSystemRepresentation); KUntil(^BOOL { [w refresh]; KRest(0.05); return !KItem(w, @"late.txt"); });
        [w dm_selectPathsWhenListed:@[late]]; KSelect(w, @[@"x.txt"]); KPut(late, @"l"); KFresh(w, @"late.txt"); KRest(0.1); KCheck([[w dm_selectedPaths] isEqualToArray:@[x]], @"but not when something was selected by hand meanwhile"); unlink(late.fileSystemRepresentation); KUntil(^BOOL { [w refresh]; KRest(0.05); return !KItem(w, @"late.txt"); });
        gKStep = "a name is taken"; NSUInteger before = KIn(mine).count;
        [w dm_moveItems:@[sx] to:mine copy:YES];
        KCheck(KAsks(@"An older item named “x.txt” already exists in this location. Do you want to replace it with the one you’re copying?"), @"asked, with which one is older"); KPress(@"Stop"); KNoSheet(); KRest(0.1);
        KCheck([KRead(x) isEqualToString:@"old x"] && KIn(mine).count == before && !KSheet(), @"Stop: nothing happened");
        [w dm_moveItems:@[sx] to:mine copy:YES]; KAsks(@"already exists"); KPress(@"Keep Both");
        KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"x 2.txt")) isEqualToString:@"new x"]; }) && [KRead(x) isEqualToString:@"old x"], @"Keep Both: the new one is x 2.txt"); KNoSheet(); unlink(KFile(mine, @"x 2.txt").fileSystemRepresentation);
        [w dm_moveItems:@[sx] to:mine copy:YES]; KAsks(@"already exists"); KPress(@"Replace");
        KCheck(KUntil(^BOOL { return [KRead(x) isEqualToString:@"new x"]; }) && [KRead(KFile(trash, @"x.txt")) isEqualToString:@"old x"], @"Replace: the new one stands there, the old one is in the Trash"); KRest(0.1);
        [w dm_undo];
        KCheck(KUntil(^BOOL { return [KRead(x) isEqualToString:@"old x"]; }) && KUntil(^BOOL { return [w dm_canRedo]; }) && KIn(trash).count == 1 && [KRead(KFile(sub, @"x.txt")) isEqualToString:@"new x"], @"Undo: the old one is back");
        [w dm_redo];
        KCheck(KUntil(^BOOL { return [KRead(x) isEqualToString:@"new x"]; }) && ![w dm_canRedo] && KUntil(^BOOL { return [w dm_canUndo]; }), @"Redo: replaced again"); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return [KRead(x) isEqualToString:@"old x"]; }); KRest(0.1); for (NSString *n in KIn(trash)) unlink(KFile(trash, n).fileSystemRepresentation);
        [w dm_moveItems:@[sx, sy] to:mine copy:YES]; KAsks(@"“x.txt”"); KPress(@"Apply to All"); KPress(@"Replace");
        KCheck(KUntil(^BOOL { return [KRead(x) isEqualToString:@"new x"] && [KRead(y) isEqualToString:@"new y"]; }) && !KSheet(), @"Apply to All: both replaced, asked once"); KNoSheet(); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return [KRead(y) isEqualToString:@"old y"] && [KRead(x) isEqualToString:@"old x"]; }); KRest(0.1);
        [w dm_moveItems:@[sx, sy] to:mine copy:YES]; KAsks(@"“x.txt”"); KPress(@"Replace"); BOOL second = KAsks(@"“y.txt”"); KPress(@"Keep Both");
        KCheck(second && KUntil(^BOOL { return [KRead(x) isEqualToString:@"new x"] && KThere(KFile(mine, @"y 2.txt")); }) && [KRead(y) isEqualToString:@"old y"], @"one by one: each its own answer"); KNoSheet(); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return [KRead(x) isEqualToString:@"old x"] && !KThere(KFile(mine, @"y 2.txt")); }); KRest(0.1);
        NSString *sub2 = KFile(sub, @"Second"), *s2x = KFile(sub2, @"x.txt"); [fm createDirectoryAtPath:sub2 withIntermediateDirectories:YES attributes:nil error:nil]; KPut(s2x, @"third x");
        [w dm_moveItems:@[sx, s2x] to:mine copy:YES]; KAsks(@"“x.txt”"); KPress(@"Apply to All"); KPress(@"Replace");
        KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"x 2.txt")); }) && [KRead(x) isEqualToString:@"new x"] && [KRead(KFile(mine, @"x 2.txt")) isEqualToString:@"third x"], @"two of one name from two folders, Replace: the old one goes, both new ones stay"); KNoSheet(); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return [KRead(x) isEqualToString:@"old x"] && !KThere(KFile(mine, @"x 2.txt")); }); KRest(0.1); [fm removeItemAtPath:sub2 error:nil];
        [fm createDirectoryAtPath:sub2 withIntermediateDirectories:YES attributes:nil error:nil]; NSString *cap = KFile(sub2, @"X.txt"); KPut(cap, @"cap x");   // (this Mac's disk takes X.txt and x.txt for one, as a drive does)
        [w dm_moveItems:@[sx, cap] to:mine copy:YES]; KAsks(@"“x.txt”"); KPress(@"Apply to All"); KPress(@"Replace");
        KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"X 2.txt")); }) && [KRead(x) isEqualToString:@"new x"] && [KRead(KFile(mine, @"X 2.txt")) isEqualToString:@"cap x"], @"x.txt and X.txt onto a disk that takes them for one, Replace: neither goes to the Trash"); KNoSheet(); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return [KRead(x) isEqualToString:@"old x"] && !KThere(KFile(mine, @"X 2.txt")); }); KRest(0.1); [fm removeItemAtPath:sub2 error:nil];
        [w dm_moveItems:@[x] to:mine copy:YES]; KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"x copy.txt")); }) && !KSheet(), @"a copy where it already is: no question, x copy.txt"); KRest(0.1); unlink(KFile(mine, @"x copy.txt").fileSystemRepresentation);
        NSString *deep = KFile(mine, @"Box/Box"); [fm createDirectoryAtPath:deep withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(deep, @"in.txt"), @"in");
        [w dm_moveItems:@[deep] to:mine copy:NO]; BOOL asked = KAsks(@"can’t be replaced here"); UIButton *rep = KButton(KSheet(), @"Replace");
        KCheck(asked && rep && !rep.enabled, @"a folder that holds the item itself can't be replaced by it"); KPress(@"Stop"); KNoSheet();
        // (the new one can't be read: the old one must not be gone)
        NSString *shut = KFile(sub, @"Shut"), *was = KFile(mine, @"Shut"); [fm createDirectoryAtPath:shut withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:was withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(was, @"keep.txt"), @"keep"); chmod(shut.fileSystemRepresentation, 0);
        gKOther = 1; [w dm_moveItems:@[shut] to:mine copy:YES]; KAsks(@"“Shut”"); KPress(@"Replace"); BOOL said = KAsks(@"didn't work"); gKOther = 0;
        KCheck(said && [KRead(KFile(was, @"keep.txt")) isEqualToString:@"keep"], @"the new one can't come: the old one is in its place again"); KPress(@"OK"); KNoSheet(); chmod(shut.fileSystemRepresentation, 0755);
        for (NSString *d in @[shut, was, KFile(mine, @"Box")]) [fm removeItemAtPath:d error:nil];
        // (what had been replaced is gone from the Trash: said, for each)
        [w dm_moveItems:@[sx, sy] to:mine copy:YES]; KAsks(@"“x.txt”"); KPress(@"Apply to All"); KPress(@"Replace"); KUntil(^BOOL { return [KRead(x) isEqualToString:@"new x"] && [KRead(y) isEqualToString:@"new y"]; }); KNoSheet(); KRest(0.1);
        for (NSString *n in KIn(trash)) [fm removeItemAtPath:KFile(trash, n) error:nil]; [w dm_undo];
        KCheck(KAsks(@"that was replaced is no longer in the Trash. 1 more that were replaced aren't in their places either."), @"Undo with the Trash emptied since: says that the old ones are gone, both"); KPress(@"OK"); KNoSheet(); KPut(x, @"old x"); KPut(y, @"old y"); KAge(x, 100); KAge(y, 100); for (NSString *n in KIn(trash)) [fm removeItemAtPath:KFile(trash, n) error:nil];
        // (its window closed right after the drop)
        NSString *drop = KFile(sub, @"dropped.txt"), *there = KFile(mine, @"dropped.txt"); KPut(drop, @"d");
        @autoreleasepool { DMFinderWindow *w2 = [[DMFinderWindow alloc] initWithTitle:@"Finder" frame:CGRectMake(0, 0, 600, 400)]; [w2 dm_moveItems:@[drop] to:mine copy:YES]; w2 = nil; }
        KCheck(KUntil(^BOOL { return KThere(there); }), @"dropped, then the window closed: the file is copied all the same"); KRest(0.1); unlink(there.fileSystemRepresentation); unlink(drop.fileSystemRepresentation);
        [w dm_moveItems:@[x] to:sub copy:YES]; KCheck(KAsks(@"already exists in “Sub”"), @"onto a folder that isn’t the one shown: the question names it"); KPress(@"Stop"); KNoSheet();

        gKStep = "Undo and Redo";
        KPut(KFile(mine, @"m.txt"), @"m"); NSString *m = KFile(mine, @"m.txt"), *sm = KFile(sub, @"m.txt");
        [w dm_moveItems:@[m] to:sub copy:NO]; KUntil(^BOOL { return KThere(sm) && [[w dm_undoTitle] isEqualToString:@"Undo Move"]; }); [w dm_undo];
        KCheck(KUntil(^BOOL { return KThere(m) && [[w dm_redoTitle] isEqualToString:@"Redo Move"]; }), @"a move taken back, Redo Move offered"); [w dm_redo];
        KCheck(KUntil(^BOOL { return KThere(sm) && [w dm_canUndo]; }) && !KThere(m), @"moved again"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return KThere(m) && [w dm_canRedo]; });
        KSelect(w, @[@"m.txt"]); [w dm_trashSelected]; KUntil(^BOOL { return !KThere(m) && [[w dm_undoTitle] isEqualToString:@"Undo Move to Trash"]; });
        KCheck(![w dm_canRedo], @"something new ends Redo"); [w dm_undo]; KUntil(^BOOL { return KThere(m) && [w dm_canRedo]; }); [w dm_redo];
        KCheck(KUntil(^BOOL { return !KThere(m) && [w dm_canUndo]; }) && getxattr(KFile(trash, @"m.txt").fileSystemRepresentation, "com.besiktasliseba.finder.origin", NULL, 0, 0, XATTR_NOFOLLOW) > 0, @"into the Trash again, with its way back"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return KThere(m); }); KRest(0.05);

        [w dm_moveItems:@[m] to:sub copy:NO]; KUntil(^BOOL { return KThere(sm) && [[w dm_undoTitle] isEqualToString:@"Undo Move"]; }); [w dm_undo]; [w newFolder]; KUntil(^BOOL { return KThere(m); }); KRest(0.3); KCheck(![w dm_canRedo], @"an Undo that ends after something new was made offers no Redo"); ((void (*)(id, SEL, BOOL))objc_msgSend)(w, sel_registerName("dm_endRename:"), NO); [w dm_undo]; KUntil(^BOOL { return !KThere(KFile(mine, @"untitled folder")); }); KRest(0.1); for (NSString *n in KIn(trash)) [fm removeItemAtPath:KFile(trash, n) error:nil];
        KUntil(^BOOL { return KThere(m); });
        // (Undo right behind Redo, and Undo while a long copy works: each takes its turn)
        NSString *u1 = KFile(mine, @"u1.txt"), *u2 = KFile(mine, @"u2.txt"), *su1 = KFile(sub, @"u1.txt"), *su2 = KFile(sub, @"u2.txt"); KPut(u1, @"1"); KPut(u2, @"2");
        [w dm_moveItems:@[u1] to:sub copy:NO]; KUntil(^BOOL { return KThere(su1) && [[w dm_undoTitle] isEqualToString:@"Undo Move"]; }); KRest(0.1); [w dm_moveItems:@[u2] to:sub copy:NO]; KUntil(^BOOL { return KThere(su2); }); KRest(0.1);
        [w dm_undo]; KUntil(^BOOL { return KThere(u2) && [w dm_canRedo]; }); [w dm_redo]; [w dm_undo]; KRest(0.6);
        KCheck(KUntil(^BOOL { return KThere(u2) && [w dm_canRedo]; }) && KThere(su1) && !KThere(u1), @"Redo, and Undo at once: the redone one is taken back, not the one before it");
        NSString *slow = KFile(home, @"Documents/hold it"); [fm createDirectoryAtPath:slow.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; KPut(slow, @"slow"); gKOther = 1; gKHold = dispatch_semaphore_create(0); atomic_store(&gKHeld, 0);
        [w dm_moveItems:@[slow] to:mine copy:YES]; KUntil(^BOOL { return atomic_load(&gKHeld) != 0; }); [w dm_undo]; KRest(0.1); dispatch_semaphore_signal(gKHold);
        KCheck(KUntil(^BOOL { return KThere(u1) && KThere(KFile(mine, @"hold it")); }) && KUntil(^BOOL { return [[w dm_redoTitle] isEqualToString:@"Redo Move"]; }), @"Undo while a long copy works: it can be redone"); gKHold = nil; gKOther = 0; KRest(0.1);
        for (NSString *p in @[u1, u2, slow, KFile(mine, @"hold it")]) unlink(p.fileSystemRepresentation);
        KFresh(w, @"m.txt"); [w dm_renameAsked:m to:@"M.txt"]; KUntil(^BOOL { return [KIn(mine) containsObject:@"M.txt"] && [[w dm_undoTitle] isEqualToString:@"Undo Rename"]; }); KRest(0.05); [w dm_undo];
        KCheck(KUntil(^BOOL { return [KIn(mine) containsObject:@"m.txt"]; }) && ![KIn(mine) containsObject:@"m 2.txt"], @"one name’s case changed and taken back, on a disk that takes both for one"); KUntil(^BOOL { return [w dm_canRedo]; }); [w dm_redo];
        KCheck(KUntil(^BOOL { return [KIn(mine) containsObject:@"M.txt"]; }), @"  ... and done again"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return [KIn(mine) containsObject:@"m.txt"]; }); KRest(0.05);

        gKStep = "the folder that was chosen";   // (swapped for a link between the click and the work, as whoever owns it can)
        {
            NSString *pick = KFile(mine, @"Pick"), *off = [pick stringByAppendingString:@".away"], *to = KFile(home, @"Documents/Leads"), *shutOff = KFile(home, @"Library/Private"), *it = KFile(mine, @"it.txt"), *in = KFile(pick, @"it.txt");
            for (NSString *d in @[pick, to, shutOff]) [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil];
            void (^back)(void) = ^{ unlink(pick.fileSystemRepresentation); rename(off.fileSystemRepresentation, pick.fileSystemRepresentation); };
            void (^swapped)(dispatch_block_t) = ^(dispatch_block_t ask) {   // (asked for while the file queue stands still; swapped; then it goes on)
                KRest(0.1); dispatch_suspend(MSBDTestFinderFileQueue()); int jobs = gMSBDTestJobs; ask(); KUntil(^BOOL { return gMSBDTestJobs > jobs; });
                rename(pick.fileSystemRepresentation, off.fileSystemRepresentation); symlink(to.fileSystemRepresentation, pick.fileSystemRepresentation); dispatch_resume(MSBDTestFinderFileQueue());
            };
            for (int copy = 0; copy < 2; copy++) {
                KPut(it, @"it"); swapped(^{ [w dm_moveItems:@[it] to:pick copy:copy]; });
                KCheck(KAsks(@"can’t be written there") && KIn(to).count == 0 && KIn(off).count == 0 && [KRead(it) isEqualToString:@"it"], copy ? @"a copy: said, nothing lands where the link leads" : @"a move: said, nothing lands where the link leads"); KPress(@"OK"); KNoSheet(); back();
            }
            KPut(in, @"mine"); KPut(KFile(to, @"it.txt"), @"theirs"); unlink(it.fileSystemRepresentation); swapped(^{ [w dm_moveItems:@[in] to:mine copy:NO]; });
            KCheck(KAsks(@"“it.txt” is no longer where it was.") && !KThere(it) && [KRead(KFile(to, @"it.txt")) isEqualToString:@"theirs"], @"moved out of it: said, what the link leads to stays"); KPress(@"OK"); KNoSheet(); back(); unlink(KFile(to, @"it.txt").fileSystemRepresentation);
            [w dm_moveItems:@[in] to:mine copy:NO]; KUntil(^BOOL { return KThere(it) && [[w dm_undoTitle] isEqualToString:@"Undo Move"]; }); swapped(^{ [w dm_undo]; });
            KCheck(KAsks(@"can’t be written there") && KIn(to).count == 0 && KThere(it), @"Undo: said, nothing lands where the link leads"); KPress(@"OK"); KNoSheet(); back();
            KPut(in, @"mine"); [w go:pick]; KShows(w, pick, @"it.txt"); KSelect(w, @[@"it.txt"]); swapped(^{ [w dm_groupSelected]; });
            KCheck(KAsks(@"didn't work") && KIn(to).count == 0 && KIn(off).count == 1, @"New Folder with Selection: said, no folder where the link leads"); KPress(@"OK"); KNoSheet(); back();
            [w go:mine]; KShows(w, mine, @"it.txt"); [w go:pick]; KShows(w, pick, @"it.txt"); KSelect(w, @[@"it.txt"]); swapped(^{ ((void (*)(id, SEL))objc_msgSend)(w, sel_registerName("dm_makeAliases")); });
            KCheck(KAsks(@"can’t be made there") && KIn(to).count == 0 && KIn(off).count == 1, @"Make Alias: said, none where the link leads"); KPress(@"OK"); KNoSheet(); back();
            // (while the question stands: what was judged at the click still counts)
            void (^now)(void) = ^{ rename(pick.fileSystemRepresentation, off.fileSystemRepresentation); symlink(to.fileSystemRepresentation, pick.fileSystemRepresentation); };
            KPut(it, @"it"); [w dm_moveItems:@[it] to:pick copy:YES]; KCheck(KAsks(@"“it.txt”"), @"a name is taken there: asked"); now(); KPress(@"Keep Both");
            KCheck(KAsks(@"can’t be written there") && KIn(to).count == 0 && KIn(off).count == 1, @"swapped while the question stands: said, nothing lands where the link leads"); KPress(@"OK"); KNoSheet(); back();
            KPut(KFile(to, @"it.txt"), @"theirs"); [w dm_moveItems:@[in] to:mine copy:YES]; KAsks(@"“it.txt”"); now(); KPress(@"Replace");
            KCheck(KAsks(@"“it.txt” is no longer where it was.") && [KRead(it) isEqualToString:@"it"], @"  ... and where it is copied from: what the link leads to is not read"); KPress(@"OK"); KNoSheet(); back(); unlink(KFile(to, @"it.txt").fileSystemRepresentation);
            NSString *two = KFile(pick, @"two.txt"); KPut(two, @"two"); for (NSString *n in @[@"it.txt", @"two.txt"]) KPut(KFile(to, n), @"theirs"); [w go:mine]; KShows(w, mine, @"it.txt"); [w go:pick]; KShows(w, pick, @"two.txt"); KSelect(w, @[@"it.txt", @"two.txt"]); [w dm_renameManySelected]; KAsks(@"Rename 2 Items");
            UISegmentedControl *how = KChoice(KSheet(), @"Format"); how.selectedSegmentIndex = 2; KTell(how, UIControlEventValueChanged); NSMutableArray<UITextField *> *typed = [NSMutableArray array]; KFields(KSheet(), typed); typed[0].text = @"z"; KTell(typed[0], UIControlEventEditingChanged); now(); KPress(@"Rename");
            KCheck(KAsks(@"didn't work") && [[NSSet setWithArray:KIn(to)] isEqualToSet:[NSSet setWithArray:@[@"it.txt", @"two.txt"]]] && KIn(off).count == 2, @"swapped while Rename N Items asks: said, what the link leads to keeps its names"); KPress(@"OK"); KNoSheet(); back(); for (NSString *n in KIn(to)) unlink(KFile(to, n).fileSystemRepresentation); unlink(two.fileSystemRepresentation);
            // (the step's own look)
            NSString *mark = KFile(shutOff, @"it.txt"); KPut(mark, @"private"); void (^link)(NSString *) = ^(NSString *where) { rename(pick.fileSystemRepresentation, off.fileSystemRepresentation); symlink(where.fileSystemRepresentation, pick.fileSystemRepresentation); };
            link(shutOff); NSError *e = MSBDTestFinderTransferTracked(it, KFile(pick, @"new.txt"), YES, NO); KCheck(e && KIn(shutOff).count == 1, @"a link that leads outside the user's own files: refused at the step itself");
            e = MSBDTestFinderTransferTracked(in, KFile(mine, @"new.txt"), NO, NO); KCheck([e.localizedDescription containsString:@"outside your own files"] && KThere(mark) && !KThere(KFile(mine, @"new.txt")), @"  ... and nothing is moved away from there"); back();
            NSUInteger inTrash = KIn(trash).count; link(trash); e = MSBDTestFinderTransferTracked(it, KFile(pick, @"new.txt"), YES, NO); KCheck(e && KIn(trash).count == inTrash, @"a link into the Trash: only what is meant for the Trash gets in"); back();
            [w go:mine]; KShows(w, mine, @"it.txt"); for (NSString *p in @[pick, to, shutOff, it]) [fm removeItemAtPath:p error:nil];
        }

        gKStep = "Move Item Here";
        gClip = [@[m] mutableCopy]; [w go:sub]; KShows(w, sub, @"x.txt"); KCheck([w dm_editInput:@"v" flags:UIKeyModifierCommand | UIKeyModifierAlternate] && KUntil(^BOOL { return KThere(sm) && !KThere(m) && [gClip.firstObject isEqualToString:sm]; }), @"moved, and what was copied is still what Paste means"); KRest(0.05);
        [w dm_undo]; KUntil(^BOOL { return KThere(m); }); gClip = nil; [w go:mine]; KShows(w, mine, @"m.txt");

        gKStep = "New Folder with Selection";
        KSelect(w, @[@"x.txt", @"y.txt"]); [w dm_groupSelected]; NSString *box = KFile(mine, @"New Folder With Items");
        KCheck(KUntil(^BOOL { return KIn(box).count == 2 && [w msbd_testRenameField]; }) && !KThere(x), @"both are in it and its name is edited"); [[w msbd_testRenameField] resignFirstResponder]; [w dm_editInput:UIKeyInputHome flags:0]; [w msbd_testSetSelection:@[] anchor:nil];
        ((void (*)(id, SEL, BOOL))objc_msgSend)(w, sel_registerName("dm_endRename:"), NO); KRest(0.05); [w dm_undo];
        KCheck(KUntil(^BOOL { return KThere(x) && KThere(y) && !KThere(box); }) && KUntil(^BOOL { return [w dm_canRedo]; }), @"Undo: both out, the folder gone"); [w dm_redo];
        KCheck(KUntil(^BOOL { return KIn(box).count == 2 && [w dm_canUndo]; }), @"Redo: the folder with both"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return KThere(x) && KThere(y) && !KThere(box); }); KRest(0.05);

        gKStep = "Rename N Items";
        for (NSString *n in @[@"a1.txt", @"a2.txt", @"a3.txt"]) KPut(KFile(mine, n), n);
        NSMutableArray *chain = [NSMutableArray array]; for (int i = 1; i <= 3; i++) [chain addObject:@[KFile(mine, [NSString stringWithFormat:@"a%d.txt", i]), KFile(mine, [NSString stringWithFormat:@"a%d.txt", i + 1])]];
        [w dm_renamePairs:chain as:0];
        KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"a4.txt")) isEqualToString:@"a3.txt"] && [KRead(KFile(mine, @"a2.txt")) isEqualToString:@"a1.txt"] && !KThere(KFile(mine, @"a1.txt")); }), @"1, 2, 3 to 2, 3, 4: each keeps its contents"); KRest(0.05); [w dm_undo];
        KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"a1.txt")) isEqualToString:@"a1.txt"] && [KRead(KFile(mine, @"a3.txt")) isEqualToString:@"a3.txt"] && !KThere(KFile(mine, @"a4.txt")); }) && KUntil(^BOOL { return [w dm_canRedo]; }), @"Undo"); [w dm_redo];
        KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"a4.txt")) isEqualToString:@"a3.txt"]; }), @"Redo"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return !KThere(KFile(mine, @"a4.txt")); }); KRest(0.05);
        NSString *a1 = KFile(mine, @"a1.txt"), *a2 = KFile(mine, @"a2.txt"), *a3 = KFile(mine, @"a3.txt"); __block BOOL dotted = NO; dispatch_source_t eye = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(0, 0)); dispatch_source_set_timer(eye, DISPATCH_TIME_NOW, NSEC_PER_MSEC, 0); dispatch_source_set_event_handler(eye, ^{ for (NSString *n in KIn(mine)) if ([n hasPrefix:@".msbd-rename"]) dotted = YES; }); dispatch_resume(eye);
        [w dm_renamePairs:@[@[a1, a2], @[a2, a3], @[a3, a1]] as:0];
        KCheck(KUntil(^BOOL { return [KRead(a2) isEqualToString:@"a1.txt"] && [KRead(a3) isEqualToString:@"a2.txt"] && [KRead(a1) isEqualToString:@"a3.txt"]; }) && !dotted && KIn(mine).count == [NSSet setWithArray:KIn(mine)].count, @"names that go round: each has the next one's, and none was ever hidden"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return [KRead(a1) isEqualToString:@"a1.txt"] && [KRead(a3) isEqualToString:@"a3.txt"]; }); KRest(0.05); dispatch_source_cancel(eye);
        NSString *wall = KFile(mine, @"wall"); KPut(wall, @"wall"); [w dm_renamePairs:@[@[a1, a2], @[a2, wall], @[a3, KFile(mine, @"free.txt")]] as:0];
        KCheck(KAsks(@"The name “wall” is already taken.") && [KRead(a1) isEqualToString:@"a1.txt"] && [KRead(a2) isEqualToString:@"a2.txt"] && [KRead(wall) isEqualToString:@"wall"], @"a name taken meanwhile: said, every item still has a name"); KPress(@"OK"); KNoSheet(); unlink(wall.fileSystemRepresentation);
        [w dm_renamePairs:@[@[a1, KFile(mine, @"A1.txt")], @[a2, KFile(mine, @"A2.txt")]] as:0]; KCheck(KUntil(^BOOL { return [KIn(mine) containsObject:@"A1.txt"] && [KIn(mine) containsObject:@"A2.txt"]; }) && !KSheet(), @"only their case, on a disk that takes both for one"); KRest(0.05); [w dm_undo]; KUntil(^BOOL { return [KIn(mine) containsObject:@"a1.txt"] && [KIn(mine) containsObject:@"a2.txt"]; }); KRest(0.05);
        [w dm_renamePairs:@[@[a1, KFile(mine, @"b1.txt")], @[a2, KFile(mine, @"b2.txt")]] as:0]; KUntil(^BOOL { return KThere(KFile(mine, @"b2.txt")) && [[w dm_undoTitle] isEqualToString:@"Undo Rename"]; }); KRest(0.05); unlink(KFile(mine, @"b1.txt").fileSystemRepresentation); [w dm_undo];
        KCheck(KAsks(@"“b1.txt” is no longer there.") && [KRead(a2) isEqualToString:@"a2.txt"], @"Undo with one of them deleted since: the other has its name back, and it is said"); KPress(@"OK"); KNoSheet(); KPut(a1, @"a1.txt");
        KSelect(w, @[@"a1.txt", @"a2.txt", @"a3.txt"]); [w dm_renameManySelected]; KAsks(@"Rename 3 Items");
        UISegmentedControl *mode = KChoice(KSheet(), @"Format"); mode.selectedSegmentIndex = 2; KTell(mode, UIControlEventValueChanged); NSMutableArray<UITextField *> *f = [NSMutableArray array]; KFields(KSheet(), f); f[0].text = @"y"; KTell(f[0], UIControlEventEditingChanged);
        KCheck([KWords(KSheet()) containsString:@"Example: y1.txt"], @"the sheet shows an example"); KPut(KFile(mine, @"y2.txt"), @"there"); KPress(@"Rename");
        KCheck(KAsks(@"The name “y2.txt” is already taken.") && KThere(KFile(mine, @"a1.txt")), @"a name that is taken: said, nothing renamed"); [f removeAllObjects]; KFields(KSheet(), f);
        KCheck([f[0].text isEqualToString:@"y"], @"what was typed is still there"); unlink(KFile(mine, @"y2.txt").fileSystemRepresentation); KPress(@"Rename");
        KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"y3.txt")) isEqualToString:@"a3.txt"] && !KThere(KFile(mine, @"a1.txt")); }), @"named y1, y2, y3"); KNoSheet(); for (NSString *n in @[@"y1.txt", @"y2.txt", @"y3.txt"]) unlink(KFile(mine, n).fileSystemRepresentation);

        gKStep = "a new extension";
        KFresh(w, @"m.txt"); [w dm_renameAsked:m to:@"n.md"]; KCheck(KAsks(@"from “.txt” to “.md”"), @"asked"); KPress(@"Keep .txt"); KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"n.txt")); }), @"Keep: the name, with the old extension"); KNoSheet();
        NSString *lf = KFile(mine, @"to a folder.txt"); symlink(sub.fileSystemRepresentation, lf.fileSystemRepresentation); [w dm_renameAsked:lf to:@"to a folder.md"]; KCheck(KAsks(@"“.md”"), @"an alias of a folder is asked about too"); KPress(@"Keep .txt"); KNoSheet(); unlink(lf.fileSystemRepresentation);
        [w dm_renameAsked:KFile(mine, @"n.txt") to:@"m.md"]; KAsks(@"“.md”"); KPress(@"Use .md"); KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"m.md")); }), @"Use: the new one"); KNoSheet();
        [w dm_renameAsked:KFile(mine, @"m.md") to:@"m"]; KAsks(@"remove the extension “.md”"); ((void (*)(id, SEL))objc_msgSend)(KSheet(), sel_registerName("dm_ok")); KNoSheet(); KRest(0.2); KCheck(KThere(KFile(mine, @"m.md")) && !KThere(KFile(mine, @"m")), @"Return keeps the extension, as on a Mac");
        [w dm_renameAsked:KFile(mine, @"m.md") to:@"k.MD"]; KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"k.MD")); }) && !KSheet(), @"only its case: no question"); unlink(KFile(mine, @"k.MD").fileSystemRepresentation);

        gKStep = "aliases";
        KSelect(w, @[@"x.txt"]); [w dm_makeAliases]; NSString *al = KFile(mine, @"x.txt alias");
        KCheck(KShows(w, mine, @"x.txt alias") && KItem(w, @"x.txt alias").alias && [KRead(al) isEqualToString:KRead(x)], @"x.txt alias opens x.txt");
        {   // (counted: a kind of file has its icon made once, so the alias of a .txt asks the system for none. By the picture alone macOS 11 shows no difference. 23: the list has drawn its 18 already)
            SEL ask = @selector(interactionControllerWithURL:); Method m1 = class_getClassMethod(UIDocumentInteractionController.class, ask); IMP was = method_getImplementation(m1); __block int made = 0; UIImage *own = MSBDTestFinderIcon(KItem(w, @"x.txt"), 23);
            method_setImplementation(m1, imp_implementationWithBlock(^id(id c, NSURL *u) { made++; return ((id (*)(id, SEL, NSURL *))was)(c, ask, u); })); UIImage *its = MSBDTestFinderIcon(KItem(w, @"x.txt alias"), 23); method_setImplementation(m1, was);
            KCheck(own && its == own && !made, @"it shows the icon of x.txt (its own ending is \"txt alias\")");
        }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(w, sel_registerName("dm_endRename:"), NO);
        [w go:sub]; KShows(w, sub, @"x.txt"); DMFinderItem *it = [DMFinderItem new]; it.path = al; it.name = al.lastPathComponent; it.alias = YES; [w dm_showOriginalOf:it];
        KCheck(KShows(w, mine, @"x.txt") && KUntil(^BOOL { return [KSelected(w) isEqualToArray:@[@"x.txt"]]; }), @"Show Original: its folder, the original selected");
        rename(x.fileSystemRepresentation, KFile(sub, @"gone").fileSystemRepresentation); [w dm_showOriginalOf:it]; KCheck(KAsks(@"can’t be found"), @"the original is gone: said"); KPress(@"OK"); KNoSheet(); rename(KFile(sub, @"gone").fileSystemRepresentation, x.fileSystemRepresentation); unlink(al.fileSystemRepresentation);

        gKStep = "an alias for an app";   // (the app would get the original, wherever it is: that is said first)
        {
            NSString *far = KFile(home, @"Library/Private/far.txt"), *al = KFile(mine, @"al.txt"), *al2 = KFile(mine, @"al2.txt"); [fm createDirectoryAtPath:far.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; KPut(far, @"private");
            symlink(far.fileSystemRepresentation, al.fileSystemRepresentation); symlink("nowhere.txt", al2.fileSystemRepresentation); KFresh(w, @"al.txt"); KFresh(w, @"al2.txt");
            DMFinderItem *one = KItem(w, @"al.txt"), *two = KItem(w, @"al2.txt");
            if (one) MSBDFinderShareTo(@[one], @"com.example.none", w); KCheck(one && KAsks(@"“al.txt” is an alias of “far.txt”.") && [KWords(KSheet()) containsString:@"Library/Private"] && KButton(KSheet(), @"Share Original"), @"Share: its original's name and folder are said first"); KPress(@"Cancel"); KNoSheet();
            if (two) MSBDFinderShareTo(@[two], @"com.example.none", w); KCheck(two && KAsks(@"The original of “al2.txt” can't be found."), @"  ... an original that is not there: said"); KPress(@"OK"); KNoSheet();
            if (one && two) MSBDFinderShareTo(@[one, two], @"com.example.none", w); KCheck(KAsks(@"“al.txt” is an alias, or in a folder that is one.") && !KButton(KSheet(), @"Share Original"), @"  ... among several: said, none is shared"); KPress(@"OK"); KNoSheet();
            // (a folder on its way is one: its real folder is said; and the original's folder changed while the question stands: said again, never handed over unsaid)
            NSString *fold = KFile(mine, @"fold"), *other = KFile(home, @"Library/Other"), *priv = far.stringByDeletingLastPathComponent, *off = [priv stringByAppendingString:@".away"]; symlink(priv.fileSystemRepresentation, fold.fileSystemRepresentation);
            DMFinderItem *in = [DMFinderItem new]; in.path = KFile(fold, @"far.txt"); in.name = @"far.txt"; MSBDFinderShareTo(@[in], @"com.example.none", w); KCheck(KAsks(@"“far.txt” is in a folder that is an alias.") && [KWords(KSheet()) containsString:@"Library/Private"], @"  ... an item inside an alias of a folder: its real folder is said"); KPress(@"Cancel"); KNoSheet();
            [fm createDirectoryAtPath:other withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(other, @"far.txt"), @"other"); if (one) MSBDFinderShareTo(@[one], @"com.example.none", w); KAsks(@"“al.txt” is an alias of “far.txt”.");
            rename(priv.fileSystemRepresentation, off.fileSystemRepresentation); symlink(other.fileSystemRepresentation, priv.fileSystemRepresentation); KPress(@"Share Original");
            KCheck(KAsks(@"“far.txt” is in a folder that is an alias.") && [KWords(KSheet()) containsString:@"Library/Other"], @"  ... its original's folder led elsewhere while the question stood: asked again, with the new place"); KPress(@"Cancel"); KNoSheet();
            unlink(priv.fileSystemRepresentation); rename(off.fileSystemRepresentation, priv.fileSystemRepresentation); unlink(fold.fileSystemRepresentation); [fm removeItemAtPath:other error:nil];
            for (NSString *q in @[al, al2, far]) unlink(q.fileSystemRepresentation); rmdir(far.stringByDeletingLastPathComponent.fileSystemRepresentation); [w refresh]; KRest(0.05);
        }

        gKStep = "the keys";
        [fm removeItemAtPath:sub error:nil]; for (NSString *n in KIn(mine)) if (![n isEqualToString:@"x.txt"]) [fm removeItemAtPath:KFile(mine, n) error:nil]; rename(x.fileSystemRepresentation, KFile(mine, @"apple").fileSystemRepresentation);
        for (NSString *n in @[@"banana", @"cherry", @"Citrus", @"date"]) KPut(KFile(mine, n), n);
        KFresh(w, @"date"); [w msbd_testSetSelection:@[KFile(mine, @"banana")] anchor:KFile(mine, @"banana")];
        [w dm_editInput:UIKeyInputDownArrow flags:UIKeyModifierShift]; [w dm_editInput:UIKeyInputDownArrow flags:UIKeyModifierShift]; KCheck([KSelected(w) isEqualToArray:(@[@"banana", @"cherry", @"Citrus"])], @"Shift and down, twice: three selected");
        [w dm_editInput:UIKeyInputUpArrow flags:UIKeyModifierShift]; [w dm_editInput:UIKeyInputUpArrow flags:UIKeyModifierShift]; [w dm_editInput:UIKeyInputUpArrow flags:UIKeyModifierShift]; KCheck([KSelected(w) isEqualToArray:(@[@"apple", @"banana"])], @"and back over where it began");
        [w dm_editInput:UIKeyInputDownArrow flags:UIKeyModifierAlternate]; KCheck([KSelected(w) isEqualToArray:@[@"date"]], @"Option and down: the last item"); [w dm_editInput:@"\t" flags:0]; KCheck([KSelected(w) isEqualToArray:@[@"apple"]], @"Tab goes round to the first");
        [w dm_typed:@"c"]; [w dm_typed:@"i"]; KCheck([KSelected(w) isEqualToArray:@[@"Citrus"]], @"typing c, i selects Citrus"); KRest(1.1); [w dm_typed:@"b"]; KCheck([KSelected(w) isEqualToArray:@[@"banana"]], @"a second later typing begins anew");
        KCheck(![w dm_typed:@" "] || [KSelected(w) isEqualToArray:@[@"banana"]], @"a space alone is not typing"); KCheck(![w dm_editInput:@"k" flags:UIKeyModifierCommand | UIKeyModifierShift] && ![w dm_editInput:@"\b" flags:UIKeyModifierCommand], @"other keys are left alone");
        [w dm_renameSoon:KFile(mine, @"banana")]; KRest(0.2); KCheck(![w msbd_testRenameField], @"click, pause, click: not at once"); KCheck(KUntil(^BOOL { return [w msbd_testRenameField] != nil; }), @"  ... then its name is edited"); ((void (*)(id, SEL, BOOL))objc_msgSend)(w, sel_registerName("dm_endRename:"), NO);
        [w dm_renameSoon:KFile(mine, @"banana")]; [w msbd_testSetSelection:@[KFile(mine, @"date")] anchor:KFile(mine, @"date")]; KRest(0.7); KCheck(![w msbd_testRenameField], @"  ... not when something else was selected meanwhile");
        [w dm_editInput:@"h" flags:UIKeyModifierCommand | UIKeyModifierShift]; KCheck(KUntil(^BOOL { return [w.path isEqualToString:home]; }), @"Shift-Command-H goes Home"); [w go:mine]; KShows(w, mine, @"date");

        gKStep = "progress";
        NSString *big = KFile(home, @"Documents/big"), *hold = KFile(home, @"Documents/hold"); [fm createDirectoryAtPath:big.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
        [[NSMutableData dataWithLength:3 << 20] writeToFile:big atomically:NO]; [[NSMutableData dataWithLength:2 << 20] writeToFile:hold atomically:NO];
        gKOther = 1; gKHold = dispatch_semaphore_create(0); atomic_store(&gKHeld, 0); [w dm_moveItems:@[big, hold] to:mine copy:YES];
        NSMutableOrderedSet *all = [NSMutableOrderedSet orderedSet]; BOOL shown = KUntil(^BOOL { if (KProgress()) [all addObject:[[KWords(KProgress()) stringByReplacingOccurrencesOfString:@"\n" withString:@" / "] stringByReplacingOccurrencesOfString:@"," withString:@"."]]; return [all.lastObject containsString:@"3.1 MB of 5.2 MB – Estimating time remaining…"]; });   // (the point: a Mac set to another region)
        NSString *seen = [all.array componentsJoinedByString:@" | "];
        KCheck(shown && [seen containsString:@"Copying 2 items to “On My iPad”"], [@"a long copy to another disk shows its window: what, how much of how much: " stringByAppendingString:seen]);
        UIButton *stop = nil; NSMutableArray *q = [NSMutableArray array]; if (KProgress()) [q addObject:KProgress()]; while (q.count && !stop) { UIView *v = q[0]; [q removeObjectAtIndex:0]; if ([v isKindOfClass:[UIButton class]] && [v.accessibilityLabel hasPrefix:@"Stop "]) stop = (UIButton *)v; [q addObjectsFromArray:v.subviews]; }
        KTouch(stop); dispatch_semaphore_signal(gKHold);
        KCheck(stop && KUntil(^BOOL { return !KProgress() && [w dm_canUndo]; }) && KThere(KFile(mine, @"big")) && !KThere(KFile(mine, @"hold")) && !KSheet(), @"its x: the one that was done stays, nothing half is left, no error"); gKHold = nil; KRest(0.05);
        gKSlow = 1.3; [fm removeItemAtPath:KFile(mine, @"big") error:nil]; [w dm_moveItems:@[big] to:mine copy:NO]; KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"big")) && !KThere(big); }) && KUntil(^BOOL { return !KProgress(); }), @"a move to another disk: there, gone here, the window closed"); gKSlow = 0; gKOther = 0;
        // (a folder nobody may write into, copied whole, and the job stopped at the file behind it: nothing half may stay)
        NSString *shelf = KFile(home, @"Documents/Shelf"), *shut2 = KFile(shelf, @"Shut"), *held = nil; [fm createDirectoryAtPath:shut2 withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(shut2, @"in.txt"), @"in"); chmod(shut2.fileSystemRepresentation, 0555);
        for (int i = 0; i < 40; i++) { if (held) unlink(held.fileSystemRepresentation); held = KFile(shelf, [NSString stringWithFormat:@"hold %d", i]); KPut(held, @"h"); if ([[fm contentsOfDirectoryAtPath:shelf error:nil].firstObject isEqualToString:@"Shut"]) break; }
        gKOther = 1; gKHold = dispatch_semaphore_create(0); atomic_store(&gKHeld, 0); [w dm_moveItems:@[shelf] to:mine copy:YES]; BOOL shutThere = KUntil(^BOOL { return atomic_load(&gKHeld) != 0; }) && KThere(KFile(mine, @"Shelf/Shut/in.txt")); KUntil(^BOOL { return KStop() != nil; }); KTouch(KStop()); dispatch_semaphore_signal(gKHold);
        KCheck(shutThere && KUntil(^BOOL { return !KProgress(); }) && KUntil(^BOOL { return !KThere(KFile(mine, @"Shelf")); }), @"stopped behind a folder nobody may write into: nothing half is left"); gKHold = nil; gKOther = 0; chmod(shut2.fileSystemRepresentation, 0755); chmod(KFile(mine, @"Shelf/Shut").fileSystemRepresentation, 0755); for (NSString *p in @[shelf, KFile(mine, @"Shelf")]) [fm removeItemAtPath:p error:nil]; KRest(0.05);
        for (int i = 0; i < 4; i++) KPut(KFile(trash, [NSString stringWithFormat:@"t%d", i]), @"t"); [w go:trash]; KShows(w, trash, @"t3"); [w emptyTrash]; KAsks(@"permanently erase"); KPress(@"Empty Trash");
        KCheck(KUntil(^BOOL { return KIn(trash).count == 0; }) && KUntil(^BOOL { return !KProgress(); }), @"Empty Trash");
        KPut(KFile(trash, @"t"), @"t"); [w dm_editInput:@"\b" flags:UIKeyModifierCommand | UIKeyModifierShift]; KCheck(KAsks(@"permanently erase") && KThere(KFile(trash, @"t")), @"Shift-Command-Delete asks"); KPress(@"Cancel"); KNoSheet();
        [w dm_editInput:@"\b" flags:UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate]; KCheck(KUntil(^BOOL { return KIn(trash).count == 0; }) && !KSheet(), @"with Option it doesn't");
        // (706: SpringBoard goes in a moment, the queue still has it before it: nothing of a job with several items is done any more)
        gKStep = "a respring"; void (^respring)(void (^)(void)) = ^(void (^ask)(void)) { dispatch_suspend(MSBDTestFinderFileQueue()); ask(); KRest(0.1); MSBDNativeBeforeRestart(); dispatch_resume(MSBDTestFinderFileQueue()); dispatch_sync(MSBDTestFinderFileQueue(), ^{}); KRest(0.1); MSBDTestFinderGoesOn(); };
        for (int i = 0; i < 4; i++) KPut(KFile(trash, [NSString stringWithFormat:@"r%d", i]), @"r"); KFresh(w, @"r3");
        respring(^{ [w dm_editInput:@"\b" flags:UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate]; }); KCheck(KIn(trash).count == 4 && !KProgress(), @"Empty Trash: the rest stays in the Trash");
        KSelect(w, @[@"r0", @"r1"]); respring(^{ [w dm_trashSelected]; KAsks(@"immediately"); KPress(@"Delete"); }); KCheck(KIn(trash).count == 4, @"Delete Immediately: what is not gone yet stays"); KNoSheet();
        [fm createDirectoryAtPath:sub withIntermediateDirectories:YES attributes:nil error:nil]; respring(^{ [w dm_moveItems:@[KFile(trash, @"r0"), KFile(trash, @"r1")] to:sub copy:NO]; }); KCheck(KIn(sub).count == 0 && KIn(trash).count == 4 && !KSheet(), @"a move of two: both stay where they are, no error");
        [w dm_moveItems:@[KFile(trash, @"r0"), KFile(trash, @"r1")] to:sub copy:NO]; KCheck(KUntil(^BOOL { return KIn(sub).count == 2; }), @"SpringBoard stayed after all: the next one goes through"); [fm removeItemAtPath:sub error:nil]; for (NSString *n in KIn(trash)) [fm removeItemAtPath:KFile(trash, n) error:nil]; KRest(0.1);
        // (706: a long copy when the iPad is locked: its window waits for the unlock)
        NSString *hl = KFile(home, @"Documents/hold l"); KPut(hl, @"l"); gKOther = 1; gKHold = dispatch_semaphore_create(0); gMSBDStubKeysLocked = YES; [w dm_moveItems:@[hl] to:mine copy:YES]; KRest(1.7); BOOL none = !KProgress(); gMSBDStubKeysLocked = NO;
        KCheck(none, @"a long copy behind the Lock Screen: no progress window"); KCheck(KUntil(^BOOL { return KProgress() != nil; }), @"  ... it comes after the unlock"); dispatch_semaphore_signal(gKHold); KUntil(^BOOL { return !KProgress() && KThere(KFile(mine, @"hold l")); }); gKHold = nil; gKOther = 0; KRest(0.1);
        // (Finder switched off while it copies: its progress window goes, none comes, the copy ends as it should)
        gKStep = "finder off"; extern int gMSBDTestFinderPrefOverride; NSString *hb = KFile(home, @"Documents/hold b"), *hc = KFile(home, @"Documents/hold c"); KPut(hb, @"b"); KPut(hc, @"c");
        void (^finder)(BOOL) = ^(BOOL on) { gMSBDTestFinderPrefOverride = on; MSBDFinderApplyPref(); };
        [w go:mine]; KShows(w, mine, nil); gKOther = 1; gKHold = dispatch_semaphore_create(0); [w dm_moveItems:@[hb] to:mine copy:YES]; shown = KUntil(^BOOL { return KProgress() != nil; }); finder(NO);
        KCheck(shown && !KProgress() && gNativeWindows.count == 0, @"Finder switched off while it copies: its progress window goes too"); dispatch_semaphore_signal(gKHold); KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"hold b")) isEqualToString:@"b"]; }), @"  ... and the copy ends as it should"); KRest(0.1);
        finder(YES); MSBDFinderOpenLegacy(mine, YES); w = MSBDFinderFront(); KShows(w, mine, @"hold b"); gKHold = dispatch_semaphore_create(0); [w dm_moveItems:@[hc] to:mine copy:YES]; finder(NO); KRest(1.4);
        KCheck(gNativeWindows.count == 0, @"switched off in its first second: none comes"); dispatch_semaphore_signal(gKHold); KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"hold c")) isEqualToString:@"c"]; }), @"  ... and the copy ends as it should"); gKHold = nil; gKOther = 0; KRest(0.1); finder(YES);
        NSString *ban = KFile(home, @"Documents/banana"), *bWas = KRead(KFile(mine, @"banana")); KPut(ban, @"another"); [MSBDFinderOps() dm_moveItems:@[ban] to:mine copy:YES]; BOOL asks = KAsks(@"banana") && gNativeWindows.count == 1; finder(NO);
        KCheck(asks && gNativeWindows.count == 0 && [KRead(KFile(mine, @"banana")) isEqualToString:bWas ?: @"-"], @"a question for the desktop or the Dock in a window of its own: it goes with Finder, nothing is replaced (706)"); finder(YES);
        } else {
        gKStep = "archives";
        [fm removeItemAtPath:sub error:nil]; NSString *zip = KFile(mine, @"Archive.zip");
        KSelect(w, @[@"x.txt", @"y.txt"]); [w dm_compressSelected]; KCheck(KUntil(^BOOL { return KThere(zip); }) && KShows(w, mine, @"Archive.zip"), @"two files compressed to Archive.zip"); KRest(0.1);
        KOpen(w, @"Archive.zip"); NSString *out = KFile(mine, @"Archive"); KCheck(KUntil(^BOOL { return KIn(out).count == 2; }) && [KRead(KFile(out, @"x.txt")) isEqualToString:@"old x"] && KThere(zip), @"opened: a folder with its name, the archive stays"); KRest(0.1);
        KOpen(w, @"Archive.zip"); KCheck(KUntil(^BOOL { return KIn(KFile(mine, @"Archive 2")).count == 2; }), @"opened again: Archive 2"); KRest(0.1); [w dm_undo]; KCheck(KUntil(^BOOL { return !KThere(KFile(mine, @"Archive 2")); }) && KThere(out), @"Undo takes that one away"); KRest(0.1);
        KSelect(w, @[@"x.txt"]); [w dm_compressSelected]; KUntil(^BOOL { return KThere(KFile(mine, @"x.txt.zip")); }); KShows(w, mine, @"x.txt.zip"); KRest(0.1); KOpen(w, @"x.txt.zip"); KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"x 2.txt")) isEqualToString:@"old x"]; }), @"one file in it: that file, beside, as x 2.txt"); KRest(0.1);
        [fm copyItemAtPath:[home stringByAppendingPathComponent:@"locked.zip"] toPath:KFile(mine, @"locked.zip") error:nil]; KFresh(w, @"locked.zip"); KOpen(w, @"locked.zip");
        BOOL ask = KAsks(@"is protected with a password"); NSMutableArray<UITextField *> *f = [NSMutableArray array]; KFields(KSheet(), f); KCheck(ask && f.count == 1 && f[0].secureTextEntry, @"a protected one asks for its password, in dots"); f.firstObject.text = @"wrong"; KPress(@"Open");
        KCheck(KAsks(@"That password isn’t right"), @"a wrong one: asked again"); [f removeAllObjects]; KFields(KSheet(), f); f.firstObject.text = @"Secret 1"; KPress(@"Open"); KCheck(KUntil(^BOOL { return [KRead(KFile(mine, @"secret.txt")) isEqualToString:@"secret"]; }), @"the right one opens it"); KRest(0.1); KNoSheet();
        KCheck(![[gKLog componentsJoinedByString:@"\n"] containsString:@"Secret 1"] && ![[gKLog componentsJoinedByString:@"\n"] containsString:@"wrong"], @"no password is in the log");
        KPut(KFile(mine, @"broken.zip"), @"PK\003\004 not an archive"); KFresh(w, @"broken.zip"); NSUInteger n0 = KIn(mine).count; KOpen(w, @"broken.zip"); KCheck(KAsks(@"can’t be opened") && KIn(mine).count == n0 && KUntil(^BOOL { return KIn(MSBDArchFolder()).count == 0; }), @"a broken one: said, nothing left behind"); KPress(@"OK"); KNoSheet();
        // (a link with an archive's name: what it leads to is not unpacked, copied that is, beside it; an alias of a real archive opens that, where it is)
        NSString *secret = KFile(home, @"Documents/secret.db"), *trap = KFile(mine, @"trap.txt.gz"), *away = KFile(home, @"Documents/Away"), *al = KFile(away, @"al.zip"); [fm createDirectoryAtPath:away withIntermediateDirectories:YES attributes:nil error:nil]; KPut(secret, @"secret"); symlink(secret.fileSystemRepresentation, trap.fileSystemRepresentation);
        BOOL (^isOne)(NSString *) = ^BOOL(NSString *p) { return MSBDTestFinderIsArchive(p); };
        DMFinderItem *lk = [DMFinderItem new]; lk.path = trap; lk.name = @"trap.txt.gz"; lk.alias = YES; n0 = KIn(mine).count; [w open:lk]; KRest(0.6); KCheck(!isOne(trap) && isOne(zip) && KIn(mine).count == n0 && !KThere(KFile(mine, @"trap.txt")), @"a link named trap.txt.gz is no archive, nothing is unpacked"); unlink(trap.fileSystemRepresentation);
        symlink(KFile(mine, @"x.txt.zip").fileSystemRepresentation, al.fileSystemRepresentation); lk = [DMFinderItem new]; lk.path = al; lk.name = @"al.zip"; lk.alias = YES; [w open:lk];
        KCheck(KUntil(^BOOL { return KThere(KFile(mine, @"x 3.txt")); }) && KIn(away).count == 1, @"an alias of an archive opens it, beside the original"); KRest(0.1); unlink(KFile(mine, @"x 3.txt").fileSystemRepresentation);
        // (a link in it that leads to its top: it stays in a folder with the archive's name, there the link leads nowhere else)
        [fm copyItemAtPath:[home stringByAppendingPathComponent:@"links.zip"] toPath:KFile(mine, @"links.zip") error:nil]; KFresh(w, @"links.zip"); KOpen(w, @"links.zip"); NSString *lx = KFile(mine, @"links/Project/up");
        KCheck(KUntil(^BOOL { return KThere(lx) || KThere(KFile(mine, @"Project")); }) && KThere(lx) && !KThere(KFile(mine, @"Project")), @"one folder with a link to its neighbours: in a folder of its own"); KRest(0.1);
        // (while the password is asked for nothing comes over the question; Cancel ends the job. Stopped by its x: test-finderquiet)
        KFresh(w, @"locked.zip"); KOpen(w, @"locked.zip"); KAsks(@"is protected with a password"); KRest(1.4); BOOL alone = KSheet() && !KProgress(); KPress(@"Cancel");
        KCheck(alone && KUntil(^BOOL { return !KSheet() && !KProgress(); }), @"its password is asked for: no progress window comes over the question, and Cancel ends the job"); KNoSheet();
        // (another app puts a link in the place of what was unpacked: what it leads to is not ours to move)
        NSString *victim = KFile(home, @"Documents/theirs"); [fm createDirectoryAtPath:victim withIntermediateDirectories:YES attributes:nil error:nil]; KPut(KFile(victim, @"theirs.txt"), @"theirs"); gKVictim = victim;
        KOpen(w, @"x.txt.zip"); KCheck(KAsks(@"can’t be opened") && KThere(KFile(victim, @"theirs.txt")) && !KThere(KFile(mine, @"theirs.txt")), @"a link in the place of what was unpacked: said, and nothing behind it is moved"); gKVictim = nil; KPress(@"OK"); KNoSheet();
        // (the folder itself swapped for a link while the helper works: nothing lands where the link leads. Between the look and the last step: it lands in the folder)
        NSString *swap = KFile(mine, @"Swap"), *off = [swap stringByAppendingString:@".away"], *to = KFile(home, @"Documents/To"); for (NSString *d in @[swap, to]) [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; [fm copyItemAtPath:KFile(mine, @"x.txt.zip") toPath:KFile(swap, @"x.txt.zip") error:nil];
        void (^back)(void) = ^{ unlink(swap.fileSystemRepresentation); rename(off.fileSystemRepresentation, swap.fileSystemRepresentation); }; DMFinderItem *(^sz)(void) = ^DMFinderItem *{ DMFinderItem *i = [DMFinderItem new]; i.path = KFile(swap, @"x.txt.zip"); i.name = @"x.txt.zip"; return i; };
        gKSwapTo = to; gKSwap = swap; [w open:sz()]; KCheck(KAsks(@"The items can’t be written there.") && KIn(to).count == 0 && KIn(off).count == 1, @"its folder swapped for a link meanwhile: said, nothing lands where it leads"); KPress(@"OK"); KNoSheet(); back();
        gKSwap = swap; MSBDTestArchBefore = ^{ KSwapNow(); }; [w open:sz()]; KCheck(KUntil(^BOOL { return KThere(KFile(off, @"x.txt")); }) && KIn(to).count == 0, @"  ... at the very last moment: it lands in the folder itself"); MSBDTestArchBefore = nil; KRest(0.1); back(); unlink(KFile(swap, @"x.txt").fileSystemRepresentation);
        KPut(KFile(swap, @"p.txt"), @"p"); [w go:swap]; KShows(w, swap, @"p.txt"); KSelect(w, @[@"p.txt"]); gKSwap = swap; [w dm_compressSelected]; KCheck(KAsks(@"can’t be written there") && KIn(to).count == 0, @"  ... and what is compressed there: nothing lands where it leads"); KPress(@"OK"); KNoSheet(); back(); [w go:mine]; KShows(w, mine, @"Archive.zip");
        // (a list of names that hold a hundred thousand folders and more: said, not built)
        [fm copyItemAtPath:[home stringByAppendingPathComponent:@"deep.zip"] toPath:KFile(mine, @"deep.zip") error:nil]; KFresh(w, @"deep.zip"); KLook(w, @"deep.zip"); KCheck(KUntil(^BOOL { for (DMNativeWindow *v in gNativeWindows) if ([KWords(v) containsString:@"more items than can be listed"]) return YES; return NO; }), @"names that hold 120,000 folders: said, not listed");
        KFresh(w, @"Archive.zip"); KSelect(w, @[@"Archive.zip"]); KLook(w, @"Archive.zip"); KCheck(KUntil(^BOOL { for (DMNativeWindow *v in gNativeWindows) { [v layoutIfNeeded]; NSString *t = KWords(v); if (v != (id)w && [t containsString:@"2 files"]) return YES; } return NO; }), @"Quick Look shows what is in it, without unpacking");
        // (706: SpringBoard goes in a moment: the main queue does not run any more here, so nobody but the step before the restart can stop the helper and clear up)
        BOOL (^cleared)(double) = ^BOOL(double s) { for (CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + s; KIn(MSBDArchFolder()).count && CFAbsoluteTimeGetCurrent() < end; ) usleep(20000); return KIn(MSBDArchFolder()).count == 0; };
        for (NSString *n in KIn(MSBDArchFolder())) if ([n hasSuffix:@".away"]) [fm removeItemAtPath:KFile(MSBDArchFolder(), n) error:nil];   // (this test's own, from the row with the link in its place)
        for (DMNativeWindow *v in [gNativeWindows copy]) if (v != (id)w) [v close]; KUntil(^BOOL { return KIn(MSBDArchFolder()).count == 0; }); [fm copyItemAtPath:[home stringByAppendingPathComponent:@"many.zip"] toPath:KFile(mine, @"many.zip") error:nil]; KFresh(w, @"many.zip"); KOpen(w, @"many.zip"); BOOL half = KUntil(^BOOL { for (NSString *n in KIn(MSBDArchFolder())) if (n.length == 32 && KIn(KFile(MSBDArchFolder(), n)).count > 2) return YES; return NO; });
        int stood = KHelpers(SIGSTOP);   // (it stands still, as one that waits for a slow drive: told to stop it does not hear it)
        CFAbsoluteTime t = CFAbsoluteTimeGetCurrent(); MSBDNativeBeforeRestart(); t = CFAbsoluteTimeGetCurrent() - t; BOOL over = KHelpersGone(), gone = cleared(20); KHelpers(SIGKILL); KCheck(half && stood == 1 && over && gone && t < 1.5, [NSString stringWithFormat:@"a respring in the middle of a large archive: its helper stops, what was unpacked goes (%.1f s)", t]); KRest(0.3); MSBDTestFinderGoesOn(); KCheck(!KThere(KFile(mine, @"many")) && !KSheet(), @"  ... nothing of it lands in the folder, no error");
        KFresh(w, @"locked.zip"); KOpen(w, @"locked.zip"); ask = KAsks(@"is protected with a password"); MSBDNativeBeforeRestart(); over = KHelpersGone(); gone = cleared(3); KHelpers(SIGKILL); KCheck(ask && over && gone && !KSheet(), @"  ... while a password is asked for: the question and the helper go, nothing stays"); KRest(0.3); MSBDTestFinderGoesOn(); KNoSheet();
        [w go:trash]; KShows(w, trash, nil); [fm copyItemAtPath:zip toPath:KFile(trash, @"in trash.zip") error:nil]; KFresh(w, @"in trash.zip"); NSUInteger t0 = KIn(trash).count; KOpen(w, @"in trash.zip"); KRest(0.5); KCheck(KIn(trash).count == t0, @"in the Trash it is shown, never unpacked");
        }
        printf("%d PASS, %d FAIL\n", gKPasses, gKFails);
        _exit(gKFails > 98 ? 98 : gKFails);
    }
}
