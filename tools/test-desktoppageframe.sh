#!/bin/bash
# FEATURE: desktop-notes
# Mac ASan + Mac Catalyst UIKit test of Desktop.h's page-frame calculation (DMDesktopPageFrameIn) and finite non-empty frame guards.
# Verifies 3D perspective transforms (m34) during Home Screen page scrolls, NaN / inf / CGRectInfinite / empty inputs, side-Dock offsets
# (commit ebc29b27), site checks across statusbar/Desktop.h, and made-to-fail copies (including 1.8.9.5's pre-fix formula).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }

D=${MSB_D:-../statusbar/MSBDDesktopNotes.m}
SAN="-fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer"

cut_desktop() { # $1 source Desktop.h, $2 dest dir
  mkdir -p "$2"
  fnf 'static inline BOOL DMDesktopRectFinite(' "$1" > "$2/dpf-guards.inc"
  fnf 'static inline BOOL DMDesktopFrameOK(' "$1" >> "$2/dpf-guards.inc"
  fnf 'static inline CGRect DMDesktopUntransformedFrameInSuperview(' "$1" > "$2/dpf-page.inc"
  fnf 'static CGRect DMDesktopPageFrameIn(' "$1" >> "$2/dpf-page.inc"
  fnf '- (void)setFrame:(CGRect)frame {' "$1" > "$2/dpf-follow.inc"
  fnf '- (void)dm_followPage {' "$1" >> "$2/dpf-follow.inc"
}

cut_desktop "$D" "$W/real"
for f in dpf-guards.inc dpf-page.inc dpf-follow.inc; do
  [ -s "$W/real/$f" ] || { echo "FAIL  missing cut section $f from $D"; exit 1; }
done

echo "== 1. Native macOS QuartzCore + AddressSanitizer / UBSan =="
if xcrun clang -O1 -g $SAN -fobjc-arc -Wall -Werror -Wno-unused-function -I"$W/real" \
     -framework Foundation -framework QuartzCore -framework CoreGraphics \
     -o "$W/tdpf-asan" test-desktoppageframe.m 2> "$W/cc-asan.txt"; then
  "$W/tdpf-asan" || fails=1
else
  head -20 "$W/cc-asan.txt"
  echo "FAIL  test-desktoppageframe.m (ASan) did not build"
  fails=1
fi

echo "== 2. Mac Catalyst UIKit (real UIView + UIScrollView + autoresizing subviews) =="
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
if [ ! -d "$FW/UIKit.framework" ]; then
  echo "FAIL  no Mac Catalyst UIKit in $SDK"; fails=1
else
  if xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" \
       -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Werror -Wno-unused-function -I"$W/real" \
       -framework UIKit -framework QuartzCore -framework CoreGraphics \
       -o "$W/tdpf-ui" test-desktoppageframe-ui.m 2> "$W/cc-ui.txt"; then
    "$W/tdpf-ui" || fails=1
  else
    head -20 "$W/cc-ui.txt"
    echo "FAIL  test-desktoppageframe-ui.m did not build"
    fails=1
  fi
fi

echo "== 3. Site checks in statusbar/Desktop.h =="
PF=$(fnf 'static CGRect DMDesktopPageFrameIn(' "$D")
PS=$(fnf '- (BOOL)dm_pageShowing {' "$D")
check "DMDesktopPageFrameIn never reads list.frame or calls convertRect:" \
  "! printf '%s\n' \"\$PF\" | grep -qE '(\.frame\b|convertRect:)'"
check "dm_pageShowing never calls convertRect: on a potentially transformed list" \
  "! printf '%s\n' \"\$PS\" | grep -q 'convertRect:'"
UNSAFE_FRAMES=$( { if grep -q '^// ==== Desktop (' "$D"; then awk '/^\/\/ ==== Desktop \(/,/^\/\/ ==== end Desktop ====/' "$D"; else cat "$D"; fi; } | grep -n '\.frame = ' | grep -v 'DMDesktopFrameOK' )
check "every computed .frame = assignment in Desktop.h is guarded by DMDesktopFrameOK" \
  "[ -z \"\$UNSAFE_FRAMES\" ]" || printf '%s\n' "$UNSAFE_FRAMES"

if [ -z "${MSB_SKIP_MTF:-}" ]; then
  echo "== 4. Made-to-fail copies (old 1.8.9.5 code + broken guards must FAIL under ASan) =="
  run_mtf() { # $1 label, $2 dir with mutated inc files
    if ! xcrun clang -O1 -g $SAN -fobjc-arc -Wall -Wno-unused-function -I"$2" \
         -framework Foundation -framework QuartzCore -framework CoreGraphics \
         -o "$2/mtf" test-desktoppageframe.m 2> "$2/cc.txt"; then
      head -10 "$2/cc.txt"
      echo "FAIL  made-to-fail copy did not compile: $1"; fails=1
    elif "$2/mtf" >/dev/null 2>&1; then
      echo "FAIL  made-to-fail copy unexpectedly passed: $1"; fails=1
    else
      echo "PASS  made-to-fail copy compiled and failed as expected: $1"
    fi
  }

  # MTF 1: exact 1.8.9.5 DMDesktopPageFrameIn (list.frame + convertRect:fromView:)
  mkdir -p "$W/mtf1"; cp "$W/real/"*.inc "$W/mtf1/"
  cat > "$W/mtf1/dpf-page.inc" <<'EOF'
static CGRect DMDesktopPageFrameIn(UIView *list) {
    UIView *scroll = list.superview;
    CGFloat pw = scroll.bounds.size.width;
    if (!list || ![scroll isKindOfClass:[UIScrollView class]] || pw < 100.0) return list.bounds;
    CGRect page = CGRectMake(round(list.frame.origin.x / pw) * pw, list.frame.origin.y, pw, list.frame.size.height);
    return CGRectEqualToRect(page, list.frame) ? list.bounds : [list convertRect:page fromView:scroll];
}
EOF
  # Also drop DMDesktopFrameOK in dm_followPage as 1.8.9.5 had it
  fnf '- (void)setFrame:(CGRect)frame {' "$D" > "$W/mtf1/dpf-follow.inc"
  cat >> "$W/mtf1/dpf-follow.inc" <<'EOF'
- (void)dm_followPage { if (_list && self.superview == _list) { CGRect f = DMDesktopPageFrameIn(_list); if (!CGRectEqualToRect(self.frame, f)) self.frame = f; } }
EOF
  run_mtf "1.8.9.5 pre-fix DMDesktopPageFrameIn + unguarded dm_followPage" "$W/mtf1"

  # MTF 2: side-Dock offset dropped (returns list.bounds unconditionally)
  mkdir -p "$W/mtf2"; cp "$W/real/"*.inc "$W/mtf2/"
  fnf 'static inline CGRect DMDesktopUntransformedFrameInSuperview(' "$D" > "$W/mtf2/dpf-page.inc"
  cat >> "$W/mtf2/dpf-page.inc" <<'EOF'
static CGRect DMDesktopPageFrameIn(UIView *list) { return list ? list.bounds : CGRectZero; }
EOF
  run_mtf "side-Dock offset (ebc29b27) dropped" "$W/mtf2"

  # MTF 3: CGRectInfinite / DBL_MAX allowed through DMDesktopRectFinite
  mkdir -p "$W/mtf3"; cp "$W/real/"*.inc "$W/mtf3/"
  sed 's/!CGRectIsInfinite(r)/1/g; s/<= 1e6/<= 1e309/g' "$W/real/dpf-guards.inc" > "$W/mtf3/dpf-guards.inc"
  run_mtf "CGRectInfinite (DBL_MAX) allowed through DMDesktopRectFinite" "$W/mtf3"

  # MTF 4: empty rect allowed through -setFrame: / DMDesktopFrameOK
  mkdir -p "$W/mtf4"; cp "$W/real/"*.inc "$W/mtf4/"
  sed 's/!CGRectIsEmpty(r) && r.size.width > 0.0 && r.size.height > 0.0/1/g' "$W/real/dpf-guards.inc" > "$W/mtf4/dpf-guards.inc"
  run_mtf "empty rect allowed through DMDesktopFrameOK" "$W/mtf4"
fi

[ $fails = 0 ] && echo "test-desktoppageframe: ALL PASSED" || echo "test-desktoppageframe: FAILED"
exit $fails
