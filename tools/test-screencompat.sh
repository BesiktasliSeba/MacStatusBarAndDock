#!/bin/bash
# FEATURE: windows
# test-screencompat.sh: the window size for the three apps that lay out by the screen's size (Settings, Reminders, Sofascore; appbridge/AppBridge.x
# MABInstallScreenCompat). 1.9.5.2: it is read when the window gets a new size, with a slow timer as a net, not twice a second. The functions are cut
# out of the source and played with stand-ins (test-screencompat.m); made-to-fail copies must fail.
cd "$(dirname "$0")" || exit 1
B=../appbridge/AppBridge.x
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-compat.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
build() {   # $1 the source file, $2 the program
  awk '/^static void MABCompatRefreshFromWindow\(void\) \{/{on=1} on{print} /^static void MABInstallScreenCompat\(void\) \{/{last=1} last&&/^}/{exit}' "$1" > "$2.inc"
  clang -fobjc-arc -framework Foundation -Wno-deprecated-declarations -DCOMPAT_INC="\"$2.inc\"" -o "$2" test-screencompat.m 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
}
if build "$B" "$W/new"; then
  for v in "15 0" "16 1" "17 1" "18 0"; do "$W/new" $v || fails=1; done
else echo "FAIL  the cut functions did not build"; fails=1; fi
caught() {   # $1 what, $2 a sed line
  sed "$2" "$B" > "$W/m.x"
  if cmp -s "$B" "$W/m.x"; then echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; fi
  local rc=0
  build "$W/m.x" "$W/m" || rc=3
  [ $rc = 0 ] && { "$W/m" 16 1 > "$W/m.log"; rc=$?; }
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "the timer at twice a second again" 's/return watching \&\& (major == 16 || major == 17) ? 5.0 : 0.5;/return 0.5;/'
caught "the window's setters not watched" 's/^    MABCompatWatchWindows();$/    ;/'
caught "no second look on the next turn" 's/gCompatLookQueued = NO; MABCompatLook("the next turn after it"); });/gCompatLookQueued = NO; });/'
caught "every window's setter brings a look" 's/ || w.windowLevel != UIWindowLevelNormal || !w.windowScene) return;/) return;/'
caught "the size read inside the screen's bounds call" 's/^    CGRect real = gOrigScreenBounds(self, _cmd);$/    CGRect real = gOrigScreenBounds(self, _cmd); MABCompatRefreshFromWindow();/'
[ $fails = 0 ] && echo "test-screencompat: all pass" || echo "test-screencompat: FAILED"
exit $fails
