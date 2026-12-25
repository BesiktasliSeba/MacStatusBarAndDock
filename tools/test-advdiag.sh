#!/bin/bash
# FEATURE: system-utils
# test-advdiag.sh -- Mac test of 1.8.9.7 Advanced Diagnostics' wiring: the one
# hold switch (common/AdvDiag.h) and everything it holds (the row, SpringBoard's lease handling, the helper's request and its entitlement); the row
# as the last group of Optimize Performance; zero at rest (SpringBoard works only while the lease is fresh, off the main thread, paced by the
# walk's budget; the page lets go when it leaves or Settings goes to the background; the check only on tap, nothing kept when cancelled); the
# address-space reading never spends a host_priv call. Then made-to-fail copies: each must fail. The rules: test-tweakcost / -asidhealth / -perfcheck.
set -u
cd "$(dirname "$0")/.." || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-advdiag.XXXXXX"); trap 'rm -rf "$W"' EXIT
FILES="common/AdvDiag.h statusbar/MSBDSystemUtilities.m macsettings/sshtoggled/main.m macsettings/sshtoggled/AsidReading.h macsettings/sshtoggled/Makefile
macsettings/sshtoggled/entitlements.plist statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist
statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m statusbar/macstatusbarprefs/Makefile"
fresh() { rm -rf "$W/t"; for f in $FILES; do mkdir -p "$W/t/$(dirname "$f")"; cp "$f" "$W/t/$f"; done; }
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function / method from its first line
sites() {   # $1 = tree root; prints failed checks, returns their count
  local R=$1 n=0 A M H P PG PM HM
  A=$R/common/AdvDiag.h; M=$R/statusbar/MSBDSystemUtilities.m; H=$R/macsettings/sshtoggled/main.m; P=$R/macsettings/sshtoggled/AsidReading.h
  PG=$R/statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m; PM=$R/statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m; HM=$R/macsettings/sshtoggled/Makefile
  sc() { if ! eval "$2"; then echo "  FAIL  $1"; n=$((n+1)); fi; }
  pr() { printf '%s\n' "$1" 2>/dev/null; }   # (a function's text into grep -q: no broken-pipe message when grep stops early)
  sc "one hold switch, shipped: exactly one '#define MSBD_ADVDIAG_SHIPPED 1' line" "[ \$(grep -c '^#define MSBD_ADVDIAG_SHIPPED ' $A) = 1 ] && grep -q '^#define MSBD_ADVDIAG_SHIPPED 1\$' $A"
  sc "held: the row and its group are left out of Optimize Performance" \
     "grep -qF '(([ident isEqualToString:@\"OP_ADVDIAG_GROUP\"] || [ident isEqualToString:@\"OP_ADVANCED_DIAGNOSTICS\"]) && !MSBD_ADVDIAG_SHIPPED) continue;' $PM && grep -qF '#include \"../../common/AdvDiag.h\"' $PM"
  sc "held: SpringBoard's diag lease handling is compiled out (an empty DMDiagEnsureIPC)" \
     "awk '/^#if MSBD_ADVDIAG_SHIPPED\$/{a=1} a&&/^static void DMDiagEnsureIPC\(void\) \{/{b=1} a&&b&&/^#else\$/{c=1} c&&/^static inline void DMDiagEnsureIPC\(void\) \{ \}\$/{ok=1} END{exit !ok}' $M"
  sc "held: the helper neither includes the reading nor listens for the request" \
     "awk '/^#if MSBD_ADVDIAG_SHIPPED\$/{i=1;next} i&&/#include \"AsidReading.h\"/{ok1=1} /^#endif/{i=0} END{exit !ok1}' $H && grep -B1 -F 'notify_register_dispatch(MSBD_ASID_REQ_NOTE, &t10' $H | grep -q 'int t10;' && awk '/^#if MSBD_ADVDIAG_SHIPPED\$/{i=1} i&&/MSBD_ASID_REQ_NOTE/{ok=1} /^#endif/{i=0} END{exit !ok}' $H && [ \$(grep -c 'MSBD_ASID_REQ_NOTE' $H) = 1 ]"
  sc "held: the helper is signed with the entitlement only while the switch is 1 (its Makefile reads the switch's line)" \
     "grep -qF \"MSBD_ADVDIAG := \\\$(shell grep -qE '^.define MSBD_ADVDIAG_SHIPPED 1' ../../common/AdvDiag.h && echo 1)\" $HM && [ \$(grep -c '^ifeq (\\\$(MSBD_ADVDIAG),1)\$' $HM) = 2 ] && awk '/^ifeq \(\\\$\(MSBD_ADVDIAG\),1\)\$/{i=1;next} /^endif\$/{i=0} /CODESIGN/&&!i{bad=1} END{exit bad}' $HM"
  sc "  ... and the switch's line matches that grep (a reformatted line would sign without it)" "grep -qE '^.define MSBD_ADVDIAG_SHIPPED 1' $A"
  sc "the entitlement: com.apple.private.memoryinfo and nothing else" \
     "[ \"\$(grep -c '<key>' $R/macsettings/sshtoggled/entitlements.plist)\" = 1 ] && grep -qF '<key>com.apple.private.memoryinfo</key>' $R/macsettings/sshtoggled/entitlements.plist"
  sc "the row: the last group of Optimize Performance, one link to MSBAdvancedDiagnosticsController; no em dash in the page's or the row's texts" \
     "python3 -I -c 'import plistlib,sys; it=plistlib.load(open(sys.argv[1],\"rb\"))[\"items\"]; g,l=it[-2],it[-1]; sys.exit(0 if g.get(\"cell\")==\"PSGroupCell\" and g.get(\"id\")==\"OP_ADVDIAG_GROUP\" and l.get(\"cell\")==\"PSLinkCell\" and l.get(\"id\")==\"OP_ADVANCED_DIAGNOSTICS\" and l.get(\"detail\")==\"MSBAdvancedDiagnosticsController\" and l.get(\"label\")==\"Advanced Diagnostics\" else 1)' $R/statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist && ! grep -q \$'\\xe2\\x80\\x94' $PG $R/statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist"
  sc "the page is built (Makefile)" "grep -q 'MSBRecentCrashesController.m MSBAdvancedDiagnosticsController.m' $R/statusbar/macstatusbarprefs/Makefile"
  local L T E S
  L=$(fn "$M" 'static BOOL DMDiagLeaseActive(void) {'); T=$(fn "$M" 'static void DMDiagTick(void) {'); E=$(fn "$M" 'static void DMDiagEnsureIPC(void) {')
  sc "SpringBoard: the lease is the page's (MSBD_DIAG_REQ_NOTE), fresh by the shared rule" \
     "pr \"\$L\" | grep -qF 'notify_register_check(MSBD_DIAG_REQ_NOTE, &tok)' && pr \"\$L\" | grep -qF 'return MSBDDiagLeaseFresh(ts, (uint64_t)time(NULL)) != 0;'"
  sc "  ... each tick first checks the lease and stops the timer when it is gone (zero at rest)" "pr \"\$T\" | sed -n 2p | grep -qF 'if (!DMDiagLeaseActive()) { DMDiagStop(); return; }'"
  sc "  ... one walk at a time, off the main thread (a utility queue)" \
     "pr \"\$T\" | grep -qF 'if (gDiagBusy) return;' && pr \"\$T\" | grep -qF 'dispatch_async(q, ^{' && pr \"\$T\" | grep -qF 'QOS_CLASS_UTILITY'"
  sc "  ... paced by the walk's budget (2 s, or 5 s after a slow walk), stopped when the lease is gone" \
     "pr \"\$T\" | grep -qF 'if (DMDiagLeaseActive()) DMDiagSchedule(MSBDTCNextInterval(ms)); else DMDiagStop();'"
  sc "  ... the note starts or stops it, and carries the feature's marker" \
     "pr \"\$E\" | grep -qF 'DM_FEATURE_MARK(\"advanced-diagnostics\");' && pr \"\$E\" | grep -qF 'if (DMDiagLeaseActive()) DMDiagTick(); else DMDiagStop();'"
  sc "  ... set up with the memory monitor's own notes" "fn $M 'static void DMMemMonEnsureIPC(void) {' | grep -qF 'DMDiagEnsureIPC();'"
  sc "  ... SpringBoard reads only itself (its own images and its own pid's usage)" \
     "fn $M 'static NSDictionary *DMDiagCostNow(double *walkMs) {' | grep -qF 'proc_pid_rusage(getpid(), RUSAGE_INFO_V2' && ! fn $M 'static NSDictionary *DMDiagCostNow(double *walkMs) {' | grep -q 'task_for_pid'"
  S=$(fn "$P" 'static mach_port_t AsidHostNamePort(void) {')
  sc "helper: the host NAME port, its class checked to be IKOT_HOST before any zone call (never a rate-limited host_priv call)" \
     "pr \"\$S\" | grep -qF 'if (mach_port_kobject(mach_task_self(), name, &type, &addr) != KERN_SUCCESS || type != MSBD_IKOT_HOST) return MACH_PORT_NULL;' && fn $P 'static long AsidMaps(int *status) {' | grep -qF 'mach_port_t h = AsidHostNamePort();' && [ \$(grep -c 'mach_zone_info(' $P) = 1 ] && grep -qF 'mach_zone_info(h, &names' $P"
  sc "  ... a reading where a process came or went is taken again; at most one reading every 2 s; off the main queue" \
     "grep -qF 'if (p0 != p1 || p0 <= 0) { usleep(100000); continue; }' $P && fn $P 'static void AsidRequest(void) {' | grep -qF 'if (now - last < 2.0 && now >= last) return;' && fn $P 'static void AsidRequest(void) {' | grep -qF 'dispatch_async(q, ^{'"
  sc "  ... the answer written the helper's own way: its own folder, a new file, its mode on the open file, put in place (test-asidanswer.sh)" \
     "grep -qE '^#define MSBD_ASID_DIR +\"/var/jb/var/lib/sshtoggled-engines\"' $A && grep -qE '^#define MSBD_ASID_PATH +MSBD_ASID_DIR \"/address-space.plist\"' $A && fn $P 'static BOOL AsidWriteAnswer(NSDictionary *d) {' | grep -qF 'char tmp[] = MSBD_ASID_DIR \"/.address-space.XXXXXX\";' && fn $P 'static BOOL AsidWriteAnswer(NSDictionary *d) {' | grep -qF 'fchmod(fd, 0644) == 0' && fn $P 'static void AsidReadOnce(void) {' | grep -qF 'AsidWriteAnswer(d);' && ! grep -vF 'if (mkdir(MSBD_ASID_DIR, 0755) == 0) chmod(MSBD_ASID_DIR, 0755);' $P | grep -qE '[^f]ch(own|mod)\(|writeToFile|MSBD_ADVDIAG_CACHE_DIR'"
  sc "  ... and the page reads it there" "grep -qF 'dictionaryWithContentsOfFile:@MSBD_ASID_PATH]' $PG && ! grep -q 'MSBD_ASID_OLD_PATH' $PG"
  sc "page: the lease taken when it appears, let go when it disappears and when Settings goes to the background" \
     "fn $PG '- (void)viewWillAppear:(BOOL)animated {' | grep -qF '[self msb_start];' && fn $PG '- (void)viewWillDisappear:(BOOL)animated {' | grep -qF '[self msb_stop];' && grep -qF 'UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { [ws msb_stop]; }' $PG && fn $PG '- (void)msb_stop {' | grep -qF '[self msb_lease:NO post:YES];'"
  sc "  ... leaving cancels a running check" "fn $PG '- (void)msb_stop {' | grep -qF 'if (_run) _run->cancel = 1;'"
  sc "  ... the lease renewed on the 2 s tick only" "fn $PG '- (void)msb_start {' | grep -qF 'timerWithTimeInterval:2.0 repeats:YES' && fn $PG '- (void)msb_start {' | grep -qF '[s msb_lease:YES post:NO];'"
  sc "  ... one address-space reading per open and per Refresh" "fn $PG '- (void)msb_start {' | grep -qF '[self msb_askAsid];' && grep -qF -- '- (void)msb_refreshAsid:(PSSpecifier *)spec { [self msb_askAsid];' $PG"
  sc "  ... a cancelled check keeps nothing; the last 5 results only" \
     "grep -qF 'if (ok) [s msb_save:&r];' $PG && fn $PG '- (void)msb_save:(const MSBDPerfResult *)r {' | grep -qF 'while (list.count > MSBD_DIAG_RESULTS_MAX) [list removeLastObject];'"
  sc "  ... SpringBoard's numbers only from this open (never an old file shown as live)" "grep -qF 'BOOL fresh = cost && t >= _openedAt - 1.0 && now - t <= 7.0;' $PG"
  sc "  ... the address-space group hidden or shown by the helper's answer (the shared rule), not by a version list" \
     "grep -qF 'int show = MSBDAsidShow(answered, [as[@\"status\"] intValue], [as[@\"leaked\"] longValue]);' $PG && ! grep -q 'isOperatingSystemAtLeastVersion' $PG"
  return $n
}
fails=0
fresh; out=$(sites "$W/t") && echo "PASS  wiring checks ($(grep -c '^  sc ' "$0") checks)" || { echo "$out"; echo "FAIL  wiring checks"; fails=1; }
mutant() {   # $1 name, $2 file, $3 perl -0 expression
  fresh; local f="$W/t/$2"; cp "$f" "$f.orig"; perl -0pi -e "$3" "$f"
  if cmp -s "$f" "$f.orig"; then echo "FAIL  made-to-fail '$1': the change did not apply (test out of date)"; fails=1; return; fi
  rm -f "$f.orig"
  if sites "$W/t" >/dev/null; then echo "FAIL  made-to-fail '$1' passed the checks"; fails=1; else echo "PASS  made-to-fail caught: $1"; fi
}
mutant "the switch held at 0 (this test is for the shipped state)" common/AdvDiag.h 's/#define MSBD_ADVDIAG_SHIPPED 1/#define MSBD_ADVDIAG_SHIPPED 0/'
mutant "the switch's line reformatted (the Makefile's grep would miss it)" common/AdvDiag.h 's/#define MSBD_ADVDIAG_SHIPPED 1/#define  MSBD_ADVDIAG_SHIPPED 1/'
mutant "the row shown even when held" statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m 's/ && !MSBD_ADVDIAG_SHIPPED\) continue;/ \&\& 0) continue;/'
mutant "the entitlement always on" macsettings/sshtoggled/Makefile 's/ifeq \(\$\(MSBD_ADVDIAG\),1\)\nsshtoggled_CODESIGN_FLAGS = (.*)\nendif\n/sshtoggled_CODESIGN_FLAGS = $1\n/'
mutant "a second entitlement" macsettings/sshtoggled/entitlements.plist 's#<key>com.apple.private.memoryinfo</key>\n\t<true/>#<key>com.apple.private.memoryinfo</key>\n\t<true/>\n\t<key>platform-application</key>\n\t<true/>#'
mutant "the row not the last group" statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist 's#(\t\t<dict>\n\t\t\t<key>cell</key>\n\t\t\t<string>PSGroupCell</string>\n\t\t\t<key>footerText</key>\n\t\t\t<string>Tweak Resource Breakdown.*?</dict>\n\t\t<dict>.*?OP_ADVANCED_DIAGNOSTICS.*?</dict>\n)(.*?)(\t</array>)#$2$1$3#s; s#(\t\t<dict>\n\t\t\t<key>action</key>\n\t\t\t<string>msb_restoreOptPerf:</string>.*?</dict>\n)(\t\t<dict>\n\t\t\t<key>cell</key>\n\t\t\t<string>PSGroupCell</string>\n\t\t\t<key>footerText</key>\n\t\t\t<string>Tweak Resource.*?</dict>\n\t\t<dict>.*?OP_ADVANCED_DIAGNOSTICS.*?</dict>\n)#$2$1#s'
mutant "an em dash in a footer" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/Runs only when you tap it\./Runs only when you tap it \xe2\x80\x94 never by itself./'
mutant "the timer runs on without the lease" statusbar/MSBDSystemUtilities.m 's/    if \(!DMDiagLeaseActive\(\)\) \{ DMDiagStop\(\); return; \}\n    if \(gDiagBusy\) return;/    if (gDiagBusy) return;/'
mutant "the walk on the main thread" statusbar/MSBDSystemUtilities.m 's/dispatch_async\(q, \^\{\n        \@autoreleasepool \{\n            double ms = 0;/dispatch_async(dispatch_get_main_queue(), ^{\n        \@autoreleasepool {\n            double ms = 0;/'
mutant "a slow walk keeps the 2 s pace" statusbar/MSBDSystemUtilities.m 's/DMDiagSchedule\(MSBDTCNextInterval\(ms\)\)/DMDiagSchedule(2.0)/'
mutant "the lease note never set up" statusbar/MSBDSystemUtilities.m 's/    DMDiagEnsureIPC\(\);\n\}/}/'
mutant "no feature marker" statusbar/MSBDSystemUtilities.m 's/        DM_FEATURE_MARK\("advanced-diagnostics"\);\n//'
mutant "the zone call with host_priv" macsettings/sshtoggled/AsidReading.h 's/mach_port_t h = AsidHostNamePort\(\);/mach_port_t h = mach_host_self();/'
mutant "the host port's class not checked" macsettings/sshtoggled/AsidReading.h 's/\|\| type != MSBD_IKOT_HOST\) return MACH_PORT_NULL;   \/\/ \(never host_priv\)/) return MACH_PORT_NULL;   \/\/ (never host_priv)/'
mutant "a reading taken while processes come and go" macsettings/sshtoggled/AsidReading.h 's/if \(p0 != p1 \|\| p0 <= 0\) \{ usleep\(100000\); continue; \}/if (p0 <= 0) { usleep(100000); continue; }/'
mutant "the request answered as fast as it is posted" macsettings/sshtoggled/AsidReading.h 's/    if \(now - last < 2\.0 && now >= last\) return;\n//'
mutant "the reading back in the user's cache folder" common/AdvDiag.h 's/(#define MSBD_ASID_DIR +)"[^"]*"/$1MSBD_ADVDIAG_CACHE_DIR/'
mutant "its mode given by name" macsettings/sshtoggled/AsidReading.h 's/fchmod\(fd, 0644\) == 0/chmod(tmp, 0644) == 0/'
mutant "the page reads the old file" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/\@MSBD_ASID_PATH/\@MSBD_ASID_OLD_PATH/'
mutant "the request listened for outside the switch" macsettings/sshtoggled/main.m 's/#if MSBD_ADVDIAG_SHIPPED\n        int t10;/        int t10;/'
mutant "the lease kept when the page goes" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/\[super viewWillDisappear:animated\];\n\t\[self msb_stop\];/[super viewWillDisappear:animated];/'
mutant "the lease kept in the background" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/usingBlock:\^\(NSNotification \*n\) \{ \[ws msb_stop\]; \}/usingBlock:^(NSNotification *n) { }/'
mutant "leaving does not cancel the check" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/\tif \(_run\) _run->cancel = 1;   \/\/ \(the check stops/\t\/\/ (the check stops/'
mutant "a cancelled check saved" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/if \(ok\) \[s msb_save:&r\];/[s msb_save:\&r];/'
mutant "results kept forever" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/\twhile \(list\.count > MSBD_DIAG_RESULTS_MAX\) \[list removeLastObject\];\n//'
mutant "an old SpringBoard file shown as live" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/BOOL fresh = cost && t >= _openedAt - 1\.0 && now - t <= 7\.0;/BOOL fresh = cost != nil;/'
mutant "the group hidden by a version list" statusbar/macstatusbarprefs/MSBAdvancedDiagnosticsController.m 's/BOOL waiting = !answered/if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}]) show = kMSBDAsidShowHidden;\n\tBOOL waiting = !answered/'
[ $fails = 0 ] && echo "test-advdiag: ALL PASSED" || { echo "test-advdiag: FAILED"; exit 1; }
