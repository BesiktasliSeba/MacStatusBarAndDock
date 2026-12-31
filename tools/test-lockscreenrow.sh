#!/bin/bash
# test-lockscreenrow.sh -- Mac test for the Mac Lock Screen own Settings row and page (1.8.9.5):
#  1. Pure logic + plist + icon + search/link checks (test-lockscreenrow.m, compiled with -Werror and ASan/UBSan);
#  2. Source wiring checks across StatusBarSettingsRow.x, MSBMacLockScreenController.m, MSBRootListController.m, MacSettings.x, TweakSpotlight.h;
#  3. Made-to-fail mutation copies: every broken copy must fail.
#  4. 1.8.9.6: the PNGs are exactly tools/settings-icons.py's output (the charcoal Lock Screen tile) and broken generator copies fail.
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
    "grep -q 'preferenceSpecifierNamed:TX(@\"Lock Screen\")' $SBR && grep -q 'MSBDMLLockScreenAnchor' $SBR && grep -q 'InsertLockScreenRow18' $SBR && grep -q 'MSBDLockScreenRowListed' $SBR"
check "MSBMacLockScreenController.m: overrides -bundle, keeps Hide Status Bar & Skip Lock usable when Mac Lock Screen is off, carries Lynx footer note and line/gate notes" \
    "grep -q -- '- (NSBundle \\*)bundle' $MLC && grep -q 'mlsSubRow' $MLC && grep -q 'kMSBDDupLockStatusBar' $MLC && grep -q 'MSBDLineEnabled(@\"MacStatusBar\")' $MLC && grep -q 'MSBDGateWanted()' $MLC"
check "MSBRootListController.m: shows fallback Lock Screen (MAC_LOCK_SCREEN) link only when !MSBLockScreenRowListed()" \
    "grep -q '!MSBLockScreenRowListed()' $RLC && grep -q 'LOCK_LINK_GROUP' $RLC && grep -q 'preferenceSpecifierNamed:TX(@\"Lock Screen\")' $RLC"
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

# 1.8.9.6: Group Notifications by App shown again (MLS_GROUP_NOTIFS_SHIPPED 1): its row, default off, and its search entry
mut "MacLockScreen.plist drops the Group Notifications by App row (1.8.9.6)" "sbres/MacLockScreen.plist" \
    "<string>MLS_GROUP_NOTIFS</string>" "<string>MLS_GROUP_NOTIFS_GONE</string>"
mut "Group Notifications by App row on by default (1.8.9.6)" "sbres/MacLockScreen.plist" \
    "<key>default</key>
			<false/>
			<key>defaults</key>
			<string>com.besiktasliseba.maclockscreen</string>
			<key>id</key>
			<string>MLS_GROUP_NOTIFS</string>" "<key>default</key>
			<true/>
			<key>defaults</key>
			<string>com.besiktasliseba.maclockscreen</string>
			<key>id</key>
			<string>MLS_GROUP_NOTIFS</string>"

# ---- 1.8.9.6: the icon is tools/settings-icons.py's own output (charcoal Lock Screen tile); made-to-fail generator copies ----
PYPIL=""
for py in python3 /opt/anaconda3/bin/python3; do
    if command -v "$py" >/dev/null 2>&1 && "$py" -I -c 'import PIL, numpy' >/dev/null 2>&1; then PYPIL=$py; break; fi
done
if [ -z "$PYPIL" ]; then
    echo "SKIP  settings-icons.py checks: no python3 with Pillow and numpy"
else
    mkdir -p "$W/gen"
    "$PYPIL" -I settings-icons.py "$W/gen" >/dev/null
    same=1
    for f in $(cd "$W/gen" && find . -name '*.png' | sort); do cmp -s "$W/gen/$f" "../$f" || { echo "      differs from settings-icons.py: $f"; same=0; }; done
    check "every Settings icon PNG (lockscreen@2x/@3x included) is exactly what tools/settings-icons.py draws" "[ $same = 1 ]"
    genmut() {   # a broken copy of the generator (only the Lock Screen icon drawn) must fail the look checks
        local name="$1" old="$2" new="$3"
        rm -rf "$W/g"; mkdir -p "$W/g/statusbar/macstatusbarprefs/Resources"
        cp ../statusbar/macstatusbarprefs/Resources/*.plist "$W/g/statusbar/macstatusbarprefs/Resources/"
        "$PYPIL" -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1, "missing target"; s=s.replace(sys.argv[2], sys.argv[3], 1); s=s.replace("for path, fn in ICONS.items():", "for path, fn in [(k, v) for k, v in ICONS.items() if k.endswith(\"lockscreen\")]:", 1); open(sys.argv[4],"w").write(s)' \
            settings-icons.py "$old" "$new" "$W/g/gen.py"
        "$PYPIL" -I "$W/g/gen.py" "$W/g" >/dev/null
        if "$W/t" "$W/g/statusbar/macstatusbarprefs/Resources" "$DK_RES" > "$W/g/out" 2>&1; then
            echo "FAIL  made to fail ($name): test still passed"; rc=1
        else
            echo "PASS  made to fail ($name): caught ($(grep -c '^FAIL' "$W/g/out") failure(s))"
        fi
    }
    genmut "midnight blue option B instead of charcoal" "base(c, hexc('#454852'), hexc('#1C1E24'))" "base(c, hexc('#39466B'), hexc('#1B233D'))"
    genmut "the 1.8.9.5 coral to purple dusk tile" "base(c, hexc('#454852'), hexc('#1C1E24'))" "base(c, hexc('#E86C60'), hexc('#402666'))"
    genmut "shackle hole filled (no inner cut)" "d.ellipse(c.box(cx - ri, cy - ri, cx + ri, cy + ri), fill=0)" "d.ellipse(c.box(cx - ri, cy - ri, cx + ri, cy + ri), fill=255)"
    genmut "gradient upside down" "base(c, hexc('#454852'), hexc('#1C1E24'))" "base(c, hexc('#1C1E24'), hexc('#454852'))"
    genmut "no rim inside the edge" "(inside_pt < 0.5)) * 36)" "(inside_pt < 0.5)) * 0)"
fi

[ $rc = 0 ] && echo "test-lockscreenrow: all pass" || { echo "test-lockscreenrow: FAILED"; exit 1; }
