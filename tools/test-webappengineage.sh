#!/bin/bash
# FEATURE: webapps
# Mac test of the web app engine age guard (372; common/WebEngineAge.h, common/WebEngine.h, loader/Loader.c, SpringBoard launch/restore paths,
# Settings > Web Apps > Open):
#   1. Pure-C compile check (-std=c11 -Wall -Wextra -Werror) + ASan/UBSan run of test-webappengineage.m
#   2. Real profiles.ini -> <profile>/compatibility.ini layout, fallback when profiles.ini absent, engine platform.ini/application.ini reading,
#      O_NOFOLLOW/O_NONBLOCK/FIFO/size/UTF-8 safety, in-process Loader.c path guard, alert text ("Your sign-ins are kept.")
#   3. Made-to-fail mutants of WebEngineAge.h and WebEngine.h (each must be caught)
#   4. Wiring checks across Loader.c, MSBDWebAppDock.m (including hooktypes-ipados.txt check across 15.6.1-18.5), all SpringBoard launch/restore
#      sites (foreground alert vs silent background/restore), and MSBWebAppsController.m
set -e
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-twage.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0

# ---- pure-C strict compile of common/WebEngineAge.h (zero ObjC/Foundation, clean under -Wall -Wextra -Werror)
cat > "$W/purec.c" <<'EOF'
#include "WebEngineAge.h"
int main(void) {
    char eng[64], prof[64];
    uint64_t st = 0;
    return MSBDWebAppGuardProcessC("/System/Library/CoreServices/SpringBoard.app/SpringBoard", "/tmp", kMSBDWebEngineGeckoVersion, eng, sizeof(eng), prof, sizeof(prof), &st);
}
EOF
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wno-unused-function -I../common -o "$W/purec" "$W/purec.c"
"$W/purec"
echo "PASS  common/WebEngineAge.h compiles cleanly as strict C11 (-Wall -Wextra -Werror)"

CC="xcrun clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation"
$CC -o "$W/twage" test-webappengineage.m
mkdir -p "$W/run-main"
"$W/twage" "$W/run-main"

xcrun clang -O1 -g -fobjc-arc -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation -o "$W/twage-asan" test-webappengineage.m
mkdir -p "$W/run-asan"
ASAN_OPTIONS=detect_leaks=0 "$W/twage-asan" "$W/run-asan" > /dev/null
echo "PASS  ASan + UBSan clean"

# ---- made-to-fail copies of WebEngineAge.h and WebEngine.h
HA=../common/WebEngineAge.h
HE=../common/WebEngine.h
mtf_age() {
  local name="$1" fn="$2" d="$W/mtf-age-$RANDOM"
  mkdir -p "$d"
  "$fn" < "$HA" > "$d/WebEngineAge.h"
  if cmp -s "$d/WebEngineAge.h" "$HA"; then echo "FAIL  made-to-fail ($name): the copy did not change"; fails=1; return; fi
  if $CC -DWAGE_AGE_HEADER="\"$d/WebEngineAge.h\"" -I"$d" -o "$d/t" test-webappengineage.m > /dev/null 2>&1 \
     && ! perl -e 'alarm 4; exec @ARGV' "$d/t" "$d" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($name): caught"; else echo "FAIL  made-to-fail ($name): not caught"; fails=1; fi
}
mtf_eng() {
  local name="$1" fn="$2" d="$W/mtf-eng-$RANDOM"
  mkdir -p "$d"
  "$fn" < "$HE" > "$d/WebEngine.h"
  if cmp -s "$d/WebEngine.h" "$HE"; then echo "FAIL  made-to-fail ($name): the copy did not change"; fails=1; return; fi
  if $CC -DWAGE_HEADER="\"$d/WebEngine.h\"" -o "$d/t" test-webappengineage.m > /dev/null 2>&1 \
     && ! "$d/t" "$d" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($name): caught"; else echo "FAIL  made-to-fail ($name): not caught"; fails=1; fi
}
allowalways()  { sed 's/if (e != p) return e < p ? 1 : 0;/if (e != p) return 0;/'; }
allowreverse() { sed 's/if (e != p) return e < p ? 1 : 0;/if (e != p) return e > p ? 1 : 0;/'; }
nosuffix()     { sed 's/char \*under = strchr(raw, '\''_'\'');/char *under = NULL;/'; }
parseblocks()  { sed 's/if (en <= 0 || pn <= 0) return 0;/if (en <= 0 || pn <= 0) return 1;/'; }
nofollowfile() { sed 's/O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC/O_RDONLY | O_NONBLOCK | O_CLOEXEC/'; }
nofollowdir()  { sed 's/O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC/O_RDONLY | O_DIRECTORY | O_CLOEXEC/g'; }
nononblock()   { sed 's/O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC/O_RDONLY | O_NOFOLLOW | O_CLOEXEC/'; }
nosize()       { sed 's/#define kMSBDWebAppProfileIniMaxBytes     (64u \* 1024u)/#define kMSBDWebAppProfileIniMaxBytes     (128u * 1024u)/'; }
nosection()    { sed 's/int secOk = !wantSection || !hasSec || strcmp(curSec, wantSection) == 0;/int secOk = 1; (void)wantSection; (void)hasSec; (void)curSec;/'; }
absrelok()     { sed 's/curRel = (vlen == 1 && vb\[0\] == '\''1'\'') ? 1 : 0;/curRel = 1;/'; }
noprofilesini(){ sed 's/MSBDWebAppReadSmallAtC(rootFd, kMSBDWebAppProfilesIni/0 \&\& MSBDWebAppReadSmallAtC(rootFd, kMSBDWebAppProfilesIni/'; }
noengineini()  { sed 's/MSBDWebAppOpenDirBeneathC(engineDir, "GeckoView.framework\/Frameworks")/-1/'; }
nosignins()    { sed 's/ Your sign-ins are kept\.//'; }

mtf_age "older engine allowed (the bug itself)" allowalways
mtf_age "newer engine blocked" allowreverse
mtf_age "build suffix not stripped" nosuffix
mtf_age "parse failure blocks instead of fail-open" parseblocks
mtf_age "compatibility.ini followed through symlink" nofollowfile
mtf_age "profile directory followed through symlink" nofollowdir
mtf_age "FIFO blocks open() without O_NONBLOCK" nononblock
mtf_age "huge compatibility.ini read" nosize
mtf_age "LastVersion read from unrelated INI section" nosection
mtf_age "IsRelative=0 path in profiles.ini followed" absrelok
mtf_age "profiles.ini ignored (nested profile path missed)" noprofilesini
mtf_age "installed engine platform.ini ignored (stale hardcoded version)" noengineini
mtf_eng "alert omits 'Your sign-ins are kept.'" nosignins

# ---- wiring checks
M=../statusbar/MSBDWebAppDock.m; WC=../statusbar/MSBDWindowCore.x; LE=../statusbar/MSBDLegacyEngines.x
SP=../statusbar/MSBDStagePlacement.x; SM=../statusbar/MSBDStageManager.x; WS=../statusbar/MSBDWindowState.x
AM=../statusbar/MSBDAppMenusHost.x; SD=../statusbar/MSBDStageDesktops.x; MS=../statusbar/MSBDMacSwitcher.m
LD=../loader/Loader.c; ST=../statusbar/macstatusbarprefs/MSBWebAppsController.m
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() {
  awk -v head="$2" '!f && index($0, head) && index($0, "{") {f=1} f {print} f && /^}/ {exit}' "$1" > "$W/fn"; [ -s "$W/fn" ]
}

check "Loader.c: in-process pre-Gecko fail-safe runs before rowsOnly/dlopen, quiet on ActivePrewarm=1, _exit(0)" \
  "grep -q '#include \"../common/WebEngineAge.h\"' $LD \
   && fn $LD 'static void MSBDLoad(void) {' \
   && awk '/MSBDWebAppGuardProcessC\(/{g=NR} /ActivePrewarm/{p=NR} /kMSBDWebAppEngineAgeExitName/{n=NR} /_exit\(0\);/{e=NR} /int rowsOnly/{r=NR} END{exit !(g && p > g && n > p && e > n && r > e)}' \$W/fn"

check "MSBDWebAppDock.m: foreground (alert + notify) and silent (no alert) checks, retry generation cancel, in-process exit listener, hardened block refuse, held stubs" \
  "fn $M 'static BOOL WDEngineAgeCheck(' && grep -q 'MSBDWebAppContainerBlockedByEngineAge(' \$W/fn \
   && fn $M 'BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) {' && ! grep -q 'WDEngineAgeAlert' \$W/fn \
   && fn $M 'BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) {' && grep -q 'WDEngineAgePostBlocked(' \$W/fn && grep -q 'WDEngineAgeAlert(' \$W/fn \
   && fn $M 'static void WDEngineAgeAlertShow(' && grep -q 'if (gen != gWDAgeGen) return;' \$W/fn \
   && fn $M 'void MSBDWebAppOpenResultRefuse(id block) {' && grep -q '@try' \$W/fn && grep -q \"methodReturnType\[0\] != 'v'\" \$W/fn \
   && grep -qF 'BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) { return NO; }' $M \
   && grep -qF 'BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) { return NO; }' $M \
   && grep -qF 'void MSBDWebAppGuardStart(void) {}' $M"

# Verify WDGuardInstall's three type encodings match hooktypes-ipados.txt on ALL four iPadOS versions
enc() { awk -F'\t' -v v="$1" -v m="$2" '$1 == v && $2 == m { print $3 }' hooktypes-ipados.txt; }
types_ok=1
for pair in \
  "-[SBMainWorkspace _handleOpenApplicationRequest:options:activationSettings:origin:withResult:]|v56@0:8@16@24@32@40@?48" \
  "-[SBUIController activateApplication:fromIcon:location:activationSettings:actions:]|v56@0:8@16@24@32@40@48" \
  "-[SpringBoard launchApplicationWithIdentifier:suspended:]|B28@0:8@16B24"; do
  meth="${pair%%|*}"; want="${pair#*|}"
  for v in 15.6.1 16.7.7 17.5.1 18.5; do
    [ "$(enc "$v" "$meth")" = "$want" ] || types_ok=0
  done
done
check "WDGuardStart: all 3 hooked selectors' type encodings match hooktypes-ipados.txt on 15.6.1, 16.7.7, 17.5.1 and 18.5, plus kMSBDWebAppEngineAgeExitName listener" \
  "[ $types_ok = 1 ] && fn $M 'static void WDGuardStart(void) {' \
   && grep -qF '\"v56@0:8@16@24@32@40@?48\"' \$W/fn \
   && grep -qF '\"v56@0:8@16@24@32@40@48\"' \$W/fn \
   && grep -qF '\"B28@0:8@16B24\"' \$W/fn \
   && grep -q 'notify_register_dispatch(kMSBDWebAppEngineAgeExitName' \$W/fn \
   && grep -q 'MSBDWebAppGuardStart();' ../statusbar/MSBDWebAppHome.m"

check "WDGuardOpenRequest & WDGuardLaunch use Silent on background/suspended and typed bundleIdentifier getter" \
  "fn $M 'static void WDGuardOpenRequest(' && grep -q 'WDTypedObj(request, \"bundleIdentifier\", \"@16@0:8\")' \$W/fn && grep -q 'MSBDWebAppEngineBlocksOpenSilent(bundleID)' \$W/fn \
   && fn $M 'static void WDGuardActivate(' && grep -q 'WDTypedObj(app, \"bundleIdentifier\", \"@16@0:8\")' \$W/fn \
   && fn $M 'static BOOL WDGuardLaunch(' && grep -q 'MSBDWebAppEngineBlocksOpenSilent(identifier)' \$W/fn"

check "MSBDWindowCore.x: icon tap, open request (Silent for background), Cmd-Tab (both methods), launchApplication (Silent for suspended), App Switcher card, MilkyWay launch" \
  "awk '/^- \\(void\\)activateApplication:\\(id\\)app fromIcon:/{f=1} f{print} f&&/^}/{exit}' $WC > \$W/fn && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' \$W/fn \
   && awk '/^- \\(void\\)_handleOpenApplicationRequest:/{f=1} f{print} f&&/^}/{exit}' $WC > \$W/fn && grep -q 'background ? MSBDWebAppEngineBlocksOpenSilent(bundleID) : MSBDWebAppEngineBlocksOpen(bundleID)' \$W/fn \
   && awk '/^- \\(void\\)viewController:\\(id\\)vc selectedApplicationWithDisplayItem:/{f=1} f{print} f&&/^}/{exit}' $WC > \$W/fn && grep -q 'MSBDWebAppEngineBlocksOpen(b)' \$W/fn \
   && awk '/^- \\(void\\)launchCurrentSelectedApplication \\{/{f=1} f{print} f&&/^}/{exit}' $WC > \$W/fn && grep -q 'MSBDWebAppEngineBlocksOpen(b)' \$W/fn \
   && awk '/^- \\(BOOL\\)launchApplicationWithIdentifier:/{f=1} f{print} f&&/^}/{exit}' $WC > \$W/fn && grep -q 'suspended ? MSBDWebAppEngineBlocksOpenSilent(identifier) : MSBDWebAppEngineBlocksOpen(identifier)' \$W/fn \
   && fn $WC 'static BOOL DMCardTakes(' && grep -q 'MSBDWebAppEngineBlocksOpen(single)) return YES;' \$W/fn \
   && fn $WC 'MSBD_WINDOW_CORE_SHARED void DMLaunchAsWindow(' && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' \$W/fn"

order_ok() {   # $1 file, $2 needle1, $3 needle2 (plain substring match, no regex escaping pitfalls): needle1 appears before needle2
  awk -v a="$2" -v b="$3" 'index($0, a) && !i {i=NR} index($0, b) && !j {j=NR} END{exit !(i && j && i < j)}' "$1"
}

check "MSBDLegacyEngines.x: DMAerialTrigger guarded BEFORE DMAerialCheckItWorked (no gAerialNotWorking false trigger), Aerial SBIconView tap, DMZetsuLaunch, +triggerAerialForBundle:" \
  "fn $LE 'static void DMAerialTrigger(' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' 'DMAerialCheckItWorked(bundleID);' \
   && fn $LE '- (void)_handleTap {' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpen(tapped)) return;' 'DMNoteOpenedBeforeRestore' \
   && fn $LE 'static void DMZetsuLaunch(' && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' \$W/fn \
   && fn $LE '+ (void)triggerAerialForBundle:' && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' \$W/fn"

check "MSBDWindowState.x: DMOpenFullScreen guarded and DMRestoreStep skips blocked web apps silently before 12 s wait" \
  "fn $WS 'MSBD_WINDOW_CORE_SHARED void DMOpenFullScreen(' && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' \$W/fn \
   && fn $WS 'static void DMRestoreStep(' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpenSilent(bundle)' 'waited < 120'"

check "MSBDAppMenusHost.x: DMOpenApp guarded BEFORE DMNativeStepBackForOpen and DMWindowedLaunch guarded" \
  "fn $AM 'static void DMOpenApp(' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpen(bundleID)) return;' 'DMNativeStepBackForOpen' \
   && fn $AM 'static BOOL DMWindowedLaunch(' && grep -q 'MSBDWebAppEngineBlocksOpen(bundleID)) return YES;' \$W/fn"

check "Stage Manager & Mac Switcher: DMSMOpenRequest before Fit prompt, SBIconView taps (incl. modifier flags) before App Library close, silent restores & joins" \
  "fn $SP 'static void DMSMOpenRequest(' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpenSilent(bundle)' 'DMSMFitAskThen' \
   && fn $SP 'MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(' && grep -q 'MSBDWebAppEngineBlocksOpen(bundle)) return YES;' \$W/fn \
   && fn $SP 'MSBD_STAGE_MODULE_SHARED void DMSMJoinDesktop(' && grep -q 'MSBDWebAppEngineBlocksOpenSilent(ib)) continue;' \$W/fn \
   && fn $SM '- (void)_handleTap {' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpen(bundle)) return;' 'DMSMAddToStage' \
   && fn $SM 'static void DMSMIconTapMods(' && order_ok \$W/fn 'MSBDWebAppEngineBlocksOpen(bundle)) return;' 'DMSMAddToStage' \
   && fn $SD 'MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(' && grep -q 'MSBDWebAppEngineBlocksOpenSilent(b))' \$W/fn && ! grep -q 'MSBDWebAppEngineBlocksOpen(b)' \$W/fn \
   && fn $MS 'static NSString *DMMSWSMShowDesk(' && grep -q 'MSBDWebAppEngineBlocksOpenSilent(b))' \$W/fn && ! grep -q 'MSBDWebAppEngineBlocksOpen(b)' \$W/fn \
   && fn $MS 'static BOOL DMMSWSMJoin(' && grep -q 'MSBDWebAppEngineBlocksOpenSilent(ob)) continue;' \$W/fn"

check "Settings > Web Apps > Open listens for kMSBDWebAppEngineAgeBlockedName to avoid contradictory generic alert" \
  "fn $ST '- (void)msb_open {' && grep -q 'notify_register_dispatch(kMSBDWebAppEngineAgeBlockedName' \$W/fn"

[ $fails = 0 ] && echo "test-webappengineage: all checks and wiring pass" || { echo "test-webappengineage: FAILED"; exit 1; }
