#!/bin/bash
# Mac test of SMEngineAPI.h's value-keyed O(1) signature cache and SMGestureHook.h's DMSMSigULongLong wiring (1.8.9.3).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
awk '/^\/\/ ==== SECTION: SMEngineAPI\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMEngineAPI\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMEngineAPI.h"
awk '/^\/\/ ==== SECTION: SMGestureHook\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMGestureHook\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMGestureHook.h"
A="$W/SMEngineAPI.h"
G="$W/SMGestureHook.h"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

cut_inc() {
  awk '/^static NSString \*DMSMNormEncoding\(/{p=1} p{print} p && /^DMSM_SIG\(DMSMSigSizeForAttr,/{exit}' "$1" > "$2"
}

cut_inc "$A" "$W/smsig.inc"
check "SMEngineAPI.h signature section extracted" "[ -s '$W/smsig.inc' ]"
check "SMGestureHook.h uses static DMSMSigULongLong()" "grep -q 'DMSMSigULongLong()' '$G'"

echo "== behaviour (-O2)"
xcrun clang -fobjc-arc -O2 -Wall -Werror -Wno-unused-function -DSMSIG_INC="\"$W/smsig.inc\"" -framework Foundation -framework CoreGraphics -o "$W/t" test-smsigcache.m
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
xcrun clang -fobjc-arc -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Werror -Wno-unused-function -DSMSIG_INC="\"$W/smsig.inc\"" -framework Foundation -framework CoreGraphics -o "$W/t-asan" test-smsigcache.m
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

echo "== made-to-fail copies"
mtf() {
  local d="$W/mtf-$1"; mkdir -p "$d"
  perl -0pe "$2" "$A" > "$d/SMEngineAPI.h"
  if cmp -s "$A" "$d/SMEngineAPI.h"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  cut_inc "$d/SMEngineAPI.h" "$d/smsig.inc"
  if xcrun clang -fobjc-arc -O2 -Wno-unused-function -DSMSIG_INC="\"$d/smsig.inc\"" -framework Foundation -framework CoreGraphics -o "$d/t" test-smsigcache.m 2>/dev/null && "$d/t" >/dev/null 2>&1; then
    echo "FAIL  mtf $1: not caught"; fails=1
  else
    echo "PASS  mtf $1: caught"
  fi
}
mtf "cache-disabled" 's/BOOL cacheable = main;/BOOL cacheable = NO;/'
mtf "ignore-want-contents" 's/else for \(uint16_t i = 0; i < wlen; i\+\+\) \{ h \^= \(uint8_t\)wptr\[i\]; h \*= 16777619u; \}/else { (void)wptr; }/; s/memcmp\(e->wantBuf, wptr, wlen\) == 0/1/'
mtf "cap-at-128" 's/kSMSigCacheMaxFill = 384/kSMSigCacheMaxFill = 128/'

[ $fails = 0 ] && echo "test-smsigcache: all checks pass" || { echo "test-smsigcache: FAILED"; exit 1; }
