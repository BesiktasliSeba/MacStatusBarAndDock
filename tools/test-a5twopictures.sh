#!/bin/bash
# test-a5twopictures.sh: while the corner of an Aerial 5 window is dragged, EVERY picture of the app in it fills the window (1.9.5.2; iPad Pro,
# 17.5.1, films of 25 Dec 2026: a window that came out of full screen or back after a respring holds two scene host views of the app, and only the
# lower one was scaled: the app stood in the window twice, or its side was cut off) -- see test-a5twopictures.m. The real code is cut out of
# statusbar/MSBDLegacyEngines.x (A5P_X: another copy, e.g. 1.9.5.1's, which must fail) and run on this Mac (Mac Catalyst), release and DEBUG; then
# made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
X=${A5P_X:-../statusbar/MSBDLegacyEngines.x}
span() {   # $1 file, $2 first line, $3 the first line of the function that ends it: from $2 to the end of that function
  awk -v s="$2" -v e="$3" '!f && index($0, s) == 1 { f = 1 } f && !g && index($0, e) == 1 { g = 1 } f { print } g { t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
build() {   # $1 the source, $2 dir, $3 DEBUG
  local inner; mkdir -p "$2"; inner=$(grep -lE '^static UIView \*DMStageInnerView\(UIView \*stage\) \{' "$1" ../statusbar/*.x ../statusbar/*.h 2>/dev/null | head -1)
  { span "$inner" 'static UIView *DMStageInnerView(UIView *stage) {' 'static UIView *DMStageInnerView(UIView *stage) {'
    span "$1" 'static const void *kA5PicSizeKey = &kA5PicSizeKey;' 'static void DMA5PictureEnd(UIView *stage) {' | sed 's/((CGRect (\*)(id, SEL))objc_msgSend)/((CGRect (*)(id, SEL))T_RECT_SEND)/'; } > "$2/one.inc"
  grep -q '^static void DMA5PictureEnd' "$2/one.inc" && grep -q 'DMStageInnerView(UIView \*stage) {' "$2/one.inc" || { echo "FAIL  the code was not found in $1"; return 99; }
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable \
    -Werror=implicit-function-declaration -I"$2" -DDEBUG=$3 -framework UIKit -framework QuartzCore -framework CoreGraphics -o "$2/t-$3" test-a5twopictures.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the real code did not build (DEBUG=$3)"; return 99; }
}
rc=0
for d in 0 1; do
  build "$X" "$W/real" $d || { rc=1; continue; }
  echo "-- $([ $d = 1 ] && echo DEBUG || echo release)"; "$W/real/t-$d" 2>/dev/null; r=$?; [ $r = 0 ] || rc=1; [ $r -ge 128 ] && echo "FAIL  ended by signal $((r - 128))"
done
if [ -z "$A5P_X" ]; then
  echo "-- made-to-fail copies (each must fail)"; k=0
  mtf() {   # $1 what, $2 perl expression
    local c n; k=$((k + 1)); mkdir -p "$W/m$k"; c="$W/m$k/x.x"; perl -0777 -pe "$2" "$X" > "$c"
    cmp -s "$c" "$X" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    build "$c" "$W/m$k" 0 > "$W/m$k/log" || { cat "$W/m$k/log"; rc=1; return; }
    n=$("$W/m$k/t-0" 2>/dev/null | grep '^FAIL' | sed -E 's/^FAIL  (T[0-9]+).*/\1/' | sort -u | tr '\n' ' ')
    if [ -n "$n" ]; then echo "PASS  caught: $1 ($n)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  mtf "only the lower picture is scaled (as in 1.9.5.1)" 's/for \(UIView \*v in DMA5PictureViews\(stage\)\) DMA5FitOnePicture\(stage, v\);/UIView *v = DMA5PictureView(stage); if (v) DMA5FitOnePicture(stage, v);/'
  mtf "the own transform noted once for the window, not for each picture" 's/objc_getAssociatedObject\(pic, kA5PicBaseKey\)/objc_getAssociatedObject(stage, kA5PicBaseKey)/; s/objc_setAssociatedObject\(pic, kA5PicBaseKey, base,/objc_setAssociatedObject(stage, kA5PicBaseKey, base,/'
  mtf "a picture hung in during the drag is left alone" 's/if \(!base && pv\) \{/if (0 \&\& !base \&\& pv) {/'
  mtf "nothing given back at the lift" 's/(    objc_setAssociatedObject\(stage, kA5PicSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC\);\n)    DMA5FitPicture\(stage\);/$1/'
  mtf "somebody else's transform taken away" 's/        if \(!mine \|\| !CATransform3DEqualToTransform\(pic\.layer\.sublayerTransform, mine\.CATransform3DValue\)\) return;/        if (!mine) return;/'
fi
[ $rc = 0 ] && echo "test-a5twopictures: all pass" || echo "test-a5twopictures: FAILED"
exit $rc
