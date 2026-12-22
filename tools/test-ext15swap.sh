#!/bin/bash
# test-ext15swap.sh: MacStatusBar&Dock takes the place of MacDesktop (Beta) (com.besiktasliseba.macdesktop, the beta of the iPadOS 15 desktop on
# an external display) when it is installed on an iPad that has it, and every setting stays. The beta's switch is this package's own now (the
# same preference keys), so who had it on keeps it on.
#
# Mac only, no dpkg here: the test acts out the order in which dpkg calls the maintainer scripts (Debian Policy 6.6; a model of dpkg, NOT dpkg)
# and runs the real scripts in that order against a scratch root (tools/scratch-root.sh): this tree's layout/DEBIAN, and the beta's as
# published, kept in tools/ext15swap-fixtures/macdesktop-beta (whole-line comments left out; control as published; files: what it installs).
#  - this package Replaces the beta, does not Conflict with it and has every file of it: the beta "disappears", only its postrm is called
#    ("disappear <this package> <version>"), never its prerm, whose "remove" gives every setting back as a real removal must;
#  - an iPad where the beta was installed over MacStatusBar&Dock can have BOTH registered (the beta Replaces it too): then this package's old
#    prerm / postrm run with "upgrade" as well.
# E15_SWAP_DEB: a built package, to check that it has every file of the beta (what the disappearing needs): run it on a release candidate.
set -u
cd "$(dirname "$0")/.." || exit 1
FX=tools/ext15swap-fixtures/macdesktop-beta; CTL=${E15_SWAP_CONTROL:-control}
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-ext15swap.XXXXXX"); trap 'rm -rf "$W"' EXIT
R="$W/root"; J="$R/var/jb"; P="$J/var/mobile/Library/Preferences"; S="$J/var/lib/sshtoggled-engines"; M="$J/var/lib/macstatusbaranddock"
CALLS="$W/calls"; DB="$W/db"; DEV="$R/var/mobile/device"; BETA=com.besiktasliseba.macdesktop; REL=com.besiktasliseba.macstatusbaranddock
. tools/scratch-root.sh
fail=0; ok() { echo "PASS  $1"; }; bad() { echo "FAIL  $1"; fail=$((fail + 1)); }
field() { sed -n "s/^$2: //p" "$1" | head -n 1; }
has() { case ",$(echo "$1" | tr -d ' ')," in *",$2,"*) return 0 ;; esac; return 1; }

# -- the relations
relations() {   # $1 a control file: 0 = the beta disappears (Replaces it, no Conflicts with it, provides nothing of its name)
  [ "$(field "$1" Package)" = "$REL" ] && has "$(field "$1" Replaces)" "$BETA" && ! has "$(field "$1" Conflicts)" "$BETA" && ! has "$(field "$1" Provides)" "$BETA"
}
relations "$CTL" && ok "control: this package Replaces the beta and does not Conflict with it (the beta's settings-giving removal never runs)" || bad "control does not take the beta's place"
sed 's/^Replaces: .*//' "$CTL" > "$W/c1"; relations "$W/c1" && bad "not caught: a control without Replaces (dpkg would refuse the files)" || ok "caught: a control without Replaces"
sed "s/^Conflicts: .*/&, $BETA/" "$CTL" > "$W/c2"; relations "$W/c2" && bad "not caught: a control that Conflicts with the beta" || ok "caught: a control that Conflicts with the beta"

# -- the scripts, in scratch copies
mkdir -p "$W/new" "$W/beta" "$W/stubs"
for s in preinst postinst prerm postrm; do
  left=$(scratch_copy "layout/DEBIAN/$s" "$R" "$W/new/$s") || { bad "the copy of layout/DEBIAN/$s still names real paths (never run): $left"; exit 1; }
  left=$(scratch_copy "$FX/$s" "$R" "$W/beta/$s") || { bad "the copy of $FX/$s still names real paths (never run): $left"; exit 1; }
done
for t in launchctl killall uicache msbdcharge; do printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$t" "$CALLS" > "$W/stubs/$t"; done
printf '#!/bin/sh\n[ "$1" = --compare-versions ] && exec python3 -I "%s" "$2" "$3" "$4"\nexit 2\n' "$PWD/tools/dpkg-compare-versions.py" > "$W/stubs/dpkg"
cat > "$W/stubs/dpkg-query" <<EOS
#!/bin/sh
pkg=""; for a in "\$@"; do pkg="\$a"; done
[ -f "$DB/\$pkg" ] || { echo "dpkg-query: no packages found matching \$pkg" >&2; exit 1; }
printf installed
EOS
cat > "$W/stubs/helper" <<EOS
#!/bin/sh
echo "helper \$*" >> "$CALLS"
case "\$1" in
  --os-major) echo 15 ;;
  --quit-set-kept) exit 2 ;;
  --uninstall) for f in autolock choicy icleaner ssh-module; do echo "given back" > "$DEV/\$f"; done ;;   # (the give-back, acted out)
esac
exit 0
EOS
chmod +x "$W/stubs"/*
world() {   # an iPad with the beta (and, with "both", this package's older version registered next to it), used and set up
  local f
  rm -rf "$R" "$DB"; mkdir -p "$J/usr/bin" "$J/usr/libexec" "$J/Library/LaunchDaemons" "$DB" "$P" "$S" "$M" "$DEV" "$R/var/mobile/Library/SpringBoard"; : > "$CALLS"
  for f in launchctl killall dpkg dpkg-query uicache; do ln -s "$W/stubs/$f" "$J/usr/bin/$f"; done
  ln -s "$W/stubs/helper" "$J/usr/libexec/sshtoggled"; ln -s "$W/stubs/msbdcharge" "$J/usr/libexec/msbdcharge"
  : > "$J/Library/LaunchDaemons/com.besiktasliseba.sshtoggled.plist"; : > "$J/Library/LaunchDaemons/com.besiktasliseba.chargelimit.plist"
  for f in com.opa334.choicy com.opa334.altlist "$BETA"; do : > "$DB/$f"; done; [ "$1" != both ] || : > "$DB/$REL"
  for f in com.besiktasliseba.macstatusbar.plist com.besiktasliseba.dockmagnification.plist com.besiktasliseba.macstatusbar.optperf.plist com.besiktasliseba.macstatusbar.windowpin.plist \
           MacStatusBar-ChoicyBackup.plist MacStatusBarAndDock-CCTile-SSH.plist; do echo "the owner's $f" > "$P/$f"; done
  for f in msb-config ssh-state sleepguard.plist; do echo "record $f" > "$S/$f"; done
  echo "limit 80" > "$M/chargelimit.plist"; echo "welcomed" > "$M/welcome-shown"
  for f in autolock choicy icleaner ssh-module; do echo "as the tweak set it" > "$DEV/$f"; done
}
snap() { ( cd "$R" && find var -type f ! -path 'var/jb/usr/*' ! -path 'var/jb/Library/LaunchDaemons/*' | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done ); }
run() { DPKG_MAINTSCRIPT_PACKAGE="$1" DPKG_MAINTSCRIPT_NAME="$3" "$W/$2/$3" "${@:4}" >> "$W/out" 2>&1; }   # run <package id> <whose scripts> <script> <args...>
V=$(field "$CTL" Version); BV=$(field "$FX/control" Version)
for how in alone both; do
  world $how; before=$(snap); : > "$W/out"; st=0
  if [ $how = both ]; then run "$REL" new prerm upgrade "$V" || st=1; run "$REL" new preinst upgrade 1.8.9.5 || st=1; run "$REL" new postrm upgrade "$V" || st=1
  else run "$REL" new preinst install || st=1; fi
  run "$BETA" beta postrm disappear "$REL" "$V" || st=1; rm -f "$DB/$BETA"; : > "$DB/$REL"
  if [ $how = both ]; then run "$REL" new postinst configure 1.8.9.5 || st=1; else run "$REL" new postinst configure || st=1; fi
  what="over the beta ($([ $how = both ] && echo "both registered" || echo "the beta alone registered"))"
  [ $st = 0 ] && ok "$what: every script ends well" || { bad "$what: a script failed"; tail -5 "$W/out"; }
  [ "$(snap)" = "$before" ] && ok "$what: every setting and record is byte for byte as it was" || { bad "$what: settings changed"; diff <(echo "$before") <(snap) | head -5; }
  ! grep -q -- 'helper --uninstall' "$CALLS" && ok "$what: nothing is given back" || bad "$what: the give-back ran"
  grep -q 'launchctl load .*sshtoggled.plist' "$CALLS" && ok "$what: the root helper is started again" || bad "$what: the root helper is not started"
done
# (the check itself: the beta REMOVED for good gives the settings back, and the comparison sees it)
world alone; before=$(snap); run "$BETA" beta prerm remove; run "$BETA" beta postrm remove
[ "$(snap)" != "$before" ] && grep -q -- 'helper --uninstall' "$CALLS" && ok "caught: a removal of the beta (what must not happen here) is seen by this test" || bad "a removal of the beta is not seen by this test"

# -- a built package has every file of the beta
[ "$(grep -c '^var/jb/' "$FX/files")" = 99 ] && ok "the beta's file list is whole (99 files and folders, $BV)" || bad "the beta's file list is not whole"
if [ -n "${E15_SWAP_DEB:-}" ]; then
  mkdir -p "$W/deb"; ( cd "$W/deb" && ar x "$E15_SWAP_DEB" && tar -tf "$(ls data.tar.*)" ) | sed -e 's#^\./##' -e 's#/$##' | LC_ALL=C sort -u > "$W/deb.txt"
  grep -v '/MacStatusBarCore.dylib$' "$W/deb.txt" > "$W/deb2.txt"; [ -n "$(LC_ALL=C comm -23 "$FX/files" "$W/deb2.txt")" ] && ok "caught: a package without one file of the beta" || bad "not caught: a package without one file of the beta"
  miss=$(LC_ALL=C comm -23 "$FX/files" "$W/deb.txt"); [ -s "$W/deb.txt" ] && [ -z "$miss" ] && ok "the built package has every file of the beta" || bad "the built package lacks files of the beta (dpkg would keep the beta registered with them): $(echo $miss | head -c 600)"
fi
[ $fail = 0 ] && echo "test-ext15swap: all pass" || { echo "test-ext15swap: FAILED ($fail)"; exit 1; }
