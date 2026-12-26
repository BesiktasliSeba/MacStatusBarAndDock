#!/bin/bash
# test-twodrags.sh: two fingers carry two things: what the first one lets go of is never the second one's (693). The Downloads stack's press (dock/Downloads.m
# -rowPress:), its way into Finder's one drag and the sidebar's drives (statusbar/MSBDNativeWindowFinder.m), the real code on stand-ins; the lists' and the desktop's
# presses by their lines. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; D=$R/dock/Downloads.m; F=$R/statusbar/MSBDNativeWindowFinder.m; K=$R/statusbar/MSBDDesktopNotes.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define DMLog(...) (void)(__VA_ARGS__)
#define DM_FEATURE_MARK(x)
#define NS_(x) @#x
typedef NS_ENUM(NSInteger, UIGestureRecognizerState) { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled, UIGestureRecognizerStateFailed };
enum { UIKeyModifierAlternate = 1, UIImpactFeedbackStyleLight = 0 };
@interface UIImpactFeedbackGenerator : NSObject - (id)initWithStyle:(int)s; - (void)impactOccurred; @end @implementation UIImpactFeedbackGenerator - (id)initWithStyle:(int)s { return [self init]; } - (void)impactOccurred {} @end
@protocol UICoordinateSpace @end
@interface UIScreen : NSObject <UICoordinateSpace> + (UIScreen *)mainScreen; @property (readonly) id<UICoordinateSpace> coordinateSpace; @end @implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; return s ?: (s = [UIScreen new]); } - (id<UICoordinateSpace>)coordinateSpace { return self; } @end
@interface UIWindow : NSObject @property (strong) UIScreen *screen; @end @implementation UIWindow @end
@interface UIView : NSObject @property (strong) UIWindow *window; @property (weak) UIView *superview; @property (nonatomic) CGFloat alpha; @property (nonatomic) CGRect bounds; @property (strong) NSMutableArray *gestureRecognizers; @end
@implementation UIView - (id)init { if ((self = [super init])) { _gestureRecognizers = [NSMutableArray array]; } return self; } - (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { return p; } - (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)s { return r; } + (void)animateWithDuration:(double)d animations:(dispatch_block_t)b { b(); } @end
@interface UIGestureRecognizer : NSObject @property (weak) UIView *view; @property UIGestureRecognizerState state; @property BOOL enabled; @property NSInteger modifierFlags; @property CGPoint at; - (CGPoint)locationInView:(id)v; @end @implementation UIGestureRecognizer - (CGPoint)locationInView:(id)v { return self.at; } @end
@interface UILongPressGestureRecognizer : UIGestureRecognizer @end @implementation UILongPressGestureRecognizer @end
@interface UIScrollView : UIView @property BOOL isDecelerating, isDragging; @property (strong) UIGestureRecognizer *panGestureRecognizer; @end @implementation UIScrollView @end
@interface DMFDrag : NSObject @property (copy) NSArray *items; @property BOOL finished; @end @implementation DMFDrag @end
@interface DMFinderItem : NSObject @property (copy) NSString *path; @end @implementation DMFinderItem @end static DMFinderItem *DMFinderItemFor(NSString *p) { DMFinderItem *i = [DMFinderItem new]; i.path = p; return i; }
static DMFDrag *gFD; static NSMutableArray *gDid; static UIScreen *gFDScreen; static CGRect gFDFromRect; static BOOL gFinderOn = YES; static id DMFinderOps(void) { return nil; } static UIView *gOverlay, *gNativeRotator; static void DMCloseOverlay(void) {}
static void DMFinderDragBegin(id from, NSArray *items, CGPoint sp) { if (gFD) [gDid addObject:[@"stays " stringByAppendingString:[(DMFinderItem *)gFD.items[0] path]]]; gFD = [DMFDrag new]; gFD.items = items; }
static void DMFinderDragMove(CGPoint sp, BOOL o) { if (gFD) [gDid addObject:[@"moves " stringByAppendingString:[(DMFinderItem *)gFD.items[0] path]]]; }
static void DMFinderDragEnd(CGPoint sp, BOOL drop, BOOL o) { if (!gFD) return; [gDid addObject:[NSString stringWithFormat:@"%@ %@ at %.0f", drop ? @"drops" : @"stays", [(DMFinderItem *)gFD.items[0] path], sp.x]]; gFD = nil; }
#include "finder.inc"
#define dlsym(h, n) (!strcmp((n), "MSBDFinderDragBeginPaths") ? (void *)MSBDFinderDragBeginPaths : !strcmp((n), "MSBDFinderDragMoveTo") ? (void *)MSBDFinderDragMoveTo : (void *)MSBDFinderDragEndAt)
#define RTLD_DEFAULT NULL
static const double kDMDLHoldMenu = 0.45; static void DMDLItemMenuClose(void) {} static BOOL DMDLHoldEndOpens(BOOL menu, BOOL drop) { return !menu && drop; }
@interface DMDownload : NSObject @property BOOL active; @property (strong) NSURL *url; @end @implementation DMDownload @end
@interface DMDownloadRow : UIView @property (strong) DMDownload *download; @property BOOL highlighted; @end @implementation DMDownloadRow @end
@interface DMDownloadsPanel : NSObject @property (strong) UIScrollView *list; @property (strong) UIView *panel, *arrow; @property (weak) DMDownloadRow *dragRow; @property CGPoint dragStart; @property BOOL dragLifted, holdMenuOpened, dismissAfterDrag; @property NSUInteger holdSerial; + (instancetype)shared; - (BOOL)isOpen; - (void)rowPress:(UILongPressGestureRecognizer *)g; @end
@implementation DMDownloadsPanel + (instancetype)shared { return nil; } - (BOOL)isOpen { return YES; } - (BOOL)openItemMenu:(id)r at:(CGPoint)p how:(id)h { return NO; } - (void)dismissAnimated:(BOOL)a { [gDid addObject:@"the stack goes"]; } - (void)rowTapped:(DMDownloadRow *)r event:(id)e { [gDid addObject:[@"opens " stringByAppendingString:r.download.url.lastPathComponent]]; }
#include "stack.inc"
@end
// a Finder window's sidebar
@interface NSIndexPath (S) @property (readonly) NSInteger section, row; @end @implementation NSIndexPath (S) - (NSInteger)section { return 0; } - (NSInteger)row { return 0; } @end
@interface Side : UIView @end @implementation Side - (NSIndexPath *)indexPathForRowAtPoint:(CGPoint)p { return [NSIndexPath indexPathWithIndex:0]; } - (UIView *)cellForRowAtIndexPath:(id)i { return nil; } @end
@interface DMFinderWindow : NSObject { @public DMFinderItem *_sideDrive; CGPoint _sideStart; BOOL _sideLifted; __weak UIView *_sideCell; __weak DMFDrag *_sideOf; NSUInteger _sideSerial; Side *_sidebar; NSArray *_places; } - (void)dm_sideDragPress:(UILongPressGestureRecognizer *)g; @end
@implementation DMFinderWindow - (BOOL)dm_optionHeld:(id)g { return NO; } - (void)dm_sideMenuForDrive:(id)r at:(CGPoint)p {}
#include "side.inc"
@end
static NSString *all(void) { NSString *s = [gDid componentsJoinedByString:@", "]; [gDid removeAllObjects]; return s; }
static int bad; static void ok(const char *w, BOOL y, NSString *s) { printf("%s  %s%s%s\n", y ? "PASS" : "FAIL", w, y ? "" : ": ", y ? "" : s.UTF8String); if (!y) bad = 1; }
static UIWindow *win; static UILongPressGestureRecognizer *finger(UIView *v) { v.window = win; UILongPressGestureRecognizer *g = [UILongPressGestureRecognizer new]; g.view = v; [v.gestureRecognizers addObject:g]; return g; }
static DMDownloadRow *row(NSString *n) { DMDownloadRow *r = [DMDownloadRow new]; r.download = [DMDownload new]; r.download.url = [NSURL fileURLWithPath:[@"/" stringByAppendingString:n]]; return r; }
#define TO(o, m, g, s, x) do { (g).state = UIGestureRecognizerState##s; (g).at = CGPointMake(x, 0); [o m:g]; } while (0)
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; win = [UIWindow new]; win.screen = [UIScreen mainScreen]; DMDownloadsPanel *p = [DMDownloadsPanel new]; p.list = [UIScrollView new]; DMDownloadRow *a = row(@"a"), *b = row(@"b"); UILongPressGestureRecognizer *f1 = finger(a), *f2 = finger(b); NSString *s;
    TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Changed, 50); TO(p, rowPress, f1, Ended, 300); s = all(); ok("one finger: the item of the stack is carried and dropped, the stack goes", [s isEqual:@"moves /a, drops /a at 300, the stack goes"], s);
    TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Ended, 0); s = all(); ok("held and let go: it opens", [s isEqual:@"opens a"], s);
    TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Changed, 50); all(); TO(p, rowPress, f2, Began, 0); TO(p, rowPress, f1, Changed, 60); TO(p, rowPress, f1, Ended, 300); s = all();
    ok("a second finger on another item of the stack: the first one is still dropped, nothing is opened, no picture stays", [s isEqual:@"moves /a, drops /a at 300, the stack goes"] && !gFD, s); TO(p, rowPress, f2, Ended, 0); s = all(); ok("... the second finger's lift does nothing", !s.length, s);
    TO(p, rowPress, f2, Began, 0); TO(p, rowPress, f2, Ended, 0); s = all(); ok("... the next press of that item is taken again", [s isEqual:@"opens b"], s);
    a = row(@"a"); f1 = finger(a); p.dragRow = b; f2.state = UIGestureRecognizerStatePossible; TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Ended, 0); s = all(); ok("a held row whose finger is gone without a word blocks nothing", [s isEqual:@"opens a"], s);
    DMFinderWindow *w = [DMFinderWindow new]; w->_sidebar = [Side new]; w->_places = @[@{@"rows": @[@{@"drive": @YES, @"p": @"/drive"}]}]; UILongPressGestureRecognizer *f3 = finger(w->_sidebar);
    TO(w, dm_sideDragPress, f3, Began, 0); TO(w, dm_sideDragPress, f3, Changed, 40); TO(w, dm_sideDragPress, f3, Ended, 500); s = all(); ok("one finger: a drive of the sidebar is carried and dropped", [s isEqual:@"moves /drive, drops /drive at 500"], s);
    TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Changed, 50); all(); TO(w, dm_sideDragPress, f3, Began, 0); TO(w, dm_sideDragPress, f3, Changed, 40); s = all(); ok("a file is carried, a second finger lifts a drive: the file stays where it is, the drive is carried", [s isEqual:@"stays /a, moves /drive"], s);
    TO(p, rowPress, f1, Changed, 900); TO(p, rowPress, f1, Ended, 900); s = all(); ok("... the first finger's lift over the Trash does not drop the drive there", [s isEqual:@"the stack goes"] && gFD, s);
    TO(w, dm_sideDragPress, f3, Ended, 500); s = all(); ok("... the drive goes where its own finger lets go", [s isEqual:@"drops /drive at 500"], s);
    TO(w, dm_sideDragPress, f3, Began, 0); TO(w, dm_sideDragPress, f3, Changed, 40); all(); TO(p, rowPress, f1, Began, 0); TO(p, rowPress, f1, Changed, 50); all(); TO(w, dm_sideDragPress, f3, Changed, 900); TO(w, dm_sideDragPress, f3, Ended, 900); s = all(); ok("... the other way round: the drive's finger does not drop the file", !s.length && gFD, s);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}/ || /^__attribute__.*\{ .*\}$/) {exit}' "$1"; }
go() { mkdir -p "$1"; { fn "$3" 'static BOOL DMFDIs('; grep '^static __weak DMFDrag \*gFDStack;' "$3"; for h in 'BOOL MSBDFinderDragBeginPaths(' 'void MSBDFinderDragMoveTo(' 'void MSBDFinderDragEndAt('; do fn "$3" "__attribute__((visibility(\"default\"))) $h"; done; } > "$1/finder.inc"
  fn "$3" '- (void)dm_sideDragPress:(UILongPressGestureRecognizer *)g {' > "$1/side.inc"; { fn "$2" '- (BOOL)otherRowHeld:(DMDownloadRow *)row {'; fn "$2" '- (void)rowPress:(UILongPressGestureRecognizer *)g {'; } > "$1/stack.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-deprecated-declarations -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$D" "$F" || bad=1; n=0
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "the lists' press moves and drops only the drag it began" "[ \$(fn \"$F\" '- (void)dm_dragPress:(' | grep -c 'if (_dragLifted && DMFDIs(_dragOf)) DMFinderDrag') = 2 ] && fn \"$F\" '- (void)dm_dragPress:(' | grep -q 'sp); _dragOf = gFD;'"
c "the desktop's too" "[ \$(grep -cE 'if \\(_drag && _drag == gFD\\) DMFinderDrag(Move|End)\\(' \"$K\") = 4 ] && [ \$(grep -cE '(^|[^)]) *DMFinderDrag(Move|End)\\(' \"$K\") = 4 ]"
c "a second finger on a list leaves the first one's place, item and menu alone; once the first one holds or drags it is not taken in at all (682)" "grep -qF 'if ([g.name isEqualToString:@\"dm.finder.drag\"] && (g.state != UIGestureRecognizerStatePossible || g.numberOfTouches)) return g.state == UIGestureRecognizerStatePossible;' \"$F\""
mtf() { n=$((n + 1)); local d="$W/m$n" r a=$D f=$F; mkdir "$d"; if [ "$2" = D ]; then perl -0pe "$3" "$D" > "$d/S"; a=$d/S; cmp -s "$D" "$d/S"; else perl -0pe "$3" "$F" > "$d/S"; f=$d/S; cmp -s "$F" "$d/S"; fi && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$a" "$f" > "$d/out" 2>&1; r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "a second finger takes the stack's press over (up to 1.9.5.2)" D 's/    if \(\[self otherRowHeld:row\]\) return;\n//'
mtf "a row that is not held any more blocks the others" D 's/&& \(g\.state == UIGestureRecognizerStateBegan \|\| g\.state == UIGestureRecognizerStateChanged\)\) return YES;/) return YES;/'
mtf "the stack drops whatever is carried (up to 1.9.5.2)" F 's/if \(DMFDIs\(gFDStack\)\) DMFinderDragEnd/DMFinderDragEnd/'
mtf "the sidebar drops whatever is carried (up to 1.9.5.2)" F 's/_sideLifted && DMFDIs\(_sideOf\)\) DMFinderDragEnd/_sideLifted) DMFinderDragEnd/'
fi
[ $bad = 0 ] && echo "PASS  test-twodrags" || echo "FAIL  test-twodrags"; exit $bad
