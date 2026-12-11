#!/bin/bash
# FEATURE: finder-native
# Mac test of the windows stepping aside for a Home Screen folder (1.7.9; code review of d73fb47): the rule (common/HomeFolderRule.h,
# test-homefolder.c) and its wiring in SpringBoard -- every fade asks the rule, never -hasOpenFolder alone, and an app icon's tap or a native
# window made active ends it.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
fails=0
clang -O0 -Wall -Werror -o "$W/thf" test-homefolder.c && "$W/thf" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }   # one function of a file, from its first line
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb "$W/m02" "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
awk '/^\/\/ ==== SECTION: SMDesktop\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMDesktop\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMDesktop.h"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; X="$W/sb0/StatusBar.x"; SM="$W/SMDesktop.h"; N=../statusbar/MSBDNativeWindowFinder.m; H=../common/HomeFolderRule.h
check "the engines' windows: the fade's first look is the rule's, whatever the engine, and its answer is what fades them" \
  "fn $X 'static void DMSyncWindowFade(' | sed -n 2p | grep -q 'BOOL folder = DMHomeFolderShowing();' && fn $X 'static void DMSyncWindowFade(' | grep -q 'BOOL want = DMLibraryVisible() || gHomeMenuOpen || folder;'"
check "the Stage Manager engine's stages: the rule's answer" \
  "fn $SM 'static void DMSMDeskSyncFade(' | grep -q 'BOOL folder = DMHomeFolderShowing();' && fn $SM 'static void DMSMDeskSyncFade(' | grep -q '(DMLibraryVisible() || gHomeMenuOpen || folder) && !DMSwitcherVisible()'"
check "our native windows (Finder, Activity Monitor, TextEdit): the rule's answer" \
  "fn $X 'static void DMNativeTick(' | grep -q 'BOOL away = DMLibraryVisible() || gHomeMenuOpen || DMHomeFolderShowing() || DMSwitcherVisible()'"
check "-hasOpenFolder is read in one place for the windows (the rule's input), not as the answer (the old DMHomeFolderOpen is gone)" \
  "[ \$(grep -c '@\"hasOpenFolder\"' $X) = 2 ] && grep -q 'static BOOL DMHomeFolderOpenNow(void) { return \[DMBoolStr(DMCall(DMSBManager(\"SBIconController\"), @\"iconManager\"), @\"hasOpenFolder\") isEqualToString:@\"Y\"\]; }' $X \
   && ! grep -q 'DMHomeFolderOpen()' $X $SM $N"
check "the rule's inputs: the menu bar's app in front, and whether a full-screen app covers the Home Screen (asked only as it opens)" \
  "fn $X 'static BOOL DMHomeFolderShowing(' | grep -q 'MSBDHomeFolderFrontID(\[DMActiveApp() bundleIdentifier\].UTF8String)' \
   && fn $X 'static BOOL DMHomeFolderShowing(' | grep -q 'BOOL covered = open && !gHomeFolder.wasOpen && (DMSMEngine() ? DMSMFrontIsFullScreen() : DMFrontApp() != nil);' \
   && fn $X 'static BOOL DMHomeFolderShowing(' | grep -q 'MSBDHomeFolderStep(&gHomeFolder, open, front, covered)'"
IR=../statusbar/MSBDInputRouter.x
check "an app icon tapped ends it: the tap's recognizer action, shape-checked (v@:@), not for a folder's icon or while editing, installed at start" \
  "fn $IR 'static void DMHomeFolderTapInstall(' | grep -q 'NSSelectorFromString(@\"tapGestureDidChange:\")' && fn $IR 'static void DMHomeFolderTapInstall(' | grep -q 'isEqualToString:@\"v@:@\"\]) {' \
   && fn $IR 'static void DMIconTapGesture(' | grep -q 'UIGestureRecognizerStateEnded' && fn $IR 'static void DMIconTapGesture(' | grep -q '@\"isFolderIcon\"' && fn $IR 'static void DMIconTapGesture(' | grep -q '@\"isEditing\"' \
   && fn $IR 'static void DMIconTapGesture(' | grep -q 'DMHomeFolderMovedOn(@\"an app icon was tapped\");' && fn $IR 'static void DMIconTapGesture(' | grep -q 'o_IconTapGesture(self, _cmd, g);' \
   && grep -q 'if (!DMCtorSkip(\"foldertap\")) DMHomeFolderTapInstall();' $X"
check "a native window made active ends it (another window than the active one)" \
  "fn $N 'static void DMNativeSetActive(' | grep -q 'if (w && w != gNativeActive) DMHomeFolderMovedOn(@\"a native window was made active\");'"
check "  ... and the windows come back at once, not at the next tick" \
  "fn $X 'static void DMHomeFolderMovedOn(' | grep -q 'MSBDHomeFolderMovedOn(&gHomeFolder, DMHomeFolderOpenNow());' && fn $X 'static void DMHomeFolderMovedOn(' | grep -q 'dispatch_async(dispatch_get_main_queue(), ^{ DMSyncWindowFade(); });'"
check "the rule header is plain C (the Mac test runs this very code)" "! grep -q -E '#import|@interface|NSString' $H"
check "no em dash in the change's files" "! grep -q \$'\\xe2\\x80\\x94' $H test-homefolder.c test-homefolder.sh"
[ $fails = 0 ] && echo "test-homefolder: all checks pass" || { echo "test-homefolder: checks FAILED"; exit 1; }
