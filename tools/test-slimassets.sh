#!/bin/bash
# FEATURE: webapps
# test-slimassets.sh -- 1.9.2 (429): the web app template's asset catalog as the package has it (webapps/applayer/slim-assets.py, unused-assets.txt,
# tools/stage-webapps.py).
# 1. The staged Assets.car against the pinned app layer's: only the names of the list are gone, every other picture is the same (test-slimassets.py,
#    a reader of its own; since 1.9.5.3 those at 3x too, which only iPhones draw) and draws the same at 1x and 2x, pixel for pixel, through the Mac's
#    own reader (test-slimassets.m; where there is one).
# 2. What must stop the build: a list checked at another app layer's commit, a name the catalog lacks, no list; and the re-pin check of the list
#    against a source tree.
# 3. Made-to-fail copies of slim-assets.py: each must be caught by 1.
set -u
cd "$(dirname "$0")" || exit 1
grep -q '^#define MSBD_WEBAPPS_SHIPPED 1' ../common/WebAppsRule.h || { echo "SKIP  Web Apps is held in this tree (no share in the package)"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-slim.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; fails=1; }
A=../webapps/applayer
mkdir -p "$W/al" "$W/cookies"; cp -R "$A/." "$W/al/"; cp ../webapps/cookies/* "$W/cookies/"
stage() { rm -rf "${W:?}/out"; python3 -I stage-webapps.py "$W/al" "$W/out" > "$W/stage.log" 2>&1; }
ZIP="$A/$(sed -n 's/^APPLAYER_ZIP=//p' $A/applayer.lock)"
unzip -p "$ZIP" Reynard.app/Assets.car > "$W/old.car"
grep -v -E '^(#|CHECKED_COMMIT=|$)' $A/unused-assets.txt | awk '{print $1}' > "$W/names"

# ---- 1.
if stage && [ -s "$W/out/Template.app/Assets.car" ]; then pass "the share stages ($(sed -n 1p "$W/stage.log"))"; else fail "the staging: $(tail -1 "$W/stage.log")"; fi
cp "$W/out/Template.app/Assets.car" "$W/new.car"
python3 -I test-slimassets.py "$W/old.car" "$W/new.car" "$W/names" || fails=1
if xcrun -sdk macosx clang -fobjc-arc -Wall -Werror -framework Foundation -framework CoreGraphics -o "$W/cui" test-slimassets.m 2> "$W/cc.log"; then
  "$W/cui" "$W/old.car" "$W/new.car" "$W/names" || fails=1
else fail "test-slimassets.m does not compile: $(head -3 "$W/cc.log")"; fi
o=$(stat -f %z "$W/old.car"); n=$(stat -f %z "$W/new.car")
if [ "$n" -lt $((o * 7 / 10)) ]; then pass "$o -> $n bytes"; else fail "the catalog is hardly smaller ($o -> $n)"; fi

# ---- 2.
stops() { if stage; then fail "$1: staged all the same"; elif grep -q "$2" "$W/stage.log"; then pass "$1: refused"; else fail "$1: stopped by something else ($(tail -1 "$W/stage.log"))"; fi; cp "$A/unused-assets.txt" "$W/al/"; }
sed -i '' 's/^CHECKED_COMMIT=.*/CHECKED_COMMIT=0000000000000000000000000000000000000000/' "$W/al/unused-assets.txt"; stops "a list checked at another app layer" "check it again"
echo "reynard.not.there" >> "$W/al/unused-assets.txt"; stops "a name the catalog lacks" "the catalog has no reynard.not.there"
echo "AppIcon" >> "$W/al/unused-assets.txt"; stops "a name twice in the list" "in the list twice"
S="$W/src"; mkdir -p "$S"; for i in $(seq 1 120); do echo "let a = 1" > "$S/F$i.swift"; done
awk '!/^(#|CHECKED_COMMIT=|$)/ {for (i = 2; i <= NF; i++) print $1, $i}' $A/unused-assets.txt | while read -r a f; do echo "UIImage(named: \"$a\")" >> "$S/$f"; done
src() { python3 -I "$A/slim-assets.py" --check-source "$S" "$A/unused-assets.txt"; }
if src > "$W/src.log"; then pass "the re-pin check: a source tree the list fits"; else fail "the re-pin check: $(head -2 "$W/src.log")"; fi
echo 'let x = UIImage(named: "reynard.bolt")' >> "$S/F7.swift"
if src > "$W/src.log"; then fail "the re-pin check: a symbol now in use not seen"; elif grep -q 'reynard.bolt: named by F7.swift' "$W/src.log"; then pass "the re-pin check: a symbol now in use is named"; else fail "the re-pin check: $(cat "$W/src.log")"; fi

# ---- 3.
k=0
mtf() {   # <what> <the problem it must be named as> <perl substitution on slim-assets.py>: runs beside the others, its verdict in $W/m<k>
  k=$((k+1)); local m="$W/m$k.py"
  cp "$A/slim-assets.py" "$m"; perl -0pi -e "$3" "$m"
  ( if cmp -s "$A/slim-assets.py" "$m"; then echo "FAIL  made-to-fail ($1): the copy did not change"
    elif ! python3 -I "$m" "$W/old.car" "$W/m$k.car" "$A/unused-assets.txt" > "$W/m$k.log" 2>&1; then echo "FAIL  made-to-fail ($1): the copy does not run ($(tail -1 "$W/m$k.log"))"
    elif python3 -I test-slimassets.py "$W/old.car" "$W/m$k.car" "$W/names" > "$W/m$k.log" 2>&1; then echo "FAIL  made-to-fail ($1): not caught"
    elif grep -q "$2" "$W/m$k.log"; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): caught as something else ($(head -1 "$W/m$k.log"))"; fi ) > "$W/m$k" 2>&1 &
  [ $((k % 3)) = 0 ] && wait
}
mtf "the leaves' key copies left where they were" "copy of a key is not the key" 's/for j in keep\) \+ bytes\(4\) \+ b"".join\(copies\[j\] for j in keep\)/for j in keep) + bytes(4 + 8 * (len(es) - len(keep))) + b"".join(copies)/'
mtf "the highest block number as the number of blocks" "header or index" 's/self.version, self.top, ioff, len\(index\)/self.version, sum(1 for e in idx if e[1]), ioff, len(index)/'
mtf "the header's number of pictures left as it was" "header says" 's/h, 16\)\[0\] - gone - scales\)/h, 16)[0] - scales)/'
mtf "a symbol's compressed mark left on" "with its SVG plain" 's/struct.pack\("<4sII", b"DWAR", 0, len\(svg\)\)/struct.pack("<4sII", b"DWAR", 1, len(svg))/'
mtf "a symbol's text cut by one byte" "not what the system decodes" 's/struct.pack\("<I", 12 \+ len\(svg\)\)/struct.pack("<I", 11 + len(svg))/; s/len\(svg\)\) \+ svg/len(svg) - 1) + svg[:-1]/'
mtf "one more name gone than the list has" "names are not the old ones" 's/ids = \{facets\[n\]\[1\] for n in unused\}/unused = list(unused) + ["reynard.trash"]; ids = {facets[n][1] for n in unused}/'
# (1.9.5.3, the pictures at 3x)
mtf "the pictures at 1x gone too" "not the old ones in their order" 's/key\[sc\] == 3 and twin/key[sc] != 2 and twin/'
mtf "the pictures at 3x left in" "not the old ones in their order" 's/key\[sc\] == 3 and twin/False and twin/'
mtf "a sheet gone that pictures are cut out of" "not the old ones in their order" 's/if key not in used\}/if key not in used[1:] or key == used[0]}/'
mtf "the bitmap keys still name 3x" "does not say the scales" 's/struct.pack\("<I", after\[k\]\)/struct.pack("<I", before[k])/'
wait
for i in $(seq 1 $k); do cat "$W/m$i"; grep -q '^PASS' "$W/m$i" || fails=1; done
[ $fails = 0 ] && echo "test-slimassets: all checks pass" || { echo "test-slimassets: FAILED"; exit 1; }
