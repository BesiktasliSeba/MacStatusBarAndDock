#!/bin/bash
# FEATURE: system-utils
# test-configwatch.sh: the root helper's watch on MacStatusBar&Dock's own switch-off (macsettings/sshtoggled/main.m: Choicy's file, TweakInject). 1.9.5.2:
# events and a 60 s check, not a look every 2 s. The functions are cut out of the source and played on two folders of the test's own with real
# kernel events (test-configwatch.m, about 25 s); made-to-fail copies run beside it.
cd "$(dirname "$0")" || exit 1
M=../macsettings/sshtoggled/main.m
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-cfgwatch.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
build() {   # $1 the source file, $2 the program: everything from the look to the timer; the decision after dpkg's lock is a stand-in
  { grep -E '^static BOOL gChecksResting, gSpringBoardLookDue;' "$1"
    echo 'static void EvaluateMacStatusBarConfig(NSString *source);'
    awk '/^static void LookAgainAfterDpkg\(void\) \{/,/^}/' "$1"
    echo 'static void EvaluateMacStatusBarConfig(NSString *source) {'
    awk '/^static void EvaluateMacStatusBarConfig\(NSString \*source\) \{/{on=1} on&&/if \(DpkgBusy\(\)\)/{print; exit}' "$1"
    echo '        Decide(source); }'
    awk '/^static dispatch_source_t WatchPath\(/,/^}/' "$1"
    echo '#include "../macsettings/sshtoggled/ChoicyRetry.h"'
    awk '/^static dispatch_source_t gChoicyFileSrc;/{on=1} /^\/\/ Each new SpringBoard gets the switch-off check/{exit} on{print}' "$1" | grep -vE '^static BOOL gChecksResting, gSpringBoardLookDue;'
  } > "$2.inc"
  clang -fobjc-arc -framework Foundation -I. -Wno-unused-function -DWATCH_INC="\"$2.inc\"" -o "$2" test-configwatch.m 2> "$2.txt" || { head -8 "$2.txt"; return 3; }
}
play() { mkdir -p "$W/$1.d"; "$W/$1" "$W/$1.d" > "$W/$1.log" 2>&1; echo $? > "$W/$1.rc"; }
copy() {   # $1 name, $2 a sed line
  sed "$2" "$M" > "$W/$1.src"
  if cmp -s "$M" "$W/$1.src"; then echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; fi
  build "$W/$1.src" "$W/$1" || { echo "FAIL  the copy did not build: $1"; fails=1; return; }
  play "$1" &
}
build "$M" "$W/new" || { echo "FAIL  the cut functions did not build"; exit 1; }
play new &
copy every2s 's/3 \* NSEC_PER_SEC), 60 \* NSEC_PER_SEC, 30 \* NSEC_PER_SEC);/3 * NSEC_PER_SEC), 2 * NSEC_PER_SEC, NSEC_PER_SEC \/ 2);/'
copy norearm 's/^    void (^again)(void) = ^{ WatchConfigFolders(); .*$/    void (^again)(void) = nil;/'
copy nodpkg 's/if (DpkgBusy()) { LookAgainAfterDpkg(); return; }/if (DpkgBusy()) return;/'
copy noretry 's/^    else if (tries < 5) {/    else if (0) {/'
wait
cat "$W/new.log"; [ "$(cat "$W/new.rc")" = 0 ] || fails=1
for c in every2s norearm nodpkg noretry; do
  [ -e "$W/$c.rc" ] || continue
  if [ "$(cat "$W/$c.rc")" = 1 ]; then echo "PASS  caught: $c ($(grep '^FAIL' "$W/$c.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught: $c (rc $(cat "$W/$c.rc"))"; fails=1; fi
done
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the end of Safe Mode: each new SpringBoard brings a look at the configuration, before its own check" \
  "awk '/^static void SpringBoardLook\\(void\\) \\{/,/^\\} \\}/' $M | awk '/EvaluateMacStatusBarConfig\\(@/{a=NR} /SpringBoardPid\\(&started\\)/{b=NR} END{exit !(a && b > a)}'"
check "screen on: a look at once, as before" "awk '/^static void WatchScreen\\(void\\) \\{/,/^}/' $M | grep -q 'EvaluateMacStatusBarConfig(@\"the screen came on\");'"
[ $fails = 0 ] && echo "test-configwatch: all pass" || echo "test-configwatch: FAILED"
exit $fails
