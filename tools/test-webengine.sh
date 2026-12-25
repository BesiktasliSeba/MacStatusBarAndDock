#!/bin/bash
# FEATURE: webapps
# Mac test of Web Apps' engine delivery code (1.9.0 WA3, review 270 R1; common/WebEngine.h via test-webengine.m): the zip reader on a small
# made-up engine (stored + deflated entries, modes, an entry outside the engine) and 12 made-to-fail zips (.., absolute, link, CRC, extra file,
# another sha256, a file missing, encrypted, a name twice, cut short, an unknown method, bad deflate data), a link planted at an entry's place;
# the manifest reader; the Mach-O code identity (re-signed copies equal, a code byte changed not, thin + fat); the reuse check on Reynard copies
# (re-signed: reused; a code byte, a .js, a missing file, a link: not); the room rule; the state Settings reads; 334: what SpringBoard does and
# says when a web app ends before a new pin's engine is set up. Then
# made-to-fail copies of the header, each of which the checks must catch. With the pinned official tipa on this Mac (WEBENGINE_TIPA=<its path>)
# the package's engine-<tag>.sha256 / .codeid are made again from it and compared (webengine-gen --check).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -lz"
$CC -o "$W/tweng" test-webengine.m

# ---- the made-up engine: 2 Mach-O (XUL, GeckoView), an Info.plist, a seal, a pref file, a big compressible file
mkdir -p "$W/src/GeckoView.framework/_CodeSignature" "$W/src/GeckoView.framework/Frameworks/defaults/pref" "$W/mach"
printf 'int weng_a(void) { return 41; }\nconst char *weng_s = "code-byte-here";\n' > "$W/a.c"
printf 'int weng_b(int x) { return x * 3; }\n' > "$W/b.c"
clang -dynamiclib -arch arm64 -o "$W/src/XUL" "$W/a.c"
clang -dynamiclib -arch arm64 -o "$W/src/GeckoView.framework/GeckoView" "$W/b.c"
codesign -f -s - -i org.mozilla.xul "$W/src/XUL" 2>/dev/null
codesign -f -s - -i org.mozilla.geckoview "$W/src/GeckoView.framework/GeckoView" 2>/dev/null
python3 -I -c 'import plistlib, sys; plistlib.dump({"CFBundleIdentifier": "org.mozilla.geckoview"}, open(sys.argv[1], "wb"))' "$W/src/GeckoView.framework/Info.plist"   # (macOS 11's plutil has no -create)
printf 'seal-1\n' > "$W/src/GeckoView.framework/_CodeSignature/CodeResources"
printf 'pref("a", 1);\n' > "$W/src/GeckoView.framework/Frameworks/defaults/pref/mobile.js"
python3 -I -c 'import sys; open(sys.argv[1], "w").write("omni " * 200000)' "$W/src/omni.ja"
( cd "$W/src" && find . -type f | sort | while read -r f; do printf '%s  %s\n' "$(shasum -a 256 "$f" | cut -c1-64)" "$f"; done ) > "$W/good.sha256"
printf '%s  ./XUL\n%s  ./GeckoView.framework/GeckoView\n' "$("$W/tweng" codeid "$W/src/XUL")" "$("$W/tweng" codeid "$W/src/GeckoView.framework/GeckoView")" > "$W/good.codeid"

# ---- Mach-O cases: re-signed (a much longer identifier: another signature size), a code byte changed, fat, unsigned
cp "$W/src/XUL" "$W/mach/lib.dylib"
cp "$W/src/XUL" "$W/mach/lib-resigned.dylib"; codesign -f -s - -i com.example.a.much.longer.identifier.than.before.for.a.bigger.signature "$W/mach/lib-resigned.dylib" 2>/dev/null
python3 -I -c 'import sys; b = bytearray(open(sys.argv[1], "rb").read()); i = b.index(b"code-byte-here"); b[i] ^= 1; open(sys.argv[2], "wb").write(b)' "$W/src/XUL" "$W/mach/lib-codebyte.dylib"
codesign -f -s - -i org.mozilla.xul "$W/mach/lib-codebyte.dylib" 2>/dev/null
clang -dynamiclib -arch x86_64 -o "$W/a64.dylib" "$W/a.c"
lipo -create "$W/src/XUL" "$W/a64.dylib" -output "$W/mach/fat.dylib"; codesign -f -s - -i org.mozilla.xul "$W/mach/fat.dylib" 2>/dev/null
cp "$W/mach/fat.dylib" "$W/mach/fat-resigned.dylib"; codesign -f -s - -i com.example.another.identifier.that.is.rather.long "$W/mach/fat-resigned.dylib" 2>/dev/null
clang -dynamiclib -arch x86_64 -Wl,-no_adhoc_codesign -o "$W/mach/unsigned.dylib" "$W/a.c" 2>/dev/null || clang -dynamiclib -arch x86_64 -o "$W/mach/unsigned.dylib" "$W/a.c"
clang -dynamiclib -arch x86_64 -o "$W/mach/lib-other.dylib" "$W/b.c"
# an executable shipped unsigned (the official engine's xpcshell, pingsender, plugin-container, pk12util, certutil), then signed as TrollStore
# signs it on install (one load command more, __LINKEDIT longer); and that signed copy with one code byte changed
printf 'int main(void) { return 7; }\nconst char *mark = "exe-code-byte";\n' > "$W/e.c"
clang -arch x86_64 -Wl,-no_adhoc_codesign -o "$W/mach/exe-unsigned" "$W/e.c"
cp "$W/mach/exe-unsigned" "$W/mach/exe-signed"; codesign -f -s - -i org.mozilla.xpcshell.after.trollstore "$W/mach/exe-signed" 2>/dev/null
python3 -I -c 'import sys; b = bytearray(open(sys.argv[1], "rb").read()); i = b.index(b"exe-code-byte"); b[i] ^= 1; open(sys.argv[2], "wb").write(b)' "$W/mach/exe-unsigned" "$W/mach/exe-codebyte"
codesign -f -s - -i org.mozilla.xpcshell.after.trollstore "$W/mach/exe-codebyte" 2>/dev/null
python3 -I -c 'import struct, sys
def n(p):
    b = open(p, "rb").read(); k, at = struct.unpack("<I", b[16:20])[0], 32; cs = []
    for _ in range(k): c, z = struct.unpack("<II", b[at:at + 8]); cs.append(c); at += z
    return k, 0x1d in cs, cs[-1] == 0x1d
u, s = n(sys.argv[1]), n(sys.argv[2])
sys.exit(0 if not u[1] and s[1] and s[2] and s[0] == u[0] + 1 else 1)' "$W/mach/exe-unsigned" "$W/mach/exe-signed" || { echo "FAIL  the unsigned / signed executables are not as TrollStore leaves them"; exit 1; }

# ---- Reynard copies: as TrollStore leaves them (Mach-O re-signed), and with one thing changed each
mkreynard() { mkdir -p "$W/$1"; cp -R "$W/src" "$W/$1/Frameworks"; codesign -f -s - -i com.minh-ton.Reynard.long.identifier.after.trollstore "$W/$1/Frameworks/XUL" 2>/dev/null; codesign -f -s - -i com.minh-ton.Reynard.long.identifier.after.trollstore "$W/$1/Frameworks/GeckoView.framework/GeckoView" 2>/dev/null; }
for r in reynard reynard-codebyte reynard-js reynard-missing reynard-seal reynard-link; do mkreynard $r; done
cp "$W/mach/lib-codebyte.dylib" "$W/reynard-codebyte/Frameworks/XUL"
printf 'pref("a", 2);\n' > "$W/reynard-js/Frameworks/GeckoView.framework/Frameworks/defaults/pref/mobile.js"
rm "$W/reynard-missing/Frameworks/omni.ja"
printf 'seal-2\n' > "$W/reynard-seal/Frameworks/GeckoView.framework/_CodeSignature/CodeResources"
mv "$W/reynard-link/Frameworks/XUL" "$W/reynard-link/XUL.real"; ln -s "$W/reynard-link/XUL.real" "$W/reynard-link/Frameworks/XUL"

# ---- the zips
python3 -I - "$W" <<'EOF'
import os, sys, zipfile, zlib, struct
W = sys.argv[1]; P = "Payload/Reynard.app/Frameworks/"
files = []
for d, _, fs in os.walk(W + "/src"):
    for f in sorted(fs):
        full = os.path.join(d, f); files.append((os.path.relpath(full, W + "/src"), open(full, "rb").read(), os.access(full, os.X_OK)))
files.sort()
def info(name, mode, method=zipfile.ZIP_DEFLATED):
    zi = zipfile.ZipInfo(name, (2026, 12, 15, 0, 0, 0)); zi.create_system = 3; zi.external_attr = mode << 16; zi.compress_type = method; return zi
def make(out, extra=(), drop=None, change=None, stored=False, method=None):
    with zipfile.ZipFile(os.path.join(W, out), "w") as z:
        z.writestr(info("Payload/", 0o40755, zipfile.ZIP_STORED), b"")
        z.writestr(info("Payload/Reynard.app/Other.txt", 0o100644), b"outside the engine")
        z.writestr(info(P, 0o40755, zipfile.ZIP_STORED), b"")
        for i, (rel, data, x) in enumerate(files):
            if rel == drop: continue
            if change and rel == change: data = data + b"!"
            m = method if method is not None else (zipfile.ZIP_STORED if (stored or i % 2) else zipfile.ZIP_DEFLATED)
            z.writestr(info(P + rel, 0o100755 if x else 0o100644, m), data)
        for name, data, mode in extra:
            z.writestr(info(name, mode, zipfile.ZIP_STORED), data)
make("good.zip")
make("bad-dotdot.zip", extra=[(P + "../../../evil", b"x", 0o100644)])
make("bad-abs.zip", extra=[(P + "/tmp/weng-evil", b"x", 0o100644)])
make("bad-link.zip", extra=[(P + "aaa-link", b"/etc/passwd", 0o120777)])
make("bad-extra.zip", extra=[(P + "zzz-extra.js", b"x", 0o100644)])
make("bad-sha.zip", change="omni.ja")
make("bad-missing.zip", drop="omni.ja")
import warnings; warnings.simplefilter("ignore")
make("bad-twice.zip", extra=[(P + "XUL", files[[f[0] for f in files].index("XUL")][1], 0o100755)])
make("bad-method.zip", method=zipfile.ZIP_BZIP2)
# CRC: one byte of a stored entry's data changed (the headers still name the old CRC)
make("bad-crc.zip", stored=True)
b = bytearray(open(os.path.join(W, "bad-crc.zip"), "rb").read()); i = b.index(b"pref(\"a\", 1)"); b[i + 10] ^= 1
open(os.path.join(W, "bad-crc.zip"), "wb").write(b)
# encrypted: the flag bit set in the central directory of a copy
b = bytearray(open(os.path.join(W, "good.zip"), "rb").read())
c = b.find(b"PK\x01\x02")
while c >= 0: b[c + 8] |= 1; c = b.find(b"PK\x01\x02", c + 4)
open(os.path.join(W, "bad-encrypted.zip"), "wb").write(b)
# cut short (no end record)
b = open(os.path.join(W, "good.zip"), "rb").read(); open(os.path.join(W, "bad-truncated.zip"), "wb").write(b[: len(b) // 2])
# bad deflate data: the omni.ja entry (deflated) has its compressed bytes scrambled
make("bad-inflate.zip", method=zipfile.ZIP_DEFLATED)
b = bytearray(open(os.path.join(W, "bad-inflate.zip"), "rb").read())
with zipfile.ZipFile(os.path.join(W, "bad-inflate.zip")) as z: zi = z.getinfo(P + "omni.ja")
lh = zi.header_offset; n = struct.unpack("<H", b[lh + 26: lh + 28])[0]; x = struct.unpack("<H", b[lh + 28: lh + 30])[0]
data = lh + 30 + n + x
for k in range(8, 40): b[data + k] ^= 0x5A
open(os.path.join(W, "bad-inflate.zip"), "wb").write(b)
EOF
"$W/tweng" "$W" || { [ -n "$WENG_KEEP" ] && cp -R "$W" "$WENG_KEEP"; exit 1; }

# ---- made-to-fail copies of the header: each takes one rule out; the checks above must catch it
fails=0
H=../common/WebEngine.h
mtf() {   # $1 name, $2 a filter on WebEngine.h (stdin to stdout)
  "$2" < $H > "$W/weng.h"
  if cmp -s "$W/weng.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -DWENG_HEADER="\"$W/weng.h\"" -I"$PWD/../common" -o "$W/twengm" test-webengine.m > /dev/null 2>&1 && ! "$W/twengm" "$W" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
nolinkedit() { sed 's/s\.filesize = 0; s\.vmsize = 0; memcpy(cmds + at, \&s, sizeof s);//'; }
nocrc() { sed 's/if (outN != (long long)usize || c != crc)/if (outN != (long long)usize || (c != crc \&\& 0))/'; }
nosha() { sed 's/if (want \&\& strcmp(hex, want.UTF8String) != 0)/if (0)/'; }
nocount() { sed 's/if (manifest \&\& seen.count != manifest.count)/if (0)/'; }
nolink() { sed 's/if (mode \&\& S_ISLNK(mode))/if (0)/'; }
nodotdot() { sed 's/ || \[part isEqualToString:@".."\]//'; }
room() { sed 's|return base + base / 10;|return base + base / 100;|'; }
anytag() { sed 's/if (!\[d\[@"tag"\] isEqual:@kMSBDWebEngineTag\] || /if (/'; }
nofollowok() { sed 's/(followLinks ? stat(p.fileSystemRepresentation, \&st) : lstat(p.fileSystemRepresentation, \&st))/stat(p.fileSystemRepresentation, \&st)/'; }
nolastsig() { sed 's/if (i + 1 == h.ncmds) { sigAt = at; sigSize = lc.cmdsize; }//'; }
notrim() { sed 's/while (end > cmdsEnd \&\& base\[end - 1\] == 0) end--;//'; }
staleworking() { sed 's/ \&\& age < kMSBDWebEngineWorkFresh;/ \&\& age < 1e9;/'; }
askalways() { sed 's/if (lastAsk > 0 \&\& now - lastAsk > -5.0 \&\& now - lastAsk < kMSBDWebEngineAskAgain) return MSBDWebEngineOpenShow;//'; }
mtf "a signature added on install counted (xpcshell, 273)" nolastsig
mtf "334: a stopped tool's old working state taken as work under way (never asked again)" staleworking
mtf "334: the engine asked for again at every end of a web app" askalways
mtf "codesign's zero padding before the signature counted" notrim
mtf "__LINKEDIT's size counted" nolinkedit
mtf "no CRC check" nocrc
mtf "no sha256 check while unpacking" nosha
mtf "no file count check" nocount
mtf "a link entry unpacked" nolink
mtf "a .. path let through" nodotdot
mtf "1 % room margin" room
mtf "a state of any engine version" anytag
mtf "links in Reynard's folder followed" nofollowok

# ---- the package's files against the official tipa (when it is on this Mac)
T=${WEBENGINE_TIPA:-}
if [ -f "$T" ]; then
  clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -lz -o "$W/wgen" webengine-gen.m
  if "$W/wgen" --check "$T" ../webapps/applayer; then echo "PASS  engine-<tag>.sha256 / .codeid are the official tipa's"; else echo "FAIL  engine-<tag>.sha256 / .codeid differ from the official tipa's"; fails=1; fi
else
  echo "SKIP  the official tipa is not on this Mac (set WEBENGINE_TIPA): the package's engine lists not re-made"
fi
# ---- 375 item 4: the wording while the web engine is set up (common/WebEngine.h, Settings' Add sheet when engine not ready, and failure alerts;
# no mechanism, no em dash; Web Engine Settings footer stays untouched here because brief 370 owns it)
EM=$(printf '\342\200\224')
WX=../common/WebEngine.h; WA=../statusbar/macstatusbarprefs/MSBWebAppsController.m
if grep -q 'MSBDWebEngineWhyLine()' $WX && grep -q 'static inline NSString \*MSBDWebEngineWhyLine(void)' $WX \
   && grep -q 'This version runs web apps on a newer, more secure web engine\.' $WX \
   && [ $(grep -c 'MSBDWebEngineWhyLine()' $WA) -ge 3 ] \
   && grep -q 'if (!\[self msb_engineReady\]) text = \[NSString stringWithFormat:@"%@\\n\\n%@", text, MSBDWebEngineWhyLine()\];' $WA \
   && grep -q 'if (!\[s msb_engineReady\]) t = \[t stringByAppendingFormat:@"\\n\\n%@", MSBDWebEngineWhyLine()\];' $WA \
   && grep -q 'The website opens in its own window, with its own icon in the Dock.' $WA && grep -q 'Give the website a name and its address.' $WA \
   && ! grep -n "\"[^\"]*$EM" $WX $WA | grep -q .; then
  echo "PASS  375: the setup alert, the first-run Add sheet and the setup failure alerts say plainly why (newer, more secure web engine; no mechanism, no em dash)"
else
  echo "FAIL  375: the engine setup wording (the why sentence in the alert, the first-run Add sheet and the setup failure alerts; no mechanism, no em dash)"; fails=1
fi
[ $fails = 0 ] && echo "test-webengine: all checks pass" || { echo "test-webengine: checks FAILED"; exit 1; }
