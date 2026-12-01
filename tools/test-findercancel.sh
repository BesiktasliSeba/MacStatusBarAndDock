#!/bin/bash
# test-findercancel.sh -- the Downloads stack's x stops Finder's tracked copy (found by the review before the device pass), with the real code of statusbar/Finder.h
# (FC_FINDER_H: another copy, e.g. the code before the fix) on the Mac: see test-findercancel.m. -O2, then ASan + UBSan; then the source checks
# and made-to-fail copies (each puts back one way the flag could be lost and must fail).
cd "$(dirname "$0")" || exit 1
F0=${FC_FINDER_H:-../statusbar/Finder.h}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!f && index($0, h) == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$1"; }
HEADS=('static NSError *DMFinderCopyTreeTracked(' 'static NSError *DMFinderTransfer(' 'static NSError *DMFinderTransferTracked(')
build() {   # $1 Finder.h, $2 dir, $3 extra flags...; 0 when built
  local F=$1 d=$2 h; shift 2
  mkdir -p "$d"
  for h in "${HEADS[@]}"; do [ -n "$(fn "$F" "$h")" ] || { echo "FAIL  $F: no function \"$h\""; return 1; }; done
  for h in "${HEADS[@]}"; do fn "$F" "$h"; done > "$d/fc-slice.inc"
  { grep -E '^typedef [a-z0-9_ ]+\(\*DMFinderDL[A-Za-z]+Fn\)' "$F"; grep -E '^static DMFinderDL[A-Za-z]+Fn gFinderDL[A-Za-z]+;' "$F"; } > "$d/fc-hooks.inc"
  [ "$(grep -c . "$d/fc-hooks.inc")" -ge 8 ] || { echo "FAIL  $F: the Downloads hooks' typedefs / pointers not found"; return 1; }
  cp test-findercancel.m "$d/"
  xcrun clang -fobjc-arc -Wall -Werror -Wno-unused-function -I"$d" "$@" -framework Foundation -o "$d/t" "$d/test-findercancel.m" 2> "$d/build.err" || { cat "$d/build.err"; return 1; }
}
echo "== the real tracked copy (-O2)"
if build "$F0" "$W/o2" -O2; then "$W/o2/t" "$W/run-o2" || fails=1; else echo "FAIL  build"; fails=1; fi
echo "== the same under ASan + UBSan"
if build "$F0" "$W/asan" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer; then
  ASAN_OPTIONS=detect_leaks=0:detect_stack_use_after_return=1 "$W/asan/t" "$W/run-asan" > "$W/asan.out" 2>&1 && echo "PASS  ASan + UBSan: $(tail -1 "$W/asan.out")" || { tail -20 "$W/asan.out"; echo "FAIL  ASan + UBSan"; fails=1; }
else echo "FAIL  ASan build"; fails=1; fi

echo "== the source"
T=$(fn "$F0" 'static NSError *DMFinderTransferTracked(')
check "the cancel flag is a plain _Atomic int (never __block: its address is handed out before any block exists)" \
  "printf '%s\n' \"\$T\" | grep -q '^    _Atomic int cancelFlag = 0;' && ! printf '%s\n' \"\$T\" | grep -q '__block _Atomic'"
check "the Dock gets the pointer, and both accessor blocks capture that pointer by value (no &cancelFlag inside a block)" \
  "printf '%s\n' \"\$T\" | grep -q '_Atomic int \*cancelPtr = &cancelFlag;' && [ \"\$(printf '%s\n' \"\$T\" | grep -c '&cancelFlag')\" = 1 ] && [ \"\$(printf '%s\n' \"\$T\" | grep -c 'total, cancelPtr);')\" = 4 ]"

echo "== made-to-fail copies"
mtf() {   # $1 name, $2 perl substitution on Finder.h; the harness must fail on the copy
  local d="$W/mtf-$1"; mkdir -p "$d"
  perl -0pe "$2" "$F0" > "$d/Finder.h"
  if cmp -s "$F0" "$d/Finder.h"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  if build "$d/Finder.h" "$d/b" -O2 >/dev/null 2>&1 && "$d/b/t" "$d/run" >/dev/null 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi
}
mtf "flag-back-to-__block" 's/    _Atomic int cancelFlag = 0;\n    _Atomic int \*cancelPtr = &cancelFlag;\n/    __block _Atomic int cancelFlag = 0;\n/; s/(DMFinderCopyTreeTracked\([a-z.]+, [a-z.]+, dlTok, &doneBytes, total, )cancelPtr\);/$1&cancelFlag);/g; s/(dst\.UTF8String, total, )cancelPtr\);/$1&cancelFlag);/; s/\|\| atomic_load\(cancelPtr\);/|| atomic_load(&cancelFlag);/'
mtf "stream-never-looks" 's/if \(cancelPtr && atomic_load\(cancelPtr\)\) \{ cancelled = YES; break; \}//g'
mtf "row-ends-as-done" 's/gFinderDLEnd\(dlTok, \(e \|\| cancelled\) \? 1 : 0, dst\.UTF8String\);/gFinderDLEnd(dlTok, 0, dst.UTF8String);/'
mtf "partial-copy-kept" 's/                if \(e\) \[fm removeItemAtURL:w error:nil\];\n//'

[ $fails = 0 ] && echo "test-findercancel: all checks pass" || { echo "test-findercancel: FAILED"; exit 1; }
