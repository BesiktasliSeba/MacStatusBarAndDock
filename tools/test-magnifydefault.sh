#!/bin/bash
# test-magnifydefault.sh -- Magnify Icons off by default for new installs, kept as it was on every update (1.8.9.6):
#  1. test-magnifydefault.c (-Werror, ASan + UBSan) plays the postinst's defaults step (the root helper's own OldDefaults list and
#     DEFAULTSVERSION, extracted from macsettings/sshtoggled/main.m) for a new install and each kind of update, then the Dock's reading;
#  2. the sites: Settings > Dock's switch default, the Dock's fallback (dock/Dock.x), a display's page (common/DisplayRows.h), the amount 1.22;
#  3. made-to-fail copies: each broken copy must fail.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rc=0
run_all() {   # run_all <root> <quiet 0/1>: every check against the tree at <root>; exit status 1 on any failure
    local R="$1" q="$2" f=0 out="$W/run.$$"
    say() { [ "$q" = 1 ] || echo "$1"; }
    python3 -I - "$R/macsettings/sshtoggled/main.m" "$W/entries.h" <<'PY' || return 1
import re, sys
s = open(sys.argv[1]).read()
m = re.search(r'^static NSArray<NSArray \*> \*OldDefaults\(void\) \{(.*?)^\}', s, re.S | re.M)
v = re.search(r'^#define DEFAULTSVERSION (\d+) ', s, re.M)
if not m or not v: sys.exit('test-magnifydefault: OldDefaults or DEFAULTSVERSION not found')
rows = []
for dom, key, val, ver in re.findall(r'@\[@"([^"]+)", @"([^"]+)", @(YES|NO|-?\d+), @(\d+)\]', m.group(1)):
    rows.append('    { "%s", "%s", %s, %s },' % (dom, key, {'YES': '1', 'NO': '0'}.get(val, val), ver))
open(sys.argv[2], 'w').write('#define HELPER_DEFAULTSVERSION %s\nstatic const struct { const char *dom, *key; int value; long version; } kHelperEntries[] = {\n%s\n};\n' % (v.group(1), '\n'.join(rows)))
PY
    mkdir -p "$W/c"; cp "$R/common/MagnifyIconsDefault.h" "$R/common/DefaultsRule.h" "$R/common/DisplayRows.h" "$W/c/" 2>/dev/null || return 1
    mkdir -p "$W/c/tools" "$W/c/common"; cp "$W/c"/*.h "$W/c/common/"; cp test-magnifydefault.c "$W/c/tools/"
    if xcrun clang -std=c11 -Wall -Wextra -Werror -Wno-unused-function -fsanitize=address,undefined -DENTRIES_H="\"$W/entries.h\"" \
        "$W/c/tools/test-magnifydefault.c" -o "$W/tmd" 2> "$W/cc" && "$W/tmd" > "$out" 2>&1; then
        [ "$q" = 1 ] || cat "$out"
    else
        [ "$q" = 1 ] || { cat "$W/cc" "$out" 2>/dev/null; }
        f=1
    fi
    local P="$R/dock/dockmagnificationprefs/Resources/Root.plist" D="$R/dock/Dock.x" H="$R/macsettings/sshtoggled/main.m"
    if python3 -I -c 'import plistlib, sys
items = plistlib.load(open(sys.argv[1], "rb"))["items"]
sw = [i for i in items if i.get("key") == "enabled" and i.get("defaults") == "com.besiktasliseba.dockmagnification"]
mg = [i for i in items if i.get("key") == "magnification" and i.get("defaults") == "com.besiktasliseba.dockmagnification"]
sys.exit(0 if len(sw) == 1 and sw[0].get("default") is False and sw[0].get("label") == "Magnify Icons" and len(mg) == 1 and mg[0].get("default") == 1.22 else 1)' "$P"; then
        say "PASS  Settings > Dock: Magnify Icons shows off when never set, Magnification Amount stays 1.22"
    else say "FAIL  Settings > Dock: Magnify Icons default / amount"; f=1; fi
    if grep -qF 'static BOOL    gEnabled       = MSBD_MAGNIFY_ICONS_DEFAULT;' "$D" && grep -qF 'BOOL enabled = MSBDMagnifyIconsOn(eBool, eBool && CFBooleanGetValue(e));' "$D" \
        && grep -qF 'CFPropertyListRef e = DMCopyPref(CFSTR("enabled"));' "$D" && grep -qF '#include "../common/MagnifyIconsDefault.h"' "$D" \
        && ! grep -qE '^ *BOOL enabled = YES;' "$D" && grep -qF 'CGFloat mag = 1.22;' "$D" && grep -qF 'static CGFloat gMagnification = 1.22;' "$D"; then
        say "PASS  dock/Dock.x: the switch read through MSBDMagnifyIconsOn (off when never set), the amount's fallback still 1.22"
    else say "FAIL  dock/Dock.x: Magnify Icons fallback"; f=1; fi
    if grep -qE '^#define DEFAULTSVERSION ([6-9]|[1-9][0-9]) ' "$H" && grep -qF '@[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6]' "$H"; then
        say "PASS  macsettings/sshtoggled/main.m: an update keeps Magnify Icons on where never set (OldDefaults v6, DEFAULTSVERSION 6+)"
    else say "FAIL  macsettings/sshtoggled/main.m: the v6 entry or DEFAULTSVERSION"; f=1; fi
    return $f
}
run_all .. 0 || rc=1

echo "== made-to-fail copies"
mut() {   # mut <name> <file under the root> <old> <new>: a copy of the tree's files with one change must fail
    local name="$1" file="$2" old="$3" new="$4"
    rm -rf "$W/m"; mkdir -p "$W/m/common" "$W/m/dock/dockmagnificationprefs/Resources" "$W/m/macsettings/sshtoggled"
    cp ../common/MagnifyIconsDefault.h ../common/DefaultsRule.h ../common/DisplayRows.h "$W/m/common/"
    cp ../dock/Dock.x "$W/m/dock/"; cp ../dock/dockmagnificationprefs/Resources/Root.plist "$W/m/dock/dockmagnificationprefs/Resources/"
    cp ../macsettings/sshtoggled/main.m "$W/m/macsettings/sshtoggled/"
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1, "missing target"; open(sys.argv[1],"w").write(s.replace(sys.argv[2], sys.argv[3], 1))' "$W/m/$file" "$old" "$new"
    if run_all "$W/m" 1; then echo "FAIL  made to fail ($name): test still passed"; rc=1; else echo "PASS  made to fail ($name): caught"; fi
}
mut "the update entry dropped (updaters would lose magnification)" macsettings/sshtoggled/main.m \
    ',
              // (1.8.9.6: Magnify Icons off for new installs; an update keeps it on where it was never set -- the amount is unchanged)
              @[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6]' ''
mut "the update entry filed under v5 (an update from 1.8.9.5 skips it)" macsettings/sshtoggled/main.m \
    '@[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6]' '@[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @5]'
mut "the update entry writes off" macsettings/sshtoggled/main.m \
    '@[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6]' '@[@"com.besiktasliseba.dockmagnification", @"enabled", @NO, @6]'
mut "DEFAULTSVERSION not raised (the helper stops at v5)" macsettings/sshtoggled/main.m '#define DEFAULTSVERSION 6 ' '#define DEFAULTSVERSION 5 '
mut "the default left on" common/MagnifyIconsDefault.h '#define MSBD_MAGNIFY_ICONS_DEFAULT 0' '#define MSBD_MAGNIFY_ICONS_DEFAULT 1'
mut "Settings > Dock's switch still shows on" dock/dockmagnificationprefs/Resources/Root.plist \
    '<false/>
			<key>defaults</key>
			<string>com.besiktasliseba.dockmagnification</string>
			<key>key</key>
			<string>enabled</string>' '<true/>
			<key>defaults</key>
			<string>com.besiktasliseba.dockmagnification</string>
			<key>key</key>
			<string>enabled</string>'
mut "the Dock's own fallback still on" dock/Dock.x 'BOOL enabled = MSBDMagnifyIconsOn(eBool, eBool && CFBooleanGetValue(e));' 'BOOL enabled = YES; if (eBool) enabled = CFBooleanGetValue(e);'
mut "a display's page still shows the iPad's value on" common/DisplayRows.h '"dock", "enabled",
      kMSBDRowNeedsDock, 16, kMSBDRowAppliesNow, 187, 0, 0' '"dock", "enabled",
      kMSBDRowNeedsDock, 16, kMSBDRowAppliesNow, 187, 1, 0'
mut "the amount changed (it stays 1.22)" dock/dockmagnificationprefs/Resources/Root.plist '<real>1.22</real>' '<real>1.15</real>'
[ $rc = 0 ] && echo "test-magnifydefault: all pass" || { echo "test-magnifydefault: FAILED"; exit 1; }
