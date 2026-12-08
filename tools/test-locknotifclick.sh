#!/bin/bash
# test-locknotifclick.sh: a pointer's secondary click on a Group Notifications by App group opens its options sheet (1.8.9.5) -- a
# mouse's right button, a trackpad's two-finger click or its two-finger tap with Tap to Click; a tap and a primary click open or close the group
# as before; a finger's or a click's hold opens the same sheet as before. See test-locknotifclick.m: the real common/MacLockNotifView.h and
# MacLockNotifModel.h run on the Mac (Mac Catalyst). The wiring is read from macsettings/MacLockScreen.x: the -[UIApplication sendEvent:] note in
# the MLGroupNotifs group (before UIKit, and its end after), its hook signature, and the sheet both inputs open (MLNotifPresentLongPressMenu, which
# opens no second sheet). Then made-to-fail copies: each takes one part out and must fail.
#   MLC_VIEW_H / MLC_MODEL_H / MLC_MLS_X: other copies of the sources.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
V0=${MLC_VIEW_H:-../common/MacLockNotifView.h}; M0=${MLC_MODEL_H:-../common/MacLockNotifModel.h}; X0=${MLC_MLS_X:-../macsettings/MacLockScreen.x}

run() {   # $1 view header, $2 model header, $3 MacLockScreen.x, $4 work dir, $5 quiet: the number of failed checks (99: not built or crashed)
  local V=$1 M=$2 X=$3 d=$4 q=$5 s=0 n out hook blk menu
  mkdir -p "$d/common"
  cp "$V" "$d/common/MacLockNotifView.h" && cp "$M" "$d/common/MacLockNotifModel.h" && cp ../common/MacLockNotifHostKind.h "$d/common/" || return 99
  ok() { if [ "$2" = 0 ]; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  hook=$(awk '/^%group MLGroupNotifs$/{g=1} g&&/^%hook UIApplication$/{f=1} f{print} f&&/^%end$/{exit}' "$X")
  printf '%s\n' "$hook" | awk '/^- \(void\)sendEvent:\(UIEvent \*\)event \{/{h=NR} /MLNotifNotePress\(event, gNotifStrip\.window\);/{a=NR} /^    %orig;/{o=NR} /MLNotifNotePressOver\(\);/{z=NR} END{exit !(h && a > h && o > a && z > o)}'
  ok "MacLockScreen.x: the MLGroupNotifs group hooks -[UIApplication sendEvent:]: each press in the strip's window noted before UIKit handles it, forgotten after" $?
  printf '%s\n' "$hook" | grep -qF 'if (touches && gNotifStrip && !gNotifStrip.hidden && gNotifStrip.window) MLNotifNotePress(event, gNotifStrip.window);'
  ok "  ... only for touches, and only while the strip is shown in a window" $?
  awk '/^static const MSBDHookSig kHookSigs_MLGroupNotifs\[\] = \{/{f=1} f&&/\{"UIApplication", "sendEvent:", "v@:@"\},/{y=1; exit} f&&/^\};/{exit} END{exit !y}' "$X"
  ok "MacLockScreen.x: the group's hook signatures (checked before its %init) name -[UIApplication sendEvent:] as v@:@" $?
  blk=$(awk '/gNotifStrip\.onSecondaryClickSection = \^\(NSString \*secID, NSString \*appName, UIView \*srcView\) \{/{f=1} f{print} f&&/^        \};/{exit}' "$X")
  printf '%s\n' "$blk" | grep -qF 'MLNotifPresentLongPressMenu(secID, appName, srcView);' && printf '%s\n' "$blk" | grep -qF 'DM_FEATURE_MARK("lock-notif-secondary-click");'
  ok "MacLockScreen.x: a secondary click opens the hold's own sheet (MLNotifPresentLongPressMenu), with its feature marker" $?
  awk '/gNotifStrip\.onLongPressSection = \^\(NSString \*secID, NSString \*appName, UIView \*srcView\) \{/{f=1} f&&/MLNotifPresentLongPressMenu\(secID, appName, srcView\);/{y=1; exit} f&&/^        \};/{exit} END{exit !y}' "$X"
  ok "  ... and the hold still opens it the same way" $?
  menu=$(awk '/^static void MLNotifPresentLongPressMenu\(NSString \*secID, NSString \*appName, UIView \*sourceView\) \{/{f=1} f{print} f&&/^}/{exit}' "$X")
  printf '%s\n' "$menu" | grep -qF 'if ([presenter.presentedViewController isKindOfClass:[UIAlertController class]]) return;'
  ok "MacLockScreen.x: the sheet opens no second sheet over one already shown (a hold's and a click's)" $?
  ! grep -q 'buttonMaskRequired = UIEventButtonMaskSecondary' "$V"
  ok "MacLockNotifView.h: no recognizer set to the secondary button (UIKit never offers it that click)" $?
  grep -qF '__attribute__((noinline)) static void MLNotifNotePress(UIEvent *e, UIWindow *stripWindow) {' "$V" && grep -qF '__attribute__((noinline)) static void MLNotifNotePressOver(void) {' "$V"
  ok "MacLockNotifView.h: the press note and its end are functions of their own (noinline): a crash in them is named, not the hook" $?
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$d/t" test-locknotifclick.m 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$q" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; s=$((s + 1)); }
  out=$(perl -e 'alarm 120; exec @ARGV' "$d/t"); n=$?
  [ -n "$q" ] || echo "$out"
  [ $n -ge 99 ] && return 99
  return $((n + s))
}

run "$V0" "$M0" "$X0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-locknotifclick: all checks pass" || echo "test-locknotifclick: $rc check(s) FAILED"
if [ -z "$MLC_VIEW_H$MLC_MODEL_H$MLC_MLS_X" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0; bad=0
  mtf() {   # $1 what, $2 file (view|model|mls), $3 perl expression (whole file)
    local d="$W/m$((++k))" V=$V0 M=$M0 X=$X0 c src
    mkdir -p "$d"
    case $2 in view) src=$V0; c="$d/MacLockNotifView.h"; V=$c;; model) src=$M0; c="$d/MacLockNotifModel.h"; M=$c;; mls) src=$X0; c="$d/MacLockScreen.x"; X=$c;; esac
    perl -0pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; bad=1; return; }
    run "$V" "$M" "$X" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught ($n): $1"; bad=1; fi
  }
  mtf "the code before 1.8.9.5: no context menu interaction on the strip" view 's/\n        \[_collectionView addInteraction:\[\[UIContextMenuInteraction alloc\] initWithDelegate:self\]\];[^\n]*//'
  mtf "UIKit's ask for a secondary click answered with nothing (no sheet)" view 's/if \(me\.onSecondaryClickSection\) me\.onSecondaryClickSection\(sec, name, pressed\);/(void)name;/'
  mtf "the sheet taken whatever the press's buttons (a finger, a primary click)" view 's/MLNotifPressTakesSheet\(gNotifPressButtons, /MLNotifPressTakesSheet(gNotifPressButtons | MLS_NOTIF_BUTTON_SECONDARY, /'
  mtf "a press taken again at every ask (a second sheet)" model 's/\n    \*taken = 1;\n/\n/'
  mtf "a new press keeps the last one's take" view 's/ gNotifPressButtons = b; gNotifPressTaken = 0;/ gNotifPressButtons = b;/'
  mtf "a press that is over still taken" view 's/int down = t\.phase != UITouchPhaseEnded && t\.phase != UITouchPhaseCancelled;/int down = 1;/'
  mtf "a press on another group (or between groups) taken" view 's/    return MLNotifPressTakesSheet\(gNotifPressButtons, &gNotifPressTaken, down, on\) != 0;/    (void)on; return MLNotifPressTakesSheet(gNotifPressButtons, &gNotifPressTaken, down, 1) != 0;/'
  mtf "a touch in another window (the system gestures' copy) noted as the strip's press" view 's/ \|\| t\.window != stripWindow\) continue;/) continue;/'
  mtf "a secondary click's release opens or closes the group" view 's/\n    if \(!MLNotifReleaseSelects\(gNotifPressButtons\)\) return;[^\n]*//'
  mtf "the press never forgotten (a later selection with no press is refused)" view 's/\{ gNotifPressTouch = nil; gNotifPressButtons = 0; gNotifPressTaken = 0; \}/{ gNotifPressTouch = nil; gNotifPressTaken = 0; }/'
  mtf "the sheet opened over a strip that has gone" view 's/if \(!me \|\| !pressed \|\| !me\.window \|\| me\.hidden \|\| /if (!me || !pressed || /'
  mtf "a finger's hold no longer opening the sheet" view 's/if \(gr\.state == UIGestureRecognizerStateBegan && self\.onLongPress && self\.sectionID\.length\) \{/if (0) {/'
  mtf "SpringBoard's events not noted (the hook without its note)" mls 's/\n    if \(touches && gNotifStrip && !gNotifStrip\.hidden && gNotifStrip\.window\) MLNotifNotePress\(event, gNotifStrip\.window\);//'
  mtf "the press noted after UIKit handled it (too late for UIKit's ask)" mls 's/(\n    if \(touches && gNotifStrip[^\n]*)(\n    %orig;)/$2$1/'
  mtf "the hook not in the group's signature check" mls 's/\n    \{"UIApplication", "sendEvent:", "v\@:\@"\},//'
  mtf "a secondary click opening something other than the hold's sheet" mls 's/(MLLog\(\@"notif options sheet: a secondary click"\);\n            )MLNotifPresentLongPressMenu\(secID, appName, srcView\);/$1(void)secID;/'
  mtf "a second sheet over the one shown" mls 's/\n        if \(\[presenter\.presentedViewController isKindOfClass:\[UIAlertController class\]\]\) return;//'
  [ $bad = 0 ] || rc=1
fi
exit $rc
