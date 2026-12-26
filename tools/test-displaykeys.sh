#!/bin/bash
# FEATURE: external-display
# test-displaykeys.sh -- window keys, custom shortcuts and Command-Q for a window of ours in use on another display (653). TREE=<dir>: another tree, e.g. the
# code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDInputRouter.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; for f in 'static DMNativeWindow *DMOurWindowInUse(void) {' 'static BOOL DMWinKeysWanted(void) {' 'static BOOL DMWinKeyRun(size_t i) {' '__attribute__((visibility("default"), used)) int MSBDKeyPilotLayoutV1(' 'static BOOL DMQuitAppIsExcluded(' 'static BOOL DMQuitIPadKeepsCmdQ(void) {' 'static BOOL DMRunCommandQNow(void) {' 'static BOOL DMSpringBoardTakesCmdQPresses('; do
    awk -v h="$f" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}$/) {exit}' "$1"; done > "$2/dk-real.inc"
  [ "$(grep -c '^[s_].*{' "$2/dk-real.inc")" -ge 6 ] || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -DMSBD_EXT15=1 -framework Foundation -framework QuartzCore -framework CoreGraphics -I"$2" -o "$2/t" test-displaykeys.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if awk '/notify_register_dispatch\(kMSBDQuitFromAppNote/{f=1} f{print} f && /^    }\);/{exit}' "$S" | grep -qF 'if (DMQuitIPadKeepsCmdQ()) return;'; then echo "PASS  Command-Q told by an app goes by the same rule"; else echo "FAIL  Command-Q told by an app does not go by the same rule"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-displaykeys: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi; }
  mtf "only the iPad's window counts for the keys, as up to 1.9.5.2" 's/    if \(DM_DISPDESK && MSBDDisplayWinActiveNow\(\)\) return MSBDDisplayWinActiveNow\(\);\n//'
  mtf "the shortcut asks the iPad only" 's/f\.nativeFront = DMOurWindowInUse\(\) != nil;/f.nativeFront = DMNativeActiveApp() != nil;/'
  mtf "the app in front on the iPad keeps Command-Q whatever is in use, as up to 1.9.5.2" 's/    if \(\(DM_EXT15 && MSBExt15KeyApp\(\)\.length\) \|\| \(DM_DISPDESK[^\n]*\n//'
fi
[ $fails = 0 ] && echo "test-displaykeys: all pass" || { echo "test-displaykeys: FAILED"; exit 1; }
