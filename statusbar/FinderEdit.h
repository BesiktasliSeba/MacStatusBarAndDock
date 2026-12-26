// FinderEdit.h -- included by MSBDNativeWindowFinder.m after the Finder window: a Mac Finder's everyday file work. The question when a name is taken
// (Replace, Keep Both, Stop), Redo, Move Item Here, New Folder with Selection, Rename N Items, aliases, the question about a new extension, and the
// keys: type to select, Tab, Shift and Option with the arrows, Home, End, the Page keys, the Go keys and the Trash's. The rules without a window:
// common/FinderNames.h and common/SelectRule.h (Mac-tested, tools/test-findernames.sh).

// (571: iCloud Drive's own versions of these two are in MSBDNativeWindowFinder.m then, and this pair goes: inside iCloud Drive iCloud moves an item
// itself and decides its name, and a folder that is here by name only gets its names first)
static NSError *DMFinderMoveNow(NSString *src, NSString *__strong *dst) { return DMFinderTransfer(src, *dst, NO, DMFinderOtherVolume(src, (*dst).stringByDeletingLastPathComponent)); }
static NSError *DMFinderFilled(NSString *dir) { return nil; }

// ---- sheets with more in them ----
static DMNativeSheet *DMSheetOf(DMNativeWindow *w) { DMNativeSheet *sh = nil; for (UIView *v in w.subviews) if ([v isKindOfClass:DMNativeSheet.class]) sh = (DMNativeSheet *)v; return sh; }
static UIView *DMSheetInside(DMNativeSheet *sh) { return ((UIVisualEffectView *)sh.panel).contentView; }
enum { DM_SHEET_CANCEL = 71, DM_SHEET_OK = 72 };   // (the buttons' tags, set where the sheet is made)
// A view between the sheet's text and its buttons: they go down by its height.
static void DMSheetInsert(DMNativeSheet *sh, UIView *v) {
    UIView *in = DMSheetInside(sh); UIView *ok = [in viewWithTag:DM_SHEET_OK], *no = [in viewWithTag:DM_SHEET_CANCEL];
    if (!ok || !no) return;
    CGFloat h = v.bounds.size.height + 12.0;
    v.frame = CGRectMake(18, ok.frame.origin.y, in.bounds.size.width - 36, v.bounds.size.height);
    for (UIView *b in @[ok, no]) b.frame = CGRectOffset(b.frame, 0, h);
    CGRect b = sh.panel.bounds; b.size.height += h; sh.panel.bounds = b; sh.panel.center = CGPointMake(sh.panel.center.x, sh.panel.center.y + h / 2.0);
    [in addSubview:v];
}
static UIButton *DMSheetSay(DMNativeSheet *sh, NSInteger tag, NSString *title) { UIButton *b = (UIButton *)[DMSheetInside(sh) viewWithTag:tag]; [b setTitle:title forState:UIControlStateNormal]; b.titleLabel.adjustsFontSizeToFitWidth = YES; b.titleLabel.minimumScaleFactor = 0.8; return b; }
// The window a question of w's stands in: w itself, or -- for the desktop's files, a drop from the Dock, a window too small for it -- one of its own, as
// a Mac's Finder shows it there. DMFinderAsked closes that one again.
static DMNativeWindow *DMFinderAskWindow(CGFloat need) {
    CGRect d = DMNativeDesktop();
    DMNativeWindow *a = [[DMNativeWindow alloc] initWithTitle:@"Finder" frame:CGRectMake(CGRectGetMidX(d) - 210, CGRectGetMinY(d) + MAX(8.0, (d.size.height - need) * 0.3), 420, need + 30)];
    a.appName = @"Finder"; a.resizable = NO; a.minimizable = NO; a.contentView.backgroundColor = UIColor.systemBackgroundColor;
    return a;
}
static DMNativeWindow *DMFinderAskOn(DMFinderWindow *w, CGFloat need) {
    if (DMFinderSeen(w) && w.bounds.size.height - w.titleBarHeight >= need) return w;
    DMNativeWindow *a = DMFinderAskWindow(need);
    [a show];
    return a;
}
// What a job says that has no window to say it in (the desktop's, the Downloads stack's, one whose window was closed), while the user is in an app or types elsewhere:
// in such a window of its own, behind what is in front and without the keys. It came as a dialog over the app, took its keys and its touches (817).
static void DMFinderSayQuietly(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) {
    if (!gFinderOn) { DMLog(@"[finder] said with Finder off: nobody can see it"); if (cancel) cancel(); return; }
    DMNativeWindow *a = DMFinderAskWindow(230); NSUInteger others = 0;
    for (DMNativeWindow *w in gNativeWindows) if ([w isMemberOfClass:DMNativeWindow.class] && [w.appName isEqualToString:@"Finder"]) others++;
    a.frame = CGRectOffset(a.frame, 24.0 * (others % 6), 24.0 * (others % 6));
    DMNativeQuietly(YES, ^{
        [a show];
        [a sheetTitle:title message:message field:nil action:action destructive:destructive then:^(NSString *t) { [a close]; if (then) then(t); } cancel:^{ [a close]; if (cancel) cancel(); }];
    });
}
// A button of the sheet's own kind beside its two; `go` runs as the sheet's action does.
static UIButton *DMSheetButton(DMNativeSheet *sh, NSString *title, UIButton *like, void (^go)(void)) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem]; [b setTitle:title forState:UIControlStateNormal]; b.frame = like.frame;
    b.titleLabel.font = like.titleLabel.font; b.titleLabel.adjustsFontSizeToFitWidth = YES; b.titleLabel.minimumScaleFactor = 0.8; b.layer.cornerRadius = 6.0; b.clipsToBounds = YES; b.backgroundColor = like.backgroundColor;
    [b setTitleColor:UIColor.labelColor forState:UIControlStateNormal]; [b setTitleColor:UIColor.tertiaryLabelColor forState:UIControlStateDisabled];
    __weak DMNativeSheet *ws = sh;
    [b addAction:[UIAction actionWithHandler:^(UIAction *x) { DMNativeSheet *k = ws; if (!k.then) return; k.then = ^(NSString *t) { go(); }; [k dm_ok]; }] forControlEvents:UIControlEventTouchUpInside];
    [DMSheetInside(sh) addSubview:b];
    return b;
}
static void DMFinderAsked(DMNativeWindow *on, DMFinderWindow *w) { if (on != w) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [on close]; }); }

// ---- Redo's list, and what Undo and Redo do ----
static BOOL DMFinderGoesBack(NSString *kind, NSString *src) { return [@[@"move", @"rename", @"trash", @"putback"] containsObject:kind] || ([kind isEqualToString:@"group"] && src.length); }   // (Undo takes it back; what an operation made goes to the Trash instead)
static NSArray<NSString *> *DMFinderSide(NSArray<NSArray<NSString *> *> *pairs, NSUInteger i) { NSMutableArray *a = [NSMutableArray array]; for (NSArray *p in pairs) [a addObject:p[i]]; return a; }   // (0: where they were, 1: where they are)
static void DMFinderClipboardFollow(NSArray<NSArray<NSString *> *> *pairs) {   // (what was copied and then moved is still what Paste means, as with a Mac's file references)
    for (NSArray *pr in pairs) { NSUInteger i = [gFinderClipboard indexOfObject:pr[0]]; if (gFinderClipboard && i != NSNotFound) gFinderClipboard[i] = pr[1]; }
}
// Several items get new names at once, on the file queue, each when its name is free (common/FinderNames.h MSBDRenameSteps). It stops at the first that
// can't: those before it have their new names, the others their old ones. done: the pairs that hold afterwards.
static NSError *DMFinderRenameMany(NSArray<NSArray<NSString *> *> *pairs, NSMutableArray *done) {
    NSArray *was = [DMFinderSide(pairs, 0) valueForKey:@"lastPathComponent"], *now = [DMFinderSide(pairs, 1) valueForKey:@"lastPathComponent"]; NSString *aside = nil; NSArray *whose = nil;
    for (NSArray<NSNumber *> *st in MSBDRenameSteps(was, now)) @autoreleasepool {
        NSArray<NSString *> *p = pairs[st[0].unsignedIntegerValue]; int how = st[1].intValue; NSError *e = nil; struct stat st0;
        NSString *a = how == MSBD_STEP_BACK ? aside : p[0], *to = how == MSBD_STEP_ASIDE ? DMFinderFreeName(p[0].stringByDeletingLastPathComponent, MSBDNameAside(p[0].lastPathComponent, lstat(p[0].fileSystemRepresentation, &st0) == 0 && S_ISDIR(st0.st_mode)), @"") : p[1];
        if (DMFinderTaken(to) && !DMFinderSameItem(a, to)) e = DMFinderError([NSString stringWithFormat:@"The name “%@” is already taken.", to.lastPathComponent]);
        if (!e) e = DMFinderDriveGoneError(DMFinderMoveNow(a, &to), @[a]);
        if (!e) { if (how == MSBD_STEP_ASIDE) { aside = to; whose = p; } else { [done addObject:@[p[0], DMFinderNorm(to)]]; if (how == MSBD_STEP_BACK) aside = nil; } continue; }
        if (aside) {   // (the one that stepped aside: its own name if nobody has it yet, else its new one, else it stays readable beside)
            NSString *home = !DMFinderTaken(whose[0]) ? whose[0] : !DMFinderTaken(whose[1]) ? whose[1] : aside;
            if (home != aside && DMFinderMoveNow(aside, &home)) home = aside;
            if (![home isEqualToString:whose[0]]) [done addObject:@[whose[0], DMFinderNorm(home)]];
        }
        return e;
    }
    return nil;
}
static NSString *DMFinderPlace(NSString *title) { for (NSDictionary *sec in DMFinderSidebar()) for (NSDictionary *r in sec[@"rows"]) if ([r[@"t"] isEqualToString:title]) return r[@"p"]; return nil; }

// ---- the sheet of Rename N Items ----
@interface DMRenameForm : UIView <UITextFieldDelegate>
@property (nonatomic, strong) MSBDRenameSpec *spec;
@property (nonatomic, copy) NSString *(^example)(MSBDRenameSpec *s);   // (the first item's new name)
@property (nonatomic, weak) DMNativeSheet *sheet;
@end
@implementation DMRenameForm { UISegmentedControl *_mode, *_format, *_where; UITextField *_a, *_b, *_n; UILabel *_ex; }
- (UITextField *)dm_field:(NSString *)hint { UITextField *f = [UITextField new]; f.borderStyle = UITextBorderStyleRoundedRect; f.font = [UIFont systemFontOfSize:13.0]; f.placeholder = hint; f.accessibilityLabel = hint; f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.smartDashesType = UITextSmartDashesTypeNo; f.smartQuotesType = UITextSmartQuotesTypeNo; f.returnKeyType = UIReturnKeyDone; f.clearButtonMode = UITextFieldViewModeWhileEditing; f.delegate = self; [f addTarget:self action:@selector(dm_changed) forControlEvents:UIControlEventEditingChanged]; [self addSubview:f]; return f; }
- (UISegmentedControl *)dm_choice:(NSArray *)titles label:(NSString *)label { UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:titles]; s.selectedSegmentIndex = 0; s.accessibilityLabel = label; [s addTarget:self action:@selector(dm_changed) forControlEvents:UIControlEventValueChanged]; [self addSubview:s]; return s; }
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.spec = [MSBDRenameSpec new]; self.spec.start = 1;
        _mode = [self dm_choice:@[@"Replace Text", @"Add Text", @"Format"] label:@"What to do"];
        _format = [self dm_choice:@[@"Index", @"Counter", @"Date"] label:@"Name format"];
        _where = [self dm_choice:@[@"After Name", @"Before Name"] label:@"Where"];
        _a = [self dm_field:@"Find"]; _b = [self dm_field:@"Replace with"]; _n = [self dm_field:@"Start numbers at"]; _n.text = @"1"; _n.keyboardType = UIKeyboardTypeNumberPad; _n.textAlignment = NSTextAlignmentRight;
        _ex = [UILabel new]; _ex.font = [UIFont systemFontOfSize:12.0]; _ex.textColor = UIColor.secondaryLabelColor; _ex.lineBreakMode = NSLineBreakByTruncatingMiddle; [self addSubview:_ex];
        [self dm_changed];
    }
    return self;
}
- (UITextField *)dm_first { return _a; }
- (void)dm_take:(MSBDRenameSpec *)s {   // (what was typed the last time)
    if (!s) return;
    _mode.selectedSegmentIndex = s.mode; _format.selectedSegmentIndex = s.format; _where.selectedSegmentIndex = s.before ? 1 : 0;
    _a.text = s.mode == MSBD_REN_REPLACE ? s.find : s.text; _b.text = s.with; _n.text = [NSString stringWithFormat:@"%lld", s.start];
    [self dm_changed];
}
- (NSArray<UITextField *> *)dm_fields { NSMutableArray *a = [NSMutableArray array]; for (UITextField *f in @[_a, _b, _n]) if (!f.hidden) [a addObject:f]; return a; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width; int m = self.spec.mode;
    _mode.frame = CGRectMake(0, 0, w, 28);
    _format.frame = CGRectMake(0, 38, w, 28);
    _a.frame = m == MSBD_REN_FORMAT ? CGRectMake(0, 76, w - 88, 28) : CGRectMake(0, 38, w, 28);
    _n.frame = CGRectMake(w - 80, 76, 80, 28);
    _b.frame = CGRectMake(0, 76, w, 28);
    _where.frame = CGRectMake(0, m == MSBD_REN_FORMAT ? 114 : 76, w, 28);
    _ex.frame = CGRectMake(0, 150, w, 16);
}
- (void)dm_changed {
    MSBDRenameSpec *s = self.spec; int was = s.mode;
    s.mode = (int)_mode.selectedSegmentIndex; s.format = (int)_format.selectedSegmentIndex; s.before = _where.selectedSegmentIndex == 1;
    s.find = _a.text; s.with = _b.text; s.text = _a.text; s.start = MIN(MAX(_n.text.longLongValue, 0LL), 999999999LL);
    _a.placeholder = _a.accessibilityLabel = s.mode == MSBD_REN_REPLACE ? @"Find" : s.mode == MSBD_REN_ADD ? @"Text to add" : @"Name";
    _b.hidden = s.mode != MSBD_REN_REPLACE; _format.hidden = s.mode != MSBD_REN_FORMAT; _where.hidden = s.mode == MSBD_REN_REPLACE; _n.hidden = s.mode != MSBD_REN_FORMAT || s.format == MSBD_REN_DATE;
    if (was != s.mode) [self setNeedsLayout];
    _ex.text = self.example ? [@"Example: " stringByAppendingString:self.example(s) ?: @""] : @"";
}
- (NSArray<UIKeyCommand *> *)keyCommands { UIKeyCommand *k = [UIKeyCommand keyCommandWithInput:@"\t" modifierFlags:0 action:@selector(dm_next)]; if (@available(iOS 15.0, *)) k.wantsPriorityOverSystemBehavior = YES; return @[k]; }   // (Tab: the next field)
- (void)dm_next { NSArray *f = [self dm_fields]; NSUInteger i = NSNotFound; for (NSUInteger k = 0; k < f.count; k++) if ([f[k] isFirstResponder]) i = k; if (f.count) [f[i == NSNotFound ? 0 : (i + 1) % f.count] becomeFirstResponder]; }
- (BOOL)textFieldShouldReturn:(UITextField *)tf { [self.sheet dm_ok]; return NO; }
@end

// May the one that is there make room for p? Never one that holds p itself, nor one that is not the user's to change, nor where there is no Trash for it.
static BOOL DMFinderMayReplace(NSString *there, NSString *p) {
    if (!DMFinderCanChange(there) || DMFinderInside(DMFinderRealItem(p), DMFinderRealItem(there))) return NO;
    return !DMFinderInICloud(there) || [NSFileManager.defaultManager fileExistsAtPath:DMFinderICloudTrash()];
}
static int DMFinderMakeLink(const char *target, DMFinderSpot *d) { return MSBDLinkMake(target, d->up, DMFinderLeaf(d), MSBDArchReady() ? MSBDArchFolder().fileSystemRepresentation : NULL); }   // (the folder: the archives' own, mobile's alone)
// An alias, made as every change in iCloud Drive and the apps' folders: iPadOS is told.
static BOOL DMFinderLink(NSString *target, NSString *to) {
    NSError *no = nil; DMFinderSpot *d = DMFinderSpotOf(to, DM_INTO, gFinderWays, &no); if (!d) return NO;
    if (!DMFinderCoordinated(to)) return DMFinderMakeLink(target.fileSystemRepresentation, d) == 0;
    __block BOOL ok = NO; NSError *e = nil;
    [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:[NSURL fileURLWithPath:to] options:0 error:&e byAccessor:^(NSURL *u) { ok = DMFinderMakeLink(target.fileSystemRepresentation, d) == 0; }];
    return ok;
}
@implementation DMFinderWindow (Edit)
// ---- the name is taken ----
// Asked for each item whose name is taken in dir (never for one that is copied where it already is: that is a duplicate), before anything is written.
// Keep Both gives the new one a number, Replace puts the one that is there into the Trash (Undo brings it back), Stop ends it all.
- (void)dm_askTaken:(NSArray<NSString *> *)paths into:(NSString *)dir copy:(BOOL)copy then:(void (^)(NSSet<NSString *> *replace))go {
    __weak DMFinderWindow *ws = self; NSDictionary *click = gFinderClick;   // (what was judged at the click goes along with the questions)
    // (a thousand items, a slow drive: the screen never waits for them. One question after the other, as they were dropped)
    static dispatch_queue_t one; static dispatch_once_t t0; dispatch_once(&t0, ^{ one = dispatch_queue_create("msbd.finder.taken", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0)); });
    dispatch_async(one, ^{
        NSMutableArray<NSDictionary *> *left = [NSMutableArray array]; NSString *rd = DMFinderReal(dir);
        for (NSString *p in paths) {
            NSString *a = nil, *b = nil, *there = [dir stringByAppendingPathComponent:p.lastPathComponent]; struct stat t, m;
            if (lstat(there.fileSystemRepresentation, &t) != 0 || [DMFinderReal(p.stringByDeletingLastPathComponent) isEqualToString:rd] || (copy && MSBDWebAppAliasFor(p, &a, &b))) continue;
            NSDate *at = nil, *new = nil; if (lstat(p.fileSystemRepresentation, &m) == 0) { at = [NSDate dateWithTimeIntervalSince1970:t.st_mtimespec.tv_sec]; new = [NSDate dateWithTimeIntervalSince1970:m.st_mtimespec.tv_sec]; }
            NSString *(^title)(NSString *) = ^(NSString *folder) { return MSBDTakenTitle(p.lastPathComponent, at, new, copy, folder); };
            [left addObject:@{ @"path": p, @"title": [title copy], @"may": @(DMFinderMayReplace(there, p)) }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{ [DMFinderOr(ws) dm_askTakenOf:left into:dir replace:[NSMutableSet set] then:^(NSSet *r) { DMFinderClicked(click, ^{ go(r); }); }]; });   // (its window closed meanwhile: the drop is not lost)
    });
}
- (void)dm_askTakenOf:(NSMutableArray<NSDictionary *> *)left into:(NSString *)dir replace:(NSMutableSet<NSString *> *)replace then:(void (^)(NSSet<NSString *> *))go {
    if (!left.count) { go(replace); return; }
    DM_FEATURE_MARK("finder-name-taken");
    NSString *(^words)(NSString *) = left[0][@"title"], *title = words(DMFinderShows(self, dir) ? nil : DMFinderFolderTitle(dir)); BOOL may = [left[0][@"may"] boolValue];
    DMNativeWindow *on = DMFinderAskOn(self, 230);
    __block BOOL all = NO; __weak DMFinderWindow *ws = self;
    void (^next)(BOOL) = ^(BOOL take) {
        DMFinderAsked(on, ws);
        NSArray *now = all ? [left copy] : @[left[0]];
        if (take) for (NSDictionary *x in now) if ([x[@"may"] boolValue]) [replace addObject:x[@"path"]];
        [left removeObjectsInArray:now];
        DMLog([NSString stringWithFormat:@"[finder] a name is taken: %@%@", take ? @"replace" : @"keep both", all ? @", all" : @""]);
        [DMFinderOr(ws) dm_askTakenOf:left into:dir replace:replace then:go];
    };
    [on sheetTitle:title message:may ? @"The one that is there goes to the Trash if you replace it." : @"It can’t be replaced here." field:nil action:@"Keep Both" destructive:NO then:^(NSString *t) { next(NO); } cancel:^{ DMFinderAsked(on, ws); DMLog(@"[finder] a name is taken: stopped, nothing was done"); }];
    DMNativeSheet *sh = DMSheetOf(on); UIView *in = DMSheetInside(sh);
    UIButton *no = DMSheetSay(sh, DM_SHEET_CANCEL, @"Stop"), *both = (UIButton *)[in viewWithTag:DM_SHEET_OK];
    if (!sh || !no || !both) return;
    UIButton *rep = DMSheetButton(sh, @"Replace", no, ^{ next(YES); }); rep.enabled = may; rep.tag = 73;
    CGFloat w = in.bounds.size.width, bw = (w - 36 - 16) / 3.0, y = both.frame.origin.y;
    no.frame = CGRectMake(18, y, bw, 28); rep.frame = CGRectMake(18 + bw + 8, y, bw, 28); both.frame = CGRectMake(18 + 2 * (bw + 8), y, bw, 28);
    if (left.count > 1) {
        UIButton *box = [UIButton buttonWithType:UIButtonTypeSystem]; box.frame = CGRectMake(0, 0, w - 36, 28); box.tag = 74;
        UIImage *off = [UIImage systemImageNamed:@"square"], *yes = [UIImage systemImageNamed:@"checkmark.square.fill"];
        [box setImage:off forState:UIControlStateNormal]; [box setTitle:@"  Apply to All" forState:UIControlStateNormal]; box.titleLabel.font = [UIFont systemFontOfSize:12.0]; [box setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
        __weak UIButton *wb = box;
        [box addAction:[UIAction actionWithHandler:^(UIAction *x) { all = !all; [wb setImage:all ? yes : off forState:UIControlStateNormal]; wb.accessibilityTraits = UIAccessibilityTraitButton | (all ? UIAccessibilityTraitSelected : 0); }] forControlEvents:UIControlEventTouchUpInside];
        CGRect r = rep.frame; DMSheetInsert(sh, box); rep.frame = CGRectMake(r.origin.x, both.frame.origin.y, r.size.width, r.size.height);
    }
}
// ---- Redo ----
- (BOOL)dm_canRedo { return gFinderRedo.count > 0; }
- (NSString *)dm_redoTitle { NSString *w = gFinderRedo.lastObject[@"what"]; return w ? [@"Redo " stringByAppendingString:w] : @"Redo"; }
- (void)dm_redo {
    __weak DMFinderWindow *ws = self;
    if (!DMFinderUndoTurn(^{ [DMFinderOr(ws) dm_redo]; })) return;
    NSDictionary *u = gFinderRedo.lastObject;
    if (!u) { DMFinderUndoOver(); return; }
    [gFinderRedo removeLastObject];
    DM_FEATURE_MARK("finder-redo");
    NSString *kind = u[@"kind"], *what = u[@"what"]; NSArray *list = u[@"pairs"];
    if ([kind isEqualToString:@"renames"]) { [self dm_renamePairs:list as:2]; return; }   // (it says when it is over)
    DMFinderJob([[DMFinderSide(list, 0) arrayByAddingObjectsFromArray:DMFinderSide(list, 1)] arrayByAddingObjectsFromArray:DMFinderSide(list, 2)], nil, ^{
        NSMutableSet *touched = [NSMutableSet set]; NSMutableArray *pairs = [NSMutableArray array], *made = [NSMutableArray array]; NSMutableArray<NSString *> *left = [NSMutableArray array]; NSError *first = nil;
        for (NSArray *r in list) @autoreleasepool {   // (src, dst, where Undo put it, and "1" when it had replaced something)
            NSString *src = r[0], *dst = r[1], *from = r[2], *dir = dst.stringByDeletingLastPathComponent, *old = nil, *which = nil; NSError *e = nil;
            BOOL trash = [kind isEqualToString:@"trash"];
            if (!trash && (e = DMFinderFilled(dir))) { if (!first) first = e; continue; }
            if (!DMFinderTaken(from)) continue;   // (gone since)
            if (!trash && ![NSFileManager.defaultManager fileExistsAtPath:dir]) { if (!first) first = DMFinderError([NSString stringWithFormat:@"The folder “%@” is no longer there.", dir.lastPathComponent]); continue; }
            // (held to the same rules as the operation was: a folder on the way may have become an alias since)
            if (!DMFinderCanChange(from) || (trash ? !DMFinderInTrash(dst) : !DMFinderCanWriteInto(dir))) { if (!first) first = DMFinderError([NSString stringWithFormat:@"“%@” is outside your own files now.", dst.lastPathComponent]); continue; }
            if (!trash && DMFinderIntoItself(from, dir)) { if (!first) first = DMFinderError([NSString stringWithFormat:@"“%@” can't be moved into itself.", dst.lastPathComponent]); continue; }
            if (trash) e = DMFinderPrepareTrash(DMFinderTrashFor(from));
            else if (DMFinderOtherVolume(from, dir)) e = DMFinderFits(from, dst, NO, nil);
            if (!e && r.count > 3 && DMFinderTaken(dst) && DMFinderCanChange(dst)) {
                NSString *t = DMFinderTrashFor(dst); e = DMFinderPrepareTrash(t);
                if (!e) { old = DMFinderFreeName(t, dst.lastPathComponent, @""); e = DMFinderTransfer(dst, old, NO, NO); if (!e) { DMFinderSetOrigin(old, DMFinderNorm(dst)); which = DMFinderFileKey(old); } else old = nil; }
            }
            NSString *to = DMFinderTaken(dst) && !DMFinderSameItem(from, dst) ? DMFinderFreeName(dir, dst.lastPathComponent, @"") : dst;
            if (!e) e = DMFinderDriveGoneError(DMFinderMoveNow(from, &to), @[from, to]);
            if (e) { NSError *stays = old ? DMFinderReplacedBack(old, which, dst, touched) : nil; if (stays) [left addObject:stays.localizedDescription]; if (!first) first = e; continue; }
            DMFinderSetOrigin(to, trash ? DMFinderNorm(from) : nil);
            NSString *was = DMFinderGoesBack(kind, src) ? DMFinderNorm(from) : src;
            [pairs addObject:old ? @[was, DMFinderNorm(to), DMFinderNorm(old)] : @[was, DMFinderNorm(to)]];
            [made addObject:DMFinderNorm(to)]; [touched addObject:from.stringByDeletingLastPathComponent]; [touched addObject:dir];
        }
        first = DMFinderWithStays(first, left);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[finder] redo %@: %lu of %lu%@", kind, (unsigned long)pairs.count, (unsigned long)list.count, first ? [@", error: " stringByAppendingString:first.localizedDescription] : @""]);
            gFinderRedoKeep = YES; DMFinderPushUndo(kind, what, pairs); gFinderRedoKeep = NO;
            DMFinderWindow *s = ws; DMFinderSelectMade(s, made);
            DMFinderRefreshFolders(touched);
            if (first) [DMFinderTell(s) fail:first what:[what stringByAppendingString:@" (Redo)"]];
            DMFinderUndoOver();
        });
    });
}
// ---- Move Item Here ----
- (BOOL)dm_canMoveHere { return gFinderClipboard.count && [self dm_canWriteHere]; }
- (void)dm_moveHere { DM_FEATURE_MARK("finder-move-here"); if (gFinderClipboard.count) [self dm_moveItems:[gFinderClipboard copy] to:self.path copy:NO]; }
// ---- New Folder with Selection ----
- (BOOL)dm_canGroup { return [self dm_canWriteHere] && [self dm_canChangeSelection]; }
- (void)dm_groupSelected {
    NSArray<NSString *> *paths = [self dm_selectedPaths]; NSString *dir = self.path;
    if (!paths.count) return;
    DM_FEATURE_MARK("finder-folder-with-selection");
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"move" paths:paths into:dir then:^{
        DMFinderNewWork();
        DMFinderJob(paths, dir, ^{
            NSError *first = DMFinderFilled(dir); NSString *folder = DMFinderFreeName(dir, @"New Folder With Items", @"");
            NSMutableArray *pairs = [NSMutableArray array];
            if (!first && DMFinderNew(folder, YES, gFinderWays, &first)) {
                [pairs addObject:@[@"", DMFinderNorm(folder)]];   // (first: Undo takes the items out, then the folder goes)
                for (NSString *p in paths) @autoreleasepool {
                    NSString *to = DMFinderFreeName(folder, p.lastPathComponent, @"");
                    NSError *e = DMFinderDriveGoneError(DMFinderMoveNow(p, &to), @[p, to]);
                    if (e) { if (!first) first = e; } else [pairs addObject:@[DMFinderNorm(p), DMFinderNorm(to)]];
                }
                if (pairs.count < 2) { rmdir(folder.fileSystemRepresentation); [pairs removeAllObjects]; }   // (nothing could go in: no empty folder is left)
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                DMFinderWindow *s = ws;
                DMLog([NSString stringWithFormat:@"[finder] new folder with selection: %lu of %lu", (unsigned long)(pairs.count ? pairs.count - 1 : 0), (unsigned long)paths.count]);
                if (pairs.count) { DMFinderPushWork(@"group", @"New Folder with Selection", pairs); DMFinderClipboardFollow([pairs subarrayWithRange:NSMakeRange(1, pairs.count - 1)]); DMFinderSelectMade(s, @[DMFinderNorm(folder)]); }
                DMFinderRefreshFolders([NSSet setWithObject:dir]);
                if (first) { [DMFinderTell(s) fail:first what:@"New Folder with Selection"]; return; }
                if (!s || !DMFinderShows(s, dir)) return;   // (another folder is open there by now)
                DMFinderItem *it = [DMFinderItem new]; it.path = DMFinderNorm(folder); it.name = folder.lastPathComponent;
                [s dm_rename:it];
            });
        });
    }];
}
// ---- Rename N Items ----
- (void)dm_renameManySelected {
    NSArray<DMFinderItem *> *items = [self dm_selectedItems];
    if (items.count < 2) { [self dm_renameSelected]; return; }
    DM_FEATURE_MARK("finder-rename-many");
    NSArray<NSString *> *paths = [items valueForKey:@"path"], *names = [paths valueForKey:@"lastPathComponent"]; NSString *dir = [paths[0] stringByDeletingLastPathComponent];
    for (NSString *p in paths) if (![p.stringByDeletingLastPathComponent isEqualToString:dir]) return;   // (rows of On My iPad stand in different places)
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"rename" paths:paths into:nil then:^{
        NSMutableArray *dirs = [NSMutableArray array], *dates = [NSMutableArray array];
        for (DMFinderItem *it in items) { [dirs addObject:@(it.dir && !it.package)]; [dates addObject:it.date ?: [NSDate date]]; }
        [DMFinderOr(ws) dm_askRename:names dirs:dirs dates:dates dir:dir spec:nil problem:nil];
    }];
}
- (void)dm_askRename:(NSArray<NSString *> *)names dirs:(NSArray *)dirs dates:(NSArray *)dates dir:(NSString *)dir spec:(MSBDRenameSpec *)again problem:(NSString *)problem {
    DMNativeWindow *on = DMFinderAskOn(self, 320); __weak DMFinderWindow *ws = self; NSDictionary *click = gFinderClick;
    DMRenameForm *form = [[DMRenameForm alloc] initWithFrame:CGRectMake(0, 0, 344, 168)]; [form dm_take:again];
    form.example = ^NSString *(MSBDRenameSpec *s) { return MSBDRenameNames(s, @[names[0]], @[dirs[0]], @[dates[0]]).firstObject; };
    [form dm_changed];
    [on sheetTitle:[NSString stringWithFormat:@"Rename %lu Items", (unsigned long)names.count] message:problem field:nil action:@"Rename" destructive:NO then:^(NSString *t) {
        DMFinderAsked(on, ws);
        [form dm_changed];
        MSBDRenameSpec *spec = form.spec;   // (what was typed, never the view itself: the work beside the screen's would let go of it last, there)
        NSArray *now = MSBDRenameNames(spec, names, dirs, dates);
        if ([now isEqualToArray:names]) return;   // (nothing found to replace, no text: nothing to do)
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{   // (the folder is read there, not while the screen waits)
            NSString *why = MSBDRenameProblem(names, now, [NSSet setWithArray:[NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil] ?: @[]]);
            NSMutableArray *pairs = [NSMutableArray array];
            for (NSUInteger i = 0; i < names.count; i++) if (![now[i] isEqualToString:names[i]]) [pairs addObject:@[[dir stringByAppendingPathComponent:names[i]], [dir stringByAppendingPathComponent:now[i]]]];
            dispatch_async(dispatch_get_main_queue(), ^{
                DMFinderClicked(click, ^{
                    if (why) [DMFinderOr(ws) dm_askRename:names dirs:dirs dates:dates dir:dir spec:spec problem:why];   // (asked again, what was typed still there)
                    else [DMFinderOr(ws) dm_renamePairs:pairs as:0];
                });
            });
        });
    } cancel:^{ DMFinderAsked(on, ws); }];
    DMNativeSheet *sh = DMSheetOf(on); if (!sh) return;
    form.sheet = sh; DMSheetInsert(sh, form); sh.field = [form dm_first];
    [form setNeedsLayout]; [[form dm_first] becomeFirstResponder];
}
- (void)dm_renamePairs:(NSArray<NSArray<NSString *> *> *)pairs as:(int)as {   // (0: new, 1: Undo -- the pairs turned round --, 2: Redo)
    if (!as) DMFinderNewWork();
    __weak DMFinderWindow *ws = self; unsigned long epoch = gFinderUndoEpoch;
    DMFinderJob(DMFinderSide(pairs, 0), nil, ^{
        NSMutableArray *done = [NSMutableArray array]; NSError *e = DMFinderFilled([pairs.firstObject[0] stringByDeletingLastPathComponent]);
        NSMutableArray *there = [NSMutableArray array], *gone = [NSMutableArray array];   // (Undo and Redo: one that was deleted since keeps none of the others from its name)
        for (NSArray *p in pairs) {
            if (!DMFinderTaken(p[0])) [gone addObject:[p[0] lastPathComponent]];
            else if (!DMFinderCanChange(p[0])) { if (!e) e = DMFinderError([NSString stringWithFormat:@"“%@” is outside your own files now.", [p[0] lastPathComponent]]); }
            else [there addObject:p];
        }
        NSError *less = !gone.count ? nil : DMFinderError(gone.count == 1 ? [NSString stringWithFormat:@"“%@” is no longer there.", gone[0]] : [NSString stringWithFormat:@"%lu of the items are no longer there.", (unsigned long)gone.count]);
        if (!e && !as) e = less;
        if (!e) e = DMFinderRenameMany(there, done) ?: less;
        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *s = ws; NSMutableSet *touched = [NSMutableSet set];
            DMLog([NSString stringWithFormat:@"[finder] rename many%@: %lu of %lu%@", as == 1 ? @" (undo)" : as == 2 ? @" (redo)" : @"", (unsigned long)done.count, (unsigned long)pairs.count, e ? [@", error: " stringByAppendingString:e.localizedDescription] : @""]);
            for (NSArray *p in pairs) [touched addObject:[p[0] stringByDeletingLastPathComponent]];
            DMFinderClipboardFollow(done);
            if (as == 1) {
                NSMutableArray *round = [NSMutableArray array]; for (NSArray *p in done) [round addObject:@[p[1], p[0]]];
                if (round.count && epoch == gFinderUndoEpoch) { if (!gFinderRedo) gFinderRedo = [NSMutableArray array]; [gFinderRedo addObject:@{@"kind": @"renames", @"what": @"Rename", @"pairs": round}]; }
            } else { gFinderRedoKeep = as == 2; DMFinderPushWork(@"renames", @"Rename", done); gFinderRedoKeep = NO; }
            DMFinderSelectMade(s, DMFinderSide(done, 1));
            DMFinderRefreshFolders(touched);
            if (e) [DMFinderTell(s) fail:e what:@"Rename"];
            if (as) DMFinderUndoOver();
        });
    });
}
// ---- a new extension ----
- (void)dm_renameAsked:(NSString *)path to:(NSString *)name {
    struct stat st; NSString *was, *now, *kept; BOOL dir = lstat(path.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);   // (an alias of a folder is a file with a name of its own)
    int ask = [name containsString:@"/"] || [name hasPrefix:@"."] ? MSBD_EXT_SAME : MSBDNameExtensionAsk(path.lastPathComponent, name, dir, &was, &now, &kept);
    if (ask == MSBD_EXT_SAME) { [self dm_renameItem:path to:name]; return; }
    DM_FEATURE_MARK("finder-extension-question");
    NSString *title = ask == MSBD_EXT_CHANGED ? [NSString stringWithFormat:@"Are you sure you want to change the extension from “.%@” to “.%@”?", was, now]
                    : ask == MSBD_EXT_REMOVED ? [NSString stringWithFormat:@"Are you sure you want to remove the extension “.%@”?", was]
                    : [NSString stringWithFormat:@"Are you sure you want to add the extension “.%@” to the end of the name?", now];
    __weak DMFinderWindow *ws = self; DMNativeWindow *on = DMFinderAskOn(self, 190);
    // (Return and Esc keep the extension, as on a Mac: the new one is a button of its own, in Cancel's place)
    NSString *keep = ask == MSBD_EXT_ADDED ? @"Don’t Add" : [@"Keep ." stringByAppendingString:was];
    void (^name_)(NSString *) = ^(NSString *n) { DMFinderAsked(on, ws); [DMFinderOr(ws) dm_renameItem:path to:n]; };
    [on sheetTitle:title message:@"The file may open in another app afterwards." field:nil action:keep destructive:NO then:^(NSString *t) { name_(kept); } cancel:^{ name_(kept); }];
    DMNativeSheet *sh = DMSheetOf(on); UIButton *no = (UIButton *)[DMSheetInside(sh) viewWithTag:DM_SHEET_CANCEL]; if (!sh || !no) return;
    DMSheetSay(sh, DM_SHEET_OK, keep); no.hidden = YES;
    DMSheetButton(sh, ask == MSBD_EXT_REMOVED ? @"Remove" : ask == MSBD_EXT_ADDED ? @"Add" : [@"Use ." stringByAppendingString:now], no, ^{ name_(name); });
}
// ---- aliases ----
- (BOOL)dm_canMakeAlias { return [self dm_canWriteHere] && [self dm_selectedItems].count > 0; }
- (void)dm_makeAliases {
    NSArray<DMFinderItem *> *items = [self dm_selectedItems]; NSString *dir = self.path;
    if (!items.count) return;
    DM_FEATURE_MARK("finder-make-alias");
    if (!DMFinderCanWriteInto(dir)) { [self dm_guard:@"newfile" paths:@[] into:dir then:^{}]; return; }
    __weak DMFinderWindow *ws = self; NSDictionary *drive = DMFinderDriveInfo(DMFinderDriveRoot(DMFinderReal(dir)) ?: @"/"); BOOL fat = [drive[@"fat"] boolValue] || [drive[@"type"] isEqual:@"exfat"] || [drive[@"from"] hasPrefix:@"exfat"];
    DMFinderNewWork();
    DMFinderJob(@[], dir, ^{
        NSMutableArray *pairs = [NSMutableArray array]; NSError *e = DMFinderFilled(dir);
        if (!e) for (DMFinderItem *it in items) @autoreleasepool {
            NSString *target = it.app ?: DMFinderReal(it.path);   // (of an alias: its original, as on a Mac)
            NSString *to = [dir stringByAppendingPathComponent:MSBDAliasName(it.display.length && it.appFolder ? it.display : it.name, ^BOOL(NSString *n) { return DMFinderTaken([dir stringByAppendingPathComponent:n]); })];
            if (DMFinderLink(target, to)) [pairs addObject:@[@"", DMFinderNorm(to)]];
            else if (!e) e = DMFinderError(fat ? @"The drive is formatted as FAT32 or exFAT, which can’t store aliases." : [NSString stringWithFormat:@"An alias of “%@” can’t be made there.", it.name]);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *s = ws;
            DMLog([NSString stringWithFormat:@"[finder] make alias: %lu of %lu", (unsigned long)pairs.count, (unsigned long)items.count]);
            DMFinderPushWork(@"new", @"Make Alias", pairs);
            DMFinderSelectMade(s, DMFinderSide(pairs, 1));
            DMFinderRefreshFolders([NSSet setWithObject:dir]);
            if (e) [DMFinderTell(s) fail:e what:@"Make Alias"];
            else if (pairs.count == 1 && s && DMFinderShows(s, dir)) { DMFinderItem *n = [DMFinderItem new]; n.path = pairs[0][1]; n.name = n.path.lastPathComponent; [s dm_rename:n]; }
        });
    });
}
- (BOOL)dm_canShowOriginal { return [self dm_selectedItems].count == 1 && [self dm_selectedItem].alias; }
- (void)dm_showOriginal { if ([self dm_canShowOriginal]) [self dm_showOriginalOf:[self dm_selectedItem]]; }
- (void)dm_showOriginalOf:(DMFinderItem *)it {
    DM_FEATURE_MARK("finder-show-original");
    NSString *to = DMFinderReal(it.path); struct stat st;
    if (!to.length || lstat(to.fileSystemRepresentation, &st) != 0 || S_ISLNK(st.st_mode)) {
        [self sheetTitle:[NSString stringWithFormat:@"The original of “%@” can’t be found", it.name] message:nil field:nil action:nil destructive:NO then:^(NSString *t) {}];
        return;
    }
    to = DMFinderNorm(to);
    [self go:to.stringByDeletingLastPathComponent];
    [self dm_selectPathsWhenListed:@[to]];
}
// ---- the selection by keys ----
- (NSInteger)dm_indexOf:(NSString *)path { for (NSInteger i = 0; path && i < (NSInteger)_items.count; i++) if ([_items[(NSUInteger)i].path isEqualToString:path]) return i; return -1; }
- (void)dm_arrow:(int)go shift:(BOOL)shift {
    long anchor = [self dm_indexOf:_selected], lead = [self dm_indexOf:_lead]; if (lead < 0) lead = anchor;
    long to = MSBDSelectGo(go, _icons, _icons ? (long)[self dm_gridColumns] : 1, lead, (long)_items.count);
    if (to < 0) return;
    NSString *p = _items[(NSUInteger)to].path;
    if (shift && anchor >= 0) {
        long a, b; MSBDSelectRange(anchor, to, &a, &b);
        [self dm_setSelection:[[_items subarrayWithRange:NSMakeRange((NSUInteger)a, (NSUInteger)(b - a + 1))] valueForKey:@"path"] anchor:_selected];
        _lead = p;
    } else [self dm_setSelection:@[p] anchor:p];
    [self dm_scrollToPath:p];
}
- (void)dm_selectIndex:(NSInteger)i { if (i < 0 || i >= (NSInteger)_items.count) return; NSString *p = _items[(NSUInteger)i].path; [self dm_setSelection:@[p] anchor:p]; [self dm_scrollToPath:p]; }
- (NSArray<NSString *> *)dm_shownNames { NSMutableArray *a = [NSMutableArray array]; for (DMFinderItem *it in _items) [a addObject:(it.display.length ? it.display : it.name) ?: @""]; return a; }
- (BOOL)dm_typed:(NSString *)c {   // (letters typed within a second belong together)
    CFTimeInterval now = CACurrentMediaTime();
    if (now - _typedAt > 1.0) _typed = nil;
    unichar u = c.length ? [c characterAtIndex:0] : 0;
    if (!u || c.length > 2 || [NSCharacterSet.controlCharacterSet characterIsMember:u] || (u >= 0xF700 && u <= 0xF8FF) || (!_typed.length && [NSCharacterSet.whitespaceCharacterSet characterIsMember:u])) return NO;
    DM_FEATURE_MARK("finder-type-select");
    _typed = [_typed ?: @"" stringByAppendingString:c]; _typedAt = now;
    [self dm_selectIndex:MSBDTypeSelect([self dm_shownNames], _typed)];
    return YES;
}
- (void)dm_scrollBy:(int)key {
    UIScrollView *v = _icons ? (UIScrollView *)_grid : (UIScrollView *)_list; UIEdgeInsets in = v.adjustedContentInset;
    double top = -in.top, bottom = MAX(top, v.contentSize.height - v.bounds.size.height + in.bottom);
    [v setContentOffset:CGPointMake(v.contentOffset.x, MSBDScrollTo(key, v.contentOffset.y, v.bounds.size.height - in.top - in.bottom, top, bottom, _icons ? 40 : _list.rowHeight)) animated:YES];
}
// ---- click, pause, click ----
// A pointer's click on the name of the one selected item, not part of a double click: its name is edited, half a second later (a second click opens it
// meanwhile). A finger has the menu's Rename: a slow double tap must not bring the keyboard.
- (BOOL)dm_isOnName:(CGPoint)p of:(DMFinderItem *)it {
    NSInteger i = [self dm_indexOf:it.path]; if (i < 0) return NO;
    CGRect r = [self dm_rectOfIndex:i];
    if (_icons) return p.y >= r.origin.y + 62.0;
    CGFloat w = [(it.display ?: it.name) sizeWithAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:13.0]}].width + 8.0;
    return p.x >= 40.0 && p.x <= 40.0 + MIN(w, DMFinderColumns(_list.bounds.size.width).nameW);
}
static BOOL DMFinderInUse(DMFinderWindow *w) {   // (the active window of the display it stands on)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinIsActive(w)) return YES;
#endif
    return gNativeActive == w;
}
- (void)dm_renameSoon:(NSString *)path {
    NSUInteger mine = ++_renameSoon; __weak DMFinderWindow *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMFinderWindow *s = ws; DMFinderItem *it = [s dm_selectedItem];
        if (!s || s->_renameSoon != mine || s.hidden || gOverlay || !DMFinderInUse(s) || [s hasSheet] || s->_renameField || s->_dragLifted || [s dm_selectedItems].count != 1 || ![it.path isEqualToString:path] || !DMFinderCanChange(path)) return;
        DM_FEATURE_MARK("finder-click-rename");
        DMLog(@"[finder] click, pause, click: the name is edited");
        [s dm_rename:it];
    });
}
// ---- the keys ----
- (void)dm_goPlace:(NSString *)p { DM_FEATURE_MARK("finder-go-keys"); if (p.length) [self go:p]; }
- (void)dm_deleteSelected { NSArray *p = [self dm_selectedPaths]; if (p.count) [self dm_deleteItems:p]; }
// One of these keys, by what it types and its modifiers: YES when it was one. Nothing selected, a place that isn't there: it does nothing, but is ours.
- (BOOL)dm_editInput:(NSString *)k flags:(UIKeyModifierFlags)m {
    const UIKeyModifierFlags C = UIKeyModifierCommand, S = UIKeyModifierShift, O = UIKeyModifierAlternate, T = UIKeyModifierControl;
    int go = [k isEqualToString:UIKeyInputUpArrow] ? MSBD_GO_UP : [k isEqualToString:UIKeyInputDownArrow] ? MSBD_GO_DOWN : [k isEqualToString:UIKeyInputLeftArrow] ? MSBD_GO_LEFT : [k isEqualToString:UIKeyInputRightArrow] ? MSBD_GO_RIGHT : 0;
    if (go && (m == 0 || m == S)) { [self dm_arrow:go shift:m == S]; return YES; }
    if ((go == MSBD_GO_UP || go == MSBD_GO_DOWN) && (m == O || m == (O | S))) { [self dm_arrow:go == MSBD_GO_UP ? MSBD_GO_FIRST : MSBD_GO_LAST shift:(m & S) != 0]; return YES; }
    int scroll = [k isEqualToString:UIKeyInputHome] ? MSBD_SCROLL_HOME : [k isEqualToString:UIKeyInputEnd] ? MSBD_SCROLL_END : [k isEqualToString:UIKeyInputPageUp] ? MSBD_SCROLL_PAGE_UP : [k isEqualToString:UIKeyInputPageDown] ? MSBD_SCROLL_PAGE_DOWN : 0;
    if (scroll && m == 0) { [self dm_scrollBy:scroll]; return YES; }
    if ([k isEqualToString:@"\t"] && (m == 0 || m == S)) { [self dm_selectIndex:MSBDTabSelect([self dm_shownNames], [self dm_indexOf:_selected], m == S)]; return YES; }
    if ([k isEqualToString:@"\b"]) {
        if (m == (C | S)) { [self emptyTrash]; return YES; }
        if (m == (C | S | O)) { [self dm_emptyTrashNow]; return YES; }
        if (m == (C | O)) { [self dm_deleteSelected]; return YES; }
        return NO;
    }
    if (m == (C | S)) {
        if ([k isEqualToString:@"z"]) { [self dm_redo]; return YES; }
        NSString *place = @{@"h": @"Home", @"o": @"Documents", @"i": @"iCloud Drive", @"a": @"Applications", @"c": @"iPad"}[k];
        if (place) { [self dm_goPlace:DMFinderPlace(place)]; return YES; }
    }
    if (m == (C | O) && [k isEqualToString:@"v"]) { if ([self dm_canMoveHere]) [self dm_moveHere]; return YES; }
    if (m == (C | O) && [k isEqualToString:@"l"]) { [self dm_goPlace:DMFinderPlace(@"Downloads")]; return YES; }
    if (m == (C | T) && [k isEqualToString:@"n"]) { if ([self dm_canGroup]) [self dm_groupSelected]; return YES; }
    if (m == (C | T) && [k isEqualToString:@"a"]) { if ([self dm_canMakeAlias]) [self dm_makeAliases]; return YES; }
    if (m == C && [k isEqualToString:@"r"]) { [self dm_showOriginal]; return YES; }
    return NO;
}
- (BOOL)dm_editKey:(UIKey *)key flags:(UIKeyModifierFlags)m {
    NSString *k = nil;
    long at = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);   // (a Command letter: the one the layout types, 770)
    switch (at) {
        case UIKeyboardHIDUsageKeyboardUpArrow: k = UIKeyInputUpArrow; break;
        case UIKeyboardHIDUsageKeyboardDownArrow: k = UIKeyInputDownArrow; break;
        case UIKeyboardHIDUsageKeyboardLeftArrow: k = UIKeyInputLeftArrow; break;
        case UIKeyboardHIDUsageKeyboardRightArrow: k = UIKeyInputRightArrow; break;
        case UIKeyboardHIDUsageKeyboardHome: k = UIKeyInputHome; break;
        case UIKeyboardHIDUsageKeyboardEnd: k = UIKeyInputEnd; break;
        case UIKeyboardHIDUsageKeyboardPageUp: k = UIKeyInputPageUp; break;
        case UIKeyboardHIDUsageKeyboardPageDown: k = UIKeyInputPageDown; break;
        case UIKeyboardHIDUsageKeyboardTab: k = @"\t"; break;
        case UIKeyboardHIDUsageKeyboardDeleteOrBackspace: k = @"\b"; break;
        default: if (at >= UIKeyboardHIDUsageKeyboardA && at <= UIKeyboardHIDUsageKeyboardZ) k = [NSString stringWithFormat:@"%c", (char)('a' + (at - UIKeyboardHIDUsageKeyboardA))];
    }
    if (k && [self dm_editInput:k flags:m]) return YES;
    if (m & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate)) return NO;
    if (key.keyCode == UIKeyboardHIDUsageKeyboardReturnOrEnter || key.keyCode == UIKeyboardHIDUsageKeyboardEscape || key.keyCode == UIKeyboardHIDUsageKeyboardDeleteOrBackspace) return NO;
    return [self dm_typed:key.characters];
}
- (void)dm_keyEdit:(UIKeyCommand *)k { if ([k isKindOfClass:UIKeyCommand.class]) [self dm_editInput:k.input flags:k.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl)]; }
@end
