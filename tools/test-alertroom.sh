#!/bin/bash
# FEATURE: webapps
# test-alertroom.sh (370): the keyboard's room under a text-field alert of ours in a turned SpringBoard (common/AlertRoom.h, common/AlertQueue.h).
# In landscape SpringBoard's keyboard notifications carry a docked keyboard's frame in its window scene's space (the screen's fixed portrait
# space); UIKit's alert converts it from the screen's turned space, so the keyboard's top reads 0 and the alert goes up past the screen's top.
# Frames that already come in the turned space (a dragged-down or floating keyboard, upside down) must stay UIKit's own. Runs: (1) the real AlertQueue.h alert window under Mac Catalyst in a stand-in turned SpringBoard (release and DEBUG builds);
# (2) wiring checks; (3) made-to-fail copies of AlertQueue.h / AlertRoom.h, each must be caught. Fails on a tree without the fix (1.9.0.1).
# 1.9.2: frames of no height that UIKit sends right after the docked keyboard (iPadOS 16.7.7, both landscapes) stand for that keyboard, so the
# alert stays above it (1.9.1.1 RC 5 read them as no keyboard: the alert sat behind the keyboard). Fails on a tree without that rule (1.9.1.1).
set -u
cd "$(dirname "$0")" || exit 1
fails=0
if [ ! -f ../common/AlertRoom.h ]; then echo "FAIL  common/AlertRoom.h is not in this tree (no keyboard room rule: 1.9.0.1)"; exit 1; fi
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-alertroom.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
build() {   # $1 out, $2 source dir (tools/ of a tree), $3 -D flags
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Werror -Wno-unused-function $3 -framework UIKit -framework CoreGraphics -o "$1" "$2/test-alertroom-objc.m"
}

# 1. the real alert window
for dbg in 0 1; do
  if build "$W/t$dbg" . "-DDEBUG=$dbg" 2> "$W/cc$dbg.txt"; then
    if "$W/t$dbg" > "$W/out$dbg.txt" 2>&1; then echo "PASS  AlertQueue.h alert window in a turned SpringBoard, Mac Catalyst (DEBUG=$dbg): $(tail -1 "$W/out$dbg.txt")"
    else echo "FAIL  AlertQueue.h alert window (DEBUG=$dbg)"; cat "$W/out$dbg.txt"; fails=1; fi
  else echo "FAIL  test-alertroom-objc.m did not build (DEBUG=$dbg)"; cat "$W/cc$dbg.txt"; fails=1; fi
done

# 2. wiring
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
Q=../common/AlertQueue.h
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
check "every alert window of ours is MSBDAlertHostWindow, keeping the keyboard's frames from before UIKit's alert reads them" \
  "fn 'static inline UIWindow *MSBDMakeAlertWindow(CGFloat level) {' $Q | grep -q 'Class wc = MSBDAlertWindowClass();' && fn 'static inline UIWindow *MSBDMakeAlertWindow(CGFloat level) {' $Q | grep -q 'addObserver:w selector:note name:\*priv object:nil' && fn 'static inline UIWindow *MSBDMakeAlertWindow(CGFloat level) {' $Q | grep -q 'MSBDAlertKBKeepVisible(w);'"
check "the class is made once in the process (looked up first: several libraries include AlertQueue.h)" \
  "fn 'static inline Class MSBDAlertWindowClass(void) {' $Q | head -2 | grep -q 'objc_lookUpClass(\"MSBDAlertHostWindow\")'"
check "the alert itself is unchanged: no per-alert offset in the Rename alert (MSBDWebAppHome.m WHShow / WHAskRename)" \
  "! fn 'static UIWindow *WHShow(' ../statusbar/MSBDWebAppHome.m | grep -qE 'CGAffineTransform|offset|convertRect' && ! fn 'static void WHAskRename(' ../statusbar/MSBDWebAppHome.m | grep -qE 'CGAffineTransform|offset|convertRect'"
check "no long dashes in the rule, the window or the tests" \
  "! grep -q \$'\\xe2\\x80\\x94\\|\\xe2\\x80\\x93' ../common/AlertRoom.h $Q test-alertroom-objc.m test-alertroom.sh"

# 3. made-to-fail copies: each must be caught by the runtime test
k=0
mtf() {   # $1 what; $2 file(s) in common/ (AlertQueue.h, AlertRoom.h); $3 perl substitution, each file must change
  k=$((k + 1)); local d="$W/m$k" f; mkdir -p "$d/common" "$d/tools"
  cp ../common/*.h "$d/common/"; cp test-alertroom-objc.m "$d/tools/"
  for f in $2; do
    perl -0777 -pi -e "$3" "$d/common/$f"
    if cmp -s "$d/common/$f" "../common/$f"; then echo "FAIL  made-to-fail unchanged ($f): $1"; fails=1; return; fi
  done
  if ! build "$d/t" "$d/tools" "-DDEBUG=0" 2> "$d/cc.txt"; then echo "FAIL  made-to-fail did not build: $1"; cat "$d/cc.txt"; fails=1; return; fi
  "$d/t" > "$d/out.txt" 2>&1; local rc=$?
  if [ $rc = 1 ] && grep -q '^FAIL: ' "$d/out.txt"; then echo "PASS  caught: $1 ($(grep -c '^FAIL: ' "$d/out.txt") checks fail, first: $(grep -m1 '^FAIL: ' "$d/out.txt" | cut -c7-))"
  else echo "FAIL  made-to-fail NOT caught by a check: $1 (rc $rc)"; tail -3 "$d/out.txt"; fails=1; fi
}
mtf "the keyboard's frame taken from the screen's space (1.9.0.1)" AlertQueue.h 's/return base\(self, cmd, r, sceneSpace\);/return base(self, cmd, r, space);/'
mtf "the public keyboard notifications not observed" AlertQueue.h 's/\[nc addObserver:w selector:note name:name object:nil\];/(void)name;/'
mtf "every rect taken from the scene's space (not only the keyboard's)" AlertQueue.h 's/&& MSBDAlertKBSeen\(w, r\) && space ==/\&\& space ==/'
mtf "also when the two spaces agree (portrait)" AlertQueue.h 's/\? nil : sceneSpace;/? sceneSpace : sceneSpace;/'
mtf "the Begin frame not kept" AlertQueue.h 's/if \(hb\) MSBDAlertKBKeep\(self, b\);/(void)b;/'
mtf "every notification's frames kept (no test of their space)" AlertQueue.h 's/if \(space != 1\) return;/(void)space;/'
mtf "only the End frame tells the space" AlertRoom.h 's/return endSpace >= 0 \? endSpace : beginSpace;/return endSpace + 0 * beginSpace;/'
mtf "a frame that fits both ways taken as the scene's" AlertRoom.h 's/return a == b \? -1 : b;/return b + 0 * a;/'
mtf "a frame that fits neither way taken as the scene's" AlertRoom.h 's/return a == b \? -1 : b;/return (a == b \&\& a) ? -1 : !a;/'
mtf "the private notification not observed" AlertQueue.h 's/\[nc addObserver:w selector:note name:\*priv object:nil\];//'
mtf "a frame matched loosely (within 2 points)" AlertRoom.h 's/<= 0\.01/<= 2.0/g'
mtf "CGRectZero taken as a keyboard" "AlertRoom.h AlertQueue.h" 's/ \|\| seen\.size\.width <= 0\.0 \|\| seen\.size\.height <= 0\.0\) return 0;/) return 0;/; s/if \(!w \|\| !MSBDAlertRectFinite\(r\) \|\| r\.size\.width <= 0\.0 \|\| r\.size\.height <= 0\.0\) return;/if (!w) return;/'
mtf "another screen not left alone" AlertQueue.h 's/if \(!screen \|\| screen != \[UIScreen mainScreen\] \|\| !scene\)/if (!screen || !scene)/'
mtf "frames of no height never stand for the docked keyboard (1.9.1.1)" AlertQueue.h 's/if \(MSBDAlertSliverStandsIn\(e,/if (0 \&\& MSBDAlertSliverStandsIn(e,/'
mtf "a frame of no height stands for it however late" AlertRoom.h 's/\(ofAnother \|\| sinceDocked <= MSBD_ALERT_SLIVER_S\)/((void)ofAnother, 1)/'
mtf "another app's no-height frame only within half a second (16.6: the box behind the keyboard)" AlertRoom.h 's/\(ofAnother \|\| sinceDocked <= MSBD_ALERT_SLIVER_S\)/((void)ofAnother, sinceDocked <= MSBD_ALERT_SLIVER_S)/'
mtf "the stand-ins kept through \"will hide\"" AlertQueue.h 's/\(\[name isEqualToString:UIKeyboardWillHideNotification\] \|\| \(he && endSpace == 0\)\)/(he \&\& endSpace == 0)/'
mtf "another app's \"will hide\" taken for ours" AlertQueue.h 's/BOOL another = d && !local && \[d\[@"local"\] boolValue\];/BOOL another = NO;/'
mtf "every message of another app left out (its own docked keyboard never ends)" AlertQueue.h 's/BOOL another = d && !local && \[d\[@"local"\] boolValue\];/BOOL another = d \&\& !local;/'
mtf "whose docked keyboard it is not kept" AlertQueue.h 's/d\[@"local"\] = @\(local\);/if (!d[@"local"]) d[@"local"] = @(local);/'
mtf "the stand-ins kept after a keyboard in the turned space" AlertQueue.h 's/ \|\| \(he && endSpace == 0\)\)\) \{/)) {/'
mtf "CGRectZero taken as a frame of no height" AlertRoom.h 's/r\.size\.width >= 1\.0 && fabs\(r\.size\.height\) <= 0\.01/r.size.width >= 0.0 \&\& fabs(r.size.height) <= 0.01/'
mtf "a frame of no height matched loosely (within 2 points)" AlertRoom.h 's/(static inline int MSBDAlertSameRect.*?)<= 0\.01/$1<= 2.0/s'
[ $fails = 0 ] && echo "test-alertroom: all pass" || { echo "test-alertroom: FAILED"; exit 1; }
