#!/bin/bash
# Mac test of "a window grows out of its icon after another tweak's reload of the icons" (statusbar/MSBDIconZoom.m, test-iconzoom.m), its place in the
# start, and copies made to fail: each must be caught. SRC=: an older copy of the tree.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S="${SRC:-..}/statusbar"
[ -f "$S/MSBDIconZoom.m" ] || { echo "test-iconzoom: FAIL: no statusbar/MSBDIconZoom.m: windows come in from the side"; exit 1; }
mkdir -p "$W/tools" "$W/statusbar"; cp test-iconzoom.m "$W/tools/"
build() { clang -DDEBUG=${2:-1} -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -o "$W/$1" "$W/tools/test-iconzoom.m"; }
cp "$S/MSBDIconZoom.m" "$W/statusbar/"; build now; "$W/now"; "$W/now" without
build rel 0; "$W/rel" > /dev/null || { echo "test-iconzoom: FAIL: the release build's copy"; exit 1; }
bad=0
mutant() {   # $1 name, $2 the text, $3 what it becomes
    python3 -I - "$S/MSBDIconZoom.m" "$W/statusbar/MSBDIconZoom.m" "$2" "$3" <<'PY'
import sys
s = open(sys.argv[1], encoding='utf-8').read(); assert s.count(sys.argv[3]) == 1, sys.argv[3]
open(sys.argv[2], 'w', encoding='utf-8').write(s.replace(sys.argv[3], sys.argv[4]))
PY
    build m; if "$W/m" > /dev/null 2>&1; then echo "test-iconzoom: FAIL: the copy '$1' passed"; bad=1; fi
}
mutant "the lookup is iPadOS's alone (the slide)" "gIZLooking = gIZEarlier != nil;" ""
mutant "only the newest object of before is tried" "&& (view = ask(old))) break; }" "&& ((view = ask(old)) || YES)) break; }"
mutant "the oldest object goes first" "before.reverseObjectEnumerator" "before"
mutant "everybody's questions are answered so" "if (view || !gIZLooking || gIZOlder" "if (view || gIZOlder"
mutant "only the manager is hooked: another display's Dock" "return IZAskPlace(icon, ^id(id i) { return o_IZDockView(self, _cmd, i, place); });" "return o_IZDockView(self, _cmd, icon, place);"
mutant "Command-Tab and Spotlight slide" "return IZAskPlace(icon, ^id(id i) { return o_IZManagerFirst(self, _cmd, i, options); });" "return o_IZManagerFirst(self, _cmd, icon, options);"
mutant "another place's new icon goes before the Dock's" "return IZAskPlace(icon, ^id(id i) { return o_IZDockFirst(self, _cmd, i, options); });" "return o_IZDockFirst(self, _cmd, icon, options);"
mutant "another display: the copy in the recents goes first" "id kept = IZGet(self, \"userIconLocation\");" "id kept = nil;"
mutant "another display: the kept icon goes before the tapped copy" "[gIZPlaces ?: @[] arrayByAddingObjectsFromArray:kept ? @[kept] : @[]]" "(kept ? @[kept] : @[])"
mutant "a launch's places stay behind" "gIZLooking = NO; gIZPlaces = nil; }" "gIZLooking = NO; }"
mutant "an app's second icon slides" "return icon || !gIZLooking ||" "return YES ||"
mutant "everybody's model hands out objects of before" "return icon || !gIZLooking || !" "return icon || !"
mutant "the old objects are kept alive" "NSPointerArray *a = now[k] ?: (now[k] = [NSPointerArray weakObjectsPointerArray]);" "NSPointerArray *a = now[k] ?: (now[k] = [NSPointerArray strongObjectsPointerArray]);"
mutant "a raise leaves the lookup on" "@finally { gIZLooking = NO; gIZPlaces = nil; }" "@finally { }"
mutant "any icon model is noted" "![n.object isKindOfClass:own] || " ""
mutant "the first window after a turn slides" "answer = now == t;" "answer = NO;"
mutant "a real turn counts as none" "answer = now == t;" "answer = YES;"
mutant "a turn is asked again while it runs" "if (asked != to) {" "if (asked != to || YES) {"
mutant "a hidden app is seen" "return !([a respondsToSelector:hidden] &&" "return YES || !([a respondsToSelector:hidden] &&"
python3 -I - "$S" <<'PY' || bad=1
import re, sys
s = sys.argv[1]; bad = []
i = open(s + '/MSBDCoreInit.x', encoding='utf-8').read(); m = open(s + '/Makefile', encoding='utf-8').read()
if len(re.findall(r'(?m)^\s*if \(!DMCtorSkip\("iconzoom"\)\) MSBDIconZoomInit\(\);', i)) != 1: bad.append('the start does not call it')
elif not (i.index('MSBDDownloadPlaceInit();   ') if 'MSBDDownloadPlaceInit();   ' in i else i.rindex('MSBDDownloadPlaceInit();')) < i.rindex('MSBDIconZoomInit();') < i.index('if (gStockBar) { MSBDSpotlightPublishOff();'): bad.append('not started with either status bar style')
if not re.search(r'(?m)^MacStatusBarCore_FILES = .* MSBDIconZoom\.m ', m): bad.append('not in the build')
print('test-iconzoom wiring: ' + ('FAIL: ' + '; '.join(bad) if bad else 'ok')); sys.exit(1 if bad else 0)
PY
[ $bad = 0 ] && echo "test-iconzoom: ok (19 copies made to fail, all caught)"
exit $bad
