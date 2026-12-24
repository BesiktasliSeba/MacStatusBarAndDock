#!/bin/bash
# FEATURE: finder-native
# Mac test of Install Anyway (1.9.4, KT 23 Dec): the part for installd as it is built (installanyway/InstallAnyway.m) in a stand-in process -- Apple's
# answer first, the permit for one app and version, and above all the start mark: a start that fails once can never stop installs twice. That check
# is itself checked: the same part without its look at the mark must fail it. Then the shared rules and the wiring.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
FL=(-fobjc-arc -Wall -Werror -framework Foundation)
part() { clang "${FL[@]}" -DMSBD_IA_TEST=1 -dynamiclib -undefined dynamic_lookup "$1/installanyway/InstallAnyway.m" -o "$2"; }
mkdir -p "$W/blind/installanyway" "$W/blind/common"
cp ../installanyway/InstallAnyway.m "$W/blind/installanyway/"
sed -e 's/lstat(p, &st) == 0) return 1;/lstat(p, \&st) == 0) return 0;/' -e 's/O_CREAT | O_EXCL | O_NOFOLLOW/O_CREAT | O_NOFOLLOW/' ../common/InstallAnywayMark.h > "$W/blind/common/InstallAnywayMark.h"
cmp -s ../common/InstallAnywayMark.h "$W/blind/common/InstallAnywayMark.h" && { echo "FAIL  the part without its look at the mark could not be made"; exit 1; }
part .. "$W/part.dylib" & part "$W/blind" "$W/blind.dylib" & clang "${FL[@]}" test-installanyway.m -o "$W/t" & wait %1; wait %2; wait %3
mkdir "$W/rules"; "$W/t" rules "$W/rules"
fails=0
fresh() { rm -rf "$W/d"; mkdir -p "$W/d/one" "$W/d/two"; }
permit() { rm -f "$W/d/permit"; printf 'install-anyway 1\n%s\n%s\n%s\n' "$1" "$2" "$(($(date +%s) + $3))" > "$W/d/permit"; chmod 644 "$W/d/permit"; }
want() { local got rc=0; got=$("$W/t" host "$W/${PART:-part}.dylib" "$W/d" com.example.new 7.1 2>/dev/null) || rc=$?; [ $rc -gt 128 ] && got="crashed"
  if [ "$got" = "$2" ]; then echo "PASS  $1"; else echo "FAIL  $1: '$got' instead of '$2'"; fails=1; fi; }
AS_APPLE="state 1 refused fits marks 0"; ANYWAY="state 1 passed fits marks 0"; OFF="state 2 refused fits marks 1"
# ---- Apple's answer, and the permit ----
fresh; want "no permit: Apple's no with Apple's reason, its yes as ever, no mark left" "$AS_APPLE"
permit com.example.new 7.1 500; want "the permit for this app and version: installed" "$ANYWAY"
permit com.example.new 7.1 500; want "... and again within its time (iPadOS may ask twice for one install)" "$ANYWAY"
permit com.example.other 7.1 500; want "another app's permit" "$AS_APPLE"
permit com.example.new 7.2 500; want "another version's permit" "$AS_APPLE"
permit com.example.new 7.1 -1; want "a permit whose time is over" "$AS_APPLE"
permit com.example.new 7.1 90000; want "a permit for longer than one can be" "$AS_APPLE"
permit com.example.new 7.1 500; printf 'more\n' >> "$W/d/permit"; want "a permit with something added" "$AS_APPLE"
permit com.example.new 7.1 500; chmod 666 "$W/d/permit"; want "a permit others may write" "$AS_APPLE"
permit com.example.new 7.1 500; mv "$W/d/permit" "$W/d/real"; ln -s "$W/d/real" "$W/d/permit"; want "a link to a permit" "$AS_APPLE"
permit com.example.new 7.1 500; OWNER=0 want "a permit that is not root's" "$AS_APPLE"
# ---- the start mark ----
permit com.example.new 7.1 500
CRASH=start want "a start that fails" "crashed"
CRASH=start want "the next start does nothing at all, whatever is wrong with ours: installs work as Apple's, even with a permit" "$OFF"
want "... and every one after it" "$OFF"
rm "$W/d/one/msbd-install-anyway.start"; want "the mark taken away (the switch off and on): it works again" "$ANYWAY"
CRASH=permit want "a failure at the permit" "crashed"
CRASH=permit want "... is not met twice either" "$OFF"
fresh; permit com.example.new 7.1 500; chmod 555 "$W/d/one"; want "the first folder can't be written: the second" "$ANYWAY"
CRASH=start want "... a failed start there" "crashed"; want "... is found there" "$OFF"; chmod 755 "$W/d/one"
fresh; permit com.example.new 7.1 500; chmod 555 "$W/d/one" "$W/d/two"; want "no folder for a mark: nothing at all" "state 4 refused fits marks 0"; chmod 755 "$W/d/one" "$W/d/two"
fresh; SHAPE=other want "a method of another shape: left alone" "state 3 marks 0"
# ---- the check above, made to fail: the part without its look at the mark fails a second time ----
fresh; permit com.example.new 7.1 500; export PART=blind
CRASH=start want "without the look at the mark: the first start fails" "crashed"
CRASH=start want "without the look at the mark: the second one fails too (what the mark is for)" "crashed"
unset PART
# ---- the wiring ----
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
H=../macsettings/sshtoggled/main.m; F=../statusbar/MSBDNativeWindowFinder.m; I=../installanyway/InstallAnyway.m
READY=$(fn 'static NSString *InstallPartReady(void) {' $H); REQ=$(fn 'static void InstallAnywayRequest(NSString *why) {' $H)
check "the mark is written before the part's first step, and no code of its runs earlier" \
  "[ \$(grep -c '__attribute__((constructor))' $I) = 1 ] && ! grep -q '+ (void)load\|+(void)load\|%ctor' $I && fn '__attribute__((constructor)) static void IAStart(void) {' $I | awk '/MSBDIAMarkBegin/{a=NR} /objc_getClass|autoreleasepool/{if(!b)b=NR} END{exit !(a && b > a)}'"
check "two methods, no more: the lowest iPadOS and the model" "[ \$(grep -c 'method_setImplementation(' $I) = 1 ] && [ \$(grep -o 'method_setImplementation(' $I | wc -l) = 2 ] && [ \$(grep -o 'IAMethod(c, @\"[^\"]*\")' $I | sort | tr '\n' ' ' | tr -d ' ') = 'IAMethod(c,@\"isApplicableToCurrentOSVersionWithError:\")IAMethod(c,@\"thinningMatchesCurrentDeviceWithError:\")' ]"
check "for installd alone, on its own class" "[ \$(grep -c '^#define IA_CLASS \"MIBundle\"\$' $I) = 1 ] && [ \"\$(tr -d ' \n' < ../installanyway/MacInstallAnyway.plist)\" = '{Filter={Executables=(\"installd\");};}' ]"
check "the package keeps the part out of the tweak folder, and no script of it touches installd" \
  "grep -q 'mv -f \"\$\$D/MacInstallAnyway.dylib\" \"\$\$D/MacInstallAnyway.plist\" \"\$\$P/\"' ../Makefile && ! grep -v '^#' ../layout/DEBIAN/postinst ../layout/DEBIAN/preinst | grep -q 'installd\|MacInstallAnyway' && ! grep -q INSTALL_TARGET_PROCESSES.*= ../installanyway/Makefile"
check "the part goes in at a confirmed request, or is renewed where it is already" "[ \$(grep -c 'MSBDInstallPartPut(' $H) = 2 ] && grep -q 'MSBDInstallPartPut' <<< \"\$READY\" && fn 'static void InstallAnywayAtStart(BOOL again) {' $H | awk '/InPlace\(@TWEAKDIR\)\) return;/{a=NR} /MSBDInstallPartPut/{b=NR} END{exit !(a && b > a)}'"
check "installd is started again in that one place, only while it has nothing to do and the part wasn't up" \
  "[ \$(grep -c 'com.apple.mobile.installd' $H) = 1 ] && awk '/MarkFound/{if(!m)m=NR} /return @\"ok\";   \/\/ \(not running/{a=NR} /InstalldIdle\(pid\)\) return/{b=NR} /kill\(old, SIGTERM\)/{c=NR} END{exit !(m && a > m && b > a && c > b)}' <<< \"\$READY\""
check "the permit is written only with the part up, after the switch was read" "awk '/InstallSwitchOn/{a=NR} /InstallPartReady\(\)/{b=NR} /hasPrefix:@\"ok\"\] && !InstallPermit/{c=NR} END{exit !(a && b > a && c > b)}' <<< \"\$REQ\""
check "everything goes with the switch, a removal and a downgrade" \
  "fn 'static void InstallSwitchLook(NSString *why) {' $H | grep -q 'if (!InstallSwitchOn()) InstallPartOut(why);' && fn 'static void Uninstall(void) {' $H | grep -q 'InstallPartOut(@\"removal\")' && grep -A2 'lt 1.9.4~' ../layout/DEBIAN/prerm | grep -q -- '--install-anyway-out'"
check "Finder asks for a permit only from the Install Anyway button, and gives it back when the install has ended" \
  "[ \$(grep -c 'DMFinderInstallAsk(@\"permit\"' $F) = 1 ] && [ \$(grep -c 'DMFinderInstallAsk(@\"done\"' $F) = 1 ] && fn 'static BOOL DMFinderInstallOpen(NSString *path, DMFinderWindow *w) {' $F | grep -q 'info = anyway ? ipa\[@\"info\"\] : nil;'"
check "one switch, the same key and note in Settings, Finder and the helper" \
  "python3 -I -c \"import plistlib,sys; it=[x for x in plistlib.load(open('../statusbar/macstatusbarprefs/Resources/Desktop.plist','rb'))['items'] if x.get('key')=='finderInstallAnyway']; sys.exit(0 if len(it)==1 and it[0]['default'] is True and it[0]['PostNotification']=='com.besiktasliseba.macstatusbar.finder.pref' else 1)\" && grep -q 'kMSBDInstallSwitchKey   \"finderInstallAnyway\"' ../common/InstallAnyway.h && grep -q 'kMSBDInstallSwitchNote  \"com.besiktasliseba.macstatusbar.finder.pref\"' ../common/InstallAnyway.h"
# ---- whether it is there at all: one line, common/InstallAnywayOffer.h ----
{ printf '#import <Foundation/Foundation.h>\n#import "%s/common/InstallAnyway.h"\n' "$(cd .. && pwd)"; fn 'static BOOL InstallSwitchOn(void) {' $H; echo 'int main(void) { printf("%d", InstallSwitchOn()); return 0; }'; } > "$W/on.m"
on() { clang "${FL[@]}" "$@" "$W/on.m" -o "$W/on" && "$W/on"; }
R=$(sed -n 's/^#define MSBD_INSTALL_ANYWAY_RELEASE \([01]\).*/\1/p' ../common/InstallAnywayOffer.h 2>/dev/null)
got="$(on -DDEBUG)$(on)$(on -DMSBD_INSTALL_ANYWAY_SHIPPED=0)$(on -DMSBD_INSTALL_ANYWAY_SHIPPED=1)"
check "the root helper takes a request in a debug build and where the line says so, nowhere else (release builds now: $R)" "[ -n '$R' ] && [ '$got' = '1${R}01' ]"
check "... and refuses it before anything is done; a part from another build goes at the helper's start" \
  "awk '/InstallSwitchOn\(\)\) \{ InstallWriteAnswer\(rid, @\"error: /{a=NR} /gInstallBusy = 1;/{b=NR} END{exit !(a && b > a)}' <<< \"\$REQ\" && fn 'static void InstallAnywayAtStart(BOOL again) {' $H | grep -q 'if (!InstallSwitchOn()) InstallPartOut('"
P=../statusbar/macstatusbarprefs/MSBRootListController.m
check "Finder, the helper, the page and the search all go by that one line" \
  "[ \$(cat $F $H $P ../common/OwnPageState.h | grep -c 'MSBD_INSTALL_ANYWAY_SHIPPED') = 4 ] && fn 'static BOOL DMFinderInstallAnywayOn(void) {' $F | grep -q 'if (!MSBD_INSTALL_ANYWAY_SHIPPED) return NO;' && grep -q '    s.installAnywayOff = !MSBD_INSTALL_ANYWAY_SHIPPED;' ../common/OwnPageState.h && fn '- (NSArray *)msb_desktopInstallAnywayRow:(NSArray *)specs {' $P | grep -q 'if (MSBD_INSTALL_ANYWAY_SHIPPED) return specs;' && grep -q '_specifiers = \[\[self msb_desktopInstallAnywayRow:_specifiers\] mutableCopy\];' $P && ! grep -rn 'MSBD_INSTALL_ANYWAY_SHIPPED\|MSBD_INSTALL_ANYWAY_RELEASE' .. --include=Makefile"
[ $fails = 0 ] && echo "test-installanyway: pass" || { echo "test-installanyway: FAILED"; exit 1; }
