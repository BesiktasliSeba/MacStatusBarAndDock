#!/bin/bash
# test-locknotif.sh -- Headless Mac logic, ASan/UBSan, wiring, and made-to-fail mutation tests for grouped Lock Screen notifications (Group Notifications by App; held in 1.8.9.5).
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
    # 1.8.9.5 HOLD (an item ships only when proven on every iPadOS): Group Notifications by App is off and hidden on every iPadOS by
    # MLS_GROUP_NOTIFS_SHIPPED 0, as in 1.8.9.2: no row and no footer words about it in MacLockScreen.plist (so none in the Settings search),
    # the constant 0 and the stored value read through it (a stored YES reads as off, so the part and its hooks never go in). The feature's own
    # code (this model, the strip, the secondary click) stays in the tree, inert, and is still checked below.
    hold_ok() {   # $1 MacLockScreen.plist, $2 MacLockScreen.h; 0 = held as written
        plutil -convert json -o - "$1" | python3 -I -c '
import json, sys
items = json.load(sys.stdin)["items"]
assert all(x.get("id") != "MLS_GROUP_NOTIFS" for x in items), "MLS_GROUP_NOTIFS row present"
assert all(x.get("key") != "groupNotifications" for x in items), "groupNotifications row present"
assert all("Group Notifications" not in str(x.get("footerText", "")) + str(x.get("label", "")) for x in items), "footer or label words present"
' 2>/dev/null || return 1
        grep -q '^#define MLS_GROUP_NOTIFS_SHIPPED 0$' "$2" && \
        grep -q 's.groupNotifications = MLS_GROUP_NOTIFS_SHIPPED && MLBoolOr' "$2"
    }
    PL=../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist
    if hold_ok "$PL" ../common/MacLockScreen.h; then
        echo "PASS  1.8.9.5 hold: no Group Notifications by App row or footer words in MacLockScreen.plist, MLS_GROUP_NOTIFS_SHIPPED 0 gates the stored value"
    else
        echo "FAIL  1.8.9.5 hold: the Group Notifications by App row, its footer words or the hold constant / its gate"
        rc=1
    fi
    hmtf() {   # $1 name, $2 file (plist | header), $3 old, $4 new: the copy must NOT pass hold_ok
        local d="$W/h$((++hk))"; mkdir -p "$d"; cp "$PL" "$d/p.plist"; cp ../common/MacLockScreen.h "$d/h.h"
        local t="$d/p.plist"; [ "$2" = header ] && t="$d/h.h"
        python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) == 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3]))' "$t" "$3" "$4" \
            || { echo "FAIL  hold made to fail ($1): the line to change is gone"; rc=1; return; }
        if hold_ok "$d/p.plist" "$d/h.h"; then echo "FAIL  hold made to fail ($1): not caught"; rc=1; else echo "PASS  hold made to fail ($1): caught"; fi
    }
    hk=0
    hmtf "the row back" plist "<string>Mac-Style Cards</string>
		</dict>" "<string>Mac-Style Cards</string>
		</dict>
		<dict>
			<key>cell</key>
			<string>PSSwitchCell</string>
			<key>defaults</key>
			<string>com.besiktasliseba.maclockscreen</string>
			<key>id</key>
			<string>MLS_GROUP_NOTIFS</string>
			<key>key</key>
			<string>groupNotifications</string>
			<key>label</key>
			<string>Group Notifications by App</string>
		</dict>"
    hmtf "the footer words back" plist "in iPadOS's own places.</string>" "in iPadOS's own places. Group Notifications by App shows each app's icon with its count.</string>"
    hmtf "shipped again" header "#define MLS_GROUP_NOTIFS_SHIPPED 0" "#define MLS_GROUP_NOTIFS_SHIPPED 1"
    hmtf "a stored YES read past the constant" header "s.groupNotifications = MLS_GROUP_NOTIFS_SHIPPED && MLBoolOr(" "s.groupNotifications = MLBoolOr("
    if grep -q 'kHookSigs_MLGroupNotifs' ../macsettings/MacLockScreen.x && \
       grep -q 'MLNotifCanWithholdFromList' ../macsettings/MacLockScreen.x && \
       grep -q 'MLNotifFailOpenRestore' ../macsettings/MacLockScreen.x && \
       grep -q 'CSNotificationAdjunctListViewController' ../macsettings/MacLockScreen.x && \
       grep -q 'CSNotificationDispatcher' ../macsettings/MacLockScreen.x && \
       grep -q 'popoverPresentationController' ../macsettings/MacLockScreen.x && \
       grep -q 'insertNotificationRequest:|removeNotificationRequest:|modifyNotificationRequest:' ../common/MacLockCoexist.h; then
        echo "PASS  MacLockScreen.x & MacLockCoexist.h (inert while held): adjunct host, fail-open restore, iPad popover clear, selective coexist watch wired"
    else
        echo "FAIL  MacLockScreen.x or MacLockCoexist.h: missing grouped notifications root-cause/fail-open wiring"
        rc=1
    fi
    # The look as Axon's on iPadOS 15.6.1 (3 Dec): SpringBoard's own icon image (Clock's drawn face), the pill from MLNotifBadgePillRGB,
    # the sheet presented as Axon's (no place named; else the list's view without UIKit's arrow), the hidden section header given no
    # space as Axon gives it (older groups' cards right under the strip), "No Older Notifications" hidden by its label
    if grep -q 'NSSelectorFromString(@"iconImageWithInfo:")' ../common/MacLockNotifView.h && \
       grep -q 'MLNotifIconImageInfo info = { CGSizeMake(60.0, 60.0), 2.0, 0.0 };' ../common/MacLockNotifView.h && \
       grep -q 'MLNotifBadgePillRGB(px, rgb);' ../common/MacLockNotifView.h && \
       ! grep -q 'invA' ../common/MacLockNotifView.h && \
       grep -q -F 'BOOL onList = (presenter == gNotifAdjunctVC && presenter.isViewLoaded && presenter.view.window);' ../macsettings/MacLockScreen.x && \
       grep -q -F 'if (onList && [pop respondsToSelector:softAssert]) {' ../macsettings/MacLockScreen.x && \
       grep -q -F 'UIView *anchor = onList ? presenter.view : sourceView;' ../macsettings/MacLockScreen.x && \
       grep -q 'pop.sourceRect = anchor.bounds;' ../macsettings/MacLockScreen.x && \
       grep -q -F 'if (onList && [pop respondsToSelector:hideArrow]) ((void (*)(id, SEL, BOOL))objc_msgSend)(pop, hideArrow, YES);' ../macsettings/MacLockScreen.x && \
       grep -q -F 'return (hc && [hv isKindOfClass:hc] && MLNotifCanOwnListForSection(nil)) ? 0.0 : h;' ../macsettings/MacLockScreen.x && \
       grep -q 'class_getInstanceVariable(objc_getClass("NCNotificationListSectionRevealHintView"), "_revealHintTitle")' ../macsettings/MacLockScreen.x && \
       grep -q '\[gNotifHiddenChrome addObject:label\];' ../macsettings/MacLockScreen.x && \
       grep -q -F 'for (UIView *h in [gNotifRevealHints allObjects]) MLNotifHideRevealHint(h, "sync");' ../macsettings/MacLockScreen.x && \
       grep -q -F 'MLNotifHideRevealHint((UIView *)self, "layout");' ../macsettings/MacLockScreen.x; then
        echo "PASS  the look as Axon's: SpringBoard's icon image, the premultiplied pill, the sheet placed as Axon's (no place named, no arrow), the hidden section header without its space, the history hint and its label hidden at layout and at each owning sync"
    else
        echo "FAIL  the look as Axon's: icon image / pill / sheet place / section header space / history hint label site missing"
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
mtf "withholding full-screen alarms" 's/if \(!hasReqID \|\| !hasSecID \|\| requestsFullScreen\) return NO;/if (!hasReqID || !hasSecID) return NO;/'
mtf "forgetting to collapse open group on CoverSheet sleep" 's/_selectedSection = nil;/\/\/ kept open/'
mtf "breaking centered horizontal strip inset" 's/return floor\(\(stripWidth - contentW\) \* 0\.5\);/return 0.0;/'
mtf "unpremultiplying the pill colour again (lighter than Axon's)" 's/rgb\[0\] = px\[0\];/rgb[0] = (uint8_t)(px[3] ? (px[0] * 255 \/ px[3] > 255 ? 255 : px[0] * 255 \/ px[3]) : 0);/'
mtf "dark pill text on light pills again (Axon's is always white)" 's/\(void\)r; \(void\)g; \(void\)b;\n    return NO;/return 0.299 * r + 0.587 * g + 0.114 * b > 215.0;/'
mtf "omitting selectedSection from renderSignature" 's/_selectedSection \?: \@""/\@""/'
mtf "omitting 4.0 s tombstone check on upsertRequestID" 's/if \(\[self isRequestSuppressed:reqID sectionID:sectionID requestTimestamp:ts now:now\]\) return;//'
mtf "allowing withholding when strip is unmounted (fail-closed bug)" 's/&& f\.stripMounted//'
mtf "allowing withholding when debug fault is injected (fail-open broken)" 's/&& !f\.faultInjected//'
mtf "allowing withholding when strip bounds are zero/collapsed" 's/&& f\.stripWidth >= MLS_NOTIF_CELL_W//'
# (1.8.9.5: which input opens a group's options sheet)
mtf "a primary click taking the options sheet (any button)" 's/!\(buttons & MLS_NOTIF_BUTTON_SECONDARY\) \|\| !down/!buttons || !down/'
mtf "a finger's press taking the options sheet (no button check)" 's/ \|\| !\(buttons & MLS_NOTIF_BUTTON_SECONDARY\)//'
mtf "a second sheet for the same secondary click (taken every ask)" 's/\n    \*taken = 1;\n/\n/'
mtf "a secondary press that is over still taking the sheet" 's/ \|\| !down \|\| !onGroup\) return 0;/ || !onGroup) return 0;/'
mtf "a secondary press on another group taking the sheet" 's/ \|\| !down \|\| !onGroup\) return 0;/ || !down) return 0;/'
mtf "a secondary click's release opening or closing the group" 's/return !\(buttons & MLS_NOTIF_BUTTON_SECONDARY\); \}/return 1; }/'
mtf "a primary click's release no longer opening the group" 's/return !\(buttons & MLS_NOTIF_BUTTON_SECONDARY\); \}/return !buttons; }/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-locknotif" || echo "FAILED: test-locknotif"
exit "$rc"
