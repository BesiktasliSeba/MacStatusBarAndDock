#!/bin/bash
# FEATURE: system-menus
# test-chargeestimate.sh -- Settings > Status Bar > Show Time Until Full (1.8.9.6, PR #25 by Poyrik, Jikan's estimator): the battery menu's
# "1 hour 20 minutes until 100%" line.
# 1. The plain C (common/ChargeEstimate.h, common/ChargeEstimateTarget.h): C11 -O2 -Werror -Wpedantic, then under AddressSanitizer + UBSan.
# 2. The wiring in statusbar/MSBDSystemMenus.m, the Settings row, postrm, the crash map -- one check per point of plans/pr25-review.md:
#    a clock that counts sleep, Jikan's licence notice and source, the history in our own folder, the switch applied on the main queue, the
#    Charge Limit and every hold or reason hiding the line (and stopping the watch), on by default (as on a Mac; it was off in PR #25);
#    and the battery menu's own rules kept (no
#    new read with the menu closed: the power sources' note's own reading fed; the service read one key at a time, test-batterymenu.sh).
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
  # 1. the plain C
  xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -I"$d/common" -o "$d/tc" test-chargeestimate.c 2>"$d/cc1.txt" || { [ -n "$q" ] || cat "$d/cc1.txt"; return 99; }
  out=$("$d/tc"); [ $? -eq 0 ] || n=$((n + 1)); [ -n "$q" ] || echo "$out"
  if [ -z "$q" ]; then
    xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d/common" -o "$d/ta" test-chargeestimate.c 2>"$d/cc2.txt" \
      || { cat "$d/cc2.txt"; return 99; }
    out=$("$d/ta" 2>&1); [ $? -eq 0 ] || n=$((n + 1)); echo "$out" | tail -1 | sed 's/^PASS  /PASS  under ASan + UBSan: /'
  fi
  # 2. the wiring
  local M=$R/statusbar/MSBDSystemMenus.m E=$R/common/ChargeEstimate.h PL=$R/statusbar/macstatusbarprefs/Resources/Root.plist PR=$R/layout/DEBIAN/postrm
  local TP=$R/tools/test-postrm.sh C=$R/tools/crashmap-rules.txt AK=$R/statusbar/macstatusbarprefs/MSBAcknowledgementsController.m items apply note feed clock load save est whyn live
  items=$(fn "$M" 'static NSArray *DMBattMenuItems(NSString **signatureOut) {'); apply=$(fn "$M" 'static void DMBattApplyPref(BOOL on) {')
  note=$(fn "$M" 'static void DMBattEstSeen(DMBattInfo b) {'); whyn=$(fn "$M" 'static void DMBattWhyNote(void) {'); live=$(fn "$M" 'static double DMBattEstLive(DMBattInfo b) {'); feed=$(fn "$M" 'static void DMBattEstFeed(DMBattInfo b, int target) {')
  clock=$(fn "$M" 'static double DMBattEstClock(void) {'); load=$(fn "$M" 'static void DMBattEstLoad(void) {'); save=$(fn "$M" 'static void DMBattEstSave(void) {')
  est=$(fn "$M" 'static void DMBattEstApplyPref(BOOL on) {')
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  hasin() { printf '%s\n' "$1" | grep -qF -- "$2"; }
  seenafterread() { printf '%s\n' "$1" | awk '/^    DMBattInfo b = DMBattNow\(\);$/{a=NR} /^    DMBattEstSeen\(b\);$/{b=NR} END{exit !(a && b == a + 1)}'; }
  ck "the battery menu: the line at its top, right under Battery and the level, above the power source (where a Mac shows it), from the estimate, fed every time it is built; the power sources' note feeds it too (its handler as it was)" \
     'grep -qF "#include \"../common/ChargeEstimate.h\"" "$M" && hasin "$items" "int target = DMBattEstTarget(b, word, whyNow);" && hasin "$items" "DMBattEstFeed(b, target);" && hasin "$items" "if (DMBattEstLine(b, target, est, sizeof est)) {" && hasin "$items" "[items insertObject:[[DMBattInfoRow alloc] initWithText:@(est)] atIndex:1];" && [ $(printf "%s\n" "$items" | grep -c "atIndex:") = 1 ] && printf "%s\n" "$items" | awk "index(\$0, \"[items addObject:[[DMBattHeaderRow alloc] initWithLevel:\") {a=NR} index(\$0, \"Power Source: Power Adapter\") {b=NR} END {exit !(a && b == a + 1)}" && hasin "$items" "[sig appendFormat:@\"e%s|\", est];" && grep -qF "^(int tok) { DMBattWhyNote(); DMBattMenuChanged(); });" "$M" && [ $(grep -c "DMBattEstSeen(b);" "$M") = 1 ] && seenafterread "$whyn"'
  ck "  ... no new read (the battery menu's rules, test-batterymenu.sh): the note's own reading fed, no reason read for it (none applies while charging), the live rate read one key at a time (DMBattReadKey)" \
     '! hasin "$note" "DMBattNow()" && ! hasin "$note" "DMBattWhyRead" && ! hasin "$note" "MSBDBattWhyDecide" && hasin "$note" "b.charging" && hasin "$live" "DMBattReadKey(s, @\"AppleRawMaxCapacity\", NO, &rawMax)" && hasin "$live" "DMBattReadKey(s, @\"DesignCapacity\", NO, &rawMax)" && ! hasin "$live" "DMBattProp("'
  ck "point 1: percents timed on a clock that counts sleep (mach_continuous_time), not CACurrentMediaTime / mach_absolute_time" \
     'hasin "$clock" "mach_continuous_time()" && ! hasin "$clock" "mach_absolute_time" && hasin "$feed" "MSBDEstObserve(&gBattEstTrack, &gBattEst, target > 0, b.percent, DMBattEstClock())" && ! fn "$M" "static void DMBattEstFeed(DMBattInfo b, int target) {" | grep -q "CACurrentMediaTime"'
  ck "point 2: Jikan's licence notice and its source (waruhachi/Jikan, GPL version 3, outside the relicensing grant), Poyrik credited" \
     'grep -qF "https://github.com/waruhachi/Jikan" "$E" && grep -qF "GNU General Public License version 3" "$E" && grep -qF "relicensing grant" "$E" && grep -qF "Poyrik" "$E" && ! grep -qi "github.com/Poyrik/Jikan" "$E"'
  ck "point 3: the history in our own folder (Library/Caches/com.besiktasliseba.macstatusbar), not a preferences domain; postrm takes it away" \
     'grep -qxF "#define MSBD_EST_PATH \"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist\"" "$M" && ! grep -q "chargetimes\|Preferences/com.besiktasliseba.macstatusbar.charge" "$M" && grep -qF "rm -f /var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist" "$PR" && grep -qF "Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist" "$TP"'
  ck "  ... read and written on its own queue (a copy made on the main queue), a late read dropped, stored values checked" \
     'hasin "$load" "dispatch_async(DMBattEstQueue(), ^{" && hasin "$load" "if (!gBattEstOn || gen != gBattEstGen) return;" && hasin "$load" "if (MSBDEstStoredOK(v, n))" && hasin "$save" "dispatch_async(DMBattEstQueue(), ^{" && hasin "$save" "writeToFile:@MSBD_EST_PATH atomically:YES"'
  ck "point 4: the switch changes the state on the main queue only (the watch reset there, the file read after)" \
     'printf "%s\n" "$est" | sed -n 2p | grep -qF "dispatch_async(dispatch_get_main_queue(), ^{" && hasin "$est" "MSBDEstTrackerReset(&gBattEstTrack);" && hasin "$est" "if (on) DMBattEstLoad();" && grep -qF "static BOOL gBattEstOn = NO, gBattEstLoaded = NO;" "$M" && [ $(grep -c "gBattEstOn = " "$M") = 2 ]'
  ck "point 5: the Charge Limit's target and every hold, pause or reason why the iPad is not charging hide the line and stop the watch" \
     'fn "$M" "static int DMBattEstTarget(DMBattInfo b, uint64_t word, int whyNow) {" | grep -qF "MSBDEstTarget(gBattEstOn, b.known, b.onAC, b.charging, b.percent, whyNow, MSBDBattOurHold(word), word)" && hasin "$note" "DMBattEstFeed(b, DMBattEstTarget(b, word, kMSBDWhyNone));" && hasin "$note" "if (!gBattEstOn) return;"'
  ck "on by default (as a Mac's battery menu): Show Time Until Full in Settings (on), never set read as on, updaters too (MSBDEstSwitchOn), read with Battery Menu (Battery Menu off = off too), before its early return" \
     '[ "$(plutil -convert json -o - "$PL" | /usr/bin/python3 -I -c "import json,sys; s=json.load(sys.stdin)[\"items\"]; r=[x for x in s if x.get(\"key\")==\"batteryTimeUntilFull\"]; print(len(r)==1 and r[0].get(\"default\") is True and r[0].get(\"id\")==\"BATTERY_TIME_UNTIL_FULL\" and r[0].get(\"PostNotification\")==\"com.besiktasliseba.macstatusbar/prefsChanged\")")" = True ] && hasin "$apply" "BOOL isBool = v && CFGetTypeID(v) == CFBooleanGetTypeID();" && hasin "$apply" "BOOL est = on && MSBDEstSwitchOn(isBool, isBool && CFBooleanGetValue(v));" && order_ok=$(printf "%s\n" "$apply" | grep -nF -e "DMBattEstApplyPref(est);" -e "if (on == gBattMenuOn) return;" | cut -d: -f2 | tr "\n" "|") && [ "$order_ok" = "        DMBattEstApplyPref(est);|    if (on == gBattMenuOn) return;|" ]'
  ck "crash map: its own switch (Show Time Until Full off; never set = on, so a crash with it never touched turns it off, not the whole part) for its functions; no file rule for its inline headers (nothing of theirs left to map in a release build)" \
     'grep -qF "target batteryTimeUntilFull pref com.besiktasliseba.macstatusbar batteryTimeUntilFull 0 1 Show Time Until Full|" "$C" && grep -qF "sym MacStatusBarCore ^_*(DMBattEst|MSBDEst)[A-Z] batteryTimeUntilFull" "$C" && ! grep -q "^file MacStatusBarCore ^ChargeEstimate" "$C" && [ $(grep -nF "batteryTimeUntilFull" "$C" | sed -n 2p | cut -d: -f1) -lt $(grep -nF "sym MacStatusBarCore ^(_*(DMBatt|" "$C" | cut -d: -f1) ]'
  ck "Settings: Show Time Until Full right under Battery Menu (the battery menu's own switch; where a Mac shows it, at the top of its battery menu), Battery Percentage in Icon and AirPods Menu after it; its footer says where (the top of the menu), no em dash" \
     '[ "$(plutil -convert json -o - "$PL" | /usr/bin/python3 -I -c "import json,sys; it=json.load(sys.stdin)[\"items\"]; ids=[x.get(\"id\") for x in it]; i=ids.index(\"BATTERY_TIME_UNTIL_FULL\"); f=it[i-1].get(\"footerText\",\"\"); print(ids[i-1]==\"BATTERY_TIME_UNTIL_FULL_GROUP\" and ids[i-2]==\"BATTERY_MENU\" and ids[i+2]==\"BATTERY_INSIDE\" and ids[i+4]==\"AIRPODS_MENU\" and it[i-1].get(\"stockHides\") is True and f.startswith(\"While iPad charges, the top of the battery menu shows\") and \"\\u2014\" not in f)")" = True ]'
  ck "credit: Settings > Status Bar > Acknowledgements names Jikan by waruhachi under the GNU GPLv3 with its page (upstream, not a fork), and Poyrik with pull request #25 and its page, after KeyPilot and MacMemoryMonitor; no em dash" \
     'grep -qF "code derived from Jikan by waruhachi, used under the GNU General Public License version 3 (GPLv3)." "$AK" && grep -qF "@\"https://github.com/waruhachi/Jikan\"" "$AK" && grep -qF "Show Time Until Full was contributed by Poyrik in pull request #25." "$AK" && grep -qF "@\"https://github.com/BesiktasliSeba/MacStatusBarAndDock/pull/25\"" "$AK" && awk "/groupSpecifierWithID:@\"ACK_KEYPILOT\"/{a=NR} /groupSpecifierWithID:@\"ACK_MACMEMORYMONITOR\"/{b=NR} /groupSpecifierWithID:@\"ACK_JIKAN\"/{c=NR} /groupSpecifierWithID:@\"ACK_POYRIK\"/{d=NR} /jklink.buttonAction = @selector\(msb_openJikan:\);/{e=NR} /pklink.buttonAction = @selector\(msb_openPullRequest25:\);/{f=NR} END{exit !(a && b > a && c > b && d > c && e > c && f > d)}" "$AK" && ! grep -q "$(printf "\342\200\224")" "$AK" && ! grep -qi "github.com/Poyrik/Jikan" "$AK"'
  ck "  ... and the page really lists them: each group and its button added once, in that order (KeyPilot, MacMemoryMonitor, Jikan, Poyrik; then 1.9.0's Reynard + cookie rules, test-ackwebapps.sh)" \
     '[ "$(awk "match(\$0, /\[s addObject:[A-Za-z]+\];/) { o = o substr(\$0, RSTART + 13, RLENGTH - 15) \" \" } END { print o }" "$AK")" = "kp link mm mmlink jk jklink pk pklink rn rnlink rnsrc cr crlink " ]'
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
mtf "point 4: the switch changes the state on the caller's thread" statusbar/MSBDSystemMenus.m 's/(static void DMBattEstApplyPref\(BOOL on\) \{\n)    dispatch_async\(dispatch_get_main_queue\(\), \^\{\n/$1    {\n/' || m=$((m + 1))
mtf "point 4: a late read of the file taken after the switch moved on" statusbar/MSBDSystemMenus.m 's/if \(!gBattEstOn \|\| gen != gBattEstGen\) return;/if (!gBattEstOn) return; (void)gen;/' || m=$((m + 1))
mtf "point 5: a reason why the iPad is not charging ignored (held by iPadOS still shows a time)" common/ChargeEstimateTarget.h 's/ \|\| whyNow != 0 \|\| / || /' || m=$((m + 1))
mtf "point 5: the Charge Limit ignored (until 100% while it charges to 80%)" common/ChargeEstimateTarget.h 's/target = MSBDChargeWordLimit\(word\);/target = 100;/' || m=$((m + 1))
mtf "point 5: the Charge Limit's own hold ignored" common/ChargeEstimateTarget.h 's/ \|\| ourHold\) return 0;/) return 0;/' || m=$((m + 1))
mtf "point 5: a pause learned (the watch kept while not charging)" common/ChargeEstimate.h 's/if \(!charging \|\| pct < 0/if (pct < 0/' || m=$((m + 1))
mtf "on with Battery Menu off" statusbar/MSBDSystemMenus.m 's/BOOL est = on && MSBDEstSwitchOn\(/BOOL est = MSBDEstSwitchOn(/' || m=$((m + 1))
mtf "off by default again in Settings" statusbar/macstatusbarprefs/Resources/Root.plist 's/(<key>default<\/key>\n\t\t\t)<true\/>(\n\t\t\t<key>defaults<\/key>\n\t\t\t<string>com\.besiktasliseba\.macstatusbar<\/string>\n\t\t\t<key>id<\/key>\n\t\t\t<string>BATTERY_TIME_UNTIL_FULL<)/$1<false\/>$2/' || m=$((m + 1))
mtf "never set read as off (the rule)" common/ChargeEstimateTarget.h 's/return isBool \? value != 0 : 1;/return isBool ? value != 0 : 0;/' || m=$((m + 1))
mtf "never set read as off (the code, PR #25's read again)" statusbar/MSBDSystemMenus.m 's/BOOL est = on && MSBDEstSwitchOn\(isBool, isBool && CFBooleanGetValue\(v\)\);/BOOL est = on \&\& isBool \&\& CFBooleanGetValue(v);/' || m=$((m + 1))
mtf "the crash map still taking never set as off (a crash then takes the whole part)" tools/crashmap-rules.txt 's/batteryTimeUntilFull 0 1 Show Time Until Full\|/batteryTimeUntilFull 0 0 Show Time Until Full|/' || m=$((m + 1))
mtf "the power sources' note no longer feeds the watch" statusbar/MSBDSystemMenus.m 's/\n    DMBattEstSeen\(b\);\n/\n/' || m=$((m + 1))
mtf "the note's watch reading the battery again (a new read on every note)" statusbar/MSBDSystemMenus.m 's/(static void DMBattEstSeen\(DMBattInfo b\) \{\n    if \(!gBattEstOn\) return;\n)/$1    b = DMBattNow();\n/' || m=$((m + 1))
mtf "the live rate read as a whole value (DMBattProp), not one key through DMBattReadKey" statusbar/MSBDSystemMenus.m 's/DMBattReadKey\(s, \@"DesignCapacity", NO, &rawMax\)/(rawMax = DMBattPropInt(DMBattProp(s, \@"DesignCapacity"), NULL))/' || m=$((m + 1))
mtf "the line under the power source again (not where a Mac shows it)" statusbar/MSBDSystemMenus.m 's/initWithText:\@\(est\)\] atIndex:1\];/initWithText:\@(est)] atIndex:2];/' || m=$((m + 1))
mtf "the line at the bottom of the menu" statusbar/MSBDSystemMenus.m 's/\[items insertObject:\[\[DMBattInfoRow alloc\] initWithText:\@\(est\)\] atIndex:1\];/[items addObject:[[DMBattInfoRow alloc] initWithText:\@(est)]];/' || m=$((m + 1))
mtf "the Settings row back after AirPods Menu" statusbar/macstatusbarprefs/Resources/Root.plist 's/(\t\t<dict>\n\t\t\t<key>cell<\/key>\n\t\t\t<string>PSGroupCell<\/string>\n\t\t\t<key>footerText<\/key>\n\t\t\t<string>While iPad charges.*?<string>Show Time Until Full<\/string>\n\t\t<\/dict>\n)(.*?<string>AirPods Menu<\/string>\n\t\t<\/dict>\n)/$2$1/s' || m=$((m + 1))
mtf "the Settings row below Battery Percentage in Icon" statusbar/macstatusbarprefs/Resources/Root.plist 's/(\t\t<dict>\n\t\t\t<key>cell<\/key>\n\t\t\t<string>PSGroupCell<\/string>\n\t\t\t<key>footerText<\/key>\n\t\t\t<string>While iPad charges.*?<string>Show Time Until Full<\/string>\n\t\t<\/dict>\n)(.*?<string>Battery Percentage in Icon<\/string>\n\t\t<\/dict>\n)/$2$1/s' || m=$((m + 1))
mtf "credit: Jikan left off the Acknowledgements page" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\[s addObject:jk\];\n//' || m=$((m + 1))
mtf "credit: Jikan's licence not named" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/, used under the GNU General Public License version 3 \(GPLv3\)\./, with thanks./' || m=$((m + 1))
mtf "credit: Jikan's link pointing at the fork" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's#https://github\.com/waruhachi/Jikan#https://github.com/Poyrik/Jikan#' || m=$((m + 1))
mtf "credit: Poyrik left off" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\[s addObject:pk\];\n//' || m=$((m + 1))
mtf "credit: the pull request's button with no action" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\t\tpklink\.buttonAction = \@selector\(msb_openPullRequest25:\);\n//' || m=$((m + 1))
mtf "the crash map without its functions (the whole battery menu off for its crash)" tools/crashmap-rules.txt 's/sym MacStatusBarCore \^_\*\(DMBattEst\|MSBDEst\)\[A-Z\] batteryTimeUntilFull\n//' || m=$((m + 1))
[ $m -eq 0 ] || { echo "FAIL  $m made-to-fail copies not caught"; exit 1; }
echo "PASS  test-chargeestimate ($MT/$MT made-to-fail copies caught)"
exit 0
