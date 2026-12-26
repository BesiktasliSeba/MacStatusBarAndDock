#!/bin/bash
# test-ext15r8.sh: The iPadOS 15 desktop on an external display: opens between the TV and the iPad (21 Dec 2026).
#   links   SpringBoard refused every link and every app start asked for by an app on the TV ("neither visible nor entitled")
#   back    an app opened again while it lives on the TV was brought to the front on the iPad, in the TV's geometry
#   names   an app's scenes were found by a part of the name: a launcher's id is the beginning of its game player's
# The pure rules are cut out of statusbar/Ext15Desktop.m (E15R8_E: another copy) and run on the Mac (test-ext15r8.m); then the site checks in
# Ext15Desktop.m, MSBDWindowCore.x (E15R8_C) and MSBDLegacyEngines.x (E15R8_L); then made-to-fail copies, each must fail (E15R8_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E0=${E15R8_E:-../statusbar/Ext15Desktop.m}; C0=${E15R8_C:-../statusbar/MSBDWindowCore.x}; L0=${E15R8_L:-../statusbar/MSBDLegacyEngines.x}; S0=../statusbar/MSBDWindowState.x
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
PURE=(
  'static BOOL XSceneNameGoesOn(NSString *rest) {'
  'static BOOL XSceneIsOf(NSString *sid, NSString *bundle) {'
  'static BOOL XSceneIsOwnTV(NSString *sid) {'
  'static BOOL XTVMayOpen(BOOL has, BOOL asksOpen, BOOL onTV, BOOL minimized, BOOL locked) {'
  'static int XTVOpenRoute(BOOL desktop, BOOL targetOnTV, BOOL openerOnTV, BOOL openerOwnTVScene, BOOL targetHasIPadWindow, BOOL windowable) {'
  'static BOOL XTVJustLeft(double leftAt, double now) {'
  'static int XTVSceneForeground(BOOL thisIsIt, BOOL putAway, BOOL locked) {'
  'static BOOL XTVAwayAgain(int tries) {'
  'static BOOL XTVCovered(NSUInteger index, NSArray<NSNumber *> *fillsScreen, NSArray<NSNumber *> *shown) {'
  'static BOOL XTVOpenerLeaves(BOOL openerOnTV, BOOL backToItsOpener, BOOL openerOwnTVScene, int route, BOOL same) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r8.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r8.inc"
  done
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror=implicit-function-declaration -I"$2" \
    -framework Foundation -o "$2/t" test-ext15r8.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
insideswitch() {   # $1 file, $2 text: is the first line holding it inside "#if MSBD_EXT15" (not its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#(else|elif)/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; found = 1; exit }
    END { if (!found) print "missing" }' "$1"
}
before() {   # $1 text, $2 first, $3 second: both there, the first on an earlier line
  local a b
  a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
sites() {   # $1 Ext15Desktop.m, $2 MSBDWindowCore.x, $3 MSBDLegacyEngines.x, $4 quiet: the number of site checks that fail
  local E=$1 C=$2 L=$3 q=$4 n=0 B
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  # -- names
  [ "$(grep -c 'containsString:bundle\]' "$E")" = 0 ] && [ "$(grep -c 'XSceneIsOf(' "$E")" -ge 6 ] && ok "names: every scene is matched by the whole bundle id" || no "names: a scene is still matched by a part of the name"
  B="$(fn "$E" 'static id XSceneFor(NSString *bundle) {')$(fn "$E" 'static id XSceneQuiet(NSString *bundle) {')"
  [ "$(grep -c 'return XMainSceneIn(list);' <<< "$B")" = 2 ] && ok "names: an app's scene is its main one, not its own TV scene" || no "names: the first scene of the list is taken"
  # -- links
  B=$(fn "$E" 'static BOOL hHasEntitlement(id self, SEL _cmd, NSString *name) {')
  before "$B" 'BOOL has = oHasEntitlement(self, _cmd, name);' '![name isEqualToString:@"com.apple.springboard.openurlinbackground"] || ![NSThread isMainThread]) return has;' \
    && ok "links: the system's own answer first; only this one entitlement, only on the main thread" || no "links: the hook answers for more than the one question"
  has 'if (!a || !XTVMayOpen(NO, YES, YES, a.box.hidden, gTVLocked)) return NO;' && ok "links: the rule decides, with the TV window's own state" || no "links: the rule is not asked"
  B=$(fn "$E" 'static void XInstallHooks(void) {')
  has 'if (fp && class_getInstanceMethod(fp, he)) hook(fp, he, (IMP)hHasEntitlement, (IMP *)&oHasEntitlement);' && ok "links: hooked with the desktop's other hooks (iPadOS 15, the switch on)" || no "links: the hook is not installed"
  # -- back
  B=$(fn "$E" 'int MSBExt15OpenRoute(NSString *bundle, NSString *origin, BOOL hasWindow, BOOL windowable) {')
  has 'if (!MSBExt15DesktopUp() || !bundle.length || gTVLocked) return 0;' && has 'XTVGoneNow(' && has 'XTVDropStale(bundle' && ok "back: no route without a desktop, for a TV that has gone, or to a process that has ended" || no "back: a dead desktop or app can take the open"
  B=$(fn "$E" 'void MSBExt15OpenOnTV(NSString *bundle, NSString *origin, int route) {')
  before "$B" 'if (route == 1) XTVBringBack(bundle);' 'gTVBackQuiet = YES; XTVBack(origin); gTVBackQuiet = NO;' && before "$B" 'XTVBack(origin);' 'if (ownScene && route) MSBExt15IPadHome(origin);' && has 'if (!same) gTVOpenedBy[bundle] = origin;' && ok "back: the opened window first, then the game's box goes, then the iPad goes Home" || no "back: the order is wrong"
  B=$(fn "$C" '- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {')
  before "$B" 'if (DM_EXT15 && !background && !locked && bundleID.length && [NSThread isMainThread] && DMOpenOnTVDesktop(bundleID, originName, options, result, hasWindow, windowable)) return;' 'MSBDSBOpenToWindow(background' && ok "back: every open request asks for the TV first; never a background launch, never while locked" || no "back: the open request does not ask"
  B=$(fn "$E" 'void MSBExt15TVWindowAction(NSString *what) {')
  has 'if ([what isEqualToString:@"ipad"]) { XTVMoveToIPad(bundle); return; }' && B=$(fn "$E" 'static void XTVMoveToIPad(NSString *bundle) {   //') && before "$B" 'XTVSentToIPad(bundle, YES);' 'if (!app.external) {' && before "$B" 'id sc = app.scene; XTVBack(bundle);' 'XUpdateScene(sc, ' && ok "away: Move to iPad sends the app's own TV scene to the background and remembers it" || no "away: Move to iPad does not last"
  B=$(fn "$E" 'static void XAnimateMinimize(UIView *box, NSString *bundle, BOOL restore) {')
  before "$B" 'if (app && !app.minimized) return;' 'if (app && gTVApps[bundle] == app) XTVSceneFollows(app, bundle, YES);' && before "$B" 'box.hidden = YES;' 'XTVSceneFollows(app, bundle, YES);' && ok "rests: a window in the Dock, its flight over: its app goes to the background" || no "rests: the app of a minimized window goes on in the foreground"
  B=$(fn "$E" 'static void XTVSceneFollows(MSBExt15TVApp *a, NSString *bundle, BOOL away) {')
  before "$B" 'if (stays || want == 1) a.awayTries = 0;' 'if (stays || (want == 0 && !XTVAwayAgain(a.awayTries++))) return;' && before "$B" '!XTVAwayAgain(a.awayTries++)' 'XUpdateScene(a.scene,' \
    && ok "rests: an app that Aerial keeps awake is not sent away every second for ever" || no "rests: an app with a window on the iPad too is sent to the background every second for ever"
  B=$(fn "$E" 'static BOOL XTVBringBack(NSString *bundle) {')
  before "$B" 'XTVSceneFollows(on, bundle, NO);' 'XFocusScene(on.scene, @"MSBExt15TVDock");' && ok "rests: the window comes back: the foreground first, then the keyboard" || no "rests: the keyboard is asked for while the app is in the background"
  B=$(fn "$E" 'static void XWatchExternalScenes(BOOL on) {')
  [ "$(grep -c 'XTVSceneFollows(a, bundle, a.box.hidden);' <<< "$B")" = 2 ] && ok "rests: the 1 s look has every app follow its window" || no "rests: an app can stay asleep behind its window, or awake in the Dock"
  B=$(fn "$E" 'static void XTVBack(NSString *bundle) {')
  has 'if ((opens != 0 || !gTVLocked) && ' && has 'NSSelectorFromString(@"setForeground:"), opens == 0);' && ok "rests: from the Dock to the iPad: in the foreground there" || no "rests: an app that was in the TV's Dock comes to the iPad asleep"
  before "$(cat "$S0")" 'if (DM_EXT15 && m && MSBExt15InSightOnTV(b)) m = NO;' 'gMinimizedOnlyApps = [set copy];' && ok "rests: an app in sight on the TV is asked about its own notifications" || no "rests: an app in front on the TV shows banners for itself"
  B=$(fn "$E" 'void MSBExt15MoveToTV(NSString *bundle) {')
  before "$B" 'XTVAdd(bundle, XTVScale());' 'if (a && !a.external) MSBExt15IPadHome(bundle);' && [ "$(grep -c 'MSBExt15IPadHome(bundle)' "$E")" = 3 ] && ok "away: a full-screen app of the iPad that moves to the TV leaves the iPad on its Home Screen" || no "away: the iPad stays black when its full-screen app moves to the TV"
  [ "$(grep -c 'if (!bundle.length || gTVApps\[bundle\] || XTVJustLeft(gTVLeftAt\[bundle\].doubleValue, CACurrentMediaTime())) continue;' "$E")" = 1 ] && [ "$(grep -c 'gTVLeftAt\[origin\] = @(CACurrentMediaTime());' "$E")" = 1 ] \
    && ok "away: a game that went back is not put over its launcher again" || no "away: the 1 s watch puts a game that went back over its launcher again (black)"
  B=$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {')
  has 'double sc = fs ? MSBDTVFullAppScale(XTVLong()) : MAX(1, scale);' && has 'size = CGSizeMake(round(b.size.width / sc), round(b.size.height / sc)); }' && has 'id tvCfg = XTVConfigAtScale(sc);' && has 'a.fullScreen = fs; a.k = sc;' \
    && [ "$(grep -c 'q.count > 2 ? \[q\[2\] doubleValue\] : XTVScale());' "$E")" = 1 ] && ok "size: a full-screen app has its own scale on the display, whichever way it comes and whatever the desktop's size" || no "size: a full-screen app can come at the wrong scale (twice too big, cut off)"
  B=$(fn "$E" 'id MSBExt15TVSceneSettings(id scene, id settings) {')
  before "$B" 'id s = XTVSentSettings(i, settings); if (s) return s;' 'if (!gTVApps.count ||' && [ "$(grep -c 'XTVSentToIPad(bundle, NO);' "$E")" = 2 ] && [ "$(grep -c 'if (!XSceneQuiet(b)) XTVSentToIPad(b, NO);' "$E")" = 1 ] \
    && ok "away: an app moved to the iPad stays there until it is asked for on the TV or has ended" || no "away: an app moved to the iPad comes back to the TV by itself"
  B=$(fn "$C" 'BOOL MSBExt15UserAction(id request, id options, id origin, id result) {')
  has 'if (!MSBExt15InSightOnTV(originName) && ![[DMFrontApp() bundleIdentifier] isEqualToString:originName] && !DMHasWindowFor(originName)) return NO;' && before "$B" 'DMLockUp(' 'return DMOpenOnTVDesktop(' \
    && ok "back: an app's own link takes the same way, only from an app in sight, never while locked" || no "back: an app's own link is not handled, or handled for any app"
  B=$(fn "$E" 'static void hUserAction(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {')
  has 'if (!done) oUserAction(self, _cmd, request, options, settings, origin, result);' && [ "$(grep -c 'hook(mw, ua, (IMP)hUserAction, (IMP \*)&oUserAction);' "$E")" = 1 ] && ok "back: the user action is hooked; what is not for the TV goes on as before" || no "back: the user action is not hooked"
  B=$(fn "$C" 'static BOOL DMOpenOnTVDesktop(NSString *bundleID, NSString *originName, id options, id result, BOOL hasWindow, BOOL windowable) {')
  before "$B" 'if (route && DMAnswerOpenOnceRunning(result, bundleID)) {' 'MSBExt15OpenOnTV(bundleID, originName, route);' && before "$B" 'MSBExt15OpenOnTV(bundleID, originName, route);' 'if (url) DMDeliverURLToWindow(bundleID, url, 0);' && has 'MSBExt15OpenOnTV(bundleID, originName, 0);' && ok "back: the iPad's way asks for the opener's leave too" || no "back: a game that goes back the iPad's way stays"
  B=$(fn "$E" 'static void XTVBack(NSString *bundle) {')
  has 'int opens = gTVBackQuiet || a.quits ? 3 : XTVBackOpens(' && has 'NSSelectorFromString(@"setForeground:"), opens == 0);' && has 'if (hasWindow && opens != 3) MSBExt15StageMinimize(bundle, NO);' && ok "back: a game that leaves goes to the background, nothing opens on the iPad" || no "back: a game that leaves is opened on the iPad"
  [ "$(insideswitch "$C" 'MSBExt15OpenRoute(bundleID')" = yes ] && ok "back: inside the build switch" || no "back: not inside the build switch"
  B=$(fn "$C" 'static void DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) {')
  has 'if (DM_EXT15) scene = MSBExt15TVSceneOf(bundleID);' && ok "back: the link goes to the scene on the TV" || no "back: the link can go to another scene"
  B=$(fn "$L" 'static BOOL DMSurfaceWindowForApp(NSString *bundleID) {')
  has 'if (DM_EXT15 && !MSBDMemoryLaunchWaits(bundleID) && MSBExt15SurfaceOnTV(bundleID))' && ok "back: the iPad's icon of an app that is only on the TV brings its TV window forward" || no "back: the iPad's icon opens the TV scene on the iPad"
  B=$(fn "$E" 'static void XAllOff(void) {')
  before "$B" 'NSArray<NSString *> *order = XTVKeysBackToFront();' 'gTVBackQuiet = !gFollowingMode && XTVCoveredByFullScreen(b, order);' && has '@finally { gTVBackQuiet = NO; }' && [ "$(grep -c 'in XTVKeysBackToFront()) if' "$E")" = 1 ] && ok "unplugged: back to front, a covered launcher to the background; a rebuild keeps the order too" || no "unplugged: the launcher can land over its game"
  B=$(fn "$E" 'static void XWatchExternalScenes(BOOL on) {')
  before "$B" '!XBool(sst, @"isForeground")) continue;' 'XTVAddExternal(bundle);' && ok "back: the TV scene of an app that was left is not put back on the desktop" || no "back: a left game's last picture can come back over the launcher"
  # -- edges: what comes late, twice or half
  B="$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {')$(fn "$E" 'static void XTVAddExternal(NSString *bundle) {')$(fn "$E" 'static void XTVBar(void) {')$(fn "$E" 'static void XTVDock(void) {')"
  ! has 'XWindowOn(' && [ "$(grep -c 'if (!gTVWindow) return;' <<< "$B")" = 4 ] && ok "late: an app that comes up after the display has gone builds no bare window" || no "late: a bare window is built outside XAutoDesktop"
  B=$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {')
  before "$B" 'if (gTVLocked) {' 'gTVPendingBack = MSBDTVRecordsMerge(gTVPendingBack, @[gTVComing[bundle]' && before "$B" 'if (gTVLocked) {' 'id scene = XSceneFor(bundle);' && ok "late: nothing opens under the Lock Screen, it waits for the unlock" || no "late: a window opens while the iPad is locked"
  B=$(fn "$E" 'static void XTVAddUp(NSString *bundle, double sc) {')
  before "$B" 'BOOL window = MSBExt15HasIPadWindow(bundle);' 'XTVAdd(bundle, sc);' && has 'if (!window && XTVTookItsWindow(bundle)) MSBExt15IPadHome(bundle);' && [ "$(grep -c 'XTVAddUp(bundle, ' "$E")" = 2 ] \
    && ok "late: an app that came up full screen on the iPad does not leave it black" || no "late: the iPad stays black after an app that cannot be a window"
  B=$(fn "$E" 'static void XShowControlCenterOnTV(void) {')
  has 'if (v.superview != gCCHolder) gCCHome = v.superview;' && ok "twice: Control Center keeps its home on the iPad" || no "twice: Control Center opened again at once never goes back to the iPad"
  B=$(fn "$E" 'static BOOL XFDStage(NSString *bundle) {')
  has 'MSBDHandPut(file, way, gFDName.fileSystemRepresentation, 1)' && ! grep -q '[^a-z]link(' <<< "$B" && has '@"tmp/msb-drop/tv"]' && ok "a dragged file: a clone in a folder of its own, never the original itself" || no "a dragged file: the app gets the original, or Finder's folder is emptied"
  B=$(fn "$E" 'static void XSBTouch(UIWindow *w, CGPoint wp, UITouchPhase phase) {')
  before "$B" 'if (phase != UITouchPhaseBegan && !t) return;' '@try {' && before "$B" '@try {' '@"setTapCount:"' && ok "half: a release without a press is no touch" || no "half: a touch is made that never began"
  return $n
}
run() {   # $1 Ext15Desktop.m, $2 MSBDWindowCore.x, $3 MSBDLegacyEngines.x, $4 quiet: failures
  local d="$W/r$RANDOM" f=0 out b
  build "$1" "$d" "$4"; b=$?
  if [ $b -ne 0 ]; then f=$((f + 1)); else
    out=$("$d/t"); [ -n "$4" ] || printf '%s\n' "$out"
    f=$((f + $(grep -c '^FAIL' <<< "$out")))
  fi
  sites "$1" "$2" "$3" "$4"; f=$((f + $?))
  return $f
}
echo "== test-ext15r8: the real code"
run "$E0" "$C0" "$L0" ""; F=$?
[ "${E15R8_NO_MTF:-}" = 1 ] && { echo "RESULT: $F failed (no made-to-fail copies)"; exit $((F > 0)); }
echo "== made-to-fail copies (each must fail)"
M=0
mtf() {   # $1 name, $2 file (E, C, L), $3 perl substitution
  local e="$W/E.m" c="$W/C.x" l="$W/L.x" t o r; cp "$E0" "$e"; cp "$C0" "$c"; cp "$L0" "$l"
  case $2 in E) t=$e; o=$E0;; C) t=$c; o=$C0;; L) t=$l; o=$L0;; esac
  perl -0pi -e "$3" "$t"
  if cmp -s "$t" "$o"; then echo "FAIL  made-to-fail $1: the copy is unchanged"; M=$((M + 1)); return; fi
  run "$e" "$c" "$l" quiet; r=$?
  if [ $r -gt 0 ]; then echo "PASS  made-to-fail $1: caught ($r)"; else echo "FAIL  made-to-fail $1: not caught"; M=$((M + 1)); fi
}
mtf "1 a scene is found by a part of the name again" E 's/(static BOOL XSceneIsOf\([^\n]*\n)/$1    return [sid containsString:bundle];\n/'
mtf "26 an id that goes on after a hyphen is taken for this app's" E 's/ && !XSceneNameGoesOn\([^\n]*?\]\)\) return YES;/) return YES;/'
mtf "27 a late app builds a bare window" E 's/(static void XTVAdd\([^\n]*\n)    if \(!gTVWindow\) return;/$1    if (!gTVWindow) XWindowOn(@"r");/'
mtf "32 an app that came up full screen leaves the iPad black" E 's/is up after %\.2f s: to the TV", bundle, CACurrentMediaTime\(\) - t0\); XTVAddUp/is up after %.2f s: to the TV", bundle, CACurrentMediaTime() - t0); XTVAdd/'
mtf "28 a window opens under the Lock Screen" E 's/    if \(gTVLocked\) \{   \/\/ \(locked while/    if (NO) {   \/\/ (locked while/'
mtf "29 Control Center loses its home" E 's/if \(v\.superview != gCCHolder\) gCCHome/gCCHome/'
mtf "30 the app gets the original file" E 's/MSBDHandPut\(file, way, gFDName\.fileSystemRepresentation, 1\)/link(gFDPath.fileSystemRepresentation, dst.fileSystemRepresentation)/'
mtf "31 a release without a press" E 's/    if \(phase != UITouchPhaseBegan && !t\) return;[^\n]*\n//'
mtf "2 any app may open while the desktop is up" E 's/\(asksOpen && onTV && !minimized && !locked\)/(asksOpen && !minimized && !locked)/'
mtf "3 any entitlement is given to an app on the TV" E 's/\(asksOpen && onTV && !minimized && !locked\)/(onTV && !minimized && !locked)/'
mtf "4 links from the TV while the iPad is locked" E 's/ && !minimized && !locked\); \}/ && !minimized); }/'
mtf "5 an app on the TV is opened on the iPad again" E 's/    if \(targetOnTV\) return 1;\n//'
mtf "6 a game started on the TV opens on the iPad" E 's/return openerOwnTVScene && windowable \? 0 : 2;/return windowable ? 2 : 0;/'
mtf "7 the game that went back stays in front" E 's/!same && \(backToItsOpener \|\| /!same && (/'
mtf "12 a launcher leaves when it starts a game" E 's/\(route == 1 && openerOwnTVScene\)\);/route == 2);/'
mtf "14 unplugged, the launcher is opened over its game" E 's/fillsScreen\[i\]\.boolValue && shown\[i\]\.boolValue\) return YES;/NO) return YES;/'
mtf "13 a game that leaves is opened on the iPad" E 's/gTVBackQuiet \|\| a\.quits \? 3 : XTVBackOpens/XTVBackOpens/'
mtf "8 the hook is not installed" E 's/    if \(fp && class_getInstanceMethod\(fp, he\)\)[^\n]*\n//'
mtf "9 the open request does not ask for the TV" C 's/int route = MSBExt15OpenRoute\(bundleID, originName, hasWindow, windowable\);/int route = 0;/'
mtf "15 an app's own link goes the iPad's way (the black TV after a game)" E 's/    if \(mw && class_getInstanceMethod\(mw, ua\)\)[^\n]*\n//'
mtf "16 any app in the background may bring one forward on the TV" C 's/    if \(!MSBExt15InSightOnTV\(originName\)[^\n]*\n//'
mtf "18 an app Aerial keeps awake is sent away every second" E 's/return tries < 3 \|\| tries % 30 == 0;/return YES;/'
mtf "19 it is never looked at again" E 's/return tries < 3 \|\| tries % 30 == 0;/return tries < 3;/'
mtf "20 a window that came back does not start the count again" E 's/if \(stays \|\| want == 1\) a\.awayTries = 0;//'
mtf "17 a picture put away leaves the app's TV scene in the foreground (black iPad)" E 's/return thisIsIt \? 0 : -1;/return 1;/'
mtf "23 a minimized window's app goes on running" E 's/        if \(app && gTVApps\[bundle\] == app\) XTVSceneFollows\(app, bundle, YES\);\n//'
mtf "24 a window comes back with its app asleep" E 's/    XTVSceneFollows\(on, bundle, NO\);[^\n]*\n//'
mtf "25 to the iPad from the TV's Dock, asleep" E 's/\(opens != 0 \|\| !gTVLocked\) && /opens != 0 \&\& /'
mtf "18 Move to iPad is not remembered (back on the TV half a second later)" E 's/    XTVSentToIPad\(bundle, YES\);\n//'
mtf "19 an app moved to the iPad never comes to the TV again" E 's/    XTVSentToIPad\(bundle, NO\);\n//g'
mtf "20 the iPad stays black when its full-screen app moves to the TV" E 's/    if \(a && !a\.external\) MSBExt15IPadHome\(bundle\);[^\n]*\n//'
mtf "21 a full-screen app takes the scale it is asked for (twice too big on a 4K display)" E 's/double sc = fs \? MSBDTVFullAppScale\(XTVLong\(\)\) : MAX\(1, scale\);/double sc = MAX(1, scale);/'
mtf "22 a game that went back comes over its launcher again, black" E 's/return leftAt > 0 && now >= leftAt && now - leftAt < 3\.0;/return NO;/'
mtf "10 a left game's TV scene is put back" E 's/\n[^\n]*!XBool\(sst, @"isForeground"\)\) continue;//'
mtf "11 the iPad's icon opens the TV scene on the iPad" L 's/DM_EXT15 && !MSBDMemoryLaunchWaits\(bundleID\) && MSBExt15SurfaceOnTV\(bundleID\)/NO/'
echo "RESULT: $F failed in the real code, $M made-to-fail copies not caught"
[ $F -eq 0 ] && [ $M -eq 0 ]
