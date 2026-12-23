#!/bin/bash
# test-displaypagegone.sh: the page of a display in Settings closes when that display is unplugged, on iPadOS 15 to 18 (tools/test-displaypagegone.m:
# msb_follow as written, on navigation stacks of both shapes). Then the code before the fix, which must fail. DPG_M: test another copy of the page.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M=${DPG_M:-../statusbar/macstatusbarprefs/MSBRootListController.m}
run() {   # run <MSBRootListController.m> <dir>
  mkdir -p "$2"
  awk '/^@implementation MSBDisplayListController/{f=1} f && /^- \(void\)msb_follow \{/{p=1} p{print} p && /^}/{exit}' "$1" > "$2/displaypagegone.inc"
  [ -s "$2/displaypagegone.inc" ] || { echo "FAIL  msb_follow is in MSBDisplayListController"; return 2; }
  clang -O0 -fobjc-arc -Wall -Werror -Wno-unused-function -I"$2" -I../statusbar/macstatusbarprefs -framework Foundation -o "$2/t" test-displaypagegone.m || return 3
  "$2/t"
}
run "$M" "$W/now"; rc=$?
[ $rc = 0 ] || exit 1
[ -n "$DPG_M" ] && exit 0
# made to fail: the page compared with the stack's top itself, as up to 1.9.2 (never true on 18)
sed 's/nav\.topViewController == MSBSSEntryOf(self, nav)/nav.topViewController == self/' "$M" > "$W/old.m"
cmp -s "$M" "$W/old.m" && { echo "FAIL  the copy before the fix is the same file"; exit 1; }
run "$W/old.m" "$W/old" > "$W/old.out" 2>&1; rc=$?
if [ $rc = 1 ] && [ "$(grep -c '^FAIL  18 (.*unplugged: the page closes, once' "$W/old.out")" = 2 ] && ! grep -q '^FAIL  15-17' "$W/old.out"; then
  echo "PASS  made to fail: without the fix the page stays on 18 (both shapes) and still closes on 15 to 17"
else echo "FAIL  made to fail: without the fix"; cat "$W/old.out"; exit 1; fi
echo "ALL PASS"
