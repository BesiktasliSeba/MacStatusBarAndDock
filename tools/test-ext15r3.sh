#!/bin/bash
# test-ext15r3.sh: the iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m): nothing of it is left behind, nothing of a test in a
# release build. The rules are cut out of statusbar/Ext15Desktop.m (E15_M: another copy) and run on the Mac (test-ext15r3.m): the TV screen's
# override traits, rest (locked / screen off; locked = SpringBoard's own answer first, the lock state word only without one), the
# SDR-at-the-TV's-rate mode rule, remembered window frames, an app's own TV scene that empties, the Desktop Picture's bitmap, the Dock and
# Downloads at 1280 x 720, the switch that needs Aerial or Zetsu. Then the site checks: the rules are used where they must be, what the desktop holds goes with
# it, the test channels are in debug builds only (E15_A: another AppBridge.x, E15_X: other units, E15_D: another MSBDDisplayRegistry.m), the
# build switch (common/ext15.mk). Then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}
A0=${E15_A:-../appbridge/AppBridge.x}
. ./ext15units.sh; X0=${E15_X:-$W/units.x}; [ -n "${E15_X:-}" ] || ext15_units "$X0"
D0=${E15_D:-../statusbar/MSBDDisplayRegistry.m}
P0=${E15_P:-make-crashmap.py}
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
cfn() {   # fn, kept per file and first line
  local k; k="$W/c$(printf '%s|%s' "$1" "$2" | cksum | cut -d' ' -f1)"
  [ -f "$k" ] || fn "$1" "$2" > "$k"
  cat "$k"
}
PURE=(
  'static UITraitCollection *XTVOverrideTraits(UITraitCollection *existing, UITraitCollection *own, long style) {'
  'static BOOL XTVWatchesRun(BOOL desktopUp, BOOL locked, BOOL blanked) {'
  'static BOOL XTVLockedFrom(BOOL uiKnown, BOOL uiLocked, BOOL stateKnown, uint64_t state) {'
  'static id XCall(id o, NSString *s) {'
  'static BOOL XBool(id o, NSString *s) {'
  'static BOOL gTVLocked, gTVBlanked;'
  'static BOOL XTVUILocked(BOOL *known) {'
  'static int gLockTok;'
  'static BOOL XTVLockedNow(NSString **how) {'
  'static void XLockLook(NSString *why) {'
  'static BOOL XModeDescIsHDR(NSString *desc) {'
  'static double XModeHz(id mode) {'
  'static id XResPreferSDR(NSArray *modes, id picked, id cur, id pref, long w, long h, NSString *fmt, NSString *prefFmt) {'
  'static double XModeBits(NSString *desc) {'
  'static id XResSDRTwin(NSArray *modes, id hdr) {'
  'static id XResPick(NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString **why) {'
  'static BOOL XTVFrameFractions(CGRect frame, CGSize desktop, CGRect *out) {'
  'static long XTVBackOrientation(long oldScene, long oldIPad, long nowIPad) {'
  'static int XOwnTVSceneEmptyTicks(int ticks, BOOL shown) {'
  'static BOOL XOwnTVSceneGoes(int ticks) {'
  'static const double kXTVWallMaxPixels = 2560.0 * 1440.0;'
  'static CGSize XTVWallOutSize(CGSize shown, CGSize tv) {'
  'static CGFloat XTVDockFit(CGFloat dockWidth, CGFloat scale, CGFloat tvWidth) {'
  'static NSInteger XTVDownloadsRows(NSInteger count, CGFloat k, CGFloat room) {'
  'static BOOL XExt15Allowed(BOOL switchOn, int engineState) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r3.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r3.inc"
  done
  fn ../statusbar/MSBDDisplayRegistry.m 'static int DMDispExt15OfferState(int os, int engineState) {' > "$2/one.tmp"
  [ -s "$2/one.tmp" ] || { echo "FAIL  not found in statusbar/MSBDDisplayRegistry.m: DMDispExt15OfferState"; return 99; }
  cat "$2/one.tmp" >> "$2/one-r3.inc"
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror=implicit-function-declaration -I"$2" -I../common \
    -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15r3.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
debugonly() {   # $1 file, $2 text: is the first line holding it inside an "#if DEBUG" alone (a debug build only: not "#if DEBUG || ...", not an #else)?
  awk -v s="$2" '
    /^#if DEBUG[ \t]*($|\/\/)/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#(else|elif)/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; found = 1; exit }
    END { if (!found) print "missing" }
  ' "$1"
}
before() {   # $1 text, $2 first, $3 second: both there, the first on an earlier line
  local a b
  a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
sites() {   # $1 Ext15Desktop.m, $2 AppBridge.x, $3 the units, $4 quiet: the number of site checks that fail
  local E=$1 A=$2 X=$3 q=$4 n=0 B
  local DS=${E15_D:-../statusbar/MSBDDisplayRegistry.m} CM=${E15_P:-make-crashmap.py}
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  # -- what the desktop holds goes with it (60b B2, B3; 60c B1)
  B=$(cfn "$E" 'static void XWindowOff(void) {')
  has 'XDesktopStateOff();' && ok "XWindowOff lets go of everything the desktop holds (XDesktopStateOff)" || no "XWindowOff does not call XDesktopStateOff"
  B=$(cfn "$E" 'static void XDesktopStateOff(void) {')
  has 'XSpotEnd();' && cfn "$E" 'void XSpotEnd(void) {' | grep -qF 'gSpotFocusLock, NSSelectorFromString(@"invalidate")' \
    && ok "the TV Spotlight's keyboard focus lock ends with the desktop (unplugged with it open)" || no "the Spotlight focus lock can outlive the desktop"
  has '[gCurLink invalidate]; gCurLink = nil; gCurCount = 0;' && ok "the cursor's display link ends with the desktop (the next TV gets its own)" || no "the cursor link outlives the desktop"
  has '[gMoLink invalidate]; gMoLink = nil;' && has 'XArmCancel(nil);' && has '[gScEndTimer invalidate]; gScEndTimer = nil;' && has '[gCSLink invalidate]; gCSLink = nil;' \
    && ok "the momentum link, the edge-crossing link, the scroll-end timer and the cursor statistics link end with it" || no "a link or timer outlives the desktop"
  has 'gBannerHolder = nil; gCCHolder = nil;' && ok "the banner and Control Center holders are made again for the next desktop (its size)" || no "the holders are kept across desktops"
  has 'gDragBundle = nil; gMoveBox = nil; gResizeApp = nil; gFileDrag = NO; gSysDrag = NO; gTVActiveBundle = nil; gHoverBundle = nil;' && ok "no drag, active or hovered window is left from the old desktop" || no "drag / active state is left"
  # -- nothing throws out of the TV paths (60b B4)
  B=$(cfn "$E" 'static BOOL XUpdateScene(id scene, void (^edit)(id m)) {')
  has '@catch (NSException *e)' && has '@finally { gExt15Updating = NO; }' && has '!XBool(scene, @"isValid")' \
    && ok "a scene update is caught, and a scene that is gone is left alone" || no "XUpdateScene can throw into its caller"
  B=$(cfn "$E" 'static void XAllOff(void) {')
  has 'XWatchExternalScenes(NO);' && has '@try { XTVBack(b); } @catch (NSException *e)' && has '@try { XWindowOff(); } @catch (NSException *e)' \
    && ok "XAllOff: each app's way back on its own, and the desktop is always removed" || no "XAllOff can stop half way"
  B=$(cfn "$E" 'static void XWarpGlobal(CGPoint g) {'); has 'respondsToSelector:sel' && has '@catch' \
    && cfn "$E" 'static CGPoint XGlobalPointer(void) {' | grep -qF 'respondsToSelector:sel' && ok "the pointer service is asked before it is called, and caught" || no "the pointer service calls are unguarded"
  B=$(cfn "$E" 'static void XPublishDesktop(BOOL on) {')
  has 'XTVOverrideTraits(' && has '@catch (NSException *e)' && ! has '((void (*)(id, SEL, id))objc_msgSend)(ext, ov, o ?' \
    && ok "the TV screen's override is built by XTVOverrideTraits (never the style alone), inside a catch" || no "the TV screen can get a style-only override"
  B=$(cfn "$E" 'static void XTVAdd(NSString *bundle, double scale) {')
  has 'if (![pv isKindOfClass:[UIView class]]) {' && has 'MSBExt15StageMinimize(bundle, NO);' && has 'if (!moved) {' \
    && ok "XTVAdd: no presenter or no move = the app stays on (goes back to) the iPad" || no "XTVAdd goes on without a presenter"
  has 'if (XTVSizeStale(gTVBuiltSize, XExternalScreen().bounds.size) && !gFollowingMode) {' && ! has 'gTVRoot.frame = gTVWindow.bounds;' \
    && ok "XTVAdd rebuilds a desktop whose TV changed size, and never just stretches its root view" || no "XTVAdd refits the root view without a rebuild"
  cfn "$E" 'static void XTVAddExternal(NSString *bundle) {' | grep -qF 'if (![pv isKindOfClass:[UIView class]]) {' && ok "XTVAddExternal: no presenter, no box" || no "XTVAddExternal goes on without a presenter"
  cfn "$E" 'static BOOL XSceneHasContent(id scene, NSUInteger *count) {' | grep -qF '@catch (NSException *e) { known = NO; n = 0; }' && ok "reading a scene's layers is caught (not known = shown, as before)" || no "XSceneHasContent can throw"
  # -- remembered frames
  cfn "$E" 'static void XTVRememberFrame(NSString *bundle) {' | grep -qF 'XTVFrameFractions(keep, gTVBuiltSize.width >= 1 ? XTVDesk() : gTVRoot.bounds.size, &frac)' \
    && ok "a window's frame is remembered as fractions of the size the desktop was built for" || no "frames are remembered against the root view's size"
  B=$(cfn "$E" 'static void XTVBack(NSString *bundle) {')
  has 'long orient = XTVBackOrientation(a.oldOrientation, a.oldIPadOrientation, XIPadOrientation());' && has 'NSSelectorFromString(@"setInterfaceOrientation:"), orient);' \
    && cfn "$E" 'static void XTVAdd(NSString *bundle, double scale) {' | grep -qF 'a.oldIPadOrientation = XIPadOrientation();' \
    && ok "a window that goes back to the iPad gets the orientation by XTVBackOrientation (the iPad's own is noted when it leaves)" || no "XTVBack restores the orientation the window left with, whatever the iPad did"
  # -- locked / rest
  cfn "$E" 'static void XWindowOn(NSString *variant) {' | grep -qF 'w.hidden = gTVLocked;' && ok "a desktop built while the iPad is locked starts hidden" || no "a desktop built while locked is shown over the Lock Screen"
  B=$(cfn "$E" 'static void XAutoDesktop(NSString *why) {')
  before "$B" 'XWatchLock();' 'XWindowOn(@"r");' && ok "the lock state is read before the desktop's window is made" || no "the lock state is read after the window is shown"
  has 'BOOL pref = XExt15Allowed(switchOn, engine);' && has 'XExt15Arm(pref);' && has '} else if (!want && gTVWindow && !pref) {' \
    && ok "the switch counts only with the Aerial engine: armed, built and taken down by that" || no "the desktop runs without the Aerial engine"
  has 'if (engine == 2) {' && ! has 'if (switchOn && engine == 2)' \
    && ok "while the engine is undecided (2), SpringBoard checks again after 2 s even with the switch off (Settings gets the decided word)" || no "the 2 s engine re-check is skipped when the switch is off"
  has 'if (!XExternalScreen()) { gTVOrigDesc = nil; gTVLastModeAsk = 0; }' && cfn "$E" 'void MSBExt15Init(void (^log)(NSString *)) {' | grep -A3 -F 'UIScreenDidDisconnectNotification' | grep -qF 'gTVOrigDesc = nil; gTVLastModeAsk = 0;' \
    && ok "any disconnect clears gTVOrigDesc and gTVLastModeAsk, also while switched off" || no "unplugging while switched off keeps the old TV's mode memory"
  B=$(cfn "$E" 'static void XWatchLock(void) {')
  has '"com.apple.springboard.lockstate"' && has '"com.apple.springboard.hasBlankedScreen"' && has 'gTVLocked = XTVLockedNow(&how);' \
    && [ "$(printf '%s\n' "$B" | grep -A1 -F 'gTVLocked = XTVLockedNow(&how);' | grep -cF 'XLockRelook();')" = 1 ] && ok "XWatchLock reads the state as it is now (locked: SpringBoard's own answer first; screen off), not only its changes" || no "XWatchLock only hears changes, or takes the lock state word at the start"
  has 'notify_register_dispatch("com.apple.springboard.lockstate", &gLockTok, dispatch_get_main_queue(), ^(int t) { XLockLook(@"lockstate"); });' && ! has 'XLockChanged(st != 0' \
    && ok "a lockstate notice is a moment to look (XLockLook): the word it carries is not taken as the state" || no "the lockstate notice's word is taken as the state"
  [ "$(grep -c 'XTVLockedFrom(' "$E")" = 2 ] && [ "$(grep -c 'notify_get_state(gLockTok' "$E")" = 1 ] \
    && cfn "$E" 'static BOOL XTVLockedNow(NSString **how) {' | grep -qF 'return XTVLockedFrom(uiKnown, ui, known, st);' \
    && ok "one reader of the lock state (XTVLockedNow): the word is read nowhere else, the rule is asked nowhere else" || no "the lock state word is read, or the rule asked, in a second place"
  B=$(cfn "$E" 'static void XLockChanged(BOOL locked, NSString *why) {')
  has 'gTVLocked = locked;' && has 'XClosePanel(@"the iPad locked");' && has 'XTVRestApply(' && has 'XTVPutBack(@"the unlock");' \
    && ok "locking closes the TV's panels and stops the watches; unlocking brings the waiting windows back" || no "XLockChanged leaves a panel, a watch or a window"
  cfn "$E" 'static void XEdgeSensor(BOOL on) {' | grep -qF '!XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked)' \
    && cfn "$E" 'static void XWatchExternalScenes(BOOL on) {' | grep -qF '!XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked)' \
    && ok "neither watch starts at rest" || no "a watch can start while locked or with the screen off"
  cfn "$E" 'static void XTVPutBack(NSString *why) {' | grep -qF 'if (gTVLocked) {' && ok "windows a rebuild took down wait for the unlock" || no "windows go back on the TV while locked"
  # -- per TV
  B=$(cfn "$E" 'static BOOL XApplyResolution(void) {')
  has 'if (!gTVOrigDesc && atPref) gTVOrigDesc = [cur description];' && ! has 'static NSString *origDesc' && grep -qF 'gTVOrigDesc = nil; gTVLastModeAsk = 0;' "$E" \
    && ok "the first-seen mode and the last ask belong to one TV (forgotten at the unplug)" || no "the first TV's mode is kept for the next TV"
  # -- small TVs, memory
  cfn "$E" 'static void XTVDock(void) {' | grep -qF 'CGFloat fit = XTVDockFit(w, sc, gTVRoot.bounds.size.width);' && cfn "$E" 'static void XToggleDownloads(void) {' | grep -qF 'NSInteger rows = XTVDownloadsRows(' \
    && ok "the TV Dock and the Downloads panel are fitted to the TV" || no "the Dock or Downloads is not fitted"
  B=$(cfn "$E" 'static UIImage *XTVDecodePicture(NSString *path, CGSize tvPixels, CGRect *part) {')
  has 'CGSize keep = XTVWallOutSize(shown.size, tvPixels);' && has 'CGImageCreateWithImageInRect(img, crop)' && has 'CGImageRelease(img);' \
    && ok "the Desktop Picture keeps only the shown part, in a capped bitmap of its own" || no "the whole decoded picture is kept"
  grep -qF 'gTVWallKey = nil; XTVWallpaperApply(@"Desktop Picture changed");' "$E" && ok "a new picture under the same file name is read again" || no "a changed picture under the same name is not reloaded"
  ! grep -qE '> 2000( \?|\) \?)' "$E" && [ "$(grep -c 'MSBDTVScale(tvWidth' "$E")" = 1 ] && ok "one scale rule (MSBExt15ScaleForWidth), no copies of it" || no "inline copies of the scale rule are left"
  # -- a release build: no log, no test channel
  B=$(cfn "$E" 'void MSBExt15Init(void (^log)(NSString *)) {')
  before "$B" 'if (!gLog) gLog = log ?: ^(NSString *line) {};' 'if (@available(iOS 16.0, *)) return;' && ok "a debug build's log is set before anything of the file can run" || no "the file can run without a log"
  [ "$(debugonly "$E" 'static MSBExtLog gLog;')" = yes ] && grep -qxF '#define XLINE(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)' "$E" && ! grep -q 'gLog(' <<< "$(grep -v '^#define XLINE' "$E")" \
    && ok "a release build has no log at all: its lines are type-checked and left out" || no "a release build can log"
  ! grep -rqi -e 'macdesktop-beta' -e 'MSBD_EXT15_BETA' -e 'BetaReport' -e 'MSBDBetaInstalled' ../statusbar ../common ../appbridge ../dock ../loader ../macsettings ../layout ../Makefile --include='*.x' --include='*.m' --include='*.h' --include='Makefile' --include='*.mk' --include='p*' \
    && ok "nothing of the beta package's own is left (its log, its report, its build switch)" || no "code of the beta package is left"
  [ "$(debugonly "$E" 'void MSBExt15Command(NSString *cmd, void (^log)(NSString *)) {')" = yes ] && ok "the ext15_ test triggers are debug builds only" || no "the test triggers are in a release build"
  [ "$(debugonly "$E" '/tmp/msb-dl-test')" = yes ] && [ "$(debugonly "$E" 'access("/tmp/msb-ext15-flashprobes"')" = yes ] && [ "$(debugonly "$E" 'gTVTimer = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES')" = yes ] \
    && ok "the test files in /tmp, the probes and the test clock are debug builds only" || no "a test switch or the test clock is in a release build"
  [ "$(grep -E 'XL\(|XLINE\(' "$E" | grep -E '[^(]gFDName|[^(]zipName\)|[^(]want\.lastPathComponent|opens on the TV", item\)|\(%@\)", path|dropped on %@ at scene point %@", path' | grep -vc 'XP(')" = 0 ] \
    && ok "no file name or search word goes into the log (XP: debug builds only)" || no "a file name or search word is logged"
  [ "$(debugonly "$A" '        MABRegisterFocus();')" = yes ] && [ "$(debugonly "$A" '    MABInstallDebugHooks();')" = yes ] && [ "$(debugonly "$A" 'static void MABLog(NSString *line) {')" = yes ] \
    && ok "the in-app test channels (focus / tap / typetest / viewtree) and the per-app log are debug builds only" || no "an in-app test channel or mab.log is in a release build"
  [ "$(debugonly "$A" '        MABExt15Start();')" = no ] && grep -qF '#define MABLog(...) ((void)sizeof((__VA_ARGS__)))' "$A" && ok "the in-app TV part itself is in a release build, logging nothing" || no "the in-app TV part is missing from a release build, or logs"
  [ "$(debugonly "$X" 'MSBExt15Command([cmd substringFromIndex:6]')" = yes ] && [ "$(debugonly "$X" 'MSBExt15Init(^(NSString *line) { DMLog(line); });')" = no ] && [ "$(grep -c 'MSBExt15Init(' "$X")" = 1 ] && ok "SpringBoard: the trigger is debug only; the start is in every build, in one place" || no "SpringBoard's trigger or start is wrong"
  [ "$(debugonly ../statusbar/macpointer/MacPointer.x 'com.besiktasliseba.macpointer.cmd')" = yes ] && ok "the pointer's test channel (macpointer.cmd / .page) is debug builds only" || no "the pointer's test channel is in a release build"
  # -- in the app: a click whose window is gone (60b B5)
  B=$(cfn "$A" 'static void MABTVScreensFollowStyle(void) {')
  cfn "$A" 'static BOOL MABTVTraitsFit(long style, long wantStyle, long idiom, long wantIdiom, BOOL stale) {' | grep -qF 'return !stale && style == wantStyle && (idiom == wantIdiom || wantIdiom == UIUserInterfaceIdiomUnspecified);' \
    && has 'if (MABTVTraitsFit(cur, want, s.traitCollection.userInterfaceIdiom, idiom, stale)) continue;' && has '[UITraitCollection traitCollectionWithUserInterfaceIdiom:idiom]' \
    && ok "an app's window on the TV keeps the iPad's interface idiom (an alert there finds its look)" || no "an app's window on the TV loses the interface idiom: an alert ends the app"
  # -- in the app: the idiom a screen stores, from the moment it is made (22 Dec: Clock's empty title bar), and the iPad's Light / Dark
  before "$B" 'if (own != has) oMABScreenSetIdiom(s, NSSelectorFromString(@"_setUserInterfaceIdiom:"), own);' 'long cur = s.traitCollection.userInterfaceStyle;' && has 'long want = MABTVStyle(),' \
    && ok "a screen made before the desktop gets its stored idiom before its traits are looked at" || no "a screen made before the desktop keeps the idiom -1: bars come up empty"
  B=$(cfn "$A" 'static void hMABScreenSetIdiom(UIScreen *self, SEL _cmd, long idiom) {')
  cfn "$A" 'static long MABTVStoredIdiom(long idiom, BOOL desktop, long own) {' | grep -qF 'return desktop && idiom == UIUserInterfaceIdiomUnspecified ? own : idiom;' \
    && has 'MABTVStoredIdiom(idiom, gMABTVDesktop, [UIDevice currentDevice].userInterfaceIdiom)' && ok "a screen without an idiom is made with the app's own, only while the desktop is up" || no "a screen of the display is made without an idiom, or without the desktop too"
  B=$(cfn "$A" 'static void MABExt15Early(void) {')
  before "$B" 'operatingSystemVersion.majorVersion != 15' 'notify_register_check(' && before "$B" 'if (MABInSpringBoard()' 'notify_register_check(' && before "$B" 'gMABTVDesktop = notify_get_state' 'if (gMABTVDesktop) MABHookScreenIdiom();' && ! has '[UIScreen mainScreen]' \
    && before "$(sed -n '/^%ctor {/,/^}/p' "$A")" '    MABExt15Early();' 'dispatch_async(dispatch_get_main_queue(), ^{' && ok "the hook is in before an app's first screen; on iPadOS 15 with the desktop up only" || no "the hook comes after the app's first screen, or on other systems too"
  [ "$(cfn "$A" 'static void hMABScreenSetStyle(UIScreen *self, SEL _cmd, long style, BOOL firstOnly) {' | grep -c 'long want = MABTVStyle();')" = 1 ] && cfn "$A" 'static long MABTVStyle(void) {' | grep -qF 'com.besiktasliseba.ext15.style' \
    && before "$(cfn "$E" 'static void XPublishDesktop(BOOL on) {')" 'notify_set_state(look,' 'notify_post("com.besiktasliseba.ext15.desktop");' && cfn "$E" 'static void XTVStyleFollow(void) {' | grep -qF 'XUpdateScene(a.scene, ^(id m) { if ([m respondsToSelector:set])' \
    && ok "Light / Dark reaches an app that is only on the display: SpringBoard's word, before the note, and its scene" || no "an app that is only on the display keeps the old Light / Dark"
  B=$(cfn "$A" 'static void MABSendTVTouchRaw(CGPoint p, UITouchPhase phase) {')
  before "$B" 'if (!w || !w.windowScene) {' 'CGPoint wp = [w convertPoint:p fromCoordinateSpace:w.windowScene.coordinateSpace];' \
    && cfn "$A" 'static void MABSendTVTouch(CGPoint p, UITouchPhase phase) {' | grep -qF '@try { MABSendTVTouchRaw(p, phase); }' \
    && ok "a TV click without a window in a scene ends cleanly, and nothing is thrown out of a click" || no "a TV click can meet a nil window scene"
  # -- N-B1 (TV trackpad/mouse scrolling in a release build) & N-B2 (workspace-open TV routing) & log hygiene
  B=$(cfn "$E" 'static void XInstallHooks(void) {')
  has 'hook(sb, @selector(sendEvent:), (IMP)hSendEvent, (IMP *)&oSendEvent);' && [ "$(debugonly "$E" 'hook(sb, @selector(sendEvent:), (IMP)hSendEvent')" = no ] \
    && cfn "$E" 'static void hSendEvent(id self, SEL _cmd, UIEvent *event) {' | grep -qF 'if (gMSBExt15Armed && event && (long)event.type == 10 && MSBExt15ScrollEvent(event)) return;' \
    && grep -qF '__attribute__((noinline)) BOOL MSBExt15ScrollEvent(UIEvent *event) {' "$E" \
    && ! grep -qF 'MSBExt15ScrollEvent(event)' "$X" \
    && ok "N-B1: SpringBoard -sendEvent: is hooked in Ext15Desktop.m XInstallHooks (armed only with the TV desktop, mapped to extendDisplay15), not trapped in a debug build" \
    || no "N-B1: TV scroll hook missing from XInstallHooks or still trapped in a debug build"
  [ "$(grep -cF 'MSBExt15AfterTVMenuOpen(' "$X")" = 3 ] \
    && [ "$(debugonly "$X" 'if (DM_EXT15 && !background && bundleID.length && [NSThread isMainThread]) MSBExt15AfterTVMenuOpen(bundleID);')" = no ] \
    && [ "$(debugonly "$X" 'MSBExt15AfterTVMenuOpen(@"com.apple.Preferences");')" = no ] \
    && [ "$(debugonly "$X" 'if (DM_EXT15 && [NSThread isMainThread]) MSBExt15AfterTVMenuOpen(bundleID);')" = no ] \
    && ok "N-B2: all 3 call sites of MSBExt15AfterTVMenuOpen (DMOpenURL, workspace open, DMOpenApp) are inside the build switch, not a debug build only" \
    || no "N-B2: a call site of MSBExt15AfterTVMenuOpen is missing or trapped in #if DEBUG"
  # -- the TV bar's App menu, Edit, Finder, Go, bar layout & Display menu (N-B3, 60c S1), the menus' window (60c S5), the engine
  B=$(cfn "$X" 'MSBD_MENU_BAR_SHARED void DMOpenAppMenu(UIButton *btn) {')
  has 'if (DM_EXT15 && MSBExt15IsTVView(btn)) [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:(!otherBar || own.length) handler:DMCloseThen(^{ MSBExt15TVWindowAction(@"min"); })]];' \
    && before "$B" 'if (DM_EXT15 && MSBExt15IsTVView(btn)) [items addObject:[[DMRow alloc] initWithTitle:@"Minimize"' 'handler:DMCloseThen(^{ if (own.length) DMBarFrontMinimize(own); else DMMinimizeActiveApp(); })]];' \
    && ok "the TV bar's App menu > Minimize minimizes the TV's window, not the iPad's app" || no "the TV bar's Minimize acts on the iPad's app"
  has 'DMRow *pinRow = (DM_EXT15 && MSBExt15IsTVView(btn)) ? nil : DMWindowPinMenuRow(barKey, otherBar);' \
    && cfn "$X" 'static void DMOpenFinderMenu(UIButton *btn) {' | grep -qF 'DMRow *pinRow = (DM_EXT15 && MSBExt15IsTVView(btn)) ? nil : DMWindowPinMenuRow(nil, NO);' \
    && ok "N-B3: neither the TV's App menu nor its Finder menu offers Pin Window for the iPad's window" || no "N-B3: TV App or Finder menu offers Pin Window for the iPad's window"
  B=$(cfn "$X" 'MSBD_MENU_BAR_SHARED void DMOpenEditMenu(UIButton *btn) {')
  before "$B" 'BOOL tv15 = DM_EXT15 && MSBExt15IsTVView(btn);' 'DMNativeWindow *nw = onTV ? nil : DMNativeActiveApp();' \
    && has 'if (tv15) onTV = YES;' && before "$B" 'NSString *activeBundle = otherBar ? [barApp bundleIdentifier] : [DMActiveApp() bundleIdentifier];' 'if (tv15) { targetApp = barApp; activeBundle = [barApp bundleIdentifier]; }' \
    && ok "N-B3: TV Edit targets the TV's app on both menu-switch and native-iPad-window paths" || no "N-B3: TV Edit can still target the iPad's app or native window"
  cfn "$X" '- (void)dm_layoutLogoBody {' | grep -A3 -F 'if (DM_EXT15 && MSBExt15IsTVView(fg)) {' | grep -qF 'barTV = fg.window.screen;' \
    && cfn "$X" 'MSBD_MENU_BAR_SHARED void DMOpenGoMenu(UIButton *btn) {' | grep -B2 -F 'if (DMFinderNamedInBar() && !DMExternalScreenOf(btn)) {' | grep -qF 'if (DM_EXT15 && MSBExt15IsTVView(btn)) {} else' \
    && cfn ../statusbar/MSBDAppMenusHost.x 'MSBD_MENU_BAR_SHARED void DMOpenAppOwnMenu(UIButton *btn) {' | grep -qF 'if (DM_EXT15 && MSBExt15IsTVView(btn)) { barApp = DMBarFrontOfTitle(btn, &barKey, &otherBar); bundle = [barApp bundleIdentifier]; }' \
    && ok "N-B3: TV bar sets barTV (app name, no iPad Finder File/View or Desktop View, own AppMenus slot) and skips iPad Finder Go rows" \
    || no "N-B3: TV bar layout or Go menu still leaks iPad Finder/TextEdit state"
  cfn "$DS" 'static void DMDispMenuOpenExt15(UIButton *btn) {' | grep -qF 'NSString *active = DMNativeActiveApp() ? nil : [DMActiveApp() bundleIdentifier];' \
    && ok "N-B3: iPad Display > Move Window to Display does not move the app behind a native iPad window" \
    || no "N-B3: Display > Move Window to Display ignores DMNativeActiveApp()"
  cfn "$X" 'static void DMExt15FitMenuWindow(UIWindow *w, UIScreen *tv) {' | grep -qF 'fabs(w.center.x - sz.width / 2) < 0.5' && ok "the menus' window counts as fitted only when it is also in place" || no "the menus' window's place is not checked"
  B=$(cfn "$X" 'int MSBExt15EngineState(void) {'); has 'if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) return 1;' && has 'return gAerialGuardWaiting ? 2 : 0;' && ok "the engine's state is the active engine's (Aerial or Zetsu, another, undecided)" || no "the engine state is not the active engine's"
  # -- Zetsu's windows and an app on the TV (1.9.5.2): the size is that display's, a new window of an app that lives there stays hidden
  B=$(cfn "$X" 'id DMZetsuFlexSettings(id scene, id settings) {'); [ -n "$B" ] || B=$(cfn "$X" 'MSBD_WINDOW_CORE_SHARED id DMZetsuFlexSettings(id scene, id settings) {'); [ -n "$B" ] || B=$(cfn "$X" 'static id DMZetsuFlexSettings(id scene, id settings) {')
  has 'if ([UIScreen screens].count > 1 && MSBExt15SettingsOnOtherDisplay(settings)) return settings;' && before "$B" 'if (!want) return settings;' 'MSBExt15SettingsOnOtherDisplay(settings)' && before "$B" 'MSBExt15SettingsOnOtherDisplay(settings)' 'NSSelectorFromString(@"setFrame:"), w);' \
    && ok "Zetsu: an app on its way to the TV gets the TV window's size, not its iPad window's" || no "Zetsu: the iPad window's size is written into the scene that goes to the TV"
  B=$(cfn "$X" 'static void DMZetsuAdopt(UIWindow *w) {')
  has 'if (DM_EXT15 && MSBExt15BundleOnTV(bundleID)) {' && has 'onTV = YES; w.hidden = YES;' && before "$B" 'objc_setAssociatedObject(w, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' 'DMZetsuMove(w, target, NO, nil);' && has 'if (DMFrontApp() && !onTV) {' \
    && ok "Zetsu: a new iPad window of an app that lives on the TV is hidden at once and brings no window forward (as Aerial's)" || no "Zetsu: an app on the TV is shown on both displays"
  # -- the crash guard, Settings, Report a Problem
  grep -qxF 'target extendDisplay15 pref com.besiktasliseba.macstatusbar extendDisplay15 0 0 Extended Display|the external display desktop' crashmap-rules.txt \
    && grep -qxF 'file MacStatusBarCore ^Ext15(Desktop\.m|Overview\.h|OwnWindows\.h|Motion\.h|Records\.h|Desks\.h|Carry\.h)$ extendDisplay15' crashmap-rules.txt && ok "the crash guard: a crash in the TV desktop turns its own switch off" || no "the crash guard has no rule for Ext15Desktop.m"
  B=$(cat ../statusbar/macstatusbarprefs/MSBDisplaysController.m)
  has 'needs = MSBDExt15SwitchDisabled(st);' && has 'if (MSBDispNeedsEngine()) [s setProperty:@NO forKey:@"enabled"];' && has 'engine ? TX(@MSBD_PAGE_TEXT_ENGINE)' && grep -qF 'Extended Display needs the Aerial or Zetsu window engine.' ../common/DisplaysPage.h \
    && ok "Settings: without Aerial or Zetsu the switches are disabled and one footer line says why" || no "Settings does not say which engines the switch needs"
  has 'MSBDispSetValue(@MSBD_TV_SIDE_KEY, @(side));' && has 'BOOL extended15 = os15 && MSBDispExtendOn() && !MSBDispNeedsEngine();' && has 'BOOL drag = extended15 && connected.count == 1;' \
    && grep -qF 'CFPreferencesCopyValue(CFSTR(MSBD_TV_SIDE_KEY), CFSTR("com.besiktasliseba.macstatusbar")' ../statusbar/Ext15Carry.h && grep -qF 'tv.height / k, gCarrySide, 0.5, corner' ../statusbar/Ext15Carry.h \
    && ok "Settings: Arrangement (Above, Below, Left, Right) is what the pointer's way over goes by" || no "the Arrangement setting does not reach the pointer"
  B=$(cat "$DS")
  [ "$(grep -c '    DMDispExt15Offer(items, os);' "$DS")" = 1 ] && has '{ NSMutableArray *more = [items mutableCopy]; DMDispExt15Offer(more, os); items = more; }' && has 'initWithTitle:@"Extend to External Display" enabled:(st == 1)' && has 'if (st == 2) [items addObject:[[DMRow alloc] initWithTitle:@"Needs the Aerial or Zetsu Window Engine" enabled:NO handler:nil]];' \
    && ok "the Display menu (the switch off or not counting): Extend to External Display, greyed with its reason without Aerial or Zetsu, in both forms of the menu" || no "the Display menu does not offer the switch or its reason"
  has 'initWithTitle:@"Full-Screen Apps Fill the Display" enabled:YES' && grep -qF 'title:TX(@"Full-Screen Apps Fill the Display") key:@"extendFullScreen15" on:YES' ../statusbar/macstatusbarprefs/MSBDisplaysController.m \
    && grep -qF 'initWithTitle:@"Move to Display" enabled:activeBundle.length > 0' "$X" && ! grep -qF '"Move to TV"' "$X" && ok "the menus' labels are Settings' words (Fill the Display; Move to Display / Move to iPad)" || no "a menu label differs from Settings' words"
  # -- the build switch: on unless a build turns it off, in every Makefile with code of the desktop
  local T="$W/sw$RANDOM"; mkdir -p "$T/common" "$T/sub"; cp ../common/ext15.mk "$T/common/"
  printf 'MSBD_EXT15_ROOT = ..\ninclude $(MSBD_EXT15_ROOT)/common/ext15.mk\nall:\n\t@echo $(MSBD_EXT15_CFLAGS)\n' > "$T/sub/Makefile"
  local on off; on=$(env -u MSBD_EXT15 make -s -C "$T/sub" 2>/dev/null); off=$(make -s -C "$T/sub" MSBD_EXT15=0 2>/dev/null)
  [ "$on" = "-DMSBD_EXT15=1" ] && [ "$off" = "-DMSBD_EXT15=0" ] && ok "the build switch is on by itself and off with MSBD_EXT15=0" || no "the build switch (by itself: '$on', off: '$off')"
  local m c=0; for m in statusbar statusbar/macstatusbarprefs statusbar/macpointer appbridge dock; do
    grep -qF 'include $(MSBD_EXT15_ROOT)/common/ext15.mk' "../$m/Makefile" && grep -qE '_CFLAGS = .*\$\(MSBD_EXT15_CFLAGS\)' "../$m/Makefile" || c=$((c + 1)); done
  [ "$c" = 0 ] && grep -qxF 'include common/ext15.mk' ../Makefile && ok "every Makefile with code of the desktop takes the switch from common/ext15.mk" || no "$c Makefile(s) do not take the build switch"
  # -- N-B4: the crash map rule follows the build switch
  grep -qF 'MSBD_CRASHMAP_EXT15=$(MSBD_EXT15) python3 tools/make-crashmap.py' ../Makefile \
    && python3 -I - "$CM" <<'PY' \
    && ok "N-B4b: make-crashmap.py includes extendDisplay15 by default and omits it when MSBD_CRASHMAP_EXT15=0" || no "N-B4b: CrashMap extendDisplay15 rule is not conditional on MSBD_CRASHMAP_EXT15"
import os, runpy, sys
p = sys.argv[1]
src = open(p).read()
ns = {"os": os, "re": __import__("re"), "sys": sys}
exec(compile(src[:src.index("\ndef uuids(")], p, "exec"), ns)
os.environ.pop("MSBD_CRASHMAP_EXT15", None)
t1, _, r1, _ = ns["load_rules"]("crashmap-rules.txt")
os.environ["MSBD_CRASHMAP_EXT15"] = "0"
t0, _, r0, _ = ns["load_rules"]("crashmap-rules.txt")
sys.exit(0 if ("extendDisplay15" in t1 and any(x[3] == "extendDisplay15" for x in r1) and "extendDisplay15" not in t0 and not any(x[3] == "extendDisplay15" for x in r0)) else 1)
PY
  return $n
}
rc=0
build "$S0" "$W/real" || rc=1
if [ $rc = 0 ]; then mkdir -p "$W/run"; "$W/real/t" "$W/run" || rc=1; fi
echo "-- site checks"
sites "$S0" "$A0" "$X0"; s=$?
[ $s = 0 ] && [ $rc = 0 ] && echo "test-ext15r3: all pass" || { echo "test-ext15r3: FAILED ($s site check(s))"; rc=1; }
if [ -z "$E15_M$E15_A$E15_X$E15_D$E15_P" ] && [ -z "$E15_NO_MTF" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 E|A|X|D|P, $3 perl substitution: the changed copy must fail a pure check or a site check
    k=$((k + 1)); local d="$W/m$k" b=0 E="$S0" A="$A0" X="$X0" src D="$D0" P="$P0"
    mkdir -p "$d"
    case "$2" in E) src="$S0"; E="$d/f";; A) src="$A0"; A="$d/f";; X) src="$X0"; X="$d/f";; D) src="$D0"; D="$d/f";; P) src="$P0"; P="$d/f";; esac
    perl -0pe "$3" "$src" > "$d/f"
    cmp -s "$src" "$d/f" && { echo "FAIL  made-to-fail copy \"$1\": the change did not apply"; rc=1; return; }
    if [ "$2" = E ]; then build "$d/f" "$d" q > /dev/null 2>&1; br=$?; if [ $br = 99 ]; then b=1; else mkdir -p "$d/run"; "$d/t" "$d/run" > /dev/null 2>&1 || b=1; fi; fi
    W0=$W; W="$d"; E15_D="$D" E15_P="$P" sites "$E" "$A" "$X" q; b=$((b + $?)); W=$W0
    if [ $b -gt 0 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "the desktop's state is not let go with it" E 's/    XDesktopStateOff\(\);[^\n]*\n//'
  mtf "the Spotlight focus lock is not ended" E 's/    \@try \{ XSpotEnd\(\); \} \@catch[^\n]*\n//'
  mtf "the cursor link is kept for the next TV" E 's/    \[gCurLink invalidate\]; gCurLink = nil; gCurCount = 0;\n(    XDockLinkStop)/$1/'
  mtf "the watches run while locked" E 's/\{ return desktopUp && !locked && !blanked; \}/{ return desktopUp; }/'
  mtf "locked by the state word OR SpringBoard, either one (the rule until beta1-4: black after a respring that skipped the Lock Screen)" E 's/\{ return uiKnown \? uiLocked : \(stateKnown && state != 0\); \}/{ return (stateKnown \&\& state != 0) || uiLocked; }/'
  mtf "locked only by the state word (not at a start at the Lock Screen)" E 's/\{ return uiKnown \? uiLocked : \(stateKnown && state != 0\); \}/{ return stateKnown \&\& state != 0; }/'
  mtf "the state word never counts (no answer from SpringBoard = unlocked)" E 's/\{ return uiKnown \? uiLocked : \(stateKnown && state != 0\); \}/{ return uiKnown \&\& uiLocked; }/'
  mtf "behind the Lock Screen of an iPad without a passcode the TV shows its windows, as up to 1.9.5.2" E 's/    if \(gLockByCover\) ui = YES;\n//'
  mtf "started over a Lock Screen without a passcode: nobody looks for its end (681)" E 's/(    gTVLocked = XTVLockedNow\(&how\);\n)    XLockRelook\(\);[^\n]*\n/$1/'
  mtf "a lockstate notice's word is taken as the state again" E 's/\^\(int t\) \{ XLockLook\(\@"lockstate"\); \}/^(int t) { uint64_t st = 0; notify_get_state(t, \&st); XLockChanged(st != 0, \@"lockstate"); }/'
  mtf "the look at a notice reads the word, not SpringBoard" E 's/\{ BOOL locked = XTVLockedNow\(NULL\); if/{ uint64_t w = 0; BOOL locked = gLockTok \&\& notify_get_state(gLockTok, \&w) == NOTIFY_STATUS_OK \&\& w != 0; if/'
  mtf "SpringBoard is asked once and its answer kept" E 's/    BOOL uiKnown = NO, ui = XTVUILocked\(&uiKnown\);/    static BOOL uiKnown, ui, asked; if (!asked) { asked = YES; ui = XTVUILocked(\&uiKnown); }/'
  mtf "the start takes the word or SpringBoard, either one" E 's/    gTVLocked = XTVLockedNow\(&how\);/    { uint64_t w = 0; BOOL k = gLockTok \&\& notify_get_state(gLockTok, \&w) == NOTIFY_STATUS_OK, uk = NO; gTVLocked = (k \&\& w != 0) || XTVUILocked(\&uk); }/'
  mtf "a lock screen manager that cannot be asked counts as an answer" E 's/\{ ui = XBool\(m, \@"isUILocked"\); \*known = YES; \}/{ ui = XBool(m, \@"isUILocked"); } *known = YES;/'
  mtf "a notice acts again when nothing changed" E 's/if \(locked != gTVLocked\) XLockChanged\(locked, why\); \}/XLockChanged(locked, why); }/'
  mtf "a desktop built while locked is shown" E 's/w\.hidden = gTVLocked;/w.hidden = NO;/'
  mtf "an HDR mode counts as good" E 's/return !XModeDescIsHDR\(\[m description\]\) && \(hz <= 0/return (hz <= 0/'
  mtf "any refresh rate counts as good" E 's/\(hz <= 0 \|\| fabs\(hz - own\) < 0\.6\)/YES/'
  mtf "the SDR rule is not asked" E 's/        id sdr = XResPreferSDR\(modes, want, cur, pref, w, h, fmt, prefFmt\);/        id sdr = want;/'
  mtf "a frame of a larger desktop is remembered" E 's/ \|\| v\[2\] > 1\.0 \|\| v\[3\] > 1\.0\) return NO;/) return NO;/'
  mtf "a window comes back with the orientation it left with (the iPad turned meanwhile)" E 's/return \(known && nowIPad != oldIPad && oldScene == oldIPad\) \? nowIPad : oldScene;/return oldScene;/'
  mtf "the style alone as the TV screen's override" E 's/    UITraitCollection \*out = \[UITraitCollection traitCollectionWithTraitsFromCollections:\@\[base, /    UITraitCollection *out = [UITraitCollection traitCollectionWithTraitsFromCollections:\@[/'
  mtf "the Dock is never fitted" E 's/    return MAX\(0\.4, room \/ need\);/    return 1;/'
  mtf "Downloads always 12 rows" E 's/    while \(rows > 1 && rows \* 44 \* k \+ 96 \* k > room\) rows--;\n//'
  mtf "the switch alone runs the desktop (any engine)" E 's/\{ return switchOn && engineState == 1; \}/{ return switchOn; }/'
  mtf "the picture's bitmap is not capped" E 's/    if \(w \* h > kXTVWallMaxPixels\)[^\n]*\n//'
  mtf "a release build logs" E 's/#define XLINE\(\.\.\.\) do \{ if \(0\) \{ \(void\)\(__VA_ARGS__\); \} \} while \(0\)/#define XLINE(...) NSLog(__VA_ARGS__)/'
  mtf "an emptied own TV scene keeps its box" E 's/\{ return ticks >= 2; \}/{ return NO; }/'
  mtf "the test triggers in a release build" E 's/#if DEBUG   \/\/ \(the test triggers, ext15_<cmd>/#if MSBD_EXT15   \/\/ (the test triggers, ext15_<cmd>/'
  mtf "a scene update is not caught" E 's/    \} \@catch \(NSException \*e\) \{ XL\(\@"\[ext15\] scene %\@ update threw %\@"[^\n]*\n/    } \@catch (id e2) { \@throw; }\n/'
  mtf "XTVAdd stretches the root view again" E 's/    if \(XTVSizeStale\(gTVBuiltSize, XExternalScreen\(\)\.bounds\.size\) && !gFollowingMode\) \{/    gTVWindow.frame = XExternalScreen().bounds; gTVRoot.frame = gTVWindow.bounds;\n    if (0) {/'
  mtf "a TV click goes on without a window scene" A 's/    if \(!w \|\| !w\.windowScene\) \{\n[^\n]*\n[^\n]*\n    \}\n//'
  mtf "the TV screen's idiom is not looked at (the style fits, so nothing is set)" A 's/if \(MABTVTraitsFit\(cur, want, s\.traitCollection\.userInterfaceIdiom, idiom, stale\)\) continue;/if (cur == want \&\& !stale) continue;/'
  mtf "a screen's stored idiom is left at -1 (an empty title bar)" A 's/return desktop && idiom == UIUserInterfaceIdiomUnspecified \? own : idiom;/return idiom;/'
  mtf "the stored idiom without the desktop too" A 's/return desktop && idiom ==/return idiom ==/'
  mtf "the idiom hook comes with the desktop's note only" A 's/    MABExt15Early\(\);[^\n]*\n//'
  mtf "the display follows the app's own main screen" A 's/long want = MABTVStyle\(\), idiom/long want = main.traitCollection.userInterfaceStyle, idiom/'
  mtf "the scenes on the TV are not told of Light / Dark" E 's/    for \(MSBExt15TVApp \*a in \[gTVApps allValues\]\) XUpdateScene\(a\.scene, \^\(id m\) \{ if \(\[m respondsToSelector:set\][^\n]*\n//'
  mtf "the TV screen's traits are set without the idiom" A 's/, \[UITraitCollection traitCollectionWithUserInterfaceIdiom:idiom\]\]/]/'
  mtf "the in-app test channels in a release build" A 's/#if DEBUG\n        MABRegisterFocus\(\);\n#endif\n#if MSBD_EXT15\n/#if MSBD_EXT15\n        MABRegisterFocus();\n/'
  mtf "the TV bar's Minimize acts on the iPad's app" X 's/        if \(DM_EXT15 && MSBExt15IsTVView\(btn\)\) \[items addObject:\[\[DMRow alloc\] initWithTitle:\@"Minimize"[^\n]*\n        else\n//'
  mtf "the engine state always says yes" X 's/    if \(DMActiveEngine\(\) == DMEngineAerial \|\| DMActiveEngine\(\) == DMEngineZetsu\) return 1;\n    return gAerialGuardWaiting \? 2 : 0;/    return 1;/'
  mtf "Zetsu does not count as an engine for it" X 's/ \|\| DMActiveEngine\(\) == DMEngineZetsu\) return 1;/) return 1;/'
  mtf "Zetsu: the iPad window size goes to the TV" X 's/    if \(\[UIScreen screens\]\.count > 1 && MSBExt15SettingsOnOtherDisplay\(settings\)\) return settings;[^\n]*\n//'
  mtf "Zetsu: a new iPad window of an app on the TV is shown" X 's/        onTV = YES; w\.hidden = YES;\n/        onTV = YES;\n/'
  mtf "N-B1: SpringBoard -sendEvent: is not hooked in XInstallHooks" E 's/    if \(sb && class_getInstanceMethod\(sb, \@selector\(sendEvent:\)\)\)[^\n]*\n//'
  mtf "N-B2: workspace-open MSBExt15AfterTVMenuOpen trapped inside #if DEBUG" X 's/(    if \(DM_EXT15 && !background && bundleID\.length && \[NSThread isMainThread\]\) MSBExt15AfterTVMenuOpen\(bundleID\);[^\n]*\n)#endif\n#if DEBUG\n/#endif\n#if DEBUG\n$1/'
  mtf "N-B3: TV Edit ignores native iPad window guard (onTV stays NO)" X 's/    if \(tv15\) onTV = YES;\n//'
  mtf "N-B3: TV Edit targets DMActiveApp on menu-switch" X 's/    if \(tv15\) \{ targetApp = barApp; activeBundle = \[barApp bundleIdentifier\]; \}\n//'
  mtf "N-B3: TV App menu offers Pin Window for iPad's window" X 's/DMRow \*pinRow = \(DM_EXT15 && MSBExt15IsTVView\(btn\)\) \? nil : DMWindowPinMenuRow\(barKey, otherBar\);/DMRow *pinRow = DMWindowPinMenuRow(barKey, otherBar);/'
  mtf "N-B3: TV Finder menu offers Pin Window for iPad's window" X 's/DMRow \*pinRow = \(DM_EXT15 && MSBExt15IsTVView\(btn\)\) \? nil : DMWindowPinMenuRow\(nil, NO\);/DMRow *pinRow = DMWindowPinMenuRow(nil, NO);/'
  mtf "N-B3: TV bar layout leaves barTV nil (iPad Finder/TextEdit bleeds in)" X 's/        barTV = fg\.window\.screen;[^\n]*\n//'
  mtf "N-B3: TV Go menu includes iPad Finder rows" X 's/    if \(DM_EXT15 && MSBExt15IsTVView\(btn\)\) \{\} else[^\n]*\n//'
  mtf "N-B3: Display > Move Window to Display moves app behind native iPad window" D 's/NSString \*active = DMNativeActiveApp\(\) \? nil : \[DMActiveApp\(\) bundleIdentifier\];/NSString *active = [DMActiveApp() bundleIdentifier];/'
  mtf "N-B4b: make-crashmap.py keeps extendDisplay15 when MSBD_CRASHMAP_EXT15=0" P 's/    no_ext15 = os\.environ\.get\(\x27MSBD_CRASHMAP_EXT15\x27\) == \x270\x27/    no_ext15 = False/'
  mtf "small 1: unplugging while switched off keeps gTVOrigDesc" E 's/    \[\[NSNotificationCenter defaultCenter\] addObserverForName:UIScreenDidDisconnectNotification[^\n]*\n(?:        [^\n]*\n)+    \}\];\n//'
  mtf "small 2: 2 s engine re-check skipped with switch off" E 's/    if \(engine == 2\) \{/    if (switchOn && engine == 2) {/'
fi
exit $rc
