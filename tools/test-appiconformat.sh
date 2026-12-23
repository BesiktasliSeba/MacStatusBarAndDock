#!/bin/bash
# Mac test of 1.9.3 E33 (common/AppIconFormat.h, test-appiconformat.c): an app's icon shown at 29 pt or less is asked for at SpringBoard's
# small size (format 0, as Settings' rows), everything larger keeps the Home Screen's (format 2) -- then the wiring: the Live Activity pill and
# card, and the callers shown at 30 pt or more that keep DMAppIcon. Finder's list rows and apps' folders are tools/test-macfolder.sh's (the real
# code run). Made-to-fail copies of the rule and of the wiring: each must fail.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-appiconformat.c
"$W/t"
fails=0
H=../common/AppIconFormat.h
sites() {   # $1 MSBDSystemMenus.m, $2 MSBDForceQuit.x, $3 the rule header: prints failed checks, returns their count
  local L=$1 S=$2 R=$3 n=0
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the pill asks for its icon at its own side (iconW)" "grep -qF 'p.glyph.image = DMLAAppIconSmall(it.bundleID, iconW);' $L"
  sc "the card asks for its icon at its own side (36 pt: the Home Screen's, as before)" "grep -qF 'initWithImage:DMLAAppIconSmall(it.bundleID, icon)];' $L"
  sc "the Live Activity cache keeps each size apart (the pill's small icon never shows on the card)" \
    "grep -qF 'NSString *key = [NSString stringWithFormat:@\"%@|%d\", bid, MSBDAppIconFormatFor(shown)];' $L && grep -qF 'UIImage *img = cache[key];' $L && grep -qF 'cache[key] = img;' $L && ! grep -qF 'cache[bid]' $L"
  sc "the Live Activity icon goes through the shared rule" "grep -qF 'img = MSBDAppIconImage(bid, shown, [UIScreen mainScreen].scale);' $L && grep -qF '#include \"../common/AppIconFormat.h\"' $L"
  sc "DMAppIcon keeps the Home Screen's size for its callers, all shown at 30 pt or more (Force Quit 30, notifications 30, About 72, the switchers' cards up to 96, the strip's cards)" \
    "awk '/^static UIImage \*DMAppIcon\(NSString \*bundleID\) \{/{f=1} f{print} f&&/^}/{exit}' $S | grep -qF '[UIImage class], sel, bundleID, 2, [UIScreen mainScreen].scale);'"
  sc "the small icon is used only when it is at least as wide as shown; otherwise the Home Screen's is asked for" \
    "grep -qF 'if (format != kMSBDAppIconHomeFormat && !(img && MSBDAppIconSmallKept(img.size.width, shownPt)))' $R && grep -qF 'img = ask([UIImage class], sel, bundleID, kMSBDAppIconHomeFormat, scale);' $R"
  return $n
}
out=$(sites ../statusbar/MSBDSystemMenus.m ../statusbar/MSBDForceQuit.x $H) && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {   # $1 name, $2 which (la|sb|rule), $3 old, $4 new
  local L=../statusbar/MSBDSystemMenus.m S=../statusbar/MSBDForceQuit.x R=$H src dst
  case $2 in la) src=$L; dst=$W/la.h; L=$dst;; sb) src=$S; dst=$W/sb.x; S=$dst;; rule) src=$H; dst=$W/rule.h; R=$dst;; esac
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4],1))' "$src" "$3" "$dst" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$L" "$S" "$R" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
mut cardsmall la 'initWithImage:DMLAAppIconSmall(it.bundleID, icon)];' 'initWithImage:DMLAAppIconSmall(it.bundleID, 13.0)];'
mut pillhome la 'DMLAAppIconSmall(it.bundleID, iconW);' 'DMLAAppIconSmall(it.bundleID, 60.0);'
mut onecache la 'NSString *key = [NSString stringWithFormat:@"%@|%d", bid, MSBDAppIconFormatFor(shown)];' 'NSString *key = bid;'
mut appiconsmall sb '[UIImage class], sel, bundleID, 2, [UIScreen mainScreen].scale);' '[UIImage class], sel, bundleID, 0, [UIScreen mainScreen].scale);'
mut nofallback rule 'if (format != kMSBDAppIconHomeFormat && !(img && MSBDAppIconSmallKept(img.size.width, shownPt)))' 'if (!img)'
hmut() {   # $1 name, $2 old, $3 new: the rule changed, test-appiconformat.c must fail
  mkdir -p "$W/h/common" "$W/h/tools"; cp test-appiconformat.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/AppIconFormat.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-appiconformat.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut lt29 'shownPt <= kMSBDAppIconSmallPt' 'shownPt < kMSBDAppIconSmallPt'
hmut to40 '#define kMSBDAppIconSmallPt 29.0' '#define kMSBDAppIconSmallPt 40.0'
hmut zero '(shownPt > 0 && shownPt <= kMSBDAppIconSmallPt)' '(shownPt <= kMSBDAppIconSmallPt)'
hmut keepnarrow 'return gotPt >= shownPt;' 'return gotPt > 0;'
hmut homeformat '#define kMSBDAppIconHomeFormat 2' '#define kMSBDAppIconHomeFormat 1'
[ $fails = 0 ] && echo "test-appiconformat: all checks pass" || { echo "test-appiconformat: FAILED"; exit 1; }
