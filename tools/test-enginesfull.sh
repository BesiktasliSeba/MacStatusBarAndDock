#!/bin/bash
# test-enginesfull.sh -- the user's own settings of Aerial, Zetsu and MilkyWay 4 are never lost to a full disk as the Window Engine changes (647).
# TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDLegacyEngines.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0; export EF_DIR="$W/run"
build() {   # $1 the file, $2 dir (its paths are the test's own folder)
  mkdir -p "$2"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: AerialHeld\.h ====$/{exit} f{print}' "$1" > "$2/AerialHeld.h"
  { grep -E '^static NSString \*const kA5(DataDir|BackupDir) = |^static NSArray<NSString \*> \*DMA5ListFiles\(void\) \{|^static NSString \*DMEnginePrefsBackupDir\(NSString \*tag\) \{' "$1"
    for f in 'static void DMAerial5SwallowPrefs(NSString *why) {' 'static void DMAerial5GiveBackPrefs(NSString *why) {' 'DMWriteDomainFile(NSString *domain, NSDictionary *contents) {' 'static void DMEngineHoldDomain(' 'static BOOL DMEngineGiveBackDomain(' 'static void DMEnginePrefsGiveBack('; do
      awk -v h="$f" 'index($0, h) && /^static/ && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; done; } \
    | sed -e 's/writeToFile:/simWriteToFile:/g' -e 's#@"/var/jb/var/mobile/Library/#@"'"$W"'/run/#g' -e 's#/run/Preferences/%@\.plist#/run/%@.plist#' > "$2/ef-real.inc"
  [ "$(grep -c '^static' "$2/ef-real.inc")" = 10 ] || { echo "FAIL  the functions were not found ($(grep -c '^static' "$2/ef-real.inc"))"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-value -framework Foundation -I"$2" -o "$2/t" test-enginesfull.m
}
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-enginesfull: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi; }
  mtf "Aerial's copy goes whatever was written, as up to 1.9.5.2" 's/    if \(written\) \[fm removeItemAtPath:kA5BackupDir/    if (written || 1) [fm removeItemAtPath:kA5BackupDir/'
  mtf "only the lists are looked at, not the settings" 's/BOOL written = \[user writeToFile:backupPrefs atomically:YES\];/BOOL written = YES;/'
  mtf "a new value without a copy is overwritten, as up to 1.9.5.2" 's/        return;   \/\/ \(also with an older copy there[^\n]*\n//'
  mtf "Zetsu's copy goes whatever was written, as up to 1.9.5.2" 's/if \(DMWriteDomainFile\(domain, user\)\) \[\[NSFileManager/DMWriteDomainFile(domain, user); [[NSFileManager/'
  mtf "the copies' folder goes with a copy in it, as up to 1.9.5.2" 's/rmdir\(DMEnginePrefsBackupDir\(engineTag\)\.fileSystemRepresentation\);/[[NSFileManager defaultManager] removeItemAtPath:DMEnginePrefsBackupDir(engineTag) error:nil];/'
fi
[ $fails = 0 ] && echo "test-enginesfull: all pass" || { echo "test-enginesfull: FAILED"; exit 1; }
