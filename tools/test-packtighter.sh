#!/bin/bash
# FEATURE: release
# test-packtighter.sh -- the release package is packed tighter (tools/pack-tighter.py, 1.9.5.3) and is the same package: every file, right, owner and
# time in it, the control part and the order of its members; the web app template's words are text and say the same, read by Apple's own plutil. A small
# package made here, then all the words of the pinned app layer. Read back by the tool, by tar and by ar. Then altered copies.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-tighter.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
cat > "$W/make.py" <<'PY'
# make.py <out.deb> <lzma|xz>: arm64-like code (words of four bytes that share their high ones), a text, a folder, a link; packed as the package builders do
import io, lzma, plistlib, random, struct, sys, tarfile
ODD = {"a \"quoted\" one": "C:\\folder\\", "two\nlines\r\tand a tab": "%1$@ of %2$lu", "\u0130stanbul \U0001f309 \u00e7": "\u011f\u2028\u00e9", "bell\x07": "\x7f", "": "", "/* no comment */": "// = ;", "\\n is no line": "\\U0041"}
ODD.update({"key %d" % i: "word %d of the template" % i for i in range(60)}); T = "./var/jb/usr/lib/MacStatusBarAndDock/WebApps/Template.app/"; bp = lambda t: plistlib.dumps(t, fmt=plistlib.FMT_BINARY)
r = random.Random(1953); base = [r.getrandbits(32) for _ in range(300)]
code = b"".join(struct.pack("<I", r.choice(base) ^ (r.getrandbits(9) << 5)) for _ in range(120000))
b = io.BytesIO(); t = tarfile.open(fileobj=b, mode="w", format=tarfile.GNU_FORMAT)
def add(name, data=None, kind=tarfile.REGTYPE, link="", mode=0o644):
    i = tarfile.TarInfo(name); i.type = kind; i.linkname = link; i.mode = mode; i.mtime = 1766660000; i.uname = "root"; i.gname = "wheel"; i.size = len(data or b""); t.addfile(i, io.BytesIO(data) if data else None)
add("./var", kind=tarfile.DIRTYPE, mode=0o755); add("./var/code", code, mode=0o755); add("./var/words.txt", b"a word and another one\n" * 400); add("./var/link", kind=tarfile.SYMTYPE, link="code")
add(T + "tr.lproj/Localizable.strings", bp(ODD), mode=0o600); add(T + "PlugIns/Reynard Helper.appex/a folder with a long name so that the head of this file is not alone/en.lproj/Localizable.strings", bp(ODD))
add(T + "en.lproj/Deep.strings", bp({"a": {"b": "c"}})); add(T + "en.lproj/Info.plist", bp(ODD)); add("./var/jb/usr/lib/ours.strings", bp(ODD)); t.close()
data = lzma.compress(b.getvalue(), format=lzma.FORMAT_ALONE, preset=9) if sys.argv[2] == "lzma" else lzma.compress(b.getvalue(), preset=9)
out = b"!<arch>\n"
for n, d in (("debian-binary", b"2.0\n"), ("control.tar.gz", b"\x1f\x8b control, odd"), ("data.tar." + sys.argv[2], data)): out += ("%-16s%-12d%-6d%-6d%-8s%-10d`\n" % (n, 1766660000, 0, 0, "100644", len(d))).encode() + d + b"\n" * (len(d) % 2)
open(sys.argv[1], "wb").write(out)
PY
rows() {   # $1 the tool, $2 a folder; prints its own FAIL lines when LOUD
  local T=$1 d=$2 bad=0; mkdir -p "$d"
  say() { if eval "$2"; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  python3 -I "$W/make.py" "$d/a.deb" lzma; cp "$d/a.deb" "$d/was.deb"; chmod 640 "$d/a.deb"
  python3 -I "$T" "$d/a.deb" > "$d/out" 2>&1; local rc=$?
  say "it says how much smaller, and is" "[ $rc = 0 ] && grep -qE '^PACKED: [0-9]+ bytes, [0-9]+ less \(2 files of words as text\)$' '$d/out' && [ \$(stat -f %z '$d/a.deb') -lt \$(stat -f %z '$d/was.deb') ]"
  mkdir -p "$d/x" "$d/y"; (cd "$d/x" && ar x ../a.deb) 2>/dev/null; (cd "$d/y" && ar x ../was.deb) 2>/dev/null
  say "ar takes it apart: the same members in the same order, the first two as they were" "[ \"\$(ar t '$d/a.deb')\" = \"\$(ar t '$d/was.deb')\" ] && cmp -s '$d/x/debian-binary' '$d/y/debian-binary' && cmp -s '$d/x/control.tar.gz' '$d/y/control.tar.gz'"
  mkdir -p "$d/new" "$d/old"; tar -xpf "$d/x/data.tar.lzma" -C "$d/new" 2> "$d/tar.err"; tar -xpf "$d/y/data.tar.lzma" -C "$d/old"
  (cd "$d/new" && find . -type f -o -type l | sort | while IFS= read -r f; do stat -f '%N %Sp %m' "$f"; done) > "$d/new.lst"; (cd "$d/old" && find . -type f -o -type l | sort | while IFS= read -r f; do stat -f '%N %Sp %m' "$f"; done) > "$d/old.lst"
  say "tar unpacks it by itself: the same files, rights and times" "[ ! -s '$d/tar.err' ] && cmp -s '$d/new.lst' '$d/old.lst' && grep -q 'var/code' '$d/new.lst'"
  (cd "$d" && diff -rq old new) > "$d/diff"
  say "every file is the same, byte for byte, but the template's two tables of words" "[ \$(grep -c . '$d/diff') = 2 ] && ! grep -v 'Template.app/.*Localizable.strings differ\$' '$d/diff'"
  for f in "$d"/new/var/jb/usr/lib/MacStatusBarAndDock/WebApps/Template.app/tr.lproj/Localizable.strings; do tr -d '\000' < "$f" | cmp -s - "$f" && [ "$(tail -c 2 "$f")" = ";" ]; done; local r2=$?
  say "... nothing stands behind their last line" "[ $r2 = 0 ]"
  grep -l '' "$d/new"/var/jb/usr/lib/MacStatusBarAndDock/WebApps/Template.app/tr.lproj/Localizable.strings | while IFS= read -r f; do head -c 1 "$f"; plutil -convert binary1 "$f" > /dev/null && python3 -I -c 'import plistlib, sys; a, b = (plistlib.load(open(p, "rb")) for p in sys.argv[1:]); print("", a == b, len(a))' "$f" "$d/old/${f#"$d/new/"}"; done > "$d/word"
  say "... they are text, and Apple's own reader finds the same words: quotes, backslashes, lines, emoji, control letters" "[ \"\$(cat '$d/word')\" = '\" True 67' ]"
  say "its rights stay, nothing is left beside it" "[ \"\$(stat -f %Lp '$d/a.deb')\" = 640 ] && [ ! -e '$d/a.deb.tighter' ]"
  cp "$d/a.deb" "$d/b.deb"; python3 -I "$T" "$d/b.deb" > "$d/out2" 2>&1
  say "a second time: as it was" "grep -q '^PACKED: as it was (no smaller)' '$d/out2' && cmp -s '$d/a.deb' '$d/b.deb'"
  python3 -I "$W/make.py" "$d/c.deb" xz; cp "$d/c.deb" "$d/c0.deb"; python3 -I "$T" "$d/c.deb" > "$d/out3" 2>&1
  say "a package of another kind is left alone" "grep -q '^PACKED: as it was (no data.tar.lzma' '$d/out3' && cmp -s '$d/c.deb' '$d/c0.deb'"
  head -c 3000 "$d/was.deb" > "$d/cut.deb"; cp "$d/cut.deb" "$d/cut0.deb"; python3 -I "$T" "$d/cut.deb" > "$d/out4" 2>&1; local r4=$?
  say "one that is cut off: an error, and untouched" "[ $r4 = 1 ] && cmp -s '$d/cut.deb' '$d/cut0.deb'"
  return $bad
}
LOUD=1 rows ./pack-tighter.py "$W/real" || fails=1
M=../Makefile
cat > "$W/all.py" <<'PY'
# all.py <pack-tighter.py> <the app layer's zip> <folder>: every .strings of it as the tool writes it, for plutil; then compared (a second run with "back")
import importlib.util, os, plistlib, sys, zipfile
sys.dont_write_bytecode = True; s = importlib.util.spec_from_file_location("t", sys.argv[1]); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
z = zipfile.ZipFile(sys.argv[2]); names = sorted(n for n in z.namelist() if n.endswith(".strings") and n.startswith("Reynard.app/") and "/Frameworks/" not in n); d = sys.argv[3]; big = small = 0
if len(sys.argv) == 4:
    os.makedirs(d)
    for i, n in enumerate(names): open("%s/%d.strings" % (d, i), "wb").write(m.as_text(z.read(n)))
else:
    wrong = [n for i, n in enumerate(names) if plistlib.load(open("%s/%d.strings" % (d, i), "rb")) != plistlib.loads(z.read(n))]
    print("%d files, %d with another word %s" % (len(names), len(wrong), wrong[:1])); sys.exit(bool(wrong) or len(names) < 300)
PY
Z=../webapps/applayer/$(sed -n 's/^APPLAYER_ZIP=//p' ../webapps/applayer/applayer.lock)
python3 -I "$W/all.py" ./pack-tighter.py "$Z" "$W/all" && plutil -convert binary1 "$W/all"/*.strings > /dev/null; a=$(python3 -I "$W/all.py" ./pack-tighter.py "$Z" "$W/all" back); r=$?
check "all the words of the pinned app layer, as text and read by plutil: $a" "[ $r = 0 ]"
check "a release build packs its package so, a debug build does not; a tool that fails stops the build" \
  "awk '/^ifeq \\(\\\$\\(findstring DEBUG,\\\$\\(_THEOS_ON_SCHEMA\\)\\),\\)\$/{a=NR} /^after-package::\$/{if (a == NR - 1) b=NR} /python3 -I tools\\/pack-tighter.py \"\\\$\\(_THEOS_DEB_PACKAGE_FILENAME\\)\"/{if (b == NR - 1) print \"ok\"}' $M | grep -q ok"
echo "== altered copies"; k=0
mtf() { k=$((k + 1)); perl -0pe "$2" pack-tighter.py > "$W/m$k.py"; cmp -s "$W/m$k.py" pack-tighter.py && { echo "FAIL  altered copy ($1): nothing changed"; fails=1; return; }
  if LOUD= rows "$W/m$k.py" "$W/m$k" > /dev/null 2>&1; then echo "FAIL  altered copy ($1): not caught"; fails=1; else echo "PASS  altered copy: $1"; fi; }
mtf "the settings as they were" 's/"lc": 0, "lp": 2/"lc": 3, "lp": 0/'
mtf "a file's end lost on the way" 's/new = lzma\.compress\(text,/new = lzma.compress(text[:300000],/; s/if not right or/if/'
mtf "a quote in a word ends it" 's/, \x27"\x27: \x27\\\\"\x27//; s/if from_text\(new\) != plistlib\.loads\(old\):/if False:/; s/if not right or/if/'
mtf "the size of a file in its old head" 's/        head\[124:136\] = [^\n]*\n//; s/if not right or/if/'
mtf "every .strings of the package" 's/Template\\\.app\/\(\?:\.\*\/\)\?//; s/MacStatusBarAndDock\/WebApps\//.*/'
mtf "the size in the head not written" 's/parts\[i\]\[0\]\[:48\] \+ b"%-10d" % len\(new\) \+ b"`\\n"/parts[i][0]/'
mtf "no filling byte after an odd member" 's/ \+ b"\\n" \* \(len\(d\) % 2\)//'
mtf "a cut package taken" 's/raise ValueError\("a member is cut off"\)/pass/'
mtf "written over it although it is no smaller" 's/ or len\(new\) >= len\(parts\[i\]\[1\]\)//'
[ $fails = 0 ] && echo "test-packtighter: all pass" || { echo "test-packtighter: FAILED"; exit 1; }
