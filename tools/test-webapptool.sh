#!/bin/bash
# FEATURE: webapps
# Mac test of msbdwebapp, Web Apps' root tool (1.9.0 WA3; webapps/helper/main.m built with MSBDWA_MACTEST=1: every path under a scratch root,
# stand-in ldid / uicache, no process ended). The flows are in test-webapptool.py: refusals; R1 engine delivery (an interrupted download kept and
# resumed with Range through a redirect, a damaged download deleted, no room, no network, a 404, a too long part, a server ignoring Range, an
# identical Reynard: our own copy made from its files, code signed again, Reynard unchanged and not needed afterwards; the engine gone -> Download
# Again; another Reynard version or a changed file never used); R10 delete (bundle, data + plugin containers, both preferences, crash reports, snapshots, landscape icon
# key, record entry retired, engine gone with the last app, nothing of other apps touched); refresh on upgrade; reconcile; ldid / uicache
# failures; uninstall-all (also with an unreadable record); the engine's .purgecaches left out of our copy (also out of one an earlier build made).
# Then made-to-fail copies of main.m, each of which the flows must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); SRV=
cleanup() { [ -n "$SRV" ] && kill "$SRV" 2>/dev/null; rm -rf "${W:?}"; }
trap cleanup EXIT
CC="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -Wno-unused-function -DMSBDWA_MACTEST=1 -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -lz"
$CC -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/msbdwebapp" ../webapps/helper/main.m
clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -lz -o "$W/tweng" test-webengine.m
# (291d: a web app's running process -- copied into a bundle and started by the flows; our own build, as macOS kills a copied system binary)
printf '#include <unistd.h>\nint main(void) { for (;;) pause(); }\n' > "$W/running.c"
clang -O1 -Wall -Werror -o "$W/running" "$W/running.c"

# ---- the stand-in engine (Frameworks of a made-up tipa) and a Reynard copy of it as TrollStore leaves one (Mach-O re-signed, seal re-made)
mkdir -p "$W/src/GeckoView.framework/_CodeSignature" "$W/src/GeckoView.framework/Frameworks/defaults/pref"
printf 'int wa_a(void) { return 41; }\nconst char *wa_s = "code-byte-here";\n' > "$W/a.c"
printf 'int wa_b(int x) { return x * 3; }\n' > "$W/b.c"
clang -dynamiclib -arch arm64 -o "$W/src/XUL" "$W/a.c"
clang -dynamiclib -arch arm64 -o "$W/src/GeckoView.framework/GeckoView" "$W/b.c"
codesign -f -s - -i org.mozilla.xul "$W/src/XUL" 2>/dev/null
codesign -f -s - -i org.mozilla.geckoview "$W/src/GeckoView.framework/GeckoView" 2>/dev/null
plutil -create xml1 "$W/src/GeckoView.framework/Info.plist"; plutil -insert CFBundleIdentifier -string org.mozilla.geckoview "$W/src/GeckoView.framework/Info.plist"
printf 'seal-1\n' > "$W/src/GeckoView.framework/_CodeSignature/CodeResources"
printf 'pref("a", 1);\n' > "$W/src/GeckoView.framework/Frameworks/defaults/pref/mobile.js"
printf '\n' > "$W/src/GeckoView.framework/Frameworks/.purgecaches"   # (the official engine ships this 1-byte developer-build marker)
python3 -I -c 'import sys, hashlib; b = b"".join(hashlib.sha256(str(i).encode()).digest() for i in range(100000)); open(sys.argv[1], "wb").write(b)' "$W/src/omni.ja"
cp -R "$W/src" "$W/reynard-src"
codesign -f -s - -i com.minh-ton.Reynard.long.identifier.after.trollstore "$W/reynard-src/XUL" 2>/dev/null
codesign -f -s - -i com.minh-ton.Reynard.long.identifier.after.trollstore "$W/reynard-src/GeckoView.framework/GeckoView" 2>/dev/null
python3 -I -c 'import sys; b = bytearray(open(sys.argv[1], "rb").read()); i = b.index(b"code-byte-here"); b[i] ^= 1; open(sys.argv[2], "wb").write(b)' "$W/reynard-src/XUL" "$W/xul-codebyte"
codesign -f -s - -i com.minh-ton.Reynard.long.identifier.after.trollstore "$W/xul-codebyte" 2>/dev/null

# ---- the stand-in download server
python3 -I test-webapptool-http.py "$W" & SRV=$!
for _ in $(seq 50); do [ -f "$W/port" ] && break; sleep 0.1; done
[ -f "$W/port" ] || { echo "FAIL the test server did not start"; exit 1; }

flows() {   # $1 the tool binary, $2 a fresh work folder, $3 (optional) a held build of it for section 10
  mkdir -p "$2" "$W/srv"; cp -R "$W/src" "$W/reynard-src" "$W/xul-codebyte" "$W/port" "$W/running" "$2/"; rm -f "$W/http.log"; ln -s "$W/srv" "$2/srv"
  ln -s "$W/http.log" "$2/http.log"
  python3 -I test-webapptool.py "$1" "$W/tweng" "$2" ../webapps/applayer stage-webapps.py ${3:+"$3"}
}
# ---- the hold switch: a build with MSBD_WEBAPPS_SHIPPED 0 makes and rebuilds nothing, but deletes (section 10 of the flows; review 282 W3)
$CC -DMSBD_WEBAPPS_SHIPPED=0 -o "$W/msbdwebapp-held" ../webapps/helper/main.m
flows "$W/msbdwebapp" "$W/run0" "$W/msbdwebapp-held"

mkdir -p "$W/held/var/jb/usr/lib/MacStatusBarAndDock"
out=$(MSBDWA_TEST_ROOT="$W/held" "$W/msbdwebapp-held" add https://en.wikipedia.org Wikipedia || true)
if [ "$out" = "error: Web Apps isn't part of this version." ] && [ ! -e "$W/held/var/jb/var/lib/macstatusbaranddock/engine" ]; then echo "PASS  hold switch 0: add refused, nothing downloaded"; else echo "FAIL  hold switch 0: $out"; exit 1; fi

# ---- made-to-fail copies of main.m: each takes one rule out; the flows must fail
fails=0
M=../webapps/helper/main.m
n=0
mtf() {   # $1 name, $2 a filter on main.m (stdin to stdout)
  n=$((n + 1))
  "$2" < $M > "$W/mtf.m"
  if cmp -s "$W/mtf.m" $M; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  sed -i '' 's|#include "\.\./\.\./common/|#include "'"$PWD"'/../common/|' "$W/mtf.m"
  if $CC -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/mtf-bin" "$W/mtf.m" > /dev/null 2>&1 && ! flows "$W/mtf-bin" "$W/mtf$n" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
noleftovers() { sed 's/NSString \*left = DeleteLeftovers(appID);/NSString *left = @"nothing";/'; }
keepengine() { sed 's/if (alsoEngine \&\& !\[rec2\[@"apps"\] count\]) RemoveEngine();//'; }
noverify() { sed 's/if (!VerifyTipa(why)) return NO;//'; }
noresign() { sed 's/int rc = Run(R(@kWALdid), @\[@"-S", to\], 300.0, \&out);/int rc = 0;/'; }
norange() { sed 's/if (have > 0) \[req setValue:\[NSString stringWithFormat:@"bytes=%lld-", have\] forHTTPHeaderField:@"Range"\];//'; }
noroom() { sed 's/if (room >= 0 \&\& room < need) {/if (0) {/'; }
noiconkey() { sed 's/    DropIconCacheKey(appID);//'; }
oldtagskept() { sed 's/RemoveOtherTags();//g'; }
worldlog() { sed 's/O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);/O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0644);/; s/if (fd >= 0) fchmod(fd, 0600);//'; }
noputback() { sed 's/IsRealDir(old) \&\& rename(old.fileSystemRepresentation, physical.fileSystemRepresentation) == 0)/IsRealDir(old) \&\& 0)/'; }
copyall() { sed 's/COPYFILE_DATA | COPYFILE_NOFOLLOW | COPYFILE_EXCL/COPYFILE_ALL | COPYFILE_NOFOLLOW | COPYFILE_EXCL/'; }
anyrange() { sed 's/if (!MSBDWebEngineContentRange(cr, \&from, \&to, \&of) || from != self.have || (of >= 0 \&\& of != self.total)) {/if (!MSBDWebEngineContentRange(cr, \&from, \&to, \&of) \&\& 0) {/'; }
waitdownload() { sed 's/if (lk >= 0 \&\& \[verb isEqualToString:@"uninstall-all"\]) TakeLockForRemoval(lk);//'; }
nobeat() { sed 's/{ @autoreleasepool { Alive(); } }/{ }/'; }
noourfiles() { sed 's/if (!OurFilesCurrent(OwnDir())) WLog/if (0) WLog/'; }
noiconheader() { sed 's/if (MSBDWebAppPNGSquareSide(d) != side) {/if (0) {/'; }
autooverpicture() { sed 's/if (automatic \&\& \[had isEqualToString:@"picture"\]) return/if (automatic \&\& 0 \&\& [had isEqualToString:@"picture"]) return/'; }
iconoriginlost() { sed 's/if (FileSize(from) > 0) \[fm copyItemAtPath:from/if (0) [fm copyItemAtPath:from/'; }
noforget() { sed 's/if (!\[verb isEqualToString:@"reconcile-start"\]) FrontBoardForget(gForget);//'; }
noputrecord() { sed 's/        RecordWrite(rec, \&w2);/        (void)w2;/'; }
nosettings() { sed 's/    if (settings\[@"keepRunning"\]) entryish\[@"keepRunning"\] = settings\[@"keepRunning"\];//'; }
inplace() { sed 's/if (ok) ok = Sign(tmp, ea, appID, \&w);/if (ok) ok = Sign(exe, ea, appID, \&w);/'; }
noalias() { sed 's/    if (DeleteDesktopAliases(appID)) \[gone addObject:@"desktop icon"\];//'; }
anylink() { sed 's/if (MSBDWebAppAliasTargets(@(buf), appID) \&\& unlink/if (unlink/'; }
keepmarker() { sed 's/    return DropPurgeMarker(engineDir);/    return YES;/; s/        DropPurgeMarker(OwnDir());.*$//'; }
mtf "a removed app's leftovers kept" noleftovers
mtf "the engine kept with no web app left" keepengine
mtf "the download not checked" noverify
mtf "the copy from Reynard not signed again (TrollStore's signature kept)" noresign
mtf "a download never resumed" norange
mtf "no room check" noroom
mtf "the landscape icon key kept" noiconkey
mtf "an earlier pin's engine kept (W4)" oldtagskept
mtf "the log world-readable (W14)" worldlog
mtf "an app left in its .app.old retired with its data (W7)" noputback
mtf "the copy from Reynard keeps its extended attributes (W10)" copyall
mtf "a wrong 206 range appended (W11)" anyrange
mtf "removal waits out a download (W12)" waitdownload
mtf "no sign of life during a slow step (W6)" nobeat
mtf "a ready engine keeps an older package's own files (291b)" noourfiles
mtf "WA6: a picture taken without its PNG header checked" noiconheader
mtf "WA6: SpringBoard's own ask replaces a chosen picture" autooverpicture
mtf "WA6: a refresh forgets where the icon came from" iconoriginlost
mtf "FrontBoard never asked to forget a deleted web app (273-F5)" noforget
mtf "WA4: a failed setting leaves the record changed" noputrecord
runningregistered() { sed 's/    if (AppRunsFrom(physical, 0)) {/    if (0) {/'; }
pendingwhilerunning() { sed 's/if (AppRunsFrom(physical, 3.0)) {/if (0) {/'; }
pendingkept() { sed 's/^        if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }$/        if (rc == 0) { IconShownNote(appID); }/'; }
mtf "WA4: a refresh drops Keep Running" nosettings
mtf "WA4: the running app's executable signed in place" inplace
mtf "WA5: a deleted web app's desktop icon kept" noalias
mtf "WA5: any link on the desktop named .app deleted" anylink
mtf "the engine's .purgecaches kept (Gecko purges its startup caches at every start, 260h)" keepmarker
mtf "291d: a running web app registered again for its new icon (iPadOS 15/16 end it)" runningregistered
mtf "291d: 'pending' registers while the app still runs" pendingwhilerunning
mtf "291d: the pending mark kept after the registration" pendingkept
[ $fails = 0 ] && echo "test-webapptool: all checks pass" || { echo "test-webapptool: checks FAILED"; exit 1; }
