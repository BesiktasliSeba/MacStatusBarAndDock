#!/bin/bash
# FEATURE: webapps
# Mac test of 315 (review 310 F1.2.1): the release gate, tools/verify-release.sh, fails a package whose Web Apps share is not exactly this tree's
# own staging (tools/stage-webapps.py of webapps/applayer, as the Makefile puts it in the package). Until 315 it only chose which names its scan
# asked for: a changed 0-webapps.js, a share file left over or missing, a Frameworks folder the staging leaves out passed with GO unless they
# also held a debug name -- and the private loader gate skips the share's Mach-Os because this gate "compares them file by file".
# Packages made here hold only the share (and the tree's control): only the gate's Web Apps share section is read, not its verdict on the rest.
# Then made-to-fail copies of the gate, each must be caught.
# Usage: test-verifyrelease-webapps.sh [verify-release.sh]   (default: the tree's own)
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
T=$(cd .. && pwd)
G=${1:-verify-release.sh}
case "$G" in /*) ;; *) G="$PWD/$G";; esac
fails=0
grep -q '^#define MSBD_WEBAPPS_SHIPPED 1' ../common/WebAppsRule.h || { echo "SKIP  Web Apps is held in this tree (no share in the package)"; exit 0; }
python3 -I stage-webapps.py ../webapps/applayer "$W/share" > /dev/null || { echo "FAIL  the tree's own staging"; exit 1; }
n=0
mk() {   # <name>: a package whose share is "$W/s-<name>"
  local d="$W/p-$1"
  mkdir -p "$d/data/var/jb/usr/lib/MacStatusBarAndDock" "$d/ctl"
  cp -R "$W/s-$1" "$d/data/var/jb/usr/lib/MacStatusBarAndDock/WebApps"
  cp ../control "$d/ctl/control"
  (cd "$d/data" && tar -czf ../data.tar.gz .) && (cd "$d/ctl" && tar -czf ../control.tar.gz .) && echo 2.0 > "$d/debian-binary" &&
    (cd "$d" && ar rc "$W/$1.deb" debian-binary control.tar.gz data.tar.gz)
}
variant() { rm -rf "$W/s-$1"; cp -R "$W/share" "$W/s-$1"; }
section() {   # <gate> <name>: the gate's Web Apps share section for that package
  MSBD_TREE="$T" bash "$1" "$W/$2.deb" 2>&1 | awk '/^== the Web Apps share = /{on=1; next} /^== /{on=0} on'
}
# the packages: the share as staged, as a release build packs it, and six ways it is not
variant same
# (a release build's package step makes every text .plist / .strings binary: Theos's convert_xml_plist.sh under FINALPACKAGE; published 1.9.0's
#  ents-*.plist are binary, the staging's XML -- 315's first form of the check failed the real 1.9.0 package on them)
variant rel; for f in "$W/s-rel"/ents-*.plist; do plutil -convert binary1 "$f" || exit 1; done
for f in "$W/s-rel/Template.app/en.lproj"/*.strings; do [ -f "$f" ] || { echo "FAIL  no words in the template's en.lproj"; exit 1; }; plutil -convert xml1 "$f" || exit 1; done   # (and its words in another form, the same ones)
variant word; wf=$(ls "$W/s-word/Template.app/en.lproj"/*.strings | head -1); plutil -insert msbdtestkey -string "another word" "$wf" || exit 1
variant ent; plutil -replace com\.apple\.private\.security\.no-sandbox -bool NO "$W/s-ent/ents-app.plist" 2>/dev/null || plutil -insert msbd-test-key -bool YES "$W/s-ent/ents-app.plist" || exit 1; plutil -convert binary1 "$W/s-ent/ents-app.plist" || exit 1
variant js; printf ' ' >> "$W/s-js/0-webapps.js"
variant tpl; printf 'x' >> "$W/s-tpl/Template.app/Info.plist"
variant extra; mkdir -p "$W/s-extra/Template.app/Frameworks/GeckoView.framework"; cp "$W/share/GeckoView" "$W/s-extra/Template.app/Frameworks/GeckoView.framework/GeckoView"
variant gone; rm "$W/s-gone/GeckoView"
variant link; rm "$W/s-link/ents-app.plist"; ln -s ../../../../../../../tmp/x "$W/s-link/ents-app.plist"
for v in same rel word ent js tpl extra gone link; do mk $v || { echo "FAIL  making the $v package"; exit 1; }; done
run() {   # <gate>: the checks; 0 when all pass
  local f=0 out
  out=$(section "$1" same)
  if echo "$out" | grep -q "ok: the Web Apps share is this tree's staging" && ! echo "$out" | grep -q NO-GO; then echo "PASS  the share as the tree stages it: ok"
  else echo "FAIL  the share as the tree stages it: not ok ($(echo $out | head -c 300))"; f=1; fi
  out=$(section "$1" rel)
  if echo "$out" | grep -q "ok: the Web Apps share is this tree's staging" && ! echo "$out" | grep -q NO-GO; then echo "PASS  the share as a release build packs it (its plists and its words in another form): ok"
  else echo "FAIL  the share as a release build packs it (its plists and its words in another form): not ok ($(echo $out | head -c 300))"; f=1; fi
  chk() {   # <name> <what> <line it must print>
    out=$(section "$G_RUN" "$1")
    if echo "$out" | grep -q -F "$3"; then echo "PASS  $2: NO-GO"; else echo "FAIL  $2: not caught ($(echo $out | head -c 300))"; f=1; fi
  }
  G_RUN=$1
  chk ent "an entitlements plist with other contents (binary, as packed)" "NO-GO: WebApps/ents-app.plist: not this tree's staging's file"
  chk word "one word more in the template's .strings" "$(basename "$wf"): not this tree's staging's file"
  chk js "0-webapps.js changed by one byte" "NO-GO: WebApps/0-webapps.js: not this tree's staging's file"
  chk tpl "a Template.app file changed" "NO-GO: WebApps/Template.app/Info.plist: not this tree's staging's file"
  chk extra "a Frameworks folder the staging leaves out (a Mach-O)" "NO-GO: WebApps/Template.app/Frameworks/GeckoView.framework/GeckoView: not a file of this tree's staging"
  chk gone "GeckoView missing" "NO-GO: WebApps/GeckoView: missing"
  chk link "an entitlements file turned into a link" "NO-GO: WebApps/ents-app.plist: not a plain file"
  return $f
}
run "$G" || fails=1
# made-to-fail: copies of the gate, each run on the one package it must still fail (each gate run reads a whole package: ~20 s)
mtf() {   # $1 name, $2 a filter on the gate, $3 the package, $4 the line the real gate prints for it
  "$2" < "$G" > "$W/gate.sh"
  if cmp -s "$W/gate.sh" "$G"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if section "$W/gate.sh" "$3" | grep -q -F "$4"; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
nobytes() { sed 's/^            cmp -s "\$WA_DIR\/\$r" "\$W\/wa-staged\/\$r" \&\& continue$/            continue/'; }
noextra() { sed 's/done < <(comm -23 "\$W\/wa-pkg.lst" "\$W\/wa-tree.lst")/done < \/dev\/null/'; }
nomissing() { sed 's/done < <(comm -13 "\$W\/wa-pkg.lst" "\$W\/wa-tree.lst")/done < \/dev\/null/'; }
nolink() { sed 's/if \[ -L "\$WA_DIR\/\$r" \] || \[ ! -f "\$WA_DIR\/\$r" \]; then/if false; then/'; }
mtf "the share's bytes not compared" nobytes js "NO-GO: WebApps/0-webapps.js: not this tree's staging's file"
mtf "a file the staging does not make let through" noextra extra "NO-GO: WebApps/Template.app/Frameworks/GeckoView.framework/GeckoView: not a file of this tree's staging"
mtf "a missing share file let through" nomissing gone "NO-GO: WebApps/GeckoView: missing"
mtf "a link in the share let through" nolink link "NO-GO: WebApps/ents-app.plist: not a plain file"
anyplist() { sed 's/ cmp -s "\$W\/wa-a.xml" "\$W\/wa-b.xml" \&\& continue ;;$/ continue ;;/'; }
mtf "any plist taken as equal" anyplist ent "NO-GO: WebApps/ents-app.plist: not this tree's staging's file"
[ $fails = 0 ] && echo "test-verifyrelease-webapps: all checks pass" || { echo "test-verifyrelease-webapps: FAILED"; exit 1; }
