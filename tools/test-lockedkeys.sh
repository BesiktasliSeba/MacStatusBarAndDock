#!/bin/bash
# FEATURE: finder
# Mac test of a hardware keyboard's keys at the Lock Screen (common/LockedKeys.h, 1.9.5.2): SpringBoard gets every key pressed there, and the window
# of ours that had been active behind it, or the desktop's selection, took it: Command-Delete moved files to the Trash, Command-W closed the window,
# letters went into the text being typed. The shipped functions are cut out of the modules and run on stand-ins of UIKit's classes
# (test-lockedkeys.m); then the sites, then made-to-fail copies. LK_ROOT: another tree (the code before the repair has none of the functions: every
# row fails); LK_COPY: only the copies with these words in their name.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
R=${LK_ROOT:-..}
fails=0
fn() { awk -v h="$2" '!p && index($0, h) && /\{[ \t]*(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }
cut_out() {   # cut_out <tree> <out>: the shipped functions, in the order they need each other
  local S="$1/statusbar"
  local N="$S/MSBDNativeWindowFinder.m" D="$S/MSBDDesktopNotes.m" C="$S/MSBDCoreInit.x" I="$S/MSBDInputRouter.x"
  { fn "$C" 'static BOOL DMKeysLocked(void) {'; fn "$C" 'static void DMKeysLockSync(void) {'
    fn "$N" 'static void DMNativeFocus(BOOL take) {' | sed 's/DMKeyboardDockWatch();//'
    awk '/^@implementation DMNativeKeyView$/{p=1} p&&/^- \(BOOL\)canBecomeFirstResponder/{print; next} p&&/^- \(NSArray<UIKeyCommand/{k=1} p&&(k||/^@implementation/){print} k&&/^}/{k=0} p&&/^@end/{print; exit}' "$N"
    grep -E '^static (BOOL gNativeKeysHeld|__weak UIResponder \*gNativeTypingWas);' "$N"
    fn "$N" 'static void DMNativeTakeKeys(DMNativeWindow *w) {'; fn "$N" 'static UIResponder *DMNativeTypingIn(DMNativeWindow *w) {'; fn "$N" 'static void DMNativeKeysForLock(BOOL locked) {'
    grep -E '^static NSString \*gDesktopKeys(Front|Held);' "$D"
    fn "$D" 'static void DMDesktopKeysFocus(BOOL take) {' | sed 's/gDesktop.window.windowScene/nil/'; fn "$D" 'static void DMDesktopKeysForLock(BOOL locked) {'
    # SpringBoard's presses: the native windows' hook without the external display's part, %orig a call of the test's
    awk '/^%group DMNativeHooks/{g=1} g&&/^- \(void\)pressesBegan:/{print "static void PressesBegan(NSSet<UIPress *> *presses, id event) {"; p=1; next} p&&/^#if MSBD_EXT15/{x=1} p&&!x{print} /^#endif/{x=0} p&&/^}/{exit}' "$I" |
      sed -e 's/%orig;/gOrig++;/' -e 's/if (DMDownloadsPanelTakesEsc(presses)) return;//'
  } | sed -E 's/__attribute__\(\(noinline\)\) //' > "$2"
}
play() {   # play <tree> <log>: the test built with that tree's functions
  rm -rf "$W/p"; mkdir -p "$W/p/common" "$W/p/tools"; cp test-lockedkeys.m "$W/p/tools/"; cp "$1/common/LockedKeys.h" "$W/p/common/" 2>/dev/null
  cut_out "$1" "$W/p/cut.h"
  clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-misleading-indentation "-DCUT=\"$W/p/cut.h\"" -framework Foundation -o "$W/p/t" "$W/p/tools/test-lockedkeys.m" > "$2" 2>&1 || return 2
  "$W/p/t" >> "$2" 2>&1
}
if play "$R" "$W/log"; then tail -1 "$W/log"; else head -60 "$W/log"; echo "FAIL  the shipped functions"; fails=1; fi
sites() {   # sites <tree> [quiet]
  local S="$1/statusbar" Q="$2" f=0
  c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; f=1; fi; }
  c "as the screen goes off the keyboard is given back at once, before the watcher's timers sleep" \
    "fn '$S/MSBDCoreInit.x' 'static void DMScreenPowerChanged(BOOL off) {' | awk '/if \(off\) DMKeysLockSync\(\);/{a=NR} /for \(NSTimer \*t in gDMGatedTimers/{b=NR} /gDMScreenOff = off;/{o=NR} END{exit !(o && a && b && o < a && a < b)}'"
  c "the watcher looks at every tick, before it returns for no window of ours" \
    "fn '$S/StatusBar.x' 'static void DMNativeTick(void) {' | awk '/^    MSBDKeysLockSync\(\);/{a=NR} /if \(!gNativeLayer \|\| gNativeLayer.hidden\) return;/{b=NR} END{exit !(a && b && a < b)}'"
  c "the modules read one rule" "grep -qF 'common/LockedKeys.h\"' '$S/MSBDCoreInit.x' && grep -qF 'common/LockedKeys.h\"' '$S/MSBDNativeWindowFinder.m'"
  return $f
}
sites "$R" || fails=1
[ $fails = 0 ] && echo "the shipped functions and the sites pass"
mtf() {   # mtf <what> <file> <perl>: a copy with one part taken out has to be caught, by the played functions or by a site
  case "$1" in *"${LK_COPY:-}"*) ;; *) return ;; esac
  rm -rf "$W/r"; mkdir -p "$W/r/statusbar" "$W/r/common"
  cp "$R/common/LockedKeys.h" "$W/r/common/" && cp "$R/statusbar/MSBDCoreInit.x" "$R/statusbar/MSBDInputRouter.x" "$R/statusbar/StatusBar.x" "$R/statusbar/MSBDNativeWindowFinder.m" "$R/statusbar/MSBDDesktopNotes.m" "$W/r/statusbar/" || { echo "FAIL  made-to-fail ($1): no copy"; fails=1; return; }
  perl -0777 -pi -e "$3" "$W/r/$2"
  if cmp -s "$W/r/$2" "$R/$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  play "$W/r" "$W/mlog"; local rc=$?
  if [ $rc = 2 ]; then echo "FAIL  made-to-fail ($1): the copy does not compile, nothing was tested"; fails=1; return; fi
  if [ $rc = 0 ] && sites "$W/r" quiet; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
N=statusbar/MSBDNativeWindowFinder.m D=statusbar/MSBDDesktopNotes.m C=statusbar/MSBDCoreInit.x I=statusbar/MSBDInputRouter.x
mtf "the presses are not asked about" $I 's/if \(\(gDesktop \|\| gNativeActive\) && MSBDKeysLocked\(\)/if (0 \&\& (gDesktop || gNativeActive) \&\& MSBDKeysLocked()/'
mtf "the Cover Sheet does not count" $C 's/MSBDKeysLockedNow\(NO, DMLockUp\(DMSBManager\("SBLockScreenManager"\)\), DMCoverSheetShown\(\)\)/MSBDKeysLockedNow(NO, DMLockUp(DMSBManager("SBLockScreenManager")), NO)/'
mtf "the screen off does not count" $C 's/    if \(gDMScreenOff\) return YES;\n    if \(DMNewOS\(\) && DMStarting\(\)\) return DMBarLockedNow/    if (DMNewOS() \&\& DMStarting()) return DMBarLockedNow/'
mtf "the shortcuts are offered behind the lock" $N 's/    if \(MSBDKeysLocked\(\)\) return @\[\];[^\n]*\n//'
mtf "a window made active behind the lock takes the keys" $N 's/if \(MSBDKeysLocked\(\)\) \{ gNativeKeysHeld = YES; return; \}/if (0 \&\& MSBDKeysLocked()) { gNativeKeysHeld = YES; return; }/'
mtf "the typing goes on" $N 's/            \[w endEditing:YES\];\n            \[gNativeLayer endEditing:YES\];/            (void)w;/'
mtf "SpringBoard's focus is kept" $N 's/(hands it the keys\)\n)            DMNativeFocus\(NO\);/$1/'
mtf "the keys do not come back" $N 's/            DMNativeTakeKeys\(w\);\n            if \(shown\)/            if (shown)/'
mtf "the typing does not come back" $N 's/if \(typing\) gNativeTypingWas = typing;/(void)typing;/'
mtf "another app in front is not looked at" $N 's/BOOL otherApp = front\.length &&/BOOL otherApp = 0 \&\& front.length \&\&/'
mtf "a name edited on the desktop goes on" $D 's/        \[gDesktop dm_typingEnd:@"the Lock Screen or the Cover Sheet shows"\];\n//'
mtf "the desktop takes the focus behind the lock" $D 's/    if \(MSBDKeysLocked\(\)\) \{ if \(!gDesktopKeysHeld\)[^\n]*\n//'
mtf "the desktop keeps the focus" $D 's/        MSBDFocusUnlock\(l\);\n        return;\n    \}\n    NSString \*front = gDesktopKeysHeld/        return;\n    }\n    NSString *front = gDesktopKeysHeld/'
mtf "the app in front then is forgotten" $D 's/if \(!gDesktopKeysHeld\) gDesktopKeysHeld = front \?: @"";/gDesktopKeysHeld = front ?: @"";/'
mtf "the front window is not asked to take the keys" $D 's/    MSBDCoreDeskFrontWindowTakesKeys\(@"the desktop had given[^\n]*\n//'
mtf "the screen goes off without a look" $C 's/    if \(off\) DMKeysLockSync\(\);[^\n]*\n//'
mtf "the watcher does not look" statusbar/StatusBar.x 's/    MSBDKeysLockSync\(\);[^\n]*\n//'
if [ $fails = 0 ]; then echo "test-lockedkeys: OK"; else echo "test-lockedkeys: FAILED"; exit 1; fi
