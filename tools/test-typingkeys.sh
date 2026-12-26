#!/bin/bash
# test-typingkeys.sh: where the keys go while something is typed (696). A field outside our windows has the typing: Finder and the text window take none of its
# keys. An input method puts a word together: Esc, Return and the arrows are its own at every place of ours. Esc with the App Library open and something in
# front of it, the brightness keys' way up, Esc in a web app, a shortcut's recording that loses the keys. The real functions on stand-ins, then made-to-fail
# copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT; mkdir -p "$W/inc/UIKit"
cat > "$W/inc/UIKit/UIKit.h" <<'EOH'
#pragma once
#import <Foundation/Foundation.h>
typedef NSUInteger UIKeyModifierFlags; enum { UIKeyModifierShift = 1 << 17, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19, UIKeyModifierCommand = 1 << 20 };
@protocol UITextInput <NSObject> @property (nonatomic, readonly) id markedTextRange; @end
@interface UIResponder : NSObject @property (nonatomic) BOOL fr; - (BOOL)isFirstResponder; - (BOOL)resignFirstResponder; - (BOOL)becomeFirstResponder; @property (nonatomic, readonly, getter=isFirstResponder) BOOL firstResponderNow; @end
@interface UIView : UIResponder @property (nonatomic, weak) UIView *superview; @end
@interface UITextField : UIView <UITextInput> @property (nonatomic, strong) id marked; @end
@interface UIWindow : UIView @property (nonatomic) BOOL hidden, isKeyWindow; @property (nonatomic, strong) UIResponder *firstResponder; @end
@interface UIScene : NSObject @end @interface UIWindowScene : UIScene @property (nonatomic, strong) NSArray<UIWindow *> *windows; @end
@interface UIApplication : NSObject @property (nonatomic, strong) NSSet<UIScene *> *connectedScenes; + (UIApplication *)sharedApplication; @end
EOH
cat > "$W/t.m" <<'EOM'
#import <UIKit/UIKit.h>
#include "Composing.h"
#include "AboutWindowMove.h"
@implementation UIResponder - (BOOL)isFirstResponder { return self.fr; } - (BOOL)firstResponderNow { return self.fr; } - (BOOL)resignFirstResponder { self.fr = NO; return YES; } - (BOOL)becomeFirstResponder { self.fr = YES; return YES; } @end
@implementation UIView @end @implementation UITextField - (id)markedTextRange { return self.marked; } @end @implementation UIWindow @end @implementation UIScene @end @implementation UIWindowScene @end
@implementation UIApplication + (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [self new]; return a; } @end
#define DMLog(...) (void)(__VA_ARGS__)
#define DM_FEATURE_MARK(x) (void)0
enum { UIKeyboardHIDUsageKeyboardEscape = 41, UIKeyboardHIDUsageKeyboardReturnOrEnter = 40, kSpace = 44, kV = 25, kDelete = 42 };
@interface UIKey : NSObject @property (nonatomic) long keyCode; @property (nonatomic) UIKeyModifierFlags modifierFlags; @end @implementation UIKey @end
typedef enum { UIPressPhaseBegan } UIPressPhase; @interface UIPress : NSObject @property (nonatomic, strong) UIKey *key; @property (nonatomic) UIPressPhase phase; @property (nonatomic) NSTimeInterval timestamp; @end @implementation UIPress @end
static UIPress *press(long c, UIKeyModifierFlags m) { static double t = 1; UIPress *p = [UIPress new]; p.key = [UIKey new]; p.key.keyCode = c; p.key.modifierFlags = m; p.timestamp = t++; return p; }
@interface DMNativeWindow : UIView @property (nonatomic, copy) NSString *title; @property (nonatomic) BOOL hasSheet; @property (nonatomic) int keys; - (BOOL)dm_handleKey:(UIKey *)k; @end @implementation DMNativeWindow - (BOOL)dm_handleKey:(UIKey *)k { self.keys++; return YES; } @end
static DMNativeWindow *gActive; static id DMNativeActiveApp(void) { return gActive; } static UIView *gOverlay; static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *k) { return NO; }
#include <objc/message.h>
#include "press.inc"
static BOOL gEscapeClosesLibrary = YES; static int gClosed; static BOOL DMDismissAppLibraryIfShowing(void) { gClosed++; return YES; } static BOOL gStack, gMenu; BOOL MSBDDownloadsPanelShown(void) { return gStack; } static BOOL menuOpen(void) { return gMenu; }
#define dlsym(h, n) ((void *)(!strcmp(n, "MSBDMenuIsOpen") ? menuOpen : NULL))
#define RTLD_DEFAULT NULL
#include "esc.inc"
// the brightness keys
enum { KEY_EQUALS = 46, KEY_MINUS = 45, SHIFT_FLAG = 1 << 17, CONTROL_FLAG = 1 << 18, OPTION_FLAG = 1 << 19, COMMAND_FLAG = 1 << 20, GLOBE_FLAG = 1 << 23 }; static BOOL ScreenKeysOff(void) { return NO; } static int YoursState(void) { return 0; } static BOOL MSBDKCScreenKeyYours(int s, int c) { return NO; }
@interface Key : NSObject @property (nonatomic) BOOL down; - (BOOL)_isKeyDown; @end @implementation Key - (BOOL)_isKeyDown { return self.down; } @end
static const char *kScreenUp = "up", *kScreenDown = "down"; static int gSteps; static int notify_post(const char *n) { gSteps++; return 0; }
static BOOL gApp; static void bk(Key *key, unsigned long long flags, unsigned short code) {
#include "bright.inc"
    gApp = YES; }
static BOOL app(BOOL down, BOOL shift, int code) { Key *k = [Key new]; k.down = down; gApp = NO; bk(k, shift ? SHIFT_FLAG : 0, (unsigned short)code); return gApp; }
// the recording
static int gRec; static void MSCSSetRecording(BOOL on) { gRec = on; }
@interface Page : UIResponder { @public BOOL _recording; } @property (nonatomic) int reloads; @end @implementation Page - (void)reloadSpecifiers { self.reloads++; }
#include "rec.inc"
@end
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    UIWindow *layer = [UIWindow new], *other = [UIWindow new]; UIWindowScene *sc = [UIWindowScene new]; sc.windows = @[layer, other]; [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:sc];
    DMNativeWindow *finder = [DMNativeWindow new], *text = [DMNativeWindow new]; finder.superview = text.superview = layer; UITextField *body = [UITextField new], *wifi = [UITextField new]; body.superview = text; wifi.superview = other; gActive = finder;
    BOOL (^takes)(long, UIKeyModifierFlags) = ^BOOL(long c, UIKeyModifierFlags m) { return DMNativeHandlePress(press(c, m)); };
    ok("Finder active, nobody types: its keys", takes(kSpace, 0) && takes(kDelete, UIKeyModifierCommand) && takes(UIKeyboardHIDUsageKeyboardEscape, 0));
    layer.isKeyWindow = YES; layer.firstResponder = body; body.fr = YES; gActive = text; ok("typing in the text window itself: its keys", takes(kV, UIKeyModifierCommand)); gActive = finder; ok("... and Finder's, when a text window behind it still has its cursor (as before)", takes(kDelete, UIKeyModifierCommand));
    body.fr = NO; layer.isKeyWindow = NO; layer.firstResponder = nil; other.isKeyWindow = YES; other.firstResponder = wifi; wifi.fr = YES; gActive = text; gOverlay = other;
    ok("the Wi-Fi password is typed: Command-V does not paste it into the open file", !takes(kV, UIKeyModifierCommand)); gActive = finder; ok("... Command-Delete does not take Finder's selection to the Trash, Return begins no rename", !takes(kDelete, UIKeyModifierCommand) && !takes(UIKeyboardHIDUsageKeyboardReturnOrEnter, 0));
    gOverlay = nil; ok("the same with no menu of ours: the Downloads stack's search, a banner's reply", !takes(kDelete, UIKeyModifierCommand) && !takes(kSpace, 0)); other.hidden = YES; ok("its window has gone: Finder's again", takes(kSpace, 0)); other.hidden = NO; wifi.fr = NO;
    gOverlay = other; ok("a menu is open: Space and Return stay out of Finder, a Command shortcut is its own", !takes(kSpace, 0) && !takes(UIKeyboardHIDUsageKeyboardReturnOrEnter, 0) && takes(kV, UIKeyModifierCommand)); gOverlay = nil;
    ok("no word is being put together", !MSBDComposing(wifi) && !MSBDComposing(nil) && !MSBDComposingNow()); wifi.marked = @1; ok("... a word in a field that nobody types in does not count", MSBDComposing(wifi) && !MSBDComposingNow()); wifi.fr = YES; ok("... it does in the one with the typing", MSBDComposingNow());
    int (^esc)(UIKeyModifierFlags) = ^int(UIKeyModifierFlags m) { int b = gClosed; UIPress *p = press(41, m); NSSet *s = [NSSet setWithObject:p]; DMHandleEscapePresses(s); DMHandleEscapePresses(s); return gClosed - b; };
    ok("Esc with the App Library open while an input method is at work: its own", esc(0) == 0); wifi.marked = nil; wifi.fr = NO; ok("Esc closes the App Library, once for a press", esc(0) == 1);
    ok("Command-Esc, Globe-Esc and the like do not", !esc(UIKeyModifierCommand) && !esc(UIKeyModifierShift) && !esc(1 << 23)); gMenu = YES; ok("a menu is open over it: the menu's", !esc(0)); gMenu = NO; gStack = YES; ok("the Downloads stack is open over it: the stack's", !esc(0)); gStack = NO; ok("... and then the App Library's again", esc(0) == 1);
    ok("Shift-=: one step, neither way reaches the app", !app(YES, YES, KEY_EQUALS) && gSteps == 1 && !app(NO, YES, KEY_EQUALS)); ok("Shift let go first: the way up stays with us", !app(YES, YES, KEY_MINUS) && !app(NO, NO, KEY_MINUS));
    ok("a = and then a capital, typed fast: the app sees the = go down and up", app(YES, NO, KEY_EQUALS) && app(NO, YES, KEY_EQUALS)); app(YES, YES, KEY_EQUALS); ok("... also after one whose way up went elsewhere", app(YES, NO, KEY_EQUALS) && app(NO, NO, KEY_EQUALS));
    Page *p = [Page new]; [p becomeFirstResponder]; p->_recording = YES; gRec = 1; [p resignFirstResponder]; [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; ok("a shortcut is recorded and Search takes the typing: the recording ends, the shortcuts work again, the row says so", !gRec && !p->_recording && p.reloads == 1);
    [p becomeFirstResponder]; p->_recording = YES; gRec = 1; [p msStopRecording]; ok("... stopped by hand: as before", !gRec && !p.fr && p.reloads == 1);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() {   # go <folder> <tree>
  mkdir -p "$1"; local T=$2; { fn "$T/statusbar/MSBDNativeWindowFinder.m" 'static BOOL DMNativeTypingElsewhere(void)'; fn "$T/statusbar/MSBDNativeWindowFinder.m" '__attribute__((noinline)) static BOOL DMNativeHandlePress('; } > "$1/press.inc"
  { fn "$T/dock/Dock.x" 'static BOOL DMEscapeIsSomebodyElses('; fn "$T/dock/Dock.x" 'static void DMHandleEscapePresses('; } > "$1/esc.inc"
  awk '/^        \/\/ Shift \+ = \/ Shift \+ -:/{f=1} /^        \/\/ Shift \+ Option \/ Shift \+ Control/{exit} f{print}' "$T/brightnesskey/BrightnessKey.x" > "$1/bright.inc"
  { fn "$T/macsettings/CustomShortcuts.x" '- (BOOL)resignFirstResponder {'; fn "$T/macsettings/CustomShortcuts.x" '- (void)msStopRecording {'; } > "$1/rec.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-arc-performSelector-leaks -framework Foundation -I"$1" -I"$W/inc" -I"$T/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
sites() {   # every place of ours that takes such a key asks the input method first
  local T=$1 r=0; c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; r=1; fi; }
  c "Search in Settings' sidebar, the Save sheet, the Downloads stack's search, the Wi-Fi password: no key of ours while a word is put together" "fn $T/macsettings/SidebarSearch.x '- (NSArray<UIKeyCommand *> *)keyCommands {' | grep -q 'if (MSBDComposing(self)) return k;' && fn $T/appbridge/DownloadSaveSheet.m '- (NSArray<UIKeyCommand *> *)keyCommands {' | grep -qF 'if (MSBDComposing(_field)) return @[];' && fn $T/dock/Downloads.m '- (NSArray<UIKeyCommand *> *)keyCommands {' | grep -qF 'if (MSBDComposing(self)) return @[];' && fn $T/statusbar/MSBDSystemMenus.m '- (NSArray<UIKeyCommand *> *)keyCommands {' | grep -qF 'if (MSBDComposing(self)) return @[];'"
  c "a name in Finder and on the desktop: Return and Esc are the input method's first" "[ \$(cat $T/statusbar/MSBDNativeWindowFinder.m $T/statusbar/MSBDDesktopNotes.m | grep -c 'if (MSBDComposing(_renameField)) return NO;') = 2 ]"
  c "a reply in a banner: Esc takes the word back and leaves the reply" "sed -n '/^@implementation DMBannerReplyField\$/,/^@end\$/p' $T/statusbar/MSBDControlCenterToday.x > $W/brf && grep -qF '    if (MSBDComposing(self)) return @[];' $W/brf && grep -qF '    if (!MSBDComposing(self)) for (UIPress *p in presses)' $W/brf"
  c "Finder's search, its questions, the text window, Activity Monitor, a sticky note and its name, our menus" "grep -q 'if (esc && MSBDComposing(_search.searchTextField)) return NO;' $T/statusbar/MSBDNativeWindowFinder.m && [ \$(grep -c '|| MSBDComposing(sh.field)) return NO;' $T/statusbar/MSBDNativeWindowFinder.m) = 2 ] && grep -q '_text.isFirstResponder && !MSBDComposing(_text)' $T/statusbar/MSBDNativeWindowFinder.m && grep -q '!MSBDComposing(_search.searchTextField)) {' $T/statusbar/MSBDSystemUtilities.m && [ \$(fn $T/statusbar/MSBDDesktopNotes.m '- (BOOL)dm_noteKey:(UIKey *)key {' | grep -c '!MSBDComposing(') = 2 ] && grep -q 'if (gOverlay && !MSBDComposingNow())' $T/statusbar/MSBDMenuWindow.x && fn $T/dock/Downloads.m '__attribute__((visibility(\"default\"))) BOOL MSBDDownloadsPanelEscape(void) {' | grep -q 'if (MSBDComposing(p.searchField)) return NO;'"
  c "the text window's question is answered first: no key reaches the text behind it" "awk '/^- \\(BOOL\\)dm_handleKey:/{h=0; t=0} /if \\(\\[self hasSheet\\]\\) return DMNativeWindowKeys\\(self, key\\);/{h=1} /if \\(DMTextViewEditKey\\(_text, key, _editable\\)\\) return YES;/ && h {ok=1} END{exit !ok}' $T/statusbar/MSBDNativeWindowFinder.m"
  c "Esc in a web app or Reynard is the page's: the engine's view counts as web content" "fn $T/appbridge/AppBridge.x 'static BOOL MABEscEndsTypingNow(void) {' | grep -qF 's.webContent = [NSStringFromClass([r class]) hasPrefix:@\"WK\"] || [bundle hasPrefix:@\"local.webapp.\"] || [NSStringFromClass([r class]) isEqualToString:@\"ChildView\"];'"
  return $r; }
go "$W/real" "$R" || bad=1; sites "$R" || bad=1; n=0; [ -n "$TREE" ] && exit $bad
FILES="statusbar/MSBDControlCenterToday.x statusbar/MSBDNativeWindowFinder.m statusbar/MSBDDesktopNotes.m statusbar/MSBDSystemUtilities.m statusbar/MSBDSystemMenus.m statusbar/MSBDMenuWindow.x dock/Dock.x dock/Downloads.m macsettings/CustomShortcuts.x macsettings/SidebarSearch.x appbridge/AppBridge.x appbridge/DownloadSaveSheet.m brightnesskey/BrightnessKey.x common/Composing.h common/AboutWindowMove.h"
broke() { n=$((n+1)); local d="$W/b$n" f; for f in $FILES; do mkdir -p "$d/tree/${f%/*}"; cp "$R/$f" "$d/tree/$f"; done
  A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/tree/$2"; cmp -s "$R/$2" "$d/tree/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; { [ $r = 1 ] && grep -q '^FAIL' "$d/log"; } || { [ $r = 0 ] && ! Q=1 sites "$d/tree"; } && echo "PASS  caught: $1" || { echo "FAIL  not caught ($r): $1"; grep -m2 "error" "$d/log"; bad=1; }; }
if [ $bad = 0 ]; then
broke "a field elsewhere is not asked for" common/AboutWindowMove.h 'return !typingElsewhere && ' 'return '
broke "every key with a menu open goes to the window" common/AboutWindowMove.h '(isEscape || !withCommand)' 'isEscape'
broke "the text window's own typing counts as elsewhere" statusbar/MSBDNativeWindowFinder.m 'if ([v isKindOfClass:[DMNativeWindow class]]) return YES;' ';'
broke "a hidden window's field has the typing" common/Composing.h 'w.hidden || !w.isKeyWindow' '!w.isKeyWindow'
broke "a word anywhere counts" common/Composing.h ' && r.isFirstResponder' ''
broke "Esc with a modifier closes the App Library" dock/Dock.x ' | (1 << 23))) != 0' ')) != 0 && 0'
broke "Esc closes the App Library under an open menu" dock/Dock.x ' || (menu && menu())' ''
broke "Esc closes it while a word is put together" dock/Dock.x ' || MSBDComposingNow();' ';'
broke "the way up by Shift again" brightnesskey/BrightnessKey.x ': (taken & bit) != 0;' ': (flags & SHIFT_FLAG) != 0;'
broke "a way down that is the app's leaves the mark" brightnesskey/BrightnessKey.x 'taken = down && ours ? taken | bit : taken & ~bit;' 'if (down && ours) taken |= bit; else if (!down) taken &= ~bit;'
broke "the recording goes on without the keys" macsettings/CustomShortcuts.x 'if (gone && _recording) {' 'if (0) {'
broke "Esc throws a banner's reply away in the middle of a word" statusbar/MSBDControlCenterToday.x '    if (!MSBDComposing(self)) for (UIPress *p in presses)' '    for (UIPress *p in presses)'
broke "Return ends a rename in the middle of a word" statusbar/MSBDNativeWindowFinder.m 'if (MSBDComposing(_renameField)) return NO;' ';'
fi
exit $bad
