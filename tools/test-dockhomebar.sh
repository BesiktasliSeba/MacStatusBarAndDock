#!/bin/bash
# FEATURE: dock-home-bar
# Mac test of the home bar under the Dock's placement geometry (common/DockHomeBarRule.h, test-dockhomebar.m): fail-before when the header is
# absent, standalone compiles (C11, Objective-C ARC, C++17 with -Wall -Wextra -Werror), ASan + UBSan runtime checks, strict exit-1 made-to-fail
# header mutations, and purity / wiring / hygiene checks (the bar's view and clicks themselves: the device rows).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dockhomebar.XXXXXX"); trap 'rm -rf "$W"' EXIT
H=../common/DockHomeBarRule.h
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
[ -f "$H" ] || { echo "FAIL  $H is missing: the placement rule header is not written yet"; exit 1; }

# 1. Standalone compiles (C11, Objective-C ARC, C++17) and runtime harness under ASan + UBSan
printf '#include "DockHomeBarRule.h"\nint main(void) { return 0; }\n' > "$W/standalone.c"
if clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -I../common -fsyntax-only "$W/standalone.c" > "$W/c11.log" 2>&1; then
    echo "PASS  standalone compile: -std=c11 -Wall -Wextra -Werror"
else
    cat "$W/c11.log"; echo "FAIL  standalone compile: -std=c11 -Wall -Wextra -Werror"; fails=1
fi
printf '#import <Foundation/Foundation.h>\n#include "DockHomeBarRule.h"\nint main(void) { return 0; }\n' > "$W/standalone.m"
if clang -x objective-c -fobjc-arc -Wall -Wextra -Werror -I../common -fsyntax-only "$W/standalone.m" > "$W/objc.log" 2>&1; then
    echo "PASS  standalone compile: Objective-C ARC -Wall -Wextra -Werror"
else
    cat "$W/objc.log"; echo "FAIL  standalone compile: Objective-C ARC -Wall -Wextra -Werror"; fails=1
fi
printf '#include "DockHomeBarRule.h"\nint main() { return 0; }\n' > "$W/standalone.cpp"
if clang++ -std=c++17 -Wall -Wextra -Werror -I../common -fsyntax-only "$W/standalone.cpp" > "$W/cpp.log" 2>&1; then
    echo "PASS  standalone compile: C++17 -Wall -Wextra -Werror"
else
    cat "$W/cpp.log"; echo "FAIL  standalone compile: C++17 -Wall -Wextra -Werror"; fails=1
fi

CC="clang -x objective-c -fobjc-arc -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined -Wall -Wextra -Werror -I../common -framework CoreGraphics"
if $CC -o "$W/tdhb" test-dockhomebar.m > "$W/cc.log" 2>&1; then
    ASAN_OPTIONS=detect_leaks=0 "$W/tdhb" || fails=1
else
    cat "$W/cc.log"; echo "FAIL  test-dockhomebar.m did not build"; fails=1
fi

# 2. Made-to-fail copies: each breaks one rule of the header and must exit 1 with an explicit FAIL line (never a compile error or a crash)
mtf() {   # $1 name, $2 exact old text in the header, $3 new text
    local d="$W/m$((++mcount))" out rc
    mkdir -p "$d"
    if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); old=sys.argv[3]; new=sys.argv[4]; assert s.count(old)==1, "site once"; open(sys.argv[2],"w").write(s.replace(old,new))' "$H" "$d/DockHomeBarRule.h" "$2" "$3" 2>"$d/py.log"; then
        echo "FAIL  made-to-fail ($1): mutation site not found"; fails=1; return
    fi
    if ! $CC -DDOCKHOMEBAR_HEADER="\"$d/DockHomeBarRule.h\"" -o "$d/t" test-dockhomebar.m > "$d/cc.log" 2>&1; then
        cat "$d/cc.log"; echo "FAIL  made-to-fail ($1): did not build"; fails=1; return
    fi
    out=$(ASAN_OPTIONS=detect_leaks=0 "$d/t" 2>&1); rc=$?
    if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q '^FAIL'; then
        echo "PASS  made-to-fail ($1): caught (exit 1, FAIL line)"
    else
        echo "FAIL  made-to-fail ($1): not caught (exit $rc, no exit 1 with FAIL line)"; fails=1
    fi
}
mcount=0
mtf "default bar height drifts from measured 5.5 pt" \
    '#define kMSBDDockHomeBarHeight 5.5' \
    '#define kMSBDDockHomeBarHeight 5.0'
mtf "Floor Gap does not floor the Dock gap" \
    'if (policy == MSBDDockHomeBarFloorGap && gap < room) gap = room;' \
    'if (0 && policy == MSBDDockHomeBarFloorGap && gap < room) gap = room;'
mtf "Overlap also floors the Dock gap" \
    'if (policy == MSBDDockHomeBarFloorGap && gap < room) gap = room;' \
    'if (policy == MSBDDockHomeBarFloorGap && gap < room) gap = room; if (policy == MSBDDockHomeBarOverlap && gap < room) gap = room;'
mtf "small gap lets the bar leave its breathing room at the screen edge" \
    'if (top > cap) top = cap;' \
    'if (top > cap && 0) top = cap;'
mtf "side Dock uses the bottom gap formula" \
    'int side = MSBDDockSideFor(f.dockPosition, f.screen.width, f.screen.height);' \
    'int side = MSBDDockBottom;'
mtf "an external display gets a bar whose Home is the iPad's" \
    'f.ipadOwnBar || f.otherDisplay) return none;' \
    'f.ipadOwnBar) return none;'
mtf "the click area reaches over the Dock's icons" \
    'double y0 = fmax(CGRectGetMinY(hit), top), y1 = fmin(CGRectGetMaxY(hit), bottom);' \
    'double y0 = CGRectGetMinY(hit), y1 = fmin(CGRectGetMaxY(hit), bottom);'
mtf "a click above the Dock's lower edge counts" \
    'isfinite(bottom) && y >= top && y <= bottom; }' \
    'isfinite(bottom) && y <= bottom; }'
mtf "18: the margins leave the area over the Dock's icons" \
    'if (y0 < stripTop) *top = stripTop - CGRectGetMinY(bar);' \
    'if (0 && y0 < stripTop) *top = stripTop - CGRectGetMinY(bar);'
mtf "18: the margins change with every question" \
    'if (y1 > stripBottom) *bottom = CGRectGetMaxY(bar) - stripBottom;' \
    'static int turn = 0; if (y1 > stripBottom) *bottom = CGRectGetMaxY(bar) - stripBottom + (++turn % 2);'
mtf "a layout that never settles is answered for ever" \
    'if (!*stopped && ++*asked > kMSBDDockHomeBarAsksMax) *stopped = true;' \
    '++*asked;'
mtf "18: our own bar's pill counts as iPadOS's (the affordance view is met first)" \
    'for (int i = 0; i < count; i++) if (in[i] && !strcmp(in[i], kMSBDDockHomeBarClass)) return false;' \
    'if (count && in[0] && !strcmp(in[0], kMSBDDockHomeBarClass)) return false;'
mtf "coming and going is never too much" \
    'return ++*changes > 6;' \
    'return ++*changes > 600;'
mtf "the view lies over the Dock" \
    'return CGRectMake(bar.origin.x + bar.size.width / 2.0 - width / 2.0, bar.origin.y, width, bar.size.height + edgeSpacing);' \
    'return CGRectMake(bar.origin.x + bar.size.width / 2.0 - width / 2.0, bar.origin.y - 20.0, width, bar.size.height + edgeSpacing + 20.0);'
mtf "iPadOS's bar leaving with its app still counts" \
    'CGRectGetMinY(bar) >= screen.height - 2.0 * kMSBDDockHomeBarStockTop;' \
    'true;'
mtf "stock top off by one point" \
    '#define kMSBDDockHomeBarStockTop 13.0' \
    '#define kMSBDDockHomeBarStockTop 12.0'
mtf "switch off still places a bar" \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;' \
    'if (!f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;'
mtf "Home-button device still places a bar" \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;' \
    'if (!f.homeBarOn || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;'
mtf "our Dock off still places a bar" \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;' \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || f.ipadOwnBar || f.otherDisplay) return none;'
mtf "iPadOS's own bar state still places a bar" \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;' \
    'if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.otherDisplay) return none;'
mtf "NaN gap passes through the clamp" \
    'if (!isfinite(stored)) return kMSBDDockHomeBarGapDefault;' \
    'if (0) return kMSBDDockHomeBarGapDefault;'
mtf "negative-zero gap keeps its sign bit" \
    'if (stored <= 0.0) return 0.0;' \
    'if (stored < 0.0) return 0.0;'
mtf "gap above 40 is not clamped" \
    'if (stored > kMSBDDockHomeBarGapMax) return kMSBDDockHomeBarGapMax;' \
    'if (0 && stored > kMSBDDockHomeBarGapMax) return kMSBDDockHomeBarGapMax;'
mtf "bar width wider than screen is not refused" \
    'if (!isfinite(f.barWidth) || !(f.barWidth > 0.0) || f.barWidth > f.screen.width) return none;' \
    'if (!isfinite(f.barWidth) || !(f.barWidth > 0.0)) return none;'
mtf "screen shorter than room is not refused" \
    'if (room > kMSBDDockHomeBarGapMax || bottom < room) return none;' \
    'if (room > kMSBDDockHomeBarGapMax) return none;'
mtf "side Dock on tiny screen is not refused" \
    'if (bottom < kMSBDDockHomeBarStockTop || h > kMSBDDockHomeBarStockTop) return none;' \
    'if (0 && (bottom < kMSBDDockHomeBarStockTop || h > kMSBDDockHomeBarStockTop)) return none;'
mtf "overlap ignores the Dock's lower edge" \
    'if (top < dockBottom) {' \
    'if (0 && top < dockBottom) {'

# 3. Purity, wiring and hygiene checks
D=../dock/Dock.x B=../dock/DockHomeBar.m M=../statusbar/MSBDWindowMinimize.x HB=../macsettings/HomeBar.x
check "the rule is plain C with no host OS calls (no NSProcessInfo, CFPreferences, UIKit, objc, dispatch, mach, pthread)" \
  "! grep -Eq 'NSProcessInfo|CFPreferences|UIKit|objc_|dispatch_|mach_|pthread' $H"
check "every place that lays the Dock out by Gap to Screen Edge asks for the bar's room (2 in getMetrics, platterVerticalMargin)" \
  "[ \$(grep -c 'DMDockGapOf((UIView \*)self' $D) = 3 ] && ! grep -q 'CGRectGetMaxY(bounds) - gBottomGap' $D"
check "the Dock's layout places the bar, only on the iPad's own Dock, and says when the Dock part is off" \
  "grep -q 'DMDockHomeBarLaidOut((UIView \*)self, .*gTweakOn ? gBottomGap : -1.0);' $D"
check "DockHomeBar.m is built into the Dock part" "grep -q ' DockHomeBar.m' ../dock/Makefile"
check "the bar is SpringBoard's own view, not a drawing of ours" "grep -q 'objc_getClass(\"SBHomeGrabberView\")' $B && ! grep -Eq 'drawRect|CAShapeLayer|UIBezierPath' $B"
check "18: the click area is cut in SpringBoard's question for the margins; the area it keeps is never changed by us (22 Dec: SpringBoard stood still)" \
  "grep -q 'define DM_MARGINS \"standardHomeAffordanceHitTestRectOutsetsForHomeAffordanceInteraction:\"' $B && ! grep -Eq 'setHomeAffordanceHitTestRect|homeAffordanceInteractionHomeAffordanceHitTestRectDidChange' $B"
check "18: the bar takes clicks: SpringBoard's switch for it is on, only where it is as read (22 Dec: a click did nothing)" \
  "grep -q 'define DM_TAKESCLICKS \"setHomeAffordanceInteractionEnabled:\"' $B && grep -q 'DMHomeBarShape(gHomeBarBase, DM_TAKESCLICKS, \"v20@0:8B16\")).*sel_registerName(DM_TAKESCLICKS), YES);' $B"
check "every answer about the area goes through the one that stops" "[ \$(grep -c 'DMHomeBarStrip(self, ' $B) = 3 ] && [ \$(grep -c 'MSBDDockHomeBarMayAnswer' $B) = 1 ]"
check "a click is Home through MacStatusBar's MSBDDockHomeBarHome, declared in CrossPartAPI.h" \
  "grep -q 'dlsym(RTLD_DEFAULT, \"MSBDDockHomeBarHome\")' $B && grep -q 'EXPORT: MacStatusBarCore MSBDDockHomeBarHome main' ../common/CrossPartAPI.h"
check "that Home is the user's: the press is not marked as our own (no DMOwnHome, no DMMinimize)" \
  "sed -n '/^MSBD_EXPORT_USED int MSBDDockHomeBarHome/,/^}/p' $M | grep -q 'DMMinimizeBody();' && ! sed -n '/^MSBD_EXPORT_USED int MSBDDockHomeBarHome/,/^}/p' $M | grep -Eq 'DMOwnHome|DMMinimize\(\)'"
check "a click on iPadOS's own bar is heard by Home Minimizes Windows too" "grep -q 'DMHomeAwayRun(@\"a click on iPadOS.s home bar\"' $M && grep -q '    DMHomeAwayHookBarClick();' $M"
check "the switch's part leaves the bar under the Dock to the Dock (the rule above, one class name for both)" "grep -q 'return MSBDHomePillIsPads(in, n);' $HB && grep -q 'objc_allocateClassPair(base, kMSBDDockHomeBarClass, 0)' $B"
check "a new bar and the switch end the silence and the staying away" "[ \$(grep -c 'gHomeBarSilent = false;' $B) = 3 ] && grep -q 'gHomeBarSilent = false; gHomeBarChanges = 0; gHomeBarHeld = NO;' $B"
check "both parts name the same note" "grep -q 'postNotificationName:@\"MSBDPadHomeBar\"' $HB && grep -q 'kDMHomeBarPadBarNote @\"MSBDPadHomeBar\"' $B"
check "it moves with the shared springs, never a plain fade" "grep -q 'MSBAnimateSpring(kMSBDSpringCalm' $B && ! grep -Eq '\.alpha = |setAlpha' $B"
check "no em or en dash in the header, the test program or this script" \
  "! grep -Eq \$'\\xe2\\x80\\x94|\\xe2\\x80\\x93' $H test-dockhomebar.m test-dockhomebar.sh"
check "the test script is executable" "[ -x test-dockhomebar.sh ]"

[ $fails = 0 ] && echo "test-dockhomebar: all checks pass" || { echo "test-dockhomebar: checks FAILED"; exit 1; }
