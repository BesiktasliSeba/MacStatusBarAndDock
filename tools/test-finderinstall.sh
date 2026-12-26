#!/bin/bash
# FEATURE: finder-native
# Mac test of Install for an .ipa in Finder (1.9.4, KT 22 Dec: an app shared from one iPad must install on the other): reading the file, the refusals,
# the question, the reasons, the note before sharing (test-finderinstall.m), with .ipa files made by another zip tool as well; then the wiring as built.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
clang "${MFLAGS[@]}" -c ../statusbar/MSBDNativeWindowFinder.m -o "$W/m11.o"
clang "${MFLAGS[@]}" -c MSBDNativeTestStubs.m -o "$W/stubs.o"
clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$W/m11.o" "$W/stubs.o" test-finderinstall.m -o "$W/tfin"
# Install Anyway goes by one line (common/InstallAnywayOffer.h): Finder's own code built as debug, as release, and with that line both ways
offer() { clang "${MFLAGS[@]/-DDEBUG=1/$1}" -Wno-unused-function -c ../statusbar/MSBDNativeWindowFinder.m -o "$W/of$2.o" && clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$W/of$2.o" "$W/stubs.o" test-finderinstall.m -o "$W/of$2"; }
offer -DMSBD_INSTALL_ANYWAY_SHIPPED=0 0 & offer -DMSBD_INSTALL_ANYWAY_SHIPPED=1 1 & wait
R=$(sed -n 's/^#define MSBD_INSTALL_ANYWAY_RELEASE \([01]\).*/\1/p' ../common/InstallAnywayOffer.h)
got="$(OFFERED=1 "$W/tfin")$(OFFERED=1 "$W/of0")$(OFFERED=1 "$W/of1")"
[ "$got" = 101 ] && [ -n "$R" ] && echo "PASS  Finder offers Install Anyway in a debug build and where the line says so, nowhere else (release builds now: $R)" || { echo "FAIL  Finder offers Install Anyway: debug, off, on = '$got' instead of 101, release '$R'"; exit 1; }
mkdir -p "$W/o/Payload/Shell.app" "$W/t/Payload/A.app" "$W/t/Payload/B.app"
printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.example.shell</string><key>CFBundleExecutable</key><string>Shell</string></dict></plist>' > "$W/o/Payload/Shell.app/Info.plist"
cp /bin/ls "$W/o/Payload/Shell.app/Shell"; ln -s Shell "$W/o/Payload/Shell.app/Link"
cp "$W/o/Payload/Shell.app/"* "$W/t/Payload/A.app/"; cp "$W/o/Payload/Shell.app/"* "$W/t/Payload/B.app/"
(cd "$W/o" && zip -qry ../deflated.ipa Payload && zip -qry0 ../stored.ipa Payload && zip -qry - Payload > ../streamed.ipa && zip -qry -fz ../long.ipa Payload && ditto -c -k . ../ditto.ipa)
printf 'a comment at the end' | zip -qz "$W/stored.ipa" >/dev/null
(cd "$W/t" && zip -qry ../two.ipa Payload)
OTHER_IPA="$W/deflated.ipa:$W/stored.ipa:$W/streamed.ipa:$W/long.ipa:$W/ditto.ipa" TWO_IPA="$W/two.ipa" "$W/tfin"
F=../statusbar/MSBDNativeWindowFinder.m
awk '/^\/\/ ==== SECTION: FinderInstall ====$/{f=1; next} /^\/\/ ==== END SECTION: FinderInstall ====$/{exit} f' "$F" > "$W/fi.sec"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
has() { grep -qF -- "$2" <<< "$1"; }
RUN=$(fn 'static void DMFinderInstallRun(NSString *path, NSString *name, DMFinderWindow *w, NSDictionary *anyway) {' $F)
OPEN=$(fn 'static BOOL DMFinderInstallOpen(NSString *path, DMFinderWindow *w) {' $F)
check "the installer is iPadOS's own, without any option that loosens it, on a copy: the user's file is never handed over itself" \
  "has \"\$RUN\" 'objc_getClass(\"IXAppInstallCoordinator\")' && has \"\$RUN\" '[NSURL fileURLWithPath:copy], nil, answered);' && [ \$(grep -c 'installApplication:options:completion:' $F) = 1 ] && ! has \"\$RUN\" 'fileURLWithPath:src'"
check "nothing decrypts, writes a cryptid, or makes a licence file; the file read is opened for reading only" \
  "! grep -n 'mremap_encrypted\|cryptid\|O_RDWR\|O_WRONLY\|mmap' $W/fi.sec && [ \$(grep -c 'open(path.fileSystemRepresentation, O_RDONLY | O_CLOEXEC)' $W/fi.sec) = 1 ] && ! grep -rn 'mremap_encrypted' ../statusbar ../common --include=*.m --include=*.h --include=*.x"
check "an app is installed only after the refusals, the iPad's own ban on installing apps, and the question" \
  "awk '/if \(no && !anyway\) \{ say\(cant, no\); return; \}/{a=NR} /if \(!DMFinderInstallAllowed\(\)\)/{b=NR} /: @\"Install\" destructive/{c=NR} END{exit !(a && b > a && c > b)}' <<< \"\$OPEN\" && [ \$(grep -c 'DMFinderInstallRun(' $F) = 2 ]"
check "an app that isn't encrypted goes to TrollStore, as Open With hands it over" \
  "has \"\$OPEN\" 'hasPrefix:@\"com.opa334.TrollStore\"' && has \"\$OPEN\" 'if (!anyway) DMFinderOpenWith(path, troll, to);'"
check "the ways in: a double click in Finder and on the desktop (-open:), Finder's, the desktop's and the Downloads stack's menus, the stack's tap" \
  "fn '- (void)open:(DMFinderItem *)it {' $F | grep -qF 'if (!it.dir && DMFinderInstallOpen(it.path, self)) return;' && grep -qF 'DMFinderInstallAction(it, w, nil)' $F && grep -qF 'DMFinderInstallAction(it, DMFinderOps(), close)' $F \
   && grep -qF 'many ? nil : DMFinderInstallAction(v.item, ops, nil)' ../statusbar/MSBDDesktopNotes.m && grep -qF '(DMFinderInstallOpen(path, DMFinderOps()) || DMFinderArchiveTap(path, DMFinderOps()) || DMTextWindowOpen(path, otherwise))' $F"
check "an iCloud file still to download is downloaded, not installed" "fn '- (void)open:(DMFinderItem *)it {' $F | awk '/it.cloud\) \{ \[self dm_download/{a=NR} /DMFinderInstallOpen/{b=NR} END{exit !(a && b > a)}'"
check "a copy left by a restart goes with the next start" "fn 'static void DMFDSweep(void) {' $F | grep -qF '@\"msb-finder-install\"'"
[ $fails = 0 ] && echo "test-finderinstall: wiring checks pass" || { echo "test-finderinstall: wiring checks FAILED"; exit 1; }
