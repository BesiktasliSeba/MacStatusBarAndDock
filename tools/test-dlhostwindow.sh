#!/bin/bash
# FEATURE: downloads
# test-dlhostwindow.sh -- the Downloads stack opened on another display while the last one still fades: each Dock goes back to its own level (660: the
# second one stayed over everything on its display until a respring); and its words of age, asked by two threads for the first time at the same moment (the
# iPadOS 15 display's stack asks off the main thread; made by both at once, the formatter crashed SpringBoard). The real code of dock/Downloads.m, run
# with stand-ins (test-dlhostwindow.m), then made-to-fail copies. DL_FILE: another copy of dock/Downloads.m, run alone (1.9.5's must fail).
cd "$(dirname "$0")" || exit 1
F0=${DL_FILE:-../dock/Downloads.m}
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dlhost.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
fn() { awk -v h="$2" '!p && index($0, h) == 1 {p=1} p {print} p && /^}/ {exit}' "$1"; }
ROUNDS=${ROUNDS:-60}
run() {   # $1 Downloads.m, $2 dir: 0 good, 1 rows fail, 99 not built
  mkdir -p "$2"
  fn "$1" '- (void)raiseHostWindow:(UIWindow *)window {' > "$2/dl-host.inc"
  grep '^- (BOOL)hostIsGone {' "$1" >> "$2/dl-host.inc"
  fn "$1" '- (void)restoreHostWindowIfIdle {' >> "$2/dl-host.inc"
  fn "$1" 'static NSString *DMAgeText(NSDate *date) {' > "$2/dl-age.inc"
  grep -q 'kPanelWindowLevel' "$2/dl-host.inc" && grep -q 'savedLevel;' "$2/dl-host.inc" && [ -s "$2/dl-age.inc" ] || { echo "FAIL  not found in $1"; return 99; }
  clang -fobjc-arc -O2 -Wall -Werror -Wno-unused-variable -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-dlhostwindow.m 2> "$2/cc.txt" || { head -20 "$2/cc.txt"; echo "FAIL  not built"; return 99; }
  local r=0 bad=0 i=0
  "$2/t" || r=1
  while [ $i -lt "$ROUNDS" ]; do ( "$2/t" age ) > /dev/null 2>&1 || bad=$((bad + 1)); i=$((i + 1)); done 2> /dev/null
  if [ $bad = 0 ]; then echo "PASS  two threads ask for the first word of age at the same moment: $ROUNDS of $ROUNDS fine"
  else echo "FAIL  two threads ask for the first word of age at the same moment: $bad of $ROUNDS crashed or differed"; r=1; fi
  return $r
}
run "$F0" "$W/real" || fails=1
if [ -z "${DL_FILE:-}" ]; then
  echo "== made-to-fail copies"
  mtf() {   # $1 name, $2 perl substitution
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"
    perl -0pe "$2" "$F0" > "$d/copy.m"
    cmp -s "$F0" "$d/copy.m" && { echo "FAIL  mtf $1: nothing changed"; fails=1; return; }
    run "$d/copy.m" "$d/w" > "$d/out.txt" 2>&1; local r=$?
    if [ $r = 1 ]; then echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"; else echo "FAIL  mtf $1: not caught ($r)"; tail -3 "$d/out.txt"; fails=1; fi
  }
  k=0
  mtf "the Dock raised first kept as the one held (up to 1.9.5.1)" 's/    if \(self\.hostRaised && self\.hostWindow != window\) \[self restoreHostWindowIfIdle\];\n//'
  mtf "put back also when the same Dock opens again" 's/if \(self\.hostRaised && self\.hostWindow != window\) \[self restoreHostWindowIfIdle\];/if (self.hostWindow) { [self restoreHostWindowIfIdle]; window.windowLevel = 7; }/'
  mtf "the formatter made by whoever comes first (up to 1.9.5.1)" 's/    dispatch_once\(&once, \^\{[^\n]*\n        NSRelativeDateTimeFormatter \*n = ([^;]*);\n        n\.([^;]*); n\.([^;]*);\n        f = n;\n    \}\);\n/    (void)once;\n    if (!f) { f = $1; f.$2; f.$3; }\n/'
fi
[ $fails = 0 ] && echo "test-dlhostwindow: all pass" || { echo "test-dlhostwindow: FAILED"; exit 1; }
