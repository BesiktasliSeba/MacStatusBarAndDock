#!/bin/bash
# Mac test of RAM & CPU put in Control Center by itself, once per iPad, where there is room (1.7.7 item 8; common/CCAutoAdd.h, test-ccautoadd.m):
# the once-only marker, what the user's lists say, where the control goes, the room in Apple's Control Center and in BigSurCenter's, 18's layout;
# then the wiring in SpringBoard (statusbar/StatusBar.x, macsettings/CCGrabber.x).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/tca" test-ccautoadd.m
"$W/tca" crash-fixtures/installed   # (the real lists of the test iPads: private, a SKIP without them)
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
cat $W/m02/StatusBar.x "${MSBD_TEST_CCAUTOADD:-../statusbar/MSBDControlCenterToday.x}" > "$W/StatusBar-m06.x"
S="$W/StatusBar-m06.x"
check "the marker is kept in our main preferences (MSB_DOMAIN), which the package's removal leaves" \
  "awk '/^static void DMCCAutoAddMark\\(/{f=1} f&&/CFPreferencesSetValue\\(.*MSB_DOMAIN/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok && ! grep -n 'com.besiktasliseba.macstatusbar.plist' ../layout/DEBIAN/postrm ../layout/DEBIAN/prerm"
check "added through Control Center's settings provider, as Settings' + (the list with ours at the end)" \
  "awk '/^static void DMCCAutoAddDecide\\(/{f=1} f&&/setAndSaveOrderedUserEnabledModuleIdentifiers:\"\\), MSBDCCAutoAddList\\(enabled\\)\\)/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok"
check "  ... only after the marker says it is due, the lists say absent, RAM & CPU loads and there is room (in that order)" \
  "awk '/^static void DMCCAutoAddDecide\\(/{f=1} f&&/MSBDCCAutoAddDue\\(/{a=NR} f&&/MSBDCCAutoAddListState\\(/{b=NR} f&&/DMCCRAMCPULoads\\(\\)/{c=NR} f&&/if \\(!gCCAutoAddRoom\\)/{d=NR} f&&/setAndSaveOrderedUserEnabledModuleIdentifiers/{e=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c && c<d && d<e)}' $S"
check "  ... and marked added only once the provider's list has it" \
  "awk '/^static void DMCCAutoAddConfirm\\(/{f=1} f&&/containsObject:kMSBDCCModuleID/{a=1} f&&/DMCCAutoAddMark\\(kMSBDCCAutoAddDone, @\"added\"\\)/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $S"
check "no room is kept for the version that found it (looked at again after an update)" \
  "grep -q 'if (!gCCAutoAddRoom) { DMCCAutoAddMark(kMSBDCCAutoAddNoRoom, version);' $S"
check "measured while Control Center shows, looked at when it closes, in either status bar style" \
  "grep -q 'DMCCAutoAddInit(); DMStockBarStart(); return; }' $S && grep -q '^    if (!DMCtorSkip(\"ccautoadd\")) DMCCAutoAddInit();' $S && awk '/^%group CCAutoAddWatch/{f=1} f&&/^- \\(void\\)_willPresent/{w=1} w&&/DMCCAutoAddMeasureNow\\(@\"Control Center open\"\\)/{m=1} f&&/^- \\(void\\)_didDismiss/{d=1} d&&/DMCCAutoAddClosed\\(@\"Control Center closed\"\\)/{c=1} f&&/^%end/{exit} END{exit !(m && c)}' $S && awk '/^static void DMCCAutoAddClosed\\(/{f=1} f&&/if \\(ramLooked\\) DMCCAutoAddDecide\\(when\\);/{a=NR} f&&/BOOL ramAdded = ramLooked && gCCAutoAddDidAdd;/{r=NR} f&&/MSBDCCAutoAddCalcDecidesNow\\(YES, ramLooked, ramAdded\\)/{b=NR} f&&/DMCCAutoAddCalcDecide\\(when\\);/{c=NR} f&&/^}/{exit} END{exit !(a && a<r && r<b && b<c)}' $S"
check "  ... RAM & CPU's add result survives a synchronous confirm clearing gCCAutoAdd to 0" \
  "awk '/^static void DMCCAutoAddDecide\\(/{f=1} f&&/gCCAutoAddDidAdd = NO;/{a=NR} f&&/gCCAutoAdd = 2; gCCAutoAddDidAdd = YES;/{b=NR} f&&/DMCCAutoAddConfirm\\(0\\);/{c=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c)}' $S"
check "  ... a close decides only on the measure of its own presentation (taken back at every present, used once)" \
  "awk '/^%group CCAutoAddWatch/{f=1} f&&/gCCAutoAddMeasured = NO;/{print \"ok\"; exit} f&&/^%end/{exit}' $S | grep -q ok && grep -q 'gCCAutoAddMeasured = NO;   // (one presentation' $S"
check "18 adds nothing in this version: it only marks a tile that is there" \
  "! awk '/^static void DMCCAutoAdd18Look\\(/{f=1} f&&/setAndSave|handleIconElementRequest/{print; exit} f&&/^}/{exit}' $S | grep -q . && grep -q 'DMCCAutoAddMark(kMSBDCCAutoAddDone, @\"there\")' $S"
check "the debug-only no-room flag never reaches a release build" \
  "awk '/msb-ccadd-noroom/{print prev} {prev=\$0}' $S | grep -q '#if DEBUG'"
check "MacCCGrabber answers under the name the status bar part asks (RAM & CPU in Control Center's repository)" \
  "grep -q '^#define kMSBDCCRAMCPURegisteredFn \"MSBDCCRAMCPURegistered\"' ../common/CCAutoAdd.h && grep -q '__attribute__((visibility(\"default\"))) BOOL MSBDCCRAMCPURegistered(void) { return gMSBDCCHooked == 3 && \\[gMSBDCCIdentifiers containsObject:kMSBDCCModuleID\\]; }' ../macsettings/CCGrabber.x"
check "the crash guard turns the status bar part off for a crash in this code (as for the Memory Magic offer)" \
  "grep -q '^sec MacStatusBarCore RAM\\\\s&\\\\sCPU\\\\sin\\\\sControl\\\\sCenter\\\\sby\\\\sitself part' crashmap-rules.txt"
check "BigSurCenter: no add when the user's list changed since SpringBoard's start (its grid is the start's list)" \
  "awk '/^static void DMCCAutoAddDecide\\(/{f=1} f&&/gCCAutoAddBSC && !\\[enabled isEqualToArray:gCCAutoAddStartList\\]/{b=1} b&&/setAndSaveOrderedUserEnabledModuleIdentifiers/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok && grep -q 'gCCAutoAddStartList = \\[list isKindOfClass' $S"
H=../macsettings/sshtoggled/main.m
check "the removal forgets an \"added\" / \"there\" marker where it takes RAM & CPU (and, 1.9.0, the Calculator) out (1.7.7: lost across a reinstall): before SpringBoard is told" \
  "awk '/^static void Uninstall\\(void\\) \\{/{f=1} f&&/ForgetCCAutoAddWhereShown\\(\\);/{a=NR} f&&/notify_post\\(kMSBDCCRemovingNote\\);/{b=NR} f&&/TakeOurControlsOut\\(\\);/{c=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c)}' $H"
check "  ... from the 15-17 files and 18's layout, cleared in StatusBar.x's own domain only when MSBDCCAutoAddForgetOnRemoval says so" \
  "awk '/^static void ForgetCCAutoAddWhereShown\\(void\\) \\{/{f=1} f&&/kMSBDCCAppleListFile, kMSBDCCCCSupportListFile, kMSBDCCAutoAdd18LayoutFile/{a=NR} f&&/@\\[kMSBDCCModuleID, kMSBDCCAutoAddDone, @\"RAM & CPU\"\\], @\\[kMSBDCCCalculatorModuleID, kMSBDCCAutoAddCalcDone, @\"Calculator\"\\]/{d=NR} f&&/if \\(!MSBDCCAutoAddForgetOnRemovalOf\\(c\\[0\\], marker, lists, layout\\)\\)/{b=NR} f&&/WriteMobilePrefsKey\\(\\(__bridge NSString \\*\\)domain, c\\[1\\], nil, NO\\);/{c=NR} f&&/^}/{exit} END{exit !(a && a<d && d<b && b<c)}' $H && grep -q 'CFStringRef domain = CFSTR(\"com.besiktasliseba.macstatusbar\");' $H && grep -q '^#define MSB_DOMAIN CFSTR(\"com.besiktasliseba.macstatusbar\")' $S"
check "1.8.0: with our own Control Center showing, the room is the panel's by its own rules (CCPanel.h DMCCPanelRoomForModule, CCLayout.h MSBDCCRoomForOne), measured first; Apple's grid under it is empty and never measured then" \
  "awk '/^static void DMCCAutoAddMeasureNow/{f=1} f&&/if \(DMCCPanelOn\(\)\) \{/{a=NR} f&&/told = DMCCPanelRoomForModule\(kMSBDCCModuleID, 2, 1, &room, &why\);/{b=NR} f&&/gCCAutoAddBSC = NO; gCCAutoAddWhy = why; gCCAutoAddKind = @\"our Control Center\";/{c=NR} f&&/BOOL told = DMCCMeasureBSC\(&bg, &why\)/{d=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c && c<d)}' $S && awk '/^static BOOL DMCCMeasureApple/{f=1} f&&/memset\(g, 0, sizeof \*g\);/{a=NR} f&&/if \(DMCCPanelOn\(\)\) DMCC_UNTOLD/{b=NR} f&&/Class ppc = objc_getClass/{c=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c)}' $S"
# ---- 1.9.0 (274): the Calculator control ----
check "Calculator: added through Control Center's settings provider, as Settings' + (the list with it at the end)" \
  "awk '/^static void DMCCAutoAddCalcDecide\\(/{f=1} f&&/setAndSaveOrderedUserEnabledModuleIdentifiers:\"\\), MSBDCCAutoAddListWith\\(enabled, kMSBDCCCalculatorModuleID\\)\\)/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok"
check "  ... only after its own marker says it is due, the lists say absent (never after the user took it out), it loads and there is room (in that order)" \
  "awk '/^static void DMCCAutoAddCalcDecide\\(/{f=1} f&&/MSBDCCAutoAddDue\\(DMCCAutoAddPref\\(kMSBDCCAutoAddCalcDone\\), DMCCAutoAddPref\\(kMSBDCCAutoAddCalcNoRoom\\)/{a=NR} f&&/MSBDCCAutoAddListStateOf\\(kMSBDCCCalculatorModuleID, enabled, disabled, NO\\)/{b=NR} f&&/DMCCCalcLoads\\(\\)/{c=NR} f&&/if \\(!gCCAutoAddCalcRoom\\)/{d=NR} f&&/setAndSaveOrderedUserEnabledModuleIdentifiers/{e=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c && c<d && d<e)}' $S"
check "  ... marked added only once the provider's list has it; no room kept for the version that found it" \
  "awk '/^static void DMCCAutoAddCalcConfirm\\(/{f=1} f&&/containsObject:kMSBDCCCalculatorModuleID/{a=1} f&&/DMCCAutoAddMark\\(kMSBDCCAutoAddCalcDone, @\"added\"\\)/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $S && grep -q 'if (!gCCAutoAddCalcRoom) { DMCCAutoAddMark(kMSBDCCAutoAddCalcNoRoom, version);' $S"
check "  ... measured at the same presentation as RAM & CPU, by whichever Control Center shows (our panel 1 x 1, BigSurCenter, Apple's grid 1 x 1)" \
  "awk '/^static void DMCCAutoAddCalcMeasureNow\\(/{f=1} f&&/DMCCPanelRoomForModule\\(kMSBDCCCalculatorModuleID, 1, 1, &room, &why\\)/{a=NR} f&&/DMCCMeasureBSC\\(&bg, &why\\)/{b=NR} f&&/DMCCMeasureAppleFor\\(&ag, kMSBDCCCalculatorModuleID, 1, 1, &why\\)/{c=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c)}' $S && grep -q 'if (gCCAutoAddCalc == 1) DMCCAutoAddCalcMeasureNow(@\"Control Center open\");' $S && grep -q 'static BOOL DMCCMeasureApple(MSBDCCAppleGrid \*g, NSString \*\*why) { return DMCCMeasureAppleFor(g, kMSBDCCModuleID, 2, 1, why); }' $S"
check "  ... BigSurCenter: no add when the user's list changed since SpringBoard's start" \
  "awk '/^static void DMCCAutoAddCalcDecide\\(/{f=1} f&&/gCCAutoAddCalcBSC && !\\[enabled isEqualToArray:gCCAutoAddStartList\\]/{b=1} b&&/setAndSaveOrderedUserEnabledModuleIdentifiers/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok"
check "  ... never on 18 (Apple's Calculator control; no Calculator of ours there): the start looks at RAM & CPU's 18 layout only" \
  "awk '/^static void DMCCAutoAddInit\\(void\\)/{f=1} f&&/majorVersion >= 18/{a=NR} f&&/if \\(ram\\) dispatch_after.*DMCCAutoAdd18Look/{b=NR} f&&/^        return;/{c=NR} f&&/gCCAutoAddCalc = calc \\? 1 : 0;/{d=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c && c<d)}' $S"
check "  ... loads only from MacCCGrabber's repository list (our Calculator registered, 15-17)" \
  "awk '/^static BOOL DMCCCalcLoads\\(void\\)/{f=1} f&&/dlsym\\(RTLD_DEFAULT, kMSBDCCRegisteredControlsFn\\)/{a=1} f&&/containsObject:kMSBDCCCalculatorModuleID/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $S"
check "  ... the debug-only test triggers and the debug no-room flag stay out of a release build" \
  "awk '/^#if DEBUG/{o=1} /^#endif/{o=0} /^static void DMCCAutoAddCalcDebug/{print o; exit}' $S | grep -qx 1 && [ \$(awk '/msb-ccadd-noroom/{print prev} {prev=\$0}' $S | grep -c '#if DEBUG') = \$(grep -c 'DMTestFlag(\"/tmp/msb-ccadd-noroom\")' $S) ]"
check "  ... the removal takes it out of the 15-17 lists (files and SpringBoard's list)" \
  "grep -q 'removeObjectsInArray:@\\[kMSBDCCModuleID, kMSBDCCSSHModuleID, kMSBDCCCalculatorModuleID\\]' ../common/CCModuleList.h && grep -q 'removeObjectsInArray:@\\[kMSBDCCModuleID, kMSBDCCSSHModuleID, kMSBDCCCalculatorModuleID\\]' ../common/CCModuleRegister.h"
check "  ... the crash guard has a title and an image line for its part (step 1b can leave it out)" \
  "grep -q '^title MacCalculator ' crashmap-rules.txt && grep -q '^image MacCalculator part$' crashmap-rules.txt"
# ---- compiled runtime proof of DMCCAutoAddClosed with synchronous vs asynchronous provider ----
CC_SRC="${MSBD_TEST_CCAUTOADD:-../statusbar/MSBDControlCenterToday.x}"
SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize-recover=undefined"
fi
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
run_close() {
  local src="$1" dir="$2" san="$3"
  mkdir -p "$dir"
  {
    fn "$src" 'static void DMCCAutoAddConfirm(int tries) {'
    fn "$src" 'static void DMCCAutoAddDecide(NSString *when) {'
    fn "$src" 'static void DMCCAutoAddClosed(NSString *when) {'
  } > "$dir/ccautoadd-close-gen.h"
  cat > "$dir/close.m" <<'EOF'
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "CCAutoAdd.h"
#define MSBD_PACKAGE_ID "com.besiktasliseba.macstatusbaranddock"
#define DM_FEATURE_MARK(x) ((void)(x))
#define dispatch_after(w, q, b) do { (void)(w); (void)(q); gDeferred++; (void)(b); } while (0)
static int fails = 0, checks = 0;
static void Expect(BOOL ok, const char *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what); } }
@interface FakeProvider : NSObject
@property (nonatomic, copy) NSArray *enabled, *disabled;
@property (nonatomic) BOOL syncUpdate;
@property (nonatomic) int saveCalls;
- (NSArray *)orderedUserEnabledModuleIdentifiers;
- (NSArray *)userDisabledModuleIdentifiers;
- (void)setAndSaveOrderedUserEnabledModuleIdentifiers:(NSArray *)list;
@end
@implementation FakeProvider
- (NSArray *)orderedUserEnabledModuleIdentifiers { return _enabled; }
- (NSArray *)userDisabledModuleIdentifiers { return _disabled; }
- (void)setAndSaveOrderedUserEnabledModuleIdentifiers:(NSArray *)list {
    _saveCalls++;
    if (_syncUpdate) _enabled = [list copy];
}
@end
static FakeProvider *gProv;
static NSMutableDictionary<NSString *, NSString *> *gMarks;
static int gCCAutoAdd, gCCAutoAddCalc, gCCAutoAddUntold, gCalcDecideCalls, gDeferred;
static BOOL gCCAutoAddDidAdd, gCCAutoAddMeasured, gCCAutoAddTold, gCCAutoAddRoom, gCCAutoAddBSC, gCCAutoAddCalcMeasured;
static NSString *gCCAutoAddWhy, *gCCAutoAddKind;
static NSArray *gCCAutoAddStartList;
static void DMLog(NSString *s) { (void)s; }
static id DMCCSettingsProvider(void) { return gProv; }
static id DMCCGet(id t, NSString *sel) { SEL s = NSSelectorFromString(sel); return [t respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(t, s) : nil; }
static NSString *MSBDPackageVersionNoWait(const char *pid) { (void)pid; return @"1.9.1"; }
static id DMCCAutoAddPref(NSString *k) { return gMarks[k]; }
static void DMCCAutoAddMark(NSString *k, NSString *v) { if (v) gMarks[k] = v; else [gMarks removeObjectForKey:k]; }
static BOOL DMCCMemoryMagicTileOurs(void) { return NO; }
static BOOL DMCCRAMCPULoads(void) { return YES; }
static void DMCCAutoAddCalcDecide(NSString *when) { (void)when; gCalcDecideCalls++; }
#include "ccautoadd-close-gen.h"
static void Reset(BOOL syncUpdate, BOOL ramRoom) {
    gProv = [FakeProvider new]; gProv.enabled = @[@"com.apple.control-center.MuteModule"]; gProv.disabled = @[]; gProv.syncUpdate = syncUpdate;
    gMarks = [NSMutableDictionary dictionary];
    gCCAutoAdd = 1; gCCAutoAddDidAdd = NO; gCCAutoAddCalc = 1; gCCAutoAddUntold = 0; gCalcDecideCalls = 0; gDeferred = 0;
    gCCAutoAddMeasured = YES; gCCAutoAddTold = YES; gCCAutoAddRoom = ramRoom; gCCAutoAddBSC = NO;
    gCCAutoAddWhy = @"room"; gCCAutoAddKind = @"our Control Center"; gCCAutoAddStartList = gProv.enabled; gCCAutoAddCalcMeasured = YES;
}
int main(void) {
    @autoreleasepool {
        // 1. first install, synchronous provider updates list immediately -> Confirm clears gCCAutoAdd to 0; Calculator MUST wait for next close
        Reset(YES, YES);
        DMCCAutoAddClosed(@"close");
        Expect(gProv.saveCalls == 1 && [gMarks[kMSBDCCAutoAddDone] isEqualToString:@"added"] && gCCAutoAdd == 0, "sync provider: RAM & CPU added and confirmed immediately");
        Expect(gCalcDecideCalls == 0 && !gCCAutoAddCalcMeasured && gCCAutoAddCalc == 1, "sync provider: Calculator defers to next close despite gCCAutoAdd == 0");
        // 2. next close after RAM & CPU confirmed: Calculator decides now
        gCCAutoAddCalcMeasured = YES;
        DMCCAutoAddClosed(@"close 2");
        Expect(gCalcDecideCalls == 1, "next close: Calculator decides now");
        // 3. asynchronous provider: gCCAutoAdd stays 2, Calculator still defers
        Reset(NO, YES);
        DMCCAutoAddClosed(@"close async");
        Expect(gProv.saveCalls == 1 && gCCAutoAdd == 2 && gDeferred == 1 && gCalcDecideCalls == 0 && !gCCAutoAddCalcMeasured, "async provider: Calculator defers to next close");
        // 4. RAM & CPU has no room (even with stale gCCAutoAddDidAdd = YES): entry reset clears it, Calculator decides in the same close
        Reset(YES, NO); gCCAutoAddDidAdd = YES;
        DMCCAutoAddClosed(@"close noroom");
        Expect(gProv.saveCalls == 0 && [gMarks[kMSBDCCAutoAddNoRoom] isEqualToString:@"1.9.1"] && gCalcDecideCalls == 1, "RAM & CPU no room: stale gCCAutoAddDidAdd cleared, Calculator decides in same close");
        // 5. RAM & CPU already done (update): Calculator decides in the same close
        Reset(YES, YES); gCCAutoAdd = 0; gCCAutoAddDidAdd = YES;
        DMCCAutoAddClosed(@"close update");
        Expect(gProv.saveCalls == 0 && gCalcDecideCalls == 1, "update (RAM & CPU already done): Calculator decides now");
        printf("test-ccautoadd (close): %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
EOF
  local flags="-O2 -fobjc-arc -Wall -Werror -Wno-unused-function -I$dir -I../common -framework Foundation"
  [ -n "$san" ] && flags="$flags $SAN_FLAGS -fno-omit-frame-pointer"
  clang $flags -o "$dir/close" "$dir/close.m" > "$dir/build" 2>&1 || { cat "$dir/build"; return 3; }
  "$dir/close" > "$dir/out" 2>&1
}
if run_close "$CC_SRC" "$W/close-o2" ""; then cat "$W/close-o2/out"; else cat "$W/close-o2/out"; echo "FAIL  DMCCAutoAddClosed sync-confirm runtime (-O2)"; fails=1; fi
if run_close "$CC_SRC" "$W/close-san" "1"; then cat "$W/close-san/out"; else cat "$W/close-san/out"; echo "FAIL  DMCCAutoAddClosed sync-confirm runtime (ASan+UBSan)"; fails=1; fi
mtf_close() {
  local name="$1" filter="$2"
  "$filter" < "$CC_SRC" > "$W/mtf-close.x"
  if cmp -s "$W/mtf-close.x" "$CC_SRC"; then echo "FAIL  made-to-fail ($name): copy did not change"; fails=1; return; fi
  local d; d=$(mktemp -d "$W/close-mtf.XXXX")
  local rc=0; run_close "$W/mtf-close.x" "$d" "" || rc=$?
  if [ "$rc" = 1 ] && grep -q '^FAIL  ' "$d/out"; then echo "PASS  made-to-fail ($name): caught"
  else echo "FAIL  made-to-fail ($name): not caught (rc $rc)"; fails=1; fi
}
mtf_sync() { sed 's/BOOL ramAdded = ramLooked && gCCAutoAddDidAdd;/BOOL ramAdded = gCCAutoAdd == 2;/'; }
mtf_stale() { sed 's/    gCCAutoAddDidAdd = NO;/    \/\/ mutant: no reset/'; }
mtf_close "sync confirm gCCAutoAdd == 2" mtf_sync
mtf_close "stale gCCAutoAddDidAdd not cleared before decide" mtf_stale
[ $fails = 0 ] && echo "test-ccautoadd: wiring checks pass" || { echo "test-ccautoadd: wiring checks FAILED"; exit 1; }
