#!/bin/bash
# Mac test: the Charge Limit's job (1.8.6): one job at a time (an unknown argument refused, a second job ends without touching anything) and a
# charge setting changed in Settings planned again at once (Run on Power Adapter off above the limit comes down without waiting out the cut's
# 30 minutes). 1.8.8.1 BATTWHY: why iPad is not charging on the adapter, published with the state (KT's 7 W A12Z, a PMU brick, the job's own
# hold, another process's hold, full; can't pause charging kept after full). The job runs on a simulated iPad (chargejob-sim.h); plus the wiring.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" \
  -framework Foundation -o "$W/t" test-chargeplan.m
SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined"
fi
clang -O1 -g $SAN_FLAGS -fno-omit-frame-pointer -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 \
  -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" -framework Foundation -o "$W/t-san" test-chargeplan.m
clang -fobjc-arc -DMSBD_CHARGE_WEAK_SLEEP_SHIPPED=0 -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 \
  -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" -framework Foundation -o "$W/t-held" test-chargeplan.m
fails=0
for s in args help second roaoff roaon roaoffsoc weak weakpmu weakours otherhold holdend holdendsoc holdendpmu holdendweak spike full cantholdfull idletelemetry resumeband silentpowerd fullnowhold bootnil weaksleep weaksleepfloor weaksleepposthold; do
  echo "-- $s"
  rm -rf "$W/state" "$W/msbdcharge.log"
  "$W/t" $s || fails=1
done
for s in weaksleep weaksleepfloor weaksleepposthold otherhold; do
  rm -rf "$W/state" "$W/msbdcharge.log"
  "$W/t-san" $s >/dev/null || { echo "FAIL  ASAN/UBSAN $s"; fails=1; }
done
M=../chargehelper/main.m
check() { if "${@:2}"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the job's lock is an exclusive, non-blocking flock on a file in its state folder, kept for its life" bash -c "grep -q 'flock(f, LOCK_EX | LOCK_NB)' $M && grep -q 'kStateDir \"/chargelimit.lock\"' $M"
check "  ... taken before ResetCharging, the job's first lever (and by --reset before its own)" bash -c "awk '/^int main\\(/,0' $M | grep -E 'if \\(!JobLockTake\\(\\)\\)|ResetCharging\\(nil, NO, NO\\)' | head -1 | grep -q 'JobLockTake' && awk '/^int main\\(/,0' $M | grep -E 'jobRuns = !JobLockTake\\(\\)|ResetCharging\\(@\"--reset\"' | head -1 | grep -q 'JobLockTake'"
# (1.9.5.3.1) the lock is root's alone: flock asks for no write access, so whoever could open the file for reading could hold it, and the job then ended at every
# start. The real JobLockTake on a folder of its own: a lock that an earlier version made (0644) is 0600 after the take, and a new one is made so.
lock_row() {   # $1 main.m, $2 dir: 0 when the lock is right
  mkdir -p "$2" || return 1
  { printf '#import <Foundation/Foundation.h>\n#include <sys/file.h>\n#include <sys/stat.h>\n#include <sys/wait.h>\n#include <fcntl.h>\n#include <unistd.h>\n#define kStateDir "%s/state"\n' "$2"
    awk 'index($0, "static BOOL JobLockTake(void) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$1"
    cat <<'EOM'
static int Mode(void) { struct stat s; return stat(kStateDir "/chargelimit.lock", &s) == 0 ? (int)(s.st_mode & 07777) : -1; }
static int Second(void) { pid_t p = fork(); if (!p) { int f = open(kStateDir "/chargelimit.lock", O_RDONLY); _exit(f >= 0 && flock(f, LOCK_EX | LOCK_NB) == 0 ? 1 : 0); } int st = 0; waitpid(p, &st, 0); return WEXITSTATUS(st); }
int main(int argc, char **argv) {
    umask(022); mkdir(kStateDir, 0755); unlink(kStateDir "/chargelimit.lock");
    if (argc > 1) { int f = open(kStateDir "/chargelimit.lock", O_RDWR | O_CREAT, 0644); fchmod(f, 0644); close(f); if (Mode() != 0644) return 3; }
    if (!JobLockTake() || !JobLockTake()) return 4;   // (asked twice: still ours)
    if (Mode() != 0600) return 5;
    return Second() ? 6 : 0;   // (and it is held: a second one does not get it)
}
EOM
  } > "$2/lock.m"
  clang -fobjc-arc -Wall -framework Foundation -o "$2/lock" "$2/lock.m" || return 9
  "$2/lock" old && "$2/lock"
}
check "the lock of an earlier version (0644) is root's alone (0600) after the take, a new one is made so, and it is held" lock_row "$M" "$W/lock"
sed 's/^    if (f >= 0) fchmod(f, 0600);$//' "$M" > "$W/lock-nochmod.m"
check "  ... made to fail: the earlier version's lock left as it is" bash -c "! cmp -s '$M' '$W/lock-nochmod.m'"
if lock_row "$W/lock-nochmod.m" "$W/lock2"; then echo "FAIL  altered copy not caught: no fchmod"; fails=1; else echo "PASS  altered copy caught: no fchmod"; fi
sed 's/^    if (f >= 0) fchmod(f, 0600);$//; s/O_RDWR | O_CREAT | O_CLOEXEC, 0600)/O_RDWR | O_CREAT | O_CLOEXEC, 0644)/' "$M" > "$W/lock-open.m"
if lock_row "$W/lock-open.m" "$W/lock3"; then echo "FAIL  altered copy not caught: the lock as up to 1.9.5.3"; fails=1; else echo "PASS  altered copy caught: the lock as up to 1.9.5.3"; fi
check "an unknown argument: usage, exit 2" grep -q 'return help ? 0 : 2;' "$M"
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$M"; }   # one function of main.m, from its first line to its closing brace
why() {   # (1.8.8.1) the reason by the tested rule only, from the look's reading, published with the state; its own hold and cut never get one
  local e='static void Evaluate(NSString *why) {'
  fn "$e" | grep -qF 'int whyNot = MSBDBattWhyDecide(wi);' && fn "$e" | grep -qF 'Publish(MSBDChargeStateWord(st, holdAt, plugged) | MSBDChargeWhyBits(whyNot, wi.watts));' &&
  fn "$e" | grep -qF 'MSBDBattWhyOurs(&gWhyClock, now, st == kMSBDChargeStateOnHold || st == kMSBDChargeStateComingDown || st == kMSBDChargeStateUnstable);' &&
  fn "$e" | grep -qF 'MSBDBattWhyIn wi = WhyIn(b, onAdapterNow);' && fn "$e" | grep -qF 'MSBDBattWhyTimes(&gWhyClock, now, &wi);' &&
  fn "$e" | grep -qF 'MSBDBattWhyTick(&gWhyClock, now, onAdapterNow && wi.charging == 0 && !MSBDBattWhyCharging(wi), wi.ampKnown ? wi.amp <= MSBD_WHY_DRAIN_MA : -1);' &&
  fn "$e" | awk '/MSBDBattWhyOurs\(/{a=NR} /MSBDBattWhyTick\(/{b=NR} /MSBDBattWhyTimes\(/{c=NR} /MSBDBattWhyDecide\(wi\)/{d=NR} END{exit !(a && b > a && c > b && d > c)}' &&
  fn "$e" | grep -qF 'int onAdapterNow = plugged && !ourCut && !CutShown(b);' && [ "$(grep -c 'MSBDBattWhyDecide(' "$M")" = 1 ] &&
  [ "$(grep -c 'Publish(MSBDChargeStateWord(' "$M")" = 1 ] && fn 'int main(' | grep -qF 'MSBDBattWhyName(MSBDChargeWordWhy(w))'
}
check "why iPad is not charging: decided by common/ChargeWhy.h from the look's own reading and its clock (the job's hold ending, how long), published with the state (the one state publish), said by --status" why
check "no em dash in the reason's files" bash -c "! grep -q \$'\\xe2\\x80\\x94' ../common/ChargeWhy.h ../common/ChargeLimit.h ../chargehelper/main.m test-chargeplan.m"
check "weak power: feature marker present when MSBD_CHARGE_WEAK_SLEEP_SHIPPED=1 and compiled out when 0" bash -c "LC_ALL=C grep -qaF 'msbd-feature:charge-weak-adapter-sleep' '$W/t' && ! LC_ALL=C grep -qaF 'msbd-feature:charge-weak-adapter-sleep' '$W/t-held'"
check "power-source callbacks filter unchanged readings via MSBDChargePowerShouldEvaluate while keeping IOPSNotificationCreateRunLoopSource and the 60 s / 900 s timer" bash -c "grep -q 'IOPSNotificationCreateRunLoopSource(PowerSourceChanged, NULL)' $M && grep -q 'MSBDChargePowerShouldEvaluate(' $M && ! grep -q 'DISPATCH_TIME_FOREVER' $M && grep -q 'if (!b) { SetTimer(1);' $M"

# made-to-fail copies for callback filter, safety timer, and transient nil retry
COMMON_DIR=$(cd ../common && pwd)
mutate_plan() {
  local name=$1 which=$2 old=$3 new=$4 scen=$5 d="$W/m-$1"
  mkdir -p "$d/tools" "$d/chargehelper" "$d/common"
  cp chargejob-sim.h test-chargeplan.m "$d/tools/"
  cp ../chargehelper/main.m "$d/chargehelper/main.m"
  for f in "$COMMON_DIR"/*; do ln -s "$f" "$d/common/"; done
  rm "$d/common/ChargeLimit.h" && cp ../common/ChargeLimit.h "$d/common/ChargeLimit.h"
  local target="$d/chargehelper/main.m"
  [ "$which" = ChargeLimit.h ] && target="$d/common/ChargeLimit.h"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); o,n=sys.argv[2],sys.argv[3]
if s.count(o)!=1: sys.exit(3)
open(sys.argv[1],"w").write(s.replace(o,n,1))' "$target" "$old" "$new" || { echo "FAIL  mutant $name target missing"; fails=1; return; }
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$d/state\"" -DkLogFile="\"$d/msbdcharge.log\"" \
    -framework Foundation -o "$d/t" "$d/tools/test-chargeplan.m" 2>"$d/cc.txt" || { cat "$d/cc.txt"; echo "FAIL  mutant $name did not build"; fails=1; return; }
  if "$d/t" "$scen" >/dev/null 2>&1; then echo "FAIL  mutant not caught: $name ($scen)"; fails=1; else echo "PASS  made-to-fail copy caught: $name ($scen)"; fi
}
mutate_plan unfiltered-telemetry main.m 'if (!MSBDChargePowerShouldEvaluate(&gLastPowerSnap, &cur, gLastEvalAt, now, gTimerFast == 1, PowerTimedDue(now))) return;' 'if (0) return;' idletelemetry
mutate_plan blind-skip-soc ChargeLimit.h 'a->soc == b->soc && ' '' idletelemetry
mutate_plan boot-nil-stays-slow main.m 'if (!b) { SetTimer(1); HoldOff();' 'if (!b) { HoldOff();' bootnil
mutate_plan weak-never-sleeps ChargeLimit.h 'if (!MSBD_CHARGE_WEAK_SLEEP_SHIPPED) return 0;' 'return 0;' weaksleep
mutate_plan weak-flaps-at-22ma ChargeLimit.h 'return charging == 1 || (ampKnown && amp > 0);' 'return charging == 1 || (ampKnown && amp > MSBD_WHY_DRAIN_MA);' weaksleep
mutate_plan pmu-trickle-sleeps ChargeLimit.h 'return charging == 1 || (ampKnown && amp > 0);' 'return charging == 1;' weaksleep
mutate_plan pmu-trickle-missed-by-filter ChargeLimit.h 'a->positiveAmp == b->positiveAmp &&' '1 &&' weaksleep
mutate_plan weak-timed-due-missing main.m 'if (gNoChargeSince > 0 && MSBDChargeThresholdCrossed(gNoChargeSince, MSBD_WHY_WAIT, gLastEvalAt, now)) return 1;' '' weaksleep
mutate_plan weak-floor-stays-awake ChargeLimit.h 'if (in.soc < 20) { o.keepAwake = (!MSBD_CHARGE_WEAK_SLEEP_SHIPPED || !in.noChargePause) ? 1 : 0;' 'if (in.soc < 20) { o.keepAwake = 1;' weaksleepfloor
mutate_plan posthold-linger-false-pause main.m 'wiAwake.ourHold = oursNow || MSBDBattWhyOursEnded(oursEndedPreview, now);' 'wiAwake.ourHold = 0;' weaksleepposthold
mutate_plan otherhold-stays-awake ChargeLimit.h 'if (MSBDBattWhyDecide(w0) != kMSBDWhyNone) return 1;' '' otherhold

[ $fails = 0 ] && echo "test-chargeplan: all scenarios pass" || { echo "test-chargeplan: FAILED"; exit 1; }
