#!/bin/bash
# Mac test of MilkyWay4's "Launch As Window" row (statusbar/MilkyWayRow.h, test-milkywayrow.m): the rule -- where the row opens a window, and (1.8.7.5,
# audit L31 of 1.8.7.2) never for an app that has a MilkyWay window already --, the hook of -effectiveApplicationShortcutItems as built (cut out of
# StatusBar.x, run with a stand-in icon view and window finder), then, as built, that StatusBar.x asks it on the list both menu styles are built from,
# only while MilkyWay4 is our engine. MWR_H / MWR_SB_X: another MilkyWayRow.h / StatusBar.x (e.g. the code before the fix: a header without the
# window rule is stood in for by its place rule alone, as that code had it).
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
H=${MWR_H:-../statusbar/MilkyWayRow.h}; if [ -n "$MWR_SB_X" ]; then X="$MWR_SB_X"; else { awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' $W/m02/StatusBar.x; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' $W/m02/StatusBar.x; } > "$W/StatusBar-m09.x"; mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; [ ! -f "$W/m04view.x" ] || awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; } > "$W/m07/StatusBar.x"; X="$W/m07/StatusBar.x"; fi
cp "$H" "$W/MilkyWayRow.h"
/usr/bin/grep -qF 'static BOOL DMMilkyRowKept(id location, BOOL hasWindow) {' "$W/MilkyWayRow.h" \
  || echo 'static BOOL DMMilkyRowKept(id location, BOOL hasWindow) { (void)hasWindow; return DMMilkyRowOpensWindowAt(location); }   // (not in this header: the place rule alone)' >> "$W/MilkyWayRow.h"
# the hook's lines, in the group installed 3 s after SpringBoard starts
B=$(awk '/^%group ZetsuIconItems/{on=1} on{print} on&&/^%end/{e++; if(e==2) exit}' "$X")
hook=$(printf '%s\n' "$B" | awk '/^- \(NSArray \*\)effectiveApplicationShortcutItems/{on=1} on{print} on&&/^}/{exit}')
printf '%s\n' "$hook" | perl -pe 's/^(\s*NSArray \*items = )%orig;$/$1self.kItems;/' > "$W/mwrow-hook.inc"
fails=0
if /usr/bin/grep -q '%orig' "$W/mwrow-hook.inc" || [ ! -s "$W/mwrow-hook.inc" ]; then echo "FAIL  the hook could not be cut out"; fails=1
else
  clang -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -I"$W" -framework Foundation -o "$W/t" test-milkywayrow.m || { echo "FAIL  the test did not build"; exit 1; }
  "$W/t" || fails=1
fi
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the row goes through the hook of -effectiveApplicationShortcutItems, in the icon menu group" "[ -n \"\$hook\" ]"
check "... only while MilkyWay4 is our engine" "printf '%s\n' \"\$hook\" | sed -n '2,3p' | grep -qF 'if (DMActiveEngine() != DMEngineMilkyWay) return items;'"
check "... by the icon view's place and whether its app has a MilkyWay window already (here, minimized or on another desktop)" "printf '%s\n' \"\$hook\" | grep -qF 'id location = DMCall(self, @\"location\");' && printf '%s\n' \"\$hook\" | grep -qF 'NSString *app = DMIconViewApp(self);' \
   && printf '%s\n' \"\$hook\" | grep -qF 'BOOL hasWindow = app.length && DMFindMilkyWayWindow(app) != nil;' && printf '%s\n' \"\$hook\" | grep -qF 'DMMilkyRowKept(location, hasWindow)'"
check "... and the row is taken out where it doesn't open one" "printf '%s\n' \"\$hook\" | grep -qF '? items : DMMilkyRowsWithoutLaunch(items);' && printf '%s\n' \"\$hook\" | grep -qF 'return kept;'"
check "the window finder skips a window on its way out and finds minimized and other desktops' ones (they stay in MilkyWay's layer)" \
  "awk '/^static UIView \*DMFindMilkyWayWindow\(NSString \*bundleID\) \{/{f=1} f{print} f&&/^}/{exit}' $X | grep -qF 'if ([objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;' \
   && awk '/^static UIView \*DMFindMilkyWayWindow\(NSString \*bundleID\) \{/{f=1} f{print} f&&/^}/{exit}' $X | grep -qF 'return shown ?: found;'"
check "... and an icon tap on such an app brings that window (DMWindowedLaunch asks DMSurfaceWindowForApp first, its MilkyWay branch the same finder)" \
  "awk '/^static BOOL DMWindowedLaunch\(NSString \*bundleID\) \{/{f=1} f{print} f&&/^}/{exit}' $X | sed -n '2,5p' | grep -qF 'if (DMSurfaceWindowForApp(bundleID)) return YES;' \
   && awk '/^static BOOL DMSurfaceWindowForApp\(NSString \*bundleID\) \{/{f=1} f{print} f&&/^}/{exit}' $X | grep -qF 'UIView *window = DMFindMilkyWayWindow(bundleID);'"
check "our own launch into a MilkyWay window still sends the same type (DMLaunchAsWindow: never through the menu's list)" "grep -qF '[item setType:@\"jp.yuri.milkyway3.launchinwindow\"];' $X"
check "a crash in the row's rule is the windowing's (the sym rule for DMMilky..., and the group's)" "grep -qF '|DMMilky|' crashmap-rules.txt && [ \"\$(grep -c '^static' $H)\" = \"\$(grep -c '^static [A-Za-z]* \*\?DMMilky' $H)\" ]"
if [ -z "$MWR_H$MWR_SB_X" ]; then   # made-to-fail copies of the header and the hook: each must fail
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 file (h or x), $3 perl expression
    local d="$W/m$((++k))"; mkdir -p "$d"; cp "$H" "$d/MilkyWayRow.h"; cp "$X" "$d/StatusBar.x"
    if [ "$2" = h ]; then perl -0pi -e "$3" "$d/MilkyWayRow.h"; cmp -s "$d/MilkyWayRow.h" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; fails=1; return; }
    else perl -0pi -e "$3" "$d/StatusBar.x"; cmp -s "$d/StatusBar.x" "$X" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; fails=1; return; }; fi
    if MWR_H="$d/MilkyWayRow.h" MWR_SB_X="$d/StatusBar.x" bash "$SELF" > "$d/out.txt" 2>&1; then echo "FAIL  not caught: $1"; fails=1
    else n=$(/usr/bin/grep -c 'FAIL' "$d/out.txt"); [ "$n" -gt 1 ] && echo "PASS  caught: $1 ($((n - 1)) check(s) fail)" || { echo "FAIL  made-to-fail copy \"$1\" did not run"; fails=1; }; fi
  }
  mtf "the window rule left out of the header (the audit's case)" h 's/    return !hasWindow && DMMilkyRowOpensWindowAt\(location\);/    return DMMilkyRowOpensWindowAt(location);/'
  mtf "the hook not asking for a window" x 's/BOOL hasWindow = app.length && DMFindMilkyWayWindow\(app\) != nil;/BOOL hasWindow = NO;/'
  mtf "the window rule dropping the App Library rule" h 's/    return !hasWindow && DMMilkyRowOpensWindowAt\(location\);/    return !hasWindow;/'
  mtf "the hook keeping the row for an app with a window" x 's/NSArray \*kept = DMMilkyRowKept\(location, hasWindow\)/NSArray *kept = DMMilkyRowOpensWindowAt(location)/'
fi
[ "$fails" = 0 ] && echo "test-milkywayrow wiring: passed" || { echo "test-milkywayrow wiring: FAILED"; exit 1; }
