#!/bin/bash
# FEATURE: root-helper
# test-rootwrites.sh -- the programs of the package that run as root, and its scripts, write by name only in root's own folders (tools/rootwrites.py;
# the rule: Hardening 3d-2, macsettings/sshtoggled/main.m). The tree must be clean; copies with one place changed must be found, among them the
# answer file as it was written up to 1.9.5. Reading only: nothing is compiled or run.
set -u
cd "$(dirname "$0")/.." || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-rootwrites.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
bad=0
scan() { python3 -I tools/rootwrites.py "$@"; }
if out=$(scan); then echo "PASS  $out"; else echo "$out"; echo "FAIL  the tree"; bad=1; fi
DIRS="macsettings/sshtoggled common webapps/helper chargehelper ejecthelper tvpointerhelper archivehelper layout/DEBIAN"
N=0
# a copy with one place changed: name, program looked at, file, perl -0 expression, what the finding must say
copy() {
  N=$((N + 1)); local t="$W/$N" n="$1"
  ( mkdir -p "$t" && tar cf - $DIRS | tar xf - -C "$t" && cp tools/rootwrites-known.txt "$t/known"
    [ "$n" = "a chown excused by the list" ] && printf '%s\n' "$M | X | chown | \"/var/mobile/x\" | no" >> "$t/known"
    cp "$t/$3" "$W/$N.was"; perl -0pi -e "$4" "$t/$3"
    if cmp -s "$t/$3" "$W/$N.was"; then echo "FAIL  '$n': the change did not apply (test out of date)"
    else
      if [ "$2" = all ]; then o=$(scan --root "$t" --known "$t/known"); else o=$(scan --root "$t" --known "$t/known" --only "$2"); fi; r=$?
      if [ $r = 1 ] && printf '%s\n' "$o" | grep -qE "$5"; then echo "ok    found: $n"; else echo "FAIL  '$n' was not found (rc $r)"; printf '%s\n' "$o" | tail -3; fi
    fi ) > "$W/$N.out" 2>&1 &
  [ $((N % 3)) = 0 ] && wait
}
M=macsettings/sshtoggled/main.m; A=macsettings/sshtoggled/AsidReading.h; WA=webapps/helper/main.m
copy "the address-space answer as it was up to 1.9.5" sshtoggled $A 's/    AsidWriteAnswer\(d\);\n/    const char *dir = MSBD_ADVDIAG_CACHE_DIR; struct stat st;\n    if (lstat(dir, &st) != 0) { if (mkdir(dir, 0755) == 0) chown(dir, 501, 501); }\n    NSString *tmp = [NSString stringWithFormat:@"%s.%d.tmp", MSBD_ASID_OLD_PATH, getpid()];\n    if (![d writeToFile:tmp atomically:NO]) return;\n    chown(tmp.fileSystemRepresentation, 501, 501); chmod(tmp.fileSystemRepresentation, 0644);\n    rename(tmp.fileSystemRepresentation, MSBD_ASID_OLD_PATH);\n/' '^rootwrites: .* 7 finding'
copy "its folder one of the user's" sshtoggled common/AdvDiag.h 's/(#define MSBD_ASID_DIR +)"[^"]*"/$1MSBD_ADVDIAG_CACHE_DIR/' '^USER .*AsidWriteAnswer  rename'
copy "another answer in a folder of the user's" sshtoggled common/DriveEject.h 's/(#define kMSBDEjectAnswerFile +)"[^"]*"/$1"\/var\/mobile\/Library\/Caches\/eject-answer"/' '^USER .*EjectWriteAnswer  rename'
copy "a write no longer as the user" sshtoggled $M 's/AsMobile\(\^BOOL\{ return \[record writeToFile:\@CHOICYRECORD atomically:YES\]; \}\);/[record writeToFile:\@CHOICYRECORD atomically:YES];/' '^USER .*writeToFile: @CHOICYRECORD'
copy "a shared function called as root in one place" sshtoggled $M 's/AsMobile\(\^BOOL\{ (d = CFBridgingRelease\(MSBDAskedTake\([^;]*;) return YES; \}\);/$1/' '^USER .*MSBDAskedTake  rename'
copy "a name that comes through two functions" msbdwebapp $WA 's/\nint main\(int argc, char \*\*argv\) \{/\nstatic void Own(NSString *p) { ChownTree(p); }\nint main(int argc, char **argv) { Own([R(\@"\/var\/mobile\/Library") stringByAppendingPathComponent:\@"x"]);/' '^USER .*ChownTree  lchown'
copy "a name nobody can follow" msbdcharge chargehelper/main.m 's/\nint main\((.*?)\) \{/\nint main($1) { chmod(getenv("X"), 0644);/s' '^UNKNOWN .*main  chmod getenv'
copy "a write by name in the eject's program" msbdeject ejecthelper/main.m 's/\nint main\((.*?)\) \{/\nint main($1) { FILE *f = fopen("\/var\/jb\/var\/mobile\/x", "w"); if (f) fclose(f);/s' '^USER .*main  fopen'
copy "a copy in a package script" scripts layout/DEBIAN/postinst 's/\n    if \[ "\$kept" = 0 \]; then /\n    cp \/var\/jb\/x "\$QS"\n    if [ "\$kept" = 0 ]; then /' '^USER .*postinst.*  cp '
copy "an owner given in a package script" scripts layout/DEBIAN/postrm 's/\n    P=(\S+)\n/\n    P=$1\n    chown -R mobile "\$P"\n/' '^USER .*postrm.*  chown '
copy "a program the scan does not know" scripts tvpointerhelper/Makefile 's/msbdtvpointer_INSTALL_PATH/msbdother_INSTALL_PATH/' '^PROBLEM .*msbdother'
copy "a line of the list that fits nothing" all known 's/\z/chargehelper\/main.m | main | chmod | nothing | gone\n/' '^STALE '
copy "a line of the list for a call that is not there twice" all known 's/(\n(macsettings\/sshtoggled\/main\.m \| InstallMarkFolder[^\n]*))/$1$1/' '^STALE '
# ways to write that are easy to miss: each put into main.m (or a script) beside the real code
say() { copy "$1" sshtoggled $M 's/\nint main\(int argc, char \*\*argv\) \{/\n'"$2"'\nint main(int argc, char **argv) {/' "$3"; }
say "in a method" '\@implementation T\n- (void)keep:(NSData *)d at:(NSString *)p { [d writeToFile:\@"\/var\/mobile\/x" atomically:YES]; }\n\@end' '^USER .*-keep:at:  writeToFile:'
say "in a define" '#define T(p) do { chmod(p, 0644); } while (0)\nstatic void X(void) { T("\/var\/mobile\/x"); }' '^USER .*T  chmod'
say "a link made by its name" 'static void X(void) { [[NSFileManager defaultManager] createSymbolicLinkAtPath:\@"\/var\/mobile\/x" withDestinationPath:\@"\/usr\/lib\/y" error:nil]; }' '^USER .*createSymbolicLinkAtPath:'
say "a copy by clonefile" 'static void X(void) { clonefile("\/usr\/lib\/y", "\/var\/mobile\/x", 0); }' '^USER .*clonefile'
say "opened with its flags in a variable" 'static void X(int how) { close(open("\/var\/mobile\/x", how)); }' '^USER .*X  open'
say "a name with .. in it" 'static void X(void) { chmod("\/usr\/lib\/..\/x", 0644); }' '^UNKNOWN .*X  chmod'
say "a folder everybody writes in" 'static void X(void) { fclose(fopen("\/tmp\/x", "w")); }' '^UNKNOWN .*X  fopen'
say "a place that is filled in later" 'static void X(char *u) { char p[64]; snprintf(p, 64, "\/var\/%s\/x", u); chmod(p, 0644); }' '^UNKNOWN .*X  chmod'
say "a name copied into a buffer" 'static void X(void) { char p[64] = "\/usr\/lib\/x"; strlcpy(p, "\/var\/mobile\/x", 64); chmod(p, 0644); }' '^USER .*X  chmod'
say "in an opened folder, a link followed" 'static void X(int d) { fchmodat(d, "x", 0644, 0); }' '^UNKNOWN .*X  fchmodat'
say "after a step to the user in another branch" 'static void X(int c) { if (c) { if (setuid(501) != 0) return; } chmod("\/var\/mobile\/x", 0644); }' '^USER .*X  chmod'
say "as the user in one place, handed on by its name in another" 'static void Y(void) { chmod("\/var\/mobile\/x", 0644); }\nstatic void X(dispatch_queue_t q) { AsMobile(^BOOL{ Y(); return YES; }); dispatch_async(q, ^{ void (*f)(void) = Y; f(); }); }' '^USER .*Y  chmod'
copy "the old SSH state opened with a link followed" sshtoggled $M 's/(static BOOL writeStateLegacy.*?)O_NOFOLLOW \| ?/$1/s' '^USER .*writeStateLegacy  open'
copy "a debug build's dry run in a release build" sshtoggled $M 's/#if DEBUG( +\/\/ [^\n]*\nstatic void DryRunChoicy\()/#if 1$1/' '^UNKNOWN .*DryRunChoicy'
copy "a second file of a program the scan does not start from" sshtoggled macsettings/sshtoggled/Makefile 's/(sshtoggled_FILES = main\.m)/$1 other.m/' '^PROBLEM .*other\.m'
copy "in a package script behind an if" scripts layout/DEBIAN/postinst 's/\n    if \[ "\$kept" = 0 \]; then /\n    if ! cp \/var\/jb\/x "\$QS"; then :; fi\n    if [ "\$kept" = 0 ]; then /' '^USER .*postinst.*  cp '
copy "in a package script, the name after of=" scripts layout/DEBIAN/postinst 's/\n    if \[ "\$kept" = 0 \]; then /\n    dd if=\/dev\/zero of=\/var\/mobile\/x\n    if [ "\$kept" = 0 ]; then /' '^USER .*postinst.*  dd '
# a chown the list would excuse: the function is really there and the line of the list fits it to the letter, and it is still found
say "a chown excused by the list" 'static void X(void) { chown("\/var\/mobile\/x", 501, 501); }' '^USER .*X  chown "/var/mobile/x"'
wait
for i in $(seq 1 $N); do cat "$W/$i.out"; grep -q '^FAIL' "$W/$i.out" && bad=1; [ -s "$W/$i.out" ] || { echo "FAIL  copy $i said nothing"; bad=1; }; done
[ $bad = 0 ] && echo "PASS  test-rootwrites ($N changed copies found)" || echo "FAIL  test-rootwrites"; exit $bad
