#!/bin/bash
# FEATURE: webapps
# Mac test of msbdwebapp, Web Apps' root tool (1.9.0 WA3; webapps/helper/main.m built with MSBDWA_MACTEST=1: every path under a scratch root,
# stand-in ldid / uicache, only its own stand-in processes ended). The flows are in test-webapptool.py: refusals; R1 engine delivery (an interrupted download kept and
# resumed with Range through a redirect, a damaged download deleted, no room, no network, a 404, a too long part, a server ignoring Range, an
# identical Reynard: our own copy made from its files, code signed again, Reynard unchanged and not needed afterwards; the engine gone -> Download
# Again; another Reynard version or a changed file never used); R10 delete (bundle, data + plugin containers, both preferences, crash reports, snapshots, landscape icon
# key, record entry retired, engine gone with the last app, nothing of other apps touched); refresh on upgrade; reconcile; ldid / uicache
# failures; uninstall-all (also with an unreadable record); the engine's .purgecaches left out of our copy (also out of one an earlier build made);
# 314 (review 311): the download takes the pinned file's bytes only (S3), root never follows a link in mobile's folders (S4), one answer file per
# request (S5); 316: a running app ended with SIGTERM, a 1 s grace, then SIGKILL (no fixed wait), a sign of life for the whole verb; 334: after
# an update that moves the pin, the root helper's start (reconcile-start) gets the new engine by itself (Reynard first, else the checked
# download; the earlier pin's engine kept until then; no network / a damaged download: kept, Download Again), Settings' reconcile never downloads;
# 307's rename (the names, signing on copies, a running app's later registration -- also when its own executables run: the old ones kept
# until it has ended -- refusals, failures put back).
# Then made-to-fail copies of main.m, each of which the flows must catch. They take 40 to 60 s each, one after the other, and all in one run went
# past a 50 minute limit (1.9.2), so they are in parts that a suite can spread over its machines:
#   test-webapptool.sh              the flows, the hold switch, and that every copy still differs from main.m and is in one part
#   test-webapptool-mtf<k>.sh       part k of 8 of the copies (= test-webapptool.sh --part <k>/8), after the flows on main.m as it is: they must
#                                   pass there, or a broken machine would look like a caught copy
#   test-webapptool.sh --all        everything in one run
set -e
cd "$(dirname "$0")"
PARTS=8; MODE=main; K=0; N=$PARTS
case "$#:${1:-}" in
  0:) ;;
  1:--all) MODE=all ;;
  2:--part) MODE=part; K=${2%%/*}; N=${2##*/}
    case "$2" in [1-9]/[1-9]|[1-9]/[1-9][0-9]|[1-9][0-9]/[1-9][0-9]) ;; *) echo "FAIL  not a part: $2"; exit 2 ;; esac
    [ "$K" -le "$N" ] || { echo "FAIL  not a part: $2"; exit 2; } ;;
  *) echo "usage: test-webapptool.sh [--all | --part <k>/<n>]"; exit 2 ;;
esac
W=$(mktemp -d); SRV=
cleanup() { [ -n "$SRV" ] && kill "$SRV" 2>/dev/null; rm -rf "${W:?}"; }
trap cleanup EXIT
CC="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -Wno-unused-function -DMSBDWA_MACTEST=1 -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -lz"
# (the note to SpringBoard about a new icon has one name for the whole Mac: this run's build and flows use one of their own, so that two parts on one
#  Mac never read each other's note; everything else of the headers is as it is)
export MSBDWA_SHOWN=com.besiktasliseba.msbd.test.iconshown.$$
cp -R ../common "$W/common"; sed -i '' "s/^#define kMSBDWebAppIconShownName .*/#define kMSBDWebAppIconShownName \"$MSBDWA_SHOWN\"/" "$W/common/WebAppRecord.h"
grep -q "^#define kMSBDWebAppIconShownName \"$MSBDWA_SHOWN\"\$" "$W/common/WebAppRecord.h" || { echo "FAIL  the icon note's name moved in common/WebAppRecord.h"; exit 1; }
owncommon() { sed 's|#include "\.\./\.\./common/|#include "'"$W"'/common/|'; }   # (main.m on stdin, its headers from that copy)
owncommon < ../webapps/helper/main.m > "$W/main.m"
$CC -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/msbdwebapp" "$W/main.m"
clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -lz -o "$W/tweng" test-webengine.m
# (291d: a web app's running process -- copied into a bundle and started by the flows; our own build, as macOS kills a copied system binary)
printf '#include <unistd.h>\nint main(void) { for (;;) pause(); }\n' > "$W/running.c"
clang -O1 -Wall -Werror -o "$W/running" "$W/running.c"
# (316: one that ignores SIGTERM, as a web app's process busy writing its caches may: the tool must SIGKILL it after a short grace)
# (it makes the file named by its argument once SIGTERM is ignored: a SIGTERM before that would end it, as the first start of a new copy may be slow)
printf '#include <fcntl.h>\n#include <signal.h>\n#include <unistd.h>\nint main(int c, char **v) { signal(SIGTERM, SIG_IGN); if (c > 1) close(open(v[1], O_CREAT | O_WRONLY, 0644)); for (;;) pause(); }\n' > "$W/stubborn.c"
clang -O1 -Wall -Werror -o "$W/stubborn" "$W/stubborn.c"
# (563: which files the tool flushes to the disk, seen from outside: a library that is loaded into it for those runs only)
clang -O1 -Wall -Werror -dynamiclib -o "$W/fsync.dylib" test-webapptool-fsync.c
export MSBDWA_FSYNC_LIB="$W/fsync.dylib"

# ---- the stand-in engine (Frameworks of a made-up tipa) and a Reynard copy of it as TrollStore leaves one (Mach-O re-signed, seal re-made)
mkdir -p "$W/src/GeckoView.framework/_CodeSignature" "$W/src/GeckoView.framework/Frameworks/defaults/pref"
printf 'int wa_a(void) { return 41; }\nconst char *wa_s = "code-byte-here";\n' > "$W/a.c"
printf 'int wa_b(int x) { return x * 3; }\n' > "$W/b.c"
clang -dynamiclib -arch arm64 -o "$W/src/XUL" "$W/a.c"
clang -dynamiclib -arch arm64 -o "$W/src/GeckoView.framework/GeckoView" "$W/b.c"
codesign -f -s - -i org.mozilla.xul "$W/src/XUL" 2>/dev/null
codesign -f -s - -i org.mozilla.geckoview "$W/src/GeckoView.framework/GeckoView" 2>/dev/null
python3 -I -c 'import plistlib, sys; plistlib.dump({"CFBundleIdentifier": "org.mozilla.geckoview"}, open(sys.argv[1], "wb"))' "$W/src/GeckoView.framework/Info.plist"   # (no plutil -create before macOS 12)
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
  mkdir -p "$2" "$W/srv"; cp -R "$W/src" "$W/reynard-src" "$W/xul-codebyte" "$W/port" "$W/running" "$W/stubborn" "$2/"; rm -f "$W/http.log"; ln -s "$W/srv" "$2/srv"
  ln -s "$W/http.log" "$2/http.log"
  python3 -I test-webapptool.py "$1" "$W/tweng" "$2" ../webapps/applayer stage-webapps.py ${3:+"$3"}
}
if [ $MODE = part ]; then
  flows "$W/msbdwebapp" "$W/run0" > "$W/flows.txt" 2>&1 || { cat "$W/flows.txt"; echo "FAIL  part $K of $N: the flows fail on main.m as it is, so nothing can be said about the copies"; exit 1; }
  echo "PASS  the flows pass on main.m as it is (part $K of $N)"
else
# ---- the hold switch: a build with MSBD_WEBAPPS_SHIPPED 0 makes and rebuilds nothing, but deletes (section 10 of the flows; review 282 W3)
$CC -DMSBD_WEBAPPS_SHIPPED=0 -o "$W/msbdwebapp-held" "$W/main.m"
flows "$W/msbdwebapp" "$W/run0" "$W/msbdwebapp-held"

mkdir -p "$W/held/var/jb/usr/lib/MacStatusBarAndDock"
out=$(MSBDWA_TEST_ROOT="$W/held" "$W/msbdwebapp-held" add https://en.wikipedia.org Wikipedia || true)
if [ "$out" = "error: Web Apps isn't part of this version." ] && [ ! -e "$W/held/var/jb/var/lib/macstatusbaranddock/engine" ]; then echo "PASS  hold switch 0: add refused, nothing downloaded"; else echo "FAIL  hold switch 0: $out"; exit 1; fi
fi

# ---- made-to-fail copies of main.m: each takes one rule out; the flows must fail
fails=0
M=../webapps/helper/main.m
n=0; ran=0
mtf() {   # $1 name, $2 a filter on main.m (stdin to stdout)
  n=$((n + 1))
  if [ $MODE = part ] && [ $((n % N)) != $((K % N)) ]; then return; fi
  ran=$((ran + 1))
  "$2" < $M > "$W/mtf.m"
  if cmp -s "$W/mtf.m" $M; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if [ $MODE = main ]; then return; fi
  owncommon < "$W/mtf.m" > "$W/mtf-own.m"
  if $CC -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/mtf-bin" "$W/mtf-own.m" > /dev/null 2>&1 && ! (export MSBDWA_FIRST_FAIL=1; flows "$W/mtf-bin" "$W/mtf$n") > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
sizesnolock() { sed 's/    if (lk < 0 || flock(lk, LOCK_SH | LOCK_NB) != 0) { fprintf(stdout, "busy\\n"); return 75; }//'; }
sizesnohelper() { sed 's/\[idents addObject:MSBDWebAppHelperID(e\[@"id"\])\];//'; }
nosbclean() { sed 's/    RemoveSafeBrowsingCache();//'; }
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
anyrange() { sed 's/if (!MSBDWebEngineRangeOK(cr, self.have, self.total) || !MSBDWebEngineLengthOK(stated, self.have, self.total)) {/if (0) {/'; }
# 314 (review 311 S3, S4, S5)
longer200() { sed 's/if (!MSBDWebEngineLengthOK(stated, 0, self.total)) {/if (0) {/'; }
pastpin() { sed 's/if (!MSBDWebEngineChunkFits(self.have, (long long)data.length, self.total)) {/if (0) {/'; }
longpartkept() { sed 's/^    if (part > gPin.size) {/    if (0) {/'; }
droppartkept() { sed 's/^        if (dl.dropPart) unlink(PartialPath().fileSystemRepresentation);//'; }
anyredirect() { sed 's/if (!MSBDWebEngineRedirectOK(gPin.url, req.URL, self.redirects)) {/if (0) {/'; }
followlinks() { sed 's/int n = openat(fd, c.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);/int n = openat(fd, c.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC);/'; }
oneanswer() { sed 's/NSString \*p = R(MSBDWebAppAnswerPath(rid));/NSString *p = R(@kMSBDWebAppAnswerFile);/'; }
noprune() { sed 's/^    MSBDWebAppAnswersPrune(\[p stringByDeletingLastPathComponent\], \[\[NSDate date\] timeIntervalSince1970\]);//'; }
waitdownload() { sed 's/if (lk >= 0 \&\& (\[verb isEqualToString:@"uninstall-all"\].*TakeLockForRemoval(lk);//'; }
nobeat() { sed 's/{ @autoreleasepool { Alive(); } }/{ }/'; }
# 316 (314d W6-F1): a running app ended promptly, the delete's sign of life for the whole verb (nobeat above)
fixedwait() { sed 's/    if (!mine.count || ProcessesGone(bundle, kWAEndGrace)) return ended;/    if (!mine.count) return ended; sleep(3); if (ProcessesGone(bundle, 0)) return ended;/'; }
nokill() { sed 's/if (kill(pid.intValue, SIGKILL) == 0) WLog/if (kill(pid.intValue, 0) == 0) WLog/'; }
noourfiles() { sed 's/if (!OurFilesCurrent(OwnDir())) WLog/if (0) WLog/'; }
noiconheader() { sed 's/if (MSBDWebAppPNGSquareSide(d) != side) {/if (0) {/'; }
autooverpicture() { sed 's/if (automatic \&\& \[had isEqualToString:@"picture"\]) return/if (automatic \&\& 0 \&\& [had isEqualToString:@"picture"]) return/'; }
iconoriginlost() { sed 's/if (FileSize(from) > 0) \[fm copyItemAtPath:from/if (0) [fm copyItemAtPath:from/'; }
noforget() { sed 's/if (!\[verb isEqualToString:@"reconcile-start"\] && !\[verb isEqualToString:@"links"\]) FrontBoardForget(gForget);//'; }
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
mtf "no sign of life during a slow step (W6, 316)" nobeat
mtf "316: a fixed 3 s wait after SIGTERM" fixedwait
mtf "316: a process that ignores SIGTERM never SIGKILLed" nokill
mtf "a ready engine keeps an older package's own files (291b)" noourfiles
mtf "WA6: a picture taken without its PNG header checked" noiconheader
mtf "WA6: SpringBoard's own ask replaces a chosen picture" autooverpicture
mtf "WA6: a refresh forgets where the icon came from" iconoriginlost
trykept() { sed 's/if (site \&\& !automatic) unlinkat/if (0) unlinkat/'; }
tryalways() { sed 's/if (site \&\& !automatic) unlinkat/if (site) unlinkat/'; }
mtf "the website's icon: a failed try counts for a day though the user asks" trykept
mtf "the website's icon: SpringBoard's own ask makes the app look at every start" tryalways
mtf "FrontBoard never asked to forget a deleted web app (273-F5)" noforget
mtf "WA4: a failed setting leaves the record changed" noputrecord
runningregistered() { sed 's/    if (AppRunsFrom(physical, 0)) {/    if (0) {/'; }
pendingwhilerunning() { sed 's/if (AppRunsFrom(physical, 3.0)) {/if (0) {/'; }
pendingkept() { sed 's/^        if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }$/        if (rc == 0) { IconShownNote(appID); }/'; }
dropswitch() { sed 's/^    BOOL notifies = iconsFrom \&\& .*$/    BOOL notifies = NO;/'; }
nokey() { sed 's/^    info\[@"SBAppUsesLocalNotifications"\] = @YES;$//'; }
alwayssigns() { sed 's/ \&\& notifies == MSBDWebAppInfoNotifies(info)) return @"ok";/ \&\& !own) return @"ok";/'; }
nochange() { sed 's/^    if (own) info\[@kMSBDWebAppOwnKey\] = MSBDWebAppOwnSetting(info\[@kMSBDWebAppOwnKey\], notifies);$//'; }
mtf "570: a rebuild (update, new name) drops the switch" dropswitch
mtf "570: a web app iPadOS keeps no notification answer for" nokey
mtf "570: the same value signs again" alwayssigns
mtf "570: the switch is said ok and not written" nochange
mtf "WA4: a refresh drops Keep Running" nosettings
mtf "WA4: the running app's executable signed in place" inplace
mtf "WA5: a deleted web app's desktop icon kept" noalias
mtf "WA5: any link on the desktop named .app deleted" anylink
mtf "the engine's .purgecaches kept (Gecko purges its startup caches at every start, 260h)" keepmarker
mtf "291d: a running web app registered again for its new icon (iPadOS 15/16 end it)" runningregistered
mtf "291d: 'pending' registers while the app still runs" pendingwhilerunning
mtf "291d: the pending mark kept after the registration" pendingkept
mtf "314 S3: a 200 that says a longer file taken" longer200
mtf "314 S3: a stream past the pin written on" pastpin
mtf "314 S3: a part longer than the pin kept when the room is short" longpartkept
mtf "314 S3: a refused download's part kept" droppartkept
mtf "314 S3: any redirect followed" anyredirect
mtf "314 S4: links followed in mobile's folders" followlinks
mtf "314 S5: one answer file for every request" oneanswer
mtf "314 S5: old answers never cleared" noprune
renamerunning() { sed 's/    if (AppRunsFrom(physical, 0)) {   \/\/ (291d: never registered while it runs)/    if (0) {/'; }
renamenomark() { sed 's/if (!WriteFileAtomic(pending, \[@"1\\n" dataUsingEncoding:NSUTF8StringEncoding\], 0644)) WLog(@"%@: rename: its pending mark/if (0) WLog(@"%@: rename: its pending mark/'; }
renamekeeprec() { sed 's/        RecordWrite(rec, \&w2);   \/\/ (the record as it was)/        (void)w2;/'; }
renamenoswapback() { sed 's/if (swapped \&\& renamex_np(/if (0 \&\& swapped \&\& renamex_np(/'; }
renamehelper() { sed 's/    hinfo\[@"CFBundleName"\] = hname; hinfo\[@"CFBundleDisplayName"\] = hname;//'; }
renameinplace() { sed 's/if (ok) ok = Sign(tmp, ea, appID, \&w) \&\& Sign(htmp, eh, helperID, \&w);/if (ok) ok = Sign(exe, ea, appID, \&w) \&\& Sign(hexe, eh, helperID, \&w);/'; }
mtf "307: a running web app registered again for its new name (iPadOS 15/16 end it)" renamerunning
mtf "307: a running app's rename without the pending mark (never shown)" renamenomark
mtf "307: a failed rename leaves the record renamed" renamekeeprec
mtf "307: the app's old executable not swapped back after the helper's swap failed" renamenoswapback
mtf "307: the helper keeps its old name" renamehelper
mtf "307: the executables signed in place (a running app's files changed under it)" renameinplace
renamedropold() { sed 's/        KeepOldExecutable(tmp, exe, appID); KeepOldExecutable(htmp, hexe, appID);/        unlink(tmp.fileSystemRepresentation); unlink(htmp.fileSystemRepresentation);/'; }
renamelookafter() { awk '/^    if \(AppRunsFrom\(physical, 0\)\) \{   \/\/ \(291d: never registered while it runs\)$/ { print "    unlink(tmp.fileSystemRepresentation); unlink(htmp.fileSystemRepresentation);" } { print }'; }
renamekeptstay() { sed 's/^        DropKeptExecutables(physical, appID);   \/\/ (307: what a rename kept for its run)$//'; }
mtf "307: a running app's old executables deleted (its processes no longer seen: a later 'pending' registers it while it runs)" renamedropold
mtf "307: whether the app runs looked at after its old executables were deleted" renamelookafter
mtf "307: the kept old executables left in the bundle after the app's registration" renamekeptstay
nostartget() { sed 's/line = Reconcile(NO, YES); }/line = Reconcile(NO, NO); }/'; }
lookgets() { sed 's/else if (\[verb isEqualToString:@"reconcile"\] \&\& argc == a + 1) line = Reconcile(YES, NO);/else if ([verb isEqualToString:@"reconcile"] \&\& argc == a + 1) line = Reconcile(YES, YES);/'; }
mtf "334 (323-F3): after a pin change no web app opens until Download Again (the start never gets the engine)" nostartget
mtf "334: Settings' own look (reconcile) downloads the engine" lookgets
signnoflush() { sed 's/    if (!Flushed(binary)) {/    if (0) {/'; }
signflushearly() { sed -e 's/    if (!Flushed(binary)) {/    if (0) {/' -e 's/    int rc = Run(R(@kWALdid), @\[\[@"-S" stringByAppendingString:tmp\]/    Flushed(binary);\n&/'; }
signflushfails() { sed 's/    if (!Flushed(binary)) {/    if (Flushed(binary) \&\& 0) {/'; }
copynoflush() { sed 's/        if (!Flushed(to)) {/        if (0) {/'; }
copyflushfails() { sed 's/        if (!Flushed(to)) {/        if (Flushed(to) \&\& 0) {/'; }
oldblocks() { sed 's/if (room < 0 || room >= need || !RemoveOtherTags()) return room;/return room;/'; }
nolatewait() { sed 's/for (int i = 0; i < 10 \&\& (room = FreeBytes()) >= 0 \&\& room < need; i++) usleep(500000);/room = FreeBytes();/'; }
alwayswait() { sed 's/if (room < 0 || room >= need || !RemoveOtherTags()) return room;/if (room < 0 || room >= need) return room; RemoveOtherTags();/'; }
reasonlost() { sed 's/NSString \*say = getEngine \&\& noEngine.length ? noEngine : /NSString *say = noEngine.length \&\& 0 ? noEngine : /'; }
looknoroom() { sed 's/ : room >= 0 \&\& room < need \&\& !OtherTags(NO) ? RoomSentence(need, room, NO)/ : room < need \&\& 0 ? @""/'; }
failsilent() { sed 's/    return say ?: \[NSString stringWithFormat:@"ok %d rebuilt, 0 failed", done\];/    (void)say; return [NSString stringWithFormat:@"ok %d rebuilt, 0 failed", done];/'; }
oldlinked() { sed 's/if (!\[now isEqualToString:target\] \&\& MSBD_WEBAPPS_SHIPPED \&\& !IsThisTemplate(e, stamp)) WLog/if (stamp \&\& 0) WLog/'; }
looknorebuild() { sed 's/\*old = registerApps \&\& MSBD_WEBAPPS_SHIPPED ? RebuildOld(rec, target, NULL) : nil;/*old = nil;/'; }
mtf "563: a web app's programs not flushed before the old one goes" signnoflush
mtf "563: flushed before ldid changes them" signflushearly
mtf "563: a flush that fails taken for good" signflushfails
mtf "563: the engine copied from Reynard not flushed" copynoflush
mtf "563: a file of the copy that can't be flushed taken for good" copyflushfails
mtf "544 E1: an earlier pin's engine keeps the room the new one needs (no web app opens after the update)" oldblocks
mtf "544 E1: room given back a moment late not waited for" nolatewait
mtf "544 E1: every refusal waits 5 s, also with nothing deleted" alwayswait
mtf "544 E1: the real reason lost at the start" reasonlost
mtf "544 E1: Settings' look hides that storage is short" looknoroom
mtf "544 E2: an app that could not be rebuilt goes unsaid" failsilent
mtf "544 E2: an app that was not rebuilt linked to the new engine" oldlinked
mtf "544 E2: Settings' look never tries again" looknorebuild
mtf "306: sizes measures while an add or a delete holds the lock" sizesnolock
mtf "306: sizes leaves the Helper's container out of Documents & Data" sizesnohelper
mtf "358a: shared Safe Browsing cache left behind when the engine goes" nosbclean
if [ $MODE = main ]; then
  for k in $(seq $PARTS); do
    grep -qx "exec bash \"\$(dirname \"\$0\")/test-webapptool.sh\" --part $k/$PARTS" "test-webapptool-mtf$k.sh" 2>/dev/null || { echo "FAIL  test-webapptool-mtf$k.sh does not run part $k of $PARTS"; fails=1; }
  done
  [ "$(ls test-webapptool-mtf*.sh | grep -c .)" = $PARTS ] || { echo "FAIL  not $PARTS part files: $(ls test-webapptool-mtf*.sh | tr '\n' ' ')"; fails=1; }
  [ $fails = 0 ] && echo "PASS  the $n made-to-fail copies all differ from main.m; test-webapptool-mtf1.sh to -mtf$PARTS.sh run them"
else
  if [ $ran = 0 ]; then echo "FAIL  part $K of $N has no copy to run"; fails=1; else echo "      $ran of $n made-to-fail copies run here"; fi
fi
[ $fails = 0 ] && echo "test-webapptool: all checks pass" || { echo "test-webapptool: checks FAILED"; exit 1; }
