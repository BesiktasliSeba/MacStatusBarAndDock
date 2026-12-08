#!/bin/bash
# test-locknotifhost.sh -- Group Notifications by App's hosts (F50R; macsettings/MacLockNotifHost.h): the host per iPadOS, and the real
# iPadOS 18 host (macsettings/MacLockNotifHost18.m, 1.8.9.7: the strip in the notification list's own view, iPadOS's list started under it)
# run on the Mac (Mac Catalyst) against stand-ins of iPadOS 18.5's Cover Sheet classes with iPadOS's own types: see test-locknotifhost.m;
# MSHookMessageEx is test-locknotifhost-substrate.h. Built four ways: debug, release, one method's types not iPadOS's, one method missing
# (nothing hooked or mounted). Then made-to-fail copies of the host, each must fail. (The 15-17 host is Logos: tools/test-locknotif.sh reads
# its wiring.)
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotifhost.XXXXXX"); trap 'rm -rf "$W"' EXIT
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
H0=${MLH_H18:-../macsettings/MacLockNotifHost18.m}

run() {   # $1 MacLockNotifHost18.m, $2 work dir, $3 extra flags, $4 quiet: 0 all pass, 1-98 failed checks, 99 not built or crashed
  local h=$1 d=$2 flags=$3 q=$4 out n
  mkdir -p "$d/macsettings" "$d/common"
  cp "$h" "$d/macsettings/MacLockNotifHost18.m" && cp ../macsettings/MacLockNotifHost.h "$d/macsettings/" \
    && cp ../common/HookTypes.h ../common/MacLockNotifHostKind.h "$d/common/" && cp test-locknotifhost-substrate.h "$d/substrate.h" || return 99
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
echo "-- 3. one method not typed as iPadOS types it (nothing hooked or mounted)"
run "$H0" "$W/wrong" "-DK_WRONG_TYPES=1" "" || rc=1
echo "-- 4. one method missing (nothing hooked or mounted)"
run "$H0" "$W/missing" "-DK_NO_UPDATE=1" "" || rc=1

echo "-- 5. made-to-fail copies (each must fail)"
k=0
mtf() {   # $1 what, $2 flags, $3 old, $4 new (in MacLockNotifHost18.m)
  local d="$W/m$((++k))"; mkdir -p "$d"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) >= 1; open(sys.argv[3], "w").write(s.replace(sys.argv[2], sys.argv[4], 1))' "$H0" "$3" "$d/h.m" "$4" 2>/dev/null \
    || { echo "FAIL  made to fail ($1): the line to change is gone"; rc=1; return; }
  run "$d/h.m" "$d/w" "$2" "q"; local st=$?
  if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  made to fail ($1): caught"; else echo "FAIL  made to fail ($1): not caught ($st)"; [ -s "$d/w/why.txt" ] && sed 's/^/      /' "$d/w/why.txt"; rc=1; fi
}
mtf "no room in iPadOS's list (cards under the strip)" "" '    if (g18Room > 0.0) e.top += g18Room;' '    (void)0;'
mtf "no gap between the strip and the first card" "" '#define ML18_GAP 8.0' '#define ML18_GAP 0.0'
mtf "the room kept with the strip hidden (an empty band)" "" '    BOOL shows = ML18Mounted(strip) && !strip.hidden && MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected();' '    BOOL shows = ML18Mounted(strip) && MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected();'
mtf "the room kept after unmount" "" '    if (g18Room > 0.0) {
        g18Room = 0.0;
        ML18AskListInsets();
    }
}' '}'
mtf "another combined list controller's insets changed" "" '    if (!MLNotifHostCurrentStrip() || self != (id)MLNotifHostCombinedVC()) return e;' '    if (!MLNotifHostCurrentStrip()) return e;'
mtf "the list's update made inside iPadOS's own call" "" '    dispatch_async(dispatch_get_main_queue(), ^{
        g18AskPending = NO;
        UIViewController *comb = MLNotifHostCombinedVC();
        if (!comb || !comb.isViewLoaded || !ML18TypesOK()) return;
        ((void (*)(id, SEL))objc_msgSend)(comb, sel_registerName("_updateListViewContentInset"));
        [comb.view setNeedsLayout];
    });' '    ^{
        g18AskPending = NO;
        UIViewController *comb = MLNotifHostCombinedVC();
        if (!comb || !comb.isViewLoaded || !ML18TypesOK()) return;
        ((void (*)(id, SEL))objc_msgSend)(comb, sel_registerName("_updateListViewContentInset"));
        [comb.view setNeedsLayout];
    }();'
mtf "the strip not following iPadOS's top inset" "" '        g18Top = e.top;
        dispatch_async(dispatch_get_main_queue(), ^{ ML18Relayout(MLNotifHostCurrentStrip()); });' '        g18Top = e.top;'
mtf "alive before it was ever seen on the screen (fail-open)" "" '    if (!g18Seen || g18SeenIn != lv) return NO;' ''
mtf "seen while off the screen" "" '    return !CGRectIsNull(r) && r.size.height >= ML18_SEEN_H && r.size.width >= 64.0;' '    return YES;'
mtf "alive with a hidden view above it" "" '        if (v.hidden) return NO;' ''
mtf "alive laid out under 44 pt" "" '    if (strip.bounds.size.height < ML18_SEEN_H || strip.bounds.size.width < 64.0) return NO;' ''
mtf "alive with its touches off" "" '    return ML18Drawn(strip, lw) && strip.userInteractionEnabled;' '    return ML18Drawn(strip, lw);'
mtf "the strip over a widget row" "" '    if (!CGRectIsNull(row) && CGRectGetMinX(row) < CGRectGetMaxX(f)' '    if (0 && !CGRectIsNull(row) && CGRectGetMinX(row) < CGRectGetMaxX(f)'
mtf "the room not following a widget row's push" "" 'static double ML18RoomFor(CGRect f, CGFloat base) { return (double)(f.origin.y - base + f.size.height) + ML18_GAP; }' 'static double ML18RoomFor(CGRect f, CGFloat base) { (void)base; return (double)f.size.height + ML18_GAP; }'
mtf "the strip behind a view iPadOS adds later" "" '    if (lv.subviews.lastObject != strip) [lv bringSubviewToFront:strip];' ''
mtf "the strip without its side insets" "" '#define ML18_INSET 10.0' '#define ML18_INSET 0.0'
mtf "a sync inside the list's own layout pass" "" '    MLNotifHostSyncSoon("host18-seen");' '    MLNotifHostSync("host18-seen");'
mtf "the hooks in with a method's types not iPadOS's" "-DK_WRONG_TYPES=1" '    if (done || !ML18TypesOK()) return;' '    if (done) return;'
mtf "a missing method taken as there" "-DK_NO_UPDATE=1" '            if (!c || !class_getInstanceMethod(c, sel_registerName(kHookSigs_MLNotifHost18[i].sel))) there = NO;' '            if (!c) there = NO;'
mtf "15-17 given no host" "" '        case kMLNotifHostStack: return MLNotifHostStack();' '        case kMLNotifHostStack: return NULL;'
[ $rc = 0 ] && echo "test-locknotifhost: all pass" || echo "test-locknotifhost: FAILED"
exit $rc
