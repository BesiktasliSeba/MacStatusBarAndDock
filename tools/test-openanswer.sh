#!/bin/bash
# FEATURE: window-launch
# Mac test: an app that opens another one is told YES when that one opens as a window (see test-openanswer.m). The real code of
# statusbar/MSBDStageManager.x (OA_TREE: another tree, e.g. the code before) and the two open paths that use it; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
T=${OA_TREE:-..}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
S="$T/statusbar/MSBDStageManager.x"; C="$T/statusbar/MSBDWindowCore.x"
run() {   # $1 MSBDStageManager.x, $2 work dir, $3 quiet
  mkdir -p "$2"
  awk '/^struct DMBlockLiteral \{/{f=1} /^\/\/ ===== drop-down UI/{exit} f{print}' "$1" > "$2/oa-real.inc"
  local new=0; grep -q '^static BOOL DMAnswerOpenOnceRunning(' "$2/oa-real.inc" && new=1
  clang -fobjc-arc -Wall -Wno-unused-function -DOA_NEW=$new -I"$2" -I../statusbar -framework Foundation -o "$2/t" test-openanswer.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  if [ -n "$3" ]; then "$2/t" > /dev/null; else "$2/t"; fi
}
run "$S" "$W/real" || rc=1
if [ "$(grep -c 'DMAnswerOpenOnceRunning(result, bundleID)) {' "$C")" = 2 ] && ! grep -q 'DMCallCompletion(result)' "$C"; then echo "PASS  both open paths (the iPad's windows, the iPadOS 15 TV desktop) answer this way"
else echo "FAIL  an open path answers before the app runs"; rc=1; fi
if [ -z "$OA_TREE" ]; then
  mtf() {   # $1 number, $2 what, $3 perl expression (all of them at the same time: they mostly wait)
    local d="$W/m$1"; mkdir -p "$d"; perl -0pe "$3" "$S" > "$d/x"
    cmp -s "$d/x" "$S" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; touch "$W/bad"; return; }
    run "$d/x" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $2 ($n check(s) fail)"; else echo "FAIL  not caught: $2 ($n)"; touch "$W/bad"; fi
  }
  mtf 1 "answered at once" 's/    if \(MSBDOpenAnswerNow\(runs, looks\)\) \{/    if (1) {/' &
  mtf 2 "never answered while the app does not start" 's/    if \(MSBDOpenAnswerNow\(runs, looks\)\) \{/    if (runs) {/' &
  mtf 3 "an unknown block taken and never answered" 's/    if \(!DMCompletionShape\(block\)\) return NO;\n    DMAnswerOpenLook/    DMAnswerOpenLook/' &
  mtf 4 "nil taken for an app that runs" 's/    if \(!found\) return NO;[^\n]*\n//' &
  wait; [ ! -e "$W/bad" ] || rc=1
fi
[ $rc = 0 ] && echo "test-openanswer: all pass" || echo "test-openanswer: FAILED"
exit $rc
