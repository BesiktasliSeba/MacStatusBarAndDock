#!/bin/bash
# FEATURE: downloads
# test-dlwhosedock.sh -- whose Dock the Downloads stack holds with another display connected (660): the iPad's stack asked the first scene of an unordered
# list that has a Dock, which can be the other display's: its Dock came out, or the stack closed itself after 0.2 s because that Dock was away. The real
# code of dock/Downloads.m with stand-ins (test-dlwhosedock.m), then a made-to-fail copy. DL_FILE: another copy of dock/Downloads.m, run alone.
cd "$(dirname "$0")" || exit 1
F0=${DL_FILE:-../dock/Downloads.m}
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dlwhose.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
fn() { awk -v h="$2" '!p && index($0, h) == 1 {p=1} p {print} p && /^}/ {exit}' "$1"; }
run() {   # $1 Downloads.m, $2 dir: 0 good, 1 rows fail, 99 not built
  mkdir -p "$2"
  fn "$1" 'static id DMFloatingDockControllerFor(UIWindow *w) {' > "$2/dl-whose.inc"
  grep '^static __weak UIWindow \*gDMDockHostWindow = nil;' "$1" >> "$2/dl-whose.inc"
  fn "$1" 'static id DMFloatingDockControllerObj(void) {' >> "$2/dl-whose.inc"
  grep -q 'connectedScenes' "$2/dl-whose.inc" && grep -q 'gDMDockHostWindow = nil' "$2/dl-whose.inc" || { echo "FAIL  not found in $1"; return 99; }
  clang -fobjc-arc -O2 -Wall -Werror -Wno-unused-variable -I"$2" -framework Foundation -o "$2/t" test-dlwhosedock.m 2> "$2/cc.txt" || { head -20 "$2/cc.txt"; echo "FAIL  not built"; return 99; }
  "$2/t"
}
run "$F0" "$W/real" || fails=1
if [ -z "${DL_FILE:-}" ]; then
  echo "== made-to-fail copy"
  mkdir -p "$W/m"
  perl -0pe 's/    if \(ws && \[ws respondsToSelector:sceneCtrl\]\) \{/    if (ws && ws.screen != [UIScreen mainScreen] && [ws respondsToSelector:sceneCtrl]) {/; s/ \|\| \(\(UIWindowScene \*\)sc\)\.screen != \[UIScreen mainScreen\]\) continue;   \/\/ \(no window of a display/) continue;   \/\/ (/' "$F0" > "$W/m/copy.m"
  if cmp -s "$F0" "$W/m/copy.m"; then echo "FAIL  mtf: nothing changed"; fails=1
  else run "$W/m/copy.m" "$W/m/w" > "$W/m/out.txt" 2>&1; r=$?
    if [ $r = 1 ]; then echo "PASS  mtf only another display's window asks its own scene, and the first scene answers for the iPad (up to 1.9.5.1): caught"; else echo "FAIL  mtf: not caught ($r)"; tail -3 "$W/m/out.txt"; fails=1; fi
  fi
fi
[ $fails = 0 ] && echo "test-dlwhosedock: all pass" || { echo "test-dlwhosedock: FAILED"; exit 1; }
