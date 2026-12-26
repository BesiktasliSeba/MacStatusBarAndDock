// FinderProgress.h -- included by MSBDNativeWindowFinder.m before the Finder window: Finder's progress window, one row for each copy, move, Empty Trash,
// Delete, Compress and archive opened, as a Mac's Finder has it. The words and the time left: common/ProgressRule.h.
#include "../common/ProgressRule.h"

// ==== the progress window =====================================================================================================================
// Shown when something takes longer than a second (or has a question), never over an app the user went on to. Its red light puts it away; the work
// goes on. Every row has its own x.
@interface DMTask : NSObject { @public const void *front, *app; _Atomic int stop; _Atomic unsigned long long done, total; _Atomic unsigned count; }
@property (nonatomic, copy) NSString *title, *word;         // ("Expanding “x.zip”"; the window's title for it: "Expand")
@property (atomic) BOOL counts;                             // (done / total are items, not bytes)
@property (nonatomic, copy) void (^onStop)(void), (^drop)(void);   // (drop: takes the question it has open away, as its Cancel)
@property (atomic) BOOL waits;                              // (another job is still at work: Finder's file work goes one after the other)
@property (nonatomic) BOOL over, asks;                      // (asks: a question of its stands in this window)
@property (nonatomic) CFTimeInterval began;
@end
@interface DMTaskRow : UIView
@property (nonatomic, strong) DMTask *task;
- (void)dm_read;
@end
@interface DMProgressWindow : DMNativeWindow
@end
static DMProgressWindow *gProgressWindow;
static NSMutableArray<DMTask *> *gTasks;      // (main thread)
static BOOL gProgressPutAway;                 // (its red light was tapped: it stays away until something new begins)
static NSString *DMBytes(unsigned long long n) { return [NSByteCountFormatter stringFromByteCount:(long long)MIN(n, (unsigned long long)INT64_MAX) countStyle:NSByteCountFormatterCountStyleFile]; }

@implementation DMTask
- (void)dm_stop { atomic_store(&stop, 1); void (^s)(void) = self.onStop, (^d)(void) = self.drop; self.onStop = nil; self.drop = nil; if (d) d(); if (s) s(); }
@end
static void DMTaskAsks(DMTask *t, DMNativeWindow *w) {   // (its question is the sheet in w)
    DMNativeSheet *sh = nil; for (UIView *v in w.subviews) if ([v isKindOfClass:DMNativeSheet.class]) sh = (DMNativeSheet *)v;
    __weak DMNativeSheet *ws = sh; t.drop = ^{ DMNativeSheet *k = ws; if (k.then || k.cancelled) [k dm_cancel]; };
}
@implementation DMTaskRow { UILabel *_t, *_s; UIProgressView *_bar; UIButton *_x; MSBDEta _eta; NSString *_said; UIActivityIndicatorView *_spin; }
- (instancetype)initWithTask:(DMTask *)task {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 420, 62)])) {
        self.task = task;
        _t = [UILabel new]; _t.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium]; _t.lineBreakMode = NSLineBreakByTruncatingMiddle; _t.text = task.title;
        _s = [UILabel new]; _s.font = [UIFont monospacedDigitSystemFontOfSize:11.0 weight:UIFontWeightRegular]; _s.textColor = [UIColor secondaryLabelColor]; _s.lineBreakMode = NSLineBreakByTruncatingTail;
        _bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium]; _spin.hidesWhenStopped = YES; _spin.transform = CGAffineTransformMakeScale(0.7, 0.7);
        _x = [UIButton buttonWithType:UIButtonTypeSystem]; [_x setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal]; _x.tintColor = [UIColor tertiaryLabelColor];
        _x.accessibilityLabel = [@"Stop " stringByAppendingString:task.title ?: @""]; [_x addTarget:self action:@selector(dm_x) forControlEvents:UIControlEventTouchUpInside];
        for (UIView *v in @[_t, _s, _bar, _spin, _x]) [self addSubview:v];
        [self dm_read];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    _t.frame = CGRectMake(16, 8, w - 32, 17); _bar.frame = CGRectMake(16, 33, w - 32 - 36, 4); _spin.center = CGPointMake(24, 34); _x.frame = CGRectMake(w - 48, 13, 44, 44); _s.frame = CGRectMake(16, 41, w - 32 - 36, 15);
}
- (void)dm_x { _x.enabled = NO; _s.text = @"Stopping…"; DMLog(@"[finder] progress: stopped by its x"); [self.task dm_stop]; }
- (void)dm_read {
    DMTask *k = self.task; unsigned long long d = atomic_load(&k->done), t = atomic_load(&k->total); CFTimeInterval now = CACurrentMediaTime();
    BOOL known = t > 0;
    _bar.hidden = !known; if (known) [_spin stopAnimating]; else if (!_spin.isAnimating) [_spin startAnimating];
    if (known) { float f = (float)((double)MIN(d, t) / (double)t); if (fabsf(f - _bar.progress) > 0.0005f) [_bar setProgress:f animated:self.window != nil && f > _bar.progress]; }
    if (!_x.enabled || atomic_load(&k->stop)) return;
    MSBDEtaFeed(&_eta, now, d);
    char left[64]; MSBDEtaText(MSBDEtaLeft(&_eta, now, d, t), left, sizeof left);
    NSString *s;
    if (k.asks) s = @"Waiting for an answer…";
    else if (k.waits) s = @"Waiting for the operation before it…";
    else if (k.counts) s = known ? [NSString stringWithFormat:@"%llu of %llu items", d, t] : @"Preparing…";
    else if (known) s = d >= t ? @"Finishing…" : [NSString stringWithFormat:@"%@ of %@ – %@", DMBytes(d), DMBytes(t), @(left)];
    else { unsigned n = atomic_load(&k->count); s = n ? [NSString stringWithFormat:@"%u items – %@", n, DMBytes(d)] : @"Preparing…"; }
    if (![s isEqualToString:_said]) { _said = s; _s.text = s; self.accessibilityValue = s; }
}
@end
@implementation DMProgressWindow { NSMutableArray<DMTaskRow *> *_rows; NSTimer *_tick; }
+ (instancetype)dm_window {
    CGRect desk = DMNativeDesktop();
    CGRect f = CGRectMake(CGRectGetMidX(desk) - 210, CGRectGetMinY(desk) + desk.size.height * 0.18, 420, 30 + 62);
    DMProgressWindow *w = [[DMProgressWindow alloc] initWithTitle:@"Finder" frame:f];
    w.appName = @"Finder"; w.resizable = NO; w.minSize = CGSizeMake(300, 60);
    w->_rows = [NSMutableArray array];
    w.contentView.backgroundColor = [UIColor systemBackgroundColor]; w.contentView.clipsToBounds = YES;
    return w;
}
- (void)dm_ticks:(BOOL)on {   // (its rows are read five times a second, only while they can be seen)
    [_tick invalidate]; _tick = nil; if (!on) return;
    __weak DMProgressWindow *ws = self; _tick = [NSTimer scheduledTimerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *t) { DMProgressWindow *s = ws; if (!s) { [t invalidate]; return; } for (DMTaskRow *r in s->_rows) [r dm_read]; }];
}
- (void)setHidden:(BOOL)h { BOOL was = self.hidden; [super setHidden:h]; if (h != was && _rows) [self dm_ticks:!h]; }
- (void)show { [super show]; [self dm_ticks:YES]; }
- (BOOL)dm_comesLast { return YES; }
- (void)close { [self dm_ticks:NO]; if (gProgressWindow == self) gProgressWindow = nil; if (gTasks.count) gProgressPutAway = YES; DMNativeQuietly(!DMNativeInUse(self), ^{ [super close]; }); }   // (its job ended: only when it was the active window another one is that now)
- (void)dm_rowsNow {   // (its rows are the tasks that run: new ones spring in, ended ones go, the window grows and shrinks with them)
    BOOL first = !_rows.count; CGFloat w = self.bounds.size.width;
    for (DMTaskRow *r in [_rows copy]) if (![gTasks containsObject:r.task]) {
        [_rows removeObject:r]; MSBAnimate(0.18, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ r.alpha = 0; }, ^(BOOL f) { [r removeFromSuperview]; });
    }
    for (DMTask *t in gTasks) {
        DMTaskRow *have = nil; for (DMTaskRow *r in _rows) if (r.task == t) have = r;
        if (have) continue;
        DMTaskRow *r = [[DMTaskRow alloc] initWithTask:t]; r.frame = CGRectMake(0, _rows.count * 62.0, w, 62); if (!first) r.alpha = 0; [_rows addObject:r]; [self.contentView addSubview:r];
    }
    DMTask *one = gTasks.count == 1 ? gTasks.firstObject : nil;
    self.title = one ? one.word : [NSString stringWithFormat:@"%lu Operations", (unsigned long)gTasks.count];
    // (a question needs its room: the sheet lies over the rows)
    CGFloat h = self.titleBarHeight + MAX(1, _rows.count) * 62.0; if ([self hasSheet]) h = MAX(h, 250.0);
    CGRect f = self.frame; f.size.height = MIN(h, DMNativeDesktop().size.height);
    void (^lay)(void) = ^{ self.frame = f; NSUInteger i = 0; for (DMTaskRow *r in self->_rows) { r.frame = CGRectMake(0, i++ * 62.0, w, 62); r.alpha = 1; } [self layoutIfNeeded]; };
    if (first || !self.window) lay(); else MSBAnimate(0.35, 0, 0.86, UIViewAnimationOptionAllowUserInteraction, lay, nil);
}
- (void)dm_askTitle:(NSString *)t message:(NSString *)m field:(NSString *)f action:(NSString *)a then:(void (^)(NSString *))then cancel:(void (^)(void))cancel {
    __weak DMProgressWindow *ws = self;
    CGRect big = self.frame; big.size.height = MAX(big.size.height, 250.0); self.frame = big;
    [self sheetTitle:t message:m field:f action:a destructive:NO then:^(NSString *x) { then(x); [ws performSelector:@selector(dm_rowsNow) withObject:nil afterDelay:0.2]; } cancel:^{ cancel(); [ws performSelector:@selector(dm_rowsNow) withObject:nil afterDelay:0.2]; }];
}
@end
// (Finder or the desktop is in front: an app the user is in is not covered -- also not for a job of a Finder window on another display, whose progress window
//  would come on the iPad. Behind the Lock Screen no app is in front either: it waits for the unlock)
static BOOL DMProgressMayShow(void) { return !MSBDKeysLocked() && (gNativeActive != nil || DMActiveApp() == nil); }
static BOOL DMProgressWaits(void) { for (DMTask *t in gTasks) if (t.asks) return YES; return gNativeActive.hasSheet; }   // (a question is being answered: nothing comes over it)
// The window on top of the others, never the active one by itself. now: a job has a question in it.
static void DMProgressShow(BOOL now) {
    if (!gFinderOn) return;   // (switched off while it works, also by the crash guard: what runs ends, no window comes, a question is answered with Cancel)
    if (!gTasks.count || (!now && (gProgressPutAway || !DMProgressMayShow() || DMProgressWaits()))) return;
    DM_FEATURE_MARK("finder-progress");
    BOOL made = !gProgressWindow; if (made) gProgressWindow = [DMProgressWindow dm_window];
    [gProgressWindow dm_rowsNow];
    // (a question in it: also up from behind another window of ours, and back from its way into the Dock. It stayed there, unseen, and the job waited for good, 817)
    if (made || gProgressWindow.hidden || (now && !DMNativeInUse(gProgressWindow))) DMNativeQuietly(YES, ^{ [gProgressWindow show]; });
}
// A question of a job that was asked for a moment ago, with no Finder window it could stand in (the Dock's Downloads, the desktop, Quick Look), and nothing
// else done since: the person is waiting for it, so it comes in front and takes the keys. (It came behind the app in front, where nobody could reach it)
static BOOL DMTaskFresh(DMTask *t) {
    if (MSBDKeysLocked() || DMNativeTypedIn(gNativeActive)) return NO;
    if (DMNativeInUse(gProgressWindow)) return YES;   // (its last question was answered there just now)
    return CACurrentMediaTime() - t.began < 5.0 && t->front == (__bridge const void *)gNativeActive && t->app == (__bridge const void *)DMActiveApp() && !gNativeActive.hasSheet;
}
// The window while a question in it waits and it isn't the one in use: a tap on Finder in the Dock leads there first.
static DMNativeWindow *DMProgressAsking(void) {
    if (!gProgressWindow || DMNativeInUse(gProgressWindow)) return nil;
    for (UIView *v in gProgressWindow.subviews) if ([v isKindOfClass:DMNativeSheet.class] && (((DMNativeSheet *)v).then || ((DMNativeSheet *)v).cancelled)) return gProgressWindow;
    return nil;
}
static void DMProgressToFront(void) {
    if (gProgressWindow.hidden || gProgressWindow.dm_wasMinimized) [gProgressWindow show]; else [gProgressWindow activate];
    for (UIView *v in gProgressWindow.subviews) if ([v isKindOfClass:DMNativeSheet.class]) [((DMNativeSheet *)v).field becomeFirstResponder];
}
// What a job has to say in w: quietly when the user is in an app by now, or types in another window of ours.
static void DMTaskSays(DMNativeWindow *w, dispatch_block_t say) { DMNativeQuietly(!DMProgressMayShow() || (gNativeActive != w && DMNativeTypedIn(gNativeActive)), say); }
static DMTask *DMTaskBegin(NSString *word, NSString *title, void (^onStop)(void)) {
    DM_FEATURE_MARK("finder-progress");
    DMTask *t = [DMTask new]; t.word = word; t.title = title; t.onStop = onStop; t.began = CACurrentMediaTime(); t->front = (__bridge const void *)gNativeActive; t->app = (__bridge const void *)DMActiveApp();
    if (!gTasks) gTasks = [NSMutableArray array];
    [gTasks addObject:t]; gProgressPutAway = NO;
    if (gProgressWindow) [gProgressWindow dm_rowsNow];
    __block void (^look)(void); __weak DMTask *wt = t;
    look = ^{ DMTask *k = wt; if (!k || k.over || gProgressWindow || gProgressPutAway) { look = nil; return; } DMProgressShow(NO); if (!gProgressWindow) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), look ?: ^{}); else look = nil; };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), look);
    return t;
}
static void DMTaskEnd(DMTask *t) {
    if (!t || t.over) return;
    t.over = YES; t.onStop = nil; [gTasks removeObject:t];
    if (!gProgressWindow) return;
    if (gTasks.count) [gProgressWindow dm_rowsNow]; else [gProgressWindow close];
}

// Finder's own jobs: their words, and what their bar counts -- bytes when something goes to another disk, items otherwise (within one disk a copy is a
// clone and a move a rename). Main thread; DMFinderTaskSizes and DMFinderTaskCount on the file queue, at the job's start.
static NSString *DMFinderFolderTitle(NSString *dir) {   // (a folder's name as its window shows it)
    NSString *n = DMFinderNorm(dir);
    NSDictionary *app = DMFinderAppFolderAt(n), *drive = DMFinderDriveInfo(n);
    return app[@"t"] ?: drive[@"t"] ?: [n isEqualToString:kFinderTrash] ? @"Trash" : [n isEqualToString:kFinderICloud] ? @"iCloud Drive" : [n isEqualToString:DMFinderNorm(DMFinderOnMyIPad() ?: @"/")] ? @"On My iPad" : n.lastPathComponent;
}
static DMTask *DMFinderTaskFor(NSString *kind, NSArray<NSString *> *paths, NSString *dir) {
    NSString *what = paths.count == 1 ? [NSString stringWithFormat:@"“%@”", [paths[0] lastPathComponent]] : [NSString stringWithFormat:@"%lu items", (unsigned long)paths.count];
    NSString *into = dir.length ? [NSString stringWithFormat:@" to “%@”", DMFinderFolderTitle(dir)] : @"";
    NSArray *w = @{ @"move": @[@"Move", @"Moving "], @"trash": @[@"Move to Trash", @"Moving "], @"putback": @[@"Put Back", @"Putting back "], @"duplicate": @[@"Duplicate", @"Duplicating "], @"delete": @[@"Delete", @"Deleting "],
                     @"empty": @[@"Empty Trash", @"Emptying the Trash"], @"replace": @[@"Copy", @"Copying "] }[kind] ?: @[@"Copy", @"Copying "];
    if ([kind isEqualToString:@"trash"]) into = @" to the Trash";
    DMTask *t = DMTaskBegin(w[0], [kind isEqualToString:@"empty"] ? w[1] : [NSString stringWithFormat:@"%@%@%@", w[1], what, into], nil);
    t.waits = gTasks.count > 1;
    return t;
}
static void DMFinderTaskCount(DMTask *t, NSUInteger n) { t.counts = YES; t.waits = NO; atomic_store(&t->total, (unsigned long long)n); }
static NSDictionary<NSString *, NSNumber *> *DMFinderTaskSizes(DMTask *t, NSString *kind, NSArray<NSString *> *paths, NSString *dir) {
    t.waits = NO;
    NSMutableDictionary *sizes = [NSMutableDictionary dictionary]; unsigned long long sum = 0;
    for (NSString *p in paths) {
        if (atomic_load(&t->stop)) break;
        NSString *to = [kind isEqualToString:@"putback"] ? DMFinderOrigin(p).stringByDeletingLastPathComponent : dir;
        struct stat a, b;
        if (!to.length || lstat(p.fileSystemRepresentation, &a) != 0 || stat(to.fileSystemRepresentation, &b) != 0 || !MSBD_FINDER_OTHER_DISK(a.st_dev, b.st_dev)) continue;
        unsigned long long n = S_ISDIR(a.st_mode) ? (unsigned long long)MAX(0LL, DMFDFolderSizeUntil(p, UINT64_MAX, &t->stop)) : S_ISREG(a.st_mode) ? (unsigned long long)a.st_size : 0;
        sizes[p] = @(n); sum += n;
    }
    if (sum) atomic_store(&t->total, sum); else DMFinderTaskCount(t, paths.count);
    return sizes;
}
