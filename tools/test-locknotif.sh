#!/bin/bash
# test-locknotif.sh -- Headless Mac logic, ASan/UBSan, wiring, and made-to-fail mutation tests for grouped Lock Screen notifications (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotif.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/MacLockNotifModel.h
rc=0

build_and_run() {
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/MacLockNotifModel.h" || return 99
    cp test-locknotif.m "$d/tools/test-locknotif.m" || return 99
    clang -fobjc-arc -Wall -Werror $flags -framework Foundation -o "$d/t" "$d/tools/test-locknotif.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

if [ -f ../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist ]; then
    echo "-- 3. Wiring check"
    if plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist | python3 -I -c '
import json, sys
items = json.load(sys.stdin)["items"]
by_key = {x["key"]: x for x in items if "key" in x}
assert "groupNotifications" not in by_key
assert all("Group Notifications" not in str(x.get("footerText", "")) for x in items)
'; then
        echo "PASS  MacLockScreen.plist: 1.8.9.2 hold: no Group Notifications by App row and no footer words about it (back in 1.8.9.3)"
    else
        echo "FAIL  MacLockScreen.plist: Group Notifications by App row or footer still shown while grouping is held"
        rc=1
    fi
    if grep -q '^#define MLS_GROUP_NOTIFS_SHIPPED 0$' ../common/MacLockScreen.h && \
       grep -q 's.groupNotifications = MLS_GROUP_NOTIFS_SHIPPED && MLBoolOr' ../common/MacLockScreen.h; then
        echo "PASS  MacLockScreen.h: grouping held by MLS_GROUP_NOTIFS_SHIPPED 0 (a stored YES reads as off)"
    else
        echo "FAIL  MacLockScreen.h: grouping hold constant or its gate missing"
        rc=1
    fi
    if grep -q '@"listModel"' ../macsettings/MacLockScreen.x && \
       grep -q 'CSNotificationDispatcher' ../macsettings/MacLockScreen.x && \
       grep -q 'MLNotifPackCellTranslations' ../macsettings/MacLockScreen.x && \
       grep -q 'if (onMainPage && gNotifShiftedCells.count) MLNotifResetCellShifts();' ../macsettings/MacLockScreen.x && \
       grep -q 'gNotifLastStripSig' ../macsettings/MacLockScreen.x; then
        echo "PASS  MacLockScreen.x: iPadOS 18 listModel, CSNotificationDispatcher clear, onMainPage shift-reset guard, cell packing, and renderSignature gating wired"
    else
        echo "FAIL  MacLockScreen.x: missing grouping review fixes"
        rc=1
    fi
fi

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/MacLockNotifModel.h"
    if cmp -s "$d/MacLockNotifModel.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$d/MacLockNotifModel.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf "skipping auto-collapse when selected section empties" 's/\[self autoCollapseIfEmpty\];//g'
mtf "omitting Now Playing / Live Activity exemption in MLNotifShouldHideCell" 's/if \(MLNotifIsExemptAdjunctOrActivity\(className \?: \@"", cellSectionID \?: \@""\)\) return NO;//'
mtf "forgetting to collapse open group on CoverSheet sleep" 's/_selectedSection = nil;/\/\/ kept open/'
mtf "leaving hidden-cell vertical gaps when packing expanded notification cells (BLOCKER-6)" 's/outDY\[i\] = round\(yCursor - cellOriginY\[i\]\);/outDY[i] = (yCursor ? 0.0 : 0.0);/'
mtf "omitting selectedSection from renderSignature" 's/_selectedSection \?: \@""/\@""/'
mtf "omitting 4.0 s tombstone check on upsertRequestID" 's/if \(\[self isRequestSuppressed:reqID sectionID:sectionID requestTimestamp:ts now:now\]\) return;//'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-locknotif" || echo "FAILED: test-locknotif"
exit "$rc"
