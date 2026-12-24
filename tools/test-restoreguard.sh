#!/bin/bash
# test-restoreguard.sh: the windows of before a respring are not given up for a harmless reason (1.9.5). common/RestoreGuard.h's rules,
# common/CrashReports.h and the real code of the two restores (statusbar/MSBDWindowState.x DMRestoreWindows, statusbar/MSBDStageDesktops.x
# DMSMRestoreDesktopTick up to its decision) on a clock of the test's own (test-restoreguard.m): an iPad left locked for a night, a respring in the
# middle of a restore, and crash loops played to their end. Then the sites, then made-to-fail copies: each must fail.
# RGD_WIN=<file> RGD_SM=<file>: other sources, e.g. those of 1.9.4 (the test must fail on them).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
WIN=${RGD_WIN:-../statusbar/MSBDWindowState.x}; SM=${RGD_SM:-../statusbar/MSBDStageDesktops.x}; RULE=../common/RestoreGuard.h; REP=../common/CrashReports.h
rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
build() {   # $1 RestoreGuard.h, $2 CrashReports.h, $3 MSBDWindowState.x, $4 MSBDStageDesktops.x, $5 work dir
  local d=$5 defs=""
  rm -rf "${d:?}/t"; mkdir -p "$d/t/tools" "$d/t/common"
  cp test-restoreguard.m "$d/t/tools/" && cp "$1" "$d/t/common/RestoreGuard.h" && cp "$2" "$d/t/common/CrashReports.h" || return 1
  { fn "$3" 'static BOOL DMRestoreCrashedAt(double at) {'; fn "$3" 'static void DMRestoreWindows(int attempt) {'; } > "$d/t/tools/rgd-win.inc"
  awk 'index($0, "MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void) {") == 1 {f=1} f {print} f && /^    gSMRestoreDone = YES;/ {print "}"; exit}' "$4" > "$d/t/tools/rgd-sm.inc"
  grep -q '^static BOOL DMRestoreCrashedAt(' "$d/t/tools/rgd-win.inc" || defs="-DRGD_OLD"
  # shellcheck disable=SC2086
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Werror $defs -framework Foundation -o "$d/t/run" "$d/t/tools/test-restoreguard.m" 2> "$d/cc.txt"
}
export RGD_TMP=$W
echo "== the rules and the real code"
if build "$RULE" "$REP" "$WIN" "$SM" "$W"; then "$W/t/run" || rc=1; else head -20 "$W/cc.txt"; echo "FAIL  test-restoreguard.m does not build"; rc=1; fi
[ -z "${RGD_WIN:-}${RGD_SM:-}" ] || exit $rc

echo "== the sites"
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "a restore that is through takes its mark away, the one that gives up after 120 s too" \
  "fn $WIN 'static void DMFinishRestore(' | grep -q '^    unlink(MSBD_RESTORE_MARK);' && fn $WIN 'static void DMRestoreWindows(' | grep -q '(120.0 \* NSEC_PER_SEC).*unlink(MSBD_RESTORE_MARK);'"
site "the mark's file is the one the release check knows (tools/verify-release.sh)" \
  "grep -q '^#define MSBD_RESTORE_MARK \"/tmp/macstatusbar-restore-guard\"' $RULE && grep -q 'macstatusbar-(restore-guard|' verify-release.sh"
site "nothing else writes or reads that file" "[ \$(cat ../statusbar/*.x ../statusbar/*.m ../statusbar/*.h | grep -c 'macstatusbar-restore-guard') = 0 ]"
site "the saving of the windows waits for the restore (DMSaveWindowState)" "fn $WIN 'static void DMSaveWindowState(void) {' | grep -q '^    if (!gWindowSaveOn || gRestoringWindows'"

echo "== made-to-fail copies"
export RGD_QUIET=1
n=0
bad() {   # $1 what, $2 rule|rep|win|sm, $3 sed: the copy must build and the test must fail on it
  local r=$RULE p=$REP w=$WIN s=$SM src c
  n=$((n + 1)); c="$W/bad.src"
  case $2 in rule) src=$RULE; r=$c ;; rep) src=$REP; p=$c ;; win) src=$WIN; w=$c ;; sm) src=$SM; s=$c ;; esac
  sed -E "$3" "$src" > "$c"
  if cmp -s "$src" "$c"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$r" "$p" "$w" "$s" "$W"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t/run" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "a restore that waits for the unlock is given up after 20 min (1.9.4)" win 's/^        int mine = \+\+generation;/        if (now - waitStart > 1200.0) { gWindowSaveOn = YES; return; }\n&/'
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
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-restoreguard: PASS" || echo "test-restoreguard: FAIL"
exit $rc
