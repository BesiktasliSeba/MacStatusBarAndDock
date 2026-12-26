#!/bin/bash
# FEATURE: system-menus
# test-aboutwindowmove.sh -- About This iPad as a window of its own (174, 1.8.9.9; KT 8 Dec 2026: "moved around like a regular window but on
# that desktop only and can't be resized, the way the latest macOS does it").
#   1. common/AboutWindowMove.h's rules, plain C (-O2, then ASan + UBSan)
#   2. the native windows' base for a window of a fixed kind, direct-linked: the REAL statusbar/MSBDNativeWindowFinder.m (test-aboutwindowmove-base.m)
#   3. the REAL About This iPad code, direct-linked: statusbar/MSBDSystemMenus.m on the stubs' native windows (test-aboutwindowmove-about.m)
#   4. the wiring in the source (Window menu, window keys / API, Recent Windows Strip, crash guard piece, 1.8.9.8's panel kept)
#   5. made-to-fail copies: each part's own check catches a broken copy
set -u
cd "$(dirname "$0")" || exit 1
H0=../common/AboutWindowMove.h
NW0=../statusbar/MSBDNativeWindowFinder.m
SM0=../statusbar/MSBDSystemMenus.m
SDK=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-aboutwinmove.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!f && index($0, h) == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$1"; }
MFLAGS=(-target "$(uname -m)-apple-ios15.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -Wno-unused-function -DDEBUG=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook
        -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)

# ---- 1. the rules ----------------------------------------------------------------------------------------------------------------------------
cat > "$W/rules.c" <<'CEOF'
#include <stdio.h>
#include <string.h>
#include "AboutWindowMove.h"
static int fails = 0, passes = 0;
static void check(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (ok) passes++; else fails++; }
int main(void) {
    const char *why = "x";
    check(MSBD_ABOUT_WINDOW_SHIPPED == 1 && strcmp(MSBD_ABOUT_WINDOW_PIECE, "aboutWindow") == 0, "shipped on; the crash guard's piece is aboutWindow");
    check(MSBDAboutAsWindow(1, 0, 0, 1, 1, &why) == 1 && why == NULL, "the iPad's Apple menu, nothing in the way: a window of its own (no reason given)");
    check(MSBDAboutAsWindow(0, 0, 0, 1, 1, &why) == 0 && why && strstr(why, "held"), "held (the hold switch 0): the panel");
    check(MSBDAboutAsWindow(1, 1, 0, 1, 1, &why) == 0 && why && strstr(why, "aboutWindow"), "the crash guard skips the piece: the panel");
    check(MSBDAboutAsWindow(1, 0, 1, 1, 1, &why) == 0 && why && strstr(why, "another display"), "another display's (a TV's) Apple menu: the panel");
    check(MSBDAboutAsWindow(1, 0, 0, 0, 1, &why) == 0 && why && strstr(why, "Finder"), "the crash guard took Finder for the native windows' code: the panel");
    check(MSBDAboutAsWindow(1, 0, 0, 1, 0, &why) == 0 && why && strstr(why, "layer"), "no native windows' layer: the panel");
    check(MSBDAboutAsWindow(0, 1, 1, 0, 0, &why) == 0 && why && strstr(why, "held"), "  ... the hold names itself first");
    check(MSBDAboutAsWindow(1, 0, 0, 1, 1, NULL) == 1, "  ... no reason asked for: no crash");
    check(MSBDAboutReopen(0, 0, 0) == 0 && MSBDAboutReopen(0, 1, 1) == 0, "none open: a new one");
    check(MSBDAboutReopen(1, 1, 1) == 1, "open on this desktop, same style: brought forward");
    check(MSBDAboutReopen(1, 0, 1) == 2 && MSBDAboutReopen(1, 1, 0) == 2 && MSBDAboutReopen(1, 0, 0) == 2, "on another desktop, or of the other style: closed, a new one");
    check(MSBDOwnWindowLayoutAllowed(1, "left") && MSBDOwnWindowLayoutAllowed(1, "fill") && MSBDOwnWindowLayoutAllowed(1, NULL), "a resizable window: every layout");
    check(MSBDOwnWindowLayoutAllowed(0, "center") && !MSBDOwnWindowLayoutAllowed(0, "fill") && !MSBDOwnWindowLayoutAllowed(0, "left")
          && !MSBDOwnWindowLayoutAllowed(0, "top-left") && !MSBDOwnWindowLayoutAllowed(0, "centre") && !MSBDOwnWindowLayoutAllowed(0, NULL), "a window of a fixed size: Center only");
    check(MSBDOwnWindowBackgroundMoves(0, 0, 0, 0) && MSBDOwnWindowBackgroundMoves(1, 0, 0, 0), "the background and the title area move it");
    check(!MSBDOwnWindowBackgroundMoves(0, 1, 0, 0) && !MSBDOwnWindowBackgroundMoves(1, 1, 0, 0), "a control never (in the title area neither: the red light)");
    check(!MSBDOwnWindowBackgroundMoves(0, 0, 1, 0) && !MSBDOwnWindowBackgroundMoves(1, 0, 1, 0), "a text view never (the fine print's links)");
    check(!MSBDOwnWindowBackgroundMoves(0, 0, 0, 1) && MSBDOwnWindowBackgroundMoves(1, 0, 0, 1), "content that scrolls: not on the background, always in the title area");
    check(MSBDOwnWindowTakesKey(0, 0, 0, 0) && MSBDOwnWindowTakesKey(0, 1, 0, 0) && MSBDOwnWindowTakesKey(0, 0, 1, 0) && MSBDOwnWindowTakesKey(1, 0, 1, 0), "a key with a native window active: the window's (Esc too, with no menu of ours open; a Command shortcut also with one)");
    check(!MSBDOwnWindowTakesKey(1, 0, 0, 0), "Space, Return, an arrow with a menu open: never the window's behind it (696)");
    check(!MSBDOwnWindowTakesKey(0, 0, 0, 1) && !MSBDOwnWindowTakesKey(0, 0, 1, 1) && !MSBDOwnWindowTakesKey(1, 0, 1, 1) && !MSBDOwnWindowTakesKey(0, 1, 0, 1), "a text field elsewhere has the typing: none of its keys is the window's (696)");
    check(!MSBDOwnWindowTakesKey(1, 1, 0, 0) && !MSBDOwnWindowTakesKey(1, 1, 1, 0), "Esc with one of our menus open: the menu's (it closes the menu, never the window under it)");
    printf("rules: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
CEOF
rules() {   # $1 header, $2 dir, $3 flags, $4 quiet
  mkdir -p "$2"; cp "$1" "$2/AboutWindowMove.h"
  clang -std=c11 -Wall -Wextra -Werror $3 -I"$2" "$W/rules.c" -o "$2/r" 2> "$2/cc.txt" || { [ -n "$4" ] || cat "$2/cc.txt"; return 99; }
  if [ -n "$4" ]; then "$2/r" > /dev/null 2>&1; else "$2/r"; fi
}
echo "== 1. the rules (common/AboutWindowMove.h)"
rules "$H0" "$W/r-o2" "-O2" "" || fails=1
echo "== 1b. the same under ASan + UBSan"
ASAN_OPTIONS=detect_leaks=0 rules "$H0" "$W/r-san" "-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer" "" > "$W/r-san.out" 2>&1 \
  && echo "PASS  ASan + UBSan: $(tail -1 "$W/r-san.out")" || { tail -20 "$W/r-san.out"; echo "FAIL  ASan + UBSan"; fails=1; }

# ---- 2. the base, direct-linked ---------------------------------------------------------------------------------------------------------------
cat > "$W/pch.h" <<'PCHEOF'
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
PCHEOF
xcrun clang "${MFLAGS[@]}" -DMSBD_M11_UNIT_TEST=1 -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch" || { echo "FAIL  precompiled header"; exit 1; }
xcrun clang "${MFLAGS[@]}" -DMSBD_M11_UNIT_TEST=1 -O0 -c MSBDNativeTestStubs.m -o "$W/stubs-base.o" || { echo "FAIL  stubs"; exit 1; }
xcrun clang "${MFLAGS[@]}" -DMSBD_M11_UNIT_TEST=1 -O0 -c test-aboutwindowmove-base.m -o "$W/test-base.o" || { echo "FAIL  test-aboutwindowmove-base.m"; exit 1; }
base() {   # $1 MSBDNativeWindowFinder.m, $2 dir, $3 quiet
  mkdir -p "$2/statusbar"; cp ../statusbar/*.h "$2/statusbar/"; cp "$1" "$2/statusbar/MSBDNativeWindowFinder.m"; ln -sfn "$PWD/../common" "$2/common"
  xcrun clang "${MFLAGS[@]}" -DMSBD_M11_UNIT_TEST=1 -O0 -include-pch "$W/pch.h.pch" -c "$2/statusbar/MSBDNativeWindowFinder.m" -o "$2/m11.o" 2> "$2/cc.txt" \
    && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$2/m11.o" "$W/stubs-base.o" "$W/test-base.o" -o "$2/t" 2>> "$2/cc.txt" || { [ -n "$3" ] || cat "$2/cc.txt"; return 99; }
  if [ -n "$3" ]; then "$2/t" > /dev/null 2>&1; else "$2/t"; fi
}
echo "== 2. the native windows' base for a window of a fixed kind (the REAL MSBDNativeWindowFinder.m, direct-linked)"
base "$NW0" "$W/base" "" || fails=1

# ---- 3. About This iPad, direct-linked ---------------------------------------------------------------------------------------------------------
AFLAGS=(-DMSBD_M05_UNIT_TEST=1 -DMSBD_STUB_M05_ONLY=1 -I. -I../statusbar -I../common)
xcrun clang "${MFLAGS[@]}" "${AFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs-about.o" || { echo "FAIL  stubs (M05)"; exit 1; }
xcrun clang "${MFLAGS[@]}" "${AFLAGS[@]}" -O0 -c test-aboutwindowmove-about.m -o "$W/test-about.o" || { echo "FAIL  test-aboutwindowmove-about.m"; exit 1; }
about() {   # $1 MSBDSystemMenus.m, $2 dir, $3 quiet
  mkdir -p "$2/statusbar"; cp ../statusbar/*.h "$2/statusbar/"; cp "$1" "$2/statusbar/MSBDSystemMenus.m"; ln -sfn "$PWD/../common" "$2/common"
  xcrun clang "${MFLAGS[@]}" "${AFLAGS[@]}" -O0 -c "$2/statusbar/MSBDSystemMenus.m" -o "$2/m05.o" 2> "$2/cc.txt" \
    && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$2/m05.o" "$W/stubs-about.o" "$W/test-about.o" -o "$2/t" 2>> "$2/cc.txt" || { [ -n "$3" ] || cat "$2/cc.txt"; return 99; }
  if [ -n "$3" ]; then "$2/t" > /dev/null 2>&1; else "$2/t"; fi
}
echo "== 3. About This iPad: the window, and 1.8.9.8's panel when it can not be one (the REAL MSBDSystemMenus.m, direct-linked)"
about "$SM0" "$W/about" "" || fails=1

# ---- 4. the wiring ------------------------------------------------------------------------------------------------------------------------------
echo "== 4. the wiring"
SHOW=$(fn "$SM0" 'static void DMShowAbout(UIView *host) {')
OPEN=$(fn "$SM0" 'static BOOL DMAboutOpenAsWindow(UIView *host, BOOL classic,')
MOD=$(awk '/^static DMAboutParts \*DMAboutBuildModern\(/,/^}/' "$SM0")
CLA=$(awk '/^static DMAboutParts \*DMAboutClassicBuild\(/,/^}/' "$SM0")
PANEL=$(fn "$SM0" 'static void DMAboutPresentPanel(UIControl *o, DMAboutParts *p, CGFloat minTop) {')
check "DMShowAbout: the window first, then 1.8.9.8's panel (Classic or Modern) only when it is not one" \
  "printf '%s\n' \"\$SHOW\" | grep -qF 'if (DMAboutOpenAsWindow(host, classic, picture, title, subtitle, @[hw, jb], note, moreInfo)) return;' \
   && [ \"\$(printf '%s\n' \"\$SHOW\" | grep -n 'DMAboutOpenAsWindow(' | cut -d: -f1)\" -lt \"\$(printf '%s\n' \"\$SHOW\" | grep -n 'DMShowClassicAboutWindow(' | cut -d: -f1)\" ]"
check "DMAboutOpenAsWindow: the hold, the crash guard's piece, another display, the guard's Finder, the layer -- then the reopen rule; the Apple menu closes" \
  "printf '%s\n' \"\$OPEN\" | grep -qF 'MSBDCrashSkipped(MSBD_ABOUT_WINDOW_PIECE)' && printf '%s\n' \"\$OPEN\" | grep -qF 'int shipped = MSBD_ABOUT_WINDOW_SHIPPED' \
   && printf '%s\n' \"\$OPEN\" | grep -qF 'scr != [UIScreen mainScreen]' && printf '%s\n' \"\$OPEN\" | grep -qF 'MSBDNativeMayOpen(@\"About This iPad\")' \
   && printf '%s\n' \"\$OPEN\" | grep -qF 'MSBDAboutAsWindow(shipped, skipped, other, may, layer, &why)' && printf '%s\n' \"\$OPEN\" | grep -qF 'switch (MSBDAboutReopen(here || there, here, open.parts.classic == classic))' \
   && printf '%s\n' \"\$OPEN\" | grep -qF 'DMCloseOverlay();   // (the Apple menu goes'"
check "the builders draw only: no overlay, no menu close of their own (their buttons close through dismiss)" \
  "[ -n \"\$MOD\" ] && [ -n \"\$CLA\" ] && ! printf '%s\n%s\n' \"\$MOD\" \"\$CLA\" | grep -qE 'DMMakeOverlay|DMCloseOverlay|DMCloseThen|DMAboutAttachSmoothDrag|accessibilityViewIsModal' \
   && [ \"\$(printf '%s\n' \"\$CLA\" | grep -c 'DMAboutThen(dismiss, ')\" = 9 ] && printf '%s\n' \"\$MOD\" | grep -qF 'DMAboutThen(dismiss, moreInfo)();'"
check "1.8.9.8's panel kept: a tap outside closes it, modal for assistive features, the smooth top drag inside the screen, the 0.12 s fade, Classic's keys" \
  "printf '%s\n' \"\$PANEL\" | grep -qF '[o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];' \
   && printf '%s\n' \"\$PANEL\" | grep -qF 'win.accessibilityViewIsModal = YES;' && printf '%s\n' \"\$PANEL\" | grep -qF 'DMAboutAttachSmoothDrag(win, p.titleArea, o);' \
   && printf '%s\n' \"\$PANEL\" | grep -qF '[UIView animateWithDuration:0.12 animations:^{ win.alpha = 1.0; }];' && printf '%s\n' \"\$PANEL\" | grep -qF 'if (p.classic) [p.card becomeFirstResponder];'"
check "the window: Esc / Command-W close, Command-M asks the minimize it has not, Classic's Command-1...5; it opens with 1.8.9.8's fade, no scale" \
  "fn \"$SM0\" '- (BOOL)dm_handleKey:(UIKey *)key {' | grep -qF 'c == UIKeyboardHIDUsageKeyboardEscape) || (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardW)) { [self close]; return YES; }' \
   && fn \"$SM0\" '- (BOOL)dm_handleKey:(UIKey *)key {' | grep -qF 'selectTabIndex:c - UIKeyboardHIDUsageKeyboard1' \
   && awk '/^@implementation DMAboutWindow/,/^@end/' \"$SM0\" | grep -qF '[UIView animateWithDuration:0.12 animations:^{ self.alpha = 1.0; }];'"
check "the base: minimize and zoom ask the window (every way they are asked comes to -minimize / -zoom)" \
  "fn \"$NW0\" '- (void)minimize {' | grep -qF 'if (!self.minimizable) {' && fn \"$NW0\" '- (void)dm_minimizeNow {' | grep -qF 'if (!self.minimizable) return;' \
   && fn \"$NW0\" '- (void)zoom {' | grep -qF 'if (!self.resizable) {'"
check "the Window menu: Minimize, Zoom, the sizing layouts and Move to Strip greyed for a window that has none" \
  "fn ../statusbar/MSBDAppMenusHost.x 'static void DMOpenNativeWindowMenu(UIButton *btn) {' > \"$W/wm\" && grep -qF 'RE(@\"Minimize\", @\"⌘M\", w.minimizable,' \"$W/wm\" \
   && grep -qF 'RE(@\"Zoom\", nil, w.resizable,' \"$W/wm\" && grep -qF 'RE(e[0], nil, MSBDOwnWindowLayoutAllowed(w.resizable, name.UTF8String),' \"$W/wm\" \
   && grep -qF 'RE(@\"Move to Strip\", nil, w.minimizable,' \"$W/wm\""
check "the window keys and the window API (DMNativeLayout): a window of a fixed size takes Center only, at its own size" \
  "fn ../statusbar/MSBDInputRouter.x 'static void DMNativeLayout(DMNativeWindow *w, NSString *name) {' > \"$W/nl\" && grep -qF 'if (w && !w.resizable) {' \"$W/nl\" \
   && grep -qF 'if (!MSBDOwnWindowLayoutAllowed(0, name.UTF8String))' \"$W/nl\" && [ \"\$(grep -n 'if (w && !w.resizable) {' \"$W/nl\" | cut -d: -f1)\" -lt \"\$(grep -n 'DMLayoutFrameInArea(name' \"$W/nl\" | cut -d: -f1)\" ]"
check "the keys: Esc with one of our menus open goes on to the menu, before the active native window is asked (DMNativeHandlePress)" \
  "fn \"$NW0\" '__attribute__((noinline)) static BOOL DMNativeHandlePress(UIPress *p) {' > \"$W/hp\" && grep -qF 'if (!MSBDOwnWindowTakesKey(gOverlay != nil, p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape, (p.key.modifierFlags & UIKeyModifierCommand) != 0, DMNativeTypingElsewhere())) return NO;' \"$W/hp\" \
   && [ \"\$(grep -n 'MSBDOwnWindowTakesKey(' \"$W/hp\" | cut -d: -f1)\" -lt \"\$(grep -n 'BOOL own = ' \"$W/hp\" | cut -d: -f1)\" ]"
check "the Recent Windows Strip: a window with no minimize never waits there" \
  "fn ../statusbar/MSBDMacSwitcher.m 'static BOOL DMRStripCanJoin(UIView *w) {' | grep -qF '((DMNativeWindow *)w).minimizable && !w.hidden'"
check "the crash guard: the piece aboutWindow, and the window's code mapped to it" \
  "grep -qx 'target aboutWindow piece About This iPad|About This iPad as a window of its own' crashmap-rules.txt \
   && grep -qF 'sym MacStatusBarCore ^(_*DMAboutOpenAsWindow|([0-9]*|___[0-9]*)[-+]\[DMAboutWindow\s) aboutWindow' crashmap-rules.txt"

# ---- 5. made-to-fail ------------------------------------------------------------------------------------------------------------------------------
echo "== 5. made-to-fail copies"
mtf() {   # $1 name, $2 kind (rules|base|about), $3 source, $4 perl
  local d="$W/mtf-$1"; mkdir -p "$d"
  perl -0pe "$4" "$3" > "$d/src"
  if cmp -s "$3" "$d/src"; then echo "FAIL  made to fail ($1): the change did not apply"; fails=1; return; fi
  local r=0
  case "$2" in rules) rules "$d/src" "$d/b" "-O0" q || r=$? ;; base) base "$d/src" "$d/b" q || r=$? ;; about) about "$d/src" "$d/b" q || r=$? ;; esac
  if [ "$r" -gt 0 ] && [ "$r" -lt 99 ]; then echo "PASS  made to fail ($1): caught"; else echo "FAIL  made to fail ($1): not caught ($r)"; fails=1; fi
}
mtf "Esc closes the window under an open menu" rules "$H0" 's/return !typingElsewhere \&\& !\(menuOpen \&\& \(isEscape \|\| !withCommand\)\);/return !typingElsewhere \&\& !(menuOpen \&\& !isEscape \&\& !withCommand);/'
mtf "a control moves the window" rules "$H0" 's/if \(onControl \|\| onTextView\) return 0;/if (onControl \&\& onTextView) return 0;/'
mtf "every layout for a fixed window" rules "$H0" 's/if \(resizable\) return 1;/if (resizable || name) return 1;/'
mtf "minimize asks nothing" base "$NW0" 's/    if \(!self\.minimizable\) \{ DMLog\(\[NSString stringWithFormat:\@"\[native\] %\@: minimize asked, this window has none", self\.title \?: \@"a window"\]\); return; \}\n//'
mtf "grips stay" base "$NW0" 's/BOOL noGrips = !self\.resizable \|\| self\.drawsOwnFrame;/BOOL noGrips = self.drawsOwnFrame;/'
mtf "the background pan takes a control" base "$NW0" 's/if \(\[v isKindOfClass:\[UIControl class\]\]\) onControl = YES;/if ([v isKindOfClass:[UIControl class]]) onControl = NO;/'
mtf "About resizable" about "$SM0" 's/self\.resizable = NO; self\.minimizable = NO;/self.resizable = YES; self.minimizable = NO;/'
mtf "reopen ignores the style" about "$SM0" 's/switch \(MSBDAboutReopen\(here \|\| there, here, open\.parts\.classic == classic\)\)/switch (MSBDAboutReopen(here || there, here, 1))/'
mtf "the panel always" about "$SM0" 's/if \(DMAboutOpenAsWindow\(host, classic,/if (0 \&\& DMAboutOpenAsWindow(host, classic,/'

[ $fails = 0 ] && echo "test-aboutwindowmove: all checks pass" || { echo "test-aboutwindowmove: FAILED"; exit 1; }
