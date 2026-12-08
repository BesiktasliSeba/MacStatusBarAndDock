#!/bin/bash
# test-locknotifhost.sh -- Group Notifications by App's hosts (F50R, 1.8.9.6; macsettings/MacLockNotifHost.h): the host per iPadOS, and the
# real iPadOS 18 host (macsettings/MacLockNotifHost18.m) run on the Mac (Mac Catalyst) against stand-ins of iPadOS 18.5's list API with
# iPadOS's own types: see test-locknotifhost.m. Built three ways: debug, release, and with one method's types not iPadOS's (no call at all).
# Then made-to-fail copies of the host, each must fail. (The 15-17 host is Logos: tools/test-locknotif.sh reads its wiring.)
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotifhost.XXXXXX"); trap 'rm -rf "$W"' EXIT
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
H0=${MLH_H18:-../macsettings/MacLockNotifHost18.m}

run() {   # $1 MacLockNotifHost18.m, $2 work dir, $3 extra flags, $4 quiet: 0 all pass, 1-98 failed checks, 99 not built or crashed
  local h=$1 d=$2 flags=$3 q=$4 out n
  mkdir -p "$d/macsettings" "$d/common"
  cp "$h" "$d/macsettings/MacLockNotifHost18.m" && cp ../macsettings/MacLockNotifHost.h "$d/macsettings/" \
    && cp ../common/HookTypes.h ../common/MacLockNotifHostKind.h "$d/common/" || return 99
  # shellcheck disable=SC2086
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -Werror=implicit-function-declaration -I"$d" $flags \
        -framework UIKit -framework CoreGraphics -o "$d/t" test-locknotifhost.m 2> "$d/cc.txt" \
    || { { tail -n 5 "$d/cc.txt"; echo "did not build ($flags)"; } > "$d/why.txt"; [ -n "$q" ] || cat "$d/why.txt"; return 99; }
  if [ -s "$d/cc.txt" ] && [ -z "$q" ]; then echo "FAIL  warnings ($flags):"; cat "$d/cc.txt"; return 98; fi
  out=$(perl -e 'alarm 120; exec @ARGV' "$d/t" 2>&1); n=$?
  [ -n "$q" ] || echo "$out"
  [ $n -gt 98 ] && { { echo "$out" | tail -n 5; echo "ended with status $n (crash, signal or alarm)"; } > "$d/why.txt"; [ -n "$q" ] || cat "$d/why.txt"; return 99; }
  return $n
}

rc=0
echo "-- 1. debug build (the debug dump's host line)"
run "$H0" "$W/dbg" "-DDEBUG=1" "" || rc=1
echo "-- 2. release build"
run "$H0" "$W/rel" "" "" || rc=1
echo "-- 3. one list method not typed as iPadOS types it (the host makes no call)"
run "$H0" "$W/wrong" "-DK_WRONG_TYPES=1" "" || rc=1

echo "-- 4. made-to-fail copies (each must fail)"
k=0
mtf() {   # $1 what, $2 flags, $3 old, $4 new (in MacLockNotifHost18.m)
  local d="$W/m$((++k))"; mkdir -p "$d"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) >= 1; open(sys.argv[3], "w").write(s.replace(sys.argv[2], sys.argv[4], 1))' "$H0" "$3" "$d/h.m" "$4" 2>/dev/null \
    || { echo "FAIL  made to fail ($1): the line to change is gone"; rc=1; return; }
  run "$d/h.m" "$d/w" "$2" "q"; local st=$?
  if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  made to fail ($1): caught"; else echo "FAIL  made to fail ($1): not caught ($st)"; [ -s "$d/w/why.txt" ] && sed 's/^/      /' "$d/w/why.txt"; rc=1; fi
}
mtf "the section at the top of the list (over Now Playing)" "" '(slvc, ins, (NSUInteger)0, ML18_SECTION_ID' '(slvc, ins, (NSUInteger)1, ML18_SECTION_ID'
mtf "a new section at every mount (iPadOS keeps every one)" "" 'if (sec || !create || !ML18TypesOK()) return sec;' 'if (!create || !ML18TypesOK()) return sec;'
mtf "the item left in the list with the strip hidden" "" '    if (was && (was != sec || !want)) ML18Remove(was);' '    if (was && was != sec) ML18Remove(was);'
mtf "the item inserted again at every relayout" "" '    if (want && !ML18SectionHolds(sec, g18Item)) ML18Insert(sec);' '    if (want) ML18Insert(sec);'
mtf "the item dismissable (a swipe would take the strip away)" "" 'setPreventsUserDismissal:"), YES);' 'setPreventsUserDismissal:"), NO);'
mtf "a material behind the strip (not the 15-17 look)" "" 'setMaterialRecipe:"), 0);' 'setMaterialRecipe:"), 1);'
mtf "alive only with a window (a scrolled list hands everything back)" "" '    if (iv.window) {
        if (iv.window != lw) return NO;' '    {
        if (iv.window != lw) return NO;'
mtf "alive with the hosting controller blocking its touches" "" '    if (!ML18BoolCall(host, NSSelectorFromString(@"isHostedViewControllerUserInteractionEnabled"), YES)) return NO;' ''
mtf "alive with the list out of its window" "" '    if (!lw || lw.hidden || (lw.screen != nil && lw.screen != [UIScreen mainScreen])) return NO;' ''
mtf "the item not moved to a new list controller's section" "" '    if (g18InSection && g18InSection != sec) ML18Relayout(strip);   // (a new list controller: the item moves to its section)' ''
mtf "calls made with a method's types not iPadOS's" "-DK_WRONG_TYPES=1" 'if (sec || !create || !ML18TypesOK()) return sec;' 'if (sec || !create) return sec;'
mtf "a sync inside the list's own layout pass" "" '    if (self.window) MLNotifHostSyncSoon("host18-window");' '    if (self.window) MLNotifHostSync("host18-window");'
mtf "the strip without its side insets" "" '#define ML18_INSET 10.0' '#define ML18_INSET 0.0'
mtf "15-17 given no host" "" '        case kMLNotifHostStack: return MLNotifHostStack();' '        case kMLNotifHostStack: return NULL;'
[ $rc = 0 ] && echo "test-locknotifhost: all pass" || echo "test-locknotifhost: FAILED"
exit $rc
