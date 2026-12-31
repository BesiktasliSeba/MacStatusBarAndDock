#!/bin/bash
# Mac test of Settings > Displays (1.8.7 commit 12; plans/design-1.8.7-displays.md section 6): the store and the one writer against the Mac's
# own cfprefsd in scratch domains (test-displaysettings.m), then the sites -- the Displays page (1.9.5: the picture's
# display, the table's rows with the same writer as the window, Forget), nothing of it left on the Desktop page -- and made-to-fail copies.
set -e
cd "$(dirname "$0")"
P=com.besiktasliseba.msbdtest.displays.$$
W=$(mktemp -d)
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
cleanpf() { for d in "$P" "$P.msb" "$P.dock"; do defaults delete "$d" >/dev/null 2>&1 || true; rm -f "$HOME/Library/Preferences/$d.plist"; done; }
trap 'rm -rf "$W"; cleanpf' EXIT
build() {   # <out> <store header dir>: the ObjC test with the scratch domains
  clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$2" -DMSBD_DISP_DOMAIN="\"$P\"" -DMSBD_DISP_MSB_DOMAIN="\"$P.msb\"" -DMSBD_DISP_DOCK_DOMAIN="\"$P.dock\"" \
    -DMSBD_GUARD_RECENT="\"$W/recent.txt\"" -o "$1" "$3"
}
build "$W/tds" ../common test-displaysettings.m
cleanpf; "$W/tds"; cleanpf
fails=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' $2 > "$W/fn"; }
awk '/^\/\/ ==== SECTION: DisplaySettings\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: DisplaySettings\.h ====$/{exit} f{print}' ../statusbar/MSBDDisplayRegistry.m > "$W/DisplaySettings.h"
M=../statusbar/macstatusbarprefs/MSBDisplaysController.m; DT=../statusbar/macstatusbarprefs/MSBRootListController.m; DP=../statusbar/macstatusbarprefs/Resources/Desktop.plist; D="$W/DisplaySettings.h"
check "the Desktop page has no Displays group any more (1.9.5: a page of its own): not in its rows, not in its controller" \
  "! grep -q 'DISPLAY' $DP && ! grep -q 'MSBDisplaysGroup\|MSBDisplayListController\|msbdDisplay' $DT && grep -q 'MSBDisplaysController.m MSBDisplaysCells.m' ../statusbar/macstatusbarprefs/Makefile"
check "  ... a link to the group comes to the Desktop page while no display is connected: the Displays page opens from it" \
  "fn '- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {' $DT && grep -q 'isEqualToString:@\"MAC_DISPLAYS\"\] || \[path hasPrefix:@\"MAC_DISPLAYS#\"\]' \$W/fn && grep -q 'msb_openDisplaysPage:0' \$W/fn \
   && fn '- (void)msb_openDisplaysPage:(int)attempt {' $DT && grep -q 'NSClassFromString(@\"MSBDisplaysController\")' \$W/fn"
check "the page: no display connected says how to connect one, and the remembered ones are listed; one not connected opens its page with Forget This Display" \
  "fn '- (NSArray *)msb_rows {' $M && grep -q '@MSBD_PAGE_TEXT_CONNECT' \$W/fn && grep -q 'for (NSString \*d in remembered) {' \$W/fn \
   && grep -q 'detail:there ? Nil : \[MSBDisplayRememberedController class\] cell:there ? PSTitleValueCell : PSLinkListCell' \$W/fn && grep -q '@MSBD_DISP_TEXT_NOT_CONNECTED' \$W/fn && grep -q 'MSBDDispStoreTold(all, d, &told)' \$W/fn"
check "the displays domain's switches on the page (the crash guard's targets: a step that set one off is switched back on here): Display Settings, More Space while off or with a display listing two scales" \
  "fn '- (NSArray *)msb_rows {' $M && grep -q 'MSBDispRow(self, @\"DISPLAY_SETTINGS\", TX(@MSBD_DISP_TEXT_SWITCH), PSSwitchCell, @selector(msb_setDisplaySwitch:specifier:), @selector(msb_displaySwitch:))' \$W/fn \
   && grep -q 'if (!os15 || !layerOn) {' \$W/fn && grep -q 'if (MSBDDispStoreScaleSwitchShown(all)) {' \$W/fn && grep -q 'setProperty:@MSBD_DISP_SCALE_SWITCH_KEY forKey:@\"msbdSwitch\"' \$W/fn \
   && fn '- (void)msb_setDisplaySwitch:(id)value specifier:(PSSpecifier *)spec {' $M && grep -q 'if (!MSBDDispStoreSetSwitch(key.UTF8String, on)) return;' \$W/fn && grep -q 'MSBDNoteSwitch(@MSBD_DISP_DOMAIN, key, TXENGLISH(spec, spec.name), was, on);' \$W/fn \
   && grep -q '#define MSBD_DISP_TEXT_SWITCH     \"Display Settings\"' ../common/DisplayRows.h && grep -q '#define MSBD_DISP_TEXT_SCALE_SWITCH \"More Space\"' ../common/DisplayRows.h \
   && grep -q '^target displaySettings pref com.besiktasliseba.macstatusbar.displays displaySettings 0 1 Display Settings|' crashmap-rules.txt && grep -q '^target displayScale pref com.besiktasliseba.macstatusbar.displays displayScale 0 1 More Space|' crashmap-rules.txt"
check "  ... Forget asks first, then the store forgets (never a connected display)" \
  "fn '- (void)msb_forget:(PSSpecifier *)spec {' $M && grep -q 'MSBDDispStoreForget(d);' \$W/fn && grep -q 'UIAlertActionStyleDestructive' \$W/fn"
check "a display's rows: the table's by its rules, as the window's (MSBDDispRowShown / MSBDDispRowEnabled, the same conditions as SpringBoard reads them)" \
  "fn '- (NSArray *)msb_rows16:(NSString *)display all:(NSDictionary *)all info:(NSDictionary *)info {' $M && grep -q '!MSBDDispRowShown(r, &ctx)' \$W/fn && grep -q 'pass ? MSBD_DISP_ROW_COUNT : MSBD_PAGE_ROW_COUNT' \$W/fn \
   && grep -q 'BOOL enabled = MSBDDispRowEnabled(r, ctx, connected, YES);' $M \
   && fn 'static MSBDDispCtx MSBDispCtxFor(NSDictionary *all, NSDictionary *info) {' $M && grep -q 'c.extended = c.osMajor >= 16 && \[info\[@\"desktop\"\] isKindOfClass:\[NSNumber class\]\] && \[info\[@\"desktop\"\] boolValue\];' \$W/fn \
   && grep -q 'c.ourDock = MSBDDispStoreOurDock(own.dockLine);' \$W/fn && grep -q 'c.smEngine = own.stageManagerEngine;' \$W/fn && grep -qF 'c.deskEngine = MSBDDispDeskEngine(c.osMajor, c.smEngine, own.engineWorks && own.zetsuEngine);' \$W/fn && grep -qF 's.zetsuEngine = [engine isEqualToString:@\"zetsu\"];' ../common/OwnPageState.h && grep -q 'c.finder = own.finder;' \$W/fn"
check "the window and Settings write the same keys: Settings only through the store's writer, Use iPad Settings and Forget; the window through DMDispWrite, which is that writer" \
  "[ \"\$(grep -c 'CFPreferencesSet' $M)\" = 1 ] && fn 'static void MSBDispSetValue(NSString *key, id v) {' $M && grep -q 'CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)v, (__bridge CFStringRef)kMSBDispMSB);' \$W/fn \
   && fn '- (void)msb_set:(id)value specifier:(PSSpecifier *)spec {' $M && grep -q 'MSBDDispStoreWrite(_chosen, r->part, r->key, stored, was, @(r->title));' \$W/fn \
   && grep -q 'MSBDDispStoreWrite(display, r->part, r->key, nil, was, @(r->title));' $M \
   && grep -q 'MSBDDispStoreUseIPad(display);' $M && grep -q 'BOOL ok = DMDispWrite(_display, r->part, r->key, stored, was, @(r->title));' $D \
   && grep -q 'NSString \*fk = MSBDDispStoreWrite(display, part, key, value, wasOn, title);' ../statusbar/DisplayPrefs.h"
check "  ... a row with a setting of its own goes back by a swipe; Use iPad Settings asks first" \
  "grep -q 'from != kMSBDDispFromOverride' $M && fn '- (void)msb_useIPad:(PSSpecifier *)spec {' $M && grep -q 'alertControllerWithTitle:TX(@MSBD_DISP_TEXT_USE_IPAD) message:TX(@MSBD_DISP_TEXT_USE_IPAD_ASK)' \$W/fn"
check "  ... the page follows the window, the iPad's settings and the engine live, and leaves when its display goes" \
  "fn '- (void)viewDidLoad {' <(awk '/^@implementation MSBDisplaysController/{f=1} f' $M) && grep -q 'MSBD_DISP_NOTIFY, \"com.besiktasliseba.macstatusbar/prefsChanged\", \"com.besiktasliseba.dockmagnification/prefsChanged\", MSBD_DISPLAY_CHANGED, MSBD_EXT15_ENGINE_WORD' \$W/fn \
   && fn '- (void)msb_follow {' <(awk '/^@implementation MSBDisplaysController/{f=1} f' $M) && grep -q 'popToViewController:' \$W/fn"
check "Settings: no private display calls, and the iPad's own screen only for the shape of its picture" "! grep -q 'CADisplay\|SBSExternalDisplayService\|UIScreen screens' $M && [ \"\$(grep -c 'UIScreen' $M)\" = 1 ]"
check "\"connected\" let go wherever SpringBoard's part does not keep it: Mac Status Bar off, the stock bar (%ctor), Display Settings off at the start, switched off, or when the registry would run" \
  "grep -q 'if (!DMCtorSkip(\"dispprefs\")) MSBDDispStoreDropConnected();   // (1.8.7: the displays' $W/m02/StatusBar.x \
   && grep -q 'DMPrewarmBlockOff(@\"Use Stock Status Bar\"); if (!DMCtorSkip(\"dispprefs\")) MSBDDispStoreDropConnected(); if (!DMCtorSkip(\"ccstyle\"))' $W/m02/StatusBar.x \
   && fn 'static void DMDispInit(void) {' ../statusbar/DisplayPrefs.h && grep -q 'MSBDDispStoreDropConnected() ? @\"; the connected list let go\"' \$W/fn \
   && grep -q 'if (was && !gDMDispLayerOn) DMDispRegistryUpdate(@\"Display Settings switched off\");' \$W/fn \
   && fn '__attribute__((noinline)) static void DMDispRegistryUpdate(NSString *why) {' ../statusbar/DisplayPrefs.h \
   && awk '/if \(!gDMDispLayerOn\) \{/{a=NR} /BOOL dropped = MSBDDispStoreDropConnected\(\);/{b=NR} /^        return;$/{if(!c)c=NR} END{exit !(a && b > a && c > b)}' \$W/fn"
# Made to fail: the store with one thing broken must fail the ObjC test.
mutant() {
  local M2="$W/m-$1"; mkdir -p "$M2"; cp ../common/*.h "$M2/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1, "mutant site not found"; open(sys.argv[2],"w").write(s.replace(sys.argv[3], sys.argv[4]))' \
    ../common/DisplayRowStore.h "$M2/DisplayRowStore.h" "$2" "$3" || return 1
  cp test-displaysettings.m "$M2/t.m"; sed -i '' 's|#include "../common/|#include "|' "$M2/t.m"
  build "$M2/t" "$M2" "$M2/t.m" 2>/dev/null || return 1
  cleanpf; ! "$M2/t" > "$M2/out"; local r=$?; cleanpf; return $r
}
check "made to fail: an override of the wrong form taken" "mutant form '            return isNum && MSBDDispChoiceIndexNum(r, num) >= 0 ? @((int)num) : nil;' '            return isNum ? @((int)num) : nil;'"
check "made to fail: the display default ignored (the TV's Trash follows the iPad's off)" "mutant def '    if (f == kMSBDDispFromDefault) return @(def != 0);' ''"
check "made to fail: Use iPad Settings deletes another display's overrides too" "mutant useipad '|| strcmp(d, display.UTF8String) != 0) return NULL;' ') return NULL;'"
check "made to fail: Use iPad Settings deletes More Space's crash-revert record (any key of the display taken as its own)" "mutant pending '    return r && r->kind != kMSBDRowScale ? r : NULL;' '    return r ?: &kMSBDDispRows[0];'"
check "made to fail: the Dock rows with the Dock's own switch off" "mutant ourdock 'static inline BOOL MSBDDispDockSwitchOn(id v) { return !(MSBDDispIsBool(v) && ![v boolValue]); }' 'static inline BOOL MSBDDispDockSwitchOn(id v) { return YES; }'"
check "made to fail: Forget takes a connected display" "mutant forget '    if ([MSBDDispStoreConnected(all) containsObject:display]) return -1;' ''"
check "made to fail: Forget leaves a display's size on iPadOS 15 (its page says its settings are deleted)" "mutant forget15 '    MSBDDispStoreForget15(display, MSBDDispStoreInfo(all, display));' ''"
check "made to fail: Forget knows only the display's newest id there" "mutant forgetids 'if ([mine isEqualToString:display] || ([ids containsObject:mine] && !MSBDDispEdidOther(display.UTF8String, k)))' 'if ([mine isEqualToString:display])'"
check "made to fail: Forget takes the size of another TV that an earlier version took for this one" "mutant forgetother ' && !MSBDDispEdidOther(display.UTF8String, k)' ''"
check "made to fail: Forget takes every display's size there" "mutant forgetall 'if ([mine isEqualToString:display] || ([ids containsObject:mine] && !MSBDDispEdidOther(display.UTF8String, k)))' 'if (YES)'"
check "made to fail: an AirPlay receiver without a name of its own is called Wireless" "mutant wireless ' && !MSBDDispWirelessName(n.UTF8String)' ''"
check "made to fail: a TV on the Lightning adapter called AirPlay Display" "mutant adapter 'return !info[@MSBD_DISP_FP_KEY] && (' 'return ('"
check "made to fail: a switch turned on not noted for the crash guard" "mutant note 'if ((isSwitch || !value) && on != wasOn) MSBDDispNoteRecent' 'if (0) MSBDDispNoteRecent'"
check "made to fail: a switch read as a numeric choice (the guard's false for Menu Bar Size taken as a size)" "mutant small 'BOOL isBool = MSBDDispIsBool(v), isNum = !isBool && [v isKindOfClass:[NSNumber class]];' 'BOOL isBool = MSBDDispIsBool(v), isNum = [v isKindOfClass:[NSNumber class]];'"
check "made to fail: More Space's switch hidden while off (no way back after the guard's step)" "mutant scaleswitch '    if (!MSBDDispStoreSwitchOn(all, MSBD_DISP_SCALE_SWITCH_KEY)) return YES;' ''"
check "made to fail: the connected list kept where nothing keeps it" "mutant connected 'BOOL there = v && (CFGetTypeID(v) != CFArrayGetTypeID() || CFArrayGetCount((CFArrayRef)v) > 0);' 'BOOL there = NO;'"
[ $fails = 0 ] && echo "test-displaysettings: wiring checks pass" || { echo "test-displaysettings: wiring checks FAILED"; exit 1; }
