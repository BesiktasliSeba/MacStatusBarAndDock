#!/bin/bash
# test-mswreload.sh -- the Mac Switcher's desktops are not lost when it is switched off and on again at once (645). TREE=<dir>: another tree, e.g. the code
# before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDMacSwitcher.m; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; for f in 'static dispatch_queue_t DMMSWSaveQueue(void) {' 'static void DMMSWSave(void) {' 'static void DMMSWLoad(void) {'; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done | sed 's/ writeToFile:/ slowWriteToFile:/' > "$2/mr-real.inc"
  grep -q '^static void DMMSWLoad' "$2/mr-real.inc" || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$2" -o "$2/t" test-mswreload.m; }
build "$S" "$W/real" && "$W/real/t" "$W/real/st.plist" || fails=1
if [ -z "${TREE:-}" ]; then
  mkdir -p "$W/m"; sed 's/^    dispatch_sync(DMMSWSaveQueue(), ^{});.*$//' "$S" > "$W/m/c.m"
  if cmp -s "$W/m/c.m" "$S"; then echo "FAIL  mtf: the copy did not change"; fails=1; elif ! build "$W/m/c.m" "$W/m" > "$W/m/b.txt" 2>&1; then echo "FAIL  mtf: did not build"; head -3 "$W/m/b.txt"; fails=1
  elif "$W/m/t" "$W/m/st.plist" > "$W/m/o.txt"; then echo "FAIL  mtf the file is read while it is still to be written, as up to 1.9.5.2: not caught"; fails=1; else echo "PASS  mtf the file is read while it is still to be written, as up to 1.9.5.2: caught"; fi
fi
[ $fails = 0 ] && echo "test-mswreload: all pass" || { echo "test-mswreload: FAILED"; exit 1; }
