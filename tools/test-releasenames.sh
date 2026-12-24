#!/bin/bash
# Mac test: no code of every build uses a forwarding name that only a debug build has (tools/check-debugonly-forwards.py) -- such a line passes the
# debug compile and stops the release one (1.9.4: DMRemoteKeyboardRects, and DMAllWindows in the display's desktop). Then made-to-fail copies.
# RN_TREE: another tree, e.g. the code before.
cd "$(dirname "$0")" || exit 1
T=$(cd "${RN_TREE:-..}" && pwd); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
if python3 -I check-debugonly-forwards.py "$T"; then echo "PASS  every name a release build uses is there in a release build"; else rc=1; fi
if [ -z "${RN_TREE:-}" ]; then
  mtf() {   # $1 number, $2 what, $3 file, $4 perl expression, $5 the name that must be told
    local d="$W/m$1"; mkdir -p "$d/statusbar"; cp ../statusbar/*.h ../statusbar/*.x ../statusbar/*.m "$d/statusbar/"
    perl -0pi -e "$4" "$d/statusbar/$3"
    cmp -s "$d/statusbar/$3" "../statusbar/$3" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; touch "$W/bad"; return; }
    if python3 -I check-debugonly-forwards.py "$d" | grep -q "every build uses $5,"; then echo "PASS  caught: $2"; else echo "FAIL  not caught: $2"; touch "$W/bad"; fi
  }
  mtf 1 "the keyboard's rects in a debug build only" MSBDWindowCore.h 's/(#define DMRemoteKeyboardRects [^\n]*\n)/#if DEBUG\n$1#endif\n/' DMRemoteKeyboardRects &
  mtf 2 "the display's windows in a debug build only" MSBDDisplayRegistryCore.h 's/(#define DMAllWindows [^\n]*\n)/#if DEBUG\n$1#endif\n/' DMAllWindows &
  mtf 3 "a name of the other branch of the #if" MSBDDisplayRegistryCore.h 's/(#define DMAllWindows [^\n]*\n)/#if !DEBUG\n#else\n$1#endif\n/' DMAllWindows &
  wait; [ ! -e "$W/bad" ] || rc=1
fi
[ $rc = 0 ] && echo "test-releasenames: all pass" || echo "test-releasenames: FAILED"
exit $rc
