#!/bin/bash
# test-pieceback.sh: what the crash guard turned off and what has no switch in Settings (a piece: the battery menu's time until full) comes back with the
# next install, by the root helper's step (macsettings/sshtoggled/main.m PiecesBackAtInstall, test-pieceback.m); its place; the name the same in the
# crash map, the battery menu and the helper; broken copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M=${PB_M:-../macsettings/sshtoggled/main.m}; rc=0
mkdir -p "$W/common"; cp ../common/*.h "$W/common/"
build() {   # $1 main.m
  { awk 'index($0, "#ifndef PIECE_STEP_FILE") == 1 {f=1} f {print} f && /^static void PiecesBackAtInstall/ {g=1} g && /^}/ {exit}' "$1"
    if grep 'strcmp(argv\[1\], "--after-install") == 0' "$1" | grep -q 'PiecesBackAtInstall(); .*ApplyEnginesAtInstall();'; then echo '#define AFTER_INSTALL PiecesBackAtInstall()'; else echo '#define AFTER_INSTALL ((void)0)'; fi; } > "$W/code.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -I"$W" -framework Foundation -o "$W/t" test-pieceback.m 2> "$W/cc.txt"
}
build "$M" || { head -20 "$W/cc.txt"; echo "FAIL  test-pieceback.m does not build"; exit 1; }
( cd "$W" && ./t ) || rc=1
ck() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
ck "the installer asks for it at every install and update" 'grep -q "\"\$H\" --after-install\$" ../layout/DEBIAN/postinst'
ck "one name: the crash map's piece, the battery menu's, the helper's" \
   'grep -q "^target batteryTimeUntilFull piece " crashmap-rules.txt && grep -q "^#define MSBD_EST_PIECE \"batteryTimeUntilFull\"" ../statusbar/MSBDSystemMenus.m && grep -qF "kPiecesBack[] = { @\"batteryTimeUntilFull\" };" "$M"'
ck "the files are the crash guard's" \
   'a=$(sed -n "s/^#define MSBD_STEP_FILE \(\"[^\"]*\"\).*/\1/p" ../common/CrashStep.h); b=$(sed -n "s/^#define kMSBDCCModuleStepFile \(\"[^\"]*\"\).*/\1/p" ../common/CCModuleList.h); c=$(sed -n "s/^#define MSBD_GUARD_RECORD \(\"[^\"]*\"\).*/\1/p" ../common/CrashGuard.h); [ -n "$a" ] && [ "$a" = "$b" ] && [ -n "$c" ] && grep -qF "#define PIECE_RECORD_FILE $c" "$M"'
echo "== made-to-fail copies"
bad() {   # $1 what, $2 sed
  sed -E "$2" "$M" > "$W/bad.m"
  if cmp -s "$M" "$W/bad.m"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.m"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if ( cd "$W" && ./t ) > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "not asked at an install" 's/gTellSpringBoard = NO; PiecesBackAtInstall\(\); /gTellSpringBoard = NO; /'
bad "every part comes back" 's/@"skip %@ ", piece\]\]/@"skip "]]/'
bad "the note stays with nothing off" 's/^        if \(action != 1 && action != 4\) continue;.*$/        continue;/'
bad "the note of switches turned off stays" 's/^        if \(action != 1 && action != 4\) /        if (action != 4) /'
bad "the note goes though another part is off" 's/^        if \(off\) continue;.*$//'
bad "the note goes though it explains a switch" 's/^        if \(told\) continue;.*$//'
bad "the note goes though it names an earlier step's switch (as first written)" 's/@"switch ", @"earlier ", @"earlieron "\], &told/@"switch "], \&told/'
bad "any note goes" 's/^        if \(action != 1 && action != 4\) continue;.*$//'
bad "the record's line stays" 's/@\[\[NSString stringWithFormat:@"part %@ ", piece\], /@[/'
bad "only the list is asked, not the record" 's/^        if \(!listed && !named\) continue;/        (void)named; if (!listed) continue;/'
bad "the record of 1.9.5 keeps the name of the switch" 's/\[@"feature " stringByAppendingString:asSwitch\], //'
bad "the note goes though it names what an earlier step turned on" 's/, @"earlieron "\], &told/], \&told/'
bad "the emptied record stays (Report a Problem told of a feature turned off)" '/unlink\(PIECE_RECORD_FILE\) == 0/d'
[ $rc = 0 ] && echo "PASS  test-pieceback" || echo "FAIL  test-pieceback"
exit $rc
