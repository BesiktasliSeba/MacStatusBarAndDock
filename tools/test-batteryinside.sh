#!/bin/bash
# FEATURE: system-menus
# Mac test of the battery percentage inside the icon (1.8.4.2, off unless switched on): the rule (common/BatteryInside.h, test-batteryinside.c), the
# Settings row, the pref, iPadOS's own drawing asked first with its types read, the crash guard's target.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
fails=0
clang -O0 -Wall -o "$W/t" test-batteryinside.c && "$W/t" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
{ awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' $W/m02/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' $W/m02/StatusBar.x; } > "$W/StatusBar.x"
B=../statusbar/MSBDSystemMenus.m; S="$W/StatusBar.x"; P=../statusbar/macstatusbarprefs/Resources/Root.plist; C=crashmap-rules.txt
check "the Settings row: in the battery block right after Show Time Until Full, which sits right under Battery Menu (1.8.9.6: a Mac's place for the time until full), off by default, in a stock-hidden group with a footer, no em dash" \
  "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('$P','rb'))['items']; i=[x.get('id') for x in it].index('BATTERY_INSIDE'); s=it[i]; g=it[i-1]; sys.exit(0 if s['key']=='batteryPercentInside' and s['default'] is False and s['cell']=='PSSwitchCell' and g['cell']=='PSGroupCell' and g['stockHides'] and it[i-2].get('id')=='BATTERY_TIME_UNTIL_FULL' and it[i-4].get('id')=='BATTERY_MENU' and '\\u2014' not in g['footerText'] else 1)\""
check "its footer: one switch -- it replaces the number beside the icon, whatever iPadOS's Battery Percentage is set to (KT 14 Nov)" \
  "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('$P','rb'))['items']; f=[x for x in it if x.get('id')=='BATTERY_INSIDE_GROUP'][0]['footerText']; sys.exit(0 if f=='Shows the battery level as a number inside the battery icon. It replaces the number beside the icon, whatever Battery Percentage in Settings > Battery is set to.' else 1)\""
check "read with the other settings: a boolean only, never set is off" "grep -qF 'DMBattInsideApplyPref(bi && CFGetTypeID(bi) == CFBooleanGetTypeID() && CFBooleanGetValue(bi));' $S"
check "every bar's layout places it, after the battery's button" "awk '/DMBattLayoutButton\(fg, left, k\);/{a=NR} /DMBattInsideBar\(fg\);/{b=NR} END{exit !(a&&b&&b==a+1)}' $S"
check "nothing of ours touches a battery if it was never switched on" "grep -qF 'if (!everOn) return;' $B"
check "iPadOS's own drawing first, its setter's types read, undone only if we set it" \
  "! grep -qF 'setShowsPercentage:' $B && grep -qF 'BOOL show = b.known && MSBDBattInsideShows(shown, 0, 0, 1, b.charging && !canHideBolt);' $B && grep -qF 'kBattInsideBoltKey, @YES' $B && grep -qF 'kBattInsideBoltKey, nil' $B"
check "one number, never two: in our bars ours takes the place of iPadOS's own (left out of them), elsewhere iPadOS's own beside the icon wins" \
  "grep -qF 'if ([v isKindOfClass:[UILabel class]]) iosOwn = YES;' $B && grep -qF 'BOOL shown = MSBDBattInsideShows(gBattInsideOn, iosOwn, MSBDBattInsideOwnLeftOut(gBattInsideOn, DMBattInsideOwnCan(), DMBattInsideBarOurs(fg)), 0, b.charging);' $B"
check "the crash guard turns it off, ahead of Battery Menu's rule" \
  "grep -qF 'target batteryPercentInside pref com.besiktasliseba.macstatusbar batteryPercentInside 0 0 Battery Percentage in Icon' $C && awk '/\^_\*DMBattInside\[A-Z\] batteryPercentInside/{a=NR} /\(DMBatt\|DMOpenBatteryMenu\|MSBDBatt\).*batteryMenu/{b=NR} END{exit !(a&&b&&a<b)}' $C"
exit $fails
