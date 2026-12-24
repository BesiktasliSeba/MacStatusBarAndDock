#!/bin/bash
# Mac test of the Displays row's rule (common/DisplayPresent.h: there while an external display is, gone 3 s after the last one) and of its sites:
# SpringBoard says it with either switch of the displays, Settings follows it on 15 to 17 and 18, the page closes. With copies made to fail.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
clang -O1 -Wall -Werror -I../common -o "$W/t" test-displaypresent.c
"$W/t" || fails=1
mutant() {   # <name> <text> <instead>: the header with one thing broken must fail the test
  mkdir -p "$W/$1"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1, "site not found"; open(sys.argv[2],"w").write(s.replace(sys.argv[3], sys.argv[4]))' \
    ../common/DisplayPresent.h "$W/$1/DisplayPresent.h" "$2" "$3" || return 1
  clang -O1 -I"$W/$1" -o "$W/$1/t" -x c <(sed "s|\"DisplayPresent.h\"|\"$W/$1/DisplayPresent.h\"|" test-displaypresent.c) || return 1
  ! "$W/$1/t" > /dev/null
}
check "made to fail: gone at once, no 3 seconds" "mutant nohold '#define MSBD_DISPLAY_HOLD 3.0' '#define MSBD_DISPLAY_HOLD 0.0'"
check "made to fail: each disconnect note starts the time again" "mutant restart 'if (!p->away) { p->away = true; p->since = now; }' '{ p->away = true; p->since = now; }'"
check "made to fail: a display that is back keeps the old time" "mutant keep '{ p->there = true; p->away = false; return 0; }' '{ p->there = true; return 0; }'"
check "made to fail: the row for any word" "mutant word 'return word == 1; }' 'return word != 0; }'"
check "made to fail: a page opened with no display closed too" "mutant page 'return seenThere && ' 'return '"
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2" > "$W/fn"; }
D=../statusbar/DisplayPresentSay.h; C=../statusbar/MSBDCoreInit.x; R=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x; P=../statusbar/macstatusbarprefs/MSBDisplaysController.m
check "SpringBoard: the screens that are not the iPad's, asked when one connects or disconnects and once when the time is over (no timer that repeats)" \
  "fn 'static void DMDisplayPresentLook(NSString *why) {' $D && grep -q 'if (s != \[UIScreen mainScreen\]) external++;' \$W/fn && grep -q 'dispatch_after' \$W/fn && ! grep -q 'NSTimer\|DISPATCH_SOURCE' \$W/fn"
check "  ... not under the Display Settings switch, and let go with the stock status bar" \
  "fn 'static void DMDisplayPresentInit(BOOL stock) {' $D && ! grep -q 'gDMDispLayerOn' \$W/fn && grep -q 'DMDisplayPresentInit(NO)' $C && grep -q 'if (gStockBar) {.*DMDisplayPresentInit(YES)' $C"
check "Settings: 15 to 17's list and 18's sidebar and General ask the same rule, the open list follows the note" \
  "fn 'static void InsertDisplaysRow(PSListController *list) {' $R && grep -q 'if (!MSBDDisplayThere())' \$W/fn && fn 'static NSArray *Sidebar18Rows(void) {' $R && grep -q 'MSBDDisplayThere()' \$W/fn \
   && fn 'static void InsertDisplaysRow18(PSListController *page) {' $R && grep -q 'MSBDDisplayThere()' \$W/fn && grep -q 'notify_register_dispatch(MSBD_DISPLAY_CHANGED' $R"
check "the page closes by the rule" "grep -q 'MSBDDisplayPageCloses(_seenThere, MSBDDisplayWord())' $P && grep -q 'MSBD_DISPLAY_CHANGED' $P"
[ $fails = 0 ] && echo "test-displaypresent: OK" || { echo "test-displaypresent: FAILED"; exit 1; }
