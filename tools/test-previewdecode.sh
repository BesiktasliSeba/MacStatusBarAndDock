#!/bin/bash
# FEATURE: finder-native
# Mac test of 1.8.9.7's Quick Look decode size (common/PreviewDecode.h, test-previewdecode.c): Quick Look's picture is decoded at the pixels its window can show
# (512..2048, never more than the 2048 it always was), and again once the window settles larger -- then the wiring in statusbar/MSBDNativeWindowFinder.m
# (M11, DMQuickLookWindow; statusbar/Finder.h before the Wave 1 move, ported in 1.8.9.7). Made-to-fail copies of the rule and of the wiring: each must fail.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-previewdecode.c
"$W/t"
fails=0
H=../common/PreviewDecode.h
m() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one method / function, from its first line
sites() {   # $1 MSBDNativeWindowFinder.m: prints failed checks, returns their count
  local F=$1 n=0 show want re lay dec
  show=$(m "$F" '- (void)dm_show:(NSString *)path extra:(unsigned)extra {'); want=$(m "$F" '- (double)dm_imageWantPx {'); re=$(m "$F" '- (void)dm_imageRedecode {')
  awk '/^@implementation DMQuickLookWindow /{q=1} q && /^@end/{exit} q' "$F" > "$W/ql.m"   # (M11 holds other classes' layoutSubviews before it)
  lay=$(m "$W/ql.m" '- (void)layoutSubviews {' | sed -n '1,/^}/p'); dec=$(m "$F" 'static UIImage *DMQLDecode(NSString *path, double px) {')
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "M11 decodes no picture at a fixed 2048 any more" "! grep -qF 'kCGImageSourceThumbnailMaxPixelSize: @2048' $F"
  sc "the decode: at the size given, from the picture always, turned as the photo is (its orientation), the source released" \
    "printf '%s\n' \"\$dec\" | grep -qF '(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @(px), (id)kCGImageSourceCreateThumbnailWithTransform: @YES' && printf '%s\n' \"\$dec\" | grep -qF 'if (src) CFRelease(src);' && printf '%s\n' \"\$dec\" | grep -qF 'if (cg) CGImageRelease(cg);'"
  sc "the picture's first decode is at the window's pixels, and is the latest decode" \
    "printf '%s\n' \"\$show\" | grep -qF 'double px = [self dm_imageWantPx]; unsigned gen = ++_imgGen; _imgPx = px;' && printf '%s\n' \"\$show\" | grep -qF 'UIImage *img = DMQLDecode(path, px);'"
  sc "  ... still on a background queue (never on SpringBoard's main thread)" \
    "printf '%s\n' \"\$show\" | grep -B2 -F 'UIImage *img = DMQLDecode(path, px);' | grep -qF 'dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{'"
  sc "  ... a later decode of a larger window wins over it; a picture ImageIO can't read still goes to Quick Look's viewer" \
    "printf '%s\n' \"\$show\" | grep -qF 'if (w && w->_imgGen != gen && img) return;' && printf '%s\n' \"\$show\" | grep -qF 'dm_show:path extra:MSBD_PVF_UNREADABLE]'"
  sc "  ... what it stands for is kept (a photo smaller than asked: never again), then the layout looks again" \
    "printf '%s\n' \"\$show\" | grep -qF 'w->_imgPx = MSBDPreviewDecodedPx(px, MAX(img.size.width * img.scale, img.size.height * img.scale)); [w setNeedsLayout];'"
  sc "the pixels wanted: the content's longer side at its own screen's scale, through the shared rule" \
    "printf '%s\n' \"\$want\" | grep -qF 'CGSize b = self.contentView.bounds.size;' && printf '%s\n' \"\$want\" | grep -qF 'UIScreen *sc = self.window.screen ?: [UIScreen mainScreen];' && printf '%s\n' \"\$want\" | grep -qF 'return MSBDPreviewDecodePx(b.width, b.height, sc.scale);'"
  sc "grown: decoded again once the resize settles (0.25 s after the last layout), never for each frame of the drag" \
    "printf '%s\n' \"\$lay\" | grep -qF 'if (_shown == MSBD_PV_IMAGE && MSBDPreviewRedecode(_imgPx, [self dm_imageWantPx])) {' && printf '%s\n' \"\$lay\" | grep -qF '[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(dm_imageRedecode) object:nil];' && printf '%s\n' \"\$lay\" | grep -qF '[self performSelector:@selector(dm_imageRedecode) withObject:nil afterDelay:0.25];'"
  sc "  ... the re-decode: only a picture still shown, only when it is still wanted, the latest wins, off the main thread" \
    "printf '%s\n' \"\$re\" | grep -qF 'if (_shown != MSBD_PV_IMAGE || ![iv isKindOfClass:[UIImageView class]] || !MSBDPreviewRedecode(_imgPx, want)) return;' && printf '%s\n' \"\$re\" | grep -qF 'unsigned gen = ++_imgGen; _imgPx = want;' && printf '%s\n' \"\$re\" | grep -qF 's->_imgGen != gen' && printf '%s\n' \"\$re\" | grep -qF 'dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{'"
  sc "a window closed while its resize settled decodes nothing (it is no longer among the open windows)" "printf '%s\n' \"\$re\" | grep -qF 'if ([DMNativeWindowsEverywhere() indexOfObjectIdenticalTo:self] == NSNotFound) return;'"
  return $n
}
out=$(sites ../statusbar/MSBDNativeWindowFinder.m) && echo "PASS  site checks (MSBDNativeWindowFinder.m)" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {   # $1 name, $2 old, $3 new (MSBDNativeWindowFinder.m)
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4],1))' ../statusbar/MSBDNativeWindowFinder.m "$2" "$W/f.m" "$3" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/f.m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
mut back2048 'kCGImageSourceThumbnailMaxPixelSize: @(px)' 'kCGImageSourceThumbnailMaxPixelSize: @2048'
mut notransform '(id)kCGImageSourceCreateThumbnailWithTransform: @YES}) : NULL;
    UIImage *img = cg' '(id)kCGImageSourceCreateThumbnailWithTransform: @NO}) : NULL;
    UIImage *img = cg'
mut oldwins 'if (w && w->_imgGen != gen && img) return;' ''
mut everyframe '[self performSelector:@selector(dm_imageRedecode) withObject:nil afterDelay:0.25];' '[self dm_imageRedecode];'
mut closeddecodes 'if ([DMNativeWindowsEverywhere() indexOfObjectIdenticalTo:self] == NSNotFound) return;' ''
mut mainscale 'UIScreen *sc = self.window.screen ?: [UIScreen mainScreen];' 'UIScreen *sc = [UIScreen mainScreen];'
mut nogen2 'if (!img || !s || s->_imgGen != gen ||' 'if (!img || !s ||'
mut mainthread 'dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{   // (a thumbnail of at most 2048 px' 'dispatch_async(dispatch_get_main_queue(), ^{   // (a thumbnail of at most 2048 px'
hmut() {   # $1 name, $2 old, $3 new: the rule changed, test-previewdecode.c must fail
  mkdir -p "$W/h/common" "$W/h/tools"; cp test-previewdecode.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/PreviewDecode.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-previewdecode.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut cap4096 '#define kMSBDPreviewDecodeMax 2048.0' '#define kMSBDPreviewDecodeMax 4096.0'
hmut nomin '#define kMSBDPreviewDecodeMin 512.0' '#define kMSBDPreviewDecodeMin 1.0'
hmut shorter 'double m = (w > h ? w : h)' 'double m = (w < h ? w : h)'
hmut noscale '* (scale > 0 ? scale : 1.0);' ';'
hmut floor 'm = ceil(m - 1e-6);' 'm = floor(m);'
hmut zerodecode 'if (!(m > 0)) return kMSBDPreviewDecodeMax;' 'if (!(m > 0)) return kMSBDPreviewDecodeMin;'
hmut againsmall 'gotLongEdge < askedPx - 0.5 ? kMSBDPreviewDecodeMax : askedPx;' 'gotLongEdge < askedPx - 0.5 ? gotLongEdge : askedPx;'
hmut hyst125 'return wantPx > decodedPx + 0.5;' 'return wantPx > decodedPx * 1.25;'
[ $fails = 0 ] && echo "test-previewdecode: all checks pass" || { echo "test-previewdecode: FAILED"; exit 1; }
