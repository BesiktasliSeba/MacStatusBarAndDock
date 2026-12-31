// test-docksidehome.m -- Mac test (Mac Catalyst): a full-screen app goes Home into its icon in a side Dock that is away (GitHub #32, cause B of lab report 1132, found by
// HYWmdev). Built and run by tools/test-docksidehome.sh: the Dock part's own code cut out of dock/Dock.x, on dockside-stage.h's Dock. The switcher here works the
// icon's place out as iPadOS 15.6.1 does (-[SBFluidSwitcherViewController _iconImageFrameForIconView:], read as text). What is right: the place it gives with the
// same Dock there. A tree without the repair (DS_TREE) builds too, and fails.
// The hook goes in here as on the iPad, by the Dock part's own function, and the place is asked for as iPadOS's modifiers ask (SBChainableModifierMethodCache,
// 15.6.1): through the function they found at their first question and keep. That first question comes before Left or Right is chosen ("chosen later"), or after
// (SpringBoard started with it: "from the start"). Until 1.9.5.3.3's first build the test called the repair itself: all green, and on the iPad nothing happened.
// DS_OLDER: an iPadOS without -_iconImageFrameForIconView:, where the switcher is hooked further out.
#include "dockside-stage.h"
static int gAskedIcon, gHooked;
static NSString *gRecord; static int gRecords;   // (the diagnostics record a user's report carries)
static void MSBDDiagWrite(NSString *name, NSString *text) { if ([name isEqualToString:@"Dock"]) { gRecord = [text copy]; gRecords++; } }
static BOOL gFromTheStart;
@interface SBFluidSwitcherViewController : UIViewController
@property (nonatomic) int ios;
@end
#ifdef DS_OLDER
#define DS_INNER _anotherNameForIconView
#define DS_NAME "iconImageFrameForAppLayout:"
#else
#define DS_INNER _iconImageFrameForIconView
#define DS_NAME "_iconImageFrameForIconView:"
#endif
@implementation SBFluidSwitcherViewController
- (SBIconView *)iconOf:(id)layout { for (SBIconView *v in gIcons) if ([v.what isEqual:layout]) return v; return nil; }
- (CGRect)work:(SBIconView *)icon {
    CGRect r = [self.view convertRect:[icon iconImageFrame] fromView:icon];
    if (icon.window == gWin) r.origin.y -= gTaken;   // (translationFromFullyPresentedFrame)
    CGSize s = [self.view convertRect:CGRectMake(0, 0, icon.iconImageFrame.size.width, icon.iconImageFrame.size.height) fromView:icon].size;
    s.width *= icon.iconContentScale; s.height *= icon.iconContentScale;
    return CGRectMake(CGRectGetMidX(r) - s.width / 2, CGRectGetMidY(r) - s.height / 2, s.width, s.height);
}
- (CGRect)apples:(id)layout { SBIconView *v = [self iconOf:layout]; return v ? [self work:v] : CGRectNull; }   // (what iPadOS alone answers)
// (the three as in 15.6.1: the outer one goes on to the middle one, that one finds the icon and asks the inner one, by name each time)
- (CGRect)DS_INNER:(SBIconView *)icon { return [icon isKindOfClass:[UIView class]] ? [self work:icon] : CGRectMake(3, 5, 40, 40); }   // (18 speaks of "icon zooming views": whatever comes)
- (CGRect)iconImageFrameForAppLayout:(id)layout { SBIconView *v = [self iconOf:layout]; return v ? [self DS_INNER:v] : CGRectNull; }
- (CGRect)homeScreenIconFrameForAppLayout:(id)layout { return [self iconImageFrameForAppLayout:layout]; }
@end
// ---- the modifiers' memory: the function itself, kept from the first question on
typedef CGRect (*Place)(id, SEL, id);
static Place gKept;
static CGRect Asked(id switcher, id layout) {
    SEL s = @selector(homeScreenIconFrameForAppLayout:);
    if (!gKept) gKept = (Place)class_getMethodImplementation(object_getClass(switcher), s);
    return gKept(switcher, s, layout);
}
static void MSHookMessageEx(Class c, SEL s, IMP with, IMP *was) { Method m = class_getInstanceMethod(c, s); *was = method_setImplementation(m, with); gHooked++; }
#ifdef DS_HAS_HOME
#include "home-real.inc"   // (the Dock part's own way to put it in)
#endif
@interface KSwitcher17 : SBFluidSwitcherViewController   // (15 to 17: it can be asked for the icon)
@end
@implementation KSwitcher17
- (id)iconViewForAppLayout:(id)layout { gAskedIcon++; return [self iconOf:layout]; }
@end
@interface KSwitcherOdd : SBFluidSwitcherViewController   // (the same name, another shape)
@end
@implementation KSwitcherOdd
- (id)iconViewForAppLayout:(id)layout visible:(BOOL)v { return nil; }
- (long)iconViewForAppLayout:(long)layout { abort(); }
@end
static double Off(CGRect a, CGRect b) { return fmax(hypot(CGRectGetMidX(a) - CGRectGetMidX(b), CGRectGetMidY(a) - CGRectGetMidY(b)), hypot(a.size.width - b.size.width, a.size.height - b.size.height)); }
static UIViewController *Switcher(Class c, BOOL in) {
    UIViewController *vc = [c new];
    vc.view = [[UIView alloc] initWithFrame:gRoot.bounds];
    if (in) [gGlass addSubview:vc.view];
    return vc;
}
int main(int argc, char **argv) { @autoreleasepool {
    gFromTheStart = argc > 1 && !strcmp(argv[1], "start");
    printf("-- %s\n", gFromTheStart ? "from the start: SpringBoard came up with the Dock at a side" : "chosen later: an app went Home before Left or Right was chosen");
    if (!gFromTheStart) { gHooked = 0; SBFluidSwitcherViewController *vc = [SBFluidSwitcherViewController new]; Asked(vc, @"nobody"); }   // (the first question, the Dock at the bottom)
#ifdef DS_HAS_HOME
#ifdef DS_HAS_NOTE
    gDMDiagDock = @"bounds"; DMDiagDockWrite();
    Row([gRecord isEqual:@"bounds"], @"no hook in: the diagnostics record is as before");
#endif
    DMDockSideHookHomePlace();
#ifdef DS_HAS_NOTE
    Row([gRecord hasPrefix:[NSString stringWithFormat:@"an app Home into a side Dock: hook %s, asked no, put right no\n", DS_NAME]] && [gRecord hasSuffix:@"\nbounds"], [@"the record names the hook, and that nobody asked yet: " stringByAppendingString:[gRecord componentsSeparatedByString:@"\n"][0] ?: @"-"]);
#endif
    Row(gHooked == 1, [NSString stringWithFormat:@"one hook goes in (%d)", gHooked]);
#endif
#ifdef DS_HAS_NOTE
    {   // the record: a question at the bottom does not count, one with a side Dock does, a place put right does
        Stage s = { MSBDDockBottom, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 1 };
        StageUp(s); Asked(Switcher([KSwitcher17 class], YES), @"app4");
        Row([gRecord containsString:@"asked no, put right no"], @"the record: a question with the Dock at the bottom does not count");
        s.side = MSBDDockLeft; s.away = 0; StageUp(s); Asked(Switcher([KSwitcher17 class], YES), @"app4");
        Row([gRecord containsString:@"asked yes, put right no"], @"the record: asked with a side Dock, which stood there");
        s.away = 1; StageUp(s); Asked(Switcher([KSwitcher17 class], YES), @"app4"); int n = gRecords; Asked(Switcher([KSwitcher17 class], YES), @"app4");
        Row([gRecord containsString:@"asked yes, put right yes"] && gRecords == n, @"the record: a place put right; written once, not at every question");
    }
#endif
    for (int side = MSBDDockLeft; side <= MSBDDockRight; side++) {
        __block int all = 0, wrong = 0, off = 0, changed = 0, shown = 0; __block double worst = 0; __block NSString *first = nil;
        EveryStage(side, ^(Stage s, NSString *name) { for (int mounted = 0; mounted < (s.turned ? 1 : 2); mounted++) {
            Stage at = s; at.away = 0; StageUp(at);
            NSMutableArray<NSValue *> *want = [NSMutableArray array];
            Class c = s.ios == 18 ? [SBFluidSwitcherViewController class] : [KSwitcher17 class];
            SBFluidSwitcherViewController *vc = (id)Switcher(c, YES);
            for (SBIconView *v in gIcons) [want addObject:[NSValue valueWithCGRect:[vc apples:v.what]]];
            StageUp(s);
            vc = (id)Switcher(c, !mounted);   // (0: in its window; 1: the grid switcher asks before its view is in one)
            for (int i = 0; i < s.icons; i++) {
                CGRect apple = [vc apples:gIcons[i].what], got = Asked(vc, gIcons[i].what);
                if (!s.away) { shown++; if (memcmp(&apple, &got, sizeof got)) changed++; continue; }
                all++;
                if (side == MSBDDockLeft ? CGRectGetMinX(apple) < 0 : CGRectGetMaxX(apple) > s.screen.width) off++;
                double d = Off(got, want[i].CGRectValue); worst = fmax(worst, d);
                if (d > 0.01) { wrong++; if (!first) first = [NSString stringWithFormat:@"%@, icon %d: %@ for %@", name, i, NSStringFromCGRect(got), NSStringFromCGRect(want[i].CGRectValue)]; }
            }
        } });
        Row(all > 1000 && off == all, [NSString stringWithFormat:@"%s: iPadOS's own answer lies beyond the edge for every icon of a Dock that is away (%d of %d)", SideName(side), off, all]);
        Row(wrong == 0, [NSString stringWithFormat:@"%s, the Dock away: every app goes to its icon's place in the Dock at rest (%d of %d wrong, worst %.2f pt)%@", SideName(side), wrong, all, worst, first ? [@" -- " stringByAppendingString:first] : @""]);
        Row(shown > 1000 && changed == 0, [NSString stringWithFormat:@"%s, the Dock there: iPadOS's answer, bit for bit (%d of %d changed)", SideName(side), changed, shown]);
    }
    {   // the bottom
        __block int all = 0, changed = 0;
        EveryStage(MSBDDockBottom, ^(Stage s, NSString *name) {
            StageUp(s); SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcher17 class], YES);
            for (SBIconView *v in gIcons) { all++; CGRect a = [vc apples:v.what], b = Asked(vc, v.what); if (memcmp(&a, &b, sizeof a)) changed++; }
        });
        Row(all > 1000 && changed == 0, [NSString stringWithFormat:@"the Dock at the bottom: iPadOS's answer, bit for bit, there or away (%d of %d changed)", changed, all]);
    }
    for (int side = MSBDDockLeft; side <= MSBDDockRight; side++) {
        Stage s = { side, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 0 };
        // half way: the Dock comes or goes (a slow swipe Home brings it in under the finger). At rest iPadOS's answer, else the place at rest, however near it is
        int bad = 0, own = 0;
        for (int k = 0; k <= 20; k++) {
            StageUp(s); SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcher17 class], YES); CGRect rest = [vc apples:@"app4"];
            s.away = k / 20.0; StageUp(s); s.away = 0; vc = (id)Switcher([KSwitcher17 class], YES);
            CGRect a = [vc apples:@"app4"], b = Asked(vc, @"app4");
            if (!k) { if (memcmp(&a, &b, sizeof a)) bad++; continue; }
            if (CGRectGetMinX(a) >= 0 && CGRectGetMaxX(a) <= 1366) own++;   // (iPadOS's answer is on the screen, and beside the icon)
            if (Off(b, rest) > 0.01) bad++;
        }
        Row(bad == 0 && own >= 2, [NSString stringWithFormat:@"%s, the Dock on its way: the place at rest from every step (%d of 21 wrong; iPadOS's answer is on the screen in %d)", SideName(side), bad, own]);
        // the view and iPadOS's figure apart: iPadOS changes its figure first and moves the view at the next layout (15.6.1: dockOffscreenProgress; on the iPad 61.5 and 65)
        for (int way = 0; way < 3; way++) for (int k = 0; k < (way < 2 ? 2 : 1); k++) {
            Class c = k ? [KSwitcherOdd class] : [KSwitcher17 class];   // (k: the icon has to be found by its place, where the switcher is hooked further out)
            s.away = 0; StageUp(s); SBFluidSwitcherViewController *vc = (id)Switcher(c, YES); int bad = 0, near = 0; NSMutableArray<NSValue *> *want = [NSMutableArray array];
            for (SBIconView *v in gIcons) [want addObject:[NSValue valueWithCGRect:[vc apples:v.what]]];
            s.away = way == 2 ? 0 : 1; StageUp(s); s.away = 0; double full = 80 * 0.85 + 6 + 8; vc = (id)Switcher(c, YES);
            if (way == 0) gTaken = gAway + 3.5; else if (way == 1) gTaken = k ? gAway - 3.5 : 0; else gTaken = full;
            for (int i = 0; i < (int)gIcons.count; i++) { CGRect b = Asked(vc, gIcons[i].what); if (Off(b, want[i].CGRectValue) > 0.01) bad++; if (Off([vc apples:gIcons[i].what], want[i].CGRectValue) < 1.5) near++; }
            Row(bad == 0 && near == 0, [NSString stringWithFormat:@"%s: the view and iPadOS's figure apart, %s%s: the place at rest (%d of %d wrong)", SideName(side),
                way == 0 ? "the view 3.5 pt behind" : way == 1 ? (k ? "the view 3.5 pt ahead" : "the view away, the figure 0 already") : "the view at rest, the figure not 0 yet", k ? ", the icon found by its place" : "", bad, (int)gIcons.count]);
        }
        s.away = 0; StageUp(s); { SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcher17 class], YES); gTaken = 0.4; CGRect a = [vc apples:@"app4"], b = Asked(vc, @"app4"); gTaken = 0;
            Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: at rest, and iPadOS's answer beside the icon by less than a point: bit for bit iPadOS's", SideName(side)]); }
#ifdef DS_OLDER
        s.away = 0; StageUp(s); { SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcherOdd class], YES); gTaken = 65; CGRect a = [vc apples:@"app4"], b = Asked(vc, @"app4"); gTaken = 0;
            Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: no icon to ask for, the view at rest and the figure not: nobody can be told by the place, iPadOS's answer", SideName(side)]); }
#endif
        for (int at = 0; at < 2; at++) {   // (a plain object: asked by name with whatever the switcher has)
            s.away = at; StageUp(s); s.away = 0; SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcher17 class], YES); CGRect b = CGRectNull; BOOL threw = NO;
            @try { b = [vc DS_INNER:(id)[NSObject new]]; } @catch (id e) { threw = YES; }
            Row(!threw && CGRectEqualToRect(b, CGRectMake(3, 5, 40, 40)), [NSString stringWithFormat:@"%s: a plain object instead of an icon's view, the Dock %s: iPadOS's answer, and no crash", SideName(side), at ? "away" : "there"]);
        }
        // not ours: a Home Screen icon on the page beside, no icon, a TV's switcher, no such method, a way that is none
        s.away = 1; StageUp(s); SBFluidSwitcherViewController *vc = (id)Switcher([KSwitcher17 class], YES);
        SBIconView *page = [[SBIconView alloc] initWithFrame:CGRectMake(side == MSBDDockLeft ? -58 : 1348, 300, 76, 76)]; page.what = @"page"; page.scale = 1; page.pic = [[SBIconImageView alloc] initWithFrame:CGRectMake(8, 8, 60, 60)]; [page addSubview:page.pic];
        [vc.view addSubview:page]; [gIcons addObject:page];
        CGRect a = [vc apples:@"page"], b = Asked(vc, @"page");
        Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: an icon of the Home Screen beyond the edge is iPadOS's own matter", SideName(side)]);
        SBIconView *open = [[SBIconView alloc] initWithFrame:CGRectMake(300, 400, 76, 76)]; open.what = @"open"; open.scale = 1; open.pic = [[SBIconImageView alloc] initWithFrame:CGRectMake(8, 8, 60, 60)]; [open addSubview:open.pic];
        [gHost addSubview:open]; [gIcons addObject:open]; a = [vc apples:@"open"]; b = Asked(vc, @"open");
        Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: an app in an open folder of the Dock (beside the platter, in the Dock's window) is iPadOS's own matter", SideName(side)]);
        a = Asked(vc, @"nobody");
        Row(CGRectIsNull(a), [NSString stringWithFormat:@"%s: no icon, no place", SideName(side)]);
        CGRect was = gIcons[2].pic.bounds; gIcons[2].pic.bounds = CGRectZero; a = [vc apples:@"app2"]; b = Asked(vc, @"app2"); gIcons[2].pic.bounds = was;
        Row(CGRectIsEmpty(a) && !memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: an empty answer stays iPadOS's", SideName(side)]);
        gOther = [[KWindow alloc] initWithFrame:gWin.bounds]; [gOther addSubview:vc.view]; a = [vc apples:@"app4"];
        gOther.otherScreen = (id)[NSObject new]; b = Asked(vc, @"app4"); gOther.otherScreen = nil;
        Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: a TV's own switcher keeps iPadOS's answer", SideName(side)]);
        [gGlass addSubview:vc.view]; gOther = nil;
        StageUp((Stage){ side, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 0 }); vc = (id)Switcher([KSwitcherOdd class], YES); CGRect rest = [vc apples:@"app4"];
        s.away = 1; StageUp(s); vc = (id)Switcher([KSwitcherOdd class], YES);
        b = Asked(vc, @"app4");
        Row(Off(b, rest) < 0.01, [NSString stringWithFormat:@"%s: the question for the icon in another shape is never asked; its place tells the icon (%.2f pt off)", SideName(side), Off(b, rest)]);
    }
    printf("%d rows, %d failed\n", gRows, gFails);
    return gFails ? 1 : 0;
} }
