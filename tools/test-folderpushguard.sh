#!/bin/bash
# test-folderpushguard.sh: the guard before another tweak's folder push (common/FolderPushGuard.h, 1.9.2; a WORKAROUND). That tweak replaces
# -[SBFolderController pushFolderIcon:location:animated:completion:] and keeps the caller's completion with a retain, not a copy, to run it 0.1 s
# later; a controller's HOME button hands it a block on the stack, and SpringBoard crashed in objc_retain. test-folderpushguard.m runs the real
# header (GUARD_H: another copy) against stand-ins in images of their own, one process per scenario: before (no guard: the tap is fine, HOME
# crashes, status 99), after (no crash, the completion once, what it holds let go), apples (nobody replaced the method: nothing hooked), types and
# noclass (another iPadOS: nothing hooked). Then the site checks (once, from the constructor through the main queue, after the off switch's return
# and before Stock mode's; the crash map's two rules). Then made-to-fail copies: each breaks one part and must fail.
cd "$(dirname "$0")" || exit 1
W=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$W"' EXIT
H0=${GUARD_H:-../common/FolderPushGuard.h}
X0=../statusbar/MSBDCoreInit.x
CC="clang -fobjc-arc -O1 -Wall -Wno-unused-function -Werror=implicit-function-declaration -framework Foundation"

for v in "" OTHERTYPES NOCLASS; do   # (iPadOS, as it is and as two others: DYLD_LIBRARY_PATH picks one for a scenario)
  mkdir -p "$W/apple/v$v"
  $CC -DAPPLE ${v:+-D$v} -dynamiclib -install_name "$W/apple/v/libapple.dylib" -o "$W/apple/v$v/libapple.dylib" test-folderpushguard.m
done 2>"$W/cc-standins.txt"
$CC -DTWEAK -dynamiclib -undefined dynamic_lookup -install_name "$W/libtweak.dylib" -o "$W/libtweak.dylib" test-folderpushguard.m "$W/apple/v/libapple.dylib" 2>>"$W/cc-standins.txt" \
  && [ -f "$W/apple/vOTHERTYPES/libapple.dylib" ] && [ -f "$W/apple/vNOCLASS/libapple.dylib" ] || { cat "$W/cc-standins.txt"; echo "FAIL  the stand-ins did not build"; exit 1; }

sites() {   # $1 MSBDCoreInit.x, $2 quiet: the number of site checks that fail
  local X=$1 q=$2 n=0 c off guard stock
  c=$(awk '/^%ctor \{/ {f=1} f {print} f && /^\}/ {exit}' "$X")
  if [ "$(grep -c '^#include "../common/FolderPushGuard.h"' "$X")" = 1 ] && [ "$(grep -c 'MSBDFolderPushGuardInstall()' "$X")" = 1 ] \
     && echo "$c" | grep -qF '    if (!DMCtorSkip("folderpush")) dispatch_async(dispatch_get_main_queue(), ^{ MSBDFolderPushResult r = MSBDFolderPushGuardInstall(); '; then
    [ -n "$q" ] || echo "PASS  MSBDCoreInit.x: the guard goes in once, from the constructor through the main queue (every tweak's constructor has run by then: it is the outermost)"
  else [ -n "$q" ] || echo "FAIL  MSBDCoreInit.x: the guard is not installed once from the constructor through the main queue"; n=$((n + 1)); fi
  off=$(echo "$c" | grep -n '^        if (!enabled) {' | head -1 | cut -d: -f1); guard=$(echo "$c" | grep -n 'MSBDFolderPushGuardInstall()' | head -1 | cut -d: -f1)
  stock=$(echo "$c" | grep -n '^    if (gStockBar) {' | head -1 | cut -d: -f1)
  if [ -n "$off" ] && [ -n "$guard" ] && [ -n "$stock" ] && [ "$off" -lt "$guard" ] && [ "$guard" -lt "$stock" ]; then
    [ -n "$q" ] || echo "PASS  MSBDCoreInit.x: after the off switch's return (fully off: nothing runs), before Stock mode's (either bar style)"
  else [ -n "$q" ] || echo "FAIL  MSBDCoreInit.x: the guard's place in the constructor ($off < $guard < $stock)"; n=$((n + 1)); fi
  if grep -qxF 'sym MacStatusBarCore ^_*MSBDFolderPushGuarded$ transparent' crashmap-rules.txt && grep -qxF 'file MacStatusBarCore ^FolderPushGuard\.h$ part' crashmap-rules.txt; then
    [ -n "$q" ] || echo "PASS  crash map: the guard on a folder's stack never takes the blame for what is under it; its installing is the part's"
  else [ -n "$q" ] || echo "FAIL  crash map: no rules for FolderPushGuard.h"; n=$((n + 1)); fi
  return $n
}

run() {   # $1 FolderPushGuard.h, $2 MSBDCoreInit.x, $3 work dir, $4 quiet: the number of failed checks (99: the code could not be built)
  local H=$1 X=$2 d=$3 q=$4 n=0 s s0 sc v out
  mkdir -p "$d/inc"; cp "$H" "$d/inc/FolderPushGuard.h"; cp ../common/HookTypes.h "$d/inc/"
  $CC -I"$d/inc" -DMSBD_FOLDER_PUSH_APPLE="\"$W/apple/\"" -o "$d/t" test-folderpushguard.m "$W/apple/v/libapple.dylib" "$W/libtweak.dylib" 2>"$d/cc.txt" \
    || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$q" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; n=$((n + 1)); }
  for sc in before after apples types noclass; do
    v=""; [ $sc = types ] && v=OTHERTYPES; [ $sc = noclass ] && v=NOCLASS
    if [ $sc = apples ]; then out=$(NOTWEAK=1 "$d/t" $sc 2>&1); s=$?; else out=$(DYLD_LIBRARY_PATH="$W/apple/v$v" "$d/t" $sc 2>&1); s=$?; fi
    [ -n "$q" ] || echo "$out"
    s0=$s
    if [ $sc = before ]; then
      if [ $s = 99 ] && ! echo "$out" | grep -q '^FAIL'; then s=0; [ -n "$q" ] || echo "PASS  before: 0.1 s later the process crashes on an object without a class, as SpringBoard did"
      else s=1; [ -n "$q" ] || echo "FAIL  before: it did not end in the crash (status $s0)"; fi
    elif [ $s -ge 98 ]; then s=1; [ -n "$q" ] || echo "FAIL  $sc: it crashed"; fi
    n=$((n + s))
  done
  sites "$X" "$q"; s=$?
  return $((n + s))
}

run "$H0" "$X0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-folderpushguard: all pass" || echo "test-folderpushguard: FAILED ($rc)"
if [ -z "$GUARD_H" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 perl expression, $3 h (FolderPushGuard.h) or x (MSBDCoreInit.x)
    local d="$W/m$((++k))" h="$H0" x="$X0" c n
    mkdir -p "$d"
    if [ "$3" = x ]; then c="$d/MSBDCoreInit.x"; perl -0pe "$2" "$X0" > "$c"; x=$c; else c="$d/FolderPushGuard.h"; perl -0pe "$2" "$H0" > "$c"; h=$c; fi
    cmp -s "$c" "$([ "$3" = x ] && echo "$X0" || echo "$H0")" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    if [ "$3" = x ]; then sites "$x" q; n=$?; else run "$h" "$x" "$d/w" q; n=$?; fi
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  mtf "the block retained, not copied (the other tweak's own mistake)" 's/id kept = \[completion copy\];/id kept = completion;/' h
  mtf "the copy made, the caller's block handed on all the same" 's/animated, kept\);/animated, completion);/' h
  mtf "Apple's own method guarded too" 's/ return MSBDFolderPushApples;/ {}/' h
  mtf "the method's types not checked" 's/ return MSBDFolderPushOtherTypes;/ {}/' h
  mtf "the completion dropped" 's/animated, kept\);/animated, nil);/' h
  mtf "installed from the constructor itself, not through the main queue" 's/if \(!DMCtorSkip\("folderpush"\)\) dispatch_async\(dispatch_get_main_queue\(\), \^\{ ([^\n]*) \}\);/if (!DMCtorSkip("folderpush")) { $1 }/' x
  mtf "only with the Mac status bar (after Stock mode's return)" 's/(\n    if \(!DMCtorSkip\("folderpush"\)\)[^\n]*)(\n(?:.*\n)*?    if \(gStockBar\) \{[^\n]*)/$2$1/' x
fi
exit $rc
