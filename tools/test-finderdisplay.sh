#!/bin/bash
# FEATURE: external-display
# test-finderdisplay.sh -- Finder windows on the iPad and on another display are told apart (646, 649). TREE=<dir>: another tree, e.g. the code before the
# fix with OLD=1: it must fail.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/statusbar; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 Finder's file, $2 the menus' file, $3 dir
  mkdir -p "$3"; { fn "$1" 'static void DMFinderRefreshFolders(NSSet<NSString *> *dirs) {'; fn "$1" 'static DMFinderWindow *DMFinderFrontAsked(void) {'; fn "$1" 'static void DMFinderStackReveal(NSString *path, BOOL rename) {'; } > "$3/fd-finder.inc"
  { [ -z "${OLD:-}" ] && fn "$2" 'static DMFinderWindow *DMFinderFrontForBar(UIView *bar) {' || echo 'static DMFinderWindow *DMFinderFrontForBar(UIView *bar) { return DMFinderFront(); }'; } > "$3/fd-menu.inc"
  grep -q StackReveal "$3/fd-finder.inc" && [ -s "$3/fd-menu.inc" ] || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -DMSBD_EXT15=1 -framework Foundation -I"$3" -o "$3/t" test-finderdisplay.m; }
F=$D/MSBDNativeWindowFinder.m; M=$D/MSBDAppMenusHost.x
build "$F" "$M" "$W/real" && "$W/real/t" || fails=1
if fn "$M" 'static void DMOpenFinderMenu(UIButton *btn) {' | grep 'Empty Trash' | grep -qF 'if (DMFinderFrontForBar(btn)) '; then echo "PASS  the bar's Finder menu asks for its own display's window"; else echo "FAIL  the bar's Finder menu asks for the iPad's window"; fails=1; fi
if [ -z "${OLD:-}" ]; then
  site() { if [ "$2" = 0 ]; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
  fn "$D/FinderEdit.h" '- (void)dm_renameSoon:(NSString *)path {' | grep -qF '|| !DMFinderInUse(s) ||' && fn "$D/FinderEdit.h" 'static BOOL DMFinderInUse(DMFinderWindow *w) {' | grep -qF 'if (DM_DISPDESK && MSBDDisplayWinIsActive(w)) return YES;'; site "click, pause, click edits the name in a window that is active on another display too (706)" $?
  grep -qF -- '- (void)dm_expand { DMFinderWindow *f = DMFinderFrontBeside(_w); [_w close];' "$D/FinderArchive.h" && fn "$D/FinderArchive.h" 'static DMFinderWindow *DMFinderFrontBeside(DMNativeWindow *w) {' | grep -qF 'if (DM_DISPDESK && MSBDDisplayWinIs(w)) return MSBDFinderFrontOnDisplay();'; site "Expand in an archive's window belongs to the Finder window on its own display (706)" $?
  fn "$M" 'MSBD_MENU_BAR_SHARED void DMOpenGoMenu(UIButton *btn) {' | grep -qF 'else if (DMFinderFrontForBar(btn)) row.hint = '; site "Go shows Finder's keys when a Finder window is in front on the bar's own display (706)" $?
fi
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k" f=$F m=$M; mkdir -p "$d"; if [ "$2" = F ]; then perl -0pe "$3" "$F" > "$d/c"; cmp -s "$d/c" "$F" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; f=$d/c; else perl -0pe "$3" "$M" > "$d/c"; cmp -s "$d/c" "$M" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; m=$d/c; fi
    build "$f" "$m" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-finderdisplay: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi; }
  mtf "only the iPad's windows are read again, as up to 1.9.5.2" F 's/for \(DMNativeWindow \*w in DMNativeWindowsEverywhere\(\)\) \{   \/\/ \(another display/for (DMNativeWindow *w in [gNativeWindows copy]) {   \/\/ (another display/'
  mtf "Rename looks at the iPad's windows, as up to 1.9.5.2" F 's/all = MSBDDisplayWinList\(\);//'
  mtf "a new window there, the iPad's gets the item" F 's/f = DMFinderFrontAsked\(\);/f = DMFinderFront();/'
  mtf "the display's Empty Trash takes the iPad's window, as up to 1.9.5.2" M 's/return MSBDFinderFrontOnDisplay\(\);/return DMFinderFront();/'
fi
[ $fails = 0 ] && echo "test-finderdisplay: all pass" || { echo "test-finderdisplay: FAILED"; exit 1; }
