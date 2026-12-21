#!/bin/bash
# Mac test of the keyboard input host flow-layout size guard (common/InputFlowGuard.h; appbridge/AppBridge.x MABInstallInputFlowGuard; GitHub #28).
# Exercises:
#   1. Pure-C11 rules under -O2 and ASan+UBSan (negative, zero, -0.0, NaN, +/-Inf, DBL_MAX, type-encoding matching).
#   2. ObjC runtime units under -O2 and ASan+UBSan (defining-class resolution, ancestor depth cap, cycle guard, bad-signature refusal, slot cap).
#   3. Real AppBridge.x guard section cut out of TREE (or ..): compact 0-width Stage Manager UIInputSetHostView negative/NaN clamping, normal
#      expanded widths untouched, outside-host app collection views untouched, SpringBoard excluded, debug kill-switch A/B control.
#   4. Wiring & safety checks (zero timers, zero UIKit imports in InputFlowGuard.h, constructor walk 0 hits, no em dash).
#   5. Made-to-fail source mutations on InputFlowGuard.h and AppBridge.x (each must fail).
# Usage: test-inputflowguard.sh
#        TREE=/path/to/tree test-inputflowguard.sh
set -u
cd "$(dirname "$0")" || exit 1
T=$(cd "${TREE:-..}" && pwd)
H="$T/common/InputFlowGuard.h"
B="$T/appbridge/AppBridge.x"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-inputflow.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

CC_BIN="clang"
command -v xcrun >/dev/null 2>&1 && [ "$(uname -s)" = "Darwin" ] && xcrun -f clang >/dev/null 2>&1 && CC_BIN="xcrun clang"

if [ ! -f "$H" ]; then
  echo "FAIL  missing $H"
  exit 1
fi

cut_section() {
  awk '/^\/\/ ===== Keyboard input host flow-layout/{p=1} /^\/\/ Tint Resize Handles:/{p=0} p' "$1/appbridge/AppBridge.x" \
    | sed "s#\#include \"../common/InputFlowGuard.h\"#\#include \"$1/common/InputFlowGuard.h\"#" > "$2"
}

cut_section "$T" "$W/guard.inc"
if [ ! -s "$W/guard.inc" ]; then
  echo "FAIL  no MABInstallInputFlowGuard section in $B"
  exit 1
fi

echo "== 1. Pure-C11 rule units ($H)"
$CC_BIN -x c -std=c11 -O2 -g -Wall -Wextra -Werror -DUNITS_C11 -I"$T/common" test-inputflowguard.m -lm -o "$W/u-c11" || {
  echo "FAIL  compile C11 units"; exit 1;
}
"$W/u-c11" || fails=1

echo "== 2. ObjC runtime units ($H)"
$CC_BIN -O2 -g -Wall -Wextra -Werror -fobjc-arc -DUNITS_OBJC -I"$T/common" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$W/u-objc" || {
  echo "FAIL  compile ObjC units"; exit 1;
}
"$W/u-objc" || fails=1

echo "== 3. AppBridge.x cut-out scenarios ($B)"
$CC_BIN -O2 -g -Wall -Wextra -Werror -fobjc-arc -DGUARD_INC="\"$W/guard.inc\"" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$W/scen" || {
  echo "FAIL  compile AppBridge scenarios"; exit 1;
}
"$W/scen" || fails=1
"$W/scen" noguard || fails=1
"$W/scen" springboard || fails=1

if [ "$(uname -s)" = "Darwin" ] && $CC_BIN -x c -std=c11 -O1 -g -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=undefined -DUNITS_C11 -I"$T/common" test-inputflowguard.m -o "$W/u-c11-san" 2>/dev/null; then
  "$W/u-c11-san" >/dev/null && echo "PASS  C11 ASan + UBSan clean" || { echo "FAIL  C11 ASan + UBSan"; fails=1; }
fi
if [ "$(uname -s)" = "Darwin" ] && $CC_BIN -O1 -g -Wall -Wextra -Werror -fobjc-arc -fsanitize=address,undefined -fno-sanitize-recover=undefined -DUNITS_OBJC -I"$T/common" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$W/u-objc-san" 2>/dev/null; then
  "$W/u-objc-san" >/dev/null && echo "PASS  ObjC units ASan + UBSan clean" || { echo "FAIL  ObjC units ASan + UBSan"; fails=1; }
fi
if [ "$(uname -s)" = "Darwin" ] && $CC_BIN -O1 -g -Wall -Wextra -Werror -fobjc-arc -fsanitize=address,undefined -fno-sanitize-recover=undefined -DGUARD_INC="\"$W/guard.inc\"" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$W/scen-san" 2>/dev/null; then
  "$W/scen-san" >/dev/null && echo "PASS  Scenarios ASan + UBSan clean" || { echo "FAIL  Scenarios ASan + UBSan"; fails=1; }
fi

[ -n "${TREE:-}" ] && { [ $fails = 0 ] && echo "test-inputflowguard (TREE=$T): all checks pass" || { echo "test-inputflowguard (TREE=$T): FAILED"; exit 1; }; exit 0; }

echo "== 4. Wiring & static invariants"
EM=$(printf '\342\200\224')
check "wiring: AppBridge.x includes ../common/InputFlowGuard.h once" \
  "[ \"\$(grep -c '^#include \"../common/InputFlowGuard.h\"' \"$B\")\" = 1 ]"
check "wiring: MABInstallInputFlowGuard runs from the first main-queue turn in non-SpringBoard apps only" \
  "awk '/dispatch_async\\(dispatch_get_main_queue\\(\\), \\^\\{/{d=1} d && /if \\(!MABInSpringBoard\\(\\)\\) MABInstallInputFlowGuard\\(\\);/{f=1} END{exit !f}' \"$B\""
check "wiring: InputFlowGuard.h does not import UIKit and creates zero timers" \
  "! grep -v '^ *//' \"$H\" | grep -q 'UIKit/UIKit\\.h\\|UIApplication\\|UIScreen' && ! grep -q 'NSTimer\\|dispatch_source_create\\|CFRunLoopTimer' \"$H\""
check "wiring: no em dash in InputFlowGuard.h or test files" \
  "! grep -n \"\$EM\" \"$H\" test-inputflowguard.m test-inputflowguard.sh | grep -q ."
check "wiring: constructor walk (ctornouikit-walk.py) passes with 0 hits" \
  "python3 -I ctornouikit-walk.py \"$T\" >/dev/null"

echo "== 5. Made-to-fail source mutations (each must fail)"
mtf_hdr() {
  local name="$1" expr="$2" mode="$3"
  local d="$W/mtf-$RANDOM"
  mkdir -p "$d/common" "$d/appbridge"
  perl -0pe "$expr" "$H" > "$d/common/InputFlowGuard.h"
  if cmp -s "$H" "$d/common/InputFlowGuard.h"; then echo "FAIL  made-to-fail ($name): mutation did not apply"; fails=1; return; fi
  cp "$B" "$d/appbridge/AppBridge.x"
  cut_section "$d" "$d/guard.inc"
  if [ "$mode" = c11 ]; then
    if $CC_BIN -x c -std=c11 -O2 -Wall -Wno-unused-parameter -DUNITS_C11 -I"$d/common" test-inputflowguard.m -lm -o "$d/t" 2>/dev/null && "$d/t" >/dev/null 2>&1; then
      echo "FAIL  made-to-fail ($name): not caught"; fails=1
    else
      echo "PASS  made-to-fail ($name): caught"
    fi
  elif [ "$mode" = objc ]; then
    if $CC_BIN -O2 -Wall -Wno-unused-parameter -fobjc-arc -DUNITS_OBJC -I"$d/common" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$d/t" 2>/dev/null && "$d/t" >/dev/null 2>&1; then
      echo "FAIL  made-to-fail ($name): not caught"; fails=1
    else
      echo "PASS  made-to-fail ($name): caught"
    fi
  else
    if $CC_BIN -O2 -Wall -Wno-unused-parameter -fobjc-arc -DGUARD_INC="\"$d/guard.inc\"" test-inputflowguard.m -framework Foundation -framework CoreGraphics -o "$d/t" 2>/dev/null && "$d/t" >/dev/null 2>&1; then
      echo "FAIL  made-to-fail ($name): not caught"; fails=1
    else
      echo "PASS  made-to-fail ($name): caught"
    fi
  fi
}

mtf_hdr "NaN missed by using (v < 0.0) instead of !(v >= 0.0)" 's/return !\(v >= 0\.0\) \|\| !isfinite\(v\);/return (v < 0.0);/' c11
mtf_hdr "+Inf missed by dropping !isfinite(v)" 's/return !\(v >= 0\.0\) \|\| !isfinite\(v\);/return !(v >= 0.0);/' c11
mtf_hdr "clamp returns negative value untouched" 's/return \(v > 0\.0 && isfinite\(v\)\) \? v : 0\.0;/return isfinite(v) ? v : 0.0;/' c11
mtf_hdr "outside-UIInputSetHostView views also clamped (masks app bugs)" 's/return onMainThread && enabled && inInputSetHost;/return onMainThread \&\& enabled;/' scen
mtf_hdr "type-encoding mismatch ignored" 's/if \(norm != \*seg\) return false;/(void)norm;/' objc
mtf_hdr "defining-class walk skipped (breaks [super] override)" 's/while \(cur\) \{[^}]*\}/return cls;/' scen
mtf_hdr "direct layout itemSize property left unclamped" 's/MSBDInputFlowClampLayoutProperty\(self, gMSBDSelItemSize, gMSBDSelSetItemSize\);/(void)0;/' scen

[ $fails = 0 ] && echo "test-inputflowguard: ALL PASS" || { echo "test-inputflowguard: FAILED"; exit 1; }
