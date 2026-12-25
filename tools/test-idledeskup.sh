#!/bin/bash
# FEATURE: core
# test-idledeskup.sh: our timers rest on iPadOS 15 too while Extended Display is switched on and no display is there (1.9.5.2: on 15.6.1 they never did), and
# keep their full pace while a desktop of ours stands on one. The two functions are cut out of statusbar/MSBDCoreInit.x; made-to-fail copies must fail.
cd "$(dirname "$0")" || exit 1
S=../statusbar/MSBDCoreInit.x
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-idledeskup.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
play() {   # $1 the source, $2 the program
  awk '/^static BOOL DMIdleDeskUp\(void\) \{/{on=1} /^MSBD_INTERNAL BOOL MSBDIdleMayRest\(void\) \{/{on=1} on{print} on&&/^}/{on=0}' "$1" > "$2.inc"
  clang -fobjc-arc -framework Foundation -DREST_INC="\"$2.inc\"" -o "$2" test-idledeskup.m 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
play "$S" "$W/new" || fails=1
caught() {
  sed "$2" "$S" > "$W/m.src"; cmp -s "$S" "$W/m.src" && { echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; }
  local rc=0; play "$W/m.src" "$W/m" > "$W/m.log" || rc=$?
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "the switch counts as a display on iPadOS 15" 's/^    if (DM_EXT15) return MSBExt15DesktopUp();$/    (void)MSBExt15DesktopUp;/'
caught "a display on iPadOS 16 to 18 is forgotten" 's/^    return DM_DISPDESK || DMBarFrontTV() != nil;$/    return DMBarFrontTV() != nil;/'
caught "a display with iPadOS's own desktop is forgotten" 's/^    return DM_DISPDESK || DMBarFrontTV() != nil;$/    return DM_DISPDESK;/'
caught "no display is ever asked for" 's/ \&\& !DMIdleDeskUp()//'
[ $fails = 0 ] && echo "test-idledeskup: all pass" || echo "test-idledeskup: FAILED"
exit $fails
