#!/bin/bash
# FEATURE: menu-keys-in-app
# test-menucmdq.sh -- Command-Q while a menu of the bar is open closes the menu and quits the app (649). TREE=<dir>: another tree, e.g. the code before
# the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/appbridge/AppBridge.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v s="$2" 'index($0, s) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() { mkdir -p "$2"; { fn "$1" 'static BOOL MABCmdQTakesKey('; fn "$1" 'static void hMABHandleKeyUIEvent('; } > "$2/mq-real.inc"; [ "$(grep -c '^static' "$2/mq-real.inc")" = 2 ] || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -framework Foundation -framework QuartzCore -I"$2" -o "$2/t" test-menucmdq.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-menucmdq: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi; }
  mtf "asked after the menu's keys, as up to 1.9.5.2" 's/(        if \(MABCmdQTakesKey\(code, isDown, m, ev\)\) return;[^\n]*\n)(.*?        if \(act != MSBDMenuKeyPass\) return;\n)/$2$1/s'
  mtf "the key's place alone, as up to 1.9.5.2 (770)" 's/const char \*types = [^\n]*;/const char *types = NULL; (void)plain;/'
  mtf "a held Command-Q quits the next app too (770)" 's/    if \(again\) return YES;[^\n]*\n//'
  mtf "each repeat quits again" 's/    if \(again && code == gMABCmdQDownCode\) [^\n]*\n//; s/    if \(again\) return YES;[^\n]*\n//'
  mtf "the menu stays open" 's/    if \(MABMenuHasKeys\(\)\) notify_post\(MSBD_MENU_ESC\);\n//'
fi
[ $fails = 0 ] && echo "test-menucmdq: all pass" || { echo "test-menucmdq: FAILED"; exit 1; }
