#!/bin/bash
# FEATURE: root-helper
# test-helperwait.sh: the root helper's 2 s between two runs of the same work (SSH, the window engines, the lines, Charge Limit) do not follow the date
# (1.9.5.2). Before, with the date set back by an hour, every such request waited an hour. test-helperwait.m on the real code; then two broken copies.
# HW_M=<file>: another main.m, e.g. that of 1.9.5 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-hw.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
M=${HW_M:-../macsettings/sshtoggled/main.m}; bad=0
run() {   # <main.m> <a folder>
  mkdir -p "$2"; { grep '^static double SteadyNow(void) {' "$1"; awk '/^static void Debounced\(/ {f=1} f {print} f && /^}/ {exit}' "$1"; } > "$2/helperwait.inc"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -I"$2" -framework Foundation -o "$2/t" test-helperwait.m 2> "$2/cc.txt" || { head -5 "$2/cc.txt"; return 99; }
  "$2/t"
}
run "$M" "$W/new" || bad=1
if [ -z "${HW_M:-}" ]; then
  n=$(grep -c 'Debounced(&last, &pending, ' "$M")
  if [ "$n" = 4 ] && [ "$(grep -cE 'static double last = 0; static BOOL pending = NO;' "$M")" = 4 ]; then echo "PASS  all four requests use it"; else echo "FAIL  $n requests use it"; bad=1; fi
  mtf() { perl -pe "$2" "$M" > "$W/m.m"; if cmp -s "$M" "$W/m.m"; then echo "FAIL  made to fail ($1): nothing changed"; bad=1; return; fi
    run "$W/m.m" "$W/m" > "$W/out" 2>&1; r=$?; if [ $r -gt 0 ] && [ $r -lt 99 ]; then echo "PASS  made to fail ($1): $r row(s) fail"; else echo "FAIL  made to fail ($1): $r"; bad=1; fi; }
  mtf "by the date (as before)" 's/clock_gettime_nsec_np\(CLOCK_MONOTONIC_RAW\) \/ NSEC_PER_SEC/CFAbsoluteTimeGetCurrent()/'
  mtf "no pause at all" 's/if \(wait <= 0\) \{ \*last/if (1) { *last/'
fi
[ $bad = 0 ] && echo "test-helperwait: all checks pass" || echo "test-helperwait: FAILED"; exit $bad
