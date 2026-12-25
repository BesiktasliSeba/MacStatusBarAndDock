#!/bin/bash
# FEATURE: system-menus
# test-chargeestimate.sh -- the time until full in the battery menu (1.8.9.6, PR #25 by Poyrik, Jikan's estimator; no switch since 1.9.5.2): the menu's
# "1 hour 20 minutes until 100%" line.
# 1. The plain C (common/ChargeEstimate.h, common/ChargeEstimateTarget.h): C11 -O2 -Werror -Wpedantic, then under AddressSanitizer + UBSan.
# 2. The wiring in statusbar/MSBDSystemMenus.m, the Settings row, postrm, the crash map -- one check per point of plans/pr25-review.md:
#    a clock that counts sleep, Jikan's licence notice and source, the history in our own folder, the state changed on the main queue, the
#    Charge Limit and every hold or reason hiding the line (and stopping the watch), built into the battery menu (1.9.5.2: no switch, what was stored for it counts for nothing);
#    1.9.1: "Not Charging" in the line's place while plugged in and not gaining (not the charging flag: the current and the level), with no
#    "Charging to 80%" under it; 1.9.5.2: never an empty place while iPad charges (the learned pace, else "Calculating Time Until Full");
#    and the battery menu's own rules kept (no new read with the menu closed: the power sources' note's own reading
#    fed; the service read one key at a time, the current only with the menu built, test-batterymenu.sh).
# 3. Made-to-fail copies: each takes one part out and must fail.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
FILES="common/ChargeEstimate.h common/ChargeEstimateTarget.h statusbar/MSBDSystemMenus.m statusbar/macstatusbarprefs/Resources/Root.plist layout/DEBIAN/postrm tools/test-postrm.sh tools/crashmap-rules.txt statusbar/macstatusbarprefs/MSBAcknowledgementsController.m"

# run <root> <work dir> <quiet>: the number of failed parts (99: not built)
run() {
  local R=$1 d=$2 q=$3 n=0 s=0 out
  mkdir -p "$d/common"
  cp ../common/*.h "$d/common/" && cp "$R/common/ChargeEstimate.h" "$R/common/ChargeEstimateTarget.h" "$d/common/" || return 99
  # 1. the plain C (ChargeEstimateTarget.h on its own first: it brings what it uses)
  printf '#include "ChargeEstimateTarget.h"\n' > "$d/alone.c"
  xcrun clang -std=c11 -fsyntax-only -Wall -Wextra -Werror -Wpedantic -I"$d/common" "$d/alone.c" 2>"$d/cc0.txt" || { [ -n "$q" ] || cat "$d/cc0.txt"; return 99; }
  xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -I"$d/common" -o "$d/tc" test-chargeestimate.c 2>"$d/cc1.txt" || { [ -n "$q" ] || cat "$d/cc1.txt"; return 99; }
  out=$("$d/tc"); [ $? -eq 0 ] || n=$((n + 1)); [ -n "$q" ] || echo "$out"
  if [ -z "$q" ]; then
    xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d/common" -o "$d/ta" test-chargeestimate.c 2>"$d/cc2.txt" \
      || { cat "$d/cc2.txt"; return 99; }
    out=$("$d/ta" 2>&1); [ $? -eq 0 ] || n=$((n + 1)); echo "$out" | tail -1 | sed 's/^PASS  /PASS  under ASan + UBSan: /'
  fi
  # 2. the wiring
  local M=$R/statusbar/MSBDSystemMenus.m E=$R/common/ChargeEstimate.h PL=$R/statusbar/macstatusbarprefs/Resources/Root.plist PR=$R/layout/DEBIAN/postrm
  local TP=$R/tools/test-postrm.sh C=$R/tools/crashmap-rules.txt AK=$R/statusbar/macstatusbarprefs/MSBAcknowledgementsController.m items apply note feed clock load save est gone whyn live slot tgt
  items=$(fn "$M" 'static NSArray *DMBattMenuItems(NSString **signatureOut) {'); apply=$(fn "$M" 'static void DMBattApplyPref(BOOL on) {')
  note=$(fn "$M" 'static void DMBattEstSeen(DMBattInfo b) {'); whyn=$(fn "$M" 'static void DMBattWhyNote(void) {'); live=$(fn "$M" 'static double DMBattEstLive(DMBattInfo b, int *gain) {'); feed=$(fn "$M" 'static void DMBattEstFeed(DMBattInfo b, int target, int gain, double live) {')
  slot=$(fn "$M" 'static int DMBattEstSlot(DMBattInfo b, int target, char *buf, size_t n) {'); tgt=$(fn "$M" 'static int DMBattEstTarget(DMBattInfo b, uint64_t word, int whyNow) {')
  clock=$(fn "$M" 'static double DMBattEstClock(void) {'); load=$(fn "$M" 'static void DMBattEstLoad(void) {'); save=$(fn "$M" 'static void DMBattEstSave(void) {')
  est=$(fn "$M" 'static void DMBattEstApplyPref(BOOL menuOn) {')
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  hasin() { printf '%s\n' "$1" | grep -qF -- "$2"; }
  seenafterread() { printf '%s\n' "$1" | awk '/^    DMBattInfo b = DMBattNow\(\);$/{a=NR} /^    DMBattEstSeen\(b\);$/{b=NR} END{exit !(a && b == a + 1)}'; }
  ck "the battery menu: the line at its top, right under Battery and the level, above the power source (where a Mac shows it), from the estimate, fed every time it is built; the power sources' note feeds it too (its handler as it was)" \
     'grep -qF "#include \"../common/ChargeEstimate.h\"" "$M" && hasin "$items" "int target = DMBattEstTarget(b, word, whyNow);" && hasin "$items" "int slot = DMBattEstSlot(b, target, est, sizeof est);" && hasin "$items" "if (slot != kMSBDEstSlotNone) {" && hasin "$slot" "DMBattEstFeed(b, target, gain, live);" && hasin "$slot" "return MSBDEstSlotLine(&gBattEst, &gBattEstTrack, b.percent, live, target, buf, n);" && hasin "$items" "[items insertObject:[[DMBattInfoRow alloc] initWithText:@(est)] atIndex:1];" && [ $(printf "%s\n" "$items" | grep -c "atIndex:") = 1 ] && printf "%s\n" "$items" | awk "index(\$0, \"[items addObject:[[DMBattHeaderRow alloc] initWithLevel:\") {a=NR} index(\$0, \"Power Source: Power Adapter\") {b=NR} END {exit !(a && b == a + 1)}" && hasin "$items" "[sig appendFormat:@\"e%s|\", est];" && grep -qF "^(int tok) { DMBattWhyNote(); DMBattMenuChanged(); });" "$M" && [ $(grep -c "DMBattEstSeen(b);" "$M") = 1 ] && seenafterread "$whyn"'
  ck "  ... no new read (the battery menu's rules, test-batterymenu.sh): the note's own reading fed (the level and the flag), no reason and no current read for it; the current and the live rate read one key at a time (DMBattReadKey), only while the place is open with the menu built, the capacities only with charge going in" \
     '! hasin "$note" "DMBattNow()" && ! hasin "$note" "DMBattWhyRead" && ! hasin "$note" "MSBDBattWhyDecide" && ! hasin "$note" "DMBattEstLive" && hasin "$note" "MSBDEstGain(0, 0, b.charging), NAN);" && hasin "$slot" "double live = target > 0 ? DMBattEstLive(b, &gain) : NAN;" && [ $(grep -c "DMBattEstLive(b, &gain)" "$M") = 1 ] && hasin "$live" "DMBattReadKey(s, @\"AppleRawMaxCapacity\", NO, &rawMax)" && hasin "$live" "DMBattReadKey(s, @\"DesignCapacity\", NO, &rawMax)" && hasin "$live" "if (cur) *gain = MSBDEstGain(1, amp, b.charging);" && printf "%s\n" "$live" | awk "/if \\(!cur \\|\\| amp <= 0\\) return NAN;/{a=NR} /AppleRawMaxCapacity/{b=NR} END{exit !(a && b > a)}" && ! hasin "$live" "DMBattProp("'
  ck "1.9.1 not gaining: the place not closed by the charging flag (it reads 1 while charge goes out, and flips), the watch fed the current and the flag, \"Not Charging\" from the header (a Mac's words), no \"Charging to 80%\" under it" \
     'hasin "$tgt" "MSBDEstTarget(gBattEstOn, b.known, b.onAC, b.percent, whyNow, MSBDBattOurHold(word), word)" && ! hasin "$tgt" "b.charging" && hasin "$feed" "target > 0, gain, b.charging, live, b.percent," && grep -qF "#define MSBD_EST_NOT_CHARGING_TEXT \"Not Charging\"" "$R/common/ChargeEstimateTarget.h" && hasin "$items" "if (MSBDEstJobLineStays(slot, word) && MSBDBattMenuLine(word, b.percent, whyNow, why.watts, line, sizeof line)) [items addObject:[[DMBattInfoRow alloc] initWithText:@(line)]];" && printf "%s\n" "$items" | awk "/int slot = DMBattEstSlot/{a=NR} /MSBDEstJobLineStays\\(slot, word\\)/{b=NR} END{exit !(a && b > a)}" && grep -qF "static MSBDEstTracker gBattEstTrack = MSBD_EST_TRACKER_INIT;" "$M"'
  ck "1.9.5.2: the raw level at or over the raw full (the level shown still under 100): by the design capacity and the level, not left without a rate" \
     'hasin "$live" "&rawCur) && rawCur < rawMax;" && hasin "$live" "if (!raw) {"'
  ck "point 1: percents timed on a clock that counts sleep (mach_continuous_time), not CACurrentMediaTime / mach_absolute_time" \
     'hasin "$clock" "mach_continuous_time()" && ! hasin "$clock" "mach_absolute_time" && hasin "$feed" "MSBDEstObserve(&gBattEstTrack, &gBattEst, target > 0, gain, b.charging, live, b.percent, DMBattEstClock())" && ! printf "%s\n" "$feed" | grep -q "CACurrentMediaTime"'
  ck "point 2: Jikan's licence notice and its source (waruhachi/Jikan, GPL version 3, outside the relicensing grant), Poyrik credited" \
     'grep -qF "https://github.com/waruhachi/Jikan" "$E" && grep -qF "GNU General Public License version 3" "$E" && grep -qF "relicensing grant" "$E" && grep -qF "Poyrik" "$E" && ! grep -qi "github.com/Poyrik/Jikan" "$E"'
  ck "point 3: the history in our own folder (Library/Caches/com.besiktasliseba.macstatusbar), not a preferences domain; postrm takes it away" \
     'grep -qxF "#define MSBD_EST_PATH \"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist\"" "$M" && ! grep -q "chargetimes\|Preferences/com.besiktasliseba.macstatusbar.charge" "$M" && grep -qF "rm -f /var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist" "$PR" && grep -qF "Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist" "$TP"'
  ck "  ... read and written on its own queue (a copy made on the main queue), a late read dropped, stored values checked" \
     'hasin "$load" "dispatch_async(DMBattEstQueue(), ^{" && hasin "$load" "if (!gBattEstOn || gen != gBattEstGen) return;" && hasin "$load" "if (MSBDEstStoredOK(v, n))" && hasin "$save" "dispatch_async(DMBattEstQueue(), ^{" && hasin "$save" "writeToFile:@MSBD_EST_PATH atomically:YES"'
  ck "point 4: the switch changes the state on the main queue only (the watch reset there, the file read after)" \
     'printf "%s\n" "$est" | sed -n 2p | grep -qF "dispatch_async(dispatch_get_main_queue(), ^{" && hasin "$est" "MSBDEstTrackerReset(&gBattEstTrack);" && hasin "$est" "if (on) DMBattEstLoad();" && grep -qF "static BOOL gBattEstOn = NO, gBattEstLoaded = NO;" "$M" && [ $(grep -c "gBattEstOn = " "$M") = 2 ]'
  ck "point 5: the Charge Limit's target and every hold, pause or reason why the iPad is not charging hide the line and stop the watch" \
     'hasin "$tgt" "MSBDEstTarget(gBattEstOn, b.known, b.onAC, b.percent, whyNow, MSBDBattOurHold(word), word)" && hasin "$note" "DMBattEstFeed(b, DMBattEstTarget(b, word, kMSBDWhyNone), " && hasin "$note" "if (b.known && b.onAC && DMBattChargeJob()) word = DMBattChargeWord();" && hasin "$note" "if (!gBattEstOn) return;"'
  ck "1.9.5.2 built in: no row in Settings, no key of it read as a switch: on with Battery Menu, off with it; what was stored for the old switch is neither read nor changed (1.9.5 put back finds the choice)" \
     '! grep -qE "batteryTimeUntilFull|BATTERY_TIME_UNTIL_FULL|Show Time Until Full" "$PL" && ! grep -q "MSBDEstSwitchOn" "$M" "$R/common/ChargeEstimateTarget.h" && hasin "$apply" "    DMBattEstApplyPref(on);" && [ $(grep -c "MSBD_EST_PIECE" "$M") = 3 ] && ! grep "^[^/]*MSBD_EST_PIECE" "$M" | grep -q "CFPreferences\|CFSTR"'
  ck "crash map: a piece of its own (no Settings row: the guard keeps it off by its own list, not by a stored switch), read once per SpringBoard before it goes on, for its functions, before the battery menu's; no file rule for its inline headers" \
     'grep -qxF "target batteryTimeUntilFull piece the battery menu|the time until full in the battery menu" "$C" && grep -qF "sym MacStatusBarCore ^_*(DMBattEst|MSBDEst)[A-Z] batteryTimeUntilFull" "$C" && ! grep -q "^file MacStatusBarCore ^ChargeEstimate" "$C" && [ $(grep -nF "[A-Z] batteryTimeUntilFull" "$C" | cut -d: -f1) -lt $(grep -nF "sym MacStatusBarCore ^(_*(DMBatt|" "$C" | cut -d: -f1) ] && grep -q "^#define MSBD_EST_PIECE \"batteryTimeUntilFull\"" "$M" && hasin "$est" "if (skipped < 0) skipped = MSBDCrashSkipped(MSBD_EST_PIECE) ? 1 : 0;" && hasin "$est" "BOOL on = menuOn && !skipped;"'
  ck "Settings: Battery Menu's footer names the time until full; Battery Percentage in Icon right after Battery Menu, AirPods Menu after it; no em dash" \
     '[ "$(plutil -convert json -o - "$PL" | /usr/bin/python3 -I -c "import json,sys; it=json.load(sys.stdin)[\"items\"]; ids=[x.get(\"id\") for x in it]; i=ids.index(\"BATTERY_MENU\"); f=it[i-1].get(\"footerText\",\"\"); print(ids[i-1]==\"BATTERY_MENU_GROUP\" and ids[i+2]==\"BATTERY_INSIDE\" and ids[i+4]==\"AIRPODS_MENU\" and \"how long until it is full, or until your Charge Limit\" in f and \"\\u2014\" not in f)")" = True ]'
  ck "credit: Settings > Status Bar > Acknowledgements names Jikan by waruhachi under the GNU GPLv3 with its page (upstream, not a fork), and Poyrik with pull request #25 and its page, after KeyPilot and MacMemoryMonitor; no em dash" \
     'grep -qF "code derived from Jikan by waruhachi, used under the GNU General Public License version 3 (GPLv3)." "$AK" && grep -qF "@\"https://github.com/waruhachi/Jikan\"" "$AK" && grep -qF "The time until full in the battery menu was contributed by Poyrik in pull request #25." "$AK" && grep -qF "@\"https://github.com/BesiktasliSeba/MacStatusBarAndDock/pull/25\"" "$AK" && awk "/groupSpecifierWithID:@\"ACK_KEYPILOT\"/{a=NR} /groupSpecifierWithID:@\"ACK_MACMEMORYMONITOR\"/{b=NR} /groupSpecifierWithID:@\"ACK_JIKAN\"/{c=NR} /groupSpecifierWithID:@\"ACK_POYRIK\"/{d=NR} /jklink.buttonAction = @selector\(msb_openJikan:\);/{e=NR} /pklink.buttonAction = @selector\(msb_openPullRequest25:\);/{f=NR} END{exit !(a && b > a && c > b && d > c && e > c && f > d)}" "$AK" && ! grep -q "$(printf "\342\200\224")" "$AK" && ! grep -qi "github.com/Poyrik/Jikan" "$AK"'
  ck "  ... and the page really lists them: each group and its button added once, in that order (KeyPilot, MacMemoryMonitor, Jikan, Poyrik, PreferenceLoader; then 1.9.0's Reynard + cookie rules, test-ackwebapps.sh)" \
     '[ "$(awk "match(\$0, /\[s addObject:[A-Za-z]+\];/) { o = o substr(\$0, RSTART + 13, RLENGTH - 15) \" \" } END { print o }" "$AK")" = "kp link mm mmlink jk jklink pk pklink pl pllink rn rnlink rnsrc cr crlink " ]'
  ck "the feature's marker where the line is shown" \
     'hasin "$items" "DM_FEATURE_MARK(\"battery-time-until-full\");"'
  return $((n + s))
}

run .. "$W/real" ""; rc=$?
[ $rc -eq 0 ] || { echo "FAIL  test-chargeestimate ($rc failing parts)"; exit 1; }

mtf() {   # name, file (relative to the root), perl substitution
  local name=$1 file=$2 sub=$3 d=$W/mtf-$RANDOM f
  MT=$((MT + 1))
  for f in $FILES; do mkdir -p "$d/root/$(dirname "$f")"; cp "../$f" "$d/root/$f"; done
  perl -0pi -e "$sub" "$d/root/$file"
  if cmp -s "../$file" "$d/root/$file"; then echo "FAIL  made-to-fail '$name': the change did not apply"; return 1; fi
  run "$d/root" "$d/w" q; local r=$?
  if [ $r -ne 0 ]; then echo "PASS  made-to-fail caught: $name"; return 0; fi
  echo "FAIL  made-to-fail NOT caught: $name"; return 1
}
m=0; MT=0
mtf "point 1: timed on CACurrentMediaTime again (stops while the iPad sleeps)" statusbar/MSBDSystemMenus.m 's/b\.percent, DMBattEstClock\(\)\)\) DMBattEstSave\(\);/b.percent, CACurrentMediaTime())) DMBattEstSave();/' || m=$((m + 1))
mtf "point 1: the clock on mach_absolute_time" statusbar/MSBDSystemMenus.m 's/\(double\)mach_continuous_time\(\)/(double)mach_absolute_time()/' || m=$((m + 1))
mtf "point 2: the source link pointing at a fork" common/ChargeEstimate.h 's#https://github\.com/waruhachi/Jikan#https://github.com/Poyrik/Jikan#' || m=$((m + 1))
mtf "point 2: the licence notice taken out" common/ChargeEstimate.h 's/GNU General Public License version 3/GNU GPL/g' || m=$((m + 1))
mtf "point 3: the history in the Preferences folder (cfprefsd's)" statusbar/MSBDSystemMenus.m 's#Library/Caches/com\.besiktasliseba\.macstatusbar/ChargeEstimateHistory\.plist#Library/Preferences/com.besiktasliseba.macstatusbar.chargetimes.plist#' || m=$((m + 1))
mtf "point 3: postrm leaves the history behind" layout/DEBIAN/postrm 's/    rm -f \/var\/jb\/var\/mobile\/Library\/Caches\/com\.besiktasliseba\.macstatusbar\/ChargeEstimateHistory\.plist[^\n]*\n//' || m=$((m + 1))
mtf "point 3: stored values taken unchecked" common/ChargeEstimate.h 's/return isfinite\(secs\) && secs >= MSBD_EST_MIN_SAMPLE/return 1 || (isfinite(secs) \&\& secs >= MSBD_EST_MIN_SAMPLE/; s/count <= MSBD_EST_MAX_COUNT;/count <= MSBD_EST_MAX_COUNT);/' || m=$((m + 1))
mtf "point 4: the switch changes the state on the caller's thread" statusbar/MSBDSystemMenus.m 's/(static void DMBattEstApplyPref\(BOOL menuOn\) \{\n)    dispatch_async\(dispatch_get_main_queue\(\), \^\{\n/$1    {\n/' || m=$((m + 1))
mtf "point 4: a late read of the file taken after the switch moved on" statusbar/MSBDSystemMenus.m 's/if \(!gBattEstOn \|\| gen != gBattEstGen\) return;/if (!gBattEstOn) return; (void)gen;/' || m=$((m + 1))
mtf "point 5: a reason why the iPad is not charging ignored (held by iPadOS still shows a time)" common/ChargeEstimateTarget.h 's/ \|\| whyNow != 0 \|\| / || /' || m=$((m + 1))
mtf "point 5: the Charge Limit ignored (until 100% while it charges to 80%)" common/ChargeEstimateTarget.h 's/target = MSBDChargeWordLimit\(word\);/target = 100;/' || m=$((m + 1))
mtf "point 5: the Charge Limit's own hold ignored" common/ChargeEstimateTarget.h 's/ \|\| ourHold\) return 0;/) return 0;/' || m=$((m + 1))
mtf "point 5: the watch kept while the estimate's place is closed (unplugged, held, a reason)" common/ChargeEstimate.h 's/if \(!open \|\| pct < 0/if (pct < 0/' || m=$((m + 1))
mtf "1.9.1: the charging flag closing the place again (the 1.9.0.1 flicker)" statusbar/MSBDSystemMenus.m 's/return MSBDEstTarget\(gBattEstOn, b\.known, b\.onAC, b\.percent,/return !b.charging ? 0 : MSBDEstTarget(gBattEstOn, b.known, b.onAC, b.percent,/' || m=$((m + 1))
mtf "1.9.1: the flag trusted over a negative current" common/ChargeEstimate.h 's/if \(ampKnown\) return amp > MSBD_EST_IN_MA/if (ampKnown \&\& !charging) return amp > MSBD_EST_IN_MA/' || m=$((m + 1))
mtf "1.9.1: any current above 0 taken as charge going in (a trickle or a blip)" common/ChargeEstimate.h 's/return amp > MSBD_EST_IN_MA \? 1 : amp <= 0 \? 0 : -1;/return amp > 0 ? 1 : 0;/' || m=$((m + 1))
mtf "1.9.1: no grace (\"Not Charging\" at the first reading of no charge)" common/ChargeEstimate.h 's/if \(t->dry && now - t->drySince >= MSBD_EST_PAUSE_GRACE\)/if (t->dry)/' || m=$((m + 1))
mtf "1.9.1: a percent with a pause over 3 minutes learned" common/ChargeEstimate.h 's/the percent under way is not learned\)\n        t->timed = 0;/the percent under way is not learned)/' || m=$((m + 1))
mtf "1.9.1: a fall not shown" common/ChargeEstimate.h 's/if \(pct < t->pct\) \{ t->noGain = 1; t->timed = 0; \}/if (pct < t->pct) { t->timed = 0; }/' || m=$((m + 1))
mtf "1.9.1: the way back up after a fall taken as a rise" common/ChargeEstimate.h 's/else if \(pct > t->peak && gain != 0\)/else if (pct > t->pct \&\& gain != 0)/' || m=$((m + 1))
mtf "1.9.1: a percent up with no charge going in taken as a rise" common/ChargeEstimate.h 's/else if \(pct > t->peak && gain != 0\)/else if (pct > t->peak)/' || m=$((m + 1))
mtf "1.9.1: the watch not waiting while the flag reads 0 for 3 minutes (a hold of iPadOS's seen only by notes)" common/ChargeEstimate.h 's/ \|\| \(t->off && now - t->offSince >= MSBD_EST_PAUSE_GRACE\)\) \{/) {/' || m=$((m + 1))
mtf "1.9.1: that wait forgotten when the watch starts over" common/ChargeEstimate.h 's/MSBDEstTrackerReset\(t\); t->off = off; t->offSince = offSince;/MSBDEstTrackerReset(t); (void)off; (void)offSince;/' || m=$((m + 1))
mtf "1.9.1: the last rate not held through a dip (the line gone at each reading of no charge)" common/ChargeEstimateTarget.h 's/double rate = isfinite\(live\) && live > 0 \? live : t->rate > 0 \? t->rate : MSBDEstPace\(h, soc\);/double rate = live;/' || m=$((m + 1))
mtf "1.9.1: \"Not Charging\" not shown" common/ChargeEstimateTarget.h 's/if \(t->noGain\) \{/if (0 \&\& t->noGain) {/' || m=$((m + 1))
mtf "1.9.1: \"Charging to 80%\" under \"Not Charging\" (the rule)" common/ChargeEstimateTarget.h 's/return slot != kMSBDEstSlotNotCharging \|\|/return 1 ||/' || m=$((m + 1))
mtf "1.9.1: \"Charging to 80%\" under \"Not Charging\" (the menu)" statusbar/MSBDSystemMenus.m 's/if \(MSBDEstJobLineStays\(slot, word\) && MSBDBattMenuLine\(/if (MSBDBattMenuLine(/' || m=$((m + 1))
mtf "1.9.1: the note reading the current (a new read on every note)" statusbar/MSBDSystemMenus.m 's/(static void DMBattEstSeen\(DMBattInfo b\) \{\n    if \(!gBattEstOn\) return;\n)/$1    { int g0; (void)DMBattEstLive(b, \&g0); }\n/' || m=$((m + 1))
mtf "1.9.1: the capacities read with no charge going in" statusbar/MSBDSystemMenus.m 's/(    if \(cur\) \*gain = MSBDEstGain\(1, amp, b\.charging\);\n)    if \(!cur \|\| amp <= 0\) return NAN;\n(    BOOL raw = [^\n]*\n)/$1$2    if (!cur || amp <= 0) return NAN;\n/' || m=$((m + 1))
mtf "1.9.5.2: the place empty again where no time is known (1.9.5 and before)" common/ChargeEstimateTarget.h 's/    return kMSBDEstSlotCalculating;/    return kMSBDEstSlotNone;/' || m=$((m + 1))
mtf "1.9.5.2: the learned pace not used (\"Calculating\" though earlier charges are known)" common/ChargeEstimateTarget.h 's/ : MSBDEstPace\(h, soc\);/ : NAN;/' || m=$((m + 1))
mtf "1.9.5.2: the pace of the farthest percent, not the nearest" common/ChargeEstimate.h 's/for \(int d = 0; d <= 100; d\+\+\) \{/for (int d = 100; d >= 0; d--) {/' || m=$((m + 1))
mtf "1.9.5.2: until full, where it charges to the Charge Limit" common/ChargeEstimateTarget.h 's/if \(target >= 100\) snprintf/if (target > 0) snprintf/' || m=$((m + 1))
mtf "1.9.5.2: \"Calculating\" for ever with the flag 0 and no reason known" common/ChargeEstimate.h 's/        t->noGain = gain == 0 && off [^\n]*\n//' || m=$((m + 1))
mtf "1.9.5.2: \"Not Charging\" with the flag 0 while charge goes in" common/ChargeEstimate.h 's/t->noGain = gain == 0 && off/t->noGain = off/' || m=$((m + 1))
mtf "1.9.5.2: ... and it stays when the flag is back" common/ChargeEstimate.h 's/t->peak = pct; t->noGain = 0; return 0; \}/t->peak = pct; return 0; }/' || m=$((m + 1))
mtf "1.9.5.2: a raw level at the raw full read as a rate of nothing" statusbar/MSBDSystemMenus.m 's/ && rawCur < rawMax;/;/' || m=$((m + 1))
mtf "header: ChargeEstimateTarget.h without ChargeEstimate.h" common/ChargeEstimateTarget.h 's/#include "ChargeEstimate\.h"\n//' || m=$((m + 1))
mtf "the power sources' note no longer feeds the watch" statusbar/MSBDSystemMenus.m 's/\n    DMBattEstSeen\(b\);\n/\n/' || m=$((m + 1))
mtf "the note's watch reading the battery again (a new read on every note)" statusbar/MSBDSystemMenus.m 's/(static void DMBattEstSeen\(DMBattInfo b\) \{\n    if \(!gBattEstOn\) return;\n)/$1    b = DMBattNow();\n/' || m=$((m + 1))
mtf "the live rate read as a whole value (DMBattProp), not one key through DMBattReadKey" statusbar/MSBDSystemMenus.m 's/DMBattReadKey\(s, \@"DesignCapacity", NO, &rawMax\)/(rawMax = DMBattPropInt(DMBattProp(s, \@"DesignCapacity"), NULL))/' || m=$((m + 1))
mtf "the line under the power source again (not where a Mac shows it)" statusbar/MSBDSystemMenus.m 's/initWithText:\@\(est\)\] atIndex:1\];/initWithText:\@(est)] atIndex:2];/' || m=$((m + 1))
mtf "the line at the bottom of the menu" statusbar/MSBDSystemMenus.m 's/\[items insertObject:\[\[DMBattInfoRow alloc\] initWithText:\@\(est\)\] atIndex:1\];/[items addObject:[[DMBattInfoRow alloc] initWithText:\@(est)]];/' || m=$((m + 1))
mtf "credit: Jikan left off the Acknowledgements page" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\[s addObject:jk\];\n//' || m=$((m + 1))
mtf "credit: Jikan's licence not named" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/, used under the GNU General Public License version 3 \(GPLv3\)\./, with thanks./' || m=$((m + 1))
mtf "credit: Jikan's link pointing at the fork" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's#https://github\.com/waruhachi/Jikan#https://github.com/Poyrik/Jikan#' || m=$((m + 1))
mtf "credit: Poyrik left off" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\[s addObject:pk\];\n//' || m=$((m + 1))
mtf "credit: the pull request's button with no action" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\t\tpklink\.buttonAction = \@selector\(msb_openPullRequest25:\);\n//' || m=$((m + 1))
mtf "1.9.5.2: the old switch still decides (a stored off keeps the time away)" statusbar/MSBDSystemMenus.m 's/    DMBattEstApplyPref\(on\);   \/\/[^\n]*\n/    { CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_EST_PIECE), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); DMBattEstApplyPref(on \&\& v != kCFBooleanFalse); if (v) CFRelease(v); }\n/' || m=$((m + 1))
mtf "1.9.5.2: on with Battery Menu off" statusbar/MSBDSystemMenus.m 's/BOOL on = menuOn && !skipped;/BOOL on = !skipped;/' || m=$((m + 1))
mtf "1.9.5.2: the crash guard's list not read" statusbar/MSBDSystemMenus.m 's/BOOL on = menuOn && !skipped;/BOOL on = menuOn;/' || m=$((m + 1))
mtf "1.9.5.2: a switch again in the crash map (the guard would store an off nobody can turn on)" tools/crashmap-rules.txt 's/target batteryTimeUntilFull piece the battery menu\|/target batteryTimeUntilFull pref com.besiktasliseba.macstatusbar batteryTimeUntilFull 0 1 Battery Menu|/' || m=$((m + 1))
mtf "1.9.5.2: the old switch's value taken away at the start (1.9.5 put back shows the line again)" statusbar/MSBDSystemMenus.m 's/(        if \(skipped < 0\)) skipped = (MSBDCrashSkipped\(MSBD_EST_PIECE\) \? 1 : 0;)/$1 { skipped = $2 CFPreferencesSetValue(CFSTR(MSBD_EST_PIECE), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }/' || m=$((m + 1))
mtf "the crash map without its functions (the whole battery menu off for its crash)" tools/crashmap-rules.txt 's/sym MacStatusBarCore \^_\*\(DMBattEst\|MSBDEst\)\[A-Z\] batteryTimeUntilFull\n//' || m=$((m + 1))
[ $m -eq 0 ] || { echo "FAIL  $m made-to-fail copies not caught"; exit 1; }
echo "PASS  test-chargeestimate ($MT/$MT made-to-fail copies caught)"
exit 0
