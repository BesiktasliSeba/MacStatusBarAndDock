#!/bin/bash
# test-bannerreply.sh: a Mac banner's button and its reply field at work (1.9.5.3): how long a banner is held for words that wait, who gets the keys back, which
# banner a drag may put away, one click = one action, the button's name before its action, and the way to iPadOS's larger view. The real functions of
# statusbar/MSBDControlCenterToday.x (DMBannerHelper) and common/BannerActions.h on stand-ins, then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "BannerActions.h"
#undef kMSBDBannerWordsWait
#define kMSBDBannerWordsWait 0.3
#define DMLog(...) (void)(__VA_ARGS__)
#define DM_FEATURE_MARK(x) (void)0
#define kMSBDFadeTime 0.0
#define NSFontAttributeName @"font"
#define UIControlStateNormal 0
#define NSTextAlignmentRight 2
static double gNow = 1000; static double CACurrentMediaTime(void) { return gNow; }
static BOOL MSBReduceMotion(void) { return YES; } static BOOL DMBannerRTL(void) { return NO; }
@interface NSString (Width) - (CGSize)sizeWithAttributes:(NSDictionary *)a; @end @implementation NSString (Width) - (CGSize)sizeWithAttributes:(NSDictionary *)a { return CGSizeMake(7.0 * self.length, 14); } @end
@class UIWindow, DMBannerHelper;
@interface UIView : NSObject @property (nonatomic, weak) UIWindow *window; @property (nonatomic) CGRect bounds; @property (nonatomic) CGFloat alpha; @property (nonatomic) CGAffineTransform transform; @property (nonatomic) BOOL userInteractionEnabled, hidden; @property (nonatomic) CGPoint at; @end
@implementation UIView - (void)removeFromSuperview {} - (void)layoutIfNeeded {}
+ (void)performWithoutAnimation:(void (^)(void))b { b(); } + (void)animateWithDuration:(double)d animations:(void (^)(void))a completion:(void (^)(BOOL))c { a(); c(YES); }
- (CGRect)convertRect:(CGRect)r toView:(id)v { return r; } @end
static NSMutableArray<UIWindow *> *gWindows;
@interface UIWindow : UIView @property (nonatomic) BOOL isKeyWindow; - (void)makeKeyWindow; @end
@implementation UIWindow - (void)makeKeyWindow { for (UIWindow *w in gWindows) w.isKeyWindow = NO; self.isKeyWindow = YES; } @end
static NSArray *DMAllWindows(void) { return gWindows; }
@interface UILabel : UIView @property (nonatomic, copy) NSString *text; @property (nonatomic, strong) id font; @property (nonatomic) long textAlignment; @end @implementation UILabel @end
@interface UIButton : UIView @property (nonatomic, strong) UILabel *titleLabel; @property (nonatomic, copy) NSString *name; - (void)setTitle:(NSString *)t forState:(int)s; - (NSString *)titleForState:(int)s; @end
@implementation UIButton - (instancetype)init { if ((self = [super init])) { _titleLabel = [UILabel new]; _titleLabel.font = @"f"; } return self; } - (void)setTitle:(NSString *)t forState:(int)s { self.name = t; } - (NSString *)titleForState:(int)s { return self.name; } @end
@interface DMBannerReplyField : UIView @property (nonatomic, copy) NSString *text; @property (nonatomic, weak) id delegate; @property (nonatomic, copy) dispatch_block_t onEscape; @property (nonatomic) BOOL isFirstResponder; - (void)becomeFirstResponder; - (void)resignFirstResponder; @end
typedef DMBannerReplyField UITextField;
@interface UIGestureRecognizer : NSObject @property (nonatomic, strong) UIView *view; @property (nonatomic, strong) UIView *over; - (CGPoint)locationInView:(UIView *)v; @end
@implementation UIGestureRecognizer - (CGPoint)locationInView:(UIView *)v { return v == self.over ? CGPointMake(20, 20) : CGPointMake(-500, 20); } @end
@interface UIHoverGestureRecognizer : UIGestureRecognizer @property (nonatomic) int state; @end @implementation UIHoverGestureRecognizer @end enum { UIGestureRecognizerStateBegan = 1, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded };
@interface UIViewController : NSObject @end @implementation UIViewController @end
@interface Act : NSObject @property (copy) NSString *title; @property BOOL text, stays; @end @implementation Act @end
static Act *act(NSString *t) { Act *a = [Act new]; a.title = t; return a; }
static NSMutableArray *gRan; static int gShown, gReplies, gLeaves;
@interface Look : UIViewController - (void)contentProvider:(id)p performAction:(Act *)a animated:(BOOL)y; @end @implementation Look - (void)contentProvider:(id)p performAction:(Act *)a animated:(BOOL)y { [gRan addObject:a.title]; } @end
static id DMCall(id o, NSString *k) { return [o respondsToSelector:NSSelectorFromString(k)] ? ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(k)) : nil; }
static BOOL MSBDFocusHas(id o, SEL s, const char *t) { return [o respondsToSelector:s]; }
static BOOL DMBannerTextInput(Act *a) { return a.text; } static BOOL DMBannerStays(Act *a) { return a.stays; } static BOOL DMBannerBool(id o, NSString *n) { return NO; }
static id MSBDCoreActiveApp(void) { return nil; } static void MSBDKeyboardDockWatch(void) {} static void DMCloseOverlay(void) {}
static dispatch_block_t DMCloseThen(dispatch_block_t b) { return b; }
@interface DMRow : UIView @property (nonatomic, strong) UILabel *label; @property (nonatomic, copy) NSString *title; @property (nonatomic, copy) dispatch_block_t handler; - (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)e handler:(dispatch_block_t)h; @end
@implementation DMRow - (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)e handler:(dispatch_block_t)h { if ((self = [super init])) { _title = [t copy]; _handler = [h copy]; _label = [UILabel new]; } return self; } @end
@interface DMBannerRow : DMRow @property (nonatomic) BOOL destructive; @property (nonatomic, copy) dispatch_block_t picked; @end @implementation DMBannerRow @end
static __weak DMBannerHelper *gDMBannerTyping, *gDMBannerMenuOf;
@interface DMBannerHelper : NSObject
@property (nonatomic, weak) UIView *banner, *menu; @property (nonatomic, strong) UIButton *closeButton, *optionsButton, *sendButton; @property (nonatomic, strong) UIView *replyBox; @property (nonatomic, strong) DMBannerReplyField *field;
@property (nonatomic, assign) BOOL hovered, picking, held; @property (nonatomic, assign) int kind, waits, holds; @property (nonatomic, assign) double secondaryAt, lookedAt, ranAt, changedAt; @property (nonatomic, copy) NSString *saw; @property (nonatomic, strong) id replyAction, keysLock, holdTarget; @property (nonatomic, weak) UIWindow *previousKey; @property (nonatomic, copy) NSString *front, *said;
@property (nonatomic, strong) NSArray *acts; @property (nonatomic, copy) NSString *text; @property (nonatomic) BOOL more; @property (nonatomic, strong) NSArray *rows; @property (nonatomic, strong) Look *look;
- (void)giveKeys; - (void)takeKeys; - (void)hold:(BOOL)on; - (void)keys:(BOOL)on; - (void)endReply:(NSString *)why; - (void)show; - (void)run:(id)a; - (void)picked; - (void)refreshButton; - (void)options; - (void)keysBack:(NSString *)why; - (void)hover:(UIHoverGestureRecognizer *)g; - (void)seeChange;
@end
@implementation DMBannerReplyField
- (void)becomeFirstResponder { if (self.isFirstResponder) return; self.isFirstResponder = YES; [self.delegate performSelector:@selector(textFieldDidBeginEditing:) withObject:self]; }
- (void)resignFirstResponder { if (!self.isFirstResponder) return; self.isFirstResponder = NO; [self.delegate performSelector:@selector(textFieldDidEndEditing:) withObject:self]; }
@end
@implementation DMBannerHelper
- (void)hold:(BOOL)on { if (on != self.held) { self.held = on; self.holds++; } } - (void)keys:(BOOL)on { self.keysLock = on ? @1 : nil; } - (void)grow {} - (void)layout {} - (void)showButtons {}
- (UIViewController *)shortLook { return self.look; } - (BOOL)contentShown { return YES; } - (NSString *)says { return self.text; } - (NSArray *)actions { return self.acts; } - (BOOL)moreToSee { return self.more; } - (void)show { gShown++; } - (void)picked { self.picking = NO; } - (void)reply:(id)a { gReplies++; } - (void)leaveSoon { gLeaves++; }
- (UIView *)menuHost { return nil; } - (void)openMenu:(NSArray *)rows under:(CGRect)at atPoint:(BOOL)p { self.rows = rows; }
#include "cut.inc"
@end
#include "busy.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static UIWindow *app, *finder, *banners;
static UIView *view(UIWindow *w) { static NSMutableArray *keep; if (!keep) keep = [NSMutableArray array]; UIView *v = [UIView new]; v.window = w; v.bounds = CGRectMake(0, 0, 360, 80); [keep addObject:v]; return v; }
static DMBannerHelper *banner(NSArray *acts) { DMBannerHelper *h = [DMBannerHelper new]; h.banner = view(banners); h.optionsButton = [UIButton new]; h.acts = acts; h.text = @"one"; h.look = [Look new]; [h refreshButton]; return h; }
static void type(DMBannerHelper *h, NSString *t) {   // (as -reply: ends)
    h.replyBox = [UIView new]; h.field = [DMBannerReplyField new]; h.field.delegate = h; h.field.text = t; gDMBannerTyping = h; [h hold:YES]; h.previousKey = nil; [h takeKeys]; [h.field becomeFirstResponder]; }
static NSString *names(DMBannerHelper *h) { NSMutableArray *a = [NSMutableArray array]; for (id r in h.rows) [a addObject:r == NSNull.null ? @"-" : [r title]]; return [a componentsJoinedByString:@","]; }
static BOOL drag(UIView *over) { UIGestureRecognizer *g = [UIGestureRecognizer new]; g.view = banners; g.over = over; return !DMBannerBusy(g); }
int main(void) { @autoreleasepool {
    app = [UIWindow new]; finder = [UIWindow new]; banners = [UIWindow new]; banners.window = banners; gWindows = [@[app, finder, banners] mutableCopy]; gRan = [NSMutableArray array]; [app makeKeyWindow];
    // the hold and the keys
    DMBannerHelper *h = banner(@[act(@"Reply")]); type(h, @"half a"); ok("a reply is typed: the banner is held and has the keys", h.held && banners.isKeyWindow && h.keysLock);
    run(0.6); ok("... as long as one types", h.held);
    [h keysBack:@"a touch elsewhere"]; ok("a click into the app: it has the keys, the words wait, the banner is still held", app.isKeyWindow && !h.keysLock && h.replyBox && h.held && [h.field.text isEqual:@"half a"]);
    run(0.6); ok("... for a while only: then the next banners come", !h.held && h.replyBox);
    [h.field becomeFirstResponder]; ok("typed on: held again, with the keys", h.held && banners.isKeyWindow); [h keysBack:@"a touch elsewhere"]; run(0.15); [h.field becomeFirstResponder]; run(0.4);
    ok("back in the field before the while is over: it stays held", h.held && banners.isKeyWindow);
    [h keysBack:@"another app"]; [finder makeKeyWindow]; h.banner.window = nil; [h endReply:@"the banner went away"]; ok("closed while one types in another window of ours: that one keeps the keys", finder.isKeyWindow && !app.isKeyWindow && !h.held && !h.replyBox);
    [app makeKeyWindow]; h = banner(@[act(@"Reply")]); type(h, @"abc"); [h endReply:@"Esc"]; ok("Esc: the app has the keys again, nothing is held or kept", app.isKeyWindow && !h.held && !h.field && !h.previousKey);
    h = banner(@[act(@"Reply")]); type(h, @"  "); [h keysBack:@"a touch elsewhere"]; ok("an empty field goes at once", !h.replyBox && !h.held);
    // the drags
    h = banner(@[act(@"Reply")]); type(h, @"abc"); UIView *call = view(banners); ok("while one types no drag puts that banner away", !drag(h.banner)); ok("... a call beside it is dragged as ever", drag(call));
    [h keysBack:@"a touch elsewhere"]; ok("words that wait: its banner goes by a flick up", drag(h.banner)); [h endReply:@"x"]; gDMBannerMenuOf = h; ok("a menu of a banner is open: no drag of any", !drag(h.banner) && !drag(call)); gDMBannerMenuOf = nil; ok("nothing open: iPadOS's", drag(h.banner));
    // one click, one action
    h = banner(@[act(@"Like")]); [h options]; gNow += 0.2; [h options]; ok("a double click runs the action once", gRan.count == 1 && gLeaves == 1); gNow += 5; [h options]; ok("... later it runs again", gRan.count == 2);
    Act *stays = act(@"Next"); stays.stays = YES; h = banner(@[stays]); [gRan removeAllObjects]; [h options]; gNow += 0.2; [h options]; ok("one whose notification stays: every click", gRan.count == 2);
    // the name before the action
    h = banner(@[act(@"Archive"), act(@"Mute")]); [gRan removeAllObjects]; ok("two actions: Options", [h.optionsButton.name isEqual:@"Options"]); h.acts = @[act(@"Delete")]; [h options];
    ok("its app puts another notification there: the new name is shown, nothing runs", !gRan.count && !h.rows && [h.optionsButton.name isEqual:@"Delete"]); [h options]; ok("... the next click runs it", [gRan isEqual:@[@"Delete"]]);
    h = banner(@[act(@"Archive"), act(@"Mute")]); h.acts = @[act(@"Delete")]; gNow += 1; UIHoverGestureRecognizer *g = [UIHoverGestureRecognizer new]; g.state = UIGestureRecognizerStateChanged; [h hover:g]; ok("the pointer moves on the banner: the name follows", [h.optionsButton.name isEqual:@"Delete"]);
    h = banner(@[act(@"Archive")]); [gRan removeAllObjects]; h.text = @"another mail"; [h options]; ok("another notification with the same button: the click meant the one before, nothing runs", !gRan.count); [h options]; ok("... the next click runs it", gRan.count == 1);
    h = banner(@[act(@"Archive")]); [gRan removeAllObjects]; h.text = @"another mail"; [h seeChange]; gNow += 0.3; [h options]; ok("seen to change 0.3 s ago: nobody has read it yet", !gRan.count); gNow += 0.5; [h options]; ok("... after that one click is enough", gRan.count == 1);
    h = banner(@[act(@"Archive"), act(@"Mute")]); h.text = @"another mail"; [h options]; ok("a menu opens at once, its rows are read there", [names(h) isEqual:@"Archive,Mute,-,Show"]);
    // the way to the larger view
    h = banner(@[act(@"Reply")]); h.more = YES; [h refreshButton]; ok("a photo and one action: Options", [h.optionsButton.name isEqual:@"Options"]); [h options]; ok("... with the action and Show in the menu", [names(h) isEqual:@"Reply,-,Show"]);
    gShown = 0; DMRow *last = h.rows.lastObject; if ([last isKindOfClass:[DMRow class]]) last.handler(); ok("... and Show opens iPadOS's larger view", gShown == 1);
    h = banner(@[act(@"Archive"), act(@"Mute")]); [h options]; ok("nothing more to see that is known of: Show stands there all the same (828)", [names(h) isEqual:@"Archive,Mute,-,Show"]); gRan = [NSMutableArray array]; h = banner(@[]); h.more = YES; [h refreshButton]; [h options]; ok("no action: Show, as before", gShown == 2 && !gRan.count);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^[-s].*\{ .*\}$/) {exit}' "$1"; }
go() {   # go <folder> <MSBDControlCenterToday.x> <BannerActions.h>
  mkdir -p "$1"; cp "$3" "$1/BannerActions.h"; sed -n '/^@implementation DMBannerHelper$/,/^@end$/p' "$2" > "$1/helper"
  for h in '- (void)takeKeys {' '- (void)giveKeys {' '- (void)letGoLater {' '- (void)keysBack:' '- (void)textFieldDidBeginEditing:' '- (void)textFieldDidEndEditing:' '- (void)endReply:' '- (BOOL)ranJustNow' '- (void)seeChange {' '- (void)refreshButton {' '- (void)options {' '- (void)run:' '- (void)hover:'; do fn "$1/helper" "$h"; done > "$1/cut.inc"
  fn "$2" 'static BOOL DMBannerBusy(' > "$1/busy.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-undeclared-selector -Wno-arc-performSelector-leaks -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" 2> "$1/cc" || { head -20 "$1/cc"; return 9; }; "$1/t"; }
C=$R/statusbar/MSBDControlCenterToday.x; H=$R/common/BannerActions.h
go "$W/real" "$C" "$H" || bad=1; n=0; [ -n "$TREE" ] && exit $bad
broke() {   # $1 what, $2 C or H, $3 the line that stands there, $4 what the copy has
  n=$((n+1)); local d="$W/b$n" f=$C; [ "$2" = H ] && f=$H; mkdir -p "$d"; A="$3" B="$4" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$f" > "$d/f"; cmp -s "$f" "$d/f" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  if [ "$2" = H ]; then go "$d" "$C" "$d/f"; else go "$d" "$d/f" "$H"; fi > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "held as long as words wait" C '    if (self.replyBox) [self letGoLater];' ''
broke "let go in the middle of the typing" C 'if (!h.replyBox || h.waits != mine) return;' 'if (!h.replyBox) return;'
broke "not held again when one types on" C '    self.waits++;
    [self hold:YES];' '    self.waits++;'
broke "the keys given back a second time" C '    self.previousKey = nil;   // (given back once' '    // (given back once'
broke "no drag while words wait" C 'gDMBannerTyping.field.isFirstResponder ? gDMBannerTyping.banner : nil' 'gDMBannerTyping.banner'
broke "no drag of a call beside it" C ' && CGRectContainsPoint(typing.bounds, [g locationInView:typing])' ''
broke "a double click runs it twice" H 'return sinceRun >= 0.0 && sinceRun < kMSBDBannerRunGap;' 'return 0;'
broke "one that stays runs once" C 'if (!DMBannerStays(action)) self.ranAt' 'self.ranAt'
broke "an action runs before its name was shown" C '    if (self.kind != was || ![[self.optionsButton titleForState:UIControlStateNormal] isEqualToString:name] || (other' '    if ((other'
broke "another message under the same button is acted on" C ' || (other && self.kind == kMSBDBannerButtonOne)' ''
broke "a change seen a moment ago does not count" C ' || (self.changedAt > 0 && CACurrentMediaTime() - self.changedAt < kMSBDBannerReadGap)' ''
broke "the name is read once" C ' || (show && CACurrentMediaTime() - self.lookedAt > 0.5)' ''
broke "no way to the photo" H 'actions == 1 && !moreToSee && ' 'actions == 1 && '
broke "no Show in the menu" C '    {   // (iPadOS'\''s larger view, always' '    if (0) {   // (iPadOS'\''s larger view, always'
broke "Show only when more is known of" C '    {   // (iPadOS'\''s larger view, always' '    if ([self moreToSee]) {   // (iPadOS'\''s larger view, always'
fi
[ $bad = 0 ] && echo "test-bannerreply: all pass" || echo "test-bannerreply: FAILED"
exit $bad
