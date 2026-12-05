#!/bin/bash
# test-lockscreenrow.sh -- Mac test for the Mac Lock Screen own Settings row and page (1.8.9.5):
#  1. Pure logic + plist + icon + search/link checks (test-lockscreenrow.m, compiled with -Werror and ASan/UBSan);
#  2. Source wiring checks across StatusBarSettingsRow.x, MSBMacLockScreenController.m, MSBRootListController.m, MacSettings.x, TweakSpotlight.h;
#  3. Made-to-fail mutation copies: every broken copy must fail.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rc=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }

ML=../common/MainListRows.h
SR=../common/SettingsRoot.h
OP=../common/OwnPageRows.h
SB_RES=../statusbar/macstatusbarprefs/Resources
DK_RES=../dock/dockmagnificationprefs/Resources

build_test() {
    local ml="$1" sr="$2" op="$3" out="$4" san="$5"
    xcrun clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -I../common $san \
        -DMAINLIST_HEADER="\"$ml\"" -DSETTINGSROOT_HEADER="\"$sr\"" -DOWNPAGEROWS_HEADER="\"$op\"" \
        -framework Foundation -framework CoreGraphics -framework ImageIO \
        test-lockscreenrow.m -o "$out"
}

build_test "$ML" "$SR" "$OP" "$W/t" "-fsanitize=address,undefined"
"$W/t" "$SB_RES" "$DK_RES" || rc=1

# ---- Source wiring checks ----
SBR=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x
MLC=../statusbar/macstatusbarprefs/MSBMacLockScreenController.m
RLC=../statusbar/macstatusbarprefs/MSBRootListController.m
MSX=../macsettings/MacSettings.x
TSP=../common/TweakSpotlight.h

check "StatusBarSettingsRow.x: inserts Lock Screen (MAC_LOCK_SCREEN) via MSBDMLLockScreenAnchor on 15-17 and General18 on 18, exports MSBDLockScreenRowListed" \
    "grep -q 'preferenceSpecifierNamed:@\"Lock Screen\"' $SBR && grep -q 'MSBDMLLockScreenAnchor' $SBR && grep -q 'InsertLockScreenRow18' $SBR && grep -q 'MSBDLockScreenRowListed' $SBR"
check "MSBMacLockScreenController.m: overrides -bundle, keeps Hide Status Bar & Skip Lock usable when Mac Lock Screen is off, carries Lynx footer note and line/gate notes" \
    "grep -q -- '- (NSBundle \\*)bundle' $MLC && grep -q 'mlsSubRow' $MLC && grep -q 'kMSBDDupLockStatusBar' $MLC && grep -q 'MSBDLineEnabled(@\"MacStatusBar\")' $MLC && grep -q 'MSBDGateWanted()' $MLC"
check "MSBRootListController.m: shows fallback Lock Screen (MAC_LOCK_SCREEN) link only when !MSBLockScreenRowListed()" \
    "grep -q '!MSBLockScreenRowListed()' $RLC && grep -q 'LOCK_LINK_GROUP' $RLC && grep -q 'preferenceSpecifierNamed:@\"Lock Screen\"' $RLC"
check "MacSettings.x & TweakSpotlight.h: General18 after-list and Spotlight own-pages config include MAC_LOCK_SCREEN titled Lock Screen" \
    "grep -q 'MAC_LOCK_SCREEN' $MSX && grep -q '@\"id\": @\"MAC_LOCK_SCREEN\", @\"title\": @\"Lock Screen\"' $TSP && grep -q '@\"icon\": @\"lockscreen\"' $TSP"

# ---- Made-to-fail mutation copies ----
echo "== made-to-fail copies"
mut() {
    local name="$1" kind="$2" old="$3" new="$4"
    rm -rf "$W/m"; mkdir -p "$W/m"
    cp "$ML" "$W/m/MainListRows.h"
    cp "$SR" "$W/m/SettingsRoot.h"
    cp "$OP" "$W/m/OwnPageRows.h"
    cp -R "$SB_RES" "$W/m/sbres"
    local target="$W/m/$kind"
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1, "missing target"; open(sys.argv[1],"w").write(s.replace(sys.argv[2], sys.argv[3], 1))' "$target" "$old" "$new"
    build_test "$W/m/MainListRows.h" "$W/m/SettingsRoot.h" "$W/m/OwnPageRows.h" "$W/m/t" ""
    if "$W/m/t" "$W/m/sbres" "$DK_RES" > "$W/m/out" 2>&1; then
        echo "FAIL  made to fail ($name): test still passed"
        rc=1
    else
        echo "PASS  made to fail ($name): caught ($(grep -c '^FAIL' "$W/m/out") failure(s))"
    fi
}

mut "row placed below Home Screen instead of directly above it" "MainListRows.h" \
    "if (i != NSNotFound) return i;" "if (i != NSNotFound) return i + 1;"
mut "missing idempotency check on MAC_LOCK_SCREEN" "MainListRows.h" \
    'if (MSBDMLIndexOf(ids, @"MAC_LOCK_SCREEN", NO) != NSNotFound) return NSNotFound;' ""
mut "OwnPageRows forgets MAC_LOCK_SCREEN when MacStatusBar is off" "OwnPageRows.h" \
    "if (desk || lock) return YES;" "if (desk) return YES;"
mut "SettingsRoot drops iPadOS 18 General routing for MAC_LOCK_SCREEN" "SettingsRoot.h" \
    '@[@"MAC_LOCK_SCREEN", @"MAC_LOCK_SCREEN"]' '@[@"MAC_LOCK_SCREEN_OFF", @"MAC_LOCK_SCREEN_OFF"]'
mut "MacLockScreen.plist loses hideStatusBar notification" "sbres/MacLockScreen.plist" \
    "<string>com.besiktasliseba.maclockstatusbar/prefsChanged</string>" "<string>wrong</string>"
mut "MacLockScreen.plist reverts page title from Lock Screen" "sbres/MacLockScreen.plist" \
    "<key>title</key>
	<string>Lock Screen</string>" "<key>title</key>
	<string>Wrong Title</string>"

mut "MacLockScreen.plist brings the held Group Notifications by App row back (1.8.9.5 hold)" "sbres/MacLockScreen.plist" \
    "<string>Mac-Style Cards</string>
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
mut "MacLockScreen.plist brings the held grouping footer words back (1.8.9.5 hold)" "sbres/MacLockScreen.plist" \
    "in iPadOS's own places.</string>" "in iPadOS's own places. Group Notifications by App shows each app's icon with its count.</string>"

[ $rc = 0 ] && echo "test-lockscreenrow: all pass" || { echo "test-lockscreenrow: FAILED"; exit 1; }
