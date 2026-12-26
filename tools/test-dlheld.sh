#!/bin/bash
# test-dlheld.sh: an open Downloads stack while an item is held or has its menu open (700): what came or went meanwhile shows as soon as that is over, in both
# styles, and On My iPad's first file comes in, its last one goes. The real functions of dock/Downloads.m on stand-ins, then made-to-fail copies.
# TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/dock/Downloads.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define DMLog(...) (void)(__VA_ARGS__)
enum { MSBD_DL_VIEW_NONE, MSBD_DL_VIEW_FAN, MSBD_DL_VIEW_GRID }; static const NSUInteger kSearchShown = 50;
@interface DMDownload : NSObject @property BOOL active, cancellable; @property (copy) NSString *activeKey, *folded; @property (strong) NSURL *url; @end @implementation DMDownload @end
@interface DMDownloadSource : NSObject @property (copy) NSString *name; @end @implementation DMDownloadSource @end
@interface UIView : NSObject @property (strong) NSMutableArray *subviews; @property CGRect frame; @property BOOL hidden; @end @implementation UIView - (instancetype)init { if ((self = [super init])) _subviews = [NSMutableArray array]; return self; } @end
@interface UILabel : UIView @property (copy) NSString *text; @end @implementation UILabel @end
@interface DMDownloadRow : UIView @property (strong) DMDownload *download; - (void)dm_updateActiveFromDownload:(DMDownload *)d; @end static int gTicks; @implementation DMDownloadRow - (void)dm_updateActiveFromDownload:(DMDownload *)d { gTicks++; self.download = d; } @end
static BOOL gMenu; static BOOL DMDLItemMenuOpen(void) { return gMenu; } static NSArray *DMActiveDownloadsSnapshot(void) { return @[]; } static NSArray *gActive; static int gLooks; static NSArray *DMMergeActiveAndCompleted(NSArray *a) { gLooks++; return gActive ? [gActive arrayByAddingObjectsFromArray:a] : a; }
static NSString *DMFold(NSString *s) { return s.lowercaseString; } static NSString *DMDLNormPath(NSString *p) { return p; } static NSSet *gDLMainActivePaths; static BOOL MSBDDLMacRebuild(int v, int c, int r, NSUInteger n, int side, int m) { return NO; }
static BOOL DMDLSameSources(NSArray *a, NSArray *b) { return [[a valueForKey:@"name"] ?: @[] isEqual:[b valueForKey:@"name"] ?: @[]]; } static BOOL DMDLSameItems(NSArray *a, NSArray *b) { return [[a valueForKey:@"url"] ?: @[] isEqual:[b valueForKey:@"url"] ?: @[]]; }
@interface DMDownloadsPanel : NSObject
+ (instancetype)shared; - (void)dm_applyMergedItemsInOpenPanel;
@property BOOL applyWaits, dragLifted, open; @property (strong) UIView *panel, *list; @property (strong) UILabel *searchField, *emptyLabel; @property (weak) id dragRow; @property int macView, macGridCols, macGridRows, macDockSide, macGridMaxRows, heads, fills; @property (strong) NSArray *items, *results, *completedItems, *searchIndex, *sources;
@end
@implementation DMDownloadsPanel
+ (instancetype)shared { static id s; if (!s) s = [self new]; return s; }
- (BOOL)isOpen { return self.open; } - (void)dm_buildHeader { self.heads++; } - (void)relayoutAnimated:(BOOL)a {} - (void)dm_rebuildMac {}
- (void)fillList:(NSArray *)w { self.fills++; [self.list.subviews removeAllObjects]; CGFloat y = 1000; for (DMDownload *d in w) { DMDownloadRow *r = [DMDownloadRow new]; r.download = d; r.frame = CGRectMake(0, y, 10, 10); y -= 10; [self.list.subviews addObject:r]; } }
- (void)dm_fillFan { [self fillList:self.results]; } - (void)dm_fillGrid { [self fillList:self.results]; }
#include "panel.inc"
@end
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSArray *files(NSString *n) { NSMutableArray *a = [NSMutableArray array]; for (NSString *x in [n componentsSeparatedByString:@" "]) if (x.length) { DMDownload *d = [DMDownload new]; d.url = [NSURL fileURLWithPath:[@"/d/" stringByAppendingString:x]]; [a addObject:d]; } return a; }
static NSArray *from(NSString *n) { NSMutableArray *a = [NSMutableArray array]; for (NSString *x in [n componentsSeparatedByString:@" "]) { DMDownloadSource *s = [DMDownloadSource new]; s.name = x; [a addObject:s]; } return a; }
static NSString *shown(void) { NSMutableArray *a = [NSMutableArray array]; for (DMDownloadRow *r in [DMDownloadsPanel shared].list.subviews) [a addObject:r.download.url.lastPathComponent ?: @"-"]; return [a componentsJoinedByString:@" "]; }
int main(void) { @autoreleasepool { for (int mac = 0; mac < 2; mac++) { DMDownloadsPanel *p = [DMDownloadsPanel shared]; const char *st = mac ? "Mac stack" : "tweak's stack"; char b[200];
#define OK(w, y) do { snprintf(b, sizeof b, "%s: %s", st, w); ok(b, y); } while (0)
    p.open = YES; p.panel = [UIView new]; p.list = [UIView new]; p.macView = mac ? MSBD_DL_VIEW_FAN : MSBD_DL_VIEW_NONE; p.sources = from(@"Safari"); p.completedItems = files(@"a b"); p.results = nil; p.heads = 0; gMenu = NO; p.dragRow = nil; [p dm_applyMergedItemsInOpenPanel];
    DMDLOpenStackFollows(from(@"Safari"), files(@"a b c")); OK("a file comes: it is there at once", [shown() isEqual:@"a b c"]);
    gMenu = YES; DMDLOpenStackFollows(from(@"Safari"), files(@"a c")); run(0.6); OK("an item's menu is open and a file goes: the rows stay under it", [shown() isEqual:@"a b c"]);
    gMenu = NO; run(0.6); OK("... the menu closes: the file is gone from the stack", [shown() isEqual:@"a c"]);
    id held = p.list.subviews[0]; p.dragRow = held; DMDLOpenStackFollows(from(@"Safari"), files(@"a c d")); DMDLOpenStackFollows(from(@"Safari"), files(@"a c d e")); run(0.5); BOOL kept = [shown() isEqual:@"a c"]; p.dragRow = nil; int f = p.fills; run(0.6); OK("an item is held while two come: both are there once it is let go, built once", kept && [shown() isEqual:@"a c d e"] && p.fills == f + 1);
    p.dragRow = p.list.subviews[0]; gLooks = 0; for (int i = 0; i < 5; i++) DMDLOpenStackFollows(from(@"Safari"), files(i % 2 ? @"a c d e" : @"a c d")); run(1.7); OK("held for long while many come and go: one look at a time", gLooks <= 9); p.dragRow = nil; run(0.6);
    f = p.fills; run(1.0); OK("... and then nothing goes on", p.fills == f && !p.applyWaits);
    DMDLOpenStackFollows(from(@"Safari iPad"), files(@"a c d e x")); OK("On My iPad's first file: it comes into the open stack", [shown() isEqual:@"a c d e x"] && p.heads == !mac);
    DMDLOpenStackFollows(from(@"Safari"), files(@"a c d e")); OK("... and its last one goes", [shown() isEqual:@"a c d e"] && p.sources.count == 1);
    f = p.fills; int h = p.heads; DMDLOpenStackFollows(from(@"Safari"), files(@"a c d e")); OK("nothing changed: nothing is built", p.fills == f && p.heads == h);
    gMenu = YES; DMDLOpenStackFollows(from(@"Safari"), files(@"a")); p.open = NO; gMenu = NO; f = p.fills; run(0.6); OK("the stack closes with the menu: nothing is built after it", p.fills == f); } return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1"; { fn "$2" '- (void)dm_applyWhenFree {'; fn "$2" '- (void)dm_applyMac:('; fn "$2" '- (void)dm_applyMergedItemsInOpenPanel {'; } > "$1/panel.inc"; fn "$2" 'static void DMDLOpenStackFollows(' > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-objc-method-access -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0; [ -n "$TREE" ] && exit $bad
broke() { n=$((n+1)); local d="$W/b$n"; mkdir -p "$d"; A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$S" > "$d/s.m"; cmp -s "$S" "$d/s.m" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s.m" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "the Mac stack waits for the next change" '{ [self dm_applyWhenFree]; return; }' 'return;'
broke "the tweak's stack waits for the next change" '} else [self dm_applyWhenFree];' '}'
broke "every change plans its own look" 'if (self.applyWaits) return;' ''
broke "other sources are not followed" 'if (![p isOpen] || (!other && DMDLSameItems(p.completedItems, items))) return;' 'if (![p isOpen] || other || DMDLSameItems(p.completedItems, items)) return;'
broke "the folder buttons stay" 'if (!p.macView) [p dm_buildHeader];' ''
fi
exit $bad
