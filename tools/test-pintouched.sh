#!/bin/bash
# FEATURE: windows
# test-pintouched.sh -- a pinned window touched again has the menu bar and the keys (1.9.5.3.2, 1086; before: they stayed with the window used last, since the pinned
# one is on top all the time and "already in front" ended the touch). See test-pintouched.m. PT_TREE: another tree (1.9.5.3.1's must fail).
cd "$(dirname "$0")" || exit 1
T0=${PT_TREE:-..}; W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-pintouched.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT; rc=0
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # the source file, out folder
    mkdir -p "$2"
    { fn "$1" '__attribute__((noinline)) static void DMWindowPinNoteStageRaised('; fn "$1" '__attribute__((noinline)) static UIView *DMWindowPinActiveStage('; fn "$1" 'static void DMRaiseStageForBundle(NSString *bundle) {'; } > "$2/pt-real.inc"
    [ "$(grep -c '^\(__attribute__((noinline)) \)*static .*{$' "$2/pt-real.inc")" = 3 ] || { echo "a function could not be cut out"; return 1; }
    clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" -I../common -framework Foundation -framework CoreGraphics -o "$2/t" test-pintouched.m 2> "$2/cc" || { head -20 "$2/cc"; return 1; }
}
build "$T0/statusbar/MSBDWindowChrome.x" "$W/real" && "$W/real/t" || rc=1
mut() {   # what, perl expression, the row that must fail
    k=$((${k:-0} + 1)); perl -0pe "$2" ../statusbar/MSBDWindowChrome.x > "$W/x$k"
    if cmp -s "$W/x$k" ../statusbar/MSBDWindowChrome.x; then echo "FAIL  made-to-fail: $1: nothing changed"; rc=1; return; fi
    if ! build "$W/x$k" "$W/m$k" > "$W/log"; then head -3 "$W/log"; echo "FAIL  made-to-fail: $1: did not build"; rc=1; return; fi
    if "$W/m$k/t" > "$W/out"; then echo "FAIL  made-to-fail: $1: NOT caught"; rc=1; elif grep -q "^FAIL .*$3" "$W/out"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail: $1: caught, but not by \"$3\""; rc=1; fi
}
if [ -z "${PT_TREE:-}" ]; then
    mut "a touch in the front window ends at once again" 's/\n        if \(DMTopStage\(\) == stage && DMWindowPinActiveStage\(stage\) != stage\)[^\n]*//' "the menu bar is its again"
    mut "asked at every touch" 's/if \(DMTopStage\(\) == stage && DMWindowPinActiveStage\(stage\) != stage\)/if (DMTopStage() == stage)/' "nothing more is asked"
    mut "the keyboard left with the other window" 's/(DMWindowPinNoteStageRaised\(stage\);) DMResignWindowedKeyboards\(bundle\);/$1/' "lets the keyboard go"
fi
[ $rc = 0 ] && echo "test-pintouched: ALL PASS" || echo "test-pintouched: SOME FAILED"; exit $rc
