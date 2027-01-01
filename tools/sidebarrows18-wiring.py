# sidebarrows18-wiring.py <tree> -- wiring of our rows in iPadOS 18's Settings sidebar (briefs 428, 438; run by test-sidebarrows18.sh): each hook makes the
# call it took the place of, its own one; a link without a list of ours goes back to General; the SSH switch waits for the helper; the Pointer
# note names the place the rows are in; the thanks are there. Exit 1 when one is missing.
import re, os
import sys

R = sys.argv[1]


def rd(p):
    with open(os.path.join(R, p), encoding='utf-8') as f:
        return f.read()


S, H = rd('statusbar/macstatusbarsettings/SidebarRows18.x'), rd('common/SidebarRows18.h')
B, M, P = rd('statusbar/macstatusbarsettings/StatusBarSettingsRow.x'), rd('macsettings/MacSettings.x'), rd('macsettings/PointerSettings.x')
A = rd('statusbar/macstatusbarprefs/MSBAcknowledgementsController.m')
bad = 0


def check(what, ok):
    global bad
    print(('ok   ' if ok else 'FAIL ') + what)
    bad += not ok


def fn(t, head):
    i = t.find(head)
    return t[i:t.index('\n}', i)] if i >= 0 else ''


def before(t, a, b):
    return 0 <= t.find(a) < t.rfind(b)


gone = fn(S, 'static void SRHookGone(Class c) {')
check('a page gone: the call ours took the place of comes first, on every path',
      before(gone, '*was)(self, sel, animated);', 'if (gSR') and 'return;' not in gone.split('^void(UIViewController')[-1])
check('every hook keeps its own original (none looked up by the class of the object)',
      S.count('SRHook(c, sel, ^id(IMP *was) {') == 5 and 'hook(c, rect, ^id(IMP *was) {' in rd('statusbar/macstatusbarsettings/SidebarHide18.m') and 'SROrigFor' not in S and 'object_getClass(self), _cmd' not in S)
check("one column: the split view's compact column, and only its first page's list",
      'sp.collapsed ? [sp viewControllerForColumn:UISplitViewControllerColumnCompact]' in S and '.viewControllers.firstObject != below) return NO;' in S)
check('the columns changed: looked at again, and only the newest series of looks decides',
      'UIViewControllerShowDetailTargetDidChangeNotification' in S and 'mine == series && d == after.lastObject' in S)
wait = fn(S, 'static void SRLinkWait(')
check('a link without a list of ours: our rows back in General first, then the link', before(wait, 'SRSetLive(0, NO', 'if (giveBack) giveBack();'))
link = fn(B, 'static BOOL Sidebar18Link(')
check('... and General follows it itself, once',
      'whole[@"path"] = path;' in link and before(link, 'givenBack = YES;', '@selector(handleURL:withCompletion:)')
      and before(link, '@selector(handleURL:withCompletion:)', 'givenBack = NO;') and 'if (givenBack ||' in link)
ask, serve = fn(S, '- (void)ask:(PSSpecifier *)row'), fn(S, '- (void)serve:(NSUInteger)number')
check("a link from another page of Settings: Settings' own second call taken, and our page put over Apple's only once that is on screen in the column",
      before(link, 'if (Sidebar18Kept(page)) {', 'lastAt = now;') and 'isURLHandlingDeferredForViewControllerContainment' in fn(B, 'static BOOL Sidebar18Kept(') and '&& !page.viewIfLoaded.window' in fn(B, 'static BOOL Sidebar18Kept(')
      and before(ask, 'dispatch_async(dispatch_get_main_queue()', '[weakSelf serve:number') and before(serve, '(under && !SROnScreenIn(under, nav))', 'pushViewController:page')
      and 'MSBDSidebar18OpenLink(ident, rest, d, page, ^{' in link)
cover, gone18 = fn(S, '- (void)cover:(UINavigationController *)nav for:(UIViewController *)page {'), fn(S, '- (void)coverLooked:(NSUInteger)series left:(int)left {')
check("one page of ours in place of another (1098): the column's picture over it before the page before goes out, the next one in a turn later, and the picture off by the rule",
      before(serve, 'MSBDSR18Uncovers(two, keep, all)) [self cover:nav for:page];', '[nav popToViewController:') and before(serve, 'self.visit = v;', '[self cover:nav for:page];')
      and 'dispatch_async(dispatch_get_main_queue(), put);' in serve and '[column snapshotViewAfterScreenUpdates:NO]' in cover and 'MSBDSR18CoverGoes(' in gone18 and 'setViewControllers' not in S)
check('... never over a page of Apple\'s: nothing else puts it up, and with a hold switch', S.count(' cover:nav for:') == 1 and '#define MSBD_SIDEBAR18_COVER_SHIPPED 1' in H)
hand = fn(M, 'static void MSSidebar18Hand(void) {')
check('SSH asked for: never redrawn at once',
      'void (^soon)(int) = ^(int t) { DMSSHWhenDone(^{ reload(); }); };' in hand and 'for (NSNumber *d in @[@0' not in hand)
check('the Pointer note names the place the rows are in',
      'MSOurRowsInGeneral()' in fn(P, 'static NSString *MSPointerStatusNoteIs(int *note) {') and 'MSBDSidebar18Active' in fn(P, 'static BOOL MSOurRowsInGeneral(void) {'))
check("both sides of our cards from the layout's own frames, never mirrored by us", S.count('MSBDSR18Edges(CGRectGetMinX(') == 2 and S.count('CGRectGetMinX(') == 2 and S.count('SRRightToLeft(') == 2)
dress, stock, end = fn(S, '- (void)dress:(MSBDSR18Visit *)v {'), fn(S, '- (void)takeStock:(NSString *)when {'), fn(S, '- (void)endVisit:(MSBDSR18Visit *)v back:(BOOL)back {')
check('Back on our page: in one column only, and to the list',
      'BOOL two = [self twoColumns];' in dress and 'c.navigationItem.hidesBackButton = two;' in dress and 'if (two) { if (item.backAction) item.backAction = nil; return; }' in dress
      and 'popToRootViewControllerAnimated:YES' in dress)
check('one column or two changed: the page keeps its visit and gets its Back, on every look',
      before(stock, 'v.nav = nav;', '[self dress:v];') and '[gSR takeStock:when];' in fn(S, 'static void SRLook(NSString *when, BOOL last) {') and 'SRLook(@"a page shown", NO);' in S)
check('a window widened over our page: the page opened again beside the list',
      'if (back && v.oneColumn && [self twoColumns])' in end and '[self ask:row rest:nil link:nil under:nil else:nil]' in end)
check("one column: our rows' disclosure marks as Apple's, made again when the columns change",
      'if (!result && !self.wide) [acc addObject:[UICellAccessoryDisclosureIndicator new]];' in S and 'self.wide = [self twoColumns];' in fn(S, '- (void)refreshRows {')
      and 'self.wide != [self twoColumns]) [self refreshRows];' in stock)
mp = fn(S, '- (void)pass:(NSInteger)s section:(NSCollectionLayoutSection *)sec {')
run, put, laid = fn(S, 'static void SRPass('), fn(S, '- (void)putGroups {'), fn(S, '- (void)sidebarLaidOut {')
check("the places: Settings' own section first, ours only added to it (never twice), and the layout never touched inside a pass",
      before(fn(S, 'static UICollectionViewCompositionalLayoutSectionProvider SRAround('), 'was(s, env);', 'SRPass(') and "if (![it.elementKind isEqualToString:kSRKindIn]) [items addObject:it];" in mp
      and 'invalidateLayout];' not in mp.replace("dispatch_async(dispatch_get_main_queue(), ^{ [f.list.collectionViewLayout invalidateLayout]; });", '')
      and 'if (gSRInPass) return;' in fn(S, '- (void)putItemInResults:(BOOL)res {') and 'if (gSRInPass ||' in fn(S, '- (void)askPass {')
      and before(put, 'if (gSRInPass) return;', '[self askPass];') and before(run, 'gSRInPass = YES;', 'gSRInPass = NO;') and 'return;' not in run.split('gSRInPass = YES;')[-1])
check("... by Apple's names for its rows, and only while the model is the list on screen",
      'MSBDSR18SameList(now, rows)' in fn(S, '- (BOOL)readSections {') and 'MSBDSR18Places(can ? self.sections : nil, by.allKeys, &rest)' in put)
check('... what has no place is at the end, and places the list does not take are given up', '[self slot:self.end shows:rest of:by];' in put and 'self.noPlaces = YES; [self refreshRows];' in laid)
D = rd('dock/dockmagnificationsettings/DockSettingsRow.x')
check('... with our rows in from its first picture on: each part hands them over when the list asks, once',
      'NeedsRows" object:nil];' in S and all('MSBDSidebar18NeedsRows" object:nil queue:nil usingBlock:^(NSNotification *n) { %s(); }];' % f in t and before(fn(t, 'static void %s(void) {' % f), 'if (handed', 'handed = YES;')
                                               for t, f in ((M, 'MSSidebar18Hand'), (D, 'Sidebar18Hand'), (B, 'Sidebar18Start'))))
check("... and the gap never the last section's", 's + 1 < (NSInteger)self.sections.count &&' in mp)
check('... and a footer that follows its rows when they grow by themselves (larger text)',
      '[[MSBDSR18List alloc]' in S and 'if (other) [self.superview setNeedsLayout];' in fn(S, '- (void)setContentSize:(CGSize)size {'))
check('... with a hold switch', '#define MSBD_SIDEBAR18_IN_PLACE 1' in H and '!MSBD_SIDEBAR18_IN_PLACE ||' in fn(S, 'void MSBDSidebar18Early(void) {') and before(fn(S, 'void MSBDSidebar18Early(void) {'), 'if (MSBDSM18Start()) {', 'SRHookLayoutMade();') and 'MSBDSH18Start(SRHook, SRFlatIn)' in fn(S, 'void MSBDSidebar18Early(void) {'))
check('... from the constructor, before Settings makes its list', re.search(r'%ctor \{\s*%init;\s*MSBDSidebar18Early\(\);', rd('statusbar/macstatusbarsettings/StatusBarSettingsRow.x')) is not None)
F, X = rd('statusbar/macstatusbarsettings/SidebarHide18.m'), rd('macsettings/NativeRows.x')
hide, on, sync = fn(S, '- (void)hideAppleRow {'), fn(S, '- (void)sendOn:(NSString *)when {'), fn(S, '- (void)syncHighlight {')
check("Apple's row whose page ours shows (0478b): by its name in the list on screen, only in a layout of ours, never while the places are given up",
      'MSBDSR18RowPlace(self.sections, name,' in hide and 'MSBDSR18RowGoes(wanted, ourRow, self.keepsRow, item, count, MSBDSH18Corners())' in hide and '!self.noPlaces && SRLayoutIsOurs(lay)' in hide
      and before(put, '[self hideAppleRow];', 'MSBDSR18Places(') and 'else [self hideAppleRow];' in mp and 'if (!gSRInPass) [lay invalidateLayout];' in hide)
check('... hidden only in the layout it is in', 'lay == gSRFlatLayout ? gSRFlat : MSBDSH18_NONE' in S and 'if (gSRFlatLayout != cv.collectionViewLayout) [self hideAppleRow];' in laid)
check('... never given the highlight back, and the line beside it right', '&& ![self isGone:v.lent])' in end)
check('... and the list never laid out again for a highlight (it would light the row again, without end)', 'invalidat' not in sync and 'invalidat' not in F)
check("... Apple's page sent on by the rule, by our own row's page, after the column has stopped moving; Apple's row back when that fails",
      before(on, 'nav.transitionCoordinator', 'MSBDSR18WayFor(') and '[self ask:row rest:rest link:@{} under:page else:^{ [weakSelf keepAppleRow:' in on and 'way == MSBDSR18GiveUp || !row' in on
      and 'self.keepsRow = YES;' in fn(S, '- (void)keepAppleRow:(NSString *)why {'))
check('... asked again on the notes, and with a column that has none of ours', 'gSR.apple = MSBDSidebar18AppleRow();' in fn(S, 'void MSBDSidebar18Recheck(void) {') and 'if (at == NSNotFound) { [self sendOn:when]; return; }' in stock)
check('... in the layout: every call checked before any is hooked, the row hidden only once it has no height, the layout asked for its own answer first',
      before(F, '!Is(c, ask,', 'hook(c, kItemSel,') and 'c.flat = own && own.frame.size.height < 0.5;' in F and F.count('Changed(((id') == 2 and 'if (IsOf(a, c)) return Hidden(a);' in F
      and '|| !IsRow(a)) return a;' in F and 'invalidateEverything = ' not in F)
check('... and its file is in the build', 'SidebarHide18.m' in rd('statusbar/macstatusbarsettings/Makefile'))
check("Pointer and Keyboard: Apple's rows out of General, Keyboard and Accessibility on 18 only while ours are in the sidebar, and back when they leave it",
      'return uikit == 1 || (MSBD_NATIVE18_HIDE_SHIPPED && MSInSidebar18());' in X and 'if (!MSOurRowsInSidebar()) return nil;' in X and 'MSBDSidebar18Changed' in X and '#define MSBD_NATIVE18_HIDE_SHIPPED 1' in X)
check('... and a link to one of them opens our page', 'MSBDSR18NativeLinkFor(on, path, &ident, &rest)' in link and before(link, 'MSBDSR18NativeLinkFor(', '!MSBDSidebar18Active()'))
N = rd('statusbar/macstatusbarsettings/SidebarModel18.m')
check("the model is only read (no write, no other row data than its name)", 'mach_vm_write' not in N and 'swift_EnumCaseName' in N and 'primaryText' not in N and 'NSPointerFunctionsWeakMemory' in N)
query, look, place18 = fn(S, 'static void SRHookQuery(void) {'), fn(S, '- (void)searchLook {'), fn(S, '- (void)placeAlone {')
check("nothing found by Apple (1229): Settings' question watched only with the types expected, its answer to Settings first and as it came",
      before(query, 'if (!MSBDG18Types(c, sel, "v", @[@"@?"])) return;', 'SRHook(c, sel,') and before(query, 'done(e);', '[gSR answered:number]') and '*was)(self, sel, then);' in query and 'if (done && [NSThread isMainThread])' in query)
check('... ours by the rule, the same rows by the same names as after its results, and gone at once with a list of Apple\'s, a link or another list of Settings\'',
      'MSBDSR18StandsAlone(page != nil, list, self.alone != nil,' in look and '[self rowsWith:t]' in look and 'self.found = [self rowsWith:self.search];' in S
      and 'if (self.alone) [self searchLook];' in fn(S, '- (void)resultsLaidOut:(UICollectionView *)cv {').split('\n')[1] and 'sc.active = NO; [gSR searchLook]; }' in S and '[gSR dropAlone:@"another list"];' in fn(S, 'static void SRAttach(UICollectionView *cv) {'))
check('... in the navigation\'s own view, on the page while pages move, and VoiceOver given back whichever way it goes',
      '[all insertSubview:a aboveSubview:part]' in place18 and '[on addSubview:a]' in place18 and 'a.under.accessibilityElementsHidden = NO;' in fn(S, '- (void)dropAlone:(NSString *)why {'))
check('... looked at in each layout pass of the sidebar too, not only placed: Cancel takes it away in the same pass', 'if (self.alone) [self searchLook];' in laid and 'placeAlone' not in laid)
check('... with a hold switch, and nothing of it runs while the field is empty', '#define MSBD_SIDEBAR18_ALONE_SHIPPED 1' in H and 'if (MSBD_SIDEBAR18_ALONE_SHIPPED) SRHookQuery();' in S
      and 'if (!t.length && !self.alone) return;' in look and 'if (!self.typed.length && !self.alone) return;' in fn(S, '- (void)searchEvent {'))
check('no trial code left in it', 'sidebar18-way' not in S)
check('the thanks in both headers and on the Acknowledgements page',
      all('github.com/yyyywaiwai/preferenceloader' in t for t in (S, H, A)) and 'none of its code' not in S + H)
sys.exit(1 if bad else 0)
