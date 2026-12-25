#!/bin/bash
# Mac test of -[SpringBoard launchApplicationWithIdentifier:suspended:] with Aerial, Zetsu or MilkyWay4 (1.8.0 item 8, GitHub #10: InstaLauncher 2):
# the rule (statusbar/SBLaunchRule.h, test-sblaunch.c), then the hook as built in StatusBar.x -- Zetsu's repeat check first, the rule with the
# caller's image, then the same decision as an open request from outside (its window forward, or a new window with Open Apps as Windows).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
clang -Wall -Wno-unused-function -o "$W/tsl" test-sblaunch.c
"$W/tsl"
fails=0
# which display was tapped, which is in use (1.9.5.2): the window core's own three functions, run against stand-ins for SpringBoard's objects
{ echo '#include "../test-shim.h"'; for f in DMOtherDisplayOf DMIconTapOtherDisplay DMActiveOtherDisplay; do awk -v f="static UIScreen *$f(" 'index($0, f) == 1 {p=1} p {print} p && /^}/ {exit}' "$W/m07view.x"; done; } > "$W/otherdisplay.h"
OD() { clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -DFUNCS="\"$1\"" -o "$W/tod" test-otherdisplay.m 2>"$W/tod.err" && "$W/tod"; }
sed -i '' 1d "$W/otherdisplay.h"
if OD "$W/otherdisplay.h"; then :; else head -5 "$W/tod.err"; echo "FAIL  the display of a tap and the one in use (test-otherdisplay.m)"; fails=1; fi
# (made to fail: the iPad's own scene taken for another display, the number not kept, a setting of another kind taken for the scene)
mut() { sed "$2" "$W/otherdisplay.h" > "$W/od-mut.h"; if cmp -s "$W/otherdisplay.h" "$W/od-mut.h"; then echo "FAIL  the copy made to fail is no copy: $1"; fails=1; elif OD "$W/od-mut.h" > /dev/null; then echo "FAIL  not caught: $1"; fails=1; else echo "PASS  caught: $1"; fi; }
mut "the iPad's own screen counts as another display" 's/return s != \[UIScreen mainScreen\] ? s : nil;/return s;/'
mut "the number found is not kept" 's/ at = i;/ (void)0;/'
mut "a method of another shape is called all the same" 's/ || !DMSMSigOK(settings, get, .*"objectForActivationSetting:")//'
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
mkdir -p "$W/m07"; { cat "$W/sb-m08/StatusBar.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' $S > "$W/fn"; [ -s "$W/fn" ]; }
awk '/^- \(BOOL\)launchApplicationWithIdentifier:\(id\)identifier suspended:\(BOOL\)suspended \{/{f=1} f {print} f && /^}/ {exit}' $S > "$W/hook"
check "the hook: Zetsu's own repeats first (one scene kept), then the launch as every other one -- the engine found from its caller's address, not a guess" \
  "awk '/const char \*engine = DMSBLaunchEngineFrom\(ra\);/{e=NR} /DMSwallowZetsuRelaunch\(identifier, engine\)\) return YES;/{z=NR} /DMSBLaunchOpensWindow\(identifier, suspended, engine\)\) return YES;/{w=NR} /return %orig;/{o=NR} END{exit !(e && z > e && w > z && o > w)}' $W/hook \
   && grep -q 'void \*ra = __builtin_return_address(0);' $W/hook"
check "  ... the engine up the callers (review 8): the call stack from the hook's return address (unsigned on arm64e, found wherever this is inlined, else that caller alone), SBLaunchRule.h's walk with dladdr's images and our own image; Zetsu's repeat check takes the same engine" \
  "fn 'const char *DMSBLaunchEngineFrom(void *caller) {' && grep -q 'caller = ptrauth_strip(caller, ptrauth_key_return_address);' \$W/fn && grep -q 'int n = backtrace(stack, kMSBDSBLaunchCallerDepth + 4), i = 0;' \$W/fn && grep -q 'while (i < n && stack\[i\] != caller) i++;' \$W/fn \
   && grep -q 'if (i == n) { stack\[0\] = caller; i = 0; n = 1; }' \$W/fn && grep -q 'return MSBDSBLaunchEngineCaller(stack + i, n - i, DMSBLaunchImageOf, ours);' \$W/fn \
   && grep -q 'if (!ours) ours = DMSBLaunchImageOf((const void \*)DMSBLaunchEngineFrom);' \$W/fn && grep -q '^static const char \*DMSBLaunchImageOf(const void \*a) { Dl_info di; return a && dladdr(a, &di) ? di.dli_fname : NULL; }' $S \
   && fn 'BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine) {' && grep -q 'if (!engine || !strstr(engine, \"/Zetsu.dylib\")) return NO;' \$W/fn && ! grep -q 'dladdr' \$W/fn"
check "  ... in the window launch group, which every window engine installs (WindowLaunch)" \
  "awk '/^%group WindowLaunch\$/{g=NR} /^- \(BOOL\)launchApplicationWithIdentifier:\(id\)identifier suspended:\(BOOL\)suspended \{/{h=NR} END{exit !(g && h > g)}' $S && grep -q '%init(WindowLaunch)' $S"
check "the decision: SBLaunchRule.h with the engine making the call and the Lock Screen / Cover Sheet (review 6), on the main thread; then an open request's own: its window (here or on another desktop), else a new window when it may open as one" \
  "fn 'BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine) {' && grep -q 'if (!MSBDSBLaunchToWindow(suspended, gForceFullScreenLaunch, locked, DMSMEngine(), DMActiveEngine() != DMEngineNone, engine)) return NO;' \$W/fn \
   && grep -q 'BOOL locked = DMLockUp(DMSBManager(\"SBLockScreenManager\")) || DMCoverSheetShown();' \$W/fn && grep -q '!pthread_main_np()' \$W/fn \
   && grep -q 'BOOL hasWindow = DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID);' \$W/fn && grep -q 'BOOL windowable = !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID);' \$W/fn \
   && grep -q 'BOOL done = DMWindowedLaunch(bundleID);' \$W/fn && grep -q 'return done;' \$W/fn && grep -q '#include \"SBLaunchRule.h\"' $S"
check "  ... the same decision as the open requests from outside (SBMainWorkspace's hook): its window, or a new window" \
  "grep -q 'BOOL hasWindow = !background && bundleID.length && (DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID));' $S && grep -q 'BOOL windowable = !background && bundleID.length && !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID);' $S"
check "our own full-screen launch goes through it marked (gForceFullScreenLaunch around SpringBoard's call), the window launch's own marks keep a launch we started from opening twice" \
  "fn 'static void DMOpenFullScreen(NSString *bundleID) {' && awk '/gForceFullScreenLaunch = YES;/{y=NR} /launchApplicationWithIdentifier:bundleID suspended:NO/{l=NR} /gForceFullScreenLaunch = NO;/{n=NR} END{exit !(y && l > y && n > l)}' \$W/fn"
awk '/^- \(void\)_handleOpenApplicationRequest:\(id\)request options:\(id\)options activationSettings:\(id\)settings origin:\(id\)origin withResult:\(id\)result \{/{f=1} f {print} f && /^}/ {exit}' $S > "$W/open"
check "the open requests from outside (SBMainWorkspace's hook): SBLaunchRule.h's rule with -isUILocked alone (1.8.1 item 3; the Cover Sheet in the test sent SpringBoard's second call, the unlocked one, to its own open too: review 1.8.1, 1), before our launch takes the request" \
  "grep -q '^    BOOL locked = DMLockUp(DMSBManager(\"SBLockScreenManager\"));' \$W/open && ! grep -v 'msb-open-locked-asbuilt' \$W/open | grep -q 'DMCoverSheetShown' \
   && grep -q 'if (bundleID.length && MSBDSBOpenToWindow(background, gForceFullScreenLaunch, locked, hasWindow, windowable) && DMAnswerOpenOnceRunning(result, bundleID)) {' \$W/open \
   && awk '/BOOL locked = DMLockUp/{l=NR} /MSBDSBOpenToWindow\(/{r=NR} /DMWindowedLaunch\(bundleID\);/{w=NR} /DMCoverSheetPutAway\(bundleID\);/{p=NR} END{exit !(l && r > l && w > r && p > w)}' \$W/open \
   && awk '/#include \"SBLaunchRule.h\"/{i=NR} /^%group WindowLaunch\$/{g=NR} END{exit !(i && g > i)}' $S"
check "who asked (1.8.8.1 B67): SBLaunchRule.h's MSBDOpenRequesterIsBackground alone, in the open request hook and in the Stage Manager engine's; no sharingd case anywhere (AirDrop's and the share sheet's opens are opens like any other, their URL handed to the window)" \
  "grep -q '^    BOOL background = MSBDOpenRequesterIsBackground(originName.UTF8String);' \$W/open && fn 'static void DMSMOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {' && grep -q 'BOOL background = MSBDOpenRequesterIsBackground(originName.UTF8String);' \$W/fn \
   && ! grep -v '^ *//' $S | grep -q 'sharingd' && ! grep -q 'isAirDrop\\|BOOL airDrop' $S && grep -q 'static inline int MSBDOpenRequesterIsBackground(const char \\*name) {' ../statusbar/SBLaunchRule.h"
check "  ... the URL and the actions of the request go to the window, whoever asked (the file AirDrop or the share sheet hands over is the request's URL)" \
  "awk '/MSBDSBOpenToWindow\\(background,/{r=NR} /NSURL \\*url = DMPayloadURL\\(options\\);/{u=NR} /NSArray \\*actions = DMPayloadActions\\(options\\);/{a=NR} /if \\(url\\) DMDeliverURLToWindow\\(bundleID, url, 0\\);/{d=NR} END{exit !(r && u > r && a > u && d > a)}' \$W/open"
check "  ... the Cover Sheet put away only when it is still fully down (-isUILocked NO with it: no SpringBoard step asked); leaving, nothing to do" \
  "fn 'static void DMCoverSheetPutAway(NSString *bundleID) {' && grep -q 'isEqualToString:@\"Y\"\] || !\[cs respondsToSelector:sel\]) return;' \$W/fn && grep -q 'DMBoolStr(cs, @\"isPresented\")' \$W/fn"
check "  ... the window launch's own test stays -isUILocked (the second call passes it); Stage Manager's question reads the same (asked at the second call; the Cover Sheet put away as it asks)" \
  "fn 'static BOOL DMWindowedLaunchEligible(NSString *bundleID) {' && grep -q 'if (DMLockUp(lock)) return NO;' \$W/fn \
   && fn 'static void DMSMOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {' && grep -q 'BOOL locked = DMLockUp(DMSBManager(\"SBLockScreenManager\"));' \$W/fn && ! grep -q 'DMCoverSheetShown' \$W/fn && awk '/DMSMFitAskThen\(bundle, leftB, rightB,/{a=NR} /DMCoverSheetPutAway\(bundle\);/{b=NR} END{exit !(a && b > a)}' \$W/fn"
check "  ... the launch call stays with the Cover Sheet in its test: SpringBoard's own launch puts it away, nothing else would (no tap in Notification Center comes this way)" \
  "fn 'BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine) {' && grep -q 'BOOL locked = DMLockUp(DMSBManager(\"SBLockScreenManager\")) || DMCoverSheetShown();' \$W/fn"
check "debug only: the open request's reading as before the review's finding (/tmp/msb-open-locked-asbuilt) and the lock's state logged at each request" \
  "awk '/^#if DEBUG\$/{d=1} /^#endif/{d=0} d&&/DMTestFlag\\(\"\\/tmp\\/msb-open-locked-asbuilt\"\\)/{print \"ok\"}' \$W/open | grep -q ok && awk '/^#if DEBUG\$/{d=1} /^#endif/{d=0} d&&/^static NSString \\*DMLockRead\\(void\\) \\{/{print \"ok\"}' $S | grep -q ok"
check "debug only: the call as built (/tmp/msb-sblaunch-asbuilt) and every caller logged" \
  "fn 'BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine) {' && grep -q 'DMTestFlag(\"/tmp/msb-sblaunch-asbuilt\")' \$W/fn && grep -q '\[sblaunch\] launch call for' $W/hook"
awk '/^- \(void\)activateApplication:\(id\)app fromIcon:\(id\)icon location:\(id\)location activationSettings:\(id\)settings actions:\(id\)actions \{/{f=1} f {print} f && /^}/ {exit}' $S > "$W/icon"
check "an icon tapped on another display (1.9.5.2, 458): the rule asked first, with the tap's own display and the app's window; then SpringBoard's own launch and nothing else -- before the window launch, the iPad's App Library left alone" \
  "grep -q 'BOOL elsewhere = icon && bundleID.length && DMActiveEngine() != DMEngineNone && DMIconTapOtherDisplay(settings) != nil;' \$W/icon \
   && grep -q 'if (MSBDLaunchStaysOnItsDisplay(DMActiveEngine() != DMEngineNone, elsewhere, elsewhere && (DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID)))) {' \$W/icon \
   && awk '/MSBDLaunchStaysOnItsDisplay/{r=NR} /^        %orig;\$/{if (r && !o) o=NR} /^        return;/{if (o && !x) x=NR} /DMWindowedLaunch\(bundleID\);/{w=NR} END{exit !(r && o > r && x == o + 1 && w > x)}' \$W/icon"
check "an open request while another display is in use (Spotlight, a link there): the same rule, after the app's window is looked for and before the window launch" \
  "grep -q 'if (windowable && MSBDLaunchStaysOnItsDisplay(1, DMActiveOtherDisplay() != nil, hasWindow)) {' \$W/open \
   && awk '/BOOL windowable = /{a=NR} /DMActiveOtherDisplay\(\)/{b=NR} /windowable = NO;/{c=NR} /MSBDSBOpenToWindow\(background,/{d=NR} END{exit !(a && b > a && c > b && d > c)}' \$W/open"
check "the one-time notice says where apps open now (its old advice, the App Library, is gone)" \
  "grep -q 'Apps you open on this display open there, where iPadOS places them. Windows stay on the iPad' ../statusbar/MSBDDisplayRegistry.m && ! grep -q 'on this display open full screen' ../statusbar/MSBDDisplayRegistry.m && ! grep -q 'open them from its App Library' ../statusbar/MSBDDisplayRegistry.m"
[ $fails = 0 ] && echo "test-sblaunch wiring: all passed" || { echo "test-sblaunch wiring: FAILED"; exit 1; }
