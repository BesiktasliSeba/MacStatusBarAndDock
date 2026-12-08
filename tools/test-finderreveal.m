// test-finderreveal.m: Direct-linked Mac Catalyst test of a Finder window's selection as it is SHOWN (Wave 1 M11 MSBDNativeWindowFinder.o).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#include <os/lock.h>
#include <unistd.h>
#include <signal.h>
#include <execinfo.h>

static int gKFails, gKPasses;
static const char *gKStep = "start";
#define KSTEP(s) (gKStep = (s))
static void KCheck(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gKPasses++; else gKFails++; }

static NSMutableArray<NSString *> *gKLog;
static void KLog(NSString *s) { @synchronized (gKLog) { [gKLog addObject:s ?: @""]; } }

static NSString *const kKDocs = @"/var/mobile/Documents";
static NSDictionary<NSString *, NSArray<NSString *> *> *gKFolders;
static DMFinderItem *KItemAt(NSString *folder, NSString *n) {
    DMFinderItem *it = [DMFinderItem new];
    BOOL dir = [n hasSuffix:@"/"]; NSString *name = dir ? [n substringToIndex:n.length - 1] : n;
    it.name = name; it.display = name; it.path = [folder stringByAppendingPathComponent:name]; it.dir = dir; it.kind = dir ? @"Folder" : @"Document"; it.size = 2;
    it.date = [NSDate dateWithTimeIntervalSince1970:1700000000];
    return it;
}
static NSArray<DMFinderItem *> *KListFn(NSString *path, BOOL hidden, NSError **err) {
    (void)hidden; (void)err;
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *n in gKFolders[path]) [a addObject:KItemAt(path, n)];
    return a;
}
static DMFinderItem *KItemForFn(NSString *path) {
    NSString *folder = path.stringByDeletingLastPathComponent;
    for (NSString *n in gKFolders[folder]) { DMFinderItem *it = KItemAt(folder, n); if ([it.path isEqualToString:path]) return it; }
    return nil;
}

static NSMutableDictionary<NSString *, id> *gKThumbAsks;
static NSMutableSet<NSString *> *gKThumbMade;
static UIImage *gKThumbImage;
static UIImage *KThumbFn(DMFinderItem *it, CGFloat side, void (^done)(void)) {
    NSString *ext = it.path.pathExtension.lowercaseString;
    if (it.dir || !([ext isEqualToString:@"jpg"] || [ext isEqualToString:@"pdf"])) return nil;
    NSString *key = [NSString stringWithFormat:@"%@|%.0f", it.path, side];
    if ([gKThumbMade containsObject:key]) return gKThumbImage;
    if (!gKThumbAsks[key]) gKThumbAsks[key] = done ? [done copy] : [NSNull null];
    return nil;
}
static int KDeliverThumbs(CGFloat side) {
    int n = 0;
    for (NSString *key in [gKThumbAsks allKeys]) {
        if (![key hasSuffix:[NSString stringWithFormat:@"|%.0f", side]]) continue;
        id done = gKThumbAsks[key]; [gKThumbAsks removeObjectForKey:key]; [gKThumbMade addObject:key];
        if ([done isKindOfClass:[NSNull class]]) continue;
        ((void (^)(void))done)(); n++;
    }
    return n;
}

#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gFinderOn (*MSBDFinderOnPtr())

static UIView *gKHost;
static BOOL gKLayerHidden;
@interface KLayer : UIWindow @end
@implementation KLayer - (BOOL)isKeyWindow { return YES; } - (void)makeKeyWindow {} @end

static void KSwizShow(DMNativeWindow *self, SEL _cmd) {
    (void)_cmd;
    if (![gNativeWindows containsObject:self]) [gNativeWindows addObject:self];
    if (self.superview != gKHost) [gKHost addSubview:self];
    self.hidden = NO;
    *MSBDNativeActivePtr() = self;
    if (gKLayerHidden) { gKLayerHidden = NO; [gKHost layoutIfNeeded]; }
}
static void KSwizActivate(DMNativeWindow *self, SEL _cmd) { (void)_cmd; *MSBDNativeActivePtr() = self; }

static void KSpin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSString *KFolder(NSString *n) { return [kKDocs stringByAppendingPathComponent:n]; }
static BOOL KListed(DMFinderWindow *w, NSString *folder) {
    for (int i = 0; i < 200; i++) {
        NSArray *all = [w msbd_testAll];
        if ([w.path isEqualToString:folder] && all && all.count == gKFolders[folder].count) return YES;
        KSpin(0.01);
    }
    return NO;
}
static void KScreenUpdate(void) { [gKHost layoutIfNeeded]; [gKHost.subviews makeObjectsPerformSelector:@selector(layoutIfNeeded)]; }
static NSInteger KRowOf(DMFinderWindow *w, NSString *path) {
    NSArray<DMFinderItem *> *items = [w msbd_testItems];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) if ([items[i].path isEqualToString:path]) return i;
    return NSNotFound;
}
static BOOL KShown(DMFinderWindow *w, NSString *path) {
    NSInteger i = KRowOf(w, path); if (i == NSNotFound) return NO;
    if ([w msbd_testIcons]) {
        UICollectionView *grid = [w msbd_testGrid];
        [grid layoutIfNeeded];
        NSIndexPath *ip = [NSIndexPath indexPathForItem:i inSection:0];
        UICollectionViewCell *c = [grid cellForItemAtIndexPath:ip];
        return [grid.indexPathsForSelectedItems containsObject:ip] && c && c.selected;
    }
    UITableView *list = [w msbd_testList];
    [list layoutIfNeeded];
    NSIndexPath *ip = [NSIndexPath indexPathForRow:i inSection:0];
    UITableViewCell *c = [list cellForRowAtIndexPath:ip];
    return [list.indexPathsForSelectedRows containsObject:ip] && c && c.selected;
}
static NSUInteger KShownCount(DMFinderWindow *w) {
    UITableView *list = [w msbd_testList]; UICollectionView *grid = [w msbd_testGrid];
    [list layoutIfNeeded]; [grid layoutIfNeeded];
    return [w msbd_testIcons] ? grid.indexPathsForSelectedItems.count : list.indexPathsForSelectedRows.count;
}
static BOOL KInView(DMFinderWindow *w, NSString *path) {
    NSInteger i = KRowOf(w, path); if (i == NSNotFound) return NO;
    UITableView *list = [w msbd_testList];
    [list layoutIfNeeded];
    return CGRectContainsRect(list.bounds, [list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]]);
}
static BOOL KLogged(NSString *line) { @synchronized (gKLog) { return [gKLog containsObject:line]; } }
static void KReset(BOOL layerHidden) {
    for (UIView *v in [gKHost.subviews copy]) [v removeFromSuperview];
    [gNativeWindows removeAllObjects];
    *MSBDNativeActivePtr() = nil;
    gKLayerHidden = layerHidden;
    [gKThumbAsks removeAllObjects]; [gKThumbMade removeAllObjects];
    @synchronized (gKLog) { [gKLog removeAllObjects]; }
}
static DMFinderWindow *KOpenOther(void) {
    MSBDFinderOpenLegacy(KFolder(@"other"), YES);
    DMFinderWindow *o = MSBDFinderFront();
    KListed(o, KFolder(@"other")); KScreenUpdate();
    return o;
}

static void KCrashed(int sig) {
    void *f[48]; int n = backtrace(f, 48);
    fprintf(stderr, "CRASH signal %d in step: %s\n", sig, gKStep);
    backtrace_symbols_fd(f, n, 2);
    _exit(99);
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    signal(SIGSEGV, KCrashed); signal(SIGBUS, KCrashed); signal(SIGILL, KCrashed); signal(SIGTRAP, KCrashed); signal(SIGABRT, KCrashed);
    @autoreleasepool {
        KSTEP("setup");
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(show)), (IMP)KSwizShow);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(activate)), (IMP)KSwizActivate);

        gKLog = [NSMutableArray array]; gNativeWindows = [NSMutableArray array];
        gMSBDStubLogHook = KLog;
        gMSBDTestFinderListFn = KListFn;
        gMSBDTestFinderItemForFn = KItemForFn;
        gMSBDTestFinderThumbFn = KThumbFn;
        gMSBDTestIdentitySort = YES;
        gMSBDTestFinderAlwaysWritable = YES;
        gMSBDTestSkipOpenWithIndex = YES;
        gMSBDStubUsableArea = CGRectMake(0, 0, 1366, 1024);
        gFinderOn = YES;

        gKThumbAsks = [NSMutableDictionary dictionary]; gKThumbMade = [NSMutableSet set];
        gKThumbImage = [[UIImage alloc] init];
        gNativeLayer = [[KLayer alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gKHost = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gNativeRotator = gKHost;
        NSMutableArray *longNames = [NSMutableArray array]; for (int i = 0; i < 60; i++) [longNames addObject:[NSString stringWithFormat:@"f%02d.txt", i]];
        gKFolders = @{ KFolder(@"MSBD-dltest"): @[@"test-first2.txt", @"test-folder/", @"test-later.txt", @"test-newest.txt", @"photo.jpg"],
                       KFolder(@"long"): longNames,
                       KFolder(@"other"): @[@"a.txt", @"b.txt"] };
        NSString *dl = KFolder(@"MSBD-dltest"), *newest = [dl stringByAppendingPathComponent:@"test-newest.txt"], *photo = [dl stringByAppendingPathComponent:@"photo.jpg"];
        NSString *later = [dl stringByAppendingPathComponent:@"test-later.txt"];

        // R1
        KSTEP("R1");
        KReset(NO); KOpenOther();
        MSBDTestFinderStackReveal(newest, NO);
        DMFinderWindow *w = MSBDFinderFront();
        KCheck(w && [w.path isEqualToString:dl] && gNativeWindows.count == 2 && KLogged(@"[finder] Downloads stack: Show in Enclosing Folder in a Finder window"),
               @"R1 Show in Enclosing Folder, another Finder window open: a NEW Finder window on the item's folder");
        KCheck(KListed(w, dl), @"R1 ... its listing lands before the screen's next update");
        KCheck([[w msbd_testSel] containsObject:newest] && ![w msbd_testSelectWhenListed], @"R1 ... the listing selected the item (_sel), the pending selection used");
        KScreenUpdate();
        KCheck(KShown(w, newest), @"R1 ... after the screen's update: test-newest.txt SHOWN selected in the list");
        KCheck(KShownCount(w) == 1, @"R1 ... and only it");

        // R2
        KSTEP("R2");
        KReset(YES);
        MSBDTestFinderStackReveal(newest, NO); w = MSBDFinderFront();
        KCheck(KListed(w, dl), @"R2 no native window open: a new window, its listing lands");
        KScreenUpdate();
        KCheck(KShown(w, newest) && KShownCount(w) == 1, @"R2 ... test-newest.txt shown selected, only it");

        // R3
        KSTEP("R3");
        KReset(NO); KOpenOther();
        MSBDFinderOpenLegacy(dl, YES); DMFinderWindow *open = MSBDFinderFront(); KListed(open, dl); KScreenUpdate();
        MSBDFinderOpenLegacy(KFolder(@"other"), YES); KListed(MSBDFinderFront(), KFolder(@"other")); KScreenUpdate();
        NSUInteger before = gNativeWindows.count;
        @synchronized (gKLog) { [gKLog removeAllObjects]; }
        [open msbd_setTestAll:nil];
        MSBDTestFinderStackReveal(newest, NO);
        KCheck(gNativeWindows.count == before && KLogged(@"[finder] Downloads stack: Show in Enclosing Folder in a Finder window"), @"R3 a window on the folder open: no new window, that one used");
        KListed(open, dl); KScreenUpdate();
        KCheck(KShown(open, newest) && KShownCount(open) == 1, @"R3 ... test-newest.txt shown selected");

        // R4
        KSTEP("R4");
        KReset(NO); KOpenOther();
        MSBDTestFinderStackReveal(later, YES); w = MSBDFinderFront();
        KListed(w, dl);
        UITextField *tf = [w msbd_testRenameField];
        UITableView *list = [w msbd_testList];
        NSInteger row = KRowOf(w, later);
        CGRect rr = row == NSNotFound ? CGRectNull : [list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
        KCheck(tf && tf.superview == list && [tf.text isEqualToString:@"test-later.txt"], @"R4 Rename, new window, listing first: the name is edited in place");
        KCheck(tf && list.bounds.size.width > 400 && tf.frame.size.width >= 150 && tf.frame.size.height >= 18 && !CGRectIsNull(rr) && CGRectContainsRect(rr, tf.frame),
               [NSString stringWithFormat:@"R4 ... in a list with its size, the field on the item's row (list %.0f wide, field %@)", list.bounds.size.width, tf ? NSStringFromCGRect(tf.frame) : @"none"]);
        KScreenUpdate();
        KCheck([w msbd_testRenameField] == tf && KShown(w, later), @"R4 ... after the screen's update: still editing, the row shown selected");

        // R5
        KSTEP("R5");
        KReset(NO); KOpenOther();
        NSString *f30 = [KFolder(@"long") stringByAppendingPathComponent:@"f30.txt"];
        MSBDTestFinderStackReveal(f30, NO); w = MSBDFinderFront();
        KListed(w, KFolder(@"long")); KScreenUpdate();
        KCheck(KInView(w, f30), @"R5 a 60-item folder, f30.txt revealed in a new window: its row in view");
        KCheck(KShown(w, f30), @"R5 ... and shown selected");

        // R6
        KSTEP("R6");
        KReset(YES);
        MSBDFinderOpenLegacy(dl, YES); w = MSBDFinderFront(); KListed(w, dl); KScreenUpdate();
        [w msbd_testSetSelection:@[later] anchor:later];
        KCheck(KShown(w, later), @"R6 an item selected by a click: shown selected");
        CGRect fr = w.frame; fr.size.width += 140.0; w.frame = fr; KScreenUpdate();
        KCheck(KShown(w, later) && KShownCount(w) == 1, @"R6 ... the window made wider: still shown selected, only it");
        fr.size.width -= 200.0; w.frame = fr; KScreenUpdate();
        KCheck(KShown(w, later) && KShownCount(w) == 1, @"R6 ... and narrower: still shown selected, only it");

        // R7: thumbnail arrives in list view
        KSTEP("R7");
        KReset(YES);
        MSBDFinderOpenLegacy(dl, YES); w = MSBDFinderFront(); KListed(w, dl); KScreenUpdate();
        [w msbd_testSetSelection:@[photo, later] anchor:photo];
        KCheck(KShown(w, photo) && KShown(w, later) && KShownCount(w) == 2, @"R7 photo.jpg and test-later.txt selected in list view");
        int delivered = KDeliverThumbs(18.0); KScreenUpdate();
        KCheck(delivered == 1 && KShown(w, photo) && KShown(w, later) && KShownCount(w) == 2, @"R7 ... photo.jpg's thumbnail arrives (reloads its row): both stay shown selected");

        // R8: icon view + thumbnail arrives in icon view
        KSTEP("R8");
        [w dm_setIcons:YES]; KScreenUpdate();
        KCheck(KShown(w, photo) && KShown(w, later) && KShownCount(w) == 2, @"R8 switched to icon view: both shown selected in the grid");
        delivered = KDeliverThumbs(56.0); KScreenUpdate();
        KCheck(delivered == 1 && KShown(w, photo) && KShown(w, later) && KShownCount(w) == 2, @"R8 ... photo.jpg's 56 pt icon thumbnail arrives: both stay shown selected in the grid");

        printf("%d PASS, %d FAIL\n", gKPasses, gKFails);
        fflush(stdout);
        _exit(gKFails > 98 ? 98 : gKFails);
    }
    return 0;
}
