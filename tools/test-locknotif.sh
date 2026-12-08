#!/bin/bash
# test-locknotif.sh -- Headless Mac logic, ASan/UBSan, wiring, and made-to-fail mutation tests for grouped Lock Screen notifications (Group Notifications by App; held in 1.8.9.5, shown again in 1.8.9.6).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotif.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/MacLockNotifModel.h
K0=../common/MacLockNotifHostKind.h   # (F50R, 1.8.9.6: the host per iPadOS and the host-dead rule, included by the model)
rc=0

build_and_run() {   # $5: the host-kind header (default K0)
    local R=$1 d=$2 flags=$3 q=$4 K=${5:-$K0}
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/MacLockNotifModel.h" || return 99
    cp "$K" "$d/common/MacLockNotifHostKind.h" || return 99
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
    # 1.8.9.6: Group Notifications by App shown again on every iPadOS it supports (MLS_GROUP_NOTIFS_SHIPPED 1; held in 1.8.9.5): its row in
    # MacLockScreen.plist (off by default, its own domain and notification), the footer words about it, the constant 1 and the stored value read
    # through it. Should it be held again, the constant goes back to 0 and the row and footer words leave the plist (1.8.9.5's hold).
    shipped_ok() {   # $1 MacLockScreen.plist, $2 MacLockScreen.h; 0 = shown as written
        plutil -convert json -o - "$1" | python3 -I -c '
import json, sys
items = json.load(sys.stdin)["items"]
by_id = {x["id"]: x for x in items if "id" in x}
row = by_id.get("MLS_GROUP_NOTIFS")
assert row is not None, "MLS_GROUP_NOTIFS missing"
assert row.get("key") == "groupNotifications"
assert row.get("defaults") == "com.besiktasliseba.maclockscreen"
assert row.get("default") is False, "default must be OFF"
assert row.get("label") == "Group Notifications by App"
assert row.get("PostNotification") == "com.besiktasliseba.maclockscreen/prefsChanged"
ft = str(by_id.get("MLS_CARDS_GROUP", {}).get("footerText", ""))
assert "Group Notifications by App" in ft and "\u2014" not in ft
' 2>/dev/null || return 1
        grep -q '^#define MLS_GROUP_NOTIFS_SHIPPED 1$' "$2" && \
        grep -q 's.groupNotifications = MLS_GROUP_NOTIFS_SHIPPED && MLBoolOr(d\[@"groupNotifications"\], NO);' "$2"
    }
    PL=../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist
    host_ok() {   # $1 MacLockScreen.x, $2 MacLockNotifHostStack.x, $3 MacLockNotifHost18.m, $4 macsettings/Makefile; 0 = wired as written
        grep -q -F '    gNotifHost = MLNotifHostForOS(gOS);' "$1" && \
        grep -q -F 'case kMLPartGroupNotifs: %init(MLGroupNotifs); gNotifHost->install(); break;' "$1" && \
        grep -q -F 'f.hostAlive = (f.stripMounted && !MLNotifDebugHostDead() && gNotifHost->alive(gNotifStrip));' "$1" && \
        grep -q -F 'f.stripMounted = (gNotifStrip != nil && gNotifHost != NULL && gNotifHost->mounted(gNotifStrip));' "$1" && \
        grep -q -F '    gInstallWhy[kMLPartGroupNotifs] = kMLWhyHost;' "$1" && \
        ! grep -q '^%hook CSNotificationAdjunctListViewController$' "$1" && \
        ! grep -q '"CSNotificationAdjunctListViewController", "isPresentingContent"' "$1" && \
        grep -q '^%group MLNotifHostStack$' "$2" && grep -q '^%hook CSNotificationAdjunctListViewController$' "$2" && \
        grep -q -F '    if (done || !ML_STACK_TYPES_OK()) return;' "$2" && \
        grep -q -F '    if (done || !ML18TypesOK()) return;' "$3" && \
        grep -q -F 'MSHookMessageEx(objc_getClass("CSCombinedListViewController"), sel_registerName("_listViewDefaultContentInsets"), (IMP)h18Insets, (IMP *)&o18Insets);' "$3" && \
        grep -q -F '    if (!g18Seen || g18SeenIn != lv) return NO;' "$3" && \
        grep -q -F '"18", NO, ML18Available,' "$3" && \
        ! grep -q -E '^%(hook|group|init)' "$3" && \
        grep -q '^MacLockScreen_FILES = MacLockScreen.x MacLockNotifHostStack.x MacLockNotifHost18.m$' "$4"
    }
    if shipped_ok "$PL" ../common/MacLockScreen.h; then
        echo "PASS  1.8.9.6: the Group Notifications by App row (default OFF) and its footer words in MacLockScreen.plist, MLS_GROUP_NOTIFS_SHIPPED 1 gates the stored value"
    else
        echo "FAIL  1.8.9.6: the Group Notifications by App row, its footer words or the constant / its gate"
        rc=1
    fi
    smtf() {   # $1 name, $2 file (plist | header), $3 old, $4 new: the copy must NOT pass shipped_ok
        local d="$W/h$((++hk))"; mkdir -p "$d"; cp "$PL" "$d/p.plist"; cp ../common/MacLockScreen.h "$d/h.h"
        local t="$d/p.plist"; [ "$2" = header ] && t="$d/h.h"
        python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) == 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3]))' "$t" "$3" "$4" \
            || { echo "FAIL  shown made to fail ($1): the line to change is gone"; rc=1; return; }
        if shipped_ok "$d/p.plist" "$d/h.h"; then echo "FAIL  shown made to fail ($1): not caught"; rc=1; else echo "PASS  shown made to fail ($1): caught"; fi
    }
    hk=0
    smtf "the row gone" plist "<string>MLS_GROUP_NOTIFS</string>" "<string>MLS_GROUP_NOTIFS_GONE</string>"
    smtf "the footer words gone" plist " Group Notifications by App shows each app's icon with its count;" ""
    smtf "held again" header "#define MLS_GROUP_NOTIFS_SHIPPED 1" "#define MLS_GROUP_NOTIFS_SHIPPED 0"
    smtf "a stored YES read past the constant" header "s.groupNotifications = MLS_GROUP_NOTIFS_SHIPPED && MLBoolOr(" "s.groupNotifications = MLBoolOr("
    if grep -q 'kHookSigs_MLGroupNotifs' ../macsettings/MacLockScreen.x && \
       grep -q 'MLNotifCanWithholdFromList' ../macsettings/MacLockScreen.x && \
       grep -q 'MLNotifFailOpenRestore' ../macsettings/MacLockScreen.x && \
       grep -q 'CSNotificationDispatcher' ../macsettings/MacLockScreen.x && \
       grep -q 'popoverPresentationController' ../macsettings/MacLockScreen.x && \
       grep -q 'insertNotificationRequest:|removeNotificationRequest:|modifyNotificationRequest:' ../common/MacLockCoexist.h; then
        echo "PASS  MacLockScreen.x & MacLockCoexist.h (inert while held): fail-open restore, iPad popover clear, selective coexist watch wired"
    else
        echo "FAIL  MacLockScreen.x or MacLockCoexist.h: missing grouped notifications root-cause/fail-open wiring"
        rc=1
    fi
    # F50R: the strip's place is one host per iPadOS (macsettings/MacLockNotifHost.h), picked once from the version: 15-17 the adjunct stack
    # with 1.8.9.5's hooks (their own group, in their own file), 18 the notification list's own view (1.8.9.7: two MSHookMessageEx hooks behind
    # their check, alive only once seen, not a list item); the facts read the host (mounted, alive); a host never alive for whole appearances
    # stands the part down; both hosts are built into the one dylib.
    if host_ok ../macsettings/MacLockScreen.x ../macsettings/MacLockNotifHostStack.x ../macsettings/MacLockNotifHost18.m ../macsettings/Makefile; then
        echo "PASS  F50R hosts: picked per iPadOS once, 15-17 the adjunct stack's own hook group, 18 the list's own view (hooks behind their check, alive only once seen), facts and the host-dead stand-down read from the host, both built in"
    else
        echo "FAIL  F50R hosts: the host pick, a host's wiring, the facts' host reads, the host-dead stand-down or the build line"
        rc=1
    fi
    hk2=0
    host_mtf() {   # $1 name, $2 which (mls|stack|h18|make), $3 old, $4 new: the copy must NOT pass host_ok
        local d="$W/hh$((++hk2))"; mkdir -p "$d"
        cp ../macsettings/MacLockScreen.x "$d/mls.x"; cp ../macsettings/MacLockNotifHostStack.x "$d/stack.x"; cp ../macsettings/MacLockNotifHost18.m "$d/h18.m"; cp ../macsettings/Makefile "$d/Makefile"
        local t; case $2 in mls) t="$d/mls.x";; stack) t="$d/stack.x";; h18) t="$d/h18.m";; make) t="$d/Makefile";; esac
        python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) == 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3]))' "$t" "$3" "$4" \
            || { echo "FAIL  hosts made to fail ($1): the line to change is gone"; rc=1; return; }
        if host_ok "$d/mls.x" "$d/stack.x" "$d/h18.m" "$d/Makefile"; then echo "FAIL  hosts made to fail ($1): not caught"; rc=1; else echo "PASS  hosts made to fail ($1): caught"; fi
    }
    host_mtf "the 15-17 hooks back in the shared group" mls '%group MLGroupNotifs
' '%group MLGroupNotifs
%hook CSNotificationAdjunctListViewController
- (BOOL)isPresentingContent { return YES; }
%end
'
    host_mtf "the host never picked" mls '    gNotifHost = MLNotifHostForOS(gOS);' '    gNotifHost = NULL;'
    host_mtf "the host's hooks never installed" mls 'case kMLPartGroupNotifs: %init(MLGroupNotifs); gNotifHost->install(); break;' 'case kMLPartGroupNotifs: %init(MLGroupNotifs); break;'
    host_mtf "the facts not asking the host if it is alive" mls 'f.hostAlive = (f.stripMounted && !MLNotifDebugHostDead() && gNotifHost->alive(gNotifStrip));' 'f.hostAlive = f.stripMounted;'
    host_mtf "a dead host never standing down" mls '    gInstallWhy[kMLPartGroupNotifs] = kMLWhyHost;' '    (void)0;'
    host_mtf "the stack host's group not checked for its types" stack '    if (done || !ML_STACK_TYPES_OK()) return;' '    if (done) return;'
    host_mtf "18's hooks in without their check" h18 '    if (done || !ML18TypesOK()) return;' '    if (done) return;'
    host_mtf "18's list never given its room (the insets hook gone)" h18 'MSHookMessageEx(objc_getClass("CSCombinedListViewController"), sel_registerName("_listViewDefaultContentInsets"), (IMP)h18Insets, (IMP *)&o18Insets);' ''
    host_mtf "18's strip alive before it was seen (fail-open)" h18 '    if (!g18Seen || g18SeenIn != lv) return NO;' ''
    host_mtf "18's strip taken for a list item (alive out of every window)" h18 '"18", NO, ML18Available,' '"18", YES, ML18Available,'
    host_mtf "18's host not built" make 'MacLockScreen_FILES = MacLockScreen.x MacLockNotifHostStack.x MacLockNotifHost18.m' 'MacLockScreen_FILES = MacLockScreen.x MacLockNotifHostStack.x'

    # The look as Axon's on iPadOS 15.6.1 (3 Dec): SpringBoard's own icon image (Clock's drawn face), the pill from MLNotifBadgePillRGB,
    # the sheet presented as Axon's (no place named; else the list's view without UIKit's arrow), the hidden section header given no
    # space as Axon gives it (older groups' cards right under the strip), "No Older Notifications" hidden by its label
    if grep -q 'NSSelectorFromString(@"iconImageWithInfo:")' ../common/MacLockNotifView.h && \
       grep -q 'MLNotifIconImageInfo info = { CGSizeMake(60.0, 60.0), 2.0, 0.0 };' ../common/MacLockNotifView.h && \
       grep -q 'MLNotifBadgePillRGB(px, rgb);' ../common/MacLockNotifView.h && \
       ! grep -q 'invA' ../common/MacLockNotifView.h && \
       grep -q -F 'BOOL onList = (hostPresenter != nil && presenter == hostPresenter && presenter.isViewLoaded && presenter.view.window);' ../macsettings/MacLockScreen.x && \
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
mtf "allowing withholding when the host does not have the strip alive" 's/&& f\.hostAlive//'
# (F50R, 1.8.9.6: the host per iPadOS and the host-dead rule, common/MacLockNotifHostKind.h)
mtfk() {
    local d="$W/k$((++kk))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$K0" > "$d/MacLockNotifHostKind.h"
    if cmp -s "$d/MacLockNotifHostKind.h" "$K0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$R0" "$d/w" "-O2" "q" "$d/MacLockNotifHostKind.h"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
kk=0
mtfk "iPadOS 18 given the 15-17 stack host again (1.8.9.5's never-shown strip)" 's/if \(major >= 15 && major <= 17\)/if (major >= 15 \&\& major <= 18)/'
mtfk "an unknown iPadOS given a host" 's/    return kMLNotifHostNone;\n/    return kMLNotifHost18;\n/'
mtfk "iPadOS 18 left without a host (1.8.9.6's rule)" 's/    if \(major == 18\) return kMLNotifHost18;\n//'
mtfk "every iPadOS from 18 on given the 18 host (not seen there)" 's/if \(major == 18\)/if (major >= 18)/'
mtfk "the Settings row offered where no host is" 's/MLNotifHostKindForOS\(\(int\)major\) != kMLNotifHostNone;/MLNotifHostKindForOS((int)major) != kMLNotifHostStack + 9;/'
mtfk "standing down after one dead appearance" 's/#define MLS_NOTIF_HOST_DEAD_LIMIT 2/#define MLS_NOTIF_HOST_DEAD_LIMIT 1/'
mtfk "a short appearance counted as dead" 's/ \|\| !\(shownSeconds >= MLS_NOTIF_HOST_MIN_SHOWN\)//'
mtfk "an alive appearance not starting the count again" 's/return aliveThisAppearance \? 0 : dead \+ 1;/return aliveThisAppearance ? dead : dead + 1;/'
mtfk "an appearance with nothing to group counted" 's/!mountedThisAppearance \|\| !hadGroups \|\|/!mountedThisAppearance ||/'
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
