# sidebarrows18-wiring.py <tree> -- wiring of our rows in iPadOS 18's Settings sidebar (briefs 428, 438; run by test-sidebarrows18.sh): each hook makes the
# call it took the place of, its own one; a link without a list of ours goes back to General; the SSH switch waits for the helper; the Pointer
# note names the place the rows are in; the thanks are there. Exit 1 when one is missing.
import os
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
      S.count('SRHook(c, sel, ^id(IMP *was) {') == 4 and 'SROrigFor' not in S and 'object_getClass(self), _cmd' not in S)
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
check('no trial code left in it', 'sidebar18-way' not in S)
check('the thanks in both headers and on the Acknowledgements page',
      all('github.com/yyyywaiwai/preferenceloader' in t for t in (S, H, A)) and 'none of its code' not in S + H)
sys.exit(1 if bad else 0)
