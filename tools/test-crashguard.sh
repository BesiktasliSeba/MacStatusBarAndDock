#!/bin/bash
# Mac test of the crash guard's counting with the real helper (MacCrashBlame, built for the Mac) and the fixtures; then with the helper missing.
# (1.8.7.7: the real reports of issue #14 and our own -- strong, weak and other tweaks' crashes, the causes kept. CRASHGUARD_ROOT=<tree>: the guard
#  and its helper from there, e.g. the code before the fix, run on the real reports only: those checks must fail.)
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); R="$W/reports"; mkdir -p "$R" "$W/tweaks"
ROOT=${CRASHGUARD_ROOT:-$PWD/..}
HD="-DMSBD_CAUSE_FILE=\"$W/causes.txt\" -DMSBD_CHOICY_PREFS=\"$W/choicy.plist\" -DMSBD_BLAME_TWEAK_DIR=\"$W/tweaks\""   # (no tweak installed on the Mac)
clang -fobjc-arc -dynamiclib -framework Foundation $HD -o "$W/MacCrashBlame.dylib" "$ROOT/loader/CrashBlameHelper.m"
# (review of 1.8.7.7: another tweak's library that loads after ours -- the class a crash's reason names, not there when the start judges)
mkdir -p "$W/late"; printf '#import <Foundation/Foundation.h>\n@interface OtherTweakLateListener : NSObject\n@end\n@implementation OtherTweakLateListener\n@end\n' > "$W/late/late.m"
clang -fobjc-arc -dynamiclib -framework Foundation -o "$W/late/OtherTweakLate.dylib" "$W/late/late.m"
setup() {
  rm -rf "$R"/* "$W"/verdicts.txt; cp crash-fixtures/ours-in-faulting-thread.ips "$W/ours.ips"
  cp crash-fixtures/ours-in-faulting-thread.ips "$R/SpringBoard-2026-09-26-100000.ips"
  cp crash-fixtures/other-tweak.ips "$R/SpringBoard-2026-09-26-100100.ips"
  cp crash-fixtures/apple-only-our-class-in-reason.ips "$R/SpringBoard-2026-09-26-100200.ips"
  echo "garbage" > "$R/SpringBoard-2026-09-26-100300.ips"; touch -t 202609261004 "$R/SpringBoard-2026-09-26-100300.ips"   # (written long ago, a minute after its crash)
  cp crash-fixtures/ours-in-faulting-thread.ips "$R/SpringBoard.cpu_resource-2026-09-26-100400.ips"
}
# (1.8.7: the displays domain is a test one; the guard writes into it, so CoreFoundation is linked: the guard finds it loaded)
D="-DMSBD_DISP_DOMAIN=\"com.besiktasliseba.test-msbd.displays\" -DMSBD_GUARD_REPORTS=\"$R\" -DMSBD_GUARD_VERDICTS=\"$W/verdicts.txt\" -DMSBD_GUARD_RECORD=\"$W/record.txt\" -DMSBD_GUARD_RECENT=\"$W/recent.txt\" -DMSBD_GUARD_NOTICE_LIB=\"$W/missing-notice.dylib\" -DMSBD_GUARD_FILE=\"$W/guard.txt\" -DMSBD_CAUSE_FILE=\"$W/causes.txt\" -DMSBD_STEP_FILE=\"$W/step.txt\" -DMSBD_CRASHMAP=\"$W/missing-crashmap.txt\" -iquote $ROOT/common -DMSBD_TEST_GUARD_H=\"$ROOT/common/CrashGuard.h\" -DMSBD_TEST_LATE_LIB=\"$W/late/OtherTweakLate.dylib\""
setup; clang -Wall -Wno-unused-function -framework CoreFoundation $D -DMSBD_GUARD_BLAME_LIB="\"$W/MacCrashBlame.dylib\"" -o "$W/t1" test-crashguard.c && ${CRASHGUARD_ROOT:+env CRASHGUARD_REAL_ONLY=1} "$W/t1"
echo "   verdict file:"; sed 's/^/      /' "$W/verdicts.txt"
if [ -z "$CRASHGUARD_ROOT" ]; then
  setup; clang -Wall -Wno-unused-function -framework CoreFoundation $D -DMSBD_GUARD_BLAME_LIB="\"$W/missing.dylib\"" -DEXPECT_NO_HELPER -o "$W/t2" test-crashguard.c && "$W/t2"
fi
# (1.9.5.2: made to fail -- the notice after an update: never again, as before; for ever, whatever was shown; with the tweak on)
gbad() {   # $1 what, $2 the row that must fail, $3 sed for CrashGuard.h
  rm -rf "$W/mtf"; mkdir -p "$W/mtf"; cp ../common/CrashStep.h ../common/CrashReports.h "$W/mtf/"; sed -E "$3" ../common/CrashGuard.h > "$W/mtf/CrashGuard.h"
  cmp -s "$W/mtf/CrashGuard.h" ../common/CrashGuard.h && { echo "FAIL  made-to-fail ($1): the copy did not change"; exit 1; }
  setup; clang -Wall -Wno-unused-function -Wno-unused-variable -Wno-macro-redefined -framework CoreFoundation -iquote ../common $D -DMSBD_TEST_GUARD_H="\"$W/mtf/CrashGuard.h\"" -DMSBD_GUARD_BLAME_LIB="\"$W/MacCrashBlame.dylib\"" -o "$W/t4" test-crashguard.c
  "$W/t4" > "$W/t4.txt" || true
  if grep '^FAIL' "$W/t4.txt" | grep -qF "$2"; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; exit 1; fi
}
if [ -z "$CRASHGUARD_ROOT" ]; then
  gbad "no word after an update, as before" "a new version with the tweak off" 's/if \(t \&\& \(action == 2/if (0 \&\& (action == 2/'
  gbad "said with the tweak on too" "a new version with the tweak on" 's/ \&\& !MSBDGateWanted\(\)$//'
  gbad "said at every respring" "a respring of the same version" 's/ \&\& strcmp\(build, MSBD_BUILD_VERSION\) != 0//'
  gbad "the version noted is not read again" "a crash loop of the new version" 's/^        else if \(strncmp\(line, "update ", 7\) == 0.*$//'
  gbad "a part turned off says it too" "only a part was turned off" 's/\(action == 2 \|\| action == 3\) \&\& //'
fi
# (1.9.5.2: made to fail -- a report's time straight from its name, as before: the rows of the time zone must fail)
if [ -z "$CRASHGUARD_ROOT" ]; then
  mkdir -p "$W/mtf"; cp ../common/CrashGuard.h ../common/CrashStep.h "$W/mtf/"
  sed 's/return mtime > 0 \&\& t > mtime ? mtime : t;/return t;/' ../common/CrashReports.h > "$W/mtf/CrashReports.h"
  cmp -s "$W/mtf/CrashReports.h" ../common/CrashReports.h && { echo "FAIL  made-to-fail (a report's time straight from its name): the copy did not change"; exit 1; }
  setup; clang -Wall -Wno-unused-function -Wno-unused-variable -Wno-macro-redefined -framework CoreFoundation -iquote ../common $D -DMSBD_TEST_GUARD_H="\"$W/mtf/CrashGuard.h\"" -DMSBD_GUARD_BLAME_LIB="\"$W/MacCrashBlame.dylib\"" -o "$W/t3" test-crashguard.c
  "$W/t3" > "$W/t3.txt" || true
  if grep -q '^FAIL    after a flight to the west: still not one since 21:00' "$W/t3.txt" && grep -q '^FAIL    the reports of a stretch of time' "$W/t3.txt" && [ "$(grep -c '^FAIL' "$W/t3.txt")" -eq 3 ]; then echo "PASS  made-to-fail (a report's time straight from its name): caught"
  else echo "FAIL  made-to-fail (a report's time straight from its name): not caught as expected"; grep '^FAIL' "$W/t3.txt"; exit 1; fi
  # (... and a crash later than now counted, as before: a clock that was put right)
  cp ../common/CrashReports.h "$W/mtf/"; sed '/^    if (t > (long)time(NULL) + MSBD_GUARD_AHEAD) /d' ../common/CrashGuard.h > "$W/mtf/CrashGuard.h"
  cmp -s "$W/mtf/CrashGuard.h" ../common/CrashGuard.h && { echo "FAIL  made-to-fail (a crash later than now counts): the copy did not change"; exit 1; }
  setup; clang -Wall -Wno-unused-function -framework CoreFoundation -iquote ../common $D -DMSBD_TEST_GUARD_H="\"$W/mtf/CrashGuard.h\"" -DMSBD_GUARD_BLAME_LIB="\"$W/MacCrashBlame.dylib\"" -o "$W/t4" test-crashguard.c
  "$W/t4" > "$W/t4.txt" || true
  if grep -q '^FAIL    a report of three hours from now' "$W/t4.txt" && [ "$(grep -c '^FAIL' "$W/t4.txt")" -eq 1 ]; then echo "PASS  made-to-fail (a crash later than now counts): caught"
  else echo "FAIL  made-to-fail (a crash later than now counts): not caught as expected"; grep '^FAIL' "$W/t4.txt"; exit 1; fi
fi
defaults delete com.besiktasliseba.test-msbd >/dev/null 2>&1 || true
for d in com.besiktasliseba.test-msbd com.besiktasliseba.test-msbd.displays; do defaults read $d >/dev/null 2>&1 || rm -f ~/Library/Preferences/$d.plist; done
defaults delete com.besiktasliseba.test-msbd.displays >/dev/null 2>&1 || true; rm -f ~/Library/Preferences/com.besiktasliseba.test-msbd.displays.plist
rm -rf "$W"
