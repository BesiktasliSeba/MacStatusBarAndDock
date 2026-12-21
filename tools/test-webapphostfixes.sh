#!/bin/bash
# FEATURE: webapps
# test-webapphostfixes.sh -- 1.9.1 (375): host-layer fixes inside web apps (Items 1, 8, 9: fullscreen video X exit, indirect trackpad scroll
# pull-to-refresh block, live pointer/hover capabilities and synchronous hardware Return newline delivery; 1.9.1.1 item 405: UIKit's
# keyboard writing-direction housekeeping never edits the page while another app is focused or when nothing changes).
# Runs pure-C + mock ObjC runtime checks under -Wall -Wextra -Werror (and -fsanitize=address,undefined on macOS), made-to-fail mutation copies,
# and build/constructor wiring checks.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-wahost.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

H=../common/WebAppHostFixes.h
M=../appbridge/WebAppHostFixes.m
MK=../appbridge/Makefile
CFG=../webapps/cookies/msbd-webapps.cfg.js

CC_BIN="clang"
command -v xcrun >/dev/null 2>&1 && [ "$(uname -s)" = "Darwin" ] && xcrun -f clang >/dev/null 2>&1 && CC_BIN="xcrun clang"

CFLAGS="-O1 -g -Wall -Wextra -Werror -fobjc-arc -I../common"
$CC_BIN $CFLAGS test-webapphostfixes.m -framework Foundation -framework CoreFoundation -framework CoreGraphics -o "$W/t" || {
  echo "FAIL  compile test-webapphostfixes.m"
  exit 1
}
"$W/t" || fails=1

# Address + UndefinedBehavior Sanitizer pass when supported by the host toolchain (macOS hosts)
if [ "$(uname -s)" = "Darwin" ] && $CC_BIN $CFLAGS -fsanitize=address,undefined test-webapphostfixes.m -framework Foundation -framework CoreFoundation -framework CoreGraphics -o "$W/t-san" 2>/dev/null; then
  "$W/t-san" >/dev/null && echo "PASS  ASan + UBSan clean" || { echo "FAIL  ASan + UBSan run"; fails=1; }
fi

# Made-to-fail mutation checks on common/WebAppHostFixes.h (each broken rule must be caught by test-webapphostfixes.m)
mkdir -p "$W/common" "$W/appbridge" "$W/tools"
cp "$M" "$W/appbridge/WebAppHostFixes.m"
cp test-webapphostfixes.m "$W/tools/test-webapphostfixes.m"
mtf() {
  perl -pe "$2" "$H" > "$W/common/WebAppHostFixes.h"
  if cmp -s "$H" "$W/common/WebAppHostFixes.h"; then echo "FAIL  made-to-fail ($1): copy did not change"; fails=1; return; fi
  if $CC_BIN -O1 -Wall -Wextra -Werror -fobjc-arc -I"$W/common" "$W/tools/test-webapphostfixes.m" -framework Foundation -framework CoreFoundation -framework CoreGraphics -o "$W/t-mtf" 2>/dev/null \
     && "$W/t-mtf" >/dev/null 2>&1; then
    echo "FAIL  made-to-fail ($1): not caught"; fails=1
  else
    echo "PASS  made-to-fail ($1): caught"
  fi
}
mtf "Helper extension matched as main web app" 's/int hex = \(c >= '\''0'\'' && c <= '\''9'\''\) \|\| \(c >= '\''a'\'' && c <= '\''f'\''\);/int hex = (c != '\''\0'\'');/'
mtf "DoneButton X exit left unmapped" 's/return kMSBDWAFSExitFullScreenButton;/return reason;/'
mtf "indirect pull-to-refresh left allowed in web apps" 's/return isWebApp \? 0 : 1;/return 1;/'
mtf "hardware keyboard left on Coarse pointer" 's/int desktop = \(hasHardwareKeyboard != 0 \|\| hasPointerDevice != 0\);/int desktop = (hasPointerDevice != 0);/'
mtf "touch-only stuck on Fine pointer" 's/: kMSBDWAGeckoPtrCoarse;/: 6;/'
mtf "pre-keydown IM Return left unsuppressed" 's/if \(!inInterpretingIM \|\| hasMarkedText/return 0; if (!inInterpretingIM || hasMarkedText/'
mtf "IME marked text broken by sync Return" 's/if \(!inHardwareKeyTurn \|\| hasMarkedText/if (!inHardwareKeyTurn/'
mtf "405: inactive web app scene takes writing-direction edits" 's/if \(sceneState != kMSBDWASceneUnknown && sceneState != kMSBDWASceneForegroundActive\) return 0;//'
mtf "405: unchanged direction at a caret still edits the page" 's/if \(selectionEmpty && current == requested\) return 0;//'
mtf "405: real direction changes dropped" 's/if \(selectionEmpty && current == requested\) return 0;/if (selectionEmpty) return 0;/'

# Wiring & safety checks
EM=$(printf '\342\200\224')
check "wiring: MacAppBridge compiles WebAppHostFixes.m with -fno-optimize-sibling-calls" \
  "grep -q 'WebAppHostFixes.m' $MK && grep -q -- '-fno-optimize-sibling-calls' $MK"
check "wiring: constructor gates strictly on MSBDWAHostIsWebAppBundleID before installing any hook or observer, with zero timers" \
  "grep -q 'if (!MSBDWAHostIsWebAppBundleID(bid)) return;' $M && ! grep -q 'NSTimer\|dispatch_source_create\|CFRunLoopTimer' $H $M"
check "wiring: msbd-webapps.cfg.js seeds ui.primaryPointerCapabilities and ui.allPointerCapabilities when MSBD_WEBAPP_DESKTOP_INPUT=1" \
  "grep -q 'MSBD_WEBAPP_DESKTOP_INPUT' $CFG && grep -q 'ui.primaryPointerCapabilities' $CFG && grep -q 'ui.allPointerCapabilities' $CFG"
check "wiring: no em dash in WebAppHostFixes.{h,m}" \
  "! grep -n \"\$EM\" $H $M | grep -q ."
check "wiring: constructor walk (ctornouikit-walk.py) passes with 0 hits" \
  "python3 -I ctornouikit-walk.py .. >/dev/null"

[ $fails = 0 ] && echo "ALL PASS" || { echo "SOME FAILED"; exit 1; }
