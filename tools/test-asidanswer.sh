#!/bin/bash
# FEATURE: root-helper
# test-asidanswer.sh: the address-space reading of Advanced Diagnostics is written in the helper's own folder, the helper's own way, and the file older
# versions left is taken away as the user (macsettings/sshtoggled/AsidReading.h, main.m). The real files with their folders moved into a stand-in one;
# copies with one thing broken must fail. As a normal user: what the switch to the user does is test-mobilereads' and tools/rootwrites.py's.
cd "$(dirname "$0")" || exit 1
R=${1:-..}; W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-asidanswer.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT; bad=0; N=0
A=macsettings/sshtoggled/AsidReading.h; M=macsettings/sshtoggled/main.m
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && (/^[}]/ || (/[}]$/ && index($0, h) == 1)) {exit}' "$1"; }   # one function from its first line
one() {   # folder
  local d="$1" m="$1/$M"; ( cd "$d" && /usr/bin/sed -i '' -e "s,\"/var/jb/var/,\"$d/s/,g" common/AdvDiag.h )
  { echo '#define AsMobile AsMobileReal'; fn "$m" 'static BOOL AsMobile(BOOL (^work)(void)) {'; echo '#undef AsMobile'
    echo 'static BOOL AsMobile(BOOL (^work)(void)) { return !gNobody && AsMobileReal(work); }'; fn "$m" 'static void AsidOldAnswerGone(void) {'; } > "$d/macsettings/sshtoggled/taken.h"
  if grep -q AsidOldAnswerGone "$d/macsettings/sshtoggled/taken.h"; then echo '#define OLDGONE() AsidOldAnswerGone()'; else echo '#define OLDGONE() (void)0'; fi >> "$d/macsettings/sshtoggled/taken.h"
  if grep -q '^static BOOL AsidWriteAnswer(' "$d/$A"; then echo '#define AsidWriteAnswerAgain AsidWriteAnswer'; else echo 'static BOOL AsidWriteAnswerAgain(NSDictionary *d) { return NO; }'; fi >> "$d/macsettings/sshtoggled/taken.h"
  clang -fobjc-arc -O1 -Wall -Wno-deprecated-declarations -DSTANDIN="\"$d/s\"" -I"$d/macsettings/sshtoggled" -framework Foundation -o "$d/t" test-asidanswer.m 2> "$d/cc" || { grep -m5 'error' "$d/cc"; return 99; }
  "$d/t" "$d/s"; local n=$?
  if fn "$m" 'int main(int argc, char **argv) {' | grep -F '"--after-install") == 0) {' | grep -qF ' AsidOldAnswerGone();'; then echo "PASS  every install asks for that"; else echo "FAIL  every install asks for that"; n=$((n + 1)); fi
  if grep -qF 'rm -f "$S/address-space.plist" "$S"/.address-space.*' "$d/layout/DEBIAN/postrm" && grep -qE '^ *S=/var/jb/var/lib/sshtoggled-engines' "$d/layout/DEBIAN/postrm"; then echo "PASS  removing the package takes the reading with it"
  else echo "FAIL  removing the package takes the reading with it"; n=$((n + 1)); fi
  return $n; }
tree() { mkdir -p "$1" && ( cd "$R" && tar cf - common/AdvDiag.h common/AsidHealthRule.h $A $M layout/DEBIAN/postrm ) | tar xf - -C "$1"; }
tree "$W/new"; one "$W/new" || bad=1
[ -n "${1:-}" ] && exit $bad   # (another tree: its rows only)
echo "-- made-to-fail copies"
mtf() { N=$((N + 1)); local d="$W/m$N"; tree "$d"; cp "$d/$2" "$d/was"; perl -0pi -e "$3" "$d/$2"; cmp -s "$d/was" "$d/$2" && { echo "FAIL  '$1' changed nothing" > "$W/r$N"; return; }
  ( one "$d" > "$d/o" 2>&1; n=$?; if [ $n = 99 ]; then echo "FAIL  '$1' did not build"; head -3 "$d/o"; elif [ $n -gt 0 ]; then echo "ok    $1: $n row(s) fail"; else echo "FAIL  '$1' passes"; fi ) > "$W/r$N" 2>&1 & [ $((N % 4)) = 0 ] && wait; }
mtf "the reading in the user's cache folder"    common/AdvDiag.h 's/(#define MSBD_ASID_DIR +)"[^"]*"/$1MSBD_ADVDIAG_CACHE_DIR/'
mtf "its mode left as the helper's mask makes it" $A 's/ && fchmod\(fd, 0644\) == 0//'
mtf "written into the file that stands there"   $A 's/int fd = mkstemp\(tmp\);/snprintf(tmp, sizeof tmp, "%s", MSBD_ASID_PATH); int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, 0600);/; s/rename\(tmp, MSBD_ASID_PATH\) != 0/0/'
mtf "a half file put in place"                  $A 's/BOOL ok = write\(fd, x\.bytes, x\.length\) == \(ssize_t\)x\.length && /write(fd, x.bytes, x.length); BOOL ok = /'
mtf "a half file left lying"                    $A 's/\{ unlink\(tmp\); return NO; \}/return NO;/'
mtf "its folder not made"                       $A 's/    if \(mkdir\(MSBD_ASID_DIR, 0755\) == 0\) chmod\([^\n]*\n//'
mtf "its folder's mode left as the helper's mask makes it" $A 's/if \(mkdir\(MSBD_ASID_DIR, 0755\) == 0\) chmod\(MSBD_ASID_DIR, 0755\);/mkdir(MSBD_ASID_DIR, 0755);/'
mtf "the old file taken away as root"           $M 's/AsMobile\(\^BOOL\{ return (unlink\(MSBD_ASID_OLD_PATH\) == 0); \}\);/(void)($1);/'
mtf "the old file left standing"                $M 's/unlink\(MSBD_ASID_OLD_PATH\) == 0/YES/'
mtf "the new file taken away with it"           $M 's/unlink\(MSBD_ASID_OLD_PATH\) == 0/unlink(MSBD_ASID_OLD_PATH) == 0 && unlink(MSBD_ASID_PATH) == 0/'
mtf "no install asks for it"                    $M 's/ AsidOldAnswerGone\(\); ClearOldLooksSwitchOff/ ClearOldLooksSwitchOff/'
mtf "the reading left after a removal"          layout/DEBIAN/postrm 's/    rm -f "\$S\/address-space\.plist"[^\n]*\n//'
wait; for i in $(seq 1 $N); do cat "$W/r$i"; grep -q "^FAIL" "$W/r$i" && bad=1; done
[ $bad = 0 ] && echo "PASS  test-asidanswer" || echo "FAIL  test-asidanswer"; exit $bad
