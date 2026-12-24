#!/bin/bash
# FEATURE: windows
# Mac test: on a Stage Manager stage no touch begins Split View's divider resize (see test-smdivider.m). The real gate out of statusbar/MSBDStageManager.x
# (SMDIV_TREE: another tree, e.g. the code before), a release and a DEBUG build; its hook; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
S="${SMDIV_TREE:-..}/statusbar/MSBDStageManager.x"
check() {   # $1 MSBDStageManager.x, $2 work dir, $3 quiet: how many checks fail (99: not found, not built)
  local n=0 r d
  mkdir -p "$2"
  awk 'index($0, "static BOOL (*o_SMDividerTouch)(id, SEL, id, id);") == 1 { f = 1 } f { print } f && /^}/ { exit }' "$1" > "$2/smdivider-gen.h"
  [ -s "$2/smdivider-gen.h" ] || { echo "FAIL  nothing keeps Split View's divider off a stage (no DMSMDividerTouch)"; return 99; }
  for d in 0 1; do
    clang -fobjc-arc -Wall -Wno-unused-function -DDEBUG=$d -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t$d" test-smdivider.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the real code did not build (DEBUG=$d)"; return 99; }
    if [ -n "$3" ]; then "$2/t$d" > /dev/null; else echo "-- DEBUG=$d"; "$2/t$d"; fi
    r=$?; n=$((n + r))
  done
  if awk '/^static void DMSMHookStripReveal\(void\) \{/ { f = 1 } f && /^}/ { exit } f' "$1" | tr '\n' ' ' \
     | grep -qF 'NSSelectorFromString(@"_shouldSceneResizeGesture:receiveTouch:");         Method mdv = gm ? class_getInstanceMethod(gm, dv) : NULL;         if (mdv && [DMSMSigOfMethod(mdv) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL)]) MSHookMessageEx(gm, dv, (IMP)DMSMDividerTouch, (IMP *)&o_SMDividerTouch);'; then
    [ -n "$3" ] || echo "PASS  hooked on SpringBoard's own gate, its types looked at first"
  else [ -n "$3" ] || echo "FAIL  SpringBoard's gate for the divider is not hooked as built"; n=$((n + 1)); fi
  return $n
}
check "$S" "$W/real" || rc=1
if [ -z "$SMDIV_TREE" ]; then
  mtf() {   # $1 number, $2 what, $3 perl expression
    local d="$W/m$1" n; mkdir -p "$d"; perl -0pe "$3" "$S" > "$d/x"
    cmp -s "$d/x" "$S" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; rc=1; return; }
    check "$d/x" "$d/w" q; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $2 ($n check(s) fail)"; else echo "FAIL  not caught: $2 ($n)"; rc=1; fi
  }
  mtf 1 "Apple's gate asked on a stage too (the code before)" 's/    if \(!DMSMFree\(\)\) return o_SMDividerTouch/    return o_SMDividerTouch/'
  mtf 2 "Split View's own divider taken away" 's/    if \(!DMSMFree\(\)\) return o_SMDividerTouch\([^\n]*\n//'
  mtf 3 "the gate never hooked" 's/MSHookMessageEx\(gm, dv, /(void)(gm, dv, /'
fi
[ $rc = 0 ] && echo "test-smdivider: all pass" || echo "test-smdivider: FAILED"
exit $rc
