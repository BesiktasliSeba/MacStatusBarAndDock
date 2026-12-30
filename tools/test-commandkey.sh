#!/bin/bash
# test-commandkey.sh: which key a Command shortcut of ours means (770, common/CommandKey.h): the one that types the letter in the layout in use. By the place alone a
# French Command-Z closed our windows and Command-W undid. The rule, then the real keys of a text of ours (TextEdit, a sticky note) and of a plain window, run on
# stand-ins; then every other window asks the same. Command-Q in an app: test-menucmdq. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
F="$R/statusbar/MSBDNativeWindowFinder.m"
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#if HAVE_RULE
#include "CommandKey.h"
#else
#define MSBDCommandKey(p, c) (p)
#endif
typedef unsigned long UIKeyModifierFlags; enum { UIKeyModifierShift = 1 << 17, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19, UIKeyModifierCommand = 1 << 20 };
enum { UIKeyboardHIDUsageKeyboardA = 4, UIKeyboardHIDUsageKeyboardC = 6, UIKeyboardHIDUsageKeyboardM = 0x10, UIKeyboardHIDUsageKeyboardV = 0x19, UIKeyboardHIDUsageKeyboardW = 0x1A, UIKeyboardHIDUsageKeyboardX = 0x1B, UIKeyboardHIDUsageKeyboardZ = 0x1D, UIKeyboardHIDUsageKeyboardReturnOrEnter = 0x28, UIKeyboardHIDUsageKeyboardEscape = 0x29 };
@interface UIKey : NSObject @property UIKeyModifierFlags modifierFlags; @property long keyCode; @property (copy) NSString *charactersIgnoringModifiers; @end @implementation UIKey @end
@interface Undo : NSObject @property BOOL canUndo, canRedo; @end static NSString *gDid; @implementation Undo - (void)undo { gDid = @"undo"; } - (void)redo { gDid = @"redo"; } @end
@interface UITextRange : NSObject @property (getter=isEmpty) BOOL empty; @end @implementation UITextRange @end
@interface UITextView : NSObject @property (strong) Undo *undoManager; @property (strong) UITextRange *selectedTextRange; @end @implementation UITextView - (void)copy:(id)s { gDid = @"copy"; } - (void)cut:(id)s { gDid = @"cut"; } - (void)paste:(id)s { gDid = @"paste"; } - (void)selectAll:(id)s { gDid = @"all"; } @end
static void DMNoteOwnPasteboardCopy(void) {}
#define DM_FEATURE_MARK(x) (void)0
@interface Layer : NSObject @property (strong) Layer *rootViewController; @property (strong) id presentedViewController; @end @implementation Layer @end static Layer *gNativeLayer;
@interface UIView : NSObject @end @implementation UIView @end
@interface DMNativeSheet : UIView @property (strong) id field; @end @implementation DMNativeSheet - (void)dm_cancel {} - (void)dm_ok {} @end
static BOOL MSBDComposing(id f) { return NO; } static id DMSheetTypes(DMNativeSheet *s) { return nil; } static __attribute__((unused)) void DMNativeEscToApps(void) {}
@interface DMNativeWindow : UIView @property (strong) NSArray *subviews; @end @implementation DMNativeWindow - (void)close { gDid = @"close"; } - (void)minimize { gDid = @"minimize"; } @end
#include "keys.inc"
static int bad; static void E(BOOL ok, const char *w) { printf("%s  %s\n", ok ? "PASS" : "FAIL", w); if (!ok) bad = 1; }
static UIKey *K(long place, NSString *types, UIKeyModifierFlags m) { UIKey *k = [UIKey new]; k.keyCode = place; k.charactersIgnoringModifiers = types; k.modifierFlags = m; return k; }
static BOOL gCaret;   // (only the caret in the text, nothing selected)
static NSString *text(long place, NSString *types, UIKeyModifierFlags m) { UITextView *t = [UITextView new]; t.selectedTextRange = [UITextRange new]; t.selectedTextRange.empty = gCaret; t.undoManager = [Undo new]; t.undoManager.canUndo = t.undoManager.canRedo = YES; gDid = nil; BOOL y = DMTextViewEditKey(t, K(place, types, m), YES); return y ? gDid ?: @"kept" : @"no"; }
static NSString *window(long place, NSString *types, UIKeyModifierFlags m) { gDid = nil; BOOL y = DMNativeWindowKeys([DMNativeWindow new], K(place, types, m)); return y ? gDid ?: @"kept" : @"no"; }
#define CMD UIKeyModifierCommand
int main(void) { @autoreleasepool {
    struct { long place; const char *types; long want; } r[] = {
        {0x14,"a",4},{0x04,"q",0x14},{0x14,"q",0x14},{0x14,"Q",0x14},{0x1D,"w",0x1A},{0x1A,"z",0x1D},{0x33,"m",0x10},{0x10,",",0x36},{0x1C,"z",0x1D},{0x1D,"y",0x1C},
        {0x14,"\xD0\xB9",0x14},{0x14,"/",0x14},{0x14,";",0x14},{0x14,",",0x14},{0x1A,"'",0x1A},{0x14,NULL,0x14},{0x14,"",0x14},{0x14,"'",0},{0x08,"\xC4\x9F",0},{0x0C,"\xC4\xB1",0x0C},{0x34,"i",0x0C},{0x14,"\xE3\x85\x82",0x14},
        {0x2F,"^",0x2F},{0x2F,"\xC2\xB4",0x2F},{0x1E,"&",0x1E},{0x1F,"\xC3\xA9",0x1F},{0x52,"UIKeyInputUpArrow",0x52},{0x28,"\r",0x28},{0x29,"\x1b",0x29},{0,"q",0x14},
        {0x08,".",0x37},{0x1A,",",0x36},{0x37,"v",0x19},{0x36,"w",0x1A},{0x2D,"[",0x2D},{0x2F,"/",0x2F},{0x2F,"\xC3\xBC",0x2F},{0x37,".",0x37} };   // (828: Dvorak's full stop and comma; a German key beside P as before)
    int wrong = 0; for (size_t i = 0; i < sizeof r / sizeof *r; i++) { long got = MSBDCommandKey(r[i].place, r[i].types); if (got != r[i].want) { wrong++; printf("      place 0x%02lx typing \"%s\": 0x%02lx, wanted 0x%02lx\n", r[i].place, r[i].types ?: "(none)", got, r[i].want); } }
    E(!wrong, "the rule: French, German, Turkish, Dvorak by their letters; Russian, Hebrew, Greek, Bulgarian, Korean by the place; dead keys, digits, arrows, Return as they are");
    gNativeLayer = [Layer new]; gNativeLayer.rootViewController = [Layer new];
    E([text(0x1A, @"z", CMD) isEqual:@"undo"] && [text(0x1D, @"w", CMD) isEqual:@"no"], "a text of ours, French: Command-Z undoes, Command-W does not");
    E([text(0x1A, @"Z", CMD | UIKeyModifierShift) isEqual:@"redo"], "  ... Shift-Command-Z redoes");
    E([text(0x14, @"a", CMD) isEqual:@"all"] && [text(0x04, @"q", CMD) isEqual:@"no"], "  ... Command-A selects all, on its own key");
    E([text(0x1D, @"z", CMD) isEqual:@"undo"] && [text(0x06, @"c", CMD) isEqual:@"copy"] && [text(0x19, @"v", CMD) isEqual:@"paste"] && [text(0x1B, @"x", CMD) isEqual:@"cut"] && [text(0x04, @"a", CMD) isEqual:@"all"], "  ... a US keyboard as before");
    E([text(0x06, @"с", CMD) isEqual:@"copy"] && [text(0x19, nil, CMD) isEqual:@"paste"], "  ... a Russian one, and a key whose letter is not read: by the place, as before");
    gCaret = YES; E([text(0x06, @"c", CMD) isEqual:@"kept"] && [text(0x1B, @"x", CMD) isEqual:@"kept"], "  ... only the caret in it: Command-C and Command-X leave the clipboard, and are still the text's");
    E([text(0x04, @"a", CMD) isEqual:@"all"] && [text(0x19, @"v", CMD) isEqual:@"paste"] && [text(0x1D, @"z", CMD) isEqual:@"undo"], "  ... only the caret in it: Command-A, V and Z as with a selection"); gCaret = NO;
    E([text(0x1D, @"w", 0) isEqual:@"no"] && [text(0x04, @"q", 0) isEqual:@"no"], "  ... no Command: typing");
    E([window(0x1D, @"w", CMD) isEqual:@"close"] && [window(0x1A, @"z", CMD) isEqual:@"no"], "a window of ours, French: Command-W closes it, Command-Z does not");
    E([window(0x33, @"m", CMD) isEqual:@"minimize"] && [window(0x10, @",", CMD) isEqual:@"no"], "  ... Command-M minimizes, Command-comma does not");
    E([window(0x1A, @"w", CMD) isEqual:@"close"] && [window(0x10, @"m", CMD) isEqual:@"minimize"] && [window(0x1A, @"ц", CMD) isEqual:@"close"], "  ... US and Russian keyboards as before");
    return bad; } }
EOM
row() {   # row DIR FINDER
  mkdir -p "$W/$1"; { fn "$2" '__attribute__((noinline)) static BOOL DMTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) {'; fn "$2" 'static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key) {'; } > "$W/$1/keys.inc"
  local rule=0; [ -f "$R/common/CommandKey.h" ] && rule=1
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-objc-method-access -DHAVE_RULE=$rule -I"$R/common" -I"$W/$1" -framework Foundation -o "$W/$1/t" "$W/t.m" 2> "$W/$1/cc" || { head -12 "$W/$1/cc"; echo "FAIL  not built"; return 1; }
  "$W/$1/t"
}
row real "$F" || bad=1
# (1.9.5.3.1) A name being edited, in a Finder window and on the desktop: its field starts with the name before the ending selected, Command-A takes the ending too, as
# on a Mac. Up to 1.9.5.3 Command-A did nothing there, and "Delta.txt" typed after it made "Delta.txt.txt". Each part's own lines, on a stand-in of a text field.
cat > "$W/rn.m" <<'EOM'
#import <Foundation/Foundation.h>
#if HAVE_RULE
#include "CommandKey.h"
#endif
typedef unsigned long UIKeyModifierFlags; enum { UIKeyModifierShift = 1 << 17, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19, UIKeyModifierCommand = 1 << 20 };
enum { UIKeyboardHIDUsageKeyboardA = 4, UIKeyboardHIDUsageKeyboardC = 6, UIKeyboardHIDUsageKeyboardV = 0x19, UIKeyboardHIDUsageKeyboardX = 0x1B, UIKeyboardHIDUsageKeyboardZ = 0x1D, UIKeyboardHIDUsageKeyboardReturnOrEnter = 0x28, UIKeyboardHIDUsageKeyboardEscape = 0x29 };
@interface UIKey : NSObject @property UIKeyModifierFlags modifierFlags; @property long keyCode; @property (copy) NSString *charactersIgnoringModifiers; @end @implementation UIKey @end
@interface Undo : NSObject @property BOOL canUndo, canRedo; @end @implementation Undo - (void)undo {} - (void)redo {} @end
static NSString *gBoard;
@interface UITextRange : NSObject @property (getter=isEmpty) BOOL empty; @end @implementation UITextRange @end
@interface UITextView : NSObject @property (strong) Undo *undoManager; @property (readonly) UITextRange *selectedTextRange; - (void)copy:(id)s; - (void)cut:(id)s; - (void)paste:(id)s; - (void)selectAll:(id)s; @end @implementation UITextView - (UITextRange *)selectedTextRange { return nil; } - (void)copy:(id)s {} - (void)cut:(id)s {} - (void)paste:(id)s {} - (void)selectAll:(id)s {} @end
@interface UITextField : NSObject @property (strong) Undo *undoManager; @property (copy) NSString *text; @property NSRange sel; @property (readonly) UITextRange *selectedTextRange; @end
@implementation UITextField - (UITextRange *)selectedTextRange { UITextRange *r = [UITextRange new]; r.empty = !_sel.length; return r; } - (void)type:(NSString *)s { _text = [_text stringByReplacingCharactersInRange:_sel withString:s]; _sel = NSMakeRange(_sel.location + s.length, 0); }
// (1.9.5.3.1, seen on an iPad with 15.6.1: with only the caret copy: and cut: EMPTY the clipboard)
- (void)copy:(id)s { gBoard = _sel.length ? [_text substringWithRange:_sel] : nil; } - (void)cut:(id)s { [self copy:nil]; if (_sel.length) [self type:@""]; } - (void)paste:(id)s { if (gBoard) [self type:gBoard]; } - (void)selectAll:(id)s { _sel = NSMakeRange(0, _text.length); } @end
static void DMNoteOwnPasteboardCopy(void) {} static BOOL gComposing; static BOOL MSBDComposing(id f) { return gComposing; }
#include "edit.inc"
@interface Win : NSObject { @public UITextField *_renameField; int _ended; } @end @implementation Win - (void)dm_endRename:(BOOL)keep { _ended = keep ? 1 : 2; }
- (BOOL)press:(UIKey *)key { UIKeyModifierFlags m = key.modifierFlags; BOOL none = m == 0; __attribute__((unused)) BOOL esc = none && key.keyCode == UIKeyboardHIDUsageKeyboardEscape; __attribute__((unused)) long c = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
#include "rename.inc"
    return NO; } @end
static int bad; static void E(BOOL ok, const char *w) { printf("%s  %s\n", ok ? "PASS" : "FAIL", w); if (!ok) bad = 1; }
static UIKey *K(long place, NSString *types, UIKeyModifierFlags m) { UIKey *k = [UIKey new]; k.keyCode = place; k.charactersIgnoringModifiers = types; k.modifierFlags = m; return k; }
static Win *Editing(NSString *name) { Win *w = [Win new]; w->_renameField = [UITextField new]; w->_renameField.undoManager = [Undo new]; w->_renameField.text = name; w->_renameField.sel = NSMakeRange(0, name.stringByDeletingPathExtension.length); gBoard = nil; gComposing = NO; return w; }
#define CMD UIKeyModifierCommand
int main(void) { @autoreleasepool {
    Win *w = Editing(@"Alpha.txt"); [w->_renameField type:@"Delta"];
    E([w->_renameField.text isEqual:@"Delta.txt"], "a new name typed right away: the ending stays, as on a Mac");
    w = Editing(@"Alpha.txt"); BOOL took = [w press:K(0x04, @"a", CMD)]; [w->_renameField type:@"Delta.txt"]; BOOL end = [w press:K(0x28, @"\r", 0)];
    printf("      Command-A, \"Delta.txt\", Return: \"%s\"\n", w->_renameField.text.UTF8String);
    E(took && end && w->_ended == 1 && [w->_renameField.text isEqual:@"Delta.txt"], "Command-A, then a whole new name: that name, its ending once");
    w = Editing(@"Alpha.txt"); [w press:K(0x14, @"a", CMD)]; E(w->_renameField.sel.length == 9 && [w press:K(0x04, @"q", CMD)] == NO, "  ... French: by the letter");
    w = Editing(@"Alpha.txt"); E([w press:K(0x06, @"c", CMD)] && [gBoard isEqual:@"Alpha"] && [w press:K(0x1B, @"x", CMD)] && [w->_renameField.text isEqual:@".txt"] && [w press:K(0x19, @"v", CMD)] && [w->_renameField.text isEqual:@"Alpha.txt"], "Command-C, X and V are the name's");
    w = Editing(@"Alpha.txt"); w->_renameField.sel = NSMakeRange(5, 0); gBoard = @"before"; E([w press:K(0x06, @"c", CMD)] && [gBoard isEqual:@"before"], "only the caret in the name: Command-C leaves the clipboard, and is still the name's");
    gBoard = @"before"; E([w press:K(0x1B, @"x", CMD)] && [gBoard isEqual:@"before"] && [w->_renameField.text isEqual:@"Alpha.txt"], "  ... Command-X too, and no letter goes");
    w = Editing(@"Alpha.txt"); E([w press:K(0x1D, @"z", CMD)] && !w->_ended, "Command-Z with nothing typed stays the field's: no file behind it is undone");
    w = Editing(@"Alpha.txt"); E([w press:K(0x29, @"\x1b", 0)] && w->_ended == 2, "Esc keeps the old name, as before");
    w = Editing(@"Alpha.txt"); E(![w press:K(0x04, @"a", 0)] && ![w press:K(0x50, nil, 0)] && ![w press:K(0x1A, @"w", CMD)] && !w->_ended, "letters, arrows and other shortcuts go on as before");
    gComposing = YES; E(![w press:K(0x04, @"a", CMD)] && ![w press:K(0x28, @"\r", 0)] && !w->_ended, "a word an input method is still at: its keys first");
    return bad; } }
EOM
rename_row() {   # rename_row DIR FILE: the lines of FILE's rename, with the edit keys of $F
  mkdir -p "$W/$1"; fn "$F" '__attribute__((noinline)) static BOOL DMTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) {' > "$W/$1/edit.inc"
  awk '/^    if \(_renameField\) \{/ {f=1} f {print} f && /^    }/ {exit}' "$2" > "$W/$1/rename.inc"; [ -s "$W/$1/rename.inc" ] || { echo "FAIL  not built: no rename in $2"; return 1; }
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-objc-method-access -DHAVE_RULE=1 -I"$R/common" -I"$W/$1" -framework Foundation -o "$W/$1/rn" "$W/rn.m" 2> "$W/$1/cc" || { head -12 "$W/$1/cc"; echo "FAIL  not built"; return 1; }
  "$W/$1/rn"
}
echo "-- a name edited in a Finder window"; rename_row rnf "$F" || bad=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
S="$R/statusbar"; ASK='MSBDCommandKeyOf(key, (long)key.keyCode, '
check "every window's keys ask it: plain windows, Quick Look, Finder (and its search), texts, TextEdit" "[ \$(grep -cF '$ASK' '$F') = 6 ] && [ \$(grep -c 'long)key.keyCode' '$F') = 6 ]"
check "  ... Finder's edit keys, the desktop, About, Activity Monitor" "grep -qF '$ASK' '$S/FinderEdit.h' && grep -qF '$ASK' '$S/MSBDDesktopNotes.m' && grep -qF '$ASK' '$S/MSBDSystemMenus.m' && grep -qF '$ASK' '$S/MSBDSystemUtilities.m'"
check "  ... a text of ours on an external display" "grep -qF 'long at = MSBDCommandKey(code, plain.UTF8String);' '$S/MSBDNativeWindowDisplay.h'"
if [ -z "${TREE:-}" ]; then
  mut() { sed "$2" "$F" > "$W/m.m"; if cmp -s "$F" "$W/m.m"; then echo "FAIL  made to fail ($1): changed nothing"; bad=1; elif row mut "$W/m.m" > "$W/mut.out" 2>&1; then echo "FAIL  made to fail ($1): not noticed"; bad=1; elif grep -q "not built" "$W/mut.out"; then echo "FAIL  made to fail ($1): not built"; bad=1; else echo "PASS  made to fail ($1): noticed"; fi; }
  mut "the place alone, as up to 1.9.5.2" 's/MSBDCommandKeyOf(key, (long)key.keyCode, (m \& UIKeyModifierCommand) != 0)/(long)key.keyCode/'
  G='if (text.selectedTextRange.empty) return YES; '
  for k in C X; do   # (the clipboard with only the caret, each key alone: a text's row and a name's row both see it)
    mut "Command-$k with only the caret empties the clipboard, a text" "/case UIKeyboardHIDUsageKeyboard$k: if (cmd/s/$G//"
    sed "/case UIKeyboardHIDUsageKeyboard$k: if (cmd/s/$G//" "$F" > "$W/k.m"; F0=$F; F="$W/k.m"
    if cmp -s "$F0" "$W/k.m"; then echo "FAIL  made to fail (Command-$k with only the caret, a name): changed nothing"; bad=1; elif rename_row rnk "$W/k.m" > "$W/mut.out" 2>&1; then echo "FAIL  made to fail (Command-$k with only the caret, a name): not noticed"; bad=1; elif grep -q "not built" "$W/mut.out"; then echo "FAIL  made to fail (Command-$k with only the caret, a name): not built"; bad=1; else echo "PASS  made to fail (Command-$k with only the caret empties the clipboard, a name): noticed"; fi
    F=$F0
  done
  for x in "$F"; do
    sed 's/return DMTextViewEditKey((UITextView \*)(id)_renameField, key, YES);/return NO;/' "$x" > "$W/m.m"
    if cmp -s "$x" "$W/m.m"; then echo "FAIL  made to fail (Command-A in a name, ${x##*/}): changed nothing"; bad=1; elif rename_row rnm "$W/m.m" > "$W/mut.out" 2>&1; then echo "FAIL  made to fail (Command-A in a name, ${x##*/}): not noticed"; bad=1; elif grep -q "not built" "$W/mut.out"; then echo "FAIL  made to fail (Command-A in a name): not built"; bad=1; else echo "PASS  made to fail (Command-A in a name as up to 1.9.5.3, ${x##*/}): noticed"; fi
  done
fi
[ $bad = 0 ] && echo "PASS  test-commandkey" || echo "FAIL  test-commandkey"
exit $bad
