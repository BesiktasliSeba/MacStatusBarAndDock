#!/bin/bash
# FEATURE: calculator
# test-calcviewmenu.sh -- the version after 1.8.9.9 (198-F4): our Calculator's modes are in the bar's View menu, as macOS Calculator's (View > Basic,
# Scientific, Programmer with Command-1, 2, 3; RPN Mode with Command-R), not in Actions. The bar's rules (common/AppMenuRules.h, MacAppBridge
# sorts the app's commands with them) built and run: our Calculator's five shortcuts go in View by the curated map (rule 2), any other app's
# commands with those titles keep the rules by title, Safari's map unchanged; a made-to-fail copy without the Calculator's entry must put them in
# Actions again. As built (calculatorapp/app/C9App.m): the named shortcuts stay as in 1.8.9.9 (no main menu: iPadOS 16 builds none for this
# scene-less app, and 17 asks a main-menu builder more than once), -validateCommand: ticks the current mode and RPN Mode; ONE hold.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-calcview.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
A=../calculatorapp/app/C9App.m; R=../common/AppMenuRules.h
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
cat > "$W/r.m" <<'EOF'
#import <Foundation/Foundation.h>
#include "AppMenuRules.h"
static int bad = 0, n = 0;
static void Expect(const char *what, BOOL ok) { n++; if (!ok) { bad++; printf("FAIL  %s\n", what); } }
int main(void) {
    NSString *calc = @"com.besiktasliseba.calculator";
    for (NSString *t in @[@"Basic", @"Scientific", @"Programmer", @"RPN Mode", @"Show Paper Tape"]) {
        Expect([[@"our Calculator's shortcut goes in View: " stringByAppendingString:t] UTF8String], [MSBDAppMenuFor(calc, nil, @"kbdCmd:", t) isEqualToString:@"View"]);
        Expect([[@"  ... also when the app puts it in no menu of Apple's: " stringByAppendingString:t] UTF8String], [MSBDAppMenuCurated(calc, @"kbdCmd:", t) isEqualToString:@"View"]);
    }
    Expect("our Calculator: Copy / Paste stay ours (Edit)", [MSBDAppMenuFor(calc, nil, @"kbdCmd:", @"Copy") isEqualToString:@"Edit"] && [MSBDAppMenuFor(calc, nil, @"kbdCmd:", @"Paste") isEqualToString:@"Edit"]);
    Expect("our Calculator: another action with a mode's title is not taken by the map", MSBDAppMenuCurated(calc, @"somethingElse:", @"Basic") == nil);
    Expect("another app's \"Basic\" / \"RPN Mode\" keep the rules by title (Actions)", [MSBDAppMenuFor(@"com.example.app", nil, @"kbdCmd:", @"Basic") isEqualToString:@"Actions"]
           && [MSBDAppMenuFor(@"com.example.app", nil, @"kbdCmd:", @"RPN Mode") isEqualToString:@"Actions"]);
    Expect("Safari's map unchanged (Show All Tabs: View, New Tab: File, Back: History)", [MSBDAppMenuCurated(@"com.apple.mobilesafari", @"x:", @"Show All Tabs") isEqualToString:@"View"]
           && [MSBDAppMenuCurated(@"com.apple.mobilesafari", @"x:", @"New Tab") isEqualToString:@"File"] && [MSBDAppMenuCurated(@"com.apple.mobilesafari", @"goBack:", @"Back") isEqualToString:@"History"]);
    Expect("an app's own View menu (Apple's identifier) still wins first (rule 1)", [MSBDAppMenuFor(@"com.example.app", @"com.apple.menu.view", @"x:", @"Basic") isEqualToString:@"View"]);
    Expect("the hints read Command-1 and Command-R", [MSBDAppMenuHint(@"1", 1 << 20) isEqualToString:@"⌘1"] && [MSBDAppMenuHint(@"r", 1 << 20) isEqualToString:@"⌘R"]);
    Expect("the hold MSBD_CALC_VIEW_MENU is 1", MSBD_CALC_VIEW_MENU == 1);
    printf("calcview rules: %d checks, %d failed\n", n, bad);
    return bad ? 1 : 0;
}
EOF
check "the bar's rules (built and run): our Calculator's modes, RPN Mode and Show Paper Tape in View; others unchanged" \
  "xcrun clang -fobjc-arc -Wall -Wno-unused-function -I../common -framework Foundation -o $W/r $W/r.m 2> $W/cc && $W/r > $W/out; rc=\$?; cat $W/out | tail -1; [ \$rc = 0 ]"
grep '^FAIL' "$W/out" 2>/dev/null
mkdir -p "$W/mtf"; sed 's/if (MSBD_CALC_VIEW_MENU \&\& \[bundle isEqualToString:kMSBDCalculatorBundle\]) {/if (0) {/' $R > "$W/mtf/AppMenuRules.h"
check "made-to-fail: without the Calculator's entry the modes fall into Actions again (the 1.8.9.9 look)" \
  "grep -q 'if (0) {' $W/mtf/AppMenuRules.h && xcrun clang -fobjc-arc -w -I$W/mtf -I../common -framework Foundation -o $W/rm $W/r.m && ! $W/rm > $W/outm && grep -q '^FAIL  our Calculator.s shortcut goes in View: Basic' $W/outm"
fn $A '- (NSArray *)keyCommands {' > "$W/keys"
fn $A '- (void)validateCommand:(UICommand *)c API_AVAILABLE(ios(13.0)) {' > "$W/val"
check "the shortcuts as in 1.8.9.9: Command-1, 2, 3, R and T named (what the bar lists), kbdCmd: runs them, canPerformAction lets them act" \
  "grep -qF 'add(@\"1\", UIKeyModifierCommand, @selector(kbdView:), L9(@\"Basic\")); add(@\"2\", UIKeyModifierCommand, @selector(kbdView:), L9(@\"Scientific\"));' $W/keys \
   && grep -qF 'add(@\"3\", UIKeyModifierCommand, @selector(kbdView:), L9(@\"Programmer\")); add(@\"t\", UIKeyModifierCommand, @selector(kbdView:), L9(@\"Show Paper Tape\"));' $W/keys \
   && grep -qF 'add(@\"r\", UIKeyModifierCommand, @selector(kbdView:), L9(@\"RPN Mode\"));' $W/keys \
   && fn $A '- (BOOL)canPerformAction:(SEL)a withSender:(id)s {' | grep -qF 'a == @selector(kbdCmd:) || a == @selector(kbdView:)) return YES;'"
check "no main menu of the app's own (iPadOS 16 builds none for this scene-less app; 17 asked the builder twice and the app aborted)" \
  "! grep -q 'buildMenuWithBuilder\|UIMenuBuilder\|insertChildMenu' $A"
check "ticks: the current mode, RPN Mode while on; only the state (a shortcut is never greyed: its key would stop working); behind the hold" \
  "grep -qF 'if (!MSBD_CALC_VIEW_MENU || c.action != @selector(kbdView:) || ![c isKindOfClass:[UIKeyCommand class]]) return;' $W/val \
   && grep -qF 'if (want >= 0) c.state = mode == want ? UIMenuElementStateOn : UIMenuElementStateOff;' $W/val \
   && grep -qF 'else if ([key isEqualToString:@\"r\"]) c.state = calc_rpn(_c) ? UIMenuElementStateOn : UIMenuElementStateOff;' $W/val \
   && ! grep -q 'attributes' $W/val && grep -qF '#include \"../../common/AppMenuRules.h\"' $A"
check "the bridge reads the tick (state on -> the row's checkmark) and asks the target's validateCommand: first (appbridge/AppMenus.h)" \
  "grep -qF 'if (c.state == UIMenuElementStateOn) row[@\"k\"] = @YES;' ../appbridge/AppMenus.h && grep -qF '[target validateCommand:c];' ../appbridge/AppMenus.h"
check "the hold: ONE switch, MSBD_CALC_VIEW_MENU 1 in common/AppMenuRules.h only" \
  "grep -q '^#define MSBD_CALC_VIEW_MENU 1\$' $R && [ \$(grep -rl 'define MSBD_CALC_VIEW_MENU' ../common ../calculatorapp ../appbridge ../statusbar | wc -l) = 1 ]"
EM=$(printf '\342\200\224')
check "no em dash in the rule or the tick code" "! grep -n \"\$EM\" $W/val | grep -q . && ! sed -n '/^\\/\\/ Our Calculator/,/^static inline NSString \\*MSBDAppMenuCurated/p' $R | grep -q \"\$EM\""
[ $fails = 0 ] && echo "test-calcviewmenu: ALL PASS" || echo "test-calcviewmenu: SOME FAILED"
exit $fails
