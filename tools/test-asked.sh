#!/bin/bash
# FEATURE: root-helper
# test-asked.sh: how Settings, Finder, the menus and the Dock ask the root helper (common/Asked.h, 1.9.5.1): one small file per question in a folder no
# app can write, taken away before it is acted on. The real files with that folder moved into a stand-in one (test-asked.m), the places that ask and
# read, and copies with one thing broken, which must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-asked.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT; bad=0; N=0
FILES="common/Asked.h common/SSHSwitch.h common/DriveEject.h common/ICleaner.h common/InstallAnyway.h common/WebAppRecord.h macsettings/sshtoggled/main.m macsettings/MacSettings.x
ccmodule/MSBDSSHModule.m statusbar/MSBDNativeWindowFinder.m statusbar/MSBDWebAppDock.m statusbar/MSBDAppMenusHost.x statusbar/MSBDWebAppHome.m statusbar/macstatusbarprefs/MSBWebAppsController.m"
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
order() { awk -v a="$1" -v b="$2" 'index($0, a) && !x {x=NR} index($0, b) && !y {y=NR} END {exit !(x && y && x < y)}'; }   # the first text before the second one
row() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
one() {   # folder: the tree's files in it
  local d="$1" n; local M="$d/macsettings/sshtoggled/main.m" F="$d/statusbar/MSBDNativeWindowFinder.m"
  mkdir -p "$d/c" "$d/s/Caches"; cp "$d/common/SSHSwitch.h" "$d/c/"; sed "s,\"/var/mobile/Library/Caches/,\"$d/s/Caches/," "$d/common/Asked.h" > "$d/c/Asked.h"
  { fn "$M" 'static NSDictionary *Asked(const char *kind, CFStringRef key, BOOL *old) {'; fn "$M" 'static int SSHWanted(void) {'; } > "$d/c/taken.h"
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -I"$d/c" -framework Foundation -o "$d/t" test-asked.m 2> "$d/cc" || { grep -m5 error "$d/cc"; return 99; }
  "$d/t"; n=$?
  row "the place: a folder of its own in the user's caches" "grep -qF '#define kMSBDAskedParent \"/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock\"' $d/common/Asked.h && grep -qF '#define kMSBDAskedDir    kMSBDAskedParent \"/asked\"' $d/common/Asked.h"
  row "nobody asks through the settings any more, and nobody but the helper looks there" "[ -z \"\$(cd $d && grep -nE '(kMSBDEjectRequestKey|kMSBDICleanRequestKey|kMSBDInstallRequestKey|kMSBDWebAppRequestKey)' statusbar/*.m statusbar/macstatusbarprefs/*.m common/*.h | grep -v ':#define ')\" ]"
  local k h
  for k in 'kMSBDAskEject|kMSBDEjectRequestKey|static void EjectRequest(NSString *why) {|MSBDEjectRequestFrom(v,' 'kMSBDAskInstall|kMSBDInstallRequestKey|static void InstallAnywayRequest(NSString *why) {|MSBDInstallRequestFrom(v,' \
           'kMSBDAskIClean|kMSBDICleanRequestKey|static void ICleanRequest(NSString *why) {|MSBDICleanRequestFrom(v,' 'kMSBDAskWebApp|kMSBDWebAppRequestKey|static void WebAppRequest(NSString *why) {|MSBDWebAppRequestFrom(v,'; do
    IFS='|' read -r k1 k2 h k4 <<< "$k"; fn "$M" "$h" > "$d/fn"
    local said='bad = @MSBDAskedOldLine; }'; [ "$k1" = kMSBDAskInstall ] && said='bad = @"no helper: " MSBDAskedOldLine; }'   # (Finder of 1.9.4 and 1.9.5 has words of its own for that beginning)
    row "the helper takes a question from there and refuses one of the version before (${k1#kMSBDAsk})" "grep -qF 'NSDictionary *v = Asked($k1, CFSTR($k2), &old);' $d/fn && ! grep -q 'CFPreferences' $d/fn && grep -qF 'if (good && old) { good = NO; $said' $d/fn && order '$k4' 'if (good && old)' < $d/fn && order 'if (good && old)' 'if (!good' < $d/fn"
  done
  row "Finder's eject, Install Anyway and iCleaner put it there before they post" "fn $F 'static NSString *DMDriveEjectAsk(NSString *root) {' | order 'MSBDAskedPut(kMSBDAskEject, ' 'notify_post(kMSBDEjectRequestName)' && fn $F 'static NSString *DMFinderInstallAsk(NSString *op, NSDictionary *info) {' | order 'MSBDAskedPut(kMSBDAskInstall, ' 'notify_post(kMSBDInstallRequestName)' && fn $F 'static NSString *DMICleanAsk(void) {' | order 'MSBDAskedPut(kMSBDAskIClean, ' 'notify_post(kMSBDICleanRequestName)'"
  row "  ... and take back what was never answered" "fn $F 'static NSString *DMDriveEjectAsk(NSString *root) {' | grep -qF 'MSBDAskedTakeBack(kMSBDAskEject, (__bridge CFStringRef)rid);' && fn $F 'static NSString *DMICleanAsk(void) {' | grep -qF 'MSBDAskedTakeBack(kMSBDAskIClean, (__bridge CFStringRef)rid);' && fn $d/common/DriveEject.h 'static inline NSString *MSBDEjectAskHelper(NSString *root) {' | grep -qF 'MSBDAskedTakeBack(kMSBDAskEject, (__bridge CFStringRef)rid);'"
  row "Settings' own eject the same way" "fn $d/common/DriveEject.h 'static inline NSString *MSBDEjectAskHelper(NSString *root) {' | order 'MSBDAskedPut(kMSBDAskEject, ' 'notify_post(kMSBDEjectRequestName)'"
  row "Web Apps in Settings and in SpringBoard: one at a time, then the post" "fn $d/statusbar/macstatusbarprefs/MSBWebAppsController.m '- (void)put:(NSDictionary *)req tries:(int)n {' > $d/fn && order 'if (MSBDAskedWaiting(kMSBDAskWebApp) && n < 12) {' 'MSBDAskedPut(kMSBDAskWebApp, ' < $d/fn && order 'MSBDAskedPut(kMSBDAskWebApp, ' 'notify_post(kMSBDWebAppRequestName)' < $d/fn && fn $d/statusbar/MSBDWebAppDock.m '__attribute__((visibility(\"hidden\"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) {' > $d/fn && order 'if (MSBDAskedWaiting(kMSBDAskWebApp)) return nil;' 'MSBDAskedPut(kMSBDAskWebApp, ' < $d/fn && order 'MSBDAskedPut(kMSBDAskWebApp, ' 'notify_post(kMSBDWebAppRequestName)' < $d/fn"
  row "a question that can't be put there: said at once, no post, no wait (Finder, Settings' eject)" "fn $F 'static NSString *DMDriveEjectAsk(NSString *root) {' > $d/fn && order 'if (!MSBDAskedPut(kMSBDAskEject, (__bridge CFDictionaryRef)req)) { if (token) notify_cancel(token); return @MSBDAskedNotPut; }' 'notify_post(kMSBDEjectRequestName)' < $d/fn && fn $F 'static NSString *DMICleanAsk(void) {' | order 'if (!MSBDAskedPut(kMSBDAskIClean, (__bridge CFDictionaryRef)req)) { if (token) notify_cancel(token); return @MSBDAskedNotPut; }' 'notify_post(kMSBDICleanRequestName)' && fn $F 'static NSString *DMFinderInstallAsk(NSString *op, NSDictionary *info) {' | order 'if (!MSBDAskedPut(kMSBDAskInstall, (__bridge CFDictionaryRef)req)) return @MSBDAskedNotPut;' 'notify_post(kMSBDInstallRequestName)' && fn $d/common/DriveEject.h 'static inline NSString *MSBDEjectAskHelper(NSString *root) {' | order 'if (!MSBDAskedPut(kMSBDAskEject, (__bridge CFDictionaryRef)req)) { if (token != NOTIFY_TOKEN_INVALID) notify_cancel(token); return @MSBDAskedNotPut; }' 'notify_post(kMSBDEjectRequestName)'"
  row "  ... and in Web Apps and SpringBoard" "fn $d/statusbar/macstatusbarprefs/MSBWebAppsController.m '- (void)put:(NSDictionary *)req tries:(int)n {' | awk '/if \\(!MSBDAskedPut\\(kMSBDAskWebApp, /{p=1} p && /say:@MSBDAskedNotPut/{s=1} s && /return;/{r=1} r && /notify_post\\(kMSBDWebAppRequestName\\)/{print \"ok\"; exit}' | grep -q ok && fn $d/statusbar/MSBDWebAppDock.m '__attribute__((visibility(\"hidden\"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) {' | order 'if (!MSBDAskedPut(kMSBDAskWebApp, (__bridge CFDictionaryRef)req)) return nil;' 'notify_post(kMSBDWebAppRequestName)'"
  row "Install Anyway and web apps: taken back too when nobody answered" "fn $F 'static NSString *DMFinderInstallAsk(NSString *op, NSDictionary *info) {' | order 'notify_post(kMSBDInstallRequestName)' 'MSBDAskedTakeBack(kMSBDAskInstall, (__bridge CFStringRef)rid);' && grep -qF 'MSBDAskedTakeBack(kMSBDAskWebApp, (__bridge CFStringRef)rid); done(@\"error: ' $d/statusbar/MSBDWebAppHome.m && grep -qF 'MSBDAskedTakeBack(kMSBDAskWebApp, (__bridge CFStringRef)_rid);' $d/statusbar/macstatusbarprefs/MSBWebAppsController.m"
  row "the helper reads as the user, never as root" "fn $M 'static NSDictionary *Asked(const char *kind, CFStringRef key, BOOL *old) {' | grep -qF 'AsMobile(^BOOL{ d = CFBridgingRelease(MSBDAskedTake(kind, getuid() ? getuid() : 501)); return YES; });' && [ \$(grep -c 'MSBDAskedTake(' $M) = 1 ]"
  row "SSH: the helper's start changes nothing by itself, a wish that came while it was away is looked at" "awk '/^int main/,0' $M | order 'writeState(sshdLoaded());' 'if (MSBDAskedWaiting(kMSBDAskSSH)) SSHRequest();' && [ \$(grep -c 'apply(w)' $M) = 1 ] && ! grep -q 'CFPreferencesCopyValue(CFSTR(\"sshWanted\")' $M"
  row "SSH: a look that finds no wish switches nothing" "fn $M 'static void SSHRequest(void) {' | grep -qF 'int w = SSHWanted(); if (w >= 0) apply(w); else writeState(sshdLoaded());'"
  row "  ... every question's file and one being taken" "fn $M 'static void Uninstall(void) {' | grep 'rmdir(kMSBDAskedDir)' | grep -F '@kMSBDAskSSH, @kMSBDAskEject, @kMSBDAskInstall, @kMSBDAskIClean, @kMSBDAskWebApp, @kMSBDAskLines, @kMSBDAskArchive]' | grep -qF 'unlink(kMSBDAskedTaking);' && [ \$(grep -c '^#define kMSBDAsk[A-Z][A-Za-z]* *\"' $d/common/Asked.h) = 7 ]"
  row "removing the package takes the place away, as the user" "fn $M 'static void Uninstall(void) {' | grep 'rmdir(kMSBDAskedDir)' | grep -q '^    AsMobile('"
  return $n; }
tree() { mkdir -p "$1" && ( cd .. && tar cf - $FILES ) | tar xf - -C "$1"; }
tree "$W/new"; one "$W/new" || bad=1
echo "-- made-to-fail copies"
mtf() { N=$((N + 1)); local d="$W/m$N"; tree "$d"; cp "$d/$2" "$d/was"; perl -0pi -e "$3" "$d/$2"; cmp -s "$d/was" "$d/$2" && { echo "FAIL  '$1' changed nothing" > "$W/r$N"; return; }
  ( one "$d" > "$d/o" 2>&1; r=$?; if [ $r = 99 ]; then echo "FAIL  '$1' did not build"; head -3 "$d/o"; elif [ $r -gt 0 ]; then echo "ok    $1: $r row(s) fail"; else echo "FAIL  '$1' passes"; fi ) > "$W/r$N" 2>&1 & [ $((N % 4)) = 0 ] && wait; }
A=common/Asked.h; M=macsettings/sshtoggled/main.m
mtf "another place"                           $A 's/(kMSBDAskedParent ")\/var\/mobile/$1\/var\/jb\/var\/mobile/'
mtf "a link followed"                          $A 's/O_RDONLY \| O_NOFOLLOW/O_RDONLY/'
mtf "a pipe waited for"                        $A 's/O_NOFOLLOW \| O_NONBLOCK/O_NOFOLLOW/; s/S_ISREG\(st\.st_mode\) && //'
mtf "anybody's file read"                      $A 's/ && st\.st_uid == owner//'
mtf "a second name of a file read"             $A 's/ && st\.st_nlink == 1//'
mtf "left in its place after the look"         $A 's/rename\(path, kMSBDAskedTaking\) != 0\) return NULL;/access(path, F_OK) != 0) return NULL;/; s/MSBDAskedReadAt\(kMSBDAskedTaking, owner\);/MSBDAskedReadAt(path, owner);/; s/if \(unlink\(kMSBDAskedTaking\) != 0\)/if (0)/'
mtf "readable for everybody"                   $A 's/kMSBDAskedDir, 0700/kMSBDAskedDir, 0755/'
mtf "a half question put there"                $A 's/ok = fd >= 0 && write\(fd, CFDataGetBytePtr\(d\), \(size_t\)n\) == \(ssize_t\)n;/ok = fd >= 0; if (ok) write(fd, CFDataGetBytePtr(d), (size_t)n);/'
mtf "another one's question taken back"        $A 's/if \(id && CFEqual\(id, rid\)\)/if (id)/'
mtf "an old SSH wish acted on"                 $A 's/now - t <= kMSBDAskSSHMaxAge && //'
mtf "SSH switched by the setting"              $M 's/(static int SSHWanted\(void\) \{[^\n]*\n)/$1    CFTypeRef s = CFPreferencesCopyValue(CFSTR("sshWanted"), CFSTR("x"), CFSTR("mobile"), kCFPreferencesAnyHost); if (s) return CFEqual(s, kCFBooleanTrue);\n/'
mtf "one of the version before acted on"       $M 's/    if \(good && old\) \{ good = NO; bad = \@MSBDAskedOldLine; \}\n//'
mtf "Install Anyway's refusal in words old Finder has none for" $M 's/bad = \@"no helper: " MSBDAskedOldLine;/bad = \@MSBDAskedOldLine;/'
mtf "posted though nothing was put there (SSH)" common/SSHSwitch.h 's/if \(put\) notify_post\(kMSBDSSHAskNote\);/notify_post(kMSBDSSHAskNote);/'
mtf "waited for though nothing was put there"   statusbar/MSBDNativeWindowFinder.m 's/if \(!MSBDAskedPut\(kMSBDAskInstall, \(__bridge CFDictionaryRef\)req\)\) return \@MSBDAskedNotPut;/MSBDAskedPut(kMSBDAskInstall, (__bridge CFDictionaryRef)req);/'
mtf "Install Anyway left there unanswered"      statusbar/MSBDNativeWindowFinder.m 's/    MSBDAskedTakeBack\(kMSBDAskInstall, [^\n]*\n//'
mtf "one being taken left after a removal"      $M 's/ unlink\(kMSBDAskedTaking\); return rmdir/ return rmdir/'
mtf "SSH switched by a look that finds no wish" $M 's/if \(w >= 0\) apply\(w\); else writeState\(sshdLoaded\(\)\);/apply(w);/'
mtf "one of the version before not known"      $M 's/    \*old = YES;\n//'
mtf "one of the version before left there"     $M 's/    CFPreferencesSetValue\(key, NULL, dom, CFSTR\("mobile"\), kCFPreferencesAnyHost\);\n//'
mtf "read as root"                             $M 's/AsMobile\(\^BOOL\{ (d = CFBridgingRelease\(MSBDAskedTake\([^;]*;) return YES; \}\);/$1/'
mtf "SSH posted before the wish is there"      common/SSHSwitch.h 's/    int put = (MSBDAskedPut\(kMSBDAskSSH, wish\);)\n    CFRelease\(wish\); CFRelease\(at\);\n/    CFRelease(at);\n/; s/    if \(put\) (notify_post\(kMSBDSSHAskNote\);)\n/    $1 MSBDAskedPut(kMSBDAskSSH, wish); CFRelease(wish);\n/'
wait; for i in $(seq 1 $N); do cat "$W/r$i"; grep -q "^FAIL" "$W/r$i" && bad=1; done
[ $bad = 0 ] && echo "PASS  test-asked" || echo "FAIL  test-asked"; exit $bad
