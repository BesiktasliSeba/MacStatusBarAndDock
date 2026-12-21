#!/bin/bash
# FEATURE: webapps
# Mac unit + wiring + made-to-fail test for common/WebAppVsyncRule.h and appbridge/WebAppVsyncBridge.m (358a).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT

clang -std=c11 -Wall -Wextra -Werror -o "$W/t" test-webappvsync.c
"$W/t"
if clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -o "$W/t_san" test-webappvsync.c 2>/dev/null; then
  "$W/t_san" > /dev/null
  echo "PASS  ASan + UBSan clean"
fi

# Wiring checks on WebAppVsyncBridge.m and appbridge/Makefile
grep -q 'WebAppVsyncBridge.m' ../appbridge/Makefile || { echo "FAIL  appbridge/Makefile does not build WebAppVsyncBridge.m"; exit 1; }
grep -q 'strcmp(enc, "v24@0:8@16") != 0' ../appbridge/WebAppVsyncBridge.m || { echo "FAIL  WebAppVsyncBridge.m lacks v24@0:8@16 encoding check"; exit 1; }
! grep -qE 'UIScreen|UIWindow|NSSelectorFromString|performSelector|valueForKey' ../appbridge/WebAppVsyncBridge.m || { echo "FAIL  WebAppVsyncBridge.m uses forbidden UIKit/untyped call"; exit 1; }
echo "PASS  WebAppVsyncBridge.m wiring and constructor safety"

fails=0
mtf() {
  mkdir -p "$W/m/common" "$W/m/tools"
  cp test-webappvsync.c "$W/m/tools/test-webappvsync.c"
  perl -pe "$2" ../common/WebAppVsyncRule.h > "$W/m/common/WebAppVsyncRule.h"
  if cmp -s "$W/m/common/WebAppVsyncRule.h" ../common/WebAppVsyncRule.h; then
    echo "FAIL  made-to-fail ($1): header unchanged"; fails=1; return
  fi
  clang -std=c11 -Wall -Wextra -Werror -o "$W/m/t" "$W/m/tools/test-webappvsync.c"
  if "$W/m/t" > /dev/null 2>&1; then
    echo "FAIL  made-to-fail ($1): not caught"; fails=1
  else
    echo "PASS  made-to-fail ($1): caught"
  fi
}
mtf "Helper extension allowed into parent vsync hook" 's/bid\[pre \+ kMSBDWAVsyncHexDigits\] == '\''\\0'\''/1/'
mtf "60 Hz fixed cap allowed as paced value" 's/kMSBDWAVsyncMaxPacedHz   30/kMSBDWAVsyncMaxPacedHz   90/'
mtf "unpaced range fails to restore native max FPS" 's/\*outPref = \(float\)nat;/*outPref = 60.0f;/'
mtf "unset env fails to return 0" 's/if \(!s \|\| !s\[0\] \|\| s\[0\] == '\''0'\''\) return 0;/if (!s) return 15;/'

[ "$fails" = 0 ] && echo "PASS  test-webappvsync: all" || { echo "FAIL  test-webappvsync"; exit 1; }
