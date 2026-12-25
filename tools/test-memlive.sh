#!/bin/bash
# FEATURE: system-utils
# test-memlive.sh: the lists of Settings > Optimize Performance change as long as the page is open (24 Dec 2026: "the list updates only after a different
# page is opened"). The page's real request code (MSBOptimizePerformanceController.m) and SpringBoard's (MSBDSystemUtilities.m) are cut out and run against
# each other in test-memlive.m; then copies made to fail, each must be caught. ML_PAGE / ML_MODEL: other files (e.g. the code before).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
PG0=${ML_PAGE:-../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m}; MD0=${ML_MODEL:-../common/MemoryMonitorModel.h}; SB=../statusbar/MSBDSystemUtilities.m
fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
run() {   # $1 the page's file, $2 the model, $3 work dir
  mkdir -p "$3"; cp "$2" "$3/MemoryMonitorModel.h"; cp ../common/SystemStats.h "$3/" 2>/dev/null
  { fn "$SB" 'static BOOL DMMemMonLeaseActive(void) {'; fn "$SB" 'static void DMMemMonScheduleFollow(void) {'; } | sed 's/\[NSTimer /[TTimer /g; s/NSTimer \*/TTimer */g; s/\[NSRunLoop /[TRunLoop /g' > "$3/memlive-sb.inc"
  { fn "$1" 'static void MSBSetMemLease('
    awk '/^@implementation MSBOptimizePerformanceController \{/ {f=1} f {print} f && /^}/ {exit}' "$1"
    for m in '- (instancetype)init {' '- (void)msb_askForMemory:' '- (void)viewWillAppear:' '- (void)viewWillDisappear:'; do awk -v h="$m" '/^@implementation MSBOptimizePerformanceController/ {i=1} i && index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done
    echo '- (void)msb_applyLiveSnapshotInPlace { self.changed++; }'; echo '@end'; } | sed 's/\[NSTimer /[TTimer /g; s/NSTimer \*/TTimer */g; s/\[NSRunLoop /[TRunLoop /g' > "$3/memlive-page.inc"
  clang -fobjc-arc -Wall -Werror -Wno-unused-variable -Wno-unused-function -Wno-objc-method-access -framework Foundation -I"$3" -I../common -o "$3/t" test-memlive.m 2> "$3/cc.txt" || { cat "$3/cc.txt"; return 99; }
  "$3/t"
}
run "$PG0" "$MD0" "$W/real" || fails=1
grep -A3 'notify_register_dispatch(MSBD_MEM_REQ_NOTE, &reqTok' "$SB" | tr -d ' \n' | grep -qF 'DMMemMonScheduleFollow();if(DMMemMonLeaseActive())DMMemMonTriggerSample(YES);' \
  && echo "PASS  site: a posted request starts SpringBoard's timer and measures at once" || { echo "FAIL  site: a posted request starts SpringBoard's timer and measures at once"; fails=1; }
mtf() {   # $1 name, $2 page | model, $3 perl substitution
  local p=$PG0 m=$MD0 o n="$W/m$((++k))"; mkdir -p "$n"
  if [ "$2" = page ]; then o=$PG0; p="$n/page.m"; perl -0pe "$3" "$o" > "$p"; cmp -s "$o" "$p" && { echo "FAIL  made to fail: $1 changed nothing"; fails=1; return; }
  else o=$MD0; m="$n/model.h"; perl -0pe "$3" "$o" > "$m"; cmp -s "$o" "$m" && { echo "FAIL  made to fail: $1 changed nothing"; fails=1; return; }; fi
  run "$p" "$m" "$n/w" > "$n/out.txt" 2>&1; local r=$?
  if [ $r != 0 ] && [ $r != 99 ] && grep -q '^FAIL' "$n/out.txt"; then echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$n/out.txt" | cut -c7-70))"; else echo "FAIL  not caught: $1 ($r)"; fails=1; fi
}
if [ -z "$ML_PAGE$ML_MODEL" ]; then
  mtf "the request is renewed but never posted again (the old code)" page 's/BOOL post = now \|\| MSBDMemPageMustAsk\(t, _snapAt, _askedAt\);/BOOL post = now;/'
  mtf "not told that Settings is in front again" page 's/if \(me && me->_leaseTimer\) \[me msb_askForMemory:YES\];//'
  mtf "the page's timer stands still under a finger" page 's/addTimer:_leaseTimer forMode:NSRunLoopCommonModes/addTimer:_leaseTimer forMode:NSDefaultRunLoopMode/'
  mtf "a measurement that came is not noted (asked for again and again)" page 's/if \(me\) me->_snapAt = CACurrentMediaTime\(\);//'
  mtf "the silence allowed for far too long" model 's/kMSBDMemPageSilence 3\.5/kMSBDMemPageSilence 30.0/'
  mtf "asked for at every look" model 's/return now < from \|\| now - from > kMSBDMemPageSilence;/return 1;/'
fi
[ $fails = 0 ] && echo "test-memlive: all checks pass" || echo "test-memlive: checks FAILED"
exit $fails
