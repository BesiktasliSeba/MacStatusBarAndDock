#!/bin/bash
# test-restoreguard.sh: the windows of before a respring are not given up for a harmless reason (1.9.5). common/RestoreGuard.h's rules,
# common/CrashReports.h and the real code of the three restores (statusbar/MSBDWindowState.x DMRestoreWindows, statusbar/MSBDStageDesktops.x
# DMSMRestoreDesktopTick up to its decision, statusbar/MSBDMacSwitcher.m DMMSWSMBringBackOn) on a clock of the test's own (test-restoreguard.m): an
# iPad left locked for a night, a respring in the middle of a restore, and crash loops played to their end. Then the sites, then made-to-fail
# copies: each must fail.
# RGD_WIN=<file> RGD_SM=<file> RGD_TV=<file>: other sources, e.g. those of 1.9.4 (the test must fail on them).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); W=$(cd "${W:?}" && pwd -P) || exit 1   # (its real place: a folder named under /tmp, as on another machine, is sent on to itself by the test's own /tmp)
trap 'rm -rf "${W:?}"' EXIT
WIN=${RGD_WIN:-../statusbar/MSBDWindowState.x}; SM=${RGD_SM:-../statusbar/MSBDStageDesktops.x}; TV=${RGD_TV:-../statusbar/MSBDMacSwitcher.m}; RULE=../common/RestoreGuard.h; REP=../common/CrashReports.h
rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
build() {   # $1 RestoreGuard.h, $2 CrashReports.h, $3 MSBDWindowState.x, $4 MSBDStageDesktops.x, $5 MSBDMacSwitcher.m, $6 work dir
  local d=$6 defs=""
  rm -rf "${d:?}/t"; mkdir -p "$d/t/tools" "$d/t/common"
  cp test-restoreguard.m "$d/t/tools/" && cp "$1" "$d/t/common/RestoreGuard.h" && cp "$2" "$d/t/common/CrashReports.h" || return 1
  { fn "$3" 'static BOOL DMRestoreCrashedAt(double at) {'; fn "$3" 'static void DMRestoreWindows(int attempt) {'; } > "$d/t/tools/rgd-win.inc"
  { fn "$4" 'static BOOL DMSMRestoreCrashedAt(double at) {'; fn "$4" 'MSBD_STAGE_MODULE_SHARED int DMSMRestoreMarkLook(const char *mark, int *ends) {'
    awk 'index($0, "MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void) {") == 1 {f=1} f {print} f && / says = DMSMRestoreMarkLook/ {m=1} f && /^    gSMRestoreDone = YES;/ {if (m) print "    SimDesk(says, ends);"; print "}"; exit}' "$4"; } > "$d/t/tools/rgd-sm.inc"
  { grep '^static int gMSWTVAsked' "$5"; grep '^static CFTimeInterval gMSWTVFreeAt' "$5"; grep '^static CFTimeInterval gMSWTVLeftOutAt' "$5"; fn "$5" 'static int DMMSWSMBackSays(CFTimeInterval now) {'
    fn "$5" 'static BOOL DMMSWSMBringBackOn(DMMSWModel *m, CFTimeInterval now) {'; } > "$d/t/tools/rgd-tv.inc"
  grep -q '^MSBD_STAGE_MODULE_SHARED int DMSMRestoreMarkLook(' "$d/t/tools/rgd-sm.inc" || defs="-DRGD_SM_OLD"
  grep -q '^static BOOL DMRestoreCrashedAt(' "$d/t/tools/rgd-win.inc" || defs="-DRGD_OLD"
  # shellcheck disable=SC2086
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Werror $defs -framework Foundation -o "$d/t/run" "$d/t/tools/test-restoreguard.m" 2> "$d/cc.txt"
}
export RGD_TMP=$W
echo "== the rules and the real code"
if build "$RULE" "$REP" "$WIN" "$SM" "$TV" "$W"; then "$W/t/run" || rc=1; else head -20 "$W/cc.txt"; echo "FAIL  test-restoreguard.m does not build"; rc=1; fi
[ -z "${RGD_WIN:-}${RGD_SM:-}${RGD_TV:-}" ] || exit $rc

echo "== the sites"
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "a restore that is through takes its mark away, the one that gives up after 120 s too" \
  "fn $WIN 'static void DMFinishRestore(' | grep -q '^    unlink(MSBD_RESTORE_MARK);' && fn $WIN 'static void DMRestoreWindows(' | grep -q '(120.0 \* NSEC_PER_SEC).*unlink(MSBD_RESTORE_MARK);'"
site "the mark's file is the one the release check knows (tools/verify-release.sh)" \
  "grep -q '^#define MSBD_RESTORE_MARK \"/tmp/macstatusbar-restore-guard\"' $RULE && grep -q 'macstatusbar-(restore-guard|' verify-release.sh"
site "nothing else writes or reads that file" "[ \$(cat ../statusbar/*.x ../statusbar/*.m ../statusbar/*.h | grep -c 'macstatusbar-restore-guard') = 0 ]"
site "the saving of the windows waits for the restore (DMSaveWindowState)" "fn $WIN 'static void DMSaveWindowState(void) {' | grep -q '^    if (!gWindowSaveOn || gRestoringWindows'"
tick() { awk 'index($0, "MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
site "Stage Manager's desktop: left out before anything is asked for, and both requests write the mark first" \
  "tick $SM | awk '/^    if \(says == MSBDRestoreSkip\) \{.*return; \}\$/{a=NR} /MSBDRestoreMarkWrite\(MSBD_SM_RESTORE_MARK, ends \+ 1\);/{w[++n]=NR} /DMMSWSMShowDesk\(DMMSWCurId/{r1=NR} /DMSMRequestOn\(identity, @\"MSBDRestoreDesktop\"/{r2=NR} END{exit !(a && n == 2 && a < w[1] && w[1] < r1 && r1 < w[2] && w[2] < r2)}'"
site "  ... each mark goes 20 s later, nothing else touches that file" \
  "[ \$(tick $SM | grep -c '(20.0 \* NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(MSBD_SM_RESTORE_MARK); });') = 2 ] && [ \$(cat ../statusbar/*.x ../statusbar/*.m ../statusbar/*.h | grep -c 'macstatusbar-smrestore-guard') = 0 ] && grep -q '^#define MSBD_SM_RESTORE_MARK \"/tmp/macstatusbar-smrestore-guard\"' $RULE && grep -q 'smrestore-guard|' verify-release.sh"

site "another display's desktop: its mark's file is the one the release check knows, and nothing else touches it" \
  "grep -q '^#define MSBD_TV_RESTORE_MARK \"/tmp/macstatusbar-mswtv-guard\"' $RULE && grep -q 'mswtv-guard)' verify-release.sh && [ \$(cat ../statusbar/*.x ../statusbar/*.m ../statusbar/*.h | grep -c 'macstatusbar-mswtv-guard') = 0 ] && [ \$(cat ../statusbar/*.x ../statusbar/*.m ../statusbar/*.h | grep -c 'MSBD_TV_RESTORE_MARK') = 3 ]"

echo "== made-to-fail copies"
export RGD_QUIET=1
n=0
bad() {   # $1 what, $2 rule|rep|win|sm|tv, $3 sed: the copy must build and the test must fail on it
  local r=$RULE p=$REP w=$WIN s=$SM t=$TV src c
  n=$((n + 1)); c="$W/bad.src"
  case $2 in rule) src=$RULE; r=$c ;; rep) src=$REP; p=$c ;; win) src=$WIN; w=$c ;; sm) src=$SM; s=$c ;; tv) src=$TV; t=$c ;; esac
  sed -E "$3" "$src" > "$c"
  if cmp -s "$src" "$c"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$r" "$p" "$w" "$s" "$t" "$W"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t/run" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "a restore that waits for the unlock is given up after 20 min (1.9.4)" win 's/^        int mine = \+\+generation;/        if (now - waitStart > 1200.0) { gWindowSaveOn = YES; return; }\n&/'
bad "every saved app is started in the dark on an iPad without a passcode, as up to 1.9.5.2" win 's/BOOL asleep = !locked \&\& \(gDMScreenOff \|\| DMCoverSheetShown\(\)\);/BOOL asleep = NO;/'
bad "behind the Lock Screen it is looked at every 2 s only (a first state of 1.9.5.3)" win 's/asleep \&\& !gDMScreenOff \&\& now - waitStart < 5\.0 \? 0\.25 : 2\.0/2.0/'
bad "four looks a second as long as the Lock Screen stays (a first state of 1.9.5.3)" win 's/ \&\& now - waitStart < 5\.0 \? 0\.25/ ? 0.25/'
bad "the looks never end" rule 's/\(!locked \|\| sinceNote <= kMSBDRestoreLooksFor\)/1/'
bad "looks with the screen off" rule 's/return !screenOff && /return /'
bad "a menu open at the unlock ends the looks too" rule 's/\(!locked \|\| sinceNote <= kMSBDRestoreLooksFor\)/sinceNote <= kMSBDRestoreLooksFor/'
bad "a note does not start the looks again" win 's/waitStart = CACurrentMediaTime\(\); generation\+\+;/generation++;/g'
bad "any end counts as a crash (1.9.4)" win 's/ends >= 0 && DMRestoreCrashedAt\(markAt\)/ends >= 0/'
bad "no crash counts" win 's/ends >= 0 && DMRestoreCrashedAt\(markAt\)/0/'
bad "the report is not waited for" rule 's/^#define kMSBDRestoreReportBy 8.0/#define kMSBDRestoreReportBy 0.0/'
bad "ends without a report are tried for ever" rule 's/^#define kMSBDRestoreEndsMax 2 /#define kMSBDRestoreEndsMax 99 /'
bad "the first end without a report counts" rule 's/^#define kMSBDRestoreEndsMax 2 /#define kMSBDRestoreEndsMax 1 /'
bad "the ends are not kept in the mark" win 's/MSBDRestoreMarkWrite\(MSBD_RESTORE_MARK, ends \+ 1\);/MSBDRestoreMarkWrite(MSBD_RESTORE_MARK, 0);/'
bad "a skipped restore leaves its mark" win 's/^        unlink\(MSBD_RESTORE_MARK\); gWindowSaveOn = YES; return;/        gWindowSaveOn = YES; return;/'
bad "a crash long after the restore counts" win 's/, at, at \+ kMSBDRestoreEndsIn\)/, at, at + 1e9)/'
bad "a crash from before the restore counts" win 's/"SpringBoard", at, at/"SpringBoard", at - 1e6, at/'
bad "a report of another kind counts" rep 's/ \|\| e->d_name\[n\] != .-./ || !e->d_name[n]/'
bad "Safe Mode's file does not count" win 's/access\("\/var\/mobile\/.eksafemode", F_OK\) == 0/0/'
bad "Stage Manager: the time counts from the start (1.9.4)" sm 's/MSBDRestoreTimeOver\(&usedFrom, CACurrentMediaTime\(\)\)/age > 1200.0/'
bad "Stage Manager: the time counts while it is locked" sm 's/^    if \(gDMScreenOff \|\| DMSMHomeUILocked\(\) \|\| DMCoverSheetShown\(\) \|\| gOverlay\) return;/    { static double u; if (MSBDRestoreTimeOver(\&u, CACurrentMediaTime())) { gSMRestoreDone = YES; gDMWindowsRoomPending = -1; return; } }\n&/'
bad "Stage Manager: no end to the time" rule 's/return now - \*usedFrom > kMSBDRestoreLooksFor;/return 0;/'
bad "Stage Manager: the time stands still while it is switched off (1.9.5 before 24 Dec)" sm 's/^    if \(!DMSMFree\(\)\) \{ if \(usedFrom .*$/    if (!DMSMFree()) return;/'
bad "Stage Manager: switched off, the time counts while the iPad is locked" sm 's/ \&\& age > 12\.0 \&\& !gDMScreenOff \&\& !DMSMHomeUILocked\(\) \&\& !DMCoverSheetShown\(\)\) usedFrom/ \&\& age > 12.0) usedFrom/'
bad "Stage Manager: switched off, the time counts from the first look" sm 's/ \&\& age > 12\.0 \&\& / \&\& age > 0 \&\& /'
bad "Stage Manager: any end counts as a crash (1.9.5)" sm 's/\*ends >= 0 && DMSMRestoreCrashedAt\(at\)/*ends >= 0/'
bad "Stage Manager: no crash counts" sm 's/\*ends >= 0 && DMSMRestoreCrashedAt\(at\)/0/'
bad "Stage Manager: the report is not waited for" sm 's/^    if \(says == MSBDRestoreWait\) return;/    if (says == MSBDRestoreWait) says = MSBDRestoreGo;/'
bad "Stage Manager: iPadOS 18's number of windows left to the watcher (up to 1.9.5.2)" sm 's/^    if \(gSMLimitLater\) DMSMLimitTick\(\);$//'
bad "Stage Manager: a skipped desktop leaves its mark" sm 's/^    if \(says == MSBDRestoreSkip\) unlink\(mark\);//'
bad "Stage Manager: a crash long after it counts" rule 's/^#define kMSBDSMRestoreEndsIn 30.0/#define kMSBDSMRestoreEndsIn 1e9/'
bad "another display: a mark of this start is asked about" tv 's/^    if \(gMSWTVAsked\) return MSBDRestoreGo;//'
bad "another display: the report is not waited for" tv 's/^    if \(says == MSBDRestoreWait\) return NO;/    if (says == MSBDRestoreWait) says = MSBDRestoreGo;/'
bad "another display: the minute counted from the connection alone (1.9.5)" tv 's/^    if \(!gMSWTVFreeAt && gSMRestoreDone\) gMSWTVFreeAt = /    if (!gMSWTVFreeAt) gMSWTVFreeAt = /'
bad "another display: ... from the unlock alone" tv 's/now - MAX\(m->connectedAt, gMSWTVFreeAt\) > 60\.0/now - gMSWTVFreeAt > 60.0/'
bad "another display: a minute after the iPad's own was given up too" sm 's/gSMRestoreDone = gSMRestoreTimedOut = YES;/gSMRestoreDone = YES;/'
bad "another display: no limit" tv 's/now - MAX\(m->connectedAt, gMSWTVFreeAt\) > 60\.0/0/'
bad "another display: only the first of two is left out" tv 's/^    if \(gMSWTVLeftOutAt && .*$//'
bad "another display: left out for good" tv 's/now - gMSWTVLeftOutAt < 60\.0/now >= gMSWTVLeftOutAt/'
bad "another display: the first request takes the second one's mark away" tv 's/if \(mine == gMSWTVAsked\) \{/if (mine) {/'
bad "another display: the ends are not kept in the mark" tv 's/else gMSWTVEnds = ends \+ 1;/else gMSWTVEnds = 0;/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-restoreguard: PASS" || echo "test-restoreguard: FAIL"
exit $rc
