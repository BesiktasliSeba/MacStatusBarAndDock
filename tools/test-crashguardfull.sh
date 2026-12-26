#!/bin/bash
# test-crashguardfull.sh -- the crash guard's files with the disk full (653). The guard writes its mark, the verdicts it keeps, its record and the list of
# the parts it leaves off beside the old file and renames them into place. Whether the bytes were written was never asked: with the disk full an empty
# file took the place of the good one. The row of early starts then began anew at every start, so a crash loop never ended. Now the old file stays.
# The guard's own code in test-crashguardfull.c, with a helper that names a part for one report. CRASHGUARD_H=<file>: another copy of the guard (e.g.
# the code before the fix: it must fail). Without it, made-to-fail copies follow.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
G0=${CRASHGUARD_H:-../common/CrashGuard.h}; rc=0
cat > "$W/helper.c" <<'C'
#include <stdio.h>
int MSBDTestJudged;
int MSBDCrashJudge(const char *p, char *b, size_t n, char *c, size_t cn) { MSBDTestJudged++; snprintf(b, n, "MacStatusBarApps"); if (c && cn) snprintf(c, cn, "a cause\tDMSome + 1\t"); return 1; }
int MSBDCrashFeature(const char *p, const char *m, char *a, size_t n, char *d, size_t dn) { snprintf(a, n, "part MacStatusBarApps - - 0 its part the apps|the apps"); if (dn) d[0] = 0; return 1; }
int MSBDCrashPid(const char *p) { return -1; }
C
clang -dynamiclib -o "$W/helper.dylib" "$W/helper.c" || exit 1
mkdir -p "$W/reports"; echo x > "$W/reports/SpringBoard-$(date +%Y-%m-%d-%H%M%S).ips"
build() {   # $1 the guard's header (as the test includes it), $2 the program
  clang -Wall -Wno-unused-function -iquote ../common -DMSBD_TEST_GUARD_H="\"$1\"" \
    -DMSBD_GUARD_FILE="\"$W/f/guard.txt\"" -DMSBD_GUARD_REPORTS="\"$W/reports\"" -DMSBD_GUARD_VERDICTS="\"$W/f/verdicts.txt\"" \
    -DMSBD_GUARD_RECORD="\"$W/f/record.txt\"" -DMSBD_GUARD_RECENT="\"$W/recent.txt\"" -DMSBD_GUARD_NOTICE_LIB="\"$W/missing-notice.dylib\"" \
    -DMSBD_GUARD_BLAME_LIB="\"$W/helper.dylib\"" -DMSBD_STEP_FILE="\"$W/f/step.txt\"" -DMSBD_CRASHMAP="\"$W/missing-crashmap.txt\"" -DMSBD_CAUSE_FILE="\"$W/causes.txt\"" \
    -DMSBD_DISP_DOMAIN="\"com.besiktasliseba.test-crashguardfull.displays\"" \
    -o "$2" test-crashguardfull.c
}
run() { rm -rf "$W/f"; mkdir -p "$W/f"; "$1" "$W/f"; }
build "$G0" "$W/t" || exit 1
run "$W/t" || rc=1
if awk '/MSBDCrashGuardStart\(\);/{a=NR} /MSBDGuardNoticeLoad\(\);/{b=NR} /int noRoom = \(kind & kSpringBoard\) && MSBDGuardNoRoom\(\);/{r=NR} /int rowsOnly = noRoom \? !MSBDGateSay\(0\) : kind && /{c=NR} /for \(size_t i = 0; i < sizeof\(kPayloads\)/{d=NR} END{exit !(a && b && c && d && r == c - 1 && a < b && b < c && c < d)}' ../loader/Loader.c \
  && grep -qF 'gNoticeNoRoom = getenv(MSBD_GUARD_NO_ROOM_ENV) != NULL;' ../loader/CrashNotice.m; then echo "PASS  the loader asks before it loads the parts, and the notice says why"; else echo "FAIL  the loader or the notice does not know of a full disk"; rc=1; fi
if [ -z "$CRASHGUARD_H" ]; then
  mtf() {   # $1 name, $2 the header to change, $3 sed
    rm -rf "$W/mtf"; mkdir -p "$W/mtf"; cp ../common/CrashGuard.h ../common/CrashStep.h ../common/CrashReports.h "$W/mtf/"; sed -E "$3" "../common/$2" > "$W/mtf/$2"
    cmp -s "$W/mtf/$2" "../common/$2" && { echo "FAIL  made-to-fail ($1): the copy did not change"; rc=1; return; }
    build "$W/mtf/CrashGuard.h" "$W/tm" || { echo "FAIL  made-to-fail ($1): did not build"; rc=1; return; }
    run "$W/tm" > "$W/m.txt" 2>&1; if grep -q '^FAIL' "$W/m.txt" && grep -q '^test-crashguardfull: ' "$W/m.txt"; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; rc=1; fi
  }
  mtf "a file is renamed into place whatever was written, as up to 1.9.5.2" CrashGuard.h 's/if \(!bad \&\& rename\(from, to\) == 0\)/if (rename(from, to) == 0)/'
  mtf "only a write that failed at once is seen, not one at the end" CrashGuard.h 's/if \(fclose\(f\) != 0\) \{ if \(!bad\) why = errno; bad = 1; \}/fclose(f);/'
  mtf "an earlier start's mark stays after 60 s" CrashGuard.h 's/ \&\& !gMSBDGuardMarkOld\)\) return;/)) return;/'
  mtf "the second loader loads its half (681, 705)" CrashGuard.h 's/    if \(full \&\& atoi\(full\) == getpid\(\)\) \{.*$//'
  mtf "  ... also when only the mark did not fit" CrashGuard.h 's/    if \(gMSBDGuardNoRoom\) MSBDGuardFullSay\(\);//'
  mtf "a full disk is not told to the loader" CrashGuard.h 's/    if \(gMSBDGuardMarkOld\) gMSBDGuardNoRoom = MSBD_GUARD_IS_NO_ROOM\(errno\);//'
  mtf "any mark that cannot be written keeps the tweak off" CrashGuard.h 's/if \(!f\) \{ gMSBDGuardNoRoom = MSBD_GUARD_IS_NO_ROOM\(errno\); return; \}/if (!f) { gMSBDGuardNoRoom = 1; return; }/'
  mtf "an early start is judged with no room for its mark (1.9.5.3 before 680)" CrashGuard.h 's/ \&\& !MSBDGuardHasRoom\(\)\) \{/ \&\& 0) {/'
  mtf "the second loader judges again where the first could not write" CrashGuard.h 's/if \(judged \&\& atoi\(judged\) == getpid\(\)\)/if (0 \&\& judged)/'
  mtf "the half-written file stays" CrashGuard.h 's/^    unlink\(from\);$//'
  mtf "the list of the parts left off as before" CrashStep.h 's/MSBDGuardFilePut\(f, MSBD_STEP_FILE "\.new", MSBD_STEP_FILE\);/fclose(f); rename(MSBD_STEP_FILE ".new", MSBD_STEP_FILE);/'
fi
[ $rc = 0 ] && echo "test-crashguardfull: all pass" || echo "test-crashguardfull: FAILED"
exit $rc
