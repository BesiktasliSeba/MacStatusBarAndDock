#!/bin/bash
# test-drivestyle.sh -- Settings > Desktop > Disk Icon Style (1.8.9.3): the rules (common/DriveIconStyle.h), the six disk
# pictures (common/DriveIconDraw.h: Modern and Classic internal disk, external disk, removable media), the wiring into
# every surface and Settings, and made-to-fail copies. Mac only, headless.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-drivestyle.XXXXXX")
trap 'rm -rf "$W"' EXIT
rc=0

rules() {   # rules <dir with common/> <flags> [quiet]
    local d=$1 flags=$2 q=${3:-}
    mkdir -p "$d/tools"
    cp test-drivestyle.c "$d/tools/" || return 99
    cc -std=c11 -Wall -Wextra -Werror $flags -o "$d/rules" "$d/tools/test-drivestyle.c" 2>"$d/cc-rules.txt" || { [ -n "$q" ] || cat "$d/cc-rules.txt"; return 99; }
    if [ -n "$q" ]; then "$d/rules" >/dev/null; else "$d/rules"; fi
}
pictures() {   # pictures <dir with common/> <flags> [quiet]
    local d=$1 flags=$2 q=${3:-}
    mkdir -p "$d/tools"
    cp test-drivestyle-render.m "$d/tools/" || return 99
    clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function $flags -framework Foundation -framework CoreGraphics -framework CoreText \
        -o "$d/pictures" "$d/tools/test-drivestyle-render.m" 2>"$d/cc-pic.txt" || { [ -n "$q" ] || cat "$d/cc-pic.txt"; return 99; }
    ASAN_OPTIONS=detect_leaks=0 "$d/pictures" > "$d/pic-out.txt" 2>&1
    local st=$?
    [ -n "$q" ] || { grep '^FAIL' "$d/pic-out.txt" | head -20; grep -v '^FAIL' "$d/pic-out.txt"; }
    return "$st"
}
tree() {   # tree <dir>: a copy of the headers the tests include
    mkdir -p "$1/common"
    cp ../common/DriveIconStyle.h ../common/DriveIconDraw.h ../common/DesktopVolumes.h "$1/common/" || return 99
}

echo "-- 1. Rules (-O2, then ASan + UBSan)"
tree "$W/o2" && rules "$W/o2" "-O2" || rc=1
tree "$W/san" && ASAN_OPTIONS=detect_leaks=0 rules "$W/san" "-O1 -g -fsanitize=address,undefined" || rc=1

echo "-- 2. Pictures (-O2, then ASan + UBSan)"
pictures "$W/o2" "-O2" || rc=1
pictures "$W/san" "-O1 -g -fsanitize=address,undefined" || rc=1

echo "-- 3. Wiring"
wcheck() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
PL=../statusbar/macstatusbarprefs/Resources/Desktop.plist
wcheck "Desktop.plist: Disk Icon Style right under the iPad switch, a list of Modern / Classic, Modern by default, posted to Finder; its note names only where the pictures show (the desktop, Finder; Get Info shows none)" \
  "plutil -convert json -o - $PL | python3 -I -c 'import json,sys
it=json.load(sys.stdin)[\"items\"]; ids=[x.get(\"id\") for x in it]
i=ids.index(\"DESKTOP_DRIVE_ICON_STYLE\"); r=it[i]
ok = ids[i-1]==\"DESKTOP_SHOW_IPAD_DRIVE\" and r.get(\"cell\")==\"PSLinkListCell\" and r.get(\"detail\")==\"PSListItemsController\" \
 and r.get(\"key\")==\"desktopDriveIconStyle\" and r.get(\"default\")==\"modern\" and r.get(\"validValues\")==[\"modern\",\"classic\"] \
 and len(r.get(\"validTitles\",[]))==2 and r.get(\"validTitles\")[0].startswith(\"Modern\") and r.get(\"validTitles\")[1].startswith(\"Classic\") \
 and r.get(\"defaults\")==\"com.besiktasliseba.macstatusbar\" and r.get(\"PostNotification\")==\"com.besiktasliseba.macstatusbar.finder.pref\" \
 and r.get(\"label\")==\"Disk Icon Style\" \\
 and \"desktop and in Finder\" in r.get(\"staticTextMessage\",\"\") and \"Get Info\" not in r.get(\"staticTextMessage\",\"\")
sys.exit(0 if ok else 1)'"
wcheck "the row's key is the one the tweak reads" "grep -q '#define MSBD_DRIVE_STYLE_KEY \"desktopDriveIconStyle\"' ../common/DriveIconStyle.h"
wcheck "the Desktop page's row rules know the row (left out with the other desktop rows; enabled with Finder)" \
  "grep -q '@\"desktopDriveIconStyle\"' ../common/OwnPageRows.h && grep -q 'isEqualToString:@\"DESKTOP_DRIVE_ICON_STYLE\"\]) continue;' ../statusbar/macstatusbarprefs/MSBRootListController.m && grep -q '@(icons || style ? finder : on)' ../statusbar/macstatusbarprefs/MSBRootListController.m"
wcheck "only MSBDNativeWindowFinder.m (DriveStyle) draws disk pictures: no surface calls the drawing directly" \
  "[ \"\$(grep -l 'MSBDDriveIconDraw' ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | xargs -n1 basename | tr '\n' ' ')\" = 'MSBDNativeWindowFinder.m ' ]"
wcheck "desktop: the iPad and each drive by its mount point (its kind); the style applied at each Finder settings post" \
  "grep -q 'return DMDeskVolIcon(_side, it.path);' ../statusbar/MSBDDesktopNotes.m && grep -q 'DMDriveIconStyleApply();' ../statusbar/MSBDDesktopNotes.m && grep -q 'return DMDrivePicture(DMFinderDriveKind(mountPoint), side);' ../statusbar/MSBDDesktopNotes.m && grep -q 'return DMDrivePicture(MSBD_DRIVE_KIND_INTERNAL, side);' ../statusbar/MSBDDesktopNotes.m"
wcheck "a style change empties the pictures and redraws the desktop's disks and Finder's sidebars" \
  "awk '/static void DMDriveIconStyleApply/,/^}/' ../statusbar/MSBDDesktopNotes.m | grep -q 'DMDrivePicturesForget();' && awk '/static void DMDriveIconStyleApply/,/^}/' ../statusbar/MSBDDesktopNotes.m | grep -q 'dm_volumesChanged' && awk '/static void DMDriveIconStyleApply/,/^}/' ../statusbar/MSBDDesktopNotes.m | grep -q 'dm_drivesChanged'"
wcheck "Finder: its icons (desktop drags, lists) and the sidebar's 18 pt rows by kind" \
  "grep -q 'if (MSBDVolIsExternalKey(it.name.UTF8String)) return DMDrivePicture(DMFinderDriveKind(it.path), side);' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'DMDrivePicture(\[sym isEqualToString:@\"externaldrive\"\] ? DMFinderDriveKind(r\[@\"p\"\]) : MSBD_DRIVE_KIND_INTERNAL, 18.0)' ../statusbar/MSBDNativeWindowFinder.m"
wcheck "a drive's kind: its medium's Removable property, read once per mount (source and file system id)" \
  "grep -q 'IORegistryEntryCreateCFProperty(media, CFSTR(\"Removable\")' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'IOBSDNameMatching(MACH_PORT_NULL, 0, whole)' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'int rem = DMFinderDriveRemovable(from, &fs\[i\]);' ../statusbar/MSBDNativeWindowFinder.m && grep -q '@\"rem\": @(rem)' ../statusbar/MSBDNativeWindowFinder.m"
wcheck "Classic About This iPad's Storage shows the iPad's disk in the stored style" \
  "grep -q 'DMDrivePictureInStyle(MSBD_DRIVE_KIND_INTERNAL, size, DMDriveIconStyleStored())' ../statusbar/MSBDSystemMenus.m"
wcheck "the pictures: one bounded cache, 32-bit sRGB renderers" \
  "grep -q 'pictures.countLimit = 16;' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'format:MSBDStandardRendererFormat(0.0, NO)' ../statusbar/MSBDNativeWindowFinder.m"
wcheck "Modern on fresh installs and upgrades (not in sshtoggled's OldDefaults; starts Modern)" \
  "grep -q 'static int gDriveIconStyle = MSBD_DRIVE_STYLE_MODERN;' ../statusbar/MSBDNativeWindowFinder.m && ! awk '/OldDefaults\\(void\\)/,/\\};/' ../macsettings/sshtoggled/main.m | grep -q 'desktopDriveIconStyle'"
wcheck "the classic label is our own: its title is iPad, none of Apple's label wording" \
  "grep -q 'MSBDDriveDrawLabelText(c, \"iPad\",' ../common/DriveIconDraw.h && [ \"\$(grep -c 'MSBDDriveDrawLabelText(c, ' ../common/DriveIconDraw.h)\" = 1 ] && ! grep -qE 'Internal Hard Disk|Handle the hard drive|[Cc]ircuit board|properly grounded' ../common/DriveIconDraw.h"

echo "-- 4. Made-to-fail copies (each must fail)"
k=0
mtf() {   # mtf <what> <file under common/> <perl> <runner>
    local d="$W/m$((++k))"
    tree "$d" || { rc=1; return; }
    perl -0777 -pi -e "$3" "$d/common/$2"
    if cmp -s "$d/common/$2" "../common/$2"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    $4 "$d" "-O1" q
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf "never set reads as Classic" DriveIconStyle.h 's/return \(prefValue && strcmp\(prefValue, "classic"\) == 0\)/return (!prefValue || strcmp(prefValue, "classic") == 0)/' rules
mtf "an unknown medium shown as removable media" DriveIconStyle.h 's/return removable == 1 \?/return removable != 0 ?/' rules
mtf "the cache key without the style" DriveIconStyle.h 's/\(unsigned long\)\(style & 1\) << 2/(unsigned long)(style \& 0) << 2/' rules
mtf "Classic shows the Modern internal disk" DriveIconDraw.h 's/if \(kind == 0\) MSBDDriveIconDrawClassicInternal\(c, s\);/if (kind == 0) MSBDDriveIconDrawInternal(c, s);/' pictures
mtf "Modern removable media drawn as the external disk" DriveIconDraw.h 's/else if \(kind == 2\) MSBDDriveIconDrawRemovable\(c, s\);/else if (kind == 2) MSBDDriveIconDrawExternal(c, s);/' pictures
mtf "Classic external drawn in the removable silver" DriveIconDraw.h 's/(static inline void MSBDDriveIconDrawClassicExternal\(CGContextRef c, CGFloat s\) \{\n    MSBDDrivePortableLook k = \{\n        \.edge = )\{ 0\.62, 0\.36, 0\.00 \}, \.hi = \{ 1\.00, 0\.86, 0\.34 \},\n        \.top = \{ 0\.92, 0\.58, 0\.02 \}, \.bottom = \{ 0\.99, 0\.75, 0\.12 \}/$1\{ 0.36, 0.37, 0.41 \}, .hi = \{ 0.93, 0.95, 0.98 \},\n        .top = \{ 0.66, 0.69, 0.74 \}, .bottom = \{ 0.84, 0.90, 0.96 \}/' pictures
mtf "the portable drive drawn below 12 pt" DriveIconDraw.h 's/(static inline void MSBDDriveDrawPortable\(CGContextRef c, CGFloat s, const MSBDDrivePortableLook \*k\) \{\n)    if \(!c \|\| s < 12\.0\) return;/$1    if (!c) return;/' pictures
mtf "the classic label left out" DriveIconDraw.h 's/MSBDDriveSetRGB\(c, 0\.055, 0\.058, 0\.065, 1\.0, 0\);\n        CGContextFillPath\(c\);/MSBDDriveSetRGB(c, 0.80, 0.82, 0.85, 1.0, 0);\n        CGContextFillPath(c);/' pictures

[ "$rc" -eq 0 ] && echo "ALL PASS: test-drivestyle" || echo "FAILED: test-drivestyle"
exit "$rc"
