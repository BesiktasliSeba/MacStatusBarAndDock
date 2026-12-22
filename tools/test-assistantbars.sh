#!/bin/bash
# Mac test of the shortcut bar guard (common/AssistantBarGuard.h; appbridge/AppBridge.x MABInstallAssistantBarGuard): the Settings crash on iPadOS
# 17.5.1 when a hardware keyboard is attached while the floating keyboard is up. Runs MacAppBridge's section as cut out of AppBridge.x
# (test-assistantbars.m), with two controls that must crash as the iPad did, the wiring, and made-to-fail edits.
# Usage: test-assistantbars.sh        TREE=/path/to/tree test-assistantbars.sh (another tree)
set -u
cd "$(dirname "$0")" || exit 1
T=$(cd "${TREE:-..}" && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-asstbars.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
CC_BIN="clang"
command -v xcrun >/dev/null 2>&1 && [ "$(uname -s)" = "Darwin" ] && xcrun -f clang >/dev/null 2>&1 && CC_BIN="xcrun clang"

cut_section() {   # <tree> <out>
  awk '/^\/\/ ===== Keyboard shortcut bar without its button bars/{p=1} /^\/\/ ===== Keyboard input host flow-layout/{p=0} p' "$1/appbridge/AppBridge.x" \
    | sed "s#\#include \"../common/AssistantBarGuard.h\"#\#include \"$1/common/AssistantBarGuard.h\"#" > "$2"
  [ -s "$2" ]
}
build() { $CC_BIN -O2 -g -Wall -Wextra -Wno-unused-function -fobjc-arc $4 -DGUARD_INC="\"$2\"" test-assistantbars.m -framework Foundation -framework CoreGraphics -o "$3" 2>"$W/err"; }   # <tree> <inc> <out> <flags>

cut_section "$T" "$W/guard.inc" || { echo "FAIL  no MABInstallAssistantBarGuard section in $T/appbridge/AppBridge.x"; exit 1; }
build "$T" "$W/guard.inc" "$W/t" "-Werror" || { cat "$W/err"; echo "FAIL  compile"; exit 1; }
"$W/t" || fails=1
"$W/t" noguard || fails=1
"$W/t" flagoff || fails=1
[ -n "${TREE:-}" ] && { [ $fails = 0 ] && exit 0 || exit 1; }

B="$T/appbridge/AppBridge.x"; H="$T/common/AssistantBarGuard.h"
check "wiring: installed from the first main-queue turn, SpringBoard included" \
  "awk '/dispatch_async\\(dispatch_get_main_queue\\(\\), \\^\\{/{d=1} d && /^        MABInstallAssistantBarGuard\\(\\);/{f=1} END{exit !f}' \"$B\""
check "wiring: no UIKit import, no timer in AssistantBarGuard.h" "! grep -v '^ *//' \"$H\" | grep -q 'UIKit/UIKit\\.h\\|NSTimer\\|dispatch_after\\|CFRunLoopTimer'"
check "wiring: constructor walk passes" "python3 -I ctornouikit-walk.py \"$T\" >/dev/null"

mtf() {   # <what> <perl edit of the header>: the scenarios must fail then
  local d="$W/mtf"; rm -rf "$d"; mkdir -p "$d/common" "$d/appbridge"
  cp "$T/common/InputFlowGuard.h" "$d/common/"; cp "$B" "$d/appbridge/"
  perl -0pe "$2" "$H" > "$d/common/AssistantBarGuard.h"
  if cmp -s "$H" "$d/common/AssistantBarGuard.h"; then echo "FAIL  made to fail ($1): the edit changed nothing"; fails=1; return; fi
  cut_section "$d" "$d/guard.inc"
  if build "$d" "$d/guard.inc" "$d/t" "" && "$d/t" >/dev/null 2>&1; then echo "FAIL  made to fail ($1): still passes"; fails=1; else echo "PASS  made to fail: $1"; fi
}
mtf "bars never built" 's/    set\(bar, sSet, YES\);/    (void)set;/'
mtf "value left at YES" 's/    if \(!shown\) set\(bar, sSet, NO\);//'
mtf "a bar with both rebuilt too" 's/return !hasLeft \|\| !hasRight;/return hasLeft || hasRight || 1;/'
mtf "the main thread not asked" 's/if \(bar && \[NSThread isMainThread\] && /if (bar && /'
mtf "the bar built when only the pill host is asked for" 's/(    id host = oMSBDAssistantHostView\(self, _cmd\);)/$1 MSBDAssistantBarsEnsure([[self inputViewSet] inputAssistantView]);/'
[ $fails = 0 ] && echo "test-assistantbars: ALL PASS" || { echo "test-assistantbars: FAILED"; exit 1; }
